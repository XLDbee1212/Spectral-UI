local Kit = import("ui/kit")
local Motion = import("ui/motion")
local Theme = import("ui/theme")

local UserInputService = game:GetService("UserInputService")

local Settings = {}

local COLORS = {
	{ "Main", "Main" }, { "Logo", "Logo" }, { "Accent", "Accent" }, { "Active Pill", "Pill" }, { "Text", "Text" }, { "Tab Icons", "TabIcons" },
	{ "Backdrop", "Backdrop", true }, { "Islands", "Island", true }, { "Cards", "Panel", true }, { "Controls", "Control", true },
}
local SIZES = { 75, 85, 100, 115, 130, 150 }

local function flag(name)
	return function(get)
		return get(name)
	end
end

local function isSeason()
	local now = os.date("*t")
	return now.month == 12 or now.month == 1 and now.day <= 6
end

local function isNotChristmas(get)
	return not get("ui_christmas")
end

local function colors(ui, card, chosen)
	local store, theme = ui.Store, ui.Theme
	local presets = table.clone(Theme.Presets)
	table.insert(presets, { Key = "Custom", Text = "Custom" })
	card:Dropdown({ Flag = "ui_preset", Text = "Preset", Default = chosen, Options = presets, When = isNotChristmas })
	for _, entry in ipairs(COLORS) do
		local text, name, hasAlpha = entry[1], entry[2], entry[3]
		local colorFlag, alphaFlag = "ui_color_" .. name, "ui_alpha_" .. name
		store:Define(colorFlag, theme.colors[name][1])
		store:OnChange(colorFlag, function(color)
			theme:SetColor(name, color)
		end)
		if hasAlpha then
			store:Define(alphaFlag, theme.colors[name][2], function(value)
				return math.clamp(value, 0, 1)
			end)
			store:OnChange(alphaFlag, function(alpha)
				theme:SetColor(name, theme.colors[name][1], alpha)
			end)
		end
		card:ThemeColor({
			Text = text,
			HasAlpha = hasAlpha,
			When = isNotChristmas,
			Get = function()
				return theme.colors[name]
			end,
			Set = function(color, alpha)
				store:Set(colorFlag, color)
				if hasAlpha then
					store:Set(alphaFlag, alpha)
				end
				store:Set("ui_preset", "Custom")
			end,
		})
	end
	store:OnChange("ui_preset", function(key, isLoading)
		if isLoading or key == "Custom" then
			return
		end
		local wanted = Theme.PresetColors(key)
		for _, entry in ipairs(COLORS) do
			store:Set("ui_color_" .. entry[2], wanted[entry[2]][1])
			if entry[3] then
				store:Set("ui_alpha_" .. entry[2], wanted[entry[2]][2])
			end
		end
	end)
end

