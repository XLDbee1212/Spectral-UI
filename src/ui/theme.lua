local Theme = {}
Theme.__index = Theme

Theme.Defaults = {
	Main = { Color3.fromRGB(255, 255, 255), 1 },
	Logo = { Color3.fromRGB(255, 255, 255), 1 },
	Accent = { Color3.fromRGB(255, 255, 255), 1 },
	Pill = { Color3.fromRGB(246, 246, 246), 1 },
	Text = { Color3.fromRGB(251, 251, 251), 1 },
	TabIcons = { Color3.fromRGB(251, 251, 251), 1 },
	Backdrop = { Color3.fromRGB(24, 24, 24), 0.56 },
	Island = { Color3.fromRGB(29, 29, 29), 0.38 },
	Panel = { Color3.fromRGB(42, 42, 42), 0.42 },
	Control = { Color3.fromRGB(42, 42, 42), 0.77 },
}

local WHITE = Color3.new(1, 1, 1)

local function tinted(r, g, b)
	local accent = Color3.fromRGB(r, g, b)
	local hue = accent:ToHSV()
	return {
		Main = { accent, 1 },
		Logo = { accent, 1 },
		Accent = { accent, 1 },
		Pill = { accent, 1 },
		Text = { WHITE:Lerp(accent, 0.05), 1 },
		TabIcons = { WHITE:Lerp(accent, 0.3), 1 },
		Backdrop = { Color3.fromHSV(hue, 0.5, 0.1), 0.62 },
		Island = { Color3.fromHSV(hue, 0.45, 0.13), 0.42 },
		Panel = { Color3.fromHSV(hue, 0.4, 0.23), 0.42 },
		Control = { Color3.fromHSV(hue, 0.4, 0.25), 0.77 },
	}
end

Theme.Presets = {
	{ Key = "Glass", Text = "Glass", Colors = {} },
	{ Key = "Midnight", Text = "Midnight", Colors = tinted(132, 156, 255) },
	{ Key = "Ocean", Text = "Ocean", Colors = tinted(72, 202, 228) },
	{ Key = "Emerald", Text = "Emerald", Colors = tinted(84, 220, 152) },
	{ Key = "Violet", Text = "Violet", Colors = tinted(182, 138, 255) },
	{ Key = "Rose", Text = "Rose", Colors = tinted(255, 128, 166) },
	{ Key = "Sunset", Text = "Sunset", Colors = tinted(255, 160, 92) },
	{ Key = "Black", Text = "Black", Colors = {
		Backdrop = { Color3.fromRGB(0, 0, 0), 1 },
		Island = { Color3.fromRGB(4, 4, 4), 1 },
		Panel = { Color3.fromRGB(16, 16, 16), 1 },
		Control = { Color3.fromRGB(32, 32, 32), 1 },
	} },
	{ Key = "Light", Text = "Light", Colors = {
		Main = { Color3.fromRGB(46, 108, 246), 1 },
		Logo = { Color3.fromRGB(46, 108, 246), 1 },
		Accent = { Color3.fromRGB(46, 108, 246), 1 },
		Pill = { Color3.fromRGB(46, 108, 246), 1 },
		Text = { Color3.fromRGB(24, 26, 32), 1 },
		TabIcons = { Color3.fromRGB(44, 48, 58), 1 },
		Backdrop = { Color3.fromRGB(226, 229, 236), 0.8 },
		Island = { Color3.fromRGB(242, 244, 248), 0.7 },
		Panel = { Color3.fromRGB(255, 255, 255), 0.72 },
		Control = { Color3.fromRGB(214, 218, 227), 0.9 },
	} },
}
local RED = Color3.fromRGB(232, 58, 64)
local HOLIDAY = {
	Main = { Color3.fromRGB(255, 244, 240), 1 },
	Logo = { Color3.fromRGB(255, 250, 248), 1 },
	Accent = { RED, 1 },
	Pill = { RED, 1 },
	Text = { Color3.fromRGB(252, 250, 246), 1 },
	TabIcons = { Color3.fromRGB(246, 236, 224), 1 },
	Backdrop = { Color3.fromRGB(40, 10, 14), 0.66 },
	Island = { Color3.fromRGB(10, 30, 21), 0.56 },
	Panel = { Color3.fromRGB(34, 66, 48), 0.42 },
	Control = { Color3.fromRGB(44, 80, 60), 0.77 },
}

local DARK_INK = Color3.fromRGB(20, 20, 22)
local LIGHT_INK = Color3.fromRGB(247, 247, 248)

local function linear(c)
	return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
end

local function luminance(color)
	return 0.2126 * linear(color.R) + 0.7152 * linear(color.G) + 0.0722 * linear(color.B)
end

local function contrast(a, b)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

function Theme.Mix(a, b, t)
	return { a[1]:Lerp(b[1], t), a[2] + (b[2] - a[2]) * t }
