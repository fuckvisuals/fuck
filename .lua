--[[
    lua  —  liquid glass hub
    Открытие меню: LeftControl (меняется в Settings > Разное)
    Все бинды: клик по кнопке клавиши -> нажми новую (Esc = убрать), клик по Toggle/Hold = смена режима
]]

local Players   = game:GetService("Players")
local UIS       = game:GetService("UserInputService")
local TS        = game:GetService("TweenService")
local RS        = game:GetService("RunService")
local Lighting  = game:GetService("Lighting")
local Http      = game:GetService("HttpService")
local Stats     = game:GetService("Stats")

local lp    = Players.LocalPlayer
local mouse = lp:GetMouse()

---------------------------------------------------------------- utils
local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(52, 199, 89)
local OFFC  = Color3.fromRGB(78, 82, 96)
local GRAY  = Color3.fromRGB(165, 172, 188)
local DARK  = Color3.fromRGB(16, 20, 30)

local function guiParent()
    local ok, r = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if ok and r then return r end
    return lp:WaitForChild("PlayerGui")
end

pcall(function()
    local old = guiParent():FindFirstChild("luaHub")
    if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "luaHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = guiParent()

local function new(class, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then o[k] = v end
    end
    if props.Parent then o.Parent = props.Parent end
    return o
end

local function tween(o, t, props, style, dir)
    local tw = TS:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r), Parent = o}) end
local function stroke(o, c, t, th)
    return new("UIStroke", {Color = c, Transparency = t, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = o})
end

local conns = {}
local function conn(sig, fn)
    local c = sig:Connect(fn)
    table.insert(conns, c)
    return c
end

-- liquid glass: тёмная подложка + мягкий градиент + светящаяся кромка
local function glass(o, transp)
    o.BackgroundColor3 = DARK
    o.BackgroundTransparency = transp or 0.3
    new("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 165, 195)),
        Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.18)}),
        Rotation = 60, Parent = o,
    })
    local st = stroke(o, WHITE, 0.4, 1.3)
    new("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.1),
            NumberSequenceKeypoint.new(0.5, 0.88),
            NumberSequenceKeypoint.new(1, 0.35),
        }),
        Rotation = 45, Parent = st,
    })
end

local nice = {
    LeftControl = "LCtrl", RightControl = "RCtrl", LeftShift = "LShift", RightShift = "RShift",
    LeftAlt = "LAlt", RightAlt = "RAlt", MouseButton3 = "MMB", MouseButton2 = "RMB",
    Return = "Enter", Backspace = "Bksp",
}
local function keyName(k) if not k then return "—" end return nice[k.Name] or k.Name end

local function matchKey(input, key)
    if not key then return false end
    if key.EnumType == Enum.KeyCode then return input.KeyCode == key end
    return input.UserInputType == key
end

---------------------------------------------------------------- accent
local themes = {
    {"Ocean",  Color3.fromRGB(96, 165, 250)},
    {"Rose",   Color3.fromRGB(251, 113, 133)},
    {"Mint",   Color3.fromRGB(94, 234, 212)},
    {"Amber",  Color3.fromRGB(251, 191, 36)},
    {"Violet", Color3.fromRGB(167, 139, 250)},
}
local accent = themes[1][2]
local accentHooks = {}
local function onAccent(fn) table.insert(accentHooks, fn) fn(accent) end
local function setAccent(c) accent = c for _, f in ipairs(accentHooks) do f(c) end end

---------------------------------------------------------------- character helpers
local function getHRP() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end

---------------------------------------------------------------- hotbar (уведомление сверху)
local hotbar = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -70),
    Size = UDim2.fromOffset(230, 42), Parent = gui,
})
glass(hotbar, 0.25) corner(hotbar, 21)
local hbDot = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = GREEN, Parent = hotbar})
corner(hbDot, 5)
local hbText = new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -50, 1, 0),
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
    RichText = true, Text = "", Parent = hotbar,
})
-- музыкальный плеер: управление прямо в хотбаре
local Music = {active = false}
Music.text = function() return "" end

hbText.TextTruncate = Enum.TextTruncate.AtEnd
local hbCtl = new("Frame", {
    BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
    Size = UDim2.fromOffset(200, 34), Visible = false, Parent = hotbar,
})
local function ctlBtn(x, text, size, cb)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(38, 34), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9,
        AutoButtonColor = false, Text = text, Font = Enum.Font.GothamBold, TextSize = size, TextColor3 = WHITE, Parent = hbCtl,
    })
    corner(b, 10)
    b.MouseEnter:Connect(function() tween(b, 0.2, {BackgroundTransparency = 0.78}) end)
    b.MouseLeave:Connect(function() tween(b, 0.2, {BackgroundTransparency = 0.9}) end)
    b.MouseButton1Click:Connect(cb)
    return b
end
ctlBtn(0,   "‹‹", 16, function() Music.prev() end)
local hbPlay = ctlBtn(40, "▶", 14, function() Music.toggle() end)
ctlBtn(80,  "››", 16, function() Music.next() end)
ctlBtn(124, "–",  18, function() Music.vol(-10) end)
ctlBtn(162, "+",  18, function() Music.vol(10) end)
function Music.icon(playing) hbPlay.Text = playing and "II" or "▶" end

local hbToken = 0
local function hbShow() tween(hotbar, 0.45, {Position = UDim2.new(0.5, 0, 0, 18)}, Enum.EasingStyle.Back) end
local function hbHide() tween(hotbar, 0.4, {Position = UDim2.new(0.5, 0, 0, -70)}, Enum.EasingStyle.Quint, Enum.EasingDirection.In) end

