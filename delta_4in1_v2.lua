-- lua, delta_mobile_all.lua, Roblox Lua (Delta Executor, Mobile)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer
local CoreGui = game:GetService("CoreGui")

local CFG = {
    fps_cap    = 120,
    melee_len  = 2.5,
    ray_extend = 2.0,
    dash_side  = 17.5,
    dash_back  = 17.5,
    dash_cd    = 0.45,
    dash_steps = 6,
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

local raycast_hooked = false
task.spawn(function()
    if raycast_hooked then return end
    raycast_hooked = true
    local ok = pcall(function()
        local old_ray = workspace.Raycast
        workspace.Raycast = function(self, origin, direction, params)
            local ext_dir = direction * CFG.ray_extend
            return old_ray(self, origin, ext_dir, params)
        end
    end)
end)

local dash_cd = 0
local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:Move(Vector3.zero, false) end) end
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

local screen = Instance.new("ScreenGui")
screen.Name = "DeltaMobileDash"
screen.ResetOnSpawn = false
screen.Parent = CoreGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 90, 0, 250)
panel.Position = UDim2.new(0, 10, 0, 130)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
panel.BackgroundTransparency = 0.25
panel.BorderSizePixel = 0
panel.Parent = screen

local function make_btn(name, y, color, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -12, 0, 50)
    b.Position = UDim2.new(0, 6, 0, y)
    b.BackgroundColor3 = color
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = name
    b.TextScaled = true
    b.Font = Enum.Font.GothamBold
    b.Parent = panel
    b.MouseButton1Click:Connect(callback)
    return b
end

make_btn("L", 10, Color3.fromRGB(40, 100, 200), function()
    if os.clock() - dash_cd < CFG.dash_cd then return end
    dash_cd = os.clock()
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if hrp then do_dash(-hrp.CFrame.RightVector, CFG.dash_side) end
end)

make_btn("R", 70, Color3.fromRGB(40, 100, 200), function()
    if os.clock() - dash_cd < CFG.dash_cd then return end
    dash_cd = os.clock()
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if hrp then do_dash(hrp.CFrame.RightVector, CFG.dash_side) end
end)

make_btn("BACK", 130, Color3.fromRGB(200, 50, 50), function()
    if os.clock() - dash_cd < CFG.dash_cd then return end
    dash_cd = os.clock()
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if hrp then do_dash(-hrp.CFrame.LookVector, CFG.dash_back) end
end)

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

print("[Delta Mobile loaded] 120fps + judge + dash 17.5 + UI")
