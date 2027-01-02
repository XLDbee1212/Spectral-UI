local Assets = import("ui/assets")
local Kit = import("ui/kit")
local Theme = import("ui/theme")
local Motion = import("ui/motion")
local Store = import("ui/store")
local Popups = import("ui/popups")
local Card = import("ui/controls")
local Blur = import("ui/blur")
local Settings = import("ui/settings")
local Holiday = import("ui/holiday")
local Notices = import("ui/notices")
local Configs = import("ui/configs")
local Intro = import("ui/intro")

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local New, Mix, WithAlpha = Kit.New, Theme.Mix, Theme.WithAlpha

local SIDEBAR = 184
local SLIM = 56
local VERSION_ROOM = 30
local SPILL = 40
local MARGIN = 24
local WIDEST_PAGE = 1040
local MIN_WIDTH, MIN_HEIGHT = 820, 480
local BODY_TOP = 64

local Window = {}
Window.__index = Window

local Column = {}
Column.__index = Column

function Column:Card(title)
	local card = Card.new(self, title)
	table.insert(self.cards, card)
	self:Layout()
	return card
end

function Column:Layout()
	local y = 0
	for i, card in ipairs(self.cards) do
		local share = card.share or 1
		if i > 1 then
			y += math.floor(16 * share + 0.5)
		end
		card.y = y
		card.holder.Position = UDim2.fromOffset(0, y)
		local height = math.floor(card.height * share + 0.5)
		card.holder.Size = UDim2.new(1, 0, 0, height)
		y += height
	end
	if self.height ~= y then
		self.height = y
		self.page:Layout()
	end
end

local Page = {}
Page.__index = Page

local function newColumn(page)
	return setmetatable({ ui = page.ui, page = page, cards = {}, height = 0, frame = New("Frame", { Name = "Column" }, page.content) }, Column)
end

function Page:Full()
	local column = newColumn(self)
	table.insert(self.sections, { column })
	return column
end

function Page:Columns()
	local left, right = newColumn(self), newColumn(self)
	table.insert(self.sections, { left, right })
	return left, right
end

function Page:Layout()
	local size = self.ui.bodySize
	if self.ui.page ~= self or not size then
		return
	end
	local width = size.X
	local margin = math.max(MARGIN, math.floor((width - WIDEST_PAGE) / 2))
	local room = width - 2 * margin
	local isStacked = room < 480
	local y = 0
	local function put(column, x, columnWidth)
		column.frame.Position = UDim2.fromOffset(x, y)
		column.frame.Size = UDim2.fromOffset(columnWidth, column.height)
	end
	for _, section in ipairs(self.sections) do
		local left, right = section[1], section[2]
		if y > 0 then
			y += 16
		end
		if not right or isStacked then
			put(left, 0, room)
			y += left.height
			if right and right.height > 0 then
				y += 16
				put(right, 0, room)
				y += right.height
			end
		else
			local half = math.floor((room - 16) / 2)
			put(left, 0, half)
			put(right, room - half, half)
			y += math.max(left.height, right.height)
		end
	end
	self.content.Position = UDim2.fromOffset(margin, 8)
	self.content.Size = UDim2.fromOffset(room, y)
	self.scroll.CanvasSize = UDim2.fromOffset(0, y + 16)
	self:Fade()
end

function Page:Fade()
	if self.ui.shown ~= self or self.ui.isRevealing then
		return
	end
	local height = self.ui.bodySize.Y
	local at = self.scroll.CanvasPosition.Y / self.ui.scale.Scale
	local rest = self.scroll.CanvasSize.Y.Offset - height - at
	local top, bottom = math.clamp((at - 4) / 18, 0, 1), math.clamp((rest - 4) / 18, 0, 1)
	local share = math.clamp(20 / math.max(height, 60), 0.01, 0.3)
	if top ~= self.fadedTop or bottom ~= self.fadedBottom or share ~= self.fadedShare then
		self.fadedTop, self.fadedBottom, self.fadedShare = top, bottom, share
		self.ui.bodyFade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, top),
			NumberSequenceKeypoint.new(share, 0),
			NumberSequenceKeypoint.new(1 - share, 0),
			NumberSequenceKeypoint.new(1, bottom),
		})
	end
end

function Page:Enter(t, style, from)
	self.scroll.Position = style == "Slide" and UDim2.fromOffset(from.X * (1 - Motion.EaseOut(t)), from.Y * (1 - Motion.EaseOut(t))) or UDim2.new()
	if style ~= "Cascade" then
		return
	end
	local before, last = 0, 0
	for _, section in ipairs(self.sections) do
		last += math.max(#section[1].cards, section[2] and #section[2].cards + 0.5 or 0)
	end
	last = math.clamp(last, 1, 5)
	for _, section in ipairs(self.sections) do
		local rows = 0
		for side, column in ipairs(section) do
			for i, card in ipairs(column.cards) do
				local gone = 1 - Motion.Stagger(t, math.min(before + i + (side - 1) * 0.5, last), last)
				card.holder.Position = UDim2.fromOffset(from.X * gone, card.y + from.Y * gone)
			end
			rows = math.max(rows, #column.cards)
		end
		before += rows
	end
end

local SOFT_EDGE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
})

