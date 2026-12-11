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
local destroyCallbacks = {}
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
    for _, callback in ipairs(destroyCallbacks) do pcall(callback) end
    table.clear(destroyCallbacks)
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
loading.Visible = true
local loadingStarted=os.clock()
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
local function detectDevice()
    local v=viewport()
    local short,long=math.min(v.X,v.Y),math.max(v.X,v.Y)
    local ok,platform=pcall(function() return UIS:GetPlatform() end)
    local platformName=ok and tostring(platform):lower() or ""
    if platformName:find("windows",1,true) or platformName:find("osx",1,true) or platformName:find("linux",1,true) then return "PC" end
    local mobile=platformName:find("android",1,true) or platformName:find("ios",1,true)
    if not mobile and (not UIS.TouchEnabled or (UIS.KeyboardEnabled and UIS.MouseEnabled)) then return "PC" end
    if short>=600 and long/math.max(short,1)<1.75 then return "Tablet" end
    return "Phone"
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
    screen:SetAttribute("DeviceType",detectDevice())
    local margin=math.min(10,v.X/4,v.Y/4)
    local fit=math.max(0.01,math.min((v.X-2*margin)/BASE_W,(v.Y-2*margin)/BASE_H,1))
    scale.Scale=fit*uiScalePercent/100
    clampWindow()
    if loading.Parent then
        loadingScale.Scale=math.max(0.01,math.min((v.X-2*margin)/350,(v.Y-2*margin)/190,1))
    end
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
local symbols={Home="⌂",Settings="⚙",Main="▦",Farm="◆",Egg="◇",Boss="✦",Trade="⇄",Event="★",Island="⌖",Visual=" ",Combat=" "}
local index=label(b,symbols[name] or string.format("%02d",i),UDim2.new(0,34,1,0),UDim2.fromOffset(7,0),25)
index.TextXAlignment=Enum.TextXAlignment.Center
index.TextColor3=C.muted
local iconSize=math.min(30,h-6)
local tabIcon,vectorParts
if name=="Visual" or name=="Combat" then
    index.Visible=false
    local vector=ui("Frame",b,{Size=UDim2.fromOffset(iconSize,iconSize),Position=UDim2.fromOffset(9+(30-iconSize)/2,(h-iconSize)/2),BackgroundTransparency=1})
    vectorParts={}
    local function segment(x1,y1,x2,y2)
        local dx,dy=x2-x1,y2-y1
        local piece=rounded(ui("Frame",vector,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale((x1+x2)/60,(y1+y2)/60),Size=UDim2.fromOffset(math.sqrt(dx*dx+dy*dy)*iconSize/30+1,2.3*iconSize/30),Rotation=math.deg(math.atan2(dy,dx)),BackgroundColor3=C.muted,BorderSizePixel=0}),2)
        table.insert(vectorParts,piece)
    end
    local function path(points)
        for j=1,#points-1 do segment(points[j][1],points[j][2],points[j+1][1],points[j+1][2]) end
    end
    if name=="Visual" then
        path({{2,15},{6,10},{10,7},{15,5},{20,7},{24,10},{28,15},{24,20},{20,23},{15,25},{10,23},{6,20},{2,15}})
        local pupil=rounded(ui("Frame",vector,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(iconSize*0.29,iconSize*0.29),BackgroundColor3=C.muted,BorderSizePixel=0}),100)
        table.insert(vectorParts,pupil)
    else
        path({{4,3},{9,4},{24,19},{20,23},{5,8},{4,3}})
        path({{26,3},{21,4},{6,19},{10,23},{25,8},{26,3}})
        segment(17,23,25,15);segment(5,15,13,23)
        segment(22,21,27,26);segment(8,21,3,26)
        segment(24,27,28,23);segment(2,23,6,27)
    end
else
    tabIcon=addIcon(b,index,(options.TabIcons or {})[name],UDim2.fromOffset(iconSize,iconSize),UDim2.fromOffset(9+(30-iconSize)/2,(h-iconSize)/2),C.muted)
end
local text=label(b,name,UDim2.new(1,-65,1,0),UDim2.fromOffset(48,0),13)
text.TextTruncate=Enum.TextTruncate.AtEnd
local rail=rounded(ui("Frame",b,{Size=UDim2.new(0,3,1,-14),Position=UDim2.fromOffset(1,7),BackgroundColor3=C.red,BorderSizePixel=0,Visible=false}),2)
local arrow=label(b,">",UDim2.new(0,13,1,0),UDim2.new(1,-17,0,0),12)
arrow.TextColor3=C.muted
local outline=stroke(b,C.line,0.65)
tabs[name]=b
tabDecor[name]={rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon,vector=vectorParts}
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
if decor.vector then for _,piece in ipairs(decor.vector) do piece.BackgroundColor3=active and C.red or C.muted end end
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
local function draggable(target, handle, scaled, afterMove)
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
if afterMove then afterMove() end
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
function Hub:GetDeviceType() return detectDevice() end
function Hub:CreateFloatingToggle(name,onPressed)
    local wanted,enabled=false,false
    local floating=rounded(ui("TextButton",screen,{
        Name="Agony"..name:gsub("%W","").."Floating",ZIndex=25,AnchorPoint=Vector2.new(0.5,0.5),
        Size=UDim2.fromOffset(120,44),Position=UDim2.fromScale(0.84,0.24),
        BackgroundColor3=C.card,BorderSizePixel=0,Text="",TextColor3=C.white,
        TextSize=13,Font=Enum.Font.GothamBold,AutoButtonColor=false,Active=true,Visible=false
    }),10)
    local edge=stroke(floating,C.line,0.1,1.5)
    local function clamp()
        local v=viewport()
        if v.X<=0 or v.Y<=0 then return end
        local p=floating.Position
        local halfX,halfY=floating.Size.X.Offset/2,floating.Size.Y.Offset/2
        local margin=math.min(10,v.X/4,v.Y/4)
        local x=math.clamp(p.X.Scale*v.X+p.X.Offset,math.min(v.X/2,halfX+margin),math.max(v.X/2,v.X-halfX-margin))
        local y=math.clamp(p.Y.Scale*v.Y+p.Y.Offset,math.min(v.Y/2,halfY+margin),math.max(v.Y/2,v.Y-halfY-margin))
        floating.Position=UDim2.fromScale(x/v.X,y/v.Y)
    end
    local function sizeForDevice()
        local mode=detectDevice()
        local v=viewport()
        local w,h,txt
        if mode=="Phone" then w,h,txt=116,46,12
        elseif mode=="Tablet" then w,h,txt=138,52,14
        else w,h,txt=124,40,13 end
        floating.Size=UDim2.fromOffset(math.min(w,math.max(1,v.X-20)),math.min(h,math.max(1,v.Y-20)))
        floating.TextSize=txt
        floating:SetAttribute("DeviceType",mode)
        clamp()
    end
    local function setState(value)
        enabled=value==true
        floating.Text=string.upper(name)..": "..(enabled and "ON" or "OFF")
        floating.BackgroundColor3=enabled and C.selected or C.card
        floating.TextColor3=enabled and C.white or C.muted
        edge.Color=enabled and C.red or C.line
    end
    local function setVisible(value)
        wanted=value==true
        floating.Visible=wanted and float.Visible
        if floating.Visible then sizeForDevice() end
    end
    local moved=draggable(floating,floating,false,clamp)
    on(floating.Activated,function()
        if not moved() and floating.Visible then onPressed() end
    end)
    on(screen:GetPropertyChangedSignal("AbsoluteSize"),sizeForDevice)
    on(float:GetPropertyChangedSignal("Visible"),function() setVisible(wanted) end)
    sizeForDevice()
    setState(false)
    return setVisible,setState
