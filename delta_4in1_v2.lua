-- lua, delta_clean.lua, Roblox Lua (Delta Executor, Mobile)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer

local CFG = {
    fps_cap    = 120,
    melee_len  = 2.5,
    ray_extend = 2.0,
    dash_side  = 17.5,
    dash_back  = 17.5,
}

pcall(function() setfpscap(CFG.fps_cap) end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect")
           or e:IsA("DepthOfFieldEffect") then
            e.Enabled = false
        end
    end
end)

-- 평타 사거리/판정 확대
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
task.spawn(function() while task.wait(2) do pcall(function() scale_char_attack(LP.Character) end) end end)

local function patch_remote_args(args)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" and v >= 5 and v <= 300 then
            args[i] = v * CFG.melee_len
        elseif typeof(v) == "Vector3" and v.Magnitude > 1 and v.Magnitude < 500 then
            args[i] = v.Unit * (v.Magnitude * CFG.melee_len)
        end
    end
    return args
end

local function hook_remote(r)
    if not (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then return end
    local n = r.Name:lower()
    if not (n:find("attack") or n:find("hit") or n:find("melee")
            or n:find("damage") or n:find("swing") or n:find("punch")) then return end
    if r:IsA("RemoteEvent") then
        local old = r.FireServer
        r.FireServer = function(self, ...)
            local args = {...}
            patch_remote_args(args)
            return old(self, table.unpack(args))
        end
    end
end

task.spawn(function()
    for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do pcall(hook_remote, r) end
    game:GetService("ReplicatedStorage").DescendantAdded:Connect(function(r)
        task.wait()
        pcall(hook_remote, r)
    end)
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

-- 게임 자체 대쉬 길이 변경: 대쉬 관련 Remote 인자도 17.5로 맞춤
local DASH_LEN = CFG.dash_side
local function patch_dash_args(args)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" and v >= 5 and v <= 40 then
            args[i] = DASH_LEN
        elseif typeof(v) == "Vector3" and v.Magnitude > 1 and v.Magnitude < 40 then
            args[i] = v.Unit * DASH_LEN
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
                    patch_dash_args(args)
                    return old(self, table.unpack(args))
                end
            end
        end
    end
end)

print("[Delta loaded] 120fps + melee x2.5 + dash 17.5")
