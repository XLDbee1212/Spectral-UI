local Kit = import("ui/kit")

local TweenService = game:GetService("TweenService")

local New, Picture = Kit.New, Kit.Picture

local Holiday = {}
Holiday.__index = Holiday

local FLAKES = 26
local SPAN = 96
local HANGS = { { 16, 5 }, { 48, 9 }, { 80, 5 } }
local COLORS = { Color3.fromRGB(255, 72, 72), Color3.fromRGB(255, 202, 84), Color3.fromRGB(92, 220, 124), Color3.fromRGB(96, 176, 255) }
local BLINKS = 0.6
local SWAYS = math.pi / 0.8

function Holiday.new(ui)
	return setmetatable({ ui = ui, flakes = {}, lights = {}, hats = {}, isOn = false }, Holiday)
end

function Holiday:AddHat(logo)
	local hat = Picture(logo, "xmas/hat", { Name = "Hat", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.04), Size = UDim2.fromScale(0.92, 0.92), Rotation = 14, ZIndex = 3 })
	local function follow()
		hat.ImageTransparency = logo.ImageTransparency
	end
	logo:GetPropertyChangedSignal("ImageTransparency"):Connect(follow)
	follow()
	table.insert(self.hats, hat)
end

function Holiday:Throw(flake, isNew)
	local x, y, ends = math.random() * self.width, isNew and math.random() * self.height or -16, self.height + 16
	flake.holder.Position = UDim2.fromOffset(x, y)
	local fall = TweenService:Create(flake.holder, TweenInfo.new((ends - y) / (16 + math.random() * 26), Enum.EasingStyle.Linear), { Position = UDim2.fromOffset(x, ends) })
	flake.tweens[1] = fall
	fall.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			fall:Destroy()
			self:Throw(flake)
		end
	end)
	if self.isMoving then
		fall:Play()
	end
end

local function newSways(image, turns)
	local sway = (4 + math.random() * 10) * (math.random(2) == 1 and 1 or -1)
	image.Position = UDim2.fromOffset(-sway, 0)
	local tweens = { TweenService:Create(image, TweenInfo.new(SWAYS * (0.8 + math.random() * 0.4), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromOffset(sway, 0) }) }
	if turns ~= 0 then
		table.insert(tweens, TweenService:Create(image, TweenInfo.new(360 / math.abs(turns), Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = turns > 0 and 360 or -360 }))
	end
	return tweens
end

function Holiday:Make()
	local root = self.ui.root
	self.back = New("Frame", { Name = "Snow", Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), ClipsDescendants = true, ZIndex = 0 }, root)
	self.front = New("Frame", { Name = "Christmas", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, root)
	for i = 1, FLAKES do
		local isDot = i % 2 == 0
		local side = isDot and math.random(6, 12) or math.random(9, 16)
		local holder = New("Frame", { Name = "Flake", Size = UDim2.fromOffset(0, 0) }, self.back)
		local image = Picture(holder, isDot and "xmas/dot" or "xmas/flake", { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(side, side), ImageTransparency = 0.25 + math.random() * 0.4 })
		self.flakes[i] = { holder = holder, tweens = { false, table.unpack(newSways(image, isDot and 0 or math.random(-30, 30))) } }
	end
	self.wire = Picture(self.front, "xmas/wire", { Name = "Wire", Position = UDim2.fromOffset(18, 3), Size = UDim2.new(1, -36, 0, 14), ScaleType = Enum.ScaleType.Tile })
	self.heap = Picture(self.front, "xmas/snow", { Name = "Heap", Position = UDim2.fromOffset(12, -13), Size = UDim2.new(1, -24, 0, 22), ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(192, 22), ZIndex = 3 })
	New("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.02, 0), NumberSequenceKeypoint.new(0.98, 0), NumberSequenceKeypoint.new(1, 1) }) }, self.heap)
	self.holly = Picture(self.front, "xmas/holly", { Name = "Holly", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), Size = UDim2.fromOffset(46, 36) })
	self:Layout()
	for _, flake in ipairs(self.flakes) do
		self:Throw(flake, true)
	end
	root:GetPropertyChangedSignal("Size"):Connect(function()
		if self.isOn then
			self:Layout()
		end
	end)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		self:Run()
	end)
end

function Holiday:Layout()
	local size = self.ui.root.Size
	if self.width == size.X.Offset and self.height == size.Y.Offset then
		return
	end
	self.width, self.height = size.X.Offset, size.Y.Offset
	local rise = self.ui.version and 40 or 14
	self.holly.Position = UDim2.new(0, 14, 1, -rise)
	self.holly.Visible = self.height - 8 - self.ui.sidebarY >= rise + 34
	local spans = math.max(math.floor((self.width - 36) / SPAN + 0.5), 1)
	local span = (self.width - 36) / spans
	self.wire.TileSize = UDim2.new(1 / spans, 0, 1, 0)
	for i = 1, math.max(spans * #HANGS, #self.lights) do
		local light = self.lights[i]
		if i > spans * #HANGS then
			light.holder.Visible = false
			continue
		elseif not light then
			local holder = New("Frame", { Name = "Light", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(12, 15), ZIndex = 2 }, self.front)
			local color = COLORS[i % #COLORS + 1]
			light = { holder = holder, color = color }
			light.glow = Picture(holder, "xmas/glow", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(38, 38), ImageColor3 = color })
			light.bulb = Picture(holder, "xmas/bulb", { Name = "Bulb", Size = UDim2.fromScale(1, 1), ImageColor3 = color, ZIndex = 2 })
			Picture(holder, "xmas/socket", { Name = "Socket", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
			self.lights[i] = light
		end
		local hang = HANGS[(i - 1) % #HANGS + 1]
		light.holder.Position = UDim2.fromOffset(18 + ((i - 1) // #HANGS + hang[1] / SPAN) * span, 3 + hang[2])
		light.holder.Visible = true
	end
	self:Blink()
end

function Holiday:Blink()
	for i, light in ipairs(self.lights) do
		local isBright = (i + (self.beat or 0)) % 2 == 0
		light.glow.ImageTransparency = isBright and 0.25 or 0.85
		light.bulb.ImageColor3 = isBright and light.color or light.color:Lerp(Color3.new(0, 0, 0), 0.35)
	end
end

function Holiday:Move(isMoving)
	if self.isMoving == isMoving then
		return
	end
	self.isMoving = isMoving
	for _, flake in ipairs(self.flakes) do
		for _, tween in ipairs(flake.tweens) do
			if isMoving then
				tween:Play()
			else
				tween:Pause()
			end
		end
	end
end

function Holiday:Stop()
	self.running = nil
	self:Move(false)
end

function Holiday:Run()
	if not (self.isOn and self.ui.root.Visible) then
		self:Stop()
	elseif not self.running then
		local running = {}
		self.running = running
		task.spawn(function()
			while self.running == running do
				local isStill = self.ui.Motion.isOff
				self:Move(not isStill)
				if not isStill then
					self.beat = (self.beat or 0) + 1
					self:Blink()
				end
				task.wait(BLINKS)
			end
		end)
	end
end

function Holiday:Set(isOn)
	self.isOn = isOn
	self.ui.Theme:SetHoliday(isOn)
	if isOn and not self.back then
		self:Make()
		if self.ui.options.Logo then
			self:AddHat(self.ui.logo)
		end
		self:AddHat(self.ui.openLogo)
	elseif isOn then
		self:Layout()
	end
	if self.back then
		self.back.Visible, self.front.Visible = isOn, isOn
	end
	for _, hat in ipairs(self.hats) do
		hat.Visible = isOn
	end
	self:Run()
end

return Holiday
