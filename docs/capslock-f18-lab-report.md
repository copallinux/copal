# Caps Lock as Super on a Mac: Remapped to F18, Read Back as Super

*Lab Report — IEEE Format*

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench, hostname athabasca). 1 December 2026. Done by the author with an AI
coding assistant (Claude) in a terminal on the guest.*

---

## Abstract

Copal's Hyprland desktop binds nearly everything to Super, which on a Mac is
the Command key. macOS keeps Cmd+Q, Cmd+W, Cmd+Space and Cmd+Esc for itself
unless UTM has captured the input. Copal's key list offered Caps Lock as a
second Super, but on this desktop that was never set up. On a Mac it could
not work cleanly anyway, because macOS turns Caps Lock into a lock before
UTM sees the key.

The fix has two halves:

| Where | Change |
|---|---|
| Mac | `tools/copal-mac-capslock.sh install`: `hidutil` reports Caps Lock (HID usage 0x39) as **F18** (0x6D), now and at every login. The Mac's caps lock is gone: no light, no capitals. |
| Guest | Stage 17 writes `~/.config/xkb/symbols/copal` and `~/.config/xkb/rules/evdev`, which add an xkb option, `copal:f18_super`, that makes F18 a Super key. `hyprland.conf` sets `kb_options = caps:super,copal:f18_super`. |

The guest half is verified: the compiled keymap gives F18 the keysym
`Super_L` (0xffeb) and puts it in `Mod4`, and Hyprland loaded it live without
error. The Mac half is written and lint-clean, but has not yet been run on
the Mac (§V).

## I. The problem

1. **Cmd is taken.** Without input capture, macOS handles Cmd+Q (quit UTM),
   Cmd+W (close its window) and Cmd+Esc before the guest is offered the key.
   On the bench, Cmd+Esc reached the guest only while UTM had captured input;
   Ctrl+Alt+Esc, the binding's Ctrl+Alt twin, always worked.
2. **Caps Lock was promised but never set.** The Hyprland key list said
   "Caps Lock is a second one". Stage 4 sets `caps:super` for X (via
   `setxkbmap` and `xmodmap`), but stage 17 never set `kb_options`.
   `hyprctl getoption input:kb_options` printed `[[EMPTY]]`.
