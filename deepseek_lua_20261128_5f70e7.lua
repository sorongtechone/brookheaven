-- Delta Executor: RISER CHAT V64 (CHAT + STICKER + SETTINGS, GLOBAL SPOOF)
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local UserId = LocalPlayer.UserId

local NOTIFICATION_SOUND_ID = "rbxassetid://131661992591924"
local TOGGLE_SOUND_ID = "rbxassetid://12221967195"

local IsFullyLoaded = false
local uiToggled = true
local renderedMessageIds = {}
local CurrentThemeColor = Color3.fromRGB(255, 20, 147)
local DarkBG = Color3.fromRGB(18, 18, 24)
local SecondaryBG = Color3.fromRGB(28, 28, 36)
local LastMessageTime = 0
local MESSAGE_COOLDOWN = 1.5

-- Custom identity (per-session)
local CustomUsername = nil
local SpoofMap = {}

-- Server ID
local CurrentServerId = (game.JobId ~= "" and game.JobId) or "StudioLocalServer"
local BASE_FB = "https://riserchat-b8295-default-rtdb.asia-southeast1.firebasedatabase.app/"
local FirebaseURL = BASE_FB .. "SecretChat_" .. CurrentServerId .. ".json"
local FirebaseTypingURL = BASE_FB .. "SecretTyping_" .. CurrentServerId .. ".json"
local FirebaseSpoofURL = BASE_FB .. "SpoofMap_" .. CurrentServerId .. ".json"

local AdminUsers = {
    ["ARNAVKAGULAAM8"] = true,
    ["MA5IABAAP"] = true,
    ["_.4rnav_1xkzZ"] = true,
    ["CoDev"] = true
}
local RGBRanks = {}
local ChatBlackTags = { ["BATMAN"] = true }

