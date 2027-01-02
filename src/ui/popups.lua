local Kit = import("ui/kit")
local Theme = import("ui/theme")
local Motion = import("ui/motion")

local New, Mix, WithAlpha = Kit.New, Theme.Mix, Theme.WithAlpha

local EDGE = 10

local Popups = {}
Popups.__index = Popups

function Popups.new(ui)
	local self = setmetatable({ ui = ui }, Popups)
	self.layer = New("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, ui.root)
	local dark = New("Frame", { Name = "Dark", Size = UDim2.fromScale(1, 1), Visible = false, BackgroundColor3 = Color3.new(0, 0, 0) }, self.layer)
	Kit.Corner(dark, 18)
	self.dark = ui.Motion:Ease(0, function()
		dark.BackgroundTransparency = 1 - 0.55 * self.dark.v
		dark.Visible = self.dark.v > 0
	end, 18)
	self.catcher = New("TextButton", { Name = "Catcher", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), Visible = false }, self.layer)
	self.catcher.Activated:Connect(function()
		self:Close()
	end)
	self.hints = New("Frame", { Name = "Hints", Size = UDim2.fromScale(1, 1), ZIndex = 30 }, ui.root)
	return self
end

function Popups.Button(ui, parent, options)
	local button = { enabled = true }
	local surface = Kit.Ringed("TextButton", { Name = options.Text }, 9, parent)
	button.frame = surface.frame
	local content = New("Frame", { Name = "Content", AnchorPoint = Vector2.new(0.5, 0.5) }, surface.frame)
	local icon = Kit.Picture(content, options.Icon, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), Visible = options.Icon ~= nil })
	local label = Kit.Text(content, { Name = "Label", Text = options.Text, TextXAlignment = Enum.TextXAlignment.Center })
	local hover, held, on, flash
	local function draw()
		local pal = ui.Theme.pal
		local dim = 0.45 + 0.55 * on.v
		local tint = options.Kind == "Danger" and pal.Error or pal.Main
		local isOutlined = options.Kind == "Danger" or options.Kind == "Primary"
		local fill = Mix(Mix(pal.Well, pal.WellHover, hover.v), pal.Panel, held.v)
		local rim = Mix(isOutlined and WithAlpha(tint, 0.38) or pal.Rim, WithAlpha(tint, isOutlined and 0.8 or 0.45), hover.v)
		surface:Draw(pal, Mix(fill, WithAlpha(tint, 0.6), 0.45 * flash.v), rim, dim)
		Kit.Ink(label, Mix(pal.Secondary, pal.Text, isOutlined and 0.96 or 0.74 + 0.26 * hover.v), dim)
		Kit.Tint(icon, isOutlined and Mix(tint, pal.Text, hover.v * 0.25) or Mix(pal.Secondary, pal.Text, hover.v), dim)
		content.Position = UDim2.new(0.5, 0, 0.5, math.floor(held.v + 0.5))
	end
	hover = ui.Motion:Ease(0, draw)
	held = ui.Motion:Ease(0, draw, 30)
	on = ui.Motion:Ease(1, draw, 16)
	flash = ui.Motion:Ease(0, draw, 9)
	local function place()
		local gap = options.Icon and 18 or 0
		content.Size = UDim2.new(0, math.ceil(label.TextBounds.X / ui.scale.Scale) + gap + 2, 1, 0)
		label.Position = UDim2.fromOffset(gap, 0)
		label.Size = UDim2.new(1, -gap, 1, 0)
	end
	label.TextTruncate = Enum.TextTruncate.None
	place()
	ui:Watch(label, "TextBounds", place)
	button.Unbind = ui.Theme:Bind(draw)
	Kit.Hover(surface.frame, function(isHovered)
		button.isHovered = isHovered
		hover:Set(isHovered and button.enabled and 1 or 0)
		if not isHovered then
			held:Set(0)
		end
	end)
	surface.frame.InputBegan:Connect(function(input)
		if Kit.IsPress(input) and button.enabled then
			held:Set(1)
		end
	end)
	surface.frame.InputEnded:Connect(function(input)
		if Kit.IsPress(input) then
			held:Set(0)
		end
	end)
	surface.frame.Activated:Connect(function()
		if button.enabled then
			flash:Snap(1)
			flash:Set(0)
			options.Clicked()
		end
	end)
	function button.SetEnabled(isEnabled)
		button.enabled = isEnabled
		on:Set(isEnabled and 1 or 0)
		hover:Set(isEnabled and button.isHovered and 1 or 0)
	end
	function button.SetText(text, picture)
		label.Text = text
		if picture then
			icon.Image = Kit.Asset(picture)
		end
		place()
	end
	return button
