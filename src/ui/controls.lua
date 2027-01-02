local Kit = import("ui/kit")
local Theme = import("ui/theme")
local Popups = import("ui/popups")
local UserInputService = game:GetService("UserInputService")

local New, Mix, WithAlpha = Kit.New, Theme.Mix, Theme.WithAlpha

local PADDING = 12
local INSET = 8
local ROW = 32
local GAP = 8
local DISABLED = 0.6

local Card = {}
Card.__index = Card

function Card.new(column, title)
	local ui = column.ui
	local self = setmetatable({ ui = ui, column = column, used = 0, title = title and 23 or 0 }, Card)
	self.holder = New("Frame", { Name = title or "Card", Size = UDim2.new(1, 0, 0, 0) }, column.frame)
	if title then
		local label = Kit.Text(self.holder, { Text = title, TextSize = 15, Position = UDim2.fromOffset(PADDING + INSET, 0), Size = UDim2.new(1, -2 * (PADDING + INSET), 0, 15) })
		ui.Theme:Bind(function()
			Kit.Ink(label, ui.Theme.pal.Text)
		end)
	end
	self.panel = Kit.Ringed("Frame", { Name = "Panel", Position = UDim2.fromOffset(0, self.title), Size = UDim2.new(1, 0, 1, -self.title) }, 12, self.holder)
	ui.Theme:Bind(function()
		self.panel:Draw(ui.Theme.pal, ui.Theme.pal.Panel)
	end)
	self:Resize()
	return self
end

function Card:Resize()
	self.height = self.title + 2 * PADDING + self.used
	if self.fader then
		self.fader.Size = UDim2.new(1, 0, 0, self.height)
	end
	self.column:Layout()
end

function Card:ShowWhen(when)
	local ui, holder = self.ui, self.holder
	self.fader = New("CanvasGroup", { Name = "Fader", Size = UDim2.new(1, 0, 0, self.height), Visible = false }, holder)
	local parts = {}
	for _, part in ipairs(holder:GetChildren()) do
		if part:IsA("GuiObject") and part ~= self.fader then
			table.insert(parts, part)
		end
	end
	local isMoving = false
	local function draw()
		local t = self.shown.v
		if isMoving ~= (t > 0 and t < 1) then
			isMoving = not isMoving
			for _, part in ipairs(parts) do
				part.Parent = isMoving and self.fader or holder
			end
			self.fader.Visible, holder.ClipsDescendants = isMoving, isMoving
		end
		self.share = t * t * (3 - 2 * t)
		self.fader.GroupTransparency = 1 - math.clamp(t * 1.4 - 0.4, 0, 1)
		holder.Visible = t > 0
		self.column:Layout()
	end
	self.shown = ui.Motion:Clock(0, draw, 0.32)
	local isFirst = true
	ui:Depend(when, function(isShown)
		if isFirst then
			isFirst = false
			self.shown:Snap(isShown and 1 or 0)
			draw()
		else
			self.shown:Set(isShown and 1 or 0)
		end
	end)
	return self
end

function Card:Place(height)
	local y = self.used > 0 and self.used + GAP or 0
	self.used = y + height
	self:Resize()
	return { Position = UDim2.fromOffset(PADDING, PADDING + y), Size = UDim2.new(1, -2 * PADDING, 0, height) }
end

function Card:Custom(height)
	return New("Frame", self:Place(height), self.panel.frame)
end

local function makeRow(card, options, height)
	local ui = card.ui
	local row = { ui = ui, enabled = true }
	row.frame = New("TextButton", card:Place(height or ROW), card.panel.frame)
	row.frame.Name = options.Text
	row.frame.Text = ""
	row.frame.AutoButtonColor = false
	Kit.Corner(row.frame, 8)
	row.label = Kit.Text(row.frame, { Text = options.Text, Position = UDim2.fromOffset(INSET, 0), Size = UDim2.new(1, -2 * INSET, 1, 0) })
	local function draw()
		row.draw()
	end
	row.hover = ui.Motion:Ease(0, draw)
	row.on = ui.Motion:Ease(1, draw)
	Kit.Hover(row.frame, function(isHovered)
		row.isHovered = isHovered
		row.hover:Set(isHovered and 1 or 0)
		if options.Hint then
			if isHovered then
				ui.Popups:Hint(row, { Text = options.Hint, Anchor = row.frame })
			else
				ui.Popups:EndHint(row)
			end
		end
	end)
	function row.SetEnabled(isEnabled)
		if row.enabled ~= isEnabled then
			row.enabled = isEnabled
			row.on:Set(isEnabled and 1 or 0)
		end
	end
	function row.Dim()
		return DISABLED + (1 - DISABLED) * row.on.v
	end
	function row.Start(drawRow)
		row.draw = drawRow
		ui.Theme:Bind(draw)
		if options.When then
			ui:Depend(options.When, row.SetEnabled)
			row.on:Snap(row.enabled and 1 or 0)
			draw()
		end
	end
	return row
