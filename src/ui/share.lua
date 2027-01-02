local HttpService = game:GetService("HttpService")

local Share = {}

local MOST_TEXT, MOST_DATA = 20000, 100000

local function getCoder()
	local ok, coder = pcall(function()
		local service = game:GetService("EncodingService")
		assert(service.CompressBuffer and service.DecompressBuffer and service.Base64Encode and service.Base64Decode)
		return service
	end)
	return ok and coder or nil
end

local function getWord(name)
	local word = name:gsub("%W", ""):upper()
	return word ~= "" and word or "SPECTRAL"
end

function Share.Encode(name, data)
	local coder = getCoder()
	if not coder then
		return nil, "Your Roblox can't make a code."
	end
	local ok, code = pcall(function()
		local packed = coder:CompressBuffer(buffer.fromstring(HttpService:JSONEncode(data)), Enum.CompressionAlgorithm.Zstd, 19)
		return buffer.tostring(coder:Base64Encode(packed))
	end)
	if not ok then
		return nil, "Couldn't make the code."
	end
	return getWord(name) .. "1:" .. code
end

function Share.Decode(name, text, isShared)
	text = tostring(text):gsub("[%s`]", "")
	local word = getWord(name)
	if text == "" then
		return nil, "Paste a code first."
	elseif #text > MOST_TEXT then
		return nil, "That's not a code for this script."
	end
	local version, code = text:match(word .. "(%d+):([%w%+/=]+)")
	if not version then
		return nil, "That's not a code for this script."
	elseif version ~= "1" then
		return nil, "This code is from a newer version."
	end
	local coder = getCoder()
	if not coder then
		return nil, "Your Roblox can't read a code."
	end
	local ok, data = pcall(function()
		local packed = coder:Base64Decode(buffer.fromstring(code))
		assert(coder:GetDecompressedBufferSize(packed, Enum.CompressionAlgorithm.Zstd) <= MOST_DATA)
		return HttpService:JSONDecode(buffer.tostring(coder:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)))
	end)
	if not ok or type(data) ~= "table" then
		return nil, "Part of the code is missing."
	end
	local clean, count = {}, 0
	for flag, value in pairs(data) do
		if type(flag) == "string" and isShared(flag) then
			clean[flag] = value
			count += flag:sub(1, 1) ~= "_" and 1 or 0
		end
	end
	if count == 0 then
		return nil, "This code has no settings in it."
	end
	return clean, nil, count
end

return Share
