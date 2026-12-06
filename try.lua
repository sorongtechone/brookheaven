--[[
    RISER CHAT — SPOOF BY NAME
    Modified Version v7 (+ ESP Player)
    By soq_lnx

    - Splash: "RISER CHAT" (kotak tengah, double border)
    - Tab: CHAT + SERVERS + SETTINGS
    - Server list: fetch dari Vercel API — MANUAL via tombol REFRESH
    - Klik server = dialog konfirmasi dulu sebelum teleport
    - Selector: nama pemain di server (auto-refresh join/leave)
    - Kirim chat: Sender = nama yang dipilih → Firebase
    - Penerima: kalau nama itu ada di server → overhead bubble nempel ke kepala orang itu
    - Notif popup + auto-scroll
    - Ukuran tetap 460x320, muncul di tengah layar, bisa di-drag, gak keluar layar
    - Toggle RGB nama & bio (di Settings) + auto nyala di awal
    - Auto set RP Name saat script jalan
    - ESP Nama Player (billboard kecil di atas kepala semua player) + toggle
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
local renderedMessageIds = {}
local IsFullyLoaded = false
local uiToggled = true
local LastMessageTime = 0
local MESSAGE_COOLDOWN = 1.5
local MAX_RENDERED_IDS = 2000

-- Vercel API config
local VERCEL_API = "https://sorongtechone-logger.vercel.app/api"
local SERVER_COOLDOWN = 30
local SERVER_TIMEOUT_SECONDS = 5 * 60

local MAIN_SIZE = UDim2.new(0, 460, 0, 320)

-- ============================================
-- ESP STATE
-- ============================================
local ESP_ACTIVE = true
local ESP_CONNECTIONS = {}
local ESP_TAGS = {}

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
-- SPOOF STATE (by NAME)
-- ============================================
local ChatAsName = LocalPlayer.DisplayName or LocalPlayer.Name
local SpoofUserId = LocalPlayer.UserId

local Registry = {}

local function refreshPlayerRegistry()
    Registry = {}
    table.insert(Registry, {
        Name = LocalPlayer.DisplayName or LocalPlayer.Name,
        Id = LocalPlayer.UserId,
    })
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            table.insert(Registry, {
                Name = plr.DisplayName or plr.Name,
                Id = plr.UserId,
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
SplashFrame.Size = UDim2.new(0, 420, 0, 180)
SplashFrame.Position = UDim2.new(0.5, -210, 0.5, -90)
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
SplashSub.Text = "MODIFIED VERSION v7"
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

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RiserChat"
ScreenGui.Parent = TargetGui
ScreenGui.ResetOnSpawn = false
ScreenGui.Enabled = false
ScreenGui.IgnoreGuiInset = true

local NotifGui = Instance.new("ScreenGui")
NotifGui.Name = "RiserChat_Notifs"
NotifGui.Parent = TargetGui
NotifGui.ResetOnSpawn = false
NotifGui.IgnoreGuiInset = true

-- ============================================
-- TOGGLE (ikon mata)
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
Title.Size = UDim2.new(0.35, 0, 1, 0)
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
TabContainer.Size = UDim2.new(0, 240, 0, 30)
TabContainer.Position = UDim2.new(1, -250, 0, 7)
TabContainer.BackgroundColor3 = SecondaryBG
TabContainer.ZIndex = 3
TabContainer.Parent = Header

local TCInfo = Instance.new("UICorner")
TCInfo.CornerRadius = UDim.new(0, 8)
TCInfo.Parent = TabContainer

local ChatTabBtn = Instance.new("TextButton")
ChatTabBtn.Size = UDim2.new(1/3, 0, 1, 0)
ChatTabBtn.BackgroundTransparency = 1
ChatTabBtn.Text = "CHAT"
ChatTabBtn.TextColor3 = CurrentThemeColor
ChatTabBtn.Font = Enum.Font.GothamBold
ChatTabBtn.TextSize = 10
ChatTabBtn.ZIndex = 50
ChatTabBtn.Parent = TabContainer

local ServersTabBtn = Instance.new("TextButton")
ServersTabBtn.Size = UDim2.new(1/3, 0, 1, 0)
ServersTabBtn.Position = UDim2.new(1/3, 0, 0, 0)
ServersTabBtn.BackgroundTransparency = 1
ServersTabBtn.Text = "SERVERS"
ServersTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
ServersTabBtn.Font = Enum.Font.GothamBold
ServersTabBtn.TextSize = 10
ServersTabBtn.ZIndex = 50
ServersTabBtn.Parent = TabContainer

local SettingsTabBtn = Instance.new("TextButton")
SettingsTabBtn.Size = UDim2.new(1/3, 0, 1, 0)
SettingsTabBtn.Position = UDim2.new(2/3, 0, 0, 0)
SettingsTabBtn.BackgroundTransparency = 1
SettingsTabBtn.Text = "SETTINGS"
SettingsTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
SettingsTabBtn.Font = Enum.Font.GothamBold
SettingsTabBtn.TextSize = 10
SettingsTabBtn.ZIndex = 50
SettingsTabBtn.Parent = TabContainer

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
InputBar.ZIndex = 3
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
TextBox.PlaceholderText = "Ketik pesan... (/help)"
TextBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
TextBox.Text = ""
TextBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TextBox.Font = Enum.Font.Gotham
TextBox.TextSize = 13
TextBox.TextXAlignment = Enum.TextXAlignment.Left
TextBox.ZIndex = 3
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
-- SERVERS TAB (Vercel API)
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
SrvHeader.Text = "ACTIVE SERVERS — klik REFRESH untuk load"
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
SrvStatus.Text = "Klik REFRESH untuk load daftar server"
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
CB_Title.Text = "KONFIRMASI JOIN SERVER"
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
CB_Info.Size = UDim2.new(1, -30, 0, 30)
CB_Info.Position = UDim2.new(0, 15, 0, 60)
CB_Info.BackgroundTransparency = 1
CB_Info.Text = ""
CB_Info.TextColor3 = Color3.fromRGB(200, 200, 210)
CB_Info.Font = Enum.Font.Gotham
CB_Info.TextSize = 10
CB_Info.TextWrapped = true
CB_Info.TextXAlignment = Enum.TextXAlignment.Left
CB_Info.ZIndex = 202
CB_Info.Parent = ConfirmBox

local CB_Yes = Instance.new("TextButton")
CB_Yes.Size = UDim2.new(0, 140, 0, 32)
CB_Yes.Position = UDim2.new(0, 15, 1, -47)
CB_Yes.BackgroundColor3 = CurrentThemeColor
CB_Yes.Text = "JOIN SEKARANG"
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
CB_No.Text = "BATAL"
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

local function showConfirmDialog(jobId, infoText)
    pendingJoinJobId = jobId
    CB_JobId.Text = "Job ID: " .. string.sub(jobId, 1, 20) .. "..."
    CB_Info.Text = infoText or ""
    ConfirmOverlay.Visible = true
    ConfirmOverlay.BackgroundTransparency = 1
    ConfirmBox.Size = UDim2.new(0, 300, 0, 140)
    ConfirmBox.Position = UDim2.new(0.5, -150, 0.5, -70)
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 340, 0, 160),
        Position = UDim2.new(0.5, -170, 0.5, -80)
    }):Play()
end

local function hideConfirmDialog()
    TweenService:Create(ConfirmOverlay, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
    TweenService:Create(ConfirmBox, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 300, 0, 140),
        Position = UDim2.new(0.5, -150, 0.5, -70)
    }):Play()
    task.delay(0.22, function()
        ConfirmOverlay.Visible = false
        pendingJoinJobId = nil
    end)
