local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local function getHumanoid()
    local char = player.Character
    return char and char:FindFirstChildOfClass("Humanoid"), char
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    -- gameProcessed: не срабатывать, когда пишешь в чат
    if gameProcessed then return end
    if input.KeyCode ~= Enum.KeyCode.Space then return end

    local humanoid, char = getHumanoid()
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then return end

    -- Если персонаж на земле, обычный прыжок сделает сам Роблокс
    local state = humanoid:GetState()
    if state == Enum.HumanoidStateType.Running
        or state == Enum.HumanoidStateType.RunningNoPhysics
        or state == Enum.HumanoidStateType.Landed then
        return
    end

    -- Считаем силу прыжка так же, как у обычного прыжка
    local power
    if humanoid.UseJumpPower then
        power = humanoid.JumpPower
    else
        power = math.sqrt(2 * workspace.Gravity * humanoid.JumpHeight)
    end

    -- Сбрасываем вертикальную скорость и задаём стандартный импульс
    local v = root.AssemblyLinearVelocity
    root.AssemblyLinearVelocity = Vector3.new(v.X, power, v.Z)
    humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
end)