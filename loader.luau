-- Loader: runs the scripts from the workspace folder or from github.com/MC7DZ/script
if not game:IsLoaded() then game.Loaded:Wait() end
local HttpService = game:GetService("HttpService")
local genv = (getgenv and getgenv()) or _G
if genv.__LoaderCleanup then pcall(genv.__LoaderCleanup) end
if genv.__LoaderGui then pcall(function() genv.__LoaderGui:Destroy() end) end

local SCRIPTS = {
    { name = "Blox Fruits", file = "bloxfruits.luau", place = 2753915549, gui = "FruitEspUI", title = "Blox Fruits Script", cleanup = "__FruitEspCleanup" },
    { name = "Project Slayers 2", file = "projectslayers.luau", place = 107465073996062, gui = "PS2AfkUI", title = "Project Slayers 2", cleanup = "__PS2Cleanup" },
}
local CONFIG = "loader_settings.json"
local cfg = { auto = true, games = {} }
pcall(function()
    local d = HttpService:JSONDecode(readfile(CONFIG))
    cfg.auto, cfg.games = d.auto ~= false, d.games or {}
end)
local function save() pcall(function() writefile(CONFIG, HttpService:JSONEncode(cfg)) end) end

local root
if gethui then root = gethui() else root = game:GetService("CoreGui") end

local bg, panel = Color3.fromRGB(34, 34, 37), Color3.fromRGB(52, 52, 57)
local accent, white = Color3.fromRGB(214, 48, 60), Color3.fromRGB(238, 238, 240)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "LoaderUI", false, 2147483647
gui.Parent = root
genv.__LoaderGui = gui

-- check auto pick first, so the menu never flashes when a script will launch directly
local autoPick
if cfg.auto then
    local name = cfg.games[tostring(game.GameId)] or (game.GameId == 994732206 and "Blox Fruits")
    for _, s in ipairs(SCRIPTS) do
        if s.name == name then autoPick = s end
    end
end
gui.Enabled = autoPick == nil

local function make(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    Instance.new("UICorner", o).CornerRadius = UDim.new(0, 8)
    return o
end
local function button(parent, text, size, pos, color)
    return make("TextButton", parent, { Text = text, Size = size, Position = pos, BackgroundColor3 = color,
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0 })
end

local frame = make("Frame", gui, { Size = UDim2.fromOffset(320, 278), Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = bg })
local stroke = Instance.new("UIStroke", frame)
stroke.Color, stroke.Transparency = accent, 0.5
make("TextLabel", frame, { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Text = "Choose a game",
    TextColor3 = accent, Font = Enum.Font.GothamBold, TextSize = 18 })
local status = make("TextLabel", frame, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 250),
    BackgroundTransparency = 1, Text = "", TextColor3 = white, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true })

local function cleanAll()
    for _, s in ipairs(SCRIPTS) do
        if genv[s.cleanup] then pcall(genv[s.cleanup]); genv[s.cleanup] = nil end
    end
end