local LightColors = {"#FF8C8C", "#8CFF8C", "#D28CFF", "#FFFFFF", "#8CE6FF"}
local function getUserColor(uId, sName)
    local num = uId or (sName and #sName) or 1
    return LightColors[(num % #LightColors) + 1]
end

local TagColors = {
    ["CREATOR"] = "#00FFFF", ["DEVELOPER"] = "#FF0000", ["VIP"] = "#FF0000",
    ["ADMIN"] = "#FF4500", ["STEPDADDY"] = "#A832A8", ["LEGEND"] = "#FFFF00",
    ["STAR"] = "#E6E6FA", ["SIGMA"] = "#00FF00", ["KING"] = "#FFD700",
    ["BADMOSH"] = "#FF1493", ["Youtuber"] = "#FF0000", ["BATMAN"] = "#000000",
    ["ERROR"] = "#FF0000", ["MYSTICAL"] = "#800080", ["PREMIUM"] = "#FFD700",
    ["NINJA"] = "#FF0000", ["WARRIOR"] = "#FF8C00", ["MIGHTY"] = "#FFD700",
    ["FATHER"] = "#FFD700", ["FORBIDDEN"] = "#8B0000"
}

local ActiveRegistry = {
    {Name = "jaw", Display = "4rnav_1xkzZ", Id = 11017676057, Score = 2500, Followers = 500, Tag = "CREATOR"},
    {Name = "MA5IABAAP", Display = "4rnav_1xkzZ", Id = 11017676057, Score = 2500, Followers = 500, Tag = "FATHER"},
    {Name = "_.hji", Display = "SASUKE", Id = 8950668715, Score = 2000, Followers = 150, Tag = "DEVELOPER"},
    {Name = "CoDev", Display = "Quitted_Pinki", Id = 8458330319, Score = 1900, Followers = 19, Tag = "ADMIN"},
    {Name = "viraat_shukla18", Display = "MAF1AxBOSSxVIRAAT", Id = 10810983412, Score = 1502, Followers = 120, Tag = "VIP"},
    {Name = "ERvGxEXcXOwn_Aarav2", Display = "KAIZO", Id = 10851126765, Score = 1501, Followers = 95, Tag = "VIP"},
    {Name = "DEVEL_DADA", Display = "AARAV", Id = 3037269372, Score = 1500, Followers = 110, Tag = "VIP"},
    {Name = "cutie246769", Display = "MAF1AxPxM_JAYDEV", Id = 7510343590, Score = 1202, Followers = 85, Tag = "ADMIN"},
    {Name = "SaktLonda125", Display = "4rnav_1xzK", Id = 11017676057, Score = 1201, Followers = 70, Tag = "ADMIN"},
    {Name = "NAITIK877", Display = "SASUKE", Id = 8950668715, Score = 1200, Followers = 90, Tag = "DEVELOPER"},
    {Name = "zenittttttOG", Display = "BxD_ZeNit", Id = 8515976898, Score = 1000, Followers = 250, Tag = "STEPDADDY"},
    {Name = "farhankind123", Display = "NOT_ROLEX", Id = 9112677145, Score = 803, Followers = 310, Tag = "BATMAN"},
    {Name = "IG132_YT", Display = "IshaxannXD", Id = 3676072545, Score = 802, Followers = 150, Tag = "PREMIUM"},
    {Name = "The_KrakenHero", Display = "EGOxMAF1A_NOAH", Id = 8520604155, Score = 801, Followers = 420, Tag = "WARRIOR"},
    {Name = "goumuan20", Display = "R3FL3XxCREATOR_SAM", Id = 7784898168, Score = 800, Followers = 185, Tag = "MIGHTY"},
    {Name = "Legend", Display = "Legend", Id = 3604266732, Score = 750, Followers = 50, Tag = "STAR"},
    {Name = "GOKU", Display = "GOKU", Id = 7754045814, Score = 1450, Followers = 100, Tag = "VIP"},
    {Name = "DADA", Display = "DADA", Id = 8520604155, Score = 990, Followers = 200, Tag = "STEPDADDY"},
    {Name = "Aayu_HuYwR", Display = "Aayu_HuYwR", Id = 9836303458, Score = 745, Followers = 45, Tag = "STAR"},
    {Name = "LuvxS1r_Vijval", Display = "LuvxS1r_Vijval", Id = 3601075298, Score = 1100, Followers = 130, Tag = "SIGMA"},
    {Name = "AIZEN", Display = "AIZEN", Id = 6070478549, Score = 740, Followers = 60, Tag = "STAR"},
    {Name = "ANSHH", Display = "ANSHH", Id = 7191056893, Score = 1440, Followers = 90, Tag = "VIP"},
    {Name = "BNJPxEASTxMLAxKD_RAY", Display = "BNJPxEASTxMLAxKD_RAY", Id = 8497716873, Score = 1300, Followers = 150, Tag = "KING"},
    {Name = "HerS_Th0maS", Display = "HerS_Th0maS", Id = 7434523420, Score = 735, Followers = 40, Tag = "STAR"},
    {Name = "Nick_Huyar.", Display = "Nick_Huyar.", Id = 10350814502, Score = 730, Followers = 35, Tag = "STAR"},
    {Name = "Apkii_KashU", Display = "Apkii_KashU", Id = 7546960117, Score = 725, Followers = 30, Tag = "STAR"},
    {Name = "HitX13_Aarav", Display = "HitX13_Aarav", Id = 3037269372, Score = 980, Followers = 180, Tag = "STEPDADDY"},
    {Name = "RxOcoOwner_Manbir", Display = "RxOcoOwner_Manbir", Id = 8853393737, Score = 1430, Followers = 85, Tag = "VIP"},
    {Name = "R1ckY", Display = "R1ckY", Id = 4667778680, Score = 1050, Followers = 115, Tag = "BADMOSH"},
    {Name = "Arise", Display = "Arise", Id = 3018924979, Score = 1420, Followers = 80, Tag = "VIP"},
    {Name = "Megatron", Display = "Megatron", Id = 7887867588, Score = 1250, Followers = 300, Tag = "Youtuber"},
}

local baseStickers = {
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
    "rbxthumb://type=Asset&id=33230128&w=420&h=420",
    "rbxthumb://type=Asset&id=33199969&w=420&h=420",
    "rbxthumb://type=Asset&id=33200194&w=420&h=420",
    "rbxthumb://type=Asset&id=33200310&w=420&h=420",
    "rbxthumb://type=Asset&id=33200394&w=420&h=420",
    "rbxthumb://type=Asset&id=250852269&w=420&h=420",
    "rbxthumb://type=Asset&id=146447101&w=420&h=420",
    "rbxthumb://type=Asset&id=36061967&w=420&h=420",
    "rbxthumb://type=Asset&id=31325913&w=420&h=420",
    "rbxthumb://type=Asset&id=15805629980&w=420&h=420",
    "rbxthumb://type=Asset&id=16022747924&w=420&h=420",
    "rbxthumb://type=Asset&id=87693756574279&w=420&h=420",
    "rbxthumb://type=Asset&id=72793460663497&w=420&h=420",
    "rbxthumb://type=Asset&id=72687512455219&w=420&h=420",
    "rbxthumb://type=Asset&id=95112780943766&w=420&h=420",
    "rbxthumb://type=Asset&id=130819442854007&w=420&h=420",
    "rbxthumb://type=Asset&id=15995320422&w=420&h=420"
}

local ThemeObjects = { Backgrounds = {}, Strokes = {}, Texts = {} }

-- Forward declarations
local sendNotification, addMessageToUI, sendSecretMessage, updateChatScroll, startFirebasePoller

local request_func = (syn and syn.request) or (http and http.request) or http_request or request or (fluxus and fluxus.request)
if not request_func then
    request_func = function(options)
        local success, result = pcall(function()
            if options.Method == "GET" then
                return {StatusCode = 200, Body = game:HttpGet(options.Url)}
            elseif options.Method == "POST" or options.Method == "PUT" then
                return {StatusCode = 200, Body = game:HttpPost(options.Url, options.Body)}
            end
        end)
        return success and result or {StatusCode = 400, Body = "null"}
    end
end

--====================================================
-- GUI TARGET
--====================================================
local TargetGui = CoreGui
if not TargetGui or not pcall(function() local x = TargetGui.Name end) then
    TargetGui = PlayerGui
end
if TargetGui:FindFirstChild("SecretGlobalChat") then TargetGui.SecretGlobalChat:Destroy() end
if TargetGui:FindFirstChild("SecretGlobalChat_Notifs") then TargetGui.SecretGlobalChat_Notifs:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SecretGlobalChat"
ScreenGui.Parent = TargetGui
ScreenGui.ResetOnSpawn = false
ScreenGui.Enabled = true -- langsung muncul

local NotifGui = Instance.new("ScreenGui")
NotifGui.Name = "SecretGlobalChat_Notifs"
NotifGui.Parent = TargetGui
NotifGui.ResetOnSpawn = false

--====================================================
-- TOGGLE BUTTON
--====================================================
local VerticalToggle = Instance.new("Frame")
VerticalToggle.Size = UDim2.new(0, 54, 0, 160)
VerticalToggle.Position = UDim2.new(0, 10, 0.4, -80)
VerticalToggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
VerticalToggle.BackgroundTransparency = 0.4
VerticalToggle.BorderSizePixel = 0
VerticalToggle.Parent = ScreenGui

local VTCorner = Instance.new("UICorner")
VTCorner.CornerRadius = UDim.new(0, 12)
VTCorner.Parent = VerticalToggle

local VTStroke = Instance.new("UIStroke")
VTStroke.Thickness = 1.5
VTStroke.Color = Color3.fromRGB(80,80,90)
VTStroke.Parent = VerticalToggle

local TopIcon = Instance.new("ImageLabel")
TopIcon.Size = UDim2.new(0, 32, 0, 32)
TopIcon.Position = UDim2.new(0.5, -16, 0, 10)
TopIcon.BackgroundTransparency = 1
TopIcon.Image = "rbxassetid://6031763426"
TopIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
TopIcon.Parent = VerticalToggle

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(1, 0, 1, -45)
ToggleButton.Position = UDim2.new(0, 0, 0, 45)
ToggleButton.BackgroundTransparency = 1
ToggleButton.Text = "C\nH\nA\nT"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 14
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.Parent = VerticalToggle

--====================================================
-- MAIN FRAME
--====================================================
local MainFrame = Instance.new("CanvasGroup")
MainFrame.Size = UDim2.new(0, 460, 0, 380)
MainFrame.Position = UDim2.new(0.5, -230, 0.4, -190)
MainFrame.BackgroundColor3 = DarkBG
MainFrame.GroupTransparency = 0
MainFrame.BorderSizePixel = 0
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 16)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 2
MainStroke.Color = CurrentThemeColor
MainStroke.Parent = MainFrame
table.insert(ThemeObjects.Strokes, MainStroke)

-- Drag
local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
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
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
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
        TweenService:Create(MainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {GroupTransparency = 0}):Play()
    else
        local fadeTween = TweenService:Create(MainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {GroupTransparency = 1})
        fadeTween:Play()
        fadeTween.Completed:Connect(function()
            if not uiToggled then MainFrame.Visible = false end
        end)
    end
end
ToggleButton.Activated:Connect(toggleMenu)
UserInputService.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.X then toggleMenu() end
end)

-- Context Menu (copy)
local ContextMenu = Instance.new("Frame")
ContextMenu.Size = UDim2.new(0, 130, 0, 35)
ContextMenu.BackgroundColor3 = SecondaryBG
ContextMenu.BorderSizePixel = 0
ContextMenu.Visible = false
ContextMenu.ZIndex = 100
ContextMenu.Parent = ScreenGui
local CMCorn = Instance.new("UICorner"); CMCorn.CornerRadius = UDim.new(0, 6); CMCorn.Parent = ContextMenu
local CMStroke = Instance.new("UIStroke"); CMStroke.Thickness = 1; CMStroke.Color = CurrentThemeColor; CMStroke.Parent = ContextMenu
table.insert(ThemeObjects.Strokes, CMStroke)
local CMCopyBtn = Instance.new("TextButton")
CMCopyBtn.Size = UDim2.new(1, 0, 1, 0)
CMCopyBtn.BackgroundTransparency = 1
CMCopyBtn.Text = " Copy Text"
CMCopyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CMCopyBtn.Font = Enum.Font.GothamBold
CMCopyBtn.TextSize = 12
CMCopyBtn.ZIndex = 101
CMCopyBtn.Parent = ContextMenu

--====================================================
-- HEADER + TABS
--====================================================
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 45)
Header.BackgroundTransparency = 1
Header.ZIndex = 3
Header.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.22, 0, 1, 0)
Title.Position = UDim2.new(0, 8, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "RISER CHAT"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 11
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = Header

local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(0, 200, 0, 30)
TabContainer.Position = UDim2.new(1, -205, 0, 7)
TabContainer.BackgroundColor3 = SecondaryBG
TabContainer.ZIndex = 3
TabContainer.Parent = Header
local TCInfo = Instance.new("UICorner"); TCInfo.CornerRadius = UDim.new(0,8); TCInfo.Parent = TabContainer

local ChatTabBtn = Instance.new("TextButton")
ChatTabBtn.Size = UDim2.new(0.5, 0, 1, 0)
ChatTabBtn.BackgroundTransparency = 1
ChatTabBtn.Text = "CHAT"
ChatTabBtn.TextColor3 = CurrentThemeColor
ChatTabBtn.Font = Enum.Font.GothamBold
ChatTabBtn.TextSize = 9
ChatTabBtn.ZIndex = 50
ChatTabBtn.Parent = TabContainer

local SettingsTabBtn = Instance.new("TextButton")
SettingsTabBtn.Size = UDim2.new(0.5, 0, 1, 0)
SettingsTabBtn.Position = UDim2.new(0.5, 0, 0, 0)
SettingsTabBtn.BackgroundTransparency = 1
SettingsTabBtn.Text = "SETTINGS"
SettingsTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
SettingsTabBtn.Font = Enum.Font.GothamBold
SettingsTabBtn.TextSize = 9
SettingsTabBtn.ZIndex = 50
SettingsTabBtn.Parent = TabContainer

--====================================================
-- CHAT CONTENT
--====================================================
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

-- Sticker Panel
local StickerPanel = Instance.new("Frame")
StickerPanel.Size = UDim2.new(1, -30, 0, 180)
StickerPanel.Position = UDim2.new(0, 15, 1, 10)
StickerPanel.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
StickerPanel.Visible = false
StickerPanel.ClipsDescendants = true
StickerPanel.ZIndex = 10
StickerPanel.Parent = ChatContentFrame

local SPCorn = Instance.new("UICorner"); SPCorn.CornerRadius = UDim.new(0, 10); SPCorn.Parent = StickerPanel
local SPStroke = Instance.new("UIStroke"); SPStroke.Thickness = 1.5; SPStroke.Color = CurrentThemeColor; SPStroke.Parent = StickerPanel
table.insert(ThemeObjects.Strokes, SPStroke)

local PanelHeaderTitle = Instance.new("TextLabel")
PanelHeaderTitle.Size = UDim2.new(1, 0, 0, 28)
PanelHeaderTitle.BackgroundTransparency = 1
PanelHeaderTitle.Text = "STICKER LIBRARY"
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
StickerLayout.CellPadding = UDim.new(0, 15, 0, 15)
StickerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
StickerLayout.SortOrder = Enum.SortOrder.LayoutOrder
StickerLayout.Parent = StickerScroller

-- Input bar
local InputBar = Instance.new("Frame")
InputBar.Size = UDim2.new(1, -30, 0, 42)
InputBar.Position = UDim2.new(0, 15, 1, -52)
InputBar.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
InputBar.ZIndex = 3
InputBar.Parent = ChatContentFrame

local InputCorner = Instance.new("UICorner"); InputCorner.CornerRadius = UDim.new(0, 20); InputCorner.Parent = InputBar
local InputStroke = Instance.new("UIStroke"); InputStroke.Thickness = 1.5; InputStroke.Color = CurrentThemeColor; InputStroke.Parent = InputBar
table.insert(ThemeObjects.Strokes, InputBar)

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
local SendCorner = Instance.new("UICorner"); SendCorner.CornerRadius = UDim.new(1, 0); SendCorner.Parent = SendBtn
table.insert(ThemeObjects.Backgrounds, SendBtn)

--====================================================
-- SETTINGS CONTENT
--====================================================
local SettingsContentFrame = Instance.new("Frame", MainFrame)
SettingsContentFrame.Size = UDim2.new(1, 0, 1, -45)
SettingsContentFrame.Position = UDim2.new(0, 0, 0, 45)
SettingsContentFrame.BackgroundTransparency = 1
SettingsContentFrame.Visible = false

local SettingsScroll = Instance.new("ScrollingFrame")
SettingsScroll.Size = UDim2.new(1, -30, 1, -20)
SettingsScroll.Position = UDim2.new(0, 15, 0, 10)
SettingsScroll.BackgroundTransparency = 1
SettingsScroll.CanvasSize = UDim2.new(0, 0, 0, 700)
SettingsScroll.ScrollBarThickness = 3
SettingsScroll.ScrollBarImageColor3 = CurrentThemeColor
SettingsScroll.Parent = SettingsContentFrame

-- Section 1: Rename Self
local Sec1 = Instance.new("Frame")
Sec1.Size = UDim2.new(1, 0, 0, 120)
Sec1.BackgroundColor3 = SecondaryBG
Sec1.BorderSizePixel = 0
Sec1.Parent = SettingsScroll
local Sec1Corner = Instance.new("UICorner"); Sec1Corner.CornerRadius = UDim.new(0, 10); Sec1Corner.Parent = Sec1

local Sec1Title = Instance.new("TextLabel")
Sec1Title.Size = UDim2.new(1, -20, 0, 24)
Sec1Title.Position = UDim2.new(0, 10, 0, 6)
Sec1Title.BackgroundTransparency = 1
Sec1Title.Text = "👤 RENAME DIRI SENDIRI"
Sec1Title.TextColor3 = CurrentThemeColor
Sec1Title.Font = Enum.Font.GothamBold
Sec1Title.TextSize = 12
Sec1Title.TextXAlignment = Enum.TextXAlignment.Left
Sec1Title.Parent = Sec1

local SelfInput = Instance.new("TextBox")
SelfInput.Size = UDim2.new(1, -20, 0, 34)
SelfInput.Position = UDim2.new(0, 10, 0, 34)
SelfInput.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
SelfInput.PlaceholderText = "Username baru untuk dirimu..."
SelfInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
SelfInput.Text = ""
SelfInput.TextColor3 = Color3.fromRGB(255, 255, 255)
SelfInput.Font = Enum.Font.Gotham
SelfInput.TextSize = 12
SelfInput.TextXAlignment = Enum.TextXAlignment.Left
SelfInput.ClearTextOnFocus = false
SelfInput.Parent = Sec1
local SelfInputCorner = Instance.new("UICorner"); SelfInputCorner.CornerRadius = UDim.new(0, 6); SelfInputCorner.Parent = SelfInput
local SelfInputPad = Instance.new("UIPadding"); SelfInputPad.PaddingLeft = UDim.new(0, 8); SelfInputPad.Parent = SelfInput

local SelfSaveBtn = Instance.new("TextButton")
SelfSaveBtn.Size = UDim2.new(0, 140, 0, 30)
SelfSaveBtn.Position = UDim2.new(0, 10, 0, 78)
SelfSaveBtn.BackgroundColor3 = CurrentThemeColor
SelfSaveBtn.Text = "💾 SIMPAN"
SelfSaveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SelfSaveBtn.Font = Enum.Font.GothamBold
SelfSaveBtn.TextSize = 11
SelfSaveBtn.Parent = Sec1
local SelfSaveCorner = Instance.new("UICorner"); SelfSaveCorner.CornerRadius = UDim.new(0, 6); SelfSaveCorner.Parent = SelfSaveBtn
table.insert(ThemeObjects.Backgrounds, SelfSaveBtn)

local SelfResetBtn = Instance.new("TextButton")
SelfResetBtn.Size = UDim2.new(0, 140, 0, 30)
SelfResetBtn.Position = UDim2.new(0, 160, 0, 78)
SelfResetBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
SelfResetBtn.Text = "🔄 RESET"
SelfResetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SelfResetBtn.Font = Enum.Font.GothamBold
SelfResetBtn.TextSize = 11
SelfResetBtn.Parent = Sec1
local SelfResetCorner = Instance.new("UICorner"); SelfResetCorner.CornerRadius = UDim.new(0, 6); SelfResetCorner.Parent = SelfResetBtn

-- Section 2: Spoof others
local Sec2 = Instance.new("Frame")
Sec2.Size = UDim2.new(1, 0, 0, 230)
Sec2.Position = UDim2.new(0, 0, 0, 130)
Sec2.BackgroundColor3 = SecondaryBG
Sec2.BorderSizePixel = 0
Sec2.Parent = SettingsScroll
local Sec2Corner = Instance.new("UICorner"); Sec2Corner.CornerRadius = UDim.new(0, 10); Sec2Corner.Parent = Sec2

local Sec2Title = Instance.new("TextLabel")
Sec2Title.Size = UDim2.new(1, -20, 0, 24)
Sec2Title.Position = UDim2.new(0, 10, 0, 6)
Sec2Title.BackgroundTransparency = 1
Sec2Title.Text = "🎭 SPOOF NAMA USER LAIN (GLOBAL)"
Sec2Title.TextColor3 = Color3.fromRGB(255, 100, 100)
Sec2Title.Font = Enum.Font.GothamBold
Sec2Title.TextSize = 12
Sec2Title.TextXAlignment = Enum.TextXAlignment.Left
Sec2Title.Parent = Sec2

local SpoofInfo = Instance.new("TextLabel")
SpoofInfo.Size = UDim2.new(1, -20, 0, 16)
SpoofInfo.Position = UDim2.new(0, 10, 0, 30)
SpoofInfo.BackgroundTransparency = 1
SpoofInfo.Text = "Isi target (username Roblox/display) + nama palsu"
SpoofInfo.TextColor3 = Color3.fromRGB(180, 180, 190)
SpoofInfo.Font = Enum.Font.Gotham
SpoofInfo.TextSize = 10
SpoofInfo.TextXAlignment = Enum.TextXAlignment.Left
SpoofInfo.Parent = Sec2

local TargetInput = Instance.new("TextBox")
TargetInput.Size = UDim2.new(0.5, -15, 0, 32)
TargetInput.Position = UDim2.new(0, 10, 0, 50)
TargetInput.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
TargetInput.PlaceholderText = "Target (misal: CoDev)"
TargetInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
TargetInput.Text = ""
TargetInput.TextColor3 = Color3.fromRGB(255, 255, 255)
TargetInput.Font = Enum.Font.Gotham
TargetInput.TextSize = 11
TargetInput.TextXAlignment = Enum.TextXAlignment.Left
TargetInput.ClearTextOnFocus = false
TargetInput.Parent = Sec2
local TargetCorner = Instance.new("UICorner"); TargetCorner.CornerRadius = UDim.new(0, 6); TargetCorner.Parent = TargetInput
local TargetPad = Instance.new("UIPadding"); TargetPad.PaddingLeft = UDim.new(0, 8); TargetPad.Parent = TargetInput

local FakeInput = Instance.new("TextBox")
FakeInput.Size = UDim2.new(0.5, -15, 0, 32)
FakeInput.Position = UDim2.new(0.5, 5, 0, 50)
FakeInput.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
FakeInput.PlaceholderText = "Nama palsu"
FakeInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 130)
FakeInput.Text = ""
FakeInput.TextColor3 = Color3.fromRGB(255, 255, 255)
FakeInput.Font = Enum.Font.Gotham
FakeInput.TextSize = 11
FakeInput.TextXAlignment = Enum.TextXAlignment.Left
FakeInput.ClearTextOnFocus = false
FakeInput.Parent = Sec2
local FakeCorner = Instance.new("UICorner"); FakeCorner.CornerRadius = UDim.new(0, 6); FakeCorner.Parent = FakeInput
local FakePad = Instance.new("UIPadding"); FakePad.PaddingLeft = UDim.new(0, 8); FakePad.Parent = FakeInput

