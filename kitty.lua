--[[
	Kitty Hub | universal key-gated loader
	---------------------------------------
	1. Deploy the license server from kitty/server (see kitty/server/README.md) on HTTPS.
	2. Set CONFIG.AUTH_URL below to that server, e.g. "https://auth.yourdomain.com".
	   Optional: set CONFIG.DISCORD_URL so the key prompt tells buyers where to get a key.
	3. Host this loader.lua anywhere the executor can download it, then run:

		loadstring(game:HttpGet("https://YOUR-HOST/loader.lua"))()

	- If a key is saved (kitty/key.txt) or getgenv().KittyKey is set it is checked automatically.
	- Otherwise a Kitty key prompt appears in-game. A valid key is remembered for next time.
	- The game is auto-detected from game.PlaceId; override with getgenv().KittyGame = "Rivals".
	- In an unmapped place the loader prints guidance and returns a launch function:
		local launch = loadstring(game:HttpGet(".../loader.lua"))()
		launch("Rivals")
	- After any launch, getgenv().KittyLaunch("Arsenal") works too.

	SCRIPT_DELIVERY = "auth" (default): after the key is verified, the script is downloaded from
	<AUTH_URL>/v1/scripts/<file>?ticket=<one-time-ticket>&hwid=<hwid>. The ticket is single-use,
	expires in about two minutes and only works for the licensed game and device, so dist/scripts
	never has to be public and a leaked session token cannot be replayed to pull source.
	SCRIPT_DELIVERY = "public": falls back to CONFIG.BASE_URL (or local readfile), which does not
	protect the script files from being shared directly.
]]

