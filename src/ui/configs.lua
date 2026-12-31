local Kit = import("ui/kit")
local Share = import("ui/share")

local Configs = {}

local ROW, GAP = 32, 4

local function isShared(flag)
	return not flag:find("^ui_") and not flag:find("_key$")
end

function Configs.Make(ui, options)
	local store = ui.Store
	local tab = not options.Page and ui:Tab({ Name = options.Name or "Configs", Icon = options.Icon or "save" }) or nil
	local left, right = (options.Page or tab:Page()):Columns()
	local profiles, create, active = left:Card("Profiles"), right:Card("New Profile"), right:Card("Active Profile")
	local list = Kit.New("ScrollingFrame", { Name = "Profiles", Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageTransparency = 0.75, ScrollingDirection = Enum.ScrollingDirection.Y }, profiles:Custom(192))
	local loaded, starts, saved = active:KeyValue({ Text = "Loaded" }), active:KeyValue({ Text = "On Start" }), active:KeyValue({ Text = "Saved" })
	local selected, buttons, rows, refresh = nil, nil, {}, nil

	local function drawRows()
		local pal = ui.Theme.pal
		for _, row in ipairs(rows) do
			local isSelected = row.name == selected
			row.surface:Draw(pal, pal.Well, nil, isSelected and 1 or 0)
			Kit.Fill(row.light, pal.RowHover, not isSelected and row.isHovered and 1 or 0)
			Kit.Ink(row.label, isSelected and pal.Text or pal.Secondary)
			Kit.Tint(row.icon, isSelected and pal.Text or pal.Muted)
			Kit.Fill(row.dot, pal.Accent, row.name == store.profile and 1 or 0)
			Kit.Tint(row.auto, pal.Accent, row.name == store.auto and 1 or 0)
			row.more.Visible = isSelected or row.isHovered == true
			Kit.Fill(row.more, pal.RowHover, row.isMoreHovered and 1 or 0)
			for _, point in ipairs(row.points) do
				Kit.Fill(point, row.isMoreHovered and pal.Text or pal.Secondary)
			end
		end
	end
	ui.Theme:Bind(drawRows)

	local function overwrite(name)
		ui.Popups:Ask({ Title = "Overwrite Profile", Text = 'Are you sure you want to overwrite "' .. name .. '" with your current settings?', Confirm = "Overwrite", Icon = "save", Confirmed = function()
			ui:Notify(store:Save(name) and 'Overwrote "' .. name .. '"' or 'Couldn\'t save "' .. name .. '"', "save")
			refresh(name)
		end })
	end

	local function checkName(raw, own)
		local name, problem = store.CheckName(raw)
		for _, other in ipairs(name and store:Profiles() or {}) do
			if other ~= own and other:lower() == name:lower() then
				return nil, "There already is a profile with this name."
			end
		end
		return name, problem
	end

	local actions = {
		rename = function(name)
			ui.Popups:Prompt({ Title = "Rename Profile", Value = name, Placeholder = "Profile name", Confirm = "Rename", Icon = "pencil", Confirmed = function(raw)
				local new, problem = checkName(raw, name)
				if not new or new == name then
					return problem
				elseif not store:Rename(name, new) then
					return "The profile couldn't be renamed."
				end
				refresh(new)
				ui:Notify('Renamed "' .. name .. '" to "' .. new .. '"', "pencil")
				return nil
			end })
		end,
		overwrite = overwrite,
		auto = function(name)
			store:SetAuto(store.auto ~= name and name or nil)
			refresh(name)
			ui:Notify(store.auto and '"' .. name .. '" loads on every start' or "Auto Load is off", "play")
		end,
	}

	local function openActions(name)
		refresh(name)
		local anchor
		for _, row in ipairs(rows) do
			anchor = row.name == name and row.more or anchor
		end
		local choices = {}
		if name:lower() ~= "default" then
			table.insert(choices, { Key = "rename", Text = "Rename", Icon = "pencil" })
		end
		if name ~= store.profile then
			table.insert(choices, { Key = "overwrite", Text = "Overwrite", Icon = "save", Hint = "Saves your current settings into it." })
		end
		table.insert(choices, { Key = "auto", Text = "Auto Load", Icon = "play", Hint = "Loads it when the script starts." })
		ui.Popups:List({ Anchor = anchor, Options = choices, IsChosen = function(key)
			return key == "auto" and store.auto == name
		end, Pick = function(key)
			task.defer(actions[key], name)
		end })
	end

	local function newRow(i, name)
		local surface = Kit.Ringed("TextButton", { Name = name, Position = UDim2.fromOffset(1, (i - 1) * (ROW + GAP) + 1), Size = UDim2.new(1, -6, 0, ROW) }, 9, list)
		local light = Kit.New("Frame", { Name = "Light", Size = UDim2.fromScale(1, 1) }, surface.frame)
		Kit.Corner(light, 8)
		local dot = Kit.New("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(6, 6) }, surface.frame)
		Kit.Corner(dot, 3)
		local more = Kit.New("TextButton", { Name = "More", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 2 }, surface.frame)
		Kit.Corner(more, 7)
		local points = {}
		for index = 1, 3 do
			points[index] = Kit.New("Frame", { Name = "Point", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, (index - 2) * 5), Size = UDim2.fromOffset(3, 3) }, more)
			Kit.Corner(points[index], 2)
		end
		local row = {
			name = name, surface = surface, light = light, dot = dot, more = more, points = points,
			auto = Kit.Picture(surface.frame, "play", { Name = "Auto", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -56, 0.5, 0), Size = UDim2.fromOffset(10, 10) }),
			icon = Kit.Picture(surface.frame, "file-code", { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(14, 14) }),
			label = Kit.Text(surface.frame, { Name = "Label", Text = name, FontFace = Kit.Fonts.Medium, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -98, 1, 0) }),
		}
		Kit.Hover(more, function(isHovered)
			row.isMoreHovered = isHovered
			drawRows()
		end)
		more.Activated:Connect(function()
			openActions(name)
		end)
		Kit.Hover(surface.frame, function(isHovered)
			row.isHovered = isHovered
			drawRows()
		end)
		surface.frame.Activated:Connect(function()
			refresh(name)
		end)
		return row
	end

	function refresh(select)
		local names = store:Profiles()
		selected = select or selected
		if not table.find(names, selected) then
			selected = store.profile
		end
		for _, row in ipairs(rows) do
			row.surface.frame:Destroy()
		end
		rows = {}
		for i, name in ipairs(names) do
			rows[i] = newRow(i, name)
		end
		list.CanvasSize = UDim2.fromOffset(0, #names * (ROW + GAP))
		drawRows()
		loaded.Set(store.profile)
		starts.Set(store.auto or "Last Used")
		saved.Set(tostring(#names))
		if buttons then
			buttons[3].SetEnabled(selected:lower() ~= "default")
		end
	end

	buttons = profiles:Buttons({
		{ Text = "Load", Icon = "folder-open", Kind = "Primary", Clicked = function()
			ui:Notify(store:Load(selected) and 'Loaded "' .. selected .. '"' or 'Couldn\'t load "' .. selected .. '"', "folder-open")
			refresh()
		end },
		{ Text = "Overwrite", Icon = "save", Clicked = function()
			overwrite(selected)
		end },
		{ Text = "Delete", Icon = "trash", Kind = "Danger", Clicked = function()
			local name = selected
			ui.Popups:Ask({ Title = "Delete Profile", Text = 'Are you sure you want to delete "' .. name .. '"?', Confirm = "Delete", Icon = "trash", IsDanger = true, Confirmed = function()
				ui:Notify(store:Delete(name) and 'Deleted "' .. name .. '"' or 'Couldn\'t delete "' .. name .. '"', "trash")
				refresh(store.profile)
			end })
		end },
	})

	local input
	local function add()
		local name, problem = checkName(input.Text)
		if not problem then
			store:SaveNow()
			if store:Save(name) then
				store:SetActive(name)
				input.Text = ""
				refresh(name)
				ui:Notify('Created "' .. name .. '"', "file-plus")
			else
				problem = "The profile couldn't be saved."
			end
		end
		if problem then
			ui.Popups:Hint(input, { Text = problem, Anchor = input })
		end
	end
	input = create:Input({ Placeholder = "Profile name", Entered = add, Changed = function()
		ui.Popups:EndHint(input)
	end })
	create:Buttons({ { Text = "Create", Icon = "file-plus", Kind = "Primary", Clicked = add } })
	function ui.RefreshProfiles()
		refresh()
		ui:Notify((store.auto and "Auto loaded" or "Loaded") .. ' "' .. store.profile .. '"', "folder-open")
	end

	if options.HasShare ~= false then
		local wanted = options.IsShared or isShared
		local function addProfile(base, data)
			local taken, name, number = {}, base, 1
			for _, other in ipairs(store:Profiles()) do
				taken[other:lower()] = true
			end
			while taken[name:lower()] do
				number += 1
				name = base .. " " .. number
			end
			store:SaveNow()
			local isFine = store:Import(name, data, wanted) and store:Load(name)
			refresh(isFine and name or nil)
			ui:Notify(isFine and 'Loaded "' .. name .. '"' or "The profile couldn't be saved.", "folder-open")
		end

		local share = right:Card("Share")
		local code = share:Input({ Placeholder = "Paste a code here" })
		share:Buttons({
			{ Text = "Copy Mine", Icon = "file-code", Kind = "Surface", Clicked = function()
				local text, problem = Share.Encode(ui.options.Name, store:Export(wanted))
				if text and not setclipboard then
					text, problem = nil, "Your executor can't copy."
				elseif text then
					setclipboard(text)
				end
				ui:Notify(text and "Copied. Send the code to anybody." or problem, "file-code")
			end },
			{ Text = "Import", Icon = "file-plus", Kind = "Primary", Clicked = function()
				local data, problem, count = Share.Decode(ui.options.Name, code.Text, wanted)
				if not data then
					ui.Popups:Hint(code, { Text = problem, Anchor = code })
					return
				end
				ui.Popups:Ask({ Title = "Import Config", Text = count .. " settings, as a new profile.", Confirm = "Import", Icon = "file-plus", Confirmed = function()
					code.Text = ""
					addProfile("Imported", data)
				end })
			end },
		})
	end
	return tab
end

return Configs
