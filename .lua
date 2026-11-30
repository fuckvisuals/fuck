--[[
	.lua — Liquid Glass Menu
	Тип: LocalScript (StarterPlayerScripts) или запуск через экзекутор

	Ctrl      — открыть / закрыть меню
	C         — WalkSpeed вкл / выкл
	T         — быстрая строка перевода (пишешь по-русски -> в чат уходит английский)

	Вкладки: Главная · Переводчик · Claude · Браузер · Настройки

	Про сеть:
	  • Переводчик, Claude и браузер ходят в интернет. Клиент Roblox сам так не умеет,
	    поэтому используется функция request / http_request (если она есть в среде).
	  • В своей игре: положи AEROUZ_Server.lua в ServerScriptService и включи
	    Game Settings > Security > Allow HTTP Requests — тогда перевод и Claude работают через сервер.
	  • Браузер работает только через request (сервер-прокси для произвольных сайтов не делаем намеренно).
]]

if _G.AEROUZ_CLEANUP then
	pcall(_G.AEROUZ_CLEANUP)
end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TextChatService = game:GetService("TextChatService")
local RepStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Stats = game:GetService("Stats")

local LP = Players.LocalPlayer

--------------------------------------------------------------------
-- НАСТРОЙКИ
--------------------------------------------------------------------
local CONFIG = {
	MenuKeys = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl },
	WalkKey = Enum.KeyCode.C,
	QuickKey = Enum.KeyCode.T,

	WalkMin = 16,
	WalkMax = 120,
	FovMin = 40,
	FovMax = 120,
	Smoothness = 8,

	MyLang = "ru",
	ChatLang = "en",
	FeedLifetime = 14,
	FeedMax = 5,
	MaxLen = 300,

	ClaudeModels = { Sonnet = "claude-sonnet-5-5", Haiku = "claude-haiku-5-5" },
	ClaudeSystem = "Ты — Claude, ассистент внутри игрового меню Roblox. Отвечай кратко, по делу и на языке пользователя. Не используй markdown-разметку.",
}

local cfg = {
	walkOn = false,
	walkSpeed = 40,
	fovOn = false,
	fov = 90,

	soundOn = true,
	soundTheme = "Glass",
	volume = 60,

	hudOn = true,
	toastsOn = true,
	friendsOnly = false,

	glassAnim = true,
	cursorFx = true,
	blur = 14,

	trOn = true,
	trIncoming = true,

	apiKey = "",
	claudeModel = CONFIG.ClaudeModels.Sonnet,

	recent = {},
}
local DEFAULTS = {}
for k, v in pairs(cfg) do
	DEFAULTS[k] = v
end

-- сохранение (нужны writefile/readfile; без них просто работает в рамках сессии)
local DIR, FILE = "AEROUZ", "AEROUZ/config.json"
local HAS_FS = (writefile and readfile and isfile and makefolder and isfolder) and true or false

if HAS_FS then
	pcall(function()
		if isfile(FILE) then
			local d = HttpService:JSONDecode(readfile(FILE))
			if type(d) == "table" then
				for k, v in pairs(DEFAULTS) do
					if type(d[k]) == type(v) then
						cfg[k] = d[k]
					end
				end
			end
		end
	end)
end

local saveTok = 0
local function save()
	if not HAS_FS then
		return
	end
	saveTok += 1
	local t = saveTok
	task.delay(0.8, function()
		if t ~= saveTok then
			return
		end
		pcall(function()
			if not isfolder(DIR) then
				makefolder(DIR)
			end
			writefile(FILE, HttpService:JSONEncode(cfg))
		end)
	end)
end

--------------------------------------------------------------------
-- УТИЛИТЫ
--------------------------------------------------------------------
local conns = {}
local function on(sig, fn)
	local c = sig:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do
		i[k] = v
	end
	i.Parent = parent
	return i
end

local function corner(p, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r) }, p)
end

local function tween(o, t, props, style, dir)
	local tw = TS:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(52, 199, 89)
local RED = Color3.fromRGB(255, 69, 58)
local YELLOW = Color3.fromRGB(255, 204, 0)
local GRAY = Color3.fromRGB(120, 120, 128)
local BLUE = Color3.fromRGB(10, 132, 255)

--------------------------------------------------------------------
-- ЗВУКОВАЯ ТЕМА (встроенные звуки Roblox, при желании замени на свои rbxassetid)
--------------------------------------------------------------------
local SOUND_FILES = {
	click = "rbxasset://sounds/button.wav",
	sw = "rbxasset://sounds/switch.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
	snap = "rbxasset://sounds/snap.mp3",
}
-- { файл, скорость (высота тона), громкость }
local THEMES = {
	Glass = {
		open = { "click", 1.4, 0.55 },
		close = { "click", 1.0, 0.45 },
		on = { "sw", 1.35, 0.7 },
		off = { "sw", 0.8, 0.7 },
		tap = { "click", 1.7, 0.4 },
		toast = { "ping", 1.1, 0.5 },
	},
	Soft = {
		open = { "click", 1.1, 0.25 },
		close = { "click", 0.9, 0.2 },
		on = { "sw", 1.1, 0.3 },
		off = { "sw", 0.7, 0.3 },
		tap = { "click", 1.3, 0.2 },
		toast = { "ping", 0.9, 0.25 },
	},
	Retro = {
		open = { "snap", 1.0, 0.5 },
		close = { "snap", 0.7, 0.5 },
		on = { "ping", 1.6, 0.5 },
		off = { "ping", 0.8, 0.5 },
		tap = { "snap", 1.5, 0.35 },
		toast = { "ping", 1.3, 0.5 },
	},
}
local THEME_ORDER = { "Glass", "Soft", "Retro" }

local function play(kind)
	if not cfg.soundOn then
		return
	end
	local th = THEMES[cfg.soundTheme] or THEMES.Glass
	local def = th[kind]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = SOUND_FILES[def[1]]
	s.PlaybackSpeed = def[2]
	s.Volume = def[3] * (cfg.volume / 100)
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2)
end

--------------------------------------------------------------------
-- ROOT GUI
--------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = ".lua",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 999,
}, nil)
if not pcall(function()
	gui.Parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
end) or not gui.Parent then
	gui.Parent = LP:WaitForChild("PlayerGui")
end

local blur = new("BlurEffect", { Name = "AEROUZ_Blur", Size = 0 }, Lighting)

-- «Стекло»: фон-градиент в дочернем Frame + светящаяся рамка на родителе
local function glass(parent, radius, transparency)
	corner(parent, radius)
	local bg = new("Frame", {
		Name = "Glass",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(24, 28, 48),
		BackgroundTransparency = transparency or 0.3,
		BorderSizePixel = 0,
		ZIndex = 0,
	}, parent)
	corner(bg, radius)
	local fill = new("UIGradient", {
		Rotation = 55,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 160, 190)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 65, 90)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 0.55),
		}),
	}, bg)
	local stroke = new("UIStroke", {
		Thickness = 1.4,
		Color = WHITE,
		Transparency = 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
	local rim = new("UIGradient", {
		Rotation = 45,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.35, 0.8),
			NumberSequenceKeypoint.new(0.7, 0.85),
			NumberSequenceKeypoint.new(1, 0.15),
		}),
	}, stroke)
	return bg, fill, rim
end

