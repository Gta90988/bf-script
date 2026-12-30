--[[ GOSHA HUB v27.2 - Air Camp (полёт над целью) + Hitbox Reducer + увеличенный радиус атаки + PvP Kill Aura | Xeno ]]
-- Перезапуск без утечек: чистим прошлую версию и выдаём новый run-id
if getgenv().GOSHA_HUB then pcall(function() getgenv().GOSHA_HUB:Destroy() end) end
if getgenv().GOSHA_CLEANUP_FULL then pcall(getgenv().GOSHA_CLEANUP_FULL) end

local RUN = {}
getgenv().GOSHA_RUN_ID = RUN
getgenv().GOSHA_RUNNING = true
getgenv().GOSHA_VER = "27.2"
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
    Bring = true, AuraR = 90,
    Magnet = true, MagnetR = 120, MagnetMax = 6,
    Survive = true, RetreatHP = 30,
    Combat = true, Dodge = true, Aim = true, Strafe = 12,
    AtkCd = 0.16, SyncDelay = 0.14,
    Skills = true, SkillCd = 0.6, AutoQuest = true, Target = "Auto", BL = "",
    AnyMob = false, LegacySkills = false,
    Weapon = "Auto", FlySpeed = 60, WalkSpeed = 16, ESPD = 3000, ESPItems = 100,
    BerryR = 1200, ChestR = 2200, ChestD = 0.5, GiftW = 0.35,
    ServerTP = false, AntiRubber = true, AntiKick = true, AntiAFK = true,
    Bypass = true, Debug = true, Sea = "Auto", Tracer = true,
    StopLvl = 0, Rejoin = true,
    -- PvP / Kill Aura по игрокам (из референс-скрипта: targetPlayers = true)
    PvP = true, PvPSkipFriends = true, PvPSkipCup = true, PvPSkipTeam = false, PvPIgnore = "",
    -- Удары через Modules.Net RE/RegisterAttack + RE/RegisterHit (hitId берётся из своего же M1)
    NetHit = true,
    -- Авто-стат
    StatMode = "Auto", StatAmount = 1,
    -- Air Camp / уменьшение хитбокса / увеличенный радиус атаки (как в современных скриптах)
    Hover = true, HoverH = 12, HitR = 50,
    SmallHitbox = true, HitboxScale = 0.5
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

-- Remote-события атаки Blox Fruits (ReplicatedStorage.Modules.Net):
-- RE/RegisterAttack + RE/RegisterHit. RegisterHit принимает (part, {}, nil, hitId),
-- где hitId — валидный идентификатор из настоящего клиентского вызова (см. хук ниже).
local function hitEvents()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    if not n then return nil, nil end
    return n:FindFirstChild("RE/RegisterAttack"), n:FindFirstChild("RE/RegisterHit")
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
GUARD.hitCaptured = GUARD.hitCaptured or false
local guardAttackEvent, guardHitEvent = hitEvents()
GUARD.attackEvent = guardAttackEvent
GUARD.hitEvent = guardHitEvent

local function syncGuard()
    GUARD.enabled = C.Bypass
    GUARD.antiKick = C.AntiKick
    GUARD.player = p
    GUARD.block = BLOCK
    local ra, rh = hitEvents()
    if rh then GUARD.hitEvent = rh end
    if ra then GUARD.attackEvent = ra end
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

local HOOK_VER = 27
local function installNamecallGuard()
    -- Если хук уже этой версии — не оборачиваем повторно.
    -- Хук старой версии (v22-v26) оборачиваем один раз, чтобы применить новый блок-лист
    -- и перехват hitId из RegisterHit.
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
                -- Перехват настоящего hitId из клиентского RegisterHit (как в референсе):
                -- без валидного 4-го аргумента сервер игнорирует такие удары.
                if m == "FireServer" and G.hitEvent and self == G.hitEvent then
                    local fromGame = (checkcaller == nil) or (not checkcaller())
                    if fromGame then
                        local a = table.pack(...)
                        if a[4] ~= nil then
                            G.lastHitId = a[4]
                            G.hitCaptured = true
                        elseif a.n == 1 and type(a[1]) == "string" then
                            G.lastHitId = a[1]
                            G.hitCaptured = true
                        end
                    end
                end
                -- Сами боевые remote'ы (RegisterAttack/RegisterHit) никогда не блокируем:
                -- в их аргументах бывает hitId, и ложное совпадение убьёт все удары.
                local isHitRemote = (self == G.hitEvent) or (G.attackEvent ~= nil and self == G.attackEvent)
                if G.enabled and not isHitRemote and (m == "InvokeServer" or m == "FireServer") then
                    -- 1) блок по имени remote (например, KickRemote / AntiCheat / BanPlayer)
                    local rn = nil
                    pcall(function() rn = self.Name end)
                    if type(rn) == "string" and isBlockedString(rn, G.block) then
                        G.kicks = (G.kicks or 0) + 1
                        G.lastBlock = "remote:" .. rn
                        local k = G.kicks or 0
                        if G.log and (k <= 3 or k % 25 == 0) then
                            G.log("блок remote: " .. rn .. " #" .. tostring(k))
                        end
                        return
                    end
                    -- 2) блок по аргументам (CommF_/CommE с "Kick"/"Ban"/"Detect" и т.п.)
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
 -- уровни/тиры выровнены по актуальному референс-скрипту (Chief 120, Vice Admiral 130,
 -- Sky Bandit 150, Dark Master 175 и т.д.); mobPos ниже перезапишется из SPAWNS
 Q(1,9,"Bandit","BanditQuest1",1,CFrame.new(1044,16,1525),CFrame.new(1059,15,1550)),
 Q(10,14,"Monkey","JungleQuest",1,CFrame.new(-1538,37,203),CFrame.new(-1598,35,153)),
 Q(15,29,"Gorilla","JungleQuest",2,CFrame.new(-1230,6,-485),CFrame.new(-1598,35,153)),
 Q(30,39,"Pirate","BuggyQuest1",1,CFrame.new(-1190,5,3762),CFrame.new(-1141,4,3831)),
 Q(40,59,"Brute","BuggyQuest1",2,CFrame.new(-1414,12,4162),CFrame.new(-1141,4,3831)),
 Q(60,74,"Desert Bandit","DesertQuest",1,CFrame.new(960,7,4348),CFrame.new(894,5,4392)),
 Q(75,89,"Desert Officer","DesertQuest",2,CFrame.new(1537,7,4596),CFrame.new(894,5,4392)),
 Q(90,99,"Snow Bandit","SnowQuest",1,CFrame.new(1366,87,-1347),CFrame.new(1389,88,-1298)),
 Q(100,119,"Snowman","SnowQuest",2,CFrame.new(1120,115,-1411),CFrame.new(1389,88,-1298)),
 Q(120,129,"Chief Petty Officer","MarineQuest2",1,CFrame.new(-4953,21,4232),CFrame.new(-5035,28,4324)),
 Q(130,149,"Vice Admiral","MarineQuest2",2,CFrame.new(-5035,28,4324),CFrame.new(-5035,28,4324)),
 Q(150,174,"Sky Bandit","SkyQuest",1,CFrame.new(-4946,312,4175),CFrame.new(-4841,717,-2623)),
 Q(175,189,"Dark Master","SkyQuest",2,CFrame.new(-4841,717,-2623),CFrame.new(-4841,717,-2623)),
 Q(190,209,"Prisoner","PrisonerQuest",1,CFrame.new(5379,2,413)),
 Q(210,249,"Dangerous Prisoner","PrisonerQuest",2,CFrame.new(5098,2,466)),
 Q(250,274,"Toga Warrior","ColosseumQuest",1,CFrame.new(-1475,8,-2918),CFrame.new(-1576,7,-2983)),
 Q(275,299,"Gladiator","ColosseumQuest",2,CFrame.new(-1415,8,-3150),CFrame.new(-1576,7,-2983)),
 Q(300,324,"Military Soldier","MagmaQuest",1,CFrame.new(-5451,12,8466),CFrame.new(-5316,12,8517)),
 Q(325,374,"Military Spy","MagmaQuest",2,CFrame.new(-5138,12,8519),CFrame.new(-5316,12,8517)),
 Q(375,399,"Fishman Warrior","FishmanQuest",1,CFrame.new(61072,19,1519),CFrame.new(61122,18,1568)),
 Q(400,449,"Fishman Commando","FishmanQuest",2,CFrame.new(61497,19,1526),CFrame.new(61122,18,1568)),
 Q(450,474,"God's Guard","SkyExp1Quest",1,CFrame.new(-4766,845,-1978),CFrame.new(-4721,845,-1954)),
 Q(475,524,"Shanda","SkyExp1Quest",2,CFrame.new(-7863,5545,-380)),
 Q(525,549,"Royal Squad","SkyExp2Quest",1,CFrame.new(-7903,5634,-1467),CFrame.new(-7902,5635,-1411)),
 Q(550,624,"Royal Soldier","SkyExp2Quest",2,CFrame.new(-7679,5584,-1406),CFrame.new(-7902,5635,-1411)),
 Q(625,649,"Galley Pirate","FountainQuest",1,CFrame.new(5267,42,3996),CFrame.new(5254,38,4049)),
 Q(650,699,"Galley Captain","FountainQuest",2,CFrame.new(5573,39,4107),CFrame.new(5254,38,4049))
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
 -- актуальная цепочка 3-го моря из референс-скрипта (1500-2700, включая TikiQuest3/Submerged)
 Q(1500,1524,"Pirate Millionaire","PiratePortQuest",1,CFrame.new(-233,57,5758)),
 Q(1525,1574,"Pistol Billionaire","PiratePortQuest",2,CFrame.new(-55,84,5948)),
 Q(1575,1699,"Dragon Crew Warrior","DragonCrewQuest",1,CFrame.new(7218,57,-681)),
 Q(1700,1724,"Marine Commodore","VenomCrewQuest",4,CFrame.new(2577,76,-7740)),
 Q(1725,1774,"Marine Rear Admiral","VenomCrewQuest",5,CFrame.new(3920,146,-7175)),
 Q(1775,1799,"Fishman Raider","VenomCrewQuest",7,CFrame.new(-10223,333,-8483)),
 Q(1800,1824,"Fishman Captain","VenomCrewQuest",8,CFrame.new(-10737,332,-8808)),
 Q(1825,1849,"Forest Pirate","VenomCrewQuest",9,CFrame.new(-13106,332,-7706)),
 Q(1850,1899,"Mythological Pirate","VenomCrewQuest",10,CFrame.new(-13221,519,-6689)),
 Q(1900,1924,"Jungle Pirate","VenomCrewQuest",12,CFrame.new(-12321,331,-10669)),
 Q(1925,1974,"Musketeer Pirate","VenomCrewQuest",13,CFrame.new(-13556,391,-9736)),
 Q(1975,1999,"Reborn Skeleton","HauntedQuest1",1,CFrame.new(-8710,141,6113)),
 Q(2000,2049,"Living Zombie","HauntedQuest1",2,CFrame.new(-10171,141,6160)),
 Q(2050,2074,"Posessed Mummy","HauntedQuest2",2,CFrame.new(-9400,12,6119)),
 Q(2075,2099,"Peanut Scout","NutsIslandQuest",1,CFrame.new(-1924,37,-10200)),
 Q(2100,2124,"Peanut President","NutsIslandQuest",2,CFrame.new(-1993,37,-10683)),
 Q(2125,2149,"Ice Cream Chef","IceCreamIslandQuest",1,CFrame.new(-502,65,-10874)),
 Q(2150,2249,"Ice Cream Commander","IceCreamIslandQuest",2,CFrame.new(-367,65,-11094)),
 Q(2250,2274,"Baking Staff","CakeQuest2",1,CFrame.new(-1774,35,-12851)),
 Q(2275,2299,"Head Baker","CakeQuest2",2,CFrame.new(-2389,51,-13018)),
 Q(2300,2324,"Cocoa Warrior","ChocQuest1",1,CFrame.new(-129,26,-12250)),
 Q(2325,2349,"Chocolate Bar Battler","ChocQuest1",2,CFrame.new(599,26,-12395)),
 Q(2350,2374,"Sweet Thief","ChocQuest2",1,CFrame.new(-78,26,-12766)),
 Q(2375,2399,"Candy Rebel","ChocQuest2",2,CFrame.new(167,26,-13035)),
 Q(2400,2424,"Candy Pirate","CandyQuest1",1,CFrame.new(-1227,36,-14778)),
 Q(2425,2449,"Snow Demon","CandyQuest1",2,CFrame.new(-936,14,-14553)),
 Q(2450,2474,"Isle Outlaw","TikiQuest1",1,CFrame.new(-16352,24,-283)),
 Q(2475,2499,"Island Boy","TikiQuest1",2,CFrame.new(-16736,22,-132)),
 Q(2500,2524,"Sun-kissed Warrior","TikiQuest2",1,CFrame.new(-16414,57,1054)),
 Q(2525,2549,"Isle Champion","TikiQuest2",2,CFrame.new(-16736,23,1111)),
 Q(2550,2574,"Serpent Hunter","TikiQuest3",1,CFrame.new(-16536,107,1347)),
 Q(2575,2599,"Skull Slayer","TikiQuest3",2,CFrame.new(-16829,193,1753)),
 Q(2600,2624,"Reef Bandit","SubmergedQuest1",1,CFrame.new(10900,-2145,9279)),
 Q(2625,2649,"Coral Pirate","SubmergedQuest1",2,CFrame.new(10704,-2087,9255)),
 Q(2650,2674,"Sea Chanter","SubmergedQuest2",1,CFrame.new(10680,-2057,9934)),
 Q(2675,2699,"Ocean Prophet","SubmergedQuest2",2,CFrame.new(11130,-2008,10052)),
 Q(2700,9999,"Grand Devotee","SubmergedQuest3",2,CFrame.new(9559,-1994,9799))
}}

