--[[
    ╔══════════════════════════════════════════════╗
    ║           GOSHA HUB v17.1 (Xeno Fix)         ║
    ║  Top Farm | Auto Gift xx:00 | Berry Aura     ║
    ╚══════════════════════════════════════════════╝
]]

if getgenv().GOSHA_HUB then pcall(function() getgenv().GOSHA_HUB:Destroy() end) end
if getgenv().GOSHA_CLEANUP_FULL then pcall(getgenv().GOSHA_CLEANUP_FULL) end
getgenv().GOSHA_RUNNING = true
getgenv().GiftForce = false

if not game:IsLoaded() then pcall(function() game.Loaded:Wait() end) end
task.wait(0.5)

local Players = game:GetService("Players")
local p = Players.LocalPlayer

local function getPlayerGui()
    for _ = 1, 40 do
        local pg = p:FindFirstChildOfClass("PlayerGui")
        if pg then return pg end
        task.wait(0.25)
    end
    return nil
end

local function showError(msg)
    local pg = getPlayerGui()
    if not pg then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = "GoshaError"
    gui.ResetOnSpawn = false
    gui.Parent = pg
    local f = Instance.new("Frame")
    f.Size = UDim2.new(0, 520, 0, 180)
    f.Position = UDim2.new(0.5, -260, 0.5, -90)
    f.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
    f.Parent = gui
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -20, 1, -20)
    l.Position = UDim2.new(0, 10, 0, 10)
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.Code
    l.TextSize = 14
    l.TextWrapped = true
    l.TextColor3 = Color3.fromRGB(255, 90, 90)
    l.Text = msg
    l.Parent = f
end

-- ===== БЕЗОПАСНАЯ ЗАГРУЗКА RAYFIELD =====
local RAYFIELD_URLS = {
    "https://sirius.menu/rayfield",
    "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua",
    "https://cdn.jsdelivr.net/gh/SiriusSoftwareLtd/Rayfield@main/source.lua"
}

local function fetch(url)
    local ok, res = pcall(function() return game:HttpGet(url, true) end)
    if ok and type(res) == "string" and #res > 800 then return res end
    return nil
end

local Rayfield
for _, url in ipairs(RAYFIELD_URLS) do
    local src = fetch(url)
    if src then
        local ok, lib = pcall(function()
            local fn = loadstring or load
            if not fn then error("loadstring недоступен") end
            return fn(src)()
        end)
        if ok and type(lib) == "table" and lib.CreateWindow then
            Rayfield = lib
            break
        end
    end
end

if not Rayfield then
    showError("Gosha HUB: не удалось загрузить библиотеку интерфейса.\nПроверь интернет в экзекьютере и попробуй снова.\nЕсли повторяется — обнови Xeno.")
    return
end

local okWin, Window = pcall(function()
    return Rayfield:CreateWindow({
        Name = "Gosha HUB",
        Icon = "home",
        LoadingTitle = "Gosha HUB v17.1",
        LoadingSubtitle = "by Gta90988",
        Theme = "Green",
        ToggleUIKeybind = "K",
        ConfigurationSaving = { Enabled = true, FolderName = "GoshaHub", FileName = "Config" },
        KeySystem = false,
        Size = UDim2.new(0, 700, 0, 520)
    })
end)

if not okWin or not Window then
    showError("Gosha HUB: окно не создалось.\n" .. tostring(Window))
    return
end
getgenv().GOSHA_HUB = Window

-- ===== СЕРВИСЫ =====
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local UserInput = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

local firetouchinterest = firetouchinterest or function() end

local function getCommF()
    local rem = ReplicatedStorage:FindFirstChild("Remotes")
    if not rem then return nil end
    return rem:FindFirstChild("CommF_")
end

-- ===== КОНФИГ =====
local Config = {
    FlyTime = 1.5, AttackRadius = 120, FarmDelay = 0.25,
    AutoDetect = true, WalkSpeed = 16, CurrentSea = "Auto",
    Weapon = "Auto", FollowTarget = nil, AirFarmHeight = 12,
    SafeTP = true, TargetMob = "Auto", ESPDistance = 3000, TP_Speed = 100,
    BerryRange = 300, MaxHighlights = 200,
    ChestRange = 1500, ChestDelay = 1.0, ChestRetryCount = 3,
    BringMobs = true, BringRadius = 150, AutoSkills = true,
    AutoQuest = true, IgnoreBosses = true, Blacklist = {},
    GiftLeadTime = 20, GiftWait = 0.45, FlySpeed = 60
}

local State = {
    AutoFarm = false, AutoFarmAir = false, AutoBoss = false, KillAura = false,
    AutoHaki = false, AutoClick = false, AutoChest = false, AutoBerryFarm = false,
    AutoGift = false, AutoStore = false, AutoStat = false,
    ESP_Mobs = false, ESP_Players = false, ESP_Fruits = false, ESP_Berries = false,
    ESP_Chests = false, ESP_Bosses = false, ESP_Gifts = false,
    Fly = false, WaterWalk = false, NoClip = false, InfiniteJump = false, AutoDash = false
}

local function randFloat(a, b) return a + math.random() * (b - a) end

local function flyTo(hrp, target, duration)
    duration = duration or Config.FlyTime
    if Config.AutoDetect then duration = duration * randFloat(0.9, 1.3) end
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = target})
    tween:Play()
    tween.Completed:Wait()
    task.wait(randFloat(0.03, 0.1))
end

local function safeTP(hrp, targetCF)
    if not Config.SafeTP then
        hrp.CFrame = targetCF + Vector3.new(0, 5, 0)
        return
    end
    local safeTarget = targetCF + Vector3.new(0, 15, 0)
    flyTo(hrp, CFrame.new(hrp.Position.X, hrp.Position.Y + 120, hrp.Position.Z), 0.8)
    task.wait(0.15)
    flyTo(hrp, CFrame.new(safeTarget.Position.X, safeTarget.Position.Y + 120, safeTarget.Position.Z), 1.5)
    task.wait(0.15)
    flyTo(hrp, safeTarget, 0.6)
end

local function recursiveFind(predicate, maxDepth)
    maxDepth = maxDepth or 6
    local found = {}
    local function scan(parent, depth)
        if depth > maxDepth then return end
        for _, obj in ipairs(parent:GetChildren()) do
            if obj and obj.Parent then
                local ok, r = pcall(predicate, obj)
                if ok and r then table.insert(found, obj) end
                if obj:IsA("Folder") or obj:IsA("Model") then scan(obj, depth + 1) end
            end
        end
    end
    pcall(scan, workspace, 0)
    return found
end

local function getHRP()
    local char = p.Character
    return char and char:FindFirstChild("HumanoidRootPart") or nil
end

local function getPlayerLevel()
    local lvl = 1
    pcall(function() if p.Data and p.Data.Level then lvl = p.Data.Level.Value end end)
    if lvl == 1 then
        local ls = p:FindFirstChild("leaderstats")
        local l = ls and ls:FindFirstChild("Level")
        if l then lvl = l.Value end
    end
    return lvl
