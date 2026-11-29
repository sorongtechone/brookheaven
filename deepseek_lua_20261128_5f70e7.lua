-- Delta Executor: RISER RECHAT (V63 - FIXED CHAT + NOTIF + AUTOSCROLL)
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local PlayerName = LocalPlayer.DisplayName or LocalPlayer.Name
local UserId = LocalPlayer.UserId
local ScriptStartTime = os.time()

-- [[ CONFIGURABLE SOUND TEMPLATES ]] --
local PHONK_ID = "rbxassetid://93202214051700"
local MUSIC_VOLUME = 0.65
local NOTIFICATION_SOUND_ID = "rbxassetid://131661992591924"
local TOGGLE_SOUND_ID = "rbxassetid://12221967195"

-- STATE MANAGEMENT
local IsFullyLoaded = false
local uiToggled = true
local renderedMessageIds = {}
local CurrentThemeColor = Color3.fromRGB(255, 20, 147)
local DarkBG = Color3.fromRGB(18, 18, 24)
local SecondaryBG = Color3.fromRGB(28, 28, 36)

-- SPAM PREVENTION
local LastMessageTime = 0
local MESSAGE_COOLDOWN = 1.5

-- SERVER-SPECIFIC CHAT CHANNEL
local CurrentServerId = (game.JobId ~= "" and game.JobId) or "StudioLocalServer"
local FirebaseURL = "https://riserchat-b8295-default-rtdb.asia-southeast1.firebasedatabase.app/SecretChat_" .. CurrentServerId .. ".json"
local FirebaseTypingURL = "https://riserchat-b8295-default-rtdb.asia-southeast1.firebasedatabase.app/SecretTyping_" .. CurrentServerId .. ".json"

-- SCRIPTBLOX PAGINATION STATE
local CurrentScriptbloxPage = 1
local CurrentScriptbloxQuery = ""

-- ADMIN USERS
local AdminUsers = {
    ["ARNAVKAGULAAM8"] = true,
    ["MA5IABAAP"] = true,
    ["_.4rnav_1xkzZ"] = true,
    ["CoDev"] = true
}

-- DYNAMIC RGB TAG TRACKER
local RGBRanks = {}

local ChatBlackTags = {
    ["BATMAN"] = true
}

-- HELPER: DRAGGABLE
local function MakeDraggable(frame, handleFrame)
    local dragging = false
    local dragInput, dragStart, startPos
    local dragHandle = handleFrame or frame
    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    dragHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

--====================================================
-- 1. INSTALOAD LOADING SYSTEM
--====================================================
local TargetGui = CoreGui
if not TargetGui or not pcall(function() local x = TargetGui.Name end) then
    TargetGui = PlayerGui
end

if TargetGui:FindFirstChild("InstaLoad_System") then
    TargetGui:FindFirstChild("InstaLoad_System"):Destroy()
end

local LoadScreenGui = Instance.new("ScreenGui")
LoadScreenGui.Name = "InstaLoad_System"
LoadScreenGui.Parent = TargetGui
LoadScreenGui.IgnoreGuiInset = true

local BgMusic = Instance.new("Sound")
BgMusic.Name = "LoadMusic"
BgMusic.SoundId = PHONK_ID
BgMusic.Volume = MUSIC_VOLUME
BgMusic.Looped = true
BgMusic.Parent = LoadScreenGui
BgMusic:Play()

local Blur = Instance.new("BlurEffect")
Blur.Size = 0
Blur.Parent = Lighting

local Overlay = Instance.new("Frame")
Overlay.Size = UDim2.new(1, 0, 1, 0)
Overlay.BackgroundColor3 = Color3.fromRGB(3, 1, 5)
Overlay.BackgroundTransparency = 1
Overlay.Parent = LoadScreenGui

local HaxCredits = Instance.new("TextLabel")
HaxCredits.Name = "HackerCredits"
HaxCredits.Size = UDim2.new(0, 250, 0, 25)
HaxCredits.Position = UDim2.new(0, 15, 0, 15)
HaxCredits.BackgroundTransparency = 1
HaxCredits.Text = "> MADE BY RISER"
HaxCredits.TextColor3 = Color3.fromRGB(170, 0, 255)
HaxCredits.Font = Enum.Font.Code
HaxCredits.TextSize = 13
HaxCredits.TextXAlignment = Enum.TextXAlignment.Left
HaxCredits.ZIndex = 5
HaxCredits.Parent = LoadScreenGui

task.spawn(function()
    while task.wait(0.5) do
        if not HaxCredits or not HaxCredits.Parent then break end
        HaxCredits.Text = "> MADE BY RISER_"
        task.wait(0.3)
        HaxCredits.Text = "> MADE BY RISER "
    end
end)

local BackGlow = Instance.new("Frame")
BackGlow.Size = UDim2.new(0, 470, 0, 270)
BackGlow.Position = UDim2.new(0.5, -235, 0.5, -135)
BackGlow.BackgroundColor3 = Color3.fromRGB(100, 0, 220)
BackGlow.BackgroundTransparency = 0.95
BackGlow.BorderSizePixel = 0
BackGlow.Parent = LoadScreenGui

local GlowCorner = Instance.new("UICorner")
GlowCorner.CornerRadius = UDim.new(0.25, 0)
GlowCorner.Parent = BackGlow

local GlowStroke = Instance.new("UIStroke")
GlowStroke.Thickness = 6
GlowStroke.Transparency = 0.6
GlowStroke.Color = Color3.fromRGB(130, 0, 255)
GlowStroke.Parent = BackGlow

local LoadingFrame = Instance.new("Frame")
LoadingFrame.Size = UDim2.new(0, 450, 0, 250)
LoadingFrame.Position = UDim2.new(0.5, -225, 0.5, -125)
LoadingFrame.BackgroundColor3 = Color3.fromRGB(10, 6, 14)
LoadingFrame.BackgroundTransparency = 0.35
LoadingFrame.BorderSizePixel = 0
LoadingFrame.ClipsDescendants = true
LoadingFrame.Parent = LoadScreenGui

local LoadingCorner = Instance.new("UICorner")
LoadingCorner.CornerRadius = UDim.new(0.25, 0)
LoadingCorner.Parent = LoadingFrame

local LoadingStroke = Instance.new("UIStroke")
LoadingStroke.Thickness = 3.5
LoadingStroke.Color = Color3.fromRGB(130, 0, 255)
LoadingStroke.Parent = LoadingFrame

local InnerGlassBorder = Instance.new("UIStroke")
InnerGlassBorder.Thickness = 1
InnerGlassBorder.Color = Color3.fromRGB(200, 100, 255)
InnerGlassBorder.Transparency = 0.85
InnerGlassBorder.Parent = LoadingFrame

local UIGradient = Instance.new("UIGradient")
UIGradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 10, 30)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 5, 15))
}
UIGradient.Rotation = 45
UIGradient.Parent = LoadingFrame

local function createPurpleBubble()
    local bubble = Instance.new("TextLabel")
    bubble.Name = "GlassBubble"
    local size = math.random(12, 22)
    bubble.Size = UDim2.new(0, size, 0, size)
    bubble.Position = UDim2.new(math.random(5, 95)/100, 0, 1.05, 0)
    bubble.BackgroundTransparency = 1
    bubble.Text = "●"
    bubble.Font = Enum.Font.GothamBold
    bubble.TextSize = size
    bubble.TextColor3 = Color3.fromRGB(140, 20, 220)
    bubble.TextTransparency = 0.65
    bubble.ZIndex = 2
    bubble.Parent = LoadingFrame
    local speed = math.random(3, 5)
    TweenService:Create(bubble, TweenInfo.new(speed, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = UDim2.new(bubble.Position.X.Scale, 0, -0.2, 0),
        TextTransparency = 1
    }):Play()
    Debris:AddItem(bubble, speed + 0.2)
end

task.spawn(function()
    while task.wait(0.4) do
        if not LoadingFrame or not LoadingFrame.Parent then break end
        createPurpleBubble()
    end
end)

local AvatarFrame = Instance.new("Frame")
AvatarFrame.Size = UDim2.new(0, 70, 0, 70)
AvatarFrame.Position = UDim2.new(0.5, -35, 0, 20)
AvatarFrame.BackgroundColor3 = Color3.fromRGB(15, 10, 25)
AvatarFrame.BorderSizePixel = 0
AvatarFrame.ZIndex = 3
AvatarFrame.Parent = LoadingFrame

local AvatarCorner = Instance.new("UICorner")
AvatarCorner.CornerRadius = UDim.new(1, 0)
AvatarCorner.Parent = AvatarFrame

local AvatarStroke = Instance.new("UIStroke")
AvatarStroke.Thickness = 2.5
AvatarStroke.Color = Color3.fromRGB(130, 0, 255)
AvatarStroke.Parent = AvatarFrame

local AvatarImage = Instance.new("ImageLabel")
AvatarImage.Size = UDim2.new(1, -4, 1, -4)
AvatarImage.Position = UDim2.new(0, 2, 0, 2)
AvatarImage.BackgroundTransparency = 1
AvatarImage.ImageTransparency = 0
AvatarImage.ZIndex = 3
AvatarImage.Parent = AvatarFrame

task.spawn(function()
    local success, thumb = pcall(function()
        return Players:GetUserThumbnailAsync(UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
    end)
    if success then AvatarImage.Image = thumb end
end)

local ImageCorner = Instance.new("UICorner")
ImageCorner.CornerRadius = UDim.new(1, 0)
ImageCorner.Parent = AvatarImage

local LoadTitle = Instance.new("TextLabel")
LoadTitle.Size = UDim2.new(1, 0, 0.25, 0)
LoadTitle.Position = UDim2.new(0, 0, 0.42, 0)
LoadTitle.Text = "RISER CHAT"
LoadTitle.TextColor3 = Color3.fromRGB(245, 240, 255)
LoadTitle.TextSize = 28
LoadTitle.Font = Enum.Font.GothamBold
LoadTitle.BackgroundTransparency = 1
LoadTitle.TextStrokeTransparency = 0.75
LoadTitle.TextStrokeColor3 = Color3.fromRGB(30, 0, 50)
LoadTitle.ZIndex = 3
LoadTitle.Parent = LoadingFrame

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, 0, 0.15, 0)
Status.Position = UDim2.new(0, 0, 0.72, 0)
Status.Text = ""
Status.TextColor3 = Color3.fromRGB(180, 40, 255)
Status.TextSize = 13
Status.Font = Enum.Font.Code
Status.BackgroundTransparency = 1
Status.TextStrokeTransparency = 0.8
Status.ZIndex = 3
Status.Parent = LoadingFrame

local SOUND_MODE = "DOMAIN"
local function playCoreSfx(assetPath, pitch, vol)
    local s = Instance.new("Sound")
    s.SoundId = assetPath
    s.Volume = vol or 0.5
    s.Pitch = pitch or 1
    s.Parent = LoadScreenGui
    s:Play()
    Debris:AddItem(s, 3)