--------------------------------------------------------------------
-- HUD: FPS и пинг
--------------------------------------------------------------------
local hud = new("CanvasGroup", {
	Name = "HUD",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(176, 32),
	BackgroundTransparency = 1,
	Visible = cfg.hudOn,
}, gui)
glass(hud, 16, 0.3)
local hudDot = new("Frame", {
	Position = UDim2.fromOffset(13, 12),
	Size = UDim2.fromOffset(8, 8),
	BackgroundColor3 = GREEN,
	BorderSizePixel = 0,
}, hud)
corner(hudDot, 4)
local hudLabel = new("TextLabel", {
	Position = UDim2.fromOffset(28, 0),
	Size = UDim2.new(1, -36, 1, 0),
	BackgroundTransparency = 1,
	Text = "-- FPS · -- ms",
	TextColor3 = WHITE,
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
}, hud)

local function getPing()
	local ok, v = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and v then
		return math.floor(v + 0.5)
	end
	return math.floor(LP:GetNetworkPing() * 2000)
end

local function setStats(fps, ping)
	hudLabel.Text = ("%d FPS · %d ms"):format(fps, ping)
	local worst = (fps < 30 or ping > 250) and RED or ((fps < 50 or ping > 120) and YELLOW or GREEN)
	hudDot.BackgroundColor3 = worst
end

