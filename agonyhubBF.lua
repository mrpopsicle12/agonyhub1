local AgonyUI = (function()
-- AGONY HUB | standalone client UI
local Library = {}
function Library.Create(options)
options = options or {}
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Stats = game:GetService("Stats")
local player = Players.LocalPlayer
assert(player, "Agony UI must run on the client")
local pg = player:WaitForChild("PlayerGui")
-- Single instance: one standalone Agony UI per client, even on re-execute.
local rootName = options.Id or "AgonyHubUI"
local function isOldStandalone(gui)
    return gui:IsA("ScreenGui") and (
        gui:GetAttribute("AgonyStandaloneUI") == true
        or gui.Name == rootName
        or gui.Name == rootName .. "Floating"
        or gui.Name == "AgonyHubUI"
        or gui.Name == "AgonyHubUIFloating"
    )
end
-- GetChildren (not FindFirstChild) handles multiple roots with the same name.
-- Do not touch unrelated Roblox/game-specific interfaces.
for _, gui in ipairs(pg:GetChildren()) do
    if isOldStandalone(gui) then gui:Destroy() end
end
local screen
local alive = true
local conns = {}
local Hub = {}
local identityHidden = options.HideUsername ~= false
local welcomeLabels = {}
local function on(signal, handler)
local c = signal:Connect(function(...)
    if alive and screen and screen.Parent == pg then
        handler(...)
    end
end)
table.insert(conns, c)
return c
end
local pageOrders = {}
local function ui(class, parent, props)
local x = Instance.new(class)
for k, v in pairs(props or {}) do
x[k] = v
end
if parent and pageOrders[parent] and x:IsA("GuiObject") then
    pageOrders[parent] = pageOrders[parent] + 1
    x.LayoutOrder = pageOrders[parent]
end
x.Parent = parent
return x
end
local function rounded(x, r)
ui("UICorner", x, {
CornerRadius = UDim.new(0, r or 8)
})
return x
end
local C = {
    bg = Color3.fromRGB(15, 12, 17),
    side = Color3.fromRGB(25, 17, 23),
    card = Color3.fromRGB(34, 24, 31),
    selected = Color3.fromRGB(86, 25, 40),
    blue = Color3.fromRGB(255, 72, 91), -- legacy accent alias
    white = Color3.fromRGB(255, 241, 245),
    muted = Color3.fromRGB(168, 144, 155),
    red = Color3.fromRGB(255, 53, 78),
    green = Color3.fromRGB(79, 221, 161),
    amber = Color3.fromRGB(255, 172, 93),
    line = Color3.fromRGB(78, 39, 49),
    deep = Color3.fromRGB(19, 14, 21)
}
local function stroke(parent, color, transparency, thickness)
    return ui("UIStroke", parent, {Color = color or C.line,
        Transparency = transparency or 0, Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
end
local function gradient(parent, first, last, rotation)
    return ui("UIGradient", parent, {Color = ColorSequence.new(first,last), Rotation = rotation or 0})
end
local function animate(instance, properties, duration)
    Tween:Create(instance, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties):Play()
end
local function label(parent, str, size, pos, font)
return ui("TextLabel", parent, {
Text = str,
Size = size,
Position = pos or UDim2.new(),
BackgroundTransparency = 1,
TextColor3 = C.white,
Font = Enum.Font.GothamBold,
TextSize = font or 12,
TextXAlignment = Enum.TextXAlignment.Left
})
end
-- Accept a Roblox image asset ID (number or digits) or a Roblox asset URI.
local function imageURI(value)
    if type(value)=="number" then
        if value>0 then return "rbxassetid://"..string.format("%.0f",value) end
    elseif type(value)=="string" then
        if value:match("^%d+$") and tonumber(value)>0 then return "rbxassetid://"..value end
        if value:match("^rbxassetid://%d+$") then return value end
        if value:match("^rbxasset://") then return value end
    end
    return nil
end
-- One visual at a time: never paint a fallback over a loaded image.
local imageRequests = setmetatable({}, {__mode="k"})
local ContentProvider = game:GetService("ContentProvider")
local function displayImage(image, fallback, uri, alternate, trustedLocal)
    if not uri then return end
    local request = (imageRequests[image] or 0) + 1
    imageRequests[image] = request
    local function valid()
        return alive and image.Parent and fallback.Parent and imageRequests[image] == request
    end
    -- Local cached brand artwork already has a resolved content URI. Some
    -- clients render it but do not emit a reliable IsLoaded transition.
    if trustedLocal then
        local ok=pcall(function() image.Image=uri end)
        if ok then fallback.Visible=false; image.ImageTransparency=0 end
        return
    end
    local candidates={uri}
    if alternate and alternate~=uri then table.insert(candidates,alternate) end
    fallback.Visible=false
    image.ImageTransparency=0
    task.spawn(function()
        for _,candidate in ipairs(candidates) do
            if not valid() then return end
            local ok=pcall(function() image.Image=candidate end)
            if ok then
                local loaded=false
                task.spawn(function()
                    pcall(function()
                        ContentProvider:PreloadAsync({candidate},function(_,status)
                            if status==Enum.AssetFetchStatus.Success then loaded=true end
                        end)
                    end)
                end)
                local untilTime=os.clock()+5
                repeat
                    if not valid() then return end
                    if image.Image==candidate and (image.IsLoaded or loaded) then
                        fallback.Visible=false; image.ImageTransparency=0; return
                    end
                    task.wait(0.1)
                until os.clock()>=untilTime
            end
        end
        if valid() then
            -- Continue listening for slow loads; never display both visuals.
            fallback.Visible=true; image.ImageTransparency=1
            on(image:GetPropertyChangedSignal("IsLoaded"),function()
                if valid() and image.IsLoaded then
                    fallback.Visible=false; image.ImageTransparency=0
                end
            end)
            if image.IsLoaded then fallback.Visible=false; image.ImageTransparency=0 end
            warn("[AGONY UI] Image not confirmed loaded:",uri)
        end
    end)
end
local function addIcon(parent, fallback, value, size, pos, tint, thumbnailFallback)
    local uri=imageURI(value)
    if not uri then return nil end
    local image=ui("ImageLabel",parent,{Size=size,Position=pos,BackgroundTransparency=1,Image="",ScaleType=Enum.ScaleType.Fit,ImageColor3=tint or Color3.new(1,1,1)})
    local id=uri:match("^rbxassetid://(%d+)$")
    local alternate=thumbnailFallback and id and ("rbxthumb://type=Asset&id="..id.."&w=150&h=150") or nil
    displayImage(image,fallback,uri,alternate)
    return image
end
local function button(parent, str, size, pos)
return rounded(ui("TextButton", parent, {
Text = str,
Size = size,
Position = pos or UDim2.new(),
BackgroundColor3 = C.card,
BorderSizePixel = 0,
TextColor3 = C.white,
Font = Enum.Font.GothamMedium,
TextSize = 12,
AutoButtonColor = false
}), 8)
end
screen = ui("ScreenGui", nil, {
Name = rootName,
ResetOnSpawn = false,
IgnoreGuiInset = true,
DisplayOrder = 2147483646,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling
})
screen:SetAttribute("AgonyStandaloneUI", true)
-- The main window, loading splash and floating button share ONE ScreenGui.
local function dispose(rootAlreadyDestroying)
    if not alive then return end
    alive = false
    for _, connection in ipairs(conns) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(conns)
    if not rootAlreadyDestroying then screen:Destroy() end
end
-- Connect directly: this handler must run even after the root is unparented.
table.insert(conns, screen.Destroying:Connect(function() dispose(true) end))
table.insert(conns, screen.AncestryChanged:Connect(function()
    if screen.Parent ~= pg then dispose(false) end
end))
screen.Parent = pg
local loading = rounded(ui("Frame", screen, {
Size = UDim2.fromOffset(350, 190),
AnchorPoint = Vector2.new(0.5, 0.5),
Position = UDim2.fromScale(0.5, 0.5),
BackgroundColor3 = C.bg,
BorderSizePixel = 0,
ZIndex = 90
}), 14)
ui("UIStroke", loading, {
Color = C.blue,
Thickness = 1.4
})
-- Show the original loading screen first. The main GUI stays closed.
-- Reveal only the floating open/close icon after the progress reaches 100%.
loading.Visible = true
local loadingScale = ui("UIScale", loading, {
Scale = 1
})
local logoLoading = rounded(ui(
"ImageLabel",
loading,
{
Size = UDim2.fromOffset(54, 54),
Position = UDim2.fromOffset(18, 20),
BackgroundColor3 = C.side,
Image = "",
ScaleType = Enum.ScaleType.Fit,
ZIndex = 92
}
), 10)
gradient(loading, Color3.fromRGB(51,22,32), C.bg, 35)
loading.BackgroundColor3 = Color3.new(1,1,1)
local fallbackLoading = label(
logoLoading,
"AG",
UDim2.fromScale(1, 1),
nil,
18
)
fallbackLoading.TextXAlignment =
Enum.TextXAlignment.Center
fallbackLoading.TextYAlignment =
Enum.TextYAlignment.Center
local loadTitle = label(
loading,
"AGONY HUB",
UDim2.fromOffset(260, 38),
UDim2.fromOffset(86, 23),
25
)
loadTitle.TextColor3 = C.red
loadTitle.TextStrokeColor3 = C.red
loadTitle.TextStrokeTransparency = 0.2
local loadGlow = ui("UIStroke", loadTitle, {
Color = C.red,
Thickness = 1.6,
Transparency = 0.2
})
local loadCredit = label(
loading,
"by mrpopsicle12",
UDim2.fromOffset(240, 20),
UDim2.fromOffset(88, 62),
12
)
loadCredit.TextColor3 = C.muted
local barTrack = rounded(ui("Frame", loading, {
Size = UDim2.new(1, -36, 0, 8),
Position = UDim2.fromOffset(18, 122),
BackgroundColor3 = C.card,
BorderSizePixel = 0
}), 6)
local barFill = rounded(ui("Frame", barTrack, {
Size = UDim2.fromScale(0, 1),
BackgroundColor3 = C.blue,
BorderSizePixel = 0
}), 6)
local barLabel = label(
loading,
"Loading... 0%",
UDim2.new(1, -36, 0, 22),
UDim2.fromOffset(18, 143),
12
)
barLabel.TextXAlignment =
Enum.TextXAlignment.Center
barLabel.TextColor3 = C.muted
local window = rounded(ui("Frame", screen, {
Size = UDim2.fromOffset(790, 510),
AnchorPoint = Vector2.new(0.5, 0.5),
Position = UDim2.fromScale(0.5, 0.5),
BackgroundColor3 = C.bg,
BorderSizePixel = 0,
Visible = false
}), 12)
local shellStroke = stroke(window, C.red, 0.28, 1.5)
local scale = ui("UIScale", window, {
Scale = 1
})
local function resize()
local cam = workspace.CurrentCamera
if not cam then
return
end
local v = cam.ViewportSize
-- Prefer the actual full-screen UI resolution when available.
local ok, resolution = pcall(function()
    return game:GetService("GuiService"):GetScreenResolution()
end)
if ok and typeof(resolution) == "Vector2"
    and resolution.X >= v.X * 1.15 and resolution.Y >= v.Y * 1.15 then
    v = resolution
end
local preferredScale = math.min((v.X - 20) / 790, (v.Y - 20) / 510)
scale.Scale = math.clamp(preferredScale, 0.1, 1)
if loading.Parent then
loadingScale.Scale = math.clamp(
math.min(
(v.X - 20) / 350,
(v.Y - 20) / 190
),
0.45,
1
)
end
end
resize()
local side = rounded(ui("Frame", window, {
Size = UDim2.new(0, 188, 1, 0),
BackgroundColor3 = C.side,
BorderSizePixel = 0
}), 12)
gradient(side, Color3.fromRGB(39,21,29), C.deep, 90)
-- UIGradient multiplies the base color, so use a white canvas.
side.BackgroundColor3 = Color3.new(1,1,1)
local sideLogo = rounded(ui(
"ImageLabel",
side,
{
Size = UDim2.fromOffset(43, 43),
Position = UDim2.fromOffset(12, 14),
BackgroundColor3 = C.card,
Image = "",
ScaleType = Enum.ScaleType.Fit
}
), 8)
local fallbackSide = label(
sideLogo,
"AG",
UDim2.fromScale(1, 1),
nil,
14
)
fallbackSide.TextXAlignment =
Enum.TextXAlignment.Center
fallbackSide.TextYAlignment =
Enum.TextYAlignment.Center
local title = label(
side,
"AGONY HUB",
UDim2.fromOffset(125, 25),
UDim2.fromOffset(63, 13),
16
)
title.TextColor3 = C.red
title.TextStrokeColor3 = C.red
title.TextStrokeTransparency = 0.25
local titleGlow = ui("UIStroke", title, {
Color = C.red,
Thickness = 1.2,
Transparency = 0.15
})
local version = label(
side,
tostring(options.Version or ""),
UDim2.fromOffset(120, 16),
UDim2.fromOffset(63, 36),
10
)
version.TextColor3 = C.blue
version.Visible = version.Text ~= ""
if not version.Visible then title.Position=UDim2.fromOffset(63,23) end
stroke(sideLogo, C.red, 0.2)
local navCaption = label(side, "  NAVIGATION", UDim2.fromOffset(164, 20), UDim2.fromOffset(12, 65), 10)
navCaption.TextColor3 = C.muted
local tabs, tabDecor = {}, {}
local names = options.Tabs or {"Main", "Settings"}
assert(#names > 0, "At least one tab is required")
local desc = options.Descriptions or {}
do
local tabScroll = ui("ScrollingFrame", side, {
Name = "AgonyTabScroll",
Active = true,
ScrollingEnabled = true,
Size = UDim2.new(1, -20, 1, -104),
Position = UDim2.fromOffset(10, 92),
BackgroundTransparency = 1,
BorderSizePixel = 0,
ScrollBarThickness = 3,
ScrollingDirection = Enum.ScrollingDirection.Y,
CanvasSize = UDim2.fromOffset(0, 0)
})
local tabLayout = ui("UIListLayout", tabScroll, {
SortOrder = Enum.SortOrder.LayoutOrder,
Padding = UDim.new(0, 2)
})
on(tabLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
tabScroll.CanvasSize = UDim2.fromOffset(0, tabLayout.AbsoluteContentSize.Y + 8)
end)
for i, name in ipairs(names) do
assert(type(name) == "string" and not tabs[name], "Tab names must be unique strings")
local b = button(tabScroll, "", UDim2.new(1, -5, 0, 42))
b.LayoutOrder = i
local symbols={Home="⌂",Settings="⚙",Main="▦",Farm="◆",Egg="◇",Boss="✦",Trade="⇄",Event="★",Island="⌖"}
local index = label(b, symbols[name] or string.format("%02d", i), UDim2.fromOffset(34,42), UDim2.fromOffset(7,0), 25)
index.TextXAlignment=Enum.TextXAlignment.Center
index.TextColor3 = C.muted
local tabIcon=addIcon(b,index, (options.TabIcons or {})[name],UDim2.fromOffset(30,30),UDim2.fromOffset(9,6),C.muted)
local text = label(b, name, UDim2.new(1,-65,1,0), UDim2.fromOffset(48,0), 13)
text.TextTruncate = Enum.TextTruncate.AtEnd
local rail = rounded(ui("Frame",b,{Size=UDim2.fromOffset(3,28),Position=UDim2.fromOffset(0,7),BackgroundColor3=C.red,BorderSizePixel=0,Visible=false}),2)
local arrow = label(b, ">", UDim2.fromOffset(13,42), UDim2.new(1,-17,0,0),12)
arrow.TextColor3 = C.muted
local outline = stroke(b,C.line,0.65)
tabs[name] = b
tabDecor[name] = {rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon}
on(b.MouseEnter,function() if not rail.Visible then animate(b,{BackgroundColor3=C.selected:Lerp(C.card,0.55)}) end end)
on(b.MouseLeave,function() if not rail.Visible then animate(b,{BackgroundColor3=C.card}) end end)
end
end
-- Home cards are built once and mounted beneath the metrics, never in the sidebar.
local profile = rounded(ui("Frame", window, {
    Size=UDim2.new(0.5,-4,1,0), BackgroundColor3=C.card,
    BorderSizePixel=0, Visible=false
}),10)
stroke(profile,C.line,0.15)
local profileTitle=label(profile,"PLAYER PROFILE",UDim2.new(1,-90,0,20),UDim2.fromOffset(12,9),13)
profileTitle.TextColor3=C.red
local avatar=rounded(ui("ImageLabel",profile,{
    Size=UDim2.fromOffset(76,76),Position=UDim2.fromOffset(12,42),BackgroundTransparency=1
}),12)
local username=label(profile,"********",UDim2.new(1,-112,0,28),UDim2.fromOffset(100,48),17)
username.TextTruncate=Enum.TextTruncate.AtEnd
local profileCaption=label(profile,"PRIVATE MODE",UDim2.new(1,-112,0,22),UDim2.fromOffset(100,77),11)
profileCaption.TextColor3=C.red
local privacyButton=button(profile,"SHOW",UDim2.fromOffset(65,28),UDim2.new(1,-77,0,7))
privacyButton.TextSize=11
privacyButton.BackgroundColor3=C.selected
stroke(privacyButton,C.red,0.45)
local privacyHint=label(profile,"Username privacy  /  SHOW or HIDE",UDim2.new(1,-24,0,18),UDim2.fromOffset(12,139),11)
privacyHint.TextColor3=C.muted
local function refreshPrivacy()
    username.Text = identityHidden and "********" or ("@" .. player.Name)
    -- Privacy masks names only; always keep the Roblox avatar visible.
    avatar.Visible = true
    privacyButton.Text = identityHidden and "SHOW" or "HIDE"
    profileCaption.Text = identityHidden and "PRIVATE MODE" or "LOCAL PLAYER"
    for _, welcome in ipairs(welcomeLabels) do
        welcome.Text = "Welcome, " .. (identityHidden and "********" or player.DisplayName)
    end
end
function Hub:SetPrivacy(value)
    identityHidden = value == true
    refreshPrivacy()
end
on(privacyButton.Activated,function() Hub:SetPrivacy(not identityHidden) end)
refreshPrivacy()

-- Community links. No URLs are invented; configure them at the bottom.
local credits=rounded(ui("Frame",window,{
    Size=UDim2.new(0.5,-4,1,0),Position=UDim2.new(0.5,4,0,0),
    BackgroundColor3=C.card,BorderSizePixel=0,Visible=false
}),10)
stroke(credits,C.line,0.2)
local creditsHeading=label(credits,"CREDITS / COMMUNITY",UDim2.new(1,-24,0,20),UDim2.fromOffset(12,9),13)
creditsHeading.TextColor3=C.red
local developerLabel=label(credits,"Developed by "..tostring(options.Developer or "mrpopsicle12"),UDim2.new(1,-24,0,17),UDim2.fromOffset(12,139),11)
developerLabel.TextTruncate=Enum.TextTruncate.AtEnd
local linkOverlay=ui("Frame",window,{Size=UDim2.fromScale(1,1),BackgroundColor3=C.bg,BackgroundTransparency=0.2,BorderSizePixel=0,Visible=false,ZIndex=50,Active=true})
rounded(linkOverlay,12)
local linkPanel=rounded(ui("Frame",linkOverlay,{Size=UDim2.fromOffset(400,174),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),BackgroundColor3=C.card,BorderSizePixel=0,ZIndex=51}),12)
stroke(linkPanel,C.red,0.15)
local linkHeading=label(linkPanel,"COMMUNITY",UDim2.new(1,-60,0,28),UDim2.fromOffset(16,10),17)
linkHeading.ZIndex=52
local linkClose=button(linkPanel,"X",UDim2.fromOffset(26,26),UDim2.new(1,-38,0,10))
linkClose.ZIndex=52
local linkHelp=label(linkPanel,"",UDim2.new(1,-32,0,38),UDim2.fromOffset(16,44),11)
linkHelp.TextWrapped=true
linkHelp.TextColor3=C.muted
linkHelp.ZIndex=52
local linkBox=rounded(ui("TextBox",linkPanel,{Size=UDim2.new(1,-32,0,32),Position=UDim2.fromOffset(16,87),BackgroundColor3=C.deep,BorderSizePixel=0,TextColor3=C.white,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,TextEditable=false,Text="",ZIndex=52}),7)
local copyButton=button(linkPanel,"COPY LINK",UDim2.new(1,-32,0,32),UDim2.fromOffset(16,130))
copyButton.BackgroundColor3=C.selected
copyButton.ZIndex=52
local currentLink=""
local function closeLink()
    linkBox:ReleaseFocus()
    linkOverlay.Visible=false
end
on(linkClose.Activated,closeLink)
on(window:GetPropertyChangedSignal("Visible"),function() if not window.Visible then closeLink() end end)
local function showLink(name,url)
    currentLink=type(url)=="string" and url or ""
    local valid=currentLink:match("^https://%S+$")~=nil
    if not valid then currentLink="" end
    linkHeading.Text=name
    linkHelp.Text=valid and "Copy the link to join or follow our community." or "Community link not configured yet."
    linkBox.TextEditable=false
    linkBox.Text=currentLink
    linkBox.Visible=valid
    copyButton.Visible=valid
    copyButton.Text="COPY LINK"
    linkOverlay.Visible=true
end
on(copyButton.Activated,function()
    if currentLink=="" then return end
    if type(setclipboard)=="function" then
        local ok=pcall(setclipboard,currentLink)
        if ok then copyButton.Text="COPIED";linkHelp.Text="Link copied. Paste it into your browser or app.";return end
    end
    -- Standard Roblox client: show the URL for manual copying instead.
    linkBox.TextEditable=true
    linkBox:CaptureFocus()
    linkBox.CursorPosition=#currentLink+1
    linkBox.SelectionStart=1
    linkHelp.Text="Copy the selected link, then open it in your browser or app."
end)
on(linkBox.FocusLost,function() linkBox.Text=currentLink;linkBox.TextEditable=false end)
-- Embedded brand glyphs, rasterized into compact rectangle runs.
-- Font Awesome Free 6.7.2, Copyright 2024 Fonticons, Inc.
-- Icons CC BY 4.0: https://creativecommons.org/licenses/by/4.0/
-- Source: https://fontawesome.com/ (Discord and TikTok brand glyphs).
-- Adaptation: rasterized, quantized alpha, merged horizontal/vertical runs.
local brandGlyphs = {
    Discord = {
        {7,4,1,1,1},{8,4,1,1,2},{9,4,1,1,3},{10,4,1,1,2},{17,4,1,1,2},{18,4,1,1,3},{19,4,1,1,2},{20,4,1,1,1},
        {5,5,1,1,1},{6,5,1,1,3},{7,5,4,1,4},{11,5,2,1,2},{13,5,2,1,3},{15,5,2,1,2},{17,5,4,1,4},{21,5,1,1,3},
        {22,5,1,1,1},{4,6,1,1,1},{5,6,18,1,4},{23,6,1,1,1},{4,7,20,2,4},{3,8,1,1,2},{24,8,1,1,2},{3,9,22,3,4},
        {2,10,1,1,2},{25,10,1,1,2},{2,11,1,1,3},{25,11,1,1,3},{2,12,6,1,4},{8,12,1,1,3},{9,12,2,1,2},{11,12,6,1,4},
        {17,12,2,1,2},{19,12,1,1,3},{20,12,6,1,4},{1,13,1,1,1},{2,13,5,4,4},{7,13,1,1,3},{11,13,1,1,2},{12,13,4,4,4},
        {16,13,1,1,2},{20,13,1,1,3},{21,13,5,4,4},{26,13,1,1,1},{1,14,1,1,2},{7,14,1,2,2},{20,14,1,2,2},{26,14,1,1,2},
        {1,15,1,5,3},{26,15,1,5,3},{7,16,1,1,3},{11,16,1,1,2},{16,16,1,1,2},{20,16,1,1,3},{2,17,6,1,4},{8,17,1,1,3},
        {9,17,2,1,2},{11,17,6,1,4},{17,17,2,1,2},{19,17,1,1,3},{20,17,6,1,4},{2,18,24,2,4},{1,20,1,1,2},{2,20,5,1,4},
        {7,20,2,1,2},{9,20,1,1,3},{10,20,8,1,4},{18,20,1,1,3},{19,20,2,1,2},{21,20,5,1,4},{26,20,1,1,2},{2,21,1,1,2},
        {3,21,5,1,4},{8,21,1,2,3},{10,21,2,1,1},{12,21,4,1,2},{16,21,2,1,1},{19,21,1,2,3},{20,21,5,1,4},{25,21,1,1,2},
        {4,22,1,1,2},{5,22,3,1,4},{20,22,3,1,4},{23,22,1,1,2},{6,23,1,1,2},{7,23,1,1,3},{20,23,1,1,3},{21,23,1,1,2}
    },
    TikTok = {
        {14,0,1,20,1},{15,0,4,2,4},{19,0,1,1,2},{19,1,1,1,3},{15,2,5,2,4},{20,3,1,1,2},{15,4,6,1,4},{21,4,1,1,1},
        {15,5,7,1,4},{22,5,1,1,2},{15,6,8,1,4},{23,6,1,1,3},{24,6,1,1,2},{25,6,1,1,1},{15,7,11,2,4},{26,7,1,4,1},
        {15,9,4,12,4},{19,9,2,1,3},{21,9,5,1,4},{7,10,1,1,1},{8,10,1,1,2},{9,10,2,1,3},{11,10,1,1,2},{19,10,1,11,2},
        {21,10,1,1,2},{22,10,1,1,3},{23,10,3,1,4},{5,11,1,1,1},{6,11,1,1,3},{7,11,5,1,4},{23,11,2,1,1},{25,11,1,1,2},
        {4,12,1,1,1},{5,12,6,1,4},{11,12,1,3,3},{3,13,1,1,1},{4,13,7,1,4},{3,14,8,1,4},{2,15,1,1,2},{3,15,5,1,4},
        {8,15,1,1,3},{9,15,1,1,1},{2,16,1,1,3},{3,16,4,1,4},{7,16,1,1,2},{1,17,1,4,1},{2,17,4,4,4},{6,17,1,1,3},
        {6,18,1,2,2},{6,20,1,1,3},{14,20,1,1,2},{2,21,5,1,4},{7,21,1,1,2},{13,21,1,1,1},{14,21,5,1,4},{19,21,1,1,1},
        {2,22,1,1,2},{3,22,5,1,4},{8,22,1,1,2},{12,22,1,1,1},{13,22,1,1,3},{14,22,4,1,4},{18,22,1,1,3},{2,23,1,1,1},
        {3,23,7,1,4},{10,23,2,1,3},{12,23,6,1,4},{18,23,1,1,1},{3,24,1,1,2},{4,24,13,1,4},{17,24,1,1,3},{4,25,1,1,2},
        {5,25,11,1,4},{16,25,1,1,3},{5,26,1,1,1},{6,26,1,1,3},{7,26,8,1,4},{15,26,1,1,2},{7,27,1,1,2},{8,27,1,1,3},
        {9,27,3,1,4},{12,27,1,1,3},{13,27,1,1,2},{14,27,1,1,1}
    },
}
local function embeddedBrandIcon(parent,name)
    local glyph=ui("Frame",parent,{
        Size=UDim2.new(1,-6,1,-6),Position=UDim2.fromOffset(3,3),
        BackgroundTransparency=1,BorderSizePixel=0,ClipsDescendants=true
    })
    for _,r in ipairs(brandGlyphs[name] or {}) do
        ui("Frame",glyph,{
            Position=UDim2.fromScale(r[1]/28,r[2]/28),
            Size=UDim2.fromScale(r[3]/28,r[4]/28),
            BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=1-r[5]/4,
            BorderSizePixel=0,Active=false
        })
    end
    return glyph
end
local function communityButton(name,caption,url,y,accent,monogram)
    local b=button(credits,"",UDim2.new(1,-24,0,44),UDim2.fromOffset(12,y))
    b.BackgroundColor3=C.deep
    stroke(b,C.line,0.45)
    local mark=rounded(ui("Frame",b,{Size=UDim2.fromOffset(32,32),Position=UDim2.fromOffset(6,6),BackgroundColor3=accent,BorderSizePixel=0}),6)
    -- Default: embedded glyphs, no Roblox image permissions or downloads needed.
    -- Custom Texture IDs remain available as an explicit opt-in.
    local glyph=embeddedBrandIcon(mark,name)
    local custom=(options.CommunityIcons or {})[name]
    if options.UseCustomCommunityIcons == true and imageURI(custom) then
        local image=ui("ImageLabel",mark,{Size=UDim2.new(1,-4,1,-4),Position=UDim2.fromOffset(2,2),BackgroundTransparency=1,Image="",ImageTransparency=1,ScaleType=Enum.ScaleType.Fit})
        local uri=imageURI(custom)
        -- Keep the embedded glyph visible until the actual image is ready.
        local ok=pcall(function() image.Image=uri end)
        local function refreshIcon()
            if not alive or not image.Parent then return end
            local loaded=ok and image.IsLoaded
            image.ImageTransparency=loaded and 0 or 1
            glyph.Visible=not loaded
        end
        on(image:GetPropertyChangedSignal("IsLoaded"),refreshIcon)
        refreshIcon()
    end
    local t=label(b,name,UDim2.new(1,-65,0,20),UDim2.fromOffset(46,3),13)
    t.TextTruncate=Enum.TextTruncate.AtEnd
    local subtext=label(b,caption,UDim2.new(1,-65,0,17),UDim2.fromOffset(46,24),10)
    subtext.TextColor3=C.muted
    subtext.TextXAlignment=Enum.TextXAlignment.Left
    subtext.TextTruncate=Enum.TextTruncate.AtEnd
    local arrow=label(b,">",UDim2.fromOffset(16,44),UDim2.new(1,-19,0,0),16)
    arrow.TextColor3=C.red
    on(b.Activated,function() showLink(name,url) end)
end
communityButton("Discord","Join community",options.DiscordURL,36,Color3.fromRGB(88,101,242),"D")
communityButton("TikTok","Follow creator",options.TikTokURL,85,Color3.fromRGB(12,12,17),"T")

task.spawn(function()
local ok, image = pcall(function()
return Players:GetUserThumbnailAsync(
player.UserId,
Enum.ThumbnailType.HeadShot,
Enum.ThumbnailSize.Size150x150
)
end)
if ok and alive and avatar.Parent then
avatar.Image = image
end
end)
local content = ui("Frame", window, {
Size = UDim2.new(1, -188, 1, 0),
Position = UDim2.fromOffset(188, 0),
BackgroundTransparency = 1
})
local heading = label(
content,
"Main",
UDim2.fromOffset(370, 30),
UDim2.fromOffset(17, 12),
22
)
local sub = label(
content,
"",
UDim2.fromOffset(420, 18),
UDim2.fromOffset(18, 41),
11
)
sub.TextColor3 = C.muted
sub.TextTruncate = Enum.TextTruncate.AtEnd
local close = button(
content,
"X",
UDim2.fromOffset(38, 38),
UDim2.new(1, -50, 0, 10)
)
close.TextSize = 18
close.ZIndex = 10
close.BackgroundColor3 = C.selected
stroke(close,C.red,0.45)
local topLine = ui("Frame",content,{Size=UDim2.new(1,-32,0,2),Position=UDim2.fromOffset(16,65),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0})
gradient(topLine,C.red,C.bg,0)
local pages = {}
for _, name in ipairs(names) do
local p = ui("ScrollingFrame", content, {
Active = true,
ScrollingEnabled = true,
ScrollingDirection = Enum.ScrollingDirection.Y,
Size = UDim2.new(1, -32, 1, -88),
Position = UDim2.fromOffset(16, 76),
BackgroundTransparency = 1,
BorderSizePixel = 0,
ScrollBarThickness = 3,
CanvasSize = UDim2.fromOffset(0, 0),
Visible = false
})
local layout = ui("UIListLayout", p, {
Padding = UDim.new(0, 8),
SortOrder = Enum.SortOrder.LayoutOrder
})
on(
layout:GetPropertyChangedSignal(
"AbsoluteContentSize"
),
function()
p.CanvasSize = UDim2.fromOffset(
0,
layout.AbsoluteContentSize.Y + 12
)
end
)
pages[name] = p
pageOrders[p] = 0
end
local function card(page, str)
local frame = rounded(ui("Frame", page, {
Size = UDim2.new(1, -5, 0, 49),
BackgroundColor3 = C.card,
BorderSizePixel = 0
}), 8)
local t = label(
frame,
str,
UDim2.new(1, -193, 1, 0),
UDim2.fromOffset(17, 0),
13
)
t.TextYAlignment = Enum.TextYAlignment.Center
 t.TextTruncate = Enum.TextTruncate.AtEnd
 stroke(frame,C.line,0.32)
 local accent = rounded(ui("Frame",frame,{Size=UDim2.fromOffset(3,25),Position=UDim2.fromOffset(5,12),BackgroundColor3=C.red,BackgroundTransparency=0.35,BorderSizePixel=0}),2)
 return frame
end
local function rightButton(parent, str)
local b = button(
parent,
str,
UDim2.fromOffset(150, 30),
UDim2.new(1, -161, 0.5, -15)
)
b.BackgroundColor3 = C.selected
stroke(b,C.red,0.55)
return b
end
local function toggle(frame, fn)
    local state, busy = false, false
    local b = button(frame,"",UDim2.fromOffset(50,26),UDim2.new(1,-62,0.5,-13))
    b.BackgroundColor3=C.deep
    local outline=stroke(b,C.line,0.1)
    local knob=rounded(ui("Frame",b,{Size=UDim2.fromOffset(18,18),Position=UDim2.fromOffset(4,4),BackgroundColor3=C.muted,BorderSizePixel=0}),9)
    local stateText=label(frame,"OFF",UDim2.fromOffset(35,26),UDim2.new(1,-103,0.5,-13),10)
    stateText.TextColor3=C.muted
    local function paint(v)
        stateText.Text=v and "ON" or "OFF"
        stateText.TextColor3=v and C.red or C.muted
        animate(b,{BackgroundColor3=v and C.selected or C.deep})
        animate(knob,{Position=UDim2.fromOffset(v and 28 or 4,4),BackgroundColor3=v and C.red or C.muted})
        animate(outline,{Color=v and C.red or C.line})
    end
    local function set(v)
        v=v==true
        if busy or v==state then return end
        busy=true
        state=v
        paint(v)
        local ok,err=pcall(fn,v)
        if not ok then warn("[AGONY TOGGLE]",err); state=not v; paint(state) end
        busy=false
    end
    on(b.Activated,function() set(not state) end)
    return set
end
local function status(page, name)
local r = card(page, name)
local t = label(
r,
"Not Available",
UDim2.fromOffset(122, 27),
UDim2.new(1, -128, 0.5, -14),
9
)
t.TextYAlignment =
Enum.TextYAlignment.Center
t.TextTruncate =
Enum.TextTruncate.AtEnd
return t
end
local menuFrames = {}
local function hideMenus()
for _, m in ipairs(menuFrames) do
m.Visible = false
end
end
for _, page in pairs(pages) do
    on(page:GetPropertyChangedSignal("CanvasPosition"), hideMenus)
    on(page:GetPropertyChangedSignal("Visible"), hideMenus)
end
-- Sidebar scroll was local to its creation block; never access it as a global.
do
    local sidebarScroll = side:FindFirstChild("AgonyTabScroll")
    if sidebarScroll and sidebarScroll:IsA("ScrollingFrame") then
        on(sidebarScroll:GetPropertyChangedSignal("CanvasPosition"), hideMenus)
    end
end
local function dropdown(anchor, options, fn, keepOpen)
local h = math.min(
#options * 34 + 8,
130
)
local m = rounded(ui(
"ScrollingFrame",
content,
{
Size = UDim2.fromOffset(165, h),
BackgroundColor3 = C.side,
BorderSizePixel = 0,
Visible = false,
ZIndex = 20,
ScrollBarThickness = 3,
CanvasSize = UDim2.fromOffset(
0,
#options * 34 + 8
)
}
), 8)
table.insert(menuFrames, m)
local optionButtons = {}
for i, entry in ipairs(options) do
local b = button(
m,
entry.label,
UDim2.fromOffset(150, 30),
UDim2.fromOffset(
5,
4 + (i - 1) * 34
)
)
b.ZIndex = 21
if entry.value~=nil then optionButtons[entry.value] = b end
on(b.Activated, function()
if not keepOpen then hideMenus() end
fn(
entry.value,
entry.label
)
end)
end
on(anchor.Activated, function()
local show = not m.Visible
hideMenus()
if not show then
return
end
local factor = scale.Scale
if factor <= 0 then return end
local p = anchor.AbsolutePosition - content.AbsolutePosition
local width, height = content.AbsoluteSize.X / factor, content.AbsoluteSize.Y / factor
local top, bottom = 76, height - 8
local page = anchor:FindFirstAncestorWhichIsA("ScrollingFrame")
if page and page:IsDescendantOf(content) then
    local offset = (page.AbsolutePosition.Y - content.AbsolutePosition.Y) / factor
    top = math.max(top, offset)
    bottom = math.min(bottom, offset + page.AbsoluteSize.Y / factor)
end
local aTop, aBottom = p.Y / factor, (p.Y + anchor.AbsoluteSize.Y) / factor
if aBottom <= top or aTop >= bottom then return end
local below, above = math.max(0, bottom-aBottom), math.max(0, aTop-top)
local useBelow = below >= h or below >= above
local available = useBelow and below or above
local actualH = math.min(h, math.max(0, available))
if actualH < 36 then return end
local x = math.clamp(p.X/factor, 0, math.max(0,width-165-6))
local y = useBelow and aBottom or aTop-actualH
m.Size = UDim2.fromOffset(165, actualH)
m.Position = UDim2.fromOffset(x, math.clamp(y,top,math.max(top,bottom-actualH)))
m.CanvasPosition = Vector2.zero
m.Visible = true
end)
return optionButtons
end
local function showPage(name)
assert(pages[name], "Unknown tab: " .. tostring(name))
hideMenus()
for n, p in pairs(pages) do
p.Visible = n == name
local active = n == name
local decor=tabDecor[n]
decor.rail.Visible=active
animate(tabs[n],{BackgroundColor3=active and C.selected or C.card})
animate(decor.outline,{Color=active and C.red or C.line,Transparency=active and 0.12 or 0.65})
decor.index.TextColor3=active and C.red or C.muted
if decor.icon then decor.icon.ImageColor3=active and C.red or C.muted end
decor.arrow.TextColor3=active and C.red or C.muted
end
heading.Text = name
sub.Text = name=="Home" and "" or (desc[name] or "")
sub.Visible = sub.Text ~= ""
heading.Position=UDim2.fromOffset(17,sub.Visible and 12 or 18)
if name=="Home" then
    topLine.Position=UDim2.fromOffset(16,55)
    pages[name].Position=UDim2.fromOffset(16,66)
    pages[name].Size=UDim2.new(1,-32,1,-78)
else
    topLine.Position=UDim2.fromOffset(16,65)
end
end
for name, b in pairs(tabs) do
on(b.Activated, function()
showPage(name)
end)
end
showPage(names[1])
local function draggable(target, handle, scaled)
local moving = false
local inputRef
local start
local origin
local moved = false
on(handle.InputBegan, function(input)
if input.UserInputType ==
Enum.UserInputType.MouseButton1
or input.UserInputType ==
Enum.UserInputType.Touch then
moving = true
inputRef = input
start = input.Position
origin = target.Position
moved = false
end
end)
on(UIS.InputChanged, function(input)
if not moving or not start then
return
end
if input.UserInputType ~=
Enum.UserInputType.MouseMovement
and input ~= inputRef then
return
end
local d = input.Position - start
if d.Magnitude > 6 then
moved = true
end
local f = scaled and scale.Scale or 1
target.Position = UDim2.new(
origin.X.Scale,
origin.X.Offset + d.X / f,
origin.Y.Scale,
origin.Y.Offset + d.Y / f
)
end)
on(UIS.InputEnded, function(input)
if input == inputRef or (inputRef and input.UserInputType == Enum.UserInputType.MouseButton1 and inputRef.UserInputType == Enum.UserInputType.MouseButton1) then
moving = false
inputRef = nil
end
end)
return function()
return moved
end
end
local dragBar = ui("TextButton", content, {
Size = UDim2.new(1, -100, 0, 65),
BackgroundTransparency = 1,
Text = "",
ZIndex = 3
})
draggable(window, dragBar, false)
local float = rounded(ui(
"ImageButton",
screen,
{
Name = "AgonyFloatingButton",
ZIndex = 20,
Size = UDim2.fromOffset(56, 56),
Position = UDim2.new(0, 20, 0.5, -28),
BackgroundColor3 = C.selected,
BorderSizePixel = 0,
Image = "",
ScaleType = Enum.ScaleType.Fit,
Visible = false
}
), 12)
ui("UIStroke", float, {
Color = C.blue,
Thickness = 1.5
})
local fallbackFloat = label(
float,
"AG",
UDim2.fromScale(1, 1),
nil,
16
)
fallbackFloat.TextColor3 = C.white
fallbackFloat.ZIndex = 21
gradient(float, Color3.fromRGB(255,80,103), Color3.fromRGB(120,32,56), 45)
float.BackgroundColor3 = Color3.new(1,1,1)
fallbackFloat.TextXAlignment =
Enum.TextXAlignment.Center
fallbackFloat.TextYAlignment =
Enum.TextYAlignment.Center
local movedFloat = draggable(
float,
float,
false
)
on(float.Activated, function()
if not movedFloat() then
window.Visible = not window.Visible
end
end)
on(close.Activated, function()
window.Visible = false
end)
do
    local glowClock = 0
    local glowAccum = 0
    on(Run.Heartbeat, function(dt)
        if not alive then return end
        glowClock = glowClock + dt
        glowAccum = glowAccum + dt
        if glowAccum < 0.075 then return end
        glowAccum = 0
        local pulse = (math.sin(glowClock * 3) + 1) * 0.5
        local color = Color3.fromRGB(255,
            math.floor(35 + 65 * pulse),
            math.floor(48 + 65 * pulse))
        local transparency = 0.08 + 0.62 * (1 - pulse)
        if title.Parent then
            title.TextColor3 = color
            titleGlow.Transparency = transparency
            shellStroke.Transparency = 0.24 + 0.32 * (1-pulse)
        end
        if loadTitle.Parent and loading.Parent then
            loadTitle.TextColor3 = color
            loadGlow.Transparency = transparency
        end
    end)
end

-- Original logo source from the previous AGONY HUB project. Optional; the UI
-- still works when remote assets/local custom asset APIs are not available.
local logoPairs={}
local resolvedLogo=imageURI(options.Logo)
local brandIsLocal=false
local function registerLogo(image,fallback)
    table.insert(logoPairs,{image,fallback})
    if resolvedLogo then displayImage(image,fallback,resolvedLogo,nil,brandIsLocal) end
end
registerLogo(logoLoading,fallbackLoading)
registerLogo(sideLogo,fallbackSide)
-- Keep the actual logo untinted on the floating icon.
for _,child in ipairs(float:GetChildren()) do
    if child:IsA("UIGradient") then child:Destroy() end
end
float.BackgroundColor3=C.selected
registerLogo(float,fallbackFloat)
if not resolvedLogo and type(options.LogoURL)=="string" and options.LogoURL~="" then
    task.spawn(function()
        local assetFn=type(getcustomasset)=="function" and getcustomasset or (type(getsynasset)=="function" and getsynasset or nil)
        if not assetFn or type(writefile)~="function" then return end
        local path="AGONY_HUB_LOGO.png"
        local asset
        if type(isfile)=="function" then
            local ok,exists=pcall(isfile,path)
            if ok and exists then local good,v=pcall(assetFn,path);if good then asset=v end end
        end
        if type(asset)~="string" or asset=="" then
            local ok,body=pcall(function() return game:HttpGet(options.LogoURL) end)
            if alive and screen.Parent == pg and ok and type(body)=="string" and body:sub(2,4)=="PNG" then
                local saved=pcall(writefile,path,body)
                if saved then local good,v=pcall(assetFn,path);if good then asset=v end end
            end
        end
        if not alive or screen.Parent ~= pg or type(asset)~="string" or asset=="" then return end
        resolvedLogo=asset
        brandIsLocal=true
        for _,pair in ipairs(logoPairs) do
            if pair[1].Parent and pair[2].Parent then displayImage(pair[1],pair[2],asset,nil,true) end
        end
    end)
end
on(window:GetPropertyChangedSignal("Visible"), hideMenus)
local cameraConnection
local function bindCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraConnection = on(camera:GetPropertyChangedSignal("ViewportSize"), resize) end
    resize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), bindCamera)
bindCamera()
local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, ...)
    if not ok then warn("[AGONY UI]", err) end