end

CB_No.Activated:Connect(hideConfirmDialog)

CB_Yes.Activated:Connect(function()
    local jid = pendingJoinJobId
    hideConfirmDialog()
    if not jid then return end
    SrvStatus.Text = "⏳ Teleport ke " .. string.sub(jid, 1, 8) .. "..."
    SrvStatus.TextColor3 = CurrentThemeColor
    task.spawn(function()
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, jid, LocalPlayer)
        end)
        if not ok then
            SrvStatus.Text = "❌ Teleport gagal: " .. tostring(err)
            SrvStatus.TextColor3 = Color3.fromRGB(255, 80, 80)
        end
    end)
end)

-- ============================================
-- HELPER
-- ============================================
local function formatTimestamp(ts)
    if not ts or ts == 0 then return "?" end
    local diff = os.time() - math.floor(ts)
    if diff < 0 then diff = 0 end
    if diff < 60 then return diff .. "s lalu"
    elseif diff < 3600 then return math.floor(diff/60) .. "m lalu"
    else return math.floor(diff/3600) .. "j lalu" end
end

local function stripTags(s)
    if not s then return "" end
    return (string.gsub(s, "<.->", ""))
end

local function isImageText(s)
    if not s then return false end
    return (string.find(s, "rbxassetid://") or string.find(s, "rbxthumb://") or string.find(s, "roblox.com/asset")) ~= nil
