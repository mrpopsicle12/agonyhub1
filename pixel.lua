-- Roblox Studio | StarterPlayerScripts > LocalScript
-- Search for CUSTOM SCRIPT below. Original Anime Pixel recovery (BigFroot)
-- supplies local calculations only. AgonyUI handles all rendering.
local AgonyUI = (function()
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
for _, gui in ipairs(pg:GetChildren()) do
    if isOldStandalone(gui) then gui:Destroy() end
end
local screen, window
local C
local function percent(value,default,min,max)
    local n=tonumber(value)
    if not n or n~=n then n=default end
    return math.clamp(math.floor(n+0.5),min,max)
end
local uiScalePercent=percent(options.UIScale,100,50,100)
local uiTransparencyPercent=percent(options.UITransparency,0,0,80)
local surfaces=setmetatable({}, {__mode="k"})
local function surface(x)
    local base=x.BackgroundTransparency
    if base>=1 then return end
    surfaces[x]=base
    x.BackgroundTransparency=base+(1-base)*uiTransparencyPercent/100
end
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
if window and parent and x:IsA("GuiObject") and (parent==window or parent:IsDescendantOf(window)) and x.BackgroundTransparency<1 then
    local color=x.BackgroundColor3
    if color==C.bg or color==C.side or color==C.card or color==C.selected or color==C.deep then surface(x) end
end
return x
end
local function rounded(x, r)
ui("UICorner", x, {
CornerRadius = UDim.new(0, r or 8)
})
return x
end
C = {
    bg = Color3.fromRGB(15, 12, 17),
    side = Color3.fromRGB(25, 17, 23),
    card = Color3.fromRGB(34, 24, 31),
    selected = Color3.fromRGB(86, 25, 40),
    blue = Color3.fromRGB(255, 72, 91),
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
local imageRequests = setmetatable({}, {__mode="k"})
local ContentProvider = game:GetService("ContentProvider")
local function displayImage(image, fallback, uri, alternate, trustedLocal)
    if not uri then return end
    local request = (imageRequests[image] or 0) + 1
    imageRequests[image] = request
    local function valid()
        return alive and image.Parent and fallback.Parent and imageRequests[image] == request
    end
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
local function dispose(rootAlreadyDestroying)
    if not alive then return end
    alive = false
    for _, connection in ipairs(conns) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(conns)
    if not rootAlreadyDestroying then screen:Destroy() end
end
table.insert(conns, screen.Destroying:Connect(function() dispose(true) end))
table.insert(conns, screen.AncestryChanged:Connect(function()
    if screen.Parent ~= pg then dispose(false) end
end))
screen.Parent = pg
local BASE_W,BASE_H=790,520
window = rounded(ui("Frame", screen, {
Size = UDim2.fromOffset(BASE_W, BASE_H),
AnchorPoint = Vector2.new(0.5, 0.5),
Position = UDim2.fromScale(0.5, 0.5),
BackgroundColor3 = C.bg,
BorderSizePixel = 0,
Visible = false
}), 12)
surface(window)
local shellStroke = stroke(window, C.red, 0.28, 1.5)
local scale = ui("UIScale", window, {
Scale = 1
})
local function viewport()
    local v=screen.AbsoluteSize
    if v.X>0 and v.Y>0 then return v end
    local cam=workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(BASE_W+20,BASE_H+20)
end
local function clampWindow()
    local v=viewport()
    local margin=math.min(10,v.X/4,v.Y/4)
    local halfX,halfY=BASE_W*scale.Scale/2,BASE_H*scale.Scale/2
    local p=window.Position
    local x=p.X.Scale*v.X+p.X.Offset
    local y=p.Y.Scale*v.Y+p.Y.Offset
    x=math.clamp(x,math.min(v.X/2,halfX+margin),math.max(v.X/2,v.X-halfX-margin))
    y=math.clamp(y,math.min(v.Y/2,halfY+margin),math.max(v.Y/2,v.Y-halfY-margin))
    window.Position=UDim2.fromScale(x/v.X,y/v.Y)
end
local function resize()
    local v=viewport()
    local margin=math.min(10,v.X/4,v.Y/4)
    local fit=math.max(0.01,math.min((v.X-2*margin)/BASE_W,(v.Y-2*margin)/BASE_H,1))
    scale.Scale=fit*uiScalePercent/100
    clampWindow()
end
resize()
on(screen:GetPropertyChangedSignal("AbsoluteSize"),resize)
local side = rounded(ui("Frame", window, {
Size = UDim2.new(0, 188, 1, 0),
BackgroundColor3 = C.side,
BorderSizePixel = 0
}), 12)
gradient(side, Color3.fromRGB(39,21,29), C.deep, 90)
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
local gameNameLabel=label(side,"Detecting game...",UDim2.fromOffset(118,16),UDim2.fromOffset(63,36),10)
gameNameLabel.TextColor3=C.blue
gameNameLabel.TextTruncate=Enum.TextTruncate.AtEnd
local version=label(side,tostring(options.Version or ""),UDim2.fromOffset(118,13),UDim2.fromOffset(63,50),9)
version.TextColor3=C.muted
version.TextTruncate=Enum.TextTruncate.AtEnd
version.Visible=version.Text~=""
task.spawn(function()
    local detected
    if game.PlaceId>0 then
        local ok,info=pcall(function()
            return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId,Enum.InfoType.Asset)
        end)
        if ok and type(info)=="table" and type(info.Name)=="string" and info.Name:match("%S") then detected=info.Name end
    end
    if not detected then
        local fallback=game.Name
        if type(fallback)=="string" and fallback:match("%S") and fallback~="Game" and fallback~="Place" then
            detected=fallback
        else
            detected=game.PlaceId>0 and ("Place "..tostring(game.PlaceId)) or "Roblox"
        end
    end
    if alive and gameNameLabel.Parent then gameNameLabel.Text=detected end
end)
stroke(sideLogo, C.red, 0.2)
local navCaption = label(side, "  NAVIGATION", UDim2.fromOffset(164, 20), UDim2.fromOffset(12, 65), 10)
navCaption.TextColor3 = C.muted
local tabs, tabDecor = {}, {}
local names={}
local seen={}
for _,name in ipairs(options.Tabs or {"Home","Settings"}) do
    assert(type(name)=="string" and not seen[name],"Tab names must be unique strings")
    seen[name]=true
    if name~="Settings" then table.insert(names,name) end
end
table.insert(names,"Settings")
local desc = options.Descriptions or {}
do
local navTop,navBottom=92,66
local visibleHeight=BASE_H-navTop-navBottom
local regularCount=#names-1
local rowHeight=42
local canvasHeight=regularCount*rowHeight+math.max(0,regularCount-1)*2+8
local tabScroll=ui("ScrollingFrame",side,{
Name="AgonyTabScroll",Active=true,ScrollingEnabled=true,
Size=UDim2.new(1,-16,1,-navTop-navBottom),Position=UDim2.fromOffset(8,navTop),
BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=canvasHeight>visibleHeight and 3 or 0,
ScrollBarImageColor3=C.red,ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,canvasHeight)
})
ui("UIPadding",tabScroll,{PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)})
ui("UIListLayout",tabScroll,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,2),HorizontalAlignment=Enum.HorizontalAlignment.Center})
local settingsDock=ui("Frame",side,{
Name="SettingsDock",Size=UDim2.new(1,-16,0,52),Position=UDim2.new(0,8,1,-60),BackgroundTransparency=1
})
ui("Frame",settingsDock,{Size=UDim2.new(1,-10,0,1),Position=UDim2.fromOffset(5,0),BackgroundColor3=C.line,BorderSizePixel=0})
for i,name in ipairs(names) do
local pinned=name=="Settings"
local h=rowHeight
local b=button(pinned and settingsDock or tabScroll,"",UDim2.new(1,-10,0,h),pinned and UDim2.fromOffset(5,7) or nil)
b.LayoutOrder=i
local symbols={Home="⌂",Settings="⚙",Main="▦",Farm="◆",Egg="◇",Boss="✦",Trade="⇄",Event="★",Island="⌖"}
local index=label(b,symbols[name] or string.format("%02d",i),UDim2.new(0,34,1,0),UDim2.fromOffset(7,0),25)
index.TextXAlignment=Enum.TextXAlignment.Center
index.TextColor3=C.muted
local iconSize=math.min(30,h-6)
local tabIcon=addIcon(b,index,(options.TabIcons or {})[name],UDim2.fromOffset(iconSize,iconSize),UDim2.fromOffset(9+(30-iconSize)/2,(h-iconSize)/2),C.muted)
local text=label(b,name,UDim2.new(1,-65,1,0),UDim2.fromOffset(48,0),13)
text.TextTruncate=Enum.TextTruncate.AtEnd
local rail=rounded(ui("Frame",b,{Size=UDim2.new(0,3,1,-14),Position=UDim2.fromOffset(1,7),BackgroundColor3=C.red,BorderSizePixel=0,Visible=false}),2)
local arrow=label(b,">",UDim2.new(0,13,1,0),UDim2.new(1,-17,0,0),12)
arrow.TextColor3=C.muted
local outline=stroke(b,C.line,0.65)
tabs[name]=b
tabDecor[name]={rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon}
on(b.MouseEnter,function() if not rail.Visible then animate(b,{BackgroundColor3=C.selected:Lerp(C.card,0.55)}) end end)
on(b.MouseLeave,function() if not rail.Visible then animate(b,{BackgroundColor3=C.card}) end end)
end
end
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
    linkBox.TextEditable=true
    linkBox:CaptureFocus()
    linkBox.CursorPosition=#currentLink+1
    linkBox.SelectionStart=1
    linkHelp.Text="Copy the selected link, then open it in your browser or app."
end)
on(linkBox.FocusLost,function() linkBox.Text=currentLink;linkBox.TextEditable=false end)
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
    local glyph=embeddedBrandIcon(mark,name)
    local custom=(options.CommunityIcons or {})[name]
    if options.UseCustomCommunityIcons == true and imageURI(custom) then
        local image=ui("ImageLabel",mark,{Size=UDim2.new(1,-4,1,-4),Position=UDim2.fromOffset(2,2),BackgroundTransparency=1,Image="",ImageTransparency=1,ScaleType=Enum.ScaleType.Fit})
        local uri=imageURI(custom)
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
ui("UIPadding",p,{PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)})
ui("UIListLayout",p,{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder,HorizontalAlignment=Enum.HorizontalAlignment.Center})
local function updateCanvas()
    local total,count=8,0
    for _,child in ipairs(p:GetChildren()) do
        if child:IsA("GuiObject") and child.Visible then
            total=total+child.Size.Y.Offset
            count=count+1
        end
    end
    total=total+math.max(0,count-1)*8
    p.CanvasSize=UDim2.fromOffset(0,total)
    local available=p.AbsoluteSize.Y/math.max(scale.Scale,0.001)
    p.ScrollBarThickness=total>available+0.5 and 3 or 0
end
local function watchRow(child)
    if child:IsA("GuiObject") then
        on(child:GetPropertyChangedSignal("Size"),updateCanvas)
        on(child:GetPropertyChangedSignal("Visible"),updateCanvas)
    end
    updateCanvas()
end
on(p.ChildAdded,watchRow)
on(p.ChildRemoved,updateCanvas)
on(p:GetPropertyChangedSignal("AbsoluteSize"),updateCanvas)
on(scale:GetPropertyChangedSignal("Scale"),updateCanvas)
pages[name] = p
pageOrders[p] = 0
end
local function card(page, str)
local frame = rounded(ui("Frame", page, {
Size = UDim2.new(1, -12, 0, 49),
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
 t.TextWrapped = true
 t.TextSize = #str>25 and 11 or 13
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
    return set,function() return state end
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
do
    local sidebarScroll = side:FindFirstChild("AgonyTabScroll")
    if sidebarScroll and sidebarScroll:IsA("ScrollingFrame") then
        on(sidebarScroll:GetPropertyChangedSignal("CanvasPosition"), hideMenus)
    end
end
local function dropdown(anchor, options, fn, keepOpen)
local dynamic=type(options)=="function"
local entries=dynamic and {} or options
local h=math.min(#entries*34+8,130)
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
#entries * 34 + 8
)
}
), 8)
table.insert(menuFrames, m)
local optionButtons = {}
local function buildEntries(list)
for i, entry in ipairs(list) do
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
local function choose()
    if not alive then return end
    if not keepOpen then hideMenus() end
    fn(entry.value,entry.label)