function Window.new(options)
	options = table.clone(options or {})
	options.Name = options.Name or "Spectral"
	options.Folder = options.Folder or options.Name
	options.Title = options.Title or options.Name
	options.Subtitle = options.Subtitle or ""
	Assets.SetFolder(options.Folder)
	local self = setmetatable({ connections = {}, tabs = {}, headings = {}, dependents = {}, unloads = {}, drags = {}, late = {}, options = options, isOpen = false, opening = "Zoom", turning = "Menu", filled = 1 }, Window)
	function self.OnUnload(callback)
		table.insert(self.unloads, callback)
	end
	self.Motion, self.Store = Motion.new(), Store.new(options.Folder)
	self.Theme = Theme.new(self.Motion)
	if options.Preset then
		self.Theme:SetPreset(options.Preset)
		self.Theme:Finish()
	end
	self:SetMotion(options.Motion or {})
	self.gui = New("ScreenGui", { Name = options.Name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, options.Parent or (gethui and gethui()) or Players.LocalPlayer:WaitForChild("PlayerGui"))
	self:SetFont(options.Font or "Inter")
	self:SetRoundness(options.Roundness or 1)
	self.stage = New("CanvasGroup", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false }, self.gui)
	self.edge = New("UIGradient", { Name = "Edge", Rotation = 90, Enabled = false, Transparency = SOFT_EDGE }, self.stage)
	self.userScale = 1
	self.size = Vector2.new(options.Width or 980, options.Height or 610)
	self.offset = Vector2.zero
	self.root = New("Frame", { Name = "Menu", AnchorPoint = Vector2.new(0.5, 0.5), Active = true }, self.gui)
	self.scale = New("UIScale", {}, self.root)
	Kit.Corner(self.root, 18)
	local shade = Kit.Shade(self.root, 28, 0.55, 18)
	local edge = New("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, self.root)
	self.Theme:Bind(function()
		local pal = self.Theme.pal
		Kit.Fill(self.root, pal.Backdrop)
		edge.Color, edge.Transparency = pal.Edge[1], 1 - pal.Edge[2]
		shade.ImageTransparency = 1 - 0.55 * self.Theme.opacity
	end)
	self.grow = self.Motion:Ease(0, function()
		self:Place()
	end, 18)
	self.appear = self.Motion:Spring(0, function()
		self:Place()
	end, 17, 1)
	self.appear.arrived = function()
		if self.isUnloaded then
			self:Destroy()
		else
			self:Land()
		end
	end
	self.slim = self.Motion:Ease(options.IsSlim and 1 or 0, function()
		self:PlaceSidebar()
	end, 16)
	self:MakeSidebar()
	self:MakeContent()
	self.Popups = Popups.new(self)
	self.Blur = Blur.new(self)
	self:MakeGrip()
	self:MakeOpenButton()
	self.Holiday = Holiday.new(self)
	self.Store:Watch(function()
		for _, dependent in ipairs(self.dependents) do
			dependent()
		end
	end)
	self:Track(self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Place()
	end))
	self:PlaceSidebar()
	self:Place()
	return self
end

function Window:Track(connection)
	table.insert(self.connections, connection)
	return connection
end

function Window:Watch(object, property, callback)
	object:GetPropertyChangedSignal(property):Connect(function()
		if self.isScaling then
			self.late[callback] = true
		else
			callback()
		end
	end)
end

function Window:EndScaling()
	self.isScaling = false
	for callback in pairs(self.late) do
		self.late[callback] = nil
		callback()
	end
end

function Window:Depend(when, setEnabled)
	local function get(flag)
		return self.Store:Get(flag)
	end
	local function update()
		setEnabled(when(get) and true or false)
	end
	table.insert(self.dependents, update)
	update()
end

function Window:Drag(object, move, held, isAllowed)
	local active, moved, ended
	local function stop()
		if active then
			active = nil
			moved:Disconnect()
			ended:Disconnect()
			self.drags[stop] = nil
			if held then
				held(false)
			end
		end
	end
	object.InputBegan:Connect(function(input)
		if not Kit.IsPress(input) or active or self.isUnloaded or (isAllowed and not isAllowed()) then
			return
		end
		active = input
		self.drags[stop] = true
		moved = UserInputService.InputChanged:Connect(function(change)
			if active and Kit.IsMove(change) and (active.UserInputType ~= Enum.UserInputType.Touch or change == active) then
				move(change.Position)
			end
		end)
		ended = UserInputService.InputEnded:Connect(function(change)
			if active and (change == active or (Kit.IsPress(change) and change.UserInputType == active.UserInputType)) then
				stop()
			end
		end)
		if held then
			held(true)
		end
		move(input.Position)
	end)
	return stop
end

function Window:ScreenSize()
	return self.gui.AbsoluteSize
end

function Window:Place()
	local screen = self:ScreenSize()
	if screen.X < 1 then
		return
	end
	local fit = math.min(1, (screen.X - 16) / MIN_WIDTH, (screen.Y - 16) / MIN_HEIGHT)
	local scale = math.max(0.3, self.userScale * fit)
	local room = (screen - Vector2.new(16, 16)) / scale
	local size = Vector2.new(math.clamp(self.size.X, math.min(MIN_WIDTH, room.X), room.X), math.clamp(self.size.Y, math.min(MIN_HEIGHT, room.Y), room.Y))
	local free = (screen - size * scale) / 2
	self.offset = Vector2.new(math.clamp(self.offset.X, -free.X, free.X), math.clamp(self.offset.Y, -free.Y, free.Y))
	local full = self.grow.v
	size = size:Lerp(room, full)
	local offset = self.offset:Lerp(Vector2.zero, full)
	local width, height = math.floor(size.X), math.floor(size.Y)
	self.root.Size = UDim2.fromOffset(width, height)
	self.root.Visible = self.isOpen or self.isLifted
	if self.isLifted then
		local style = self.isArriving and "Fade" or self.opening == "Zoom" and (not self.wasOpen or self.isUnloaded) and "Pop" or self.opening
		local toButton = Vector2.new(0, 34 - screen.Y / 2) - offset
		local grown, x, y, alpha, revealed = Motion.Pose(style, self.isLaidOut and self.appear.v or 0, toButton)
		self.scale.Scale = self.isLaidOut and scale * grown or scale
		self.root.Position = UDim2.fromScale(0.5, 0.5)
		self.stage.Size = UDim2.fromOffset(math.ceil(width * scale) + 2 * SPILL, math.ceil(height * scale) + 2 * SPILL)
		self.stage.Position = UDim2.new(0.5, math.floor(offset.X + x), 0.5, math.floor(offset.Y + y))
		self.stage.GroupTransparency = self.isLaidOut and 1 - alpha or 1
		self.edge.Enabled = style == "Reveal"
		self.edge.Offset = Vector2.new(0, 1.2 * revealed - 0.6)
	else
		self.scale.Scale = scale
		self.root.Position = UDim2.new(0.5, math.floor(offset.X), 0.5, math.floor(offset.Y))
	end
	self.width, self.height = width, height
	if self.version then
		self.version.Visible = self:GetFoot() >= VERSION_ROOM
	end
	self:FitPage()
