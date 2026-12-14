-- lua, delta_4in1.lua, Roblox Lua (Delta Executor)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local Lighting = game:GetService("Lighting")

local CFG = {
    fps_cap = 999,
    melee_len = 1.5,
    dash_side = 17,
    dash_back = 17,
    backdash_on = true,
    dash_cd = 0.45,
}

pcall(function() setfpscap(CFG.fps_cap) end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect") then
            e.Enabled = false
        end
    end
end)

task.spawn(function()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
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

local dash_cd = 0
local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local base = 15
    local total = base * (distance / base)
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

print("[Delta 4in1 loaded]")