--------------------------------------------------------------------
-- ТОСТЫ в стиле iOS
--------------------------------------------------------------------
local toastBox = new("Frame", {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 50),
	Size = UDim2.fromOffset(330, 400),
	BackgroundTransparency = 1,
}, gui)
new("UIListLayout", {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, toastBox)

local toastN = 0
local function toast(title, text, icon, userId)
	toastN += 1

	local alive = {}
	for _, c in ipairs(toastBox:GetChildren()) do
		if c:IsA("Frame") then
			alive[#alive + 1] = c
		end
	end
	table.sort(alive, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #alive >= 4 do
		table.remove(alive, 1):Destroy()
	end

	local wrap = new("Frame", {
		LayoutOrder = toastN,
		Size = UDim2.fromOffset(330, 64),
		BackgroundTransparency = 1,
	}, toastBox)
	local card = new("CanvasGroup", {
		Position = UDim2.fromOffset(0, -90),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
	}, wrap)
	glass(card, 22, 0.22)

	local img = new("ImageLabel", {
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.85,
		Image = "",
		BorderSizePixel = 0,
	}, card)
	corner(img, 20)
	local emoji = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = icon or "🔔",
		TextSize = 22,
		Font = Enum.Font.GothamMedium,
		TextColor3 = WHITE,
	}, img)
	if userId then
		task.spawn(function()
			local ok, content = pcall(
				Players.GetUserThumbnailAsync,
				Players,
				userId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
			if ok and content and img.Parent then
				img.Image = content
				emoji.Visible = false
			end
		end)
	end

	new("TextLabel", {
		Position = UDim2.fromOffset(64, 10),
		Size = UDim2.new(1, -76, 0, 20),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	new("TextLabel", {
		Position = UDim2.fromOffset(64, 31),
		Size = UDim2.new(1, -76, 0, 20),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = WHITE,
		TextTransparency = 0.25,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)

	play("toast")
	tween(card, 0.45, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Enum.EasingStyle.Back)
	task.delay(4, function()
		if card.Parent then
			tween(card, 0.35, { Position = UDim2.fromOffset(0, -90), GroupTransparency = 1 })
			task.wait(0.4)
			wrap:Destroy()
		end
	end)
end

--------------------------------------------------------------------
-- СЕТЬ: request, перевод, чат
--------------------------------------------------------------------
local httpRequest = (syn and syn.request) or http_request or request or (http and http.request)

local function parseTranslate(body)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not ok or type(data) ~= "table" or type(data[1]) ~= "table" then
		return nil
	end
	local out = {}
	for _, seg in ipairs(data[1]) do
		if type(seg) == "table" and type(seg[1]) == "string" then
			out[#out + 1] = seg[1]
		end
	end
	if #out == 0 then
		return nil
	end
	return table.concat(out), (type(data[3]) == "string" and data[3] or nil)
end

local trCache = {}
-- возвращает: перевод, определённый язык оригинала
local function translate(text, from, to)
	text = text:sub(1, CONFIG.MaxLen)
	local key = from .. ">" .. to .. ":" .. text
	local hit = trCache[key]
	if hit then
		return hit[1], hit[2]
	end

	local tr, lang
	if httpRequest then
		local url = ("https://translate.googleapis.com/translate_a/single?client=gtx&sl=%s&tl=%s&dt=t&q=%s"):format(
			from,
			to,
			HttpService:UrlEncode(text)
		)
		local ok, res = pcall(httpRequest, { Url = url, Method = "GET" })
		if ok and type(res) == "table" and res.Body and res.Success ~= false then
			tr, lang = parseTranslate(res.Body)
		end
	end
	if not tr then
		local rf = RepStorage:FindFirstChild("ChatTranslate")
		if rf and rf:IsA("RemoteFunction") then
			local ok, res = pcall(rf.InvokeServer, rf, text, from, to)
			if ok and type(res) == "table" and type(res[1]) == "string" then
				tr, lang = res[1], res[2]
			end
		end
	end
	if tr then
		trCache[key] = { tr, lang }
	end
	return tr, lang
end

local function sendChat(text)
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			pcall(function()
				general:SendAsync(text)
			end)
			return true
		end
	else
		local ev = RepStorage:FindFirstChild("DefaultChatSystemChatEvents")
		local say = ev and ev:FindFirstChild("SayMessageRequest")
		if say then
			say:FireServer(text, "All")
			return true
		end
	end
	return false
end

--------------------------------------------------------------------
-- СЕТЬ: Claude
--------------------------------------------------------------------
local function claudeRequest(msgs)
	if httpRequest and cfg.apiKey ~= "" then
		local ok, res = pcall(httpRequest, {
			Url = "https://api.anthropic.com/v1/messages",
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
				["x-api-key"] = cfg.apiKey,
				["anthropic-version"] = "2023-06-01",
			},
			Body = HttpService:JSONEncode({
				model = cfg.claudeModel,
				max_tokens = 700,
				system = CONFIG.ClaudeSystem,
				messages = msgs,
			}),
		})
		if not ok or type(res) ~= "table" then
			return nil, "запрос не удался"
		end
		local dok, data = pcall(HttpService.JSONDecode, HttpService, res.Body or "")
		if not dok or type(data) ~= "table" then
			return nil, "неверный ответ (HTTP " .. tostring(res.StatusCode) .. ")"
		end
		if data.type == "error" or data.error then
			return nil, (data.error and data.error.message) or "ошибка API"
		end
		local parts = {}
		for _, b in ipairs(data.content or {}) do
			if b.type == "text" then
				parts[#parts + 1] = b.text
			end
		end
		return table.concat(parts)
	end

	local rf = RepStorage:FindFirstChild("ClaudeAsk")
	if rf and rf:IsA("RemoteFunction") then
		local ok, res = pcall(rf.InvokeServer, rf, msgs, cfg.claudeModel)
		if ok and type(res) == "table" then
			if res.ok then
				return res.text
			end
			return nil, res.err or "ошибка"
		end
		return nil, "сервер не ответил"
	end

	if httpRequest then
		return nil, "вставь API-ключ Anthropic выше"
	end
	return nil, "нужен request (с API-ключом) или серверный скрипт AEROUZ_Server.lua"
end

--------------------------------------------------------------------
-- СЕТЬ: браузер (HTML -> читаемый текст)
--------------------------------------------------------------------
local ENT = {
	amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " ",
	laquo = "«", raquo = "»", mdash = "—", ndash = "–", hellip = "…", copy = "©",
}
local BLOCK = {
	p = true, br = true, div = true, li = true, tr = true, ul = true, ol = true, table = true,
	h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true, section = true,
	article = true, header = true, footer = true, hr = true, pre = true, blockquote = true,
}

local function decodeEntities(s)
	s = s:gsub("&#[xX](%x+);", function(h)
		local ok, c = pcall(utf8.char, tonumber(h, 16))
		return ok and c or ""
	end)
	s = s:gsub("&#(%d+);", function(d)
		local ok, c = pcall(utf8.char, tonumber(d))
		return ok and c or ""
	end)
	s = s:gsub("&(%a+);", function(n)
		return ENT[n:lower()] or ""
	end)
	return s
end

local function urlDecode(s)
	return (s:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end))
end

local function cutTag(s, tag)
	local lower = s:lower()
	local out, pos = {}, 1
	while true do
		local a = lower:find("<" .. tag, pos, true)
		if not a then
			break
		end
		local nx = lower:sub(a + #tag + 1, a + #tag + 1)
		if not nx:match("[%s>/]") then
			out[#out + 1] = s:sub(pos, a)
			pos = a + 1
		else
			out[#out + 1] = s:sub(pos, a - 1)
			local b, e = lower:find("</" .. tag .. ">", a, true)
			if b then
				pos = e + 1
			else
				out[#out + 1] = s:sub(a)
				pos = #s + 1
				break
			end
		end
	end
	out[#out + 1] = s:sub(pos)
	return table.concat(out)
end

local function stripTags(s)
	s = s:gsub("<[^>]*>", "")
	s = decodeEntities(s)
	s = s:gsub("%s+", " ")
	return trim(s)
end

local function resolveUrl(base, href)
	href = trim(decodeEntities(href))
	if href == "" or href:sub(1, 1) == "#" or href:match("^[jJ]avascript:") or href:match("^[mM]ailto:") then
		return nil
	end
	local url
	if href:match("^https?://") then
		url = href
	elseif href:sub(1, 2) == "//" then
		url = "https:" .. href
	elseif href:sub(1, 1) == "/" then
		local origin = base:match("^(https?://[^/]+)")
		url = origin and (origin .. href)
	else
		local dir = base:match("^(.*/)")
		if not dir or #dir < 9 then
			dir = base .. "/"
		end
		url = dir .. href
	end
	if not url then
		return nil
	end
	local real = url:match("uddg=([^&]+)") -- редирект DuckDuckGo
	if real then
		url = urlDecode(real)
	end
	return url
end

-- возвращает: заголовок, текст (RichText), список ссылок
local function htmlToView(html, base)
	local title = html:match("<[tT][iI][tT][lL][eE][^>]*>(.-)</[tT][iI][tT][lL][eE]>")
	title = title and stripTags(title) or ""

	html = html:gsub("<!%-%-.-%-%->", "")
	for _, tag in ipairs({ "script", "style", "noscript", "svg", "head", "template" }) do
		html = cutTag(html, tag)
	end

	local links = {}
	html = html:gsub("<[aA]%s([^>]*)>(.-)</[aA]>", function(attrs, inner)
		local href = attrs:match('[hH][rR][eE][fF]%s*=%s*"([^"]*)"') or attrs:match("[hH][rR][eE][fF]%s*=%s*'([^']*)'")
		local text = stripTags(inner)
		if not href or text == "" then
			return text
		end
		local url = resolveUrl(base, href)
		if not url or #links >= 80 then
			return text
		end
		links[#links + 1] = { url = url, text = text }
		return "\1" .. #links .. "\2" .. text .. "\3"
	end)

	html = html:gsub("<(/?)(%a[%w]*)[^>]*>", function(_, name)
		if BLOCK[name:lower()] then
			return "\n"
		end
		return ""
	end)
	html = decodeEntities(html)
	html = html:gsub("[ \t\r\f]+", " ")
	html = html:gsub(" ?\n ?", "\n")
	html = html:gsub("\n\n\n+", "\n\n")
	html = trim(html)

	local n = utf8.len(html)
	if n and n > 9000 then
		html = html:sub(1, utf8.offset(html, 9001) - 1) .. "…"
	end

	html = html:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	html = html:gsub("\1(%d+)\2(.-)\3", function(i, t)
		return '<font color="#4DA3FF">' .. t .. " [" .. i .. "]</font>"
	end)
	html = html:gsub("[\1\2\3]", "")

	return title, html, links
end

local function fetchPage(url)
	if not httpRequest then
		return nil, "Браузеру нужна функция request (экзекутор)"
	end
	local ok, res = pcall(httpRequest, {
		Url = url,
		Method = "GET",
		Headers = {
			["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36",
			["Accept-Language"] = "ru,en;q=0.8",
		},
	})
	if not ok or type(res) ~= "table" or not res.Body then
		return nil, "не удалось загрузить страницу"
	end
	if res.StatusCode and res.StatusCode >= 400 then
		return nil, "HTTP " .. tostring(res.StatusCode)
	end
	local body = res.Body
	if not utf8.len(body) then
		body = body:gsub("[\128-\255]", "")
	end
	return body
end

--------------------------------------------------------------------
-- UI-КОМПОНЕНТЫ
--------------------------------------------------------------------
local function pill(parent, text, size, pos, cb)
	local b = new("TextButton", {
		Position = pos,
		Size = size,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.84,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		BorderSizePixel = 0,
	}, parent)
	corner(b, 16)
	new("UIStroke", { Thickness = 1, Color = WHITE, Transparency = 0.8 }, b)
	on(b.MouseEnter, function()
		tween(b, 0.2, { BackgroundTransparency = 0.72 })
	end)
	on(b.MouseLeave, function()
		tween(b, 0.2, { BackgroundTransparency = 0.84 })
	end)
	on(b.Activated, function()
		play("tap")
		if cb then
			cb()
		end
	end)
	return b
end

local function makeToggle(parent, initial, cb)
	local on_ = initial
	local pressed = false
	local track = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(51, 31),
		BackgroundColor3 = on_ and GREEN or GRAY,
		BackgroundTransparency = on_ and 0.1 or 0.45,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
	}, parent)
	corner(track, 16)
	local knob = new("Frame", {
		Position = UDim2.fromOffset(on_ and 22 or 2, 2),
		Size = UDim2.fromOffset(27, 27),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, track)
	corner(knob, 14)
	new("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Transparency = 0.85 }, knob)

	local function render()
		local w = pressed and 33 or 27
		local x = on_ and (51 - w - 2) or 2
		tween(knob, 0.3, { Size = UDim2.fromOffset(w, 27), Position = UDim2.fromOffset(x, 2) }, Enum.EasingStyle.Back)
		tween(track, 0.25, {
			BackgroundColor3 = on_ and GREEN or GRAY,
			BackgroundTransparency = on_ and 0.1 or 0.45,
		}, Enum.EasingStyle.Quad)
	end

	local api = {}
	function api.Get()
		return on_
	end
	function api.Set(v, silent)
		on_ = v
		render()
		if not silent then
			play(v and "on" or "off")
			if cb then
				cb(v)
			end
		end
	end
	function api.Toggle()
		api.Set(not on_)
	end

	on(track.MouseButton1Down, function()
		pressed = true
		render()
	end)
	on(track.MouseButton1Up, function()
		pressed = false
		render()
	end)
	on(track.MouseLeave, function()
		if pressed then
			pressed = false
			render()
		end
	end)
	on(track.Activated, api.Toggle)
	return api
end

local function makeSlider(parent, sy, min, max, initial, fmt, cb)
	fmt = fmt or tostring
	local holder = new("Frame", {
		Position = UDim2.fromOffset(14, sy),
		Size = UDim2.new(1, -74, 0, 24),
		BackgroundTransparency = 1,
	}, parent)
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
	}, holder)
	corner(bar, 3)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BLUE,
		BorderSizePixel = 0,
	}, bar)
	corner(fill, 3)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, holder)
	corner(knob, 10)
	new("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Transparency = 0.85 }, knob)
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, sy),
		Size = UDim2.fromOffset(48, 24),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = WHITE,
		TextTransparency = 0.15,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, parent)

	local function setValue(v)
		v = math.clamp(math.floor(v + 0.5), min, max)
		local a = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		label.Text = fmt(v)
		return v
	end
	setValue(initial)

	local dragging = false
	local function fromX(x)
		local a = math.clamp((x - holder.AbsolutePosition.X) / holder.AbsoluteSize.X, 0, 1)
		local v = setValue(min + (max - min) * a)
		if cb then
			cb(v)
		end
	end
	on(holder.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			tween(knob, 0.15, { Size = UDim2.fromOffset(24, 24) })
			fromX(i.Position.X)
		end
	end)
	on(UIS.InputChanged, function(i)
		if
			dragging
			and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch)
		then
			fromX(i.Position.X)
		end
	end)
	on(UIS.InputEnded, function(i)
		if
			dragging
			and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch)
		then
			dragging = false
			tween(knob, 0.2, { Size = UDim2.fromOffset(20, 20) })
		end
	end)
	return { Set = setValue }
end

-- строка меню: заголовок + (переключатель | кнопка) + (слайдер)
local function makeRow(parent, o)
	local hasTop = (o.toggle ~= nil) or (o.button ~= nil)
	local h = hasTop and (o.slider and 92 or 52) or 70
	local row = new("Frame", {
		Name = o.title,
		LayoutOrder = o.order or 0,
		Size = UDim2.new(1, 0, 0, h),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 18)
	new("UIStroke", { Thickness = 1, Color = WHITE, Transparency = 0.86 }, row)

	local ty = hasTop and (o.desc and 8 or 16) or 10
	new("TextLabel", {
		Position = UDim2.fromOffset(14, ty),
		Size = UDim2.new(1, -130, 0, 20),
		BackgroundTransparency = 1,
		Text = o.title,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	if o.desc then
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 28),
			Size = UDim2.new(1, -130, 0, 16),
			BackgroundTransparency = 1,
			Text = o.desc,
			TextColor3 = WHITE,
			TextTransparency = 0.5,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
	end

	local api = {}
	if o.toggle then
		api.toggle = makeToggle(row, o.toggle.init, o.toggle.cb)
	end
	if o.button then
		local b = pill(row, o.button.text, UDim2.fromOffset(110, 32), UDim2.new(1, -122, 0, 10), o.button.cb)
		api.button = {
			SetText = function(t)
				b.Text = t
			end,
		}
	end
	if o.slider then
		local s = o.slider
		api.slider = makeSlider(row, hasTop and 56 or 38, s.min, s.max, s.init, s.fmt, s.cb)
	end
	return api, row
end

local function section(parent, text, order)
	return new("TextLabel", {
		LayoutOrder = order or 0,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = string.upper(text),
		TextColor3 = WHITE,
		TextTransparency = 0.5,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

--------------------------------------------------------------------
-- ПОЛЕ ПЕРЕВОДА (общее для вкладки и быстрой строки)
--------------------------------------------------------------------
local function buildTrInput(parent, y, opts)
	opts = opts or {}
	local bg = new("Frame", {
		Position = UDim2.new(0, 0, 0, y),
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
	}, parent)
	corner(bg, 14)
	new("UIStroke", { Thickness = 1, Color = WHITE, Transparency = 0.8 }, bg)
	local box = new("TextBox", {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = "Пиши по-русски…",
		PlaceholderColor3 = Color3.fromRGB(200, 200, 215),
		TextColor3 = WHITE,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
	}, bg)
	local pv = new("TextLabel", {
		Position = UDim2.new(0, 6, 0, y + 48),
		Size = UDim2.new(1, -12, 0, 34),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = WHITE,
		TextTransparency = 0.25,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, parent)

	local tok = 0
	on(box:GetPropertyChangedSignal("Text"), function()
		tok += 1
		local my = tok
		local text = trim(box.Text)
		if text == "" then
			pv.Text = ""
			return
		end
		if not cfg.trOn then
			pv.Text = "Переводчик выключен"
			return
		end
		pv.Text = "…"
		task.delay(0.5, function()
			if my ~= tok then
				return
			end
			local tr = translate(text, CONFIG.MyLang, CONFIG.ChatLang)
			if my ~= tok then
				return
			end
			pv.Text = tr and ("EN: " .. tr) or "Не удалось перевести (нужен request или серверный скрипт)"
		end)
	end)

	local busy = false
	local function send()
		local text = trim(box.Text)
		if text == "" or busy then
			return
		end
		if not cfg.trOn then
			pv.Text = "Переводчик выключен"
			return
		end
		busy = true
		task.spawn(function()
			local tr = translate(text, CONFIG.MyLang, CONFIG.ChatLang)
			if tr and sendChat(tr) then
				box.Text = ""
				pv.Text = ""
				if opts.onSent then
					opts.onSent()
				end
			else
				pv.Text = tr and "Не удалось отправить в чат" or "Не удалось перевести (нужен request или серверный скрипт)"
				if opts.refocus then
					box:CaptureFocus()
				end
			end
			busy = false
		end)
	end
	on(box.FocusLost, function(enter)
		if enter then
			send()
		elseif opts.onCancel then
			opts.onCancel()
		end
	end)
	return { box = box, pv = pv, send = send }
end

--------------------------------------------------------------------
-- ГЛАВНОЕ ОКНО
--------------------------------------------------------------------
local FULL = UDim2.fromOffset(640, 420)
local PILL = UDim2.fromOffset(240, 52)

local win = new("CanvasGroup", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = FULL,
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Visible = false,
}, gui)
local _, winFill, winRim = glass(win, 30, 0.22)
local winScale = new("UIScale", { Scale = 0.9 }, win)

-- блик (двигается за курсором) и «живая» полоса света
local gloss = new("Frame", {
	Size = UDim2.new(1.2, 0, 0, 150),
	Position = UDim2.new(-0.1, 0, 0, -30),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.9,
	BorderSizePixel = 0,
	ZIndex = 1,
}, win)
new("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, gloss)
local shine = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(-0.3, 0.5),
	Size = UDim2.new(0.3, 0, 2, 0),
	Rotation = 18,
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	ZIndex = 1,
}, win)
new("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.92),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, shine)

-- шапка
local header = new("Frame", {
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, win)
new("TextLabel", {
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.new(1, -100, 1, 0),
	BackgroundTransparency = 1,
	Text = ".lua",
	TextColor3 = WHITE,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local state = { open = false, compact = false }
local setOpen, setCompact

local function dotBtn(color, text, x, cb)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, x, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.1,
		Text = text,
		TextColor3 = Color3.fromRGB(50, 50, 50),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, header)
	corner(b, 12)
	on(b.Activated, cb)
	return b
end
dotBtn(Color3.fromRGB(255, 189, 46), "–", -44, function()
	setCompact(not state.compact)
end)
dotBtn(Color3.fromRGB(255, 95, 86), "×", -14, function()
	setOpen(false)
end)

local body = new("Frame", {
	Position = UDim2.fromOffset(0, 52),
	Size = UDim2.new(1, 0, 1, -52),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, win)

local sidebar = new("Frame", {
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(0, 132, 1, -12),
	BackgroundTransparency = 1,
}, body)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)

local content = new("Frame", {
	Position = UDim2.fromOffset(156, 0),
	Size = UDim2.new(1, -168, 1, -12),
	BackgroundTransparency = 1,
}, body)

local pages, tabBtns = {}, {}
local items, recent = {}, {}
local goTab

local TABS = {
	{ id = "home", name = "Главная", icon = "🏠" },
	{ id = "tr", name = "Переводчик", icon = "🌍" },
	{ id = "ai", name = "Claude", icon = "✨" },
	{ id = "web", name = "Браузер", icon = "🧭" },
	{ id = "set", name = "Настройки", icon = "⚙️" },
}
for i, t in ipairs(TABS) do
	local b = new("TextButton", {
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.94,
		AutoButtonColor = false,
		Text = "  " .. t.icon .. "  " .. t.name,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		BorderSizePixel = 0,
	}, sidebar)
	corner(b, 14)
	tabBtns[t.id] = b
	on(b.Activated, function()
		play("tap")
		goTab(t.id)
	end)
end

local function listPage(name)
	local sf = new("ScrollingFrame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = WHITE,
		ScrollBarImageTransparency = 0.6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, sf)
	pages[name] = sf
	return sf
end
local function framePage(name)
	local f = new("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, content)
	pages[name] = f
	return f
end

goTab = function(id)
	for tid, b in pairs(tabBtns) do
		tween(b, 0.25, { BackgroundTransparency = tid == id and 0.72 or 0.94 })
	end
	for pid, pg in pairs(pages) do
		pg.Visible = pid == id
	end
end

--------------------------------------------------------------------
-- «НЕДАВНИЕ»
--------------------------------------------------------------------
local recentBox, emptyLabel
local chipsById = {}

local function chipText(id)
	local it = items[id]
	return it.label .. "  ·  " .. it.text()
end

local function rebuildRecent()
	for _, c in ipairs(recentBox:GetChildren()) do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	chipsById = {}
	local any = false
	for _, id in ipairs(recent) do
		local it = items[id]
		if it then
			any = true
			local chip = new("TextButton", {
				Name = id,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(0, 32),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = WHITE,
				BackgroundTransparency = 0.86,
				Text = chipText(id),
				TextColor3 = WHITE,
				Font = Enum.Font.GothamMedium,
				TextSize = 13,
				BorderSizePixel = 0,
			}, recentBox)
			corner(chip, 16)
			new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, chip)
			chip.Activated:Connect(function()
				play("tap")
				if it.act then
					it.act()
				else
					goTab(it.tab)
				end
			end)
			chipsById[id] = chip
		end
	end
	emptyLabel.Visible = not any
end

local function touch(id)
	if recent[1] ~= id then
		local i = table.find(recent, id)
		if i then
			table.remove(recent, i)
		end
		table.insert(recent, 1, id)
		while #recent > 5 do
			table.remove(recent)
		end
		cfg.recent = recent
		rebuildRecent()
	else
		for cid, chip in pairs(chipsById) do
			chip.Text = chipText(cid)
		end
	end
	save()
end

for _, id in ipairs(cfg.recent) do
	if type(id) == "string" then
		recent[#recent + 1] = id
	end
end

--------------------------------------------------------------------
-- ВКЛАДКА: ГЛАВНАЯ
--------------------------------------------------------------------
local home = listPage("home")
section(home, "Движение", 1)

local walkRow = makeRow(home, {
	order = 2,
	title = "WalkSpeed",
	desc = "Плавный разгон · клавиша C",
	toggle = {
		init = cfg.walkOn,
		cb = function(v)
			cfg.walkOn = v
			touch("walk")
		end,
	},
	slider = {
		min = CONFIG.WalkMin,
		max = CONFIG.WalkMax,
		init = cfg.walkSpeed,
		cb = function(v)
			cfg.walkSpeed = v
			touch("walk")
		end,
	},
})
items.walk = {
	label = "WalkSpeed",
	tab = "home",
	text = function()
		return cfg.walkOn and tostring(cfg.walkSpeed) or "выкл"
	end,
	act = function()
		walkRow.toggle.Toggle()
	end,
}

local fovRow = makeRow(home, {
	order = 3,
	title = "FOV",
	desc = "Плавное изменение угла обзора",
	toggle = {
		init = cfg.fovOn,
		cb = function(v)
			cfg.fovOn = v
			touch("fov")
		end,
	},
	slider = {
		min = CONFIG.FovMin,
		max = CONFIG.FovMax,
		init = cfg.fov,
		cb = function(v)
			cfg.fov = v
			touch("fov")
		end,
	},
})
items.fov = {
	label = "FOV",
	tab = "home",
	text = function()
		return cfg.fovOn and tostring(cfg.fov) or "выкл"
	end,
	act = function()
		fovRow.toggle.Toggle()
	end,
}

section(home, "Недавние", 4)
emptyLabel = new("TextLabel", {
	LayoutOrder = 5,
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Text = "Пока пусто — измени любую настройку",
	TextColor3 = WHITE,
	TextTransparency = 0.5,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
}, home)
recentBox = new("Frame", {
	LayoutOrder = 6,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, home)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Wraps = true,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, recentBox)

--------------------------------------------------------------------
-- ВКЛАДКА: ПЕРЕВОДЧИК
--------------------------------------------------------------------
local trPage = listPage("tr")

local trRow = makeRow(trPage, {
	order = 1,
	title = "Переводчик чата",
	desc = "Выкл — отключает весь перевод",
	toggle = {
		init = cfg.trOn,
		cb = function(v)
			cfg.trOn = v
			touch("tr")
		end,
	},
})
items.tr = {
	label = "Переводчик",
	tab = "tr",
	text = function()
		return cfg.trOn and "вкл" or "выкл"
	end,
	act = function()
		trRow.toggle.Toggle()
	end,
}

local trInRow = makeRow(trPage, {
	order = 2,
	title = "Переводить чат на русский",
	desc = "Сообщения других — лентой справа",
	toggle = {
		init = cfg.trIncoming,
		cb = function(v)
			cfg.trIncoming = v
			touch("trin")
		end,
	},
})
items.trin = {
	label = "Входящий перевод",
	tab = "tr",
	text = function()
		return cfg.trIncoming and "вкл" or "выкл"
	end,
	act = function()
		trInRow.toggle.Toggle()
	end,
}

new("TextLabel", {
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundTransparency = 1,
	Text = "Быстрая строка: клавиша T — пишешь по-русски, Enter — в чат уходит английский.",
	TextColor3 = WHITE,
	TextTransparency = 0.4,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
}, trPage)

local trGroup = new("Frame", {
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, 140),
	BackgroundTransparency = 1,
}, trPage)
buildTrInput(trGroup, 0, {})
pill(trGroup, "Перевести и отправить", UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 92), function()
	-- Enter уже обрабатывается в поле; кнопка вызывает ту же отправку
	local box = trGroup:FindFirstChildWhichIsA("TextBox", true)
	if box then
		box:ReleaseFocus(true)
	end
end).BackgroundColor3 = BLUE

--------------------------------------------------------------------
-- ВКЛАДКА: CLAUDE
--------------------------------------------------------------------
local ai = framePage("ai")

local keyBg = new("Frame", {
	Size = UDim2.new(1, -176, 0, 36),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
}, ai)
corner(keyBg, 14)
local keyBox = new("TextBox", {
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -24, 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	PlaceholderText = "API-ключ Anthropic (sk-ant-…)",
	PlaceholderColor3 = Color3.fromRGB(200, 200, 215),
	TextColor3 = WHITE,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
}, keyBg)

local aiStatus = new("TextLabel", {
	Position = UDim2.fromOffset(6, 40),
	Size = UDim2.new(1, -12, 0, 16),
	BackgroundTransparency = 1,
	Text = "",
	TextColor3 = WHITE,
	TextTransparency = 0.45,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
}, ai)

local function refreshAiStatus()
	if httpRequest and cfg.apiKey ~= "" then
		aiStatus.Text = "Режим: прямой запрос · ключ задан ✓"
	elseif RepStorage:FindFirstChild("ClaudeAsk") then
		aiStatus.Text = "Режим: через сервер игры"
	elseif httpRequest then
		aiStatus.Text = "Вставь API-ключ и нажми Enter"
	else
		aiStatus.Text = "Нужен request (с ключом) или серверный скрипт AEROUZ_Server.lua"
	end
end
refreshAiStatus()

on(keyBox.FocusLost, function(enter)
	local k = trim(keyBox.Text)
	if k ~= "" then
		cfg.apiKey = k
		keyBox.Text = ""
		save()
		refreshAiStatus()
	end
end)

local modelBtns = {}
local function refreshModels()
	for name, b in pairs(modelBtns) do
		local sel = cfg.claudeModel == CONFIG.ClaudeModels[name]
		tween(b, 0.2, { BackgroundTransparency = sel and 0.55 or 0.86 })
	end
end
do
	local x = 0
	for _, name in ipairs({ "Sonnet", "Haiku" }) do
		local b = pill(ai, name, UDim2.fromOffset(78, 36), UDim2.new(1, -164 + x, 0, 0), function()
			cfg.claudeModel = CONFIG.ClaudeModels[name]
			save()
			refreshModels()
		end)
		modelBtns[name] = b
		x += 84
	end
	refreshModels()
end

local chat = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 62),
	Size = UDim2.new(1, 0, 1, -62 - 50),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = WHITE,
	ScrollBarImageTransparency = 0.6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
}, ai)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, chat)
new("UIPadding", { PaddingRight = UDim.new(0, 6) }, chat)

local bubbleN = 0
local function addBubble(role, text)
	bubbleN += 1
	local mine = role == "user"
	local row = new("Frame", {
		LayoutOrder = bubbleN,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, chat)
	local b = new("Frame", {
		AnchorPoint = Vector2.new(mine and 1 or 0, 0),
		Position = UDim2.new(mine and 1 or 0, 0, 0, 0),
		Size = UDim2.new(0.86, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = mine and BLUE or WHITE,
		BackgroundTransparency = mine and 0.15 or 0.88,
		BorderSizePixel = 0,
	}, row)
	corner(b, 16)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, b)
	local l = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = WHITE,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, b)
	task.delay(0.05, function()
		chat.CanvasPosition = Vector2.new(0, 100000)
	end)
	return l
end

local aiInBg = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.new(1, -52, 0, 42),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
}, ai)
corner(aiInBg, 16)
local aiBox = new("TextBox", {
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -24, 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	PlaceholderText = "Спроси Claude…",
	PlaceholderColor3 = Color3.fromRGB(200, 200, 215),
	TextColor3 = WHITE,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
}, aiInBg)

local history, aiBusy = {}, false
local function askClaude()
	local text = trim(aiBox.Text)
	if text == "" or aiBusy then
		return
	end
	aiBusy = true
	aiBox.Text = ""
	addBubble("user", text)
	history[#history + 1] = { role = "user", content = text }
	while #history > 12 do
		table.remove(history, 1)
	end
	local out = addBubble("assistant", "…")
	task.spawn(function()
		local reply, err = claudeRequest(history)
		if reply and reply ~= "" then
			out.Text = reply
			history[#history + 1] = { role = "assistant", content = reply }
		else
			out.Text = "⚠ " .. tostring(err or "пустой ответ")
			table.remove(history)
		end
		aiBusy = false
		task.delay(0.05, function()
			chat.CanvasPosition = Vector2.new(0, 100000)
		end)
	end)
end
on(aiBox.FocusLost, function(enter)
	if enter then
		askClaude()
	end
end)
local aiSend = pill(ai, "↑", UDim2.fromOffset(42, 42), UDim2.new(1, -42, 1, -42), askClaude)
aiSend.BackgroundColor3 = BLUE
aiSend.BackgroundTransparency = 0.1
aiSend.TextSize = 20

addBubble("assistant", "Привет! Я Claude. Спроси что угодно — не выходя из игры.")

--------------------------------------------------------------------
-- ВКЛАДКА: БРАУЗЕР (лёгкий, текстовый)
--------------------------------------------------------------------
local web = framePage("web")
local webBack, webLoad
local hist, loadTok = {}, 0

local urlBg = new("Frame", {
	Position = UDim2.fromOffset(44, 0),
	Size = UDim2.new(1, -44 - 84, 0, 36),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
}, web)
corner(urlBg, 14)
local urlBox = new("TextBox", {
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -24, 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	PlaceholderText = "Адрес или поисковый запрос",
	PlaceholderColor3 = Color3.fromRGB(200, 200, 215),
	TextColor3 = WHITE,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	TextTruncate = Enum.TextTruncate.AtEnd,
}, urlBg)

local webStatus = new("TextLabel", {
	Position = UDim2.fromOffset(6, 40),
	Size = UDim2.new(1, -12, 0, 16),
	BackgroundTransparency = 1,
	Text = "Лёгкий браузер: текст и ссылки (сайты на JS не поддерживаются)",
	TextColor3 = WHITE,
	TextTransparency = 0.45,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
}, web)

local webScroll = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 62),
	Size = UDim2.new(1, 0, 1, -62),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = WHITE,
	ScrollBarImageTransparency = 0.6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
}, web)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, webScroll)
new("UIPadding", { PaddingRight = UDim.new(0, 8) }, webScroll)

local function toUrl(q)
	q = trim(q)
	if q == "" then
		return nil
	end
	if q:match("^https?://") then
		return q
	end
	if not q:find(" ") and q:find("%.") then
		return "https://" .. q
	end
	return "https://html.duckduckgo.com/html/?q=" .. HttpService:UrlEncode(q)
end

local function renderPage(url, html)
	for _, c in ipairs(webScroll:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	local title, text, links = htmlToView(html, url)
	local order = 0
	if title ~= "" then
		order += 1
		new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = title,
			TextColor3 = WHITE,
			Font = Enum.Font.GothamBold,
			TextSize = 18,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, webScroll)
	end
	order += 1
	new("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = text ~= "" and text or "(на странице нет читаемого текста)",
		RichText = true,
		TextColor3 = WHITE,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, webScroll)

	if #links > 0 then
		order += 1
		section(webScroll, "Ссылки", order)
		for i, l in ipairs(links) do
			order += 1
			local label = i .. ". " .. l.text
			if #label > 80 then
				label = label:sub(1, 78) .. "…"
			end
			local b = new("TextButton", {
				LayoutOrder = order,
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = WHITE,
				BackgroundTransparency = 0.92,
				AutoButtonColor = false,
				Text = "  " .. label,
				TextColor3 = Color3.fromRGB(77, 163, 255),
				Font = Enum.Font.Gotham,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BorderSizePixel = 0,
			}, webScroll)
			corner(b, 10)
			b.Activated:Connect(function()
				play("tap")
				webLoad(l.url, true)
			end)
		end
	end
	webScroll.CanvasPosition = Vector2.zero
end

webLoad = function(url, push)
	loadTok += 1
	local tok = loadTok
	webStatus.Text = "Загрузка…"
	task.spawn(function()
		local html, err = fetchPage(url)
		if tok ~= loadTok then
			return
		end
		if not html then
			webStatus.Text = "⚠ " .. tostring(err)
			return
		end
		local ok = pcall(renderPage, url, html)
		if not ok then
			webStatus.Text = "⚠ не удалось отобразить страницу"
			return
		end
		if push then
			hist[#hist + 1] = url
		end
		urlBox.Text = url
		webStatus.Text = url
	end)
end

webBack = pill(web, "‹", UDim2.fromOffset(36, 36), UDim2.fromOffset(0, 0), function()
	if #hist > 1 then
		table.remove(hist)
		webLoad(hist[#hist], false)
	end
end)
webBack.TextSize = 20
pill(web, "Go", UDim2.fromOffset(76, 36), UDim2.new(1, -76, 0, 0), function()
	local u = toUrl(urlBox.Text)
	if u then
		webLoad(u, true)
	end
end)
on(urlBox.FocusLost, function(enter)
	if enter then
		local u = toUrl(urlBox.Text)
		if u then
			webLoad(u, true)
		end
	end
end)

--------------------------------------------------------------------
-- ВКЛАДКА: НАСТРОЙКИ
--------------------------------------------------------------------
local set = listPage("set")
local ord = 0
local function nextOrd()
	ord += 1
	return ord
end

local function toggleItem(id, label, key, desc, after)
	local r
	r = makeRow(set, {
		order = nextOrd(),
		title = label,
		desc = desc,
		toggle = {
			init = cfg[key],
			cb = function(v)
				cfg[key] = v
				if after then
					after(v)
				end
				touch(id)
			end,
		},
	})
	items[id] = {
		label = label,
		tab = "set",
		text = function()
			return cfg[key] and "вкл" or "выкл"
		end,
		act = function()
			r.toggle.Toggle()
		end,
	}
	return r
end

section(set, "Звук", nextOrd())
toggleItem("sound", "Звуки интерфейса", "soundOn", nil)

local themeRow
themeRow = makeRow(set, {
	order = nextOrd(),
	title = "Тема звуков",
	desc = "Нажми, чтобы сменить",
	button = {
		text = cfg.soundTheme,
		cb = function()
			local i = table.find(THEME_ORDER, cfg.soundTheme) or 1
			cfg.soundTheme = THEME_ORDER[(i % #THEME_ORDER) + 1]
			themeRow.button.SetText(cfg.soundTheme)
			play("on")
			touch("theme")
		end,
	},
})
items.theme = {
	label = "Тема звуков",
	tab = "set",
	text = function()
		return cfg.soundTheme
	end,
}

makeRow(set, {
	order = nextOrd(),
	title = "Громкость",
	slider = {
		min = 0,
		max = 100,
		init = cfg.volume,
		fmt = function(v)
			return v .. "%"
		end,
		cb = function(v)
			cfg.volume = v
			touch("volume")
		end,
	},
})
items.volume = {
	label = "Громкость",
	tab = "set",
	text = function()
		return cfg.volume .. "%"
	end,
}

section(set, "Экран", nextOrd())
toggleItem("hud", "HUD: FPS и пинг", "hudOn", nil, function(v)
	hud.Visible = v
end)
toggleItem("toasts", "Уведомления входа и выхода", "toastsOn", "Тосты в стиле iOS")
toggleItem("friends", "Только друзья", "friendsOnly", "Игнорировать остальных игроков")

section(set, "Оформление", nextOrd())
toggleItem("glassAnim", "Живое стекло", "glassAnim", "Плавающий блик и градиент")
toggleItem("cursorFx", "Реакция на курсор", "cursorFx", "Рамка и блик следят за мышью")

local blurApi
blurApi = makeRow(set, {
	order = nextOrd(),
	title = "Размытие фона",
	slider = {
		min = 0,
		max = 24,
		init = cfg.blur,
		cb = function(v)
			cfg.blur = v
			if state.open and not state.compact then
				blur.Size = v
			end
			touch("blur")
		end,
	},
})
items.blur = {
	label = "Размытие",
	tab = "set",
	text = function()
		return tostring(cfg.blur)
	end,
}

new("TextLabel", {
	LayoutOrder = nextOrd(),
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundTransparency = 1,
	Text = "Ctrl — меню · C — WalkSpeed · T — быстрый перевод"
		.. (HAS_FS and "" or "\nНастройки не сохраняются (нет writefile)"),
	TextColor3 = WHITE,
	TextTransparency = 0.5,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
}, set)

items.walk.tab = "home"
rebuildRecent()
goTab("home")

--------------------------------------------------------------------
-- БЫСТРАЯ СТРОКА ПЕРЕВОДА (T)
--------------------------------------------------------------------
local quick = new("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -140),
	Size = UDim2.fromOffset(440, 124),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Visible = false,
}, gui)
glass(quick, 22, 0.22)
local quickScale = new("UIScale", { Scale = 0.94 }, quick)
new("TextLabel", {
	Position = UDim2.fromOffset(18, 8),
	Size = UDim2.new(1, -36, 0, 16),
	BackgroundTransparency = 1,
	Text = "RU → EN  ·  Enter — отправить  ·  Esc — закрыть",
	TextColor3 = WHITE,
	TextTransparency = 0.45,
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 2,
}, quick)
local quickInner = new("Frame", {
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.new(1, -28, 1, 0),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, quick)

local quickOpen = false
local closeQuick
local quickInput = buildTrInput(quickInner, 30, {
	refocus = true,
	onSent = function()
		closeQuick()
	end,
	onCancel = function()
		closeQuick()
	end,
})

closeQuick = function()
	if not quickOpen then
		return
	end
	quickOpen = false
	tween(quick, 0.2, { GroupTransparency = 1 })
	tween(quickScale, 0.2, { Scale = 0.94 })
	task.delay(0.22, function()
		if not quickOpen then
			quick.Visible = false
		end
	end)
end

local function openQuick()
	if quickOpen or not cfg.trOn then
		return
	end
	quickOpen = true
	quick.Visible = true
	play("open")
	tween(quick, 0.3, { GroupTransparency = 0 })
	tween(quickScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	task.defer(function()
		quickInput.box:CaptureFocus()
		task.wait()
		quickInput.box.Text = ""
	end)
end

--------------------------------------------------------------------
-- ОТКРЫТИЕ / КОМПАКТНЫЙ РЕЖИМ
--------------------------------------------------------------------
local dragging = false

setOpen = function(v)
	state.open = v
	play(v and "open" or "close")
	if v then
		win.Visible = true
		tween(win, 0.4, { GroupTransparency = 0 })
		tween(winScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(blur, 0.4, { Size = state.compact and 0 or cfg.blur })
	else
		tween(win, 0.25, { GroupTransparency = 1 })
		tween(winScale, 0.25, { Scale = 0.92 })
		tween(blur, 0.3, { Size = 0 })
		task.delay(0.26, function()
			if not state.open then
				win.Visible = false
			end
		end)
	end
end

setCompact = function(v)
	state.compact = v
	play("tap")
	if v then
		body.Visible = false
		tween(win, 0.4, { Size = PILL }, Enum.EasingStyle.Quint)
		tween(blur, 0.3, { Size = 0 })
	else
		tween(win, 0.45, { Size = FULL }, Enum.EasingStyle.Back)
		task.delay(0.12, function()
			if not state.compact then
				body.Visible = true
			end
		end)
		if state.open then
			tween(blur, 0.3, { Size = cfg.blur })
		end
	end
end

-- перетаскивание за шапку
do
	local dragStart, startPos
	on(header.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, i.Position, win.Position
		end
	end)
	on(UIS.InputChanged, function(i)
		if
			dragging
			and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch)
		then
			local d = i.Position - dragStart
			win.Position =
				UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	on(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

--------------------------------------------------------------------
-- КЛАВИШИ
--------------------------------------------------------------------
on(UIS.InputBegan, function(input, gpe)
	if input.KeyCode == Enum.KeyCode.Escape and quickOpen then
		quickInput.box:ReleaseFocus(false)
		return
	end
	if gpe then
		return
	end
	for _, k in ipairs(CONFIG.MenuKeys) do
		if input.KeyCode == k then
			setOpen(not state.open)
			return
		end
	end
	if input.KeyCode == CONFIG.WalkKey then
		walkRow.toggle.Toggle()
		toast("WalkSpeed", cfg.walkOn and ("Включён · " .. cfg.walkSpeed) or "Выключен", "🏃")
	elseif input.KeyCode == CONFIG.QuickKey then
		openQuick()
	end
end)

--------------------------------------------------------------------
-- УВЕДОМЛЕНИЯ: ВХОД / ВЫХОД ИГРОКОВ
--------------------------------------------------------------------
local friendCache = {}
local function isFriend(p)
	if friendCache[p.UserId] ~= nil then
		return friendCache[p.UserId]
	end
	local ok, res = pcall(function()
		return LP:IsFriendsWith(p.UserId)
	end)
	friendCache[p.UserId] = (ok and res) and true or false
	return friendCache[p.UserId]
end

for _, p in ipairs(Players:GetPlayers()) do
	if p ~= LP then
		task.spawn(isFriend, p)
	end
end

on(Players.PlayerAdded, function(p)
	if p == LP then
		return
	end
	task.spawn(function()
		local f = isFriend(p)
		if not cfg.toastsOn or (cfg.friendsOnly and not f) then
			return
		end
		toast(p.DisplayName, f and "Друг зашёл на сервер" or "Игрок зашёл на сервер", f and "👋" or "➕", p.UserId)
	end)
end)

on(Players.PlayerRemoving, function(p)
	if p == LP then
		return
	end
	local f = friendCache[p.UserId] == true
	if not cfg.toastsOn or (cfg.friendsOnly and not f) then
		return
	end
	toast(p.DisplayName, f and "Друг вышел с сервера" or "Игрок вышел", f and "👋" or "➖", p.UserId)
end)

--------------------------------------------------------------------
-- ВХОДЯЩИЙ ПЕРЕВОД ЧАТА (лента справа)
--------------------------------------------------------------------
local feed = new("Frame", {
	Name = "Feed",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 90),
	Size = UDim2.fromOffset(320, 500),
	BackgroundTransparency = 1,
}, gui)
new("UIListLayout", {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
}, feed)

local feedOrder = 0
local function addFeed(name, translated, original)
	feedOrder += 1
	local cards = {}
	for _, c in ipairs(feed:GetChildren()) do
		if c:IsA("CanvasGroup") then
			cards[#cards + 1] = c
		end
	end
	table.sort(cards, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #cards >= CONFIG.FeedMax do
		table.remove(cards, 1):Destroy()
	end

	local card = new("CanvasGroup", {
		LayoutOrder = feedOrder,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		GroupTransparency = 1,
	}, feed)
	glass(card, 16, 0.3)
	local inner = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, card)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, inner)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, inner)

	new("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = name,
		TextColor3 = Color3.fromRGB(77, 163, 255),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, inner)
	new("TextLabel", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = translated,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, inner)
	new("TextLabel", {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = original,
		TextColor3 = WHITE,
		TextTransparency = 0.55,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, inner)

	tween(card, 0.35, { GroupTransparency = 0 })
	task.delay(CONFIG.FeedLifetime, function()
		if card.Parent then
			tween(card, 0.5, { GroupTransparency = 1 })
			task.wait(0.55)
			card:Destroy()
		end
	end)
end

local function onIncoming(name, text)
	if not (cfg.trOn and cfg.trIncoming) then
		return
	end
	text = trim((text:gsub("<[^>]+>", "")))
	if #text < 2 or text:match("^#+$") then
		return
	end
	task.spawn(function()
		local tr, lang = translate(text, "auto", CONFIG.MyLang)
		if not tr or lang == CONFIG.MyLang or tr:lower() == text:lower() then
			return
		end
		addFeed(name, tr, text)
	end)
end

if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
	on(TextChatService.MessageReceived, function(msg)
		local src = msg.TextSource
		if not src or src.UserId == LP.UserId then
			return
		end
		local p = Players:GetPlayerByUserId(src.UserId)
		onIncoming(p and p.DisplayName or "?", msg.Text)
	end)
else
	local function hook(p)
		if p == LP then
			return
		end
		on(p.Chatted, function(m)
			onIncoming(p.DisplayName, m)
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	on(Players.PlayerAdded, hook)
end

--------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ: WalkSpeed, FOV, живое стекло, курсор, FPS/пинг
--------------------------------------------------------------------
local defaultWalk = 16
local defaultFov = (workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70
local lastHum
local t, rimRot = 0, 45
local acc, frames = 0, 0

on(RunService.RenderStepped, function(dt)
	t += dt
	local alpha = 1 - math.exp(-dt * CONFIG.Smoothness)

	-- WalkSpeed
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum ~= lastHum then
			lastHum = hum
			defaultWalk = hum.WalkSpeed
		end
		local target = cfg.walkOn and cfg.walkSpeed or defaultWalk
		if math.abs(hum.WalkSpeed - target) > 0.05 then
			hum.WalkSpeed = hum.WalkSpeed + (target - hum.WalkSpeed) * alpha
		else
			hum.WalkSpeed = target
		end
	end

	-- FOV
	local cam = workspace.CurrentCamera
	if cam then
		local target = cfg.fovOn and cfg.fov or defaultFov
		if math.abs(cam.FieldOfView - target) > 0.05 then
			cam.FieldOfView = cam.FieldOfView + (target - cam.FieldOfView) * alpha
		else
			cam.FieldOfView = target
		end
	end

	-- живое стекло и реакция на курсор
	if win.Visible then
		if cfg.glassAnim then
			winFill.Rotation = 55 + 22 * math.sin(t * 0.35)
			winFill.Offset = Vector2.new(0.12 * math.sin(t * 0.21), 0.12 * math.cos(t * 0.27))
			shine.Position = UDim2.fromScale(((t * 0.07) % 1.8) - 0.4, 0.5)
		end
		if cfg.cursorFx then
			local m = UIS:GetMouseLocation()
			local c = win.AbsolutePosition + win.AbsoluteSize / 2
			local ang = math.deg(math.atan2(m.Y - c.Y, m.X - c.X))
			local d = ((ang - rimRot + 540) % 360) - 180
			rimRot += d * math.min(1, dt * 8)
			winRim.Rotation = rimRot
			local ox = math.clamp((m.X - c.X) * 0.02, -14, 14)
			local oy = math.clamp((m.Y - c.Y) * 0.02, -14, 14)
			gloss.Position = UDim2.new(-0.1, ox, 0, -30 + oy)
		end
	end

	-- FPS / пинг
	acc += dt
	frames += 1
	if acc >= 0.5 then
		setStats(math.floor(frames / acc + 0.5), getPing())
		acc, frames = 0, 0
	end
end)

--------------------------------------------------------------------
-- ОЧИСТКА ПРИ ПЕРЕЗАПУСКЕ
--------------------------------------------------------------------
_G.AEROUZ_CLEANUP = function()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if h then
			h.WalkSpeed = defaultWalk
		end
		if workspace.CurrentCamera then
			workspace.CurrentCamera.FieldOfView = defaultFov
		end
	end)
	blur:Destroy()
	gui:Destroy()
end

toast(".lua", "Загружено · Ctrl — меню", "✨")
