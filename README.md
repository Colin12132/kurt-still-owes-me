# Kurt Owes Me Gold

Kurt Owes Me Gold is a gold gambling addon for retail WoW. One person deals, everyone types 1 to get in, and then everybody rolls. The highest roll wins, the lowest roll pays up, and the payout is the difference between the two rolls.

What it does right now:
- Run rolls in raid, party, guild, or say
- Handles ties automatically with re-rolls
- Keeps track of who won, who lost, and who owes what
- The dealer chimes in with a little trash talk (you can turn the flavor lines off)
- 3-second cooldown on buttons so nobody spams chat
- Stats tab with player records and recent rounds
- CSV export for dealer and gambler stats
- For Fun rounds with no gold
- Your Casino name and picture
- Kurt List for people who don't pay
- Tracks debts and payments, including trades and mail
- Minimap button and Addon Compartment entry
- Gambler tab in the main window, plus a live wager pop-up
- Default role prompt for Gambler or Dealer

Type `/ksom` to open the main window on your default role's first tab. Type `/ksom gambler` to open the same window on the Gambler tab. Left-click the minimap button to open the main window. Right-click opens settings. Right-click opens settings. Drag the button around the minimap edge to move it.

I'm a comp sci student, I work full time, and I raid, so updates come when they come. If you have ideas or find a bug, drop a comment. I read all of them.

Dedicated to Kurt, who never paid up and never once did a starsplinter right. RIP Kurt.

- Ruby

## How a round works

1. The dealer opens the window with `/ksom` (or `/kurt`), enters a wager, picks a channel, and clicks **Open Entries**. The default wager is `1000000`, the highest `/roll` range. Retail gold can go to `9999999`, but `/roll` cannot.
2. Kurt announces that the table is open. Players type `1` to enter or `-1` to leave. With **Auto-close entries** on, the open line includes the entry time, the status line counts down, and rolls start when the timer ends. The dealer can still start early or cancel.
3. The dealer clicks **Start Rolls**. Kurt tells everyone to `/roll 10000`.
4. Entrants can click **Roll** on the wager pop-up, the Gambler tab, or the loot-style roll pop-up instead of typing `/roll`. The loot-style pop-up is on by default and can be turned off in settings. The button stays off while entries are open, lights up for a locked-in entrant who still needs to roll, and uses the right range for High-Low, Deathroll, For Fun, and practice. The dealer gets the same button when they are in the round. After a valid roll is seen, the button turns off, and in Deathroll it comes back on that player's next turn.
5. The addon records each entrant's first valid `1-10000` roll.
6. Highest roll wins, lowest roll loses. On a `10,000g` wager, a high roll of `9,000` and a low roll of `4,000` means the lowest roller owes the highest roller `5,000g`.
7. If two or more players tie for highest or lowest, only those tied players `/roll` again until one winner and one loser remain. The gold amount still uses the original high and low rolls.
8. If every recorded roll is identical, the round is a `0g` push.
9. When the round ends, a winner pop-up shows the winner, portrait, roll, and gold. It asks that player for career wins, losses, net gold, win rate, and biggest win. If no reply arrives, it says **Stats unavailable**. Close it with the X or Escape. **Show winner pop-up** and **Winner pop-up auto-close** are in settings.

Use **Remind** to call out entrants who still have not rolled. Remind posts only the plain `[KSOM]` reminder. The dealer flavor line posts once, on the open announcement, and the flavor checkbox turns that line on or off. **Finish** settles with the rolls recorded so far (at least two, or the single practice roll). **Cancel** closes the table with no gold change.

One entrant is enough to start. That solo round is a practice roll: Kurt announces the roll, records no debt, and does not start a tie-break.

Check **For Fun (no gold)** before opening entries to play for bragging rights. The round still uses type `1` and `/roll`, but nobody owes gold. The box is labeled **Roll to** and the number in it is the `/roll` range, from `2` to `1,000,000`. The checkbox and the range lock while a round is open.

**High-Low** is the usual table. **Deathroll** is classic 1v1. First two players to type `1` are in. Kurt coin-flips who goes first, unless settings say entry order. The first player `/roll`s the starting roll, which is the wager unless you set a separate start. Each next roll is `/roll` the previous result. A `1` loses and owes the wager. For Fun deathroll is bragging rights only. **Remind** pings whoever's turn it is. `-1` mid-game is a forfeit.

