-- lua, delta_mobile_ultra.lua, Roblox Lua (Delta Executor, Mobile)
-- 터치 UI + 플링 + 평타 + 헤드리스/코블록스 + 대쉬/백대쉬 + 120fps + 핑부스트 + 자동가드

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer
local CoreGui = game:GetService("CoreGui")

local CFG = {
    fps_cap      = 120,
    melee_len    = 4.0,
    fling_power  = 500,
    dash_side    = 17,
    dash_back    = 17,
    hide_head    = true,
    hide_coblock = true,
    remove_fx    = true,
    auto_guard   = true,
    guard_chance = 0.75,
    speed_mult   = 1.5,
    dash_cd      = 0.45,
}

-- ============ 1. 120fps ============
task.spawn(function()
    for _ = 1, 30 do
        pcall(function() setfpscap(CFG.fps_cap) end)
        task.wait(0.2)
    end
end)

-- ============ 2. 핑부스트 ============
pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    Lighting.Brightness = 1
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect")
           or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect")
           or e:IsA("Atmosphere") then
            e.Enabled = false
        end
    end
end)

task.spawn(function()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail")
           or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles")
           or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            obj.Enabled = false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        elseif obj:IsA("Sound") then
            obj.Volume = 0
        end
    end
end)

workspace.DescendantAdded:Connect(function(obj)
    task.wait()
    if obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail")
       or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles")
       or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
        obj.Enabled = false
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        obj.Transparency = 1
    end
end)

pcall(function()
    settings().Physics.PhysicsEnvironmentalThrottle = Enum.EnviromentalPhysicsThrottle.Disabled
    settings().Physics.AllowSleep = true
end)

-- ============ 3. 플링 ============
local function do_fling(target_char, power)
    local hrp = target_char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local my_hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not my_hrp then return end
    local dir = (hrp.Position - my_hrp.Position)
    if dir.Magnitude < 0.1 then dir = Vector3.new(0, 1, 0) end
    dir = dir.Unit
    local vel = Instance.new("BodyVelocity")
    vel.Velocity = dir * power + Vector3.new(0, power * 0.8, 0)
    vel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    vel.Parent = hrp
    task.delay(0.15, function() vel:Destroy() end)
end

local function fling_nearby()
    local my_char = LP.Character
    if not my_char then return end
    local my_hrp = my_char:FindFirstChild("HumanoidRootPart")
    if not my_hrp then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local other_hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if other_hrp and (other_hrp.Position - my_hrp.Position).Magnitude < 30 then
                do_fling(plr.Character, CFG.fling_power)
            end
        end
    end
end

-- ============ 4. 평타 사거리 ============
local function scale_part(p)
    if not p:IsA("BasePart") then return end
    if not p:GetAttribute("_origSize") then p:SetAttribute("_origSize", p.Size) end
    local orig = p:GetAttribute("_origSize")
    p.Size = Vector3.new(orig.X * CFG.melee_len, orig.Y * CFG.melee_len, orig.Z * CFG.melee_len)
end

local function name_is_attack(n)
    n = n:lower()
    return n:find("hitbox") or n:find("attack") or n:find("range")
        or n:find("melee") or n:find("sword") or n:find("blade")
        or n:find("punch") or n:find("weapon") or n:find("damage")
end

local function hook_melee_parts()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") and name_is_attack(d.Name) then scale_part(d) end
    end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            for _, p in ipairs(t:GetDescendants()) do
                if p:IsA("BasePart") then scale_part(p) end
            end
            t.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then task.wait() scale_part(d) end
            end)
        end
    end
end

LP.CharacterAdded:Connect(function() task.wait(1) hook_melee_parts() end)
hook_melee_parts()

-- ============ 5. 헤드리스 / 코블록스 ============
local function hide_local_only(p)
    if not p:IsA("BasePart") then return end
    p.LocalTransparencyModifier = 1
end