function Music.layout()
    hbCtl.Visible = Music.active
    hbText.Size = UDim2.new(1, Music.active and -250 or -50, 1, 0)
    tween(hotbar, 0.4, {Size = UDim2.fromOffset(Music.active and 490 or 230, 42)})
end
function Music.showTrack()
    hbToken += 1
    hbDot.BackgroundColor3 = accent
    hbText.Text = Music.text()
    hbShow()
end

local function notify(text, state)
    hbToken += 1
    local my = hbToken
    if state == nil then
        hbDot.BackgroundColor3 = accent
        hbText.Text = text
    else
        hbDot.BackgroundColor3 = state and GREEN or Color3.fromRGB(255, 69, 58)
        hbText.Text = text .. '  <font color="#' .. (state and GREEN or Color3.fromRGB(255, 69, 58)):ToHex() .. '">' .. (state and "ON" or "OFF") .. "</font>"
    end
    hbShow()
    task.delay(1.8, function()
        if my ~= hbToken then return end
        if Music.active then
            hbDot.BackgroundColor3 = accent
            hbText.Text = Music.text()   -- хотбар остаётся, пока включён плеер
        else
            hbHide()
        end
    end)
end

---------------------------------------------------------------- features core
local Features, order = {}, {}
local refreshList = function() end
local menuKey, menuMode = Enum.KeyCode.LeftControl, "Toggle"

local function addFeature(def)
    local f = {
        id = def.id, name = def.name, kind = def.kind, key = def.key, mode = "Toggle",
        on = def.on or false, val = def.val, onChange = def.onChange, fire = def.fire, ui = {},
    }
    Features[def.id] = f
    table.insert(order, f)

    function f:Set(v, silent)
        if self.on == v then return end
        self.on = v
        if self.ui.setSwitch then self.ui.setSwitch(v) end
        if self.onChange then
            local res = self.onChange(v)
            if res == false then
                self.on = not v
                if self.ui.setSwitch then self.ui.setSwitch(self.on) end
                notify(def.failMsg or "Недоступно")
                refreshList()
                return
            end
        end
        if not silent then notify(self.name, v) end
        refreshList()
    end
    return f
end

local function press(f, down)
    if f.mode == "Hold" then
        if f.kind == "state" then
            f:Set(down)
        else
            f.holding = down
            if down and f.on and f.fire then f.fire() end
        end
    elseif down then
        if f.kind == "state" then
            f:Set(not f.on)
        elseif f.on and f.fire then
            f.fire()
        end
    end
end

---------------------------------------------------------------- feature logic
-- WalkSpeed
local origWS = 16
addFeature({
    id = "walk", name = "WalkSpeed", kind = "state", key = Enum.KeyCode.C, val = 32,
    onChange = function(v)
        local h = getHum()
        if not h then return false end
        if v then origWS = h.WalkSpeed else h.WalkSpeed = origWS end
    end, failMsg = "Нет персонажа",
})

-- Smooth FOV
local fovBase, fovAnim = 70, false
addFeature({
    id = "fov", name = "Smooth FOV", kind = "state", key = Enum.KeyCode.Z, val = 90,
    onChange = function(v)
        if v then fovBase = workspace.CurrentCamera.FieldOfView end
        fovAnim = true
    end,
})

-- Void (R)
local voidPos
addFeature({
    id = "void", name = "Void Hide", kind = "state", key = Enum.KeyCode.R,
    onChange = function(v)
        local hrp = getHRP()
        if not hrp then return false end
        if v then
            voidPos = hrp.CFrame
        else
            hrp.Anchored = false
            if voidPos then hrp.CFrame = voidPos end
        end
    end, failMsg = "Нет персонажа",
})

-- Click TP (MMB)
addFeature({
    id = "clicktp", name = "Click TP", kind = "action", key = Enum.UserInputType.MouseButton3, on = true,
    fire = function()
        local hrp = getHRP()
        if not hrp or not mouse.Hit then return end
        local p = mouse.Hit.Position + Vector3.new(0, 3, 0)
        hrp.CFrame = CFrame.new(p) * (hrp.CFrame - hrp.CFrame.Position)
    end,
})

-- Behind (V)
local behindBack
local function lookTarget()
    local cam = workspace.CurrentCamera
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = {lp.Character}
    local r = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1000, rp)
    if not r then return end
    local m = r.Instance:FindFirstAncestorOfClass("Model")
    while m and not m:FindFirstChildOfClass("Humanoid") do
        m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
    end
    if m and m ~= lp.Character and Players:GetPlayerFromCharacter(m) then return m end
end
addFeature({
    id = "behind", name = "Behind Player", kind = "state", key = Enum.KeyCode.V,
    onChange = function(v)
        local hrp = getHRP()
        if not hrp then return false end
        if v then
            local t = lookTarget()
            local thrp = t and t:FindFirstChild("HumanoidRootPart")
            if not thrp then return false end
            behindBack = hrp.CFrame
            hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 3)
        elseif behindBack then
            hrp.CFrame = behindBack
            behindBack = nil
        end
    end, failMsg = "Игрок не в прицеле",
})

---------------------------------------------------------------- music player
local SoundService = game:GetService("SoundService")
local Market = game:GetService("MarketplaceService")
local playlist, trackIdx = {}, 1
local snd = Instance.new("Sound")
snd.Name = "luaMusic" snd.Volume = 0.5 snd.Looped = false snd.Parent = SoundService
snd:GetPropertyChangedSignal("Playing"):Connect(function() Music.icon(snd.Playing) end)
Music.render = function() end