end

local rgbConnection
local function startSamuraiGlow()
    local wave = 0
    rgbConnection = RunService.Heartbeat:Connect(function(deltaTime)
        wave = (wave + deltaTime * 2) % (math.pi * 2)
        local pulseIntensity = 140 + (math.sin(wave) * 50)
        local samuraiPurple = Color3.fromRGB(pulseIntensity, 20, pulseIntensity + 40)
        LoadingStroke.Color = samuraiPurple
        GlowStroke.Color = samuraiPurple
        AvatarStroke.Color = samuraiPurple
    end)
end

local function typeWrite(label, text, speed)
    label.Text = ""
    for i = 1, #text do
        label.Text = string.sub(text, 1, i)
        if i % 2 == 0 then
            playCoreSfx("rbxasset://sounds/action_click.mp3", (SOUND_MODE == "DOMAIN" and 0.7 or 2.2), 0.3)
        end
        task.wait(speed or 0.04)
    end
end

--====================================================
-- 2. GLOBAL CONFIGS
--====================================================
local LightColors = {"#FF8C8C", "#8CFF8C", "#D28CFF", "#FFFFFF", "#8CE6FF"}
local function getUserColor(uId, sName)
    local num = uId or (sName and #sName) or 1
    return LightColors[(num % #LightColors) + 1]
end

local AvailableThemes = {
    {Name = "Riser Pink", Color = Color3.fromRGB(255, 20, 147)},
    {Name = "Ruby Red", Color = Color3.fromRGB(220, 20, 60)},
    {Name = "Crimson", Color = Color3.fromRGB(180, 0, 0)},
    {Name = "Sunset", Color = Color3.fromRGB(255, 80, 0)},
    {Name = "Orange", Color = Color3.fromRGB(255, 140, 0)},
    {Name = "Gold", Color = Color3.fromRGB(255, 215, 0)},
    {Name = "Lime", Color = Color3.fromRGB(50, 205, 50)},
    {Name = "Neon Green", Color = Color3.fromRGB(57, 255, 20)},
    {Name = "Teal", Color = Color3.fromRGB(0, 128, 128)},
    {Name = "Cyan", Color = Color3.fromRGB(0, 255, 255)},
    {Name = "Royal Blue", Color = Color3.fromRGB(65, 105, 225)},
    {Name = "Neon Purple", Color = Color3.fromRGB(176, 38, 255)},
    {Name = "White", Color = Color3.fromRGB(255, 255, 255)}
}

local TagColors = {
    ["CREATOR"]   = "#00FFFF", ["DEVELOPER"] = "#FF0000", ["VIP"] = "#FF0000",
    ["ADMIN"] = "#FF4500", ["STEPDADDY"] = "#A832A8", ["LEGEND"] = "#FFFF00",
    ["STAR"] = "#E6E6FA", ["SIGMA"] = "#00FF00", ["KING"] = "#FFD700",
    ["BADMOSH"] = "#FF1493", ["Youtuber"] = "#FF0000", ["BATMAN"] = "#000000",
    ["ERROR"] = "#FF0000", ["MYSTICAL"] = "#800080", ["PREMIUM"] = "#FFD700",
    ["NINJA"] = "#FF0000", ["RANK2"] = "#FF4500", ["RANK3"] = "#FF8C00",
    ["RANK4"] = "#FFD700", ["RANK5"] = "#ADFF2F", ["RANK6"] = "#00FF00",
    ["RANK7"] = "#00FA9A", ["RANK8"] = "#00CED1", ["RANK9"] = "#1E90FF",
    ["RANK10"] = "#4169E1", ["RANK11"] = "#8A2BE2", ["RANK12"] = "#9400D3",
    ["RANK13"] = "#FF00FF", ["RANK14"] = "#FF1493", ["RANK15"] = "#DC143C",
    ["RANK16"] = "#B22222", ["RANK17"] = "#A0522D", ["RANK18"] = "#DAA520",
    ["RANK19"] = "#B8860B", ["RANK20"] = "#808000"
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
    {Name = "RxOxToNx_OGxLEO", Display = "RxOxToNx_OGxLEO", Id = 10880649752, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "NxTxCURSE_RaNu", Display = "NxTxCURSE_RaNu", Id = 11274486767, Score = 0, Followers = 0, Tag = "STAR"},
    {Name = "S4SHWAT", Display = "S4SHWAT", Id = 8666600691, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "HvX_SCORP1ONxR3NUX", Display = "HvX_SCORP1ONxR3NUX", Id = 5145605917, Score = 0, Followers = 0, Tag = "SIGMA"},
    {Name = "HvXxCvX_Harshhhhh", Display = "HvXxCvX_Harshhhhh", Id = 9556874244, Score = 0, Followers = 0, Tag = "ERROR"},
    {Name = "DvS_Ajju", Display = "DvS_Ajju", Id = 8236710341, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "DIVINE_xCREATOR_WOLF", Display = "DIVINE_xCREATOR_WOLF", Id = 10764881681, Score = 0, Followers = 0, Tag = "LEGEND"},
    {Name = "FORBID_ALT", Display = "FORBID_ALT", Id = 9685313117, Score = 0, Followers = 0, Tag = "STEPDADDY"},
    {Name = "Z4R_FOUNDERxZAFAR", Display = "Z4R_FOUNDERxZAFAR", Id = 10453676644, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "xCreaToR_DaMieN", Display = "xCreaToR_DaMieN", Id = 10663588285, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "LUC1FER", Display = "LUC1FER", Id = 8504755563, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "AsHlEY", Display = "AsHlEY", Id = 5865704901, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "D4RKxDIVINE_WINTER", Display = "D4RKxDIVINE_WINTER", Id = 9771367595, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "ShyaagyaDhriyaKo", Display = "ShyaagyaDhriyaKo", Id = 7157754394, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "NICKEY_QUITTED", Display = "NICKEY_QUITTED", Id = 8102003869, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "QUOTTEDxROBLOX_4EVER", Display = "QUITTEDxROBLOX_4EVER", Id = 8782628706, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "RealYoGodLike", Display = "RealYoGodLike", Id = 8430389887, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "JALPARI", Display = "JALPARI", Id = 9687922210, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "ADI_ONPassIoN", Display = "ADI_ONPassIoN", Id = 8650724661, Score = 0, Followers = 0, Tag = "PREMIUM"},
    {Name = "Quitted_JaMaL", Display = "Quitted_JaMaL", Id = 10118462683, Score = 0, Followers = 0, Tag = "STAR"},
    {Name = "Quitted_Legend", Display = "Quitted_Legend", Id = 10960544297, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "ANIL", Display = "ANIL", Id = 8303418617, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "R1cKY", Display = "R1cKY", Id = 4667778680, Score = 0, Followers = 0, Tag = "ERROR"},
    {Name = "FORB1D", Display = "FORB1D", Id = 5268582022, Score = 0, Followers = 0, Tag = "FORBIDDEN"},
    {Name = "AASHIE", Display = "AASHIE", Id = 7601816845, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "VEXORxCREATOR_LEGEND", Display = "VEXORxCREATOR_LEGEND", Id = 8479850482, Score = 0, Followers = 0, Tag = "STEPDADDY"},
    {Name = "RBLSxCREATORxPRQNJAL", Display = "RBLSxCREATORxPRANJAL", Id = 4616835708, Score = 0, Followers = 0, Tag = "VIP"},
    {Name = "Empty_Slot_33", Display = "DIVINE_KAIDO", Id = 3904069341, Score = 0, Followers = 0, Tag = "MYSTICAL"}
}

local StickerRegistry = {}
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
    "rbxthumb://type=Asset&id=15995320422&w=420&h=420",
    "rbxthumb://type=Asset&id=97531898393056&w=420&h=420",
    "rbxthumb://type=Asset&id=140080676995337&w=420&h=420",
    "rbxthumb://type=Asset&id=85186927570541&w=420&h=420",
    "rbxthumb://type=Asset&id=104982476854875&w=420&h=420",
    "rbxthumb://type=Asset&id=75855310731142&w=420&h=420",
    "rbxthumb://type=Asset&id=15770267559&w=420&h=420",
    "rbxthumb://type=Asset&id=5018114793&w=420&h=420",
    "rbxthumb://type=Asset&id=15286481424&w=420&h=420",
    "rbxthumb://type=Asset&id=128344314510489&w=420&h=420",
    "rbxthumb://type=Asset&id=136067952747541&w=420&h=420",
    "rbxthumb://type=Asset&id=99958778133344&w=420&h=420",
    "rbxthumb://type=Asset&id=119529499&w=420&h=420",
    "rbxthumb://type=Asset&id=87410449404372&w=420&h=420"
}
for i = 1, #baseStickers do
    table.insert(StickerRegistry, { Name = "Sticker Slot " .. i, ID = baseStickers[i] })
end

local ThemeObjects = { Backgrounds = {}, Strokes = {}, Texts = {} }

-- [[ FORWARD DECLARATIONS - FIX NIL CALLS ]] --
local sendBigWhiteNotification
local sendNotification
local addMessageToUI
local sendSecretMessage
local buildLeaderboard
local updateChatScroll
local startFirebasePoller
local broadcastJoinMessage

-- Interceptor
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
-- 3. ROLEPLAY IDENTITY
--====================================================
local RE = ReplicatedStorage:WaitForChild("RE", 5)
if RE then
    local NameRemote = RE:WaitForChild("1RPNam1eTex1t", 5)
    local ColorRemote = RE:WaitForChild("1RPNam1eColo1r", 5)
    if NameRemote and ColorRemote then
        task.spawn(function()
            task.wait(1)
            pcall(function()
                NameRemote:FireServer("RolePlayName"," 〲ʀɪꜱᴇʀ ʀᴇᴄʜᴀᴛ 〲")
                NameRemote:FireServer("RolePlayBio"," ︵‿WELCOME DEAR, "..string.upper(LocalPlayer.DisplayName or LocalPlayer.Name))
            end)
            while true do
                local c = Color3.fromHSV(tick()%5/5,1,1)
                pcall(function()
                    ColorRemote:FireServer("PickingRPNameColor",c)
                    ColorRemote:FireServer("PickingRPBioColor",c)
                end)
                task.wait(0.1)
            end
        end)
    end
end
--====================================================
-- 4. PRIMARY UI CONSTRUCT
--====================================================
if CoreGui:FindFirstChild("SecretGlobalChat") then CoreGui:FindFirstChild("SecretGlobalChat"):Destroy() end
if CoreGui:FindFirstChild("SecretGlobalChat_Notifs") then CoreGui:FindFirstChild("SecretGlobalChat_Notifs"):Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SecretGlobalChat"
ScreenGui.Parent = CoreGui
ScreenGui.ResetOnSpawn = false
ScreenGui.Enabled = false

local NotifGui = Instance.new("ScreenGui")
NotifGui.Name = "SecretGlobalChat_Notifs"
NotifGui.Parent = CoreGui
NotifGui.ResetOnSpawn = false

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
pcall(function() TopIcon.Selectable = false end)
TopIcon.Parent = VerticalToggle

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(1, 0, 1, -45)
ToggleButton.Position = UDim2.new(0, 0, 0, 45)
ToggleButton.BackgroundTransparency = 1
ToggleButton.Text = "C\nA\nT"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 16
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.Parent = VerticalToggle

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
    if not gp and i.KeyCode == Enum.KeyCode.X then
        toggleMenu()
    end
end)

local ContextMenu = Instance.new("Frame")
ContextMenu.Size = UDim2.new(0, 130, 0, 35)
ContextMenu.BackgroundColor3 = SecondaryBG
ContextMenu.BorderSizePixel = 0
ContextMenu.Visible = false
ContextMenu.ZIndex = 100
ContextMenu.Parent = ScreenGui

local CMCorn = Instance.new("UICorner")
CMCorn.CornerRadius = UDim.new(0, 6)
CMCorn.Parent = ContextMenu

local CMStroke = Instance.new("UIStroke")
CMStroke.Thickness = 1
CMStroke.Color = CurrentThemeColor
CMStroke.Parent = ContextMenu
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

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 45)
Header.BackgroundTransparency = 1
Header.ZIndex = 3
Header.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.22, 0, 1, 0)
Title.Position = UDim2.new(0, 8, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "RISER CHAT "
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 11
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = Header

local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(0, 345, 0, 30)
TabContainer.Position = UDim2.new(1, -350, 0, 7)
TabContainer.BackgroundColor3 = SecondaryBG
TabContainer.ZIndex = 3
TabContainer.Parent = Header

local TCInfo = Instance.new("UICorner")
TCInfo.CornerRadius = UDim.new(0,8)
TCInfo.Parent = TabContainer

local ChatTabBtn = Instance.new("TextButton")
ChatTabBtn.Size = UDim2.new(0.20, 0, 1, 0)
ChatTabBtn.BackgroundTransparency = 1
ChatTabBtn.Text = "CHAT"
ChatTabBtn.TextColor3 = CurrentThemeColor
ChatTabBtn.Font = Enum.Font.GothamBold
ChatTabBtn.TextSize = 8
ChatTabBtn.ZIndex = 50
ChatTabBtn.Parent = TabContainer

local ThemeTabBtn = Instance.new("TextButton")
ThemeTabBtn.Size = UDim2.new(0.20, 0, 1, 0)
ThemeTabBtn.Position = UDim2.new(0.20, 0, 0, 0)
ThemeTabBtn.BackgroundTransparency = 1
ThemeTabBtn.Text = "THEME"
ThemeTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
ThemeTabBtn.Font = Enum.Font.GothamBold
ThemeTabBtn.TextSize = 8
ThemeTabBtn.ZIndex = 50
ThemeTabBtn.Parent = TabContainer

local GalleryTabBtn = Instance.new("TextButton")
GalleryTabBtn.Size = UDim2.new(0.20, 0, 1, 0)
GalleryTabBtn.Position = UDim2.new(0.40, 0, 0, 0)
GalleryTabBtn.BackgroundTransparency = 1
GalleryTabBtn.Text = "GALLERY"
GalleryTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
GalleryTabBtn.Font = Enum.Font.GothamBold
GalleryTabBtn.TextSize = 8
GalleryTabBtn.ZIndex = 50
GalleryTabBtn.Parent = TabContainer

local TopTabBtn = Instance.new("TextButton")
TopTabBtn.Size = UDim2.new(0.18, 0, 1, 0)
TopTabBtn.Position = UDim2.new(0.60, 0, 0, 0)
TopTabBtn.BackgroundTransparency = 1
TopTabBtn.Text = "TOP"
TopTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
TopTabBtn.Font = Enum.Font.GothamBold
TopTabBtn.TextSize = 8
TopTabBtn.ZIndex = 50
TopTabBtn.Parent = TabContainer

local ScriptBloxTabBtn = Instance.new("TextButton")
ScriptBloxTabBtn.Size = UDim2.new(0.22, 0, 1, 0)
ScriptBloxTabBtn.Position = UDim2.new(0.78, 0, 0, 0)
ScriptBloxTabBtn.BackgroundTransparency = 1
ScriptBloxTabBtn.Text = "SCRIPTBLOX"
ScriptBloxTabBtn.TextColor3 = Color3.fromRGB(150, 150, 160)
ScriptBloxTabBtn.Font = Enum.Font.GothamBold
ScriptBloxTabBtn.TextSize = 8
ScriptBloxTabBtn.ZIndex = 50
ScriptBloxTabBtn.Parent = TabContainer

--====================================================
-- 5. TAB CONTENT FRAMES
--====================================================
local ChatContentFrame = Instance.new("Frame", MainFrame)
ChatContentFrame.Size = UDim2.new(1, 0, 1, -45)
ChatContentFrame.Position = UDim2.new(0, 0, 0, 45)
ChatContentFrame.BackgroundTransparency = 1

local GalleryContentFrame = Instance.new("Frame", MainFrame)
GalleryContentFrame.Size = UDim2.new(1, 0, 1, -45)
GalleryContentFrame.Position = UDim2.new(0, 0, 0, 45)
GalleryContentFrame.BackgroundTransparency = 1
GalleryContentFrame.Visible = false

local GalleryContent = Instance.new("Frame")
GalleryContent.Size = UDim2.new(1, -30, 1, -20)
GalleryContent.Position = UDim2.new(0, 15, 0, 10)
GalleryContent.BackgroundTransparency = 1
GalleryContent.Parent = GalleryContentFrame

local GalLabel = Instance.new("TextLabel")
GalLabel.Size = UDim2.new(1, 0, 0, 20)
GalLabel.Position = UDim2.new(0, 0, 0, 0)
GalLabel.Text = "IMAGE PREVIEW"
GalLabel.Font = Enum.Font.GothamBold
GalLabel.TextColor3 = Color3.fromRGB(200,200,200)
GalLabel.TextSize = 12
GalLabel.BackgroundTransparency = 1
GalLabel.Parent = GalleryContent

local ImagePreview = Instance.new("ImageLabel")
ImagePreview.Size = UDim2.new(0,160,0,160)
ImagePreview.Position = UDim2.new(0.5,-80,0,30)
ImagePreview.BackgroundColor3 = SecondaryBG
ImagePreview.Image = "rbxassetid://0"
ImagePreview.ScaleType = Enum.ScaleType.Fit
ImagePreview.Parent = GalleryContent

local IPCorner = Instance.new("UICorner")
IPCorner.CornerRadius = UDim.new(0,10)
IPCorner.Parent = ImagePreview

local IPStroke = Instance.new("UIStroke")
IPStroke.Thickness = 2
IPStroke.Color = CurrentThemeColor
IPStroke.Parent = ImagePreview
table.insert(ThemeObjects.Strokes, IPStroke)

local UrlInput = Instance.new("TextBox")
UrlInput.Size = UDim2.new(1,-40,0,35)
UrlInput.Position = UDim2.new(0,20,0,210)
UrlInput.BackgroundColor3 = Color3.fromRGB(12,12,16)
UrlInput.PlaceholderText = "Paste Image URL / rbxassetid here..."
UrlInput.Text = ""
UrlInput.TextColor3 = Color3.fromRGB(255,255,255)
UrlInput.Font = Enum.Font.Gotham
UrlInput.TextSize = 12
UrlInput.Parent = GalleryContent

local UrlCorner = Instance.new("UICorner")
UrlCorner.CornerRadius = UDim.new(0,8)
UrlCorner.Parent = UrlInput

local GalSendBtn = Instance.new("TextButton")
GalSendBtn.Size = UDim2.new(0,140,0,35)
GalSendBtn.Position = UDim2.new(0.5,-70,0,255)
GalSendBtn.BackgroundColor3 = CurrentThemeColor
GalSendBtn.Text = "SEND TO CHAT"
GalSendBtn.TextColor3 = Color3.fromRGB(255,255,255)
GalSendBtn.Font = Enum.Font.GothamBold
GalSendBtn.TextSize = 13
GalSendBtn.Parent = GalleryContent

local GSCorner = Instance.new("UICorner")
GSCorner.CornerRadius = UDim.new(0,8)
GSCorner.Parent = GalSendBtn
table.insert(ThemeObjects.Backgrounds, GalSendBtn)

local ThemeContentFrame = Instance.new("Frame", MainFrame)
ThemeContentFrame.Size = UDim2.new(1, 0, 1, -45)
ThemeContentFrame.Position = UDim2.new(0, 0, 0, 45)
ThemeContentFrame.BackgroundTransparency = 1
ThemeContentFrame.Visible = false

local ThemeDisplay = Instance.new("ScrollingFrame")
ThemeDisplay.Size = UDim2.new(1, -30, 1, -20)
ThemeDisplay.Position = UDim2.new(0, 15, 0, 10)
ThemeDisplay.BackgroundTransparency = 1
ThemeDisplay.CanvasSize = UDim2.new(0, 0, 0, 0)
ThemeDisplay.ScrollBarThickness = 2
ThemeDisplay.ZIndex = 2
ThemeDisplay.Parent = ThemeContentFrame

local ThemeGrid = Instance.new("UIGridLayout")
ThemeGrid.CellSize = UDim2.new(0, 70, 0, 60)
ThemeGrid.CellPadding = UDim2.new(0, 10, 0, 10)
ThemeGrid.Parent = ThemeDisplay

local TopContentFrame = Instance.new("Frame", MainFrame)
TopContentFrame.Size = UDim2.new(1, 0, 1, -45)
TopContentFrame.Position = UDim2.new(0, 0, 0, 45)
TopContentFrame.BackgroundTransparency = 1
TopContentFrame.Visible = false
TopContentFrame.ZIndex = 2

local TopDisplay = Instance.new("ScrollingFrame")
TopDisplay.Size = UDim2.new(1, -30, 1, -20)
TopDisplay.Position = UDim2.new(0, 15, 0, 10)
TopDisplay.BackgroundTransparency = 1
TopDisplay.CanvasSize = UDim2.new(0, 0, 0, 0)
TopDisplay.ScrollBarThickness = 2
TopDisplay.ZIndex = 2
TopDisplay.Parent = TopContentFrame

local TopListLayout = Instance.new("UIListLayout")
TopListLayout.SortOrder = Enum.SortOrder.LayoutOrder
TopListLayout.Padding = UDim.new(0, 6)
TopListLayout.Parent = TopDisplay

--====================================================
-- SCRIPTBLOX TAB
--====================================================
local ScriptBloxContentFrame = Instance.new("Frame", MainFrame)
ScriptBloxContentFrame.Size = UDim2.new(1, 0, 1, -45)
ScriptBloxContentFrame.Position = UDim2.new(0, 0, 0, 45)
ScriptBloxContentFrame.BackgroundTransparency = 1
ScriptBloxContentFrame.Visible = false
ScriptBloxContentFrame.ZIndex = 2

local SBSearchBarHolder = Instance.new("Frame")
SBSearchBarHolder.Size = UDim2.new(1, -30, 0, 40)
SBSearchBarHolder.Position = UDim2.new(0, 15, 0, 5)
SBSearchBarHolder.BackgroundColor3 = SecondaryBG
SBSearchBarHolder.BorderSizePixel = 0
SBSearchBarHolder.ZIndex = 3
SBSearchBarHolder.Parent = ScriptBloxContentFrame

local SearchGradient = Instance.new("UIGradient")
SearchGradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(35, 35, 45)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 25, 35))
}
SearchGradient.Rotation = 90
SearchGradient.Parent = SBSearchBarHolder

