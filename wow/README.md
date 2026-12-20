# World of Warcraft (`_forever_`)

`restore.cmd` puts these in place automatically. To do it by hand, copy them into
`G:\World of Warcraft\_forever_` (use yours if it's different):

| Folder | Goes to |
|---|---|
| `forever\WTF\` | `_forever_\WTF\` (graphics/sound, keybinds, macros, Edit Mode layouts, addon settings per account and character) |
| `forever\Interface\AddOns\` | `_forever_\Interface\AddOns\` (all addons) |

- Close WoW before backing up or restoring. It saves addon settings on logout and overwrites the files.
- The account email was removed from `Config.wtf`, so type it again at login.
- ElvUI's saved chat history was removed. Its settings are all there.
- `ZygorGuidesViewerForever` is copied here but **not pushed to GitHub** (see `.gitignore`), because it's a paid addon and this repo is public. Its settings are pushed. On a new PC, install it again from Zygor.
- Addon settings only load if the folder under `WTF\Account\` matches your account. Same Battle.net account = same folder name.
- Not included: game files, `Cache`, `Logs`, `Screenshots`, and `Fonts` (only font cache files the game makes itself).
