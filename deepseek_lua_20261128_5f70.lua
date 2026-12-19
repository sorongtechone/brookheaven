--[[
    RISER CHAT v8.4 — IDENTITY SELECTOR
    By soq_lnx
    Developed for Clara
--[[
    RISER CHAT v8.4 — IDENTITY SELECTOR
    By soq_lnx
    Developed for Clara

    CHANGELOG v8.4:
    - ESP unlimited distance (MaxDistance = 0, distance slider removed)
    - Overhead bubble appears on SENDER's head, not LocalPlayer
    - Sender matching via UserId first, fallback to name
    - ESP now always shows username (no separate toggle)
    - ESP tags refresh in realtime when players join/leave
    - RP Name info text removed, ESP button moved up
    - REALTIME ESP FIX: hookedPlayers, watchHead, safety net 2s

    CHANGELOG v8.3:
    - Player ESP integration into Settings tab
    - ESP ON/OFF toggle
    - ESP tag doesn't conflict with overhead bubble (different object names)

    CHANGELOG v8.2:
    - ReplyInline handler does NOT call CaptureFocus
    - ReplyInline handler does NOT set CursorPosition
    - ActionRow hidden first, then TextBox.Text filled

    CHANGELOG v8.1:
    - InputBar & TextBox given explicit Active/ZIndex/Selectable
    - TextBox.ClearTextOnFocus = false
    - ReplyInline handler fixed

    CHANGELOG v8:
    - Separate Action Menu REMOVED
    - Inline Reply / Copy buttons below each chat message

    CHANGELOG v7:
    - Splash screen, Chat/Servers/Settings/About tabs
    - RGB name & bio, RP name auto-set
    - Server browser with Vercel API
]]

local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local UserId = LocalPlayer.UserId
local ScriptStartTime = os.time()

local TargetGui = CoreGui
if not pcall(function() return CoreGui.Name end) then
    TargetGui = PlayerGui
end

-- ============================================
-- CONFIG
-- ============================================
local NOTIFICATION_SOUND_ID = "rbxassetid://131661992591924"
local TOGGLE_SOUND_ID = "rbxassetid://12221967195"
local CurrentThemeColor = Color3.fromRGB(255, 20, 147)
local DarkBG = Color3.fromRGB(18, 18, 24)
local SecondaryBG = Color3.fromRGB(28, 28, 36)
local TEXT_MUTED = Color3.fromRGB(150, 150, 160)
local renderedMessageIds = {}
local IsFullyLoaded = false
local uiToggled = true
local LastMessageTime = 0
local MESSAGE_COOLDOWN = 1.5
local MAX_RENDERED_IDS = 2000

-- Vercel API config
local VERCEL_API = "https://sorongtechone-logger.vercel.app/api"
local SERVER_COOLDOWN = 30
local SERVER_TIMEOUT_SECONDS = 10 * 60

local MAIN_SIZE = UDim2.new(0, 460, 0, 320)

-- Developer info
local DEV_USERNAME = "soq_lnx"
local DEV_USERID = 11842683015

-- ============================================
-- ESP STATE
-- ============================================
local ESP_ACTIVE = true
local ESP_TAGS = {}         -- [player] = BillboardGui
local ESP_CONNECTIONS = {}
local hookedPlayers = {}    -- [player] = true (prevent duplicate hooks)

-- ============================================
-- RGB + RP NAME STATE
-- ============================================
local RGB_ACTIVE = false
local RGB_THREAD = nil
local ColorRemote = nil
local NameRemote = nil
local RP_NAME_TEXT = " 〲ʀɪꜱᴇʀ ʀᴇᴄʜᴀᴛ 〲"

local function findRemote(name)
    local locations = {
        ReplicatedStorage,
        PlayerGui,
        LocalPlayer,
        ReplicatedStorage:FindFirstChild("Remotes"),
        ReplicatedStorage:FindFirstChild("RemoteEvents"),
        ReplicatedStorage:FindFirstChild("Events"),
        ReplicatedStorage:FindFirstChild("Remote"),
    }
    for _, loc in ipairs(locations) do
        if loc then
            local found = loc:FindFirstChild(name, true)
            if found and (found:IsA("RemoteEvent") or found:IsA("UnreliableRemoteEvent")) then
                return found
            end
        end
    end
    return nil
end

ColorRemote = findRemote("1RPNam1eColo1r") or findRemote("ColorRemote")
NameRemote  = findRemote("1RPNam1eTex1t")  or findRemote("NameRemote")

local function startRGBLoop()
    if RGB_ACTIVE then return end
    RGB_ACTIVE = true
    RGB_THREAD = task.spawn(function()
        while RGB_ACTIVE do
            local c = Color3.fromHSV(tick() % 5 / 5, 1, 1)
            pcall(function()
                if ColorRemote then
                    ColorRemote:FireServer("PickingRPNameColor", c)
                    ColorRemote:FireServer("PickingRPBioColor", c)
                end
            end)
            task.wait(0.1)
        end
    end)
end

local function stopRGBLoop()
    RGB_ACTIVE = false
    RGB_THREAD = nil
end

local CurrentServerId = (game.JobId ~= "" and game.JobId) or "StudioLocalServer"
local FirebaseURL = "https://riserchat-b8295-default-rtdb.asia-southeast1.firebasedatabase.app/SecretChat_" .. CurrentServerId .. ".json"

-- ============================================
-- CHAT IDENTITY + PLAYER REGISTRY
-- ============================================
local ChatAsName = LocalPlayer.DisplayName or LocalPlayer.Name
local ChatAvatarId = LocalPlayer.UserId
local Registry = {}

local function refreshPlayerRegistry()
    Registry = {}

    table.insert(Registry, {
        Name = LocalPlayer.DisplayName or LocalPlayer.Name,
        Id = LocalPlayer.UserId
    })

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            table.insert(Registry, {
                Name = plr.DisplayName or plr.Name,
                Id = plr.UserId
            })
        end
    end
end

refreshPlayerRegistry()

-- ============================================
-- HTTP WRAPPER
-- ============================================
local request_func = (syn and syn.request) or (http and http.request) or http_request or request or (fluxus and fluxus.request)

if not request_func then
    request_func = function(options)
        local ok, res = pcall(function()
            if options.Method == "GET" then
                return { StatusCode = 200, Body = game:HttpGet(options.Url) }
            elseif options.Method == "POST" or options.Method == "PUT" then
                local body = options.Body or ""
                local okPost, resPost = pcall(function()
                    return game:HttpPost(options.Url, body)
                end)
                if okPost then
                    return { StatusCode = 200, Body = resPost or "" }
                end
                return { StatusCode = 400, Body = "null" }
            end
            return { StatusCode = 400, Body = "null" }
        end)
        return ok and res or { StatusCode = 400, Body = "null" }
    end
end

-- ============================================
-- CLIPBOARD HELPER
-- ============================================
local function copyToClipboard(text)
    local ok = pcall(function()
        if setclipboard then
            setclipboard(text)
        elseif toclipboard then
            toclipboard(text)
        elseif set_clipboard then
            set_clipboard(text)
        else
            error("Executor does not support clipboard")
        end
    end)
    return ok
end

local function formatTimestamp(ts)
    if not ts or ts == 0 then return "?" end
    local diff = os.time() - math.floor(ts)
    if diff < 0 then diff = 0 end
    if diff < 60 then return diff .. "s ago"
    elseif diff < 3600 then return math.floor(diff/60) .. "m ago"
    else return math.floor(diff/3600) .. "h ago" end
end

local function stripTags(s)
    if not s then return "" end
    return (string.gsub(s, "<.->", ""))
end

local function isImageText(s)
    if not s then return false end
    return (string.find(s, "rbxassetid://") or string.find(s, "rbxthumb://") or string.find(s, "roblox.com/asset")) ~= nil
end

-- ============================================
-- ESP CORE LOGIC (UNLIMITED DISTANCE) — REALTIME
-- ============================================
local function buildEspText(plr)
    -- Always show DisplayName @Username
    return (plr.DisplayName or plr.Name) .. " @" .. plr.Name
end

local function createEspTag(plr)
    if not ESP_ACTIVE then return end
    if plr == LocalPlayer then return end
    if not plr.Character then return end
    local head = plr.Character:FindFirstChild("Head")
    if not head then return end

    -- Remove old tag to avoid duplicates
    local old = head:FindFirstChild("RiserEspTag")
    if old then old:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserEspTag"
    bb.Size = UDim2.new(0, 150, 0, 26)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.0, 0)
    bb.MaxDistance = 0  -- 0 = unlimited
    bb.Parent = head

    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    f.BackgroundTransparency = 0.35
    f.BorderSizePixel = 0
    f.Parent = bb

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = f

    local s = Instance.new("UIStroke")
    s.Thickness = 1
    s.Color = CurrentThemeColor
    s.Transparency = 0.2
    s.Parent = f

    local lbl = Instance.new("TextLabel")
    lbl.Name = "EspLabel"
    lbl.Size = UDim2.new(1, -8, 1, 0)
    lbl.Position = UDim2.new(0, 4, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = buildEspText(plr)
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.TextStrokeTransparency = 0.3
    lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = f

    ESP_TAGS[plr] = bb
end

local function removeEspTag(plr)
    local bb = ESP_TAGS[plr]
    if bb and bb.Parent then bb:Destroy() end
    ESP_TAGS[plr] = nil
    if plr and plr.Character then
        local head = plr.Character:FindFirstChild("Head")
        if head then
            local leftover = head:FindFirstChild("RiserEspTag")
            if leftover then leftover:Destroy() end
        end
    end
end

local function refreshAllEsp()
    -- Clean up tags for players that no longer exist
    for plr, bb in pairs(ESP_TAGS) do
        if not plr or not plr.Parent or not Players:FindFirstChild(plr.Name) then
            removeEspTag(plr)
        end
    end
    -- Create/refresh tags for all existing players
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            if ESP_ACTIVE then
                createEspTag(plr)
            else
                removeEspTag(plr)
            end
        end
    end
end

-- Hook player: attach CharacterAdded + immediately create tag if character exists
local function hookPlayer(plr)
    if plr == LocalPlayer then return end
    if hookedPlayers[plr] then return end
    hookedPlayers[plr] = true

    local function onChar(char)
        -- Wait for Head to appear, then create tag
        local head = char:WaitForChild("Head", 15)
        if head and ESP_ACTIVE then
            createEspTag(plr)
        end
    end

    -- If character already exists, attach now
    if plr.Character then
        task.spawn(onChar, plr.Character)
    end

    -- Listen for next character
    table.insert(ESP_CONNECTIONS, plr.CharacterAdded:Connect(function(char)
        task.spawn(onChar, char)
    end))

    -- Also watch if Head is added later (new character spawn)
    if plr.Character then
        local function watchHead(char)
            if char:FindFirstChild("Head") then
                if ESP_ACTIVE then createEspTag(plr) end
            else
                char.ChildAdded:Connect(function(child)
                    if child.Name == "Head" and ESP_ACTIVE then
                        createEspTag(plr)
                    end
                end)
            end
        end
        watchHead(plr.Character)
        table.insert(ESP_CONNECTIONS, plr.CharacterAdded:Connect(watchHead))
    end
end

-- ============================================
-- REALTIME ESP LISTENERS
-- ============================================
local function setupRealtimeEsp()
    -- Hook all existing players
    for _, plr in ipairs(Players:GetPlayers()) do
        hookPlayer(plr)
    end

    -- New player joins -> hook + refresh immediately
    table.insert(ESP_CONNECTIONS, Players.PlayerAdded:Connect(function(plr)
        hookPlayer(plr)
        task.spawn(function()
            if plr.Character then
                local head = plr.Character:WaitForChild("Head", 15)
                if head and ESP_ACTIVE then
                    createEspTag(plr)
                end
            end
        end)
    end))

    -- Player leaves -> remove tag
    table.insert(ESP_CONNECTIONS, Players.PlayerRemoving:Connect(function(plr)
        removeEspTag(plr)
        hookedPlayers[plr] = nil
    end))

    -- Periodic safety net: refresh all tags every 2 seconds
    task.spawn(function()
        while ScreenGui and ScreenGui.Parent do
            task.wait(2)
            if ESP_ACTIVE then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and plr.Character then
                        local head = plr.Character:FindFirstChild("Head")
                        if head then
                            local existing = head:FindFirstChild("RiserEspTag")
                            if not existing then
                                createEspTag(plr)
                            else
                                -- Update text if display name / username changed
                                local f = existing:FindFirstChildOfClass("Frame")
                                if f then
                                    local lbl = f:FindFirstChild("EspLabel")
                                    if lbl then
                                        local newText = buildEspText(plr)
                                        if lbl.Text ~= newText then
                                            lbl.Text = newText
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- ============================================
-- OVERHEAD BUBBLE HELPERS
-- ============================================
local function findPlayerByDisplayName(displayName, senderUserId)
    -- Priority 1: match UserId (most accurate)
    if senderUserId and senderUserId > 0 then
        local plr = Players:GetPlayerByUserId(senderUserId)
        if plr then return plr end
    end
    -- Priority 2: match display name / username
    if not displayName or displayName == "" then return nil end
    for _, plr in ipairs(Players:GetPlayers()) do
        local dn = plr.DisplayName or plr.Name
        local un = plr.Name
        if dn == displayName or un == displayName then
            return plr
        end
    end
    return nil
end

local function createOverheadBubble(displayName, text, senderUserId)
    -- Find sender player (UserId priority, fallback name)
    local targetPlr = findPlayerByDisplayName(displayName, senderUserId)
    if not targetPlr then return end
    if not targetPlr.Character then return end
    local head = targetPlr.Character:FindFirstChild("Head")
    if not head then return end

    -- Remove old bubble on that player's head
    if head:FindFirstChild("RiserOverhead") then
        head.RiserOverhead:Destroy()
    end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserOverhead"
    bb.Size = UDim2.new(0, 180, 0, 50)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.MaxDistance = 0  -- unlimited
    bb.Parent = head

    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundColor3 = DarkBG
    f.BackgroundTransparency = 0.1
    f.Parent = bb

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = f

    local s = Instance.new("UIStroke")
    s.Thickness = 1.5
    s.Color = CurrentThemeColor
    s.Parent = f

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -10, 0, 18)
    nameLbl.Position = UDim2.new(0, 5, 0, 3)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = displayName
    nameLbl.TextColor3 = CurrentThemeColor
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 10
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.Parent = f

    local msgLbl = Instance.new("TextLabel")
    msgLbl.Size = UDim2.new(1, -10, 0, 24)
    msgLbl.Position = UDim2.new(0, 5, 0, 20)
    msgLbl.BackgroundTransparency = 1
    msgLbl.Text = isImageText(text) and "[Sticker]" or text
    msgLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    msgLbl.Font = Enum.Font.Gotham
    msgLbl.TextSize = 10
    msgLbl.TextWrapped = true
    msgLbl.TextXAlignment = Enum.TextXAlignment.Left
    msgLbl.Parent = f

    task.delay(5, function()
        if bb and bb.Parent then bb:Destroy() end
    end)
end

-- ============================================
-- SPLASH
-- ============================================
local SplashGui = Instance.new("ScreenGui")
SplashGui.Name = "RiserSplash"
SplashGui.Parent = TargetGui
SplashGui.IgnoreGuiInset = true
SplashGui.ResetOnSpawn = false
SplashGui.DisplayOrder = 999

local SplashOverlay = Instance.new("Frame")
SplashOverlay.Size = UDim2.new(1, 0, 1, 0)
SplashOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashOverlay.BackgroundTransparency = 0.4
SplashOverlay.BorderSizePixel = 0
SplashOverlay.Parent = SplashGui

local SplashFrame = Instance.new("Frame")
SplashFrame.Size = UDim2.new(0, 420, 0, 210)
SplashFrame.Position = UDim2.new(0.5, -210, 0.5, -105)
SplashFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashFrame.BackgroundTransparency = 0.4
SplashFrame.BorderSizePixel = 0
SplashFrame.Parent = SplashGui

local SplashCorner = Instance.new("UICorner")
SplashCorner.CornerRadius = UDim.new(0, 10)
SplashCorner.Parent = SplashFrame

local SplashStrokeOuter = Instance.new("UIStroke")
SplashStrokeOuter.Thickness = 2
SplashStrokeOuter.Color = Color3.fromRGB(255, 255, 255)
SplashStrokeOuter.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SplashStrokeOuter.Parent = SplashFrame

local SplashStrokeInner = Instance.new("UIStroke")
SplashStrokeInner.Thickness = 1
SplashStrokeInner.Color = Color3.fromRGB(255, 255, 255)
SplashStrokeInner.Transparency = 0.4
SplashStrokeInner.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SplashStrokeInner.Parent = SplashFrame

local SplashText = Instance.new("TextLabel")
SplashText.Size = UDim2.new(1, -30, 0, 50)
SplashText.Position = UDim2.new(0, 15, 0, 25)
SplashText.BackgroundTransparency = 1
SplashText.Text = "RISER CHAT"
SplashText.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashText.Font = Enum.Font.GothamBlack
SplashText.TextSize = 32
SplashText.TextStrokeTransparency = 0
SplashText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashText.Parent = SplashFrame

local SplashSub = Instance.new("TextLabel")
SplashSub.Size = UDim2.new(1, -30, 0, 22)
SplashSub.Position = UDim2.new(0, 15, 0, 78)
SplashSub.BackgroundTransparency = 1
SplashSub.Text = "VERSION v8.4 + IDENTITY SELECTOR"
SplashSub.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashSub.Font = Enum.Font.GothamBold
SplashSub.TextSize = 14
SplashSub.TextStrokeTransparency = 0
SplashSub.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashSub.Parent = SplashFrame

local SplashBy = Instance.new("TextLabel")
SplashBy.Size = UDim2.new(1, -30, 0, 18)
SplashBy.Position = UDim2.new(0, 15, 0, 102)
SplashBy.BackgroundTransparency = 1
SplashBy.Text = "By soq_lnx"
SplashBy.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashBy.Font = Enum.Font.GothamMedium
SplashBy.TextSize = 12
SplashBy.TextStrokeTransparency = 0.3
SplashBy.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashBy.Parent = SplashFrame

local SplashFor = Instance.new("TextLabel")
SplashFor.Size = UDim2.new(1, -30, 0, 18)
SplashFor.Position = UDim2.new(0, 15, 0, 122)
SplashFor.BackgroundTransparency = 1
SplashFor.Text = "Developed for Clara"
SplashFor.TextColor3 = Color3.fromRGB(255, 180, 220)
SplashFor.Font = Enum.Font.GothamMedium
SplashFor.TextSize = 11
SplashFor.TextStrokeTransparency = 0.3
SplashFor.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashFor.Parent = SplashFrame

local SplashOk = Instance.new("TextButton")
SplashOk.Size = UDim2.new(0, 90, 0, 32)
SplashOk.Position = UDim2.new(0.5, -45, 1, -45)
SplashOk.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashOk.BackgroundTransparency = 0.3
SplashOk.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashOk.Text = "OK"
SplashOk.TextSize = 14
SplashOk.Font = Enum.Font.GothamBold
SplashOk.Parent = SplashFrame

local SpCorner = Instance.new("UICorner")
SpCorner.CornerRadius = UDim.new(0, 8)
SpCorner.Parent = SplashOk

local SpStrokeOuter = Instance.new("UIStroke")
SpStrokeOuter.Thickness = 2
SpStrokeOuter.Color = Color3.fromRGB(255, 255, 255)
SpStrokeOuter.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SpStrokeOuter.Parent = SplashOk

local SpStrokeInner = Instance.new("UIStroke")
SpStrokeInner.Thickness = 1
SpStrokeInner.Color = Color3.fromRGB(255, 255, 255)
SpStrokeInner.Transparency = 0.4
SpStrokeInner.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SpStrokeInner.Parent = SplashOk

-- ============================================
-- MAIN UI
-- ============================================
if TargetGui:FindFirstChild("RiserChat") then TargetGui.RiserChat:Destroy() end
if TargetGui:FindFirstChild("RiserChat_Notifs") then TargetGui.RiserChat_Notifs:Destroy() end
if TargetGui:FindFirstChild("RiserChat_ActionMenu") then TargetGui.RiserChat_ActionMenu:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RiserChat"
ScreenGui.Parent = TargetGui
ScreenGui.ResetOnSpawn = false
ScreenGui.Enabled = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 50
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local NotifGui = Instance.new("ScreenGui")
NotifGui.Name = "RiserChat_Notifs"
NotifGui.Parent = TargetGui
NotifGui.ResetOnSpawn = false
NotifGui.IgnoreGuiInset = true
NotifGui.DisplayOrder = 60

-- ============================================
-- TOGGLE (eye icon)
-- ============================================
local VerticalToggle = Instance.new("Frame")
VerticalToggle.Size = UDim2.new(0, 30, 0, 30)
VerticalToggle.Position = UDim2.new(0, 10, 0.4, -27)
VerticalToggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
VerticalToggle.BackgroundTransparency = 0.4
VerticalToggle.BorderSizePixel = 0
VerticalToggle.Parent = ScreenGui

local VTCorner = Instance.new("UICorner")
VTCorner.CornerRadius = UDim.new(0, 12)
VTCorner.Parent = VerticalToggle

local VTStroke = Instance.new("UIStroke")
VTStroke.Thickness = 1.5
VTStroke.Color = Color3.fromRGB(80, 80, 90)
VTStroke.Parent = VerticalToggle

local TopIcon = Instance.new("ImageButton")
TopIcon.Size = UDim2.new(0, 32, 0, 32)
TopIcon.Position = UDim2.new(0.5, -16, 0.5, -16)
TopIcon.BackgroundTransparency = 1
TopIcon.Image = "rbxassetid://6031763426"
TopIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
TopIcon.Parent = VerticalToggle

-- ============================================
-- MAIN FRAME
-- ============================================
local MainFrame = Instance.new("CanvasGroup")
MainFrame.Size = MAIN_SIZE
MainFrame.BackgroundColor3 = DarkBG
MainFrame.GroupTransparency = 0
MainFrame.BorderSizePixel = 0
MainFrame.AnchorPoint = Vector2.new(0, 0)
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 16)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 2
MainStroke.Color = CurrentThemeColor
MainStroke.Parent = MainFrame

-- ============================================
-- VIEWPORT + CENTER HELPERS
-- ============================================
local function getViewport()
    local cam = workspace.CurrentCamera
    if cam then
        return cam.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function clampPositionForSize(posX, posY, width, height)
    local vp = getViewport()
    local maxX = math.max(0, vp.X - width)
    local maxY = math.max(0, vp.Y - height)
    return math.clamp(posX, 0, maxX), math.clamp(posY, 0, maxY)
end

local function centerOnScreen(sizeUDim)
    local vp = getViewport()
    local w = sizeUDim.X.Offset
    local h = sizeUDim.Y.Offset
    local x = (vp.X - w) / 2
    local y = (vp.Y - h) / 2
    x, y = clampPositionForSize(x, y, w, h)
    MainFrame.Position = UDim2.new(0, x, 0, y)
end

local function clampFrameToScreen(frame)
    local vp = getViewport()
    local w = frame.AbsoluteSize.X
    local h = frame.AbsoluteSize.Y
    if w <= 0 or h <= 0 then return end
    local pos = frame.Position
    local x, y = clampPositionForSize(pos.X.Offset, pos.Y.Offset, w, h)
    if x ~= pos.X.Offset or y ~= pos.Y.Offset then
        frame.Position = UDim2.new(0, x, 0, y)
    end
end

-- Drag logic
local dragging, dragInput, dragStart, startPos
MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                clampFrameToScreen(MainFrame)
            end
        end)
    end