-- Web Media: музыка из браузера/Spotify через локальный media_bridge.py
local httpReq = request or http_request or (syn and syn.request) or (http and http.request)
local BRIDGE = "http://127.0.0.1:8765"
local Web = {title = "", artist = "", playing = false}
local function bridge(path, method)
    if not httpReq then return nil end
    local ok, res = pcall(httpReq, {Url = BRIDGE .. path, Method = method or "GET"})
    if ok and res and res.StatusCode == 200 then return res.Body end
end
function Web.poll()
    local body = bridge("/now")
    if not body then return false end
    local ok, d = pcall(function() return Http:JSONDecode(body) end)
    if not ok or type(d) ~= "table" then return false end
    Web.title, Web.artist, Web.playing = d.title or "", d.artist or "", d.playing and true or false
    return true
end
function Web.cmd(c)
    task.spawn(function()
        bridge("/cmd/" .. c, "POST")
        task.wait(0.25)
        Web.poll()
        Music.icon(Web.playing)
        if Features.web.on then Music.showTrack() end
    end)
end

local function loadTrack(i)
    if #playlist == 0 then return end
    trackIdx = ((i - 1) % #playlist) + 1
    snd.SoundId = "rbxassetid://" .. playlist[trackIdx].id
    snd.TimePosition = 0
end

Music.text = function()
    if Features.web and Features.web.on then
        local n = (Web.artist ~= "" and (Web.artist .. " — ") or "") .. (Web.title ~= "" and Web.title or "Ничего не играет")
        n = n:gsub("&", "&amp;"):gsub("<", "&lt;")
        return n .. '  <font color="#8c93a6">web</font>'
    end
    local t = playlist[trackIdx]
    local name = t and t.name or "—"
    name = name:gsub("&", "&amp;"):gsub("<", "&lt;")
    return string.format('%s  <font color="#8c93a6">%d%%</font>', name, Features.music and Features.music.val or 50)
end

function Music.play()
    if #playlist == 0 then return end
    if snd.SoundId == "" then loadTrack(trackIdx) end
    snd:Play()
end
function Music.toggle()
    if Features.web.on then Web.cmd("playpause") return end
    if not Music.active then return end
    if snd.Playing then snd:Pause() else snd:Play() end
end
local function step(d)
    if Features.web.on then Web.cmd(d > 0 and "next" or "prev") return end
    if not Music.active or #playlist == 0 then return end
    loadTrack(trackIdx + d)
    snd:Play()
    Music.render()
    Music.showTrack()
end
function Music.next() step(1) end
function Music.prev() step(-1) end
function Music.vol(d)
    if Features.web.on then Web.cmd(d > 0 and "volup" or "voldown") return end
    local f = Features.music
    f.val = math.clamp(f.val + d, 0, 100)
    if f.slider then f.slider.Set(f.val, true) end
    snd.Volume = f.val / 100
    if Music.active then Music.showTrack() end
end
function Music.select(i)
    loadTrack(i)
    Music.render()
    if Features.music.on then
        snd:Play()
        Music.showTrack()
    else
        Features.music:Set(true)
    end
end
function Music.add(id)
    local entry = {id = id, name = "Track " .. (#playlist + 1)}
    table.insert(playlist, entry)
    Music.render()
    task.spawn(function()
        local ok, info = pcall(function() return Market:GetProductInfo(tonumber(id)) end)
        if ok and info and info.Name then entry.name = info.Name Music.render() end
    end)
end
function Music.remove(i)
    table.remove(playlist, i)
    if #playlist == 0 then
        snd:Stop() snd.SoundId = ""
        trackIdx = 1
        if Features.music.on then Features.music:Set(false) end
    elseif i == trackIdx then
        loadTrack(trackIdx)
        if Music.active then snd:Play() Music.showTrack() end
    elseif i < trackIdx then
        trackIdx -= 1
    end
    Music.render()
end
function Music.setList(list)
    playlist = {}
    trackIdx = 1
    snd:Stop() snd.SoundId = ""
    for _, t in ipairs(list) do table.insert(playlist, {id = tostring(t.id), name = t.name or "Track"}) end
    Music.render()
end
snd.Ended:Connect(function() if Features.music.on and not Features.web.on then step(1) end end)

addFeature({
    id = "music", name = "Music Player", kind = "state", key = Enum.KeyCode.M, val = 50,
    onChange = function(v)
        if v then
            if #playlist == 0 then return false end
            Music.active = true
            Music.play()
            Music.render()
        else
            Music.active = Features.web.on
            snd:Pause()
        end
        Music.layout()
    end, failMsg = "Добавь трек во вкладке Player",
})
addFeature({
    id = "web", name = "Web Media", kind = "state", key = Enum.KeyCode.N,
    onChange = function(v)
        if v then
            if not httpReq or not Web.poll() then return false end
            Music.active = true
            Music.icon(Web.playing)
        else
            Music.active = Features.music.on
        end
        Music.layout()
    end, failMsg = "Запусти media_bridge.py на ПК",
})

task.spawn(function()
    while gui.Parent do
        if Features.web.on then
            local before = Web.title .. Web.artist
            if Web.poll() then
                Music.icon(Web.playing)
                if Web.title .. Web.artist ~= before then Music.showTrack() end
            end
        end
        task.wait(1)
    end
end)

addFeature({id = "mprev",  name = "Music Prev",  kind = "action", key = Enum.KeyCode.Comma,  on = true, fire = function() Music.prev() end})
addFeature({id = "mpause", name = "Music Pause", kind = "action", key = Enum.KeyCode.P,      on = true, fire = function() Music.toggle() end})
addFeature({id = "mnext",  name = "Music Next",  kind = "action", key = Enum.KeyCode.Period, on = true, fire = function() Music.next() end})

---------------------------------------------------------------- window
local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = Lighting

local win = new("CanvasGroup", {
    Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(580, 380), GroupTransparency = 1, Visible = false, Parent = gui,
})
glass(win, 0.3) corner(win, 22)
local winScale = new("UIScale", {Scale = 0.92, Parent = win})

-- снег (создаётся первым, чтобы быть под интерфейсом)
local snowOn = true
local flakes = {}
local snowHost = new("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = win})
for i = 1, 45 do
    local s = math.random(3, 6)
    local fr = new("Frame", {
        BackgroundColor3 = WHITE, BackgroundTransparency = math.random(25, 60) / 100,
        Size = UDim2.fromOffset(s, s), BorderSizePixel = 0, Parent = snowHost,
    })
    corner(fr, 3)
    flakes[i] = {fr = fr, x = math.random(0, 580), y = math.random(0, 380), sp = math.random(20, 55), dr = math.random(-12, 12), ph = math.random() * 6}
end

-- верхняя панель
local bar = new("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), Parent = win})
local titleDot = new("Frame", {Position = UDim2.fromOffset(22, 20), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = accent, Parent = bar})
corner(titleDot, 6)
new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(42, 0), Size = UDim2.fromOffset(120, 52),
    Font = Enum.Font.GothamBlack, TextSize = 22, Text = "lua", TextColor3 = WHITE,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = bar,
})
new("TextLabel", {
    BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(200, 52),
    Font = Enum.Font.GothamMedium, TextSize = 12, Text = "liquid glass", TextColor3 = GRAY,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = bar,
})
onAccent(function(c) titleDot.BackgroundColor3 = c end)

-- перетаскивание окна
local dragging, dragStart, startPos
bar.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        dragging, dragStart, startPos = true, i.Position, win.Position
    end
end)

local activeSlider
conn(UIS.InputChanged, function(i)
    if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
        if dragging then
            local d = i.Position - dragStart
            win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
        if activeSlider then activeSlider(i.Position.X) end
    end
end)
conn(UIS.InputEnded, function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        dragging = false
        activeSlider = nil
    end
end)

---------------------------------------------------------------- icons (векторные, из фигур)
local function makeIcon(kind, parent)
    local ic = new("Frame", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(22, 22), Parent = parent,
    })
    local function outline(x, y, w, h, r)
        local f = new("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = ic})
        corner(f, r) stroke(f, WHITE, 0, 1.5)
    end
    local function fill(x, y, w, h, r)
        local f = new("Frame", {BackgroundColor3 = WHITE, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = ic})
        corner(f, r)
    end
    if kind == "main" then
        outline(2, 2, 7, 7, 3) outline(13, 2, 7, 7, 3) outline(2, 13, 7, 7, 3) outline(13, 13, 7, 7, 3)
    elseif kind == "player" then
        outline(7, 2, 8, 8, 4) outline(3, 14, 16, 6, 3)
    else
        outline(5, 5, 12, 12, 6) fill(9, 9, 4, 4, 2)
        fill(10, 0, 2, 3, 1) fill(10, 19, 2, 3, 1) fill(0, 10, 3, 2, 1) fill(19, 10, 3, 2, 1)
    end
    return ic
end
local function tint(ic, c)
    for _, d in ipairs(ic:GetDescendants()) do
        if d:IsA("UIStroke") then d.Color = c
        elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then d.BackgroundColor3 = c end
    end
end

---------------------------------------------------------------- ui widgets
local function rowBase(parent, h)
    local r = new("Frame", {Size = UDim2.new(1, -6, 0, h), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, BorderSizePixel = 0, Parent = parent})
    corner(r, 12) stroke(r, WHITE, 0.9, 1)
    return r
end

local function newScroll(parent)
    local s = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
        ScrollBarThickness = 2, ScrollBarImageColor3 = GRAY, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = parent,
    })
    new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s})
    new("UIPadding", {PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), Parent = s})
    return s