local function addBack(s)
    local screen = root:WaitForChild(s.gui, 5)
    if not screen then return false end
    for _, d in ipairs(screen:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text == s.title then
            local header = d.Parent
            for _, l in ipairs(header:GetChildren()) do
                if l:IsA("TextLabel") then l.Position = l.Position + UDim2.fromOffset(32, 0) end
            end
            local back = button(header, "‹", UDim2.fromOffset(28, 28), UDim2.fromOffset(12, 14), panel)
            back.TextSize = 22
            back.MouseButton1Click:Connect(function()
                task.defer(function()
                    cleanAll()
                    gui.Enabled, status.Text = true, ""
                end)
            end)
            return true
        end
    end
    return false
end

-- Uses the workspace file if there is one, otherwise downloads it from GitHub
local BASE = "https://raw.githubusercontent.com/MC7DZ/script/main/"

local function getSource(file)
    if isfile and isfile(file) then return readfile(file) end
    local ok, body = pcall(function() return game:HttpGet(BASE .. file) end)
    if ok and body ~= "" and not body:match("^404") then return body end
    warn("[Loader] Could not download " .. BASE .. file .. ": " .. tostring(body))
    return nil
end

local function run(s)
    status.Text = "Loading " .. s.name .. "..."
    local source = getSource(s.file)
    if not source then gui.Enabled, status.Text = true, "Not found locally or on GitHub: " .. s.file return end
    local chunk, err = loadstring(source)
    if not chunk then gui.Enabled, status.Text = true, "Error, see F9" warn(err) return end
    cleanAll()
    gui.Enabled = false
    task.spawn(chunk)
    if not addBack(s) then
        gui.Enabled, status.Text = true, s.name .. " did not start (wrong game? see F9)"
        return
    end
    cfg.games[tostring(game.GameId)] = s.name
    save()
end

-- ---------- Drag (top bar) ----------
local UIS = game:GetService("UserInputService")
local connections = {}
local header = make("Frame", frame, { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Active = true })
local dragInput, dragStart, startPos
header.InputBegan:Connect(function(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        dragInput, dragStart, startPos = input, input.Position, frame.Position
    end
end)
connections[1] = UIS.InputChanged:Connect(function(input)
    if not dragInput then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
        local delta = input.Position - dragStart
        local screen, size = gui.AbsoluteSize, frame.AbsoluteSize
        local maxX = math.max(0, (screen.X - size.X) / 2)
        local maxY = math.max(0, (screen.Y - size.Y) / 2)
        frame.Position = UDim2.new(0.5, math.clamp(startPos.X.Offset + delta.X, -maxX, maxX),
            0.5, math.clamp(startPos.Y.Offset + delta.Y, -maxY, maxY))
    end
end)
connections[2] = UIS.InputEnded:Connect(function(input)
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragInput = nil
    end
end)

local function killLoader()
    cleanAll()
    for _, c in ipairs(connections) do c:Disconnect() end
    genv.__LoaderGui, genv.__LoaderCleanup = nil, nil
    gui:Destroy()
end
genv.__LoaderCleanup = killLoader
cleanAll() -- stop scripts left over from an earlier run

-- ---------- Close (kills everything) ----------
local close = button(frame, "", UDim2.fromOffset(12, 12), UDim2.new(1, -26, 0, 16), Color3.fromRGB(220, 80, 80))
close:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
close.MouseButton1Click:Connect(killLoader)

-- ---------- Game cards ----------
for i, s in ipairs(SCRIPTS) do
    local card = button(frame, "", UDim2.fromOffset(142, 142), UDim2.fromOffset(12 + (i - 1) * 154, 46), panel)
    local icon = make("ImageLabel", card, { Size = UDim2.fromOffset(100, 100), Position = UDim2.fromOffset(21, 10),
        BackgroundTransparency = 1 })
    make("TextLabel", card, { Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, 114),
        BackgroundTransparency = 1, Text = s.name, TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 13 })
    task.spawn(function()
        -- game icons are looked up by universe ID, so get that from the place ID
        local ok, data = pcall(function()
            return HttpService:JSONDecode(game:HttpGet(
                "https://apis.roblox.com/universes/v1/places/" .. s.place .. "/universe"))
        end)
        if ok and data.universeId then
            icon.Image = "rbxthumb://type=GameIcon&id=" .. data.universeId .. "&w=150&h=150"
        else
            warn("[Loader] No logo for " .. s.name)
        end
    end)
    card.MouseButton1Click:Connect(function() run(s) end)
end

-- ---------- Auto pick switch ----------
local row = make("Frame", frame, { Size = UDim2.new(1, -24, 0, 50), Position = UDim2.fromOffset(12, 196),
    BackgroundColor3 = panel })
local function text(value, y, size, color, font)
    make("TextLabel", row, { Size = UDim2.new(1, -74, 0, 16), Position = UDim2.fromOffset(12, y), Text = value,
        BackgroundTransparency = 1, TextColor3 = color, TextSize = size, Font = font,
        TextXAlignment = Enum.TextXAlignment.Left })
end
text("Auto pick", 9, 14, white, Enum.Font.GothamBold)
text("Launch this game's script", 28, 11, Color3.fromRGB(160, 160, 166), Enum.Font.Gotham)
local knob = button(row, "", UDim2.fromOffset(42, 22), UDim2.new(1, -52, 0.5, -11), panel)
local dot = make("Frame", knob, { Size = UDim2.fromOffset(16, 16) })
local function paint()
    knob.BackgroundColor3 = cfg.auto and accent or Color3.fromRGB(80, 80, 86)
    dot.BackgroundColor3 = cfg.auto and Color3.new(1, 1, 1) or Color3.fromRGB(160, 160, 166)
    dot:TweenPosition(cfg.auto and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3), "Out", "Back", 0.2, true)
end
knob.MouseButton1Click:Connect(function() cfg.auto = not cfg.auto; paint(); save() end)
paint()

if autoPick then run(autoPick) end