local SBSCorner = Instance.new("UICorner")
SBSCorner.CornerRadius = UDim.new(0, 12)
SBSCorner.Parent = SBSearchBarHolder

local SBStroke = Instance.new("UIStroke")
SBStroke.Thickness = 1.5
SBStroke.Color = CurrentThemeColor
SBStroke.Parent = SBSearchBarHolder
table.insert(ThemeObjects.Strokes, SBStroke)

local SBSearchInput = Instance.new("TextBox")
SBSearchInput.Size = UDim2.new(1, -85, 1, 0)
SBSearchInput.Position = UDim2.new(0, 15, 0, 0)
SBSearchInput.BackgroundTransparency = 1
SBSearchInput.PlaceholderText = "Search ScriptBlox for scripts..."
SBSearchInput.PlaceholderColor3 = Color3.fromRGB(140, 140, 150)
SBSearchInput.Text = ""
SBSearchInput.TextColor3 = Color3.fromRGB(255, 255, 255)
SBSearchInput.Font = Enum.Font.Gotham
SBSearchInput.TextSize = 12
SBSearchInput.TextXAlignment = Enum.TextXAlignment.Left
SBSearchInput.ZIndex = 4
SBSearchInput.Parent = SBSearchBarHolder

local SBSearchBtn = Instance.new("TextButton")
SBSearchBtn.Size = UDim2.new(0, 65, 0, 32)
SBSearchBtn.Position = UDim2.new(1, -72, 0, 4)
SBSearchBtn.BackgroundColor3 = CurrentThemeColor
SBSearchBtn.Text = "🔍"
SBSearchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SBSearchBtn.Font = Enum.Font.GothamBold
SBSearchBtn.TextSize = 14
SBSearchBtn.ZIndex = 4
SBSearchBtn.Parent = SBSearchBarHolder

