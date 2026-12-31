local Assets = import("ui/assets")

local Kit = {}

local FAMILIES = "rbxasset://fonts/families/"
Kit.Families = {
	{ Key = "Inter", Text = "Inter", Family = "rbxassetid://12187365364" },
	{ Key = "BuilderSans", Text = "Builder Sans" },
	{ Key = "Montserrat", Text = "Montserrat" },
	{ Key = "Nunito", Text = "Nunito" },
	{ Key = "Roboto", Text = "Roboto" },
	{ Key = "SourceSansPro", Text = "Source Sans" },
	{ Key = "TitilliumWeb", Text = "Titillium" },
	{ Key = "Ubuntu", Text = "Ubuntu" },
	{ Key = "Jura", Text = "Jura" },
}
Kit.Fonts = { Mono = Font.new(FAMILIES .. "RobotoMono.json", Enum.FontWeight.Regular) }

local function setFamily(key)
	for _, entry in ipairs(Kit.Families) do
		if entry.Key == key then
			local family = entry.Family or FAMILIES .. key .. ".json"
			for _, weight in ipairs({ "Regular", "Medium", "SemiBold" }) do
				Kit.Fonts[weight] = Font.new(family, Enum.FontWeight[weight])
			end
			return
		end
	end
	error("no font called " .. tostring(key))
end
setFamily("Inter")

local function eachIn(roots, change)
	for _, root in ipairs(roots) do
		for _, object in ipairs(root:GetDescendants()) do
			change(object)
		end
	end
end

function Kit.SetFont(roots, key)
	setFamily(key)
	local byWeight = { [Enum.FontWeight.Regular] = Kit.Fonts.Regular, [Enum.FontWeight.Medium] = Kit.Fonts.Medium, [Enum.FontWeight.SemiBold] = Kit.Fonts.SemiBold }
	eachIn(roots, function(object)
		if (object:IsA("TextLabel") or object:IsA("TextBox")) and object.FontFace.Family ~= Kit.Fonts.Mono.Family then
			object.FontFace = byWeight[object.FontFace.Weight] or Kit.Fonts.Regular
		end
	end)
end

function Kit.New(class, props, parent)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
		object.BackgroundTransparency = 1
	end
	for name, value in pairs(props) do
		object[name] = value
	end
	object.Parent = parent
	return object
end
local New = Kit.New
local fitShade

Kit.Asset = Assets.Get

Kit.roundness = 1

function Kit.Corner(object, radius)
	local corner = New("UICorner", { CornerRadius = UDim.new(0, radius * Kit.roundness) }, object)
	corner:SetAttribute("Radius", radius)
	return corner
end

function Kit.Circle(square)
	for _, object in ipairs(square:GetDescendants()) do
		if object:IsA("UICorner") then
			object:SetAttribute("IsCircle", true)
			object.CornerRadius = UDim.new(0.5, 0)
		elseif object:GetAttribute("Spread") then
			object:SetAttribute("IsCircle", true)
			fitShade(object)
		end
	end
end

function Kit.SetRoundness(roots, roundness)
	Kit.roundness = roundness
	eachIn(roots, function(object)
		if object:IsA("UICorner") then
			if not object:GetAttribute("IsCircle") then
				object.CornerRadius = UDim.new(0, (object:GetAttribute("Radius") or 0) * roundness)
			end
		elseif object:IsA("ImageLabel") and object:GetAttribute("Spread") then
			fitShade(object)
		end
	end)
end

function Kit.Fill(object, paint, dim)
	object.BackgroundColor3 = paint[1]
	object.BackgroundTransparency = 1 - paint[2] * (dim or 1)
end

function Kit.Ink(label, paint, dim)
	label.TextColor3 = paint[1]
	label.TextTransparency = 1 - paint[2] * (dim or 1)
end

function Kit.Tint(image, paint, dim)
	image.ImageColor3 = paint[1]
	image.ImageTransparency = 1 - paint[2] * (dim or 1)
end