end)
MainFrame.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        local rawX = startPos.X.Offset + delta.X
        local rawY = startPos.Y.Offset + delta.Y
        local w = MainFrame.AbsoluteSize.X
        local h = MainFrame.AbsoluteSize.Y
        local x, y = clampPositionForSize(rawX, rawY, w, h)
        MainFrame.Position = UDim2.new(0, x, 0, y)
    end
end)

local function toggleMenu()
    if not IsFullyLoaded then return end
    uiToggled = not uiToggled
    local sfx = Instance.new("Sound")
    sfx.SoundId = TOGGLE_SOUND_ID
    sfx.Volume = 0.8
    sfx.Parent = MainFrame
    sfx:Play()
    Debris:AddItem(sfx, 2)
    if uiToggled then
        MainFrame.Visible = true
        TweenService:Create(MainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
    else
        local fadeTween = TweenService:Create(MainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
        fadeTween:Play()
        fadeTween.Completed:Connect(function()
            if not uiToggled then MainFrame.Visible = false end
        end)
    end
end

TopIcon.Activated:Connect(toggleMenu)

UserInputService.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.X then toggleMenu() end
end)

if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        if MainFrame and MainFrame.Parent and IsFullyLoaded then
            task.delay(0.05, function()
                local currentSize = UDim2.new(0, MainFrame.AbsoluteSize.X, 0, MainFrame.AbsoluteSize.Y)
                centerOnScreen(currentSize)
            end)
        end
    end)
end

-- ============================================
-- HEADER
-- ============================================
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 45)
Header.BackgroundTransparency = 1
Header.ZIndex = 3
Header.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.25, 0, 1, 0)
Title.Position = UDim2.new(0, 8, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "RISER CHAT"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 13
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = Header

local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(0, 300, 0, 30)
TabContainer.Position = UDim2.new(1, -310, 0, 7)
TabContainer.BackgroundColor3 = SecondaryBG
TabContainer.ZIndex = 3
TabContainer.Parent = Header

local TCInfo = Instance.new("UICorner")
TCInfo.CornerRadius = UDim.new(0, 8)
TCInfo.Parent = TabContainer

local ChatTabBtn = Instance.new("TextButton")
ChatTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
ChatTabBtn.BackgroundTransparency = 1
ChatTabBtn.Text = "CHAT"
ChatTabBtn.TextColor3 = CurrentThemeColor
ChatTabBtn.Font = Enum.Font.GothamBold
ChatTabBtn.TextSize = 10
ChatTabBtn.ZIndex = 50
ChatTabBtn.Parent = TabContainer

local ServersTabBtn = Instance.new("TextButton")
ServersTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
ServersTabBtn.Position = UDim2.new(1/4, 0, 0, 0)
ServersTabBtn.BackgroundTransparency = 1
ServersTabBtn.Text = "SERVERS"
ServersTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
ServersTabBtn.Font = Enum.Font.GothamBold
ServersTabBtn.TextSize = 10
ServersTabBtn.ZIndex = 50
ServersTabBtn.Parent = TabContainer

local SettingsTabBtn = Instance.new("TextButton")
SettingsTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
SettingsTabBtn.Position = UDim2.new(2/4, 0, 0, 0)
SettingsTabBtn.BackgroundTransparency = 1
SettingsTabBtn.Text = "SETTINGS"
SettingsTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
SettingsTabBtn.Font = Enum.Font.GothamBold
SettingsTabBtn.TextSize = 10
SettingsTabBtn.ZIndex = 50
SettingsTabBtn.Parent = TabContainer

local AboutTabBtn = Instance.new("TextButton")
AboutTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
AboutTabBtn.Position = UDim2.new(3/4, 0, 0, 0)
AboutTabBtn.BackgroundTransparency = 1
AboutTabBtn.Text = "ABOUT"
AboutTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
AboutTabBtn.Font = Enum.Font.GothamBold
AboutTabBtn.TextSize = 10
AboutTabBtn.ZIndex = 50
AboutTabBtn.Parent = TabContainer

-- ============================================
-- CHAT TAB
-- ============================================
local ChatContentFrame = Instance.new("Frame", MainFrame)
ChatContentFrame.Size = UDim2.new(1, 0, 1, -45)
ChatContentFrame.Position = UDim2.new(0, 0, 0, 45)
ChatContentFrame.BackgroundTransparency = 1

local ChatDisplay = Instance.new("ScrollingFrame")
ChatDisplay.Size = UDim2.new(1, -30, 1, -110)
ChatDisplay.Position = UDim2.new(0, 15, 0, 5)
ChatDisplay.BackgroundTransparency = 1
ChatDisplay.CanvasSize = UDim2.new(0, 0, 0, 0)
ChatDisplay.ScrollBarThickness = 2
ChatDisplay.ZIndex = 2
ChatDisplay.Parent = ChatContentFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 8)
UIListLayout.Parent = ChatDisplay

-- STICKER PANEL
local StickerPanel = Instance.new("Frame")
StickerPanel.Size = UDim2.new(1, -30, 0, 180)
StickerPanel.Position = UDim2.new(0, 15, 1, 10)
StickerPanel.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
StickerPanel.Visible = false
StickerPanel.ClipsDescendants = true
StickerPanel.ZIndex = 10
StickerPanel.Parent = ChatContentFrame

local SPCorn = Instance.new("UICorner")
SPCorn.CornerRadius = UDim.new(0, 10)
SPCorn.Parent = StickerPanel

local SPStroke = Instance.new("UIStroke")
SPStroke.Thickness = 1.5
SPStroke.Color = CurrentThemeColor
SPStroke.Parent = StickerPanel

local PanelHeaderTitle = Instance.new("TextLabel")
PanelHeaderTitle.Size = UDim2.new(1, 0, 0, 28)
PanelHeaderTitle.BackgroundTransparency = 1
PanelHeaderTitle.Text = "STICKERS"
PanelHeaderTitle.Font = Enum.Font.GothamBold
PanelHeaderTitle.TextColor3 = Color3.fromRGB(180, 180, 190)
PanelHeaderTitle.TextSize = 11
PanelHeaderTitle.ZIndex = 11
PanelHeaderTitle.Parent = StickerPanel

local StickerScroller = Instance.new("ScrollingFrame")
StickerScroller.Size = UDim2.new(1, -10, 1, -32)
StickerScroller.Position = UDim2.new(0, 5, 0, 28)
StickerScroller.BackgroundTransparency = 1
StickerScroller.CanvasSize = UDim2.new(0, 0, 0, 0)
StickerScroller.ScrollBarThickness = 4
StickerScroller.ZIndex = 11
StickerScroller.Parent = StickerPanel

local StickerLayout = Instance.new("UIGridLayout")
StickerLayout.CellSize = UDim2.new(0, 85, 0, 85)
StickerLayout.CellPadding = UDim2.new(0, 15, 0, 15)
StickerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
StickerLayout.Parent = StickerScroller

local StickerIDs = {
    "rbxthumb://type=Asset&id=126155452969559&w=420&h=420",
    "rbxthumb://type=Asset&id=76528918733148&w=420&h=420",
    "rbxthumb://type=Asset&id=139746534721570&w=420&h=420",
    "rbxthumb://type=Asset&id=107882158860216&w=420&h=420",
    "rbxthumb://type=Asset&id=99467189295335&w=420&h=420",
    "rbxthumb://type=Asset&id=114738142020573&w=420&h=420",
    "rbxthumb://type=Asset&id=100644268219896&w=420&h=420",
    "rbxthumb://type=Asset&id=82732486060449&w=420&h=420",
    "rbxthumb://type=Asset&id=84345768144066&w=420&h=420",
    "rbxthumb://type=Asset&id=85611228914039&w=420&h=420",
    "rbxthumb://type=Asset&id=126857592936719&w=420&h=420",
    "rbxthumb://type=Asset&id=106945724992072&w=420&h=420",
    "rbxthumb://type=Asset&id=102454731178873&w=420&h=420",
}

local sendMessage

for _, stickerID in ipairs(StickerIDs) do
    local StkBtn = Instance.new("ImageButton")
    StkBtn.Image = stickerID
    StkBtn.BackgroundColor3 = SecondaryBG
    StkBtn.ImageColor3 = Color3.fromRGB(255, 255, 255)
    StkBtn.ScaleType = Enum.ScaleType.Fit
    StkBtn.ZIndex = 50
    StkBtn.Parent = StickerLayout.Parent
    local SBCorn = Instance.new("UICorner")
    SBCorn.CornerRadius = UDim.new(0, 6)
    SBCorn.Parent = StkBtn
    StkBtn.Activated:Connect(function()
        StickerPanel.Visible = false
        StickerPanel.Position = UDim2.new(0, 15, 1, 10)
        if sendMessage then sendMessage(stickerID) end
    end)
end

task.delay(0.1, function()
    StickerScroller.CanvasSize = UDim2.new(0, 0, 0, StickerLayout.AbsoluteContentSize.Y + 15)
end)

-- INPUT BAR
local InputBar = Instance.new("Frame")
InputBar.Size = UDim2.new(1, -30, 0, 42)
InputBar.Position = UDim2.new(0, 15, 1, -52)
InputBar.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
InputBar.ZIndex = 20
InputBar.Active = true
InputBar.Parent = ChatContentFrame

local InputCorner = Instance.new("UICorner")
InputCorner.CornerRadius = UDim.new(0, 20)
InputCorner.Parent = InputBar

local InputStroke = Instance.new("UIStroke")
InputStroke.Thickness = 1.5
InputStroke.Color = CurrentThemeColor
InputStroke.Parent = InputBar

local ImageMenuBtn = Instance.new("TextButton")
ImageMenuBtn.Size = UDim2.new(0, 32, 0, 32)
ImageMenuBtn.Position = UDim2.new(0, 6, 0, 5)
ImageMenuBtn.BackgroundTransparency = 1
ImageMenuBtn.Text = "📁"
ImageMenuBtn.TextSize = 16
ImageMenuBtn.ZIndex = 50
ImageMenuBtn.Parent = InputBar

local TextBox = Instance.new("TextBox")
TextBox.Size = UDim2.new(1, -110, 1, 0)
TextBox.Position = UDim2.new(0, 45, 0, 0)
TextBox.BackgroundTransparency = 1
TextBox.PlaceholderText = "Type a message... (/help)"
TextBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
TextBox.Text = ""
TextBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TextBox.Font = Enum.Font.Gotham
TextBox.TextSize = 13
TextBox.TextXAlignment = Enum.TextXAlignment.Left
TextBox.ZIndex = 21
TextBox.Active = true
TextBox.Selectable = true
TextBox.ClearTextOnFocus = false
TextBox.Parent = InputBar

local SendBtn = Instance.new("TextButton")
SendBtn.Size = UDim2.new(0, 32, 0, 32)
SendBtn.Position = UDim2.new(1, -38, 0, 5)
SendBtn.BackgroundColor3 = CurrentThemeColor
SendBtn.Text = "↑"
SendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SendBtn.Font = Enum.Font.GothamBold
SendBtn.TextSize = 16
SendBtn.ZIndex = 50
SendBtn.Parent = InputBar

local SendCorner = Instance.new("UICorner")
SendCorner.CornerRadius = UDim.new(1, 0)
SendCorner.Parent = SendBtn

local StickerOpened = false
ImageMenuBtn.Activated:Connect(function()
    if not StickerOpened then
        StickerOpened = true
        StickerPanel.Visible = true
        StickerPanel.Position = UDim2.new(0, 15, 1, 10)
        TweenService:Create(StickerPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 15, 1, -238)
        }):Play()
    else
        StickerOpened = false
        local closeTween = TweenService:Create(StickerPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Position = UDim2.new(0, 15, 1, 10)
        })
        closeTween:Play()
        closeTween.Completed:Connect(function()
            if not StickerOpened then StickerPanel.Visible = false end
        end)
    end
end)

-- ============================================
-- SERVERS TAB
-- ============================================
local ServersContentFrame = Instance.new("Frame", MainFrame)
ServersContentFrame.Size = UDim2.new(1, 0, 1, -45)
ServersContentFrame.Position = UDim2.new(0, 0, 0, 45)
ServersContentFrame.BackgroundTransparency = 1
ServersContentFrame.Visible = false

local SrvHeader = Instance.new("TextLabel")
SrvHeader.Size = UDim2.new(1, -160, 0, 22)
SrvHeader.Position = UDim2.new(0, 15, 0, 8)
SrvHeader.BackgroundTransparency = 1
SrvHeader.Text = "ACTIVE SERVERS — click REFRESH to load"
SrvHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
SrvHeader.Font = Enum.Font.GothamBold
SrvHeader.TextSize = 11
SrvHeader.TextXAlignment = Enum.TextXAlignment.Left
SrvHeader.Parent = ServersContentFrame

local RefreshBtn = Instance.new("TextButton")
RefreshBtn.Size = UDim2.new(0, 130, 0, 22)
RefreshBtn.Position = UDim2.new(1, -145, 0, 8)
RefreshBtn.BackgroundColor3 = SecondaryBG
RefreshBtn.Text = "REFRESH"
RefreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RefreshBtn.Font = Enum.Font.GothamBold
RefreshBtn.TextSize = 10
RefreshBtn.Parent = ServersContentFrame

local RfCorner = Instance.new("UICorner")
RfCorner.CornerRadius = UDim.new(0, 6)
RfCorner.Parent = RefreshBtn

local RfStroke = Instance.new("UIStroke")
RfStroke.Thickness = 1
RfStroke.Color = CurrentThemeColor
RfStroke.Transparency = 0.4
RfStroke.Parent = RefreshBtn

local SrvScroller = Instance.new("ScrollingFrame")
SrvScroller.Size = UDim2.new(1, -30, 1, -75)
SrvScroller.Position = UDim2.new(0, 15, 0, 38)
SrvScroller.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
SrvScroller.BorderSizePixel = 0
SrvScroller.CanvasSize = UDim2.new(0, 0, 0, 0)
SrvScroller.ScrollBarThickness = 3
SrvScroller.Parent = ServersContentFrame

local SrvScrollerCorner = Instance.new("UICorner")
SrvScrollerCorner.CornerRadius = UDim.new(0, 8)
SrvScrollerCorner.Parent = SrvScroller

local SrvStroke = Instance.new("UIStroke")
SrvStroke.Thickness = 1.5
SrvStroke.Color = CurrentThemeColor
SrvStroke.Parent = SrvScroller

local SrvLayout = Instance.new("UIListLayout")
SrvLayout.SortOrder = Enum.SortOrder.LayoutOrder
SrvLayout.Padding = UDim.new(0, 4)
SrvLayout.Parent = SrvScroller

local SrvPadding = Instance.new("UIPadding")
SrvPadding.PaddingTop = UDim.new(0, 6)
SrvPadding.PaddingBottom = UDim.new(0, 6)
SrvPadding.PaddingLeft = UDim.new(0, 6)
SrvPadding.PaddingRight = UDim.new(0, 6)
SrvPadding.Parent = SrvScroller

local SrvStatus = Instance.new("TextLabel")
SrvStatus.Size = UDim2.new(1, -30, 0, 16)
SrvStatus.Position = UDim2.new(0, 15, 1, -20)
SrvStatus.BackgroundTransparency = 1
SrvStatus.Text = "Click REFRESH to load server list"
SrvStatus.TextColor3 = Color3.fromRGB(150, 150, 160)
SrvStatus.Font = Enum.Font.Gotham
SrvStatus.TextSize = 10
SrvStatus.TextXAlignment = Enum.TextXAlignment.Left
SrvStatus.Parent = ServersContentFrame

-- ============================================
-- CONFIRM JOIN DIALOG
-- ============================================
local ConfirmOverlay = Instance.new("Frame")
ConfirmOverlay.Size = UDim2.new(1, 0, 1, 0)
ConfirmOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
ConfirmOverlay.BackgroundTransparency = 0.5
ConfirmOverlay.BorderSizePixel = 0
ConfirmOverlay.Visible = false
ConfirmOverlay.ZIndex = 200
ConfirmOverlay.Parent = MainFrame

local ConfirmBox = Instance.new("Frame")
ConfirmBox.Size = UDim2.new(0, 340, 0, 160)
ConfirmBox.Position = UDim2.new(0.5, -170, 0.5, -80)
ConfirmBox.BackgroundColor3 = DarkBG
ConfirmBox.BorderSizePixel = 0
ConfirmBox.ZIndex = 201
ConfirmBox.Parent = ConfirmOverlay

local CB_Corner = Instance.new("UICorner")
CB_Corner.CornerRadius = UDim.new(0, 12)
CB_Corner.Parent = ConfirmBox

local CB_Stroke = Instance.new("UIStroke")
CB_Stroke.Thickness = 2
CB_Stroke.Color = CurrentThemeColor
CB_Stroke.Parent = ConfirmBox

local CB_Title = Instance.new("TextLabel")
CB_Title.Size = UDim2.new(1, -30, 0, 22)
CB_Title.Position = UDim2.new(0, 15, 0, 15)
CB_Title.BackgroundTransparency = 1
CB_Title.Text = "CONFIRM JOIN SERVER"
CB_Title.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_Title.Font = Enum.Font.GothamBold
CB_Title.TextSize = 13
CB_Title.TextXAlignment = Enum.TextXAlignment.Left
CB_Title.ZIndex = 202
CB_Title.Parent = ConfirmBox

local CB_JobId = Instance.new("TextLabel")
CB_JobId.Size = UDim2.new(1, -30, 0, 16)
CB_JobId.Position = UDim2.new(0, 15, 0, 40)
CB_JobId.BackgroundTransparency = 1
CB_JobId.Text = "Job ID: ..."
CB_JobId.TextColor3 = CurrentThemeColor
CB_JobId.Font = Enum.Font.Code
CB_JobId.TextSize = 10
CB_JobId.TextXAlignment = Enum.TextXAlignment.Left
CB_JobId.ZIndex = 202
CB_JobId.Parent = ConfirmBox

local CB_Info = Instance.new("TextLabel")
CB_Info.Size = UDim2.new(1, -30, 0, 16)
CB_Info.Position = UDim2.new(0, 15, 0, 58)
CB_Info.BackgroundTransparency = 1
CB_Info.Text = ""
CB_Info.TextColor3 = Color3.fromRGB(200, 200, 210)
CB_Info.Font = Enum.Font.Gotham
CB_Info.TextSize = 10
CB_Info.TextWrapped = true
CB_Info.TextXAlignment = Enum.TextXAlignment.Left
CB_Info.ZIndex = 202
CB_Info.Parent = ConfirmBox

local CB_OnlineList = Instance.new("TextLabel")
CB_OnlineList.Size = UDim2.new(1, -30, 0, 16)
CB_OnlineList.Position = UDim2.new(0, 15, 0, 76)
CB_OnlineList.BackgroundTransparency = 1
CB_OnlineList.Text = ""
CB_OnlineList.TextColor3 = Color3.fromRGB(140, 180, 220)
CB_OnlineList.Font = Enum.Font.Gotham
CB_OnlineList.TextSize = 9
CB_OnlineList.TextWrapped = true
CB_OnlineList.TextXAlignment = Enum.TextXAlignment.Left
CB_OnlineList.ZIndex = 202
CB_OnlineList.Parent = ConfirmBox

local CB_AddFriend = Instance.new("TextButton")
CB_AddFriend.Size = UDim2.new(0, 140, 0, 28)
CB_AddFriend.Position = UDim2.new(0, 15, 1, -78)
CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
CB_AddFriend.Text = "+ ADD FRIEND"
CB_AddFriend.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_AddFriend.Font = Enum.Font.GothamBold
CB_AddFriend.TextSize = 10
CB_AddFriend.ZIndex = 202
CB_AddFriend.Parent = ConfirmBox
CB_AddFriend.Visible = false

local CBF_Corner = Instance.new("UICorner")
CBF_Corner.CornerRadius = UDim.new(0, 6)
CBF_Corner.Parent = CB_AddFriend

local CBF_Stroke = Instance.new("UIStroke")
CBF_Stroke.Thickness = 1
CBF_Stroke.Color = Color3.fromRGB(100, 220, 140)
CBF_Stroke.Parent = CB_AddFriend

local CB_Yes = Instance.new("TextButton")
CB_Yes.Size = UDim2.new(0, 140, 0, 32)
CB_Yes.Position = UDim2.new(0, 15, 1, -47)
CB_Yes.BackgroundColor3 = CurrentThemeColor
CB_Yes.Text = "JOIN NOW"
CB_Yes.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_Yes.Font = Enum.Font.GothamBold
CB_Yes.TextSize = 11
CB_Yes.ZIndex = 202
CB_Yes.Parent = ConfirmBox

local CBY_Corner = Instance.new("UICorner")
CBY_Corner.CornerRadius = UDim.new(0, 8)
CBY_Corner.Parent = CB_Yes

local CB_No = Instance.new("TextButton")
CB_No.Size = UDim2.new(0, 140, 0, 32)
CB_No.Position = UDim2.new(1, -155, 1, -47)
CB_No.BackgroundColor3 = SecondaryBG
CB_No.Text = "CANCEL"
CB_No.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_No.Font = Enum.Font.GothamBold
CB_No.TextSize = 11
CB_No.ZIndex = 202
CB_No.Parent = ConfirmBox

local CBN_Corner = Instance.new("UICorner")
CBN_Corner.CornerRadius = UDim.new(0, 8)
CBN_Corner.Parent = CB_No

local CBN_Stroke = Instance.new("UIStroke")
CBN_Stroke.Thickness = 1
CBN_Stroke.Color = Color3.fromRGB(80, 80, 90)
CBN_Stroke.Parent = CB_No

local pendingJoinJobId = nil
local pendingAddFriendIds = {}

local function showConfirmDialog(jobId, infoText, onlineNames, onlineIds)
    pendingJoinJobId = jobId
    pendingAddFriendIds = onlineIds or {}
    CB_JobId.Text = "Job ID: " .. string.sub(jobId, 1, 20) .. "..."
    CB_Info.Text = infoText or ""
    local namesStr = table.concat(onlineNames or {}, ", ")
    if #namesStr > 60 then namesStr = string.sub(namesStr, 1, 57) .. "..." end
    if namesStr == "" then namesStr = "(no Riser users in this server)" end
    CB_OnlineList.Text = "Users: " .. namesStr
    CB_AddFriend.Visible = (#pendingAddFriendIds > 0)
    ConfirmBox.Size = UDim2.new(0, 300, 0, 170)
    ConfirmBox.Position = UDim2.new(0.5, -150, 0.5, -85)
    CB_Yes.Position = UDim2.new(0, 15, 1, -47)
    CB_No.Position = UDim2.new(1, -155, 1, -47)
    CB_AddFriend.Position = UDim2.new(0, 15, 1, -85)
    ConfirmOverlay.Visible = true
    ConfirmOverlay.BackgroundTransparency = 1
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 340, 0, 200),
        Position = UDim2.new(0.5, -170, 0.5, -100)
    }):Play()
    task.delay(0.26, function()
        CB_Yes.Position = UDim2.new(0, 15, 1, -47)
        CB_No.Position = UDim2.new(1, -155, 1, -47)
        if CB_AddFriend.Visible then
            CB_AddFriend.Position = UDim2.new(0, 15, 1, -85)
        end
    end)
