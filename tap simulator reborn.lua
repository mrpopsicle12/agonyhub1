if game.PlaceId~=72858262610964 then
warn("[AGONY HUB] Tap Simulator Reborn only. Unsupported PlaceId: "..tostring(game.PlaceId))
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
local function ui(class, parent, props, legacy)
local x = Instance.new(class)
for k, v in pairs(props or {}) do
x[k] = v
end
if not legacy and parent and pageOrders[parent] and x:IsA("GuiObject") then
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
screen:SetAttribute("TS2ScreenHideKeep",true)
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
local function gamesIcon(parent,fallback)
fallback.Visible=false
local holder=ui("Frame",parent,{Size=UDim2.fromOffset(30,30),Position=UDim2.fromOffset(9,6),BackgroundTransparency=1,BorderSizePixel=0})
local body=rounded(ui("Frame",holder,{Size=UDim2.fromOffset(27,17),Position=UDim2.fromOffset(1.5,6.5),BackgroundTransparency=1,BorderSizePixel=0}),6)
local edge=stroke(body,C.muted,0,2)
local pieces={}
local function piece(x,y,w,h,r)
local part=rounded(ui("Frame",holder,{Size=UDim2.fromOffset(w,h),Position=UDim2.fromOffset(x,y),BackgroundColor3=C.muted,BorderSizePixel=0}),r)
pieces[#pieces+1]=part
end
piece(6,13.5,9,2.5,1)
piece(9.25,10.25,2.5,9,1)
piece(19,10,3,3,2)
piece(22.5,13.5,3,3,2)
piece(15.5,13.5,3,3,2)
piece(19,17,3,3,2)
return function(color)
edge.Color=color
for _,part in ipairs(pieces)do part.BackgroundColor3=color end
end
end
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
local symbols={Home="⌂",Settings="⚙",Main="▦",Farm="◆",Egg="◇",Boss="✦",Trade="⇄",Event="★",Games="◇",Island="⌖"}
local index=label(b,symbols[name] or string.format("%02d",i),UDim2.new(0,34,1,0),UDim2.fromOffset(7,0),25)
index.TextXAlignment=Enum.TextXAlignment.Center
index.TextColor3=C.muted
local iconSize=math.min(30,h-6)
local tabIcon=addIcon(b,index,(options.TabIcons or {})[name],UDim2.fromOffset(iconSize,iconSize),UDim2.fromOffset(9+(30-iconSize)/2,(h-iconSize)/2),C.muted)
local customTint=name=="Games"and gamesIcon(b,index)or nil
local text=label(b,name,UDim2.new(1,-65,1,0),UDim2.fromOffset(48,0),13)
text.TextTruncate=Enum.TextTruncate.AtEnd
local rail=rounded(ui("Frame",b,{Size=UDim2.new(0,3,1,-14),Position=UDim2.fromOffset(1,7),BackgroundColor3=C.red,BorderSizePixel=0,Visible=false}),2)
local arrow=label(b,">",UDim2.new(0,13,1,0),UDim2.new(1,-17,0,0),12)
arrow.TextColor3=C.muted
local outline=stroke(b,C.line,0.65)
tabs[name]=b
tabDecor[name]={rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon,customTint=customTint}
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
local function appearanceChanged()
    if type(options.OnAppearanceChanged)=="function"then pcall(options.OnAppearanceChanged)end
end
function Hub:SetPrivacy(value)
    local changed=identityHidden~=(value==true)
    identityHidden=value==true
    refreshPrivacy()
    if changed then appearanceChanged()end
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
if decor.customTint then decor.customTint(active and C.red or C.muted)end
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
    local knob=rounded(ui("Frame",hit,{Size=UDim2.fromOffset(20,20),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new(0,10,0.5,0),BackgroundColor3=C.white,BorderSizePixel=0,Active=true,ZIndex=3}),10)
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
    local before=uiScalePercent
    uiScalePercent=percent(value,uiScalePercent,50,100)
    if setScaleSlider then setScaleSlider(uiScalePercent,true) end
    resize()
    if before~=uiScalePercent then appearanceChanged()end
    return uiScalePercent
end
function Hub:SetUITransparency(value)
    local before=uiTransparencyPercent
    uiTransparencyPercent=percent(value,uiTransparencyPercent,0,80)
    for obj,base in pairs(surfaces) do
        if obj.Parent then obj.BackgroundTransparency=base+(1-base)*uiTransparencyPercent/100 end
    end
    if setTransparencySlider then setTransparencySlider(uiTransparencyPercent,true) end
    if before~=uiTransparencyPercent then appearanceChanged()end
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
for _,row in ipairs(pages.Settings:GetChildren())do
    if row:IsA("GuiObject")then row.LayoutOrder=row.LayoutOrder-100 end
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
Hub.Integration={
    Screen=screen,Window=window,Content=content,Side=side,Scale=scale,Tabs=tabs,Float=float,
    UI=function(class,parent,props)return ui(class,parent,props,true)end
}
local duration=math.clamp(tonumber(options.LoadingTime)or 3,0,3)
local integrationReady=options.DeferReady~=true
local finished=false
function Hub:MarkReady() integrationReady=true end
local function finish()
    if finished or not alive or screen.Parent~=pg then return end
    finished=true
    loading:Destroy()
    float.Visible=true
    if options.OpenOnLoad then window.Visible=true end
end
task.spawn(function()
    while alive and screen.Parent==pg and not finished do
        local progress=duration==0 and 1 or math.clamp((os.clock()-loadingStarted)/duration,0,1)
        barFill.Size=UDim2.fromScale(progress,1)
        barLabel.Text="Loading... "..tostring(math.floor(progress*100)).."%"
        if progress>=1 and integrationReady then finish();return end
        task.wait(0.05)
    end
end)
return Hub
end
return Library
end)()
local startup={}
local function launch()
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local Lighting=game:GetService("Lighting")
local Http=game:GetService("HttpService")
local player=assert(
Players.LocalPlayer,
"LocalPlayer not found"
)
local pg=player:WaitForChild("PlayerGui",15)
assert(pg,"PlayerGui not found")
local env=_G
if type(getgenv)=="function"then
local ok,value=pcall(getgenv)
if ok and type(value)=="table"then
env=value
end
end
local consolePrint,consoleWarn=print,warn
local function print(...)
if env.AGONY_DEBUG==true then consolePrint(...)end
end
local function warn(...)
if env.AGONY_DEBUG==true then consoleWarn(...)end
end
local already={}
for _,key in ipairs({
"AGONY_DEV_CLEANUP",
"AgonyV85Cleanup",
"AgonyV7Cleanup"
})do
local f=_G[key]or env[key]
if type(f)=="function"
and not already[f]then
already[f]=true
pcall(f)
end
end
do
local oldNames={
AgonyHubV7=true,AgonyHubV85=true,AgonyHubV110=true,
AgonyHubV111=true,AgonyHubV112=true,AgonyHubV113=true,
AgonyHubV114=true,AgonyHubV115=true,AgonyHubV116=true,
AgonyHubV117=true,AgonyHubV118=true,AgonyHubV119=true,
AgonyFloatingGUI=true
}
local function clearOldAgonyGui(parent)
if typeof(parent)~="Instance"then return end
for _,old in ipairs(parent:GetChildren())do
if oldNames[old.Name]and old:IsA("ScreenGui")then
old:Destroy()
end
end
end
pcall(clearOldAgonyGui,pg)
pcall(function()
if type(gethui)=="function"then
clearOldAgonyGui(gethui())
end
end)
pcall(function()
clearOldAgonyGui(game:GetService("CoreGui"))
end)
end
local alive=true
local conns={}
local function on(signal,handler)
local c=signal:Connect(handler)
table.insert(conns,c)
return c
end
local function ui(class,parent,props)
local x=Instance.new(class)
for k,v in pairs(props or{})do
x[k]=v
end
x.Parent=parent
return x
end
local function rounded(x,r)
ui("UICorner",x,{
CornerRadius=UDim.new(0,r or 8)
})
return x
end
local function currentRoot()
local ch=player.Character
return ch and ch:FindFirstChild(
"HumanoidRootPart"
)
end
local function currentHum()
local ch=player.Character
return ch and ch:FindFirstChildOfClass(
"Humanoid"
)
end
local function getRemote(path,cls)
local x=RS
for _,segment in ipairs(path)do
x=x and x:FindFirstChild(segment)
end
return x
and(not cls or x:IsA(cls))
and x
or nil
end
local function waiting(active,period)
local untilTime=os.clock()+period
while alive
and active()
and os.clock()<untilTime do
task.wait(math.min(
0.06,
math.max(
0.01,
untilTime-os.clock()
)
))
end
return alive and active()
end
local function has(s,word)
return tostring(s):lower():find(
word,
1,
true
)~=nil
end
if env.AGONY_TAP_JOB~=game.JobId then
env.AGONY_TAP_JOB=game.JobId
env.AGONY_TAP_SEQUENCE=21
end
local tapSeq=tonumber(
env.AGONY_TAP_SEQUENCE
)or 21
if env.AGONY_HATCH_JOB~=game.JobId then
env.AGONY_HATCH_JOB=game.JobId
env.AGONY_HATCH_SEQUENCE=1
end
local hatchSeq=math.max(1,math.floor(tonumber(env.AGONY_HATCH_SEQUENCE)or 1))
local uid="AGONY-"..tostring(player.UserId)
local eggMode=nil
local eggToken=0
local eggSelected="Basic"
local lastHatch=-math.huge
local busyMovement=false
local tradePaused=false
local incomingTradePaused=false
local function hatchTradePaused()
return tradePaused or incomingTradePaused
end
local bossPresent=false
local bossFighting=false
local flags={
best=false,
tap=false,
chest=false,
quest=false,
rebirth=false,
boss=false
}
local tokens={
best=0,
tap=0,
chest=0,
quest=0,
rebirth=0,
boss=0
}
local setters={}
local C={
bg=Color3.fromRGB(15,12,17),
side=Color3.fromRGB(25,17,23),
card=Color3.fromRGB(34,24,31),
selected=Color3.fromRGB(86,25,40),
blue=Color3.fromRGB(255,72,91),
white=Color3.fromRGB(255,241,245),
muted=Color3.fromRGB(168,144,155),
red=Color3.fromRGB(255,53,78),
green=Color3.fromRGB(79,221,161),
amber=Color3.fromRGB(255,172,93),
line=Color3.fromRGB(78,39,49),
deep=Color3.fromRGB(19,14,21)
}
local uiDesign={tabs={},logos={}}
function uiDesign.stroke(parent,color,transparency,thickness)
return ui("UIStroke",parent,{Color=color or C.line,
Transparency=transparency or 0,Thickness=thickness or 1,
ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
end
function uiDesign.gradient(parent,first,last,rotation)
return ui("UIGradient",parent,{Color=ColorSequence.new(first,last),Rotation=rotation or 0})
end
function uiDesign.animate(instance,properties,duration)
Tween:Create(instance,TweenInfo.new(duration or 0.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),properties):Play()
end
local function label(parent,str,size,pos,font)
return ui("TextLabel",parent,{
Text=str,
Size=size,
Position=pos or UDim2.new(),
BackgroundTransparency=1,
TextColor3=C.white,
Font=Enum.Font.GothamBold,
TextSize=font or 12,
TextXAlignment=Enum.TextXAlignment.Left
})
end
local function button(parent,str,size,pos)
return rounded(ui("TextButton",parent,{
Text=str,
Size=size,
Position=pos or UDim2.new(),
BackgroundColor3=C.card,
BorderSizePixel=0,
TextColor3=C.white,
Font=Enum.Font.GothamMedium,
TextSize=12,
AutoButtonColor=false
}),8)
end
local function notice(b,msg)
local old=b.Text
b.Text=msg
task.delay(1.4,function()
if alive
and b.Parent
and b.Text==msg then
b.Text=old
end
end)
end
local configStateChanged=nil
startup.abort=function()
alive=false
if startup.restore then pcall(startup.restore)end
for _,connection in ipairs(conns)do pcall(function()connection:Disconnect()end)end
local root=pg:FindFirstChild("AgonyHubV118")
if root and root:GetAttribute("AgonyStandaloneUI")==true then pcall(function()root:Destroy()end)end
end
local hub=AgonyUI.Create({
Id="AgonyHubV118",Version="11.9.194",Developer="mrpopsicle12",HideUsername=true,
UIScale=100,UITransparency=0,LoadingTime=3,DeferReady=true,OpenOnLoad=false,
DiscordURL="https://discord.gg/PNrfkj73eT",
TikTokURL="https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
LogoURL="https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",
UseCustomCommunityIcons=false,
Tabs={"Home","Main","Farm","Egg","Event","Games","Island","Boss","Trade","Settings"},
Descriptions={Main="Pets, Quests & Index",Farm="Tapping, Rebirth & Skills",Egg="Normal Egg Automation",Event="",Games="Treasure Hunt & Minigames",Island="Manual Island Teleport",Boss="Blazing Sovereign",Trade="Rarity auto trade / incoming gifts",Settings="Settings & Config Sharing"},
TabIcons={
Home="rbxassetid://10723407389",Main="rbxassetid://10723424838",Farm="rbxassetid://10734975692",Egg="rbxassetid://10723345518",Event="rbxassetid://10734918735",
Island="rbxassetid://10734910680",Boss="rbxassetid://10734962068",Trade="rbxassetid://10709768019",Settings="rbxassetid://10734950309"
},
OnAppearanceChanged=function()if type(configStateChanged)=="function"then configStateChanged()end end
})
local screen,window,content,side,scale,tabs,float=hub.Integration.Screen,hub.Integration.Window,hub.Integration.Content,hub.Integration.Side,hub.Integration.Scale,hub.Integration.Tabs,hub.Integration.Float
local floating=screen
local pages=hub.Pages
ui=hub.Integration.UI
hub:Home("Home")
startup.abort=function()
alive=false
if startup.restore then pcall(startup.restore)end
for _,connection in ipairs(conns)do pcall(function()connection:Disconnect()end)end
pcall(function()hub:Destroy()end)
end
function uiDesign.bindScrollCanvas(frame,layout,bottomPadding)
frame.AutomaticCanvasSize=Enum.AutomaticSize.None
frame.Active=true
frame.ScrollingEnabled=true
frame.ClipsDescendants=true
local pending=false
local function refresh()
if not alive or not frame.Parent or not layout.Parent then return end
local factor=math.max(scale.Scale,0.01)
local height=math.ceil(layout.AbsoluteContentSize.Y/factor)+bottomPadding
local wanted=UDim2.fromOffset(0,math.max(0,height))
if frame.CanvasSize~=wanted then frame.CanvasSize=wanted end
end
local function schedule()
if pending then return end
pending=true
task.defer(function()
pending=false
refresh()
end)
end
on(layout:GetPropertyChangedSignal("AbsoluteContentSize"),schedule)
on(scale:GetPropertyChangedSignal("Scale"),schedule)
on(frame:GetPropertyChangedSignal("AbsoluteWindowSize"),schedule)
on(frame:GetPropertyChangedSignal("Visible"),schedule)
on(frame.ChildAdded,schedule)
on(frame.ChildRemoved,schedule)
schedule()
end
local function card(page,str)
local frame=rounded(ui("Frame",page,{
Size=UDim2.new(1,-12,0,49),
BackgroundColor3=C.card,
BorderSizePixel=0
}),8)
local t=label(
frame,
str,
UDim2.new(1,-193,1,0),
UDim2.fromOffset(17,0),
13
)
t.TextYAlignment=Enum.TextYAlignment.Center
t.TextTruncate=Enum.TextTruncate.AtEnd
uiDesign.stroke(frame,C.line,0.32)
local accent=rounded(ui("Frame",frame,{Size=UDim2.fromOffset(3,25),Position=UDim2.new(0,5,0.5,-12),BackgroundColor3=C.red,BackgroundTransparency=0.35,BorderSizePixel=0}),2)
return frame
end
local function rightButton(parent,str)
local b=button(
parent,
str,
UDim2.fromOffset(150,30),
UDim2.new(1,-161,0.5,-15)
)
b.BackgroundColor3=C.selected
uiDesign.stroke(b,C.red,0.55)
return b
end
local function toggle(frame,fn)
local state=false
local b=button(
frame,
"",
UDim2.fromOffset(50,26),
UDim2.new(1,-62,0.5,-13)
)
b.BackgroundColor3=C.deep
local outline=uiDesign.stroke(b,C.line,0.1)
local knob=rounded(ui("Frame",b,{Size=UDim2.fromOffset(18,18),Position=UDim2.fromOffset(4,4),BackgroundColor3=C.muted,BorderSizePixel=0}),9)
local stateText=label(frame,"OFF",UDim2.fromOffset(35,26),UDim2.new(1,-103,0.5,-13),10)
stateText.TextColor3=C.muted
local function paint(v)
stateText.Text=v and"ON"or"OFF"
stateText.TextColor3=v and C.red or C.muted
uiDesign.animate(b,{BackgroundColor3=v and C.selected or C.deep})
uiDesign.animate(knob,{Position=UDim2.fromOffset(v and 28 or 4,4),BackgroundColor3=v and C.red or C.muted})
uiDesign.animate(outline,{Color=v and C.red or C.line})
end
local function set(v)
v=v==true
if v==state then
return
end
state=v
paint(v)
local ok,err=pcall(fn,v)
if not ok then
warn("[AGONY TOGGLE]",err)
state=false
paint(false)
end
if ok and type(configStateChanged)=="function"then
pcall(configStateChanged)
end
end
on(b.MouseButton1Click,function()
set(not state)
end)
return set
end
local function status(page,name)
local r=card(page,name)
local t=label(
r,
"Not Available",
UDim2.fromOffset(150,30),
UDim2.new(1,-161,0.5,-15),
11
)
t.TextYAlignment=
Enum.TextYAlignment.Center
t.TextTruncate=
Enum.TextTruncate.AtEnd
return t
end
local mainRows={
best=card(pages.Main,"Best Equip"),
tap=card(pages.Farm,"Auto Tap"),
hideTap=card(pages.Farm,"Hide Tap Numbers"),
chest=card(pages.Farm,"Auto Chest"),
quest=card(pages.Main,"Auto Claim Quest"),
rebirth=card(pages.Farm,"Auto Rebirth")
}
local settingsUI={}
do
local lastTravel=-math.huge
settingsUI.travel=function(root,destination,active,waitForSlot,immediate)
local function valid()
local hum=currentHum()
return alive and root==currentRoot()and root.Parent~=nil and hum and hum.Health>0
and(not active or active())and not(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())
end
while not immediate and os.clock()-lastTravel<4 do
if not waitForSlot or not valid()then return false end
task.wait(0.08)
end
if not valid()then return false end
lastTravel=os.clock()
root.AssemblyLinearVelocity=Vector3.zero
root.AssemblyAngularVelocity=Vector3.zero
root.CFrame=destination
return true
end
end
startup.restore=function()
for _,key in ipairs({"indexShutdown","islandBuyShutdown","tradeShutdown","craftShutdown","enchantShutdown","skillShutdown","shrineShutdown","treasureShutdown","movementShutdown","restoreEggView","restoreDamagePopups","restoreTapPopups"})do
if type(settingsUI[key])=="function"then pcall(settingsUI[key])end
end
if settingsUI.reveal and type(settingsUI.reveal.shutdown)=="function"then
pcall(settingsUI.reveal.shutdown)
end
end
do
local row=card(pages.Main,"Auto All Claim Index")
row.LayoutOrder=3
local info={Text="OFF"}
local enabled,hideRewards,sent,count=false,true,{},0
local cache={}
local function load(key,path)
if cache[key]then return cache[key]end
local m=getRemote(path,"ModuleScript")
if not m then return nil end
local ok,v=pcall(require,m)
if ok and type(v)=="table"then cache[key]=v;return v end
end
local watchedReward=nil
local function concealReward(gui)
if not alive or not hideRewards or not gui or not gui.Parent then return end
if not gui:IsA("ScreenGui")or gui.Name~="Reward"or not gui.Enabled then return end
gui.Enabled=false
local glow=pg:FindFirstChild("ScreenGlow")
if glow and glow:IsA("ScreenGui")then glow.DisplayOrder=-1 end
task.defer(function()
if not alive or not hideRewards then return end
if gui.Parent and gui.Enabled then gui.Enabled=false end
local updatedGlow=pg:FindFirstChild("ScreenGlow")
if updatedGlow and updatedGlow:IsA("ScreenGui")then
updatedGlow.DisplayOrder=-1
end
end)
end
local function watchReward(child)
if not child or not child:IsA("ScreenGui")or child.Name~="Reward"then return end
if child==watchedReward then return end
watchedReward=child
on(child:GetPropertyChangedSignal("Enabled"),function()
concealReward(child)
end)
concealReward(child)
end
on(pg.ChildAdded,watchReward)
watchReward(pg:FindFirstChild("Reward"))
local function showStatus(message)
info.Text=message
end
local setIndex=toggle(row,function(v)
enabled=v
showStatus(v and"Checking..."or"OFF")
end)
settingsUI.indexIsOn=function()return enabled end
settingsUI.indexHideIsOn=function()return true end
settingsUI.setIndex=setIndex
settingsUI.indexShutdown=function()
enabled,hideRewards=false,false
watchedReward=nil
end
local function tick()
local dc=load("data",{"Controllers","Core","DataController"})
local index=load("index",{"Shared","Pets","PetIndexCatalog"})
local pets=load("pets",{"Shared","Pets","LaunchPetConfig"})
local remote=getRemote({"RemoteServices","PetIndexService","RE","PetRewardClaimRequested"},"RemoteEvent")
if not(dc and index and pets and remote and type(index.Discovered)=="function")then
showStatus("Waiting for data");return 1
end
local replica=dc:GetReplica()
local data=replica and replica.Data
if type(data)~="table"or type(data.Pets)~="table"then showStatus("Waiting for data");return 1 end
for name,def in pairs(pets)do
if type(name)=="string"and type(def)=="table"then
for _,tier in ipairs({"Normal","Golden","Diamond","Shiny"})do
if not alive or not enabled then return 0.25 end
local key=name.."\0"..tier
if not sent[key]and index.Discovered(data.Pets,name,tier)==true then
sent[key]=true
local ok=pcall(function()remote:FireServer(name,tier)end)
if not ok then
setIndex(false);showStatus("Request failed");return 0.5
end
count+=1
showStatus(tostring(count).." requests")
return 0.4
end
end
end
end
showStatus("Checked: "..tostring(count))
return 5
end
task.spawn(function()
while alive do
local interval=0.25
if enabled then
local ok,result=pcall(tick)
if not ok then setIndex(false);showStatus("Error: OFF");warn("[AGONY INDEX]",result)
elseif type(result)=="number"then interval=result end
end
local deadline=os.clock()+interval
repeat task.wait(math.min(0.25,math.max(0.01,deadline-os.clock())))
until not alive or os.clock()>=deadline
end
end)
end
mainRows.best.LayoutOrder=1
mainRows.quest.LayoutOrder=2
mainRows.tap.LayoutOrder=1
mainRows.hideTap.LayoutOrder=2
mainRows.chest.LayoutOrder=3
mainRows.rebirth.LayoutOrder=4
local hideTapRow=mainRows.hideTap
local hideTapEnabled=false
local setHideTap
local eggRow=card(
pages.Egg,
"Auto Hatch"
)
local eggSelect=rightButton(
card(pages.Egg,"Select Egg"),
"Basic Egg"
)
settingsUI.normalHatchEgg="Basic"
settingsUI.hatchQuantityButton=rightButton(card(pages.Egg,"Hatch Quantity"),"3x Hatch")
local eggStatus={Text="Ready"}
local hideEggRow=card(pages.Egg,"Hide Egg Animation")
local hideEggEnabled=false
local setHideEgg
settingsUI.isEventEgg=function(name)return name=="Elf"or name=="Bauble"end
settingsUI.legacyEventEgg=function(name)return name=="Thanksgiving Egg"or name=="Thanksgiving"end
settingsUI.eventHatchEgg="Elf"
settingsUI.christmasWorld=CFrame.new(4652.41748,628.181091,3867.58228,0.707085609,-0.279011816,-0.649755657,2.03251839e-05,0.918873668,-0.394551814,0.707127988,0.278968692,0.649728)
settingsUI.christmasGo=rightButton(card(pages.Event,"Christmas World"),"TELEPORT")
settingsUI.christmasGo.Parent.LayoutOrder=5
settingsUI.eventEggSelect=rightButton(card(pages.Event,"Select Event Egg"),"Elf Egg")
settingsUI.eventQuantityButton=rightButton(card(pages.Event,"Hatch Quantity"),"3x Hatch")
settingsUI.eventHatchButton=rightButton(card(pages.Event,"Auto Event Hatch"),"OFF")
settingsUI.eventEggSelect.Parent.LayoutOrder=10
settingsUI.eventQuantityButton.Parent.LayoutOrder=20
settingsUI.eventHatchButton.Parent.LayoutOrder=30
do
local function eventHeader(order,title,description)
local section=ui("Frame",pages.Event,{Size=UDim2.new(1,-5,0,50),BackgroundTransparency=1,LayoutOrder=order})
local heading=label(section,title,UDim2.new(1,-14,0,18),UDim2.fromOffset(7,8),12)
heading.TextColor3=C.red
local detail=label(section,description,UDim2.new(1,-14,0,24),UDim2.fromOffset(7,26),10)
detail.TextColor3=C.muted
detail.TextWrapped=true
detail.TextYAlignment=Enum.TextYAlignment.Top
end
eventHeader(0,"EVENT HATCH","Select an event egg and hatch quantity.")
eventHeader(40,"AUTO DELETE","Filter unwanted pets by rarity and mutation.")
end
settingsUI.refreshEventHatch=function()
settingsUI.eventHatchButton.Text=eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)and"ON"or"OFF"
settingsUI.eventHatchButton.BackgroundColor3=eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)and C.selected or C.deep
end
local islandSelect=rightButton(
card(pages.Island,"Select Island"),
"Spawn"
)
local islandGo=rightButton(
card(pages.Island,"Teleport"),
"TELEPORT"
)
islandGo.BackgroundColor3=C.blue
do
local row=card(pages.Island,"Auto Buy Island")
local nextLabel={Text="--"}
local info={Text="OFF",TextColor3=C.muted}
local enabled,pending=false,nil
local completed=false
local recovery,failures,portalWaitAt=nil,0,nil
local approach,ownsMovement,streamAfter=nil,false,0
local approachKey,approachCount=nil,0
local entranceCount=0
local riftSignalsReady=false
local riftEntryAt,riftEntryRoot=nil,nil
local riftResult,riftTravelDeadline=nil,nil
local function clearRiftEntry()
riftEntryAt,riftEntryRoot=nil,nil
end
local function bindRiftSignals()
if riftSignalsReady then return true end
local entry=getRemote({"RemoteServices","TimeRiftService","RE","EntryEncountered"},"RemoteEvent")
local result=getRemote({"RemoteServices","TimeRiftService","RE","UnlockResult"},"RemoteEvent")
if not entry or not result then return false end
on(entry.OnClientEvent,function(payload)
if not alive or not enabled or type(payload)~="table"then return end
if payload.Action=="Purchase"then
riftEntryAt,riftEntryRoot=os.clock(),currentRoot()
consolePrint("[AGONY AUTO BUY ISLAND] Time Rift purchase encounter received")
elseif payload.Action=="Blocked"then
clearRiftEntry()
consoleWarn("[AGONY AUTO BUY ISLAND] Time Rift encounter blocked:",tostring(payload.Reason))
end
end)
on(result.OnClientEvent,function(payload)
if not alive or type(payload)~="table"then return end
if pending and pending.Kind=="TimeRiftUnlock"then
riftResult=payload
end
end)
riftSignalsReady=true
return true
end
local cache,catalogs={},{}
local nextAttempt=0
local timeRiftApproached=false
local riftEntranceRoot,riftEntranceAt=nil,-math.huge
local riftTransferRoot,riftTransferAt=nil,-math.huge
local confirmUI={}
local riftConfirm=nil
local wildWestExpected,wildWestConfirm=false,nil
local function validWildWestConfirm(root,now)
local c=wildWestConfirm
return c and root and c.Root==root and now-c.At<=12
and(root.Position-c.Stand.Position).Magnitude<=16
end
local lastBoughtName,lastBoughtAt=nil,-math.huge
local setBuy
local function say(message,color)
if alive then
info.Text=message
info.TextColor3=color or C.muted
end
end
local function readModule(key,path)
if cache[key]then return cache[key]end
local module=getRemote(path,"ModuleScript")
if not module then return nil end
local ok,result=pcall(require,module)
if ok and type(result)=="table"then
cache[key]=result
return result
end
return nil
end
local function restoreConfirm()
if confirmUI.controller and confirmUI.original then
pcall(function()
if confirmUI.controller.ShowConfirm==confirmUI.wrapper then
confirmUI.controller.ShowConfirm=confirmUI.original
end
end)
end
confirmUI={}
riftConfirm=nil
wildWestConfirm=nil
end
local function installConfirm()
if not alive or not enabled then return false end
if confirmUI.controller and confirmUI.controller.ShowConfirm==confirmUI.wrapper then return true end
restoreConfirm()
local controller=readModule("Confirm",{"Controllers","UI","MessageController"})
if not alive or not enabled then return false end
if not controller or type(controller.ShowConfirm)~="function"then return false end
local original=controller.ShowConfirm
local wrapper=function(self,options,...)
if alive and enabled and type(options)=="table"and type(options.Description)=="string"then
local description=options.Description:lower()
if description:find("unlock",1,true)and description:find("island",1,true)then
local name=approach and approach.name or pending and pending.Name
local function matches(island)
if type(island)~="string"then return false end
local needle=island:lower()
if needle=="steampunk"or needle=="steampunk island"then
return description:find('"steampunk"',1,true)~=nil or description:find('"steampunk island"',1,true)~=nil
end
return description:find('"'..needle..'"',1,true)~=nil
end
local awaitingMedieval=pending and pending.Name=="Medieval Island"
if(wildWestExpected or awaitingMedieval)and not recovery
and(not pending or awaitingMedieval)
and player:GetAttribute("World")=="TimeRift"and matches("Wild West")then
local root=currentRoot()
if root and type(options.OnConfirm)=="function"then
wildWestExpected=true
wildWestConfirm={Name="Wild West",Root=root,Stand=root.CFrame,
Callback=options.OnConfirm,At=os.clock()}
consolePrint("[AGONY AUTO BUY ISLAND] Native Wild West confirmation captured")
return true
end
return original(self,options,...)
end
if not recovery and approach and approach.world=="TimeRift"and matches(approach.name)then
if type(options.OnConfirm)=="function"then
if not pending and not riftConfirm then
riftConfirm={Name=approach.name,Root=approach.root,
Callback=options.OnConfirm,At=os.clock()}
consolePrint("[AGONY AUTO BUY ISLAND] Native Rift confirmation:",approach.name)
end
return true
end
return original(self,options,...)
end
if matches(name)or(os.clock()-lastBoughtAt<9 and matches(lastBoughtName))then
return true
end
end
end
return original(self,options,...)
end
local ok=pcall(function()controller.ShowConfirm=wrapper end)
if ok and controller.ShowConfirm==wrapper then
confirmUI={controller=controller,original=original,wrapper=wrapper}
return true
end
return false
end
settingsUI.islandBuyShutdown=function()
enabled=false
recovery=nil
restoreConfirm()
end
local function readData()
local dc=readModule("Data",{"Controllers","Core","DataController"})
if not dc then return nil end
local ok,result=pcall(function()return dc:GetReplica().Data end)
if ok and type(result)=="table"and type(result.Progression)=="table"
and type(result.Progression.UnlockedIslands)=="table"then
return result
end
return nil
end
local function worldAndBalance(data)
local world=data.Progression.World
if world==nil then world="Main"end
if world~="Main"and world~="TimeRift"then return nil end
local config=readModule("World",{"Shared","Progression","WorldConfig"})
if not config or type(config.Worlds)~="table"then return nil end
local definition=config.Worlds[world]
if type(definition)~="table"or type(definition.CoinsKey)~="string"
or type(data.Currencies)~="table"then return nil end
if world=="TimeRift"then
local unlockedWorlds=data.Progression.UnlockedWorlds
if type(unlockedWorlds)~="table"or unlockedWorlds.TimeRift~=true then
return nil
end
end
local balance=tonumber(data.Currencies[definition.CoinsKey])
if world=="TimeRift"and balance==nil and data.Currencies[definition.CoinsKey]==nil then balance=0 end
if not balance or balance~=balance or balance<0 then return nil end
return world,balance
end
local function getCatalog(world)
if catalogs[world]then return catalogs[world]end
local name=world=="Main"and"IslandConfig"or"RiftIslandConfig"
local config=readModule(name,{"Shared","Progression",name})
if not config or type(config.Islands)~="table"then return nil end
local ordered,seen={},{}
for island,def in pairs(config.Islands)do
if type(island)~="string"or type(def)~="table"
or type(def.Order)~="number"or def.Order%1~=0 or def.Order<1
or type(def.Price)~="number"or def.Price~=def.Price
or def.Price<=0 or def.Price==math.huge or seen[def.Order]then
return nil
end
seen[def.Order]=true
table.insert(ordered,{Name=island,Order=def.Order,Price=def.Price,PortalName=def.PortalName,Landing=def.Landing})
end
table.sort(ordered,function(a,b)return a.Order<b.Order end)
if#ordered==0 then return nil end
for index,entry in ipairs(ordered)do
if entry.Order~=index then return nil end
end
catalogs[world]=ordered
return ordered
end
local function releaseApproach()
approach=nil
riftConfirm=nil
if ownsMovement then ownsMovement=false;busyMovement=false end
end
local function normalize(name)
return type(name)=="string"and name:lower():gsub("[^%w]","")or""
end
local function portalFor(target,world)
local root=workspace
if world=="TimeRift"then root=workspace:FindFirstChild("World2")end
if not root then return nil end
local wanted,alias=normalize(target.Name),normalize(target.PortalName)
local candidates={}
for _,obj in ipairs(root:GetDescendants())do
if not(obj:IsA("Model")or obj:IsA("BasePart"))then continue end
if world=="Main"and obj:FindFirstAncestor("World2")then continue end
local n=normalize(obj.Name)
local a=normalize(obj:GetAttribute("Island"))
local p=obj.Parent
local inPortal=false
for _=1,4 do
if not p or p==root then break end
if normalize(p.Name):find("portal",1,true)then inPortal=true;break end
p=p.Parent
end
local named=n==wanted or(alias~=""and n==alias)
local marked=n==wanted.."portal"or n=="portal"..wanted
or(alias~=""and(n==alias.."portal"or n=="portal"..alias))
if not(marked or(inPortal and named)or(a==wanted and(inPortal or n:find("portal",1,true))))then continue end
local part=obj:IsA("BasePart")and obj or obj:FindFirstChild("Portal",true)
if not(part and part:IsA("BasePart"))then
part=obj:IsA("Model")and obj.PrimaryPart or nil
end
if part and part:IsA("BasePart")and part:IsDescendantOf(workspace)then candidates[part]=true end
end
local found
for part in pairs(candidates)do
if found then return nil end
found=part
end
return found
end
local mainStreamHints={
Vector3.new(-183.870941,-484.063782,-1803.95874),
Vector3.new(-19.1735229,-61.5720215,-1833.88184),
Vector3.new(-73.2431793,871.563477,-1716.6554),
Vector3.new(-78.6024475,2011.56445,-1796.05005),
Vector3.new(-104.091675,3611.55786,-1712.67017),
Vector3.new(-19.2207546,5441.38623,-1742.79517),
Vector3.new(-110.766602,7676.35059,-1727.20667),
Vector3.new(-103.694962,11018.2744,-1673.24402)
}
local portalStandOverrides={
Main={
["Sky Island"]=CFrame.new(9.68528557,-499.027008,-1641.03394,0.994520426,0,-0.104543135,0,1,0,0.104543135,0,0.994520426),
["Autumn"]=CFrame.new(-30.1381073,-499.420013,-1642.26953,1.00000012,0,7.54978942e-08,0,1,0,-7.54978942e-08,0,1.00000012),
["Mushroom"]=CFrame.new(-70.2095871,-498.886444,-1642.25195,1,0,-4.37113883e-08,0,1,0,4.37113883e-08,0,1),
["Desert"]=CFrame.new(-110.041565,-499.446869,-1642.85864,0.994520426,0,0.104543284,0,1,0,-0.104543284,0,0.994520426),
["Crystal Cave"]=CFrame.new(15.835598,-465.614166,-1591.44165,0.994520426,0,-0.104543135,0,1,0,0.104543135,0,0.994520426),
["Shadow Realm"]=CFrame.new(-28.0863495,-467.048584,-1591.44165,1,0,-4.37113883e-08,0,1,0,4.37113883e-08,0,1),
["Volcano"]=CFrame.new(-72.0082703,-467.163483,-1591.44153,1,0,-4.37113883e-08,0,1,0,4.37113883e-08,0,1),
["Heaven"]=CFrame.new(-115.930199,-467.163483,-1591.44189,0.994520426,0,0.104543284,0,1,0,-0.104543284,0,0.994520426)
},
TimeRift={
["Prehistoric Island"]=CFrame.new(-44.763916,521.435242,6764.41455,-1,0,4.37113883e-08,0,1,0,-4.37113883e-08,0,-1),
["Ice Age"]=CFrame.new(-3.26391602,521.435242,6764.41455,-1,0,4.37113883e-08,0,1,0,-4.37113883e-08,0,-1),
["Medieval Island"]=CFrame.new(38.486084,521.435242,6764.41455,-1,0,4.37113883e-08,0,1,0,-4.37113883e-08,0,-1),
["Wild West"]=CFrame.new(-37.3836479,547.898193,6690.04639,-0.959623456,0,0.2812877,0,1,0,-0.2812877,0,-0.959623456),
["Pirate Island"]=CFrame.new(-2.51525879,547.898193,6701.2876,-1.00000012,0,1.62920685e-07,0,1,0,-1.62920685e-07,0,-1.00000012),
["Steampunk Island"]=CFrame.new(29.9876671,547.898193,6690.52734,-0.950081885,0,-0.312000543,0,1,0,0.312000543,0,-0.950081885)
}
}
local riftPortalStand=CFrame.new(-52.5616074,-369.991577,-1528.7002,0.999927938,0,0.0119985426,0,1,0,-0.0119985426,0,0.999927938)
local function portalStandFor(world,islandName,attempt)
local worldSet=portalStandOverrides[world]
return worldSet and(worldSet[islandName]or(world=="TimeRift"and islandName=="Pirate"and worldSet["Pirate Island"])or(world=="TimeRift"and islandName=="Steampunk"and worldSet["Steampunk Island"])or nil)
end
local function approachDrifted(a)
if not a or not a.root then return true end
if a.part and(not a.part:IsDescendantOf(workspace)
or(a.root.Position-a.part.Position).Magnitude>14)then return true end
if not a.stand then return false end
local d=a.root.Position-a.stand.Position
return d.Magnitude>16
end
local function inRiftArea(root)
if not root then return false end
local config=readModule("RiftIslandConfig",{"Shared","Progression","RiftIslandConfig"})
if not config or type(config.AreaAt)~="function"then return false end
local ok,area=pcall(config.AreaAt,root.Position)
return ok and type(area)=="string"and area~=""
end
local function standNear(part,r,h)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances={player.Character,part}
params.RespectCanCollide=true
params.IgnoreWater=true
local origin=part.Position
local look=part.CFrame.LookVector
local flat=Vector3.new(look.X,0,look.Z)
if flat.Magnitude<0.1 then flat=Vector3.new(0,0,-1)end
for _,clearance in ipairs({3,5,7,9})do
local pos=origin+flat.Unit*clearance
local hit=workspace:Raycast(pos+Vector3.new(0,12,0),Vector3.new(0,-28,0),params)
if hit and hit.Normal.Y>0.6 and not has(hit.Instance.Name,"lava")then
local landing=hit.Position+Vector3.new(0,h.HipHeight+r.Size.Y/2+0.25,0)
if(landing-origin).Magnitude<=12 then return CFrame.lookAt(landing,Vector3.new(origin.X,landing.Y,origin.Z))end
end
end
return nil
end
local function halt(message,color)
releaseApproach()
restoreConfirm()
wildWestExpected,wildWestConfirm=false,nil
approachKey,approachCount,entranceCount=nil,0,0
timeRiftApproached=false
riftEntranceRoot,riftEntranceAt=nil,-math.huge
riftTransferRoot,riftTransferAt=nil,-math.huge
riftTravelDeadline=nil
clearRiftEntry()
portalWaitAt=nil
streamAfter=0
if not enabled then recovery=nil;say("OFF");return end
failures=math.min(failures+1,10)
local delay=math.min(60,3*2^math.min(failures-1,5))
recovery={At=os.clock()+delay,Reason=message:gsub(": OFF$","")}
nextAttempt=0
say("Recovery queued: "..recovery.Reason,color)
consoleWarn("[AGONY AUTO BUY ISLAND] Recovery queued:",recovery.Reason,"retry in",delay)
end
local function recoverTick(world,now)
local state=recovery
if not state then return false end
if not alive or not enabled then recovery=nil;releaseApproach();return true end
if pending then return true end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()
or(busyMovement and not ownsMovement)then
releaseApproach()
state.Root=nil
say("Recovery waiting for movement")
return true
end
local attr=player:GetAttribute("World")
if(world=="TimeRift"and attr~="TimeRift")or(world=="Main"and attr=="TimeRift")then
releaseApproach()
state.Root=nil
say("Recovery waiting for world confirmation")
return true
end
if now<state.At then
say("Recovery in "..math.ceil(state.At-now).."s")
return true
end
local r,h=currentRoot(),currentHum()
if not r or not h or h.Health<=0 then
releaseApproach()
state.Root=nil
say("Recovery waiting for character")
return true
end
local spawn=world=="TimeRift"and Vector3.new(114.067284,492.25766,7009.61865)or Vector3.new(-183.870941,-484.063782,-1803.95874)
if state.Root~=r or state.World~=world then
state.Root,state.World,state.StreamReady,state.StreamDeadline=r,world,false,now+3.2
state.Landed=false
state.ResumeAt=nil
ownsMovement=true;busyMovement=true
task.spawn(function()
pcall(function()player:RequestStreamAroundAsync(spawn,3)end)
if recovery==state and state.Root==r and state.World==world then state.StreamReady=true end
end)
say("Recovery loading spawn")
return true
end
if not state.StreamReady and now<state.StreamDeadline then return true end
if state.Landed then
if now<state.ResumeAt then return true end
recovery=nil
portalWaitAt=nil
releaseApproach()
say("Recovery complete; retrying purchase",C.green)
return true
end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=true
params.RespectCanCollide=true
local clearance=math.max(12,h.HipHeight+r.Size.Y/2+5)
local y=spawn.Y+clearance
local hit=workspace:Raycast(spawn+Vector3.new(0,60,0),Vector3.new(0,-100,0),params)
if hit and hit.Normal.Y>0.6 and hit.Material~=Enum.Material.Water and not has(hit.Instance.Name,"lava")then
y=math.max(y,hit.Position.Y+clearance)
end
if not enabled or not alive or recovery~=state or currentRoot()~=r or currentHum()~=h then return true end
ownsMovement=true;busyMovement=true
r.AssemblyLinearVelocity=Vector3.zero
r.AssemblyAngularVelocity=Vector3.zero
r.CFrame=CFrame.new(spawn.X,y,spawn.Z)
state.Landed=true
state.ResumeAt=now+4
say("Recovering at spawn")
consolePrint("[AGONY AUTO BUY ISLAND] Recovery returned to spawn:",world)
return true
end
setBuy=toggle(row,function(value)
enabled=value
completed=false
recovery,failures,portalWaitAt=nil,0,nil
streamAfter,nextAttempt=0,0
wildWestExpected,wildWestConfirm=false,nil
if value then
approachKey,approachCount,entranceCount=nil,0,0
clearRiftEntry()
if not pending then riftResult,riftTravelDeadline=nil,nil end
say(pending and"Awaiting prior buy"or"Checking...",C.muted)
else
timeRiftApproached=false
clearRiftEntry()
riftEntranceRoot,riftEntranceAt=nil,-math.huge
riftTransferRoot,riftTransferAt=nil,-math.huge
restoreConfirm()
releaseApproach()
say(pending and"OFF / pending"or"OFF",C.muted)
end
end)
settingsUI.islandBuyIsOn=function()return enabled end
settingsUI.setIslandBuy=setBuy
settingsUI.islandBuyPriority=function()
return enabled and not completed
end
settingsUI.canHatchEgg=function(egg)
if settingsUI.islandBuyPriority()then return false,"ISLAND BUY FIRST"end
if settingsUI.shrinePriority and settingsUI.shrinePriority()then return false,"SHRINE FIRST"end
local data=readData()
local config=readModule("HatchEggs",{"Shared","Pets","LaunchEggConfig"})
local def=config and config[egg]
if not data or type(def)~="table"then return false,"WAITING FOR UNLOCK DATA"end
if def.World=="TimeRift"then
local worlds=data.Progression.UnlockedWorlds
if type(worlds)~="table"or worlds.TimeRift~=true then return false,"TIME RIFT LOCKED"end
end
local island=def.Island
if settingsUI.isEventEgg(egg)then
if type(island)=="string"and data.Progression.UnlockedIslands[island]==false then
return false,"ISLAND LOCKED: "..island
end
return true
end
if type(island)=="string"and island~=""and island~="Spawn"and island~="World 2 Spawn"
and data.Progression.UnlockedIslands[island]~=true then
return false,"ISLAND LOCKED: "..island
end
if settingsUI.islandBuyPriority()then return false,"ISLAND BUY FIRST"end
return true
end
nextLabel.Text="--"
say("OFF")
local function buyTick()
if(not enabled or completed)and not pending then return end
local now=os.clock()
local data=readData()
if not alive then return end
if pending then
if not data and now>=pending.Deadline then
releaseApproach()
say(enabled and"Waiting for purchase data"or"OFF / pending")
return
end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()then releaseApproach()end
if pending.Kind=="TimeRiftUnlock"then
local worlds=data and data.Progression.UnlockedWorlds
if type(worlds)=="table"and worlds.TimeRift==true then
pending=nil
recovery,failures,portalWaitAt=nil,0,nil
entranceCount=0
timeRiftApproached=false
riftEntranceRoot,riftEntranceAt=nil,-math.huge
riftTransferRoot,riftTransferAt=nil,-math.huge
riftTravelDeadline=now+12
clearRiftEntry()
riftResult=nil
if not enabled then releaseApproach()end
nextAttempt=now+7
consolePrint("[AGONY AUTO BUY ISLAND] Time Rift unlocked; waiting for native world travel")
say(enabled and"Time Rift unlocked"or"OFF / Rift unlocked",C.green)
elseif riftResult and riftResult.Success==false and riftResult.AlreadyUnlocked~=true then
local reason=tostring(riftResult.Reason or"Unknown rejection")
pending,riftResult=nil,nil
clearRiftEntry()
halt("Time Rift rejected: OFF",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] Time Rift purchase rejected:",reason)
elseif now>=pending.Deadline then
pending=nil
nextAttempt=now+3
halt("Time Rift unlock unconfirmed",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] Time Rift unlock not confirmed; check native portal.")
else
say(enabled and"Awaiting Time Rift unlock"or"OFF / Rift pending")
end
return
end
if data and data.Progression.UnlockedIslands[pending.Name]==true then
local bought=pending.Name
pending=nil
recovery,failures,portalWaitAt=nil,0,nil
lastBoughtName,lastBoughtAt=bought,now
if bought=="Medieval Island"then
wildWestExpected=data.Progression.UnlockedIslands["Wild West"]~=true
elseif bought=="Wild West"then
wildWestExpected,wildWestConfirm=false,nil
end
print("[AGONY AUTO BUY ISLAND] Confirmed purchase",bought)
approach=nil
riftConfirm=nil
approachKey,approachCount=nil,0
if not enabled then releaseApproach()end
nextAttempt=now+7
nextLabel.Text=bought
say(enabled and"Purchased"or"OFF / purchased",C.green)
if enabled and data.Progression.World=="TimeRift"then
local riftCatalog=getCatalog("TimeRift")
local allOwned=riftCatalog~=nil
for _,entry in ipairs(riftCatalog or{})do
if data.Progression.UnlockedIslands[entry.Name]~=true then allOwned=false;break end
end
if allOwned and alive and enabled then
completed=true
releaseApproach()
restoreConfirm()
say("World complete / ON (idle)",C.green)
consolePrint("[AGONY AUTO BUY ISLAND] Final island confirmed; hatch priority released")
end
end
elseif now>=pending.Deadline then
local failed=pending.Name
pending=nil
nextAttempt=now+3
halt("Unconfirmed: OFF",C.red)
warn("[AGONY AUTO BUY ISLAND] Purchase not confirmed:",tostring(failed))
else
say(enabled and"Awaiting server"or"OFF / pending")
end
return
end
if not enabled or completed then return end
if not data then
if recovery then releaseApproach();recovery.Root=nil end
if approach and now-approach.ready>=8 then
warn("[AGONY AUTO BUY ISLAND] Player data unavailable:",approach.name)
halt("Player data unavailable: OFF",C.red)
end
say("Waiting for data");return
end
local world,balance=worldAndBalance(data)
if not alive or not enabled then return end
if not world then
if recovery then releaseApproach();recovery.Root=nil end
if approach and now-approach.ready>=8 then
warn("[AGONY AUTO BUY ISLAND] World data unavailable:",approach.name)
halt("World data unavailable: OFF",C.red)
end
say("World not ready");return
end
if riftTravelDeadline then
if world=="TimeRift"and player:GetAttribute("World")=="TimeRift"then
riftTravelDeadline=nil
releaseApproach()
consolePrint("[AGONY AUTO BUY ISLAND] Native World 2 confirmed")
elseif now>=riftTravelDeadline then
riftTravelDeadline=nil
local worlds=data.Progression.UnlockedWorlds
if world=="Main"and type(worlds)=="table"and worlds.TimeRift==true
and player:GetAttribute("World")~="TimeRift"then
consoleWarn("[AGONY AUTO BUY ISLAND] Native travel not confirmed; using unlocked World 2 transfer")
releaseApproach()
else
halt("World travel unconfirmed: OFF",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] World replica and player world do not agree; check native travel")
return
end
else
say("Waiting for native World 2 travel")
return
end
end
if world=="TimeRift"then
if timeRiftApproached then releaseApproach()end
timeRiftApproached=false
riftEntranceRoot,riftEntranceAt=nil,-math.huge
riftTransferRoot,riftTransferAt=nil,-math.huge
end
local catalog=getCatalog(world)
if not alive or not enabled then return end
if not catalog then releaseApproach();say("Config not ready");return end
local target
for _,entry in ipairs(catalog)do
if data.Progression.UnlockedIslands[entry.Name]~=true then
target=entry
break
end
end
if not target then
if world=="Main"then
nextLabel.Text="Prehistoric Island"
local unlocked=data.Progression.UnlockedWorlds
local isUnlocked=type(unlocked)=="table"and unlocked.TimeRift==true
local worldConfig=readModule("World",{"Shared","Progression","WorldConfig"})
local rift=worldConfig and worldConfig.Worlds and worldConfig.Worlds.TimeRift
local requirement=rift and rift.Unlock
if not alive or not enabled then return end
if not isUnlocked then
if now<nextAttempt then return end
if type(unlocked)~="table"or type(requirement)~="table"
or type(requirement.Island)~="string"or type(requirement.Price)~="number"
or requirement.Price~=requirement.Price or requirement.Price<=0 or requirement.Price==math.huge then
releaseApproach();say("Rift requirements not ready");return
end
if data.Progression.UnlockedIslands[requirement.Island]~=true then
releaseApproach();say("Unlock Heaven first");return
end
if balance<requirement.Price then
if recovery then recovery.Root=nil end
releaseApproach();say("Need more World 1 coins");return
end
end
if recoverTick(world,now)then return end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()
or(busyMovement and not ownsMovement)then
timeRiftApproached=false
releaseApproach();return
end
local rr,hh=currentRoot(),currentHum()
if not rr or not hh or hh.Health<=0 then releaseApproach();return end
local measured=riftPortalStand
local physicallyInRift=inRiftArea(rr)
if not alive or not enabled or currentRoot()~=rr then return end
if isUnlocked then
if riftTransferRoot==rr then
if now-riftTransferAt>=15 then
halt("Time Rift world update unconfirmed",C.red)
warn("[AGONY AUTO BUY ISLAND] Time Rift unlocked; server world update not confirmed after transfer.")
else
say("Waiting for server world update")
end
return
end
if physicallyInRift or player:GetAttribute("World")=="TimeRift"then
riftTransferRoot,riftTransferAt=rr,now
say("Waiting for server world update")
return
end
local destination=Vector3.new(114.067284,492.25766,7009.61865)
local landing=CFrame.new(destination+Vector3.new(0,12,0))
ownsMovement=true;busyMovement=true
timeRiftApproached=true
riftTransferRoot,riftTransferAt=rr,now
riftEntranceRoot,riftEntranceAt=nil,-math.huge
task.spawn(function()
pcall(function()player:RequestStreamAroundAsync(destination,3)end)
end)
rr.AssemblyLinearVelocity=Vector3.zero
rr.AssemblyAngularVelocity=Vector3.zero
rr.CFrame=landing
say("Transferred to World 2",C.green)
return
end
if physicallyInRift then
releaseApproach()
say("Time Rift not unlocked")
return
end
if not bindRiftSignals()then
say("Waiting for Time Rift signals")
return
end
if riftEntryAt and riftEntryRoot==rr and now-riftEntryAt<=12 then
local unlockEvent=getRemote({"RemoteServices","TimeRiftService","RE","UnlockRequested"},"RemoteEvent")
if not unlockEvent then say("Rift unlock remote unavailable");return end
local latest=readData()
if not alive or not enabled or not latest or currentRoot()~=rr
or currentHum()~=hh or hh.Health<=0
or bossFighting or(flags.boss and bossPresent)or hatchTradePaused()then return end
local latestWorld,latestBalance=worldAndBalance(latest)
local latestWorlds=latest.Progression.UnlockedWorlds
if not alive or not enabled or latestWorld~="Main"or not latestBalance
or latestBalance<requirement.Price or type(latestWorlds)~="table"
or latestWorlds.TimeRift==true
or latest.Progression.UnlockedIslands[requirement.Island]~=true
or currentRoot()~=rr or currentHum()~=hh or hh.Health<=0
or not riftEntryAt or riftEntryRoot~=rr or os.clock()-riftEntryAt>12
or bossFighting or(flags.boss and bossPresent)or hatchTradePaused()then return end
clearRiftEntry()
riftResult=nil
pending={Kind="TimeRiftUnlock",Deadline=os.clock()+20}
say("Unlocking Time Rift...")
consolePrint("[AGONY AUTO BUY ISLAND] Sending Time Rift purchase after server encounter")
local ok,err=pcall(function()unlockEvent:FireServer()end)
if not ok then
pending=nil
halt("Time Rift request failed",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] Time Rift request failed:",tostring(err))
end
return
end
if entranceCount>0 then
if now-riftEntranceAt>=25 then
halt("No Time Rift encounter: OFF",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] No fresh Time Rift purchase encounter. Approach the portal normally and check the purchase dialog.")
else
say("Waiting for portal encounter")
end
return
end
entranceCount=entranceCount+1
clearRiftEntry()
ownsMovement=true;busyMovement=true
timeRiftApproached=true
riftEntranceRoot,riftEntranceAt=rr,now
rr.AssemblyLinearVelocity=Vector3.zero
rr.AssemblyAngularVelocity=Vector3.zero
rr.CFrame=measured
say("Waiting for Time Rift encounter",C.green)
consolePrint("[AGONY AUTO BUY ISLAND] Time Rift approach; waiting for server encounter")
return
end
nextLabel.Text="--"
wildWestExpected,wildWestConfirm=false,nil
recovery,failures,portalWaitAt=nil,0,nil
completed=true
releaseApproach()
restoreConfirm()
say("World complete / ON (idle)",C.green)
return
end
nextLabel.Text=target.Name
wildWestExpected=world=="TimeRift"and target.Name=="Wild West"
if not wildWestExpected then wildWestConfirm=nil end
if balance<target.Price then
wildWestConfirm=nil
portalWaitAt=nil
if recovery then recovery.Root=nil end
releaseApproach();say("Need more coins");return
end
if recoverTick(world,now)then return end
if wildWestExpected then
local installed=installConfirm()
if not alive or not enabled then return end
if not installed then
say("Wild West confirmation handler unavailable",C.red)
end
end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()then
releaseApproach();say("Busy: waiting");return
end
if now<nextAttempt then say("Next in "..tostring(math.ceil(nextAttempt-now)).."s");return end
if busyMovement and not ownsMovement then say("Busy: waiting");return end
local r,h=currentRoot(),currentHum()
if not r or not h or h.Health<=0 then releaseApproach();say("No character");return end
local key=world..":"..target.Name
if approachKey~=key then
approachKey,approachCount=key,0
portalWaitAt=nil
end
local overrideStand=portalStandFor(world,target.Name,approachCount)
if approach and(approach.name~=target.Name or approach.world~=world or approach.root~=r)then
releaseApproach()
end
if wildWestExpected and validWildWestConfirm(r,now)then
if not approach or approachDrifted(approach)then
ownsMovement=true;busyMovement=true
approach={name=target.Name,world=world,root=r,
stand=wildWestConfirm.Stand,ready=now}
end
elseif wildWestExpected then
wildWestConfirm=nil
end
if approach and now>=approach.ready and approachDrifted(approach)then
local delta=approach.stand and(r.Position-approach.stand.Position)or Vector3.zero
releaseApproach()
warn("[AGONY AUTO BUY ISLAND] Portal displacement before purchase:",target.Name,tostring(delta))
streamAfter=now+3
end
if not approach then
if now<streamAfter then return end
portalWaitAt=portalWaitAt or now
if now-portalWaitAt>=25 then
halt("Portal not ready",C.red)
return
end
if approachCount>=2 then
halt("Portal approach failed: OFF",C.red)
warn("[AGONY AUTO BUY ISLAND] Stopped after two approaches:",target.Name)
return
end
local part,stand=nil,overrideStand
if stand then
local targetPosition=stand.Position
task.spawn(function()pcall(function()player:RequestStreamAroundAsync(targetPosition,3)end)end)
end
if not stand then
part=portalFor(target,world)
if not part then
streamAfter=now+7
say("Portal not loaded")
local hint=type(target.Landing)=="table"and target.Landing.From
if world=="Main"then hint=mainStreamHints[target.Order]end
if typeof(hint)=="Vector3"then task.spawn(function()pcall(function()player:RequestStreamAroundAsync(hint,3)end)end)end
return
end
stand=standNear(part,r,h)
end
if not stand then streamAfter=now+7;say("No safe portal spot",C.red);return end
local popupOK=installConfirm()
if not alive or not enabled or currentRoot()~=r then return end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()
or(busyMovement and not ownsMovement)then return end
ownsMovement=true;busyMovement=true
approachCount=approachCount+1
portalWaitAt=nil
approach={name=target.Name,world=world,root=r,part=part,stand=stand,ready=os.clock()+(world=="TimeRift"and 1.5 or 0.8)}
if world=="TimeRift"then streamAfter=os.clock()+3 end
r.AssemblyLinearVelocity=Vector3.zero
r.AssemblyAngularVelocity=Vector3.zero
r.CFrame=stand
say(popupOK and"At portal"or"At portal / popup possible")
print("[AGONY AUTO BUY ISLAND] Approach",world,target.Name,approachCount)
return
end
if now<approach.ready then say("Portal: "..math.ceil(approach.ready-now).."s");return end
local event
if world=="Main"then
event=getRemote({"RemoteServices","IslandService","RE","IslandUnlockRequested"},"RemoteEvent")
end
if world=="Main"and not event then
if now-approach.ready>=8 then
halt("Island remote not ready: OFF",C.red)
warn("[AGONY AUTO BUY ISLAND] Island purchase remote unavailable:",target.Name)
else
say("Remote not ready")
end
return
end
local latest=readData()
if not alive or not enabled then releaseApproach();return end
if not latest then
if now-approach.ready>=8 then
warn("[AGONY AUTO BUY ISLAND] Player data unavailable before purchase:",target.Name)
halt("Player data unavailable: OFF",C.red)
end
return
end
local latestWorld,latestBalance=worldAndBalance(latest)
if not alive or not enabled then releaseApproach();return end
if not latestWorld or not latestBalance then
if now-approach.ready>=8 then
warn("[AGONY AUTO BUY ISLAND] World or currency data unavailable:",target.Name)
halt("World data unavailable: OFF",C.red)
end
return
end
if latestWorld~=world or latestBalance<target.Price then releaseApproach();return end
if latest.Progression.UnlockedIslands[target.Name]==true then releaseApproach();return end
for _,entry in ipairs(catalog)do
if entry.Order>=target.Order then break end
if latest.Progression.UnlockedIslands[entry.Name]~=true then releaseApproach();return end
end
if not approach or approach.root~=currentRoot()then releaseApproach();return end
if bossFighting or(flags.boss and bossPresent)or hatchTradePaused()then releaseApproach();return end
if approachDrifted(approach)then return end
local callback
if world=="TimeRift"then
if player:GetAttribute("World")~="TimeRift"then
if now-approach.ready>=12 then
halt("World 2 state unconfirmed: OFF",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] World 2 player attribute not confirmed")
end
return
end
if wildWestExpected and validWildWestConfirm(currentRoot(),os.clock())then
callback=wildWestConfirm.Callback
wildWestConfirm=nil
riftConfirm=nil
elseif riftConfirm and riftConfirm.Name==target.Name and riftConfirm.Root==currentRoot()
and os.clock()-riftConfirm.At<=12 then
callback=riftConfirm.Callback
riftConfirm=nil
else
riftConfirm=nil
if now-approach.ready>=15 then
halt("Native Rift confirmation missing: OFF",C.red)
consoleWarn("[AGONY AUTO BUY ISLAND] No native Rift purchase confirmation:",target.Name,
"Use the normal portal dialog manually; no speculative request sent.")
else
say("Waiting for native Rift confirmation")
end
return
end
end
pending={Name=target.Name,Deadline=os.clock()+12}
say("Buying...")
print("[AGONY AUTO BUY ISLAND] Sending purchase",world,target.Name)
local ok=pcall(function()
if world=="TimeRift"then
callback()
else
event:FireServer({Action="Purchase",Island=target.Name})
end
end)
if not ok then
pending=nil
nextAttempt=os.clock()+3
halt("Request failed: OFF",C.red)
end
end
task.spawn(function()
while alive do
if(enabled and not completed)or pending then
local ok,err=pcall(buyTick)
if not ok and alive then
warn("[AGONY AUTO BUY ISLAND]",tostring(err))
halt("Error: OFF",C.red)
end
end
task.wait(0.5)
end
end)
end
local bossRow=card(
pages.Boss,
"Auto Kill Boss"
)
local bossStatus=status(
pages.Boss,
"Boss Status"
)
bossStatus.TextColor3=C.red
local hideDamageRow=card(pages.Boss,"Hide Damage Popups")
local hideDamageEnabled=false
local setHideDamage
local jumpRow=card(
pages.Settings,
"Infinite Jump"
)
local optimizerRow=card(
pages.Settings,
"Extreme Optimizer"
)
settingsUI.whiteRow=card(pages.Settings,"3D OFF")
settingsUI.renderColorRow=card(pages.Settings,"Screen Color")
settingsUI.renderColorButton=rightButton(settingsUI.renderColorRow,"White")
local antiAfkRow=card(pages.Settings,"Anti AFK")
local configBox=rounded(ui("TextBox",card(pages.Settings,"Name File"),{
Size=UDim2.fromOffset(150,30),
Position=UDim2.new(1,-161,0.5,-15),
BackgroundColor3=C.side,
BorderSizePixel=0,
TextColor3=C.white,
Text="Default",
PlaceholderText="Config name",
ClearTextOnFocus=false,
Font=Enum.Font.Gotham,
TextSize=12
}),8)
settingsUI.reveal={
holdRow=card(pages.Egg,"Auto Hold to Reveal"),
skipRow=card(pages.Egg,"Remove Cutscenes"),
status={Text="IDLE"}
}
settingsUI.resetConfigButton=rightButton(card(pages.Settings,"Reset Config"),"RESET")
settingsUI.resetConfigButton.Parent.LayoutOrder=-10
settingsUI.resetConfigButton.BackgroundColor3=C.red
local pasteConfigCard=rounded(ui("Frame",pages.Settings,{
Size=UDim2.new(1,-12,0,56),BackgroundColor3=C.card,BorderSizePixel=0
}),8)
uiDesign.stroke(pasteConfigCard,C.line,0.32)
settingsUI.pasteBox=rounded(ui("TextBox",pasteConfigCard,{
Size=UDim2.new(1,-124,1,-16),Position=UDim2.fromOffset(10,8),
BackgroundColor3=C.deep,BorderSizePixel=0,TextColor3=C.white,PlaceholderColor3=C.muted,
Text="",PlaceholderText="Paste here",ClearTextOnFocus=false,MultiLine=false,TextWrapped=false,
TextXAlignment=Enum.TextXAlignment.Center,TextYAlignment=Enum.TextYAlignment.Center,
Font=Enum.Font.GothamMedium,TextSize=13,ClipsDescendants=true
}),7)
uiDesign.stroke(settingsUI.pasteBox,C.red,0.55)
on(settingsUI.pasteBox:GetPropertyChangedSignal("Text"),function()
settingsUI.pasteBox.TextXAlignment=settingsUI.pasteBox.Text==""and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
end)
local saveButton=rightButton(
card(pages.Settings,"Save Config"),
"SAVE"
)
saveButton.BackgroundColor3=C.green
local loadButton=rightButton(
card(pages.Settings,"Load Config"),
"LOAD"
)
loadButton.BackgroundColor3=C.blue
local copyButton=rightButton(
card(pages.Settings,"Copy Config"),
"COPY"
)
copyButton.BackgroundColor3=C.blue
settingsUI.applyCodeRow=pasteConfigCard
settingsUI.applyCodeButton=button(pasteConfigCard,"APPLY",UDim2.fromOffset(94,40),UDim2.new(1,-104,0,8))
settingsUI.applyCodeButton.BackgroundColor3=C.selected
uiDesign.stroke(settingsUI.applyCodeButton,C.red,0.45)
settingsUI.configFilesRow=card(pages.Settings,"Files")
settingsUI.configFilesButton=rightButton(settingsUI.configFilesRow,"VIEW FILES")
settingsUI.configFilesList=rounded(ui("ScrollingFrame",pages.Settings,{
Size=UDim2.new(1,-12,0,108),
BackgroundColor3=C.side,
BorderSizePixel=0,
Visible=false,
ScrollBarThickness=3,
ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,0)
}),8)
settingsUI.configFilesLayout=ui("UIListLayout",settingsUI.configFilesList,{
Padding=UDim.new(0,3),
SortOrder=Enum.SortOrder.LayoutOrder
})
uiDesign.bindScrollCanvas(settingsUI.configFilesList,settingsUI.configFilesLayout,12)
local autoloadRow=card(
pages.Settings,
"Auto Load"
)
do
local settingsOrder={
{autoloadRow,1},{configBox.Parent,2},{settingsUI.configFilesRow,3},
{settingsUI.configFilesList,4},{saveButton.Parent,5},{loadButton.Parent,6},
{copyButton.Parent,7},
{settingsUI.pasteBox.Parent,8},
{jumpRow,30},{optimizerRow,31},{settingsUI.whiteRow,32},
{settingsUI.renderColorRow,33},{antiAfkRow,35}
}
for _,entry in ipairs(settingsOrder)do entry[1].LayoutOrder=entry[2]end
end
do
local enabled=false
local virtualUser=nil
local lastAttempt=-math.huge
local function preventIdle()
if not alive or not enabled then return end
local now=os.clock()
if now-lastAttempt<10 then return end
lastAttempt=now
if not virtualUser then
local ok,obj=pcall(function()
return game:GetService("VirtualUser")
end)
if ok then virtualUser=obj end
end
if virtualUser then
pcall(function()
virtualUser:CaptureController()
virtualUser:ClickButton2(Vector2.new(0,0))
end)
end
end
on(player.Idled,preventIdle)
settingsUI.antiAfkIsOn=function()
return enabled
end
settingsUI.setAntiAfk=toggle(antiAfkRow,function(value)
enabled=value
end)
settingsUI.setAntiAfk(true)
end
do
local antiRow=card(pages.Settings,"Anti Knockback")
local noclipRow=card(pages.Settings,"Noclip")
local speedRow=card(pages.Settings,"WalkSpeed")
local speedValueRow=card(pages.Settings,"WalkSpeed Value")
antiRow.LayoutOrder,noclipRow.LayoutOrder,speedRow.LayoutOrder,speedValueRow.LayoutOrder=36,37,38,39
local speedBox=rounded(ui("TextBox",speedValueRow,{
Size=UDim2.fromOffset(150,30),Position=UDim2.new(1,-161,0.5,-15),
BackgroundColor3=C.side,BorderSizePixel=0,TextColor3=C.white,
Text="60",PlaceholderText="1 - 100",ClearTextOnFocus=false,
Font=Enum.Font.Gotham,TextSize=13
}),8)
uiDesign.stroke(speedBox,C.red,0.55)
local anti,noclip,speedOn=false,false,false
local speed=60
local savedHum,savedSpeed,appliedSpeed
local savedParts={}
local trackedCharacter
local function restoreSpeed()
if savedHum and savedHum.Parent and appliedSpeed~=nil and savedHum.WalkSpeed==appliedSpeed then
pcall(function()savedHum.WalkSpeed=savedSpeed end)
end
savedHum,savedSpeed,appliedSpeed=nil,nil,nil
end
local function restoreCollision()
for part,value in pairs(savedParts)do
if part.Parent then pcall(function()part.CanCollide=value end)end
savedParts[part]=nil
end
end
local function release()
restoreSpeed()
restoreCollision()
trackedCharacter=nil
end
local function updateSpeed(h)
if not speedOn or not h or h.Health<=0 then restoreSpeed();return end
if savedHum~=h then
restoreSpeed()
savedHum,savedSpeed=h,h.WalkSpeed
elseif appliedSpeed~=nil and h.WalkSpeed~=appliedSpeed then
savedSpeed=h.WalkSpeed
end
if h.WalkSpeed~=speed then h.WalkSpeed=speed end
appliedSpeed=speed
end
local function suspended()
return bossFighting or(flags.boss and bossPresent)or busyMovement
or(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())
end
settingsUI.setAntiKnockback=toggle(antiRow,function(v)anti=v end)
settingsUI.setNoclip=toggle(noclipRow,function(v)
noclip=v
if not v then restoreCollision()end
end)
settingsUI.setWalkSpeed=toggle(speedRow,function(v)
speedOn=v
if not v then restoreSpeed()
elseif not suspended()then updateSpeed(currentHum())end
end)
settingsUI.setWalkSpeedValue=function(value)
local v=tonumber(value)
if v and v==v and v>-math.huge and v<math.huge then
speed=math.clamp(math.floor(v+0.5),1,100)
end
speedBox.Text=tostring(speed)
if speedOn and not suspended()then updateSpeed(currentHum())end
end
on(speedBox.FocusLost,function()
settingsUI.setWalkSpeedValue(speedBox.Text)
if configStateChanged then configStateChanged()end
end)
settingsUI.getMovementConfig=function()return{AntiKnockback=anti,Noclip=noclip,WalkSpeedEnabled=speedOn,WalkSpeedValue=speed}end
settingsUI.pauseMovementControls=release
settingsUI.movementShutdown=function()
anti,noclip,speedOn=false,false,false
release()
end
on(player.CharacterRemoving,release)
on(player.CharacterAdded,release)
on(Run.Stepped,function()
if not alive or not noclip then return end
local char=player.Character
local h=currentHum()
if suspended()or not char or not h or h.Health<=0 or h.SeatPart then
restoreCollision()
return
end
if trackedCharacter~=char then restoreCollision();trackedCharacter=char end
for _,part in ipairs(char:GetDescendants())do
if part:IsA("BasePart")and part.CanCollide then
if savedParts[part]==nil then savedParts[part]=part.CanCollide end
part.CanCollide=false
end
end
end)
on(Run.Heartbeat,function()
if not alive or not(speedOn or anti)then return end
local h,root=currentHum(),currentRoot()
if suspended()or not h or not root or h.Health<=0 or h.SeatPart or root.Anchored then
restoreSpeed()
return
end
updateSpeed(h)
if not anti then return end
local state=h:GetState()
if state==Enum.HumanoidStateType.Swimming or state==Enum.HumanoidStateType.Climbing then return end
local velocity=root.AssemblyLinearVelocity
local horizontal=Vector3.new(velocity.X,0,velocity.Z)
local limit=math.max(tonumber(h.WalkSpeed)or 16,1)*1.5+8
if horizontal.Magnitude>limit then
local direction=Vector3.new(h.MoveDirection.X,0,h.MoveDirection.Z)
local desired=direction*h.WalkSpeed
root.AssemblyLinearVelocity=Vector3.new(desired.X,velocity.Y,desired.Z)
end
end)
end
local function findExecutorHttpRequest()
for _,fn in pairs({request=request,http_request=http_request,httprequest=httprequest})do
if type(fn)=="function"then return fn end
end
local pools={env,_G}
for _,pool in ipairs(pools)do
if type(pool)=="table"then
for _,key in ipairs({"request","http_request","httprequest","HTTP_REQUEST"})do
if type(pool[key])=="function"then return pool[key]end
end
for _,key in ipairs({"syn","http","fluxus","httpservice","krnl"})do
local group=pool[key]
if type(group)=="table"then
if type(group.request)=="function"then return group.request end
if type(group.Request)=="function"then return group.Request end
end
end
end
end
return nil
end
do
local webhookRow=card(pages.Settings,"Secret Webhook")
local webhookBox=rounded(ui("TextBox",card(pages.Settings,"Webhook URL"),{
Size=UDim2.fromOffset(118,27),
Position=UDim2.new(1,-126,0.5,-14),
BackgroundColor3=C.side,
BorderSizePixel=0,
TextColor3=C.white,
Text="",
PlaceholderText="Discord webhook URL",
ClearTextOnFocus=false,
Font=Enum.Font.Gotham,
TextSize=10,
TextXAlignment=Enum.TextXAlignment.Left,
TextTruncate=Enum.TextTruncate.AtEnd
}),8)
local saveWebhook=rightButton(card(pages.Settings,"Save Webhook"),"SAVE URL")
saveWebhook.BackgroundColor3=C.blue
local testWebhook=rightButton(card(pages.Settings,"Test Webhook"),"TEST")
testWebhook.BackgroundColor3=C.blue
local webhookStatus=status(pages.Settings,"Webhook Status")
webhookStatus.Text="OFF"
webhookStatus.TextColor3=C.muted
for _,entry in ipairs({
{webhookRow,20},{webhookBox.Parent,21},
{saveWebhook.Parent,22},{testWebhook.Parent,23},
{webhookStatus.Parent,24}
})do entry[1].LayoutOrder=entry[2]end
settingsUI.webhook={
row=webhookRow,
box=webhookBox,
save=saveWebhook,
test=testWebhook,
status=webhookStatus
}
end
local menuFrames={}
local function hideMenus()
for _,m in ipairs(menuFrames)do
m.Visible=false
end
end
for _,page in pairs(pages)do
on(page:GetPropertyChangedSignal("CanvasPosition"),hideMenus)
on(page:GetPropertyChangedSignal("Visible"),hideMenus)
end
do
local sidebarScroll=side:FindFirstChild("AgonyTabScroll")
if sidebarScroll and sidebarScroll:IsA("ScrollingFrame")then
on(sidebarScroll:GetPropertyChangedSignal("CanvasPosition"),hideMenus)
end
end
on(window:GetPropertyChangedSignal("Visible"),hideMenus)
do
local queued={}
local function contains(obj,pos)
local a,size=obj.AbsolutePosition,obj.AbsoluteSize
return pos.X>=a.X and pos.X<a.X+size.X
and pos.Y>=a.Y and pos.Y<a.Y+size.Y
end
local function visibleAt(obj,pos)
if not obj.Visible or not contains(obj,pos)then return false end
local parent=obj.Parent
while parent and parent~=window do
if parent:IsA("GuiObject")then
if not parent.Visible or((parent.ClipsDescendants or parent:IsA("ScrollingFrame"))
and not contains(parent,pos))then return false end
end
parent=parent.Parent
end
return parent==window and window.Visible
end
local function maxScroll(frame)
return math.max(0,frame.AbsoluteCanvasSize.Y-frame.AbsoluteWindowSize.Y)
end
local function scrollTarget(pos,delta)
for i=#menuFrames,1,-1 do
local m=menuFrames[i]
if visibleAt(m,pos)then return m end
end
local best,depth=nil,-1
for _,obj in ipairs(window:GetDescendants())do
if obj:IsA("ScrollingFrame")and obj.ScrollingEnabled and visibleAt(obj,pos)then
local n,parent=0,obj.Parent
while parent and parent~=window do n+=1;parent=parent.Parent end
local limit=maxScroll(obj)
local y=obj.CanvasPosition.Y
local canMove=(delta>0 and y>0.5)or(delta<0 and y<limit-0.5)
if n>depth and limit>0 and canMove then best,depth=obj,n end
end
end
return best
end
on(UIS.InputChanged,function(input)
if not alive or not window.Visible or input.UserInputType~=Enum.UserInputType.MouseWheel then return end
local delta=input.Position.Z
if delta==0 then delta=input.Delta.Z end
if delta==0 then return end
local pos=UIS:GetMouseLocation()
if not contains(window,pos)then
pos=Vector2.new(input.Position.X,input.Position.Y)
if not contains(window,pos)then return end
end
local frame=scrollTarget(pos,delta)
if not frame or maxScroll(frame)<=0 then return end
local existing=queued[frame]
if existing then existing.delta+=delta;return end
local record={old=frame.CanvasPosition.Y,delta=delta}
queued[frame]=record
task.spawn(function()
Run.Heartbeat:Wait()
Run.Heartbeat:Wait()
if queued[frame]~=record then return end
queued[frame]=nil
if not alive or not frame.Parent or not window.Visible or not frame.Visible then return end
if not visibleAt(frame,pos)then return end
if math.abs(frame.CanvasPosition.Y-record.old)>0.5 then return end
local y=math.clamp(record.old-record.delta*math.max(48,96*scale.Scale),0,maxScroll(frame))
frame.CanvasPosition=Vector2.new(frame.CanvasPosition.X,y)
end)
end)
end
local function dropdown(anchor,options,fn,keepOpen)
local h=math.min(
#options*34+8,
130
)
local m=rounded(ui(
"ScrollingFrame",
content,
{
Size=UDim2.fromOffset(165,h),
BackgroundColor3=C.side,
BorderSizePixel=0,
Visible=false,
ZIndex=20,
ScrollBarThickness=3,
CanvasSize=UDim2.fromOffset(
0,
#options*34+8
)
}
),8)
uiDesign.stroke(m,C.line,0.1)
table.insert(menuFrames,m)
local optionButtons={}
for i,entry in ipairs(options)do
local b=button(
m,
entry.label,
UDim2.fromOffset(150,30),
UDim2.fromOffset(
5,
4+(i-1)*34
)
)
b.ZIndex=21
if entry.value~=nil then optionButtons[entry.value]=b end
on(b.MouseButton1Click,function()
if not keepOpen then hideMenus()end
fn(
entry.value,
entry.label
)
end)
end
on(anchor.MouseButton1Click,function()
local show=not m.Visible
hideMenus()
if not show then
return
end
local factor=scale.Scale
if factor<=0 then return end
local p=anchor.AbsolutePosition-content.AbsolutePosition
local width,height=content.AbsoluteSize.X/factor,content.AbsoluteSize.Y/factor
local top,bottom=76,height-8
local page=anchor:FindFirstAncestorWhichIsA("ScrollingFrame")
if page and page:IsDescendantOf(content)then
local offset=(page.AbsolutePosition.Y-content.AbsolutePosition.Y)/factor
top=math.max(top,offset)
bottom=math.min(bottom,offset+page.AbsoluteSize.Y/factor)
end
local aTop,aBottom=p.Y/factor,(p.Y+anchor.AbsoluteSize.Y)/factor
if aBottom<=top or aTop>=bottom then return end
local below,above=math.max(0,bottom-aBottom),math.max(0,aTop-top)
local useBelow=below>=h or below>=above
local available=useBelow and below or above
local actualH=math.min(h,math.max(0,available))
if actualH<36 then return end
local x=math.clamp(p.X/factor,0,math.max(0,width-165-6))
local y=useBelow and aBottom or aTop-actualH
m.Size=UDim2.fromOffset(165,actualH)
m.Position=UDim2.fromOffset(x,math.clamp(y,top,math.max(top,bottom-actualH)))
m.CanvasPosition=Vector2.zero
m.Visible=true
end)
return optionButtons
end
do
local rarityOrder={"Common","Rare","Epic","Legendary","Mythic","Godly","Secret"}
local acceptedRarity={}
for _,name in ipairs(rarityOrder)do acceptedRarity[name]=true end
local primary={enabled=false,modes={Golden=true,Diamond=false},count=1,
selected={},token=0,blocked=false}
local rainbow={enabled=false,mode="Rainbow",count=2,selected={},token=0,blocked=false}
local secretFusion={enabled=false,count=4,ranks={},tiers={Normal=true},
token=0,blocked=false}
local secretRanks={"Secret I","Secret II","Secret III"}
local fusionVariants={"Normal","Golden","Diamond","Shiny"}
local validSecretRanks={}
local validFusionVariants={}
for _,rarity in ipairs(secretRanks)do validSecretRanks[rarity]=true end
for _,variant in ipairs(fusionVariants)do validFusionVariants[variant]=true end
local activeCraft=false
local activeRequest=nil
local craftSession=nil
local latestCraftSession=nil
local claimedRecently={}
local resultRemote=getRemote({"RemoteServices","MachineService","RE","MachineCraftResult"})
if resultRemote and(resultRemote:IsA("RemoteEvent")or resultRemote:IsA("UnreliableRemoteEvent"))then
on(resultRemote.OnClientEvent,function(result)
local pending=activeRequest
if type(result)~="table"or not pending then return end
if result.Machine~=pending.machine or result.Action~=pending.action then return end
pending.result=result
end)
end
local lastAlertAt=0
local recent={}
local cache={}
local function craftNote(message)
if os.clock()-lastAlertAt>=4 then
lastAlertAt=os.clock()
consoleWarn("[AGONY AUTO CRAFT] "..tostring(message))
end
end
local function getModule(name,path)
if cache[name]then return cache[name]end
local obj=getRemote(path,"ModuleScript")
if not obj then return nil end
local ok,mod=pcall(require,obj)
if ok and type(mod)=="table"then cache[name]=mod;return mod end
end
local function readPets()
local controller=getModule("data",{"Controllers","Core","DataController"})
if not controller or type(controller.GetReplica)~="function"then return nil end
local ok,repl=pcall(controller.GetReplica,controller)
if not ok or type(repl)~="table"or type(repl.Data)~="table"then return nil end
local data=repl.Data
if type(data.Pets)~="table"or type(data.Pets.Owned)~="table"then return nil end
return data.Pets,data
end
local function closeCraftMenu(name)
local tabs=pg:FindFirstChild("Tabs")
local screen=tabs and tabs:FindFirstChild(name)
local menu=getModule("menu",{"Controllers","UI","MenuController"})
local function isOpen()
local opened=screen and((screen:IsA("ScreenGui")and screen.Enabled)
or screen:GetAttribute("Enabled")==true)
if menu and type(menu.IsOpen)=="function"then
local ok,value=pcall(menu.IsOpen,menu,name)
opened=opened or(ok and value==true)
end
return opened==true
end
if not isOpen()then return end
if menu and type(menu.Close)=="function"then
pcall(menu.Close,menu,name)
end
if screen and screen.Parent and isOpen()then
if screen:GetAttribute("Enabled")==true then
screen:SetAttribute("Enabled",false)
end
if screen:IsA("ScreenGui")and screen.Enabled then
screen.Enabled=false
end
end
end
local function cleanupCraftUI(session,ending)
if not session then return end
if session.rollExpected then closeCraftMenu("CraftingRoll")end
if ending then
for name in pairs(session.menus)do closeCraftMenu(name)end
end
end
local function watchCraftUI(session)
task.spawn(function()
while alive and latestCraftSession==session do
if craftSession~=session then
if craftSession~=nil or not session.cleanupUntil
or os.clock()>=session.cleanupUntil then break end
end
local ok,err=pcall(cleanupCraftUI,session,false)
if not ok then craftNote(err)end
task.wait(0.18)
end
end)
end
local function normalizeRarity(name)
if type(name)~="string"then return nil end
if name=="Mythical"then return"Mythic"end
if name=="Basic"then return"Common"end
if name=="Secret"or name:match("^Secret%s+[IVX]+$")then return"Secret"end
return acceptedRarity[name]and name or nil
end
local function speciesRarity(name,record)
local direct=normalizeRarity(record.Rarity)or normalizeRarity(record.BaseRarity)
if direct then return direct end
local catalog=getModule("petNames",{"Shared","Pets","LaunchPetConfig"})
local entry=catalog and catalog[name]
if type(entry)=="table"then return normalizeRarity(entry.Rarity)end
end
local function exactSecretRank(name,record)
for _,value in ipairs({record.Rarity,record.BaseRarity})do
if validSecretRanks[value]then return value end
end
local catalog=getModule("petNames",{"Shared","Pets","LaunchPetConfig"})
local def=catalog and catalog[name]
if type(def)=="table"and validSecretRanks[def.Rarity]then return def.Rarity end
return nil
end
local function blockedPet(id,record,pets,data)
if type(id)~="string"or type(record)~="table"then return true end
if record.Locked==true or record.Frozen==true or record.FrozenAlso==true then return true end
if type(record.Frozen)=="table"and next(record.Frozen)~=nil then return true end
if type(record.FrozenAlso)=="table"and next(record.FrozenAlso)~=nil then return true end
if type(pets.Equipped)=="table"and table.find(pets.Equipped,id)then return true end
if player:GetAttribute("EnchantHeldPet")==id or player:GetAttribute("EnchantAutoPet")==id then return true end
local e=data.Enchanting
if type(e)=="table"and type(e.Pending)=="table"and e.Pending.PetId==id then return true end
return recent[id]and os.clock()<recent[id]or false
end
local function machineConfig()
return getModule("machine",{"Shared","Pets","MachineConfig"})
end
local function recipe(mode,quantity)
local cfg=machineConfig()
if type(cfg)~="table"then return nil end
local key=mode=="Rainbow"and"Shiny"or mode
local info=cfg[key]
if type(info)~="table"or type(info.SourceTier)~="string"then return nil end
local range=key=="Shiny"and info.Durations or info.Chances
local minimum=key=="Shiny"and(tonumber(info.MinPets)or 2)or 1
local maximum=0
if type(range)=="table"then
for k in pairs(range)do
local n=tonumber(k)
if n and n%1==0 then maximum=math.max(maximum,n)end
end
end
quantity=tonumber(quantity)
if not quantity or not minimum or quantity%1~=0 or quantity<minimum or quantity>maximum then
return nil
end
local action=key=="Shiny"and"Start"or"Craft"
return key,info.SourceTier,quantity,action
end
local function groupIds(pets,data,sourceTier,required,selected,exactRank)
local groups={}
for id,record in pairs(pets.Owned)do
if not blockedPet(id,record,pets,data)and type(record.Name)=="string"
and selected[speciesRarity(record.Name,record)]==true
and(not exactRank or exactSecretRank(record.Name,record)==exactRank)then
local tier=tostring(record.Tier or"Normal")
if tier=="Rainbow"then tier="Shiny"end
if tier==sourceTier then
local name=record.Name
if not groups[name]then groups[name]={}end
table.insert(groups[name],id)
end
end
end
local names={}
for name,ids in pairs(groups)do
if#ids>=required then table.insert(names,name)end
end
table.sort(names)
if#names==0 then return nil end
local ids=groups[names[1]]
table.sort(ids)
local result={}
for i=1,required do result[i]=ids[i]end
return result
end
local CollectionService=game:GetService("CollectionService")
local function pointBounds(obj)
if obj:IsA("BasePart")then return obj.CFrame,obj.Size end
if obj:IsA("Model")then return obj:GetBoundingBox()end
end
local fallbackPoints={
Golden=CFrame.new(1.07520771,-515.99353,-1873.23889,
-1.1920929e-07,0,1.00000012,0,1,0,-1.00000012,0,-1.1920929e-07),
Diamond=CFrame.new(-186.595398,5444.43896,-2002.29016,
0.967796147,0,-0.25173524,0,1,0,0.25173524,0,0.967796147),
Shiny=CFrame.new(90.6763992,7677.6416,-1933.54077,
-0.817750454,-0.00174601097,-0.57557112,
-0.00138120097,0.99999845,-0.00107116485,
0.575572073,-8.09658668e-05,-0.817751527)
}
local function craftPoint(machine)
local desired=machine=="Shiny"and"Rainbow"or machine
for _,item in ipairs(CollectionService:GetTagged("InteractionPoint"))do
if item.Name==desired and item:IsDescendantOf(workspace)then
local cf,size=pointBounds(item)
if cf and size then return cf,size,false end
end
end
local cf=fallbackPoints[machine]
if cf then return cf,machine=="Diamond"and Vector3.new(14,34,14)
or Vector3.new(10,6,10),true end
return nil
end
local function insideCraftPoint(root,cf,size)
if not root or not cf or not size then return false end
local offset=cf:PointToObjectSpace(root.Position)
return math.abs(offset.X)<=size.X/2+0.5
and math.abs(offset.Y)<=size.Y/2+2
and math.abs(offset.Z)<=size.Z/2+0.5
end
local function selectedText(values)
local names={}
for _,name in ipairs(rarityOrder)do
if values[name]then table.insert(names,name)end
end
return table.concat(names,",")
end
local function parseSelection(text)
local picked={}
if type(text)=="table"then
for _,name in ipairs(text)do if acceptedRarity[name]then picked[name]=true end end
else
for name in tostring(text or""):gmatch("[^,]+")do
name=name:match("^%s*(.-)%s*$")
if acceptedRarity[name]then picked[name]=true end
end
end
return picked
end
local function craftCard(title,order)
local row=card(pages.Main,title)
row.LayoutOrder=order
return row
end
local function makeRaritySelection(title,state,order)
local anchor=rightButton(craftCard(title,order),"SELECT")
local buttons
local function update()
local n=0
local one
for _,rarity in ipairs(rarityOrder)do
if state.selected[rarity]then n+=1;one=rarity end
if buttons and buttons[rarity]then
buttons[rarity].BackgroundColor3=state.selected[rarity]and C.green or C.side
end
end
anchor.Text=n==0 and"SELECT"or(n==1 and one or tostring(n).." selected")
end
local opts={}
for _,rarity in ipairs(rarityOrder)do
table.insert(opts,{label=rarity,value=rarity})
end
buttons=dropdown(anchor,opts,function(value)
state.selected[value]=not state.selected[value]or nil
update()
end,true)
update()
return update
end
local function makeCountSelection(title,state,minCount,maxCount,order)
local anchor=rightButton(craftCard(title,order),tostring(state.count))
local opts={}
for value=minCount,maxCount do
table.insert(opts,{label=tostring(value),value=value})
end
dropdown(anchor,opts,function(value)
state.count=math.clamp(math.floor(value),minCount,maxCount)
anchor.Text=tostring(state.count)
end)
return function(value)
state.count=math.clamp(math.floor(tonumber(value)or minCount),minCount,maxCount)
anchor.Text=tostring(state.count)
end
end
local function finishCraftSession(state,token)
local session=craftSession
if not session or(state and session.state~=state)
or(token and session.token~=token)then return end
session.cleanupUntil=os.clock()+2
local cleanOk,cleanErr=pcall(cleanupCraftUI,session,true)
if not cleanOk then craftNote(cleanErr)end
craftSession=nil
local root,hum=currentRoot(),currentHum()
if root and hum and hum.Health>0 and session.lastPoint
and(root.Position-session.lastPoint.Position).Magnitude<32
and not(flags.boss and bossPresent)and not hatchTradePaused()then
local returned=false
if eggMode and type(settingsUI.shrineReturnToEgg)=="function"then
local ok,didReturn=pcall(settingsUI.shrineReturnToEgg)
returned=ok and didReturn==true
end
if not returned and session.original then
pcall(function()
settingsUI.travel(root,session.original,function()return not hatchTradePaused()and not(flags.boss and bossPresent)end,true)
end)
end
end
if craftSession==nil then
local ok,err=pcall(cleanupCraftUI,session,true)
if not ok then craftNote(err)end
busyMovement=false
activeCraft=false
end
end
local function ensureCraftSession(state,token,root)
if craftSession then
if craftSession.state~=state or craftSession.token~=token then return nil end
return craftSession
end
if busyMovement or activeCraft then return nil end
local session={state=state,token=token,original=root.CFrame,lastPoint=nil,menus={},rollExpected=false}
craftSession=session
latestCraftSession=session
busyMovement=true
activeCraft=true
watchCraftUI(session)
return session
end
local function rainbowReadyClaim(data)
local queue=data and data.Machines and data.Machines.Shiny and data.Machines.Shiny.Queue
if type(queue)~="table"then return nil end
local clock=getModule("serverClock",{"Modules","Client","Core","ServerClock"})
local now=workspace:GetServerTimeNow()
if clock and type(clock.Now)=="function"then
local ok,value=pcall(clock.Now)
if ok and type(value)=="number"then now=value end
end
local ids={}
for craftId,craft in pairs(queue)do
if type(craftId)=="string"and type(craft)=="table"
and type(craft.EndTime)=="number"and craft.EndTime<=now
and os.clock()>=(claimedRecently[craftId]or 0)then
table.insert(ids,craftId)
end
end
table.sort(ids)
return ids[1]
end
local function craftOne(state,token,mode,claimId)
if state.token~=token or not state.enabled or(state.blocked and not claimId)then return false end
if activeCraft and(not craftSession or craftSession.state~=state or craftSession.token~=token)then return false end
if settingsUI.islandBuyPriority and settingsUI.islandBuyPriority()then return false end
if(busyMovement and not craftSession)or(flags.boss and bossPresent)or hatchTradePaused()then return false end
mode=mode or state.mode
local isClaim=type(claimId)=="string"and mode=="Rainbow"
if not isClaim and next(state.selected)==nil then
craftNote("Select at least one rarity")
return false
end
local craftCount=(mode=="Diamond")and math.min(state.count,5)or state.count
local machine,inputTier,required,action
if isClaim then
machine,action="Shiny","Claim"
else
machine,inputTier,required,action=recipe(mode,craftCount)
end
if not machine then
craftNote("MachineConfig recipe unavailable for "..tostring(mode).." x"..tostring(craftCount))
return false
end
local pets,data=readPets()
if not pets then return false end
if machine=="Shiny"and not isClaim then
local queue=data.Machines and data.Machines.Shiny and data.Machines.Shiny.Queue
local cfg=machineConfig()
local maxQueue=cfg and cfg.Shiny and tonumber(cfg.Shiny.MaxQueue)or 3
if type(queue)~="table"then
craftNote("Rainbow queue not loaded yet")
return false
end
local queued=0
for _ in pairs(queue)do queued+=1 end
if queued>=maxQueue then return false end
end
local ids=isClaim and{}or groupIds(pets,data,inputTier,required,
state.selected,state==secretFusion and state.secretRank or nil)
if not ids then return false end
if isClaim then
local queue=data.Machines and data.Machines.Shiny and data.Machines.Shiny.Queue
if type(queue)~="table"or type(queue[claimId])~="table"then return false end
end
local cf,size,fallback=craftPoint(machine)
if not cf then
craftNote("Machine approach unavailable: "..(machine=="Shiny"and"Rainbow"or machine))
return false
end
local remote=getRemote({"RemoteServices","MachineService","RE","MachineCraftRequested"})
if not remote or not(remote:IsA("RemoteEvent")or remote:IsA("UnreliableRemoteEvent"))then
craftNote("MachineCraftRequested remote unavailable")
return false
end
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then return false end
local session=ensureCraftSession(state,token,root)
if not session then return false end
session.lastPoint=cf
session.menus[machine=="Shiny"and"RainbowFuse"or machine]=true
local requestSent=false
local completed=false
local ok,err=pcall(function()
local needsDiamondLift=false
if machine=="Diamond"then
local diamondHeight=fallback and 12 or math.clamp(size.Y/2+1,1,12)
needsDiamondLift=root.Position.Y<cf.Position.Y+diamondHeight-2
end
if not insideCraftPoint(root,cf,size)or needsDiamondLift then
local up
if machine=="Diamond"then
up=fallback and 12 or math.clamp(size.Y/2+1,1,12)
else
up=fallback and 0 or math.clamp(size.Y/2,0.4,2)
end
local point=cf.Position+Vector3.new(0,up,0)
if not settingsUI.travel(root,CFrame.new(point)*(cf-cf.Position),function()return state.enabled and state.token==token and not hatchTradePaused()and not(flags.boss and bossPresent)end,true)then return end
end
if not waiting(function()return state.enabled and state.token==token end,0.35)then return end
local liveRoot=currentRoot()
if not insideCraftPoint(liveRoot,cf,size)then
craftNote("Outside "..machine.." approach after teleport; paused to avoid TP spam")
state.blocked=true
return
end
if state.token~=token or not state.enabled then return end
local latest=readPets()
if not latest then return end
if not isClaim then
for _,id in ipairs(ids)do if not latest.Owned[id]then return end end
end
local pending={machine=machine,action=action,result=nil}
activeRequest=pending
if isClaim then
remote:FireServer({Machine="Shiny",Action="Claim",CraftId=claimId})
claimedRecently[claimId]=os.clock()+15
else
remote:FireServer({PetIds=ids,Machine=machine,Action=action})
for _,id in ipairs(ids)do recent[id]=os.clock()+120 end
end
requestSent=true
if machine~="Shiny"then session.rollExpected=true end
local deadline=os.clock()+9
while alive and state.enabled and state.token==token and os.clock()<deadline do
if pending.result~=nil then
if pending.result.Success==true then
completed=true
else
if not isClaim then state.blocked=true end
craftNote(machine.." request rejected: "..tostring(pending.result.Reason or"Unknown"))
end
break
end
local updated,updatedData=readPets()
if updated then
if isClaim then
local q=updatedData and updatedData.Machines and updatedData.Machines.Shiny and updatedData.Machines.Shiny.Queue
if type(q)=="table"and q[claimId]==nil then
completed=true;break
end
end
local gone=0
for _,id in ipairs(ids)do if not updated.Owned[id]then gone+=1 end end
if#ids>0 and gone==#ids then completed=true;break end
if machine=="Shiny"and not isClaim then
local q=updatedData and updatedData.Machines and updatedData.Machines.Shiny and updatedData.Machines.Shiny.Queue
if type(q)=="table"then
for _,craft in pairs(q)do
if type(craft)=="table"and type(craft.PetIds)=="table"then
for _,item in ipairs(craft.PetIds)do
if item==ids[1]then completed=true;break end
end
end
if completed then break end
end
end
if completed then break end
end
end
task.wait(0.2)
end
if activeRequest==pending then activeRequest=nil end
if not completed and not state.blocked and state.enabled and state.token==token then
if not isClaim then state.blocked=true end
craftNote(machine.." craft not confirmed after 9s; backing off")
end
end)
activeRequest=nil
if not completed then
for _,id in ipairs(ids)do recent[id]=nil end
if isClaim then claimedRecently[claimId]=os.clock()+15 end
end
if requestSent and machine~="Shiny"then
local closed,closeErr=pcall(cleanupCraftUI,session,false)
if not closed then craftNote(closeErr)end
end
if not ok then if not isClaim then state.blocked=true end;craftNote(err)end
return requestSent and completed and(not state.blocked or isClaim)
end
local function nextCraftMode(state)
local pets,data=readPets()
if not pets then return nil end
if state==rainbow then
local claimId=rainbowReadyClaim(data)
if claimId then return"Rainbow",claimId end
if state.blocked then return nil end
local queue=data.Machines and data.Machines.Shiny and data.Machines.Shiny.Queue
local cfg=machineConfig()
local maxQueue=cfg and cfg.Shiny and tonumber(cfg.Shiny.MaxQueue)or 3
if type(queue)~="table"then return nil end
local count=0
for _ in pairs(queue)do count+=1 end
if count>=maxQueue then return nil end
local machine,tier,required=recipe("Rainbow",state.count)
if machine and groupIds(pets,data,tier,required,state.selected)then
return"Rainbow"
end
return nil
end
if state.blocked then return nil end
for _,mode in ipairs({"Golden","Diamond"})do
if state.modes[mode]then
local required=mode=="Diamond"and math.min(state.count,5)or state.count
local key,tier=recipe(mode,required)
if key and groupIds(pets,data,tier,required,state.selected)then
return mode
end
end
end
return nil
end
local function loop(state,token)
task.spawn(function()
while alive and state.enabled and state.token==token do
if state.blocked and state~=rainbow then
finishCraftSession(state,token)
task.wait(1)
continue
end
if(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())
or(settingsUI.shrinePriority and settingsUI.shrinePriority())then
finishCraftSession(state,token)
task.wait(0.75)
continue
end
local mode,claimId=nextCraftMode(state)
if mode then
local completed=craftOne(state,token,mode,claimId)
if completed then
if not waiting(function()return state.enabled and state.token==token end,0.45)then break end
else
task.wait(0.45)
end
else
if craftSession and craftSession.state==state and craftSession.token==token then
local ok,err=pcall(cleanupCraftUI,craftSession,false)
if not ok then craftNote(err)end
task.wait(0.25)
if state.token~=token or not state.enabled or not nextCraftMode(state)then
finishCraftSession(state,token)
end
end
task.wait(1.2)
end
end
finishCraftSession(state,token)
end)
end
local primaryToggle=toggle(craftCard("Auto Craft",4),function(value)
primary.enabled=value
primary.blocked=false
primary.token+=1
if value then loop(primary,primary.token)end
end)
local modeButton=rightButton(craftCard("Craft Mode",5),"Gold")
local modeOptions
local function updateMode()
local gold=primary.modes.Golden==true
local diamond=primary.modes.Diamond==true
modeButton.Text=gold and(diamond and"Gold + Diamond"or"Gold")
or diamond and"Diamond"or"SELECT"
for mode,obj in pairs(modeOptions or{})do
obj.BackgroundColor3=primary.modes[mode]and C.green or C.side
end
end
modeOptions=dropdown(modeButton,{
{label="Gold",value="Golden"},{label="Diamond",value="Diamond"}
},function(mode)
primary.modes[mode]=not primary.modes[mode]or nil
updateMode()
end,true)
updateMode()
local updatePrimary=makeRaritySelection("Craft Rarities",primary,6)
local setPrimaryCount=makeCountSelection("Craft Quantity",primary,1,6,7)
local rainbowToggle=toggle(craftCard("Auto Craft Rainbow",8),function(value)
rainbow.enabled=value
rainbow.token+=1
if value then rainbow.blocked=false;loop(rainbow,rainbow.token)end
end)
local updateRainbow=makeRaritySelection("Rainbow Rarities",rainbow,9)
local setRainbowCount=makeCountSelection("Rainbow Quantity",rainbow,2,5,10)
local FUSION_MACHINE_STAND=CFrame.new(
-100.777946,-514.903625,-1908.51172,
-1.1920929e-07,0,-1.00000012,
0,1,0,
1.00000012,0,-1.1920929e-07
)
local function atFusionMachine(token,callback)
if not alive or not secretFusion.enabled or secretFusion.token~=token
or busyMovement or activeCraft or(flags.boss and bossPresent)
or hatchTradePaused()
or(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())then
return nil,"BUSY"
end
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then return nil,"NO_CHARACTER"end
local original=root.CFrame
local moved=(root.Position-FUSION_MACHINE_STAND.Position).Magnitude>11
busyMovement=true
local ok,result=pcall(function()
if moved then
if not settingsUI.travel(root,FUSION_MACHINE_STAND,function()return secretFusion.enabled and secretFusion.token==token end,true)then return{skipped=true}end
end
if not waiting(function()
return secretFusion.enabled and secretFusion.token==token
end,0.35)then
return{skipped=true}
end
local liveRoot=currentRoot()
if not liveRoot or(liveRoot.Position-FUSION_MACHINE_STAND.Position).Magnitude>15 then
return{failedApproach=true}
end
return{value=callback()}
end)
if moved and root.Parent and hum.Health>0
and(root.Position-FUSION_MACHINE_STAND.Position).Magnitude<=28
and not(flags.boss and bossPresent)and not hatchTradePaused()then
local restored=false
if eggMode=="Egg"and type(settingsUI.shrineReturnToEgg)=="function"then
local returnOK,didReturn=pcall(settingsUI.shrineReturnToEgg)
restored=returnOK and didReturn==true
end
if not restored then
pcall(function()
settingsUI.travel(root,original,function()return not hatchTradePaused()and not(flags.boss and bossPresent)end,true)
end)
end
end
busyMovement=false
if not ok then return false,tostring(result)end
if result.skipped then return nil,"CANCELLED"end
if result.failedApproach then return false,"Not within 15 studs after fusion teleport"end
return true,result.value
end
local fusionLastStart=nil
local fusionLastClaim=nil
local fusionPendingUntil=0
local fusionNoteAt=-math.huge
local function fusionNote(message)
if os.clock()-fusionNoteAt<8 then return end
fusionNoteAt=os.clock()
consoleWarn("[AGONY SECRET FUSION] "..tostring(message))
end
local function fusionOwned()
local pets,data=readPets()
return pets,data
end
local function fusionSlot(data)
local machines=data and data.Machines
local fusion=type(machines)=="table"and machines.Fusion
return type(fusion)=="table"and fusion.Slot or nil
end
local function fusionSignature(slot)
return tostring(slot.StartedAt)..":"..tostring(slot.EndTime)..":"..tostring(slot.Size)
end
local fusionUnlockAttempts={}
local function nativeFusionIds(pets)
local pool=getModule("fusionPools",{"Shared","Pets","FusionPools"})
local cfg=getModule("fusionConfig",{"Shared","Pets","FusionConfig"})
if not pool or type(pool.Eligible)~="function"or not cfg
or type(cfg.RarityFuel)~="table"then return nil end
local hasRank,hasVariant=false,false
for rank in pairs(secretFusion.ranks)do
if validSecretRanks[rank]and cfg.RarityFuel[rank]then hasRank=true end
end
for variant in pairs(secretFusion.tiers)do
if validFusionVariants[variant]then hasVariant=true end
end
if not hasRank or not hasVariant then return nil end
local catalog=getModule("petNames",{"Shared","Pets","LaunchPetConfig"})
local unlockedIds,lockedIds={},{}
for id,pet in pairs(pets.Owned)do
if type(id)=="string"and type(pet)=="table"and type(pet.Name)=="string"then
local rarity=pet.Rarity
if not validSecretRanks[rarity]and type(catalog)=="table"then
local def=catalog[pet.Name]
rarity=type(def)=="table"and def.Rarity or rarity
end
local variant=tostring(pet.Tier or"Normal")
if variant=="Rainbow"then variant="Shiny"end
if secretFusion.ranks[rarity]and secretFusion.tiers[variant]
and cfg.RarityFuel[rarity]then
local ok,eligible,reason=pcall(pool.Eligible,pet)
if ok and eligible==true then
table.insert(unlockedIds,id)
elseif ok and reason=="Locked"and pet.Locked==true then
table.insert(lockedIds,id)
end
end
end
end
table.sort(unlockedIds)
table.sort(lockedIds)
local count=secretFusion.count
if#unlockedIds>=count then
local chosen={}
for i=1,count do chosen[i]=unlockedIds[i]end
return chosen
end
if#unlockedIds+#lockedIds>=count and#lockedIds>0 then
local event=getRemote({"RemoteServices","PetService","RE","PetActionRequested"},"RemoteEvent")
if not event then fusionNote("PetActionRequested missing; cannot auto-unlock")return nil end
local nextUnlock=lockedIds[1]
local now=os.clock()
if now>=(fusionUnlockAttempts[nextUnlock]or 0)then
fusionUnlockAttempts[nextUnlock]=now+12
local success,failure=pcall(function()
event:FireServer({Action="ToggleLock",PetId=nextUnlock})
end)
if not success then fusionNote("Unlock request failed: "..tostring(failure))end
end
end
return nil
end
local function fusionClaim(token,slot)
local signature=fusionSignature(slot)
if fusionLastClaim==signature then return end
local remote=getRemote({"RemoteServices","FusionService","RF","Claim"},"RemoteFunction")
if not remote then fusionNote("FusionService.RF.Claim unavailable");return end
local ok,result=atFusionMachine(token,function()return remote:InvokeServer()end)
if ok==nil then return end
if not ok or type(result)~="table"or result.Success~=true then
secretFusion.blocked=true
fusionNote("Claim rejected: "..tostring(type(result)=="table"and result.Reason or result))
return
end
fusionLastClaim=signature
if type(result.Pet)=="table"and type(result.Pet.Rarity)=="string"
and result.Pet.Rarity:match("^Secret")then
if settingsUI.reveal and type(settingsUI.reveal.setHold)=="function"then
settingsUI.reveal.setHold(true)
end
local controller=getModule("fusionEggController",{"Controllers","Pets","EggController"})
if controller and type(controller.RevealSecret)=="function"then
local done=false
local shown,revealError=pcall(function()
controller:RevealSecret(result.Pet,function()done=true end)
end)
if not shown then fusionNote("Reveal failed: "..tostring(revealError))end
local deadline=os.clock()+35
while alive and secretFusion.enabled and secretFusion.token==token
and shown and not done and os.clock()<deadline do
task.wait(0.2)
end
end
end
end
local fusionWorkerToken=nil
local function fusionLoop(token)
if fusionWorkerToken==token then return end
fusionWorkerToken=token
task.spawn(function()
while alive and secretFusion.enabled and secretFusion.token==token do
if secretFusion.blocked then
task.wait(1.5)
continue
end
if settingsUI.islandBuyPriority and settingsUI.islandBuyPriority()then
task.wait(1.5)
continue
end
local pets,data=fusionOwned()
if not pets or not data then
task.wait(1.5)
continue
end
local slot=fusionSlot(data)
if type(slot)=="table"then
fusionPendingUntil=0
local now=workspace:GetServerTimeNow()
if type(slot.EndTime)=="number"and slot.EndTime<=now then
fusionClaim(token,slot)
end
task.wait(2)
continue
end
fusionLastClaim=nil
if fusionPendingUntil>0 then
if os.clock()<=fusionPendingUntil then
task.wait(0.5)
continue
end
fusionPendingUntil=0
secretFusion.blocked=true
fusionNote("Start was accepted but fusion slot did not replicate; paused")
continue
end
local ids=nativeFusionIds(pets)
if not ids then
task.wait(2.5)
continue
end
local start=getRemote({"RemoteServices","FusionService","RF","Start"},"RemoteFunction")
if not start then fusionNote("FusionService.RF.Start unavailable");task.wait(5);continue end
local ok,result=atFusionMachine(token,function()
return start:InvokeServer({PetIds=ids,Lucky=false})
end)
if ok==nil then
task.wait(0.75)
continue
end
if not ok or type(result)~="table"or result.Success~=true then
secretFusion.blocked=true
fusionNote("Start rejected: "..tostring(type(result)=="table"and result.Reason or result))
continue
end
fusionLastStart=ids
fusionPendingUntil=os.clock()+12
task.wait(0.8)
end
if fusionWorkerToken==token then fusionWorkerToken=nil end
end)
end
local function hasFusionSelections()
for rank in pairs(secretFusion.ranks)do
if validSecretRanks[rank]then
for variant in pairs(secretFusion.tiers)do
if validFusionVariants[variant]then return true end
end
end
end
return false
end
local secretFusionToggle=toggle(craftCard("Auto Secret Fusion",16),function(value)
secretFusion.enabled=value
secretFusion.token+=1
if value then
secretFusion.blocked=false
fusionPendingUntil=0
if not hasFusionSelections()then
fusionNote("Select a Secret Pet Tier and Pet Rarity for Fusion")
else
fusionLoop(secretFusion.token)
end
end
end)
local function fusionChosenText(selected,ordered,pretty)
local total,one=0,nil
for _,value in ipairs(ordered)do
if selected[value]then total+=1;one=pretty[value]or value end
end
if total==0 then return"SELECT"end
if total==1 then return one end
return tostring(total).." selected"
end
local function fusionSelectedList(selected,ordered)
local result={}
for _,value in ipairs(ordered)do
if selected[value]then table.insert(result,value)end
end
return result
end
local variantNames={Golden="Gold",Shiny="Rainbow"}
local secretTierButton=rightButton(craftCard("Fusion Pet Tier",17),"SELECT")
local secretTierButtons
local function updateSecretTiers()
secretTierButton.Text=fusionChosenText(secretFusion.ranks,secretRanks,{})
for rank,button in pairs(secretTierButtons or{})do
button.BackgroundColor3=secretFusion.ranks[rank]and C.green or C.side
end
end
local secretTierOptions={}
for _,rank in ipairs(secretRanks)do
table.insert(secretTierOptions,{label=rank,value=rank})
end
secretTierButtons=dropdown(secretTierButton,secretTierOptions,function(rank)
if not validSecretRanks[rank]then return end
secretFusion.ranks[rank]=not secretFusion.ranks[rank]or nil
secretFusion.blocked=false
updateSecretTiers()
if secretFusion.enabled and hasFusionSelections()then
fusionLoop(secretFusion.token)
end
end,true)
updateSecretTiers()
local variantButton=rightButton(craftCard("Fusion Rarity Pet",18),"Normal")
local variantButtons
local function updateFusionVariants()
variantButton.Text=fusionChosenText(secretFusion.tiers,fusionVariants,variantNames)
for variant,button in pairs(variantButtons or{})do
button.BackgroundColor3=secretFusion.tiers[variant]and C.green or C.side
end
end
local variantOptions={}
for _,variant in ipairs(fusionVariants)do
table.insert(variantOptions,{label=variantNames[variant]or variant,value=variant})
end
variantButtons=dropdown(variantButton,variantOptions,function(variant)
if not validFusionVariants[variant]then return end
secretFusion.tiers[variant]=not secretFusion.tiers[variant]or nil
secretFusion.blocked=false
updateFusionVariants()
if secretFusion.enabled and hasFusionSelections()then
fusionLoop(secretFusion.token)
end
end,true)
updateFusionVariants()
local function applyFusionSelections(ranks,variants)
secretFusion.ranks,secretFusion.tiers={},{}
if type(ranks)=="table"then
for _,rank in ipairs(ranks)do
if validSecretRanks[rank]then secretFusion.ranks[rank]=true end
end
elseif type(ranks)=="string"and validSecretRanks[ranks]then
secretFusion.ranks[ranks]=true
end
if type(variants)=="table"then
for _,variant in ipairs(variants)do
if variant=="Rainbow"then variant="Shiny"end
if variant=="Gold"then variant="Golden"end
if validFusionVariants[variant]then secretFusion.tiers[variant]=true end
end
elseif type(variants)=="string"then
if variants=="Rainbow"then variants="Shiny"end
if variants=="Gold"then variants="Golden"end
if validFusionVariants[variants]then secretFusion.tiers[variants]=true end
end
updateSecretTiers();updateFusionVariants()
end
local setFusionCount=makeCountSelection("Fusion Quantity",secretFusion,1,4,19)
settingsUI.getCraftConfig=function()
return{
Enabled=primary.enabled,
Modes={Golden=primary.modes.Golden==true,Diamond=primary.modes.Diamond==true},
Mode=primary.modes.Diamond and not primary.modes.Golden and"Diamond"or"Golden",
Rarities=selectedText(primary.selected),Quantity=primary.count,
RainbowEnabled=rainbow.enabled,
RainbowRarities=selectedText(rainbow.selected),
RainbowQuantity=rainbow.count,
SecretFusionEnabled=secretFusion.enabled,
SecretFusionPetTiers=fusionSelectedList(secretFusion.ranks,secretRanks),
SecretFusionPetRarities=fusionSelectedList(secretFusion.tiers,fusionVariants),
SecretFusionRarity=fusionSelectedList(secretFusion.ranks,secretRanks)[1],
SecretFusionTier=fusionSelectedList(secretFusion.tiers,fusionVariants)[1],
SecretFusionQuantity=secretFusion.count
}
end
settingsUI.applyCraftConfig=function(data)
if type(data)~="table"then return end
primaryToggle(false)
rainbowToggle(false)
secretFusionToggle(false)
if type(data.Modes)=="table"then
primary.modes={Golden=data.Modes.Golden==true,Diamond=data.Modes.Diamond==true}
else
primary.modes={Golden=data.Mode~="Diamond",Diamond=data.Mode=="Diamond"}
end
updateMode()
primary.selected=parseSelection(data.Rarities)
rainbow.selected=parseSelection(data.RainbowRarities)
updatePrimary();updateRainbow()
setPrimaryCount(data.Quantity)
setRainbowCount(data.RainbowQuantity)
applyFusionSelections(data.SecretFusionPetTiers or data.SecretFusionRarity,
data.SecretFusionPetRarities or data.SecretFusionTier or"Normal")
setFusionCount(data.SecretFusionQuantity or 4)
primaryToggle(data.Enabled==true)
rainbowToggle(data.RainbowEnabled==true)
secretFusionToggle(data.SecretFusionEnabled==true and hasFusionSelections())
end
settingsUI.craftShutdown=function()
primary.enabled=false;rainbow.enabled=false;secretFusion.enabled=false
primary.token+=1;rainbow.token+=1;secretFusion.token+=1
finishCraftSession()
end
end
do
local filterState={
picked={},enabled=false,started=false,token=0,
petId=nil,petName=nil,slot=1,stopText="1b",lastPrice=nil
}
local filterNames,filterSeen={},{}
local lastNotice={}
local function notice(message,key)
key=key or tostring(message)
if os.clock()-(lastNotice[key]or-math.huge)<7 then return end
lastNotice[key]=os.clock()
consoleWarn("[AGONY AUTO ENCHANT] "..tostring(message))
end
local function addFilter(name)
if type(name)~="string"or#name<2 or#name>45
or#filterNames>=240 or filterSeen[name]or name:match("[%c]")then return end
filterSeen[name]=true
table.insert(filterNames,name)
end
local config
local configObj=getRemote({"Shared","Pets","EnchantConfig"},"ModuleScript")
if configObj then
local ok,cfg=pcall(require,configObj)
if ok and type(cfg)=="table"then config=cfg end
end
if config then
for _,field in ipairs({"Enchants","Enchantments","EnchantTypes","Types","Filters","List"})do
local source=config[field]
if type(source)=="table"then
for key,item in pairs(source)do
local name
if type(item)=="table"then
name=(type(item.Name)=="string"and item.Name)
or(type(item.Key)=="string"and item.Key)
or(type(key)=="string"and key)
elseif type(item)=="string"then
name=item
end
if type(name)=="string"then
local filterable=true
if type(config.IsFilterable)=="function"then
local ok,result=pcall(config.IsFilterable,name)
filterable=ok and result==true
end
if filterable then addFilter(name)end
end
end
end
end
end
table.sort(filterNames)
local filterGroups={"Clicks","Gems","Luck","Secret"}
local groupMembers={}
for _,group in ipairs(filterGroups)do groupMembers[group]={}end
for _,name in ipairs(filterNames)do
local detail=config and type(config.Enchants)=="table"and config.Enchants[name]
local affinity=type(detail)=="table"and detail.Affinity or nil
if groupMembers[affinity]then
table.insert(groupMembers[affinity],name)
end
end
for _,group in ipairs(filterGroups)do table.sort(groupMembers[group])end
local suffixMultiplier={[""]=1,k=1e3,m=1e6,b=1e9,t=1e12,
q=1e15,qa=1e15,qi=1e18,sx=1e21}
local function parseStopAmount(raw)
local value=tostring(raw or""):lower():gsub("%s+","")
local numberPart,suffix=value:match("^([%d.,]+)([a-z]*)$")
if not numberPart or not suffix or suffixMultiplier[suffix]==nil then return nil end
numberPart=numberPart:gsub(",","")
local _,dotCount=numberPart:gsub("%.","")
if dotCount>1 then
local parts={}
for group in numberPart:gmatch("[^%.]+")do table.insert(parts,group)end
if#parts~=dotCount+1 or#parts<2 or#parts[1]>3 then return nil end
for i=2,#parts do if#parts[i]~=3 then return nil end end
numberPart=table.concat(parts)
elseif dotCount==1 and suffix==""and numberPart:match("^%d+%.%d%d%d$")then
numberPart=numberPart:gsub("%.","")
end
local n=tonumber(numberPart)
if not n or n<=0 or n~=n then return nil end
local amount=n*suffixMultiplier[suffix]
if amount~=amount or amount==math.huge or amount>1e30 then return nil end
return amount
end
local function readReplica()
local dataObj=getRemote({"Controllers","Core","DataController"},"ModuleScript")
if not dataObj then return nil end
local ok,controller=pcall(require,dataObj)
if not ok or type(controller)~="table"or type(controller.GetReplica)~="function"then return nil end
local valid,replica=pcall(controller.GetReplica,controller)
if valid and type(replica)=="table"and type(replica.Data)=="table"then return replica.Data end
end
local function currentPet(id)
local data=readReplica()
local owned=data and data.Pets and data.Pets.Owned
if type(owned)~="table"or type(id)~="string"then return nil end
local pet=owned[id]
if type(pet)=="table"then return pet,data end
end
local function nextRollPrice(id)
local pet=currentPet(id)
if not pet or not config or type(config.GetRollPrice)~="function"then return nil end
local ok,price=pcall(config.GetRollPrice,pet)
if ok and type(price)=="number"and price==price and price>=0 then return price end
end
local function remote(name)
local obj=getRemote({"RemoteServices","EnchantService","RF",name})
if obj and obj:IsA("RemoteFunction")then return obj end
end
local function hatchingNow()
local attr=workspace:GetAttribute("TS2AutoOpen")
if type(attr)=="string"and attr~=""then return true end
if type(settingsUI.nativeAutoActive)=="function"then
local ok,value=pcall(settingsUI.nativeAutoActive)
if ok and value==true then return true end
end
return false
end
local function finishEnchantTravel()
end
local function approachEnchantMachine(token)
return alive and filterState.enabled and filterState.token==token
end
local nativeEnchantController
local nativeMenuController
local function getNativeEnchantController()
if nativeEnchantController then return nativeEnchantController end
local obj=getRemote({"Controllers","Pets","EnchantController"},"ModuleScript")
if not obj then return nil end
local ok,controller=pcall(require,obj)
if ok and type(controller)=="table"
and type(controller.Open)=="function"
and type(controller.IsOpen)=="function"then
nativeEnchantController=controller
return controller
end
end
local function nativeMenuIsBusy()
if nativeMenuController==nil then
local obj=getRemote({"Controllers","UI","MenuController"},"ModuleScript")
if obj then
local ok,controller=pcall(require,obj)
if ok and type(controller)=="table"
and type(controller.GetOpen)=="function"then
nativeMenuController=controller
end
end
end
if nativeMenuController then
local ok,name=pcall(nativeMenuController.GetOpen,nativeMenuController)
if ok and name~=nil and name~="TradeQuest"
and name~="Enchanting"and name~="Enchant"then return true end
end
return false
end
local function enchantUiWanted()
if not alive or not filterState.enabled then return false end
if bossFighting or(flags.boss and bossPresent)
or hatchTradePaused()or(settingsUI.islandBuyPriority
and settingsUI.islandBuyPriority())then return false end
return true
end
local function keepEnchantUiVisible(token)
task.spawn(function()
local lastTry=-math.huge
local lastError=-math.huge
while alive and filterState.enabled and filterState.token==token do
if enchantUiWanted()and not nativeMenuIsBusy()then
local controller=getNativeEnchantController()
if controller then
local ok,isOpen=pcall(controller.IsOpen,controller)
if(not ok or not isOpen)and os.clock()-lastTry>=0.65 then
lastTry=os.clock()
local opened,err=pcall(controller.Open,controller,true)
if not opened and os.clock()-lastError>=15 then
lastError=os.clock()
notice("Cannot display native Enchant UI: "..tostring(err),"enchant-ui")
end
end
end
end
task.wait(0.25)
end
end)
end
local nativeSkipWindow=nil
local nextNativeSkipLookup=-math.huge
local skipUnavailableWarned=false
local function eligibleNativeSkipWindow(value)
return type(value)=="table"
and type(rawget(value,"Skip"))=="function"
and type(rawget(value,"OnAutoRoll"))=="function"
and type(rawget(value,"IsOpen"))=="function"
and type(rawget(value,"Debug"))=="function"
end
local function inspectEnchantWindow()
if eligibleNativeSkipWindow(nativeSkipWindow)then return nativeSkipWindow end
if os.clock()<nextNativeSkipLookup then return nil end
nextNativeSkipLookup=os.clock()+3
local controller=getNativeEnchantController()
if not controller or type(controller.Close)~="function"then return nil end
local readers={}
if type(getupvalues)=="function"then
table.insert(readers,getupvalues)
end
if type(debug)=="table"and type(debug.getupvalues)=="function"
and debug.getupvalues~=getupvalues then
table.insert(readers,debug.getupvalues)
end
for _,reader in ipairs(readers)do
local ok,values=pcall(reader,controller.Close)
if ok and type(values)=="table"then
for _,value in pairs(values)do
if eligibleNativeSkipWindow(value)then
nativeSkipWindow=value
return value
end
end
end
end
local indexed={}
if type(getupvalue)=="function"then table.insert(indexed,getupvalue)end
if type(debug)=="table"and type(debug.getupvalue)=="function"
and debug.getupvalue~=getupvalue then
table.insert(indexed,debug.getupvalue)
end
for _,reader in ipairs(indexed)do
for i=1,8 do
local ok,first,second=pcall(reader,controller.Close,i)
if not ok or first==nil then break end
local value=eligibleNativeSkipWindow(second)and second or first
if eligibleNativeSkipWindow(value)then
nativeSkipWindow=value
return value
end
end
end
return nil
end
local function autoSkipEnchantVisuals(token)
task.spawn(function()
local lastSkipAt=-math.huge
while alive and filterState.enabled and filterState.token==token do
local isRolling=filterState.started
or player:GetAttribute("EnchantAutoPet")~=nil
or filterState.petId~=nil
if isRolling then
local windowObject=inspectEnchantWindow()
if windowObject then
local ok,opened=pcall(windowObject.IsOpen,windowObject)
if ok and opened and windowObject.Shown==true
and windowObject.Animating==true
and os.clock()-lastSkipAt>=0.08 then
lastSkipAt=os.clock()
pcall(windowObject.Skip,windowObject)
end
elseif not skipUnavailableWarned and os.clock()-nextNativeSkipLookup<0.15 then
skipUnavailableWarned=true
notice("Native Enchant animation skip unavailable in this executor; rolls still continue","enchant-skip-unavailable")
end
end
task.wait(0.085)
end
end)
end
local row=card(pages.Main,"Auto Enchant")
row.LayoutOrder=11
local setEnchant
local stopRequestPending=false
local function stopNative()
if stopRequestPending then return end
stopRequestPending=true
task.spawn(function()
local target=remote("AutoStop")
if target then
local ok,response=pcall(function()return target:InvokeServer()end)
if not ok or type(response)~="table"or response.Success~=true then
notice("AutoStop was not confirmed. Check native Enchant state.")
end
else
notice("AutoStop remote unavailable")
end
stopRequestPending=false
end)
end
local function availableSpecies()
local names={}
local data=readReplica()
local owned=data and data.Pets and data.Pets.Owned
if type(owned)~="table"then return names end
local seen={}
for _,pet in pairs(owned)do
if type(pet)=="table"and type(pet.Name)=="string"
and pet.Name~=""and not seen[pet.Name]then
seen[pet.Name]=true
table.insert(names,pet.Name)
end
end
table.sort(names,function(a,b)return a:lower()<b:lower()end)
return names
end
local function slotEnchant(pet)
if type(pet)~="table"then return nil end
if filterState.slot==2 then return pet.Enchant2 end
return pet.Enchant
end
local function hasChosenEnchant(pet)
local current=slotEnchant(pet)
return type(current)=="string"and filterState.picked[current]==true
end
local function slotAvailable(pet)
if type(pet)~="table"then return false end
if filterState.slot==1 then return true end
if not config or type(config.GetSlotCount)~="function"then return false end
local ok,count=pcall(config.GetSlotCount,pet)
return ok and type(count)=="number"and count>=filterState.slot
end
local function canEnchant(pet)
return type(pet)=="table"and pet.Locked~=true
and pet.Frozen==nil and pet.FrozenAlso==nil
and slotAvailable(pet)
end
local function confirmedReplace(pet)
local current=slotEnchant(pet)
if type(current)~="string"or current==""or filterState.picked[current]then return nil end
if config and type(config.IsProtected)=="function"then
local ok,isProtected=pcall(config.IsProtected,current)
if ok and isProtected==true then return current end
end
return nil
end
local unlockAttempts={}
local function autoUnlockSelected(id)
if type(id)~="string"then return false end
local pet=currentPet(id)
if not pet or pet.Locked~=true or pet.Frozen~=nil or pet.FrozenAlso~=nil then return false end
local attempts=unlockAttempts[id]
if attempts and(attempts.count>=2 or os.clock()-attempts.at<18)then return false end
local event=getRemote({"RemoteServices","PetService","RE","PetActionRequested"})
if not event or not event:IsA("RemoteEvent")then
notice("Cannot unlock selected pet: PetActionRequested not available","unlock-remote")
return false
end
unlockAttempts[id]={at=os.clock(),count=(attempts and attempts.count or 0)+1}
local ok,err=pcall(function()
event:FireServer({Action="ToggleLock",PetId=id})
end)
if ok then
notice("Requested native unlock for selected "..tostring(filterState.petName)
.." pet; waiting for server confirmation","unlock-selected")
return true
end
notice("Selected pet unlock failed: "..tostring(err),"unlock-failed")
return false
end
local function normalizedSpecies(value)
if type(value)~="string"then return nil end
local normalized=value:lower():gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ")
return normalized
end
local function findTarget(processed)
local stats={total=0,matches=0,done=0,locked=0,
frozen=0,unavailable=0,slotUnavailable=0,
held=0,previous=0,eligible=0}
local data=readReplica()
local owned=data and data.Pets and data.Pets.Owned
if type(owned)~="table"then
stats.missingData=true
return nil,stats
end
local want=normalizedSpecies(filterState.petName)
local ids={}
for id,pet in pairs(owned)do
if type(id)=="string"and type(pet)=="table"then
stats.total+=1
if normalizedSpecies(pet.Name)==want then
stats.matches+=1
table.insert(ids,id)
end
end
end
table.sort(ids)
local candidate,toUnlock
for _,id in ipairs(ids)do
local pet=owned[id]
if processed[id]then
stats.previous+=1
elseif hasChosenEnchant(pet)then
stats.done+=1
processed[id]=true
elseif not slotAvailable(pet)then
stats.slotUnavailable+=1
elseif pet.Frozen~=nil or pet.FrozenAlso~=nil then
stats.frozen+=1
elseif pet.Locked==true then
stats.locked+=1
if not toUnlock then toUnlock=id end
elseif player:GetAttribute("EnchantHeldPet")==id then
stats.held+=1
elseif not canEnchant(pet)then
stats.unavailable+=1
else
stats.eligible+=1
if not candidate then candidate=id end
end
end
return candidate,stats,toUnlock
end
local lastNoTargetSummary
local lastNoTargetAt=-math.huge
local function summarizeNoTarget(stats)
if stats.missingData then
return"Pet inventory replica not ready; waiting (no machine TP)"
end
local reason
if stats.matches==0 then
reason="Selected pet NAME not in this account's inventory"
elseif stats.done>0 and stats.done+stats.previous==stats.matches then
reason="All matching pets already meet a selected enchant or were processed"
elseif stats.locked+stats.frozen+stats.slotUnavailable+stats.unavailable+stats.held+stats.previous==stats.matches then
reason="Matching pets are locked/frozen, missing selected slot, held, or previously processed"
else
reason="No unprocessed eligible pet at this moment"
end
return("%s | species=%s | slot=%d | owned=%d | matches=%d | alreadySelected=%d | locked=%d | frozen=%d | missingSlot=%d | held=%d | processed=%d | %s (no machine TP)")
:format(reason,tostring(filterState.petName),filterState.slot,stats.total,stats.matches,
stats.done,stats.locked,stats.frozen,stats.slotUnavailable,stats.held,stats.previous,
hatchingNow()and"hatch=ACTIVE"or"hatch=OFF")
end
local claimAttempts={}
local function claimReadySelected(token,expectedId)
local heldId=player:GetAttribute("EnchantHeldPet")
if type(heldId)~="string"or heldId==""then return true,"empty"end
if expectedId~=nil and heldId~=expectedId then
return false,"other-pet"
end
local heldPet=currentPet(heldId)
if not heldPet or normalizedSpecies(heldPet.Name)~=normalizedSpecies(filterState.petName)then
return false,"other-pet"
end
local running=player:GetAttribute("EnchantAutoPet")
if running~=nil then return false,"auto-running"end
local heldState=player:GetAttribute("EnchantHeldState")
if heldState~="Done"then return false,"not-done"end
local claim=remote("Claim")
if not claim then return false,"missing-claim-remote"end
local previous=claimAttempts[heldId]
if previous and os.clock()-previous.at<4 then
return false,"claim-cooldown"
end
if previous and previous.count>=3 then
return false,"claim-rejected"
end
claimAttempts[heldId]={
at=os.clock(),count=(previous and previous.count or 0)+1
}
local ok,response=pcall(function()return claim:InvokeServer()end)
if not ok or type(response)~="table"or response.Success~=true then
notice("Enchant Claim rejected for selected pet: "
..tostring(type(response)=="table"and response.Reason or response),"claim-error:"..heldId)
return false,"claim-failed"
end
local untilAt=os.clock()+5
while alive and filterState.enabled and filterState.token==token
and os.clock()<untilAt
and player:GetAttribute("EnchantHeldPet")==heldId do
task.wait(0.12)
end
if player:GetAttribute("EnchantHeldPet")==heldId then
notice("Claim succeeded but altar still holds the selected pet; waiting for replication","claim-pending")
return false,"claim-pending"
end
claimAttempts[heldId]=nil
notice("Auto-claimed enchanted "..tostring(heldPet.Name)
.."; checking next matching pet","claim-success")
return true,"claimed"
end
local function rollSelectedPetManually(token,id)
local enchant=remote("Enchant")
local resolve=remote("Resolve")
if not enchant or not resolve then return"missing-manual-remotes"end
local failures=0
local total=0
while alive and filterState.enabled and filterState.token==token do
local pet,data=currentPet(id)
if not pet then return"pet-gone"end
if hasChosenEnchant(pet)then return"matched"end
if not canEnchant(pet)then return"unavailable"end
local cost=nextRollPrice(id)
local cap=parseStopAmount(filterState.stopText)
if not cost or not cap then return"price-unavailable"end
if cost>=cap then return"cap"end
if player:GetAttribute("EnchantAutoPet")~=nil
or player:GetAttribute("EnchantHeldPet")~=nil then return"altar-busy"end
local requestId=Http:GenerateGUID(false)
local ok,response=pcall(function()
return enchant:InvokeServer({PetId=id,Slot=filterState.slot,RequestId=requestId})
end)
if not ok or type(response)~="table"or response.Success~=true then
local reason=type(response)=="table"and response.Reason or tostring(response)
if reason=="RateLimited"then
failures+=1
if failures>=3 then return"rate-limited"end
task.wait(2)
continue
end
return"Enchant rejected: "..tostring(reason)
end
local pending=response.Pending
if type(pending)~="table"or pending.Token==nil then
return"unexpected-Enchant-response"
end
if pending.PetId~=nil and pending.PetId~=id then
return"pending-pet-mismatch"
end
if pending.Slot~=nil and pending.Slot~=filterState.slot then
return"pending-slot-mismatch"
end
local okResolve,outcome=pcall(function()
return resolve:InvokeServer({Token=pending.Token,UseNew=true})
end)
if not okResolve or type(outcome)~="table"or outcome.Success~=true then
return"Resolve failed: "..tostring(type(outcome)=="table"and outcome.Reason or outcome)
end
failures=0
total+=1
if total==1 then
notice("Native auto unavailable; manually applying selected enchant rolls for "
..tostring(pet.Name).." (Slot "..tostring(filterState.slot)..")","manual-fallback:"..id)
end
local lastPet=pet
local settle=os.clock()+3
local replicated=false
while alive and filterState.enabled and filterState.token==token
and os.clock()<settle do
local updated=currentPet(id)
if updated and(updated.EnchantRolls~=lastPet.EnchantRolls
or slotEnchant(updated)~=slotEnchant(lastPet))then
replicated=true
break
end
task.wait(0.15)
end
if not replicated then
return"replica-not-updated-after-Resolve"
end
task.wait(0.35)
end
return"stopped"
end
setEnchant=toggle(row,function(enabled)
filterState.enabled=enabled
filterState.token+=1
local token=filterState.token
if not enabled then
if filterState.started then
filterState.started=false
stopNative()
end
finishEnchantTravel()
return
end
local limit=parseStopAmount(filterState.stopText)
if not limit then
notice("Enter valid Stop Amount: 1000, 1k, 1m, 1b, 1t")
task.defer(function()if filterState.token==token then setEnchant(false)end end)
return
end
if not filterState.petName then
notice("Select an Enchant Pet NAME first")
task.defer(function()if filterState.token==token then setEnchant(false)end end)
return
end
if next(filterState.picked)==nil then
notice("Select at least one Enchant Filter")
task.defer(function()if filterState.token==token then setEnchant(false)end end)
return
end
keepEnchantUiVisible(token)
autoSkipEnchantVisuals(token)
task.spawn(function()
local processed={}
local replaceRejects={}
local visitFailures=0
local function stillOn()
return alive and filterState.enabled and filterState.token==token
end
local save=remote("SetFilters")
local start=remote("AutoStart")
if not save or not start or not remote("AutoStop")or not config then
notice("EnchantService or EnchantConfig unavailable")
if stillOn()then setEnchant(false)end
return
end
local selected={}
for _,name in ipairs(filterNames)do
if filterState.picked[name]then table.insert(selected,name)end
end
local okSave,saveResponse=pcall(function()return save:InvokeServer(selected)end)
if not okSave or type(saveResponse)~="table"or saveResponse.Success~=true then
notice("Failed to save Enchant filters: "..tostring(type(saveResponse)=="table"and saveResponse.Reason or saveResponse))
if stillOn()then setEnchant(false)end
return
end
while stillOn()do
if settingsUI.islandBuyPriority and settingsUI.islandBuyPriority()then
task.wait(0.7)
continue
end
local heldId=player:GetAttribute("EnchantHeldPet")
if heldId~=nil then
local claimed,reason=claimReadySelected(token,nil)
if not claimed then
if reason=="other-pet"then
notice("An unrelated pet is in the Enchant altar; claim it manually before Auto Enchant","altar-other")
setEnchant(false)
return
elseif reason=="claim-rejected"or reason=="missing-claim-remote"then
notice("Unable to auto-claim selected pet ("..tostring(reason).."); paused","altar-claim-failed")
setEnchant(false)
return
end
task.wait(0.7)
continue
end
if reason=="claimed"then
task.wait(0.25)
continue
end
end
if player:GetAttribute("EnchantAutoPet")~=nil then
task.wait(0.7)
continue
end
local id,stats,lockedId=findTarget(processed)
if not id then
filterState.petId=nil
if lockedId and autoUnlockSelected(lockedId)then
task.wait(1)
continue
end
finishEnchantTravel()
local summary=summarizeNoTarget(stats)
if summary~=lastNoTargetSummary or os.clock()-lastNoTargetAt>=30 then
consoleWarn("[AGONY AUTO ENCHANT] "..summary)
lastNoTargetSummary=summary
lastNoTargetAt=os.clock()
end
task.wait(1.2)
continue
end
lastNoTargetSummary=nil
local price=nextRollPrice(id)
limit=parseStopAmount(filterState.stopText)
if not price or not limit then
notice("Reroll price unavailable; pausing to protect Gems")
if stillOn()then setEnchant(false)end
return
end
if price>=limit then
processed[id]=true
continue
end
if not stillOn()then break end
if not approachEnchantMachine(token)then
task.wait(0.8)
continue
end
if not stillOn()then break end
local sourcePet=currentPet(id)
if not sourcePet then processed[id]=true;continue end
local request={PetId=id,Slot=filterState.slot}
local replace=confirmedReplace(sourcePet)
if replace then request.Replace=replace end
notice("Sending native AutoStart for "..tostring(sourcePet.Name)
.." (Slot "..tostring(filterState.slot)..")","enchant-insert:"..id)
local okStart,response=pcall(function()
return start:InvokeServer(request)
end)
if not stillOn()then
if okStart and type(response)=="table"and response.Success then
filterState.started=true
stopNative()
end
return
end
if not okStart or type(response)~="table"or response.Success~=true then
local reason=type(response)=="table"and response.Reason or tostring(response)
if reason=="InvalidRequest"then
local result=rollSelectedPetManually(token,id)
if not stillOn()then return end
if result=="matched"or result=="cap"or result=="pet-gone"then
processed[id]=true
notice("Enchant "..tostring(result).." for "
..tostring(sourcePet.Name).."; selecting next pet","manual-done:"..id)
task.wait(0.25)
continue
end
notice("AutoStart InvalidRequest and manual Enchant fallback stopped: "
..tostring(result),"manual-fallback-error")
setEnchant(false)
return
elseif reason=="VisitEnchantMachine"then
notice("Server rejected remote enchanting (VisitEnchantMachine); stopped without teleport","visit-stop")
if stillOn()then setEnchant(false)end
return
elseif reason=="RateLimited"or reason=="AutoRunning"or reason=="EnchantPending"then
task.wait(3)
elseif reason=="ConfirmReplace"then
local updated=currentPet(id)
if updated and not hasChosenEnchant(updated)then
local oldEnchant=slotEnchant(updated)
if type(oldEnchant)=="string"and oldEnchant~=""
and request.Replace==nil then
local retry={PetId=id,Slot=filterState.slot,Replace=oldEnchant}
local okRetry,retryResponse=pcall(function()
return start:InvokeServer(retry)
end)
if okRetry and type(retryResponse)=="table"and retryResponse.Success==true then
okStart,response=true,retryResponse
else
notice("Server declined replacement confirmation: "
..tostring(type(retryResponse)=="table"and retryResponse.Reason or retryResponse),"replace-declined")
end
end
end
if not(okStart and type(response)=="table"and response.Success==true)then
replaceRejects[id]=(replaceRejects[id]or 0)+1
if replaceRejects[id]>=3 then
notice("Server denied replacement three times; Auto Enchant paused","replace-stop")
if stillOn()then setEnchant(false)end
return
end
notice("Enchant replacement not confirmed; waiting","replace")
task.wait(2)
else
replaceRejects[id]=nil
end
elseif reason=="PetChangedChooseKeep"or reason=="InvalidSlot"
or reason=="UnknownPet"then
processed[id]=true
notice("Skipped "..tostring(filterState.petName)..": "..tostring(reason),"skip:"..tostring(reason))
else
local h=hatchingNow()
notice("AutoStart rejected: "..tostring(reason)
.." | pet="..tostring(sourcePet.Name)
.." | tier="..tostring(sourcePet.Tier)
.." | hatch="..(h and"ACTIVE"or"OFF")
.." | remoteEnchant=ON"
.." | filters="..tostring(#selected)
.." | nextPrice="..tostring(nextRollPrice(id)),"start-rejected")
if stillOn()then setEnchant(false)end
return
end
if not(okStart and type(response)=="table"and response.Success==true)then
continue
end
end
visitFailures=0
filterState.started=true
filterState.petId=id
local seenRunning=false
local startAt=os.clock()
local reachedLimit=false
local matched=false
while stillOn()do
local pet=currentPet(id)
if not pet then
processed[id]=true
break
end
if hasChosenEnchant(pet)then
matched=true
break
end
local nextPrice=nextRollPrice(id)
local liveLimit=parseStopAmount(filterState.stopText)
if not nextPrice or not liveLimit then
notice("Could not verify reroll price; stopping native auto")
reachedLimit=true
break
end
filterState.lastPrice=nextPrice
if nextPrice>=liveLimit then
reachedLimit=true
break
end
local currentId=player:GetAttribute("EnchantAutoPet")
if currentId==id then seenRunning=true end
if seenRunning and currentId~=id then break end
if not seenRunning and os.clock()-startAt>5 then
notice("Native Auto Enchant not running for selected pet")
break
end
task.wait(0.1)
end
if filterState.started then
filterState.started=false
if player:GetAttribute("EnchantAutoPet")==id then
stopNative()
end
end
local settleUntil=os.clock()+5
while stillOn()and os.clock()<settleUntil do
if not stopRequestPending and player:GetAttribute("EnchantAutoPet")==nil then break end
task.wait(0.1)
end
if not stillOn()then return end
if player:GetAttribute("EnchantAutoPet")~=nil then
notice("Native AutoStop did not settle; paused to avoid multiple simultaneous enchants")
setEnchant(false)
return
end
local held=player:GetAttribute("EnchantHeldPet")
if held==id then
local doneDeadline=os.clock()+9
while stillOn()and player:GetAttribute("EnchantHeldPet")==id
and player:GetAttribute("EnchantHeldState")~="Done"
and os.clock()<doneDeadline do
task.wait(0.15)
end
if not stillOn()then return end
local claimed,reason=claimReadySelected(token,id)
if not claimed then
notice("Selected pet still waiting for native Claim: "..tostring(reason)
.."; leaving it in place instead of starting another pet","after-stop-claim")
if reason=="claim-rejected"or reason=="other-pet"
or reason=="missing-claim-remote"then
setEnchant(false)
return
end
task.wait(0.7)
continue
end
elseif held~=nil then
notice("Another pet is held at Enchant Machine; finish it before continuing")
setEnchant(false)
return
end
local latest=currentPet(id)
matched=latest and hasChosenEnchant(latest)or matched
if matched or reachedLimit or latest==nil then
processed[id]=true
if matched then
notice("Selected enchant obtained in Slot "..tostring(filterState.slot)
.."; moving to next "..tostring(filterState.petName),"enchant-matched")
elseif reachedLimit then
notice("Pet reached Stop Amount; moving to next "..tostring(filterState.petName),"cap")
end
else
notice("Native Enchant ended before selected filter in Slot "
..tostring(filterState.slot).."; paused (not marked done)","enchant-unmatched")
if stillOn()then setEnchant(false)end
return
end
task.wait(0.35)
end
end)
end)
local chooseRow=card(pages.Main,"Enchant Filters")
chooseRow.LayoutOrder=12
local choose=rightButton(chooseRow,#filterNames>0 and"SELECT"or"NEED CONFIG")
local filterMenu=rounded(ui("ScrollingFrame",content,{
Size=UDim2.fromOffset(175,156),Position=UDim2.fromOffset(5,65),
BackgroundColor3=C.side,BorderSizePixel=0,Visible=false,
ZIndex=40,Active=true,ScrollingEnabled=true,
ScrollingDirection=Enum.ScrollingDirection.Y,
ScrollBarThickness=4,CanvasSize=UDim2.fromOffset(0,156)
}),8)
table.insert(menuFrames,filterMenu)
local activeGroup=nil
local function summary()
local n,one=0,nil
for _,name in ipairs(filterNames)do
if filterState.picked[name]then n+=1;one=name end
end
choose.Text=n==0 and(#filterNames>0 and"SELECT"or"NEED CONFIG")
or n==1 and one or tostring(n).." selected"
end
local function positionFilterMenu()
local factor=scale.Scale
if factor<=0 then return false end
local p=choose.AbsolutePosition-content.AbsolutePosition
local width,height=content.AbsoluteSize.X/factor,content.AbsoluteSize.Y/factor
local top,bottom=76,height-8
local page=choose:FindFirstAncestorWhichIsA("ScrollingFrame")
if page and page:IsDescendantOf(content)then
local offset=(page.AbsolutePosition.Y-content.AbsolutePosition.Y)/factor
top=math.max(top,offset)
bottom=math.min(bottom,offset+page.AbsoluteSize.Y/factor)
end
local aTop,aBottom=p.Y/factor,(p.Y+choose.AbsoluteSize.Y)/factor
if aBottom<=top or aTop>=bottom then return false end
local below,above=math.max(0,bottom-aBottom),math.max(0,aTop-top)
local desired=186
local useBelow=below>=desired or below>=above
local available=useBelow and below or above
local actualH=math.min(desired,math.max(0,available))
if actualH<38 then return false end
local x=math.clamp(p.X/factor,0,math.max(0,width-182))
local y=useBelow and aBottom or aTop-actualH
filterMenu.Size=UDim2.fromOffset(175,actualH)
filterMenu.Position=UDim2.fromOffset(x,math.clamp(y,top,math.max(top,bottom-actualH)))
return true
end
local renderFilterList
renderFilterList=function()
for _,child in ipairs(filterMenu:GetChildren())do
if child:IsA("TextButton")then child:Destroy()end
end
local entries={}
if not activeGroup then
for _,group in ipairs(filterGroups)do
local members=groupMembers[group]
local n=0
for _,name in ipairs(members)do
if filterState.picked[name]then n+=1 end
end
table.insert(entries,{label=(group=="Clicks"and"Click"or group)
.." List ("..tostring(n).."/"..tostring(#members)..")",group=group})
end
else
table.insert(entries,{label="< BACK TO LISTS",back=true})
local members=groupMembers[activeGroup]
if#members>0 then
local allPicked=true
for _,name in ipairs(members)do
if not filterState.picked[name]then allPicked=false;break end
end
table.insert(entries,{label=allPicked and"CLEAR THIS LIST"or"SELECT ALL",all=true})
for _,name in ipairs(members)do
table.insert(entries,{label=name,name=name})
end
else
table.insert(entries,{label="No available filters",empty=true})
end
end
filterMenu.CanvasSize=UDim2.fromOffset(0,#entries*34+8)
filterMenu.CanvasPosition=Vector2.zero
for i,entry in ipairs(entries)do
local picked=entry.name and filterState.picked[entry.name]
local label=picked and("[x] "..entry.label)or entry.label
local b=button(filterMenu,label,UDim2.fromOffset(160,30),UDim2.fromOffset(5,4+(i-1)*34))
b.ZIndex=41
if picked then b.BackgroundColor3=C.green end
if entry.group then b.BackgroundColor3=C.selected end
if entry.empty then b.AutoButtonColor=false end
b.MouseButton1Click:Connect(function()
if entry.empty then return end
if entry.group then
activeGroup=entry.group
elseif entry.back then
activeGroup=nil
else
if entry.all then
local members=groupMembers[activeGroup]
local allPicked=true
for _,name in ipairs(members)do
if not filterState.picked[name]then allPicked=false;break end
end
for _,name in ipairs(members)do filterState.picked[name]=not allPicked or nil end
elseif entry.name then
filterState.picked[entry.name]=not filterState.picked[entry.name]or nil
end
summary()
if filterState.enabled then
setEnchant(false)
notice("Enchant filters changed; toggle ON to apply new selection")
end
end
renderFilterList()
end)
end
end
on(choose.MouseButton1Click,function()
local showing=not filterMenu.Visible
hideMenus()
if not showing then return end
if#filterNames==0 then
notice("EnchantConfig missing or no valid enchant names")
return
end
if not positionFilterMenu()then return end
activeGroup=nil
renderFilterList()
filterMenu.Visible=true
end)
summary()
local petButton=rightButton(card(pages.Main,"Enchant Pet"),"SELECT PET")
petButton.Parent.LayoutOrder=13
local function updatePetButton()
petButton.Text=filterState.petName and filterState.petName:sub(1,15)or"SELECT PET"
end
local picker=rounded(ui("Frame",content,{
Size=UDim2.fromOffset(218,245),Position=UDim2.fromOffset(6,65),
BackgroundColor3=C.side,BorderSizePixel=0,
Visible=false,ZIndex=55,ClipsDescendants=false
}),8)
ui("UIStroke",picker,{Color=C.blue,Thickness=1})
local searchBox=rounded(ui("TextBox",picker,{
Size=UDim2.new(1,-12,0,32),Position=UDim2.fromOffset(6,6),
BackgroundColor3=C.card,BorderSizePixel=0,
TextColor3=C.white,PlaceholderText="Search pet name...",Text="",
ClearTextOnFocus=false,Font=Enum.Font.Gotham,TextSize=12,
TextXAlignment=Enum.TextXAlignment.Left,ZIndex=56
}),6)
local petResults=ui("ScrollingFrame",picker,{
Size=UDim2.new(1,-12,1,-47),Position=UDim2.fromOffset(6,42),
BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,
Active=true,ScrollingEnabled=true,ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,0),ZIndex=56
})
local petLayout=ui("UIListLayout",petResults,{
Padding=UDim.new(0,3),SortOrder=Enum.SortOrder.LayoutOrder
})
uiDesign.bindScrollCanvas(petResults,petLayout,12)
local function renderPets()
for _,obj in ipairs(petResults:GetChildren())do
if obj:IsA("TextButton")or obj:IsA("TextLabel")then obj:Destroy()end
end
local query=searchBox.Text:lower():gsub("^%s+",""):gsub("%s+$","")
local shown=0
for _,name in ipairs(availableSpecies())do
if query==""or name:lower():find(query,1,true)then
shown+=1
local b=rounded(ui("TextButton",petResults,{
Name="PetChoice",Size=UDim2.new(1,-6,0,30),
LayoutOrder=shown,BackgroundColor3=C.card,BorderSizePixel=0,
Text=name,TextColor3=filterState.petName==name and C.green or C.white,
Font=Enum.Font.Gotham,TextSize=11,
TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=57
}),5)
b.MouseButton1Click:Connect(function()
filterState.petName=name
filterState.petId=nil
picker.Visible=false
updatePetButton()
if filterState.enabled then
setEnchant(false)
notice("Pet name changed; toggle Auto Enchant ON again")
end
end)
end
end
if shown==0 then
ui("TextLabel",petResults,{
Size=UDim2.new(1,-6,0,32),BackgroundTransparency=1,
Text=query==""and"No pets in inventory"or"No matches",
TextColor3=C.muted,TextSize=11,
Font=Enum.Font.Gotham,ZIndex=57
})
end
end
on(searchBox:GetPropertyChangedSignal("Text"),function()
if picker.Visible then renderPets()end
end)
on(petButton.MouseButton1Click,function()
local showing=not picker.Visible
hideMenus()
picker.Visible=showing
if not showing then return end
local factor=math.max(scale.Scale,0.01)
local anchorTop=(petButton.AbsolutePosition.Y-content.AbsolutePosition.Y)/factor
local viewH=content.AbsoluteSize.Y/factor
local y=anchorTop+30
if y+245>viewH-6 then y=math.max(76,anchorTop-245)end
local viewW=content.AbsoluteSize.X/factor
picker.Position=UDim2.fromOffset(math.max(4,viewW-224),math.max(76,y))
searchBox.Text=""
petResults.CanvasPosition=Vector2.zero
renderPets()
end)
on(pages.Main:GetPropertyChangedSignal("CanvasPosition"),function()picker.Visible=false end)
on(pages.Main:GetPropertyChangedSignal("Visible"),function()if not pages.Main.Visible then picker.Visible=false end end)
on(window:GetPropertyChangedSignal("Visible"),function()if not window.Visible then picker.Visible=false end end)
local slotRow=card(pages.Main,"Enchant Slot")
slotRow.LayoutOrder=14
local slotButton=rightButton(slotRow,"Slot 1")
local function applySlot(slot)
local n=tonumber(slot)
if n~=1 and n~=2 then return end
if filterState.enabled then setEnchant(false)end
filterState.slot=n
slotButton.Text="Slot "..tostring(n)
end
dropdown(slotButton,{
{label="Slot 1",value=1},
{label="Slot 2",value=2}
},function(selectedSlot)applySlot(selectedSlot)end)
local priceRow=card(pages.Main,"Enchant Stop Amount")
priceRow.LayoutOrder=15
local amountBox=rounded(ui("TextBox",priceRow,{
Size=UDim2.fromOffset(118,27),
Position=UDim2.new(1,-126,0.5,-14),
BackgroundColor3=C.side,BorderSizePixel=0,
TextColor3=C.white,Text=filterState.stopText,
PlaceholderText="e.g. 1b",ClearTextOnFocus=false,
Font=Enum.Font.Gotham,TextSize=12
}),8)
on(amountBox.FocusLost,function()
local value=amountBox.Text:match("^%s*(.-)%s*$")
if parseStopAmount(value)then
filterState.stopText=value
amountBox.TextColor3=C.white
if filterState.enabled and filterState.petId then
local price=nextRollPrice(filterState.petId)
local limit=parseStopAmount(value)
if not price or price>=limit then
notice("Updated stop amount; checking next reroll price")
end
end
else
amountBox.TextColor3=C.red
if filterState.enabled then setEnchant(false)end
notice("Invalid Stop Amount; use 100, 1000, 1k, 1m, 1b or 1t")
end
end)
settingsUI.getEnchantConfig=function()
local names={}
for _,name in ipairs(filterNames)do
if filterState.picked[name]then table.insert(names,name)end
end
return{Enabled=filterState.enabled,Filters=names,
PetName=filterState.petName,Slot=filterState.slot,
StopAmount=filterState.stopText}
end
settingsUI.applyEnchantConfig=function(data)
setEnchant(false)
filterState.petId=nil
filterState.petName=nil
filterState.picked={}
filterState.slot=1
if type(data)=="table"then
if type(data.Filters)=="table"then
for _,name in ipairs(data.Filters)do
if filterSeen[name]then filterState.picked[name]=true end
end
end
if type(data.PetName)=="string"and#data.PetName>=1
and#data.PetName<=90 and not data.PetName:match("[%c]")then
filterState.petName=data.PetName
end
if type(data.StopAmount)=="string"and parseStopAmount(data.StopAmount)then
filterState.stopText=data.StopAmount
elseif type(data.StopAmount)=="number"and data.StopAmount>0 then
filterState.stopText=tostring(data.StopAmount)
end
end
if type(data)=="table"and(data.Slot==1 or data.Slot==2)then
filterState.slot=data.Slot
end
slotButton.Text="Slot "..tostring(filterState.slot)
amountBox.Text=filterState.stopText
amountBox.TextColor3=C.white
updatePetButton()
summary()
if type(data)=="table"and data.Enabled==true
and filterState.petName and next(filterState.picked)then
setEnchant(true)
end
end
settingsUI.enchantShutdown=function()
filterState.enabled=false
filterState.token+=1
if filterState.started then
filterState.started=false
stopNative()
end
finishEnchantTravel()
end
end
do
local row=card(pages.Egg,"Auto Delete Pet")
local selector=rightButton(card(pages.Egg,"Delete Rarities"),"SELECT")
local mutationSelector=rightButton(card(pages.Egg,"Delete Mutations"),"SELECT")
local eventDelete={row=card(pages.Event,"Auto Delete Pet"),selector=rightButton(card(pages.Event,"Delete Rarities"),"SELECT"),mutationSelector=rightButton(card(pages.Event,"Delete Mutations"),"SELECT")}
eventDelete.row.LayoutOrder=50
eventDelete.selector.Parent.LayoutOrder=60
eventDelete.mutationSelector.Parent.LayoutOrder=70
local rarityNames={"Common","Rare","Epic","Legendary","Mythical","Godly"}
local tierNames={"Normal","Golden","Diamond","Shiny"}
local tierLabels={Normal="Normal",Golden="Gold",Diamond="Diamond",Shiny="Rainbow"}
local ranks={Common=true,Rare=true,Epic=true,Legendary=true,Mythical=true,Godly=true}
local tiers={Normal=true,Golden=true,Diamond=true,Shiny=true}
local picked,pickedTiers={},{}
local rarity,mutationSetting="",""
local optionButtons,tierButtons
local enabled,dirty,scheduled,pending=false,false,false,nil
local managed,cache={},{}
local retryAt,nextVerify,failures,lastNotice=0,0,0,-math.huge
local eggService
local setDelete
local function module(name,path)
if cache[name]then return cache[name]end
local obj=getRemote(path,"ModuleScript")
if not obj then return nil end
local ok,value=pcall(require,obj)
if ok and type(value)=="table"then cache[name]=value;return value end
end
local function read(egg,want)
local dc=module("data",{"Controllers","Core","DataController"})
local catalog=module("eggs",{"Shared","Pets","LaunchEggConfig"})
local pets=module("pets",{"Shared","Pets","LaunchPetConfig"})
local rules=module("rules",{"Shared","Pets","HatchRulesConfig"})
if not(dc and catalog and pets and rules and type(rules.AutoDeleteKey)=="function")then return nil end
local replica=dc:GetReplica()
local data=replica and replica.Data
local ed=data and data.Eggs
local cfg=catalog[egg]
if type(ed)~="table"or type(ed.AutoDelete)~="table"or type(cfg)~="table"or type(cfg.Pets)~="table"then return nil end
local entries=ed.AutoDelete[egg]or{}
if type(entries)~="table"then return nil end
for k,v in pairs(entries)do
if type(k)~="number"or k%1~=0 or k<1 or k>#entries or type(v)~="string"then return nil end
end
local keys={}
if want then
for name in pairs(cfg.Pets)do
local pet=pets[name]
local rank=type(pet)=="table"and pet.Rarity
if rank=="Basic"then rank="Common"elseif rank=="Mythic"then rank="Mythical"end
if type(name)=="string"and picked[rank]and not(type(cfg.Secrets)=="table"and cfg.Secrets[name]~=nil)then
for tier in pairs(pickedTiers)do
if table.find(rules.AutoDeleteTiers or{},tier)then
local key=rules.AutoDeleteKey(name,tier)
if type(key)=="string"then keys[key]=true end
end
end
end
end
end
return entries,keys
end
local function safeRead(egg,want)
local ok,a,b=pcall(read,egg,want)
if ok then return a,b end
end
local function sameSet(a,b)
for k in pairs(a)do if not b[k]then return false end end
for k in pairs(b)do if not a[k]then return false end end
return true
end
local function entrySet(entries)
local out={}
for _,key in ipairs(entries)do out[key]=true end
return out
end
local function retry(reason,egg)
failures=math.min(failures+1,5)
retryAt=os.clock()+math.min(20,2^failures)
dirty=true
if os.clock()-lastNotice>=10 then
lastNotice=os.clock()
consoleWarn("[AGONY AUTO DELETE]",reason,egg or "")
end
return false
end
local function fireFilter(egg,output)
local payload={Egg=egg,Entries=output}
if not eggService then
local ok,service=pcall(function()
local comm=require(RS.Packages.Comm).ClientComm
return comm.new(RS.RemoteServices,false,"EggService"):BuildObject()
end)
if ok and service and service.AutoDeleteRequested then eggService=service end
end
if eggService then
return pcall(function()eggService.AutoDeleteRequested:Fire(payload)end)
end
local remote=getRemote({"RemoteServices","EggService","RE","AutoDeleteRequested"},"RemoteEvent")
if not remote then return false,"REMOTE UNAVAILABLE"end
return pcall(function()remote:FireServer(payload)end)
end
local function syncEgg(egg,want)
local entries,desired=safeRead(egg,want)
if not entries then return retry("Data unavailable",egg)end
if not alive then return false end
if want~=(enabled and egg==eggSelected)then dirty=true;return false end
local before=entrySet(entries)
local previous=managed[egg]or{}
local output,seen={},{}
for _,key in ipairs(entries)do
if(not previous[key]or desired[key])and not seen[key]then
table.insert(output,key);seen[key]=true
end
end
for key in pairs(desired)do
if not seen[key]then table.insert(output,key);seen[key]=true end
end
local ownership={}
for k in pairs(previous)do if before[k]or desired[k]then ownership[k]=true end end
if sameSet(before,seen)then
managed[egg]=next(ownership)and ownership or nil
failures,retryAt=0,0
return true
end
local ok,err=fireFilter(egg,output)
if not ok then eggService=nil;return retry("Request failed: "..tostring(err),egg)end
local changed={}
for k in pairs(before)do if not seen[k]then changed[k]=false end end
for k in pairs(seen)do if not before[k]then changed[k]=true;ownership[k]=true end end
managed[egg]=next(ownership)and ownership or nil
pending={egg=egg,changed=changed,deadline=os.clock()+8}
return true
end
local function runSync()
if pending or not dirty or not alive or os.clock()<retryAt then return end
dirty=false
for egg in pairs(managed)do
if not enabled or egg~=eggSelected then
if not syncEgg(egg,false)then return end
if pending then dirty=true;return end
end
end
if enabled then syncEgg(eggSelected,true)end
end
local function queueSync()
dirty=true
if scheduled then return end
scheduled=true
task.defer(function()
local ok,err=pcall(runSync)
scheduled=false
if not ok then retry(tostring(err))end
end)
end
local function redraw(names,selection,buttons,anchor,labels)
local list={}
for _,name in ipairs(names)do
local display=labels and labels[name]or name
if selection[name]then table.insert(list,name)end
if buttons and buttons[name]then
buttons[name].Text=display
buttons[name].BackgroundColor3=selection[name]and C.green or C.side
end
end
if buttons and buttons.__all then
buttons.__all.BackgroundColor3=#list==#names and C.green or C.side
end
anchor.Text=#list==0 and"SELECT"or(#list==#names and("ALL ("..#names..")")
or(#list==1 and(labels and labels[list[1]]or list[1])or(#list.." selected")))
return table.concat(list,",")
end
local function paint()
rarity=redraw(rarityNames,picked,optionButtons,selector)
mutationSetting=redraw(tierNames,pickedTiers,tierButtons,mutationSelector,tierLabels)
redraw(rarityNames,picked,eventDelete.optionButtons,eventDelete.selector)
redraw(tierNames,pickedTiers,eventDelete.tierButtons,eventDelete.mutationSelector,tierLabels)
if enabled then queueSync()end
end
local function choices(names,labels)
local out={{label="SELECT ALL",value="__all"}}
for _,name in ipairs(names)do table.insert(out,{label=labels and labels[name]or name,value=name})end
return out
end
local function pick(value,selection,names,valid)
if value=="__all"then
local all=true
for _,name in ipairs(names)do if not selection[name]then all=false end end
for _,name in ipairs(names)do selection[name]=not all or nil end
elseif valid[value]then selection[value]=not selection[value]or nil end
paint()
if configStateChanged then pcall(configStateChanged)end
end
optionButtons=dropdown(selector,choices(rarityNames),function(v)pick(v,picked,rarityNames,ranks)end,true)
tierButtons=dropdown(mutationSelector,choices(tierNames,tierLabels),function(v)pick(v,pickedTiers,tierNames,tiers)end,true)
eventDelete.optionButtons=dropdown(eventDelete.selector,choices(rarityNames),function(v)pick(v,picked,rarityNames,ranks)end,true)
eventDelete.tierButtons=dropdown(eventDelete.mutationSelector,choices(tierNames,tierLabels),function(v)pick(v,pickedTiers,tierNames,tiers)end,true)
local function changeDelete(v)
if enabled==v then return end
enabled=v
setDelete(v)
eventDelete.set(v)
queueSync()
end
setDelete=toggle(row,changeDelete)
eventDelete.set=toggle(eventDelete.row,changeDelete)
settingsUI.setDeleteEnabled=setDelete
settingsUI.getDeleteEnabled=function()return enabled end
settingsUI.getDeleteRarity=function()return rarity end
settingsUI.getDeleteMutation=function()return mutationSetting end
settingsUI.eventDeleteReady=function(egg)
if not enabled then return true end
if pending then return false end
local entries,wanted=safeRead(egg,true)
if not entries then return false end
local current=entrySet(entries)
for key in pairs(wanted)do if not current[key]then return false end end
for key in pairs(managed[egg]or{})do
if current[key]and not wanted[key]then return false end
end
return true
end
local function parse(value,valid,isTier)
local result={}
for name in tostring(value or""):gmatch("[^,]+")do
name=name:match("^%s*(.-)%s*$")
if isTier then
if name=="Gold"then name="Golden"elseif name=="Rainbow"then name="Shiny"end
elseif name=="Mythic"then name="Mythical"end
if valid[name]then result[name]=true end
end
return result
end
settingsUI.setDeleteRarity=function(v)picked=parse(v,ranks,false);paint()end
settingsUI.setDeleteMutation=function(v)pickedTiers=parse(v,tiers,true);paint()end
paint()
local lastEgg=eggSelected
task.spawn(function()
while alive do
if lastEgg~=eggSelected then lastEgg=eggSelected;if enabled then queueSync()end end
if pending and not scheduled then
local entries=safeRead(pending.egg,false)
if entries then
local state=entrySet(entries)
local accepted=true
for key,expected in pairs(pending.changed)do
if(state[key]==true)~=expected then accepted=false;break end
end
if accepted then
local owned=managed[pending.egg]or{}
for key,expected in pairs(pending.changed)do if not expected then owned[key]=nil end end
managed[pending.egg]=next(owned)and owned or nil
pending=nil
failures,retryAt=0,0
nextVerify=os.clock()+5
dirty=true
end
end
if pending and os.clock()>=pending.deadline then
local egg=pending.egg
pending=nil
retry("Game did not confirm filter update; retrying",egg)
end
end
if os.clock()>=nextVerify then
nextVerify=os.clock()+5
if enabled or next(managed)then dirty=true end
end
if dirty and not pending and not scheduled and os.clock()>=retryAt then queueSync()end
task.wait(0.2)
end
end)
end
local function setupTrade()
local tradePage=pages.Trade
local chooseUser=rightButton(card(tradePage,"Trade With"),"SELECT USER")
local tradeSearch=rounded(ui("TextBox",card(tradePage,"Search Pets"),{
Size=UDim2.fromOffset(118,27),
Position=UDim2.new(1,-126,0.5,-14),
BackgroundColor3=C.side,
BorderSizePixel=0,
TextColor3=C.white,
PlaceholderText="Pet name / tier",
Text="",
ClearTextOnFocus=false,
Font=Enum.Font.Gotham,
TextSize=10
}),8)
local watchSearch=rounded(ui("TextBox",card(tradePage,"Watch Pet Name"),{
Size=UDim2.fromOffset(118,27),
Position=UDim2.new(1,-126,0.5,-14),
BackgroundColor3=C.side,
BorderSizePixel=0,
TextColor3=C.white,
PlaceholderText="Arch Angel",
Text="",
ClearTextOnFocus=false,
Font=Enum.Font.Gotham,
TextSize=10
}),8)
local searchWatch=rightButton(card(tradePage,"Pet Catalog Search"),"FIND")
local watchMatches=rounded(ui("ScrollingFrame",tradePage,{
Size=UDim2.new(1,-5,0,84),
BackgroundColor3=C.card,
BackgroundTransparency=0.25,
BorderSizePixel=0,
ScrollBarThickness=3,
ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,0),
ClipsDescendants=true
}),8)
local matchLayout=ui("UIListLayout",watchMatches,{
SortOrder=Enum.SortOrder.LayoutOrder,
Padding=UDim.new(0,3)
})
uiDesign.bindScrollCanvas(watchMatches,matchLayout,10)
local addWatch=rightButton(card(tradePage,"Add Exact Pet Name"),"ADD")
local watchRow=card(tradePage,"Watched Names: 0")
local clearWatch=rightButton(watchRow,"CLEAR")
local watchList=rounded(ui("ScrollingFrame",tradePage,{
Size=UDim2.new(1,-5,0,83),
BackgroundColor3=C.card,
BackgroundTransparency=0.25,
BorderSizePixel=0,
ScrollBarThickness=3,
ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,0),
ClipsDescendants=true
}),8)
local watchLayout=ui("UIListLayout",watchList,{
SortOrder=Enum.SortOrder.LayoutOrder,
Padding=UDim.new(0,3)
})
uiDesign.bindScrollCanvas(watchList,watchLayout,10)
local refreshPetsButton=rightButton(card(tradePage,"Owned Pets"),"REFRESH")
local petList=rounded(ui("ScrollingFrame",tradePage,{
Size=UDim2.new(1,-5,0,134),
BackgroundColor3=C.card,
BackgroundTransparency=0.25,
BorderSizePixel=0,
ScrollBarThickness=3,
ScrollingDirection=Enum.ScrollingDirection.Y,
CanvasSize=UDim2.fromOffset(0,0),
ClipsDescendants=true
}),8)
local petLayout=ui("UIListLayout",petList,{
SortOrder=Enum.SortOrder.LayoutOrder,
Padding=UDim.new(0,3)
})
uiDesign.bindScrollCanvas(petList,petLayout,10)
local selectedRow=card(tradePage,"Selected Pets: 0")
local clearSelected=rightButton(selectedRow,"CLEAR")
local autoTradeRow=card(tradePage,"Auto Trade")
local itemTrade={enabled=false,amount=1,desired=0,before=0,blocked=false,waitUntil=0,id="PirateVaultKey",names={PirateVaultKey="Pirate Vault Key"}}
itemTrade.row=card(tradePage,"Auto Trade Item")
itemTrade.item=rightButton(card(tradePage,"Trade Item"),"Pirate Vault Key")
itemTrade.item.TextTruncate=Enum.TextTruncate.AtEnd
itemTrade.amountButton=rounded(ui("TextBox",card(tradePage,"Trade Amount"),{Size=UDim2.fromOffset(150,30),Position=UDim2.new(1,-161,0.5,-15),BackgroundColor3=C.selected,BorderSizePixel=0,TextColor3=C.white,Text="1",PlaceholderText="1-40",ClearTextOnFocus=false,Font=Enum.Font.Gotham,TextSize=12}),8)
uiDesign.stroke(itemTrade.amountButton,C.red,0.55)
local tradeState=label(tradePage,"Select rarity and recipient to start auto trade",UDim2.new(1,-10,0,30),nil,10)
tradeState.TextColor3=C.muted
tradeState.TextWrapped=true
tradeState.TextYAlignment=Enum.TextYAlignment.Center
local petSelectRow=card(tradePage,"Select Pet")
local petSelectButton=rightButton(petSelectRow,"CHOOSE PET")
local acceptRow=card(tradePage,"Auto Accept Trade")
local bagRow=card(tradePage,"Inventory")
local bagButton=rightButton(bagRow,"OPEN INVENTORY")
for _,oldControl in ipairs({
tradeSearch.Parent,watchSearch.Parent,searchWatch.Parent,
watchMatches,addWatch.Parent,watchRow,watchList,
refreshPetsButton.Parent,petList,selectedRow
})do
oldControl.Visible=false
end
chooseUser.Parent.LayoutOrder=-100
autoTradeRow.LayoutOrder=-90
acceptRow.LayoutOrder=-80
petSelectRow.LayoutOrder=-75
itemTrade.row.LayoutOrder=-25
itemTrade.item.Parent.LayoutOrder=-24
itemTrade.amountButton.Parent.LayoutOrder=-23
tradeState.LayoutOrder=-22
bagRow.LayoutOrder=9999
itemTrade.header=function(order,title,description)
local section=ui("Frame",tradePage,{Size=UDim2.new(1,-5,0,46),BackgroundTransparency=1,LayoutOrder=order})
local heading=label(section,title,UDim2.new(1,-14,0,18),UDim2.fromOffset(7,7),12)
heading.TextColor3=C.red
local detail=label(section,description,UDim2.new(1,-14,0,17),UDim2.fromOffset(7,25),10)
detail.TextColor3=C.muted
end
itemTrade.header(-70,"PET TRADING","Choose rarities and minimum amounts.")
itemTrade.header(-30,"ITEM TRADING","Pirate Vault Key only. Trade Amount is a maximum.")
ui("Frame",tradePage,{Size=UDim2.new(1,-5,0,12),BackgroundTransparency=1,LayoutOrder=9998})
tradeState.Size=UDim2.new(1,-6,0,35)
tradeState.Visible=false
petSelectRow.Visible=false
local rarityKey="Secret"
local thresholds={Mythic=50,Godly=20,Secret=1}
local rarityOrder={"Mythic","Godly","Secret"}
local pickedRarities={Secret=true}
local draining={}
local readyRarities={}
local preparingTradePets=false
local rarityButton=rightButton(card(tradePage,"Trade Rarity"),"Secret")
rarityButton.Parent.LayoutOrder=-60
local rarityHint=label(tradePage,"Secret: any amount | Mythic/Godly: custom threshold",UDim2.new(1,-10,0,20),nil,10)
rarityHint.TextColor3=C.muted
rarityHint.Visible=false
local selectedUserId=nil
local selectedPets={}
local watchedPetNames={}
local attemptedIds={}
local sessionFinished=false
local sessionArmed=false
local sessionSucceeded=false
local autoEnabled=false
local autoAcceptEnabled=false
local autoAcceptGeneration=0
local incomingPending=nil
local incomingPartner=nil
local incomingActive=false
local incomingGiftSeen=false
local incomingLockSent=false
local incomingConfirmSent=false
local incomingReadyAfter=0
local incomingStartedAt=0
local incomingLastOfferAt=0
local incomingBlocked=false
local lastTradeClosedAt=-math.huge
local tradeGeneration=0
local autoToggle
local currentTarget=nil
local sessionActive=false
local sentOffer=false
local receivedOffer=false
local lastRevision=0
local readyAfter=0
local requestSentAt=0
local lockSent=false
local lockSentAt=0
local localLocked=false
local reviewStarted=false
local confirmSent=false
local confirmSentAt=0
local tradeUpdateConnection=nil
local tradeUpdateEvent=nil
local tradeController
local cachedDataController
local freshOfferIds
local lastCollectorResponseAt=-math.huge
local collectorResponsePendingUntil=-math.huge
local thresholdValues={5,10,20,50}
local thresholdButtons={}
local function setThreshold(rarity,value)
value=tonumber(value)
if rarity~="Mythic"and rarity~="Godly"then return end
if not value or not table.find(thresholdValues,value)then return end
if sessionArmed or incomingActive or incomingPending~=nil then return end
thresholds[rarity]=value
thresholdButtons[rarity].Text=tostring(value)
draining={};readyRarities={}
preparingTradePets=false
end
for index,rarity in ipairs({"Godly","Mythic"})do
local labelText=rarity.." Trade Amount"
local row=card(tradePage,labelText)
row.LayoutOrder=-60+index*10
local anchor=rightButton(row,tostring(thresholds[rarity]))
thresholdButtons[rarity]=anchor
local options={}
for _,value in ipairs(thresholdValues)do
table.insert(options,{label=tostring(value),value=value})
end
dropdown(anchor,options,function(value)setThreshold(rarity,value)end)
end
settingsUI.tradeBlocksEquip=function()
return autoEnabled and(preparingTradePets or sessionArmed or tradePaused)
end
local rarityButtons
local function refreshTradeRarity()
local names={}
for _,key in ipairs(rarityOrder)do
if pickedRarities[key]then table.insert(names,key)end
if rarityButtons and rarityButtons[key]then
rarityButtons[key].BackgroundColor3=pickedRarities[key]and C.green or C.side
end
end
rarityKey=table.concat(names,",")
rarityButton.Text=#names==0 and"SELECT"or(#names==3 and"ALL (3)"or(#names==1 and names[1]or tostring(#names).." selected"))
end
local function setTradeRarity(value)
if sessionArmed or incomingActive or incomingPending~=nil then return false end
local choices={}
for rawKey in tostring(value or"Secret"):gmatch("[^,]+")do
local key=rawKey:match("^%s*(.-)%s*$")
if thresholds[key]then choices[key]=true end
end
pickedRarities=choices
draining={};readyRarities={};preparingTradePets=false
refreshTradeRarity()
return true
end
rarityButtons=dropdown(rarityButton,{
{label="Mythic",value="Mythic"},
{label="Godly",value="Godly"},
{label="Secret",value="Secret"}
},function(value)
if sessionArmed or incomingActive or incomingPending~=nil then return end
if not thresholds[value]then return end
pickedRarities[value]=not pickedRarities[value]or nil
draining[value]=nil;readyRarities[value]=nil
preparingTradePets=false
refreshTradeRarity()
end,true)
refreshTradeRarity()
local function tradeStatus(value,color)
if alive then
tradeState.Text=tostring(value)
tradeState.TextColor3=color or C.muted
end
end
local function tradeRemote(name)
local r=getRemote({"RemoteServices","TradingService","RE",name})
if r and(r:IsA("RemoteEvent")or r:IsA("UnreliableRemoteEvent"))then
return r
end
return nil
end
local function tradeData()
if cachedDataController==nil then
local good,data=pcall(function()
return require(RS.Controllers.Core.DataController)
end)
if good and type(data)=="table"then cachedDataController=data end
end
if not cachedDataController then return nil end
local ok,replica=pcall(function()return cachedDataController:GetReplica()end)
if ok and type(replica)=="table"and type(replica.Data)=="table"then
return replica.Data
end
return nil
end
function itemTrade.count()
local data=tradeData()
local owned=data and data.Items and data.Items.Owned
if type(owned)~="table"then return nil end
local amount=tonumber(owned[itemTrade.id])or 0
if amount<0 or amount~=amount or amount==math.huge then return nil end
return math.floor(amount)
end
function itemTrade.setItem(value)
if sessionArmed or incomingActive or incomingPending~=nil or itemTrade.enabled then return false end
if type(value)~="string"or not itemTrade.names[value]then return false end
itemTrade.id=value
itemTrade.item.Text=itemTrade.names[value]
itemTrade.desired,itemTrade.before,itemTrade.waitUntil=0,0,0
if configStateChanged then pcall(configStateChanged)end
return true
end
itemTrade.item.Active=false
itemTrade.item.AutoButtonColor=false
function itemTrade.setAmount(value)
value=tonumber(value)
if sessionArmed or incomingActive or incomingPending~=nil or not value or value~=value or value<1 or value>40 or value~=math.floor(value)then return false end
itemTrade.amount=value
itemTrade.amountButton.Text=tostring(value)
if configStateChanged then pcall(configStateChanged)end
return true
end
on(itemTrade.amountButton.FocusLost,function()
if not itemTrade.setAmount(itemTrade.amountButton.Text)then itemTrade.amountButton.Text=tostring(itemTrade.amount)end
end)
function itemTrade.quantity(owned,limit)
return math.max(0,math.min(math.floor(tonumber(owned)or 0),math.floor(tonumber(limit)or 1)))
end
local function ownedPets()
local data=tradeData()
local pets=data and data.Pets
if type(pets)~="table"or type(pets.Owned)~="table"then
return nil,nil
end
return pets,data
end
local function activeFrozenFlag(value)
if value==nil or value==false or value==0 or value==""then return false end
if type(value)=="table"then return next(value)~=nil end
if type(value)=="string"then
local v=value:lower()
return v~="false"and v~="0"and v~="none"
end
return true
end
local function petFrozen(record)
return type(record)=="table"
and(activeFrozenFlag(record.Frozen)or activeFrozenFlag(record.FrozenAlso))
end
local function availablePet(id,record,pets,data)
if type(id)~="string"or type(record)~="table"then return false end
if type(record.Name)~="string"then return false end
if type(pets)~="table"or type(pets.Equipped)~="table"then return false end
if table.find(pets.Equipped,id)then return false end
if petFrozen(record)or record.Locked==true then return false end
if player:GetAttribute("EnchantHeldPet")==id or
player:GetAttribute("EnchantAutoPet")==id then return false end
local enchanting=data and data.Enchanting
if type(enchanting)=="table"and type(enchanting.Pending)=="table"
and enchanting.Pending.PetId==id then return false end
return true
end
local function petCount()
local n=0
for _ in pairs(selectedPets)do n+=1 end
return n
end
local function updateCount()
local count=petCount()
selectedRow:FindFirstChildOfClass("TextLabel").Text="Selected Pets: "..count
clearSelected.Text=count>0 and"CLEAR"or"EMPTY"
end
local function maxTradePets()
local ok,conf=pcall(function()
return require(RS.Shared.Trading.TradeTokens)
end)
if ok and type(conf)=="table"and tonumber(conf.MaxPets)then
return math.clamp(math.floor(conf.MaxPets),1,100)
end
return 10
end
local function selectedPetIds()
local ids={}
for id in pairs(selectedPets)do table.insert(ids,id)end
table.sort(ids)
return ids
end
local function normalizedPetName(name)
if type(name)~="string"then return""end
return(name:match("^%s*(.-)%s*$")or""):lower()
end
local function clearRows(parent)
for _,child in ipairs(parent:GetChildren())do
if child:IsA("GuiButton")or child:IsA("TextLabel")then
child:Destroy()
end
end
end
local function updateWatchList()
clearRows(watchList)
local names={}
for key,display in pairs(watchedPetNames)do
table.insert(names,{Key=key,Name=display})
end
table.sort(names,function(a,b)return a.Key<b.Key end)
watchRow:FindFirstChildOfClass("TextLabel").Text="Watched Names: "..#names
clearWatch.Text=#names>0 and"CLEAR"or"EMPTY"
if#names==0 then
petSelectButton.Text="CHOOSE PET"
elseif#names==1 then
local one=names[1].Name
petSelectButton.Text=#one>14 and(one:sub(1,12).."...")or one
else
petSelectButton.Text=tostring(#names).." PETS"
end
for i,entry in ipairs(names)do
local b=button(watchList,"  [x] "..entry.Name.."   (tap to remove)",
UDim2.new(1,-7,0,27))
b.LayoutOrder=i
b.TextXAlignment=Enum.TextXAlignment.Left
b.TextSize=10
b.BackgroundColor3=C.selected
b.MouseButton1Click:Connect(function()
if sessionArmed then
tradeStatus("Cannot change pets during active trade",C.red)
return
end
watchedPetNames[entry.Key]=nil
updateWatchList()
end)
end
end
local function addWatchName(name)
if sessionArmed then
tradeStatus("Cannot change pets during active trade",C.red)
return
end
local key=normalizedPetName(name)
if key==""or#key>80 then
tradeStatus("Enter a valid pet name",C.red)
return
end
if not watchedPetNames[key]then
local count=0
for _ in pairs(watchedPetNames)do count+=1 end
if count>=30 then
tradeStatus("Watch list limit is 30 names",C.red)
return
end
end
watchedPetNames[key]=name:match("^%s*(.-)%s*$")
watchSearch.Text=""
clearRows(watchMatches)
updateWatchList()
tradeStatus("Watching "..watchedPetNames[key].." (also future hatches)",C.green)
end
local cachedCatalogNames=nil
local function catalogNames()
if cachedCatalogNames then return cachedCatalogNames end
local seen,result={},{}
local ok,catalog=pcall(function()
return require(RS.Shared.Pets.OriginalPetCatalog)
end)
if ok and type(catalog)=="table"then
for k,item in pairs(catalog)do
local name=type(k)=="string"and k
or type(item)=="table"and item.Name or nil
if type(name)=="string"and name~=""then
local key=normalizedPetName(name)
if not seen[key]then
seen[key]=true
table.insert(result,name)
end
end
end
end
local pets=ownedPets()
if pets then
for _,item in pairs(pets.Owned)do
if type(item)=="table"and type(item.Name)=="string"then
local key=normalizedPetName(item.Name)
if not seen[key]then
seen[key]=true
table.insert(result,item.Name)
end
end
end
end
table.sort(result,function(a,b)return a:lower()<b:lower()end)
cachedCatalogNames=result
return result
end
local petPicker=rounded(ui("Frame",tradePage,{
Size=UDim2.new(1,-5,0,202),
LayoutOrder=-68,
BackgroundColor3=C.side,
BorderSizePixel=0,
Visible=false,
ClipsDescendants=true,
ZIndex=8
}),9)
table.insert(menuFrames,petPicker)
local pickerCaption=label(petPicker,"SELECT PETS (MULTI-PICK)",
UDim2.new(1,-93,0,26),UDim2.fromOffset(8,4),10)
pickerCaption.ZIndex=9
pickerCaption.TextYAlignment=Enum.TextYAlignment.Center
local pickerDone=button(petPicker,"DONE / BACK",
UDim2.fromOffset(83,25),UDim2.new(1,-88,0,4))
pickerDone.TextSize=10
pickerDone.BackgroundColor3=C.blue
pickerDone.ZIndex=10
on(pickerDone.MouseButton1Click,function()
petPicker.Visible=false
end)
local petFilter=rounded(ui("TextBox",petPicker,{
Text="",PlaceholderText="Search pet name...",
ClearTextOnFocus=false,
Size=UDim2.new(1,-12,0,27),
Position=UDim2.fromOffset(6,34),
BackgroundColor3=C.card,BorderSizePixel=0,
TextColor3=C.white,PlaceholderColor3=C.muted,
TextSize=11,Font=Enum.Font.Gotham,
ZIndex=9
}),7)
local petOptions=rounded(ui("ScrollingFrame",petPicker,{
Size=UDim2.new(1,-12,1,-70),
Position=UDim2.fromOffset(6,65),
BackgroundTransparency=1,BorderSizePixel=0,
ScrollBarThickness=3,
CanvasSize=UDim2.fromOffset(0,0),
ScrollingDirection=Enum.ScrollingDirection.Y,
ZIndex=9
}),6)
local petOptionLayout=ui("UIListLayout",petOptions,{
SortOrder=Enum.SortOrder.LayoutOrder,
Padding=UDim.new(0,3)
})
uiDesign.bindScrollCanvas(petOptions,petOptionLayout,10)
local function rebuildPetNameDropdown()
if not alive or not petPicker.Visible then return end
clearRows(petOptions)
local filter=normalizedPetName(petFilter.Text)
local matches,exact=0,false
for _,name in ipairs(catalogNames())do
local key=normalizedPetName(name)
if key==filter then exact=true end
if filter==""or key:find(filter,1,true)then
matches+=1
if matches>65 then break end
local checked=watchedPetNames[key]~=nil
local b=button(petOptions,(checked and"  [x] "or"  [ ] ")..name,
UDim2.new(1,-5,0,25))
b.TextSize=10
b.TextXAlignment=Enum.TextXAlignment.Left
b.LayoutOrder=matches
b.ZIndex=10
b.BackgroundColor3=checked and C.selected or C.card
b.MouseButton1Click:Connect(function()
if sessionArmed then
tradeStatus("Finish the active trade before changing pets",C.red)
return
end
if watchedPetNames[key]then
watchedPetNames[key]=nil
else
local n=0
for _ in pairs(watchedPetNames)do n+=1 end
if n>=30 then
tradeStatus("Maximum 30 watched pet names",C.red)
return
end
watchedPetNames[key]=name
end
updateWatchList()
rebuildPetNameDropdown()
end)
end
end
if filter~=""and not exact and#filter<=80 then
local custom=button(petOptions,'  + Select exact name: "'..petFilter.Text..'"',
UDim2.new(1,-5,0,25))
custom.TextXAlignment=Enum.TextXAlignment.Left
custom.TextSize=10
custom.LayoutOrder=9999
custom.ZIndex=10
custom.MouseButton1Click:Connect(function()
if sessionArmed then
tradeStatus("Finish the active trade before changing pets",C.red)
return
end
addWatchName(petFilter.Text)
rebuildPetNameDropdown()
end)
end
if matches==0 and filter==""then
local help=label(petOptions,"No pet catalog loaded; search by name",
UDim2.new(1,-5,0,26),nil,10)
help.ZIndex=10
help.TextColor3=C.muted
end
end
on(petFilter:GetPropertyChangedSignal("Text"),rebuildPetNameDropdown)
on(petSelectButton.MouseButton1Click,function()
local show=not petPicker.Visible
hideMenus()
if show then
petFilter.Text=""
petPicker.Visible=true
rebuildPetNameDropdown()
end
end)
local function rebuildWatchMatches()
clearRows(watchMatches)
local filter=normalizedPetName(watchSearch.Text)
local count=0
if filter~=""then
for _,name in ipairs(catalogNames())do
if normalizedPetName(name):find(filter,1,true)then
count+=1
if count>40 then break end
local b=button(watchMatches,"  + "..name,
UDim2.new(1,-7,0,27))
b.TextXAlignment=Enum.TextXAlignment.Left
b.TextSize=10
b.LayoutOrder=count
b.MouseButton1Click:Connect(function()addWatchName(name)end)
end
end
end
if count==0 then
local msg=label(watchMatches,filter==""and
"Type a pet name, then FIND or ADD"or
"No catalog match - use ADD for exact name",
UDim2.new(1,-8,0,26),nil,10)
msg.TextColor3=C.muted
end
end
on(searchWatch.MouseButton1Click,rebuildWatchMatches)
on(watchSearch.FocusLost,rebuildWatchMatches)
on(addWatch.MouseButton1Click,function()
addWatchName(watchSearch.Text)
end)
on(clearWatch.MouseButton1Click,function()
if sessionArmed then
tradeStatus("Cannot change pets during active trade",C.red)
return
end
table.clear(watchedPetNames)
updateWatchList()
end)
updateWatchList()
rebuildWatchMatches()
local function rebuildPetPicker()
for _,child in ipairs(petList:GetChildren())do
if child:IsA("GuiButton")or child:IsA("TextLabel")then child:Destroy()end
end
local pets,data=ownedPets()
if not pets then
tradeStatus("Pet inventory not loaded; press REFRESH",C.red)
return
end
local filter=tradeSearch.Text:lower()
local available={}
for id,record in pairs(pets.Owned)do
if availablePet(id,record,pets,data)then
local name=record.Name
local tier=tostring(record.Tier or"Normal")
local mutation=tostring(record.Mutation or"")
local description=name.." "..tier.." "..mutation
if filter==""or description:lower():find(filter,1,true)then
table.insert(available,{
Id=id,Name=name,Tier=tier,Mutation=mutation
})
end
end
end
table.sort(available,function(a,b)
local aa,bb=a.Name:lower(),b.Name:lower()
return aa==bb and a.Id<b.Id or aa<bb
end)
local limit=math.min(80,#available)
for i=1,limit do
local entry=available[i]
local n=button(petList,"",UDim2.new(1,-7,0,29))
n.LayoutOrder=i
n.TextXAlignment=Enum.TextXAlignment.Left
n.TextSize=10
local function redraw()
local checked=selectedPets[entry.Id]==true
local suffix=entry.Mutation~=""and entry.Mutation~="Normal"
and(" / "..entry.Mutation)or""
n.Text=(checked and"  [x] "or"  [ ] ")..entry.Name
.." ("..entry.Tier..suffix..") #"..entry.Id:sub(-6)
n.BackgroundColor3=checked and C.selected or C.side
end
redraw()
n.MouseButton1Click:Connect(function()
if autoEnabled then
tradeStatus("Turn OFF Auto Trade before editing pets",C.red)
return
end
if not selectedPets[entry.Id]and petCount()>=maxTradePets()then
tradeStatus("Trade pet limit: "..maxTradePets(),C.red)
return
end
selectedPets[entry.Id]=not selectedPets[entry.Id]or nil
redraw()
updateCount()
end)
end
if#available==0 then
local msg=label(petList,"No tradeable pets match your search",UDim2.new(1,-12,0,26),nil,10)
msg.TextColor3=C.muted
end
if#available>80 then
tradeStatus("Showing 80 of "..#available.."; search to narrow")
else
tradeStatus("Select pets, then switch Auto Trade ON")
end
updateCount()
end
on(refreshPetsButton.MouseButton1Click,rebuildPetPicker)
on(tradeSearch.FocusLost,rebuildPetPicker)
on(clearSelected.MouseButton1Click,function()
if autoEnabled then
tradeStatus("Turn OFF Auto Trade before editing pets",C.red)
return
end
table.clear(selectedPets)
rebuildPetPicker()
end)
local function openGamePetsBag()
local ok,menu=pcall(function()
return require(RS.Controllers.UI.MenuController)
end)
if not ok or type(menu)~="table"or type(menu.Open)~="function"then
return false,"Original Inventory menu is unavailable"
end
local worked,err=pcall(function()
menu:Open("Inventory")
end)
if not worked then
return false,"Could not open original bag: "..tostring(err)
end
if type(menu.IsOpen)=="function"then
local good,visible=pcall(function()
return menu:IsOpen("Inventory")
end)
if good and visible==false then
return false,"Inventory was hidden by the game; retry after reveal"
end
end
return true,"Original Pets inventory opened"
end
on(bagButton.MouseButton1Click,function()
hideMenus()
local ok,message=openGamePetsBag()
tradeStatus(message,ok and C.green or C.red)
end)
local targetMenu=rounded(ui("ScrollingFrame",content,{
Size=UDim2.fromOffset(153,130),
BackgroundColor3=C.side,
BorderSizePixel=0,
Visible=false,
ZIndex=30,
ScrollBarThickness=3,
CanvasSize=UDim2.fromOffset(0,0)
}),8)
table.insert(menuFrames,targetMenu)
local function updateTargetMenu()
for _,child in ipairs(targetMenu:GetChildren())do
if child:IsA("GuiButton")then child:Destroy()end
end
local choices={}
for _,person in ipairs(Players:GetPlayers())do
if person~=player then table.insert(choices,person)end
end
table.sort(choices,function(a,b)return a.Name:lower()<b.Name:lower()end)
targetMenu.CanvasSize=UDim2.fromOffset(0,math.max(38,#choices*33+6))
for i,person in ipairs(choices)do
local b=button(targetMenu,person.Name,UDim2.new(1,-8,0,30),
UDim2.fromOffset(4,3+(i-1)*33))
b.TextSize=10
b.TextTruncate=Enum.TextTruncate.AtEnd
b.ZIndex=31
b.MouseButton1Click:Connect(function()
if sessionArmed or incomingActive then
tradeStatus("Wait until current trade finishes",C.red)
return
end
selectedUserId=person.UserId
chooseUser.Text=person.Name
hideMenus()
end)
end
end
on(chooseUser.MouseButton1Click,function()
if sessionArmed or incomingActive then
tradeStatus("Wait until current trade finishes",C.red)
return
end
local show=not targetMenu.Visible
hideMenus()
if not show then return end
updateTargetMenu()
local factor=scale.Scale
local pos=chooseUser.AbsolutePosition-content.AbsolutePosition
local x=pos.X/factor
local y=(pos.Y+chooseUser.AbsoluteSize.Y)/factor
if y+130>content.AbsoluteSize.Y/factor then
y=pos.Y/factor-130
end
targetMenu.Position=UDim2.fromOffset(x,y)
targetMenu.Visible=true
end)
on(Players.PlayerRemoving,function(person)
if selectedUserId==person.UserId then
tradeStatus("Waiting for "..person.Name.." to rejoin; Auto Trade still ON",C.muted)
end
if targetMenu.Visible then updateTargetMenu()end
end)
on(Players.PlayerAdded,function()
if targetMenu.Visible then updateTargetMenu()end
end)
local function controller()
if tradeController then return tradeController end
local scriptFolder=RS:FindFirstChild("Controllers")
local module=scriptFolder and scriptFolder:FindFirstChild("Trading")
module=module and module:FindFirstChild("TradingController")
if not module or not module:IsA("ModuleScript")then return nil end
local ok,value=pcall(require,module)
if ok and type(value)=="table"then tradeController=value end
return tradeController
end
local function debugTrade()
local ctrl=controller()
if not ctrl or type(ctrl.GetDebugState)~="function"then return nil end
local ok,value=pcall(function()return ctrl:GetDebugState()end)
if ok and type(value)=="table"then return value end
return nil
end
local function samePets(a,b)
if type(a)~="table"or type(b)~="table"then return false end
local seen,count,otherCount={},0,0
for _,id in pairs(a)do
local key=tostring(id)
seen[key]=(seen[key]or 0)+1
count+=1
end
for _,id in pairs(b)do
local key=tostring(id)
if not seen[key]or seen[key]<=0 then return false end
seen[key]-=1
otherCount+=1
end
return count==otherCount
end
local desiredIds=nil
local targetBusyUntil=-math.huge
local busyRetries=0
local function stopTrade(msg,isError)
lastTradeClosedAt=os.clock()
sessionFinished=true
sessionArmed=false
sessionSucceeded=isError~=true and msg=="Trade completed automatically"
if itemTrade.enabled and isError and sentOffer then itemTrade.blocked=true end
if itemTrade.enabled and isError then consoleWarn("[AGONY ITEM TRADE]",tostring(msg))end
if msg then
tradeStatus(msg..(autoEnabled and"; watching next pet"or""),
isError and C.red or C.green)
end
end
function itemTrade.matches(data)
if type(data)~="table"or type(data.Refs)~="table"or tonumber(data.Tokens or 0)~=0 then return false end
if data.PetIds~=nil and(type(data.PetIds)~="table"or next(data.PetIds)~=nil)then return false end
local count=0
for _,ref in pairs(data.Refs)do
if type(ref)~="table"or ref.TypeName~="Item"or ref.Key~=itemTrade.id or tonumber(ref.Amount)~=itemTrade.desired then return false end
count+=1
end
return count==1 and itemTrade.desired>0
end
local function ownServerOfferMatches(data)
if itemTrade.enabled then return itemTrade.matches(data)end
if type(data)~="table"or not samePets(data.PetIds or{},desiredIds or{})then
return false
end
if tonumber(data.Tokens or 0)~=0 then return false end
if data.Refs~=nil then
if type(data.Refs)~="table"then return false end
local offered={}
for _,ref in pairs(data.Refs)do
if type(ref)~="table"or ref.TypeName~="Pet"
or tonumber(ref.Amount)~=1 or type(ref.Uid)~="string"then
return false
end
table.insert(offered,ref.Uid)
end
if not samePets(offered,desiredIds or{})then return false end
end
return true
end
local function currentOfferSafe(snapshot)
if type(snapshot)~="table"or tonumber(snapshot.PartnerUserId)==nil then
return false,"Waiting for trade state"
end
if tonumber(snapshot.PartnerUserId)~=currentTarget then
return false,"Trade partner changed"
end
if snapshot.OfferPending==true then
return false,"Offer still updating"
end
if tonumber(snapshot.Tokens or 0)~=0 then
return false,"Unexpected trade currency"
end
if not receivedOffer then
return false,"Waiting for server-confirmed offer"
end
if itemTrade.enabled then
local amount=itemTrade.count()
if amount==nil then return false,"Inventory not available"end
if amount<itemTrade.desired then return false,"Selected item no longer available"end
return itemTrade.desired>0 and not itemTrade.blocked,"Item offer not verified"
end
local ctrl=controller()
if ctrl and type(ctrl.GetOfferedPets)=="function"then
local ok,selection=pcall(function()return ctrl:GetOfferedPets()end)
if ok and type(selection)=="table"and next(selection)~=nil then
local offered={}
for id,selected in pairs(selection)do
if selected==true then table.insert(offered,id)end
end
if#offered>0 and not samePets(offered,desiredIds or{})then
return false,"Client trade offer differs from verified server offer"
end
end
end
local pets,data=ownedPets()
if not pets then return false,"Inventory not available"end
for _,id in ipairs(desiredIds or{})do
if not availablePet(id,pets.Owned[id],pets,data)then
return false,"Selected pet no longer available"
end
end
return true
end
local function resetIncoming(message)
if incomingActive or incomingPending~=nil then
lastTradeClosedAt=os.clock()
end
incomingActive=false
incomingPending=nil
incomingTradePaused=false
incomingPartner=nil
incomingGiftSeen=false
incomingLockSent=false
incomingConfirmSent=false
incomingReadyAfter=0
incomingBlocked=false
incomingStartedAt=0
incomingLastOfferAt=0
autoAcceptGeneration+=1
if message and alive then tradeStatus(message,C.muted)end
end
local function ownIncomingOfferIsEmpty(snapshot)
if type(snapshot)~="table"then return false end
if tonumber(snapshot.SelectedOfferCount)~=0
or tonumber(snapshot.Tokens)~=0
or snapshot.YourEmpty~=true then return false end
local ok,goods=pcall(function()
return require(RS.Controllers.Trading.TradeGoodsView)
end)
if ok and type(goods)=="table"and type(goods.HasMine)=="function"then
local got,hasGoods=pcall(goods.HasMine)
if not got or hasGoods then return false end
end
return true
end
local function otherHasGift(snapshot)
if type(snapshot)~="table"then return false end
if(tonumber(snapshot.OtherOfferCount)or 0)>0
or(tonumber(snapshot.OtherTokens)or 0)>0 then return true end
local ok,goods=pcall(function()
return require(RS.Controllers.Trading.TradeGoodsView)
end)
if ok and type(goods)=="table"and type(goods.Theirs)=="function"then
local good,refs=pcall(goods.Theirs)
if good and type(refs)=="table"and next(refs)~=nil then
return true
end
end
return false
end
local function runIncomingGift(generation)
while alive and autoAcceptEnabled and incomingActive
and autoAcceptGeneration==generation do
local snapshot=debugTrade()
local now=os.clock()
if not Players:GetPlayerByUserId(incomingPartner)then
resetIncoming("Sender left; awaiting another incoming trade")
return
end
if type(snapshot)=="table"and snapshot.PartnerUserId~=nil
and tonumber(snapshot.PartnerUserId)~=incomingPartner then
resetIncoming("Incoming partner changed; no auto-confirm")
return
end
if now-incomingStartedAt>145 then
resetIncoming("Incoming trade timed out; awaiting next request")
return
end
if snapshot and tonumber(snapshot.PartnerUserId)==incomingPartner
and snapshot.TradingEnabled==true and snapshot.View~=nil then
if not ownIncomingOfferIsEmpty(snapshot)then
incomingBlocked=true
tradeStatus("AUTO ACCEPT BLOCKED: own offer is not empty",C.red)
elseif incomingBlocked then
tradeStatus("Own offer changed: auto-accept blocked",C.red)
elseif incomingGiftSeen and otherHasGift(snapshot)then
if not incomingLockSent and snapshot.View=="Build"
and now>=incomingReadyAfter then
local event=tradeRemote("TradeRequested")
local sent=event and pcall(function()
event:FireServer({Action="Lock",Locked=true})
end)
if sent then
incomingLockSent=true
tradeStatus("Gift detected; Auto Ready sent",C.green)
end
end
if incomingLockSent and not incomingConfirmSent
and snapshot.View=="Review"
and snapshot.LocalLocked==true
and otherHasGift(snapshot)
and ownIncomingOfferIsEmpty(snapshot)then
local event=tradeRemote("TradeRequested")
local sent=event and pcall(function()
event:FireServer({Action="Confirm"})
end)
if sent then
incomingConfirmSent=true
tradeStatus("Incoming gift confirmed automatically",C.green)
end
end
end
end
task.wait(0.2)
end
end
local function startIncomingRequest(from)
if not autoAcceptEnabled or not alive or sessionArmed
or incomingPending~=nil or incomingActive then return end
if not Players:GetPlayerByUserId(from)then return end
local snap=debugTrade()
if type(snap)=="table"and snap.PartnerUserId~=nil then return end
incomingPending=from
incomingTradePaused=true
if settingsUI.nativeAutoStop then
pcall(settingsUI.nativeAutoStop,true)
end
tradeStatus("Incoming trade: hatch paused until trade finishes",C.green)
autoAcceptGeneration+=1
local generation=autoAcceptGeneration
task.spawn(function()
local accepted=false
local deadline=os.clock()+1.5
while alive and autoAcceptEnabled and incomingPending==from
and generation==autoAcceptGeneration and os.clock()<deadline do
local current=debugTrade()
if current and tonumber(current.RequestUserId)==from then
local ctrl=controller()
if ctrl and type(ctrl.RequestTrade)=="function"then
local ok,result=pcall(function()return ctrl:RequestTrade(from)end)
if ok and result=="Accepted"then
accepted=true
break
end
end
end
task.wait(0.12)
end
if not accepted and alive and autoAcceptEnabled
and incomingPending==from and generation==autoAcceptGeneration then
local event=tradeRemote("TradeRequested")
accepted=event~=nil and pcall(function()
event:FireServer({Action="Respond",Accepted=true})
end)
end
if accepted then
tradeStatus("Incoming request accepted; waiting for their offer",C.green)
task.delay(25,function()
if alive and incomingPending==from
and autoAcceptGeneration==generation then
resetIncoming("Incoming request expired; listening again")
end
end)
elseif incomingPending==from then
resetIncoming("Could not accept incoming request")
end
end)
end
local function handleIncomingTradeUpdate(data)
if not autoAcceptEnabled or type(data)~="table"then return end
local kind=data.Type
if kind=="Request"then
local from=tonumber(data.FromUserId)
if from and from~=player.UserId then startIncomingRequest(from)end
elseif kind=="Started"then
if not sessionArmed and not incomingActive then
local a,b=tonumber(data.A),tonumber(data.B)
local partner=a==player.UserId and b or(b==player.UserId and a or nil)
if partner and(incomingPending==nil or partner==incomingPending)then
incomingPartner=partner
incomingPending=nil
incomingActive=true
incomingTradePaused=true
incomingStartedAt=os.clock()
incomingGiftSeen,incomingBlocked=false,false
incomingLockSent,incomingConfirmSent=false,false
incomingReadyAfter=os.clock()+1.5
autoAcceptGeneration+=1
local generation=autoAcceptGeneration
task.spawn(runIncomingGift,generation)
tradeStatus("Incoming trade open; waiting for their gift",C.green)
end
end
elseif kind=="Offer"or kind=="OfferRejected"then
if incomingActive then
if incomingConfirmSent then
incomingBlocked=true
end
incomingLockSent=false
incomingConfirmSent=false
incomingLastOfferAt=os.clock()
incomingReadyAfter=incomingLastOfferAt+math.max(1.5,tonumber(data.Cooldown)or 0)
if tonumber(data.UserId)==incomingPartner then
local refs=data.Refs
local ids=data.PetIds or data.Pets
incomingGiftSeen=(type(refs)=="table"and next(refs)~=nil)
or(type(ids)=="table"and next(ids)~=nil)
or(tonumber(data.Tokens)or 0)>0
tradeStatus(incomingGiftSeen and"Gift offer detected; awaiting Ready"
or"Other player's offer is empty",C.muted)
elseif tonumber(data.UserId)==player.UserId then
if(type(data.Refs)=="table"and next(data.Refs)~=nil)
or(type(data.PetIds)=="table"and next(data.PetIds)~=nil)
or(tonumber(data.Tokens)or 0)~=0 then
incomingBlocked=true
end
end
end
elseif kind=="Completed"or kind=="Cancelled"or kind=="Pending"
or kind=="FailedValidation"or kind=="RequestExpired"
or kind=="Denied"then
if incomingActive or incomingPending~=nil then
resetIncoming("Incoming trade "..tostring(kind):lower().."; still listening")
end
end
end
local function receiveTradeUpdate(data)
if type(data)~="table"then return end
local kind=data.Type
if autoEnabled and selectedUserId and not sessionArmed and not incomingActive
and type(freshOfferIds)=="function"then
if kind=="Request"and tonumber(data.FromUserId)==selectedUserId then
if incomingPending==selectedUserId then
resetIncoming()
end
local good,ids=pcall(freshOfferIds,true)
if good and type(ids)=="table"and#ids>0 then
if os.clock()-lastCollectorResponseAt>=2 then
local remote=tradeRemote("TradeRequested")
local accepted=remote and pcall(function()
remote:FireServer({Action="Respond",Accepted=true})
end)
if accepted then
lastCollectorResponseAt=os.clock()
collectorResponsePendingUntil=os.clock()+3
tradeStatus("Collector requested trade: accepting to send "..rarityKey.." pets",C.green)
return
end
else
return
end
end
elseif kind=="Started"then
local a,b=tonumber(data.A),tonumber(data.B)
local partner=a==player.UserId and b
or(b==player.UserId and a or nil)
if partner==selectedUserId then
local good,ids=pcall(freshOfferIds,true)
if good and type(ids)=="table"and#ids>0 then
if incomingPending==selectedUserId then
resetIncoming()
end
tradeStatus("Collector trade opened; preparing "..rarityKey.." offer",C.green)
return
end
end
end
end
if autoAcceptEnabled then
local ok,err=pcall(handleIncomingTradeUpdate,data)
if not ok then warn("[AGONY AUTO ACCEPT]",err)end
end
if not autoEnabled or not sessionArmed or sessionFinished then return end
if kind=="Started"then
local a,b=tonumber(data.A),tonumber(data.B)
if(a==player.UserId and b==currentTarget)
or(b==player.UserId and a==currentTarget)then
sessionActive=true
lastRevision,lockSent,localLocked=0,false,false
reviewStarted,confirmSent=false,false
tradeStatus("Trade opened; offering selected pets",C.green)
else
stopTrade("Unexpected trade partner; Auto Trade stopped",true)
end
elseif kind=="OfferRejected"then
if sessionActive and tonumber(data.UserId)==player.UserId then
if itemTrade.enabled then
itemTrade.blocked=true
consoleWarn("[AGONY ITEM TRADE]","Key offer rejected; amount:",itemTrade.desired,"Reason:",tostring(data.Reason or data.Error or data.Message or "Unknown"),"Item offer rejected using Key format")
end
stopTrade(itemTrade.enabled and"Item offer rejected by game server"or"Pet offer rejected by game server",true)
end
elseif kind=="Offer"then
if not sessionActive then return end
if confirmSent then
stopTrade("Trade offer changed after confirm",true)
return
end
if lockSent then
lockSent,localLocked,reviewStarted=false,false,false
tradeStatus("Offer changed; checking before re-lock",C.muted)
end
local waitTime=tonumber(data.Cooldown)
local cfgOk,cfg=pcall(function()return require(RS.Shared.Trading.TradeTokens)end)
if cfgOk and type(cfg)=="table"then
waitTime=math.max(waitTime or tonumber(cfg.ReadyWait)or 1.5,
tonumber(cfg.OwnReadyWait)or 1.5)
end
readyAfter=math.max(readyAfter,os.clock()+(waitTime or 1.5))
if tonumber(data.UserId)==player.UserId then
if not ownServerOfferMatches(data)then
if itemTrade.enabled then itemTrade.blocked=true end
stopTrade("Server offer differs from selected goods; stopped",true)
return
end
lastRevision=tonumber(data.Revision)or lastRevision
receivedOffer=true
tradeStatus(itemTrade.enabled and "Exact key offer verified; awaiting Ready"or"Exact pet offer verified; awaiting Ready",C.green)
end
elseif kind=="Lock"then
if sessionActive and tonumber(data.UserId)==player.UserId then
localLocked=data.Locked==true
if localLocked then
tradeStatus("Ready confirmed; awaiting review",C.green)
elseif lockSent and not reviewStarted then
stopTrade("Server removed Ready; Auto Trade stopped",true)
end
end
elseif kind=="Review"then
if sessionActive and lockSent and receivedOffer then
reviewStarted=true
tradeStatus("Review started; checking offer before auto confirm",C.green)
end
elseif kind=="Confirm"then
if sessionActive and tonumber(data.UserId)==player.UserId then
confirmSent=true
tradeStatus("Auto Confirm accepted; awaiting other player",C.green)
end
elseif kind=="Countdown"or kind=="Processing"or kind=="Securing"then
if sessionActive then
tradeStatus("Trade "..tostring(kind):lower().."; awaiting completion",C.green)
end
elseif kind=="FailedValidation"then
local reason=tostring(data.Reason or"Unknown")
if reason=="ProfileCapacityLow"or reason=="ProfileTooLarge"then
targetBusyUntil=math.max(targetBusyUntil,os.clock()+12)
stopTrade("Recipient inventory needs space (will retry): "..reason,true)
else
stopTrade("Trade validation failed (will retry): "..reason,true)
end
elseif kind=="Cancelled"or kind=="RequestExpired"
or kind=="Denied"then
stopTrade("Trade ended: "..tostring(kind).."; will retry remaining "..rarityKey.." pets",true)
elseif kind=="Completed"then
stopTrade("Trade completed automatically",false)
elseif kind=="Pending"then
stopTrade("Trade pending; check Trade History before retrying",true)
end
end
local function ensureTradeUpdates()
local event=tradeRemote("TradeUpdate")
if not event then return false end
if tradeUpdateEvent==event and tradeUpdateConnection then return true end
if tradeUpdateConnection then
pcall(function()tradeUpdateConnection:Disconnect()end)
end
tradeUpdateEvent=event
local ok,connection=pcall(function()
return event.OnClientEvent:Connect(receiveTradeUpdate)
end)
if not ok then return false end
tradeUpdateConnection=connection
table.insert(conns,connection)
return true
end
local autoAcceptToggle=toggle(acceptRow,function(enabled)
autoAcceptEnabled=enabled
if enabled then
if not ensureTradeUpdates()then
autoAcceptEnabled=false
error("TradingService.TradeUpdate not available")
end
tradeStatus("Auto Accept ON: incoming gifts only, own offer stays empty",C.green)
else
resetIncoming("Auto Accept OFF")
end
end)
local unlockAttempts={}
local function petActionRemote()
local event=getRemote({"RemoteServices","PetService","RE","PetActionRequested"})
if event and(event:IsA("RemoteEvent")or event:IsA("UnreliableRemoteEvent"))then
return event
end
return nil
end
local secretCatalog=nil
local secretCatalogByName=nil
local function classifyRarity(value)
if type(value)~="string"then return nil end
local normalized=value:lower():match("^%s*(.-)%s*$")or""
if normalized=="mythical"then return"Mythic"end
for _,key in ipairs(rarityOrder)do
local target=key:lower()
if normalized:sub(1,#target)==target then
local boundary=normalized:sub(#target+1,#target+1)
if boundary==""or boundary==" "or boundary=="-"
or boundary=="_"or boundary==":"or boundary=="("then return key end
end
end
return nil
end
local variantPrefixes={"Shiny ","Golden ","Rainbow ","Prismatic ","Normal ","Gold "}
local function basePetName(value)
if type(value)~="string"then return nil end
local name=value:match("^%s*(.-)%s*$")
if not name or name==""then return nil end
for _=1,3 do
local original=name
for _,prefix in ipairs(variantPrefixes)do
if name:sub(1,#prefix):lower()==prefix:lower()then
name=name:sub(#prefix+1)
break
end
end
if original==name then break end
end
return name
end
local function loadSecretCatalog()
if secretCatalogByName then return secretCatalogByName end
if not secretCatalog then
local ok,catalog=pcall(function()
return require(RS.Shared.Pets.OriginalPetCatalog)
end)
if not ok or type(catalog)~="table"then return nil end
secretCatalog=catalog
end
local index={}
for key,entry in pairs(secretCatalog)do
if type(entry)=="table"then
if type(key)=="string"then index[key:lower()]=entry end
for _,field in ipairs({"Name","PetName","BaseName"})do
local name=entry[field]
if type(name)=="string"then index[name:lower()]=entry end
end
end
end
secretCatalogByName=index
return index
end
local function recordRarity(record)
if type(record)~="table"or type(record.Name)~="string"then return nil end
local direct=classifyRarity(record.BaseRarity)or classifyRarity(record.Rarity)or classifyRarity(record.PetRarity)
if direct then return direct end
local index=loadSecretCatalog()
if not index then return nil end
for _,field in ipairs({"Name","BaseName","OriginalName","PetName"})do
local raw=record[field]
local base=basePetName(raw)
if base then
local entry=index[base:lower()]or index[raw:lower()]
if entry then
local key=classifyRarity(entry.Rarity)or classifyRarity(entry.BaseRarity)or classifyRarity(entry.PetRarity)
if key then return key end
end
end
end
return nil
end
local function selectedRecord(id,record)
if type(id)~="string"then return false end
local key=recordRarity(record)
return key~=nil and pickedRarities[key]==true and readyRarities[key]==true
end
local function tryAutoUnlock(id,record)
if not selectedRecord(id,record)or record.Locked~=true then return false end
if petFrozen(record)then return false end
local now=os.clock()
if now-(unlockAttempts[id]or-math.huge)<30 then return false end
local event=petActionRemote()
if not event then
tradeStatus("Waiting for PetService PetActionRequested remote",C.red)
return false
end
unlockAttempts[id]=now
local sent,err=pcall(function()
event:FireServer({Action="ToggleLock",PetId=id})
end)
tradeStatus(sent and("Auto Unlock requested: "..record.Name.." (verifying)")
or("Auto Unlock failed: "..tostring(err)),sent and C.muted or C.red)
return sent
end
freshOfferIds=function(ignoreRetryCooldown)
if itemTrade.enabled then
preparingTradePets=false
if itemTrade.blocked then return{},"Item trade paused; verify Trade History and re-enable"end
local amount=itemTrade.count()
if amount==nil then return nil,"Waiting for item inventory"end
if itemTrade.waitUntil>0 then
if amount<=itemTrade.before-itemTrade.desired then itemTrade.waitUntil=0;itemTrade.desired=0
elseif os.clock()>=itemTrade.waitUntil then itemTrade.blocked=true;return{},"Item inventory not synchronized; check Trade History"
else return{},"Waiting for confirmed item inventory change"end
end
if amount<1 then return{},"Waiting for Pirate Vault Key"end
return {itemTrade.id},tostring(itemTrade.quantity(amount,itemTrade.amount)).."x Pirate Vault Key ready"
end
local pets,data=ownedPets()
if not pets then
preparingTradePets=false
return nil,"Inventory not loaded"
end
if type(pets.Equipped)~="table"then
preparingTradePets=false
return nil,"Waiting for equipped pet list"
end
local eligibleCounts={Mythic=0,Godly=0,Secret=0}
local ownedCounts={Mythic=0,Godly=0,Secret=0}
for id,record in pairs(pets.Owned)do
local key=recordRarity(record)
if type(id)=="string"and key and pickedRarities[key]then
ownedCounts[key]+=1
local equipped=type(pets.Equipped)=="table"and table.find(pets.Equipped,id)~=nil
if not equipped and not petFrozen(record)then eligibleCounts[key]+=1 end
end
end
for _,map in ipairs({attemptedIds,unlockAttempts})do
for id in pairs(map)do
if pets.Owned[id]==nil then map[id]=nil end
end
end
readyRarities={}
for _,key in ipairs(rarityOrder)do
if pickedRarities[key]and eligibleCounts[key]>=thresholds[key]then
readyRarities[key]=true
end
end
if not next(readyRarities)then
preparingTradePets=false
return{},"Waiting for selected rarity thresholds"
end
preparingTradePets=true
local candidates={}
local now=os.clock()
local pendingEquipped,pendingLocked,pendingFrozen=false,false,false
local availableCount,matchingCount=0,0
for id,record in pairs(pets.Owned)do
if selectedRecord(id,record)then
matchingCount+=1
if availablePet(id,record,pets,data)then
availableCount+=1
if ignoreRetryCooldown or attemptedIds[id]==nil or attemptedIds[id]<=now then
table.insert(candidates,id)
end
elseif type(pets.Equipped)=="table"and table.find(pets.Equipped,id)then
pendingEquipped=true
elseif petFrozen(record)then
pendingFrozen=true
elseif record.Locked==true then
pendingLocked=true
tryAutoUnlock(id,record)
end
end
end
if#candidates==0 then
if not pendingLocked and availableCount==0 then
preparingTradePets=false
end
if pendingFrozen then
return{},"Matching pet frozen/reserved - cannot trade until released"
elseif pendingLocked then
return{},"Auto Unlock requested; waiting for unlocked replica state"
elseif pendingEquipped then
return{},"Equipped pets are protected; waiting for unequipped pets"
end
return{},"Waiting for "..rarityKey.." pets / inventory sync"
end
table.sort(candidates)
local limit=maxTradePets()
for _,key in ipairs(rarityOrder)do
if readyRarities[key]then
local batch={}
for _,id in ipairs(candidates)do
if recordRarity(pets.Owned[id])==key then table.insert(batch,id)end
end
local required=key=="Secret"and math.min(#batch,limit)or thresholds[key]
if required>limit then
preparingTradePets=false
return{},"Threshold exceeds native trade limit: "..limit
end
if required>0 and#batch>=required then
while#batch>required do table.remove(batch)end
return batch,"Ready: "..#batch.." "..key
end
end
end
preparingTradePets=false
return{},"Waiting for exact eligible quantity"
end
local function sendRequestTo(uid)
local ctrl=controller()
if ctrl and type(ctrl.RequestTrade)=="function"then
local ok,outcome=pcall(function()return ctrl:RequestTrade(uid)end)
if ok and outcome=="Sent"then return true,"REQUEST SENT"end
if ok and outcome=="Accepted"then return true,"REQUEST ACCEPTED"end
if ok and outcome=="Waiting"then return false,"Trade request blocked by game"end
end
local event=tradeRemote("TradeRequested")
if not event then return false,"TradingService remote missing"end
local ok=pcall(function()
event:FireServer({Action="Request",TargetUserId=uid})
end)
return ok,ok and"REQUEST SENT"or"REQUEST FAILED"
end
local function sendSelectedOffer(ids,revision)
local refs={}
if itemTrade.enabled then
if #ids~=1 or ids[1]~=itemTrade.id or itemTrade.desired<1 then return false end
refs[1]={TypeName="Item",Key=itemTrade.id,Amount=itemTrade.desired}
else
for _,id in ipairs(ids)do
table.insert(refs,{TypeName="Pet",Uid=id,Amount=1})
end
end
local event=tradeRemote("TradeRequested")
if not event then return false end
return pcall(function()
event:FireServer({Action="Offer",Refs=refs,Revision=revision or 0})
end)
end
local function runAutoTrade(generation,joinExisting)
local function active()
return alive and autoEnabled and tradeGeneration==generation
end
if not ensureTradeUpdates()then
stopTrade("TradeUpdate remote not available",true)
return
end
local ok,reason
if joinExisting then
local snapshot=debugTrade()
if type(snapshot)~="table"or tonumber(snapshot.PartnerUserId)~=currentTarget
or snapshot.TradingEnabled~=true or snapshot.View~="Build"then
stopTrade("Existing collector trade is not ready; retrying",true)
return
end
ok,reason=true,"JOINED COLLECTOR TRADE"
sessionActive=true
else
ok,reason=sendRequestTo(currentTarget)
end
requestSentAt=os.clock()
if not ok then
if reason=="Trade request blocked by game"then
busyRetries=math.min(busyRetries+1,5)
targetBusyUntil=os.clock()+math.min(15,3+busyRetries*2)
for _,id in ipairs(desiredIds or{})do
attemptedIds[id]=targetBusyUntil
end
stopTrade("Recipient busy; retrying after a short wait",true)
else
stopTrade(reason,true)
end
return
end
busyRetries=0
targetBusyUntil=-math.huge
tradeStatus(reason.."; awaiting player",C.muted)
while active()and not sessionFinished do
if not Players:GetPlayerByUserId(currentTarget)then
stopTrade("Target left server",true)
return
end
local snapshot=debugTrade()
if type(snapshot)=="table"then
local partner=tonumber(snapshot.PartnerUserId)
if partner==currentTarget and snapshot.TradingEnabled==true then
sessionActive=true
elseif partner and partner~=currentTarget then
stopTrade("Another player is in the trade; stopped",true)
return
end
end
if sessionActive and not sentOffer and(not itemTrade.enabled or(type(snapshot)=="table"and tonumber(snapshot.PartnerUserId)==currentTarget and snapshot.View=="Build"and snapshot.TradingEnabled==true and snapshot.SelectedOfferCount~=nil and snapshot.YourEmpty~=nil and snapshot.Tokens~=nil))then
local ids=desiredIds or{}
local valid=false
if itemTrade.enabled then
local count=itemTrade.count()
valid=count~=nil and count>=itemTrade.desired and itemTrade.desired>0 and #ids==1 and ids[1]==itemTrade.id
if not ownIncomingOfferIsEmpty(snapshot)then stopTrade("Existing offer not empty; item trade stopped",true);itemTrade.blocked=true;return end
else
local pets,data=ownedPets()
valid=pets~=nil and#ids>0
if valid then
for _,id in ipairs(ids)do
if not availablePet(id,pets.Owned[id],pets,data)then
valid=false
break
end
end
end
end
if not valid then
stopTrade("Selected pets no longer available",true)
return
end
if sendSelectedOffer(ids,1)then
sentOffer=true
tradeStatus(itemTrade.enabled and "Key offer sent; awaiting server verification"or"Pet offer sent; awaiting server verification",C.muted)
else
if itemTrade.enabled then itemTrade.blocked=true end
stopTrade("Could not send offer",true)
return
end
end
if sentOffer and receivedOffer and not lockSent
and os.clock()>=readyAfter then
local safe,err=currentOfferSafe(snapshot)
if not safe then
if err~="Offer still updating"and err~="Cannot verify offered pet IDs"
and err~="Inventory not available"and err~="Waiting for trade state"then
stopTrade(err,true)
return
end
else
local event=tradeRemote("TradeRequested")
if not event then
stopTrade("Trade request remote disappeared",true)
return
end
local fired=pcall(function()
event:FireServer({Action="Lock",Locked=true})
end)
if not fired then
stopTrade("Could not send Ready",true)
return
end
lockSent,lockSentAt=true,os.clock()
tradeStatus("Ready sent; waiting for server review",C.green)
end
end
if reviewStarted and lockSent and receivedOffer and not confirmSent then
if type(snapshot)=="table"and snapshot.View=="Review"
and not snapshot.Processing then
local safe,err=currentOfferSafe(snapshot)
if not safe then
if err~="Offer still updating"then
stopTrade("Auto Confirm blocked: "..tostring(err),true)
return
end
else
local event=tradeRemote("TradeRequested")
if not event then
stopTrade("Trade remote missing at review",true)
return
end
local fired=pcall(function()
event:FireServer({Action="Confirm"})
end)
if not fired then
stopTrade("Could not send final Confirm",true)
return
end
confirmSent=true
confirmSentAt=os.clock()
tradeStatus("Final Confirm sent automatically",C.green)
end
end
end
local elapsed=os.clock()-requestSentAt
if itemTrade.enabled and sessionActive and not sentOffer and elapsed>30 then
itemTrade.blocked=true
stopTrade("Item trade state not ready; stopped safely",true)
return
end
if not sessionActive and elapsed>18 then
stopTrade("Recipient has not accepted yet; retrying soon",true)
return
end
if sentOffer and not receivedOffer and elapsed>75 then
stopTrade("No valid offer confirmation from server",true)
return
end
if receivedOffer and not lockSent and elapsed>90 then
stopTrade("Ready could not be verified; stopped safely",true)
return
end
if lockSent and not reviewStarted and os.clock()-lockSentAt>50 then
stopTrade("Server review not started; check other player's Ready",true)
return
end
if confirmSent and confirmSentAt>0
and os.clock()-confirmSentAt>80 then
stopTrade("Trade status unknown; check Trade History before retrying",true)
return
end
task.wait(0.15)
end
end
local function resetTradeSession()
sessionActive,sentOffer,receivedOffer=false,false,false
lastRevision,readyAfter=0,0
lockSent,lockSentAt,localLocked=false,0,false
reviewStarted,confirmSent,confirmSentAt=false,false,0
requestSentAt=0
sessionFinished,sessionSucceeded,sessionArmed=false,false,true
end
local function continuousTradeWatch(generation)
local function active()
return alive and autoEnabled and tradeGeneration==generation
end
local lastMessage=""
while active()do
local nextMessage=nil
if itemTrade.enabled and itemTrade.blocked then
consoleWarn("[AGONY ITEM TRADE]","Stopped: rejected, uncertain offer, or inventory mismatch. Check Trade History before re-enabling.")
itemTrade.toggle(false)
tradeState.Visible=true
tradeStatus("Item trade stopped; check Trade History / console before re-enabling",C.red)
return
end
if not sessionArmed then preparingTradePets=false end
if incomingActive or incomingPending~=nil then
nextMessage="Auto Accept is handling incoming trade"
elseif os.clock()<targetBusyUntil then
nextMessage="Recipient busy; waiting to retry (Auto Trade stays ON)"
elseif os.clock()-lastTradeClosedAt<2 then
nextMessage="Waiting for previous trade session to close"
elseif not selectedUserId or selectedUserId==player.UserId then
nextMessage="Choose a trade target; Auto Trade remains ON"
elseif not Players:GetPlayerByUserId(selectedUserId)then
nextMessage="Waiting for selected player to join this server"
elseif not tradeRemote("TradeRequested")or not ensureTradeUpdates()then
nextMessage="Waiting for TradingService remotes"
else
local snapshot=debugTrade()
local partner=snapshot and tonumber(snapshot.PartnerUserId)
local joinExisting=partner==selectedUserId
and snapshot.TradingEnabled==true and snapshot.View=="Build"
local ids,reason=freshOfferIds(joinExisting)
if not ids then
nextMessage=reason
elseif#ids==0 then
nextMessage=reason or"Waiting for matching pet in inventory"
elseif not joinExisting and os.clock()<collectorResponsePendingUntil then
nextMessage="Accepted collector request; waiting for trade to open"
elseif partner~=nil and not joinExisting then
nextMessage="Current trade not ready; waiting for it to close"
else
currentTarget=selectedUserId
desiredIds=ids
if itemTrade.enabled then
itemTrade.before=itemTrade.count()or 0
itemTrade.desired=itemTrade.quantity(itemTrade.before,itemTrade.amount)
end
local offeredRarities={}
local owned=ownedPets()
if owned then
for _,id in ipairs(ids)do
local key=recordRarity(owned.Owned[id])
if key then offeredRarities[key]=true end
end
end
resetTradeSession()
tradePaused=true
if settingsUI.nativeAutoStop then
pcall(settingsUI.nativeAutoStop,true)
end
local now=os.clock()
for _,id in ipairs(ids)do attemptedIds[id]=now+5 end
tradeStatus(itemTrade.enabled and("Offering up to "..itemTrade.desired.."x Pirate Vault Key; hatch paused")or("Detected "..#ids.." "..rarityKey.."; trading, hatch paused"),C.green)
local jobOk,jobErr=pcall(runAutoTrade,generation,joinExisting)
tradePaused=false
if not jobOk then
warn("[AGONY TRADE] Session error:",jobErr)
stopTrade("Trade error; retrying shortly",true)
end
sessionArmed=false
if not active()then return end
if sessionSucceeded then
if itemTrade.enabled then itemTrade.waitUntil=os.clock()+20 end
for key in pairs(offeredRarities)do draining[key]=nil end
local nowFinished=os.clock()
for _,id in ipairs(ids)do
attemptedIds[id]=nowFinished+5
end
tradeStatus("Trade completed; rechecking remaining pets",C.green)
else
tradeStatus("Trade ended; pets still owned will be retried",C.muted)
end
desiredIds=nil
local pauseUntil=os.clock()+1.5
while active()and os.clock()<pauseUntil do
task.wait(0.25)
end
end
end
if nextMessage and nextMessage~=lastMessage then
tradeStatus(nextMessage,C.muted)
lastMessage=nextMessage
end
task.wait(0.35)
end
end
autoToggle=toggle(autoTradeRow,function(enabled)
if enabled and itemTrade.enabled then
if sessionArmed or incomingActive or incomingPending~=nil then error("Finish current trade before changing mode")end
itemTrade.toggle(false)
end
if not enabled then
if itemTrade.enabled then return end
autoEnabled=false
draining={};readyRarities={}
preparingTradePets=false
tradePaused=false
tradeGeneration+=1
sessionArmed=false
sessionFinished=true
return
end
autoEnabled=true
tradeGeneration+=1
local generation=tradeGeneration
tradeStatus("Auto Trade ON: "..rarityKey.." pets",C.green)
task.spawn(continuousTradeWatch,generation)
end)
itemTrade.toggle=toggle(itemTrade.row,function(enabled)
if not enabled then
if not itemTrade.enabled then return end
itemTrade.enabled=false
itemTrade.blocked=false
itemTrade.waitUntil=0
autoEnabled=false
preparingTradePets=false
tradePaused=false
tradeGeneration+=1
sessionArmed=false
sessionFinished=true
tradeState.Visible=false
return
end
if sessionArmed or incomingActive or incomingPending~=nil then error("Finish current trade before changing mode")end
if autoEnabled then autoToggle(false)end
itemTrade.enabled=true
itemTrade.blocked=false
itemTrade.waitUntil=0
itemTrade.desired=0
autoEnabled=true
tradeGeneration+=1
tradeState.Visible=true
tradeStatus("Auto Trade Item: "..itemTrade.names[itemTrade.id],C.green)
task.spawn(continuousTradeWatch,tradeGeneration)
end)
settingsUI.getTradeConfig=function()
return{
TargetUserId=selectedUserId,
TargetUsername=chooseUser.Text,
Rarity=rarityKey,
Thresholds={Mythic=thresholds.Mythic,Godly=thresholds.Godly},
AutoTrade=autoEnabled and not itemTrade.enabled,
AutoTradeItem=autoEnabled and itemTrade.enabled,
ItemTradeAmount=itemTrade.amount,
ItemTradeId=itemTrade.id,
AutoAcceptTrade=autoAcceptEnabled
}
end
settingsUI.applyTradeConfig=function(data)
if type(data)~="table"then return end
if sessionArmed or incomingActive then
tradeStatus("Current trade active; apply config after it ends",C.red)
return
end
itemTrade.toggle(false)
autoToggle(false)
autoAcceptToggle(false)
itemTrade.setItem(type(data.ItemTradeId)=="string"and itemTrade.names[data.ItemTradeId]and data.ItemTradeId or"PirateVaultKey")
if not itemTrade.setAmount(data.ItemTradeAmount)then itemTrade.setAmount(1)end
setTradeRarity(type(data.Rarity)=="string"and data.Rarity or"Secret")
local amounts=type(data.Thresholds)=="table"and data.Thresholds or{}
setThreshold("Mythic",amounts.Mythic or 50)
setThreshold("Godly",amounts.Godly or 20)
local id=tonumber(data.TargetUserId)
selectedUserId=id and id>0 and id or nil
if selectedUserId then
local person=Players:GetPlayerByUserId(selectedUserId)
local name=person and person.Name or tostring(data.TargetUsername or"")
if name==""or name=="SELECT USER"then
name="ID "..tostring(selectedUserId)
end
chooseUser.Text=name
else
chooseUser.Text="SELECT USER"
end
if data.AutoAcceptTrade==true then pcall(autoAcceptToggle,true)end
if data.AutoTradeItem==true then pcall(itemTrade.toggle,true)
elseif data.AutoTrade==true then pcall(autoToggle,true)end
end
settingsUI.tradeShutdown=function()
itemTrade.enabled=false
itemTrade.blocked=false
itemTrade.waitUntil=0
autoAcceptEnabled=false
resetIncoming()
autoEnabled=false
preparingTradePets=false
tradePaused=false
sessionArmed=false
sessionFinished=true
tradeGeneration+=1
if tradeUpdateConnection then
pcall(function()tradeUpdateConnection:Disconnect()end)
tradeUpdateConnection=nil
end
end
on(tabs.Trade.MouseButton1Click,function()
tradeStatus(itemTrade.enabled and("Auto Trade Item ON: "..itemTrade.amount.."x "..itemTrade.names[itemTrade.id])or("Auto Trade "..(autoEnabled and"ON: "or"OFF: ")..rarityKey),C.muted)
end)
end
setupTrade()
local function setupSkillTree()
local skillRow=card(pages.Farm,"Auto Skill Tree")
skillRow.LayoutOrder=5
local skillMessage={Text="",TextColor3=C.muted}
local enabled,generation=false,0
local cachedDC=nil
local nodeNames,nodeSet={},{}
local nodeConfig=nil
local lastCatalogAttempt=-math.huge
local retryAfter={}
local inflight=false
local setSkill
local function say(message,color)
if alive then
skillMessage.Text=tostring(message)
skillMessage.TextColor3=color or C.muted
end
end
local function skillData()
if not cachedDC then
local ok,result=pcall(function()
return require(RS.Controllers.Core.DataController)
end)
if ok and type(result)=="table"then cachedDC=result end
end
if not cachedDC then return nil end
local ok,replica=pcall(function()return cachedDC:GetReplica()end)
if ok and type(replica)=="table"then return replica.Data end
return nil
end
local function catalog()
if nodeConfig then return nodeNames end
if os.clock()-lastCatalogAttempt<1 then return nodeNames end
lastCatalogAttempt=os.clock()
local module=getRemote({"Shared","Progression","SkillTreeConfig"},"ModuleScript")
if not module then return nodeNames end
local ok,result=pcall(require,module)
if not ok or type(result)~="table"then return nodeNames end
nodeConfig=result
local visited={}
local function walk(value,depth)
if type(value)~="table"or visited[value]or depth>12 then return end
visited[value]=true
if type(value.Name)=="string"and value.Name~=""
and not nodeSet[value.Name]then
nodeSet[value.Name]=true
table.insert(nodeNames,value.Name)
end
for _,child in pairs(value)do walk(child,depth+1)end
end
walk(result,1)
table.sort(nodeNames)
return nodeNames
end
local function isUnlocked(data,name)
local skillTree=data and data.SkillTree
local unlocked=type(skillTree)=="table"and skillTree.Unlocked
if type(unlocked)~="table"then return false end
local state=unlocked[name]
return(state~=nil and state~=false and state~=0)
or table.find(unlocked,name)~=nil
end
local function unlockNode(name,token)
if inflight then return nil,"WAITING FOR PREVIOUS RESPONSE"end
local remote=getRemote({"RemoteServices","SkillTreeService","RF","Unlock"},"RemoteFunction")
if not remote then return nil,"SkillTreeService.RF.Unlock not loaded"end
inflight=true
local done,ok,result=false,false,nil
task.spawn(function()
ok,result=pcall(function()
return remote:InvokeServer({Name=name})
end)
done=true
inflight=false
end)
local limit=os.clock()+8
while alive and enabled and generation==token and not done
and os.clock()<limit do
task.wait(0.05)
end
if not done then return nil,"WAITING FOR SERVER"end
if not ok then return nil,"RPC ERROR: "..tostring(result):sub(1,70)end
if type(result)~="table"then return false,"NO CONFIRMATION"end
if result.Success==true then return true end
return false,tostring(result.Reason or"Not affordable / prerequisite locked")
end
setSkill=toggle(skillRow,function(value)
enabled=value
generation+=1
if not value then
say("OFF - Auto Skill Tree paused")
return
end
local token=generation
say("Scanning skill tree...",C.green)
task.spawn(function()
while alive and enabled and generation==token do
local nodes=catalog()
local data=skillData()
local unlocked=data and data.SkillTree and data.SkillTree.Unlocked
if#nodes==0 then
say("Waiting for Shared.Progression.SkillTreeConfig",C.red)
task.wait(0.75)
elseif type(unlocked)~="table"then
say("Waiting for SkillTree replica data",C.muted)
task.wait(0.5)
else
local now=os.clock()
local missing,improved,blocked,lastReason=0,0,0,""
for _,name in ipairs(nodes)do
if not alive or not enabled or generation~=token then break end
data=skillData()or data
if not isUnlocked(data,name)then
missing+=1
if now>=(retryAfter[name]or-math.huge)then
local success,reason=unlockNode(name,token)
if success==true then
improved+=1
retryAfter[name]=os.clock()+2
say("Unlocked "..name.." | continuing all branches",C.green)
else
blocked+=1
lastReason=tostring(reason or"Unknown")
retryAfter[name]=os.clock()+
(lastReason=="WAITING FOR SERVER"and 5 or 1.5)
end
task.wait(success==true and 0.06 or 0.10)
end
end
end
if alive and enabled and generation==token then
if missing==0 then
say("ALL "..#nodes.." skill nodes unlocked!",C.green)
elseif improved==0 then
local gems=data and data.Currencies and data.Currencies.Gems
say(string.format("%d/%d skills remain | Gems: %s | %s",
missing,#nodes,tostring(gems or"?"),
lastReason~=""and lastReason or"Waiting for Gems/prerequisites"))
end
end
task.wait(improved>0 and 0.08 or 1.25)
end
end
end)
end)
settingsUI.skillTreeIsOn=function()return enabled end
settingsUI.setSkillTree=setSkill
settingsUI.skillShutdown=function()
enabled=false
generation+=1
end
end
setupSkillTree()
local function setupAutoShrine()
local shrineRow=card(pages.Farm,"Auto Shrine")
shrineRow.LayoutOrder=6
local shrineChoice=rightButton(card(pages.Farm,"Shrine Blessing"),"Golden Chance")
shrineChoice.Parent.LayoutOrder=7
local selectedBlessing="Golden"
local blessingLabels={Golden="Golden Chance",Luck="Luck",AutoClicker="Auto Click Speed"}
local enabled=false
local generation=0
local travelling=false
local nextTry=0
local cachedConfig=nil
local cachedVisuals=nil
local AUTUMN_LANDING=Vector3.new(-73.2431793,871.563477,-1716.6554)
local function shrineConfig()
if cachedConfig then return cachedConfig end
local mod=getRemote({"Shared","Game","ShrineConfig"},"ModuleScript")
if not mod then return nil end
local ok,cfg=pcall(require,mod)
if ok and type(cfg)=="table"and type(cfg.Blessings)=="table"
and type(cfg.Attributes)=="table"then
cachedConfig=cfg
return cfg
end
return nil
end
local function setBlessing(value)
if not blessingLabels[value]or travelling then return false end
selectedBlessing=value
shrineChoice.Text=blessingLabels[value]
nextTry=0
return true
end
dropdown(shrineChoice,{
{label="Golden Chance",value="Golden"},
{label="Luck",value="Luck"},
{label="Auto Click Speed",value="AutoClicker"}
},setBlessing)
local function bestBlessingKey(cfg)
local item=cfg.Blessings[selectedBlessing]
if type(item)=="table"and item.Key==selectedBlessing then return selectedBlessing end
local effect=({Golden="Golden & Rainbow Chance",Luck="Luck",AutoClicker="Auto Click Speed"})[selectedBlessing]
for key,entry in pairs(cfg.Blessings)do
if type(key)=="string"and type(entry)=="table"and entry.Effect==effect then return key end
end
return nil
end
local function targetPosition(cfg)
if not cachedVisuals then
local mod=getRemote({"Modules","Client","Game","ShrineVisuals"},"ModuleScript")
if mod then
local ok,module=pcall(require,mod)
if ok and type(module)=="table"then cachedVisuals=module end
end
end
if cachedVisuals and type(cachedVisuals.GetPromptAttachment)=="function"then
local ok,attachment=pcall(cachedVisuals.GetPromptAttachment)
if ok and typeof(attachment)=="Instance"
and attachment:IsA("Attachment")and attachment:IsDescendantOf(workspace)then
local posOK,pos=pcall(function()return attachment.WorldPosition end)
if posOK and typeof(pos)=="Vector3"then return pos end
end
end
if type(cfg.FindShrine)=="function"then
local ok,shrine=pcall(cfg.FindShrine)
if ok and typeof(shrine)=="Instance"and shrine:IsA("Model")then
for _,part in ipairs(shrine:GetDescendants())do
if part:IsA("Attachment")then
local name=part.Name:lower()
if name:find("prompt",1,true)or name:find("interact",1,true)then
return part.WorldPosition
end
end
end
local pivotOK,pivot=pcall(function()return shrine:GetPivot()end)
if pivotOK and typeof(pivot)=="CFrame"then
return pivot.Position
end
end
end
return nil
end
local function interrupted(token)
return not alive or not enabled or generation~=token
or(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())
or bossFighting or(flags.boss and bossPresent)
or hatchTradePaused()
or workspace:GetAttribute("TS2ShrineSequence")==true
end
local function requestStream(pos)
task.spawn(function()
pcall(function()player:RequestStreamAroundAsync(pos,3)end)
end)
end
local function teleportNear(pos)
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then return false end
local place=pos+Vector3.new(0,3,0)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=true
local hit=workspace:Raycast(pos+Vector3.new(0,18,0),
Vector3.new(0,-55,0),params)
if hit and hit.Normal.Y>0.55 then
local offset=math.max(3,hum.HipHeight+root.Size.Y/2+0.6)
local groundPlace=hit.Position+Vector3.new(0,offset,0)
if(groundPlace-pos).Magnitude<=15 then
place=groundPlace
end
end
local ok,moved=pcall(settingsUI.travel,root,CFrame.new(place),function()return enabled and not bossFighting and not hatchTradePaused()end,true)
return ok and moved==true
end
local function chooseBlessing(remote,key,token)
local completed,success,response=false,false,nil
task.spawn(function()
success,response=pcall(function()
return remote:InvokeServer(key)
end)
completed=true
end)
local limit=os.clock()+9
while not completed and os.clock()<limit and not interrupted(token)do
task.wait(0.08)
end
if not completed then
return false,"WAITING FOR SHRINE RESPONSE"
end
if success and type(response)=="table"and response.Success==true then
return true,"CLAIMED"
end
local reason=type(response)=="table"and response.Reason or response
return false,tostring(reason or"SHRINE DID NOT CONFIRM")
end
local function shrineTrip(cfg,key,token)
if interrupted(token)or busyMovement then return false,"BUSY"end
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then return false,"NO CHARACTER"end
local before=root.CFrame
local moved=false
local useDistance=tonumber(cfg.UseDistance)or 45
busyMovement=true
local ok,claimed,reason=pcall(function()
if eggMode and settingsUI.nativeAutoStop then
pcall(settingsUI.nativeAutoStop)
end
if interrupted(token)then return false,"INTERRUPTED"end
local destination=targetPosition(cfg)
if destination==nil then
requestStream(AUTUMN_LANDING)
if not teleportNear(AUTUMN_LANDING)then
return false,"AUTUMN TELEPORT FAILED"
end
moved=true
local deadline=os.clock()+7
while not interrupted(token)and os.clock()<deadline do
destination=targetPosition(cfg)
if destination then break end
task.wait(0.20)
end
end
if interrupted(token)then return false,"INTERRUPTED"end
if destination==nil then return false,"SHRINE NOT STREAMED"end
requestStream(destination)
local rootNow=currentRoot()
if not rootNow then return false,"CHARACTER LOST"end
if(rootNow.Position-destination).Magnitude>useDistance-7 then
if not teleportNear(destination)then
return false,"SHRINE TELEPORT FAILED"
end
moved=true
end
local settle=os.clock()+0.35
while os.clock()<settle and not interrupted(token)do task.wait(0.05)end
if interrupted(token)then return false,"INTERRUPTED"end
rootNow=currentRoot()
if not rootNow or(rootNow.Position-destination).Magnitude>useDistance-2 then
return false,"NOT IN SHRINE RANGE"
end
local remote=getRemote({"RemoteServices","ShrineService","RF","Choose"},"RemoteFunction")
if not remote then return false,"SHRINE REMOTE NOT READY"end
return chooseBlessing(remote,key,token)
end)
local higherPriority=bossFighting or(flags.boss and bossPresent)
or hatchTradePaused()
if moved and not higherPriority and alive then
local returned=false
if eggMode and type(settingsUI.shrineReturnToEgg)=="function"then
local homeOK,homeResult=pcall(settingsUI.shrineReturnToEgg)
returned=homeOK and homeResult==true
end
if not returned then
local homeRoot,homeHum=currentRoot(),currentHum()
if homeRoot and homeHum and homeHum.Health>0 then
pcall(function()
settingsUI.travel(homeRoot,before,function()return not bossFighting and not hatchTradePaused()end,true)
end)
end
end
end
busyMovement=false
if not ok then return false,tostring(claimed)end
return claimed==true,tostring(reason or"NO CONFIRMATION")
end
local setAutoShrine
setAutoShrine=toggle(shrineRow,function(value)
enabled=value
generation+=1
nextTry=0
if not value then return end
local token=generation
task.spawn(function()
while alive and enabled and generation==token do
local cfg=shrineConfig()
local key=cfg and bestBlessingKey(cfg)
local attr=cfg and cfg.Attributes.Blessing
local activeKey=type(attr)=="string"and player:GetAttribute(attr)or nil
if cfg and key and activeKey~=key and not travelling
and not busyMovement and not interrupted(token)
and os.clock()>=nextTry then
travelling=true
local success,message=shrineTrip(cfg,key,token)
travelling=false
if generation==token then
nextTry=os.clock()+(success and 30 or 12)
end
if env.AGONY_DEBUG then
consolePrint("[AGONY SHRINE]",success,message)
end
end
task.wait(0.35)
end
end)
end)
settingsUI.shrinePriority=function()
if not enabled then return false end
if travelling then return true end
local cfg=shrineConfig()
local key=cfg and bestBlessingKey(cfg)
local attr=cfg and cfg.Attributes and cfg.Attributes.Blessing
return not key or type(attr)~="string"or player:GetAttribute(attr)~=key
end
settingsUI.shrineIsOn=function()return enabled end
settingsUI.getShrineBlessing=function()return selectedBlessing end
settingsUI.setShrineBlessing=setBlessing
settingsUI.setShrine=setAutoShrine
settingsUI.shrineShutdown=function()
enabled=false
generation+=1
end
end
setupAutoShrine()
do
(function()
local row=card(pages.Games,"Auto Treasure")
row.LayoutOrder=10
settingsUI.treasureQuantityButton=rightButton(card(pages.Games,"Treasure Quantity"),"25x Maps")
settingsUI.treasureQuantityButton.Parent.LayoutOrder=20
settingsUI.normalizeTreasureQuantity=function(value)
local count=tonumber(value)
return count==1 and 1 or(count==10 and 10 or 25)
end
settingsUI.selectTreasureAmount=function(value,owned,supported)
local limit=settingsUI.normalizeTreasureQuantity(value)
local available=math.max(0,math.floor(tonumber(owned)or 0))
local selected=0
for _,raw in ipairs(type(supported)=="table"and supported or{1})do
local count=tonumber(raw)
if (count==1 or count==10 or count==25)and count<=limit and count<=available and count>selected then selected=count end
end
return selected
end
settingsUI.setTreasureQuantity=function(value)
local count=settingsUI.normalizeTreasureQuantity(value)
settingsUI.treasureQuantityPreference=count
settingsUI.treasureQuantityButton.Text=tostring(count).."x Maps"
if configStateChanged then configStateChanged()end
end
settingsUI.setTreasureQuantity(25)
dropdown(settingsUI.treasureQuantityButton,{{label="1x Maps",value=1},{label="10x Maps",value=10},{label="25x Maps",value=25}},settingsUI.setTreasureQuantity)
local enabled,ownedMovement,ownDig=false,false,false
local cfg,controller,dc,menu,inputController
local nextMap,nextAction,nextTravel=0,0,0
local lastFound,originWorld,originPosition
local chestAt,returning,mapPendingUntil=nil,false,0
local chestSeen,lastDigAction,completedMap,completedUntil=false,0,nil,0
local digMap,beginFailures,syncDeadline,syncAttempts,spotSince=nil,0,0,0,0
local pendingChestPoint,pendingChestAt=nil,0
local nextWalkRecovery,walkAttempts=0,0
local walkDirection,walkRejected,walkRouteWarned=1,{},false
local beginTapCount,beginTapReadyAt=0,0
local walkWarningPending,nextWarningScan=false,0
local seenWalkWarnings=setmetatable({},{__mode="k"})
local function scanWalkWarning(now)
if now<nextWarningScan then return end
nextWarningScan=now+0.35
local visibleWarnings={}
for _,obj in ipairs(pg:GetDescendants())do
if obj:IsA("TextLabel")or obj:IsA("TextButton")then
local raw=obj.Text
local normalized=string.lower(string.gsub(raw,"<[^>]*>","")):gsub("%s+"," ")
if string.match(normalized,"^%s*walk up to the x to dig[%.!]?%s*$")or string.match(normalized,"^%s*walk up to the x to dig[%.!]?%s*%(%d+x%)%s*$")then
local visible=true
local parent=obj
while parent and parent~=pg do
if(parent:IsA("GuiObject")and not parent.Visible)or(parent:IsA("LayerCollector")and not parent.Enabled)or(parent:IsA("CanvasGroup")and parent.GroupTransparency>=0.99)then visible=false;break end
parent=parent.Parent
end
if visible and obj.TextTransparency<0.99 then
visibleWarnings[obj]=raw
if seenWalkWarnings[obj]~=raw then walkWarningPending=true;nextWalkRecovery=0 end
end
end
end
end
for obj in pairs(seenWalkWarnings)do
if not visibleWarnings[obj]then seenWalkWarnings[obj]=nil end
end
for obj,raw in pairs(visibleWarnings)do seenWalkWarnings[obj]=raw end
end
local pcFocused=true
local backgroundRetryAt,backgroundPendingAt,backgroundAcceptedBefore,backgroundMisses=0,0,0,0
local mouseInputSerial,mouseAcceptedSerial,beginInputFailures=0,0,0
local returnStarted=0
local lastClickError=nil
local modules={}
local watch={tickAt=0,worker=nil,token=0,mapCall=nil,mapCallAt=0,mapWarnAt=0,mapDone=false,phase=nil,phaseAt=0,syncRetryAt=0,chestRetryAt=0,chestRetryPoint=nil,resumeDig=false,landingKey=nil,landingAt=0,landingStreamAt=0,roundAt=0,roundGui=nil,roundCenter=nil,roundWidth=nil,roundLives=nil,mobileStartAt=0,forceLanding=false}
local frameTime=1/60
local hitWaitSince,frameSerial,lastHitFrame=0,0,-1
local lastFrameAt=0
local targetChangedAt,observedCenter,observedWidth=0,nil,nil
local sentCursor,sentCenter,sentWidth
local motion={}
local function resetMotion()
local sentAt,roundChanged=motion.sentAt,motion.roundChanged
table.clear(motion)
motion.sentAt,motion.roundChanged=sentAt,roundChanged
end
local function resetHitGuard()
targetChangedAt,observedCenter,observedWidth=0,nil,nil
sentCursor,sentCenter,sentWidth=nil,nil,nil
resetMotion()
motion.sentAt,motion.roundChanged=nil,false
end
local lastBarMotionAt,lastBarCursor,lastBarCenter,lastBarWidth=0,nil,nil,nil
on(Run.RenderStepped,function(dt)
if enabled then
local sample=math.clamp(dt,1/240,2)
frameTime=math.max(sample,frameTime*0.8+sample*0.2)
frameSerial=frameSerial+1
lastFrameAt=os.clock()
end
end)
local mobileTouches={}
local lastManualTouch=-math.huge
local autoTouchPoint,autoTouchUntil=nil,0
local touchFault=nil
local touchRetryAt,touchFailures=0,0
local treasureTouchId=938513
local mobileCursorHidden=false
local function treasureIsMobile()
local okPlatform,platform=pcall(function()return UIS:GetPlatform()end)
if okPlatform and platform then
if platform==Enum.Platform.Android or platform==Enum.Platform.IOS then return true end
local platformName=tostring(platform)
if platformName:find("Android",1,true)or platformName:find("IOS",1,true)or platformName:find("iOS",1,true)then return true end
end
if UIS.TouchEnabled and(not UIS.KeyboardEnabled or not UIS.MouseEnabled)then return true end
if UIS.TouchEnabled and not UIS.GamepadEnabled then return true end
return false
end
local function updateTreasureCursor()
local wantHide=enabled and treasureIsMobile()
if wantHide and not mobileCursorHidden then
pcall(function()UIS.MouseIconEnabled=false end)
mobileCursorHidden=true
elseif(not wantHide)and mobileCursorHidden then
pcall(function()UIS.MouseIconEnabled=true end)
mobileCursorHidden=false
end
end
local function ownTouch(input)
if not autoTouchPoint or os.clock()>autoTouchUntil then return false end
local pos=input.Position
return (Vector2.new(pos.X,pos.Y)-autoTouchPoint).Magnitude<=3
end
on(UIS.TouchStarted,function(input)
if ownTouch(input)then return end
mobileTouches[input]=os.clock()
lastManualTouch=os.clock()
end)
on(UIS.TouchMoved,function(input)
if mobileTouches[input]then mobileTouches[input]=os.clock();lastManualTouch=os.clock()end
end)
on(UIS.TouchEnded,function(input)
if mobileTouches[input]then
mobileTouches[input]=nil
lastManualTouch=os.clock()
end
end)
on(UIS.WindowFocusReleased,function()
pcFocused=false
backgroundRetryAt,backgroundPendingAt,backgroundMisses=0,0,0
table.clear(mobileTouches)
lastManualTouch=os.clock()
end)
on(UIS.WindowFocused,function()
pcFocused=true
backgroundRetryAt,backgroundPendingAt,backgroundMisses=0,0,0
table.clear(mobileTouches)
lastManualTouch=os.clock()
touchRetryAt=0
end)
on(UIS.InputBegan,function(input,processed)
if input.UserInputType==Enum.UserInputType.MouseButton1 then
mouseInputSerial=mouseInputSerial+1
if not processed then mouseAcceptedSerial=mouseInputSerial end
end
end)
local function clearStaleTouches(now)
local active
if next(mobileTouches)then
local ok,touches=pcall(function()return UIS:GetTouches()end)
if ok and type(touches)=="table"then
active={}
for _,input in ipairs(touches)do active[input]=true end
end
for input,seenAt in pairs(mobileTouches)do
local readable,state=pcall(function()return input.UserInputState end)
if not readable or state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel or(active and not active[input])or(not active and now-seenAt>30)then
mobileTouches[input]=nil
end
end
end
return next(mobileTouches)~=nil
end
local function recoverTouch(now)
if not touchFault then return true end
if now<touchRetryAt then return false end
local ok,vim=pcall(game.GetService,game,"VirtualInputManager")
local point=touchFault
autoTouchPoint,autoTouchUntil=point,now+math.max(0.5,math.min(frameTime*4,2))
local released=ok and vim and pcall(function()vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.End.Value,point.X,point.Y)end)
if not released and ok and vim and touchFailures>=2 then
released=pcall(function()vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.Cancel.Value,point.X,point.Y)end)
end
if not released then
local listed,touches=pcall(function()return UIS:GetTouches()end)
if listed and type(touches)=="table"then
released=true
for _,input in ipairs(touches)do
local pos=input.Position
if(Vector2.new(pos.X,pos.Y)-point).Magnitude<=4 then released=false;break end
end
end
end
if not released then
touchFailures=math.min(touchFailures+1,5)
touchRetryAt=now+math.min(8,0.5*2^touchFailures)
return false
end
touchFault=nil
touchRetryAt,touchFailures=0,0
return true
end
local function mobilePause()
if not treasureIsMobile() then return nil end
local now=os.clock()
if UIS:GetFocusedTextBox()then return "WAITING FOR TEXT INPUT"end
if screen.Enabled and window.Visible then return "CLOSE HUB TO DIG"end
if clearStaleTouches(now)or now-lastManualTouch<0.35 then return "WAITING FOR PLAYER INPUT"end
if not recoverTouch(now)or now<touchRetryAt then return "TOUCH INPUT RECOVERING"end
return nil
end
local lastSafeTouchIndex=1
local function mobileSafePoint()
local camera=workspace.CurrentCamera
if not camera then return nil end
local size=camera.ViewportSize
local inset=game:GetService("GuiService"):GetGuiInset()
local function clearAt(point)
local ok,objects=pcall(pg.GetGuiObjectsAtPosition,pg,math.floor(point.X),math.floor(point.Y))
if not ok then return false end
for _,obj in ipairs(objects)do
if obj:IsA("GuiObject")then
local visible=true
local parent=obj
while parent and parent~=pg do
if(parent:IsA("GuiObject")and not parent.Visible)or(parent:IsA("LayerCollector")and not parent.Enabled)then visible=false;break end
parent=parent.Parent
end
if visible and(obj:IsA("GuiButton")or obj:IsA("TextBox")or obj:IsA("ScrollingFrame")or obj.Active or obj.BackgroundTransparency<0.95)then return false end
end
end
return true
end
local candidates={{0.50,0.36},{0.42,0.36},{0.58,0.36},{0.50,0.48},{0.42,0.48},{0.58,0.48},{0.33,0.42},{0.67,0.42},{0.30,0.33},{0.70,0.33},{0.22,0.32},{0.78,0.32},{0.25,0.48},{0.75,0.48},{0.50,0.25},{0.35,0.25},{0.65,0.25},{0.50,0.58},{0.38,0.58},{0.62,0.58}}
for offsetIndex=0,#candidates-1 do
local index=(lastSafeTouchIndex-1+offsetIndex)%#candidates+1
local xy=candidates[index]
local point=Vector2.new(math.floor(size.X*xy[1]),math.floor(size.Y*xy[2]))
if point.X>=32 and point.X<=size.X-32 and point.Y>=math.max(85,inset.Y+32)and point.Y<=size.Y-90 then
local safe=true
for _,offset in ipairs({Vector2.zero,Vector2.new(12,0),Vector2.new(-12,0),Vector2.new(0,12),Vector2.new(0,-12)})do
local q=point+offset
if not clearAt(q)or(inset.Magnitude>0 and not clearAt(q-inset))then safe=false;break end
end
if safe then lastSafeTouchIndex=index;return point end
end
end
return nil
end
local function mobileTap(check)
local paused=mobilePause()
if paused then return false,paused end
local point=mobileSafePoint()
if not point then return false,"NO SAFE TOUCH AREA"end
local ok,vim=pcall(game.GetService,game,"VirtualInputManager")
if not ok or not vim then return false,"TOUCH INPUT UNAVAILABLE"end
paused=mobilePause()
if paused then return false,paused end
if check and not check()then return false,"WAIT FOR PERFECT"end
if not alive or not enabled then return false,"OFF"end
autoTouchPoint,autoTouchUntil=point,os.clock()+math.max(0.3,math.min(frameTime*3,1))
local began,err=pcall(function()
vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.Begin.Value,point.X,point.Y)
end)
if not began then
local released=pcall(function()vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.End.Value,point.X,point.Y)end)
if not released then touchFault=point end
touchFailures=math.min(touchFailures+1,5)
touchRetryAt=os.clock()+math.min(8,0.5*2^touchFailures)
return false,"TOUCH INPUT UNAVAILABLE: "..tostring(err)
end
local ended,endErr=pcall(function()
vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.End.Value,point.X,point.Y)
end)
if not ended then
local recovered=pcall(function()vim:SendTouchEvent(treasureTouchId,Enum.UserInputState.End.Value,point.X,point.Y)end)
if not recovered then
touchFault=point
touchFailures=math.min(touchFailures+1,5)
touchRetryAt=os.clock()+math.min(8,0.5*2^touchFailures)
end
return false,"TOUCH INPUT ERROR: "..tostring(endErr)
end
touchFailures=0
touchRetryAt=0
return true
end
local function deferBackgroundRetry()
backgroundPendingAt=0
backgroundMisses=math.min(backgroundMisses+1,5)
backgroundRetryAt=os.clock()+math.min(8,0.5*2^backgroundMisses)
end
local function backgroundReady()
if pcFocused or treasureIsMobile()then return true end
local now=os.clock()
if lastFrameAt==0 or now-lastFrameAt>math.max(0.2,math.min(frameTime*2,2))then return false,"BACKGROUND RENDER PAUSED"end
if backgroundPendingAt>0 then
if mouseAcceptedSerial>backgroundAcceptedBefore then
backgroundPendingAt,backgroundMisses,backgroundRetryAt=0,0,0
elseif now-backgroundPendingAt>=math.max(0.8,math.min(frameTime*3,3))then
deferBackgroundRetry()
end
end
if now<backgroundRetryAt then return false,"BACKGROUND INPUT RETRY - WAITING"end
return true
end
local function nativeClick(check,preferPress)
if treasureIsMobile() then return mobileTap(check)end
local ready,reason=backgroundReady()
if not ready then return false,reason end
if UIS:GetFocusedTextBox()then return false,"TEXT INPUT ACTIVE"end
local camera=workspace.CurrentCamera
if not camera then return false,"CAMERA NOT READY"end
local size=camera.ViewportSize
local inset=game:GetService("GuiService"):GetGuiInset()
local function free(point)
if point.X<20 or point.Y<70 or point.X>size.X-20 or point.Y>size.Y-30 then return false end
local q=point-inset
if window.Visible then
local pos,sz=window.AbsolutePosition,window.AbsoluteSize
if (point.X>=pos.X and point.X<=pos.X+sz.X and point.Y>=pos.Y and point.Y<=pos.Y+sz.Y)or(q.X>=pos.X and q.X<=pos.X+sz.X and q.Y>=pos.Y and q.Y<=pos.Y+sz.Y)then return false end
end
local ok,objects=pcall(pg.GetGuiObjectsAtPosition,pg,math.floor(q.X),math.floor(q.Y))
if not ok then return false end
for _,obj in ipairs(objects)do
if obj:IsA("GuiButton")or obj:IsA("TextBox")or(obj:IsA("GuiObject")and obj.Active)then return false end
end
return true
end
if not pcFocused then
if backgroundPendingAt>0 then return false,"BACKGROUND INPUT PENDING"end
local point
for _,xy in ipairs({{0.68,0.38},{0.76,0.48},{0.62,0.25},{0.4,0.3},{0.25,0.62},{0.82,0.7},{0.5,0.68}})do
local candidate=Vector2.new(math.floor(size.X*xy[1]),math.floor(size.Y*xy[2]))
if free(candidate)then point=candidate;break end
end
if not point then return false,"NO FREE CLICK AREA"end
local ok,vim=pcall(game.GetService,game,"VirtualInputManager")
if not ok or not vim then deferBackgroundRetry();return false,"BACKGROUND INPUT UNAVAILABLE"end
if not enabled or not alive or UIS:GetFocusedTextBox()or(check and not check())then return false,"WAIT FOR PERFECT"end
local acceptedBefore=mouseAcceptedSerial
local down,err=pcall(function()vim:SendMouseButtonEvent(point.X,point.Y,0,true,game,0)end)
if not down then deferBackgroundRetry();return false,tostring(err)end
local up,upErr=pcall(function()vim:SendMouseButtonEvent(point.X,point.Y,0,false,game,0)end)
if not up then
pcall(function()vim:SendMouseButtonEvent(point.X,point.Y,0,false,game,0)end)
deferBackgroundRetry()
return false,tostring(upErr)
end
if not pcFocused then
backgroundAcceptedBefore=acceptedBefore
backgroundPendingAt=os.clock()
end
return true
end
local point=UIS:GetMouseLocation()
if not free(point)then
point=nil
for _,xy in ipairs({{0.68,0.38},{0.76,0.48},{0.62,0.25},{0.4,0.3},{0.25,0.62},{0.82,0.7},{0.5,0.68}})do
local candidate=Vector2.new(size.X*xy[1],size.Y*xy[2])
if free(candidate)then point=candidate;break end
end
if not point then return false,"NO FREE CLICK AREA"end
if type(mousemoveabs)~="function"then return false,"MOVE CURSOR OFF UI"end
local moved=pcall(mousemoveabs,math.floor(point.X),math.floor(point.Y))
if not moved then return false,"MOUSE MOVE FAILED"end
end
if not pcFocused then return false,"ROBLOX WINDOW NOT FOCUSED"end
if check and not check()then return false,"WAIT FOR PERFECT"end
if preferPress and type(mouse1press)=="function"and type(mouse1release)=="function"then
local ok,err=pcall(mouse1press)
if not ok then return false,err end
task.wait(0.035)
return pcall(mouse1release)
end
if type(mouse1click)=="function"then
local ok,err=pcall(mouse1click)
return ok,err
end
if type(mouse1press)=="function"and type(mouse1release)=="function"then
local ok,err=pcall(mouse1press)
if not ok then return false,err end
task.wait(0.035)
return pcall(mouse1release)
end
return false,"NATIVE CLICK UNAVAILABLE"
end
local lastPauseReason,lastPauseLog=nil,-math.huge
local function say(s)
if not enabled then return end
local now=os.clock()
if watch.phase~=s then watch.phase=s;watch.phaseAt=now end
if s=="DIGGING"or s:find("DIGGING -",1,true)==1 then return end
if (s~=lastPauseReason and now-lastPauseLog>=3)or now-lastPauseLog>=20 then
lastPauseReason,lastPauseLog=s,now
consoleWarn("[AGONY TREASURE]",s)
end
end
local function load(name,path)
local record=modules[name]
if not record then record={nextTry=0};modules[name]=record end
if record.value and record.object and record.object.Parent then return record.value end
if record.value then record.value=nil;record.object=nil end
if record.pending and ((record.object and not record.object.Parent)or(record.thread and coroutine.status(record.thread)=="dead"))then
record={nextTry=0};modules[name]=record
end
if record.pending then
if os.clock()-(record.startedAt or os.clock())>45 and os.clock()-(record.warnAt or 0)>45 then
record.warnAt=os.clock();consoleWarn("[AGONY TREASURE]",name,"Module require still pending")
end
return nil,"LOADING "..name
end
if os.clock()<record.nextTry then return nil,record.status end
local obj=getRemote(path,"ModuleScript")
if not obj then record.status="WAITING FOR "..name;record.nextTry=os.clock()+1;return nil,record.status end
record.pending=true
record.startedAt=os.clock()
record.object=obj
record.status="LOADING "..name
record.thread=task.spawn(function()
local ok,v=pcall(require,obj)
record.pending=false
if ok and type(v)=="table"then record.value=v;record.status=nil;record.lastError=nil
else
record.status=name.." LOAD FAILED"
record.nextTry=os.clock()+3
local message=ok and "Module did not return a table"or tostring(v)
if record.lastError~=message then record.lastError=message;consoleWarn("[AGONY TREASURE]",name,message)end
end
end)
return record.value,record.status
end
local function release(cancel)
if watch.approach then
local root,hum=currentRoot(),currentHum()
if ownedMovement and root and hum then pcall(hum.MoveTo,hum,root.Position)end
watch.approach=nil
watch.approachedKey=nil
end
if cancel and ownDig and controller then
local gui=pg:FindFirstChild("TreasureDig")
if gui and gui.Enabled then pcall(controller.Cancel,controller)end
end
ownDig=false
if ownedMovement then ownedMovement=false;busyMovement=false end
end
local function resetRound(key)
watch.exact=nil
lastDigAction,hitWaitSince,lastHitFrame=0,0,-1
resetHitGuard()
lastBarMotionAt,lastBarCursor,lastBarCenter,lastBarWidth=0,nil,nil,nil
nextTravel,nextAction=0,0
digMap,beginFailures,syncDeadline,syncAttempts,spotSince=key,0,0,0,0
nextWalkRecovery,walkAttempts=0,0
walkDirection,walkRouteWarned=1,false
table.clear(walkRejected)
beginTapCount,beginTapReadyAt=0,0
walkWarningPending,nextWarningScan=false,0
beginInputFailures=0
watch.syncRetryAt=0
watch.landingKey,watch.landingAt,watch.landingStreamAt=nil,0,0
watch.landingFailures,watch.landingReason=0,nil
watch.approach,watch.approachedKey,watch.approachDirection,watch.approachRejected=nil,nil,1,{}
watch.mobileStartAt,watch.forceLanding=0,false
watch.roundAt,watch.roundGui,watch.roundCenter,watch.roundWidth,watch.roundLives=0,nil,nil,nil,nil
ownDig=false
end
local function resetSameMap(key)
local direction,rejected=walkDirection,table.clone(walkRejected)
resetRound(key)
walkDirection,walkRejected=direction,rejected
end
local function reset()
updateTreasureCursor()
originWorld,originPosition=nil,nil
watch.safeGround,watch.safeReturnAt,watch.safeReturnPlan=nil,0,nil
pendingChestPoint,pendingChestAt=nil,0
chestAt,returning,mapPendingUntil=nil,false,0
returnStarted=0
chestSeen=false
watch.chestRetryAt,watch.chestRetryPoint,watch.resumeDig=0,nil,false
resetRound(nil)
end
local function blocked()
return not alive or not enabled or bossFighting or(flags.boss and bossPresent)or hatchTradePaused()or(settingsUI.islandBuyPriority and settingsUI.islandBuyPriority())or(settingsUI.shrinePriority and settingsUI.shrinePriority())
end
function watch.readRound()
local fn=controller and controller.Activate
if type(fn)~="function"or type(debug)~="table"then return nil end
local function valid(v)
if type(v)~="table"or(type(v.Id)~="string"and type(v.Id)~="number")or type(v.Remaining)~="number"or type(v.Maximum)~="number"or v.Remaining<=0 or v.Remaining>v.Maximum then return false end
local r=v.Round
if type(r)~="table"then return false end
for _,name in ipairs({"Epoch","Phase","Speed","Center","Width","Sequence"})do
local n=r[name]
if type(n)~="number"or n~=n or math.abs(n)==math.huge then return false end
end
return r.Speed>0 and r.Width>0 and r.Width<=1 and r.Center>=0 and r.Center<=1 and r.Phase>=0 and r.Phase<=2
end
if watch.roundReaderFn~=fn then watch.roundReaderFn=fn;watch.roundReaderIndex=nil;watch.roundReaderRetry=0 end
local getter=debug.getupvalue
local function at(index)
if type(getter)~="function"then return nil end
local ok,a,b=pcall(getter,fn,index)
if not ok then return nil end
if valid(a)then return a end
if valid(b)then return b end
return nil
end
if watch.roundReaderIndex then
local session=at(watch.roundReaderIndex)
if session then return session end
watch.roundReaderIndex=nil
end
local clock=os.clock()
if clock<(watch.roundReaderRetry or 0)then return nil end
watch.roundReaderRetry=clock+0.25
if type(debug.getupvalues)=="function"then
local ok,values=pcall(debug.getupvalues,fn)
if ok and type(values)=="table"then
for index,v in pairs(values)do
if valid(v)then
if type(index)=="number"and at(index)then watch.roundReaderIndex=index end
watch.roundReaderRetry=0
return v
end
end
end
end
if type(getter)=="function"then
for index=1,64 do
local session=at(index)
if session then watch.roundReaderIndex=index;watch.roundReaderRetry=0;return session end
end
end
return nil
end
function watch.hitWindow(position,projected,center,width,share,normal)
if width<=0 or position<0 or position>1 or projected<0 or projected>1 then return false end
local radius=width*(normal and 0.42 or math.clamp(share,0,1)*0.46)
return radius>0 and math.abs(position-center)<=radius and math.abs(projected-center)<=radius
end
function watch.runExact(gui,root,spot,key,now,mobile)
local dig=cfg and cfg.Dig
local session=type(dig)=="table"and type(dig.Cursor)=="function"and watch.readRound()
if not session then
if watch.exact then
local previous=watch.exact
if previous.sentAt and now-previous.sentAt<math.max(0.85,math.min(frameTime*4,3))then return true end
watch.exact=nil
resetHitGuard()
end
return false
end
local r=session.Round
local exact=watch.exact
if not exact or exact.id~=session.Id or exact.key~=key then
exact={id=session.Id,key=key,seq=r.Sequence,remaining=session.Remaining,progressAt=now}
watch.exact=exact
elseif exact.seq~=r.Sequence or exact.remaining~=session.Remaining then
exact.seq,exact.remaining,exact.progressAt=r.Sequence,session.Remaining,now
exact.sentAt=nil
end
say("DIGGING - SERVER CLOCK")
if now-exact.progressAt>(mobile and 65 or 40)then
say("SERVER CLOCK DIG STALLED - RESTARTING")
pcall(controller.Cancel,controller)
ownDig=false
resetSameMap(key)
nextAction=os.clock()+0.8
return true
end
local retryDelay=math.max(mobile and 0.85 or 0.7,math.min(frameTime*5,3))
if exact.sentAt and now-exact.sentAt<retryDelay then return true end
if now<nextAction then return true end
local minInterval=math.max(0.18,tonumber(dig.MinHitInterval)or 0.16)
local function windowNow()
if blocked()or not ownedMovement or not gui.Parent or not(gui.Enabled or player:GetAttribute("DiggingActive")==true)or currentRoot()~=root or not cfg.InRange(spot,root.Position)or os.clock()<nextAction then return false end
local current=watch.readRound()
if not current or current.Id~=exact.id or current.Round.Sequence~=exact.seq or current.Remaining~=exact.remaining then return false end
local round=current.Round
local t=workspace:GetServerTimeNow()
if t<round.Epoch then return false end
local share=math.clamp(tonumber(cfg.PerfectShare)or 0.4,0,1)
local lead=mobile and 0.018 or 0.01
local a=dig.Cursor(round,t)
local b=dig.Cursor(round,t+lead)
local normal=os.clock()-exact.progressAt>=math.max(0.45,math.min(frameTime*3,1.2))
return watch.hitWindow(a,b,round.Center,round.Width,share,normal)
end
if not windowNow()then return true end
local clicked,err=nativeClick(windowNow)
if clicked then
local stamp=os.clock()
exact.sentAt=stamp
lastDigAction,hitWaitSince=stamp,stamp
nextAction=stamp+minInterval
elseif err~="WAIT FOR PERFECT"then
nextAction=os.clock()+0.25
if lastClickError~=err then consoleWarn("[AGONY TREASURE]",err);lastClickError=err end
end
return true
end
local function acquire(world)
if ownedMovement then return true end
if busyMovement then return false end
local root=currentRoot()
if not root then return false end
if not originWorld then originWorld,originPosition=world,root.CFrame end
ownedMovement=true
busyMovement=true
if settingsUI.nativeAutoEgg and settingsUI.nativeAutoStop and settingsUI.nativeAutoEgg()then pcall(settingsUI.nativeAutoStop)end
return true
end
local function closeMap()
local tabsGui=pg:FindFirstChild("Tabs")
local map=tabsGui and tabsGui:FindFirstChild("TreasureMap")
if menu and type(menu.Close)=="function"then
local ok,open=pcall(menu.IsOpen,menu,"TreasureMap")
if (ok and open)or(map and map:IsA("ScreenGui")and map.Enabled)then pcall(menu.Close,menu,"TreasureMap")end
end
return not(map and map:IsA("ScreenGui")and map.Enabled)
end
local function currentWorld(data)
local replicaWorld=data.Progression and(data.Progression.World or"Main")
local attribute=player:GetAttribute("World")
return attribute or replicaWorld or"Main",replicaWorld
end
local function hatchSettled(now)
local pending=settingsUI.quantityPending
if pending and not pending.result and now-pending.at<14 then return false end
if settingsUI.nativeAutoEgg and settingsUI.nativeAutoEgg()then
if settingsUI.nativeAutoStop then pcall(settingsUI.nativeAutoStop)end
return false
end
return not(settingsUI.nativeAutoBusy and settingsUI.nativeAutoBusy())
end
local function streamAt(pos)
task.spawn(function()pcall(function()player:RequestStreamAroundAsync(pos,3)end)end)
end
local function moveDirect(root,cf)
streamAt(cf.Position)
return settingsUI.travel(root,cf,function()return ownedMovement and not blocked()end,false,true)
end
local function treasureLanding(root,hum,spot)
local height=math.max(1,tonumber(cfg.DigHeight)or 9)
local offset=math.min(math.max(0.5,height-0.75),math.max(6.5,hum.HipHeight+root.Size.Y/2+1.5))
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=true
params.RespectCanCollide=true
local ground=workspace:Raycast(spot+Vector3.new(0,height,0),Vector3.new(0,-height*2,0),params)
if ground and ground.Normal.Y>=0.55 and ground.Position.Y>=spot.Y-5 and ground.Position.Y<=spot.Y+height-1 then
local clearance=math.max(3,hum.HipHeight+root.Size.Y/2+0.75)
local y=math.max(spot.Y+offset,ground.Position.Y+clearance)
if y<=spot.Y+height-0.5 then return Vector3.new(spot.X,y,spot.Z),ground.Position.Y+clearance-0.75 end
end
return Vector3.new(spot.X,spot.Y+offset,spot.Z),nil
end
local function chestPrompt(root)
for _,part in ipairs(workspace:GetChildren())do
if part.Name=="TreasureFx"and part:IsA("BasePart")and(part.Position-root.Position).Magnitude<=14 then
local prompt=part:FindFirstChild("OpenPrompt")
if prompt and prompt:IsA("BillboardGui")then return true,part end
end
end
return false
end
local function mapKey(state)
if not cfg.HasMap(state)then return nil end
return tostring(state.Island)..":"..tostring(state.Variant)..":"..tostring(state.X)..":"..tostring(state.Y)..":"..tostring(state.Z)..":"..tostring(state.Count or 1)
end
local function planApproach(root,hum,spot)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=false
params.RespectCanCollide=true
local clearance=math.max(2,hum.HipHeight+root.Size.Y/2)
local span=math.clamp(tonumber(cfg.DigHeight)or 9,5,18)
local radius=math.clamp(tonumber(cfg.DigRadius)or 7,2,20)
local overlap=OverlapParams.new()
overlap.FilterType=Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances=params.FilterDescendantsInstances
overlap.RespectCanCollide=false
local ok,parts=pcall(workspace.GetPartBoundsInBox,workspace,CFrame.new(spot),Vector3.new(80,span*2+20,80),overlap)
if not ok then return nil,"PORTAL QUERY FAILED" end
local portals={}
for _,part in ipairs(parts)do
local node=part
while node and node~=workspace do
local name=node.Name:lower()
if name:find("portal",1,true)or name:find("teleport",1,true)then portals[#portals+1]=part;break end
node=node.Parent
end
end
local function groundAt(point,reference)
local y=reference or spot.Y
local above=reference and 3 or span
local below=reference and 4 or span
local hit=workspace:Raycast(Vector3.new(point.X,y+above,point.Z),Vector3.new(0,-above-below,0),params)
if not hit or hit.Normal.Y<0.55 or hit.Material==Enum.Material.Water or(cfg.IsSea and cfg.IsSea(hit))then return nil end
return hit.Position
end
local function safePoint(floor,height)
local point=floor+Vector3.new(0,clearance,0)
for _,part in ipairs(portals)do
if part.Parent then
local p=part.CFrame:PointToObjectSpace(point)
local half=part.Size*0.5
if math.abs(p.X)<=half.X+3 and math.abs(p.Y)<=half.Y+5 and math.abs(p.Z)<=half.Z+3 then return false end
end
end
return not workspace:Raycast(floor+Vector3.new(0,0.15,0),Vector3.new(0,height or clearance+root.Size.Y/2+1,0),params)
end
local function stableFloor(floor,height)
local footRadius=math.max(1,root.Size.X/2,root.Size.Z/2)
if not safePoint(floor,height+root.Size.Y/2+0.5)then return false end
for _,offset in ipairs({Vector3.new(footRadius,0,0),Vector3.new(-footRadius,0,0),Vector3.new(0,0,footRadius),Vector3.new(0,0,-footRadius)})do
local edge=groundAt(floor+offset,floor.Y)
if not edge or math.abs(edge.Y-floor.Y)>1.25 then return false end
end
return true
end
local targets={}
local function addTarget(point)
local floor=groundAt(point)
if floor and cfg.InRange(spot,floor+Vector3.new(0,clearance,0))and safePoint(floor)then
targets[#targets+1]=floor
end
end
addTarget(spot)
for i=0,7 do
local angle=i*math.pi/4
addTarget(spot+Vector3.new(math.cos(angle),0,math.sin(angle))*math.min(3,radius*0.5))
end
if #targets==0 then return nil,"NO SAFE GROUND IN RANGE" end
local rejected=watch.approachRejected or{}
watch.approachRejected=rejected
local tries=watch.landingFailures or 0
local short=tries>=2
local distances=short and {math.max(radius+2,9),6,4,2.5}or{math.max(radius+3,12),18,24}
local targetIndex=short and (tries-2)%#targets+1 or 1
local center=targets[targetIndex]
for offset=0,15 do
local direction=((watch.approachDirection or 1)+offset-1)%16+1
if not rejected[direction]or os.clock()>=rejected[direction]then
local angle=(direction-1)*math.pi/8
local flat=Vector3.new(math.cos(angle),0,math.sin(angle))
for _,distance in ipairs(distances)do
local previous=center
local safe=true
local steps=math.ceil(distance/2)
for i=1,steps do
local floor=groundAt(center+flat*(distance*i/steps),previous.Y)
if not floor or math.abs(floor.Y-previous.Y)>2 or not safePoint(floor)then safe=false;break end
local delta=floor-previous
if workspace:Raycast(previous+Vector3.new(0,1.1,0),delta,params)or workspace:Raycast(previous+Vector3.new(0,clearance,0),delta,params)then safe=false;break end
previous=floor
end
if safe then
for _,height in ipairs({math.max(8,clearance+4.5),math.max(4,clearance+1.25)})do
local landing=previous+Vector3.new(0,height,0)
if (short or not cfg.InRange(spot,landing))and stableFloor(previous,height)then
watch.approachDirection=direction%16+1
return {direction=direction,ground=previous,landing=landing,target=center+Vector3.new(0,clearance,0),clearance=clearance,short=short}
end
end
end
end
end
end
watch.approachDirection=((watch.approachDirection or 1)+3-1)%16+1
return nil,short and "NO CLEAR SHORT APPROACH" or "NO CLEAR LONG APPROACH"
end
local function advanceApproach(root,hum,spot,key,now)
local function reject(plan,reason)
if root==currentRoot()and hum==currentHum()then hum:MoveTo(root.Position)end
if plan then watch.approachRejected[plan.direction]=os.clock()+12 end
watch.landingFailures=(watch.landingFailures or 0)+1
watch.approach=nil
watch.approachedKey=nil
nextTravel=os.clock()+1.25
consoleWarn("[AGONY TREASURE]","Approach retry:",reason)
return false
end
local function active()
if blocked()or not ownedMovement or root~=currentRoot()or hum~=currentHum()or hum.Health<=0 then return false end
local gui=pg:FindFirstChild("TreasureDig")
if(gui and gui.Enabled)or player:GetAttribute("DiggingActive")==true then return false end
local ok,replica=pcall(dc.GetReplica,dc)
return ok and replica and replica.Data and mapKey(replica.Data.TreasureHunt)==key
end
if not active()then return false end
if mobilePause()then
if watch.approach then return reject(watch.approach,"input paused")end
return false
end
local plan=watch.approach
if plan and plan.root~=root then return reject(plan,"character changed")end
if not plan then
if now<nextTravel then return false end
if now-(watch.landingStreamAt or 0)>3 or watch.landingStreamAt==0 then
watch.landingStreamAt=now
streamAt(spot)
end
local reason
plan,reason=planApproach(root,hum,spot)
if not plan then
watch.landingFailures=(watch.landingFailures or 0)+1
if reason~=watch.landingReason then
watch.landingReason=reason
consoleWarn("[AGONY TREASURE]","Landing:",reason,"Spot:",spot,"Attempt:",watch.landingFailures)
end
say("WAITING FOR SAFE LANDING: "..tostring(reason))
nextTravel=now+math.min(3,1+watch.landingFailures*0.2)
return false
end
watch.landingReason=nil
if not moveDirect(root,CFrame.new(plan.landing))then return false end
plan.root,plan.at,plan.phase=root,os.clock(),"landing"
plan.world=player:GetAttribute("World")
local ok,replica=pcall(dc.GetReplica,dc)
plan.replicaWorld=ok and replica and replica.Data and replica.Data.Progression and replica.Data.Progression.World
watch.approach=plan
say("LANDING NEAR TREASURE")
return false
end
local function horizontal(a,b)
return Vector3.new(a.X-b.X,0,a.Z-b.Z).Magnitude
end
if plan.phase=="landing"then
local ok,replica=pcall(dc.GetReplica,dc)
local rw=ok and replica and replica.Data and replica.Data.Progression and replica.Data.Progression.World
local world=player:GetAttribute("World")
if(plan.world and world and plan.world~=world)or(plan.replicaWorld and rw and plan.replicaWorld~=rw)then return reject(plan,"portal during landing")end
if horizontal(root.Position,plan.landing)>5 then return reject(plan,"landing displaced")end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances={player.Character}
params.RespectCanCollide=true
local floor=workspace:Raycast(plan.ground+Vector3.new(0,2,0),Vector3.new(0,-4,0),params)
local validFloor=floor and floor.Normal.Y>=0.55 and floor.Material~=Enum.Material.Water and not(cfg.IsSea and cfg.IsSea(floor))and math.abs(floor.Position.Y-plan.ground.Y)<=1.25
if not validFloor then streamAt(plan.ground);return reject(plan,"landing ground missing")end
if root.Position.Y<plan.ground.Y-0.25 then
if not plan.rescued and not workspace:Raycast(plan.ground+Vector3.new(0,0.15,0),Vector3.new(0,plan.landing.Y-plan.ground.Y+root.Size.Y/2+1.5,0),params)then
plan.rescued=true
if moveDirect(root,CFrame.new(plan.landing))then plan.at=os.clock();return false end
end
return reject(plan,"below landing ground")
end
if now-plan.at>math.max(6,math.min(frameTime*8,12))then return reject(plan,"ground not confirmed")end
if now-plan.at<0.5 or hum.FloorMaterial==Enum.Material.Air or math.abs(root.Position.Y-(plan.ground.Y+plan.clearance))>1.75 or math.abs(root.AssemblyLinearVelocity.Y)>3 then return false end
watch.safeGround={position=plan.ground,world=player:GetAttribute("World"),replicaWorld=plan.replicaWorld}
plan.phase,plan.walkAt,plan.from,plan.world="walking",now,root.Position,player:GetAttribute("World")
local ok,replica=pcall(dc.GetReplica,dc)
plan.replicaWorld=ok and replica and replica.Data and replica.Data.Progression and replica.Data.Progression.World
plan.limit=now+math.clamp(horizontal(root.Position,plan.target)/math.max(hum.WalkSpeed,1)*3+2,3,12)
plan.lastMove=now
hum:MoveTo(plan.target)
say("WALKING TO TREASURE")
return false
end
local world=player:GetAttribute("World")
local ok,replica=pcall(dc.GetReplica,dc)
local rw=ok and replica and replica.Data and replica.Data.Progression and replica.Data.Progression.World
if(plan.world and world and plan.world~=world)or(plan.replicaWorld and rw and plan.replicaWorld~=rw)then return reject(plan,"portal/world changed")end
local path=Vector3.new(plan.target.X-plan.from.X,0,plan.target.Z-plan.from.Z)
local relative=Vector3.new(root.Position.X-plan.from.X,0,root.Position.Z-plan.from.Z)
local progress=path.Magnitude>0.01 and math.clamp(relative:Dot(path)/path:Dot(path),0,1)or 0
if(relative-path*progress).Magnitude>5 or root.Position.Y<math.min(plan.ground.Y,plan.target.Y-plan.clearance)-3 then return reject(plan,"walk displaced")end
if horizontal(root.Position,plan.target)<=1.5 and cfg.InRange(spot,root.Position)and hum.FloorMaterial~=Enum.Material.Air then
hum:MoveTo(root.Position)
watch.approach=nil
watch.approachedKey=key
watch.forceLanding=false
watch.landingStreamAt=0
watch.landingFailures,watch.landingReason=0,nil
spotSince=0
nextAction=os.clock()+0.25
return true
end
if now>=plan.limit then return reject(plan,"walk timed out")end
if now-plan.lastMove>=0.6 then hum:MoveTo(plan.target);plan.lastMove=now end
say("WALKING TO TREASURE")
return false
end
local function walkRecovery(root,hum,spot,key)
local function active()
if blocked()or not ownedMovement or root~=currentRoot()or hum~=currentHum()or hum.Health<=0 or mobilePause()then return false end
local gui=pg:FindFirstChild("TreasureDig")
if(gui and gui.Enabled)or player:GetAttribute("DiggingActive")==true then return false end
local ok,replica=pcall(dc.GetReplica,dc)
return ok and replica and replica.Data and mapKey(replica.Data.TreasureHunt)==key
end
if not active()then return false end
local origin=root.Position
local startWorld=player:GetAttribute("World")
local okStart,startReplica=pcall(dc.GetReplica,dc)
local startData=okStart and startReplica and startReplica.Data
local startReplicaWorld=startData and startData.Progression and startData.Progression.World
local selectedDirection,routeInvalid
local function rejectRoute(reason)
if selectedDirection and not routeInvalid then
walkRejected[selectedDirection]=true
routeInvalid=true
nextTravel=0
spotSince=0
consoleWarn("[AGONY TREASURE]","Recovery route rejected:",reason,selectedDirection)
end
if hum==currentHum()and root==currentRoot()then hum:MoveTo(root.Position)end
return false
end
local function changedWorld()
local current=player:GetAttribute("World")
if startWorld~=nil and current~=nil and current~=startWorld then return true end
local ok,replica=pcall(dc.GetReplica,dc)
local progression=ok and replica and replica.Data and replica.Data.Progression
return startReplicaWorld~=nil and progression and progression.World~=nil and progression.World~=startReplicaWorld
end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances={player.Character}
params.RespectCanCollide=true
local floor=workspace:Raycast(origin+Vector3.new(0,1,0),Vector3.new(0,-12,0),params)
if not floor or floor.Material==Enum.Material.Water then return false end
local distance=math.min(12+math.max(0,walkAttempts-1)*4,24)
local overlap=OverlapParams.new()
overlap.FilterType=Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances={player.Character}
overlap.RespectCanCollide=false
local portalParts={}
local queryOK,nearby=pcall(function()
return workspace:GetPartBoundsInBox(CFrame.new(spot),Vector3.new(68,28,68),overlap)
end)
if queryOK then
for _,part in ipairs(nearby)do
local node=part
while node and node~=workspace do
local name=node.Name:lower()
if name:find("portal",1,true)or name:find("teleport",1,true)then
portalParts[#portalParts+1]=part
break
end
node=node.Parent
end
end
end
local function crossesPortal(point)
for _,part in ipairs(portalParts)do
if part.Parent then
local p=part.CFrame:PointToObjectSpace(point)
local half=part.Size*0.5
if math.abs(p.X)<=half.X+3 and math.abs(p.Y)<=half.Y+5 and math.abs(p.Z)<=half.Z+3 then return true end
end
end
return false
end
local function safeSegment(from,to)
local displacement=to-from
if displacement.Magnitude<=2 or workspace:Raycast(from,displacement,params)or workspace:Raycast(from-Vector3.new(0,1.5,0),displacement,params)then return false end
local steps=math.max(5,math.ceil(displacement.Magnitude/1.5))
for i=1,steps do
local p=from+displacement*(i/steps)
local ground=workspace:Raycast(p+Vector3.new(0,1,0),Vector3.new(0,-12,0),params)
if crossesPortal(p)or not ground or ground.Material==Enum.Material.Water or ground.Normal.Y<0.6 or math.abs(ground.Position.Y-floor.Position.Y)>2 then return false end
end
return true
end
local destination
local center=Vector3.new(spot.X,origin.Y,spot.Z)
for offset=0,15 do
local direction=(walkDirection+offset-1)%16+1
if not walkRejected[direction]then
local angle=(direction-1)*math.pi/8
local flat=Vector3.new(math.cos(angle),0,math.sin(angle))
for _,radius in ipairs({distance,math.max(10,distance-4),9})do
local candidate=center+flat*radius
if safeSegment(origin,candidate)and safeSegment(candidate,center)then destination=candidate;selectedDirection=direction;break end
end
end
if destination then break end
end
if not destination then
if not walkRouteWarned then consoleWarn("[AGONY TREASURE]","No safe recovery route; waiting instead of entering a portal");walkRouteWarned=true end
nextWalkRecovery=os.clock()+4
beginTapCount,beginTapReadyAt=0,0
nextAction=nextWalkRecovery
return false
end
walkRouteWarned=false
walkDirection=selectedDirection%16+1
local function checkRoute(point,from)
if changedWorld()then return rejectRoute("world changed")end
local pos=root.Position
local path=Vector3.new(point.X-from.X,0,point.Z-from.Z)
local relative=Vector3.new(pos.X-from.X,0,pos.Z-from.Z)
local progress=path.Magnitude>0.01 and math.clamp(relative:Dot(path)/(path:Dot(path)),0,1)or 0
if (relative-path*progress).Magnitude>6 or math.abs(pos.Y-origin.Y)>7 then return rejectRoute("unexpected displacement")end
return true
end
local function walkTo(point)
if not active()then return false end
local from=root.Position
if not checkRoute(point,from)then return false end
hum:MoveTo(point)
local limit=os.clock()+math.clamp((root.Position-point).Magnitude/math.max(hum.WalkSpeed,1)*2+0.75,1.25,7)
repeat
if not active()then
if hum==currentHum()and root==currentRoot()then hum:MoveTo(root.Position)end
return false
end
if not checkRoute(point,from)then return false end
local delta=root.Position-point
if Vector3.new(delta.X,0,delta.Z).Magnitude<=1.25 then return true end
task.wait(0.05)
until os.clock()>=limit
if hum==currentHum()and root==currentRoot()then hum:MoveTo(root.Position)end
return false
end
local away=walkTo(destination)
if routeInvalid or not active()then return false end
local outside=not cfg.InRange(spot,root.Position)
if away and outside then
local deadline=os.clock()+math.max(1.2,math.min(frameTime*3,3.5))
local earliest=os.clock()+math.max(0.45,math.min(frameTime,1))
repeat
if not active()then return false end
if not checkRoute(destination,origin)then return false end
if os.clock()>=earliest and player:GetAttribute("AtTreasureSpot")~=true then break end
task.wait(0.05)
until os.clock()>=deadline
end
local back=active()and walkTo(Vector3.new(spot.X,origin.Y,spot.Z))
if routeInvalid or not active()then return false end
hum:MoveTo(root.Position)
if back and cfg.InRange(spot,root.Position)then
local deadline=os.clock()+math.max(1.2,math.min(frameTime*3,3.5))
local earliest=os.clock()+0.25
repeat
if not active()then return false end
if not checkRoute(Vector3.new(spot.X,origin.Y,spot.Z),destination)then return false end
if os.clock()>=earliest and player:GetAttribute("AtTreasureSpot")==true then break end
task.wait(0.05)
until os.clock()>=deadline
end
return away and outside and back and cfg.InRange(spot,root.Position)
end
function watch.safeReturn(root,hum,world,replicaWorld,now)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=false
params.RespectCanCollide=true
local clearance=math.max(2,hum.HipHeight+root.Size.Y/2)
local radius=math.max(1.25,root.Size.X/2,root.Size.Z/2)
local function floorAt(pos,above,below)
local hit=workspace:Raycast(pos+Vector3.new(0,above,0),Vector3.new(0,-above-below,0),params)
if not hit or hit.Normal.Y<0.65 or hit.Material==Enum.Material.Water or(cfg.IsSea and cfg.IsSea(hit))then return nil end
return hit.Position
end
local function safeFloor(pos,above,below)
local floor=floorAt(pos,above,below)
if not floor then return nil end
local landingHeight=math.max(6,clearance+2)
for _,offset in ipairs({Vector3.zero,Vector3.new(radius,0,0),Vector3.new(-radius,0,0),Vector3.new(0,0,radius),Vector3.new(0,0,-radius)})do
local ground=floorAt(floor+offset,1.5,1.5)
if not ground or math.abs(ground.Y-floor.Y)>0.8 then return nil end
if workspace:Raycast(ground+Vector3.new(0,0.15,0),Vector3.new(0,landingHeight+root.Size.Y/2+1,0),params)then return nil end
end
local overlap=OverlapParams.new()
overlap.FilterType=Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances=params.FilterDescendantsInstances
overlap.RespectCanCollide=false
local ok,parts=pcall(workspace.GetPartBoundsInBox,workspace,CFrame.new(floor+Vector3.new(0,landingHeight/2,0)),Vector3.new(radius*2+6,landingHeight+8,radius*2+6),overlap)
if not ok then return nil end
for _,part in ipairs(parts)do
local node=part
while node and node~=workspace do
local name=node.Name:lower()
if name:find("portal",1,true)or name:find("teleport",1,true)then return nil end
node=node.Parent
end
end
return floor,landingHeight
end
local grounded=hum.FloorMaterial~=Enum.Material.Air and hum.FloorMaterial~=Enum.Material.Water and math.abs(root.AssemblyLinearVelocity.Y)<=3
if grounded then
local floor=safeFloor(root.Position,0.5,clearance+2.5)
if floor and math.abs(root.Position.Y-floor.Y-clearance)<=1.75 then
watch.safeReturnPlan=nil
return true
end
end
if watch.safeReturnPlan then
local plan=watch.safeReturnPlan
if plan.root~=root or plan.world~=world or(replicaWorld and plan.replicaWorld and plan.replicaWorld~=replicaWorld)or root.Position.Y<plan.floor.Y-0.25 then
watch.safeReturnPlan=nil
elseif now-plan.at<math.max(4,math.min(frameTime*8,10))then
say("CONFIRMING SAFE GROUND")
return false
else
watch.safeReturnPlan=nil
end
end
if now<(watch.safeReturnAt or 0)then return false end
watch.safeReturnAt=now+2
say("FINDING SAFE GROUND")
local anchor=watch.safeGround
local references={}
if anchor and(not anchor.world or anchor.world==world)and(not anchor.replicaWorld or not replicaWorld or anchor.replicaWorld==replicaWorld)then
references[#references+1]={position=anchor.position,above=5,below=5}
end
references[#references+1]={position=root.Position,above=80,below=35}
if originWorld==world and originPosition then references[#references+1]={position=originPosition.Position,above=12,below=20}end
for _,ref in ipairs(references)do
for _,offset in ipairs({Vector3.zero,Vector3.new(4,0,0),Vector3.new(-4,0,0),Vector3.new(0,0,4),Vector3.new(0,0,-4),Vector3.new(8,0,0),Vector3.new(-8,0,0),Vector3.new(0,0,8),Vector3.new(0,0,-8)})do
local floor,height=safeFloor(ref.position+offset,ref.above,ref.below)
if floor then
if moveDirect(root,CFrame.new(floor+Vector3.new(0,height,0)))then
watch.safeReturnPlan={root=root,world=world,replicaWorld=replicaWorld,floor=floor,at=os.clock()}
watch.safeReturnAt=os.clock()+2
say("CONFIRMING SAFE GROUND")
end
return false
end
end
end
if anchor then streamAt(anchor.position)else streamAt(root.Position)end
say("WAITING FOR SAFE GROUND")
return false
end
local function directReturn()
if eggMode~="Egg"or not settingsUI.treasureEggStand then return false end
local root=currentRoot()
local destination=settingsUI.treasureEggStand(eggSelected)
if not root or not destination then return false end
say("BACK TO HATCH")
if not moveDirect(root,destination)then return false end
settingsUI.treasureHandoff=true
release(false)
reset()
return true
end
local function finish(now,state)
completedMap=digMap
completedUntil=now+3
pendingChestPoint,pendingChestAt=nil,0
chestAt=nil
chestSeen=false
returning=false
returnStarted=0
mapPendingUntil=0
nextMap=0
resetRound(nil)
say("CHECKING MAPS")
end
local function tick()
if blocked()then
if watch.approach then
local root,hum=currentRoot(),currentHum()
if ownedMovement and root and hum then hum:MoveTo(root.Position)end
watch.approach=nil
watch.approachedKey=nil
end
release(true)
if enabled then
if bossFighting or(flags.boss and bossPresent)then say("PAUSED - BOSS")
elseif hatchTradePaused()then say("PAUSED - TRADE")
elseif settingsUI.islandBuyPriority and settingsUI.islandBuyPriority()then say("PAUSED - ISLAND BUY")
elseif settingsUI.shrinePriority and settingsUI.shrinePriority()then say("PAUSED - SHRINE")
else say("PAUSED")end
end
return 0.4
end
if not game:IsLoaded()or workspace:GetAttribute("IsClientLoaded")~=true then release(false);say("WAITING FOR CLIENT");return 0.5 end
local cfgStatus,controllerStatus,dataStatus,menuStatus
cfg,cfgStatus=load("TREASURE CONFIG",{"Shared","Minigames","TreasureHuntConfig"})
if not cfg then say("WAITING FOR TREASURE MODULES");return 0.5 end
if not cfg.Enabled then release(false);reset();say("UNAVAILABLE");return 2 end
local gui=pg:FindFirstChild("TreasureDig")
local main=gui and gui:IsA("ScreenGui")and gui:FindFirstChild("Main")
local canvas=main and main:FindFirstChild("CanvasGroup")
if not(canvas and canvas:FindFirstChild("Hit")and main:FindFirstChild("Cursor"))then release(false);say("WAITING FOR NATIVE TREASURE UI");return 0.5 end
controller,controllerStatus=load("TREASURE CONTROLLER",{"Controllers","Minigames","TreasureHuntController"})
dc,dataStatus=load("PLAYER DATA",{"Controllers","Core","DataController"})
menu,menuStatus=load("MENU",{"Controllers","UI","MenuController"})
inputController=load("INPUT",{"Controllers","Core","InputController"})
if not(controller and dc and menu and inputController)then say("WAITING FOR TREASURE MODULES");return 0.5 end
local dataOK,replica=pcall(dc.GetReplica,dc)
local data=dataOK and replica and replica.Data
if type(data)~="table"or type(data.Progression)~="table"or type(data.Progression.UnlockedIslands)~="table"or type(data.Items)~="table"then release(false);say("WAITING FOR DATA");return 0.8 end
if not cfg.MapsUnlocked(data)then release(true);reset();say("UNLOCK PIRATE ISLAND");return 2 end
local state=data.TreasureHunt
local found=tonumber(state and state.Found)or 0
local now=os.clock()
local world,replicaWorld=currentWorld(data)
local hasMap=cfg.HasMap(state)
local maps=tonumber(data.Items and data.Items.Owned and data.Items.Owned[cfg.MapItem])or 0
local digging=(gui and gui:IsA("ScreenGui")and gui.Enabled)or player:GetAttribute("DiggingActive")==true
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then release(true);say("WAITING FOR CHARACTER");return 0.5 end
local increased=lastFound~=nil and found>lastFound
lastFound=found
if (increased and(ownedMovement or ownDig))or(ownDig and not hasMap and not digging)then
chestAt=chestAt or now
ownDig=false
end
if ownedMovement and not digging then
local prompt,point=chestPrompt(root)
if prompt and (point~=watch.chestRetryPoint or now>=watch.chestRetryAt)then chestAt=chestAt or now end
end
if chestAt then
if not acquire(world)then return 0.1 end
if now-chestAt>60 then
local prompt,point=chestPrompt(root)
watch.chestRetryPoint=prompt and point or pendingChestPoint
watch.chestRetryAt=now+10
consoleWarn("[AGONY TREASURE]","Chest session timed out; refreshing state")
chestAt,chestSeen,pendingChestPoint,pendingChestAt=nil,false,nil,0
resetRound(nil)
nextMap=now+1
return 0.5
end
if digging then say("FINISHING DIG");return 0.05 end
local prompt,point=chestPrompt(root)
if prompt then
chestSeen=true
local paused=mobilePause()
if paused then say(paused);return 0.2 end
say("COLLECTING CHEST")
if pendingChestPoint==point and now-pendingChestAt<math.max(2.5,frameTime*4)then return 0.2 end
if now>=nextAction then
nextAction=now+0.35
local clicked,err=nativeClick()
if clicked then
pendingChestPoint,pendingChestAt=point,now
else
say("CLICK FAILED: "..tostring(err))
if lastClickError~=err then consoleWarn("[AGONY TREASURE]",err);lastClickError=err end
end
end
return 0.05
end
if chestSeen or(not hasMap and now-chestAt>=math.max(1.5,frameTime*4))then
finish(now,state)
return 0.05
end
say("WAITING FOR CHEST")
if now-chestAt>=math.max(4,frameTime*6)and hasMap then
chestAt=nil
chestSeen=false
nextAction=0
end
return 0.1
end
if pendingChestPoint then
if not pendingChestPoint.Parent then
pendingChestPoint,pendingChestAt=nil,0
elseif now-pendingChestAt>math.max(18,frameTime*8)and not digging and not chestPrompt(root)then
consoleWarn("[AGONY TREASURE]","Previous chest cleanup reference expired")
pendingChestPoint,pendingChestAt=nil,0
elseif now-pendingChestAt>math.max(18,frameTime*8)then
consoleWarn("[AGONY TREASURE]","Expired chest reference; retrying from current replica")
pendingChestPoint,pendingChestAt=nil,0
else
say("CHEST FINISHING");return 0.1
end
end
if completedMap then
if hasMap and mapKey(state)==completedMap and now<completedUntil then return 0.1 end
completedMap=nil
end
if returning and(hasMap or maps>0 or digging)then returning=false;returnStarted=0;watch.safeReturnPlan=nil;watch.safeReturnAt=0 end
if returning then
if not acquire(world)then return 0.3 end
if eggMode=="Egg"then
if directReturn()then return 0.05 end
if returnStarted==0 then returnStarted=now end
if now-returnStarted>math.max(12,frameTime*8)then
settingsUI.treasureHandoff=true
release(false)
reset()
return 0.5
end
say("WAITING FOR EGG")
return 0.15
end
if not watch.safeReturn(root,hum,world,replicaWorld,now)then return 0.25 end
release(false)
reset()
say("CHEST COLLECTED")
return 0.5
end
if watch.mapCall and watch.mapCall.thread and coroutine.status(watch.mapCall.thread)=="dead"then watch.mapCall=nil end
if watch.mapDone then
watch.mapDone=false
closeMap()
end
if not hasMap then
if digging then say("FINISHING DIG");return 0.25 end
if watch.mapCall then
if now-watch.mapCallAt>30 and now-watch.mapWarnAt>30 then
watch.mapWarnAt=now
consoleWarn("[AGONY TREASURE]","Native map request still pending; waiting for completion")
end
say("WAITING FOR MAP RESPONSE");return 0.5
end
if mapPendingUntil>now then say("READING MAP");return 0.3 end
if maps<1 then
if originWorld then returning=true;say("NO MAPS LEFT");return 0 end
release(false);say("WAITING FOR MAP");return 1
end
if now>=nextMap then
if not acquire(world)then say("WAITING FOR MOVEMENT");return 0.3 end
if not hatchSettled(now)then say("FINISHING HATCH");return 0.3 end
local batch=type(cfg.MapAmounts)=="table"
local amount=settingsUI.selectTreasureAmount(settingsUI.treasureQuantityPreference,maps,cfg.MapAmounts)
if not batch and not watch.legacyBatchWarned then
watch.legacyBatchWarned=true
consoleWarn("[AGONY TREASURE]","Legacy server config: only 1x maps supported. Rejoin an updated server for 10x/25x.")
end
if amount<1 then return 0.5 end
local remote=batch and getRemote({"RemoteServices","TreasureHuntService","RF","UseMap"},"RemoteFunction")or nil
if batch and not remote then say("WAITING FOR MAP REMOTE");nextMap=now+3;return 0.5 end
nextMap=now+3
mapPendingUntil=now+5
say("READING "..amount.." MAPS ("..maps.." LEFT)")
watch.mapCallAt=now
local request={}
watch.mapCall=request
watch.expectedBatch=amount
watch.batchRequestedAt=now
watch.batchReportKey=nil
request.thread=task.spawn(function()
local ok,result
if batch then
ok,result=pcall(remote.InvokeServer,remote,amount)
else
ok,result=pcall(controller.UseMap,controller)
end
if watch.mapCall~=request then return end
watch.mapCall=nil
local accepted=ok and(not batch or(type(result)=="table"and not result.Error))
watch.mapDone=accepted
if not accepted then
watch.expectedBatch=nil
nextMap=os.clock()+3
mapPendingUntil=nextMap
consoleWarn("[AGONY TREASURE]","Map request failed:",not ok and tostring(result)or(type(result)=="table"and tostring(result.Error)or"NO RESPONSE"))
end
end)
end
return 0.4
end
mapPendingUntil=0
local island=cfg.Island(state.Island)
if not island then release(true);reset();say("UNKNOWN ISLAND");return 1 end
if digging and not ownDig and not ownedMovement and not watch.resumeDig then say("MANUAL DIG ACTIVE");return 0.3 end
if not acquire(world)then say("WAITING FOR MOVEMENT");return 0.3 end
watch.resumeDig=false
if not digging and not hatchSettled(now)then say("FINISHING HATCH");return 0.3 end
if blocked()then release(true);return 0.3 end
local spot=cfg.SpotOf(state)
if not spot then say("WAITING FOR SPOT");return 0.5 end
local key=mapKey(state)
if watch.batchReportKey~=key and (not watch.batchRequestedAt or now-watch.batchRequestedAt>=1)then
local actual=tonumber(state.Count)or 1
if type(cfg.CountOf)=="function"then
local ok,count=pcall(cfg.CountOf,state)
if ok and type(count)=="number"then actual=count end
end
local expected=watch.expectedBatch
if expected and actual~=expected then
consoleWarn("[AGONY TREASURE]","Requested",expected,"maps; server active count:",actual,". Existing map will be completed; no discard or duplicate request.")
else
consoleWarn("[AGONY TREASURE]","Server active map count:",actual,"Selected:",settingsUI.treasureQuantityPreference)
end
watch.batchReportKey=key
watch.expectedBatch=nil
end
if digMap~=key then
resetRound(key)
end
local worldMatches=world==island.World and(replicaWorld==nil or replicaWorld==island.World)
if syncDeadline>0 then
if worldMatches then
syncDeadline=0;beginFailures=0;nextTravel=0;spotSince=0
elseif now<syncDeadline then
say("SYNCING WORLD");return 0.25
else
syncDeadline=0;nextTravel=0;spotSince=0
end
end
if not digging and not worldMatches and beginTapCount<1 and (beginFailures>=2 or (not watch.approach and (watch.landingFailures or 0)>=4))then
if syncAttempts>=2 then
if watch.syncRetryAt==0 then watch.syncRetryAt=now+30 end
if now<watch.syncRetryAt then say("WORLD NOT SYNCED");return 1 end
syncAttempts=0
watch.syncRetryAt=0
nextTravel=0
spotSince=0
end
local target=island.World
local pos
if target=="Main"then
pos=syncAttempts==0 and Vector3.new(-183.870941,-472.063782,-1803.95874)or Vector3.new(-65.74,508.62,7073.65)
elseif target=="TimeRift"then
pos=syncAttempts==0 and Vector3.new(114.067284,504.25766,7009.61865)or Vector3.new(-52.5616074,-369.991577,-1528.7002)
end
if pos and moveDirect(root,CFrame.new(pos))then
watch.approach,watch.approachedKey=nil,nil
watch.landingFailures=0
syncAttempts=syncAttempts+1;syncDeadline=os.clock()+6;nextTravel=0;spotSince=0
say("SYNCING WORLD")
warn("[AGONY TREASURE] Direct dig did not start; world mismatch:",world,replicaWorld,target)
end
return 0.3
end
local inRange=cfg.InRange(spot,root.Position)
local mobile=treasureIsMobile()
if mobile then
if digging or mobilePause()then
watch.mobileStartAt=now
elseif watch.mobileStartAt==0 then
watch.mobileStartAt=now
elseif worldMatches and now-watch.mobileStartAt>=60 then
consoleWarn("[AGONY TREASURE]","Mobile start stalled; refreshing treasure approach")
resetSameMap(key)
watch.mobileStartAt=now
watch.forceLanding=true
end
end
local minimumY
if not digging then local _,groundY=treasureLanding(root,hum,spot);minimumY=groundY end
local grounded=hum.FloorMaterial~=Enum.Material.Air and hum.FloorMaterial~=Enum.Material.Water and math.abs(root.AssemblyLinearVelocity.Y)<=3
local belowGround=not(inRange and grounded)and(root.Position.Y<spot.Y-0.75 or(minimumY and root.Position.Y<minimumY-0.75))
if digging then
watch.approach=nil
watch.approachedKey=key
watch.forceLanding=false
if not inRange then pcall(controller.Cancel,controller);ownDig=false;nextTravel=0;nextAction=0;watch.approachedKey=nil;return 0.1 end
elseif watch.approach or watch.approachedKey~=key or not inRange or belowGround or watch.forceLanding then
spotSince=0
if not watch.approach and (not inRange or belowGround or watch.forceLanding)then watch.approachedKey=nil end
advanceApproach(root,hum,spot,key,now)
return 0.15
end
if spotSince==0 then spotSince=now end
if now<nextAction and not digging then return 0.03 end
if digging then
local ready,reason=backgroundReady()
if not ready then
lastDigAction=now;hitWaitSince=now;say(reason);return 0.25
end
beginFailures=0;syncAttempts=0;syncDeadline=0
nextWalkRecovery=0
beginTapCount,beginTapReadyAt=0,0
walkWarningPending=false
local paused=mobilePause()
if paused then
lastDigAction=now
hitWaitSince=now
if paused~="TOUCH INPUT RECOVERING"then watch.roundAt=now end
say(paused)
return 0.15
end
local main=gui and gui:FindFirstChild("Main")
local canvas=main and main:FindFirstChild("CanvasGroup")
local hit=canvas and canvas:FindFirstChild("Hit")
local cursor=main and main:FindFirstChild("Cursor")
say("DIGGING")
ownDig=true
if lastDigAction==0 then lastDigAction=now end
if hitWaitSince==0 then hitWaitSince=now end
local lowFPS=frameTime>1/24
local veryLowFPS=frameTime>=0.095
local highFPS=frameTime<=1/39.5
local settle=math.max(0.025,math.min(0.13,frameTime*1.6))
if watch.runExact(gui,root,spot,key,now,mobile)then return 0 end
if hit and cursor and hit:IsA("GuiObject")and cursor:IsA("GuiObject")then
local cursorX,centerX,widthX=cursor.Position.X.Scale,hit.Position.X.Scale,hit.Size.X.Scale
if lastBarMotionAt==0 or cursorX~=lastBarCursor or centerX~=lastBarCenter or widthX~=lastBarWidth then
lastBarMotionAt=now
lastBarCursor,lastBarCenter,lastBarWidth=cursorX,centerX,widthX
end
if mobile then
local lives=main:FindFirstChild("Lives")
local count=0
if lives then
for _,child in ipairs(lives:GetChildren())do
if child:IsA("GuiObject")and child.Visible and child.Name~="Template"and child.Name:sub(1,4)=="Life"then count=count+1 end
end
end
if watch.roundGui~=gui or watch.roundAt==0 or watch.roundLives~=count or watch.roundCenter==nil or math.abs(centerX-watch.roundCenter)>0.001 or math.abs(widthX-watch.roundWidth)>0.001 then
watch.roundGui,watch.roundAt,watch.roundLives,watch.roundCenter,watch.roundWidth=gui,now,count,centerX,widthX
elseif now-watch.roundAt>(veryLowFPS and 90 or 50)then
say("MOBILE DIG STALLED - RESTARTING")
pcall(controller.Cancel,controller)
ownDig=false
resetSameMap(key)
nextAction=os.clock()+0.8
return 0.3
end
end
local sampleAt=os.clock()
local targetChanged=observedCenter==nil or math.abs(centerX-observedCenter)>0.0001 or math.abs(widthX-observedWidth)>0.0001
if targetChanged then
observedCenter,observedWidth=centerX,widthX
targetChangedAt=sampleAt
resetMotion()
end
if motion.frame~=frameSerial then
local previous=motion.position
local dt=sampleAt-(motion.at or sampleAt)
local delta=previous and cursorX-previous or 0
local velocity=dt>0 and delta/dt or 0
local priorVelocity=motion.velocity
motion.reliable=previous~=nil and dt>=0.002 and dt<=0.18 and math.abs(delta)>0.00001 and math.abs(velocity)<=12 and priorVelocity~=nil and velocity*priorVelocity>0 and math.abs(velocity-priorVelocity)<=math.max(0.15,math.abs(velocity)*0.35)
motion.uncertainty=priorVelocity and math.abs(velocity-priorVelocity) or math.abs(velocity)
motion.velocity=velocity
motion.position,motion.at,motion.frame=cursorX,sampleAt,frameSerial
end
local minimum=math.max(0.18,tonumber(cfg.Dig and cfg.Dig.MinHitInterval)or 0.35)
if sentCursor~=nil and frameSerial~=lastHitFrame then
local age=sampleAt-(motion.sentAt or lastDigAction)
if targetChanged or math.abs(centerX-sentCenter)>0.0001 or math.abs(widthX-sentWidth)>0.0001 then
motion.roundChanged=true
end
local acknowledged=motion.roundChanged and age>=minimum and sampleAt-targetChangedAt>=settle
local retry=age>=math.max(0.85,math.min(frameTime*4,3))and math.abs(cursorX-sentCursor)>0.0001
if acknowledged or retry then
sentCursor,sentCenter,sentWidth=nil,nil,nil
motion.roundChanged=false
end
end
local fastHit=treasureIsMobile()or lowFPS
local allowNormal=(not highFPS and fastHit)or sampleAt-hitWaitSince>=0.45
local function smartWindow(position,center,width,age,velocity,uncertainty,reliable,mobile,dt,normal,share)
if width<=0 or age<0 or age>math.min(0.035,math.max(0.008,dt*0.7))then return false end
local lead=mobile and 0.025 or 0.012
local horizon=age+lead
local radius=width*(normal and 0.38 or share*0.42)
local projected=position
local margin
if reliable then
projected=position+velocity*horizon
margin=math.max(width*0.035,uncertainty*horizon+math.abs(velocity)*(mobile and 0.012 or 0.006))
if projected<0 or projected>1 then return false end
else
radius=math.min(radius,width*0.15)
margin=width*0.045+math.abs(velocity)*horizon
end
return math.abs(position-center)<=width*0.36 and math.abs(projected-center)+margin<=radius
end
local function hitWindow()
if not enabled or not alive or not gui.Enabled or not hit.Parent or not cursor.Parent or sentCursor~=nil or os.clock()<nextAction then return false end
local currentTime=os.clock()
if frameSerial==lastHitFrame or currentTime-targetChangedAt<settle then return false end
local position,center,width=cursor.Position.X.Scale,hit.Position.X.Scale,hit.Size.X.Scale
if highFPS then
if not hit.Visible or not cursor.Visible or width<=0 or math.abs(center-observedCenter)>0.0001 or math.abs(width-observedWidth)>0.0001 then return false end
if lastFrameAt==0 or currentTime-lastFrameAt>math.max(0.045,frameTime*2)then return false end
local share=math.clamp(tonumber(cfg.PerfectShare)or 0.4,0,1)
local lead=mobile and 0.018 or 0.01
local projected=motion.reliable and position+(motion.velocity or 0)*lead or position
local normal=currentTime-hitWaitSince>=0.45
return watch.hitWindow(position,projected,center,width,share,normal)
end
if motion.frame~=frameSerial then return false end
if math.abs(center-observedCenter)>0.0001 or math.abs(width-observedWidth)>0.0001 or math.abs(position-motion.position)>0.0001 then return false end
local share=math.clamp(tonumber(cfg.PerfectShare)or 0.4,0,1)
return smartWindow(position,center,width,math.max(currentTime-motion.at,currentTime-lastFrameAt),motion.velocity or 0,motion.uncertainty or 0,motion.reliable,treasureIsMobile(),frameTime,allowNormal,share)
end
if lowFPS then say(allowNormal and "DIGGING - LOW FPS"or"DIGGING - PERFECT PRIORITY")end
if frameSerial~=lastHitFrame and hitWindow()then
local clicked,err=nativeClick(hitWindow)
if clicked then
sentCursor,sentCenter,sentWidth=cursorX,centerX,widthX
lastDigAction=os.clock()
motion.sentAt,motion.roundChanged=lastDigAction,false
lastHitFrame=frameSerial
hitWaitSince=lastDigAction
nextAction=lastDigAction+((highFPS or fastHit)and minimum or math.max(minimum,0.35,math.min(frameTime*2,0.8)))
elseif err~="WAIT FOR PERFECT"then
if not treasureIsMobile()then lastDigAction=now end
nextAction=now+0.25
say(treasureIsMobile()and tostring(err)or("CLICK FAILED: "..tostring(err)))
if lastClickError~=err then consoleWarn("[AGONY TREASURE]",err);lastClickError=err end
end
end
else
say("WAITING FOR DIG BAR")
end
local restartDelay=veryLowFPS and 75 or(lowFPS and 45 or 15)
if now-lastDigAction>restartDelay and(not veryLowFPS or lastBarMotionAt==0 or now-lastBarMotionAt>restartDelay)then
say("RESTARTING DIG")
pcall(controller.Cancel,controller)
ownDig=false
lastDigAction=0
hitWaitSince=0
resetHitGuard()
nextAction=now+0.3
end
return 0
end
watch.exact=nil
hitWaitSince,lastHitFrame=0,-1
resetHitGuard()
lastBarMotionAt,lastBarCursor,lastBarCenter,lastBarWidth=0,nil,nil,nil
watch.roundAt,watch.roundGui,watch.roundCenter,watch.roundWidth,watch.roundLives=0,nil,nil,nil,nil
if not closeMap()then say("CLOSE TREASURE MAP");return 0.3 end
if not gui then say("WAITING FOR DIG UI");return 0.25 end
if not ownedMovement then return 0.1 end
if UIS:GetFocusedTextBox()then say("WAITING FOR TEXT INPUT");return 0.25 end
if inputController and type(inputController.IsWorldInputBlocked)=="function"then
local ok,locked=pcall(inputController.IsWorldInputBlocked,inputController)
if ok and locked then say("WAITING FOR GAME INPUT");return 0.25 end
end
if now-spotSince<0.2 then say("WAITING FOR SPOT");return 0.05 end
if beginTapCount<1 and beginFailures>=2 and beginFailures%3==2 then
pcall(function()player:RequestStreamAroundAsync(spot,3)end)
if blocked()then return 0.3 end
end
local paused=mobilePause()
if paused then say(paused);return 0.2 end
local ready,reason=backgroundReady()
if not ready then
if lastClickError~=reason then consoleWarn("[AGONY TREASURE]",reason);lastClickError=reason end
return 0.3
end
scanWalkWarning(os.clock())
if beginTapCount>=1 then
if now<beginTapReadyAt or now<nextWalkRecovery then return 0.1 end
local warned=walkWarningPending
walkWarningPending=false
walkAttempts=walkAttempts+1
nextWalkRecovery=now+1.5
consoleWarn("[AGONY TREASURE]",warned and "1 tap without dig; walk-up warning detected"or"1 tap without dig; repositioning")
if walkRecovery(root,hum,spot,key)then
beginTapCount,beginTapReadyAt=0,0
walkWarningPending=false
nextWalkRecovery=0
spotSince=0
nextAction=os.clock()+0.15
return 0.1
end
beginTapCount,beginTapReadyAt=0,0
walkWarningPending=false
nextWalkRecovery=math.max(nextWalkRecovery,os.clock()+1.5)
nextAction=math.max(nextAction,nextWalkRecovery)
spotSince=0
return 0.15
end
say("STARTING DIG")
local beforeInput=mouseInputSerial
local beforeAccepted=mouseAcceptedSerial
local pcMode=not treasureIsMobile()
local ok,err=false,nil
local deadline=os.clock()+math.max(10,math.min(frameTime*12,18))
local nextClick=0
local function startedDig()
return gui.Parent~=nil and(gui.Enabled or player:GetAttribute("DiggingActive")==true)
end
local function canStart()
if blocked()or not ownedMovement or gui.Parent==nil or root~=currentRoot()or hum~=currentHum()or hum.Health<=0 or startedDig()or not cfg.InRange(spot,root.Position)then return false end
if mobilePause()or not backgroundReady()or UIS:GetFocusedTextBox()then return false end
local currentOK,currentReplica=pcall(dc.GetReplica,dc)
if not currentOK or not currentReplica or not currentReplica.Data or mapKey(currentReplica.Data.TreasureHunt)~=key then return false end
if inputController and type(inputController.IsWorldInputBlocked)=="function"then
local inputOK,locked=pcall(inputController.IsWorldInputBlocked,inputController)
if not inputOK or locked then return false end
end
return true
end
repeat
if startedDig()then break end
if blocked()or not ownedMovement or root~=currentRoot()or gui.Parent==nil or not backgroundReady()then return 0.1 end
local clock=os.clock()
scanWalkWarning(clock)
if beginTapCount>=1 and clock>=beginTapReadyAt then break end
if beginTapCount<1 and clock>=nextClick and canStart()then
local sent,why=nativeClick(canStart,pcMode and beginInputFailures%2==1)
if sent then
ok=true
beginInputFailures=beginInputFailures+1
beginTapCount=beginTapCount+1
if beginTapCount>=1 then beginTapReadyAt=os.clock()+math.max(1.25,math.min(frameTime*3,3.5))end
else err=why;if not pcMode and why~="WAIT FOR PERFECT"then say("MOBILE INPUT: "..tostring(why))end end
nextClick=os.clock()+math.max(0.75,math.min(frameTime*1.25,1.5))
end
if startedDig()then break end
task.wait(0.05)
until os.clock()>=deadline and (beginTapCount<1 or os.clock()>=beginTapReadyAt)
local started=startedDig()
if started then
ownDig=true;beginFailures=0;beginInputFailures=0;beginTapCount,beginTapReadyAt=0,0;syncAttempts=0;lastDigAction=os.clock();nextAction=os.clock()+0.05;say("DIGGING")
else
ownDig=false;lastDigAction=0
local inputResult="Native input sent; dig not confirmed"
if pcMode then
if mouseAcceptedSerial>beforeAccepted then
beginInputFailures=0
inputResult="Unprocessed mouse input observed; dig not confirmed"
elseif mouseInputSerial>beforeInput then
beginInputFailures=beginInputFailures+1
inputResult="Mouse input processed by UI; dig not confirmed"
else
beginInputFailures=beginInputFailures+1
inputResult="No mouse input observed by Roblox; dig not confirmed"
end
end
if beginTapCount>=1 then beginFailures=beginFailures+1;nextWalkRecovery=0 end
nextAction=os.clock()+0.25
say(ok and("DIG RETRY "..beginFailures)or("CLICK FAILED: "..tostring(err)))
if beginFailures==1 or beginFailures%3==0 then
local r=currentRoot()
consoleWarn("[AGONY TREASURE] Begin not confirmed", "Attempt",beginFailures,"Island",state.Island,"World",world,"ReplicaWorld",replicaWorld,"TargetWorld",island.World,"AtTreasureSpot",player:GetAttribute("AtTreasureSpot"),"Distance",r and (r.Position-spot).Magnitude,"Result",ok and inputResult or tostring(err))
end
end
return 0.1
end
settingsUI.setTreasure=toggle(row,function(v)
enabled=v
backgroundRetryAt,backgroundPendingAt,backgroundMisses=0,0,0
updateTreasureCursor()
if v then reset();lastPauseReason,lastPauseLog=nil,-math.huge;watch.phase,watch.phaseAt=nil,0;nextMap=0;lastFound=nil;completedMap=nil;completedUntil=0;lastClickError=nil;say("CHECKING")else release(true);reset();completedMap=nil;say("OFF")end
end)
settingsUI.treasureIsOn=function()return enabled end
settingsUI.treasureOwnsMovement=function()return ownedMovement end
settingsUI.treasureShutdown=function()enabled=false;updateTreasureCursor();release(true);reset()end
say("OFF")
local function recoverWorker(reason)
consoleWarn("[AGONY TREASURE]",reason)
local root,hum=currentRoot(),currentHum()
local gui=pg:FindFirstChild("TreasureDig")
watch.resumeDig=enabled and (watch.resumeDig or ownDig or ownedMovement) and ((gui and gui.Enabled)or player:GetAttribute("DiggingActive")==true) or false
if ownedMovement and root and hum then pcall(hum.MoveTo,hum,root.Position)end
release(false)
chestAt,chestSeen,pendingChestPoint,pendingChestAt=nil,false,nil,0
returning,returnStarted,mapPendingUntil=false,0,0
completedMap,completedUntil=nil,0
lastFound=nil
nextMap=os.clock()+1
local previousMap,previousDirection,previousRejected=digMap,walkDirection,table.clone(walkRejected)
resetRound(previousMap)
walkDirection=previousDirection
walkRejected=previousRejected
backgroundPendingAt,backgroundRetryAt,backgroundMisses=0,0,0
if treasureIsMobile()then
clearStaleTouches(os.clock())
if touchFault then touchRetryAt=0 else autoTouchPoint,autoTouchUntil=nil,0;touchRetryAt,touchFailures=0,0 end
end
end
local function startWorker()
watch.token=watch.token+1
local token=watch.token
watch.worker=task.spawn(function()
while alive and watch.token==token do
watch.tickAt=os.clock()
local ok,delay=pcall(tick)
watch.tickAt=0
if not ok then
local recovered,err=pcall(recoverWorker,"Retrying after error: "..tostring(delay))
if not recovered then consoleWarn("[AGONY TREASURE]","Recovery error:",err);pcall(release,false)end
delay=1.5
end
task.wait(type(delay)=="number"and delay or 0.3)
end
if watch.token==token then release(false);watch.tickAt=0 end
end)
end
startWorker()
task.spawn(function()
while alive do
task.wait(5)
if not alive then break end
if watch.worker and (coroutine.status(watch.worker)=="dead"or(watch.tickAt>0 and os.clock()-watch.tickAt>90))then
local dead=coroutine.status(watch.worker)=="dead"
local cancelled=dead or pcall(task.cancel,watch.worker)
if cancelled then
watch.tickAt=0
local recovered,err=pcall(recoverWorker,dead and "Treasure worker stopped; restarting"or"Treasure worker timeout; restarting")
if not recovered then consoleWarn("[AGONY TREASURE]","Watchdog recovery error:",err);pcall(release,false)end
startWorker()
end
end
end
end)
end)()
end
on(UIS.InputBegan,function(input,processed)
if not alive or not float.Parent or not float.Visible or not window.Parent then return end
if processed or UIS:GetFocusedTextBox()then return end
if input.UserInputType==Enum.UserInputType.Keyboard and input.KeyCode==Enum.KeyCode.F then
window.Visible=not window.Visible
end
end)
local raw={
{"Basic",-0.236390397,-515.247498,-1841.3175,0.499355018,0.00032223732,0.86639744,0.0000232733873,0.99999994,-0.000385341584,-0.86639756,0.000212586252,0.499354959},
{"Spotted",-13.6560144,-507.941559,-1828.66138,0.147415817,0,-0.989074647,0,1,0,0.989074647,0,0.147415817},
{"Spiked",-22.8779564,-508.956177,-1725.27356,0.0232964158,9.83476639e-07,0.999728799,1.10268593e-06,1.00000012,-1.1920929e-06,-0.999728799,1.31130219e-06,0.0232965648},
{"Nimbus",-96.8718719,-46.3096771,-1891.33032,-0.206881285,-1.78813934e-07,0.978366196,1.78813934e-07,1.00000012,5.96046448e-08,-0.978366196,2.38418579e-07,-0.206881166},
{"Sky",-88.3189163,-46.0308952,-1903.5968,0.999982834,-1.16415322e-09,0.00586417317,3.49245965e-09,1.00000012,-4.76837158e-07,-0.00586417317,4.76837158e-07,0.999982953},
{"Pumpkin",-134.560776,886.643433,-1725.50793,0.847696662,0.00099670887,-0.530480385,-0.00312402844,0.999990463,-0.00311338902,0.530472159,0.00429654121,0.847691655},
{"Mycelium",-21.1886997,2033.01685,-1931.84265,-0.999993324,-2.32830644e-10,0.00360117853,-4.65661287e-10,0.999999881,0,-0.00360117853,-1.78813934e-07,-0.999993443},
{"Mushroom",-5.91032696,2033.37805,-1924.81177,-0.99011457,7.4505806e-09,-0.140262485,-7.4505806e-09,1.00000012,0,0.140262485,1.1920929e-07,-0.99011445},
{"Cactus",-202.506805,3633.59741,-1862.84656,-0.759568691,-2.98023224e-08,-0.650427103,2.98023224e-08,1,-1.1920929e-07,0.650427103,-5.96046448e-08,-0.759568691},
{"Geode",-67.9239044,5439.91162,-1986.91345,-0.980677366,3.27453017e-05,0.195631385,1.64583325e-05,0.99999994,-8.47578049e-05,-0.195631385,-8.01086426e-05,-0.980677426},
{"Crystal",-52.9793587,5440.48242,-1991.23962,0.998255312,-4.65661287e-08,-0.0590452254,-3.16649675e-08,0.99999994,-1.1920929e-06,0.0590452254,1.1920929e-06,0.998255193},
{"Void",-203.672256,7676.99609,-1885.18518,0.762489557,0.000960588455,0.646999776,-0.00142365694,0.999998927,0.000193119049,-0.646998942,-0.00106835365,0.762490153},
{"Volcanic",-2.34944057,11073.5557,-1913.20288,0.0544152856,9.83476639e-07,0.998518467,9.83476639e-07,1,-1.07288361e-06,-0.998518467,1.07288361e-06,0.0544153154},
{"Draconic",8.94682312,11074.249,-1905.30725,0.192451537,3.27825546e-07,0.981306434,3.27825546e-07,1,-3.57627869e-07,-0.981306434,3.57627869e-07,0.192451507},
{"Heaven",-8.44793701,15353.4189,-2107.97046,-0.995183945,0,-0.0980258286,0,1,0,0.0980258286,0,-0.995183885},
{"Grove",194.94342,508.307556,6987.04395,0.999972582,0,0.0074053728,0,1,0,-0.0074053728,0,0.999972582},
{"Rift",218.184143,508.076691,6987.04395,0.262268603,0,-0.964995027,0,1,0,0.964995027,0,0.262268603},
{"Jurassic",925.961426,901.196716,6986.03271,0.5781762,0,0.815911949,0,1,0,-0.815911949,0,0.5781762},
{"Glacier",1609.66357,1372.59839,6772.10889,-0.969689965,0,-0.244339839,0,1,0,0.244339839,0,-0.969689965},
{"Permafrost",1628.65125,1372.21265,6775.48438,0.409136504,0,0.91247344,0,1,0,-0.91247344,0,0.409136504},
{"Medieval",2515.4563,1951.02905,6854.70557,-0.717012882,0,0.697060108,0,1,0,-0.697060108,0,-0.717012882},
{"Royal",2503.81787,1951.04431,6852.85791,0.929622948,0,0.368512124,0,1,0,-0.368512124,0,0.929622948},
{"Wild West",3489.33496,2584.98877,7067.67529,-0.723264933,0,-0.690570593,0,1,0,0.690570593,0,-0.723264933},
{"Pirate",4360.36475,3319.50977,6906.94238,-0.54297924,8.94069672e-08,0.839746475,-8.94069672e-08,1.00000012,-2.38418579e-07,-0.839746475,-0,-0.542979002},
{"Steampunk",5126.72754,4134.38086,6986.91602,-0.996498227,0,-0.0836177245,0,1,0,0.0836177245,0,-0.996498227}
}
local eggs={}
for _,e in ipairs(raw)do
eggs[e[1]]=CFrame.new(
table.unpack(e,2)
)
end
local islands={
{"Spawn",Vector3.new(-183.870941,-484.063782,-1803.95874)},
{"Sky Island",Vector3.new(-19.1735229,-61.5720215,-1833.88184)},
{"Autumn Island",Vector3.new(-73.2431793,871.563477,-1716.6554)},
{"Mushroom Island",Vector3.new(-78.6024475,2011.56445,-1796.05005)},
{"Desert",Vector3.new(-104.091675,3611.55786,-1712.67017)},
{"Crystal Cave Island",Vector3.new(-19.2207546,5441.38623,-1742.79517)},
{"Shadow Realm",Vector3.new(-110.766602,7676.35059,-1727.20667)},
{"Volcano",Vector3.new(-103.694962,11018.2744,-1673.24402)},
{"Heaven",Vector3.new(-8.56820679,15310.4561,-1812.80029)},
{"World 2",Vector3.new(114.067284,492.25766,7009.61865)},
{"Prehistoric Island",Vector3.new(1063.47559,887.361938,7145.51318)},
{"Ice Age Island",Vector3.new(1588.38086,1348.20398,7122.79053)},
{"Medieval Island",Vector3.new(2416.52051,1923.57581,7291.42529)},
{"Wild West Island",Vector3.new(3446.58081,2571.17188,6927.1377),
CFrame.new(3446.58081,2571.17188,6927.1377,0.957477391,-0.070021525,0.279882163,-1.10119581e-05,0.970092058,0.242737442,-0.288508326,-0.232418686,0.928840399)},
{"Pirate Island",Vector3.new(-2.51525879,547.898193,6701.2876),CFrame.new(-2.51525879,547.898193,6701.2876,-1.00000012,0,1.62920685e-07,0,1,0,-1.62920685e-07,0,-1.00000012),true},
{"Steampunk Island",Vector3.new(29.9876671,547.898193,6690.52734),CFrame.new(29.9876671,547.898193,6690.52734,-0.950081885,0,-0.312000543,0,1,0,0.312000543,0,-0.950081885),true}
}
do
local lastStream=-math.huge
function settingsUI.christmasLanding()
local root,hum=currentRoot(),currentHum()
if not root or not hum or hum.Health<=0 then return nil end
local cf=settingsUI.christmasWorld
if os.clock()-lastStream>=3 then
lastStream=os.clock()
task.spawn(function()pcall(function()player:RequestStreamAroundAsync(cf.Position,3)end)end)
end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.RespectCanCollide=true
params.IgnoreWater=true
local overlap=OverlapParams.new()
overlap.FilterType=Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances=params.FilterDescendantsInstances
overlap.RespectCanCollide=true
local clearance=math.max(2,hum.HipHeight+root.Size.Y/2)
local radius=math.max(1.5,root.Size.X/2+0.65,root.Size.Z/2+0.65)
local height=math.max(5,clearance+root.Size.Y/2+2)
local forward=Vector3.new(cf.LookVector.X,0,cf.LookVector.Z).Unit
local right=Vector3.new(-forward.Z,0,forward.X)
local function groundAt(pos)
local hit=workspace:Raycast(Vector3.new(pos.X,cf.Position.Y+30,pos.Z),Vector3.new(0,-65,0),params)
if not hit or hit.Normal.Y<0.65 or hit.Material==Enum.Material.Water then return nil end
local name=hit.Instance.Name:lower()
if name:find("lava",1,true)or name:find("portal",1,true)then return nil end
return hit.Position
end
for _,offset in ipairs({Vector3.zero,right*5,-right*5,forward*5,-forward*5,right*10,-right*10})do
local floor=groundAt(cf.Position+offset)
if floor then
local safe=true
for _,edgeOffset in ipairs({right*radius,-right*radius,forward*radius,-forward*radius})do
local edge=groundAt(floor+edgeOffset)
if not edge or math.abs(edge.Y-floor.Y)>1.25 then safe=false;break end
end
if safe then
local parts=workspace:GetPartBoundsInBox(CFrame.new(floor+Vector3.new(0,height/2+0.3,0)),Vector3.new(radius*2,height,radius*2),overlap)
if #parts==0 then
local pos=floor+Vector3.new(0,clearance+0.15,0)
return CFrame.lookAt(pos,pos+forward)
end
end
end
end
return nil
end
function settingsUI.eventEggModel(name)
settingsUI.eventModelCache=settingsUI.eventModelCache or{}
local state=settingsUI.eventModelCache[name]or{}
settingsUI.eventModelCache[name]=state
if state.model and state.model:IsDescendantOf(workspace)and state.model:FindFirstChildWhichIsA("BasePart",true)then return state.model end
if os.clock()-(state.checkedAt or -math.huge)<1.5 then return nil end
state.checkedAt=os.clock()
local folder=workspace:FindFirstChild("Eggs")
local function matches(obj,plain)
if not obj:IsA("Model")or not obj:FindFirstChildWhichIsA("BasePart",true)then return false end
local normalized=obj.Name:lower():gsub("[^%w]","")
local keyName=name:lower()
if normalized==keyName.."egg"or(normalized==keyName and(plain or obj:FindFirstChild("Egg")))then return true end
for _,key in ipairs({"Egg","EggName","EggId","EggKey"})do
if obj:GetAttribute(key)==name then return true end
end
return false
end
local function search(root,plain)
if not root then return nil end
for _,alias in ipairs({name,name.." Egg",name.."Egg"})do
local candidate=root:FindFirstChild(alias)
if candidate and matches(candidate,plain)then return candidate end
end
for _,obj in ipairs(root:GetDescendants())do
if matches(obj,plain)then return obj end
end
end
state.model=search(folder,true)
if not state.model then
local islandsRoot=workspace:FindFirstChild("Ts2Islands")
local world=workspace:FindFirstChild("ChristmasWorld")or workspace:FindFirstChild("Christmas World")or workspace:FindFirstChild("Christmas")
or(islandsRoot and(islandsRoot:FindFirstChild("ChristmasWorld")or islandsRoot:FindFirstChild("Christmas World")or islandsRoot:FindFirstChild("Christmas")))
state.model=search(world and world:FindFirstChild("Eggs"),true)or search(world,false)
end
return state.model
end
end
local function eggStand(name)
local eventEgg=settingsUI.isEventEgg(name)
local cf=eggs[name]
local eventModel
if eventEgg then
eventModel=settingsUI.eventEggModel(name)
if not eventModel then return nil end
cf=eventModel:GetPivot()
end
if not cf then return nil end
if eventEgg or name=="Steampunk"then
local r,h=currentRoot(),currentHum()
if not r or not h then return nil end
local folder=workspace:FindFirstChild("Eggs")
local model=eventModel or(folder and(folder:FindFirstChild(name)or folder:FindFirstChild("Steampunk Egg")))
settingsUI.sideStandCache=settingsUI.sideStandCache or{}
local state=settingsUI.sideStandCache[name]
if not state then state={};settingsUI.sideStandCache[name]=state end
if not model or not model:IsA("Model")then
local now=os.clock()
if now-(state.streamAt or -math.huge)>3 then
state.streamAt=now
task.spawn(function()pcall(function()player:RequestStreamAroundAsync(cf.Position,3)end)end)
end
return nil
end
local forward=Vector3.new(cf.LookVector.X,0,cf.LookVector.Z)
if forward.Magnitude<0.1 then forward=Vector3.new(0,0,-1)end
forward=forward.Unit
local right=Vector3.new(-forward.Z,0,forward.X)
local part=model:FindFirstChild("Egg")
if part and part:IsA("Model")then part=part.PrimaryPart or part:FindFirstChildWhichIsA("BasePart",true)end
if not part or not part:IsA("BasePart")then part=model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart",true)end
local center=part and part.Position or cf.Position
local ok,actual=pcall(function()return require(RS.Modules.Client.Pets.EggIdleAnimation).GetPosition(model)end)
if ok and typeof(actual)=="Vector3"then center=actual end
local clearance=math.max(2,h.HipHeight+r.Size.Y/2)
local radius=math.max(1.5,r.Size.X/2+0.65,r.Size.Z/2+0.65)
local height=math.max(5,clearance+r.Size.Y/2+2)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character,model}or{model}
params.RespectCanCollide=true
params.IgnoreWater=true
local overlap=OverlapParams.new()
overlap.FilterType=Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances=player.Character and{player.Character}or{}
overlap.RespectCanCollide=false
local function groundAt(pos)
local hit=workspace:Raycast(Vector3.new(pos.X,(eventEgg and center.Y or cf.Position.Y)+14,pos.Z),Vector3.new(0,eventEgg and -45 or -30,0),params)
if not hit or hit.Normal.Y<0.65 or hit.Material==Enum.Material.Water then return nil end
return hit.Position
end
local function safeAt(pos)
local floor=groundAt(pos)
if not floor then return nil end
for _,offset in ipairs({right*radius,-right*radius,forward*radius,-forward*radius})do
local edge=groundAt(floor+offset)
if not edge or math.abs(edge.Y-floor.Y)>1 then return nil end
end
local boxCenter=floor+Vector3.new(0,height/2+0.3,0)
local success,parts=pcall(workspace.GetPartBoundsInBox,workspace,CFrame.new(boxCenter),Vector3.new(radius*2,height,radius*2),overlap)
if not success then return nil end
for _,obstacle in ipairs(parts)do
if obstacle.CanCollide or(obstacle:IsDescendantOf(model)and obstacle.Transparency<0.95)then return nil end
end
local landing=floor+Vector3.new(0,clearance+0.12,0)
local face=Vector3.new(center.X,landing.Y,center.Z)
if (face-landing).Magnitude<0.1 then return nil end
return CFrame.lookAt(landing,face)
end
local cached=state.stand
if cached and state.model==model and state.root==r and os.clock()-(state.checkedAt or 0)<3 then return cached end
local preferred,fallback
for _,direction in ipairs({right,-right,(right-forward*0.55).Unit,(-right-forward*0.55).Unit,(right+forward*0.55).Unit,(-right+forward*0.55).Unit})do
for _,distance in ipairs(eventEgg and{7,8,9,9.5,6,5.5}or{7,8,9,9.5,10.5,12,14,16})do
local stand=safeAt(center+direction*distance)
if stand then
if (stand.Position-center).Magnitude<10 then preferred=stand;break end
if not fallback or (stand.Position-center).Magnitude<(fallback.Position-center).Magnitude then fallback=stand end
end
end
if preferred then break end
end
local result=preferred or(not eventEgg and fallback or nil)
state.stand=result
state.model=model
state.root=r
state.checkedAt=os.clock()
return result
end
if name=="Wild West"or name=="Pirate"then return cf end
local forward=Vector3.new(
cf.LookVector.X,
0,
cf.LookVector.Z
)
if forward.Magnitude<0.1 then
forward=Vector3.new(0,0,-1)
end
forward=forward.Unit
local right=Vector3.new(
-forward.Z,
0,
forward.X
)
local pos=cf.Position
+forward*6.5
-right*2.5
+Vector3.new(0,2,0)
return CFrame.lookAt(
pos,
Vector3.new(
cf.Position.X,
pos.Y,
cf.Position.Z
)
)
end
settingsUI.treasureEggStand=eggStand
local function selectedEggName()
return eggSelected
end
local function returnToEgg()
if not eggMode or not alive then
return false
end
local requestedEgg=selectedEggName()
local ready=settingsUI.canHatchEgg(requestedEgg)
if not ready or not alive or not eggMode or requestedEgg~=selectedEggName()then return false end
local cf=eggStand(requestedEgg)
local r=currentRoot()
local h=currentHum()
if not cf
or not r
or not h
or h.Health<=0 then
return false
end
local ok,moved=pcall(settingsUI.travel,r,cf,function()return eggMode and not hatchTradePaused()and not(flags.boss and bossPresent)end,true)
return ok and moved==true
end
settingsUI.shrineReturnToEgg=returnToEgg
do
local nativeController=nil
local nextControllerLookup=0
local lastNativeAction=-math.huge
settingsUI.nativePending=false
settingsUI.nativeStopQueued=false
local function getNativeController()
if nativeController then return nativeController end
if os.clock()<nextControllerLookup then return nil end
nextControllerLookup=os.clock()+3
local controllers=RS:FindFirstChild("Controllers")
local pets=controllers and controllers:FindFirstChild("Pets")
local module=pets and pets:FindFirstChild("EggController")
if not module or not module:IsA("ModuleScript")then return nil end
local ok,controller=pcall(require,module)
if ok and type(controller)=="table"
and type(controller.ToggleAutoHatch)=="function"
and type(controller.GetAutoHatchEgg)=="function"then
nativeController=controller
end
return nativeController
end
local function controllerEgg()
local c=getNativeController()
if not c then return nil,false end
local ok,value=pcall(c.GetAutoHatchEgg,c)
if not ok then return nil,false end
if type(value)=="string"and value~=""then return value,true end
return nil,true
end
local function nativeEgg()
local attr=workspace:GetAttribute("TS2AutoOpen")
if type(attr)=="string"and attr~=""then
return attr
end
return nil
end
settingsUI.nativeAutoActive=function()
return nativeEgg()~=nil
end
settingsUI.nativeAutoEgg=nativeEgg
local watch={
event=nil,connection=nil,listening=false,
egg=nil,lastSuccessAt=0,successes=0,
lastResultAt=0,lastError=nil
}
settingsUI.hatchWatch=watch
task.spawn(function()
while alive do
local event=getRemote({
"RemoteServices","EggService","RE","EggHatchResult"
})
if event and not(event:IsA("RemoteEvent")
or event:IsA("UnreliableRemoteEvent"))then
event=nil
end
if event~=watch.event or(event and not watch.connection)then
if watch.connection then
pcall(function()watch.connection:Disconnect()end)
watch.connection=nil
end
watch.event=event
watch.listening=false
if event then
local ok,conn=pcall(function()
return event.OnClientEvent:Connect(function(packet)
if not alive or type(packet)~="table"then return end
local egg=packet.Egg
local seq=packet.Seq
local pending=settingsUI.quantityPending
if type(seq)=="number"and seq==seq and seq<math.huge and seq>=hatchSeq then
hatchSeq=math.floor(seq)+1
env.AGONY_HATCH_SEQUENCE=hatchSeq
end
if pending and not pending.result and packet.Forced~=true
and(seq==pending.seq and(egg==nil or egg==pending.egg)
or seq==nil and egg==pending.egg)then
pending.result=packet
egg=pending.egg
end
if type(egg)~="string"then return end
watch.lastResultAt=os.clock()
watch.lastResultEgg=egg
watch.lastResultSuccess=packet.Success==true
if packet.Success==true then
watch.egg=egg
watch.lastSuccessAt=os.clock()
watch.successes+=1
watch.lastError=nil
elseif packet.Error~=nil then
watch.lastError=tostring(packet.Error)
watch.lastErrorEgg=egg
end
end)
end)
if ok and conn then
watch.connection=conn
table.insert(conns,conn)
watch.listening=true
end
end
end
task.wait(3)
end
if watch.connection then
pcall(function()watch.connection:Disconnect()end)
watch.connection=nil
end
end)
settingsUI.nativeAutoBusy=function()
local c=getNativeController()
if not c or type(c.IsHatchBusy)~="function"then return false end
local ok,value=pcall(c.IsHatchBusy,c)
return ok and value==true
end
local dataModule,eggConfig,priceModule,worldModule
local lastPrereqRead,lastPrereqEgg,lastPrereqCount,lastPrereqResult=0,nil,nil,nil
settingsUI.hatchPrerequisites=function(egg,count)
count=count==8 and 8 or(count==3 and 3 or 1)
local now=os.clock()
if egg==lastPrereqEgg and count==lastPrereqCount and now-lastPrereqRead<2 then
return lastPrereqResult
end
lastPrereqRead,lastPrereqEgg,lastPrereqCount=now,egg,count
local ok,reason=pcall(function()
if not dataModule then
dataModule=require(RS.Controllers.Core.DataController)
eggConfig=require(RS.Shared.Pets.LaunchEggConfig)
priceModule=require(RS.Shared.Pets.EggPricing)
worldModule=require(RS.Shared.Progression.WorldConfig)
end
local replica=dataModule:GetReplica()
local data=replica and replica.Data
local config=eggConfig and eggConfig[egg]
if type(data)~="table"or type(config)~="table"then
return nil
end
local currency=worldModule.ForEgg(config)
local balance=worldModule.GetCoins(data,currency)
local cost=count>1 and priceModule.GetTotal(data,egg,config.Price,count)or priceModule.GetUnitPrice(data,egg,config.Price)
if type(balance)=="number"and type(cost)=="number"
and balance<cost then
return"COINS"
end
local pets=data.Pets
if type(pets)=="table"and type(pets.Owned)=="table"
and type(pets.StorageLimit)=="number"then
local owned=0
for _ in pairs(pets.Owned)do owned+=1 end
local state=settingsUI.hatchWatch
if owned>=pets.StorageLimit and state
and state.lastError=="StorageFull"
and state.lastErrorEgg==egg then
return"STORAGE"
end
end
return nil
end)
lastPrereqResult=ok and reason or nil
return lastPrereqResult
end
local pressSerial=0
local function visibleButton(btn,root)
if not btn or not btn:IsA("GuiButton")or not btn.Active then return false end
local node=btn
while node and node~=pg do
if node:IsA("GuiObject")and not node.Visible then return false end
if(node:IsA("ScreenGui")or node:IsA("BillboardGui")or node:IsA("SurfaceGui"))and not node.Enabled then return false end
if node==root then return true end
node=node.Parent
end
return false
end
local function nativeHudButton()
local gui=pg:FindFirstChild("Hatching")
local main=gui and gui:FindFirstChild("Main")
local auto=main and main:FindFirstChild("Auto")
local btn=auto and auto:FindFirstChild("Button")
if visibleButton(btn,gui)then return btn end
return nil
end
local function nativeEggButton(egg)
if workspace:GetAttribute("TS2EggMenuEgg")~=egg then return nil end
local billboard=pg:FindFirstChild("TS2_"..egg.."_EggBillboard",true)
if not billboard or not billboard:IsA("BillboardGui")or not billboard.Enabled then return nil end
local best,bestScore=nil,0
for _,obj in ipairs(billboard:GetDescendants())do
if obj:IsA("GuiButton")and visibleButton(obj,billboard)then
local score=0
local node=obj
while node and node~=billboard do
local name=string.lower(node.Name):gsub("[^%w]","")
if name=="autohatch"or name=="autoopen"or name=="autohatchbutton"then score=math.max(score,4)
elseif name=="auto"or name=="autobutton"then score=math.max(score,3)end
node=node.Parent
end
local function isAutoText(x)
if not(x:IsA("TextLabel")or x:IsA("TextButton"))then return false end
local t=string.lower(x.Text):gsub("%s+"," "):match("^%s*(.-)%s*$")
return t=="auto"or t=="auto f"or t=="auto open!"or t=="auto hatch"
end
if isAutoText(obj)then score=math.max(score,5)end
for _,child in ipairs(obj:GetDescendants())do
if isAutoText(child)then score=math.max(score,5)break end
end
if obj.Parent and obj.Parent~=billboard then
for _,child in ipairs(obj.Parent:GetChildren())do
if isAutoText(child)then score=math.max(score,4)break end
end
end
if score>bestScore then best,bestScore=obj,score end
end
end
return best
end
local function pressNativeButton(btn)
if not btn then return false end
pressSerial+=1
local serial=pressSerial
settingsUI.nativeButtonFromHub=true
local ok=false
if type(firesignal)=="function"then
ok=pcall(firesignal,btn.Activated,nil,1)
end
if not ok then
ok=pcall(function()btn:Activate()end)
end
task.delay(0.4,function()
if pressSerial==serial then settingsUI.nativeButtonFromHub=false end
end)
return ok
end
function settingsUI.selectedHatchQuantity(egg)
local count=settingsUI.isEventEgg(egg)and settingsUI.eventQuantityPreference or settingsUI.hatchQuantityPreference
return count==8 and 8 or(count==1 and 1 or 3)
end
function settingsUI.requestSelectedHatch(egg,count)
if(not eggs[egg]and not settingsUI.isEventEgg(egg))or(count~=1 and count~=3 and count~=8)then return false,"INVALID EGG OR QUANTITY"end
if settingsUI.quantityPending then return false,"WAITING FOR HATCH RESULT"end
if not watch.listening then return false,"WAITING FOR HATCH RESULTS"end
local event=getRemote({"RemoteServices","EggService","RE","EggHatchRequested"},"RemoteEvent")
if not event then return false,"EGG HATCH REQUEST REMOTE NOT FOUND"end
local seq=hatchSeq
hatchSeq+=1
env.AGONY_HATCH_SEQUENCE=hatchSeq
local pending={egg=egg,count=count,seq=seq,at=os.clock()}
settingsUI.quantityPending=pending
local ok,err=pcall(function()
event:FireServer({Egg=egg,Auto=false,Count=count,Seq=seq})
end)
if not ok then
if settingsUI.quantityPending==pending then settingsUI.quantityPending=nil end
return false,tostring(err)
end
return true
end
function settingsUI.nativeAutoStop()
local current=nativeEgg()
if not current then
settingsUI.nativePending=false
return true
end
if os.clock()-lastNativeAction<0.85 then return false end
local btn=nativeHudButton()or nativeEggButton(current)
if not btn then return false end
lastNativeAction=os.clock()
if not pressNativeButton(btn)then return false end
if nativeEgg()==nil then
settingsUI.nativePending=false
return true
end
return false
end
function settingsUI.nativeAutoStart(egg)
if type(egg)~="string"or egg==""or settingsUI.nativeStopQueued then return false end
local activeEgg=nativeEgg()
if activeEgg then return activeEgg==egg end
if os.clock()-lastNativeAction<0.85 then return false end
local btn=nativeEggButton(egg)
if not btn and workspace:GetAttribute("TS2EggMenuEgg")==egg then btn=nativeHudButton()end
if not btn then return false end
lastNativeAction=os.clock()
local ok=pressNativeButton(btn)
if ok then
settingsUI.nativePending=true
settingsUI.nativePendingAt=os.clock()
end
return ok
end
end
local function stopHatch()
settingsUI.treasureHandoff=false
eggMode=nil
eggToken+=1
eggStatus.Text="OFF"
settingsUI.nativeStopQueued=true
local stopOk,stopped=pcall(settingsUI.nativeAutoStop)
if stopOk and stopped then
settingsUI.nativeStopQueued=false
else
task.spawn(function()
for _=1,3 do
if not alive then break end
if not settingsUI.nativeAutoActive()then break end
task.wait(0.9)
if not alive or eggMode~=nil then break end
pcall(settingsUI.nativeAutoStop)
end
settingsUI.nativePending=false
settingsUI.nativeStopQueued=false
end)
end
end
local setEgg
local function startHatch(mode)
if mode~="Egg"or eggMode==mode then return end
eggMode=mode
eggToken+=1
local generation=eggToken
task.spawn(function()
local function active()
return alive and eggMode==mode and eggToken==generation
end
local target=nil
local lastStopAt=-math.huge
local lastReturnAt=-math.huge
local returnSettleUntil=0
local restartAfter=0
local lastRequestAt=-math.huge
local lastProgressAt=os.clock()
local seenSuccesses=0
local attempts=0
local wasPaused=false
local wasNative=false
local forceStop=false
local workerLastWarn=-math.huge
local function backoff()
return math.min(30,2+attempts*attempts+1)
end
local function rearm(now,delay)
restartAfter=math.max(restartAfter,now+(delay or 1.5))
forceStop=false
lastProgressAt=now
wasNative=false
end
local function tick()
local now=os.clock()
local nextEgg=eggSelected
if nextEgg~=target then
target=nextEgg
settingsUI.lastHatchConfirmed=false
returnSettleUntil=0
lastReturnAt=-math.huge
attempts=0
seenSuccesses=settingsUI.hatchWatch
and settingsUI.hatchWatch.successes or 0
rearm(now,1.4)
end
local pending=settingsUI.quantityPending
if pending then
if pending.result then
settingsUI.quantityPending=nil
local packet=pending.result
if packet.Success==true then
if attempts>0 or not settingsUI.lastHatchConfirmed then
print("[AGONY HATCH] Confirmed:",pending.egg,pending.count)
end
if pending.egg==target then
settingsUI.lastHatchConfirmed=true
attempts=0
end
else
attempts=math.min(5,attempts+1)
restartAfter=math.max(restartAfter,now+math.max(6,backoff()))
warn("[AGONY HATCH] Rejected:",pending.egg,pending.count,packet.Error or"Unknown")
end
elseif now-pending.at>=14 then
settingsUI.quantityPending=nil
attempts=math.min(5,attempts+1)
restartAfter=math.max(restartAfter,now+math.max(8,backoff()))
warn("[AGONY HATCH] No result:",pending.egg,pending.count,"Seq",pending.seq)
end
end
local allowed,islandReason=settingsUI.canHatchEgg(target)
if not active()or target~=eggSelected then return 0.5 end
local paused=not allowed or busyMovement or hatchTradePaused()
or(flags.boss and bossPresent)
local native=settingsUI.nativeAutoEgg()
if paused then
if native and now-lastStopAt>=1.5 then
lastStopAt=now
pcall(settingsUI.nativeAutoStop)
end
wasPaused=true
eggStatus.Text=not allowed and islandReason or"PAUSED (BOSS/TRADE/MOVING)"
return 0.5
end
if wasPaused then
wasPaused=false
if settingsUI.treasureHandoff then
settingsUI.treasureHandoff=false
lastProgressAt=now
returnSettleUntil=0
else
rearm(now,2.0)
end
end
if native and native~=target then
if now-lastStopAt>=1.5 then
lastStopAt=now
pcall(settingsUI.nativeAutoStop)
end
restartAfter=math.max(restartAfter,now+1.5)
eggStatus.Text="SWITCHING EGG"
return 0.5
end
if settingsUI.quantityPending then
local pending=settingsUI.quantityPending
eggStatus.Text="WAITING FOR "..pending.count.."X HATCH RESULT"
return 0.5
end
local root,hum=currentRoot(),currentHum()
local stand=eggStand(target)
if root and hum and hum.Health>0 and not stand and settingsUI.isEventEgg(target)then
local landing=settingsUI.christmasLanding()
if not settingsUI.eventEggModel(target)and landing
and(root.Position-settingsUI.christmasWorld.Position).Magnitude>100
and now-lastReturnAt>=4 then
lastReturnAt=now
pcall(settingsUI.travel,root,landing,active,false)
end
eggStatus.Text="WAITING FOR "..target.." EGG / SAFE GROUND"
return 0.8
end
if not root or not hum or hum.Health<=0 or not stand then
eggStatus.Text="WAITING FOR CHARACTER/EGG"
return 0.6
end
local displacement=root.Position-stand.Position
local horizontal=Vector3.new(displacement.X,0,displacement.Z).Magnitude
local limit=native==target and(target=="Wild West"and 12 or 18)or(target=="Wild West"and 8 or 9)
local sideEgg=settingsUI.isEventEgg(target)or target=="Steampunk"
if sideEgg then limit=1.75 end
local far=horizontal>limit or math.abs(displacement.Y)>(sideEgg and 2.5 or 14)
if far and now>=returnSettleUntil and now-lastReturnAt>=4 then
if not active()or settingsUI.islandBuyPriority()or busyMovement or hatchTradePaused()or(flags.boss and bossPresent)then return 0.5 end
if native==target and settingsUI.nativeAutoBusy()and horizontal<35 and math.abs(displacement.Y)<35 then
return 0.5
end
lastReturnAt=now
local ok,moved=pcall(settingsUI.travel,root,stand,active,false)
if ok and moved then
returnSettleUntil=now+4
rearm(now,1.5)
end
eggStatus.Text="RETURNING TO "..target
return 0.5
end
if horizontal>35 or math.abs(displacement.Y)>35 then
eggStatus.Text="WAITING TO RETURN"
return 0.5
end
local watch=settingsUI.hatchWatch
if watch and watch.successes~=seenSuccesses then
seenSuccesses=watch.successes
if watch.egg==target and watch.lastSuccessAt>lastProgressAt then
lastProgressAt=watch.lastSuccessAt
attempts=0
forceStop=false
end
end
local count=settingsUI.selectedHatchQuantity(target)
local blocked=settingsUI.hatchPrerequisites(target,count)
if not active()or settingsUI.islandBuyPriority()or busyMovement or hatchTradePaused()or(flags.boss and bossPresent)then return 0.25 end
if blocked then
if native==target then lastProgressAt=now end
eggStatus.Text=blocked=="COINS"
and"WAITING FOR COINS"or"STORAGE FULL"
return 1.0
end
local holdUntil=workspace:GetAttribute("TS2AutoOpenHeldUntil")
local gameHolding=type(holdUntil)=="number"
and workspace:GetServerTimeNow()<holdUntil
local gameSaving=workspace:GetAttribute("PersistenceCritical")==true
if gameHolding or gameSaving then
lastProgressAt=now
eggStatus.Text=gameSaving and"WAITING FOR SERVER"
or"WAITING FOR HATCH HOLD"
return 0.8
end
if native then
if now-lastStopAt>=1.5 then
lastStopAt=now
pcall(settingsUI.nativeAutoStop)
end
eggStatus.Text="SWITCHING TO FIXED QUANTITY"
return 0.5
end
if not watch or not watch.listening then
eggStatus.Text="WAITING FOR HATCH RESULTS"
return 1
end
local pending=settingsUI.quantityPending
if pending then
eggStatus.Text="WAITING FOR "..pending.count.."X HATCH RESULT"
return 0.5
end
if settingsUI.nativeStopQueued or settingsUI.nativeAutoBusy()then
eggStatus.Text="FINISHING PREVIOUS HATCH"
return 0.65
end
if far then eggStatus.Text="RETURNING TO "..target;return 0.5 end
if now<restartAfter then eggStatus.Text="WAITING TO RETRY";return 0.5 end
if settingsUI.isEventEgg(target)and settingsUI.eventDeleteReady and not settingsUI.eventDeleteReady(target)then
eggStatus.Text="WAITING FOR AUTO DELETE FILTER"
return 0.5
end
if not active()or eggSelected~=target then return 0.25 end
if now-lastRequestAt>=2.5 then
lastRequestAt=now
local ok,reason=settingsUI.requestSelectedHatch(target,count)
if ok then
eggStatus.Text="WAITING FOR "..count.."X HATCH RESULT"
else
eggStatus.Text=tostring(reason or"HATCH REQUEST FAILED")
if now-workerLastWarn>=15 then
workerLastWarn=now
warn("[AGONY HATCH]",target,count,eggStatus.Text)
end
end
end
return 0.5
end
while active()do
local ok,interval=pcall(tick)
if not ok then
local now=os.clock()
if now-workerLastWarn>=15 then
workerLastWarn=now
warn("[AGONY AUTO HATCH] Watchdog recovered:",
tostring(interval):sub(1,180))
end
interval=1.0
end
task.wait(type(interval)=="number"and interval or 0.5)
end
end)
end
setEgg=toggle(eggRow,function(v)
if not v then
if eggMode=="Egg"and not settingsUI.isEventEgg(eggSelected)then stopHatch()end
settingsUI.refreshEventHatch()
return
end
if eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)then stopHatch()end
eggSelected=settingsUI.normalHatchEgg
if setters.chest then setters.chest(false)end
startHatch("Egg")
settingsUI.refreshEventHatch()
end)
settingsUI.setEventHatch=function(v)
if not v then
if eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)then
stopHatch()
eggSelected=settingsUI.normalHatchEgg
end
else
if not(eggMode=="Egg"and settingsUI.isEventEgg(eggSelected))then
setEgg(false)
eggSelected=settingsUI.eventHatchEgg
if setters.chest then setters.chest(false)end
startHatch("Egg")
end
end
settingsUI.refreshEventHatch()
if configStateChanged then configStateChanged()end
end
do
local originals=setmetatable({},{__mode="k"})
local watches=setmetatable({},{__mode="k"})
local bossFx=nil
local bossNumberOriginal=nil
local bossNumberReplacement=nil
local function suppressBossNumber()
if not alive or not hideDamageEnabled or bossNumberOriginal then return end
local mods=RS:FindFirstChild("Modules")
local client=mods and mods:FindFirstChild("Client")
local gameModules=client and client:FindFirstChild("Game")
local module=gameModules and gameModules:FindFirstChild("BlazingSovereignBossFx")
if not(module and module:IsA("ModuleScript"))then return end
local ok,fx=pcall(require,module)
if not ok or type(fx)~="table"or type(fx.Number)~="function"then return end
local original=fx.Number
local replacement=function()end
local patched=pcall(function()fx.Number=replacement end)
if patched and fx.Number==replacement then
bossFx=fx
bossNumberOriginal=original
bossNumberReplacement=replacement
end
end
local function restoreBossNumber()
if bossFx and bossNumberOriginal then
pcall(function()
if bossFx.Number==bossNumberReplacement then
bossFx.Number=bossNumberOriginal
end
end)
end
bossFx,bossNumberOriginal,bossNumberReplacement=nil,nil,nil
end
local function inHub(obj)
return obj:IsDescendantOf(screen)or obj:IsDescendantOf(floating)
end
local function context(obj)
local ancestor=obj.Parent
local billboard=false
local named=false
local camera=workspace.CurrentCamera
local underCamera=camera~=nil and obj:IsDescendantOf(camera)
for _=1,9 do
if not ancestor then break end
if ancestor:IsA("BillboardGui")or ancestor:IsA("SurfaceGui")then
billboard=true
end
local name=ancestor.Name:lower()
if name:find("damage",1,true)
or name:find("critical",1,true)
or name:find("critpopup",1,true)
or name:find("hitnumber",1,true)
or name:find("floatingnumber",1,true)
or name:find("damagepop",1,true)
or name:find("dmg",1,true)then
named=true
end
if ancestor:IsA("ScreenGui")then break end
ancestor=ancestor.Parent
end
return billboard,named,underCamera
end
local function isDamagePopup(obj)
if not(obj:IsA("TextLabel")or obj:IsA("TextButton"))
or inHub(obj)then return false end
local name=obj.Name:lower()
if name:find("damagenumber",1,true)
or name:find("critpopup",1,true)
or name:find("damagepopup",1,true)
or name:find("hitnumber",1,true)then
return true
end
local str=tostring(obj.Text or""):gsub("<[^>]*>","")
:gsub("^%s+",""):gsub("%s+$",""):upper()
if str==""then return false end
local billboard,named,underCamera=context(obj)
if str:match("^CRIT[%s!%+%-%d.,X]*$")then return true end
if not(billboard or named or underCamera)then return false end
local compact=str:gsub("%s+","")
if compact:find("CRIT",1,true)then return true end
if compact:match("^[%+%-]%d[%d,.]*[%a]*$")then return true end
if compact:match("^%d[%d,.]*DAMAGE$")then return true end
if named and compact:match("^%d[%d,.]*[%a]*$")then return true end
if underCamera and billboard
and compact:match("^%d[%d,.]*[KMBTQ][%a]*$")then return true end
return false
end
local function restoreLabel(obj)
local saved=originals[obj]
if not saved then return end
originals[obj]=nil
if saved.guard then pcall(function()saved.guard:Disconnect()end)end
pcall(function()if obj.Parent then obj.Visible=saved.visible end end)
end
local function mask(obj)
if not alive or not hideDamageEnabled or not obj.Parent
or not isDamagePopup(obj)then return end
local saved=originals[obj]
if saved then
if obj.Visible then obj.Visible=false end
return
end
saved={visible=obj.Visible}
originals[obj]=saved
saved.guard=obj:GetPropertyChangedSignal("Visible"):Connect(function()
if not alive or not hideDamageEnabled then
restoreLabel(obj)
elseif obj.Visible then
obj.Visible=false
end
end)
obj.Visible=false
end
local function likelyCandidate(obj)
if inHub(obj)then return false end
local billboard,named,underCamera=context(obj)
return billboard or named or underCamera or isDamagePopup(obj)
end
local function inspect(obj)
if not alive or not hideDamageEnabled then return end
if not(obj:IsA("TextLabel")or obj:IsA("TextButton"))then return end
if not likelyCandidate(obj)then return end
if not watches[obj]then
watches[obj]=obj:GetPropertyChangedSignal("Text"):Connect(function()
if not alive or not hideDamageEnabled then return end
if isDamagePopup(obj)then mask(obj)else restoreLabel(obj)end
end)
end
if isDamagePopup(obj)then mask(obj)else restoreLabel(obj)end
end
local function visitNew(obj)
if not hideDamageEnabled then return end
if obj:IsA("TextLabel")or obj:IsA("TextButton")then
inspect(obj)
task.defer(function()
if alive and hideDamageEnabled and obj.Parent then inspect(obj)end
end)
elseif obj:IsA("BillboardGui")or obj:IsA("SurfaceGui")then
for _,child in ipairs(obj:GetDescendants())do inspect(child)end
elseif obj.Name=="BlazingSovereignBossFx"and obj:IsA("ModuleScript")then
task.defer(suppressBossNumber)
end
end
local function clearVisualWatchers()
for obj in pairs(originals)do restoreLabel(obj)end
for obj,connection in pairs(watches)do
pcall(function()connection:Disconnect()end)
watches[obj]=nil
end
end
setHideDamage=toggle(hideDamageRow,function(enabled)
hideDamageEnabled=enabled
if enabled then
suppressBossNumber()
for _,root in ipairs({pg,workspace.CurrentCamera})do
if root then
for _,item in ipairs(root:GetDescendants())do inspect(item)end
end
end
else
restoreBossNumber()
clearVisualWatchers()
end
end)
on(pg.DescendantAdded,visitNew)
on(workspace.DescendantAdded,visitNew)
on(RS.DescendantAdded,function(obj)
if hideDamageEnabled and obj.Name=="BlazingSovereignBossFx"then
task.defer(suppressBossNumber)
end
end)
settingsUI.restoreDamagePopups=function()
hideDamageEnabled=false
restoreBossNumber()
clearVisualWatchers()
end
end
do
local originals=setmetatable({},{__mode="k"})
local watches=setmetatable({},{__mode="k"})
local function inHub(obj)
return obj:IsDescendantOf(screen)or obj:IsDescendantOf(floating)
end
local function context(obj)
local ancestor=obj.Parent
local billboard=false
local named=false
local camera=workspace.CurrentCamera
local underCamera=camera~=nil and obj:IsDescendantOf(camera)
for _=1,9 do
if not ancestor then break end
if ancestor:IsA("BillboardGui")or ancestor:IsA("SurfaceGui")then
billboard=true
end
local name=ancestor.Name:lower()
if name:find("tap",1,true)
or name:find("reward",1,true)
or name:find("popup",1,true)
or name:find("floating",1,true)
or name:find("gain",1,true)
or name:find("collect",1,true)
or name:find("number",1,true)then
named=true
end
if ancestor:IsA("ScreenGui")then break end
ancestor=ancestor.Parent
end
return billboard,named,underCamera
end
local function isTapPopup(obj)
if not(obj:IsA("TextLabel")or obj:IsA("TextButton"))or inHub(obj)then return false end
local name=obj.Name:lower()
if name:find("tappopup",1,true)
or name:find("tapnumber",1,true)
or name:find("rewardpopup",1,true)
or name:find("floatingnumber",1,true)then
return true
end
local str=tostring(obj.Text or""):gsub("<[^>]*>","")
:gsub("^%s+",""):gsub("%s+$","")
if str==""then return false end
local billboard,named,underCamera=context(obj)
if not(billboard or named or underCamera)then return false end
local compact=str:upper():gsub("%s+","")
if compact:find("CRIT",1,true)or compact:find("DAMAGE",1,true)then return false end
if compact:match("^%+%d[%d,.]*[%a]+$")then return true end
if compact:match("^%+%d[%d,.]*$")and(billboard or underCamera or named)then return true end
return false
end
local function restoreLabel(obj)
local saved=originals[obj]
if not saved then return end
originals[obj]=nil
if saved.guard then pcall(function()saved.guard:Disconnect()end)end
pcall(function()if obj.Parent then obj.Visible=saved.visible end end)
end
local function mask(obj)
if not alive or not hideTapEnabled or not obj.Parent or not isTapPopup(obj)then return end
local saved=originals[obj]
if saved then
if obj.Visible then obj.Visible=false end
return
end
saved={visible=obj.Visible}
originals[obj]=saved
saved.guard=obj:GetPropertyChangedSignal("Visible"):Connect(function()
if not alive or not hideTapEnabled then
restoreLabel(obj)
elseif obj.Visible then
obj.Visible=false
end
end)
obj.Visible=false
end
local function likelyCandidate(obj)
if inHub(obj)then return false end
local billboard,named,underCamera=context(obj)
return billboard or named or underCamera or isTapPopup(obj)
end
local function inspect(obj)
if not alive or not hideTapEnabled then return end
if not(obj:IsA("TextLabel")or obj:IsA("TextButton"))then return end
if not likelyCandidate(obj)then return end
if not watches[obj]then
watches[obj]=obj:GetPropertyChangedSignal("Text"):Connect(function()
if not alive or not hideTapEnabled then return end
if isTapPopup(obj)then mask(obj)else restoreLabel(obj)end
end)
end
if isTapPopup(obj)then mask(obj)else restoreLabel(obj)end
end
local function visitNew(obj)
if not hideTapEnabled then return end
if obj:IsA("TextLabel")or obj:IsA("TextButton")then
inspect(obj)
task.defer(function()
if alive and hideTapEnabled and obj.Parent then inspect(obj)end
end)
elseif obj:IsA("BillboardGui")or obj:IsA("SurfaceGui")then
for _,child in ipairs(obj:GetDescendants())do inspect(child)end
end
end
local function clearVisualWatchers()
for obj in pairs(originals)do restoreLabel(obj)end
for obj,connection in pairs(watches)do
pcall(function()connection:Disconnect()end)
watches[obj]=nil
end
end
setHideTap=toggle(hideTapRow,function(enabled)
hideTapEnabled=enabled
if enabled then
for _,root in ipairs({pg,workspace.CurrentCamera})do
if root then
for _,item in ipairs(root:GetDescendants())do inspect(item)end
end
end
else
clearVisualWatchers()
end
end)
on(pg.DescendantAdded,visitNew)
on(workspace.DescendantAdded,visitNew)
settingsUI.restoreTapPopups=function()
hideTapEnabled=false
clearVisualWatchers()
end
end
do
local watchedHatch=nil
local watchedConnections={}
local savedVisible=setmetatable({},{__mode="k"})
local hiding=false
local function disconnectAll()
for _,c in ipairs(watchedConnections)do
pcall(function()c:Disconnect()end)
end
table.clear(watchedConnections)
end
local function secretActive(gui)
return gui and gui:GetAttribute("TS2SecretHatchActive")==true
end
local function restoreGuiObject(obj)
local saved=savedVisible[obj]
if saved==nil or not obj or not obj.Parent then return end
hiding=true
pcall(function()
obj.Visible=saved
end)
hiding=false
savedVisible[obj]=nil
end
local function restoreAll()
for obj,_ in pairs(savedVisible)do
restoreGuiObject(obj)
end
end
local function clearWatch()
disconnectAll()
restoreAll()
watchedHatch=nil
end
local function shouldHideObject(obj)
if not obj or not obj.Parent then return false end
if not obj:IsDescendantOf(pg)then return false end
if not obj:IsA("GuiObject")then return false end
if obj:IsA("UIListLayout")or obj:IsA("UIPadding")or obj:IsA("UIGridLayout")
or obj:IsA("UIAspectRatioConstraint")or obj:IsA("UISizeConstraint")
or obj:IsA("UITextSizeConstraint")then
return false
end
return true
end
local function hideGuiObject(obj)
if not shouldHideObject(obj)then return end
if savedVisible[obj]==nil then
local ok,current=pcall(function()return obj.Visible end)
if ok then savedVisible[obj]=current end
end
local ok,current=pcall(function()return obj.Visible end)
if ok and current then
hiding=true
pcall(function()obj.Visible=false end)
hiding=false
end
end
local function applyHide(gui)
if not gui or not gui.Parent then return end
for _,obj in ipairs(gui:GetDescendants())do
hideGuiObject(obj)
end
for _,obj in ipairs(gui:GetChildren())do
hideGuiObject(obj)
end
end
local function bindGui(gui)
if watchedHatch==gui then return end
clearWatch()
watchedHatch=gui
table.insert(watchedConnections,gui:GetAttributeChangedSignal("TS2SecretHatchActive"):Connect(function()
task.defer(function()
if not watchedHatch or watchedHatch~=gui then return end
if secretActive(gui)then
restoreAll()
elseif hideEggEnabled then
applyHide(gui)
end
end)
end))
table.insert(watchedConnections,gui.ChildAdded:Connect(function(child)
if not hideEggEnabled or secretActive(gui)then return end
task.defer(function()
hideGuiObject(child)
if child and child.Parent then
for _,obj in ipairs(child:GetDescendants())do
hideGuiObject(obj)
end
end
end)
end))
table.insert(watchedConnections,gui.DescendantAdded:Connect(function(desc)
if not hideEggEnabled or secretActive(gui)then return end
task.defer(function()hideGuiObject(desc)end)
end))
table.insert(watchedConnections,gui.AncestryChanged:Connect(function(_,parent)
if parent==nil then
clearWatch()
end
end))
end
local function pickHatchGui()
local hatch=pg:FindFirstChild("HatchScreen")
if hatch and hatch:IsA("ScreenGui")then
return hatch
end
return nil
end
local watchedOpening=nil
local openingRecords={}
local openingRootConnections={}
local openingChanging=false
local openingSecretRestored=false
local function restoreOpening()
openingChanging=true
for frame,record in pairs(openingRecords)do
if frame and frame.Parent and record.original~=nil then
pcall(function()frame.Visible=record.original end)
end
end
openingChanging=false
end
local function clearOpening()
restoreOpening()
for frame,record in pairs(openingRecords)do
for _,connection in ipairs(record.connections)do
pcall(function()connection:Disconnect()end)
end
openingRecords[frame]=nil
end
for _,connection in ipairs(openingRootConnections)do
pcall(function()connection:Disconnect()end)
end
table.clear(openingRootConnections)
watchedOpening=nil
openingSecretRestored=false
end
local function watchOpeningFrame(frame)
if not frame or not frame:IsA("GuiObject")or openingRecords[frame]then
return
end
if not frame.Name:match("^Hatch_[123]$")then
return
end
local record={original=frame.Visible,connections={}}
openingRecords[frame]=record
table.insert(record.connections,
frame:GetPropertyChangedSignal("Visible"):Connect(function()
if openingChanging or not alive or not hideEggEnabled then return end
local hatch=pickHatchGui()
if secretActive(hatch)then return end
if frame.Visible then
openingChanging=true
pcall(function()frame.Visible=false end)
openingChanging=false
end
end))
table.insert(record.connections,
frame.AncestryChanged:Connect(function()
if watchedOpening and frame:IsDescendantOf(watchedOpening)then return end
local old=openingRecords[frame]
if not old then return end
for _,connection in ipairs(old.connections)do
pcall(function()connection:Disconnect()end)
end
openingRecords[frame]=nil
end))
end
local function hideOpeningFrame(frame)
if not frame or not frame:IsA("GuiObject")then return end
watchOpeningFrame(frame)
if frame.Visible then
openingChanging=true
pcall(function()frame.Visible=false end)
openingChanging=false
end
end
local function refreshOpening(secret)
local opening=pg:FindFirstChild("Egg Opening Stuff")
or pg:FindFirstChild("Egg Opening Stuff",true)
if not opening or not opening.Parent then
if watchedOpening then clearOpening()end
return
end
if watchedOpening~=opening then
clearOpening()
watchedOpening=opening
table.insert(openingRootConnections,
opening.DescendantAdded:Connect(function(obj)
if not alive or not hideEggEnabled or secretActive(pickHatchGui())then return end
if obj:IsA("GuiObject")and obj.Name:match("^Hatch_[123]$")then
hideOpeningFrame(obj)
end
end))
end
if secret then
if not openingSecretRestored then
restoreOpening()
openingSecretRestored=true
end
return
end
openingSecretRestored=false
for i=1,3 do
local frame=opening:FindFirstChild("Hatch_"..i,true)
if frame then hideOpeningFrame(frame)end
end
end
local HIDDEN_SEQUENCE=NumberSequence.new(1)
local savedCameraVisuals=setmetatable({},{__mode="k"})
local desiredCameraVisuals=setmetatable({},{__mode="k"})
local cameraVisualConnections=setmetatable({},{__mode="k"})
local cameraVisualWriting=setmetatable({},{__mode="k"})
local watchedEggCamera=nil
local eggCameraAddedConnection=nil
local function disconnectVisualGuards(obj)
local connections=cameraVisualConnections[obj]
if connections then
for _,conn in pairs(connections)do
pcall(function()conn:Disconnect()end)
end
cameraVisualConnections[obj]=nil
end
desiredCameraVisuals[obj]=nil
cameraVisualWriting[obj]=nil
end
local function changeCameraVisual(obj,property,value)
if not obj or not obj.Parent then return end
local record=savedCameraVisuals[obj]
if not record then
record={}
savedCameraVisuals[obj]=record
end
if record[property]==nil then
local ok,original=pcall(function()return obj[property]end)
if not ok then return end
record[property]={original}
end
local desired=desiredCameraVisuals[obj]
if not desired then
desired={}
desiredCameraVisuals[obj]=desired
end
desired[property]=value
local links=cameraVisualConnections[obj]
if not links then
links={}
cameraVisualConnections[obj]=links
end
if not links[property]then
local ok,signal=pcall(function()
return obj:GetPropertyChangedSignal(property)
end)
if ok and signal then
links[property]=signal:Connect(function()
if cameraVisualWriting[obj]or not alive or not hideEggEnabled
or secretActive(pickHatchGui())then return end
local props=desiredCameraVisuals[obj]
local target=props and props[property]
if target==nil or not obj.Parent then return end
cameraVisualWriting[obj]=true
pcall(function()obj[property]=target end)
cameraVisualWriting[obj]=nil
end)
end
end
local ok,current=pcall(function()return obj[property]end)
if ok and current~=value then
cameraVisualWriting[obj]=true
pcall(function()obj[property]=value end)
cameraVisualWriting[obj]=nil
end
end
local function restoreCameraEggs()
for obj,record in pairs(savedCameraVisuals)do
disconnectVisualGuards(obj)
if obj and obj.Parent then
for property,boxed in pairs(record)do
pcall(function()obj[property]=boxed[1]end)
end
end
savedCameraVisuals[obj]=nil
end
end
local function hideCameraVisual(obj)
if not obj or not obj.Parent then return end
if obj:IsA("BasePart")then
changeCameraVisual(obj,"LocalTransparencyModifier",1)
changeCameraVisual(obj,"Transparency",1)
elseif obj:IsA("Decal")or obj:IsA("Texture")then
changeCameraVisual(obj,"Transparency",1)
elseif obj:IsA("ParticleEmitter")then
local firstHide=savedCameraVisuals[obj]==nil
changeCameraVisual(obj,"Transparency",HIDDEN_SEQUENCE)
changeCameraVisual(obj,"Enabled",false)
if firstHide then pcall(function()obj:Clear()end)end
elseif obj:IsA("Beam")or obj:IsA("Trail")then
local firstHide=savedCameraVisuals[obj]==nil
changeCameraVisual(obj,"Transparency",HIDDEN_SEQUENCE)
changeCameraVisual(obj,"Enabled",false)
if firstHide and obj:IsA("Trail")then
pcall(function()obj:Clear()end)
end
elseif obj:IsA("Fire")or obj:IsA("Smoke")or obj:IsA("Sparkles")
or obj:IsA("Light")or obj:IsA("Highlight")then
changeCameraVisual(obj,"Enabled",false)
elseif obj:IsA("BillboardGui")or obj:IsA("SurfaceGui")then
changeCameraVisual(obj,"Enabled",false)
elseif obj:IsA("GuiObject")then
changeCameraVisual(obj,"Visible",false)
elseif obj:IsA("PostEffect")then
changeCameraVisual(obj,"Enabled",false)
end
end
local function isNormalHatchRoot(obj)
if not obj or type(obj.Name)~="string"then return false end
local name=obj.Name
return name:sub(1,8)=="TS2Hatch"
or name:match("^TS2PetGain_%d+$")~=nil
end
local function applyCameraVisualTree(root)
hideCameraVisual(root)
for _,desc in ipairs(root:GetDescendants())do
hideCameraVisual(desc)
end
end
local function normalHatchOwner(obj,camera)
local current=obj
while current and current.Parent~=camera do
current=current.Parent
end
if current and current.Parent==camera and isNormalHatchRoot(current)then
return current
end
return nil
end
local function stopCameraWatcher()
if eggCameraAddedConnection then
pcall(function()eggCameraAddedConnection:Disconnect()end)
eggCameraAddedConnection=nil
end
watchedEggCamera=nil
restoreCameraEggs()
end
local function watchEggCamera(camera)
if watchedEggCamera==camera then return end
stopCameraWatcher()
watchedEggCamera=camera
if not camera then return end
eggCameraAddedConnection=camera.DescendantAdded:Connect(function(obj)
if not alive or not hideEggEnabled or secretActive(pickHatchGui())then
return
end
local owner=normalHatchOwner(obj,camera)
if not owner then return end
if obj==owner then
applyCameraVisualTree(owner)
else
hideCameraVisual(obj)
end
end)
end
local function refreshCameraEggs(secret)
if not alive or not hideEggEnabled then
stopCameraWatcher()
return
end
if secret then
restoreCameraEggs()
return
end
local camera=workspace.CurrentCamera
if watchedEggCamera~=camera then
watchEggCamera(camera)
end
if not camera then return end
for _,child in ipairs(camera:GetChildren())do
if isNormalHatchRoot(child)then
if child:IsA("PostEffect")then
changeCameraVisual(child,"Enabled",false)
else
applyCameraVisualTree(child)
end
end
end
end
local function refresh()
local hatch=pickHatchGui()
if not alive or not hideEggEnabled then
if watchedHatch then clearWatch()end
if watchedOpening then clearOpening()end
stopCameraWatcher()
return
end
if hatch then
if watchedHatch~=hatch then bindGui(hatch)end
if secretActive(hatch)then
restoreAll()
else
applyHide(hatch)
end
elseif watchedHatch then
clearWatch()
end
local isSecret=secretActive(hatch)
refreshOpening(isSecret)
refreshCameraEggs(isSecret)
end
setHideEgg=toggle(hideEggRow,function(value)
hideEggEnabled=value
refresh()
if not value then
clearWatch()
end
end)
on(pg.ChildAdded,function(child)
if(child.Name=="HatchScreen"or child.Name=="Egg Opening Stuff")
and hideEggEnabled then
task.defer(refresh)
end
end)
task.spawn(function()
while alive do
refresh()
task.wait(hideEggEnabled and 0.12 or 0.75)
end
clearWatch()
end)
settingsUI.restoreEggView=function()
clearWatch()
clearOpening()
stopCameraWatcher()
end
end
do
local reveal=settingsUI.reveal
local autoHold,autoSkip=false,false
local holding=false
local holdMethod,holdPoint,startedAt
local nextHoldAt=0
local inputIndex=1
local lastSkipAt=0
local rendered=nil
local cutscenes=nil
local cinematicOwner=nil
local cinematicOriginalPlay=nil
local cinematicReplacement=nil
local removeQueued=false
local watchedHatchScreens=setmetatable({},{__mode="k"})
local lastModuleLookup=-math.huge
local touchId=938512
local lastPromptScan=-math.huge
local cachedPrompt=nil
local lastSkipTarget=nil
local skipRequestSent=false
local inputMethods=UIS.TouchEnabled
and{"virtualuser","touch","virtualinput","mouse","newvirtual"}
or{"mouse","newvirtual","virtualinput","virtualuser","touch"}
local function status(value)
if alive and reveal.status and reveal.status.Text~=value then
reveal.status.Text=value
end
end
local function getRenderer()
if rendered and cutscenes then return end
if os.clock()-lastModuleLookup<3 then return end
lastModuleLookup=os.clock()
local mods=RS:FindFirstChild("Modules")
local client=mods and mods:FindFirstChild("Client")
local pets=client and client:FindFirstChild("Pets")
if not pets then return end
for _,item in ipairs({
{"SecretHatchRenderer","renderer"},
{"SecretHatchCutscenes","cutscenes"}
})do
local module=pets:FindFirstChild(item[1])
if module and module:IsA("ModuleScript")then
local ok,api=pcall(require,module)
if ok and type(api)=="table"then
if item[2]=="renderer"then rendered=api
else cutscenes=api end
end
end
end
end
local function playing(api)
if not api or type(api.IsPlaying)~="function"then return false end
local ok,v=pcall(function()return api:IsPlaying()end)
return ok and v==true
end
local function visible(obj)
if not obj:IsDescendantOf(pg)then return false end
local p=obj
while p and p~=pg do
if p:IsA("ScreenGui")and not p.Enabled then return false end
if p:IsA("GuiObject")and not p.Visible then return false end
p=p.Parent
end
return true
end
local function findHoldPrompt()
for _,obj in ipairs(pg:GetDescendants())do
if(obj:IsA("TextLabel")or obj:IsA("TextButton"))then
local text=obj.Text:lower()
if(text:find("hold to reveal",1,true)
or text:find("hold to open",1,true)
or(text:find("hold",1,true)and text:find("reveal",1,true)))
and visible(obj)then
return obj
end
end
end
return nil
end
local function holdPointFor(prompt)
local camera=workspace.CurrentCamera
if not camera then return nil end
local view=camera.ViewportSize
local p=Vector2.new(view.X*0.5,view.Y*0.58)
if prompt and prompt.AbsoluteSize.X>0 then
local center=prompt.AbsolutePosition+prompt.AbsoluteSize*0.5
if center.X>4 and center.Y>4
and center.X<view.X-4 and center.Y<view.Y-4 then
p=center
end
end
if window.Visible then
local pos,size=window.AbsolutePosition,window.AbsoluteSize
if p.X>=pos.X and p.X<=pos.X+size.X
and p.Y>=pos.Y and p.Y<=pos.Y+size.Y then
p=Vector2.new(view.X*0.92,view.Y*0.78)
end
end
return p
end
local function activeRevealScreen()
for _,gui in ipairs(pg:GetChildren())do
if gui:IsA("ScreenGui")and gui:GetAttribute("TS2SecretHatchActive")==true then
return gui
end
end
return nil
end
local function directHoldDown()
getRenderer()
if type(rendered)~="table"
or type(rendered.BeginHold)~="function"
or type(rendered.GetDebugState)~="function"
or not playing(rendered)then
return false
end
local ok,state=pcall(function()return rendered:GetDebugState()end)
if not ok or type(state)~="table"
or state.Stage~="AwaitingHold"then
return false
end
local began=pcall(function()rendered:BeginHold()end)
if not began then return false end
local confirmed,updated=pcall(function()return rendered:GetDebugState()end)
return confirmed and type(updated)=="table"
and(updated.Holding==true or updated.Stage=="Holding")
end
local function inputDown(method,point)
if method=="virtualuser"then
local vu=game:GetService("VirtualUser")
local cam=workspace.CurrentCamera
if not cam then return false end
return pcall(function()vu:Button1Down(point,cam.CFrame)end)
elseif method=="mouse"then
if type(mouse1press)~="function"
or type(mouse1release)~="function"then return false end
if type(mousemoveabs)=="function"then
pcall(mousemoveabs,point.X,point.Y)
end
return pcall(mouse1press)
elseif method=="virtualinput"then
return pcall(function()
game:GetService("VirtualInputManager"):SendMouseButtonEvent(
math.floor(point.X),math.floor(point.Y),0,true,game,0)
end)
elseif method=="touch"then
return pcall(function()
game:GetService("VirtualInputManager"):SendTouchEvent(
touchId,Enum.UserInputState.Begin.Value,point.X,point.Y)
end)
elseif method=="newvirtual"then
return pcall(function()
game:GetService("VirtualInput"):SendMouseButton(
point,Enum.UserInputType.MouseButton1,true,0)
end)
end
return false
end
local function inputUp(method,point)
if not method then return end
if method=="renderer-api"then
if rendered and type(rendered.EndHold)=="function"then
pcall(function()rendered:EndHold()end)
end
return
end
if not point then return end
if method=="virtualuser"then
pcall(function()
local cam=workspace.CurrentCamera
game:GetService("VirtualUser"):Button1Up(
point,cam and cam.CFrame or CFrame.new())
end)
elseif method=="mouse"and type(mouse1release)=="function"then
pcall(mouse1release)
elseif method=="virtualinput"then
pcall(function()
game:GetService("VirtualInputManager"):SendMouseButtonEvent(
math.floor(point.X),math.floor(point.Y),0,false,game,0)
end)
elseif method=="touch"then
pcall(function()
game:GetService("VirtualInputManager"):SendTouchEvent(
touchId,Enum.UserInputState.End.Value,point.X,point.Y)
end)
elseif method=="newvirtual"then
pcall(function()
game:GetService("VirtualInput"):SendMouseButton(
point,Enum.UserInputType.MouseButton1,false,0)
end)
end
end
local function releaseHold(succeeded)
if not holding then return end
local method,point=holdMethod,holdPoint
holding=false
holdMethod,holdPoint=nil,nil
inputUp(method,point)
if succeeded then
nextHoldAt=os.clock()+0.12
inputIndex=1
status("REVEAL SCREEN CLOSED")
else
inputIndex=inputIndex%#inputMethods+1
nextHoldAt=os.clock()+0.75
status("RETRYING INPUT")
end
end
local function beginHold(prompt)
if holding or os.clock()<nextHoldAt then return end
local point=holdPointFor(prompt)
if not point then return end
if directHoldDown()then
holding=true
holdMethod,holdPoint="renderer-api",point
startedAt=os.clock()
status("HOLDING (GAME API)")
return
end
if not prompt then return end
for n=0,#inputMethods-1 do
local index=(inputIndex-1+n)%#inputMethods+1
local method=inputMethods[index]
if inputDown(method,point)then
holding=true
holdMethod,holdPoint=method,point
inputIndex=index
startedAt=os.clock()
status("HOLDING ("..method..")")
return
end
end
nextHoldAt=os.clock()+4
status("INPUT BLOCKED BY EXECUTOR")
end
local function rendererStage()
if not playing(rendered)or type(rendered.GetDebugState)~="function"then
return nil
end
local ok,data=pcall(function()return rendered:GetDebugState()end)
return ok and type(data)=="table"and data.Stage or nil
end
local function afterHold(stage)
return stage=="Animating"or stage=="Finisher"
or stage=="PetCardReveal"or stage=="WorldReveal"
end
local function restoreCinematic()
if cinematicOwner and cinematicOriginalPlay and cinematicReplacement then
pcall(function()
if cinematicOwner.Play==cinematicReplacement then
cinematicOwner.Play=cinematicOriginalPlay
end
end)
end
cinematicOwner,cinematicOriginalPlay,cinematicReplacement=nil,nil,nil
end
local function preventCinematicStart()
if not autoSkip or not cutscenes then return end
if cinematicOwner==cutscenes and cutscenes.Play==cinematicReplacement then
return
end
if type(cutscenes.Play)~="function"then return end
restoreCinematic()
local original=cutscenes.Play
local replacement=function(self,pet,onFinished,options)
if not alive or not autoSkip or type(onFinished)~="function"then
return original(self,pet,onFinished,options)
end
task.defer(function()
local ok,err=pcall(onFinished,"Completed")
if not ok then warn("[AGONY REMOVE CUTSCENES] Callback:",err)end
end)
status("CUTSCENE REMOVED")
return true,"Cosmetic cinematic bypassed"
end
local ok=pcall(function()cutscenes.Play=replacement end)
if ok and cutscenes.Play==replacement then
cinematicOwner=cutscenes
cinematicOriginalPlay=original
cinematicReplacement=replacement
else
status("CINEMATIC BYPASS UNAVAILABLE")
end
end
local function removePostHoldReveal()
if removeQueued or not autoSkip or not alive then return end
removeQueued=true
task.defer(function()
removeQueued=false
if not alive or not autoSkip or not rendered
or type(rendered.Cancel)~="function"
or not playing(rendered)then
return
end
local stage=rendererStage()
if not afterHold(stage)then return end
local ok,err=pcall(function()rendered:Cancel()end)
if ok then
status("CUTSCENE REMOVED")
else
warn("[AGONY REMOVE CUTSCENES] Reveal cleanup:",err)
status("REMOVE FAILED")
end
end)
end
local function watchHatchScreen(gui)
if not gui or not gui:IsA("ScreenGui")
or gui.Name~="HatchScreen"or watchedHatchScreens[gui]then
return
end
watchedHatchScreens[gui]=true
on(gui:GetAttributeChangedSignal("TS2SecretHatchStage"),function()
if autoSkip and afterHold(gui:GetAttribute("TS2SecretHatchStage"))then
removePostHoldReveal()
end
end)
if autoSkip and afterHold(gui:GetAttribute("TS2SecretHatchStage"))then
removePostHoldReveal()
end
end
for _,gui in ipairs(pg:GetChildren())do watchHatchScreen(gui)end
on(pg.ChildAdded,watchHatchScreen)
reveal.setHold=toggle(reveal.holdRow,function(v)
autoHold=v
if not v then
releaseHold(false)
cachedPrompt=nil
status(autoSkip and"SKIP WATCHING"or"IDLE")
else
status("AUTO HOLD READY")
end
end)
reveal.setSkip=toggle(reveal.skipRow,function(v)
autoSkip=v
if v then
getRenderer()
preventCinematicStart()
for _,gui in ipairs(pg:GetChildren())do watchHatchScreen(gui)end
removePostHoldReveal()
status("REMOVE CUTSCENES ON")
else
restoreCinematic()
status(autoHold and"AUTO HOLD READY"or"IDLE")
end
end)
reveal.shutdown=restoreCinematic
reveal.isHold=function()return autoHold end
reveal.isSkip=function()return autoSkip end
local lastWorkerWarning=-math.huge
local function revealTick()
if not(autoHold or autoSkip or holding)then return 0.8 end
getRenderer()
if autoSkip then preventCinematicStart()end
local gameScreen=activeRevealScreen()
local rendererLive=playing(rendered)
local sceneLive=playing(cutscenes)
local live=rendererLive or sceneLive or gameScreen~=nil
local stage=rendererLive and rendererStage()or nil
if type(stage)~="string"and gameScreen then
stage=gameScreen:GetAttribute("TS2SecretHatchStage")
end
local awaiting=stage=="AwaitingHold"
local postHold=afterHold(stage)
local now=os.clock()
if holding then
if not autoHold then
releaseHold(false)
elseif postHold or not live then
releaseHold(true)
elseif now-(startedAt or now)>2.2 then
releaseHold(false)
end
end
if autoSkip and rendererLive and postHold then
removePostHoldReveal()
elseif autoSkip and sceneLive and not rendererLive then
status("CUTSCENE ACTIVE")
end
if autoHold and live and awaiting and not holding and now>=nextHoldAt then
if rendererLive and rendered
and type(rendered.BeginHold)=="function"then
beginHold(nil)
else
if now-lastPromptScan>=0.25 then
lastPromptScan=now
cachedPrompt=findHoldPrompt()
end
if cachedPrompt and cachedPrompt.Parent and visible(cachedPrompt)then
beginHold(cachedPrompt)
end
end
end
if not live then
cachedPrompt=nil
lastPromptScan=-math.huge
lastSkipTarget=nil
skipRequestSent=false
end
return live and 0.12 or 0.75
end
reveal.setHold(true)
reveal.setSkip(true)
task.spawn(function()
while alive do
local ok,interval=pcall(revealTick)
if not ok then
if os.clock()-lastWorkerWarning>15 then
lastWorkerWarning=os.clock()
warn("[AGONY REVEAL] Worker recovered:",tostring(interval))
end
interval=0.45
end
task.wait(type(interval)=="number"and interval or 0.45)
end
releaseHold(false)
end)
end
local eggOptions={}
for _,e in ipairs(raw)do
table.insert(eggOptions,{
label=e[1].." Egg",
value=e[1]
})
end
settingsUI.selectHatchEgg=function(value,name)
if not eggs[value]then return end
settingsUI.normalHatchEgg=value
eggSelect.Text=name
if not(eggMode=="Egg"and settingsUI.isEventEgg(eggSelected))then
eggSelected=value
if settingsUI.setDeleteRarity then settingsUI.setDeleteRarity(settingsUI.getDeleteRarity())end
if eggMode=="Egg"and not(flags.boss and bossPresent)then returnToEgg()end
end
settingsUI.refreshEventHatch()
if configStateChanged then configStateChanged()end
end
dropdown(eggSelect,eggOptions,settingsUI.selectHatchEgg)
settingsUI.selectEventEgg=function(value)
if not settingsUI.isEventEgg(value)then return end
settingsUI.eventHatchEgg=value
settingsUI.eventEggSelect.Text=value.." Egg"
if eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)and eggSelected~=value then
eggSelected=value
if settingsUI.setDeleteRarity then settingsUI.setDeleteRarity(settingsUI.getDeleteRarity())end
end
settingsUI.refreshEventHatch()
if configStateChanged then configStateChanged()end
end
dropdown(settingsUI.eventEggSelect,{{label="Elf Egg",value="Elf"},{label="Bauble Egg",value="Bauble"}},settingsUI.selectEventEgg)
on(settingsUI.christmasGo.MouseButton1Click,function()
local b=settingsUI.christmasGo
if busyMovement or settingsUI.islandBuyPriority()then notice(b,"BUSY");return end
local r,h=currentRoot(),currentHum()
if not r or not h or h.Health<=0 then notice(b,"NO CHAR");return end
if setters.boss then setters.boss(false)end
if eggMode=="Egg"and not settingsUI.isEventEgg(eggSelected)then setEgg(false)end
busyMovement=true
b.Text="LOADING..."
task.spawn(function()
local ok,moved=pcall(function()
local deadline=os.clock()+10
repeat
if not alive or currentRoot()~=r or h.Health<=0 then return false end
local landing=settingsUI.christmasLanding()
if landing then return settingsUI.travel(r,landing,nil,true)end
task.wait(0.35)
until os.clock()>=deadline
return false
end)
busyMovement=false
b.Text="TELEPORT"
notice(b,ok and moved and"DONE"or"RETRY")
end)
end)
do
local choices={{label="1x Hatch",value=1},{label="3x Hatch",value=3},{label="8x Hatch",value=8}}
settingsUI.normalizeHatchQuantity=function(value)
local count=tonumber(value)
return count==8 and 8 or(count==1 and 1 or 3)
end
settingsUI.setHatchQuantity=function(value)
local count=settingsUI.normalizeHatchQuantity(value)
settingsUI.hatchQuantityPreference=count
settingsUI.hatchQuantityButton.Text=tostring(count).."x Hatch"
if configStateChanged then configStateChanged()end
end
settingsUI.setEventQuantity=function(value)
local count=settingsUI.normalizeHatchQuantity(value)
settingsUI.eventQuantityPreference=count
settingsUI.eventQuantityButton.Text=tostring(count).."x Hatch"
if configStateChanged then configStateChanged()end
end
settingsUI.setHatchQuantity(3)
settingsUI.setEventQuantity(3)
dropdown(settingsUI.hatchQuantityButton,choices,settingsUI.setHatchQuantity)
dropdown(settingsUI.eventQuantityButton,choices,settingsUI.setEventQuantity)
end
on(settingsUI.eventHatchButton.MouseButton1Click,function()
settingsUI.setEventHatch(not(eggMode=="Egg"and settingsUI.isEventEgg(eggSelected)))
end)
local selectedIsland=1
local islandOptions={}
for i,e in ipairs(islands)do
table.insert(islandOptions,{
label=e[1],
value=i
})
end
dropdown(
islandSelect,
islandOptions,
function(index,name)
selectedIsland=index
islandSelect.Text=name
end
)
on(islandGo.MouseButton1Click,function()
if busyMovement then
return
end
if setters.boss then
setters.boss(false)
end
local r=currentRoot()
local h=currentHum()
if not r
or not h
or h.Health<=0 then
notice(islandGo,"NO CHAR")
return
end
busyMovement=true
local destination=islands[selectedIsland]
local target=destination and destination[2]
if typeof(target)~="Vector3"then
busyMovement=false
notice(islandGo,"INVALID TARGET")
return
end
task.spawn(function()
local ok,err=pcall(function()
local streamReady=false
task.spawn(function()
pcall(function()player:RequestStreamAroundAsync(target,3)end)
streamReady=true
end)
local deadline=os.clock()+3.2
while alive and not streamReady and os.clock()<deadline do
task.wait(0.05)
end
if not alive or currentRoot()~=r or currentHum()~=h or h.Health<=0 then
return
end
if destination[4]==true and destination[3]then
if settingsUI.travel(r,destination[3],nil,true)then notice(islandGo,"DONE")else notice(islandGo,"BUSY")end
return
end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances=player.Character and{player.Character}or{}
params.IgnoreWater=true
params.RespectCanCollide=true
local clearance=math.max(12,h.HipHeight+r.Size.Y/2+5)
local landingY=target.Y+clearance
local hit=workspace:Raycast(target+Vector3.new(0,80,0),
Vector3.new(0,-100,0),params)
if hit and hit.Normal.Y>0.6
and hit.Material~=Enum.Material.Water
and not has(hit.Instance.Name,"lava")then
landingY=math.max(landingY,hit.Position.Y+clearance)
end
local position=Vector3.new(target.X,landingY,target.Z)
local landing=CFrame.new(position)
if destination[3]then
local look=destination[3].LookVector
local flat=Vector3.new(look.X,0,look.Z)
if flat.Magnitude>0.01 then
landing=CFrame.lookAt(position,position+flat.Unit)
end
end
if settingsUI.travel(r,landing,nil,true)then notice(islandGo,"DONE")else notice(islandGo,"BUSY")end
end)
busyMovement=false
if not ok and alive then
warn("[AGONY ISLAND]",err)
notice(islandGo,"RETRY")
end
end)
end)
local function worker(name,row,period,fn)
setters[name]=toggle(row,function(v)
flags[name]=v
tokens[name]+=1
if not v then
return
end
local token=tokens[name]
task.spawn(function()
local function active()
return alive
and flags[name]
and tokens[name]==token
end
while active()do
local ok,err=pcall(
fn,
active
)
if not ok then
warn(
"[AGONY "..name.."]",
err
)
end
if not waiting(
active,
ok and period
or math.max(1,period)
)then
break
end
end
end)
end)
end
local tapRemote
local tapLookupAt=-math.huge
local function sendTap()
if not tapRemote or not tapRemote.Parent then
if os.clock()-tapLookupAt<0.5 then
return false
end
tapLookupAt=os.clock()
tapRemote=getRemote({
"RemoteServices",
"TapService",
"RE",
"TapRequested"
},"RemoteEvent")
end
if not tapRemote then
return false
end
local ok=pcall(function()
tapRemote:FireServer({
ClientSequence=tapSeq,
Auto=false,
Source="screen"
})
end)
if ok then
tapSeq+=1
env.AGONY_TAP_SEQUENCE=tapSeq
end
return ok
end
setters.tap=toggle(
mainRows.tap,
function(v)
flags.tap=v
tokens.tap+=1
if v then
sendTap()
end
end
)
worker(
"best",
mainRows.best,
3,
function(active)
if settingsUI.tradeBlocksEquip and settingsUI.tradeBlocksEquip()then return end
local e=getRemote({
"RemoteServices",
"PetService",
"RE",
"PetActionRequested"
},"RemoteEvent")
if e and active()then
e:FireServer({
Action="EquipBest",
Mode="Clicks"
})
end
end
)
do
local lastScanAt,cachedIndex=-math.huge,nil
local function guiIsShown(obj)
local cursor=obj
while cursor and cursor~=pg do
if cursor:IsA("GuiObject")and not cursor.Visible then return false end
if cursor:IsA("ScreenGui")and not cursor.Enabled then return false end
cursor=cursor.Parent
end
return cursor==pg
end
local function rebirthIndex()
local now=os.clock()
if now-lastScanAt<0.4 then return cachedIndex end
lastScanAt=now
cachedIndex=nil
local bestScore=-math.huge
local function examine(options,inPrimaryHud)
local highVisible,highAny=nil,nil
for _,choice in ipairs(options:GetChildren())do
if choice:IsA("GuiObject")then
local number=tonumber(choice.Name)
or tonumber(choice:GetAttribute("Index"))
or tonumber(choice.Name:match("[Oo]ption[_ ]?(%d+)$"))
if number and number>=1 and number%1==0 then
if not highAny or number>highAny then highAny=number end
if guiIsShown(choice)and(not highVisible or number>highVisible)then
highVisible=number
end
end
end
end
if not highAny then return end
local score=(highVisible and 200 or 0)
+(guiIsShown(options)and 100 or 0)
+(inPrimaryHud and 15 or 0)
if score>bestScore then
bestScore=score
cachedIndex=highVisible or highAny
end
end
local hud=pg:FindFirstChild("RightHud")
local primary=hud and hud:FindFirstChild("Main")
primary=primary and primary:FindFirstChild("RightUI")
primary=primary and primary:FindFirstChild("Rebirths")
primary=primary and primary:FindFirstChild("List")
primary=primary and primary:FindFirstChild("Options")
if primary then examine(primary,true)end
local function isRebirthOptions(candidate)
if candidate.Name~="Options"or candidate==primary then return false end
local ancestor=candidate.Parent
for _=1,7 do
if not ancestor or ancestor==pg then break end
if tostring(ancestor.Name):lower():find("rebirth",1,true)then
return true
end
ancestor=ancestor.Parent
end
return false
end
if bestScore<300 and hud then
for _,candidate in ipairs(hud:GetDescendants())do
if isRebirthOptions(candidate)then examine(candidate,false)end
end
end
if bestScore<300 then
for _,candidate in ipairs(pg:GetDescendants())do
if isRebirthOptions(candidate)
and(not hud or not candidate:IsDescendantOf(hud))then
examine(candidate,false)
end
end
end
return cachedIndex
end
worker("rebirth",mainRows.rebirth,0.3,function(active)
local remote=getRemote({"RemoteServices","RebirthService","RE","RebirthRequested"})
if not remote or not(remote:IsA("RemoteEvent")or remote:IsA("UnreliableRemoteEvent"))
or not active()then return end
local index=rebirthIndex()
if index then
remote:FireServer({Index=index})
end
end)
end
do
local CollectionService=game:GetService("CollectionService")
local questStatus={Text="Ready"}
local chestStatus={Text="Ready"}
local function setStatus(widget,value)
if alive and widget then widget.Text=tostring(value)end
end
local serviceCache={}
local function commService(name)
if serviceCache[name]then return serviceCache[name]end
local ok,obj=pcall(function()
local clientComm=require(RS.Packages.Comm).ClientComm
return clientComm.new(RS.RemoteServices,false,name):BuildObject()
end)
if ok and obj then serviceCache[name]=obj;return obj end
return nil
end
local function invokeClaim(serviceName,method,payload)
local service=commService(serviceName)
if service then
local f=service[method]
if type(f)=="function"then
return pcall(function()return f(service,payload)end)
end
end
local direct=getRemote({"RemoteServices",serviceName,"RF",method},"RemoteFunction")
if direct then return pcall(function()return direct:InvokeServer(payload)end)end
return false,"METHOD UNAVAILABLE"
end
local questBusy=false
local lastQuestCall=-math.huge
local lastQuestDiagnostic=""
local lastQuestConfirmed=-math.huge
local questListFromSpy={
"EndlessRebirths1","EndlessRebirths2","EndlessRebirths3",
"EndlessRebirths4","EndlessRebirths5","ShadowRealmPortal",
"CrystalCavePortal","DesertPortal","MushroomPortal","AutumnPortal"
}
local function questPanel()
local hud=pg:FindFirstChild("RightHud")
local main=hud and hud:FindFirstChild("Main")
local right=main and main:FindFirstChild("RightUI")
return(right and right:FindFirstChild("Quests"))or pg:FindFirstChild("Quests",true)
end
local function readyQuest(entry)
if type(entry)~="table"then return false end
if entry.Claimed==true or entry.IsClaimed==true
or entry.RewardClaimed==true or entry.Collected==true then return false end
for _,key in ipairs({"CanClaim","Claimable","ReadyToClaim","Ready","Completed"})do
if entry[key]==true then return true end
end
local state=tostring(entry.State or entry.Status or""):lower()
if state=="claimable"or state=="ready"or state=="completed"then return true end
local progress=tonumber(entry.Progress or entry.Count or entry.Current)
local target=tonumber(entry.Required or entry.Goal or entry.Target)
return progress~=nil and target~=nil and target>0 and progress>=target
end
local function gatherQuestNames()
local ids={}
local success,data,definitions,visibility=pcall(function()
local repl=require(RS.Controllers.Core.DataController):GetReplica()
if not repl then return nil end
local cfg=require(RS.Shared.Quests.QuestConfig)
local shown=require(RS.Shared.Quests.QuestVisibility)
return repl.Data,cfg.Definitions,shown
end)
if success and type(data)=="table"
and type(data.Quests)=="table"
and type(definitions)=="table"then
for id,record in pairs(data.Quests)do
local def=definitions[id]
if type(id)=="string"and type(record)=="table"
and type(def)=="table"and def.AutoClaim~=true
and record.Claimed~=true then
local isShown=true
if type(visibility)=="table"and type(visibility.IsShown)=="function"then
local ok,shown=pcall(visibility.IsShown,data,id)
isShown=ok and shown==true
end
if isShown and(record.Completed==true
or(tonumber(record.Amount)or 0)>=
(tonumber(def.Goal)or math.huge))then
table.insert(ids,id)
end
end
end
end
table.sort(ids)
return ids,success and"QUEST DATA"or"DATA UNAVAILABLE"
end
local function invokeQuest(remote,arg,hasArgument)
local finished,ok,result=false,false,nil
task.spawn(function()
ok,result=pcall(function()
if hasArgument then return remote:InvokeServer(arg)end
return remote:InvokeServer()
end)
finished=true
end)
local deadline=os.clock()+6
while alive and not finished and os.clock()<deadline do
task.wait(0.06)
end
if not finished then return false,"TIMEOUT"end
return ok,result
end
local function claimRejected(result)
if result==false then return true end
if type(result)~="table"then return false end
return result.Success==false or result.Ok==false
or result.Claimed==false or result.Error~=nil
end
local notification=getRemote({
"RemoteServices","QuestService","RE","QuestAutoClaimed"
})
if notification and(notification:IsA("RemoteEvent")
or notification:IsA("UnreliableRemoteEvent"))then
on(notification.OnClientEvent,function()
lastQuestConfirmed=os.clock()
setStatus(questStatus,"SERVER AUTO-CLAIM EVENT")
print("[AGONY QUEST] Server QuestAutoClaimed event received")
end)
end
local lastQuestButton={}
local function claimQuestButtons(active)
local panel=questPanel()
if not panel then return 0 end
local n=0
for _,btn in ipairs(panel:GetDescendants())do
if not active()then break end
if btn:IsA("GuiButton")and btn.Visible and btn.Active then
local text=(btn.Name.." "..
(btn:IsA("TextButton")and btn.Text or"")):lower()
:gsub("[%s_%-]","")
if text:find("claim",1,true)
and not text:find("claimed",1,true)
and os.clock()-(lastQuestButton[btn]or-math.huge)>=12 then
lastQuestButton[btn]=os.clock()
if pcall(function()btn:Activate()end)then n+=1 end
end
end
end
return n
end
worker("quest",mainRows.quest,4,function(active)
if questBusy or os.clock()-lastQuestCall<11 then return end
lastQuestCall=os.clock()
questBusy=true
task.spawn(function()
local ok,err=pcall(function()
if not active()then return end
local ids,source=gatherQuestNames()
local allRemote=getRemote({
"RemoteServices","QuestService","RF","ClaimAllQuests"
},"RemoteFunction")
local singleRemote=getRemote({
"RemoteServices","QuestService","RF","ClaimQuest"
},"RemoteFunction")
local method="none"
local success,reply=false,nil
if#ids==0 then
setStatus(questStatus,"NO CLAIMABLE QUESTS")
return
elseif allRemote then
method="ClaimAllQuests({Quests=...})"
success,reply=invokeQuest(allRemote,{Quests=ids},true)
elseif singleRemote and#ids>0 then
method="ClaimQuest(id) fallback"
local limit=math.min(#ids,2)
for i=1,limit do
if not active()then break end
success,reply=invokeQuest(singleRemote,{Quest=ids[i]},true)
if success and not claimRejected(reply)then break end
task.wait(0.15)
end
end
local confirmedFromReply=false
if success and type(reply)=="table"and type(reply.Results)=="table"then
for _,result in ipairs(reply.Results)do
if type(result)=="table"and result.Success==true then
confirmedFromReply=true
break
end
end
end
local tryButtons=not confirmedFromReply and
(not success or claimRejected(reply))
local buttonCount=tryButtons and active()and
claimQuestButtons(active)or 0
local confirmed=confirmedFromReply or os.clock()-lastQuestConfirmed<8
local diagnostic
if confirmed then
diagnostic="SERVER CONFIRMED QUEST EVENT"
elseif success and not claimRejected(reply)then
diagnostic="CLAIM REQUEST SENT (UNCONFIRMED)"
elseif buttonCount>0 then
diagnostic="GUI CLAIM ATTEMPT"
elseif not allRemote and not singleRemote then
diagnostic="QUEST RF REMOTES MISSING"
else
diagnostic="CLAIM FAILED: "..tostring(reply):sub(1,45)
end
setStatus(questStatus,diagnostic)
local summary=diagnostic.." via "..method
.." ["..source..", "..tostring(#ids).." quest IDs]"
if summary~=lastQuestDiagnostic then
lastQuestDiagnostic=summary
print("[AGONY QUEST]",summary)
end
end)
if not ok then
warn("[AGONY QUEST] Claim error:",tostring(err))
setStatus(questStatus,"CLAIM ERROR - SEE CONSOLE")
end
questBusy=false
end)
end)
local chestConfig=nil
local lastChestLookup=-math.huge
local chestBusy=false
local chestLast={}
local function getChestConfig()
if chestConfig then return chestConfig end
if os.clock()-lastChestLookup<5 then return nil end
lastChestLookup=os.clock()
local ok,cfg=pcall(function()
return require(RS.Shared.Game.TapChestConfig)
end)
if ok and type(cfg)=="table"and type(cfg.Tag)=="string"
and type(cfg.Attributes)=="table"then
chestConfig=cfg
return cfg
end
return nil
end
local function chestReady(model,chestId,cfg)
if CollectionService:HasTag(model,"Interactable")
and model:GetAttribute("InteractableId")=="TapChest"then
return true
end
if type(cfg.GetReadyAt)=="function"then
local ok,readyAt=pcall(function()
local replica=require(RS.Controllers.Core.DataController):GetReplica()
return cfg.GetReadyAt(replica and replica.Data,chestId)
end)
if ok and type(readyAt)=="number"then
return readyAt<=workspace:GetServerTimeNow()
end
end
return false
end
local function validChest(model,cfg)
if not model or not model:IsA("Model")
or not model:IsDescendantOf(workspace)then return nil end
if not CollectionService:HasTag(model,cfg.Tag)then return nil end
local action=model:GetAttribute("InteractableId")
if action~=nil and action~="TapChest"then return nil end
if model.Name:lower():find("portal",1,true)then return nil end
local idKey=cfg.Attributes.Id
local chestId=type(idKey)=="string"and model:GetAttribute(idKey)or nil
if chestId==nil then return nil end
if type(cfg.Get)=="function"then
local ok,entry=pcall(cfg.Get,chestId)
if not ok or entry==nil then return nil end
end
return chestId
end
local function chestAnchor(model)
local anchor=model.PrimaryPart or model:FindFirstChild("RootPart",true)
if anchor and anchor:IsA("BasePart")then return anchor end
return model:FindFirstChildWhichIsA("BasePart",true)
end
local function claimTapChest(model,id,active)
if busyMovement or not active()or eggMode or bossFighting then return end
chestBusy=true
busyMovement=true
local ok,err=pcall(function()
local r,h=currentRoot(),currentHum()
local anchor=chestAnchor(model)
if not r or not h or h.Health<=0 or not anchor then
setStatus(chestStatus,"NO CHARACTER")
return
end
local goal=anchor.Position+Vector3.new(0,3,0)
if not settingsUI.travel(r,CFrame.new(goal,anchor.Position),active,true)then return end
if not waiting(active,0.22)or not model.Parent or eggMode or bossFighting then return end
setStatus(chestStatus,"CLAIMING")
local sent,reply=invokeClaim("TapChestService","Claim",id)
if not sent then
setStatus(chestStatus,"CLAIM REMOTE ERROR")
warn("[AGONY TAPCHEST]",reply)
elseif type(reply)=="table"and reply.Success==true then
setStatus(chestStatus,"CHEST CLAIMED")
elseif type(reply)=="table"and reply.Success==false then
setStatus(chestStatus,tostring(reply.Reason or"NOT READY"):sub(1,22))
else
setStatus(chestStatus,"CLAIM REQUEST SENT")
end
end)
if not ok then
warn("[AGONY TAPCHEST]",err)
setStatus(chestStatus,"CHEST ERROR")
end
busyMovement=false
chestBusy=false
end
worker("chest",mainRows.chest,1.5,function(active)
if chestBusy then return end
if eggMode or bossFighting or(flags.boss and bossPresent)then
setStatus(chestStatus,"PAUSED")
return
end
local cfg=getChestConfig()
if not cfg then setStatus(chestStatus,"NO TAPCHEST CONFIG");return end
local tagged=CollectionService:GetTagged(cfg.Tag)
if#tagged==0 then setStatus(chestStatus,"NO TAPCHESTS");return end
local candidate,chestId
local seenReady=0
local nearest=math.huge
local r=currentRoot()
for _,model in ipairs(tagged)do
local id=validChest(model,cfg)
if id then
if chestReady(model,id,cfg)then
seenReady+=1
local anchor=chestAnchor(model)
if anchor and os.clock()-(chestLast[id]or-math.huge)>8 then
local dist=r and(r.Position-anchor.Position).Magnitude or 0
if dist<nearest then
candidate,chestId,nearest=model,id,dist
end
end
end
end
end
if candidate and chestId~=nil and not busyMovement then
chestLast[chestId]=os.clock()
task.spawn(function()claimTapChest(candidate,chestId,active)end)
elseif seenReady>0 then
setStatus(chestStatus,"WAITING RETRY")
else
setStatus(chestStatus,"COOLDOWN / NOT READY")
end
end)
end
local function setupBossAndSettings()
local BOSS_POS=Vector3.new(
2824.43066,
1932.35547,
7134.38818
)
local BOSS_ARENA=Vector3.new(
2770,
1922,
7397
)
local HOVER_HEIGHT=82
local bossModel=nil
local bossState=nil
local bossStateAt=-math.huge
local lastCombatAt=-math.huge
local defeated=false
local defeatedModel=nil
local bossRoot
local bossOriginalCF
local oldRotate
local oldAnchor
local hoverPos
local hoverGyro
local oldCollisions={}
local dodgePos=nil
local dodgeUntil=0
local lastCorrection=-math.huge
local lastCollisionScan=-math.huge
local watched={}
local watchedHumanoid=nil
local refreshBoss
local recordDeath
local function faceBoss(pos)
local look=Vector3.new(
BOSS_POS.X,
pos.Y,
BOSS_POS.Z
)
if(look-pos).Magnitude<1 then
look=pos+Vector3.new(
0,
0,
-1
)
end
return CFrame.lookAt(pos,look)
end
local function exitBoss(returnPosition)
bossFighting=false
if hoverPos then
pcall(function()
hoverPos:Destroy()
end)
hoverPos=nil
end
if hoverGyro then
pcall(function()
hoverGyro:Destroy()
end)
hoverGyro=nil
end
for part,original in pairs(oldCollisions)do
if part.Parent then
pcall(function()
part.CanCollide=original
end)
end
oldCollisions[part]=nil
end
if bossRoot and bossRoot.Parent then
local h=
bossRoot.Parent:FindFirstChildOfClass(
"Humanoid"
)
if h and oldRotate~=nil then
h.AutoRotate=oldRotate
end
if oldAnchor~=nil then
pcall(function()
bossRoot.Anchored=oldAnchor
end)
end
if returnPosition then
lastHatch=-math.huge
local returned=returnToEgg()
if returned and eggMode and alive and not bossPresent then
settingsUI.nativePending=false
end
if not returned and bossOriginalCF then
pcall(function()
bossRoot.CFrame=
bossOriginalCF
end)
end
end
end
bossRoot=nil
bossOriginalCF=nil
oldRotate=nil
oldAnchor=nil
dodgePos=nil
dodgeUntil=0
end
local function startBoss()
if not(
alive
and flags.boss
and bossPresent
)then
return
end
if bossFighting
and hoverPos
and hoverPos.Parent
and bossRoot==currentRoot()then
return
end
if bossFighting then
exitBoss(false)
end
local r=currentRoot()
local h=currentHum()
if not r
or not h
or h.Health<=0 then
return
end
if setters.chest then
setters.chest(false)
end
if settingsUI.pauseMovementControls then settingsUI.pauseMovementControls()end
bossRoot=r
bossOriginalCF=r.CFrame
oldRotate=h.AutoRotate
oldAnchor=r.Anchored
local target=
BOSS_POS
+Vector3.new(
0,
HOVER_HEIGHT,
0
)
local ok,err=pcall(function()
r.Anchored=false
r.AssemblyLinearVelocity=
Vector3.zero
r.AssemblyAngularVelocity=
Vector3.zero
r.CFrame=faceBoss(target)
h.AutoRotate=false
hoverPos=Instance.new("BodyPosition")
hoverPos.Name="AgonyBossHover"
hoverPos.Position=target
hoverPos.MaxForce=Vector3.new(
1e8,
1e8,
1e8
)
hoverPos.P=18000
hoverPos.D=1900
hoverPos.Parent=r
hoverGyro=Instance.new("BodyGyro")
hoverGyro.Name="AgonyBossFacing"
hoverGyro.CFrame=faceBoss(target)
hoverGyro.MaxTorque=Vector3.new(
1e8,
1e8,
1e8
)
hoverGyro.P=8000
hoverGyro.D=400
hoverGyro.Parent=r
end)
if not ok then
warn("[AGONY BOSS HOVER]",err)
exitBoss(false)
return
end
bossFighting=true
lastCorrection=os.clock()
lastCollisionScan=-math.huge
task.spawn(function()
pcall(function()
player:RequestStreamAroundAsync(
BOSS_POS,
4
)
end)
end)
end
local bossTimer={
interval=3600,
phase=nil,
synced=false,
fightId=nil,
deadFightId=nil,
deadLock=false,
startsAt=nil,
endsAt=nil,
lastTick=0
}
local function bossServerNow()
local ok,value=pcall(function()
return workspace:GetServerTimeNow()
end)
return ok and type(value)=="number"and value or os.time()
end
function bossTimer.render()
if not alive or not bossStatus.Parent then return end
local phase=bossTimer.phase
if bossPresent and not bossTimer.deadLock then
bossStatus.Text="BOSS SPAWNED"
bossStatus.TextColor3=C.green
return
end
local now=bossServerNow()
local nextAt
if phase=="Warning"and bossTimer.startsAt
and bossTimer.startsAt>now then
nextAt=bossTimer.startsAt
else
nextAt=(math.floor(now/bossTimer.interval)+1)
*bossTimer.interval
end
local remaining=math.max(0,math.ceil(nextAt-now))
bossStatus.Text=string.format(
"SPAWNS %02d:%02d",
math.floor(remaining/60),remaining%60
)
bossStatus.TextColor3=phase=="Warning"and C.blue or C.white
end
local function updateBossPresence(present)
present=present==true
if bossPresent==present then
if present
and flags.boss
and not bossFighting then
startBoss()
end
return
end
bossPresent=present
bossTimer.render()
if present then
if flags.boss then
startBoss()
end
else
if bossFighting or hoverPos or bossRoot then
exitBoss(true)
end
end
end
local function isBossModel(object)
if not object
or not object:IsDescendantOf(workspace)
or not(
object:IsA("Model")
or object:IsA("BasePart")
)then
return false
end
if object.Name~="BlazingSovereignBoss"
and object.Name~="Blazing Sovereign"then
return false
end
local p=partPos(object)
if not p
or(
(p-BOSS_POS).Magnitude>240
and(p-BOSS_ARENA).Magnitude>240
)then
return false
end
if object:GetAttribute("Active")==false
or object:GetAttribute("Alive")==false then
return false
end
local h=
object:FindFirstChildOfClass(
"Humanoid"
)
if h then
return h.Health>0
end
if object:IsA("BasePart")then
return object.Transparency<0.95
end
local visible=0
for _,part in ipairs(
object:GetDescendants()
)do
if part:IsA("BasePart")
and part.Transparency<0.95 then
visible+=1
if visible>=2 then
return true
end
end
end
return false
end
local function findBoss()
if bossModel~=defeatedModel
and isBossModel(bossModel)then
return bossModel
end
for _,name in ipairs({
"BlazingSovereignBoss",
"Blazing Sovereign"
})do
local m=workspace:FindFirstChild(
name,
true
)
if m~=defeatedModel
and isBossModel(m)then
return m
end
end
if defeatedModel and defeatedModel.Parent then
for _,m in ipairs(
workspace:GetDescendants()
)do
if m~=defeatedModel
and isBossModel(m)then
return m
end
end
end
return nil
end
refreshBoss=function()
if not alive then return end
if bossTimer.synced then
if bossTimer.phase=="Fight"and not bossTimer.deadLock then
updateBossPresence(true)
else
updateBossPresence(false)
end
return
end
if bossModel and bossModel.Parent then
local h=
bossModel:FindFirstChildOfClass(
"Humanoid"
)
if h and h.Health<=0 then
defeated=true
defeatedModel=bossModel
bossState=false
bossStateAt=os.clock()
lastCombatAt=-math.huge
end
end
local found=findBoss()
if found and found~=defeatedModel then
if found~=bossModel then
bossState=nil
end
bossModel=found
defeated=false
local h=
found:FindFirstChildOfClass(
"Humanoid"
)
if h and h~=watchedHumanoid then
watchedHumanoid=h
on(h.HealthChanged,function(hp)
if hp<=0
and alive
and bossModel==found then
recordDeath()
end
end)
end
elseif not found then
bossModel=nil
end
if defeated then
updateBossPresence(false)
return
end
if bossState==false
and os.clock()-bossStateAt<30 then
updateBossPresence(false)
return
end
local recentState=
bossState==true
and os.clock()-bossStateAt<12
local present=
(bossModel~=nil)
or recentState
or(os.clock()-lastCombatAt<5)
updateBossPresence(present)
end
recordDeath=function()
if defeated and not bossFighting and not bossPresent then return end
bossTimer.deadLock=true
bossTimer.deadFightId=bossTimer.fightId
lastHatch=-math.huge
defeated=true
defeatedModel=bossModel
bossState=false
bossStateAt=os.clock()
lastCombatAt=-math.huge
updateBossPresence(false)
end
function watched.readHealth(object)
if not object or not object.Parent then return nil end
local h=object:FindFirstChildOfClass("Humanoid")
if h then return h.Health end
for _,key in ipairs({"Health","BossHealth","CurrentHealth"})do
local v=object:GetAttribute(key)
if type(v)=="number"then return v end
local child=object:FindFirstChild(key,true)
if child and(child:IsA("NumberValue")or child:IsA("IntValue"))then
return child.Value
end
end
return nil
end
local function stateValue(value,depth)
depth=(depth or 0)+1
if depth>3 then
return nil
end
if type(value)=="boolean"then
return value
end
if type(value)=="string"then
local s=value:lower()
if s=="active"
or s=="alive"
or s=="fight"
or s=="fighting"
or s=="spawned"
or s=="combat"then
return true
end
if s=="dead"
or s=="inactive"
or s=="despawned"
or s=="waiting"
or s=="idle"then
return false
end
end
if type(value)=="table"then
for _,k in ipairs({
"Spawned",
"Alive",
"IsAlive",
"Active",
"IsActive"
})do
if type(value[k])=="boolean"then
return value[k]
end
end
for _,k in ipairs({
"Mode",
"Status",
"State",
"Phase"
})do
if value[k]~=value then
local found=stateValue(
value[k],
depth
)
if found~=nil then
return found
end
end
end
end
return nil
end
local function onBossState(data)
if type(data)~="table"then
if bossTimer.synced then return end
local state=stateValue(data)
if state==true then
updateBossPresence(true)
elseif state==false then
updateBossPresence(false)
end
return
end
if type(data.Phase)=="string"then
local phase=data.Phase
if phase~="Warning"and phase~="Fight"
and phase~="Defeated"and phase~="Escaped"then
phase="Idle"
end
local fightId=data.FightId
bossTimer.synced=true
bossTimer.phase=phase
bossTimer.startsAt=tonumber(data.StartsAt)
bossTimer.endsAt=tonumber(data.EndsAt)
bossTimer.fightId=fightId
if phase=="Fight"then
if bossTimer.deadLock
and(fightId==bossTimer.deadFightId
or fightId==nil)then
updateBossPresence(false)
else
bossTimer.deadLock=false
defeated=false
defeatedModel=nil
bossState=true
bossStateAt=os.clock()
local hp=tonumber(data.Health)
if hp and hp<=0 then
recordDeath()
else
updateBossPresence(true)
end
end
elseif phase=="Defeated"or phase=="Escaped"then
recordDeath()
updateBossPresence(false)
else
if phase=="Warning"then
bossTimer.deadLock=false
end
updateBossPresence(false)
end
bossTimer.render()
return
end
if bossTimer.synced then return end
local state=stateValue(data)
if state==true then
updateBossPresence(true)
elseif state==false then
updateBossPresence(false)
end
end
local function onBossHit(data)
if bossTimer.synced and bossTimer.phase~="Fight"then return end
if type(data)~="table"then
return
end
local health=tonumber(data.Health)
if health and health<=0 then
recordDeath()
return
end
if health and health>0 then
if bossTimer.deadLock then return end
if defeated and os.clock()-bossStateAt<2 then
return
end
if defeated then
defeated=false
defeatedModel=nil
end
lastCombatAt=os.clock()
updateBossPresence(true)
end
end
local function onBossAttack(data)
if bossTimer.synced and bossTimer.phase~="Fight"then return end
if bossTimer.deadLock then return end
if type(data)~="table"then
return
end
if defeated then
return
end
lastCombatAt=os.clock()
updateBossPresence(true)
if not flags.boss
or type(data.Targets)~="table"then
return
end
local targets={}
for _,x in ipairs(data.Targets)do
if typeof(x)=="Vector3"then
table.insert(targets,x)
end
end
if#targets==0 then
return
end
local radius=
tonumber(data.Radius)or 12
local best=nil
local bestDist=-math.huge
for i=1,12 do
local a=i*math.pi/6
local p=Vector3.new(
BOSS_POS.X+math.cos(a)*48,
BOSS_POS.Y+HOVER_HEIGHT+20,
BOSS_POS.Z+math.sin(a)*48
)
local nearest=math.huge
for _,target in ipairs(targets)do
nearest=math.min(
nearest,
(
Vector2.new(p.X,p.Z)
-
Vector2.new(
target.X,
target.Z
)
).Magnitude-radius-12
)
end
if nearest>bestDist then
best=p
bestDist=nearest
end
end
dodgePos=best
dodgeUntil=os.clock()
+math.clamp(
(tonumber(data.Delay)or 1.5)+1.6,
2,
6
)
end
local function attachBossRemotes()
local svc=getRemote({
"RemoteServices",
"BlazingSovereignBossService"
})
if not svc then
return
end
local re=svc:FindFirstChild("RE")
local rp=svc:FindFirstChild("RP")
for name,cb in pairs({
Hit=onBossHit,
Attack=onBossAttack
})do
local e=
re and re:FindFirstChild(name)
if e
and e:IsA("RemoteEvent")
and not watched[e]then
watched[e]=true
on(e.OnClientEvent,cb)
end
end
local state=
rp and rp:FindFirstChild("State")
if state and not watched[state]then
watched[state]=true
if state:IsA("RemoteEvent")then
on(
state.OnClientEvent,
onBossState
)
end
if state:IsA("ValueBase")then
onBossState(state.Value)
on(state.Changed,function()
onBossState(state.Value)
end)
end
for _,attribute in ipairs({
"Active",
"Alive",
"Spawned",
"State",
"Mode"
})do
local value=
state:GetAttribute(attribute)
if value~=nil then
onBossState(value)
end
on(
state:GetAttributeChangedSignal(
attribute
),
function()
onBossState(
state:GetAttribute(
attribute
)
)
end
)
end
end
end
local function attachCommBoss()
if watched.commReady then return end
local ok,service=pcall(function()
local ClientComm=require(RS.Packages.Comm).ClientComm
return ClientComm.new(
RS.RemoteServices,false,"BlazingSovereignBossService"
):BuildObject()
end)
if not ok or not service or not service.State then return end
local success,subscription=pcall(function()
return service.State:Observe(function(data)
if alive then onBossState(data)end
end)
end)
if not success then
warn("[AGONY BOSS STATE]",subscription)
return
end
watched.commReady=true
watched.commSubscription=subscription
if service.Ended then
local doneOk,doneConn=pcall(function()
return service.Ended:Connect(function(data)
if not alive then return end
if type(data)=="table"then
local phase=tostring(data.Result or"")
if phase=="Defeated"or phase=="Escaped"then
bossTimer.phase=phase
end
end
recordDeath()
bossTimer.render()
end)
end)
if doneOk and doneConn then table.insert(conns,doneConn)end
end
end
local function fallbackControllerPhase()
if watched.commReady then return end
local ok,state=pcall(function()
local controller=require(
RS.Controllers.Game.BlazingSovereignBossController
)
return controller:GetDebugState()
end)
if ok and type(state)=="table"
and type(state.Phase)=="string"then
onBossState(state)
end
end
on(workspace.DescendantAdded,function(obj)
if obj.Name=="BlazingSovereignBoss"
or obj.Name=="Blazing Sovereign"then
task.defer(refreshBoss)
task.delay(0.1,function()
if alive then
refreshBoss()
end
end)
elseif bossModel
and obj:IsA("BasePart")
and obj:IsDescendantOf(
bossModel
)then
task.defer(refreshBoss)
end
end)
on(workspace.DescendantRemoving,function(obj)
if obj==bossModel then
recordDeath()
bossModel=nil
task.defer(refreshBoss)
end
end)
attachBossRemotes()
attachCommBoss()
fallbackControllerPhase()
refreshBoss()
bossTimer.render()
task.spawn(function()
while alive do
local ok,err=pcall(function()
attachBossRemotes()
attachCommBoss()
fallbackControllerPhase()
refreshBoss()
if os.clock()-bossTimer.lastTick>=0.25 then
bossTimer.lastTick=os.clock()
bossTimer.render()
end
end)
if not ok then warn("[AGONY BOSS DETECTION]",err)end
task.wait(0.25)
end
end)
setters.boss=toggle(bossRow,function(v)
flags.boss=v
tokens.boss+=1
if v then
if setters.chest then
setters.chest(false)
end
refreshBoss()
if bossPresent then
startBoss()
end
else
if bossFighting then
exitBoss(true)
end
end
end)
local bossClock=0
do
local lastTapAt=-math.huge
on(Run.Heartbeat,function(dt)
if not alive then
return
end
if bossFighting and bossModel and bossModel.Parent then
local hp=watched.readHealth(bossModel)
if hp and hp<=0 then
recordDeath()
end
end
if flags.tap or(flags.boss and bossPresent)then
local now=os.clock()
local interval=UIS.TouchEnabled and(1/40)or(1/55)
if now-lastTapAt>=interval then
lastTapAt=now
sendTap()
end
end
if flags.boss and bossPresent then
if not bossFighting then
startBoss()
end
if bossFighting
and hoverPos
and bossRoot
and bossRoot.Parent then
bossClock+=dt
if bossClock>=0.05 then
bossClock=0
local now=os.clock()
local target=(
dodgePos
and now<dodgeUntil
)
and dodgePos
or BOSS_POS+Vector3.new(
0,
HOVER_HEIGHT,
0
)
hoverPos.Position=target
if hoverGyro then
hoverGyro.CFrame=faceBoss(
bossRoot.Position
)
end
if now-lastCollisionScan>0.25 then
lastCollisionScan=now
for _,part in ipairs(
bossRoot.Parent:GetDescendants()
)do
if part:IsA("BasePart")then
if oldCollisions[part]==nil then
oldCollisions[part]=
part.CanCollide
end
part.CanCollide=false
end
end
end
if(
bossRoot.Position-target
).Magnitude>70
and now-lastCorrection>0.75 then
lastCorrection=now
pcall(function()
bossRoot.AssemblyLinearVelocity=
Vector3.zero
bossRoot.CFrame=
faceBoss(target)
end)
end
end
end
elseif bossFighting then
exitBoss(true)
end
end)
end
local infiniteJump=false
local setJump=toggle(
jumpRow,
function(v)
infiniteJump=v
end
)
on(UIS.JumpRequest,function()
if infiniteJump then
local h=currentHum()
if h and h.Health>0 then
h:ChangeState(
Enum.HumanoidStateType.Jumping
)
end
end
end)
local optimizeEnabled=false
local optimizeToken=0
local savedVisual={}
local optimConnections={}
local protectNames={
egg=true,
eggs=true,
borders=true,
border=true,
ground=true,
floor=true,
baseplate=true,
terrain=true,
path=true,
bridges=true,
bridge=true,
spawnlocation=true
}
local decoNames={
trees=true,
plants=true,
rocks=true,
ruins=true,
blenderprops=true,
clouds=true,
ambientclouds=true,
cloudgeneration=true,
cloudrain=true,
cloudroute=true,
altitudeambience=true,
balltrails=true,
breakablefx=true,
effects=true,
fireworkshows=true,
mountain=true,
mountains=true,
buildings=true,
building=true,
cacti=true,
cactus=true,
icecrystal=true,
water=true,
watertower=true,
island=true
}
local function protected(obj)
local node=obj
while node and node~=workspace do
local n=node.Name:lower()
if protectNames[n]
or has(n,"egg")
or has(n,"hatch")
or has(n,"portal")then
return true
end
if node:IsA("Model")
and Players:GetPlayerFromCharacter(
node
)then
return true
end
node=node.Parent
end
return false
end
settingsUI.eventVisual=function(obj)
local node=obj
while node and node~=workspace and node~=pg and node~=Lighting do
if node==screen or node==floating or node.Name=="AgonyWhiteScreen"then return false end
local n=node.Name:lower():gsub("[^%w]","")
if n=="leaves"or n=="leaf"or n=="leaffx"or n=="leafeffect"
or n=="leafparticle"or n=="leafparticles"or n=="fallingparticles"
or has(n,"fallingleaf")or has(n,"fallingleaves")or has(n,"leafrain")
or has(n,"eventfx")or has(n,"eventvfx")or has(n,"eventeffects")
or has(n,"eventparticles")or has(n,"eventoverlay")
or has(n,"luckfx")or has(n,"luckvfx")or has(n,"luckeffect")
or has(n,"luckparticles")or has(n,"luckyduckyfx")then
return true
end
node=node.Parent
end
return false
end
settingsUI.eventVisualTargets=setmetatable({},{__mode="k"})
local function decoration(obj)
local node=obj
while node and node~=workspace do
local n=node.Name:lower()
if decoNames[n]
or n:gsub("[%s_%-]",""):match("^stones?%d*$")
or n:match(
"^castle1[%.%d]*$"
)
or has(
n,
"meshes/islands_cub"
)
or has(
n,
"meshes/untitled_"
)then
return true
end
node=node.Parent
end
return false
end
local function visual(obj,prop,v)
savedVisual[obj]=
savedVisual[obj]or{}
if savedVisual[obj][prop]~=nil then
return
end
local ok,original=pcall(function()
return obj[prop]
end)
if ok then
savedVisual[obj][prop]={
original
}
pcall(function()
obj[prop]=v
end)
end
end
local function optimize(obj)
if not optimizeEnabled then
return
end
if settingsUI.eventVisual(obj)then
local prop,value
if obj:IsA("ParticleEmitter")or obj:IsA("Trail")or obj:IsA("Beam")
or obj:IsA("Fire")or obj:IsA("Smoke")or obj:IsA("Sparkles")
or obj:IsA("ScreenGui")or obj:IsA("BillboardGui")or obj:IsA("SurfaceGui")then
prop,value="Enabled",false
elseif obj:IsA("GuiObject")then
prop,value="Visible",false
elseif obj:IsA("BasePart")and not protected(obj)then
prop,value="LocalTransparencyModifier",1
elseif obj:IsA("Decal")or obj:IsA("Texture")then
prop,value="Transparency",1
end
if prop then
visual(obj,prop,value)
settingsUI.eventVisualTargets[obj]={prop,value}
if obj:IsA("ParticleEmitter")then pcall(function()obj:Clear()end)end
return
end
end
if obj:IsDescendantOf(pg)then return end
if obj:IsA("PostEffect")then
visual(obj,"Enabled",false)
return
end
if obj:IsA("Atmosphere")then
visual(obj,"Density",0)
return
end
if obj:IsA("ParticleEmitter")
or obj:IsA("Trail")
or obj:IsA("Beam")
or obj:IsA("Fire")
or obj:IsA("Smoke")
or obj:IsA("Sparkles")then
if not protected(obj)then
visual(obj,"Enabled",false)
end
return
end
if protected(obj)then
return
end
if obj:IsA("Decal")
or obj:IsA("Texture")then
visual(obj,"Transparency",1)
elseif obj:IsA("BasePart")then
visual(obj,"CastShadow",false)
if decoration(obj)then
visual(
obj,
"LocalTransparencyModifier",
1
)
end
elseif obj:IsA("SpecialMesh")
and decoration(obj)then
visual(
obj,
"Scale",
Vector3.zero
)
end
end
local function optimizerOff()
optimizeEnabled=false
optimizeToken+=1
for _,c in ipairs(optimConnections)do
pcall(function()
c:Disconnect()
end)
end
table.clear(optimConnections)
table.clear(settingsUI.eventVisualTargets)
for obj,props in pairs(savedVisual)do
for prop,stored in pairs(props)do
if obj.Parent then
pcall(function()
obj[prop]=stored[1]
end)
end
end
savedVisual[obj]=nil
end
end
local function optimizerOn()
if optimizeEnabled then
return
end
optimizeEnabled=true
optimizeToken+=1
local token=optimizeToken
table.insert(
optimConnections,
workspace.DescendantAdded:Connect(
optimize
)
)
table.insert(
optimConnections,
Lighting.DescendantAdded:Connect(
optimize
)
)
table.insert(optimConnections,pg.DescendantAdded:Connect(optimize))
task.spawn(function()
while alive and optimizeEnabled and token==optimizeToken do
task.wait(1)
if not alive or not optimizeEnabled or token~=optimizeToken then break end
for obj,entry in pairs(settingsUI.eventVisualTargets)do
if obj.Parent then
pcall(function()
if obj[entry[1]]~=entry[2]then
obj[entry[1]]=entry[2]
if obj:IsA("ParticleEmitter")then obj:Clear()end
end
end)
else
settingsUI.eventVisualTargets[obj]=nil
savedVisual[obj]=nil
end
end
end
end)
task.spawn(function()
local list=
workspace:GetDescendants()
for _,obj in ipairs(pg:GetDescendants())do table.insert(list,obj)end
for _,obj in ipairs(
Lighting:GetDescendants()
)do
table.insert(list,obj)
end
for i,obj in ipairs(list)do
if not alive
or not optimizeEnabled
or token~=optimizeToken then
return
end
optimize(obj)
if i%100==0 then
task.wait()
end
end
end)
end
local setOptimizer=toggle(
optimizerRow,
function(v)
if v then
optimizerOn()
else
optimizerOff()
end
end
)
do
local cover,coverFrame,stopped3D
local selectedColor="White"
local renderColors={White=Color3.new(1,1,1),Black=Color3.new(0,0,0)}
settingsUI.setRenderColor=function(value)
if not renderColors[value]then return end
selectedColor=value
settingsUI.renderColorButton.Text=value
if coverFrame then coverFrame.BackgroundColor3=renderColors[value]end
if configStateChanged then configStateChanged()end
end
dropdown(settingsUI.renderColorButton,{{label="White",value="White"},{label="Black",value="Black"}},settingsUI.setRenderColor)
settingsUI.getRenderConfig=function()return{Disabled=cover~=nil,Color=selectedColor}end
local function whiteOff()
if stopped3D then
local restored=pcall(function()Run:Set3dRenderingEnabled(true)end)
stopped3D=not restored
end
if cover then cover:Destroy();cover=nil end
coverFrame=nil
end
settingsUI.whiteOff=whiteOff
settingsUI.setWhite=toggle(settingsUI.whiteRow,function(v)
if not v then whiteOff();return end
if cover then return end
cover=ui("ScreenGui",pg,{
Name="AgonyWhiteScreen",ResetOnSpawn=false,IgnoreGuiInset=true,
DisplayOrder=2147483645,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
})
coverFrame=ui("Frame",cover,{Size=UDim2.fromScale(1,1),
BackgroundColor3=renderColors[selectedColor],BorderSizePixel=0,Active=false})
stopped3D=pcall(function()Run:Set3dRenderingEnabled(false)end)
end)
local previousRestore=startup.restore
startup.restore=function()
pcall(whiteOff)
if previousRestore then pcall(previousRestore)end
end
end
local folder=
"AgonyHub_Configs/"
..tostring(player.UserId)
local hasFile=
type(writefile)=="function"
and type(readfile)=="function"
and type(isfile)=="function"
and type(makefolder)=="function"
function settingsUI.configFileExists(path)
if not hasFile then return nil end
local ok,result=pcall(isfile,path)
if not ok or type(result)~="boolean"then return nil end
return result
end
local autoLoad=false
local setAutoload
local restoringConfig=false
local autoLoadReady=false
local manualConfigStarted=false
local localMetaBackup="AgonyHub_Configs/_autoload_"..tostring(player.UserId)..".json"
local localConfigBackup=folder.."/_autoload_snapshot.json"
local function cleanName(str)
local n=tostring(
str or"Default"
):gsub(
"[^%w_%-]",
"_"
):sub(1,36)
return n~=""
and n
or"Default"
end
local function ensureFolder()
if not hasFile then
return false
end
return pcall(function()
if type(isfolder)=="function"then
if not isfolder("AgonyHub_Configs")then
makefolder("AgonyHub_Configs")
end
if not isfolder(folder)then
makefolder(folder)
end
else
pcall(
makefolder,
"AgonyHub_Configs"
)
pcall(
makefolder,
folder
)
end
end)
end
local function configData()
local f={}
for k,v in pairs(flags)do
f[k]=v
end
return{
Version="11.9.194",
ConfigName=cleanName(configBox.Text),
Main=f,
Trade=settingsUI.getTradeConfig and settingsUI.getTradeConfig()or nil,
Webhook=settingsUI.getWebhookConfig and settingsUI.getWebhookConfig()or nil,
Island=islands[selectedIsland]and islands[selectedIsland][1]or"Spawn",
Egg=eggSelected,
NormalEgg=settingsUI.normalHatchEgg,
EventEgg=settingsUI.eventHatchEgg,
Appearance=hub:GetUISettings(),
AutoDeleteEnabled=settingsUI.getDeleteEnabled(),
Craft=settingsUI.getCraftConfig and settingsUI.getCraftConfig()or nil,
Enchant=settingsUI.getEnchantConfig and settingsUI.getEnchantConfig()or nil,
DeleteRarity=settingsUI.getDeleteRarity(),
DeleteMutation=settingsUI.getDeleteMutation and settingsUI.getDeleteMutation()or"",
AutoClaimIndex=settingsUI.indexIsOn(),
HideIndexRewards=settingsUI.indexHideIsOn(),
AutoEgg=eggMode=="Egg"and not settingsUI.isEventEgg(eggSelected),
AutoTreasure=settingsUI.treasureIsOn(),
TreasureQuantity=settingsUI.treasureQuantityPreference,
HatchQuantity=settingsUI.hatchQuantityPreference,
EventHatchQuantity=settingsUI.eventQuantityPreference,
Movement=settingsUI.getMovementConfig(),
Render=settingsUI.getRenderConfig(),
AutoBuyIsland=settingsUI.islandBuyIsOn(),
AutoEvent=eggMode=="Egg"and settingsUI.isEventEgg(eggSelected),
InfiniteJump=infiniteJump,
Optimizer=optimizeEnabled,
AutoLoad=autoLoad,
HideEggAnimation=hideEggEnabled,
HideDamage=hideDamageEnabled,
HideTap=hideTapEnabled,
AutoHoldReveal=settingsUI.reveal.isHold(),
SkipSecretCutscene=settingsUI.reveal.isSkip(),
AutoSkillTree=settingsUI.skillTreeIsOn(),
AutoShrine=settingsUI.shrineIsOn(),
ShrineBlessing=settingsUI.getShrineBlessing(),
AntiAFK=settingsUI.antiAfkIsOn()
}
end
local function applyDataCore(data)
if type(data)~="table"then
return false
end
for _,setter in pairs(setters)do
setter(false)
end
setEgg(false)
settingsUI.setEventHatch(false)
settingsUI.setTreasure(false)
settingsUI.setTreasureQuantity(data.TreasureQuantity)
settingsUI.setIndex(false)
if type(data.ConfigName)=="string"then
configBox.Text=cleanName(data.ConfigName)
end
if type(data.Appearance)=="table"then hub:ApplyUISettings(data.Appearance)end
if setHideEgg then setHideEgg(data.HideEggAnimation==true)end
if setHideDamage then setHideDamage(data.HideDamage==true)end
if setHideTap then setHideTap(data.HideTap==true)end
if type(data.AutoHoldReveal)=="boolean"then
settingsUI.reveal.setHold(data.AutoHoldReveal)
end
if type(data.SkipSecretCutscene)=="boolean"then
settingsUI.reveal.setSkip(data.SkipSecretCutscene)
end
settingsUI.setSkillTree(data.AutoSkillTree==true)
settingsUI.setShrine(false)
settingsUI.setShrineBlessing(data.ShrineBlessing or"Golden")
if type(data.AntiAFK)=="boolean"then
settingsUI.setAntiAfk(data.AntiAFK)
end
local normal=data.NormalEgg or data.Egg
if type(normal)~="string"or not eggs[normal]then normal="Basic"end
settingsUI.normalHatchEgg=normal
eggSelected=normal
eggSelect.Text=normal.." Egg"
local eventEgg=settingsUI.isEventEgg(data.EventEgg)and data.EventEgg
or(settingsUI.isEventEgg(data.Egg)and data.Egg or"Elf")
settingsUI.selectEventEgg(eventEgg)
settingsUI.setHatchQuantity(data.HatchQuantity)
settingsUI.setEventQuantity(data.EventHatchQuantity)
settingsUI.refreshEventHatch()
if settingsUI.setDeleteEnabled then settingsUI.setDeleteEnabled(false)end
settingsUI.setDeleteRarity(data.DeleteRarity or"")
if settingsUI.setDeleteMutation then
settingsUI.setDeleteMutation(data.DeleteMutation or"")
end
if settingsUI.setDeleteEnabled then settingsUI.setDeleteEnabled(data.AutoDeleteEnabled==true)end
setJump(
data.InfiniteJump==true
)
setOptimizer(
data.Optimizer==true
)
if settingsUI.setWhite then settingsUI.setWhite(false)end
do
local movement=type(data.Movement)=="table"and data.Movement or{}
settingsUI.setWalkSpeedValue(movement.WalkSpeedValue or 60)
settingsUI.setAntiKnockback(movement.AntiKnockback==true)
settingsUI.setNoclip(movement.Noclip==true)
settingsUI.setWalkSpeed(movement.WalkSpeedEnabled==true)
local render=type(data.Render)=="table"and data.Render or{}
settingsUI.setRenderColor(render.Color=="Black"and"Black"or"White")
settingsUI.setWhite(render.Disabled==true)
end
if type(data.Island)=="string"then
for index,entry in ipairs(islands)do
if entry[1]==data.Island then
selectedIsland=index
islandSelect.Text=data.Island
break
end
end
end
if type(data.Trade)=="table"and settingsUI.applyTradeConfig then
pcall(settingsUI.applyTradeConfig,data.Trade)
end
if type(data.Webhook)=="table"and settingsUI.applyWebhookConfig then
pcall(settingsUI.applyWebhookConfig,data.Webhook)
end
if type(data.AutoLoad)=="boolean"and data.AutoLoad~=autoLoad and setAutoload then
pcall(setAutoload,data.AutoLoad)
end
if type(data.Main)=="table"then
for k,setter in pairs(setters)do
if data.Main[k]==true then
setter(true)
end
end
end
settingsUI.setIndex(data.AutoClaimIndex==true)
if type(data.AutoBuyIsland)=="boolean"then
settingsUI.setIslandBuy(false)
settingsUI.setIslandBuy(data.AutoBuyIsland)
end
settingsUI.setShrine(data.AutoShrine==true)
if (data.AutoEvent==true or data.AutoEgg==true and settingsUI.isEventEgg(data.Egg))
and(settingsUI.isEventEgg(data.EventEgg)or settingsUI.isEventEgg(data.Egg))then
settingsUI.setEventHatch(true)
elseif data.AutoEgg==true and not settingsUI.legacyEventEgg(data.Egg)and not settingsUI.isEventEgg(data.Egg)then
setEgg(true)
end
if settingsUI.applyCraftConfig then
pcall(settingsUI.applyCraftConfig,type(data.Craft)=="table"and data.Craft or{})
end
if settingsUI.applyEnchantConfig then
pcall(settingsUI.applyEnchantConfig,type(data.Enchant)=="table"and data.Enchant or{})
end
return true
end
local function applyData(data)
local earlier=restoringConfig
restoringConfig=true
local ok,applied=pcall(applyDataCore,data)
local treasureOK,treasureError=pcall(function()
if type(data)~="table"then return end
local desired=data.AutoTreasure==true
settingsUI.setTreasure(desired)
if settingsUI.treasureIsOn()~=desired then error("AUTO TREASURE APPLY MISMATCH")end
end)
restoringConfig=earlier
if not treasureOK then error(treasureError)end
if not ok then error(applied)end
if applied==true and type(configStateChanged)=="function"then
configStateChanged()
end
return applied
end
local function beginManualConfig()
local deadline=os.clock()+12
while restoringConfig and alive and os.clock()<deadline do task.wait(0.05)end
if restoringConfig or not alive then return false end
manualConfigStarted=true
autoLoadReady=true
return true
end
do
local keyOrder={"best","tap","chest","quest","rebirth","boss"}
local digits="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local function base36(n)
n=math.floor(n)
if n==0 then return"0"end
local out=""
repeat
local d=n%36
out=digits:sub(d+1,d+1)..out
n=math.floor(n/36)
until n==0
return out
end
function settingsUI.encodeCompact()
local i=1
for j,item in ipairs(raw)do
if item[1]==eggSelected then i=j break end
end
if eggSelected=="Elf"then i=#raw+2 elseif eggSelected=="Bauble"then i=#raw+3 end
local bits=0
for index,key in ipairs(keyOrder)do
if flags[key]then bits+=2^(index-1)end
end
if infiniteJump then bits+=2^6 end
if optimizeEnabled then bits+=2^7 end
if eggMode=="Egg"then bits+=2^8 end
if settingsUI.reveal.isHold()then bits+=2^12 end
if settingsUI.reveal.isSkip()then bits+=2^13 end
if settingsUI.skillTreeIsOn()then bits+=2^14 end
if hideEggEnabled then bits+=2^15 end
if hideDamageEnabled then bits+=2^16 end
if settingsUI.shrineIsOn()then bits+=2^17 end
if hideTapEnabled then bits+=2^18 end
return"AG2-"..base36(i).."-"..base36(bits)
end
function settingsUI.decodeCompact(code)
local a,b=tostring(code):upper():match("^AG2%-([0-9A-Z]+)%-([0-9A-Z]+)$")
if not a then return nil end
local i,bits=tonumber(a,36),tonumber(b,36)
if not i or not bits or i<1 or i>#raw+3 or bits<0 or bits>524287 then
return nil
end
local function hasBit(n)return math.floor(bits/2^n)%2==1 end
local main={}
for index,key in ipairs(keyOrder)do main[key]=hasBit(index-1)end
local name=raw[i]and raw[i][1]or(i==#raw+2 and "Elf"or(i==#raw+3 and "Bauble"or "Basic"))
return{
Main=main,
Egg=name,
EventEgg=settingsUI.isEventEgg(name)and name or nil,
AutoEgg=hasBit(8)and i~=#raw+1 and not settingsUI.isEventEgg(name),
AutoEvent=hasBit(8)and settingsUI.isEventEgg(name),
AutoHoldReveal=hasBit(12),SkipSecretCutscene=hasBit(13),
AutoSkillTree=hasBit(14),HideEggAnimation=hasBit(15),
HideDamage=hasBit(16),AutoShrine=hasBit(17),HideTap=hasBit(18),
InfiniteJump=hasBit(6),Optimizer=hasBit(7)
}
end
end
local function saveMeta()
if not ensureFolder()then return false end
local ok,contents=pcall(function()
return Http:JSONEncode({Name=cleanName(configBox.Text),AutoLoad=autoLoad})
end)
if not ok then return false end
local mainOK,result=pcall(writefile,folder.."/_meta.json",contents)
pcall(writefile,localMetaBackup,contents)
return mainOK and result~=false
end
setAutoload=toggle(autoloadRow,function(v)
if v and not hasFile then error("Auto Load requires a persistent file API")end
autoLoad=v
local persisted=saveMeta()
if not persisted then consoleWarn("[AGONY CONFIG] Auto Load preference could not be saved")end
if v and not restoringConfig and type(settingsUI.saveCurrentConfig)=="function"then
local saved,reason=settingsUI.saveCurrentConfig()
if not saved then consoleWarn("[AGONY CONFIG] Auto Load snapshot not saved:",reason)end
end
end)
do
local configIndexPath=folder.."/_index.json"
local function listSavedConfigs()
local names,seen={},{}
local function add(name)
if type(name)~="string"or not name:match("^[%w_%-]+$")
or name:sub(1,1)=="_"then return end
local path=folder.."/"..name..".json"
if settingsUI.configFileExists(path)~=true then return end
local ok,data=pcall(function()return Http:JSONDecode(readfile(path))end)
if not ok or type(data)~="table"
or(type(data.Main)~="table"and data.AutoEgg==nil
and data.AutoEvent==nil)then return end
if not seen[name]then
seen[name]=true
table.insert(names,name)
end
end
if hasFile and type(listfiles)=="function"then
local ok,paths=pcall(listfiles,folder)
if ok and type(paths)=="table"then
for _,path in ipairs(paths)do
local p=tostring(path):gsub("\\","/")
add(p:match("/([%w_%-]+)%.json$"))
end
end
end
if settingsUI.configFileExists(configIndexPath)==true then
local ok,manifest=pcall(function()
return Http:JSONDecode(readfile(configIndexPath))
end)
if ok and type(manifest)=="table"then
for _,name in ipairs(manifest)do add(name)end
end
end
if settingsUI.configFileExists(folder.."/"..cleanName(configBox.Text)..".json")==true then
add(cleanName(configBox.Text))
end
table.sort(names)
return names
end
local function persistConfigIndex(name)
if not hasFile then return false end
local list=listSavedConfigs()
if not table.find(list,name)then table.insert(list,name)end
table.sort(list)
return pcall(function()
writefile(configIndexPath,Http:JSONEncode(list))
end)
end
local lastSavedBody,lastSavedPath=nil,nil
local function saveCurrentConfig()
if not ensureFolder()then return false,"NO FILE API"end
local name=cleanName(configBox.Text)
configBox.Text=name
local path=folder.."/"..name..".json"
local snapshot=configData()
snapshot.ConfigName=name
local serialOK,body=pcall(function()return Http:JSONEncode(snapshot)end)
if not serialOK or type(body)~="string"then return false,"ENCODE FAILED"end
if lastSavedPath==path and lastSavedBody==body and settingsUI.configFileExists(path)==true then
return saveMeta(),"ALREADY SAVED"
end
local ok,result=pcall(writefile,path,body)
if not ok or result==false then return false,"SAVE FAILED"end
local verified,valid=pcall(function()
if not isfile(path)then return false end
local stored=Http:JSONDecode(readfile(path))
return type(stored)=="table"and stored.ConfigName==name
and stored.AutoLoad==autoLoad
and stored.AutoTreasure==snapshot.AutoTreasure
and stored.TreasureQuantity==snapshot.TreasureQuantity
and stored.AutoEgg==snapshot.AutoEgg
and stored.AutoEvent==snapshot.AutoEvent
and stored.NormalEgg==snapshot.NormalEgg
and stored.EventEgg==snapshot.EventEgg
and stored.HatchQuantity==snapshot.HatchQuantity
and stored.EventHatchQuantity==snapshot.EventHatchQuantity
and type(stored.Appearance)=="table"
and stored.Appearance.UIScale==snapshot.Appearance.UIScale
and stored.Appearance.UITransparency==snapshot.Appearance.UITransparency
and stored.Appearance.HideUsername==snapshot.Appearance.HideUsername
end)
if not verified or not valid then return false,"SAVE FAILED"end
pcall(writefile,localConfigBackup,body)
lastSavedPath,lastSavedBody=path,body
local metaOK=saveMeta()
local indexOK=persistConfigIndex(name)
if not metaOK or not indexOK then
return true,"FILE SAVED"
end
return true,"SAVED"
end
settingsUI.saveCurrentConfig=saveCurrentConfig
local configSaveGeneration=0
configStateChanged=function()
if not alive or not autoLoad or restoringConfig or not autoLoadReady then return end
configSaveGeneration+=1
local generation=configSaveGeneration
task.delay(0.65,function()
if not alive or not autoLoad or restoringConfig or not autoLoadReady
or generation~=configSaveGeneration then return end
local ok,saved,reason=pcall(saveCurrentConfig)
if not ok or not saved then
consoleWarn("[AGONY CONFIG] Auto Save error:",tostring(not ok and saved or reason))
end
end)
end
task.spawn(function()
while alive do
task.wait(6)
if alive and autoLoad and autoLoadReady and not restoringConfig then
local ok,saved,reason=pcall(saveCurrentConfig)
if not ok or not saved then
consoleWarn("[AGONY CONFIG] Periodic Auto Save failed:",tostring(not ok and saved or reason))
end
end
end
end)
local function openConfigFiles()
settingsUI.configFilesList.Visible=not settingsUI.configFilesList.Visible
if not settingsUI.configFilesList.Visible then return end
for _,obj in ipairs(settingsUI.configFilesList:GetChildren())do
if obj:IsA("GuiButton")or obj:IsA("TextLabel")then obj:Destroy()end
end
local ok,files=pcall(listSavedConfigs)
if not ok then files={} end
if#files==0 then
local empty=label(settingsUI.configFilesList,"NO SAVED CONFIGS",
UDim2.new(1,-8,0,28),nil,10)
empty.TextColor3=C.muted
empty.LayoutOrder=1
return
end
for i,name in ipairs(files)do
local b=button(settingsUI.configFilesList,name,
UDim2.new(1,-10,0,26))
b.LayoutOrder=i
b.TextSize=11
b.TextXAlignment=Enum.TextXAlignment.Left
b.MouseButton1Click:Connect(function()
configBox.Text=name
settingsUI.configFilesList.Visible=false
end)
end
end
on(settingsUI.configFilesButton.MouseButton1Click,openConfigFiles)
on(saveButton.MouseButton1Click,function()
local called,ok,result=pcall(saveCurrentConfig)
notice(saveButton,called and(result or(ok and"SAVED"or"SAVE FAILED"))or"SAVE FAILED")
end)
end
local SHARED_PREFIX="AGONYCFG4-"
local SHARED_ALPHABET="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local SHARED_MAIN_KEYS={"best","tap","chest","quest","rebirth","boss"}
local function sharedHasBit(value,bit)
return math.floor(value/(2^bit))%2==1
end
local function sharedChecksum(source)
local a,b=1,0
for i=1,#source do
a=(a+source:byte(i))%65521
b=(b+a)%65521
end
return string.format("%08X",b*65536+a)
end
local function sharedEncode64(source)
local result={}
for i=1,#source,3 do
local a,b,c=source:byte(i,i+2)
local value=a*65536+(b or 0)*256+(c or 0)
local p=math.floor(value/262144)%64
local q=math.floor(value/4096)%64
local r=math.floor(value/64)%64
local t=value%64
result[#result+1]=SHARED_ALPHABET:sub(p+1,p+1)
result[#result+1]=SHARED_ALPHABET:sub(q+1,q+1)
if b then result[#result+1]=SHARED_ALPHABET:sub(r+1,r+1)end
if c then result[#result+1]=SHARED_ALPHABET:sub(t+1,t+1)end
end
return table.concat(result)
end
local sharedLookup={}
for i=1,#SHARED_ALPHABET do
sharedLookup[SHARED_ALPHABET:sub(i,i)]=i-1
end
local function sharedDecode64(source)
if#source==0 or#source%4==1 then return nil end
local result={}
for i=1,#source,4 do
local x,y,z,w=source:sub(i,i),source:sub(i+1,i+1),
source:sub(i+2,i+2),source:sub(i+3,i+3)
local a,b=sharedLookup[x],sharedLookup[y]
local c=(z=="")and 0 or sharedLookup[z]
local d=(w=="")and 0 or sharedLookup[w]
if a==nil or b==nil or c==nil or d==nil then return nil end
local value=a*262144+b*4096+c*64+d
result[#result+1]=string.char(math.floor(value/65536)%256)
if z~=""then result[#result+1]=string.char(math.floor(value/256)%256)end
if w~=""then result[#result+1]=string.char(value%256)end
end
return table.concat(result)
end
local function sharedEncodeConfig(config)
local main,opts=0,0
local trade=type(config.Trade)=="table"and config.Trade or{}
local webhook=type(config.Webhook)=="table"and config.Webhook or{}
for i,key in ipairs(SHARED_MAIN_KEYS)do
if type(config.Main)=="table"and config.Main[key]==true then
main+=2^(i-1)
end
end
local switches={
config.AutoEgg,config.AutoEvent,config.InfiniteJump,
config.Optimizer,config.AutoLoad,config.HideEggAnimation,
config.HideDamage,config.AutoHoldReveal,config.SkipSecretCutscene,
config.AutoSkillTree,config.AutoShrine,config.AntiAFK,
trade.AutoTrade,trade.AutoAcceptTrade,webhook.Enabled,
config.HideTap
}
for i=1,16 do
if switches[i]==true then opts+=2^(i-1)end
end
local packed={
4,tostring(config.ConfigName or"Default"),main,opts,
tonumber(trade.TargetUserId)or 0,
tostring(trade.TargetUsername or""),
tostring(webhook.URL or""),
tostring(config.Island or"Spawn"),
tostring(config.Egg or"Basic"),
tostring(trade.Rarity or"Secret"),
tostring(config.ShrineBlessing or"Golden"),
tostring(config.DeleteRarity or""),
tostring(config.DeleteMutation or""),
config.AutoClaimIndex==true,config.HideIndexRewards~=false,
config.AutoBuyIsland==true,
config.AutoDeleteEnabled==true,
type(config.Craft)=="table"and config.Craft or{},
type(config.Enchant)=="table"and config.Enchant or{},
{Mythic=tonumber(trade.Thresholds and trade.Thresholds.Mythic)or 50,
Godly=tonumber(trade.Thresholds and trade.Thresholds.Godly)or 20},
false,
{AutoTreasure=config.AutoTreasure==true,TreasureQuantity=settingsUI.normalizeTreasureQuantity(config.TreasureQuantity),HatchQuantity=settingsUI.normalizeHatchQuantity(config.HatchQuantity),
EventHatchQuantity=settingsUI.normalizeHatchQuantity(config.EventHatchQuantity),
NormalEgg=config.NormalEgg,EventEgg=config.EventEgg,Appearance=type(config.Appearance)=="table"and config.Appearance or nil,
AutoTradeItem=trade.AutoTradeItem==true,ItemTradeAmount=tonumber(trade.ItemTradeAmount)or 1,ItemTradeId=type(trade.ItemTradeId)=="string"and trade.ItemTradeId or"PirateVaultKey",
Movement=type(config.Movement)=="table"and config.Movement or{},
Render=type(config.Render)=="table"and config.Render or{}}
}
local json=Http:JSONEncode(packed)
return SHARED_PREFIX..sharedEncode64(json).."-"..sharedChecksum(json)
end
local function sharedDecodeConfig(input)
if type(input)~="string"or input:match("^%s*$")then
return nil,"EMPTY CODE"
end
local code=input:match("^%s*(.-)%s*$")
if code:sub(1,3)=="```"then
code=code:gsub("^```[^\n]*\n",""):gsub("%s*```%s*$","")
end
code=code:match("^%s*(.-)%s*$")
code=code:gsub("^`+",""):gsub("`+$","")
code=code:match("^%s*(.-)%s*$")
if code:sub(1,#SHARED_PREFIX):upper()==SHARED_PREFIX or code:sub(1,10):upper()=="AGONYCFG3-"then
local compact=code:gsub("[%s`]","")
if compact:sub(1,#SHARED_PREFIX):upper()==SHARED_PREFIX then
compact=SHARED_PREFIX..compact:sub(#SHARED_PREFIX+1)
elseif compact:sub(1,10):upper()=="AGONYCFG3-"then
compact="AGONYCFG3-"..compact:sub(11)
end
if#compact>16000 then return nil,"CODE TOO LONG"end
local payload,sum=compact:match("^AGONYCFG4%-([A-Za-z0-9_-]+)%-([0-9A-Fa-f]+)$")
if not payload or not sum or#sum~=8 then
payload,sum=compact:match("^AGONYCFG3%-([A-Za-z0-9_-]+)%-([0-9A-Fa-f]+)$")
end
if not payload or not sum or#sum~=8 then
return nil,"CODE CUT OFF"
end
local json=sharedDecode64(payload)
if not json then return nil,"BAD CODE TEXT"end
if sharedChecksum(json)~=sum:upper()then
return nil,"CODE DAMAGED"
end
local ok,packed=pcall(function()return Http:JSONDecode(json)end)
if not ok or type(packed)~="table"or(packed[1]~=3 and packed[1]~=4)
or type(packed[2])~="string"or type(packed[3])~="number"
or type(packed[4])~="number"or type(packed[6])~="string"
or type(packed[7])~="string"or type(packed[8])~="string"
or type(packed[9])~="string"
or packed[3]<0 or packed[3]>63
or packed[4]<0 or packed[4]>=65536 then
return nil,"BAD CODE DATA"
end
local main={}
for i,key in ipairs(SHARED_MAIN_KEYS)do
main[key]=sharedHasBit(packed[3],i-1)
end
local bit=function(index)return sharedHasBit(packed[4],index)end
local uid=tonumber(packed[5])or 0
local buyPreference
if packed[1]==4 and type(packed[16])=="boolean"then buyPreference=packed[16]end
local extension=packed[1]==4 and type(packed[22])=="table"and packed[22]or{}
local legacyEvent=settingsUI.legacyEventEgg(packed[9])
local eventEgg=settingsUI.isEventEgg(packed[9])
local selectedEvent=settingsUI.isEventEgg(extension.EventEgg)and extension.EventEgg or(eventEgg and packed[9]or nil)
return{
Version="11.9.194",
ConfigName=packed[2],
Main=main,
Trade={
TargetUserId=uid>0 and uid or nil,
TargetUsername=packed[6],
Rarity=type(packed[10])=="string"and packed[10]or"Secret",
Thresholds=packed[1]==4 and type(packed[20])=="table"and packed[20]or nil,
AutoTrade=bit(12),AutoAcceptTrade=bit(13),
AutoTradeItem=extension.AutoTradeItem==true,ItemTradeAmount=tonumber(extension.ItemTradeAmount)or 1,ItemTradeId=type(extension.ItemTradeId)=="string"and extension.ItemTradeId or"PirateVaultKey"
},
Webhook={URL=packed[7],Enabled=bit(14)},
Island=packed[8],Egg=legacyEvent and "Basic"or packed[9],
ShrineBlessing=({Golden=true,Luck=true,AutoClicker=true})[packed[11]]and packed[11]or"Golden",
DeleteRarity=type(packed[12])=="string"and packed[12]or"",
DeleteMutation=packed[1]==4 and type(packed[13])=="string"and packed[13]or(packed[1]==3 and"Normal"or""),
AutoClaimIndex=(packed[1]==4 and packed[14]==true)or(packed[1]==3 and packed[13]==true),
HideIndexRewards=(packed[1]==4 and packed[15]~=false)or(packed[1]==3 and packed[14]~=false),
AutoEgg=bit(0)and not eventEgg and not legacyEvent,
AutoEvent=(bit(1)or(bit(0)and eventEgg))and selectedEvent~=nil,
NormalEgg=extension.NormalEgg or(not eventEgg and not legacyEvent and packed[9]or"Basic"),
EventEgg=selectedEvent or"Elf",
Appearance=type(extension.Appearance)=="table"and extension.Appearance or nil,
AutoTreasure=extension.AutoTreasure==true,
TreasureQuantity=settingsUI.normalizeTreasureQuantity(extension.TreasureQuantity),
HatchQuantity=settingsUI.normalizeHatchQuantity(extension.HatchQuantity),
EventHatchQuantity=settingsUI.normalizeHatchQuantity(extension.EventHatchQuantity),
Movement=type(extension.Movement)=="table"and extension.Movement or nil,
Render=type(extension.Render)=="table"and extension.Render or nil,
AutoBuyIsland=buyPreference,
AutoDeleteEnabled=packed[1]==4 and packed[17]==true,
Craft=packed[1]==4 and type(packed[18])=="table"and packed[18]or nil,
Enchant=packed[1]==4 and type(packed[19])=="table"and packed[19]or nil,
InfiniteJump=bit(2),Optimizer=bit(3),
AutoLoad=bit(4),HideEggAnimation=bit(5),
HideDamage=bit(6),AutoHoldReveal=bit(7),
SkipSecretCutscene=bit(8),AutoSkillTree=bit(9),
AutoShrine=bit(10),AntiAFK=bit(11),HideTap=bit(15)
},nil
end
local head=code:sub(1,10):upper()
if head=="AGONYCFG2|"or head=="AGONYCFG1|"then
local ok,decoded=pcall(function()
return Http:JSONDecode(code:sub(11))
end)
if not ok or type(decoded)~="table"or type(decoded.Config)~="table"then
return nil,"OLD CODE CUT"
end
local data=decoded.Config
if type(decoded.Name)=="string"then data.ConfigName=decoded.Name end
return data,nil
end
local legacy=settingsUI.decodeCompact(code:upper())
if legacy then return legacy,nil end
return nil,"INVALID CODE"
end
local function clipboardFunction(code)
for _,fn in pairs({setclipboard=setclipboard,toclipboard=toclipboard})do
if type(fn)=="function"then
local ok,result=pcall(fn,code)
if ok and result~=false then return true end
end
end
return false
end
on(copyButton.MouseButton1Click,function()
local ok,code=pcall(function()
task.wait()
local config=configData()
local portable=sharedEncodeConfig(config)
local decoded,problem=sharedDecodeConfig(portable)
if not decoded then error(problem or"ENCODE FAILED")end
if decoded.AutoDeleteEnabled~=config.AutoDeleteEnabled
or decoded.DeleteRarity~=config.DeleteRarity
or decoded.DeleteMutation~=config.DeleteMutation then
error("AUTO DELETE CONFIG MISMATCH")
end
if decoded.AutoTreasure~=config.AutoTreasure
or decoded.TreasureQuantity~=config.TreasureQuantity
or decoded.AutoEgg~=config.AutoEgg
or decoded.AutoEvent~=config.AutoEvent
or decoded.NormalEgg~=config.NormalEgg
or decoded.EventEgg~=config.EventEgg
or decoded.HatchQuantity~=config.HatchQuantity
or decoded.EventHatchQuantity~=config.EventHatchQuantity then
error("TREASURE OR HATCH CONFIG MISMATCH")
end
for _,key in ipairs({"Movement","Render","Appearance"})do
if type(decoded[key])~="table"then error("CONFIG MISSING "..key)end
for k,v in pairs(config[key])do
if decoded[key][k]~=v then error("CONFIG MISMATCH "..key.."."..k)end
end
end
return portable
end)
if not ok or type(code)~="string"then
notice(copyButton,"ENCODE ERROR")
return
end
if clipboardFunction(code)then
notice(copyButton,"COPIED")
else
local box=settingsUI.pasteBox
box.Text=code
pcall(function()
box:CaptureFocus()
box.CursorPosition=#code+1
box.SelectionStart=1
end)
notice(copyButton,"COPY TEXT BELOW")
end
end)
on(loadButton.MouseButton1Click,function()
if not hasFile then notice(loadButton,"NO FILE API")return end
local name=cleanName(configBox.Text)
configBox.Text=name
local ok,data=pcall(function()
return Http:JSONDecode(readfile(folder.."/"..name..".json"))
end)
if ok and type(data)=="table"then
if not beginManualConfig()then notice(loadButton,"TRY AGAIN");return end
local okApply,applied=pcall(applyData,data)
if not okApply then consoleWarn("[AGONY CONFIG] Load error:",tostring(applied))end
notice(loadButton,(okApply and applied==true)and"LOADED"or"ERROR")
else
notice(loadButton,"NOT FOUND")
end
end)
local applyingPastedConfig=false
local resetArmedUntil=0
on(settingsUI.resetConfigButton.MouseButton1Click,function()
if applyingPastedConfig or restoringConfig then return end
if os.clock()>resetArmedUntil then
resetArmedUntil=os.clock()+4
notice(settingsUI.resetConfigButton,"CONFIRM")
return
end
resetArmedUntil=0
if not beginManualConfig()then notice(settingsUI.resetConfigButton,"TRY AGAIN");return end
applyingPastedConfig=true
local ok,result=pcall(function()
setAutoload(false)
return applyData({Main={},Egg="Basic",Island="Spawn",AutoBuyIsland=false,Appearance={UIScale=100,UITransparency=0,HideUsername=true},
AutoShrine=false,AutoEgg=false,AutoHoldReveal=false,SkipSecretCutscene=false,
AntiAFK=false,Trade={},Craft={},Enchant={},AutoLoad=false})
end)
applyingPastedConfig=false
if ok and result==true then settingsUI.pasteBox.Text=""end
notice(settingsUI.resetConfigButton,ok and result==true and"RESET DONE"or"RESET ERROR")
end)
local function applySharedConfig(data)
if not beginManualConfig()then notice(settingsUI.applyCodeButton,"TRY AGAIN");return end
local ok,applied=pcall(applyData,data)
if not ok or applied~=true then
consoleWarn("[AGONY CONFIG] Apply error:",tostring(applied))
notice(settingsUI.applyCodeButton,"APPLY ERROR")
return
end
if settingsUI.treasureIsOn()~=(data.AutoTreasure==true)then
consoleWarn("[AGONY CONFIG] Auto Treasure mismatch after import")
notice(settingsUI.applyCodeButton,"TREASURE ERROR")
return
end
local called,saved,result=pcall(settingsUI.saveCurrentConfig)
if called and saved then
notice(settingsUI.applyCodeButton,"AUTO SAVED")
else
notice(settingsUI.applyCodeButton,"APPLIED ONLY")
if not called or result~="NO FILE API"then consoleWarn("[AGONY CONFIG] Applied; local save unavailable")end
end
end
on(settingsUI.applyCodeButton.MouseButton1Click,function()
if applyingPastedConfig then return end
applyingPastedConfig=true
local ok,err=pcall(function()
local input=settingsUI.pasteBox.Text
if#input>65536 then notice(settingsUI.applyCodeButton,"CODE TOO LONG");return end
settingsUI.pasteBox:ReleaseFocus()
task.wait()
local data,reason=sharedDecodeConfig(input)
if type(data)~="table"then
notice(settingsUI.applyCodeButton,reason or"INVALID CODE")
return
end
applySharedConfig(data)
end)
applyingPastedConfig=false
if not ok then
warn("[AGONY CONFIG] Paste/apply error:",tostring(err):sub(1,160))
notice(settingsUI.applyCodeButton,"APPLY ERROR")
end
end)
on(configBox.FocusLost,function()
if autoLoad and autoLoadReady and not restoringConfig then
local ok,saved,reason=pcall(settingsUI.saveCurrentConfig)
if not ok or not saved then
consoleWarn("[AGONY CONFIG] Config name save failed:",tostring(not ok and saved or reason))
end
end
end)
task.defer(function()
if manualConfigStarted or not hasFile or not ensureFolder()then
autoLoadReady=true
return
end
local function readJson(path)
local ok,obj=pcall(function()
if not isfile(path)then return nil end
return Http:JSONDecode(readfile(path))
end)
return ok and type(obj)=="table"and obj or nil
end
local meta=readJson(folder.."/_meta.json")or readJson(localMetaBackup)
if manualConfigStarted or type(meta)~="table"then
autoLoadReady=true
return
end
configBox.Text=cleanName(meta.Name)
if meta.AutoLoad~=true then
autoLoadReady=true
return
end
restoringConfig=true
setAutoload(true)
local path=folder.."/"..cleanName(configBox.Text)..".json"
local saved=nil
for attempt=1,5 do
if not alive then restoringConfig=false;return end
saved=readJson(path)or readJson(localConfigBackup)
if saved then break end
if attempt<5 then task.wait(0.35)end
end
if saved then
local applied,result=pcall(applyData,saved)
restoringConfig=false
if not applied or result~=true then
consoleWarn("[AGONY CONFIG] Auto Load apply failed; keeping saved file for retry")
return
end
autoLoadReady=true
local ok,success,reason=pcall(settingsUI.saveCurrentConfig)
if not ok or not success then
consoleWarn("[AGONY CONFIG] Auto Load restore saved but resave failed:",tostring(not ok and success or reason))
end
else
restoringConfig=false
local primaryExists=settingsUI.configFileExists(path)
local backupExists=settingsUI.configFileExists(localConfigBackup)
if primaryExists~=false or backupExists~=false then
consoleWarn("[AGONY CONFIG] Saved Auto Load config unreadable; NOT overwriting")
return
end
autoLoadReady=true
local ok,success=pcall(settingsUI.saveCurrentConfig)
if not ok or not success then
consoleWarn("[AGONY CONFIG] Could not create first Auto Load snapshot")
end
end
end)
do
local w=settingsUI.webhook
local webhook={
enabled=false,
listening=false,
connection=nil,
event=nil,
seen={},
queue={},
sending=false,
url="",
recentStructured={},
chatListening=false,
chatSequence=0,
eventSequence=0,
configApplied=false
}
local path=folder.."/_secret_webhook.json"
local function cleanUrl(value)
return(tostring(value or""):match("^%s*(.-)%s*$")or"")
end
local function validDiscordWebhook(value)
local url=cleanUrl(value)
return url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-%.]+%??[%w_%%=&%-]*$")~=nil
or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-%.]+%??[%w_%%=&%-]*$")~=nil
end
local function setStatus(value,color)
if not alive then return end
local ok,err=pcall(function()
if w.status.Parent then
w.status.Text=tostring(value)
w.status.TextColor3=color or C.muted
end
end)
if not ok then
warn("[AGONY WEBHOOK] Status UI unavailable:",tostring(err):sub(1,120))
end
end
local function requestFunction()
local ok,sharedRequest=pcall(findExecutorHttpRequest)
if ok and type(sharedRequest)=="function"then return sharedRequest end
for _,source in ipairs({env,_G})do
if type(source)=="table"then
for _,key in ipairs({"request","http_request","httprequest"})do
if type(source[key])=="function"then return source[key]end
end
for _,key in ipairs({"syn","http","fluxus","httpservice"})do
local group=source[key]
if type(group)=="table"and type(group.request)=="function"then
return group.request
end
end
end
end
return nil
end
local function postDiscord(message)
local url=cleanUrl(w.box.Text)
if not validDiscordWebhook(url)then return false,"INVALID URL",0 end
local send=requestFunction()
if not send then return false,"NO HTTP API",0 end
local okBody,body=pcall(function()return Http:JSONEncode(message)end)
if not okBody then return false,"JSON ERROR",0 end
local ok,result=pcall(send,{
Url=url,
Method="POST",
Headers={["Content-Type"]="application/json"},
Body=body
})
if not ok then
warn("[AGONY WEBHOOK] HTTP request error:",tostring(result):sub(1,180))
return false,"REQUEST ERROR",0
end
if type(result)~="table"then return false,"NO HTTP RESPONSE",0 end
local code=tonumber(result.StatusCode or result.status_code or result.status or result.Status)
if(code and code>=200 and code<300)
or(code==nil and result.Success==true)then
return true,"SENT",0
end
local retryDelay=0
if code==429 then
local headers=result.Headers or result.headers or{}
if type(headers)=="table"then
retryDelay=tonumber(headers["Retry-After"]or headers["retry-after"])or 0
end
local responseBody=result.Body or result.body
if retryDelay<=0 and type(responseBody)=="string"then
local decodedOk,decoded=pcall(function()return Http:JSONDecode(responseBody)end)
if decodedOk and type(decoded)=="table"then
retryDelay=tonumber(decoded.retry_after)or 0
end
end
return false,"RATE LIMITED",math.clamp(retryDelay>0 and retryDelay or 3,1,120)
end
local reason="HTTP "..tostring(code or"ERROR")
local responseBody=result.Body or result.body
if type(responseBody)=="string"and responseBody~=""then
local snippet=responseBody:gsub("[\r\n]"," "):sub(1,130)
warn("[AGONY WEBHOOK] Discord response:",reason,snippet)
else
warn("[AGONY WEBHOOK] Discord response:",reason)
end
return false,reason,0
end
local function sendQueue()
if webhook.sending then return end
webhook.sending=true
task.spawn(function()
local ok,err=pcall(function()
while alive and#webhook.queue>0 do
if not webhook.enabled then
table.clear(webhook.queue)
break
end
local item=table.remove(webhook.queue,1)
local msg=item.message
local success,reason,pause=postDiscord(msg)
local attempts=1
while not success and attempts<5 and alive and webhook.enabled
and(reason=="RATE LIMITED"or reason=="HTTP 408"
or reason=="HTTP 425"or reason=="HTTP 500"
or reason=="HTTP 502"or reason=="HTTP 503"
or reason=="HTTP 504"or reason=="HTTP 520"
or reason=="HTTP 522"or reason=="HTTP 524"
or reason=="NO HTTP RESPONSE"
or reason=="REQUEST ERROR")do
local waitSeconds=reason=="RATE LIMITED"and pause
or math.min(2^attempts,16)
attempts+=1
task.wait(waitSeconds)
if alive and webhook.enabled then
success,reason,pause=postDiscord(msg)
end
end
if webhook.enabled then
setStatus(reason,success and C.green or C.red)
end
if not success then
consoleWarn("[AGONY WEBHOOK] Discord delivery failed:",
tostring(reason),"attempts="..tostring(attempts))
end
if success and item.id and webhook.recentStructured[item.id]then
webhook.recentStructured[item.id].delivered=true
end
if not success and item.id then
webhook.seen[item.id]=nil
end
if#webhook.queue>0 then task.wait(1)end
end
end)
webhook.sending=false
if not ok then
warn("[AGONY WEBHOOK] Queue error:",tostring(err))
if alive then setStatus("SEND ERROR",C.red)end
end
end)
end
local function pushMessage(message,eventId)
if not alive or not webhook.enabled then return end
if#webhook.queue>=100 then
local discarded=table.remove(webhook.queue,1)
if discarded and discarded.id then webhook.seen[discarded.id]=nil end
consoleWarn("[AGONY WEBHOOK] Queue full: oldest unsent event dropped")
setStatus("QUEUE FULL",C.red)
end
table.insert(webhook.queue,{message=message,id=eventId})
sendQueue()
end
local function display(value,fallback)
if value==nil or value==""then return fallback or"Not reported"end
if type(value)=="table"then
local parts={}
for _,v in pairs(value)do
if type(v)=="string"or type(v)=="number"then
parts[#parts+1]=tostring(v)
end
if#parts>=4 then break end
end
return#parts>0 and table.concat(parts,", ")or(fallback or"Not reported")
end
return tostring(value):sub(1,500)
end
local function lookupField(t,keys)
if type(t)~="table"then return nil end
for _,key in ipairs(keys)do
local v=t[key]
if v~=nil and v~=""then return v end
end
return nil
end
local function commaNumber(value)
local num=tonumber(value)
if not num or num==math.huge or num==-math.huge then
return tostring(value)
end
local numberText=string.format("%.0f",num)
local sign,digits=numberText:match("^(%-?)(%d+)$")
if not digits then return numberText end
local groups={}
while#digits>3 do
table.insert(groups,1,digits:sub(-3))
digits=digits:sub(1,-4)
end
table.insert(groups,1,digits)
return sign..table.concat(groups,",")
end
local function ownData()
local ok,replica=pcall(function()
return require(RS.Controllers.Core.DataController):GetReplica()
end)
if ok and type(replica)=="table"and type(replica.Data)=="table"then
return replica.Data
end
return nil
end
local function petRecord(data)
local fromEvent=lookupField(data,{"PetData","PetInfo","PetRecord"})
if type(fromEvent)=="table"then return fromEvent end
if tonumber(data.UserId)~=player.UserId then return nil end
local id=tostring(data.PetId or"")
if id==""then return nil end
local root=ownData()
if not root then return nil end
local visited={}
local total=0
local function scan(node,depth)
if type(node)~="table"or visited[node]or depth>9
or total>=40000 then return nil end
total+=1
visited[node]=true
if tostring(node.PetId or node.Id or node.ID
or node.UUID or node.Guid or node.UniqueId or"")==id then
return node
end
if type(node[id])=="table"then return node[id]end
for key,value in pairs(node)do
if tostring(key)==id and type(value)=="table"then return value end
if type(value)=="table"then
local found=scan(value,depth+1)
if found then return found end
end
end
return nil
end
return scan(root.Pets or root.Inventory or root,0)
or scan(root,0)
end
local function petDetails(data,record)
local function species(value)
if type(value)=="table"then
value=lookupField(value,{"PetName","SpeciesName","DisplayName","Name","Species"})
end
if type(value)~="string"then return nil end
value=value:match("^%s*(.-)%s*$")or""
local low=value:lower()
if value==""or#value>100
or low=="normal"or low=="shiny"or low=="golden"
or low=="rainbow"or low=="secret"
or low=="exclusive"or low=="limited"
or low=="basic"or low=="special"then return nil end
return value
end
local pet=species(lookupField(data,{
"PetName","SpeciesName","PetSpecies","DisplayName","Pet","Name"
}))
if not pet and record then
pet=species(lookupField(record,{
"PetName","SpeciesName","PetSpecies","DisplayName","Species","Name","Pet","PetType","Type"
}))
if not pet and type(record.Pet)=="table"then
pet=species(record.Pet)
end
end
local odds=lookupField(data,{"Odds","OneIn","OneInChance","Denominator"})
or lookupField(record,{"Odds","OneIn","OneInChance","Denominator"})
if type(odds)=="number"then
if odds>0 then
odds=odds>=1 and("1 in "..commaNumber(odds))or nil
else
odds=nil
end
end
if not odds then
local probability=tonumber(lookupField(data,{"Probability"})
or lookupField(record,{"Probability"}))
if probability and probability>0 and probability<1 then
odds="1 in "..commaNumber(1/probability)
end
end
local mutation=lookupField(data,{
"Mutation","MutationName","PetMutation","Mutations","Variant"
})or lookupField(record,{
"Mutation","MutationName","PetMutation","Mutations","Variant"
})
if not mutation then
local variant=lookupField(data,{"PetTier"})or lookupField(record,{"PetTier"})
if type(variant)=="string"then
local known={normal=true,shiny=true,golden=true,
rainbow=true,glitched=true}
if known[variant:lower()]then mutation=variant end
end
end
return pet,odds,mutation
end
local function petOddsFromModule(petName,record,data,mutation)
local petsFolder=RS:FindFirstChild("Shared")
petsFolder=petsFolder and petsFolder:FindFirstChild("Pets")
local module=petsFolder and petsFolder:FindFirstChild("PetOdds")
if not module or not module:IsA("ModuleScript")then return nil end
local ok,api=pcall(require,module)
if not ok or type(api)~="table"or type(api.OneIn)~="function"then
return nil
end
local names,used={},{}
local function addName(value)
if type(value)~="string"then return end
value=value:match("^%s*(.-)%s*$")
if not value or value==""or used[value]then return end
used[value]=true
names[#names+1]=value
end
addName(petName)
addName(lookupField(record,{"Name","PetName","SpeciesName","Species"}))
addName(lookupField(data,{"PetName","SpeciesName","Name"}))
local tier=lookupField(record,{"Tier","PetTier"})
or lookupField(data,{"PetTier"})
if type(tier)~="string"or tier==""then tier=nil end
if type(mutation)~="string"or mutation==""then
mutation=nil
end
if tier and mutation and tier:lower()==mutation:lower()then
tier=nil
end
for _,name in ipairs(names)do
local callOk,base=pcall(api.OneIn,name)
if callOk then
if type(base)=="table"then
base=lookupField(base,{"OneIn","Odds","Denominator"})
end
if type(base)=="string"then
base=tonumber((base:gsub(",","")))
end
if type(base)=="number"and base>=1 and base<math.huge then
local actual=base
local needsVariant=(mutation and mutation:lower()~="normal")
or(tier and tier:lower()~="normal")
local variantConfirmed=false
if type(api.Variant)=="function"and(tier or mutation)then
local variantOk,variant=pcall(
api.Variant,math.floor(base),tier,mutation,name
)
if variantOk and type(variant)=="number"
and variant>=1 and variant<math.huge then
actual=variant
variantConfirmed=true
end
end
if needsVariant and not variantConfirmed then
return"Variant odds unavailable"
end
return"1 in "..commaNumber(actual)
end
end
end
return nil
end
local function configOdds(eggName,petName)
if type(petName)~="string"or petName==""then return nil end
local ok,cfg=pcall(function()
return require(RS.Shared.Pets.LaunchEggConfig)
end)
if not ok or type(cfg)~="table"then return nil end
local root=(type(cfg.Eggs)=="table"and cfg.Eggs[eggName])
or cfg[eggName]
if type(root)~="table"then return nil end
local seen={}
local function visit(node,depth,keyName)
if type(node)~="table"or seen[node]or depth>6 then return nil end
seen[node]=true
local name=lookupField(node,{"PetName","Species","Pet","Name","DisplayName"})
if type(name)=="table"then name=lookupField(name,{"Name","PetName"})end
if(type(name)=="string"and name==petName)or keyName==petName then
local value=lookupField(node,{"OneIn","Odds","Denominator","OneInChance"})
if type(value)=="number"and value>0 then
if value>=1 then return"1 in "..commaNumber(value)end
elseif type(value)=="string"and value~=""then
return value
end
end
for key,child in pairs(node)do
if type(child)=="table"then
local match=visit(child,depth+1,tostring(key))
if match then return match end
end
end
return nil
end
return visit(root,0,nil)
end
local function totalHatches(data)
local keys={
"TotalHatches","TotalEggsHatched","TotalEggHatches","EggsHatched",
"EggsOpened","TotalEggsOpened","PetHatches","Hatches"
}
local v=lookupField(data,keys)
if type(v)=="number"then return commaNumber(v)end
if type(v)=="string"and v:match("^%d+$")then return commaNumber(v)end
for _,key in ipairs(keys)do
local a=player:GetAttribute(key)
if type(a)=="number"then return commaNumber(a)end
local board=player:FindFirstChild("leaderstats")
local stat=board and board:FindFirstChild(key)
if stat and(stat:IsA("IntValue")or stat:IsA("NumberValue"))then
return commaNumber(stat.Value)
end
end
local root=ownData()
if root then
for _,node in ipairs({root,root.Stats or{},root.Statistics or{},
root.PetStats or{},root.EggStats or{},root.Progress or{}})do
local n=lookupField(node,keys)
if type(n)=="number"then return commaNumber(n)end
if type(n)=="string"and n:match("^%d+$")then return commaNumber(n)end
end
end
return nil
end
local avatarCache={}
local function getAvatar(userId)
if not userId then return nil end
if avatarCache[userId]then return avatarCache[userId]end
local url="https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds="
..tostring(userId).."&size=150x150&format=Png&isCircular=false"
local req=requestFunction()
if req then
local ok,response=pcall(req,{
Url=url,Method="GET",Timeout=8
})
if ok and type(response)=="table"then
local body=response.Body or response.body
local good,parsed=pcall(function()return Http:JSONDecode(body)end)
if good and type(parsed)=="table"and type(parsed.data)=="table"
and type(parsed.data[1])=="table"then
local image=parsed.data[1].imageUrl
if type(image)=="string"and image:match("^https://")then
avatarCache[userId]=image
return image
end
end
end
end
return"https://www.roblox.com/headshot-thumbnail/image?userId="
..tostring(userId).."&width=150&height=150&format=png"
end
local function resolveUsername(userId)
if not userId then return"Unknown Player"end
local target=Players:GetPlayerByUserId(userId)
if target then return target.Name end
local ok,name=pcall(function()
return Players:GetNameFromUserIdAsync(userId)
end)
return(ok and type(name)=="string"and name~="")
and name or("User "..tostring(userId))
end
local function secretEmbed(data,userId,username,avatar,petName,odds,mutation,hatches)
local egg=display(data.Egg,"Unknown")
local rarity=display(data.Rarity,"Secret")
local now=os.time()
local profile="https://www.roblox.com/users/"..tostring(userId).."/profile"
local hatchCount=display(hatches,"Unknown")
local emb={
author={name="HATCHED FROM "..egg.." EGG"},
title=username.." ("..tostring(userId)..")",
url=profile,
description="**SECRET PET HATCHED!**",
color=16753920,
fields={
{name="Pet Name",value=display(petName,"Not available"),inline=true},
{name="Odds",value=display(odds,"Not available"),inline=true},
{name="\226\128\139",value="\226\128\139",inline=false},
{name="Rarity",value=rarity,inline=true},
{name="Mutation",value=display(mutation,"Normal"),inline=true}
},
footer={
text="Total Hatches: "..hatchCount.." | AGONY HUB | "
..os.date("!%d %b %Y, %I:%M:%S %p PHT",now+28800)
},
timestamp=os.date("!%Y-%m-%dT%H:%M:%SZ",now)
}
if avatar then emb.thumbnail={url=avatar}end
return{
username="AGONY HUB",
content="@here",
allowed_mentions={parse={"everyone"}},
embeds={emb}
}
end
local function handleSecret(data)
if not alive or not webhook.enabled or type(data)~="table"then return end
if tonumber(data.UserId)~=player.UserId then return end
local rarity=tostring(data.Rarity or"")
if not rarity:lower():find("secret",1,true)then return end
local egg=tostring(data.Egg or"Unknown")
local uniqueId=tostring(data.PetId or"")
local now=os.clock()
if uniqueId==""then
local seed=tostring(data.Seed or"")
if seed~=""then
uniqueId=tostring(player.UserId)..":"..egg..":"..rarity..":"..seed
else
webhook.eventSequence+=1
uniqueId="no-id:"..tostring(webhook.eventSequence)
end
end
if webhook.seen[uniqueId]and now-webhook.seen[uniqueId]<180 then return end
webhook.seen[uniqueId]=now
for key,recent in pairs(webhook.recentStructured)do
if now-recent.at>45 then webhook.recentStructured[key]=nil end
end
webhook.recentStructured[uniqueId]={at=now,delivered=false}
local count=0
for key,last in pairs(webhook.seen)do
count+=1
if now-last>180 then webhook.seen[key]=nil end
end
if count>200 then
table.clear(webhook.seen)
webhook.seen[uniqueId]=now
end
pcall(setStatus,"MY SECRET",C.blue)
task.spawn(function()
local builtOk,built=pcall(function()
local record
for _=1,7 do
if not alive or not webhook.enabled then return end
record=petRecord(data)
if record then break end
task.wait(0.45)
end
local username=player.Name
local avatar=getAvatar(player.UserId)
local petName,odds,mutation=petDetails(data,record)
local recent=webhook.recentStructured[uniqueId]
if recent and type(petName)=="string"and petName~="Not available"then
recent.petName=petName
end
local explicitEventOdds=lookupField(data,{
"Odds","OneIn","OneInChance","Denominator"
})
if not explicitEventOdds then
local calculated=petOddsFromModule(petName,record,data,mutation)
if calculated then odds=calculated end
end
if not odds then odds=configOdds(egg,petName)end
local hatches=totalHatches(data)
return secretEmbed(data,player.UserId,username,avatar,
petName,odds,mutation,hatches)
end)
if not alive or not webhook.enabled then return end
if not builtOk then
warn("[AGONY WEBHOOK] Pet details unavailable; sending basic notification:",built)
local fallbackOk,fallback=pcall(secretEmbed,data,
player.UserId,player.Name,nil,nil,nil,
data.Mutation or data.PetTier,nil)
if not fallbackOk then return end
built=fallback
end
pushMessage(built,uniqueId)
end)
end
local function persistWebhook()
local url=cleanUrl(w.box.Text)
if not validDiscordWebhook(url)or not hasFile or not ensureFolder()then
return false
end
return pcall(function()
writefile(path,Http:JSONEncode({
URL=url,
Enabled=webhook.enabled,
SavedMode="v2"
}))
end)
end
local setWebhook=toggle(w.row,function(enabled)
if enabled then
if not validDiscordWebhook(w.box.Text)then
setStatus("INVALID URL",C.red)
error("Enter a valid Discord webhook URL first")
end
if not requestFunction()then
setStatus("NO HTTP API",C.red)
error("Executor does not expose an HTTP request function")
end
webhook.enabled=true
webhook.url=cleanUrl(w.box.Text)
setStatus((webhook.listening or webhook.chatListening)and"LISTENING"or"CONNECTING",C.green)
persistWebhook()
else
webhook.enabled=false
table.clear(webhook.queue)
setStatus("OFF",C.muted)
persistWebhook()
end
end)
settingsUI.getWebhookConfig=function()
return{URL=cleanUrl(w.box.Text),Enabled=webhook.enabled}
end
settingsUI.applyWebhookConfig=function(data)
if type(data)~="table"then return end
webhook.configApplied=true
local newUrl=cleanUrl(data.URL)
if newUrl~=""and not validDiscordWebhook(newUrl)then
setStatus("IMPORTED URL INVALID",C.red)
return
end
if webhook.enabled then pcall(setWebhook,false)end
w.box.Text=newUrl
webhook.url=newUrl
if data.Enabled==true and validDiscordWebhook(newUrl)then
local ok,err=pcall(setWebhook,true)
if not ok then warn("[AGONY WEBHOOK] Config enable failed:",err)end
else
persistWebhook()
setStatus("OFF (CONFIG)",C.muted)
end
end
on(w.box.FocusLost,function()
webhook.url=cleanUrl(w.box.Text)
if webhook.enabled and not validDiscordWebhook(webhook.url)then
setWebhook(false)
elseif validDiscordWebhook(webhook.url)then
persistWebhook()
end
end)
on(w.save.MouseButton1Click,function()
local url=cleanUrl(w.box.Text)
if not validDiscordWebhook(url)then
notice(w.save,"INVALID URL")
return
end
local ok=persistWebhook()
notice(w.save,ok and(webhook.enabled and"SAVED"or"SAVED: TURN ON")or"NO FILE API")
end)
on(w.test.MouseButton1Click,function()
if not validDiscordWebhook(w.box.Text)then
notice(w.test,"INVALID URL")
return
end
if not requestFunction()then
notice(w.test,"NO HTTP API")
return
end
notice(w.test,"SENDING")
task.spawn(function()
local example=secretEmbed(
{Egg="Royal",Rarity="Secret III"},
player.UserId,
player.Name,
getAvatar(player.UserId),
"Sample Pet (TEST)",
"1 in 1,000,000 (TEST)",
"Normal",
"123,456 (TEST)"
)
example.embeds[1].description="**TEST WEBHOOK - NOT A REAL HATCH**"
example.content=nil
example.allowed_mentions={parse={}}
local ok,reason=postDiscord(example)
if alive then
notice(w.test,ok and"SENT"or reason)
setStatus(reason,ok and C.green or C.red)
end
end)
end)
do
local chat=game:GetService("TextChatService")
local function containsWord(text,value)
local escaped=value:lower():gsub("([^%w_])","%%%1")
return text:find("%f[%w_]"..escaped.."%f[^%w_]")~=nil
end
local function observeHatchMessage(message)
if not alive or not webhook.enabled or not message then return end
if message.TextSource~=nil then return end
local raw=tostring(message.Text or""):gsub("<[^>]*>",""):gsub("[%c]"," ")
local lower=raw:lower()
local name=player.Name:lower():gsub("([^%w_])","%%%1")
local suffix=lower:match("%f[%w_]"..name.."%f[^%w_]([%s%p].*)")
if not suffix then return end
suffix=suffix:gsub("^[%s:!%-]+","")
:gsub("^has%s+",""):gsub("^just%s+","")
local action=suffix:match("^(%a+)%s+")
if not({hatched=true,obtained=true,got=true,found=true,unboxed=true})[action]
or not containsWord(suffix,"secret")then return end
local stamp=os.clock()
local messageId=tostring(message.MessageId or"")
local dedupKey=messageId~=""and("chat-id:"..messageId)or("chat-text:"..raw:sub(1,500))
if webhook.seen[dedupKey]and stamp-webhook.seen[dedupKey]<(messageId~=""and 180 or 0.75)then return end
webhook.seen[dedupKey]=stamp
for key,seenAt in pairs(webhook.seen)do
if stamp-seenAt>180 then webhook.seen[key]=nil end
end
webhook.chatSequence+=1
local eventId=dedupKey..":"..tostring(webhook.chatSequence)
task.delay(6,function()
if not alive or not webhook.enabled then return end
local best,bestDistance
for _,recent in pairs(webhook.recentStructured)do
local distance=math.abs(recent.at-stamp)
if recent.delivered and not recent.chatMatched and distance<=10
and recent.petName and containsWord(lower,recent.petName)
and(not bestDistance or distance<bestDistance)then
best,bestDistance=recent,distance
end
end
if best then best.chatMatched=true;return end
local payload=secretEmbed({Egg="Unknown",Rarity="Secret"},
player.UserId,player.Name,nil,nil,nil,nil,nil)
payload.embeds[1].description="**OWN SECRET HATCH (SYSTEM CHAT)**\n"..raw:sub(1,500)
pushMessage(payload,eventId)
end)
end
local ok=pcall(function()
on(chat.MessageReceived,function(message)
local good,err=pcall(observeHatchMessage,message)
if not good then warn("[AGONY WEBHOOK] Chat observer:",tostring(err):sub(1,120))end
end)
end)
webhook.chatListening=ok
end
local hatchFallbacks={
{name="EggHatchResult",event=nil,connection=nil,listening=false},
{name="ForcedHatchResult",event=nil,connection=nil,listening=false}
}
local function handleOwnHatchResult(packet)
if not alive or not webhook.enabled or type(packet)~="table"
or packet.Success~=true or type(packet.Pets)~="table"then return end
for _,pet in pairs(packet.Pets)do
if type(pet)=="table"and type(pet.Rarity)=="string"
and pet.Rarity:match("^Secret")then
local guid=pet.Id or pet.PetId
if type(guid)=="string"and guid~=""then
handleSecret({
UserId=player.UserId,
PetId=guid,
PetData=pet,
PetName=pet.Name,
Egg=packet.Egg,
Rarity=pet.Rarity,
Mutation=pet.Mutation,
PetTier=pet.Tier
})
end
end
end
end
task.spawn(function()
while alive do
local event=getRemote({
"RemoteServices","EggService","RE","SecretEggFlash"
})
if event and not(event:IsA("RemoteEvent")
or event:IsA("UnreliableRemoteEvent"))then event=nil end
if event~=webhook.event or(event and not webhook.connection)then
if webhook.connection then
pcall(function()webhook.connection:Disconnect()end)
webhook.connection=nil
end
webhook.event=event
webhook.listening=false
if event then
local ok,connection=pcall(function()
return event.OnClientEvent:Connect(function(...)
local eventOk,eventErr=pcall(handleSecret,...)
if not eventOk then
consoleWarn("[AGONY WEBHOOK] SecretEggFlash callback failed:",
tostring(eventErr):sub(1,180))
end
end)
end)
if ok and connection then
webhook.connection=connection
table.insert(conns,connection)
webhook.listening=true
print("[AGONY WEBHOOK] SecretEggFlash connected ("..event.ClassName..")")
else
consoleWarn("[AGONY WEBHOOK] SecretEggFlash listener unavailable")
end
end
end
for _,state in ipairs(hatchFallbacks)do
local hatchEvent=getRemote({
"RemoteServices","EggService","RE",state.name
})
if hatchEvent and not(hatchEvent:IsA("RemoteEvent")
or hatchEvent:IsA("UnreliableRemoteEvent"))then hatchEvent=nil end
if hatchEvent~=state.event or(hatchEvent and not state.connection)then
if state.connection then
pcall(function()state.connection:Disconnect()end)
state.connection=nil
end
state.event=hatchEvent
state.listening=false
if hatchEvent then
local ok,conn=pcall(function()
return hatchEvent.OnClientEvent:Connect(function(packet)
local handled,err=pcall(handleOwnHatchResult,packet)
if not handled then
consoleWarn("[AGONY WEBHOOK] "..state.name.." callback:",
tostring(err):sub(1,180))
end
end)
end)
if ok and conn then
state.connection=conn
table.insert(conns,conn)
state.listening=true
end
end
end
end
if webhook.enabled then
local listening=webhook.listening or webhook.chatListening
for _,state in ipairs(hatchFallbacks)do
listening=listening or state.listening
end
if not listening then
setStatus("WAITING REMOTE",C.red)
end
end
task.wait(2)
end
end)
task.defer(function()
if webhook.configApplied or not hasFile or not ensureFolder()then return end
local ok,saved=pcall(function()
if isfile(path)then
return Http:JSONDecode(readfile(path))
end
end)
if not webhook.configApplied and ok and type(saved)=="table"
and type(saved.URL)=="string"and validDiscordWebhook(saved.URL)then
w.box.Text=saved.URL
webhook.url=saved.URL
if saved.Enabled==true or saved.SavedMode~="v2"then
setWebhook(true)
else
setStatus("OFF (SAVED)",C.muted)
end
end
end)
end
local function cleanup()
if not alive then return end
if settingsUI.treasureShutdown then pcall(settingsUI.treasureShutdown)end
if settingsUI.movementShutdown then pcall(settingsUI.movementShutdown)end
if settingsUI.indexShutdown then pcall(settingsUI.indexShutdown)end
if settingsUI.islandBuyShutdown then pcall(settingsUI.islandBuyShutdown)end
if settingsUI.tradeShutdown then pcall(settingsUI.tradeShutdown)end
if settingsUI.craftShutdown then pcall(settingsUI.craftShutdown)end
if settingsUI.enchantShutdown then pcall(settingsUI.enchantShutdown)end
if settingsUI.skillShutdown then pcall(settingsUI.skillShutdown)end
if settingsUI.shrineShutdown then pcall(settingsUI.shrineShutdown)end
if settingsUI.restoreEggView then pcall(settingsUI.restoreEggView)end
if settingsUI.restoreDamagePopups then pcall(settingsUI.restoreDamagePopups)end
if settingsUI.restoreTapPopups then pcall(settingsUI.restoreTapPopups)end
if settingsUI.reveal and settingsUI.reveal.shutdown then
pcall(settingsUI.reveal.shutdown)
end
alive=false
for k in pairs(flags)do
flags[k]=false
tokens[k]+=1
end
if eggMode and settingsUI.nativeAutoStop then pcall(settingsUI.nativeAutoStop,true)end
eggMode=nil
eggToken+=1
exitBoss(false)
if settingsUI.whiteOff then pcall(settingsUI.whiteOff)end
optimizerOff()
if watched.commSubscription then
local sub=watched.commSubscription
if type(sub)=="function"then
pcall(sub)
else
pcall(function()
if type(sub.Disconnect)=="function"then
sub:Disconnect()
elseif type(sub.Unsubscribe)=="function"then
sub:Unsubscribe()
end
end)
end
end
for _,c in ipairs(conns)do
pcall(function()
c:Disconnect()
end)
end
pcall(function()hub:Destroy()end)
end
_G.AGONY_DEV_CLEANUP=cleanup
_G.AgonyV85Cleanup=cleanup
_G.AgonyV7Cleanup=cleanup
env.AGONY_DEV_CLEANUP=cleanup
on(screen.Destroying,function()if alive then cleanup()end end)
hub:MarkReady()
print(
"[AGONY HUB DEV V11.9.194] Ready"
)
print(
"[AGONY] Boss priority over hatch"
)
print(
"[AGONY] Player UserId: "..uid
)
end
setupBossAndSettings()
end
local ok,err=xpcall(
launch,
function(e)
return debug
and type(debug.traceback)=="function"
and debug.traceback(tostring(e),2)
or tostring(e)
end
)
if not ok then
if startup.abort then pcall(startup.abort)end
warn("[AGONY HUB DEV V11.9.194 STARTUP ERROR]",err)
end
