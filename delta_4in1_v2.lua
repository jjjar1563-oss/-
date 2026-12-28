-- lua, delta_final_all.lua, Roblox Lua (Delta Executor, Mobile)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer

local CFG = {
    fps_cap      = 120,
    melee_len    = 2.5,
    ray_extend   = 2.0,
    dash_side    = 20.5,
    dash_back    = 17.5,
    dash_forward = 20.5,
    dash_time    = 0.12,
    dash_steps   = 6,
    dash_cd      = 0.4,
}

pcall(function() setfpscap(CFG.fps_cap) end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    Lighting.Brightness = 2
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

local function hide_head_local()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n == "head" or n:find("face") or n:find("eye") or n:find("mouth")
               or n:find("jaw") or n:find("neck") or n:find("cheek") then
                d.Transparency = 1
                d.LocalTransparencyModifier = 1
                d.CanCollide = false
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            local pn = d.Parent and d.Parent.Name:lower() or ""
            if pn == "head" or pn:find("head") then
                d.Transparency = 1
            end
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    hide_head_local()
end)
hide_head_local()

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
        or n:find("hit") or n:find("fist")
end

local function scale_char_attack(char)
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

LP.CharacterAdded:Connect(function(c) task.wait(0.5) scale_char_attack(c) end)
if LP.Character then scale_char_attack(LP.Character) end

local function patch_remote_args(args, len)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" and v >= 5 and v <= 40 then
            args[i] = len
        elseif typeof(v) == "Vector3" and v.Magnitude > 1 and v.Magnitude < 40 then
            args[i] = v.Unit * len
        end
    end
    return args
end

task.spawn(function()
    for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) and
           (r.Name:lower():find("dash") or r.Name:lower():find("dodge")
            or r.Name:lower():find("roll") or r.Name:lower():find("step")) then
            if r:IsA("RemoteEvent") then
                local old = r.FireServer
                r.FireServer = function(self, ...)
                    local args = {...}
                    patch_remote_args(args, CFG.dash_side)
                    return old(self, table.unpack(args))
                end
            end
        end
    end
end)

-- 앞대쉬 속도 부스트 (티 안 나게 6스텝)
local dash_cd = 0
local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    for _, v in ipairs(hrp:GetChildren()) do
        if v:IsA("BodyVelocity") or v:IsA("LinearVelocity") then pcall(function() v:Destroy() end) end
    end
    local step = dir_vec * (distance / CFG.dash_steps)
    local frames = 0
    local conn
    conn = RunService.RenderStepped:Connect(function()
        if frames >= CFG.dash_steps or not hrp.Parent then conn:Disconnect() return end
        hrp.CFrame = hrp.CFrame + step
        frames = frames + 1
    end)
end

UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if os.clock() - dash_cd < CFG.dash_cd then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    if input.KeyCode == Enum.KeyCode.W then
        dash_cd = os.clock()
        do_dash(hrp.CFrame.LookVector, CFG.dash_forward)
    end
end)

task.spawn(function()
    pcall(function()
        local old_ray = workspace.Raycast
        workspace.Raycast = function(self, origin, direction, params)
            local ext_dir = direction * CFG.ray_extend
            return old_ray(self, origin, ext_dir, params)
        end
    end)
end)

print("[Delta Final loaded] 120fps + headless + dash 20.5/17.5 + forward boost + fx off + melee")