end

function Popups:IsOpen()
	return self.current ~= nil
end

function Popups:Bounds(object)
	local scale, origin = self.ui.scale.Scale, self.layer.AbsolutePosition
	local at, size = (object.AbsolutePosition - origin) / scale, object.AbsoluteSize / scale
	return at.X, at.Y, size.X, size.Y
end

function Popups:Size()
	local size = self.layer.AbsoluteSize / self.ui.scale.Scale
	return size.X, size.Y
end

local function discard(popup)
	for _, connection in ipairs(popup.follows) do
		connection:Disconnect()
	end
	for _, object in ipairs(popup.borrowed) do
		if object:IsDescendantOf(popup.holder) then
			object.Parent = nil
		end
	end
	popup.holder:Destroy()
end

function Popups:Open(x, y, width, height, opensUp, closed, dark)
	self:Close(true)
	self:EndHint()
	local ui, pal = self.ui, self.ui.Theme.pal
	local popup = { closed = closed, borrowed = {}, follows = {}, x = x, y = opensUp and y + height or y, top = y, height = height }
	popup.holder = New("Frame", { Name = "Popup", ZIndex = 2, AnchorPoint = Vector2.new(0, opensUp and 1 or 0), Position = UDim2.fromOffset(x, opensUp and y + height or y) }, self.layer)
	local shade = Kit.Shade(popup.holder, 16, 0.5, 12)
	local panel = Kit.Ringed("Frame", { Name = "Panel", Size = UDim2.fromScale(1, 1), Active = true }, 12, popup.holder)
	popup.panel = panel.frame
	local clip = New("Frame", { Name = "Clip", Size = UDim2.fromScale(1, 1), ClipsDescendants = true }, panel.frame)
	popup.content = New("CanvasGroup", { Name = "Content", GroupTransparency = 1, AnchorPoint = Vector2.new(0, opensUp and 1 or 0), Position = UDim2.fromScale(0, opensUp and 1 or 0), Size = UDim2.fromOffset(width, height) }, clip)
	popup.open = ui.Motion:Ease(0, function()
		local t = popup.open.v
		popup.holder.Size = UDim2.fromOffset(width, math.max(24, math.floor(height * (0.55 + 0.45 * t) + 0.5)))
		local alpha = math.clamp(t * 1.6, 0, 1)
		panel:Draw(pal, pal.Popup, nil, alpha)
		shade.ImageTransparency = 1 - 0.5 * alpha
		popup.content.GroupTransparency = 1 - math.clamp((t - 0.25) / 0.75, 0, 1)
		if popup.enter and not popup.isClosing then
			popup.enter(t)
		end
		if popup.isClosing and t < 0.02 then
			discard(popup)
		end
	end, 20)
	popup.open.arrived = function()
		if not popup.isClosing then
			task.delay(0.05, function()
				if popup.content.Parent then
					New("Frame", { Name = "Redraw", Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 0.99 }, popup.content)
				end
			end)
		end
	end
	popup.open.draw()
	popup.open:Set(1)
	self.dark:Set(dark and 1 or 0)
	self.catcher.Visible = true
	self.current, Kit.popup = popup, popup.holder
	return popup
end

function Popups:Close(atOnce)
	local popup = self.current
	if not popup then
		return
	end
	self.current, Kit.popup = nil, nil
	self.catcher.Visible = false
	self.dark:Set(0)
	self:EndHint()
	for _, unbind in ipairs(popup.unbind or {}) do
		unbind()
	end
	if popup.closed then
		popup.closed()
	end
	if atOnce then
		popup.open:Snap(0)
		discard(popup)
	else
		popup.isClosing = true
		popup.open.speed = 34
		popup.open:Set(0)
	end