end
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
local logoPairs={}
local resolvedLogo=imageURI(options.Logo)
local brandIsLocal=false
local function registerLogo(image,fallback)
    table.insert(logoPairs,{image,fallback})
    if resolvedLogo then displayImage(image,fallback,resolvedLogo,nil,brandIsLocal) end
end
registerLogo(logoLoading,fallbackLoading)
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
function Hub:IsAlive() return alive end
function Hub:OnDestroy(callback) table.insert(destroyCallbacks,callback) end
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
local duration = math.clamp(tonumber(options.LoadingTime) or 3,0,3)
local started = loadingStarted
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
    Version = "",
    Developer = "mrpopsicle12",
    HideUsername = true,
    UIScale = 100,
    UITransparency = 0,
    DiscordURL = "https://discord.gg/PNrfkj73eT",
    TikTokURL = "https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
    Id = "AgonyMM2UI",
    ConfigNamespace = "AgonyMM2",
    Tabs = {"Home", "Main", "Visual", "Combat", "Settings"},
    Descriptions = {Main="Coin Farm", Visual="Player and Gun ESP", Combat="Role Automation", Settings="Preferences"},
    OpenOnLoad = true,
    LoadingTime = 3,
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
        Farm = "rbxassetid://10734975692",
        Egg = "rbxassetid://10723345518",
        Event = "rbxassetid://10734918735",
        Island = "rbxassetid://10734910680",
        Boss = "rbxassetid://10734962068",
        Trade = "rbxassetid://10709768019",
        Settings = "rbxassetid://10734950309",
    },
})
Hub:Home("Home")
local Farm = {}
local Round = {}
local Characters = {}
local Inventory = {}
local Network = {}
function Round.create(dependencies: RoundDependencies): any
	local round: any = {
		Bags = {},
		CollectedThisRound = 0,
		Mode = "Classic",
		NextScan = 0,
		Watchers = {},
	}
	function round.Data() return Round.data(dependencies.GetPlayerDataState()) end
	function round.Info(player: any) return Round.info(round, player) end
	function round.Tool(player: any, tag: string) return Round.tool(Inventory.findTool, player, tag) end
	function round.IsAlive(player: any) return Round.isAlive(round, Characters.parts :: any, player) end
	function round.Role(player: any) return Round.role(round, player) end
	function round.FindRole(role: string) return Round.findRole(dependencies.Players, round, role) end
	function round.Murderer() return Round.murderer(round) end
	function round.Sheriff() return Round.sheriff(dependencies.Players, round) end
	function round.Map() return Round.map({ State = round, Workspace = dependencies.Workspace, Clock = dependencies.Clock }) end
	function round.MyRole() return Round.myRole(round, dependencies.Player) end
	function round.InRound() return Round.inRound(round, dependencies.Player) end
	function round.GunDrop() return Round.gunDrop(round, dependencies.Workspace) end
	return round
end
function Characters.parts(player: LookupPlayer?): (LookupCharacter?, ...unknown)
	local character = player and player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end
function Characters.localParts(player: LookupPlayer?): (unknown, unknown)
	local _, root, humanoid = Characters.parts(player)
	return root, humanoid
end
function Network.ping(player: PingPlayer): number
	local getPing = player.GetNetworkPing
	local ok, value = pcall(getPing, player)
	if not ok then
		return 0.1
	end
	return tonumber(value :: string) or 0.1
end
function Round.map(dependencies: MapDependencies): MapCandidate?
	local state, workspace = dependencies.State, dependencies.Workspace
	local cached = state.MapCache
	if cached and cached.Parent == workspace and cached:FindFirstChild("CoinContainer") then
		return cached
	end
	state.MapCache = nil
	local now = dependencies.Clock()
	if now < state.NextScan then
		return nil
	end
	state.NextScan = now + 0.5
	for _, candidate in ipairs(workspace:GetChildren()) do
		if candidate:IsA("Model") and candidate:FindFirstChild("CoinContainer") then
			state.MapCache = candidate
			state.NextScan = 0
			return candidate
		end
	end
	return nil
end
function Round.data(state: { PlayerData: unknown }?): { [string]: unknown }
	local data = state and state.PlayerData
	if type(data) == "table" then
		return data :: { [string]: unknown }
	end
	return {}
end
function Round.info(round: { Data: () -> { [string]: unknown } }, player: RoundPlayer?): unknown
	return player and round.Data()[player.Name]
end
function Round.role(round: RoleRound, player: unknown): unknown
	local info = round.Info(player)
	if not info then return nil end
	if info.Dead then return "Dead" end
	local role = tostring(info.Role or "Innocent")
	if role == "Innocent" and round.Tool(player, "Weapon_Gun") then
		return "Hero"
	end
	return role
end
function Round.isAlive(round: AliveRound, characterParts: (unknown) -> (unknown, unknown, HealthHumanoid?), player: unknown): boolean
	local info = round.Info(player)
	if not info or info.Dead then return false end
	local _, root, humanoid = characterParts(player)
	if root == nil or humanoid == nil then return false end
	return humanoid.Health > 0
end
function Round.tool(findTool: (ToolContainer?, string) -> Tool?, player: ToolPlayer?, tag: string): Tool?
	if not player then return nil end
	return findTool(player.Character, tag) or findTool(player:FindFirstChildOfClass("Backpack"), tag)
end
function Round.findRole(players: { GetPlayers: (unknown) -> { unknown } }, round: { Role: (unknown) -> unknown, IsAlive: (unknown) -> unknown }, role: unknown): unknown
	for _, player in ipairs(players:GetPlayers()) do
		if round.Role(player) == role and round.IsAlive(player) then
			return player
		end
	end
	return nil
end
function Round.sheriff(players: { GetPlayers: (unknown) -> { unknown } }, round: { IsAlive: (unknown) -> unknown, Tool: (unknown, string) -> unknown, Role: (unknown) -> unknown, FindRole: (string) -> unknown }): unknown
	for _, player in ipairs(players:GetPlayers()) do
		if round.IsAlive(player) and round.Tool(player, "Weapon_Gun") then
			local role = round.Role(player)
			if role == "Sheriff" or role == "Hero" then return player end
		end
	end
	return round.FindRole("Sheriff")
end
function Round.gunDrop(round: { Gun: { Parent: unknown }?, Map: () -> { FindFirstChild: (unknown, string) -> unknown }? }, workspace: { FindFirstChild: (unknown, string) -> unknown }): unknown
	local gun = round.Gun
	if gun and gun.Parent and gun:IsDescendantOf(workspace) then return gun end
	round.Gun = nil
	local map = round.Map()
	local found = (map and map:FindFirstChild("GunDrop", true)) or workspace:FindFirstChild("GunDrop")
	if found then round.Gun = found :: { Parent: unknown } end
	return found
end
function Round.myRole(round: { Role: (unknown) -> ...unknown }, player: unknown): (...unknown)
	return round.Role(player)
end
function Round.inRound(round: { IsAlive: (unknown) -> ...unknown }, player: unknown): (...unknown)
	return round.IsAlive(player)
end
function Round.murderer(round: { FindRole: (string) -> ...unknown }): (...unknown)
	return round.FindRole("Murderer")
end
function Round.coinsStarted(round: any, farm: any, data: any)
	table.clear(round.Bags)
	if type(data) == "table" then
		for id, bag: any in pairs(data) do
			if type(bag) == "table" then
				round.Bags[tostring(id)] = {
					Limit = tonumber(bag.CollectionLimit) or 0,
					Amount = tonumber(bag.CollectedAmount) or 0,
				}
			end
		end
	end
	farm.Reset()
end
function Round.playerDataChanged(round: any, data: any)
	if type(data) == "table" and next(data) == nil then
		table.clear(round.Bags)
		round.Gun = nil
	end
