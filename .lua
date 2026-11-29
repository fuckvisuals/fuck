--[[ AEROUZ Glass Menu
  Ctrl      — открыть / закрыть меню (клавишу можно сменить во вкладке «Конфиг»)
  C         — включить / выключить WalkSpeed (тоже меняется)
  V         — телепорт к игроку, на которого вы смотрите (если не включён авто-режим)
  R — невидимость, Z — разворот на 360°, Godmode и ESP включаются во вкладках.
  Края экрана вспыхивают зелёным при включении и красным при выключении.
  Конфиги сохраняются в папку AEROUZ (нужны writefile/readfile).
  N — Noclip (только тестирование в Roblox Studio).
  Панель и список клавиш перемещаются за заголовки; вид и позиции входят в конфиг.
  Скрипт для LocalScript / вашей игры. Использование в чужих играх нарушает правила Roblox. ]]

if _G.AEROUZ_CLEANUP then pcall(_G.AEROUZ_CLEANUP) end

local Players, UIS, TS, RS = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("TweenService"), game:GetService("RunService")
local Lighting, Http = game:GetService("Lighting"), game:GetService("HttpService")
local LP = Players.LocalPlayer

-- ===== Конфиг =====
local DIR = "AEROUZ"
local HAS_FS = (writefile and readfile and isfile and makefolder and isfolder) and true or false
local DEFAULT = {
	menuBind = "LeftControl", autoSave = true,
	panelX = .5, panelY = .5, bindsX = .89, bindsY = .5,
	uiR = 24, uiG = 30, uiB = 58, blurStrength = 14,
	showBinds = true, showToasts = true, noclipOn = false, noclipBind = "N",
	walkOn = false, walkSpeed = 32, walkBind = "C",
	fovOn = false, fov = 90, fovSpeed = 8,
	tpOn = false, tpAuto = false, tpBind = "V", tpMethod = "Instant",
	tpMin = 2, tpMax = 80, tpAngle = 8, tpCooldown = 1.5,
	invisOn = false, invisBind = "R", invisReveal = "LeftShift", invisDepth = 30, godOn = false,
	spinBind = "Z", spinTime = .4, spinTurns = 1,
	espOn = true, espNames = true, killerWords = "killer,chaser,hunter,monster,murderer,seeker,преслед,маньяк,убий",
}
local cfg = {}
for k, v in pairs(DEFAULT) do cfg[k] = v end

local STUDIO = RS:IsStudio()
local function path(name) return DIR .. "/" .. name .. ".json" end
local function sessionKey(name) return "AEROUZ_Config_" .. name end
local function writeCfg(name)
	if not HAS_FS then
		return pcall(function() LP:SetAttribute(sessionKey(name), Http:JSONEncode(cfg)) end)
	end
	pcall(function() if not isfolder(DIR) then makefolder(DIR) end end)
	return (pcall(writefile, path(name), Http:JSONEncode(cfg)))
end
local function readCfg(name)
	local ok, d = pcall(function()
		local raw
		if HAS_FS then
			if not isfile(path(name)) then return nil end
			raw = readfile(path(name))
		else
			raw = LP:GetAttribute(sessionKey(name))
		end
		return raw and Http:JSONDecode(raw)
	end)
	if not ok or type(d) ~= "table" then return false end
	for k, v in pairs(DEFAULT) do if type(d[k]) == type(v) then cfg[k] = d[k] end end
	if not STUDIO then cfg.noclipOn = false end
	return true
end
local function listCfg()
	local out = {}
	if HAS_FS and listfiles then
		pcall(function() for _, p in ipairs(listfiles(DIR)) do local n = p:match("([^/\\]+)%.json$") if n then out[#out + 1] = n end end end)
	else
		for key in pairs(LP:GetAttributes()) do
			local name = key:match("^AEROUZ_Config_(.+)$")
			if name then out[#out+1] = name end
		end
	end
	table.sort(out)
	return out
end

-- ===== Утилиты =====
local conns = {}
local function on(sig, fn) local c = sig:Connect(fn) conns[#conns + 1] = c return c end
local function new(cls, props, parent)
	local i = Instance.new(cls)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function corner(p, r) return new("UICorner", {CornerRadius = UDim.new(0, r)}, p) end
local WHITE, GREEN, RED, OFFC = Color3.new(1, 1, 1), Color3.fromRGB(52, 199, 89), Color3.fromRGB(255, 69, 58), Color3.fromRGB(120, 120, 128)
local TI = TweenInfo.new(.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FONT = Enum.Font.GothamMedium

local refs = {}
local function refreshAll() for _, f in ipairs(refs) do f() end end
local saveToken = 0
local function changed()
	refreshAll()
	if cfg.autoSave then
		saveToken += 1
		local t = saveToken
		task.delay(.6, function() if t == saveToken then writeCfg("default") end end)
	end
end

-- ===== GUI =====
local gui = new("ScreenGui", {Name = "AEROUZ", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999}, nil)
if not pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end) or not gui.Parent then
	gui.Parent = LP:WaitForChild("PlayerGui")
end
local blur = new("BlurEffect", {Name = "AEROUZ_Blur", Size = 0}, Lighting)

-- вспышка по краям
local glow = new("CanvasGroup", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, Active = false}, gui)
local glowSides = {}
local function edge(pos, size, rot)
	local f = new("Frame", {Position = pos, Size = size, BackgroundColor3 = GREEN, BorderSizePixel = 0}, glow)
	new("UIGradient", {Rotation = rot, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, .1), NumberSequenceKeypoint.new(1, 1)})}, f)
	glowSides[#glowSides + 1] = f
end
edge(UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 120), 90)
edge(UDim2.new(0, 0, 1, -120), UDim2.new(1, 0, 0, 120), 270)
edge(UDim2.fromScale(0, 0), UDim2.new(0, 120, 1, 0), 0)
edge(UDim2.new(1, -120, 0, 0), UDim2.new(0, 120, 1, 0), 180)
local flashTok = 0
local function flash(isOn)
	flashTok += 1
	local t = flashTok
	for _, f in ipairs(glowSides) do TS:Create(f, TI, {BackgroundColor3 = isOn and GREEN or RED}):Play() end
	TS:Create(glow, TweenInfo.new(.3, Enum.EasingStyle.Sine), {GroupTransparency = .1}):Play()
	task.delay(1, function() if t == flashTok then TS:Create(glow, TweenInfo.new(.9, Enum.EasingStyle.Sine), {GroupTransparency = 1}):Play() end end)
