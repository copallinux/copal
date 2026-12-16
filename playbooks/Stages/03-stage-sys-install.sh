# shellcheck shell=sh
# playbook: stage-sys-install
# source:   copal
# origin:   stage
# stage:    3
# category: System
# step:     Move the root filesystem onto the card, or a disk of its own
# weight:   8
# levels:   server console medium full
# summary:  Moves the running system from RAM onto the disk, in Alpine's sys mode, and reboots into
#           it. The one stage that restarts the machine; the install carries on by itself
#           afterwards.

# ------------------------------------------- stage 3: move root onto ext4 ---
stage_sys_install() {
    say "Stage 3: move the root filesystem onto $P2"
    cat <<'MSG'
    Only worth doing if you want a desktop. The tmpfs root is about half of
    RAM (~200 MB here), which is too small to install X into -- `apk add`
    fails with ENOSPC while the card sits 99% empty. The limit is RAM, not
    storage.

    The cost: the system writes to the SD card in normal use from then on,
    and boot depends on the ext4 partition being healthy. The RAM-resident
    setup on p1 stays intact as a fallback.
MSG
    apkovl_exists || die "no saved configuration -- run stage 1 first (setup-disk copies the running config into the new root, so it must exist)"

    if sys_installed; then
        warn "cmdline.txt already has a root= -- this looks done already."
        confirm "Redo it? (reformats $P2, erasing the apk cache on it)" || { note "Skipped."; return 0; }
    fi

    # setup-disk runs `apk add --root /mnt linux-KFLAV alpine-base ...`, so it
    # installs the kernel over the network. No network, no kernel, no boot.
    require_network || return 1

    if ! is_pi_boot; then
        # A PC kernel flavour: lts on hardware, virt in a VM. Both are correct
        # here, and neither is an "rpi" flavour, so the Pi check below would
        # warn about a perfectly good system.
        case "$KFLAV" in
            lts|virt) note "kernel flavor: $KFLAV (PC) -- setup-disk will install linux-$KFLAV" ;;
            *) warn "unexpected kernel flavor '$KFLAV' for a PC." ;;
        esac
    else
    case "$KFLAV" in
        rpi*) : ;;
        *) warn "kernel flavor looks like '$KFLAV', not an rpi flavor."
           warn "setup-disk would install linux-$KFLAV, which may not boot here."
           confirm "Continue anyway?" || return 0 ;;
    esac
    fi

    # Root may go on a disk of its own instead of the stick or card. The
    # choice is put to the person at the keyboard even in automatic mode, and
    # confirmed by typing the disk's name -- see choose_root_target.
    #
    # On a Pi too, since 9 December (Paul, on a CM4 with an M.2 card: "we need
    # to allow those questions to be made"). There the card stays the boot
    # device -- the firmware reads only it -- so only root moves: P1 stays the
    # card's, the kernel and cmdline.txt stay on it, and setup-disk writes the
    # new disk's root= there. The removable-disk gate is the PC's: a Pi's card
    # is its boot device by design, not a stick left in by mistake.
    TGT_DISK=''; SWAP_DISK=''; SWAP_DEV=''
    # shellcheck disable=SC2034  # read by mount_existing_volumes, in the installer
    STICK_DISK=$DISKDEV
    rm -f "${COPAL_TMP:?}/disks"
    while :; do
        choose_root_target
        is_pi_boot && break
        _gate=0; removable_root_gate || _gate=$?
        case "$_gate" in
            0) break ;;
            2) TGT_DISK=''; SWAP_DISK=''; SWAP_GIB=0 ;;
            *) return 0 ;;
        esac
    done

    if [ -z "$TGT_DISK" ]; then
        [ -b "$P2" ] || die "$P2 not found"
        [ "$(fstype_of "$P2")" = ext4 ] || die "$P2 is not ext4 yet -- run stage 2 first"
        warn "about to ERASE $P2 and install a system onto it."
        ask "Type yes to proceed:"
        [ "$REPLY" = "yes" ] || { note "Aborted; nothing was erased."; return 0; }
    else
        # THE NVMe KEPT AWAKE ON A PI. Two Pis with the same drive (Samsung
        # MZALQ256HBJD, DRAM-less) stopped taking writes mid-install: pukaki
        # in stage 14, and yamdrok in this stage, twice, where the 'sync'
        # below then waited in state D with nothing moving and a pulled plug
        # left a root of empty files (9 December). The first suspects are the
        # two power savers that put the drive and its link to sleep between
        # bursts: the drive's own (APST) and the PCIe link's (ASPM L1, which
        # the kernel turns on for it). Both off from here, at run time, and
        # on the installed system by its cmdline.txt (below). Untested as the
        # cure: if the drive still stops, the watch on the sync says so.
        case "$TGT_DISK" in nvme*)
            if is_pi_boot; then
                for _q in /sys/class/nvme/nvme*/power/pm_qos_latency_tolerance_us; do
                    [ -w "$_q" ] && echo 0 > "$_q" 2>/dev/null
                done
                [ -w /sys/module/pcie_aspm/parameters/policy ] \
                    && echo performance > /sys/module/pcie_aspm/parameters/policy 2>/dev/null
                note "the NVMe's power saving is off for the install (APST, and PCIe ASPM: $(sed 's/.*\[\(.*\)\].*/\1/' /sys/module/pcie_aspm/parameters/policy 2>/dev/null))"
            fi ;;
        esac
        if is_pi_boot; then
            say "Partitioning /dev/$TGT_DISK: MBR, 2 GiB FAT32 (empty for now), the rest ext4"
        elif [ "$(firmware_mode)" = UEFI ]; then
            say "Partitioning /dev/$TGT_DISK: GPT, 2 GiB EFI, the rest ext4"
        else
            say "Partitioning /dev/$TGT_DISK: MBR (legacy BIOS), 2 GiB FAT32 boot, the rest ext4"
        fi
        prepare_root_disk "$TGT_DISK" \
            || die "could not partition /dev/$TGT_DISK -- nothing else was changed; the $(is_pi_boot && echo card || echo stick) still boots as before"
        note "boot  $TGT_P1 (FAT32, COPALBOOT)"
        note "root  $TGT_P2 (ext4, COPALROOT)"
        # From here on P2 is the new disk's, and on a PC P1 too, so the rest of
        # this stage -- the mounts, setup-disk, the root= in grub.cfg or
        # cmdline.txt -- is the same code the stick and card use. On a Pi P1
        # stays the card's: the firmware boots from nothing else, so the kernel
        # and cmdline.txt belong there. P2MNT stays the stick's or card's: its
        # apk-cache line is the one taken out of the new fstab below.
        if is_pi_boot; then
            P2=$TGT_P2
            note "the card's $P1 stays the boot partition; $TGT_P1 is left empty"
        else
            P1=$TGT_P1; P2=$TGT_P2
        fi
    fi
    if [ -n "$SWAP_DISK" ]; then
        say "Swap on /dev/$SWAP_DISK: ${SWAP_GIB} GiB"
        if prepare_swap_disk "$SWAP_DISK" "$SWAP_GIB"; then
            note "swap  $SWAP_DEV (${SWAP_GIB} GiB, COPALSWAP)"
        else
            warn "could not make swap on /dev/$SWAP_DISK -- carrying on without it"; SWAP_DEV=''
        fi
    fi

    say "Backing up the boot partition's configuration"
    # setup_raspberrypi_bootloader does
    #     echo "root=... modules=..." > "$mnt"/boot/cmdline.txt
    # -- a truncating overwrite. p1 is about to be mounted at /mnt/boot, so
    # that is the real cmdline.txt. Back it up first; it is the way back.
    mount -o remount,rw "$BOOT"
    if is_pi_boot; then
        cp "$BOOT/cmdline.txt" "$BOOT/cmdline.txt.bak"
        cp "$BOOT/config.txt" "$BOOT/config.txt.bak"
        CMDLINE_BEFORE=$(cat "$BOOT/cmdline.txt")
    else
        # The PC equivalent, and the file this stage will rewrite. Backed up for
        # the same reason: it is the way back to a machine that still boots.
        BOOTCFG="$BOOT/boot/grub/grub.cfg"
        [ -f "$BOOTCFG" ] || die "no $BOOTCFG -- was this card written by copal-prep.sh for a PC?"
        cp "$BOOTCFG" "$BOOTCFG.bak"
        CMDLINE_BEFORE="(grub.cfg, $(grep -c menuentry "$BOOTCFG") entries)"
    fi

    if [ -z "$TGT_DISK" ]; then
        is_mounted "$P2MNT" && umount "$P2MNT"
        mkfs.ext4 -F -L COPALROOT "$P2"
    fi

    say "Mounting the target: $P2 at /mnt, and p1 at /mnt/boot"
    mkdir -p /mnt
    mount "$P2" /mnt
    # The VideoCore firmware reads the kernel only from FAT, so setup-disk
    # refuses a non-vfat /boot on a Pi:
    #     supported_boot_fs() { ... if is_rpi; then supported=vfat; fi ... }
    # It works out what /boot *is* by looking for a mount at $mnt/boot and
    # falling back to the root device -- so without this mount the check sees
    # ext4 and aborts with "ext4 is not supported. Only supported are: vfat".
    #
    # p1 is already mounted at $BOOT. A second mount of the same device with
    # the same options shares one superblock, so the two views stay coherent.
    mkdir -p /mnt/boot
    mount "$P1" /mnt/boot

    # The new disk's EFI partition becomes a copy of the stick's boot
    # partition: GRUB, the diskless payload, answers.txt and the install's
    # own state (copal-auto, the log). After the reboot it is /boot, and the
    # install resumes from it without the stick. The stick is not changed, so
    # it still boots the diskless system if this goes wrong.
    if [ -n "$TGT_DISK" ] && ! is_pi_boot; then
        say "Copying the stick's boot partition onto $P1"
        cp -r "$BOOT"/. /mnt/boot/ || die "could not copy $BOOT onto $P1"
        BOOTCFG=/mnt/boot/boot/grub/grub.cfg
        cp "$BOOTCFG" "$BOOTCFG.bak"
        note "$(du -sh /mnt/boot 2>/dev/null | cut -f1) copied; grub.cfg on $P1 is the one rewritten below"
    fi

    say "Running setup-disk (this installs a kernel; it takes a while)"
    note "A 'WARNING: no kernel found' from mkinitfs here is expected and"
    note "harmless -- setup-disk installs the bootloader package on the"
    note "running diskless system, which has no kernel package of its own."
    if is_pi_boot; then
        setup-disk -k "$KFLAV" -m sys /mnt
    else
        # BOOTLOADER=none is setup-disk's own supported value for "install the
        # system, touch no bootloader". Without it setup-disk would run
        # grub-install, which writes to the MBR and to EFI NVRAM -- neither of
        # which is wanted here: this card already has a working GRUB on its ESP,
        # placed by copal-prep.sh, and the only thing that needs to change is the
        # text file it reads. Keeping setup-disk out of that is what makes this
        # stage reversible by restoring one file.
        BOOTLOADER=none setup-disk -k "$KFLAV" -m sys /mnt
    fi

    # setup-disk populated /mnt with `apk add --root /mnt`, so anything wrong
    # with the umask at that moment is now baked into the filesystem this
    # machine is about to boot from. Check it here, while /mnt is still
    # mounted and a wrong mode is one chmod away rather than a reinstall.
    fix_system_dir_modes /mnt
    ensure_user_home /mnt || true

    # ---- verify setup-disk actually did the job, rather than hoping --------
    say "Verifying the installed system"
    FAIL=0
    for f in /mnt/sbin/init /mnt/etc/fstab; do
        [ -e "$f" ] || { warn "missing $f"; FAIL=1; }
    done
    if [ -f "/mnt/boot/vmlinuz-$KFLAV" ]; then
        KPATH="vmlinuz-$KFLAV"; IPATH="initramfs-$KFLAV"
        note "ok -- kernel at $BOOT/$KPATH"
    elif [ -f "/mnt/boot/boot/vmlinuz-$KFLAV" ]; then
        KPATH="boot/vmlinuz-$KFLAV"; IPATH="boot/initramfs-$KFLAV"
        note "ok -- kernel at $BOOT/$KPATH"
    else
        warn "no vmlinuz-$KFLAV anywhere on the boot partition."
        warn "setup-disk could not install the kernel -- almost always network."
        FAIL=1
    fi
    ls -d /mnt/lib/modules/* >/dev/null 2>&1 || { warn "no /lib/modules in the new root"; FAIL=1; }

    if [ "$FAIL" = 1 ]; then
        say "Rolling back"
        if is_pi_boot; then
            cp "$BOOT/cmdline.txt.bak" "$BOOT/cmdline.txt"
            note "cmdline.txt restored; this Pi still boots the way it does now."
        else
            cp "$BOOTCFG.bak" "$BOOTCFG"
            note "grub.cfg restored; this machine still boots the way it does now."
        fi
        die "stage 3 did not complete. Transcript: $LOG"
    fi

    # ---- the CPU's microcode, handed to the kernel before the initramfs ----
    # A PC's CPU otherwise runs the microcode its BIOS carries, and a BIOS is
    # seldom updated: on 8 November saskatchewan's i7-13700F ran its BIOS's
    # 0x10f of March 2023, from before Intel's fix for the 13th Gen Vmin shift,
    # the instability that wears the chip out, while Alpine's intel-ucode
    # carried 0x137 (Paul: "these should be part of copal too"). The package
    # puts one image in /mnt/boot, the root of p1 beside the kernel, and the
    # grub.cfg below names it first on each installed entry's initrd line. Not
    # fatal: without it the machine boots as it would have.
    UCODE=
    if ! is_pi_boot; then
        case "$(sed -n 's/^vendor_id[[:space:]]*: //p' /proc/cpuinfo | head -n 1)" in
            GenuineIntel) _uc=intel-ucode ;;
            AuthenticAMD) _uc=amd-ucode ;;
            *) _uc= ;;
        esac
        if [ -n "$_uc" ]; then
            say "Installing the CPU's microcode ($_uc)"
            if apk --root /mnt add "$_uc" >>"$LOG" 2>&1 && [ -f "/mnt/boot/$_uc.img" ]; then
                UCODE="/$_uc.img "
                note "ok -- /$_uc.img, loaded before the kernel at every boot"
            else
                warn "could not install $_uc: the CPU keeps its BIOS's microcode."
                warn "Later: doas apk add $_uc, and /$_uc.img first on grub.cfg's initrd lines."
            fi
        fi
    fi

    # ---- point the firmware at the newly installed kernel -----------------
    # Stock config.txt has 'kernel=boot/vmlinuz-rpi', which is where the
    # diskless payload keeps it. setup-disk installed the kernel into
    # /mnt/boot, which IS the root of p1 -- a different path. Left alone, the
    # firmware would boot the old diskless kernel and initramfs against the
    # new root=, which does not work. config.txt includes usercfg.txt last,
    # and later directives win, so correct it there.
    if is_pi_boot; then
        say "Pointing config.txt at the installed kernel (via usercfg.txt)"
        touch "$BOOT/usercfg.txt"
        sed -i '/^# >>> copal-init.sh/,/^# <<< copal-init.sh/d' "$BOOT/usercfg.txt"
        cat >> "$BOOT/usercfg.txt" <<EOF
# >>> copal-init.sh managed block >>>
# setup-disk installed the kernel at the root of the boot partition, not in
# boot/ where the diskless payload kept it. These override config.txt.
kernel=$KPATH
initramfs $IPATH
# <<< copal-init.sh managed block <<<
EOF
        note "kernel=$KPATH"
        note "initramfs $IPATH"
    else
        # THE PC EQUIVALENT. On a Pi, setup-disk's raspberrypi-bootloader backend
        # rewrites cmdline.txt with the new root= itself. With BOOTLOADER=none
        # nothing does, so this writes the boot configuration by hand -- which is
        # also why it is a whole file rather than a patch: there is exactly one
        # correct menu now (boot the installed system from p2) where before there
        # were three diskless ones.
        say "Rewriting grub.cfg for the installed system"
        # root= by UUID, not /dev/sda2: the same card in a different port, or with
        # another disk present, is a different device name and the machine would
        # not boot. The UUID travels with the filesystem.
        # Test the shape, not just emptiness: a UUID with a space in it becomes
        # a truncated root= and a second word grub reads as another parameter,
        # and the failure surfaces at boot rather than here.
        _uuid=$(uuid_of "$P2")
        case "$_uuid" in
            *[!0-9a-fA-F-]* | "") _uuid= ;;
        esac
        if [ -n "$_uuid" ]; then _root="UUID=$_uuid"; else
            warn "could not read a UUID for $P2 -- falling back to the device name"
            warn "which will break if the disk is ever enumerated differently."
            _root="$P2"
        fi
        # modules= must still carry what the initramfs needs to reach the root
        # filesystem: ext4 now, plus the same controller drivers as before.
        cat > "$BOOTCFG" <<EOF
# Rewritten by copal-init.sh stage 3. The previous version is grub.cfg.bak --
# restore it to go back to the diskless system, which still works: modloop and
# the .apkovl are untouched on this partition.
set timeout=5
set default=0

menuentry "Copal Linux" {
    linux /$KPATH root=$_root ro modules=ext4,sd-mod,usb-storage,ahci,nvme,mmc_block,sdhci,sdhci_pci rootfstype=ext4 console=tty0
    initrd $UCODE/$IPATH
}

menuentry "Copal Linux (single user)" {
    linux /$KPATH root=$_root ro modules=ext4,sd-mod,usb-storage,ahci,nvme,mmc_block,sdhci,sdhci_pci rootfstype=ext4 console=tty0 single
    initrd $UCODE/$IPATH
}

# Two-GPU laptops: nouveau kept off the screen, so the console is on the
# panel (see the same entry on the stick, and
# docs/console-wrong-screen-lab-report.md).
menuentry "Copal Linux (Intel graphics only: two-GPU laptops)" {
    linux /$KPATH root=$_root ro modules=ext4,sd-mod,usb-storage,ahci,nvme,mmc_block,sdhci,sdhci_pci rootfstype=ext4 console=tty0 modprobe.blacklist=nouveau nouveau.modeset=0
    initrd $UCODE/$IPATH
}

# copal_live tells the stick's menu this was asked for: without it, the stick
# finds /copal-installed here and makes this disk its default again.
menuentry "Copal live, from a USB stick (if one is in)" {
    if search --no-floppy --file /copal-stick --set=root; then
        set copal_live=1
        export copal_live
        configfile /boot/grub/grub.cfg
    else
        echo "No Copal USB stick found."
    fi
}

# The local fallback: the stick's live system, copied onto this disk's boot
# partition by stage 3, booted with no saved settings (apkovl=none names no
# file, so the initramfs loads no overlay): a clean Alpine in RAM, root with
# no password at this console, for repairing this disk without the stick.
menuentry "Copal rescue, from this disk (live, no saved settings)" {
    linux /boot/vmlinuz-lts modules=loop,squashfs,sd-mod,usb-storage,ahci,nvme,mmc_block,sdhci,sdhci_pci rootfstype=tmpfs apkovl=none console=tty0
    initrd /boot/initramfs-lts
}
EOF
        # Ubuntu over the network, if the stick carried it (copied here).
        if [ -f /mnt/boot/boot/grub/ubuntu.cfg ]; then
            cat >> "$BOOTCFG" <<'EOF'

if [ -f /boot/grub/ubuntu.cfg ]; then
    source /boot/grub/ubuntu.cfg
fi
EOF
        fi
        # The network boot, if the stick carried it (stage 3 copied it here).
        if [ -f /mnt/boot/boot/netboot/netboot.xyz.lkrn ]; then
            cat >> "$BOOTCFG" <<'EOF'

menuentry "Network boot: netboot.xyz (Alpine, BSD, Clonezilla, GParted ...)" {
    if [ "$grub_platform" = efi ]; then
        insmod chain
        chainloader /boot/netboot/netboot.xyz.efi
    else
        linux16 /boot/netboot/netboot.xyz.lkrn
    fi
}
EOF
        fi
        note "kernel  /$KPATH"
        note "initrd  $UCODE/$IPATH"
        note "root    $_root"
        # A PC that booted in legacy BIOS cannot run \EFI\BOOT\: its disk was
        # made MBR (prepare_root_disk), and here it gets the same GRUB boot
        # code as the card, from the card's copy now on the new p1. That GRUB
        # reads (,msdos1)/boot/grub/grub.cfg, the file rewritten just above.
        # UEFI machines are untouched.
        if [ -n "$TGT_DISK" ] && [ "$(firmware_mode)" != UEFI ]; then
            say "Writing GRUB's legacy-BIOS boot code to /dev/$TGT_DISK"
            [ -f /mnt/boot/boot/grub/bios/core.img ] && [ -f "$BOOT/tools/copal-disk.sh" ] \
                || die "this card has no BIOS boot code for the disk (a card written before 27 October) -- rewrite it with copal-prep.sh; the stick still boots as before"
            sh "$BOOT/tools/copal-disk.sh" biosboot "$TGT_DISK" /mnt/boot/boot/grub/bios \
                || die "could not write the BIOS boot code to /dev/$TGT_DISK -- it would not start; the stick still boots as before"
            note "sector 0 and the gap before p1 of /dev/$TGT_DISK: GRUB, p1 active"
        fi
    fi

    # ---- every login shell exists on the new root -------------------------
    # A login whose shell is missing is a machine nobody can enter (27
    # October: /bin/bash named and not installed). Whatever /etc/passwd on the
    # new root names for root and the admin user must be there; if it is not,
    # that account goes back to /bin/sh, which is part of the base system.
    for _acct in root "$PI_USER"; do
        _sh=$(awk -F: -v u="$_acct" '$1 == u { print $7 }' /mnt/etc/passwd 2>/dev/null)
        [ -n "$_sh" ] || continue
        if [ ! -x "/mnt$_sh" ]; then
            warn "$_acct's login shell $_sh is not on the new root -- setting /bin/sh"
            awk -F: -v OFS=: -v u="$_acct" '$1 == u { $7 = "/bin/sh" } { print }' \
                /mnt/etc/passwd > /mnt/etc/passwd.copal \
                && chmod 0644 /mnt/etc/passwd.copal && mv /mnt/etc/passwd.copal /mnt/etc/passwd
        fi
    done

    # ---- flash-friendly fstab ---------------------------------------------
    say "Tuning /etc/fstab for flash"
    # setup-disk regenerates fstab with `genfstab -U`, so the root line is a
    # UUID= (not /dev/mmcblk0p2) and /boot is already listed because p1 was
    # mounted. It also appends a bare `tmpfs /tmp tmpfs` -- replace that with
    # sized entries so /tmp and /var/log churn never reaches the card.
    #
    # A tmpfs size is a ceiling, not a reservation: it costs nothing until
    # something fills it. So it is a share of RAM, not a number: a fifth is
    # about 100 MB on a Zero and over a gigabyte in a 6 GB VM. The fixed
    # 64 MB it replaces was a Zero's number applied everywhere, and on the VM
    # it broke the Go linker and the Endless Sky link while protecting
    # nothing.
    sed -i '/^tmpfs[[:space:]][[:space:]]*\/tmp[[:space:]]/d' /mnt/etc/fstab
    cat >> /mnt/etc/fstab <<FSTAB
tmpfs  /tmp      tmpfs  defaults,noatime,size=$TMP_SIZE  0 0
tmpfs  /var/log  tmpfs  defaults,noatime,size=32M  0 0
FSTAB
    # noatime avoids a write on every read; commit=600 batches journal
    # flushes. Match the mountpoint field -- the device field is a UUID now.
    sed -i -E 's|^([^#[:space:]]+[[:space:]]+/[[:space:]]+ext4[[:space:]]+)[^[:space:]]+|\1defaults,noatime,commit=600|' /mnt/etc/fstab

    # setup-disk also swallowed the share. Stage 1 mounted it at /mnt/share,
    # and with /mnt as the new root setup-disk read that as a mount at /share
    # OF THE NEW SYSTEM: its line says /share, carries the live options and
    # so no nofail, and the new root has no /mnt/share for ~/Shared to point
    # at. Put the line back the way stage 1 wrote it, and the directory with
    # it. See the note above configure_9p_share().
    if grep -q '^share[[:space:]]' /mnt/etc/fstab 2>/dev/null; then
        share_fstab_write /mnt/etc/fstab
        mkdir -p /mnt/mnt/share
        note "share: setup-disk read it as /share; back to /mnt/share, with nofail"
    fi

    # Root on a disk of its own, /boot still on the card: the card is found
    # seconds after the disk, and the boot-time fsck of /boot must wait for
    # it or it stops the whole boot (CM4, 9 December). See write_bootwait_service.
    if is_pi_boot && [ -n "$TGT_DISK" ]; then
        write_bootwait_service /mnt
        note "copal-bootwait: the boot waits for the card before checking /boot"
    fi

    # The carried-over config points /etc/apk/cache at /media/mmcblk0p2/cache,
    # which was p2 -- and p2 is now the root filesystem itself. Left alone
    # that is a dangling symlink and apk breaks on first use.
    say "Repointing the apk cache for the new root"
    rm -f /mnt/etc/apk/cache
    mkdir -p /mnt/var/cache/apk /mnt/etc/apk
    ln -s /var/cache/apk /mnt/etc/apk/cache
    sed -i "\|[[:space:]]${P2MNT}[[:space:]]|d" /mnt/etc/fstab
    # And every other mount the diskless system kept under /media, unless it
    # is noauto (Alpine's own /media/usb line is, and mounts nothing at boot).
    # P2MNT is the stick's p2 by the name it has in THIS boot; stage 2 wrote
    # its line under the name it had then, and USB names are not stable
    # across boots. On a legacy PC, 27 October, the installed system kept
    # "UUID=... /media/sdb2", and every boot without the stick said "Some
    # local filesystem failed to mount". The installed system mounts nothing
    # from the stick, so the rule is by place, not by name.
    awk '!/^[[:space:]]*#/ && $2 ~ /^\/media\// && $4 !~ /(^|,)noauto(,|$)/ { print "    dropped from fstab: " $0 > "/dev/stderr"; next } { print }' \
        /mnt/etc/fstab > /mnt/etc/fstab.copal && mv /mnt/etc/fstab.copal /mnt/etc/fstab
    chmod 0644 /mnt/etc/fstab 2>/dev/null || true
    note "cache -> /var/cache/apk (on the new root)"

    # Swap on its own disk, below zram (stage 5) in priority, so the disk is
    # only used once compressed RAM is full.
    if [ -n "$SWAP_DEV" ]; then
        _su=$(uuid_of "$SWAP_DEV")
        if [ -n "$_su" ]; then
            sed -i '/[[:space:]]swap[[:space:]]/d' /mnt/etc/fstab
            printf 'UUID=%s\tnone\tswap\tsw,pri=10\t0 0\n' "$_su" >> /mnt/etc/fstab
            [ -e /mnt/etc/init.d/swap ] && mkdir -p /mnt/etc/runlevels/boot \
                && ln -sf /etc/init.d/swap /mnt/etc/runlevels/boot/swap
            note "swap: $SWAP_DEV in fstab, priority 10 (zram's is higher)"
        fi
    fi

    # What is already on the PC's other disks: fstab lines, nofail, read-only
    # where Windows lives. Never written to.
    is_pi_boot || fleet_auto || mount_existing_volumes /mnt

    [ -n "$TGT_DISK" ] && register_efi_boot "$TGT_DISK"

    echo
    note "fstab:"
    grep -v '^[[:space:]]*#' /mnt/etc/fstab | grep -v '^[[:space:]]*$' | sed 's/^/      /'
    echo
    # The check belongs INSIDE the branch. It used to sit below the fi and read
    # cmdline.txt unconditionally, so a PC or VM -- which has no cmdline.txt at
    # all, only grub.cfg -- got
    #
    #     grep: /media/vda1/cmdline.txt: No such file or directory
    #     error: cmdline.txt has no root= -- setup-disk did not finish
    #
    # one line after announcing "boot config after : 2 entries, root= set". The
    # stage had in fact succeeded; the verification was reading the other
    # platform's file.
    if is_pi_boot; then
        note "cmdline.txt before: $CMDLINE_BEFORE"
        grep -q 'root=' "$BOOT/cmdline.txt" \
            || die "cmdline.txt has no root= -- setup-disk did not finish"
        # THE SCREEN, KEPT. setup-disk writes a new line without the live
        # one's console=tty1, and without it /dev/console is the serial port
        # the device tree names: the initramfs's messages, its emergency shell
        # and OpenRC's whole boot go there, and the screen shows only kernel
        # text -- a panic with no reason above it (yamdrok, 9 December).
        if ! grep -q 'console=' "$BOOT/cmdline.txt"; then
            sed -i '1s/[[:space:]]*$/ console=tty1/' "$BOOT/cmdline.txt"
        fi
        # And the NVMe kept awake on the installed system too (see the note
        # before the partitioning).
        case "$TGT_DISK" in nvme*)
            grep -q 'nvme_core.default_ps_max_latency_us=' "$BOOT/cmdline.txt" \
                || sed -i '1s/[[:space:]]*$/ nvme_core.default_ps_max_latency_us=0 pcie_aspm.policy=performance/' "$BOOT/cmdline.txt" ;;
        esac
        note "cmdline.txt after : $(cat "$BOOT/cmdline.txt")"
    else
        note "boot config before: $CMDLINE_BEFORE"
        note "boot config after : $(grep -c menuentry "$BOOTCFG") entries, root= set"
        grep -q 'root=' "$BOOTCFG" \
            || die "$BOOTCFG has no root= -- setup-disk did not finish"
        # "has a root=" was too weak a test once: it passed on
        # root=UUID=/dev/vda2:, which is what busybox blkid's ignored -s/-o
        # flags produced, and the first sign of trouble was an initramfs that
        # could not find the disk. Print what a kernel would actually receive
        # -- everything up to the first space -- and insist it names a UUID or
        # a device, nothing else.
        _rootarg=$(sed -n 's/.*[[:space:]]\(root=[^[:space:]]*\).*/\1/p' "$BOOTCFG" | head -n1)
        note "root argument     : $_rootarg"
        case "$_rootarg" in
            root=UUID=*[!0-9a-fA-F-]* | root=UUID=)
                die "$BOOTCFG has a malformed root= ($_rootarg) -- not a UUID" ;;
            root=UUID=* | root=/dev/*) ;;
            *) die "$BOOTCFG has an unusable root= ($_rootarg)" ;;
        esac
    fi

    # After the reboot this card is mounted at /boot, not /media/mmcblk0p1.
    # Leave a copy on the new root that is runnable by name from anywhere, so
    # the moved mount point cannot strand the remaining stages.
    say "Installing /usr/local/bin/copal on the new root"
    mkdir -p /mnt/usr/local/bin
    if cp "$0" /mnt/usr/local/bin/copal 2>/dev/null; then
        chmod 0755 /mnt/usr/local/bin/copal
        note "after rebooting, just run: copal"
    else
        warn "could not install the convenience copy; use 'sh /boot/copal-init.sh'"
    fi

    # setup-disk populated the new root from packages plus the apkovl. The
    # apkovl does carry /home/$PI_USER -- setup-alpine puts it in lbu's
    # include list -- but only as it stood at the last `lbu commit -d`, which
    # was stage 1 or 2, when it was empty. Confirm it is there and owned by
    # the right account before the reboot takes /mnt away, because after that
    # every stage that writes a dotfile is writing into whatever this left.
    ensure_user_home /mnt || true
    _nh=$(user_home)
    [ -n "$_nh" ] && [ -d "/mnt$_nh" ] \
        || warn "'$PI_USER' has no home directory on the new root -- stage 1 remakes it"

    # The reboot below is the only point in the install where control leaves
    # this script entirely. In automatic mode the way back has to be in place
    # on the NEW root before that happens -- /mnt is still mounted here, and
    # will not be after.
    if [ "${AUTO:-0}" = 1 ]; then
        auto_install_resume_hook /mnt
    fi

    # A Pi with root on a disk of its own boots from the same card as before:
    # its /boot, state and resume marker never moved, so there is nothing to
    # copy -- and the stick reset below would wipe the boot card of the very
    # machine being installed. The card simply stays in.
    if [ -n "$TGT_DISK" ] && is_pi_boot; then
        note "root is on /dev/$TGT_DISK; the card stays in -- it boots the Pi and holds /boot"
    fi

    # The install's own state, again: it was copied before setup-disk ran,
    # and the log and timings have grown since. The resume after the reboot
    # reads these from the new disk's /boot.
    if [ -n "$TGT_DISK" ] && ! is_pi_boot; then
        for _f in copal-auto copal-timings copal.log copal-git copal-repos copal-profile; do
            [ -f "$BOOT/$_f" ] && cp "$BOOT/$_f" /mnt/boot/ 2>/dev/null
        done
        # The disk is the installed system now: it says so (the stick's menu
        # finds it by this file), and it is not a stick (the disk's menu
        # finds a stick by the other one).
        printf 'Copal installed on %s, /dev/%s, %s\n' "$(hostname)" "$TGT_DISK" "$(date -u +%Y-%m-%d)" > /mnt/boot/copal-installed
        rm -f /mnt/boot/copal-stick
        note "the install continues from /dev/$TGT_DISK after the reboot"

        # THE STICK GOES BACK TO NEW, so it installs the next computer from
        # scratch. Everything this install left on it -- the saved
        # configuration, the resume marker, the level chosen, the log and
        # timings -- is on the disk now (copied above). Left on the stick,
        # the next computer would boot as this one (its hostname, its fstab,
        # its half-finished install), which is what happened on 27 October.
        # The git identity and the repository list stay: they are the
        # person's, not the machine's. The hostname is drawn again.
        say "Resetting the USB stick for the next computer"
        mount -o remount,rw "$BOOT" 2>/dev/null || true
        for _o in "$BOOT"/*.apkovl.tar.gz; do
            [ -e "$_o" ] || continue
            case "${_o##*/}" in copal-first.apkovl.tar.gz) ;; *) rm -f "$_o" ;; esac
        done
        rm -f "$BOOT/copal-auto" "$BOOT/copal-profile" "$BOOT/copal-timings" "$BOOT/copal.log"
        if [ -f "$BOOT/boot/copal-starter.tar.gz" ]; then
            cp "$BOOT/boot/copal-starter.tar.gz" "$BOOT/copal-first.apkovl.tar.gz"
            note "stick: back to new -- the next computer starts at stage 1, with a new hostname"
        else
            warn "stick: no spare starter on it (a stick written before 27 October); it boots fresh but without the first-login message"
        fi
        STICK_RESET=1
    fi

    # THE WRITE TO THE DISK, WATCHED. Everything setup-disk installed is in
    # RAM until this sync puts it on the disk. On yamdrok (9 December) the
    # sync waited on an NVMe that had stopped answering, the screen still
    # showed the line before it, and after a minute of nothing the plug was
    # pulled: Paul, "I showed in top [that] nothing is happening." Now the
    # screen says what is left to write every ten seconds, and when nothing
    # has moved for a minute, says that, and what the kernel says.
    sync &
    _sync_pid=$!
    _t=0; _last=''; _still=0
    while kill -0 "$_sync_pid" 2>/dev/null; do
        sleep 1; _t=$((_t + 1))
        kill -0 "$_sync_pid" 2>/dev/null || break
        _left=$(awk '/^(Dirty|Writeback):/ {k += $2} END {printf "%d", k / 1024}' /proc/meminfo 2>/dev/null)
        _left=${_left:-?}
        if [ "$_left" = "$_last" ]; then _still=$((_still + 1)); else _still=0; fi
        _last=$_left
        [ $((_t % 10)) = 0 ] && note "writing to /dev/${TGT_DISK:-${P2#/dev/}}: ${_left} MB still to go (${_t} s)"
        if [ "$_still" -gt 0 ] && [ $((_still % 60)) = 0 ]; then
            warn "nothing has reached the disk for $((_still / 60)) minute(s): it has stopped answering."
            warn "DO NOT UNPLUG YET. What has not been written is lost, and the new root is left as empty files."
            note "the kernel's latest words about the disk (photograph them):"
            dmesg 2>/dev/null | grep -i -e nvme -e pcie -e 'I/O error' -e blk_update -e 'EXT4-fs' -e 'timed out' \
                | tail -n 12 | sed 's/^/      /'
            note "wait 10 minutes. If it never moves, unplug, and write the card again: it now starts the empty root"
        fi
    done
    wait "$_sync_pid" 2>/dev/null
    [ "$_t" -ge 10 ] && note "written: the sync took ${_t} s"
    # THE NEW ROOT, READ BACK FROM THE DISK before the reboot depends on it.
    # yamdrok (9 December) rebooted into a root whose every file was there
    # with ZERO bytes -- 5.8 MB used of 232 GB, /bin/busybox empty -- and the
    # initramfs's switch_root died with "Exec format error": the directory
    # entries had reached the NVMe, the contents had not. Drop the page cache
    # so these reads come from the disk, and stop here if what the next boot
    # needs is empty or not a program, while the card still boots this
    # system and the transcript can still be read.
    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true
    _bad=''
    # Alpine 3.24 is usr-merged (bin -> usr/bin, lib -> usr/lib); read the
    # real directories, so an absolute link could never send these reads to
    # the live system's own files.
    _bd=/mnt/bin; [ -L "$_bd" ] && _bd=/mnt/usr/bin
    _ld=/mnt/lib; [ -L "$_ld" ] && _ld=/mnt/usr/lib
    for _f in "$_bd/busybox" "$_ld"/ld-musl-*.so.1; do
        if [ ! -s "$_f" ] || [ "$(head -c 4 "$_f" 2>/dev/null | tail -c 3)" != ELF ]; then
            _bad="$_bad $_f"
        fi
    done
    _used=$(df -k /mnt 2>/dev/null | awk 'NR==2 {print $3}')
    if [ -n "$_bad" ] || [ "${_used:-0}" -lt 51200 ]; then
        warn "the new root on $P2 did not land on the disk:"
        [ -n "$_bad" ] && warn "  empty or not a program:$_bad"
        warn "  used on $P2: ${_used:-?} KiB (a new root is more than 50 MB)"
        note "the kernel's messages about the disk:"
        dmesg 2>/dev/null | grep -i -e nvme -e 'I/O error' -e 'EXT4-fs err' -e 'link down' -e 'blk_update' \
            | tail -n 15 | sed 's/^/      /'
        die "not rebooting into it. The card still boots the system it booted; power the machine off and on (an NVMe that stopped answering comes back only then), and run stage 3 again"
    fi
    note "the new root reads back from $P2: busybox and the C library are programs, ${_used} KiB used"
    umount /mnt/boot
    umount /mnt

    say "Stage 3 complete."
    if [ "${STICK_RESET:-0}" = 1 ]; then
        if [ "$(firmware_mode)" = UEFI ]; then
            _fw='UEFI setup: put this disk first in the Boot Order (or choose it in the one-time boot menu)'
        else
            _fw='BIOS setup: put the hard disk first in the Boot Priority / Hard Disk order'
        fi
        cat <<MSG

    =====================================================================
      COPAL IS NOW ON /dev/$TGT_DISK. TO START FROM IT:

        1. Say yes to the reboot below. When the screen goes dark,
           REMOVE THE USB STICK.
        2. If the computer still starts from the stick, or says no disk:
           $_fw.

      The stick has been reset. It installs the NEXT computer from the
      beginning. Left in this one, its menu (a stick written on or after
      9 December) starts this install by itself; on an older stick, choose
      "Copal installed on this computer's disk" in its menu.
    =====================================================================