end

function Popups:Follow(popup, anchor)
	local page = anchor:FindFirstAncestorWhichIsA("ScrollingFrame")
	local startX, startY = self:Bounds(anchor)
	local function move()
		local x, y, _, height = self:Bounds(anchor)
		local offX, offY = x - startX, y - startY
		popup.holder.Position = UDim2.fromOffset(popup.x + offX, popup.y + offY)
		if self.current ~= popup then
			return
		end
		local _, menuHeight = self:Size()
		local isSeen = popup.top + offY >= 0 and popup.top + popup.height + offY <= menuHeight
		if page then
			local _, top, _, high = self:Bounds(page)
			local middle = y + height / 2
			isSeen = isSeen and middle >= top and middle <= top + high
		end
		if not isSeen then
			self:Close()
		end
	end
	table.insert(popup.follows, anchor:GetPropertyChangedSignal("AbsolutePosition"):Connect(move))
end

local ITEM, TALL = 28, 38
local LETTER, WIDEST = 7.6, 230

function Popups:List(options)
	local rowHeight, side = ITEM, 18
	for _, item in ipairs(options.Options) do
		if item.Make then
			rowHeight, side = TALL, 32
		end
	end
	local ui, pal = self.ui, self.ui.Theme.pal
	local x, y, width, height = self:Bounds(options.Anchor)
	local _, menuHeight = self:Size()
	local wide = width
	for _, item in ipairs(options.Options) do
		wide = math.max(wide, math.min(#item.Text * LETTER + 58, WIDEST))
	end
	x = math.max(x + width - wide, EDGE)
	width = wide
	local listHeight = math.min(rowHeight == TALL and 280 or 220, #options.Options * (rowHeight + 2) - 2 + 12)
	local below, above = menuHeight - EDGE - (y + height + 4), y - 4 - EDGE
	local opensUp = below < listHeight and above > below
	listHeight = math.min(listHeight, math.max(below, above))
	local popup = self:Open(x - 2, opensUp and y - 4 - listHeight or y + height + 4, width + 4, listHeight, opensUp, options.Closed)
	self:Follow(popup, options.Anchor)
	local canvas = #options.Options * (rowHeight + 2) - 2
	local scrolls = canvas > listHeight - 12
	local list = New("ScrollingFrame", {
		Name = "Items", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -8, 1, -12), CanvasSize = UDim2.fromOffset(0, canvas),
		ScrollBarThickness = scrolls and 3 or 0, ScrollBarImageColor3 = pal.Text[1], ScrollBarImageTransparency = 0.75,
		ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
	}, popup.content)
	local buttons, rows = {}, math.min(#options.Options, 8)
	popup.enter = function(t)
		for i, button in ipairs(buttons) do
			local rank = math.clamp(opensUp and #buttons + 1 - i or i, 1, rows)
			button.Position = UDim2.fromOffset(0, (i - 1) * (rowHeight + 2) + (opensUp and 12 or -12) * (1 - Motion.Stagger(t, rank, rows)))
		end
	end
	for i, item in ipairs(options.Options) do
		local button = New("TextButton", { Name = item.Key, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, (i - 1) * (rowHeight + 2)), Size = UDim2.new(1, scrolls and -6 or -4, 0, rowHeight) }, list)
		Kit.Corner(button, 7)
		buttons[i] = button
		local lock = options.Lock and options.Lock(item.Key)
		local own = item.Make and item.Make()
		if own then
			own.AnchorPoint, own.Position, own.Size = Vector2.new(0, 0.5), UDim2.new(0, 4, 0.5, 0), UDim2.fromOffset(side, side)
			own.ImageTransparency = lock and 0.6 or 0
			own.Parent = button
			table.insert(popup.borrowed, own)
		elseif item.Icon then
			Kit.Picture(button, item.Icon, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, rowHeight == TALL and 6 or 7, 0.5, 0), Size = UDim2.fromOffset(rowHeight == TALL and 28 or 18, rowHeight == TALL and 28 or 18) }).ImageTransparency = lock and 0.6 or 0
		end
		local left = rowHeight == TALL and (own or item.Icon) and 42 or item.Icon and 32 or 8
		local label = Kit.Text(button, { Text = item.Text, Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -(left + 4), 1, 0) })
		local hover, chosen
		local function draw()
			Kit.Fill(button, Mix(WithAlpha(pal.WellHover, pal.WellHover[2] * hover.v), pal.AccentDim, chosen.v))
			Kit.Ink(label, Mix(Mix(pal.Secondary, pal.Text, hover.v), pal.Accent, chosen.v), lock and 0.45 or 1)
		end
		hover = ui.Motion:Ease(0, draw)
		chosen = ui.Motion:Ease(options.IsChosen(item.Key) and 1 or 0, draw)
		local function setFont()
			label.FontFace = options.IsChosen(item.Key) and Kit.Fonts.SemiBold or Kit.Fonts.Regular
		end
		setFont()
		draw()
		Kit.Hover(button, function(isHovered)
			hover:Set(isHovered and 1 or 0)
			if isHovered and (item.Hint or lock) and self.current == popup then
				self:Hint(button, { Title = item.Text, Text = (lock and "*Not yet\n" .. lock .. (item.Hint and "\n*Info\n" or "") or "") .. (item.Hint or ""), Anchor = popup.holder, Beside = true })
			else
				self:EndHint(button)
			end
		end)
		button.Activated:Connect(function()
			if self.current ~= popup then
				return
			end
			options.Pick(item.Key)
			if options.StaysOpen then
				chosen:Set(options.IsChosen(item.Key) and 1 or 0)
				setFont()
			else
				self:Close()
			end
		end)
		if options.IsChosen(item.Key) and not options.StaysOpen then
			list.CanvasPosition = Vector2.new(0, math.clamp((i - 1) * (rowHeight + 2) - (listHeight - 12 - rowHeight) / 2, 0, math.max(0, canvas - (listHeight - 12))) * ui.scale.Scale)
		end
	end
	return popup
