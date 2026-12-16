-- Titanus Hub Premium Loader — jnkie key gate + Lootlabs monetization
local KEY_FILE = "titanus_hub_key.txt"
local LOOTLABS = "https://lootdest.org/s?K1oZ0RMK"
local DISCORD   = "https://discord.gg/egCZhYRfC"
local SCRIPT_URL = "https://raw.githubusercontent.com/Pokechu90/Titanuz-HUBZ/refs/heads/main/main.lua"

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer
if not LP then Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); LP = Players.LocalPlayer end

-- Load jnkie SDK
local Junkie
do
    local ok, err = pcall(function()
        loadstring(game:HttpGet("https://jnkie.com/sdk/library.lua"))()
        Junkie = getgenv().Junkie or _G.Junkie
    end)
    if not ok then warn("[Titanus] Key system load failed: " .. tostring(err)) end
end

-- Key helpers
local function saveKey(k) pcall(function() if writefile then writefile(KEY_FILE, k) end end) end
local function loadKey()
    local k; pcall(function() if isfile and isfile(KEY_FILE) then k = readfile(KEY_FILE) end end)
    return (k and #k > 4) and k or nil
end
local function clearKey() pcall(function() if delfile then delfile(KEY_FILE) end end) end

local function checkKey(key)
    if not Junkie then return false, "Key system unavailable" end
    Junkie.script_id = "49842"
    local ok, res = pcall(function() return Junkie.check_key(key) end)
    if ok and type(res) == "table" and res.valid then
        if not res.is_premium then return false, "This key is not premium. You need a premium key for this version." end
        return true
    end
    return false, (type(res) == "table" and res.error) or tostring(res)
end

local function loadScript()
    local nonce = tostring(os.time()) .. "-" .. tostring(math.random(100000, 999999))
    local source = game:HttpGet(SCRIPT_URL .. "?cache=" .. nonce)
    assert(type(source) == "string" and source ~= "", "Titanus download returned no script")
    local run, err = loadstring(source, "@Titanus/main.lua")
    assert(run, "Titanus compile failed: " .. tostring(err))
    return run()
end

-- Try saved key first
local saved = loadKey()
if saved then
    local valid = checkKey(saved)
    if valid then return loadScript() end
    clearKey()
end

-- Key Gate UI
local gui = Instance.new("ScreenGui")
gui.Name = "TitanusKeyGate"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() if gethui then gui.Parent = gethui() return end end)
gui.Parent = game:GetService("CoreGui")

local bg = Instance.new("Frame", gui)
bg.Size = UDim2.new(1, 0, 1, 0)
bg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
bg.BackgroundTransparency = 0.4
bg.BorderSizePixel = 0

local card = Instance.new("Frame", bg)
card.Size = UDim2.new(0, 380, 0, 320)
card.Position = UDim2.new(0.5, -190, 0.5, -160)
card.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
card.BorderSizePixel = 0
local cardCorner = Instance.new("UICorner", card)
cardCorner.CornerRadius = UDim.new(0, 12)
local cardStroke = Instance.new("UIStroke", card)
cardStroke.Color = Color3.fromRGB(180, 40, 40)
cardStroke.Thickness = 2

local title = Instance.new("TextLabel", card)
title.Size = UDim2.new(1, 0, 0, 50)
title.Position = UDim2.new(0, 0, 0, 10)
title.BackgroundTransparency = 1
title.Text = "TITANUS HUB"
title.TextColor3 = Color3.fromRGB(220, 50, 50)
title.TextSize = 28
title.Font = Enum.Font.GothamBold

local sub = Instance.new("TextLabel", card)
sub.Size = UDim2.new(1, -40, 0, 20)
sub.Position = UDim2.new(0, 20, 0, 55)
sub.BackgroundTransparency = 1
sub.Text = "Enter your key to continue"
sub.TextColor3 = Color3.fromRGB(160, 160, 170)
sub.TextSize = 14
sub.Font = Enum.Font.Gotham

local inputBox = Instance.new("TextBox", card)
inputBox.Size = UDim2.new(1, -40, 0, 38)
inputBox.Position = UDim2.new(0, 20, 0, 90)
inputBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
inputBox.BorderSizePixel = 0
inputBox.PlaceholderText = "Paste your key here..."
inputBox.PlaceholderColor3 = Color3.fromRGB(100, 100, 110)
inputBox.Text = ""
inputBox.TextColor3 = Color3.fromRGB(220, 220, 230)
inputBox.TextSize = 14
inputBox.Font = Enum.Font.Gotham
inputBox.ClearTextOnFocus = false
Instance.new("UICorner", inputBox).CornerRadius = UDim.new(0, 8)

local status = Instance.new("TextLabel", card)
status.Size = UDim2.new(1, -40, 0, 18)
status.Position = UDim2.new(0, 20, 0, 132)
status.BackgroundTransparency = 1
status.Text = ""
status.TextColor3 = Color3.fromRGB(255, 80, 80)
status.TextSize = 12
status.Font = Enum.Font.Gotham
status.TextXAlignment = Enum.TextXAlignment.Left

local function makeBtn(name, text, yPos, color)
    local btn = Instance.new("TextButton", card)
    btn.Name = name
    btn.Size = UDim2.new(1, -40, 0, 36)
    btn.Position = UDim2.new(0, 20, 0, yPos)
    btn.BackgroundColor3 = color
    btn.BorderSizePixel = 0
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamBold
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    return btn
end

local submitBtn = makeBtn("Submit", "Redeem Key", 158, Color3.fromRGB(180, 40, 40))
local getKeyBtn = makeBtn("GetKey", "Get Key (Lootlabs)", 202, Color3.fromRGB(60, 60, 80))
local discordBtn = makeBtn("Discord", "Join Discord", 246, Color3.fromRGB(88, 101, 242))

local busy = false
submitBtn.MouseButton1Click:Connect(function()
    if busy then return end
    local key = inputBox.Text:match("^%s*(.-)%s*$")
    if not key or #key < 5 then
        status.Text = "Please enter a valid key."
        return
    end
    busy = true
    submitBtn.Text = "Checking..."
    status.Text = ""
    local valid, err = checkKey(key)
    if valid then
        saveKey(key)
        status.TextColor3 = Color3.fromRGB(80, 220, 80)
        status.Text = "Key valid! Loading..."
        task.wait(0.5)
        gui:Destroy()
        loadScript()
    else
        status.TextColor3 = Color3.fromRGB(255, 80, 80)
        status.Text = tostring(err)
        submitBtn.Text = "Redeem Key"
        busy = false
    end
end)

getKeyBtn.MouseButton1Click:Connect(function()
    if setclipboard then setclipboard(LOOTLABS) end
    status.TextColor3 = Color3.fromRGB(180, 180, 255)
    status.Text = "Link copied! Complete the offer to get your key."
end)

discordBtn.MouseButton1Click:Connect(function()
    if setclipboard then setclipboard(DISCORD) end
    status.TextColor3 = Color3.fromRGB(180, 180, 255)
    status.Text = "Discord link copied!"
end)