local AddSpoofBtn = Instance.new("TextButton")
AddSpoofBtn.Size = UDim2.new(0, 140, 0, 30)
AddSpoofBtn.Position = UDim2.new(0, 10, 0, 90)
AddSpoofBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
AddSpoofBtn.Text = "➕ TAMBAH SPOOF"
AddSpoofBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AddSpoofBtn.Font = Enum.Font.GothamBold
AddSpoofBtn.TextSize = 11
AddSpoofBtn.Parent = Sec2
local AddSpoofCorner = Instance.new("UICorner"); AddSpoofCorner.CornerRadius = UDim.new(0, 6); AddSpoofCorner.Parent = AddSpoofBtn

local ClearAllSpoofBtn = Instance.new("TextButton")
ClearAllSpoofBtn.Size = UDim2.new(0, 140, 0, 30)
ClearAllSpoofBtn.Position = UDim2.new(0, 160, 0, 90)
ClearAllSpoofBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
ClearAllSpoofBtn.Text = "🗑️ HAPUS SEMUA"
ClearAllSpoofBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ClearAllSpoofBtn.Font = Enum.Font.GothamBold
ClearAllSpoofBtn.TextSize = 11
ClearAllSpoofBtn.Parent = Sec2
local ClearAllCorner = Instance.new("UICorner"); ClearAllCorner.CornerRadius = UDim.new(0, 6); ClearAllCorner.Parent = ClearAllSpoofBtn