The main window tabs sit in a row under the title bar. Dealer role order is **Dealer**, **Stats**, **Kurt List**, **Gambler**. Gambler role order is **Gambler**, **Stats**, **Kurt List**, **Dealer**. The Gambler tab has Join, Roll, Opt out, the current round, and My Stats. While a round is open, a wager pop-up lists entrants and fills in each roll. Turn that pop-up off in settings if you do not want it. Dealer is the usual table. Stats shows saved player totals, recent rounds, and debts. History has a Type column: High-Low, For Fun, Deathroll, Deathroll (For Fun), or Practice. A filter at the top can show All, High-Low, For Fun, Deathroll, or Practice, and it also filters the player totals and summary. The last filter is remembered. Practice rounds stay in history and are marked. **Stats - Post in Chat** lives on the Stats tab, posts the short chat summary, and keeps the 3-second cooldown. **Reset stats** asks for confirmation first. The window remembers the last tab, and resize plus scale apply across tabs.

Gold rounds create a debt for the loser. For Fun and practice rounds do not. The dealer can mark a debt paid, partial, unpaid, or forgiven from the Stats tab or with `/ksom debt`. Incoming trade gold and mailbox gold from the loser get matched when the dealer was the winner, or anytime if **Dealer collects payments** is on. Unopened mail from a debtor is flagged until the gold is taken.

If a debt sits unpaid past the deadline (7 days by default, 1 to 30 in settings), the loser can go on the Kurt List. Auto-add is on by default. Turn it off and the Stats tab offers a one-click add instead. The dealer can always ban or unban by hand. If you unban someone who was auto-added for a debt, that same debt will not put them back on the list. A later unpaid debt still can. **Never auto-ban** is there if you want to skip someone entirely.

The Kurt List lives on the dealer's machine. Other players cannot add or remove names with an addon message. A winner can confirm **They paid me**, which marks the debt paid, but taking someone off the list stays a dealer click. The Kurt List tab shows a header row and a scrollable ban list under the add form. If nobody is banned yet, it says **Nobody's on the Kurt List yet.** Right-click a row to edit the private reason or remove the entry.

**Export** on the dealer Stats tab and the Gambler **My Stats** tab opens a copy window. `/ksom export` opens the same window. Choose **Round history** or **Player totals**, then press Ctrl+C and paste into Google Sheets or Excel. Dealer export follows the current Stats type filter. Gold amounts are plain numbers so a spreadsheet can sum them.

## Installation

### Manual (Retail)

1. Download or clone this repository.
2. Copy the `KurtStillOwesMe` folder into:
   `World of Warcraft/_retail_/Interface/AddOns/`
3. Confirm the path looks like:
   `.../AddOns/KurtStillOwesMe/KurtStillOwesMe.toc`
4. Restart the game or `/reload`, then enable the addon if needed.

### CurseForge