end

local function secondsToHour()
    local ok, t = pcall(function() return os.date("*t") end)
    if not ok or not t then return 3600 end
    return (60 - t.min) * 60 - t.sec
end

-- ===== МОБЫ =====
local function isMob(m)
    if not m or m == p.Character then return false end
    if Players:GetPlayerFromCharacter(m) then return false end
    local hum = m:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0 and m:FindFirstChild("HumanoidRootPart") ~= nil
end
local function getAllMobs() return recursiveFind(isMob, 3) end

local BOSS_LIST = {"Gorilla King","Bobby","Yeti","Smoke Admiral","Axe Hand","Warden","Magma Admiral","Fishman Lord","Diamond","Jeremy","Fajita","Cursed Captain","Greybeard","Sea King","Cake Prince","Don Swan","Kitsune","Dough King","Rip Indra","Order","Longma","Soul Reaper"}
local function isBoss(obj)
    for _, b in ipairs(BOSS_LIST) do
        if obj.Name == b and obj:FindFirstChildOfClass("Humanoid") and obj:FindFirstChild("HumanoidRootPart") then return true end
    end
    return false
end
local function getAllBosses() return recursiveFind(isBoss, 3) end

local function isBlacklisted(name)
    for _, b in ipairs(Config.Blacklist) do
        if name:lower():find(b:lower(), 1, true) then return true end
    end
    return false
end

-- ===== ПАРТЫ ОБЪЕКТОВ =====
local function getChestPart(chest)
    if not chest or not chest.Parent then return nil end
    local direct = chest:FindFirstChild("Handle") or chest.PrimaryPart
    if direct then return direct end
    if chest:IsA("BasePart") then return chest end
    return chest:FindFirstChildWhichIsA("BasePart", true)
end

local function isChest(obj)
    if not obj or not obj.Parent then return false end
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    local n = obj.Name:lower()
    local nameMatch = n:find("chest") or n:find("treasure") or n:find("crate")
    local hasClick = obj:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
    if not (nameMatch or hasClick) then return false end
    return getChestPart(obj) ~= nil
end
local function getAllChests() return recursiveFind(isChest, 6) end

local GIFT_KEYWORDS = {"gift", "present", "xmasgift", "christmasgift"}
local function isGift(obj)
    if not obj or not obj.Parent then return false end
    local n = obj.Name:lower()
    for _, k in ipairs(GIFT_KEYWORDS) do
        if n:find(k) then return getChestPart(obj) ~= nil end
    end
    return false
end
local function getAllGifts() return recursiveFind(isGift, 6) end

-- ===== ФРУКТЫ =====
local FRUITS = {["Rocket"]=true,["Spin"]=true,["Chop"]=true,["Spring"]=true,["Bomb"]=true,["Smoke"]=true,["Spike"]=true,["Flame"]=true,["Falcon"]=true,["Ice"]=true,["Sand"]=true,["Dark"]=true,["Diamond"]=true,["Light"]=true,["Rubber"]=true,["Barrier"]=true,["Magma"]=true,["Door"]=true,["Quake"]=true,["Buddha"]=true,["Love"]=true,["Spider"]=true,["Sound"]=true,["Phoenix"]=true,["Portal"]=true,["Rumble"]=true,["Pain"]=true,["Blizzard"]=true,["Gravity"]=true,["Mammoth"]=true,["T-Rex"]=true,["Dough"]=true,["Shadow"]=true,["Venom"]=true,["Control"]=true,["Spirit"]=true,["Dragon"]=true,["Leopard"]=true,["Kitsune"]=true}
local function isFruit(obj)
    if not obj or not obj.Parent then return false end
    if obj:IsA("Tool") and obj:FindFirstChild("Handle") then return true end
    if obj:IsA("Model") then
        if not obj:FindFirstChild("Handle") and not obj.PrimaryPart then return false end
        for name in pairs(FRUITS) do if obj.Name == name or obj.Name:find(name) then return true end end
    end
    return false
end
local function getFruitName(obj) for name in pairs(FRUITS) do if obj.Name == name or obj.Name:find(name) then return name end end return obj.Name end
local function getAllFruits()
    local list = {}
    for _, obj in ipairs(workspace:GetChildren()) do if isFruit(obj) then table.insert(list, obj) end end
    for _, obj in ipairs(recursiveFind(isFruit, 4)) do table.insert(list, obj) end
    return list
end

-- ===== ЯГОДЫ =====
local BERRY_NAMES = {"Green Toad Berry","White Cloud Berry","Blue Icicle Berry","Purple Jelly Berry","Pink Pig Berry","Orange Berry","Yellow Star Berry","Red Cherry Berry"}
local function isBerry(obj)
    if not obj or not obj.Parent then return false end
    if not (obj:FindFirstChild("Handle") or (obj:IsA("BasePart") and obj.Name:lower():find("berry"))) then return false end
    for _, bn in ipairs(BERRY_NAMES) do
        if obj.Name == bn or obj.Name:find(bn) then return true end
    end
    return false
end
local function getAllBerries()
    local hrp = getHRP()
    local list = {}
    if not hrp then return list end
    for _, obj in ipairs(recursiveFind(isBerry, 4)) do
        local h = getChestPart(obj)
        if h and (h.Position - hrp.Position).Magnitude < Config.BerryRange then
            table.insert(list, obj)
            if #list >= 30 then break end
        end
    end
    return list
end

-- ===== ОСТРОВА =====
local ISLANDS = {
    {name="Starter Island", cf=CFrame.new(0,20,0), sea=1}, {name="Marine Fortress", cf=CFrame.new(-2500,30,-2500), sea=1}, {name="Middle Town", cf=CFrame.new(-600,15,600), sea=1}, {name="Jungle", cf=CFrame.new(-1500,20,200), sea=1}, {name="Pirate Village", cf=CFrame.new(-1200,20,3300), sea=1}, {name="Desert", cf=CFrame.new(-1300,20,4300), sea=1}, {name="Frozen Village", cf=CFrame.new(-1100,20,5800), sea=1}, {name="Colosseum", cf=CFrame.new(-1500,40,2000), sea=1}, {name="Magma Village", cf=CFrame.new(-5200,30,1000), sea=1}, {name="Underwater City", cf=CFrame.new(-4000,-200,5000), sea=1}, {name="Fountain City", cf=CFrame.new(5200,30,4000), sea=1}, {name="Skylands", cf=CFrame.new(-4500,800,-3000), sea=1},
    {name="Cafe", cf=CFrame.new(-380, 60, 260), sea=2},
    {name="Kingdom of Rose", cf=CFrame.new(-400, 35, 2000), sea=2},
    {name="Green Zone", cf=CFrame.new(100,20,500), sea=2},
    {name="Graveyard Island", cf=CFrame.new(-4000,30,-5000), sea=2},
    {name="Ice Castle", cf=CFrame.new(500,30,-1500), sea=2},
    {name="Snow Mountain", cf=CFrame.new(1000,50,-1000), sea=2},
    {name="Forgotten Island", cf=CFrame.new(-3000,20,-2000), sea=2},
    {name="Hot and Cold", cf=CFrame.new(-5000, 30, -3000), sea=2},
    {name="Cursed Ship", cf=CFrame.new(1000,50,-2000), sea=2},
    {name="Port Town", cf=CFrame.new(-300,20,5000), sea=3},
    {name="Hydra Island", cf=CFrame.new(5000,30,1000), sea=3},
    {name="Great Tree", cf=CFrame.new(2000,50,-2000), sea=3},
    {name="Floating Turtle", cf=CFrame.new(3000,30,3000), sea=3},
    {name="Tiki Outpost", cf=CFrame.new(-1000,20,-5000), sea=3},
    {name="Candy Cane Land", cf=CFrame.new(2000,30,3000), sea=3},
    {name="Prehistoric Island", cf=CFrame.new(5000,30,-4000), sea=3},
    {name="Haunted Castle", cf=CFrame.new(-5000,50,5000), sea=3},
    {name="Castle on the Sea", cf=CFrame.new(5000,30,-3000), sea=3}
}

