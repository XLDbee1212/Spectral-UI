local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local packed = import("packed_assets")

local Assets = {}

local PLACES = 3
local folder, above, own = "Spectral", "", "Spectral"

local numbers = {}
do
	local names = {}
	for name in pairs(packed.Files) do
		table.insert(names, name)
	end
	table.sort(names)
	for index, name in ipairs(names) do
		numbers[name] = index
	end
end

local function getPath(place, name)
	if place == 1 then
		return folder .. "_assets/" .. name:gsub("[^%w]", "_") .. "_" .. packed.Version .. ".png"
	end
	return (place == 2 and above or "") .. own:sub(1, 3) .. "_" .. packed.Version:sub(1, 4) .. "_" .. numbers[name] .. ".png"
end

local loaded = {}
local toAddress = getcustomasset or getsynasset
local problem
local missing = {}

local function note(text)
	if not problem then
		problem = text
		warn("[Spectral] pictures: " .. text)
	end
end

function Assets.GetProblem()
	local count, first = 0, nil
	for name in pairs(missing) do
		count += 1
		first = first and first < name and first or name
	end
	return first and string.format("%d missing, %s: %s", count, first, missing[first]) or problem
end

function Assets.SetFolder(path)
	folder = path
	above, own = path:match("^(.-)([^/]+)$")
end

function Assets.Register(ids)
	for name, id in pairs(ids) do
		loaded[name] = "rbxassetid://" .. id
	end
end

local SAMPLE, DECODED = "iVBORw0KGgoAAAANSUhEUgD/", "\137PNG\r\n\026\n\0\0\0\rIHDR\0\255"
local native

local function findDecoder()
	for _, find in ipairs({
		function() return crypt.base64decode end,
		function() return crypt.base64.decode end,
		function() return base64_decode end,
		function() return base64.decode end,
	}) do
		local ok, result = pcall(function()
			return find()(SAMPLE)
		end)
		if ok and result == DECODED then
			return find()
		end
	end
	return false
end