local CONFIG = {
	-- License server base URL, no trailing slash. Must be replaced before selling keys.
	AUTH_URL = "https://e5gu47-ip-1-40-221-169-free.tunnelmole.net",
	-- "auth" = protected download from the license server (recommended).
	-- "public" = download scripts from BASE_URL / local files after the key check.
	SCRIPT_DELIVERY = "auth",
	-- Used only when SCRIPT_DELIVERY = "public".
	BASE_URL = "https://raw.githubusercontent.com/YOUR_GITHUB_USER/YOUR_REPO/main/dist/scripts/",
	-- Local fallback folder used with readfile() when not using protected delivery.
	LOCAL_DIR = "kitty/scripts/",
	-- Set to false only for local development without a license server.
	REQUIRE_KEY = true,
	-- Remember a valid key in the executor workspace.
	SAVE_KEY = true,
	KEY_FILE = "kitty/key.txt",
	-- Shown in the key prompt so buyers know where to get a key.
	DISCORD_URL = "https://discord.gg/YOUR_KITTY_INVITE",
	-- Public URL of this loader (kitty.lua). After a launch the loader queues this same loadstring
	-- with the executor's queue_on_teleport so joining a Rivals sub-place (FFA, 1v1, ...) starts
	-- the script again by itself, with the saved key, no re-injection needed.
	LOADER_URL = "https://raw.githubusercontent.com/vloxsins/kitty-loader/main/kitty.lua",
	-- Show the latest announcement card (with the owner's live Discord avatar) when the script starts.
	NEWS = true,
	NEWS_FILE = "kitty/seen_news.txt",
}

-- Replaced with the base64 PNG of the Kitty key-prompt logo at build time.
local KEY_LOGO_B64 = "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"

-- `places` = root place ids; `universes` = universe ids (game.GameId). Rivals queues you into
-- sub-places (FFA, 1v1, ...) that have different PlaceIds but share the universe, so matching
-- on GameId too is what makes the loader detect the game after "Play" teleports you.
local GAMES = {
	{ key = "Rivals",                   file = "Rivals.lua",                   places = { 17625359962 }, universes = { 6035872082 } },
	{ key = "Arsenal",                  file = "Arsenal.lua",                  places = { 286090429 }, universes = { 111958650 } },
	{ key = "Anime Battle Awakening",   file = "ABA.lua",                      places = { 1458767429, 5411459567 }, universes = { 578392296 } },
	{ key = "Attack on Titan Revolution", file = "Attack on Titan Revolution.lua", places = { 13379208636, 112374853034490 }, universes = { 4658598196 } },
	{ key = "Blade Ball",               file = "Blade Ball.lua",               places = { 13772394625 }, universes = { 4777817887 } },
	{ key = "Bloodlines",               file = "Bloodlines.lua",               places = { 5571328985 }, universes = { 1946714362 } },
	{ key = "Blox Fruits",              file = "Blox Fruits.lua",              places = { 2753915549, 4442272183, 7449423635 }, universes = { 994732206 } },
	{ key = "Chop A Forest",            file = "Chop A Forest.lua",            places = { 103363457515322, 77239332768345 }, universes = { 10767386157 } },
	{ key = "Grand Piece Online",       file = "Grand Piece Online.lua",       places = { 1730877806, 116480749200627 }, universes = { 648454481 } },
	{ key = "King Legacy",              file = "King Legacy.lua",              places = { 4520749081, 15759515082 }, universes = { 1451439645 } },
	{ key = "Murder Mystery 2",         file = "Murder Mystery 2.lua",         places = { 142823291 }, universes = { 66654135 } },
	{ key = "Ride A Pet",               file = "Ride A Pet.lua",               places = { 124216119978534 }, universes = { 10035204815 } },
	{ key = "Sheriff VS Murderer",      file = "Sheriff VS Murderer.lua",      places = { 135856908115931 }, universes = { 7219654364 } },
	{ key = "Shindo Life",              file = "Shindo Life.lua",              places = { 4616652839 }, universes = { 1511883870 } },
	{ key = "Shinobi Origins",          file = "Shinobi Origins.lua",          places = { 134359460940511 }, universes = { 10773435967 } },
	{ key = "STAND OUT",                file = "STAND OUT.lua",                places = { 128828638194450 }, universes = { 8172250815 } },
	{ key = "Steal An Egg",             file = "Steal An Egg.lua",             places = { 107778070777162 }, universes = { 10563114921 } },
	{ key = "Teamfight Tactics",        file = "Teamfight Tactics.lua",        places = { 123429916758048 }, universes = { 8855122904 } },
	{ key = "Vox Seas",                 file = "Vox Seas.lua",                 places = { 104067066727140 }, universes = { 7174773198 } },
}

local chunkArg = ...
local suppliedKey = type(chunkArg) == "string" and chunkArg or nil

local function getEnv()
	if type(getgenv) ~= "function" then
		return nil
	end
	local ok, env = pcall(getgenv)
	if ok and type(env) == "table" then
		return env
	end
	return nil
end

local function trim(value)
	return (string.match(tostring(value or ""), "^%s*(.-)%s*$")) or ""
end

local function normalise(value)
	return string.lower((tostring(value or ""):gsub("[^%w]", "")))
end

local function listGames()
	local names = {}
	for _, gameDef in ipairs(GAMES) do
		names[#names + 1] = gameDef.key
	end
	return table.concat(names, ", ")
end

local function findGame(selector)
	local wanted = normalise(selector)
	if wanted == "" then
		return nil
	end
	for _, gameDef in ipairs(GAMES) do
		if normalise(gameDef.key) == wanted or normalise(gameDef.file) == wanted then
			return gameDef
		end
	end
	return nil
end

local function detectByPlace()
	local placeId = game.PlaceId
	for _, gameDef in ipairs(GAMES) do
		for _, id in ipairs(gameDef.places) do
			if id == placeId then
				return gameDef
			end
		end
	end
	return nil
end

local function detectByUniverse()
	local ok, universeId = pcall(function()
		return game.GameId
	end)
	if not ok or universeId == nil then
		return nil
	end
	for _, gameDef in ipairs(GAMES) do
		for _, id in ipairs(gameDef.universes or {}) do
			if id == universeId then
				return gameDef
			end
		end
	end
	return nil
end

local function detectGame()
	return detectByPlace() or detectByUniverse()
end

local function urlEncode(value)
	return (string.gsub(tostring(value or ""), "[^%w%-_%.~]", function(char)
		return string.format("%%%02X", string.byte(char))
	end))
end

local function formatExpiry(ms)
	local num = tonumber(ms)
	if num == nil or num <= 0 then
		return "Lifetime"
	end
	local ok, text = pcall(function()
		return os.date("!%Y-%m-%d %H:%M UTC", math.floor(num / 1000))
	end)
	if ok and type(text) == "string" then
		return text
	end
	return tostring(num)
end

-- ---------------------------------------------------------------------------
-- HTTP + JSON helpers
-- ---------------------------------------------------------------------------
local function httpService()
	-- HttpService is a Roblox service (userdata), not a Lua table. Gate on presence only;
	-- a `type(svc) == "table"` check here would silently reject every real executor.
	local ok, svc = pcall(function()
		return game:GetService("HttpService")
	end)
	if ok and svc ~= nil then
		return svc
	end
	return nil
end

local function jsonEncode(value)
	local svc = httpService()
	if svc and type(svc.JSONEncode) == "function" then
		local ok, encoded = pcall(function()
			return svc:JSONEncode(value)
		end)
		if ok and type(encoded) == "string" then
			return encoded
		end
	end
	local function escape(text)
		return (string.gsub(tostring(text), "[%c\"\\]", function(char)
			if char == "\"" then
				return "\\\""
			elseif char == "\\" then
				return "\\\\"
			elseif char == "\n" then
				return "\\n"
			elseif char == "\r" then
				return "\\r"
			elseif char == "\t" then
				return "\\t"
			end
			return string.format("\\u%04x", string.byte(char))
		end))
	end
	local parts = {}
	for k, v in pairs(value) do
		local encodedValue
		local kind = type(v)
		if kind == "string" then
			encodedValue = "\"" .. escape(v) .. "\""
		elseif kind == "number" or kind == "boolean" then
			encodedValue = tostring(v)
		else
			encodedValue = "null"
		end
		parts[#parts + 1] = "\"" .. escape(k) .. "\":" .. encodedValue
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function jsonDecode(body)
	-- Some executors auto-decode application/json responses and hand back a table
	-- instead of the raw string; treat both the same.
	if type(body) == "table" then
		return body
	end
	if type(body) ~= "string" or body == "" then
		return nil
	end
	local svc = httpService()
	if svc and type(svc.JSONDecode) == "function" then
		local ok, decoded = pcall(function()
			return svc:JSONDecode(body)
		end)
		if ok and type(decoded) == "table" then
			return decoded
		end
	end
	return nil
end

local function hasRequestTransport()
	if type(request) == "function" or type(http_request) == "function" then
		return true
	end
	if type(syn) == "table" and type(syn.request) == "function" then
		return true
	end
	if type(http) == "table" and type(http.request) == "function" then
		return true
	end
	return false
end

local function doRequest(options)
	if type(request) == "function" then
		return request(options)
	elseif type(http_request) == "function" then
		return http_request(options)
	elseif type(syn) == "table" and type(syn.request) == "function" then
		return syn.request(options)
	elseif type(http) == "table" and type(http.request) == "function" then
		return http.request(options)
	end
	error("no request transport")
end

local function rawGet(url)
	-- GET transports that return the body as a plain string. Potassium exposes httpget/HttpGet
	-- (and game:HttpGet via its backwards-compatible httpget(game, url) form) rather than a
	-- request() table, so try each until one returns a non-empty string.
	if type(httpget) == "function" then
		local ok, body = pcall(httpget, url)
		if ok and type(body) == "string" and body ~= "" then
			return body
		end
	end
	if type(HttpGet) == "function" then
		local ok, body = pcall(HttpGet, url)
		if ok and type(body) == "string" and body ~= "" then
			return body
		end
	end
	if type(game.HttpGet) == "function" then
		local ok, body = pcall(function()
			return game:HttpGet(url)
		end)
		if ok and type(body) == "string" and body ~= "" then
			return body
		end
	end
	return nil
end

local function friendlyError(code, message)
	local known = {
		INVALID_KEY = "Invalid key. Check for typos and try again.",
		EXPIRED = "This key has expired.",
		REVOKED = "This key has been revoked.",
		HWID_MISMATCH = "This key is locked to another device. Ask the seller to reset your HWID.",
		GAME_NOT_ALLOWED = "This key is not enabled for that game.",
		RATE_LIMITED = "Too many attempts. Wait a moment and try again.",
		BAD_REQUEST = "The license server rejected the request.",
		BAD_RESPONSE = "The license server returned an unexpected response.",
	}
	if type(message) == "string" and message ~= "" then
		return message
	end
	if known[code] then
		return known[code]
	end
	return "License check failed (" .. tostring(code or "UNKNOWN") .. ")."
end

local function authConfigured()
	local url = tostring(CONFIG.AUTH_URL or "")
	url = (string.gsub(url, "/+$", ""))
	if url == "" or string.find(url, "YOUR-KITTY-AUTH-HOST", 1, true) or string.find(url, "YOUR_", 1, true) then
		return nil
	end
	return url
end

-- ---------------------------------------------------------------------------
-- Device id + executor name
-- ---------------------------------------------------------------------------
local cachedHwid = nil
local function computeHwid()
	if cachedHwid ~= nil then
		return cachedHwid
	end
	local env = getEnv() or {}
	local function tryFunction(fn)
		if type(fn) ~= "function" then
			return nil
		end
		local ok, value = pcall(fn)
		if ok and value ~= nil then
			local text = trim(value)
			if text ~= "" then
				return text
			end
		end
		return nil
	end
	for _, name in ipairs({ "gethwid", "get_hwid", "getHWID", "GetHWID" }) do
		local value = tryFunction(env[name])
		if value == nil and type(_G) == "table" and _G ~= env then
			value = tryFunction(_G[name])
		end
		if value ~= nil then
			cachedHwid = value
			return value
		end
	end
	local ok, clientId = pcall(function()
		return game:GetService("RbxAnalyticsService"):GetClientId()
	end)
	if ok and clientId ~= nil and trim(clientId) ~= "" then
		cachedHwid = trim(clientId)
		return cachedHwid
	end
	local ok2, userId = pcall(function()
		return game:GetService("Players").LocalPlayer.UserId
	end)
	if ok2 and userId ~= nil then
		cachedHwid = "user-" .. tostring(userId)
		return cachedHwid
	end
	cachedHwid = "unknown-device"
	return cachedHwid
end

local cachedExecutor = nil
local function identifyExecutor()
	if cachedExecutor ~= nil then
		return cachedExecutor
	end
	cachedExecutor = "unknown"
	local fn = identifyexecutor or (getEnv() and getEnv().identifyexecutor)
	if type(fn) == "function" then
		local ok, name, version = pcall(fn)
		if ok and name ~= nil then
			cachedExecutor = trim(name) .. (version ~= nil and (" " .. tostring(version)) or "")
		end
	end
	return cachedExecutor
end

-- ---------------------------------------------------------------------------
-- License validation
-- ---------------------------------------------------------------------------
local function authWithKey(key, gameDef)
	local base = authConfigured()
	if not base then
		return nil, "NO_SERVER", "CONFIG.AUTH_URL is not set. The seller needs to configure the license server in loader.lua."
	end
	local hwid = computeHwid()
	local executor = identifyExecutor()
	local url = base .. "/v1/auth"
	local query = table.concat({
		"key=" .. urlEncode(key),
		"hwid=" .. urlEncode(hwid),
		"game=" .. urlEncode(gameDef.key),
		"executor=" .. urlEncode(executor),
		"placeId=" .. urlEncode(tostring(game.PlaceId or "")),
	}, "&")

	-- Preferred: POST through the executor's request transport. Its response shape varies by
	-- executor, so pull the body from any common key; jsonDecode accepts strings and pre-decoded
	-- tables alike.
	local status = 0
	local data = nil
	if hasRequestTransport() then
		local body = jsonEncode({
			key = key,
			hwid = hwid,
			game = gameDef.key,
			executor = executor,
			placeId = game.PlaceId,
		})
		local ok, response = pcall(doRequest, {
			Url = url,
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
				["Accept"] = "application/json",
			},
			Body = body,
		})
		if ok and type(response) == "table" then
			status = tonumber(response.StatusCode or response.Status or response.status) or 0
			local respBody = response.body or response.Body or response.responseBody or response.text or response.data
			data = jsonDecode(respBody)
			if not data and status >= 200 and status < 300 then
				print(("[kitty] auth HTTP %d: response body type=%s preview=%s"):format(
					status,
					type(respBody),
					type(respBody) == "string" and string.sub(respBody, 1, 90) or "?"
				))
			end
		end
	end

	-- A few executors (Potassium included) expose the raw response body through a GET helper
	-- (httpget/HttpGet) rather than the request library's Body field. Only fall back to GET when the
	-- POST body was not parseable JSON - a parsed error payload (ok:false) already carries the real
	-- error code and must not be re-fetched.
	if not data then
		local getBody = rawGet(url .. "?" .. query)
		if type(getBody) == "string" and string.match(getBody, "^%s*{") then
			status = 200
			data = jsonDecode(getBody)
		end
	end

	if not data then
		if status > 0 then
			return nil, "HTTP_" .. tostring(status), friendlyError("HTTP_" .. tostring(status), "License server error (HTTP " .. tostring(status) .. ").")
		end
		return nil, "NETWORK", friendlyError("NETWORK", "Could not reach the license server. Check your connection and try again.")
	end
	if data.ok ~= true then
		return nil, tostring(data.error or ("HTTP_" .. tostring(status))), data.message
	end
	if type(data.token) ~= "string" or #data.token == 0 then
		return nil, "BAD_RESPONSE", friendlyError("BAD_RESPONSE")
	end
	local session = {
		token = data.token,
		expiresAt = tonumber(data.tokenExpiresAt) or (os.time() * 1000 + 3600000),
		ticket = type(data.ticket) == "string" and data.ticket or nil,
		ticketExpiresAt = tonumber(data.ticketExpiresAt),
		key = type(data.key) == "table" and data.key or {},
		game = data.game or gameDef.key,
		file = data.file or gameDef.file,
		hwid = hwid,
	}
	return session
end

local function loadSavedKey()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then
		return nil
	end
	local ok, exists = pcall(isfile, CONFIG.KEY_FILE)
	if not ok or not exists then
		return nil
	end
	local ok2, body = pcall(readfile, CONFIG.KEY_FILE)
	if ok2 and type(body) == "string" then
		local key = trim(body)
		if key ~= "" then
			return key
		end
	end
	return nil
end

local function saveKey(key)
	if not CONFIG.SAVE_KEY or type(writefile) ~= "function" then
		return
	end
	pcall(function()
		if type(makefolder) == "function" then
			pcall(makefolder, "kitty")
		end
		writefile(CONFIG.KEY_FILE, key)
	end)
end

-- ---------------------------------------------------------------------------
-- In-game key prompt (works in any executor, no inputbox API needed)
-- ---------------------------------------------------------------------------
local decodedLogo = nil
local function keyLogoAsset()
	if decodedLogo ~= nil then
		return decodedLogo or nil
	end
	decodedLogo = false
	if type(getcustomasset) ~= "function" or type(writefile) ~= "function" then
		return nil
	end
	local ok, asset = pcall(function()
		local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		local lookup = {}
		for i = 1, #alphabet do
			lookup[string.byte(alphabet, i)] = i - 1
		end
		local bytes = {}
		local acc, bits = 0, 0
		for i = 1, #KEY_LOGO_B64 do
			local value = lookup[string.byte(KEY_LOGO_B64, i)]
			if value then
				acc = acc * 64 + value
				bits += 6
				if bits >= 8 then
					bits -= 8
					bytes[#bytes + 1] = string.char(bit32.band(bit32.rshift(acc, bits), 255))
					acc = bit32.band(acc, bit32.lshift(1, bits) - 1)
				end
			end
		end
		if type(makefolder) == "function" then
			pcall(makefolder, "kitty")
		end
		writefile("kitty/key-logo.png", table.concat(bytes))
		return getcustomasset("kitty/key-logo.png")
	end)
	if ok and type(asset) == "string" and #asset > 0 then
		decodedLogo = asset
		return asset
	end
	return nil
end

local function promptForKey(gameDef, initialStatus, prefill)
	local player = game:GetService("Players").LocalPlayer
	local parent = nil
	if type(gethui) == "function" then
		local ok, hidden = pcall(gethui)
		if ok and hidden ~= nil then
			parent = hidden
		end
	end
	if parent == nil then
		local ok, coreGui = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok and coreGui ~= nil then
			parent = coreGui
		end
	end
	if parent == nil and player ~= nil then
		local ok, playerGui = pcall(function()
			return player:WaitForChild("PlayerGui", 5)
		end)
		if ok and playerGui ~= nil then
			parent = playerGui
		end
	end
	if parent == nil then
		error("[Kitty] Could not open the key prompt (no UI parent available). Set getgenv().KittyKey = \"KITTY-...\" and run again.", 0)
	end

	local function create(className, properties, parentObject)
		local instance = Instance.new(className)
		for property, value in pairs(properties) do
			instance[property] = value
		end
		instance.Parent = parentObject
		return instance
	end

	local gui = create("ScreenGui", {
		Name = "KittyKeyPrompt",
		ResetOnSpawn = false,
		DisplayOrder = 999999,
	}, parent)

	-- Frosted backdrop: dim + blur the game behind the card, then clear it when the prompt closes.
	create("Frame", {
		Name = "Backdrop",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
	}, gui)
	local blur = nil
	pcall(function()
		blur = Instance.new("BlurEffect")
		blur.Size = 28
		blur.Parent = game:GetService("Lighting")
	end)

	local frame = create("Frame", {
		Name = "Card",
		Size = UDim2.new(0, 380, 0, 330),
		Position = UDim2.new(0.5, -190, 0.5, -165),
		BackgroundColor3 = Color3.fromRGB(10, 10, 12),
		BorderSizePixel = 0,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 18) }, frame)
	create("UIGradient", {
		Rotation = 135,
		Color = ColorSequence.new(
			ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 18, 28)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(10, 10, 12)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 18, 32))
		),
	}, frame)
	create("UIStroke", {
		Color = Color3.fromRGB(236, 72, 153),
		Thickness = 1.5,
		Transparency = 0.35,
	}, frame)

	local asset = keyLogoAsset()
	if asset then
		create("ImageLabel", {
			Name = "Logo",
			Size = UDim2.new(0, 76, 0, 76),
			Position = UDim2.new(0.5, -38, 0, 16),
			BackgroundTransparency = 1,
			Image = asset,
		}, frame)
	end

	create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.new(0, 0, 0, 96),
		BackgroundTransparency = 1,
		Text = "KITTY SPLOIT",
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = Color3.fromRGB(246, 246, 250),
	}, frame)

	create("TextLabel", {
		Name = "Subtitle",
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.new(0, 0, 0, 130),
		BackgroundTransparency = 1,
		Text = "Enter your license key to continue",
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(154, 154, 168),
	}, frame)

	local box = create("TextBox", {
		Name = "KeyBox",
		Size = UDim2.new(0, 316, 0, 42),
		Position = UDim2.new(0, 32, 0, 158),
		BackgroundColor3 = Color3.fromRGB(26, 26, 32),
		BorderSizePixel = 0,
		Text = prefill or "",
		PlaceholderText = "KITTY-XXXX-XXXX-XXXX-XXXX",
		PlaceholderColor3 = Color3.fromRGB(110, 110, 125),
		ClearTextOnFocus = false,
		Font = Enum.Font.Code,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(246, 246, 250),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, frame)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, box)
	create("UIStroke", {
		Color = Color3.fromRGB(36, 36, 44),
		Thickness = 1,
	}, box)

	local button = create("TextButton", {
		Name = "VerifyButton",
		Size = UDim2.new(0, 316, 0, 42),
		Position = UDim2.new(0, 32, 0, 210),
		BackgroundColor3 = Color3.fromRGB(236, 72, 153),
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Text = "Verify Key",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 255, 255),
	}, frame)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, button)

	local status = create("TextLabel", {
		Name = "Status",
		Size = UDim2.new(0, 316, 0, 38),
		Position = UDim2.new(0, 32, 0, 258),
		BackgroundTransparency = 1,
		Text = initialStatus or "",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(255, 86, 96),
		TextWrapped = true,
	}, frame)

	local footerText = ""
	local discord = trim(CONFIG.DISCORD_URL)
	if discord ~= "" and not string.find(discord, "YOUR_", 1, true) then
		footerText = "Need a key? " .. discord
	end
	create("TextLabel", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.new(0, 0, 0, 302),
		BackgroundTransparency = 1,
		Text = footerText,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(120, 120, 136),
	}, frame)

	local done, accepted, resultKey, resultSession = false, false, nil, nil
	local busy = false

	local verify
	verify = function()
		if busy or done then
			return
		end
		local key = trim(box.Text)
		if key == "" then
			status.Text = "Enter a key first."
			status.TextColor3 = Color3.fromRGB(255, 86, 96)
			return
		end
		busy = true
		pcall(function()
			button.Text = "Verifying..."
			button.AutoButtonColor = false
		end)
		task.spawn(function()
			local ok, session, code, message = pcall(authWithKey, key, gameDef)
			if not ok then
				session, code, message = nil, "CLIENT_ERROR", tostring(session)
			end
			if session then
				resultKey = key
				resultSession = session
				accepted = true
				done = true
			else
				status.Text = friendlyError(code, message)
				status.TextColor3 = Color3.fromRGB(255, 86, 96)
				busy = false
				pcall(function()
					button.Text = "Verify Key"
					button.AutoButtonColor = true
				end)
			end
		end)
	end

	button.MouseButton1Click:Connect(verify)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			verify()
		end
	end)

	while not done do
		task.wait(0.05)
	end
	pcall(function()
		gui:Destroy()
	end)
	if blur ~= nil then
		pcall(function()
			blur:Destroy()
		end)
	end
	if not accepted then
		error("[Kitty] Key verification was cancelled.", 0)
	end
	return resultKey, resultSession