end
local function pageFor(name)
    assert(alive, "UI destroyed")
    return assert(pages[name], "Unknown tab: " .. tostring(name))
end
function Hub:Toggle(tab, name, default, callback)
    local set = toggle(card(pageFor(tab), name), callback or function() end)
    if default == true then set(true) end
    return set
end
function Hub:Button(tab, name, text, callback)
    local b = rightButton(card(pageFor(tab), name), text or "RUN")
    on(b.Activated, function() call(callback) end)
    return b
end
function Hub:Dropdown(tab, name, values, default, callback)
    local entries = {}
    for _, value in ipairs(values) do
        table.insert(entries, {label = tostring(value), value = value})
    end
    local selected = default or values[1]
    local b = rightButton(card(pageFor(tab), name), tostring(selected or "SELECT"))
    dropdown(b, entries, function(value, text)
        selected = value
        b.Text = text
        call(callback, value)
    end)
    return function() return selected end
end
function Hub:Textbox(tab, name, placeholder, default, callback)
    local box = rounded(ui("TextBox", card(pageFor(tab), name), {
        Size = UDim2.fromOffset(150, 30),
        Position = UDim2.new(1, -161, 0.5, -15),
        BackgroundColor3 = C.side, BorderSizePixel = 0,
        TextColor3 = C.white, PlaceholderText = placeholder or "Enter text",
        Text = tostring(default or ""), ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 10
    }), 8)
    on(box.FocusLost, function(enterPressed) call(callback, box.Text, enterPressed) end)
    return box