local function apply_hide_once()
    local char = LP.Character
    if not char then return end
    if CFG.hide_head then
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") and (d.Name:lower():find("head") or d.Name:lower():find("hair")) then
                hide_local_only(d)
            end
        end
        for _, acc in ipairs(char:GetChildren()) do
            if acc:IsA("Accessory") then
                for _, d in ipairs(acc:GetDescendants()) do hide_local_only(d) end
            end
        end
    end
    if CFG.hide_coblock then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                local n = obj.Name:lower()
                if n:find("coblock") or n:find("cover") or n:find("cobble") then
                    obj.LocalTransparencyModifier = 1
                end
            end
        end
    end
end

task.spawn(function()
    while task.wait(2) do pcall(apply_hide_once) end
end)
apply_hide_once()

-- ============ 6. 대쉬/백대쉬 ============
local dash_cd = 0
local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local total = distance
    local moved = 0
    local conn
    conn = RunService.Heartbeat:Connect(function(dt)
        if moved >= total or not hrp.Parent then conn:Disconnect() return end
        local inc = math.min(1.0 * (dt * 60), total - moved)
        hrp.CFrame = hrp.CFrame + dir_vec * inc
        moved = moved + inc
    end)
end

local function dash(side)
    if os.clock() - dash_cd < CFG.dash_cd then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    dash_cd = os.clock()
    local look = hrp.CFrame.LookVector
    local right = hrp.CFrame.RightVector
    if side == "left" then do_dash(-right, CFG.dash_side)
    elseif side == "right" then do_dash(right, CFG.dash_side)
    elseif side == "back" then do_dash(-look, CFG.dash_back) end
end

-- ============ 7. 속도 / 자동가드 ============
local function apply_speed()
    local char = LP.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 16 * CFG.speed_mult end
end
LP.CharacterAdded:Connect(function() task.wait(0.5) apply_speed() end)
apply_speed()
task.spawn(function() while task.wait(1) do pcall(apply_speed) end end)

task.spawn(function()
    while CFG.auto_guard do
        task.wait(0.3)
        local char = LP.Character
        if not char then continue end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then continue end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then
                local ohrp = plr.Character:FindFirstChild("HumanoidRootPart")
                if ohrp and (hrp.Position - ohrp.Position).Magnitude < 8 then
                    if math.random() < CFG.guard_chance then
                        local hum = char:FindFirstChildOfClass("Humanoid")
                        if hum then hum:ChangeState(Enum.HumanoidStateType.Physics) end
                    end
                end
            end
        end
    end
end)

-- ============ 8. 모바일 터치 UI ============
local screen = Instance.new("ScreenGui")
screen.Name = "DeltaMobileUI"
screen.ResetOnSpawn = false
screen.Parent = CoreGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 120, 0, 320)
panel.Position = UDim2.new(0, 10, 0, 120)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
panel.BackgroundTransparency = 0.2
panel.BorderSizePixel = 0
panel.Parent = screen

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 24)
title.BackgroundTransparency = 1
title.Text = "DELTA MOBILE"
title.TextColor3 = Color3.fromRGB(0, 255, 150)
title.TextScaled = true
title.Font = Enum.Font.GothamBold
title.Parent = panel

local function make_btn(name, pos_y, color, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, 44)
    b.Position = UDim2.new(0, 8, 0, pos_y)
    b.BackgroundColor3 = color
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = name
    b.TextScaled = true
    b.Font = Enum.Font.GothamBold
    b.Parent = panel
    b.MouseButton1Click:Connect(callback)
    return b
end

make_btn("FLING", 30, Color3.fromRGB(200, 40, 40), fling_nearby)
make_btn("LEFT DASH", 80, Color3.fromRGB(40, 100, 200), function() dash("left") end)
make_btn("RIGHT DASH", 130, Color3.fromRGB(40, 100, 200), function() dash("right") end)
make_btn("BACK DASH", 180, Color3.fromRGB(40, 100, 200), function() dash("back") end)
make_btn("SPEED ON", 230, Color3.fromRGB(40, 160, 90), function()
    CFG.speed_mult = (CFG.speed_mult == 1.5) and 2.5 or 1.5
    apply_speed()
end)

-- 드래그 이동
local dragging, dragInput, dragStart, startPos
panel.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
panel.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
end)
game:GetService("UserInputService").InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        local delta = input.Position - dragStart
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

print("[Delta Mobile ULTRA loaded] UI ready")