function Settings.Make(ui, options)
	local store = ui.Store
	local isBlurred = options.HasBlur ~= false
	local tab = not options.Page and ui:Tab({ Name = options.Name or "Settings", Icon = options.Icon or "settings" }) or nil
	local left, right = (options.Page or tab:Page()):Columns()

	if options.HasChristmas ~= false then
		left:Card("Christmas"):Toggle({ Flag = "ui_christmas", Text = "Christmas Theme", Default = isSeason() })
		store:OnChange("ui_christmas", function(isOn)
			ui.Holiday:Set(isOn)
		end)
		ui.Holiday:Set(isSeason())
	end

	colors(ui, left:Card("Colors"), ui.options.Preset or "Glass")

	local motion = right:Card("Animations")
	local isMoving = flag("ui_motion")
	motion:Toggle({ Flag = "ui_motion", Text = "Animations", Default = not ui.Motion.isOff })
	motion:Dropdown({ Flag = "ui_opening", Text = "Open and Close", Default = ui.opening, Options = Motion.Openings, When = isMoving })
	motion:Dropdown({ Flag = "ui_turning", Text = "Change Page", Default = ui.turning, Options = Motion.Turns, When = isMoving })
	motion:Slider({ Flag = "ui_speed", Text = "Speed", Min = 50, Max = 200, Step = 10, Default = math.floor(ui.Motion.speed * 100 + 0.5), Format = "%d%%", When = isMoving })
	motion:Slider({ Flag = "ui_bounce", Text = "Bounce", Min = 0, Max = 300, Step = 25, Default = math.floor(ui.Motion.bounce * 100 + 0.5), Format = "%d%%", When = isMoving, Hint = "How far switches and Pop swing past their end." })
	local play = motion:Buttons({ { Text = "Play", Icon = "play", Clicked = function()
		ui:Show(false)
		task.delay(0.45 / ui.Motion.speed, function()
			ui:Show(true)
		end)
	end } })[1]
	ui:Depend(isMoving, play.SetEnabled)
	store:OnChange("ui_motion", function(isOn)
		ui:SetMotion({ IsOff = not isOn })
	end)
	store:OnChange("ui_opening", function(key)
		ui:SetMotion({ Opening = key })
	end)
	store:OnChange("ui_turning", function(key)
		ui:SetMotion({ Turning = key })
	end)
	store:OnChange("ui_speed", function(value)
		ui:SetMotion({ Speed = value / 100 })
	end)
	store:OnChange("ui_bounce", function(value)
		ui:SetMotion({ Bounce = value / 100 })
	end)

	local glass = right:Card("Glass")
	glass:Toggle({ Flag = "ui_blur", Text = "Blur Behind the Menu", Default = isBlurred, Hint = "Needs a graphics quality of about 8 or more." })
	glass:Slider({ Flag = "ui_transparency", Text = "Transparency", Min = 0, Max = 80, Step = 5, Default = 0, Format = "%d%%" })
	local function blur(isOn)
		ui.Theme:SetBlurred(isOn)
		ui.Blur:Set(isOn)
	end
	blur(isBlurred)
	store:OnChange("ui_blur", blur)
	store:OnChange("ui_transparency", function(value)
		ui.Theme:SetOpacity(1 - value / 100)
	end)

	local window = right:Card("Window")
	window:Toggle({ Flag = "ui_slim", Text = "Icons Only Sidebar", Default = ui.slim.target == 1 })
	local sizes = {}
	for i, size in ipairs(SIZES) do
		sizes[i] = { Key = tostring(size), Text = size .. "%" }
	end
	window:Dropdown({ Flag = "ui_size", Text = "Size", Default = "100", Options = sizes })
	window:Dropdown({ Flag = "ui_font", Text = "Font", Default = ui.options.Font or "Inter", Options = Kit.Families })
	window:Slider({ Flag = "ui_roundness", Text = "Round Corners", Min = 0, Max = 150, Step = 10, Default = math.floor(Kit.roundness * 100 + 0.5), Format = "%d%%" })
	store:OnChange("ui_slim", function(isSlim)
		ui:SetSlim(isSlim)
	end)
	store:OnChange("ui_size", function(size)
		ui:SetScale(tonumber(size) / 100)
	end)
	store:OnChange("ui_font", function(key)
		ui:SetFont(key)
	end)
	store:OnChange("ui_roundness", function(value)
		ui:SetRoundness(value / 100)
	end)

	if options.HasNotices ~= false then
		local notices = right:Card("Notifications")
		notices:Toggle({ Flag = "ui_notices", Text = "Enabled", Default = true })
		notices:Slider({ Flag = "ui_notice_seconds", Text = "Duration", Min = 1, Max = 10, Default = 4, Format = "%ds", When = flag("ui_notices") })
	end

	if options.HasKey ~= false then
		right:Card("Shortcut"):Keybind({ Flag = "ui_key", Text = "Show or Hide Menu", Default = Enum.KeyCode.RightShift })
		ui:Track(UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode.Name == store:Get("ui_key") and not ui.listeningForKey and not UserInputService:GetFocusedTextBox() then
				ui:Show(not ui.isOpen)
			end
		end))
	end

	if options.Extra then
		options.Extra(left)
	end
	left:Card("Reset"):Buttons({ { Text = "Reset Look", Icon = "refresh", Clicked = function()
		for name, default in pairs(store.defaults) do
			if name:match("^ui_") and name ~= "ui_key" and not name:match("^ui_notice") then
				store:Set(name, default)
			end
		end
	end } })
	return tab
end

return Settings