end

local function hideConfirmDialog()
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 300, 0, 170),
        Position = UDim2.new(0.5, -150, 0.5, -85)
    }):Play()
    task.delay(0.22, function()
        ConfirmOverlay.Visible = false
        pendingJoinJobId = nil
        pendingAddFriendIds = {}
        CB_AddFriend.Visible = false
    end)
end

CB_No.Activated:Connect(hideConfirmDialog)

CB_Yes.Activated:Connect(function()
    local jid = pendingJoinJobId
    hideConfirmDialog()
    if not jid then return end
    SrvStatus.Text = "Teleporting to " .. string.sub(jid, 1, 8) .. "..."
    SrvStatus.TextColor3 = CurrentThemeColor
    task.spawn(function()
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, jid, LocalPlayer)
        end)
        if not ok then
            SrvStatus.Text = "Teleport failed: " .. tostring(err)
            SrvStatus.TextColor3 = Color3.fromRGB(255, 80, 80)
        end
    end)
end)

CB_AddFriend.Activated:Connect(function()
    local ids = pendingAddFriendIds
    if #ids == 0 then return end
    CB_AddFriend.Text = "..."
    CB_AddFriend.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
    task.spawn(function()
        local successCount = 0
        for _, id in ipairs(ids) do
            local ok = pcall(function()
                local res = request_func({
                    Url = "https://friends.roblox.com/v1/users/" .. tostring(id) .. "/follow",
                    Method = "POST",
                    Headers = { ["Content-Type"] = "application/json", ["Accept"] = "application/json" },
                    Body = "{}",
                })
                if res and (res.StatusCode == 200 or res.StatusCode == 204) then
                    successCount = successCount + 1
                end
            end)
        end
        if successCount > 0 then
            CB_AddFriend.Text = "Sent (" .. successCount .. ")"
            CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
        else
            CB_AddFriend.Text = "Failed"
            CB_AddFriend.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
        end
        task.delay(2, function()
            if CB_AddFriend and CB_AddFriend.Parent then
                CB_AddFriend.Text = "+ ADD FRIEND"
                CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
            end
        end)
    end)
end)

-- ============================================
-- SERVER ITEM
-- ============================================
local function createServerItem(server, index)
    local rawJobId = server.server
    if not rawJobId then return end

    local jobId = string.gsub(rawJobId, "^SecretChat_", "")

    local onlineCount = server.online_count or 0
    local onlineNames = server.online_names or {}
    local onlineIds = server.online_ids or {}

    local lastSender = server.last_sender or "?"
    local lastChat = server.last_chat or ""
    local lastTs = server.last_ts or 0

    local age = os.time() - math.floor(lastTs)
    local isStale = age > SERVER_TIMEOUT_SECONDS

    local Item = Instance.new("TextButton")
    Item.Size = UDim2.new(1, 0, 0, 58)
    Item.BackgroundColor3 = isStale and Color3.fromRGB(35, 25, 25) or Color3.fromRGB(28, 28, 36)
    Item.Text = ""
    Item.AutoButtonColor = false
    Item.LayoutOrder = index
    Item.Parent = SrvScroller

    local Ic = Instance.new("UICorner")
    Ic.CornerRadius = UDim.new(0, 6)
    Ic.Parent = Item

    local IStroke = Instance.new("UIStroke")
    IStroke.Thickness = 1
    IStroke.Color = isStale and Color3.fromRGB(100, 50, 50) or CurrentThemeColor
    IStroke.Transparency = 0.4
    IStroke.Parent = Item

    local JobLbl = Instance.new("TextLabel")
    JobLbl.Size = UDim2.new(1, -100, 0, 16)
    JobLbl.Position = UDim2.new(0, 8, 0, 4)
    JobLbl.BackgroundTransparency = 1
    JobLbl.Text = string.sub(jobId, 1, 22) .. "..."
    JobLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    JobLbl.Font = Enum.Font.Code
    JobLbl.TextSize = 11
    JobLbl.TextXAlignment = Enum.TextXAlignment.Left
    JobLbl.Parent = Item

    local OnlineLbl = Instance.new("TextLabel")
    OnlineLbl.Size = UDim2.new(0, 90, 0, 16)
    OnlineLbl.Position = UDim2.new(1, -98, 0, 4)
    OnlineLbl.BackgroundTransparency = 1
    OnlineLbl.Text = onlineCount .. " online"
    OnlineLbl.TextColor3 = onlineCount > 0 and Color3.fromRGB(180, 220, 180) or Color3.fromRGB(150, 150, 160)
    OnlineLbl.Font = Enum.Font.GothamBold
    OnlineLbl.TextSize = 10
    OnlineLbl.TextXAlignment = Enum.TextXAlignment.Right
    OnlineLbl.Parent = Item

    local PreviewLbl = Instance.new("TextLabel")
    PreviewLbl.Size = UDim2.new(1, -16, 0, 14)
    PreviewLbl.Position = UDim2.new(0, 8, 0, 22)
    PreviewLbl.BackgroundTransparency = 1
    local previewText
    if isImageText(lastChat) then
        previewText = lastSender .. ": [Sticker]"
    else
        previewText = lastSender .. ": " .. stripTags(lastChat)
    end
    if #previewText > 60 then previewText = string.sub(previewText, 1, 57) .. "..." end
    PreviewLbl.Text = previewText
    PreviewLbl.TextColor3 = Color3.fromRGB(200, 200, 210)
    PreviewLbl.Font = Enum.Font.Gotham
    PreviewLbl.TextSize = 10
    PreviewLbl.TextXAlignment = Enum.TextXAlignment.Left
    PreviewLbl.Parent = Item

    local NamesLbl = Instance.new("TextLabel")
    NamesLbl.Size = UDim2.new(1, -90, 0, 14)
    NamesLbl.Position = UDim2.new(0, 8, 0, 38)
    NamesLbl.BackgroundTransparency = 1
    local namesStr = table.concat(onlineNames, ", ")
    if #namesStr > 40 then namesStr = string.sub(namesStr, 1, 37) .. "..." end
    NamesLbl.Text = namesStr ~= "" and ("Users: " .. namesStr) or "Users: (empty)"
    NamesLbl.TextColor3 = Color3.fromRGB(140, 180, 220)
    NamesLbl.Font = Enum.Font.Gotham
    NamesLbl.TextSize = 9
    NamesLbl.TextXAlignment = Enum.TextXAlignment.Left
    NamesLbl.Parent = Item

    local TimeLbl = Instance.new("TextLabel")
    TimeLbl.Size = UDim2.new(0, 80, 0, 14)
    TimeLbl.Position = UDim2.new(1, -88, 0, 38)
    TimeLbl.BackgroundTransparency = 1
    TimeLbl.Text = formatTimestamp(lastTs) .. (isStale and " !" or "")
    TimeLbl.TextColor3 = isStale and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(150, 150, 160)
    TimeLbl.Font = Enum.Font.Gotham
    TimeLbl.TextSize = 9
    TimeLbl.TextXAlignment = Enum.TextXAlignment.Right
    TimeLbl.Parent = Item

    Item.Activated:Connect(function()
        local info = onlineCount .. " online - last " .. formatTimestamp(lastTs)
        if isStale then
            info = info .. "\n(!) Server near timeout (>5 minutes)"
        end
        showConfirmDialog(jobId, info, onlineNames, onlineIds)
    end)
end

-- ============================================
-- LOAD SERVERS
-- ============================================
local isFetching = false
local refreshCooldownActive = false
local cooldownRemaining = 0
local loadingTimer = 0
local loadingTimerThread = nil

local function setRefreshButtonState()
    if refreshCooldownActive then
        RefreshBtn.Text = "WAIT (" .. cooldownRemaining .. "s)"
        RefreshBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
        RfStroke.Color = Color3.fromRGB(80, 80, 90)
    elseif isFetching then
        RefreshBtn.Text = "LOADING (" .. loadingTimer .. "s)"
        RefreshBtn.TextColor3 = Color3.fromRGB(255, 200, 100)
        RfStroke.Color = Color3.fromRGB(255, 200, 100)
    else
        RefreshBtn.Text = "REFRESH"
        RefreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        RfStroke.Color = CurrentThemeColor
    end
end

local function startLoadingTimer()
    loadingTimer = 0
    if loadingTimerThread then
        task.cancel(loadingTimerThread)
    end
    loadingTimerThread = task.spawn(function()
        while isFetching do
            task.wait(1)
            loadingTimer = loadingTimer + 1
            setRefreshButtonState()
            if isFetching then
                SrvStatus.Text = "Fetching server list... (" .. loadingTimer .. "s)"
                SrvStatus.TextColor3 = Color3.fromRGB(255, 200, 100)
            end
        end
    end)
end

local function stopLoadingTimer()
    if loadingTimerThread then
        task.cancel(loadingTimerThread)
        loadingTimerThread = nil
    end
    loadingTimer = 0
end

local function startCooldown()
    refreshCooldownActive = true
    cooldownRemaining = SERVER_COOLDOWN
    setRefreshButtonState()
    task.spawn(function()
        while cooldownRemaining > 0 do
            task.wait(1)
            cooldownRemaining = cooldownRemaining - 1
            setRefreshButtonState()
        end
        refreshCooldownActive = false
        setRefreshButtonState()
    end)
end

local function loadServers()
    if isFetching or refreshCooldownActive then return end
    isFetching = true
    setRefreshButtonState()
    startLoadingTimer()

    for _, child in ipairs(SrvScroller:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    SrvStatus.Text = "Fetching server list... (0s)"
    SrvStatus.TextColor3 = Color3.fromRGB(255, 200, 100)

    task.spawn(function()
        local ok, result = pcall(function()
            local res = request_func({ Url = VERCEL_API, Method = "GET" })
            if not res or res.StatusCode ~= 200 then
                error("HTTP " .. tostring(res and res.StatusCode or "nil"))
            end
            return HttpService:JSONDecode(res.Body)
        end)

        isFetching = false
        stopLoadingTimer()

        if not ok or not result or not result.servers then
            SrvStatus.Text = "Failed to load: " .. tostring(result)
            SrvStatus.TextColor3 = Color3.fromRGB(255, 80, 80)
            setRefreshButtonState()
            return
        end

        local dedupMap = {}
        for _, srv in ipairs(result.servers) do
            local key = srv.server
            if key then
                local existing = dedupMap[key]
                if not existing or (srv.last_ts or 0) > (existing.last_ts or 0) then
                    dedupMap[key] = srv
                end
            end
        end

        local activeServers = {}
        local now = os.time()
        local selfName = "SecretChat_" .. game.JobId
        for key, srv in pairs(dedupMap) do
            local ts = math.floor(srv.last_ts or 0)
            local age = now - ts
            local isSelf = (key == selfName)
            if age <= SERVER_TIMEOUT_SECONDS and not isSelf then
                table.insert(activeServers, srv)
            end
        end

        table.sort(activeServers, function(a, b)
            return (a.last_ts or 0) > (b.last_ts or 0)
        end)

        for i, srv in ipairs(activeServers) do
            createServerItem(srv, i)
        end

        SrvScroller.CanvasSize = UDim2.new(0, 0, 0, SrvLayout.AbsoluteContentSize.Y + 12)

        if #activeServers == 0 then
            SrvStatus.Text = "No active servers (all >5 minutes or empty)"
            SrvStatus.TextColor3 = Color3.fromRGB(255, 180, 80)
        else
            SrvStatus.Text = #activeServers .. " active servers - click to join"
            SrvStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
        end

        setRefreshButtonState()
        startCooldown()
    end)
end

RefreshBtn.Activated:Connect(function()
    if isFetching or refreshCooldownActive then return end
    loadServers()
end)

-- ============================================
-- SETTINGS TAB (with ESP)
-- ============================================
local SettingsContentFrame = Instance.new("Frame", MainFrame)
SettingsContentFrame.Size = UDim2.new(1, 0, 1, -45)
SettingsContentFrame.Position = UDim2.new(0, 0, 0, 45)
SettingsContentFrame.BackgroundTransparency = 1
SettingsContentFrame.Visible = false

local SettingsScroll = Instance.new("ScrollingFrame")
SettingsScroll.Size = UDim2.new(1, -10, 1, -5)
SettingsScroll.Position = UDim2.new(0, 5, 0, 0)
SettingsScroll.BackgroundTransparency = 1
SettingsScroll.CanvasSize = UDim2.new(0, 0, 0, 430)
SettingsScroll.ScrollBarThickness = 3
SettingsScroll.Parent = SettingsContentFrame

local SetTitle = Instance.new("TextLabel")
SetTitle.Size = UDim2.new(1, -30, 0, 25)
SetTitle.Position = UDim2.new(0, 30, 0, 12)
SetTitle.BackgroundTransparency = 1
SetTitle.Text = "SETTINGS"
SetTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTitle.Font = Enum.Font.GothamBold
SetTitle.TextSize = 12
SetTitle.TextXAlignment = Enum.TextXAlignment.Left
SetTitle.Parent = SettingsScroll

local ChatIdentityLbl = Instance.new("TextLabel")
ChatIdentityLbl.Size = UDim2.new(1, -60, 0, 18)
ChatIdentityLbl.Position = UDim2.new(0, 30, 0, 42)
ChatIdentityLbl.BackgroundTransparency = 1
ChatIdentityLbl.Text = "Chat as: " .. ChatAsName
ChatIdentityLbl.TextColor3 = Color3.fromRGB(200, 200, 340)
ChatIdentityLbl.Font = Enum.Font.Gotham
ChatIdentityLbl.TextSize = 11
ChatIdentityLbl.TextXAlignment = Enum.TextXAlignment.Left
ChatIdentityLbl.Parent = SettingsScroll

-- ============================================
-- CHAT IDENTITY SELECTOR
-- ============================================
local DropdownBtn = Instance.new("TextButton")
DropdownBtn.Size = UDim2.new(1, -60, 0, 30)
DropdownBtn.Position = UDim2.new(0, 30, 0, 64)
DropdownBtn.BackgroundColor3 = SecondaryBG
DropdownBtn.Text = "  " .. ChatAsName .. "  ▼"
DropdownBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DropdownBtn.Font = Enum.Font.GothamBold
DropdownBtn.TextSize = 11
DropdownBtn.TextXAlignment = Enum.TextXAlignment.Left
DropdownBtn.ZIndex = 10
DropdownBtn.Parent = SettingsScroll

local DBCorner = Instance.new("UICorner")
DBCorner.CornerRadius = UDim.new(0, 8)
DBCorner.Parent = DropdownBtn

local DBStroke = Instance.new("UIStroke")
DBStroke.Thickness = 1.5
DBStroke.Color = CurrentThemeColor
DBStroke.Parent = DropdownBtn

local DropdownList = Instance.new("ScrollingFrame")
DropdownList.Size = UDim2.new(1, -60, 0, 90)
DropdownList.Position = UDim2.new(0, 30, 0, 98)
DropdownList.BackgroundColor3 = SecondaryBG
DropdownList.BorderSizePixel = 0
DropdownList.Visible = false
DropdownList.ZIndex = 30
DropdownList.CanvasSize = UDim2.new(0, 0, 0, 0)
DropdownList.ScrollBarThickness = 3
DropdownList.Parent = SettingsScroll

local DLCorner = Instance.new("UICorner")
DLCorner.CornerRadius = UDim.new(0, 8)
DLCorner.Parent = DropdownList

local DLStroke = Instance.new("UIStroke")
DLStroke.Thickness = 1.5
DLStroke.Color = CurrentThemeColor
DLStroke.Parent = DropdownList

local DLList = Instance.new("UIListLayout")
DLList.SortOrder = Enum.SortOrder.LayoutOrder
DLList.Padding = UDim.new(0, 2)
DLList.Parent = DropdownList

local function selectChatAs(name, id)
    ChatAsName = name
    ChatAvatarId = id or LocalPlayer.UserId

    DropdownBtn.Text = "  " .. ChatAsName .. "  ▼"
    ChatIdentityLbl.Text = "Chat as: " .. ChatAsName
    DropdownList.Visible = false
end

local function rebuildDropdown()
    for _, child in ipairs(DropdownList:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    refreshPlayerRegistry()

    local selectedStillPresent = false
    for _, entry in ipairs(Registry) do
        if entry.Id == ChatAvatarId then
            selectedStillPresent = true
            break
        end
    end

    if not selectedStillPresent then
        selectChatAs(LocalPlayer.DisplayName or LocalPlayer.Name, LocalPlayer.UserId)
    end

    for _, entry in ipairs(Registry) do
        local Item = Instance.new("TextButton")
        Item.Size = UDim2.new(1, 0, 0, 26)
        Item.BackgroundColor3 = SecondaryBG
        Item.BackgroundTransparency = 1
        Item.Text = "  " .. entry.Name
        Item.TextColor3 = Color3.fromRGB(255, 255, 255)
        Item.Font = Enum.Font.Gotham
        Item.TextSize = 11
        Item.TextXAlignment = Enum.TextXAlignment.Left
        Item.ZIndex = 31
        Item.Parent = DropdownList

        Item.Activated:Connect(function()
            selectChatAs(entry.Name, entry.Id)
        end)
    end

    task.defer(function()
        if DropdownList and DropdownList.Parent then
            DropdownList.CanvasSize = UDim2.new(
                0, 0, 0, DLList.AbsoluteContentSize.Y + 8
            )
        end
    end)
end

rebuildDropdown()

DropdownBtn.Activated:Connect(function()
    DropdownList.Visible = not DropdownList.Visible
    if DropdownList.Visible then
        rebuildDropdown()
    end
end)

Players.PlayerAdded:Connect(function()
    task.wait(0.4)
    if DropdownList and DropdownList.Parent then
        rebuildDropdown()
    end
end)

Players.PlayerRemoving:Connect(function()
    task.wait(0.3)
    if DropdownList and DropdownList.Parent then
        rebuildDropdown()
    end
end)


-- RGB Toggle
local RGBToggleBtn = Instance.new("TextButton")
RGBToggleBtn.Size = UDim2.new(1, -60, 0, 32)
RGBToggleBtn.Position = UDim2.new(0, 30, 0, 205)
RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
RGBToggleBtn.Text = "  RGB NAME & BIO: OFF"
RGBToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RGBToggleBtn.Font = Enum.Font.GothamBold
RGBToggleBtn.TextSize = 11
RGBToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
RGBToggleBtn.Parent = SettingsScroll

local RGBCorner = Instance.new("UICorner")
RGBCorner.CornerRadius = UDim.new(0, 8)
RGBCorner.Parent = RGBToggleBtn

local RGBStroke = Instance.new("UIStroke")
RGBStroke.Thickness = 1.5
RGBStroke.Color = Color3.fromRGB(80, 80, 220)
RGBStroke.Parent = RGBToggleBtn

RGBToggleBtn.Activated:Connect(function()
    if RGB_ACTIVE then
        stopRGBLoop()
        RGBToggleBtn.Text = "  RGB NAME & BIO: OFF"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        RGBStroke.Color = Color3.fromRGB(80, 80, 220)
    else
        startRGBLoop()
        RGBToggleBtn.Text = "  RGB NAME & BIO: ON"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        RGBStroke.Color = CurrentThemeColor
    end
end)

-- ============================================
-- ESP SECTION (inside Settings)
-- ============================================
local ESPDivider = Instance.new("Frame")
ESPDivider.Size = UDim2.new(1, -60, 0, 1)
ESPDivider.Position = UDim2.new(0, 30, 0, 248)
ESPDivider.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
ESPDivider.BorderSizePixel = 0
ESPDivider.Parent = SettingsScroll

local ESPTitle = Instance.new("TextLabel")
ESPTitle.Size = UDim2.new(1, -60, 0, 20)
ESPTitle.Position = UDim2.new(0, 30, 0, 260)
ESPTitle.BackgroundTransparency = 1
ESPTitle.Text = "PLAYER ESP (UNLIMITED)"
ESPTitle.TextColor3 = CurrentThemeColor
ESPTitle.Font = Enum.Font.GothamBold
ESPTitle.TextSize = 11
ESPTitle.TextXAlignment = Enum.TextXAlignment.Left
ESPTitle.Parent = SettingsScroll

-- Toggle ESP (with username always shown)
local ESPToggleBtn = Instance.new("TextButton")
ESPToggleBtn.Size = UDim2.new(1, -60, 0, 32)
ESPToggleBtn.Position = UDim2.new(0, 30, 0, 287)
ESPToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
ESPToggleBtn.Text = "  ESP: ON"
ESPToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ESPToggleBtn.Font = Enum.Font.GothamBold
ESPToggleBtn.TextSize = 11
ESPToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
ESPToggleBtn.Parent = SettingsScroll

local ESPToggleCorner = Instance.new("UICorner")
ESPToggleCorner.CornerRadius = UDim.new(0, 8)
ESPToggleCorner.Parent = ESPToggleBtn

local ESPToggleStroke = Instance.new("UIStroke")
ESPToggleStroke.Thickness = 1.5
ESPToggleStroke.Color = CurrentThemeColor
ESPToggleStroke.Parent = ESPToggleBtn

ESPToggleBtn.Activated:Connect(function()
    ESP_ACTIVE = not ESP_ACTIVE
    ESPToggleBtn.Text = "  ESP: " .. (ESP_ACTIVE and "ON" or "OFF")
    ESPToggleBtn.BackgroundColor3 = ESP_ACTIVE and Color3.fromRGB(20, 45, 35) or Color3.fromRGB(45, 20, 35)
    ESPToggleStroke.Color = ESP_ACTIVE and CurrentThemeColor or Color3.fromRGB(80, 80, 220)
    refreshAllEsp()
end)

-- Player counter
local CountLabel = Instance.new("TextLabel")
CountLabel.Name = "EspCountLabel"
CountLabel.Size = UDim2.new(1, -60, 0, 16)
CountLabel.Position = UDim2.new(0, 30, 0, 326)
CountLabel.BackgroundTransparency = 1
CountLabel.Text = "Tracked: 0 players"
CountLabel.TextColor3 = TEXT_MUTED
CountLabel.Font = Enum.Font.Gotham
CountLabel.TextSize = 10
CountLabel.TextXAlignment = Enum.TextXAlignment.Left
CountLabel.Parent = SettingsScroll

local function updateEspCount()
    local n = 0
    for _ in pairs(ESP_TAGS) do n = n + 1 end
    CountLabel.Text = "Tracked: " .. n .. " players (unlimited)"
end
task.spawn(function()
    while SettingsScroll.Parent do
        updateEspCount()
        task.wait(1)
    end
end)

-- ============================================
-- ABOUT TAB
-- ============================================
local AboutContentFrame = Instance.new("Frame", MainFrame)
AboutContentFrame.Size = UDim2.new(1, 0, 1, -45)
AboutContentFrame.Position = UDim2.new(0, 0, 0, 45)
AboutContentFrame.BackgroundTransparency = 1
AboutContentFrame.Visible = false

local AboutScroll = Instance.new("ScrollingFrame")
AboutScroll.Size = UDim2.new(1, -10, 1, -5)
AboutScroll.Position = UDim2.new(0, 5, 0, 0)
AboutScroll.BackgroundTransparency = 1
AboutScroll.CanvasSize = UDim2.new(0, 0, 0, 600)
AboutScroll.ScrollBarThickness = 3
AboutScroll.Parent = AboutContentFrame

local AboutBox = Instance.new("Frame")
AboutBox.Size = UDim2.new(1, -60, 0, 150)
AboutBox.Position = UDim2.new(0, 30, 0, 10)
AboutBox.BackgroundColor3 = SecondaryBG
AboutBox.BorderSizePixel = 0
AboutBox.Parent = AboutScroll

local AB_Corner = Instance.new("UICorner")
AB_Corner.CornerRadius = UDim.new(0, 12)
AB_Corner.Parent = AboutBox

local AB_Stroke = Instance.new("UIStroke")
AB_Stroke.Thickness = 2
AB_Stroke.Color = CurrentThemeColor
AB_Stroke.Parent = AboutBox

local DevTitle = Instance.new("TextLabel")
DevTitle.Size = UDim2.new(1, -20, 0, 18)
DevTitle.Position = UDim2.new(0, 15, 0, 8)
DevTitle.BackgroundTransparency = 1
DevTitle.Text = "DEVELOPER"
DevTitle.TextColor3 = Color3.fromRGB(150, 150, 160)
DevTitle.Font = Enum.Font.GothamBold
DevTitle.TextSize = 10
DevTitle.TextXAlignment = Enum.TextXAlignment.Left
DevTitle.Parent = AboutBox

local DevName = Instance.new("TextLabel")
DevName.Size = UDim2.new(1, -20, 0, 30)
DevName.Position = UDim2.new(0, 15, 0, 26)
DevName.BackgroundTransparency = 1
DevName.Text = DEV_USERNAME
DevName.TextColor3 = CurrentThemeColor
DevName.Font = Enum.Font.GothamBlack
DevName.TextSize = 22
DevName.TextXAlignment = Enum.TextXAlignment.Left
DevName.Parent = AboutBox

local DevForClara = Instance.new("TextLabel")
DevForClara.Size = UDim2.new(1, -20, 0, 16)
DevForClara.Position = UDim2.new(0, 15, 0, 58)
DevForClara.BackgroundTransparency = 1
DevForClara.Text = "Developed for Clara <3"
DevForClara.TextColor3 = Color3.fromRGB(255, 180, 220)
DevForClara.Font = Enum.Font.GothamMedium
DevForClara.TextSize = 11
DevForClara.TextXAlignment = Enum.TextXAlignment.Left
DevForClara.Parent = AboutBox

local FollowBtn = Instance.new("TextButton")
FollowBtn.Size = UDim2.new(0, 150, 0, 28)
FollowBtn.Position = UDim2.new(0, 15, 0, 80)
FollowBtn.BackgroundColor3 = CurrentThemeColor
FollowBtn.Text = "FOLLOW"
FollowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
FollowBtn.Font = Enum.Font.GothamBold
FollowBtn.TextSize = 11
FollowBtn.Parent = AboutBox

local FB_Corner = Instance.new("UICorner")
FB_Corner.CornerRadius = UDim.new(0, 8)
FB_Corner.Parent = FollowBtn

local FollowStatus = Instance.new("TextLabel")
FollowStatus.Size = UDim2.new(1, -20, 0, 16)
FollowStatus.Position = UDim2.new(0, 15, 0, 113)
FollowStatus.BackgroundTransparency = 1
FollowStatus.Text = ""
FollowStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
FollowStatus.Font = Enum.Font.Gotham
FollowStatus.TextSize = 10
FollowStatus.TextXAlignment = Enum.TextXAlignment.Left
FollowStatus.Parent = AboutBox

FollowBtn.Activated:Connect(function()
    FollowBtn.Text = "..."
    FollowStatus.Text = ""
    task.spawn(function()
        local ok, err = pcall(function()
            if not request_func then error("Executor does not support HTTP") end
            local res = request_func({
                Url = "https://friends.roblox.com/v1/users/" .. tostring(DEV_USERID) .. "/follow",
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                    ["Accept"] = "application/json",
                },
                Body = "{}",
            })
            if not res then error("No response") end
            if res.StatusCode == 200 or res.StatusCode == 204 then
                return true
            else
                error("HTTP " .. tostring(res.StatusCode))
            end
        end)
        if ok then
            FollowBtn.Text = "Followed!"
            FollowBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
            FollowStatus.Text = "Successfully followed " .. DEV_USERNAME
            FollowStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
            task.delay(3, function()
                if FollowBtn and FollowBtn.Parent then
                    FollowBtn.Text = "FOLLOW"
                    FollowBtn.BackgroundColor3 = CurrentThemeColor
                end
            end)
        else
            FollowBtn.Text = "Failed"
            FollowBtn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
            FollowStatus.Text = "Error: " .. tostring(err)
            FollowStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
            task.delay(3, function()
                if FollowBtn and FollowBtn.Parent then
                    FollowBtn.Text = "FOLLOW"
                    FollowBtn.BackgroundColor3 = CurrentThemeColor
                end
            end)
        end
    end)
end)

local TutorialBox = Instance.new("Frame")
TutorialBox.Size = UDim2.new(1, -60, 0, 250)
TutorialBox.Position = UDim2.new(0, 30, 0, 170)
TutorialBox.BackgroundColor3 = SecondaryBG
TutorialBox.BorderSizePixel = 0
TutorialBox.Parent = AboutScroll

local TB_Corner = Instance.new("UICorner")
TB_Corner.CornerRadius = UDim.new(0, 12)
TB_Corner.Parent = TutorialBox

local TB_Stroke = Instance.new("UIStroke")
TB_Stroke.Thickness = 2
TB_Stroke.Color = Color3.fromRGB(100, 200, 255)
TB_Stroke.Parent = TutorialBox

local TutorialTitle = Instance.new("TextLabel")
TutorialTitle.Size = UDim2.new(1, -20, 0, 22)
TutorialTitle.Position = UDim2.new(0, 15, 0, 10)
TutorialTitle.BackgroundTransparency = 1
TutorialTitle.Text = "HOW TO USE"
TutorialTitle.TextColor3 = Color3.fromRGB(100, 200, 255)
TutorialTitle.Font = Enum.Font.GothamBold
TutorialTitle.TextSize = 12
TutorialTitle.TextXAlignment = Enum.TextXAlignment.Left
TutorialTitle.Parent = TutorialBox

local TutorialText = Instance.new("TextLabel")
TutorialText.Size = UDim2.new(1, -20, 0, 210)
TutorialText.Position = UDim2.new(0, 15, 0, 36)
TutorialText.BackgroundTransparency = 1
TutorialText.Text = "CHAT\n"
    .. "• Type a message in the bottom field, press ↑ to send.\n"
    .. "• Click someone's message -> Reply / Copy buttons appear below it.\n"
    .. "• Reply = auto-fills name + first 10 chars of chat.\n"
    .. "• Copy = copies the chat content (without name).\n"
    .. "• Click the message again to hide the buttons.\n"
    .. "• Folder = choose a sticker.\n\n"
    .. "PLAYER ESP\n"
    .. "• ESP = show names above all players' heads.\n"
    .. "• Username is always shown (@username).\n"
    .. "• Unlimited distance (visible from far away).\n\n"
    .. "Using SERVERS Tab\n"
    .. "• Click REFRESH, wait for the loading timer to finish (max ~1 minute).\n"
    .. "• Click a server -> click JOIN NOW to teleport.\n"
    .. "• If you can't join, the server may be Private or Full.\n"
TutorialText.TextColor3 = Color3.fromRGB(230, 230, 240)
TutorialText.Font = Enum.Font.Gotham
TutorialText.TextSize = 10
TutorialText.TextWrapped = true
TutorialText.TextXAlignment = Enum.TextXAlignment.Left
TutorialText.TextYAlignment = Enum.TextYAlignment.Top
TutorialText.Parent = TutorialBox

task.delay(0.2, function()
    AboutScroll.CanvasSize = UDim2.new(0, 0, 0, 450)
end)

-- ============================================
-- NOTIF POPUP
-- ============================================
local sendNotification = function(senderName, text, avatarId)
    if NotifGui:FindFirstChild("CurrentNotif") then
        NotifGui.CurrentNotif:Destroy()
    end

    local NotifGroup = Instance.new("CanvasGroup")
    NotifGroup.Name = "CurrentNotif"
    NotifGroup.Size = UDim2.new(0, 270, 0, 65)
    NotifGroup.Position = UDim2.new(0, -300, 1, -100)
    NotifGroup.BackgroundColor3 = DarkBG
    NotifGroup.GroupTransparency = 1
    NotifGroup.Parent = NotifGui

    local NCorner = Instance.new("UICorner")
    NCorner.CornerRadius = UDim.new(0, 12)
    NCorner.Parent = NotifGroup

    local NStroke = Instance.new("UIStroke")
    NStroke.Thickness = 2
    NStroke.Color = CurrentThemeColor
    NStroke.Parent = NotifGroup

    local NAvatar = Instance.new("ImageLabel")
    NAvatar.Size = UDim2.new(0, 44, 0, 44)
    NAvatar.Position = UDim2.new(0, 12, 0.5, -22)
    NAvatar.BackgroundColor3 = SecondaryBG
    NAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(avatarId or 0) .. "&w=48&h=48"
    NAvatar.Parent = NotifGroup

    local NACorner = Instance.new("UICorner")
    NACorner.CornerRadius = UDim.new(1, 0)
    NACorner.Parent = NAvatar

    local NName = Instance.new("TextLabel")
    NName.Size = UDim2.new(1, -75, 0, 18)
    NName.Position = UDim2.new(0, 65, 0, 12)
    NName.BackgroundTransparency = 1
    NName.Text = senderName or "User"
    NName.TextColor3 = CurrentThemeColor
    NName.Font = Enum.Font.GothamBold
    NName.TextSize = 13
    NName.TextXAlignment = Enum.TextXAlignment.Left
    NName.Parent = NotifGroup

    local NText = Instance.new("TextLabel")
    NText.Size = UDim2.new(1, -75, 0, 25)
    NText.Position = UDim2.new(0, 65, 0, 28)
    NText.BackgroundTransparency = 1
    local preview = text or ""
    if isImageText(preview) then
        preview = "Sent a sticker"
    else
        preview = "Message: " .. preview
    end
    if #preview > 30 then preview = string.sub(preview, 1, 27) .. "..." end
    NText.Text = preview
    NText.TextColor3 = Color3.fromRGB(255, 255, 255)
    NText.Font = Enum.Font.Gotham
    NText.TextSize = 11
    NText.TextXAlignment = Enum.TextXAlignment.Left
    NText.TextWrapped = true
    NText.Parent = NotifGroup

    local Sound = Instance.new("Sound")
    Sound.SoundId = NOTIFICATION_SOUND_ID
    Sound.Volume = 1
    Sound.Parent = NotifGroup
    Sound:Play()

    TweenService:Create(NotifGroup, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        GroupTransparency = 0,
        Position = UDim2.new(0, 15, 1, -100)
    }):Play()

    task.delay(4, function()
        if NotifGroup and NotifGroup.Parent then
            local fadeOut = TweenService:Create(NotifGroup, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                GroupTransparency = 1,
                Position = UDim2.new(0, -300, 1, -100)
            })
            fadeOut:Play()
            fadeOut.Completed:Connect(function() NotifGroup:Destroy() end)
        end
    end)
