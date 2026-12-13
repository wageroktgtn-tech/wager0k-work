-- wager0k work v17 | Menu Occlusion for ESP (Hides Drawing ESP Behind Open Menu) + 120 FPS
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

local Vec2 = Vector2.new
local CFnew = CFrame.new
local ColorRGB = Color3.fromRGB
local ColorHSV = Color3.fromHSV
local floor = math.floor
local clamp = math.clamp
local max = math.max
local sin = math.sin
local cos = math.cos
local atan2 = math.atan2

local function GetSafeGuiParent()
    if type(gethui) == "function" then
        local ok, res = pcall(gethui)
        if ok and res then return res end
    end
    local ok = pcall(function() return CoreGui.Name end)
    if ok then return CoreGui end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local GuiParent = GetSafeGuiParent()

for _, name in ipairs({"Wager0k_v12", "Wager0k_v13", "Wager0k_v14", "Wager0k_v15", "Wager0k_v16", "Wager0k_v17", "Wager0k_Work_UI", "KubaStreet_v10"}) do
    local old = GuiParent:FindFirstChild(name)
    if old then old:Destroy() end
end

local OrigLighting = {
    ClockTime = Lighting.ClockTime,
    Brightness = Lighting.Brightness,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart,
    FogColor = Lighting.FogColor,
    GlobalShadows = Lighting.GlobalShadows,
    FOV = Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView or 70
}

local Config = {
    -- ASSIST
    Aimbot_Enabled = true,
    Visible_Only = false,
    Switch_Delay = 60,
    Aim_Speed_X = 28,
    Aim_Speed_Y = 26,
    Show_FOV = true,
    FOV_Radius = 140,
    Hitbox_Priorities = {
        Head = 1,
        Torso = 2,
        Arms = 3,
        Legs = 4
    },

    -- VISUALS
    ESP_Master = true,
    ESP_Boxes = true,
    ESP_BoxFill = false,
    ESP_BoxFillTransp = 0.85,
    ESP_Skeleton = true,
    Skeleton_HeadCircle = true,
    Skeleton_MaxDist = 200,
    ESP_HealthBar = true,
    ESP_Names = true,
    ESP_Distance = true,
    ESP_Weapon = true,
    ESP_Tracers = false,
    Tracer_Origin = "Bottom",
    ESP_OffscreenArrows = false,
    Max_ESP_Dist = 900,

    -- WORLD
    World_Override = false,
    World_Time = 14,
    World_Brightness = 2,
    World_Fullbright = false,
    World_NoShadows = false,
    World_CustomFog = false,
    World_FogEnd = 450,
    Camera_CustomFOV = false,
    Camera_FOV = 85,

    -- COLORS
    Accent = ColorRGB(124, 108, 246),
    Box_Color = ColorRGB(124, 108, 246),
    BoxFill_Color = ColorRGB(124, 108, 246),
    Skeleton_Color = ColorRGB(240, 242, 252),
    Tracer_Color = ColorRGB(124, 108, 246),
    Arrow_Color = ColorRGB(245, 85, 105),
    FOV_Color = ColorRGB(124, 108, 246),
    World_AmbientColor = ColorRGB(130, 120, 175),
    World_FogColor = ColorRGB(35, 32, 55),

    MenuKey = Enum.KeyCode.Insert
}

local Running = true
local MenuOpen = true
local Connections = {}
local DrawingRegistry = {}
local ESP_Pool = {}
local TargetList = {}
local LastTargetSwitch = 0
local LastTargetModel = nil