end

-- панель (liquid glass)
local panel = new("CanvasGroup", {Size = UDim2.fromOffset(620, 420), Position = UDim2.fromScale(.5, .5), AnchorPoint = Vector2.new(.5, .5),
	BackgroundColor3 = Color3.fromRGB(24, 30, 58), BackgroundTransparency = .3, GroupTransparency = 1, Visible = false}, gui)
corner(panel, 30)
new("UIStroke", {Color = WHITE, Transparency = .55, Thickness = 1.5}, panel)
local scale = new("UIScale", {Scale = .92}, panel)
local sheen = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0}, panel)
new("UIGradient", {Rotation = 60, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, .78), NumberSequenceKeypoint.new(.45, .94), NumberSequenceKeypoint.new(1, .88)})}, sheen)
new("TextLabel", {Text = "AEROUZ", Font = Enum.Font.GothamBold, TextSize = 22, TextColor3 = WHITE, BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 14), Size = UDim2.fromOffset(200, 30), TextXAlignment = Enum.TextXAlignment.Left}, panel)
local hint = new("TextLabel", {Font = FONT, TextSize = 13, TextColor3 = WHITE, TextTransparency = .45, BackgroundTransparency = 1, Position = UDim2.new(1, -262, 0, 18), Size = UDim2.fromOffset(240, 24), TextXAlignment = Enum.TextXAlignment.Right}, panel)

-- ===== Glass HUD / уведомления / перемещение =====
local open = false
local function themeColor()
	return Color3.fromRGB(math.clamp(cfg.uiR, 0, 255), math.clamp(cfg.uiG, 0, 255), math.clamp(cfg.uiB, 0, 255))
end
local function glass(frame, radius)
	corner(frame, radius)
	new("UIStroke", {Color = WHITE, Transparency = .65, Thickness = 1}, frame)
	new("UIGradient", {Rotation = 115, Color = ColorSequence.new(Color3.new(1,1,1), Color3.fromRGB(180,190,210))}, frame)
end
local toast = new("CanvasGroup", {AnchorPoint = Vector2.new(.5,0), Position = UDim2.new(.5,0,0,-60),
	Size = UDim2.fromOffset(258,46), BackgroundColor3 = themeColor(), BackgroundTransparency = .15,
	GroupTransparency = 1, Visible = false, ZIndex = 50}, gui)
glass(toast, 23)
local toastDot = new("Frame", {Position = UDim2.fromOffset(13,18), Size = UDim2.fromOffset(10,10), BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 51}, toast)
corner(toastDot, 6)
local toastName = new("TextLabel", {Text = "", Font = FONT, TextSize = 14, TextColor3 = WHITE, BackgroundTransparency = 1,
	Position = UDim2.fromOffset(31,0), Size = UDim2.new(1,-101,1,0), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 51}, toast)
local toastState = new("TextLabel", {Text = "ON", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = GREEN, BackgroundTransparency = 1,
	Position = UDim2.new(1,-62,0,0), Size = UDim2.fromOffset(50,46), ZIndex = 51}, toast)
local toastToken, toastTween = 0, nil
local function notify(name, enabled)
	if not cfg.showToasts or not toast.Parent then return end
	toastToken += 1
	local token = toastToken
	if toastTween then toastTween:Cancel() end
	local col = enabled and GREEN or RED
	toastDot.BackgroundColor3, toastState.TextColor3 = col, col
	toastName.Text, toastState.Text = name, enabled and "ON" or "OFF"
	toast.Visible = true
	toast.Position, toast.GroupTransparency = UDim2.new(.5,0,0,-52), 1
	toastTween = TS:Create(toast, TweenInfo.new(.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{Position = UDim2.new(.5,0,0,18), GroupTransparency = 0})
	toastTween:Play()
	task.delay(1.6, function()
		if token ~= toastToken or not toast.Parent then return end
		toastTween = TS:Create(toast, TweenInfo.new(.28, Enum.EasingStyle.Quint), {Position = UDim2.new(.5,0,0,-52), GroupTransparency = 1})
		toastTween:Play()
		task.delay(.3, function() if token == toastToken and toast.Parent then toast.Visible = false end end)
	end)
end
local bindHud = new("Frame", {AnchorPoint = Vector2.new(.5,.5), Position = UDim2.fromScale(.89,.5), Size = UDim2.fromOffset(154,164),
	BackgroundColor3 = themeColor(), BackgroundTransparency = .22, BorderSizePixel = 0, ZIndex = 25}, gui)
glass(bindHud, 15)
local hudHeader = new("TextLabel", {Text = "KEYBINDS", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE,
	TextTransparency = .13, BackgroundTransparency = 1, Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-20,0,27),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26, Active = true}, bindHud)