local SBSBtnCorner = Instance.new("UICorner")
SBSBtnCorner.CornerRadius = UDim.new(0, 8)
SBSBtnCorner.Parent = SBSearchBtn
table.insert(ThemeObjects.Backgrounds, SBSearchBtn)

local ScriptBloxDisplay = Instance.new("ScrollingFrame")
ScriptBloxDisplay.Size = UDim2.new(1, -30, 1, -95)
ScriptBloxDisplay.Position = UDim2.new(0, 15, 0, 52)
ScriptBloxDisplay.BackgroundTransparency = 1
ScriptBloxDisplay.CanvasSize = UDim2.new(0, 0, 0, 0)
ScriptBloxDisplay.ScrollBarThickness = 3
ScriptBloxDisplay.ScrollBarImageColor3 = CurrentThemeColor
ScriptBloxDisplay.ZIndex = 2
ScriptBloxDisplay.Parent = ScriptBloxContentFrame

local ScriptBloxListLayout = Instance.new("UIListLayout")
ScriptBloxListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ScriptBloxListLayout.Padding = UDim.new(0, 8)
ScriptBloxListLayout.Parent = ScriptBloxDisplay

local SBPaginationHolder = Instance.new("Frame")
SBPaginationHolder.Size = UDim2.new(1, -30, 0, 30)
SBPaginationHolder.Position = UDim2.new(0, 15, 1, -40)
SBPaginationHolder.BackgroundTransparency = 1
SBPaginationHolder.ZIndex = 3
SBPaginationHolder.Parent = ScriptBloxContentFrame

local PrevPageBtn = Instance.new("TextButton")
PrevPageBtn.Size = UDim2.new(0, 75, 0, 26)
PrevPageBtn.Position = UDim2.new(0, 0, 0, 2)
PrevPageBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
PrevPageBtn.Text = "◀ Prev"
PrevPageBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
PrevPageBtn.Font = Enum.Font.GothamBold
PrevPageBtn.TextSize = 10
PrevPageBtn.ZIndex = 4
PrevPageBtn.Parent = SBPaginationHolder

local PrevCorner = Instance.new("UICorner")
PrevCorner.CornerRadius = UDim.new(0, 8)
PrevCorner.Parent = PrevPageBtn

local PageIndicator = Instance.new("TextLabel")
PageIndicator.Size = UDim2.new(1, -160, 1, 0)
PageIndicator.Position = UDim2.new(0, 80, 0, 0)
PageIndicator.BackgroundTransparency = 1
PageIndicator.Text = "Page 1 (29 scripts/page)"
PageIndicator.TextColor3 = Color3.fromRGB(200, 200, 210)
PageIndicator.Font = Enum.Font.Gotham
PageIndicator.TextSize = 11
PageIndicator.ZIndex = 4
PageIndicator.Parent = SBPaginationHolder

local NextPageBtn = Instance.new("TextButton")
NextPageBtn.Size = UDim2.new(0, 75, 0, 26)
NextPageBtn.Position = UDim2.new(1, -75, 0, 2)
NextPageBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
NextPageBtn.Text = "Next ▶"
NextPageBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
NextPageBtn.Font = Enum.Font.GothamBold
NextPageBtn.TextSize = 10
NextPageBtn.ZIndex = 4
NextPageBtn.Parent = SBPaginationHolder

local NextCorner = Instance.new("UICorner")
NextCorner.CornerRadius = UDim.new(0, 8)
NextCorner.Parent = NextPageBtn

--====================================================
-- CHAT DISPLAY & INPUT
--====================================================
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

local TypingLabel = Instance.new("TextLabel")
TypingLabel.Size = UDim2.new(1, -30, 0, 15)
TypingLabel.Position = UDim2.new(0, 15, 1, -70)
TypingLabel.BackgroundTransparency = 1
TypingLabel.Text = ""
TypingLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
TypingLabel.Font = Enum.Font.Gotham
TypingLabel.TextSize = 11
TypingLabel.TextXAlignment = Enum.TextXAlignment.Left
TypingLabel.ZIndex = 3
TypingLabel.Parent = ChatContentFrame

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
table.insert(ThemeObjects.Strokes, SPStroke)

local PanelHeaderTitle = Instance.new("TextLabel")
PanelHeaderTitle.Size = UDim2.new(1, 0, 0, 28)
PanelHeaderTitle.BackgroundTransparency = 1
PanelHeaderTitle.Text = "STICKER LIBRARY (MAX RANK assets)"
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
TextBox.PlaceholderText = "iMessage Z-Chat... (/help for support)"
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
table.insert(ThemeObjects.Backgrounds, SendBtn)

-- Profile Overlay
local ProfileOverlay = Instance.new("Frame")
ProfileOverlay.Size = UDim2.new(0, 260, 0, 180)
ProfileOverlay.Position = UDim2.new(0.5, -130, 0.5, -90)
ProfileOverlay.BackgroundColor3 = SecondaryBG
ProfileOverlay.ZIndex = 10
ProfileOverlay.Visible = false
ProfileOverlay.Parent = MainFrame

local POCorner = Instance.new("UICorner")
POCorner.CornerRadius = UDim.new(0,12)
POCorner.Parent = ProfileOverlay

local POStroke = Instance.new("UIStroke")
POStroke.Thickness = 2
POStroke.Color = CurrentThemeColor
POStroke.Parent = ProfileOverlay
table.insert(ThemeObjects.Strokes, ProfileOverlay)

local ProPic = Instance.new("ImageLabel")
ProPic.Size = UDim2.new(0, 50, 0, 50)
ProPic.Position = UDim2.new(0, 15, 0, 15)
ProPic.BackgroundColor3 = DarkBG
ProPic.ZIndex = 11
ProPic.Parent = ProfileOverlay

local ProPicCorner = Instance.new("UICorner")
ProPicCorner.CornerRadius = UDim.new(1,0)
ProPicCorner.Parent = ProPic

local ProName = Instance.new("TextLabel")
ProName.Size = UDim2.new(1, -85, 0, 25)
ProName.Position = UDim2.new(0, 75, 0, 15)
ProName.BackgroundTransparency = 1
ProName.Font = Enum.Font.GothamBold
ProName.TextSize = 14
ProName.TextColor3 = Color3.fromRGB(255,255,255)
ProName.TextXAlignment = Enum.TextXAlignment.Left
ProName.ZIndex = 11
ProName.Parent = ProfileOverlay

local FollowCountLabel = Instance.new("TextLabel")
FollowCountLabel.Size = UDim2.new(1, -20, 0, 20)
FollowCountLabel.Position = UDim2.new(0, 15, 0, 75)
FollowCountLabel.BackgroundTransparency = 1
FollowCountLabel.Font = Enum.Font.GothamMedium
FollowCountLabel.TextSize = 12
FollowCountLabel.TextColor3 = Color3.fromRGB(180, 180, 190)
FollowCountLabel.TextXAlignment = Enum.TextXAlignment.Left
FollowCountLabel.ZIndex = 11
local ProFollowCountLabel = FollowCountLabel
FollowCountLabel.Parent = ProfileOverlay

local FollowActionBtn = Instance.new("TextButton")
FollowActionBtn.Size = UDim2.new(1, -30, 0, 35)
FollowActionBtn.Position = UDim2.new(0, 15, 1, -50)
FollowActionBtn.BackgroundColor3 = CurrentThemeColor
FollowActionBtn.Text = "Follow Player"
FollowActionBtn.TextColor3 = Color3.fromRGB(255,255,255)
FollowActionBtn.Font = Enum.Font.GothamBold
FollowActionBtn.TextSize = 13
FollowActionBtn.ZIndex = 50
FollowActionBtn.Parent = ProfileOverlay

local FABCorner = Instance.new("UICorner")
FABCorner.CornerRadius = UDim.new(0,8)
FABCorner.Parent = FollowActionBtn
table.insert(ThemeObjects.Backgrounds, FollowActionBtn)