local SpoofListLabel = Instance.new("TextLabel")
SpoofListLabel.Size = UDim2.new(1, -20, 0, 18)
SpoofListLabel.Position = UDim2.new(0, 10, 0, 130)
SpoofListLabel.BackgroundTransparency = 1
SpoofListLabel.Text = "Spoof aktif: (kosong)"
SpoofListLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
SpoofListLabel.Font = Enum.Font.Gotham
SpoofListLabel.TextSize = 10
SpoofListLabel.TextXAlignment = Enum.TextXAlignment.Left
SpoofListLabel.TextWrapped = true
SpoofListLabel.TextYAlignment = Enum.TextYAlignment.Top
SpoofListLabel.Parent = Sec2

-- Section 3: Current identity info
local Sec3 = Instance.new("Frame")
Sec3.Size = UDim2.new(1, 0, 0, 60)
Sec3.Position = UDim2.new(0, 0, 0, 370)
Sec3.BackgroundColor3 = SecondaryBG
Sec3.BorderSizePixel = 0
Sec3.Parent = SettingsScroll
local Sec3Corner = Instance.new("UICorner"); Sec3Corner.CornerRadius = UDim.new(0, 10); Sec3Corner.Parent = Sec3

local IdentityLabel = Instance.new("TextLabel")
IdentityLabel.Size = UDim2.new(1, -20, 1, 0)
IdentityLabel.Position = UDim2.new(0, 10, 0, 0)
IdentityLabel.BackgroundTransparency = 1
IdentityLabel.Text = "Identity: " .. LocalPlayer.DisplayName
IdentityLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
IdentityLabel.Font = Enum.Font.GothamMedium
IdentityLabel.TextSize = 11
IdentityLabel.TextXAlignment = Enum.TextXAlignment.Left
IdentityLabel.Parent = Sec3