end
function Hub:Label(tab, name, value)
    local t = status(pageFor(tab), name)
    t.Text = tostring(value or "")
    return t
end
function Hub:Section(tab, name, prefix)
    local f=ui("Frame",pageFor(tab),{Size=UDim2.new(1,-5,0,29),BackgroundTransparency=1})
    local t=label(f,(prefix==false and "" or "//  ")..name,UDim2.new(1,-12,1,0),UDim2.fromOffset(8,0),12)
    t.TextColor3=C.red
    return t
end
function Hub:ShowTab(name) showPage(name) end
function Hub:SetVisible(value)
    if not alive then return end
    if float.Visible then window.Visible = value == true end
end
function Hub:Destroy()
    dispose(false)
end
-- Live dashboard; metrics are local and no network requests are sent.
function Hub:Dashboard(tab)
    local page=pageFor(tab)
    if self.HomeBuilt then return end
    self.HomeBuilt=true
    local hero=rounded(ui("Frame",page,{Size=UDim2.new(1,-5,0,100),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ClipsDescendants=true}),12)
    gradient(hero,Color3.fromRGB(28,11,19),Color3.fromRGB(67,12,24),12)
    local heroEdge=stroke(hero,C.red,0.25)
    -- Logo showcase: no 3D models, monster, fire, or external UI framework.
    local art=ui("Frame",hero,{Size=UDim2.new(0.37,0,1,0),Position=UDim2.fromScale(0.63,0),BackgroundTransparency=1,ClipsDescendants=true})
    for i=1,3 do
        local ring=rounded(ui("Frame",art,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.53,0.5),Size=UDim2.fromOffset(64+i*22,64+i*22),BackgroundTransparency=1,BorderSizePixel=0}),100)
        stroke(ring,C.red,0.66+i*0.08,1)
    end
    for i=1,3 do
        ui("Frame",art,{Size=UDim2.fromOffset(14,160),Position=UDim2.fromScale(0.12+i*0.22,-0.2),Rotation=28,BackgroundColor3=C.red,BackgroundTransparency=0.94,BorderSizePixel=0})
    end
    local badge=rounded(ui("Frame",art,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.53,0.5),Size=UDim2.fromOffset(94,94),BackgroundColor3=C.deep,BackgroundTransparency=0.23,BorderSizePixel=0}),16)
    stroke(badge,C.red,0.38,1.5)
    local brand=ui("ImageLabel",badge,{Name="AgonyHubLogo",Size=UDim2.new(1,-8,1,-8),Position=UDim2.fromOffset(4,4),BackgroundTransparency=1,Image="",ScaleType=Enum.ScaleType.Fit})
    local fallback=label(badge,"AG",UDim2.fromScale(1,1),nil,34)
    fallback.TextXAlignment=Enum.TextXAlignment.Center;fallback.TextColor3=C.red
    registerLogo(brand,fallback)
    local word=label(hero,"A G O N Y  H U B",UDim2.new(0.64,-18,0,17),UDim2.fromOffset(15,13),11)
    word.TextColor3=C.red
    local welcome=label(hero,"",UDim2.new(0.63,-18,0,35),UDim2.fromOffset(15,32),24)
    welcome.TextTruncate=Enum.TextTruncate.AtEnd
    table.insert(welcomeLabels,welcome)
    refreshPrivacy()
    local marker=ui("Frame",hero,{Size=UDim2.fromOffset(100,3),Position=UDim2.fromOffset(16,78),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0})
    gradient(marker,C.red,C.amber)
    local performanceRow=ui("Frame",page,{Size=UDim2.new(1,-5,0,23),BackgroundTransparency=1})
    local performance=label(performanceRow,"PERFORMANCE",UDim2.new(1,-12,1,0),UDim2.fromOffset(8,0),11)
    performance.TextColor3=C.red
    local metrics=ui("Frame",page,{Size=UDim2.new(1,-5,0,106),BackgroundTransparency=1})
    ui("UIListLayout",metrics,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder})
    local function metric(index,name,caption,color)
        local f=rounded(ui("Frame",metrics,{Size=UDim2.new(0.25,-6,1,0),LayoutOrder=index,BackgroundColor3=C.card,BorderSizePixel=0}),10)
        stroke(f,color,0.55)
        local t=label(f,name,UDim2.new(1,-20,0,23),UDim2.fromOffset(10,8),12);t.TextColor3=C.muted
        local val=label(f,"--",UDim2.new(1,-20,0,40),UDim2.fromOffset(10,31),27);val.TextColor3=color;val.TextScaled=true
        ui("UITextSizeConstraint",val,{MinTextSize=12,MaxTextSize=27})
        local foot=label(f,caption,UDim2.new(1,-20,0,20),UDim2.fromOffset(10,77),12);foot.TextColor3=C.muted
        return val,foot
    end
    local fps,fpsRating=metric(1,"FPS","MEASURING...",C.red)
    local ping,pingRating=metric(2,"PING","MEASURING...",C.amber)
    local count=metric(3,"SERVER","players",C.green)
    local elapsed=metric(4,"SESSION","hub uptime",C.white)
    local homeCards=ui("Frame",page,{Size=UDim2.new(1,-5,0,166),BackgroundTransparency=1})
    profile.Parent=homeCards
    profile.Visible=true
    credits.Parent=homeCards
    credits.Visible=true
    local frames, seconds, started=0,0,os.clock()
    on(Run.RenderStepped,function(dt)
        frames = frames + 1;seconds = seconds + dt
        if seconds<1 then return end
        local currentFPS=math.floor(frames/seconds+0.5);frames,seconds=0,0
        if not window.Visible or not page.Visible then return end
        fps.Text=tostring(currentFPS)
        local function rate(valueLabel,ratingLabel,rating,color)
            valueLabel.TextColor3=color
            ratingLabel.TextColor3=color
            ratingLabel.Text=rating
        end
        if currentFPS>=60 then rate(fps,fpsRating,"EXCELLENT",C.green)
        elseif currentFPS>=45 then rate(fps,fpsRating,"GOOD",C.green)
        elseif currentFPS>=30 then rate(fps,fpsRating,"FAIR",C.amber)
        else rate(fps,fpsRating,"POOR",C.red) end
        local ok,ms=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
        if ok and type(ms)=="number" and ms>=0 and ms<math.huge then
            ping.Text=tostring(math.floor(ms+0.5)).." ms"
            if ms<=50 then rate(ping,pingRating,"EXCELLENT",C.green)
            elseif ms<=100 then rate(ping,pingRating,"GOOD",C.green)
            elseif ms<=150 then rate(ping,pingRating,"FAIR",C.amber)
            else rate(ping,pingRating,"POOR",C.red) end
        else
            ping.Text="N/A"
            rate(ping,pingRating,"UNAVAILABLE",C.muted)
        end
        count.Text=tostring(#Players:GetPlayers()).."/"..tostring(Players.MaxPlayers)
        local t=math.floor(os.clock()-started)
        elapsed.Text=string.format("%02d:%02d",math.floor(t/60),t%60)
    end)
end
Hub.Home = Hub.Dashboard
Hub.Pages = pages
Hub.Theme = C
local duration = math.max(0, tonumber(options.LoadingTime) or 10)
local started = os.clock()
local function finish()
    if not alive or screen.Parent ~= pg then return end
    loading:Destroy()
    float.Visible = true
    if options.OpenOnLoad then window.Visible = true end
end
if duration == 0 then
    finish()
else
    task.spawn(function()
        while alive and screen.Parent == pg do
            local progress = math.clamp((os.clock() - started) / duration, 0, 1)
            barFill.Size = UDim2.fromScale(progress, 1)
            barLabel.Text = "Loading... " .. tostring(math.floor(progress * 100)) .. "%"
            if progress >= 1 then break end
            task.wait(0.05)
        end
        if alive then finish() end
    end)
end
return Hub
end
return Library

end)()
local Hub = AgonyUI.Create({
    Id = "AgonyHubBloxFruits",
    Version = "2.0.7",
    Developer = "mrpopsicle12",
    HideUsername = true,
    DiscordURL = "https://discord.gg/PNrfkj73eT",
    TikTokURL = "https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
    Tabs = {"Home", "Main"},
    Descriptions = {Home = "Dashboard", Main = "First Sea"},
    OpenOnLoad = true,
    LoadingTime = 10,
    Logo = "",
    LogoURL = "https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",
    UseCustomCommunityIcons = false,
    CommunityIcons = {
        Discord = "rbxassetid://118812867465194",
        TikTok = "rbxassetid://109900625431595",
    },
    TabIcons = {
        Home = "rbxassetid://10723407389",
        Main = "rbxassetid://10723424838",
    },
})
Hub:Home("Home")
Hub:Section("Main","First Sea")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local firstSea = game.PlaceId == 2753915549
local Quest = {
    Name = "BanditQuest1",
    Id = 1,
    Enemy = "Bandit",
    Required = 5,
    MinimumLevel = 0,
    MaximumLevel = 9,
    NPC = Vector3.new(1051.79785,14.5119333,1557.74255),
    Area = Vector3.new(1114.26172,13.1855764,1590.18359)
}
local Settings = {AutoFarmLevel = false, AutoAttack = true, BringMobs = true, Weapon = "Melee", FarmHeight = 5, AttackSpeed = 3, FastAttack = false}
local onFarmChanged
local setFarm = Hub:Toggle("Main","Auto Farm Level",false,function(value)
    if onFarmChanged then onFarmChanged(value) end
end)
local farmStatus = Hub:Label("Main","Farm Status",firstSea and "Ready" or "First Sea only")
local weaponStatus = Hub:Label("Main","Equipped Weapon","None")
local groupStatus = Hub:Label("Main","Bring Mobs Status","Idle")
local killStatus = Hub:Label("Main","Observed Kills","0 / 5")
local attackStatus = Hub:Label("Main","Attack Status","Idle")
local session = 0
local hover = nil
local movement = nil
local attackPulse = nil
local TWEEN_SPEED = 180
Hub:Dropdown("Main","Select Weapon",{"Melee","Sword","Blox Fruit","Gun"},"Melee",function(value)
    Settings.Weapon = value
end)
Hub:Dropdown("Main","Farm Height",{"4","5","6","8","10"},"5",function(value)
    Settings.FarmHeight = tonumber(value) or 5
end)
Hub:Toggle("Main","Auto Attack",true,function(value)
    Settings.AutoAttack = value
end)
Hub:Toggle("Main","Fast Attack",false,function(value)
    Settings.FastAttack = value
end)
Hub:Dropdown("Main","Attack Speed",{"2","3","4","5","6"},"3",function(value)
    Settings.AttackSpeed = math.clamp(tonumber(value) or 3,2,6)
end)
Hub:Toggle("Main","Bring Mobs",true,function(value)
    Settings.BringMobs = value
end)
local function status(label,value)
    if label.Parent and label.Text ~= value then
        label.Text = value
        print("[AGONY HUB] "..value)
    end