end

function Window:GetFoot()
	return self.height - 16 - self.sidebarY
end

function Window:FitPage()
	local size = Vector2.new(self.width - self.sidebarWidth - 27, self.height - BODY_TOP - 32)
	if size ~= self.bodySize then
		self.bodySize = size
		if self.page then
			self.page:Layout()
		end
	end
end

function Window:SetScale(scale)
	self.userScale = scale
	if self.isLaidOut and not self.isLifted then
		self.isScaling = true
		self.scaleId = (self.scaleId or 0) + 1
		local id = self.scaleId
		task.delay(0.1, function()
			if id == self.scaleId and not self.isLifted then
				self:EndScaling()
			end
		end)
	end
	self:Place()
end

function Window:Roots()
	local roots = { self.gui, self.Notices and self.Notices.gui }
	for _, tab in ipairs(self.tabs) do
		for _, page in ipairs(tab.pages) do
			if not page.scroll.Parent then
				table.insert(roots, page.scroll)
			end
		end
	end
	return roots
end

function Window:SetFont(key)
	Kit.SetFont(self:Roots(), key)
end

function Window:SetRoundness(roundness)
	Kit.SetRoundness(self:Roots(), roundness)
end

function Window:SetSlim(isSlim)
	self.slim:Set(isSlim and 1 or 0)
end

function Window:SetMotion(change)
	local function known(list, key)
		for _, entry in ipairs(list) do
			if entry.Key == key then
				return key
			end
		end
		error("no animation called " .. tostring(key))
	end
	if change.Opening then
		self.opening = known(Motion.Openings, change.Opening)
	end
	if change.Turning then
		self.turning = known(Motion.Turns, change.Turning)
	end
	if change.Speed then
		self.Motion.speed = math.clamp(change.Speed, 0.1, 5)
	end
	if change.Bounce then
		self.Motion.bounce = math.clamp(change.Bounce, 0, 5)
	end
	if change.IsOff ~= nil then
		self.Motion.isOff = change.IsOff
	end
end

function Window:MoveWith(object)
	local start, from
	self:Drag(object, function(position)
		local at = Vector2.new(position.X, position.Y)
		if not start then
			start, from = at, self.offset
		elseif self.grow.target == 0 then
			self.offset = from + at - start
			self:Place()
		end
	end, function(isHeld)
		if isHeld then
			start = nil
		end
	end)
end