end

local function checkBoolean(value)
	return value
end

function Card:Toggle(options)
	local ui, store = self.ui, self.ui.Store
	if options.Default ~= nil then
		store:Define(options.Flag, options.Default, checkBoolean, options.Transient)
	end
	local row = makeRow(self, options)
	row.label.Size = UDim2.new(1, -(2 * INSET + 36 + 8), 1, 0)
	local track = Kit.Ringed("Frame", { Name = "Switch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -INSET, 0.5, 0), Size = UDim2.fromOffset(36, 20) }, 10, row.frame)
	local knob = New("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5) }, track.frame)
	Kit.Corner(knob, 8)
	local slide, held
	local function draw()
		local pal, dim = ui.Theme.pal, row.Dim()
		local lit = math.clamp(slide.v, 0, 1)
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, Mix(pal.Muted, pal.Text, math.max(lit, row.hover.v * 0.55)), dim)
		track:Draw(pal, Mix(pal.Well, pal.Pill, lit), nil, dim)
		Kit.Fill(knob, Mix(pal.KnobOff, pal.PillInk, lit), dim)
		local stretch = 4 * lit * (1 - lit) * 5 + held.v * 3
		knob.Size = UDim2.fromOffset(14 + stretch, 14 + held.v)
		knob.Position = UDim2.new(0, 10 + 16 * lit + (0.5 - lit) * held.v * 3, 0.5, 0)
	end
	slide = ui.Motion:Spring(store:Get(options.Flag) and 1 or 0, draw, 20, 0.9)
	held = ui.Motion:Ease(0, draw, 28)
	row.Start(draw)
	store:OnChange(options.Flag, function(value)
		slide:Set(value and 1 or 0)
	end)
	row.frame.InputBegan:Connect(function(input)
		if Kit.IsPress(input) then
			held:Set(1)
		end
	end)
	row.frame.InputEnded:Connect(function(input)
		if Kit.IsPress(input) then
			held:Set(0)
		end
	end)
	row.frame.MouseLeave:Connect(function()
		held:Set(0)
	end)
	row.frame.Activated:Connect(function()
		if options.Ask and not store:Get(options.Flag) then
			options.Ask(function()
				store:Set(options.Flag, true)
			end)
			return
		end
		store:Set(options.Flag, not store:Get(options.Flag))
	end)
	return row
end

function Card:Slider(options)
	local ui, store = self.ui, self.ui.Store
	local min, max, step = options.Min, options.Max, options.Step or 1
	local function check(value)
		return math.clamp(math.floor((value - min) / step + 0.5) * step + min, min, max)
	end
	store:Define(options.Flag, options.Default, check, options.Transient)
	local row = makeRow(self, options)
	local zone = New("TextButton", { Name = "Zone", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -INSET, 0, 0), Size = UDim2.new(1, -178, 1, 0) }, row.frame)
	New("UISizeConstraint", { MinSize = Vector2.new(60, 0), MaxSize = Vector2.new(108, math.huge) }, zone)
	local rail = New("Frame", { Name = "Rail", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6) }, zone)
	Kit.Corner(rail, 3)
	local fill = New("Frame", { Name = "Fill" }, rail)
	Kit.Corner(fill, 3)
	local halo = New("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5) }, zone)
	Kit.Corner(halo, 11)
	local knob = New("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5) }, zone)
	Kit.Corner(knob, 10)
	local number = Kit.Text(row.frame, { Name = "Value", TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.None, AnchorPoint = Vector2.new(1, 0) })
	local share, held
	local function format(value)
		if type(options.Format) == "function" then
			return options.Format(value)
		end
		return string.format(options.Format or "%d", value)
	end
	local function draw()
		local pal, on = ui.Theme.pal, row.on.v
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, Mix(pal.Muted, pal.Text, on))
		Kit.Ink(number, Mix(pal.Muted, pal.Secondary, on))
		Kit.Fill(rail, pal.WellHover)
		Kit.Fill(fill, Mix(WithAlpha(pal.Muted, 0.18), pal.Accent, on))
		local width = 13 + 1.6 * row.hover.v + 4 * held.v
		local at = UDim2.new(share.v, 7 - 14 * share.v, 0.5, 0)
		fill.Size = UDim2.new(share.v, 7 - 14 * share.v, 1, 0)
		knob.Position, halo.Position = at, at
		knob.Size = UDim2.fromOffset(width, 13 + 1.6 * row.hover.v + 0.6 * held.v)
		local off = pal.Text[1]
		Kit.Fill(knob, Mix({ Color3.new(off.R * 0.42, off.G * 0.42, off.B * 0.42), 1 }, Mix(pal.Pill, pal.Text, row.hover.v), on))
		halo.Size = UDim2.fromOffset(width + 8, 22)
		Kit.Fill(halo, WithAlpha(pal.Accent, 0.16 * held.v))
	end
	local function shareOf(value)
		return (value - min) / (max - min)
	end
	share = ui.Motion:Ease(shareOf(store:Get(options.Flag)), draw, 30)
	held = ui.Motion:Ease(0, draw, 28)
	local function place()
		local width = zone.AbsoluteSize.X / ui.scale.Scale
		local right = INSET + width + 12
		number.Position = UDim2.new(1, -right, 0, 0)
		number.Size = UDim2.new(0, 70, 1, 0)
		row.label.Size = UDim2.new(1, -(INSET + right + 6 + math.max(36, math.ceil(number.TextBounds.X / ui.scale.Scale))), 1, 0)
	end
	local function show(value)
		number.Text = format(value)
		place()
	end
	show(store:Get(options.Flag))
	ui:Watch(zone, "AbsoluteSize", place)
	ui:Watch(number, "TextBounds", place)
	row.Start(draw)
	store:OnChange(options.Flag, function(value)
		share:Set(shareOf(value))
		show(value)
	end)
	ui:Drag(zone, function(position)
		local width = zone.AbsoluteSize.X
		local at = (position.X - zone.AbsolutePosition.X - 7 * ui.scale.Scale) / math.max(1, width - 14 * ui.scale.Scale)
		local value = check(min + math.clamp(at, 0, 1) * (max - min))
		store:Set(options.Flag, value)
		if options.Changed then
			options.Changed(value)
		end
	end, function(isHeld)
		held:Set(isHeld and 1 or 0)
	end)
	return row
end

function Card:Dropdown(options)
	local ui, store = self.ui, self.ui.Store
	local known = {}
	for _, item in ipairs(options.Options) do
		known[item.Key] = item
	end
	store:Define(options.Flag, options.Default or {}, function(value)
		if not options.Multi then
			return known[value] and value or nil
		end
		for key in pairs(value) do
			if not known[key] then
				value[key] = nil
			end
		end
		return value
	end)
	local row = makeRow(self, { Text = options.Text, When = options.When, Hint = options.Hint })
	local pill = Kit.Ringed("Frame", { Name = "Pill", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -INSET, 0.5, 0), Size = UDim2.new(1, -124, 0, 26) }, 13, row.frame)
	New("UISizeConstraint", { MinSize = Vector2.new(48, 0), MaxSize = Vector2.new(138, math.huge) }, pill.frame)
	local icon = Kit.Picture(pill.frame, nil, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(18, 18) })
	local preview = Kit.Text(pill.frame, { Name = "Preview" })
	local chevron = Kit.Picture(pill.frame, "chevron-down", { Name = "Chevron", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(14, 14) })
	local open, swap
	local left = 12
	local function draw()
		local pal, dim = ui.Theme.pal, row.Dim()
		local lit = open.v
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, pal.Text, dim)
		pill:Draw(pal, Mix(pal.Well, pal.WellHover, math.max(row.hover.v, lit)), Mix(pal.Rim, WithAlpha(pal.Text, 0.16), math.max(row.hover.v * 0.6, lit)), dim)
		Kit.Ink(preview, pal.Text, dim * swap.v)
		preview.Position = UDim2.fromOffset(left + 8 * (1 - swap.v), 0)
		icon.ImageTransparency = 1 - dim * swap.v
		Kit.Tint(chevron, Mix(pal.Secondary, pal.Accent, lit), dim)
		chevron.Rotation = 180 * lit
	end
	open = ui.Motion:Ease(0, draw)
	swap = ui.Motion:Ease(1, draw, 18)
	local function place()
		row.label.Size = UDim2.new(1, -(2 * INSET + pill.frame.AbsoluteSize.X / ui.scale.Scale + 8), 1, 0)
	end
	local function isChosen(key)
		local value = store:Get(options.Flag)
		if options.Multi then
			return value[key] == true
		end
		return value == key
	end
	local function show()
		local text, picture, count = options.Nothing or "None", nil, 0
		for _, item in ipairs(options.Options) do
			if isChosen(item.Key) then
				count += 1
				text, picture = item.Text, not item.Make and item.Icon or nil
			end
		end
		if count > 1 then
			text, picture = count .. " selected", nil
		end
		if options.Multi then
			picture = nil
		end
		if preview.Text ~= text and preview.Text ~= "" then
			swap:Snap(0)
			swap:Set(1)
		end
		preview.Text = text
		icon.Visible = picture ~= nil
		if picture then
			icon.Image = Kit.Asset(picture)
		end
		left = picture and 32 or 12
		preview.Size = UDim2.new(1, -(left + 24), 1, 0)
	end
	show()
	place()
	ui:Watch(pill.frame, "AbsoluteSize", place)
	row.Start(draw)
	store:OnChange(options.Flag, show)
	local function chosenHint()
		for _, item in ipairs(options.Options) do
			if item.Hint and not options.Multi and isChosen(item.Key) then
				return item
			end
		end
	end
	if not options.Hint then
		Kit.Hover(row.frame, function(isHovered)
			local item = chosenHint()
			if isHovered and item and not ui.Popups:IsOpen() then
				ui.Popups:Hint(row, { Title = item.Text, Text = item.Hint, Anchor = pill.frame, Beside = true })
			else
				ui.Popups:EndHint(row)
			end
		end)
	end
	row.frame.Activated:Connect(function()
		ui.Popups:EndHint(row)
		open:Set(1)
		ui.Popups:List({
			Anchor = pill.frame,
			Options = options.Options,
			Lock = options.Lock,
			IsChosen = isChosen,
			StaysOpen = options.Multi,
			Pick = function(key)
				if options.Multi then
					local set = table.clone(store:Get(options.Flag))
					set[key] = not set[key] or nil
					store:Set(options.Flag, set)
				else
					store:Set(options.Flag, key)
				end
			end,
			Closed = function()
				open:Set(0)
			end,
		})
	end)
	return row