local bindRows = {}
local function shortKey(k)
	local names = {LeftControl="Ctrl",RightControl="RCtrl",LeftShift="Shift",RightShift="RShift",LeftAlt="Alt",RightAlt="RAlt"}
	return names[k] or k
end
local specs = {
	{"Menu","menuBind",nil}, {"WalkSpeed","walkBind","walkOn"}, {"Teleport","tpBind","tpOn"},
	{"Invisible","invisBind","invisOn"}, {"360°","spinBind",nil}, {"Noclip","noclipBind","noclipOn"}
}
for index, spec in ipairs(specs) do
	local y = 27 + (index-1)*21
	local label = new("TextLabel", {Text = spec[1], TextColor3 = WHITE, TextSize = 11, Font = FONT, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10,y), Size = UDim2.fromOffset(82,20), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26}, bindHud)
	local key = new("TextLabel", {Text = "", TextColor3 = WHITE, TextSize = 11, Font = Enum.Font.GothamBold, BackgroundColor3 = WHITE, BackgroundTransparency = .88,
		Position = UDim2.new(1,-57,0,y+2), Size = UDim2.fromOffset(46,16), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 26}, bindHud)
	corner(key, 6)
	bindRows[index] = {label=label,key=key,spec=spec}
end
local headerHit = new("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(0,0),
	Size = UDim2.new(1,0,0,56), ZIndex = 19}, panel)
local function place(frame, x, y)
	local cam = workspace.CurrentCamera
	local view = cam and cam.ViewportSize or Vector2.new(1280,720)
	local half = frame.AbsoluteSize / 2
	local minX, minY = math.min(half.X / math.max(view.X,1),.5), math.min(half.Y / math.max(view.Y,1),.5)
	frame.Position = UDim2.fromScale(math.clamp(x,minX,1-minX), math.clamp(y,minY,1-minY))
end
local function draggable(handle, frame, xKey, yKey, allowed)
	local active, start, initial, touch = false, nil, nil, nil
	on(handle.InputBegan, function(input)
		if not allowed() then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		active, start, initial = true, Vector2.new(input.Position.X,input.Position.Y), Vector2.new(frame.Position.X.Scale,frame.Position.Y.Scale)
		touch = input.UserInputType == Enum.UserInputType.Touch and input or nil
	end)
	on(UIS.InputChanged, function(input)
		if not active then return end
		if touch and input ~= touch then return end
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		local cam = workspace.CurrentCamera
		if not cam then return end
		local size = cam.ViewportSize
		local delta = Vector2.new(input.Position.X,input.Position.Y) - start
		place(frame, initial.X + delta.X/math.max(size.X,1), initial.Y + delta.Y/math.max(size.Y,1))
		cfg[xKey], cfg[yKey] = frame.Position.X.Scale, frame.Position.Y.Scale
	end)
	on(UIS.InputEnded, function(input)
		if not active then return end
		if (touch and input ~= touch) or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
		active, touch = false, nil
		changed()
	end)