end

local function createServerItem(server, index)
    local rawJobId = server.server
    if not rawJobId then return end

    local jobId = string.gsub(rawJobId, "^SecretChat_", "")

    local onlineCount = server.online_count or 0
    local onlineNames = server.online_names or {}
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
    JobLbl.Text = string.sub(jobId, 1, 18) .. "..."
    JobLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    JobLbl.Font = Enum.Font.Code
    JobLbl.TextSize = 11
    JobLbl.TextXAlignment = Enum.TextXAlignment.Left
    JobLbl.Parent = Item

    local OnlineLbl = Instance.new("TextLabel")
    OnlineLbl.Size = UDim2.new(0, 90, 0, 16)
    OnlineLbl.Position = UDim2.new(1, -98, 0, 4)
    OnlineLbl.BackgroundTransparency = 1
    OnlineLbl.Text = "👥 " .. onlineCount .. " online"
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
    if #previewText > 55 then previewText = string.sub(previewText, 1, 52) .. "..." end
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
    NamesLbl.Text = namesStr ~= "" and ("👤 " .. namesStr) or "👤 (kosong)"
    NamesLbl.TextColor3 = Color3.fromRGB(140, 180, 220)
    NamesLbl.Font = Enum.Font.Gotham
    NamesLbl.TextSize = 9
    NamesLbl.TextXAlignment = Enum.TextXAlignment.Left
    NamesLbl.Parent = Item

    local TimeLbl = Instance.new("TextLabel")
    TimeLbl.Size = UDim2.new(0, 80, 0, 14)
    TimeLbl.Position = UDim2.new(1, -88, 0, 38)
    TimeLbl.BackgroundTransparency = 1
    TimeLbl.Text = formatTimestamp(lastTs) .. (isStale and " ⚠" or "")
    TimeLbl.TextColor3 = isStale and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(150, 150, 160)
    TimeLbl.Font = Enum.Font.Gotham
    TimeLbl.TextSize = 9
    TimeLbl.TextXAlignment = Enum.TextXAlignment.Right
    TimeLbl.Parent = Item

    Item.Activated:Connect(function()
        local info = onlineCount .. " online • last " .. formatTimestamp(lastTs)
        if isStale then
            info = info .. "\n⚠ Server dekat timeout (>5 menit)"
        end
        showConfirmDialog(jobId, info)
    end)
end

-- ============================================
-- LOAD SERVERS (manual, dedup by server key)
-- ============================================
local isFetching = false
local refreshCooldownActive = false
local cooldownRemaining = 0