end
local function active(id)
    return Settings.AutoFarmLevel and id == session and farmStatus:IsDescendantOf(game)
end
local function characterParts()
    local model = player.Character
    if not model then return end
    local h = model:FindFirstChildOfClass("Humanoid")
    local r = model:FindFirstChild("HumanoidRootPart")
    if h and r and h.Health > 0 then return model,h,r end
end
local function level()
    local data = player:FindFirstChild("Data")
    local v = data and data:FindFirstChild("Level")
    return v and tonumber(v.Value)
end
local function category(tool)
    local tip = string.lower(tool.ToolTip or ""):gsub("[^%a]","")
    if tip == "melee" or tip == "combat" or tool.Name == "Combat" then return "Melee" end
    if tip == "sword" then return "Sword" end
    if tip == "bloxfruit" or tip == "devilfruit" or tip == "fruit" then return "Blox Fruit" end
    if tip == "gun" then return "Gun" end
end
local function equip(character,humanoid)
    for _,tool in ipairs(character:GetChildren()) do
        if tool:IsA("Tool") and category(tool) == Settings.Weapon then return tool end
    end
    local backpack = player:FindFirstChildOfClass("Backpack")
    if backpack then
        for _,tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") and category(tool) == Settings.Weapon then
                humanoid:EquipTool(tool)
                if tool.Parent == character then return tool end
            end
        end
    end
