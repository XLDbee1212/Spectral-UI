# Spectral UI

Glass UI library for Roblox scripts. Tabs, cards, animations, color presets, notifications, configs and a settings tab.

## Use

Put `dist/Spectral.lua` into the workspace folder of your executor:

```lua
local Spectral = loadstring(readfile("Spectral.lua"), "=Spectral")()

local ui = Spectral.new({ Name = "MyScript", Title = "My Script", Subtitle = "v1" })
local tab = ui:Tab({ Name = "Main", Icon = "play" })
local card = tab:Page():Full():Card("General")
card:Toggle({ Flag = "enabled", Text = "Enabled", Default = false })

ui.Store:OnChange("enabled", function(value)
	print(value)
end)

ui:Configs()
ui:Settings()

ui:Start()
ui:Open(tab)
ui:Notify("Ready", "play")
```

Call `ui:Start()` after all controls are added, it loads the saved settings. More in [example.lua](example.lua).

Saving and the packed icons need the file functions of the executor and `getcustomasset`. Without them the menu runs, but saves nothing and shows no packed icons. Executors that only take short paths get short ones, and an icon that fails is tried again after 2 and after 8 seconds. `Spectral.Assets.GetProblem()` says in words why icons are missing, or returns nil.

## Window

`Spectral.new(options)`:

| Option | Meaning |
|---|---|
| `Name` | Name of the ScreenGui, default `Spectral` |
| `Folder` | Folder for profiles, default `Name`. The icons are next to it in `<Folder>_assets`, or in short file names beside the folder |
| `Title`, `Subtitle` | Text at the top left |
| `Version` | Short text on a plate at the foot of the sidebar, like `V1.0` |
| `Logo` | Picture at the top left. `"logo"` is the packed one of Spectral |
| `HasIntro` | `true` plays the intro when the menu opens for the first time. It is made for the packed logo, so use it with `Logo = "logo"` |
| `Width`, `Height` | Size at the start, default 980 x 610 |
| `Parent` | Default `gethui()`, or PlayerGui |
| `Preset` | Colors at the start, see [Look](#look). Default `Glass` |
| `Font`, `Roundness`, `IsSlim` | See [Look](#look) |
| `Motion` | What `ui:SetMotion` takes, see [Animations](#animations) |
| `NoticeTop` | Where the first message goes, in pixels from the top of the screen: a number, or a function that returns one. Default right below the top bar of Roblox |
| `Transport` | Runs when the Start/Stop button is clicked. Without it there is no button |
| `Unloading` | Runs when the menu is closed for good |

| Call | Does |
|---|---|
| `ui:Section(name)` | Heading in the sidebar |
| `ui:Tab({ Name, Icon, Pages })` | Tab, with a switch between `Pages` if there are any |
| `ui:Open(tab, index)` | Opens a tab, and the page with that number |
| `ui:Show(isOpen)` | Shows or minimizes |
| `ui:SetScale(scale)` | Size of everything |
| `ui:SetTransport(text, isRunning)` | Text and icon of the Start/Stop button |
| `ui:Notify(text, icon)` | Short message on the screen, see [Messages](#messages) |
| `tab.running:Set(1)` | Dot at the tab in the sidebar, `0` takes it away |
| `ui.Popups:Ask({ Title, Text, Lines, Confirm, Icon, IsDanger, Confirmed })` | Question with two buttons. `Lines` is how many lines `Text` has, 2 by default, and 0 for only the title |
| `ui.Popups:Prompt({ Title, Value, Placeholder, Confirm, Icon, Confirmed })` | Question with a text field. `Confirmed(text)` returns what is wrong with the text, or nothing |
| `ui.Blur:Set(isOn)`, `ui.Theme:SetBlurred(isOn)` | Blur behind the menu, and the thinner glass that goes with it |
| `ui:Track(connection)`, `ui.OnUnload(callback)` | Disconnected or run on unload |
| `ui:Unload(isAtOnce)` | Saves and ends everything right away. The menu closes with its animation, or without it when `isAtOnce` is true |

`tab:Page(name)` has `:Full()` for one column and `:Columns()` for two. Columns have `:Card(title)`. `card:ShowWhen(function(get) return get("flag") end)` keeps a card away while it is false: it folds open and shut, and what is below it moves along.

## Messages

`ui:Notify(text, icon)` shows a short message at the top of the screen, also while the menu is closed. There are four at most, each for 4 seconds, and the same text is not there twice. The icon can be left out: a packed one takes the accent color, an asset id or `rbxassetid://` string keeps its own colors.

The settings tab has a card for them: on or off (`ui_notices`), and for how long (`ui_notice_seconds`).

## Animations

`ui:SetMotion({ Opening, Turning, Speed, Bounce, IsOff })` works at any time. What is left out stays as it is.

| Setting | Values |
|---|---|
| `Opening` | How the menu opens and closes: `Zoom` (out of the open button and back into it, default), `Pop`, `Slide`, `Reveal`, `Fade`, `None` |
| `Turning` | How pages change: `Menu` (the way the menu closes and opens, default), `Zoom`, `Pop`, `Reveal`, `Cascade` (card by card), `Slide`, `Fade`, `None` |
| `Speed` | 1 is normal, 2 is twice as fast |
| `Bounce` | How far springs swing past their end. 1 is normal, 0 is not at all |
| `IsOff` | `true` turns all animations off |

An open list stays at its button when the page is scrolled, and closes when the button is out of sight.

All animations share one connection, which only exists while something moves. Only the open page is in the menu, so the number of tabs does not slow it down.

## Look

| Call | Does |
|---|---|
| `ui.Theme:SetPreset(name)` | `Glass`, `Midnight`, `Ocean`, `Emerald`, `Violet`, `Rose`, `Sunset`, `Black`, `Light` |
| `ui.Theme:SetColor(name, color, alpha)` | One color. The names are in `Spectral.Theme.Defaults`. Colors blend over |
| `ui.Theme:SetOpacity(opacity)` | Of the glass, 0.2 to 1 |
| `ui:SetFont(name)` | `Inter`, `BuilderSans`, `Montserrat`, `Nunito`, `Roboto`, `SourceSansPro`, `TitilliumWeb`, `Ubuntu`, `Jura` |
| `ui:SetRoundness(roundness)` | 0 is square, 1 is as designed |
| `ui:SetSlim(isSlim)` | Only the icons in the sidebar |
| `ui.Holiday:Set(isOn)` | Christmas: snow, lights, a hat on the logo, red and green |

`ui:Settings({ Name, Icon, Page, Extra, HasBlur, HasKey, HasNotices, HasChristmas })` makes a tab with all of that and the key that shows and hides the menu. Its flags start with `ui_` and are saved in the profile. It starts with what `Spectral.new` got. With `Page = tab:Page(name)` it fills that page instead of making a tab. `Extra(column)` adds own cards to the left column. `HasKey`, `HasNotices` and `HasChristmas` leave out what they are named after when they are `false`, `HasBlur = false` starts without the blur. The Christmas switch is on from December 1 to January 6 until somebody changes it.

Font and roundness are shared by all menus of one loaded library.

## Controls

| Card method | Options |
|---|---|
| `Toggle` | `Flag, Text, Default, Ask`. `Ask(turnOn)` runs instead of turning it on, and it goes on when `turnOn()` is called: for a question first |
| `Slider` | `Flag, Text, Min, Max, Step, Default, Format, Changed` |
| `Dropdown`, `MultiDropdown` | `Flag, Text, Default, Options = { { Key, Text, Icon, Hint, Make } }, Nothing, Lock`. `Make()` returns an own object as the picture, `Nothing` is the text when nothing is chosen, and `Lock(key)` returns why an option can't be used yet |
| `Pictures` | `Flag, Text, Default, Options = { { Key, Text, Short, Icon, Tint, Make } }, Multi, IsLast`: tiles with a picture, one or with `Multi` many can be picked. `IsLast` lets the last card of a full page change its columns with the width |
| `Keybind` | `Flag, Text, Default`. Without a default it has no key until one is chosen |
| `ThemeColor` | `Text, Get, Set, HasAlpha` |
| `Input` | `Placeholder, Entered, Changed` |
| `Buttons` | List of `{ Text, Icon, Kind, Clicked }`, `Kind` is `Primary`, `Danger` or nothing |
| `KeyValue` | `Text, Value`, returns `.Set(text)` |
| `Meter` | `Icon, Text, Color, HasNote, IsQuiet`, returns `.Set({ Icon, Text, Value, Note, Share, Hint, Badge })`: a bar with `Share` from 0 to 1 |
| `Text` | `(text, style)`, style `Strong`, `Normal` or `Empty` |
| `Tag` | `(tag, text)`, a short text on a plate and what it says about it |
| `Grid` | `(emptyText)`, returns `.Set({ { Icon, Count, Text, Hint, Object, Paint, IsDim, Badge, Size } })` |
| `Custom` | `(height)`, returns an empty Frame |

Toggles, sliders, dropdowns, keybinds, theme colors and meters also take `Hint` and `When = function(get) return get("flag") end`, which grays them out while it is false. They can still be changed then. `Transient = true` keeps a toggle or slider out of the saved file.

Icons are a packed name (`chevron-down`, `file-code`, `file-plus`, `folder-open`, `maximize`, `minimize`, `minus`, `pencil`, `play`, `refresh`, `save`, `settings`, `trash`, `x`), an asset id, or an `rbxassetid://` string. `Spectral.Assets.Register({ name = id })` adds names. `Grid` takes full addresses only: `Spectral.Assets.Get(name)` returns the one of a name.

## Settings and profiles

`ui.Store` has `Get(flag)`, `Set(flag, value)`, `OnChange(flag, callback)`, `Define(flag, default)`, `Watch(callback)` for every change, `Profiles()`, `Load(name)`, `Save(name)`, `Rename(name, new)`, `Delete(name)` and `SetAuto(name)` for the profile that is loaded at every start. Changes are saved on their own into the active profile.

`ui:Configs({ Name, Icon, Page, HasShare, IsShared })` makes a tab for all of that: a list of the profiles with load, overwrite, delete, rename and auto load, a new profile, and codes to send a config to somebody else. `IsShared(flag)` says which settings go into a code, by default all but those of the menu (`ui_`) and keys (`_key`). `HasShare = false` leaves the codes out, and `Page` fills a page that is there already.

## Build

```
python tools/build.py
```

Packs `src` and `assets` into `dist/Spectral.lua`. PNG files added to `assets` can be used by name.

Icons: [Lucide](https://lucide.dev), see [THIRD_PARTY.md](THIRD_PARTY.md).