--====================================================
-- CORE UTILITIES
--====================================================
local function createOverheadBubble(player, text)
    if not player or not player.Character or not player.Character:FindFirstChild("Head") then return end
    local head = player.Character.Head
    if head:FindFirstChild("RechatOverhead") then head.RechatOverhead:Destroy() end
    local bb = Instance.new("BillboardGui")
    bb.Name = "RechatOverhead"
    bb.Size = UDim2.new(0, 160, 0, 45)
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.Parent = head
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundColor3 = DarkBG
    f.BackgroundTransparency = 0.1
    f.Parent = bb
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f
    local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Color = CurrentThemeColor; s.Parent = f
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -10, 1, -10)
    l.Position = UDim2.new(0, 5, 0, 5)
    l.BackgroundTransparency = 1
    l.Text = (string.find(text, "roblox.com/asset") or string.find(text, "rbxassetid://") or string.find(text, "rbxthumb://")) and "[Sticker]" or text
    l.TextColor3 = Color3.fromRGB(255, 255, 255)
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 11
    l.TextWrapped = true
    l.Parent = f
    task.delay(4.5, function() if bb and bb.Parent then bb:Destroy() end end)
end

local function assignHoldToCopy(uiObject, textToCopy)
    local holdStart = 0
    local processConnection
    local isAssetMedia = string.find(textToCopy, "roblox.com/asset") ~= nil or string.find(textToCopy, "rbxassetid://") ~= nil or string.find(textToCopy, "rbxthumb://") ~= nil
    if isAssetMedia then return end
    uiObject.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            holdStart = tick()
            local loopRun = true
            task.spawn(function()
                while loopRun and (tick() - holdStart) < 1 do task.wait(0.1) end
                if loopRun and (tick() - holdStart) >= 0.8 then
                    ContextMenu.Position = UDim2.new(0, input.Position.X, 0, input.Position.Y)
                    ContextMenu.Visible = true
                    if processConnection then processConnection:Disconnect() end
                    processConnection = CMCopyBtn.Activated:Connect(function()
                        if setclipboard then setclipboard(textToCopy) end
                        ContextMenu.Visible = false
                        if processConnection then processConnection:Disconnect() end
                    end)
                end
            end)
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then loopRun = false end
            end)
        end
    end)