local GIFT_POINTS = {}
for _, isl in ipairs(ISLANDS) do
    for i = 1, 3 do
        local a = math.rad(i * 120)
        table.insert(GIFT_POINTS, isl.cf * CFrame.new(math.cos(a) * 45, 3, math.sin(a) * 45))
    end
end

-- ===== КВЕСТЫ =====
local QUEST_DATA = {
    ["Bandit"]         = {q="Bandit",         lvl=5},
    ["Monkey"]         = {q="Monkey",         lvl=10},
    ["Gorilla"]        = {q="Gorilla",        lvl=20},
    ["Pirate"]         = {q="Pirate",         lvl=30},
    ["Brute"]          = {q="Brute",          lvl=45},
    ["Desert Bandit"]  = {q="Desert Bandit",  lvl=60},
    ["Snow Bandit"]    = {q="Snow Bandit",    lvl=90},
    ["Snowman"]        = {q="Snowman",        lvl=105},
    ["Sky Bandit"]     = {q="Sky Bandit",     lvl=150},
    ["Dark Master"]    = {q="Dark Master",    lvl=175},
    ["Demonic Soul"]   = {q="Demonic Soul",   lvl=210},
    ["Living Zombie"]  = {q="Living Zombie",  lvl=245},
    ["Posessed Mummy"] = {q="Posessed Mummy", lvl=275},
    ["Snow Trooper"]   = {q="Snow Trooper",   lvl=300},
    ["Winter Warrior"] = {q="Winter Warrior", lvl=325},
    ["Fishman"]        = {q="Fishman",        lvl=375},
    ["Mercenary"]      = {q="Mercenary",      lvl=575},
    ["Swan Pirate"]    = {q="Swan Pirate",    lvl=625},
    ["Raider"]         = {q="Raider",         lvl=675},
    ["Magma Ninja"]    = {q="Magma Ninja",    lvl=725},
    ["Lava Pirate"]    = {q="Lava Pirate",    lvl=775},
    ["Arctic Warrior"] = {q="Arctic Warrior", lvl=1050},
    ["Snow Lurker"]    = {q="Snow Lurker",    lvl=1125},
    ["Corsair"]        = {q="Corsair",        lvl=1225},
    ["Nurse"]          = {q="Nurse",          lvl=1325},
    ["Reborn Skeleton"]= {q="Reborn Skeleton",lvl=1650},
    ["Living Zombie2"] = {q="Living Zombie",  lvl=1700}
}

-- ===== ОРУЖИЕ / АТАКА =====
local function getWeapon()
    local char = p.Character
    if not char then return nil end
    local melee, sword, gun, fruit
    for _, w in ipairs(char:GetChildren()) do
        if w:IsA("Tool") then
            local ok, wt = pcall(function() return w.ToolTip:lower() end)
            wt = ok and wt or ""
            if wt:find("melee") or wt:find("combat") then melee = w end
            if wt:find("sword") or wt:find("blade") then sword = w end
            if wt:find("gun") or wt:find("pistol") then gun = w end
            if FRUITS[w.Name] then fruit = w end
        end
    end
    if Config.Weapon == "Melee" and melee then return melee end
    if Config.Weapon == "Sword" and sword then return sword end
    if Config.Weapon == "Gun" and gun then return gun end
    if Config.Weapon == "Fruit" and fruit then return fruit end
    if Config.Weapon == "Auto" then return fruit or sword or melee or gun or char:FindFirstChildOfClass("Tool") end
    return char:FindFirstChildOfClass("Tool")
end

local function equipBest()
    local w = getWeapon()
    local char = p.Character
    if w and char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and w.Parent == char then pcall(function() hum:EquipTool(w) end) end
    end
end