end
function Inventory.findTool(container: ToolContainer?, tag: string): Tool?
	if not container then return nil end
	for _, tool in ipairs(container:GetChildren()) do
		if tool:IsA("Tool") and tool:HasTag(tag) then
			return tool
		end
	end
	return nil
end
function Inventory.position(instance: any): any
	if not instance then return nil end
	if instance:IsA("BasePart") then return instance.Position end
	local ok, pivot = pcall(function() return instance:GetPivot() end)
	if not ok then return nil end
	return pivot.Position
end
function Farm.isBagFull(bag: Bag?): boolean
	if bag == nil then
		return false
	end
	if not (bag.Limit > 0) then
		return false
	end
	return bag.Amount >= bag.Limit
end
function Farm.isCoin(coin: CoinCandidate?): boolean?
	return coin and coin.Parent ~= nil and coin:IsA("BasePart") and coin:FindFirstChild("TouchInterest") ~= nil
end
function Farm.bagOf(coin: AttributeCoin, bags: { [string]: Bag }): Bag?
	local coinId = coin:GetAttribute("CoinID")
	if not coinId then
		return nil
	end
	return bags[tostring(coinId)] or nil
end
function Farm.areAllBagsFull(bags: { [string]: Bag }): boolean
	local hasLimitedBag = false
	for _, bag in pairs(bags) do
		if bag.Limit <= 0 then
			continue
		end
		local amount, limit = bag.Amount, bag.Limit
		hasLimitedBag = true
		if amount < limit then
			return false
		end
	end
	return hasLimitedBag
end
function Farm.describeBags(bags: { [string]: Bag }): string
	local labels = {}
	for name, bag in pairs(bags) do
		table.insert(labels, ("%s %d/%d"):format(name, bag.Amount, bag.Limit))
	end
	table.sort(labels)
	if #labels == 0 then
		return "No bag yet"
	end
	return table.concat(labels, " | ")
end
function Farm.reset(state: FarmState)
	table.clear(state.Done)
	table.clear(state.Fails)
	table.clear(state.Avoid)
	state.BagHandled = false
	state.Last, state.LastPos = nil, nil
end
local Players=game:GetService("Players")
local RS=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local LP=Players.LocalPlayer
local state={AutoCoins=false,CoinDelay=1,TravelSpeed=60,BagFullAction="Wait",AvoidMurderer=false,AvoidRadius=20,SkipUpperCoins=false,AutoKill=false,AutoShoot=false,AutoGun=false,Silent=false,Pierce=false,AimMethod="Hook Method",PredictionMode="Dynamic",Horizontal=100,Vertical=100,ManualPing=120,UsePing=false,PredictJump=false,PredictLag=false,WallCheck=false,PredictionInterval=50,SimulationDivider=1,PingRate=50,Xray=false,XrayTransparency=90,GunName=false,GunFill=false,GunOutline=false,AntiAFK=false,WalkEnabled=false,WalkSpeed=60,Noclip=false,Hitbox=false,HitboxSize=8,HitboxTransparency=100,AimlockMurderer=false,AimlockSheriff=false,AimlockWallCheck=false,Invisible=false,InvisibleButton=false}
local function read(k,d) if state[k]==nil then return d end return state[k] end
local function toggleUI(tab,name,k)
    return Hub:Toggle(tab,name,state[k]==true,function(v) state[k]=v end)
end
local function sliderUI(tab,name,k,a,b,step,suffix)
    return Hub:Slider(tab,name,a,b,state[k],function(v) state[k]=v end,step,suffix)
end
local function dropUI(tab,name,k,values)
    return Hub:Dropdown(tab,name,values,state[k],function(v) state[k]=v end)
end
local function params()
    local p=RaycastParams.new()
    p.FilterType=Enum.RaycastFilterType.Exclude
    p.IgnoreWater=true
    return p
end
local roundData,weaponService
local eventRoundData={PlayerData={}}
local function module(folder,name)
    local ok,result=pcall(function()
        local f=Storage:FindFirstChild(folder)
        local m=f and f:FindFirstChild(name)
        return m and require(m)
    end)
    return ok and result or nil
end
local round=Round.create({Players=Players,Player=LP,Workspace=workspace,Clock=os.clock,GetPlayerDataState=function() return roundData or eventRoundData end})
local function running() return Hub:IsAlive() end
local function parts(p) return Characters.parts(p) end
local function localParts() return Characters.localParts(LP) end
local function ping() return Network.ping(LP) end
local function chooseGameDevice()
    local pg=LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return false end
    local function normalized(v) return tostring(v or ""):lower():gsub("[^%w]","") end
    local function visible(object)
        if not object or not object.Parent then return false end
        local current=object
        while current and current~=pg do
            if current:IsA("GuiObject") and not current.Visible then return false end
            if current:IsA("ScreenGui") and not current.Enabled then return false end
            current=current.Parent
        end
        return current==pg
    end
    local title
    for _,obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and visible(obj) and normalized(obj.Text)=="chooseyourdevice" then title=obj;break end
    end
    if not title then return false end
    local mode=Hub:GetDeviceType()
    local names=mode=="Phone" and {phone=true,mobilephone=true} or mode=="Tablet" and {tablet=true,ipad=true} or {pc=true,computer=true,desktop=true}
    local function exact(obj)
        if obj:IsA("TextLabel") or obj:IsA("TextButton") then
            if names[normalized(obj.Text)] then return true end
        end
        if obj:IsA("GuiButton") then
            local name=normalized(obj.Name)
            return names[name] or names[name:gsub("button$","")] or names[name:gsub("device$","")]
        end
        return false
    end
    local candidate,button
    local scope=title.Parent
    while scope and scope~=pg do
        for _,obj in ipairs(scope:GetDescendants()) do
            if obj:IsA("GuiObject") and visible(obj) and exact(obj) and obj.AbsoluteSize.X>0 and obj.AbsoluteSize.Y>0 then
                candidate=obj
                local parent=obj
                while parent and parent~=scope do
                    if parent:IsA("GuiButton") then button=parent;break end
                    parent=parent.Parent
                end
                if button then break end
            end
        end
        if candidate then break end
        scope=scope.Parent
    end
    if not candidate then return false end
    local function press(signal)
        if type(getconnections)=="function" then
            local ok,connections=pcall(getconnections,signal)
            if ok and type(connections)=="table" then
                local fired=false
                for _,connection in ipairs(connections) do
                    if type(connection.Fire)=="function" and pcall(function() connection:Fire() end) then fired=true end
                end
                if fired then return true end
            end
        end
        if type(firesignal)=="function" then return pcall(firesignal,signal) end
        return false
    end
    if button and visible(button) then
        press(button.Activated)
        task.wait(0.2)
        if not running() or not visible(title) then return true end
        press(button.MouseButton1Click)
        task.wait(0.2)
        if not running() or not visible(title) then return true end
    end
    if not running() or not visible(title) or not visible(candidate) then return true end
    local clickTarget=button or candidate
    local center=clickTarget.AbsolutePosition+clickTarget.AbsoluteSize/2
    pcall(function()
        local input=game:GetService("VirtualInputManager")
        input:SendMouseButtonEvent(center.X,center.Y,0,true,game,0)
        task.wait(0.06)
        input:SendMouseButtonEvent(center.X,center.Y,0,false,game,0)
    end)
    return true
end
task.spawn(function()
    local attempts=0
    local untilTime=os.clock()+55
    while running() and os.clock()<untilTime and attempts<3 do
        local ok,found=pcall(chooseGameDevice)
        if ok and found then attempts=attempts+1;task.wait(1.5) else task.wait(0.6) end
    end
end)
local Pathfinding=game:GetService("PathfindingService")
local FarmTween=game:GetService("TweenService")
local mover={Owner=nil,Token=0}
local function stopWalking()
    local root,humanoid=localParts()
    if root and humanoid and humanoid.Health>0 then
        pcall(function() humanoid:MoveTo(root.Position) end)
    end
