-- Project Slayers 2  |  [L] show/hide menu  [K] AFK unload
if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local LP = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.__PS2Cleanup then pcall(genv.__PS2Cleanup) end

local CONFIG_FILE, CAPS = "ps2_afk_config.json", { 5, 10, 15, 30, 60 }
local opts = { black = true, render = true, menus = true, coreui = true, mute = true, cap = true, fps = 15,
    antiAfk = false, esp = false, shadows = false, effects = false, uncap = false }
pcall(function()
    for k, v in pairs(HttpService:JSONDecode(readfile(CONFIG_FILE))) do
        if type(v) == type(opts[k]) then opts[k] = v end
    end
end)
local function save() pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(opts)) end) end

local C = { bg = Color3.fromRGB(34, 34, 37), panel = Color3.fromRGB(52, 52, 57), line = Color3.fromRGB(80, 80, 86),
    accent = Color3.fromRGB(214, 48, 60), text = Color3.fromRGB(238, 238, 240), dim = Color3.fromRGB(160, 160, 166) }
local connections = {}
local function track(c) connections[#connections + 1] = c return c end

local function make(class, parent, props, radius)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    if radius then Instance.new("UICorner", o).CornerRadius = UDim.new(0, radius) end
    return o
end
local function animate(o, time, goal, easing)
    local tw = TweenService:Create(o, TweenInfo.new(time, easing or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
    tw:Play()
    return tw
end
local function label(parent, text, size, pos, textSize, color, bold)
    return make("TextLabel", parent, { Text = text, Size = size, Position = pos, TextSize = textSize, TextColor3 = color,
        Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left })
end
local function button(parent, text, size, pos, color, radius)
    local b = make("TextButton", parent, { Text = text, Size = size, Position = pos, BackgroundColor3 = color,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12, BorderSizePixel = 0,
        AutoButtonColor = false }, radius or 6)
    if radius ~= 0 then -- hover and press fade (not for the black screen)
        local function fade(v) animate(b, 0.12, { BackgroundTransparency = v }) end
        b.MouseEnter:Connect(function() fade(0.15) end)
        b.MouseLeave:Connect(function() fade(0) end)
        b.MouseButton1Down:Connect(function() fade(0.35) end)
        b.MouseButton1Up:Connect(function() fade(0.15) end)
    end
    return b
end

local root
if gethui then root = gethui() else root = game:GetService("CoreGui") end
local gui = make("ScreenGui", root, { Name = "PS2AfkUI", ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 2147483646, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

-- ---------- AFK unload ----------
local unloaded, hidden, core, sounds, oldCap = false, {}, {}, {}, nil
local black = button(gui, "AFK mode. Press K or tap to restore.", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(0, 0, 0), 0)
black.Visible, black.ZIndex, black.TextColor3 = false, 100, C.dim

local function hideScreen()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if pg and opts.menus then
        for _, g in ipairs(pg:GetChildren()) do
            if g:IsA("ScreenGui") and g ~= gui and g.Enabled then hidden[g] = true; g.Enabled = false end
        end
    end
    if opts.coreui then pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end) end
end
local function mute(s)
    if s:IsA("Sound") and sounds[s] == nil then sounds[s] = s.Volume; s.Volume = 0 end
end

local function setUnloaded(on)
    if on == unloaded then return end
    unloaded = on
    black.Visible = on and opts.black
    if on then
        for _, kind in ipairs(Enum.CoreGuiType:GetEnumItems()) do
            if kind ~= Enum.CoreGuiType.All then
                local ok, state = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
                if ok then core[kind] = state end
            end
        end
        hideScreen()
        if opts.mute then
            for _, d in ipairs(game:GetDescendants()) do pcall(mute, d) end
        end
        if opts.render then pcall(function() RunService:Set3dRenderingEnabled(false) end) end
        if opts.cap and setfpscap then
            oldCap = getfpscap and getfpscap() or 60
            pcall(setfpscap, opts.fps)
        end
        task.spawn(function()
            while unloaded do hideScreen(); task.wait(1) end
        end)
    else
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
        for g in pairs(hidden) do pcall(function() g.Enabled = true end) end
        for kind, state in pairs(core) do pcall(function() StarterGui:SetCoreGuiEnabled(kind, state) end) end
        for s, v in pairs(sounds) do pcall(function() s.Volume = v end) end
        hidden, core, sounds = {}, {}, {}
        if oldCap then pcall(setfpscap, oldCap) end
        oldCap = nil
    end
end
track(game.DescendantAdded:Connect(function(d)
    if unloaded and opts.mute then pcall(mute, d) end
end))

-- ---------- Boost ----------
local oldShadows, effects = Lighting.GlobalShadows, {}
local function applyShadows() Lighting.GlobalShadows = not opts.shadows and oldShadows end
local function hideEffect(d)
    if (d:IsA("ParticleEmitter") or d:IsA("Trail")) and d.Enabled then effects[d] = true; d.Enabled = false end
end
local function applyEffects()
    if opts.effects then
        for _, d in ipairs(workspace:GetDescendants()) do hideEffect(d) end
    else
        for d in pairs(effects) do pcall(function() d.Enabled = true end) end
        effects = {}
    end
end
track(workspace.DescendantAdded:Connect(function(d)
    if opts.effects then pcall(hideEffect, d) end
end))
local function applyUncap()
    if setfpscap then pcall(setfpscap, opts.uncap and 240 or 60) end
end

-- ---------- Player ESP ----------
local marks = {}
local function clearEsp()
    for _, m in pairs(marks) do m.hl:Destroy(); m.bb:Destroy() end
    marks = {}
end
local function espStep()
    local me = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local part = ch and ch:FindFirstChild("HumanoidRootPart")
        local m = marks[p]
        if m and (m.part ~= part or not m.hl.Parent or not m.bb.Parent) then
            m.hl:Destroy(); m.bb:Destroy(); marks[p], m = nil, nil
        end
        if part then
            if not m then
                local hl = make("Highlight", ch, { FillColor = C.accent, FillTransparency = 0.55 })
                local bb = make("BillboardGui", part, { Size = UDim2.fromOffset(160, 30), AlwaysOnTop = true,
                    StudsOffset = Vector3.new(0, 3, 0) })
                local text = label(bb, "", UDim2.fromScale(1, 1), UDim2.new(), 12, C.text, true)
                text.TextXAlignment, text.TextStrokeTransparency = Enum.TextXAlignment.Center, 0.4
                m = { part = part, hl = hl, bb = bb, text = text }
                marks[p] = m
            end
            m.text.Text = p.Name .. (me and ("  " .. math.floor((part.Position - me.Position).Magnitude) .. "m") or "")
        end
    end
end
task.spawn(function()
    while gui.Parent do
        if opts.esp then pcall(espStep) end
        task.wait(0.5)
    end
end)
track(Players.PlayerRemoving:Connect(function(p)
    if marks[p] then marks[p].hl:Destroy(); marks[p].bb:Destroy(); marks[p] = nil end
end))

-- ---------- Window ----------
local frame = make("Frame", gui, { Size = UDim2.fromOffset(320, 440), Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.bg, Active = true }, 12)
make("UIStroke", frame, { Color = C.accent, Transparency = 0.5 })
local header = make("Frame", frame, { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Active = true })
label(header, "Project Slayers 2", UDim2.new(1, -90, 0, 22), UDim2.fromOffset(16, 10), 18, C.accent, true)
label(header, "[L] hide  ·  drag top to move", UDim2.new(1, -90, 0, 16), UDim2.fromOffset(16, 32), 12, C.dim)
local close = button(header, "", UDim2.fromOffset(12, 12), UDim2.new(1, -26, 0, 16), C.accent)

local pages, tabs, page = {}, {}, nil
local function show(name)
    for n, p in pairs(pages) do
        p.Visible = n == name
        animate(tabs[n], 0.2, { BackgroundColor3 = n == name and C.accent or C.panel })
        if n == name then
            p.Position = UDim2.fromOffset(36, 94)
            animate(p, 0.25, { Position = UDim2.fromOffset(12, 94) })
        end
    end
end
local function tab(name, i)
    tabs[name] = button(frame, name, UDim2.fromOffset(69, 30), UDim2.fromOffset(12 + (i - 1) * 75, 56), C.panel)
    page = make("ScrollingFrame", frame, { Size = UDim2.new(1, -24, 1, -104), Position = UDim2.fromOffset(12, 94),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y })
    make("UIListLayout", page, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
    pages[name] = page
    tabs[name].MouseButton1Click:Connect(function() show(name) end)
end
local order = 0
local function row(name, desc)
    order = order + 1
    local f = make("Frame", page, { Size = UDim2.new(1, -6, 0, 50), BackgroundColor3 = C.panel, LayoutOrder = order }, 8)
    label(f, name, UDim2.new(1, -80, 0, 18), UDim2.fromOffset(12, 8), 14, C.text, true)
    label(f, desc, UDim2.new(1, -80, 0, 15), UDim2.fromOffset(12, 27), 11, C.dim)
    return f
end
local function action(name, desc, text, fn)
    local b = button(row(name, desc), text, UDim2.fromOffset(62, 26), UDim2.new(1, -72, 0.5, -13), C.line)
    b.MouseButton1Click:Connect(function() fn(b) end)
end
local function toggle(name, desc, get, set)
    local b = button(row(name, desc), "", UDim2.fromOffset(42, 22), UDim2.new(1, -52, 0.5, -11), C.line, 11)
    local dot = make("Frame", b, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = C.dim, BorderSizePixel = 0 }, 8)
    local function paint()
        local on = get()
        animate(dot, 0.2, { Position = on and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3),
            BackgroundColor3 = on and Color3.new(1, 1, 1) or C.dim }, Enum.EasingStyle.Back)
        animate(b, 0.2, { BackgroundColor3 = on and C.accent or C.line })
    end
    b.MouseButton1Click:Connect(function() set(not get()); paint() end)
    paint()
    return paint
end
local function option(key, name, desc, apply)
    toggle(name, desc, function() return opts[key] end, function(v)
        local was = unloaded
        setUnloaded(false)
        opts[key] = v
        if apply then apply() end
        setUnloaded(was)
        save()
    end)
end

tab("AFK", 1)
local paintAfk = toggle("Unload everything", "Uses the settings below  [K]", function() return unloaded end, setUnloaded)
option("black", "Black screen", "Covers the game in black")
option("render", "Stop 3D rendering", "World is not drawn")
option("menus", "Hide game menus", "HUD, bars and popups")
option("coreui", "Hide Roblox UI", "Chat, leaderboard, backpack")
option("mute", "Mute sounds", "Silences game audio")
option("cap", "Cap FPS", "Limit frames while unloaded")
action("FPS cap value", "Click to change", opts.fps .. " FPS", function(b)
    opts.fps = CAPS[(table.find(CAPS, opts.fps) or 0) % #CAPS + 1]
    b.Text = opts.fps .. " FPS"
    save()
end)
tab("ESP", 2)
option("esp", "Player ESP", "Players + distance", function() if not opts.esp then clearEsp() end end)
tab("Boost", 3)
option("shadows", "No shadows", "Simpler lighting", applyShadows)
option("effects", "Hide effects", "Particles and trails", applyEffects)
option("uncap", "Unlock FPS", "Raise the cap to 240", applyUncap)
tab("Misc", 4)
option("antiAfk", "Anti-AFK", "Tries to stop the idle kick")
action("Rejoin", "Join this game again", "Go", function()
    game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
end)
show("AFK")
applyShadows(); applyEffects()
if opts.uncap then applyUncap() end

track(LP.Idled:Connect(function()
    if not opts.antiAfk then return end
    local vu = game:GetService("VirtualUser")
    vu:CaptureController()
    vu:ClickButton2(Vector2.new())
end))

local function toggleAfk() setUnloaded(not unloaded); paintAfk() end
black.MouseButton1Click:Connect(toggleAfk)
local openBtn = button(gui, "UI [L]", UDim2.fromOffset(80, 24), UDim2.new(1, -90, 1, -34), C.bg)
local scale = make("UIScale", frame, {})
local open, closing = false, false
local function popIn()
    open, frame.Visible, scale.Scale = true, true, 0.7
    animate(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end
local function popOut(done)
    open = false
    animate(scale, 0.18, { Scale = 0.7 }).Completed:Connect(done)
end
local function toggleUi()
    if closing then return end
    if open then
        popOut(function() if not open then frame.Visible = false end end)
    else
        popIn()
    end
end
popIn()

-- "Script loaded" toast, slides in from the right
local toast = make("Frame", gui, { Size = UDim2.fromOffset(310, 76), Position = UDim2.new(1, 330, 0.5, -10),
    AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = Color3.fromRGB(20, 20, 24) }, 8)
make("UIStroke", toast, { Color = C.accent, Transparency = 0.5 })
label(toast, "Script loaded", UDim2.new(1, -28, 0, 26), UDim2.fromOffset(14, 13), 18, C.accent, true)
label(toast, "Press L or click UI to show/hide", UDim2.new(1, -28, 0, 18), UDim2.fromOffset(14, 43), 13, C.dim)
animate(toast, 0.35, { Position = UDim2.new(1, -12, 0.5, -10) }, Enum.EasingStyle.Back)
task.delay(6, function()
    if not toast.Parent then return end
    animate(toast, 0.3, { Position = UDim2.new(1, 330, 0.5, -10) }).Completed:Connect(function() toast:Destroy() end)
end)
openBtn.MouseButton1Click:Connect(toggleUi)
track(UIS.InputBegan:Connect(function(input, processed)
    if input.KeyCode == Enum.KeyCode.L and not processed and not black.Visible then toggleUi()
    elseif input.KeyCode == Enum.KeyCode.K and not UIS:GetFocusedTextBox() then toggleAfk() end
end))

local drag, dragStart, startPos
header.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag, dragStart, startPos = i, i.Position, frame.Position
    end
end)
track(UIS.InputChanged:Connect(function(i)
    if drag and (i == drag or i.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        frame.Position = UDim2.new(0.5, startPos.X.Offset + d.X, 0.5, startPos.Y.Offset + d.Y)
    end
end))
track(UIS.InputEnded:Connect(function(i)
    if i == drag or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end
end))

local function killAll()
    setUnloaded(false)
    for _, c in ipairs(connections) do c:Disconnect() end
    opts.shadows, opts.effects = false, false
    applyShadows(); applyEffects(); clearEsp()
    if opts.uncap and setfpscap then pcall(setfpscap, 60) end
    gui:Destroy()
    genv.__PS2Cleanup = nil
end
genv.__PS2Cleanup = killAll
close.MouseButton1Click:Connect(function()
    if closing then return end
    closing = true
    popOut(killAll)
end)