local function NewDraw(drawType)
    local ok, obj = pcall(Drawing.new, drawType)
    if ok and (type(obj) == "table" or type(obj) == "userdata") then
        DrawingRegistry[#DrawingRegistry + 1] = obj
        return obj
    end
    return {}
end

local FOVCircle = NewDraw("Circle")
FOVCircle.Thickness = 1.3
FOVCircle.NumSides = 36
FOVCircle.Radius = Config.FOV_Radius
FOVCircle.Filled = false
FOVCircle.Visible = Config.Show_FOV
FOVCircle.Color = Config.FOV_Color
FOVCircle.Transparency = 0.8

local function ApplyWorldSettings()
    pcall(function()
        if Config.World_Override then
            Lighting.ClockTime = Config.World_Time
            Lighting.Brightness = Config.World_Fullbright and 4 or Config.World_Brightness
            Lighting.Ambient = Config.World_Fullbright and ColorRGB(220, 220, 220) or Config.World_AmbientColor
            Lighting.OutdoorAmbient = Config.World_Fullbright and ColorRGB(220, 220, 220) or Config.World_AmbientColor
            Lighting.GlobalShadows = not Config.World_NoShadows
        else
            Lighting.ClockTime = OrigLighting.ClockTime
            Lighting.Brightness = OrigLighting.Brightness
            Lighting.Ambient = OrigLighting.Ambient
            Lighting.OutdoorAmbient = OrigLighting.OutdoorAmbient
            Lighting.GlobalShadows = OrigLighting.GlobalShadows
        end

        if Config.World_CustomFog then
            Lighting.FogStart = 0
            Lighting.FogEnd = Config.World_FogEnd
            Lighting.FogColor = Config.World_FogColor
        else
            Lighting.FogStart = OrigLighting.FogStart
            Lighting.FogEnd = OrigLighting.FogEnd
            Lighting.FogColor = OrigLighting.FogColor
        end

        local cam = Workspace.CurrentCamera
        if cam then
            cam.FieldOfView = Config.Camera_CustomFOV and Config.Camera_FOV or OrigLighting.FOV
        end
    end)
end

local function RemoveModelESP(model)
    local objs = ESP_Pool[model]
    if objs then
        if objs.Bones then
            for i = 1, 6 do pcall(function() objs.Bones[i].Visible = false; objs.Bones[i]:Remove() end) end
        end
        if objs.HeadCircle then pcall(function() objs.HeadCircle.Visible = false; objs.HeadCircle:Remove() end) end
        pcall(function() objs.Box.Visible = false; objs.Box:Remove() end)
        pcall(function() objs.FillBox.Visible = false; objs.FillBox:Remove() end)
        pcall(function() objs.HpFill.Visible = false; objs.HpFill:Remove() end)
        pcall(function() objs.TopText.Visible = false; objs.TopText:Remove() end)
        pcall(function() objs.BotText.Visible = false; objs.BotText:Remove() end)
        pcall(function() objs.Tracer.Visible = false; objs.Tracer:Remove() end)
        pcall(function() objs.ArrowL.Visible = false; objs.ArrowL:Remove() end)
        pcall(function() objs.ArrowR.Visible = false; objs.ArrowR:Remove() end)
        ESP_Pool[model] = nil
    end
end

local function UnloadScript()
    Running = false
    MenuOpen = false

    for i = 1, #Connections do
        local conn = Connections[i]
        if conn and conn.Connected then conn:Disconnect() end
    end
    table.clear(Connections)
    table.clear(TargetList)

    for i = 1, #DrawingRegistry do
        local d = DrawingRegistry[i]
        pcall(function()
            d.Visible = false
            d:Remove()
        end)
    end
    table.clear(DrawingRegistry)

    for model, _ in pairs(ESP_Pool) do
        RemoveModelESP(model)
    end

    Config.World_Override = false
    Config.World_CustomFog = false
    Config.Camera_CustomFOV = false
    ApplyWorldSettings()

    local ui = GuiParent:FindFirstChild("Wager0k_v17")
    if ui then ui:Destroy() end
    print("[wager0k work] v17 unloaded.")
end

local function GetOrCreateESP(model)
    local existing = ESP_Pool[model]
    if existing then return existing end

    local box = NewDraw("Square")
    box.Thickness = 1.4
    box.Filled = false
    box.Color = Config.Box_Color
    box.Visible = false

    local fillBox = NewDraw("Square")
    fillBox.Thickness = 0
    fillBox.Filled = true
    fillBox.Color = Config.BoxFill_Color
    fillBox.Transparency = 0.15
    fillBox.Visible = false

    local hpFill = NewDraw("Line")
    hpFill.Thickness = 2.0
    hpFill.Color = ColorRGB(75, 235, 135)
    hpFill.Visible = false

    local topText = NewDraw("Text")
    topText.Size = 12
    topText.Center = true
    topText.Outline = false
    topText.Color = ColorRGB(242, 244, 252)
    topText.Visible = false

    local botText = NewDraw("Text")
    botText.Size = 11
    botText.Center = true
    botText.Outline = false
    botText.Color = ColorRGB(165, 175, 200)
    botText.Visible = false

    local tracer = NewDraw("Line")
    tracer.Thickness = 1
    tracer.Color = Config.Tracer_Color
    tracer.Transparency = 0.6
    tracer.Visible = false

    local arrowL = NewDraw("Line")
    arrowL.Thickness = 1.8
    arrowL.Color = Config.Arrow_Color
    arrowL.Visible = false

    local arrowR = NewDraw("Line")
    arrowR.Thickness = 1.8
    arrowR.Color = Config.Arrow_Color
    arrowR.Visible = false

    local entry = {
        IsVisible = false,
        SkelVisible = false,
        Bones = nil,
        HeadCircle = nil,
        Box = box,
        FillBox = fillBox,
        HpFill = hpFill,
        TopText = topText,
        BotText = botText,
        Tracer = tracer,
        ArrowL = arrowL,
        ArrowR = arrowR
    }
    ESP_Pool[model] = entry
    return entry
end

local function EnsureSkeletonObjects(objs)
    if objs.Bones then return end
    local bones = {}
    for i = 1, 6 do
        local b = NewDraw("Line")
        b.Thickness = 1.3
        b.Color = Config.Skeleton_Color
        b.Visible = false
        bones[i] = b
    end
    local hc = NewDraw("Circle")
    hc.Thickness = 1.3
    hc.NumSides = 12
    hc.Filled = false
    hc.Color = Config.Skeleton_Color
    hc.Visible = false

    objs.Bones = bones
    objs.HeadCircle = hc
end

local function HideSkeleton(objs)
    if not objs.SkelVisible then return end
    objs.SkelVisible = false
    if objs.Bones then
        for i = 1, 6 do objs.Bones[i].Visible = false end
    end
    if objs.HeadCircle then objs.HeadCircle.Visible = false end
end

local function HideESP(objs)
    if not objs.IsVisible then return end
    objs.IsVisible = false
    HideSkeleton(objs)
    objs.Box.Visible = false
    objs.FillBox.Visible = false
    objs.HpFill.Visible = false
    objs.TopText.Visible = false
    objs.BotText.Visible = false
    objs.Tracer.Visible = false
    objs.ArrowL.Visible = false
    objs.ArrowR.Visible = false
end

local function SetBone(line, p1, p2)
    if p1 and p2 then
        line.From = p1
        line.To = p2
        line.Color = Config.Skeleton_Color
        line.Visible = true
    else
        line.Visible = false
    end
end

local function DrawFastSkeleton(objs, entry, cam, viewportY)
    EnsureSkeletonObjects(objs)
    local head = entry.Head
    local torso = entry.Torso
    if not (head and head.Parent and torso and torso.Parent) then
        HideSkeleton(objs)
        return
    end

    local hp, hvis = cam:WorldToViewportPoint(head.Position)
    local tp, tvis = cam:WorldToViewportPoint(torso.Position)
    if not (hvis and tvis and hp.Z > 0 and tp.Z > 0) then
        HideSkeleton(objs)
        return
    end

    objs.SkelVisible = true
    local head2D = Vec2(hp.X, hp.Y)
    local torso2D = Vec2(tp.X, tp.Y)
    local b = objs.Bones

    if Config.Skeleton_HeadCircle then
        objs.HeadCircle.Position = head2D
        objs.HeadCircle.Radius = clamp((viewportY * 0.32) / hp.Z, 2.5, 22)
        objs.HeadCircle.Color = Config.Skeleton_Color
        objs.HeadCircle.Visible = true
    else
        objs.HeadCircle.Visible = false
    end

    local function P2D(part)
        if not part or not part.Parent then return nil end
        local p, v = cam:WorldToViewportPoint(part.Position)
        return (v and p.Z > 0) and Vec2(p.X, p.Y) or nil
    end

    local pelvis2D = entry.LowerTorso and P2D(entry.LowerTorso) or torso2D
    SetBone(b[1], head2D, torso2D)
    SetBone(b[2], torso2D, pelvis2D)
    SetBone(b[3], torso2D, P2D(entry.LHand))
    SetBone(b[4], torso2D, P2D(entry.RHand))
    SetBone(b[5], pelvis2D, P2D(entry.LFoot))
    SetBone(b[6], pelvis2D, P2D(entry.RFoot))
end

local function FindBodyPart(model, names)
    for _, n in ipairs(names) do
        local p = model:FindFirstChild(n, true)
        if p and p:IsA("BasePart") then return p end
    end
    return nil
end

local function RegisterModel(model, displayName, seenSet, outList)
    if not model or not model:IsA("Model") or seenSet[model] then return end
    if model == LocalPlayer.Character or model.Name == LocalPlayer.Name then return end
    if model.Name == "Crouch" or model.Name == "Camera" then return end

    local hum = model:FindFirstChildWhichIsA("Humanoid", true)
    if not hum or hum.Health <= 0 then return end

    local root = FindBodyPart(model, {"HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso"})
        or model.PrimaryPart
        or model:FindFirstChildWhichIsA("BasePart", true)

    if not root then return end

    local plr = Players:GetPlayerFromCharacter(model)
    if not plr and not displayName and not model:FindFirstChild("Head", true) then return end

    seenSet[model] = true
    outList[#outList + 1] = {
        Model = model,
        Name = displayName or (plr and plr.Name) or model.Name,
        Hum = hum,
        Root = root,
        Head = FindBodyPart(model, {"Head"}) or root,
        Torso = FindBodyPart(model, {"UpperTorso", "Torso"}) or root,
        LowerTorso = FindBodyPart(model, {"LowerTorso"}),
        LHand = FindBodyPart(model, {"LeftHand", "Left Arm", "LeftLowerArm"}),
        RHand = FindBodyPart(model, {"RightHand", "Right Arm", "RightLowerArm"}),
        LFoot = FindBodyPart(model, {"LeftFoot", "Left Leg", "LeftLowerLeg"}),
        RFoot = FindBodyPart(model, {"RightFoot", "Right Leg", "RightLowerLeg"})
    }
end

local function RefreshTargetList()
    local newList = {}
    local seen = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            if plr.Character and plr.Character.Parent then
                RegisterModel(plr.Character, plr.Name, seen, newList)
            else
                local m = Workspace:FindFirstChild(plr.Name)
                if m and m:IsA("Model") then
                    RegisterModel(m, plr.Name, seen, newList)
                end
            end
        end
    end

    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Model") then
            RegisterModel(child, nil, seen, newList)
        elseif child:IsA("Folder") then
            for _, sub in ipairs(child:GetChildren()) do
                if sub:IsA("Model") then
                    RegisterModel(sub, nil, seen, newList)
                end
            end
        end
    end

    for model, _ in pairs(ESP_Pool) do
        if not seen[model] then
            RemoveModelESP(model)
        end
    end

    TargetList = newList
end

local SharedRayParams = RaycastParams.new()
SharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
SharedRayParams.IgnoreWater = true

local function IsTargetVisible(cam, targetPart, targetChar)
    if not Config.Visible_Only then return true end
    local currentOrigin = cam.CFrame.Position
    local targetPos = targetPart.Position
    SharedRayParams.FilterDescendantsInstances = {LocalPlayer.Character, cam}

    for _ = 1, 3 do
        local dir = targetPos - currentOrigin
        if dir.Magnitude < 0.5 then return true end

        local result = Workspace:Raycast(currentOrigin, dir, SharedRayParams)
        if not result or not result.Instance then return true end

        local hit = result.Instance
        if hit:IsDescendantOf(targetChar) then return true end
        if hit.Transparency < 0.85 then return false end

        currentOrigin = result.Position + dir.Unit * 0.15
    end
    return false
end

local function GetBestAimPart(entry)
    local bestPart = nil
    local bestPrio = 99

    local candidates = {
        {Part = entry.Head, Prio = Config.Hitbox_Priorities.Head},
        {Part = entry.Torso or entry.Root, Prio = Config.Hitbox_Priorities.Torso},
        {Part = entry.LHand, Prio = Config.Hitbox_Priorities.Arms},
        {Part = entry.LFoot, Prio = Config.Hitbox_Priorities.Legs}
    }

    for i = 1, 4 do
        local c = candidates[i]
        if c.Part and c.Part.Parent and c.Prio < 4 and c.Prio < bestPrio then
            bestPrio = c.Prio
            bestPart = c.Part
        end
    end
    return bestPart or entry.Head or entry.Root
end

-- =========================================================================
-- ПРИВАТНОЕ МЕНЮ "wager0k work"
-- =========================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "Wager0k_v17"
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 9999
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GuiParent

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 750, 0, 465)
MainFrame.Position = UDim2.new(0.5, -375, 0.5, -232)
MainFrame.BackgroundColor3 = ColorRGB(14, 15, 20)
MainFrame.BorderSizePixel = 1
MainFrame.BorderColor3 = ColorRGB(32, 34, 44)
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Visible = MenuOpen
MainFrame.Parent = ScreenGui

