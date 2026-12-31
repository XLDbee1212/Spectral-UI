local HttpService = game:GetService("HttpService")

local Store = {}
Store.__index = Store

local VERSION = 1
local SAVE_DELAY = 0.6

local canSave = (writefile and readfile and isfile and isfolder and makefolder and listfiles and delfile) ~= nil

function Store.new(folder)
	return setmetatable({ folder = folder, profiles = folder .. "/profiles", active = folder .. "/active_profile.txt", autoFile = folder .. "/auto_profile.txt", values = {}, defaults = {}, kinds = {}, transient = {}, listeners = {}, watchers = {}, profile = "default", saveId = 0 }, Store)
end

local function copy(value)
	return type(value) == "table" and table.clone(value) or value
end

function Store:Define(flag, default, check, transient)
	assert(self.defaults[flag] == nil, "flag used twice: " .. flag)
	self.defaults[flag] = copy(default)
	self.values[flag] = copy(default)
	self.kinds[flag] = check
	self.transient[flag] = transient or nil
end

function Store:Get(flag)
	return self.values[flag]
end

local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in pairs(a) do
		if b[key] ~= value then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Store:Set(flag, value, isLoading, isOneOfMany)
	if same(self.values[flag], value) then
		return
	end
	self.values[flag] = copy(value)
	for _, listener in ipairs(self.listeners[flag] or {}) do
		listener(self.values[flag], isLoading)
	end
	if not isOneOfMany then
		self:TellWatchers(flag)
	end
	if not isLoading and not self.transient[flag] then
		self:SaveSoon()
	end
end

function Store:OnChange(flag, listener)
	self.listeners[flag] = self.listeners[flag] or {}
	table.insert(self.listeners[flag], listener)
end

function Store:Watch(watcher)
	table.insert(self.watchers, watcher)
end

function Store:TellWatchers(flag)
	for _, watcher in ipairs(self.watchers) do
		watcher(flag)
	end
end

local function try(what, action)
	local ok, result = pcall(action)
	if not ok then
		warn("[Spectral] " .. what .. ": " .. tostring(result))
		return nil, tostring(result)
	end
	return result
end

function Store:Path(name)
	return self.profiles .. "/" .. name .. ".json"
end

function Store.CheckName(raw)
	local name = raw:match("^%s*(.-)%s*$")
	if name == "" then
		return nil, "Enter a profile name."
	elseif #name > 32 then
		return nil, "Name must be 32 characters or fewer."
	elseif name:find("[^%w_%- ]") then
		return nil, "Use letters, numbers, underscores, hyphens, or spaces."
	end
	local upper = name:upper()
	if upper == "CON" or upper == "PRN" or upper == "AUX" or upper == "NUL" or upper:match("^COM%d$") or upper:match("^LPT%d$") then
		return nil, "Reserved Windows device name."
	end
	return name
end

function Store:Profiles()
	local names, seen = {}, {}
	if canSave and isfolder(self.profiles) then
		for _, file in ipairs(try("profiles", function()
			return listfiles(self.profiles)
		end) or {}) do
			local name = file:match("([^/\\]+)%.json$")
			if name and not seen[name:lower()] then
				seen[name:lower()] = true
				table.insert(names, name)
			end
		end
	end
	if not seen["default"] then
		table.insert(names, "default")
	end
	table.sort(names, function(a, b)
		if (a:lower() == "default") ~= (b:lower() == "default") then
			return a:lower() == "default"
		end
		return a:lower() < b:lower()
	end)
	return names
end

local function toFile(value)
	if typeof(value) == "Color3" then
		return "#" .. value:ToHex()
	elseif type(value) == "table" then
		local list = {}
		for key in pairs(value) do
			table.insert(list, key)
		end
		table.sort(list)
		return list
	end
	return value
end

local function fromFile(raw, default)
	if typeof(default) == "Color3" then
		local ok, color = pcall(Color3.fromHex, raw)
		return ok and color or nil
	elseif type(default) == "table" then
		if type(raw) ~= "table" then
			return nil
		end
		local set = {}
		for _, key in ipairs(raw) do
			if type(key) == "string" then
				set[key] = true
			end
		end
		return set
	end
	return type(raw) == type(default) and raw or nil
end

function Store:Save(name)
	if not canSave then
		return false
	end
	local out = { _version = VERSION }
	for flag, value in pairs(self.values) do
		if not self.transient[flag] and not same(value, self.defaults[flag]) then
			out[flag] = toFile(value)
		end
	end
	return try("save", function()
		writefile(self:Path(name), HttpService:JSONEncode(out))
		return true
	end) == true
