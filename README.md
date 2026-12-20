# backups

All my settings for windows/games are backed up here.

| Folder | What's in it |
|---|---|
| `osu/` | osu! stable + lazer: configs, collections, scores, DSCE Tigi skins, tournament client |
| `windows/` | installed apps list, mouse/keyboard, Explorer/taskbar, dark mode, power plan, wallpaper, fonts |
| `tablet/` | OpenTabletDriver settings, presets and plugins |
| `wow/` | World of Warcraft (`_forever_`): settings, keybinds, macros, addons and their settings |
| `gpu/` | NVIDIA profiles (manual export, see `gpu/README.md`) |

Each folder has its own README saying where every file goes, if you ever need to do it by hand.

## Back up
1. Close osu!, OpenTabletDriver and WoW.
2. Double-click `backup.cmd`.
3. Push:
   ```
   git add -A
   git commit -m "update"
   git push
   ```

To back up another osu! skin, add its folder name to `$SkinPatterns` at the top of `osu/backup.ps1`.

## Restore on a new PC
1. On GitHub: **Code → Download ZIP** (no login needed), and unzip it.
2. Download OpenTabletDriver and unzip it into `Documents\drivers` (see `tablet/README.md`).
3. Double-click `restore.cmd` (it asks for admin rights). It restores Windows settings, offers to reinstall all your apps with winget, then restores the tablet, osu! and WoW settings.
   osu! has to be installed and started once before its part works, so if winget only just installed it, start it once and run `restore.cmd` again.
   WoW has to be installed before its part works too.
4. Log in again in both osu! clients. In lazer: Settings → Maintenance → **Import from stable** (skins, collections, scores).
5. Import NVIDIA profiles (see `gpu/README.md`).
6. Sign out and back in so the mouse and keyboard settings apply.
