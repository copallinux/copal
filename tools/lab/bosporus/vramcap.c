/* vramcap.c -- record what the Matrox G200eW scans out, straight from its VRAM.
 *
 * SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
 *
 * The G200eW sends the monitor whatever is in its video memory, PCI BAR0
 * (/sys/bus/pci/devices/0000:01:03.0/resource0); mgag200 keeps the visible
 * plane at offset 0, XRGB8888, pitch = width * 4. Reading it as root is a
 * recording of the glass with no camera and no help from the compositor.
 * Alpine's kernel refuses the mapping while mgag200 holds the BAR
 * (CONFIG_IO_STRICT_DEVMEM) unless the machine booted with iomem=relaxed.
 *
 * The bus is the limit, not the language: every read crosses PCI to the BMC.
 * So it offers each way of reading, measures them, and can read with several
 * threads at once, each a band of rows, to keep more reads in flight:
 *   UC  resource0     uncached: one bus transaction per load
 *   WC  resource0_wc  write-combining; with SSE4.1 streaming loads (MOVNTDQA)
 *                     a load can fetch a whole 64-byte line in one transaction
 * and loads of 4, 8 and 16 bytes (MOV, MOVDQA), memcpy, and the streaming
 * load. On bosporus (5 December) the width of the load was what counted:
 * 4 bytes 3.2 MB/s, memcpy 7.7, the streaming load 0.8; threads added 19 %.
 *
 *   vramcap bench        each mapping and method, then 1-8 threads, in MB/s
 *                        and frames a second
 *   vramcap record [-t SECS] [-r X,Y,W,H] [-s STEP] [-j N] [-o OUT] [-N] [-p] [-c] [-R]
 *     -t SECS     how long (20; Ctrl-C stops sooner)
 *     -r X,Y,W,H  a region (the whole plane)
 *     -s STEP     every STEP-th row (1)
 *     -j N        reader threads, a band of rows each (the fastest of 1, 2,
 *                 4 and 8, measured at the start)
 *     -o OUT      files: OUT.raw (BGRX frames, back to back), OUT.times (one
 *                 line a frame written: start and end of its read, in ms),
 *                 OUT.info (geometry and rates, key=value)
 *     -N          no OUT.raw: only OUT.times and OUT.info (the frames go to
 *                 the pipe alone; for when they would not fit in /tmp)
 *     -p          frames to stdout as well, for a pipe:
 *                 ffmpeg -use_wallclock_as_timestamps 1 -f rawvideo -i -
 *     -c          changed frames only: a frame the same as the one before is
 *                 not written, so a still screen costs nothing; each frame's
 *                 time in OUT.times says when it appeared
 *     -R          readers at real-time priority (SCHED_FIFO 10)
 *
 *   VRAMCAP_DEV  the PCI device directory;  VRAMCAP_GEOM  WxH of the plane
 *
 * Build: cc -O2 -msse4.1 -pthread -Wall -o vramcap vramcap.c
 * It only reads; it writes nothing to the card.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#if defined(__x86_64__)
#include <emmintrin.h>
#endif
#ifdef __SSE4_1__
#include <smmintrin.h>
#endif

enum { M_U32, M_U64, M_MEMCPY, M_SSE, M_NTA, M_N };
static const char *mname[M_N] = { "32-bit loads", "64-bit loads", "memcpy", "SSE 16-byte loads",
                                   "SSE4.1 streaming loads" };
static const char *res[2] = { "resource0", "resource0_wc" };
static const char *tag[2] = { "UC", "WC" };

static const char *dev = "/sys/bus/pci/devices/0000:01:03.0";
static int W = 1024, H = 768, PITCH = 4096;
static volatile sig_atomic_t stop;
static int rt_prio;   /* 0: ordinary scheduling; else SCHED_FIFO at this priority */

static void on_int(int s) { (void)s; stop = 1; }

static uint64_t now_ns(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000000000ull + (uint64_t)t.tv_nsec;
}

