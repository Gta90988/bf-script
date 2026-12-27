--[[ GOSHA HUB v26.0 - REAL hit registration: no fake mob TP + server pos sync | Xeno ]]
-- Перезапуск без утечек: чистим прошлую версию и выдаём новый run-id
if getgenv().GOSHA_HUB then pcall(function() getgenv().GOSHA_HUB:Destroy() end) end
if getgenv().GOSHA_CLEANUP_FULL then pcall(getgenv().GOSHA_CLEANUP_FULL) end

local RUN = {}
getgenv().GOSHA_RUN_ID = RUN
getgenv().GOSHA_RUNNING = true
getgenv().GOSHA_VER = "26.0"
getgenv().GiftForce = false

local function alive()
    return getgenv().GOSHA_RUN_ID == RUN and getgenv().GOSHA_RUNNING == true
end

if not game:IsLoaded() then pcall(function() game.Loaded:Wait() end) end
task.wait(0.3)

local unpack = unpack or table.unpack
local newcclosure = newcclosure or function(f) return f end
local setreadonly = setreadonly or function() end
local function svc(n)
    local s = game:GetService(n)
    local ok, r = pcall(cloneref, s)
    return ok and r or s
end

local Players = svc("Players")
local RunService = svc("RunService")
local VIM = svc("VirtualInputManager")
local VU = svc("VirtualUser")
local UIS = svc("UserInputService")
local RS = svc("ReplicatedStorage")
local HS = svc("HttpService")
local TS = svc("TeleportService")
local p = Players.LocalPlayer
local firetouchinterest = firetouchinterest or function() end
local fireclickdetector = fireclickdetector or function() end

