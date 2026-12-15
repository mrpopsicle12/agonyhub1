if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10774764208 and game.PlaceId~=10774764208 then
    warn("[AGONY HUB] Unsupported game: Anime Pixel Legends only")
    return
end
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
    if type(options.OnDestroy)=="function" then pcall(options.OnDestroy) end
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
local gameNameLabel=label(side,"Anime Pixel Legends",UDim2.fromOffset(118,16),UDim2.fromOffset(63,36),10)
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
    local entries = {}
    for _, value in ipairs(values) do
        table.insert(entries, {label = tostring(value), value = value})
    end
    local function allowed(v)
        for _,entry in ipairs(values) do if entry==v then return true end end
        return false
    end
    local selected=default
    if selected==nil or not allowed(selected) then selected=values[1] end
    local b=rightButton(card(pageFor(tab),name),selected==nil and "SELECT" or tostring(selected))
    local function get() return selected end
    local function set(value)
        if not allowed(value) then return end
        local changed=selected~=value
        selected=value
        b.Text=tostring(value)
        if changed then call(callback,value) end
    end
    dropdown(b,entries,set)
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
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
if not player then return end
local alive=true
local flags={}
local modules={}
local cooldown={}
local claimedCodes={}
local runMode=nil
local storyOwned,raidOwned=false,false
local lastAction="Waiting for game data"
local remotes,shared,client
local busy=false
local Hub=AgonyUI.Create({
    Id="AgonyHubUI",
    Developer="mrpopsicle12",
    HideUsername=true,
    UIScale=100,
    UITransparency=0,
    DiscordURL="https://discord.gg/PNrfkj73eT",
    TikTokURL="https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
    Tabs={"Home","Main","Story","Boss","Summon","Upgrades","Rewards","Settings"},
    Descriptions={Main="Battle controls",Story="Story progression",Boss="Raid and boss modes",Summon="Fighter summons",Upgrades="Fighters and pets",Rewards="Claims and codes",Settings="Preferences"},
    OpenOnLoad=true,
    Logo="",
    LogoURL="https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",
    UseCustomCommunityIcons=false,
    ConfigNamespace="AnimePixelLegends",
    OnDestroy=function() alive=false end,
    TabIcons={Home="rbxassetid://10723407389",Main="rbxassetid://10723424838",Story="rbxassetid://10734910680",Boss="rbxassetid://10734962068",Summon="rbxassetid://10723345518",Upgrades="rbxassetid://10734975692",Rewards="rbxassetid://10734918735",Settings="rbxassetid://10734950309"}
})
Hub:Home("Home")
local status=Hub:Label("Main","Game status","Waiting for profile...")
local currentMode=Hub:Label("Main","Mode","Unknown")
local gems=Hub:Label("Main","Gems","--")
local function put(key,value)
    flags[key]=value
end
local function toggle(tab,label,key,callback)
    flags[key]=false
    Hub:Toggle(tab,label,false,function(value)
        put(key,value==true)
        if callback then callback(value==true) end
    end)
end
local function dropdown(tab,label,key,values,default)
    flags[key]=default
    Hub:Dropdown(tab,label,values,default,function(value) put(key,value) end)
end
local function textbox(tab,label,key,placeholder,default)
    flags[key]=default
    Hub:Textbox(tab,label,placeholder,default,function(value) put(key,value) end)