end

-- ============================================
-- AUTO-SCROLL
-- ============================================
local function updateChatScroll(forceScroll)
    local contentY = UIListLayout.AbsoluteContentSize.Y
    ChatDisplay.CanvasSize = UDim2.new(0, 0, 0, contentY + 45)

    local currentPos = ChatDisplay.CanvasPosition.Y
    local windowH = ChatDisplay.AbsoluteWindowSize.Y
    local maxScroll = math.max(0, contentY + 45 - windowH)
    local isNearBottom = (maxScroll - currentPos) < 60

    if forceScroll or isNearBottom then
        task.defer(function()
            TweenService:Create(ChatDisplay, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                CanvasPosition = Vector2.new(0, maxScroll)
            }):Play()
        end)
    end
end

UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    updateChatScroll(false)
end)

-- ============================================
-- MESSAGE UI
-- ============================================
local function addMessageToUI(sender, text, avatarId, isSystem, showNotif)
    sender = (sender and sender ~= "") and sender or "User"
    text = text or ""

    local MsgFrame = Instance.new("Frame")
    MsgFrame.Size = UDim2.new(1, 0, 0, 0)
    MsgFrame.AutomaticSize = Enum.AutomaticSize.Y
    MsgFrame.BackgroundTransparency = 1
    MsgFrame.ZIndex = 2
    MsgFrame.Parent = ChatDisplay

    local Padding = Instance.new("UIPadding")
    Padding.PaddingLeft = UDim.new(0, 35)
    Padding.Parent = MsgFrame

    if avatarId and not isSystem then
        local MiniAvatar = Instance.new("ImageLabel")
        MiniAvatar.Size = UDim2.new(0, 24, 0, 24)
        MiniAvatar.Position = UDim2.new(0, -30, 0, 2)
        MiniAvatar.BackgroundColor3 = SecondaryBG
        MiniAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(avatarId) .. "&w=48&h=48"
        MiniAvatar.ZIndex = 2
        MiniAvatar.Parent = MsgFrame
        local MACorner = Instance.new("UICorner")
        MACorner.CornerRadius = UDim.new(1, 0)
        MACorner.Parent = MiniAvatar
    end

    if not isSystem then
        createOverheadBubble(sender, text, avatarId)
    end

    if showNotif and not isSystem then
        sendNotification(sender, text, avatarId)
    end

    if isSystem then
        Padding.PaddingLeft = UDim.new(0, 10)
        MsgFrame.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        MsgFrame.BackgroundTransparency = 0.5
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = MsgFrame
        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1, 0, 1, 0)
        Label.AutomaticSize = Enum.AutomaticSize.Y
        Label.BackgroundTransparency = 1
        Label.TextSize = 11
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.TextWrapped = true
        Label.RichText = true
        Label.TextColor3 = CurrentThemeColor
        Label.Text = text
        Label.Parent = MsgFrame
    else
        MsgFrame.BackgroundTransparency = 0.99
        MsgFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        MsgFrame.Active = true

        local MsgLayout = Instance.new("UIListLayout")
        MsgLayout.SortOrder = Enum.SortOrder.LayoutOrder
        MsgLayout.Padding = UDim.new(0, 0)
        MsgLayout.Parent = MsgFrame

        local Label = Instance.new("TextLabel")
        Label.LayoutOrder = 1
        Label.Size = UDim2.new(1, 0, 0, 16)
        Label.BackgroundTransparency = 1
        Label.TextSize = 13
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.RichText = true
        Label.ZIndex = 2
        Label.Parent = MsgFrame
        Label.Text = '<font color="#FFFFFF"><b>' .. sender .. '</b></font>:'

        if isImageText(text) then
            local Img = Instance.new("ImageLabel")
            Img.LayoutOrder = 2
            Img.Size = UDim2.new(0, 110, 0, 110)
            Img.BackgroundColor3 = SecondaryBG
            Img.Image = text
            Img.ScaleType = Enum.ScaleType.Fit
            Img.Parent = MsgFrame
            local IC = Instance.new("UICorner")
            IC.CornerRadius = UDim.new(0, 8)
            IC.Parent = Img
        else
            local TB = Instance.new("TextLabel")
            TB.LayoutOrder = 2
            TB.Size = UDim2.new(1, 0, 0, 0)
            TB.AutomaticSize = Enum.AutomaticSize.Y
            TB.BackgroundTransparency = 1
            TB.TextSize = 13
            TB.Font = Enum.Font.Gotham
            TB.TextColor3 = Color3.fromRGB(255, 255, 255)
            TB.TextXAlignment = Enum.TextXAlignment.Left
            TB.TextWrapped = true
            TB.Text = text
            TB.Parent = MsgFrame
        end

        local ActionRow = Instance.new("Frame")
        ActionRow.Name = "ActionRow"
        ActionRow.LayoutOrder = 3
        ActionRow.Size = UDim2.new(1, 0, 0, 0)
        ActionRow.BackgroundTransparency = 1
        ActionRow.Visible = false
        ActionRow.ZIndex = 3
        ActionRow.Parent = MsgFrame

        local ReplyInline = Instance.new("TextButton")
        ReplyInline.Size = UDim2.new(0, 60, 1, 0)
        ReplyInline.BackgroundColor3 = SecondaryBG
        ReplyInline.Text = "Reply"
        ReplyInline.TextColor3 = CurrentThemeColor
        ReplyInline.Font = Enum.Font.GothamBold
        ReplyInline.TextSize = 10
        ReplyInline.ZIndex = 3
        ReplyInline.Parent = ActionRow
        local RIC = Instance.new("UICorner")
        RIC.CornerRadius = UDim.new(0, 5)
        RIC.Parent = ReplyInline

        local CopyInline = Instance.new("TextButton")
        CopyInline.Size = UDim2.new(0, 60, 1, 0)
        CopyInline.Position = UDim2.new(0, 66, 0, 0)
        CopyInline.BackgroundColor3 = SecondaryBG
        CopyInline.Text = "Copy"
        CopyInline.TextColor3 = Color3.fromRGB(200, 200, 210)
        CopyInline.Font = Enum.Font.GothamBold
        CopyInline.TextSize = 10
        CopyInline.ZIndex = 3
        CopyInline.Parent = ActionRow
        local CIC = Instance.new("UICorner")
        CIC.CornerRadius = UDim.new(0, 5)
        CIC.Parent = CopyInline

        MsgFrame.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                local willShow = not ActionRow.Visible
                ActionRow.Visible = willShow
                ActionRow.Size = willShow and UDim2.new(1, 0, 0, 22) or UDim2.new(1, 0, 0, 0)
            end
        end)

        -- REPLY HANDLER (v8.2): no CaptureFocus, no CursorPosition
        ReplyInline.Activated:Connect(function()
            local replyText = isImageText(text) and "[Sticker]" or stripTags(text)
            local preview10 = string.sub(replyText, 1, 10)

            ActionRow.Visible = false
            ActionRow.Size = UDim2.new(1, 0, 0, 0)

            TextBox.Text = "(" .. sender .. ":" .. preview10 .. ")reply:"
        end)

        CopyInline.Activated:Connect(function()
            local copyText = isImageText(text) and text or stripTags(text)
            local ok = copyToClipboard(copyText)
            ActionRow.Visible = false
            ActionRow.Size = UDim2.new(1, 0, 0, 0)
            if ok then
                addMessageToUI(nil, "Text copied to clipboard!", nil, true, false)
            else
                addMessageToUI(nil, "Copy failed (executor does not support clipboard)", nil, true, false)
            end
        end)
    end

    task.defer(function() updateChatScroll(true) end)
end

-- ============================================
-- SEND MESSAGE
-- ============================================
sendMessage = function(message, isSystemMsg)
    if not message or message == "" or string.gsub(message, " ", "") == "" then return end

    if not isSystemMsg then
        if (tick() - LastMessageTime) < MESSAGE_COOLDOWN then
            addMessageToUI(nil, "Slow down! Anti-spam active.", nil, true, false)
            return
        end
        LastMessageTime = tick()
    end

    if string.lower(message) == "/help" then
        TextBox.Text = ""
        addMessageToUI(nil, "Support: contact soq_lnx.", nil, true, false)
        return
    end

    local msgId = "msg_" .. tostring(UserId) .. "_" .. tostring(math.floor(tick() * 10000))
    renderedMessageIds[msgId] = true

    local count = 0
    for k in pairs(renderedMessageIds) do
        count = count + 1
        if count > MAX_RENDERED_IDS then
            renderedMessageIds[k] = nil
        end
    end

    if isSystemMsg then
        addMessageToUI(nil, message, nil, true, false)
    else
        addMessageToUI(ChatAsName, message, ChatAvatarId, false, false)
    end
    TextBox.Text = ""

    local payload = HttpService:JSONEncode({
        Sender = isSystemMsg and "SYSTEM" or ChatAsName,
        Text = message,
        Timestamp = os.time(),
        UserId = isSystemMsg and 0 or ChatAvatarId,
        IsSystem = isSystemMsg or false
    })

    task.spawn(function()
        pcall(function()
            local putUrl = string.gsub(FirebaseURL, "%.json$", "/" .. msgId .. ".json")
            request_func({
                Url = putUrl,
                Method = "PUT",
                Headers = { ["Content-Type"] = "application/json" },
                Body = payload
            })
        end)
    end)
end

-- ============================================
-- TAB SWITCHING
-- ============================================
local function SwitchTab(tab)
    local muted = Color3.fromRGB(150, 150, 160)
    ChatTabBtn.TextColor3 = (tab == "Chat") and CurrentThemeColor or muted
    ServersTabBtn.TextColor3 = (tab == "Servers") and CurrentThemeColor or muted
    SettingsTabBtn.TextColor3 = (tab == "Settings") and CurrentThemeColor or muted
    AboutTabBtn.TextColor3 = (tab == "About") and CurrentThemeColor or muted
    ChatContentFrame.Visible = (tab == "Chat")
    ServersContentFrame.Visible = (tab == "Servers")
    SettingsContentFrame.Visible = (tab == "Settings")
    AboutContentFrame.Visible = (tab == "About")
end

ChatTabBtn.Activated:Connect(function() SwitchTab("Chat") end)
ServersTabBtn.Activated:Connect(function() SwitchTab("Servers") end)
SettingsTabBtn.Activated:Connect(function() SwitchTab("Settings") end)
AboutTabBtn.Activated:Connect(function() SwitchTab("About") end)

SendBtn.Activated:Connect(function() sendMessage(TextBox.Text) end)
TextBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then sendMessage(TextBox.Text) end
end)

-- ============================================
-- START + POLLING
-- ============================================
local function startChatSystem()
    SplashGui:Destroy()
    ScreenGui.Enabled = true
    IsFullyLoaded = true
    MainFrame.Visible = true

    task.defer(function()
        task.wait(0.1)
        if MainFrame and MainFrame.Parent then
            centerOnScreen(MAIN_SIZE)
        end
    end)

    task.spawn(function()
        task.wait(1)
        pcall(function()
            if NameRemote then
                NameRemote:FireServer("RolePlayName", RP_NAME_TEXT)
            end
        end)
    end)

    task.spawn(function()
        task.wait(1.5)
        if not RGB_ACTIVE then
            startRGBLoop()
            if RGBToggleBtn then
                RGBToggleBtn.Text = "  RGB NAME & BIO: ON"
                RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
                RGBStroke.Color = CurrentThemeColor
            end
        end
    end)

    -- Init ESP realtime
    setupRealtimeEsp()

    task.spawn(function()
        while task.wait(1.5) do
            if not ScreenGui or not ScreenGui.Parent then break end
            pcall(function()
                local response = request_func({ Url = FirebaseURL, Method = "GET" })
                if response and response.StatusCode == 200 and response.Body ~= "null" then
                    local data = HttpService:JSONDecode(response.Body)
                    if data then
                        for msgId, msgObj in pairs(data) do
                            if not renderedMessageIds[msgId] then
                                renderedMessageIds[msgId] = true
                                local msgTimestamp = msgObj.Timestamp or 0
                                if msgTimestamp >= ScriptStartTime then
                                    addMessageToUI(
                                        msgObj.Sender,
                                        msgObj.Text,
                                        msgObj.UserId,
                                        msgObj.IsSystem,
                                        true
                                    )
                                end
                            end
                        end
                    end
                end
            end)
        end
    end)