function Kit.Text(parent, props)
	local all = {
		FontFace = Kit.Fonts.SemiBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	}
	for name, value in pairs(props) do
		all[name] = value
	end
	return New("TextLabel", all, parent)
end

function Kit.Tag(theme, parent, text, props)
	local tag = New("Frame", props, parent)
	Kit.Corner(tag, 7)
	local label = Kit.Text(tag, { Text = text, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
	theme:Bind(function()
		Kit.Fill(tag, theme.pal.Pill)
		Kit.Ink(label, theme.pal.PillInk)
	end)
	return tag
end

function Kit.Picture(parent, picture, props)
	local image = New("ImageLabel", props, parent)
	if not props.ScaleType then
		image.ScaleType = Enum.ScaleType.Fit
	end
	Assets.Show(image, picture)
	return image
end

local Ringed = {}
Ringed.__index = Ringed

function Kit.Ringed(class, props, radius, parent)
	local frame = New(class, props, parent)
	if class == "TextButton" then
		frame.AutoButtonColor = false
		frame.Text = ""
	end
	Kit.Corner(frame, radius)
	local shadow = New("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1 }, frame)
	local inner = New("Frame", { Name = "Rim", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2) }, frame)
	Kit.Corner(inner, math.max(0, radius - 1))
	local rim = New("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1 }, inner)
	local light = New("UIGradient", { Rotation = 90 }, rim)
	return setmetatable({ frame = frame, shadow = shadow, rim = rim, light = light }, Ringed)
end

function Ringed:Draw(pal, fill, rim, dim)
	dim = dim or 1
	rim = rim or pal.Rim
	Kit.Fill(self.frame, fill, dim)
	self.shadow.Color = pal.Shadow[1]
	self.shadow.Transparency = 1 - pal.Shadow[2] * dim
	local alpha = rim[2]
	local top = alpha * 0.75 + 0.13 * (1 - alpha)
	self.rim.Color = rim[1]
	self.rim.Transparency = 1 - top * dim
	if self.lit ~= alpha then
		self.lit = alpha
		local middle, bottom = alpha * 0.75 / top, (alpha * 0.75 + 0.05 * (1 - alpha)) / top
		self.light.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.35, 1 - middle),
			NumberSequenceKeypoint.new(0.7, 1 - middle),
			NumberSequenceKeypoint.new(1, 1 - bottom),
		})
	end
end

local SHADES = { { "shade_20", 0.2 }, { "shade_65", 0.65 }, { "shade_100", 1 }, { "shade_150", 1.5 } }

function fitShade(image)
	local spread, radius = image:GetAttribute("Spread"), image:GetAttribute("Radius") * (image:GetAttribute("IsCircle") and 1 or Kit.roundness)
	local best
	for _, shade in ipairs(SHADES) do
		if not best or math.abs(shade[2] - radius / spread) < math.abs(best[2] - radius / spread) then
			best = shade
		end
	end
	spread = math.clamp(radius / best[2], spread * 0.7, spread * 1.4)
	local corner = 32 + 32 * best[2]
	image.Position, image.Size = UDim2.fromOffset(-spread, -spread), UDim2.new(1, spread * 2, 1, spread * 2)
	image.SliceCenter, image.SliceScale = Rect.new(corner, corner, corner + 8, corner + 8), spread / 32
	image.Image = ""
	Assets.Show(image, best[1])
end

function Kit.Shade(parent, spread, strength, radius)
	local image = New("ImageLabel", { Name = "Shade", ScaleType = Enum.ScaleType.Slice, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 1 - strength, ZIndex = 0 }, parent)
	image:SetAttribute("Spread", spread)
	image:SetAttribute("Radius", radius)
	fitShade(image)
	return image
end

function Kit.Hover(object, hovered)
	object.MouseEnter:Connect(function()
		if not Kit.popup or object:IsDescendantOf(Kit.popup) then
			hovered(true)
		end
	end)
	object.MouseLeave:Connect(function()
		hovered(false)
	end)
end

function Kit.IsPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Kit.IsMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

return Kit
