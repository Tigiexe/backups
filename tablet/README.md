# Tablet (OpenTabletDriver, portable)

Mine lives in `C:\Users\tigiexe\Documents\drivers`. On a new PC, download the Windows zip from
https://github.com/OpenTabletDriver/OpenTabletDriver/releases and unzip it into `Documents\drivers` first.
Then `restore.cmd` puts these back automatically. By hand:

| File | Goes to |
|---|---|
| `userdata\settings.json` | `Documents\drivers\userdata\settings.json` (current area, filters, bindings) |
| `userdata\Presets\*.json` | `Documents\drivers\userdata\Presets\` (main, main4k, mainfhd, ...) |
| `userdata\Plugins\<plugin>\` | `Documents\drivers\userdata\Plugins\<plugin>\` (Hawku, Devocub, Chatter Exterminator) |

- Close OpenTabletDriver first, including from the tray.
- A `userdata` folder next to the .exe is what makes it portable, so keep that folder name.
- New monitor with a different resolution? Load the matching preset (`main4k` / `mainfhd`) in OpenTabletDriver.
