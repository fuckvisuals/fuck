--[[ AEROUZ Glass Menu
  Ctrl      — открыть / закрыть меню (клавишу можно сменить во вкладке «Конфиг»)
  C         — включить / выключить WalkSpeed (тоже меняется)
  V         — телепорт к игроку, на которого вы смотрите (если не включён авто-режим)
  Края экрана вспыхивают зелёным при включении и красным при выключении.
  Конфиги сохраняются в папку AEROUZ (нужны writefile/readfile).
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
	walkOn = false, walkSpeed = 32, walkBind = "C",
	fovOn = false, fov = 90, fovSpeed = 8,
	tpOn = false, tpAuto = false, tpBind = "V", tpMethod = "Instant",
	tpMin = 2, tpMax = 80, tpAngle = 8, tpCooldown = 1.5,
}
local cfg = {}
for k, v in pairs(DEFAULT) do cfg[k] = v end

local function path(name) return DIR .. "/" .. name .. ".json" end
local function writeCfg(name)
	if not HAS_FS then return false end
	pcall(function() if not isfolder(DIR) then makefolder(DIR) end end)
	return (pcall(writefile, path(name), Http:JSONEncode(cfg)))
end
local function readCfg(name)
	if not HAS_FS or not isfile(path(name)) then return false end
	local ok, d = pcall(function() return Http:JSONDecode(readfile(path(name))) end)
	if not ok or type(d) ~= "table" then return false end
	for k, v in pairs(DEFAULT) do if type(d[k]) == type(v) then cfg[k] = d[k] end end
	return true
end
local function listCfg()
	local out = {}
	if HAS_FS and listfiles then
		pcall(function() for _, p in ipairs(listfiles(DIR)) do local n = p:match("([^/\\]+)%.json$") if n then out[#out + 1] = n end end end)
	end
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
	if cfg.autoSave and HAS_FS then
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
local function Toggle(page, text, key, cb)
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
	track.Activated:Connect(function() cfg[key] = not cfg[key] if cb then cb(cfg[key]) end changed() end)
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

-- вкладки
local pMove, pTp, pCfg = Page("Движение"), Page("Телепорт"), Page("Конфиг")
Toggle(pMove, "WalkSpeed", "walkOn", flash)
Slider(pMove, "Скорость", "walkSpeed", 16, 200, 1, "%d")
Bind(pMove, "Клавиша WalkSpeed", "walkBind")
Toggle(pMove, "FOV", "fovOn")
Slider(pMove, "Угол обзора", "fov", 30, 120, 1, "%d°")
Slider(pMove, "Плавность FOV", "fovSpeed", 1, 20, 1, "%d")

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
local status = new("TextLabel", {Font = FONT, TextSize = 13, TextColor3 = WHITE, TextTransparency = .35, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 36), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = HAS_FS and "" or "Запись файлов недоступна: конфиг не сохранится между запусками."}, pCfg)
local function cname() return (nameBox.Text:gsub("[^%w_%-]", "")) ~= "" and (nameBox.Text:gsub("[^%w_%-]", "")) or "default" end
local function say(t) status.Text = t end
local function listText() local l = listCfg() return #l > 0 and ("Сохранено: " .. table.concat(l, ", ")) or "Сохранённых конфигов нет" end
Button(pCfg, "Сохранить конфиг", function() say(writeCfg(cname()) and ("Сохранено: " .. cname() .. ". " .. listText()) or "Не удалось сохранить") end)
Button(pCfg, "Загрузить конфиг", function() if readCfg(cname()) then refreshAll() say("Загружено: " .. cname()) else say("Конфиг не найден: " .. cname()) end end)
Button(pCfg, "Удалить конфиг", function() local ok = HAS_FS and delfile and pcall(delfile, path(cname())) say(ok and ("Удалено: " .. cname()) or "Не удалось удалить") end)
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
local open = false
local function setOpen(v)
	open = v
	if v then panel.Visible = true end
	TS:Create(panel, TweenInfo.new(.35, Enum.EasingStyle.Quint), {GroupTransparency = v and 0 or 1}):Play()
	TS:Create(scale, TweenInfo.new(.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = v and 1 or .92}):Play()
	TS:Create(blur, TweenInfo.new(.35), {Size = v and 14 or 0}):Play()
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
end
on(RS.Heartbeat, function() if cfg.tpOn and cfg.tpAuto then tryTeleport() end end)

-- ===== Ввод =====
on(UIS.InputBegan, function(i, gp)
	if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if listening then local f = listening_cb listening_cb = nil if f then f(i.KeyCode) end return end
	if UIS:GetFocusedTextBox() then return end
	local n = i.KeyCode.Name
	if n == cfg.menuBind or (cfg.menuBind == "LeftControl" and n == "RightControl") then setOpen(not open) return end
	if gp then return end
	if n == cfg.walkBind then cfg.walkOn = not cfg.walkOn flash(cfg.walkOn) changed()
	elseif n == cfg.tpBind and cfg.tpOn then tryTeleport() end
end)

-- ===== Старт =====
readCfg("default")
refs[#refs + 1] = function() hint.Text = cfg.menuBind:gsub("Control", "Ctrl") .. " — меню" end
select("Движение")
refreshAll()

_G.AEROUZ_CLEANUP = function()
	for _, c in ipairs(conns) do c:Disconnect() end
	gui:Destroy() blur:Destroy()
end
