-- ============================================
-- PLAYER SELECTOR + ESP + TEMPEL + RESPAWN + TAUNT (COMPACT)
-- ============================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

-- ============================================
-- KONFIGURASI
-- ============================================
local CONFIG = {
    AttachDistance = 2,
    AttachHeight = 0,
    ESP_Enabled = true,
    ESP_Color = Color3.fromRGB(0, 255, 100),
    ESP_TextColor = Color3.fromRGB(255, 255, 255),
    TauntID = "Taunt_001",
}

local IsAttached = false
local CurrentTarget = nil
local ESP_Objects = {}
local AttachConn = nil

-- ============================================
-- REMOTE TAUNT
-- ============================================
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameEvents = ReplicatedStorage:WaitForChild("Game_Logic_Events", 10)
local TauntPrank = GameEvents and GameEvents:WaitForChild("TauntPrank", 10)
local TauntAction = TauntPrank and TauntPrank:WaitForChild("TauntC2SAction", 10)

-- ============================================
-- UTIL
-- ============================================
local function GetCharacter(player)
    local char = player and player.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
        or char:FindFirstChild("Torso")
        or char:FindFirstChild("UpperTorso")
    return char, root
end

local function SendTaunt()
    if not TauntAction then
        warn("[Taunt] Remote TauntC2SAction tidak ditemukan!")
        return false
    end
    local ok = pcall(function()
        TauntAction:FireServer(CONFIG.TauntID)
    end)
    return ok
end

-- ============================================
-- ESP (FIXED: handle respawn / character change)
-- ============================================
local function RemoveESP(player)
    local data = ESP_Objects[player]
    if data then
        for _, obj in ipairs(data) do
            if obj and obj.Parent then obj:Destroy() end
        end
        ESP_Objects[player] = nil
    end
end

local function ClearAllESP()
    for player, _ in pairs(ESP_Objects) do
        RemoveESP(player)
    end
end

-- cek apakah ESP player masih valid (billboard masih nempel di head yang ada)
local function IsESPValid(player)
    local data = ESP_Objects[player]
    if not data then return false end
    local billboard = data[1]
    if not billboard or not billboard.Parent then return false end
    local char = player.Character
    if not char then return false end
    local head = char:FindFirstChild("Head")
    if not head then return false end
    if billboard.Parent ~= head then return false end
    return true
end

local function CreateESP(player)
    if player == LocalPlayer then return end
    RemoveESP(player)

    local char = player.Character
    if not char then return end
    local head = char:FindFirstChild("Head")
    if not head then return end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "ESP_Info"
    billboard.Adornee = head
    billboard.Size = UDim2.new(0, 160, 0, 32)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = head

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = CONFIG.ESP_TextColor
    label.TextStrokeTransparency = 0
    label.Font = Enum.Font.GothamBold
    label.TextSize = 11
    label.Text = player.Name
    label.Parent = billboard

    local highlight = Instance.new("Highlight")
    highlight.Name = "ESP_Highlight"
    highlight.Adornee = char
    highlight.FillColor = CONFIG.ESP_Color
    highlight.FillTransparency = 0.7
    highlight.OutlineColor = CONFIG.ESP_Color
    highlight.OutlineTransparency = 0
    highlight.Parent = char

    ESP_Objects[player] = {billboard, highlight}
end

local function RefreshESP()
    if not CONFIG.ESP_Enabled then
        ClearAllESP()
        return
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            if p.Character and p.Character:FindFirstChild("Head") then
                -- FIX: cek validitas, bukan cuma "ada di tabel"
                if not IsESPValid(p) then
                    CreateESP(p)
                end
            else
                RemoveESP(p)
            end
        end
    end
end