end

local function ensureLicense(gameDef)
	if not CONFIG.REQUIRE_KEY then
		return nil
	end
	if not authConfigured() then
		error("[Kitty] The key system is enabled, but CONFIG.AUTH_URL is still a placeholder. Set CONFIG.AUTH_URL in loader.lua to your license server URL, or set CONFIG.REQUIRE_KEY = false for local development.", 0)
	end
	local env = getEnv() or {}
	local candidates, seen = {}, {}
	local function addCandidate(value)
		if type(value) ~= "string" then
			return
		end
		local key = trim(value)
		if key ~= "" and not seen[key] then
			seen[key] = true
			candidates[#candidates + 1] = key
		end
	end
	addCandidate(suppliedKey)
	addCandidate(env.KittyKey)
	local saved = loadSavedKey()
	addCandidate(saved)

	local firstError = nil
	for _, key in ipairs(candidates) do
		local session, code, message = authWithKey(key, gameDef)
		if session then
			saveKey(key)
			return { key = key, session = session }
		end
		if firstError == nil then
			firstError = friendlyError(code, message)
		end
	end

	local prefill = saved or ""
	local chosen, session = promptForKey(gameDef, firstError, prefill)
	saveKey(chosen)
	return { key = chosen, session = session }
end

-- ---------------------------------------------------------------------------
-- Script fetching
-- ---------------------------------------------------------------------------
local function fetchRemote(url)
	-- Prefer the executor's request transport (request / http_request / syn.request / http.request).
	-- Modern executors (e.g. Potassium) expose request() but not a usable game:HttpGet, so a script
	-- download through game:HttpGet would silently fail right after a successful auth POST.
	if hasRequestTransport() then
		local ok, response = pcall(doRequest, {
			Url = url,
			Method = "GET",
			Headers = { ["Accept"] = "text/plain, */*" },
		})
		if ok and type(response) == "table" then
			local body = response.body or response.Body or response.responseBody or response.text or response.data
			local status = tonumber(response.StatusCode or response.Status or response.status)
			if type(body) == "string" and #body > 0 and not string.find(body, "404: Not Found", 1, true) then
				if status == nil or status == 0 or (status >= 200 and status < 300) then
					return body
				end
			end
		end
		-- If the transport errored on this URL (or returned nothing), fall through to the GET helpers.
	end
	local getBody = rawGet(url)
	if type(getBody) == "string" and #getBody > 0 and not string.find(getBody, "404: Not Found", 1, true) then
		return getBody
	end
	return nil
end

local function readLocal(path)
	if type(isfile) ~= "function" or type(readfile) ~= "function" then
		return nil
	end
	local ok, exists = pcall(isfile, path)
	if not ok or not exists then
		return nil
	end
	local ok2, body = pcall(readfile, path)
	if ok2 and type(body) == "string" and #body > 0 then
		return body
	end
	return nil
end

local function getSource(gameDef, license)
	local base = authConfigured()
	if CONFIG.REQUIRE_KEY and CONFIG.SCRIPT_DELIVERY == "auth" then
		if not base then
			return nil, "CONFIG.AUTH_URL is not configured."
		end
		if not license or not license.session or not license.session.ticket then
			return nil, "No script download ticket was issued. Make sure the license server is up to date."
		end
		-- Single-use ticket bound to this device + game. The reusable session token is never sent here.
		local url = base
			.. "/v1/scripts/"
			.. urlEncode(gameDef.file)
			.. "?ticket="
			.. urlEncode(license.session.ticket)
			.. "&hwid="
			.. urlEncode(license.session.hwid or computeHwid())
		local body = fetchRemote(url)
		if body then
			return body, "auth"
		end
		return nil, "The license server did not return " .. gameDef.file .. ". Make sure the server is online and SERVE_SCRIPTS is enabled."
	end
	local url = tostring(CONFIG.BASE_URL or "")
	local remoteConfigured = url ~= ""
		and not string.find(url, "YOUR_GITHUB_USER", 1, true)
		and not string.find(url, "YOUR_REPO", 1, true)
	if remoteConfigured then
		local encoded = (string.gsub(gameDef.file, " ", "%%20"))
		local body = fetchRemote(url .. encoded)
		if body then
			return body, "url"
		end
	end
	for _, path in ipairs({ CONFIG.LOCAL_DIR .. gameDef.file, gameDef.file }) do
		local body = readLocal(path)
		if body then
			return body, "readfile:" .. path
		end
	end
	return nil, "Set CONFIG.BASE_URL or save the scripts under " .. CONFIG.LOCAL_DIR .. " for readfile()."
end

-- ---------------------------------------------------------------------------
-- Auto re-run after teleports + latest announcement card
-- ---------------------------------------------------------------------------
local function spawnTask(fn)
	if type(task) == "table" and type(task.spawn) == "function" then
		task.spawn(fn)
	else
		pcall(fn)
	end
end

local function queueAutoRerun()
	local url = trim(CONFIG.LOADER_URL)
	if url == "" or string.find(url, "__KITTY", 1, true) then
		return false
	end
	local queueFn = nil
	if type(queue_on_teleport) == "function" then
		queueFn = queue_on_teleport
	elseif type(queueonteleport) == "function" then
		queueFn = queueonteleport
	elseif type(syn) == "table" and type(syn.queue_on_teleport) == "function" then
		queueFn = function(code)
			syn.queue_on_teleport(code)
		end
	end
	if not queueFn then
		return false
	end
	local code = ("loadstring(game:HttpGet(%q))()"):format(url)
	return pcall(queueFn, code) == true
end

local function readSeenNews()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then
		return ""
	end
	local ok, exists = pcall(isfile, CONFIG.NEWS_FILE)
	if not ok or not exists then
		return ""
	end
	local ok2, body = pcall(readfile, CONFIG.NEWS_FILE)
	return ok2 and type(body) == "string" and trim(body) or ""
end

local function markSeenNews(id)
	if type(writefile) ~= "function" then
		return
	end
	pcall(writefile, CONFIG.NEWS_FILE, tostring(id or ""))
end

local function rgb(r, g, b)
	return Color3.fromRGB(tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0)
end

local function renderNewsCard(news)
	local latest = news and news.latest
	if type(latest) ~= "table" or type(latest.title) ~= "string" or latest.title == "" then
		return false
	end
	if type(Instance) ~= "table" and type(Instance) ~= "userdata" then
		return false
	end
	local parent = nil
	for _, name in ipairs({ "CoreGui", "PlayerGui" }) do
		local ok, svc = pcall(function()
			return game:GetService(name)
		end)
		if ok and svc ~= nil then
			parent = svc
			break
		end
	end
	local ok = pcall(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "KittySploitNews"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 999
		gui.Parent = parent or game:GetService("CoreGui")

		local card = Instance.new("Frame")
		card.Name = "Card"
		card.AnchorPoint = Vector2.new(1, 0)
		card.Position = UDim2.new(1, -18, 0, 18)
		card.Size = UDim2.new(0, 404, 0, 138)
		card.BackgroundColor3 = rgb(17, 12, 22)
		card.BackgroundTransparency = 0.03
		card.BorderSizePixel = 0
		card.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = rgb(236, 72, 153)
		stroke.Thickness = 1.4
		stroke.Transparency = 0.15
		stroke.Parent = card

		local accent = Instance.new("Frame")
		accent.Size = UDim2.new(1, 0, 0, 3)
		accent.BackgroundColor3 = rgb(255, 255, 255)
		accent.BorderSizePixel = 0
		accent.Parent = card
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(rgb(236, 72, 153), rgb(168, 85, 247))
		grad.Parent = accent

		-- Owner avatar: 16x16 colour grid fetched by the server from the live Discord profile.
		local owner = type(news.owner) == "table" and news.owner or {}
		local grid = type(owner.grid) == "table" and owner.grid or nil
		local avatar = Instance.new("Frame")
		avatar.Name = "Avatar"
		avatar.Position = UDim2.new(0, 16, 0, 20)
		avatar.Size = UDim2.new(0, 56, 0, 56)
		avatar.BackgroundColor3 = rgb(24, 16, 28)
		avatar.BorderSizePixel = 0
		avatar.Parent = card
		local avatarCorner = Instance.new("UICorner")
		avatarCorner.CornerRadius = UDim.new(0, 10)
		avatarCorner.Parent = avatar
		local avatarStroke = Instance.new("UIStroke")
		avatarStroke.Color = rgb(236, 72, 153)
		avatarStroke.Thickness = 1.2
		avatarStroke.Parent = avatar
		if grid then
			local rows = #grid
			local cols = type(grid[1]) == "table" and #grid[1] or 0
			if rows > 0 and cols > 0 then
				local cell = 56 / math.max(rows, cols)
				for ry = 1, rows do
					for cx = 1, cols do
						local pixel = grid[ry] and grid[ry][cx]
						local dot = Instance.new("Frame")
						dot.BorderSizePixel = 0
						dot.Size = UDim2.new(0, cell + 0.5, 0, cell + 0.5)
						dot.Position = UDim2.new(0, (cx - 1) * cell, 0, (ry - 1) * cell)
						dot.BackgroundColor3 = rgb(pixel and pixel[1], pixel and pixel[2], pixel and pixel[3])
						dot.Parent = avatar
					end
				end
			end
		else
			local initial = Instance.new("TextLabel")
			initial.Size = UDim2.new(1, 0, 1, 0)
			initial.BackgroundTransparency = 1
			initial.Text = string.upper(string.sub(tostring(owner.displayName or "K"), 1, 1))
			initial.TextColor3 = rgb(249, 168, 212)
			initial.Font = Enum.Font.GothamBold
			initial.TextSize = 26
			initial.Parent = avatar
		end

		local header = Instance.new("TextLabel")
		header.Position = UDim2.new(0, 84, 0, 16)
		header.Size = UDim2.new(1, -98, 0, 16)
		header.BackgroundTransparency = 1
		header.Font = Enum.Font.GothamBold
		header.TextSize = 11
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.TextColor3 = rgb(244, 114, 182)
		header.Text = "KITTY SPLOIT  •  LATEST ANNOUNCEMENT"
		header.Parent = card

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 84, 0, 34)
		title.Size = UDim2.new(1, -98, 0, 22)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextSize = 17
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = rgb(250, 246, 252)
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.Text = tostring(latest.title)
		title.Parent = card

		local body = Instance.new("TextLabel")
		body.Position = UDim2.new(0, 84, 0, 59)
		body.Size = UDim2.new(1, -100, 0, 66)
		body.BackgroundTransparency = 1
		body.Font = Enum.Font.Gotham
		body.TextSize = 13
		body.TextWrapped = true
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.TextColor3 = rgb(201, 195, 208)
		body.TextTruncate = Enum.TextTruncate.AtEnd
		body.Text = tostring(latest.body or "")
		body.Parent = card

		local byLine = Instance.new("TextLabel")
		byLine.Position = UDim2.new(0, 16, 0, 108)
		byLine.Size = UDim2.new(1, -32, 0, 16)
		byLine.BackgroundTransparency = 1
		byLine.Font = Enum.Font.Gotham
		byLine.TextSize = 11
		byLine.TextXAlignment = Enum.TextXAlignment.Left
		byLine.TextColor3 = rgb(140, 134, 150)
		byLine.Text = (latest.tag and latest.tag ~= "" and (tostring(latest.tag) .. "  ·  ") or "")
			.. "Posted by "
			.. tostring(owner.displayName or "Kitty")
		byLine.Parent = card

		local function dismiss()
			pcall(function()
				gui:Destroy()
			end)
		end
		if type(task) == "table" and type(task.delay) == "function" then
			task.delay(14, dismiss)
		end
	end)
	return ok
