# Kurt Still Owes Me - Gambling WoW addon

A Retail World of Warcraft addon for guild, raid, and party gold high-low rolls, hosted by **Kurt**, a cheeky Undermine goblin casino dealer.

Players type `1` to enter a wager. Everyone `/roll`s that amount. The highest roll wins, the lowest roll loses, and the loser owes the winner the difference.

## Features

- Dealer window with Kurt's photo (`Media/kurt.tga`), wager box, channel picker, and a scrolling entrant list
- Chat entry tracking for Raid, Party, Guild, or Say
- Cross-realm name handling (`Name-Realm`)
- Localized `/roll` parsing from `RANDOM_ROLL_RESULT`
- Automatic high and low tie-breakers
- Session and all-time gold ledgers
- For Fun rounds with no gold, kept out of the gold ledgers
- Dealer and Stats tabs in the main window
- Kurt List for characters the dealer will not seat until they pay up, including optional Battle.net friend account bans
- Slash commands for every dealer action
- 3-second cooldown on chat-posting dealer buttons so spam clicks post once
- Pure Lua engine that can be unit-tested outside the game

## How a round works

1. The dealer opens the window with `/ksom` (or `/kurt`), enters a wager, picks a channel, and clicks **Open Entries**. The default wager is `1000000`, the highest `/roll` range. Retail gold can go to `9999999`, but `/roll` cannot.
2. Kurt announces that the table is open. Players type `1` to enter or `-1` to leave.
3. The dealer clicks **Start Rolls**. Kurt tells everyone to `/roll 10000`.
4. The addon records each entrant's first valid `1-10000` roll.
5. Highest roll wins, lowest roll loses. On a `10,000g` wager, a high roll of `9,000` and a low roll of `4,000` means the lowest roller owes the highest roller `5,000g`.
6. If two or more players tie for highest or lowest, only those tied players `/roll` again until one winner and one loser remain. The gold amount still uses the original high and low rolls.
7. If every recorded roll is identical, the round is a `0g` push.

Use **Remind** to call out entrants who still have not rolled. **Finish** settles with the rolls recorded so far (at least two, or the single practice roll). **Cancel** closes the table with no gold change.

One entrant is enough to start. That solo round is a practice roll: Kurt announces the roll, records no debt, and does not start a tie-break.

Check **For Fun (no gold)** before opening entries to play for bragging rights. The round still uses type `1`, `/roll`, and the usual tie-breaks, but nobody owes gold and the result stays out of the gold ledgers. For Fun rolls default to `1-100`, WoW's ordinary `/roll` range, so the table does not look like a `1,000,000g` gold round. The same box can set another range from `2` to `1,000,000`. The checkbox and the range lock while a round is open.

The main window has **Dealer** and **Stats** tabs. Dealer is the usual table. Stats shows saved player totals, For Fun records, and recent round history. Practice rounds stay in history and are marked. **Stats - Post in Chat** lives on the Stats tab, posts the short chat summary, and keeps the 3-second cooldown. **Reset stats** asks for confirmation first. The window remembers the last tab, and resize plus scale apply to both tabs.

## Installation

### Manual (Retail)

1. Download or clone this repository.
2. Copy the `KurtStillOwesMe` folder into:
   `World of Warcraft/_retail_/Interface/AddOns/`
3. Confirm the path looks like:
   `.../AddOns/KurtStillOwesMe/KurtStillOwesMe.toc`
4. Restart the game or `/reload`, then enable the addon if needed.

### CurseForge