MSG
    fi
    cat <<MSG
    A restart is REQUIRED before anything else. Until then / is still the
    tmpfs, the new root on p2 is merely populated, and stage 4 will refuse
    to install X into a filesystem that is about to be replaced.

    ---------------------------------------------------------------------
    AFTER THE RESTART, LOG BACK IN AS  root  -- NOT AS '$PI_USER'.

    Stages 4 to 13 install software, and installing is root's job. There
    are two accounts and they have two different jobs:

        root      installs the system   -- you are here, stages 1-13
        $PI_USER      runs the desktop      -- once stage 4 has finished

    Log in as '$PI_USER' too early and copal-init.sh will tell you it needs
    root; the desktop will not be there yet either, because stage 4 is
    what installs it. Finish the stages as root first.
    ---------------------------------------------------------------------

    So, as root:

        sh /boot/copal-init.sh

    If you did log in as '$PI_USER', you do not have to log out -- put doas
    in front and carry on:

        doas sh /boot/copal-init.sh

    Note the path change: the boot partition is mounted at /boot from now on,
    NOT at /media/mmcblk0p1, which stops existing the moment the new fstab
    takes effect. ('copal' on its own also works -- a copy was installed
    to /usr/local/bin -- but /boot/copal-init.sh is always there.)

    Then check:
        df -h            # / should be /dev/mmcblk0p2, not tmpfs
        free -m
        ls -l /dev/fb0   # the framebuffer

    If it does not come back, put the card in another machine and:
        cp cmdline.txt.bak cmdline.txt
        (and delete the copal-init.sh managed block from usercfg.txt)
    That restores the RAM-resident system: with no root= the initramfs falls
    back to modloop plus the .apkovl.tar.gz, both still on p1, untouched.
    Read copal.log on that same partition to find out what went wrong.