end

function Card:MultiDropdown(options)
	options.Multi = true
	return self:Dropdown(options)
end

function Card:Pictures(options)
	local ui, store = self.ui, self.ui.Store
	local COLUMNS, LEAST, TALL, SPACE = 4, 88, 62, 6
	local known = {}
	for _, item in ipairs(options.Options) do
		known[item.Key] = item
	end
	store:Define(options.Flag, options.Default or {}, function(value)
		if not options.Multi then
			return known[value] and value or nil
		end
		for key in pairs(value) do
			if not known[key] then
				value[key] = nil
			end
		end
		return value
	end)
	local frame = self:Custom(math.ceil(#options.Options / COLUMNS) * (TALL + SPACE) - SPACE)
	local cells, isOn = {}, true
	local function isChosen(key)
		local value = store:Get(options.Flag)
		if options.Multi then
			return value[key] == true
		end
		return value == key
	end
	local function drawCell(cell)
		local pal, lit = ui.Theme.pal, cell.lit.v
		local dim = isOn and 1 or 0.45
		Kit.Fill(cell.frame, Mix(pal.Well, pal.RowHover, math.max(lit, cell.hover.v)), dim)
		cell.stroke.Color, cell.stroke.Transparency = pal.Accent[1], 1 - lit * dim
		if cell.setBright then
			cell.setBright((0.4 + 0.15 * cell.hover.v * (1 - lit) + 0.6 * lit) * (isOn and 1 or 0.6))
		else
			cell.icon.ImageTransparency = 1 - (0.28 + 0.14 * cell.hover.v * (1 - lit) + 0.72 * lit) * dim
		end
		Kit.Ink(cell.name, Mix(pal.Muted, pal.Text, lit), dim)
		Kit.Fill(cell.badge, pal.Accent, lit * dim)
		Kit.Tint(cell.tick, pal.PillInk, lit * dim)
	end
	for index, item in ipairs(options.Options) do
		local cell = { item = item }
		cells[index] = cell
		cell.frame = New("TextButton", { Name = item.Key, Text = "", AutoButtonColor = false }, frame)
		Kit.Corner(cell.frame, 9)
		cell.stroke = New("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1.5 }, cell.frame)
		if item.Make then
			cell.icon, cell.setBright = item.Make()
		end
		if cell.icon then
			cell.icon.AnchorPoint, cell.icon.Position, cell.icon.Size, cell.icon.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 4), UDim2.fromOffset(38, 38), cell.frame
		else
			cell.icon = Kit.Picture(cell.frame, item.Icon, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(30, 30) })
			cell.icon.ImageColor3 = item.Tint or Color3.new(1, 1, 1)
		end
		cell.name = Kit.Text(cell.frame, { Name = "Name", Text = item.Short or item.Text, FontFace = Kit.Fonts.Medium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 2, 1, -20), Size = UDim2.new(1, -4, 0, 14) })
		cell.badge = New("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(16, 16) }, cell.frame)
		Kit.Corner(cell.badge, 8)
		cell.tick = Kit.Picture(cell.badge, "check", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(11, 11) })
		local function draw()
			if cell.lit and cell.hover then
				drawCell(cell)
			end
		end
		cell.lit, cell.hover = ui.Motion:Ease(isChosen(item.Key) and 1 or 0, draw), ui.Motion:Ease(0, draw)
		Kit.Hover(cell.frame, function(isHovered)
			cell.hover:Set(isHovered and 1 or 0)
		end)
		cell.frame.Activated:Connect(function()
			if options.Multi then
				local set = table.clone(store:Get(options.Flag))
				set[item.Key] = not set[item.Key] or nil
				store:Set(options.Flag, set)
			else
				store:Set(options.Flag, item.Key)
			end
		end)
	end
	local function place(columns)
		for index, cell in ipairs(cells) do
			local column, row = (index - 1) % columns, (index - 1) // columns
			cell.frame.Position = UDim2.new(column / columns, column * SPACE / columns, 0, row * (TALL + SPACE))
			cell.frame.Size = UDim2.new(1 / columns, -SPACE * (columns - 1) / columns, 0, TALL)
		end
	end
	place(COLUMNS)
	if options.IsLast then
		local shown = COLUMNS
		ui:Watch(frame, "AbsoluteSize", function()
			local width = frame.AbsoluteSize.X / ui.scale.Scale
			local columns = math.max(1, math.floor((width + SPACE) / (LEAST + SPACE)))
			if width >= 1 and columns ~= shown then
				shown = columns
				place(columns)
				local height = math.ceil(#cells / columns) * (TALL + SPACE) - SPACE
				self.used += height - frame.Size.Y.Offset
				frame.Size = UDim2.new(1, -2 * PADDING, 0, height)
				self:Resize()
			end
		end)
	end
	local function drawAll()
		for _, cell in ipairs(cells) do
			drawCell(cell)
		end
	end
	ui.Theme:Bind(drawAll)
	store:OnChange(options.Flag, function()
		for _, cell in ipairs(cells) do
			cell.lit:Set(isChosen(cell.item.Key) and 1 or 0)
		end
	end)
	if options.When then
		ui:Depend(options.When, function(isEnabled)
			isOn = isEnabled
			drawAll()
		end)
	end
end

function Card:ThemeColor(options)
	local ui = self.ui
	local row = makeRow(self, options)
	local swatch = Kit.Ringed("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -INSET, 0.5, 0), Size = UDim2.fromOffset(34, 18) }, 9, row.frame)
	local code = Kit.Text(row.frame, { Name = "Code", FontFace = Kit.Fonts.Mono, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(INSET + 34 + 10), 0, 0), Size = UDim2.new(0, 110, 1, 0) })
	row.label.Size = UDim2.new(1, -(2 * INSET + 34 + 10 + 110), 1, 0)
	row.Start(function()
		local pal, paint = ui.Theme.pal, options.Get()
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, pal.Text, row.Dim())
		Kit.Ink(code, pal.Muted, row.Dim())
		code.Text = "#" .. paint[1]:ToHex():upper() .. (options.HasAlpha and string.format("  %d%%", math.floor(paint[2] * 100 + 0.5)) or "")
		swatch:Draw(pal, paint, WithAlpha(pal.Text, 0.12))
	end)
	row.frame.Activated:Connect(function()
		ui.Popups:Color({ Anchor = swatch.frame, Title = options.Text, Get = options.Get, Set = options.Set, HasAlpha = options.HasAlpha })
	end)
	return row
