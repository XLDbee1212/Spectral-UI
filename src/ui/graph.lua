local Kit = import("ui/kit")
local RunService = game:GetService("RunService")

local Graph = {}
Graph.__index = Graph

local SECONDS = 60
local COLUMNS = 90
local EVERY = 0.65
local SHORTEST = 1 / 75
local FOLLOWS = 6
local GROWS, SHRINKS = 12, 2.5

function Graph.new(ui, frame, getColor, isVisible)
	local self = setmetatable({ ui = ui, frame = frame, getColor = getColor, isVisible = isVisible, points = {}, top = 1, least = 1, columns = {} }, Graph)
	frame.ClipsDescendants = true
	for i = 1, COLUMNS do
		local column = Kit.New("Frame", { Name = "Fill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale((i - 1) / COLUMNS, 1), BackgroundTransparency = 0 }, frame)
		self.columns[i] = column
	end
	for _, column in ipairs(self.columns) do
		Kit.New("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.82, 1) }, column)
	end
	self.line = Kit.New("Path2D", { Name = "Line", Thickness = 2, ZIndex = 2 }, frame)
	ui.Theme:Bind(function()
		self:Paint()
	end)
	local passed = 0
	ui:Track(RunService.RenderStepped:Connect(function(dt)
		passed += dt
		if passed >= SHORTEST then
			if isVisible() then
				self:Draw()
			end
			passed = 0
		end
	end))
	return self
end

function Graph:Paint()
	local color = self.getColor()
	self.line.Color3 = color
	for _, column in ipairs(self.columns) do
		column.BackgroundColor3 = color
	end
end

function Graph:Add(value, least)
	self.least, self.target = least, value
	if not self.value then
		self.value, self.speed, self.steppedAt = value, 0, os.clock()
		self.top = math.max(least, value * 1.12)
	end
	self:Step(os.clock())
end

function Graph.Follow(value, speed, target, seconds)
	local away, fades = value - target, math.exp(-FOLLOWS * seconds)
	local push = speed + FOLLOWS * away
	return target + (away + push * seconds) * fades, (speed - FOLLOWS * push * seconds) * fades
end

function Graph:Step(now)
	local points = self.points
	local seconds = now - self.steppedAt
	self.steppedAt = now
	self.value, self.speed = Graph.Follow(self.value, self.speed, self.target, seconds)
	local last = points[#points]
	if not last or now - last.at >= EVERY then
		table.insert(points, { at = now, value = self.value })
	end
	while points[2] and now - points[2].at > SECONDS do
		table.remove(points, 1)
	end
	local top = math.max(self.value, self.target)
	for _, point in ipairs(points) do
		top = math.max(top, point.value)
	end
	top = math.max(top * 1.12, self.least)
	self.top += (top - self.top) * (1 - math.exp(-(top > self.top and GROWS or SHRINKS) * seconds))
end

function Graph:GetLine(now)
	local line = {}
	local function add(at, value)
		table.insert(line, { 1 - (now - at) / SECONDS, math.clamp(value / self.top, 0, 1) })
	end
	for _, point in ipairs(self.points) do
		add(point.at, point.value)
	end
	if now - self.points[#self.points].at > 0.001 then
		add(now, self.value)
	end
	local first, second = line[1], line[2]
	if second and first[1] < 0 then
		line[1] = { 0, first[2] + (second[2] - first[2]) * -first[1] / (second[1] - first[1]) }
	end
	return line
end

function Graph:Draw()
	if not self.value then
		return
	end
	local now = os.clock()
	self:Step(now)
	local line = self:GetLine(now)
	local index = 1
	for i, column in ipairs(self.columns) do
		local share = (i - 0.5) / COLUMNS
		while line[index + 1] and line[index + 1][1] < share do
			index += 1
		end
		local a, b = line[index], line[index + 1]
		local isThere = b ~= nil and a[1] <= share
		if column.Visible ~= isThere then
			column.Visible = isThere
		end
		if isThere then
			column.Size = UDim2.new(1 / COLUMNS, 0, (a[2] + (b[2] - a[2]) * (share - a[1]) / (b[1] - a[1])) * 0.94, 0)
		end
	end
	local points = table.create(#line)
	for i, point in ipairs(line) do
		points[i] = Path2DControlPoint.new(UDim2.new(point[1], 0, 1 - point[2] * 0.94, -1))
	end
	self.line.Visible = #points > 1
	if #points > 1 then
		self.line:SetControlPoints(points)
	end
end

return Graph
