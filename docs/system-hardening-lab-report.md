# Update and Lock Down: PHP, Node and Python on the Bench, and What the Install Base Should Shed

*Paul Richeson · Lab Report — IEEE Format · 23 October 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on a Mac: the "bench",
host `saskatchewan`. 23 October 2026. The review was done by the author with
an AI coding assistant (Claude) in one terminal on the bench, as an
unprivileged user; the one root-only reading (`sshd -T`) was taken by the
author through `doas`. Nothing on the machine or in the repository was changed
during it. Section VI is the checklist; everything before it is the evidence
for each line.*

<!-- form:g1 -->

!html(copal-system-hardening/form/g1.html)

<!-- /form:g1 -->

Companions: `docs/integration-lab-report.md` (the bench with every catalog
entry installed); `docs/copal-store.md` [6] (the store and its sweeps);
`docs/backlog.md` [7] (where Section VIII's entries would go).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-system-hardening/form/seal.html)

**TL;DR.** PHP was already patched by an upgrade typed by hand the night before, but Node's 24.22.1 security release reached Alpine after it and still waits, because a daily job refreshes the index and never upgrades. Only sshd listens, and soundly; the risk is sixteen daemons installed by catalog sweeps and switched off, with no firewall behind them, and an eighteen-step checklist answers it.

**Question.** Did PHP need its security update, and what do PHP, Node and Python on the bench, and the install base behind it, need to be locked down?

**Summary.** On Copal's bench, an Alpine 3.24.3 aarch64 guest under UTM with 2,804 packages, the package index, the upstream feeds and each runtime's effective settings were read as an unprivileged user on 23 October 2026, and nothing was changed. PHP is already patched: an apk upgrade typed by hand at 20:22 UTC on 22 October took php83 from 8.3.33 to 8.3.36 and php85 from 8.5.10 to 8.5.12, which fix CVE-2026-109618 and CVE-2026-109619, two unauthenticated remote-code-execution flaws rated 9.2. Node is not: 24.22.1, the security release of 21 October with ten CVEs, four of them High, reached Alpine's index after that upgrade and waits, with the ada-libs 4.0.0 it needs. Python 3.14.9 is not yet in Alpine, but its main fix, dropping the compromised emSign CA, already arrived in ca-certificates 20261020. The gap is the process: a daily job at 09:00 UTC refreshes the index and never upgrades. Two PHP runtimes are installed where one was asked for, because Composer depends on php85, and one pip package, pyadi-iio 0.0.21, sits where apk cannot see it. Only sshd listens, on TCP 22, and its configuration is sound; six more lines would narrow what a stolen key can do. The risk is what is switched off: sixteen daemons from catalog sweeps, each one command from listening, with no firewall running, and iiod enabled and crashing on a VM with no IIO hardware. The report ends with an eighteen-step checklist, ten suggested removals and eight backlog entries; none of it has been run.

!html(copal-system-hardening/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later work changed parts of this story, though no record says the checklist was run. On 29 October, orrery's *Two Copal Machines Join the Fleet* gave the fleet's eight Linux machines, five of them Copal, an upgrade daily and at boot (fleet-auto-update.sh; on Alpine, busybox crond at 2:00): a cadence by timer, which Section V declines for the machine the author develops on, where step 4 proposes an announcement instead; the bench, a guest under UTM, is not among the eight machines it lists. On 1 November, *A Dead Clock Battery and an Expired Certificate* saw the per-source penalties that Section IV-E counts as holding cut both ways: each refusal of an expired operator certificate cost the Mac's address a penalty in OpenSSH 10.3, and sshd dropped its connections, the fleet keeper's among them, 104, 26 and 6 times on the three Copal machines. And as of copal's main branch on 5 December, copal-prep.sh has none of the repo steps: the Languages row still installs php83, Copal's managed sshd block has none of step 12's six lines, build_npm still runs npm ci --no-audit with no audit after it, stage 14 still enables iiod without looking for IIO hardware and still installs pyadi-iio with pip --break-system-packages, and docs/backlog.md has no SEC entries. The file has grown to 39,954 lines, so the line numbers cited here have moved: the Languages row now stands at line 4790.

<!-- /form:update -->

**Abstract.** The question was whether PHP needed its security update, and what PHP, Node
and Python need to be hardened. **PHP is already patched.** Last night's
manual `apk upgrade --available` (22 October, 20:22 UTC) took php83 from
8.3.33 to 8.3.36 and php85 from 8.5.10 to 8.5.12, the releases PHP published
on 21 October. They fix CVE-2026-109618 and CVE-2026-109619 ("PHP2Shell"),
two unauthenticated remote-code-execution flaws rated 9.2 that affect PHP
serving web requests. **Node is not patched.** Node 24.22.1, the security
release of 21 October (ten CVEs across the lines, four High, including a TLS
hostname-check bypass), reached Alpine's index after that upgrade. It is
waiting, along with the `ada-libs` 4.0 it now links against. Python 3.14.9,
an expedited security release, is not yet in Alpine. Its main fix, dropping
the compromised eMudhra/emSign CA, already reached the bench through
`ca-certificates` 20261020. The real gap is the process, not any one
package: a daily job refreshes the index but never upgrades, so a fix waits
until somebody types the command. The machine's exposure is small: **only
sshd listens**, and its configuration is sound. The risk is what is installed
but switched off: sixteen daemons from catalog sweeps (Samba, MariaDB,
darkhttpd, dnsmasq, Syncthing, rsyncd, OctoPrint and others), each one
`rc-update add` away from a listener with a stock configuration, with no
firewall running behind them. One service, iiod, is enabled at boot and
crashing on a machine with no hardware for it. The report ends with an
eighteen-line checklist and a table of removals.

<!-- form:g2 -->

!html(copal-system-hardening/form/g2.html)

<!-- /form:g2 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Paul works on a pretend computer that lives inside his Mac. The programs on it are like toys, and sometimes the people who make a toy send a fix for a part that could break. The fix for one toy, PHP, came just in time: someone put it in the night before. The fix for another toy, Node, came a little later, and it is still waiting, because the computer only reads the list of fixes every morning; it never puts them in by itself. The computer has only one door open, and that door has a good lock. But its cupboard holds sixteen more doors, closed but ready, each one switch away from opening, and no fence goes around the house. So the answer is a list of chores, done in order. (Figs. P1 and P2.)

!html(copal-system-hardening/form/pass1.html)

**For everyone.** The bench is a Copal machine: Alpine Linux 3.24.3, a guest under UTM on a Mac, with 2,804 packages. The author asked whether PHP needed its security update, and what PHP, Node and Python need to be hardened. Alpine's package manager, apk, refreshes its list of what is available every day at 09:00 UTC, but it upgrades only when someone types the command. The review, which only read, went in order: what is pending against that list; whether upstream calls each update a security fix; which settings each runtime really uses; and every service enabled, running or merely installed, traced to the catalog row that installed it. PHP was patched the night before. Node's security release waits. Python's main fix came in the certificate bundle. Only the SSH server listens, and it is sound. Sixteen daemons from the store's test sweeps sit one command from listening, with no firewall. The answer is an eighteen-step checklist, not yet run. (Figs. P3 and P4.)

!html(copal-system-hardening/form/pass2.html)

**For the engineer.** The parts: apk and its index on disk, /var/cache/apk/APKINDEX.*, refreshed by /sbin/apk update daily at 09:00 UTC; the feeds, Alpine's secdb, Node's dist index, php.net's release JSON and endoflife.date; the runtimes; sshd; and OpenRC. The pending set P holds every package p with I(p) < X(p), where I(p) is its installed version and X(p) the version in the index; apk's version command lists it. Of P, the feeds flag one security release: nodejs, 24.18.1 against 24.22.1, which needs ada-libs 4.0.0. A fix waits w = U − T, where T is when it reaches the bench's index and U the next apk upgrade; no job sets U. sshd keeps the first value it reads for each keyword, so Copal's managed block, first in sshd_config, decides: MaxAuthTries would go from 6 to 3, LoginGraceTime from 120 to 30 seconds. Listening now: L = 1, TCP 22; one rc-update add away: D = 16. (Figs. P5 and P6.)

!html(copal-system-hardening/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-system-hardening/form/map1.html)

<!-- /form:map1 -->

1. Establish, from the package index and upstream feeds rather than from
   memory, which security updates are outstanding for PHP, Node and Python.
2. Read each runtime's effective configuration and name what to harden.
3. List every service the bench enables, every port it listens on, and
   every daemon installed but not enabled.
4. Trace each daemon back to the catalog row that installed it, so the
   suggestions apply to the install base and not only to this machine.
5. Write it as a checklist that can be run top to bottom.

<!-- form:s1 -->

!html(copal-system-hardening/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-system-hardening/form/map2.html)

<!-- /form:map2 -->

- **The bench**: Alpine 3.24.3, aarch64, 2,804 packages. Repositories: v3.24
  main and community, edge/testing tagged `@testing`.
- **PHP**: php83 8.3.36 (with phar, openssl, dev, pecl-xdebug), php85 8.5.12
  (with curl, iconv, mbstring, openssl, phar, zip), composer 2.10.3.
- **Node**: nodejs 24.18.1, npm 11.12.1; one global package, Claude Code,
  under the per-user prefix `~/.npm-global`.
- **Python**: python3 3.14.8, 391 `py3-*` packages.
- **OpenSSH** as packaged, with Copal's managed block at the top of
  `/etc/ssh/sshd_config` [1].
- **Feeds**, fetched 23 October 2026: Alpine secdb for v3.24 main and
  community [2], `nodejs.org/dist/index.json` [3], php.net's release JSON for
  8.3 and 8.5 [4], and endoflife.date for PHP, Node and Python [5].
- **copal** at `514465c`: `copal-prep.sh` (37,310 lines), `playbooks/`.

<!-- form:s2 -->

!html(copal-system-hardening/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-system-hardening/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-system-hardening/form/s3.html)

<!-- /form:s3 -->

### A. Pending, from the index

`apk version -l '<'` compares what is installed with the index on disk. The
index is only as current as the last `apk update`, so its age was checked
first: `/var/cache/apk/APKINDEX.*` dated 23 October 02:00 local (09:00 UTC).
`/var/log/apk.log` gave the history: who ran what, and when.

<!-- form:s4 -->

!html(copal-system-hardening/form/s4.html)

<!-- /form:s4 -->

### B. Fixed, from upstream

The pending list says that a newer build exists, not whether it fixes a
security problem. So each runtime was checked against its own project:
Node's index flags security releases, php.net names the latest release per
branch, and Alpine's secdb maps each package release to the CVEs it fixes.

<!-- form:s5 -->

!html(copal-system-hardening/form/s5.html)

<!-- /form:s5 -->

### C. Configuration, as the runtime sees it

`php83 -i` and `php85 -i` report the values in force, not what a file says.
`sshd -T` does the same for sshd. It needs the host keys, so the author ran
it under `doas`.

<!-- form:s6 -->

!html(copal-system-hardening/form/s6.html)

<!-- /form:s6 -->

### D. Services: enabled, running, installed

`rc-update show -v` gives the runlevels, `rc-status -a` the state, and
`netstat -tulpn` the listeners. Every script in `/etc/init.d` that is in no
runlevel was resolved to its package with `apk info -W`. Each package was
then traced to its catalog row in `copal-prep.sh`.

<!-- form:s7 -->

!html(copal-system-hardening/form/s7.html)

<!-- /form:s7 -->

### E. Limits

Without root, two readings were out of reach: the daily Lynis report
(`/var/log/lynis-report.dat`, mode 0640) and root's crontab. Both are steps
in Section VI.

<!-- form:s8 -->

!html(copal-system-hardening/form/s8.html)

<!-- /form:s8 -->

## IV. Results

<!-- form:map4 -->

!html(copal-system-hardening/form/map4.html)

<!-- /form:map4 -->

<!-- form:s9 -->

!html(copal-system-hardening/form/s9.html)

<!-- /form:s9 -->

### A. Updates

| Package | Installed | Available | Security? | Source |
|---|---|---|---|---|
| php83 | 8.3.36 | — | done 22 Oct: CVE-2026-109618, -109619 (unauth. RCE, 9.2) | secdb, php.net, [8] |
| php85 | 8.5.12 | — | done 22 Oct, current upstream | php.net |
| composer | 2.10.3 | — | current; last listed fix 2.9.8 | secdb |
| **nodejs** | **24.18.1** | **24.22.1** | **yes: Node security release, 21 Oct; TLS hostname bypass, DNS, Brotli** | nodejs.org, [9] |
| ada-libs | 3.3.0 | 4.0.0 | needed by nodejs 24.22.1 (`libada.so.4`) | apk |
| cups-libs, cups-dev | 2.4.19-r0 | 2.4.19-r1 | rebuild; unknown | apk |
| dotnet-bash-completion | 9.0.122 | 10.0.303 | no | apk |
| python3 | 3.14.8 | — (upstream 3.14.9) | upstream security release 21 Oct; not yet in Alpine | python.org [10] |
| ca-certificates | 20261020 | — | done 22 Oct: no emSign roots in the bundle | apk, [11] |

How the updates arrive: an `/sbin/apk update` runs every day at 09:00 UTC,
and the only `apk upgrade` in the log is the one typed by hand at 20:22 UTC
on 22 October. Node's fix entered the index nine hours later. *[Correction, 8 December 2026: Nine hours does not follow from the times given here. The bench's index is refreshed only by the daily job at 09:00 UTC, and the first run after the 20:22 UTC upgrade of 22 October was at 09:00 UTC on 23 October, 12 h 38 min later. The report gives no time for Node's arrival in Alpine's own index, against which nine hours could be checked.]* Nothing
upgrades the bench on its own, which is a reasonable choice for a machine
the author is working on, as long as the upgrade has a cadence.

<!-- form:s10 -->

!html(copal-system-hardening/form/s10.html)

<!-- /form:s10 -->

<!-- form:b1 -->

!html(copal-system-hardening/form/b1.html)

<!-- /form:b1 -->

Support windows, from [5]: PHP 8.3 has been security-only since 31 December
2025 and reaches end of life on 31 December 2027. PHP 8.5 has active support
to the end of 2027. Node 24 is LTS to April 2028. Node 26 becomes LTS on 28
October 2026, five days from now, and Alpine already ships it as
`nodejs-current` 26.5.1. Python 3.14 runs to October 2030.

<!-- form:g3 -->

!html(copal-system-hardening/form/g3.html)

<!-- /form:g3 -->

### B. PHP

**Two PHP runtimes are installed where one was asked for.** The catalog
row `Languages|PHP 8.3 + Composer + Xdebug` (`copal-prep.sh:4299`) installs
php83, but Alpine 3.24's `composer` depends on php85. The install therefore
brings in a second interpreter, with its own `php.ini` and `conf.d`, which
appears nowhere in `/etc/apk/world`, and which runs Composer. Xdebug is
loaded only in php83 (`/etc/php83/conf.d/50_xdebug.ini`), so Composer
always runs without the debugger. Alpine 3.24 ships `php85-pecl-xdebug`
3.5.3, so the whole row can move to 8.5.

<!-- form:s11 -->

!html(copal-system-hardening/form/s11.html)

<!-- /form:s11 -->

Effective settings, identical in both:

| Setting | Value | Verdict |
|---|---|---|
| `display_errors` | Off | good |
| `allow_url_include` | Off | good |
| `expose_php` | **On** | turn off: harmless on the CLI, a version banner behind a server |
| `allow_url_fopen` | **On** | keep on the CLI (Composer and scripts fetch with it); off for any served PHP |
| `disable_functions` | none | leave on the CLI; set for any served PHP |
| `open_basedir` | none | as above |

Xdebug itself is configured well: `start_with_request=trigger` and
`client_host=127.0.0.1`, so it connects only when asked, and only to this
machine.

<!-- form:g4 -->

!html(copal-system-hardening/form/g4.html)

<!-- /form:g4 -->

<!-- form:b2 -->

!html(copal-system-hardening/form/b2.html)

<!-- /form:b2 -->

What this means in practice: nothing on the bench serves PHP. There is no
php-fpm and no web server in a runlevel, so PHP's exposure is the code it is
asked to run, chiefly the packages Composer fetches. The useful hardening is
one runtime, kept current, plus `composer audit` on every project that has a
lockfile. Locking down `php.ini` matters the day a web server is installed,
and the checklist puts it in a drop-in file ready for that day.

<!-- form:g5 -->

!html(copal-system-hardening/form/g5.html)

<!-- /form:g5 -->

### C. Node

The 24.22.1 security update is outstanding. Install it, together with
ada-libs 4.0.0, in one `apk upgrade`. Of its fixes, the TLS hostname-check
bypasses and the DNS NUL truncation are in Node's own code and reach the
bench only through this package. The Brotli decoder flaw, CVE-2026-111497,
is in the bundled `deps/brotli`. Alpine builds Node against the shared
`brotli-libs` instead (`ldd /usr/bin/node` shows `libbrotlidec.so.1`), so
for that one the bench depends on `brotli-libs`, at 1.2.1. One analysis
lists upstream Brotli below 1.2.1 as affected, but its severity is
disputed [9]. Upgrading anyway is the answer for every one of them.

<!-- form:s12 -->

!html(copal-system-hardening/form/s12.html)

<!-- /form:s12 -->

<!-- form:b3 -->

!html(copal-system-hardening/form/b3.html)

<!-- /form:b3 -->

What already holds: npm's global prefix is per user (`~/.npm-global`,
written by stage 7, `copal-prep.sh:9804`), so `npm install -g` never runs as
root. The only global package is Claude Code. There is nothing under
`/usr/lib/node_modules` except npm itself.

