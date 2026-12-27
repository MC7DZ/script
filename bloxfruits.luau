-- ============================================================
-- Fruit/Player/SeaBeast/Chest/Berry ESP + Anti-AFK + Race V4
-- + FPS Boost + Server Hop + config persistence
-- ============================================================

-- ---------- Blox Fruits only ----------
if not game:IsLoaded() then game.Loaded:Wait() end

local BLOX_FRUITS_UNIVERSE = 994732206
if game.GameId ~= BLOX_FRUITS_UNIVERSE then
    warn("[BF] Not Blox Fruits (GameId " .. game.GameId .. "), script stopped")
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

-- ---------- Kill previous execution ----------
local genv = (getgenv and getgenv()) or _G
if genv.__FruitEspCleanup then
    pcall(genv.__FruitEspCleanup)
    genv.__FruitEspCleanup = nil
end

local HIDE_KEY = Enum.KeyCode.L
local CONFIG_FILE = "fruit_esp_config.json"

local function log(msg) print("[BF]", msg) end
local function logWarn(msg) warn("[BF]", msg) end

-- ---------- State ----------
local alive = true
local uiHidden = true
local connections = {}
local function track(conn)
    connections[#connections + 1] = conn
    return conn
end

local fruitEspOn, playerEspOn, seaBeastEspOn, chestEspOn, berryEspOn = true, false, false, false, false
local fastModeOn, antiAfkOn = false, true
local boatEspOn, boatEspMap = false, {}

-- ---------- ESP look ----------
local COLOR_NAMES = { "Default", "Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Purple", "Pink", "White" }
local PALETTE = {
    Red = Color3.fromRGB(255, 70, 70), Orange = Color3.fromRGB(255, 150, 50),
    Yellow = Color3.fromRGB(255, 225, 60), Green = Color3.fromRGB(90, 230, 110),
    Cyan = Color3.fromRGB(70, 230, 230), Blue = Color3.fromRGB(80, 140, 255),
    Purple = Color3.fromRGB(180, 110, 255), Pink = Color3.fromRGB(255, 120, 200),
    White = Color3.fromRGB(245, 245, 245),
}
local style = { glow = true, background = true, icons = true, colors = {} }
local boost = { textures = false, shadows = false, uncap = false, vfx = false, noShake = false }

local fruitEspMap, playerEspMap, seaBeastEspMap, chestEspMap, berryEspMap = {}, {}, {}, {}, {}
local loopId = {}

local berryShowEmpty, berryScanMap = false, true
local lastTab = "Hop"
local showAllies, showEnemies = true, false
local hopInProgress = false
local hopRegion = "Any"
local hopToken = 0

local farBerryStat, progressLbl
local hudFrame, hudStatusLbl, hudSubLbl

local C = {
    bg     = Color3.fromRGB(34, 34, 37),
    panel  = Color3.fromRGB(52, 52, 57),
    line   = Color3.fromRGB(80, 80, 86),
    accent = Color3.fromRGB(214, 48, 60),
    text   = Color3.fromRGB(238, 238, 240),
    dim    = Color3.fromRGB(160, 160, 166),
    green  = Color3.fromRGB(80, 200, 120),
    red    = Color3.fromRGB(220, 80, 80),
    yellow = Color3.fromRGB(230, 190, 80),
}

-- ============================================================
-- CONFIG
-- ============================================================
local function hasFileIO()
    return (writefile and readfile and isfile) and true or false
end

local function saveConfig()
    if not hasFileIO() then return end
    pcall(function()
        writefile(CONFIG_FILE, HttpService:JSONEncode({
            fruitEspOn = fruitEspOn, playerEspOn = playerEspOn,
            seaBeastEspOn = seaBeastEspOn, chestEspOn = chestEspOn,
            berryEspOn = berryEspOn, antiAfkOn = antiAfkOn,
            fastModeOn = fastModeOn, boost = boost, boatEspOn = boatEspOn, style = style,
            hopRegion = hopRegion,
            berryShowEmpty = berryShowEmpty, berryScanMap = berryScanMap, lastTab = lastTab,
            showAllies = showAllies, showEnemies = showEnemies,
        }))
    end)
end

local function loadConfig()
    if not hasFileIO() then return end
    local ok, data = pcall(function()
        if not isfile(CONFIG_FILE) then return nil end
        return HttpService:JSONDecode(readfile(CONFIG_FILE))
    end)
    if not (ok and type(data) == "table") then return end
    fruitEspOn      = data.fruitEspOn == true
    playerEspOn     = data.playerEspOn == true
    seaBeastEspOn   = data.seaBeastEspOn == true
    chestEspOn      = data.chestEspOn == true
    berryEspOn      = data.berryEspOn == true
    antiAfkOn       = data.antiAfkOn ~= false
    fastModeOn      = data.fastModeOn == true
    local saved = type(data.boost) == "table" and data.boost or {}
    for key in pairs(boost) do boost[key] = saved[key] == true end
    hopRegion = type(data.hopRegion) == "string" and data.hopRegion or "Any"
    boatEspOn = data.boatEspOn == true
    berryShowEmpty = data.berryShowEmpty == true
    berryScanMap = data.berryScanMap ~= false
    showAllies = data.showAllies ~= false
    showEnemies = data.showEnemies == true
    lastTab = type(data.lastTab) == "string" and data.lastTab or "Hop"
    if type(data.style) == "table" then
        style.glow = data.style.glow ~= false
        style.background = data.style.background ~= false
        style.icons = data.style.icons ~= false
        style.lineAllies = data.style.lineAllies == true
        style.lineEnemies = data.style.lineEnemies == true
        style.lineRange = tonumber(data.style.lineRange)
        if type(data.style.colors) == "table" then style.colors = data.style.colors end
    end
    log("Config loaded")
end

loadConfig()

-- ============================================================
-- SERVER HOP
-- ============================================================
local function setServerStatus(text, color)
    if hudStatusLbl then
        hudStatusLbl.Text = text
        hudStatusLbl.TextColor3 = color or C.accent
        hudFrame.Visible = true
    end
    log("SERVER: " .. text)
end

local function setServerDetail(text)
    if hudSubLbl then hudSubLbl.Text = text or "" end
end

local function cancelServerHop()
    hopToken = hopToken + 1
    if not hopInProgress then return end
    hopInProgress = false
    setServerStatus("Hop: cancelled", C.yellow)
    setServerDetail("")
    task.delay(2, function()
        if not hopInProgress and hudFrame then hudFrame.Visible = false end
    end)
end

local function fetchServers()
    local remote = RS:FindFirstChild("__ServerBrowser")
    if not remote then return nil end
    local ok, data = pcall(function() return remote:InvokeServer("list") end)
    if not (ok and type(data) == "table") then return nil end
    local list = {}
    for id, info in pairs(data) do
        if type(id) == "string" and type(info) == "table" then
            list[#list + 1] = { id = id, playing = tonumber(info.Count) or 0,
                region = tostring(info.Region or "Unknown") }
        end
    end
    return list
end

local function joinServer(id)
    RS.__ServerBrowser:InvokeServer("teleport", id)
end

local badServers = {}

local function closeErrorPopup()
    pcall(function() GuiService:ClearError() end)
    pcall(function()
        local prompts = game:GetService("CoreGui"):FindFirstChild("RobloxPromptGui")
        local prompt = prompts and prompts:FindFirstChild("ErrorPrompt", true)
        if prompt then prompt.Visible = false end
    end)
end

local function serverHop(lowPlayer)
    if hopInProgress then return end
    hopInProgress = true
    hopToken = hopToken + 1
    local token = hopToken
    local attempts, failed = 0, false

    local conn = TeleportService.TeleportInitFailed:Connect(function(plr, result)
        if plr == LP then
            failed = true
            logWarn("Teleport failed: " .. tostring(result))
            task.delay(0.2, closeErrorPopup)
        end
    end)

    local function active() return token == hopToken end

    while active() do
        setServerStatus("Hop: getting server list...", C.yellow)
        local servers = fetchServers()

        if not servers then
            setServerStatus("Hop: server browser not responding", C.red)
            task.wait(5)
        else
            local list = {}
            for _, s in ipairs(servers) do
                if s.id ~= game.JobId and not badServers[s.id] and s.playing < Players.MaxPlayers - 1
                    and (hopRegion == "Any" or s.region:find(hopRegion, 1, true)) then
                    list[#list + 1] = s
                end
            end
            if lowPlayer then
                table.sort(list, function(x, y) return x.playing < y.playing end)
            else
                for i = #list, 2, -1 do
                    local j = math.random(i)
                    list[i], list[j] = list[j], list[i]
                end
            end

            if #list == 0 then
                setServerStatus("No new servers (" .. hopRegion .. "), waiting", C.yellow)
                task.wait(20)
            end

            for i = 1, math.min(#list, 3) do
                if not active() then break end
                local s = list[i]
                badServers[s.id] = true
                attempts = attempts + 1
                failed = false
                setServerStatus(("Hop: joining %d players (try %d)"):format(s.playing, attempts), C.green)
                setServerDetail(s.id)

                local ok, err = pcall(joinServer, s.id)
                if not ok then
                    logWarn(tostring(err))
                    failed = true
                end

                local deadline = os.clock() + 8
                while active() and not failed and os.clock() < deadline do
                    task.wait(0.2)
                end
                closeErrorPopup()
                task.wait(2)
            end
        end
    end

    conn:Disconnect()
end

-- ============================================================
-- PERFORMANCE
-- ============================================================
local stores = {}
for _, key in ipairs({ "textures", "shadows" }) do
    stores[key] = setmetatable({}, { __mode = "k" })
end

local function swap(key, obj, prop, value)
    pcall(function()
        local old = obj[prop]
        obj[prop] = value
        local saved = stores[key][obj] or {}
        if saved[prop] == nil then saved[prop] = old end
        stores[key][obj] = saved
    end)
end

local function restore(key)
    for obj, props in pairs(stores[key]) do
        for prop, value in pairs(props) do
            pcall(function() obj[prop] = value end)
        end
    end
    table.clear(stores[key])
end

-- ---------- Water protection ----------
-- Water in Blox Fruits must stay untouched by the texture boost:
-- the ocean is a BasePart with Material.Water (plus decals/textures/meshes on it).
-- We also skip anything whose name or ancestor name mentions water/ocean/sea.
local function nameMentionsWater(n)
    if not n then return false end
    n = n:lower()
    return n:find("water", 1, true) ~= nil
        or n:find("ocean", 1, true) ~= nil
        or n:find("sea", 1, true) ~= nil
end

local function isWaterRelated(d)
    if d:IsA("BasePart") then
        if d.Material == Enum.Material.Water then return true end
        if nameMentionsWater(d.Name) then return true end
        -- walk up a couple of ancestors (folder/model names like "Ocean" / "Sea")
        local p = d.Parent
        local depth = 0
        while p and depth < 3 do
            if p:IsA("Model") or p:IsA("Folder") then
                if nameMentionsWater(p.Name) then return true end
            end
            p = p.Parent
            depth = depth + 1
        end
    elseif d:IsA("Decal") or d:IsA("Texture") or d:IsA("SpecialMesh") then
        local p = d.Parent
        if p and p:IsA("BasePart") then
            if p.Material == Enum.Material.Water then return true end
            if nameMentionsWater(p.Name) then return true end
        end
    end
    return false
end

local perObject = {
    textures = function(d)
        if isWaterRelated(d) then return end
        if d:IsA("BasePart") then
            swap("textures", d, "Material", Enum.Material.SmoothPlastic)
            swap("textures", d, "Reflectance", 0)
            if d:IsA("MeshPart") then swap("textures", d, "TextureID", "") end
        elseif d:IsA("Decal") then
            swap("textures", d, "Transparency", 1)
        elseif d:IsA("SpecialMesh") then
            swap("textures", d, "TextureId", "")
        end
    end,
}

local scanId = {}

-- ---------- Reduce VFX ----------
local VFX_SCALE = 0.25
local SFX_SCALE = 0.3
local COUNT_NAMES = { "EmitCount", "Emit", "EMIT" }
local vfxSaved = setmetatable({}, { __mode = "k" })
local vfxToken = 0
local gameFastBefore = nil

local function vfxRoots()
    return { workspace, Lighting, RS, game:GetService("SoundService") }
end

local function reduceOne(d)
    if vfxSaved[d] or d:GetAttribute("BFReduced") then return end
    pcall(function()
        local old = { props = {}, attrs = {} }
        local function set(prop, value)
            old.props[prop] = d[prop]
            d[prop] = value
        end
        if d:IsA("Sound") then
            if d.Looped then return end
            set("Volume", d.Volume * SFX_SCALE)
        elseif d:IsA("ParticleEmitter") then
            set("Rate", d.Rate * VFX_SCALE)
            for _, name in ipairs(COUNT_NAMES) do
                local count = d:GetAttribute(name)
                if type(count) == "number" and count > 0 then
                    old.attrs[name] = count
                    d:SetAttribute(name, math.max(1, math.floor(count * VFX_SCALE)))
                end
            end
        elseif d:IsA("Trail") then
            set("Lifetime", d.Lifetime * 0.4)
        elseif d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles")
            or d:IsA("BloomEffect") or d:IsA("BlurEffect") or d:IsA("SunRaysEffect") then
            set("Enabled", false)
        else
            return
        end
        d:SetAttribute("BFReduced", true)
        vfxSaved[d] = old
    end)
end

local function setGameFastMode(on)
    pcall(function()
        local module = RS.Util.FastModeVFX
        if on then
            if gameFastBefore == nil then gameFastBefore = module:GetAttribute("FastMode") == true end
            require(module).setFastMode(true)
        elseif gameFastBefore ~= nil then
            require(module).setFastMode(gameFastBefore)
            gameFastBefore = nil
        end
    end)
end

local function setVfx(on)
    vfxToken = vfxToken + 1
    local token = vfxToken
    if not on then
        for d, old in pairs(vfxSaved) do
            pcall(function()
                for prop, value in pairs(old.props) do d[prop] = value end
                for name, value in pairs(old.attrs) do d:SetAttribute(name, value) end
                d:SetAttribute("BFReduced", nil)
            end)
        end
        table.clear(vfxSaved)
        setGameFastMode(false)
        return
    end
    task.spawn(function()
        setGameFastMode(true)
        local seen = 0
        for _, root in ipairs(vfxRoots()) do
            for _, d in ipairs(root:GetDescendants()) do
                if token ~= vfxToken or not alive then return end
                reduceOne(d)
                seen = seen + 1
                if seen % 1500 == 0 then task.wait() end
            end
        end
        local count = 0
        for _ in pairs(vfxSaved) do count = count + 1 end
        log("Reduce VFX/SFX: changed " .. count .. " effects and sounds")
    end)
end

for _, root in ipairs(vfxRoots()) do
    track(root.DescendantAdded:Connect(function(d)
        if not boost.vfx then return end
        if d:IsA("Sound") then
            task.defer(function()
                if boost.vfx then reduceOne(d) end
            end)
        else
            reduceOne(d)
        end
    end))
end

local shakerStopped = false
local function setShake(stopped)
    local ok, err = pcall(function()
        local shaker = require(RS.Util.CameraShaker)
        if stopped then shaker:Stop() else shaker:Start() end
    end)
    if not ok then logWarn("Camera shake: " .. tostring(err)) end
    return ok
end

local function setNoShake(on)
    if on then
        shakerStopped = true
        task.spawn(function()
            while alive and boost.noShake and setShake(true) do
                task.wait(2)
            end
        end)
    elseif shakerStopped then
        shakerStopped = false
        setShake(false)
    end
end

local function setBoost(key, on)
    boost[key] = on
    scanId[key] = (scanId[key] or 0) + 1
    local id = scanId[key]

    if key == "noShake" then
        setNoShake(on)
    elseif key == "vfx" then
        setVfx(on)
    elseif key == "uncap" then
        if setfpscap then pcall(setfpscap, on and 240 or 60)
        elseif on then logWarn("Your executor cannot change the FPS cap") end
    elseif not on then
        restore(key)
    elseif key == "shadows" then
        swap(key, Lighting, "GlobalShadows", false)
        swap(key, Lighting, "FogEnd", 1e6)
        for _, d in ipairs(Lighting:GetChildren()) do
            if d:IsA("Atmosphere") then swap(key, d, "Density", 0) end
        end
    else
        task.spawn(function()
            for i, d in ipairs(workspace:GetDescendants()) do
                if scanId[key] ~= id or not alive then return end
                perObject[key](d)
                if i % 1500 == 0 then task.wait() end
            end
        end)
    end
end

track(workspace.DescendantAdded:Connect(function(d)
    for key, apply in pairs(perObject) do
        if boost[key] then apply(d) end
    end
end))

-- ============================================================
-- HELPERS
-- ============================================================
local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function call(action, ...)
    local c = commF()
    if not c then return false, "no CommF_" end
    local args = table.pack(...)
    return pcall(function()
        return c:InvokeServer(action, table.unpack(args, 1, args.n))
    end)
end

local function myHrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function distTo(pos)
    local h = myHrp()
    return h and math.floor((pos - h.Position).Magnitude) or 0
end

local function refreshInterval()
    return fastModeOn and 1.0 or 0.5
end

local function makeEspPair(adornee, fill, studOffset)
    local part = adornee
    if part:IsA("Model") then
        part = part:FindFirstChild("HumanoidRootPart") or part.PrimaryPart
            or part:FindFirstChildWhichIsA("BasePart")
    end
    if not part then return nil end

    local hl = Instance.new("Highlight")
    hl.FillColor = fill
    hl.OutlineColor = Color3.new(1, 1, 1)
    hl.FillTransparency = 0.55
    hl.Adornee = adornee
    hl.Parent = adornee

    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.fromOffset(140, 68)
    bb.StudsOffset = Vector3.new(0, studOffset or 3.2, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = part
    bb.Parent = part

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, 0, 0, 36)
    bg.Position = UDim2.new(0, 0, 1, -36)
    bg.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
    bg.BackgroundTransparency = 0.35
    bg.BorderSizePixel = 0
    bg.Parent = bb
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

    local function text(y, height, font, size, color)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.new(1, -6, 0, height)
        l.Position = UDim2.fromOffset(3, y)
        l.Font = font
        l.TextSize = size
        l.TextColor3 = color
        l.TextStrokeTransparency = 0.6
        l.Parent = bg
        return l
    end

    local iconImg = Instance.new("ImageLabel")
    iconImg.BackgroundTransparency = 1
    iconImg.Size = UDim2.fromOffset(30, 30)
    iconImg.Position = UDim2.new(0.5, -15, 0, 0)
    iconImg.Visible = false
    iconImg.Parent = bb
    Instance.new("UICorner", iconImg).CornerRadius = UDim.new(1, 0)

    local iconTxt = Instance.new("TextLabel")
    iconTxt.BackgroundTransparency = 1
    iconTxt.Size = iconImg.Size
    iconTxt.Position = iconImg.Position
    iconTxt.TextSize = 24
    iconTxt.Visible = false
    iconTxt.Parent = bb

    return {
        hl = hl, bb = bb, bg = bg, iconImg = iconImg, iconTxt = iconTxt, part = part, adornee = adornee,
        nameLbl = text(0, 18, Enum.Font.GothamBold, 13, fill),
        distLbl = text(18, 14, Enum.Font.Gotham, 11, Color3.fromRGB(180, 180, 190)),
    }
end

local iconRects = {}

local function paint(e, kind, base, image, emoji)
    local color = PALETTE[style.colors[kind]] or base
    e.hl.FillColor = color
    e.hl.Enabled = style.glow
    e.nameLbl.TextColor3 = color
    if kind ~= "boat" then
        e.bg.BackgroundTransparency = style.background and 0.35 or 1
    end
    local hasImage = image ~= nil and image ~= ""
    e.iconImg.Visible = style.icons and hasImage
    e.iconImg.Image = hasImage and image or ""
    local sheet = hasImage and iconRects[image]
    local rect = sheet and sheet[e.nameLbl.Text]
    e.iconImg.ImageRectOffset = rect and rect[1] or Vector2.zero
    e.iconImg.ImageRectSize = rect and rect[2] or Vector2.zero
    e.iconTxt.Visible = style.icons and not hasImage and emoji ~= nil
    e.iconTxt.Text = emoji or ""
end

local function destroyEspPair(e)
    if not e then return end
    pcall(function() if e.hl then e.hl:Destroy() end end)
    pcall(function() if e.bb then e.bb:Destroy() end end)
end

local function clearMap(map)
    for _, e in pairs(map) do destroyEspPair(e) end
    table.clear(map)
end

local function prune(map, live)
    for obj, e in pairs(map) do
        local dead = not live[obj]
        if not dead then
            if e.hl and not e.hl.Parent then dead = true end
            if e.bb and not e.bb.Parent then dead = true end
        end
        if dead then
            destroyEspPair(e)
            map[obj] = nil
        end
    end
end

local function startLoop(name, step)
    loopId[name] = (loopId[name] or 0) + 1
    local id = loopId[name]
    task.spawn(function()
        while alive and loopId[name] == id do
            local ok, err = pcall(step)
            if not ok then logWarn(name .. ": " .. tostring(err)) end
            task.wait(refreshInterval())
        end
    end)
end

local function stopLoop(name)
    loopId[name] = (loopId[name] or 0) + 1
end

local function cached(finder, seconds)
    local list, last = {}, -math.huge
    return function()
        if os.clock() - last >= seconds then
            list, last = finder(), os.clock()
        end
        return list
    end
end

-- ============================================================
-- FRUIT ESP (cluster-based modern UI)
-- ============================================================
local LEGENDARY = {
    Dough = true, Shadow = true, Venom = true, Control = true, Spirit = true,
    Dragon = true, Leopard = true, Kitsune = true, Yeti = true, Gas = true,
    ["T-Rex"] = true, Mammoth = true, Creation = true, Eagle = true, Lightning = true,
}

local function fruitPart(f)
    return f:FindFirstChild("Handle") or f:FindFirstChildWhichIsA("BasePart")
end

local function cleanName(f)
    local n = tostring(f:GetAttribute("OriginalName") or f.Name)
    if n:sub(1, 5) == "T-Rex" then return "T-Rex" end
    return (n:gsub("%-.*$", ""))
end

local FRUIT_ICONS = {}
local iconCache = {}
local itemConfig

local function findRect(tbl)
    local offset, size
    for key, value in pairs(tbl) do
        local name = tostring(key):lower()
        if typeof(value) == "Rect" then
            return { value.Min, Vector2.new(value.Width, value.Height) }
        elseif typeof(value) == "Vector2" then
            if name:find("offset") then offset = value
            elseif name:find("size") then size = value end
        end
    end
    return offset and size and { offset, size } or nil
end

local function dump(tbl, path, depth)
    for key, value in pairs(tbl) do
        local name = path .. "." .. tostring(key)
        log(name .. " = " .. tostring(value) .. " (" .. typeof(value) .. ")")
        if type(value) == "table" and depth < 3 then dump(value, name, depth + 1) end
    end
end

local function findImage(tbl, depth)
    local fallbackRect
    local fallback
    for key, value in pairs(tbl) do
        local image, rect
        if type(value) == "string" and (value:find("rbxassetid://", 1, true) or value:find("roblox.com/asset", 1, true)) then
            image, rect = value, findRect(tbl)
        elseif type(value) == "table" and depth < 3 then
            image, rect = findImage(value, depth + 1)
        end
        if image then
            local name = tostring(key):lower()
            if name:find("icon") then return image, rect end
            if not fallback then fallback, fallbackRect = image, rect end
        end
    end
    return fallback, fallbackRect
end

local function lookupIcon(storageKey)
    itemConfig = itemConfig or require(RS.ItemConfig)
    for _, v in itemConfig.Query.select({ Index = { IdType = "Moveset" } }) do
        if v.Index.StorageKey == storageKey then
            local physical = v.Moveset and v.Moveset.Physical and itemConfig.tryGet(v.Moveset.Physical)
            local display = v.Display
            if physical and physical.Display and findImage(physical.Display, 1) then
                display = physical.Display
            end
            if not display then return nil end
            local image, rect = findImage(display, 1)
            if image and rect then
                iconRects[image] = iconRects[image] or {}
                iconRects[image][storageKey:sub(1, 5) == "T-Rex" and "T-Rex" or storageKey:match("^[^%-]+")] = rect
            end
            if not rect then dump(display, storageKey, 1) end
            return image
        end
    end
end

local function fruitIcon(f, nm)
    if FRUIT_ICONS[nm] then return FRUIT_ICONS[nm] end

    if iconCache[nm] == nil then
        local full = tostring(f:GetAttribute("OriginalName") or f.Name)
        if not full:find("-") then full = nm .. "-" .. nm end
        local ok, result = pcall(lookupIcon, full)
        if not ok then logWarn("Fruit icon: " .. tostring(result)) end
        iconCache[nm] = (ok and result) or false
    end
    if iconCache[nm] then return iconCache[nm] end
    return f:IsA("Tool") and f.TextureId or nil
end

-- ---------- Cluster billboard pool ----------
local oldPool = workspace:FindFirstChild("BFFruitPool")
if oldPool then pcall(function() oldPool:Destroy() end) end

local fruitPoolPart = Instance.new("Part")
fruitPoolPart.Name = "BFFruitPool"
fruitPoolPart.Anchored = true
fruitPoolPart.CanCollide = false
fruitPoolPart.CanTouch = false
fruitPoolPart.CanQuery = false
fruitPoolPart.Transparency = 1
fruitPoolPart.Size = Vector3.new(0.1, 0.1, 0.1)
fruitPoolPart.Position = Vector3.new(0, -2000, 0)
fruitPoolPart.Parent = workspace

local clusterPool = {}
local currentClusters = {}
local MAX_STACK_ICONS = 4
local CLUSTER_PIXELS = 70

local function createClusterBillboard()
    local bb = Instance.new("BillboardGui")
    bb.Name = "BFFruitCluster"
    bb.Size = UDim2.fromOffset(200, 92)
    bb.StudsOffset = Vector3.new(0, 5, 0)
    bb.AlwaysOnTop = true
    bb.Enabled = false
    bb.Parent = fruitPoolPart

    local container = Instance.new("Frame")
    container.Size = UDim2.fromScale(1, 1)
    container.BackgroundTransparency = 1
    container.Parent = bb

    local layout = Instance.new("UIListLayout", container)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.Padding = UDim.new(0, 4)

    local iconRow = Instance.new("Frame")
    iconRow.Size = UDim2.new(1, 0, 0, 30)
    iconRow.BackgroundTransparency = 1
    iconRow.LayoutOrder = 1
    iconRow.Parent = container
    local il = Instance.new("UIListLayout", iconRow)
    il.FillDirection = Enum.FillDirection.Horizontal
    il.HorizontalAlignment = Enum.HorizontalAlignment.Center
    il.VerticalAlignment = Enum.VerticalAlignment.Center
    il.Padding = UDim.new(0, 4)
    il.SortOrder = Enum.SortOrder.LayoutOrder

    local namesBox = Instance.new("Frame")
    namesBox.Size = UDim2.fromOffset(170, 22)
    namesBox.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    namesBox.BackgroundTransparency = 0.25
    namesBox.BorderSizePixel = 0
    namesBox.LayoutOrder = 2
    namesBox.Parent = container
    Instance.new("UICorner", namesBox).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", namesBox)
    stroke.Color = Color3.fromRGB(120, 120, 140)
    stroke.Transparency = 0.7
    stroke.Thickness = 1

    local namesLbl = Instance.new("TextLabel")
    namesLbl.Size = UDim2.new(1, -16, 1, 0)
    namesLbl.Position = UDim2.fromOffset(8, 0)
    namesLbl.BackgroundTransparency = 1
    namesLbl.Font = Enum.Font.GothamBold
    namesLbl.TextSize = 12
    namesLbl.TextColor3 = Color3.fromRGB(238, 238, 240)
    namesLbl.TextStrokeTransparency = 0.6
    namesLbl.TextTruncate = Enum.TextTruncate.AtEnd
    namesLbl.TextXAlignment = Enum.TextXAlignment.Center
    namesLbl.Parent = namesBox

    local distLbl = Instance.new("TextLabel")
    distLbl.Size = UDim2.new(1, 0, 0, 14)
    distLbl.BackgroundTransparency = 1
    distLbl.Font = Enum.Font.Gotham
    distLbl.TextSize = 11
    distLbl.TextColor3 = Color3.fromRGB(180, 180, 190)
    distLbl.TextStrokeTransparency = 0.6
    distLbl.LayoutOrder = 3
    distLbl.Parent = container

    return {
        bb = bb,
        iconRow = iconRow,
        namesBox = namesBox,
        namesStroke = stroke,
        namesLbl = namesLbl,
        distLbl = distLbl,
    }
end

local function acquireCluster()
    while #clusterPool > 0 do
        local c = table.remove(clusterPool)
        if c.bb and c.bb.Parent then
            c.bb.Enabled = true
            return c
        end
    end
    return createClusterBillboard()
end

local function releaseCluster(c)
    if not c or not c.bb or not c.bb.Parent then return end
    c.bb.Enabled = false
    c.bb.Adornee = nil
    c.bb.Parent = fruitPoolPart
    table.insert(clusterPool, c)
end

local function updateClusterContent(cluster, members, anchor)
    local images = {}
    for _, child in ipairs(cluster.iconRow:GetChildren()) do
        if child:IsA("ImageLabel") then images[#images + 1] = child end
    end

    for i = 1, MAX_STACK_ICONS do
        local img = images[i]
        if not img then
            img = Instance.new("ImageLabel")
            img.Size = UDim2.fromOffset(26, 26)
            img.BackgroundTransparency = 1
            img.LayoutOrder = i
            img.Parent = cluster.iconRow
            Instance.new("UICorner", img).CornerRadius = UDim.new(0, 6)
        end
        local m = members[i]
        if m and style.icons then
            local icon = m.e.icon
            local hasImage = icon ~= nil and icon ~= ""
            img.Visible = hasImage
            img.Image = hasImage and icon or ""
            if hasImage then
                local sheet = iconRects[icon]
                local rect = sheet and sheet[m.e.baseName]
                img.ImageRectOffset = rect and rect[1] or Vector2.zero
                img.ImageRectSize = rect and rect[2] or Vector2.zero
            end
        else
            img.Visible = false
        end
    end
    for i = MAX_STACK_ICONS + 1, #images do
        images[i].Visible = false
    end

    local counts, order = {}, {}
    for _, m in ipairs(members) do
        local nm = m.e.name
        if not counts[nm] then
            counts[nm] = 0
            order[#order + 1] = nm
        end
        counts[nm] = counts[nm] + 1
    end

    local parts = {}
    for _, nm in ipairs(order) do
        local c = counts[nm]
        parts[#parts + 1] = c > 1 and (nm .. " ×" .. c) or nm
    end

    local namesText = table.concat(parts, ", ")
    if #members > MAX_STACK_ICONS then
        namesText = namesText .. ("  +%d"):format(#members - MAX_STACK_ICONS)
    end

    -- respect the "Text background" style setting
    cluster.namesBox.BackgroundTransparency = style.background and 0.25 or 1
    if cluster.namesStroke then
        cluster.namesStroke.Transparency = style.background and 0.7 or 1
    end

    cluster.namesLbl.Text = namesText
    cluster.namesLbl.TextColor3 = PALETTE[style.colors.fruit] or anchor.e.color
    cluster.distLbl.Text = distTo(anchor.e.part.Position) .. "m"
end

local function renderFruitClusters()
    local camera = workspace.CurrentCamera
    if not camera then return end

    local visible = {}
    for fruit, e in pairs(fruitEspMap) do
        if e.part and e.part.Parent and e.name then
            local screenPos, onScreen = camera:WorldToViewportPoint(e.part.Position)
            if onScreen and screenPos.Z > 0 then
                visible[#visible + 1] = {
                    fruit = fruit, e = e,
                    x = screenPos.X, y = screenPos.Y, depth = screenPos.Z,
                }
            end
        end
    end

    table.sort(visible, function(a, b) return a.depth < b.depth end)

    local clusters = {}
    for _, item in ipairs(visible) do
        local joined = false
        for _, cluster in ipairs(clusters) do
            if math.abs(item.x - cluster.x) < CLUSTER_PIXELS
                and math.abs(item.y - cluster.y) < CLUSTER_PIXELS then
                table.insert(cluster.members, item)
                joined = true
                break
            end
        end
        if not joined then
            clusters[#clusters + 1] = {
                members = { item }, anchor = item,
                x = item.x, y = item.y,
            }
        end
    end

    local newClusters = {}
    for _, cluster in ipairs(clusters) do
        local anchorFruit = cluster.anchor.fruit
        local existing = nil
        for i, c in ipairs(currentClusters) do
            if c.anchorFruit == anchorFruit then
                existing = c
                table.remove(currentClusters, i)
                break
            end
        end

        local b = existing and existing.billboard or acquireCluster()
        local anchorPart = cluster.anchor.e.part
        b.bb.Adornee = anchorPart
        b.bb.Parent = anchorPart
        b.bb.Enabled = true

        updateClusterContent(b, cluster.members, cluster.anchor)
        newClusters[#newClusters + 1] = { anchorFruit = anchorFruit, billboard = b }
    end

    for _, c in ipairs(currentClusters) do
        releaseCluster(c.billboard)
    end
    currentClusters = newClusters
end

local function fruitStep()
    local live = {}
    for _, f in ipairs(workspace:GetChildren()) do
        local spawned = f:IsA("Model") and f.Name:match("^Fruit%s*$") ~= nil
        local part = (spawned or (f:IsA("Tool") and (f:GetAttribute("OriginalName") or f.Name:find("-"))))
            and fruitPart(f)
        if part then
            local nm = cleanName(f)
            local color = LEGENDARY[nm] and Color3.fromRGB(180, 120, 255) or Color3.fromRGB(120, 220, 255)

            local e = fruitEspMap[f]
            if not e or not e.hl or not e.hl.Parent then
                if e then destroyEspPair(e) end
                local hl = Instance.new("Highlight")
                hl.FillColor = color
                hl.OutlineColor = Color3.new(1, 1, 1)
                hl.FillTransparency = 0.55
                hl.Adornee = f
                hl.Parent = f
                e = { hl = hl, part = part }
                fruitEspMap[f] = e
            end
            live[f] = true

            local icon
            if f:IsA("Tool") or f:GetAttribute("OriginalName") then icon = fruitIcon(f, nm) end

            nm = nm:match("^(.-)%s*$")
            e.baseName = nm
            e.name = spawned and (nm .. " (Spawned)") or nm
            e.color = color
            e.icon = icon

            e.hl.Enabled = style.glow
            e.hl.FillColor = PALETTE[style.colors.fruit] or color
            e.hl.Adornee = f
        end
    end
    prune(fruitEspMap, live)
end

local lastClusterUpdate = 0
track(RunService.RenderStepped:Connect(function()
    if not fruitEspOn then return end
    if os.clock() - lastClusterUpdate < 0.1 then return end
    lastClusterUpdate = os.clock()
    pcall(renderFruitClusters)
end))

local function setFruitESP(on)
    fruitEspOn = on
    if on then
        startLoop("fruit", fruitStep)
    else
        stopLoop("fruit")
        clearMap(fruitEspMap)
        for _, c in ipairs(currentClusters) do
            releaseCluster(c.billboard)
        end
        currentClusters = {}
    end
end

-- ============================================================
-- PLAYER ESP
-- ============================================================
local thumbCache = {}

local function resolveThumb(userId)
    return "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=48&h=48"
end

local function setPlayerESP(on)
    playerEspOn = on
    if not on then clearMap(playerEspMap) end
end

local function isAlly(p)
    if CollectionService:HasTag(p, "Ally" .. LP.Name) or CollectionService:HasTag(LP, "Ally" .. p.Name) then
        return true
    end
    local marines = game:GetService("Teams"):FindFirstChild("Marines")
    return marines ~= nil and p.Team == marines and LP.Team == marines
end

track(RunService.Heartbeat:Connect(function()
    if not playerEspOn then return end
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local ally = ch and isAlly(p)
        local wanted
        if ally then wanted = showAllies else wanted = showEnemies end
        if ch and not wanted then
            destroyEspPair(playerEspMap[p])
            playerEspMap[p] = nil
        elseif ch then
            local e = playerEspMap[p]
            if e and (e.adornee ~= ch or not e.hl.Parent or not e.bb.Parent) then
                destroyEspPair(e)
                e = nil
            end
            e = e or makeEspPair(ch, Color3.fromRGB(255, 80, 80), 3)
            playerEspMap[p] = e
            if e then
                e.nameLbl.Text = p.Name
                local thumb = resolveThumb(p.UserId)
                paint(e, ally and "ally" or "enemy",
                    ally and Color3.fromRGB(90, 230, 110) or Color3.fromRGB(255, 70, 70),
                    thumb, "👤")
                e.distLbl.Text = distTo(e.part.Position) .. "m"
            end
        end
    end
end))

track(Players.PlayerRemoving:Connect(function(p)
    destroyEspPair(playerEspMap[p])
    playerEspMap[p] = nil
    thumbCache[p.UserId] = nil
end))

-- ============================================================
-- SEA BEAST ESP
-- ============================================================
local SEA_BEAST_NAMES = { "SeaBeast", "TerrorJaw", "Leviathan", "Shark", "SeaSerpent" }

local findSeaBeasts = cached(function()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and d ~= LP.Character and not Players:GetPlayerFromCharacter(d) then
            local folder = d.Parent and d.Parent.Name
            local match = folder == "SeaBeasts" or folder == "SeaBeast" or folder == "SeaBeastFolder"
            for _, n in ipairs(SEA_BEAST_NAMES) do
                if match then break end
                match = d.Name:find(n, 1, true) ~= nil
            end
            if match and d:FindFirstChildOfClass("Humanoid") then
                list[#list + 1] = d
            end
        end
    end
    return list
end, 3)

local function seaBeastStep()
    local live = {}
    for _, beast in ipairs(findSeaBeasts()) do
        local hum = beast.Parent and beast:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            local e = seaBeastEspMap[beast] or makeEspPair(beast, Color3.fromRGB(255, 140, 60), 4)
            seaBeastEspMap[beast] = e
            if e then
                live[beast] = true
                local hp = hum.MaxHealth > 0 and math.floor(hum.Health / hum.MaxHealth * 100) or 0
                e.nameLbl.Text = beast.Name
                paint(e, "seabeast", Color3.fromRGB(255, 140, 60))
                e.distLbl.Text = ("%dm  %d%%"):format(distTo(e.part.Position), hp)
            end
        end
    end
    prune(seaBeastEspMap, live)
end

local function setSeaBeastESP(on)
    seaBeastEspOn = on
    if on then startLoop("seabeast", seaBeastStep)
    else stopLoop("seabeast"); clearMap(seaBeastEspMap) end
end

-- ============================================================
-- CHEST ESP
-- ============================================================
local findChests = cached(function()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and d.Name:lower():find("chest") then
            list[#list + 1] = d
        end
    end
    return list
end, 4)

local function chestStep()
    local live = {}
    for _, ch in ipairs(findChests()) do
        if ch.Parent then
            local e = chestEspMap[ch] or makeEspPair(ch, Color3.fromRGB(255, 210, 60), 3)
            chestEspMap[ch] = e
            if e then
                live[ch] = true
                e.nameLbl.Text = ch.Name
                paint(e, "chest", Color3.fromRGB(255, 210, 60))
                e.distLbl.Text = distTo(e.part.Position) .. "m"
            end
        end
    end
    prune(chestEspMap, live)
end

local function setChestESP(on)
    chestEspOn = on
    if on then startLoop("chest", chestStep)
    else stopLoop("chest"); clearMap(chestEspMap) end
end

-- ============================================================
-- BERRY ESP
-- ============================================================
local BERRY_COLORS = {
    ["Red Cherry"]   = Color3.fromRGB(214, 22, 29),
    ["Orange"]       = Color3.fromRGB(209, 139, 0),
    ["Yellow Star"]  = Color3.fromRGB(224, 227, 117),
    ["Green Toad"]   = Color3.fromRGB(136, 228, 43),
    ["Blue Icicle"]  = Color3.fromRGB(103, 170, 254),
    ["Purple Jelly"] = Color3.fromRGB(156, 0, 178),
    ["Pink Pig"]     = Color3.fromRGB(214, 120, 220),
    ["White Cloud"]  = Color3.fromRGB(230, 238, 255),
    ["FireFlower"]   = Color3.fromRGB(255, 55, 4),
    ["Debug"]        = Color3.fromRGB(128, 0, 213),
}

local BERRY_TAGS = { "BerryBush", "BerryBushStreamed" }
local lastBerryReport = -math.huge
local BERRY_MEMORY = 600

local function readBush(bush)
    local parent = bush.Parent
    if not parent then return {}, nil, {} end

    local names, pos, spots = {}, nil, {}
    local base = parent:GetAttribute("CFrame")
    for key, offset in pairs(parent:GetAttributes()) do
        if key:sub(1, 12) == "_BerryCFrame" then
            local name = bush:GetAttribute(key)
            if type(name) == "string" and name ~= "" then
                names[#names + 1] = name
                if not pos and typeof(base) == "CFrame" and typeof(offset) == "CFrame" then
                    pos = base:ToWorldSpace(offset).Position
                end
                if typeof(base) == "CFrame" and typeof(offset) == "CFrame" then
                    spots[#spots + 1] = { name = name, cf = base:ToWorldSpace(offset) }
                end
            end
        end
    end
    table.sort(names)

    local home = typeof(base) == "CFrame" and base.Position or nil
    if not pos then
        if typeof(base) == "CFrame" then
            pos = base.Position
        elseif parent:IsA("Model") or parent:IsA("BasePart") then
            pos = parent:GetPivot().Position
        end
    end
    return names, home or pos, spots
end

local function drawBerries(e, spots)
    local parts = {}
    for _, spot in ipairs(spots) do parts[#parts + 1] = spot.name .. tostring(spot.cf.Position) end
    table.sort(parts)
    local signature = table.concat(parts, "|")
    if e.signature == signature then return end
    e.signature = signature

    for _, child in ipairs(e.hl:GetChildren()) do
        if child ~= e.bb then child:Destroy() end
    end
    for _, spot in ipairs(spots) do
        local ok, err = pcall(function()
            local model = RS.Assets.Models.Berries:FindFirstChild(spot.name):Clone()
            for _, d in ipairs({ model, table.unpack(model:GetDescendants()) }) do
                if d:IsA("BasePart") then
                    d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
                elseif d:IsA("BaseScript") or d:IsA("ProximityPrompt") then
                    d:Destroy()
                end
            end
            model:PivotTo(spot.cf * CFrame.new(0, model:GetExtentsSize().Y * 0.15, 0))
            model.Parent = e.hl
        end)
        if not ok then logWarn("Berry model " .. spot.name .. ": " .. tostring(err)) end
    end
end

local function makeBerryMarker(pos)
    local anchor = Instance.new("Part")
    anchor.Name = "BFBerryMarker"
    anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
    anchor.Transparency = 1
    anchor.Size = Vector3.one
    anchor.Position = pos
    anchor.Parent = workspace

    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.fromOffset(200, 34)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.Parent = anchor

    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.GothamBold
    text.TextSize = 13
    text.TextStrokeTransparency = 0.3
    text.Parent = bb

    return { hl = anchor, bb = bb, text = text }
end

local function berryStep()
    local live, bushes = {}, {}
    for _, tag in ipairs(BERRY_TAGS) do
        for _, bush in ipairs(CollectionService:GetTagged(tag)) do bushes[bush] = true end
    end

    local tagged, shown, closest, closestD = 0, 0, nil, nil
    local now, sample = os.clock(), nil
    for bush in pairs(bushes) do
        tagged = tagged + 1
        sample = sample or bush
        local names, pos, spots = readBush(bush)
        if pos then
            local key = ("%d,%d,%d"):format(pos.X // 4, pos.Y // 4, pos.Z // 4)
            local e = berryEspMap[key]
            if not e or not e.hl.Parent then
                destroyEspPair(e)
                e = makeBerryMarker(pos)
                berryEspMap[key] = e
            end
            e.names, e.pos, e.seen = names, pos, now
            drawBerries(e, spots)
        end
    end

    for key, e in pairs(berryEspMap) do
        if now - e.seen <= BERRY_MEMORY and e.hl.Parent and e.bb.Parent then
            live[key] = true
            shown = shown + 1
            local hasBerry = #e.names > 0
            e.bb.Enabled = hasBerry or berryShowEmpty
            local text, d = hasBerry and table.concat(e.names, ", ") or "Empty bush", distTo(e.pos)
            local age = math.floor(now - e.seen)
            local note = age >= 5 and ("  (seen %ds ago)"):format(age) or ""
            e.text.Text = (style.icons and hasBerry and "🍒 " or "") .. text .. "\n" .. d .. "m" .. note
            e.text.TextColor3 = not hasBerry and C.dim or PALETTE[style.colors.berry]
                or BERRY_COLORS[e.names[1]] or Color3.fromRGB(255, 230, 90)
            if hasBerry and (not closestD or d < closestD) then closest, closestD = text, d end
        end
    end
    prune(berryEspMap, live)

    if farBerryStat then
        farBerryStat.Text = closest and ("%s (%dm)"):format(closest, closestD) or "-"
    end

    if shown == 0 and os.clock() - lastBerryReport >= 20 then
        lastBerryReport = os.clock()
        log("Berry ESP: " .. tagged .. " tagged bushes, nothing to show")
        if sample then
            log("Sample bush: " .. sample:GetFullName())
            for name, value in pairs(sample.Parent and sample.Parent:GetAttributes() or {}) do
                log("  parent " .. name .. " = " .. tostring(value))
            end
            for name, value in pairs(sample:GetAttributes()) do
                log("  " .. name .. " = " .. tostring(value))
            end
        end
    end
end

local function setBerryESP(on)
    berryEspOn = on
    if on then
        startLoop("berry", berryStep)
    else
        stopLoop("berry")
        clearMap(berryEspMap)
        if farBerryStat then farBerryStat.Text = "-" end
    end
end

-- ============================================================
-- BOAT ESP
-- ============================================================
local findBoats = cached(function()
    local folder = workspace:FindFirstChild("Boats")
    return folder and folder:GetChildren() or {}
end, 2)

local BOAT_HIDE_DISTANCE = 80
local BOAT_FULL_DISTANCE = 160

local function fadeEsp(e, alpha, time)
    local function tween(obj, goal)
        TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Linear), goal):Play()
    end
    local text = { TextTransparency = 1 - alpha, TextStrokeTransparency = 1 - 0.4 * alpha }
    tween(e.nameLbl, text)
    tween(e.distLbl, text)
    tween(e.bg, { BackgroundTransparency = style.background and 1 - 0.65 * alpha or 1 })
    tween(e.hl, { FillTransparency = 1 - 0.45 * alpha, OutlineTransparency = 1 - alpha })
end

local function boatStep()
    local live = {}
    for _, boat in ipairs(findBoats()) do
        if boat.Parent and boat:IsA("Model") then
            local e = boatEspMap[boat]
            if not e then
                e = makeEspPair(boat, Color3.fromRGB(80, 230, 180), 6)
                if e then fadeEsp(e, 0, 0) end
                boatEspMap[boat] = e
            end
            if e then
                live[boat] = true
                local d = distTo(boat:GetPivot().Position)
                local alpha = math.clamp((d - BOAT_HIDE_DISTANCE) / (BOAT_FULL_DISTANCE - BOAT_HIDE_DISTANCE), 0, 1)
                e.nameLbl.Text = boat.Name
                paint(e, "boat", Color3.fromRGB(80, 230, 180))
                e.distLbl.Text = d .. "m"
                fadeEsp(e, alpha, refreshInterval())
            end
        end
    end
    prune(boatEspMap, live)
end

local function setBoatESP(on)
    boatEspOn = on
    if on then startLoop("boat", boatStep)
    else stopLoop("boat"); clearMap(boatEspMap) end
end

-- ============================================================
-- ANTI-AFK
-- ============================================================
track(LP.Idled:Connect(function()
    if not antiAfkOn then return end
    if #UserInputService:GetKeysPressed() > 0
        or #UserInputService:GetMouseButtonsPressed() > 0 then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

-- ============================================================
-- UI
-- ============================================================
local function getTopGuiParent()
    if gethui then
        local ok, res = pcall(gethui)
        if ok and res then return res end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return LP:WaitForChild("PlayerGui")
end

local guiParent = getTopGuiParent()
local oldGui = guiParent:FindFirstChild("FruitEspUI")
if oldGui then pcall(function() oldGui:Destroy() end) end

local gui = Instance.new("ScreenGui")
gui.Name = "FruitEspUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2147483647
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = guiParent

local function corner(obj, r)
    Instance.new("UICorner", obj).CornerRadius = UDim.new(0, r)
end

local function box(parent, size, pos, color)
    local f = Instance.new("Frame")
    f.Size = size
    f.Position = pos or UDim2.new()
    f.BorderSizePixel = 0
    if color then f.BackgroundColor3 = color else f.BackgroundTransparency = 1 end
    f.Parent = parent
    return f
end

local function label(parent, text, size, pos, textSize, color, bold, align)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = text
    l.Size = size
    l.Position = pos
    l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
    l.TextSize = textSize
    l.TextColor3 = color
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Parent = parent
    return l
end

local function animate(obj, time, goal, style)
    local tween = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
    tween:Play()
    return tween
end

local function button(parent, text, size, pos, color)
    local b = Instance.new("TextButton")
    b.Text = text
    b.Size = size
    b.Position = pos
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.TextColor3 = C.text
    if color then b.BackgroundColor3 = color else b.BackgroundTransparency = 1 end
    b.Parent = parent

    b.AutoButtonColor = false
    local rest = color and 0 or 1
    local hover, press = color and 0.15 or 0.94, color and 0.35 or 0.85
    if not color then b.BackgroundColor3 = Color3.new(1, 1, 1) end
    local function fade(value) animate(b, 0.12, { BackgroundTransparency = value }) end
    b.MouseEnter:Connect(function() fade(hover) end)
    b.MouseLeave:Connect(function() fade(rest) end)
    b.MouseButton1Down:Connect(function() fade(press) end)
    b.MouseButton1Up:Connect(function() fade(hover) end)
    return b
end

local frame = box(gui, UDim2.fromOffset(320, 440), UDim2.fromScale(0.5, 0.5), C.bg)
frame.Name = "Main"
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Active = true
corner(frame, 12)
local stroke = Instance.new("UIStroke", frame)
stroke.Color = C.accent
stroke.Transparency = 0.5

local header = box(frame, UDim2.new(1, 0, 0, 56))
header.Active = true
label(header, "Blox Fruits Script", UDim2.new(1, -90, 0, 22), UDim2.fromOffset(16, 10), 18, C.accent, true)
label(header, "[L] hide  ·  drag top to move", UDim2.new(1, -90, 0, 16), UDim2.fromOffset(16, 32), 12, C.dim)

local function makeDot(color, x)
    local b = button(header, "", UDim2.fromOffset(12, 12), UDim2.new(1, x, 0, 16), color)
    corner(b, 6)
    return b
end

local closeBtn = makeDot(C.red, -26)

local tabBar = box(frame, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 56))
local tabLayout = Instance.new("UIListLayout", tabBar)
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Padding = UDim.new(0, 6)

local content = box(frame, UDim2.new(1, 0, 1, -94), UDim2.fromOffset(0, 94))
local pages, tabs = {}, {}
local page, order = nil, 0

local function showTab(name)
    for n, pg in pairs(pages) do
        pg.Visible = n == name
        animate(tabs[n], 0.2, { BackgroundColor3 = n == name and C.accent or C.panel })
        if n == name then
            pg.Position = UDim2.fromOffset(24, 0)
            animate(pg, 0.25, { Position = UDim2.new() })
        end
    end
end

local function makeTab(name)
    order = order + 1
    local tab = button(tabBar, name, UDim2.new(0.25, -5, 1, 0), UDim2.new(), C.panel)
    tab.LayoutOrder = order
    corner(tab, 6)

    page = Instance.new("ScrollingFrame")
    page.Size = UDim2.fromScale(1, 1)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.CanvasSize = UDim2.new()
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Parent = content

    local pad = Instance.new("UIPadding", page)
    pad.PaddingBottom = UDim.new(0, 10)
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)

    local layout = Instance.new("UIListLayout", page)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)

    pages[name], tabs[name] = page, tab
    tab.MouseButton1Click:Connect(function()
        showTab(name)
        lastTab = name
        saveConfig()
    end)
end

local function row(height, color)
    order = order + 1
    local f = box(page, UDim2.new(1, 0, 0, height), nil, color)
    f.LayoutOrder = order
    if color then corner(f, 8) end
    return f
end

local function makeRegionSelector()
    local head = row(42, C.panel)
    label(head, "Region", UDim2.new(0.35, 0, 1, 0), UDim2.fromOffset(12, 0), 14, C.text, true)
    local value = label(head, hopRegion .. "  ▾", UDim2.new(0.65, -24, 1, 0), UDim2.fromScale(0.35, 0), 13, C.accent, true, Enum.TextXAlignment.Right)
    local hit = button(head, "", UDim2.fromScale(1, 1), UDim2.new())
    corner(hit, 8)

    local holder = row(0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.Visible = false
    Instance.new("UIListLayout", holder).Padding = UDim.new(0, 2)

    local loading = false
    hit.MouseButton1Click:Connect(function()
        if holder.Visible then holder.Visible = false return end
        if loading then return end
        loading = true
        value.Text = "loading..."
        local counts = {}
        for _, s in ipairs(fetchServers() or {}) do
            local country = s.region:match("^[^,]+") or s.region
            counts[country] = (counts[country] or 0) + 1
        end
        loading = false
        value.Text = hopRegion .. "  ▾"

        for _, child in ipairs(holder:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end
        local names = {}
        for name in pairs(counts) do names[#names + 1] = name end
        table.sort(names)
        table.insert(names, 1, "Any")
        for _, name in ipairs(names) do
            local text = counts[name] and ("%s  (%d)"):format(name, counts[name]) or name
            local b = button(holder, text, UDim2.new(1, 0, 0, 28), UDim2.new(), C.line)
            corner(b, 6)
            b.MouseButton1Click:Connect(function()
                hopRegion = name
                value.Text = name .. "  ▾"
                holder.Visible = false
                saveConfig()
            end)
        end
        holder.Visible = true
    end)
end

local function makeToggle(name, desc, defaultOn, callback)
    local f = row(50, C.panel)
    label(f, name, UDim2.new(1, -74, 0, 18), UDim2.fromOffset(12, 8), 14, C.text, true)
    label(f, desc, UDim2.new(1, -74, 0, 15), UDim2.fromOffset(12, 27), 12, C.dim)

    local knob = button(f, "", UDim2.fromOffset(42, 22), UDim2.new(1, -52, 0.5, -11), C.panel)
    knob.AutoButtonColor = false
    corner(knob, 11)
    local dot = box(knob, UDim2.fromOffset(16, 16), UDim2.fromOffset(3, 3), C.dim)
    corner(dot, 8)

    local state = defaultOn
    local function apply()
        animate(dot, 0.2, {
            Position = state and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3),
            BackgroundColor3 = state and Color3.new(1, 1, 1) or C.dim,
        }, Enum.EasingStyle.Back)
        animate(knob, 0.2, { BackgroundColor3 = state and C.accent or C.line })
        callback(state)
    end
    knob.MouseButton1Click:Connect(function()
        state = not state
        apply()
        saveConfig()
    end)
    if state then apply() end
    return function(on)
        if state == on then return end
        state = on
        apply()
        saveConfig()
    end, f
end

local function makeButton(name, callback)
    local f = row(42, C.panel)
    label(f, name, UDim2.new(1, -40, 1, 0), UDim2.fromOffset(12, 0), 14, C.text, true)
    label(f, "›", UDim2.fromOffset(20, 42), UDim2.new(1, -24, 0, 0), 22, C.dim, true)
    local hit = button(f, "", UDim2.fromScale(1, 1), UDim2.new(), nil)
    corner(hit, 8)
    hit.ZIndex = 3
    hit.MouseButton1Click:Connect(callback)
end

local function makeStatRow(name)
    local f = row(34, C.panel)
    label(f, name, UDim2.new(0.45, -12, 1, 0), UDim2.fromOffset(12, 0), 13, C.dim)
    return label(f, "-", UDim2.new(0.55, -12, 1, 0), UDim2.fromScale(0.45, 0), 13, C.text, true, Enum.TextXAlignment.Right)
end

hudFrame = box(gui, UDim2.fromOffset(250, 96), UDim2.new(1, -12, 0.5, -10), Color3.fromRGB(20, 20, 24))
hudFrame.AnchorPoint = Vector2.new(1, 1)
hudFrame.Visible = false
hudFrame.ZIndex = 50
corner(hudFrame, 8)
local hudStroke = Instance.new("UIStroke", hudFrame)
hudStroke.Color = C.accent
hudStroke.Transparency = 0.5
label(hudFrame, "SERVER HOP", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 6), 10, C.dim, true)
hudStatusLbl = label(hudFrame, "Idle", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 22), 12, C.accent, true)
hudSubLbl = label(hudFrame, "", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 41), 10, C.dim)
local hudCancel = button(hudFrame, "Cancel server hop", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 60), C.red)
corner(hudCancel, 6)
hudCancel.MouseButton1Click:Connect(cancelServerHop)

makeTab("Hop")
makeRegionSelector()
makeButton("Server Hop", function() task.spawn(serverHop, false) end)
makeButton("Low Player Server Hop", function() task.spawn(serverHop, true) end)

makeTab("ESP")
local function espCard(name, desc, on, callback, options)
    local card = row(0, C.panel)
    card.AutomaticSize = Enum.AutomaticSize.Y
    local list = Instance.new("UIListLayout", card)
    list.SortOrder = Enum.SortOrder.LayoutOrder

    local outer = page
    page = card
    local _, head = makeToggle(name, desc, on, callback)
    head.BackgroundTransparency = 1

    if options then
        local strip = row(36)
        local layout = Instance.new("UIListLayout", strip)
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        layout.Padding = UDim.new(0, 8)
        for _, option in ipairs(options) do
            local state = option.on
            local chip = button(strip, "", UDim2.new(0.5, -14, 0, 26), UDim2.new(), C.bg)
            corner(chip, 13)
            local edge = Instance.new("UIStroke", chip)
            edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            local function paintChip()
                local color = state and option.color or C.dim
                chip.Text = (state and "✓  " or "") .. option.text
                chip.TextColor3 = color
                edge.Color = state and option.color or C.line
            end
            chip.MouseButton1Click:Connect(function()
                state = not state
                option.set(state)
                paintChip()
                saveConfig()
            end)
            paintChip()
        end
    end
    page = outer
    return card
end

espCard("Fruit ESP", "Ground fruits + distance", fruitEspOn, setFruitESP)
do
-- ---------- Player lines ----------
local playerCard = espCard("Player ESP", "Players + distance", playerEspOn, setPlayerESP, {
    { text = "Allies", color = C.green, on = showAllies, set = function(v) showAllies = v end },
    { text = "Enemies", color = C.red, on = showEnemies, set = function(v) showEnemies = v end },
})
local outer = page
page = playerCard
style.lineRange = style.lineRange or 500
do local _, head = makeToggle("Lines to allies", "Line to allies in range", style.lineAllies, function(on) style.lineAllies = on end); head.BackgroundTransparency = 1 end
do local _, head = makeToggle("Lines to enemies", "Line to enemies in range", style.lineEnemies, function(on) style.lineEnemies = on end); head.BackgroundTransparency = 1 end

do
    local MIN, MAX = 50, 3000
    local f = row(50)
    local title = label(f, "", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 6), 13, C.text, true)
    local bar = box(f, UDim2.new(1, -24, 0, 8), UDim2.fromOffset(12, 32), C.line)
    corner(bar, 4)
    local fill = box(bar, UDim2.fromScale(0, 1), nil, C.accent)
    corner(fill, 4)
    local hit = button(f, "", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 24))
    local function show()
        title.Text = "Line range: " .. style.lineRange .. "m"
        fill.Size = UDim2.fromScale(math.clamp((style.lineRange - MIN) / (MAX - MIN), 0, 1), 1)
    end
    local dragging = false
    local function set(x)
        local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
        style.lineRange = math.floor((MIN + a * (MAX - MIN)) / 50 + 0.5) * 50
        show()
    end
    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
    end
    hit.InputBegan:Connect(function(i)
        if isPress(i) then dragging = true; set(i.Position.X) end
    end)
    track(UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            set(i.Position.X)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(i)
        if dragging and isPress(i) then dragging = false; saveConfig() end
    end))
    show()
end

page = outer

local lines = {}
local RADIUS = 14
local ring = box(gui, UDim2.fromOffset(RADIUS * 2, RADIUS * 2), UDim2.fromScale(0.5, 0.5))
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Visible = false
corner(ring, RADIUS)
local ringStroke = Instance.new("UIStroke", ring)
ringStroke.Color = C.text
ringStroke.Transparency = 0.3

track(RunService.RenderStepped:Connect(function()
    for _, l in pairs(lines) do l.Visible = false end
    local cam = workspace.CurrentCamera
    local on = cam ~= nil and playerEspOn and (style.lineAllies or style.lineEnemies) == true
    ring.Visible = on
    if not on then return end
    local size = cam.ViewportSize
    local center = size / 2
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local root = ch and ch:FindFirstChild("HumanoidRootPart")
        if root and distTo(root.Position) <= style.lineRange then
            local ally = isAlly(p)
            local wanted
            if ally then wanted = style.lineAllies else wanted = style.lineEnemies end
            if wanted then
                local pos = cam:WorldToViewportPoint(root.Position)
                local offset = Vector2.new(pos.X, pos.Y) - center
                if pos.Z <= 0 then
                    -- behind the camera: use the direction relative to the camera
                    local rel = cam.CFrame:PointToObjectSpace(root.Position)
                    local dir = Vector2.new(rel.X, -rel.Y)
                    dir = dir.Magnitude > 0.001 and dir.Unit or Vector2.new(0, 1)
                    offset = dir * (size.X + size.Y)
                end
                -- keep the end of the line on screen
                local fit = math.min(1,
                    (center.X - 8) / math.max(math.abs(offset.X), 1),
                    (center.Y - 8) / math.max(math.abs(offset.Y), 1))
                offset = offset * fit
                local length = offset.Magnitude - RADIUS
                if length > 0 then
                    local l = lines[p]
                    if not l then
                        l = box(gui, UDim2.new(), nil, C.text)
                        l.AnchorPoint = Vector2.new(0.5, 0.5)
                        l.ZIndex = 0
                        lines[p] = l
                    end
                    local mid = center + offset.Unit * (RADIUS + length / 2)
                    l.Size = UDim2.fromOffset(length, 2)
                    l.Position = UDim2.fromOffset(mid.X, mid.Y)
                    l.Rotation = math.deg(math.atan2(offset.Y, offset.X))
                    l.BackgroundColor3 = ally and C.green or C.red
                    l.Visible = true
                end
            end
        end
    end
end))

track(Players.PlayerRemoving:Connect(function(p)
    if lines[p] then lines[p]:Destroy(); lines[p] = nil end
end))

end

espCard("Sea Beast ESP", "Sea beasts + HP", seaBeastEspOn, setSeaBeastESP)
espCard("Chest ESP", "Chests on the map", chestEspOn, setChestESP)
espCard("Boat ESP", "Boats + distance", boatEspOn, setBoatESP)
espCard("Berry ESP", "Berries + distance", berryEspOn, setBerryESP, {
    { text = "Empty bushes", color = C.yellow, on = berryShowEmpty, set = function(v) berryShowEmpty = v end },
    { text = "Scan whole map", color = C.yellow, on = berryScanMap, set = function(v) berryScanMap = v end },
})
farBerryStat = makeStatRow("Closest berry")

local scanStat
local scanning = false
local function scanIslands()
    if scanning then return end
    if not berryEspOn then scanStat.Text = "turn Berry ESP on" return end
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local locations = origin and origin:FindFirstChild("Locations")
    if not locations then
        scanStat.Text = "no island list"
        logWarn("Scan: workspace._WorldOrigin.Locations not found")
        return
    end
    scanning = true
    local islands = locations:GetChildren()
    for i, island in ipairs(islands) do
        if not alive or not berryEspOn then break end
        if island:IsA("PVInstance") then
            scanStat.Text = ("%d/%d"):format(i, #islands)
            local ok, err = pcall(function()
                LP:RequestStreamAroundAsync(island:GetPivot().Position, 5)
            end)
            if not ok then logWarn("Scan " .. island.Name .. ": " .. tostring(err)) end
            task.wait(1)
            if berryEspOn then pcall(berryStep) end
        end
    end
    scanning = false
    local found = 0
    for _ in pairs(berryEspMap) do found = found + 1 end
    scanStat.Text = found .. " bushes"
    log("Scan finished: " .. found .. " bushes remembered")
end

makeButton("Scan all islands", function() task.spawn(scanIslands) end)
scanStat = makeStatRow("Island scan")

task.spawn(function()
    local lastScan = -math.huge
    while alive do
        if not (berryEspOn and berryScanMap) then
            lastScan = -math.huge
        elseif os.clock() - lastScan >= BERRY_MEMORY - 60 and LP.Character then
            lastScan = os.clock()
            local ok, err = pcall(scanIslands)
            if not ok then logWarn("Auto scan: " .. tostring(err)) end
        end
        task.wait(2)
    end
end)

makeTab("Boost")
local switches = {}
local function boostToggle(key, name, desc)
    switches[key] = makeToggle(name, desc, boost[key], function(on) setBoost(key, on) end)
end
local function setAll(on)
    for _, flip in pairs(switches) do flip(on) end
end

makeButton("Max boost (all on)", function() setAll(true) end)
makeButton("Restore normal graphics", function() setAll(false) end)
boostToggle("textures", "Flat textures", "Smooth parts, hide decals (water untouched)")
boostToggle("vfx", "Reduce VFX + SFX", "Fewer particles, quieter effects")
boostToggle("shadows", "No shadows or fog", "Simpler lighting")
boostToggle("noShake", "No camera shake", "Keeps the screen still")
boostToggle("uncap", "Unlock FPS", "Raise the cap to 240")
switches.fast = makeToggle("Slow ESP refresh", "ESP updates once a second", fastModeOn, function(on)
    fastModeOn = on
end)
makeToggle("AFK black screen", "Stops 3D drawing to save power", false, function(on)
    pcall(function() RunService:Set3dRenderingEnabled(not on) end)
end)

makeTab("Misc")
makeToggle("Anti-AFK", "Prevent the 20-min idle kick", antiAfkOn, function(s)
    antiAfkOn = s
end)

label(row(24), "RACE V4", UDim2.fromScale(1, 1), UDim2.fromOffset(4, 0), 11, C.dim, true)
makeButton("Check V4 progress", function()
    local ok, v = call("RaceV4Progress", "Check")
    progressLbl.Text = ok and tostring(v) or "error"
    log("V4 progress: " .. tostring(v))
end)
progressLbl = makeStatRow("V4 progress")
label(row(24), "ESP STYLE", UDim2.fromScale(1, 1), UDim2.fromOffset(4, 0), 11, C.dim, true)
makeToggle("Glow", "Highlight things through walls", style.glow, function(on) style.glow = on end)
makeToggle("Text background", "Dark box behind names", style.background, function(on) style.background = on end)
makeToggle("Icons", "Fruit, berry and player icons", style.icons, function(on) style.icons = on end)

for _, item in ipairs({
    { "fruit", "Fruit color" }, { "seabeast", "Sea beast color" },
    { "chest", "Chest color" }, { "berry", "Berry color" }, { "boat", "Boat color" },
}) do
    local kind = item[1]
    local f = row(38, C.panel)
    label(f, item[2], UDim2.new(0.5, 0, 1, 0), UDim2.fromOffset(12, 0), 13, C.text, true)
    local value = label(f, "", UDim2.new(0.5, -12, 1, 0), UDim2.fromScale(0.5, 0), 13, C.text, true, Enum.TextXAlignment.Right)
    local function refresh()
        local name = PALETTE[style.colors[kind]] and style.colors[kind] or "Default"
        value.Text = "● " .. name
        value.TextColor3 = PALETTE[name] or C.dim
    end
    local hit = button(f, "", UDim2.fromScale(1, 1), UDim2.new())
    corner(hit, 8)
    hit.MouseButton1Click:Connect(function()
        local index = table.find(COLOR_NAMES, style.colors[kind] or "Default") or 1
        style.colors[kind] = COLOR_NAMES[index % #COLOR_NAMES + 1]
        refresh()
        saveConfig()
    end)
    refresh()
end

showTab(pages[lastTab] and lastTab or "Hop")

local statusLbl = label(gui, "UI: SHOW  [L]", UDim2.fromOffset(180, 24), UDim2.new(1, -190, 1, -34), 13, C.accent, true, Enum.TextXAlignment.Center)
statusLbl.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
statusLbl.BackgroundTransparency = 0.2
corner(statusLbl, 4)
statusLbl.Text = "UI: HIDDEN  [L]"
statusLbl.TextColor3 = C.red

local function statusText(fps)
    return ("UI: %s [L]  ·  %d FPS"):format(uiHidden and "HIDDEN" or "SHOW", fps)
end
local frames, since, lastFps = 0, os.clock(), 0
track(RunService.RenderStepped:Connect(function()
    frames = frames + 1
    if os.clock() - since >= 1 then
        lastFps = math.floor(frames / (os.clock() - since) + 0.5)
        frames, since = 0, os.clock()
        statusLbl.Text = statusText(lastFps)
    end
end))

local scale = Instance.new("UIScale", frame)

local function fitScale()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return 1 end
    return math.min(1, (screen.X - 10) / 320, (screen.Y - 10) / 440)
end

local function clampPosition(x, y)
    local screen, fit = gui.AbsoluteSize, fitScale()
    local maxX = math.max(0, (screen.X - 320 * fit) / 2)
    local maxY = math.max(0, (screen.Y - 440 * fit) / 2)
    return UDim2.new(0.5, math.clamp(x, -maxX, maxX), 0.5, math.clamp(y, -maxY, maxY))
end

local function popIn()
    frame.Visible = true
    scale.Scale = fitScale() * 0.7
    animate(scale, 0.3, { Scale = fitScale() }, Enum.EasingStyle.Back)
end

local function popOut(done)
    local tween = animate(scale, 0.18, { Scale = fitScale() * 0.7 })
    tween.Completed:Connect(done)
end

track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    scale.Scale = fitScale()
    frame.Position = clampPosition(frame.Position.X.Offset, frame.Position.Y.Offset)
end))

frame.Visible = false

hudFrame:GetPropertyChangedSignal("Visible"):Connect(function()
    if hudFrame.Visible then
        hudFrame.Position = UDim2.new(1, 270, 0.5, -10)
        animate(hudFrame, 0.35, { Position = UDim2.new(1, -12, 0.5, -10) }, Enum.EasingStyle.Back)
    end
end)

local dragInput, dragStart, startPos

header.InputBegan:Connect(function(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        dragInput, dragStart, startPos = input, input.Position, frame.Position
    end
end)

track(UserInputService.InputChanged:Connect(function(input)
    if not dragInput then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
        local delta = input.Position - dragStart
        frame.Position = clampPosition(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragInput = nil
    end
end))

local function killAll()
    alive = false
    genv.__FruitEspCleanup = nil
    pcall(function() gui:Destroy() end)

    local function step(name, fn)
        task.spawn(function()
            local ok, err = pcall(fn)
            if not ok then logWarn("Shutdown (" .. name .. "): " .. tostring(err)) end
        end)
    end

    step("server hop", cancelServerHop)
    step("connections", function()
        for _, c in ipairs(connections) do c:Disconnect() end
    end)
    step("esp", function()
        for _, map in ipairs({ fruitEspMap, playerEspMap, seaBeastEspMap, chestEspMap, boatEspMap, berryEspMap }) do
            clearMap(map)
        end
        for _, c in ipairs(currentClusters) do
            releaseCluster(c.billboard)
        end
        currentClusters = {}
        clusterPool = {}
        if fruitPoolPart then
            pcall(function() fruitPoolPart:Destroy() end)
        end
    end)
    step("graphics", function()
        for key in pairs(stores) do restore(key) end
    end)
    step("effects", function() if boost.vfx then setVfx(false) end end)
    step("camera shake", function() if shakerStopped then setNoShake(false) end end)
    step("fps cap", function() if boost.uncap and setfpscap then setfpscap(60) end end)
    step("rendering", function() RunService:Set3dRenderingEnabled(true) end)
    log("Shutdown complete")
end
genv.__FruitEspCleanup = killAll

local closing = false
closeBtn.MouseButton1Click:Connect(function()
    if closing then return end
    closing = true
    popOut(killAll)
end)

local function toggleUi()
    if closing then return end
    uiHidden = not uiHidden
    if uiHidden then
        popOut(function()
            if uiHidden then frame.Visible = false end
        end)
    else
        popIn()
    end
    statusLbl.Text = statusText(lastFps)
    statusLbl.TextColor3 = uiHidden and C.red or C.accent
end

track(UserInputService.InputBegan:Connect(function(input, processed)
    if processed or input.KeyCode ~= HIDE_KEY then return end
    toggleUi()
end))

local statusHit = button(statusLbl, "", UDim2.fromScale(1, 1), UDim2.new())
corner(statusHit, 4)
statusHit.MouseButton1Click:Connect(toggleUi)

do
    local toast = box(gui, UDim2.fromOffset(310, 76), UDim2.new(1, 330, 0.5, -10), Color3.fromRGB(20, 20, 24))
    toast.AnchorPoint = Vector2.new(1, 1)
    toast.ZIndex = 49
    corner(toast, 8)
    local outline = Instance.new("UIStroke", toast)
    outline.Color = C.accent
    outline.Transparency = 0.5
    label(toast, "Script loaded", UDim2.new(1, -28, 0, 26), UDim2.fromOffset(14, 13), 18, C.accent, true)
    label(toast, "Press L or click the FPS box to open", UDim2.new(1, -28, 0, 18), UDim2.fromOffset(14, 43), 13, C.dim)

    animate(toast, 0.35, { Position = UDim2.new(1, -12, 0.5, -10) }, Enum.EasingStyle.Back)
    task.delay(6, function()
        if not toast.Parent then return end
        animate(toast, 0.3, { Position = UDim2.new(1, 330, 0.5, -10) }).Completed:Connect(function()
            toast:Destroy()
        end)
    end)
end

log("Ready. Press L to open, F9 for console logs.")