end
function mover.Stop()
    local owned=mover.Owner~=nil
    mover.Token=mover.Token+1
    mover.Owner=nil
    if mover.ActiveTween then
        local tween=mover.ActiveTween
        mover.ActiveTween=nil
        pcall(function() tween:Cancel();tween:Destroy() end)
    end
    if mover.FarmConn then mover.FarmConn:Disconnect();mover.FarmConn=nil end
    local farmRoot=mover.FarmRoot
    if farmRoot and farmRoot.Parent and LP.Character==mover.FarmCharacter and round.InRound() then
        pcall(function()
            local p=farmRoot.Position
            local ray=mover.FarmRay
            local hit=ray and workspace:Raycast(p+Vector3.new(0,5,0),Vector3.new(0,-15,0),ray)
            if hit and hit.Normal.Y>=0.5 then
                farmRoot.CFrame=CFrame.new(p.X,hit.Position.Y+(mover.FarmClearance or 3),p.Z)*farmRoot.CFrame.Rotation
            end
        end)
    end
    if mover.FarmSaved then
        for part,canCollide in pairs(mover.FarmSaved) do
            pcall(function() if part.Parent then part.CanCollide=canCollide end end)
        end
    end
    mover.FarmRoot,mover.FarmCharacter,mover.FarmSaved,mover.FarmHold,mover.FarmRay,mover.FarmClearance=nil,nil,nil,nil,nil,nil
    if owned then stopWalking() end
end
function mover.Walk(owner,goal,canContinue,tolerance)
    if mover.Owner and mover.Owner~=owner and owner~="combat" then return false end
    if typeof(goal)~="Vector3" then return false end
    local root,humanoid=localParts()
    local character=LP.Character
    if not root or not humanoid or humanoid.Health<=0 then return false end
    mover.Stop()
    mover.Owner=owner
    local token=mover.Token
    if mover.Prepare then mover.Prepare() end
    local function valid()
        return running() and mover.Token==token and mover.Owner==owner and LP.Character==character and humanoid.Health>0 and root.Parent~=nil and canContinue()
    end
    local function close(pos,distance)
        local d=root.Position-pos
        return Vector3.new(d.X,0,d.Z).Magnitude<=distance and math.abs(d.Y)<=4.5
    end
    local function finish(result)
        if mover.Token==token and mover.Owner==owner then mover.Stop() end
        return result
    end
    if not valid() then return finish(false) end
    if close(goal,tolerance or 1) then return finish(true) end
    local path=Pathfinding:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=3})
    local ok=pcall(function() path:ComputeAsync(root.Position,goal) end)
    if not ok or path.Status~=Enum.PathStatus.Success or not valid() then
        pcall(function() path:Destroy() end)
        return finish(false)
    end
    local waypoints=path:GetWaypoints()
    pcall(function() path:Destroy() end)
    if #waypoints==0 then return finish(false) end
    local totalDeadline=os.clock()+20
    for i,waypoint in ipairs(waypoints) do
        if not valid() or os.clock()>=totalDeadline then return finish(false) end
        local limit=i==#waypoints and (tolerance or 1) or 1.8
        if not close(waypoint.Position,limit) then
            if waypoint.Action==Enum.PathWaypointAction.Jump then humanoid.Jump=true end
            humanoid:MoveTo(waypoint.Position)
            local deadline=math.min(totalDeadline,os.clock()+math.clamp((root.Position-waypoint.Position).Magnitude/math.max(humanoid.WalkSpeed,1)+2,2,5))
            while valid() and os.clock()<deadline and not close(waypoint.Position,limit) do task.wait(0.05) end
            if not valid() or not close(waypoint.Position,limit) then return finish(false) end
        end
    end
    if valid() and not close(goal,tolerance or 1) then
        humanoid:MoveTo(goal)
        local deadline=os.clock()+1.5
        while valid() and os.clock()<deadline and not close(goal,tolerance or 1) do task.wait(0.05) end
    end
    return finish(valid() and close(goal,tolerance or 1))
end
function mover.TweenToCoin(goal,canContinue)
    if mover.Owner=="combat" or typeof(goal)~="Vector3" then return false end
    local root,humanoid=localParts()
    local character=LP.Character
    if not root or not humanoid or humanoid.Health<=0 or root.Anchored or humanoid.Sit or humanoid.PlatformStand then return false end
    if mover.Owner~="farm" or mover.FarmRoot~=root then
        mover.Stop()
        mover.Owner="farm"
        if mover.Prepare then mover.Prepare() end
        mover.FarmRoot=root
        mover.FarmCharacter=character
        mover.FarmSaved={}
        mover.FarmHold=root.CFrame
        mover.FarmConn=RS.Heartbeat:Connect(function()
            if not running() or not state.AutoCoins or not round.InRound() or LP.Character~=character or not root.Parent or humanoid.Health<=0 then
                mover.Stop()
                return
            end
            for _,part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if mover.FarmSaved[part]==nil then mover.FarmSaved[part]=part.CanCollide end
                    if part.CanCollide then part.CanCollide=false end
                end
            end
            if mover.FarmHold and not mover.ActiveTween then root.CFrame=mover.FarmHold end
            root.AssemblyLinearVelocity=Vector3.zero
            root.AssemblyAngularVelocity=Vector3.zero
        end)
    end
    local token=mover.Token
    local function active()
        return running() and state.AutoCoins and mover.Token==token and mover.Owner=="farm" and LP.Character==character and root.Parent~=nil and humanoid.Health>0 and not root.Anchored and round.InRound()
    end
    local function valid() return active() and canContinue() end
    if not valid() then return false end
    local ignore={}
    for _,player in ipairs(Players:GetPlayers()) do if player.Character then table.insert(ignore,player.Character) end end
    local map=round.Map()
    local coins=map and map:FindFirstChild("CoinContainer")
    if coins then table.insert(ignore,coins) end
    local ray=params()
    ray.FilterDescendantsInstances=ignore
    pcall(function() ray.RespectCanCollide=true end)
    mover.FarmRay=ray
    local clearance=root.Size.Y/2+math.max(humanoid.HipHeight,0)
    if humanoid.RigType==Enum.HumanoidRigType.R6 then
        local leg=character:FindFirstChild("Left Leg") or character:FindFirstChild("Right Leg")
        clearance=clearance+(leg and leg.Size.Y or 2)
    end
    mover.FarmClearance=math.max(2,clearance)
    local floor=workspace:Raycast(goal+Vector3.new(0,0.5,0),Vector3.new(0,-10,0),ray)
    if not floor or floor.Normal.Y<0.5 then return false end
    local head=character:FindFirstChild("Head")
    local headOffset=head and (head.Position.Y-root.Position.Y) or 1.5
    local halfHead=head and head.Size.Y/2 or 0.5
    local headCenter=math.max(floor.Position.Y+halfHead,math.min(goal.Y,floor.Position.Y+halfHead+0.35))
    local y=headCenter-headOffset
    local target=Vector3.new(goal.X,y,goal.Z)
    local targetFrame=CFrame.new(target)*root.CFrame.Rotation
    local distance=(target-root.Position).Magnitude
    if distance<=0.25 then mover.FarmHold=targetFrame;return true end
    local duration=math.max(0.05,distance/math.max(state.TravelSpeed,1))
    mover.FarmHold=nil
    local tween=FarmTween:Create(root,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=targetFrame})
    mover.ActiveTween=tween
    local completed=false
    local connection=tween.Completed:Connect(function(status) completed=status==Enum.PlaybackState.Completed end)
    tween:Play()
    local deadline=os.clock()+duration+0.6
    while valid() and not completed and os.clock()<deadline do RS.Heartbeat:Wait() end
    connection:Disconnect()
    if mover.ActiveTween==tween then
        mover.ActiveTween=nil
        pcall(function() tween:Cancel();tween:Destroy() end)
    end
    if active() then mover.FarmHold=completed and targetFrame or root.CFrame else if mover.Owner=="farm" and mover.Token==token then mover.Stop() end end
    return completed and active() and (root.Position-target).Magnitude<=3