<!-- form:g6 -->

!html(copal-system-hardening/form/g6.html)

<!-- /form:g6 -->

What is missing: the workshop's project builder runs `npm ci --no-audit
--no-fund` (`copal-prep.sh:9518`). `--no-audit` keeps the build quiet, but it
also means a project's known-vulnerable dependencies are never reported.
Running `npm audit --omit=dev` afterwards, as a report, restores that without
failing the build.

<!-- form:g7 -->

!html(copal-system-hardening/form/g7.html)

<!-- /form:g7 -->

### D. Python

Python 3.14.8 is the build Alpine 3.24 ships. Upstream's 3.14.9 (21 October)
is an expedited security release; its headline change is pip 26.2.2 with
certifi 2026.10.19, after the eMudhra/emSign CA key compromise [10], [11].
On the bench that part is already covered. Alpine's `py3-certifi` returns
the system bundle (`certifi.where()` is `/etc/ssl/certs/ca-certificates.crt`),
and that bundle comes from `ca-certificates` 20261020, installed last night,
which contains no emSign certificate. Venvs are different: a venv that
vendors its own pip and certifi does not use this bundle. Its pip needs
upgrading by hand. The rest of 3.14.9 waits for Alpine's package.

<!-- form:s13 -->

!html(copal-system-hardening/form/s13.html)

<!-- /form:s13 -->

Python is managed: Alpine marks
the system interpreter `EXTERNALLY-MANAGED`, so a plain `pip install` is
refused. Exactly one package in the system `site-packages` is owned by no
apk package: **pyadi-iio 0.0.21**. Stage 14 installs it with
`pip install --break-system-packages --no-deps`
(`copal-prep.sh:16753`). It sits where apk cannot see it, and nothing will
ever update it. The same stage already installs KiKit into its own venv
(`python3 -m venv --system-site-packages ~/.local/kikit`,
`copal-prep.sh:16424`). pyadi-iio should be installed the same way.

<!-- form:g8 -->

!html(copal-system-hardening/form/g8.html)

<!-- /form:g8 -->

### E. sshd

From the author's `sshd -T`:

**What holds.** `permitrootlogin no`, `passwordauthentication no`,
`kbdinteractiveauthentication no`, `permitemptypasswords no`,
`allowusers user`, `allowtcpforwarding no`, `x11forwarding no`,
`permittunnel no`, `gatewayports no`, `strictmodes yes`. The key exchange
leads with the post-quantum `mlkem768x25519-sha256`. Per-source penalties
are on.

<!-- form:g9 -->

!html(copal-system-hardening/form/g9.html)

<!-- /form:g9 -->

<!-- form:b4 -->

!html(copal-system-hardening/form/b4.html)

<!-- /form:b4 -->

**What to tighten.** None of these is a hole, since keys are the only way
in. Each narrows what an authenticated session, or a stolen key, can do:

<!-- form:g10 -->

!html(copal-system-hardening/form/g10.html)

<!-- /form:g10 -->

| Setting | Now | Suggest | Why |
|---|---|---|---|
| `allowagentforwarding` | yes | no | a compromised bench could use the Mac's agent |
| `allowstreamlocalforwarding` | yes | no | Unix-socket forwarding; TCP forwarding is already off |
| `permituserrc` | yes | no | `~/.ssh/rc` runs on every login |
| `maxauthtries` | 6 | 3 | |
| `logingracetime` | 120 | 30 | |
| `macs` | includes `hmac-sha1*`, `umac-64*` | drop those | |
| `subsystem sftp` | `internal-sftp` | decide | `copal-prep.sh:4049` records sftp as removed, yet it is still served |

The changes belong in Copal's managed block (`copal-prep.sh:8210`), which
already runs `sshd -t` before swapping the file in. Because it is first in
the file, its values win.

<!-- form:s14 -->

!html(copal-system-hardening/form/s14.html)

<!-- /form:s14 -->

### F. Services

**Listening:** TCP 22 on IPv4 and IPv6. Nothing else.

<!-- form:g11 -->

!html(copal-system-hardening/form/g11.html)

<!-- /form:g11 -->

**Enabled at boot (default runlevel):** dbus, udev-postmount, bluetooth,
spice-vdagentd, seatd, chronyd, sshd, acpid, alsa, radbeeper, crond, iiod,
local.

<!-- form:g12 -->

!html(copal-system-hardening/form/g12.html)

<!-- /form:g12 -->

Three findings:

1. **iiod is enabled and crashed.** Stage 14 writes `/etc/init.d/iiod`
   (`copal-prep.sh:16655`) and adds it to the default runlevel. iiod serves
   a board's IIO devices to libiio clients on TCP 30431 with no
   authentication, and announces itself over mDNS when avahi runs. That is
   right on a Pluto or an M2K bench board. On a VM with no IIO hardware it
   crashes at every boot, and if it ever stays up, it listens on all
   interfaces. Take it out of the runlevel on any machine that is not an
   instrument host.
2. **bluetooth is enabled on a VM.** It does no harm, but it does nothing
   either.
3. **`/etc/init.d/radbeeper.bak`**, dated 17 September, is a leftover from
   the radbeeper de-embedding and is owned by no package. Delete it.

<!-- form:g13 -->

!html(copal-system-hardening/form/g13.html)

<!-- /form:g13 -->

<!-- form:b5 -->

!html(copal-system-hardening/form/b5.html)

<!-- /form:b5 -->

**No firewall is running.** `ufw` and `iptables` are installed (the catalog
row `Security|ufw`, `copal-prep.sh:4229`). Neither is in a runlevel. With one
listener this costs nothing today. It is the net under every daemon in IV-G.

<!-- form:s15 -->

!html(copal-system-hardening/form/s15.html)

<!-- /form:s15 -->

### G. Installed, not enabled

These init scripts are in no runlevel. Each one listens on the network if
started:

| Daemon | Listens | Catalog row |
|---|---|---|
| samba | 139, 445 | `Sharing\|Samba`, :4236 |
| mariadb | 3306 | (dependency of a store sweep) |
| darkhttpd | 80/8080 | `Sharing\|darkhttpd`, :4235 |
| gmnisrv | 1965 | `Smallweb\|gmnisrv`, :4291 |
| dnsmasq | 53, 67 | (dependency) |
| rsyncd | 873 | `Sharing\|rsync`, :4238 |
| syncthing | 22000, 8384 | `Sharing\|Syncthing`, :4233 |
| octoprint | 5000 | (store) |
| mpd | 6600 | `Media\|MPD`, :4139 |
| gpsd | 2947 | (dependency) |
| avahi-daemon | 5353/udp | (dependency) |
| clamd | socket | `Security\|ClamAV`, :4224 |
| suricata | — (sniffs) | `Security\|Suricata`, :4227 |
| fail2ban | — | `Security\|fail2ban`, :4228 |
| lxc, waydroid-container | bridges | `Emulation\|Waydroid`, :30646 |
| x11vnc | 5900 (no init script, run by hand) | `Tools\|x11vnc`, :4255 |

The full-monty bundle (`playbooks/bundles/full-monty.list`) contains none of
these. They are on the bench because the store sweeps installed every row to
test it (see [6]). An installed, stopped daemon is not an open port. But it
is a binary that `apk upgrade` has to keep patched, and a service one
command away from listening with Alpine's default configuration. Default
configurations are written to work, not to be safe.

<!-- form:s16 -->

!html(copal-system-hardening/form/s16.html)

<!-- /form:s16 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-system-hardening/form/map5.html)

<!-- /form:map5 -->

The worry that started this, PHP's security release, was answered by an
upgrade that had already run. That is luck rather than process: Node's
security release arrived in the same week and missed the upgrade by nine
hours. *[Correction, 8 December 2026: See the correction in Section IV-A: by the times the report gives, the bench's next index refresh came 12 h 38 min after the upgrade.]* The bench updates its index daily and its packages only when someone
remembers. The cheapest fix is a habit, not a timer: the daily job already
knows what is pending, so let it say so. Automatic upgrades on the machine
the author develops on would trade one risk for another.

<!-- form:s17 -->

!html(copal-system-hardening/form/s17.html)

<!-- /form:s17 -->

<!-- form:b6 -->

!html(copal-system-hardening/form/b6.html)

<!-- /form:b6 -->

On language runtimes, "harden PHP, Node and Python" means less than it
sounds like on a desktop, because none of them is serving anything. Each one
runs code the author chose to run. The exposure is the dependencies that
code pulls in: Composer packages, npm packages, and the one pip package that
apk cannot see. So the hardening is about the dependency tools: one PHP, not
two; `composer audit` and `npm audit` reports; pip only inside venvs. The
`php.ini` lock-down is worth writing now as a drop-in, so it is in place
before any web server is installed rather than added after.

<!-- form:g14 -->

!html(copal-system-hardening/form/g14.html)

<!-- /form:g14 -->

Most of the risk is in what is installed and switched off. Sixteen daemons
were installed to prove that their catalog rows work. That proof is done.
For the install base the lesson is about the catalog, not this machine: a
row that installs a network listener should say so, and the store should
offer the firewall alongside it.

<!-- form:g15 -->

!html(copal-system-hardening/form/g15.html)

<!-- /form:g15 -->

## VI. The checklist

<!-- form:map6 -->

!html(copal-system-hardening/form/map6.html)

<!-- /form:map6 -->

Run on the bench, as the author, in order. Steps marked **repo** are changes
to `copal-prep.sh` that carry the result to every Copal install. Nothing here
has been run.

<!-- form:s18 -->

!html(copal-system-hardening/form/s18.html)

<!-- /form:s18 -->

**Update**

1. `doas apk update && doas apk upgrade --available`: brings Node 24.22.1 (do this first; it is the one open security release)
   and ada-libs 4.0.0. Then `node -v` should print `v24.22.1`.
2. `doas cat /var/log/lynis-report.dat | grep -E '^(hardening_index|warning)'`
   to read today's Lynis warnings, which this review could not.
3. `doas crontab -l` to confirm what the 09:00 UTC job runs.
4. **repo**: have that daily job write a `pending:` line (`apk version -l
   '<'`, with security releases first) somewhere the desktop shows it, so a
   fix like Node's is announced rather than discovered.

<!-- form:g16 -->

!html(copal-system-hardening/form/g16.html)

<!-- /form:g16 -->

<!-- form:b7 -->

!html(copal-system-hardening/form/b7.html)

<!-- /form:b7 -->

**PHP**

5. **repo**: move the Languages row to one runtime: `php85 php85-phar
   php85-openssl php85-pecl-xdebug composer`. Point `dev_write_php_config`
   (`copal-prep.sh:12906`) at `/etc/php85`, and update the `php83` lines in
   the guide text (`:10370`, `:11221`).
6. On the bench: `doas apk del php83 php83-dev php83-doc php83-openssl
   php83-pecl-xdebug php83-phar`, then `doas apk add php85-pecl-xdebug`.
7. `doas tee /etc/php85/conf.d/90_copal.ini` containing `expose_php = Off`.
   Also write, commented out and labeled *for served PHP*, the lines
   `allow_url_fopen = Off`, `disable_functions = exec,passthru,shell_exec,
   system,proc_open,popen`, `open_basedir = /srv/www:/tmp` and
   `session.cookie_httponly = 1`.
8. `composer audit` in every project with a `composer.lock`.

<!-- form:g17 -->

!html(copal-system-hardening/form/g17.html)

<!-- /form:g17 -->

**Node**

9. **repo**: after `npm ci --no-audit` in `build_npm`
   (`copal-prep.sh:9518`), run `npm audit --omit=dev || true` as a report.
10. Before 2027, decide whether to follow Node 26 LTS (`nodejs-current`).
    No action is needed now; 24 is supported to April 2028.

<!-- form:g18 -->

!html(copal-system-hardening/form/g18.html)

<!-- /form:g18 -->

**Python**

11. `doas python3 -m pip uninstall --break-system-packages pyadi-iio`.
    **repo**: install it in a venv the way KiKit is installed
    (`copal-prep.sh:16424`, `:16753`).

<!-- form:g19 -->

!html(copal-system-hardening/form/g19.html)

<!-- /form:g19 -->

**sshd**

12. **repo**: add these lines to the managed block (`copal-prep.sh:8210`):
    `AllowAgentForwarding no`, `AllowStreamLocalForwarding no`,
    `PermitUserRC no`, `MaxAuthTries 3`, `LoginGraceTime 30`,
    `MACs hmac-sha2-256-etm@openssh.com,hmac-sha2-512-etm@openssh.com,umac-128-etm@openssh.com`.
    Then re-run the stage and check `doas sshd -T` against IV-E.
13. Decide on `Subsystem sftp`: drop it, or record in `:4049` that
    `internal-sftp` is intended.

<!-- form:g20 -->

!html(copal-system-hardening/form/g20.html)

<!-- /form:g20 -->

<!-- form:b8 -->

!html(copal-system-hardening/form/b8.html)

<!-- /form:b8 -->

**Services**

14. `doas rc-update del iiod default` on the bench. **repo**: stage 14 should
    enable iiod only when `/sys/bus/iio/devices` is not empty.
15. `doas rc-update del bluetooth default` on the bench (a VM).
16. `doas rm /etc/init.d/radbeeper.bak`.
17. Firewall: `doas ufw default deny incoming && doas ufw allow 22/tcp &&
    doas ufw enable && doas rc-update add ufw default`. **repo**: offer this
    whenever the store installs a row from IV-G.
18. Remove the sweep daemons, per Section VII.

<!-- form:g21 -->

!html(copal-system-hardening/form/g21.html)

<!-- /form:g21 -->

## VII. Suggested removals (bench)

<!-- form:map7 -->

!html(copal-system-hardening/form/map7.html)

<!-- /form:map7 -->

| Remove | Why | Command |
|---|---|---|
| php83 and its five companions | duplicate runtime; Composer uses php85 | step 6 |
| mariadb, mariadb-openrc | database server, nothing uses it | `doas apk del mariadb` |
| samba, samba-server | SMB server; the UTM share already does this job | `doas apk del samba samba-server` |
| darkhttpd, gmnisrv | servers for a capsule/site not hosted here | `doas apk del darkhttpd gmnisrv` |
| dnsmasq | DNS/DHCP server on a guest that gets both from UTM | `doas apk del dnsmasq` (if no dependent objects) |
| octoprint | 3D-printer server, no printer | `doas apk del octoprint` |
| suricata, clamav-daemon, freshclam | heavy, unconfigured, unscheduled; Lynis already audits daily | `doas apk del suricata clamav-daemon freshclam` |
| gpsd | no GPS | `doas apk del gpsd` (if no dependent objects) |
| waydroid, lxc | Android container stack, unused on the bench | `doas apk del waydroid` |
| dotnet-bash-completion | only thing pending a major version, for a runtime not otherwise used | `doas apk del dotnet-bash-completion` |

<!-- form:s19 -->

!html(copal-system-hardening/form/s19.html)

<!-- /form:s19 -->

Keep: sshd, chronyd, crond, spice-vdagentd, seatd, acpid, alsa, radbeeper;
ufw (enable it); fail2ban (harmless stopped, useful if passwords ever
return); syncthing, rsync, mpd (clients the author uses; just not their
daemons at boot).

<!-- form:g22 -->

!html(copal-system-hardening/form/g22.html)

<!-- /form:g22 -->

Where `apk del` refuses because another package depends on the target, the
refusal names that package, and the row is kept. Nothing here has been
removed.

<!-- form:g23 -->

!html(copal-system-hardening/form/g23.html)

<!-- /form:g23 -->

## VIII. Proposed backlog entries

<!-- form:map8 -->

!html(copal-system-hardening/form/map8.html)

<!-- /form:map8 -->

Not yet written to `docs/backlog.md` [7]:

- **SEC-1** Daily job announces pending updates, security first (step 4).
- **SEC-2** Languages row: PHP 8.5 only, Xdebug on 8.5 (step 5).
- **SEC-3** `90_copal.ini` drop-in with the served-PHP lines (step 7).
- **SEC-4** `npm audit` report after `npm ci` (step 9).
- **SEC-5** pyadi-iio into a venv (step 11).
- **SEC-6** sshd managed block, six more lines; decide on sftp (12, 13).
- **SEC-7** iiod only when IIO hardware is present (step 14).
- **SEC-8** Store marks rows that ship a listener and offers ufw (step 17).

<!-- form:s20 -->

!html(copal-system-hardening/form/s20.html)

<!-- /form:s20 -->

## IX. Addendum: checked against the web (23 October 2026)

<!-- form:map9 -->

!html(copal-system-hardening/form/map9.html)

<!-- /form:map9 -->

At the author's request, the findings were checked against published
advisories the same day. The corrections above are folded in. What changed:

- **PHP**: confirmed, and more serious than first stated. 8.3.36 and 8.5.12
  are the 21 October releases for "PHP2Shell", two unauthenticated RCEs
  rated 9.2, with proofs of concept circulating [8]. They affect PHP
  serving web requests, which the bench does not do. It was patched on
  22 October anyway.
- **Node**: confirmed outstanding. The release is dated 21 October, not 20
  (the dist index carries the build date). Researchers reported code
  execution against the official Linux arm64 build of 24.22.0, the bench's
  architecture, although through the bundled Brotli, which Alpine's build
  does not use [9].
- **Python**: corrected. 3.14.9 *is* a security release. Its CA fix is
  already on the bench via the system bundle, as IV-D now says. The rest
  waits for Alpine.
- **Node 26**: LTS on 28 October 2026 confirmed [5].
- **Composer and `allow_url_fopen`**: Composer fails without it [12], which
  supports keeping it on for the CLI (IV-B).
- **iiod**: the port (30431) and the lack of authentication could not be
  confirmed from a published source in this pass. They rest on libiio's
  behavior as generally described. Read `iiod --help` and libiio's
  documentation before relying on IV-F item 1. The recommendation stands
  either way, because the service crashes on hardware that is not there.

<!-- form:s21 -->

!html(copal-system-hardening/form/s21.html)

<!-- /form:s21 -->

<!-- form:data -->

## Test Data and Simulations

Everything was read on 23 October 2026 in one terminal on the bench, as an unprivileged user; the one root-only reading, sshd -T, was taken through doas, and nothing was changed. Pending updates came from apk's version command, against an index dated 09:00 UTC that morning, and the history from /var/log/apk.log; each was then checked against Alpine's secdb, Node's dist index, php.net's release JSON and endoflife.date, fetched that day, and again against published advisories the same day (Section IX). Effective settings came from php83 -i, php85 -i and sshd -T; services from rc-update show -v, rc-status -a and netstat -tulpn; and each init script in no runlevel was traced with apk info -W to its package, then to its catalog row in copal-prep.sh.

| Package | Installed | Available | Security? |
|---|---|---|---|
| php83 | 8.3.36 | — | done 22 Oct: CVE-2026-109618 and CVE-2026-109619 (unauthenticated RCE, 9.2) |
| php85 | 8.5.12 | — | done 22 Oct, current upstream |
| nodejs | 24.18.1 | 24.22.1 | yes: Node security release, 21 Oct |
| ada-libs | 3.3.0 | 4.0.0 | needed by nodejs 24.22.1 |
| python3 | 3.14.8 | — (upstream 3.14.9) | upstream security release 21 Oct; not yet in Alpine |
| ca-certificates | 20261020 | — | done 22 Oct: no emSign roots in the bundle |

!html(copal-system-hardening/form/data.html)

Neither chart is a simulation, and the report runs no model forward. Fig. T1 is a replay of the counts in Sections IV-F and IV-G: one listener, thirteen services in the default runlevel, and sixteen daemons installed in no runlevel. Fig. T2 counts Section VI's eighteen steps by group; seven of them carry a repo change to copal-prep.sh.

<!-- /form:data -->

## References

[1] Copal Linux, "Copal ssh policy," `copal-prep.sh`, lines 8130–8251.

[2] Alpine Linux, "Security database," https://secdb.alpinelinux.org/v3.24/,
fetched 23 October 2026.

[3] Node.js, "Distribution index," https://nodejs.org/dist/index.json,
fetched 23 October 2026.

[4] The PHP Group, "Releases," https://www.php.net/releases/, branches 8.3
and 8.5, fetched 23 October 2026.

[5] endoflife.date, "PHP," "Node.js," "Python,"
https://endoflife.date/api/, fetched 23 October 2026.

[6] Copal Linux, "Copal Store," `docs/copal-store.md`, 2026.

[7] Copal Linux, "Backlog," `docs/backlog.md`, 2026.

[8] Snyk, "PHP fixes two critical unauthenticated RCE flaws,"
https://snyk.io/blog/php-patches-critical-unauthenticated-rces/, and Laravel
Forge, "PHP security advisory (CVE-2026-109618, CVE-2026-109619),"
https://laravel.com/forge/docs/knowledge-base/php-security-release-october-2026.

[9] Node.js, "Wednesday, October 21, 2026 Security Releases,"
https://nodejs.org/en/blog/vulnerability/october-2026-security-releases, and
"Node.js 24.22.1 (LTS)," https://nodejs.org/en/blog/release/v24.22.1;
Rescana, "Node2Shell," https://www.rescana.com/post/nodejs-cve-2026-111497-node2shell-brotli-rce-october-2026;
ikow, "brotli2crash," https://github.com/ikow/brotli2crash.

[10] Python Software Foundation, "Python 3.14.9,"
https://www.python.org/downloads/release/python-3149/.

[11] StepSecurity, "eMudhra / emSign CA Compromise: What Python, pip, and
CI/CD Users Need to Update,"
https://www.stepsecurity.io/blog/emudhra-emsign-ca-compromise-python-pip-ci-cd-update.

[12] M. Jacobs, "PHP composer installation fails: allow_url_fopen must be
enabled,"
https://ma.ttias.be/php-composer-installation-fails-file-could-not-be-downloaded-allow_url_fopen-must-be-enabled/.