local function UpdateESPDistance()
    if not CONFIG.ESP_Enabled then return end
    local myChar, myRoot = GetCharacter(LocalPlayer)
    if not myRoot then return end
    for player, data in pairs(ESP_Objects) do
        local _, root = GetCharacter(player)
        if root then
            local billboard = data[1]
            local label = billboard and billboard:FindFirstChildOfClass("TextLabel")
            if label then
                local dist = (root.Position - myRoot.Position).Magnitude
                label.Text = string.format("%s\n[%d studs]", player.Name, math.floor(dist + 0.5))
            end
        end
    end
end

-- FIX: hook CharacterAdded per player
local function HookPlayer(player)
    if player == LocalPlayer then return end

    player.CharacterAdded:Connect(function(char)
        local head
        local timeout = 0
        repeat
            head = char:FindFirstChild("Head")
            if not head then task.wait(0.1) end
            timeout = timeout + 0.1
        until head or timeout > 5

        if head and CONFIG.ESP_Enabled then
            RemoveESP(player)
            CreateESP(player)
        end
    end)

    -- kalau character sudah ada saat hook dipasang
    if player.Character and CONFIG.ESP_Enabled then
        if not IsESPValid(player) then
            CreateESP(player)
        end
    end
end

-- ============================================
-- TEMPEL
-- ============================================
local function StopAttach()
    IsAttached = false
    if AttachConn then
        AttachConn:Disconnect()
        AttachConn = nil
    end
end

local function StartAttach()
    if IsAttached then return end
    if not CurrentTarget then return end
    IsAttached = true

    AttachConn = RunService.Heartbeat:Connect(function()
        if not IsAttached then return end
        local _, targetRoot = GetCharacter(CurrentTarget)
        local myChar, myRoot = GetCharacter(LocalPlayer)
        if not targetRoot or not myRoot then return end

        local behindPos = targetRoot.Position
            - (targetRoot.CFrame.LookVector * CONFIG.AttachDistance)
            + Vector3.new(0, CONFIG.AttachHeight, 0)

        myRoot.CFrame = CFrame.lookAt(behindPos, targetRoot.Position)
    end)
end

-- ============================================
-- RESPAWN
-- ============================================
local function DoRespawn()
    local char = LocalPlayer.Character
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if humanoid then
        pcall(function() LocalPlayer:LoadCharacter() end)
        task.wait(0.1)
        if LocalPlayer.Character == char then
            pcall(function() humanoid.Health = 0 end)
        end
    else
        pcall(function() LocalPlayer:LoadCharacter() end)
    end
end

-- ============================================
-- GUI (COMPACT)
-- ============================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AttachGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 210, 0, 316)
Panel.Position = UDim2.new(0, 15, 0, 15)
Panel.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
Panel.BorderSizePixel = 0
Panel.Parent = ScreenGui

local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 22)
TitleBar.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Panel

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -44, 1, 0)
Title.BackgroundTransparency = 1
Title.Text = "Attach • Selector"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 10
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Position = UDim2.new(0, 6, 0, 0)
Title.Parent = TitleBar

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 22, 1, 0)
MinBtn.Position = UDim2.new(1, -44, 0, 0)
MinBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 100)
MinBtn.BorderSizePixel = 0
MinBtn.Text = "—"
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 11
MinBtn.Parent = TitleBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 22, 1, 0)
CloseBtn.Position = UDim2.new(1, -22, 0, 0)
CloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "✕"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 11
CloseBtn.Parent = TitleBar

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, 0, 1, -22)
Content.Position = UDim2.new(0, 0, 0, 22)
Content.BackgroundTransparency = 1
Content.Parent = Panel

local SearchBox = Instance.new("TextBox")
SearchBox.Size = UDim2.new(1, -14, 0, 22)
SearchBox.Position = UDim2.new(0, 7, 0, 6)
SearchBox.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
SearchBox.BorderSizePixel = 0
SearchBox.PlaceholderText = "🔍 Cari player..."
SearchBox.Text = ""
SearchBox.TextColor3 = Color3.fromRGB(255, 255, 255)
SearchBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 160)
SearchBox.Font = Enum.Font.Gotham
SearchBox.TextSize = 10
SearchBox.Parent = Content