end

function Store:Export(isWanted)
	local out = {}
	for flag, value in pairs(self.values) do
		if not self.transient[flag] and isWanted(flag) and not same(value, self.defaults[flag]) then
			out[flag] = toFile(value)
		end
	end
	return out
end

function Store:Import(name, data, isWanted)
	if not canSave then
		return false
	end
	local out = self:Export(function(flag)
		return not isWanted(flag)
	end)
	for flag, value in pairs(data) do
		if self.defaults[flag] ~= nil and not self.transient[flag] and isWanted(flag) and fromFile(value, self.defaults[flag]) ~= nil then
			out[flag] = value
		end
	end
	out._version = VERSION
	return try("import", function()
		writefile(self:Path(name), HttpService:JSONEncode(out))
		return true
	end) == true
end

function Store:SaveSoon()
	self.saveId += 1
	self.isPending = true
	local id = self.saveId
	task.delay(SAVE_DELAY, function()
		if id == self.saveId then
			self.isPending = false
			self:Save(self.profile)
		end
	end)
end

function Store:SaveNow()
	self.saveId += 1
	self.isPending = false
	return self:Save(self.profile)
end

function Store:SetActive(name)
	self.profile = name
	if canSave then
		try("active profile", function()
			writefile(self.active, name)
		end)
	end
end

function Store:SetAuto(name)
	self.auto = name
	if canSave then
		try("auto profile", function()
			if name then
				writefile(self.autoFile, name)
			elseif isfile(self.autoFile) then
				delfile(self.autoFile)
			end
		end)
	end
end

function Store:Rename(name, new)
	if not canSave or name:lower() == "default" then
		return false
	end
	if name == self.profile and self.isPending then
		self:SaveNow()
	end
	local isDone = try("rename", function()
		local text = readfile(self:Path(name))
		if name:lower() == new:lower() then
			delfile(self:Path(name))
		end
		writefile(self:Path(new), text)
		assert(readfile(self:Path(new)) == text, "the new file is not complete")
		if name:lower() ~= new:lower() then
			delfile(self:Path(name))
		end
		return true
	end) == true
	if isDone and name == self.profile then
		self:SetActive(new)
	end
	if isDone and name == self.auto then
		self:SetAuto(new)
	end
	return isDone
end

function Store:Load(name)
	if self.isPending then
		self:SaveNow()
	end
	local data = {}
	if canSave and isfile(self:Path(name)) then
		data = try("load", function()
			return HttpService:JSONDecode(readfile(self:Path(name)))
		end)
		if type(data) ~= "table" then
			return false
		end
	elseif name ~= "default" then
		return false
	end
	for flag, default in pairs(self.defaults) do
		if not self.transient[flag] then
			local value = nil
			if data[flag] ~= nil then
				value = fromFile(data[flag], default)
			end
			if value ~= nil and self.kinds[flag] then
				value = self.kinds[flag](value)
			end
			if value == nil then
				value = default
			end
			self:Set(flag, value, true, true)
		end
	end
	self:TellWatchers()
	self:SetActive(name)
	return true
end

function Store:Start()
	if canSave then
		try("folders", function()
			for _, folder in ipairs({ self.folder, self.profiles }) do
				if not isfolder(folder) then
					makefolder(folder)
				end
			end
		end)
	end
	local name = "default"
	if canSave and isfile(self.active) then
		name = Store.CheckName(try("active profile", function()
			return readfile(self.active)
		end) or "") or "default"
	end
	if canSave and isfile(self.autoFile) then
		local auto = Store.CheckName(try("auto profile", function()
			return readfile(self.autoFile)
		end) or "")
		if auto and (auto == "default" or isfile(self:Path(auto))) then
			self.auto, name = auto, auto
		end
	end
	if not self:Load(name) then
		self:Load("default")
	end
	if canSave and not isfile(self:Path(self.profile)) then
		self:Save(self.profile)
		self:SetActive(self.profile)
	end
end

function Store:Delete(name)
	if name:lower() == "default" or not canSave then
		return false
	end
	if name == self.profile then
		self.saveId += 1
		self.isPending = false
		self:Load("default")
	end
	if name == self.auto then
		self:SetAuto(nil)
	end
	return try("delete", function()
		delfile(self:Path(name))
		return true
	end) == true
end

return Store
