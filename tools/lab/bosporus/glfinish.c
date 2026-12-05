/* glfinish.c -- make glFlush() wait for the drawing to finish.
 * SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
 *
 * Hyprland before 0.57.0 decides whether it renders in software by looking for
 * "llvmpipe" in the KMS driver's name. On a display-only card that name is the
 * card's (mgag200, ast, virtio_gpu, simpledrm), so the test never matches, and
 * Hyprland ends each frame with glFlush() where it meant glFinish(). llvmpipe's
 * glFlush() only queues the frame to its rasterizer threads; Hyprland commits
 * the buffer at once, and the kernel copies a buffer that still holds the frame
 * drawn into it two or three frames ago. That is the ping-pong.
 * Upstream: hyprwm/Hyprland#16343 (27 Sep 2026), first in v0.57.0.
 *
 * Preloaded into Hyprland only (03-fix.sh), this glFlush() is glFinish(),
 * which is what Hyprland >= 0.57 calls on llvmpipe. */
#define _GNU_SOURCE
#include <dlfcn.h>

static void (*real_glFinish)(void);

void glFlush(void)
{
    if (!real_glFinish)
        real_glFinish = (void (*)(void))dlsym(RTLD_NEXT, "glFinish");
    if (real_glFinish)
        real_glFinish();
}