end

local function makeSwitch(parent, initial, cb)
    local track = new("TextButton", {
        Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(46, 28), BackgroundColor3 = initial and GREEN or OFFC, Parent = parent,
    })
    corner(track, 14)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(24, 24), Position = initial and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
        BackgroundColor3 = WHITE, Parent = track,
    })
    corner(knob, 12)
    stroke(knob, Color3.new(0, 0, 0), 0.85, 1)
    local state = initial
    local obj = {btn = track}
    function obj.Set(v)
        state = v
        tween(track, 0.25, {BackgroundColor3 = v and GREEN or OFFC})
        tween(knob, 0.3, {Position = v and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)}, Enum.EasingStyle.Back)
    end
    track.MouseButton1Click:Connect(function() cb(not state) end)
    return obj
end

local function makeSlider(parent, y, min, max, val, cb)
    local holder = new("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 16, 0, y), Size = UDim2.new(1, -32, 0, 24), Parent = parent})
    local track = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, -56, 0, 6),
        BackgroundColor3 = WHITE, BackgroundTransparency = 0.85, BorderSizePixel = 0, Parent = holder,
    })
    corner(track, 3)
    local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = track})
    corner(fill, 3)
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = WHITE, ZIndex = 2, Parent = track,
    })
    corner(knob, 9) stroke(knob, Color3.new(0, 0, 0), 0.85, 1)
    local lab = new("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(46, 24),
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Right, Parent = holder,
    })
    onAccent(function(c) fill.BackgroundColor3 = c end)

    local obj = {}
    local function apply(v, silent)
        v = math.clamp(math.floor(v + 0.5), min, max)
        val = v
        local a = (v - min) / (max - min)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        lab.Text = tostring(v)
        if not silent then cb(v) end
    end
    local function fromX(x)
        apply(min + (max - min) * math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
    end
    holder.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            activeSlider = fromX
            fromX(i.Position.X)
        end
    end)
    apply(val, true)
    obj.Set = apply
    obj.Get = function() return val end
    return obj
