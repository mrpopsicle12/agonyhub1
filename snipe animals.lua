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
local function clearOld(parent)
    if not parent then return end
    pcall(function()
        for _,gui in ipairs(parent:GetChildren()) do
            if gui:IsA("ScreenGui") and (gui.Name==rootName or gui.Name==rootName.."Floating") then gui:Destroy() end
        end
    end)
end
local hosts={}
if type(gethui)=="function" then
    local ok,host=pcall(gethui)
    if ok and typeof(host)=="Instance" then hosts[#hosts+1]=host end
end
local okCore,core=pcall(game.GetService,game,"CoreGui")
if okCore and core then hosts[#hosts+1]=core end
hosts[#hosts+1]=pg
for _,host in ipairs(hosts) do clearOld(host) end
local screen,floating,guiHost
local alive = true
local conns = {}
local Hub = {}
local identityHidden = options.HideUsername ~= false
local welcomeLabels = {}
local function on(signal, handler)
local c = signal:Connect(function(...)
    if alive and screen and screen.Parent then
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
local function insetStroke(parent,color,transparency,thickness)
    local edge=ui("Frame",parent,{Name="AgonyCardBorder",Position=UDim2.fromOffset(1,1),Size=UDim2.new(1,-2,1,-2),BackgroundTransparency=1,BorderSizePixel=0,Active=false,ZIndex=parent.ZIndex+1})
    local corner=parent:FindFirstChildOfClass("UICorner")
    if corner then ui("UICorner",edge,{CornerRadius=UDim.new(corner.CornerRadius.Scale,math.max(0,corner.CornerRadius.Offset-1))}) end
    return stroke(edge,color,transparency,thickness or 1.25)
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
floating=ui("ScreenGui",nil,{
Name=rootName.."Floating",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=2147483647,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
})
for _,root in ipairs({screen,floating}) do
    root:SetAttribute("AgonyStandaloneUI",true)
    root:SetAttribute("UiRole","Always")
    pcall(function()root.ScreenInsets=Enum.ScreenInsets.None end)
end
for _,host in ipairs(hosts) do
    local ok=pcall(function()screen.Parent=host;floating.Parent=host end)
    if ok and screen.Parent==host and floating.Parent==host then guiHost=host;break end
end
assert(guiHost,"AGONY UI: unable to mount GUI")
local function dispose(destroying)
    if not alive then return end
    alive=false
    for _,connection in ipairs(conns) do pcall(function()connection:Disconnect()end) end
    table.clear(conns)
    if destroying~=screen then pcall(function()screen:Destroy()end) end
    if destroying~=floating then pcall(function()floating:Destroy()end) end
end
table.insert(conns,screen.Destroying:Connect(function()dispose(screen)end))
table.insert(conns,floating.Destroying:Connect(function()dispose(floating)end))
local function keepVisible(root,order)
    if not alive then return end
    if root.Parent~=guiHost then pcall(function()root.Parent=guiHost end) end
    if not root.Enabled then root.Enabled=true end
    if root.DisplayOrder~=order then root.DisplayOrder=order end
    if root:GetAttribute("UiRole")~="Always" then root:SetAttribute("UiRole","Always") end
end
for _,root in ipairs({screen,floating}) do
    local order=root==screen and 2147483646 or 2147483647
    local function repair()task.defer(function()keepVisible(root,order)end)end
    table.insert(conns,root:GetPropertyChangedSignal("Enabled"):Connect(repair))
    table.insert(conns,root:GetPropertyChangedSignal("DisplayOrder"):Connect(repair))
    table.insert(conns,root:GetAttributeChangedSignal("UiRole"):Connect(repair))
    table.insert(conns,root.AncestryChanged:Connect(repair))
end
local guardTime=0
table.insert(conns,Run.Heartbeat:Connect(function(dt)
    guardTime=guardTime+dt
    if guardTime<0.2 then return end
    guardTime=0
    keepVisible(screen,2147483646);keepVisible(floating,2147483647)
end))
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
local function bindScrollCanvas(frame,layout,bottomPadding)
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
local function resize()
local cam = workspace.CurrentCamera
if not cam then
return
end
local v = cam.ViewportSize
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
ui("UIPadding",tabScroll,{PaddingLeft=UDim.new(0,2),PaddingRight=UDim.new(0,2),PaddingTop=UDim.new(0,2),PaddingBottom=UDim.new(0,4)})
bindScrollCanvas(tabScroll,tabLayout,16)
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
local outline = insetStroke(b,C.line,0.5)
tabs[name] = b
tabDecor[name] = {rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon}
on(b.MouseEnter,function() if not rail.Visible then animate(b,{BackgroundColor3=C.selected:Lerp(C.card,0.55)}) end end)
on(b.MouseLeave,function() if not rail.Visible then animate(b,{BackgroundColor3=C.card}) end end)
end
end
local profile = rounded(ui("Frame", window, {
    Size=UDim2.new(0.5,-4,1,0), BackgroundColor3=C.card,
    BorderSizePixel=0, Visible=false
}),10)
insetStroke(profile,C.line,0.08)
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
insetStroke(credits,C.line,0.08)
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
local layout = ui("UIListLayout", p, {
Padding = UDim.new(0, 8),
SortOrder = Enum.SortOrder.LayoutOrder
})
ui("UIPadding",p,{PaddingLeft=UDim.new(0,2),PaddingRight=UDim.new(0,2),PaddingTop=UDim.new(0,2),PaddingBottom=UDim.new(0,4)})
bindScrollCanvas(p,layout,24)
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
 insetStroke(frame,C.line,0.16)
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
do
    local sidebarScroll = side:FindFirstChild("AgonyTabScroll")
    if sidebarScroll and sidebarScroll:IsA("ScrollingFrame") then
        on(sidebarScroll:GetPropertyChangedSignal("CanvasPosition"), hideMenus)
    end
end
do
    local queued,touches={},{}
    local function contains(obj,pos)
        local a,size=obj.AbsolutePosition,obj.AbsoluteSize
        return pos.X>=a.X and pos.X<a.X+size.X and pos.Y>=a.Y and pos.Y<a.Y+size.Y
    end
    local function visibleAt(obj,pos)
        if not obj.Visible or not contains(obj,pos) then return false end
        local parent=obj.Parent
        while parent and parent~=window do
            if parent:IsA("GuiObject") and (not parent.Visible or ((parent.ClipsDescendants or parent:IsA("ScrollingFrame")) and not contains(parent,pos))) then return false end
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
            if visibleAt(m,pos) then return m end
        end
        local best,depth=nil,-1
        for _,obj in ipairs(window:GetDescendants()) do
            if obj:IsA("ScrollingFrame") and obj.ScrollingEnabled and visibleAt(obj,pos) then
                local n,parent=0,obj.Parent
                while parent and parent~=window do n=n+1;parent=parent.Parent end
                local limit=maxScroll(obj)
                local y=obj.CanvasPosition.Y
                local move=delta==0 or (delta>0 and y>0.5) or (delta<0 and y<limit-0.5)
                if n>depth and limit>0 and move then best,depth=obj,n end
            end
        end
        return best
    end
    local function blocked(pos)
        for _,obj in ipairs(window:GetDescendants()) do
            if (obj:IsA("TextBox") or obj:GetAttribute("AgonySliderInput")==true) and visibleAt(obj,pos) then return true end
        end
        return false
    end
    local function fallback(frame,old,amount,pos,checkPosition)
        if not frame or maxScroll(frame)<=0 then return end
        local existing=queued[frame]
        if existing then existing.amount=existing.amount+amount;return end
        local record={old=old,amount=amount}
        queued[frame]=record
        task.spawn(function()
            Run.Heartbeat:Wait();Run.Heartbeat:Wait()
            if queued[frame]~=record then return end
            queued[frame]=nil
            if not alive or not frame.Parent or not window.Visible or not frame.Visible then return end
            if checkPosition and not visibleAt(frame,pos) then return end
            if math.abs(frame.CanvasPosition.Y-record.old)>0.5 then return end
            frame.CanvasPosition=Vector2.new(frame.CanvasPosition.X,math.clamp(record.old+record.amount,0,maxScroll(frame)))
        end)
    end
    on(UIS.InputBegan,function(input)
        if not window.Visible or input.UserInputType~=Enum.UserInputType.Touch then return end
        local pos=Vector2.new(input.Position.X,input.Position.Y)
        if not contains(window,pos) or blocked(pos) then return end
        local frame=scrollTarget(pos,0)
        if frame then touches[input]={frame=frame,start=pos,last=pos,old=frame.CanvasPosition.Y,moving=false} end
    end)
    on(UIS.InputChanged,function(input)
        if not window.Visible then return end
        if input.UserInputType==Enum.UserInputType.Touch then
            local t=touches[input]
            if not t or not t.frame.Parent then return end
            local pos=Vector2.new(input.Position.X,input.Position.Y)
            local d=pos-t.last
            t.last=pos
            if not t.moving then
                local travel=pos-t.start
                if math.abs(travel.Y)<7 or math.abs(travel.Y)<math.abs(travel.X) then t.old=t.frame.CanvasPosition.Y;return end
                t.moving=true
                d=travel
            end
            local current=t.frame.CanvasPosition.Y
            if math.abs(current-t.old)<=0.5 then fallback(t.frame,current,-d.Y,pos,false) end
            t.old=current
            return
        end
        if input.UserInputType~=Enum.UserInputType.MouseWheel then return end
        local delta=input.Position.Z
        if delta==0 then delta=input.Delta.Z end
        if delta==0 then return end
        local pos=UIS:GetMouseLocation()
        if not contains(window,pos) then pos=Vector2.new(input.Position.X,input.Position.Y) end
        if not contains(window,pos) then return end
        local frame=scrollTarget(pos,delta)
        if frame then fallback(frame,frame.CanvasPosition.Y,-delta*math.max(48,96*scale.Scale),pos,true) end
    end)
    on(UIS.InputEnded,function(input)touches[input]=nil end)
    on(window:GetPropertyChangedSignal("Visible"),function()if not window.Visible then table.clear(touches);table.clear(queued) end end)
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
Active=true,
ScrollingEnabled=true,
ScrollingDirection=Enum.ScrollingDirection.Y,
ClipsDescendants=true,
ScrollBarThickness = 4,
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
floating,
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
            if alive and screen.Parent == guiHost and ok and type(body)=="string" and body:sub(2,4)=="PNG" then
                local saved=pcall(writefile,path,body)
                if saved then local good,v=pcall(assetFn,path);if good then asset=v end end
            end
        end
        if not alive or screen.Parent ~= guiHost or type(asset)~="string" or asset=="" then return end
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
    return function(value) if value ~= nil then selected=value; b.Text=tostring(value) end return selected end
end
function Hub:MultiDropdown(tab,name,values,initial,callback)
    local selected={}
    local entries={}
    for _,v in ipairs(values) do entries[#entries+1]={label=v,value=v} end
    local b=rightButton(card(pageFor(tab),name),"ALL")
    local buttons
    local function set(values2)
        selected={}
        for _,v in ipairs(values2 or {}) do selected[v]=true end
        local result={}
        for _,v in ipairs(values) do
            if selected[v] then result[#result+1]=v end
            if buttons and buttons[v] then buttons[v].Text=(selected[v] and "✓ " or "")..v end
        end
        b.Text=#result==0 and "ALL" or tostring(#result).." SELECTED"
        return result
    end
    buttons=dropdown(b,entries,function(v)
        selected[v]=not selected[v]
        local a={}
        for _,x in ipairs(values) do if selected[x] then a[#a+1]=x end end
        call(callback,set(a))
    end,true)
    set(initial)
    return set
end
function Hub:Slider(tab,name,min,max,step,initial,callback)
    local f=card(pageFor(tab),name)
    local bar=rounded(ui("Frame",f,{Size=UDim2.fromOffset(100,8),Position=UDim2.new(1,-157,0.5,-4),BackgroundColor3=C.deep,BorderSizePixel=0,Active=true}),4)
    bar:SetAttribute("AgonySliderInput",true)
    local fill=rounded(ui("Frame",bar,{Size=UDim2.fromScale(0,1),BackgroundColor3=C.red,BorderSizePixel=0}),4)
    local num=label(f,"",UDim2.fromOffset(48,30),UDim2.new(1,-51,0.5,-15),10)
    local dragging=false
    local function set(v,emit)
        v=math.clamp(math.floor((tonumber(v) or min)/step+0.5)*step,min,max)
        fill.Size=UDim2.fromScale((v-min)/(max-min),1)
        num.Text=string.format("%.2f",v):gsub("%.0+$",""):gsub("(%.%d)0$","%1")
        if emit then call(callback,v) end
    end
    local function move(x) set(min+(max-min)*math.clamp((x-bar.AbsolutePosition.X)/math.max(1,bar.AbsoluteSize.X),0,1),true) end
    on(bar.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=true;move(i.Position.X) end end)
    on(UIS.InputChanged,function(i) if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then move(i.Position.X) end end)
    on(UIS.InputEnded,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=false end end)
    set(initial,false)
    return set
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
    dispose(nil)
end
function Hub:Dashboard(tab)
    local page=pageFor(tab)
    if self.HomeBuilt then return end
    self.HomeBuilt=true
    local hero=rounded(ui("Frame",page,{Size=UDim2.new(1,-5,0,100),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ClipsDescendants=true}),12)
    gradient(hero,Color3.fromRGB(28,11,19),Color3.fromRGB(67,12,24),12)
    local heroEdge=insetStroke(hero,C.red,0.16,1.4)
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
        insetStroke(f,color,0.28,1.4)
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
    if not alive or screen.Parent ~= guiHost then return end
    loading:Destroy()
    float.Visible = true
    if options.OpenOnLoad then window.Visible = true end
end
if duration == 0 then
    finish()
else
    task.spawn(function()
        while alive and screen.Parent == guiHost do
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
if game.GameId~=10776692342 and game.PlaceId~=134649509355224 then warn("[AGONY HUB] Unsupported game") return end
if not game:IsLoaded() then game.Loaded:Wait() end
local env=getgenv and getgenv() or _G
if env.AgonySFA and env.AgonySFA.Stop then pcall(env.AgonySFA.Stop) end
local A={running=true,links={},jobs={},pets={},state={},status="Loading",caught=0,sold=0,counts={},best="-",bestRank=-1,rotation=0,phase="Snipe",phaseAt=0,lock=0,shot=0,manual=0,started=os.clock(),seen={},esp={},saved={}}
env.AgonySFA=A
local P=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local CS=game:GetService("CollectionService")
local Run=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local Http=game:GetService("HttpService")
local TS=game:GetService("TeleportService")
local VU=game:GetService("VirtualUser")
local lp=P.LocalPlayer
while not lp do task.wait();lp=P.LocalPlayer end
local rem=RS:WaitForChild("Remotes",25)
local shared=RS:WaitForChild("Shared",25)
if not rem or not shared then warn("[AGONY HUB] Game data unavailable") return end
local tiers={"Common","Uncommon","Rare","Epic","Legendary","Mythic","Humanoid","Secret","Ancient","Divine","Ethereal","Cosmic","Eternal","Infinite"}
local function mod(n)
    local m=shared:FindFirstChild(n)
    if not m then return end
    local done,result=false,nil
    task.spawn(function()
        if type(setthreadidentity)=="function" then pcall(setthreadidentity,2) end
        local ok,value=pcall(require,m)
        if ok then result=value end
        done=true
    end)
    local start=os.clock()
    while not done and os.clock()-start<3 do task.wait() end
    if result~=nil then return result end
    if not done then return end
    done=false
    task.spawn(function()
        local ok,value=pcall(require,m)
        if ok then result=value end
        done=true
    end)
    start=os.clock()
    while not done and os.clock()-start<3 do task.wait() end
    return result
end
local M={Eggs=mod("Eggs"),Index=mod("AnimalIndex"),Guns=mod("GunShop"),Farm=mod("Farm"),Afk=mod("AfkStation"),Reach=mod("ScopeReach"),Herd=mod("Herd"),GunVisuals=mod("GunVisuals"),Tutorial=mod("Tutorial"),Cutscene=mod("ShotCutscene"),Clock=mod("Clock")}
if M.Eggs and type(M.Eggs.TierOrder)=="table" and #M.Eggs.TierOrder>0 then tiers=table.clone(M.Eggs.TierOrder) end
local defaults={AutoSnipe=false,SilentSnipe=false,ShotMode="Normal",ShotAnims=false,PinLine=false,MaxRange=false,AutoContinue=false,ShotDelay=0.45,Priority="Rarest",Tiers={},MinRarity="Common",ExactRarity=false,StageMode="All",Stage=1,Whitelist="",Blacklist="",BountyFirst=false,Lucky="Off",AutoIndex=false,AutoTrain=false,AutoTap=false,BoostCD=false,TrainIdle=false,TrainGoal=0,Rotate=false,Snipes=10,TrainTime=60,AutoEquip=false,AutoEggs=false,AutoSell=false,SellMode="Filtered",SellTiers={},SellUpTo="Uncommon",SellBelow=0,SellEvery=20,KeepMutated=false,KeepSize=1.5,KeepCopies=1,KeepList="",AutoGun=false,StopGun=0,AutoDummy=false,AutoPen=false,UpgradePriority="Cheapest first",Reserve=0,AutoBounty=false,FreeReroll=false,AutoTrails=false,BestTrail=false,AutoOffline=false,AutoChest=false,AutoEvent=false,AutoOres=false,FrostClaim=false,AutoYeti=false,AutoGolem=false,ESP=false,EspMin="Common",Highlight=false,SpawnAlert="Off",CatchAlert="Off",ServerCatch=false,HideOthers=false,HideMine=false,SpeedOn=false,WalkSpeed=24,InfJump=false,Noclip=false,TakeOver=false,TakeOverSecs=5,AntiAFK=false,No3D=false,Notify=false,ReloadTP=false,ReloadURL="",HopMode="Random",Webhook=false,WebhookURL="",WebhookTiers={},WebhookMutations={},AutoSave=false,AutoLoad=false,ConfigName="Default",Saved={}}
local function clone(t) return Http:JSONDecode(Http:JSONEncode(t)) end
local S=clone(defaults)
local function path(n) return "AgonySFA_"..tostring(n or S.ConfigName):gsub("[^%w_%-]","_"):sub(1,40)..".json" end
local function merge(t)
    if type(t)~="table" then return end
    for k,v in pairs(t) do if defaults[k]~=nil and type(v)==type(defaults[k]) then S[k]=v end end
end
local function read(n)
    if type(readfile)~="function" then return end
    local ok,v=pcall(function() return Http:JSONDecode(readfile(path(n))) end)
    if ok then return v end
end
local boot=read("Default")
if boot and boot._SFAConfigVersion==2 and boot.AutoLoad==true then merge(boot) end
local function save()
    if type(writefile)=="function" then local snapshot=clone(S);snapshot._SFAConfigVersion=2;local data=Http:JSONEncode(snapshot);pcall(writefile,path(),data);pcall(writefile,path("Default"),data) end
end
local function attr(n) return lp:GetAttribute(n) end
local function isEvent(r)
    return r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent"))
end
local function fire(n,...)
    local r=rem:FindFirstChild(n)
    if not r then return false,n.." missing" end
    if not isEvent(r) then return false,n.." is "..r.ClassName end
    return pcall(r.FireServer,r,...)
end
local function invoke(n,...)
    local r=rem:FindFirstChild(n)
    if r and r:IsA("RemoteFunction") then return pcall(r.InvokeServer,r,...) end
    return false
end
local function connect(sig,fn)
    local c=sig:Connect(function(...) if A.running then local ok,e=pcall(fn,...);if not ok then warn("[AGONY SFA]",e) end end end)
    A.links[#A.links+1]=c
    return c
end
local function listen(n,fn)
    local r=rem:FindFirstChild(n)
    if isEvent(r) then connect(r.OnClientEvent,fn) end
end
local function notify(t,v,force)
    if S.Notify or force then A.lastNotice=tostring(t)..": "..tostring(v) end
end
local function loop(seconds,fn)
    task.spawn(function() while A.running do local ok,e=pcall(fn);if not ok then A.error=tostring(e);A.lastNotice="Loop error: "..A.error end;task.wait(seconds) end end)
end
local function due(k,sec)
    local t=os.clock()
    if t-(A.seen[k] or -1e9)<sec then return false end
    A.seen[k]=t;return true
end
local function hum() local c=lp.Character;return c and c:FindFirstChildOfClass("Humanoid") end
local function root() local c=lp.Character;return c and c:FindFirstChild("HumanoidRootPart") end
local function active() return A.running and not A.paused and os.clock()>=A.manual and root() and hum() and hum().Health>0 end
local function leave()
    A.trainingAttemptAt=nil
    if not attr("AfkTraining") then A.trainingManaged=false;return true end
    fire("AfkLeave")
    local started=os.clock()
    while attr("AfkTraining") and os.clock()-started<3 do
        if not A.running then break end
        task.wait(0.1)
        if attr("AfkTraining") and os.clock()-started>1.2 and due("leaveRetry",1.2) then fire("AfkLeave") end
    end
    if not attr("AfkTraining") then A.trainingManaged=false;return true end
    return false
end
local function stand(cf)
    local h,r=hum(),root()
    if not cf or not h or not r then return false end
    lp.Character:PivotTo(cf+Vector3.new(0,h.HipHeight+r.Size.Y/2,0))
    r.AssemblyLinearVelocity=Vector3.zero
    return true
end
local function tag(n) return CS:GetTagged(n)[1] end
local function pivot(obj) if not obj then return end;local ok,v=pcall(obj.GetPivot,obj);if ok then return v end end
local function ownedModel(n)
    local f=workspace:FindFirstChild(n)
    for _,x in ipairs(f and f:GetChildren() or {}) do if x:GetAttribute("Owner")==lp.UserId then return x end end
end
local function line()
    local z
    if M.Reach and type(M.Reach.lines)=="function" then
        local ok,lines=pcall(M.Reach.lines)
        if ok and type(lines)=="table" and typeof(lines[1])=="Instance" and lines[1]:IsA("BasePart") then z=lines[1] end
    end
    for _,candidate in ipairs(z and {} or CS:GetTagged("ScopeZone")) do
        if candidate:IsA("BasePart") and candidate:IsDescendantOf(workspace) then z=candidate;break end
    end
    if not z then return end
    if M.Reach and type(M.Reach.lineOf)=="function" then
        local ok,pos,facing=pcall(M.Reach.lineOf,z)
        if ok and typeof(pos)=="Vector3" and typeof(facing)=="Vector3" and facing.Magnitude>0.001 then return CFrame.lookAt(pos,pos+facing),z end
    end
    local facing=z:GetAttribute("ScopeFacing");if typeof(facing)~="Vector3" then facing=z.CFrame.LookVector end
    facing=Vector3.new(facing.X,0,facing.Z);if facing.Magnitude<0.01 then facing=Vector3.new(0,0,1) end
    local pos=z.CFrame:PointToWorldSpace(Vector3.new(0,z.Size.Y/2,0))
    return CFrame.lookAt(pos,pos+facing.Unit),z
end
local function stationZone()
    local folder=workspace:FindFirstChild("AfkStations")
    local s=folder and (folder:FindFirstChild(tostring(lp.UserId)) or ownedModel("AfkStations"))
    return s and (s:FindFirstChild("Zone") or s:FindFirstChild("Zone",true))
end
local function station()
    local z=stationZone()
    if not z then return end
    if z:IsA("Model") then
        local ok,cf=pcall(z.GetBoundingBox,z)
        if ok then return CFrame.new(cf.Position) end
    end
    local cf=pivot(z)
    return cf and CFrame.new(cf.Position) or nil
end
local function pen()
    local f=ownedModel("Farms");local a=f and f:GetAttribute("Area");local size=f and f:GetAttribute("AreaSize")
    if typeof(a)=="CFrame" and typeof(size)=="Vector3" then return a*CFrame.new(0,0,-size.Z/2-7) end
    return pivot(f)
end
local function spawnPlace(n) local s=workspace:FindFirstChild("Spawn");return pivot(s and s:FindFirstChild(n)) end
local spots={["Scope Line"]=line,["Gun Shop"]=function()return pivot(tag("GunShopPad")) end,["Sell Area"]=function()return pivot(tag("SellPad")) or spawnPlace("SellShop") end,["My Farm"]=pen,["Training Station"]=station,["Bounty Hunter"]=function()return spawnPlace("QuestGiver")end,["Free Chest"]=function()return spawnPlace("FreeChest")end}
local function rank(t) return table.find(tiers,t) or 0 end
local cache={}
local function details(name)
    if cache[name] then return cache[name] end
    local r,c="Unknown",0
    if M.Eggs then
        local ok,v=pcall(M.Eggs.tierOf,name);if ok and v then r=v end
        ok,v=pcall(M.Eggs.petCash,name);if ok then c=tonumber(v) or 0 end
    end
    local info={tier=r,cash=c}
    if r~="Unknown" then cache[name]=info end
    return info
end
local function listContains(csv,n)
    for x in tostring(csv):gmatch("[^,]+") do if x:match("^%s*(.-)%s*$"):lower()==n:lower() then return true end end
    return false
end
local function missing(n) return not listContains(attr("UnlockedAnimals") or "",n) end
local function stage(z)
    local folder=workspace:FindFirstChild("Stages")
    for _,s in ipairs(folder and folder:GetChildren() or {}) do
        local a,b=s:GetAttribute("StartZ"),s:GetAttribute("EndZ")
        if a and b and z>=math.min(a,b) and z<math.max(a,b) then return tonumber(s.Name:match("%d+")) or 0 end
    end
    return 0
end
local function actualEdge()
    local zoom=tonumber(attr("ScopeZoom"))
    if not zoom and M.Reach and type(M.Reach.zoomOf)=="function" then
        local ok,v=pcall(M.Reach.zoomOf,lp)
        if ok and type(v)=="number" then zoom=v end
    end
    zoom=zoom or (M.GunVisuals and M.GunVisuals.Scope and tonumber(M.GunVisuals.Scope.DefaultZoom)) or 1
    if M.Reach and type(M.Reach.edge)=="function" then
        local ok,e=pcall(M.Reach.edge,zoom)
        if ok and type(e)=="number" and e==e then A.rangeSource="ScopeReach";A.lastRangeEdge=e;return e end
    end
    local cf=line()
    if not cf then A.rangeSource="No ScopeZone";return nil end
    local step=(M.GunVisuals and M.GunVisuals.Scope and tonumber(M.GunVisuals.Scope.MoveStudsPerZoom)) or 20
    local view=(M.Reach and tonumber(M.Reach.ViewDistance)) or 100
    local result=(cf.Position+cf.LookVector*(math.max(zoom-1,0)*step+view)).Z
    local rangeEnd=0
    local folder=workspace:FindFirstChild("Stages")
    for _,st in ipairs(folder and folder:GetChildren() or {}) do
        local a,b=st:GetAttribute("StartZ"),st:GetAttribute("EndZ")
        if type(a)=="number" and type(b)=="number" and st:GetAttribute("Fogged")~=true then rangeEnd=math.max(rangeEnd,a,b) end
    end
    A.rangeSource="Fallback"
    A.lastRangeEdge=rangeEnd>0 and math.min(result,rangeEnd) or result
    return A.lastRangeEdge
end
local function edge() return actualEdge() or 0 end
local function canHit(z,margin)
    if type(z)~="number" then return false end
    if M.Reach and type(M.Reach.canShoot)=="function" then
        local ok,b=pcall(M.Reach.canShoot,lp,z)
        if ok and type(b)=="boolean" then return b end
    end
    local cf=line()
    local limit=actualEdge()
    return cf~=nil and limit~=nil and z>cf.Position.Z and z<limit-(margin or 0)
end
local function quests()
    local ok,q=pcall(Http.JSONDecode,Http,tostring(attr("DailyQuests") or ""))
    return ok and type(q)=="table" and q or nil
end
local function bounty(n,r,st)
    local q=quests()
    for _,s in ipairs(q and q.Slots or {}) do
        if (s.Got or 0)<(s.Goal or 1) and ((s.Id=="Target" and s.Animal==n) or (s.Id=="Tier" and rank(r)>=rank(s.Tier)) or (s.Id=="Kinds" and st==s.Stage and not table.find(s.Seen or {},n))) then return true end
    end
    return false
end
local function herdNow()
    if M.Clock and type(M.Clock.now)=="function" then local ok,v=pcall(M.Clock.now);if ok and type(v)=="number" then return v end end
    return workspace:GetServerTimeNow()
end
local function herd()
    local h=workspace:FindFirstChild("HerdView")
    return h and h:GetChildren() or {}
end
local function hitbox(m)
    local b=m:FindFirstChild("Hitbox")
    if b and b:IsA("BasePart") then return b end
    return (m:IsA("Model") and m.PrimaryPart) or m:FindFirstChildWhichIsA("BasePart",true)
end
A.badShots={}
A.herdEntries={}
local function tutorialAllows(name,st)
    local m=M.Tutorial
    if not m or type(m.Attribute)~="string" or type(m.Step)~="table" or not m.Step.Shoot or attr(m.Attribute)~=m.Step.Shoot or type(m.firstAnimals)~="function" then return true end
    local ok,allowed=pcall(m.firstAnimals,math.max(1,tonumber(st) or 1))
    return not ok or type(allowed)~="table" or allowed[name]==true
end
local function target()
    local candidates,highest={},0
    for id,t in pairs(A.badShots) do if t<=os.clock() then A.badShots[id]=nil end end
    local cf=line()
    local origin=cf and cf.Position.Z or 0
    local seen={}
    local function consider(id,name,pos,model,box,stageHint)
        if id==nil or seen[tostring(id)] or type(name)~="string" or typeof(pos)~="Vector3" or not canHit(pos.Z,2) then return end
        local key=tostring(id)
        if (A.badShots[key] or 0)>os.clock() then return end
        local d=details(name);local r=rank(d.tier);local st=tonumber(stageHint) or stage(pos.Z)
        if not tutorialAllows(name,st) then return end
        local unrestricted=S.MinRarity=="Common" and not S.ExactRarity and #S.Tiers==0
        local rarityOK=unrestricted or (not S.ExactRarity and r>=rank(S.MinRarity) or S.ExactRarity and r==rank(S.MinRarity))
        if not rarityOK or (#S.Tiers>0 and not table.find(S.Tiers,d.tier)) or (S.Whitelist~="" and not listContains(S.Whitelist,name)) or listContains(S.Blacklist,name) or (S.AutoIndex and not missing(name)) or (S.StageMode=="Pick one" and S.Stage~=st) then return end
        local priority=S.Priority
        local distance=math.abs(pos.Z-origin)
        local points=priority=="Best income" and d.cash or priority=="Nearest" and -distance or priority=="Farthest" and distance or r*1000000+d.cash
        if priority=="Missing index" and missing(name) then points=points+1e18 end
        if S.AutoIndex then points=points-st*1e18 end
        if S.BountyFirst and bounty(name,d.tier,st) then points=points+1e20 end
        seen[key]=true
        candidates[#candidates+1]={id=id,model=model,box=box,pos=pos,name=name,info=d,stage=st,score=points}
        highest=math.max(highest,st)
    end
    local views=herd()
    local models={}
    for _,m in ipairs(views) do
        local id=m:GetAttribute("HerdId")
        if id~=nil then
            models[tostring(id)]=m
            local b=hitbox(m);local cf2=pivot(m)
            local pos=cf2 and cf2.Position or b and b.Position
            consider(id,m.Name,pos,m,b)
        end
    end
    for id,entry in pairs(A.herdEntries) do
        local m=models[id]
        local pos
        if M.Herd and type(M.Herd.pose)=="function" then
            local ok,v=pcall(M.Herd.pose,entry,herdNow())
            if ok and typeof(v)=="CFrame" then pos=v.Position elseif ok and v==nil then A.herdEntries[id]=nil end
        end
        if not pos and A.herdEntries[id] and type(entry.Z)=="number" then pos=Vector3.new(tonumber(entry.X) or 0,tonumber(entry.Y) or 0,entry.Z) end
        if pos then consider(entry.Id,entry.Name,pos,m,m and hitbox(m),entry.Stage) end
    end
    local best
    for _,v in ipairs(candidates) do if (S.StageMode~="Highest" or v.stage==highest) and (not best or v.score>best.score) then best=v end end
    A.targetCount=#candidates;A.herdCount=#views
    return best
end
local function rememberHerd(entry)
    if type(entry)=="table" and entry.Id~=nil and type(entry.Name)=="string" and (A.badShots[tostring(entry.Id)] or 0)<=os.clock() then A.herdEntries[tostring(entry.Id)]=entry end
end
listen("HerdSpawn",rememberHerd)
local function checkHerdList()
    if not due("checkHerdList",2) or A.herdRefreshBusy then return end
    local cf=line()
    local limit=actualEdge()
    local stages={}
    local folder=workspace:FindFirstChild("Stages")
    if cf and limit then
        for _,st in ipairs(folder and folder:GetChildren() or {}) do
            local n=tonumber(st.Name:match("^Stage(%d+)$"))
            local a,b=st:GetAttribute("StartZ"),st:GetAttribute("EndZ")
            if n and type(a)=="number" and type(b)=="number" and st:GetAttribute("Fogged")~=true and math.min(a,b)<limit and math.max(a,b)>cf.Position.Z then stages[#stages+1]=n end
        end
    end
    table.sort(stages,function(a,b)return a>b end)
    local cap=math.max(1,tonumber(M.Herd and M.Herd.MaxStagesDrawn) or 6)
    while #stages>cap do table.remove(stages) end
    if #stages==0 then stages[1]=math.max(1,tonumber(attr("ReachStage")) or stage(edge()-0.01)) end
    local key=table.concat(stages,",")
    if key~=A.herdStageKey or due("herdWatch",8) then A.herdStageKey=key;fire("HerdWatch",stages) end
    A.herdRefreshBusy=true
    task.spawn(function()
        local ok,err=pcall(function()
            for _,n in ipairs(stages) do
                if not A.running or not (S.AutoSnipe or S.AutoIndex or S.AutoBounty) then return end
                local good,data=invoke("HerdList",n)
                if good and type(data)=="table" then for _,entry in pairs(data) do rememberHerd(entry) end end
            end
        end)
        A.herdRefreshBusy=false
        if not ok then A.lastNotice="Herd List: "..tostring(err) end
    end)
end
listen("HerdRefused",function(id,reason)
    id=id~=nil and tostring(id) or nil
    local msg=tostring(reason or "Unknown")
    A.lastShotResult="Rejected: "..msg
    A.shotWaitUntil=os.clock()+((msg=="Event") and 5 or 0.65)
    if msg=="Line" then A.rejoinScope=true
    elseif id~=nil and msg~="Wait" and msg~="Loading" then
        A.badShots[id]=os.clock()+((msg=="Far") and 4 or 12)
        if msg=="Gone" or msg=="Yours" then A.herdEntries[id]=nil end
    end
end)
local function sync() fire("EggAction","Sync") end
listen("EggState",function(t)
    if type(t)~="table" then return end
    A.state=t;A.pets=type(t.Pets)=="table" and t.Pets or {}
    local now={}
    for _,p in ipairs(A.pets) do if p.Id then now[p.Id]=true end end
    for id in pairs(A.pendingSales or {}) do if not now[id] then A.sold=A.sold+1;A.pendingSales[id]=nil end end
end)
local function webhook(name,tier,mutation,scale,test)
    if not test and (not S.Webhook or (#S.WebhookTiers>0 and not table.find(S.WebhookTiers,tier)) or (#S.WebhookMutations>0 and not table.find(S.WebhookMutations,mutation or "Normal"))) then return end
    local url=S.WebhookURL
    if not url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$") then if test then notify("Webhook","Invalid Discord webhook URL",true) end;return end
    local req=request or http_request or (syn and syn.request)
    if type(req)~="function" then notify("Webhook","Request API unavailable",true);return end
    task.spawn(function()
        local ok,res=pcall(req,{Url=url,Method="POST",Headers={["Content-Type"]="application/json"},Body=Http:JSONEncode({username="AGONY HUB",embeds={{title=test and "Webhook test" or "Animal caught",description=tostring(name),color=15158332,fields={{name="Rarity",value=tostring(tier),inline=true},{name="Mutation",value=tostring(mutation or "Normal"),inline=true},{name="Size",value=tostring(scale or 1),inline=true}}}}})})
        if test then notify("Webhook",ok and res and tonumber(res.StatusCode or res.Status) and tonumber(res.StatusCode or res.Status)<300 and "Sent" or "Delivery failed",true) end
    end)
end
listen("HerdKill",function(id,uid,name,scale,mutation,mystery)
    id=id~=nil and tostring(id) or nil
    if id~=nil then A.herdEntries[id]=nil;A.badShots[id]=os.clock()+6 end
    if uid~=lp.UserId or type(name)~="string" then return end
    A.lastShotResult="Caught: "..name;A.shotWaitUntil=0;A.rejoinScope=false
    local d=details(name);scale=tonumber(scale) or 1
    A.caught=A.caught+1;A.rotation=A.rotation+1;A.counts[d.tier]=(A.counts[d.tier] or 0)+1
    local sizes,locks={1,2,3,5,10,20,30},{1.97,3.75,5.88,7.89,10.21,12.45,14.79}
    local i=0
    for n,v in ipairs(sizes) do if scale+0.001>=v then i=n end end
    local gun=tonumber(attr("GunId")) or 1
    local skip=mutation=="Rainbow" or (mutation=="Ruby" and i>=4)
    local duration=5.11+(mystery==true and 2.4 or (gun<1 and 1.01 or 1.97+0.2*gun))+((skip or i==0) and 0 or locks[i])-1.5
    A.lock=os.clock()+math.clamp(duration,4,12)+0.25
    A.last=name.." ["..d.tier.."]"
    local score=rank(d.tier)*100+scale+(mutation and 30 or 0)
    if score>A.bestRank then A.bestRank=score;A.best=A.last end
    if S.CatchAlert~="Off" and (rank(d.tier)>=rank(S.CatchAlert) or mutation or scale>=3) then notify("Animal Caught",A.last.." | "..tostring(mutation or "Normal").." | x"..scale) end
    webhook(name,d.tier,mutation,scale,false)
    task.delay(1,function() if A.running then sync() end end)
end)
listen("CatchAnnounce",function(w,n,m) if S.ServerCatch then notify("Server Catch",tostring(w).." caught "..tostring(n).." "..tostring(m or "")) end end)
local function equip() fire("EggAction","EquipBest");sync() end
local function sell()
    local counts={}
    local keep={}
    for _,pet in ipairs(A.pets) do local n=pet.Animal or "?";counts[n]=counts[n] or {};table.insert(counts[n],pet) end
    for _,pets in pairs(counts) do table.sort(pets,function(a,b)return (a.Cash or 0)>(b.Cash or 0)end);for i=1,math.min(S.KeepCopies,#pets) do if pets[i].Id then keep[pets[i].Id]=true end end end
    for _,p in ipairs(A.pets) do
        if not A.running then break end
        local d=details(p.Animal or "?")
        local filtered=(#S.SellTiers>0 and table.find(S.SellTiers,d.tier) or #S.SellTiers==0 and rank(d.tier)<=rank(S.SellUpTo))
        local eligible=S.SellMode=="All" or (S.SellMode=="Income" and S.SellBelow>0 and (p.Cash or 0)<S.SellBelow) or (S.SellMode=="Filtered" and filtered and (S.SellBelow<=0 or (p.Cash or 0)<S.SellBelow))
        if p.Id and d.tier~="Unknown" and eligible and not p.Equipped and not (S.KeepMutated and p.Mutation) and not (S.KeepSize>0 and (p.Scale or 1)>=S.KeepSize) and not keep[p.Id] and not listContains(S.KeepList,p.Animal or "") then
            A.pendingSales=A.pendingSales or {};A.pendingSales[p.Id]=true;if not fire("EggAction","Sell",p.Id) then A.pendingSales[p.Id]=nil end;task.wait(0.3)
        end
    end
    sync()
end
local function hatch()
    local plot=ownedModel("Farms");local cf=plot and plot:GetAttribute("Area")
    if typeof(cf)~="CFrame" then return end
    local key
    for n,count in pairs(A.state.Eggs or {}) do if (tonumber(count) or 0)>0 then key=n;break end end
    if not key then return end
    local equipped=0;for _,p in ipairs(A.pets) do if p.Equipped then equipped=equipped+1 end end
    if equipped>=(A.state.MaxEquipped or 0) then return end
    local spot=cf.Position
    for _,floor in ipairs(CS:GetTagged("EggArea")) do
        if floor:IsA("BasePart") then
            local x=floor.CFrame:PointToObjectSpace(spot)
            if math.abs(x.X)<floor.Size.X/2 and math.abs(x.Z)<floor.Size.Z/2 then spot=floor.CFrame:PointToWorldSpace(Vector3.new(x.X,floor.Size.Y/2,x.Z));break end
        end
    end
    leave();stand(CFrame.new(spot+Vector3.new(4,0,0)));task.wait(0.4)
    if not A.running then return end
    fire("EggAction","HoldEgg",key);task.wait(0.6)
    if attr("HeldEgg")==key then fire("EggAction","PlaceEgg",spot);task.wait(0.6) end
    if attr("HeldEgg") then fire("EggAction","Hold",false) end
    sync()
end
local function guns()
    local own={}
    for n in tostring(attr("OwnedGuns") or ""):gmatch("%d+") do own[tonumber(n)]=true end
    local nextGun,best
    for _,g in ipairs(M.Guns and M.Guns.Guns or {}) do
        if own[g[1]] then best=g[1] elseif not nextGun and (S.StopGun==0 or g[1]<=S.StopGun) then nextGun=g end
    end
    return nextGun,best
end
local function gunTrip(g)
    local cf=spots["Gun Shop"]();if not cf then return end
    leave();stand(cf);task.wait(0.6)
    if g then fire("GunShopBuy",g[1]);task.wait(1) end
    local _,b=guns();if b then fire("GunShopEquip",b) end
end
local function upgrade()
    local money=(tonumber(attr("Money")) or 0)-S.Reserve
    local tasks={}
    local g=guns()
    if S.AutoGun and g and tonumber(g[4]) and g[4]<=money then tasks[#tasks+1]={kind="Gun",cost=g[4],run=function()gunTrip(g)end} end
    if S.AutoDummy and M.Afk and M.Afk.after then local ok,d=pcall(M.Afk.after,attr("AfkTargetLevel") or 0);if ok and d and tonumber(d.Price) and d.Price<=money then tasks[#tasks+1]={kind="Dummy",cost=d.Price,run=function()fire("AfkUpgrade") end} end end
    local f=ownedModel("Farms");local price=M.Farm and M.Farm.Prices and f and M.Farm.Prices[(f:GetAttribute("Level") or 1)+1]
    if S.AutoPen and tonumber(price) and price<=money then tasks[#tasks+1]={kind="Pen",cost=price,run=function()fire("FarmUpgrade")end} end
    local preferred=S.UpgradePriority:match("^(%a+) first")
    table.sort(tasks,function(a,b)if preferred and (a.kind==preferred)~=(b.kind==preferred) then return a.kind==preferred end;return a.cost<b.cost end)
    if tasks[1] then A.status="Upgrading "..tasks[1].kind;tasks[1].run() end
end
local function claims()
    local q=quests()
    if S.AutoBounty and q then
        local done=0;for _,s in ipairs(q.Slots or {}) do if (s.Got or 0)>=(s.Goal or 1) then done=done+1 end end
        if done>(q.Claimed or 0) then fire("Bounty","Reward",(q.Claimed or 0)+1) end
    end
    if S.FreeReroll and q and q.FreeRoll==true then
        local worst,ratio
        for i,s in ipairs(q.Slots or {}) do local r=(s.Got or 0)/math.max(1,s.Goal or 1);if r<1 and (not ratio or r<ratio) then worst,ratio=i,r end end
        if worst then fire("Bounty","Reroll",worst) end
    end
    if S.AutoTrails and M.Index and M.Index.claimable then local ok,t=pcall(M.Index.claimable,lp);if ok and type(t)=="table" then for n in pairs(t) do fire("ClaimTrail",n);task.wait(0.3) end end end
    if S.BestTrail and M.Index and M.Index.claimed and M.Index.stages then
        local have=M.Index.claimed(lp);local order=-1;local best
        for _,st in ipairs(M.Index.stages() or {}) do if have and have[st.Name] and (st.Order or 0)>order then order=st.Order or 0;best=st.Name end end
        if best and attr("EquippedTrail")~=best then fire("EquipTrail",best) end
    end
    if S.AutoChest and attr("FreeChestClaimed")~=true and due("chest",300) then fire("FreeChestClaim") end
    if S.AutoEvent and due("event",300) and RS:GetAttribute("EventId") and RS:GetAttribute("EventId")~=attr("EventClaimed") then invoke("EventClaim") end
    if S.AutoOffline and due("offline",600) then fire("OfflineEarnings","ask") end
end
listen("OfflineEarnings",function(a,b) if S.AutoOffline and type(a)=="number" and a>0 then fire("OfflineEarnings","claim") end end)
local function train()
    if not S.AutoTrain or not active() then return end
    A.trainingManaged=true
    if attr("AfkTraining") then A.status="Training";A.trainingAttemptAt=nil;return end
    A.status="Entering training circle"
    if not due("trainEntry",4) then return end
    local cf=station()
    if not cf and (tonumber(attr("AfkTargetLevel")) or 0)<=0 and S.AutoDummy and due("firstDummy",5) then
        fire("AfkUpgrade");task.wait(0.6);cf=station()
    end
    if not cf then A.status="Training station missing or not unlocked";return end
    local h,r=hum(),root()
    if not h or not r then return end
    if not A.scope then
        local ps=lp:FindFirstChild("PlayerScripts")
        local client=ps and ps:FindFirstChild("Client")
        local node=client and client:FindFirstChild("Scope")
        if node then local ok,v=pcall(require,node);if ok then A.scope=v end end
    end
    if A.scope and type(A.scope.exit)=="function" then pcall(A.scope.exit) end
    local z=stationZone()
    local flat=(Vector3.new(r.Position.X,cf.Position.Y,r.Position.Z)-cf.Position).Magnitude
    if flat<=10 then
        local away=line()
        if away then stand(away);task.wait(0.65)
        else
            local width=8
            if z and z:IsA("BasePart") then width=math.max(z.Size.X,z.Size.Z)/2+4 elseif z and z:IsA("Model") then local ok,_,size=pcall(z.GetBoundingBox,z);if ok then width=math.max(size.X,size.Z)/2+4 end end
            stand(cf*CFrame.new(width,0,0));task.wait(0.65)
        end
    end
    if not S.AutoTrain or not active() then return end
    cf=station()
    if not cf or not stand(cf) then return end
    A.trainingAttemptAt=os.clock()
    local started=os.clock()
    while S.AutoTrain and active() and not attr("AfkTraining") and os.clock()-started<3 do task.wait(0.15) end
    if attr("AfkTraining") then A.status="Training";A.trainingAttemptAt=nil
    else A.status="Training circle not registered - retrying" end
end
local function onLine()
    local cf,r,h=line(),root(),hum()
    if not cf or not r or not h then return false end
    return (r.Position-(cf.Position+Vector3.new(0,h.HipHeight+r.Size.Y/2,0))).Magnitude<5
end
local function ensureGun()
    local c,h=lp.Character,hum()
    if not c or not h then return false end
    if M.Guns and type(M.Guns.toolOf)=="function" then
        local ok,tool=pcall(M.Guns.toolOf,lp)
        if ok and typeof(tool)=="Instance" then
            if tool.Parent==c then return true end
            if tool:IsA("Tool") and tool.Parent==lp:FindFirstChild("Backpack") then pcall(h.EquipTool,h,tool);return true end
        end
    end
    for _,tool in ipairs(c:GetChildren()) do if tool:IsA("Tool") and tool:GetAttribute("GunId")~=nil then return true end end
    local backpack=lp:FindFirstChild("Backpack")
    for _,tool in ipairs(backpack and backpack:GetChildren() or {}) do
        if tool:IsA("Tool") and tool:GetAttribute("GunId")~=nil then
            pcall(h.EquipTool,h,tool);task.wait(0.2);return true
        end
    end
    if due("gunMissing",5) then fire("GunMissing") end
    return c:FindFirstChildOfClass("Tool")~=nil
end
local function prepareLine()
    if attr("AfkTraining") or A.trainingManaged then
        if not leave() then
            if active() and due("leaveMove",2) then stand(line());task.wait(0.6) end
            if attr("AfkTraining") then A.status="Leaving training";return false end
            A.trainingManaged=false
        end
    end
    if not active() or attr("AfkTraining") then return false end
    if A.rejoinScope and due("scopeRejoin",3) then
        local cf=line()
        if cf then
            A.rejoinScope=false
            stand(cf*CFrame.new(0,0,18));task.wait(0.5)
            if not active() then return false end
            stand(cf);task.wait(0.8)
            return active() and onLine()
        end
    end
    if attr("HeldPet") or attr("HeldEgg") then if due("scopeRelease",2) then fire("EggAction","Hold",false) end end
    if onLine() then
        if S.PinLine and due("pinLine",2) then
            local cf,r=line(),root()
            if cf and r and (Vector3.new(r.Position.X,cf.Position.Y,r.Position.Z)-cf.Position).Magnitude>2 then stand(cf) end
        end
        return true
    end
    if attr("HeldPet") or attr("HeldEgg") then fire("EggAction","Hold",false) end
    if not due("scopeEntry",1.2) then return false end
    if stand(line()) then task.wait(0.65);return active() and onLine() end
    return false
end
local function shoot(t)
    if not active() or not t then return end
    if not (S.AutoSnipe or S.AutoIndex or S.AutoBounty) then return end
    if S.Lucky~="Off" and (attr("LuckySnipes") or 0)>0 then
        local want=S.Lucky=="Always" or rank(t.info.tier)>=rank(S.Lucky)
        if want~=(attr("LuckySnipeOff")~=true) then fire("LuckySnipeSwitch",want);task.wait(0.3) end
    end
    ensureGun()
    if not active() or not onLine() or attr("AfkTraining") or not (S.AutoSnipe or S.AutoIndex or S.AutoBounty) then return end
    if S.ShotAnims and S.ShotMode=="Normal" and not S.SilentSnipe then
        if not A.scope and due("scopeModule",5) then
            local ps=lp:FindFirstChild("PlayerScripts")
            local client=ps and ps:FindFirstChild("Client")
            local node=client and client:FindFirstChild("Scope")
            if node then task.spawn(function() local ok,value=pcall(require,node);if ok then A.scope=value end end) end
        end
        if A.scope and type(A.scope.isActive)=="function" and type(A.scope.enter)=="function" then
            local ok,isActive=pcall(A.scope.isActive)
            if ok and not isActive and due("scopeEnter",3) then
                local cf=line()
                if cf then
                    local facing=cf.LookVector
                    local zone=M.GunVisuals and M.GunVisuals.Scope and M.GunVisuals.Scope.Zone
                    pcall(A.scope.enter,{yaw=math.atan2(-facing.X,-facing.Z),pitch=math.rad(zone and zone.PitchDegrees or 0),introDelay=0})
                end
            end
        end
    end
    if not active() or not onLine() or attr("AfkTraining") or not (S.AutoSnipe or S.AutoIndex or S.AutoBounty) then return end
    local id=t.id
    if id==nil then A.lastShotResult="Target ID unavailable";return end
    local pos=t.pos
    local center=t.model and t.model.Parent and pivot(t.model)
    if center then pos=center.Position end
    local entry=A.herdEntries[tostring(id)]
    if entry and M.Herd and type(M.Herd.pose)=="function" then
        local ok,cf=pcall(M.Herd.pose,entry,herdNow())
        if ok and typeof(cf)=="CFrame" then pos=cf.Position end
    end
    if typeof(pos)~="Vector3" then A.lastShotResult="Target position unavailable";return end
    A.lastTargetZ=pos.Z;A.lastRangeEdge=actualEdge()
    if not canHit(pos.Z,2) then
        A.lastShotResult="Target moved outside range";A.badShots[tostring(id)]=os.clock()+1;return
    end
    local visualPos=t.box and t.box.Parent and t.box.Position or pos
    if typeof(visualPos)~="Vector3" then visualPos=pos end
    A.shot=os.clock();A.target=t.model
    A.lastShotResult="Sending: "..t.name
    local okFx,fxError=fire("ShotFx",visualPos)
    local okShot,shotError=fire("HerdShoot",id)
    if okShot then
        A.shotRequests=(A.shotRequests or 0)+1
        if A.lastShotResult=="Sending: "..t.name then A.lastShotResult="Shot sent: "..t.name end
        if not okFx then A.lastNotice="ShotFx: "..tostring(fxError) end
        A.status="Sniping "..t.name.." ["..t.info.tier.."]"
    else
        A.lastShotResult="HerdShoot failed: "..tostring(shotError or "remote missing")
        A.status=A.lastShotResult
    end
end
local function ore()
    if not S.AutoOres then return false end
    local best
    for _,o in ipairs(CS:GetTagged("ShotTarget")) do
        local b=o:IsA("BasePart") and o or o:FindFirstChild("Crystal",true) or o:FindFirstChildWhichIsA("BasePart",true)
        if b and b:IsA("BasePart") and canHit(b.Position.Z) and (not best or o:GetAttribute("Core")==true) then best=b end
    end
    if best and prepareLine() then fire("ShotFx",best.Position);fire("ShotTarget",best,best.Position);A.status="Frost ore";A.shot=os.clock();return true end
    return false
end
local function main()
    if not active() then A.status=A.paused and "Paused" or "Waiting";return end
    if S.MaxRange and attr("ScopeUse")~=1 and due("range",3) then fire("ScopeUse",1) end
    if S.AutoEquip and due("equip",10) then equip() end
    if S.AutoSell and due("sell",S.SellEvery) then A.status="Selling animals";sell();return end
    if S.AutoEggs and due("egg",12) then hatch() end
    if due("upgrade",5) then upgrade() end
    if due("claims",15) then claims() end
    local sniping=S.AutoSnipe or S.AutoIndex
    if S.AutoBounty then
        local q=quests()
        for _,slot in ipairs(q and q.Slots or {}) do
            if slot.Id~="Train" and (slot.Got or 0)<(slot.Goal or 1) then sniping=true;break end
        end
    end
    local hunting=sniping or S.AutoOres
    local now=os.clock()
    if S.Rotate and S.AutoTrain and sniping then
        if A.phase=="Snipe" and A.rotation>=S.Snipes then A.phase="Train";A.phaseAt=now end
        if A.phase=="Train" and now-A.phaseAt>=S.TrainTime then A.phase="Snipe";A.rotation=0;A.scanUntil=now+4 end
    else A.phase="Snipe";A.rotation=0 end
    local goal=S.TrainGoal>0 and (tonumber(attr("ReachStage")) or stage(edge()-0.01))<S.TrainGoal
    local dedicated=S.AutoTrain and (not hunting or A.phase=="Train" or goal)
    if dedicated then
        if now<A.lock then A.status="Waiting for catch before training";return end
        A.idleTrainUntil=nil;train();return
    end
    if not S.AutoTrain or not S.TrainIdle then A.idleTrainUntil=nil end
    if S.AutoTrain and S.TrainIdle and A.idleTrainUntil then
        if now<A.idleTrainUntil then train();return end
        A.idleTrainUntil=nil;A.scanUntil=now+5
    end
    if not hunting then
        if A.trainingManaged then
            if not leave() then
                local cf=station()
                if active() and cf and due("leaveMove",2) then stand(cf*CFrame.new(12,0,0)) end
                A.status="Leaving training";return
            end
        end
        A.status="Idle";return
    end
    if os.clock()<A.lock then A.status=string.format("Waiting for catch (%.1fs)",A.lock-os.clock());return end
    if os.clock()<(A.shotWaitUntil or 0) then return end
    if not prepareLine() then A.status="Moving to shooting line";return end
    if os.clock()-A.shot<math.max(S.ShotMode=="Normal" and 1.2 or 0.35,S.ShotDelay,(tonumber(M.Herd and M.Herd.ShotCooldown) or 0.3)+0.05) then return end
    if ore() then return end
    if sniping then
        checkHerdList()
        local t=target()
        if t then A.scanUntil=nil;shoot(t);return end
        A.status="Scanning for animals ("..tostring(A.herdCount or 0).." visible)"
        if not A.scanUntil then A.scanUntil=os.clock()+5 end
        if S.AutoTrain and S.TrainIdle and os.clock()>=A.scanUntil then
            A.idleTrainUntil=os.clock()+8;A.scanUntil=nil;train()
        end
    end
end
local function events()
    if not active() then return end
    local state=RS:GetAttribute("SnowGlobeState")
    if (state=="Waves" or state=="Boss") and (attr("SnowGlobeStunUntil") or 0)<=workspace:GetServerTimeNow() then
        local hit=false
        if S.AutoYeti then
            local f=workspace:FindFirstChild("SnowGlobeLocal")
            for _,m in ipairs(f and f:GetChildren() or {}) do local id=m:GetAttribute("YetiId");if id~=nil then fire("SnowGlobeHit","Yeti",id);hit=true;break end end
        end
        if not hit and S.AutoGolem and state=="Boss" then fire("SnowGlobeHit","Boss",RS:GetAttribute("SnowGlobeCore")==true) end
    end
    if S.FrostClaim and due("frost",5) then
        local folder=RS:FindFirstChild("FrostWeatherRemotes")
        local claim=folder and folder:FindFirstChild("Claim")
        local e=shared:FindFirstChild("Events");local f=e and e:FindFirstChild("FrostWeather");local c=f and f:FindFirstChild("Config")
        if claim and c then
            local ok,d=pcall(require,c)
            local steps=ok and d and d.Track and d.Track.Steps
            local i=(tonumber(attr("FrostClaimed")) or 0)+1
            if steps and steps[i] and (tonumber(attr("FrostTries")) or 0)>=(steps[i].Tries or math.huge) then pcall(claim.InvokeServer,claim,i) end
        end
    end
end
local function press(b)
    if not b or not b:IsA("GuiButton") then return end
    if type(firesignal)=="function" then pcall(firesignal,b.Activated);return end
    local ok,v=pcall(game.GetService,game,"VirtualInputManager")
    if ok then local p=b.AbsolutePosition+b.AbsoluteSize/2;pcall(v.SendMouseButtonEvent,v,p.X,p.Y,0,true,game,0);task.wait(0.05);pcall(v.SendMouseButtonEvent,v,p.X,p.Y,0,false,game,0) end
end
local function boost()
    if not active() then return end
    if S.SilentSnipe and attr("CutsceneQuiet")~=nil and M.Cutscene and M.Cutscene.cancel and due("silentCutscene",0.3) then pcall(M.Cutscene.cancel) end
    if attr("AfkTraining") then
        if S.AutoTap then
            local pg=lp:FindFirstChild("PlayerGui");local stationUI=pg and pg:FindFirstChild("AfkStation")
            local tap=stationUI and stationUI:FindFirstChild("Tap")
            local b=tap and tap:FindFirstChild("Button")
            if b and b.Active and due("tap",0.4) then press(b) end
        end
        if S.BoostCD and (attr("AfkBoostUntil") or 0)<workspace:GetServerTimeNow() and due("boost",2.7) then fire("AfkBoost") end
    end
    if S.AutoContinue and due("continue",0.8) then
        local pg=lp:FindFirstChild("PlayerGui")
        for _,x in ipairs(pg and pg:GetDescendants() or {}) do
            if x:IsA("TextLabel") and x.Visible and (x.Text:upper():find("TO CONTINUE",1,true) or x.Text:upper():find("TO SKIP",1,true)) then
                local ok,v=pcall(game.GetService,game,"VirtualInputManager")
                if ok then pcall(v.SendKeyEvent,v,true,Enum.KeyCode.Return,false,game);task.wait(0.05);pcall(v.SendKeyEvent,v,false,Enum.KeyCode.Return,false,game) end
                break
            end
        end
    end
end
local pg=lp:WaitForChild("PlayerGui")
local previousVisuals=pg:FindFirstChild("AgonySFAVisuals")
if previousVisuals then previousVisuals:Destroy() end
local gfx=Instance.new("ScreenGui")
gfx.Name="AgonySFAVisuals";gfx.ResetOnSpawn=false;gfx.Parent=pg
local highlight=Instance.new("Highlight")
highlight.FillColor=Color3.fromRGB(220,35,55);highlight.OutlineColor=Color3.fromRGB(255,100,110);highlight.FillTransparency=0.7;highlight.Parent=gfx
local function visuals()
    local seen={}
    local e=workspace:FindFirstChild("HerdView")
    if e then
        for _,m in ipairs(e:GetChildren()) do
            if m:GetAttribute("HerdId") then
                local d=details(m.Name);local b=hitbox(m)
                if not A.spawnSeen then A.spawnSeen={} end
                if not A.spawnSeen[m] then
                    A.spawnSeen[m]=true
                    if S.SpawnAlert~="Off" and rank(d.tier)>=rank(S.SpawnAlert) and b then notify("Rare Spawn",m.Name.." ["..d.tier.."] | Stage "..stage(b.Position.Z)) end
                end
                if S.ESP and b and rank(d.tier)>=rank(S.EspMin) then
                    seen[m]=true
                    local bb=A.esp[m]
                    if not bb then
                        bb=Instance.new("BillboardGui");bb.Size=UDim2.fromOffset(190,48);bb.StudsOffset=Vector3.new(0,4,0);bb.AlwaysOnTop=true;bb.MaxDistance=2000;bb.Parent=gfx
                        local t=Instance.new("TextLabel");t.Name="Info";t.Size=UDim2.fromScale(1,1);t.BackgroundTransparency=1;t.TextStrokeTransparency=0.4;t.Font=Enum.Font.GothamBold;t.TextSize=12;t.TextColor3=Color3.fromRGB(255,130,130);t.Parent=bb
                        A.esp[m]=bb
                    end
                    bb.Adornee=b;bb.Info.Text=m.Name.." ["..d.tier.."]"..(missing(m.Name) and " NEW" or "").."\n$"..d.cash.."/s | Stage "..stage(b.Position.Z)
                end
            end
        end
    end
    for m,b in pairs(A.esp) do if not seen[m] then b:Destroy();A.esp[m]=nil end end
    for m in pairs(A.spawnSeen or {}) do if not m.Parent then A.spawnSeen[m]=nil end end
    highlight.Adornee=S.Highlight and A.target and A.target.Parent and A.target or nil
end
local collision={}
local oldSpeed={}
local function movement()
    local h=hum()
    if S.SpeedOn and h then if not oldSpeed[h] then oldSpeed[h]=h.WalkSpeed end;h.WalkSpeed=S.WalkSpeed
    else for x,v in pairs(oldSpeed) do if x.Parent then x.WalkSpeed=v end;oldSpeed[x]=nil end end
    if S.Noclip and lp.Character then
        for _,x in ipairs(lp.Character:GetDescendants()) do if x:IsA("BasePart") then if collision[x]==nil then collision[x]=x.CanCollide end;x.CanCollide=false end end
    else for x,v in pairs(collision) do if x.Parent then x.CanCollide=v end;collision[x]=nil end end
end
connect(Run.Stepped,movement)
connect(UIS.JumpRequest,function() if S.InfJump and hum() then hum():ChangeState(Enum.HumanoidStateType.Jumping) end end)
connect(lp.Idled,function() if S.AntiAFK then pcall(VU.CaptureController,VU);pcall(VU.ClickButton2,VU,Vector2.zero) end end)
connect(UIS.InputBegan,function(i,processed)
    if processed then return end
    local k=i.KeyCode
    if k==Enum.KeyCode.F6 then A.paused=not A.paused;notify("AGONY HUB",A.paused and "Paused" or "Resumed",true) end
    if S.TakeOver and table.find({Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,Enum.KeyCode.Space,Enum.KeyCode.Up,Enum.KeyCode.Down,Enum.KeyCode.Left,Enum.KeyCode.Right},k) then A.manual=os.clock()+S.TakeOverSecs end
end)
local function rendering(v)
    pcall(Run.Set3dRenderingEnabled,Run,not v)
    if v and not A.black then
        local sg=Instance.new("ScreenGui");sg.Name="AgonySFA3D";sg.DisplayOrder=-1;sg.IgnoreGuiInset=true;sg.ResetOnSpawn=false
        local f=Instance.new("Frame");f.BackgroundColor3=Color3.new(0,0,0);f.Size=UDim2.fromScale(1,1);f.BorderSizePixel=0;f.Parent=sg;sg.Parent=pg;A.black=sg
    elseif not v and A.black then A.black:Destroy();A.black=nil end
end
local function visibility(k,v)
    lp:SetAttribute(k,v);fire("SetPetVisibility",k,v)
end
local function queue()
    if not S.ReloadTP or not due("queue",3) then return end
    local q=queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
    local url=S.ReloadURL
    if type(q)=="function" and url:match("^https://") then
        pcall(q,"if not game:IsLoaded() then game.Loaded:Wait() end; task.wait(3); loadstring(game:HttpGet("..string.format("%q",url).."))()")
    else notify("Auto Execute","Set your own hosted script URL and use a compatible executor",true) end
end
connect(lp.OnTeleport,function(state)
    if state==Enum.TeleportState.Started then queue() end
end)
local function hop(mode)
    if mode=="Rejoin" then queue();pcall(TS.Teleport,TS,game.PlaceId,lp);return end
    local ids={}
    local cursor=""
    for page=1,3 do
        local ok,body=pcall(game.HttpGet,game,"https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100"..(cursor~="" and "&cursor="..Http:UrlEncode(cursor) or ""))
        if not ok then break end
        local valid,data=pcall(Http.JSONDecode,Http,body)
        if not valid or type(data)~="table" then break end
        for _,s in ipairs(data.data or {}) do if s.id~=game.JobId and (s.playing or 0)<(s.maxPlayers or 0) then ids[#ids+1]=s end end
        cursor=data.nextPageCursor or "";if cursor=="" then break end
    end
    if #ids==0 then notify("Server Hop","No available servers",true);return end
    if mode=="Fewest" then table.sort(ids,function(a,b)return a.playing<b.playing end) elseif mode=="Full" then table.sort(ids,function(a,b)return a.playing>b.playing end) end
    local id=mode=="Random" and ids[math.random(#ids)].id or ids[1].id
    queue();pcall(TS.TeleportToPlaceInstance,TS,game.PlaceId,id,lp)
end
local tabs={"Home","Main","Training","Animals","Upgrades","Event","Rewards","Teleport","Visuals","Player","Dashboard","Webhook","Settings"}
local Hub=AgonyUI.Create({Id="AgonyHubSFA",Version="SFA 1.5",Developer="mrpopsicle12",HideUsername=true,DiscordURL="https://discord.gg/rfmnS7qEez",TikTokURL="https://www.tiktok.com/@mrpopscle12",Tabs=tabs,Descriptions={Main="Sniping and targeting",Animals="Pen, eggs and selling",Event="Frost and Snow Globe",Settings="Persistent configuration"},OpenOnLoad=true,LoadingTime=3,LogoURL="https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",TabIcons={Home="rbxassetid://10723407389",Main="rbxassetid://10723424838",Animals="rbxassetid://10723345518",Event="rbxassetid://10734918735",Teleport="rbxassetid://10734910680",Settings="rbxassetid://10734950309"}})
Hub:Home("Home")
local controls={}
local refreshing=true
local function change(k,v)
    if refreshing then return end
    S[k]=v
    if k=="AutoTrain" then A.idleTrainUntil=nil;A.phase="Snipe";A.rotation=0;A.scanUntil=nil end
    if k=="AutoSnipe" or k=="AutoIndex" then A.scanUntil=nil;A.idleTrainUntil=nil end
    if v==true and (k=="AutoTrain" or k=="AutoSnipe" or k=="AutoIndex" or k=="AutoOres") then A.paused=false end
    if k=="No3D" then rendering(v) elseif k=="HideOthers" then visibility("ShowOtherPets",not v);A.lastHideOthers=v elseif k=="HideMine" then visibility("ShowMyPets",not v);A.lastHideMine=v end
    if S.AutoSave or k=="AutoSave" or k=="AutoLoad" then save() end
end
local function toggle(tab,k,n)
    controls[k]=Hub:Toggle(tab,n,S[k],function(v)change(k,v)end)
end
local function dropdown(tab,k,n,options)
    controls[k]=Hub:Dropdown(tab,n,options,S[k],function(v)change(k,v)end)
end
local function multi(tab,k,n,options)
    controls[k]=Hub:MultiDropdown(tab,n,options,S[k],function(v)change(k,v)end)
end
local function slider(tab,k,n,min,max,step)
    controls[k]=Hub:Slider(tab,n,min,max,step,S[k],function(v)change(k,v)end)
end
local function input(tab,k,n,placeholder,numeric)
    local box=Hub:Textbox(tab,n,placeholder,tostring(S[k]),function(v)
        if numeric then
            local num,u=tostring(v):upper():gsub(",",""):match("^%s*([%d%.]+)%s*(%a*)%s*$")
            local m=({[""]=1,K=1e3,M=1e6,B=1e9,T=1e12,QD=1e15})[u or ""]
            v=tonumber(num) and m and tonumber(num)*m or S[k]
        end
        change(k,v)
    end)
    controls[k]=function(v)box.Text=tostring(v)end
end
local function section(tab,n)Hub:Section(tab,n)end
local function button(tab,n,fn,txt)
    Hub:Button(tab,n,txt or "RUN",function()task.spawn(function()local ok,e=pcall(fn);if not ok then notify("AGONY HUB",tostring(e),true) end end)end)
end
local function refresh()
    S.SellEvery=math.clamp(tonumber(S.SellEvery) or 20,5,600);S.KeepCopies=math.clamp(math.floor(tonumber(S.KeepCopies) or 1),0,10)
    S.ShotDelay=math.clamp(tonumber(S.ShotDelay) or 0.45,0.1,3);S.WalkSpeed=math.clamp(tonumber(S.WalkSpeed) or 24,16,100)
    refreshing=true
    for k,f in pairs(controls) do pcall(f,S[k]) end
    refreshing=false
    rendering(S.No3D)
    if S.HideOthers or A.lastHideOthers then visibility("ShowOtherPets",not S.HideOthers) end
    if S.HideMine or A.lastHideMine then visibility("ShowMyPets",not S.HideMine) end
    A.lastHideOthers=S.HideOthers;A.lastHideMine=S.HideMine
    A.idleTrainUntil=nil;A.scanUntil=nil;A.phase="Snipe";A.rotation=0
end
local function choices(first,arr)
    local out={first};for _,v in ipairs(arr) do out[#out+1]=v end;return out
end
local function enqueue(fn)
    A.jobs[#A.jobs+1]=fn
end
section("Main","Quick Start")
button("Main","Start Farming",function() for _,k in ipairs({"AutoSnipe","AutoTrain","TrainIdle","AutoTap","AutoEquip","AutoGun","AutoDummy","AutoPen","AutoBounty","AutoTrails","AutoOffline"}) do S[k]=true end;A.paused=false;refresh();save() end,"START")
button("Main","Stop Everything",function() for k,v in pairs(S) do if type(v)=="boolean" and k:match("^Auto") and k~="AutoSave" and k~="AutoLoad" then S[k]=false end end;S.Rotate=false;S.BoostCD=false;S.FrostClaim=false;A.paused=true;A.jobs={};refresh();save();leave()end,"STOP")
button("Main","Pause / Resume",function() A.paused=not A.paused end)
section("Main","Sniping")
for _,v in ipairs({{"AutoSnipe","Auto Snipe"},{"SilentSnipe","Silent Snipe"},{"ShotAnims","Shot Animations"},{"PinLine","Pin To Line"},{"MaxRange","Max Scope Range"},{"AutoContinue","Auto Click to Continue"}}) do toggle("Main",v[1],v[2]) end
dropdown("Main","ShotMode","Shot Mode",{"Normal","Fast"})
slider("Main","ShotDelay","Shot Delay (s)",0.1,3,0.05)
section("Main","Targets")
dropdown("Main","Priority","Target Priority",{"Rarest","Best income","Missing index","Nearest","Farthest"})
multi("Main","Tiers","Select Rarity",tiers)
dropdown("Main","MinRarity","Minimum Rarity",tiers)
toggle("Main","ExactRarity","Only Exact Rarity")
dropdown("Main","StageMode","Stage Mode",{"All","Highest","Pick one"})
slider("Main","Stage","Select Stage",1,18,1)
input("Main","Whitelist","Select Animals / Whitelist","Names, comma separated")
input("Main","Blacklist","Exclude Animals","Names, comma separated")
button("Main","Clear Animal Filters",function()S.Whitelist="";S.Blacklist="";refresh();save()end,"CLEAR")
toggle("Main","BountyFirst","Bounty Targets First")
toggle("Main","AutoIndex","Auto Collect Index")
dropdown("Main","Lucky","Lucky Snipe",choices("Off",choices("Always",tiers)))
section("Training","Auto Training")
for _,v in ipairs({{"AutoTrain","Auto Training"},{"AutoTap","Auto Tap x2"},{"BoostCD","Auto Boost Cooldown"},{"TrainIdle","Train When No Target"},{"Rotate","Training + Snipe Cycle"}}) do toggle("Training",v[1],v[2]) end
slider("Training","TrainGoal","Train Until Stage",0,18,1)
slider("Training","Snipes","Snipes Per Cycle",1,60,1)
slider("Training","TrainTime","Training Duration (s)",5,900,5)
section("Animals","Pen")
toggle("Animals","AutoEquip","Auto Equip Best")
button("Animals","Equip Best Now",function()enqueue(equip)end)
toggle("Animals","AutoEggs","Auto Hatch Eggs")
section("Animals","Selling")
toggle("Animals","AutoSell","Auto Sell")
dropdown("Animals","SellMode","Sell Mode",{"Filtered","Income","All"})
multi("Animals","SellTiers","Select Sell Rarity",tiers)
dropdown("Animals","SellUpTo","Sell Up To Rarity",tiers)
input("Animals","SellBelow","Income Limit ($/s)","500 / 10K / 2.5M",true)
slider("Animals","SellEvery","Sell Interval (s)",5,600,5)
toggle("Animals","KeepMutated","Keep Mutated Animals")
slider("Animals","KeepSize","Keep Size x (0=off)",0,30,0.5)
slider("Animals","KeepCopies","Keep Best Copies per Species",0,10,1)
input("Animals","KeepList","Never Sell Species","Names, comma separated")
button("Animals","Sell Matching Animals",function()enqueue(sell)end,"SELL")
section("Upgrades","Gun Shop")
toggle("Upgrades","AutoGun","Auto Buy Gun")
slider("Upgrades","StopGun","Stop at Gun Number (0=off)",0,24,1)
button("Upgrades","Equip Best Owned Gun",function()enqueue(function()gunTrip(nil)end)end)
section("Upgrades","Upgrades")
toggle("Upgrades","AutoDummy","Auto Upgrade Training Target")
toggle("Upgrades","AutoPen","Auto Upgrade Farm")
dropdown("Upgrades","UpgradePriority","Upgrade Priority",{"Cheapest first","Gun first","Dummy first","Pen first"})
input("Upgrades","Reserve","Money Reserve","10K, 1M",true)
section("Event","Frost")
toggle("Event","AutoOres","Auto Frost Ores")
toggle("Event","FrostClaim","Auto Claim Frost Rewards")
section("Event","Snow Globe")
toggle("Event","AutoYeti","Auto Yeti")
toggle("Event","AutoGolem","Auto Golem")
section("Rewards","Claims")
for _,v in ipairs({{"AutoBounty","Auto Claim Daily Bounty"},{"FreeReroll","Auto Free Reroll"},{"AutoTrails","Auto Claim Index Trails"},{"BestTrail","Auto Equip Best Trail"},{"AutoOffline","Auto Claim Offline"},{"AutoChest","Auto Claim Free Chest"},{"AutoEvent","Auto Claim Event Reward"}}) do toggle("Rewards",v[1],v[2]) end
Hub:Textbox("Rewards","Redeem Code","Enter code","",function(v,enter)if enter and v~="" then task.spawn(function()local ok,r=invoke("RedeemCode",v:gsub("%s",""));notify("Code",ok and tostring(type(r)=="table" and (r.Text or r.Message or r.Reason) or r) or "Failed",true)end)end end)
section("Teleport","Locations")
for _,n in ipairs({"Scope Line","Gun Shop","Sell Area","My Farm","Training Station","Bounty Hunter","Free Chest"}) do
    button("Teleport",n,function() enqueue(function()leave();local cf=spots[n]();if cf then stand(cf);A.manual=os.clock()+3 else notify("Teleport","Location missing",true) end end) end,"GO")
end
section("Teleport","Saved Spots")
local spotName=""
Hub:Textbox("Teleport","Spot Name","Name","",function(v)spotName=v end)
button("Teleport","Save Current Spot",function()local r=root();if r and spotName~="" then S.Saved[spotName]={r.Position.X,r.Position.Y-3,r.Position.Z};save();notify("Spots","Saved "..spotName,true) end end,"SAVE")
button("Teleport","Go to Named Spot",function()local s=S.Saved[spotName];if s then enqueue(function()leave();stand(CFrame.new(s[1],s[2],s[3]));A.manual=os.clock()+3 end)else notify("Spots","Spot not found",true)end end,"GO")
button("Teleport","Forget All Spots",function()S.Saved={};save()end,"CLEAR")
section("Visuals","ESP & Alerts")
toggle("Visuals","ESP","Animal ESP")
dropdown("Visuals","EspMin","ESP Minimum Rarity",tiers)
toggle("Visuals","Highlight","Highlight Target")
dropdown("Visuals","SpawnAlert","Rare Spawn Alert From",choices("Off",tiers))
dropdown("Visuals","CatchAlert","Catch Alert From",choices("Off",tiers))
toggle("Visuals","ServerCatch","Other Players' Rare Catches")
section("Visuals","Pets")
toggle("Visuals","HideMine","Hide My Pets")
toggle("Visuals","HideOthers","Hide Others' Pets")
section("Player","Movement")
toggle("Player","SpeedOn","WalkSpeed")
slider("Player","WalkSpeed","WalkSpeed Value",16,100,1)
toggle("Player","Noclip","Noclip")
toggle("Player","InfJump","Infinite Jump")
toggle("Player","TakeOver","Manual Movement Takeover")
slider("Player","TakeOverSecs","Takeover Duration (s)",2,30,1)
section("Player","Performance")
toggle("Player","AntiAFK","Anti-AFK")
toggle("Player","No3D","Disable 3D Rendering")
section("Player","Server")
dropdown("Player","HopMode","Server Hop Mode",{"Random","Fewest","Full"})
button("Player","Server Hop",function()hop(S.HopMode)end,"HOP")
button("Player","Rejoin",function()hop("Rejoin")end)
button("Player","Join Small Server",function()hop("Fewest")end)
button("Player","Join Near-Full Server",function()hop("Full")end)
button("Player","Copy Server ID",function()if setclipboard then setclipboard(game.JobId)end end,"COPY")
Hub:Textbox("Player","Join Server ID","Job ID","",function(v,enter)if enter and #v>10 then queue();pcall(TS.TeleportToPlaceInstance,TS,game.PlaceId,v,lp)end end)
toggle("Player","ReloadTP","Auto Execute on Teleport")
input("Player","ReloadURL","Own Script URL","https://...")
section("Dashboard","Session Stats")
local labels={}
for _,key in ipairs({"Current Activity","Last Shot Result","Shot Requests","Targets Found","Shot Remote Types","Range Edge Z","Last Target Z","Last Message","Catches","Animals Sold","Animals Owned","Money","Income /s","Range Stage","Range Points","Last Catch","Best Catch","Runtime","Training","Next Gun","Pen Slots","Lucky Snipes","Bounty Progress","Index Count"}) do labels[key]=Hub:Label("Dashboard",key,"-")end
for _,tier in ipairs(tiers) do labels[tier]=Hub:Label("Dashboard","Detected "..tier,"0")end
section("Webhook","Discord Webhook")
toggle("Webhook","Webhook","Enable Webhook")
input("Webhook","WebhookURL","Webhook URL","Discord webhook")
multi("Webhook","WebhookTiers","Select Rarity",tiers)
multi("Webhook","WebhookMutations","Select Mutation",{"Normal","Silver","Gold","Ruby","Rainbow"})
button("Webhook","Send Test Webhook",function()webhook("Test Animal","Secret","Rainbow",1,true)end,"TEST")
section("Settings","Config")
input("Settings","ConfigName","Config Name","Default")
toggle("Settings","AutoSave","Auto Save")
toggle("Settings","AutoLoad","Auto Load")
button("Settings","Save Config",function()save();notify("Config","Saved "..S.ConfigName,true)end,"SAVE")
button("Settings","Load Config",function()local t=read(S.ConfigName);if t then merge(t);refresh();notify("Config","Loaded",true)else notify("Config","Not found",true)end end,"LOAD")
button("Settings","Copy Config",function()if setclipboard then setclipboard(Http:JSONEncode(S));notify("Config","Copied (contains your settings and webhook URL)",true)end end,"COPY")
local pasted=""
Hub:Textbox("Settings","Paste Config JSON","Paste JSON","",function(v)pasted=v end)
button("Settings","Apply Pasted Config",function()local ok,t=pcall(Http.JSONDecode,Http,pasted);if ok and type(t)=="table" then merge(t);refresh();save();notify("Config","Applied",true)else notify("Config","Invalid JSON",true)end end,"APPLY")
button("Settings","Reset Config",function()S=clone(defaults);refresh();save();notify("Config","Reset",true)end,"RESET")
section("Settings","Interface")
toggle("Settings","Notify","Dashboard Alerts")
button("Settings","Unload",function()A.Stop()end,"UNLOAD")
Hub:Label("Settings","Reference features","Uwukai / Stizzyyy / Adonis")
local function updateDashboard()
    local t=math.floor(os.clock()-A.started)
    local g=guns();local eq=0
    for _,p in ipairs(A.pets) do if p.Equipped then eq=eq+1 end end
    local quest=quests();local done=0;local total=0
    for _,s in ipairs(quest and quest.Slots or {}) do total=total+1;if (s.Got or 0)>=(s.Goal or 1) then done=done+1 end end
    local n=0;for _ in tostring(attr("UnlockedAnimals") or ""):gmatch("[^,]+") do n=n+1 end
    local v={["Current Activity"]=A.status,["Last Shot Result"]=A.lastShotResult or "-",["Shot Requests"]=A.shotRequests or 0,["Targets Found"]=A.targetCount or 0,["Shot Remote Types"]=(rem:FindFirstChild("ShotFx") and rem.ShotFx.ClassName or "Missing").." / "..(rem:FindFirstChild("HerdShoot") and rem.HerdShoot.ClassName or "Missing"),["Range Edge Z"]=A.lastRangeEdge and string.format("%.1f",A.lastRangeEdge) or "-",["Last Target Z"]=A.lastTargetZ and string.format("%.1f",A.lastTargetZ) or "-",["Last Message"]=A.lastNotice or "-",Catches=A.caught,["Animals Sold"]=A.sold,["Animals Owned"]=#A.pets,Money=attr("Money") or 0,["Income /s"]=attr("PetIncome") or 0,["Range Stage"]=stage(edge()-0.01),["Range Points"]=attr("ScopePoints") or 0,["Last Catch"]=A.last or "-",["Best Catch"]=A.best,Runtime=string.format("%02d:%02d:%02d",math.floor(t/3600),math.floor(t/60)%60,t%60),Training=attr("AfkTraining") and "Active" or "Idle",["Next Gun"]=g and tostring(g[2]) or "None",["Pen Slots"]=eq.."/"..tostring(A.state.MaxEquipped or 0),["Lucky Snipes"]=attr("LuckySnipes") or 0,["Bounty Progress"]=done.."/"..total,["Index Count"]=n}
    for _,tier in ipairs(tiers) do v[tier]=A.counts[tier] or 0 end
    for k,x in pairs(v) do labels[k].Text=tostring(x) end
end
function A.Stop()
    if not A.running then return end
    A.running=false
    if S.AutoSave then save() end
    leave();rendering(false)
    local prev1,prev2=S.SpeedOn,S.Noclip;S.SpeedOn=false;S.Noclip=false;movement();S.SpeedOn=prev1;S.Noclip=prev2
    for _,c in ipairs(A.links) do pcall(c.Disconnect,c) end
    pcall(gfx.Destroy,gfx);pcall(Hub.Destroy,Hub)
    if env.AgonySFA==A then env.AgonySFA=nil end
end
refresh()
sync()
task.delay(3,function()
    if not A.running then return end
    loop(0.25,function()
        if #A.jobs>0 and A.running then local f=table.remove(A.jobs,1);f();return end
        main()
    end)
    loop(0.35,boost)
    loop(0.2,events)
    loop(1,visuals)
    loop(1,updateDashboard)
    loop(30,sync)
    notify("AGONY HUB","Snipe For Animals loaded",true)
end)