local ListFrame = Instance.new("ScrollingFrame")
ListFrame.Size = UDim2.new(1, -14, 0, 135)
ListFrame.Position = UDim2.new(0, 7, 0, 32)
ListFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
ListFrame.BorderSizePixel = 0
ListFrame.ScrollBarThickness = 3
ListFrame.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
ListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ListFrame.Parent = Content

local ListLayout = Instance.new("UIListLayout")
ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ListLayout.Padding = UDim.new(0, 2)
ListLayout.Parent = ListFrame

local ListPadding = Instance.new("UIPadding")
ListPadding.PaddingTop = UDim.new(0, 2)
ListPadding.PaddingBottom = UDim.new(0, 2)
ListPadding.PaddingLeft = UDim.new(0, 2)
ListPadding.PaddingRight = UDim.new(0, 2)
ListPadding.Parent = ListFrame

local TargetLabel = Instance.new("TextLabel")
TargetLabel.Size = UDim2.new(1, -14, 0, 16)
TargetLabel.Position = UDim2.new(0, 7, 0, 172)
TargetLabel.BackgroundTransparency = 1
TargetLabel.Text = "Target: -"
TargetLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
TargetLabel.Font = Enum.Font.Gotham
TargetLabel.TextSize = 9
TargetLabel.TextXAlignment = Enum.TextXAlignment.Left
TargetLabel.Parent = Content

local StartBtn = Instance.new("TextButton")
StartBtn.Size = UDim2.new(0.5, -11, 0, 22)
StartBtn.Position = UDim2.new(0, 7, 0, 192)
StartBtn.BackgroundColor3 = Color3.fromRGB(0, 170, 90)
StartBtn.BorderSizePixel = 0
StartBtn.Text = "▶ TEMPEL"
StartBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
StartBtn.Font = Enum.Font.GothamBold
StartBtn.TextSize = 10
StartBtn.Parent = Content

local StopBtn = Instance.new("TextButton")
StopBtn.Size = UDim2.new(0.5, -11, 0, 22)
StopBtn.Position = UDim2.new(0.5, 4, 0, 192)
StopBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
StopBtn.BorderSizePixel = 0
StopBtn.Text = "■ LEPAS"
StopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
StopBtn.Font = Enum.Font.GothamBold
StopBtn.TextSize = 10
StopBtn.Parent = Content

local ESPToggle = Instance.new("TextButton")
ESPToggle.Size = UDim2.new(1, -14, 0, 22)
ESPToggle.Position = UDim2.new(0, 7, 0, 218)
ESPToggle.BackgroundColor3 = Color3.fromRGB(0, 120, 200)
ESPToggle.BorderSizePixel = 0
ESPToggle.Text = "ESP: ON"
ESPToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
ESPToggle.Font = Enum.Font.GothamBold
ESPToggle.TextSize = 10
ESPToggle.Parent = Content

local RespawnBtn = Instance.new("TextButton")
RespawnBtn.Size = UDim2.new(1, -14, 0, 22)
RespawnBtn.Position = UDim2.new(0, 7, 0, 244)
RespawnBtn.BackgroundColor3 = Color3.fromRGB(180, 120, 0)
RespawnBtn.BorderSizePixel = 0
RespawnBtn.Text = "⟳ RESPAWN"
RespawnBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RespawnBtn.Font = Enum.Font.GothamBold
RespawnBtn.TextSize = 10
RespawnBtn.Parent = Content

local TauntBtn = Instance.new("TextButton")
TauntBtn.Size = UDim2.new(1, -14, 0, 22)
TauntBtn.Position = UDim2.new(0, 7, 0, 270)
TauntBtn.BackgroundColor3 = Color3.fromRGB(140, 60, 200)
TauntBtn.BorderSizePixel = 0
TauntBtn.Text = "♪ TAUNT"
TauntBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TauntBtn.Font = Enum.Font.GothamBold
TauntBtn.TextSize = 10
TauntBtn.Parent = Content

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -14, 0, 16)
StatusLabel.Position = UDim2.new(0, 7, 0, 296)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Status: Idle"
StatusLabel.TextColor3 = Color3.fromRGB(160, 160, 180)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 9
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Parent = Content