static const uint8_t *map_bar(int r)
{
    char p[512];
    snprintf(p, sizeof p, "%s/%s", dev, res[r]);
    int fd = open(p, O_RDONLY);
    if (fd < 0) {
        if (!(r == 1 && errno == ENOENT))   /* an absent resource0_wc is not an error */
            fprintf(stderr, "vramcap: cannot open %s: %s%s\n", p, strerror(errno),
                    errno == EACCES ? " (run it as root)" : "");
        return NULL;
    }
    void *m = mmap(NULL, (size_t)PITCH * H, PROT_READ, MAP_SHARED, fd, 0);
    close(fd);
    if (m == MAP_FAILED) {
        fprintf(stderr, "vramcap: cannot map %s: %s%s\n", p, strerror(errno),
                errno == EINVAL ? " -- the kernel keeps a driver's memory from user space"
                                  " (CONFIG_IO_STRICT_DEVMEM): boot once with iomem=relaxed" : "");
        return NULL;
    }
    return m;
}

/* One row, n bytes, from the card into ordinary memory. src and dst are
 * 16-byte aligned and n a multiple of 16 (the caller makes sure). */
static void copy_row(int m, uint8_t *dst, const uint8_t *src, size_t n)
{
    switch (m) {
    case M_U32: {
        const volatile uint32_t *s = (const volatile uint32_t *)src;
        uint32_t *d = (uint32_t *)dst;
        for (size_t i = 0; i < n / 4; i++)
            d[i] = s[i];
        break;
    }
    case M_U64: {
        const volatile uint64_t *s = (const volatile uint64_t *)src;
        uint64_t *d = (uint64_t *)dst;
        for (size_t i = 0; i < n / 8; i++)
            d[i] = s[i];
        break;
    }
    case M_MEMCPY:
        memcpy(dst, src, n);
        break;
#if defined(__x86_64__)
    case M_SSE: {                             /* MOVDQA: 16 bytes a load, in order */
        __m128i *d = (__m128i *)dst;
        for (size_t i = 0; i < n / 16; i++) {
            __m128i v;
            __asm__ volatile("movdqa %1, %0" : "=x"(v) : "m"(*(const __m128i *)(src + 16 * i)));
            _mm_store_si128(d + i, v);
        }
        break;
    }
#endif
#ifdef __SSE4_1__
    case M_NTA: {
        __m128i *s = (__m128i *)(uintptr_t)src, *d = (__m128i *)dst;
        size_t k = n / 16, i = 0;
        for (; i + 4 <= k; i += 4) {          /* one 64-byte line: four loads, one fill */
            __m128i a = _mm_stream_load_si128(s + i);
            __m128i b = _mm_stream_load_si128(s + i + 1);
            __m128i c = _mm_stream_load_si128(s + i + 2);
            __m128i e = _mm_stream_load_si128(s + i + 3);
            _mm_store_si128(d + i, a);
            _mm_store_si128(d + i + 1, b);
            _mm_store_si128(d + i + 2, c);
            _mm_store_si128(d + i + 3, e);
        }
        for (; i < k; i++)
            _mm_store_si128(d + i, _mm_stream_load_si128(s + i));
        break;
    }
#endif
    default:
        break;
    }
}

static int method_ok(int m)
{
    if (m < 0 || m >= M_N)
        return 0;
#ifndef __SSE4_1__
    if (m == M_NTA)
        return 0;
#endif
#if !defined(__x86_64__)
    if (m == M_SSE)
        return 0;
#endif
    return 1;
}

static void realtime(void)
{
    if (!rt_prio)
        return;
    struct sched_param sp = { .sched_priority = rt_prio };
    if (sched_setscheduler(0, SCHED_FIFO, &sp) != 0)
        fprintf(stderr, "vramcap: real-time priority refused: %s\n", strerror(errno));
}

/* ---- one frame, read by a team of threads, each its band of rows ---- */

struct team {
    const uint8_t *base;
    uint8_t *buf;
    int m, x, y, rows, step, n, quit;
    size_t rowb;
    pthread_barrier_t go, done;
    pthread_t th[16];
};

struct targ { struct team *t; int id; };

static void read_band(struct team *t, int id)
{
    int r0 = t->rows * id / t->n, r1 = t->rows * (id + 1) / t->n;
    for (int r = r0; r < r1; r++)
        copy_row(t->m, t->buf + (size_t)r * t->rowb,
                 t->base + (size_t)(t->y + r * t->step) * PITCH + (size_t)t->x * 4, t->rowb);
}

static void *reader(void *a)
{
    struct targ *g = a;
    struct team *t = g->t;
    int id = g->id;
    free(g);
    realtime();
    for (;;) {
        pthread_barrier_wait(&t->go);
        if (t->quit)
            break;
        read_band(t, id);
        pthread_barrier_wait(&t->done);
    }
    return NULL;
}