end
if dynamic then b.Activated:Connect(choose) else on(b.Activated,choose) end
end
end
buildEntries(entries)
on(anchor.Activated, function()
local show = not m.Visible
hideMenus()
if not show then
return
end
if dynamic then
    for _,child in ipairs(m:GetChildren()) do
        if child:IsA("GuiButton") then child:Destroy() end
    end
    table.clear(optionButtons)
    entries=options()
    h=math.min(#entries*34+8,130)
    m.CanvasSize=UDim2.fromOffset(0,#entries*34+8)
    buildEntries(entries)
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
if (inputRef.UserInputType==Enum.UserInputType.Touch and input~=inputRef) or
(inputRef.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseMovement) then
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
if target==window then clampWindow() end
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
local function toggleWindow()
    window.Visible=not window.Visible
end
on(float.Activated,function()
    if not movedFloat() then toggleWindow() end
end)
on(close.Activated,function()
    window.Visible=false
end)
local fDown=false
on(UIS.InputBegan,function(input,processed)
    if input.UserInputType~=Enum.UserInputType.Keyboard or input.KeyCode~=Enum.KeyCode.F then return end
    if fDown then return end
    fDown=true
    if processed or UIS:GetFocusedTextBox() then return end
    toggleWindow()
end)
on(UIS.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.Keyboard and input.KeyCode==Enum.KeyCode.F then fDown=false end
end)
on(UIS.WindowFocusReleased,function() fDown=false end)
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
    end)
end
local logoPairs={}
local resolvedLogo=imageURI(options.Logo)
local brandIsLocal=false
local function registerLogo(image,fallback)
    table.insert(logoPairs,{image,fallback})
    if resolvedLogo then displayImage(image,fallback,resolvedLogo,nil,brandIsLocal) end
end
registerLogo(sideLogo,fallbackSide)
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
local Http=game:GetService("HttpService")
local registry,registryOrder={},{}
local activeConfig,configRevision
configRevision=0
local function configKey(tab,name)
    return tostring(tab):gsub("%%","%%25"):gsub("/","%%2F").."/"..tostring(name):gsub("%%","%%25"):gsub("/","%%2F")
end
local function validScalar(v)
    local t=type(v)
    return t=="boolean" or t=="string" or (t=="number" and v==v and math.abs(v)<math.huge)
end
local function registerConfig(tab,name,default,get,set,validate)
    local key=configKey(tab,name)
    if not registry[key] then table.insert(registryOrder,key) end
    local entry={default=default,get=get,set=set,validate=validate}
    registry[key]=entry
    if activeConfig and activeConfig[key]~=nil then
        local rev=configRevision
        task.defer(function()
            if alive and rev==configRevision and registry[key]==entry then
                local v=activeConfig[key]
                if v~=nil and entry.validate(v) then call(entry.set,v) end
            end
        end)
    end
end
function Hub:Toggle(tab, name, default, callback)
    local set,get=toggle(card(pageFor(tab),name),callback or function() end)
    if default==true then set(true) end
    registerConfig(tab,name,default==true,get,set,function(v) return type(v)=="boolean" end)
    return set,get
end
function Hub:Button(tab, name, text, callback)
    local b = rightButton(card(pageFor(tab), name), text or "RUN")
    on(b.Activated, function() call(callback) end)
    return b
end
function Hub:Dropdown(tab, name, values, default, callback)
    local dynamic=type(values)=="function"
    local function list()
        if dynamic then return values() end
        return values
    end
    local function entries()
        local rows={}
        for _,value in ipairs(list()) do
            table.insert(rows,{label=tostring(value),value=value})
        end
        return rows
    end
    local function allowed(v)
        for _,entry in ipairs(list()) do if entry==v then return true end end
        return false
    end
    local selected=default
    if selected==nil or not allowed(selected) then selected=list()[1] end
    local b=rightButton(card(pageFor(tab),name),selected==nil and "SELECT" or tostring(selected))
    local function get() return selected end
    local function set(value)
        if not allowed(value) then return end
        local changed=selected~=value
        selected=value
        b.Text=tostring(value)
        if changed then call(callback,value) end
    end
    dropdown(b,dynamic and entries or entries(),set)
    if validScalar(selected) then registerConfig(tab,name,selected,get,set,function(v) return validScalar(v) and allowed(v) end) end
    return get,set
end
function Hub:Textbox(tab, name, placeholder, default, callback)
    local box = rounded(ui("TextBox", card(pageFor(tab), name), {
        Size = UDim2.fromOffset(150, 30),
        Position = UDim2.new(1, -161, 0.5, -15),
        BackgroundColor3 = C.side, BorderSizePixel = 0,
        TextColor3 = C.white, PlaceholderText = placeholder or "Enter text",
        Text = default==nil and "" or tostring(default), ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 10
    }), 8)
    local function set(value)
        if type(value)~="string" then return end
        if box.Text~=value then box.Text=value;call(callback,value,false) end
    end
    on(box.FocusLost,function(enterPressed) call(callback,box.Text,enterPressed) end)
    registerConfig(tab,name,box.Text,function() return box.Text end,set,function(v) return type(v)=="string" end)
    return box
end
function Hub:Report(tab)
    local page = pageFor(tab)
    local box = rounded(ui("Frame",page,{
        Size=UDim2.new(1,-12,0,44), BackgroundColor3=C.card, BorderSizePixel=0
    }),8)
    stroke(box,C.line,0.32)
    local body = label(box,"",UDim2.new(1,-28,1,-20),UDim2.fromOffset(14,10),12)
    body.TextWrapped=true
    body.TextYAlignment=Enum.TextYAlignment.Top
    local function resize()
        local width=math.max(40,math.floor(box.AbsoluteSize.X/scale.Scale)-30)
        local bounds=game:GetService("TextService"):GetTextSize(body.Text,12,body.Font,Vector2.new(width,100000))
        box.Size=UDim2.new(1,-12,0,math.max(44,bounds.Y+26))
    end
    on(box:GetPropertyChangedSignal("AbsoluteSize"),resize)
    return function(value)
        if body.Text~=value then body.Text=value; resize() end
    end
end
function Hub:Label(tab, name, value)
    local t = status(pageFor(tab), name)
    t.Text = tostring(value or "")
    return t
end
function Hub:Section(tab, name, prefix)
    local f=ui("Frame",pageFor(tab),{Size=UDim2.new(1,-12,0,29),BackgroundTransparency=1})
    local t=label(f,(prefix==false and "" or "//  ")..name,UDim2.new(1,-12,1,0),UDim2.fromOffset(8,0),12)
    t.TextColor3=C.red
    return t
end
local sliderLocks=setmetatable({}, {__mode="k"})
local function sliderGesture(dx,dy,scrollDelta)
    local x,y=math.abs(dx),math.abs(dy)
    if math.abs(scrollDelta)>5 then return "scroll" end
    if x>=12 and x>=y*1.5 then return "drag" end
    if y>=10 and x<y*1.5 then return "scroll" end
    return nil
end
function Hub:Slider(tab,name,minValue,maxValue,default,callback,step,suffix)
    assert(type(minValue)=="number" and type(maxValue)=="number" and maxValue>minValue,"Invalid slider range")
    step=tonumber(step) or 1
    assert(step>0,"Invalid slider step")
    suffix=suffix or ""
    local row=rounded(ui("Frame",pageFor(tab),{Size=UDim2.new(1,-12,0,82),BackgroundColor3=C.card,BorderSizePixel=0}),10)
    stroke(row,C.line,0.25)
    local nameLabel=label(row,name,UDim2.new(1,-110,0,26),UDim2.fromOffset(15,9),14)
    nameLabel.TextTruncate=Enum.TextTruncate.AtEnd
    local valueLabel=label(row,"",UDim2.fromOffset(81,26),UDim2.new(1,-96,0,9),14)
    valueLabel.TextColor3=C.red
    valueLabel.TextXAlignment=Enum.TextXAlignment.Right
    local hit=ui("Frame",row,{Size=UDim2.new(1,-30,0,40),Position=UDim2.fromOffset(15,36),BackgroundTransparency=1,Active=false})
    local track=rounded(ui("Frame",hit,{Size=UDim2.new(1,-20,0,6),Position=UDim2.new(0,10,0.5,-3),BackgroundColor3=C.deep,BorderSizePixel=0,Active=false}),3)
    surfaces[track]=nil
    track.BackgroundTransparency=0
    local fill=rounded(ui("Frame",track,{Size=UDim2.fromScale(0,1),BackgroundColor3=C.red,BorderSizePixel=0,Active=false}),3)
    local knob=rounded(ui("Frame",hit,{Size=UDim2.fromOffset(20,20),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new(0,10,0.5,0),BackgroundColor3=C.white,BorderSizePixel=0,Active=false,ZIndex=3}),10)
    stroke(knob,C.red,0,2)
    local current
    local function set(value,silent)
        local n=tonumber(value)
        if not n or n~=n then return current end
        n=math.clamp(n,minValue,maxValue)
        if n~=maxValue then n=math.clamp(minValue+math.floor((n-minValue)/step+0.5)*step,minValue,maxValue) end
        local delta=(n-minValue)/(maxValue-minValue)
        fill.Size=UDim2.fromScale(delta,1)
        knob.Position=UDim2.new(delta,10-20*delta,0.5,0)
        valueLabel.Text=string.format("%g",n)..suffix
        local changed=current~=n
        current=n
        if changed and not silent then call(callback,n) end
        return current
    end
    local dragInput,width,wasScrolling,startX,startY,startCanvas,startValue
    local dragging=false
    local page=pageFor(tab)
    local function release()
        if not dragInput then return end
        if sliderLocks[page]==dragInput then
            sliderLocks[page]=nil
            if dragging then page.ScrollingEnabled=wasScrolling end
        end
        dragInput=nil
        dragging=false
    end
    local function beginDrag()
        if sliderLocks[page] and sliderLocks[page]~=dragInput then release();return false end
        sliderLocks[page]=dragInput
        wasScrolling=page.ScrollingEnabled
        dragging=true
        page.ScrollingEnabled=false
        return true
    end
    on(knob.InputBegan,function(input)
        local kind=input.UserInputType
        if dragInput or sliderLocks[page] or (kind~=Enum.UserInputType.MouseButton1 and kind~=Enum.UserInputType.Touch) then return end
        local center=knob.AbsolutePosition+knob.AbsoluteSize/2
        local radius=math.min(knob.AbsoluteSize.X,knob.AbsoluteSize.Y)/2
        local x,y=input.Position.X-center.X,input.Position.Y-center.Y
        if x*x+y*y>radius*radius then return end
        width=track.AbsoluteSize.X
        if width<=0 then return end
        dragInput=input
        startX,startY=input.Position.X,input.Position.Y
        startCanvas=page.CanvasPosition.Y
        startValue=current
        if kind==Enum.UserInputType.MouseButton1 then beginDrag() end
    end)
    on(UIS.InputChanged,function(input)
        if not dragInput then return end
        if dragInput.UserInputType==Enum.UserInputType.Touch then
            if input~=dragInput then return end
            if input.UserInputState==Enum.UserInputState.Cancel or input.UserInputState==Enum.UserInputState.End then release();return end
            local dx,dy=input.Position.X-startX,input.Position.Y-startY
            if not dragging then
                local gesture=sliderGesture(dx,dy,page.CanvasPosition.Y-startCanvas)
                if gesture=="scroll" then release();return end
                if gesture~="drag" or not beginDrag() then return end
            end
            set(startValue+dx/width*(maxValue-minValue))
        elseif input.UserInputType==Enum.UserInputType.MouseMovement and dragging then
            set(startValue+(input.Position.X-startX)/width*(maxValue-minValue))
        end
    end)
    on(UIS.InputEnded,function(input)
        if dragInput and (input==dragInput or (dragInput.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseButton1)) then release() end
    end)
    on(UIS.WindowFocusReleased,release)
    on(page:GetPropertyChangedSignal("Visible"),function() if not page.Visible then release() end end)
    on(window:GetPropertyChangedSignal("Visible"),function() if not window.Visible then release() end end)
    set(default or minValue,true)
    local function get() return current end
    registerConfig(tab,name,current,get,set,function(v) return type(v)=="number" and validScalar(v) end)
    return set,get
end
local setScaleSlider,setTransparencySlider
function Hub:SetUIScale(value)
    uiScalePercent=percent(value,uiScalePercent,50,100)
    if setScaleSlider then setScaleSlider(uiScalePercent,true) end
    resize()
    return uiScalePercent
end
function Hub:SetUITransparency(value)
    uiTransparencyPercent=percent(value,uiTransparencyPercent,0,80)
    for obj,base in pairs(surfaces) do
        if obj.Parent then obj.BackgroundTransparency=base+(1-base)*uiTransparencyPercent/100 end
    end
    if setTransparencySlider then setTransparencySlider(uiTransparencyPercent,true) end
    return uiTransparencyPercent
end
function Hub:GetUISettings()
    return {UIScale=uiScalePercent,UITransparency=uiTransparencyPercent,HideUsername=identityHidden}
end
function Hub:ApplyUISettings(values)
    if type(values)~="table" then return end
    if values.UIScale~=nil then self:SetUIScale(values.UIScale) end
    if values.UITransparency~=nil then self:SetUITransparency(values.UITransparency) end
    if type(values.HideUsername)=="boolean" then self:SetPrivacy(values.HideUsername) end
end
Hub:Section("Settings","APPEARANCE",false)
setScaleSlider=Hub:Slider("Settings","UI Scale",50,100,uiScalePercent,function(n) Hub:SetUIScale(n) end,1,"%")
setTransparencySlider=Hub:Slider("Settings","UI Transparency",0,80,uiTransparencyPercent,function(n) Hub:SetUITransparency(n) end,1,"%")
Hub:Button("Settings","Reset Appearance","RESET",function()
    Hub:SetUIScale(100)
    Hub:SetUITransparency(0)
end)
local configNamespace=tostring(options.ConfigNamespace or (game.GameId~=0 and game.GameId or game.PlaceId))
local configPath="agonyUI_"..configNamespace:gsub("[^%w_%-]","_")..".json"
local storage=options.ConfigStorage
local readConfig=type(storage)=="table" and storage.Read or (type(readfile)=="function" and readfile or nil)
local writeConfig=type(storage)=="table" and storage.Write or (type(writefile)=="function" and writefile or nil)
local persistent=type(readConfig)=="function" and type(writeConfig)=="function"
local initialReadError=false
local maxConfigBytes=1024*1024
local function decode(raw)
    if type(raw)~="string" or #raw==0 or #raw>maxConfigBytes then return nil end
    local ok,v=pcall(function() return Http:JSONDecode(raw) end)
    if ok and type(v)=="table" then return v end
end
local function normalizeName(name)
    if type(name)~="string" then return nil end
    name=name:match("^%s*(.-)%s*$")
    if #name<1 or #name>40 or not name:match("^[%w][%w _%-]*$") then return nil end
    return name
end
local function normalizeConfig(data)
    if type(data)~="table" then return nil end
    local source=data.controls or data.values
    if source==nil then source=data end
    if type(source)~="table" then return nil end
    local values={}
    local count=0
    for key,value in pairs(source) do
        if type(key)=="string" and validScalar(value) then
            values[key]=value
            count=count+1
        end
    end
    local appearance=type(data.ui)=="table" and data.ui or data
    if validScalar(appearance.UIScale) then values[configKey("Settings","UI Scale")]=appearance.UIScale;count=count+1 end
    if validScalar(appearance.UITransparency) then values[configKey("Settings","UI Transparency")]=appearance.UITransparency;count=count+1 end
    if type(appearance.HideUsername)=="boolean" then values[configKey("Settings","HideUsername")]=appearance.HideUsername;count=count+1 end
    if count==0 then return nil end
    return values
end
registerConfig("Settings","HideUsername",options.HideUsername~=false,function() return identityHidden end,function(v) Hub:SetPrivacy(v) end,function(v) return type(v)=="boolean" end)
local store={version=1,autoLoad=false,last="",files={}}
if persistent then
    local exists=true
    local confirmedExists=false
    if type(storage)~="table" and type(isfile)=="function" then
        local ok,result=pcall(isfile,configPath)
        if ok then exists=result;confirmedExists=result==true end
    end
    if exists then
        local ok,raw=pcall(readConfig,configPath)
        local decoded=ok and decode(raw)
        if decoded and type(decoded.files)=="table" then
            store.autoLoad=decoded.autoLoad==true
            store.last=normalizeName(decoded.last) or ""
            for name,data in pairs(decoded.files) do
                local safe=normalizeName(name)
                local normalized=normalizeConfig(data)
                if safe and normalized then store.files[safe]={controls=normalized} end
            end
            if not store.files[store.last] then store.last="" end
        elseif confirmedExists or (ok and raw~=nil and raw~="") then initialReadError=true end
    end
end
local selectedFile=store.last
local autoSet,filenameBox,fileButton
local updatingAuto=false
local toast,toastRevision
toastRevision=0
local function report(message,bad)
    if toast and window.Visible then
        toastRevision=toastRevision+1
        local rev=toastRevision
        toast.Text=message
        toast.TextColor3=bad and C.amber or C.green
        toast.Visible=true
        task.delay(3,function()
            if alive and rev==toastRevision then toast.Visible=false end
        end)
    end
end
local function flushStore()
    if not persistent then return true,"Session only" end
    if initialReadError then return false,"Existing config data is unreadable" end
    local ok,raw=pcall(function() return Http:JSONEncode(store) end)
    if not ok or #raw>maxConfigBytes then return false,"Config storage limit reached" end
    local saved,result=pcall(writeConfig,configPath,raw)
    if not saved or result==false then return false,"Could not write config file" end
    return true,"Saved to device"
end
function Hub:GetConfig()
    local values={}
    for key,entry in pairs(registry) do
        local ok,v=pcall(entry.get)
        if ok and validScalar(v) then values[key]=v end
    end
    return {version=1,controls=values}
end
function Hub:ApplyConfig(data)
    local values=normalizeConfig(data)
    if not values then return false,"Invalid config data" end
    local applied,skipped=0,0
    configRevision=configRevision+1
    activeConfig=values
    for _,key in ipairs(registryOrder) do
        local entry=registry[key]
        local value=values[key]
        if value~=nil then
            if entry.validate(value) then
                local ok=pcall(entry.set,value)
                if ok then applied=applied+1 else skipped=skipped+1 end
            else skipped=skipped+1 end
        end
    end
    return true,string.format("Applied %d settings%s",applied,skipped>0 and ("; skipped "..skipped) or "")
end
local function selectFile(name)
    selectedFile=name
    if fileButton then fileButton.Text=name~="" and (name.."  >") or "SELECT  >" end
    if filenameBox then filenameBox.Text=name end
end
function Hub:SaveConfig(name)
    name=normalizeName(name)
    if not name then return false,"Use 1-40 letters, numbers, spaces, _ or -" end
    local previous,oldLast=store.files[name],store.last
    store.files[name]=self:GetConfig()
    store.last=name
    local ok,message=flushStore()
    if not ok then store.files[name]=previous;store.last=oldLast;return false,message end
    selectFile(name)
    return true,"Saved: "..name..(persistent and "" or " (session only)")
end
function Hub:LoadConfig(name)
    if not name or not store.files[name] then return false,"Select a saved file first" end
    local ok,message=self:ApplyConfig(store.files[name])
    if not ok then return false,message end
    local oldLast=store.last
    store.last=name
    local saved,why=flushStore()
    if not saved then store.last=oldLast end
    selectFile(name)
    return true,"Loaded: "..name..(saved and "" or (" ("..why..")"))
end
function Hub:ResetConfig()
    configRevision=configRevision+1
    activeConfig=nil
    for _,key in ipairs(registryOrder) do
        local entry=registry[key]
        if entry.default~=nil then call(entry.set,entry.default) end
    end
    local oldAuto=store.autoLoad
    store.autoLoad=false
    local ok,message=flushStore()
    if not ok then store.autoLoad=oldAuto end
    if autoSet then updatingAuto=true;autoSet(store.autoLoad);updatingAuto=false end
    return ok,ok and "Defaults restored; saved files kept" or ("Defaults restored; "..message)
end
function Hub:ExportConfig()
    local ok,raw=pcall(function() return Http:JSONEncode(self:GetConfig()) end)
    if ok and #raw<=maxConfigBytes then return raw end
    return nil
end
function Hub:ImportConfig(raw)
    local data=decode(raw)
    if not data then return false,"Invalid JSON config" end
    return self:ApplyConfig(data)
end
local configPage=pageFor("Settings")
local function hint(text)
    local row=ui("Frame",configPage,{Size=UDim2.new(1,-12,0,32),BackgroundTransparency=1})
    local t=label(row,text,UDim2.new(1,-20,1,0),UDim2.fromOffset(10,0),11)
    t.TextColor3=C.muted
    t.TextWrapped=true
    t.Font=Enum.Font.Gotham
    return t
end
Hub:Section("Settings","CONFIG",false)
autoSet=toggle(card(configPage,"Auto Load"),function(value)
    if updatingAuto then return end
    local old=store.autoLoad
    store.autoLoad=value
    local ok,message=flushStore()
    if not ok then
        store.autoLoad=old
        report(message,true)
        task.defer(function() if alive then updatingAuto=true;autoSet(old);updatingAuto=false end end)
        return
    end
    report(value and (store.last~="" and "Auto Load enabled: "..store.last or "Save a config to enable loading on next launch") or "Auto Load disabled",false)
end)
Hub:Button("Settings","Reset Config","RESET",function()
    local ok,message=Hub:ResetConfig()
    report(message,not ok)
end)
hint("Enter a file name to save your current settings.")
filenameBox=rounded(ui("TextBox",card(configPage,"Name File"),{
    Size=UDim2.fromOffset(150,30),Position=UDim2.new(1,-161,0.5,-15),
    BackgroundColor3=C.side,BorderSizePixel=0,TextColor3=C.white,PlaceholderText="e.g. My Config",
    Text=selectedFile,ClearTextOnFocus=false,Font=Enum.Font.Gotham,TextSize=11
}),8)
fileButton=rightButton(card(configPage,"Files"),selectedFile~="" and (selectedFile.."  >") or "SELECT  >")
fileButton.TextTruncate=Enum.TextTruncate.AtEnd
dropdown(fileButton,function()
    local names={}
    for name in pairs(store.files) do table.insert(names,name) end
    table.sort(names,function(a,b) return a:lower()<b:lower() end)
    local entries={}
    for _,name in ipairs(names) do table.insert(entries,{label=name,value=name}) end
    if #entries==0 then table.insert(entries,{label="No saved files",value=""}) end
    return entries
end,function(name) if name~="" then selectFile(name);report("Selected: "..name,false) else report("No saved files",false) end end)
Hub:Button("Settings","Save","SAVE",function()
    local ok,message=Hub:SaveConfig(filenameBox.Text)
    report(message,not ok)
end)
Hub:Button("Settings","Load Selected File","LOAD",function()
    local ok,message=Hub:LoadConfig(selectedFile)
    report(message,not ok)
end)
hint("Copy your current config, or paste a shared config below and press APPLY.")
local configText
Hub:Button("Settings","Copy Config","COPY",function()
    local raw=Hub:ExportConfig()
    if not raw then report("Could not export config",true);return end
    if type(setclipboard)=="function" then
        local ok,result=pcall(setclipboard,raw)
        if ok and result~=false then report("Config copied",false);return end
    end
    configText.Text=raw
    configText:CaptureFocus()
    configText.CursorPosition=#raw+1
    configText.SelectionStart=1
    report("Select and copy the config text",false)
end)
local pasteRow=rounded(ui("Frame",configPage,{
    Size=UDim2.new(1,-12,0,56),BackgroundColor3=C.card,BorderSizePixel=0
}),8)
stroke(pasteRow,C.line,0.32)
configText=rounded(ui("TextBox",pasteRow,{
    Size=UDim2.new(1,-124,1,-16),Position=UDim2.fromOffset(10,8),
    BackgroundColor3=C.deep,BorderSizePixel=0,TextColor3=C.white,
    PlaceholderColor3=C.muted,Font=Enum.Font.GothamMedium,TextSize=13,
    Text="",PlaceholderText="Paste here",ClearTextOnFocus=false,MultiLine=false,
    TextWrapped=false,TextXAlignment=Enum.TextXAlignment.Center,
    TextYAlignment=Enum.TextYAlignment.Center,ClipsDescendants=true
}),7)
stroke(configText,C.red,0.55)
on(configText:GetPropertyChangedSignal("Text"),function()
    configText.TextXAlignment=configText.Text=="" and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
end)
local applyConfigButton=button(pasteRow,"APPLY",UDim2.fromOffset(94,40),UDim2.new(1,-104,0,8))
applyConfigButton.BackgroundColor3=C.selected
stroke(applyConfigButton,C.red,0.45)
on(applyConfigButton.Activated,function()
    local raw=configText.Text
    if not raw:match("%S") then report("Paste a config first",true);return end
    configText:ReleaseFocus()
    local ok,message=Hub:ImportConfig(raw)
    if ok then configText.Text="" end
    report(message,not ok)
end)
toast=rounded(ui("TextLabel",window,{
    Size=UDim2.fromOffset(390,36),AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-18,1,-12),
    BackgroundColor3=C.deep,BorderSizePixel=0,TextColor3=C.green,TextSize=12,
    Font=Enum.Font.GothamMedium,TextWrapped=true,Text="",Visible=false,ZIndex=70,Active=false
}),8)
surfaces[toast]=nil
toast.BackgroundTransparency=0
stroke(toast,C.red,0.45)
on(window:GetPropertyChangedSignal("Visible"),function() if not window.Visible then toast.Visible=false end end)
if initialReadError then report("Existing config data is unreadable; use Copy Config to back up",true) end
if store.autoLoad then
    updatingAuto=true;autoSet(true);updatingAuto=false
    local startupName=store.last
    task.defer(function()
        if alive and store.autoLoad and store.files[startupName] then
            local ok,message=Hub:LoadConfig(startupName)
            report(message,not ok)
        end
    end)
end
function Hub:ShowTab(name) showPage(name) end
function Hub:SetVisible(value)
    if not alive then return end
    if float.Visible then window.Visible = value == true end
end
on(UIS.InputBegan,function(input,processed)
    if processed or UIS:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.RightShift then window.Visible=not window.Visible
    elseif input.KeyCode==Enum.KeyCode.F6 and Hub.SetPaused then Hub:SetPaused(not Hub.Paused) end
end)
function Hub:Destroy()
    dispose(false)
end
function Hub:Dashboard(tab)
    local page=pageFor(tab)
    if self.HomeBuilt then return end
    self.HomeBuilt=true
    local hero=rounded(ui("Frame",page,{Size=UDim2.new(1,-12,0,100),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0}),12)
    surface(hero)
    gradient(hero,Color3.fromRGB(28,11,19),Color3.fromRGB(67,12,24),12)
    local heroEdge=stroke(hero,C.red,0.25)
    local art=ui("Frame",hero,{Size=UDim2.new(0.37,0,1,0),Position=UDim2.fromScale(0.63,0),BackgroundTransparency=1,ClipsDescendants=true})
    for i=1,3 do
        local ring=rounded(ui("Frame",art,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.53,0.5),Size=UDim2.fromOffset(64+i*22,64+i*22),BackgroundTransparency=1,BorderSizePixel=0}),100)
        stroke(ring,C.red,0.66+i*0.08,1)
    end
    for i=1,3 do
        ui("Frame",art,{Size=UDim2.new(0,14,1,-12),Position=UDim2.new(0.12+i*0.22,0,0,6),BackgroundColor3=C.red,BackgroundTransparency=0.94,BorderSizePixel=0})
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
    local performanceRow=ui("Frame",page,{Size=UDim2.new(1,-12,0,23),BackgroundTransparency=1})
    local performance=label(performanceRow,"PERFORMANCE",UDim2.new(1,-12,1,0),UDim2.fromOffset(8,0),11)
    performance.TextColor3=C.red
    local metrics=ui("Frame",page,{Size=UDim2.new(1,-12,0,106),BackgroundTransparency=1})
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
    local homeCards=ui("Frame",page,{Size=UDim2.new(1,-12,0,166),BackgroundTransparency=1})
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
float.Visible=true
window.Visible=options.OpenOnLoad==true
return Hub
end
return Library
end)()
local Hub = AgonyUI.Create({
    Version = "",
    Developer = "mrpopsicle12",
    HideUsername = true,
    UIScale = 100,
    UITransparency = 0,
    DiscordURL = "https://discord.gg/PNrfkj73eT",
    TikTokURL = "https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
    Tabs = {"Home","Main","Play","Bosses","Summon","Heroes","Gear","Pets","Guild","Rewards","Extras","Overview","Battles","Inventory","Community","Market","History","Settings"},
    Descriptions = {Settings = "Preferences"},
    OpenOnLoad = true,
    Logo = "",
    LogoURL = "https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",
    UseCustomCommunityIcons = false,
    CommunityIcons = { -- Optional custom Texture IDs; only used when the setting above is true.
        Discord = "rbxassetid://118812867465194",
        TikTok = "rbxassetid://109900625431595",
    },
    TabIcons = {
        Home = "rbxassetid://10723407389",
        Main = "rbxassetid://10723424838",
        Play = "rbxassetid://10734923549",
        Bosses = "rbxassetid://10734962068",
        Summon = "rbxassetid://10734966248",
        Heroes = "rbxassetid://10709818626",
        Gear = "rbxassetid://10734951847",
        Pets = "rbxassetid://10723345518",
        Guild = "rbxassetid://10747373426",
        Rewards = "rbxassetid://10723396402",
        Extras = "rbxassetid://10734963400",
        Overview = "rbxassetid://10709773755",
        Battles = "rbxassetid://10734975692",
        Inventory = "rbxassetid://10709769841",
        Community = "rbxassetid://10734888000",
        Market = "rbxassetid://10734952479",
        History = "rbxassetid://10723407335",
        Settings = "rbxassetid://10734950309",
    },
})
Hub:Home("Home")

local Data = {}

local function asTable(value)
    if type(value) == "table" then return value end
    return {}
end

local function copy(source)
    local result = {}
    for key, value in pairs(asTable(source)) do result[key] = value end
    return result
end

local function count(values)
    local total = 0
    for _ in pairs(asTable(values)) do total = total + 1 end
    return total
end

local function indexOf(items, target)
    for index, value in ipairs(items) do
        if value == target then return index end
    end
end

-- Adapter for callbacks supplied by the caller. Only the first value is used.
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
    return nil
end

-- Text and numbers

-- [66] Column 53506. Title case keeps apostrophes and digits inside a word.
function Data.title(text)
    return (tostring(text or ""):lower():gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

-- [12810] Column 140871. Format the floor of a number with thousands separators.
function Data.commas(value)
    local text = tostring(math.floor(tonumber(value) or 0))
    local sign, digits = text:match("^(%-?)(%d+)$")
    if not digits then return text end
    return sign .. digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

-- [47] Column 182475. M:SS below one hour, then H:MM:SS.
function Data.duration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local minutes = math.floor(seconds / 60)
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), minutes % 60, seconds % 60)
    end
    return ("%d:%02d"):format(minutes, seconds % 60)