end

local KEY_NAMES = {
	RightShift = "Right Shift", LeftShift = "Left Shift", RightControl = "Right Ctrl", LeftControl = "Left Ctrl", RightAlt = "Right Alt", LeftAlt = "Left Alt",
	None = "...", PageUp = "Page Up", PageDown = "Page Down", CapsLock = "Caps Lock", BackSlash = "\\", Backquote = "`",
}

function Card:Keybind(options)
	local ui, store = self.ui, self.ui.Store
	store:Define(options.Flag, options.Default and options.Default.Name or "None", function(name)
		if name == "None" then
			return name
		end
		local ok = pcall(function()
			return Enum.KeyCode[name]
		end)
		return ok and name or nil
	end)
	local row = makeRow(self, options)
	local key = Kit.Ringed("Frame", { Name = "Key", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -INSET, 0.5, 0) }, 7, row.frame)
	local name = Kit.Text(key.frame, { Name = "Name", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None })
	local listening, lit, width = nil, nil, nil
	local function draw()
		local pal = ui.Theme.pal
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, pal.Text, row.Dim())
		key:Draw(pal, Mix(pal.Well, pal.WellHover, math.max(row.hover.v, lit.v)), Mix(pal.Rim, WithAlpha(pal.Text, 0.45), lit.v), row.Dim())
		Kit.Ink(name, Mix(pal.Text, pal.Secondary, lit.v), row.Dim())
		key.frame.Size = UDim2.fromOffset(math.floor(width.v + 0.5), 24)
		row.label.Size = UDim2.new(1, -(2 * INSET + math.floor(width.v + 0.5) + 8), 1, 0)
	end
	lit = ui.Motion:Ease(0, draw)
	width = ui.Motion:Ease(40, draw)
	local function measure()
		return math.max(40, math.ceil(name.TextBounds.X / ui.scale.Scale) + 20)
	end
	local function show()
		local code = store:Get(options.Flag)
		name.Text = listening and "Press a key" or KEY_NAMES[code] or code
		width:Set(measure())
	end
	show()
	width:Snap(measure())
	ui:Watch(name, "TextBounds", function()
		width:Set(measure())
	end)
	row.Start(draw)
	store:OnChange(options.Flag, show)
	local function stop()
		if listening then
			listening:Disconnect()
			listening = nil
			ui.listeningForKey = false
			lit:Set(0)
			show()
		end
	end
	row.frame.Activated:Connect(function()
		if listening then
			stop()
			return
		end
		ui.listeningForKey = true
		listening = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				if Kit.IsPress(input) and not row.isHovered then
					stop()
				end
				return
			end
			if input.KeyCode == Enum.KeyCode.Backspace then
				store:Set(options.Flag, "None")
			elseif input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Unknown then
				store:Set(options.Flag, input.KeyCode.Name)
			end
			task.defer(stop)
		end)
		ui:Track(listening)
		lit:Set(1)
		show()
	end)
	row.Stop = stop
	return row