-- ============================================
-- PLAYER LIST
-- ============================================
local function GetFilteredPlayers(query)
    query = string.lower(query or "")
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local nameMatch = string.find(string.lower(p.Name), query, 1, true)
            local dispMatch = string.find(string.lower(p.DisplayName), query, 1, true)
            if query == "" or nameMatch or dispMatch then
                table.insert(list, p)
            end
        end
    end
    table.sort(list, function(a, b) return a.Name < b.Name end)
    return list
end

local function BuildPlayerList()
    for _, child in ipairs(ListFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local list = GetFilteredPlayers(SearchBox.Text)
    for i, p in ipairs(list) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 20)
        btn.BackgroundColor3 = (p == CurrentTarget)
            and Color3.fromRGB(0, 120, 80)
            or Color3.fromRGB(45, 45, 58)
        btn.BorderSizePixel = 0
        btn.Text = string.format("%s • @%s", p.DisplayName, p.Name)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 9
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.LayoutOrder = i
        btn.Parent = ListFrame

        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 6)
        pad.Parent = btn

        btn.MouseButton1Click:Connect(function()
            CurrentTarget = p
            TargetLabel.Text = "Target: " .. p.DisplayName .. " (@" .. p.Name .. ")"
            BuildPlayerList()
        end)
    end
    ListFrame.CanvasSize = UDim2.new(0, 0, 0, #list * 22)
end

SearchBox:GetPropertyChangedSignal("Text"):Connect(BuildPlayerList)

-- ============================================
-- DRAG
-- ============================================
local dragging, dragStart, startPos
TitleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

TitleBar.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Panel.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)

-- ============================================
-- MINIMIZE / CLOSE
-- ============================================
local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    Content.Visible = not minimized
    if minimized then
        Panel.Size = UDim2.new(0, 210, 0, 22)
        MinBtn.Text = "▢"
    else
        Panel.Size = UDim2.new(0, 210, 0, 316)
        MinBtn.Text = "—"
    end
end)

-- Confirm popup
local ConfirmGui = Instance.new("Frame")
ConfirmGui.Size = UDim2.new(0, 190, 0, 80)
ConfirmGui.Position = UDim2.new(0.5, -95, 0.5, -40)
ConfirmGui.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
ConfirmGui.BorderSizePixel = 0
ConfirmGui.Visible = false
ConfirmGui.Parent = ScreenGui

local ConfirmTitle = Instance.new("TextLabel")
ConfirmTitle.Size = UDim2.new(1, -14, 0, 20)
ConfirmTitle.Position = UDim2.new(0, 7, 0, 5)
ConfirmTitle.BackgroundTransparency = 1
ConfirmTitle.Text = "Yakin?"
ConfirmTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
ConfirmTitle.Font = Enum.Font.GothamBold
ConfirmTitle.TextSize = 10
ConfirmTitle.Parent = ConfirmGui

local ConfirmMsg = Instance.new("TextLabel")
ConfirmMsg.Size = UDim2.new(1, -14, 0, 14)
ConfirmMsg.Position = UDim2.new(0, 7, 0, 24)
ConfirmMsg.BackgroundTransparency = 1
ConfirmMsg.Text = ""
ConfirmMsg.TextColor3 = Color3.fromRGB(200, 200, 200)
ConfirmMsg.Font = Enum.Font.Gotham
ConfirmMsg.TextSize = 8
ConfirmMsg.Parent = ConfirmGui

local YesBtn = Instance.new("TextButton")
YesBtn.Size = UDim2.new(0.5, -11, 0, 22)
YesBtn.Position = UDim2.new(0, 7, 0, 48)
YesBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
YesBtn.BorderSizePixel = 0
YesBtn.Text = "YA"
YesBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
YesBtn.Font = Enum.Font.GothamBold
YesBtn.TextSize = 9
YesBtn.Parent = ConfirmGui