end

-- [16] Column 96420. Pass the suffix table explicitly. No scale names are inferred here.
function Data.short(value, suffixes)
    suffixes = suffixes or {""}
    value = tonumber(value) or 0
    local index = 1
    while math.abs(value) >= 1000 and index < #suffixes do
        value, index = value / 1000, index + 1
    end
    if index == 1 then return tostring(math.floor(value)) end
    local text = ("%.2f"):format(value):gsub("%.?0+$", "")
    return text .. suffixes[index]
end

-- [53] Column 181122. The original accepts unknown units as a multiplier of one.
function Data.amount(value, units)
    units = units or {}
    if type(value) == "number" then return value end
    local text = tostring(value or ""):lower():gsub("[%s,%$]", "")
    local digits, unit = text:match("^(%-?%d*%.?%d+)(%a*)$")
    if not digits then return 0 end
    return (tonumber(digits) or 0) * (units[unit] or 1)
end

-- [108] Column 16911.
function Data.spareGems(profile, keep, units)
    return math.max((tonumber(profile.gems) or 0) - Data.amount(keep or "", units), 0)
end

-- [22] Column 53286.
function Data.reason(result)
    local message = asTable(result).msg
    if type(message) ~= "string" or message == "" then return "refused" end
    return message:sub(1, 60):lower()
end

-- [46] Column 140637.
function Data.selection(flags, key)
    local result
    for name, checked in pairs(asTable(flags[key])) do
        if checked == true then
            result = result or {}
            result[name] = true
        end
    end
    return result
end

-- [14895] Column 22.
function Data.nestedEmpty(values)
    for _, value in pairs(asTable(values)) do
        if type(value) == "table" and next(value) ~= nil then return false end
    end
    return true
end