end

-- ============================================
-- CLEANUP ESP ON DESTROY
-- ============================================
ScreenGui.AncestryChanged:Connect(function(_, parent)
    if not parent then
        for _, conn in ipairs(ESP_CONNECTIONS) do
            pcall(function() conn:Disconnect() end)
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            removeEspTag(plr)
        end
    end
end)

SplashOk.MouseButton1Click:Connect(startChatSystem)
    CHANGELOG v8.4:
    - ESP unlimited distance (MaxDistance = 0, distance slider removed)
    - Overhead bubble appears on SENDER's head, not LocalPlayer
    - Sender matching via UserId first, fallback to name
    - ESP now always shows username (no separate toggle)
    - ESP tags refresh in realtime when players join/leave
    - RP Name info text removed, ESP button moved up

    CHANGELOG v8.3:
    - Player ESP integration into Settings tab
    - ESP ON/OFF toggle
    - ESP tag doesn't conflict with overhead bubble (different object names)

    CHANGELOG v8.2:
    - ReplyInline handler does NOT call CaptureFocus
    - ReplyInline handler does NOT set CursorPosition
    - ActionRow hidden first, then TextBox.Text filled

    CHANGELOG v8.1:
    - InputBar & TextBox given explicit Active/ZIndex/Selectable
    - TextBox.ClearTextOnFocus = false
    - ReplyInline handler fixed

    CHANGELOG v8:
    - Separate Action Menu REMOVED
    - Inline Reply / Copy buttons below each chat message

    CHANGELOG v7:
    - Splash screen, Chat/Servers/Settings/About tabs
    - RGB name & bio, RP name auto-set
    - Server browser with Vercel API
]]

local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local UserId = LocalPlayer.UserId
local ScriptStartTime = os.time()

local TargetGui = CoreGui
if not pcall(function() return CoreGui.Name end) then
    TargetGui = PlayerGui
end

-- ============================================
-- CONFIG
-- ============================================
local NOTIFICATION_SOUND_ID = "rbxassetid://131661992591924"
local TOGGLE_SOUND_ID = "rbxassetid://12221967195"
local CurrentThemeColor = Color3.fromRGB(255, 20, 147)
local DarkBG = Color3.fromRGB(18, 18, 24)
local SecondaryBG = Color3.fromRGB(28, 28, 36)
local TEXT_MUTED = Color3.fromRGB(150, 150, 160)
local renderedMessageIds = {}
local IsFullyLoaded = false
local uiToggled = true
local LastMessageTime = 0
local MESSAGE_COOLDOWN = 1.5
local MAX_RENDERED_IDS = 2000

-- Vercel API config
local VERCEL_API = "https://sorongtechone-logger.vercel.app/api"
local SERVER_COOLDOWN = 30
local SERVER_TIMEOUT_SECONDS = 10 * 60

local MAIN_SIZE = UDim2.new(0, 460, 0, 320)

-- Developer info
local DEV_USERNAME = "soq_lnx"
local DEV_USERID = 11842683015

-- ============================================
-- ESP STATE
-- ============================================
local ESP_ACTIVE = true
local ESP_TAGS = {}         -- [player] = BillboardGui
local ESP_CONNECTIONS = {}

-- ============================================
-- RGB + RP NAME STATE
-- ============================================
local RGB_ACTIVE = false
local RGB_THREAD = nil
local ColorRemote = nil
local NameRemote = nil
local RP_NAME_TEXT = " 〲ʀɪꜱᴇʀ ʀᴇᴄʜᴀᴛ 〲"

local function findRemote(name)
    local locations = {
        ReplicatedStorage,
        PlayerGui,
        LocalPlayer,
        ReplicatedStorage:FindFirstChild("Remotes"),
        ReplicatedStorage:FindFirstChild("RemoteEvents"),
        ReplicatedStorage:FindFirstChild("Events"),
        ReplicatedStorage:FindFirstChild("Remote"),
    }
    for _, loc in ipairs(locations) do
        if loc then
            local found = loc:FindFirstChild(name, true)
            if found and (found:IsA("RemoteEvent") or found:IsA("UnreliableRemoteEvent")) then
                return found
            end
        end
    end
    return nil
end

ColorRemote = findRemote("1RPNam1eColo1r") or findRemote("ColorRemote")
NameRemote  = findRemote("1RPNam1eTex1t")  or findRemote("NameRemote")

local function startRGBLoop()
    if RGB_ACTIVE then return end
    RGB_ACTIVE = true
    RGB_THREAD = task.spawn(function()
        while RGB_ACTIVE do
            local c = Color3.fromHSV(tick() % 5 / 5, 1, 1)
            pcall(function()
                if ColorRemote then
                    ColorRemote:FireServer("PickingRPNameColor", c)
                    ColorRemote:FireServer("PickingRPBioColor", c)
                end
            end)
            task.wait(0.1)
        end
    end)
end

local function stopRGBLoop()
    RGB_ACTIVE = false
    RGB_THREAD = nil
end

local CurrentServerId = (game.JobId ~= "" and game.JobId) or "StudioLocalServer"
local FirebaseURL = "https://riserchat-b8295-default-rtdb.asia-southeast1.firebasedatabase.app/SecretChat_" .. CurrentServerId .. ".json"

-- ============================================
-- CHAT IDENTITY + PLAYER REGISTRY
-- ============================================
local ChatAsName = LocalPlayer.DisplayName or LocalPlayer.Name
local ChatAvatarId = LocalPlayer.UserId
local Registry = {}

local function refreshPlayerRegistry()
    Registry = {}

    table.insert(Registry, {
        Name = LocalPlayer.DisplayName or LocalPlayer.Name,
        Id = LocalPlayer.UserId
    })

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            table.insert(Registry, {
                Name = plr.DisplayName or plr.Name,
                Id = plr.UserId
            })
        end
    end
end

refreshPlayerRegistry()

-- ============================================
-- HTTP WRAPPER
-- ============================================
local request_func = (syn and syn.request) or (http and http.request) or http_request or request or (fluxus and fluxus.request)

if not request_func then
    request_func = function(options)
        local ok, res = pcall(function()
            if options.Method == "GET" then
                return { StatusCode = 200, Body = game:HttpGet(options.Url) }
            elseif options.Method == "POST" or options.Method == "PUT" then
                local body = options.Body or ""
                local okPost, resPost = pcall(function()
                    return game:HttpPost(options.Url, body)
                end)
                if okPost then
                    return { StatusCode = 200, Body = resPost or "" }
                end
                return { StatusCode = 400, Body = "null" }
            end
            return { StatusCode = 400, Body = "null" }
        end)
        return ok and res or { StatusCode = 400, Body = "null" }
    end
end

-- ============================================
-- CLIPBOARD HELPER
-- ============================================
local function copyToClipboard(text)
    local ok = pcall(function()
        if setclipboard then
            setclipboard(text)
        elseif toclipboard then
            toclipboard(text)
        elseif set_clipboard then
            set_clipboard(text)
        else
            error("Executor does not support clipboard")
        end
    end)
    return ok
end

local function formatTimestamp(ts)
    if not ts or ts == 0 then return "?" end
    local diff = os.time() - math.floor(ts)
    if diff < 0 then diff = 0 end
    if diff < 60 then return diff .. "s ago"
    elseif diff < 3600 then return math.floor(diff/60) .. "m ago"
    else return math.floor(diff/3600) .. "h ago" end
end

local function stripTags(s)
    if not s then return "" end
    return (string.gsub(s, "<.->", ""))
end

local function isImageText(s)
    if not s then return false end
    return (string.find(s, "rbxassetid://") or string.find(s, "rbxthumb://") or string.find(s, "roblox.com/asset")) ~= nil
end

-- ============================================
-- ESP CORE LOGIC (UNLIMITED DISTANCE)
-- ============================================
local function buildEspText(plr)
    -- Always show DisplayName @Username
    return (plr.DisplayName or plr.Name) .. " @" .. plr.Name
end

local function createEspTag(plr)
    if not ESP_ACTIVE then return end
    if plr == LocalPlayer then return end
    if not plr.Character then return end
    local head = plr.Character:FindFirstChild("Head")
    if not head then return end

    local old = head:FindFirstChild("RiserEspTag")
    if old then old:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserEspTag"
    bb.Size = UDim2.new(0, 150, 0, 26)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.0, 0)
    bb.MaxDistance = 0  -- 0 = unlimited
    bb.Parent = head

    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    f.BackgroundTransparency = 0.35
    f.BorderSizePixel = 0
    f.Parent = bb

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = f

    local s = Instance.new("UIStroke")
    s.Thickness = 1
    s.Color = CurrentThemeColor
    s.Transparency = 0.2
    s.Parent = f

    local lbl = Instance.new("TextLabel")
    lbl.Name = "EspLabel"
    lbl.Size = UDim2.new(1, -8, 1, 0)
    lbl.Position = UDim2.new(0, 4, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = buildEspText(plr)
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.TextStrokeTransparency = 0.3
    lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = f

    ESP_TAGS[plr] = bb
end

local function removeEspTag(plr)
    local bb = ESP_TAGS[plr]
    if bb and bb.Parent then bb:Destroy() end
    ESP_TAGS[plr] = nil
    if plr and plr.Character then
        local head = plr.Character:FindFirstChild("Head")
        if head then
            local leftover = head:FindFirstChild("RiserEspTag")
            if leftover then leftover:Destroy() end
        end
    end
end

local function refreshAllEsp()
    for _, plr in ipairs(Players:GetPlayers()) do
        if ESP_ACTIVE then
            createEspTag(plr)
        else
            removeEspTag(plr)
        end
    end
end

local function hookPlayer(plr)
    if plr == LocalPlayer then return end

    local function onChar(char)
        local head = char:WaitForChild("Head", 10)
        if head and ESP_ACTIVE then
            task.wait(0.2)
            createEspTag(plr)
        end
    end

    if plr.Character then onChar(plr.Character) end
    table.insert(ESP_CONNECTIONS, plr.CharacterAdded:Connect(onChar))
end

-- ============================================
-- OVERHEAD BUBBLE HELPERS
-- ============================================
local function findPlayerByDisplayName(displayName, senderUserId)
    -- Priority 1: match UserId (most accurate)
    if senderUserId and senderUserId > 0 then
        local plr = Players:GetPlayerByUserId(senderUserId)
        if plr then return plr end
    end
    -- Priority 2: match display name / username
    if not displayName or displayName == "" then return nil end
    for _, plr in ipairs(Players:GetPlayers()) do
        local dn = plr.DisplayName or plr.Name
        local un = plr.Name
        if dn == displayName or un == displayName then
            return plr
        end
    end
    return nil
end

local function createOverheadBubble(displayName, text, senderUserId)
    -- Find sender player (UserId priority, fallback name)
    local targetPlr = findPlayerByDisplayName(displayName, senderUserId)
    if not targetPlr then return end
    if not targetPlr.Character then return end
    local head = targetPlr.Character:FindFirstChild("Head")
    if not head then return end

    -- Remove old bubble on that player's head
    if head:FindFirstChild("RiserOverhead") then
        head.RiserOverhead:Destroy()
    end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserOverhead"
    bb.Size = UDim2.new(0, 180, 0, 50)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.MaxDistance = 0  -- unlimited
    bb.Parent = head

    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundColor3 = DarkBG
    f.BackgroundTransparency = 0.1
    f.Parent = bb

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = f

    local s = Instance.new("UIStroke")
    s.Thickness = 1.5
    s.Color = CurrentThemeColor
    s.Parent = f

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -10, 0, 18)
    nameLbl.Position = UDim2.new(0, 5, 0, 3)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = displayName
    nameLbl.TextColor3 = CurrentThemeColor
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 10
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.Parent = f

    local msgLbl = Instance.new("TextLabel")
    msgLbl.Size = UDim2.new(1, -10, 0, 24)
    msgLbl.Position = UDim2.new(0, 5, 0, 20)
    msgLbl.BackgroundTransparency = 1
    msgLbl.Text = isImageText(text) and "[Sticker]" or text
    msgLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    msgLbl.Font = Enum.Font.Gotham
    msgLbl.TextSize = 10
    msgLbl.TextWrapped = true
    msgLbl.TextXAlignment = Enum.TextXAlignment.Left
    msgLbl.Parent = f

    task.delay(5, function()
        if bb and bb.Parent then bb:Destroy() end
    end)
end

-- ============================================
-- SPLASH
-- ============================================
local SplashGui = Instance.new("ScreenGui")
SplashGui.Name = "RiserSplash"
SplashGui.Parent = TargetGui
SplashGui.IgnoreGuiInset = true
SplashGui.ResetOnSpawn = false
SplashGui.DisplayOrder = 999

local SplashOverlay = Instance.new("Frame")
SplashOverlay.Size = UDim2.new(1, 0, 1, 0)
SplashOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashOverlay.BackgroundTransparency = 0.4
SplashOverlay.BorderSizePixel = 0
SplashOverlay.Parent = SplashGui

local SplashFrame = Instance.new("Frame")
SplashFrame.Size = UDim2.new(0, 420, 0, 210)
SplashFrame.Position = UDim2.new(0.5, -210, 0.5, -105)
SplashFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashFrame.BackgroundTransparency = 0.4
SplashFrame.BorderSizePixel = 0
SplashFrame.Parent = SplashGui

local SplashCorner = Instance.new("UICorner")
SplashCorner.CornerRadius = UDim.new(0, 10)
SplashCorner.Parent = SplashFrame

local SplashStrokeOuter = Instance.new("UIStroke")
SplashStrokeOuter.Thickness = 2
SplashStrokeOuter.Color = Color3.fromRGB(255, 255, 255)
SplashStrokeOuter.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SplashStrokeOuter.Parent = SplashFrame

local SplashStrokeInner = Instance.new("UIStroke")
SplashStrokeInner.Thickness = 1
SplashStrokeInner.Color = Color3.fromRGB(255, 255, 255)
SplashStrokeInner.Transparency = 0.4
SplashStrokeInner.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SplashStrokeInner.Parent = SplashFrame

local SplashText = Instance.new("TextLabel")
SplashText.Size = UDim2.new(1, -30, 0, 50)
SplashText.Position = UDim2.new(0, 15, 0, 25)
SplashText.BackgroundTransparency = 1
SplashText.Text = "RISER CHAT"
SplashText.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashText.Font = Enum.Font.GothamBlack
SplashText.TextSize = 32
SplashText.TextStrokeTransparency = 0
SplashText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashText.Parent = SplashFrame

local SplashSub = Instance.new("TextLabel")
SplashSub.Size = UDim2.new(1, -30, 0, 22)
SplashSub.Position = UDim2.new(0, 15, 0, 78)
SplashSub.BackgroundTransparency = 1
SplashSub.Text = "VERSION v8.4 + IDENTITY SELECTOR"
SplashSub.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashSub.Font = Enum.Font.GothamBold
SplashSub.TextSize = 14
SplashSub.TextStrokeTransparency = 0
SplashSub.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashSub.Parent = SplashFrame

local SplashBy = Instance.new("TextLabel")
SplashBy.Size = UDim2.new(1, -30, 0, 18)
SplashBy.Position = UDim2.new(0, 15, 0, 102)
SplashBy.BackgroundTransparency = 1
SplashBy.Text = "By soq_lnx"
SplashBy.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashBy.Font = Enum.Font.GothamMedium
SplashBy.TextSize = 12
SplashBy.TextStrokeTransparency = 0.3
SplashBy.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashBy.Parent = SplashFrame

local SplashFor = Instance.new("TextLabel")
SplashFor.Size = UDim2.new(1, -30, 0, 18)
SplashFor.Position = UDim2.new(0, 15, 0, 122)
SplashFor.BackgroundTransparency = 1
SplashFor.Text = "Developed for Clara"
SplashFor.TextColor3 = Color3.fromRGB(255, 180, 220)
SplashFor.Font = Enum.Font.GothamMedium
SplashFor.TextSize = 11
SplashFor.TextStrokeTransparency = 0.3
SplashFor.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
SplashFor.Parent = SplashFrame

local SplashOk = Instance.new("TextButton")
SplashOk.Size = UDim2.new(0, 90, 0, 32)
SplashOk.Position = UDim2.new(0.5, -45, 1, -45)
SplashOk.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SplashOk.BackgroundTransparency = 0.3
SplashOk.TextColor3 = Color3.fromRGB(255, 255, 255)
SplashOk.Text = "OK"
SplashOk.TextSize = 14
SplashOk.Font = Enum.Font.GothamBold
SplashOk.Parent = SplashFrame

local SpCorner = Instance.new("UICorner")
SpCorner.CornerRadius = UDim.new(0, 8)
SpCorner.Parent = SplashOk

local SpStrokeOuter = Instance.new("UIStroke")
SpStrokeOuter.Thickness = 2
SpStrokeOuter.Color = Color3.fromRGB(255, 255, 255)
SpStrokeOuter.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SpStrokeOuter.Parent = SplashOk

local SpStrokeInner = Instance.new("UIStroke")
SpStrokeInner.Thickness = 1
SpStrokeInner.Color = Color3.fromRGB(255, 255, 255)
SpStrokeInner.Transparency = 0.4
SpStrokeInner.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SpStrokeInner.Parent = SplashOk

-- ============================================
-- MAIN UI
-- ============================================
if TargetGui:FindFirstChild("RiserChat") then TargetGui.RiserChat:Destroy() end
if TargetGui:FindFirstChild("RiserChat_Notifs") then TargetGui.RiserChat_Notifs:Destroy() end
if TargetGui:FindFirstChild("RiserChat_ActionMenu") then TargetGui.RiserChat_ActionMenu:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RiserChat"
ScreenGui.Parent = TargetGui
ScreenGui.ResetOnSpawn = false
ScreenGui.Enabled = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 50
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local NotifGui = Instance.new("ScreenGui")
NotifGui.Name = "RiserChat_Notifs"
NotifGui.Parent = TargetGui
NotifGui.ResetOnSpawn = false
NotifGui.IgnoreGuiInset = true
NotifGui.DisplayOrder = 60

-- ============================================
-- TOGGLE (eye icon)
-- ============================================
local VerticalToggle = Instance.new("Frame")
VerticalToggle.Size = UDim2.new(0, 30, 0, 30)
VerticalToggle.Position = UDim2.new(0, 10, 0.4, -27)
VerticalToggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
VerticalToggle.BackgroundTransparency = 0.4
VerticalToggle.BorderSizePixel = 0
VerticalToggle.Parent = ScreenGui

local VTCorner = Instance.new("UICorner")
VTCorner.CornerRadius = UDim.new(0, 12)
VTCorner.Parent = VerticalToggle

local VTStroke = Instance.new("UIStroke")
VTStroke.Thickness = 1.5
VTStroke.Color = Color3.fromRGB(80, 80, 90)
VTStroke.Parent = VerticalToggle

local TopIcon = Instance.new("ImageButton")
TopIcon.Size = UDim2.new(0, 32, 0, 32)
TopIcon.Position = UDim2.new(0.5, -16, 0.5, -16)
TopIcon.BackgroundTransparency = 1
TopIcon.Image = "rbxassetid://6031763426"
TopIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
TopIcon.Parent = VerticalToggle

-- ============================================
-- MAIN FRAME
-- ============================================
local MainFrame = Instance.new("CanvasGroup")
MainFrame.Size = MAIN_SIZE
MainFrame.BackgroundColor3 = DarkBG
MainFrame.GroupTransparency = 0
MainFrame.BorderSizePixel = 0
MainFrame.AnchorPoint = Vector2.new(0, 0)
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 16)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 2
MainStroke.Color = CurrentThemeColor
MainStroke.Parent = MainFrame

-- ============================================
-- VIEWPORT + CENTER HELPERS
-- ============================================
local function getViewport()
    local cam = workspace.CurrentCamera
    if cam then
        return cam.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function clampPositionForSize(posX, posY, width, height)
    local vp = getViewport()
    local maxX = math.max(0, vp.X - width)
    local maxY = math.max(0, vp.Y - height)
    return math.clamp(posX, 0, maxX), math.clamp(posY, 0, maxY)
end

local function centerOnScreen(sizeUDim)
    local vp = getViewport()
    local w = sizeUDim.X.Offset
    local h = sizeUDim.Y.Offset
    local x = (vp.X - w) / 2
    local y = (vp.Y - h) / 2
    x, y = clampPositionForSize(x, y, w, h)
    MainFrame.Position = UDim2.new(0, x, 0, y)
end

local function clampFrameToScreen(frame)
    local vp = getViewport()
    local w = frame.AbsoluteSize.X
    local h = frame.AbsoluteSize.Y
    if w <= 0 or h <= 0 then return end
    local pos = frame.Position
    local x, y = clampPositionForSize(pos.X.Offset, pos.Y.Offset, w, h)
    if x ~= pos.X.Offset or y ~= pos.Y.Offset then
        frame.Position = UDim2.new(0, x, 0, y)
    end
end

-- Drag logic
local dragging, dragInput, dragStart, startPos
MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                clampFrameToScreen(MainFrame)
            end
        end)
    end
end)
MainFrame.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        local rawX = startPos.X.Offset + delta.X
        local rawY = startPos.Y.Offset + delta.Y
        local w = MainFrame.AbsoluteSize.X
        local h = MainFrame.AbsoluteSize.Y
        local x, y = clampPositionForSize(rawX, rawY, w, h)
        MainFrame.Position = UDim2.new(0, x, 0, y)
    end
end)

local function toggleMenu()
    if not IsFullyLoaded then return end
    uiToggled = not uiToggled
    local sfx = Instance.new("Sound")
    sfx.SoundId = TOGGLE_SOUND_ID
    sfx.Volume = 0.8
    sfx.Parent = MainFrame
    sfx:Play()
    Debris:AddItem(sfx, 2)
    if uiToggled then
        MainFrame.Visible = true
        TweenService:Create(MainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
    else
        local fadeTween = TweenService:Create(MainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
        fadeTween:Play()
        fadeTween.Completed:Connect(function()
            if not uiToggled then MainFrame.Visible = false end
        end)
    end
end

TopIcon.Activated:Connect(toggleMenu)

UserInputService.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.X then toggleMenu() end
end)

if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        if MainFrame and MainFrame.Parent and IsFullyLoaded then
            task.delay(0.05, function()
                local currentSize = UDim2.new(0, MainFrame.AbsoluteSize.X, 0, MainFrame.AbsoluteSize.Y)
                centerOnScreen(currentSize)
            end)
        end
    end)
end

