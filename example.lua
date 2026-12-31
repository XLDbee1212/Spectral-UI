local Spectral = loadstring(readfile("Spectral.lua"), "=Spectral")()

local isRunning = false
local ui
ui = Spectral.new({
	Name = "SpectralExample",
	Title = "Spectral",
	Subtitle = "Example",
	Version = "V1.0",
	Transport = function()
		isRunning = not isRunning
		ui:SetTransport(isRunning and "Stop" or "Start", isRunning)
		ui:Notify(isRunning and "Started" or "Stopped", isRunning and "play" or "x")
	end,
	Unloading = function()
		print("closed")
	end,
})

ui:Section("Main")
local home = ui:Tab({ Name = "Home", Icon = "play" })
local left, right = home:Page():Columns()

local function isEnabled(get)
	return get("enabled")
end

local controls = left:Card("Controls")
controls:Toggle({ Flag = "enabled", Text = "Enabled", Default = false, Hint = "Turns the slider on." })
controls:Slider({ Flag = "amount", Text = "Amount", Min = 0, Max = 100, Default = 50, Format = "%d%%", When = isEnabled })
controls:Dropdown({ Flag = "mode", Text = "Mode", Default = "fast", Options = {
	{ Key = "fast", Text = "Fast", Hint = "Quick, less careful." },
	{ Key = "safe", Text = "Safe", Hint = "Slower, more careful." },
} })
controls:MultiDropdown({ Flag = "targets", Text = "Targets", Default = { one = true }, Options = {
	{ Key = "one", Text = "One" }, { Key = "two", Text = "Two" }, { Key = "three", Text = "Three" },
} })
controls:Keybind({ Flag = "action_key", Text = "Action", Default = Enum.KeyCode.F })

local progress = left:Card("Progress"):ShowWhen(isEnabled)
local meter = progress:Meter({ Icon = "refresh", Text = "Work", HasNote = true })

local more = right:Card("More")
local state = more:KeyValue({ Text = "Amount" })
more:Text("A line of text")
more:Input({ Placeholder = "Type and press Enter", Entered = function(text)
	ui:Notify(text)
end })
more:ThemeColor({ Text = "Accent", Get = function()
	return ui.Theme.colors.Accent
end, Set = function(color)
	ui.Theme:SetColor("Accent", color)
end })
more:Buttons({
	{ Text = "Save", Icon = "save", Kind = "Primary", Clicked = function()
		ui:Notify(ui.Store:SaveNow() and "Saved" or "Couldn't save", "save")
	end },
	{ Text = "Close", Icon = "trash", Kind = "Danger", Clicked = function()
		ui.Popups:Ask({ Title = "Close the menu?", Text = "The settings are saved.", Confirm = "Close", IsDanger = true, Confirmed = function()
			ui:Unload()
		end })
	end },
})

local items = right:Card("Items"):Grid("Nothing yet.")
items.Set({
	{ Icon = Spectral.Assets.Get("save"), Count = "12", Text = "Disks", Hint = "Shown when the mouse is on it." },
	{ Icon = Spectral.Assets.Get("folder-open"), Count = "3", Text = "Folders" },
})

local function showAmount(value)
	state.Set(tostring(value))
	meter.Set({ Value = value .. "%", Note = value < 100 and "On the way" or "Done", Share = value / 100 })
end
ui.Store:OnChange("amount", showAmount)
showAmount(ui.Store:Get("amount"))

ui:Section("System")
ui:Configs()
ui:Settings()

ui:Start()
ui:Open(home)
return ui