end

local function pill(parent, text, w, rightOff, y)
    local b = new("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -rightOff, 0, y), Size = UDim2.fromOffset(w, 28),
        BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, AutoButtonColor = false, Text = text,
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = GRAY, Parent = parent,
    })
    corner(b, 9)
    b.MouseEnter:Connect(function() tween(b, 0.2, {BackgroundTransparency = 0.78}) end)
    b.MouseLeave:Connect(function() tween(b, 0.2, {BackgroundTransparency = 0.88}) end)
    return b
end

local listening = false
local function bindButton(btn, setKey)
    btn.MouseButton1Click:Connect(function()
        if listening then return end
        listening = true
        btn.Text = "..."
        local c
        c = UIS.InputBegan:Connect(function(i)
            local k
            if i.UserInputType == Enum.UserInputType.Keyboard then k = i.KeyCode
            elseif i.UserInputType == Enum.UserInputType.MouseButton2 or i.UserInputType == Enum.UserInputType.MouseButton3 then k = i.UserInputType end
            if not k then return end
            c:Disconnect()
            task.defer(function() listening = false end)
            setKey(k ~= Enum.KeyCode.Escape and k or nil)
        end)
    end)
end

local function featureRow(page, f, sl)
    local r = rowBase(page, sl and 94 or 52)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(210, 52),
        Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = WHITE, Text = f.name,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
    })
    local sw = makeSwitch(r, f.on, function(v) f:Set(v) end)
    sw.btn.Position = UDim2.new(1, -14, 0, 26)
    f.ui.setSwitch = sw.Set

    local keyB  = pill(r, keyName(f.key), 58, 70, 26)
    local modeB = pill(r, f.mode, 62, 134, 26)
    keyB.TextColor3 = WHITE

    f.ui.refresh = function()
        keyB.Text = keyName(f.key)
        modeB.Text = f.mode
        tween(modeB, 0.2, {TextColor3 = f.mode == "Hold" and accent or GRAY})
    end
    bindButton(keyB, function(k) f.key = k f.ui.refresh() refreshList() end)
    modeB.MouseButton1Click:Connect(function()
        f.mode = f.mode == "Toggle" and "Hold" or "Toggle"
        f.ui.refresh() refreshList()
    end)

    if sl then
        f.slider = makeSlider(r, 58, sl.min, sl.max, f.val, function(v) f.val = v end)
    end
    return r
end

local function simpleRow(page, name, initial, cb)
    local r = rowBase(page, 48)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(260, 48),
        Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, Text = name,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
    })
    local sw = makeSwitch(r, initial, function(v) cb(v) end)
    sw.btn.Position = UDim2.new(1, -14, 0, 24)
    return sw
end

---------------------------------------------------------------- sidebar + pages
local sidebar = new("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 58), Size = UDim2.fromOffset(52, 300), Parent = win})
new("UIListLayout", {Padding = UDim.new(0, 8), Parent = sidebar})
local content = new("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(76, 56), Size = UDim2.new(1, -90, 1, -70), Parent = win})

local tabs = {}
local currentTab = 1
local function selectTab(i, instant)
    currentTab = i
    for idx, t in ipairs(tabs) do
        local sel = idx == i
        tween(t.btn, 0.25, {BackgroundTransparency = sel and 0.78 or 1, BackgroundColor3 = sel and accent or WHITE})
        tint(t.icon, sel and accent or GRAY)
        if sel then
            t.page.Visible = true
            if not instant then
                t.page.Position = UDim2.fromOffset(0, 12)
                tween(t.page, 0.35, {Position = UDim2.fromOffset(0, 0)})
            end
        else
            t.page.Visible = false
        end
    end
end
local function addTab(kind)
    local btn = new("TextButton", {Size = UDim2.fromOffset(52, 46), BackgroundColor3 = WHITE, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = sidebar})
    corner(btn, 14)
    local icon = makeIcon(kind, btn)
    local page = new("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = content})
    table.insert(tabs, {btn = btn, icon = icon, page = page})
    local idx = #tabs
    btn.MouseButton1Click:Connect(function() selectTab(idx) end)
    return page
end
onAccent(function() if #tabs > 0 then selectTab(currentTab, true) end end)

-- Main
local mainPage = addTab("main")
local mainScroll = newScroll(mainPage)
featureRow(mainScroll, Features.walk, {min = 16, max = 200})
featureRow(mainScroll, Features.fov, {min = 30, max = 120})

-- Player
local playerPage = addTab("player")
local playerScroll = newScroll(playerPage)
featureRow(playerScroll, Features.void)
featureRow(playerScroll, Features.clicktp)
featureRow(playerScroll, Features.behind)

-- плеер: громкость, управление и список треков
featureRow(playerScroll, Features.web)
featureRow(playerScroll, Features.music, {min = 0, max = 100})
featureRow(playerScroll, Features.mprev)
featureRow(playerScroll, Features.mpause)
featureRow(playerScroll, Features.mnext)

local addRow = rowBase(playerScroll, 52)
local idBox = new("TextBox", {
    Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -120, 0, 32), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9,
    Text = "", PlaceholderText = "ID звука (rbxassetid)", PlaceholderColor3 = GRAY, ClearTextOnFocus = false,
    Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Parent = addRow,
})
corner(idBox, 9)
new("UIPadding", {PaddingLeft = UDim.new(0, 10), Parent = idBox})
local addBtn = pill(addRow, "Добавить", 84, 12, 26)
addBtn.TextColor3 = WHITE
addBtn.MouseButton1Click:Connect(function()
    local id = idBox.Text:match("%d+")
    if id then idBox.Text = "" Music.add(id) end
end)

local trackHost = new("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = playerScroll})
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = trackHost})
Music.render = function()
    for _, c in ipairs(trackHost:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    for i, t in ipairs(playlist) do
        local r = new("Frame", {
            Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE, BackgroundTransparency = 0.95,
            BorderSizePixel = 0, LayoutOrder = i, Parent = trackHost,
        })
        corner(r, 10)
        local nm = new("TextButton", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -56, 1, 0), AutoButtonColor = false,
            Text = i .. ". " .. t.name, Font = Enum.Font.GothamMedium, TextSize = 13,
            TextColor3 = (i == trackIdx and Music.active) and accent or WHITE,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = r,
        })
        nm.MouseButton1Click:Connect(function() Music.select(i) end)
        local x = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(28, 28),
            BackgroundTransparency = 1, Text = "×", Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = GRAY, Parent = r,
        })
        x.MouseButton1Click:Connect(function() Music.remove(i) end)
    end