local function setRefreshButtonState()
    if refreshCooldownActive then
        RefreshBtn.Text = "WAIT (" .. cooldownRemaining .. "s)"
        RefreshBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
        RfStroke.Color = Color3.fromRGB(80, 80, 90)
    elseif isFetching then
        RefreshBtn.Text = "LOADING..."
        RefreshBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
        RfStroke.Color = CurrentThemeColor
    else
        RefreshBtn.Text = "REFRESH"
        RefreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        RfStroke.Color = CurrentThemeColor
    end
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

    for _, child in ipairs(SrvScroller:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    SrvStatus.Text = "⏳ Mengambil daftar server..."
    SrvStatus.TextColor3 = Color3.fromRGB(200, 200, 200)

    task.spawn(function()
        local ok, result = pcall(function()
            local res = request_func({ Url = VERCEL_API, Method = "GET" })
            if not res or res.StatusCode ~= 200 then
                error("HTTP " .. tostring(res and res.StatusCode or "nil"))
            end
            return HttpService:JSONDecode(res.Body)
        end)

        isFetching = false

        if not ok or not result or not result.servers then
            SrvStatus.Text = "❌ Gagal load: " .. tostring(result)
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
            SrvStatus.Text = "Tidak ada server aktif (semua >5 menit atau kosong)"
            SrvStatus.TextColor3 = Color3.fromRGB(255, 180, 80)
        else
            SrvStatus.Text = "✅ " .. #activeServers .. " server aktif • klik untuk join"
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
-- SETTINGS TAB (ScrollingFrame biar muat semua)
-- ============================================
local SettingsContentFrame = Instance.new("ScrollingFrame", MainFrame)
SettingsContentFrame.Size = UDim2.new(1, 0, 1, -45)
SettingsContentFrame.Position = UDim2.new(0, 0, 0, 45)
SettingsContentFrame.BackgroundTransparency = 1
SettingsContentFrame.BorderSizePixel = 0
SettingsContentFrame.Visible = false
SettingsContentFrame.CanvasSize = UDim2.new(0, 0, 0, 400)
SettingsContentFrame.ScrollBarThickness = 3

local SetTitle = Instance.new("TextLabel")
SetTitle.Size = UDim2.new(1, -30, 0, 25)
SetTitle.Position = UDim2.new(0, 15, 0, 12)
SetTitle.BackgroundTransparency = 1
SetTitle.Text = "CHAT AS (pilih nama pemain di server)"
SetTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTitle.Font = Enum.Font.GothamBold
SetTitle.TextSize = 12
SetTitle.TextXAlignment = Enum.TextXAlignment.Left
SetTitle.Parent = SettingsContentFrame

local DropdownBtn = Instance.new("TextButton")
DropdownBtn.Size = UDim2.new(1, -30, 0, 34)
DropdownBtn.Position = UDim2.new(0, 15, 0, 40)
DropdownBtn.BackgroundColor3 = SecondaryBG
DropdownBtn.Text = "  " .. ChatAsName .. "  ▼"
DropdownBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DropdownBtn.Font = Enum.Font.GothamBold
DropdownBtn.TextSize = 12
DropdownBtn.TextXAlignment = Enum.TextXAlignment.Left
DropdownBtn.Parent = SettingsContentFrame

local DBCorner = Instance.new("UICorner")
DBCorner.CornerRadius = UDim.new(0, 8)
DBCorner.Parent = DropdownBtn

local DBStroke = Instance.new("UIStroke")
DBStroke.Thickness = 1.5
DBStroke.Color = CurrentThemeColor
DBStroke.Parent = DropdownBtn

local DropdownList = Instance.new("ScrollingFrame")
DropdownList.Size = UDim2.new(1, -30, 0, 90)
DropdownList.Position = UDim2.new(0, 15, 0, 78)
DropdownList.BackgroundColor3 = SecondaryBG
DropdownList.BorderSizePixel = 0
DropdownList.Visible = false
DropdownList.ZIndex = 20
DropdownList.CanvasSize = UDim2.new(0, 0, 0, 0)
DropdownList.ScrollBarThickness = 3
DropdownList.Parent = SettingsContentFrame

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
    SpoofUserId = id or UserId
    DropdownBtn.Text = "  " .. name .. "  ▼"
    DropdownList.Visible = false
end

local function rebuildDropdown()
    for _, child in ipairs(DropdownList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end

    refreshPlayerRegistry()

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
        Item.ZIndex = 21
        Item.Parent = DropdownList
        Item.Activated:Connect(function()
            selectChatAs(entry.Name, entry.Id)
        end)
    end

    task.delay(0.1, function()
        if DropdownList and DropdownList.Parent then
            DropdownList.CanvasSize = UDim2.new(0, 0, 0, DLList.AbsoluteContentSize.Y + 10)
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
    task.wait(0.5)
    rebuildDropdown()
end)
Players.PlayerRemoving:Connect(function()
    task.wait(0.3)
    rebuildDropdown()
end)

-- ============================================
-- RGB TOGGLE (di Settings)
-- ============================================
local RGBToggleBtn = Instance.new("TextButton")
RGBToggleBtn.Size = UDim2.new(1, -30, 0, 32)
RGBToggleBtn.Position = UDim2.new(0, 15, 0, 172)
RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
RGBToggleBtn.Text = "  RGB NAMA & BIO: OFF"
RGBToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RGBToggleBtn.Font = Enum.Font.GothamBold
RGBToggleBtn.TextSize = 11
RGBToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
RGBToggleBtn.Parent = SettingsContentFrame

local RGBCorner = Instance.new("UICorner")
RGBCorner.CornerRadius = UDim.new(0, 8)
RGBCorner.Parent = RGBToggleBtn

local RGBStroke = Instance.new("UIStroke")
RGBStroke.Thickness = 1.5
RGBStroke.Color = Color3.fromRGB(80, 80, 90)
RGBStroke.Parent = RGBToggleBtn

RGBToggleBtn.Activated:Connect(function()
    if RGB_ACTIVE then
        stopRGBLoop()
        RGBToggleBtn.Text = "  RGB NAMA & BIO: OFF"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        RGBStroke.Color = Color3.fromRGB(80, 80, 90)
    else
        startRGBLoop()
        RGBToggleBtn.Text = "  RGB NAMA & BIO: ON"
        RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        RGBStroke.Color = CurrentThemeColor
    end
end)

-- ============================================
-- ESP TOGGLE (di Settings)
-- ============================================
local ESPToggleBtn = Instance.new("TextButton")
ESPToggleBtn.Size = UDim2.new(1, -30, 0, 32)
ESPToggleBtn.Position = UDim2.new(0, 15, 0, 212)
ESPToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
ESPToggleBtn.Text = "  ESP NAMA PLAYER: ON"
ESPToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ESPToggleBtn.Font = Enum.Font.GothamBold
ESPToggleBtn.TextSize = 11
ESPToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
ESPToggleBtn.Parent = SettingsContentFrame

local ESPCorner = Instance.new("UICorner")
ESPCorner.CornerRadius = UDim.new(0, 8)
ESPCorner.Parent = ESPToggleBtn

local ESPStroke = Instance.new("UIStroke")
ESPStroke.Thickness = 1.5
ESPStroke.Color = CurrentThemeColor
ESPStroke.Parent = ESPToggleBtn

-- Manual input
local ManualTitle = Instance.new("TextLabel")
ManualTitle.Size = UDim2.new(1, -30, 0, 16)
ManualTitle.Position = UDim2.new(0, 15, 0, 252)
ManualTitle.BackgroundTransparency = 1
ManualTitle.Text = "Manual: nama bebas (overhead fallback ke kepala kamu)"
ManualTitle.TextColor3 = Color3.fromRGB(200, 200, 200)
ManualTitle.Font = Enum.Font.Gotham
ManualTitle.TextSize = 10
ManualTitle.TextXAlignment = Enum.TextXAlignment.Left
ManualTitle.Parent = SettingsContentFrame

local ManualName = Instance.new("TextBox")
ManualName.Size = UDim2.new(0.7, -10, 0, 30)
ManualName.Position = UDim2.new(0, 15, 0, 270)
ManualName.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
ManualName.PlaceholderText = "Nama palsu..."
ManualName.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
ManualName.Text = ""
ManualName.TextColor3 = Color3.fromRGB(255, 255, 255)
ManualName.Font = Enum.Font.Gotham
ManualName.TextSize = 12
ManualName.Parent = SettingsContentFrame

local MNCorner = Instance.new("UICorner")
MNCorner.CornerRadius = UDim.new(0, 8)
MNCorner.Parent = ManualName

local MNStroke = Instance.new("UIStroke")
MNStroke.Thickness = 1.5
MNStroke.Color = CurrentThemeColor
MNStroke.Parent = ManualName

local SaveManualBtn = Instance.new("TextButton")
SaveManualBtn.Size = UDim2.new(0, 100, 0, 30)
SaveManualBtn.Position = UDim2.new(1, -115, 0, 270)
SaveManualBtn.BackgroundColor3 = CurrentThemeColor
SaveManualBtn.Text = "Simpan"
SaveManualBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SaveManualBtn.Font = Enum.Font.GothamBold
SaveManualBtn.TextSize = 12
SaveManualBtn.Parent = SettingsContentFrame

local SMCorner = Instance.new("UICorner")
SMCorner.CornerRadius = UDim.new(0, 8)
SMCorner.Parent = SaveManualBtn

SaveManualBtn.Activated:Connect(function()
    if ManualName.Text ~= "" then
        selectChatAs(ManualName.Text, UserId)
        ManualName.Text = ""
    end
end)

-- ============================================
-- OVERHEAD BUBBLE
-- ============================================
local function createOverheadBubble(displayName, text)
    local targetPlayer = Players:FindFirstChild(displayName)
    if not targetPlayer then
        for _, plr in ipairs(Players:GetPlayers()) do
            if (plr.DisplayName or plr.Name) == displayName then
                targetPlayer = plr
                break
            end
        end
    end

    local head = nil
    if targetPlayer and targetPlayer.Character then
        head = targetPlayer.Character:FindFirstChild("Head")
    end

    if not head and displayName == ChatAsName and LocalPlayer.Character then
        head = LocalPlayer.Character:FindFirstChild("Head")
    end

    if not head then return end

    if head:FindFirstChild("RiserOverhead") then
        head.RiserOverhead:Destroy()
    end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserOverhead"
    bb.Size = UDim2.new(0, 180, 0, 50)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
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
-- ESP NAMA PLAYER
-- ============================================
local function createEspTag(plr)
    if not plr or not plr.Character then return end
    local head = plr.Character:FindFirstChild("Head")
    if not head then return end

    local old = head:FindFirstChild("RiserEspTag")
    if old then old:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name = "RiserEspTag"
    bb.Size = UDim2.new(0, 140, 0, 28)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 1.6, 0)
    bb.MaxDistance = 80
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
    lbl.Size = UDim2.new(1, -6, 1, 0)
    lbl.Position = UDim2.new(0, 3, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = (plr.DisplayName or plr.Name) .. " @" .. plr.Name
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

local function applyEspToPlayer(plr)
    if not ESP_ACTIVE then return end
    if plr == LocalPlayer then return end
    createEspTag(plr)
end

local function refreshAllEsp()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            if ESP_ACTIVE then
                applyEspToPlayer(plr)
            else
                removeEspTag(plr)
            end
        end
    end
end

local function hookPlayerEsp(plr)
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

for _, plr in ipairs(Players:GetPlayers()) do
    hookPlayerEsp(plr)
end

table.insert(ESP_CONNECTIONS, Players.PlayerAdded:Connect(function(plr)
    hookPlayerEsp(plr)
end))

table.insert(ESP_CONNECTIONS, Players.PlayerRemoving:Connect(function(plr)
    removeEspTag(plr)
end))

-- ESP toggle handler
ESPToggleBtn.Activated:Connect(function()
    ESP_ACTIVE = not ESP_ACTIVE
    if ESP_ACTIVE then
        ESPToggleBtn.Text = "  ESP NAMA PLAYER: ON"
        ESPToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        ESPStroke.Color = CurrentThemeColor
        refreshAllEsp()
    else
        ESPToggleBtn.Text = "  ESP NAMA PLAYER: OFF"
        ESPToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        ESPStroke.Color = Color3.fromRGB(80, 80, 90)
        for _, plr in ipairs(Players:GetPlayers()) do
            removeEspTag(plr)
        end
    end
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
        createOverheadBubble(sender, text)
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
        local Label = Instance.new("TextLabel")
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
            Img.Size = UDim2.new(0, 110, 0, 110)
            Img.Position = UDim2.new(0, 0, 0, 20)
            Img.BackgroundColor3 = SecondaryBG
            Img.Image = text
            Img.ScaleType = Enum.ScaleType.Fit
            Img.Parent = MsgFrame
            local IC = Instance.new("UICorner")
            IC.CornerRadius = UDim.new(0, 8)
            IC.Parent = Img
            local Sp = Instance.new("Frame")
            Sp.Size = UDim2.new(1, 0, 0, 135)
            Sp.BackgroundTransparency = 1
            Sp.Parent = MsgFrame
        else
            local TB = Instance.new("TextLabel")
            TB.Size = UDim2.new(1, 0, 0, 0)
            TB.Position = UDim2.new(0, 0, 0, 20)
            TB.AutomaticSize = Enum.AutomaticSize.Y
            TB.BackgroundTransparency = 1
            TB.TextSize = 13
            TB.Font = Enum.Font.Gotham
            TB.TextColor3 = Color3.fromRGB(255, 255, 255)
            TB.TextXAlignment = Enum.TextXAlignment.Left
            TB.TextWrapped = true
            TB.Text = text
            TB.Parent = MsgFrame
            local Sp = Instance.new("Frame")
            Sp.Size = UDim2.new(1, 0, 0, 22)
            Sp.AutomaticSize = Enum.AutomaticSize.Y
            Sp.BackgroundTransparency = 1
            Sp.Parent = MsgFrame
        end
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
            addMessageToUI(nil, "⚠️ Slow down! Anti-spam aktif.", nil, true, false)
            return
        end
        LastMessageTime = tick()
    end

    if string.lower(message) == "/help" then
        TextBox.Text = ""
        addMessageToUI(nil, "Support: hubungi soq_lnx.", nil, true, false)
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
        addMessageToUI(ChatAsName, message, SpoofUserId, false, false)
    end
    TextBox.Text = ""

    local payload = HttpService:JSONEncode({
        Sender = isSystemMsg and "SYSTEM" or ChatAsName,
        Text = message,
        Timestamp = os.time(),
        UserId = isSystemMsg and 0 or SpoofUserId,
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
    ChatContentFrame.Visible = (tab == "Chat")
    ServersContentFrame.Visible = (tab == "Servers")
    SettingsContentFrame.Visible = (tab == "Settings")
end

ChatTabBtn.Activated:Connect(function() SwitchTab("Chat") end)
ServersTabBtn.Activated:Connect(function() SwitchTab("Servers") end)
SettingsTabBtn.Activated:Connect(function() SwitchTab("Settings") end)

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

    -- AUTO SET RP NAME
    task.spawn(function()
        task.wait(1)
        pcall(function()
            if NameRemote then
                NameRemote:FireServer("RolePlayName", RP_NAME_TEXT)
            end
        end)
    end)

    -- AUTO NYALAKAN RGB
    task.spawn(function()
        task.wait(1.5)
        if not RGB_ACTIVE then
            startRGBLoop()
            if RGBToggleBtn then
                RGBToggleBtn.Text = "  RGB NAMA & BIO: ON"
                RGBToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
                RGBStroke.Color = CurrentThemeColor
            end
        end
    end)

    -- POLLING FIREBASE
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

SplashOk.MouseButton1Click:Connect(startChatSystem)