end
draggable(headerHit, panel, "panelX", "panelY", function() return open end)
draggable(hudHeader, bindHud, "bindsX", "bindsY", function() return open end)
refs[#refs+1] = function()
	local color = themeColor()
	panel.BackgroundColor3, bindHud.BackgroundColor3, toast.BackgroundColor3 = color, color, color
	if open then blur.Size = math.clamp(cfg.blurStrength,0,56) end
	place(panel, cfg.panelX, cfg.panelY)
	place(bindHud, cfg.bindsX, cfg.bindsY)
	bindHud.Visible = cfg.showBinds
	if not cfg.showToasts then toast.Visible = false end
	for _, row in ipairs(bindRows) do
		local spec = row.spec
		row.key.Text = shortKey(cfg[spec[2]])
		row.label.TextColor3 = spec[3] and (cfg[spec[3]] and GREEN or Color3.fromRGB(205,205,215)) or WHITE
		row.key.TextColor3 = spec[3] and (cfg[spec[3]] and GREEN or WHITE) or WHITE
		if spec[3] == "noclipOn" and not STUDIO then
			row.label.TextColor3 = OFFC
			row.key.Text = "Studio"
		end
	end
end

local side = new("Frame", {Position = UDim2.fromOffset(12, 60), Size = UDim2.fromOffset(136, 340), BackgroundTransparency = 1}, panel)
new("UIListLayout", {Padding = UDim.new(0, 6)}, side)
local pages, tabBtns = {}, {}
local function select(name)
	for n, p in pairs(pages) do p.Visible = (n == name) end
	for n, b in pairs(tabBtns) do TS:Create(b, TI, {BackgroundTransparency = n == name and .72 or .92}):Play() end
end
local function Page(name)
	local p = new("ScrollingFrame", {Position = UDim2.fromOffset(160, 58), Size = UDim2.new(1, -172, 1, -72), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false}, panel)
	new("UIListLayout", {Padding = UDim.new(0, 6)}, p)
	pages[name] = p
	local b = new("TextButton", {Text = name, Font = FONT, TextSize = 15, TextColor3 = WHITE, Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE, BackgroundTransparency = .92, AutoButtonColor = false}, side)
	corner(b, 13)
	b.Activated:Connect(function() select(name) end)
	tabBtns[name] = b
	return p
end

local function Row(page, text, tall)
	local r = new("Frame", {Size = UDim2.new(1, -8, 0, tall and 58 or 44), BackgroundColor3 = WHITE, BackgroundTransparency = .93}, page)
	corner(r, 14)
	new("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 12)}, r)
	new("TextLabel", {Text = text, Font = FONT, TextSize = 15, TextColor3 = WHITE, BackgroundTransparency = 1, Size = UDim2.new(.6, 0, 0, tall and 34 or 44), TextXAlignment = Enum.TextXAlignment.Left}, r)
	return r
end
local function Toggle(page, text, key, cb, allowed)
	local r = Row(page, text)
	local track = new("TextButton", {Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(51, 31), Position = UDim2.new(1, -51, .5, -15.5), BackgroundColor3 = OFFC}, r)
	corner(track, 16)
	local knob = new("Frame", {Size = UDim2.fromOffset(27, 27), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = WHITE}, track)
	corner(knob, 14)
	refs[#refs + 1] = function()
		local v = cfg[key]
		TS:Create(track, TI, {BackgroundColor3 = v and GREEN or OFFC}):Play()
		TS:Create(knob, TweenInfo.new(.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(v and 22 or 2, 2)}):Play()
	end
	track.Activated:Connect(function()
		if allowed and not allowed() then notify(text, false) return end
		cfg[key] = not cfg[key]
		if cb then cb(cfg[key]) end
		notify(text, cfg[key])
		changed()
	end)
end
local function Slider(page, text, key, min, max, step, fmt)
	local r = Row(page, text, true)
	local val = new("TextLabel", {Font = FONT, TextSize = 14, TextColor3 = WHITE, TextTransparency = .25, BackgroundTransparency = 1, Size = UDim2.fromOffset(80, 34), Position = UDim2.new(1, -80, 0, 0), TextXAlignment = Enum.TextXAlignment.Right}, r)
	local bar = new("Frame", {Position = UDim2.fromOffset(0, 41), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = WHITE, BackgroundTransparency = .75}, r)
	corner(bar, 3)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(10, 132, 255)}, bar)
	corner(fill, 3)
	local knob = new("Frame", {Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(0, .5), BackgroundColor3 = WHITE}, bar)
	corner(knob, 9)
	local hit = new("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 28)}, r)
	refs[#refs + 1] = function()
		local a = math.clamp((cfg[key] - min) / (max - min), 0, 1)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, .5)
		val.Text = string.format(fmt or "%g", cfg[key])
	end
	local drag = false
	local function set(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		cfg[key] = math.clamp(math.floor((min + (max - min) * a) / step + .5) * step, min, max)
		changed()
	end
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = true set(i.Position.X) end
	end)
	on(UIS.InputChanged, function(i)
		if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then set(i.Position.X) end
	end)
	on(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = false end
	end)
end
local function Pill(r, w)
	local b = new("TextButton", {Font = FONT, TextSize = 14, TextColor3 = WHITE, AutoButtonColor = false, Size = UDim2.fromOffset(w or 120, 30), Position = UDim2.new(1, -(w or 120), .5, -15), BackgroundColor3 = WHITE, BackgroundTransparency = .8}, r)
	corner(b, 15)
	new("UIStroke", {Color = WHITE, Transparency = .7}, b)
	return b
end
local listening, listening_cb
local function Bind(page, text, key)
	local b = Pill(Row(page, text), 130)
	refs[#refs + 1] = function() if listening ~= b then b.Text = cfg[key] end end
	b.Activated:Connect(function()
		b.Text = "нажмите клавишу…"
		listening = b
		listening_cb = function(code) if code ~= Enum.KeyCode.Escape then cfg[key] = code.Name end listening = nil changed() end
	end)
end
local function Choice(page, text, key, opts)
	local b = Pill(Row(page, text), 130)
	refs[#refs + 1] = function() b.Text = cfg[key] end
	b.Activated:Connect(function()
		local idx = table.find(opts, cfg[key]) or 0
		cfg[key] = opts[idx % #opts + 1]
		changed()
	end)
end
local function Button(page, text, cb)
	local b = new("TextButton", {Text = text, Font = FONT, TextSize = 15, TextColor3 = WHITE, AutoButtonColor = false, Size = UDim2.new(1, -8, 0, 40), BackgroundColor3 = WHITE, BackgroundTransparency = .85}, page)
	corner(b, 14)
	new("UIStroke", {Color = WHITE, Transparency = .75}, b)
	b.Activated:Connect(cb)
	return b
end

local function Text(page, text, key)
	local r = Row(page, text, true)
	local box = new("TextBox", {Font = FONT, TextSize = 13, TextColor3 = WHITE, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 31), BackgroundColor3 = WHITE, BackgroundTransparency = .8}, r)
	corner(box, 12)
	new("UIPadding", {PaddingLeft = UDim.new(0, 10)}, box)
	refs[#refs + 1] = function() if not box:IsFocused() then box.Text = cfg[key] end end
	box.FocusLost:Connect(function() cfg[key] = box.Text changed() end)
end
local doSpin

-- вкладки
local pMove, pSelf, pEsp, pTp, pCfg, pStyle = Page("Движение"), Page("Игрок"), Page("ESP"), Page("Телепорт"), Page("Конфиг"), Page("Внешний вид")
Toggle(pMove, "WalkSpeed", "walkOn", flash)
Slider(pMove, "Скорость", "walkSpeed", 16, 200, 1, "%d")
Bind(pMove, "Клавиша WalkSpeed", "walkBind")
Toggle(pMove, "FOV", "fovOn")
Slider(pMove, "Угол обзора", "fov", 30, 120, 1, "%d°")
Slider(pMove, "Плавность FOV", "fovSpeed", 1, 20, 1, "%d")
Toggle(pMove, "Noclip (Studio)", "noclipOn", flash, function() return STUDIO end)
Bind(pMove, "Клавиша Noclip", "noclipBind")

Toggle(pStyle, "Уведомления ON / OFF", "showToasts")
Toggle(pStyle, "Список клавиш", "showBinds")
Slider(pStyle, "Размытие", "blurStrength", 0, 56, 1, "%d")
Slider(pStyle, "Красный (R)", "uiR", 0, 255, 1, "%d")
Slider(pStyle, "Зелёный (G)", "uiG", 0, 255, 1, "%d")
Slider(pStyle, "Синий (B)", "uiB", 0, 255, 1, "%d")
local function setTheme(r,g,b) cfg.uiR, cfg.uiG, cfg.uiB = r,g,b changed() end
Button(pStyle, "Midnight • синий", function() setTheme(24,30,58) end)
Button(pStyle, "Graphite • графит", function() setTheme(30,30,34) end)
Button(pStyle, "Amethyst • фиолетовый", function() setTheme(53,30,75) end)
Button(pStyle, "Forest • зелёный", function() setTheme(18,49,40) end)
Button(pStyle, "Сбросить позиции", function()
	cfg.panelX, cfg.panelY, cfg.bindsX, cfg.bindsY = .5,.5,.89,.5
	changed()
end)

Toggle(pSelf, "Невидимость", "invisOn", flash)
Bind(pSelf, "Клавиша невидимости", "invisBind")
Bind(pSelf, "Показаться (держать)", "invisReveal")
Slider(pSelf, "Глубина под картой", "invisDepth", 5, 200, 5, "%d")
Toggle(pSelf, "Godmode", "godOn", flash)
Bind(pSelf, "Клавиша 360", "spinBind")
Slider(pSelf, "Время разворота, сек", "spinTime", .1, 2, .05, "%.2f")
Slider(pSelf, "Количество оборотов", "spinTurns", 1, 5, 1, "%d")
Button(pSelf, "Развернуться на 360 сейчас", function() doSpin() end)

Toggle(pEsp, "ESP игроков", "espOn", flash)
Toggle(pEsp, "Имена и дистанция", "espNames")
Text(pEsp, "Слова роли преследователя (через запятую)", "killerWords")

Toggle(pTp, "Телепорт к цели", "tpOn", flash)
Toggle(pTp, "Автоматически, когда смотрю", "tpAuto")
Bind(pTp, "Клавиша телепорта", "tpBind")
Choice(pTp, "Способ", "tpMethod", {"Instant", "Smooth", "Behind"})
Slider(pTp, "Мин. дистанция (ближе — пропуск)", "tpMin", 0, 30, .5, "%.1f")
Slider(pTp, "Макс. дистанция", "tpMax", 10, 300, 5, "%d")
Slider(pTp, "Угол прицеливания", "tpAngle", 1, 45, 1, "%d°")
Slider(pTp, "Задержка, сек", "tpCooldown", .2, 5, .1, "%.1f")

local nameRow = Row(pCfg, "Имя конфига")
local nameBox = new("TextBox", {Text = "default", PlaceholderText = "имя", Font = FONT, TextSize = 14, TextColor3 = WHITE, ClearTextOnFocus = false, Size = UDim2.fromOffset(150, 30), Position = UDim2.new(1, -150, .5, -15), BackgroundColor3 = WHITE, BackgroundTransparency = .8}, nameRow)
corner(nameBox, 15)
local status = new("TextLabel", {Font = FONT, TextSize = 13, TextColor3 = WHITE, TextTransparency = .35, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 36), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = HAS_FS and "" or "Файлы недоступны: конфиг сохраняется только в текущей игровой сессии."}, pCfg)
local function cname() return (nameBox.Text:gsub("[^%w_%-]", "")) ~= "" and (nameBox.Text:gsub("[^%w_%-]", "")) or "default" end
local function say(t) status.Text = t end
local function listText() local l = listCfg() return #l > 0 and ("Сохранено: " .. table.concat(l, ", ")) or "Сохранённых конфигов нет" end
Button(pCfg, "Сохранить конфиг", function() say(writeCfg(cname()) and ("Сохранено: " .. cname() .. ". " .. listText()) or "Не удалось сохранить") end)
Button(pCfg, "Загрузить конфиг", function() if readCfg(cname()) then refreshAll() say("Загружено: " .. cname()) else say("Конфиг не найден: " .. cname()) end end)
Button(pCfg, "Удалить конфиг", function() local ok = HAS_FS and delfile and pcall(delfile, path(cname())) or (not HAS_FS and pcall(function() LP:SetAttribute(sessionKey(cname()), nil) end)) say(ok and ("Удалено: " .. cname()) or "Не удалось удалить") end)
Button(pCfg, "Сбросить настройки", function() for k, v in pairs(DEFAULT) do cfg[k] = v end changed() say("Настройки сброшены") end)
Toggle(pCfg, "Автосохранение (default)", "autoSave")
Bind(pCfg, "Клавиша меню", "menuBind")
status.Text = status.Text ~= "" and status.Text or listText()

-- снег
local snow = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Active = false}, panel)
local flakes = {}
for i = 1, 45 do
	local s = math.random(2, 5)
	local f = new("Frame", {Size = UDim2.fromOffset(s, s), BackgroundColor3 = WHITE, BackgroundTransparency = math.random(25, 70) / 100, BorderSizePixel = 0, ZIndex = 20}, snow)
	corner(f, 5)
	flakes[i] = {f = f, x = math.random(), y = math.random(), v = math.random(18, 46), d = math.random() * 6.28}
end

-- открытие / закрытие
local function setOpen(v)
	open = v
	if v then panel.Visible = true end
	TS:Create(panel, TweenInfo.new(.35, Enum.EasingStyle.Quint), {GroupTransparency = v and 0 or 1}):Play()
	TS:Create(scale, TweenInfo.new(.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = v and 1 or .92}):Play()
	TS:Create(blur, TweenInfo.new(.35), {Size = v and math.clamp(cfg.blurStrength,0,56) or 0}):Play()
	if not v then task.delay(.36, function() if not open then panel.Visible = false end end) end
end
on(RS.RenderStepped, function(dt)
	if not open then return end
	local W, H = panel.AbsoluteSize.X / scale.Scale, panel.AbsoluteSize.Y / scale.Scale
	for _, k in ipairs(flakes) do
		k.y += k.v * dt / H
		k.d += dt
		if k.y > 1.02 then k.y = -.02 k.x = math.random() end
		k.f.Position = UDim2.fromOffset(k.x * W + math.sin(k.d) * 10, k.y * H)
	end
end)

-- ===== Noclip: тестирование собственного плейса в Roblox Studio =====
local noclipParts = {}
local noclipCharacter
local function restoreNoclip()
	for part, original in pairs(noclipParts) do
		if part.Parent then part.CanCollide = original end
	end
	table.clear(noclipParts)
	noclipCharacter = nil
end
on(RS.Stepped, function()
	if not STUDIO or not cfg.noclipOn then
		if noclipCharacter then restoreNoclip() end
		return
	end
	local c = LP.Character
	if c ~= noclipCharacter then restoreNoclip() noclipCharacter = c end
	if not c then return end
	for _, part in ipairs(c:GetDescendants()) do
		if part:IsA("BasePart") then
			if noclipParts[part] == nil then noclipParts[part] = part.CanCollide end
			if part.CanCollide then part.CanCollide = false end
		end
	end
end)

-- ===== Логика: WalkSpeed =====
local defaultWS, wasOn = 16, false
on(RS.Heartbeat, function()
	local c = LP.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h then return end
	if cfg.walkOn then
		if h.WalkSpeed ~= cfg.walkSpeed then h.WalkSpeed = cfg.walkSpeed end
		wasOn = true
	else
		if wasOn then h.WalkSpeed = defaultWS wasOn = false else defaultWS = h.WalkSpeed end
	end
end)

-- ===== Логика: плавный FOV =====
local defFov, fovBack = workspace.CurrentCamera.FieldOfView, false
on(RS.RenderStepped, function(dt)
	local cam = workspace.CurrentCamera
	local a = 1 - math.exp(-cfg.fovSpeed * dt)
	if cfg.fovOn then
		fovBack = true
		cam.FieldOfView += (cfg.fov - cam.FieldOfView) * a
	elseif fovBack then
		cam.FieldOfView += (defFov - cam.FieldOfView) * a
		if math.abs(cam.FieldOfView - defFov) < .1 then cam.FieldOfView = defFov fovBack = false end
	else
		defFov = cam.FieldOfView
	end
end)

-- ===== Логика: телепорт =====
local function root(c) return c and c:FindFirstChild("HumanoidRootPart") end
local function findTarget()
	local cam, mine = workspace.CurrentCamera, root(LP.Character)
	if not mine then return end
	local best, bestA
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p ~= LP and root(p.Character)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h and hum and hum.Health > 0 then
			local d = (h.Position - mine.Position).Magnitude
			if d >= cfg.tpMin and d <= cfg.tpMax then
				local dir = (h.Position - cam.CFrame.Position).Unit
				local a = math.deg(math.acos(math.clamp(cam.CFrame.LookVector:Dot(dir), -1, 1)))
				if a <= cfg.tpAngle and (not bestA or a < bestA) then best, bestA = h, a end
			end
		end
	end
	return best
end
local lastTp = 0
local function tryTeleport()
	if os.clock() - lastTp < cfg.tpCooldown then return end
	local mine, t = root(LP.Character), findTarget()
	if not (mine and t) then return end
	lastTp = os.clock()
	local dest
	if cfg.tpMethod == "Behind" then
		dest = t.CFrame * CFrame.new(0, 0, 3.5)
	else
		local dir = (mine.Position - t.Position) * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > .1 and dir.Unit or Vector3.new(0, 0, 1)
		local p = t.Position + dir * 3.5
		dest = CFrame.lookAt(p, Vector3.new(t.Position.X, p.Y, t.Position.Z))
	end
	if cfg.tpMethod == "Smooth" then TS:Create(mine, TweenInfo.new(.25, Enum.EasingStyle.Quad), {CFrame = dest}):Play()
	else mine.CFrame = dest end
	return true
end
on(RS.Heartbeat, function() if cfg.tpOn and cfg.tpAuto then tryTeleport() end end)

-- ===== Логика: невидимость (под картой) =====
local inv = {under = false, uy = 0, surf = 0, hh = 3, plat = nil, char = nil}
local function revealHeld()
	if UIS:GetFocusedTextBox() then return false end
	local ok, k = pcall(function() return Enum.KeyCode[cfg.invisReveal] end)
	if not ok or not k then return false end
	if UIS:IsKeyDown(k) then return true end
	return cfg.invisReveal == "LeftShift" and UIS:IsKeyDown(Enum.KeyCode.RightShift)
end
local function rayParams()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = {LP.Character, inv.plat}
	return rp
end
local function dropPlat() if inv.plat then inv.plat:Destroy() inv.plat = nil end end
local function enterUnder(r)
	local pos = r.Position
	local res = workspace:Raycast(pos, Vector3.new(0, -10, 0), rayParams())
	inv.hh = res and (pos.Y - res.Position.Y) or 3
	inv.surf, inv.uy = pos.Y, pos.Y - cfg.invisDepth
	inv.plat = inv.plat or new("Part", {Anchored = true, CanCollide = true, Transparency = 1, Size = Vector3.new(80, 1, 80)}, workspace)
	r.CFrame = CFrame.new(pos.X, inv.uy, pos.Z) * (r.CFrame - r.CFrame.Position)
	r.AssemblyLinearVelocity = Vector3.zero
	inv.under = true
	LP.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
end
local function leaveUnder(r)
	local pos = r.Position
	local res = workspace:Raycast(Vector3.new(pos.X, inv.surf + 8, pos.Z), Vector3.new(0, -400, 0), rayParams())
	local y = res and (res.Position.Y + inv.hh + .2) or inv.surf
	r.CFrame = CFrame.new(pos.X, y, pos.Z) * (r.CFrame - r.CFrame.Position)
	r.AssemblyLinearVelocity = Vector3.zero
	inv.under = false
	dropPlat()
	LP.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Zoom
end
local function invisStep()
	local c = LP.Character
	local r, h = root(c), c and c:FindFirstChildOfClass("Humanoid")
	if c ~= inv.char then inv.char = c inv.under = false dropPlat() end
	if not (r and h) then return end
	local want = cfg.invisOn and h.Health > 0 and not revealHeld()
	if want and not inv.under then enterUnder(r)
	elseif not want and inv.under then
		if h.Health > 0 then leaveUnder(r) else inv.under = false dropPlat() end
	end
	if inv.under and inv.plat then
		inv.plat.CFrame = CFrame.new(r.Position.X, inv.uy - inv.hh - .5, r.Position.Z)
		if r.Position.Y < inv.uy - 6 then r.CFrame += Vector3.new(0, inv.uy - r.Position.Y, 0) r.AssemblyLinearVelocity = Vector3.zero end
	end
end
RS:BindToRenderStep("AEROUZ_cam", Enum.RenderPriority.Camera.Value + 1, function()
	if inv.under then local cam = workspace.CurrentCamera cam.CFrame += Vector3.new(0, inv.surf - inv.uy, 0) end
end)

-- ===== Логика: прозрачность и godmode =====
local orig, invisWas, godWas = setmetatable({}, {__mode = "k"}), false, false
local function playerState()
	local c = LP.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h then return end
	if inv.under or invisWas then
		for _, d in ipairs(c:GetDescendants()) do
			if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
				if inv.under then
					if orig[d] == nil then orig[d] = d.Transparency end
					d.Transparency = 1
				elseif orig[d] ~= nil then
					d.Transparency = orig[d]
					orig[d] = nil
				end
			end
		end
		h.DisplayDistanceType = inv.under and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
		invisWas = inv.under
	end
	if cfg.godOn then
		godWas = true
		h.BreakJointsOnDeath = false
		h:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		if h.Health > 0 and h.Health < h.MaxHealth then h.Health = h.MaxHealth end
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") and d.CanTouch then d.CanTouch = false end end
	elseif godWas then
		godWas = false
		h:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") then d.CanTouch = true end end
	end
end
on(RS.Heartbeat, function() invisStep() playerState() end)

-- ===== Логика: ESP =====
local esp = {}
local function hit(str)
	str = str:lower()
	for w in cfg.killerWords:lower():gmatch("[^,]+") do
		w = w:match("^%s*(.-)%s*$")
		if w ~= "" and str:find(w, 1, true) then return true end
	end
	return false
end
local function isKiller(p)
	if p.Team and hit(p.Team.Name) then return true end
	local c = p.Character
	if c then
		if c.Parent and c.Parent ~= workspace and hit(c.Parent.Name) then return true end
		for _, a in ipairs({"Killer", "IsKiller", "Role", "Team"}) do
			local v = c:GetAttribute(a)
			if v == nil then v = p:GetAttribute(a) end
			if v == true or (type(v) == "string" and hit(v)) then return true end
		end
	end
	return false
end
local function dropEsp(p) local e = esp[p] if e then e.hl:Destroy() e.bb:Destroy() esp[p] = nil end end
local lastEsp = 0
on(RS.Heartbeat, function()
	if os.clock() - lastEsp < .1 then return end
	lastEsp = os.clock()
	local me = root(LP.Character)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			local c = p.Character
			local r = root(c)
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if cfg.espOn and r and hum and hum.Health > 0 then
				local e = esp[p]
				if not e or e.c ~= c then
					dropEsp(p)
					local hl = new("Highlight", {Adornee = c, FillTransparency = .65, OutlineTransparency = 0, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop}, gui)
					local bb = new("BillboardGui", {Adornee = c:FindFirstChild("Head") or r, AlwaysOnTop = true, Size = UDim2.fromOffset(200, 36), StudsOffset = Vector3.new(0, 2.6, 0)}, gui)
					local lb = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14, TextStrokeTransparency = .3}, bb)
					e = {c = c, hl = hl, bb = bb, lb = lb}
					esp[p] = e
				end
				local k = isKiller(p)
				local col = k and RED or GREEN
				e.hl.FillColor, e.hl.OutlineColor, e.lb.TextColor3 = col, col, col
				e.bb.Enabled = cfg.espNames
				e.lb.Text = p.DisplayName .. (k and " [ПРЕСЛЕДОВАТЕЛЬ]" or "") .. (me and (" [" .. math.floor((r.Position - me.Position).Magnitude) .. "]") or "")
			else
				dropEsp(p)
			end
		end
	end
end)
on(Players.PlayerRemoving, dropEsp)