local function decode(text)
	if native == nil then
		native = findDecoder()
	end
	if native then
		return native(text)
	end
	local alphabet, value = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", {}
	for i = 1, #alphabet do
		value[alphabet:byte(i)] = i - 1
	end
	local out = {}
	for i = 1, #text, 4 do
		local a, b, c, d = text:byte(i, i + 3)
		local n = value[a] * 262144 + value[b] * 4096 + (value[c] or 0) * 64 + (value[d] or 0)
		local bytes = string.char(math.floor(n / 65536), math.floor(n / 256) % 256, n % 256)
		out[#out + 1] = c == 61 and bytes:sub(1, 1) or d == 61 and bytes:sub(1, 2) or bytes
	end
	return table.concat(out)
end

local function makeFolders(path)
	path = path:match("^(.*)/") or ""
	local at = ""
	for part in path:gmatch("[^/]+") do
		at = at == "" and part or at .. "/" .. part
		if not isfolder(at) then
			makefolder(at)
		end
	end
end

local isChecked = false
local lastPlace = 1

local function check(address)
	pcall(function()
		local image = Instance.new("ImageLabel")
		image.Image = address
		ContentProvider:PreloadAsync({ image }, function(_, status)
			if status ~= Enum.AssetFetchStatus.Success then
				note("the game can't show them (" .. tostring(status):match("%a+$") .. ", " .. address:sub(1, 40) .. ")")
			end
		end)
		image:Destroy()
	end)
end

local function load(name)
	local text = packed.Files[name]
	if not text then
		return ""
	elseif not (toAddress and writefile and isfile and isfolder and makefolder) then
		note("the executor can't show own files (" .. (toAddress and "no files" or "no getcustomasset") .. ")")
		return ""
	end
	local size = #text / 4 * 3 - (text:sub(-2) == "==" and 2 or text:sub(-1) == "=" and 1 or 0)
	local why
	local order = { lastPlace }
	for place = 1, PLACES do
		if place ~= lastPlace then
			table.insert(order, place)
		end
	end
	for _, place in ipairs(order) do
		local path = getPath(place, name)
		local function isWhole()
			return isfile(path) and (not readfile or #readfile(path) == size)
		end
		local ok, result = pcall(function()
			if not isWhole() then
				makeFolders(path)
				writefile(path, decode(text))
				if not isWhole() then
					note("a file of " .. size .. " bytes comes back with " .. (isfile(path) and #readfile(path) or "none"))
				end
			end
			local address = toAddress(path)
			if type(address) ~= "string" or address == "" then
				error("no address for a file", 0)
			end
			return address
		end)
		if ok then
			packed.Files[name], missing[name], lastPlace = nil, nil, place
			if not isChecked then
				isChecked = true
				task.spawn(check, result)
			end
			return result
		end
		result = tostring(result)
		why = not why and result or why:find(result, 1, true) and why or why .. " / " .. result
	end
	if not next(missing) then
		warn("[Spectral] pictures: " .. name .. ": " .. why)
	end
	missing[name] = why
	return ""
end

local PAUSES = { 2, 8 }
local tries = {}

local function canTry(name)
	return not tries[name] or os.clock() >= tries[name].at
end

local waiting, isBusy = {}, false

local function loadWaiting()
	while #waiting > 0 do
		RunService.RenderStepped:Wait()
		local first
		for index, entry in ipairs(waiting) do
			if canTry(entry.name) then
				first = first or index
				if entry.image:IsDescendantOf(game) then
					first = index
					break
				end
			end
		end
		if first then
			local name = waiting[first].name
			local picture = Assets.Get(name)
			if picture ~= "" or not tries[name] or tries[name].count > #PAUSES then
				for index = #waiting, 1, -1 do
					local entry = waiting[index]
					if entry.name == name then
						if entry.image.Image == "" then
							entry.image.Image = picture
						end
						table.remove(waiting, index)
					end
				end
			end
		else
			task.wait(0.5)
		end
	end
	isBusy = false
end

function Assets.Show(image, picture)
	if type(picture) ~= "string" or loaded[picture] or not packed.Files[picture] then
		image.Image = Assets.Get(picture)
		return
	end
	table.insert(waiting, { image = image, name = picture })
	if not isBusy then
		isBusy = true
		task.spawn(loadWaiting)
	end
end

function Assets.DropOld()
	if not (listfiles and isfolder and delfile and delfolder) then
		return
	end
	local function list(at)
		return isfolder(at) and listfiles(at) or {}
	end
	local function clean(paths, start, version, kept)
		for _, path in ipairs(paths) do
			local name = path:match("([^/\\]+)$")
			local found = name and name:match("^" .. start .. version .. "%.png$")
			if found and found ~= kept then
				pcall(delfile, path)
			end
		end
	end
	local LONG, SHORT = "_(" .. ("%x"):rep(10) .. ")", "_(" .. ("%x"):rep(4) .. ")_%d+"
	local name, short, now = own:gsub("%W", "%%%0"), own:sub(1, 3):gsub("%W", "%%%0"), packed.Version:sub(1, 4)
	local upper = above == "" and {} or list(above:sub(1, -2))
	clean(list(folder .. "_assets"), ".*", LONG, packed.Version)
	clean(upper, name .. "_.*", LONG, nil)
	clean(upper, short, SHORT, now)
	pcall(function()
		clean(listfiles(""), short, SHORT, now)
	end)
	local before = folder .. "/assets"
	for _, path in ipairs(list(before)) do
		local name = path:match("([^/\\]+)$")
		if name and #name == 10 and name:match("^%x+$") and isfolder(path) then
			pcall(delfolder, path)
		end
	end
	if isfolder(before) and #listfiles(before) == 0 then
		pcall(delfolder, before)
	end
end

function Assets.Get(picture)
	if type(picture) == "number" then
		return "rbxassetid://" .. picture
	end
	if not picture then
		return ""
	end
	if picture:sub(1, 3) == "rbx" then
		return picture
	end
	if not loaded[picture] then
		if not packed.Files[picture] then
			loaded[picture] = ""
		elseif canTry(picture) then
			local address = load(picture)
			if address ~= "" then
				loaded[picture] = address
			else
				local count = (tries[picture] and tries[picture].count or 0) + 1
				tries[picture] = { count = count, at = os.clock() + (PAUSES[count] or math.huge) }
			end
		end
	end
	return loaded[picture] or ""
end

return Assets