end
local farm={Done=setmetatable({},{__mode="k"}),Fails={},Avoid=setmetatable({},{__mode="k"}),BagHandled=false,Count=0,LastCollect=0,Status="Off"}
function farm.BagText() return Farm.describeBags(round.Bags) end
function farm.GunTarget()
    if not state.AutoGun or not round.InRound() or round.MyRole()=="Murderer" or round.Tool(LP,"Weapon_Gun") then return nil end
    local gun=round.GunDrop()
    if gun and gun:IsDescendantOf(workspace) and Inventory.position(gun) then return gun end
    return nil
end
function farm.AllowAutoShoot()
    return not state.AutoCoins or Farm.areAllBagsFull(round.Bags)
end
function farm.Reset()
    if mover.Owner=="farm" then mover.Stop() end
    Farm.reset(farm)
    farm.LastCollect=0
end
function farm.Surface()
    if mover.Owner=="farm" then mover.Stop() end
end
local function dangerAt(pos)
    if not state.AvoidMurderer or round.MyRole()=="Murderer" then return false end
    local _,threat=parts(round.Murderer())
    return threat and (threat.Position-pos).Magnitude<state.AvoidRadius or false
end
function farm.Step()
    if not running() or not state.AutoCoins or not round.InRound() or mover.Owner=="combat" then return end
    if farm.GunTarget() then
        farm.Surface()
        task.wait(0.15)
        return
    end
    if Farm.areAllBagsFull(round.Bags) then
        farm.Surface()
        if not farm.BagHandled and state.BagFullAction=="Reset Character" and not (state.AutoGun and round.MyRole()~="Murderer") then
            local _,h=localParts()
            if h and h.Health>0 then h.Health=0 end
        end
        farm.BagHandled=true
        task.wait(0.4)
        return
    end
    local root=localParts()
    local map=round.Map()
    local container=map and map:FindFirstChild("CoinContainer")
    if not root or not container then task.wait(0.3);return end
    local now=os.clock()
    if now-farm.LastCollect<state.CoinDelay then task.wait(0.1);return end
    local nearest,distance
    for _,coin in ipairs(container:GetChildren()) do
        if Farm.isCoin(coin) and not farm.Done[coin] and (farm.Avoid[coin] or 0)<=now and not Farm.isBagFull(Farm.bagOf(coin,round.Bags)) and not dangerAt(coin.Position) and (not state.SkipUpperCoins or coin.Position.Y-root.Position.Y<=6) then
            local d=(coin.Position-root.Position).Magnitude
            if not distance or d<distance then nearest,distance=coin,d end
        end
    end
    if not nearest then task.wait(0.3);return end
    local before=farm.Count
    local function valid()
        return running() and state.AutoCoins and round.InRound() and round.Map()==map and Farm.isCoin(nearest) and not Farm.areAllBagsFull(round.Bags) and not farm.GunTarget() and not dangerAt(nearest.Position)
    end
    farm.Status="Tweening to coin"
    local reached=mover.TweenToCoin(nearest.Position,valid)
    if reached and valid() then
        local expires=os.clock()+0.8
        while valid() and farm.Count==before and os.clock()<expires and mover.Owner~="combat" do task.wait(0.05) end
    end
    if farm.Count>before or not Farm.isCoin(nearest) then
        farm.Done[nearest]=true
        farm.LastCollect=os.clock()
    elseif mover.Owner~="combat" and not farm.GunTarget() then
        farm.Avoid[nearest]=os.clock()+4
    end
end
local connections={}
local function connect(signal,fn)
    local c=signal:Connect(function(...) if running() then fn(...) end end)
    table.insert(connections,c)
    return c
end
local speedHumanoid,speedOriginal
local function restoreSpeed()
    if speedHumanoid and speedOriginal~=nil then pcall(function() speedHumanoid.WalkSpeed=speedOriginal end) end
    speedHumanoid,speedOriginal=nil,nil
end
local function updateSpeed()
    local _,humanoid=localParts()
    if not state.WalkEnabled or mover.Owner~=nil or (state.AutoCoins and round.InRound()) or not humanoid or humanoid.Health<=0 then
        if speedHumanoid then restoreSpeed() end
        return
    end
    if speedHumanoid~=humanoid then
        restoreSpeed()
        speedHumanoid,speedOriginal=humanoid,humanoid.WalkSpeed
    end
    if humanoid.WalkSpeed~=state.WalkSpeed then humanoid.WalkSpeed=state.WalkSpeed end
end
local noclipSaved={}
local function restoreNoclip()
    for part,original in pairs(noclipSaved) do
        pcall(function()
            if part.Parent then
                part.CanCollide=original
            end
        end)
    end
    table.clear(noclipSaved)
end
local function noclipStep()
    local char=LP.Character
    if not state.Noclip or mover.Owner~=nil or (state.AutoCoins and round.InRound()) or not char then
        if next(noclipSaved) then restoreNoclip() end
        return
    end
    for _,part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if noclipSaved[part]==nil then
                noclipSaved[part]=part.CanCollide
            end
            if part.CanCollide then part.CanCollide=false end
        end
    end
    for part,original in pairs(noclipSaved) do
        if not part:IsDescendantOf(char) then
            if part.Parent then part.CanCollide=original end
            noclipSaved[part]=nil
        end
    end
end
mover.Prepare=function()
    restoreSpeed()
    restoreNoclip()
end
Hub:Section("Settings","PLAYER",false)
toggleUI("Settings","Anti AFK","AntiAFK")
Hub:Toggle("Settings","Walk Speed",false,function(v)
    state.WalkEnabled=v
    if not v then restoreSpeed() end
end)
sliderUI("Settings","Speed Value","WalkSpeed",16,120,1,"")
Hub:Toggle("Settings","Noclip",false,function(v)
    state.Noclip=v
    if not v then restoreNoclip() end
end)
connect(RS.Stepped,function()
    if state.Noclip or next(noclipSaved) then pcall(noclipStep) end
end)
connect(LP.Idled,function()
    if not state.AntiAFK then return end
    pcall(function()
        local virtual=game:GetService("VirtualUser")
        virtual:CaptureController()
        virtual:ClickButton2(Vector2.new())
    end)
end)
local speedElapsed=0
connect(RS.Heartbeat,function(dt)
    speedElapsed+=dt
    if speedElapsed<0.15 then return end
    speedElapsed=0
    if state.WalkEnabled or speedHumanoid then pcall(updateSpeed) end
end)
local lastMap=nil
local function resetRound()
    mover.Stop()
    farm.Reset()
    table.clear(round.Bags)
    round.Gun=nil
end
Hub:Section("Main","AUTO FARM")
local bagStatus=Hub:Label("Main","Coin Bag","Waiting")
Hub:Toggle("Main","Auto Farm",false,function(v) state.AutoCoins=v;if not v then farm.Surface() end end)
sliderUI("Main","Seconds Per Coin","CoinDelay",1,5,0.1," s")
sliderUI("Main","Travel Speed","TravelSpeed",15,100,1,"")
dropUI("Main","When Bag Is Full","BagFullAction",{"Wait","Reset Character"})
Hub:Section("Main","FARM SAFETY")
toggleUI("Main","Avoid Murderer","AvoidMurderer")
sliderUI("Main","Avoid Radius","AvoidRadius",8,60,1,"")
toggleUI("Main","Skip Upper Floor Coins","SkipUpperCoins")
Hub:Section("Visual","INVISIBLE")
local invisibleCharacter,invisibleAdded,invisibleRemoving
local invisibleSaved={}
local function restoreInvisiblePart(obj)
    local data=invisibleSaved[obj]
    if data then
        pcall(function() if obj.Parent then obj[data.property]=data.original end end)
        invisibleSaved[obj]=nil
    end
