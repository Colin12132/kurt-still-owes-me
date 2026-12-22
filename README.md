# Benjamin's Gambling Extravaganza

A Retail World of Warcraft addon for guild, raid, and party gold high-low rolls, hosted by **Benjamin** the goblin.

Players type `1` to enter a wager. Everyone `/roll`s that amount. The highest roll wins, the lowest roll loses, and the loser owes the winner the difference.

## Features

- Dealer window with Benjamin's portrait, wager box, channel picker, and live entrant list
- Chat entry tracking for Raid, Party, Guild, or Say
- Cross-realm name handling (`Name-Realm`)
- Localized `/roll` parsing from `RANDOM_ROLL_RESULT`
- Automatic high and low tie-breakers
- Session and all-time gold ledgers
- Slash commands for every dealer action
- Pure Lua engine that can be unit-tested outside the game

## How a round works

1. The dealer opens the window with `/bge`, enters a wager such as `10000`, picks a channel, and clicks **Open Entries**.
2. Benjamin announces that the table is open. Players type `1` to enter or `-1` to leave.
3. The dealer clicks **Start Rolls**. Benjamin tells everyone to `/roll 10000`.
4. The addon records each entrant's first valid `1-10000` roll.
5. Highest roll wins, lowest roll loses. On a `10,000g` wager, a high roll of `9,000` and a low roll of `4,000` means the lowest roller owes the highest roller `5,000g`.
6. If two or more players tie for highest or lowest, only those tied players `/roll` again until one winner and one loser remain. The gold amount still uses the original high and low rolls.
7. If every recorded roll is identical, the round is a `0g` push.

Use **Remind** to call out entrants who still have not rolled. **Finish** settles with the rolls recorded so far (at least two). **Cancel** closes the table with no gold change.

## Installation

### Manual (Retail)

1. Download or clone this repository.
2. Copy the `BenjaminsGamblingExtravaganza` folder into:
   `World of Warcraft/_retail_/Interface/AddOns/`
3. Confirm the path looks like:
   `.../AddOns/BenjaminsGamblingExtravaganza/BenjaminsGamblingExtravaganza.toc`
4. Restart the game or `/reload`, then enable the addon if needed.

### CurseForge

Once the project is published, install **Benjamin's Gambling Extravaganza** from the CurseForge app. Tagged GitHub releases are packaged with [BigWigsMods/packager](https://github.com/BigWigsMods/packager).

To enable CurseForge uploads, create the project, put its ID in the TOC as `## X-Curse-Project-ID: <id>`, and add a `CF_API_KEY` repository secret.

## Slash commands

| Command | Action |
| --- | --- |
| `/bge` | Toggle the dealer window |
| `/bge start <amount>` | Open entries for a wager |
| `/bge roll` | Close entries and start rolls |
| `/bge remind` | Announce who still needs to roll |
| `/bge finish` | Settle with the rolls recorded so far |
| `/bge cancel` | Cancel the current round |
| `/bge stats` | Post the all-time ledger to chat |
| `/bge resetstats` | Wipe session and all-time gold |
| `/bge help` | Show command help |

`Say` is useful for solo testing. Raid, Party, and Guild are the usual live channels.

## Custom Benjamin portrait

The window uses the built-in goblin icon `Interface\Icons\INV_Misc_Head_Goblin_01` by default.

To drop in custom mascot art:

1. Create a `.tga` or `.blp` image, ideally 128x128 or 256x256.
2. Save it as `BenjaminsGamblingExtravaganza/Media/benjamin.tga` (`.blp` or `.png` also work).
3. `/reload`.

The addon prefers that custom file when the client can load it.

## SavedVariables

`BenjaminsGamblingExtravaganzaDB` stores:

- All-time net gold per player
- Default wager, last channel, window position
- Toggle for Benjamin's flavor lines

Session gold lasts until logout, `/reload`, or `/bge resetstats`.

## Development

```bash
lua5.1 tests/engine_spec.lua
find BenjaminsGamblingExtravaganza -name '*.lua' -exec luac5.1 -p {} \;
```

`Core/Engine.lua` has no WoW API calls. `Core/Compat.lua` wraps chat, name, and backdrop APIs so other game flavors can be added later.

## Roadmap

- Classic Era support, including the planned **WoW Forever** client
- Optional CurseForge / Wago / WoWInterface project IDs
- Custom Benjamin art pack

## License

MIT. See [LICENSE](LICENSE).