/* n threads: the caller reads band 0, n-1 more threads the rest. */
static int team_start(struct team *t, int n)
{
    t->n = n < 1 ? 1 : n > 16 ? 16 : n;
    t->quit = 0;
    pthread_barrier_init(&t->go, NULL, t->n);
    pthread_barrier_init(&t->done, NULL, t->n);
    for (int i = 1; i < t->n; i++) {
        struct targ *g = malloc(sizeof *g);
        if (!g)
            return -1;
        g->t = t;
        g->id = i;
        if (pthread_create(&t->th[i], NULL, reader, g) != 0)
            return -1;
    }
    realtime();
    return 0;
}

static void team_frame(struct team *t)
{
    if (t->n > 1)
        pthread_barrier_wait(&t->go);
    read_band(t, 0);
    if (t->n > 1)
        pthread_barrier_wait(&t->done);
}

static void team_stop(struct team *t)
{
    if (t->n > 1) {
        t->quit = 1;
        pthread_barrier_wait(&t->go);
        for (int i = 1; i < t->n; i++)
            pthread_join(t->th[i], NULL);
    }
    pthread_barrier_destroy(&t->go);
    pthread_barrier_destroy(&t->done);
}

/* Frames a second reading the team's region with n threads, for about ms. */
static double team_rate(struct team *t, int n, unsigned ms)
{
    if (team_start(t, n))
        return 0;
    uint64_t t0 = now_ns();
    long k = 0;
    do {
        team_frame(t);
        k++;
    } while (now_ns() - t0 < (uint64_t)ms * 1000000ull);
    double s = (double)(now_ns() - t0) / 1e9;
    team_stop(t);
    return k / s;
}

static void geometry(void)
{
    const char *g = getenv("VRAMCAP_GEOM");
    char line[64] = "";
    if (g)
        snprintf(line, sizeof line, "%s", g);
    else {
        glob_t gl;
        if (glob("/sys/class/drm/card*-*/status", 0, NULL, &gl) == 0) {
            for (size_t i = 0; i < gl.gl_pathc && !line[0]; i++) {
                FILE *f = fopen(gl.gl_pathv[i], "r");
                char st[32] = "";
                if (f) {
                    if (!fgets(st, sizeof st, f))
                        st[0] = 0;
                    fclose(f);
                }
                if (strncmp(st, "connected", 9))
                    continue;
                char mp[512];
                snprintf(mp, sizeof mp, "%.*s/modes", (int)(strlen(gl.gl_pathv[i]) - 7), gl.gl_pathv[i]);
                f = fopen(mp, "r");
                if (f) {
                    if (!fgets(line, sizeof line, f))
                        line[0] = 0;
                    fclose(f);
                }
            }
            globfree(&gl);
        }
    }
    int w, h;
    if (sscanf(line, "%dx%d", &w, &h) == 2 && w > 0 && h > 0) {
        W = w;
        H = h;
    }
    PITCH = W * 4;
}

/* The fastest mapping and method for one thread, by a short measurement of
 * 64 rows from the top of the plane. */
static void fastest(const uint8_t *maps[2], int *bw, int *bm, double *mbps, unsigned ms, int show)
{
    size_t frame = (size_t)PITCH * H;
    *mbps = 0;
    for (int r = 0; r < 2; r++)
        for (int m = 0; m < M_N && maps[r]; m++) {
            if (!method_ok(m))
                continue;
            struct team t = { .base = maps[r], .m = m, .rows = 64, .step = 1, .rowb = (size_t)PITCH };
            t.buf = aligned_alloc(64, t.rowb * t.rows);
            if (!t.buf)
                continue;
            double mb = team_rate(&t, 1, ms) * t.rowb * t.rows / 1e6;
            free(t.buf);
            if (show)
                printf("%-3s %-24s %8.1f %9.2f fps %9.1f fps %9.1f fps\n", tag[r], mname[m], mb,
                       mb * 1e6 / frame, mb * 1e6 / (frame / 3.0), mb * 1e6 / (640 * 4 * 80.0));
            if (mb > *mbps) {
                *mbps = mb;
                *bw = r;
                *bm = m;
            }
        }
}

