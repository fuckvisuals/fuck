--[[
    Violence District | Custom Hub
    Собрано на основе open-source решений.
    Функции: ESP (Mana/Pallet), Custom FOV, No Fog, Moonwalk, Spinbot (360), UI, Бинды.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")

-- ================= КОНФИГ =================
local Config = {
    ESP = {
        Enabled = true,
        ManaColor = Color3.fromRGB(255, 0, 0),
        PalletColor = Color3.fromRGB(255, 255, 255),
    },
    FOV = {
        Enabled = true,
        Default = 70,
        Custom = 100,
    },
    World = {
        NoFog = true,
        Fullbright = true,
    },
    Movement = {
        MoonwalkKey = Enum.KeyCode.M,
        SpinbotKey = Enum.KeyCode.X,
        SpinSpeed = 50,
    }
}

local ActiveESP = {}
local MoonwalkConnection = nil
local SpinbotConnection = nil
local UI = nil
local UI_Open = false
local Binds = {
    { name = "ESP Toggle", key = Enum.KeyCode.RightShift, action = function() Config.ESP.Enabled = not Config.ESP.Enabled end },
    { name = "Moonwalk", key = Config.Movement.MoonwalkKey, action = function() ToggleMoonwalk() end },
    { name = "360 Занос", key = Config.Movement.SpinbotKey, action = function() ToggleSpinbot() end },
    { name = "No Fog", key = Enum.KeyCode.F, action = function() Config.World.NoFog = not Config.World.NoFog; UpdateWorld() end },
    { name = "Fullbright", key = Enum.KeyCode.G, action = function() Config.World.Fullbright = not Config.World.Fullbright; UpdateWorld() end },
}

-- ================= ESP =================
local function CreateHighlight(object, color)
    if not object or not object:IsA("BasePart") then return end
    if ActiveESP[object] then
        ActiveESP[object].FillColor = color
        ActiveESP[object].OutlineColor = color
        return
    end
    local hl = Instance.new("Highlight")
    hl.Name = "VD_ESP"
    hl.Adornee = object
    hl.FillColor = color
    hl.OutlineColor = color
    hl.FillTransparency = 0.7
    hl.OutlineTransparency = 0.2
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = object
    ActiveESP[object] = hl
end

local function ClearESP()
    for obj, hl in pairs(ActiveESP) do
        if hl and hl.Parent then hl:Destroy() end
        ActiveESP[obj] = nil
    end
end

local function UpdateESP()
    if not Config.ESP.Enabled then
        ClearESP()
        return
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "Mana" or obj.Name == "Blood" or obj.Name == "KillerTarget" then
            CreateHighlight(obj, Config.ESP.ManaColor)
        elseif (obj.Name == "Pallet" or obj.Name == "Pallets") and obj:IsA("Model") then
            local part = obj:FindFirstChildWhichIsA("BasePart")
            if part then CreateHighlight(part, Config.ESP.PalletColor) end
        end
    end
end

-- ================= МИР =================
local function UpdateWorld()
    if Config.World.NoFog then
        Lighting.FogEnd = 100000
        Lighting.FogStart = 100000
        for _, effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("Atmosphere") then effect.Density = 0 end
        end
    end
    if Config.World.Fullbright then
        Lighting.Brightness = 2
        Lighting.ClockTime = 12
        Lighting.Ambient = Color3.fromRGB(178, 178, 178)
    end
end

local function ApplyFOV()
    Camera.FieldOfView = Config.FOV.Enabled and Config.FOV.Custom or Config.FOV.Default
end

-- ================= ДВИЖЕНИЕ =================
function ToggleMoonwalk()
    if MoonwalkConnection then
        MoonwalkConnection:Disconnect()
        MoonwalkConnection = nil
    else
        MoonwalkConnection = RunService.Heartbeat:Connect(function()
            local char = LocalPlayer.Character
            if not char then return end
            local humanoid = char:FindFirstChildOfClass("Humanoid")
            if humanoid then
                local dir = humanoid.MoveDirection
                if dir.Magnitude > 0 then
                    humanoid:Move(-dir, false)
                end
            end
        end)
    end
end

function ToggleSpinbot()
    if SpinbotConnection then
        SpinbotConnection:Disconnect()
        SpinbotConnection = nil
    else
        SpinbotConnection = RunService.RenderStepped:Connect(function()
            local char = LocalPlayer.Character
            if char and char:FindFirstChild("HumanoidRootPart") then
                local root = char.HumanoidRootPart
                local angle = tick() * Config.Movement.SpinSpeed
                local offset = Vector3.new(math.sin(angle) * 10, 5, math.cos(angle) * 10)
                Camera.CFrame = CFrame.new(root.Position + offset) * CFrame.lookAt(Camera.CFrame.Position, root.Position)
            end
        end)
    end
end

-- ================= UI =================
local function CreateUI()
    if UI then return end

    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "VD_Menu"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui.Parent = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")

    local Main = Instance.new("Frame")
    Main.Name = "Main"
    Main.Size = UDim2.new(0, 300, 0, 400)
    Main.Position = UDim2.new(0.5, -150, 0.5, -200)
    Main.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    Main.BorderSizePixel = 0
    Main.Visible = false
    Main.Parent = ScreenGui

    local UICorner = Instance.new("UICorner")
    UICorner.CornerRadius = UDim.new(0, 8)
    UICorner.Parent = Main

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(255, 255, 255)
    Stroke.Thickness = 1
    Stroke.Transparency = 0.5
    Stroke.Parent = Main

    -- Заголовок
    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, 0, 0, 40)
    Title.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    Title.BorderSizePixel = 0
    Title.Text = "VIOLENCE DISTRICT"
    Title.TextColor3 = Color3.fromRGB(255, 255, 255)
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 14
    Title.Parent = Main
    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 8)
    TitleCorner.Parent = Title

    -- Контейнер для списка биндов
    local BindList = Instance.new("ScrollingFrame")
    BindList.Size = UDim2.new(1, -20, 1, -60)
    BindList.Position = UDim2.new(0, 10, 0, 50)
    BindList.BackgroundTransparency = 1
    BindList.BorderSizePixel = 0
    BindList.ScrollBarThickness = 3
    BindList.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
    BindList.CanvasSize = UDim2.new(0, 0, 0, 0)
    BindList.Parent = Main

    local Layout = Instance.new("UIListLayout")
    Layout.Padding = UDim.new(0, 4)
    Layout.SortOrder = Enum.SortOrder.LayoutOrder
    Layout.Parent = BindList

    -- Создаём строки биндов
    for i, bind in ipairs(Binds) do
        local Row = Instance.new("Frame")
        Row.Size = UDim2.new(1, 0, 0, 28)
        Row.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
        Row.BorderSizePixel = 0
        Row.LayoutOrder = i
        Row.Parent = BindList
        local RC = Instance.new("UICorner")
        RC.CornerRadius = UDim.new(0, 4)
        RC.Parent = Row

        local Name = Instance.new("TextLabel")
        Name.Size = UDim2.new(0.6, 0, 1, 0)
        Name.Position = UDim2.new(0, 8, 0, 0)
        Name.BackgroundTransparency = 1
        Name.Text = bind.name
        Name.TextColor3 = Color3.fromRGB(255, 255, 255)
        Name.Font = Enum.Font.Gotham
        Name.TextSize = 11
        Name.TextXAlignment = Enum.TextXAlignment.Left
        Name.Parent = Row

        local Key = Instance.new("TextLabel")
        Key.Size = UDim2.new(0.35, 0, 1, 0)
        Key.Position = UDim2.new(0.6, 0, 0, 0)
        Key.BackgroundTransparency = 1
        Key.Text = bind.key.Name
        Key.TextColor3 = Color3.fromRGB(255, 255, 255)
        Key.Font = Enum.Font.GothamBold
        Key.TextSize = 11
        Key.TextXAlignment = Enum.TextXAlignment.Right
        Key.Parent = Row
    end

    Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        BindList.CanvasSize = UDim2.new(0, 0, 0, Layout.AbsoluteContentSize.Y + 10)
    end)

    -- Кнопка закрытия
    local Close = Instance.new("TextButton")
    Close.Size = UDim2.new(0, 20, 0, 20)
    Close.Position = UDim2.new(1, -25, 0, 10)
    Close.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    Close.BorderSizePixel = 0
    Close.Text = "X"
    Close.TextColor3 = Color3.fromRGB(255, 255, 255)
    Close.Font = Enum.Font.GothamBold
    Close.TextSize = 11
    Close.Parent = Main
    local CC = Instance.new("UICorner")
    CC.CornerRadius = UDim.new(0, 4)
    CC.Parent = Close

    Close.MouseButton1Click:Connect(function()
        Main.Visible = false
        UI_Open = false
    end)

    -- Перетаскивание
    local dragging, dragInput, dragStart, startPos
    Title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = Main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    Title.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then dragInput = input end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    UI = ScreenGui
end

-- ================= ОБРАБОТКА ВВОДА =================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    -- RightShift — открытие/закрытие меню + FOV
    if input.KeyCode == Enum.KeyCode.RightShift then
        CreateUI()
        UI_Open = not UI_Open
        UI.Main.Visible = UI_Open
        Config.FOV.Enabled = not Config.FOV.Enabled
        ApplyFOV()
    end

    -- Обработка всех биндов
    for _, bind in ipairs(Binds) do
        if input.KeyCode == bind.key and input.KeyCode ~= Enum.KeyCode.RightShift then
            bind.action()
        end
    end
end)

-- ================= ЗАПУСК =================
UpdateWorld()
ApplyFOV()
RunService.RenderStepped:Connect(UpdateESP)
CreateUI()