end

sendNotification = function(senderName, text, userId)
    if NotifGui:FindFirstChild("CurrentNotif") then NotifGui.CurrentNotif:Destroy() end
    local NotifGroup = Instance.new("CanvasGroup")
    NotifGroup.Name = "CurrentNotif"
    NotifGroup.Size = UDim2.new(0, 270, 0, 65)
    NotifGroup.Position = UDim2.new(0, -300, 1, -100)
    NotifGroup.BackgroundColor3 = DarkBG
    NotifGroup.GroupTransparency = 1
    NotifGroup.Parent = NotifGui
    local NCorner = Instance.new("UICorner"); NCorner.CornerRadius = UDim.new(0, 12); NCorner.Parent = NotifGroup
    local NStroke = Instance.new("UIStroke"); NStroke.Thickness = 2; NStroke.Color = CurrentThemeColor; NStroke.Parent = NotifGroup
    local NAvatar = Instance.new("ImageLabel")
    NAvatar.Size = UDim2.new(0, 44, 0, 44)
    NAvatar.Position = UDim2.new(0, 12, 0.5, -22)
    NAvatar.BackgroundColor3 = SecondaryBG
    NAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId or 0) .. "&w=48&h=48"
    NAvatar.Parent = NotifGroup
    local NACorner = Instance.new("UICorner"); NACorner.CornerRadius = UDim.new(1, 0); NACorner.Parent = NAvatar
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
    if string.find(preview, "roblox.com/asset") or string.find(preview, "rbxassetid://") or string.find(preview, "rbxthumb://") then
        preview = "Sent a sticker"
    else
        preview = "Message: " .. preview
    end
    if #preview > 28 then preview = string.sub(preview, 1, 25) .. "..." end
    NText.Text = preview
    NText.TextColor3 = Color3.fromRGB(255, 255, 255)
    NText.Font = Enum.Font.Gotham
    NText.TextSize = 11
    NText.TextXAlignment = Enum.TextXAlignment.Left
    NText.Parent = NotifGroup
    local Sound = Instance.new("Sound")
    Sound.SoundId = NOTIFICATION_SOUND_ID
    Sound.Volume = 1
    Sound.Parent = NotifGroup
    Sound:Play()
    TweenService:Create(NotifGroup, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {GroupTransparency = 0, Position = UDim2.new(0, 15, 1, -100)}):Play()
    task.delay(4, function()
        if NotifGroup and NotifGroup.Parent then
            local fadeOut = TweenService:Create(NotifGroup, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {GroupTransparency = 1, Position = UDim2.new(0, -300, 1, -100)})
            fadeOut:Play()
            fadeOut.Completed:Connect(function() NotifGroup:Destroy() end)
        end
    end)
end

updateChatScroll = function(forceScroll)
    local contentY = UIListLayout.AbsoluteContentSize.Y
    ChatDisplay.CanvasSize = UDim2.new(0, 0, 0, contentY + 45)
    local currentPos = ChatDisplay.CanvasPosition.Y
    local windowH = ChatDisplay.AbsoluteWindowSize.Y
    local maxScroll = math.max(0, contentY + 45 - windowH)
    local isNearBottom = (maxScroll - currentPos) < 60
    if forceScroll or isNearBottom then
        task.defer(function()
            TweenService:Create(ChatDisplay, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CanvasPosition = Vector2.new(0, maxScroll)}):Play()
        end)
    end
end
UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() updateChatScroll(false) end)