local CloseProBtn = Instance.new("TextButton")
CloseProBtn.Size = UDim2.new(0, 20, 0, 20)
CloseProBtn.Position = UDim2.new(1, -25, 0, 10)
CloseProBtn.BackgroundTransparency = 1
CloseProBtn.Text = "✕"
CloseProBtn.TextColor3 = Color3.fromRGB(150,150,160)
CloseProBtn.Font = Enum.Font.GothamBold
CloseProBtn.TextSize = 14
CloseProBtn.ZIndex = 50
CloseProBtn.Parent = ProfileOverlay

CloseProBtn.Activated:Connect(function()
    ProfileOverlay.Visible = false
end)
--====================================================
-- 6. CORE UTILITIES & REALTIME RENDERER
--====================================================
local function createOverheadBubble(player, text)
    if not player or not player.Character or not player.Character:FindFirstChild("Head") then return end
    local head = player.Character.Head
    if head:FindFirstChild("RechatOverhead") then
        head.RechatOverhead:Destroy()
    end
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
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = f
    local s = Instance.new("UIStroke")
    s.Thickness = 1.5
    s.Color = CurrentThemeColor
    s.Parent = f
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -10, 1, -10)
    l.Position = UDim2.new(0, 5, 0, 5)
    l.BackgroundTransparency = 1
    l.Text = (string.find(text, "roblox.com/asset") or string.find(text, "rbxassetid://") or string.find(text, "rbxthumb://")) and "[Sent a Sticker/Image]" or text
    l.TextColor3 = Color3.fromRGB(255, 255, 255)
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 11
    l.TextWrapped = true
    l.Parent = f
    task.delay(4.5, function()
        if bb and bb.Parent then bb:Destroy() end
    end)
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

-- ✅ FIX 1: sendBigWhiteNotification di-assign (forward declared di atas)
sendBigWhiteNotification = function(joinText)
    if NotifGui:FindFirstChild("CurrentBigJoinNotif") then
        NotifGui.CurrentBigJoinNotif:Destroy()
    end
    local BigNotifGroup = Instance.new("CanvasGroup")
    BigNotifGroup.Name = "CurrentBigJoinNotif"
    BigNotifGroup.Size = UDim2.new(0, 360, 0, 75)
    BigNotifGroup.Position = UDim2.new(0.5, -180, 0, -100)
    BigNotifGroup.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
    BigNotifGroup.GroupTransparency = 1
    BigNotifGroup.Parent = NotifGui
    local NCorner = Instance.new("UICorner")
    NCorner.CornerRadius = UDim.new(0, 14)
    NCorner.Parent = BigNotifGroup
    local NStroke = Instance.new("UIStroke")
    NStroke.Thickness = 2.5
    NStroke.Color = Color3.fromRGB(255, 255, 255)
    NStroke.Parent = BigNotifGroup
    local BellIcon = Instance.new("TextLabel")
    BellIcon.Size = UDim2.new(0, 45, 1, 0)
    BellIcon.Position = UDim2.new(0, 10, 0, 0)
    BellIcon.BackgroundTransparency = 1
    BellIcon.Text = "⚡"
    BellIcon.TextSize = 26
    BellIcon.Parent = BigNotifGroup
    local NTitle = Instance.new("TextLabel")
    NTitle.Size = UDim2.new(1, -65, 0, 22)
    NTitle.Position = UDim2.new(0, 55, 0, 12)
    NTitle.BackgroundTransparency = 1
    NTitle.Text = "SYSTEM ANNOUNCEMENT"
    NTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
    NTitle.Font = Enum.Font.GothamBold
    NTitle.TextSize = 13
    NTitle.TextXAlignment = Enum.TextXAlignment.Left
    NTitle.Parent = BigNotifGroup
    local NText = Instance.new("TextLabel")
    NText.Size = UDim2.new(1, -65, 0, 30)
    NText.Position = UDim2.new(0, 55, 0, 34)
    NText.BackgroundTransparency = 1
    NText.Text = joinText
    NText.TextColor3 = Color3.fromRGB(255, 255, 255)
    NText.Font = Enum.Font.GothamBold
    NText.TextSize = 15
    NText.TextXAlignment = Enum.TextXAlignment.Left
    NText.TextWrapped = true
    NText.Parent = BigNotifGroup
    local Sound = Instance.new("Sound")
    Sound.SoundId = NOTIFICATION_SOUND_ID
    Sound.Volume = 1
    Sound.Parent = BigNotifGroup
    Sound:Play()
    TweenService:Create(BigNotifGroup, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        GroupTransparency = 0,
        Position = UDim2.new(0.5, -180, 0, 25)
    }):Play()
    task.delay(5, function()
        if BigNotifGroup and BigNotifGroup.Parent then
            local fadeOut = TweenService:Create(BigNotifGroup, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                GroupTransparency = 1,
                Position = UDim2.new(0.5, -180, 0, -100)
            })
            fadeOut:Play()
            fadeOut.Completed:Connect(function() BigNotifGroup:Destroy() end)
        end
    end)
end

-- ✅ FIX 2: sendNotification di-assign (forward declared di atas)
sendNotification = function(senderName, text, userId)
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
    NAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId or 0) .. "&w=48&h=48"
    NAvatar.ImageColor3 = Color3.fromRGB(255, 255, 255)
    NAvatar.Parent = NotifGroup
    local NACorner = Instance.new("UICorner")
    NACorner.CornerRadius = UDim.new(1, 0)
    NACorner.Parent = NAvatar
    local NName = Instance.new("TextLabel")
    NName.Size = UDim2.new(1, -75, 0, 18)
    NName.Position = UDim2.new(0, 65, 0, 12)
    NName.BackgroundTransparency = 1
    NName.Text = (senderName and senderName ~= "") and senderName or "Global User"
    NName.TextColor3 = CurrentThemeColor
    NName.Font = Enum.Font.GothamBold
    NName.TextSize = 13
    NName.TextXAlignment = Enum.TextXAlignment.Left
    NName.Parent = NotifGroup
    local NText = Instance.new("TextLabel")
    NText.Size = UDim2.new(1, -75, 0, 25)
    NText.Position = UDim2.new(0, 65, 0, 28)
    NText.BackgroundTransparency = 1
    local parsedPreviewText = text or ""
    if string.find(parsedPreviewText, "roblox.com/asset") or string.find(parsedPreviewText, "rbxassetid://") or string.find(parsedPreviewText, "rbxthumb://") then
        parsedPreviewText = "Sent a sticker attach"
    else
        parsedPreviewText = "Message: " .. parsedPreviewText
    end
    if #parsedPreviewText > 28 then parsedPreviewText = string.sub(parsedPreviewText, 1, 25) .. "..." end
    NText.Text = parsedPreviewText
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
    TweenService:Create(NotifGroup, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {GroupTransparency = 0, Position = UDim2.new(0, 15, 1, -100)}):Play()
    task.delay(4, function()
        if NotifGroup and NotifGroup.Parent then
            local fadeOut = TweenService:Create(NotifGroup, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {GroupTransparency = 1, Position = UDim2.new(0, -300, 1, -100)})
            fadeOut:Play()
            fadeOut.Completed:Connect(function() NotifGroup:Destroy() end)
        end
    end)
end

-- ✅ FIX 3: updateChatScroll (race condition fixed)
updateChatScroll = function(forceScroll)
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