local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 108, 1, 0)
Sidebar.BackgroundColor3 = ColorRGB(17, 18, 24)
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainFrame

local SideDivider = Instance.new("Frame")
SideDivider.Size = UDim2.new(0, 1, 1, 0)
SideDivider.Position = UDim2.new(1, -1, 0, 0)
SideDivider.BackgroundColor3 = ColorRGB(30, 32, 42)
SideDivider.BorderSizePixel = 0
SideDivider.Parent = Sidebar

local BrandTitle = Instance.new("TextLabel")
BrandTitle.Size = UDim2.new(1, -12, 0, 18)
BrandTitle.Position = UDim2.new(0, 10, 0, 12)
BrandTitle.BackgroundTransparency = 1
BrandTitle.Text = "wager0k"
BrandTitle.TextColor3 = ColorRGB(244, 246, 255)
BrandTitle.Font = Enum.Font.GothamBlack
BrandTitle.TextSize = 15
BrandTitle.TextXAlignment = Enum.TextXAlignment.Left
BrandTitle.Parent = Sidebar

local BrandSub = Instance.new("TextLabel")
BrandSub.Size = UDim2.new(1, -12, 0, 14)
BrandSub.Position = UDim2.new(0, 10, 0, 30)
BrandSub.BackgroundTransparency = 1
BrandSub.Text = "work"
BrandSub.TextColor3 = Config.Accent
BrandSub.Font = Enum.Font.GothamBold
BrandSub.TextSize = 12
BrandSub.TextXAlignment = Enum.TextXAlignment.Left
BrandSub.Parent = Sidebar

local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, -16, 0, 26)
UnloadBtn.Position = UDim2.new(0, 8, 1, -34)
UnloadBtn.BackgroundColor3 = ColorRGB(34, 20, 26)
UnloadBtn.BorderSizePixel = 1
UnloadBtn.BorderColor3 = ColorRGB(130, 45, 58)
UnloadBtn.Text = "UNLOAD"
UnloadBtn.TextColor3 = ColorRGB(240, 95, 110)
UnloadBtn.Font = Enum.Font.GothamBold
UnloadBtn.TextSize = 10
UnloadBtn.Parent = Sidebar
Connections[#Connections + 1] = UnloadBtn.MouseButton1Click:Connect(UnloadScript)

local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -110, 1, 0)
ContentArea.Position = UDim2.new(0, 109, 0, 0)
ContentArea.BackgroundTransparency = 1
ContentArea.Parent = MainFrame

local Pages = {}
local TabItems = {}
local AccentUpdaters = {}