MSG

    # THE LAST THING ON THE SCREEN SAYS WHAT TO DO WITH THE POWER, in a box
    # nobody can miss. On yamdrok (9 December) the restart after this stage
    # looked like a request to switch off. Paul: "I thought it was asking me
    # to shut it off. So I did."
    _big() {  # <line>... : a box 70 columns wide, for an 80-column console
        printf '\n%s\n' '  ######################################################################'
        for _l in "$@"; do printf '  #  %-64s  #\n' "$_l"; done
        printf '%s\n\n' '  ######################################################################'
    }
    _countdown() {  # <seconds> <what happens>
        _s=$1
        while [ "$_s" -gt 0 ]; do
            _w=seconds; [ "$_s" = 1 ] && _w=second
            printf '\r  %s in %2d %s. ' "$2" "$_s" "$_w"
            sleep 1; _s=$((_s - 1))
        done
        printf '\r  %s now.                  \n' "$2"
    }

    # A PI WHOSE NEW ROOT IS ON AN NVMe IS TURNED OFF, NOT RESTARTED. A warm
    # restart keeps the M.2 slot powered, so a drive that has stopped
    # answering stays stopped: pukaki (9 December) showed "link down" at
    # every restart until its power was pulled. The Pi turns itself off, and
    # the RAM system's very last words, after the disks are read-only, are
    # the instruction to unplug it and plug it back in.
    _cold=no
    case "$TGT_DISK" in nvme*) is_pi_boot && _cold=yes ;; esac
    if [ "$_cold" = yes ]; then
        if confirm_yes "Turn the Pi off now? (Then unplug it, count to five, and plug it back in.)"; then
            # In the RAM system only: written to its /etc, never saved, gone
            # with this shutdown. OpenRC starts the shutdown runlevel's
            # services on the way down; this one runs after mount-ro.
            cat > /etc/init.d/copal-unplug-now <<'UNPLUGNOW'