local NoBtn = Instance.new("TextButton")
NoBtn.Size = UDim2.new(0.5, -11, 0, 22)
NoBtn.Position = UDim2.new(0.5, 4, 0, 48)
NoBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 100)
NoBtn.BorderSizePixel = 0
NoBtn.Text = "TIDAK"
NoBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
NoBtn.Font = Enum.Font.GothamBold
NoBtn.TextSize = 9
NoBtn.Parent = ConfirmGui

local pendingAction = nil

local function ShowConfirm(title, msg, action)
    ConfirmTitle.Text = title
    ConfirmMsg.Text = msg
    pendingAction = action
    ConfirmGui.Visible = true
end

NoBtn.MouseButton1Click:Connect(function()
    ConfirmGui.Visible = false
    pendingAction = nil
end)

YesBtn.MouseButton1Click:Connect(function()
    ConfirmGui.Visible = false
    local act = pendingAction
    pendingAction = nil
    if act then act() end
end)

CloseBtn.MouseButton1Click:Connect(function()
    ShowConfirm("Yakin mau close?", "Script berhenti & ESP mati.", function()
        StopAttach()
        ClearAllESP()
        CONFIG.ESP_Enabled = false
        ScreenGui:Destroy()
    end)
end)

RespawnBtn.MouseButton1Click:Connect(function()
    ShowConfirm("Yakin mau respawn?", "Karakter akan di-reset.", function()
        StopAttach()
        StatusLabel.Text = "Status: Respawn..."
        DoRespawn()
    end)
end)

-- ============================================
-- EVENT
-- ============================================
StartBtn.MouseButton1Click:Connect(function()
    if not CurrentTarget then
        TargetLabel.Text = "Target: (pilih dulu!)"
        return
    end
    if not CurrentTarget.Parent then
        TargetLabel.Text = "Target keluar game"
        return
    end
    StartAttach()
    StatusLabel.Text = "Status: Nempel ke " .. CurrentTarget.Name
end)

StopBtn.MouseButton1Click:Connect(function()
    StopAttach()
    StatusLabel.Text = "Status: Lepas"
end)

ESPToggle.MouseButton1Click:Connect(function()
    CONFIG.ESP_Enabled = not CONFIG.ESP_Enabled
    ESPToggle.Text = CONFIG.ESP_Enabled and "ESP: ON" or "ESP: OFF"
    if not CONFIG.ESP_Enabled then
        ClearAllESP()
    else
        -- refresh + hook ulang semua player
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                if not IsESPValid(p) then
                    CreateESP(p)
                end
            end
        end
    end
end)

TauntBtn.MouseButton1Click:Connect(function()
    local ok = SendTaunt()
    if ok then
        StatusLabel.Text = "Status: Taunt terkirim (" .. CONFIG.TauntID .. ")"
    else
        StatusLabel.Text = "Status: Taunt gagal!"
    end
end)

-- ============================================
-- HOOK PLAYER (CharacterAdded)
-- ============================================
for _, p in ipairs(Players:GetPlayers()) do
    HookPlayer(p)
end

Players.PlayerAdded:Connect(function(p)
    HookPlayer(p)
    task.wait(0.5)
    BuildPlayerList()
end)

Players.PlayerRemoving:Connect(function(p)
    RemoveESP(p)
    if CurrentTarget == p then
        CurrentTarget = nil
        StopAttach()
        TargetLabel.Text = "Target: -"
        StatusLabel.Text = "Status: Idle"
    end
end)

-- ============================================
-- LOOPS
-- ============================================
task.spawn(function()
    while ScreenGui.Parent do
        RefreshESP()
        BuildPlayerList()
        task.wait(1)
    end
end)

RunService.RenderStepped:Connect(UpdateESPDistance)

-- Init
ESPToggle.Text = CONFIG.ESP_Enabled and "ESP: ON" or "ESP: OFF"
BuildPlayerList()
RefreshESP()