3. **macOS locks the key.** On a Mac, Caps Lock is a toggle in the keyboard
   driver: the first press turns it on and the next turns it off. A program
   is told the state has changed, not that the key went down and up. Held as
   a modifier, it ends up stuck or missing, and the Mac's own caps light and
   capitals come with it. UTM has a hidden setting,
   `defaults write com.utmapp.UTM IsCapsLockKey -bool true`, to pass Caps
   Lock through as a key (stage 4's guide names it). But macOS still locks
   its own side.

## II. Options considered

| Option | Result |
|---|---|
| Leave the Mac's lock alone | The guest sees Super; the Mac's light toggles and Mac apps get capitals afterwards. |
| macOS: Modifier Keys → Caps Lock → No Action | No lock, but the key most likely stops reaching UTM at all. |
| **`hidutil` remap to F18, F18 read as Super in the guest** | No lock anywhere, and the key arrives as an ordinary press and release. **Chosen.** |

F18 because no Mac program uses it, macOS gives it no meaning, and it is an
ordinary HID key that a USB keyboard (QEMU's included) can report.

## III. The guest half: an xkb option of Copal's own

libxkbcommon, which Hyprland uses, reads `$XDG_CONFIG_HOME/xkb` (normally
`~/.config/xkb`) before the system's tables. Two files are needed:

`~/.config/xkb/symbols/copal`:

```
partial modifier_keys
xkb_symbols "f18_super" {
    replace key <FK18> { [ Super_L ] };
    modifier_map Mod4 { <FK18> };
};
```

`~/.config/xkb/rules/evdev`:

```
! include %S/evdev

! option                =       symbols
  copal:f18_super       =       +copal(f18_super)
```

**What was found: the order of the rules matters.** In a first version, the
option came *before* the `! include`. The keymap compiled, and F18 joined
`Mod4`, but its keysym stayed `0x1008ff49` (XF86Launch9). That comes from
Alpine's `inet(evdev)`, which the system rules apply after the options, and
which names F18 itself. A key in `Mod4` without a Super keysym sets no
modifier, so holding it would have done nothing. With the option *after* the
include, F18 compiles to `0xffeb` (Super_L):

```
key <FK18> {	[ 0xffeb ] };
modifier_map Mod4 { <CAPS>, <RWIN>, <FK18>, <SUPR> };
```

That check was made by compiling keymaps through libxkbcommon from Python
(ctypes; the guest has no `xkbcli`), with `XDG_CONFIG_HOME` pointing at a
scratch folder and, as a control, at nothing.

Stage 17 writes both files for root and the admin user with
`install_home_file`. `hyprland.conf`'s `input` block now carries:

```
kb_options = caps:super,copal:f18_super
```

`caps:super` serves a keyboard whose Caps Lock arrives as Caps Lock (a PC, or
a Mac where UTM passes it through). `copal:f18_super` serves the Mac remapped
by §IV. Neither affects the other, and F18 was bound to nothing before.

## IV. The Mac half: `tools/copal-mac-capslock.sh`

Run on the Mac, from Copal's checkout:

```sh
sh tools/copal-mac-capslock.sh install   # Caps Lock -> F18 now, and at every login
sh tools/copal-mac-capslock.sh status    # what is mapped
sh tools/copal-mac-capslock.sh remove    # Caps Lock back to Caps Lock
```

`install` runs

```sh
hidutil property --set '{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x70000006D}]}'
```

and writes `~/Library/LaunchAgents/org.copallinux.capslock-f18.plist`, which
runs the same command at login, because a `hidutil` mapping does not survive
a reboot. `status` reads `hidutil property --get UserKeyMapping`, which
prints the codes in decimal (30064771129 → 30064771181). `remove` unloads the
agent, deletes it and clears the mapping. The script refuses to run anywhere
but macOS.

Two consequences to know:

- The mapping applies to **every keyboard** on the Mac: the built-in one and
  any USB keyboard.
- It **replaces** any other `hidutil` key mapping the Mac already has.
  `status` shows one if it is there.

## V. Verification

| Check | Result |
|---|---|
| Keymap with `copal:f18_super` (option after the include) | F18 → `0xffeb` Super_L, in `Mod4` |
| Same, option before the include | F18 → `0x1008ff49`, in `Mod4` (no Super): the ordering finding |
| Control: no `~/.config/xkb` | F18 → `0x1008ff49`, not in `Mod4` |
| Hyprland, live: `hyprctl keyword input:kb_options caps:super,copal:f18_super` | accepted; keyboard still "English (US)"; no config errors |
| `tools/copal-mac-capslock.sh` | shellcheck clean; refuses to run on Linux; decimal codes checked |
| `make lint` | passes whole |

**Not yet run:**

1. `tools/copal-mac-capslock.sh install` on the Mac.
2. Whether UTM passes F18 through to QEMU's USB keyboard. UTM translates the
   Mac's key codes for QEMU. If F18 is missing from that table, the remap
   would need another spare key: F13 to F20 are the same kind of key, and the
   guest's symbols file would change by one name.
3. Hyprland bindings pressed with the remapped key.

The test, once the Mac half is installed: on the guest, a reader on the
keyboard's event device (`/dev/input/event3` on the bench) should show
keycode 188 (KEY_F18) going down and up, and Caps+Return should open a
terminal.

## VI. What this does not cover

- **X11 (stage 4, i3).** Xorg does not read `~/.config/xkb`. Stage 4's
  `caps:super` still works with UTM's `IsCapsLockKey` setting. F18 as Super
  under X would need its own `xmodmap` line, which is not written yet.
- **The Mac's capital letters.** After the remap, the Mac has no caps lock.
  Shift still types capitals; `remove` restores the key.

## VII. Conclusion

The guest half is in place and verified: Caps Lock is a second Super under
Hyprland, which stage 17 should always have set, and F18 is a third, for a
Mac that no longer locks its Caps Lock. The ordering of the rules was the one
real finding: an xkb option meant to override a key has to come after the
system's rules, or the system's own line for that key wins. One command on
the Mac completes it, and the test in §V shows whether UTM passes F18
through.

## References

1. `docs/udev-boot-lab-report.md`: the same day's boot and keyboard faults.
2. `playbooks/Stages/04-stage-gui.sh`: stage 4's `caps:super` and UTM's
   `IsCapsLockKey` note.
3. Apple Technical Note TN2450, *Remapping Keys in macOS 10.12 Sierra*: the
   `hidutil` `UserKeyMapping` property and the HID usage codes.
4. xkeyboard-config's `rules/evdev` and `symbols/inet` on the bench, and
   libxkbcommon's user configuration path (`$XDG_CONFIG_HOME/xkb`).