static int cmd_bench(void)
{
    const uint8_t *maps[2] = { map_bar(0), map_bar(1) };
    if (!maps[0] && !maps[1])
        return 1;
    size_t frame = (size_t)PITCH * H;
    printf("plane %dx%d, pitch %d, %.2f MB a frame\n\none thread:\n", W, H, PITCH, frame / 1e6);
    printf("%-3s %-24s %8s %13s %13s %13s\n", "map", "method", "MB/s", "full screen", "every 3rd", "640x240 /3");
    int bw = 0, bm = 0;
    double mb;
    fastest(maps, &bw, &bm, &mb, 400, 1);
    printf("\nthreads, %s with %s, the whole screen:\n", tag[bw], mname[bm]);
    printf("%7s %8s %13s\n", "threads", "MB/s", "full screen");
    struct team t = { .base = maps[bw], .m = bm, .rows = H, .step = 1, .rowb = (size_t)PITCH };
    t.buf = aligned_alloc(64, frame);
    if (!t.buf)
        return 1;
    int bn = 1;
    double bf = 0;
    const int ns[] = { 1, 2, 3, 4, 6, 8 };
    for (size_t i = 0; i < sizeof ns / sizeof *ns; i++) {
        double fps = team_rate(&t, ns[i], 1500);
        printf("%7d %8.1f %9.2f fps\n", ns[i], fps * frame / 1e6, fps);
        if (fps > bf * 1.05) {   /* a thread more must earn 5 % */
            bf = fps;
            bn = ns[i];
        }
    }
    free(t.buf);
    printf("\nBEST map=%s method=\"%s\" threads=%d mbps=%.1f fps_full=%.2f\n",
           res[bw], mname[bm], bn, bf * frame / 1e6, bf);
    return 0;
}

static int write_all(int fd, const uint8_t *b, size_t n)
{
    while (n) {
        ssize_t k = write(fd, b, n);
        if (k < 0 && errno == EINTR)
            continue;
        if (k <= 0)
            return -1;
        b += k;
        n -= (size_t)k;
    }
    return 0;
}