-- [6561] Column 75643.
function Data.skillPath(choices)
    local ordered, added = {}, {}
    for _, label in ipairs(asTable(choices)) do
        local id = tonumber((tostring(label):match("(%d+)")))
        if id and id >= 1 and id <= 3 and not added[id] then
            ordered[#ordered + 1], added[id] = id, true
        end
    end
    for id = 1, 3 do
        if not added[id] then ordered[#ordered + 1] = id end
    end
    return ordered
end

-- [8260] Column 13876.
function Data.modeOrder(choices, kinds, defaults)
    local ordered, added = {}, {}
    for _, label in ipairs(asTable(choices)) do
        if kinds[label] and not added[label] then
            ordered[#ordered + 1], added[label] = label, true
        end
    end
    for _, label in ipairs(defaults) do
        if not added[label] then ordered[#ordered + 1] = label end
    end
    return ordered
end

-- Fighters and teams

-- [126] Column 27126.
function Data.team(profile)
    return asTable(profile.team)
end

-- [91] Column 62564.
function Data.fighterName(id, chars)
    local fighter = chars[id]
    return fighter and Data.title(fighter.name or id) or tostring(id)
end

-- [1379] Column 115536.
function Data.role(id, chars, classRole)
    local fighter = chars[id]
    if not fighter then return "balanced" end
    return fighter.role or classRole[fighter.class or "ranged"] or "balanced"
end

-- [9679] Column 11267. Sorts in place, just like the recovered comparison.
function Data.arrange(team, chars, classRole, roleOrder)
    table.sort(team, function(a, b)
        local left = roleOrder[Data.role(a, chars, classRole)] or 3
        local right = roleOrder[Data.role(b, chars, classRole)] or 3
        if left ~= right then return left < right end
        return a < b
    end)
    return team
end

-- [8672] Column 37270.
function Data.rarity(id, defs, labels)
    if call(defs.IsSecret, id) == true then return "Secret", 5 end
    local fighter = defs.Chars[id]
    local rank = fighter and tonumber(fighter.rarity) or 1
    return labels[rank] or "?", rank
end

-- [1124] Column 171477.
function Data.parseTeam(profile, text)
    local result = {}
    for id in tostring(text or ""):gmatch("[^,%s]+") do
        if profile.owned[id] == nil then return nil end
        result[#result + 1] = id
    end
    if #result > 0 then return result end
    return nil
end

-- [15987] Column 136803. String portion only. The original also updated two UI state fields.
function Data.teamText(team)
    return team and table.concat(team, ",") or ""
end

-- [11993] Column 97659. Negative remaining experience is preserved.
function Data.bondRemaining(profile, id, bond)
    local maximum = tonumber(bond.Need[bond.Max]) or 1500
    local current = tonumber(call(bond.Xp, profile, id)) or 0
    return maximum - current, maximum
end

-- [6932] Column 137289. The referenced Meta functions are external. No damage formula is assumed.
function Data.power(profile, id, meta)
    return tonumber(call(function()
        return meta.Power(meta.FighterStats(profile, id))
    end)) or 0
end

-- [8654] Column 182701.
function Data.teamScore(profile, team, meta)
    local preview = copy(profile)
    preview.team = team
    return tonumber(call(meta.TeamPower, preview)) or 0
end

-- [9574] Column 156047. Pass a caller-owned cache for repeated calculations.
function Data.potential(profile, id, maxLevel, power, cache)
    local key = id .. ":" .. tostring(profile.owned[id])
    if cache and cache[key] then return cache[key] end
    local preview = copy(profile)
    preview.lv, preview.evo, preview.equip = copy(profile.lv), copy(profile.evo), copy(profile.equip)
    preview.lv[id] = tonumber(maxLevel) or 80
    preview.evo[id], preview.equip[id] = true, nil
    local score = power(preview, id)
    if cache and score > 0 then cache[key] = score end
    return score
end

local function firstIds(ranked, limit)
    local ids = {}
    for i = 1, math.min(#ranked, limit) do ids[i] = ranked[i][1] end
    return ids
end

-- [14221] Column 6526.
function Data.prospects(profile, defs, potential, limit)
    local ranked = {}
    for id in pairs(profile.owned) do
        if defs.Chars[id] then ranked[#ranked + 1] = {id, potential(profile, id)} end
    end
    table.sort(ranked, function(a, b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[1] < b[1]
    end)
    return firstIds(ranked, limit or tonumber(defs.TeamSize) or 4)
end

-- [11656] Column 58594.
function Data.fighterList(profile, filter, chars, prospects)
    if filter == "Best Potential" then return prospects(profile, 8) end
    local ids, seen = {}, {}
    for _, id in ipairs(Data.team(profile)) do
        if type(id) == "string" and profile.owned[id] ~= nil and not seen[id] then
            ids[#ids + 1], seen[id] = id, true
        end
    end
    if filter == "All Owned" then
        local extras = {}
        for id in pairs(profile.owned) do
            if not seen[id] and chars[id] then extras[#extras + 1] = id end
        end
        table.sort(extras)
        for _, id in ipairs(extras) do ids[#ids + 1] = id end
    end
    return ids
end

-- [8860] Column 9231.
function Data.elementTeam(profile, boss, elementRush, elements, tavern, power)
    local ranked = {}
    for id in pairs(profile.owned) do
        if call(elementRush.Allowed, boss, id, elements) and not call(tavern.IsAway, profile, id) then
            ranked[#ranked + 1] = {id, power(profile, id)}
        end
    end
    table.sort(ranked, function(a, b) return a[2] > b[2] end)
    return firstIds(ranked, elementRush.TeamSize)
end

-- [11824] Column 107874.
function Data.baseProfile(profile, ignoreGear)
    if ignoreGear ~= true then return profile end
    local preview = copy(profile)
    preview.equip = {}
    return preview
end

-- [4834] Column 27241. Pure preview of the two-pass comparison. No team is changed in the game.
function Data.bestTeam(profile, rules)
    local base = Data.baseProfile(profile, rules.ignoreGear)
    local ranked, selected = {}, {}
    for id in pairs(base.owned) do
        if rules.chars[id] and not call(rules.isAway, base, id) then
            ranked[#ranked + 1] = {id, rules.power(base, id)}
        end
    end
    table.sort(ranked, function(a, b) return a[2] > b[2] end)
    if #ranked == 0 then return nil, 0 end
    local team = firstIds(ranked, tonumber(rules.teamSize) or 4)
    for _, id in ipairs(team) do selected[id] = true end
    local best = rules.score(base, team)
    for _ = 1, 2 do
        local improved = false
        for slot = 1, #team do
            for index = 1, math.min(#ranked, 12) do
                local id = ranked[index][1]
                if not selected[id] then
                    local trial = copy(team)
                    trial[slot] = id
                    local score = rules.score(base, trial)
                    if score > best * 1.001 then
                        selected[team[slot]], selected[id] = nil, true
                        team, best, improved = trial, score, true
                    end
                end
            end
        end
        if not improved then break end
    end
    return rules.arrange(team), best
end

-- [14549] Column 157447. Compact roster signature. Pass nil for an unused bond count.
function Data.rosterSignature(profile, bondCount)
    local owned, levels, equipped = 0, 0, 0
    for id in pairs(profile.owned) do
        owned = owned + 1
        levels = levels + (tonumber(asTable(profile.lv)[id]) or 1)
    end
    for _, slots in pairs(asTable(profile.equip)) do
        for _, item in pairs(slots) do
            if item ~= "" then equipped = equipped + 1 end
        end
    end
    return ("%d:%d:%d:%d:%d:%s"):format(owned, levels, count(profile.evo), equipped,
        bondCount or -1, Data.teamText(Data.team(profile)))
end

-- Equipment, pets and tavern

-- [3712] Column 11025.
function Data.worn(profile)
    local owners = {}
    for id, slots in pairs(asTable(profile.equip)) do
        for _, item in pairs(slots) do
            if type(item) == "string" and item ~= "" then owners[item] = id end
        end
    end
    return owners
end

-- [10162] Column 14788.
function Data.gearCount(profile)
    return count(profile.gear)
end

-- [7529] Column 104794.
function Data.gearScore(profile, id, first, second, power)
    local preview = copy(profile)
    preview.equip = copy(profile.equip)
    preview.equip[id] = {first or "", second or ""}
    return power(preview, id)
end

-- [436] Column 43055. Select two differently named pieces on a copy of the profile.
function Data.bestGear(profile, id, worn, score, gearName)
    local slots = asTable(profile.equip)[id] or {}
    local team, candidates = {}, {}
    for _, member in ipairs(Data.team(profile)) do team[member] = true end
    for item in pairs(profile.gear) do
        local owner = worn[item]
        if owner == nil or owner == id or not team[owner] then
            candidates[#candidates + 1] = item
        end
    end
    if #candidates == 0 then return nil end
    local current = score(profile, id, slots[1] or "", slots[2] or "")
    local best, first, second = score(profile, id, "", ""), nil, nil
    for _, item in ipairs(candidates) do
        local value = score(profile, id, item, "")
        if value > best then best, first = value, item end
    end
    if not first then return nil end
    local name = call(gearName, profile.gear[first])
    for _, item in ipairs(candidates) do
        if item ~= first and call(gearName, profile.gear[item]) ~= name then
            local value = score(profile, id, first, item)
            if value > best then best, second = value, item end
        end
    end
    if best <= current * 1.001 then return nil end
    return first, second or ""
end

-- [2012] Column 9080.
function Data.crestRarity(id, crests)
    local crest = id and crests.Defs[id]
    return crest and tonumber(crest.r) or 0
end

-- [10719] Column 137486.
function Data.gradeIndex(item, gradeOf, grades)
    local grade = call(gradeOf, item)
    local id = type(grade) == "table" and grade.id or nil
    return indexOf(grades, tostring(id)) or #grades
end

-- [5486] Column 110235. The extra 500 depends on the presence of sh, even if it is false.
function Data.petScore(pet, pets)
    local def = call(pets.Def, pet.k)
    local rarity = def and tonumber(def.rarity) or 0
    local quality = tonumber(call(pets.Quality, pet.k, pet.s)) or 0
    return rarity * 1000000 + (tonumber(pet.st) or 0) * 1000 + (pet.sh ~= nil and 500 or 0) + quality
end

-- [10096] Column 24789.
function Data.tavernCandidates(profile, prospects, chars, isAway, at)
    local skip, ranked = {}, {}
    for _, id in ipairs(Data.team(profile)) do skip[id] = true end
    for _, id in ipairs(prospects) do skip[id] = true end
    for id, stars in pairs(profile.owned) do
        local def = chars[id]
        if def and not skip[id] and not call(isAway, profile, id, at) then
            ranked[#ranked + 1] = {id, tonumber(def.rarity) or 1, tonumber(stars) or 0}
        end
    end
    table.sort(ranked, function(a, b)
        if a[2] ~= b[2] then return a[2] < b[2] end
        if a[3] ~= b[3] then return a[3] > b[3] end
        return a[1] < b[1]
    end)
    return firstIds(ranked, #ranked)
end

-- [3599] Column 144207.
function Data.tavernParty(profile, job, pool, tavern)
    local picked, taken = {}, {}
    for _, requirement in ipairs(asTable(job.reqs)) do
        local matches, need = 0, tonumber(requirement.n) or 1
        for _, id in ipairs(picked) do
            if call(tavern.Fits, requirement, id) then matches = matches + 1 end
        end
        for _, id in ipairs(pool) do
            if matches >= need or #picked >= job.size then break end
            if not taken[id] and call(tavern.Fits, requirement, id) then
                picked[#picked + 1], taken[id] = id, true
                matches = matches + 1
            end
        end
        if matches < need then return nil end
    end
    for _, id in ipairs(pool) do
        if #picked >= job.size then break end
        if not taken[id] then picked[#picked + 1], taken[id] = id, true end
    end
    if #picked == 0 then return nil end
    local status = call(tavern.Met, profile, job, picked)
    if type(status) == "table" and status.all then return picked end
    return nil
end

-- Battle state. All updates below affect only the supplied local tables.

-- [20] Column 105988. Branch order matters if a snapshot contains more than one mode.
function Data.battleMode(state)
    if state.dg then return "dungeon", state.dg end
    if state.erush then return "erush", state.erush end
    if state.raid then return "raid", state.raid end
    if state.rush then return "rush", state.rush end
    if state.story then return "story", state.story end
    if state.gboss then
        local boss = asTable(state.gboss)
        if boss.world == true then return "wboss", boss end
        if boss.dummy == true then return "dummy", boss end
        return "gboss", boss
    end
    if state.arena then return "arena", state.arena end
    if state.duel then return "duel", state.duel end
    return "waves", nil
end

-- [99] Column 49268.
function Data.setMode(state, mode, details, now)
    if state.Now ~= mode then
        state.Now, state.Since, state.Result = mode, now or os.clock(), nil
    end
    state.Info = details
end

-- [1954] Column 67670.
function Data.stageLabel(stage, difficulty, story)
    local size = story.PerChapter
    local def = story.Diffs[difficulty]
    local label = def and Data.title(def.name) or "?"
    return ("%d-%d %s"):format(math.floor((stage - 1) / size) + 1, (stage - 1) % size + 1, label)
end

-- [15759] Column 61926.
function Data.recordStory(stats, event)
    local key = tostring(event.diff) .. ":" .. tostring(event.stage)
    stats.Last = {Stage = event.stage, Diff = event.diff, Win = event.win == true, Stars = event.stars}
    if event.win == true then
        stats.Wins = stats.Wins + 1
        stats.Streak[key] = nil
    else
        stats.Losses = stats.Losses + 1
        stats.Streak[key] = (stats.Streak[key] or 0) + 1
    end
end

-- [122] Column 73391.
function Data.recordWave(stats, event)
    if event.story then return end
    stats.Cleared = stats.Cleared + 1
    stats.Gems = stats.Gems + (tonumber(event.gems) or 0)
end

-- [3564] Column 59201.
function Data.recordFight(stats, event)
    stats.Fights = stats.Fights + 1
    if event.win == true then stats.Wins = stats.Wins + 1 end
end

-- [2107] Column 11893.
function Data.partyMode(choice)
    return (choice == "Host" or choice == "Join") and choice or "Solo"
end

-- [6750] Column 97275.
function Data.isLeader(party, userId)
    return party ~= nil and party.leader == userId
end

-- [2892] Column 153417. The event notification was removed.
function Data.updateParty(state, kind, party)
    if kind == "closed" then
        state.Party = nil
    elseif type(party) == "table" and party.id ~= nil then
        state.Party = party
    end
end

-- [2954] Column 261. Statistics only. The two loot notifications are separate from the counters.
function Data.recordRaid(stats, event, adaptive, now)
    if event.result == "win" then
        stats.Wins, stats.Streak = stats.Wins + 1, 0
    else
        stats.Losses, stats.Streak = stats.Losses + 1, stats.Streak + 1
        if adaptive and stats.Diff and stats.Diff > 1 then
            stats.Barred[stats.Diff] = (now or os.clock()) + 1800
            stats.Streak = 0
        end
    end
end

-- [16151] Column 45209. Return the display data instead of sending it elsewhere.
function Data.dropDetails(item, secret, gearDefs, rarityDefs)
    if type(item) ~= "table" or not item.t then return nil end
    local rank = tonumber(item.r) or 1
    if rank < 5 and not secret then return nil end
    local gear, rarity = gearDefs[item.t], rarityDefs[rank]
    return {
        Kind = "Drop", Name = Data.title(gear and gear.name or item.t),
        Rarity = Data.title(rarity and rarity.name or "?"), Index = rank, Secret = secret == true
    }
end

-- [8003] Column 110505. Returns the first available id without modifying a cache.
function Data.rushId(current, rushes)
    if current then return current end
    for _, rush in ipairs(rushes) do
        if type(rush) == "table" and rush.id then return rush.id end
    end
    return "bijuu"
end

-- [1140] Column 51559. Only the result counters are retained.
function Data.recordRush(stats, event)
    stats.Choice = nil
    stats.Best = math.max(stats.Best, tonumber(event.reached) or 0)
    if event.result == "clear" then stats.Clears = stats.Clears + 1 end
end

-- [13766] Column 34394.
function Data.rushRestLeft(profile, bossRush, now)
    return tonumber(call(bossRush.RestLeft, profile.rushClearAt, now)) or 0
end

-- [15801] Column 46312.
function Data.recordWorldEvent(stats, last, event, now)
    if event.spawn then
        stats.WorldOver, stats.WorldDamage, last.wbossView = nil, 0, nil
    end
    if event.fell or event.left then stats.WorldOver = now or os.clock() end
end

-- [1476] Column 3605. The guild refresh callback was removed.
function Data.recordBossFight(stats, event, now)
    stats.Fights = stats.Fights + 1
    if event.world == true then
        stats.WorldDamage = tonumber(event.total) or stats.WorldDamage
        if event.alive ~= true or event.counted == false then stats.WorldOver = now or os.clock() end
    end
end

-- [10671] Column 44183.
function Data.worldThreshold(labels, choice)
    return tonumber(labels[choice or ""]) or 0
end

-- [5630, 1153] Columns 137703, 143629. These handlers differ in how an unrecognised event affects the offer.
function Data.recordOffer(state, event, clearOnOther, now)
    if event.op == "offer" then
        state.Offer = {At = now or os.clock(), P = event}
    elseif clearOnOther or event.op == "close" or event.op == "done" then
        state.Offer = nil
    end
end

-- [4822] Column 133543.
function Data.marketLabel(goods, kindOf, labels)
    if type(goods) ~= "table" or type(goods.t) ~= "string" then return nil end
    local kind = call(kindOf, goods)
    return kind and labels[kind .. ":" .. goods.t] or nil
end

-- [16247] Column 63826. Summarise a supplied list of observations. Expired entries are removed.
function Data.summarizeMarket(seen, mine, now)
    local market = {}
    for id, listing in pairs(seen) do
        if listing.Gone or now > listing.Ends + 5 then
            seen[id] = nil
        else
            local row = market[listing.Label] or {Count = 0}
            market[listing.Label] = row
            row.Count = row.Count + 1
            local price = (tonumber(listing.E.next) or tonumber(listing.E.sp) or 0) / listing.Qty
            if price > 0 and listing.Ends - now <= 300 and (not row.Low or price < row.Low) then
                row.Low = price
            end
            local buy = tonumber(listing.E.bo)
            if buy and buy > 0 and (not row.Buy or buy / listing.Qty < row.Buy) then
                row.Buy = buy / listing.Qty
            end
        end
    end
    for id, entry in pairs(mine) do
        if now > entry.Ends + 180 then mine[id] = nil end
    end
    return market
end

-- [8087] Column 74712. One snapshot of already loaded values. The caller chooses when to cache it.
function Data.snapshot(profile, wallet, at)
    local result = {At = at or os.time(), Level = tonumber(profile.level) or 0, Values = {}}
    for _, field in ipairs(wallet) do
        result.Values[field[2]] = tonumber(profile[field[2]]) or 0
    end
    return result
end

-- [13281] Column 59356. Rich-text report. The display inputs replace references to the live player.
function Data.report(profile, wallet, baseline, view)
    local function plain(value)
        local text = tostring(value or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
        return text
    end
    local gray = '<font color="#8C8C8C">%s</font>'
    local lines = {
        '<font size="34"><b>BigFroot</b></font>', gray:format("Anime Pixel Legends"), "",
        ("<b>%s</b>  ·  Level %s  ·  Power %s"):format(plain(view.name), tostring(profile.level or "?"),
            Data.short(view.power, view.suffixes)), ""
    }
    for _, field in ipairs(wallet) do
        local current, previous = tonumber(profile[field[2]]) or 0, tonumber(baseline.Values[field[2]])
        local delta = previous and math.floor(current - previous) or 0
        if current ~= 0 or delta ~= 0 then
            local change = ""
            if delta > 0 then
                change = ('  <font color="#5BE38A">+%s</font>'):format(Data.commas(delta))
            elseif delta < 0 then
                change = ('  <font color="#E35B5B">-%s</font>'):format(Data.commas(-delta))
            end
            lines[#lines + 1] = gray:format(field[1]) .. "  " .. Data.commas(current) .. change
        end
    end
    local mode = view.modeName or view.mode
    if view.mode == "waves" then
        mode = ("Infinite  ·  wave %s  ·  best %s"):format(tostring(view.wave or "?"), tostring(profile.best or "?"))
    elseif view.mode == "story" and view.info and view.info.stage then
        mode = "Story  ·  " .. Data.stageLabel(view.info.stage, view.info.diff or 1, view.story)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = plain(mode)
    if view.notes and #view.notes > 0 then
        lines[#lines + 1] = gray:format(plain(table.concat(view.notes, "  ·  ")))
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = gray:format(("%d waves  ·  story %d won, %d lost  ·  %d summons"):format(
        view.cleared, view.wins, view.losses, view.pulls))
    local now = view.now or os.time()
    local seconds = math.max(0, now - (tonumber(baseline.At) or now))
    lines[#lines + 1] = gray:format(("session %dh %02dm"):format(math.floor(seconds / 3600), math.floor(seconds / 60) % 60))
    return table.concat(lines, "\n")
end

-- [125] Column 263986. Rebuild display lists and reverse lookups from supplied module data.
-- The original wrote to a shared table. This version returns a fresh catalog.
-- Missing definition tables produce empty lists with the visible defaults.
function Data.catalog(modules, now, suffixes)
    local function entries(group, key)
        return asTable(asTable(modules[group])[key])
    end
    local function add(list, map, label, key)
        list[#list + 1], map[label] = label, key
    end
    local function addNew(list, map, label, key)
        if not map[label] then add(list, map, label, key) end
    end
    local function named(list, map, definitions)
        for id, def in ipairs(definitions) do
            add(list, map, Data.title(def.name), id)
        end
    end
    local c = {}
    local story, defs = asTable(modules.Story), asTable(modules.Defs)
    local meta, auction = asTable(modules.Meta), asTable(modules.Auction)
    local chars, gear = asTable(defs.Chars), entries("Equip", "Defs")
    local gearRarities, petRarities = asTable(meta.GearRarities), entries("Pets", "Rarities")
    c.StoryDiffs, c.StoryDiffId = {"Highest Unlocked", "Easiest First"}, {}
    named(c.StoryDiffs, c.StoryDiffId, asTable(story.Diffs))
    c.Chapters, c.StageSlots = {}, {}
    for n = 1, #asTable(story.Chapters) do c.Chapters[n] = tostring(n) end
    for n = 1, story.PerChapter or 0 do c.StageSlots[n] = tostring(n) end

    c.RaidBosses, c.RaidKey, c.RaidDiffs, c.RaidDiffId = {}, {}, {}, {}
    for _, id in ipairs(entries("Raid", "List")) do
        local def = entries("Raid", "Bosses")[id]
        add(c.RaidBosses, c.RaidKey, Data.title(def and def.name or id), id)
    end
    named(c.RaidDiffs, c.RaidDiffId, entries("Raid", "Diffs"))
    table.insert(c.RaidDiffs, "Highest I Can Win")
    c.ElemBosses, c.ElemKey = {}, {}
    for _, id in ipairs(entries("ElemRush", "List")) do
        local def = entries("ElemRush", "Bosses")[id]
        local label = ("%s (%s)"):format(Data.title(def and def.name or id), Data.title(def and def.weak or "?"))
        add(c.ElemBosses, c.ElemKey, label, id)
    end

    c.Banners, c.BannerId, c.Tiers, c.TierId = {"Standard"}, {}, {}, {}
    for _, banner in ipairs(asTable(defs.Banners)) do
        if call(defs.BannerLive, banner, now) then
            add(c.Banners, c.BannerId, Data.title(banner.name or banner.id), banner.id)
        end
    end
    for _, tier in ipairs(asTable(defs.SummonTiers)) do
        add(c.Tiers, c.TierId, Data.title(tier.name or tier.id), tier.id)
    end
    if #c.Tiers == 0 then c.Tiers, c.TierId = {"Normal"}, {Normal = "normal"} end
    c.Pulls = {"1", "10"}
    local sizes = type(defs.BigPulls) == "table" and defs.BigPulls or {defs.BigPulls}
    for _, size in ipairs(sizes) do
        if tonumber(size) and not indexOf(c.Pulls, tostring(size)) then
            table.insert(c.Pulls, tostring(size))
        end
    end
    c.Featured, c.FeaturedLabel = {}, {}
    local function feature(id)
        if type(id) ~= "string" or not chars[id] or c.FeaturedLabel[id] then return end
        local label = Data.title(chars[id].name or id)
        c.FeaturedLabel[id] = label
        if not indexOf(c.Featured, label) then table.insert(c.Featured, label) end
    end
    for _, id in ipairs(asTable(asTable(defs.FeaturedPool).keys)) do feature(id) end
    for _, banner in ipairs(asTable(defs.Banners)) do
        for _, id in ipairs(asTable(banner.featured)) do feature(id) end
    end
    table.sort(c.Featured)
    c.Rarities = {}
    for _, rarity in ipairs(asTable(defs.Rarities)) do table.insert(c.Rarities, Data.title(rarity.name)) end
    table.insert(c.Rarities, "Secret")

    c.GearRarities, c.GearRarityId, c.GearNames, c.GearLabel = {}, {}, {}, {}
    local ordered = {}
    for id, rarity in pairs(gearRarities) do
        if type(rarity) == "table" and rarity.name then
            table.insert(ordered, {id, Data.title(rarity.name)})
        end
    end
    table.sort(ordered, function(a, b) return a[1] < b[1] end)
    for _, row in ipairs(ordered) do add(c.GearRarities, c.GearRarityId, row[2], row[1]) end
    for id, item in pairs(gear) do
        if type(item) == "table" and item.name then
            local label = Data.title(item.name)
            c.GearLabel[id] = label
            if not indexOf(c.GearNames, label) then table.insert(c.GearNames, label) end
        end
    end
    table.sort(c.GearNames)
    c.TradeGear, c.TradeItems, c.TradeItemKey = {}, {}, {}
    for _, rarity in ipairs(c.GearRarities) do
        if c.GearRarityId[rarity] >= (tonumber(meta.TradeGearMin) or 4) then
            table.insert(c.TradeGear, rarity)
        end
    end
    for _, item in ipairs(entries("Pets", "Stacks")) do
        if type(item) == "table" and item.key and not item.bound and not item.paid
            and not item.voucher and not item.fskin and not item.pskin then
            addNew(c.TradeItems, c.TradeItemKey, Data.title(item.name or item.key), item.key)
        end
    end
    c.PetRarities, c.PetRarityId = {}, {}
    named(c.PetRarities, c.PetRarityId, petRarities)

    c.AhItems, c.AhItem, c.AhLabel = {}, {}, {}
    local function marketItem(prefix, kind, category, id, name, rarity)
        if type(id) ~= "string" or type(name) ~= "string" or name == "" then return end
        local label = ("[%s] %s"):format(prefix, Data.title(name))
        c.AhLabel[kind .. ":" .. id] = label
        if not c.AhItem[label] then
            c.AhItem[label] = {Kind = kind, Cat = category, Query = name:lower(), Rarity = rarity, Keys = {}}
            table.insert(c.AhItems, label)
        end
        c.AhItem[label].Keys[id] = true
    end
    for id, item in pairs(gear) do
        if type(item) == "table" and (tonumber(item.r) or 0) >= (tonumber(auction.MinGearRarity) or 5) then
            local rarity = gearRarities[tonumber(item.r) or 0]
            marketItem("Gear", "gear", "gear", id, item.name, rarity and Data.title(rarity.name) or nil)
        end
    end
    for id, pet in pairs(entries("Pets", "Defs")) do
        if type(pet) == "table" then
            local rarity = petRarities[tonumber(pet.rarity) or 0]
            marketItem("Pet", "pet", "pet", id, pet.name, rarity and Data.title(rarity.name) or nil)
        end
    end
    for _, item in ipairs(entries("Pets", "Stacks")) do
        if type(item) == "table" and not item.bound then
            marketItem("Item", "stack", "item", item.key, item.name, nil)
        end
    end
    table.sort(c.AhItems)
    c.AhHours, c.AhHour, c.AhRaises = {}, {}, {}
    for _, hours in ipairs(asTable(auction.Hours)) do
        local label = hours < 1 and ("%d min"):format(math.floor(hours * 60 + 0.5)) or ("%s h"):format(tostring(hours))
        add(c.AhHours, c.AhHour, label, hours)
    end
    for _, rate in ipairs(asTable(auction.Raises)) do
        table.insert(c.AhRaises, ("%d%%"):format(math.floor(rate * 100 + 0.5)))
    end

    c.Fighters, c.FighterKey = {}, {}
    for id, fighter in pairs(chars) do
        if type(fighter) == "table" and not fighter.test and type(fighter.name) == "string" then
            addNew(c.Fighters, c.FighterKey, Data.title(fighter.name), id)
        end
    end
    table.sort(c.Fighters)
    c.WorldStops, c.WorldStop = {"Keep Fighting"}, {}
    for bags, threshold in ipairs(entries("WorldBoss", "BagAt")) do
        local label = ("%s (%d %s)"):format(Data.short(threshold, suffixes), bags, bags == 1 and "bag" or "bags")
        add(c.WorldStops, c.WorldStop, label, tonumber(threshold))
    end
    c.Mythics, c.MythicKey = {}, {}
    for _, id in ipairs(call(defs.MythicList) or {}) do
        addNew(c.Mythics, c.MythicKey, Data.fighterName(id, chars), id)
    end
    table.sort(c.Mythics)
    c.Grades = {}
    for _, grade in ipairs(entries("Equip", "Grades")) do table.insert(c.Grades, tostring(grade.id)) end
    if #c.Grades == 0 then c.Grades = {"X", "S", "A", "B", "C", "D"} end
    c.CrestRarities, c.CrestRarityId = {}, {}
    named(c.CrestRarities, c.CrestRarityId, entries("Crests", "Rarities"))
    c.Meals, c.MealId = {"Best Available"}, {}
    for _, meal in ipairs(entries("Ramen", "Meals")) do
        add(c.Meals, c.MealId, Data.title(meal.name), meal.id)
    end
    c.Craftables, c.CraftKey = {}, {}
    for id, item in pairs(gear) do
        if type(item) == "table" and call(meta.CraftCostOf, id) then
            addNew(c.Craftables, c.CraftKey, Data.title(item.name or id), id)
        end
    end
    table.sort(c.Craftables)
    c.ShopItems, c.ShopItem = {}, {}
    local guild = entries("TokenShop", "Shops").guild
    for _, item in ipairs(guild and guild.items or {}) do
        add(c.ShopItems, c.ShopItem, Data.title(item.name), item)
    end
    c.Donations = {"Off"}
    for _, amount in ipairs(entries("Guild", "Donations")) do
        table.insert(c.Donations, Data.short(amount, suffixes))
    end
    return c
end


-- Profile snapshots, clocks and menus

-- [1] Column 136606. Prefer the game clock. The fallback preserves the local wall clock.
function Data.now(serverClock, defs)
    local read = asTable(serverClock).Now or asTable(defs).ServerNow
    return tonumber(call(read)) or os.time()
end

-- [55] Column 190503. Read only a caller-supplied provider. The empty table is a stable sentinel.
function Data.readProfile(cache, getData, isLoaded)
    cache.Empty = cache.Empty or {}
    local current = call(getData)
    if type(current) ~= "table" then return cache.Empty end
    if not cache.Loaded then
        if type(isLoaded) == "function" then
            cache.Loaded = call(isLoaded) == true
        else
            cache.Loaded = current.now ~= nil
        end
    end
    return current
end

-- [42] Column 126481.
function Data.profileReady(cache, profile)
    return cache.Loaded == true and profile ~= cache.Empty
end

-- [71] Column 129539. The original three-second cache is local to the supplied table.
function Data.cachedPower(cache, profile, teamPower, attributeValue, clock)
    clock = clock or os.clock()
    if cache.PowerAt and clock - cache.PowerAt < 3 then return cache.PowerValue end
    local value = tonumber(call(teamPower, profile)) or tonumber(attributeValue) or 0
    cache.PowerAt, cache.PowerValue = clock, value
    return value
end

-- [13] Column 119018. Mode detection in the order used by the client UI.
function Data.visibleMode(modules)
    local checks = {
        {"story", asTable(modules.StoryUI).InStory},
        {"rush", asTable(modules.BossRushUI).InRush},
        {"raid", asTable(modules.RaidUI).InRaid},
        {"erush", asTable(modules.ElemRushUI).InFight},
        {"gboss", asTable(modules.GuildUI).InFight}
    }
    for _, check in ipairs(checks) do
        if call(check[2]) == true then return check[1] end
    end
    return "waves"
end

-- [8989] Column 39700.
function Data.slotNumber(mode, slotFlags, flags)
    local field = slotFlags[mode or ""]
    return field and tonumber((tostring(flags[field] or ""):match("(%d+)"))) or nil
end

-- [720] Column 152536. Read a meal choice from available definitions, without consuming anything.
function Data.mealChoice(profile, labels, ramen, selection, includeRecipes)
    local chosen = labels[selection or ""]
    if chosen then return chosen end
    local meals = asTable(ramen.Meals)
    for i = #meals, 1, -1 do
        local id = meals[i].id
        if (tonumber(call(ramen.Food, profile, id)) or 0) > 0 then return id end
        if includeRecipes and (tonumber(call(ramen.MaxCook, profile, id)) or 0) > 0 then return id end
    end
    return nil
end

-- [11591] Column 96787. Sum the cost for the first team-sized group of unawakened fighters.
function Data.awakeningCost(profile, order, defs, enabled)
    if enabled ~= true then return 0 end
    local total = 0
    local limit = tonumber(defs.TeamSize) or 4
    for position, id in ipairs(order) do
        if position > limit then break end
        local fighter = defs.Chars[id]
        if fighter and asTable(profile.evo)[id] ~= true then
            local cost = asTable(defs.Awaken)[tonumber(fighter.rarity) or 1]
            total = total + (tonumber(asTable(cost).gems) or 0)
        end
    end
    return total
end

-- [9478] Column 47080. Projected gear set. Only working copies have their item levels changed.
function Data.gearTargets(profile, which, meta, choosePair, cache, clock)
    local selected, team = {}, Data.team(profile)
    local equip = asTable(profile.equip)
    for _, id in ipairs(team) do
        for _, item in pairs(asTable(equip[id])) do
            if type(item) == "string" and item ~= "" and profile.gear[item] then selected[item] = true end
        end
    end
    if which ~= "Best Potential" then return selected end
    clock = clock or os.clock()
    local signature = ("%d:%s"):format(Data.gearCount(profile), Data.teamText(team))
    if cache and cache.TargetSig == signature and clock - cache.TargetAt < 300 then
        return cache.TargetIds
    end
    local maximum = tonumber(meta.GearBreakMax) or tonumber(meta.GearMaxLevel) or 5
    local preview, worn = copy(profile), Data.worn(profile)
    preview.gear = {}
    for key, item in pairs(asTable(profile.gear)) do
        if type(item) == "table" then
            preview.gear[key] = copy(item)
            preview.gear[key].l = maximum
        else
            preview.gear[key] = item
        end
    end
    for _, id in ipairs(team) do
        if type(id) == "string" and profile.owned[id] ~= nil then
            local first, second = choosePair(preview, id, worn)
            if first then
                for _, item in pairs(asTable(equip[id])) do selected[item] = nil end
                for _, item in ipairs({first, second}) do
                    if item ~= "" then
                        selected[item] = true
                        worn = copy(worn)
                        worn[item] = id
                    end
                end
            end
        end
    end
    if cache then cache.TargetSig, cache.TargetAt, cache.TargetIds = signature, clock, selected end
    return selected
end

-- [13735] Column 186076. Case-insensitive lookup in an in-memory name list.
function Data.findName(entries, name)
    local needle = tostring(name or ""):lower()
    for index, entry in ipairs(entries) do
        if entry:lower() == needle then return index end
    end
    return nil
end

-- [12506] Column 141449. Disk persistence removed.
function Data.addName(entries, name)
    local value = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^@", "")
    if value == "" or not value:match("^[%w_]+$") then return false, "type a username or user id" end
    if Data.findName(entries, value) then return false, value .. " is already listed" end
    table.insert(entries, value)
    table.sort(entries, function(a, b) return a:lower() < b:lower() end)
    return true
end

-- [1137] Column 76832.
function Data.removeName(entries, name)
    local index = Data.findName(entries, name)
    if not index then return false end
    table.remove(entries, index)
    return true
end

-- [14373] Column 104128. Optional namesById supplies aliases already present in the caller's data.
function Data.partyReady(party, wanted, size, namesById)
    local members = asTable(asTable(party).members)
    local present = {}
    for _, member in ipairs(members) do
        if type(member) == "table" then
            present[tostring(member.name):lower()] = true
            local alias = asTable(namesById)[tonumber(member.id) or 0]
            if alias then present[tostring(alias):lower()] = true end
        end
    end
    for name in tostring(wanted or ""):gmatch("[^,%s]+") do
        if not present[name:lower():gsub("^@", "")] then return false, "waiting for " .. name end
    end
    size = tonumber(size) or 2
    if #members < size then return false, ("waiting for members %d / %d"):format(#members, size) end
    return true, nil
end

-- Timed status values. All clocks in the following helpers are elapsed seconds.

-- [63] Column 113379.
function Data.rest(bench, key, seconds, note, clock)
    bench[key] = {Until = (clock or os.clock()) + seconds, Note = note}
end

-- [18] Column 130384.
function Data.resting(bench, key, clock)
    local entry = bench[key]
    if not entry then return false, nil end
    local remaining = entry.Until - (clock or os.clock())
    if remaining <= 0 then
        bench[key] = nil
        return false, nil
    end
    return true, entry.Note, remaining
end

-- [73] Column 126297.
function Data.due(last, key, interval, clock)
    clock = clock or os.clock()
    if clock - (last[key] or -1000000000) < interval then return false end
    last[key] = clock
    return true
end

-- [4179] Column 187007.
function Data.worldActive(stats, isUp, now)
    if call(isUp, now) == true then return true end
    stats.WorldOver, stats.WorldDamage = nil, 0
    return false
end

-- [16072] Column 21814.
function Data.invalidateGuildView(guild)
    guild.ViewAt = 0
end

-- [3062] Column 44358. The source returns a string for repeat mode and a boolean otherwise.
function Data.storyPlan(plan)
    return plan == "Repeat Stage" and "repeat" or true
end

-- [5924] Column 258765. Stage assessment from supplied stats, with the ten-minute loss cooldown.
function Data.stageStatus(profile, difficulty, stage, story, stats, rules, clock)
    local gate = tonumber(rules.StoryPowerGate) or 0
    if gate > 0 then
        local recommended = tonumber(call(story.RecPower, stage, difficulty)) or 0
        local actual = tonumber(call(rules.power, profile)) or 0
        local threshold = recommended * gate / 100
        if recommended > 0 and actual < threshold then
            local suffixes = rules.suffixes or {""}
            return false, ("%s needs %s power (%s)"):format(Data.stageLabel(stage, difficulty, story),
                Data.short(threshold, suffixes), Data.short(actual, suffixes))
        end
    end
    local maxLosses = tonumber(rules.MaxLosses) or 3
    local key = difficulty .. ":" .. stage
    stats.Bench = stats.Bench or {}
    if maxLosses > 0 and (stats.Streak[key] or 0) >= maxLosses then
        stats.Streak[key] = nil
        local msg = ("lost %s %d times, resting"):format(Data.stageLabel(stage, difficulty, story), maxLosses)
        Data.rest(stats.Bench, "story:" .. key, 600, msg, clock)
    end
    local waiting, note = Data.resting(stats.Bench, "story:" .. key, clock)
    if waiting then return false, note end
    return true, nil
end

-- [7321] Column 193017. Resolve a story selection. The callbacks belong to the external Story module.
function Data.storySelection(profile, flags, story, difficultyIds, fits)
    local chosen = difficultyIds[flags.StoryDifficulty or ""]
    local difficulty, stage
    local function available(id)
        return call(story.DiffUnlocked, profile, id)
    end
    local function progress(id)
        return call(story.Prog, profile, id)
    end
    if flags.StoryPlan == "Repeat Stage" then
        stage = ((tonumber(flags.StoryChapter) or 1) - 1) * story.PerChapter + (tonumber(flags.StoryStage) or 1)
        stage = math.max(1, math.min(story.Count, stage))
        difficulty = chosen
        if not chosen then
            for id = #story.Diffs, 1, -1 do
                if available(id) and call(story.Unlocked, progress(id), stage) then
                    difficulty = id
                    break
                end
            end
        end
        if not difficulty then return nil, nil, "stage locked" end
        if not available(difficulty) then return nil, nil, "difficulty locked" end
        if not call(story.Unlocked, progress(difficulty), stage) then return nil, nil, "stage locked" end
    elseif chosen then
        if not available(chosen) then return nil, nil, "difficulty locked" end
        difficulty, stage = chosen, call(story.Next, progress(chosen))
    elseif flags.StoryDifficulty == "Easiest First" then
        local easiest, compatible
        for id = 1, #story.Diffs do
            if available(id) then
                local saved = progress(id)
                local candidate = tonumber(call(story.Next, saved))
                if candidate and candidate >= 1 and candidate <= story.Count and type(saved) == "table"
                    and (tonumber(saved[candidate]) or 0) == 0 then
                    local power = tonumber(call(story.RecPower, candidate, id)) or 0
                    local option = {id, candidate, power}
                    if not easiest or power < easiest[3] then easiest = option end
                    if (not compatible or power < compatible[3]) and call(fits, profile, id, candidate) then
                        compatible = option
                    end
                end
            end
        end
        local best = compatible or easiest
        if best then difficulty, stage = best[1], best[2] end
    elseif type(story.Continue) == "function" then
        local ok, id, number = pcall(story.Continue, profile)
        if ok then difficulty, stage = id, number end
    end
    if not difficulty or not stage then return nil, nil, "nothing to play" end
    return difficulty, stage, nil
end

-- [16225] Column 146236. Resolve the displayed raid boss and recommended difficulty.
function Data.raidSelection(flags, catalog, raid, stats, power, clock)
    local id = catalog.RaidKey[flags.RaidBoss or ""] or raid.List[1]
    local choice = catalog.RaidDiffId[flags.RaidDifficulty or ""]
    if not choice and flags.RaidDifficulty == (stats.Auto or "Highest I Can Win") then
        choice = 1
        for index, def in ipairs(raid.Diffs) do
            local requirement = tonumber(call(raid.Rec, id, index)) or tonumber(asTable(def).rec) or math.huge
            if index > choice and power >= requirement and (asTable(stats.Barred)[index] or 0) < (clock or os.clock()) then
                choice = index
            end
        end
    end
    return id, choice or 1
end

-- [12818] Column 108471. Current banner and featured fighter lookup. The last result is a UI note.
function Data.bannerSelection(flags, catalog, defs, featured, now)
    local selection = Data.selection(flags, "SummonFeatured")
    if selection then
        if featured and selection[catalog.FeaturedLabel[featured] or ""] then return true, nil, featured end
        for _, banner in ipairs(asTable(defs.Banners)) do
            if type(banner.featured) == "table" and call(defs.BannerLive, banner, now) then
                for _, key in ipairs(banner.featured) do
                    if selection[catalog.FeaturedLabel[key] or ""] then return true, banner.id, nil end
                end
            end
        end
        local names = {}
        for name in pairs(selection) do names[#names + 1] = name end
        table.sort(names)
        local text = table.concat(names, ", ", 1, math.min(3, #names))
        return false, nil, nil, "waiting for " .. text .. (#names > 3 and " ..." or "")
    end
    local label = flags.SummonBanner or "Standard"
    if label == "Standard" then return true, nil, featured end
    local id = catalog.BannerId[label]
    local banner = id and asTable(defs.BannerById)[id]
    if not banner or not call(defs.BannerLive, banner, now) then return false, nil, nil, "that banner is over" end
    return true, id, nil
end

-- [9663] Column 9920. Fold a supplied summon result into the counters and return local highlights.
function Data.recordSummon(stats, success, result, tier, spent, defs, rarities, clock)
    clock = clock or os.clock()
    stats.NextAt = clock + (tonumber(call(defs.SummonWait, tier)) or 1) + 0.2
    local highlights = {}
    if not success then
        local why = Data.reason(result)
        if not why:find("too fast", 1, true) then stats.Note, stats.NextAt = why, clock + 30 end
        return highlights
    end
    stats.Note, stats.Spent = nil, stats.Spent + spent
    for _, item in ipairs(asTable(asTable(result).results)) do
        if type(item) == "table" and item.key then
            local rarity, index = Data.rarity(item.key, defs, rarities)
            local name = Data.fighterName(item.key, defs.Chars)
            stats.Pulls = stats.Pulls + 1
            stats.Got[rarity] = (stats.Got[rarity] or 0) + 1
            if item.new then stats.New = stats.New + 1 end
            if not stats.Best or index > stats.Best.Index then
                stats.Best = {Index = index, Text = ("%s (%s)"):format(name, rarity)}
            end
            if index >= 4 or item.new then
                highlights[#highlights + 1] = {
                    Kind = "Summon", Key = item.key, Name = name, Rarity = rarity, Index = index, IsNew = item.new == true
                }
            end
        end
    end
    return highlights
end

-- Auction history. These functions read snapshots or update in-memory tables.

-- [9789] Column 143788. Support ordered selections and checkbox dictionaries.
function Data.marketSelection(choices, items)
    local ordered, selected = {}, {}
    for _, label in ipairs(asTable(choices)) do
        if items[label] and not selected[label] then
            ordered[#ordered + 1], selected[label] = label, true
        end
    end
    if #ordered == 0 then
        for label, enabled in pairs(asTable(choices)) do
            if enabled == true and items[label] then
                ordered[#ordered + 1], selected[label] = label, true
            end
        end
        table.sort(ordered)
    end
    return ordered, selected
end

-- [4202] Column 153649.
function Data.marketBalance(profile, flags, units, labelOf, quantityOf)
    local keep = math.max(Data.amount(flags.AhKeep, units), Data.amount(flags.KeepGems, units))
    local total, bids, quantities = 0, 0, {}
    for _, held in pairs(asTable(asTable(profile.ah).hold)) do
        if type(held) == "table" then
            total, bids = total + (tonumber(held.p) or 0), bids + 1
            local label = call(labelOf, held.g)
            if label then
                quantities[label] = (quantities[label] or 0) + (tonumber(call(quantityOf, held.g)) or 1)
            end
        end
    end
    return math.max((tonumber(profile.gems) or 0) - keep, 0), total, bids, quantities
end

-- [12281, 2848] Columns 115760, 190898. Shared parser for cached rule text. Supply a JSON decoder if needed.
function Data.decodeRules(cache, text, decode)
    text = tostring(text or "")
    if cache.Text ~= text or cache.Values == nil then
        cache.Text = text
        cache.Values = asTable(call(decode, text))
    end
    return cache.Values
end

-- [4868, 15871] Columns 62866, 106539. Edit a local copy. UI persistence and file calls are omitted.
function Data.withRule(rules, label, entry)
    if type(label) ~= "string" or label == "" then return nil end
    local result = copy(rules)
    result[label] = entry
    return result
end

-- [15507] Column 139979.
function Data.marketLimits(label, rules, flags, units)
    local rule = asTable(rules[label])
    local limit = tonumber(rule.Limit) or math.floor(Data.amount(flags.AhLimit, units))
    local most = tonumber(rule.Most) or math.floor(tonumber(flags.AhBuyMost) or 0)
    local minimum = tonumber(rule.Min) or math.floor(tonumber(flags.AhMinQty) or 1)
    return limit, most, math.max(minimum, 1)
end

-- [11602] Column 67913.
function Data.listingRows(rules, flags, items, units)
    local rows = {}
    local function add(label, start, buy, qty, keep)
        if items[label] and start and start >= 1 then
            rows[#rows + 1] = {
                Label = label, Start = math.floor(start), Buy = math.floor(tonumber(buy) or 0),
                Qty = math.floor(tonumber(qty) or 1), Keep = math.floor(tonumber(keep) or 0)
            }
        end
    end
    for label, row in pairs(rules) do
        if type(row) == "table" then add(label, tonumber(row.Start), row.Buy, row.Qty, row.Keep) end
    end
    table.sort(rows, function(a, b) return a.Label < b.Label end)
    if #rows == 0 and type(flags.AhSellItem) == "string" then
        add(flags.AhSellItem, Data.amount(flags.AhSellStart, units), Data.amount(flags.AhSellBuy, units),
            flags.AhSellQty, flags.AhSellKeep)
    end
    return rows
end

-- [11384] Column 111956. Keep newer detail views for twenty seconds.
function Data.observeListing(seen, entry, selected, detailed, labelOf, quantityOf, now, clock)
    if type(entry) ~= "table" or type(entry.id) ~= "string" then return nil end
    local label = call(labelOf, entry.g)
    if not label or not selected[label] then return nil end
    clock = clock or os.clock()
    local row = seen[entry.id] or {Id = entry.id, Label = label}
    if row.Looked and not detailed and clock - row.Looked < 20 then return row end
    row.E, row.At = entry, clock
    row.Qty = tonumber(call(quantityOf, entry.g)) or 1
    row.Ends = clock + ((tonumber(entry.e) or 0) - (tonumber(entry.now) or now or os.time()))
    if detailed then row.Looked = clock end
    if entry.st ~= nil and entry.st ~= "open" then row.Gone = true end
    seen[entry.id] = row
    return row
end

-- [812] Column 73565. The newest forty entries are retained. The caller can supply the timestamp.
function Data.recordPurchase(history, how, label, qty, paid, items, timestamp)
    local row = history.Market[label]
    local market = row and row.Low and math.floor(row.Low * qty) or nil
    local stamp = timestamp or call(os.date, "%m-%d %H:%M") or ""
    local entry = {
        Item = label:gsub("^%[%a+%] ", ""), Rarity = asTable(items[label]).Rarity or "-",
        Qty = qty, Paid = paid, How = how, Market = market, When = stamp
    }
    table.insert(history.Won, 1, entry)
    while #history.Won > 40 do table.remove(history.Won) end
    history.WonRev = history.WonRev + 1
    history.Got[label] = (history.Got[label] or 0) + qty
    history.Spent = history.Spent + (tonumber(paid) or 0)
    return entry
end

-- [419] Column 78378. Match a reported win to the earliest matching saved entry.
function Data.recordMarket(history, packet, options)
    local events = asTable(asTable(packet).events)
    for _, event in ipairs(events) do
        if type(event) == "table" then
            local goods = asTable(event.got).g
            if type(goods) == "table" then
                local label = call(options.labelOf, goods) or "?"
                local qty = tonumber(call(options.quantityOf, goods)) or 1
                local match, paid
                for id, bid in pairs(history.Mine) do
                    if bid.Label == label and bid.Qty == qty and (not match or bid.Ends < history.Mine[match].Ends) then
                        match = id
                    end
                end
                if match then
                    paid = history.Mine[match].Amount
                    history.Mine[match] = nil
                end
                history.Wins = history.Wins + 1
                Data.recordPurchase(history, "Won", label, qty, paid, options.items or {}, options.timestamp)
            elseif type(event.sold) == "table" then
                history.Sold = history.Sold + 1
                history.Earned = history.Earned + (tonumber(event.sold.net) or 0)
            elseif event.refund and event.why == "outbid" then
                history.Outbids = history.Outbids + 1
                local label = type(event.g) == "table" and call(options.labelOf, event.g) or nil
                for id, bid in pairs(history.Mine) do
                    if bid.Label == label and bid.Amount == tonumber(event.refund) then
                        history.Mine[id] = nil
                        break
                    end
                end
            end
        end
    end
end

-- [11438] Column 39906. Update the visible trade state from an existing history, without making a trade.
function Data.recordTrade(trade, kind, event, clock)
    event, clock = asTable(event), clock or os.clock()
    if kind == "request" then
        if event.fromId then trade.Asks[event.fromId] = {Until = clock + (tonumber(event.time) or 30)} end
    elseif kind == "open" or kind == "update" then
        if kind == "open" or not trade.Live then
            trade.OpenedAt, trade.Fails, trade.Full = clock, 0, false
            local pending, partner = trade.Pending, tostring(event.partner or ""):lower()
            local matches = pending and clock - pending.At < 45 and
                (pending.Name:lower() == partner or pending.Display:lower() == partner)
            trade.Role, trade.Pending = matches and pending.Role or nil, nil
            if trade.Role == "sender" then trade.Once = false end
        end
        trade.Live, trade.Rev = event, trade.Rev + 1
    elseif kind == "done" then
        if trade.Role then trade.Done, trade.Tidy = trade.Done + 1, clock end
        trade.Live, trade.Role, trade.Note, trade.AskAt = nil, nil, nil, clock + 3
    elseif kind == "closed" or kind == "failed" then
        if trade.Role or trade.Pending then
            trade.Note = type(event.msg) == "string" and event.msg:lower():sub(1, 60) or "the trade was cancelled"
            trade.AskAt = clock + 20
        end
        trade.Live, trade.Role = nil, nil
    elseif kind == "declined" then
        trade.Note, trade.AskAt, trade.Pending, trade.Once = "they said no", clock + 60, nil, false
    else
        return false
    end
    return true
end

-- Progress calculations extracted from mixed client routines.
-- These return data for local inspection. No reward, purchase, equip or other
-- game action is requested. Case and spelling of the inputs follow the dump.

-- [7291, 12708] Columns 14969, 49435. Daily mission and milestone tests, separated from claiming.
function Data.questProgress(profile, meta, today)
    meta = asTable(meta)
    if today == nil then today = call(meta.Day) end
    local quest = asTable(profile.quest)
    local daily = asTable(profile.daily)
    local result = {
        Daily = today ~= nil and daily.day == today and not daily.claimed,
        Offline = profile.offline ~= nil, Missions = {}, Milestones = {}, Bonus = false,
        WorldBags = tonumber(profile.wbBags) or 0, GuildBags = tonumber(profile.lootBags) or 0
    }
    if today ~= nil and quest.day == today and type(quest.prog) == "table" then
        local done, allDone = asTable(quest.done), true
        for _, mission in ipairs(asTable(meta.Missions)) do
            local progress = tonumber(quest.prog[mission.stat]) or 0
            local complete = done[mission.id] == true
            result.Missions[#result.Missions + 1] = {
                Id = mission.id, Stat = mission.stat, Progress = progress, Goal = mission.goal,
                Done = complete, Ready = not done[mission.id] and progress >= (tonumber(mission.goal) or math.huge)
            }
            allDone = allDone and complete
        end
        -- Completing the counters alone does not satisfy the original bonus check.
        result.Bonus = type(meta.Missions) == "table" and allDone and not quest.bonus
    end
    local earned = asTable(profile.ms)
    for _, milestone in ipairs(asTable(meta.Milestones)) do
        local progress = tonumber(call(meta.MilestoneProgress, profile, milestone)) or 0
        result.Milestones[#result.Milestones + 1] = {
            Id = milestone.id, Index = milestone.sec == "index", Progress = progress, Goal = milestone.goal,
            Done = not not earned[milestone.id], Ready = not earned[milestone.id] and progress >= (tonumber(milestone.goal) or math.huge)
        }
    end
    return result
end

-- [1873] Column 154445. Guild progression uses have/goal and got, unlike the player's mission table.
function Data.guildProgress(snapshot)
    if type(snapshot) ~= "table" or type(snapshot.guild) ~= "table" then return nil end
    local guild = snapshot.guild
    local function completed(rows)
        local ids = {}
        for _, row in ipairs(asTable(rows)) do
            if not row.got and (tonumber(row.have) or 0) >= (tonumber(row.goal) or math.huge) then
                ids[#ids + 1] = row.id
            end
        end
        return ids
    end
    return {
        CheckIn = snapshot.checked ~= true, Quests = completed(asTable(guild.quests).list),
        Milestones = completed(guild.milestones), Chest = not not asTable(guild.chest).claim,
        BossLoot = not not asTable(guild.boss).claim
    }
end

-- [11064] Column 174878. Guild boss display, including the two distinct unavailable states.
function Data.guildBossStatus(profile, snapshot, bench, clock)
    if not profile.guild or profile.guild == "" then return false, nil end
    local waiting, note = Data.resting(copy(bench), "gboss", clock)
    if waiting then return false, note end
    local boss = asTable(asTable(snapshot).guild).boss
    if type(boss) ~= "table" then return false, nil end
    if boss.dead then return false, "fell today" end
    if (tonumber(boss.tries) or 0) <= 0 then return false, "no tries left" end
    return true, nil
end

-- [1451] Column 48583. The first displayed option is Off, so the definition index is one lower.
function Data.donationStatus(profile, label, catalog, guild, rank, spare)
    local position = indexOf(catalog.Donations, label or "Off")
    if not position or position <= 1 then return false, nil end
    local amount = guild.Donations[position - 1]
    if not amount then return false, nil end
    local cap = tonumber(rank.DonateCap) or 100
    local left = tonumber(call(rank.DonateLeft, profile, profile.day)) or 0
    return left >= cap and spare >= amount, amount, left, cap
end

-- [1813] Column 102873. The client displays the most expensive selected item still in stock.
function Data.guildShopStatus(profile, selected, items, shop, week)
    local coins = tonumber(call(shop.Coins, profile, "guild")) or 0
    local available = {}
    for name, checked in pairs(asTable(selected)) do
        local item = items[name]
        if checked and item and (tonumber(call(shop.Left, profile, "guild", item.id, week, profile.day)) or 0) > 0 then
            available[#available + 1] = item
        end
    end
    table.sort(available, function(a, b) return a.price > b.price end)
    local item, note = available[1]
    if item and coins < item.price then
        note = ("saving for %s (%d / %d)"):format(Data.title(item.name), coins, item.price)
    end
    return item, coins, note
end

-- [8332] Column 142315. Recovered skill point and branch tests. A disabled tree is distinct
-- from an enabled tree with no free points.
function Data.skillProgress(profile, fighter, tree, path)
    if type(tree) ~= "table" or tree.Enabled ~= true then
        return nil, "the skill tree isn't on in the game yet"
    end
    local result = {Unlocked = call(tree.Unlocked, profile, fighter) == true, PerBranch = tonumber(tree.PerBranch) or 8}
    if not result.Unlocked then return result end
    result.Free = tonumber(call(tree.Free, profile, fighter)) or 0
    result.Counts = call(tree.Counts, profile, fighter) or {0, 0, 0}
    if result.Free >= 1 then
        for _, branch in ipairs(Data.skillPath(path)) do
            if (tonumber(result.Counts[branch]) or 0) < result.PerBranch then
                result.NextBranch = branch
                break
            end
        end
    end
    return result
end

-- [1018, 16074] Columns 45833, 69596. Only fighters already owned contribute duplicates to star totals.
function Data.starProgress(profile, id, defs, mythicTokens)
    local owned = asTable(profile.owned)[id]
    local stars = tonumber(owned) or 0
    local dupes = tonumber(asTable(profile.dupes)[id]) or 0
    local cap = tonumber(defs.MaxStars) or 5
    local combined = owned ~= nil and stars + dupes or 0
    local cost = tonumber(defs.MythicCraftCost) or 10
    return {
        Stars = stars, Dupes = dupes, Cap = cap, Combined = combined, Cost = cost,
        CanUseDuplicate = dupes > 0 and (tonumber(owned) or cap) < cap,
        Maxed = owned ~= nil and combined >= cap,
        EnoughTokens = (tonumber(mythicTokens) or 0) >= cost
    }
end

-- [3388] Column 23681. Medal requirements and gem check from the awakening routine.
function Data.awakeningStatus(profile, id, defs, spare)
    local fighter = asTable(defs.Chars)[id]
    if not fighter or asTable(profile.evo)[id] == true then return nil end
    local requirements = asTable(asTable(defs.Awaken)[tonumber(fighter.rarity) or 1])
    local level = tonumber(call(defs.LevelOf, profile, id)) or 0
    local cost = tonumber(requirements.gems) or 0
    local medals, required = tonumber(asTable(profile.medals)[id]) or 0, tonumber(requirements.medal)
    local oreCost
    if required and level >= (tonumber(requirements.level) or 60) and medals < required then
        oreCost = tonumber(call(defs.MedalCraftCost, id))
    end
    return {
        Level = level, Gems = cost, Medals = medals, RequiredMedals = required, OreCost = oreCost,
        CanCraftMedal = oreCost ~= nil and (tonumber(profile.ore) or 0) >= oreCost,
        CanAwaken = call(defs.CanAwaken, profile, id) == true and cost <= spare
    }
end

-- [13671] Column 125573. Crafting requirements, using the supplied cost and map definitions.
function Data.craftStatus(profile, item, meta)
    local capacity = tonumber(call(meta.BagCap, profile)) or 100
    local cost = call(meta.CraftCostOf, item)
    if type(cost) ~= "table" then return nil end
    local fragments = tonumber(asTable(profile.frags)[cost.map]) or 0
    local needed = tonumber(cost.frags)
    local room = Data.gearCount(profile) < capacity
    local reached = not not call(meta.MapReached, profile, cost.map)
    return {
        Capacity = capacity, HasRoom = room, Map = cost.map, Reached = reached,
        Fragments = fragments, Needed = needed, Ready = room and reached and needed ~= nil and fragments >= needed
    }
end

-- [15243] Column 158753. Compare the pending crest with the equipped crest. No choice is submitted.
function Data.crestComparison(profile, crests, reserve)
    local pending = asTable(profile.crestPending)
    local available = (tonumber(profile.crestTokens) or 0) - (tonumber(reserve) or 0)
    local result = {Available = available, RollCost = tonumber(crests.RollCost) or 1}
    if pending.k and pending.c then
        result.Fighter = pending.k
        result.Current = Data.crestRarity(asTable(profile.crests)[pending.k], crests)
        result.Pending = Data.crestRarity(pending.c, crests)
        result.Better = result.Pending > result.Current
    elseif available < result.RollCost then
        result.Note = "out of tokens"
    end
    return result
end

-- [9289] Column 93950. Display cost and reserves. SummonCost and Tier come from the game.
function Data.summonBudget(profile, flags, catalog, defs, awaken, units, suffixes)
    local pulls = tonumber(flags.SummonCount) or 10
    local tier = asTable(catalog.TierId)[flags.SummonTier or ""] or "normal"
    local price = tonumber(call(defs.SummonCost, profile, pulls, nil, call(defs.Tier, tier)))
    if not price or price <= 0 then return nil end
    local kept = Data.amount(flags.KeepGems or "", units)
    awaken = tonumber(awaken) or 0
    local short = function(value) return Data.short(value, suffixes) end
    local total = price + kept + awaken
    local result = {Pulls = pulls, Tier = tier, Price = price, Kept = kept, Awaken = awaken, Total = total}
    result.Affordable = Data.spareGems(profile, flags.KeepGems, units) - awaken >= price
    if not result.Affordable then
        if awaken > 0 then
            result.Note = ("needs %s gems: %s + %s for awakenings"):format(short(total), short(price + kept), short(awaken))
        elseif kept > 0 then
            result.Note = ("needs %s gems: %s + %s kept"):format(short(price + kept), short(price), short(kept))
        else
            result.Note = ("needs %s gems"):format(short(price))
        end
    end
    return result
end

-- [15633] Column 16033. Fighter levels and caps. The second LevelOf return value is essential.
function Data.levelProgress(profile, order, levelOf, highestFirst, bestPotential, bench, clock)
    if type(levelOf) ~= "function" then return nil end
    local best, value
    local snapshot = copy(bench)
    for _, id in ipairs(order) do
        local current, maximum = Data.evaluate(nil, levelOf, profile, id)
        if current and maximum and current < maximum and not Data.resting(snapshot, "level:" .. id, clock) then
            if bestPotential then return id, current end
            if not best or (highestFirst and current > value) or (not highestFirst and current < value) then
                best, value = id, current
            end
        end
    end
    return best, value
end

-- [6133] Column 177380. Pet rank and current-pet tie handling. No inventory mutations.
function Data.bestPet(profile, pets)
    local bag = asTable(profile.petBag)
    local score, id = -1, nil
    for key, pet in pairs(bag) do
        if type(pet) == "table" then
            local rank = Data.petScore(pet, pets)
            if rank > score then id, score = key, rank end
        end
    end
    if id and bag[profile.petId] then
        local current = Data.petScore(bag[profile.petId], pets)
        if current >= score then return profile.petId, current end
    end
    return id, score
end

-- [6133] Column 177380. Only rarity five and higher produced a hatch notification.
function Data.petHighlights(results, pets)
    local highlights = {}
    for _, item in ipairs(asTable(results)) do
        local def = type(item) == "table" and call(pets.Def, item.key)
        if def and (tonumber(def.rarity) or 0) >= 5 then
            highlights[#highlights + 1] = {
                Kind = "Pet", Name = Data.title(def.name or item.key), Stars = item.stars, Shiny = item.shiny == true
            }
        end
    end
    return highlights
end

-- [7714] Column 144930. Tavern occupancy and completed timers from a supplied run list.
function Data.tavernStatus(profile, tavern, now)
    local runs = call(tavern.Runs, profile, call(tavern.Now) or now)
    if type(runs) ~= "table" then return nil end
    local finished = {}
    for _, run in ipairs(runs) do
        local seconds = tonumber(run.left)
        if seconds and seconds <= 0 then finished[#finished + 1] = run.slot end
    end
    local limit = tonumber(call(tavern.SlotCount, profile)) or 3
    return {Active = #runs, Limit = limit, Full = #runs >= limit, Finished = finished}
end

-- [12783] Column 120000. Meal display. Meal returns both a definition and the remaining time.
function Data.mealStatus(profile, ramen, choice, canCook, now)
    local result = {}
    if type(ramen.Meal) == "function" then
        local meal, seconds = Data.evaluate(nil, ramen.Meal, profile, now)
        if meal then
            result.Meal, result.Seconds = meal, tonumber(seconds)
            if result.Seconds and result.Seconds > 30 then return result end
        end
    end
    if not choice then
        result.Note = "nothing to cook"
        return result
    end
    result.Available = tonumber(call(ramen.Food, profile, choice)) or 0
    if result.Available < 1 then
        result.Recipes = canCook and tonumber(call(ramen.MaxCook, profile, choice)) or 0
        if result.Recipes < 1 then result.Note = "missing ingredients" end
    end
    return result
end

-- [5014, 1346] Columns 156558, 135322. Local world boss totals and status messages.
function Data.worldBossStatus(stats, active, threshold, bench, clock, suffixes, reportedDamage)
    if not active then return false, nil end
    if stats.WorldOver then return false, "he fell, bags when the hour ends" end
    local damage = math.max(tonumber(stats.WorldDamage) or 0, tonumber(reportedDamage) or 0)
    threshold = tonumber(threshold) or 0
    if threshold > 0 and damage >= threshold then
        return false, ("dealt %s, done with this boss"):format(Data.short(damage, suffixes))
    end
    local waiting, note = Data.resting(copy(bench), "wboss", clock)
    return not waiting, note
end

-- [3181] Column 123850. A recent loss and a game-defined rest period are independent.
function Data.rushStatus(profile, bossRush, now, bench, clock)
    local waiting, note = Data.resting(copy(bench), "rush", clock)
    if waiting then return false, note end
    return Data.rushRestLeft(profile, bossRush, now) <= 0, nil
end

-- [13477] Column 180175. Local event filter. Legacy flag names are preserved for compatibility.
function Data.showHighlight(event, flags)
    flags = asTable(flags)
    if event.Kind == "Summon" then
        if flags.WhSummon == false then return false end
        local selected = Data.selection(flags, "WhRarities")
        if selected then return selected[event.Rarity] == true end
        return (tonumber(event.Index) or 0) >= 4
    end
    if event.Kind == "Drop" and (event.Secret == true or (tonumber(event.Index) or 0) >= 7) then
        return flags.WhSecretGear ~= false
    end
    if event.Kind == "Drop" or event.Kind == "Pet" then return flags.WhDrops ~= false end
    if event.Kind == "Report" then return flags.WhReport == true end
    if event.Kind == "Kick" then return flags.WhKick ~= false end
    if event.Kind == "Auction" then return flags.WhAuction ~= false end
    return false
end

-- [6080] Column 195806. Recover display fields only. No player identifiers, links, messages or network requests.
function Data.highlightText(event, state, view)
    view = asTable(view)
    local title, detail, extra = "BigFroot", "Anime Pixel Legends", {}
    if event.Kind == "Summon" then
        title = event.IsNew and "New Fighter" or "Summon"
        detail = event.Name
        extra.Rarity, extra.Summons, extra.Pity = event.Rarity, state.Summon.Pulls, view.pity or "?"
    elseif event.Kind == "Drop" then
        title = (event.Secret or (tonumber(event.Index) or 0) >= 7) and "Secret Gear" or "Gear Drop"
        detail, extra.Rarity = event.Name, event.Rarity
    elseif event.Kind == "Pet" then
        title, detail = "Pet Hatched", event.Name
        extra.Stars = ("%s%d stars"):format(event.Shiny and "Shiny  ·  " or "", tonumber(event.Stars) or 0)
    elseif event.Kind == "Report" then
        local elapsed = math.floor(tonumber(view.elapsed) or 0)
        title, detail = "Session Report", ("%dh %02dm farmed"):format(math.floor(elapsed / 3600), math.floor(elapsed / 60) % 60)
        extra.Waves, extra.Summons = state.Waves.Cleared, state.Summon.Pulls
        extra.Story = ("%d won, %d lost"):format(state.Story.Wins, state.Story.Losses)
        extra.Raids = ("%d won, %d lost"):format(state.Raid.Wins, state.Raid.Losses)
        extra.BestPull = state.Summon.Best and state.Summon.Best.Text
    elseif event.Kind == "Auction" then
        title, detail = event.Title, event.Name
        extra.Bids, extra.Won = state.Market.Bids, state.Market.Wins + state.Market.Buys
    elseif event.Kind == "Kick" then
        title, detail = "Kicked", "Disconnected"
        extra.Reason = tostring(event.Text or ""):sub(1, 300)
    end
    return title, detail, extra
end

-- Local previews derived from the remaining team, equipment and event routines.

-- [57] Column 116071. Preserve the first three return values and expose callback errors locally.
function Data.evaluate(context, fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, first, second, third = pcall(fn, ...)
    if not ok then
        if context then context.LastError = tostring(first) end
        return nil
    end
    return first, second, third
end

-- [11062] Column 100027. Compare teams when one fighter still needs bond experience.
-- Pass the same rules as bestTeam, plus bondLeft(profile, id). The supplied
-- home team and the player's current team are never rewritten.
function Data.bondPreview(profile, rules, home, useBest, includeGuest, slotLabel)
    local current = Data.team(profile)
    local base = Data.baseProfile(profile, rules.ignoreGear)
    local team, score
    if useBest then
        team, score = Data.bestTeam(profile, rules)
        if not team then return nil, 0, nil, nil end
    else
        if home then
            local overlap = 0
            for _, id in ipairs(current) do
                if indexOf(home, id) then overlap = overlap + 1 end
            end
            if overlap < #home - 1 then home = nil end
        end
        if not includeGuest and not home then return nil, 0, nil, nil end
        team = copy(home or current)
        score = rules.score(base, team)
    end
    if not includeGuest then return team, score, nil, nil end
    local used, guest = {}
    for _, id in ipairs(team) do
        used[id] = true
        if rules.bondLeft(profile, id) > 0 then return team, score, nil, nil end
    end
    local function eligible(id)
        local def = rules.chars[id]
        return type(id) == "string" and def and not def.test and profile.owned[id] ~= nil and
            not used[id] and rules.bondLeft(profile, id) > 0 and not call(rules.isAway, profile, id)
    end
    for _, id in ipairs(current) do
        if eligible(id) then guest = id end
    end
    if guest and not useBest then return copy(current), rules.score(base, current), guest, nil end
    if not guest then
        local best = -1
        for id in pairs(profile.owned) do
            if eligible(id) then
                local value = rules.power(base, id)
                if value > best then guest, best = id, value end
            end
        end
    end
    if not guest then return team, score, nil, nil end
    local slot = tonumber((tostring(slotLabel or ""):match("(%d+)")))
    local best, suggested = -1, nil
    for position = 1, #team do
        if not slot or slot > #team or slot == position then
            local variant = copy(team)
            variant[position] = guest
            local value = rules.score(base, variant)
            if value > best then suggested, best = variant, value end
        end
    end
    if not suggested then return team, score, nil, nil end
    if useBest then return rules.arrange(suggested), best, guest, nil end
    return suggested, best, guest, team
end

-- [984, 10677] Columns 183929, 26497. Saved roster and the conflict message for an occupied elemental slot.
function Data.slotStatus(profile, slot)
    slot = tonumber(slot) or 4
    local team = asTable(asTable(profile.teams)[slot])
    local result = {Slot = slot, Active = (tonumber(profile.teamSlot) or 1) == slot, Empty = #team == 0}
    result.Team = copy(team)
    if result.Active then
        result.Note = "team slot " .. slot .. " is the one in use"
    elseif result.Empty then
        result.Note = ("team slot %d is empty"):format(slot)
    else
        result.Note = ("team slot %d"):format(slot)
    end
    return result
end

-- [5963, 15918] Columns 133871, 125078. Per-element daily counts and team messages, without starting a battle.
function Data.elementProgress(profile, keys, rush, elements, pets)
    local result = {Keys = tonumber(call(pets.Eggs, profile, "ekey")) or 0, Bosses = {}}
    local missing, available
    for name, id in pairs(keys) do
        local wins = tonumber(call(rush.WinsLeft, profile, id, profile.day)) or 0
        local team = call(rush.TeamOf, profile, id)
        local valid = not not call(rush.TeamOk, profile, id, elements, team)
        local weak = asTable(asTable(rush.Bosses)[id]).weak
        local entry = {Id = id, WinsLeft = wins, Weak = weak, TeamOk = valid}
        if not valid then
            entry.Note = "no " .. tostring(weak) .. " team"
            if wins > 0 then missing = missing or entry.Note end
        elseif wins > 0 then
            available = true
        end
        result.Bosses[name] = entry
    end
    if not available and (missing or result.Keys == 0) then result.Note = missing or "done for today" end
    return result
end

-- [12973, 11674, 11816] Columns 97859, 114536, 261675. One row per item. Keep level, grade, ore, smith
-- reservations and duplicate counts separate. No inventory entries are removed.
function Data.gearProgress(profile, meta, targets, grades, targetGrade, reserveOre, gradeOf)
    local rows, worn, pending = {}, Data.worn(profile), {}
    for _, id in pairs(asTable(profile.smithPending)) do pending[tostring(id)] = true end
    local ore = (tonumber(profile.ore) or 0) - (tonumber(reserveOre) or 0)
    local maxLevel = tonumber(meta.GearMaxLevel) or 5
    local goal = indexOf(grades, targetGrade or "") or 2
    for id, gear in pairs(asTable(profile.gear)) do
        if type(gear) == "table" then
            local row = {
                Level = tonumber(gear.l) or 0, MaxLevel = maxLevel, WornBy = worn[id],
                Pending = pending[tostring(id)] == true, Target = not not asTable(targets)[id],
                Grade = Data.gradeIndex(gear, gradeOf, grades), GradeGoal = goal,
                ReforgeOre = tonumber(asTable(meta.ReforgeOre)[tonumber(gear.r) or 1]), Ore = ore
            }
            row.BelowGoal = row.Grade > goal
            row.EnoughOre = row.ReforgeOre ~= nil and ore >= row.ReforgeOre
            if row.Level < maxLevel then row.UpgradeCost = tonumber(call(meta.UpgradeCost, gear)) end
            if call(meta.BreakStep, gear) then
                row.BreakCost = tonumber(call(meta.BreakCost, gear)) or 0
                row.Duplicates = 0
                for _, other in pairs(asTable(call(meta.BreakDupes, profile, id))) do
                    if not asTable(targets)[other] then row.Duplicates = row.Duplicates + 1 end
                end
            end
            rows[id] = row
        end
    end
    return rows
end

-- [10843, 16197] Columns 122258, 80033. Durations use a strict greater-than comparison in both handlers.
-- The secret offer reserves its last second. Revive uses the entire duration.
function Data.offerStatus(offer, kind, profile, power, clock, suffixes)
    if type(offer) ~= "table" or type(offer.P) ~= "table" then return nil end
    local packet = offer.P
    local duration
    if kind == "secret" then duration = (tonumber(packet.timeout) or 25) - 1
    elseif kind == "revive" then duration = tonumber(packet.t) or 8
    else return nil end
    local remaining = duration - ((clock or os.clock()) - offer.At)
    local result = {Remaining = math.max(0, remaining), Expired = remaining < 0}
    if kind == "secret" then
        result.Recommended = tonumber(packet.rec) or 0
        if power then
            result.StrongEnough = power >= result.Recommended
            if not result.StrongEnough then
                result.Note = ("skipped one: needs %s power"):format(Data.short(result.Recommended, suffixes))
            end
        end
    else
        local left = tonumber(packet.left)
        result.Tokens = tonumber(asTable(profile).reviveTokens) or 0
        result.TokenLeft = result.Tokens > 0 and (left == nil or left > 0)
        result.TriesLeft = packet.tries == nil or (tonumber(packet.tries) or 0) > 0
        result.Raid = not not packet.raid
    end
    return result
end

-- [12703] Column 18552. Join-mode messages displayed while inspecting a party snapshot.
function Data.partyNote(raid, userId, leaderName)
    if raid.Party and not Data.isLeader(raid.Party, userId) then
        return ("in %s's party"):format(tostring(raid.Party.leaderName or "the leader")), true
    end
    local name = tostring(leaderName or "")
    local note = name == "" and "type the leader's name" or
        (raid.Found and "joining " .. name or ("waiting for %s's lobby"):format(name))
    return note, raid.Found ~= nil
end

-- [6381] Column 75072. Input is an already decoded list, kept local to this session.
function Data.nameList(values)
    local entries = {}
    for _, value in pairs(asTable(values)) do
        if (type(value) == "string" and value ~= "") or type(value) == "number" then
            entries[#entries + 1] = tostring(value)
        end
    end
    table.sort(entries, function(a, b) return a:lower() < b:lower() end)
    return entries
end

-- [8139] Column 109495. Match the name or the numeric ID in a caller-supplied roster.
function Data.listedPlayer(player, entries, flags)
    if not player or type(player.Name) ~= "string" then return false end
    if asTable(flags.TradeAcceptFrom)[player.Name] == true then return true end
    return flags.TradeUseWhitelist == true and (Data.findName(entries, player.Name) ~= nil
        or Data.findName(entries, tostring(player.UserId)) ~= nil)
end

-- [7184] Column 7178. Reconstruct just the displayed contents of a trade offer.
function Data.offerContents(offer)
    offer = asTable(offer)
    local result = {Eggs = {}, Gear = {}, Pets = {}}
    for _, stack in pairs(asTable(offer.eggs)) do
        if type(stack) == "table" and stack.k then result.Eggs[stack.k] = tonumber(stack.n) or 1 end
    end
    local function collect(items, ids)
        for _, item in pairs(asTable(items)) do
            if type(item) == "table" and item.id then ids[item.id] = true end
        end
    end
    collect(offer.gear, result.Gear)
    collect(offer.pets, result.Pets)
    return result
end

-- [15678] Column 172440. Read saved pages. The first page establishes a baseline without highlights.
function Data.recordListingPage(history, page, selected, options, clock)
    options = asTable(options)
    history.Known = history.Known or {}
    history.Seen = history.Seen or {}
    if page.closed then history.Note = "the auction house is closed" end
    local highlights, last = {}, nil
    for _, entry in ipairs(asTable(page.list)) do
        local row = Data.observeListing(history.Seen, entry, selected, false, options.labelOf,
            options.quantityOf, options.now, clock)
        last = row or last
        if type(entry) == "table" and entry.id then
            if row and history.Baseline and not history.Known[entry.id] then
                local text = "starts at " .. Data.short(tonumber(entry.next) or tonumber(entry.sp) or 0, options.suffixes)
                if tonumber(entry.bo) then text = text .. ", buy now " .. Data.short(entry.bo, options.suffixes) end
                highlights[#highlights + 1] = {
                    Kind = "Auction", Title = "New Listing", Colour = 4892927,
                    Name = Data.title(call(options.nameOf, entry.g) or row.Label), Text = text
                }
            end
            history.Known[entry.id] = true
        end
    end
    history.Baseline = true
    return highlights, last
end

-- [754] Column 4184. Bounded local queue, for highlights in a replay only.
function Data.queueHighlight(state, flags, event)
    if flags.WhEnabled ~= true or not Data.showHighlight(event, flags) then return false end
    state.Queue = state.Queue or {}
    if #state.Queue >= 30 then return false end
    state.Queue[#state.Queue + 1] = event
    return true
end

-- [16297] Column 158401. The report clock resets while reports are off. No timer is created.
function Data.reportDue(state, flags, clock)
    clock = clock or os.clock()
    if flags.WhEnabled ~= true or flags.WhReport ~= true then
        state.ReportAt = clock
        return false
    end
    local interval = math.max(tonumber(flags.WhReportMinutes) or 30, 5) * 60
    if clock - (state.ReportAt or 0) < interval then return false end
    state.ReportAt = clock
    return Data.queueHighlight(state, flags, {Kind = "Report"})
end

-- [10042] Column 127689. Only open guilds with room and a matching power requirement appear.
function Data.openGuilds(list, power)
    local result = {}
    for _, guild in pairs(asTable(list)) do
        if type(guild) == "table" and guild.mode == "open" and
            (tonumber(guild.count) or 0) < (tonumber(guild.cap) or 0) and
            (tonumber(guild.minPower) or 0) <= power then
            result[#result + 1] = guild
        end
    end
    table.sort(result, function(a, b)
        local left, right = tonumber(a.level) or 0, tonumber(b.level) or 0
        if left ~= right then return left > right end
        return (tonumber(a.count) or 0) > (tonumber(b.count) or 0)
    end)
    if #result == 0 then return result, "no open guild takes this power yet" end
    return result, nil
end

-- [3463, 4732] Columns 132141, 82846. Guild cache age, treasury permissions and inventory capacity.
function Data.treasuryStatus(profile, guildState, meta, rarities, clock)
    if not profile.guild or profile.guild == "" then return nil end
    local guild = asTable(guildState.View).guild
    local result = {
        Stale = (clock or os.clock()) - (tonumber(guildState.ViewAt) or 0) >= 90,
        Capacity = tonumber(call(meta.BagCap, profile)) or 100, Used = Data.gearCount(profile), Items = {}
    }
    result.Full = result.Used >= result.Capacity
    if type(guild) ~= "table" then return result end
    result.Allowed = guild.canTreasury ~= false
    if not result.Allowed then
        result.Note = "your guild rank cannot take shared gear"
        return result
    end
    for _, item in pairs(asTable(guild.treasury)) do
        local rarity = type(item) == "table" and asTable(meta.GearRarities)[tonumber(item.r) or 0]
        if rarity and item.i ~= nil and asTable(rarities)[Data.title(rarity.name)] then
            result.Items[#result.Items + 1] = item
        end
    end
    return result
end

-- [12119] Column 262695. The comparison ignores ordering. The power threshold is strictly above 2%.
function Data.rosterComparison(current, proposed, oldPower, newPower, guest)
    local changed = #current ~= #proposed
    for _, id in ipairs(proposed) do
        if not indexOf(current, id) then changed = true end
    end
    return {
        Different = changed, NewGuest = guest ~= nil and indexOf(current, guest) == nil,
        PowerGain = newPower - oldPower, AboveThreshold = newPower > oldPower * 1.02
    }
end

-- [15235] Column 122829. The two equipment slots are compared as a set before matching changes.
function Data.gearComparison(profile, fighter, first, second)
    local slots = asTable(asTable(profile.equip)[fighter])
    local missing, replaceable = {}, {}
    if first and first ~= "" then missing[first] = true end
    if second and second ~= "" then missing[second] = true end
    for slot = 1, 2 do
        local id = slots[slot] or ""
        if missing[id] then
            missing[id] = nil
        else
            replaceable[#replaceable + 1] = slot
        end
    end
    local signature = ("%d:%s"):format(Data.gearCount(profile), Data.teamText(Data.team(profile)))
    return missing, replaceable, signature
end

-- [13478, 14420] Columns 110779, 32261. Display the level gate, number of occupied slots and fee quote.
-- Auction.Start returns both a validated price and a reason when unavailable.
function Data.listingStatus(profile, auction, userId, row, goods, budget, suffixes)
    local result = {
        Open = call(auction.Open, profile, userId) == true, MinLevel = tonumber(auction.MinLevel) or 50,
        Used = count(asTable(profile.ah).out), Slots = tonumber(call(auction.Slots, profile)) or 1
    }
    if not result.Open then
        result.Note = ("the auction house opens at level %d"):format(result.MinLevel)
    elseif not row then
        result.Note = "pick an item and a start price"
    elseif result.Used >= result.Slots then
        result.Note = "listed, waiting for it to end"
    elseif not goods then
        result.Note = "nothing left to list"
    else
        local price, reason = Data.evaluate(nil, auction.Start, goods, row.Start)
        local label = tostring(row.Label or ""):gsub("^%[%a+%] ", "")
        local buy = tonumber(row.Buy) or 0
        result.Start = tonumber(price)
        if not result.Start then
            result.Note = label .. ": " .. tostring(reason or "price refused"):lower()
        elseif buy > 0 and buy <= result.Start then
            result.Note = label .. ": buy now must be above the start price"
        else
            result.Fee = tonumber(call(auction.Fee, result.Start, goods)) or 0
            if result.Fee > budget then
                result.Note = ("the listing fee is %s gems"):format(Data.short(result.Fee, suffixes))
            end
        end
    end
    return result
end

-- Session data. This constructor replaces the unavailable object wiring.
function Data.newSession()
    return {
        Rev = 0, Now = "waves", Since = 0, Last = {}, Tries = {}, Bench = {},
        Waves = {Cleared = 0, Gems = 0, Defeats = 0},
        Story = {Wins = 0, Losses = 0, Streak = {}, Bench = {}},
        Raid = {Wins = 0, Losses = 0, Streak = 0, Barred = {}, Auto = "Highest I Can Win"},
        Rush = {Best = 0, Clears = 0}, Elem = {Wins = 0}, Boss = {Fights = 0, WorldDamage = 0},
        Secret = {Fights = 0, Wins = 0}, Revive = {Used = 0},
        Summon = {Pulls = 0, Spent = 0, Got = {}, New = 0},
        Upgrade = {Levels = 0, Stars = 0, Awakened = 0, Crafted = 0},
        Gear = {Drops = 0, Equipped = 0, Upgraded = 0, Reforged = 0, Salvaged = 0, Crafted = 0, Broken = 0},
        Skill = {Spent = 0}, Crest = {Rolls = 0, Hits = 0}, Pet = {Hatched = 0, Fused = 0, Sold = 0},
        Guild = {Claims = 0, Taken = 0}, Tavern = {Sent = 0, Collected = 0}, Claim = {Count = 0},
        Trade = {Done = 0, Rev = 0, Asks = {}, Entries = {}},
        Market = {
            Market = {}, Seen = {}, Mine = {}, Won = {}, Got = {}, WonRev = 0,
            Wins = 0, Bids = 0, Buys = 0, Outbids = 0, Spent = 0, Sold = 0, Earned = 0, Listed = 0, Fees = 0
        }
    }
end

-- [5733] Column 106980. The observed handler counts only a drop packet with an item type.
function Data.recordDrop(gear, kind, event, gearDefs, rarities)
    local item = kind == "drop" and event.item or nil
    if type(item) ~= "table" or not item.t then return nil end
    gear.Drops = gear.Drops + 1
    local detail = Data.dropDetails(item, false, gearDefs, rarities)
    if detail then detail.Secret = nil end
    return detail
end

-- [12273] Column 95325. Elemental rush outcome.
function Data.recordElement(stats, event, bench, clock)
    if event.result == "win" then
        stats.Wins = stats.Wins + 1
    elseif event.key then
        Data.rest(bench, "erush:" .. tostring(event.key), 3600, "lost, resting", clock)
    end
end

-- [10640, 10842] Columns 25717, 180922. Expiry of the result display only.
function Data.expireResult(state, clock)
    local result = state.Result
    if result and (result.Kind == "erush" or result.Kind == "rush") and (clock or os.clock()) - result.At > 3 then
        state.Result = nil
        return true
    end
    return false
end

-- [102, 69] Columns 173449, 48479. Replay local event records. Returns false for an unknown event.
-- There is no network listener and no event is sent by this function.
function Data.recordEvent(state, kind, event, options, clock)
    event, options, clock = asTable(event), asTable(options), clock or os.clock()
    local detail
    local function finish(mode)
        state.Result = {Kind = mode, At = clock, P = event}
    end
    if kind == "state" then
        local mode, info = Data.battleMode(event)
        Data.setMode(state, mode, info, clock)
        state.Phase = event.state
        if mode == "waves" and event.wave then state.Wave = event.wave end
        if event.state == "fight" then state.Result = nil end
    elseif kind == "wave" then
        if state.Now == "waves" and event.wave and not event.story then state.Wave = event.wave end
    elseif kind == "cleared" then
        state.Tries[state.Now] = nil
        Data.recordWave(state.Waves, event)
    elseif kind == "defeat" then
        state.Waves.Defeats = state.Waves.Defeats + 1
    elseif kind == "storyend" then
        finish("story")
        Data.recordStory(state.Story, event)
    elseif kind == "rushwin" then
        state.Rush.Choice = {At = clock, P = event}
    elseif kind == "rushend" then
        finish("rush")
        Data.recordRush(state.Rush, event)
        if event.result == "lose" then
            Data.rest(state.Bench, "rush", 1800, ("fell at boss %s, resting"):format(tostring(event.reached)), clock)
        end
    elseif kind == "raidend" then
        finish("raid")
        Data.recordRaid(state.Raid, event, options.adaptive, clock)
        detail = {
            item = Data.dropDetails(event.item, false, options.gearDefs or {}, options.gearRarities or {}),
            secret = Data.dropDetails(event.secret, true, options.gearDefs or {}, options.gearRarities or {})
        }
    elseif kind == "erushend" then
        finish("erush")
        Data.recordElement(state.Elem, event, state.Bench, clock)
    elseif kind == "gbossend" then
        finish(event.world == true and "wboss" or "gboss")
        Data.recordBossFight(state.Boss, event, clock)
        if event.world ~= true then Data.invalidateGuildView(state.Guild) end
    elseif kind == "worldboss" then
        Data.recordWorldEvent(state.Boss, state.Last, event, clock)
    elseif kind == "secret" then
        Data.recordOffer(state.Secret, event, false, clock)
    elseif kind == "secretend" then
        Data.recordFight(state.Secret, event)
    elseif kind == "rvoffer" then
        Data.recordOffer(state.Revive, event, true, clock)
    elseif kind == "drop" or kind == "loot" then
        detail = Data.recordDrop(state.Gear, kind, event, options.gearDefs or {}, options.gearRarities or {})
    elseif kind == "auction" then
        Data.recordMarket(state.Market, event, options)
    else
        return false
    end
    state.Rev = state.Rev + 1
    return true, detail
end

-- [14593] Column 84204. Read-only dashboard. No flags here start an action.
-- The original display closed over 31 objects. They are passed here as a profile,
-- a session from newSession(), and an optional view containing labels or definitions.
function Data.dashboard(profile, state, view)
    view = asTable(view)
    local flags, modules, catalog = asTable(view.flags), asTable(view.modules), asTable(view.catalog)
    local summary, now, info = {}, view.now or os.time(), asTable(state.Info)
    local waves, raid, story = state.Waves, state.Raid, state.Story
    local gear, summon, market = state.Gear, state.Summon, state.Market
    local function short(n) return Data.short(n, view.suffixes or {""}) end
    local function lines(...)
        local result = {}
        for index = 1, select("#", ...) do
            local value = select(index, ...)
            if value and value ~= "" then result[#result + 1] = tostring(value) end
        end
        return table.concat(result, "\n")
    end
    local function pill(name, text, kind)
        summary[name .. "Pill"], summary[name .. "Kind"] = text, kind
    end
    -- Fallback for status colours when the original display callback is missing.
    local function status(name, mode, enabled, note, waitText)
        if state.Now == mode then
            pill(name, "running", "running")
        elseif not enabled then
            pill(name, "off", "idle")
        elseif note then
            pill(name, note, "warning")
        else
            pill(name, waitText or "ready", "info")
        end
    end

    local modeText = view.doing or asTable(view.names)[state.Now] or state.Now
    pill("Brain", modeText, "running")
    summary.ModeNote = lines(
        state.Now == "waves" and ("Wave %s, best %s"):format(tostring(state.Wave or "?"), tostring(profile.best or "?")),
        view.wanted and view.wanted ~= state.Now and ("Next: " .. (asTable(view.names)[view.wanted] or view.wanted)),
        view.note, ("%d waves cleared, %s gems from waves"):format(waves.Cleared, short(waves.Gems)))
    status("Story", "story", flags.AutoStory, story.Note)
    local storyText
    if state.Now == "story" and info.stage and modules.Story then
        storyText = "Playing " .. Data.stageLabel(info.stage, info.diff or 1, modules.Story)
    elseif view.nextStageLabel then
        storyText = "Next: " .. view.nextStageLabel
    end
    summary.StoryNote = lines(storyText, ("%d won, %d lost"):format(story.Wins, story.Losses))
    status("Raid", "raid", flags.AutoRaid, raid.Note)
    summary.RaidNote = ("%d won, %d lost"):format(raid.Wins, raid.Losses)
    local remaining = Data.rushRestLeft(profile, asTable(modules.BossRush), now)
    status("Rush", "rush", flags.AutoRush, state.Rush.Note, remaining > 0 and "ready in " .. Data.duration(remaining))
    if state.Now == "rush" and info.idx then
        summary.RushPill = ("boss %s / %s"):format(tostring(info.idx), tostring(info.of or "?"))
    end
    status("Elem", "erush", flags.AutoElem, state.Elem.Note)
    local world, waitText = asTable(modules.WorldBoss)
    if call(world.Up, now) ~= true then
        local seconds = tonumber(call(world.NextIn, now))
        waitText = seconds and "spawns in " .. Data.duration(seconds) or "not up"
    end
    status("World", "wboss", flags.AutoWorldBoss, state.Boss.Note, waitText)
    local noGuild = (profile.guild or "") == ""
    status("GuildBoss", "gboss", flags.AutoGuildBoss, noGuild and "no guild" or state.Boss.GuildNote)
    summary.BattleNote = lines(
        state.Secret.Fights > 0 and ("Secret bosses: %d of %d won"):format(state.Secret.Wins, state.Secret.Fights),
        state.Secret.Note, state.Revive.Used > 0 and ("%d revive tokens used"):format(state.Revive.Used))

    local defs = asTable(modules.Defs)
    if not flags.AutoSummon and not flags.AutoFreeSummon then
        pill("Summon", "off", "idle")
    elseif summon.Note then
        pill("Summon", summon.Note, "warning")
    elseif flags.AutoSummon then
        pill("Summon", "summoning", "running")
    else
        local free = tonumber(call(defs.FreeLeft, profile, now)) or 0
        pill("Summon", free > 0 and "free in " .. Data.duration(free) or "free summon ready", "info")
    end
    summary.SummonNote = lines(
        ("%d summons, %d new, %s gems spent"):format(summon.Pulls, summon.New, short(summon.Spent)),
        summon.Best and "Best: " .. summon.Best.Text,
        "Pity " .. tostring(call(defs.PityOf, profile) or 0) .. " / " .. tostring(defs.StandardPity or "?"))
    local up, skill = state.Upgrade, state.Skill
    summary.UpNote = ("%d levels, %d stars, %d awakened"):format(up.Levels, up.Stars, up.Awakened)
    if up.Crafted > 0 then summary.UpNote = summary.UpNote .. (", %d Mythic crafts"):format(up.Crafted) end
    if not flags.AutoSkillTree then
        pill("Skill", "off", "idle")
    elseif skill.Note then
        pill("Skill", skill.Note, "warning")
    else
        pill("Skill", ("spending (%d points)"):format(skill.Spent), "running")
    end
    summary.SkillNote = ("%d skill points spent"):format(skill.Spent)
    summary.StatMode, summary.StatPower = modeText, short(view.power or profile.power)
    summary.StatGems, summary.StatBest = short(profile.gems), tostring(profile.best or 0)
    summary.StatSummons = tostring(summon.Pulls)
    local bondText, training
    if flags.AutoBond and modules.Bond then
        local bond = modules.Bond
        local focus = call(bond.Focus, profile, Data.team(profile))
        local maxed = tonumber(call(bond.MaxCount, profile)) or 0
        if focus and bond.Need then
            local left, total = Data.bondRemaining(profile, focus, bond)
            bondText = ("Bond: %s %d / %d, %d maxed"):format(Data.fighterName(focus, defs.Chars or {}), total - left, total, maxed)
        else
            bondText = ("Bond: team is maxed, %d maxed"):format(maxed)
        end
    end
    if flags.UpgradeWho == "Best Potential" and view.prospects then
        local names = {}
        for _, id in ipairs(view.prospects) do names[#names + 1] = Data.fighterName(id, defs.Chars or {}) end
        training = "Training: " .. table.concat(names, ", ")
    end
    summary.TeamNote = lines("Power " .. summary.StatPower, view.teamNote, bondText, training)
    summary.GearNote = lines(
        ("%d equipped, %d upgraded, %d reforge rolls"):format(gear.Equipped, gear.Upgraded, gear.Reforged),
        ("%d salvaged, %d crafted, %d drops"):format(gear.Salvaged, gear.Crafted, gear.Drops),
        ("Bag %d / %s"):format(Data.gearCount(profile), tostring(call(asTable(modules.Meta).BagCap, profile) or "?")),
        gear.Broken > 0 and ("%d limit breaks"):format(gear.Broken), gear.Note)
    summary.CrestNote = lines(("%d rolls, %d hits, %s tokens"):format(state.Crest.Rolls, state.Crest.Hits,
        tostring(profile.crestTokens or 0)), flags.AutoCrest and state.Crest.Note)
    summary.PetNote = lines(("%d hatched, %d fused, %d sold"):format(state.Pet.Hatched, state.Pet.Fused, state.Pet.Sold), state.Pet.Note)
    local mealText = "No meal active"
    if type(asTable(modules.Ramen).Meal) == "function" then
        local ok, meal, seconds = pcall(modules.Ramen.Meal, profile, now)
        if ok and type(meal) == "table" then mealText = Data.title(meal.name) .. ", " .. Data.duration(seconds) .. " left" end
    end
    summary.FoodNote = lines(mealText, (flags.AutoEat or flags.AutoCook) and view.foodNote)
    local guild = state.Guild
    if noGuild then
        pill("Guild", flags.AutoJoinGuild and "looking for a guild" or "none", flags.AutoJoinGuild and "info" or "idle")
    else
        local details = asTable(guild.View).guild
        pill("Guild", details and Data.title(details.name or "joined") or "joined", "success")
    end
    summary.GuildNote = lines(guild.Note, not noGuild and ("%d claimed, %s guild tokens"):format(
        guild.Claims, tostring(call(asTable(modules.TokenShop).Coins, profile, "guild") or 0)),
        Data.selection(flags, "GuildShopItems") and view.shopNote,
        Data.selection(flags, "GuildTakeRarities") and (guild.TakeNote or ("%d shared gear taken"):format(guild.Taken)))
    summary.TavernNote = lines(("%d sent, %d collected"):format(state.Tavern.Sent, state.Tavern.Collected),
        flags.AutoTavern and state.Tavern.Note)
    summary.ClaimNote = lines(("%d claimed"):format(state.Claim.Count), state.Claim.Note, flags.AutoCodes and state.Claim.CodeNote)

    -- Extra summary rows reuse the recovered checks when definitions are supplied.
    local meta = asTable(modules.Meta)
    if type(meta.Missions) == "table" or type(meta.Milestones) == "table" then
        local quests = Data.questProgress(profile, meta, view.today)
        local function ready(rows)
            local total = 0
            for _, row in ipairs(rows) do if row.Ready then total = total + 1 end end
            return total
        end
        summary.ClaimNote = lines(summary.ClaimNote,
            ("%d missions ready, %d milestones ready"):format(ready(quests.Missions), ready(quests.Milestones)),
            quests.Bonus and "Daily bonus ready")
    end
    local guildProgress = Data.guildProgress(guild.View)
    if guildProgress and not noGuild then
        summary.GuildNote = lines(summary.GuildNote, ("%d guild quests ready, %d milestones ready"):format(
            #guildProgress.Quests, #guildProgress.Milestones))
    end
    if type(modules.Tavern) == "table" then
        local runs = Data.tavernStatus(profile, modules.Tavern, now)
        if runs then
            summary.TavernNote = lines(summary.TavernNote,
                ("%d / %d slots in use, %d finished"):format(runs.Active, runs.Limit, #runs.Finished))
        end
    end

    local selected = Data.marketSelection(flags.AhItems, catalog.AhItem or {})
    if not flags.AhAutoBid and not flags.AhAutoBuy and not flags.AhAlertNew then
        pill("Ah", "off", "idle")
    elseif market.Note then
        pill("Ah", market.Note, "warning")
    else
        pill("Ah", ("watching %d items"):format(#selected), "running")
    end
    local _, held, bidCount = Data.marketBalance(profile, flags, view.units or {}, view.labelOf, view.quantityOf)
    summary.AhNote = ("%d bids, %d won, %d bought, %d outbid\n%s gems spent, %s gems in %d bids"):format(
        market.Bids, market.Wins, market.Buys, market.Outbids, short(market.Spent), short(held), bidCount)
    local quotes = {}
    for index = 1, math.min(#selected, 10) do
        local label = selected[index]
        local row = market.Market[label]
        local limit = Data.marketLimits(label, view.rules or {}, flags, view.units or {})
        local name = label:gsub("^%[%a+%] ", "")
        local price = "none seen"
        if row then
            price = ("low %s%s, %d listed"):format(row.Low and short(row.Low) or "-",
                row.Buy and ", buy now " .. short(row.Buy) or "", row.Count)
        end
        quotes[#quotes + 1] = ("%d. %s: %s, limit %s"):format(index, name, price, limit > 0 and short(limit) or "none")
    end
    summary.AhMarket = table.concat(quotes, "\n")
    summary.AhWonRows, summary.AhWonRev = {}, market.WonRev
    for _, row in ipairs(market.Won) do
        table.insert(summary.AhWonRows, {row.Item, row.Qty, row.Paid and short(row.Paid) or "?",
            row.Market and short(row.Market) or "-", row.When})
    end
    if not flags.AhAutoList then
        pill("AhSell", "off", "idle")
    elseif market.SellNote then
        pill("AhSell", market.SellNote, "info")
    else
        pill("AhSell", "listing", "running")
    end
    local sales = {("%d listed, %d sold, %s gems earned, %s in fees"):format(
        market.Listed, market.Sold, short(market.Earned), short(market.Fees))}
    for _, listing in pairs(asTable(asTable(profile.ah).out)) do
        if type(listing) == "table" and type(listing.g) == "table" then
            local left = (tonumber(listing.exp) or now) - now
            local name = Data.title(call(asTable(modules.Auction).Name, listing.g) or "?")
            table.insert(sales, ("%s: %s, %d bids, %s"):format(name, short(listing.cur or listing.sp),
                tonumber(listing.nb) or 0, left > 0 and "ends in " .. Data.duration(left) or "settling"))
        end
    end
    summary.AhSellNote = table.concat(sales, "\n")
    summary.AhRuleRows, summary.AhSellRows = {}, {}
    for name, rule in pairs(asTable(view.rules)) do
        if type(rule) == "table" then
            table.insert(summary.AhRuleRows, {name, rule.Limit and short(rule.Limit) or "-",
                tostring(rule.Most or "-"), tostring(rule.Min or "-")})
        end
    end
    for name, rule in pairs(asTable(view.sellRules)) do
        if type(rule) == "table" then
            table.insert(summary.AhSellRows, {name, short(rule.Start), rule.Buy and short(rule.Buy) or "-", tostring(rule.Qty or 1)})
        end
    end
    local function byName(a, b) return a[1] < b[1] end
    table.sort(summary.AhRuleRows, byName)
    table.sort(summary.AhSellRows, byName)

    local trade = state.Trade
    if not flags.TradeAutoSend and not flags.TradeAutoAccept and not trade.Role and not trade.Once then
        pill("Trade", trade.Note or "off", "idle")
    elseif trade.Live and trade.Role then
        pill("Trade", trade.Note or "trading", "running")
    else
        pill("Trade", trade.Note or "waiting", "info")
    end
    summary.TradeNote = ("%d trades done"):format(trade.Done)
    local picked = count(Data.selection(flags, "TradeAcceptFrom"))
    summary.TradeAccept = flags.TradeAutoAccept and ("accepting from %d picked%s"):format(picked,
        flags.TradeUseWhitelist and " and the whitelist" or "") or ""
    summary.TradeWhitelist = ("%d listed%s"):format(#trade.Entries, trade.ListNote and "   " .. trade.ListNote or "")
    return summary
end

local sections = {
    {"Overview", {
        {"Left", "Session", "Brain", "ModeNote"},
        {"Left", "Story", "Story", "StoryNote"},
        {"Right", "Fighters", nil, "TeamNote", "UpNote"},
        {"Right", "Summons", "Summon", "SummonNote"}
    }},
    {"Battles", {
        {"Left", "Raids", "Raid", "RaidNote"},
        {"Left", "Boss rush", "Rush", "BattleNote"},
        {"Right", "Elemental rush", "Elem"},
        {"Right", "World boss", "World"},
        {"Right", "Guild boss", "GuildBoss"}
    }},
    {"Inventory", {
        {"Left", "Gear", nil, "GearNote"},
        {"Left", "Crests", nil, "CrestNote"},
        {"Right", "Pets", nil, "PetNote"},
        {"Right", "Skill tree", "Skill", "SkillNote"},
        {"Right", "Meals", nil, "FoodNote"}
    }},
    {"Community", {
        {"Left", "Guild", "Guild", "GuildNote"},
        {"Left", "Tavern", nil, "TavernNote"},
        {"Right", "Trade", "Trade", "TradeNote", "TradeAccept", "TradeWhitelist"},
        {"Right", "Claims", nil, "ClaimNote"}
    }},
    {"Market", {
        {"Left", "Auctions", "Ah", "AhNote", "AhMarket"},
        {"Right", "Listings", "AhSell", "AhSellNote"}
    }}
}

local reports = {}
local function report(tab,title,render)
    Hub:Section(tab,title)
    local write = Hub:Report(tab)
    table.insert(reports,function(summary) write(render(summary)) end)
end

report("Overview","Profile",function(s)
    local lines = {}
    for _,name in ipairs({"Mode","Power","Gems","Best","Summons"}) do
        table.insert(lines,name.."   "..tostring(s["Stat"..name] or "-"))
    end
    return table.concat(lines,"\n")
end)
for _,section in ipairs(sections) do
    for _,entry in ipairs(section[2]) do
        report(section[1],entry[2],function(s)
            local lines = {}
            if entry[3] then
                table.insert(lines,"Status   "..tostring(s[entry[3].."Pill"] or "-"))
            end
            for i=4,6 do
                local value = entry[i] and s[entry[i]]
                if value and value~="" then table.insert(lines,tostring(value)) end
            end
            return #lines>0 and table.concat(lines,"\n") or "No data yet"
        end)
    end
end
local function ledger(title,key,columns)
    report("History",title,function(s)
        local lines = {}
        for _,row in ipairs(s[key] or {}) do
            local cells = {}
            for i,name in ipairs(columns) do
                cells[i]=name.." "..tostring(row[i] or "-")
            end
            table.insert(lines,table.concat(cells,"  |  "))
        end
        return #lines>0 and table.concat(lines,"\n\n") or "No records yet"
    end)
end
ledger("Won","AhWonRows",{"Item","Qty","Paid","Market","When"})
ledger("Limits","AhRuleRows",{"Item","Limit","Most","Min"})
ledger("Listings","AhSellRows",{"Item","Start","Buy","Qty"})

Hub.Data,Hub.Session = Data,Data.newSession()
Hub.Profile,Hub.View = {},{}
function Hub:Refresh()
    local summary = Data.dashboard(self.Profile,self.Session,self.View)
    for _,update in ipairs(reports) do update(summary) end
    self:Preview()
    return summary
end
function Hub:SetProfile(profile,view)
    self.Profile=asTable(profile)
    if view then self.View=asTable(view) end
    return self:Refresh()
end
function Hub:RecordEvent(kind,event,options)
    local result=Data.recordEvent(self.Session,kind,event,options)
    self:Refresh()
    return result
end

-- Local settings adapted from Stizzyyy · https://rscripts.net/@Stizzyyy (free and keyless)
local S = {
	-- play
	AutoSpecials = false, SpeedPick = "Fastest unlocked", WaveReset = 0, LowFx = false, GearAb = false,
	Queue = false, Order = "WorldBoss,GuildBoss,BossRush,Raid,ElemRush,Arena,Dungeon,Story",
	Story = "Off", StoryDiff = "Auto", StoryStage = 1, PowerGate = 80,
	Retry = true, RestAfter = 3, RestMins = 10,
	Revive = false, ReviveKeep = 0, ReviveMax = 5,
	-- bosses
	Raid = false, RaidBoss = "First unlocked", RaidDiff = "NORMAL",
	Rush = false, RushPick = "First", RushBank = 0,
	Elem = false, ElemBoss = "Any",
	WB = false, GBoss = false, SecretFight = false, SecretPower = true,
	Arena = false, ArenaMax = 110,
	Dungeon = false, DungeonDiff = 1,
	-- summon
	Summon = false, Banner = "Standard", Tier = "Normal", Batch = 10, GemReserve = 5000, SummonMax = 0, StopMythic = true, Want = "",
	FreeSummon = false, SkipAnim = false, GemCap = 0,
	-- heroes
	BestTeam = false, TeamMode = "Meta (2 front, healer, damage)", SwapLevel = 0,
	AutoLevel = false, LevelWho = "Team", TargetLevel = 0, LevelOrder = "Lowest first",
	Awaken = false, Dupes = false, Medals = false, Bond = false, Skill = false, SkillPath = "Branch 1 first",
	ScrollKeep = 0,
	-- gear
	EquipGear = false, UpgradeGear = false, UpgradeMin = 1, Reforge = false, ReforgeTier = 3, Salvage = false, SalvageMax = 1, OreKeep = 0,
	Crests = false, CrestRarity = 3, CrestKeep = 0,
	-- pets
	Hatch = false, EggKeep = 0, HatchBatch = 1, Beast = false, EquipPet = false, Fuse = false, SellPets = false, KeepPets = 2, KeepShiny = true,
	-- ramen
	Cook = false, Meal = "", MealKeep = 1, Eat = false,
	-- guild + tavern
	GuildDaily = false, Donate = 0, GuildClaims = false, GuildShop = false, GuildShopItems = "ekey,scroll,ore,crest,egg", TokenKeep = 0,
	JoinGuild = false, GuildId = "", Tavern = false, TavernMax = 24, ProtectTeam = true,
	-- rewards
	Claims = false, LootBags = false, Codes = "", ArenaShop = false, ArenaShopItems = "gems,scroll,crest,egg,mtoken", Gifts = false, Tutorial = false,
}
Hub.Options=S
Hub.Paused=false
Hub:Section("Main","Plan preview")
local display=Hub:Report("Main")
local modes={WorldBoss="WB",GuildBoss="GBoss",BossRush="Rush",Raid="Raid",ElemRush="Elem",Arena="Arena",Dungeon="Dungeon",Story="Story"}
function Hub:Preview()
    local queue,seen={},{}
    for name in S.Order:gmatch("[%w_]+") do
        local key=modes[name]
        if key and not seen[key] and S[key] and S[key]~="Off" then
            table.insert(queue,name)
            seen[key]=true
        end
    end
    local budget=math.max(0,(tonumber(self.Profile.gems) or 0)-S.GemReserve)
    if S.GemCap>0 then budget=math.min(budget,S.GemCap) end
    local plan=self.Paused and "Paused" or not S.Queue and "Off" or #queue==0 and "No modes selected" or table.concat(queue," > ")
    display("Local settings only. No game actions are sent.\nQueue   "..plan.."\nGem budget before spending   "..budget)
    return plan,budget
end
function Hub:SetPaused(value)
    self.Paused=value==true
    self:Preview()
end
local function change(key)
    return function(value)
        S[key]=value
        Hub:Preview()
        if Hub.OnOptionChanged then Hub:OnOptionChanged(key,value) end
    end
end

Hub:Section("Play","Local settings")
Hub:Report("Play")("Configure your script here. These options do not run game actions.")
Hub:Section("Play","Battle")
Hub:Toggle("Play","Auto specials",S.AutoSpecials,change("AutoSpecials"))
Hub:Textbox("Play","Battle speed","Enter value",S.SpeedPick,change("SpeedPick"))
Hub:Toggle("Play","Auto gear abilities",S.GearAb,change("GearAb"))
Hub:Toggle("Play","Reduce battle effects",S.LowFx,change("LowFx"))
Hub:Slider("Play","Wave reset farm (0 = off)",0,500,S.WaveReset,change("WaveReset"),5)
Hub:Section("Play","Mode queue")
Hub:Report("Play")("Order names: "..S.Order)
Hub:Toggle("Play","Run the mode queue",S.Queue,change("Queue"))
Hub:Textbox("Play","Order","Enter value",S.Order,change("Order"))
Hub:Section("Play","Story")
Hub:Dropdown("Play","Auto story",{"Off", "Progress", "Repeat"},S.Story,change("Story"))
Hub:Textbox("Play","Difficulty","Enter value",S.StoryDiff,change("StoryDiff"))
Hub:Slider("Play","Repeat stage",1,65,S.StoryStage,change("StoryStage"),1)
Hub:Slider("Play","Power gate (%)",0,150,S.PowerGate,change("PowerGate"),5)
Hub:Section("Play","Defeats")
Hub:Toggle("Play","Retry on defeat",S.Retry,change("Retry"))
Hub:Slider("Play","Rest after losses in a row (0 = never)",0,10,S.RestAfter,change("RestAfter"),1)
Hub:Slider("Play","Rest for (minutes)",1,60,S.RestMins,change("RestMins"),1)
Hub:Toggle("Play","Use revive tokens",S.Revive,change("Revive"))
Hub:Slider("Play","Keep revive tokens",0,50,S.ReviveKeep,change("ReviveKeep"),1)
Hub:Slider("Play","Revives per session",1,50,S.ReviveMax,change("ReviveMax"),1)

Hub:Section("Bosses","Local settings")
Hub:Report("Bosses")("Configure your script here. These options do not run game actions.")
Hub:Section("Bosses","Raid")
Hub:Toggle("Bosses","Auto solo raid",S.Raid,change("Raid"))
Hub:Textbox("Bosses","Raid boss","Enter value",S.RaidBoss,change("RaidBoss"))
Hub:Textbox("Bosses","Difficulty","Enter value",S.RaidDiff,change("RaidDiff"))
Hub:Section("Bosses","Boss rush")
Hub:Toggle("Bosses","Auto boss rush",S.Rush,change("Rush"))
Hub:Textbox("Bosses","Rush","Enter value",S.RushPick,change("RushPick"))
Hub:Slider("Bosses","Bank after boss (0 = never)",0,20,S.RushBank,change("RushBank"),1)
Hub:Section("Bosses","Elemental rush")
Hub:Toggle("Bosses","Auto elemental rush",S.Elem,change("Elem"))
Hub:Textbox("Bosses","Elemental boss","Enter value",S.ElemBoss,change("ElemBoss"))
Hub:Section("Bosses","Other bosses")
Hub:Toggle("Bosses","Auto world boss",S.WB,change("WB"))
Hub:Toggle("Bosses","Auto guild boss",S.GBoss,change("GBoss"))
Hub:Toggle("Bosses","Auto fight secret bosses",S.SecretFight,change("SecretFight"))
Hub:Toggle("Bosses","Secret boss power check",S.SecretPower,change("SecretPower"))
Hub:Section("Bosses","PvP + dungeon")
Hub:Toggle("Bosses","Auto arena",S.Arena,change("Arena"))
Hub:Slider("Bosses","Max opponent power (% of yours)",50,200,S.ArenaMax,change("ArenaMax"),5)
Hub:Toggle("Bosses","Auto dungeon (solo)",S.Dungeon,change("Dungeon"))
Hub:Slider("Bosses","Dungeon difficulty",1,5,S.DungeonDiff,change("DungeonDiff"),1)

Hub:Section("Summon","Local settings")
Hub:Report("Summon")("Configure your script here. These options do not run game actions.")
Hub:Section("Summon","Auto summon")
Hub:Toggle("Summon","Auto summon",S.Summon,change("Summon"))
local cachedDefs
local function summonChoices(isBanner)
    local names={isBanner and "Standard" or "Normal"}
    local seen={[names[1]]=true}
    if not cachedDefs and game then
        local shared=game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
        local module=shared and shared:FindFirstChild("Defs")
        if module and module:IsA("ModuleScript") then
            local ok,result=pcall(require,module)
            if ok and type(result)=="table" then cachedDefs=result end
        end
    end
    local defs=cachedDefs or {}
    local rows=defs[isBanner and "Banners" or "SummonTiers"]
    for _,row in ipairs(asTable(rows)) do
        if type(row)=="table" and type(row.name)=="string" and row.name~="" and not seen[row.name] then
            local include=row.cost
            if isBanner then
                local ok,live=pcall(defs.BannerLive,row,math.floor(workspace:GetServerTimeNow()))
                include=ok and live
            end
            if include then
                names[#names+1]=row.name
                seen[row.name]=true
            end
        end
    end
    return names
end
Hub:Dropdown("Summon","Banner",function() return summonChoices(true) end,S.Banner,change("Banner"))
Hub:Dropdown("Summon","Summon tier",function() return summonChoices(false) end,S.Tier,change("Tier"))
Hub:Dropdown("Summon","Batch",{1, 10, 50},S.Batch,change("Batch"))
Hub:Slider("Summon","Keep at least (gems)",0,1000000,S.GemReserve,change("GemReserve"),1000)
Hub:Slider("Summon","Summons per session (0 = no limit)",0,5000,S.SummonMax,change("SummonMax"),10)
Hub:Toggle("Summon","Stop after a new mythic",S.StopMythic,change("StopMythic"))
Hub:Textbox("Summon","Stop when I own","Enter value",S.Want,change("Want"))
Hub:Section("Summon","Other")
Hub:Toggle("Summon","Auto free summon",S.FreeSummon,change("FreeSummon"))
Hub:Toggle("Summon","Skip summon animation",S.SkipAnim,change("SkipAnim"))
Hub:Slider("Summon","Gem cap for all auto-spenders (0 = none)",0,5000000,S.GemCap,change("GemCap"),5000)

Hub:Section("Heroes","Local settings")
Hub:Report("Heroes")("Configure your script here. These options do not run game actions.")
Hub:Section("Heroes","Team")
Hub:Toggle("Heroes","Auto best team",S.BestTeam,change("BestTeam"))
Hub:Dropdown("Heroes","Team style",{"Meta (2 front, healer, damage)", "Strongest now"},S.TeamMode,change("TeamMode"))
Hub:Slider("Heroes","New pulls join at level % (0 = straight away)",0,100,S.SwapLevel,change("SwapLevel"),5)
Hub:Section("Heroes","Levels")
Hub:Toggle("Heroes","Auto level with scrolls",S.AutoLevel,change("AutoLevel"))
Hub:Dropdown("Heroes","Who",{"Team", "All owned"},S.LevelWho,change("LevelWho"))
Hub:Dropdown("Heroes","Order",{"Lowest first", "Highest first"},S.LevelOrder,change("LevelOrder"))
Hub:Slider("Heroes","Target level (0 = max)",0,80,S.TargetLevel,change("TargetLevel"),1)
Hub:Slider("Heroes","Keep scrolls of each size",0,100,S.ScrollKeep,change("ScrollKeep"),1)
Hub:Section("Heroes","Growth")
Hub:Toggle("Heroes","Auto awaken",S.Awaken,change("Awaken"))
Hub:Toggle("Heroes","Auto craft medals",S.Medals,change("Medals"))
Hub:Toggle("Heroes","Auto apply duplicates",S.Dupes,change("Dupes"))
Hub:Toggle("Heroes","Auto bond focus",S.Bond,change("Bond"))
Hub:Toggle("Heroes","Auto skill points",S.Skill,change("Skill"))
Hub:Dropdown("Heroes","Skill path",{"Branch 1 first", "Balanced"},S.SkillPath,change("SkillPath"))

Hub:Section("Gear","Local settings")
Hub:Report("Gear")("Configure your script here. These options do not run game actions.")
Hub:Section("Gear","Equip + upgrade")
Hub:Toggle("Gear","Auto equip best gear",S.EquipGear,change("EquipGear"))
Hub:Toggle("Gear","Auto upgrade worn gear",S.UpgradeGear,change("UpgradeGear"))
Hub:Slider("Gear","Upgrade from rarity",1,6,S.UpgradeMin,change("UpgradeMin"),1)
Hub:Toggle("Gear","Auto reforge worn gear",S.Reforge,change("Reforge"))
Hub:Slider("Gear","Reforge target grade",1,6,S.ReforgeTier,change("ReforgeTier"),1)
Hub:Slider("Gear","Keep ore",0,100000,S.OreKeep,change("OreKeep"),100)
Hub:Section("Gear","Spare gear")
Hub:Toggle("Gear","Auto salvage spares",S.Salvage,change("Salvage"))
Hub:Slider("Gear","Salvage up to rarity",1,6,S.SalvageMax,change("SalvageMax"),1)
Hub:Section("Gear","Crests")
Hub:Toggle("Gear","Auto roll crests",S.Crests,change("Crests"))
Hub:Slider("Gear","Target crest rarity",1,6,S.CrestRarity,change("CrestRarity"),1)
Hub:Slider("Gear","Keep crest tokens",0,10000,S.CrestKeep,change("CrestKeep"),10)

Hub:Section("Pets","Local settings")
Hub:Report("Pets")("Configure your script here. These options do not run game actions.")
Hub:Section("Pets","Eggs")
Hub:Toggle("Pets","Auto hatch eggs",S.Hatch,change("Hatch"))
Hub:Slider("Pets","Hatch per go",1,50,S.HatchBatch,change("HatchBatch"),1)
Hub:Slider("Pets","Keep eggs",0,500,S.EggKeep,change("EggKeep"),1)
Hub:Toggle("Pets","Auto hatch beast eggs",S.Beast,change("Beast"))
Hub:Section("Pets","Pets")
Hub:Toggle("Pets","Auto equip best pet",S.EquipPet,change("EquipPet"))
Hub:Toggle("Pets","Auto fuse spare copies",S.Fuse,change("Fuse"))
Hub:Toggle("Pets","Auto sell extra pets",S.SellPets,change("SellPets"))
Hub:Slider("Pets","Keep copies per species",1,10,S.KeepPets,change("KeepPets"),1)
Hub:Toggle("Pets","Protect shiny pets",S.KeepShiny,change("KeepShiny"))
Hub:Section("Pets","Ramen")
Hub:Textbox("Pets","Meal","Enter value",S.Meal,change("Meal"))
Hub:Toggle("Pets","Auto cook",S.Cook,change("Cook"))
Hub:Slider("Pets","Keep cooked",1,20,S.MealKeep,change("MealKeep"),1)
Hub:Toggle("Pets","Auto eat",S.Eat,change("Eat"))

Hub:Section("Guild","Local settings")
Hub:Report("Guild")("Configure your script here. These options do not run game actions.")
Hub:Section("Guild","Guild")
Hub:Toggle("Guild","Auto join a guild",S.JoinGuild,change("JoinGuild"))
Hub:Textbox("Guild","Preferred guild ID","Enter value",S.GuildId,change("GuildId"))
Hub:Toggle("Guild","Daily check-in + donation",S.GuildDaily,change("GuildDaily"))
Hub:Dropdown("Guild","Daily donation",{0, 1000, 10000, 100000},S.Donate,change("Donate"))
Hub:Toggle("Guild","Auto claim guild rewards",S.GuildClaims,change("GuildClaims"))
Hub:Toggle("Guild","Auto guild shop",S.GuildShop,change("GuildShop"))
Hub:Textbox("Guild","Guild shop items","Enter value",S.GuildShopItems,change("GuildShopItems"))
Hub:Slider("Guild","Keep guild tokens",0,10000,S.TokenKeep,change("TokenKeep"),10)
Hub:Section("Guild","Tavern")
Hub:Toggle("Guild","Auto tavern quests",S.Tavern,change("Tavern"))
Hub:Slider("Guild","Longest quest (hours)",1,48,S.TavernMax,change("TavernMax"),1)
Hub:Toggle("Guild","Keep my team home",S.ProtectTeam,change("ProtectTeam"))

Hub:Section("Rewards","Local settings")
Hub:Report("Rewards")("Configure your script here. These options do not run game actions.")
Hub:Section("Rewards","Claims")
Hub:Toggle("Rewards","Auto claim rewards",S.Claims,change("Claims"))
Hub:Toggle("Rewards","Auto open loot bags",S.LootBags,change("LootBags"))
Hub:Toggle("Rewards","Auto claim gifts",S.Gifts,change("Gifts"))
Hub:Toggle("Rewards","Finish the tutorial",S.Tutorial,change("Tutorial"))
Hub:Textbox("Rewards","Codes","Enter value",S.Codes,change("Codes"))
Hub:Section("Rewards","Shops")
Hub:Toggle("Rewards","Auto arena shop",S.ArenaShop,change("ArenaShop"))
Hub:Textbox("Rewards","Arena shop items","Enter value",S.ArenaShopItems,change("ArenaShopItems"))
Hub:Section("Extras","Session")
Hub:Report("Extras")("Right Shift toggles the menu. F6 pauses or resumes the local plan. Check Hub.Paused in your custom code.")
Hub:Button("Extras","Pause / resume","Toggle",function() Hub:SetPaused(not Hub.Paused); Hub:ShowTab("Main") end)
Hub:Button("Extras","Close AgonyUI","Unload",function() Hub:Destroy() end)

-- CUSTOM SCRIPT | Add your controls and local data connections here.
-- Hub:SetProfile({power=1200,gems=50,best=8}) -- sample values
-- Hub:RecordEvent("wave",{wave=2})
-- Hub:Toggle("Main","My option",false,function(enabled) print(enabled) end)
Hub:Section("Main","Local session")
Hub:Button("Main","Dashboard","Open overview",function() Hub:ShowTab("Overview") end)
Hub:Button("Main","Session data","Refresh",function() Hub:Refresh() end)
Hub:Refresh()
return Hub