end
local function restoreInvisible()
    if invisibleAdded then invisibleAdded:Disconnect();invisibleAdded=nil end
    if invisibleRemoving then invisibleRemoving:Disconnect();invisibleRemoving=nil end
    for obj in pairs(invisibleSaved) do restoreInvisiblePart(obj) end
    invisibleCharacter=nil
end
local function hideInvisiblePart(obj)
    local property,value
    if obj:IsA("BasePart") then property,value="LocalTransparencyModifier",0.65
    elseif obj:IsA("Decal") or obj:IsA("Texture") then property,value="Transparency",math.max(obj.Transparency,0.65)
    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then property,value="Enabled",false end
    if not property then return end
    pcall(function()
        if not invisibleSaved[obj] then invisibleSaved[obj]={property=property,original=obj[property],value=value} end
        if obj[property]~=value then obj[property]=value end
    end)
end
local function invisibleStep()
    local char=LP.Character
    if not state.Invisible or not char then
        if invisibleCharacter then restoreInvisible() end
        return
    end
    if invisibleCharacter~=char then
        restoreInvisible()
        invisibleCharacter=char
        for _,obj in ipairs(char:GetDescendants()) do hideInvisiblePart(obj) end
        invisibleAdded=char.DescendantAdded:Connect(function(obj)
            if running() and state.Invisible and invisibleCharacter==char then hideInvisiblePart(obj) end
        end)
        invisibleRemoving=char.DescendantRemoving:Connect(function(obj) restoreInvisiblePart(obj) end)
    end
    for obj,data in pairs(invisibleSaved) do
        if obj.Parent and obj:IsDescendantOf(char) then
            pcall(function() if obj[data.property]~=data.value then obj[data.property]=data.value end end)
        else restoreInvisiblePart(obj) end
    end
end
local setInvisible,showInvisibleButton,paintInvisibleButton
showInvisibleButton,paintInvisibleButton=Hub:CreateFloatingToggle("Invisible",function()
    if setInvisible then setInvisible(not state.Invisible) end
end)
setInvisible=Hub:Toggle("Visual","Invisible",false,function(v)
    state.Invisible=v
    paintInvisibleButton(v)
    if v then invisibleStep() else restoreInvisible() end
end)
Hub:Toggle("Visual","Show Invisible Button",false,function(v)
    state.InvisibleButton=v
    showInvisibleButton(v)
end)
local invisibleBindName="AgonyMM2Invisible"
RS:BindToRenderStep(invisibleBindName,Enum.RenderPriority.Camera.Value+2,function()
    if running() and (state.Invisible or invisibleCharacter) then pcall(invisibleStep) end
end)
local fill,outline={},{}
for _,name in ipairs({"Highlight","Outline"}) do
    Hub:Section("Visual",string.upper(name))
    local group=name=="Highlight" and fill or outline
    for _,role in ipairs({"Everyone","Innocent","Sheriff","Murderer","Hero"}) do
        group[role]=false
        Hub:Toggle("Visual",name.." "..role,false,function(v) group[role]=v end)
    end
end
Hub:Section("Visual","X-RAY")
toggleUI("Visual","X-Ray","Xray")
sliderUI("Visual","X-Ray Transparency","XrayTransparency",0,100,5,"%")
Hub:Section("Visual","GUN DROP")
toggleUI("Visual","Gun Drop Name","GunName")
toggleUI("Visual","Gun Drop Highlight","GunFill")
toggleUI("Visual","Gun Drop Outline","GunOutline")
local colors={Innocent=Color3.fromRGB(60,255,100),Sheriff=Color3.fromRGB(60,120,255),Murderer=Color3.fromRGB(255,60,60),Hero=Color3.fromRGB(255,240,60)}
local highlights={}
local gunHighlight,gunBillboard
local transparent={}
local function restoreXray()
    for p,v in pairs(transparent) do if p.Parent then p.LocalTransparencyModifier=v end end
    table.clear(transparent)
end
local function visualStep()
    for _,p in ipairs(Players:GetPlayers()) do
        local c=p.Character
        local role=round.Role(p)
        local f=fill.Everyone or fill[role]
        local o=outline.Everyone or outline[role]
        local h=highlights[p]
        if p~=LP and c and round.IsAlive(p) and (f or o) then
            if not h or h.Adornee~=c then
                if h then h:Destroy() end
                h=Instance.new("Highlight")
                h.Name="AgonyMM2Role"
                h.Adornee=c
                h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent=c
                highlights[p]=h
            end
            local col=colors[role] or Color3.new(1,1,1)
            h.FillColor=col
            h.OutlineColor=col
            h.FillTransparency=f and 0.5 or 1
            h.OutlineTransparency=o and 0 or 1
        elseif h then h:Destroy();highlights[p]=nil end
    end
    for p,h in pairs(highlights) do if not p.Parent then h:Destroy();highlights[p]=nil end end
    local gun=round.GunDrop()
    if gun and not gun:IsA("BasePart") then gun=gun:FindFirstChildWhichIsA("BasePart",true) end
    if gun and (state.GunFill or state.GunOutline or state.GunName) then
        if not gunHighlight or gunHighlight.Adornee~=gun then
            if gunHighlight then gunHighlight:Destroy() end
            if gunBillboard then gunBillboard:Destroy() end
            gunHighlight=Instance.new("Highlight")
            gunHighlight.Adornee=gun
            gunHighlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
            gunHighlight.FillColor=colors.Sheriff
            gunHighlight.OutlineColor=colors.Sheriff
            gunHighlight.Parent=gun
            gunBillboard=Instance.new("BillboardGui")
            gunBillboard.Adornee=gun
            gunBillboard.AlwaysOnTop=true
            gunBillboard.Size=UDim2.fromOffset(120,28)
            gunBillboard.StudsOffset=Vector3.new(0,2,0)
            gunBillboard.Parent=gun
            local l=Instance.new("TextLabel")
            l.Size=UDim2.fromScale(1,1);l.BackgroundTransparency=1;l.Text="[ GUN DROP ]";l.TextColor3=colors.Sheriff;l.TextStrokeTransparency=0.3;l.TextScaled=true;l.Font=Enum.Font.GothamBold;l.Parent=gunBillboard
        end
        gunHighlight.Enabled=state.GunFill or state.GunOutline
        gunHighlight.FillTransparency=state.GunFill and 0.5 or 1
        gunHighlight.OutlineTransparency=state.GunOutline and 0 or 1
        gunBillboard.Enabled=state.GunName
    else
        if gunHighlight then gunHighlight:Destroy();gunHighlight=nil end
        if gunBillboard then gunBillboard:Destroy();gunBillboard=nil end
    end
    local map=round.Map()
    if state.Xray and map then
        for p,v in pairs(transparent) do
            if not p:IsDescendantOf(map) then if p.Parent then p.LocalTransparencyModifier=v end;transparent[p]=nil end
        end
        for _,p in ipairs(map:GetDescendants()) do
            if p:IsA("BasePart") and p.Transparency<0.95 and p.CanCollide then
                if transparent[p]==nil then transparent[p]=p.LocalTransparencyModifier end
                p.LocalTransparencyModifier=math.max(transparent[p],state.XrayTransparency/100)
            end
        end
    elseif next(transparent) then restoreXray() end
