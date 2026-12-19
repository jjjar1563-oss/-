-- lua, delta_4in1_v2.lua, Roblox Lua (Delta Executor)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local Lighting = game:GetService("Lighting")

local CFG = {
    fps_cap = 120,
    melee_len = 1.5,
    dash_side = 17.5,
    dash_back = 18.5,
    backdash_on = true,
    dash_cd = 0.45,
    hide_head = true,
    hide_coblock = true,
}

task.spawn(function()
    for _ = 1, 30 do
        pcall(function() setfpscap(CFG.fps_cap) end)
        task.wait(0.2)
    end
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    Lighting.Brightness = 2
    Lighting.Ambient = Color3.fromRGB(160, 160, 160)
    Lighting.OutdoorAmbient = Color3.fromRGB(160, 160, 160)
    Lighting.ClockTime = 14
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
           or obj:IsA("Smoke") or obj:IsA("Fire")
           or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            obj.Enabled = false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        end
    end
end)

pcall(function()
    settings().Physics.PhysicsEnvironmentalThrottle = Enum.EnviromentalPhysicsThrottle.Disabled
    settings().Physics.AllowSleep = true
end)

local function scale_melee_tool(tool)
    for _, p in ipairs(tool:GetDescendants()) do
        if p:IsA("BasePart") then
            if not p:GetAttribute("_origSize") then
                p:SetAttribute("_origSize", p.Size)
            end
            local orig = p:GetAttribute("_origSize")
            p.Size = Vector3.new(orig.X * CFG.melee_len, orig.Y * CFG.melee_len, orig.Z * CFG.melee_len)
        end
    end
end

local function hook_melee()
    local char = LP.Character
    if not char then return end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            scale_melee_tool(t)
            t.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then
                    task.wait()
                    scale_melee_tool(t)
                end
            end)
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(1)
    hook_melee()
end)
hook_melee()

-- 헤드리스 완전 파괴: Head + 얼굴 + 머리 위치 파트/악세서리 전부
local function remove_head_completely()
    local char = LP.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n == "head" or n:find("face") or n:find("eye") or n:find("mouth")
               or n:find("jaw") or n:find("neck") or n:find("cheek")
               or n:find("hair") or n:find("hat") then
                pcall(function() d:Destroy() end)
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            local pn = d.Parent and d.Parent.Name:lower() or ""
            if pn == "head" or pn:find("head") then
                pcall(function() d:Destroy() end)
            end
        elseif d:IsA("Accessory") then
            -- 머리에 붙은 악세서리 판별: Humanoid의 AccessoryType 확인 어려우니 Head에 weld된 것
            local handle = d:FindFirstChild("Handle")
            if handle and hum then
                for _, joint in ipairs(handle:GetJoints()) do
                    if joint.Part0 and joint.Part0.Name:lower() == "head" then
                        pcall(function() d:Destroy() end)
                        break
                    end
                end
            end
        end
    end
    -- Humanoid의 Head 참조 끊기
    if hum then
        pcall(function() hum.HeadScale = 0 end)
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    remove_head_completely()
end)
remove_head_completely()

task.spawn(function()
    while task.wait(1) do
        pcall(remove_head_completely)
    end
end)

local function hide_coblock()
    if not CFG.hide_coblock then return end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local n = obj.Name:lower()
            if n:find("coblock") or n:find("cover") or n:find("cobble") or n:find("barrier") then
                obj.LocalTransparencyModifier = 1
            end
        end
    end
end

task.spawn(function()
    while task.wait(2) do
        pcall(hide_coblock)
    end
end)
hide_coblock()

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
        if moved >= total or not hrp.Parent then
            conn:Disconnect()
            return
        end
        local inc = math.min(1.0 * (dt * 60), total - moved)
        hrp.CFrame = hrp.CFrame + dir_vec * inc
        moved = moved + inc
    end)
end

UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if os.clock() - dash_cd < CFG.dash_cd then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local look = hrp.CFrame.LookVector
    local right = hrp.CFrame.RightVector
    if input.KeyCode == Enum.KeyCode.Q then
        dash_cd = os.clock()
        do_dash(-right, CFG.dash_side)
    elseif input.KeyCode == Enum.KeyCode.E then
        dash_cd = os.clock()
        do_dash(right, CFG.dash_side)
    elseif input.KeyCode == Enum.KeyCode.LeftShift then
        dash_cd = os.clock()
        do_dash(-look, CFG.dash_back)
    end
end)

if CFG.backdash_on then
    UIS.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.LeftShift then
            local char = LP.Character
            if not char then return end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local back = -hrp.CFrame.LookVector
            task.wait(0.02)
            if hrp.Parent then
                hrp.CFrame = hrp.CFrame + back * 3
            end
        end
    end)
end

print("[Delta 4in1 loaded] 120fps + full headless + coblock + dash 17.5/18.5")