Once the project is published, install **Kurt Owes Me Gold - Gambling & Deathroll** from the CurseForge app. Tagged GitHub releases are packaged with [BigWigsMods/packager](https://github.com/BigWigsMods/packager).

To enable CurseForge uploads, create the project, put its ID in the TOC as `## X-Curse-Project-ID: <id>`, and add a `CF_API_KEY` repository secret.

## Slash commands

| Command | Action |
| --- | --- |
| `/ksom` or `/kurt` | Toggle the dealer window |
| `/ksom gambler` | Open the Gambler window |
| `/ksom start <amount>` | Open entries for a wager |
| `/ksom start fun [range]` | Open a For Fun round. The default range is `100`. |
| `/ksom roll` | Close entries and start rolls |
| `/ksom remind` | Announce who still needs to roll |
| `/ksom finish` | Settle with the rolls recorded so far |
| `/ksom cancel` | Cancel the current round |
| `/ksom stats` | Post the all-time ledger to chat |
| `/ksom export` | Open the CSV export window |
| `/ksom resetstats` | Wipe session and all-time gold |
| `/ksom kurtlist add <name> [reason]` | Add a character to the Kurt List |
| `/ksom kurtlist remove <name>` | Remove a character from the Kurt List |
| `/ksom kurtlist list` | Show the Kurt List |
| `/ksom kurtlist reason <name> <text>` | Edit a private Kurt List reason |
| `/ksom kurtlist never <name>` | Never auto-ban this player |
| `/ksom kurtlist autoban <name>` | Allow auto-ban again |
| `/ksom debts` | List recorded debts |
| `/ksom debt paid\|partial\|unpaid\|forgiven <id>` | Update a debt |
| `/ksom minimap` | Show or hide the minimap button |
| `/ksom minimap reset` | Show the minimap button and restore the default angle |
| `/ksom minimapdebug` | Print minimap button setting, visibility, and position |
| `/ksom stopsim` | Stop a running simulation |
| `/ksom simdebug` | Print simulation state, timers, and entrants |
| `/ksom testroll` | Preview the loot-style roll pop-up |
| `/ksom config` | Open the settings panel |
| `/ksom help` | Show command help |

`/kurt` accepts the same subcommands as `/ksom`. `Say` is useful for solo testing. Raid, Party, and Guild are the usual live channels.

## Gambler mode

**Gambler mode** is on by default. When another player's addon opens a game in raid, party, guild, or say, the Gambler window can pop up automatically. **Auto-open when a game starts** controls that popup.

The Gambler window follows the dealer's `[KSOM]` chat lines and the system `/roll` results, so it still works if the dealer is on an older version. It shows the game type, wager or roll range, who is in, each roll as it lands, who still needs to roll, and the winner, loser, and payout. Deathroll shows the turn-by-turn rolls and whose turn it is.

**Join** types `1`, **Opt out** types `-1`, and **Roll** uses `/roll` with the current range, including a deathroll's current max. Those buttons use the same 3-second chat cooldown as the dealer window. The window has no dealer controls. **My Stats** keeps your own wins, losses, gold won, gold lost, and net by game type.

## Kurt portrait

The dealer window uses Kurt's full photo:

`KurtStillOwesMe/Media/kurt.tga`

The minimap button, Addon Compartment, and WoW AddOn list always use the gold coin icon `KurtStillOwesMe/Media/minimap_coin.tga`. **Ban list name** on Your Casino renames the Kurt List tab, buttons, and public chat line. The default stays Kurt List. `/ksom kurtlist` and `/ksom banlist` both manage the list.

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
- Kurt List, debts, payment matches, and never-auto-ban names
- Default wager, default announce channel, window position and size
- Minimap button visibility and position
- Flavor lines, chat button cooldown, window lock, window scale, portrait visibility, For Fun mode, the For Fun roll range, picture, and debt settings

`KurtStillOwesMeCharDB` stores the per-character setup: role, casino name, dealer name and title, flavor toggle, CurseForge ad toggle, auto-close, entry time, last channel, last tab, gambler nickname, wager pop-up, and minimap button. Updating the addon folder does not clear either file. On load, missing keys are filled and saved values stay.

Session gold lasts until logout, `/reload`, or `/ksom resetstats`.

## Development

```bash
lua5.1 tests/engine_spec.lua
lua5.1 tests/layout_spec.lua
lua5.1 tests/throttle_spec.lua
lua5.1 tests/settings_spec.lua
lua5.1 tests/persist_spec.lua
lua5.1 tests/announcer_spec.lua
lua5.1 tests/database_spec.lua
lua5.1 tests/stats_spec.lua
lua5.1 tests/kurtlist_spec.lua
lua5.1 tests/debts_spec.lua
lua5.1 tests/deathroll_spec.lua
lua5.1 tests/minimap_spec.lua
lua5.1 tests/gambler_spec.lua
lua5.1 tests/export_spec.lua
lua5.1 tests/persona_spec.lua
lua5.1 tests/winner_spec.lua
lua5.1 tests/chart_spec.lua
lua5.1 tests/simulate_spec.lua
lua5.1 tests/sim_flow_spec.lua
lua5.1 tests/chatjoin_spec.lua
find KurtStillOwesMe -name '*.lua' -exec luac5.1 -p {} \;
```

`Core/Engine.lua`, `Core/Stats.lua`, `Core/KurtList.lua`, `Core/Debts.lua`, `Core/Settings.lua`, `Core/Throttle.lua`, `Core/EntryTimer.lua`, `Core/Minimap.lua`, `Core/Gambler.lua`, `Core/Export.lua`, and `UI/Layout.lua` have no WoW API calls. `Core/Compat.lua` wraps chat, name, and backdrop APIs so other game flavors can be added later.

## Settings

Open the panel with `/ksom config`, the gear button on the dealer window, a right-click on the minimap button, or **Options > AddOns > Kurt Owes Me Gold**. The **Show minimap button** checkbox and `/ksom minimap` both hide or show the button.

**Your Casino** sets the casino name, dealer name, dealer title, and picture. The casino name replaces the window title and the name in the open announcement. Dealer name and title replace the subtitle, and the dealer name replaces `Kurt` in front of flavor lines. Picture choices are Kurt, your character portrait, a picked icon, or a custom `.tga`. Those picture choices are a single radio group. **Minimap icon** defaults to Dice and can follow the casino picture instead. Custom image steps are in that settings page.

**Post CurseForge ad (every 5 rounds)** posts the download line on the 1st opened round, then the 6th, 11th, and so on. A cancelled round still counts if it was opened. Cancel itself never posts the ad. Turn the setting off to hide the ad.

**Auto-close entries** is on by default. **Entry time** is 15 to 120 seconds, default 30. At 10 seconds left the dealer posts one plain reminder. If too few players joined, the round cancels instead of starting. Deathroll stops the timer once two players are in.

Debt settings cover whether the dealer collects payments, the unpaid deadline, auto-adding non-payers, and public payment lines.

To add a new setting later:

1. Add one row to `Settings.SCHEMA` in `KurtStillOwesMe/Core/Settings.lua`.
2. Give it a `key`, `kind` (`boolean`, `number`, `choice`, or `string`), `default`, `label`, and `tooltip`.
3. Read the saved value with `Database.Settings().yourKey`.
4. `/reload`. The Options panel builds its controls from that list.

Existing saved settings are kept. Missing keys are filled with defaults when the addon loads.

Open Entries, Start Rolls, Remind, Finish, Cancel, and Stats each wait 3 seconds after a successful chat post before that same action can post again. Channel buttons only change the selected channel and do not post to chat.

In-game checks for the Roll button and winner pop-up:
- While entries are open, **Roll** is hidden or disabled on the wager pop-up and the Gambler tab.
- After **Start Rolls**, a locked-in entrant who has not rolled sees **Roll** enabled with a gold highlight. A watcher who did not join never sees it enabled.
- Click the dice **Roll** button once. It calls `/roll` with the wager max for High-Low, the current Deathroll value on your turn, or the For Fun / practice range, and the normal system roll line appears in chat. A second click during the cooldown does nothing.
- After the valid roll shows in chat, **Roll** turns off. In Deathroll it turns on again only on your next turn.
- If the dealer joined the round, the dealer wager pop-up shows the same **Roll** button.
- When the round ends, the winner pop-up shows `Nickname (Character)` when a nickname is known, a portrait, the winning roll, and gold won. Career stats fill in, or **Stats unavailable** after about 2 seconds.
- Drag the winner pop-up corner to resize it. Close with X or Escape. With auto-close set, it hides after that many seconds.
- If the dealer rolled in the round, Stats shows **My rolls** separately from the house ledger.

In-game checks for Simulate and the dice button:
- On the Dealer tab, **Simulate** is blocked while a real round is open. **As Gambler** is the default view. **Bots:** sets the fake player count from 0 to 10. Hover the label or the - / + buttons for the tooltip.
- While a sim is running, **Simulate** becomes **Stop sim**. `/ksom stopsim` also stops it.
- Simulate as Gambler opens the Gambler tab and wager pop-up. Entries open, you join, entries close, and the dice lights up. Clicking it records a local 67 with no `/roll` and no chat. Bots then fill in about 0.7 seconds apart. The winner pop-up shows **SIMULATION**.
- With 0 bots, you are the only entrant and you win. Stats, history, tabs, and the ban list do not change.
- Simulate as Dealer shows **Join** on the wager pop-up. Type `1` in say, party, raid, or guild, or click **Join**. Only your own message counts. If you stay out, the bots play the round. If nobody joined, the sim cancels.
- **Stop sim** closes the pop-ups.
- After Stop, natural finish, closing a sim pop-up, switching tabs, or closing the main window, dealer buttons return to idle: **Open Entries** enabled, **Start Rolls**, **Remind**, **Finish**, and **Cancel** disabled, channel and mode buttons enabled. The Gambler dice button is no longer highlighted.
- In a real round, the dice button uses the group-loot dice art, shows **Roll** under it, and the tooltip says `Roll 1-<max>`.

In-game checks for the minimap button:
- After login, the gold coin button is on the minimap for both Dealer and Gambler.
- Settings **Show minimap button** hides and shows it immediately. `/ksom minimap` toggles the same setting.
- The setup wizard checkbox writes that same setting.
- Drag the button around the minimap edge. `/reload` keeps that position. Changing UI scale keeps the button on the edge.

In-game checks for the Stats ticker chart:
- Open **Stats**. The cumulative net chart is a line with a shaded fill, green when the selected range is up and red when it is down.
- The header shows the current net, plus the change and percent for **10 / 20 / 50 / All**.
- Faint gridlines, a dashed zero line, right-side labels like `12.5k`, and a few round or date labels sit on the chart.
- Hover a point: a crosshair and dot appear, the tooltip shows round, date, mode, result, and running total, and the header follows the hovered point. Leaving the chart restores the range header.
- Resize the window and change UI scale and text size. The chart, labels, and W/L bars stay readable. An empty history says **No rounds yet**. A one-round range still draws a point.

The dealer and Gambler windows can be resized almost to the screen, minus a small margin. Tabs stay inside the window and reflow when the window is resized or scaled. The maximum size follows the current UIParent size and the window scale. Saved sizes that no longer fit a smaller screen are clamped. Drag the bottom-right corner to resize a window, and the addon remembers the size. The Stats list runs down to just above the Stats buttons.

## Roadmap

- Classic Era support, including the planned **WoW Forever** client
- Optional CurseForge / Wago / WoWInterface project IDs
- Optional alternate Kurt portrait sizes

## License

MIT. See [LICENSE](LICENSE).