end
local function attackRate()
    return Settings.FastAttack and math.min(Settings.AttackSpeed * 2,12) or Settings.AttackSpeed
end
local function hubWindowOpen()
    local node = farmStatus
    while node and node.Parent do
        if node.Parent:IsA("ScreenGui") then
            return node:IsA("GuiObject") and node.Visible
        end
        node = node.Parent
    end
    return false
end
local function releaseAttack(id)
    if not attackPulse or (id and attackPulse.id ~= id) then return end
    local pulse = attackPulse
    attackPulse = nil
    pcall(pulse.release)
end
local function triggerAttack(id,tool,target,method,now)
    releaseAttack(id)
    local duration = math.min(0.18,0.55 / attackRate())
    local release
    if method == "Tool" then
        if not tool.Enabled then return false,"cooldown" end
        local ok = pcall(function() tool:Activate() end)
        if not ok then return false,"unavailable" end
        release = function() if tool.Parent then tool:Deactivate() end end
    else
        if hubWindowOpen() then return false,"hub open" end
        local camera = workspace.CurrentCamera
        if not camera then return false,"not visible" end
        local point,visible = camera:WorldToScreenPoint(target.Position)
        if not visible then return false,"not visible" end
        local x,y = math.floor(point.X),math.floor(point.Y)
        if method == "Touch" or method == "Mouse" then
            local ok,service = pcall(function()
                local input = game:GetService("VirtualInputManager")
                if method == "Touch" then
                    input:SendTouchEvent(991,0,x,y)
                else
                    input:SendMouseButtonEvent(x,y,0,true,game,0)
                end
                return input
            end)
            if not ok then return false,"unavailable" end
            release = function()
                if method == "Touch" then
                    service:SendTouchEvent(991,2,x,y)
                else
                    service:SendMouseButtonEvent(x,y,0,false,game,0)
                end
            end
        else
            local projected,onScreen = camera:WorldToViewportPoint(target.Position)
            if not onScreen then return false,"not visible" end
            local p = Vector2.new(projected.X,projected.Y)
            local frame = camera.CFrame
            local ok,service = pcall(function()
                local input = game:GetService("VirtualUser")
                input:Button1Down(p,frame)
                return input
            end)
            if not ok then return false,"unavailable" end
            release = function() service:Button1Up(p,frame) end
        end
    end
    attackPulse = {id=id,release=release,releaseAt=now+duration}
    return true