end

function Popups:Hint(owner, hint)
	self:EndHint()
	local ui, pal = self.ui, self.ui.Theme.pal
	local isCompact = hint.IsSmall or not hint.Title and not hint.Beside
	local padX, padY = isCompact and 10 or 12, isCompact and 6 or 12
	local maxWidth = isCompact and 230 or 250
	local holder = New("Frame", { Name = "Hint" }, self.hints)
	local shade = Kit.Shade(holder, 14, 0.45, isCompact and 8 or 12)
	local panel = Kit.Ringed("Frame", { Name = "Panel", Size = UDim2.fromScale(1, 1) }, isCompact and 8 or 12, holder)
	local texts, title = {}, nil
	if hint.Title then
		title = Kit.Ringed("Frame", { Name = "Title", Position = UDim2.fromOffset(padX, padY) }, 11, panel.frame)
		local label = Kit.Text(title.frame, { Text = hint.Title, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None, Size = UDim2.fromScale(1, 1) })
		table.insert(texts, { label = label, paint = pal.Text, isTitle = true })
	end
	for line in hint.Text:gmatch("[^\n]+") do
		local isHeading = line:sub(1, 1) == "*"
		local label = Kit.Text(panel.frame, {
			Text = isHeading and line:sub(2) or line,
			FontFace = isHeading and Kit.Fonts.SemiBold or Kit.Fonts.Regular,
			TextSize = isCompact and 13 or 14,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = UDim2.fromOffset(maxWidth, 1000),
		})
		table.insert(texts, { label = label, paint = isHeading and pal.Text or pal.Secondary, isHeading = isHeading })
	end
	local current = { owner = owner, holder = holder }
	local width, height, x, y, slideX, slideY = 0, 0, 0, 0, 0, 0
	local function layout()
		local scale = ui.scale.Scale
		local at, widest = padY, 0
		for _, text in ipairs(texts) do
			local bounds = text.label.TextBounds / scale
			if text.isTitle then
				title.frame.Size = UDim2.fromOffset(math.ceil(bounds.X) + 28, 22)
				widest = math.max(widest, math.ceil(bounds.X) + 28)
				at += 30
			else
				if text.isHeading and at > padY then
					at += 6
				end
				text.label.Position = UDim2.fromOffset(padX, at)
				widest = math.max(widest, math.ceil(bounds.X))
				at += math.ceil(bounds.Y) + 1
			end
		end
		width = (hint.Beside and not isCompact and maxWidth or math.min(widest, maxWidth)) + 2 * padX
		height = at - 1 + padY
		local ax, ay, aw, ah = self:Bounds(hint.Anchor)
		local menuWidth, menuHeight = self:Size()
		if hint.Beside then
			local isRight = ax + aw + 8 + width <= menuWidth - EDGE
			x, y, slideX = isRight and ax + aw + 8 or ax - 8 - width, isCompact and ay + (ah - height) / 2 or ay, isRight and -8 or 8
		else
			local isBelow = ay + ah + 6 + height <= menuHeight - EDGE
			x, y, slideY = ax + (aw - width) / 2, isBelow and ay + ah + 6 or ay - 6 - height, isBelow and -6 or 6
		end
		x = math.floor(math.clamp(x, 8, math.max(8, menuWidth - 8 - width)) + 0.5)
		y = math.floor(math.clamp(y, 8, math.max(8, menuHeight - 8 - height)) + 0.5)
	end
	current.open = ui.Motion:Ease(0, function()
		local t = current.open.v
		if current.isClosing and t < 0.02 then
			holder:Destroy()
			return
		end
		holder.Size = UDim2.fromOffset(width, height)
		holder.Position = UDim2.fromOffset(x + slideX * (1 - t), y + slideY * (1 - t))
		panel:Draw(pal, pal.Popup, nil, t)
		shade.ImageTransparency = 1 - 0.45 * t
		if title then
			title:Draw(pal, pal.WellHover, nil, t)
		end
		for _, text in ipairs(texts) do
			Kit.Ink(text.label, text.paint, t)
		end
	end, 16)
	local function update()
		if self.hint == current then
			layout()
			current.open.draw()
		end
	end
	for _, text in ipairs(texts) do
		text.label:GetPropertyChangedSignal("TextBounds"):Connect(update)
	end
	self.hint = current
	update()
	current.open:Set(1)
