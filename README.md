**English** · [Español](README.es.md)

# RetailArenaCountdown

The arena countdown of the modern (retail) game: big numbers in the middle of the screen, a tick on the last ten seconds and your faction's crest when the gates open. Gladdy is not needed.

**For World of Warcraft 3.3.5a (Wrath of the Lich King, build 12340).** Not made for Retail or the Classic clients.

[![Latest release](https://img.shields.io/github/v/release/zxxdev/RetailArenaCountdown)](https://github.com/zxxdev/RetailArenaCountdown/releases/latest)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)

<p align="center">
  <img src="docs/images/arena-countdown-16.png" width="540" alt="In an arena before the match, a large golden 16 in the middle of the screen, above the players' health bars, with the arena's stone cage behind it.">
  <br><sub>In an arena, 16 seconds before the gates open. The players' names are pixelated.</sub>
</p>

Before an arena match, the 3.3.5a client only prints a line in the chat at 60, 30 and 15 seconds. Gladdy has a countdown, but it needs the whole of Gladdy, and in some of its copies the tens digit goes missing from 59 to 11. RetailArenaCountdown is that countdown as a small addon of its own, with the sounds and the crest of the modern game.

## What it does

<p align="center">
  <img src="docs/images/countdown-images.png" width="720" alt="The addon's own images on a dark background: the number 45 in golden two-digit form, a larger single 3, and the Alliance crest, labelled 60 to 10 seconds, 9 to 1, and gates open.">
  <br><sub>The addon's own images, as it shows them: two digits from 60 to 10, one bigger digit from 9 to 1, and your faction's crest when the gates open.</sub>
</p>

- **Numbers:** from 60 down, in the middle of the screen, from the moment the game announces the countdown. Two digits down to 10, then one bigger digit from 9 to 1.
- **Timer bar:** a red bar over the numbers, like the one in the modern game, empties smoothly until the gates open and shows the time left as `0:42`. It can be turned off.
- **Sounds:** one at 10 seconds, one on every second from 9 to 1, and a closing one when the gates open. They can be turned off.
- **Faction crest:** Alliance or Horde, when the match begins.
- **Every client language:** English, Spanish, Portuguese, German, French, Russian, Korean and Chinese.
- **Gladdy stays quiet:** if it is installed, its own countdown never starts, so the two never overlap. Its saved settings are not changed.
- **Boss emotes hidden:** the big text that repeats the arena messages is hidden until the gates open, so it does not cover the numbers. If another addon already hid it, it is left alone.
- **Stops early:** seeing an enemy while time is left ends the countdown, because the match has already begun.

## Install

1. Download **RetailArenaCountdown-&lt;version&gt;.zip** from the [latest release](https://github.com/zxxdev/RetailArenaCountdown/releases/latest) (not the "Source code" files).
2. Unzip it into the `Interface\AddOns` folder inside your WoW folder. You should now have `Interface\AddOns\RetailArenaCountdown`.
3. Restart the game. When you update, `/reload` is enough.

## Usage

There is nothing to set up: the countdown starts by itself in the arena. To see it anywhere, type `/racd test`.

| Command | What it does |
|---|---|
| `/racd` | Shows the current settings and lists the commands |
| `/racd test` | A 15-second countdown, to see it outside the arena |
| `/racd size 64-512` | The size of the numbers in pixels (256 by default) |
| `/racd move` | Move mode: the numbers and the bar over a grid, each in a box you can drag (see below). Type it again, or click Done, to lock them |
| `/racd move reset` | Back to the default position, a little above the middle of the screen, with the bar over the numbers |
| `/racd grid 8-128` | The grid's size in pixels (32 by default) |
| `/racd grid on`, `/racd grid off` | Draws the grid while moving and snaps to it (the default), or not |
| `/racd snap on`, `/racd snap off` | Snaps while dragging (the default), or not |
| `/racd sound on`, `/racd sound off` | Plays the sounds (the default), or never |
| `/racd bar on`, `/racd bar off` | Shows the red timer bar over the numbers (the default), or never |
| `/racd bar reset` | Puts the bar back over the numbers, where they are now |
| `/racd on`, `/racd off` | Turns it on or off |
| `/racd emotes hide` | Hides boss emotes during the countdown (the default) |
| `/racd emotes show` | Never touches boss emotes |
| `/racd profile` | Which profile this character uses, and the list of profiles |
| `/racd profile char` | A profile just for this character, starting as a copy of the one it had |
| `/racd profile <name>` | Use a profile, or create it as a copy of the current one |
| `/racd profile delete <name>` | Delete a profile this character is not using |

`/retailarenacountdown` works as well as `/racd`.

### Moving the numbers and the bar

`/racd move` shows 60 and a full bar where they will appear, over a grid that starts at the middle of the screen, with a red cross through the middle, on a slightly darkened screen. The numbers and the bar move each on their own:

- **Drag** a blue box with the left button. It snaps as it goes to the grid, to the middle and edges of the screen and to the other piece, and a yellow line shows where it caught. Hold Alt not to snap.
- **Right-click** a box to select it. Then the arrow keys move it one pixel at a time (Shift: 10), or type its X and Y in the window: its centre, in pixels from the centre of the screen. Default puts it back; Esc lets go of it.
- **The window** at the top turns the grid and the snapping on or off, sets the grid's size with a slider from 8 to 128 pixels, and has Done to lock everything and Reset all, which asks for a second click. Drag it by an empty spot if it is in the way.

The bar starts over the numbers. Once either one is moved, the bar keeps its own place; `/racd bar reset` puts it back over the numbers.

### Profiles

Every setting above belongs to a profile. All characters share the `Default` profile until one picks another, so a change made on one character shows on the others. A character whose interface is laid out differently can have its own with `/racd profile char`, and characters can also share a named profile, for example `/racd profile Healer` on each of them. Deleting a profile sends the characters that used it back to `Default`. The settings of 1.0.0 become the `Default` profile.

## Good to know

- It follows the arena messages of the standard 3.3.5a client. A server that words them differently gets no countdown.
- Only arenas, not battlegrounds.

## Problems?

Found a bug? Tell us in the [issues](https://github.com/zxxdev/RetailArenaCountdown/issues).

## Credits

- Based on the arena countdown module of [Gladdy](https://github.com/XiconQoo/Gladdy-TBC) by XiconQoo, DnB_Junkee, Knall and Tsoukie, GPL-2.0. The number and crest images and the arena messages in each language come from Gladdy.
- The two sounds are Blizzard Entertainment's, from the modern game.

## License

[GPL-2.0](LICENSE), like Gladdy, which it derives from. World of Warcraft is a trademark of Blizzard Entertainment; this addon is not affiliated with or endorsed by Blizzard.
