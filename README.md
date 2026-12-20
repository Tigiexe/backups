# pc-setup

My settings for setting up a new PC. **Keep this repo private.**

## osu!

| What | Where it comes from | In the repo |
|---|---|---|
| Stable config (keybinds, sensitivity, resolution, skin…) | `G:\osu!\osu!.<windows user>.cfg` | `osu/stable/osu!.user.cfg` (password removed) |
| Collections, local scores | `G:\osu!\collection.db`, `scores.db` | `osu/stable/` |
| Skins (all DSCE Tigi versions) | `G:\osu!\Skins\` | `osu/stable/skins/` |
| Lazer settings | `G:\osu-lazer\game.ini`, `framework.ini`, `input.json` | `osu/lazer/` (login token removed) |
| Tournament client | `G:\osu-lazer\tournaments\`, `tournament.ini` | `osu/lazer/tournaments/` |

Not backed up: Songs, replays, screenshots, `osu!.db`, and lazer's `client.realm`.

### Back up
1. Close osu!.
2. Double-click `backup.cmd`.
3. Commit and push.

To back up another skin, add its folder name to `$SkinPatterns` at the top of `backup.ps1`.

### Restore on a new PC
1. Install osu! stable and lazer, start each once, then close them.
   (Lazer: Settings → Maintenance → change folder location, if you want it on `G:\osu-lazer` again.)
2. Clone this repo.
3. `powershell -ExecutionPolicy Bypass -File .\restore.ps1`
   (use `-OsuStable` / `-OsuLazer` if the folders are somewhere else)
4. Log in again in both clients.
5. Lazer keybinds, skins and collections: Settings → Maintenance → **Import from stable**.
   (Lazer keybinds are stored in `client.realm`, not in a file, so set any lazer-only binds again.)
6. Maps for the collections: download them with Collection Manager or osu!collector.