function Window:MakeSidebar()
	local island = Kit.Ringed("Frame", { Name = "Sidebar", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(0, SIDEBAR, 1, -16), Active = true }, 13, self.root)
	self.sidebar = island.frame
	local logo = Kit.Picture(island.frame, self.options.Logo, { Name = "Logo", Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(28, 28) })
	self.logo = logo
	local left = self.options.Logo and 48 or 16
	local title = Kit.Text(island.frame, { Text = self.options.Title, Position = UDim2.fromOffset(left, 14), Size = UDim2.fromOffset(SIDEBAR - left - 10, 15) })
	local subtitle = Kit.Text(island.frame, { Text = self.options.Subtitle, TextSize = 12, Position = UDim2.fromOffset(left, 30), Size = UDim2.fromOffset(SIDEBAR - left - 10, 12) })
	self.pill = Kit.Ringed("Frame", { Name = "Pill", Size = UDim2.new(1, -16, 0, 32), Visible = false }, 9, island.frame)
	self.drawTitle = function()
		local pal, dim = self.Theme.pal, self:LabelDim()
		Kit.Ink(title, pal.Main, dim)
		Kit.Ink(subtitle, pal.Secondary, dim)
		logo.Position = UDim2.fromOffset(12 + 2 * self.slim.v, 14)
	end
	self.drawLogo = function()
		Kit.Tint(logo, self.Theme.pal.Logo, self.intro and not self.intro.isLanded and 0 or 1)
	end
	self.Theme:Bind(function()
		local pal = self.Theme.pal
		island:Draw(pal, pal.Island)
		self.drawLogo()
		self.pill:Draw(pal, pal.Well, nil, self.filled)
		self.drawTitle()
	end)
	self.pillAt = self.Motion:Spring(0, function()
		local stretch = math.min(6, math.abs(self.pillAt.velocity) * 0.004)
		self.pill.frame.Position = UDim2.fromOffset(8, self.pillAt.v - stretch / 2)
		self.pill.frame.Size = UDim2.new(1, -16, 0, 32 + stretch)
	end, 18, 0.85)
	local grab = New("Frame", { Name = "Grab", Size = UDim2.new(1, 0, 0, 56), Active = true }, island.frame)
	self:MoveWith(grab)
	if self.options.Version then
		self.version = Kit.Tag(self.Theme, island.frame, self.options.Version, { Name = "Version", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, SLIM / 2, 1, -10), Size = UDim2.fromOffset(42, 20) })
	end
	self.sidebarY = 56
	self.entry = self.Motion:Clock(1, function()
		for i, tab in ipairs(self.tabs) do
			tab.button.Position = UDim2.fromOffset(8 - 18 * (1 - Motion.Stagger(self.entry.v, i, #self.tabs)), tab.y)
		end
		if self.isFilling then
			self.isFilling = self.entry.v < 1
			self:FillSidebar(Motion.EaseOut(self.entry.v))
		end
	end, 0.45)
end

function Window:LabelDim()
	return math.clamp(1 - 2 * self.slim.v, 0, 1) * self.filled
end

function Window:FillSidebar(filled)
	self.filled = filled
	self.pill:Draw(self.Theme.pal, self.Theme.pal.Well, nil, filled)
	self.drawTitle()
	for _, draw in ipairs(self.headings) do
		draw()
	end
	for _, tab in ipairs(self.tabs) do
		tab.draw()
	end
end

function Window:PlaceSidebar()
	local width = math.floor(SIDEBAR + (SLIM - SIDEBAR) * self.slim.v + 0.5)
	self.sidebarWidth = width
	self.sidebar.Size = UDim2.new(0, width, 1, -16)
	self.island.Position = UDim2.fromOffset(16 + width, 8)
	self.island.Size = UDim2.new(1, -(24 + width), 1, -16)
	self.drawTitle()
	for _, draw in ipairs(self.headings) do
		draw()
	end
	for _, tab in ipairs(self.tabs) do
		tab.draw()
	end
	if self.width then
		self:FitPage()
	end
end

function Window:Section(name)
	if #self.tabs > 0 then
		self.sidebarY += 8
	end
	local frame = New("Frame", { Name = name, Position = UDim2.fromOffset(8, self.sidebarY), Size = UDim2.new(1, -16, 0, 20) }, self.sidebar)
	local label = Kit.Text(frame, { Text = name, TextSize = 12, TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, SIDEBAR - 32, 1, 0) })
	local line = New("Frame", { Name = "Line" }, frame)
	local width = 0
	local function draw()
		Kit.Ink(label, self.Theme.pal.Muted, self:LabelDim())
		Kit.Fill(line, self.Theme.pal.Edge)
		local left = 8 + math.floor((width + 8) * (1 - self.slim.v) + 0.5)
		line.Position = UDim2.new(0, left, 0.5, 0)
		line.Size = UDim2.new(1, -left - 8, 0, 1)
	end
	local function measure()
		width = math.ceil(label.TextBounds.X / self.scale.Scale)
		draw()
	end
	measure()
	self:Watch(label, "TextBounds", measure)
	self.Theme:Bind(draw)
	table.insert(self.headings, draw)
	self.sidebarY += 24
end

local Tab = {}
Tab.__index = Tab

function Tab:Page(name)
	return self.pages[name or 1]
end

function Window:Tab(options)
	local tab = setmetatable({ name = options.Name, icon = options.Icon, pages = {}, y = self.sidebarY, subtab = 1 }, Tab)
	table.insert(self.tabs, tab)
	self.sidebarY += 36
	local button = New("TextButton", { Name = options.Name, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(8, tab.y), Size = UDim2.new(1, -16, 0, 32) }, self.sidebar)
	Kit.Corner(button, 8)
	local icon = Kit.Picture(button, options.Icon, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 20, 0.5, 0) })
	local label = Kit.Text(button, { Text = options.Name, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(0, SIDEBAR - 78, 1, 0) })
	local dot = New("Frame", { Name = "Running", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6) }, button)
	Kit.Corner(dot, 3)
	local hover
	local function draw()
		local pal, lit = self.Theme.pal, tab.lit.v
		local strength = math.max(lit, hover.v * 0.6)
		Kit.Fill(button, pal.RowHover, hover.v * (1 - lit))
		local side = 22 + 2.2 * strength
		icon.Size = UDim2.fromOffset(side, side)
		Kit.Tint(icon, pal.TabIcon, (0.62 + 0.38 * strength) * self.filled)
		Kit.Ink(label, Mix(pal.Secondary, pal.Text, strength), self:LabelDim())
		Kit.Fill(dot, pal.Accent, tab.running.v * self.filled)
		dot.Position = UDim2.new(1, -14 + 7 * self.slim.v, 0.5 - 0.27 * self.slim.v, 0)
	end
	tab.button, tab.draw = button, draw
	tab.lit = self.Motion:Ease(0, draw)
	tab.running = self.Motion:Ease(0, draw, 14)
	hover = self.Motion:Ease(0, draw)
	tab.setFont = function(isOpen)
		label.FontFace = isOpen and Kit.Fonts.SemiBold or Kit.Fonts.Medium
	end
	tab.setFont(false)
	self.Theme:Bind(draw)
	Kit.Hover(button, function(isHovered)
		hover:Set(isHovered and 1 or 0)
		if isHovered and self.slim.target == 1 then
			self.Popups:Hint(tab, { Text = options.Name, Anchor = button, Beside = true, IsSmall = true })
		else
			self.Popups:EndHint(tab)
		end
	end)
	button.Activated:Connect(function()
		self:Open(tab)
	end)
	for i, name in ipairs(options.Pages or { false }) do
		local page = setmetatable({ ui = self, sections = {}, name = name }, Page)
		page.scroll = New("ScrollingFrame", {
			Name = options.Name .. (name and " " .. name or ""), Size = UDim2.new(1, -3, 1, 0),
			CanvasSize = UDim2.new(), ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
		})
		page.content = New("Frame", { Name = "Content" }, page.scroll)
		page.scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			page:Fade()
			self.Popups:EndHint()
		end)
		self.Theme:Bind(function()
			page.scroll.ScrollBarImageColor3 = self.Theme.pal.Text[1]
			page.scroll.ScrollBarImageTransparency = 0.8
		end)
		tab.pages[i] = page
		if name then
			tab.pages[name] = page
		end
	end
	if options.Pages then
		tab.segments = self:MakeSegments(tab, options.Pages)
	end
	return tab
