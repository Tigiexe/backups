# osu! stable

`restore.cmd` puts these in place automatically. To do it by hand, copy them like this
(my folder is `G:\osu!`, so use yours if it's different):

| File | Goes to |
|---|---|
| `osu!.user.cfg` | `G:\osu!\osu!.<Windows username>.cfg`, **renamed** to match the PC's Windows user (e.g. `osu!.tigiexe.cfg`) |
| `collection.db` | `G:\osu!\collection.db` |
| `scores.db` | `G:\osu!\scores.db` |
| `skins\<skin name>\` | `G:\osu!\Skins\<skin name>\` (copy the whole folder) |

- Close osu! before copying, or it overwrites the files when it closes.
- The password was removed from the cfg, so log in again.
- Collections need the maps installed. Download them with Collection Manager or osu!collector.
- Don't know your Windows username? Run `echo %USERNAME%` in cmd, or start osu! once and look at the name of the `osu!.*.cfg` file it creates.