end
local function releaseHover(id)
    if not hover or (id and hover.id ~= id) then return end
    local h = hover
    hover = nil
    if h.position then h.position:Destroy() end
    if h.attachment then h.attachment:Destroy() end
end
local function holdAbove(id,root)
    if not hover or hover.root ~= root or hover.id ~= id then
        releaseHover()
        local attachment = Instance.new("Attachment")
        attachment.Name = "AgonyFarmAnchor"
        attachment.Parent = root
        local align = Instance.new("AlignPosition")
        align.Name = "AgonyFarmHover"
        align.Mode = Enum.PositionAlignmentMode.OneAttachment
        align.Attachment0 = attachment
        align.ApplyAtCenterOfMass = true
        align.MaxForce = math.max(10000,root.AssemblyMass * workspace.Gravity * 50)
        align.MaxVelocity = 80
        align.Responsiveness = 100
        align.RigidityEnabled = true
        align.Position = Quest.Area + Vector3.new(0,Settings.FarmHeight,0)
        align.Parent = root
        hover = {id = id, root = root, attachment = attachment, position = align}
    end
    hover.position.Position = Quest.Area + Vector3.new(0,Settings.FarmHeight,0)
end
local function cancelTween(id)
    if not movement or (id and movement.id ~= id) then return end
    local old = movement
    movement = nil
    old.tween:Cancel()
    old.tween:Destroy()