end
local function attempt(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c=pcall(fn,...)
    if ok then return a,b,c end
    return nil
end
local function getModule(name,folder)
    if modules[name] then return modules[name] end
    local parent=folder=="Client" and client or shared
    local object=parent and parent:FindFirstChild(name)
    if not object then
        local other=folder=="Client" and shared or client
        object=other and other:FindFirstChild(name)
    end
    if not object or not object:IsA("ModuleScript") then return nil end
    local ok,value=pcall(require,object)
    if ok and type(value)=="table" then
        modules[name]=value
        return value
    end
    return nil
end
local function sharedModule(name)
    return getModule(name,"Shared")
end
local function clientModule(name)
    return getModule(name,"Client")
end
local function due(key,interval)
    local now=os.clock()
    if now<(cooldown[key] or 0) then return false end
    cooldown[key]=now+interval
    return true
end
local function delayKey(key,interval)
    cooldown[key]=os.clock()+interval
end
local function action(text)
    lastAction=text
end
local function fire(remote,...)
    if not alive then return false end
    local object=remotes and remotes:FindFirstChild(remote)
    if not object or not object:IsA("RemoteEvent") then
        action(remote.." unavailable")
        return false
    end
    local ok=pcall(object.FireServer,object,...)
    if not ok then action(remote.." failed") end
    return ok
end
local function invoke(remote,...)
    if not alive or busy then return false,nil end
    local object=remotes and remotes:FindFirstChild(remote)
    if not object or not object:IsA("RemoteFunction") then
        action(remote.." unavailable")
        return false,nil
    end
    busy=true
    local args=table.pack(...)
    local finished,ok,result=false,false,nil
    task.spawn(function()
        ok,result=pcall(object.InvokeServer,object,table.unpack(args,1,args.n))
        finished=true
        busy=false
    end)
    local start=os.clock()
    repeat task.wait(0.05) until finished or not alive or os.clock()-start>=12
    if not finished then
        action(remote.." timed out")
        return false,nil
    end
    if not ok or type(result)~="table" then
        action(remote.." failed")
        return false,nil
    end
    if result.ok~=true then
        action(string.sub(tostring(result.msg or remote.." rejected"),1,80))
        return false,result
    end
    action(remote.." completed")
    return true,result
end
local function profile()
    local api=clientModule("UI")
    local data=api and attempt(api.Data)
    if type(data)=="table" and type(data.owned)=="table" then return data end
end
local function serverNow()
    local clock=sharedModule("ServerClock")
    local defs=sharedModule("Defs")
    return tonumber(clock and attempt(clock.Now) or defs and attempt(defs.ServerNow)) or os.time()
end
local function mode()
    local checks={{"StoryUI","InStory","Story"},{"RaidUI","InRaid","Raid"},{"BossRushUI","InRush","Boss Rush"},{"ElemRushUI","InFight","Element Rush"},{"GuildUI","InFight","Guild / World Boss"}}
    local found=0
    for _,check in ipairs(checks) do
        local api=clientModule(check[1])
        if api and type(api[check[2]])=="function" then
            local ok,value=pcall(api[check[2]])
            if ok then
                found=found+1
                if value==true then return check[3] end
            end
        end
    end
    return found==#checks and "Waves" or "Unknown"
end
local function stopStory()
    if storyOwned then
        fire("Setting","storyAuto",false)
        storyOwned=false
    end
end
local function stopRaid()
    if raidOwned then
        fire("Setting","raidAuto",false)
        raidOwned=false
    end
end
local function reserve()
    local text=tostring(flags.KeepGems or "1000"):lower():gsub("[,%s]","")
    local n,suffix=text:match("^(%d+%.?%d*)([kmbt]?)$")
    local units={k=1000,m=1000000,b=1000000000,t=1000000000000}
    local value=tonumber(n)
    if not value then return math.huge end
    return value*(units[suffix] or 1)
end
Hub:Section("Main","BATTLE")
toggle("Main","Auto Special","AutoSpecial",function(enabled)
    if not enabled and flags.SpecialApplied then
        fire("Setting","auto",false)
        flags.SpecialApplied=false
    end
end)
dropdown("Main","Battle Speed","BattleSpeed",{"Off","1x","2x","3x","4x","5x"},"Off")
toggle("Main","Auto Wave Reset","WaveReset",function(enabled)
    if not enabled and flags.ResetApplied then
        fire("Setting","opt",{"waveReset",0})
        flags.ResetApplied=false
    end
end)
textbox("Main","Reset At Wave","WaveResetAt","Wave number","100")
toggle("Main","Auto Tutorial","AutoTutorial")
Hub:Section("Story","STORY")
toggle("Story","Auto Story","AutoStory",function(enabled)
    if not enabled then stopStory() end
end)
dropdown("Story","Story Plan","StoryPlan",{"Progress","Repeat Stage"},"Progress")
textbox("Story","Difficulty","StoryDiff","Auto or difficulty number","Auto")
textbox("Story","Chapter","StoryChapter","Chapter number","1")
textbox("Story","Stage","StoryStage","Stage number","1")
Hub:Section("Boss","RAID")
toggle("Boss","Auto Solo Raid","AutoRaid",function(enabled)
    if not enabled then stopRaid() end
end)
textbox("Boss","Raid Boss Index","RaidIndex","Index from boss list","1")
textbox("Boss","Raid Difficulty","RaidDifficulty","Difficulty index","1")
Hub:Section("Boss","WORLD BOSS")
toggle("Boss","Auto World Boss","AutoWorldBoss")
Hub:Section("Summon","FIGHTER SUMMON")
toggle("Summon","Auto Free Summon","AutoFreeSummon")
toggle("Summon","Auto Summon","AutoSummon")
dropdown("Summon","Summon Count","SummonCount",{"1","10"},"10")
textbox("Summon","Keep Gems","KeepGems","Minimum gems","1000")
Hub:Section("Upgrades","FIGHTERS")
toggle("Upgrades","Auto Use Dupes","AutoDupes")
toggle("Upgrades","Auto Level Team","AutoLevel")
Hub:Section("Upgrades","PETS")
toggle("Upgrades","Auto Hatch Pets","AutoHatch")
Hub:Section("Rewards","DAILY REWARDS")
toggle("Rewards","Auto Claim Daily","ClaimDaily")
toggle("Rewards","Auto Claim Quests","ClaimQuests")
toggle("Rewards","Auto Claim Achievements","ClaimAchievements")
toggle("Rewards","Auto Claim Index","ClaimIndex")
toggle("Rewards","Auto Claim Offline Loot","ClaimOffline")
toggle("Rewards","Auto Claim Mail","ClaimMail")
toggle("Rewards","Auto Open Loot Bags","ClaimBags")
Hub:Section("Rewards","CODES")
textbox("Rewards","Redeem Codes","Codes","Enter comma separated codes","")
toggle("Rewards","Auto Redeem Codes","AutoCodes")
Hub:Button("Rewards","Reset code attempts","RESET",function()
    table.clear(claimedCodes)
end)
local function battle(p)
    local defs=sharedModule("Defs")
    if flags.AutoSpecial and p.auto~=true and due("special",5) then
        if fire("Setting","auto",true) then
            flags.SpecialApplied=true
            action("Auto special enabled")
        end
    end
    local speed=tonumber(tostring(flags.BattleSpeed):match("(%d+)"))
    if speed and runMode~="Raid" and defs then
        local limit=tonumber(attempt(defs.MaxSpeed,p))
        if limit and limit>=1 then
            speed=math.min(speed,limit)
            if tonumber(p.speed)~=speed and due("speed",5) then
                fire("Setting","speed",speed)
                action("Battle speed: "..speed.."x")
            end
        end
    end
    if flags.WaveReset and defs and type(p.opts)=="table" then
        local requested=tonumber(flags.WaveResetAt)
        local target=requested and tonumber(attempt(defs.WaveReset,requested))
        if target and target>0 and tonumber(p.opts.waveReset)~=target and due("waveReset",5) then
            if fire("Setting","opt",{"waveReset",target}) then flags.ResetApplied=true end
        end
    end
end
local function storyTarget(p)
    local data=sharedModule("Story")
    if not data or type(data.Diffs)~="table" then return nil end
    local diff=tonumber(flags.StoryDiff)
    if diff then diff=math.floor(diff) end
    if diff and not data.Diffs[diff] then return nil end
    if flags.StoryPlan=="Repeat Stage" then
        local chapter,stage=tonumber(flags.StoryChapter),tonumber(flags.StoryStage)
        local per,count=tonumber(data.PerChapter),tonumber(data.Count)
        if not chapter or not stage or not per or not count or chapter<1 or stage<1 or stage>per then return nil end
        stage=(math.floor(chapter)-1)*per+math.floor(stage)
        if stage>count then return nil end
        if not diff then
            for i=#data.Diffs,1,-1 do
                if attempt(data.DiffUnlocked,p,i) and attempt(data.Unlocked,attempt(data.Prog,p,i),stage) then
                    diff=i
                    break
                end
            end
        end
        if diff and attempt(data.DiffUnlocked,p,diff) and attempt(data.Unlocked,attempt(data.Prog,p,diff),stage) then return diff,stage end
        return nil
    end
    if diff then
        if not attempt(data.DiffUnlocked,p,diff) then return nil end
        local stage=tonumber(attempt(data.Next,attempt(data.Prog,p,diff)))
        local count=tonumber(data.Count)
        if stage and count and stage>=1 and stage<=count then return diff,stage end
        return nil
    end
    return attempt(data.Continue,p)
end
local function story(p)
    if not flags.AutoStory then return false end
    local auto=flags.StoryPlan=="Repeat Stage" and "repeat" or true
    if runMode=="Story" and storyOwned then
        if p.storyAuto~=auto and due("storySetting",5) then fire("Setting","storyAuto",auto) end
        return false
    end
    if runMode~="Waves" or not due("story",15) then return false end
    local diff,stage=storyTarget(p)
    if not diff or not stage then
        action("Story target unavailable or locked")
        return false
    end
    if fire("Setting","storyAuto",auto) then
        local ok=invoke("Story","start",stage,diff)
        if ok then
            storyOwned=true
            if not flags.AutoStory then stopStory() end
            action("Story started")
        else
            fire("Setting","storyAuto",false)
            delayKey("story",60)
        end
        return true
    end
    return false
end
local function raid(p)
    if not flags.AutoRaid then return false end
    if runMode=="Raid" and raidOwned then
        if p.raidAuto~=true and due("raidSetting",5) then fire("Setting","raidAuto",true) end
        return false
    end
    if runMode~="Waves" or not due("raid",60) then return false end
    local data=sharedModule("Raid")
    local index,diff=tonumber(flags.RaidIndex),tonumber(flags.RaidDifficulty)
    if not data or type(data.List)~="table" or type(data.Diffs)~="table" or not index or not diff then return false end
    local boss=data.List[math.floor(index)]
    diff=math.floor(diff)
    if not boss or not data.Diffs[diff] then
        action("Raid selection invalid")
        return false
    end
    local created=invoke("Raid","create",diff,boss)
    if not created then return true end
    if not alive or not flags.AutoRaid then
        if alive then invoke("Raid","leave") end
        return true
    end
    local ok=invoke("Raid","start")
    if ok then
        raidOwned=true
        if flags.AutoRaid then fire("Setting","raidAuto",true) else stopRaid() end
        action("Solo raid started")
    else
        invoke("Raid","leave")
    end
    return true
end
local function worldBoss()
    if not flags.AutoWorldBoss or runMode~="Waves" or not due("worldBoss",60) then return false end
    local data=sharedModule("WorldBoss")
    if not data or attempt(data.Up,serverNow())~=true then return false end
    local ok=invoke("WorldBoss","fight")
    if ok then
        action("World boss started")
    end
    return true
end
local function tutorial(p)
    local stage=tonumber(p.tut)
    if flags.AutoTutorial and stage and stage<2 and due("tutorial",30) then
        local ok=invoke("Tutorial",stage==0 and "pull" or "done")
        if not ok then delayKey("tutorial",120) end
        return true
    end
    return false
end
local function summon(p)
    if not flags.AutoFreeSummon and not flags.AutoSummon then return false end
    local defs=sharedModule("Defs")
    if not defs then return false end
    local banner=clientModule("BannerUI")
    local featured=banner and attempt(banner.FeaturedNow)
    if flags.AutoFreeSummon and due("freeSummon",30) then
        local left=tonumber(attempt(defs.FreeLeft,p,serverNow()))
        if left and left<=0 then
            local ok=invoke("Roll",10,nil,"free",featured,nil)
            if not ok then delayKey("freeSummon",120) end
            return true
        end
    end
    if flags.AutoSummon and due("summon",4) then
        local count=tonumber(flags.SummonCount) or 10
        local cost=tonumber(attempt(defs.SummonCost,p,count,nil,attempt(defs.Tier,"normal")))
        if cost and cost>0 then
            local balance=tonumber(p.gems) or 0
            if balance-cost>=reserve() then
                local ok=invoke("Roll",count,nil,nil,featured,"normal")
                if not ok then delayKey("summon",30) end
                return true
            end
            action("Keeping gem reserve")
        end
    end
    return false
end
local function claim(key,remote,...)
    if not due("claim:"..key,30) then return false end
    local ok=invoke(remote,...)
    if not ok then delayKey("claim:"..key,300) end
    return true
end
local function rewards(p)
    local meta=sharedModule("Meta")
    local day=meta and attempt(meta.Day)
    if flags.ClaimDaily and day and type(p.daily)=="table" and p.daily.day==day and not p.daily.claimed then
        if claim("daily","Claim","daily") then return true end
    end
    if flags.ClaimOffline and p.offline~=nil and p.offline~=false then
        if claim("offline","Claim","offline") then return true end
    end
    if flags.ClaimQuests and meta and day and type(p.quest)=="table" and p.quest.day==day and type(p.quest.prog)=="table" and type(meta.Missions)=="table" then
        local q=p.quest
        local done=type(q.done)=="table" and q.done or {}
        local all=true
        for _,mission in pairs(meta.Missions) do
            if type(mission)=="table" and mission.id then
                if not done[mission.id] then
                    all=false
                    if (tonumber(q.prog[mission.stat]) or 0)>=(tonumber(mission.goal) or math.huge) then
                        if claim("quest:"..tostring(mission.id),"Claim","mission",mission.id) then return true end
                    end
                end
            end
        end
        if all and not q.bonus and claim("bonus","Claim","bonus") then return true end
    end
    if (flags.ClaimAchievements or flags.ClaimIndex) and meta and type(meta.Milestones)=="table" and due("milestones",10) then
        local done=type(p.ms)=="table" and p.ms or {}
        for _,item in pairs(meta.Milestones) do
            if type(item)=="table" and item.id and not done[item.id] and ((item.sec=="index" and flags.ClaimIndex) or (item.sec~="index" and flags.ClaimAchievements)) then
                local progress=tonumber(attempt(meta.MilestoneProgress,p,item))
                if progress and progress>=(tonumber(item.goal) or math.huge) then
                    if claim("milestone:"..tostring(item.id),"Claim","milestone",item.id) then return true end
                end
            end
        end
    end
    if flags.ClaimMail then
        local mail=sharedModule("Mail")
        if mail and (tonumber(attempt(mail.Count,p)) or 0)>0 and claim("mail","Auction","claim","all") then return true end
    end
    if flags.ClaimBags then
        if (tonumber(p.wbBags) or 0)>0 and claim("worldbag","WorldBoss","openbag") then return true end
        if (tonumber(p.lootBags) or 0)>0 and claim("guildbag","Guild","openbag") then return true end
    end
    if flags.AutoCodes and due("codes",3) then
        for raw in tostring(flags.Codes):gmatch("[^,%s]+") do
            local code=raw:upper()
            if #code<=20 and not claimedCodes[code] then
                local ok,result=invoke("Code",code)
                local reason=type(result)=="table" and tostring(result.msg or ""):lower() or ""
                if ok or reason:find("already",1,true) or reason:find("invalid",1,true) or reason:find("expired",1,true) then claimedCodes[code]=true end
                if not ok and not claimedCodes[code] then delayKey("codes",30) end
                return true
            end
        end
    end
    return false
end
local function upgrades(p)
    if flags.AutoDupes and due("dupes",3) then
        local defs=sharedModule("Defs")
        local max=defs and tonumber(defs.MaxStars)
        if max and type(p.dupes)=="table" and type(p.owned)=="table" then
            for fighter,count in pairs(p.dupes) do
                local stars=tonumber(p.owned[fighter])
                if stars and stars<max and (tonumber(count) or 0)>0 and due("dupe:"..tostring(fighter),5) then
                    local ok=invoke("Level","dupe",fighter)
                    if not ok then delayKey("dupe:"..tostring(fighter),300) end
                    return true
                end
            end
        end
    end
    if flags.AutoLevel and due("level",4) and type(p.team)=="table" and type(p.scrolls)=="table" then
        local defs,balance=sharedModule("Defs"),sharedModule("Balance")
        if defs and balance and type(balance.Scrolls)=="table" then
            for _,fighter in pairs(p.team) do
                if type(fighter)=="string" then
                    local level,cap=attempt(defs.LevelOf,p,fighter)
                    if tonumber(level) and tonumber(cap) and tonumber(level)<tonumber(cap) then
                        for _,scroll in pairs(balance.Scrolls) do
                            if type(scroll)=="table" and scroll.id then
                                local count=tonumber(p.scrolls[scroll.id]) or 0
                                if count>0 and due("level:"..fighter,5) then
                                    local ok=invoke("Level","scroll",fighter,scroll.id,count>=10 and 10 or 1)
                                    if not ok then delayKey("level:"..fighter,120) end
                                    return true
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if flags.AutoHatch and due("hatch",5) then
        local pets=sharedModule("Pets")
        if pets then
            local room=tonumber(attempt(pets.Room,p)) or 0
            for _,pair in ipairs({{"egg","hatch"},{"beast","beast"}}) do
                local amount=math.min(room,tonumber(attempt(pets.Eggs,p,pair[1])) or 0,10)
                if amount>0 then
                    local ok=invoke("Pet",pair[2],math.floor(amount))
                    if not ok then delayKey("hatch",60) end
                    return true
                end
            end
        end
    end
    return false
end
task.spawn(function()
    while alive do
        remotes=ReplicatedStorage:FindFirstChild("Remotes")
        shared=ReplicatedStorage:FindFirstChild("Shared")
        client=ReplicatedStorage:FindFirstChild("Client")
        if remotes and shared and client then
            local p=profile()
            if p then
                runMode=mode()
                currentMode.Text=runMode
                gems.Text=tostring(tonumber(p.gems) or 0)
                local ok,err=pcall(function()
                    if not busy then
                        battle(p)
                        if not worldBoss() and not raid(p) and not story(p) and not tutorial(p) and not rewards(p) and not summon(p) then
                            upgrades(p)
                        end
                    end
                end)
                if not ok then
                    action("Feature error: "..string.sub(tostring(err),1,70))
                    task.wait(2)
                end
                status.Text=lastAction=="Waiting for game data" and "Ready" or lastAction
            else
                status.Text="Waiting for player data"
            end
        else
            status.Text="Waiting for game folders"
        end
        task.wait(1)
    end
end)
return Hub