-- ============================================
-- HEADER
-- ============================================
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 45)
Header.BackgroundTransparency = 1
Header.ZIndex = 3
Header.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.25, 0, 1, 0)
Title.Position = UDim2.new(0, 8, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "RISER CHAT"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 13
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = Header

local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(0, 300, 0, 30)
TabContainer.Position = UDim2.new(1, -310, 0, 7)
TabContainer.BackgroundColor3 = SecondaryBG
TabContainer.ZIndex = 3
TabContainer.Parent = Header

local TCInfo = Instance.new("UICorner")
TCInfo.CornerRadius = UDim.new(0, 8)
TCInfo.Parent = TabContainer

local ChatTabBtn = Instance.new("TextButton")
ChatTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
ChatTabBtn.BackgroundTransparency = 1
ChatTabBtn.Text = "CHAT"
ChatTabBtn.TextColor3 = CurrentThemeColor
ChatTabBtn.Font = Enum.Font.GothamBold
ChatTabBtn.TextSize = 10
ChatTabBtn.ZIndex = 50
ChatTabBtn.Parent = TabContainer

local ServersTabBtn = Instance.new("TextButton")
ServersTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
ServersTabBtn.Position = UDim2.new(1/4, 0, 0, 0)
ServersTabBtn.BackgroundTransparency = 1
ServersTabBtn.Text = "SERVERS"
ServersTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
ServersTabBtn.Font = Enum.Font.GothamBold
ServersTabBtn.TextSize = 10
ServersTabBtn.ZIndex = 50
ServersTabBtn.Parent = TabContainer

local SettingsTabBtn = Instance.new("TextButton")
SettingsTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
SettingsTabBtn.Position = UDim2.new(2/4, 0, 0, 0)
SettingsTabBtn.BackgroundTransparency = 1
SettingsTabBtn.Text = "SETTINGS"
SettingsTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
SettingsTabBtn.Font = Enum.Font.GothamBold
SettingsTabBtn.TextSize = 10
SettingsTabBtn.ZIndex = 50
SettingsTabBtn.Parent = TabContainer

local AboutTabBtn = Instance.new("TextButton")
AboutTabBtn.Size = UDim2.new(1/4, 0, 1, 0)
AboutTabBtn.Position = UDim2.new(3/4, 0, 0, 0)
AboutTabBtn.BackgroundTransparency = 1
AboutTabBtn.Text = "ABOUT"
AboutTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
AboutTabBtn.Font = Enum.Font.GothamBold
AboutTabBtn.TextSize = 10
AboutTabBtn.ZIndex = 50
AboutTabBtn.Parent = TabContainer

-- ============================================
-- CHAT TAB
-- ============================================
local ChatContentFrame = Instance.new("Frame", MainFrame)
ChatContentFrame.Size = UDim2.new(1, 0, 1, -45)
ChatContentFrame.Position = UDim2.new(0, 0, 0, 45)
ChatContentFrame.BackgroundTransparency = 1

local ChatDisplay = Instance.new("ScrollingFrame")
ChatDisplay.Size = UDim2.new(1, -30, 1, -110)
ChatDisplay.Position = UDim2.new(0, 15, 0, 5)
ChatDisplay.BackgroundTransparency = 1
ChatDisplay.CanvasSize = UDim2.new(0, 0, 0, 0)
ChatDisplay.ScrollBarThickness = 2
ChatDisplay.ZIndex = 2
ChatDisplay.Parent = ChatContentFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 8)
UIListLayout.Parent = ChatDisplay

-- STICKER PANEL
local StickerPanel = Instance.new("Frame")
StickerPanel.Size = UDim2.new(1, -30, 0, 180)
StickerPanel.Position = UDim2.new(0, 15, 1, 10)
StickerPanel.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
StickerPanel.Visible = false
StickerPanel.ClipsDescendants = true
StickerPanel.ZIndex = 10
StickerPanel.Parent = ChatContentFrame

local SPCorn = Instance.new("UICorner")
SPCorn.CornerRadius = UDim.new(0, 10)
SPCorn.Parent = StickerPanel

local SPStroke = Instance.new("UIStroke")
SPStroke.Thickness = 1.5
SPStroke.Color = CurrentThemeColor
SPStroke.Parent = StickerPanel

local PanelHeaderTitle = Instance.new("TextLabel")
PanelHeaderTitle.Size = UDim2.new(1, 0, 0, 28)
PanelHeaderTitle.BackgroundTransparency = 1
PanelHeaderTitle.Text = "STICKERS"
PanelHeaderTitle.Font = Enum.Font.GothamBold
PanelHeaderTitle.TextColor3 = Color3.fromRGB(180, 180, 190)
PanelHeaderTitle.TextSize = 11
PanelHeaderTitle.ZIndex = 11
PanelHeaderTitle.Parent = StickerPanel

local StickerScroller = Instance.new("ScrollingFrame")
StickerScroller.Size = UDim2.new(1, -10, 1, -32)
StickerScroller.Position = UDim2.new(0, 5, 0, 28)
StickerScroller.BackgroundTransparency = 1
StickerScroller.CanvasSize = UDim2.new(0, 0, 0, 0)
StickerScroller.ScrollBarThickness = 4
StickerScroller.ZIndex = 11
StickerScroller.Parent = StickerPanel

local StickerLayout = Instance.new("UIGridLayout")
StickerLayout.CellSize = UDim2.new(0, 85, 0, 85)
StickerLayout.CellPadding = UDim2.new(0, 15, 0, 15)
StickerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
StickerLayout.Parent = StickerScroller

local StickerIDs = {
    "rbxthumb://type=Asset&id=126155452969559&w=420&h=420",
    "rbxthumb://type=Asset&id=76528918733148&w=420&h=420",
    "rbxthumb://type=Asset&id=139746534721570&w=420&h=420",
    "rbxthumb://type=Asset&id=107882158860216&w=420&h=420",
    "rbxthumb://type=Asset&id=99467189295335&w=420&h=420",
    "rbxthumb://type=Asset&id=114738142020573&w=420&h=420",
    "rbxthumb://type=Asset&id=100644268219896&w=420&h=420",
    "rbxthumb://type=Asset&id=82732486060449&w=420&h=420",
    "rbxthumb://type=Asset&id=84345768144066&w=420&h=420",
    "rbxthumb://type=Asset&id=85611228914039&w=420&h=420",
    "rbxthumb://type=Asset&id=126857592936719&w=420&h=420",
    "rbxthumb://type=Asset&id=106945724992072&w=420&h=420",
    "rbxthumb://type=Asset&id=102454731178873&w=420&h=420",
}

local sendMessage

for _, stickerID in ipairs(StickerIDs) do
    local StkBtn = Instance.new("ImageButton")
    StkBtn.Image = stickerID
    StkBtn.BackgroundColor3 = SecondaryBG
    StkBtn.ImageColor3 = Color3.fromRGB(255, 255, 255)
    StkBtn.ScaleType = Enum.ScaleType.Fit
    StkBtn.ZIndex = 50
    StkBtn.Parent = StickerLayout.Parent
    local SBCorn = Instance.new("UICorner")
    SBCorn.CornerRadius = UDim.new(0, 6)
    SBCorn.Parent = StkBtn
    StkBtn.Activated:Connect(function()
        StickerPanel.Visible = false
        StickerPanel.Position = UDim2.new(0, 15, 1, 10)
        if sendMessage then sendMessage(stickerID) end
    end)
end

task.delay(0.1, function()
    StickerScroller.CanvasSize = UDim2.new(0, 0, 0, StickerLayout.AbsoluteContentSize.Y + 15)
end)

-- INPUT BAR
local InputBar = Instance.new("Frame")
InputBar.Size = UDim2.new(1, -30, 0, 42)
InputBar.Position = UDim2.new(0, 15, 1, -52)
InputBar.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
InputBar.ZIndex = 20
InputBar.Active = true
InputBar.Parent = ChatContentFrame

local InputCorner = Instance.new("UICorner")
InputCorner.CornerRadius = UDim.new(0, 20)
InputCorner.Parent = InputBar

local InputStroke = Instance.new("UIStroke")
InputStroke.Thickness = 1.5
InputStroke.Color = CurrentThemeColor
InputStroke.Parent = InputBar

local ImageMenuBtn = Instance.new("TextButton")
ImageMenuBtn.Size = UDim2.new(0, 32, 0, 32)
ImageMenuBtn.Position = UDim2.new(0, 6, 0, 5)
ImageMenuBtn.BackgroundTransparency = 1
ImageMenuBtn.Text = "📁"
ImageMenuBtn.TextSize = 16
ImageMenuBtn.ZIndex = 50
ImageMenuBtn.Parent = InputBar

local TextBox = Instance.new("TextBox")
TextBox.Size = UDim2.new(1, -110, 1, 0)
TextBox.Position = UDim2.new(0, 45, 0, 0)
TextBox.BackgroundTransparency = 1
TextBox.PlaceholderText = "Type a message... (/help)"
TextBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
TextBox.Text = ""
TextBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TextBox.Font = Enum.Font.Gotham
TextBox.TextSize = 13
TextBox.TextXAlignment = Enum.TextXAlignment.Left
TextBox.ZIndex = 21
TextBox.Active = true
TextBox.Selectable = true
TextBox.ClearTextOnFocus = false
TextBox.Parent = InputBar

local SendBtn = Instance.new("TextButton")
SendBtn.Size = UDim2.new(0, 32, 0, 32)
SendBtn.Position = UDim2.new(1, -38, 0, 5)
SendBtn.BackgroundColor3 = CurrentThemeColor
SendBtn.Text = "↑"
SendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SendBtn.Font = Enum.Font.GothamBold
SendBtn.TextSize = 16
SendBtn.ZIndex = 50
SendBtn.Parent = InputBar

local SendCorner = Instance.new("UICorner")
SendCorner.CornerRadius = UDim.new(1, 0)
SendCorner.Parent = SendBtn

local StickerOpened = false
ImageMenuBtn.Activated:Connect(function()
    if not StickerOpened then
        StickerOpened = true
        StickerPanel.Visible = true
        StickerPanel.Position = UDim2.new(0, 15, 1, 10)
        TweenService:Create(StickerPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 15, 1, -238)
        }):Play()
    else
        StickerOpened = false
        local closeTween = TweenService:Create(StickerPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Position = UDim2.new(0, 15, 1, 10)
        })
        closeTween:Play()
        closeTween.Completed:Connect(function()
            if not StickerOpened then StickerPanel.Visible = false end
        end)
    end
end)

-- ============================================
-- SERVERS TAB
-- ============================================
local ServersContentFrame = Instance.new("Frame", MainFrame)
ServersContentFrame.Size = UDim2.new(1, 0, 1, -45)
ServersContentFrame.Position = UDim2.new(0, 0, 0, 45)
ServersContentFrame.BackgroundTransparency = 1
ServersContentFrame.Visible = false

local SrvHeader = Instance.new("TextLabel")
SrvHeader.Size = UDim2.new(1, -160, 0, 22)
SrvHeader.Position = UDim2.new(0, 15, 0, 8)
SrvHeader.BackgroundTransparency = 1
SrvHeader.Text = "ACTIVE SERVERS — click REFRESH to load"
SrvHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
SrvHeader.Font = Enum.Font.GothamBold
SrvHeader.TextSize = 11
SrvHeader.TextXAlignment = Enum.TextXAlignment.Left
SrvHeader.Parent = ServersContentFrame

local RefreshBtn = Instance.new("TextButton")
RefreshBtn.Size = UDim2.new(0, 130, 0, 22)
RefreshBtn.Position = UDim2.new(1, -145, 0, 8)
RefreshBtn.BackgroundColor3 = SecondaryBG
RefreshBtn.Text = "REFRESH"
RefreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RefreshBtn.Font = Enum.Font.GothamBold
RefreshBtn.TextSize = 10
RefreshBtn.Parent = ServersContentFrame

local RfCorner = Instance.new("UICorner")
RfCorner.CornerRadius = UDim.new(0, 6)
RfCorner.Parent = RefreshBtn

local RfStroke = Instance.new("UIStroke")
RfStroke.Thickness = 1
RfStroke.Color = CurrentThemeColor
RfStroke.Transparency = 0.4
RfStroke.Parent = RefreshBtn

local SrvScroller = Instance.new("ScrollingFrame")
SrvScroller.Size = UDim2.new(1, -30, 1, -75)
SrvScroller.Position = UDim2.new(0, 15, 0, 38)
SrvScroller.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
SrvScroller.BorderSizePixel = 0
SrvScroller.CanvasSize = UDim2.new(0, 0, 0, 0)
SrvScroller.ScrollBarThickness = 3
SrvScroller.Parent = ServersContentFrame

local SrvScrollerCorner = Instance.new("UICorner")
SrvScrollerCorner.CornerRadius = UDim.new(0, 8)
SrvScrollerCorner.Parent = SrvScroller

local SrvStroke = Instance.new("UIStroke")
SrvStroke.Thickness = 1.5
SrvStroke.Color = CurrentThemeColor
SrvStroke.Parent = SrvScroller

local SrvLayout = Instance.new("UIListLayout")
SrvLayout.SortOrder = Enum.SortOrder.LayoutOrder
SrvLayout.Padding = UDim.new(0, 4)
SrvLayout.Parent = SrvScroller

local SrvPadding = Instance.new("UIPadding")
SrvPadding.PaddingTop = UDim.new(0, 6)
SrvPadding.PaddingBottom = UDim.new(0, 6)
SrvPadding.PaddingLeft = UDim.new(0, 6)
SrvPadding.PaddingRight = UDim.new(0, 6)
SrvPadding.Parent = SrvScroller

local SrvStatus = Instance.new("TextLabel")
SrvStatus.Size = UDim2.new(1, -30, 0, 16)
SrvStatus.Position = UDim2.new(0, 15, 1, -20)
SrvStatus.BackgroundTransparency = 1
SrvStatus.Text = "Click REFRESH to load server list"
SrvStatus.TextColor3 = Color3.fromRGB(150, 150, 160)
SrvStatus.Font = Enum.Font.Gotham
SrvStatus.TextSize = 10
SrvStatus.TextXAlignment = Enum.TextXAlignment.Left
SrvStatus.Parent = ServersContentFrame

-- ============================================
-- CONFIRM JOIN DIALOG
-- ============================================
local ConfirmOverlay = Instance.new("Frame")
ConfirmOverlay.Size = UDim2.new(1, 0, 1, 0)
ConfirmOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
ConfirmOverlay.BackgroundTransparency = 0.5
ConfirmOverlay.BorderSizePixel = 0
ConfirmOverlay.Visible = false
ConfirmOverlay.ZIndex = 200
ConfirmOverlay.Parent = MainFrame

local ConfirmBox = Instance.new("Frame")
ConfirmBox.Size = UDim2.new(0, 340, 0, 160)
ConfirmBox.Position = UDim2.new(0.5, -170, 0.5, -80)
ConfirmBox.BackgroundColor3 = DarkBG
ConfirmBox.BorderSizePixel = 0
ConfirmBox.ZIndex = 201
ConfirmBox.Parent = ConfirmOverlay

local CB_Corner = Instance.new("UICorner")
CB_Corner.CornerRadius = UDim.new(0, 12)
CB_Corner.Parent = ConfirmBox

local CB_Stroke = Instance.new("UIStroke")
CB_Stroke.Thickness = 2
CB_Stroke.Color = CurrentThemeColor
CB_Stroke.Parent = ConfirmBox

local CB_Title = Instance.new("TextLabel")
CB_Title.Size = UDim2.new(1, -30, 0, 22)
CB_Title.Position = UDim2.new(0, 15, 0, 15)
CB_Title.BackgroundTransparency = 1
CB_Title.Text = "CONFIRM JOIN SERVER"
CB_Title.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_Title.Font = Enum.Font.GothamBold
CB_Title.TextSize = 13
CB_Title.TextXAlignment = Enum.TextXAlignment.Left
CB_Title.ZIndex = 202
CB_Title.Parent = ConfirmBox

local CB_JobId = Instance.new("TextLabel")
CB_JobId.Size = UDim2.new(1, -30, 0, 16)
CB_JobId.Position = UDim2.new(0, 15, 0, 40)
CB_JobId.BackgroundTransparency = 1
CB_JobId.Text = "Job ID: ..."
CB_JobId.TextColor3 = CurrentThemeColor
CB_JobId.Font = Enum.Font.Code
CB_JobId.TextSize = 10
CB_JobId.TextXAlignment = Enum.TextXAlignment.Left
CB_JobId.ZIndex = 202
CB_JobId.Parent = ConfirmBox

local CB_Info = Instance.new("TextLabel")
CB_Info.Size = UDim2.new(1, -30, 0, 16)
CB_Info.Position = UDim2.new(0, 15, 0, 58)
CB_Info.BackgroundTransparency = 1
CB_Info.Text = ""
CB_Info.TextColor3 = Color3.fromRGB(200, 200, 210)
CB_Info.Font = Enum.Font.Gotham
CB_Info.TextSize = 10
CB_Info.TextWrapped = true
CB_Info.TextXAlignment = Enum.TextXAlignment.Left
CB_Info.ZIndex = 202
CB_Info.Parent = ConfirmBox

local CB_OnlineList = Instance.new("TextLabel")
CB_OnlineList.Size = UDim2.new(1, -30, 0, 16)
CB_OnlineList.Position = UDim2.new(0, 15, 0, 76)
CB_OnlineList.BackgroundTransparency = 1
CB_OnlineList.Text = ""
CB_OnlineList.TextColor3 = Color3.fromRGB(140, 180, 220)
CB_OnlineList.Font = Enum.Font.Gotham
CB_OnlineList.TextSize = 9
CB_OnlineList.TextWrapped = true
CB_OnlineList.TextXAlignment = Enum.TextXAlignment.Left
CB_OnlineList.ZIndex = 202
CB_OnlineList.Parent = ConfirmBox

local CB_AddFriend = Instance.new("TextButton")
CB_AddFriend.Size = UDim2.new(0, 140, 0, 28)
CB_AddFriend.Position = UDim2.new(0, 15, 1, -78)
CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
CB_AddFriend.Text = "+ ADD FRIEND"
CB_AddFriend.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_AddFriend.Font = Enum.Font.GothamBold
CB_AddFriend.TextSize = 10
CB_AddFriend.ZIndex = 202
CB_AddFriend.Parent = ConfirmBox
CB_AddFriend.Visible = false

local CBF_Corner = Instance.new("UICorner")
CBF_Corner.CornerRadius = UDim.new(0, 6)
CBF_Corner.Parent = CB_AddFriend

local CBF_Stroke = Instance.new("UIStroke")
CBF_Stroke.Thickness = 1
CBF_Stroke.Color = Color3.fromRGB(100, 220, 140)
CBF_Stroke.Parent = CB_AddFriend

local CB_Yes = Instance.new("TextButton")
CB_Yes.Size = UDim2.new(0, 140, 0, 32)
CB_Yes.Position = UDim2.new(0, 15, 1, -47)
CB_Yes.BackgroundColor3 = CurrentThemeColor
CB_Yes.Text = "JOIN NOW"
CB_Yes.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_Yes.Font = Enum.Font.GothamBold
CB_Yes.TextSize = 11
CB_Yes.ZIndex = 202
CB_Yes.Parent = ConfirmBox

local CBY_Corner = Instance.new("UICorner")
CBY_Corner.CornerRadius = UDim.new(0, 8)
CBY_Corner.Parent = CB_Yes

local CB_No = Instance.new("TextButton")
CB_No.Size = UDim2.new(0, 140, 0, 32)
CB_No.Position = UDim2.new(1, -155, 1, -47)
CB_No.BackgroundColor3 = SecondaryBG
CB_No.Text = "CANCEL"
CB_No.TextColor3 = Color3.fromRGB(255, 255, 255)
CB_No.Font = Enum.Font.GothamBold
CB_No.TextSize = 11
CB_No.ZIndex = 202
CB_No.Parent = ConfirmBox

local CBN_Corner = Instance.new("UICorner")
CBN_Corner.CornerRadius = UDim.new(0, 8)
CBN_Corner.Parent = CB_No

local CBN_Stroke = Instance.new("UIStroke")
CBN_Stroke.Thickness = 1
CBN_Stroke.Color = Color3.fromRGB(80, 80, 90)
CBN_Stroke.Parent = CB_No

local pendingJoinJobId = nil
local pendingAddFriendIds = {}

local function showConfirmDialog(jobId, infoText, onlineNames, onlineIds)
    pendingJoinJobId = jobId
    pendingAddFriendIds = onlineIds or {}
    CB_JobId.Text = "Job ID: " .. string.sub(jobId, 1, 20) .. "..."
    CB_Info.Text = infoText or ""
    local namesStr = table.concat(onlineNames or {}, ", ")
    if #namesStr > 60 then namesStr = string.sub(namesStr, 1, 57) .. "..." end
    if namesStr == "" then namesStr = "(no Riser users in this server)" end
    CB_OnlineList.Text = "Users: " .. namesStr
    CB_AddFriend.Visible = (#pendingAddFriendIds > 0)
    ConfirmBox.Size = UDim2.new(0, 300, 0, 170)
    ConfirmBox.Position = UDim2.new(0.5, -150, 0.5, -85)
    CB_Yes.Position = UDim2.new(0, 15, 1, -47)
    CB_No.Position = UDim2.new(1, -155, 1, -47)
    CB_AddFriend.Position = UDim2.new(0, 15, 1, -85)
    ConfirmOverlay.Visible = true
    ConfirmOverlay.BackgroundTransparency = 1
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 340, 0, 200),
        Position = UDim2.new(0.5, -170, 0.5, -100)
    }):Play()
    task.delay(0.26, function()
        CB_Yes.Position = UDim2.new(0, 15, 1, -47)
        CB_No.Position = UDim2.new(1, -155, 1, -47)
        if CB_AddFriend.Visible then
            CB_AddFriend.Position = UDim2.new(0, 15, 1, -85)
        end
    end)
end

local function hideConfirmDialog()
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 300, 0, 170),
        Position = UDim2.new(0.5, -150, 0.5, -85)
    }):Play()
    task.delay(0.22, function()
        ConfirmOverlay.Visible = false
        pendingJoinJobId = nil
        pendingAddFriendIds = {}
        CB_AddFriend.Visible = false
    end)
end

CB_No.Activated:Connect(hideConfirmDialog)

CB_Yes.Activated:Connect(function()
    local jid = pendingJoinJobId
    hideConfirmDialog()
    if not jid then return end
    SrvStatus.Text = "Teleporting to " .. string.sub(jid, 1, 8) .. "..."
    SrvStatus.TextColor3 = CurrentThemeColor
    task.spawn(function()
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, jid, LocalPlayer)
        end)
        if not ok then
            SrvStatus.Text = "Teleport failed: " .. tostring(err)
            SrvStatus.TextColor3 = Color3.fromRGB(255, 80, 80)
        end
    end)
end)