end
Hub:Section("Combat","ROLE AUTOMATION")
toggleUI("Combat","Auto Kill As Murderer","AutoKill")
toggleUI("Combat","Auto Shoot As Sheriff","AutoShoot")
toggleUI("Combat","Auto Get Gun Drop","AutoGun")
Hub:Section("Combat","SILENT AIM")
toggleUI("Combat","Silent Aim","Silent")
toggleUI("Combat","Pierce Bullet","Pierce")
dropUI("Combat","Aim Method","AimMethod",{"Hook Method","Spoof Method"})
local hitboxes={}
local function restoreHitbox(part,original)
    pcall(function()
        if part.Parent then
            part.Size=original.size
            part.Transparency=original.transparency
            part.CanCollide=false
            part.CanQuery=original.query
            part.CanCollide=original.collide
        end
    end)
    hitboxes[part]=nil
end
local function restoreAllHitboxes()
    for part,original in pairs(hitboxes) do restoreHitbox(part,original) end
end
local function hitboxStep()
    if not state.Hitbox or not round.InRound() then
        if next(hitboxes) then restoreAllHitboxes() end
        return
    end
    local valid={}
    local size=Vector3.new(state.HitboxSize,state.HitboxSize,state.HitboxSize)
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP and round.IsAlive(p) then
            local _,root=parts(p)
            if root and root:IsA("BasePart") then
                valid[root]=true
                if not hitboxes[root] then hitboxes[root]={size=root.Size,transparency=root.Transparency,collide=root.CanCollide,query=root.CanQuery} end
                pcall(function()
                    if root.Size~=size then root.Size=size end
                    if root.Transparency~=state.HitboxTransparency/100 then root.Transparency=state.HitboxTransparency/100 end
                    if root.CanCollide then root.CanCollide=false end
                    if not root.CanQuery then root.CanQuery=true end
                end)
            end
        end
    end
    for part,original in pairs(hitboxes) do
        if not valid[part] then restoreHitbox(part,original) end
    end
end
Hub:Section("Combat","HITBOX")
Hub:Toggle("Combat","Hitbox Expander",false,function(v)
    state.Hitbox=v
    if not v then restoreAllHitboxes() end
end)
sliderUI("Combat","Hitbox Size","HitboxSize",2,30,1,"")
sliderUI("Combat","Hitbox Transparency","HitboxTransparency",0,100,1,"%")
Hub:Section("Combat","AIMLOCK")
toggleUI("Combat","Aimlock Murderer","AimlockMurderer")
toggleUI("Combat","Aimlock Sheriff","AimlockSheriff")
toggleUI("Combat","Wall Check (Aimlock)","AimlockWallCheck")
local hitboxElapsed=0
connect(RS.Heartbeat,function(dt)
    if not state.Hitbox and not next(hitboxes) then return end
    hitboxElapsed+=dt
    if hitboxElapsed>=0.1 then
        hitboxElapsed=0
        pcall(hitboxStep)
    end
end)
local aimlockRay=params()
local lockName="AgonyMM2Aimlock"
local function aimlockStep(dt)
    if not running() or (not state.AimlockMurderer and not state.AimlockSheriff) or not round.InRound() then return end
    local cam=workspace.CurrentCamera
    local character=LP.Character
    local origin=character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
    if not cam or not origin then return end
    local current=cam.CFrame
    local best,bestDot=nil,-math.huge
    local function consider(target)
        if not target or target==LP or not round.IsAlive(target) then return end
        local char,root=parts(target)
        local bone=char and (char:FindFirstChild("Head") or root)
        if not bone then return end
        local dir=bone.Position-current.Position
        if dir.Magnitude<0.01 then return end
        if state.AimlockWallCheck then
            aimlockRay.FilterDescendantsInstances={character,char}
            if workspace:Raycast(origin.Position,bone.Position-origin.Position,aimlockRay) then return end
        end
        local dot=current.LookVector:Dot(dir.Unit)
        if dot>bestDot then best,bestDot=bone,dot end
    end
    if state.AimlockMurderer then consider(round.Murderer()) end
    if state.AimlockSheriff then consider(round.Sheriff()) end
    if best then
        local alpha=1-math.pow(0.82,math.clamp(dt,0,0.1)*60)
        cam.CFrame=current:Lerp(CFrame.lookAt(current.Position,best.Position),alpha)
    end
end
RS:BindToRenderStep(lockName,Enum.RenderPriority.Camera.Value+1,function(dt) pcall(aimlockStep,dt) end)
Hub:Section("Combat","PREDICTION SETTINGS")
dropUI("Combat","Prediction Mode","PredictionMode",{"Dynamic","Linear","Acceleration"})
toggleUI("Combat","Wall Check","WallCheck")
sliderUI("Combat","Horizontal Prediction","Horizontal",0,350,5,"%")
sliderUI("Combat","Vertical Prediction","Vertical",0,350,5,"%")
sliderUI("Combat","Simulation Divider","SimulationDivider",1,50,1,"")
sliderUI("Combat","Prediction Interval","PredictionInterval",10,500,10," ms")
sliderUI("Combat","Ping Update Rate","PingRate",10,1000,10," ms")
toggleUI("Combat","Prioritize Your Ping","UsePing")
sliderUI("Combat","Manual Ping Prediction","ManualPing",10,500,5," ms")
toggleUI("Combat","Predict Jump","PredictJump")
toggleUI("Combat","Predict Lag","PredictLag")
local previousSamples=setmetatable({},{__mode="k"})
local nextPing=0
local pingValue=0.12
local function predict(root)
    local now=os.clock()
    if now>=nextPing then pingValue=ping();nextPing=now+state.PingRate/1000 end
    local p=state.UsePing and pingValue or state.ManualPing/1000
    local dt=math.clamp(p+0.05,0.01,0.65)/state.SimulationDivider
    if state.PredictionMode=="Linear" then dt=state.ManualPing/1000/state.SimulationDivider end
    local v=root.AssemblyLinearVelocity
    local vel=Vector3.new(v.X*state.Horizontal/100,state.PredictJump and v.Y*state.Vertical/100 or 0,v.Z*state.Horizontal/100)
    local sample=previousSamples[root]
    if not sample or now-sample.t>=state.PredictionInterval/1000 then
        local a=sample and (v-sample.v)/math.max(now-sample.t,0.01) or Vector3.zero
        if a.Magnitude>100 then a=a.Unit*100 end
        sample={t=now,v=v,a=a};previousSamples[root]=sample
    end
    local result=root.Position+vel*dt
    if state.PredictionMode=="Acceleration" or state.PredictLag then result+=sample.a*(dt*dt*0.5) end
    return result
end
local ray=params()
local function visible(target)
    local root=localParts()
    local c,r=parts(target)
    if not root or not r then return false end
    ray.FilterDescendantsInstances={LP.Character,c}
    return workspace:Raycast(root.Position,r.Position-root.Position,ray)==nil
end
local function findAim()
    local role=round.MyRole()
    if not running() or not round.InRound() or (role~="Sheriff" and role~="Hero") then return end
    local target=round.Murderer()
    local _,r=parts(target)
    if not r or not round.IsAlive(target) then return end
    if state.WallCheck and not state.Pierce and not visible(target) then return end
    return predict(r)
end
local function equip(tag)
    local tool=round.Tool(LP,tag)
    local _,h=localParts()
    if tool and h and tool.Parent~=LP.Character then h:EquipTool(tool);task.wait(0.1) end
    return tool and tool.Parent==LP.Character and tool or nil
end
local function gunRemote(tool)
    local remote=tool and tool:FindFirstChild("Shoot")
    return remote and remote:IsA("RemoteEvent") and remote or nil
