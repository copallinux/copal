# How to Install a Raspberry Pi 4 From an SD Card, With No Screen and No Keyboard

You write the card on the Mac, put it in the Pi, and turn the Pi on. It does the rest by itself.

Nothing has to be set on the router, and no boot server is involved.

## What you need

- A Raspberry Pi 4
- An SD card of 32 GB or more. **Everything on it will be erased**
- A network cable from the Pi to the switch or router. Wi-Fi will not do
- The Pi's hardware address, if you know it: six pairs of letters and numbers with colons

## 1. Write the card, on the Mac

Put the card in the Mac. In Terminal, with your own name and address in place of these:

    cd ~/code/copal
    CFG_HOSTNAME=danube make sd-pi4-auto MACS=YOUR-PIS-ADDRESS

- `CFG_HOSTNAME` is the Pi's name. Leave it out and a river or lake is picked for you.
- `MACS` locks the card to that one Pi. **Put your own Pi's address there, not the words YOUR-PIS-ADDRESS.** **If you don't know the address, leave `MACS=...` out:** the card then locks itself to the first Pi 4 it starts in.

It stops at each step and tells you what comes next:

1. Press Enter to go on.
2. When it asks which disk, type the card's name, such as `disk4`. **Check that the size is your card's size.**
3. It asks for the same name again, to be sure.
4. Type `ERASE`. This is the point of no return: the card is wiped.
5. Press Enter at the steps that are left, until it says **Done. Card ejected**.

## 2. Start the Pi

1. Put the card in the Pi.
2. Connect the network cable.
3. Connect the power, last.

Then leave it alone. It restarts by itself along the way. Do not take the card out: the Pi runs from it from now on.

## 3. Watch it, if you like

On the Mac, with the Pi's name:

    sh tools/copal-headless.sh --watch danube

Ctrl-C stops the watching, not the install. It says when the install has finished. The first one, on 16 December 2026, took about four and a half hours.

Then sign in:

    ssh user@danube.lan

## If something is wrong

| What you see | What to do |
|---|---|
| The Pi never shows up | Check the network cable and the lights beside it. Give it five minutes |
| It shows up but installs nothing | The address does not match. Put the card in the Mac and read `copal.log` on COPALBOOT: it says why. Nothing was written |
| The power went out | Turn it on again. It goes on from the stage it was in |
| You want to start over | Write the card again |

Before you use a card twice: never have two cards with the same contents plugged into one machine.

## Is this the network boot?

No. [Network boot](netboot.md) is another way to do the same install, with a server filling the card in place of the Mac. It needs more steps the first time. This way is the one to use unless you have many Pis to do.