end
local function startTween(id,position)
    if not active(id) then return end
    local _,h,r = characterParts()
    if not r then return end
    local distance = (r.Position - position).Magnitude
    if distance <= 3 then
        cancelTween(id)
        return
    end
    if movement and movement.id == id and movement.root == r
        and (movement.position - position).Magnitude <= 3
        and movement.tween.PlaybackState == Enum.PlaybackState.Playing then
        return movement
    end
    cancelTween()
    releaseHover(id)
    h:MoveTo(r.Position)
    local duration = math.max(0.05,distance / TWEEN_SPEED)
    local goal = CFrame.new(position) * r.CFrame.Rotation
    local tween = TweenService:Create(r,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame = goal})
    local entry = {id = id,root = r,position = position,tween = tween,deadline = os.clock() + duration + 5}
    movement = entry
    print("[AGONY HUB] Tween target:",position,"Distance:",math.floor(distance))
    tween:Play()
    return entry
end
local function travel(id,position)
    releaseHover(id)
    if not active(id) then return false end
    local _,_,r = characterParts()
    if not r then return false end
    if (r.Position - position).Magnitude <= 3 then return true end
    local entry = startTween(id,position)
    if not entry then return false end
    while active(id) and movement == entry and os.clock() < entry.deadline do
        local _,_,root = characterParts()
        if root ~= entry.root then break end
        if (root.Position - position).Magnitude <= 3 then
            cancelTween(id)
            return true
        end
        if entry.tween.PlaybackState ~= Enum.PlaybackState.Playing then break end
        task.wait(0.08)
    end
    local arrived = active(id) and entry.root.Parent and (entry.root.Position - position).Magnitude <= 3
    if movement == entry then cancelTween(id) end
    return arrived == true