local function RegisterAccent(fn)
    AccentUpdaters[#AccentUpdaters + 1] = fn
end

local function ApplyThemeAccent(newColor)
    Config.Accent = newColor
    BrandSub.TextColor3 = newColor
    for i = 1, #AccentUpdaters do
        pcall(AccentUpdaters[i], newColor)
    end
end

local function CreateSidebarTab(tabName, glyph, index)
    local Btn = Instance.new("TextButton")
    Btn.Size = UDim2.new(1, -2, 0, 46)
    Btn.Position = UDim2.new(0, 0, 0, 58 + (index - 1) * 48)
    Btn.BackgroundColor3 = (index == 1) and ColorRGB(25, 27, 36) or ColorRGB(17, 18, 24)
    Btn.BorderSizePixel = 0
    Btn.Text = ""
    Btn.AutoButtonColor = false
    Btn.Parent = Sidebar

    local ActiveBar = Instance.new("Frame")
    ActiveBar.Size = UDim2.new(0, 2, 1, 0)
    ActiveBar.BackgroundColor3 = Config.Accent
    ActiveBar.BorderSizePixel = 0
    ActiveBar.Visible = (index == 1)
    ActiveBar.Parent = Btn

    local IconLbl = Instance.new("TextLabel")
    IconLbl.Size = UDim2.new(0, 22, 1, 0)
    IconLbl.Position = UDim2.new(0, 10, 0, 0)
    IconLbl.BackgroundTransparency = 1
    IconLbl.Text = glyph
    IconLbl.TextColor3 = (index == 1) and Config.Accent or ColorRGB(130, 136, 155)
    IconLbl.Font = Enum.Font.GothamBold
    IconLbl.TextSize = 14
    IconLbl.Parent = Btn

    local NameLbl = Instance.new("TextLabel")
    NameLbl.Size = UDim2.new(1, -36, 1, 0)
    NameLbl.Position = UDim2.new(0, 34, 0, 0)
    NameLbl.BackgroundTransparency = 1
    NameLbl.Text = tabName
    NameLbl.TextColor3 = (index == 1) and ColorRGB(240, 242, 250) or ColorRGB(120, 126, 145)
    NameLbl.Font = Enum.Font.GothamBold
    NameLbl.TextSize = 10
    NameLbl.TextXAlignment = Enum.TextXAlignment.Left
    NameLbl.Parent = Btn

    local Page = Instance.new("Frame")
    Page.Size = UDim2.new(1, 0, 1, 0)
    Page.BackgroundTransparency = 1
    Page.Visible = (index == 1)
    Page.Parent = ContentArea

    TabItems[tabName] = {Btn = Btn, Bar = ActiveBar, Icon = IconLbl, Name = NameLbl}
    Pages[tabName] = Page

    RegisterAccent(function(col)
        ActiveBar.BackgroundColor3 = col
        if Page.Visible then IconLbl.TextColor3 = col end
    end)

    Connections[#Connections + 1] = Btn.MouseButton1Click:Connect(function()
        for name, pg in pairs(Pages) do
            local isAct = (name == tabName)
            pg.Visible = isAct
            TabItems[name].Btn.BackgroundColor3 = isAct and ColorRGB(25, 27, 36) or ColorRGB(17, 18, 24)
            TabItems[name].Bar.Visible = isAct
            TabItems[name].Icon.TextColor3 = isAct and Config.Accent or ColorRGB(130, 136, 155)
            TabItems[name].Name.TextColor3 = isAct and ColorRGB(240, 242, 250) or ColorRGB(120, 126, 145)
        end
    end)

    return Page
end

local function CreateThreeColumns(page)
    local cols = {}
    for c = 1, 3 do
        local Col = Instance.new("ScrollingFrame")
        Col.Size = UDim2.new(0.333, -1, 1, -16)
        Col.Position = UDim2.new((c - 1) * 0.333, 0, 0, 8)
        Col.BackgroundTransparency = 1
        Col.BorderSizePixel = 0
        Col.ScrollBarThickness = 2
        Col.ScrollBarImageColor3 = Config.Accent
        Col.CanvasSize = UDim2.new(0, 0, 0, 0)
        Col.AutomaticCanvasSize = Enum.AutomaticSize.Y
        Col.Parent = page

        local Pad = Instance.new("UIPadding")
        Pad.PaddingLeft = UDim.new(0, 12)
        Pad.PaddingRight = UDim.new(0, 12)
        Pad.PaddingTop = UDim.new(0, 6)
        Pad.Parent = Col

        local Layout = Instance.new("UIListLayout")
        Layout.Padding = UDim.new(0, 9)
        Layout.SortOrder = Enum.SortOrder.LayoutOrder
        Layout.Parent = Col

        if c < 3 then
            local Div = Instance.new("Frame")
            Div.Size = UDim2.new(0, 1, 1, -24)
            Div.Position = UDim2.new(c * 0.333, 0, 0, 12)
            Div.BackgroundColor3 = ColorRGB(28, 30, 40)
            Div.BorderSizePixel = 0
            Div.Parent = page
        end

        cols[c] = Col
    end
    return cols[1], cols[2], cols[3]
end

local function AddSection(col, title)
    local Lbl = Instance.new("TextLabel")
    Lbl.Size = UDim2.new(1, 0, 0, 16)
    Lbl.BackgroundTransparency = 1
    Lbl.Text = string.upper(title)
    Lbl.TextColor3 = ColorRGB(115, 120, 138)
    Lbl.Font = Enum.Font.GothamBold
    Lbl.TextSize = 10
    Lbl.TextXAlignment = Enum.TextXAlignment.Left
    Lbl.Parent = col
end

local function AddSwitch(col, title, subtitle, defaultState, callback)
    local state = defaultState
    local Row = Instance.new("TextButton")
    Row.Size = UDim2.new(1, 0, 0, 32)
    Row.BackgroundTransparency = 1
    Row.Text = ""
    Row.AutoButtonColor = false
    Row.Parent = col

    local TitleLbl = Instance.new("TextLabel")
    TitleLbl.Size = UDim2.new(1, -44, 0, 15)
    TitleLbl.Position = UDim2.new(0, 0, 0, 1)
    TitleLbl.BackgroundTransparency = 1
    TitleLbl.Text = title
    TitleLbl.TextColor3 = ColorRGB(235, 238, 248)
    TitleLbl.Font = Enum.Font.GothamBold
    TitleLbl.TextSize = 11
    TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    TitleLbl.Parent = Row

    local SubLbl = Instance.new("TextLabel")
    SubLbl.Size = UDim2.new(1, -44, 0, 13)
    SubLbl.Position = UDim2.new(0, 0, 0, 16)
    SubLbl.BackgroundTransparency = 1
    SubLbl.Text = subtitle
    SubLbl.TextColor3 = ColorRGB(110, 115, 132)
    SubLbl.Font = Enum.Font.GothamMedium
    SubLbl.TextSize = 9
    SubLbl.TextXAlignment = Enum.TextXAlignment.Left
    SubLbl.Parent = Row

    local Pill = Instance.new("Frame")
    Pill.Size = UDim2.new(0, 34, 0, 16)
    Pill.Position = UDim2.new(1, -34, 0.5, -8)
    Pill.BackgroundColor3 = state and Config.Accent or ColorRGB(38, 41, 52)
    Pill.BorderSizePixel = 0
    Pill.Parent = Row

    local Knob = Instance.new("Frame")
    Knob.Size = UDim2.new(0, 12, 0, 12)
    Knob.Position = state and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
    Knob.BackgroundColor3 = ColorRGB(245, 247, 255)
    Knob.BorderSizePixel = 0
    Knob.Parent = Pill

    RegisterAccent(function(colAcc)
        if state then Pill.BackgroundColor3 = colAcc end
    end)

    Connections[#Connections + 1] = Row.MouseButton1Click:Connect(function()
        state = not state
        Pill.BackgroundColor3 = state and Config.Accent or ColorRGB(38, 41, 52)
        Knob.Position = state and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
        callback(state)
    end)
end

local function AddSlider(col, title, minVal, maxVal, defaultVal, decimals, suffix, callback)
    local value = defaultVal
    local dragging = false

    local Box = Instance.new("Frame")
    Box.Size = UDim2.new(1, 0, 0, 34)
    Box.BackgroundTransparency = 1
    Box.Parent = col

    local TitleLbl = Instance.new("TextLabel")
    TitleLbl.Size = UDim2.new(0.68, 0, 0, 15)
    TitleLbl.BackgroundTransparency = 1
    TitleLbl.Text = title
    TitleLbl.TextColor3 = ColorRGB(225, 228, 240)
    TitleLbl.Font = Enum.Font.GothamBold
    TitleLbl.TextSize = 11
    TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    TitleLbl.Parent = Box

    local ValLbl = Instance.new("TextLabel")
    ValLbl.Size = UDim2.new(0.32, 0, 0, 15)
    ValLbl.Position = UDim2.new(0.68, 0, 0, 0)
    ValLbl.BackgroundTransparency = 1
    ValLbl.Text = tostring(value) .. (suffix or "")
    ValLbl.TextColor3 = ColorRGB(235, 238, 248)
    ValLbl.Font = Enum.Font.GothamBold
    ValLbl.TextSize = 10
    ValLbl.TextXAlignment = Enum.TextXAlignment.Right
    ValLbl.Parent = Box

    local Track = Instance.new("TextButton")
    Track.Size = UDim2.new(1, 0, 0, 4)
    Track.Position = UDim2.new(0, 0, 0, 22)
    Track.BackgroundColor3 = ColorRGB(36, 39, 50)
    Track.BorderSizePixel = 0
    Track.Text = ""
    Track.AutoButtonColor = false
    Track.Parent = Box

    local relInit = clamp((value - minVal) / (maxVal - minVal), 0, 1)
    local Fill = Instance.new("Frame")
    Fill.Size = UDim2.new(relInit, 0, 1, 0)
    Fill.BackgroundColor3 = Config.Accent
    Fill.BorderSizePixel = 0
    Fill.Parent = Track

    local Dot = Instance.new("Frame")
    Dot.Size = UDim2.new(0, 10, 0, 10)
    Dot.Position = UDim2.new(relInit, -5, 0.5, -5)
    Dot.BackgroundColor3 = Config.Accent
    Dot.BorderSizePixel = 0
    Dot.Parent = Track

    RegisterAccent(function(colAcc)
        Fill.BackgroundColor3 = colAcc
        Dot.BackgroundColor3 = colAcc
    end)

    local function Update(inputPos)
        local rel = clamp((inputPos.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
        local raw = minVal + (maxVal - minVal) * rel
        value = decimals and (floor(raw * 100 + 0.5) / 100) or floor(raw)
        Fill.Size = UDim2.new(rel, 0, 1, 0)
        Dot.Position = UDim2.new(rel, -5, 0.5, -5)
        ValLbl.Text = tostring(value) .. (suffix or "")
        callback(value)
    end

    Connections[#Connections + 1] = Track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            Update(input.Position)
        end
    end)
    Connections[#Connections + 1] = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    Connections[#Connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then Update(input.Position) end
    end)
end

local function AddSelector(col, title, subtitle, options, defaultVal, callback)
    local idx = 1
    for i, v in ipairs(options) do if v == defaultVal then idx = i end end

    local Row = Instance.new("TextButton")
    Row.Size = UDim2.new(1, 0, 0, 32)
    Row.BackgroundTransparency = 1
    Row.Text = ""
    Row.AutoButtonColor = false
    Row.Parent = col

    local TitleLbl = Instance.new("TextLabel")
    TitleLbl.Size = UDim2.new(0.55, 0, 0, 15)
    TitleLbl.Position = UDim2.new(0, 0, 0, 1)
    TitleLbl.BackgroundTransparency = 1
    TitleLbl.Text = title
    TitleLbl.TextColor3 = ColorRGB(235, 238, 248)
    TitleLbl.Font = Enum.Font.GothamBold
    TitleLbl.TextSize = 11
    TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    TitleLbl.Parent = Row

    local SubLbl = Instance.new("TextLabel")
    SubLbl.Size = UDim2.new(0.55, 0, 0, 13)
    SubLbl.Position = UDim2.new(0, 0, 0, 16)
    SubLbl.BackgroundTransparency = 1
    SubLbl.Text = subtitle
    SubLbl.TextColor3 = ColorRGB(110, 115, 132)
    SubLbl.Font = Enum.Font.GothamMedium
    SubLbl.TextSize = 9
    SubLbl.TextXAlignment = Enum.TextXAlignment.Left
    SubLbl.Parent = Row

    local Badge = Instance.new("Frame")
    Badge.Size = UDim2.new(0, 72, 0, 22)
    Badge.Position = UDim2.new(1, -72, 0.5, -11)
    Badge.BackgroundColor3 = ColorRGB(24, 26, 35)
    Badge.BorderSizePixel = 1
    Badge.BorderColor3 = ColorRGB(42, 45, 58)
    Badge.Parent = Row

    local ValText = Instance.new("TextLabel")
    ValText.Size = UDim2.new(1, 0, 1, 0)
    ValText.BackgroundTransparency = 1
    ValText.Text = options[idx]
    ValText.TextColor3 = ColorRGB(230, 232, 245)
    ValText.Font = Enum.Font.GothamBold
    ValText.TextSize = 10
    ValText.Parent = Badge

    Connections[#Connections + 1] = Row.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        ValText.Text = options[idx]
        callback(options[idx])
    end)
end

-- =========================================================================
-- ВКЛАДКИ: ASSIST, VISUALS, WORLD, COLORS, MISC
-- =========================================================================
local AssistPage = CreateSidebarTab("ASSIST", "◎", 1)
local VisualsPage = CreateSidebarTab("VISUALS", "◈", 2)
local WorldPage = CreateSidebarTab("WORLD", "☀", 3)
local ColorsPage = CreateSidebarTab("COLORS", "✎", 4)
local MiscPage = CreateSidebarTab("MISC", "⚙", 5)

-- 1. ASSIST
local ACol1, ACol2, ACol3 = CreateThreeColumns(AssistPage)
AddSection(ACol1, "GENERAL")
AddSwitch(ACol1, "Enabled", "Enables legit aimbot", Config.Aimbot_Enabled, function(v) Config.Aimbot_Enabled = v end)
AddSwitch(ACol1, "Visible Only", "Strict wallcheck raycast", Config.Visible_Only, function(v) Config.Visible_Only = v end)
AddSlider(ACol1, "Target Switch Delay", 0, 1000, Config.Switch_Delay, false, " MS", function(v) Config.Switch_Delay = v end)

AddSection(ACol2, "SPEED & FOV")
AddSlider(ACol2, "Aim Horizontal Speed", 5, 100, Config.Aim_Speed_X, false, "%", function(v) Config.Aim_Speed_X = v end)
AddSlider(ACol2, "Aim Vertical Speed", 5, 100, Config.Aim_Speed_Y, false, "%", function(v) Config.Aim_Speed_Y = v end)
AddSwitch(ACol2, "Draw FOV Circle", "Show center FOV ring", Config.Show_FOV, function(v) Config.Show_FOV = v end)
AddSlider(ACol2, "FOV Radius", 35, 350, Config.FOV_Radius, false, " PX", function(v)
    Config.FOV_Radius = v
    FOVCircle.Radius = v
end)

AddSection(ACol3, "HITSCAN HITBOX PRIORITY")
local PrioColors = {
    [1] = ColorRGB(215, 55, 65),
    [2] = ColorRGB(215, 165, 55),
    [3] = ColorRGB(55, 185, 95),
    [4] = ColorRGB(65, 70, 82)
}

local DummyCanvas = Instance.new("Frame")
DummyCanvas.Size = UDim2.new(1, 0, 0, 220)
DummyCanvas.BackgroundTransparency = 1
DummyCanvas.Parent = ACol3

local function CreateDummyPart(zoneKey, size, pos)
    local Btn = Instance.new("TextButton")
    Btn.Name = zoneKey
    Btn.Size = size
    Btn.Position = pos
    Btn.BackgroundColor3 = PrioColors[Config.Hitbox_Priorities[zoneKey]]
    Btn.BorderSizePixel = 1
    Btn.BorderColor3 = ColorRGB(20, 22, 28)
    Btn.Text = ""
    Btn.AutoButtonColor = false
    Btn.Parent = DummyCanvas

    Connections[#Connections + 1] = Btn.MouseButton1Click:Connect(function()
        local nextPrio = (Config.Hitbox_Priorities[zoneKey] % 4) + 1
        Config.Hitbox_Priorities[zoneKey] = nextPrio
        for _, child in ipairs(DummyCanvas:GetChildren()) do
            if child:IsA("TextButton") and child.Name == zoneKey then
                child.BackgroundColor3 = PrioColors[nextPrio]
            end
        end
    end)
end

CreateDummyPart("Head", UDim2.new(0, 32, 0, 32), UDim2.new(0.5, -16, 0, 8))
CreateDummyPart("Torso", UDim2.new(0, 52, 0, 72), UDim2.new(0.5, -26, 0, 44))
CreateDummyPart("Arms", UDim2.new(0, 18, 0, 68), UDim2.new(0.5, -48, 0, 46))
CreateDummyPart("Arms", UDim2.new(0, 18, 0, 68), UDim2.new(0.5, 30, 0, 46))
CreateDummyPart("Legs", UDim2.new(0, 22, 0, 82), UDim2.new(0.5, -24, 0, 120))
CreateDummyPart("Legs", UDim2.new(0, 22, 0, 82), UDim2.new(0.5, 2, 0, 120))

local LegendFrame = Instance.new("Frame")
LegendFrame.Size = UDim2.new(1, 0, 0, 48)
LegendFrame.BackgroundTransparency = 1
LegendFrame.Parent = ACol3

for _, item in ipairs({
    {Name = "First", Col = PrioColors[1], X = 0, Y = 0},
    {Name = "Second", Col = PrioColors[2], X = 0, Y = 22},
    {Name = "Third", Col = PrioColors[3], X = 0.52, Y = 0},
    {Name = "Ignore", Col = PrioColors[4], X = 0.52, Y = 22}
}) do
    local Dot = Instance.new("Frame")
    Dot.Size = UDim2.new(0, 10, 0, 10)
    Dot.Position = UDim2.new(item.X, 2, 0, item.Y + 3)
    Dot.BackgroundColor3 = item.Col
    Dot.BorderSizePixel = 0
    Dot.Parent = LegendFrame

    local Lbl = Instance.new("TextLabel")
    Lbl.Size = UDim2.new(0.45, -16, 0, 16)
    Lbl.Position = UDim2.new(item.X, 18, 0, item.Y)
    Lbl.BackgroundTransparency = 1
    Lbl.Text = item.Name
    Lbl.TextColor3 = ColorRGB(185, 190, 210)
    Lbl.Font = Enum.Font.GothamMedium
    Lbl.TextSize = 10
    Lbl.TextXAlignment = Enum.TextXAlignment.Left
    Lbl.Parent = LegendFrame
end

-- 2. VISUALS
local VCol1, VCol2, VCol3 = CreateThreeColumns(VisualsPage)

AddSection(VCol1, "PLAYER BOXES")
AddSwitch(VCol1, "Master ESP", "Global toggle for all visuals", Config.ESP_Master, function(v)
    Config.ESP_Master = v
    if not v then for _, objs in pairs(ESP_Pool) do HideESP(objs) end end
end)
AddSwitch(VCol1, "Bounding Box", "Draw 2D player frame", Config.ESP_Boxes, function(v)
    Config.ESP_Boxes = v
    if not v then for _, objs in pairs(ESP_Pool) do objs.Box.Visible = false end end
end)
AddSwitch(VCol1, "Box Fill", "Translucent inner tint", Config.ESP_BoxFill, function(v)
    Config.ESP_BoxFill = v
    if not v then for _, objs in pairs(ESP_Pool) do objs.FillBox.Visible = false end end
end)
AddSlider(VCol1, "Box Fill Opacity", 0.05, 0.5, 1 - Config.ESP_BoxFillTransp, true, "", function(v)
    Config.ESP_BoxFillTransp = 1 - v
end)

AddSection(VCol2, "SKELETON & LINES")
AddSwitch(VCol2, "Joint Skeleton", "Fast 6-bone articulated rig", Config.ESP_Skeleton, function(v)
    Config.ESP_Skeleton = v
    if not v then for _, objs in pairs(ESP_Pool) do HideSkeleton(objs) end end
end)
AddSwitch(VCol2, "Head Circle", "Scaled circle on head", Config.Skeleton_HeadCircle, function(v)
    Config.Skeleton_HeadCircle = v
    if not v then for _, objs in pairs(ESP_Pool) do if objs.HeadCircle then objs.HeadCircle.Visible = false end end end
end)
AddSlider(VCol2, "Skeleton Range", 80, 450, Config.Skeleton_MaxDist, false, " ST", function(v)
    Config.Skeleton_MaxDist = v
end)
AddSwitch(VCol2, "Snaplines", "Lines to target position", Config.ESP_Tracers, function(v)
    Config.ESP_Tracers = v
    if not v then for _, objs in pairs(ESP_Pool) do objs.Tracer.Visible = false end end
end)
AddSelector(VCol2, "Tracer Origin", "Start anchor on screen", {"Bottom", "Center", "Top"}, Config.Tracer_Origin, function(v)
    Config.Tracer_Origin = v
end)

AddSection(VCol3, "INFO & INDICATORS")
AddSwitch(VCol3, "Health Bar", "Dynamic green-to-red bar", Config.ESP_HealthBar, function(v)
    Config.ESP_HealthBar = v
    if not v then for _, objs in pairs(ESP_Pool) do objs.HpFill.Visible = false end end
end)
AddSwitch(VCol3, "Player Name", "Display username above", Config.ESP_Names, function(v)
    Config.ESP_Names = v
    if not v then for _, objs in pairs(ESP_Pool) do objs.TopText.Visible = false end end
end)
AddSwitch(VCol3, "Distance [m]", "Show meters below box", Config.ESP_Distance, function(v)
    Config.ESP_Distance = v
end)
AddSwitch(VCol3, "Active Weapon", "Show equipped tool name", Config.ESP_Weapon, function(v)
    Config.ESP_Weapon = v
end)
AddSwitch(VCol3, "Offscreen Arrows", "Point to enemies behind", Config.ESP_OffscreenArrows, function(v)
    Config.ESP_OffscreenArrows = v
    if not v then
        for _, objs in pairs(ESP_Pool) do
            objs.ArrowL.Visible = false
            objs.ArrowR.Visible = false
        end
    end
end)
AddSlider(VCol3, "Max ESP Render", 150, 1500, Config.Max_ESP_Dist, false, " ST", function(v)
    Config.Max_ESP_Dist = v
end)

-- 3. WORLD
local WCol1, WCol2, WCol3 = CreateThreeColumns(WorldPage)

AddSection(WCol1, "SKY & LIGHTING")
AddSwitch(WCol1, "Enable World Mod", "Override map lighting", Config.World_Override, function(v)
    Config.World_Override = v
    ApplyWorldSettings()
end)
AddSlider(WCol1, "Time of Day", 0, 24, Config.World_Time, true, " H", function(v)
    Config.World_Time = v
    ApplyWorldSettings()
end)
AddSlider(WCol1, "World Brightness", 0, 6, Config.World_Brightness, true, "", function(v)
    Config.World_Brightness = v
    ApplyWorldSettings()
end)
AddSwitch(WCol1, "Fullbright Mode", "Remove dark corners", Config.World_Fullbright, function(v)
    Config.World_Fullbright = v
    ApplyWorldSettings()
end)

AddSection(WCol2, "ATMOSPHERE & FOG")
AddSwitch(WCol2, "Custom Fog", "Override map fog distance", Config.World_CustomFog, function(v)
    Config.World_CustomFog = v
    ApplyWorldSettings()
end)
AddSlider(WCol2, "Fog Distance", 50, 2500, Config.World_FogEnd, false, " ST", function(v)
    Config.World_FogEnd = v
    ApplyWorldSettings()
end)
AddSwitch(WCol2, "Disable Shadows", "Boost FPS & visibility", Config.World_NoShadows, function(v)
    Config.World_NoShadows = v
    ApplyWorldSettings()
end)

AddSection(WCol3, "CAMERA & FPS BOOST")
AddSwitch(WCol3, "Custom Camera FOV", "Override field of view", Config.Camera_CustomFOV, function(v)
    Config.Camera_CustomFOV = v
    ApplyWorldSettings()
end)
AddSlider(WCol3, "Field of View", 60, 120, Config.Camera_FOV, false, "°", function(v)
    Config.Camera_FOV = v
    ApplyWorldSettings()
end)

local PotatoBtn = Instance.new("TextButton")
PotatoBtn.Size = UDim2.new(1, 0, 0, 28)
PotatoBtn.BackgroundColor3 = ColorRGB(26, 28, 38)
PotatoBtn.BorderSizePixel = 1
PotatoBtn.BorderColor3 = ColorRGB(48, 52, 68)
PotatoBtn.Text = "SMOOTH TEXTURES (+FPS)"
PotatoBtn.TextColor3 = ColorRGB(225, 228, 245)
PotatoBtn.Font = Enum.Font.GothamBold
PotatoBtn.TextSize = 10
PotatoBtn.Parent = WCol3
Connections[#Connections + 1] = PotatoBtn.MouseButton1Click:Connect(function()
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            obj.Material = Enum.Material.SmoothPlastic
            obj.CastShadow = false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        end
    end
    PotatoBtn.Text = "TEXTURES OPTIMIZED!"
end)

-- 4. COLORS
local CCol1, CCol2, CCol3 = CreateThreeColumns(ColorsPage)

local ColorSwatches = {
    {Col = ColorRGB(124, 108, 246)},
    {Col = ColorRGB(240, 68, 88)},
    {Col = ColorRGB(0, 175, 255)},
    {Col = ColorRGB(55, 225, 130)},
    {Col = ColorRGB(245, 175, 55)},
    {Col = ColorRGB(245, 247, 255)},
    {Col = ColorRGB(22, 20, 36)}
}

local function AddColorPalette(col, title, onSelect)
    AddSection(col, title)
    local Grid = Instance.new("Frame")
    Grid.Size = UDim2.new(1, 0, 0, 26)
    Grid.BackgroundTransparency = 1
    Grid.Parent = col

    for idx, sw in ipairs(ColorSwatches) do
        local B = Instance.new("TextButton")
        B.Size = UDim2.new(0, 20, 0, 20)
        B.Position = UDim2.new(0, (idx - 1) * 24, 0, 0)
        B.BackgroundColor3 = sw.Col
        B.BorderSizePixel = 1
        B.BorderColor3 = ColorRGB(45, 48, 60)
        B.Text = ""
        B.Parent = Grid

        Connections[#Connections + 1] = B.MouseButton1Click:Connect(function()
            onSelect(sw.Col)
        end)
    end
end

AddColorPalette(CCol1, "MENU & FOV ACCENT", function(c)
    ApplyThemeAccent(c)
    Config.FOV_Color = c
    FOVCircle.Color = c
end)
AddColorPalette(CCol1, "BOUNDING BOX COLOR", function(c)
    Config.Box_Color = c
    Config.BoxFill_Color = c
end)

AddColorPalette(CCol2, "SKELETON BONES COLOR", function(c)
    Config.Skeleton_Color = c
end)
AddColorPalette(CCol2, "SNAPLINES & ARROWS", function(c)
    Config.Tracer_Color = c
    Config.Arrow_Color = c
end)

AddColorPalette(CCol3, "WORLD AMBIENT TINT", function(c)
    Config.World_AmbientColor = c
    ApplyWorldSettings()
end)
AddColorPalette(CCol3, "WORLD FOG COLOR", function(c)
    Config.World_FogColor = c
    ApplyWorldSettings()
end)

-- 5. MISC
local MCol1, MCol2, MCol3 = CreateThreeColumns(MiscPage)
AddSection(MCol1, "WAGER0K WORK STATS")
local FpsStatLbl = Instance.new("TextLabel")
FpsStatLbl.Size = UDim2.new(1, 0, 0, 22)
FpsStatLbl.BackgroundTransparency = 1
FpsStatLbl.Text = "FPS: Measuring..."
FpsStatLbl.TextColor3 = ColorRGB(230, 232, 245)
FpsStatLbl.Font = Enum.Font.GothamBold
FpsStatLbl.TextSize = 11
FpsStatLbl.TextXAlignment = Enum.TextXAlignment.Left
FpsStatLbl.Parent = MCol1

AddSection(MCol2, "CONTROLS")
AddSwitch(MCol2, "Anti-AFK", "Prevent idle kick", true, function(_) end)

local function SetMenuState(openState)
    MenuOpen = openState
    MainFrame.Visible = openState
    if openState then
        UserInputService.MouseIconEnabled = true
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    end
end

SetMenuState(true)

Connections[#Connections + 1] = UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Config.MenuKey then
        SetMenuState(not MenuOpen)
    end
end)

-- =========================================================================
-- ОСНОВНОЙ 120 FPS ЦИКЛ (СКРЫТИЕ ESP ЗА ОКНОМ ОТКРЫТОГО МЕНЮ)
-- =========================================================================
RefreshTargetList()
local LastRefresh = tick()
local LastFpsTime = tick()
local FrameCounter = 0

Connections[#Connections + 1] = RunService.RenderStepped:Connect(function()
    if not Running or not MainFrame or not MainFrame.Parent then
        Running = false
        return
    end

    local cam = Workspace.CurrentCamera
    if not cam then return end

    local now = tick()
    FrameCounter = FrameCounter + 1
    if now - LastFpsTime >= 0.5 then
        local fps = floor(FrameCounter / (now - LastFpsTime))
        FpsStatLbl.Text = "FPS: " .. tostring(fps) .. "  |  Targets: " .. tostring(#TargetList)
        FrameCounter = 0
        LastFpsTime = now
    end

    -- Границы открытого меню для отсечения Drawing-объектов на фоне окна
    local mLeft, mTop, mRight, mBottom = 0, 0, 0, 0
    if MenuOpen then
        UserInputService.MouseIconEnabled = true
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        local mPos = MainFrame.AbsolutePosition
        local mSize = MainFrame.AbsoluteSize
        mLeft = mPos.X
        mTop = mPos.Y
        mRight = mPos.X + mSize.X
        mBottom = mPos.Y + mSize.Y
    end

    if now - LastRefresh >= 0.9 then
        LastRefresh = now
        RefreshTargetList()
    end

    local viewport = cam.ViewportSize
    local screenCenterX = viewport.X * 0.5
    local screenCenterY = viewport.Y * 0.5

    FOVCircle.Position = Vec2(screenCenterX, screenCenterY)
    FOVCircle.Visible = Config.Aimbot_Enabled and Config.Show_FOV and not MenuOpen

    local isFiring = (not MenuOpen) and Config.Aimbot_Enabled and (
        UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or
        UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    )

    local myChar = LocalPlayer.Character
    local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
    local originPos = myRoot and myRoot.Position or cam.CFrame.Position
    local camCF = cam.CFrame

    local bestTarget = nil
    local bestModel = nil
    local bestScreenX, bestScreenY = 0, 0
    local nearestWorldDist = math.huge
    local fovRadiusSq = Config.FOV_Radius * Config.FOV_Radius
    local hasMouseMove = type(mousemoverel) == "function"

    for i = 1, #TargetList do
        local entry = TargetList[i]
        local model = entry.Model
        local root = entry.Root
        local hum = entry.Hum
        local objs = GetOrCreateESP(model)

        if root and root.Parent and hum and hum.Health > 0 then
            local rootPos = root.Position
            local worldDist = (rootPos - originPos).Magnitude
            local screenPos, onScreen = cam:WorldToViewportPoint(rootPos)
            local z = screenPos.Z

            if onScreen and z > 0 and worldDist <= Config.Max_ESP_Dist then
                objs.ArrowL.Visible = false
                objs.ArrowR.Visible = false

                local scale = (viewport.Y * 2.65) / z
                local boxW = scale * 0.54
                local boxH = scale
                local leftX = screenPos.X - boxW * 0.5
                local topY = screenPos.Y - boxH * 0.5
                local rightX = leftX + boxW
                local botY = topY + boxH

                -- Проверяем, перекрывается ли игрок открытым окном меню
                local occludedByMenu = MenuOpen and (
                    rightX >= mLeft and leftX <= mRight and
                    botY >= (mTop - 16) and topY <= (mBottom + 16)
                )

                if Config.ESP_Master and not occludedByMenu then
                    objs.IsVisible = true

                    if Config.ESP_Boxes then
                        objs.Box.Size = Vec2(boxW, boxH)
                        objs.Box.Position = Vec2(leftX, topY)
                        objs.Box.Color = Config.Box_Color
                        objs.Box.Visible = true

                        if Config.ESP_BoxFill then
                            objs.FillBox.Size = Vec2(boxW, boxH)
                            objs.FillBox.Position = Vec2(leftX, topY)
                            objs.FillBox.Color = Config.BoxFill_Color
                            objs.FillBox.Transparency = 1 - Config.ESP_BoxFillTransp
                            objs.FillBox.Visible = true
                        else
                            objs.FillBox.Visible = false
                        end
                    else
                        objs.Box.Visible = false
                        objs.FillBox.Visible = false
                    end

                    if Config.ESP_Skeleton and worldDist <= Config.Skeleton_MaxDist then
                        DrawFastSkeleton(objs, entry, cam, viewport.Y)
                    else
                        HideSkeleton(objs)
                    end

                    if Config.ESP_HealthBar then
                        local hpFrac = clamp(hum.Health / max(hum.MaxHealth, 1), 0, 1)
                        local barX = leftX - 4
                        objs.HpFill.From = Vec2(barX, botY)
                        objs.HpFill.To = Vec2(barX, botY - (boxH * hpFrac))
                        objs.HpFill.Color = ColorHSV(hpFrac * 0.33, 0.85, 0.95)
                        objs.HpFill.Visible = true
                    else
                        objs.HpFill.Visible = false
                    end

                    if Config.ESP_Names then
                        objs.TopText.Text = entry.Name
                        objs.TopText.Position = Vec2(screenPos.X, topY - 14)
                        objs.TopText.Visible = true
                    else
                        objs.TopText.Visible = false
                    end

                    if Config.ESP_Distance or Config.ESP_Weapon then
                        local distStr = Config.ESP_Distance and ("[" .. floor(worldDist / 3.5) .. "m]") or ""
                        local tool = Config.ESP_Weapon and model:FindFirstChildOfClass("Tool")
                        local wepStr = tool and tool.Name or ""
                        local combined = (distStr ~= "" and wepStr ~= "") and (distStr .. " " .. wepStr) or (distStr .. wepStr)

                        if combined ~= "" then
                            objs.BotText.Text = combined
                            objs.BotText.Position = Vec2(screenPos.X, botY + 2)
                            objs.BotText.Visible = true
                        else
                            objs.BotText.Visible = false
                        end
                    else
                        objs.BotText.Visible = false
                    end

                    if Config.ESP_Tracers then
                        local originY = (Config.Tracer_Origin == "Top" and 0) or (Config.Tracer_Origin == "Center" and screenCenterY) or viewport.Y
                        objs.Tracer.From = Vec2(screenCenterX, originY)
                        objs.Tracer.To = Vec2(screenPos.X, botY)
                        objs.Tracer.Color = Config.Tracer_Color
                        objs.Tracer.Visible = true
                    else
                        objs.Tracer.Visible = false
                    end
                else
                    HideESP(objs)
                end

                if isFiring and worldDist < nearestWorldDist then
                    local aimPart = GetBestAimPart(entry)
                    local aimScreen = (aimPart == root) and screenPos or cam:WorldToViewportPoint(aimPart.Position)
                    if aimScreen.Z > 0 then
                        local dx = aimScreen.X - screenCenterX
                        local dy = aimScreen.Y - screenCenterY
                        if (dx * dx + dy * dy) <= fovRadiusSq and IsTargetVisible(cam, aimPart, model) then
                            nearestWorldDist = worldDist
                            bestTarget = aimPart
                            bestModel = model
                            bestScreenX = aimScreen.X
                            bestScreenY = aimScreen.Y
                        end
                    end
                end
            else
                HideESP(objs)
                if Config.ESP_Master and Config.ESP_OffscreenArrows and worldDist <= Config.Max_ESP_Dist then
                    local rel = camCF:PointToObjectSpace(rootPos)
                    local angle = atan2(rel.Y, rel.X)
                    local radius = Config.FOV_Radius + 22
                    local dirX, dirY = cos(angle), -sin(angle)
                    local tip = Vec2(screenCenterX + dirX * radius, screenCenterY + dirY * radius)

                    local arrowInMenu = MenuOpen and (
                        tip.X >= mLeft and tip.X <= mRight and
                        tip.Y >= mTop and tip.Y <= mBottom
                    )

                    if not arrowInMenu then
                        local perpX, perpY = -dirY, dirX
                        local base = Vec2(tip.X - dirX * 11, tip.Y - dirY * 11)

                        objs.ArrowL.From = tip
                        objs.ArrowL.To = Vec2(base.X + perpX * 5, base.Y + perpY * 5)
                        objs.ArrowL.Color = Config.Arrow_Color
                        objs.ArrowL.Visible = true

                        objs.ArrowR.From = tip
                        objs.ArrowR.To = Vec2(base.X - perpX * 5, base.Y - perpY * 5)
                        objs.ArrowR.Color = Config.Arrow_Color
                        objs.ArrowR.Visible = true
                    else
                        objs.ArrowL.Visible = false
                        objs.ArrowR.Visible = false
                    end
                end
            end
        else
            HideESP(objs)
        end
    end

    if isFiring and bestTarget then
        if LastTargetModel ~= bestModel then
            if (now - LastTargetSwitch) * 1000 < Config.Switch_Delay then
                return
            end
            LastTargetModel = bestModel
            LastTargetSwitch = now
        end

        local speedX = Config.Aim_Speed_X * 0.01
        local speedY = Config.Aim_Speed_Y * 0.01
        local deltaX = (bestScreenX - screenCenterX) * speedX
        local deltaY = (bestScreenY - screenCenterY) * speedY

        if hasMouseMove then
            mousemoverel(deltaX, deltaY)
        else
            local targetCF = CFnew(cam.CFrame.Position, bestTarget.Position)
            cam.CFrame = cam.CFrame:Lerp(targetCF, (speedX + speedY) * 0.5)
        end
    else
        LastTargetModel = nil
    end
end)

print("[wager0k work] v17 loaded (Menu ESP Occlusion enabled, 120 FPS).")
