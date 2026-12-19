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
    melee_len  = 2.0,   -- 평타 판정 배율
}

-- 1. FPS 120
pcall(function() setfpscap(CFG.fps_cap) end)

-- 2. 부드럽게: 그림자/안개/후처리만 정리 (오브젝트 전체 순회 없음)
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

-- 3. 평타 판정 좋아지게
-- (a) 툴/히트박스 파트 크기 확대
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
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("hitbox") or n:find("attack") or n:find("range")
               or n:find("melee") or n:find("sword") or n:find("punch") then
                scale_melee_tool({GetDescendants = function() return {d} end})
            end
        end
    end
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

-- (b) 공격 Remote 인자 거리/범위 확장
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

-- 4. 대쉬 / 뒷대쉬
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
        local inc = math.min(0.8 * (dt * 60), total - moved)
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

print("[Delta Smooth loaded] 120fps + dash 17.5/17.5 + melee boost")
