local Kit = import("ui/kit")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Blur = {}
Blur.__index = Blur

local DISTANCE = 0.12
local STRIPS = 10
local GLARE = math.rad(18)
local TURN = math.rad(2)
local LOOKS, LOOKS_ANYWAY, SAME_LOOK = 0.1, 2, math.cos(math.rad(0.5))

function Blur.GetTurn(lights, left, right, y)
	local middles, reaches, limit = {}, {}, math.cos(GLARE)
	for _, light in ipairs(lights) do
		for i = 0, 4 do
			local half = (Vector3.new(-(left + (right - left) * i / 4), -y, DISTANCE).Unit + light).Unit
			local size = math.sqrt(half.Y * half.Y + half.Z * half.Z)
			if size > limit then
				table.insert(middles, -math.atan2(half.Y, half.Z))
				table.insert(reaches, math.acos(limit / size))
			end
		end
	end
	for step = 0, #middles > 0 and 20 or 0 do
		for side = 1, step == 0 and 1 or 2 do
			local angle, isClear = step * TURN * (side == 1 and 1 or -1), true
			for i, middle in ipairs(middles) do
				if math.abs(angle - middle) < reaches[i] then
					isClear = false
					break
				end
			end
			if isClear then
				return angle
			end
		end
	end
	return 0
end

function Blur.new(ui)
	return setmetatable({ ui = ui, isOn = false }, Blur)
end

function Blur:Set(isOn)
	if self.isOn == isOn then
		return
	end
	self.isOn = isOn
	self.isSeen = nil
	if not isOn then
		self.connection:Disconnect()
		for _, pane in ipairs(self.panes) do
			pane.part:Destroy()
		end
		self.effect:Destroy()
		return
	end
	self.effect = Instance.new("DepthOfFieldEffect")
	self.effect.Name = self.ui.options.Name .. "Blur"
	self.effect.FarIntensity = 0
	self.effect.NearIntensity = 1
	self.effect.InFocusRadius = 0.1
	self.effect.FocusDistance = 0.2
	self.effect.Parent = Lighting
	self.panes, self.parts, self.places, self.laidFor, self.laidAt = {}, {}, {}, nil, 0
	for i = 1, STRIPS do
		local part = Instance.new("Part")
		part.Name = self.ui.options.Name .. "Glass"
		part.Material = Enum.Material.Glass
		part.Color = Color3.new(0, 0, 0)
		part.Transparency = 1
		part.Anchored, part.Locked = true, true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Size = Vector3.new(1, 1, 0.05)
		local mesh = Instance.new("BlockMesh")
		mesh.Parent = part
		part.Parent = workspace.CurrentCamera
		self.panes[i] = { part = part, mesh = mesh, isSeen = false }
	end
	self.connection = RunService.RenderStepped:Connect(function()
		self:Place()
	end)
end

function Blur:LayPane(i, x, y, width, height, angle)
	local pane = self.panes[i]
	if not pane.isSeen then
		pane.isSeen = true
		pane.part.Transparency = 0.98
	end
	local cos, sin, half = math.cos(angle), math.sin(angle), height / 2
	local up = half * DISTANCE / (DISTANCE * cos + (y + half) * sin)
	local down = half * DISTANCE / (DISTANCE * cos + (y - half) * sin)
	local scale = Vector3.new(width, up + down, 0.0001)
	if pane.scale ~= scale then
		pane.scale = scale
		pane.mesh.Scale = scale
	end
	self.parts[i] = pane.part
	self.places[i] = CFrame.new(x, y, -DISTANCE) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, (up - down) / 2, 0)
end

function Blur:HidePanes(from)
	for i = from, STRIPS do
		self.parts[i], self.places[i] = nil, nil
		local pane = self.panes[i]
		if pane.isSeen then
			pane.isSeen = false
			pane.part.Transparency = 1
		end
	end
end

function Blur:Place()
	local camera, root = workspace.CurrentCamera, self.ui.root
	local isSeen = root.Visible and self.ui.appear.v > 0.6
	if self.effect.Enabled ~= isSeen or self.isSeen ~= isSeen then
		self.isSeen = isSeen
		self.effect.Enabled = isSeen
		self.laidFor = nil
		if not isSeen then
			self:HidePanes(1)
		end
	end
	if not isSeen then
		return
	end
	if self.panes[1].part.Parent ~= camera then
		for _, pane in ipairs(self.panes) do
			pane.part.Parent = camera
		end
	end
	local frame, now, gui, laid = camera.CFrame, os.clock(), self.ui.gui, self.laidFor
	local at, size, view, fieldOfView, look = root.AbsolutePosition - gui.AbsolutePosition, root.AbsoluteSize, camera.ViewportSize, camera.FieldOfView, frame.LookVector
	if not laid or at ~= laid.at or size ~= laid.size or view ~= laid.view or fieldOfView ~= laid.fieldOfView
		or now - self.laidAt > LOOKS and (now - self.laidAt > LOOKS_ANYWAY or look:Dot(laid.look) < SAME_LOOK or Kit.roundness ~= laid.roundness) then
		self.laidFor, self.laidAt = { at = at, size = size, view = view, fieldOfView = fieldOfView, look = look, roundness = Kit.roundness }, now
		self:Lay(camera, at, size, view, fieldOfView)
	end
	local parts, places = self.parts, self.places
	if #parts == 1 then
		parts[1].CFrame = frame * places[1]
	else
		local frames = table.create(#parts)
		for i, place in ipairs(places) do
			frames[i] = frame * place
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Blur:Lay(camera, at, size, view, fieldOfView)
	local inset, screen = 5 * Kit.roundness * self.ui.scale.Scale, self.ui.gui.AbsoluteSize
	local height = 2 * DISTANCE * math.tan(math.rad(fieldOfView) / 2)
	local perPixel = height / view.Y
	local middleX = (at.X + size.X / 2) * view.X / screen.X - view.X / 2
	local middleY = (at.Y + size.Y / 2) * view.Y / screen.Y - view.Y / 2
	local x, y, width, height = middleX * perPixel, -middleY * perPixel, (size.X - 2 * inset) * perPixel, (size.Y - 2 * inset) * perPixel
	local lights = {}
	for _, light in ipairs({ Lighting:GetSunDirection(), Lighting:GetMoonDirection() }) do
		local inView = camera.CFrame:VectorToObjectSpace(light)
		if light.Y > -0.05 and inView.Z > 0 then
			table.insert(lights, inView)
		end
	end
	local angles, isTurned = {}, false
	for i = 1, #lights > 0 and STRIPS or 0 do
		angles[i] = Blur.GetTurn(lights, x - width / 2, x + width / 2, y + height * ((i - 0.5) / STRIPS - 0.5))
		isTurned = isTurned or angles[i] ~= 0
	end
	if isTurned then
		for i, angle in ipairs(angles) do
			self:LayPane(i, x, y + height * ((i - 0.5) / STRIPS - 0.5), width, height / STRIPS, angle)
		end
	else
		self:LayPane(1, x, y, width, height, 0)
		self:HidePanes(2)
	end
end

return Blur