local function attack()
    local weapon = getWeapon()
    if weapon then pcall(function() weapon:Activate() end) end
    if Config.AutoSkills then
        for _, key in ipairs({"Z", "X", "C", "V"}) do
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode[key], false, game)
                VIM:SendKeyEvent(false, Enum.KeyCode[key], false, game)
            end)
        end
    end
    pcall(function()
        VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
end

local function getFarmTarget()
    local hrp = getHRP()
    if not hrp then return nil end
    local lvl = getPlayerLevel()
    local best, bestScore = nil, math.huge
    for _, m in ipairs(getAllMobs()) do
        if not (Config.IgnoreBosses and isBoss(m)) and not isBlacklisted(m.Name) then
            local match = Config.TargetMob == "Auto" or m.Name:lower():find(Config.TargetMob:lower(), 1, true)
            if match then
                local root = m:FindFirstChild("HumanoidRootPart")
                if root then
                    local d = (root.Position - hrp.Position).Magnitude
                    if d <= Config.AttackRadius then
                        local score = d
                        if Config.TargetMob == "Auto" then
                            local q = QUEST_DATA[m.Name]
                            if q and q.lvl > lvl + 25 then score = score + 600 end
                        end
                        if score < bestScore then best, bestScore = m, score end
                    end
                end
            end
        end
    end
    return best
end

-- ===== ESP =====
getgenv().GOSHA_ESP = {}
local espCache = getgenv().GOSHA_ESP

local function getActiveESPCount()
    local c = 0
    for _ in pairs(espCache) do c = c + 1 end
    return c
end

local function removeESP(obj)
    if espCache[obj] then
        pcall(function() if espCache[obj].hl then espCache[obj].hl:Destroy() end end)
        pcall(function() if espCache[obj].bb then espCache[obj].bb:Destroy() end end)
        espCache[obj] = nil
    end
end

getgenv().GOSHA_CLEANUP = function()
    local c = 0
    for obj in pairs(espCache) do removeESP(obj); c = c + 1 end
    return c
end

local function applyESP(obj, color, text)
    if not obj or not obj.Parent then return end
    if not espCache[obj] and getActiveESPCount() >= Config.MaxHighlights then return end
    local hrp = getHRP()
    if not hrp then return end
    local root = obj:FindFirstChild("HumanoidRootPart") or getChestPart(obj)
    if not root then return end
    local dist = (root.Position - hrp.Position).Magnitude
    if dist > Config.ESPDistance then
        if espCache[obj] then removeESP(obj) end
        return
    end
    if espCache[obj] and (not espCache[obj].hl or not espCache[obj].hl.Parent) then removeESP(obj) end
    if not espCache[obj] then
        pcall(function()
            local hl = Instance.new("Highlight")
            hl.FillColor = color
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.5
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = obj
            local bb = Instance.new("BillboardGui")
            bb.Size = UDim2.new(0, 220, 0, 30)
            bb.StudsOffset = Vector3.new(0, 3, 0)
            bb.AlwaysOnTop = true
            bb.Parent = root
            local lbl = Instance.new("TextLabel", bb)
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextColor3 = color
            lbl.TextStrokeTransparency = 0
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 13
            espCache[obj] = {hl = hl, bb = bb, lbl = lbl, baseName = text or obj.Name}
        end)
    end
    local data = espCache[obj]
    if data and data.lbl then
        data.lbl.Text = data.baseName .. " [" .. math.floor(dist) .. "m]"
    end
end

-- ===== HUD =====
local hud, hudLabel
task.spawn(function()
    local pg = getPlayerGui()
    if not pg then return end
    pcall(function()
        hud = Instance.new("ScreenGui")
        hud.Name = "GoshaHUD"
        hud.ResetOnSpawn = false
        hud.IgnoreGuiInset = true
        hud.Parent = pg

        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(0, 260, 0, 100)
        frame.Position = UDim2.new(0, 12, 0, 12)
        frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
        frame.BackgroundTransparency = 0.25
        frame.BorderSizePixel = 0
        frame.Parent = hud
        Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

        hudLabel = Instance.new("TextLabel")
        hudLabel.Size = UDim2.new(1, -12, 1, -12)
        hudLabel.Position = UDim2.new(0, 6, 0, 6)
        hudLabel.BackgroundTransparency = 1
        hudLabel.Font = Enum.Font.Code
        hudLabel.TextSize = 13
        hudLabel.TextColor3 = Color3.fromRGB(120, 255, 120)
        hudLabel.TextXAlignment = Enum.TextXAlignment.Left
        hudLabel.TextYAlignment = Enum.TextYAlignment.Top
        hudLabel.Text = "Gosha HUB v17.1"
        hudLabel.Parent = frame
    end)
end)

-- ===== UI =====
local FarmTab = Window:CreateTab("Farm", "sword")
FarmTab:CreateSection("Автофарм")
FarmTab:CreateToggle({ Name = "Auto Farm (Ground)", CurrentValue = false, Flag = "AutoFarm", Callback = function(v) State.AutoFarm = v end })
FarmTab:CreateToggle({ Name = "Auto Farm (Air)", CurrentValue = false, Flag = "AutoFarmAir", Callback = function(v) State.AutoFarmAir = v end })
FarmTab:CreateToggle({ Name = "Kill Aura (без движения)", CurrentValue = false, Flag = "KillAura", Callback = function(v) State.KillAura = v end })
FarmTab:CreateToggle({ Name = "Auto Boss", CurrentValue = false, Flag = "AutoBoss", Callback = function(v) State.AutoBoss = v end })
FarmTab:CreateToggle({ Name = "Mob Magnet (стягивать мобов)", CurrentValue = true, Flag = "BringMobs", Callback = function(v) Config.BringMobs = v end })
FarmTab:CreateToggle({ Name = "Авто-квест под уровень", CurrentValue = true, Flag = "AutoQuest", Callback = function(v) Config.AutoQuest = v end })
FarmTab:CreateToggle({ Name = "Игнорировать боссов в фарме", CurrentValue = true, Flag = "IgnoreBosses", Callback = function(v) Config.IgnoreBosses = v end })
FarmTab:CreateToggle({ Name = "Авто-скиллы (Z/X/C/V)", CurrentValue = true, Flag = "AutoSkills", Callback = function(v) Config.AutoSkills = v end })
FarmTab:CreateToggle({ Name = "Auto Haki", CurrentValue = false, Flag = "AutoHaki", Callback = function(v) State.AutoHaki = v end })
FarmTab:CreateToggle({ Name = "Auto Click", CurrentValue = false, Flag = "AutoClick", Callback = function(v) State.AutoClick = v end })

FarmTab:CreateSection("Настройки фарма")
FarmTab:CreateDropdown({ Name = "Кого фармить", Options = {"Auto","Bandit","Monkey","Pirate","Brute","Snow Bandit","Zombie","Swan Pirate","Ice Pirate","Fishman","Soldier","Mercenary","Raider","Magma Ninja","Lava Pirate","Arctic Warrior"}, CurrentOption = {"Auto"}, Flag = "TargetMob", Callback = function(v) Config.TargetMob = v[1] end })
FarmTab:CreateDropdown({ Name = "Оружие", Options = {"Auto","Melee","Sword","Gun","Fruit"}, CurrentOption = {"Auto"}, Flag = "Weapon", Callback = function(v) Config.Weapon = v[1]; equipBest() end })
FarmTab:CreateInput({ Name = "Блэклист мобов (через запятую)", CurrentValue = "", Flag = "Blacklist", Callback = function(v)
    Config.Blacklist = {}
    for name in string.gmatch(v, "[^,]+") do
        local trimmed = name:gsub("^%s*(.-)%s*$", "%1")
        if trimmed ~= "" then table.insert(Config.Blacklist, trimmed) end
    end
end })
FarmTab:CreateSlider({ Name = "Радиус атаки", Range = {5, 300}, Increment = 5, Suffix = " studs", CurrentValue = 120, Flag = "AttackRadius", Callback = function(v) Config.AttackRadius = v end })
FarmTab:CreateSlider({ Name = "Задержка атаки", Range = {1, 20}, Increment = 1, Suffix = " x0.05с", CurrentValue = 5, Flag = "FarmDelay", Callback = function(v) Config.FarmDelay = v * 0.05 end })
FarmTab:CreateSlider({ Name = "Высота Air Farm", Range = {5, 30}, Increment = 1, Suffix = " studs", CurrentValue = 12, Flag = "AirHeight", Callback = function(v) Config.AirFarmHeight = v end })
FarmTab:CreateSlider({ Name = "Радиус Mob Magnet", Range = {50, 400}, Increment = 10, Suffix = " studs", CurrentValue = 150, Flag = "BringRadius", Callback = function(v) Config.BringRadius = v end })

local CollectTab = Window:CreateTab("Сбор", "package")
CollectTab:CreateSection("Подарки")
CollectTab:CreateToggle({ Name = "Auto Gift (ждать xx:00)", CurrentValue = false, Flag = "AutoGift", Callback = function(v) State.AutoGift = v end })
CollectTab:CreateSlider({ Name = "Задержка на точке", Range = {1, 20}, Increment = 1, Suffix = " x0.05с", CurrentValue = 9, Flag = "GiftWait", Callback = function(v) Config.GiftWait = v * 0.05 end })
CollectTab:CreateButton({ Name = "Собрать подарки СЕЙЧАС", Callback = function() getgenv().GiftForce = true end })
CollectTab:CreateButton({ Name = "Сколько до следующего часа?", Callback = function()
    local left = secondsToHour()
    Rayfield:Notify({Title="Таймер", Content=math.floor(left / 60) .. " мин " .. (left % 60) .. " сек", Duration=5})
end })

CollectTab:CreateSection("Сундуки")
CollectTab:CreateToggle({ Name = "Auto Chest", CurrentValue = false, Flag = "AutoChest", Callback = function(v) State.AutoChest = v end })
CollectTab:CreateSlider({ Name = "Дальность сундуков", Range = {300, 3000}, Increment = 100, Suffix = " studs", CurrentValue = 1500, Flag = "ChestRange", Callback = function(v) Config.ChestRange = v end })
CollectTab:CreateSlider({ Name = "Задержка сундуков", Range = {1, 10}, Increment = 1, Suffix = " x0.5с", CurrentValue = 2, Flag = "ChestDelay", Callback = function(v) Config.ChestDelay = v * 0.5 end })

CollectTab:CreateSection("Ягоды для ауры")
CollectTab:CreateToggle({ Name = "Auto Berry (только если есть)", CurrentValue = false, Flag = "AutoBerryFarm", Callback = function(v) State.AutoBerryFarm = v end })
CollectTab:CreateSlider({ Name = "Радиус ягод", Range = {100, 1000}, Increment = 50, Suffix = " studs", CurrentValue = 300, Flag = "BerryRange", Callback = function(v) Config.BerryRange = v end })

CollectTab:CreateSection("Инвентарь")
CollectTab:CreateToggle({ Name = "Auto Store Fruit (дешёвые)", CurrentValue = false, Flag = "AutoStore", Callback = function(v) State.AutoStore = v end })

local VisualTab = Window:CreateTab("Visual", "eye")
VisualTab:CreateSection("ESP")
VisualTab:CreateSlider({ Name = "Дальность ESP", Range = {500, 5000}, Increment = 100, Suffix = " studs", CurrentValue = 3000, Flag = "ESPDistance", Callback = function(v) Config.ESPDistance = v end })
VisualTab:CreateToggle({ Name = "ESP Мобы", CurrentValue = false, Flag = "ESP_Mobs", Callback = function(v) State.ESP_Mobs = v; if not v then for o in pairs(espCache) do if isMob(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Игроки", CurrentValue = false, Flag = "ESP_Players", Callback = function(v) State.ESP_Players = v; if not v then for o in pairs(espCache) do if Players:GetPlayerFromCharacter(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Фрукты", CurrentValue = false, Flag = "ESP_Fruits", Callback = function(v) State.ESP_Fruits = v; if not v then for o in pairs(espCache) do if isFruit(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Ягоды", CurrentValue = false, Flag = "ESP_Berries", Callback = function(v) State.ESP_Berries = v; if not v then for o in pairs(espCache) do if isBerry(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Сундуки", CurrentValue = false, Flag = "ESP_Chests", Callback = function(v) State.ESP_Chests = v; if not v then for o in pairs(espCache) do if isChest(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Подарки", CurrentValue = false, Flag = "ESP_Gifts", Callback = function(v) State.ESP_Gifts = v; if not v then for o in pairs(espCache) do if isGift(o) then removeESP(o) end end end end })
VisualTab:CreateToggle({ Name = "ESP Боссы", CurrentValue = false, Flag = "ESP_Bosses", Callback = function(v) State.ESP_Bosses = v; if not v then for o in pairs(espCache) do if isBoss(o) then removeESP(o) end end end end })
VisualTab:CreateButton({ Name = "ВЫКЛЮЧИТЬ ВСЁ ESP", Callback = function()
    local c = getgenv().GOSHA_CLEANUP()
    State.ESP_Mobs, State.ESP_Players, State.ESP_Fruits = false, false, false
    State.ESP_Berries, State.ESP_Chests, State.ESP_Gifts, State.ESP_Bosses = false, false, false, false
    Rayfield:Notify({Title="ESP", Content="Очищено: " .. c, Duration=3})
end })

local TeleportTab = Window:CreateTab("Teleport", "map")
TeleportTab:CreateSection("К объектам")
TeleportTab:CreateButton({ Name = "TP к ближайшему фрукту", Callback = function()
    local fruits = getAllFruits()
    local hrp = getHRP()
    if #fruits == 0 or not hrp then Rayfield:Notify({Title="Фрукты", Content="Не найдено", Duration=3}) return end
    local best, dist = nil, math.huge
    for _, f in ipairs(fruits) do
        local h = getChestPart(f)
        if h then local d = (h.Position - hrp.Position).Magnitude; if d < dist then best, dist = f, d end end
    end
    if best then
        local h = getChestPart(best)
        safeTP(hrp, h.CFrame * CFrame.new(0, 0, 3))
        Rayfield:Notify({Title="ТП к фрукту", Content=getFruitName(best), Duration=3})
    end
end })
TeleportTab:CreateButton({ Name = "TP к ближайшей ягоде", Callback = function()
    local berries = getAllBerries()
    local hrp = getHRP()
    if #berries == 0 or not hrp then Rayfield:Notify({Title="Ягоды", Content="Не найдено рядом", Duration=3}) return end
    local best, dist = nil, math.huge
    for _, b in ipairs(berries) do
        local h = getChestPart(b)
        if h then local d = (h.Position - hrp.Position).Magnitude; if d < dist then best, dist = b, d end end
    end
    if best then
        local h = getChestPart(best)
        safeTP(hrp, h.CFrame * CFrame.new(0, 0, 3))
        Rayfield:Notify({Title="ТП к ягоде", Content=best.Name, Duration=3})
    end
end })
TeleportTab:CreateButton({ Name = "TP к ближайшему сундуку", Callback = function()
    local chests = getAllChests()
    local hrp = getHRP()
    if #chests == 0 or not hrp then Rayfield:Notify({Title="Сундуки", Content="Не найдено", Duration=3}) return end
    local best, dist = nil, math.huge
    for _, c in ipairs(chests) do
        local h = getChestPart(c)
        if h then local d = (h.Position - hrp.Position).Magnitude; if d < dist then best, dist = c, d end end
    end
    if best then
        local h = getChestPart(best)
        safeTP(hrp, h.CFrame * CFrame.new(0, 0, 3))
        Rayfield:Notify({Title="ТП к сундуку", Content=math.floor(dist) .. "m", Duration=3})
    end
end })

TeleportTab:CreateSection("Острова")
TeleportTab:CreateToggle({ Name = "Safe TP (плавный полёт)", CurrentValue = true, Flag = "SafeTP", Callback = function(v) Config.SafeTP = v end })
TeleportTab:CreateButton({ Name = "Авто-определение моря", Callback = function() Config.CurrentSea = "Auto" end })
TeleportTab:CreateButton({ Name = "1 море", Callback = function() Config.CurrentSea = 1 end })
TeleportTab:CreateButton({ Name = "2 море", Callback = function() Config.CurrentSea = 2 end })
TeleportTab:CreateButton({ Name = "3 море", Callback = function() Config.CurrentSea = 3 end })
for _, isl in ipairs(ISLANDS) do
    TeleportTab:CreateButton({ Name = "[" .. isl.sea .. "] " .. isl.name, Callback = function()
        local hrp = getHRP()
        if hrp then
            safeTP(hrp, isl.cf * CFrame.new(0, 0, 5))
            Rayfield:Notify({Title="ТП", Content=isl.name, Duration=2})
        end
    end })
end

local PlayersTab = Window:CreateTab("Players", "users")
PlayersTab:CreateSection("Слежка")
local function getPlayerNames()
    local list = {"None"}
    for _, plr in ipairs(Players:GetPlayers()) do if plr ~= p then table.insert(list, plr.Name) end end
    return list
end
PlayersTab:CreateDropdown({
    Name = "Выбрать игрока", Options = getPlayerNames(), CurrentOption = {"None"}, Flag = "FollowPlayer",
    Callback = function(v)
        if v[1] == "None" then
            Config.FollowTarget = nil
            local char = p.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then workspace.CurrentCamera.CameraSubject = hum end
        else
            for _, plr in ipairs(Players:GetPlayers()) do if plr.Name == v[1] then Config.FollowTarget = plr end end
        end
    end
})
PlayersTab:CreateButton({ Name = "ТП к игроку", Callback = function()
    local tp = Config.FollowTarget
    local hrp = getHRP()
    if not tp or not hrp then return end
    local tChar = tp.Character
    local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart")
    if not tHrp then return end
    local closest, minD = nil, math.huge
    for _, isl in ipairs(ISLANDS) do
        local d = (tHrp.Position - isl.cf.Position).Magnitude
        if d < minD then minD, closest = d, isl end
    end
    if closest then safeTP(hrp, closest.cf) end
    task.wait(0.5)
    tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart")
    if tHrp then safeTP(hrp, tHrp.CFrame * CFrame.new(0, 0, 5)) end
end })
PlayersTab:CreateButton({ Name = "Прекратить слежку", Callback = function()
    Config.FollowTarget = nil
    local char = p.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then workspace.CurrentCamera.CameraSubject = hum end
end })

local MoveTab = Window:CreateTab("Move", "wind")
MoveTab:CreateSection("Движение")
MoveTab:CreateToggle({ Name = "Fly (F)", CurrentValue = false, Flag = "Fly", Callback = function(v) State.Fly = v end })
MoveTab:CreateSlider({ Name = "Скорость полёта", Range = {20, 300}, Increment = 5, Suffix = " studs/s", CurrentValue = 60, Flag = "FlySpeed", Callback = function(v) Config.FlySpeed = v end })
MoveTab:CreateSlider({ Name = "WalkSpeed", Range = {16, 300}, Increment = 1, Suffix = " studs/s", CurrentValue = 16, Flag = "WalkSpeed", Callback = function(v)
    Config.WalkSpeed = v
    local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
    if h then h.WalkSpeed = v end
end })
MoveTab:CreateSection("Хаки движения")
MoveTab:CreateToggle({ Name = "Water Walk", CurrentValue = false, Flag = "WaterWalk", Callback = function(v) State.WaterWalk = v end })
MoveTab:CreateToggle({ Name = "NoClip", CurrentValue = false, Flag = "NoClip", Callback = function(v) State.NoClip = v end })
MoveTab:CreateToggle({ Name = "Infinite Jump", CurrentValue = false, Flag = "InfiniteJump", Callback = function(v) State.InfiniteJump = v end })
MoveTab:CreateToggle({ Name = "Auto Dash", CurrentValue = false, Flag = "AutoDash", Callback = function(v) State.AutoDash = v end })

local MiscTab = Window:CreateTab("Misc", "settings")
MiscTab:CreateSection("Разное")
MiscTab:CreateToggle({ Name = "Anti-AFK", CurrentValue = true, Flag = "AntiAFK", Callback = function(v) getgenv().AntiAFK = v end })
MiscTab:CreateToggle({ Name = "Auto Stat (Melee/Defense)", CurrentValue = false, Flag = "AutoStat", Callback = function(v) State.AutoStat = v end })
MiscTab:CreateButton({ Name = "Респавн", Callback = function() if p.Character then p.Character:BreakJoints() end end })
MiscTab:CreateButton({ Name = "Server Hop", Callback = function()
    Rayfield:Notify({Title="Server Hop", Content="Ищу сервер...", Duration=3})
    task.spawn(function()
        local ok, res = pcall(function()
            return HttpService:JSONDecode(game:HttpGet(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)))
        end)
        if ok and res and res.data then
            for _, s in ipairs(res.data) do
                if s.playing < s.maxPlayers and s.id ~= game.JobId then
                    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, p) end)
                    return
                end
            end
        end
        Rayfield:Notify({Title="Server Hop", Content="Свободных серверов нет", Duration=4})
    end)
end })
MiscTab:CreateButton({ Name = "FPS / Ping", Callback = function()
    pcall(function()
        local fps = math.floor(1 / RunService.RenderStepped:Wait())
        local ping = math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue())
        Rayfield:Notify({Title="Info", Content="FPS: " .. fps .. " | Ping: " .. ping .. "ms", Duration=5})
    end)
end })
MiscTab:CreateButton({ Name = "DEBUG: сундуки / ягоды рядом", Callback = function()
    local chests = getAllChests()
    local hrp = getHRP()
    local near = 0
    if hrp then
        for _, c in ipairs(chests) do
            local part = getChestPart(c)
            if part and (part.Position - hrp.Position).Magnitude < Config.ChestRange then near = near + 1 end
        end
    end
    Rayfield:Notify({Title="DEBUG", Content="Сундуков: " .. #chests .. " | рядом: " .. near .. " | ягод: " .. #getAllBerries(), Duration=6})
end })

local HelpTab = Window:CreateTab("Help", "circle-help")
HelpTab:CreateSection("Поддержка")
HelpTab:CreateButton({
    Name = "Discord сервер скрипта",
    Callback = function()
        pcall(function() setclipboard("https://discord.gg/trxhSYeJa") end)
        Rayfield:Notify({Title = "Gosha HUB | Discord", Content = "Ссылка скопирована!", Duration = 5})
    end
})

-- ===== ЛОГИКА =====
local flyVel, flyGyro
UserInput.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.F and State.Fly then
        local hrp = getHRP()
        if not hrp then return end
        if flyVel then
            pcall(function() flyVel:Destroy() end)
            pcall(function() flyGyro:Destroy() end)
            flyVel, flyGyro = nil, nil
        else
            flyVel = Instance.new("BodyVelocity"); flyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9); flyVel.Parent = hrp
            flyGyro = Instance.new("BodyGyro"); flyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9); flyGyro.P = 1000; flyGyro.Parent = hrp
        end
    end
end)

RunService.RenderStepped:Connect(function()
    if State.Fly and flyVel and flyGyro then
        local hrp = getHRP()
        if hrp then
            local cam = workspace.CurrentCamera
            local move = Vector3.new()
            if UserInput:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
            if UserInput:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end
            flyVel.Velocity = move * Config.FlySpeed
            flyGyro.CFrame = cam.CFrame
        end
    end
end)

local waterWalkBP
RunService.Heartbeat:Connect(function()
    if State.WaterWalk then
        local hrp = getHRP()
        if hrp and hrp.Position.Y < 5 then
            if not waterWalkBP then
                waterWalkBP = Instance.new("BodyPosition")
                waterWalkBP.MaxForce = Vector3.new(0, 40000, 0)
                waterWalkBP.P = 5000
                waterWalkBP.Parent = hrp
            end
            waterWalkBP.Position = Vector3.new(hrp.Position.X, 3, hrp.Position.Z)
        elseif waterWalkBP then
            pcall(function() waterWalkBP:Destroy() end); waterWalkBP = nil
        end
    elseif waterWalkBP then
        pcall(function() waterWalkBP:Destroy() end); waterWalkBP = nil
    end
end)

RunService.Stepped:Connect(function()
    if State.NoClip then
        local char = p.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
        end
    end
end)

UserInput.JumpRequest:Connect(function()
    if State.InfiniteJump then
        local char = p.Character
        local h = char and char:FindFirstChildOfClass("Humanoid")
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

p.Idled:Connect(function()
    if getgenv().AntiAFK == false then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

task.spawn(function()
    while getgenv().GOSHA_RUNNING do
        task.wait(3)
        if State.AutoDash then
            local c = getCommF()
            if c then pcall(function() c:InvokeServer("Dash") end) end
        end
    end
end)

task.spawn(function()
    while getgenv().GOSHA_RUNNING do
        task.wait(0.2)
        local t = Config.FollowTarget
        if t and t.Character then
            local hum = t.Character:FindFirstChildOfClass("Humanoid")
            if hum then workspace.CurrentCamera.CameraSubject = hum end
        end
    end
end)

p.CharacterAdded:Connect(function(char)
    task.wait(2)
    for obj in pairs(espCache) do removeESP(obj) end
    local h = char:FindFirstChildOfClass("Humanoid")
    if h then h.WalkSpeed = Config.WalkSpeed end
end)

-- Быстрый цикл атаки
task.spawn(function()
    while getgenv().GOSHA_RUNNING do
        task.wait(Config.FarmDelay)
        if getHRP() then
            if State.KillAura or State.AutoFarm or State.AutoFarmAir then
                if getFarmTarget() then equipBest(); attack() end
            end
            if State.AutoBoss then
                local hrp = getHRP()
                local bosses = getAllBosses()
                local best, dist = nil, math.huge
                for _, b in ipairs(bosses) do
                    local r = b:FindFirstChild("HumanoidRootPart")
                    if r and hrp then
                        local d = (r.Position - hrp.Position).Magnitude
                        if d < dist then best, dist = b, d end
                    end
                end
                if best and dist < 40 then equipBest(); attack() end
            end
            if State.AutoClick then
                pcall(function()
                    VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                    VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                end)
            end
            if State.AutoHaki then
                local c = getCommF()
                if c then
                    pcall(function() c:InvokeServer("Buso") end)
                    pcall(function() c:InvokeServer("Ken", true) end)
                end
            end
        end
    end
end)

-- Цикл перемещения
task.spawn(function()
    local lastFarm, lastBring = 0, 0
    while getgenv().GOSHA_RUNNING do
        task.wait(0.1)
        local now = tick()
        local hrp = getHRP()

        if Config.AutoQuest and (State.AutoFarm or State.AutoFarmAir) and now - lastFarm > 5 then
            lastFarm = now
            local lvl = getPlayerLevel()
            local bestMob, bestLvl = nil, -1
            for name, data in pairs(QUEST_DATA) do
                if data.lvl <= lvl + 10 and data.lvl > bestLvl then bestMob, bestLvl = name, data.lvl end
            end
            if bestMob then
                local c = getCommF()
                if c then pcall(function() c:InvokeServer("StartQuest", QUEST_DATA[bestMob].q, QUEST_DATA[bestMob].lvl) end) end
            end
        end

        if (State.AutoFarm or State.AutoFarmAir) and hrp and now - lastFarm > 0.2 then
            local target = getFarmTarget()
            if target then
                local root = target:FindFirstChild("HumanoidRootPart")
                if root then
                    local d = (root.Position - hrp.Position).Magnitude
                    if d > 12 then
                        local goal
                        if State.AutoFarmAir then
                            goal = root.CFrame * CFrame.new(0, Config.AirFarmHeight, 3)
                        else
                            local a = math.rad(math.random(0, 360))
                            goal = root.CFrame * CFrame.new(math.cos(a) * 6, 0, math.sin(a) * 6)
                        end
                        flyTo(hrp, goal, 0.35)
                    end
                end
            end
        end

        if Config.BringMobs and (State.AutoFarm or State.AutoFarmAir or State.KillAura) and hrp and now - lastBring > 0.4 then
            lastBring = now
            for _, m in ipairs(getAllMobs()) do
                local root = m:FindFirstChild("HumanoidRootPart")
                if root and (root.Position - hrp.Position).Magnitude < Config.BringRadius then
                    pcall(function() root.CFrame = hrp.CFrame * CFrame.new(randFloat(-8, 8), 0, randFloat(-8, 8)) end)
                end
            end
        end

        if State.AutoBoss and hrp and now - lastFarm > 0.3 then
            local bosses = getAllBosses()
            local best, dist = nil, math.huge
            for _, b in ipairs(bosses) do
                local r = b:FindFirstChild("HumanoidRootPart")
                if r then
                    local d = (r.Position - hrp.Position).Magnitude
                    if d < dist then best, dist = b, d end
                end
            end
            if best and dist > 15 then
                local r = best:FindFirstChild("HumanoidRootPart")
                if r then flyTo(hrp, r.CFrame * CFrame.new(0, 0, 6), 0.5) end
            end
        end
    end
end)

-- Цикл сбора
task.spawn(function()
    local lastChest, lastBerry, lastStore, lastESP = 0, 0, 0, 0
    local berryWarned = false

    while getgenv().GOSHA_RUNNING do
        task.wait(0.1)
        local now = tick()
        local hrp = getHRP()

        if now - lastESP > 0.5 then
            lastESP = now
            if State.ESP_Mobs then for _, m in ipairs(getAllMobs()) do applyESP(m, Color3.fromRGB(255, 60, 60)) end end
            if State.ESP_Players then
                for _, plr in ipairs(Players:GetPlayers()) do
                    local char = plr.Character
                    if char and plr ~= p and char:FindFirstChild("HumanoidRootPart") then
                        local h = char:FindFirstChildOfClass("Humanoid")
                        local hp = h and math.floor(h.Health) or 0
                        applyESP(char, Color3.fromRGB(60, 220, 60), plr.Name .. " HP:" .. hp)
                    end
                end
            end
            if State.ESP_Fruits then for _, o in ipairs(getAllFruits()) do applyESP(o, Color3.fromRGB(255, 180, 60)) end end
            if State.ESP_Berries then for _, o in ipairs(getAllBerries()) do applyESP(o, Color3.fromRGB(180, 100, 255)) end end
            if State.ESP_Chests then for _, o in ipairs(getAllChests()) do applyESP(o, Color3.fromRGB(255, 220, 60)) end end
            if State.ESP_Gifts then for _, o in ipairs(getAllGifts()) do applyESP(o, Color3.fromRGB(255, 80, 80), "GIFT") end end
            if State.ESP_Bosses then for _, o in ipairs(getAllBosses()) do applyESP(o, Color3.fromRGB(255, 0, 150)) end end
            for obj in pairs(espCache) do if not obj.Parent then removeESP(obj) end end
        end

        if State.AutoChest and hrp and now - lastChest > Config.ChestDelay then
            lastChest = now
            local best, dist = nil, math.huge
            for _, c in ipairs(getAllChests()) do
                local part = getChestPart(c)
                if part then
                    local d = (part.Position - hrp.Position).Magnitude
                    if d < dist and d <= Config.ChestRange then best, dist = c, d end
                end
            end
            if best then
                local part = getChestPart(best)
                if part then
                    if dist > 12 then flyTo(hrp, CFrame.new(part.Position + Vector3.new(0, 2, 0)), 0.35) end
                    local cd = part:FindFirstChildWhichIsA("ClickDetector", true)
                    if cd then pcall(fireclickdetector, cd) end
                    pcall(firetouchinterest, hrp, part, 0)
                    pcall(firetouchinterest, hrp, part, 1)
                end
            end
        end

        if State.AutoBerryFarm and hrp and now - lastBerry > 1.5 then
            lastBerry = now
            local berries = getAllBerries()
            if #berries == 0 then
                if not berryWarned then
                    berryWarned = true
                    Rayfield:Notify({Title="Ягоды", Content="Рядом нет ягод", Duration=4})
                end
            else
                berryWarned = false
                local best, dist = nil, math.huge
                for _, b in ipairs(berries) do
                    local h = getChestPart(b)
                    if h then local d = (h.Position - hrp.Position).Magnitude; if d < dist then best, dist = b, d end end
                end
                if best then
                    local h = getChestPart(best)
                    if h and dist > 8 then flyTo(hrp, h.CFrame * CFrame.new(0, 0, 3), 0.35) end
                end
            end
        end

        if State.AutoStore and now - lastStore > 5 then
            lastStore = now
            local c = getCommF()
            if c then
                pcall(function()
                    local inv = c:InvokeServer("getInventory")
                    if type(inv) ~= "table" then return end
                    for name, data in pairs(inv) do
                        if type(data) == "table" and data.Type == "Blox Fruit" and data.Value <= 1000000 then
                            c:InvokeServer("StoreFruit", name)
                        end
                    end
                end)
            end
        end

        if State.AutoStat then
            local c = getCommF()
            if c then
                pcall(function() c:InvokeServer("AddPoint", "Melee", 1) end)
                pcall(function() c:InvokeServer("AddPoint", "Defense", 1) end)
            end
            task.wait(0.4)
        end
    end
end)

-- Цикл подарков
task.spawn(function()
    local collecting = false
    while getgenv().GOSHA_RUNNING do
        task.wait(1)
        local left = secondsToHour()
        local force = getgenv().GiftForce == true
        local active = State.AutoGift or force
        if not active then collecting = false; continue end
        if collecting then continue end
        if left <= Config.GiftLeadTime or force then
            collecting = true
            getgenv().GiftForce = false
            local hrp = getHRP()
            if hrp then
                Rayfield:Notify({Title="Подарки", Content="Старт сбора", Duration=4})
                for _, g in ipairs(getAllGifts()) do
                    local part = getChestPart(g)
                    if part then
                        pcall(flyTo, hrp, part.CFrame, 0.3)
                        local cd = part:FindFirstChildWhichIsA("ClickDetector", true)
                        if cd then pcall(fireclickdetector, cd) end
                        pcall(firetouchinterest, hrp, part, 0)
                        pcall(firetouchinterest, hrp, part, 1)
                        task.wait(0.2)
                    end
                end
                for _, point in ipairs(GIFT_POINTS) do
                    if not getgenv().GOSHA_RUNNING then break end
                    local cur = getHRP()
                    if not cur then break end
                    pcall(flyTo, cur, point, 0.6)
                    for _, g in ipairs(getAllGifts()) do
                        local part = getChestPart(g)
                        if part and (part.Position - cur.Position).Magnitude < 80 then
                            local cd = part:FindFirstChildWhichIsA("ClickDetector", true)
                            if cd then pcall(fireclickdetector, cd) end
                            pcall(firetouchinterest, cur, part, 0)
                            pcall(firetouchinterest, cur, part, 1)
                        end
                    end
                    task.wait(Config.GiftWait)
                end
                Rayfield:Notify({Title="Подарки", Content="Проход завершён", Duration=4})
            end
            collecting = false
            task.wait(5)
        end
    end
end)

-- HUD
task.spawn(function()
    while getgenv().GOSHA_RUNNING do
        task.wait(0.5)
        if hudLabel then
            local left = secondsToHour()
            local farm = State.AutoFarm and "ON" or (State.AutoFarmAir and "AIR" or "off")
            local mode = State.KillAura and "AURA" or farm
            hudLabel.Text = string.format(
                "Gosha HUB v17.1\nFarm: %s | Chest: %s | Berry: %s\nGift: %s | До подарков: %02d:%02d\nУровень: %d | Мобов: %d",
                mode,
                State.AutoChest and "ON" or "off",
                State.AutoBerryFarm and "ON" or "off",
                State.AutoGift and "WAIT" or "off",
                math.floor(left / 60), left % 60,
                getPlayerLevel(), #getAllMobs()
            )
        end
    end
end)

getgenv().GOSHA_CLEANUP_FULL = function()
    getgenv().GOSHA_RUNNING = false
    pcall(function() for obj in pairs(espCache) do removeESP(obj) end end)
    pcall(function() if flyVel then flyVel:Destroy() end end)
    pcall(function() if flyGyro then flyGyro:Destroy() end end)
    pcall(function() if waterWalkBP then waterWalkBP:Destroy() end end)
    pcall(function() if hud then hud:Destroy() end end)
end

Rayfield:Notify({ Title = "Gosha HUB v17.1", Content = "Загружено. Фикс запуска для Xeno.", Duration = 6 })
warn("[Gosha HUB v17.1] OK")