addMessageToUI = function(sender, text, userId, isSystem)
    sender = (sender and sender ~= "") and sender or "User"
    text = text or ""

    -- Apply spoof if name matches
    local displaySender = sender
    if SpoofMap[string.lower(sender)] then
        displaySender = SpoofMap[string.lower(sender)]
    end

    local MsgFrame = Instance.new("Frame")
    MsgFrame.Size = UDim2.new(1, 0, 0, 0)
    MsgFrame.AutomaticSize = Enum.AutomaticSize.Y
    MsgFrame.BackgroundTransparency = 1
    MsgFrame.ZIndex = 2
    MsgFrame.Parent = ChatDisplay

    local Padding = Instance.new("UIPadding")
    Padding.PaddingLeft = UDim.new(0, 35)
    Padding.Parent = MsgFrame

    local UIScale = Instance.new("UIScale")
    UIScale.Scale = 0.3
    UIScale.Parent = MsgFrame
    TweenService:Create(UIScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()

    if userId and not isSystem then
        local MiniAvatar = Instance.new("ImageLabel")
        MiniAvatar.Size = UDim2.new(0, 24, 0, 24)
        MiniAvatar.Position = UDim2.new(0, -30, 0, 2)
        MiniAvatar.BackgroundColor3 = SecondaryBG
        MiniAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=48&h=48"
        MiniAvatar.ZIndex = 2
        MiniAvatar.Parent = MsgFrame
        local MACorner = Instance.new("UICorner"); MACorner.CornerRadius = UDim.new(1,0); MACorner.Parent = MiniAvatar
        local matchPlr = Players:GetPlayerByUserId(userId)
        if matchPlr then createOverheadBubble(matchPlr, text) end
    end

    local isImageMessage = string.find(text, "roblox.com/asset") ~= nil or string.find(text, "rbxassetid://") ~= nil or string.find(text, "rbxthumb://") ~= nil
    assignHoldToCopy(MsgFrame, text)

    if isSystem then
        Padding.PaddingLeft = UDim.new(0, 10)
        MsgFrame.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        MsgFrame.BackgroundTransparency = 0.5
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = MsgFrame
        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1, 0, 1, 0)
        Label.AutomaticSize = Enum.AutomaticSize.Y
        Label.BackgroundTransparency = 1
        Label.TextSize = 11
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.TextWrapped = true
        Label.RichText = true
        Label.ZIndex = 2
        Label.Parent = MsgFrame
        Label.TextColor3 = CurrentThemeColor
        table.insert(ThemeObjects.Texts, Label)
        Label.Text = text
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

        local nameHex = getUserColor(userId, displaySender)
        local customRGBRank = RGBRanks[string.lower(displaySender)]

        if customRGBRank then
            task.spawn(function()
                while Label and Label.Parent do
                    local tagHex = Color3.fromHSV((tick() % 3) / 3, 1, 1):ToHex()
                    Label.Text = '<font color="#'..tagHex..'"><b>['..customRGBRank..']</b></font> <font color="'..nameHex..'"><b>' .. displaySender .. '</b></font>:'
                    task.wait(0.08)
                end
            end)
        else
            local matchedRegistryData = nil
            if userId then
                for _, entry in ipairs(ActiveRegistry) do
                    if tostring(entry.Id) == tostring(userId) or string.lower(entry.Name) == string.lower(sender) then
                        matchedRegistryData = entry
                        break
                    end
                end
            end
            if matchedRegistryData then
                local currentTag = matchedRegistryData.Tag
                if ChatBlackTags[currentTag] then
                    Label.Text = '<font color="#000000"><b>['..currentTag..']</b></font> <font color="'..nameHex..'"><b>' .. displaySender .. '</b></font>:'
                else
                    task.spawn(function()
                        while Label and Label.Parent do
                            local hue = (tick() * 0.5) % 1
                            local tagHex = Color3.fromHSV(hue, 1, 1):ToHex()
                            Label.Text = '<font color="#'..tagHex..'"><b>['..currentTag..']</b></font> <font color="'..nameHex..'"><b>' .. displaySender .. '</b></font>:'
                            task.wait(0.08)
                        end
                    end)
                end
            else
                Label.Text = '<font color="'..nameHex..'"><b>' .. displaySender .. '</b></font>:'
            end
        end

        if isImageMessage then
            local SharedImg = Instance.new("ImageLabel")
            SharedImg.Size = UDim2.new(0, 110, 0, 110)
            SharedImg.Position = UDim2.new(0, 0, 0, 20)
            SharedImg.BackgroundColor3 = SecondaryBG
            SharedImg.Image = text
            SharedImg.ScaleType = Enum.ScaleType.Fit
            SharedImg.ZIndex = 2
            SharedImg.Parent = MsgFrame
            local SICorn = Instance.new("UICorner"); SICorn.CornerRadius = UDim.new(0, 8); SICorn.Parent = SharedImg
            local Spacer = Instance.new("Frame")
            Spacer.Size = UDim2.new(1,0,0,135)
            Spacer.BackgroundTransparency = 1
            Spacer.Parent = MsgFrame
        else
            local TextBlock = Instance.new("TextLabel")
            TextBlock.Size = UDim2.new(1, 0, 0, 0)
            TextBlock.Position = UDim2.new(0,0,0,20)
            TextBlock.AutomaticSize = Enum.AutomaticSize.Y
            TextBlock.BackgroundTransparency = 1
            TextBlock.TextSize = 13
            TextBlock.Font = Enum.Font.Gotham
            TextBlock.TextColor3 = Color3.fromRGB(255,255,255)
            TextBlock.TextXAlignment = Enum.TextXAlignment.Left
            TextBlock.TextWrapped = true
            TextBlock.Text = text
            TextBlock.ZIndex = 2
            TextBlock.Parent = MsgFrame
            local Spacer = Instance.new("Frame")
            Spacer.Size = UDim2.new(1,0,0,22)
            Spacer.AutomaticSize = Enum.AutomaticSize.Y
            Spacer.BackgroundTransparency = 1
            Spacer.Parent = MsgFrame
        end
    end

    task.defer(function() updateChatScroll(true) end)
end

sendSecretMessage = function(message, isSystemMsg)
    if message == "" or string.gsub(message, " ", "") == "" then return end

    if not isSystemMsg then
        if (tick() - LastMessageTime) < MESSAGE_COOLDOWN then
            addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> ⚠️ Slow down! Anti-spam.", nil, true)
            return
        end
        LastMessageTime = tick()
    end

    if string.lower(message) == "/help" then
        TextBox.Text = ""
        if setclipboard then setclipboard("mx_Mickey1199_49693") end
        addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Support Discord copied: mx_Mickey1199_49693", nil, true)
        return
    end

    local msgId = "local_" .. tostring(LocalPlayer.UserId) .. "_" .. tostring(math.floor(tick() * 10000))
    renderedMessageIds[msgId] = true

    local sendName = CustomUsername or LocalPlayer.DisplayName or LocalPlayer.Name

    if isSystemMsg then
        addMessageToUI(nil, message, nil, true)
    else
        addMessageToUI(sendName, message, LocalPlayer.UserId, false)
    end
    TextBox.Text = ""

    local payload = HttpService:JSONEncode({
        Sender = isSystemMsg and "SYSTEM" or sendName,
        Text = message,
        Timestamp = os.time(),
        UserId = isSystemMsg and 0 or LocalPlayer.UserId,
        IsSystem = isSystemMsg or false
    })

    task.spawn(function()
        pcall(function()
            local putUrl = string.gsub(FirebaseURL, ".json", "/" .. msgId .. ".json")
            request_func({
                Url = putUrl,
                Method = "PUT",
                Headers = {["Content-Type"] = "application/json"},
                Body = payload
            })
        end)
    end)
end

--====================================================
-- FIREBASE POLLERS (NO CONTINUE)
--====================================================
local function refreshSpoofListUI()
    local keys = {}
    for k, v in pairs(SpoofMap) do
        table.insert(keys, k .. " → " .. v)
    end
    if #keys == 0 then
        SpoofListLabel.Text = "Spoof aktif: (kosong)"
    else
        SpoofListLabel.Text = "Spoof aktif:\n" .. table.concat(keys, "\n")
    end
end