end

function Theme.WithAlpha(paint, alpha)
	return { paint[1], alpha }
end

function Theme.new(motion)
	local self = setmetatable({ colors = {}, shown = {}, opacity = 1, draws = {}, isBlurred = false }, Theme)
	for name, paint in pairs(Theme.Defaults) do
		self.colors[name], self.shown[name] = paint, paint
	end
	self:Build()
	if motion then
		self.blended = 1
		self.blend = motion:Ease(1, function()
			local t = self.blend.v
			local share = self.blended < 1 and (t - self.blended) / (1 - self.blended) or 1
			self.blended = t
			for name, paint in pairs(self.colors) do
				self.shown[name] = Theme.Mix(self.shown[name], paint, share)
			end
			self:Draw()
		end, 16)
	end
	return self
end

function Theme:Reset()
	self.opacity = 1
	self:SetPreset("Glass")
end

function Theme:Build()
	local c, glass = self.isHoliday and HOLIDAY or self.shown, self.opacity
	local function thin(paint)
		return { paint[1], math.clamp(paint[2] * glass, 0, 1) }
	end
	local function shifted(color, by)
		return Color3.new(math.clamp(color.R + by, 0, 1), math.clamp(color.G + by, 0, 1), math.clamp(color.B + by, 0, 1))
	end
	local function pane(paint)
		local alpha = self.isBlurred and paint[2] or paint[2] + (1 - paint[2]) * 0.75
		return { paint[1], math.clamp(alpha * glass, 0, 1) }
	end
	local well = thin(c.Control)
	local text = c.Text[1]
	local pill = luminance(c.Pill[1])
	local isLight = luminance(c.Island[1]) > 0.5
	self.pal = {
		Backdrop = pane(c.Backdrop),
		Island = pane(c.Island),
		Panel = thin(c.Panel),
		Well = well,
		WellHover = { shifted(well[1], luminance(well[1]) > 0.5 and -0.06 or 0.042), math.min(1, well[2] + 0.08) },
		Popup = { shifted(c.Island[1], 0.018), 1 },
		Text = { text, 1 },
		Secondary = { text, 158 / 255 },
		Muted = { text, 104 / 255 },
		Edge = { text, 26 / 255 },
		RowHover = { text, 12 / 255 },
		Rim = { WHITE, 16 / 255 },
		Shadow = { Color3.new(0, 0, 0), (isLight and 36 or 140) / 255 },
		KnobOff = { text, 150 / 255 },
		Pill = { c.Pill[1], 1 },
		PillInk = { contrast(pill, luminance(DARK_INK)) >= contrast(pill, luminance(LIGHT_INK)) and DARK_INK or LIGHT_INK, 1 },
		Main = { c.Main[1], 1 },
		Logo = { c.Logo[1], 1 },
		Accent = { c.Accent[1], 1 },
		AccentDim = { c.Accent[1], 0.16 },
		TabIcon = { c.TabIcons[1], 1 },
		Error = { Color3.fromRGB(229, 96, 122), 1 },
	}
end

function Theme:Bind(draw)
	self.draws[draw] = true
	draw()
	return function()
		self.draws[draw] = nil
	end
end

function Theme:Draw()
	self:Build()
	for draw in pairs(self.draws) do
		draw()
	end
end

function Theme:Refresh()
	if self.isWaiting then
		return
	end
	self.isWaiting = true
	task.defer(function()
		self.isWaiting = false
		self:Draw()
	end)
end

function Theme:Change()
	if self.blend then
		self.blended = 0
		self.blend:Snap(0)
		self.blend:Set(1)
	else
		for name, paint in pairs(self.colors) do
			self.shown[name] = paint
		end
		self:Refresh()
	end
end

function Theme:Finish()
	if self.blend then
		self.blend:Snap(1)
		self.blended = 1
	end
	for name, paint in pairs(self.colors) do
		self.shown[name] = paint
	end
	self:Draw()
end

function Theme:SetColor(name, color, alpha)
	self.colors[name] = { color, alpha or self.colors[name][2] }
	self:Change()
end

function Theme.PresetColors(key)
	for _, preset in ipairs(Theme.Presets) do
		if preset.Key == key then
			local colors = table.clone(Theme.Defaults)
			for name, paint in pairs(preset.Colors) do
				colors[name] = paint
			end
			return colors
		end
	end
	error("no preset called " .. tostring(key))
end

function Theme:SetPreset(key)
	self.colors = Theme.PresetColors(key)
	self:Change()
end

function Theme:SetOpacity(opacity)
	self.opacity = math.clamp(opacity, 0.2, 1)
	self:Refresh()
end

function Theme:SetHoliday(isOn)
	self.isHoliday = isOn
	self:Refresh()
end

function Theme:SetBlurred(isBlurred)
	self.isBlurred = isBlurred
	self:Refresh()
end

return Theme