end

function Window:MakeSegments(tab, names)
	local bar = Kit.Ringed("Frame", { Name = "Pages", AnchorPoint = Vector2.new(1, 0), Visible = false }, 15, self.island)
	local pill = Kit.Ringed("Frame", { Name = "Pill" }, 12, bar.frame)
	local segments = { frame = bar.frame, width = 0 }
	local buttons, left, width = {}, nil, nil
	segments.buttons = buttons
	local function drawPill()
		pill.frame.Position = UDim2.fromOffset(left.v, 3)
		pill.frame.Size = UDim2.fromOffset(width.v, 24)
	end
	left = self.Motion:Spring(3, drawPill, 18, 0.85)
	width = self.Motion:Spring(60, drawPill, 18, 0.95)
	for i, name in ipairs(names) do
		local button = New("TextButton", { Name = name, Text = "", AutoButtonColor = false }, bar.frame)
		local label = Kit.Text(button, { Text = name, TextSize = 12, TextTruncate = Enum.TextTruncate.None, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
		local entry = { button = button, label = label }
		local lit
		local function draw()
			Kit.Ink(label, Mix(self.Theme.pal.Muted, self.Theme.pal.Text, lit.v))
		end
		lit = self.Motion:Ease(0, draw)
		entry.update = function()
			lit:Set((tab.subtab == i or entry.isHovered) and 1 or 0)
		end
		self.Theme:Bind(draw)
		Kit.Hover(button, function(isHovered)
			entry.isHovered = isHovered
			entry.update()
		end)
		button.Activated:Connect(function()
			self:Open(tab, i)
		end)
		buttons[i] = entry
	end
	function segments.Layout(atOnce)
		local x = 3
		for i, entry in ipairs(buttons) do
			local w = math.ceil(entry.label.TextBounds.X / self.scale.Scale) + 24
			entry.button.Position, entry.button.Size = UDim2.fromOffset(x, 3), UDim2.fromOffset(w, 24)
			if tab.subtab == i then
				if atOnce then
					left:Snap(x)
					width:Snap(w)
					drawPill()
				else
					left:Set(x)
					width:Set(w)
				end
			end
			entry.update()
			x += w
		end
		segments.width = x + 3
		bar.frame.Size = UDim2.fromOffset(segments.width, 30)
		self:LayoutHeader()
	end
	for _, entry in ipairs(buttons) do
		self:Watch(entry.label, "TextBounds", function()
			segments.Layout(true)
		end)
	end
	self.Theme:Bind(function()
		bar:Draw(self.Theme.pal, self.Theme.pal.Panel)
		pill:Draw(self.Theme.pal, self.Theme.pal.WellHover)
	end)
	segments.Layout(true)
	return segments
end

function Window:MakeContent()
	local island = Kit.Ringed("Frame", { Name = "Content", Position = UDim2.fromOffset(16 + SIDEBAR, 8), Size = UDim2.new(1, -(24 + SIDEBAR), 1, -16), Active = true }, 13, self.root)
	self.island = island.frame
	local grab = New("Frame", { Name = "Grab", Size = UDim2.new(1, 0, 0, 56), Active = true }, island.frame)
	self:MoveWith(grab)
	self.header = { icon = Kit.Picture(island.frame, nil, { Name = "Icon", Position = UDim2.fromOffset(MARGIN, 19), Size = UDim2.fromOffset(26, 26) }), title = Kit.Text(island.frame, { Name = "Title", TextSize = 18, Position = UDim2.fromOffset(MARGIN + 32, 16), Size = UDim2.fromOffset(200, 31) }) }
	self.body = New("CanvasGroup", { Name = "Body", Position = UDim2.fromOffset(0, BODY_TOP), Size = UDim2.new(1, 0, 1, -BODY_TOP - 16) }, island.frame)
	self.bodyFade = New("UIGradient", { Rotation = 90 }, self.body)
	self.turn = self.Motion:Clock(1, function()
		local t = self.turn.v
		self.body.GroupTransparency = 1 - Motion.EaseOut(t / 0.6)
		if self.shown then
			self.shown:Enter(t, self.turnStyle, self.turnFrom)
		end
	end, 0.38)
	self.bodyScale = New("UIScale", {}, self.body)
	self.pose = 1
	self.leave = self.Motion:Clock(1, function()
		if self.phase == "out" then
			self:PosePage(self.leftAt * (1 - self.leave.v ^ 1.4), self.leaveTo)
		end
	end, 0.12)
	self.leave.arrived = function()
		if self.phase == "out" then
			self.Popups:Close(true)
			self:PutPage()
			self:Come(0)
		end
	end
	self.come = self.Motion:Spring(1, function()
		if self.phase == "in" then
			self:PosePage(self.come.v, self.comeFrom)
			if math.abs(1 - self.come.v) < 0.004 and math.abs(self.come.velocity) < 0.15 then
				self:RestPage()
			end
		end
	end, 20, 1)
	self.come.arrived = function()
		if self.phase == "in" then
			self:RestPage()
		end
	end

	local x = -16
	local function control(name, picture, isClose, clicked)
		x -= 28
		local button = New("TextButton", { Name = name, Text = "", AutoButtonColor = false, Position = UDim2.new(1, x, 0, 18), Size = UDim2.fromOffset(28, 28) }, island.frame)
		x -= 2
		local circle = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26) }, button)
		Kit.Corner(circle, 13)
		local icon = Kit.Picture(button, picture, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14) })
		local hover
		local function draw()
			local pal = self.Theme.pal
			Kit.Fill(circle, isClose and WithAlpha(pal.Error, 0.2) or pal.RowHover, hover.v)
			Kit.Tint(icon, Mix(pal.Muted, isClose and pal.Error or pal.Text, hover.v))
		end
		hover = self.Motion:Ease(0, draw)
		self.Theme:Bind(draw)
		Kit.Hover(button, function(isHovered)
			hover:Set(isHovered and 1 or 0)
		end)
		button.Activated:Connect(clicked)
		return icon
	end
	control("Close", "x", true, function()
		self:Unload()
	end)
	local maximize
	maximize = control("Maximize", "maximize", false, function()
		self.Popups:Close()
		local isFull = self.grow.target == 0
		self.grow:Set(isFull and 1 or 0)
		maximize.Image = Kit.Asset(isFull and "minimize" or "maximize")
	end)
	control("Minimize", "minus", false, function()
		self:Show(false)
	end)
	self.controlsLeft = x + 2

	self:MakeTransport(island.frame)
	self.Theme:Bind(function()
		local pal = self.Theme.pal
		island:Draw(pal, pal.Island)
		Kit.Tint(self.header.icon, pal.TabIcon)
		Kit.Ink(self.header.title, pal.Text)
	end)