startFirebasePoller = function()
    task.spawn(function()
        local lastSeenIds = {}
        while true do
            task.wait(1.5)
            local ok, res = pcall(function()
                return request_func({ Url = FirebaseURL, Method = "GET" })
            end)
            if ok and res and res.StatusCode == 200 and res.Body ~= "null" then
                local success, decoded = pcall(function()
                    return HttpService:JSONDecode(res.Body)
                end)
                if success and type(decoded) == "table" then
                    local incoming = {}
                    for msgId, data in pairs(decoded) do
                        if type(data) == "table" and data.Text then
                            table.insert(incoming, {Id = msgId, Data = data})
                        end
                    end
                    table.sort(incoming, function(a, b)
                        return (a.Data.Timestamp or 0) < (b.Data.Timestamp or 0)
                    end)
                    for _, pack in ipairs(incoming) do
                        local msgId = pack.Id
                        local data = pack.Data
                        if not lastSeenIds[msgId] and not renderedMessageIds[msgId] then
                            lastSeenIds[msgId] = true
                            renderedMessageIds[msgId] = true
                            local isOwn = (data.UserId == LocalPlayer.UserId) and not data.IsSystem
                            if not isOwn then
                                if data.IsSystem then
                                    addMessageToUI(nil, data.Text, nil, true)
                                else
                                    addMessageToUI(data.Sender, data.Text, data.UserId, false)
                                    sendNotification(data.Sender, data.Text, data.UserId)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

local function startSpoofPoller()
    task.spawn(function()
        while true do
            task.wait(2)
            local ok, res = pcall(function()
                return request_func({ Url = FirebaseSpoofURL, Method = "GET" })
            end)
            if ok and res and res.StatusCode == 200 and res.Body ~= "null" then
                local success, decoded = pcall(function()
                    return HttpService:JSONDecode(res.Body)
                end)
                if success and type(decoded) == "table" then
                    SpoofMap = {}
                    for target, fake in pairs(decoded) do
                        if type(fake) == "string" then
                            SpoofMap[string.lower(target)] = fake
                        end
                    end
                    refreshSpoofListUI()
                end
            end
        end
    end)
end

--====================================================
-- STICKERS
--====================================================
local StickerOpened = false
for i, id in ipairs(baseStickers) do
    local StkBtn = Instance.new("ImageButton")
    StkBtn.Image = id
    StkBtn.BackgroundColor3 = SecondaryBG
    StkBtn.ScaleType = Enum.ScaleType.Fit
    StkBtn.ZIndex = 50
    StkBtn.Parent = StickerLayout.Parent
    local SBCorn = Instance.new("UICorner"); SBCorn.CornerRadius = UDim.new(0, 6); SBCorn.Parent = StkBtn
    StkBtn.Activated:Connect(function()
        StickerOpened = false
        local closeTween = TweenService:Create(StickerPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(0, 15, 1, 10)})
        closeTween:Play()
        closeTween.Completed:Connect(function() if not StickerOpened then StickerPanel.Visible = false end end)
        sendSecretMessage(id)
    end)
end
task.delay(0.1, function() StickerScroller.CanvasSize = UDim2.new(0, 0, 0, StickerLayout.AbsoluteContentSize.Y + 15) end)

ImageMenuBtn.Activated:Connect(function()
    if not StickerOpened then
        StickerOpened = true
        StickerPanel.Visible = true
        StickerPanel.Position = UDim2.new(0, 15, 1, 10)
        TweenService:Create(StickerPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 15, 1, -238)}):Play()
    else
        StickerOpened = false
        local closeTween = TweenService:Create(StickerPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(0, 15, 1, 10)})
        closeTween:Play()
        closeTween.Completed:Connect(function() if not StickerOpened then StickerPanel.Visible = false end end)
    end
end)

--====================================================
-- SETTINGS EVENTS
--====================================================
SelfSaveBtn.Activated:Connect(function()
    local input = SelfInput.Text
    if input ~= "" then
        CustomUsername = input
        IdentityLabel.Text = "Identity: " .. input
        addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Username diset ke: <b>" .. input .. "</b>", nil, true)
    end
end)

SelfResetBtn.Activated:Connect(function()
    CustomUsername = nil
    SelfInput.Text = ""
    IdentityLabel.Text = "Identity: " .. LocalPlayer.DisplayName
    addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Username direset ke nama Roblox asli.", nil, true)
end)

AddSpoofBtn.Activated:Connect(function()
    local target = string.lower(TargetInput.Text)
    local fake = FakeInput.Text
    if target ~= "" and fake ~= "" then
        SpoofMap[target] = fake
        refreshSpoofListUI()
        task.spawn(function()
            pcall(function()
                local url = string.gsub(FirebaseSpoofURL, ".json", "/" .. HttpService:UrlEncode(target) .. ".json")
                request_func({
                    Url = url,
                    Method = "PUT",
                    Headers = {["Content-Type"] = "application/json"},
                    Body = HttpService:JSONEncode(fake)
                })
            end)
        end)
        addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Spoof ditambah: <b>" .. target .. "</b> → <b>" .. fake .. "</b>", nil, true)
        TargetInput.Text = ""
        FakeInput.Text = ""
    end
end)

ClearAllSpoofBtn.Activated:Connect(function()
    SpoofMap = {}
    refreshSpoofListUI()
    task.spawn(function()
        pcall(function()
            request_func({
                Url = FirebaseSpoofURL,
                Method = "PUT",
                Headers = {["Content-Type"] = "application/json"},
                Body = "null"
            })
        end)
    end)
    addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Semua spoof dihapus.", nil, true)
end)

--====================================================
-- TAB SWITCH
--====================================================
local function SwitchTab(tab)
    ChatTabBtn.TextColor3 = (tab == "Chat") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    SettingsTabBtn.TextColor3 = (tab == "Settings") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    ChatContentFrame.Visible = (tab == "Chat")
    SettingsContentFrame.Visible = (tab == "Settings")
end
ChatTabBtn.Activated:Connect(function() SwitchTab("Chat") end)
SettingsTabBtn.Activated:Connect(function() SwitchTab("Settings") end)

--====================================================
-- SEND EVENTS
--====================================================
SendBtn.Activated:Connect(function() sendSecretMessage(TextBox.Text) end)
TextBox.FocusLost:Connect(function(ep) if ep then sendSecretMessage(TextBox.Text) end end)

--====================================================
-- STARTUP
--====================================================
IsFullyLoaded = true
addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Riser Chat connected. Server: " .. CurrentServerId, nil, true)
startFirebasePoller()
startSpoofPoller()