CB_AddFriend.Activated:Connect(function()
    local ids = pendingAddFriendIds
    if #ids == 0 then return end
    CB_AddFriend.Text = "..."
    CB_AddFriend.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
    task.spawn(function()
        local successCount = 0
        for _, id in ipairs(ids) do
            local ok = pcall(function()
                local res = request_func({
                    Url = "https://friends.roblox.com/v1/users/" .. tostring(id) .. "/follow",
                    Method = "POST",
                    Headers = { ["Content-Type"] = "application/json", ["Accept"] = "application/json" },
                    Body = "{}",
                })
                if res and (res.StatusCode == 200 or res.StatusCode == 204) then
                    successCount = successCount + 1
                end
            end)
        end
        if successCount > 0 then
            CB_AddFriend.Text = "Sent (" .. successCount .. ")"
            CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
        else
            CB_AddFriend.Text = "Failed"
            CB_AddFriend.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
        end
        task.delay(2, function()
            if CB_AddFriend and CB_AddFriend.Parent then
                CB_AddFriend.Text = "+ ADD FRIEND"
                CB_AddFriend.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
            end
        end)
    end)
end)

-- ============================================
-- SERVER ITEM
-- ============================================
local function createServerItem(server, index)
    local rawJobId = server.server
    if not rawJobId then return end

    local jobId = string.gsub(rawJobId, "^SecretChat_", "")

    local onlineCount = server.online_count or 0
    local onlineNames = server.online_names or {}
    local onlineIds = server.online_ids or {}

    local lastSender = server.last_sender or "?"
    local lastChat = server.last_chat or ""
    local lastTs = server.last_ts or 0

    local age = os.time() - math.floor(lastTs)
    local isStale = age > SERVER_TIMEOUT_SECONDS

    local Item = Instance.new("TextButton")
    Item.Size = UDim2.new(1, 0, 0, 58)
    Item.BackgroundColor3 = isStale and Color3.fromRGB(35, 25, 25) or Color3.fromRGB(28, 28, 36)
    Item.Text = ""
    Item.AutoButtonColor = false
    Item.LayoutOrder = index
    Item.Parent = SrvScroller

    local Ic = Instance.new("UICorner")
    Ic.CornerRadius = UDim.new(0, 6)
    Ic.Parent = Item

    local IStroke = Instance.new("UIStroke")
    IStroke.Thickness = 1
    IStroke.Color = isStale and Color3.fromRGB(100, 50, 50) or CurrentThemeColor
    IStroke.Transparency = 0.4
    IStroke.Parent = Item

    local JobLbl = Instance.new("TextLabel")
    JobLbl.Size = UDim2.new(1, -100, 0, 16)
    JobLbl.Position = UDim2.new(0, 8, 0, 4)
    JobLbl.BackgroundTransparency = 1
    JobLbl.Text = string.sub(jobId, 1, 22) .. "..."
    JobLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    JobLbl.Font = Enum.Font.Code
    JobLbl.TextSize = 11
    JobLbl.TextXAlignment = Enum.TextXAlignment.Left
    JobLbl.Parent = Item

    local OnlineLbl = Instance.new("TextLabel")
    OnlineLbl.Size = UDim2.new(0, 90, 0, 16)
    OnlineLbl.Position = UDim2.new(1, -98, 0, 4)
    OnlineLbl.BackgroundTransparency = 1
    OnlineLbl.Text = onlineCount .. " online"
    OnlineLbl.TextColor3 = onlineCount > 0 and Color3.fromRGB(180, 220, 180) or Color3.fromRGB(150, 150, 160)
    OnlineLbl.Font = Enum.Font.GothamBold
    OnlineLbl.TextSize = 10
    OnlineLbl.TextXAlignment = Enum.TextXAlignment.Right
    OnlineLbl.Parent = Item

    local PreviewLbl = Instance.new("TextLabel")
    PreviewLbl.Size = UDim2.new(1, -16, 0, 14)
    PreviewLbl.Position = UDim2.new(0, 8, 0, 22)
    PreviewLbl.BackgroundTransparency = 1
    local previewText
    if isImageText(lastChat) then
        previewText = lastSender .. ": [Sticker]"
    else
        previewText = lastSender .. ": " .. stripTags(lastChat)
    end
    if #previewText > 60 then previewText = string.sub(previewText, 1, 57) .. "..." end
    PreviewLbl.Text = previewText
    PreviewLbl.TextColor3 = Color3.fromRGB(200, 200, 210)
    PreviewLbl.Font = Enum.Font.Gotham
    PreviewLbl.TextSize = 10
    PreviewLbl.TextXAlignment = Enum.TextXAlignment.Left
    PreviewLbl.Parent = Item

    local NamesLbl = Instance.new("TextLabel")
    NamesLbl.Size = UDim2.new(1, -90, 0, 14)
    NamesLbl.Position = UDim2.new(0, 8, 0, 38)
    NamesLbl.BackgroundTransparency = 1
    local namesStr = table.concat(onlineNames, ", ")
    if #namesStr > 40 then namesStr = string.sub(namesStr, 1, 37) .. "..." end
    NamesLbl.Text = namesStr ~= "" and ("Users: " .. namesStr) or "Users: (empty)"
    NamesLbl.TextColor3 = Color3.fromRGB(140, 180, 220)
    NamesLbl.Font = Enum.Font.Gotham
    NamesLbl.TextSize = 9
    NamesLbl.TextXAlignment = Enum.TextXAlignment.Left
    NamesLbl.Parent = Item

    local TimeLbl = Instance.new("TextLabel")
    TimeLbl.Size = UDim2.new(0, 80, 0, 14)
    TimeLbl.Position = UDim2.new(1, -88, 0, 38)
    TimeLbl.BackgroundTransparency = 1
    TimeLbl.Text = formatTimestamp(lastTs) .. (isStale and " !" or "")
    TimeLbl.TextColor3 = isStale and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(150, 150, 160)
    TimeLbl.Font = Enum.Font.Gotham
    TimeLbl.TextSize = 9
    TimeLbl.TextXAlignment = Enum.TextXAlignment.Right
    TimeLbl.Parent = Item

    Item.Activated:Connect(function()
        local info = onlineCount .. " online - last " .. formatTimestamp(lastTs)
        if isStale then
            info = info .. "\n(!) Server near timeout (>5 minutes)"
        end
        showConfirmDialog(jobId, info, onlineNames, onlineIds)
    end)
end

-- ============================================
-- LOAD SERVERS
-- ============================================
local isFetching = false
local refreshCooldownActive = false
local cooldownRemaining = 0
local loadingTimer = 0
local loadingTimerThread = nil

local function setRefreshButtonState()
    if refreshCooldownActive then
        RefreshBtn.Text = "WAIT (" .. cooldownRemaining .. "s)"
        RefreshBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
        RfStroke.Color = Color3.fromRGB(80, 80, 90)
    elseif isFetching then
        RefreshBtn.Text = "LOADING (" .. loadingTimer .. "s)"
        RefreshBtn.TextColor3 = Color3.fromRGB(255, 200, 100)
        RfStroke.Color = Color3.fromRGB(255, 200, 100)
    else
        RefreshBtn.Text = "REFRESH"
        RefreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        RfStroke.Color = CurrentThemeColor
    end
end

local function startLoadingTimer()
    loadingTimer = 0
    if loadingTimerThread then
        task.cancel(loadingTimerThread)
    end
    loadingTimerThread = task.spawn(function()
        while isFetching do
            task.wait(1)
            loadingTimer = loadingTimer + 1
            setRefreshButtonState()
            if isFetching then
                SrvStatus.Text = "Fetching server list... (" .. loadingTimer .. "s)"
                SrvStatus.TextColor3 = Color3.fromRGB(255, 200, 100)
            end
        end
    end)
end

local function stopLoadingTimer()
    if loadingTimerThread then
        task.cancel(loadingTimerThread)
        loadingTimerThread = nil
    end
    loadingTimer = 0
end

local function startCooldown()
    refreshCooldownActive = true
    cooldownRemaining = SERVER_COOLDOWN
    setRefreshButtonState()
    task.spawn(function()
        while cooldownRemaining > 0 do
            task.wait(1)
            cooldownRemaining = cooldownRemaining - 1
            setRefreshButtonState()
        end
        refreshCooldownActive = false
        setRefreshButtonState()
    end)
end

local function loadServers()
    if isFetching or refreshCooldownActive then return end
    isFetching = true
    setRefreshButtonState()
    startLoadingTimer()

    for _, child in ipairs(SrvScroller:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    SrvStatus.Text = "Fetching server list... (0s)"
    SrvStatus.TextColor3 = Color3.fromRGB(255, 200, 100)

    task.spawn(function()
        local ok, result = pcall(function()
            local res = request_func({ Url = VERCEL_API, Method = "GET" })
            if not res or res.StatusCode ~= 200 then
                error("HTTP " .. tostring(res and res.StatusCode or "nil"))
            end
            return HttpService:JSONDecode(res.Body)
        end)

        isFetching = false
        stopLoadingTimer()

        if not ok or not result or not result.servers then
            SrvStatus.Text = "Failed to load: " .. tostring(result)
            SrvStatus.TextColor3 = Color3.fromRGB(255, 80, 80)
            setRefreshButtonState()
            return
        end

        local dedupMap = {}
        for _, srv in ipairs(result.servers) do
            local key = srv.server
            if key then
                local existing = dedupMap[key]
                if not existing or (srv.last_ts or 0) > (existing.last_ts or 0) then
                    dedupMap[key] = srv
                end
            end
        end

        local activeServers = {}
        local now = os.time()
        local selfName = "SecretChat_" .. game.JobId
        for key, srv in pairs(dedupMap) do
            local ts = math.floor(srv.last_ts or 0)
            local age = now - ts
            local isSelf = (key == selfName)
            if age <= SERVER_TIMEOUT_SECONDS and not isSelf then
                table.insert(activeServers, srv)
            end
        end

        table.sort(activeServers, function(a, b)
            return (a.last_ts or 0) > (b.last_ts or 0)
        end)

        for i, srv in ipairs(activeServers) do
            createServerItem(srv, i)
        end

        SrvScroller.CanvasSize = UDim2.new(0, 0, 0, SrvLayout.AbsoluteContentSize.Y + 12)

        if #activeServers == 0 then
            SrvStatus.Text = "No active servers (all >5 minutes or empty)"
            SrvStatus.TextColor3 = Color3.fromRGB(255, 180, 80)
        else
            SrvStatus.Text = #activeServers .. " active servers - click to join"
            SrvStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
        end

        setRefreshButtonState()
        startCooldown()
    end)
end

RefreshBtn.Activated:Connect(function()
    if isFetching or refreshCooldownActive then return end
    loadServers()
end)

-- ============================================
-- SETTINGS TAB (with ESP)
-- ============================================
local SettingsContentFrame = Instance.new("Frame", MainFrame)
SettingsContentFrame.Size = UDim2.new(1, 0, 1, -45)
SettingsContentFrame.Position = UDim2.new(0, 0, 0, 45)
SettingsContentFrame.BackgroundTransparency = 1
SettingsContentFrame.Visible = false

local SettingsScroll = Instance.new("ScrollingFrame")
SettingsScroll.Size = UDim2.new(1, -10, 1, -5)
SettingsScroll.Position = UDim2.new(0, 5, 0, 0)
SettingsScroll.BackgroundTransparency = 1
SettingsScroll.CanvasSize = UDim2.new(0, 0, 0, 430)
SettingsScroll.ScrollBarThickness = 3
SettingsScroll.Parent = SettingsContentFrame

local SetTitle = Instance.new("TextLabel")
SetTitle.Size = UDim2.new(1, -30, 0, 25)
SetTitle.Position = UDim2.new(0, 30, 0, 12)
SetTitle.BackgroundTransparency = 1
SetTitle.Text = "SETTINGS"
SetTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTitle.Font = Enum.Font.GothamBold
SetTitle.TextSize = 12
SetTitle.TextXAlignment = Enum.TextXAlignment.Left
SetTitle.Parent = SettingsScroll

local ChatIdentityLbl = Instance.new("TextLabel")
ChatIdentityLbl.Size = UDim2.new(1, -60, 0, 18)
ChatIdentityLbl.Position = UDim2.new(0, 30, 0, 42)
ChatIdentityLbl.BackgroundTransparency = 1
ChatIdentityLbl.Text = "Chat as: " .. ChatAsName
ChatIdentityLbl.TextColor3 = Color3.fromRGB(200, 200, 340)
ChatIdentityLbl.Font = Enum.Font.Gotham
ChatIdentityLbl.TextSize = 11
ChatIdentityLbl.TextXAlignment = Enum.TextXAlignment.Left
ChatIdentityLbl.Parent = SettingsScroll

-- ============================================
-- CHAT IDENTITY SELECTOR
-- ============================================
local DropdownBtn = Instance.new("TextButton")
DropdownBtn.Size = UDim2.new(1, -60, 0, 30)
DropdownBtn.Position = UDim2.new(0, 30, 0, 64)
DropdownBtn.BackgroundColor3 = SecondaryBG
DropdownBtn.Text = "  " .. ChatAsName .. "  ▼"
DropdownBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DropdownBtn.Font = Enum.Font.GothamBold
DropdownBtn.TextSize = 11
DropdownBtn.TextXAlignment = Enum.TextXAlignment.Left
DropdownBtn.ZIndex = 10
DropdownBtn.Parent = SettingsScroll

local DBCorner = Instance.new("UICorner")
DBCorner.CornerRadius = UDim.new(0, 8)
DBCorner.Parent = DropdownBtn

local DBStroke = Instance.new("UIStroke")
DBStroke.Thickness = 1.5
DBStroke.Color = CurrentThemeColor
DBStroke.Parent = DropdownBtn

local DropdownList = Instance.new("ScrollingFrame")
DropdownList.Size = UDim2.new(1, -60, 0, 90)
DropdownList.Position = UDim2.new(0, 30, 0, 98)
DropdownList.BackgroundColor3 = SecondaryBG
DropdownList.BorderSizePixel = 0
DropdownList.Visible = false
DropdownList.ZIndex = 30
DropdownList.CanvasSize = UDim2.new(0, 0, 0, 0)
DropdownList.ScrollBarThickness = 3
DropdownList.Parent = SettingsScroll

local DLCorner = Instance.new("UICorner")
DLCorner.CornerRadius = UDim.new(0, 8)
DLCorner.Parent = DropdownList

local DLStroke = Instance.new("UIStroke")
DLStroke.Thickness = 1.5
DLStroke.Color = CurrentThemeColor
DLStroke.Parent = DropdownList

local DLList = Instance.new("UIListLayout")
DLList.SortOrder = Enum.SortOrder.LayoutOrder
DLList.Padding = UDim.new(0, 2)
DLList.Parent = DropdownList

local function selectChatAs(name, id)
    ChatAsName = name
    ChatAvatarId = id or LocalPlayer.UserId

    DropdownBtn.Text = "  " .. ChatAsName .. "  ▼"
    ChatIdentityLbl.Text = "Chat as: " .. ChatAsName
    DropdownList.Visible = false
end

local function rebuildDropdown()
    for _, child in ipairs(DropdownList:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    refreshPlayerRegistry()

    local selectedStillPresent = false
    for _, entry in ipairs(Registry) do
        if entry.Id == ChatAvatarId then
            selectedStillPresent = true
            break
        end
    end

    if not selectedStillPresent then
        selectChatAs(LocalPlayer.DisplayName or LocalPlayer.Name, LocalPlayer.UserId)
    end

    for _, entry in ipairs(Registry) do
        local Item = Instance.new("TextButton")
        Item.Size = UDim2.new(1, 0, 0, 26)
        Item.BackgroundColor3 = SecondaryBG
        Item.BackgroundTransparency = 1
        Item.Text = "  " .. entry.Name
        Item.TextColor3 = Color3.fromRGB(255, 255, 255)
        Item.Font = Enum.Font.Gotham
        Item.TextSize = 11
        Item.TextXAlignment = Enum.TextXAlignment.Left
        Item.ZIndex = 31
        Item.Parent = DropdownList

        Item.Activated:Connect(function()
            selectChatAs(entry.Name, entry.Id)
        end)
    end

    task.defer(function()
        if DropdownList and DropdownList.Parent then
            DropdownList.CanvasSize = UDim2.new(
                0, 0, 0, DLList.AbsoluteContentSize.Y + 8
            )
        end
    end)
end

rebuildDropdown()

DropdownBtn.Activated:Connect(function()
    DropdownList.Visible = not DropdownList.Visible
    if DropdownList.Visible then
        rebuildDropdown()
    end
end)

Players.PlayerAdded:Connect(function()
    task.wait(0.4)
    if DropdownList and DropdownList.Parent then
        rebuildDropdown()
    end
end)

Players.PlayerRemoving:Connect(function()
    task.wait(0.3)
    if DropdownList and DropdownList.Parent then
        rebuildDropdown()
    end
end)


-- RGB Toggle
local RGBToggleBtn = Instance.new("TextButton")
RGBToggleBtn.Size = UDim2.new(1, -60, 0, 32)
RGBToggleBtn.Position = UDim2.new(0, 30, 0, 205)
RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
RGBToggleBtn.Text = "  RGB NAME & BIO: OFF"
RGBToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RGBToggleBtn.Font = Enum.Font.GothamBold
RGBToggleBtn.TextSize = 11
RGBToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
RGBToggleBtn.Parent = SettingsScroll

local RGBCorner = Instance.new("UICorner")
RGBCorner.CornerRadius = UDim.new(0, 8)
RGBCorner.Parent = RGBToggleBtn

local RGBStroke = Instance.new("UIStroke")
RGBStroke.Thickness = 1.5
RGBStroke.Color = Color3.fromRGB(80, 80, 220)
RGBStroke.Parent = RGBToggleBtn

RGBToggleBtn.Activated:Connect(function()
    if RGB_ACTIVE then
        stopRGBLoop()
        RGBToggleBtn.Text = "  RGB NAME & BIO: OFF"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        RGBStroke.Color = Color3.fromRGB(80, 80, 220)
    else
        startRGBLoop()
        RGBToggleBtn.Text = "  RGB NAME & BIO: ON"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        RGBStroke.Color = CurrentThemeColor
    end
end)

-- ============================================
-- ESP SECTION (inside Settings)
-- ============================================
local ESPDivider = Instance.new("Frame")
ESPDivider.Size = UDim2.new(1, -60, 0, 1)
ESPDivider.Position = UDim2.new(0, 30, 0, 248)
ESPDivider.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
ESPDivider.BorderSizePixel = 0
ESPDivider.Parent = SettingsScroll

local ESPTitle = Instance.new("TextLabel")
ESPTitle.Size = UDim2.new(1, -60, 0, 20)
ESPTitle.Position = UDim2.new(0, 30, 0, 260)
ESPTitle.BackgroundTransparency = 1
ESPTitle.Text = "PLAYER ESP (UNLIMITED)"
ESPTitle.TextColor3 = CurrentThemeColor
ESPTitle.Font = Enum.Font.GothamBold
ESPTitle.TextSize = 11
ESPTitle.TextXAlignment = Enum.TextXAlignment.Left
ESPTitle.Parent = SettingsScroll

-- Toggle ESP (with username always shown)
local ESPToggleBtn = Instance.new("TextButton")
ESPToggleBtn.Size = UDim2.new(1, -60, 0, 32)
ESPToggleBtn.Position = UDim2.new(0, 30, 0, 287)
ESPToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
ESPToggleBtn.Text = "  ESP: ON"
ESPToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ESPToggleBtn.Font = Enum.Font.GothamBold
ESPToggleBtn.TextSize = 11
ESPToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
ESPToggleBtn.Parent = SettingsScroll

local ESPToggleCorner = Instance.new("UICorner")
ESPToggleCorner.CornerRadius = UDim.new(0, 8)
ESPToggleCorner.Parent = ESPToggleBtn

local ESPToggleStroke = Instance.new("UIStroke")
ESPToggleStroke.Thickness = 1.5
ESPToggleStroke.Color = CurrentThemeColor
ESPToggleStroke.Parent = ESPToggleBtn

ESPToggleBtn.Activated:Connect(function()
    ESP_ACTIVE = not ESP_ACTIVE
    ESPToggleBtn.Text = "  ESP: " .. (ESP_ACTIVE and "ON" or "OFF")
    ESPToggleBtn.BackgroundColor3 = ESP_ACTIVE and Color3.fromRGB(20, 45, 35) or Color3.fromRGB(45, 20, 35)
    ESPToggleStroke.Color = ESP_ACTIVE and CurrentThemeColor or Color3.fromRGB(80, 80, 220)
    refreshAllEsp()
end)

-- Player counter
local CountLabel = Instance.new("TextLabel")
CountLabel.Name = "EspCountLabel"
CountLabel.Size = UDim2.new(1, -60, 0, 16)
CountLabel.Position = UDim2.new(0, 30, 0, 326)
CountLabel.BackgroundTransparency = 1
CountLabel.Text = "Tracked: 0 players"
CountLabel.TextColor3 = TEXT_MUTED
CountLabel.Font = Enum.Font.Gotham
CountLabel.TextSize = 10
CountLabel.TextXAlignment = Enum.TextXAlignment.Left
CountLabel.Parent = SettingsScroll

local function updateEspCount()
    local n = 0
    for _ in pairs(ESP_TAGS) do n = n + 1 end
    CountLabel.Text = "Tracked: " .. n .. " players (unlimited)"
end
task.spawn(function()
    while SettingsScroll.Parent do
        updateEspCount()
        task.wait(1)
    end
end)

-- ============================================
-- ABOUT TAB
-- ============================================
local AboutContentFrame = Instance.new("Frame", MainFrame)
AboutContentFrame.Size = UDim2.new(1, 0, 1, -45)
AboutContentFrame.Position = UDim2.new(0, 0, 0, 45)
AboutContentFrame.BackgroundTransparency = 1
AboutContentFrame.Visible = false

local AboutScroll = Instance.new("ScrollingFrame")
AboutScroll.Size = UDim2.new(1, -10, 1, -5)
AboutScroll.Position = UDim2.new(0, 5, 0, 0)
AboutScroll.BackgroundTransparency = 1
AboutScroll.CanvasSize = UDim2.new(0, 0, 0, 600)
AboutScroll.ScrollBarThickness = 3
AboutScroll.Parent = AboutContentFrame

local AboutBox = Instance.new("Frame")
AboutBox.Size = UDim2.new(1, -60, 0, 150)
AboutBox.Position = UDim2.new(0, 30, 0, 10)
AboutBox.BackgroundColor3 = SecondaryBG
AboutBox.BorderSizePixel = 0
AboutBox.Parent = AboutScroll

local AB_Corner = Instance.new("UICorner")
AB_Corner.CornerRadius = UDim.new(0, 12)
AB_Corner.Parent = AboutBox

local AB_Stroke = Instance.new("UIStroke")
AB_Stroke.Thickness = 2
AB_Stroke.Color = CurrentThemeColor
AB_Stroke.Parent = AboutBox

local DevTitle = Instance.new("TextLabel")
DevTitle.Size = UDim2.new(1, -20, 0, 18)
DevTitle.Position = UDim2.new(0, 15, 0, 8)
DevTitle.BackgroundTransparency = 1
DevTitle.Text = "DEVELOPER"
DevTitle.TextColor3 = Color3.fromRGB(150, 150, 160)
DevTitle.Font = Enum.Font.GothamBold
DevTitle.TextSize = 10
DevTitle.TextXAlignment = Enum.TextXAlignment.Left
DevTitle.Parent = AboutBox

local DevName = Instance.new("TextLabel")
DevName.Size = UDim2.new(1, -20, 0, 30)
DevName.Position = UDim2.new(0, 15, 0, 26)
DevName.BackgroundTransparency = 1
DevName.Text = DEV_USERNAME
DevName.TextColor3 = CurrentThemeColor
DevName.Font = Enum.Font.GothamBlack
DevName.TextSize = 22
DevName.TextXAlignment = Enum.TextXAlignment.Left
DevName.Parent = AboutBox

local DevForClara = Instance.new("TextLabel")
DevForClara.Size = UDim2.new(1, -20, 0, 16)
DevForClara.Position = UDim2.new(0, 15, 0, 58)
DevForClara.BackgroundTransparency = 1
DevForClara.Text = "Developed for Clara <3"
DevForClara.TextColor3 = Color3.fromRGB(255, 180, 220)
DevForClara.Font = Enum.Font.GothamMedium
DevForClara.TextSize = 11
DevForClara.TextXAlignment = Enum.TextXAlignment.Left
DevForClara.Parent = AboutBox

local FollowBtn = Instance.new("TextButton")
FollowBtn.Size = UDim2.new(0, 150, 0, 28)
FollowBtn.Position = UDim2.new(0, 15, 0, 80)
FollowBtn.BackgroundColor3 = CurrentThemeColor
FollowBtn.Text = "FOLLOW"
FollowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
FollowBtn.Font = Enum.Font.GothamBold
FollowBtn.TextSize = 11
FollowBtn.Parent = AboutBox

local FB_Corner = Instance.new("UICorner")
FB_Corner.CornerRadius = UDim.new(0, 8)
FB_Corner.Parent = FollowBtn

local FollowStatus = Instance.new("TextLabel")
FollowStatus.Size = UDim2.new(1, -20, 0, 16)
FollowStatus.Position = UDim2.new(0, 15, 0, 113)
FollowStatus.BackgroundTransparency = 1
FollowStatus.Text = ""
FollowStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
FollowStatus.Font = Enum.Font.Gotham
FollowStatus.TextSize = 10
FollowStatus.TextXAlignment = Enum.TextXAlignment.Left
FollowStatus.Parent = AboutBox

FollowBtn.Activated:Connect(function()
    FollowBtn.Text = "..."
    FollowStatus.Text = ""
    task.spawn(function()
        local ok, err = pcall(function()
            if not request_func then error("Executor does not support HTTP") end
            local res = request_func({
                Url = "https://friends.roblox.com/v1/users/" .. tostring(DEV_USERID) .. "/follow",
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                    ["Accept"] = "application/json",
                },
                Body = "{}",
            })
            if not res then error("No response") end
            if res.StatusCode == 200 or res.StatusCode == 204 then
                return true
            else
                error("HTTP " .. tostring(res.StatusCode))
            end
        end)
        if ok then
            FollowBtn.Text = "Followed!"
            FollowBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 80)
            FollowStatus.Text = "Successfully followed " .. DEV_USERNAME
            FollowStatus.TextColor3 = Color3.fromRGB(180, 220, 180)
            task.delay(3, function()
                if FollowBtn and FollowBtn.Parent then
                    FollowBtn.Text = "FOLLOW"
                    FollowBtn.BackgroundColor3 = CurrentThemeColor
                end
            end)
        else
            FollowBtn.Text = "Failed"
            FollowBtn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
            FollowStatus.Text = "Error: " .. tostring(err)
            FollowStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
            task.delay(3, function()
                if FollowBtn and FollowBtn.Parent then
                    FollowBtn.Text = "FOLLOW"
                    FollowBtn.BackgroundColor3 = CurrentThemeColor
                end
            end)
        end
    end)
end)

