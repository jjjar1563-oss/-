-- lua, delta_smooth.lua, Roblox Lua (Delta Executor)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local Lighting = game:GetService("Lighting")

local CFG = {
    fps_cap    = 120,
    dash_side  = 17.5,
    dash_back  = 17.5,
    dash_cd    = 0.45,
    melee_len  = 2.0,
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

-- 평타 판정
local function scale_part(p)
    if not p:IsA("BasePart") then return end
    if not p:GetAttribute("_origSize") then p:SetAttribute("_origSize", p.Size) end
    local orig = p:GetAttribute("_origSize")
    p.Size = Vector3.new(orig.X * CFG.melee_len, orig.Y * CFG.melee_len, orig.Z * CFG.melee_len)
end

local function scale_melee_tool(tool)
    for _, p in ipairs(tool:GetDescendants()) do scale_part(p) end
end

local function hook_melee()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("hitbox") or n:find("attack") or n:find("range")
               or n:find("melee") or n:find("sword") or n:find("punch") then
                scale_part(d)
            end
        end
    end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            scale_melee_tool(t)
            t.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then
                    task.wait()
                    scale_part(d)
                end
            end)
        end
    end
end

LP.CharacterAdded:Connect(function() task.wait(1) hook_melee() end)
hook_melee()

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

task.spawn(function()
    for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if r:IsA("RemoteEvent") and (r.Name:lower():find("attack")
            or r.Name:lower():find("hit") or r.Name:lower():find("melee")
            or r.Name:lower():find("damage") or r.Name:lower():find("swing")) then
            local old = r.FireServer
            r.FireServer = function(self, ...)
                local args = {...}
                patch_remote_args(args)
                return old(self, table.unpack(args))
            end
        end
    end
end)

-- 대쉬: Humanoid:Move() 로 정상 이동 + 목표 도달 시 정지
local dash_cd = 0

local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end

    local start_pos = hrp.Position
    local target_pos = start_pos + dir_vec * distance
    local done = false

    hum:Move(dir_vec, true)  -- 정면 방향으로 이동

    local conn
    conn = RunService.Heartbeat:Connect(function()
        if done or not hrp.Parent then
            conn:Disconnect()
            return
        end
        local flat_target = Vector3.new(target_pos.X, hrp.Position.Y, target_pos.Z)
        local flat_pos = Vector3.new(hrp.Position.X, hrp.Position.Y, hrp.Position.Z)
        local remaining = (flat_target - flat_pos).Magnitude
        if remaining <= 0.5 then
            done = true
            hum:Move(Vector3.zero, false)
            conn:Disconnect()
        elseif remaining < distance * 0.15 then
            -- 도착 직전 감속
            hum:Move((flat_target - flat_pos).Unit, false)
        end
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

print("[Delta loaded] 120fps + dash 17.5/17.5 + melee boost")