end

function Card:KeyValue(options)
	local ui = self.ui
	local frame = self:Custom(ROW)
	local label = Kit.Text(frame, { Text = options.Text, FontFace = Kit.Fonts.Medium, Position = UDim2.fromOffset(INSET, 0), Size = UDim2.new(0.5, -INSET, 1, 0) })
	local value = Kit.Text(frame, { Name = "Value", Text = options.Value or "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, -INSET, 1, 0) })
	ui.Theme:Bind(function()
		Kit.Ink(label, ui.Theme.pal.Secondary)
		Kit.Ink(value, ui.Theme.pal.Text)
	end)
	return {
		Set = function(text)
			if value.Text ~= text then
				value.Text = text
			end
		end,
	}
end

function Card:Meter(options)
	local ui = self.ui
	local row = makeRow(self, options, options.HasNote and 52 or 38)
	local icon = Kit.Picture(row.frame, options.Icon, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, INSET, 0.5, -4), Size = UDim2.fromOffset(options.HasNote and 28 or 20, options.HasNote and 28 or 20) })
	local value = Kit.Text(row.frame, { Name = "Value", FontFace = Kit.Fonts.Medium, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.None, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -INSET, 0, 5), Size = UDim2.new(0.6, 0, 0, 18) })
	local note = options.HasNote and Kit.Text(row.frame, { Name = "Note", FontFace = Kit.Fonts.Regular, TextSize = 13 })
	local badge = note and Kit.Picture(row.frame, nil, { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -INSET, 0, 23), Size = UDim2.fromOffset(18, 18), Visible = false })
	icon.ImageColor3 = options.Color or Color3.new(1, 1, 1)
	local rail = New("Frame", { Name = "Rail", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, INSET, 1, -4), Size = UDim2.new(1, -2 * INSET, 0, 4) }, row.frame)
	Kit.Corner(rail, 2)
	local fill = New("Frame", { Name = "Fill" }, rail)
	Kit.Corner(fill, 2)
	local share, color, left = nil, options.Color, nil
	local function place()
		local at = icon.Visible and INSET + icon.Size.X.Offset + 8 or INSET
		if at ~= left then
			left = at
			row.label.Position, row.label.Size = UDim2.fromOffset(left, 5), UDim2.new(1, -(left + INSET + 48), 0, 18)
			if note then
				note.Position, note.Size = UDim2.fromOffset(left, 23), UDim2.new(1, -(left + INSET + 24), 0, 16)
			end
		end
	end
	local function draw()
		local pal = ui.Theme.pal
		Kit.Fill(row.frame, pal.RowHover, row.hover.v)
		Kit.Ink(row.label, options.IsQuiet and pal.Secondary or pal.Text)
		Kit.Ink(value, pal.Text)
		if note then
			Kit.Ink(note, options.IsQuiet and pal.Text or pal.Secondary)
		end
		Kit.Fill(rail, WithAlpha(pal.Text, 0.12))
		Kit.Fill(fill, color and { color, 1 } or pal.Accent)
		fill.Size = UDim2.fromScale(share.v, 1)
		fill.Visible = share.v > 0.004
	end
	share = ui.Motion:Ease(0, draw, 10)
	icon.Visible = options.Icon ~= nil
	place()
	row.Start(draw)
	local picture = options.Icon
	return {
		Set = function(now)
			if now.Icon ~= nil and now.Icon ~= picture then
				picture = now.Icon
				icon.Visible = picture ~= false
				icon.Image = picture and Kit.Asset(picture) or ""
				place()
			end
			for label, text in pairs({ [row.label] = now.Text or row.label.Text, [value] = now.Value or value.Text }) do
				if label.Text ~= text then
					label.Text = text
				end
			end
			if note and now.Note and note.Text ~= now.Note then
				note.Text = now.Note
			end
			if badge and now.Badge ~= nil then
				badge.Visible = now.Badge ~= false
				if now.Badge then
					badge.Image, badge.ImageColor3 = Kit.Asset(now.Badge.Icon), now.Badge.Color
				end
			end
			if now.Hint ~= nil then
				options.Hint = now.Hint or nil
			end
			share:Set(math.clamp(now.Share or 0, 0, 1))
		end,
	}
