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
	AUTH_URL = "https://2qyypv-ip-1-40-221-169-free.tunnelmole.net",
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