end

function Popups:EndHint(owner)
	local hint = self.hint
	if hint and (owner == nil or hint.owner == owner) then
		self.hint = nil
		hint.isClosing = true
		hint.open.speed = 24
		hint.open:Set(0)
		if hint.open.v == 0 then
			hint.holder:Destroy()
		end
	end
end

function Popups:Ask(question)
	local ui, pal = self.ui, self.ui.Theme.pal
	local more = ((question.Lines or 2) - 2) * 17
	local width, height = 336, 138 + more
	local menuWidth, menuHeight = self:Size()
	local popup = self:Open(math.floor((menuWidth - width) / 2), math.floor((menuHeight - height) / 2), width, height, false, nil, true)
	local title = Kit.Text(popup.content, { Text = question.Title, TextSize = 15, Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 16) })
	local text = Kit.Text(popup.content, { Text = question.Text, FontFace = Kit.Fonts.Regular, TextWrapped = true, Position = UDim2.fromOffset(24, 42), Size = UDim2.new(1, -48, 0, 34 + more) })
	Kit.Ink(title, pal.Text)
	Kit.Ink(text, pal.Secondary)
	local cancel = Popups.Button(ui, popup.content, { Text = "Cancel", Clicked = function()
		self:Close()
	end })
	cancel.frame.Position, cancel.frame.Size = UDim2.new(0, 16, 1, -48), UDim2.new(0.5, -20, 0, 32)
	local confirm = Popups.Button(ui, popup.content, { Text = question.Confirm, Icon = question.Icon, Kind = question.IsDanger and "Danger" or "Primary", Clicked = function()
		self:Close()
		question.Confirmed()
	end })
	confirm.frame.Position, confirm.frame.Size = UDim2.new(0.5, 4, 1, -48), UDim2.new(0.5, -20, 0, 32)
	popup.unbind = { cancel.Unbind, confirm.Unbind }
end

