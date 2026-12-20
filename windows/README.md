# Windows

`restore.cmd` puts these back automatically. By hand:

| File | What it is | How to restore |
|---|---|---|
| `apps\winget.json` | list of installed programs | `winget import -i apps\winget.json --accept-package-agreements --accept-source-agreements --ignore-unavailable` |
| `apps\not-in-winget.txt` | programs winget can't install | install these by hand |
| `registry\mouse.reg` | pointer speed, enhance pointer precision | double-click → Yes, then sign out and back in |
| `registry\keyboard.reg` | key repeat delay and speed | double-click → Yes, then sign out and back in |
| `registry\sticky-keys.reg`, `filter-keys.reg`, `toggle-keys.reg` | Shift x5 / accessibility popups | double-click → Yes |
| `registry\explorer.reg` | file extensions, hidden files, taskbar options | double-click → Yes, then restart Explorer |
| `registry\theme.reg` | dark mode, transparency | double-click → Yes |
| `power\power-plan.pow` | power plan | admin cmd: `powercfg /import power-plan.pow`, then pick it in Control Panel → Power Options |
| `wallpaper\wallpaper.*` | wallpaper | copy to `Pictures\Wallpaper\`, right-click → Set as desktop background |
| `fonts\*` | fonts you installed yourself | right-click → Install |

Not included: drivers, Windows activation, display scaling/resolution (depends on the monitor), Wi-Fi passwords, and pinned taskbar/Start icons (Windows doesn't let these move reliably).

Fonts you bought or that aren't free to share shouldn't be in a public repo. Add them to `.gitignore` (e.g. `windows/fonts/SomeFont.ttf`).