local TutorialBox = Instance.new("Frame")
TutorialBox.Size = UDim2.new(1, -60, 0, 250)
TutorialBox.Position = UDim2.new(0, 30, 0, 170)
TutorialBox.BackgroundColor3 = SecondaryBG
TutorialBox.BorderSizePixel = 0
TutorialBox.Parent = AboutScroll

local TB_Corner = Instance.new("UICorner")
TB_Corner.CornerRadius = UDim.new(0, 12)
TB_Corner.Parent = TutorialBox

local TB_Stroke = Instance.new("UIStroke")
TB_Stroke.Thickness = 2
TB_Stroke.Color = Color3.fromRGB(100, 200, 255)
TB_Stroke.Parent = TutorialBox

local TutorialTitle = Instance.new("TextLabel")
TutorialTitle.Size = UDim2.new(1, -20, 0, 22)
TutorialTitle.Position = UDim2.new(0, 15, 0, 10)
TutorialTitle.BackgroundTransparency = 1
TutorialTitle.Text = "HOW TO USE"
TutorialTitle.TextColor3 = Color3.fromRGB(100, 200, 255)
TutorialTitle.Font = Enum.Font.GothamBold
TutorialTitle.TextSize = 12
TutorialTitle.TextXAlignment = Enum.TextXAlignment.Left
TutorialTitle.Parent = TutorialBox

local TutorialText = Instance.new("TextLabel")
TutorialText.Size = UDim2.new(1, -20, 0, 210)
TutorialText.Position = UDim2.new(0, 15, 0, 36)
TutorialText.BackgroundTransparency = 1
TutorialText.Text = "CHAT\n"
    .. "• Type a message in the bottom field, press ↑ to send.\n"
    .. "• Click someone's message -> Reply / Copy buttons appear below it.\n"
    .. "• Reply = auto-fills name + first 10 chars of chat.\n"
    .. "• Copy = copies the chat content (without name).\n"
    .. "• Click the message again to hide the buttons.\n"
    .. "• Folder = choose a sticker.\n\n"
    .. "PLAYER ESP\n"
    .. "• ESP = show names above all players' heads.\n"
    .. "• Username is always shown (@username).\n"
    .. "• Unlimited distance (visible from far away).\n\n"
    .. "Using SERVERS Tab\n"
    .. "• Click REFRESH, wait for the loading timer to finish (max ~1 minute).\n"
    .. "• Click a server -> click JOIN NOW to teleport.\n"
    .. "• If you can't join, the server may be Private or Full.\n"
TutorialText.TextColor3 = Color3.fromRGB(230, 230, 240)
TutorialText.Font = Enum.Font.Gotham
TutorialText.TextSize = 10
TutorialText.TextWrapped = true
TutorialText.TextXAlignment = Enum.TextXAlignment.Left
TutorialText.TextYAlignment = Enum.TextYAlignment.Top
TutorialText.Parent = TutorialBox

task.delay(0.2, function()
    AboutScroll.CanvasSize = UDim2.new(0, 0, 0, 450)
end)

-- ============================================
-- NOTIF POPUP
-- ============================================
local sendNotification = function(senderName, text, avatarId)
    if NotifGui:FindFirstChild("CurrentNotif") then
        NotifGui.CurrentNotif:Destroy()
    end

    local NotifGroup = Instance.new("CanvasGroup")
    NotifGroup.Name = "CurrentNotif"
    NotifGroup.Size = UDim2.new(0, 270, 0, 65)
    NotifGroup.Position = UDim2.new(0, -300, 1, -100)
    NotifGroup.BackgroundColor3 = DarkBG
    NotifGroup.GroupTransparency = 1
    NotifGroup.Parent = NotifGui

    local NCorner = Instance.new("UICorner")
    NCorner.CornerRadius = UDim.new(0, 12)
    NCorner.Parent = NotifGroup

    local NStroke = Instance.new("UIStroke")
    NStroke.Thickness = 2
    NStroke.Color = CurrentThemeColor
    NStroke.Parent = NotifGroup

    local NAvatar = Instance.new("ImageLabel")
    NAvatar.Size = UDim2.new(0, 44, 0, 44)
    NAvatar.Position = UDim2.new(0, 12, 0.5, -22)
    NAvatar.BackgroundColor3 = SecondaryBG
    NAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(avatarId or 0) .. "&w=48&h=48"
    NAvatar.Parent = NotifGroup

    local NACorner = Instance.new("UICorner")
    NACorner.CornerRadius = UDim.new(1, 0)
    NACorner.Parent = NAvatar

    local NName = Instance.new("TextLabel")
    NName.Size = UDim2.new(1, -75, 0, 18)
    NName.Position = UDim2.new(0, 65, 0, 12)
    NName.BackgroundTransparency = 1
    NName.Text = senderName or "User"
    NName.TextColor3 = CurrentThemeColor
    NName.Font = Enum.Font.GothamBold
    NName.TextSize = 13
    NName.TextXAlignment = Enum.TextXAlignment.Left
    NName.Parent = NotifGroup

    local NText = Instance.new("TextLabel")
    NText.Size = UDim2.new(1, -75, 0, 25)
    NText.Position = UDim2.new(0, 65, 0, 28)
    NText.BackgroundTransparency = 1
    local preview = text or ""
    if isImageText(preview) then
        preview = "Sent a sticker"
    else
        preview = "Message: " .. preview
    end
    if #preview > 30 then preview = string.sub(preview, 1, 27) .. "..." end
    NText.Text = preview
    NText.TextColor3 = Color3.fromRGB(255, 255, 255)
    NText.Font = Enum.Font.Gotham
    NText.TextSize = 11
    NText.TextXAlignment = Enum.TextXAlignment.Left
    NText.TextWrapped = true
    NText.Parent = NotifGroup

    local Sound = Instance.new("Sound")
    Sound.SoundId = NOTIFICATION_SOUND_ID
    Sound.Volume = 1
    Sound.Parent = NotifGroup
    Sound:Play()

    TweenService:Create(NotifGroup, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        GroupTransparency = 0,
        Position = UDim2.new(0, 15, 1, -100)
    }):Play()

    task.delay(4, function()
        if NotifGroup and NotifGroup.Parent then
            local fadeOut = TweenService:Create(NotifGroup, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                GroupTransparency = 1,
                Position = UDim2.new(0, -300, 1, -100)
            })
            fadeOut:Play()
            fadeOut.Completed:Connect(function() NotifGroup:Destroy() end)
        end
    end)
end

-- ============================================
-- AUTO-SCROLL
-- ============================================
local function updateChatScroll(forceScroll)
    local contentY = UIListLayout.AbsoluteContentSize.Y
    ChatDisplay.CanvasSize = UDim2.new(0, 0, 0, contentY + 45)

    local currentPos = ChatDisplay.CanvasPosition.Y
    local windowH = ChatDisplay.AbsoluteWindowSize.Y
    local maxScroll = math.max(0, contentY + 45 - windowH)
    local isNearBottom = (maxScroll - currentPos) < 60

    if forceScroll or isNearBottom then
        task.defer(function()
            TweenService:Create(ChatDisplay, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                CanvasPosition = Vector2.new(0, maxScroll)
            }):Play()
        end)
    end
end

UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    updateChatScroll(false)
end)

-- ============================================
-- MESSAGE UI
-- ============================================
local function addMessageToUI(sender, text, avatarId, isSystem, showNotif)
    sender = (sender and sender ~= "") and sender or "User"
    text = text or ""

    local MsgFrame = Instance.new("Frame")
    MsgFrame.Size = UDim2.new(1, 0, 0, 0)
    MsgFrame.AutomaticSize = Enum.AutomaticSize.Y
    MsgFrame.BackgroundTransparency = 1
    MsgFrame.ZIndex = 2
    MsgFrame.Parent = ChatDisplay

    local Padding = Instance.new("UIPadding")
    Padding.PaddingLeft = UDim.new(0, 35)
    Padding.Parent = MsgFrame

    if avatarId and not isSystem then
        local MiniAvatar = Instance.new("ImageLabel")
        MiniAvatar.Size = UDim2.new(0, 24, 0, 24)
        MiniAvatar.Position = UDim2.new(0, -30, 0, 2)
        MiniAvatar.BackgroundColor3 = SecondaryBG
        MiniAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(avatarId) .. "&w=48&h=48"
        MiniAvatar.ZIndex = 2
        MiniAvatar.Parent = MsgFrame
        local MACorner = Instance.new("UICorner")
        MACorner.CornerRadius = UDim.new(1, 0)
        MACorner.Parent = MiniAvatar
    end

    if not isSystem then
        createOverheadBubble(sender, text, avatarId)
    end

    if showNotif and not isSystem then
        sendNotification(sender, text, avatarId)
    end

    if isSystem then
        Padding.PaddingLeft = UDim.new(0, 10)
        MsgFrame.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        MsgFrame.BackgroundTransparency = 0.5
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = MsgFrame
        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1, 0, 1, 0)
        Label.AutomaticSize = Enum.AutomaticSize.Y
        Label.BackgroundTransparency = 1
        Label.TextSize = 11
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.TextWrapped = true
        Label.RichText = true
        Label.TextColor3 = CurrentThemeColor
        Label.Text = text
        Label.Parent = MsgFrame
    else
        MsgFrame.BackgroundTransparency = 0.99
        MsgFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        MsgFrame.Active = true

        local MsgLayout = Instance.new("UIListLayout")
        MsgLayout.SortOrder = Enum.SortOrder.LayoutOrder
        MsgLayout.Padding = UDim.new(0, 0)
        MsgLayout.Parent = MsgFrame

        local Label = Instance.new("TextLabel")
        Label.LayoutOrder = 1
        Label.Size = UDim2.new(1, 0, 0, 16)
        Label.BackgroundTransparency = 1
        Label.TextSize = 13
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.RichText = true
        Label.ZIndex = 2
        Label.Parent = MsgFrame
        Label.Text = '<font color="#FFFFFF"><b>' .. sender .. '</b></font>:'

        if isImageText(text) then
            local Img = Instance.new("ImageLabel")
            Img.LayoutOrder = 2
            Img.Size = UDim2.new(0, 110, 0, 110)
            Img.BackgroundColor3 = SecondaryBG
            Img.Image = text
            Img.ScaleType = Enum.ScaleType.Fit
            Img.Parent = MsgFrame
            local IC = Instance.new("UICorner")
            IC.CornerRadius = UDim.new(0, 8)
            IC.Parent = Img
        else
            local TB = Instance.new("TextLabel")
            TB.LayoutOrder = 2
            TB.Size = UDim2.new(1, 0, 0, 0)
            TB.AutomaticSize = Enum.AutomaticSize.Y
            TB.BackgroundTransparency = 1
            TB.TextSize = 13
            TB.Font = Enum.Font.Gotham
            TB.TextColor3 = Color3.fromRGB(255, 255, 255)
            TB.TextXAlignment = Enum.TextXAlignment.Left
            TB.TextWrapped = true
            TB.Text = text
            TB.Parent = MsgFrame
        end

        local ActionRow = Instance.new("Frame")
        ActionRow.Name = "ActionRow"
        ActionRow.LayoutOrder = 3
        ActionRow.Size = UDim2.new(1, 0, 0, 0)
        ActionRow.BackgroundTransparency = 1
        ActionRow.Visible = false
        ActionRow.ZIndex = 3
        ActionRow.Parent = MsgFrame

        local ReplyInline = Instance.new("TextButton")
        ReplyInline.Size = UDim2.new(0, 60, 1, 0)
        ReplyInline.BackgroundColor3 = SecondaryBG
        ReplyInline.Text = "Reply"
        ReplyInline.TextColor3 = CurrentThemeColor
        ReplyInline.Font = Enum.Font.GothamBold
        ReplyInline.TextSize = 10
        ReplyInline.ZIndex = 3
        ReplyInline.Parent = ActionRow
        local RIC = Instance.new("UICorner")
        RIC.CornerRadius = UDim.new(0, 5)
        RIC.Parent = ReplyInline

        local CopyInline = Instance.new("TextButton")
        CopyInline.Size = UDim2.new(0, 60, 1, 0)
        CopyInline.Position = UDim2.new(0, 66, 0, 0)
        CopyInline.BackgroundColor3 = SecondaryBG
        CopyInline.Text = "Copy"
        CopyInline.TextColor3 = Color3.fromRGB(200, 200, 210)
        CopyInline.Font = Enum.Font.GothamBold
        CopyInline.TextSize = 10
        CopyInline.ZIndex = 3
        CopyInline.Parent = ActionRow
        local CIC = Instance.new("UICorner")
        CIC.CornerRadius = UDim.new(0, 5)
        CIC.Parent = CopyInline

        MsgFrame.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                local willShow = not ActionRow.Visible
                ActionRow.Visible = willShow
                ActionRow.Size = willShow and UDim2.new(1, 0, 0, 22) or UDim2.new(1, 0, 0, 0)
            end
        end)

        -- REPLY HANDLER (v8.2): no CaptureFocus, no CursorPosition
        ReplyInline.Activated:Connect(function()
            local replyText = isImageText(text) and "[Sticker]" or stripTags(text)
            local preview10 = string.sub(replyText, 1, 10)

            ActionRow.Visible = false
            ActionRow.Size = UDim2.new(1, 0, 0, 0)

            TextBox.Text = "(" .. sender .. ":" .. preview10 .. ")reply:"
        end)

        CopyInline.Activated:Connect(function()
            local copyText = isImageText(text) and text or stripTags(text)
            local ok = copyToClipboard(copyText)
            ActionRow.Visible = false
            ActionRow.Size = UDim2.new(1, 0, 0, 0)
            if ok then
                addMessageToUI(nil, "Text copied to clipboard!", nil, true, false)
            else
                addMessageToUI(nil, "Copy failed (executor does not support clipboard)", nil, true, false)
            end
        end)
    end

    task.defer(function() updateChatScroll(true) end)
end

-- ============================================
-- SEND MESSAGE
-- ============================================
sendMessage = function(message, isSystemMsg)
    if not message or message == "" or string.gsub(message, " ", "") == "" then return end

    if not isSystemMsg then
        if (tick() - LastMessageTime) < MESSAGE_COOLDOWN then
            addMessageToUI(nil, "Slow down! Anti-spam active.", nil, true, false)
            return
        end
        LastMessageTime = tick()
    end

    if string.lower(message) == "/help" then
        TextBox.Text = ""
        addMessageToUI(nil, "Support: contact soq_lnx.", nil, true, false)
        return
    end

    local msgId = "msg_" .. tostring(UserId) .. "_" .. tostring(math.floor(tick() * 10000))
    renderedMessageIds[msgId] = true

    local count = 0
    for k in pairs(renderedMessageIds) do
        count = count + 1
        if count > MAX_RENDERED_IDS then
            renderedMessageIds[k] = nil
        end
    end

    if isSystemMsg then
        addMessageToUI(nil, message, nil, true, false)
    else
        addMessageToUI(ChatAsName, message, ChatAvatarId, false, false)
    end
    TextBox.Text = ""

    local payload = HttpService:JSONEncode({
        Sender = isSystemMsg and "SYSTEM" or ChatAsName,
        Text = message,
        Timestamp = os.time(),
        UserId = isSystemMsg and 0 or ChatAvatarId,
        IsSystem = isSystemMsg or false
    })

    task.spawn(function()
        pcall(function()
            local putUrl = string.gsub(FirebaseURL, "%.json$", "/" .. msgId .. ".json")
            request_func({
                Url = putUrl,
                Method = "PUT",
                Headers = { ["Content-Type"] = "application/json" },
                Body = payload
            })
        end)
    end)
end

-- ============================================
-- TAB SWITCHING
-- ============================================
local function SwitchTab(tab)
    local muted = Color3.fromRGB(150, 150, 160)
    ChatTabBtn.TextColor3 = (tab == "Chat") and CurrentThemeColor or muted
    ServersTabBtn.TextColor3 = (tab == "Servers") and CurrentThemeColor or muted
    SettingsTabBtn.TextColor3 = (tab == "Settings") and CurrentThemeColor or muted
    AboutTabBtn.TextColor3 = (tab == "About") and CurrentThemeColor or muted
    ChatContentFrame.Visible = (tab == "Chat")
    ServersContentFrame.Visible = (tab == "Servers")
    SettingsContentFrame.Visible = (tab == "Settings")
    AboutContentFrame.Visible = (tab == "About")
end

ChatTabBtn.Activated:Connect(function() SwitchTab("Chat") end)
ServersTabBtn.Activated:Connect(function() SwitchTab("Servers") end)
SettingsTabBtn.Activated:Connect(function() SwitchTab("Settings") end)
AboutTabBtn.Activated:Connect(function() SwitchTab("About") end)

SendBtn.Activated:Connect(function() sendMessage(TextBox.Text) end)
TextBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then sendMessage(TextBox.Text) end
end)

-- ============================================
-- START + POLLING
-- ============================================
local function startChatSystem()
    SplashGui:Destroy()
    ScreenGui.Enabled = true
    IsFullyLoaded = true
    MainFrame.Visible = true

    task.defer(function()
        task.wait(0.1)
        if MainFrame and MainFrame.Parent then
            centerOnScreen(MAIN_SIZE)
        end
    end)

    task.spawn(function()
        task.wait(1)
        pcall(function()
            if NameRemote then
                NameRemote:FireServer("RolePlayName", RP_NAME_TEXT)
            end
        end)
    end)

    task.spawn(function()
        task.wait(1.5)
        if not RGB_ACTIVE then
            startRGBLoop()
            if RGBToggleBtn then
                RGBToggleBtn.Text = "  RGB NAME & BIO: ON"
                RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
                RGBStroke.Color = CurrentThemeColor
            end
        end
    end)

    -- Init ESP: hook players & refresh
    for _, plr in ipairs(Players:GetPlayers()) do hookPlayer(plr) end
    table.insert(ESP_CONNECTIONS, Players.PlayerAdded:Connect(hookPlayer))
    table.insert(ESP_CONNECTIONS, Players.PlayerRemoving:Connect(removeEspTag))
    refreshAllEsp()

    -- Realtime ESP refresh when players join/leave
    table.insert(ESP_CONNECTIONS, Players.PlayerAdded:Connect(function(plr)
        task.wait(0.5)
        if ESP_ACTIVE then refreshAllEsp() end
    end))
    table.insert(ESP_CONNECTIONS, Players.PlayerRemoving:Connect(function()
        task.wait(0.3)
        if ESP_ACTIVE then refreshAllEsp() end
    end))

    task.spawn(function()
        while task.wait(1.5) do
            if not ScreenGui or not ScreenGui.Parent then break end
            pcall(function()
                local response = request_func({ Url = FirebaseURL, Method = "GET" })
                if response and response.StatusCode == 200 and response.Body ~= "null" then
                    local data = HttpService:JSONDecode(response.Body)
                    if data then
                        for msgId, msgObj in pairs(data) do
                            if not renderedMessageIds[msgId] then
                                renderedMessageIds[msgId] = true
                                local msgTimestamp = msgObj.Timestamp or 0
                                if msgTimestamp >= ScriptStartTime then
                                    addMessageToUI(
                                        msgObj.Sender,
                                        msgObj.Text,
                                        msgObj.UserId,
                                        msgObj.IsSystem,
                                        true
                                    )
                                end
                            end
                        end
                    end
                end
            end)
        end
    end)
end

-- ============================================
-- CLEANUP ESP ON DESTROY
-- ============================================
ScreenGui.AncestryChanged:Connect(function(_, parent)
    if not parent then
        for _, conn in ipairs(ESP_CONNECTIONS) do
            pcall(function() conn:Disconnect() end)
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            removeEspTag(plr)
        end
    end
end)

SplashOk.MouseButton1Click:Connect(startChatSystem)