function Popups:Prompt(question)
	local ui, pal = self.ui, self.ui.Theme.pal
	local width, height = 336, 138
	local menuWidth, menuHeight = self:Size()
	local popup = self:Open(math.floor((menuWidth - width) / 2), math.floor((menuHeight - height) / 2), width, height, false, nil, true)
	local title = Kit.Text(popup.content, { Text = question.Title, TextSize = 15, Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 16) })
	Kit.Ink(title, pal.Text)
	local field = Kit.Ringed("Frame", { Name = "Field", Position = UDim2.fromOffset(16, 43), Size = UDim2.new(1, -32, 0, 32) }, 9, popup.content)
	field:Draw(pal, pal.Well, pal.Rim)
	local text = New("TextBox", {
		Name = "Box", Text = question.Value or "", PlaceholderText = question.Placeholder or "", FontFace = Kit.Fonts.Regular, TextSize = 14, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
	}, field.frame)
	Kit.Ink(text, pal.Text)
	text.PlaceholderColor3 = pal.Text[1]:Lerp(pal.Popup[1], 1 - pal.Muted[2])
	local function confirm()
		if self.current ~= popup then
			return
		end
		local problem = question.Confirmed(text.Text)
		if problem then
			self:Hint(text, { Text = problem, Anchor = field.frame })
		else
			self:Close()
		end
	end
	text:GetPropertyChangedSignal("Text"):Connect(function()
		self:EndHint(text)
	end)
	text.FocusLost:Connect(function(isEnter)
		if isEnter then
			confirm()
		end
	end)
	local cancel = Popups.Button(ui, popup.content, { Text = "Cancel", Clicked = function()
		self:Close()
	end })
	cancel.frame.Position, cancel.frame.Size = UDim2.new(0, 16, 1, -48), UDim2.new(0.5, -20, 0, 32)
	local done = Popups.Button(ui, popup.content, { Text = question.Confirm, Icon = question.Icon, Kind = "Primary", Clicked = confirm })
	done.frame.Position, done.frame.Size = UDim2.new(0.5, 4, 1, -48), UDim2.new(0.5, -20, 0, 32)
	popup.unbind = { cancel.Unbind, done.Unbind }
	task.defer(function()
		if self.current == popup then
			text:CaptureFocus()
			text.SelectionStart, text.CursorPosition = 1, #text.Text + 1
		end
	end)
end

local HUES = {}
for i = 0, 6 do
	HUES[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i == 6 and 0 or i / 6, 1, 1))
end