end

function Window:MakeTransport(parent)
	local surface = Kit.Ringed("TextButton", { Name = "Transport", AnchorPoint = Vector2.new(1, 0), Visible = self.options.Transport ~= nil }, 15, parent)
	local play = Kit.Picture(surface.frame, "play", { Name = "Play", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 17, 0.5, 0), Size = UDim2.fromOffset(11, 11) })
	local stop = New("Frame", { Name = "Stop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 17, 0.5, 0), Size = UDim2.fromOffset(9, 9), Visible = false }, surface.frame)
	local label = Kit.Text(surface.frame, { Name = "Label", Text = "Start", TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(29, 0), Size = UDim2.new(1, -29, 1, 0) })
	local hover, held, width
	local function draw()
		local pal = self.Theme.pal
		surface:Draw(pal, Mix(Mix(pal.Well, pal.WellHover, hover.v), pal.Panel, held.v), Mix(pal.Rim, WithAlpha(pal.Text, 0.15), hover.v))
		Kit.Tint(play, pal.Main)
		Kit.Fill(stop, { Color3.new(1, 1, 1), 1 })
		Kit.Ink(label, Mix(pal.Secondary, pal.Text, 0.82 + 0.18 * hover.v))
		surface.frame.Size = UDim2.fromOffset(math.floor(width.v + 0.5), 31)
		self:LayoutHeader()
	end
	hover = self.Motion:Ease(0, draw)
	held = self.Motion:Ease(0, draw, 30)
	width = self.Motion:Ease(72, draw, 18)
	self.transport = { frame = surface.frame, width = width }
	local function measure()
		width:Set(math.ceil(label.TextBounds.X / self.scale.Scale) + 42)
	end
	self:Watch(label, "TextBounds", measure)
	self.Theme:Bind(draw)
	measure()
	Kit.Hover(surface.frame, function(isHovered)
		hover:Set(isHovered and 1 or 0)
		if not isHovered then
			held:Set(0)
		end
	end)
	surface.frame.InputBegan:Connect(function(input)
		if Kit.IsPress(input) then
			held:Set(1)
		end
	end)
	surface.frame.InputEnded:Connect(function(input)
		if Kit.IsPress(input) then
			held:Set(0)
		end
	end)
	surface.frame.Activated:Connect(function()
		if self.options.Transport then
			self.options.Transport()
		end
	end)
	function self:SetTransport(text, isRunning)
		label.Text = text
		play.Visible, stop.Visible = not isRunning, isRunning
		measure()
	end
end

function Window:LayoutHeader()
	if not self.transport or not self.controlsLeft then
		return
	end
	local right = self.controlsLeft - 10
	self.transport.frame.Position = UDim2.new(1, right, 0, 16)
	if self.options.Transport then
		right -= math.floor(self.transport.width.v + 0.5) + 10
	end
	local segments = self.tab and self.tab.segments
	if segments then
		segments.frame.Position = UDim2.new(1, right, 0, 17)
		right -= segments.width + 10
	end
	self.header.title.Size = UDim2.new(1, right - MARGIN - 32, 0, 31)
end

function Window:Open(tab, subtab)
	subtab = subtab or tab.subtab
	local page = tab.pages[subtab]
	if self.page == page then
		return
	end
	self.Popups:Close()
	self.Popups:EndHint()
	local last = self.tab
	local from = Vector2.new(0, 28)
	if last == tab then
		from = Vector2.new(subtab > tab.subtab and 36 or -36, 0)
	elseif last and last.y > tab.y then
		from = Vector2.new(0, -28)
	end
	local leaveTo = last and (last == tab and tab.segments.buttons[tab.subtab].button or last.button)
	if last ~= tab then
		if last then
			last.lit:Set(0)
			last.setFont(false)
			if last.segments then
				last.segments.frame.Visible = false
			end
		end
		tab.lit:Set(1)
		tab.setFont(true)
		if self.pill.frame.Visible then
			self.pillAt:Set(tab.y)
		else
			self.pill.frame.Visible = true
			self.pillAt:Snap(tab.y)
			self.pillAt.draw()
		end
	end
	tab.subtab = subtab
	self.tab, self.page = tab, page
	self.header.icon.Image = Kit.Asset(tab.icon)
	self.header.title.Text = tab.name
	if tab.segments then
		tab.segments.frame.Visible = true
		tab.segments.Layout(last ~= tab)
	end
	self:LayoutHeader()
	self:ChangePage(from, leaveTo, last == tab and tab.segments.buttons[subtab].button or tab.button)
end

function Window:PutPage()
	local page = self.page
	if self.shown and self.shown ~= page then
		self.shown.scroll.Parent = nil
	end
	self.shown = page
	page.scroll.Parent = self.body
	page.scroll.CanvasPosition = Vector2.zero
	page.fadedTop = nil
	page:Layout()
end

function Window:PageStyle()
	local style = self.turning == "Menu" and self.opening or self.turning
	local isPosed = self.turning == "Menu" or style == "Zoom" or style == "Pop" or style == "Reveal"
	return isPosed and style or nil
end

function Window:FromPage(button)
	local island, scale = self.island, self.scale.Scale
	local middle = island.AbsolutePosition + island.AbsoluteSize / 2 + Vector2.new(0, (BODY_TOP - 16) / 2 * scale)
	return button and (button.AbsolutePosition + button.AbsoluteSize / 2 - middle) / scale or Vector2.zero
end

function Window:ChangePage(from, leaveTo, comeFrom)
	self.turnId = (self.turnId or 0) + 1
	local style = self:PageStyle()
	if not style or style == "None" or self.Motion.isOff or not self.shown or self.isLifted or not self.isLaidOut then
		self:RestPage()
		self:Turn(from)
		return
	end
	self.turn:Snap(1)
	self.pageStyle, self.comeFrom = style, self:FromPage(comeFrom)
	if self.shown == self.page then
		self:Come(self.pose)
	elseif self.pose < 0.05 then
		self:PutPage()
		self:Come(0)
	elseif self.phase ~= "out" then
		self.leftAt, self.leaveTo, self.phase = math.min(self.pose, 1), self:FromPage(leaveTo), "out"
		self.isScaling = true
		self.leave:Snap(0)
		self.leave:Set(1)
	end
end

function Window:Come(t)
	local page, id = self.page, self.turnId
	page:Enter(1, "Cascade", Vector2.zero)
	local function go()
		self.phase, self.isScaling = "in", true
		self.come.damping = self.pageStyle == "Pop" and 0.72 or 1
		self.come:Snap(t)
		self.come.draw()
		self.come:Set(1)
	end
	if page.isMeasured then
		go()
		return
	end
	page.isMeasured = true
	self:RestPage()
	self.pose, self.body.GroupTransparency = 0, 1
	task.spawn(function()
		RunService.RenderStepped:Wait()
		RunService.RenderStepped:Wait()
		if id == self.turnId and not self.isUnloaded then
			go()
		end
	end)
end

function Window:PosePage(t, button)
	local grown, x, y, alpha, revealed = Motion.Pose(self.pageStyle, t, button)
	self.pose = t
	self.bodyScale.Scale = grown
	self.body.AnchorPoint = Vector2.new(0.5, 0.5)
	self.body.Position = UDim2.new(0.5, x, 0.5, (BODY_TOP - 16) / 2 + y)
	self.body.GroupTransparency = 1 - alpha
	if self.pageStyle == "Reveal" then
		if not self.isRevealing then
			self.isRevealing = true
			self.bodyFade.Transparency = SOFT_EDGE
		end
		self.bodyFade.Offset = Vector2.new(0, 1.2 * revealed - 0.6)
	end
end

function Window:RestPage()
	self.phase, self.pose = nil, 1
	self.leave:Snap(1)
	self.come:Snap(1)
	if self.shown ~= self.page then
		self:PutPage()
	end
	self.bodyScale.Scale = 1
	self.body.AnchorPoint, self.body.Position, self.body.GroupTransparency = Vector2.zero, UDim2.fromOffset(0, BODY_TOP), 0
	if self.isRevealing then
		self.isRevealing = false
		self.bodyFade.Offset = Vector2.zero
		self.shown.fadedTop = nil
		self.shown:Fade()
	end
	if not self.isLifted then
		self:EndScaling()
	end
end

function Window:Turn(from, style)
	self.turnFrom, self.turnStyle = from, style or self.turning
	local isAtOnce = self.turnStyle == "None" or self.Motion.isOff
	self.turn:Snap(isAtOnce and 1 or 0)
	self.turn.draw()
	self.turn:Set(1)
end

function Window:MakeGrip()
	local grip = New("Frame", { Name = "Grip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(18, 18), Active = true, ZIndex = 10 }, self.root)
	local start, size, offset
	self:Drag(grip, function(position)
		local at = Vector2.new(position.X, position.Y)
		if not start then
			start, size, offset = at, self.root.AbsoluteSize / self.scale.Scale, self.offset
		elseif self.grow.target == 0 then
			local scale = self.scale.Scale
			local room = (self:ScreenSize() - Vector2.new(16, 16)) / scale
			local wanted = size + (at - start) / scale
			self.size = Vector2.new(math.clamp(wanted.X, math.min(MIN_WIDTH, room.X), room.X), math.clamp(wanted.Y, math.min(MIN_HEIGHT, room.Y), room.Y))
			self.offset = offset + (self.size - size) * scale / 2
			self:Place()
		end
	end, function(isHeld)
		if isHeld then
			start = nil
			self.Popups:Close()
		end
	end)
end

function Window:MakeOpenButton()
	local button = Kit.Ringed("TextButton", { Name = "Open", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 34), Visible = false, ZIndex = 2 }, 14, self.gui)
	local shade = Kit.Shade(button.frame, 14, 0.4, 22)
	Kit.Circle(button.frame)
	local logo = Kit.Picture(button.frame, self.options.Logo or "maximize", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	self.openLogo = logo
	local hover
	local function draw()
		local pal, t = self.Theme.pal, math.clamp(1 - self.appear.v, 0, 1)
		button:Draw(pal, WithAlpha(Mix(pal.Popup, pal.WellHover, hover.v * 0.6), 0.94), nil, t)
		shade.ImageTransparency = 1 - 0.4 * t
		Kit.Tint(logo, pal.Logo, t)
		local side, grown = 26 + 2 * hover.v, 0.6 + 0.4 * t
		logo.Size = UDim2.fromOffset(side * grown, side * grown)
		button.frame.Size = UDim2.fromOffset(44 * grown, 44 * grown)
		button.frame.Visible = t > 0.02 and self.isLaidOut == true and not self.isUnloaded and not self.intro
	end
	hover = self.Motion:Ease(0, draw)
	self.Theme:Bind(draw)
	Kit.Hover(button.frame, function(isHovered)
		hover:Set(isHovered and 1 or 0)
	end)
	button.frame.Activated:Connect(function()
		self:Show(true)
	end)
	local place = self.appear.draw
	self.appear.draw = function()
		place()
		draw()
	end
end

function Window:Lift()
	if not self.isLifted then
		self.isLifted = true
		self.stage.Visible = true
		self.root.Parent = self.stage
	end
	self:Place()
end

function Window:Land()
	self.isArriving = false
	if self.isLifted then
		self.isLifted = false
		self.root.Parent = self.gui
		self.stage.Visible = false
	end
	self:Place()
	self:EndScaling()
end

function Window:Move()
	local appear, target = self.appear, self.isOpen and 1 or 0
	if appear.target == target then
		return
	end
	local isAtOnce = self.opening == "None" and not self.isArriving or self.Motion.isOff
	if self.isOpen and not isAtOnce and not self.isArriving and self.opening ~= "Fade" and appear.v < 0.5 then
		self.entry:Snap(0)
		self.entry.draw()
		self.entry:Set(1)
		if self.page then
			self.turnId = (self.turnId or 0) + 1
			self:RestPage()
			if not self:PageStyle() then
				self:Turn(Vector2.new(0, 28))
			end
		end
	end
	if isAtOnce then
		appear:Snap(target)
		appear.draw()
		appear.arrived()
		return
	end
	appear.damping = self.opening == "Pop" and not self.isArriving and 0.72 or 1
	appear.frequency = self.isOpen and 17 or 24
	self.isScaling = true
	self:Lift()
	appear:Set(target)
end

function Window:Arrive()
	self.isArriving = true
	if not self.Motion.isOff then
		self.entry:Snap(0)
		self.isFilling = true
		self.entry.draw()
		if self.page then
			self.turnId = (self.turnId or 0) + 1
			self:RestPage()
			self.turn:Snap(0)
			self.turnFrom, self.turnStyle = Vector2.new(0, 28), "Cascade"
			self.turn.draw()
		end
	end
	self:Move()
end

function Window:Settle()
	self.drawLogo()
	self.entry:Set(1)
	if self.page then
		self:Turn(Vector2.new(0, 28), "Cascade")
	end
end

function Window:Show(isOpen)
	if self.isUnloaded then
		return
	end
	self.isOpen = isOpen
	if self.intro then
		if isOpen then
			return
		end
		self.intro:Stop()
		if self.appear.target == 0 then
			self.wasOpen = true
			self:Land()
			self.appear.draw()
			return
		end
	end
	if not isOpen then
		self.Popups:Close()
		self.Popups:EndHint()
	end
	if self.isLaidOut then
		self:Move()
		self.wasOpen = self.wasOpen or not isOpen
	elseif self.isLaidOut == nil then
		self.isLaidOut = false
		self:Lift()
		task.spawn(function()
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if self.isUnloaded then
				return
			end
			self.isLaidOut = true
			if self.isOpen and self.options.HasIntro and not self.Motion.isOff then
				self.intro = Intro.new(self)
				self.drawLogo()
				self.intro:Play(function()
					self:Move()
				end)
			elseif self.isOpen then
				self:Move()
			else
				self.wasOpen = true
				self:Land()
				self.appear.draw()
			end
		end)
	end
end

function Window:Start()
	self.Store:Start()
	for _, dependent in ipairs(self.dependents) do
		dependent()
	end
	self.Motion:Land()
	self.Theme:Finish()
	if self.RefreshProfiles then
		self.RefreshProfiles()
	end
	self:Show(true)
	task.defer(pcall, Assets.DropOld)
end

function Window:Settings(options)
	return Settings.Make(self, options or {})
end

function Window:Configs(options)
	return Configs.Make(self, options or {})
end

function Window:Notify(text, icon)
	if not self.isUnloaded then
		self.Notices = self.Notices or Notices.new(self)
		self.Notices:Push(text, icon)
	end
end

function Window:Unload(isAtOnce)
	if self.isUnloaded then
		return
	end
	if self.intro then
		self.intro:Stop()
	end
	local isSeen = self.isOpen and self.isLaidOut and self.appear.target == 1
	self.isUnloaded = true
	if self.options.Unloading then
		self.options.Unloading()
	end
	self.Store:SaveNow()
	for stop in pairs(self.drags) do
		stop()
	end
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	for _, callback in ipairs(self.unloads) do
		pcall(callback)
	end
	if isAtOnce or not isSeen then
		self:Destroy()
		return
	end
	self.Popups:Close()
	self.Popups:EndHint()
	self.Popups.catcher.Visible = true
	self.isOpen = false
	self:Move()
end

function Window:Destroy()
	self.Motion:Stop()
	self.Holiday:Stop()
	self.Blur:Set(false)
	for _, root in ipairs(self:Roots()) do
		root:Destroy()
	end
end

return Window