-- Точные точки спавна мобов из референс-скрипта: заменяют старые приблизительные mobPos,
-- чтобы TP к мобам уровня приземлялся прямо в зону фарма.
local SPAWNS = {
    ["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
    ["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
    ["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
    ["Brute"] = Vector3.new(-1085.9, 28.1, 4342.7),
    ["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
    ["Desert Officer"] = Vector3.new(1523.8, 15.3, 4095.4),
    ["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
    ["Snowman"] = Vector3.new(1121.5, 98.2, -1669.0),
    ["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Vice Admiral"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Sky Bandit"] = Vector3.new(-4973.7, 280.7, -1119.4),
    ["Dark Master"] = Vector3.new(-5283.2, 505.1, -221.0),
    ["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
    ["Dangerous Prisoner"] = Vector3.new(5058.3, 9.1, 900.9),
    ["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
    ["Gladiator"] = Vector3.new(-1161.9, 11.6, -3097.2),
    ["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
    ["Military Spy"] = Vector3.new(-5952.5, 76.9, 8742.4),
    ["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
    ["Fishman Commando"] = Vector3.new(61808.1, 24.6, 1328.6),
    ["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
    ["Shanda"] = Vector3.new(-6040.2, 5468.0, 1734.2),
    ["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
    ["Royal Soldier"] = Vector3.new(-7138.5, 5541.1, 1050.8),
    ["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
    ["Galley Captain"] = Vector3.new(5409.5, 77.7, 4687.0),
    ["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
    ["Mercenary"] = Vector3.new(-1135.9, 72.9, 1248.3),
    ["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
    ["Factory Staff"] = Vector3.new(386.1, 72.8, 91.8),
    ["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
    ["Marine Captain"] = Vector3.new(-2103.9, 73.0, -3259.3),
    ["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
    ["Vampire"] = Vector3.new(-6132.4, 9.0, -1466.2),
    ["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
    ["Winter Warrior"] = Vector3.new(1226.3, 428.8, -5216.0),
    ["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
    ["Horned Warrior"] = Vector3.new(-6540.0, 29.2, -5718.0),
    ["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
    ["Lava Pirate"] = Vector3.new(-5111.3, 32.2, -5115.9),
    ["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
    ["Ship Engineer"] = Vector3.new(834.8, 43.7, 32720.9),
    ["Ship Steward"] = Vector3.new(801.4, 125.8, 33505.2),
    ["Ship Officer"] = Vector3.new(694.5, 179.9, 33112.6),
    ["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
    ["Snow Lurker"] = Vector3.new(5524.2, 27.6, -6583.8),
    ["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
    ["Water Fighter"] = Vector3.new(-3331.7, 239.1, -10553.4),
    ["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
    ["Pistol Billionaire"] = Vector3.new(-54.8, 83.8, 5947.8),
    ["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
    ["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
    ["Marine Rear Admiral"] = Vector3.new(3920.1, 146.2, -7175.2),
    ["Fishman Raider"] = Vector3.new(-10223.1, 332.6, -8482.5),
    ["Fishman Captain"] = Vector3.new(-10736.7, 331.8, -8807.6),
    ["Forest Pirate"] = Vector3.new(-13105.5, 332.2, -7705.8),
    ["Mythological Pirate"] = Vector3.new(-13221.0, 519.1, -6689.0),
    ["Jungle Pirate"] = Vector3.new(-12321.3, 331.4, -10669.3),
    ["Musketeer Pirate"] = Vector3.new(-13556.1, 391.4, -9735.9),
    ["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
    ["Living Zombie"] = Vector3.new(-10170.9, 141.2, 6159.6),
    ["Posessed Mummy"] = Vector3.new(-9399.6, 12.2, 6118.8),
    ["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
    ["Peanut President"] = Vector3.new(-1993.4, 37.2, -10682.9),
    ["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
    ["Ice Cream Commander"] = Vector3.new(-366.8, 64.7, -11094.4),
    ["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
    ["Head Baker"] = Vector3.new(-2389.2, 51.0, -13018.3),
    ["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
    ["Chocolate Bar Battler"] = Vector3.new(598.8, 25.6, -12395.1),
    ["Sweet Thief"] = Vector3.new(-77.6, 25.6, -12765.6),
    ["Candy Rebel"] = Vector3.new(166.8, 25.6, -13035.3),
    ["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
    ["Snow Demon"] = Vector3.new(-936.2, 14.0, -14552.5),
    ["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
    ["Island Boy"] = Vector3.new(-16736.2, 22.2, -131.7),
    ["Sun-kissed Warrior"] = Vector3.new(-16413.5, 56.7, 1054.4),
    ["Isle Champion"] = Vector3.new(-16735.7, 23.3, 1110.6),
    ["Serpent Hunter"] = Vector3.new(-16536.0, 106.9, 1347.1),
    ["Skull Slayer"] = Vector3.new(-16829.4, 193.2, 1753.4),
    ["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
    ["Coral Pirate"] = Vector3.new(10703.7, -2087.3, 9255.4),
    ["Sea Chanter"] = Vector3.new(10680.1, -2056.7, 9933.9),
    ["Ocean Prophet"] = Vector3.new(11129.8, -2007.8, 10051.5),
    ["Grand Devotee"] = Vector3.new(9559.2, -1994.4, 9798.7),
}
for s = 1, 3 do
    for _, e in ipairs(DB[s]) do
        local sp = SPAWNS[e.mob]
        if sp then
            local old = e.mobPos
            e.mobPos = CFrame.new(sp)
            if e.npcPos == old then e.npcPos = e.mobPos end
        end
    end
end

-- Точки спавна боссов по морям (из референса): Auto Boss идёт к точке, если босс ещё
-- не появился в workspace.Enemies (респавн/другая зона).
local BOSS_SPAWNS = {
 [1] = {
  {"Chef", Vector3.new(-1120.5, 54.7, 4121.2)},
  {"Yeti", Vector3.new(1181.7, 104.0, -1616.9)},
  {"Mob Boss", Vector3.new(-2880.7, 6.7, 5430.9)},
  {"Saber Expert", Vector3.new(-1527.2, 34.1, -33.2)},
  {"Warden", Vector3.new(5623.2, 1.4, 733.8)},
  {"Magma General", Vector3.new(-5625.7, 55.4, 8623.0)},
  {"Fishman Lord", Vector3.new(61352.9, 67.2, 1029.1)},
  {"Sky Warlord", Vector3.new(-6271.6, 5472.8, 1887.8)},
  {"Cyborg", Vector3.new(6252.4, 9.3, 4941.4)},
  {"Ice Admiral", Vector3.new(1212.4, 20.4, -1429.6)},
 },
 [2] = {
  {"Diamond", Vector3.new(-1711.4, 206.0, -97.1)},
  {"Jeremy", Vector3.new(2338.0, 451.4, 700.1)},
  {"Smoke Admiral", Vector3.new(-4857.4, 233.7, -5583.2)},
  {"Awakened Ice Admiral", Vector3.new(6551.8, 325.3, -6989.9)},
  {"rip_indra", Vector3.new(-26952.3, 21.5, 329.4)},
 },
 [3] = {
  {"Kilo Admiral", Vector3.new(2998.3, 508.8, -7344.3)},
  {"Captain Elephant", Vector3.new(-13365.5, 321.2, -8485.0)},
  {"Longma", Vector3.new(-10156.2, 337.8, -9445.9)},
  {"Cake Queen", Vector3.new(-678.5, 381.9, -11114.3)},
  {"Cake Prince", Vector3.new(-2089.9, 4536.9, -14800.0)},
 },
}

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
    "Rip Indra","Order","Longma","Soul Reaper",
    -- из референс-скрипта (спавны боссов v2):
    "Chef","Mob Boss","Saber Expert","Magma General","Sky Warlord","Cyborg",
    "Ice Admiral","rip_indra","Awakened Ice Admiral","Kilo Admiral",
    "Captain Elephant","Cake Queen"
}
local function normName(s)
    return (tostring(s):lower():gsub("[^%w]", ""))
end
local BOSS_SET, BOSS_LOW = {}, {}
for _, b in ipairs(BOSS) do
    BOSS_SET[b] = true
    BOSS_LOW[normName(b)] = true
end
local function isBoss(n) return BOSS_SET[n] == true or BOSS_LOW[normName(n)] == true end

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

-- ===== ЦЕЛИ-ИГРОКИ (PvP в Kill Aura) =====
-- Правила из референс-скрипта: не бить себя, друзей (IsFriendsWith), игроков с Cup
-- (перемирие), свой тим и игнор-лист. IsFriendsWith — yielding, поэтому кэшируем.
local friendCache = {}
local function nameInList(name, list)
    if not list or list == "" then return false end
    local low = tostring(name):lower()
    for s in string.gmatch(list, "[^,]+") do
        local t = s:gsub("^%s*(.-)%s*$", "%1"):lower()
        if t ~= "" and low:find(t, 1, true) then return true end
    end
    return false
end

local function isFriendCached(pl)
    local uid = pl.UserId
    local now = tick()
    local ent = friendCache[uid]
    if ent and now - ent.t < 120 then return ent.v end
    local ok, res = pcall(function() return p:IsFriendsWith(uid) end)
    local v = (ok and res == true) or false
    friendCache[uid] = { t = now, v = v }
    return v
end

local function holdingCup(ch)
    for _, t in ipairs(ch:GetChildren()) do
        if t:IsA("Tool") and t.Name == "Cup" then return true end
    end
    return false
end

local function validPlayer(pl)
    if not pl or pl == p or not pl.Parent then return false end
    if nameInList(pl.Name, C.PvPIgnore) then return false end
    local ch = pl.Character
    if not ch then return false end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    local r = ch:FindFirstChild("HumanoidRootPart")
    if not (r and r:IsA("BasePart") and r.Parent) then return false end
    if C.PvPSkipTeam and p.Team and pl.Team and p.Team == pl.Team then return false end
    if C.PvPSkipCup and holdingCup(ch) then return false end
    if C.PvPSkipFriends and isFriendCached(pl) then return false end
    return true
end

-- Универсальная проверка цели (моб или игрок) для combat/move/magnet.
local function validTarget(t)
    if not t or not t.r or not t.r.Parent then return false end
    if t.isPlayer then
        return t.player ~= nil and validPlayer(t.player)
    end
    return t.m ~= nil and validMob(t.m)
end

local function targetName(t)
    if not t then return "нет" end
    if t.isPlayer then return t.player and t.player.Name or "?" end
    return t.m and t.m.Name or "?"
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

-- Экспорт ягодных функций: секция обёрнута в do..end, чтобы не упереться
-- в лимит Luau в 200 активных локальных переменных главного чанка.
local berries, berryDiag, berryFlavor, berryContainerName, scanBerries
do
local BERRY_NAMES = {
    "Green Toad Berry","White Cloud Berry","Blue Icicle Berry","Purple Jelly Berry",
    "Pink Pig Berry","Orange Berry","Yellow Star Berry","Red Cherry Berry"
}
-- Ароматы на случай, если объект в мире назван без слова Berry:
-- "Green Toad", "White Cloud", "Blue Icicle" и т.п.
local BERRY_FLAVORS = {
    "greentoad","whitecloud","blueicicle","purplejelly","pinkpig","yellowstar","redcherry"
}
local BERRY_NORM = {}
for _, b in ipairs(BERRY_NAMES) do BERRY_NORM[normName(b)] = true end
-- Слова, из-за которых сам объект точно не является ягодой (спавнеры, UI, магазины).
local BERRY_HARD_BAD_OWN = {
    "spawner","spawn","icon","decal","sign","shop","npc","quest","basket","stall",
    "label","gui","effect","particle","seed","billboard","prompt","text","glow",
    "light","sound","folder"
}
-- Родители с этими словами — не место для ягоды (кроме случая, когда ягода названа
-- точно: "Green Toad Berry" и т.п. — её не выкидываем из-за странного родителя).
local BERRY_HARD_BAD_ANC = {
    "seed","icon","decal","shop","stall","basket","quest","npc","gui","billboard",
    "berrybeard","effect","particle","island","sign"
}
-- "Мягкие" растительные/контейнерные слова: куст/дерево/грядка с ягодами.
-- Сами по себе они не запрещены: ягоду ищем внутри, а контейнер — запасной вариант.
local BERRY_DECOR = {
    "bush","bushes","tree","trees","plant","plants","leaf","leaves","trunk","branch",
    "branches","stem","wood","soil","dirt","grass","flower","flowers","bark","root",
    "roots","island","garden","patch","farm","field","forest","cluster","group","zone",
    "area","container","spawner","spawn","spawns","folder","base","pad"
}
-- Слова-контейнеры: если предок с "berry" и одним из этих слов (BerryBush,
-- GreenToadBerryTree, Berries, BerrySpawns и т.п.) — его детей проверяем как ягоды.
local BERRY_CONT_WORDS = {
    "bush","bushes","tree","trees","plant","plants","garden","patch","farm","field",
    "forest","cluster","group","zone","area","container","folder","spawn","spawns","spawner"
}
local BERRY_JUNK_CHILD = {
    "leaf","leaves","trunk","branch","branches","stem","wood","soil","dirt","grass",
    "flower","flowers","bark","root","roots","shadow","light","glow","effect","particle",
    "prompt","billboard","label","text","sound","decal"
}
local BERRY_GENERIC_NAMES = {
    part = true, model = true, berry = true, berries = true, handle = true,
    hitbox = true, fruit = true, main = true, mesh = true, object = true,
    node = true, prompt = true, click = true, collect = true, pick = true
}

local function berrySpecific(name)
    local n = normName(name)
    if n == "" then return false end
    if BERRY_NORM[n] or n == "orange" then return true end
    for _, f in ipairs(BERRY_FLAVORS) do
        if n:find(f, 1, true) then return true end
    end
    return false
end

function berryFlavor(name)
    local n = normName(name)
    if n == "" then return nil end
    if BERRY_NORM[n] then return n end
    for key in pairs(BERRY_NORM) do
        if n:find(key, 1, true) then return key end
    end
    for _, f in ipairs(BERRY_FLAVORS) do
        if n:find(f, 1, true) then return f end
    end
    if n == "orange" then return "orange" end
    if n:find("berry", 1, true) then return n end
    return nil
end

function berryContainerName(name)
    local n = normName(name)
    if n == "" or n == "berrybeard" then return false end
    if n == "berry" or n == "berries" then return true end
    if not n:find("berry", 1, true) then return false end
    for _, w in ipairs(BERRY_CONT_WORDS) do
        if n:find(w, 1, true) then return true end
    end
    return false
end

local function berryBadAncestor(v)
    local par = v.Parent
    for _ = 1, 6 do
        if not par or par == workspace then break end
        local low = tostring(par.Name):lower()
        if hasAny(low, BERRY_HARD_BAD_ANC) then return true end
        par = par.Parent
    end
    return false
end

local function insideBerryAncestor(v)
    local par = v.Parent
    for _ = 1, 6 do
        if not par or par == workspace then break end
        if berryContainerName(par.Name) then return true end
        par = par.Parent
    end
    return false
end

local function depthOf(v)
    local d, par = 0, v.Parent
    while par and par ~= workspace and d < 12 do d = d + 1; par = par.Parent end
    return d
end

local function berryIsObj(v)
    return v:IsA("Model") or v:IsA("BasePart") or v:IsA("Tool")
end

local function berryPromptMatches(v)
    local txt = tostring(v.Name or "")
    pcall(function()
        txt = txt .. " " .. tostring(v.ObjectText or "") .. " " .. tostring(v.ActionText or "")
    end)
    local low = txt:lower()
    local n = normName(txt)
    if low:find("berry", 1, true) or hasAny(n, BERRY_FLAVORS) or n:find("orange", 1, true) then
        return true
    end
    local par = v.Parent
    for _ = 1, 4 do
        if not par or par == workspace then break end
        if berryFlavor(par.Name) ~= nil or berryContainerName(par.Name) then return true end
        par = par.Parent
    end
    return false
end

local function berryPickPart(v)
    if not v then return nil end
    if v:IsA("BasePart") then return v end
    local ok, desc = pcall(function() return v:GetDescendants() end)
    if ok and desc then
        for _, d in ipairs(desc) do
            if d:IsA("BasePart") then
                local hasPr, hasCd = false, false
                pcall(function()
                    hasPr = d:FindFirstChildWhichIsA("ProximityPrompt", false) ~= nil
                    hasCd = d:FindFirstChildWhichIsA("ClickDetector", false) ~= nil
                end)
                if hasPr or hasCd then return d end
            end
        end
    end
    return pickPart(v, { "Berry", "Fruit", "Handle", "Hitbox", "Main", "Mesh" })
end

local function berryDisplayName(v)
    local name = tostring(v.Name)
    local n = normName(name)
    local containerFallback = nil
    if n ~= "" and not BERRY_GENERIC_NAMES[n] and not tonumber(name) then
        if not berryContainerName(name) then return name end
        containerFallback = name
    end
    local par = v.Parent
    for _ = 1, 6 do
        if not par or par == workspace then break end
        local pn = normName(par.Name)
        if pn ~= "" and not BERRY_GENERIC_NAMES[pn] and not tonumber(par.Name) then
            if not berryContainerName(par.Name) then return par.Name end
            containerFallback = containerFallback or par.Name
        end
        par = par.Parent
    end
    if containerFallback then return containerFallback end
    local f = berryFlavor(name)
    if f and f ~= "berry" and f ~= "berries" then
        if BERRY_NORM[f] then return f end
    end
    return "Berry"
end

berryDiag = { raw = 0, rawSample = {}, accepted = 0 }

function scanBerries()
    -- 1) Собираем объекты и все ProximityPrompt, в тексте/родителях которых есть ягода.
    local objs, promptMap = {}, {}
    local raw, rawSample, rawSeen = 0, {}, {}
    local myCh = p.Character
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") then
            if not (myCh and v:IsDescendantOf(myCh)) then
                local okP, match = pcall(berryPromptMatches, v)
                if okP and match then
                    local node = v.Parent
                    for _ = 1, 3 do
                        if not node or node == workspace then break end
                        if berryIsObj(node) then promptMap[node] = true end
                        node = node.Parent
                    end
                end
            end
        elseif berryIsObj(v) then
            if not (myCh and v:IsDescendantOf(myCh)) then
                objs[#objs + 1] = v
                local nm = tostring(v.Name)
                if nm ~= "" and (nm:lower():find("berry", 1, true) or berryFlavor(nm) ~= nil) then
                    raw = raw + 1
                    if #rawSample < 8 and not rawSeen[nm] then
                        rawSeen[nm] = true
                        rawSample[#rawSample + 1] = nm
                    end
                end
            end
        end
    end

    -- 2) Кандидаты и их приоритет:
    --    1 — точный аромат ("Green Toad Berry"/"Green Toad") не внутри куста;
    --    2 — объект с ProximityPrompt/ClickDetector (даже если имя нестандартное);
    --    3 — ягода/часть внутри контейнера с "berry" (BerryBush, Berries, ...);
    --    4 — сам куст/дерево/контейнер (запасной вариант, если внутри ничего не нашли).
    local cand = {}
    for _, v in ipairs(objs) do
        local low = tostring(v.Name):lower()
        if low ~= "" and not hasAny(low, BERRY_HARD_BAD_OWN) then
            local promptHit = promptMap[v] == true
            local flav = berryFlavor(v.Name)
            local inside = insideBerryAncestor(v)
            if promptHit or flav ~= nil or inside then
                local specific = berrySpecific(v.Name)
                local hardAnc = berryBadAncestor(v)
                if promptHit or not hardAnc or specific then
                    local container = berryContainerName(v.Name)
                    local decor = container or hasAny(low, BERRY_DECOR)
                    local hasInteract = promptHit
                    if not hasInteract and (flav ~= nil or inside) then
                        local okI, hit = pcall(function()
                            return v:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
                                or v:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
                        end)
                        hasInteract = okI and hit == true
                    end
                    local tier = nil
                    if promptHit then tier = 2 end
                    if specific and not decor then
                        tier = 1
                    elseif flav ~= nil then
                        if decor then
                            tier = tier or 4
                        else
                            tier = tier or 3
                        end
                    elseif inside then
                        if not hasAny(low, BERRY_JUNK_CHILD) then
                            if decor then
                                tier = tier or 4
                            else
                                tier = tier or (hasInteract and 2 or 3)
                            end
                        end
                    end
                    if tier and not hasAny(low, BERRY_JUNK_CHILD) then
                        cand[#cand + 1] = { v = v, depth = depthOf(v), tier = tier }
                    end
                end
            end
        end
    end

    -- 3) Отбор без дублей: конкретная ягода важнее куста/контейнера,
    --    родитель важнее своей части, если это один и тот же объект.
    table.sort(cand, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        if a.depth ~= b.depth then return a.depth < b.depth end
        return #tostring(a.v.Name) > #tostring(b.v.Name)
    end)
    local o, final = {}, {}
    for _, c in ipairs(cand) do
        local v = c.v
        if v.Parent and not final[v] then
            local skip = false
            local par = v.Parent
            for _ = 1, 8 do
                if not par or par == workspace then break end
                if final[par] then skip = true break end
                par = par.Parent
            end
            if not skip then
                -- если внутри этого объекта уже выбрана более точная ягода — контейнер не берём
                for sel in pairs(final) do
                    if sel ~= v and sel:IsDescendantOf(v) then
                        skip = true
                        break
                    end
                end
            end
            if not skip then
                local pt = berryPickPart(v)
                if pt then
                    final[v] = true
                    o[#o + 1] = { obj = v, part = pt, name = berryDisplayName(v) }
                end
            end
        end
    end
    berryDiag.raw = raw
    berryDiag.rawSample = rawSample
    berryDiag.accepted = #o
    return o
end
function berries(force) return cached("berries", 1.5, scanBerries, force) end
end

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
local function getCommE()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommE") or nil
end
-- FireServer на CommE (Ken вкл/выкл идёт через CommE:FireServer("Ken", true/false),
-- как в референс-скрипте; CommF_ с "Ken" на текущих серверах часто игнорируется).
local function fireCommE(...)
    local c = getCommE()
    if not c then return false end
    local a = { ... }
    local ok = pcall(function() c:FireServer(unpack(a)) end)
    return ok
end
local function attrBool(obj, key)
    if not obj then return nil end
    local ok, v = pcall(function() return obj:GetAttribute(key) end)
    if ok and type(v) == "boolean" then return v end
    return nil
end
-- Атрибуты KenActive / BusoEnabled выставляет сама игра: true — хали активно,
-- false — выключено, nil — атрибута нет (состояние неизвестно).
local function hakiActive(kind)
    local ch = p.Character
    local key = (kind == "Ken") and "KenActive" or "BusoEnabled"
    local a, b = attrBool(p, key), attrBool(ch, key)
    if a == true or b == true then return true end
    if a == false or b == false then return false end
    return nil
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
    -- Kill Aura по игрокам: только когда включены и Aura, и PvP-режим
    if S.Aura and C.PvP then
        for _, pl in ipairs(Players:GetPlayers()) do
            if validPlayer(pl) then
                local ch = pl.Character
                local r = ch and ch:FindFirstChild("HumanoidRootPart")
                if r and r:IsA("BasePart") then
                    local d = (r.Position - hpos).Magnitude
                    if d <= auraLim then
                        out[#out + 1] = {
                            player = pl, r = r, d = d, boss = false,
                            farm = false, aura = true, isPlayer = true
                        }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if wantBoss and a.boss ~= b.boss then return a.boss end
        if a.farm ~= b.farm then return a.farm end
        local ap, bp = a.isPlayer == true, b.isPlayer == true
        if ap ~= bp then return not ap end
        return a.d < b.d
    end)
    return out
end

-- ===== TP + ПРИОРИТЕТЫ НАВИГАЦИИ =====
local PRIO = { chest = 8, berry = 8, farm = 5, boss = 5, gift = 9, combat = 7, manual = 10 }
local tpGoal, tpUntil, tpRetry = nil, 0, 0
local nav = { owner = nil, untilT = 0, priority = 0 }

local function navAllowed(owner, priority, now)
    if not owner then return true end
    if now < nav.untilT and nav.owner ~= owner and (nav.priority or 0) >= priority then
        return false
    end
    return true
end

-- TP-подготовка из референса: НЕ анкорим персонажа (Blox Fruits после анкора
-- отклоняет удары), обнуляем скорости, снимаем PlatformStand/Sit и на время
-- перелёта отключаем коллизии, чтобы не застревать в геометрии.
local tpSavedCol = {}
local function tpPrep(h)
    local ch = p.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    pcall(function()
        h.Anchored = false
        h.AssemblyLinearVelocity = Vector3.zero
        h.AssemblyAngularVelocity = Vector3.zero
        if hum then
            hum.PlatformStand = false
            hum.Sit = false
        end
        if ch and not S.NC then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") then
                    if tpSavedCol[part] == nil then tpSavedCol[part] = part.CanCollide end
                    if part.CanCollide then part.CanCollide = false end
                end
            end
        end
    end)
end

local function tpRestore()
    for part, c in pairs(tpSavedCol) do
        if part.Parent then pcall(function() part.CanCollide = c end) end
    end
    table.clear(tpSavedCol)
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
    local rot = goal - goal.Position
    local dist = (goal.Position - h.Position).Magnitude
    tpPrep(h)
    if dist > 300 or force then
        local n = math.clamp(math.ceil(dist / 350), 1, 6)
        local from = h.Position
        for i = 1, n do
            if not alive() then tpRestore() return false end
            local hh = hrp()
            if not hh then tpRestore() return false end
            local pos = from:Lerp(goal.Position, i / n)
            hh.Anchored = false
            hh.AssemblyLinearVelocity = Vector3.zero
            hh.CFrame = CFrame.new(pos) * rot
            if C.ServerTP and i == n then pcall(invoke, "Teleport", CFrame.new(pos) * rot) end
            task.wait(0.04)
        end
    else
        h.Anchored = false
        h.AssemblyLinearVelocity = Vector3.zero
        h.CFrame = goal
        if C.ServerTP then pcall(invoke, "Teleport", goal) end
    end
    if C.AntiRubber then
        tpGoal, tpUntil = goal, tick() + 0.9
    end
    -- вернуть коллизии после перелёта (не мгновенно, чтобы не застрять на выходе)
    task.delay(0.4, function()
        if not alive() then return end
        tpRestore()
    end)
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
    glider = true, balloon = true, horn = true, flute = true, drum = true, cup = true
}

-- Удочка перехватывает RegisterAttack (удар не проходит), а рейд-чип нельзя
-- экипировать как оружие — оба исключаем из выбора и снимаем перед ударом.
local function isFishingRod(t)
    if not t then return false end
    local tip = t.ToolTip and tostring(t.ToolTip) or ""
    if tip:find("Fishing", 1, true) or tip:find("Rod", 1, true) then return true end
    return tostring(t.Name):find("Rod", 1, true) ~= nil
end

local function isRaidChip(t)
    return t ~= nil and tostring(t.Name):find("Microchip", 1, true) ~= nil
end

-- Предметы-утилиты (бинокль, Cup и т.п.) не оружие: в руках они мешают M1,
-- поэтому перед ударом снимаются, как удочка/рейд-чип.
local function isUtilityTool(t)
    return t ~= nil and UTILITY[normName(t.Name)] == true
end

local function toolText(t)
    return (t.Name .. " " .. tostring(t.ToolTip or "")):lower()
end

local function toolKind(t)
    if not t then return "Other" end
    if isFishingRod(t) or isRaidChip(t) then return "Other" end
    if UTILITY[normName(t.Name)] then return "Other" end
    local tip = tostring(t.ToolTip or ""):lower()
    -- Blox Fruits сам помечает тип инструмента в ToolTip: "Sword"/"Melee"/"Gun"/"Blox Fruit"
    if tip == "blox fruit" then return "Fruit" end
    if tip == "sword" then return "Sword" end
    if tip == "melee" then return "Melee" end
    if tip == "gun" then return "Gun" end
    -- фрукт также опознаётся по атрибуту OriginalName вида "Flame-Fruit" (референс)
    local okO, orig = pcall(function() return t:GetAttribute("OriginalName") end)
    if okO and type(orig) == "string" and orig:find("-", 1, true) then return "Fruit" end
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
    if isFishingRod(t) or isRaidChip(t) then return -1 end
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
            if not UTILITY[normName(t.Name)] and not isFishingRod(t) and not isRaidChip(t) then
                best, bs = t, 0
                break
            end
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
    local cur = ch:FindFirstChildOfClass("Tool")
    -- Удочка/рейд-чип в руках ломают удары — снимаем их сразу.
    if cur and (isFishingRod(cur) or isRaidChip(cur)) then
        pcall(function() hum:UnequipTools() end)
        cur = nil
        if force then
            -- даём кадр на снятие, затем наденем нормальное оружие
            task.wait(0.05)
        end
    end
    local best, sc = bestTool()
    if not best or sc < 0 then return end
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
    if t and (isFishingRod(t) or isRaidChip(t) or isUtilityTool(t)) then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:UnequipTools() end) end
        t = nil
    end
    if not t then
        ensureEquip(true)
        t = ch:FindFirstChildOfClass("Tool")
    end
    if not t or isFishingRod(t) or isRaidChip(t) or isUtilityTool(t) then
        -- нет оружия/стиля в руках (например, базовый Combat без Tool) —
        -- бьём обычным M1 (клик мышью), чтобы бой не останавливался
        if pos then aimAt(pos) end
        if waitFrame and pos then
            pcall(function() RunService.RenderStepped:Wait() end)
        end
        clickAt(pos)
        return true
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

-- ===== УДАР ЧЕРЕЗ Modules.Net (референс: RE/RegisterAttack + RE/RegisterHit) =====
-- RegisterHit принимает (part, {}, nil, hitId), где hitId — настоящий идентификатор,
-- перехваченный из клиентского RegisterHit (см. GUARD.lastHitId в хуке __namecall).
-- Пока hitId не поймали — не шлём (сервер всё равно отклонит), работает обычный Activate.
local netCombo = 0
local function netReady()
    if not C.NetHit then return false end
    local ra, rh = hitEvents()
    return (ra ~= nil and rh ~= nil and GUARD.lastHitId ~= nil)
end

local function netAttackMany(parts)
    if not C.NetHit or not parts or #parts == 0 then return 0 end
    local ra, rh = hitEvents()
    if not (ra and rh) or not GUARD.lastHitId then return 0 end
    local ch = p.Character
    local eq = ch and ch:FindFirstChildOfClass("Tool")
    if eq and (isFishingRod(eq) or isRaidChip(eq) or isUtilityTool(eq)) then return 0 end
    local hitId = GUARD.lastHitId
    netCombo = (netCombo % 4) + 1
    local ok, cnt = pcall(function()
        ra:FireServer(0.4, netCombo)
        local n = 0
        for _, part in ipairs(parts) do
            if part and part.Parent then
                rh:FireServer(part, {}, nil, hitId)
                n = n + 1
            end
        end
        return n
    end)
    return (ok and tonumber(cnt)) or 0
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

-- ===== УМЕНЬШЕНИЕ СВОЕГО ХИТБОКСА (Hitbox Reducer) =====
-- Сжимаем BasePart'ы персонажа (без аксессуаров): мобовые удары/касания по
-- уменьшенной модели чаще проходят мимо. Оригинальные размеры запоминаем и
-- возвращаем при выключении тоггла / респавне / выгрузке скрипта.
local hitboxSaved = setmetatable({}, { __mode = "k" })
local function hitboxScaleNow()
    return math.clamp(tonumber(C.HitboxScale) or 0.5, 0.2, 1)
end
-- Только части тела персонажа: не трогаем надетый инструмент (Tool) и аксессуары,
-- иначе уменьшался бы Handle оружия/рыбы и ломалась бы экипировка.
local function hitboxBodyPart(v, ch)
    local par = v.Parent
    while par and par ~= ch do
        if par:IsA("Accessory") or par:IsA("Tool") then return false end
        par = par.Parent
    end
    return par == ch
end
local function updateHitbox(turnOff)
    local ch = p.Character
    if ch then
        local f = hitboxScaleNow()
        for _, v in ipairs(ch:GetDescendants()) do
            if v:IsA("BasePart") and hitboxBodyPart(v, ch) then
                local orig = hitboxSaved[v]
                if orig or not turnOff then
                    if not orig then
                        orig = v.Size
                        hitboxSaved[v] = orig
                    end
                    local want = orig
                    if not turnOff then
                        want = Vector3.new(orig.X * f, orig.Y * f, orig.Z * f)
                    end
                    if v.Size ~= want then pcall(function() v.Size = want end) end
                end
            end
        end
    end
    if turnOff then table.clear(hitboxSaved) end
end
if C.SmallHitbox then pcall(updateHitbox, false) end
guard("hitbox", function()
    while alive() do
        task.wait(0.35)
        if not alive() then break end
        if C.SmallHitbox then
            pcall(updateHitbox, false)
        elseif next(hitboxSaved) ~= nil then
            pcall(updateHitbox, true)
        end
    end
end)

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
-- анти-смерть: пока retreating == true, бой/магнит/сбор ждут, персонаж висит в безопасной точке и лечится
local retreating = false
-- магнит держит мобов в куче: пока now < magnetUntil, бой не кружит вокруг цели
local magnetUntil = 0
-- Air Camp: бой сейчас реально висит над целью (для HUD/диагностики и удержания позиции)
local hoverNow, hoverDest, hoverLook, hoverTick = false, nil, nil, 0
-- высота «пола» под текущей целью: якорь для магнита, чтобы он не поднимал мобов к потолку
local hoverBase, hoverBaseY = nil, nil
-- приоритет сбора (сундуки/ягоды): бой и move-loop ждут, пока now < lootUntil
local lootUntil, lootOwner = 0, nil
local function lootBusy(owner, now)
    now = now or tick()
    return now < lootUntil and lootOwner ~= owner
end
local function lootClaim(owner, t)
    lootOwner = owner
    lootUntil = tick() + (t or 1.0)
end

-- Ягоды, которые не удалось собрать с 3 попыток, временно пропускаем (общий список
-- для сборщика ягод и для сундуков, чтобы сундук не пытался открыть тот же объект).
local berrySkip, berryTries = {}, {}
local function hasNearbyBerry(h)
    if not S.Berry or not h then return false end
    local now = tick()
    for _, b in ipairs(berries()) do
        if b.part and b.part.Parent and not (berrySkip[b.obj] and now < berrySkip[b.obj]) then
            if (b.part.Position - h.Position).Magnitude <= C.BerryR then return true end
        end
    end
    return false
end

-- Чтение флагов Ken/Buso: сначала Character (HasBuso/HasKen — BoolValue или эффект),
-- затем PlayerData/Data, затем атрибуты. nil = состояние неизвестно (тогда не спамим).
local function flagState(name)
    -- 1) атрибуты игры (KenActive / BusoEnabled) — приоритетный источник, как в референсе
    local ha = hakiActive(name)
    if ha ~= nil then return ha end
    local ch = p.Character
    if ch then
        for _, n in ipairs({ "Has" .. name, name }) do
            local node = ch:FindFirstChild(n)
            if node then
                if node:IsA("BoolValue") then return node.Value end
                return true
            end
        end
        local ok, a = pcall(function() return ch:GetAttribute("Has" .. name) end)
        if ok and type(a) == "boolean" then return a end
        local ok2, a2 = pcall(function() return ch:GetAttribute(name) end)
        if ok2 and type(a2) == "boolean" then return a2 end
    end
    local v = statValue(name)
    if v ~= nil then
        if type(v) == "boolean" then return v end
        if type(v) == "number" then return v > 0 end
        if type(v) == "string" then
            local l = v:lower()
            if l == "true" or l == "1" then return true end
            if l == "false" or l == "0" then return false end
        end
    end
    return nil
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

local function interactRoots(obj, part)
    local roots, seen = {}, {}
    local function add(x)
        if x and not seen[x] then
            seen[x] = true
            roots[#roots + 1] = x
        end
    end
    add(part)
    add(obj)
    -- Если выбранной ягодой оказалась часть модели, смотрим ещё и родителя-модель:
    -- ProximityPrompt/ClickDetector часто висит на модели, а не на самой части.
    -- Папки и чужие большие модели не сканируем.
    if obj and obj:IsA("BasePart") then
        local par = obj.Parent
        for _ = 1, 2 do
            if not par or par == workspace or par:IsA("Folder") then break end
            local pp = par.Parent
            local related = berryContainerName(par.Name) or berryFlavor(par.Name) ~= nil
            if not related and pp and pp ~= workspace then
                related = berryContainerName(pp.Name) or berryFlavor(pp.Name) ~= nil
            end
            if not related then break end
            add(par)
            par = par.Parent
        end
    end
    return roots
end

local function findNear(obj, part, className)
    for _, root in ipairs(interactRoots(obj, part)) do
        local ok, found = pcall(function()
            if root:IsA(className) then return root end
            return root:FindFirstChildWhichIsA(className, true)
        end)
        if ok and found then return found end
    end
    return nil
end

local function fireProximity(obj, part)
    local pr = findNear(obj, part, "ProximityPrompt")
    if not pr then return false end
    pcall(function()
        pr.HoldDuration = 0
        pr.RequiresLineOfSight = false
        if pr.MaxActivationDistance < 50 then pr.MaxActivationDistance = 50 end
    end)
    if fireproximityprompt then pcall(fireproximityprompt, pr) end
    pcall(function() pr:InputHoldBegin() end)
    pcall(function() pr:InputHoldEnd() end)
    return true
end

-- Максимально полный сбор ягоды: ClickDetector + ProximityPrompt + Touch.
local function collectBerry(b, h)
    if not b then return false end
    local obj, part = b.obj, b.part
    if not part or not part.Parent then return false end
    local okAny = false
    local cd = findNear(obj, part, "ClickDetector")
    if cd and fireclickdetector then
        pcall(fireclickdetector, cd)
        okAny = true
    end
    if fireProximity(obj, part) then okAny = true end
    if h then
        local okT = pcall(function()
            firetouchinterest(h, part, 0)
            firetouchinterest(h, part, 1)
        end)
        if okT then okAny = true end
    end
    return okAny
end

guard("combat", function()
    local lastSkill, lastAtk, lastEngageTp = 0, 0, 0
    local orbitDir, orbitFlipT = 1, 0
    local lastHp = nil
    local atkIdx = 0
    local stabilizeUntil = 0
    local evadeUntil = 0
    local walking, lastWalk = false, 0
    local retreatStart, retreatPos, retreatHome = 0, nil, nil
    local retreatCool = 0
    local lastKenCheck, lastBusoCheck, kenNext, busoNext = 0, 0, 0, 0
    local kenUnknownTried, busoUnknownTried = false, false
    -- Контроль боя: если Air Camp/Net-удары не наносят урон, временно дерёмся в упор.
    local prevHover = false
    local hoverSince = 0
    local netGroundUntil = 0
    local hpRef, hpSeen, hpSeenT = nil, nil, 0
    local wRef = nil
    while alive() do
        task.wait(C.Delay)
        local now = tick()
        local h = hrp()
        local ch = p.Character
        local human = ch and ch:FindFirstChildOfClass("Humanoid")
        if not h or not human or human.Health <= 0 then
            lastHp = nil
            prevHover = false
            hoverSince = 0
            hoverNow, hoverDest, hoverLook, hoverBase, hoverBaseY = false, nil, nil, nil, nil
            continue
        end
        prevHover = hoverNow
        -- сбрасываем Air Camp на каждой итерации; ветка полёта над целью выставит заново
        hoverNow, hoverDest, hoverLook, hoverBase, hoverBaseY = false, nil, nil, nil, nil

        -- Auto Haki: Ken/Buso не просто «включить один раз», а поддерживать включёнными.
        -- Если состояние известно и флаг false — включаем; если неизвестно — один раз
        -- за жизнь (после респавна hakiOn сбрасывается и включаем заново).
        if S.Haki then
            if not hakiOn then
                hakiOn = true
                lastKenCheck, lastBusoCheck, kenNext, busoNext = 0, 0, 0, 0
                kenUnknownTried, busoUnknownTried = false, false
            end
            if now - lastKenCheck > 0.7 then
                lastKenCheck = now
                if now >= kenNext then
                    local k = flagState("Ken")
                    if k == true then
                        kenUnknownTried = true
                    elseif k == false or (k == nil and not kenUnknownTried) then
                        if k == nil then kenUnknownTried = true end
                        kenNext = now + (k == false and 3 or 15)
                        if not fireCommE("Ken", true) then pcall(invoke, "Ken", true) end
                    end
                end
            end
            if now - lastBusoCheck > 1.2 then
                lastBusoCheck = now
                if now >= busoNext then
                    local b = flagState("Buso")
                    if b == true then
                        busoUnknownTried = true
                    elseif b == false or (b == nil and not busoUnknownTried) then
                        if b == nil then busoUnknownTried = true end
                        busoNext = now + (b == false and 2.5 or 15)
                        pcall(invoke, "Buso")
                    end
                end
            end
        else
            if hakiOn then
                hakiOn = false
                -- выключаем Ken, если он горел, чтобы не жрал энергию впустую
                if hakiActive("Ken") == true then pcall(fireCommE, "Ken", false) end
            end
        end

        -- анти-стан / анти-рэгдолл (как в референсе: PlatformStand=false + сброс
        -- атрибутов Stun/Stunned, которые игра ставит при стане)
        if C.Combat then
            pcall(function()
                local st = human:GetState()
                if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown
                    or st == Enum.HumanoidStateType.PlatformStanding or st == Enum.HumanoidStateType.Physics then
                    human.PlatformStand = false
                    human:ChangeState(Enum.HumanoidStateType.Running)
                end
            end)
            if ch then
                for _, a in ipairs({ "Stun", "Stunned" }) do
                    if attrBool(ch, a) == true then pcall(function() ch:SetAttribute(a, false) end) end
                end
            end
        end

        -- ===== АНТИ-СМЕРТЬ В БОЮ =====
        -- В активном бою (фарм/аура/босс) при HP <= порога или резком крупном ударе
        -- уходим высоко в сторону и ждём лечения (мобы/магнит/сбор в это время не
        -- работают). Если все боевые режимы выключены — отход отменяется.
        local maxHpNow = math.max(human.MaxHealth, 1)
        local hposNow = h.Position
        local hpFracNow = human.Health / maxHpNow
        local hpDropFrac = 0
        if lastHp and lastHp > human.Health then
            hpDropFrac = (lastHp - human.Health) / maxHpNow
        end
        local farmWanted = (S.Farm or S.Air) and farmAllowed()
        local active = farmWanted or S.Aura or S.Boss
        if not active and retreating then
            -- все боевые режимы выключены — отменяем отход и возвращаем персонажа на место
            local backHome = retreatHome
            retreating, retreatStart, retreatPos, retreatHome = false, 0, nil, nil
            combatFleeUntil = 0
            retreatCool = 0
            lastHp = nil
            if backHome then
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.zero
                    h.CFrame = CFrame.new(backHome)
                end)
            end
        end
        if not C.Survive and retreating then
            retreating, retreatStart, retreatPos, retreatHome = false, 0, nil, nil
            combatFleeUntil = 0
            retreatCool = 0
        end
        if C.Survive then
            -- лечимся до порога+25% (а не до 90%, иначе бой надолго встаёт), максимум 20с
            local healFrac = math.clamp((tonumber(C.RetreatHP) or 30) / 100 + 0.25, 0.45, 0.85)
            if retreating then
                if hpFracNow >= healFrac or now - retreatStart > 20 then
                    local timedOut = hpFracNow < healFrac
                    local backHome = retreatHome
                    retreating, retreatStart, retreatPos, retreatHome = false, 0, nil, nil
                    combatFleeUntil = 0
                    lastHp = nil
                    evadeUntil = 0
                    if timedOut then retreatCool = now + 6 end
                    if backHome then
                        pcall(function()
                            h.AssemblyLinearVelocity = Vector3.zero
                            h.CFrame = CFrame.new(backHome)
                        end)
                        if C.AntiRubber and not S.Fly then
                            tpGoal, tpUntil = CFrame.new(backHome), tick() + 0.45
                        end
                    end
                    log(string.format("возврат в бой (HP %d%%%s)", math.floor(hpFracNow * 100),
                        timedOut and ", таймаут отхода" or ""))
                else
                    if walking then walking = false; stopWalk() end
                    tpGoal = nil
                    combatFleeUntil = now + 0.35
                    combatBusyUntil = now + 0.5
                    pcall(function()
                        h.AssemblyLinearVelocity = Vector3.zero
                        h.CFrame = CFrame.new(retreatPos)
                    end)
                    continue
                end
            elseif active and now >= retreatCool
                    and (hpFracNow * 100 <= (tonumber(C.RetreatHP) or 30)
                        or (hpDropFrac >= 0.24 and hpFracNow <= 0.65)) then
                retreating = true
                retreatStart = now
                retreatHome = Vector3.new(hposNow.X, hposNow.Y + 10, hposNow.Z)
                retreatPos = Vector3.new(hposNow.X + 650, hposNow.Y + 420, hposNow.Z + 650)
                magnetUntil = 0
                evadeUntil = 0
                lastHp = nil
                if walking then walking = false; stopWalk() end
                tpGoal = nil
                combatFleeUntil = now + 0.35
                combatBusyUntil = now + 0.5
                pcall(function()
                    h.AssemblyLinearVelocity = Vector3.zero
                    h.CFrame = CFrame.new(retreatPos)
                end)
                log(string.format("HP %d%% (урон %.0f%%) — безопасный отход",
                    math.floor(hpFracNow * 100), hpDropFrac * 100))
                continue
            end
        end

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

        -- Пауза боя на сбор (сундук/ягода) или свип подарков
        if giftBusy or now < lootUntil then
            if walking then walking = false; stopWalk() end
            lastHp = human.Health
            continue
        end

        local flying = S.Fly
        ensureEquip()
        -- при смене оружия старый hitId мог устареть: сбрасываем, чтобы следующий
        -- обычный удар в упор заново поймал свежий hitId (хук перехватит RegisterHit)
        local curTool = ch:FindFirstChildOfClass("Tool")
        if curTool ~= wRef then
            wRef = curTool
            if curTool then GUARD.lastHitId = nil end
        end
        local kind = equippedKind()
        local atkR = attackRange(kind)
        local orbitR = orbitDistance(kind)

        local list = targetList()
        local usable = {}
        for _, t in ipairs(list) do
            -- validTarget: моб (validMob) ИЛИ игрок (validPlayer — не друг/Cup/тим/игнор)
            if t.r and t.r.Parent and validTarget(t) then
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
        -- ===== Контроль урона: Air Camp/Net-удары не должны «застрять» без урона =====
        -- Если висим над целью дольше 1.6с, а её HP не падает — значит Net-удары
        -- сервер не принимает: на 8с возвращаемся к обычным ударам в упор (Activate),
        -- которые заодно обновят hitId. Потом снова пробуем Air Camp.
        local thum = nil
        if target.m then
            thum = target.m:FindFirstChildOfClass("Humanoid")
        elseif target.player and target.player.Character then
            thum = target.player.Character:FindFirstChildOfClass("Humanoid")
        end
        if thum and thum.Health > 0 then
            if hpRef ~= thum then
                hpRef, hpSeen, hpSeenT = thum, thum.Health, now
            elseif thum.Health < hpSeen - 0.05 then
                hpSeen, hpSeenT = thum.Health, now
            elseif thum.Health > hpSeen + 0.05 then
                hpSeen = thum.Health
            end
        end
        if prevHover then
            if hoverSince == 0 then hoverSince = now end
            if now - math.max(hoverSince, hpSeenT) > 1.6 then
                netGroundUntil = now + 8
                hoverSince = 0
                log("Air Camp: нет урона — обычные удары в упор (8с)")
            end
        else
            hoverSince = 0
        end
        local tpos = target.r.Position
        local hpos = h.Position
        local dist = (tpos - hpos).Magnitude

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

        -- Для ближнего боя в воздухе опускаемся ниже: на высоте 10+ st
        -- хитбокс Melee/Sword физически не достаёт до моба.
        local airY = 0
        if S.Air then
            if kind == "Gun" or kind == "Fruit" then airY = C.AirH else airY = 3 end
        end
        local dx, dz = tpos.X - hpos.X, tpos.Z - hpos.Z
        local flatDist = math.sqrt(dx * dx + dz * dz)
        local approach = orbitR + 1.2

        -- Air Camp: висеть над целью и бить её через увеличенный радиус (Net-удары).
        -- Включаем только когда реально можем достать: (1) hitId уже пойман (netReady)
        -- или оружие дальнобойное (Gun/Fruit), и (2) увеличенного радиуса хватает
        -- дотянуться до цели с высоты полёта. Пока hitId не пойман — работаем как
        -- обычно (подходим в упор и бьём Activate), чтобы клиент игры сам выдал RegisterHit.
        local hovH = math.clamp(tonumber(C.HoverH) or 12, 3, 60)
        local hoverReach = atkR
        if C.NetHit then
            hoverReach = math.max(hoverReach, tonumber(C.HitR) or 0)
            if S.Aura then hoverReach = math.max(hoverReach, C.AuraR - 2) end
        end
        local canHover = (not flying) and (now >= evadeUntil) and (now >= stabilizeUntil) and C.Hover
            and now >= netGroundUntil
            and hoverReach >= hovH + 3
            and flatDist <= math.max(approach + 1, 10)
            and (netReady() or kind == "Gun" or kind == "Fruit")

        if flying or now < evadeUntil then
            if walking then walking = false; stopWalk() end
            aimAt(tpos)
        elseif canHover then
            if walking then walking = false; stopWalk() end
            tpGoal = nil
            -- Чуть в стороне по горизонтали, чтобы CFrame.lookAt не вырождался
            -- (строго вертикальный взгляд вниз ломает ориентацию).
            local off = Vector3.new(hpos.X - tpos.X, 0, hpos.Z - tpos.Z)
            if off.Magnitude < 0.5 then off = Vector3.new(0, 0, 2.5) else off = off.Unit * 2.5 end
            local destPos = Vector3.new(tpos.X + off.X, tpos.Y + hovH, tpos.Z + off.Z)
            hoverNow, hoverDest, hoverLook, hoverTick = true, destPos, tpos, tick()
            hoverBase, hoverBaseY = target.r, tpos.Y
            pcall(function()
                h.AssemblyLinearVelocity = Vector3.zero
                h.CFrame = CFrame.new(destPos)
            end)
            aimAt(tpos)
            hpos = h.Position
            dist = (tpos - hpos).Magnitude
            flatDist = 2.5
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
            elseif C.Combat and now >= magnetUntil then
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

        -- Удар: ОДИН цикл за C.AtkCd. Сначала Activate по цели в реальной дальности
        -- оружия (заодно игра шлёт свой RegisterHit → перехват свежего hitId), затем,
        -- если hitId уже пойман, добиваем ВСЕ цели в увеличенном радиусе через
        -- RE/RegisterAttack + RE/RegisterHit (attackMany из референса): так Kill Aura
        -- задевает сразу и мобов, и игроков, а «увеличенный радиус атаки» (C.HitR)
        -- позволяет доставать цели с высоты (Air Camp) и издалека.
        now = tick()
        if now >= stabilizeUntil and now - lastAtk >= C.AtkCd then
            local hitList, netList = {}, {}
            local hp = h.Position
            local reach = math.max(atkR, tonumber(C.HitR) or atkR)
            if S.Aura then reach = math.max(reach, C.AuraR - 2) end
            for _, t in ipairs(usable) do
                if t.r and t.r.Parent and validTarget(t) then
                    local tp2 = t.r.Position
                    local d3 = (tp2 - hp).Magnitude
                    local ok2 = d3 <= atkR
                    if ok2 and kind ~= "Gun" and kind ~= "Fruit" then
                        ok2 = math.abs(tp2.Y - hp.Y) <= atkR - 1
                    end
                    if ok2 then hitList[#hitList + 1] = t end
                    -- увеличенный радиус (C.HitR) / аура; не больше 12 целей за цикл,
                    -- чтобы не спамить RegisterHit в толпе
                    if d3 <= reach and #netList < 12 then netList[#netList + 1] = t.r end
                end
            end
            local focus = nil
            if #hitList > 0 then
                atkIdx = (atkIdx % #hitList) + 1
                local t = hitList[atkIdx]
                focus = t.r.Position
                lastAtk = now
                attack(focus, true)
            end
            if C.NetHit and #netList > 0 and netReady() then
                if netAttackMany(netList) > 0 then
                    lastAtk = now
                    focus = focus or netList[1].Position
                end
            end
            if focus and C.Skills and now - lastSkill >= C.SkillCd then
                lastSkill = now
                local fp = focus
                task.spawn(function() pcall(useSkills, fp) end)
            end
        end
    end
end)

-- ===== МАГНИТ МОБОВ =====
-- Стягивает до C.MagnetMax мобов в кучу ПЕРЕД игроком, чтобы один удар/скилл
-- задевал сразу несколько. Двигаем только тех мобов, которыми реально владеет
-- клиент (или удалось забрать сетевое владение), иначе это был бы визуальный
-- обман и удары шли бы мимо.
local function mobRoot(m)
    local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("HumanoidRootPart", true)
    if r and r:IsA("BasePart") then return r end
    return nil
end

local function canMoveMob(r)
    if not r or not r.Parent or r.Anchored then return false end
    pcall(function() r:SetNetworkOwner(p) end)
    local ok, owner = pcall(function() return r:GetNetworkOwner() end)
    if ok then return owner == p end
    -- API недоступен в executor'е — полагаемся на авто-владение Roblox (как старый magnet)
    return true
end

guard("magnet", function()
    local ownCache = {}
    while alive() do
        task.wait(0.11)
        local now = tick()
        local h = hrp()
        if not C.Magnet or not h or giftBusy or retreating or S.Fly then continue end
        if now < lootUntil or now < combatFleeUntil then continue end
        local farmWanted = (S.Farm or S.Air) and farmAllowed()
        if not (farmWanted or S.Aura or S.Boss) then continue end

        local hpos = h.Position
        local look = h.CFrame.LookVector
        look = Vector3.new(look.X, 0, look.Z)
        if look.Magnitude < 0.1 then look = Vector3.new(0, 0, 1) end
        look = look.Unit
        local right = Vector3.new(-look.Z, 0, look.X)

        local maxN = math.max(1, math.floor(tonumber(C.MagnetMax) or 6))
        local maxR = tonumber(C.MagnetR) or 120
        local pulled = 0
        for _, t in ipairs(targetList()) do
            if pulled >= maxN then break end
            local m, r = t.m, t.r
            if m and r and r.Parent and not t.boss and validMob(m) and t.d <= maxR then
                local ent = ownCache[r]
                if not ent or now - ent.t > 2.5 then
                    ent = { t = now, ok = canMoveMob(r) }
                    ownCache[r] = ent
                end
                if ent.ok then
                    local slot = pulled
                    local lat = 0
                    if slot > 0 then
                        local k = math.ceil(slot / 2)
                        lat = ((slot % 2 == 1) and k or -k) * 1.7
                    end
                    local fwd = 3.2 + (slot % 2) * 0.5
                    -- При Air Camp якорим мобов к высоте цели (hoverBaseY), а не к игроку:
                    -- иначе магнит тянул бы мобов на высоту полёта и они «улетали» за игроком.
                    local anchorY = (hoverNow and hoverBaseY) or hpos.Y
                    local dest = Vector3.new(
                        hpos.X + look.X * fwd + right.X * lat,
                        anchorY,
                        hpos.Z + look.Z * fwd + right.Z * lat
                    )
                    pcall(function()
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.AssemblyAngularVelocity = Vector3.zero
                        r.CFrame = CFrame.lookAt(dest, hpos)
                    end)
                    pulled = pulled + 1
                end
            end
        end
        if pulled > 0 then magnetUntil = tick() + 0.35 end
    end
end)

-- ===== КВЕСТ + ПЕРЕМЕЩЕНИЕ + БОСС =====
guard("move", function()
    local lastTp, lastBossTp = 0, 0
    local stuck, lastPos = 0, Vector3.new()
    local bossCycle = 0

    while alive() do
        task.wait(0.2)
        local h = hrp()
        if not h then continue end
        local now = tick()
        if retreating or now < lootUntil or now < combatFleeUntil then continue end
        local engaged = now < combatBusyUntil

        local farmWanted = (S.Farm or S.Air) and farmAllowed()
        if farmWanted and not giftBusy then
            local e = entry()
            if C.AutoQuest then ensureQuest(e) end
            -- Для перемещения берём только мобов: игроки из Kill Aura не должны
            -- уводить фарм-луп с квестовой точки.
            local mobList = {}
            for _, t in ipairs(targetList()) do
                if not t.isPlayer then mobList[#mobList + 1] = t end
            end
            if #mobList > 0 then
                local m = mobList[1]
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
                -- целей в загруженной зоне нет: идём в точную точку спавна квестового моба
                local airY = S.Air and (C.AirH + 4) or 4
                if tp(e.mobPos + Vector3.new(0, airY, 0), true, "farm", 0.2, PRIO.farm) then
                    lastTp = now
                end
            end

            if #mobList == 0 then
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

        if S.Boss and C.Bring and not giftBusy and not engaged then
            local best, bd = nil, math.huge
            for _, m in ipairs(enemies()) do
                if isBoss(m.Name) and validMob(m) then
                    local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("HumanoidRootPart", true)
                    if r then
                        local d = (r.Position - h.Position).Magnitude
                        if d < bd then best, bd = m, d end
                    end
                end
            end
            if best and bd > 60 and now - lastBossTp > 0.7 then
                local r = best:FindFirstChild("HumanoidRootPart") or best:FindFirstChild("HumanoidRootPart", true)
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
            elseif not best and now - lastBossTp > 8 then
                -- Босс ещё не заспавнен: патрулируем точки спавна своего моря,
                -- чтобы оказаться рядом в момент респавна (данные из референса).
                local pts = BOSS_SPAWNS[sea()]
                if pts and #pts > 0 then
                    bossCycle = (bossCycle % #pts) + 1
                    local sp = pts[bossCycle][2]
                    local airY = S.Air and C.AirH or 6
                    if tp(CFrame.new(sp + Vector3.new(0, airY, 0)), true, "boss", 0.2, PRIO.boss) then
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
        local now = tick()
        local h = hrp()
        if not S.Chest or not h or giftBusy or retreating then continue end
        if now < combatFleeUntil then continue end
        if lootBusy("chest", now) then continue end
        local best, bd = nil, math.huge
        for _, c in ipairs(chests()) do
            if c.part and c.part.Parent then
                local d = (c.part.Position - h.Position).Magnitude
                if d < bd and d <= C.ChestR then best, bd = c, d end
            end
        end
        if not best then continue end
        -- Забираем приоритет сбора: бой и move-loop на паузе, пока открываем сундук
        lootClaim("chest", 0.9)
        if bd > 10 then
            if not tp(best.part.CFrame + Vector3.new(0, 2, 0), nil, "chest", 0.4, PRIO.chest) then continue end
            task.wait(0.06)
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
    local skip, tries = berrySkip, berryTries
    while alive() do
        task.wait(0.35)
        local now = tick()
        local h = hrp()
        if not S.Berry or not h or giftBusy or retreating then continue end
        if now < combatFleeUntil then continue end
        if lootBusy("berry", now) then continue end
        local best, bd = nil, math.huge
        for _, b in ipairs(berries()) do
            if b.part and b.part.Parent and not (skip[b.obj] and now < skip[b.obj]) then
                local d = (b.part.Position - h.Position).Magnitude
                if d < bd and d <= C.BerryR then best, bd = b, d end
            end
        end
        if not best then continue end
        -- Ягоды важнее боя: combat/move/magnet ждут, пока lootUntil не истечёт
        lootClaim("berry", 1.1)
        if bd > 8 then
            if not tp(best.part.CFrame + Vector3.new(0, 2, 0), nil, "berry", 0.45, PRIO.berry) then
                skip[best.obj] = tick() + 1.5
                continue
            end
            task.wait(0.07)
        end
        h = hrp()
        if not h then continue end
        -- ClickDetector + ProximityPrompt + Touch, несколько раз с паузами
        collectBerry(best, h)
        task.wait(0.08)
        collectBerry(best, h)
        task.wait(0.12)
        if best.part and best.part.Parent then
            collectBerry(best, h)
            task.wait(0.15)
            if best.part and best.part.Parent then
                local o = best.obj
                tries[o] = (tries[o] or 0) + 1
                if tries[o] >= 3 then
                    skip[o] = tick() + 25
                    tries[o] = 0
                    log("ягода не собралась (пропуск 25с): " .. tostring(best.name or o.Name))
                end
            end
        end
    end
end)

-- ===== MISC =====
guard("misc", function()
    local lastFlags = 0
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

    end
end)

-- ===== АВТО-СТАТ =====
-- AddPoint через CommF_ (как в референсе). Auto — по очереди Melee/Defense,
-- иначе выбранный в UI стат. Если Points не читается из PlayerData — пробуем
-- всё равно, но реже (раз в ~5с), чтобы не спамить remote впустую.
guard("stat", function()
    local flip = false
    while alive() do
        task.wait(0.9)
        if not S.Stat then continue end
        local pts = tonumber(statValue("Points"))
        local amt = math.max(1, math.floor(tonumber(C.StatAmount) or 1))
        if pts ~= nil then
            if pts <= 0 then continue end
            if amt > pts then amt = pts end
        end
        local mode = C.StatMode
        local stat
        if not mode or mode == "Auto" then
            flip = not flip
            stat = flip and "Melee" or "Defense"
        else
            stat = mode
        end
        invoke("AddPoint", stat, amt)
        if pts == nil then task.wait(4) end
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
        elseif not busy and not retreating and (force or (left <= 25 and hourKey ~= lastGiftKey)) then
            busy = true
            giftBusy = true
            lastGiftKey = hourKey
            getgenv().GiftForce = false
            log("сбор подарков")
            pcall(notify, "Gift", "Свип подарков...", 4)

            -- 1) сначала то, что уже лежит в мире
            local list = gifts(true)
            for _, g in ipairs(list) do
                if not alive() or retreating then break end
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
                if not alive() or retreating then break end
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
-- Секция обёрнута в do..end (экспорт только нужных снаружи имён) ради лимита Luau 200 локалов.
local esp, tracers, useDrawESP, delESP
do
esp = {}
tracers = {}
local Drawing = Drawing
local drawBoxOk, drawTextOk = false, false
if Drawing then
    local ok, sq = pcall(function() return Drawing.new("Square") end)
    if ok and sq then drawBoxOk = true; pcall(function() sq:Remove() end) end
    local ok2, tx = pcall(function() return Drawing.new("Text") end)
    if ok2 and tx then drawTextOk = true; pcall(function() tx:Remove() end) end
end
useDrawESP = Drawing ~= nil and (drawBoxOk or drawTextOk)
local hlCount = 0

function delESP(o)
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
        local cap = math.max(5, tonumber(C.ESPItems) or 100)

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
        -- Лут (фрукты/ягоды/сундуки/подарки): общий лимит по дистанции,
        -- чтобы ягоды не пропадали из-за того, что лимит заняли фрукты/сундуки
        local loot = {}
        if S.EF then
            for _, row in ipairs(sortedByDist(fruits(), hpos)) do
                loot[#loot + 1] = { d = row.d, kind = "fruit", it = row.it }
            end
        end
        if S.EB then
            for _, row in ipairs(sortedByDist(berries(), hpos)) do
                loot[#loot + 1] = { d = row.d, kind = "berry", it = row.it }
            end
        end
        if S.EC then
            for _, row in ipairs(sortedByDist(chests(), hpos)) do
                loot[#loot + 1] = { d = row.d, kind = "chest", it = row.it }
            end
        end
        if S.EG then
            for _, row in ipairs(sortedByDist(gifts(), hpos)) do
                loot[#loot + 1] = { d = row.d, kind = "gift", it = row.it }
            end
        end
        if #loot > 1 then
            table.sort(loot, function(a, b) return a.d < b.d end)
        end
        for i = 1, math.min(#loot, cap) do
            local L = loot[i]
            local it = L.it
            if L.kind == "fruit" then
                markESP(want, it.obj, orange, it.name or it.obj.Name, it.part, false)
            elseif L.kind == "berry" then
                markESP(want, it.obj, violet, it.name or it.obj.Name, it.part, false)
            elseif L.kind == "chest" then
                markESP(want, it.obj, gold, it.name or it.obj.Name, it.part, false)
            else
                markESP(want, it.obj, giftCol, "GIFT", it.part, false)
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
end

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
                list[1] and targetName(list[1]) or "нет", #list, #enemies(), list[1] and list[1].d or 0,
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

-- Air Camp: удерживаем позицию над целью каждый кадр, чтобы гравитация не «просаживала»
-- персонажа между тиками боевого цикла (ориентация — лицом к цели по горизонтали).
conn(RunService.RenderStepped, function()
    if not hoverNow or not hoverDest or not hoverLook then return end
    if tick() - hoverTick > 0.4 then return end
    if not alive() or retreating or S.Fly then return end
    local h = hrp()
    if not h then return end
    local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health <= 0 then return end
    local d = hoverDest
    local l = hoverLook
    pcall(function()
        h.AssemblyLinearVelocity = Vector3.zero
        h.CFrame = CFrame.lookAt(d, Vector3.new(l.X, d.Y, l.Z))
    end)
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
    hoverNow, hoverDest, hoverLook, hoverTick = false, nil, nil, 0
    hoverBase, hoverBaseY = nil, nil
    GUARD.lastHitId = nil
    for o in pairs(esp) do delESP(o) end
    table.clear(ncSaved)
    hakiOn = false
    local h = ch:FindFirstChildOfClass("Humanoid")
    if h then h.WalkSpeed = C.WalkSpeed end
    task.wait(0.6)
    ensureEquip(true)
    if C.SmallHitbox then pcall(updateHitbox, false) end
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
        local nPlayers = 0
        for _, t in ipairs(list) do if t.isPlayer then nPlayers = nPlayers + 1 end end
        add("targets", #list .. " (игроков " .. nPlayers .. ") | ближ: " .. targetName(list[1]) .. " "
            .. string.format("%.0f", list[1].d) .. " st")
    else
        add("targets", "0 (цели не найдены в радиусе " .. tostring(C.Radius) .. ")")
    end
    add("pvp", "PvP=" .. tostring(C.PvP) .. " skipFriends=" .. tostring(C.PvPSkipFriends)
        .. " skipCup=" .. tostring(C.PvPSkipCup) .. " skipTeam=" .. tostring(C.PvPSkipTeam) .. " ignore=" .. tostring(C.PvPIgnore)
        .. " NetHit=" .. tostring(C.NetHit) .. " hitId=" .. tostring(GUARD.lastHitId or "нет")
        .. " captured=" .. tostring(GUARD.hitCaptured == true))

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
    add("survive", "Survive=" .. tostring(C.Survive) .. " Retreat=" .. tostring(retreating)
        .. " RetreatHP=" .. tostring(C.RetreatHP) .. "% Magnet=" .. tostring(C.Magnet)
        .. "/" .. tostring(C.MagnetMax) .. "@" .. tostring(C.MagnetR)
        .. " loot=" .. tostring(lootOwner or "-"))
    add("speeds", "Delay=" .. tostring(C.Delay) .. " SkillCd=" .. tostring(C.SkillCd)
        .. " KeepDist=" .. tostring(C.KeepDist) .. " Strafe=" .. tostring(C.Strafe))
    add("stat", "Auto=" .. tostring(S.Stat) .. " mode=" .. tostring(C.StatMode)
        .. " amount=" .. tostring(C.StatAmount) .. " points=" .. tostring(statValue("Points")))
    local hbN = 0
    for _ in pairs(hitboxSaved) do hbN = hbN + 1 end
    add("aircamp", "Hover=" .. tostring(C.Hover) .. " H=" .. tostring(C.HoverH)
        .. " hoverNow=" .. tostring(hoverNow) .. " HitR=" .. tostring(C.HitR)
        .. " netReady=" .. tostring(netReady()))
    add("hitbox", "Small=" .. tostring(C.SmallHitbox) .. " scale=" .. tostring(hitboxScaleNow())
        .. " parts=" .. tostring(hbN))
    add("scanFruits", #fruits(true))
    add("scanBerries", #berries(true) .. " | raw=" .. tostring(berryDiag.raw)
        .. " sample=[" .. table.concat(berryDiag.rawSample, ", ") .. "]")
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
    { t = "toggle", n = "Кружение у цели + антистан", d = true, get = function() return C.Combat end, set = function(v) C.Combat = v end },
    { t = "toggle", n = "Уклонение от урона", d = true, get = function() return C.Dodge end, set = function(v) C.Dodge = v end },
    { t = "toggle", n = "Авто-прицел камеры", d = true, get = function() return C.Aim end, set = function(v) C.Aim = v end },
    { t = "toggle", n = "Mob Magnet (сбор мобов в кучу)", d = true, get = function() return C.Magnet end, set = function(v) C.Magnet = v end },
    { t = "toggle", n = "Анти-смерть (отход + хил)", d = true, get = function() return C.Survive end, set = function(v) C.Survive = v end },
    { t = "toggle", n = "Уменьшить свой хитбокс (Hitbox Reducer)", d = true, get = function() return C.SmallHitbox end, set = function(v)
        C.SmallHitbox = v
        pcall(updateHitbox, not v)
    end },
    { t = "slider", n = "Размер хитбокса", r = { 20, 100 }, inc = 5, d = 50, sfx = "%", set = function(v) C.HitboxScale = v / 100 end },
    { t = "toggle", n = "Air Camp: полёт над целью (нужен NetHit)", d = true, get = function() return C.Hover end, set = function(v) C.Hover = v end },
    { t = "slider", n = "Высота полёта над целью", r = { 5, 30 }, inc = 1, d = 12, sfx = " st", set = function(v) C.HoverH = v end },
    { t = "slider", n = "Увеличенный радиус атаки (NetHit)", r = { 10, 150 }, inc = 5, d = 50, sfx = " st", set = function(v) C.HitR = v end },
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
    { t = "slider", n = "Радиус магнита", r = { 30, 300 }, inc = 10, d = 120, sfx = " st", set = function(v) C.MagnetR = v end },
    { t = "slider", n = "Макс. мобов (магнит)", r = { 1, 12 }, inc = 1, d = 6, sfx = "", set = function(v) C.MagnetMax = v end },
    { t = "slider", n = "Порог отхода (% HP)", r = { 20, 80 }, inc = 5, d = 30, sfx = "%", set = function(v) C.RetreatHP = v end },
    { t = "slider", n = "Радиус поиска", r = { 50, 900 }, inc = 10, d = 600, sfx = " st", set = function(v) C.Radius = v end },
    { t = "slider", n = "Стоп на уровне", r = { 0, 2800 }, inc = 50, d = 0, sfx = " lvl", set = function(v) C.StopLvl = v end }
}},
{ name = "PvP", icon = "crosshair", items = {
    { t = "toggle", n = "Kill Aura по игрокам (PvP)", d = true, get = function() return C.PvP end, set = function(v) C.PvP = v end },
    { t = "toggle", n = "Не бить друзей (Roblox)", d = true, get = function() return C.PvPSkipFriends end, set = function(v) C.PvPSkipFriends = v end },
    { t = "toggle", n = "Не бить с Cup (перемирие)", d = true, get = function() return C.PvPSkipCup end, set = function(v) C.PvPSkipCup = v end },
    { t = "toggle", n = "Не бить свою команду", d = false, get = function() return C.PvPSkipTeam end, set = function(v) C.PvPSkipTeam = v end },
    { t = "input", n = "Игнор-лист игроков (ники через запятую)", d = "", set = function(v) C.PvPIgnore = v end },
    { t = "toggle", n = "Удары через Net (RegisterAttack/Hit)", d = true, get = function() return C.NetHit end, set = function(v) C.NetHit = v end },
    { t = "button", n = "Статус hitId (для Net-ударов)", f = function()
        notify("PvP", GUARD.lastHitId and ("hitId: " .. tostring(GUARD.lastHitId)) or "hitId ещё не пойман — сделай 1 обычный удар (M1) по мобу", 6)
    end }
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
    { t = "slider", n = "Радиус ягод", r = { 100, 3000 }, inc = 50, d = 1200, sfx = " st", set = function(v) C.BerryR = v end },
    { t = "toggle", n = "Auto Store Fruit", d = false, get = function() return S.Store end, set = function(v) S.Store = v end },
    { t = "toggle", n = "Auto Stat", d = false, get = function() return S.Stat end, set = function(v) S.Stat = v end },
    { t = "dropdown", n = "Авто-стат: характеристика", opts = { "Auto", "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }, get = function() return C.StatMode end, set = function(v) C.StatMode = v end },
    { t = "slider", n = "Авто-стат: очков за раз", r = { 1, 20 }, inc = 1, d = 1, sfx = "", set = function(v) C.StatAmount = v end }
}},
{ name = "Visual", icon = "eye", items = {
    { t = "slider", n = "Дальность ESP", r = { 500, 5000 }, inc = 100, d = 3000, sfx = " st", set = function(v) C.ESPD = v end },
    { t = "slider", n = "Лимит объектов ESP", r = { 10, 200 }, inc = 10, d = 100, sfx = "", set = function(v) C.ESPItems = v end },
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
        local sample = #berryDiag.rawSample > 0 and (" [" .. table.concat(berryDiag.rawSample, ", ") .. "]") or ""
        notify("Скан", string.format("Фрукты %d | Ягоды %d (raw %d%s) | Сундуки %d | Подарки %d",
            fn, bn, tonumber(berryDiag.raw) or 0, sample, cn, gn), 6)
        log(string.format("scan: fruit=%d berry=%d raw=%d%s chest=%d gift=%d esp=%s",
            fn, bn, tonumber(berryDiag.raw) or 0, sample, cn, gn, useDrawESP and "Drawing" or "Billboard"))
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
            Name = "Gosha HUB v27.2", Icon = "home", Theme = "Green",
            LoadingTitle = "Gosha v27.2", ToggleUIKeybind = "K", KeySystem = false,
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
        title.Text = "Gosha v27.2  [K]"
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
        -- ширина кнопки таба подстраивается под количество вкладок (8 шт. → 64px)
        local tabW = math.floor(546 / math.max(#TABS, 1)) - 4
        for idx, tabDef in ipairs(TABS) do
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(0, tabW, 1, 0)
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
    retreating = false
    magnetUntil = 0
    hoverNow, hoverDest, hoverLook, hoverTick = false, nil, nil, 0
    hoverBase, hoverBaseY = nil, nil
    lootUntil, lootOwner = 0, nil
    pcall(updateHitbox, true)
    pcall(tpRestore)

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

log("загружено v27.2, bypass=" .. tostring(Anti.hooked))
pcall(notify, "Gosha v27.2", "Готово. Включи «Kill Aura» или «Auto Farm Level» во вкладке Фарм — бой пойдёт автоматически (Air Camp + уменьшенный хитбокс + увеличенный радиус).", 8)
