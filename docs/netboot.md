# Installing a Raspberry Pi 4 over the network

A small server on an always-on Alpine machine gives a listed Pi 4 what it needs to fill its own SD card. The Pi tries its SD card first and the network second, so a blank card leads to the server, and a finished card never needs it.

## What happens

1. The Pi finds nothing to start on its SD card and asks the network.
2. The router gives it an address. The server adds only the name of the boot files, and only for a listed hardware (MAC) address.
3. The Pi starts Alpine in memory, looks on the server for an answers file, then looks at its SD card, and waits.
4. Your Mac sends the private half (the answers, with the password hash) over ssh.
5. The Pi fills the card, reads it all back, and restarts from it. The unattended install (`tools/copal-headless.sh`) then goes on, for that board only.

It writes only to an SD card, never eMMC, USB or NVMe. The card must be blank (all zeros or all ones at both ends), or approved by you for that board. Anything else is refused and left as it was. **A new card from a shop is already formatted, so it is not blank: approve it first (step 3).**

## Once: tell the Pi 4 to try the network

A Pi may have been set to try the network already. To find out, start it with no card: if a screen shows it asking the network for an address, skip this part. Raspberry Pi's documented default is SD card, then USB, and no network ([BOOT_ORDER](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#BOOT_ORDER)). No monitor is needed to change it:

1. In Raspberry Pi Imager, choose the Pi 4, then Misc utility images, Bootloader, **Network Boot**, and write it to a spare SD card. This erases that card.
2. Put it in the Pi and connect power. Wait at least 10 seconds.
3. **The green light blinks rapidly and does not stop: it worked.** A different pattern that repeats is an error ([LED warning codes](https://www.raspberrypi.com/documentation/computers/configuration.html#led-warning-flash-codes)).
4. Disconnect power and take the card out.

The order is now `0xf21`. It is read from right to left: 1 is the SD card, 2 is the network, f is start again. USB is no longer tried.

## 1. On the Mac: make and send the boot folder

    make answers                  # if there is no answers.txt yet
    tools/netboot/copal-netboot.sh prepare
    tools/netboot/copal-netboot.sh push user@columbia

## 2. On the server, as root

    cd ~/copal-netboot && doas sh copal-netboot-server.sh install
    doas copal-netboot add MAC NAME
    doas copal-netboot answers default answers.txt

`install` starts it, now and at every start. Also: `copal-netboot status`, `remove MAC`, `off`, `on`, `uninstall`. Each may be run twice. `add` refuses a machine that is running now, unless you add `--it-is-up`.

### The answers file

The list comes first: a board that is not on it is never answered, whatever files there are. A listed board looks for its own answers file, then for the default. With neither, or with one that does not check out, it installs nothing, changes nothing, and says why. `status` shows which file each board gets.

`prepare` makes `answers.txt` beside the server script, from the Mac's own. To give one board different answers, edit a copy and run `doas copal-netboot answers MAC FILE`. `--none` in place of FILE takes a file away. It may hold only these names:

    COPAL_FLEET_AUTO='1'
    COPAL_LEVEL='console'         # server, console, medium or full
    COPAL_HOSTNAME='random'       # random means the name on the server's list
    COPAL_TARGET_BOARD='pi4'
    COPAL_TARGET_MACS='auto'      # or this board's address
    COPAL_TARGET_DISK='sd'

Any other name is refused, because anyone on the network can read this file. The user, time zone, keyboard and secrets come from the Mac's `answers.txt`, inside the private half. After changing those, run `prepare` again on the Mac.

## 3. The card

A blank card goes straight into the Pi. For any other card, put it in the Mac:

    tools/netboot/copal-netboot.sh mark /Volumes/NAME MAC

It shows the card and asks you to type ERASE. This approves the whole card for erasing, by that one board.

## 4. Start the Pi

On the Mac, then connect the Pi's network cable and power (built-in Ethernet only, not Wi-Fi):

    tools/netboot/copal-netboot.sh hand user@columbia MAC

Add `--unproven` if the card was blank. When it says DONE, follow the install with the command it prints. Then `doas copal-netboot remove MAC` on the server.

## Who can see what

- Anyone on the network can read what the server offers: Alpine, Copal's own files, and your *public* ssh key. `prepare` keeps every other file on the Mac, and stops if a secret is in a served file.
- The private half goes over ssh, by key, so the Mac must be on at that moment.
- A card approved with `mark` carries a host key, so the Mac can tell the real Pi from another machine that uses its address.
- A blank card cannot prove anything. With `--unproven`, a machine on your network that pretends to have that address would get the password hash and the fleet secrets.
- The Pi's bootloader does not check what it loads from the network. Somebody already on your network could answer in the server's place.

## Good to know

- **Power cut while the card is written:** give the power back; it starts again.
- **REFUSED in `status` or `hand`:** the reason follows. Nothing was written.
- **How the Pi finds its files:** it looks in a folder named for its serial number, and when there is none, in the top folder ([TFTP_PREFIX](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#TFTP_PREFIX)). The server has no such folder on purpose. It also needs the words "Raspberry Pi Boot" in the server's reply ([PXE_OPTION43](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#PXE_OPTION43), [network boot](https://www.raspberrypi.com/documentation/computers/remote-access.html#network-boot-your-raspberry-pi)).
- **Compute Module 4 with eMMC:** it can start from the network, but its boot order can only be set over USB with `rpiboot`, because it never runs the recovery card ([Compute Module bootloader](https://www.raspberrypi.com/documentation/computers/compute-module.html)). This installer refuses eMMC, so it does not install one.

## What was tested, 16 December 2026

On a private network of emulated machines: a router, a server with Alpine 3.24.1, and a Raspberry Pi 4 running the real Alpine kernel.

- The server offered no address. An unlisted board got no boot offer. A listed one got its files, byte for byte.
- No answers file: nothing installed, card unchanged. A card with data: refused, card unchanged.
- An approved card was filled with its own answers, after its power was cut in the middle of writing. The card then started and passed its own check of the board.
- A blank card was filled with the default answers, after an earlier version of the installer had been stopped partway.
- The USB disk in the same board was unchanged each time.
- `install`, `off`, `on` and `uninstall` ran twice. After `uninstall`, only Alpine's own backups of the account files (`passwd-`, `group-`, `shadow-`) differed.

Not tested: the Pi's own bootloader, its built-in network port, the Network Boot card, and the move from an empty card to the network. QEMU has none of these, so a script stood in for the bootloader. No NVMe disk was attached, and no Compute Module was tried.