#!/sbin/openrc-run
# Copal stage 3: the last words before the power is pulled. Written into the
# RAM system that is about to turn off; it is not saved anywhere.
description="Tells the person to unplug the Pi and plug it back in"

depend() {
    after killprocs savecache mount-ro
}

start() {
    {
        printf '\n\n'
        printf '  ######################################################################\n'
        printf '  #                                                                    #\n'
        printf '  #  UNPLUG THE POWER NOW.                                             #\n'
        printf '  #                                                                    #\n'
        printf '  #  Count to five, then plug it back in. The Pi starts from           #\n'
        printf '  #  the NVMe: log in as root, and the install carries on.             #\n'
        printf '  #                                                                    #\n'
        printf '  ######################################################################\n\n'
    } > /dev/console
    return 0
}
UNPLUGNOW
            chmod 0755 /etc/init.d/copal-unplug-now
            rc-update add copal-unplug-now shutdown >/dev/null 2>&1 \
                || warn "could not add the unplug notice to the shutdown; unplug when the screen goes quiet"
            command -v tui_suspend >/dev/null 2>&1 && tui_suspend
            printf '\033[2J\033[H'
            _big "" "STAGE 3 IS DONE. COPAL IS SAVED ON THE NVMe." "" \
                "The Pi now TURNS ITSELF OFF. Leave it alone until the" \
                "screen says  UNPLUG THE POWER NOW  (or goes dark)." "" \
                "Then unplug the power, count to five, and plug it back in." \
                "A restart is not enough: the NVMe needs its power cut." "" \
                "The Pi starts from the NVMe. Log in as root, and the" \
                "install carries on by itself." ""
            _countdown 20 "Turning off"
            sync
            umount "$BOOT" 2>/dev/null || mount -o remount,ro "$BOOT" 2>/dev/null || true
            poweroff
            exit 0
        fi
        warn "Not turning off. Before stage 4: run poweroff, unplug the Pi, count to five, and plug it back in."
        return 0
    fi

    if confirm_yes "Reboot now?"; then
        command -v tui_suspend >/dev/null 2>&1 && tui_suspend
        printf '\033[2J\033[H'
        if [ "${STICK_RESET:-0}" = 1 ]; then
            _big "" "STAGE 3 IS DONE." "" \
                "The computer now RESTARTS BY ITSELF." \
                "Leave the power alone: do not turn it off." "" \
                "When the screen goes dark, take the USB stick out." \
                "Log in as root when it is back; the install carries on." ""
        else
            _big "" "STAGE 3 IS DONE." "" \
                "The computer now RESTARTS BY ITSELF." \
                "Leave the power alone: do not turn it off." "" \
                "Log in as root when it is back; the install carries on." ""
        fi
        _countdown 10 "Restarting"
        say "Rebooting. Log back in as ROOT (not $PI_USER), then run:  sh /boot/copal-init.sh"
        sync
        # The log is on a FAT partition; make sure it is on the card before
        # the kernel stops caring about our buffers.
        umount "$BOOT" 2>/dev/null || mount -o remount,ro "$BOOT" 2>/dev/null || true
        reboot
        exit 0
    fi
    warn "Not rebooting. Stages 4-8 will not behave correctly until you do."
}
