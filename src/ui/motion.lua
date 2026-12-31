local RunService = game:GetService("RunService")

local Motion = {}
Motion.__index = Motion

Motion.Openings = {
	{ Key = "Zoom", Text = "Zoom", Hint = "Grows out of the open button and shrinks back into it." },
	{ Key = "Pop", Text = "Pop", Hint = "Springs up in its place." },
	{ Key = "Slide", Text = "Slide", Hint = "Comes up from below." },
	{ Key = "Reveal", Text = "Reveal", Hint = "A soft edge uncovers it from the top." },
	{ Key = "Fade", Text = "Fade", Hint = "Only fades. The lightest one." },
	{ Key = "None", Text = "None", Hint = "There at once." },
}
Motion.Turns = {
	{ Key = "Menu", Text = "Like the Menu", Hint = "A page goes and the next one comes the way the menu closes and opens." },
	{ Key = "Zoom", Text = "Zoom", Hint = "Shrinks into its button, and the next page grows out of its own." },
	{ Key = "Pop", Text = "Pop", Hint = "Shrinks away, and the next page springs up." },
	{ Key = "Reveal", Text = "Reveal", Hint = "A soft edge covers it and uncovers the next page." },
	{ Key = "Cascade", Text = "Cascade", Hint = "The cards come in one after another." },
	{ Key = "Slide", Text = "Slide", Hint = "The page moves in as one." },
	{ Key = "Fade", Text = "Fade", Hint = "Only fades." },
	{ Key = "None", Text = "None", Hint = "There at once." },
}

local Value = {}
Value.__index = Value

function Motion.new()
	return setmetatable({ moving = {}, draws = {}, landed = {}, connection = nil, speed = 1, bounce = 1, isOff = false }, Motion)
end

function Motion:Ease(value, draw, speed)
	return setmetatable({ motion = self, v = value, target = value, draw = draw, speed = speed or 24 }, Value)
end

function Motion:Spring(value, draw, frequency, damping)
	return setmetatable({ motion = self, v = value, target = value, draw = draw, velocity = 0, frequency = frequency, damping = damping }, Value)
end

function Motion:Clock(value, draw, seconds)
	return setmetatable({ motion = self, v = value, target = value, draw = draw, seconds = seconds }, Value)
end

function Value:Set(target)
	if self.target ~= target then
		self.target = target
		self.motion:Wake(self)
	end
end

function Value:Snap(value)
	self.v, self.target = value, value
	if self.velocity then
		self.velocity = 0
	end
	self.motion.moving[self] = nil
end

function Value:Step(dt)
	local target = self.target
	if self.frequency then
		local w, left = self.frequency, dt
		local damping = math.max(0.2, 1 - (1 - self.damping) * self.motion.bounce)
		while left > 0 do
			local h = math.min(left, 1 / 240)
			self.velocity = self.velocity + (w * w * (target - self.v) - 2 * damping * w * self.velocity) * h
			self.v = self.v + self.velocity * h
			left = left - h
		end
		if math.abs(target - self.v) > 0.002 or math.abs(self.velocity) > 0.02 then
			return false
		end
		self.velocity = 0
	elseif self.seconds then
		local step = dt / self.seconds
		if math.abs(target - self.v) > step then
			self.v = self.v + (target > self.v and step or -step)
			return false
		end
	else
		self.v = self.v + (target - self.v) * (1 - math.exp(-self.speed * dt))
		if math.abs(target - self.v) > 0.003 then
			return false
		end
	end
	self.v = target
	return true
end

function Motion:Wake(value)
	self.moving[value] = true
	if not self.connection then
		self.connection = RunService.RenderStepped:Connect(function(dt)
			self:Step(dt)
		end)
	end
end

function Motion:Step(dt)
	dt = math.clamp(dt, 0.001, 0.05) * self.speed
	local moving, draws, landed = self.moving, self.draws, self.landed
	for value in pairs(moving) do
		if self.isOff then
			value.v = value.target
			if value.velocity then
				value.velocity = 0
			end
		end
		if self.isOff or value:Step(dt) then
			moving[value] = nil
			if value.arrived then
				table.insert(landed, value)
			end
		end
		draws[value.draw] = true
	end
	for draw in pairs(draws) do
		draws[draw] = nil
		draw()
	end
	for i = #landed, 1, -1 do
		local value = landed[i]
		landed[i] = nil
		if not moving[value] then
			value.arrived()
		end
	end
	if next(moving) == nil and self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

function Motion:Land()
	local isOff = self.isOff
	self.isOff = true
	self:Step(0)
	self.isOff = isOff
end

function Motion:Stop()
	table.clear(self.moving)
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

function Motion.EaseOut(t)
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 3
end

function Motion.Stagger(t, index, count)
	local each = 0.55
	local delay = count > 1 and (1 - each) * (index - 1) / (count - 1) or 0
	return Motion.EaseOut((t - delay) / each)
end

function Motion.Pose(style, t, toButton)
	local gone = 1 - t
	if style == "Zoom" then
		return math.max(0.08, 1 - 0.9 * gone), toButton.X * gone, toButton.Y * gone, math.clamp(t * 1.7 - 0.12, 0, 1), 1
	elseif style == "Pop" then
		return 1 - 0.14 * gone, 0, 0, math.clamp(t * 1.5, 0, 1), 1
	elseif style == "Slide" then
		return 1, 0, 56 * gone, math.clamp(t * 1.2, 0, 1), 1
	elseif style == "Reveal" then
		return 1, 0, -14 * gone, 1, math.clamp(t, 0, 1)
	end
	return 1, 0, 0, math.clamp(t, 0, 1), 1
end

return Motion