-- ✅ FIX 4: addMessageToUI (RGB loop optimized, auto-scroll triggered)
addMessageToUI = function(sender, text, userId, isSystem)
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
        MiniAvatar.ImageColor3 = Color3.fromRGB(255, 255, 255)
        MiniAvatar.ZIndex = 2
        MiniAvatar.Parent = MsgFrame
        local MACorner = Instance.new("UICorner")
        MACorner.CornerRadius = UDim.new(1,0)
        MACorner.Parent = MiniAvatar
        local matchPlr = Players:GetPlayerByUserId(userId)
        if matchPlr then createOverheadBubble(matchPlr, text) end
    end

    local isImageMessage = string.find(text, "roblox.com/asset") ~= nil or string.find(text, "rbxassetid://") ~= nil or string.find(text, "rbxthumb://") ~= nil
    assignHoldToCopy(MsgFrame, text)

    if isSystem then
        Padding.PaddingLeft = UDim.new(0, 10)
        MsgFrame.BackgroundColor3 = Color3.fromRGB(45, 20, 35)
        MsgFrame.BackgroundTransparency = 0.5
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0,6)
        c.Parent = MsgFrame
        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1, 0, 1, 0)
        Label.AutomaticSize = Enum.AutomaticSize.Y
        Label.BackgroundTransparency = 1
        Label.TextSize = 11
        Label.Font = Enum.Font.GothamMedium
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.TextWrapped = true
        Label.ClipsDescendants = false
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

        local nameHex = getUserColor(userId, sender)
        local customRGBRank = RGBRanks[string.lower(sender)]

        if customRGBRank then
            task.spawn(function()
                while Label and Label.Parent do
                    local tagHex = Color3.fromHSV((tick() % 3) / 3, 1, 1):ToHex()
                    Label.Text = '<font color="#'..tagHex..'"><b>['..customRGBRank..']</b></font> <font color="'..nameHex..'"><b>' .. sender .. '</b></font>:'
                    task.wait(0.08) -- ✅ optimized dari Heartbeat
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
                    Label.Text = '<font color="#000000"><b>['..currentTag..']</b></font> <font color="'..nameHex..'"><b>' .. sender .. '</b></font>:'
                else
                    task.spawn(function()
                        while Label and Label.Parent do
                            local hue = (tick() * 0.5) % 1
                            local tagHex = Color3.fromHSV(hue, 1, 1):ToHex()
                            Label.Text = '<font color="#'..tagHex..'"><b>['..currentTag..']</b></font> <font color="'..nameHex..'"><b>' .. sender .. '</b></font>:'
                            task.wait(0.08)
                        end
                    end)
                end
            else
                Label.Text = '<font color="'..nameHex..'"><b>' .. sender .. '</b></font>:'
            end
        end

        if isImageMessage then
            local SharedImg = Instance.new("ImageLabel")
            SharedImg.Size = UDim2.new(0, 110, 0, 110)
            SharedImg.Position = UDim2.new(0, 0, 0, 20)
            SharedImg.BackgroundColor3 = SecondaryBG
            SharedImg.Image = text
            SharedImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
            SharedImg.ScaleType = Enum.ScaleType.Fit
            SharedImg.ZIndex = 2
            SharedImg.Parent = MsgFrame
            local SICorn = Instance.new("UICorner")
            SICorn.CornerRadius = UDim.new(0, 8)
            SICorn.Parent = SharedImg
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

    -- ✅ Auto-scroll trigger
    task.defer(function() updateChatScroll(true) end)
end

-- ✅ FIX 5: sendSecretMessage (buildLeaderboard forward-declared, admin check fixed, msgId prefix)
sendSecretMessage = function(message, isSystemMsg)
    if message == "" or string.gsub(message, " ", "") == "" then return end

    if string.sub(message, 1, 5) == "!RANK" then
        local currentSender = LocalPlayer.Name
        local isAdmin = AdminUsers[currentSender] or AdminUsers[LocalPlayer.DisplayName]
        if not isAdmin then
            addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> ⚠️ You are not authorized to assign ranks.", nil, true)
            return
        end
        local splitArgs = string.split(message, " ")
        if #splitArgs >= 3 then
            local targetUser = splitArgs[2]
            local assignedRank = table.concat(splitArgs, " ", 3)
            RGBRanks[string.lower(targetUser)] = assignedRank
            local foundInRegistry = false
            for _, entry in ipairs(ActiveRegistry) do
                if string.lower(entry.Name) == string.lower(targetUser) or string.lower(entry.Display) == string.lower(targetUser) then
                    entry.Tag = assignedRank
                    foundInRegistry = true
                    break
                end
            end
            if not foundInRegistry then
                local targetPlr = Players:FindFirstChild(targetUser)
                table.insert(ActiveRegistry, 1, {
                    Name = targetUser,
                    Display = targetUser,
                    Id = targetPlr and targetPlr.UserId or 0,
                    Score = 3000,
                    Followers = 999,
                    Tag = assignedRank
                })
            end
            if buildLeaderboard then buildLeaderboard() end
            local rankAnnounce = "⚡ <b>[SYSTEM] :</b>  User <b>" .. targetUser .. "</b> has been permanently granted RGB Rank: <b>[" .. assignedRank .. "]</b>!"
            TextBox.Text = ""
            sendSecretMessage(rankAnnounce, true)
            return
        end
    end

    if not isSystemMsg then
        if (tick() - LastMessageTime) < MESSAGE_COOLDOWN then
            addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> ⚠️ Please slow down! Anti-Spam active.", nil, true)
            return
        end
        LastMessageTime = tick()
    end

    if string.lower(message) == "/help" then
        TextBox.Text = ""
        if setclipboard then setclipboard("mx_Mickey1199_49693") end
        addMessageToUI(nil, "⚡ <b>[SYSTEM] :</b> Support Discord copied to clipboard: mx_Mickey1199_49693", nil, true)
        return
    end

    -- ✅ local: prefix biar tidak tabrakan dengan poller
    local msgId = "local_" .. tostring(LocalPlayer.UserId) .. "_" .. tostring(math.floor(tick() * 10000))
    renderedMessageIds[msgId] = true

    if isSystemMsg then
        addMessageToUI(nil, message, nil, true)
    else
        addMessageToUI(LocalPlayer.DisplayName, message, LocalPlayer.UserId, false)
    end
    TextBox.Text = ""

    local payload = HttpService:JSONEncode({
        Sender = isSystemMsg and "SYSTEM" or (LocalPlayer.DisplayName or LocalPlayer.Name),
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

-- ✅ FIX 6: broadcastJoinMessage (render lokal saja, tidak PUT biar tidak spam)
broadcastJoinMessage = function()
    local playerDisplayName = string.upper(LocalPlayer.DisplayName or LocalPlayer.Name)
    local joinMsg = "⚡ <b>[SYSTEM] :</b> System : Riser chat connected\n<font color=\"#FFFFFF\">SYSTEM> " .. playerDisplayName .. " HAS JOINED THE CHAT</font>"
    -- Render lokal saja (tidak PUT ke Firebase)
    addMessageToUI(nil, joinMsg, nil, true)
end

-- ✅ FIX 7: buildLeaderboard di-assign (forward declared)
buildLeaderboard = function()
    for _, item in ipairs(TopDisplay:GetChildren()) do
        if item:IsA("Frame") then item:Destroy() end
    end
    table.sort(ActiveRegistry, function(a, b) return a.Score > b.Score end)
    for rank, entry in ipairs(ActiveRegistry) do
        if entry.Display ~= "None" and entry.Id ~= 0 then
            local EntryFrame = Instance.new("Frame")
            EntryFrame.Size = UDim2.new(1, 0, 0, 65)
            EntryFrame.BackgroundColor3 = SecondaryBG
            EntryFrame.Parent = TopDisplay
            local EFCorn = Instance.new("UICorner")
            EFCorn.CornerRadius = UDim.new(0, 8)
            EFCorn.Parent = EntryFrame
            local RankNum = Instance.new("TextLabel")
            RankNum.Size = UDim2.new(0, 30, 1, 0)
            RankNum.Position = UDim2.new(0, 5, 0, 0)
            RankNum.BackgroundTransparency = 1
            RankNum.Text = tostring(rank)
            RankNum.Font = Enum.Font.GothamBold
            RankNum.TextSize = 13
            RankNum.ZIndex = 6
            RankNum.Parent = EntryFrame
            RankNum.TextColor3 = (rank <= 3) and CurrentThemeColor or Color3.fromRGB(160,160,170)
            if rank <= 3 then table.insert(ThemeObjects.Texts, RankNum) end
            local Avatar = Instance.new("ImageLabel")
            Avatar.Position = UDim2.new(0, 35, 0.5, -20)
            if rank <= 3 then Avatar.Size = UDim2.new(0, 48, 0, 48)
            else Avatar.Size = UDim2.new(0, 36, 0, 36) end
            Avatar.BackgroundColor3 = DarkBG
            Avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(entry.Id) .. "&w=48&h=48"
            Avatar.ImageColor3 = Color3.fromRGB(255, 255, 255)
            Avatar.ZIndex = 6
            Avatar.Parent = EntryFrame
            local AvCorn = Instance.new("UICorner")
            AvCorn.CornerRadius = UDim.new(1,0)
            AvCorn.Parent = Avatar
            local NameLbl = Instance.new("TextLabel")
            NameLbl.Size = UDim2.new(0.5, 0, 1, 0)
            NameLbl.Position = UDim2.new(0, 95, 0, 0)
            NameLbl.BackgroundTransparency = 1
            NameLbl.RichText = true
            NameLbl.TextColor3 = Color3.fromRGB(255,255,255)
            NameLbl.Font = Enum.Font.GothamBold
            NameLbl.TextSize = 12
            NameLbl.TextXAlignment = Enum.TextXAlignment.Left
            NameLbl.ZIndex = 6
            NameLbl.Parent = EntryFrame
            local tagColor = TagColors[entry.Tag] or "#FFFFFF"
            NameLbl.Text = entry.Display .. ' <font color="'..tagColor..'"><b>['..entry.Tag..']</b></font>'
            local ClickBtn = Instance.new("TextButton")
            ClickBtn.Size = UDim2.new(1,0,1,0)
            ClickBtn.BackgroundTransparency = 1
            ClickBtn.Text = ""
            ClickBtn.ZIndex = 50
            ClickBtn.Parent = EntryFrame
            ClickBtn.Activated:Connect(function()
                ProPic.Image = Avatar.Image
                ProName.Text = entry.Display
                ProFollowCountLabel.Text = "Followers: " .. tostring(entry.Followers) .. " | Active Score: " .. tostring(entry.Score)
                ProfileOverlay.Visible = true
            end)
        end
    end
    task.delay(0.1, function()
        TopDisplay.CanvasSize = UDim2.new(0, 0, 0, TopListLayout.AbsoluteContentSize.Y + 15)
    end)
end

-- ✅ FIX 8: ScriptBlox fetch (sendBigWhiteNotification sudah forward-declared)
local function fetchScriptBloxData(q, page)
    q = q or ""
    page = page or 1
    CurrentScriptbloxPage = page
    CurrentScriptbloxQuery = q
    PageIndicator.Text = "Page " .. tostring(page) .. " (29 scripts/page)"
    for _, child in ipairs(ScriptBloxDisplay:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    local LoadingMsg = Instance.new("TextLabel")
    LoadingMsg.Size = UDim2.new(1, 0, 0, 40)
    LoadingMsg.BackgroundTransparency = 1
    LoadingMsg.Text = "Fetching scripts from ScriptBlox API..."
    LoadingMsg.TextColor3 = CurrentThemeColor
    LoadingMsg.Font = Enum.Font.GothamBold
    LoadingMsg.TextSize = 12
    LoadingMsg.Parent = ScriptBloxDisplay
    task.spawn(function()
        local apiUrl = (q == "")
            and "https://scriptblox.com/api/script/fetch?page=" .. tostring(page) .. "&max=29"
            or "https://scriptblox.com/api/script/search?q=" .. HttpService:UrlEncode(q) .. "&page=" .. tostring(page) .. "&max=29"
        local success, res = pcall(function()
            return request_func({ Url = apiUrl, Method = "GET" })
        end)
        if LoadingMsg and LoadingMsg.Parent then LoadingMsg:Destroy() end
        if success and res and res.StatusCode == 200 and res.Body ~= "null" then
            local parsedData = HttpService:JSONDecode(res.Body)
            local scriptsArr = (parsedData and parsedData.result and parsedData.result.scripts)
            if scriptsArr and #scriptsArr > 0 then
                for idx, scData in ipairs(scriptsArr) do
                    local Card = Instance.new("Frame")
                    Card.Size = UDim2.new(1, 0, 0, 62)
                    Card.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
                    Card.BorderSizePixel = 0
                    Card.Parent = ScriptBloxDisplay
                    local CCorn = Instance.new("UICorner")
                    CCorn.CornerRadius = UDim.new(0, 10)
                    CCorn.Parent = Card
                    local Accent = Instance.new("Frame")
                    Accent.Size = UDim2.new(0, 4, 1, 0)
                    Accent.BackgroundColor3 = CurrentThemeColor
                    Accent.BorderSizePixel = 0
                    Accent.Parent = Card
                    local ACorner = Instance.new("UICorner")
                    ACorner.CornerRadius = UDim.new(0, 2)
                    ACorner.Parent = Accent
                    local ScTitle = Instance.new("TextLabel")
                    ScTitle.Size = UDim2.new(1, -120, 0, 20)
                    ScTitle.Position = UDim2.new(0, 16, 0, 6)
                    ScTitle.BackgroundTransparency = 1
                    ScTitle.Text = scData.title or "Untitled Script"
                    ScTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
                    ScTitle.Font = Enum.Font.GothamBold
                    ScTitle.TextSize = 11
                    ScTitle.TextXAlignment = Enum.TextXAlignment.Left
                    ScTitle.TextTruncate = Enum.TextTruncate.AtEnd
                    ScTitle.Parent = Card
                    local ScSub = Instance.new("TextLabel")
                    ScSub.Size = UDim2.new(1, -120, 0, 18)
                    ScSub.Position = UDim2.new(0, 16, 0, 26)
                    ScSub.BackgroundTransparency = 1
                    local gameName = (scData.game and scData.game.name) or "Universal"
                    local keyStatus = (scData.key and scData.key ~= "") and "🔒 Key" or "✅ No Key"
                    local views = scData.views or 0
                    ScSub.Text = gameName .. "  •  " .. keyStatus .. "  •  ⚡ " .. tostring(views) .. " exec."
                    ScSub.TextColor3 = Color3.fromRGB(160, 160, 170)
                    ScSub.Font = Enum.Font.Gotham
                    ScSub.TextSize = 9
                    ScSub.TextXAlignment = Enum.TextXAlignment.Left
                    ScSub.TextTruncate = Enum.TextTruncate.AtEnd
                    ScSub.Parent = Card
                    local desc = scData.description or ""
                    local ScDesc = Instance.new("TextLabel")
                    ScDesc.Size = UDim2.new(1, -16, 0, 14)
                    ScDesc.Position = UDim2.new(0, 16, 0, 44)
                    ScDesc.BackgroundTransparency = 1
                    ScDesc.Text = string.sub(desc, 1, 50) .. (#desc > 50 and "..." or "")
                    ScDesc.TextColor3 = Color3.fromRGB(120, 120, 130)
                    ScDesc.Font = Enum.Font.Gotham
                    ScDesc.TextSize = 8
                    ScDesc.TextXAlignment = Enum.TextXAlignment.Left
                    ScDesc.Visible = (desc ~= "")
                    ScDesc.Parent = Card
                    local ExecBtn = Instance.new("TextButton")
                    ExecBtn.Size = UDim2.new(0, 60, 0, 30)
                    ExecBtn.Position = UDim2.new(1, -125, 0.5, -15)
                    ExecBtn.BackgroundColor3 = CurrentThemeColor
                    ExecBtn.Text = "▶ Run"
                    ExecBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                    ExecBtn.Font = Enum.Font.GothamBold
                    ExecBtn.TextSize = 10
                    ExecBtn.Parent = Card
                    local EBCorn = Instance.new("UICorner")
                    EBCorn.CornerRadius = UDim.new(0, 6)
                    EBCorn.Parent = ExecBtn
                    table.insert(ThemeObjects.Backgrounds, ExecBtn)
                    local CopyBtn = Instance.new("TextButton")
                    CopyBtn.Size = UDim2.new(0, 55, 0, 26)
                    CopyBtn.Position = UDim2.new(1, -60, 0.5, -13)
                    CopyBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
                    CopyBtn.Text = "📋"
                    CopyBtn.TextColor3 = Color3.fromRGB(220, 220, 220)
                    CopyBtn.Font = Enum.Font.GothamBold
                    CopyBtn.TextSize = 11
                    CopyBtn.Parent = Card
                    local CBCorn = Instance.new("UICorner")
                    CBCorn.CornerRadius = UDim.new(0, 6)
                    CBCorn.Parent = CopyBtn
                    local scriptCode = scData.script or ""
                    local isExecuting = false
                    local function handleExecution()
                        if isExecuting then return end
                        isExecuting = true
                        if scriptCode ~= "" then
                            task.spawn(function()
                                local fn, parseErr = loadstring(scriptCode)
                                if fn then
                                    local s, e = pcall(fn)
                                    if s then sendBigWhiteNotification("✅ Script executed successfully!")
                                    else sendBigWhiteNotification("❌ Runtime Error: " .. tostring(e)) end
                                else sendBigWhiteNotification("❌ Compile Error: " .. tostring(parseErr)) end
                            end)
                        else sendBigWhiteNotification("⚠️ Script is empty!") end
                        task.wait(1.2)
                        isExecuting = false
                    end
                    ExecBtn.MouseButton1Click:Connect(handleExecution)
                    ExecBtn.InputBegan:Connect(function(input, gProc)
                        if gProc then return end
                        if input.UserInputType == Enum.UserInputType.Touch then handleExecution() end
                    end)
                    CopyBtn.MouseButton1Click:Connect(function()
                        if scriptCode ~= "" and setclipboard then
                            setclipboard(scriptCode)
                            sendBigWhiteNotification("📋 Script copied to clipboard!")
                        end
                    end)
                end
            else
                local NoRes = Instance.new("TextLabel")
                NoRes.Size = UDim2.new(1, 0, 0, 30)
                NoRes.BackgroundTransparency = 1
                NoRes.Text = "No scripts found. Try another search."
                NoRes.TextColor3 = Color3.fromRGB(180, 180, 180)
                NoRes.Font = Enum.Font.Gotham
                NoRes.TextSize = 11
                NoRes.Parent = ScriptBloxDisplay
            end
        else
            local ErrMsg = Instance.new("TextLabel")
            ErrMsg.Size = UDim2.new(1, 0, 0, 30)
            ErrMsg.BackgroundTransparency = 1
            ErrMsg.Text = "❌ Failed to connect to ScriptBlox API."
            ErrMsg.TextColor3 = Color3.fromRGB(255, 80, 80)
            ErrMsg.Font = Enum.Font.Gotham
            ErrMsg.TextSize = 11
            ErrMsg.Parent = ScriptBloxDisplay
        end
        task.delay(0.1, function()
            ScriptBloxDisplay.CanvasSize = UDim2.new(0, 0, 0, ScriptBloxListLayout.AbsoluteContentSize.Y + 15)
        end)
    end)
end

-- Sticker buttons
local StickerOpened = false
for i, item in ipairs(StickerRegistry) do
    local StkBtn = Instance.new("ImageButton")
    StkBtn.Image = item.ID
    StkBtn.BackgroundColor3 = SecondaryBG
    StkBtn.ImageColor3 = Color3.fromRGB(255, 255, 255)
    StkBtn.ScaleType = Enum.ScaleType.Fit
    StkBtn.ZIndex = 50
    StkBtn.Parent = StickerLayout.Parent
    local SBCorn = Instance.new("UICorner")
    SBCorn.CornerRadius = UDim.new(0, 6)
    SBCorn.Parent = StkBtn
    StkBtn.Activated:Connect(function()
        StickerOpened = false
        local closeTween = TweenService:Create(StickerPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Position = UDim2.new(0, 15, 1, 10)
        })
        closeTween:Play()
        closeTween.Completed:Connect(function()
            if not StickerOpened then StickerPanel.Visible = false end
        end)
        sendSecretMessage(item.ID)
    end)
end

task.delay(0.1, function()
    StickerScroller.CanvasSize = UDim2.new(0, 0, 0, StickerLayout.AbsoluteContentSize.Y + 15)
end)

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

-- Typing indicator
local lastTypingSent = 0
TextBox:GetPropertyChangedSignal("Text"):Connect(function()
    if TextBox.Text ~= "" and (tick() - lastTypingSent) > 3 then
        lastTypingSent = tick()
        task.spawn(function()
            pcall(function()
                request_func({Url = string.gsub(FirebaseTypingURL, ".json", "/" .. LocalPlayer.UserId .. ".json"), Method = "PUT", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode({Name = LocalPlayer.DisplayName, Time = os.time()})})
            end)
        end)
    end
end)

UrlInput:GetPropertyChangedSignal("Text"):Connect(function()
    ImagePreview.Image = UrlInput.Text
end)

GalSendBtn.Activated:Connect(function()
    if UrlInput.Text ~= "" then
        sendSecretMessage(UrlInput.Text)
        UrlInput.Text = ""
        ImagePreview.Image = "rbxassetid://0"
    end
end)

-- Theme system
local function ApplyTheme(newColor)
    CurrentThemeColor = newColor
    for _, obj in ipairs(ThemeObjects.Backgrounds) do
        if obj and obj.Parent then obj.BackgroundColor3 = newColor end
    end
    for _, obj in ipairs(ThemeObjects.Strokes) do
        if obj and obj.Parent then obj.Color = newColor end
    end
    for _, obj in ipairs(ThemeObjects.Texts) do
        if obj and obj.Parent then obj.TextColor3 = newColor end
    end
    if ChatContentFrame.Visible then ChatTabBtn.TextColor3 = newColor
    elseif ThemeContentFrame.Visible then ThemeTabBtn.TextColor3 = newColor
    elseif GalleryContentFrame.Visible then GalleryTabBtn.TextColor3 = newColor
    elseif TopContentFrame.Visible then TopTabBtn.TextColor3 = newColor
    elseif ScriptBloxContentFrame.Visible then ScriptBloxTabBtn.TextColor3 = newColor end
end

for i, theme in ipairs(AvailableThemes) do
    local ColorBtn = Instance.new("TextButton")
    ColorBtn.BackgroundColor3 = theme.Color
    ColorBtn.Text = ""
    ColorBtn.ZIndex = 50
    ColorBtn.Parent = ThemeDisplay
    local CCorner = Instance.new("UICorner")
    CCorner.CornerRadius = UDim.new(0, 12)
    CCorner.Parent = ColorBtn
    local NameLbl = Instance.new("TextLabel")
    NameLbl.Size = UDim2.new(1, 0, 0, 15)
    NameLbl.Position = UDim2.new(0, 0, 1, -15)
    NameLbl.BackgroundTransparency = 1
    NameLbl.Text = theme.Name
    NameLbl.TextColor3 = Color3.fromRGB(255,255,255)
    NameLbl.Font = Enum.Font.GothamBold
    NameLbl.TextSize = 8
    NameLbl.ZIndex = 51
    NameLbl.Parent = ColorBtn
    ColorBtn.Activated:Connect(function() ApplyTheme(theme.Color) end)
end

local function SwitchTab(tab)
    ChatTabBtn.TextColor3 = (tab == "Chat") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    ThemeTabBtn.TextColor3 = (tab == "Theme") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    GalleryTabBtn.TextColor3 = (tab == "Gallery") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    TopTabBtn.TextColor3 = (tab == "Top") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    ScriptBloxTabBtn.TextColor3 = (tab == "ScriptBlox") and CurrentThemeColor or Color3.fromRGB(150, 150, 160)
    ChatContentFrame.Visible = (tab == "Chat")
    ThemeContentFrame.Visible = (tab == "Theme")
    GalleryContentFrame.Visible = (tab == "Gallery")
    TopContentFrame.Visible = (tab == "Top")
    ScriptBloxContentFrame.Visible = (tab == "ScriptBlox")
    if tab == "Top" then buildLeaderboard() end
    if tab == "ScriptBlox" then fetchScriptBloxData(CurrentScriptbloxQuery, 1) end
end

ChatTabBtn.Activated:Connect(function() SwitchTab("Chat") end)
ThemeTabBtn.Activated:Connect(function() SwitchTab("Theme") end)
GalleryTabBtn.Activated:Connect(function() SwitchTab("Gallery") end)
TopTabBtn.Activated:Connect(function() SwitchTab("Top") end)
ScriptBloxTabBtn.Activated:Connect(function() SwitchTab("ScriptBlox") end)

SendBtn.Activated:Connect(function() sendSecretMessage(TextBox.Text) end)
TextBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then sendSecretMessage(TextBox.Text) end
end)
SBSearchBtn.Activated:Connect(function() fetchScriptBloxData(SBSearchInput.Text, 1) end)
SBSearchInput.FocusLost:Connect(function(ep) if ep then fetchScriptBloxData(SBSearchInput.Text, 1) end end)
PrevPageBtn.Activated:Connect(function()
    if CurrentScriptbloxPage > 1 then fetchScriptBloxData(CurrentScriptbloxQuery, CurrentScriptbloxPage - 1) end
end)
NextPageBtn.Activated:Connect(function()
    fetchScriptBloxData(CurrentScriptbloxQuery, CurrentScriptbloxPage + 1)
end)

--====================================================
-- 7. FIREBASE REALTIME POLLER
--====================================================
startFirebasePoller = function()
    task.spawn(function()
        local lastSeenIds = {}
        while true do
            task.wait(1.5)
            local ok, res = pcall(function()
                return request_func({ Url = FirebaseURL, Method = "GET" })
            end)
            if not ok or not res or res.StatusCode ~= 200 or res.Body == "null" then
                continue
            end
            local success, decoded = pcall(function()
                return HttpService:JSONDecode(res.Body)
            end)
            if not success or type(decoded) ~= "table" then continue end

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
                if lastSeenIds[msgId] or renderedMessageIds[msgId] then
                    continue
                end
                lastSeenIds[msgId] = true
                renderedMessageIds[msgId] = true

                -- Skip pesan milik sendiri (sudah dirender lokal)
                if data.UserId == LocalPlayer.UserId and not data.IsSystem then
                    continue
                end

                if data.IsSystem then
                    addMessageToUI(nil, data.Text, nil, true)
                else
                    addMessageToUI(data.Sender, data.Text, data.UserId, false)
                    sendNotification(data.Sender, data.Text, data.UserId)
                end
            end
        end
    end)
end

--====================================================
-- 8. LOADING SEQUENCE + WELCOME SCREEN
--====================================================
task.spawn(function()
    startSamuraiGlow()
    typeWrite(Status, "> INITIALIZING NETWORK PROTOCOL...", 0.03)
    task.wait(0.5)
    typeWrite(Status, "> AUTHENTICATING USER...", 0.03)
    task.wait(0.5)
    typeWrite(Status, "> CONNECTING TO REALTIME FIREBASE DATABASE...", 0.03)
    task.wait(0.5)
    typeWrite(Status, "> LOADED SUCCESSFULLY!", 0.03)
    task.wait(0.5)

    if LoadScreenGui then LoadScreenGui:Destroy() end
    if Blur then Blur:Destroy() end
    if rgbConnection then rgbConnection:Disconnect() end

    if CoreGui:FindFirstChild("RiserYTWelcome") then
        CoreGui.RiserYTWelcome:Destroy()
    end

    local WelcomeScreen = Instance.new("ScreenGui")
    WelcomeScreen.Name = "RiserYTWelcome"
    WelcomeScreen.Parent = CoreGui
    WelcomeScreen.ResetOnSpawn = false
    WelcomeScreen.IgnoreGuiInset = true

    local FullscreenBlur = Instance.new("Frame")
    FullscreenBlur.Size = UDim2.new(2, 0, 2, 0)
    FullscreenBlur.Position = UDim2.new(-0.5, 0, -0.5, 0)
    FullscreenBlur.BackgroundColor3 = Color3.fromRGB(5, 5, 8)
    FullscreenBlur.BackgroundTransparency = 1
    FullscreenBlur.BorderSizePixel = 0
    FullscreenBlur.Parent = WelcomeScreen

    TweenService:Create(FullscreenBlur, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        BackgroundTransparency = 0.35
    }):Play()

    local WelcomeCard = Instance.new("Frame")
    WelcomeCard.Size = UDim2.new(0, 0, 0, 0)
    WelcomeCard.Position = UDim2.new(0.5, 0, 0.5, 0)
    WelcomeCard.BackgroundColor3 = SecondaryBG
    WelcomeCard.BorderSizePixel = 0
    WelcomeCard.ClipsDescendants = true
    WelcomeCard.Parent = WelcomeScreen

    local WCorner = Instance.new("UICorner")
    WCorner.CornerRadius = UDim.new(0, 16)
    WCorner.Parent = WelcomeCard

    local RGBStroke = Instance.new("UIStroke")
    RGBStroke.Thickness = 2.5
    RGBStroke.Parent = WelcomeCard

    TweenService:Create(WelcomeCard, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 380, 0, 230),
        Position = UDim2.new(0.5, -190, 0.5, -115)
    }):Play()

    task.spawn(function()
        while WelcomeCard and WelcomeCard.Parent do
            local hue = tick() % 6 / 6
            RGBStroke.Color = Color3.fromHSV(hue, 0.9, 1)
            task.wait()
        end
    end)

    local LogoBoxArea = Instance.new("Frame")
    LogoBoxArea.Size = UDim2.new(0, 60, 0, 60)
    LogoBoxArea.Position = UDim2.new(1, -75, 0, 15)
    LogoBoxArea.BackgroundColor3 = DarkBG
    LogoBoxArea.BorderSizePixel = 0
    LogoBoxArea.Parent = WelcomeCard

    local BoxCorner = Instance.new("UICorner")
    BoxCorner.CornerRadius = UDim.new(0, 12)
    BoxCorner.Parent = LogoBoxArea

    local BoxStroke = Instance.new("UIStroke")
    BoxStroke.Thickness = 1.5
    BoxStroke.Color = CurrentThemeColor
    BoxStroke.Parent = LogoBoxArea

    local YTLogo = Instance.new("ImageLabel")
    YTLogo.Size = UDim2.new(1, -10, 1, -10)
    YTLogo.Position = UDim2.new(0, 5, 0, 5)
    YTLogo.BackgroundTransparency = 1
    YTLogo.Image = "rbxthumb://type=Asset&id=91268967186916&w=150&h=150"
    YTLogo.ScaleType = Enum.ScaleType.Fit
    YTLogo.Parent = LogoBoxArea

    local YTTitle = Instance.new("TextLabel")
    YTTitle.Size = UDim2.new(1, -100, 0, 30)
    YTTitle.Position = UDim2.new(0, 15, 0, 15)
    YTTitle.BackgroundTransparency = 1
    YTTitle.Text = "▶ Riser_Scriptz911"
    YTTitle.TextColor3 = Color3.fromRGB(255, 60, 60)
    YTTitle.Font = Enum.Font.GothamBold
    YTTitle.TextSize = 17
    YTTitle.TextXAlignment = Enum.TextXAlignment.Left
    YTTitle.Parent = WelcomeCard

    local YTDesc = Instance.new("TextLabel")
    YTDesc.Size = UDim2.new(1, -30, 1, -105)
    YTDesc.Position = UDim2.new(0, 15, 0, 58)
    YTDesc.BackgroundTransparency = 1
    YTDesc.Text = ""
    YTDesc.TextColor3 = Color3.fromRGB(230, 230, 240)
    YTDesc.Font = Enum.Font.GothamMedium
    YTDesc.TextSize = 12.5
    YTDesc.TextWrapped = true
    YTDesc.TextXAlignment = Enum.TextXAlignment.Left
    YTDesc.TextYAlignment = Enum.TextYAlignment.Top
    YTDesc.Parent = WelcomeCard

    local OkBtn = Instance.new("TextButton")
    OkBtn.Size = UDim2.new(0, 130, 0, 36)
    OkBtn.Position = UDim2.new(0.5, -65, 1, -45)
    OkBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    OkBtn.Text = "Please Wait..."
    OkBtn.TextColor3 = Color3.fromRGB(140, 140, 150)
    OkBtn.Font = Enum.Font.GothamBold
    OkBtn.TextSize = 14
    OkBtn.Active = false
    OkBtn.AutoButtonColor = false
    OkBtn.Parent = WelcomeCard

    local OkCorner = Instance.new("UICorner")
    OkCorner.CornerRadius = UDim.new(0, 10)
    OkCorner.Parent = OkBtn

    local welcomeSound = Instance.new("Sound")
    welcomeSound.SoundId = "rbxassetid://9114223403"
    welcomeSound.Volume = 0.4
    welcomeSound.Looped = true
    welcomeSound.Parent = WelcomeScreen
    welcomeSound:Play()

    -- Auto-destroy welcome sound setelah 60 detik (safety)
    task.delay(60, function()
        if welcomeSound and welcomeSound.Parent then
            welcomeSound:Destroy()
        end
    end)

    local dedicationText = "Thank you for 500+ Subscribers! \n\nOur dedication and consistency show how we work tirelessly to bring you the best scripts and uploads. Enjoy the custom Rechat experience!"

    local welcomeClosed = false

    task.spawn(function()
        task.wait(0.4)

        local keyboardSound = Instance.new("Sound")
        keyboardSound.SoundId = "rbxassetid://130497862300439"
        keyboardSound.Volume = 0.5
        keyboardSound.Looped = true
        keyboardSound.Parent = WelcomeScreen
        keyboardSound:Play()

        for i = 1, #dedicationText do
            if not WelcomeCard or not WelcomeCard.Parent then break end
            YTDesc.Text = string.sub(dedicationText, 1, i)
            task.wait(0.02)
        end

        if keyboardSound then
            keyboardSound:Stop()
            keyboardSound:Destroy()
        end

        TweenService:Create(OkBtn, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = CurrentThemeColor
        }):Play()
        OkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        OkBtn.Text = "OK"
        OkBtn.Active = true

        OkBtn.MouseEnter:Connect(function()
            if OkBtn.Active then
                TweenService:Create(OkBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
                    Size = UDim2.new(0, 138, 0, 39),
                    Position = UDim2.new(0.5, -69, 1, -46.5)
                }):Play()
            end
        end)

        OkBtn.MouseLeave:Connect(function()
            if OkBtn.Active then
                TweenService:Create(OkBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
                    Size = UDim2.new(0, 130, 0, 36),
                    Position = UDim2.new(0.5, -65, 1, -45)
                }):Play()
            end
        end)

        OkBtn.Activated:Connect(function()
            if OkBtn.Active then
                if welcomeSound then welcomeSound:Destroy() end
                TweenService:Create(WelcomeCard, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
                    Size = UDim2.new(0, 0, 0, 0),
                    Position = UDim2.new(0.5, 0, 0.5, 0)
                }):Play()
                local fade = TweenService:Create(FullscreenBlur, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
                    BackgroundTransparency = 1
                })
                fade:Play()
                fade.Completed:Connect(function()
                    WelcomeScreen:Destroy()
                    welcomeClosed = true
                end)
            end
        end)
    end)

    -- ✅ FIX 9: event-driven, tidak blocking main thread
    repeat task.wait(0.1) until welcomeClosed

    ScreenGui.Enabled = true
    IsFullyLoaded = true

    broadcastJoinMessage()

    -- ✅ FIX 10: start poller (sekarang di fungsi terpisah, bisa dipanggil ulang)
    startFirebasePoller()
end)