function Popups:Color(options)
	local ui, pal = self.ui, self.ui.Theme.pal
	local width, height = 198, options.HasAlpha and 268 or 246
	local ax, ay, aw = self:Bounds(options.Anchor)
	local menuWidth, menuHeight = self:Size()
	local x = ax + aw + 12
	if x + width > menuWidth - 14 then
		x = ax - 12 - width
	end
	local y = math.clamp(ay - 40, 14, math.max(14, menuHeight - height - 14))
	local paint = options.Get()
	local hue, saturation, value = paint[1]:ToHSV()
	local alpha = paint[2]
	local popup = self:Open(x, y, width, height, false)
	self:Follow(popup, options.Anchor)
	local content = popup.content
	Kit.Ink(Kit.Text(content, { Text = options.Title, Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 14) }), pal.Text)

	local field = New("Frame", { Name = "Field", Position = UDim2.fromOffset(12, 36), Size = UDim2.fromOffset(148, 148), Active = true, BackgroundTransparency = 0 }, content)
	Kit.Corner(field, 4)
	local function sheet(color, rotation)
		local frame = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = color }, field)
		Kit.Corner(frame, 4)
		New("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(0, 1) }, frame)
	end
	sheet(Color3.new(1, 1, 1), 0)
	sheet(Color3.new(0, 0, 0), -90)
	local dot = New("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 0 }, field)
	Kit.Corner(dot, 6)
	New("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }, dot)

	local hues = New("Frame", { Name = "Hues", Position = UDim2.fromOffset(168, 36), Size = UDim2.fromOffset(18, 148), Active = true, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, content)
	Kit.Corner(hues, 4)
	New("UIGradient", { Rotation = 90, Color = ColorSequence.new(HUES) }, hues)
	local hueMark = New("Frame", { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 4, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, hues)
	Kit.Corner(hueMark, 2)
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4 }, hueMark)

	local function box(position, size)
		local surface = Kit.Ringed("Frame", { Position = position, Size = size }, 6, content)
		surface:Draw(pal, pal.WellHover)
		local text = New("TextBox", { FontFace = Kit.Fonts.SemiBold, TextSize = 12, ClearTextOnFocus = false, Text = "", Size = UDim2.fromScale(1, 1) }, surface.frame)
		Kit.Ink(text, pal.Text)
		return text
	end
	local boxes = {}
	local count = options.HasAlpha and 4 or 3
	local step = (174 + 4) / count
	for i = 1, count do
		boxes[i] = box(UDim2.fromOffset(12 + (i - 1) * step, 192), UDim2.fromOffset(step - 4, 18))
	end
	local hex = box(UDim2.fromOffset(12, 217), UDim2.fromOffset(174, 18))
	local alphaBar, alphaFill
	if options.HasAlpha then
		alphaBar = New("Frame", { Name = "Alpha", Position = UDim2.fromOffset(12, 243), Size = UDim2.fromOffset(174, 12), Active = true }, content)
		Kit.Corner(alphaBar, 6)
		Kit.Fill(alphaBar, pal.WellHover)
		alphaFill = New("Frame", { Name = "Fill", BackgroundTransparency = 0 }, alphaBar)
		Kit.Corner(alphaFill, 6)
	end

	local function show()
		local color = Color3.fromHSV(hue, saturation, value)
		field.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		dot.Position = UDim2.fromScale(saturation, 1 - value)
		dot.BackgroundColor3 = color
		hueMark.Position = UDim2.fromScale(0.5, hue)
		for i, part in ipairs({ color.R, color.G, color.B, alpha }) do
			if boxes[i] and not boxes[i]:IsFocused() then
				boxes[i].Text = ("RGBA"):sub(i, i) .. ":" .. math.floor(part * 255 + 0.5)
			end
		end
		if not hex:IsFocused() then
			hex.Text = "#" .. color:ToHex():upper()
		end
		if alphaFill then
			alphaFill.Size = UDim2.new(alpha, 12 * (1 - alpha), 1, 0)
			alphaFill.BackgroundColor3 = pal.Accent[1]
		end
	end
	local function change()
		show()
		options.Set(Color3.fromHSV(hue, saturation, value), alpha)
	end
	local function setColor(color)
		local h, s, v = color:ToHSV()
		hue, saturation, value = s > 0 and h or hue, s, v
		change()
	end
	show()
	popup.unbind = {
		ui:Drag(field, function(position)
			local at = (Vector2.new(position.X, position.Y) - field.AbsolutePosition) / field.AbsoluteSize
			saturation, value = math.clamp(at.X, 0, 1), 1 - math.clamp(at.Y, 0, 1)
			change()
		end),
		ui:Drag(hues, function(position)
			hue = math.clamp((position.Y - hues.AbsolutePosition.Y) / hues.AbsoluteSize.Y, 0, 0.999)
			change()
		end),
		alphaBar and ui:Drag(alphaBar, function(position)
			alpha = math.floor(math.clamp((position.X - alphaBar.AbsolutePosition.X) / alphaBar.AbsoluteSize.X, 0, 1) * 100 + 0.5) / 100
			change()
		end) or nil,
	}
	for i, text in ipairs(boxes) do
		text.FocusLost:Connect(function()
			local number = tonumber(text.Text:match("%d+"))
			if number and i == 4 then
				alpha = math.clamp(number, 0, 255) / 255
				change()
			elseif number then
				local color = Color3.fromHSV(hue, saturation, value)
				local parts = { color.R, color.G, color.B }
				parts[i] = math.clamp(number, 0, 255) / 255
				setColor(Color3.new(parts[1], parts[2], parts[3]))
			end
			show()
		end)
	end
	hex.FocusLost:Connect(function()
		local code = hex.Text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
		if code then
			setColor(Color3.fromHex(code))
		end
		show()
	end)
end

return Popups
