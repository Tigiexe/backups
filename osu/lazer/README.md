# osu! lazer

`restore.cmd` puts these in place automatically. To do it by hand, copy them into lazer's data folder.
Mine is `G:\osu-lazer`. A fresh install uses `%APPDATA%\osu`.
(To find it, type "open osu! folder" in lazer's settings search.)

| File | Goes to |
|---|---|
| `game.ini` | `G:\osu-lazer\game.ini` (game settings) |
| `framework.ini` | `G:\osu-lazer\framework.ini` (resolution, window mode, audio device) |
| `input.json` | `G:\osu-lazer\input.json` (mouse/tablet settings) |
| `tournament.ini` | `G:\osu-lazer\tournament.ini` (which tournament the tourney client opens) |
| `tournaments\<name>\` | `G:\osu-lazer\tournaments\<name>\` (brackets, flags, mod icons, videos) |

- Close lazer before copying.
- The login token was removed from `game.ini`, so log in again.
- Keybinds, skins, collections and scores aren't files here. Restore stable first, then in lazer use Settings → Maintenance → **Import from stable**. Set any lazer-only keybinds again.
- To keep lazer on `G:\osu-lazer` again: Settings → Maintenance → change folder location, then copy the files.