end

local function showNews()
	if not CONFIG.NEWS then
		return false
	end
	local base = authConfigured()
	if not base then
		return false
	end
	local body = rawGet(base .. "/v1/news")
	if type(body) ~= "string" or not string.match(body, "^%s*{") then
		return false
	end
	local news = jsonDecode(body)
	if type(news) ~= "table" or news.ok ~= true or type(news.latest) ~= "table" then
		return false
	end
	local seen = readSeenNews()
	local latestId = tostring(news.latest.id or news.latest.createdAt or news.latest.title or "")
	if latestId == "" or seen == latestId then
		return false
	end
	if renderNewsCard(news) then
		markSeenNews(latestId)
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------
-- Entry point
-- ---------------------------------------------------------------------------
local function run(selector)
	local gameDef
	if selector ~= nil and tostring(selector) ~= "" then
		gameDef = findGame(selector)
		if not gameDef then
			error(("[Kitty] Unknown game '%s'. Available: %s"):format(tostring(selector), listGames()), 0)
		end
	else
		gameDef = detectGame()
		if not gameDef then
			error(
				"[Kitty] This place ("
					.. tostring(game.PlaceId)
					.. ", universe "
					.. tostring(game.GameId)
					.. ") is not mapped. Call getgenv().KittyLaunch(\"Rivals\") or set getgenv().KittyGame before loading. Available: "
					.. listGames(),
				0
			)
		end
	end

	local license = ensureLicense(gameDef)
	local env = getEnv()
	if license then
		local session = license.session
		if env then
			env.KittyKey = license.key
			env.KittySession = {
				token = session.token,
				expiresAt = session.expiresAt,
				game = session.game,
				file = session.file,
				plan = session.key and session.key.plan or nil,
				keyExpiresAt = session.key and session.key.expiresAt or nil,
			}
		end
		local plan = session.key and session.key.plan or "Key"
		local keyExpiry = session.key and session.key.expiresAt or nil
		print(("[kitty] key verified (%s, expires: %s)"):format(tostring(plan), formatExpiry(keyExpiry)))
	end

	print(("[kitty] downloading %s ..."):format(gameDef.file))
	local source, via = getSource(gameDef, license)
	if not source then
		error("[Kitty] Could not load " .. gameDef.file .. ". " .. tostring(via or "The script source was unavailable."), 0)
	end
	print(("[kitty] %s loaded (%d bytes) via %s"):format(gameDef.file, #source, tostring(via or "unknown")))

	local chunk, compileError = loadstring(source, "=Kitty/" .. gameDef.key)
	if not chunk then
		error("[Kitty] Failed to compile " .. gameDef.file .. ": " .. tostring(compileError), 0)
	end

	if env then
		env.KittyActiveGame = gameDef.key
		env.KittyLaunch = run
		env.KittySourceVia = via
		env.KittyQueuedTeleport = queueAutoRerun()
	end
	spawnTask(showNews)
	return chunk()
end

local startupEnv = getEnv()
if startupEnv then
	startupEnv.KittyLaunch = run
	if type(startupEnv.KittyGame) == "string" and startupEnv.KittyGame ~= "" then
		return run(startupEnv.KittyGame)
	end
end

local auto = detectGame()
if auto then
	return run(auto.key)
end

print(
	("[Kitty] Place %s is not in the auto-detect map. Call the returned function with a game name, e.g. launch(\"Rivals\"), or set getgenv().KittyGame. Available: %s"):format(
		tostring(game.PlaceId),
		listGames()
	)
)
return run
