# Changelog

## 1.2.0 (2026-12-13)

### Added

- The numbers and the timer bar move each on their own. Moving the numbers leaves the bar where it is, and the bar can be dragged anywhere. `/racd bar reset` puts it back over the numbers.
- A new move mode. The numbers and the bar each get a blue box with their name. Drag a box with the left button, or right-click it to select it and then use the arrow keys (Shift: 10 pixels) or type its X and Y; Default puts it back. While dragging, a piece snaps to the grid, to the middle and edges of the screen and to the other piece, with a yellow guide on the line it took; hold Alt not to snap.
- A grid while moving: lines from the middle of the screen, every fourth one brighter and a red cross through the middle, over a slightly darkened screen.
- A window at the top of the screen while moving, with the grid on or off, its size on a slider (8 to 128 pixels), the snapping on or off, Done to lock, and Reset all. The same settings have commands: `/racd grid 8-128`, `/racd grid on|off` and `/racd snap on|off`.

### Fixed

- Saved settings in a shape the addon never writes (a damaged or hand-edited file) no longer break it. A profile that is not a table is dropped, a character pointing at a missing profile goes back to `Default`, and a setting of the wrong type or out of its range takes its default.
- `/racd profile delete` without a name no longer creates a profile called "delete".
- Switching to a profile with the bar off hides the bar on screen at once.

### Changed

- Positions saved by `/racd move` before 1.2.0 stay as they are.

## 1.1.0 (2026-12-12)

### Added

- `/racd move`: the countdown shows 60 and can be dragged with the left button; `/racd move` again locks it. The position is saved in the profile, and `/racd move reset` puts it back.
- A red timer bar over the numbers, as in the modern game: the casting bar's size and border, full at one minute and emptying smoothly until the gates open, with the time left in the middle (`0:42`). It goes away with the crest, grows with `/racd size` (from 0.75 to 1.5 times), shows full during `/racd move` and follows the numbers when they are moved. `/racd bar off` turns it off.
- `/racd sound on` and `/racd sound off`: the numbers and the crest without the sounds.
- Profiles: every character shares `Default` until it picks another. `/racd profile char` gives a character its own, `/racd profile <name>` uses or creates a named one that several characters can share, and `/racd profile delete <name>` deletes one. The account-wide settings of 1.0.0 become `Default`.

### Changed

- Two-digit numbers now share their centre with the single digits and the crest. Before, they sat lower: about 38 pixels at the default position.
- Listed in a "Zxx" group by addon managers that read `## X-Part-Of` from the .toc, such as ACP. The folder and the saved settings keep their names.

## 1.0.0 (2026-11-21)

A standalone addon: Gladdy is no longer needed.

### Added

- Its own number and crest images, sounds and arena messages in every client language, so it runs without Gladdy.
- If Gladdy is loaded, its countdown never starts, so the two never show at once. Gladdy's saved settings are not changed.
- `/racd test` (a 15-second countdown anywhere), `/racd size 64-512`, `/racd on`, `/racd off` and `/racd emotes hide|show`, with the settings saved per account.
- Tests (busted) and luacheck, run in CI on every pull request.

### Fixed

- The tens digit was computed with a decimal division (45 / 10 = 4.5), so from 59 to 11 its image was missing. Both digits show now.

### Changed

- Boss emotes are hidden only from entering the arena until the gates open, and given back only if this addon hid them and nobody turned them back on meanwhile.
- Its own clock instead of `C_Timer`, which the 3.3.5a client does not have. It only runs while a countdown is on screen.
- Each number shows the moment the game's message arrives, not up to a second later.
- The display is created the first time a countdown is shown, and only the player's language of the arena messages is kept in memory.

## The countdown changes, inside Gladdy

The module as it ran in the Gladdy copy in the game folder, on top of Gladdy's own countdown:

- A sound at 10 seconds, on every second from 9 to 1, and when the arena begins.
- The countdown resets itself when it ends.
- Boss emote messages are hidden while it runs.
- Spotting an enemy only stops it while time is left.

## Starting point

Gladdy's arena countdown module, unchanged ([XiconQoo/Gladdy-TBC](https://github.com/XiconQoo/Gladdy-TBC), GPL-2.0).
