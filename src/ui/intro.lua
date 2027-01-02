local Assets = import("ui/assets")
local Kit = import("ui/kit")
local Frames = import("ui/intro_frames")

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Intro = {}
Intro.__index = Intro

local SECONDS = 3.45
local DARK, DARKEN = 0.86, 0.3
local PARTS = {
	{ name = "roof", at = 0.34, seconds = 1, from = Vector2.new(-0.5, -0.12) },
	{ name = "star", at = 0.4, seconds = 1.05, from = Vector2.new(-1.7, 0.1) },
	{ name = "body", at = 0.5, seconds = 1.1, from = Vector2.new(0.35, 1.25) },
}
local WHOLE = 1.5
local SHINE, SHINE_FOR = 1.7, 0.95
local LEAVE, MENU, LAND = 2.7, 2.86, 3.33
local SIZE = 0.4
local PATIENCE = 3
local LONGEST = 2

local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0), NumberSequenceKeypoint.new(0.65, 0), NumberSequenceKeypoint.new(1, 1),
})

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function find(clip, turned)
	local best = clip[1]
	for _, frame in ipairs(clip) do
		if math.abs(frame[9] - turned) < math.abs(best[9] - turned) then
			best = frame
		end
	end
	return best
end

function Intro.Pose(seconds, middle, height, goal, goalHeight)
	local dark = DARK * smooth(seconds / DARKEN) * (1 - smooth((seconds - LEAVE) / 0.35))
	local seen = {}
	if seconds < LEAVE then
		local whole = math.clamp((seconds - WHOLE) / 0.12, 0, 1)
		if whole < 1 then
			for _, part in ipairs(PARTS) do
				local t = (seconds - part.at) / part.seconds
				if t > 0 then
					local gone = (1 - math.min(t, 1)) ^ 4
					table.insert(seen, { part.name, find(Frames[part.name], gone), middle.X + part.from.X * gone * height, middle.Y + part.from.Y * gone * height, height, math.min(t / 0.12, 1) })
				end
			end
		end
		if whole > 0 then
			table.insert(seen, { "whole", Frames.whole[1], middle.X, middle.Y, height, whole })
			local shine = (seconds - SHINE) / SHINE_FOR
			if shine > 0 and shine < 1 then
				table.insert(seen, { "bright", Frames.whole[2], middle.X, middle.Y, height, 1, 2 * shine - 1 })
			end
		end
	else
		local way = smooth((seconds - LEAVE) / (LAND - LEAVE))
		local at = Vector2.new(middle.X + (goal.X - middle.X) * way, middle.Y + (goal.Y - middle.Y) * way ^ 1.25)
		table.insert(seen, { "turn", find(Frames.turn, way), at.X, at.Y, height + (goalHeight - height) * way, 1 - math.clamp((seconds - LAND) / (SECONDS - LAND), 0, 1) })
	end
	return dark, seen
end

function Intro.new(ui)
	local self = setmetatable({ ui = ui, labels = {} }, Intro)
	self.gui = Kit.New("ScreenGui", { Name = ui.options.Name .. "Intro", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1020, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, ui.gui.Parent)
	self.shade = Kit.New("Frame", { Name = "Dark", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0) }, self.gui)
	for order, name in ipairs({ "body", "roof", "star", "whole", "bright", "turn" }) do
		self.labels[name] = Kit.New("ImageLabel", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 1, ZIndex = 1 + order }, self.gui)
	end
	self.band = Kit.New("UIGradient", { Rotation = 45, Transparency = BAND }, self.labels.bright)
	self.clock = ui.Motion:Clock(0, function()
		self:Draw()
	end, SECONDS)
	self.clock.arrived = function()
		self:Stop()
	end
	return self
end

function Intro:Play(failed)
	task.spawn(function()
		local isThere, hasAnswer = true, false
		for name, label in pairs(self.labels) do
			local picture = Assets.Get(Frames[name == "bright" and "whole" or name].Sheet)
			isThere = isThere and picture ~= ""
			label.Image = picture
			RunService.RenderStepped:Wait()
			if self.isStopped then
				return
			end
		end
		if isThere then
			local labels = {}
			for _, label in pairs(self.labels) do
				table.insert(labels, label)
			end
			task.spawn(function()
				local worked = pcall(function()
					ContentProvider:PreloadAsync(labels, function(_, status)
						isThere = isThere and status == Enum.AssetFetchStatus.Success
					end)
				end)
				isThere = isThere and worked
				hasAnswer = true
			end)
			for _, label in ipairs(labels) do
				label.Size, label.Position, label.ImageTransparency = UDim2.fromOffset(2, 2), UDim2.fromOffset(1, 1), 0.99
			end
			local function isReady()
				for _, label in ipairs(labels) do
					if not label.IsLoaded then
						return false
					end
				end
				return hasAnswer
			end
			local since = os.clock()
			while isThere and not isReady() and os.clock() - since < PATIENCE do
				RunService.RenderStepped:Wait()
			end
			isThere = isThere and isReady()
		end
		if self.isStopped then
			return
		elseif isThere then
			self.since = os.clock()
			self.clock:Set(1)
		else
			self:Stop()
			failed()
		end
	end)
end

function Intro:Draw()
	local ui = self.ui
	local isLate = os.clock() - self.since > LONGEST * SECONDS / ui.Motion.speed
	local seconds = isLate and SECONDS or self.clock.v * SECONDS
	if seconds >= MENU and not self.isOpened then
		self.isOpened = true
		ui:Arrive()
	end
	if seconds >= LAND and not self.isLanded then
		self.isLanded = true
		ui:Settle()
	end
	if isLate then
		self:Stop()
		return
	end
	local screen, corner, logo = self.gui.AbsoluteSize, self.gui.AbsolutePosition, ui.logo
	local height = math.min(SIZE * screen.Y, 0.6 * screen.X)
	local dark, seen = Intro.Pose(seconds, screen / 2, height, logo.AbsolutePosition + logo.AbsoluteSize / 2 - corner, logo.AbsoluteSize.Y)
	self.shade.BackgroundTransparency = 1 - dark
	local left = table.clone(self.labels)
	for _, entry in ipairs(seen) do
		local label, frame, size = left[entry[1]], entry[2], entry[5]
		left[entry[1]] = nil
		label.ImageRectOffset, label.ImageRectSize = Vector2.new(frame[1], frame[2]), Vector2.new(frame[3], frame[4])
		label.Position = UDim2.fromScale((entry[3] + frame[5] * size) / screen.X, (entry[4] + frame[6] * size) / screen.Y)
		label.Size = UDim2.fromScale(frame[7] * size / screen.X, frame[8] * size / screen.Y)
		Kit.Tint(label, ui.Theme.pal.Logo, entry[6])
		if entry[7] then
			self.band.Offset = Vector2.new(entry[7], entry[7])
		end
	end
	for _, label in pairs(left) do
		label.ImageTransparency = 1
	end
end

function Intro:Stop()
	if self.isStopped then
		return
	end
	self.isStopped = true
	self.clock:Snap(1)
	self.gui:Destroy()
	self.ui.intro = nil
	if self.isOpened and not self.isLanded then
		self.ui:Settle()
	end
	self.ui.drawLogo()
end

return Intro