-- ===== Логика: разворот на 360° =====
local spinning = false
function doSpin()
	local r = root(LP.Character)
	if spinning or not r then return end
	spinning = true
	notify("360°", true)
	local total, t0, last = math.rad(360 * cfg.spinTurns), os.clock(), 0
	local con
	con = on(RS.RenderStepped, function()
		local a = math.min((os.clock() - t0) / cfg.spinTime, 1)
		local rot = total * math.sin(a * math.pi / 2)
		if r.Parent then r.CFrame = r.CFrame * CFrame.Angles(0, rot - last, 0) end
		last = rot
		if a >= 1 or not r.Parent then con:Disconnect() spinning = false notify("360°", false) end
	end)
end

-- ===== Ввод =====
on(UIS.InputBegan, function(i, gp)
	if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if listening then local f = listening_cb listening_cb = nil if f then f(i.KeyCode) end return end
	if UIS:GetFocusedTextBox() then return end
	local n = i.KeyCode.Name
	if n == cfg.menuBind or (cfg.menuBind == "LeftControl" and n == "RightControl") then setOpen(not open) notify("Menu",open) return end
	if gp then return end
	if n == cfg.walkBind then
		cfg.walkOn = not cfg.walkOn flash(cfg.walkOn) notify("WalkSpeed",cfg.walkOn) changed()
	elseif n == cfg.tpBind and cfg.tpOn then
		if tryTeleport() then notify("Teleport",true) end
	elseif n == cfg.invisBind then
		cfg.invisOn = not cfg.invisOn flash(cfg.invisOn) notify("Невидимость",cfg.invisOn) changed()
	elseif n == cfg.noclipBind then
		if STUDIO then
			cfg.noclipOn = not cfg.noclipOn
			flash(cfg.noclipOn) notify("Noclip",cfg.noclipOn) changed()
		else notify("Noclip (Studio)",false) end
	elseif n == cfg.spinBind then doSpin() end
end)

-- ===== Старт =====
readCfg("default")
refs[#refs + 1] = function() hint.Text = cfg.menuBind:gsub("Control", "Ctrl") .. " — меню" end
select("Движение")
refreshAll()
on(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
	place(panel, cfg.panelX, cfg.panelY)
	place(bindHud, cfg.bindsX, cfg.bindsY)
end)

_G.AEROUZ_CLEANUP = function()
	cfg.invisOn, cfg.godOn, cfg.walkOn, cfg.noclipOn = false, false, false, false
	toastToken += 1
	saveToken += 1
	if toastTween then toastTween:Cancel() end
	restoreNoclip()
	pcall(invisStep)
	pcall(playerState)
	pcall(function() RS:UnbindFromRenderStep("AEROUZ_cam") end)
	dropPlat()
	pcall(function() LP.Character.Humanoid.WalkSpeed = defaultWS end)
	for _, c in ipairs(conns) do c:Disconnect() end
	gui:Destroy() blur:Destroy()
end