end

function Card:Text(text, style)
	local ui = self.ui
	local frame = self:Custom(style == "Empty" and 30 or 14)
	local label = Kit.Text(frame, {
		Text = text,
		FontFace = style == "Strong" and Kit.Fonts.SemiBold or Kit.Fonts.Regular,
		Position = UDim2.fromOffset(INSET, 0),
		Size = UDim2.new(1, -2 * INSET, 1, 0),
		TextXAlignment = style == "Empty" and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
	})
	ui.Theme:Bind(function()
		Kit.Ink(label, style == "Strong" and ui.Theme.pal.Text or ui.Theme.pal.Secondary)
	end)
	return label
end

function Card:Tag(text, note)
	local ui = self.ui
	local frame = self:Custom(20)
	Kit.Tag(ui.Theme, frame, text, { Name = "Tag", Position = UDim2.fromOffset(INSET, 0), Size = UDim2.fromOffset(42, 20) })
	local label = Kit.Text(frame, { Text = note, Position = UDim2.fromOffset(INSET + 50, 0), Size = UDim2.new(1, -2 * INSET - 50, 1, 0) })
	ui.Theme:Bind(function()
		Kit.Ink(label, ui.Theme.pal.Text)
	end)
end

function Card:Grid(emptyText)
	local ui = self.ui
	local CELL, LINE = 168, 40
	local frame = self:Custom(LINE)
	local before = self.used - LINE
	local empty = Kit.Text(frame, { Name = "Empty", Text = emptyText, FontFace = Kit.Fonts.Regular, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
	local cells, list = {}, {}
	local function draw()
		local pal = ui.Theme.pal
		Kit.Ink(empty, pal.Secondary)
		for _, cell in ipairs(cells) do
			local dim = cell.isDim and 0.5 or 1
			Kit.Fill(cell.frame, pal.RowHover)
			Kit.Ink(cell.count, cell.paint or pal.Text, dim)
			Kit.Ink(cell.name, pal.Secondary, dim)
			if cell.badge then
				Kit.Ink(cell.badge.text, pal.Text, dim)
			end
		end
	end
	ui.Theme:Bind(draw)
	local function makeCell()
		local cell = { frame = New("Frame", { Name = "Item" }, frame) }
		Kit.Corner(cell.frame, 8)
		cell.icon = Kit.Picture(cell.frame, nil, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 21, 0.5, 0) })
		cell.count = Kit.Text(cell.frame, { Name = "Count", Position = UDim2.fromOffset(42, 5), Size = UDim2.new(1, -48, 0, 15) })
		cell.name = Kit.Text(cell.frame, { Name = "Name", FontFace = Kit.Fonts.Medium, TextSize = 12, Position = UDim2.fromOffset(42, 21), Size = UDim2.new(1, -48, 0, 13) })
		Kit.Hover(cell.frame, function(isHovered)
			if isHovered and cell.hint then
				ui.Popups:Hint(cell, { Text = cell.hint, Anchor = cell.frame })
			else
				ui.Popups:EndHint(cell)
			end
		end)
		return cell
	end
	local function setObject(cell, object, used)
		if cell.object == object then
			if object and object.Parent ~= cell.frame then
				object.Parent = cell.frame
			end
			return
		elseif cell.object and not used[cell.object] then
			cell.object:Destroy()
		end
		cell.object = object
		if object then
			object.AnchorPoint, object.Position, object.Size, object.Parent = Vector2.new(0.5, 0.5), UDim2.new(0, 21, 0.5, 0), UDim2.fromOffset(34, 34), cell.frame
		end
	end
	local function setBadge(cell, badge)
		if badge and not cell.badge then
			cell.badge = {
				icon = Kit.Picture(cell.frame, badge.Icon, { Name = "Badge", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0, 13), Size = UDim2.fromOffset(20, 20) }),
				text = Kit.Text(cell.frame, { Name = "BadgeText", TextTruncate = Enum.TextTruncate.None, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -7, 0, 5), Size = UDim2.fromOffset(20, 15) }),
			}
			draw()
		end
		if cell.badge then
			cell.badge.icon.Visible, cell.badge.text.Visible = badge ~= nil, badge ~= nil
			cell.badge.text.Text = badge and badge.Text or ""
		end
	end
	local shape
	local function place()
		local width = frame.AbsoluteSize.X / ui.scale.Scale
		if width < 1 then
			return
		end
		local columns = math.max(1, math.floor((width + GAP) / (CELL + GAP)))
		local rows = math.max(1, math.ceil(#list / columns))
		for i, cell in ipairs(cells) do
			local column, row = (i - 1) % columns, (i - 1) // columns
			cell.frame.Visible = i <= #list
			cell.frame.Position = UDim2.new(column / columns, column * GAP / columns, 0, row * (LINE + GAP))
			cell.frame.Size = UDim2.new(1 / columns, -GAP * (columns - 1) / columns, 0, LINE)
		end
		if shape ~= rows then
			shape = rows
			local height = rows * (LINE + GAP) - GAP
			frame.Size = UDim2.new(1, -2 * PADDING, 0, height)
			self.used = before + height
			self:Resize()
		end
	end
	ui:Watch(frame, "AbsoluteSize", place)
	return {
		Set = function(items)
			local isChanged = #items > #cells
			for i = #cells + 1, #items do
				cells[i] = makeCell()
			end
			list = items
			local used = {}
			for _, item in ipairs(items) do
				if item.Object then
					used[item.Object] = true
				end
			end
			for i, item in ipairs(items) do
				local cell = cells[i]
				cell.icon.Image, cell.icon.Size = item.Icon or "", UDim2.fromOffset(item.Size or 26, item.Size or 26)
				cell.count.Text, cell.name.Text = item.Count, item.Text
				setObject(cell, item.Object, used)
				setBadge(cell, item.Badge)
				cell.icon.Visible = item.Object == nil
				isChanged = isChanged or cell.paint ~= item.Paint or cell.isDim ~= item.IsDim
				cell.paint, cell.isDim, cell.hint = item.Paint, item.IsDim, item.Hint
				local faint = item.IsDim and 0.6 or 0
				cell.icon.ImageTransparency = faint
				if item.Object then
					item.Object.ImageTransparency = faint
				end
			end
			empty.Visible = #items == 0
			if isChanged then
				draw()
			end
			place()
		end,
	}
end

function Card:Buttons(list)
	local frame = self:Custom(ROW)
	local buttons = {}
	for i, options in ipairs(list) do
		local count = #list
		local button = Popups.Button(self.ui, frame, options)
		button.frame.Position = UDim2.new((i - 1) / count, (i - 1) * GAP / count, 0, 0)
		button.frame.Size = UDim2.new(1 / count, -GAP * (count - 1) / count, 1, 0)
		buttons[i] = button
	end
	return buttons
end

function Card:Input(options)
	local ui = self.ui
	local place = self:Place(ROW)
	local box = Kit.Ringed("Frame", place, 9, self.panel.frame)
	local text = New("TextBox", {
		Name = "Box", Text = "", PlaceholderText = options.Placeholder, FontFace = Kit.Fonts.Regular, TextSize = 14, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
	}, box.frame)
	local focus
	local function draw()
		local pal = ui.Theme.pal
		box:Draw(pal, Mix(pal.Well, pal.WellHover, focus.v), Mix(pal.Rim, WithAlpha(pal.Text, 0.3), focus.v))
		Kit.Ink(text, pal.Text)
		text.PlaceholderColor3 = pal.Text[1]:Lerp(pal.Popup[1], 1 - pal.Muted[2])
	end
	focus = ui.Motion:Ease(0, draw)
	ui.Theme:Bind(draw)
	text.Focused:Connect(function()
		focus:Set(1)
	end)
	text.FocusLost:Connect(function(isEnter)
		focus:Set(0)
		if isEnter and options.Entered then
			options.Entered(text.Text)
		end
	end)
	if options.Changed then
		text:GetPropertyChangedSignal("Text"):Connect(function()
			options.Changed(text.Text)
		end)
	end
	return text
end

return Card