end

-- Settings
local setPage = addTab("settings")
local pillBar = new("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = setPage})
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = pillBar})
local subHost = new("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), Parent = setPage})
local subs = {}
local function selectSub(i)
    for idx, s in ipairs(subs) do
        local sel = idx == i
        s.page.Visible = sel
        tween(s.btn, 0.25, {BackgroundTransparency = sel and 0.7 or 0.92, BackgroundColor3 = sel and accent or WHITE})
        s.btn.TextColor3 = sel and WHITE or GRAY
    end
    subs.current = i
end
local function addSub(name)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(90, 32), BackgroundColor3 = WHITE, BackgroundTransparency = 0.92, AutoButtonColor = false,
        Text = name, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = GRAY, Parent = pillBar,
    })
    corner(b, 16)
    local sc = newScroll(subHost)
    sc.Visible = false
    table.insert(subs, {btn = b, page = sc})
    local idx = #subs
    b.MouseButton1Click:Connect(function() selectSub(idx) end)
    return sc
end
onAccent(function() if subs.current then selectSub(subs.current) end end)

local themePage = addSub("Темы")
local cfgPage   = addSub("Кфг")
local miscPage  = addSub("Разное")

-- Темы
local themeRow = rowBase(themePage, 96)
new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(200, 24),
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, Text = "Акцент", TextXAlignment = Enum.TextXAlignment.Left, Parent = themeRow,
})
local themeIdx = 1
local swatches = {}
local function pickTheme(i)
    themeIdx = i
    setAccent(themes[i][2])
    for idx, s in ipairs(swatches) do
        s.stroke.Transparency = idx == i and 0 or 1
    end
end
for i, t in ipairs(themes) do
    local b = new("TextButton", {
        Position = UDim2.fromOffset(16 + (i - 1) * 64, 40), Size = UDim2.fromOffset(46, 46),
        BackgroundColor3 = t[2], Text = "", AutoButtonColor = false, Parent = themeRow,
    })
    corner(b, 23)
    local st = stroke(b, WHITE, 1, 2.5)
    swatches[i] = {btn = b, stroke = st}
    b.MouseButton1Click:Connect(function() pickTheme(i) end)
end
local glassRow = rowBase(themePage, 76)
new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(240, 26),
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, Text = "Прозрачность стекла", TextXAlignment = Enum.TextXAlignment.Left, Parent = glassRow,
})
local glassVal = 30
local glassSlider = makeSlider(glassRow, 38, 5, 70, glassVal, function(v)
    glassVal = v
    win.BackgroundTransparency = v / 100
end)

-- Кфг
local CFG = "lua_config.json"
local cfgStatus
local hudOn, listOn = true, true
local snowSw, hudSw, listSw
local hudFrame, listFrame

local function strToKey(s)
    if not s or s == "" then return nil end
    local a, b = s:match("^Enum%.(%w+)%.(%w+)$")
    if not a then return nil end
    local ok, v = pcall(function() return Enum[a][b] end)
    return ok and v or nil
end

local function setSnow(v) snowOn = v snowHost.Visible = v end
local function setHud(v) hudOn = v if hudFrame then hudFrame.Visible = v end end
local function setList(v) listOn = v if listFrame then listFrame.Visible = v end end

local function saveCfg()
    local data = {features = {}, theme = themeIdx, snow = snowOn, hud = hudOn, list = listOn, glass = glassVal, menuKey = tostring(menuKey), menuMode = menuMode, playlist = playlist}
    for _, f in ipairs(order) do
        data.features[f.id] = {on = f.on, key = f.key and tostring(f.key) or "", mode = f.mode, val = f.val}
    end
    local ok = pcall(function() writefile(CFG, Http:JSONEncode(data)) end)
    cfgStatus.Text = ok and "Сохранено: " .. CFG or "writefile недоступен в этом экзекуторе"
end