static int cmd_record(int argc, char **argv)
{
    double secs = 20;
    int x = 0, y = 0, w = W, h = H, step = 1, nthr = 0, pipe_out = 0, changed = 0, noraw = 0, o;
    const char *out = NULL;
    while ((o = getopt(argc, argv, "t:r:s:j:o:NpcR")) != -1) {
        switch (o) {
        case 't': secs = atof(optarg); break;
        case 'r':
            if (sscanf(optarg, "%d,%d,%d,%d", &x, &y, &w, &h) != 4) {
                fprintf(stderr, "vramcap: -r wants X,Y,W,H\n");
                return 2;
            }
            break;
        case 's': step = atoi(optarg); break;
        case 'j': nthr = atoi(optarg); break;
        case 'o': out = optarg; break;
        case 'N': noraw = 1; break;
        case 'p': pipe_out = 1; break;
        case 'c': changed = 1; break;
        case 'R': rt_prio = 10; break;
        default: return 2;
        }
    }
    if (!out && !pipe_out) {
        fprintf(stderr, "vramcap: record wants -o OUT, -p, or both\n");
        return 2;
    }
    x &= ~15;                       /* whole 64-byte lines */
    w = (w + 15) & ~15;
    if (step < 1)
        step = 1;
    if (x < 0 || y < 0 || w <= 0 || h <= 0 || x + w > W || y + h > H) {
        fprintf(stderr, "vramcap: region %d,%d %dx%d is outside the %dx%d plane\n", x, y, w, h, W, H);
        return 2;
    }
    const uint8_t *maps[2] = { map_bar(0), map_bar(1) };
    if (!maps[0] && !maps[1])
        return 1;
    int bw = 0, bm = 0;
    double mb;
    fastest(maps, &bw, &bm, &mb, 120, 0);

    int rows = (h + step - 1) / step;
    size_t rowb = (size_t)w * 4, fb = rowb * rows;
    uint8_t *bufs[2] = { aligned_alloc(64, fb), aligned_alloc(64, fb) };
    if (!bufs[0] || !bufs[1])
        return 1;
    struct team t = { .base = maps[bw], .m = bm, .x = x, .y = y, .rows = rows, .step = step, .rowb = rowb };
    t.buf = bufs[0];
    if (nthr <= 0) {                /* the fastest of 1, 2, 4 and 8, briefly: the highest wins */
        double bf = 0;
        const int ns[] = { 1, 2, 4, 8 };
        for (size_t i = 0; i < 4; i++) {
            double f = team_rate(&t, ns[i], 400);
            if (f > bf) {
                bf = f;
                nthr = ns[i];
            }
        }
    }
    FILE *raw = NULL, *tf = NULL;
    char p[1024];
    if (out) {
        snprintf(p, sizeof p, "%s.raw", out);
        raw = noraw ? NULL : fopen(p, "wb");
        snprintf(p, sizeof p, "%s.times", out);
        tf = fopen(p, "w");
        if ((!raw && !noraw) || !tf) {
            fprintf(stderr, "vramcap: cannot write %s.*: %s\n", out, strerror(errno));
            return 1;
        }
        if (raw)
            setvbuf(raw, NULL, _IOFBF, 8 << 20);
    }
    signal(SIGINT, on_int);
    signal(SIGTERM, on_int);
    signal(SIGPIPE, on_int);
    fprintf(stderr, "vramcap: %dx%d at %d,%d, every %d row(s), %s with %s, %d thread(s)%s%s, %.0f s; Ctrl-C stops\n",
            w, h, x, y, step, tag[bw], mname[bm], nthr, rt_prio ? ", real-time" : "",
            changed ? ", changed frames only" : "", secs);
    if (team_start(&t, nthr))
        return 1;
    uint64_t start = now_ns(), end = start + (uint64_t)(secs * 1e9);
    long nread = 0, nwritten = 0;
    int cur = 0;
    while (!stop && now_ns() < end) {
        t.buf = bufs[cur];
        uint64_t t0 = now_ns();
        team_frame(&t);
        uint64_t t1 = now_ns();
        nread++;
        if (changed && nwritten && !memcmp(bufs[cur], bufs[cur ^ 1], fb))
            continue;               /* the same picture: it holds */
        if (raw && fwrite(bufs[cur], 1, fb, raw) != fb) {
            fprintf(stderr, "vramcap: write failed: %s\n", strerror(errno));
            break;
        }
        if (pipe_out && write_all(1, bufs[cur], fb)) {
            fprintf(stderr, "vramcap: the pipe closed\n");
            break;
        }
        if (tf)
            fprintf(tf, "%.3f %.3f\n", (t0 - start) / 1e6, (t1 - start) / 1e6);
        nwritten++;
        cur ^= 1;
    }
    team_stop(&t);
    double took = (now_ns() - start) / 1e9;
    if (raw)
        fclose(raw);
    if (tf)
        fclose(tf);
    if (out) {
        snprintf(p, sizeof p, "%s.info", out);
        FILE *inf = fopen(p, "w");
        if (inf) {
            fprintf(inf, "w=%d\nh=%d\nrows=%d\nstep=%d\nx=%d\ny=%d\nformat=bgr0\nframes=%ld\nread=%ld\n"
                         "seconds=%.3f\nfps=%.3f\nread_fps=%.3f\nthreads=%d\nchanged_only=%d\nmap=%s\n"
                         "method=\"%s\"\nmbps=%.1f\n",
                    w, h, rows, step, x, y, nwritten, nread, took, nwritten / took, nread / took, t.n,
                    changed, res[bw], mname[bm], nread * (double)fb / took / 1e6);
            fclose(inf);
        }
    }
    fprintf(stderr, "RECORD read=%ld (%.2f fps) written=%ld seconds=%.2f size=%dx%d step=%d threads=%d "
                    "mbps=%.1f map=%s method=\"%s\"\n",
            nread, nread / took, nwritten, took, w, rows, step, t.n, nread * (double)fb / took / 1e6,
            res[bw], mname[bm]);
    return 0;
}

int main(int argc, char **argv)
{
    if (getenv("VRAMCAP_DEV"))
        dev = getenv("VRAMCAP_DEV");
    geometry();
    if (argc >= 2 && !strcmp(argv[1], "bench"))
        return cmd_bench();
    if (argc >= 2 && !strcmp(argv[1], "record"))
        return cmd_record(argc - 1, argv + 1);
    fprintf(stderr, "usage: vramcap bench\n"
                    "       vramcap record [-t SECS] [-r X,Y,W,H] [-s STEP] [-j N] [-o OUT] [-N] [-p] [-c] [-R]\n");
    return 2;
}
