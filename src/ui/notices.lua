local Kit = import("ui/kit")

local GuiService = game:GetService("GuiService")

local Notices = {}
Notices.__index = Notices

local HEIGHT, GAP, MOST = 28, 6, 4
local SECONDS = 4
local LOOKS = 0.1

function Notices.new(ui)
	local self = setmetatable({ ui = ui, list = {} }, Notices)
	self.gui = Kit.New("ScreenGui", { Name = ui.options.Name .. "Notices", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1010, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, ui.gui.Parent)
	ui.OnUnload(function()
		self.gui:Destroy()
	end)
	return self
end

function Notices:GetTop()
	local top = self.ui.options.NoticeTop
	if type(top) == "function" then
		top = top()
	end
	return top or GuiService:GetGuiInset().Y + 8
end

function Notices:Place()
	local y = self:GetTop()
	for _, notice in ipairs(self.list) do
		if not notice.isGoing then
			if notice.isNew then
				notice.isNew = false
				notice.y:Snap(y - 12)
			end
			notice.y:Set(y)
			y += HEIGHT + GAP
		end
	end
end

local function dismiss(notice)
	notice.isGoing = true
	notice.alpha:Set(0)
	if notice.alpha.v == 0 and not notice.isGone then
		notice.draw()
	end
end

function Notices:Add(text, icon)
	local ui, list = self.ui, self.list
	local notice, isColored = { text = text, isNew = true }, type(icon) == "number" or icon ~= nil and icon:find("/") ~= nil
	local left = icon and 32 or 12
	local surface = Kit.Ringed("Frame", { Name = "Notice", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(60, HEIGHT) }, 10, self.gui)
	local picture = Kit.Picture(surface.frame, icon, { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(14, 14), Visible = icon ~= nil })
	local label = Kit.Text(surface.frame, { Name = "Text", Text = text, TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left, 1, 0) })
	local function draw()
		local pal, t = ui.Theme.pal, notice.alpha.v
		if notice.isGoing and t < 0.02 then
			if not notice.isGone then
				notice.isGone = true
				notice.unbind()
				surface.frame:Destroy()
				table.remove(list, table.find(list, notice))
			end
			return
		end
		surface:Draw(pal, { pal.Popup[1], 0.9 }, nil, t)
		Kit.Ink(label, pal.Text, t)
		Kit.Tint(picture, isColored and { Color3.new(1, 1, 1), 1 } or pal.Accent, t)
		surface.frame.Position = UDim2.new(0.5, 0, 0, math.floor(notice.y.v + 0.5))
		surface.frame.Size = UDim2.fromOffset(math.ceil(label.TextBounds.X) + left + 12, HEIGHT)
	end
	notice.alpha = ui.Motion:Ease(0, draw, 14)
	notice.y = ui.Motion:Ease(0, draw, 16)
	notice.draw, notice.unbind = draw, ui.Theme:Bind(draw)
	table.insert(list, notice)
	return notice
end

function Notices:Watch()
	if self.isWatching then
		return
	end
	self.isWatching = true
	task.spawn(function()
		while #self.list > 0 and not self.ui.isUnloaded do
			for _, notice in ipairs(table.clone(self.list)) do
				if not notice.isGoing and os.clock() > notice.till then
					dismiss(notice)
				end
			end
			self:Place()
			task.wait(LOOKS)
		end
		self.isWatching = false
	end)
end

function Notices:Push(text, icon)
	local store = self.ui.Store
	if store:Get("ui_notices") == false then
		return
	end
	text = tostring(text)
	local till = os.clock() + (store:Get("ui_notice_seconds") or SECONDS)
	local shown = 0
	for _, notice in ipairs(self.list) do
		if not notice.isGoing and notice.text == text then
			notice.till = till
			return
		end
		shown += notice.isGoing and 0 or 1
	end
	for _, notice in ipairs(table.clone(self.list)) do
		if shown >= MOST and not notice.isGoing then
			dismiss(notice)
			shown -= 1
		end
	end
	local notice = self:Add(text, icon)
	notice.till = till
	self:Place()
	notice.alpha:Set(1)
	self:Watch()
end

return Notices