local menuKeyBtn
local function loadCfg()
    local ok, data = pcall(function() return Http:JSONDecode(readfile(CFG)) end)
    if not ok or type(data) ~= "table" then cfgStatus.Text = "Конфиг не найден" return end
    if Features.music.on then Features.music:Set(false, true) end
    if type(data.playlist) == "table" then Music.setList(data.playlist) end
    for id, d in pairs(data.features or {}) do
        local f = Features[id]
        if f then
            f.key = strToKey(d.key)
            f.mode = d.mode or "Toggle"
            if d.val then f.val = d.val if f.slider then f.slider.Set(d.val, true) end end
            f.ui.refresh()
            f:Set(d.on and true or false, true)
        end
    end
    if data.theme and themes[data.theme] then pickTheme(data.theme) end
    if data.glass then glassVal = data.glass glassSlider.Set(data.glass) end
    if data.snow ~= nil then setSnow(data.snow) snowSw.Set(data.snow) end
    if data.hud ~= nil then setHud(data.hud) hudSw.Set(data.hud) end
    if data.list ~= nil then setList(data.list) listSw.Set(data.list) end
    menuKey = strToKey(data.menuKey) or menuKey
    menuMode = data.menuMode or menuMode
    menuKeyBtn.Text = keyName(menuKey)
    refreshList()
    cfgStatus.Text = "Загружено"
end

local function bigButton(parent, text, cb)
    local r = rowBase(parent, 48)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = text, Font = Enum.Font.GothamBold,
        TextSize = 14, TextColor3 = WHITE, AutoButtonColor = false, Parent = r,
    })
    b.MouseEnter:Connect(function() tween(r, 0.2, {BackgroundTransparency = 0.86}) end)
    b.MouseLeave:Connect(function() tween(r, 0.2, {BackgroundTransparency = 0.93}) end)
    b.MouseButton1Click:Connect(cb)
    return b
end
bigButton(cfgPage, "Сохранить конфиг", saveCfg)
bigButton(cfgPage, "Загрузить конфиг", loadCfg)
cfgStatus = new("TextLabel", {
    BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 28), Font = Enum.Font.GothamMedium, TextSize = 12,
    TextColor3 = GRAY, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = cfgPage,
})

-- Разное
snowSw = simpleRow(miscPage, "Снег в меню", true, function(v) snowSw.Set(v) setSnow(v) end)
hudSw  = simpleRow(miscPage, "HUD",         true, function(v) hudSw.Set(v) setHud(v) end)
listSw = simpleRow(miscPage, "Список биндов", true, function(v) listSw.Set(v) setList(v) end)

local mr = rowBase(miscPage, 52)
new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(210, 52),
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, Text = "Открытие меню", TextXAlignment = Enum.TextXAlignment.Left, Parent = mr,
})
menuKeyBtn = pill(mr, keyName(menuKey), 70, 14, 26)
menuKeyBtn.TextColor3 = WHITE
local menuModeBtn = pill(mr, menuMode, 62, 94, 26)
bindButton(menuKeyBtn, function(k) menuKey = k or menuKey menuKeyBtn.Text = keyName(menuKey) refreshList() end)
menuModeBtn.MouseButton1Click:Connect(function()
    menuMode = menuMode == "Toggle" and "Hold" or "Toggle"
    menuModeBtn.Text = menuMode
end)

local unload
bigButton(miscPage, "Выгрузить скрипт", function() unload() end)

---------------------------------------------------------------- open / close
local open = false
local function setOpen(v)
    open = v
    if v then
        win.Visible = true
        tween(win, 0.35, {GroupTransparency = 0})
        tween(winScale, 0.5, {Scale = 1}, Enum.EasingStyle.Back)
        tween(blur, 0.4, {Size = 14})
    else
        tween(win, 0.25, {GroupTransparency = 1})
        tween(winScale, 0.25, {Scale = 0.92})
        tween(blur, 0.3, {Size = 0})
        task.delay(0.27, function() if not open then win.Visible = false end end)
    end
end

---------------------------------------------------------------- bind list (волнистые края)
do
    local W, rowH = 196, 28
    local H = 40 + (#order + 1) * rowH + 8
    listFrame = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Parent = gui})
    local body = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK, BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = listFrame})

    local r = 8
    local d = r * 2
    local function bump(parent, x, y, tr)
        local c = new("Frame", {BackgroundColor3 = DARK, BackgroundTransparency = tr, BorderSizePixel = 0, Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(x, y), Parent = parent})
        corner(c, r)
    end
    local nx, ny = math.floor(W / d), math.floor(H / d)
    local ox, oy = (W - nx * d) / 2, (H - ny * d) / 2
    for _, top in ipairs({true, false}) do
        local strip = new("Frame", {BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromOffset(W, r), Position = UDim2.fromOffset(0, top and -r or H), Parent = body})
        for i = 0, nx - 1 do bump(strip, ox + i * d, top and 0 or -r, 0.2) end
    end
    for _, left in ipairs({true, false}) do
        local strip = new("Frame", {BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromOffset(r, H), Position = UDim2.fromOffset(left and -r or W, 0), Parent = body})
        for i = 0, ny - 1 do bump(strip, left and 0 or -r, oy + i * d, 0.2) end
    end

    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -32, 0, 26),
        Font = Enum.Font.GothamBlack, TextSize = 15, Text = "binds", TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
    })
    local line = new("Frame", {Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 0, 1), BackgroundColor3 = accent, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = body})
    onAccent(function(c) line.BackgroundColor3 = c end)

    local rows = {}
    local function addRow(y, name)
        local dot = new("Frame", {Position = UDim2.fromOffset(16, y + 10), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = OFFC, BorderSizePixel = 0, Parent = body})
        corner(dot, 4)
        new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(32, y), Size = UDim2.fromOffset(100, 28),
            Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = WHITE, Text = name, TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
        })
        local k = new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.new(1, -78, 0, y), Size = UDim2.fromOffset(62, 28),
            Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = GRAY, TextXAlignment = Enum.TextXAlignment.Right, Parent = body,
        })
        return {dot = dot, key = k}
    end
    for i, f in ipairs(order) do rows[f.id] = addRow(40 + (i - 1) * rowH, f.name) end
    rows.__menu = addRow(40 + #order * rowH, "Menu")

    refreshList = function()
        for _, f in ipairs(order) do
            local rw = rows[f.id]
            tween(rw.dot, 0.25, {BackgroundColor3 = f.on and GREEN or OFFC})
            rw.key.Text = keyName(f.key) .. (f.mode == "Hold" and " · H" or "")
        end
        rows.__menu.key.Text = keyName(menuKey)
    end
    refreshList()
end

---------------------------------------------------------------- HUD (центр, чуть выше низа)
hudFrame = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.86, 0), Size = UDim2.fromOffset(310, 38), Parent = gui,
})
glass(hudFrame, 0.3) corner(hudFrame, 19)
local hudText = new("TextLabel", {
    BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 13,
    TextColor3 = WHITE, RichText = true, Text = "", Parent = hudFrame,
})