end
local function shoot(point,gun)
    local root=localParts()
    local remote=gunRemote(gun)
    if not point or not root or not remote then return false end
    local a=root:FindFirstChild("GunRaycastAttachment")
    local origin=a and a.WorldCFrame or root.CFrame
    if state.Pierce then origin=CFrame.lookAt(point+Vector3.new(2,0,0),point) end
    remote:FireServer(origin,CFrame.new(point))
    return true
end
local originalMethods={}
local function unhook()
    for k,item in pairs(originalMethods) do
        pcall(function() if weaponService[k]==item.wrapper then weaponService[k]=item.original end end)
    end
    table.clear(originalMethods)
end
local function ensureHook()
    if not weaponService or next(originalMethods) then return end
    for _,k in ipairs({"GetMouseTargetCFrame","GetTargetPosition"}) do
        local old=weaponService[k]
        if type(old)=="function" then
            local wrapper=function(...)
                if running() and state.Silent and state.AimMethod=="Hook Method" and LP.Character and round.Tool(LP,"Weapon_Gun") and round.Tool(LP,"Weapon_Gun").Parent==LP.Character then
                    local ok,point=pcall(findAim)
                    if ok and point then return CFrame.new(point) end
                end
                return old(...)
            end
            local ok=pcall(function() weaponService[k]=wrapper end)
            if ok then originalMethods[k]={original=old,wrapper=wrapper} end
        end
    end
end
local hookedGun,activation
local lastShot=0
local function bindSpoof()
    local gun=round.Tool(LP,"Weapon_Gun")
    if gun and gun.Parent~=LP.Character then gun=nil end
    if hookedGun==gun then return end
    if activation then activation:Disconnect();activation=nil end
    hookedGun=gun
    if gun then
        activation=gun.Activated:Connect(function()
            if not running() or not state.Silent or (state.AimMethod~="Spoof Method" and not state.Pierce) or os.clock()-lastShot<1 then return end
            local point=findAim()
            if point then lastShot=os.clock();pcall(shoot,point,gun) end
        end)
    end
end
local function withMove(target,canContinue,action,tolerance)
    if not canContinue() then return end
    local goal=type(target)=="function" and target() or target
    if not goal then return end
    if mover.Walk("combat",goal,canContinue,tolerance or 2) and canContinue() then
        local ok,err=pcall(action)
        if not ok then warn("[AGONY MM2]",err) end
    end
end
local function combatStep()
    bindSpoof()
    if not round.InRound() then return end
    local role=round.MyRole()
    local root=localParts()
    if not root then return end
    if state.AutoKill and role=="Murderer" then
        local nearest,distance
        for _,p in ipairs(Players:GetPlayers()) do
            local _,r=parts(p)
            if p~=LP and r and round.IsAlive(p) then
                local d=(r.Position-root.Position).Magnitude
                if not distance or d<distance then nearest,distance=p,d end
            end
        end
        local knife=nearest and equip("Weapon_Knife")
        if knife then
            local function valid()
                return running() and state.AutoKill and round.InRound() and round.MyRole()=="Murderer" and round.IsAlive(nearest) and knife.Parent==LP.Character
            end
            withMove(function() local _,r=parts(nearest);return r and r.Position end,valid,function()
                local me=localParts()
                local _,r=parts(nearest)
                if me and r and (me.Position-r.Position).Magnitude<=5 then knife:Activate() end
            end,2)
        end
    else
        local drop=farm.GunTarget()
        if drop then
            local function valid()
                return running() and farm.GunTarget()==drop
            end
            withMove(function() return Inventory.position(drop) end,valid,function()
                local t=os.clock()
                while valid() and os.clock()-t<1.25 do task.wait(0.1) end
            end,0.8)
            return
        end
        if state.AutoShoot and (role=="Sheriff" or role=="Hero" or (role~="Murderer" and round.Tool(LP,"Weapon_Gun"))) and farm.AllowAutoShoot() and os.clock()-lastShot>=1.5 then
            if state.AutoCoins then farm.Surface() end
            local gun=equip("Weapon_Gun")
            local point=findAim()
            if gun and point and state.AutoShoot and round.InRound() and farm.AllowAutoShoot() then
                lastShot=os.clock()
                shoot(point,gun)
            end
        end
    end
end
Hub:OnDestroy(function()
    pcall(function() RS:UnbindFromRenderStep(invisibleBindName) end)
    restoreInvisible()
    restoreSpeed()
    restoreNoclip()
    restoreAllHitboxes()
    pcall(function() RS:UnbindFromRenderStep(lockName) end)
    pcall(farm.Surface)
    pcall(mover.Stop)
    unhook()
    if activation then activation:Disconnect() end
    for _,c in ipairs(connections) do c:Disconnect() end
    for _,h in pairs(highlights) do h:Destroy() end
    if gunHighlight then gunHighlight:Destroy() end
    if gunBillboard then gunBillboard:Destroy() end
    restoreXray()
end)
connect(LP.CharacterAdded,function() restoreInvisible();restoreSpeed();restoreNoclip();restoreAllHitboxes();pcall(mover.Stop);farm.Reset();table.clear(previousSamples) end)
task.spawn(function()
    task.wait(3)
    if not running() then return end
    local remotes=Storage:FindFirstChild("Remotes") or Storage:WaitForChild("Remotes",10)
    local gameplay=remotes and (remotes:FindFirstChild("Gameplay") or remotes:WaitForChild("Gameplay",10))
    if not running() then return end
    local function watch(n,fn)
        local r=gameplay and gameplay:FindFirstChild(n)
        if r and r:IsA("RemoteEvent") then connect(r.OnClientEvent,fn) end
    end
    watch("RoleSelect",function() resetRound() end)
    watch("CoinsStarted",function(data) Round.coinsStarted(round,farm,data) end)
    watch("CoinCollected",function(id,amount,limit)
        local key=tostring(id);local bag=round.Bags[key] or {Amount=0,Limit=0}
        bag.Amount=tonumber(amount) or bag.Amount;bag.Limit=tonumber(limit) or bag.Limit;round.Bags[key]=bag;farm.Count+=1
    end)
    watch("VictoryScreen",resetRound)
    watch("PlayerDataChanged",function(data) if type(data)=="table" then eventRoundData.PlayerData=data;if next(data)==nil then resetRound() end end end)
    while running() do
        if not running() then break end
        if not roundData then roundData=module("Modules","CurrentRoundClient") end
        if not weaponService then weaponService=module("ClientServices","WeaponService") end
        if state.Silent and state.AimMethod=="Hook Method" then pcall(ensureHook) elseif next(originalMethods) then unhook() end
        local map=round.Map()
        if map~=lastMap then
            if lastMap and not map then resetRound() end
            lastMap=map
        end
        local ok,err=pcall(visualStep)
        if not ok then warn("[AGONY VISUAL]",err) end
        bagStatus.Text=farm.BagText()
        task.wait(0.3)
    end
end)
task.spawn(function()
    task.wait(3)
    while running() do
        if not state.AutoCoins or not round.InRound() then
            if mover.Owner=="farm" then pcall(farm.Surface) end
            farm.Status=state.AutoCoins and "Waiting for round" or "Off"
            task.wait(0.3)
        elseif mover.Owner=="combat" then task.wait(0.15)
        else
            local ok,err=pcall(farm.Step)
            if not ok then farm.Surface();farm.Status="Farm error";warn("[AGONY FARM]",err);task.wait(0.5) end
            task.wait()
        end
    end
end)
task.spawn(function()
    task.wait(3)
    while running() do
        local ok,err=pcall(combatStep)
        if not ok then if mover.Owner=="combat" then mover.Stop() end;warn("[AGONY COMBAT]",err) end
        task.wait(0.3)
    end
end)
return Hub