Once the project is published, install **Kurt Still Owes Me - Gambling WoW addon** from the CurseForge app. Tagged GitHub releases are packaged with [BigWigsMods/packager](https://github.com/BigWigsMods/packager).

To enable CurseForge uploads, create the project, put its ID in the TOC as `## X-Curse-Project-ID: <id>`, and add a `CF_API_KEY` repository secret.

## Slash commands

| Command | Action |
| --- | --- |
| `/ksom` or `/kurt` | Toggle the dealer window |
| `/ksom start <amount>` | Open entries for a wager |
| `/ksom start fun [range]` | Open a For Fun round. The default range is `100`. |
| `/ksom roll` | Close entries and start rolls |
| `/ksom remind` | Announce who still needs to roll |
| `/ksom finish` | Settle with the rolls recorded so far |
| `/ksom cancel` | Cancel the current round |
| `/ksom stats` | Post the all-time ledger to chat |
| `/ksom resetstats` | Wipe session and all-time gold |
| `/ksom kurtlist add <name> [reason]` | Add a character to the Kurt List |
| `/ksom kurtlist remove <name>` | Remove a character from the Kurt List |
| `/ksom kurtlist list` | Show the Kurt List |
| `/ksom kurtlist reason <name> <text>` | Edit a private Kurt List reason |
| `/ksom config` | Open the settings panel |
| `/ksom help` | Show command help |

`/kurt` accepts the same subcommands as `/ksom`. `Say` is useful for solo testing. Raid, Party, and Guild are the usual live channels.

## Kurt portrait

The addon uses Kurt's photo as its picture in the dealer window and in WoW's AddOn list:

`KurtStillOwesMe/Media/kurt.tga`

1. Save the photo as a power-of-two `.tga`, ideally 128x128 or 256x256.
2. Place it at `KurtStillOwesMe/Media/kurt.tga`.
3. `/reload`.

If that file is not present yet, the dealer window falls back to the built-in goblin icon `Interface\Icons\INV_Misc_Head_Goblin_01`.

## SavedVariables

`KurtStillOwesMeDB` stores:

- All-time net gold per player
- Separate For Fun win and loss counts
- Per-player wins, losses, games, biggest win or loss, and recent round history
- Last selected main-window tab
- Default wager, default announce channel, window position and size
- Kurt's flavor lines, chat button cooldown, window lock, window scale, portrait visibility, For Fun mode, and the For Fun roll range

Session gold lasts until logout, `/reload`, or `/ksom resetstats`.

## Development

```bash
lua5.1 tests/engine_spec.lua
lua5.1 tests/layout_spec.lua
lua5.1 tests/throttle_spec.lua
lua5.1 tests/settings_spec.lua
lua5.1 tests/announcer_spec.lua
lua5.1 tests/database_spec.lua
lua5.1 tests/stats_spec.lua
lua5.1 tests/kurtlist_spec.lua
find KurtStillOwesMe -name '*.lua' -exec luac5.1 -p {} \;
```

`Core/Engine.lua`, `Core/Stats.lua`, `Core/Settings.lua`, `Core/Throttle.lua`, and `UI/Layout.lua` have no WoW API calls. `Core/Compat.lua` wraps chat, name, and backdrop APIs so other game flavors can be added later.

## Settings

Open the panel with `/ksom config`, the gear button on the dealer window, or **Options > AddOns > Kurt Still Owes Me**.

**Your Casino** sets the casino name and picture. The name replaces the window title and the name in the open announcement. Picture choices are Kurt, your character portrait, a picked icon, or a custom `.tga`. Custom image steps are in that settings page.

To add a new setting later:

1. Add one row to `Settings.SCHEMA` in `KurtStillOwesMe/Core/Settings.lua`.
2. Give it a `key`, `kind` (`boolean`, `number`, `choice`, or `string`), `default`, `label`, and `tooltip`.
3. Read the saved value with `Database.Settings().yourKey`.
4. `/reload`. The Options panel builds its controls from that list.

Existing saved settings are kept. Missing keys are filled with defaults when the addon loads.

Open Entries, Start Rolls, Remind, Finish, Cancel, and Stats each wait 3 seconds after a successful chat post before that same action can post again. Channel buttons only change the selected channel and do not post to chat.

The dealer window uses fixed UI coordinates, so it does not depend on monitor resolution. At a high UI scale the window can take more of the screen; drag the bottom-right corner to resize it, and the addon remembers the size.

## Roadmap

- Classic Era support, including the planned **WoW Forever** client
- Optional CurseForge / Wago / WoWInterface project IDs
- Optional alternate Kurt portrait sizes

## License

MIT. See [LICENSE](LICENSE).