task.spawn(function()
    local frames, t0 = 0, os.clock()
    local fps = 60
    local c = RS.RenderStepped:Connect(function() frames += 1 end)
    table.insert(conns, c)
    while gui.Parent do
        task.wait(0.25)
        local now = os.clock()
        if now - t0 >= 0.5 then fps = math.floor(frames / (now - t0) + 0.5) frames, t0 = 0, now end
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
        local active = 0
        for _, f in ipairs(order) do if f.on and f.kind == "state" then active += 1 end end
        local hex = accent:ToHex()
        hudText.Text = string.format('<font color="#%s">lua</font>  <font color="#8c93a6">|</font>  %d fps  <font color="#8c93a6">|</font>  %d ms  <font color="#8c93a6">|</font>  %d on', hex, fps, ping, active)
    end
end)

---------------------------------------------------------------- input
conn(UIS.InputBegan, function(input, gp)
    if listening then return end
    if UIS:GetFocusedTextBox() then return end
    if gp and input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    if matchKey(input, menuKey) then
        if menuMode == "Hold" then setOpen(true) else setOpen(not open) end
        return
    end
    for _, f in ipairs(order) do
        if matchKey(input, f.key) then press(f, true) end
    end
end)

conn(UIS.InputEnded, function(input)
    if matchKey(input, menuKey) and menuMode == "Hold" then setOpen(false) end
    for _, f in ipairs(order) do
        if matchKey(input, f.key) and f.mode == "Hold" then press(f, false) end
    end
end)

---------------------------------------------------------------- loops
local holdTick = 0
conn(RS.Heartbeat, function(dt)
    local hum = getHum()
    if Features.walk.on and hum then hum.WalkSpeed = Features.walk.val end
    snd.Volume = Features.music.val / 100

    if Features.void.on and voidPos then
        local hrp = getHRP()
        if hrp then
            local h = workspace.FallenPartsDestroyHeight
            if h < -1e5 then h = -1e4 end
            hrp.Anchored = true
            hrp.CFrame = CFrame.new(voidPos.X, h + 80, voidPos.Z)
        end
    end

    holdTick += dt
    if holdTick > 0.05 then
        holdTick = 0
        for _, f in ipairs(order) do
            if f.kind == "action" and f.holding and f.on and f.fire then f.fire() end
        end
    end
end)

conn(RS.RenderStepped, function(dt)
    -- плавный FOV
    local cam = workspace.CurrentCamera
    if cam and (Features.fov.on or fovAnim) then
        local target = Features.fov.on and Features.fov.val or fovBase
        cam.FieldOfView = cam.FieldOfView + (target - cam.FieldOfView) * math.clamp(dt * 7, 0, 1)
        if not Features.fov.on and math.abs(cam.FieldOfView - target) < 0.1 then
            cam.FieldOfView = target
            fovAnim = false
        end
    end

    -- снег
    if open and snowOn then
        local W, H = win.AbsoluteSize.X / winScale.Scale, win.AbsoluteSize.Y / winScale.Scale
        for _, s in ipairs(flakes) do
            s.y += s.sp * dt
            s.ph += dt
            local x = s.x + math.sin(s.ph) * 10 + s.dr * dt
            if s.y > H + 6 then s.y = -6 s.x = math.random(0, math.floor(W)) end
            s.fr.Position = UDim2.fromOffset(x, s.y)
        end
    end
end)

---------------------------------------------------------------- unload
unload = function()
    setOpen(false)
    local hum, hrp = getHum(), getHRP()
    if Features.walk.on and hum then hum.WalkSpeed = origWS end
    if hrp then hrp.Anchored = false end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() snd:Destroy() end)
    task.delay(0.4, function()
        pcall(function() blur:Destroy() end)
        pcall(function() gui:Destroy() end)
    end)
end

---------------------------------------------------------------- init
pickTheme(1)
selectTab(1, true)
selectSub(1)
refreshList()
for _, f in ipairs(order) do if f.ui.refresh then f.ui.refresh() end end
notify("lua loaded")