local CONN = {}
local function conn(sig, fn)
    local c = sig:Connect(fn)
    CONN[#CONN + 1] = c
    return c
end

local function pgui()
    for _ = 1, 40 do
        local g = p:FindFirstChildOfClass("PlayerGui")
        if g then return g end
        task.wait(0.25)
    end
end

-- ===== КОНФИГ =====
local C = {
    Delay = 0.05, Radius = 600, KeepDist = 4, AirH = 10,
    Bring = true, BringR = 220, BringMax = 8, AuraR = 90,
    Combat = true, Dodge = true, Aim = true, Strafe = 12,
    AtkCd = 0.16, SyncDelay = 0.14,
    Skills = true, SkillCd = 0.6, AutoQuest = true, Target = "Auto", BL = "",
    AnyMob = false, LegacySkills = false,
    Weapon = "Auto", FlySpeed = 60, WalkSpeed = 16, ESPD = 3000, ESPItems = 60,
    BerryR = 400, ChestR = 2200, ChestD = 0.5, GiftW = 0.35,
    ServerTP = false, AntiRubber = true, AntiKick = true, AntiAFK = true,
    Bypass = true, Debug = true, Sea = "Auto", Tracer = true,
    StopLvl = 0, Rejoin = true
}
local S = {
    Farm = false, Air = false, Aura = false, Boss = false, Chest = false,
    Berry = false, Gift = false, Store = false, Haki = true, Click = false,
    Stat = false, AutoHop = false,
    EM = false, EP = false, EF = false, EB = false, EC = false, EG = false, EBo = false,
    Fly = false, WW = false, NC = false, IJ = false
}

local function hrp()
    local c = p.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function statValue(name)
    for _, holder in ipairs({ p:FindFirstChild("PlayerData"), p:FindFirstChild("Data") }) do
        local node = holder and holder:FindFirstChild(name)
        if node then
            local ok, v = pcall(function() return node.Value end)
            if ok and v ~= nil then return v end
        end
    end
    return nil
end

local function lvl()
    local v = tonumber(statValue("Level"))
    return v or 1
end

local function cash()
    local v = tonumber(statValue("Cash"))
    return v or 0
end

local function questsFolder()
    for _, holder in ipairs({ p:FindFirstChild("PlayerData"), p:FindFirstChild("Data") }) do
        if holder then
            local q = holder:FindFirstChild("Quests") or holder:FindFirstChild("Quests", true)
            if q then return q end
        end
    end
    return nil
end

local function sea()
    if C.Sea ~= "Auto" then return tonumber(C.Sea) or 1 end
    if game.PlaceId == 2753915549 then return 1 end
    if game.PlaceId == 4442272183 then return 2 end
    if game.PlaceId == 7449423635 then return 3 end
    local l = lvl()
    if l >= 1500 then return 3 end
    if l >= 700 then return 2 end
    return 1
end

-- ===== ЛОГ / УВЕДОМЛЕНИЯ =====
local logLines = {}
local function log(msg)
    table.insert(logLines, 1, os.date("%H:%M:%S") .. " " .. tostring(msg))
    while #logLines > 6 do table.remove(logLines) end
    print("[Gosha] " .. tostring(msg))
end

-- forward declaration: guard использует notify ДО загрузки Rayfield
local notify = function(t, c) log(t .. ": " .. tostring(c)) end

-- ===== ОБХОД АНТИЧИТА =====
local BLOCK_NAMES = {
    "TeleportDetect", "CHECKER_1", "CHECKER", "GUI_CHECK", "OneMoreTime",
    "checkingSPEED", "BANREMOTE", "PERMAIDBAN", "KICKREMOTE", "BR_KICKPC",
    "BR_KICKMOBILE", "AdminDetect", "Kick", "KICK", "kick", "__KICK",
    "BAN", "Ban", "ban", "KICK_PLAYER", "KickPlayer", "BanPlayer",
    "PERMABAN", "PermanentBan", "AntiCheat", "AntiExploit", "Exploit",
    "ExploitDetected", "ExploitDetect", "Detected", "Detection",
    "SpeedHack", "SpeedDetect", "SpeedCheck", "FlagPlayer", "ReportPlayer",
    "KickForExploiting", "AdminKick", "BanUser", "KickUser"
}
local BLOCK = {}
for _, n in ipairs(BLOCK_NAMES) do
    BLOCK[n] = true
    BLOCK[n:lower()] = true
end

-- GUARD — единое состояние хука, чтобы перезапуск скрипта не навешивал
-- бесконечную цепочку __namecall и чтобы тогглы работали на лету.
local GUARD = getgenv().GOSHA_GUARD
if type(GUARD) ~= "table" then
    GUARD = {}
    getgenv().GOSHA_GUARD = GUARD
end
GUARD.enabled = C.Bypass
GUARD.antiKick = C.AntiKick
GUARD.player = p
GUARD.block = BLOCK
GUARD.kicks = tonumber(GUARD.kicks) or 0
GUARD.lastBlock = GUARD.lastBlock or "-"
GUARD.log = log

local function syncGuard()
    GUARD.enabled = C.Bypass
    GUARD.antiKick = C.AntiKick
    GUARD.player = p
    GUARD.block = BLOCK
end

-- Точный список + эвристика по названиям античит-вызовов.
-- Важно: не блокируем "Bandit" и прочие квестовые имена (ban только как отдельный токен/с banremote/banplayer/permaban).
local function isBlockedString(s, block)
    if type(s) ~= "string" or #s == 0 or #s > 120 then return false end
    if block[s] then return true end
    local low = s:lower()
    if low:find("kick", 1, true) then return true end
    if low:find("detect", 1, true) then return true end
    if low:find("anticheat", 1, true) or low:find("exploit", 1, true) then return true end
    if low:find("speedhack", 1, true) or low:find("speedcheck", 1, true) or low:find("checkingspeed", 1, true) then return true end
    if low:find("report", 1, true) then return true end
    if low:find("flag", 1, true) and (low:find("player", 1, true) or low:find("account", 1, true)) then return true end
    if low:find("ban", 1, true) and (
        low == "ban"
        or low:find("remote", 1, true)
        or low:find("player", 1, true)
        or low:find("user", 1, true)
        or low:find("perm", 1, true)
        or low:find("__", 1, true)
    ) then return true end
    return false
end

local function blockedArgs(block, ...)
    block = block or BLOCK
    local n = select("#", ...)
    for i = 1, n do
        local v = select(i, ...)
        if type(v) == "string" then
            if isBlockedString(v, block) then return true, v end
        elseif type(v) == "table" then
            for k, x in pairs(v) do
                if type(x) == "string" and isBlockedString(x, block) then return true, x end
                if type(k) == "string" and isBlockedString(k, block) then return true, k end
            end
        end
    end
    return false
end

local HOOK_VER = 24
local function installNamecallGuard()
    -- Если хук уже этой версии — не оборачиваем повторно.
    -- Хук старой версии (v22/v23) оборачиваем один раз, чтобы применить новый блок-лист.
    if getgenv().GOSHA_HOOK_INSTALLED == true and tonumber(getgenv().GOSHA_HOOK_VER) == HOOK_VER then
        return true
    end
    local ok = pcall(function()
        local mt = getrawmetatable(game)
        if not mt or not mt.__namecall then error("no metatable") end
        local old = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local G = getgenv().GOSHA_GUARD
            if G then
                local m = getnamecallmethod()
                if G.enabled and (m == "InvokeServer" or m == "FireServer") then
                    local bad, what = blockedArgs(G.block, ...)
                    if bad then
                        G.kicks = (G.kicks or 0) + 1
                        G.lastBlock = tostring(what)
                        local k = G.kicks or 0
                        if G.log and (k <= 3 or k % 25 == 0) then
                            G.log("блок remote: " .. tostring(what) .. " #" .. tostring(k))
                        end
                        return
                    end
                elseif m == "Kick" and G.antiKick then
                    local target = ...
                    if self == G.player or target == G.player then
                        G.kicks = (G.kicks or 0) + 1
                        G.lastBlock = "Kick"
                        local k = G.kicks or 0
                        if G.log and (k <= 3 or k % 25 == 0) then
                            G.log("anti-kick #" .. tostring(k))
                        end
                        return
                    end
                end
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
    end)
    getgenv().GOSHA_HOOK_INSTALLED = ok
    if ok then getgenv().GOSHA_HOOK_VER = HOOK_VER end
    return ok
end

local function installKickHook()
    if not hookfunction then return end
    if getgenv().GOSHA_KICK_HOOKED == true and tonumber(getgenv().GOSHA_KICK_VER) == HOOK_VER then return end
    local ok = pcall(function()
        local old
        old = hookfunction(p.Kick, newcclosure(function(self, ...)
            local G = getgenv().GOSHA_GUARD
            if G and G.antiKick and self == G.player then
                G.kicks = (G.kicks or 0) + 1
                G.lastBlock = "Kick"
                local k = G.kicks or 0
                if G.log and (k <= 3 or k % 25 == 0) then
                    G.log("kick-hook #" .. tostring(k))
                end
                return
            end
            return old(self, ...)
        end))
    end)
    if ok then
        getgenv().GOSHA_KICK_HOOKED = true
        getgenv().GOSHA_KICK_VER = HOOK_VER
    end
end

local Anti = { hooked = false }
function Anti.hook()
    syncGuard()
    local a = installNamecallGuard()
    installKickHook()
    Anti.hooked = a and true or false
    return Anti.hooked
end

local function applyFFlags()
    if not setfflag then return end
    pcall(setfflag, "AbuseReportScreenshot", "False")
    pcall(setfflag, "AbuseReportScreenshotPercentage", "0")
    pcall(setfflag, "DebugSkyBox", "False")
end
applyFFlags()
Anti.hook()
log("bypass: " .. (Anti.hooked and "OK" or "FAIL"))
-- ===== БАЗА КВЕСТОВ =====
local function Q(a, b, m, q, n, mp, np)
    return { min = a, max = b, mob = m, quest = q, num = n, mobPos = mp, npcPos = np or mp }
end
local DB = {
[1] = {
 Q(1,9,"Bandit","BanditQuest1",1,CFrame.new(1044,16,1525),CFrame.new(1059,15,1550)),
 Q(10,14,"Monkey","JungleQuest",1,CFrame.new(-1538,37,203),CFrame.new(-1598,35,153)),
 Q(15,29,"Gorilla","JungleQuest",2,CFrame.new(-1230,6,-485),CFrame.new(-1598,35,153)),
 Q(30,39,"Pirate","BuggyQuest1",1,CFrame.new(-1190,5,3762),CFrame.new(-1141,4,3831)),
 Q(40,59,"Brute","BuggyQuest1",2,CFrame.new(-1414,12,4162),CFrame.new(-1141,4,3831)),
 Q(60,74,"Desert Bandit","DesertQuest",1,CFrame.new(960,7,4348),CFrame.new(894,5,4392)),
 Q(75,89,"Desert Officer","DesertQuest",2,CFrame.new(1537,7,4596),CFrame.new(894,5,4392)),
 Q(90,99,"Snow Bandit","SnowQuest",1,CFrame.new(1366,87,-1347),CFrame.new(1389,88,-1298)),
 Q(100,119,"Snowman","SnowQuest",2,CFrame.new(1120,115,-1411),CFrame.new(1389,88,-1298)),
 Q(120,149,"Chief Petty Officer","MarineQuest2",1,CFrame.new(-4953,21,4232),CFrame.new(-5035,28,4324)),
 Q(150,174,"Sky Bandit","SkyQuest",1,CFrame.new(-4946,312,4175),CFrame.new(-4841,717,-2623)),
 Q(175,189,"Prisoner","PrisonerQuest",1,CFrame.new(5379,2,413)),
 Q(190,209,"Dangerous Prisoner","PrisonerQuest",2,CFrame.new(5098,2,466)),
 Q(210,249,"Toga Warrior","ColosseumQuest",1,CFrame.new(-1475,8,-2918),CFrame.new(-1576,7,-2983)),
 Q(250,274,"Gladiator","ColosseumQuest",2,CFrame.new(-1415,8,-3150),CFrame.new(-1576,7,-2983)),
 Q(275,299,"Military Soldier","MagmaQuest",1,CFrame.new(-5451,12,8466),CFrame.new(-5316,12,8517)),
 Q(300,324,"Military Spy","MagmaQuest",2,CFrame.new(-5138,12,8519),CFrame.new(-5316,12,8517)),
 Q(325,374,"Fishman Warrior","FishmanQuest",1,CFrame.new(61072,19,1519),CFrame.new(61122,18,1568)),
 Q(375,399,"Fishman Commando","FishmanQuest",2,CFrame.new(61497,19,1526),CFrame.new(61122,18,1568)),
 Q(400,449,"God's Guard","SkyExp1Quest",1,CFrame.new(-4766,845,-1978),CFrame.new(-4721,845,-1954)),
 Q(450,474,"Shanda","SkyExp1Quest",2,CFrame.new(-7863,5545,-380)),
 Q(475,524,"Royal Squad","SkyExp2Quest",1,CFrame.new(-7903,5634,-1467),CFrame.new(-7902,5635,-1411)),
 Q(525,549,"Royal Soldier","SkyExp2Quest",2,CFrame.new(-7679,5584,-1406),CFrame.new(-7902,5635,-1411)),
 Q(550,624,"Galley Pirate","FountainQuest",1,CFrame.new(5267,42,3996),CFrame.new(5254,38,4049)),
 Q(625,699,"Galley Captain","FountainQuest",2,CFrame.new(5573,39,4107),CFrame.new(5254,38,4049))
},
[2] = {
 Q(700,724,"Raider","Area1Quest",1,CFrame.new(-472,73,1824),CFrame.new(-424,73,1836)),
 Q(725,774,"Mercenary","Area1Quest",2,CFrame.new(-413,73,1563),CFrame.new(-424,73,1836)),
 Q(775,799,"Swan Pirate","Area2Quest",1,CFrame.new(638,73,1527),CFrame.new(632,73,918)),
 Q(800,874,"Factory Staff","Area2Quest",2,CFrame.new(281,73,410),CFrame.new(632,73,918)),
 Q(875,899,"Marine Lieutenant","MarineQuest3",1,CFrame.new(-2496,73,-3280)),
 Q(900,949,"Marine Captain","MarineQuest3",2,CFrame.new(-2273,73,-3125)),
 Q(950,974,"Zombie","ZombieQuest",1,CFrame.new(-5454,49,-729)),
 Q(975,999,"Vampire","ZombieQuest",2,CFrame.new(-5635,112,-780)),
 Q(1000,1049,"Snow Trooper","SnowMountainQuest",1,CFrame.new(600,401,-5304)),
 Q(1050,1099,"Winter Warrior","SnowMountainQuest",2,CFrame.new(596,440,-5806)),
 Q(1100,1124,"Lab Subordinate","IceSideQuest",1,CFrame.new(-6095,16,-4832)),
 Q(1125,1174,"Horned Warrior","IceSideQuest",2,CFrame.new(-5988,16,-5280)),
 Q(1175,1199,"Magma Ninja","FireSideQuest",1,CFrame.new(-5376,16,-5247)),
 Q(1200,1249,"Lava Pirate","FireSideQuest",2,CFrame.new(-5102,16,-5427)),
 Q(1250,1274,"Ship Deckhand","ShipQuest1",1,CFrame.new(958,125,32849)),
 Q(1275,1299,"Ship Engineer","ShipQuest1",2,CFrame.new(1235,125,32895)),
 Q(1300,1324,"Ship Steward","ShipQuest2",1,CFrame.new(924,141,33184)),
 Q(1325,1349,"Ship Officer","ShipQuest2",2,CFrame.new(920,177,33385)),
 Q(1350,1374,"Arctic Warrior","FrostQuest",1,CFrame.new(5596,29,-6420)),
 Q(1375,1424,"Snow Lurker","FrostQuest",2,CFrame.new(5874,29,-6585)),
 Q(1425,1449,"Sea Soldier","ForgottenQuest",1,CFrame.new(-3004,236,-10089)),
 Q(1450,1499,"Water Fighter","ForgottenQuest",2,CFrame.new(-2864,236,-10186))
},
[3] = {
 Q(1500,1524,"Pirate Millionaire","PiratePortQuest",1,CFrame.new(-241,44,5632)),
 Q(1525,1574,"Pistol Billionaire","PiratePortQuest",2,CFrame.new(-444,44,5595)),
 Q(1575,1599,"Dragon Crew Warrior","AmazonQuest",1,CFrame.new(5766,52,-1159)),
 Q(1600,1624,"Dragon Crew Archer","AmazonQuest",2,CFrame.new(6076,52,-1035)),
 Q(1625,1649,"Female Islander","AmazonQuest2",1,CFrame.new(5401,602,706)),
 Q(1650,1699,"Giant Islander","AmazonQuest2",2,CFrame.new(5691,602,785)),
 Q(1700,1724,"Marine Commodore","MarineTreeIsland",1,CFrame.new(2119,29,-6784)),
 Q(1725,1774,"Marine Rear Admiral","MarineTreeIsland",2,CFrame.new(2365,29,-6663)),
 Q(1775,1799,"Mythological Pirate","DeepForestIsland",1,CFrame.new(-13303,332,-7570)),
 Q(1800,1824,"Jungle Pirate","DeepForestIsland2",1,CFrame.new(-12620,390,-9840)),
 Q(1825,1849,"Musketeer Pirate","DeepForestIsland3",1,CFrame.new(-13450,332,-7580)),
 Q(1850,1899,"Reborn Skeleton","HauntedQuest1",1,CFrame.new(-9426,142,5510)),
 Q(1900,1924,"Living Zombie","HauntedQuest1",2,CFrame.new(-9606,142,5584)),
 Q(1925,1974,"Demonic Soul","HauntedQuest2",1,CFrame.new(-9457,172,6020)),
 Q(1975,1999,"Posessed Mummy","HauntedQuest2",2,CFrame.new(-9613,172,6136)),
 Q(2000,2024,"Peanut Scout","IceCreamLandQuest",1,CFrame.new(-659,38,-12412)),
 Q(2025,2049,"Peanut President","IceCreamLandQuest",2,CFrame.new(-865,38,-12532)),
 Q(2050,2074,"Ice Cream Chef","IceCreamLandQuest2",1,CFrame.new(-762,66,-10906)),
 Q(2075,2099,"Ice Cream Commander","IceCreamLandQuest2",2,CFrame.new(-978,66,-11028)),
 Q(2100,2124,"Cookie Crafter","CakeQuest1",1,CFrame.new(-1968,38,-11975)),
 Q(2125,2149,"Cake Guard","CakeQuest1",2,CFrame.new(-2132,38,-12089)),
 Q(2150,2199,"Baking Staff","CakeQuest2",1,CFrame.new(-1871,38,-12785)),
 Q(2200,2224,"Head Baker","CakeQuest2",2,CFrame.new(-2038,38,-12905)),
 Q(2225,2249,"Cocoa Warrior","ChocQuest1",1,CFrame.new(286,23,-12141)),
 Q(2250,2274,"Chocolate Bar Battler","ChocQuest1",2,CFrame.new(120,23,-12258)),
 Q(2275,2299,"Sweet Thief","ChocQuest2",1,CFrame.new(205,23,-12718)),
 Q(2300,2324,"Candy Rebel","ChocQuest2",2,CFrame.new(40,23,-12837)),
 Q(2325,2349,"Candy Pirate","CandyQuest1",1,CFrame.new(-1093,14,-14389)),
 Q(2350,2374,"Snow Demon","CandyQuest1",2,CFrame.new(-1260,14,-14508)),
 Q(2375,2399,"Isle Outlaw","TikiQuest1",1,CFrame.new(-16490,56,995)),
 Q(2400,2424,"Island Boy","TikiQuest1",2,CFrame.new(-16655,56,1114)),
 Q(2425,2449,"Sun-kissed Warrior","TikiQuest2",1,CFrame.new(-16483,56,-117)),
 Q(2450,9999,"Isle Champion","TikiQuest2",2,CFrame.new(-16650,56,-236))
}}

local function entry()
    local d = DB[sea()] or DB[1]
    local l = lvl()
    for _, e in ipairs(d) do
        if l >= e.min and l <= e.max then return e end
    end
    return d[#d]
end

local BOSS = {
    "Gorilla King","Bobby","Yeti","Smoke Admiral","Axe Hand","Warden",
    "Magma Admiral","Fishman Lord","Diamond","Jeremy","Fajita","Cursed Captain",
    "Greybeard","Sea King","Cake Prince","Don Swan","Kitsune","Dough King",
    "Rip Indra","Order","Longma","Soul Reaper"
}
local BOSS_SET = {}
for _, b in ipairs(BOSS) do BOSS_SET[b] = true end
local function isBoss(n) return BOSS_SET[n] == true end

local function normName(s)
    return (tostring(s):lower():gsub("[^%w]", ""))
end

local function matchName(n, t)
    local a, b = normName(n), normName(t)
    if a == "" or b == "" then return false end
    if a == b then return true end
    return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
end

local function black(n)
    if C.BL == "" then return false end
    local low = tostring(n):lower()
    for s in string.gmatch(C.BL, "[^,]+") do
        local t = s:gsub("^%s*(.-)%s*$", "%1")
        if t ~= "" and low:find(t:lower(), 1, true) then return true end
    end
    return false
end

local function enemies()
    local f = workspace:FindFirstChild("Enemies")
    local o = {}
    if not f then return o end
    local function walk(container)
        for _, m in ipairs(container:GetChildren()) do
            if m:IsA("Model") then
                local h = m:FindFirstChildOfClass("Humanoid")
                if h then
                    if h.Health > 0 then
                        local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("HumanoidRootPart", true)
                        if r and r:IsA("BasePart") then o[#o + 1] = m end
                    end
                else
                    walk(m)
                end
            elseif m:IsA("Folder") then
                walk(m)
            end
        end
    end
    walk(f)
    return o
end

local function validMob(m)
    if not m or not m.Parent then return false end
    if black(m.Name) then return false end
    local h = m:FindFirstChildOfClass("Humanoid")
    if not h or h.Health <= 0 then return false end
    return (m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("HumanoidRootPart", true)) ~= nil
end

-- ===== КЭШ СКАНОВ =====
local Cache = {}
local function cached(key, ttl, fn, force)
    local now = tick()
    local c = Cache[key]
    if force or not c or now - c.t >= ttl then
        local ok, v = pcall(fn)
        c = { t = now, v = (ok and v) or {} }
        Cache[key] = c
    end
    return c.v
end

local function pickPart(obj, hints)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    hints = hints or { "Handle", "Fruit", "Berry", "Hitbox", "Main" }
    for _, h in ipairs(hints) do
        local d = obj:FindFirstChild(h)
        if d and d:IsA("BasePart") then return d end
    end
    if obj:IsA("Model") and obj.PrimaryPart then return obj.PrimaryPart end
    for _, h in ipairs(hints) do
        local d = obj:FindFirstChild(h, true)
        if d and d:IsA("BasePart") then return d end
    end
    return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function scanChests()
    local o, seen = {}, {}
    local function add(v)
        if not v or seen[v] or not v.Parent then return end
        if not (v:IsA("Model") or v:IsA("BasePart")) then return end
        local low = v.Name:lower()
        if not low:find("chest", 1, true) then return end
        if low == "chests" or low == "chestfolder" or low == "chestspawner" then return end
        local pt = pickPart(v, { "Chest", "Handle", "Hitbox", "Main" })
        if pt then
            seen[v] = true
            o[#o + 1] = { obj = v, part = pt, name = v.Name }
        end
    end
    for _, v in ipairs(workspace:GetChildren()) do add(v) end
    for _, v in ipairs(workspace:GetChildren()) do
        if v:IsA("Folder") or v:IsA("Model") then
            local low = v.Name:lower()
            if low == "chests" or low == "chestfolder" or low == "chestspawner" then
                for _, c in ipairs(v:GetChildren()) do add(c) end
            end
        end
    end
    return o
end
local function chests(force) return cached("chests", 1.0, scanChests, force) end

local function hasAny(s, list)
    for _, w in ipairs(list) do if s:find(w, 1, true) then return true end end
    return false
end

local function scanFruits()
    local o, seen = {}, {}
    local function addFruit(v)
        if not v or seen[v] or not v.Parent then return end
        local ch = p.Character
        if ch and v:IsDescendantOf(ch) then return end
        if v:IsA("Model") then
            if v:FindFirstChildOfClass("Humanoid") then return end
            local pt = pickPart(v, { "Handle", "Fruit", "Hitbox", "Main" })
            if pt then
                seen[v] = true
                o[#o + 1] = { obj = v, part = pt, name = v.Name }
            end
        elseif v:IsA("BasePart") then
            local par = v.Parent
            if par and seen[par] then return end
            local low = v.Name:lower()
            if low:find("spawn", 1, true) or low == "base" or low == "pad" or low == "part" then return end
            seen[v] = true
            o[#o + 1] = { obj = v, part = v, name = v.Name }
        end
    end
    local function walk(v, depth)
        if not v or seen[v] then return end
        if v:IsA("Model") then
            if v:FindFirstChildOfClass("Humanoid") then return end
            local low = v.Name:lower()
            if low:find("spawn", 1, true) or low == "base" or low == "pad" then return end
            local pt = pickPart(v, { "Handle", "Fruit", "Hitbox", "Main" })
            if pt then
                addFruit(v)
                return
            end
            if depth < 3 then
                for _, c in ipairs(v:GetChildren()) do walk(c, depth + 1) end
            end
        elseif v:IsA("BasePart") then
            addFruit(v)
        elseif v:IsA("Folder") and depth < 3 then
            for _, c in ipairs(v:GetChildren()) do walk(c, depth + 1) end
        end
    end
    local CONTAINER_BAD = {
        "spawn","shop","npc","island","tree","bush","icon","gui","sign","quest",
        "stall","basket","decal","label","seed","effect","particle"
    }
    local containers, inContainer = {}, {}
    for _, v in ipairs(workspace:GetChildren()) do
        if (v:IsA("Model") or v:IsA("Folder")) then
            local low = v.Name:lower()
            if low:find("fruit", 1, true) and not hasAny(low, CONTAINER_BAD) then
                containers[#containers + 1] = v
                inContainer[v] = true
            end
        end
    end
    if #containers == 0 then
        -- Fruits может лежать глубже (например, в workspace.Map.Fruits)
        for _, v in ipairs(workspace:GetChildren()) do
            if v:IsA("Folder") or v:IsA("Model") then
                local ok, found = pcall(function() return v:FindFirstChild("Fruits", true) end)
                if ok and found then
                    containers[#containers + 1] = found
                    inContainer[found] = true
                    break
                end
            end
        end
    end
    for _, c in ipairs(containers) do
        if c:IsA("Model") or c:IsA("Folder") then
            for _, v in ipairs(c:GetChildren()) do walk(v, 0) end
        end
    end
    -- Фрукт может лежать и вне папки Fruits (на земле/в инвентаре мира)
    for _, v in ipairs(workspace:GetChildren()) do
        if not inContainer[v] and (v:IsA("Model") or v:IsA("BasePart")) then
            local low = v.Name:lower()
            if low:find("fruit", 1, true) and not hasAny(low, CONTAINER_BAD) then
                walk(v, 1)
            end
        end
    end
    return o
end
local function fruits(force) return cached("fruits", 1.2, scanFruits, force) end

local BERRY_NAMES = {
    "Green Toad Berry","White Cloud Berry","Blue Icicle Berry","Purple Jelly Berry",
    "Pink Pig Berry","Orange Berry","Yellow Star Berry","Red Cherry Berry"
}
local BERRY_NORM = {}
for _, b in ipairs(BERRY_NAMES) do BERRY_NORM[normName(b)] = true end
local BERRY_BAD = {
    "bush","tree","leaf","leaves","plant","seed","icon","decal","sign","shop","npc",
    "quest","basket","crate","stall","bag","label","spawn","glow","effect","particle","island","berrybeard"
}
-- Для родителей ягод нельзя резать природные названия (дерево/куст/остров):
-- ягоды часто лежат именно внутри таких моделей.
local BERRY_BAD_ANCESTOR = {
    "seed","icon","decal","sign","shop","npc","quest","basket","stall","bag",
    "label","spawn","gui","effect","particle","berrybeard"
}
local function isBerryName(name)
    local low = tostring(name):lower()
    if not low:find("berry", 1, true) then return false end
    if hasAny(low, BERRY_BAD) then return false end
    local n = normName(name)
    if BERRY_NORM[n] then return true end
    for key in pairs(BERRY_NORM) do
        if n:find(key, 1, true) then return true end
    end
    return #n >= 5 and #n <= 40
end
local function scanBerries()
    local o, seen = {}, {}
    local function badAncestor(v)
        local par = v.Parent
        for _ = 1, 4 do
            if not par or par == workspace then break end
            local n = par.Name:lower()
            if n ~= "berries" and n ~= "berry" and n ~= "fruits" and hasAny(n, BERRY_BAD_ANCESTOR) then return true end
            par = par.Parent
        end
        return false
    end
    for _, v in ipairs(workspace:GetDescendants()) do
        local chr = p.Character
        if (v:IsA("Model") or v:IsA("BasePart")) and not (chr and v:IsDescendantOf(chr)) then
            local low = v.Name:lower()
            if low:find("berry", 1, true) and isBerryName(v.Name) then
                local par = v.Parent
                local specific = BERRY_NORM[normName(v.Name)] == true
                if not (par and seen[par]) and (specific or not badAncestor(v)) then
                    local pt = pickPart(v, { "Handle", "Berry", "Fruit", "Hitbox" })
                    if pt then
                        seen[v] = true
                        o[#o + 1] = { obj = v, part = pt, name = v.Name }
                    end
                end
            end
        end
    end
    return o
end
local function berries(force) return cached("berries", 1.5, scanBerries, force) end

local function isGiftName(n)
    local low = n:lower()
    return low:find("gift", 1, true) ~= nil or low:find("present", 1, true) ~= nil
end
local function scanGifts()
    local o, seen = {}, {}
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("Model") and isGiftName(v.Name) then
            if v:FindFirstChildOfClass("Humanoid") then continue end
            local pt = pickPart(v, { "Handle", "Gift", "Present", "Hitbox" })
            if pt then
                seen[v] = true
                o[#o + 1] = { obj = v, part = pt, name = v.Name }
            end
        elseif v:IsA("BasePart") and isGiftName(v.Name) then
            local par = v.Parent
            if not (par and seen[par]) and not (par and par:IsA("Model") and isGiftName(par.Name)) then
                local low = v.Name:lower()
                if not hasAny(low, { "spawn", "pad", "base", "part", "icon" }) then
                    seen[v] = true
                    o[#o + 1] = { obj = v, part = v, name = v.Name }
                end
            end
        end
    end
    return o
end
local function gifts(force) return cached("gifts", 1.2, scanGifts, force) end

-- ===== REMOTES =====
local function getCommF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_") or nil
end
local function invoke(...)
    local c = getCommF()
    if not c then return end
    local a = { ... }
    local ok, res = pcall(function() return c:InvokeServer(unpack(a)) end)
    if ok then return res end
end
-- ===== ВЫБОР ЦЕЛЕЙ =====
local stopWarned = false
local function farmAllowed()
    if C.StopLvl > 0 and lvl() >= C.StopLvl then
        if not stopWarned then
            stopWarned = true
            log("StopLvl достигнут: " .. tostring(C.StopLvl))
            pcall(notify, "Фарм", "Достигнут StopLvl " .. tostring(C.StopLvl), 5)
        end
        return false
    end
    stopWarned = false
    return true
end

-- Farm/Air -> квестовый моб (плюс мобы в зоне квеста, если имя не совпало);
-- Aura -> все в радиусе ауры/магнита; Boss -> боссы в приоритете.
local function targetList()
    local h = hrp()
    if not h then return {} end
    local farmWanted = (S.Farm or S.Air) and farmAllowed()
    local e = entry()
    local manual = C.Target ~= "Auto"
    local questMob = manual and C.Target or e.mob
    local wantAll = S.Aura
    local wantBoss = S.Boss
    local hpos = h.Position
    local mobPos = e.mobPos.Position
    local auraLim = C.AuraR
    local out = {}
    for _, m in ipairs(enemies()) do
        if validMob(m) then
            local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("HumanoidRootPart", true)
            if r and r:IsA("BasePart") then
                local boss = isBoss(m.Name)
                local pos = r.Position
                local d = (pos - hpos).Magnitude
                local isFarm = false
                if farmWanted then
                    if matchName(m.Name, questMob) then
                        isFarm = true
                    elseif not manual and not boss then
                        if (pos - mobPos).Magnitude <= 165 then
                            isFarm = true
                        elseif C.AnyMob and d <= C.Radius then
                            isFarm = true
                        end
                    elseif C.AnyMob and d <= C.Radius and not boss then
                        isFarm = true
                    end
                end
                local isBossT = wantBoss and boss
                local isAuraT = wantAll and d <= auraLim
                if isFarm or isBossT or isAuraT then
                    out[#out + 1] = {
                        m = m, r = r, d = d, boss = boss,
                        farm = isFarm, aura = isAuraT and not isFarm and not isBossT
                    }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if wantBoss and a.boss ~= b.boss then return a.boss end
        if a.farm ~= b.farm then return a.farm end
        return a.d < b.d
    end)
    return out
end

-- ===== TP + ПРИОРИТЕТЫ НАВИГАЦИИ =====
local PRIO = { chest = 3, berry = 4, farm = 5, boss = 5, gift = 6, combat = 7, manual = 10 }
local tpGoal, tpUntil, tpRetry = nil, 0, 0
local nav = { owner = nil, untilT = 0, priority = 0 }

local function navAllowed(owner, priority, now)
    if not owner then return true end
    if now < nav.untilT and nav.owner ~= owner and (nav.priority or 0) >= priority then
        return false
    end
    return true
end

local function tp(cf, force, owner, lockTime, priority)
    if not cf then return false end
    local h = hrp()
    if not h then return false end
    local now = tick()
    priority = priority or PRIO.farm
    if owner and not navAllowed(owner, priority, now) then return false end
    if owner then
        nav.owner, nav.untilT, nav.priority = owner, now + (lockTime or 0.4), priority
    end

    local goal = cf
    local dist = (goal.Position - h.Position).Magnitude
    if dist > 300 or force then
        local n = math.clamp(math.ceil(dist / 350), 1, 6)
        local from = h.Position
        for i = 1, n do
            if not alive() then return false end
            local hh = hrp()
            if not hh then return false end
            local pos = from:Lerp(goal.Position, i / n)
            hh.AssemblyLinearVelocity = Vector3.zero
            hh.CFrame = CFrame.new(pos)
            if C.ServerTP and i == n then pcall(invoke, "Teleport", CFrame.new(pos)) end
            task.wait(0.04)
        end
    else
        h.AssemblyLinearVelocity = Vector3.zero
        h.CFrame = goal
        if C.ServerTP then pcall(invoke, "Teleport", goal) end
    end
    if C.AntiRubber then
        tpGoal, tpUntil = goal, tick() + 0.9
    end
    return true
end

-- Anti-rubberband: держит позицию после TP. Не мешает полёту.
conn(RunService.Stepped, function()
    if not alive() or not C.AntiRubber or not tpGoal then return end
    if S.Fly then tpGoal = nil return end
    if tick() > tpUntil then tpGoal = nil return end
    local h = hrp()
    if not h then return end
    if (h.Position - tpGoal.Position).Magnitude > 8 then
        h.AssemblyLinearVelocity = Vector3.zero
        h.CFrame = tpGoal
        if C.ServerTP and tick() - tpRetry > 0.25 then
            tpRetry = tick()
            pcall(invoke, "Teleport", tpGoal)
        end
    end
end)

-- ===== ОРУЖИЕ =====
local PREF = {
    Fruit = { "fruit" },
    Sword = {
        "sword","blade","cutlass","katana","saber","trident","staff","axe",
        "hammer","anchor","mace","scythe","whip","spear","dagger","knife",
        "bisento","kabucha","rengoku","shisui","yoru","tushita","cursed",
        "buddy","dark blade","soul cane","shark saw","jitte","pole"
    },
    Gun = { "gun", "pistol", "rifle", "bazooka", "cannon", "slingshot", "blaster", "launcher" },
    Melee = {
        "combat", "superhuman", "sharkman", "death step", "dark step",
        "electric claw", "dragon talon", "black leg", "godhuman", "sanguine art"
    }
}

local UTILITY = {
    binoculars = true, guitar = true, lantern = true, flashlight = true, camera = true,
    spyglass = true, telescope = true, fishingrod = true, map = true, compass = true,
    glider = true, balloon = true, horn = true, flute = true, drum = true
}

local function toolText(t)
    return (t.Name .. " " .. tostring(t.ToolTip or "")):lower()
end

local function toolKind(t)
    if not t then return "Other" end
    if UTILITY[normName(t.Name)] then return "Other" end
    local n = toolText(t)
    if n:find("fruit", 1, true) then return "Fruit" end
    for _, mode in ipairs({ "Sword", "Melee", "Gun" }) do
        for _, k in ipairs(PREF[mode]) do
            if n:find(k, 1, true) then return mode end
        end
    end
    return "Other"
end

local function scoreTool(t, mode)
    local kind = toolKind(t)
    if UTILITY[normName(t.Name)] then return -1 end
    if mode and mode ~= "Auto" then
        if kind ~= mode then return -1 end
        local s = 100
        local n = toolText(t)
        if n:find("mythical", 1, true) then s = s + 60
        elseif n:find("legendary", 1, true) then s = s + 45
        elseif n:find("rare", 1, true) then s = s + 25 end
        return s
    end
    local s
    if kind == "Sword" then s = 48
    elseif kind == "Melee" then s = 44
    elseif kind == "Fruit" then s = 38
    elseif kind == "Gun" then s = 28
    else s = 1 end
    if kind ~= "Other" then
        local n = toolText(t)
        if n:find("mythical", 1, true) then s = s + 60
        elseif n:find("legendary", 1, true) then s = s + 45
        elseif n:find("rare", 1, true) then s = s + 25 end
    end
    return s
end

local function allTools()
    local out, seen = {}, {}
    local function addFrom(c)
        if not c then return end
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and not seen[t] then
                seen[t] = true
                out[#out + 1] = t
            end
        end
    end
    addFrom(p:FindFirstChild("Backpack"))
    addFrom(p.Character)
    return out
end

local function bestTool()
    local list = allTools()
    local best, bs = nil, -1
    for _, t in ipairs(list) do
        local s = scoreTool(t, C.Weapon)
        if s > bs then best, bs = t, s end
    end
    if not best or bs < 0 then
        best, bs = nil, -1
        for _, t in ipairs(list) do
            local s = scoreTool(t, "Auto")
            if s > bs then best, bs = t, s end
        end
    end
    if not best or bs < 0 then
        best, bs = nil, -1
        for _, t in ipairs(list) do
            if not UTILITY[normName(t.Name)] then best, bs = t, 0 break end
        end
    end
    return best, bs
end

local equipT = 0
local function ensureEquip(force)
    if not force and tick() - equipT < 1.2 then return end
    equipT = tick()
    local ch = p.Character
    if not ch then return end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local best, sc = bestTool()
    if not best or sc < 0 then return end
    local cur = ch:FindFirstChildOfClass("Tool")
    if cur == best and not force then return end
    pcall(function() hum:EquipTool(best) end)
end

local function pressKey(k)
    pcall(function()
        VIM:SendKeyEvent(true, k, false, game)
        task.wait(0.02)
        VIM:SendKeyEvent(false, k, false, game)
    end)
end

local function aimAt(pos)
    local h = hrp()
    if not h or not pos then return end
    local flat = Vector3.new(pos.X, h.Position.Y, pos.Z)
    if (flat - h.Position).Magnitude > 0.1 then
        pcall(function() h.CFrame = CFrame.lookAt(h.Position, flat) end)
    end
    if C.Aim and not S.Fly then
        local cam = workspace.CurrentCamera
        if cam then
            local from = cam.CFrame.Position
            if (pos - from).Magnitude > 1 then
                pcall(function() cam.CFrame = CFrame.lookAt(from, pos) end)
            end
        end
    end
end

-- Остановить пешее автодвижение (Humanoid:MoveTo), не трогая ручное управление.
local function stopWalk()
    local ch = p.Character
    local h = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if h and hum then pcall(function() hum:MoveTo(h.Position) end) end
end

local function clickAt(pos)
    local cam = workspace.CurrentCamera
    local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
    local x, y = vp.X / 2, vp.Y / 2
    if cam and pos then
        local ok, sp = pcall(function() return cam:WorldToViewportPoint(pos) end)
        if ok and sp and sp.Z > 0 then
            x = math.clamp(sp.X, 1, math.max(1, vp.X - 1))
            y = math.clamp(sp.Y, 1, math.max(1, vp.Y - 1))
        end
    end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton1(Vector2.new(x, y))
    end)
end

-- Атака v3: ОДИН Activate() за удар (без второго VU-клика, который сбрасывал
-- анимацию/удар), с доворотом персонажа и камеры. waitFrame — дать кадру
-- отрисоваться, чтобы направление удара (камера/mouse.Hit) успело обновиться.
local function attack(pos, waitFrame)
    local ch = p.Character
    if not ch then return false end
    local t = ch:FindFirstChildOfClass("Tool")
    if not t then
        ensureEquip(true)
        t = ch:FindFirstChildOfClass("Tool")
        if not t then return false end
    end
    if pos then aimAt(pos) end
    if waitFrame and pos then
        pcall(function() RunService.RenderStepped:Wait() end)
    end
    local cd = t:FindFirstChild("Cooldown")
    if cd and cd:IsA("NumberValue") then pcall(function() cd.Value = 0 end) end
    local ok = pcall(function() t:Activate() end)
    return ok
end

-- Реальные скиллы Blox Fruits — это клавиши Z/X/C у надетого инструмента.
-- LegacySkills — дополнительно дёрнуть RemoteFunction/RemoteEvent, если они есть у инструмента.
local function useSkills(pos)
    if pos then aimAt(pos) end
    pressKey(Enum.KeyCode.Z)
    pressKey(Enum.KeyCode.X)
    pressKey(Enum.KeyCode.C)
    if not C.LegacySkills then return end
    local ch = p.Character
    if not ch then return end
    local t = ch:FindFirstChildOfClass("Tool")
    if not t then return end
    local aim = CFrame.new(pos or (hrp() and hrp().Position) or Vector3.new())
    local rf = t:FindFirstChild("RemoteFunction")
    if rf then
        for _, k in ipairs({ "Z", "X", "C" }) do
            pcall(function() rf:InvokeServer(k, aim) end)
        end
    end
    local re = t:FindFirstChild("RemoteEvent")
    if re then
        for _, k in ipairs({ "Z", "X", "C" }) do
            pcall(function() re:FireServer(k, aim) end)
        end
    end
end

-- ===== GUARD =====
local function guard(name, fn)
    task.spawn(function()
        while alive() do
            local ok, err = pcall(fn)
            if ok then break end
            log("err " .. name .. ": " .. tostring(err))
            if C.Debug then pcall(notify, "Ошибка: " .. name, tostring(err), 6) end
            task.wait(1.5)
        end
    end)
end

local function hasQuest(name, num)
    local f = questsFolder()
    if not f then return false end
    local base = tostring(name):lower()
    local full = (base .. tostring(num or "")):lower()
    local ok, children = pcall(function() return f:GetChildren() end)
    if not ok then return false end
    for _, c in ipairs(children) do
        local cn = c.Name:lower()
        if cn == base or cn == full or cn == (base .. "_" .. tostring(num or "")) then
            return true
        end
    end
    return false
end

-- Авто-квест: берём новый квест, если его нет; при смене тира уровня
-- один раз перезапускаем StartQuest, даже если в Quests висит старый квест
-- с тем же именем NPC (JungleQuest #1 -> #2).
-- Важно: если Quests не читается (нестандартный PlayerData), НЕ спамим
-- StartQuest каждые 1.5с — иначе прогресс квеста постоянно сбрасывается.
local questState = { key = nil, lastTry = 0, lastMsg = nil, ack = false, pending = false }
local function ensureQuest(e)
    if not e then return end
    local now = tick()
    local key = tostring(e.quest) .. "#" .. tostring(e.num)
    if questState.key ~= key then
        -- смена тира: один раз принудительно берём новый квест, даже если
        -- в Quests висит старый с тем же именем NPC (JungleQuest #1 -> #2)
        questState.pending = questState.key ~= nil
        questState.key = key
        questState.lastTry = 0
        questState.ack = false
    end
    local active = hasQuest(e.quest, e.num)
    if active and not questState.pending then
        questState.ack = false
        return
    end
    local hasFolder = questsFolder() ~= nil
    local delay = questState.ack and (hasFolder and 6 or 20) or (hasFolder and 2.5 or 8)
    if now - questState.lastTry < delay then return end
    questState.lastTry = now
    if not getCommF() then
        if questState.lastMsg ~= "noCommF" then
            questState.lastMsg = "noCommF"
            log("StartQuest: нет CommF_")
        end
        return
    end
    local res = invoke("StartQuest", e.quest, e.num)
    if res ~= nil then questState.pending = false end
    questState.ack = res ~= nil
    local s = tostring(res)
    if s ~= questState.lastMsg then
        questState.lastMsg = s
        log("StartQuest " .. key .. " -> " .. s)
    end
end

-- ===== БОЙ / АТАКА =====
local hakiOn = false
local combatFleeUntil = 0
local combatBusyUntil = 0
local giftBusy = false
local function hasBuso()
    local ch = p.Character
    if not ch then return false end
    for _, n in ipairs({ "HasBuso", "Buso" }) do
        local v = ch:FindFirstChild(n)
        if v then
            if v:IsA("BoolValue") then
                if v.Value then return true end
            else
                return true
            end
        end
    end
    local ok, attr = pcall(function() return ch:GetAttribute("HasBuso") end)
    return ok and attr == true
end

local function equippedKind()
    local ch = p.Character
    local t = ch and ch:FindFirstChildOfClass("Tool")
    return t and toolKind(t) or "Other"
end

-- Реальные (консервативные) дистанции удара: лучше стоять ближе и попадать,
-- чем махать с 7-10 st и промахиваться из-за лага сервера/хитбокса.
local function attackRange(kind)
    if kind == "Gun" then return 60 elseif kind == "Fruit" then return 30
    elseif kind == "Sword" then return 9 elseif kind == "Melee" then return 7 end
    return 7
end

local function orbitDistance(kind)
    if kind == "Gun" then return 24 elseif kind == "Fruit" then return 11 end
    return math.clamp(C.KeepDist, 2.5, 6)
end

local function fireProximity(obj, part)
    if not fireproximityprompt then return end
    local pr = obj and obj:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not pr and part then pr = part:FindFirstChildWhichIsA("ProximityPrompt", true) end
    if pr then pcall(function() fireproximityprompt(pr) end) end
end

guard("combat", function()
    local lastSkill, lastAtk, lastBuso, lastEngageTp = 0, 0, 0, 0
    local orbitDir, orbitFlipT = 1, 0
    local lastHp = nil
    local atkIdx = 0
    local fleeReady = 0
    local stabilizeUntil = 0
    local evadeUntil = 0
    local walking, lastWalk = false, 0
    while alive() do
        task.wait(C.Delay)
        local now = tick()
        if S.Haki then
            if not hakiOn then
                hakiOn = true
                pcall(invoke, "Ken", true)
            end
            if now - lastBuso > 4 then
                lastBuso = now
                if not hasBuso() then pcall(invoke, "Buso") end
            end
        else
            hakiOn = false
        end

        local farmWanted = (S.Farm or S.Air) and farmAllowed()
        local active = farmWanted or S.Aura or S.Boss
        if not active then
            if walking then walking = false; stopWalk() end
            lastHp, combatFleeUntil, combatBusyUntil = nil, 0, 0
            stabilizeUntil = 0
            if S.Click and now - lastAtk >= C.AtkCd then
                lastAtk = now
                attack(nil)
            end
            continue
        end

        local h = hrp()
        local ch = p.Character
        local human = ch and ch:FindFirstChildOfClass("Humanoid")
        if not h or not human or human.Health <= 0 then
            lastHp = nil
            continue
        end
        if giftBusy then continue end

        -- анти-стан / анти-рэгдолл
        if C.Combat then
            pcall(function()
                local st = human:GetState()
                if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown
                    or st == Enum.HumanoidStateType.PlatformStanding or st == Enum.HumanoidStateType.Physics then
                    human.PlatformStand = false
                    human:ChangeState(Enum.HumanoidStateType.Running)
                end
            end)
        end

        ensureEquip()
        local kind = equippedKind()
        local atkR = attackRange(kind)
        local orbitR = orbitDistance(kind)

        local list = targetList()
        local usable = {}
        for _, t in ipairs(list) do
            if t.r and t.r.Parent then
                if (not t.aura) or t.d <= C.AuraR then
                    usable[#usable + 1] = t
                end
            end
        end
        if #usable == 0 then
            if walking then walking = false; stopWalk() end
            lastHp = human.Health
            combatBusyUntil = 0
            stabilizeUntil = 0
            continue
        end
        -- пока идёт бой, сборщики (сундуки/ягоды/мув-луп) не должны утаскивать
        -- персонажа с позиции удара
        combatBusyUntil = tick() + 0.5

        local target = usable[1]
        local tpos = target.r.Position
        local hpos = h.Position
        local dist = (tpos - hpos).Magnitude

        local flying = S.Fly

        -- получили урон -> шаг в сторону + прыжок (в полёте не трогаем CFrame)
        if not flying and C.Dodge and lastHp and human.Health < lastHp - 0.5 then
            local away = Vector3.new(hpos.X - tpos.X, 0, hpos.Z - tpos.Z)
            if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
            local side = Vector3.new(-away.Unit.Z, 0, away.Unit.X) * orbitDir
            local dp = hpos + side * 10 + away.Unit * 3
            dp = Vector3.new(dp.X, hpos.Y + 2.5, dp.Z)
            if walking then walking = false; stopWalk() end
            tpGoal = nil
            evadeUntil = now + 0.35
            pcall(function()
                h.AssemblyLinearVelocity = Vector3.zero
                h.CFrame = CFrame.lookAt(dp, Vector3.new(tpos.X, dp.Y, tpos.Z))
                human:ChangeState(Enum.HumanoidStateType.Jumping)
                h.AssemblyLinearVelocity = side * 18 + Vector3.new(0, 22, 0)
            end)
            hpos = h.Position
            dist = (tpos - hpos).Magnitude
        end
        lastHp = human.Health

        -- мало HP -> короткий отход вверх, потом снова в бой
        local hpFrac = human.Health / math.max(human.MaxHealth, 1)
        if not flying and C.Dodge and hpFrac < 0.32 and now > combatFleeUntil and now > fleeReady then
            combatFleeUntil = now + 1.3
            fleeReady = now + 4.5
            if walking then walking = false; stopWalk() end
            tpGoal = nil
            pcall(function()
                h.AssemblyLinearVelocity = Vector3.zero
                h.CFrame = CFrame.new(Vector3.new(hpos.X, hpos.Y + 38, hpos.Z))
            end)
            log("HP " .. math.floor(hpFrac * 100) .. "% — отход")
            continue
        end
        if now < combatFleeUntil then
            tpGoal = nil
            if not flying then
                local hover = Vector3.new(hpos.X, tpos.Y + C.AirH + 28, hpos.Z)
                pcall(function() h.CFrame = CFrame.lookAt(hpos:Lerp(hover, 0.25), tpos) end)
            end
            continue
        end

        -- Для ближнего боя в воздухе опускаемся ниже: на высоте 10+ st
        -- хитбокс Melee/Sword физически не достаёт до моба.
        local airY = 0
        if S.Air then
            if kind == "Gun" or kind == "Fruit" then airY = C.AirH else airY = 3 end
        end
        local dx, dz = tpos.X - hpos.X, tpos.Z - hpos.Z
        local flatDist = math.sqrt(dx * dx + dz * dz)
        local approach = orbitR + 1.2

        if flying or now < evadeUntil then
            if walking then walking = false; stopWalk() end
            aimAt(tpos)
        else
            if flatDist > approach then
                -- Подходим к НАСТОЯЩЕЙ позиции моба (серверной), а не двигаем моба.
                if C.Bring and now - lastEngageTp > 0.1 then
                    lastEngageTp = now
                    local dir = Vector3.new(hpos.X - tpos.X, 0, hpos.Z - tpos.Z)
                    if dir.Magnitude < 0.5 then dir = Vector3.new(0, 0, 1) end
                    dir = dir.Unit
                    local dest = Vector3.new(tpos.X + dir.X * orbitR, tpos.Y + airY, tpos.Z + dir.Z * orbitR)
                    local faceY = tpos.Y + airY
                    tpGoal = nil
                    if tp(CFrame.lookAt(dest, Vector3.new(tpos.X, faceY, tpos.Z)), nil, "combat", 0.3, PRIO.combat) then
                        if walking then walking = false; stopWalk() end
                        tpGoal = nil
                        -- не бьём сразу после телепорта: даём серверу принять нашу позицию
                        stabilizeUntil = tick() + C.SyncDelay
                        hpos = h.Position
                        dist = (tpos - hpos).Magnitude
                        local ndx, ndz = tpos.X - hpos.X, tpos.Z - hpos.Z
                        flatDist = math.sqrt(ndx * ndx + ndz * ndz)
                    end
                end
            end

            if now < stabilizeUntil then
                -- ждём синхронизации позиции, только доворачиваемся на цель
                aimAt(tpos)
            elseif flatDist > approach then
                -- TP-сближение выключено/недоступно: идём к мобу пешком,
                -- чтобы не махать в пустоту с дальней дистанции.
                if now - lastWalk > 0.15 then
                    lastWalk = now
                    walking = true
                    pcall(function() human:MoveTo(Vector3.new(tpos.X, hpos.Y, tpos.Z)) end)
                end
                aimAt(tpos)
            elseif C.Combat then
                if walking then walking = false; stopWalk() end
                -- Небольшое кружение на месте, чтобы не терять хитбокс.
                -- Шаг для ближнего боя ограничен, иначе персонаж «улетает»
                -- от моба быстрее, чем сервер успевает обновить позицию.
                if now > orbitFlipT then
                    orbitFlipT = now + math.random(10, 24) * 0.1
                    orbitDir = -orbitDir
                end
                local flat = Vector3.new(hpos.X - tpos.X, 0, hpos.Z - tpos.Z)
                local radius = flat.Magnitude
                if radius < 0.1 then flat = Vector3.new(orbitR, 0, 0); radius = orbitR end
                local radial = flat.Unit
                local tangent = Vector3.new(-radial.Z, 0, radial.X) * orbitDir
                local step = math.min(C.Delay, 0.05) * C.Strafe
                if kind ~= "Gun" and kind ~= "Fruit" then step = math.min(step, 0.3) end
                local nextFlat = flat + tangent * step + radial * ((orbitR - radius) * 0.4)
                local nextPos = Vector3.new(tpos.X + nextFlat.X, tpos.Y + airY, tpos.Z + nextFlat.Z)
                tpGoal = nil
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.zero
                    h.CFrame = CFrame.lookAt(nextPos, Vector3.new(tpos.X, nextPos.Y, tpos.Z))
                end)
                hpos = h.Position
                dist = (tpos - hpos).Magnitude
                local ndx, ndz = tpos.X - hpos.X, tpos.Z - hpos.Z
                flatDist = math.sqrt(ndx * ndx + ndz * ndz)
            else
                if walking then walking = false; stopWalk() end
                aimAt(tpos)
            end
        end

        -- Удар: ОДИН Activate за цикл (C.AtkCd), только по цели в реальной
        -- дальности оружия и после стабилизации позиции. Цели перебираются
        -- по кругу, поэтому Kill Aura бьёт всех в радиусе по очереди.
        now = tick()
        if now >= stabilizeUntil and now - lastAtk >= C.AtkCd then
            local hitList = {}
            local hp = h.Position
            for _, t in ipairs(usable) do
                if t.r and t.r.Parent and validMob(t.m) then
                    local tp2 = t.r.Position
                    local d3 = (tp2 - hp).Magnitude
                    local ok2 = d3 <= atkR
                    if ok2 and kind ~= "Gun" and kind ~= "Fruit" then
                        ok2 = math.abs(tp2.Y - hp.Y) <= atkR - 1
                    end
                    if ok2 then hitList[#hitList + 1] = t end
                end
            end
            if #hitList > 0 then
                atkIdx = (atkIdx % #hitList) + 1
                local t = hitList[atkIdx]
                local apex = t.r.Position
                lastAtk = now
                attack(apex, true)
                if C.Skills and now - lastSkill >= C.SkillCd then
                    lastSkill = now
                    task.spawn(function() pcall(useSkills, apex) end)
                end
            end
        end
    end
end)

-- ===== КВЕСТ + ПЕРЕМЕЩЕНИЕ + БОСС =====
guard("move", function()
    local lastTp, lastBossTp = 0, 0
    local stuck, lastPos = 0, Vector3.new()

    while alive() do
        task.wait(0.2)
        local h = hrp()
        if not h then continue end
        local now = tick()
        if now < combatFleeUntil then continue end
        local engaged = now < combatBusyUntil

        local farmWanted = (S.Farm or S.Air) and farmAllowed()
        if farmWanted and not giftBusy then
            local e = entry()
            if C.AutoQuest then ensureQuest(e) end
            local list = targetList()
            if #list > 0 then
                local m = list[1]
                if C.Bring and not engaged and m.d > 70 and now - lastTp > 0.5 then
                    local airY = S.Air and C.AirH or 0
                    local dir = Vector3.new(h.Position.X - m.r.Position.X, 0, h.Position.Z - m.r.Position.Z)
                    if dir.Magnitude < 0.5 then dir = Vector3.new(0, 0, 1) end
                    dir = dir.Unit
                    local dest = Vector3.new(m.r.Position.X + dir.X * 4, m.r.Position.Y + airY, m.r.Position.Z + dir.Z * 4)
                    if tp(CFrame.lookAt(dest, Vector3.new(m.r.Position.X, dest.Y, m.r.Position.Z)), nil, "farm", 0.15, PRIO.farm) then
                        lastTp = now
                    end
                end
            elseif not engaged and now - lastTp > 0.8 then
                -- целей в загруженной зоне нет: идём в точку квеста
                local airY = S.Air and (C.AirH + 4) or 4
                if tp(e.mobPos + Vector3.new(0, airY, 0), true, "farm", 0.2, PRIO.farm) then
                    lastTp = now
                end
            end

            if #list == 0 then
                if (h.Position - lastPos).Magnitude < 2 then
                    stuck = stuck + 1
                    if stuck >= 8 then
                        stuck = 0
                        pcall(function() h.AssemblyLinearVelocity = Vector3.new(0, 50, 0) end)
                        tpGoal = nil
                    end
                else
                    stuck = 0
                end
                lastPos = h.Position
            else
                stuck = 0
            end
        end

        if S.Boss and C.Bring and not giftBusy and not engaged and now - lastBossTp > 0.7 then
            local best, bd = nil, math.huge
            for _, m in ipairs(enemies()) do
                if isBoss(m.Name) and validMob(m) then
                    local r = m:FindFirstChild("HumanoidRootPart")
                    if r then
                        local d = (r.Position - h.Position).Magnitude
                        if d < bd then best, bd = m, d end
                    end
                end
            end
            if best and bd > 60 then
                local r = best:FindFirstChild("HumanoidRootPart")
                if r then
                    local airY = S.Air and C.AirH or 0
                    local dir = Vector3.new(h.Position.X - r.Position.X, 0, h.Position.Z - r.Position.Z)
                    if dir.Magnitude < 0.5 then dir = Vector3.new(0, 0, 1) end
                    dir = dir.Unit
                    local dest = Vector3.new(r.Position.X + dir.X * 10, r.Position.Y + airY, r.Position.Z + dir.Z * 10)
                    if tp(CFrame.lookAt(dest, Vector3.new(r.Position.X, dest.Y, r.Position.Z)), nil, "boss", 0.2, PRIO.boss) then
                        lastBossTp = now
                        tpGoal = nil
                    end
                end
            end
        end
    end
end)

-- ===== СУНДУКИ =====
guard("chest", function()
    while alive() do
        task.wait(C.ChestD)
        local h = hrp()
        if not S.Chest or not h or giftBusy then continue end
        if tick() < combatBusyUntil then continue end
        local best, bd = nil, math.huge
        for _, c in ipairs(chests()) do
            if c.part and c.part.Parent then
                local d = (c.part.Position - h.Position).Magnitude
                if d < bd and d <= C.ChestR then best, bd = c, d end
            end
        end
        if not best then continue end
        if bd > 10 then
            if not tp(best.part.CFrame + Vector3.new(0, 2, 0), nil, "chest", 0.35, PRIO.chest) then continue end
        end
        h = hrp()
        if not h then continue end
        if best.obj:IsA("BasePart") then
            pcall(function() best.obj.CanCollide = false end)
        end
        local cd = best.obj:FindFirstChildWhichIsA("ClickDetector", true)
            or best.part:FindFirstChildWhichIsA("ClickDetector", true)
        if cd then pcall(fireclickdetector, cd) end
        fireProximity(best.obj, best.part)
        pcall(firetouchinterest, h, best.part, 0)
        pcall(firetouchinterest, h, best.part, 1)
    end
end)

-- ===== ЯГОДЫ =====
guard("berry", function()
    while alive() do
        task.wait(0.5)
        local h = hrp()
        if not S.Berry or not h or giftBusy then continue end
        if tick() < combatBusyUntil then continue end
        local best, bd = nil, math.huge
        for _, b in ipairs(berries()) do
            if b.part and b.part.Parent then
                local d = (b.part.Position - h.Position).Magnitude
                if d < bd and d <= C.BerryR then best, bd = b, d end
            end
        end
        if not best then continue end
        if bd > 9 then
            if not tp(best.part.CFrame + Vector3.new(0, 2, 0), nil, "berry", 0.35, PRIO.berry) then continue end
        end
        h = hrp()
        if not h then continue end
        fireProximity(best.obj, best.part)
        pcall(firetouchinterest, h, best.part, 0)
        pcall(firetouchinterest, h, best.part, 1)
    end
end)

-- ===== MISC =====
guard("misc", function()
    local lastFlags, statFlip = 0, false
    while alive() do
        task.wait(2.5)
        syncGuard()
        if not Anti.hooked then Anti.hook() end
        if tick() - lastFlags > 20 then
            lastFlags = tick()
            applyFFlags()
        end

        if S.Store then
            local inv = invoke("getInventory")
            if type(inv) == "table" then
                for n, d in pairs(inv) do
                    if type(d) == "table" and d.Type == "Blox Fruit" then
                        local price = tonumber(d.Price or d.Value) or 0
                        if price > 0 and price <= 1000000 then
                            pcall(invoke, "StoreFruit", n)
                        end
                    end
                end
            end
        end

        if S.Stat then
            local pts = tonumber(statValue("Points")) or 0
            if pts > 0 then
                statFlip = not statFlip
                pcall(invoke, "AddPoint", statFlip and "Melee" or "Defense", 1)
            end
        end
    end
end)

-- ===== ПОДАРКИ =====
local GIFT_PTS = {
[1] = {
 CFrame.new(-1200,20,3300),CFrame.new(-1500,20,200),CFrame.new(-1300,20,4300),CFrame.new(-1100,20,5800),
 CFrame.new(-600,15,600),CFrame.new(-2500,30,-2500),CFrame.new(-1500,40,2000),CFrame.new(-5200,30,1000),
 CFrame.new(5200,30,4000),CFrame.new(-4500,800,-3000),CFrame.new(-400,35,2000),CFrame.new(100,20,500),
 CFrame.new(-4000,30,-5000),CFrame.new(500,30,-1500),CFrame.new(1000,50,-1000),CFrame.new(-3000,20,-2000),
 CFrame.new(-5000,30,-3000),CFrame.new(1000,50,-2000),CFrame.new(-300,20,5000),CFrame.new(5000,30,1000),
 CFrame.new(2000,50,-2000),CFrame.new(3000,30,3000),CFrame.new(-1000,20,-5000),CFrame.new(2000,30,3000),
 CFrame.new(5000,30,-4000),CFrame.new(-5000,50,5000),CFrame.new(-5000,30,-3000),CFrame.new(-1200,20,-1300)
},
[2] = {
 CFrame.new(-400,70,100),CFrame.new(0,20,300),CFrame.new(300,20,-200),CFrame.new(-800,70,-300),
 CFrame.new(1000,30,1500),CFrame.new(-1500,30,2000),CFrame.new(500,60,-2000),CFrame.new(-2000,60,-3000),
 CFrame.new(2500,30,1000),CFrame.new(-3000,40,-1000),CFrame.new(4000,30,2000),CFrame.new(-4000,30,-4000),
 CFrame.new(2000,70,-4000),CFrame.new(-1000,60,4000),CFrame.new(3000,60,4000),CFrame.new(-5000,40,1000),
 CFrame.new(5000,40,-1000),CFrame.new(-2500,80,-2500),CFrame.new(1500,80,2500),CFrame.new(-600,60,-600),
 CFrame.new(600,60,600),CFrame.new(-3500,60,3500),CFrame.new(3500,60,-3500)
},
[3] = {
 CFrame.new(0,50,5500),CFrame.new(-500,50,6000),CFrame.new(500,50,5200),CFrame.new(-2000,50,4000),
 CFrame.new(2000,50,4000),CFrame.new(-4000,60,-1000),CFrame.new(4000,60,-1000),CFrame.new(5500,60,-1000),
 CFrame.new(-9000,150,5500),CFrame.new(-12000,300,-7000),CFrame.new(-14000,300,-8000),CFrame.new(-800,50,-12000),
 CFrame.new(-2000,50,-12500),CFrame.new(-1200,50,-14000),CFrame.new(-16500,60,500),CFrame.new(-16500,60,-500),
 CFrame.new(-6000,50,2000),CFrame.new(6000,50,2000),CFrame.new(-10000,200,2000),CFrame.new(-15000,200,-5000),
 CFrame.new(0,50,-10000),CFrame.new(3000,50,-3000),CFrame.new(-3000,50,3000)
}}

local function giftPoints()
    local src = GIFT_PTS[sea()] or GIFT_PTS[1]
    local out = {}
    for _, c in ipairs(src) do
        for i = 1, 3 do
            local a = math.rad(i * 120 + math.random(0, 40))
            out[#out + 1] = c * CFrame.new(math.cos(a) * 55, 4, math.sin(a) * 55)
        end
    end
    return out
end

local function pickupGift(g, cur)
    if not g or not g.part or not g.part.Parent then return end
    local cd = g.obj:FindFirstChildWhichIsA("ClickDetector", true)
        or g.part:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then pcall(fireclickdetector, cd) end
    fireProximity(g.obj, g.part)
    pcall(firetouchinterest, cur, g.part, 0)
    pcall(firetouchinterest, cur, g.part, 1)
end

guard("gift", function()
    local busy = false
    local lastGiftKey = nil

    while alive() do
        task.wait(1)
        local t = os.date("*t")
        local left = (60 - t.min) * 60 - t.sec
        local hourKey = os.date("%Y%m%d%H")
        local force = getgenv().GiftForce == true
        if not busy and giftBusy then giftBusy = false end

        if not (S.Gift or force) then
            busy = false
            giftBusy = false
        elseif not busy and (force or (left <= 25 and hourKey ~= lastGiftKey)) then
            busy = true
            giftBusy = true
            lastGiftKey = hourKey
            getgenv().GiftForce = false
            log("сбор подарков")
            pcall(notify, "Gift", "Свип подарков...", 4)

            -- 1) сначала то, что уже лежит в мире
            local list = gifts(true)
            for _, g in ipairs(list) do
                if not alive() then break end
                local h = hrp()
                if not h then break end
                if g.part and g.part.Parent then
                    tp(g.part.CFrame, nil, "gift", 0.4, PRIO.gift)
                    local cur = hrp()
                    if cur then pickupGift(g, cur) end
                end
                task.wait(0.12)
            end

            -- 2) проход по точкам спавна; список подарков обновляется из кэша (TTL 1.2с),
            --    а не 84 полных GetDescendants на каждый проход
            for _, pt in ipairs(giftPoints()) do
                if not alive() then break end
                if not hrp() then break end
                tp(pt + Vector3.new(0, 3, 0), nil, "gift", C.GiftW + 0.15, PRIO.gift)
                local cur = hrp()
                if cur then
                    for _, g in ipairs(gifts()) do
                        if g.part and g.part.Parent and (g.part.Position - cur.Position).Magnitude < 100 then
                            pickupGift(g, cur)
                        end
                    end
                end
                task.wait(C.GiftW)
            end

            log("подарки: проход завершён")
            giftBusy = false
            busy = false
            task.wait(3)
        end
    end
end)
-- ===== ESP / ТРАССЕРЫ (v2: Drawing-боксы + подписи, без лимита Highlight) =====
local esp = {}
local tracers = {}
local Drawing = Drawing
local drawBoxOk, drawTextOk = false, false
if Drawing then
    local ok, sq = pcall(function() return Drawing.new("Square") end)
    if ok and sq then drawBoxOk = true; pcall(function() sq:Remove() end) end
    local ok2, tx = pcall(function() return Drawing.new("Text") end)
    if ok2 and tx then drawTextOk = true; pcall(function() tx:Remove() end) end
end
local useDrawESP = Drawing ~= nil and (drawBoxOk or drawTextOk)
local hlCount = 0

local function delESP(o)
    local e = esp[o]
    if e then
        pcall(function() if e.h then e.h:Destroy() end end)
        if e.hlUsed then hlCount = math.max(0, hlCount - 1) end
        pcall(function() if e.b then e.b:Destroy() end end)
        pcall(function() if e.box then e.box:Remove() end end)
        pcall(function() if e.dt then e.dt:Remove() end end)
        esp[o] = nil
    end
    local l = tracers[o]
    if l then
        pcall(function() l:Remove() end)
        pcall(function() l:Destroy() end)
        tracers[o] = nil
    end
end

local function resolveRoot(obj, part)
    if part and part.Parent and part:IsA("BasePart") then return part end
    if not obj or not obj.Parent then return nil end
    if obj:IsA("BasePart") then return obj end
    local hrp = obj:FindFirstChild("HumanoidRootPart")
    if hrp and hrp:IsA("BasePart") then return hrp end
    return pickPart(obj)
end

local function modelHalfSize(obj)
    local hw, hh = 1.2, 1.4
    if obj:IsA("Model") then
        local ok, size = pcall(function() local _, s = obj:GetBoundingBox() return s end)
        if ok and size then
            hw = math.max(size.X, size.Z) * 0.5
            hh = size.Y * 0.5
        end
    elseif obj:IsA("BasePart") then
        hw = math.max(obj.Size.X, obj.Size.Z) * 0.5
        hh = obj.Size.Y * 0.5
    end
    return math.clamp(hw, 0.6, 12), math.clamp(hh, 0.8, 12)
end

local function ensureESP(obj, col, txt, part, prio)
    if not obj or not obj.Parent then return end
    local h = hrp()
    if not h then return end
    local root = resolveRoot(obj, part)
    if not root or not root.Parent then return end
    local d = (root.Position - h.Position).Magnitude
    if d > C.ESPD then
        if esp[obj] then delESP(obj) end
        return
    end

    local e = esp[obj]
    if not e then
        e = { t = txt or obj.Name, col = col, root = root, d = d }
        if useDrawESP then
            if drawBoxOk then
                local ok, sq = pcall(function() return Drawing.new("Square") end)
                if ok and sq then
                    e.box = sq
                    pcall(function()
                        sq.Thickness = 1
                        sq.Filled = false
                        sq.Transparency = 1
                        sq.Color = col
                        sq.Visible = false
                    end)
                end
            end
            if drawTextOk then
                local ok, dt = pcall(function() return Drawing.new("Text") end)
                if ok and dt then
                    e.dt = dt
                    pcall(function()
                        dt.Size = 13
                        dt.Center = true
                        dt.Outline = true
                        dt.OutlineColor = Color3.new(0, 0, 0)
                        dt.Color = col
                        dt.Visible = false
                    end)
                end
            end
        else
            local bb, lb, hl
            pcall(function()
                bb = Instance.new("BillboardGui")
                bb.Size = UDim2.new(0, 190, 0, 24)
                bb.StudsOffset = Vector3.new(0, 3.5, 0)
                bb.AlwaysOnTop = true
                bb.Parent = root
                lb = Instance.new("TextLabel", bb)
                lb.Size = UDim2.new(1, 0, 1, 0)
                lb.BackgroundTransparency = 1
                lb.TextColor3 = col
                lb.TextStrokeTransparency = 0
                lb.Font = Enum.Font.GothamBold
                lb.TextSize = 12
            end)
            if prio and hlCount < 24 then
                local okh, hi = pcall(function()
                    local x = Instance.new("Highlight")
                    x.FillColor = col
                    x.FillTransparency = 0.5
                    x.OutlineColor = Color3.new(1, 1, 1)
                    x.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    x.Parent = obj
                    return x
                end)
                if okh and hi then hl = hi; hlCount = hlCount + 1 end
            end
            e.b, e.l, e.h = bb, lb, hl
            e.hlUsed = hl ~= nil
        end
        e.hw, e.hh = modelHalfSize(obj)
        esp[obj] = e
    else
        e.root = root
        e.col = col
        e.t = txt or e.t or obj.Name
        pcall(function() if e.h then e.h.FillColor = col end end)
        pcall(function() if e.l then e.l.TextColor3 = col end end)
        if e.b and e.b.Parent ~= root then pcall(function() e.b.Parent = root end) end
        if e.dt then pcall(function() e.dt.Color = col end) end
        if e.box then pcall(function() e.box.Color = col end) end
    end
    e.d = d
    if e.l then
        e.l.Text = tostring(e.t or obj.Name) .. " [" .. math.floor(d) .. "m]"
    end
end

local function markESP(want, obj, col, txt, part, prio)
    if obj and obj.Parent then
        want[obj] = true
        ensureESP(obj, col, txt, part, prio)
    end
end

local function sortedByDist(list, hpos)
    local arr = {}
    for _, it in ipairs(list) do
        local obj = it.obj
        local part = it.part
        if obj and obj.Parent and part and part.Parent then
            arr[#arr + 1] = { it = it, d = (part.Position - hpos).Magnitude }
        end
    end
    table.sort(arr, function(a, b) return a.d < b.d end)
    return arr
end

guard("esp", function()
    while alive() do
        task.wait(0.3)
        local want = {}
        local red = Color3.fromRGB(255, 70, 70)
        local pink = Color3.fromRGB(255, 0, 150)
        local green = Color3.fromRGB(70, 220, 70)
        local orange = Color3.fromRGB(255, 150, 50)
        local violet = Color3.fromRGB(190, 110, 255)
        local gold = Color3.fromRGB(255, 220, 60)
        local giftCol = Color3.fromRGB(255, 90, 90)
        local h = hrp()
        local hpos = h and h.Position or Vector3.new()
        local cap = math.max(5, tonumber(C.ESPItems) or 60)
        local lootUsed = 0

        if S.EM or S.EBo then
            for _, m in ipairs(enemies()) do
                local boss = isBoss(m.Name)
                if S.EM or (S.EBo and boss) then
                    markESP(want, m, boss and pink or red, boss and m.Name or nil, nil, true)
                end
            end
        end
        if S.EP then
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= p and pl.Character then
                    markESP(want, pl.Character, green, pl.Name, nil, true)
                end
            end
        end
        if S.EF and lootUsed < cap then
            for _, row in ipairs(sortedByDist(fruits(), hpos)) do
                if lootUsed >= cap then break end
                local f = row.it
                markESP(want, f.obj, orange, f.name or f.obj.Name, f.part, false)
                lootUsed = lootUsed + 1
            end
        end
        if S.EB and lootUsed < cap then
            for _, row in ipairs(sortedByDist(berries(), hpos)) do
                if lootUsed >= cap then break end
                local b = row.it
                markESP(want, b.obj, violet, b.name or b.obj.Name, b.part, false)
                lootUsed = lootUsed + 1
            end
        end
        if S.EC and lootUsed < cap then
            for _, row in ipairs(sortedByDist(chests(), hpos)) do
                if lootUsed >= cap then break end
                local c = row.it
                markESP(want, c.obj, gold, c.name or c.obj.Name, c.part, false)
                lootUsed = lootUsed + 1
            end
        end
        if S.EG and lootUsed < cap then
            for _, row in ipairs(sortedByDist(gifts(), hpos)) do
                if lootUsed >= cap then break end
                local g = row.it
                markESP(want, g.obj, giftCol, "GIFT", g.part, false)
                lootUsed = lootUsed + 1
            end
        end

        for o in pairs(esp) do
            if not want[o] then delESP(o) end
        end
    end
end)

-- Отрисовка 2D-боксов/подписей и трассеров каждый кадр
conn(RunService.RenderStepped, function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local h = hrp()
    local hp = h and h.Position or Vector3.new()
    local vp = cam.ViewportSize

    if useDrawESP then
        local right, up = cam.CFrame.RightVector, cam.CFrame.UpVector
        for o, e in pairs(esp) do
            local root = e.root
            local visible = false
            if root and root.Parent then
                local pos = root.Position
                local c, on = cam:WorldToViewportPoint(pos)
                if on and ((pos - cam.CFrame.Position):Dot(cam.CFrame.LookVector) > 0) then
                    local hw, hh = e.hw or 1.5, e.hh or 2
                    local top = cam:WorldToViewportPoint(pos + up * hh)
                    local bot = cam:WorldToViewportPoint(pos - up * hh)
                    local rgt = cam:WorldToViewportPoint(pos + right * hw)
                    local lft = cam:WorldToViewportPoint(pos - right * hw)
                    local bh = math.max(math.abs(top.Y - bot.Y), 12)
                    local bw = math.max(math.abs(rgt.X - lft.X), 8)
                    local x0, y0 = c.X - bw / 2, c.Y - bh / 2
                    local txt = string.format("%s [%dm]", tostring(e.t or o.Name), math.floor((pos - hp).Magnitude))
                    if e.box then
                        pcall(function()
                            e.box.Position = Vector2.new(x0, y0)
                            e.box.Size = Vector2.new(bw, bh)
                            e.box.Color = e.col
                            e.box.Visible = true
                        end)
                    end
                    if e.dt then
                        pcall(function()
                            e.dt.Text = txt
                            e.dt.Position = Vector2.new(c.X, y0 - 14)
                            e.dt.Color = e.col
                            e.dt.Visible = true
                        end)
                    end
                    visible = true
                end
            end
            if not visible then
                if e.box then pcall(function() e.box.Visible = false end) end
                if e.dt then pcall(function() e.dt.Visible = false end) end
            end
        end
    end

    if Drawing then
        for o, e in pairs(esp) do
            local l = tracers[o]
            if C.Tracer and h and e.root and e.root.Parent then
                if not l then
                    local ok, line = pcall(function() return Drawing.new("Line") end)
                    if ok and line then
                        tracers[o] = line
                        l = line
                        pcall(function()
                            line.Thickness = 1
                            line.Transparency = 1
                        end)
                    end
                end
                if l then
                    local a, on = cam:WorldToViewportPoint(e.root.Position)
                    local b, on2 = cam:WorldToViewportPoint(hp)
                    pcall(function()
                        if on and on2 and ((e.root.Position - cam.CFrame.Position):Dot(cam.CFrame.LookVector) > 0) then
                            l.From = Vector2.new(b.X, vp.Y)
                            l.To = Vector2.new(a.X, a.Y)
                            l.Color = e.col or Color3.new(1, 1, 1)
                            l.Visible = true
                        else
                            l.Visible = false
                        end
                    end)
                end
            elseif l then
                pcall(function() l.Visible = false end)
            end
        end
        for o, l in pairs(tracers) do
            if not esp[o] then
                pcall(function() l:Remove() end)
                tracers[o] = nil
            end
        end
    end
end)

-- ===== HUD / FPS =====
local hud, hlbl
task.spawn(function()
    local g = pgui()
    if not g then return end
    pcall(function()
        hud = Instance.new("ScreenGui")
        hud.Name = "GoshaHUD"
        hud.ResetOnSpawn = false
        hud.IgnoreGuiInset = true
        hud.DisplayOrder = 5
        hud.Parent = g
        local f = Instance.new("Frame")
        f.Size = UDim2.new(0, 360, 0, 196)
        f.Position = UDim2.new(0, 12, 0, 12)
        f.BackgroundColor3 = Color3.fromRGB(8, 9, 10)
        f.BackgroundTransparency = 0.15
        f.Parent = hud
        Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
        hlbl = Instance.new("TextLabel")
        hlbl.Size = UDim2.new(1, -12, 1, -12)
        hlbl.Position = UDim2.new(0, 6, 0, 6)
        hlbl.BackgroundTransparency = 1
        hlbl.Font = Enum.Font.Code
        hlbl.TextSize = 12
        hlbl.TextColor3 = Color3.fromRGB(120, 255, 140)
        hlbl.TextXAlignment = Enum.TextXAlignment.Left
        hlbl.TextYAlignment = Enum.TextYAlignment.Top
        hlbl.TextWrapped = true
        hlbl.Parent = f
    end)
end)

local fps, fpsFrames, fpsStart = 0, 0, tick()
conn(RunService.RenderStepped, function()
    fpsFrames = fpsFrames + 1
    local now = tick()
    if now - fpsStart >= 1 then
        fps = math.floor(fpsFrames / (now - fpsStart) + 0.5)
        fpsFrames, fpsStart = 0, now
    end
end)

guard("hud", function()
    while alive() do
        task.wait(0.5)
        if hlbl then
            local t = os.date("*t")
            local left = (60 - t.min) * 60 - t.sec
            local list = targetList()
            local e = entry()
            local hp = 0
            local ch = p.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then hp = math.floor(hum.Health / math.max(hum.MaxHealth, 1) * 100) end
            local espN = 0
            for _ in pairs(esp) do espN = espN + 1 end
            hlbl.Text = string.format(
                "Gosha v%s | AC %s/%d | Lv %d | HP %d%%\nКвест: %s (%d-%d) %s\nЦель: %s | цели %d | враги %d | %.0fm\n$%s | FPS %d | Gift %02d:%02d | ESP %d\n---\n%s",
                tostring(getgenv().GOSHA_VER), Anti.hooked and "OK" or "NO", tonumber(GUARD.kicks) or 0, lvl(), hp,
                e.mob, e.min, e.max, hasQuest(e.quest, e.num) and "[взят]" or "[нет]",
                list[1] and list[1].m.Name or "нет", #list, #enemies(), list[1] and list[1].d or 0,
                tostring(math.floor(cash())), fps, math.floor(left / 60), left % 60, espN,
                table.concat(logLines, "\n"))
        end
    end
end)

-- ===== ДВИЖЕНИЕ =====
local fv, fg, ww

local function stopFly()
    if fv then pcall(function() fv:Destroy() end) fv = nil end
    if fg then pcall(function() fg:Destroy() end) fg = nil end
end

conn(UIS.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F then
        S.Fly = not S.Fly
        if not S.Fly then stopFly() end
    end
end)

conn(RunService.RenderStepped, function()
    if not S.Fly then
        if fv or fg then stopFly() end
        return
    end
    local h = hrp()
    if not h then return end
    if fv and fv.Parent ~= h then stopFly() end
    if not fv then
        fv = Instance.new("BodyVelocity")
        fv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        fv.Parent = h
        fg = Instance.new("BodyGyro")
        fg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        fg.P = 1500
        fg.Parent = h
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local m = Vector3.zero
    if UIS:IsKeyDown(Enum.KeyCode.W) then m += cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.S) then m -= cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.A) then m -= cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.D) then m += cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then m += Vector3.yAxis end
    if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then m -= Vector3.yAxis end
    fv.Velocity = m * C.FlySpeed
    fg.CFrame = cam.CFrame
end)

conn(RunService.Heartbeat, function()
    local h = hrp()
    if S.WW and h and h.Position.Y < 6 then
        if ww and ww.Parent ~= h then
            pcall(function() ww:Destroy() end)
            ww = nil
        end
        if not ww then
            ww = Instance.new("BodyPosition")
            ww.MaxForce = Vector3.new(0, 40000, 0)
            ww.P = 6000
            ww.Parent = h
        end
        ww.Position = Vector3.new(h.Position.X, 4, h.Position.Z)
    elseif ww then
        pcall(function() ww:Destroy() end)
        ww = nil
    end
end)

local ncSaved = setmetatable({}, { __mode = "k" })
local ncT = 0
conn(RunService.Stepped, function()
    local now = tick()
    if now - ncT < 0.1 then return end
    ncT = now
    local ch = p.Character
    if S.NC and ch then
        for _, v in ipairs(ch:GetDescendants()) do
            if v:IsA("BasePart") then
                if ncSaved[v] == nil then ncSaved[v] = v.CanCollide end
                if v.CanCollide then v.CanCollide = false end
            end
        end
    elseif next(ncSaved) then
        for v, orig in pairs(ncSaved) do
            if v.Parent then pcall(function() v.CanCollide = orig end) end
        end
        table.clear(ncSaved)
    end
end)

conn(UIS.JumpRequest, function()
    if S.IJ then
        local ch = p.Character
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

-- ===== ANTI-AFK =====
pcall(function()
    for _, c in pairs(getconnections(p.Idled)) do
        pcall(function() c:Disable() end)
    end
end)
conn(p.Idled, function()
    if not C.AntiAFK then return end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new())
    end)
    local cam = workspace.CurrentCamera
    if cam then
        pcall(function() cam.CFrame = cam.CFrame * CFrame.Angles(0, math.rad(0.5), 0) end)
    end
end)

-- ===== РЕКОННЕКТ =====
guard("rejoin", function()
    while alive() do
        task.wait(2)
        if C.Rejoin and not p.Parent then
            pcall(function() TS:Teleport(game.PlaceId, p) end)
            task.wait(8)
        end
    end
end)

-- ===== РЕСПАВН =====
conn(p.CharacterAdded, function(ch)
    task.wait(2)
    if not alive() then return end
    for o in pairs(esp) do delESP(o) end
    table.clear(ncSaved)
    hakiOn = false
    local h = ch:FindFirstChildOfClass("Humanoid")
    if h then h.WalkSpeed = C.WalkSpeed end
    task.wait(0.6)
    ensureEquip(true)
    log("респавн")
end)
-- ===== ДИАГНОСТИКА =====
-- Помогает понять, почему фарм стоит: нет CommF_, не тот моб, квест не взят,
-- нет оружия в Backpack, античит режет ремоут и т.д.
local function buildDiagnostics()
    local L = {}
    local function add(k, v) L[#L + 1] = string.format("%-13s %s", k, tostring(v)) end

    add("version", getgenv().GOSHA_VER)
    add("placeId", game.PlaceId)
    add("sea", sea())
    add("level", lvl())
    add("cash", math.floor(cash()))
    add("CommF_", getCommF() and "OK" or "НЕТ (Remotes.CommF_ не найден)")

    local h = hrp()
    if h then
        add("HRP", string.format("%.0f, %.0f, %.0f", h.Position.X, h.Position.Y, h.Position.Z))
    else
        add("HRP", "НЕТ (персонаж мёртв/не загружен)")
    end

    local e = entry()
    add("quest", e.mob .. " | " .. e.quest .. " #" .. e.num)
    add("questActive", hasQuest(e.quest, e.num) .. " (Quests=" .. tostring(questsFolder() ~= nil)
        .. ", lastStart=" .. tostring(questState.lastMsg or "-") .. ")")

    local en = enemies()
    local names = {}
    for i, m in ipairs(en) do
        if i <= 12 then names[#names + 1] = m.Name end
    end
    add("enemies", #en .. (#names > 0 and (" [" .. table.concat(names, ", ") .. "]") or ""))

    local list = targetList()
    if list[1] then
        add("targets", #list .. " | ближ: " .. list[1].m.Name .. " " .. string.format("%.0f", list[1].d) .. " st")
    else
        add("targets", "0 (цели не найдены в радиусе " .. tostring(C.Radius) .. ")")
    end

    local curTool = p.Character and p.Character:FindFirstChildOfClass("Tool")
    add("equipped", curTool and curTool.Name or "нет")
    local tools = allTools()
    local tn = {}
    for i, t in ipairs(tools) do
        if i <= 10 then tn[#tn + 1] = t.Name end
    end
    add("tools", #tools > 0 and table.concat(tn, ", ") or "нет")
    local best = bestTool()
    add("weaponPick", best and best.Name or "нет")
    add("weaponMode", tostring(C.Weapon) .. " | Target=" .. tostring(C.Target))
    add("anyMob", tostring(C.AnyMob))

    add("mode", "Farm=" .. tostring(S.Farm) .. " Air=" .. tostring(S.Air)
        .. " Aura=" .. tostring(S.Aura) .. " Boss=" .. tostring(S.Boss)
        .. " GiftBusy=" .. tostring(giftBusy))
    add("combat", "Combat=" .. tostring(C.Combat) .. " Dodge=" .. tostring(C.Dodge)
        .. " Aim=" .. tostring(C.Aim) .. " kind=" .. tostring(equippedKind())
        .. " AuraR=" .. tostring(C.AuraR) .. " Bring=" .. tostring(C.Bring)
        .. " AtkCd=" .. tostring(C.AtkCd) .. " Sync=" .. tostring(C.SyncDelay))
    add("speeds", "Delay=" .. tostring(C.Delay) .. " SkillCd=" .. tostring(C.SkillCd)
        .. " KeepDist=" .. tostring(C.KeepDist) .. " Strafe=" .. tostring(C.Strafe))
    add("scanFruits", #fruits(true))
    add("scanBerries", #berries(true))
    add("scanChests", #chests(true))
    add("scanGifts", #gifts(true))
    local espN = 0
    for _ in pairs(esp) do espN = espN + 1 end
    add("esp", "tracked=" .. espN .. " mode=" .. (useDrawESP and "Drawing" or "Billboard")
        .. " max=" .. tostring(C.ESPItems))
    add("bypass", "hook=" .. tostring(Anti.hooked)
        .. " installed=" .. tostring(getgenv().GOSHA_HOOK_INSTALLED == true)
        .. " ver=" .. tostring(getgenv().GOSHA_HOOK_VER or "-")
        .. " kickHook=" .. tostring(getgenv().GOSHA_KICK_HOOKED == true)
        .. " blocked=" .. tostring(GUARD.kicks or 0))
    add("lastBlock", tostring(GUARD.lastBlock or "-"))
    add("logs", table.concat(logLines, " | "))
    return table.concat(L, "\n")
end

-- ===== UI =====
local uiFallback = nil
local uiCleanup = function() end

-- Rayfield грузим в фоне: если CDN тормозит, через 3с стартует встроенный fallback-UI,
-- а не зависает весь скрипт на HttpGet.
local Rayfield = nil
do
    local URLS = {
        "https://sirius.menu/rayfield",
        "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua",
        "https://cdn.jsdelivr.net/gh/SiriusSoftwareLtd/Rayfield@main/source.lua",
        "https://cdn.jsdelivr.net/gh/SiriusSoftwareLtd/Rayfield@latest/source.lua",
        "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/master/source.lua"
    }
    task.spawn(function()
        for _, u in ipairs(URLS) do
            if not alive() then break end
            local ok, s = pcall(function() return game:HttpGet(u, true) end)
            if ok and type(s) == "string" and #s > 800 then
                local ok2, lib = pcall(function() return (loadstring or load)(s)() end)
                if ok2 and type(lib) == "table" and lib.CreateWindow then
                    Rayfield = lib
                    break
                end
            end
        end
    end)
    local waited = 0
    while alive() and not Rayfield and waited < 3 do
        task.wait(0.1)
        waited = waited + 0.1
    end
end
local useRayfield = Rayfield ~= nil

if useRayfield then
    notify = function(t, c, d)
        pcall(function()
            Rayfield:Notify({ Title = tostring(t), Content = tostring(c), Duration = d or 4 })
        end)
    end
else
    notify = function(t, c) log(t .. ": " .. tostring(c)) end
end

local function buildMobOptions()
    local seen, opts = {}, { "Auto" }
    for s = 1, 3 do
        for _, e in ipairs(DB[s] or {}) do
            if not seen[e.mob] then
                seen[e.mob] = true
                opts[#opts + 1] = e.mob
            end
        end
    end
    return opts
end
local MOB_OPTS = buildMobOptions()

local TABS = {
{ name = "Античит", icon = "shield", items = {
    { t = "toggle", n = "Хук античита", d = true, get = function() return Anti.hooked end, set = function(v) if v then Anti.hook() end end },
    { t = "toggle", n = "Bypass (блок remotes)", d = true, get = function() return C.Bypass end, set = function(v) C.Bypass = v syncGuard() end },
    { t = "toggle", n = "Anti-Kick", d = true, get = function() return C.AntiKick end, set = function(v) C.AntiKick = v syncGuard() end },
    { t = "toggle", n = "Anti-Rubberband", d = true, get = function() return C.AntiRubber end, set = function(v) C.AntiRubber = v end },
    { t = "toggle", n = "Server TP (пакет)", d = false, get = function() return C.ServerTP end, set = function(v) C.ServerTP = v end },
    { t = "toggle", n = "Трассеры", d = true, get = function() return C.Tracer end, set = function(v) C.Tracer = v end },
    { t = "toggle", n = "Auto Rejoin", d = true, get = function() return C.Rejoin end, set = function(v) C.Rejoin = v end },
    { t = "toggle", n = "Anti-AFK", d = true, get = function() return C.AntiAFK end, set = function(v) C.AntiAFK = v end },
    { t = "toggle", n = "Показ ошибок", d = true, get = function() return C.Debug end, set = function(v) C.Debug = v end },
    { t = "button", n = "Переставить хук", f = function()
        syncGuard()
        notify("Античит", Anti.hook() and "Хук активен" or "Не вышло")
    end },
    { t = "button", n = "Resync позиции", f = function()
        local h = hrp()
        if h then
            tp(h.CFrame, true, "manual", 0.3, PRIO.manual)
            pcall(invoke, "Teleport", h.CFrame)
        end
    end }
}},
{ name = "Фарм", icon = "sword", items = {
    { t = "toggle", n = "Auto Farm Level", d = false, get = function() return S.Farm end, set = function(v) S.Farm = v notify("Фарм", v and "ON" or "OFF") end },
    { t = "toggle", n = "Auto Farm Air", d = false, get = function() return S.Air end, set = function(v) S.Air = v end },
    { t = "toggle", n = "Kill Aura", d = false, get = function() return S.Aura end, set = function(v) S.Aura = v end },
    { t = "toggle", n = "Auto Boss", d = false, get = function() return S.Boss end, set = function(v) S.Boss = v end },
    { t = "toggle", n = "PvP-режим (кружение/антистан)", d = true, get = function() return C.Combat end, set = function(v) C.Combat = v end },
    { t = "toggle", n = "Уклонение от урона", d = true, get = function() return C.Dodge end, set = function(v) C.Dodge = v end },
    { t = "toggle", n = "Авто-прицел камеры", d = true, get = function() return C.Aim end, set = function(v) C.Aim = v end },
    { t = "toggle", n = "TP-сближение к цели (выкл — пешком)", d = true, get = function() return C.Bring end, set = function(v) C.Bring = v end },
    { t = "toggle", n = "Авто-квест", d = true, get = function() return C.AutoQuest end, set = function(v) C.AutoQuest = v end },
    { t = "toggle", n = "Авто-скиллы", d = true, get = function() return C.Skills end, set = function(v) C.Skills = v end },
    { t = "toggle", n = "Auto Haki (Buso+Ken)", d = true, get = function() return S.Haki end, set = function(v) S.Haki = v end },
    { t = "toggle", n = "Auto Click", d = false, get = function() return S.Click end, set = function(v) S.Click = v end },
    { t = "toggle", n = "Бить любых мобов (AnyMob)", d = false, get = function() return C.AnyMob end, set = function(v) C.AnyMob = v end },
    { t = "toggle", n = "Дублировать скиллы (Remote)", d = false, get = function() return C.LegacySkills end, set = function(v) C.LegacySkills = v end },
    { t = "dropdown", n = "Моб", opts = MOB_OPTS, get = function() return C.Target end, set = function(v) C.Target = v end },
    { t = "dropdown", n = "Оружие", opts = { "Auto", "Melee", "Sword", "Gun", "Fruit" }, get = function() return C.Weapon end, set = function(v) C.Weapon = v ensureEquip(true) end },
    { t = "input", n = "Блэклист (через запятую)", d = "", set = function(v) C.BL = v end },
    { t = "slider", n = "Задержка атаки", r = { 1, 20 }, inc = 1, d = 5, sfx = " x0.01с", set = function(v) C.Delay = v * 0.01 end },
    { t = "slider", n = "Кд между ударами", r = { 5, 60 }, inc = 1, d = 16, sfx = " x0.01с", set = function(v) C.AtkCd = v * 0.01 end },
    { t = "slider", n = "Кд скиллов", r = { 2, 20 }, inc = 1, d = 6, sfx = " x0.1с", set = function(v) C.SkillCd = v * 0.1 end },
    { t = "slider", n = "Дистанция ближнего боя", r = { 3, 6 }, inc = 1, d = 4, sfx = " st", set = function(v) C.KeepDist = v end },
    { t = "slider", n = "Радиус Kill Aura", r = { 30, 300 }, inc = 10, d = 90, sfx = " st", set = function(v) C.AuraR = v end },
    { t = "slider", n = "Скорость кружения", r = { 0, 40 }, inc = 2, d = 12, sfx = "", set = function(v) C.Strafe = v end },
    { t = "slider", n = "Радиус поиска", r = { 50, 900 }, inc = 10, d = 600, sfx = " st", set = function(v) C.Radius = v end },
    { t = "slider", n = "Стоп на уровне", r = { 0, 2800 }, inc = 50, d = 0, sfx = " lvl", set = function(v) C.StopLvl = v end }
}},
{ name = "Море", icon = "waves", items = {
    { t = "button", n = "Auto (PlaceId)", f = function() C.Sea = "Auto" notify("Море", "авто") end },
    { t = "button", n = "Море 1", f = function() C.Sea = "1" end },
    { t = "button", n = "Море 2", f = function() C.Sea = "2" end },
    { t = "button", n = "Море 3", f = function() C.Sea = "3" end },
    { t = "button", n = "TP к мобам уровня", f = function() tp(entry().mobPos + Vector3.new(0, 4, 0), true, "manual", 0.5, PRIO.manual) end },
    { t = "button", n = "TP к квестодателю", f = function() tp(entry().npcPos + Vector3.new(0, 4, 0), true, "manual", 0.5, PRIO.manual) end },
    { t = "button", n = "Взять квест уровня", f = function()
        local e = entry()
        pcall(invoke, "StartQuest", e.quest, e.num)
        notify("Квест", e.quest .. " #" .. e.num)
    end }
}},
{ name = "Сбор", icon = "package", items = {
    { t = "toggle", n = "Auto Gift (xx:00)", d = false, get = function() return S.Gift end, set = function(v) S.Gift = v end },
    { t = "button", n = "Собрать сейчас", f = function() getgenv().GiftForce = true end },
    { t = "toggle", n = "Auto Chest", d = false, get = function() return S.Chest end, set = function(v) S.Chest = v end },
    { t = "slider", n = "Дальность сундуков", r = { 300, 4000 }, inc = 100, d = 2200, sfx = " st", set = function(v) C.ChestR = v end },
    { t = "toggle", n = "Auto Berry", d = false, get = function() return S.Berry end, set = function(v) S.Berry = v end },
    { t = "slider", n = "Радиус ягод", r = { 100, 1500 }, inc = 50, d = 400, sfx = " st", set = function(v) C.BerryR = v end },
    { t = "toggle", n = "Auto Store Fruit", d = false, get = function() return S.Store end, set = function(v) S.Store = v end },
    { t = "toggle", n = "Auto Stat", d = false, get = function() return S.Stat end, set = function(v) S.Stat = v end }
}},
{ name = "Visual", icon = "eye", items = {
    { t = "slider", n = "Дальность ESP", r = { 500, 5000 }, inc = 100, d = 3000, sfx = " st", set = function(v) C.ESPD = v end },
    { t = "slider", n = "Лимит объектов ESP", r = { 10, 150 }, inc = 5, d = 60, sfx = "", set = function(v) C.ESPItems = v end },
    { t = "toggle", n = "ESP Мобы", d = false, get = function() return S.EM end, set = function(v) S.EM = v end },
    { t = "toggle", n = "ESP Боссы", d = false, get = function() return S.EBo end, set = function(v) S.EBo = v end },
    { t = "toggle", n = "ESP Игроки", d = false, get = function() return S.EP end, set = function(v) S.EP = v end },
    { t = "toggle", n = "ESP Фрукты", d = false, get = function() return S.EF end, set = function(v) S.EF = v end },
    { t = "toggle", n = "ESP Ягоды", d = false, get = function() return S.EB end, set = function(v) S.EB = v end },
    { t = "toggle", n = "ESP Сундуки", d = false, get = function() return S.EC end, set = function(v) S.EC = v end },
    { t = "toggle", n = "ESP Подарки", d = false, get = function() return S.EG end, set = function(v) S.EG = v end },
    { t = "button", n = "Пересканировать мир (кэш)", f = function()
        table.clear(Cache)
        local h = hrp()
        local hp = h and h.Position or Vector3.new()
        local fn, bn, cn, gn = #fruits(true), #berries(true), #chests(true), #gifts(true)
        notify("Скан", string.format("Фрукты %d | Ягоды %d | Сундуки %d | Подарки %d", fn, bn, cn, gn), 5)
        log(string.format("scan: fruit=%d berry=%d chest=%d gift=%d esp=%s", fn, bn, cn, gn, useDrawESP and "Drawing" or "Billboard"))
    end },
    { t = "button", n = "Выключить всё ESP", f = function()
        S.EM, S.EP, S.EF, S.EB, S.EC, S.EG, S.EBo = false, false, false, false, false, false, false
        for o in pairs(esp) do delESP(o) end
    end }
}},
{ name = "Move", icon = "wind", items = {
    { t = "toggle", n = "Fly (F)", d = false, get = function() return S.Fly end, set = function(v)
        S.Fly = v
        if not v then if stopFly then stopFly() end end
    end },
    { t = "slider", n = "Скорость полёта", r = { 20, 300 }, inc = 5, d = 60, set = function(v) C.FlySpeed = v end },
    { t = "slider", n = "WalkSpeed", r = { 16, 300 }, inc = 1, d = 16, set = function(v)
        C.WalkSpeed = v
        local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
        if h then h.WalkSpeed = v end
    end },
    { t = "toggle", n = "Water Walk", d = false, get = function() return S.WW end, set = function(v) S.WW = v end },
    { t = "toggle", n = "NoClip", d = false, get = function() return S.NC end, set = function(v) S.NC = v end },
    { t = "toggle", n = "Infinite Jump", d = false, get = function() return S.IJ end, set = function(v) S.IJ = v end }
}},
{ name = "Misc", icon = "settings", items = {
    { t = "button", n = "ТЕСТ: атака x5", f = function()
        task.spawn(function()
            for _ = 1, 5 do
                if not alive() then break end
                attack(nil)
                task.wait(0.15)
            end
        end)
    end },
    { t = "button", n = "Диагностика (в консоль + буфер)", f = function()
        task.spawn(function()
            local rep = buildDiagnostics()
            print("[GOSHA DIAG]\n" .. rep)
            local copied = false
            if setclipboard then copied = pcall(setclipboard, rep) end
            notify("Диагностика", copied and "Скопировано в буфер + F9" or "Выведено в консоль (F9)", 8)
            log("диагностика: " .. tostring(rep:match("targets%s+[^\n]+") or "готово"))
        end)
    end },
    { t = "button", n = "DEBUG (счётчики)", f = function()
        notify("DEBUG", "Мобы " .. #enemies() .. " | Сундуки " .. #chests() .. " | Ягоды " .. #berries() .. " | Подарки " .. #gifts() .. " | blocked " .. tostring(GUARD.kicks or 0))
    end },
    { t = "button", n = "Респавн", f = function()
        if p.Character then p.Character:BreakJoints() end
    end },
    { t = "button", n = "Server Hop", f = function()
        task.spawn(function()
            local ok, r = pcall(function()
                return HS:JSONDecode(game:HttpGet(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)))
            end)
            if ok and r and r.data then
                for _, s in ipairs(r.data) do
                    if s.playing < s.maxPlayers and s.id ~= game.JobId then
                        pcall(function() TS:TeleportToPlaceInstance(game.PlaceId, s.id, p) end)
                        return
                    end
                end
            end
            notify("Hop", "Свободных серверов нет")
        end)
    end }
}}
}
local rayOk = false
if useRayfield and Rayfield then
    local okW, Window = pcall(function()
        return Rayfield:CreateWindow({
            Name = "Gosha HUB v26", Icon = "home", Theme = "Green",
            LoadingTitle = "Gosha v26", ToggleUIKeybind = "K", KeySystem = false,
            ConfigurationSaving = { Enabled = true, FolderName = "GoshaHub", FileName = "Config" }
        })
    end)
    if okW and Window then
        rayOk = true
        getgenv().GOSHA_HUB = Window
        uiCleanup = function()
            pcall(function() if Rayfield and Rayfield.Destroy then Rayfield:Destroy() end end)
            pcall(function() if Window and Window.Destroy then Window:Destroy() end end)
        end
        for _, tabDef in ipairs(TABS) do
            local okT, tab = pcall(function() return Window:CreateTab(tabDef.name, tabDef.icon) end)
            if okT and tab then
                for _, it in ipairs(tabDef.items) do
                    if it.t == "toggle" then
                        local cur = it.d and true or false
                        if it.get then
                            local okG, v = pcall(it.get)
                            if okG then cur = v and true or false end
                        end
                        pcall(function()
                            tab:CreateToggle({ Name = it.n, CurrentValue = cur, Callback = it.set })
                        end)
                    elseif it.t == "slider" then
                        pcall(function()
                            tab:CreateSlider({
                                Name = it.n, Range = it.r, Increment = it.inc, Suffix = it.sfx,
                                CurrentValue = it.d, Callback = it.set
                            })
                        end)
                    elseif it.t == "button" then
                        pcall(function() tab:CreateButton({ Name = it.n, Callback = it.f }) end)
                    elseif it.t == "input" then
                        pcall(function()
                            tab:CreateInput({ Name = it.n, CurrentValue = it.d or "", Callback = it.set })
                        end)
                    elseif it.t == "dropdown" then
                        pcall(function()
                            tab:CreateDropdown({
                                Name = it.n, Options = it.opts, CurrentOption = { it.get() },
                                Callback = function(v)
                                    it.set(type(v) == "table" and v[1] or v)
                                end
                            })
                        end)
                    end
                end
            end
        end
    end
end

-- ===== Fallback UI (если Rayfield не загрузился) =====
if not rayOk then
    task.spawn(function()
        if not alive() then return end
        local g = pgui()
        if not g then return end

        local sg = Instance.new("ScreenGui")
        sg.Name = "GoshaUI"
        sg.ResetOnSpawn = false
        sg.IgnoreGuiInset = true
        sg.DisplayOrder = 10
        sg.Parent = g
        uiFallback = sg
        uiCleanup = function()
            pcall(function() if uiFallback then uiFallback:Destroy() end end)
        end

        local main = Instance.new("Frame")
        main.Size = UDim2.new(0, 560, 0, 470)
        main.Position = UDim2.new(0.5, -280, 0.5, -235)
        main.BackgroundColor3 = Color3.fromRGB(14, 16, 18)
        main.BorderSizePixel = 0
        main.Parent = sg
        Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
        local st = Instance.new("UIStroke", main)
        st.Color = Color3.fromRGB(60, 220, 120)
        st.Thickness = 1

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, 0, 0, 34)
        bar.BackgroundTransparency = 1
        bar.Parent = main
        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, -90, 1, 0)
        title.Position = UDim2.new(0, 12, 0, 0)
        title.BackgroundTransparency = 1
        title.Text = "Gosha v26  [K]"
        title.Font = Enum.Font.GothamBold
        title.TextSize = 14
        title.TextColor3 = Color3.fromRGB(90, 245, 150)
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = bar
        local close = Instance.new("TextButton")
        close.Size = UDim2.new(0, 28, 0, 22)
        close.Position = UDim2.new(1, -36, 0, 6)
        close.BackgroundColor3 = Color3.fromRGB(40, 44, 48)
        close.Text = "X"
        close.TextColor3 = Color3.new(1, 1, 1)
        close.Font = Enum.Font.GothamBold
        close.Parent = bar
        Instance.new("UICorner", close).CornerRadius = UDim.new(0, 6)
        close.MouseButton1Click:Connect(function() sg.Enabled = false end)

        local dragging, dStart, sStart = false, nil, nil
        bar.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging, dStart, sStart = true, i.Position, main.Position
            end
        end)
        conn(UIS.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
        end)
        conn(UIS.InputChanged, function(i)
            if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
                local d = i.Position - dStart
                main.Position = UDim2.new(sStart.X.Scale, sStart.X.Offset + d.X, sStart.Y.Scale, sStart.Y.Offset + d.Y)
            end
        end)

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -16, 0, 28)
        row.Position = UDim2.new(0, 8, 0, 38)
        row.BackgroundTransparency = 1
        row.Parent = main
        local rl = Instance.new("UIListLayout", row)
        rl.FillDirection = Enum.FillDirection.Horizontal
        rl.Padding = UDim.new(0, 4)

        local scroll = Instance.new("ScrollingFrame")
        scroll.Size = UDim2.new(1, -16, 1, -78)
        scroll.Position = UDim2.new(0, 8, 0, 70)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 4
        scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
        scroll.Parent = main

        local pages, tabButtons = {}, {}
        local activePage = nil
        for idx, tabDef in ipairs(TABS) do
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(0, 74, 1, 0)
            btn.BackgroundColor3 = Color3.fromRGB(28, 32, 36)
            btn.Text = tabDef.name
            btn.TextSize = 12
            btn.Font = Enum.Font.GothamBold
            btn.TextColor3 = Color3.fromRGB(190, 200, 200)
            btn.Parent = row
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
            tabButtons[idx] = btn

            local page = Instance.new("Frame")
            page.Size = UDim2.new(1, -6, 0, 0)
            page.Position = UDim2.new(0, 0, 0, 0)
            page.BackgroundTransparency = 1
            page.AutomaticSize = Enum.AutomaticSize.Y
            page.Visible = (idx == 1)
            page.Parent = scroll
            local pl = Instance.new("UIListLayout", page)
            pl.Padding = UDim.new(0, 5)
            pl.SortOrder = Enum.SortOrder.LayoutOrder
            pages[idx] = page
            if idx == 1 then activePage = page end

            local myIdx, myPage = idx, page
            btn.MouseButton1Click:Connect(function()
                for _, p2 in pairs(pages) do p2.Visible = false end
                for i2, b2 in pairs(tabButtons) do
                    b2.BackgroundColor3 = (i2 == myIdx) and Color3.fromRGB(38, 72, 52) or Color3.fromRGB(28, 32, 36)
                end
                myPage.Visible = true
                activePage = myPage
            end)
        end
        if tabButtons[1] then tabButtons[1].BackgroundColor3 = Color3.fromRGB(38, 72, 52) end

        task.spawn(function()
            while sg.Parent do
                local p2 = activePage
                local h = p2 and p2.AbsoluteSize.Y or 0
                scroll.CanvasSize = UDim2.new(0, 0, 0, math.max(h + 12, scroll.AbsoluteSize.Y))
                task.wait(0.2)
            end
        end)

        local dragSlider = nil
        conn(UIS.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then dragSlider = nil end
        end)
        conn(UIS.InputChanged, function(i)
            if dragSlider and i.UserInputType == Enum.UserInputType.MouseMovement then
                dragSlider(i.Position.X)
            end
        end)

        for idx, tabDef in ipairs(TABS) do
            local page = pages[idx]
            for _, it in ipairs(tabDef.items) do
                if it.t == "toggle" then
                    local b = Instance.new("TextButton")
                    b.Size = UDim2.new(1, 0, 0, 28)
                    b.BackgroundColor3 = Color3.fromRGB(24, 28, 30)
                    b.TextSize = 12
                    b.Font = Enum.Font.Gotham
                    b.TextXAlignment = Enum.TextXAlignment.Left
                    b.Parent = page
                    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
                    local on = it.d and true or false
                    if it.get then
                        local okG, v = pcall(it.get)
                        if okG then on = v and true or false end
                    end
                    local function paint()
                        b.Text = "  " .. it.n .. (on and "   [ON]" or "   [off]")
                        b.TextColor3 = on and Color3.fromRGB(90, 245, 150) or Color3.fromRGB(170, 175, 175)
                    end
                    paint()
                    b.MouseButton1Click:Connect(function()
                        on = not on
                        paint()
                        pcall(it.set, on)
                    end)
                elseif it.t == "button" then
                    local b = Instance.new("TextButton")
                    b.Size = UDim2.new(1, 0, 0, 28)
                    b.BackgroundColor3 = Color3.fromRGB(30, 36, 40)
                    b.Text = "  " .. it.n
                    b.TextSize = 12
                    b.Font = Enum.Font.GothamBold
                    b.TextColor3 = Color3.fromRGB(200, 220, 220)
                    b.TextXAlignment = Enum.TextXAlignment.Left
                    b.Parent = page
                    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
                    b.MouseButton1Click:Connect(function() pcall(it.f) end)
                elseif it.t == "slider" then
                    local box = Instance.new("Frame")
                    box.Size = UDim2.new(1, 0, 0, 40)
                    box.BackgroundColor3 = Color3.fromRGB(24, 28, 30)
                    box.Parent = page
                    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
                    local lbl = Instance.new("TextLabel")
                    lbl.Size = UDim2.new(1, -16, 0, 16)
                    lbl.Position = UDim2.new(0, 8, 0, 3)
                    lbl.BackgroundTransparency = 1
                    lbl.Font = Enum.Font.Gotham
                    lbl.TextSize = 11
                    lbl.TextColor3 = Color3.fromRGB(180, 190, 190)
                    lbl.TextXAlignment = Enum.TextXAlignment.Left
                    lbl.Parent = box
                    local track = Instance.new("Frame")
                    track.Size = UDim2.new(1, -16, 0, 6)
                    track.Position = UDim2.new(0, 8, 0, 26)
                    track.BackgroundColor3 = Color3.fromRGB(50, 56, 60)
                    track.Parent = box
                    Instance.new("UICorner", track).CornerRadius = UDim.new(0, 3)
                    local fill = Instance.new("Frame")
                    fill.Size = UDim2.new(0, 0, 1, 0)
                    fill.BackgroundColor3 = Color3.fromRGB(70, 220, 130)
                    fill.Parent = track
                    Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)
                    local val = it.d
                    local function paint()
                        local a = (val - it.r[1]) / (it.r[2] - it.r[1])
                        fill.Size = UDim2.new(math.clamp(a, 0, 1), 0, 1, 0)
                        lbl.Text = it.n .. "  " .. tostring(val) .. (it.sfx or "")
                    end
                    paint()
                    local function applyX(px)
                        local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
                        val = math.floor(it.r[1] + rel * (it.r[2] - it.r[1]) + 0.5)
                        val = math.clamp(val, it.r[1], it.r[2])
                        paint()
                        pcall(it.set, val)
                    end
                    track.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 then
                            dragSlider = applyX
                            applyX(input.Position.X)
                        end
                    end)
                elseif it.t == "input" then
                    local tb = Instance.new("TextBox")
                    tb.Size = UDim2.new(1, 0, 0, 28)
                    tb.BackgroundColor3 = Color3.fromRGB(24, 28, 30)
                    tb.PlaceholderText = it.n
                    tb.Text = it.d or ""
                    tb.TextSize = 12
                    tb.Font = Enum.Font.Gotham
                    tb.TextColor3 = Color3.fromRGB(210, 215, 215)
                    tb.Parent = page
                    Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
                    tb.FocusLost:Connect(function() pcall(it.set, tb.Text) end)
                elseif it.t == "dropdown" then
                    local b = Instance.new("TextButton")
                    b.Size = UDim2.new(1, 0, 0, 28)
                    b.BackgroundColor3 = Color3.fromRGB(30, 36, 40)
                    b.TextSize = 12
                    b.Font = Enum.Font.Gotham
                    b.TextXAlignment = Enum.TextXAlignment.Left
                    b.Parent = page
                    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
                    local opts = it.opts or {}
                    local cur = it.get and it.get() or (opts[1] or "")
                    local oi = 1
                    for i, o in ipairs(opts) do if o == cur then oi = i break end end
                    local function paint() b.Text = "  " .. it.n .. ": " .. tostring(cur) end
                    paint()
                    b.MouseButton1Click:Connect(function()
                        if #opts == 0 then return end
                        oi = oi % #opts + 1
                        cur = opts[oi]
                        paint()
                        pcall(it.set, cur)
                    end)
                end
            end
        end

        conn(UIS.InputBegan, function(i, gp)
            if gp then return end
            if i.KeyCode == Enum.KeyCode.K then sg.Enabled = not sg.Enabled end
        end)
    end)
end
-- ===== CLEANUP =====
getgenv().GOSHA_CLEANUP_FULL = function()
    getgenv().GOSHA_RUNNING = false
    if GUARD then
        GUARD.enabled = false
        GUARD.antiKick = false
    end
    Anti.hooked = false
    tpGoal, tpUntil = nil, 0
    nav.owner, nav.untilT, nav.priority = nil, 0, 0
    giftBusy = false
    combatBusyUntil = 0
    combatFleeUntil = 0

    for o in pairs(esp) do delESP(o) end
    for o, l in pairs(tracers) do
        pcall(function() l:Remove() end)
        pcall(function() l:Destroy() end)
        tracers[o] = nil
    end

    for _, c in ipairs(CONN) do pcall(function() c:Disconnect() end) end
    table.clear(CONN)

    stopFly()
    if ww then pcall(function() ww:Destroy() end) ww = nil end

    for v, orig in pairs(ncSaved) do
        if v.Parent then pcall(function() v.CanCollide = orig end) end
    end
    table.clear(ncSaved)
    table.clear(Cache)

    if hud then pcall(function() hud:Destroy() end) hud = nil end
    hlbl = nil

    pcall(uiCleanup)
    uiFallback = nil
    uiCleanup = function() end
    getgenv().GOSHA_HUB = nil
end

log("загружено v26, bypass=" .. tostring(Anti.hooked))
pcall(notify, "Gosha v26", "Hit-reg v3: без фейк-магнита, синхронизация TP и удар в упор.", 6)