end
local function stop(id,message)
    if id ~= session then return end
    releaseAttack(id)
    cancelTween(id)
    releaseHover(id)
    if not Settings.AutoFarmLevel then return end
    Settings.AutoFarmLevel = false
    status(farmStatus,message)
    task.defer(function()
        if id == session then setFarm(false) end
    end)
end
local function requestQuest(id)
    status(farmStatus,"Tweening to quest")
    if not travel(id,Quest.NPC) then return false,"Cannot reach quest" end
    if not active(id) then return false,"Stopped" end
    local deadline = os.clock() + 5
    local giver
    repeat
        local npcs = workspace:FindFirstChild("NPCs")
        giver = npcs and npcs:FindFirstChild("Bandit Quest Giver")
        if giver then break end
        task.wait(0.2)
    until not active(id) or os.clock() >= deadline
    if not active(id) then return false,"Stopped" end
    if not giver then return false,"Quest NPC unavailable" end
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local remote = remotes and remotes:FindFirstChild("CommF_")
    if not remote or not remote:IsA("RemoteFunction") then return false,"Quest remote unavailable" end
    status(farmStatus,"Requesting quest")
    local done,ok,result = false,false,nil
    task.spawn(function()
        ok,result = pcall(function() return remote:InvokeServer("StartQuest",Quest.Name,Quest.Id) end)
        done = true
    end)
    local deadline = os.clock() + 10
    while active(id) and not done and os.clock() < deadline do task.wait(0.1) end
    if not done then return false,"Quest response timeout" end
    if not ok or result == false then return false,"Quest request failed" end
    print("[AGONY HUB] Quest response:",result)
    return true
end
local function farm(id)
    local lv = level()
    if not lv then return stop(id,"Level unavailable") end
    if lv < Quest.MinimumLevel or lv > Quest.MaximumLevel then return stop(id,"Bandit test: Lv. 0-9") end
    local ok,message = requestQuest(id)
    if not ok then return stop(id,message) end
    status(farmStatus,"Tweening to Bandits")
    if not travel(id,Quest.Area + Vector3.new(0,Settings.FarmHeight,0)) then return stop(id,"Cannot reach Bandits") end
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return stop(id,"Enemies unavailable") end
    local watched,attempted,counted,previousHealth = {},{},{},{}
    local kills,nextAttack,nextGroup = 0,0,0
    local lastDamage = -math.huge
    local methods = {"Touch","Mouse","M1","Tool"}
    local methodIndex = 1
    local attackMethod = methods[methodIndex]
    local methodStart = os.clock()
    local methodPulses = 0
    local selectedTool = nil
    local function advanceMethod(now)
        if methodIndex < #methods then
            methodIndex = methodIndex + 1
            attackMethod = methods[methodIndex]
            methodStart = now
            methodPulses = 0
            print("[AGONY HUB] Attack method:",attackMethod)
        end
    end
    local deadline = os.clock() + 180
    while active(id) and os.clock() < deadline do
        local currentLevel = level()
        if currentLevel and currentLevel > Quest.MaximumLevel then return stop(id,"Lv. 10 reached") end
        local character,h,r = characterParts()
        if not r then return stop(id,"Character unavailable") end
        cancelTween(id)
        if not hover or hover.root ~= r then h:MoveTo(r.Position) end
        holdAbove(id,r)
        for enemy,humanoid in pairs(watched) do
            if previousHealth[enemy] and humanoid.Health < previousHealth[enemy] then
                lastDamage = os.clock()
            end
            previousHealth[enemy] = humanoid.Health
            if not counted[enemy] and humanoid.Health <= 0 then
                counted[enemy] = true
                kills = kills + 1
                status(killStatus,tostring(kills).." / "..Quest.Required)
            end
        end
        if kills >= Quest.Required then return stop(id,"5 kills observed") end
        local candidates = {}
        local now = os.clock()
        if attackPulse and attackPulse.id == id and (now >= attackPulse.releaseAt or not Settings.AutoAttack) then
            releaseAttack(id)
        end
        local grouping = Settings.BringMobs and now >= nextGroup
        if grouping then nextGroup = now + 1.5 end
        for _,enemy in ipairs(folder:GetChildren()) do
            if enemy:IsA("Model") and enemy.Name == Quest.Enemy then
                local eh = enemy:FindFirstChildOfClass("Humanoid")
                local er = enemy:FindFirstChild("HumanoidRootPart")
                if eh and er and eh.Health > 0 and (er.Position - Quest.Area).Magnitude <= 230 then
                    if watched[enemy] ~= eh or counted[enemy] then
                        attempted[enemy] = nil
                        counted[enemy] = nil
                        previousHealth[enemy] = eh.Health
                    end
                    watched[enemy] = eh
                    if grouping and (er.Position - Quest.Area).Magnitude > 5 then
                        local tries = attempted[enemy] or 0
                        if tries < 4 then
                            attempted[enemy] = tries + 1
                            local n = #candidates + 1
                            local angle = n * 2.39996323
                            local offset = Vector3.new(math.cos(angle)*1.5,0,math.sin(angle)*1.5)
                            pcall(function() enemy:PivotTo(CFrame.new(Quest.Area + offset)) end)
                        end
                    end
                    candidates[#candidates+1] = er
                end
            end
        end
        local target,distance,grouped = nil,math.huge,0
        for _,er in ipairs(candidates) do
            local d = (er.Position - r.Position).Magnitude
            if d < distance then target,distance = er,d end
            if (er.Position - Quest.Area).Magnitude <= 8 then grouped = grouped + 1 end
        end
        if Settings.BringMobs then
            status(groupStatus,tostring(grouped).." / "..#candidates.." near point")
        else
            status(groupStatus,"Off")
        end
        local tool = equip(character,h)
        status(weaponStatus,tool and tool.Name or (Settings.Weapon.." not found"))
        if tool ~= selectedTool then
            releaseAttack(id)
            selectedTool = tool
            methodIndex = 1
            attackMethod = methods[methodIndex]
            methodStart = now
            methodPulses = 0
            nextAttack = now
        end
        if not Settings.AutoAttack or not target or not tool then
            releaseAttack(id)
            methodStart = now
            methodPulses = 0
            nextAttack = now
            status(attackStatus,not Settings.AutoAttack and "Off" or (not target and "Waiting for target" or "Weapon unavailable"))
        elseif distance <= Settings.FarmHeight + 4 and hover and hover.id == id then
            if methodIndex < #methods and methodPulses >= 8 and now - math.max(lastDamage,methodStart) >= 3 then
                releaseAttack(id)
                advanceMethod(now)
            end
            local rate = attackRate()
            local method = hubWindowOpen() and "Tool" or attackMethod
            local interval = 1 / rate
            if now >= nextAttack and not attackPulse then
                nextAttack = now + interval
                local success,reason = triggerAttack(id,tool,target,method,now)
                if success and method == attackMethod then
                    methodPulses = methodPulses + 1
                elseif not success and reason == "unavailable" and method == attackMethod then
                    advanceMethod(now)
                end
            end
            if now - lastDamage < 3 then
                status(attackStatus,"Damage observed / "..rate.."/s")
            elseif hubWindowOpen() and attackMethod ~= "Tool" then
                status(attackStatus,"Close hub for auto tap")
            elseif methodPulses >= 8 and now - lastDamage >= 3 then
                status(attackStatus,method.." - no damage")
            else
                status(attackStatus,method.." / "..rate.."/s")
            end
        else
            releaseAttack(id)
            status(attackStatus,"Waiting for range")
        end
        local above = Quest.Area + Vector3.new(0,Settings.FarmHeight,0)
        if (r.Position - above).Magnitude > 3 then
            status(farmStatus,"Holding fixed point")
        elseif not target then
            status(farmStatus,"Waiting above spawn")
        elseif distance > Settings.FarmHeight + 4 then
            status(farmStatus,"Waiting for mobs to group")
        elseif not Settings.AutoAttack then
            status(farmStatus,"Holding above spawn")
        elseif not tool then
            status(farmStatus,"Selected weapon not found")
        else
            status(farmStatus,"Attacking from fixed point")
        end
        task.wait(0.02)
    end
    releaseAttack(id)
    cancelTween(id)
    releaseHover(id)
    if active(id) then stop(id,"Test timeout") end
end
onFarmChanged = function(value)
    session = session + 1
    local id = session
    releaseAttack()
    cancelTween()
    releaseHover()
    if not value then
        local wasRunning = Settings.AutoFarmLevel
        Settings.AutoFarmLevel = false
        local _,h,r = characterParts()
        if r then h:MoveTo(r.Position) end
        if wasRunning then status(farmStatus,"Stopped") end
        status(attackStatus,"Idle")
        return
    end
    if not firstSea then
        status(farmStatus,"First Sea only")
        task.defer(function() if id == session then setFarm(false) end end)
        return
    end
    Settings.AutoFarmLevel = true
    status(killStatus,"0 / "..Quest.Required)
    status(attackStatus,"Ready")
    status(farmStatus,"Starting")
    task.spawn(function()
        local ok,err = pcall(farm,id)
        if not ok then
            warn("[AGONY HUB] Farm error:",err)
            stop(id,"Error - check console")
        end
        releaseAttack(id)
        cancelTween(id)
        releaseHover(id)
    end)
end
return Hub
