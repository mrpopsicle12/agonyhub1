if not game:IsLoaded() then game.Loaded:Wait() end
local GameId,PlaceId=game.GameId,game.PlaceId
local SourceAttribution="Additional logic references: Tora IsMe / BigFroot / Zinoos hub"
local IsAnimePack=GameId==10701622575
local IsMain=IsAnimePack and PlaceId==133151378618377
local IsDungeon=IsAnimePack and not IsMain and (PlaceId==123202665987553 or PlaceId==135412798316370)
if IsAnimePack and not IsMain and not IsDungeon then
    local deadline=os.clock()+12
    local localPlayer=game:GetService("Players").LocalPlayer
    repeat
        local char=localPlayer and localPlayer.Character
        local hrp=char and char:FindFirstChild("HumanoidRootPart")
        local replicated=game:GetService("ReplicatedStorage")
        local remotes=replicated:FindFirstChild("Remotes")
        local towers=remotes and remotes:FindFirstChild("Towers")
        local active=workspace:GetAttribute("DungeonSince")~=nil or localPlayer and localPlayer:GetAttribute("DungeonSince")~=nil
        local inArena=hrp and hrp.Position.Y>450 and math.abs(hrp.Position.Z-15000)<2000
        if towers and towers:FindFirstChild("Treadmill") and (active or inArena) then IsDungeon=true;break end
        task.wait(0.25)
    until os.clock()>=deadline
end
local PlaceLabel=IsMain and "Main Game" or IsDungeon and "Dungeon" or "Unsupported place"
print("[AGONY V51] GameId="..tostring(GameId).." | PlaceId="..tostring(PlaceId).." | "..PlaceLabel)
if not IsMain and not IsDungeon then warn("[AGONY V51] Unsupported place");return end
local CONFIG = {
    Stage = 1,
    PickupAckTimeout = 2.5,
    PickupDistance = 4,
    PickupTimeout = 8,
    PromptRefreshTimeout = 2,
    CarryConfirmTime = 0.35,
    EmptyConfirmTime = 0.65,
    RecoveryDelay = 2,
    MoveTolerance = 3,
    ReturnTimeout = 5,
    ArrivalTolerance = 10,
    DeliverySettleTime = 1.0,
    DeliveryStableTime = 0.35,
    DeliverySettleTimeout = 4,
    RetryDelay = 0.25,
    SafeZone = CFrame.new(1196.72034, 67.0762939, -372.415588, -1, 0, 0, 0, 1, 0, 0, 0, -1),
    SafeZoneHeightOffset = 0,
    TreadmillSearchInterval = 1,
    TreadmillSeatOffset = 2.5,
    TreadmillArrivalRadius = 1.5,
    TreadmillExitRadius = 8,
    TreadmillSettleTime = 0.5,
    BoostScanInterval = 0.08,
}
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local MovementRunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
assert(player, "Client required")
local env = type(getgenv) == "function" and getgenv() or _G
local previous = env.AgonyAutoSteal
if previous and type(previous.Stop) == "function" then
    pcall(previous.Stop)
end
local running = false
local requested = false
local treadmillRequested = false
local boostEnabled = false
local placeRequested = false
local equipRequested = false
local upgradeRequested = false
local placeStatusLabel, equipStatusLabel, upgradeStatusLabel
local function setStatus(label, value)
    if label and label.Parent then label.Text = value end
end
local boostSeen = setmetatable({}, {__mode = "k"})
local pendingBoost
local boostDiagnosticKey = ""
local lastBoostScan = 0
local lastBoostStatus = "Waiting for TAP!"
local treadmillArrived = false
local treadmillRoot
local treadmillArrivedAt = 0
local treadmillStatusLabel
local disposed = false
local statusLabel
local function publish(message)
    if statusLabel and statusLabel.Parent then statusLabel.Text = message end
end
local function publishTreadmill(message)
    if treadmillStatusLabel and treadmillStatusLabel.Parent then treadmillStatusLabel.Text = message end
end
local activePrompt
local activeRunner
local function stopRun()
    local run=activeRunner
    activeRunner=nil
    if run then
        if run.binding then pcall(MovementRunService.UnbindFromRenderStep,MovementRunService,run.binding) end
        if run.humanoid.Parent then pcall(run.humanoid.Move,run.humanoid,Vector3.zero,false) end
    end
end
local recoveryUntil = 0
local controller = {}
local disconnectPackWatch = function() end
env.AgonyAutoSteal = controller
local lastLog = {}
local function log(message)
    print("[AGONY Farm V42] " .. tostring(message))
end
local function report(key, message)
    local now = os.clock()
    if not lastLog[key] or now - lastLog[key] >= 8 then
        lastLog[key] = now
        warn("[AGONY Farm V42] " .. tostring(message))
    end
end
local function releasePrompt()
    local prompt = activePrompt
    activePrompt = nil
    if prompt then pcall(function() prompt:InputHoldEnd() end) end
end
local function pauseWorker()
    requested = false
    running = false
    stopRun()
    releasePrompt()
    publish("Idle")
end
function controller.Stop()
    disposed = true
    placeRequested = false
    equipRequested = false
    upgradeRequested = false
    treadmillRequested = false
    boostEnabled = false
    disconnectPackWatch()
    pauseWorker()
end
function controller.SetStage(stage)
    assert(type(stage) == "number" and stage >= 1 and stage % 1 == 0, "Stage must be a positive integer")
    CONFIG.Stage = stage
    log("Selected Stage" .. stage)
end
local function root()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end
local earnedSpeed
local filters={auto=true,rarity="All",mutation="All",luck=0,configs={}}
function filters.config(name)
    if filters.configs[name] then return filters.configs[name] end
    local shared=RS:FindFirstChild("Shared")
    local cfg=shared and shared:FindFirstChild("Configs")
    local module=cfg and cfg:FindFirstChild(name)
    if not module or not module:IsA("ModuleScript") then return nil end
    local ok,result=pcall(require,module)
    if ok and type(result)=="table" then filters.configs[name]=result;return result end
end
local function stageFolder()
    local gameFolder = workspace:FindFirstChild("Game")
    local packs = gameFolder and gameFolder:FindFirstChild("Packs")
    if not packs then return nil end
    local forced=controller.TutorialStage and controller.TutorialStage()
    if forced then
        local stage=packs:FindFirstChild(forced)
        return stage and stage:FindFirstChild("SpawnedPacks")
    end
    if filters.auto then
        local speed=earnedSpeed and earnedSpeed()
        local cfg=filters.config("StageConfig")
        if not speed or not cfg or type(cfg.GetEnemyWalkSpeed)~="function" then return nil end
        local best,bestIndex=nil,0
        for _,stage in ipairs(packs:GetChildren()) do
            local index=tonumber(stage.Name:match("^Stage(%d+)$"))
            local folder=stage:FindFirstChild("SpawnedPacks")
            if index and index>bestIndex and folder then
                local ok,required=pcall(cfg.GetEnemyWalkSpeed,stage.Name)
                local record=type(cfg.Stages)=="table" and cfg.Stages[stage.Name]
                if (type(record)~="table" or record.RuntimeEnabled~=false) and (index==1 or (ok and tonumber(required) and tonumber(required)<=speed)) then
                    best,bestIndex=folder,index
                end
            end
        end
        return best
    end
    local stage=packs:FindFirstChild("Stage"..CONFIG.Stage)
    return stage and stage:FindFirstChild("SpawnedPacks")
end
local function promptPosition(prompt)
    if not prompt or not prompt.Parent then return nil end
    local parent = prompt.Parent
    if parent:IsA("Attachment") then return parent.WorldPosition end
    if parent:IsA("BasePart") then return parent.Position end
    if parent:IsA("Model") then return parent:GetPivot().Position end
    return nil
end
local function getPrompt(model)
    for _, item in ipairs(model:GetDescendants()) do
        if item:IsA("ProximityPrompt") and item.Enabled and item.Name == "StealPrompt" then
            return item
        end
    end
end
local watchedFolder, packConnections = nil, {}
local spawnRevision = 0
local freshPacks = setmetatable({}, {__mode = "k"})
local function directPack(instance, folder)
    while instance and instance.Parent ~= folder do instance = instance.Parent end
    if instance and instance:IsA("Model") and instance.Name ~= "PackAreaRock" then return instance end
end
local function markPack(model)
    if not model then return end
    freshPacks[model] = true
    spawnRevision = spawnRevision + 1
end
disconnectPackWatch = function()
    for _, connection in ipairs(packConnections) do connection:Disconnect() end
    table.clear(packConnections)
    table.clear(freshPacks)
    watchedFolder = nil
end
local function watchPacks(folder)
    if watchedFolder == folder then return end
    disconnectPackWatch()
    watchedFolder = folder
    if not folder then return end
    table.insert(packConnections, folder.ChildAdded:Connect(function(child)
        if not disposed and watchedFolder == folder then markPack(directPack(child, folder)) end
    end))
    table.insert(packConnections, folder.DescendantAdded:Connect(function(item)
        if not disposed and watchedFolder == folder and item:IsA("ProximityPrompt") and item.Name == "StealPrompt" then
            markPack(directPack(item, folder))
        end
    end))
    table.insert(packConnections, folder.ChildRemoved:Connect(function(child)
        freshPacks[child] = nil
    end))
end
function filters.matches(model,prompt)
    local cfg=filters.config("PacksConfig")
    local record
    if cfg and type(cfg.Get)=="function" then
        local ok,value=pcall(cfg.Get,model.Name)
        if ok and type(value)=="table" then record=value end
    end
    local rarity=model:GetAttribute("Rarity") or (record and record.Rarity)
    if record and cfg and type(cfg.GetRecordRarity)=="function" then
        local ok,value=pcall(cfg.GetRecordRarity,record)
        if ok and type(value)=="string" then rarity=value end
    end
    local mutation=prompt:GetAttribute("DetailMutation") or model:GetAttribute("Mutation")
    if type(mutation)~="string" or mutation=="" then mutation="Normal" end
    local luck
    if record and cfg and type(cfg.GetDisplayLuck)=="function" then
        local ok,value=pcall(cfg.GetDisplayLuck,record)
        if ok then luck=tonumber(value) end
    end
    if filters.rarity~="All" and rarity~=filters.rarity then return false end
    if filters.mutation~="All" and mutation~=filters.mutation then return false end
    if filters.luck>0 and (not luck or luck<filters.luck) then return false end
    local rank=cfg and type(cfg.RarityRank)=="table" and rarity and tonumber(cfg.RarityRank[rarity]) or 0
    return true,luck or 0,rank
end
local function choosePack(folder, hrp)
    local bestModel,bestPrompt,bestDistance,bestHeight,bestFresh,bestLuck,bestRank=nil,nil,math.huge,-math.huge,false,-math.huge,-math.huge
    local filtered=filters.rarity~="All" or filters.mutation~="All" or filters.luck>0
    for _,model in ipairs(folder:GetChildren()) do
        if model:IsA("Model") and model.Name~="PackAreaRock" then
            local prompt=getPrompt(model)
            local pos=promptPosition(prompt)
            if pos then
                local allowed,luck,rank=filters.matches(model,prompt)
                if allowed then
                    local distance=(hrp.Position-pos).Magnitude
                    local fresh=freshPacks[model]==true
                    local proxy=model:FindFirstChild("ProxyPart")
                    local height=proxy and proxy:IsA("BasePart") and proxy.Position.Y or pos.Y
                    local better=not bestModel
                    if not better then
                        if filtered then
                            better=luck>bestLuck or (luck==bestLuck and (rank>bestRank or (rank==bestRank and distance<bestDistance)))
                        else
                            better=(fresh and not bestFresh) or (fresh==bestFresh and (height>bestHeight+0.1 or (math.abs(height-bestHeight)<=0.1 and distance<bestDistance)))
                        end
                    end
                    if better then bestModel,bestPrompt,bestDistance,bestHeight,bestFresh,bestLuck,bestRank=model,prompt,distance,height,fresh,luck,rank end
                end
            end
        end
    end
    return bestModel,bestPrompt
end
local speedUnits={K=1e3,M=1e6,B=1e9,T=1e12,QA=1e15,QI=1e18}
local function leaderboardSpeed()
    local stats=player:FindFirstChild("leaderstats")
    local stat=stats and stats:FindFirstChild("Speed")
    if not stat then return nil end
    local value=stat.Value
    local number=tonumber(value)
    if not number and type(value)=="string" then
        local cleaned=value:gsub("[,%s]",""):upper()
        local amount,unit=cleaned:match("^([%d%.]+)(%a+)$")
        number=tonumber(cleaned) or (tonumber(amount) and speedUnits[unit] and tonumber(amount)*speedUnits[unit])
    end
    if not number or number~=number or number<0 or number==math.huge then return nil end
    return number,tostring(value)
end
local speedPlayerData
local function slowMode()
    if not speedPlayerData then
        local shared=RS:FindFirstChild("Shared")
        local modules=shared and shared:FindFirstChild("Modules")
        local receiver=modules and modules:FindFirstChild("DataReceiver")
        local module=receiver and receiver:FindFirstChild("PlayerData")
        if module and module:IsA("ModuleScript") then
            local ok,data=pcall(require,module)
            if ok and type(data)=="table" and type(data.Get)=="function" then speedPlayerData=data end
        end
    end
    if not speedPlayerData then return nil end
    local ok,value=pcall(speedPlayerData.Get,"SlowMode")
    if ok and type(value)=="boolean" then return value end
end
earnedSpeed=function()
    local raw=leaderboardSpeed()
    local h=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    local cfg=filters.config("SpeedConfig")
    local slow=slowMode()
    if raw and slow~=nil and cfg and type(cfg.ToWalkSpeed)=="function" then
        local ok,speed=pcall(cfg.ToWalkSpeed,raw,slow)
        speed=ok and tonumber(speed) or nil
        if speed and speed>0 and speed<math.huge then return speed end
    end
    return h and h.WalkSpeed or nil
end
local function runTo(destination,onStep,arrivalTolerance)
    local hrp=root()
    local humanoid=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not running or not hrp or not humanoid then return false,"interrupted" end
    local target=destination.Position
    arrivalTolerance=arrivalTolerance or 1.5
    stopRun()
    local run={root=hrp,humanoid=humanoid,direction=Vector3.zero,binding="AgonyHubNativeRun_"..player.UserId}
    activeRunner=run
    MovementRunService:BindToRenderStep(run.binding,Enum.RenderPriority.Input.Value+1,function()
        if activeRunner~=run or not running or not humanoid.Parent or humanoid.Health<=0 then return end
        if not run.point then humanoid:Move(Vector3.zero,false);return end
        local delta=run.point-hrp.Position
        local flat=Vector3.new(delta.X,0,delta.Z)
        local distance=flat.Magnitude
        local tolerance=run.tolerance or arrivalTolerance
        if distance<=tolerance then humanoid:Move(Vector3.zero,false);return end
        local speed=math.max(1,humanoid.WalkSpeed)
        local remaining=math.max(0,distance-tolerance*0.5)
        local input=math.clamp(remaining/math.max(2,speed*0.20),0.04,1)
        humanoid:Move(flat.Unit*input,false)
    end)
    local function finish(ok,reason)
        if activeRunner==run then stopRun() end
        return ok,reason
    end
    local function check()
        if not running or activeRunner~=run or root()~=hrp or humanoid.Health<=0 then return false,"interrupted" end
        if onStep then return onStep() end
        return true
    end
    local function near(point,tolerance)
        local delta=hrp.Position-point
        return Vector2.new(delta.X,delta.Z).Magnitude<=tolerance and math.abs(delta.Y)<=7
    end
    local function runLeg(point,tolerance)
        run.point=point
        run.tolerance=tolerance
        local progressAt=os.clock()
        local best=(hrp.Position-point).Magnitude
        local deadline=os.clock()+math.max(8,best/math.max(1,humanoid.WalkSpeed)*2+8)
        while os.clock()<deadline do
            local proceed,reason=check()
            if not proceed then return reason=="in_range",reason end
            if near(point,tolerance) then return true end
            local now=os.clock()
            local distance=(hrp.Position-point).Magnitude
            if distance<best-0.4 then best=distance;progressAt=now end
            if now-progressAt>2.5 then return false,"blocked" end
            MovementRunService.Heartbeat:Wait()
        end
        run.point=nil
        return false,"timeout"
    end
    local proceed,reason=check()
    if not proceed then return finish(reason=="in_range",reason) end
    if near(target,arrivalTolerance) then return finish(true) end
    local reached,why=runLeg(target,arrivalTolerance)
    if reached or (why~="blocked" and why~="timeout") then return finish(reached,why) end
    run.point=nil
    local path=PathfindingService:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=12})
    local computed=pcall(function() path:ComputeAsync(hrp.Position,target) end)
    proceed,reason=check()
    if not proceed then return finish(reason=="in_range",reason) end
    if not computed or path.Status~=Enum.PathStatus.Success then return finish(false,"no_path") end
    for _,waypoint in ipairs(path:GetWaypoints()) do
        proceed,reason=check()
        if not proceed then return finish(reason=="in_range",reason) end
        if waypoint.Action==Enum.PathWaypointAction.Jump then humanoid.Jump=true end
        reached,why=runLeg(waypoint.Position,2.5)
        if why=="in_range" then return finish(true,why) end
        if not reached then return finish(false,why) end
    end
    if near(target,arrivalTolerance) then return finish(true) end
    reached,why=runLeg(target,arrivalTolerance)
    return finish(reached,why)
end
local serverData
local function loadState()
    if serverData then return true end
    local shared = RS:FindFirstChild("Shared")
    local modules = shared and shared:FindFirstChild("Modules")
    local receiver = modules and modules:FindFirstChild("DataReceiver")
    local module = receiver and receiver:FindFirstChild("ServerData")
    if not module then return false end
    local ok, result = pcall(require, module)
    if ok and type(result) == "table" and type(result.Get) == "function" then serverData = result end
    return serverData ~= nil
end
local function carrying()
    if not loadState() then return nil end
    local ok, state = pcall(serverData.Get, "Stealing")
    if not ok then return nil end
    if state == nil then return false end
    if type(state) ~= "table" then return nil end
    local entry = state[tostring(player.UserId)]
    if entry == nil or entry == false then return false end
    if type(entry) ~= "table" or entry.Id == nil then return nil end
    return true, tostring(entry.Id)
end
local function waitForState(expected, timeout, stableTime)
    local deadline = os.clock() + timeout
    local confirmedSince, confirmedId
    local hrp = root()
    repeat
        if not running or not hrp or root() ~= hrp then return false end
        local state, id = carrying()
        if state == expected then
            if not confirmedSince or confirmedId ~= id then
                confirmedSince, confirmedId = os.clock(), id
            end
            if os.clock() - confirmedSince >= (stableTime or 0) then return true, id end
        else
            confirmedSince, confirmedId = nil, nil
        end
        MovementRunService.Heartbeat:Wait()
    until os.clock() >= deadline
    return false
end
local function approach(prompt)
    local hrp,pos=root(),promptPosition(prompt)
    if not hrp or not pos or not prompt.Enabled then return false,"target_changed" end
    local offset=hrp.Position-pos
    local horizontal=Vector3.new(offset.X,0,offset.Z)
    if horizontal.Magnitude<0.01 then horizontal=Vector3.new(0,0,1) end
    local standOff=math.min(1.5,math.max(0.15,prompt.MaxActivationDistance*0.25))
    local closeRange=math.min(2.5,prompt.MaxActivationDistance*0.85)
    local target=pos+horizontal.Unit*standOff
    local function ready(currentPos)
        local d=hrp.Position-currentPos
        return Vector2.new(d.X,d.Z).Magnitude<=closeRange and d.Magnitude<=prompt.MaxActivationDistance
    end
    if ready(pos) then stopRun();return true,"in_range" end
    local ok,reason=runTo(CFrame.new(target),function()
        if carrying()~=false then return false,"state_changed" end
        local currentPos=promptPosition(prompt)
        if not currentPos or not prompt.Enabled then return false,"target_changed" end
        if ready(currentPos) then return false,"in_range" end
        if (currentPos-pos).Magnitude>1.5 then return false,"target_changed" end
        return true
    end,0.65)
    local currentPos=promptPosition(prompt)
    if ok and currentPos and prompt.Enabled and ready(currentPos) then return true,"in_range" end
    return false,reason=="in_range" and "target_changed" or reason
end
local function holdPrompt(prompt)
    local hrp, pos = root(), promptPosition(prompt)
    if not running or not hrp or not pos or not prompt.Enabled then return false end
    if (hrp.Position - pos).Magnitude > prompt.MaxActivationDistance then
        report("distance", "Outside prompt activation range after running.")
        return false
    end
    local state = carrying()
    if state == true then return waitForState(true, CONFIG.PickupTimeout, CONFIG.CarryConfirmTime) end
    if state ~= false then return false end
    stopRun()
    activePrompt = prompt
    local holdDuration = math.max(0, prompt.HoldDuration)
    local ok, err = pcall(function() prompt:InputHoldBegin() end)
    if not ok then
        releasePrompt()
        report("prompt", "Native prompt hold unavailable: " .. tostring(err))
        return false
    end
    local deadline = os.clock() + holdDuration + 0.25
    while running and root() == hrp and os.clock() < deadline do
        if carrying() == true then break end
        local currentPos = promptPosition(prompt)
        if not currentPos or not prompt.Enabled or (hrp.Position - currentPos).Magnitude > prompt.MaxActivationDistance then break end
        MovementRunService.Heartbeat:Wait()
    end
    releasePrompt()
    if not running or root() ~= hrp then return false end
    publish("Confirming pickup")
    return waitForState(true, CONFIG.PickupAckTimeout, CONFIG.CarryConfirmTime)
end
local function settleAfterDelivery(hrp)
    local start = os.clock()
    local last = hrp.Position
    local stableSince = start
    while running and root() == hrp do
        local now = os.clock()
        local current = hrp.Position
        if (current - last).Magnitude > 0.75 then
            stableSince = now
        end
        last = current
        if now - start >= CONFIG.DeliverySettleTime and now - stableSince >= CONFIG.DeliveryStableTime then
            return true
        end
        if now - start >= CONFIG.DeliverySettleTimeout then return false end
        MovementRunService.Heartbeat:Wait()
    end
    return false
end
local function returnToSafeZone()
    if not running then return end
    local confirmed, carryId = waitForState(true, CONFIG.PickupTimeout, CONFIG.CarryConfirmTime)
    if not confirmed then
        publish("Pickup not confirmed")
        return
    end
    local hrp = root()
    if not hrp then return end
    local decorations=workspace:FindFirstChild("Decorations")
    local folder=decorations and decorations:FindFirstChild("Idk")
    local safe=folder and folder:FindFirstChild("SafeZone")
    local target=(safe and safe:IsA("BasePart") and safe.CFrame*CFrame.new(0,0,5) or CONFIG.SafeZone)+Vector3.new(0,CONFIG.SafeZoneHeightOffset,0)
    publish("Returning to SafeZone")
    log("Carrying confirmed; returning to SafeZone")
    local clearedDistance
    local function observeCarry()
        if root() ~= hrp then return false, "interrupted" end
        local state, id = carrying()
        if state == false then
            clearedDistance = (hrp.Position - target.Position).Magnitude
            return false, "carry_cleared"
        end
        if state ~= true or id ~= carryId then return false, "state_changed" end
        return true
    end
    if (hrp.Position - target.Position).Magnitude > CONFIG.MoveTolerance then
        publish("Running to SafeZone")
        local reached,reason=runTo(target,observeCarry)
        if not running or root()~=hrp then return end
        if not reached and reason~="carry_cleared" then
            publish("Return blocked - retry")
            recoveryUntil=os.clock()+CONFIG.RecoveryDelay
            report("position","Return run interrupted: "..tostring(reason))
            return
        end
    end
    if clearedDistance == nil then
        publish("Waiting at SafeZone")
        if not waitForState(false, CONFIG.ReturnTimeout) then
            report("return", "Carrying state did not clear; no forced position correction.")
            return
        end
        if not running or root() ~= hrp then return end
        clearedDistance = (hrp.Position - target.Position).Magnitude
    end
    if clearedDistance <= CONFIG.ArrivalTolerance then
        publish("Delivery settling")
        log("Carry cleared near SafeZone; return movement stopped.")
    else
        publish("Carry ended - settling")
        report("carry_ended", "Carry cleared " .. string.format("%.1f", clearedDistance) .. " studs from target; delivery not verified.")
    end
    if not settleAfterDelivery(hrp) then
        if running then publish("Position settling - retry later") end
        return
    end
    if not running then return end
    publish(clearedDistance <= CONFIG.ArrivalTolerance and "SafeZone reached" or "Carry ended")
end
local lastFolder
local function refreshPrompt(model, folder)
    local deadline = os.clock() + CONFIG.PromptRefreshTimeout
    repeat
        if not running or not model:IsDescendantOf(folder) or stageFolder() ~= folder then return nil end
        if carrying() ~= false then return nil end
        local prompt = getPrompt(model)
        if prompt and promptPosition(prompt) then return prompt end
        MovementRunService.Heartbeat:Wait()
    until os.clock() >= deadline
    return nil
end
local function cycle()
    local hrp = root()
    if not hrp then publish("Waiting for character"); report("character", "Waiting for character."); return false end
    if os.clock() < recoveryUntil then publish("Movement paused - settling"); return false end
    if recoveryUntil > 0 then
        if not settleAfterDelivery(hrp) then return false end
        recoveryUntil = 0
    end
    local state = carrying()
    if state == nil then publish("Waiting for data"); report("state", "Replicated carrying state unavailable; no pickup attempted."); return false end
    if state then returnToSafeZone(); return false end
    if not waitForState(false, CONFIG.PickupTimeout, CONFIG.EmptyConfirmTime) then return false end
    local folder = stageFolder()
    watchPacks(folder)
    if not folder then
        publish(filters.auto and "No eligible stage / config" or "Waiting for stage")
        report("stage", "Not loaded: Workspace.Game.Packs.Stage" .. CONFIG.Stage .. ".SpawnedPacks")
        return false
    end
    if folder ~= lastFolder then lastFolder = folder; log("Stage resolved: " .. folder:GetFullName()) end
    local model, prompt = choosePack(folder, hrp)
    if not model then publish("Waiting for matching packs"); report("pack", "No available pack with enabled StealPrompt in selected stage."); return false end
    freshPacks[model] = nil
    local attempt = 0
    while running do
        attempt = attempt + 1
        if not running or root() ~= hrp or stageFolder() ~= folder then return false end
        state = carrying()
        if state == true then returnToSafeZone(); return true end
        if state ~= false then return false end
        if not model:IsDescendantOf(folder) then break end
        prompt = refreshPrompt(model, folder)
        if not prompt then
            if carrying() == true then returnToSafeZone(); return true end
            break
        end
        publish("Running to pack")
        log("Moving to " .. model.Name .. " (attempt " .. attempt .. ")")
        local approached, reason = approach(prompt)
        if reason == "blocked" or reason == "timeout" or reason == "no_path" or reason == "speed_unavailable" then
            recoveryUntil=os.clock()+CONFIG.RecoveryDelay
            publish("Run paused - "..reason)
            return false
        end
        if reason == "position_changed" then
            publish("Movement paused - position changed")
            return false
        end
        if not running or root() ~= hrp or stageFolder() ~= folder then return false end
        state = carrying()
        if state == true then returnToSafeZone(); return true end
        if state ~= false then return false end
        if approached and model:IsDescendantOf(folder) then
            local currentPrompt = getPrompt(model)
            if currentPrompt then
                publish("Picking up (attempt " .. attempt .. ")")
                log("Holding StealPrompt for " .. tostring(currentPrompt.HoldDuration) .. "s")
                if holdPrompt(currentPrompt) then returnToSafeZone(); return true end
            end
        end
        if not running or root() ~= hrp then return false end
        state = carrying()
        if state == true then returnToSafeZone(); return true end
        if state ~= false then return false end
        publish("Pickup retry " .. attempt)
        MovementRunService.Heartbeat:Wait()
    end
    if not running then return false end
    if carrying() == true then returnToSafeZone(); return true end
    if carrying() ~= false then return false end
    freshPacks[model] = nil
    publish("Checking next pack")
    report("pickup", "Target unavailable; checking other live packs.")
    return true
end
local function isTraining()
    local value = player:GetAttribute("TrainingOnTreadmill")
    if value==true or type(value)=="number" and value>0 then return true end
    if type(value)~="string" then return false end
    value=value:lower():gsub("%s+","")
    return value~="" and value~="false" and value~="0" and value~="none" and value~="nil" and value~="off" and value~="idle"
end
local function resetBoost()
    table.clear(boostSeen)
    pendingBoost = nil
    boostDiagnosticKey = ""
    lastBoostScan = 0
    lastBoostStatus = "Waiting for TAP!"
end
local function visibleBoostObject(object, gui)
    local current = object
    while current and current ~= gui do
        if current:IsA("GuiObject") and not current.Visible then return false end
        if current:IsA("LayerCollector") and not current.Enabled then return false end
        current = current.Parent
    end
    return current == gui and object.AbsoluteSize.X > 1 and object.AbsoluteSize.Y > 1
end
local function clickBoost(button, gui)
    if not visibleBoostObject(button, gui) or not isTraining() then return false, "TAP unavailable" end
    if type(getconnections) ~= "function" then return false, "Boost connection API unavailable" end
    local ok, connections = pcall(getconnections, button.Activated)
    if not ok or type(connections) ~= "table" then return false, "Cannot read TAP handlers" end
    local count = 0
    for _, connection in ipairs(connections) do
        if not boostEnabled or disposed or not isTraining() then break end
        local fired = false
        local success = pcall(function()
            if connection.Enabled ~= false and type(connection.Fire) == "function" then
                connection:Fire()
                fired = true
            end
        end)
        if success and fired then count += 1 end
    end
    if count == 0 then return false, "No callable TAP handlers" end
    return true, count
end
local function checkBoostConfirmation()
    if not pendingBoost then return end
    local combo = tonumber(player:GetAttribute("TreadmillCombo")) or 0
    local multiplier = tonumber(player:GetAttribute("TreadmillBoostMultiplier")) or 0
    local boosted = player:GetAttribute("TreadmillBoosted")
    if combo > pendingBoost.combo or multiplier > pendingBoost.multiplier or (boosted == true and pendingBoost.boosted ~= true) then
        lastBoostStatus = "Boost state increased"
        log(lastBoostStatus .. " | Combo: " .. combo .. " | Multiplier: " .. multiplier)
        pendingBoost = nil
    elseif os.clock() >= pendingBoost.deadline then
        lastBoostStatus = "No boost confirmation"
        log(lastBoostStatus)
        pendingBoost = nil
    end
end
local function scanBoost()
    if not boostEnabled or disposed then return end
    local now = os.clock()
    if now - lastBoostScan < CONFIG.BoostScanInterval then return end
    lastBoostScan = now
    if not isTraining() then
        resetBoost()
        publishTreadmill("Waiting for training")
        return
    end
    checkBoostConfirmation()
    local gui = player:FindFirstChildOfClass("PlayerGui")
    if not gui then return end
    local chosen
    for _, layer in ipairs(gui:GetChildren()) do
        if layer.Name == "UI" then
            local prompt = layer:FindFirstChild("TAPTreadmillBoost")
            local detector = prompt and prompt:FindFirstChild("Detector")
            if detector and detector:IsA("GuiButton") and visibleBoostObject(detector, gui) then
                if chosen then
                    publishTreadmill("Multiple TAP buttons")
                    return
                end
                chosen = detector
            end
        end
    end
    for button in pairs(boostSeen) do
        if button ~= chosen then boostSeen[button] = nil end
    end
    if not chosen then
        if not pendingBoost then lastBoostStatus = "Waiting for TAP!" end
        boostDiagnosticKey = ""
    elseif not boostSeen[chosen] and not pendingBoost then
        if boostDiagnosticKey ~= "visible" then
            boostDiagnosticKey = "visible"
            log("TAP visible: " .. chosen:GetFullName())
        end
        local before = {
            combo = tonumber(player:GetAttribute("TreadmillCombo")) or 0,
            multiplier = tonumber(player:GetAttribute("TreadmillBoostMultiplier")) or 0,
            boosted = player:GetAttribute("TreadmillBoosted")
        }
        local success, result = clickBoost(chosen, gui)
        if success then
            boostSeen[chosen] = true
            before.deadline = os.clock() + 1.4
            pendingBoost = before
            lastBoostStatus = "TAP sent (awaiting confirmation)"
            log(lastBoostStatus .. " | Handlers: " .. tostring(result))
            checkBoostConfirmation()
        else
            lastBoostStatus = tostring(result)
            report("boost_input", result)
        end
    end
    publishTreadmill(lastBoostStatus)
end
local treadmillPart
local treadmillTargetPart
local nextTreadmillSearch = 0
local function ownedTreadmillPart(part)
    if not part or not part:IsA("BasePart") or not part:IsDescendantOf(workspace) then return false end
    if part.Name ~= "Seat" and part.Name ~= "TreadmilBox" then return false end
    local node = part
    local inTreadmill = part.Name == "TreadmilBox"
    local owner
    while node and node ~= workspace do
        if node.Name == "PlayerTreadmill" or node.Name == "Treadmil" then inTreadmill = true end
        local value = node:GetAttribute("TreadmillOwnerUserId")
        if value ~= nil and owner == nil then owner = tonumber(value) end
        node = node.Parent
    end
    return inTreadmill and owner == player.UserId
end
local function resolveTreadmill()
    if ownedTreadmillPart(treadmillPart) then return treadmillPart end
    treadmillPart = nil
    local now = os.clock()
    if now < nextTreadmillSearch then return nil end
    nextTreadmillSearch = now + CONFIG.TreadmillSearchInterval
    local seats, boxes = {}, {}
    for _, object in ipairs(workspace:GetDescendants()) do
        if (object.Name == "Seat" or object.Name == "TreadmilBox") and ownedTreadmillPart(object) then
            local list = object.Name == "Seat" and seats or boxes
            table.insert(list, object)
        end
    end
    local candidates = #seats > 0 and seats or boxes
    if #candidates ~= 1 then
        if #candidates > 1 then report("treadmill_ambiguous", "Multiple owned treadmill targets; waiting for a unique target.") end
        return nil
    end
    treadmillPart = candidates[1]
    log("Owned treadmill found: " .. treadmillPart:GetFullName())
    return treadmillPart
end
local function treadmillDestination(part)
    local offset = part.Name == "Seat" and CONFIG.TreadmillSeatOffset or 0
    return CFrame.new(part.Position + Vector3.new(0, offset, 0))
end
local function treadmillCycle()
    local hrp = root()
    if not treadmillRequested or controller.DungeonEnabled and controller.DungeonEnabled() then return end
    if not hrp then publishTreadmill("Waiting for character"); return end
    if hrp ~= treadmillRoot then
        treadmillRoot = hrp
        treadmillArrived = false
        treadmillArrivedAt = 0
        treadmillPart = nil
        treadmillTargetPart = nil
        nextTreadmillSearch = 0
    end
    if os.clock() < recoveryUntil then publishTreadmill("Movement paused"); return end
    if recoveryUntil > 0 then
        if not settleAfterDelivery(hrp) then return end
        recoveryUntil = 0
    end
    if isTraining() then
        if not treadmillArrived then treadmillArrivedAt = os.clock() end
        treadmillArrived = true
        if not boostEnabled then publishTreadmill("Training") end
        return
    end
    local state = carrying()
    if state == nil then publishTreadmill("Waiting for data"); return end
    if state == true then publishTreadmill("Finish carrying pack first"); return end
    local part = resolveTreadmill()
    if not part then
        treadmillArrived = false
        treadmillTargetPart = nil
        publishTreadmill("Finding your treadmill")
        return
    end
    if part ~= treadmillTargetPart then
        treadmillTargetPart = part
        treadmillArrived = false
        treadmillArrivedAt = 0
    end
    local target = treadmillDestination(part)
    local distance = (hrp.Position - target.Position).Magnitude
    if treadmillArrived and distance > CONFIG.TreadmillExitRadius then
        treadmillArrived = false
        treadmillArrivedAt = 0
    end
    if not treadmillArrived then
        if distance > CONFIG.TreadmillArrivalRadius then
            publishTreadmill("Running to your treadmill")
            local reached = runTo(target, function()
                if not treadmillRequested or controller.DungeonEnabled and controller.DungeonEnabled() or carrying() ~= false then return false, "state_changed" end
                if isTraining() then return false, "training_started" end
                if not ownedTreadmillPart(part) or (treadmillDestination(part).Position - target.Position).Magnitude > 2 then
                    return false, "target_changed"
                end
                if (hrp.Position - target.Position).Magnitude <= CONFIG.TreadmillArrivalRadius then return false, "in_range" end
                return true
            end)
            if not reached or not running or not treadmillRequested or root() ~= hrp then return end
        end
        if (hrp.Position - target.Position).Magnitude > CONFIG.TreadmillArrivalRadius then return end
        treadmillArrived = true
        treadmillArrivedAt = os.clock()
        log("Owned treadmill destination reached; waiting for native training.")
    end
    publishTreadmill("Waiting for training")
    if os.clock() - treadmillArrivedAt >= CONFIG.TreadmillSettleTime and distance > CONFIG.TreadmillArrivalRadius then
        treadmillArrived = false
    end
end
local function remote(group,name)
    local remotes=RS:FindFirstChild("Remotes")
    local folder=remotes and remotes:FindFirstChild(group)
    return folder and folder:FindFirstChild(name)
end
local function invoke(group,name,...)
    local item=remote(group,name)
    if not item or not item:IsA("RemoteFunction") then return false,"Remote unavailable: "..group.."."..name end
    return pcall(item.InvokeServer,item,...)
end
local lastExit=-math.huge
local exitAttempts=0
local exitPending=false
local function trainingSeat()
    local humanoid=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    local seat=humanoid and humanoid.SeatPart
    return seat and ownedTreadmillPart(seat) and humanoid or nil
end
local function nativeTreadmillStop()
    local gui=player:FindFirstChildOfClass("PlayerGui")
    if not gui then return nil end
    local chosen
    local names={exit=true,exitbutton=true,stop=true,stopbutton=true,leave=true,leavebutton=true,stoptraining=true,exittraining=true,stoptreadmill=true,exittreadmill=true}
    for _,object in ipairs(gui:GetDescendants()) do
        if object:IsA("GuiButton") and visibleBoostObject(object,gui) then
            local n=object.Name:lower():gsub("[^%w]","")
            local scoped=false
            local parent=object
            while parent and parent~=gui do
                if parent.Name:lower():find("treadmil",1,true) then scoped=true;break end
                parent=parent.Parent
            end
            if scoped then
                local matched=names[n]==true
                if not matched then
                    local function matches(label)
                        if not (label:IsA("TextLabel") or label:IsA("TextButton")) then return false end
                        local t=label.Text:lower():gsub("[^%w]","")
                        return names[t]==true
                    end
                    matched=matches(object)
                    if not matched then
                        for _,label in ipairs(object:GetDescendants()) do if matches(label) then matched=true;break end end
                    end
                end
                if matched then
                    if chosen then return nil end
                    chosen=object
                end
            end
        end
    end
    return chosen
end
local function leaveTraining()
    local humanoid=trainingSeat()
    if not isTraining() and not humanoid then exitAttempts=0;return true end
    if humanoid then humanoid.Sit=false end
    if os.clock()-lastExit<1.5 or exitPending then return false end
    lastExit=os.clock()
    exitAttempts=exitAttempts+1
    local sent=false
    if exitAttempts%2==0 then
        local button=nativeTreadmillStop()
        if button and type(firesignal)=="function" then sent=pcall(firesignal,button.Activated) end
        if button and not sent and type(getconnections)=="function" then
            local ok,connections=pcall(getconnections,button.Activated)
            if ok and type(connections)=="table" then
                for _,connection in ipairs(connections) do
                    if connection.Enabled~=false and type(connection.Fire)=="function" then
                        sent=pcall(connection.Fire,connection) or sent
                    end
                end
            end
        end
    end
    if not sent then
        local item=remote("Treadmill","ExitRequest")
        if item and (item:IsA("RemoteEvent") or item:IsA("UnreliableRemoteEvent")) then
            sent=pcall(item.FireServer,item)
        elseif item and item:IsA("RemoteFunction") then
            exitPending=true
            task.spawn(function()
                pcall(item.InvokeServer,item)
                exitPending=false
            end)
            sent=true
        end
    end
    if not sent then report("treadmill_exit","Treadmill exit unavailable; waiting before continuing") end
    return false
end
local function ownedPlot()
    local plots=workspace:FindFirstChild("Plots")
    if not plots then return nil end
    for _,model in ipairs(plots:GetDescendants()) do
        if model.Name=="PlotModel" and tonumber(model:GetAttribute("PlotOwnerUserId"))==player.UserId then return model end
    end
end
local function ownedPack()
    local function find(container)
        if not container then return nil end
        for _,item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") and item:GetAttribute("CardIsPack")==true and item:GetAttribute("PackId")~=nil then return item end
        end
    end
    return find(player.Character) or find(player:FindFirstChild("Backpack"))
end
local nextPlace=0
local function placeCycle()
    if not placeRequested or disposed then return false end
    if carrying()~=false then setStatus(placeStatusLabel,"Waiting for delivery");return false end
    local pack=ownedPack()
    if not pack then setStatus(placeStatusLabel,"No owned packs");return false end
    if os.clock()<nextPlace then return true end
    local plot=ownedPlot()
    local ground=plot and plot:FindFirstChild("Ground1")
    if not ground or not ground:IsA("BasePart") then setStatus(placeStatusLabel,"Own plot not loaded");nextPlace=os.clock()+2;return true end
    local hrp=root()
    if not hrp then return true end
    local size=ground.Size
    local position=ground.CFrame:PointToWorldSpace(Vector3.new((math.random()-.5)*size.X,size.Y/2,(math.random()-.5)*size.Z))
    setStatus(placeStatusLabel,"Running to plot")
    local reached=runTo(CFrame.new(position+Vector3.new(0,3,0)), function()
        return placeRequested and not disposed and root()==hrp and ownedPlot()==plot and ground.Parent~=nil and pack.Parent~=nil and carrying()==false
    end)
    nextPlace=os.clock()+1
    if not reached or not running or not placeRequested or disposed or root()~=hrp or ownedPlot()~=plot then return true end
    local character=player.Character
    local backpack=player:FindFirstChild("Backpack")
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    if pack.Parent==backpack and humanoid then humanoid:EquipTool(pack);task.wait(.2) end
    if not placeRequested or disposed or root()~=hrp or ownedPlot()~=plot or pack.Parent~=character then return true end
    local id=pack:GetAttribute("PackId")
    if id==nil then return true end
    setStatus(placeStatusLabel,"Placing pack")
    local ok,result=invoke("Packs","PlaceOwned",{Position=position,PackId=id})
    if not ok or result==false then
        setStatus(placeStatusLabel,"Placement rejected")
        report("place",result)
        nextPlace=os.clock()+3
    else
        setStatus(placeStatusLabel,"Placement requested")
        nextPlace=os.clock()+2
    end
    return true
end
local function upgradeAura()
    local shared=RS:FindFirstChild("Shared")
    local configs=shared and shared:FindFirstChild("Configs")
    local module=configs and configs:FindFirstChild("AurasConfig")
    if not module then return false end
    local ok,config=pcall(require,module)
    if not ok or type(config)~="table" or type(config.Ordered)~="table" then return false end
    for i,item in ipairs(config.Ordered) do
        if item.Id=="ElectricityAura" then
            local nextAura=config.Ordered[i+1]
            if nextAura and nextAura.Id and not nextAura.DungeonOnly then return invoke("Auras","Purchase",nextAura.Id) end
            break
        end
    end
    return false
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
local started = os.clock()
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
Size = UDim2.fromOffset(748, 510),
AnchorPoint = Vector2.new(0.5, 0.5),
Position = UDim2.fromScale(0.5, 0.5),
BackgroundColor3 = C.deep,
BorderSizePixel = 0,
Visible = false,
ClipsDescendants = true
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
local ok, resolution = pcall(function()
    return game:GetService("GuiService"):GetScreenResolution()
end)
if ok and typeof(resolution) == "Vector2"
    and resolution.X >= v.X * 1.15 and resolution.Y >= v.Y * 1.15 then
    v = resolution
end
local preferredScale = math.min((v.X - 14) / 748, (v.Y - 14) / 510)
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
Size = UDim2.new(0, 170, 1, -4),
Position = UDim2.fromOffset(2, 2),
BackgroundColor3 = C.side,
BorderSizePixel = 0
}), 10)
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
UDim2.new(1,-70,0,25),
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
UDim2.new(1,-68,0,16),
UDim2.fromOffset(63, 36),
10
)
version.TextColor3 = C.blue
version.TextScaled=true
ui("UITextSizeConstraint",version,{MinTextSize=7,MaxTextSize=10})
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
Size = UDim2.new(1, -6, 1, -102),
Position = UDim2.fromOffset(3, 90),
BackgroundTransparency = 1,
BorderSizePixel = 0,
ScrollBarThickness = 0,
ScrollingDirection = Enum.ScrollingDirection.Y,
CanvasSize = UDim2.fromOffset(0, 0)
})
ui("UIPadding",tabScroll,{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)})
local tabLayout = ui("UIListLayout", tabScroll, {
SortOrder = Enum.SortOrder.LayoutOrder,
Padding = UDim.new(0, 4)
})
local function refreshTabCanvas()
    local height=tabLayout.AbsoluteContentSize.Y+8
    tabScroll.CanvasSize=UDim2.fromOffset(0,height)
    tabScroll.ScrollBarThickness=height>tabScroll.AbsoluteSize.Y and 3 or 0
end
on(tabLayout:GetPropertyChangedSignal("AbsoluteContentSize"),refreshTabCanvas)
on(tabScroll:GetPropertyChangedSignal("AbsoluteSize"),refreshTabCanvas)
for i, name in ipairs(names) do
assert(type(name) == "string" and not tabs[name], "Tab names must be unique strings")
local b = button(tabScroll, "", UDim2.new(1, -2, 0, 42))
b.LayoutOrder = i
local symbols={Home="⌂",Settings="⚙",Main="▦",Shop="◇",Farm="◆",Packs="◇",Progress="↑",Dungeon="✦",Egg="◇",Boss="✦",Trade="⇄",Event="★",Island="⌖"}
local index = label(b, symbols[name] or string.format("%02d", i), UDim2.fromOffset(34,42), UDim2.fromOffset(7,0), 25)
index.TextXAlignment=Enum.TextXAlignment.Center
index.TextColor3 = C.muted
local tabIcon=addIcon(b,index, (options.TabIcons or {})[name],UDim2.fromOffset(30,30),UDim2.fromOffset(9,6),C.muted)
local vectorStrokes,vectorLines={},{}
if name=="Main" or name=="Shop" or name=="Dungeon" then
    index.Visible=false
    local glyph=ui("Frame",b,{Size=UDim2.fromOffset(30,30),Position=UDim2.fromOffset(9,6),BackgroundTransparency=1,BorderSizePixel=0})
    local function outlineRect(x,y,w,h,r)
        local shape=rounded(ui("Frame",glyph,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,BorderSizePixel=0}),r)
        table.insert(vectorStrokes,stroke(shape,C.muted,0,2))
    end
    local function segment(x1,y1,x2,y2)
        local dx,dy=x2-x1,y2-y1
        local line=rounded(ui("Frame",glyph,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromOffset((x1+x2)/2,(y1+y2)/2),Size=UDim2.fromOffset(math.sqrt(dx*dx+dy*dy),2),Rotation=math.deg(math.atan2(dy,dx)),BackgroundColor3=C.muted,BorderSizePixel=0}),1)
        table.insert(vectorLines,line)
    end
    if name=="Main" then
        for _,xy in ipairs({{4,4},{17,4},{4,17},{17,17}}) do outlineRect(xy[1],xy[2],9,9,2) end
    elseif name=="Dungeon" then
        outlineRect(4,10,22,16,3)
        segment(4,10,9,5)
        segment(9,5,15,2)
        segment(15,2,21,5)
        segment(21,5,26,10)
        segment(11,26,11,18)
        segment(11,18,15,14)
        segment(15,14,19,18)
        segment(19,18,19,26)
    else
        outlineRect(4,10,22,16,3)
        segment(10,10,10,6)
        segment(10,6,12,3)
        segment(12,3,18,3)
        segment(18,3,20,6)
        segment(20,6,20,10)
    end
end
local text = label(b, name, UDim2.new(1,-65,1,0), UDim2.fromOffset(48,0), 13)
text.TextTruncate = Enum.TextTruncate.AtEnd
local rail = rounded(ui("Frame",b,{Size=UDim2.fromOffset(3,28),Position=UDim2.fromOffset(0,7),BackgroundColor3=C.red,BorderSizePixel=0,Visible=false}),2)
local arrow = label(b, ">", UDim2.fromOffset(13,42), UDim2.new(1,-17,0,0),12)
arrow.TextColor3 = C.muted
local outline = stroke(b,C.line,0.65)
tabs[name] = b
tabDecor[name] = {rail=rail,index=index,arrow=arrow,outline=outline,text=text,icon=tabIcon,vectorStrokes=vectorStrokes,vectorLines=vectorLines}
on(b.MouseEnter,function() if not rail.Visible then animate(b,{BackgroundColor3=C.selected:Lerp(C.card,0.55)}) end end)
on(b.MouseLeave,function() if not rail.Visible then animate(b,{BackgroundColor3=C.card}) end end)
end
refreshTabCanvas()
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
    Attribution = "Font Awesome Free 6.7.2, Copyright 2024 Fonticons, Inc.; CC BY 4.0 https://creativecommons.org/licenses/by/4.0/; source https://fontawesome.com/; Discord and TikTok icons rasterized, alpha quantized, runs merged.",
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
Size = UDim2.new(1, -172, 1, 0),
Position = UDim2.fromOffset(172, 0),
BackgroundTransparency = 1
})
local heading = label(
content,
"Main",
UDim2.fromOffset(370, 30),
UDim2.fromOffset(6, 12),
22
)
local sub = label(
content,
"",
UDim2.fromOffset(420, 18),
UDim2.fromOffset(7, 41),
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
local topLine = ui("Frame",content,{Size=UDim2.new(1,-18,0,2),Position=UDim2.fromOffset(6,65),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0})
gradient(topLine,C.red,C.bg,0)
local pages = {}
for _, name in ipairs(names) do
local p = ui("ScrollingFrame", content, {
Active = true,
ScrollingEnabled = true,
ScrollingDirection = Enum.ScrollingDirection.Y,
Size = UDim2.new(1, -14, 1, -88),
Position = UDim2.fromOffset(2, 76),
BackgroundTransparency = 1,
BorderSizePixel = 0,
ScrollBarThickness = name=="Home" and 0 or 3,
VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
AutomaticCanvasSize = Enum.AutomaticSize.Y,
CanvasSize = UDim2.fromOffset(0, 0),
Visible = false
})
ui("UIPadding",p,{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,3),PaddingBottom=UDim.new(0,6)})
local layout = ui("UIListLayout", p, {
Padding = UDim.new(0, 8),
SortOrder = Enum.SortOrder.LayoutOrder
})
pages[name] = p
pageOrders[p] = 0
end
local function card(page, str)
local frame = rounded(ui("Frame", page, {
Size = UDim2.new(1, -2, 0, 49),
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
for _,edge in ipairs(decor.vectorStrokes or {}) do edge.Color=active and C.red or C.muted end
for _,edge in ipairs(decor.vectorLines or {}) do edge.BackgroundColor3=active and C.red or C.muted end
decor.arrow.TextColor3=active and C.red or C.muted
end
heading.Text = name
sub.Text = name=="Home" and "" or (desc[name] or "")
sub.Visible = sub.Text ~= ""
heading.Position=UDim2.fromOffset(6,sub.Visible and 12 or 18)
if name=="Home" then
    topLine.Position=UDim2.fromOffset(6,55)
    pages[name].Position=UDim2.fromOffset(2,64)
    pages[name].Size=UDim2.new(1,-14,1,-76)
else
    topLine.Position=UDim2.fromOffset(6,65)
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
on(UIS.InputBegan,function(input,processed)
    if processed or UIS:GetFocusedTextBox() or not float.Visible then return end
    if input.UserInputType==Enum.UserInputType.Keyboard and input.KeyCode==Enum.KeyCode.F then
        window.Visible=not window.Visible
    end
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
Hub.ConfigControls={}
function Hub:Toggle(tab,name,default,callback,configKey)
    local set,get=toggle(card(pageFor(tab),name),function(value)
        if callback then callback(value) end
        if self.ConfigChanged then self.ConfigChanged() end
    end)
    if default==true then set(true) end
    table.insert(self.ConfigControls,{key=configKey or tab.."/"..name,kind="toggle",default=default==true,get=get,set=set,valid=function(v) return type(v)=="boolean" end})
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
    local function set(value)
        if not table.find(values,value) then return end
        selected=value
        b.Text=tostring(value)
        call(callback,value)
        if self.ConfigChanged then self.ConfigChanged() end
    end
    dropdown(b,entries,set)
    local function get() return selected end
    table.insert(self.ConfigControls,{key=tab.."/"..name,kind="dropdown",default=selected,get=get,set=set,valid=function(v) return table.find(values,v)~=nil end})
    return get
end
function Hub:SearchSelect(tab,name,provider,callback)
    local page=pageFor(tab)
    local frame=card(page,name)
    for _,child in ipairs(frame:GetChildren()) do
        if child:IsA("TextLabel") then child.Size=UDim2.new(1,-193,0,49) end
    end
    local selectButton=rightButton(frame,"SELECT UNIT")
    selectButton.TextTruncate=Enum.TextTruncate.AtEnd
    selectButton.Position=UDim2.new(1,-161,0,9)
    local search=rounded(ui("TextBox",frame,{
        Size=UDim2.new(1,-102,0,31),Position=UDim2.fromOffset(10,53),
        BackgroundColor3=C.deep,BorderSizePixel=0,TextColor3=C.white,
        PlaceholderText="Search anime name...",Text="",ClearTextOnFocus=false,
        Font=Enum.Font.Gotham,TextSize=12,Visible=false
    }),7)
    local refresh=button(frame,"REFRESH",UDim2.fromOffset(76,31),UDim2.new(1,-86,0,53))
    refresh.Visible=false
    local results=rounded(ui("ScrollingFrame",frame,{
        Size=UDim2.new(1,-20,0,150),Position=UDim2.fromOffset(10,90),
        BackgroundColor3=C.deep,BorderSizePixel=0,ScrollBarThickness=4,
        CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
        ScrollingDirection=Enum.ScrollingDirection.Y,Active=true,Visible=false
    }),7)
    ui("UIListLayout",results,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,3)})
    ui("UIPadding",results,{PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4),PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)})
    local expanded=false
    local entries={}
    local function expand(value)
        expanded=value
        frame.Size=UDim2.new(1,-2,0,value and 250 or 49)
        search.Visible=value;refresh.Visible=value;results.Visible=value
        if not value then search:ReleaseFocus() end
    end
    local function render()
        for _,child in ipairs(results:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
        local query=search.Text:lower():match("^%s*(.-)%s*$") or ""
        local count=0
        for _,entry in ipairs(entries) do
            if query=="" or entry.label:lower():find(query,1,true) or tostring(entry.id):lower():find(query,1,true) then
                count+=1
                local b=button(results,entry.label,UDim2.new(1,-2,0,31))
                b.LayoutOrder=count;b.TextTruncate=Enum.TextTruncate.AtEnd;b.TextXAlignment=Enum.TextXAlignment.Left
                b.Activated:Connect(function()
                    if not alive or not expanded then return end
                    selectButton.Text=entry.name
                    call(callback,entry.id)
                    expand(false)
                end)
            end
        end
        if count==0 then
            local empty=label(results,#entries==0 and "No units loaded - refresh" or "No matching units",UDim2.new(1,-4,0,32),nil,11)
            empty.TextColor3=C.muted
        end
        results.CanvasPosition=Vector2.zero
    end
    local function reload()
        local ok,value=pcall(provider)
        entries=ok and type(value)=="table" and value or {}
        if alive and results.Parent then render() end
    end
    on(selectButton.Activated,function()
        expand(not expanded)
        if expanded then reload() end
    end)
    on(refresh.Activated,reload)
    on(search:GetPropertyChangedSignal("Text"),function() if expanded then render() end end)
    return selectButton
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
    local function set(value)
        box.Text=tostring(value)
        call(callback,box.Text,false)
        if self.ConfigChanged then self.ConfigChanged() end
    end
    on(box.FocusLost,function(enterPressed)
        call(callback,box.Text,enterPressed)
        if self.ConfigChanged then self.ConfigChanged() end
    end)
    table.insert(self.ConfigControls,{key=tab.."/"..name,kind="textbox",default=tostring(default or ""),get=function() return box.Text end,set=set,valid=function(v) return type(v)=="string" and #v<=256 end})
    return box
end
function Hub:InstallConfig()
    if self.ConfigInstalled then return end
    self.ConfigInstalled=true
    local http=game:GetService("HttpService")
    local folder="AgonyHub_Configs/AnimePack_"..tostring(player.UserId)
    local metaPath=folder.."/_autoload.json"
    local indexPath=folder.."/_profiles.json"
    local controls=self.ConfigControls
    local autoLoad,restoring,ready=false,false,false
    local retained={}
    local resetHidden=false
    local generation=0
    local page=pageFor("Settings")
    local function order(row,n) row.LayoutOrder=n;return row end
    local function cleanName(name)
        local n=tostring(name or "Default"):gsub("[^%w_%-]","_"):sub(1,36)
        if n=="" or n=="_autoload" or n=="_profiles" then return "Default" end
        return n
    end
    local function ensureFolder()
        if type(makefolder)~="function" or type(writefile)~="function" or type(readfile)~="function" or type(isfile)~="function" then return false end
        for _,path in ipairs({"AgonyHub_Configs",folder}) do
            if type(isfolder)~="function" or not isfolder(path) then pcall(makefolder,path) end
        end
        return true
    end
    local function readJson(path)
        if type(readfile)~="function" or type(isfile)~="function" then return nil end
        local ok,data=pcall(function() if isfile(path) then return http:JSONDecode(readfile(path)) end end)
        return ok and type(data)=="table" and data or nil
    end
    local function writeJson(path,data)
        local ok,result=pcall(function()
            if not ensureFolder() then return false end
            local body=http:JSONEncode(data)
            if writefile(path,body)==false then return false end
            return isfile(path) and readfile(path)==body
        end)
        return ok and result==true
    end
    local reset=rightButton(order(card(page,"Reset Config"),-110),"RESET")
    reset.BackgroundColor3=C.red
    local autoRow=order(card(page,"Auto Load"),-109)
    local nameBox=rounded(ui("TextBox",order(card(page,"Config Name"),-108),{Size=UDim2.fromOffset(150,30),Position=UDim2.new(1,-161,0.5,-15),BackgroundColor3=C.side,BorderSizePixel=0,TextColor3=C.white,Text="Default",PlaceholderText="Config name",ClearTextOnFocus=false,Font=Enum.Font.Gotham,TextSize=12}),8)
    local filesButton=rightButton(order(card(page,"Add Config File"),-107),"VIEW FILES")
    local filesList=rounded(ui("ScrollingFrame",page,{Size=UDim2.new(1,-2,0,108),BackgroundColor3=C.side,BorderSizePixel=0,Visible=false,ScrollBarThickness=3,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollingDirection=Enum.ScrollingDirection.Y,Active=true}),8)
    filesList.LayoutOrder=-106
    ui("UIListLayout",filesList,{Padding=UDim.new(0,3),SortOrder=Enum.SortOrder.LayoutOrder})
    local save=rightButton(order(card(page,"Save Config"),-105),"SAVE")
    save.BackgroundColor3=C.green
    local load=rightButton(order(card(page,"Load Config"),-104),"LOAD")
    load.BackgroundColor3=C.blue
    local copy=rightButton(order(card(page,"Copy Config"),-103),"COPY")
    copy.BackgroundColor3=C.blue
    local pasteRow=order(card(page,"Paste Config"),-102)
    pasteRow.Size=UDim2.new(1,-2,0,94)
    for _,child in ipairs(pasteRow:GetChildren()) do if child:IsA("TextLabel") then child.Size=UDim2.new(1,-20,0,30) end end
    local paste=rounded(ui("TextBox",pasteRow,{Size=UDim2.new(1,-20,0,49),Position=UDim2.fromOffset(10,36),BackgroundColor3=C.side,BorderSizePixel=0,TextColor3=C.white,Text="",PlaceholderText="Paste Config Code Here...",ClearTextOnFocus=false,MultiLine=true,TextWrapped=false,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.Code,TextSize=11}),8)
    local apply=rightButton(order(card(page,"Apply Pasted Code"),-101),"APPLY")
    apply.BackgroundColor3=C.green
    local function feedback(b,message)
        local original=b:GetAttribute("ConfigButtonText") or b.Text
        b:SetAttribute("ConfigButtonText",original)
        b.Text=message
        task.delay(1.4,function() if alive and b.Parent and b.Text==message then b.Text=original end end)
    end
    local function snapshot()
        local values={}
        if not resetHidden then
            local prior=readJson(folder.."/"..cleanName(nameBox.Text)..".json")
            if prior and prior.Game=="Steal an Anime Pack" and type(prior.Values)=="table" then
                for key,value in pairs(prior.Values) do values[key]=value end
            end
            for key,value in pairs(retained) do values[key]=value end
        end
        for _,entry in ipairs(controls) do values[entry.key]=entry.get() end
        return {Game="Steal an Anime Pack",Version=1,ConfigName=cleanName(nameBox.Text),AutoLoad=autoLoad,Values=values}
    end
    local function saveMeta()
        return writeJson(metaPath,{AutoLoad=autoLoad,ConfigName=cleanName(nameBox.Text)})
    end
    local function names()
        local set={}
        local indexed=readJson(indexPath) or {}
        for _,n in ipairs(indexed) do if type(n)=="string" then set[cleanName(n)]=true end end
        if type(listfiles)=="function" then
            local ok,paths=pcall(listfiles,folder)
            if ok and type(paths)=="table" then
                for _,path in ipairs(paths) do
                    local n=tostring(path):gsub("\\","/"):match("([^/]+)%.json$")
                    if n and n~="_autoload" and n~="_profiles" then set[cleanName(n)]=true end
                end
            end
        end
        local list={}
        for n in pairs(set) do
            if type(isfile)=="function" then
                local ok,exists=pcall(isfile,folder.."/"..n..".json")
                if ok and exists then list[#list+1]=n end
            end
        end
        table.sort(list)
        return list
    end
    local function saveCurrent()
        local data=snapshot()
        nameBox.Text=data.ConfigName
        if not writeJson(folder.."/"..data.ConfigName..".json",data) then return false end
        local list=names()
        if not table.find(list,data.ConfigName) then list[#list+1]=data.ConfigName end
        writeJson(indexPath,list)
        saveMeta()
        retained=table.clone(data.Values)
        resetHidden=false
        return true
    end
    self.FlushConfig=function() if autoLoad and ready and not restoring then return saveCurrent() end return true end
    local setAuto
    local function scheduleSave()
        if not ready or not autoLoad or restoring then return end
        generation+=1
        local ticket=generation
        task.delay(0.65,function()
            if alive and ready and autoLoad and not restoring and ticket==generation then
                if not saveCurrent() then warn("[AGONY CONFIG] Auto save failed") end
            end
        end)
    end
    self.ConfigChanged=scheduleSave
    local function restore(data,useDefaults,keepAuto)
        if type(data)~="table" or data.Game~="Steal an Anime Pack" or type(data.Values)~="table" then return false,"INVALID CONFIG" end
        local desired={}
        for _,entry in ipairs(controls) do
            local value=data.Values[entry.key]
            if value==nil and useDefaults then value=entry.default end
            if value~=nil then
                if not entry.valid(value) then return false,"INVALID VALUE" end
                desired[entry.key]=value
            end
        end
        if desired["Dungeon/Auto Dungeon"]==true and desired["Farm/Auto Treadmill"]==true then desired["Farm/Auto Treadmill"]=false end
        if desired["Farm/Auto Treadmill"]==true and (desired["Farm/Auto Steal"]==true or desired["Main/Auto Place"]==true) then return false,"MODE CONFLICT" end
        restoring=true
        generation+=1
        local ok,err=pcall(function()
            for _,entry in ipairs(controls) do if entry.kind=="toggle" and desired[entry.key]==false then entry.set(false) end end
            for _,entry in ipairs(controls) do if entry.kind~="toggle" and desired[entry.key]~=nil then entry.set(desired[entry.key]) end end
            for _,entry in ipairs(controls) do if entry.kind=="toggle" and desired[entry.key]==true then entry.set(true) end end
            if not keepAuto and type(data.AutoLoad)=="boolean" then setAuto(data.AutoLoad) end
            if type(data.ConfigName)=="string" then nameBox.Text=cleanName(data.ConfigName) end
        end)
        restoring=false
        if not ok then warn("[AGONY CONFIG]",err);return false,"APPLY FAILED" end
        for _,entry in ipairs(controls) do
            if desired[entry.key]~=nil and entry.get()~=desired[entry.key] then return false,"CHECK SETTINGS" end
        end
        retained=useDefaults and {} or table.clone(data.Values)
        resetHidden=useDefaults==true
        return true,"APPLIED"
    end
    setAuto=toggle(autoRow,function(value)
        autoLoad=value
        generation+=1
        if restoring or not ready then return end
        if value then
            local ok=saveCurrent()
            if not ok then warn("[AGONY CONFIG] Auto Load requires working file APIs") end
        else saveMeta() end
    end)
    on(nameBox.FocusLost,function() nameBox.Text=cleanName(nameBox.Text) end)
    on(save.Activated,function() feedback(save,saveCurrent() and "SAVED" or "SAVE FAILED") end)
    on(load.Activated,function()
        local data=readJson(folder.."/"..cleanName(nameBox.Text)..".json")
        if not data then feedback(load,"NOT FOUND");return end
        local ok,msg=restore(data,false,false)
        if ok then saveMeta() end
        feedback(load,ok and "LOADED" or msg)
    end)
    on(copy.Activated,function()
        local ok,body=pcall(http.JSONEncode,http,snapshot())
        if not ok then feedback(copy,"ENCODE FAILED");return end
        local code="AGONYAP1|"..body
        paste.Text=code
        local fn=type(setclipboard)=="function" and setclipboard or type(toclipboard)=="function" and toclipboard
        local good,result=false,nil
        if fn then good,result=pcall(fn,code) end
        feedback(copy,good and result~=false and "COPIED" or "IN PASTE BOX")
    end)
    on(apply.Activated,function()
        local code=paste.Text:match("^%s*(.-)%s*$") or ""
        if #code>65536 or code:sub(1,9)~="AGONYAP1|" then feedback(apply,"INVALID CODE");return end
        local ok,data=pcall(http.JSONDecode,http,code:sub(10))
        if not ok then feedback(apply,"INVALID CODE");return end
        local good,msg=restore(data,false,false)
        if good then saveMeta();scheduleSave() end
        feedback(apply,msg)
    end)
    on(reset.Activated,function()
        local good,msg=restore({Game="Steal an Anime Pack",Values={},AutoLoad=false,ConfigName=nameBox.Text},true,false)
        if good then saveMeta();paste.Text="" end
        feedback(reset,good and "RESET DONE" or msg)
    end)
    on(filesButton.Activated,function()
        filesList.Visible=not filesList.Visible
        if not filesList.Visible then filesButton.Text="VIEW FILES";return end
        filesButton.Text="HIDE FILES"
        for _,child in ipairs(filesList:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
        local list=names()
        if #list==0 then label(filesList,"NO SAVED CONFIGS",UDim2.new(1,-8,0,28),nil,10) end
        for i,n in ipairs(list) do
            local b=button(filesList,n,UDim2.new(1,-10,0,26))
            b.LayoutOrder=i
            b.TextXAlignment=Enum.TextXAlignment.Left
            b.Activated:Connect(function()
                if not alive then return end
                nameBox.Text=n
                filesList.Visible=false
                filesButton.Text="VIEW FILES"
            end)
        end
        filesList.CanvasPosition=Vector2.zero
    end)
    local meta=readJson(metaPath)
    if meta and type(meta.ConfigName)=="string" then nameBox.Text=cleanName(meta.ConfigName) end
    if meta and meta.AutoLoad==true then
        local data=readJson(folder.."/"..cleanName(nameBox.Text)..".json")
        local ok=false
        if data then ok=restore(data,false,true) end
        if ok then setAuto(true) else warn("[AGONY CONFIG] Auto Load skipped: missing or invalid profile") end
    end
    ready=true
end
function Hub:Label(tab, name, value)
    local t = status(pageFor(tab), name)
    t.Text = tostring(value or "")
    return t
end
function Hub:Section(tab, name, prefix)
    local f=ui("Frame",pageFor(tab),{Size=UDim2.new(1,-2,0,29),BackgroundTransparency=1})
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
function Hub:Dashboard(tab)
    local page=pageFor(tab)
    if self.HomeBuilt then return end
    self.HomeBuilt=true
    local hero=rounded(ui("Frame",page,{Size=UDim2.new(1,-2,0,100),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ClipsDescendants=true}),12)
    gradient(hero,Color3.fromRGB(28,11,19),Color3.fromRGB(67,12,24),12)
    local heroEdge=stroke(hero,C.red,0.25)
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
    local performanceRow=ui("Frame",page,{Size=UDim2.new(1,-2,0,23),BackgroundTransparency=1})
    local performance=label(performanceRow,"PERFORMANCE",UDim2.new(1,-12,1,0),UDim2.fromOffset(8,0),11)
    performance.TextColor3=C.red
    local metrics=ui("Frame",page,{Size=UDim2.new(1,-2,0,106),BackgroundTransparency=1})
    local function metric(index,name,caption,color)
        local f=rounded(ui("Frame",metrics,{Size=UDim2.new(0.25,-6,1,0),Position=UDim2.new((index-1)*0.25,(index-1)*2,0,0),LayoutOrder=index,BackgroundColor3=C.card,BorderSizePixel=0}),10)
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
    local homeCards=ui("Frame",page,{Size=UDim2.new(1,-2,0,166),BackgroundTransparency=1})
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
local duration = math.max(0, tonumber(options.LoadingTime) or 3)
local function finish()
    if not alive or screen.Parent ~= pg then return end
    loading:Destroy()
    float.Visible = true
    if options.OpenOnLoad then window.Visible = true end
    Hub.LoadingFinishedAt = os.clock()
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
local pg = player:WaitForChild("PlayerGui")
for _, gui in ipairs(pg:GetChildren()) do
    if gui:IsA("ScreenGui") and gui.Name == "AgonyHubLoading" then gui:Destroy() end
end
local Hub = AgonyUI.Create({
    Id = "AgonyHubUI",
    Version = IsDungeon and "DUNGEON" or "STEAL AN ANIME PACK",
    Developer = "mrpopsicle12",
    HideUsername = true,
    DiscordURL = "https://discord.gg/PNrfkj73eT",
    TikTokURL = "https://www.tiktok.com/@mrpopscle12?is_from_webapp=1&sender_device=pc",
    Tabs = IsDungeon and {"Main","Dungeon","Settings"} or {"Home", "Main", "Farm", "Dungeon", "Shop", "Settings"},
    Descriptions = {Main = IsDungeon and "Dungeon session" or "Packs / Upgrades / Gear / Rebirth", Farm = "Auto Steal / Treadmill", Dungeon = "Dungeon selection / entry", Shop = "Aura / Coach", Settings = "Preferences"},
    OpenOnLoad = true,
    LoadingTime = 3,
    Logo = "",
    LogoURL = "https://raw.githubusercontent.com/mrpopsicle12/AgonyHubAssets/main/agony.png",
    UseCustomCommunityIcons = false,
    TabIcons = {
        Home = "rbxassetid://10723407389",
        Farm = "rbxassetid://10734975692",
        Settings = "rbxassetid://10734950309",
    },
})
if IsDungeon then
    function controller.InstallDungeonMode(hub)
        local autoTreadmill=true
        local autoRestart=false
        local autoApply=false
        local antiAfk=true
        local reduceEffects=false
        local optimizer=false
        local nextTread=0
        local nextAuto=0
        local sentAuto
        local autoAttempts=0
        local lastRoot
        local messages={}
        local savedEffects=setmetatable({},{__mode="k"})
        local signals={}
        local function status(key,value)
            if messages[key]~=value then messages[key]=value;print("[AGONY Dungeon] "..value) end
        end
        local function fire(name,...)
            local item=remote("Towers",name)
            if not item or not (item:IsA("RemoteEvent") or item:IsA("UnreliableRemoteEvent")) then
                status(name,"Missing Towers."..name)
                return false
            end
            local ok,err=pcall(item.FireServer,item,...)
            if not ok then report("dungeon_"..name,err) end
            return ok
        end
        local function nativeAuto()
            local own=pg:FindFirstChild("AgonyHubUI")
            for _,object in ipairs(pg:GetDescendants()) do
                if (not own or not object:IsDescendantOf(own)) and (object:IsA("TextLabel") or object:IsA("TextButton")) then
                    local value=object.Text:upper():gsub("%s+","")
                    if value=="AUTO:ON" or value=="AUTO:OFF" then
                        local visible=true
                        local parent=object
                        while parent and parent~=pg do
                            if parent:IsA("GuiObject") and not parent.Visible or parent:IsA("ScreenGui") and not parent.Enabled then visible=false;break end
                            parent=parent.Parent
                        end
                        if visible then
                            local button=object
                            while button and button~=pg and not button:IsA("GuiButton") do button=button.Parent end
                            return value=="AUTO:ON",button~=pg and button or nil
                        end
                    end
                end
            end
        end
        local function treadmillActive(cfg)
            local attr=cfg.Attributes and cfg.Attributes.Running
            if type(attr)=="string" and player:GetAttribute(attr) then return true end
            local folder=type(cfg.WorldFolder)=="string" and workspace:FindFirstChild(cfg.WorldFolder)
            return folder and folder:FindFirstChild("Treadmill_"..player.UserId)~=nil or false
        end
        local function placement(hrp,cfg)
            local setting=cfg.Placement
            if type(setting)~="table" then return nil end
            local distance=tonumber(setting.Distance)
            local clearance=tonumber(setting.ClearanceStuds)
            local height=tonumber(setting.RayHeight)
            local depth=tonumber(setting.RayDepth)
            if not (distance and clearance and height and depth) then return nil end
            local params=RaycastParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            local excluded={}
            local folder=type(cfg.WorldFolder)=="string" and workspace:FindFirstChild(cfg.WorldFolder)
            if folder then excluded[#excluded+1]=folder end
            for _,other in ipairs(Players:GetPlayers()) do
                if other.Character then excluded[#excluded+1]=other.Character end
            end
            params.FilterDescendantsInstances=excluded
            local look=hrp.CFrame.LookVector
            look=Vector3.new(look.X,0,look.Z)
            look=look.Magnitude>0.01 and look.Unit or Vector3.new(0,0,-1)
            local side=look:Cross(Vector3.yAxis)
            for _,direction in ipairs({look,side,-side,-look}) do
                local ahead=direction*(distance+clearance)
                if not workspace:Raycast(hrp.Position,ahead,params) then
                    local origin=hrp.Position+direction*distance+Vector3.new(0,height,0)
                    local hit=workspace:Raycast(origin,Vector3.new(0,-height-depth,0),params)
                    if hit and hit.Normal.Y>0.7 and math.abs(hit.Position.Y-hrp.Position.Y)<10 then return hit.Position,look end
                end
            end
        end
        local function step()
            local hrp=root()
            if not hrp then return end
            if lastRoot~=hrp then lastRoot=hrp;sentAuto=nil;autoAttempts=0;nextAuto=0;nextTread=0 end
            local now=os.clock()
            if (autoRestart or autoApply) and now>=nextAuto then
                nextAuto=now+6
                local actual,button=nativeAuto()
                if actual==autoRestart then
                    sentAuto=autoRestart
                    autoApply=false
                    autoAttempts=0
                    status("auto",autoRestart and "Native Auto ON confirmed" or "Native Auto OFF confirmed")
                elseif actual~=nil or sentAuto~=autoRestart or autoApply then
                    local clicked=false
                    if autoAttempts%2==1 and actual~=nil and button and button:IsA("GuiButton") and type(firesignal)=="function" then
                        clicked=pcall(firesignal,button.Activated)
                    end
                    autoAttempts=autoAttempts+1
                    local cfg=filters.config("TowerConfig")
                    local key=cfg and cfg.Remote and cfg.Remote.SetAuto or "SetAuto"
                    if clicked or fire(key,autoRestart) then
                        sentAuto=autoRestart
                        status("auto",autoRestart and "Auto ON requested; waiting for confirmation" or "Auto OFF requested; waiting for confirmation")
                    end
                end
            end
            if autoTreadmill and now>=nextTread then
                nextTread=now+6
                local cfg=filters.config("DungeonTreadmillConfig")
                if not cfg then status("treadmill","DungeonTreadmillConfig not loaded");return end
                if treadmillActive(cfg) then status("treadmill","Treadmill active");return end
                local position,look=placement(hrp,cfg)
                if not position then status("treadmill","Waiting for clear treadmill space");return end
                if fire("Treadmill",{Position=position,Look=look}) then status("treadmill","Treadmill placement requested") end
            end
        end
        local function pulse()
            if disposed or not antiAfk then return end
            pcall(function()
                local virtual=game:GetService("VirtualUser")
                virtual:CaptureController()
                virtual:ClickButton2(Vector2.new(-1,-1))
            end)
        end
        local basic={ParticleEmitter=true,Trail=true,Beam=true}
        local extra={Smoke=true,Fire=true,Sparkles=true,PointLight=true,SpotLight=true,SurfaceLight=true,BloomEffect=true,SunRaysEffect=true,DepthOfFieldEffect=true}
        local function effect(object)
            if (reduceEffects or optimizer) and basic[object.ClassName] or optimizer and extra[object.ClassName] then
                if savedEffects[object]==nil then
                    local ok,value=pcall(function() return object.Enabled end)
                    if ok then savedEffects[object]=value;object.Enabled=false end
                end
            end
        end
        local function refreshEffects()
            for object,value in pairs(savedEffects) do
                if object.Parent then pcall(function() object.Enabled=value end) end
            end
            table.clear(savedEffects)
            if reduceEffects or optimizer then
                for _,object in ipairs(workspace:GetDescendants()) do effect(object) end
            end
        end
        hub:Section("Dungeon","Dungeon",false)
        hub:Toggle("Dungeon","Auto Treadmill",true,function(value) autoTreadmill=value;nextTread=0 end)
        hub:Toggle("Dungeon","Auto Mode",false,function(value) autoApply=true;autoRestart=value;nextAuto=0;sentAuto=nil;autoAttempts=0 end,"Dungeon/Auto Restart")
        hub:Section("Settings","Player",false)
        hub:Toggle("Settings","Anti AFK",true,function(value) antiAfk=value end)
        hub:Section("Settings","Visuals",false)
        hub:Toggle("Settings","Reduce Visual Effects",false,function(value) reduceEffects=value;refreshEffects() end)
        hub:Toggle("Settings","Optimizer",false,function(value) optimizer=value;refreshEffects() end)
        hub:Toggle("Settings","No Camera Shake",false,function(value)
            local ok,result=invoke("Settings","Update",{Id="CameraShake",Value=not value})
            if not ok then status("shake","Camera shake setting unavailable") end
        end)
        signals[#signals+1]=player.Idled:Connect(pulse)
        signals[#signals+1]=workspace.DescendantAdded:Connect(function(object)
            if not disposed then pcall(effect,object) end
        end)
        local oldStop=controller.Stop
        function controller.Stop()
            if disposed then return end
            oldStop()
            for _,connection in ipairs(signals) do connection:Disconnect() end
            reduceEffects=false
            optimizer=false
            refreshEffects()
        end
        hub:Button("Settings","Unload UI","UNLOAD",function()
            controller.Stop()
            hub:Destroy()
        end)
        local scene=pg:FindFirstChild("AgonyHubUI")
        if scene then scene.Destroying:Connect(controller.Stop) end
        hub:InstallConfig()
        hub:ShowTab("Main")
        task.spawn(function()
            while not disposed do
                local ok,err=pcall(step)
                if not ok then report("dungeon_mode",err) end
                task.wait(0.5)
            end
        end)
        task.spawn(function()
            while not disposed do
                task.wait(240)
                pulse()
            end
        end)
    end
    Hub:Home("Main")
    controller.InstallDungeonMode(Hub)
    print("[AGONY V51] Dungeon mode ready; PlaceId="..tostring(PlaceId))
    return
end
Hub:Home("Home")
Hub:Section("Farm", "Auto Steal", false)
local setStealToggle, setTreadmillToggle, setPlaceToggle
setStealToggle = Hub:Toggle("Farm", "Auto Steal", false, function(enabled)
    if disposed then return end
    if enabled then
        if setTreadmillToggle then setTreadmillToggle(false) end
        requested = true
        publish("Starting")
    else
        pauseWorker()
    end
end)
local stages,stageNumbers={},{}
local gameFolder=workspace:FindFirstChild("Game")
local packFolder=gameFolder and gameFolder:FindFirstChild("Packs")
if packFolder then
    for _,folder in ipairs(packFolder:GetChildren()) do
        local n=tonumber(folder.Name:match("^Stage(%d+)$"))
        if n then table.insert(stageNumbers,n) end
    end
end
if #stageNumbers==0 then for n=1,10 do table.insert(stageNumbers,n) end end
table.sort(stageNumbers)
table.insert(stages,"Auto (Speed)")
for _,n in ipairs(stageNumbers) do table.insert(stages,"Stage "..n) end
CONFIG.Stage=stageNumbers[1]
Hub:Dropdown("Farm", "Select Stage", stages, "Auto (Speed)", function(value)
    filters.auto=value=="Auto (Speed)"
    if not filters.auto then controller.SetStage(tonumber(value:match("%d+")) or 1) end
end)
local rarityChoices={"All"}
do
    local cfg=filters.config("PacksConfig")
    if cfg and type(cfg.RarityRank)=="table" then
        local ranked={}
        for name,rank in pairs(cfg.RarityRank) do if type(name)=="string" and type(rank)=="number" and name~="All" then table.insert(ranked,{name,rank}) end end
        table.sort(ranked,function(a,b) return a[2]<b[2] end)
        for _,entry in ipairs(ranked) do table.insert(rarityChoices,entry[1]) end
    end
end
Hub:Dropdown("Farm","Pack Rarity",rarityChoices,"All",function(value) filters.rarity=value end)
Hub:Dropdown("Farm","Pack Mutation",{"All","Normal","Gold","Emerald","Diamond","Cursed","Transcendent","Glitched","Mystic","Demonic"},"All",function(value) filters.mutation=value end)
Hub:Textbox("Farm","Minimum Luck","0 = All","0",function(value) filters.luck=math.max(0,tonumber(value:gsub("^%s*[xX]","")) or 0) end)
Hub:Section("Main","Packs",false)
setPlaceToggle=Hub:Toggle("Main","Auto Place",false,function(enabled)
    if disposed then return end
    if enabled and setTreadmillToggle then setTreadmillToggle(false) end
    placeRequested=enabled
    nextPlace=0
    if not enabled and not requested then
        running=false
        stopRun()
    end
    setStatus(placeStatusLabel,enabled and "Starting" or "Idle")
end)
Hub:Toggle("Main","Equip Best",false,function(enabled) equipRequested=enabled;setStatus(equipStatusLabel,enabled and "Starting" or "Idle") end)
Hub:Section("Farm", "Treadmill", false)
setTreadmillToggle = Hub:Toggle("Farm", "Auto Treadmill", false, function(enabled)
    if disposed then return end
    if enabled then
        if controller.DungeonEnabled and controller.DungeonEnabled() then error("Turn off Auto Dungeon before enabling Auto Treadmill",0) end
        if setStealToggle then setStealToggle(false) end
        if setPlaceToggle then setPlaceToggle(false) end
        treadmillRequested = true
        treadmillPart = nil
        treadmillTargetPart = nil
        nextTreadmillSearch = 0
        treadmillArrived = false
        treadmillArrivedAt = 0
        resetBoost()
        publishTreadmill("Starting")
    else
        treadmillRequested = false
        running = false
        stopRun()
        publishTreadmill("Idle")
    end
end)
Hub:Toggle("Farm", "Auto Boost", false, function(enabled)
    boostEnabled = enabled
    resetBoost()
end)
local function addRecoveredFeatures(Hub)
    local enabled,cache={},{}
    local effects=setmetatable({},{__mode="k"})
    local function moduleAt(parent,name)
        if not parent then return nil end
        local item=parent:FindFirstChild(name)
        if not item or not item:IsA("ModuleScript") then return nil end
        if cache[item] then return cache[item] end
        local ok,value=pcall(require,item)
        if ok and type(value)=="table" then cache[item]=value;return value end
    end
    local function config(name)
        local shared=RS:FindFirstChild("Shared")
        return moduleAt(shared and shared:FindFirstChild("Configs"),name)
    end
    local function data(key)
        local shared=RS:FindFirstChild("Shared")
        local modules=shared and shared:FindFirstChild("Modules")
        local receiver=modules and modules:FindFirstChild("DataReceiver")
        local state=moduleAt(modules,"DataReceiver")
        local raw=state and state.Data
        if type(raw)=="table" and type(raw.Player)=="table" and raw.Player[key]~=nil then return raw.Player[key] end
        local pd=moduleAt(receiver,"PlayerData")
        if not pd or type(pd.Get)~="function" then return nil end
        local ok,value=pcall(pd.Get,key)
        if ok then return value end
    end
    local function num(key) return tonumber(data(key)) end
    local lastMessages={}
    local function status(key,value)
        if lastMessages[key]~=value then
            lastMessages[key]=value
            log(tostring(key)..": "..tostring(value))
        end
    end
    local function success(ok,result) return ok and (result==true or (type(result)=="table" and result.Success==true)) end
    local function add(tab,key,name)
        Hub:Toggle(tab,name,false,function(value) enabled[key]=value;status(key,value and "Waiting" or "Idle") end)
    end
    local function request(key,group,name,...)
        if not enabled[key] or disposed then return end
        local ok,result=invoke(group,name,...)
        status(key,success(ok,result) and "Success" or (not ok and "Unavailable / refused" or "Not confirmed"))
        return ok,result
    end
    local function paidUpgrade(key,moduleName,method,levelKey,group,name,arg)
        local cfg=config(moduleName)
        local level=data(levelKey)
        local cash=num("Cash")
        if not cfg or type(cfg[method])~="function" or level==nil or cash==nil then status(key,"Data not ready");return end
        local ok,price=pcall(cfg[method],level)
        price=ok and tonumber(price) or nil
        if not price then status(key,"No next upgrade");return end
        if cash<price then status(key,"Waiting for cash");return end
        request(key,group,name,arg)
    end
    local function rebirth()
        local cfg=config("RebirthConfig")
        local req=cfg and cfg.Requirement
        local count,speed=num("Rebirths"),num("Speed")
        if type(req)~="table" or not tonumber(req.Base) or not tonumber(req.Growth) or count==nil or speed==nil then status("rebirth","Data not ready");return end
        if speed<tonumber(req.Base)*tonumber(req.Growth)^count then status("rebirth","Waiting for speed");return end
        if carrying()~=false or isTraining() or running then status("rebirth","Waiting for idle");return end
        request("rebirth","Rebirth","Request")
    end
    local skip={}
    local function optionList(cfg,field,first)
        local values={first}
        if cfg and type(cfg[field])=="table" then
            for _,value in ipairs(cfg[field]) do
                if type(value)=="string" then table.insert(values,value) end
            end
        end
        return values
    end
    local function shopStep(kind)
        local buy,equip=kind.."buy",kind.."equip"
        if not enabled[buy] and not enabled[equip] then return end
        local aura=kind=="aura"
        local group=aura and "Auras" or "Coaches"
        local cfg=config(aura and "AurasConfig" or "CoachConfig")
        local state=data(group)
        local cash=num("Cash")
        local entries=cfg and (aura and cfg.Ordered or cfg.Coaches)
        local function note(value)
            if enabled[buy] then status(buy,value) end
            if enabled[equip] then status(equip,value) end
        end
        if type(entries)~="table" or type(state)~="table" or type(state.Owned)~="table" or not cash then note("Data not ready");return end
        local util,window
        if not aura then
            local shared=RS:FindFirstChild("Shared")
            util=moduleAt(shared and shared:FindFirstChild("Utilities"),"CoachUtil")
            if not util or type(util.GetWindow)~="function" or type(util.GetRemaining)~="function" or type(util.Get)~="function" then note("Coach stock unavailable");return end
            local ok,value=pcall(util.GetWindow,workspace:GetServerTimeNow())
            if not ok or value==nil then note("Coach window unavailable");return end
            window=value
        end
        local bestOwned,bestOwnedMult,bestBuy,bestBuyMult=nil,0,nil,0
        for _,entry in pairs(entries) do
            if type(entry)=="table" and type(entry.Id)=="string" then
                local id=entry.Id
                local mult=aura and tonumber(entry.SpeedMultiplier) or (tonumber(entry.Boost) and 1+tonumber(entry.Boost))
                if not aura and type(util.GetEntryMultiplier)=="function" then
                    local ok,record=pcall(util.Get,id)
                    if ok and type(record)=="table" then
                        local good,m=pcall(util.GetEntryMultiplier,record)
                        if good and tonumber(m) then mult=tonumber(m) end
                    end
                end
                local owns=state.Owned[id]==true or (not aura and (tonumber(state.Owned[id]) or 0)>0)
                if mult and owns and mult>bestOwnedMult then bestOwned,bestOwnedMult=id,mult end
                local price=tonumber(entry.CashPrice or entry.Price or entry.Cost)
                if mult and not owns and price and price>=0 and price<=cash and not entry.DungeonOnly and not entry.Limited and not entry.Featured and os.clock()>=(skip[group..id] or 0) then
                    local available=true
                    if not aura then
                        local ok,record=pcall(util.Get,id)
                        local good,left=pcall(util.GetRemaining,state,ok and type(record)=="table" and record or entry,window)
                        available=good and tonumber(left)~=nil and tonumber(left)>0
                    end
                    if available and mult>bestBuyMult then bestBuy,bestBuyMult=id,mult end
                end
            end
        end
        if enabled[buy] then
            if upgradeRequested and aura then status(buy,"Upgrade All active")
            elseif bestBuy and bestBuyMult>bestOwnedMult then
                local ok,result=request(buy,group,"Purchase",bestBuy)
                skip[group..bestBuy]=os.clock()+(success(ok,result) and 15 or 120)
                return
            else status(buy,"No affordable better option") end
        end
        if enabled[equip] then
            if not bestOwned then status(equip,"No owned option")
            elseif tostring(state.Equipped or "")==bestOwned then status(equip,"Best equipped")
            elseif os.clock()>=(skip[group.."equip"..bestOwned] or 0) then
                local ok,result=request(equip,group,"Equip",bestOwned)
                skip[group.."equip"..bestOwned]=os.clock()+(success(ok,result) and 10 or 60)
            end
        end
    end
    local openRetry={}
    local function openStep()
        local inventory=data("Inventory")
        local packs=type(inventory)=="table" and inventory.Packs
        local placed=type(packs)=="table" and packs.Placed
        if type(placed)~="table" then status("open","Inventory not ready");return end
        local now=os.time()
        local live={}
        for _,entry in pairs(placed) do
            if disposed or not enabled.open then break end
            if type(entry)=="table" and entry.Id~=nil then
                local id=entry.Id
                live[id]=true
                if entry.Kind~="Character" and not entry.OpenedAt and (tonumber(entry.GrowthEndsAt) or math.huge)<=now and os.clock()>=(openRetry[id] or 0) then
                    local ok,result=request("open","Packs","OpenOwned",id)
                    openRetry[id]=os.clock()+(success(ok,result) and 30 or 10)
                    if not success(ok,result) then
                        report("open_result",type(result)=="table" and tostring(result.Reason or result.Message or "Not confirmed") or tostring(result))
                    end
                    task.wait(0.5)
                end
            end
        end
        for id in pairs(openRetry) do if not live[id] then openRetry[id]=nil end end
    end
    local function tutorialState()
        if not enabled.tutorial or disposed or data("TutorialComplete")==true then return nil,nil end
        local cfg=config("TutorialConfig")
        local step=tonumber(data("TutorialStep"))
        if not cfg or type(cfg.Step)~="table" or step==nil then return nil,nil end
        return step,cfg
    end
    function controller.TutorialStage()
        local step,cfg=tutorialState()
        if not cfg then return nil end
        local steps=cfg.Step
        if step==tonumber(steps.StealStagePack) or step==tonumber(steps.ReturnStagePack) then return cfg.StealStage or "Stage2" end
        if step==tonumber(steps.StealPack) or step==tonumber(steps.ReturnToBase) then return "Stage1" end
    end
    local tutorialAt=0
    function controller.TutorialDue()
        if os.clock()<tutorialAt then return false end
        local step,cfg=tutorialState()
        if not cfg then return false end
        local steps=cfg.Step
        return step==tonumber(steps.BoostLuck) or step==tonumber(steps.EarnAuraCash) or step==tonumber(steps.BuyAura) or step==tonumber(steps.VisitFreeGift)
    end
    function controller.TutorialStep()
        if not controller.TutorialDue() or carrying()~=false then return false end
        local step,cfg=tutorialState()
        if not cfg then return false end
        tutorialAt=os.clock()+3
        local steps=cfg.Step
        if step==tonumber(steps.BoostLuck) then
            request("tutorial","LuckMachine","Upgrade",1)
            return true
        elseif step==tonumber(steps.EarnAuraCash) or step==tonumber(steps.BuyAura) then
            local auraCfg=config("AurasConfig")
            local state=data("Auras")
            local owned=type(state)=="table" and state.Owned
            local entries=auraCfg and auraCfg.Ordered
            local cash=num("Cash")
            if type(owned)~="table" or type(entries)~="table" or not cash then return false end
            local best,buy,bestMult,buyMult=nil,nil,0,0
            for _,aura in pairs(entries) do
                if type(aura)=="table" and type(aura.Id)=="string" and aura.DungeonOnly~=true then
                    local mult=tonumber(aura.SpeedMultiplier) or 0
                    local price=tonumber(aura.CashPrice)
                    if owned[aura.Id] and mult>bestMult then best,bestMult=aura.Id,mult end
                    if not owned[aura.Id] and price and price<=cash and mult>buyMult then buy,buyMult=aura.Id,mult end
                end
            end
            if buy and buyMult>bestMult then request("tutorial","Auras","Purchase",buy);return true end
            if best and state.Equipped~=best then request("tutorial","Auras","Equip",best);return true end
            return false
        elseif step==tonumber(steps.VisitFreeGift) then
            local model=ownedPlot()
            local plot=model and model.Parent
            local gift=plot and plot:FindFirstChild("Giftbox")
            local prompt=gift and gift:FindFirstChild("FreeGiftProxy",true)
            if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then return false end
            if not leaveTraining() then return false end
            local spot=promptPosition(prompt)
            if not spot then return false end
            local reached=runTo(CFrame.new(spot),function()
                local current=tutorialState()
                return enabled.tutorial and not disposed and current==step and prompt.Parent~=nil and prompt.Enabled
            end,3)
            if reached and enabled.tutorial and not disposed and tutorialState()==step and prompt.Parent and prompt.Enabled then
                activePrompt=prompt
                pcall(prompt.InputHoldBegin,prompt)
                local deadline=os.clock()+math.max(0,tonumber(prompt.HoldDuration) or 0)+0.2
                while not disposed and enabled.tutorial and prompt.Parent and os.clock()<deadline do task.wait(0.05) end
                if activePrompt==prompt then releasePrompt() end
            end
            return true
        end
        return false
    end
    local function claimStep()
        for _,entry in ipairs({{"Daily","Claim"},{"FreeGift","Claim"},{"Offline","Claim"},{"Index","ClaimReward"}}) do
            if disposed or not enabled.claim then break end
            request("claim",entry[1],entry[2])
            task.wait(0.3)
        end
    end
    local antiConnection
    local function pulseAntiAfk()
        if disposed or not enabled.antiafk then return end
        local ok,err=pcall(function()
            local virtual=game:GetService("VirtualUser")
            virtual:CaptureController()
            virtual:ClickButton2(Vector2.new(-1,-1))
        end)
        if not ok then report("antiafk",err) end
    end
    local lighting=game:GetService("Lighting")
    local quality,shadows,profile
    local function restoreEffects()
        for object,old in pairs(effects) do if object.Parent then pcall(function() object.Enabled=old end) end end
        table.clear(effects)
        if profile then
            for _,connection in ipairs(profile.connections) do connection:Disconnect() end
            profile=nil
        end
        pcall(function() if quality~=nil then settings().Rendering.QualityLevel=quality end end)
        pcall(function() if shadows~=nil then lighting.GlobalShadows=shadows end end)
        quality,shadows=nil,nil
    end
    local basicClasses={ParticleEmitter=true,Trail=true,Beam=true}
    local optimClasses={ParticleEmitter=true,Trail=true,Beam=true,Smoke=true,Fire=true,Sparkles=true,PointLight=true,SpotLight=true,SurfaceLight=true,BloomEffect=true,BlurEffect=true,SunRaysEffect=true,DepthOfFieldEffect=true}
    local function refreshEffects()
        restoreEffects()
        if disposed or not (enabled.graphics or enabled.optim) then return end
        local current={connections={}}
        profile=current
        local classes=enabled.optim and optimClasses or basicClasses
        if enabled.optim then
            pcall(function() quality=settings().Rendering.QualityLevel;settings().Rendering.QualityLevel=Enum.QualityLevel.Level01 end)
            pcall(function() shadows=lighting.GlobalShadows;lighting.GlobalShadows=false end)
        end
        local function apply(object)
            if disposed or profile~=current or not classes[object.ClassName] then return end
            pcall(function()
                if effects[object]==nil then effects[object]=object.Enabled end
                object.Enabled=false
            end)
        end
        for _,container in ipairs({workspace,lighting}) do
            table.insert(current.connections,container.DescendantAdded:Connect(function(object) task.defer(apply,object) end))
        end
        task.spawn(function()
            local stack={workspace,lighting}
            local n=0
            while profile==current and not disposed and #stack>0 do
                local object=table.remove(stack)
                apply(object)
                for _,child in ipairs(object:GetChildren()) do stack[#stack+1]=child end
                n+=1
                if n%80==0 then MovementRunService.Heartbeat:Wait() end
            end
        end)
    end
    local oldStop=controller.Stop
    function controller.Stop()
        oldStop()
        if antiConnection then antiConnection:Disconnect();antiConnection=nil end
        restoreEffects()
    end
    add("Main","open","Auto Open")
    Hub:Section("Main","Rewards & Tutorial",false)
    add("Main","tutorial","Auto Tutorial")
    add("Main","claim","Auto Claim Rewards")
    Hub:Section("Main","Progression",false)
    add("Main","rebirth","Auto Rebirth")
    add("Main","gear","Equip Best Gear")
    add("Main","base","Auto Base Upgrade")
    add("Main","luck","Auto Luck Upgrade")
    add("Main","tread","Auto Treadmill Upgrade")
    Hub:Toggle("Main","Upgrade All",false,function(value) upgradeRequested=value;setStatus(upgradeStatusLabel,value and "Starting" or "Idle") end)
    Hub:Section("Shop","Purchase",false)
    add("Shop","aurabuy","Auto Buy Aura")
    add("Shop","coachbuy","Auto Buy Coach")
    Hub:Section("Shop","Equip",false)
    add("Shop","auraequip","Auto Equip Aura")
    add("Shop","coachequip","Auto Equip Coach")
    Hub:Section("Settings","Player",false)
    Hub:Toggle("Settings","Anti AFK",true,function(value) enabled.antiafk=value end)
    antiConnection=player.Idled:Connect(pulseAntiAfk)
    task.spawn(function()
        while not disposed do
            task.wait(240)
            pulseAntiAfk()
        end
    end)
    Hub:Section("Settings","Visuals",false)
    Hub:Toggle("Settings","Reduce Visual Effects",false,function(value) enabled.graphics=value;refreshEffects() end)
    Hub:Toggle("Settings","Optimizer",false,function(value) enabled.optim=value;refreshEffects() end)
    Hub:Toggle("Settings","No Camera Shake",false,function(value)
        local ok,result=invoke("Settings","Update",{Id="CameraShake",Value=not value})
        if not ok or result~=(not value) then warn("[AGONY] Camera shake setting not confirmed") end
    end)
    local jobs={
        {"open",2,openStep},
        {"claim",60,claimStep},
        {"gear",10,function() if config("ItemConfig") then request("gear","Items","EquipBest") else status("gear","Config unavailable") end end},
        {"base",5,function() paidUpgrade("base","BaseUpgradeConfig","GetPriceForNextLevel","BaseUpgradeLevel","BaseUpgrade","Purchase",{}) end},
        {"luck",5,function() paidUpgrade("luck","LuckMachineConfig","GetPrice","HatchLuckLevel","LuckMachine","Upgrade","One") end},
        {"tread",5,function() if not isTraining() then status("tread","Train on own treadmill");return end;paidUpgrade("tread","TreadmillConfig","GetPriceForNextLevel","TreadmillLevel","Treadmill","Upgrade",{}) end},
        {"rebirth",10,rebirth}
    }
    task.spawn(function()
        local due={}
        while not disposed do
            local now=os.clock()
            for _,job in ipairs(jobs) do
                local key=job[1]
                if enabled[key] and not disposed and not (controller.DungeonBusy and controller.DungeonBusy()) and now>=(due[key] or 0) then
                    due[key]=now+job[2]
                    if upgradeRequested and (key=="base" or key=="luck" or key=="tread") then status(key,"Upgrade All active") else
                        local ok,err=pcall(job[3])
                        if not ok then status(key,"Error - see console");report("extra_"..key,err) end
                    end
                end
            end
            for _,kind in ipairs({"aura","coach"}) do
                if (enabled[kind.."buy"] or enabled[kind.."equip"]) and not disposed and not (controller.DungeonBusy and controller.DungeonBusy()) and now>=(due[kind] or 0) then
                    due[kind]=now+5
                    local ok,err=pcall(shopStep,kind)
                    if not ok then report("shop_"..kind,err) end
                end
            end
            task.wait(1)
        end
        restoreEffects()
    end)
end
addRecoveredFeatures(Hub)
function controller.InstallDungeon(hub)
    local enabled=false
    local enabledAt=0
    local selected="Infinity Castle"
    local generation=0
    local nextAttempt=0
    local busy=false
    local cache={}
    local currentParty
    local partyRevision=0
    local partyConnection
    local lastMessage
    local destination=CFrame.new(1181.24451,69.864151,-514.314758,-0.261279941,5.24622228e-05,-0.965263367,-5.24622228e-05,1,6.85507694e-05,0.965263367,6.85507694e-05,-0.261279941)
    local function status(message)
        if lastMessage~=message then lastMessage=message;print("[AGONY Dungeon] "..message) end
    end
    local function getModule(parent,name)
        local item=parent and parent:FindFirstChild(name)
        if not item or not item:IsA("ModuleScript") then return nil end
        if cache[item] then return cache[item] end
        local ok,result=pcall(require,item)
        if ok and type(result)=="table" then cache[item]=result;return result end
    end
    local function modules()
        local shared=RS:FindFirstChild("Shared")
        local folder=shared and shared:FindFirstChild("Modules")
        local utilities=shared and shared:FindFirstChild("Utilities")
        local receiver=folder and folder:FindFirstChild("DataReceiver")
        return filters.config("TowerConfig"),getModule(utilities,"DungeonUtil"),getModule(utilities,"TowerUtil"),getModule(folder,"ServerClock"),getModule(receiver,"PlayerData"),getModule(folder,"Remotes")
    end
    local function valid(token)
        return enabled and generation==token and not disposed and game.PlaceId==PlaceId
    end
    local function eligibleTeam(tower,pd,towerUtil)
        local packsConfig=filters.config("PacksConfig")
        local chars=filters.config("CharacterConfig")
        if not packsConfig or not chars or type(pd.Get)~="function" then return nil end
        local inventory=pd.Get("Inventory")
        local packs=type(inventory)=="table" and inventory.Packs
        if type(packs)~="table" then return nil end
        local ranks=packsConfig.RarityRank or {}
        local banned={Dungeons=true,DungeonPack=true,InfinityCastle=true,ValleyOfTheEnd=true}
        local candidates,seen={},{}
        for _,group in ipairs({"Backpack","Placed"}) do
            local records=packs[group]
            if type(records)=="table" then
                for _,record in pairs(records) do
                    if type(record)=="table" and record.Id~=nil and not seen[record.Id] and record.OpeningCommittedAt==nil and type(record.CharacterName)=="string" and packsConfig.IsCharacter(record) then
                        local info=chars.Get(record.CharacterName)
                        local rank=info and tonumber(ranks[record.Rarity or info.Rarity])
                        if info and rank and rank>=(ranks.Cosmic or 7) and not banned[tostring(info.Stage)] and not (towerUtil.NeverPlayable and towerUtil.NeverPlayable[record.CharacterName]) then
                            local stats=towerUtil.GetStats(record)
                            local damage=type(stats)=="table" and tonumber(stats.Damage)
                            if not damage then return nil end
                            seen[record.Id]=true
                            candidates[#candidates+1]={id=record.Id,damage=damage}
                        end
                    end
                end
            end
        end
        table.sort(candidates,function(a,b) return a.damage>b.damage end)
        local team={}
        local cap=math.clamp(tonumber(towerUtil.GetTeamSize(pd.Get(tower.DataName))) or 4,1,tonumber(tower.MaxTeamSize) or 5)
        for i=1,math.min(cap,#candidates) do team[i]=candidates[i].id end
        return team
    end
    local function request(remotes,remoteConfig,key,...)
        local args=table.pack(...)
        local ok,result=pcall(function()
            return remotes.Get(remoteConfig.Namespace,remoteConfig[key]):Invoke(table.unpack(args,1,args.n))
        end)
        if ok and type(result)=="table" and result.Success==true then return result end
        status(key.." refused: "..(ok and type(result)=="table" and tostring(result.Message or result.Reason or "Not confirmed") or tostring(result)))
    end
    local function connectParty(remotes,rc)
        if partyConnection then return end
        local ok,connection=pcall(function()
            return remotes.Get(rc.Namespace,rc.Update):Connect(function(party)
                if disposed then return end
                partyRevision+=1
                currentParty=type(party)=="table" and party or nil
            end)
        end)
        if ok then partyConnection=connection or true end
    end
    local function normalize(value)
        local name=tostring(value or ""):lower():gsub("%s*%b()",""):gsub("[^%w]","")
        if name=="doubledungeons" then name="doubledugeons" end
        return name
    end
    local function matches(value)
        return normalize(value)==normalize(selected)
    end
    local function nativeUI()
        local gui=pg:FindFirstChild("DungeonUi")
        return gui,gui and gui:FindFirstChild("Holder")
    end
    local function visible(object)
        if not object then return false end
        while object and object~=pg do
            if object:IsA("GuiObject") and not object.Visible or object:IsA("ScreenGui") and not object.Enabled then return false end
            object=object.Parent
        end
        return true
    end
    local function selectedRow()
        local _,holder=nativeUI()
        local list=holder and holder:FindFirstChild("TowerSelection")
        local rows=list and list:FindFirstChild("ScrollingFrame")
        if not rows then return nil end
        local hints={["Double Dugeons"]={"DoubleDugeons","DoubleDungeons","Template"},["Infinity Castle"]={"InfinityCastle"},["Valley Of The End"]={"ValleyOfTheEnd"}}
        local function isRow(row)
            if not row then return false end
            for _,child in ipairs(row:GetChildren()) do
                if child:IsA("TextLabel") and matches(child.Text) then return true end
            end
            return false
        end
        for _,name in ipairs(hints[selected] or {}) do
            local row=rows:FindFirstChild(name)
            if isRow(row) then return row end
        end
        for _,row in ipairs(rows:GetChildren()) do
            if isRow(row) then return row end
        end
    end
    local function dungeonName()
        local row=selectedRow()
        local difficulty=row and row:FindFirstChild("Difficulty")
        if difficulty and difficulty:IsA("TextLabel") and difficulty.Text~="" then return selected.." ("..difficulty.Text..")" end
        return selected
    end
    local function buttonText(button)
        if not button then return "" end
        local label=button:FindFirstChild("Text")
        if label and label:IsA("TextLabel") then return label.Text end
        if button:IsA("TextButton") then return button.Text end
        for _,child in ipairs(button:GetDescendants()) do
            if child:IsA("TextLabel") and (child.Text=="View" or child.Text=="Enter") then return child.Text end
        end
        return ""
    end
    local function playButton(row)
        if not row then return nil end
        local play=row:FindFirstChild("Play")
        if play and play:IsA("GuiButton") then return play end
        for _,child in ipairs(row:GetDescendants()) do
            if child:IsA("GuiButton") then
                local text=buttonText(child)
                if text=="View" or text=="Enter" then return child end
            end
        end
    end
    local function activate(button)
        if not button or not button:IsA("GuiButton") or not visible(button) or type(firesignal)~="function" then return false end
        return pcall(firesignal,button.Activated)
    end
    local function waitUntil(token,seconds,check)
        local deadline=os.clock()+seconds
        repeat
            if not valid(token) then return nil end
            local value=check()
            if value then return value end
            task.wait(0.1)
        until os.clock()>=deadline
    end
    local function nativePartyMatches()
        if currentParty then
            return tonumber(currentParty.Leader)==player.UserId and matches(currentParty.Dungeon)
        end
        local _,holder=nativeUI()
        local party=holder and holder:FindFirstChild("PartyFrame")
        local title=party and party:FindFirstChild("PartyTitle")
        local name=title and title:IsA("TextLabel") and title.Text:match("|%s*(.+)$")
        return visible(party) and name~=nil and matches(name)
    end
    local function nativeSelect(token)
        if type(firesignal)~="function" then return "fallback" end
        local _,holder=nativeUI()
        local party=holder and holder:FindFirstChild("PartyFrame")
        if visible(party) then return nativePartyMatches() and "party" or "wrong_party" end
        local row=waitUntil(token,3,selectedRow)
        if not row then return "row_missing" end
        local button=playButton(row)
        if not button then return "button_missing" end
        if buttonText(button)=="View" then
            status("Selecting "..selected)
            if not activate(button) then return "fallback" end
            button=waitUntil(token,4,function()
                local candidate=playButton(selectedRow())
                if candidate and buttonText(candidate)=="Enter" then return candidate end
            end)
            if not button then return "view_timeout" end
        end
        if not valid(token) or buttonText(button)~="Enter" then return "enter_unavailable" end
        status("Entering selection: "..selected)
        if not activate(button) then return "fallback" end
        local result=waitUntil(token,5,function()
            local _,h=nativeUI()
            if not h then return nil end
            local team=h:FindFirstChild("TeamFrame",true)
            if visible(team) then return "team" end
            if visible(h:FindFirstChild("PartyFrame")) then return "party" end
        end)
        if result=="team" then
            local _,h=nativeUI()
            local team=h and h:FindFirstChild("TeamFrame",true)
            if not activate(team and team:FindFirstChild("EquipBest")) then return "equip_missing" end
            status("Equipping best team")
            task.wait(0.6)
            if not valid(token) or not activate(team:FindFirstChild("Continue")) then return "continue_missing" end
            result=waitUntil(token,8,function()
                local _,newHolder=nativeUI()
                local p=newHolder and newHolder:FindFirstChild("PartyFrame")
                if visible(p) and nativePartyMatches() then return "party" end
            end)
        end
        if result~="party" then return "selection_timeout" end
        if not waitUntil(token,3,nativePartyMatches) then return "wrong_party" end
        return "party"
    end
    local function portalTarget(tower)
        local path=tower.Portal and tower.Portal.Pad and tower.Portal.Pad.Path
        local found
        if type(path)=="table" and type(path[1])=="string" then
            local node=workspace:FindFirstChild(path[1],true)
            for index=2,#path do
                node=node and node:FindFirstChild(path[index])
            end
            if node and node:IsA("BasePart") then found=node
            elseif node and node:IsA("Model") then found=node.PrimaryPart end
        end
        if found then
            local fraction=tonumber(tower.Portal.Pad.RadiusOfWidth) or 0.48
            return CFrame.new(found.Position+Vector3.new(0,math.min(found.Size.Y/2,3),0)),math.max(found.Size.X,found.Size.Z)*fraction
        end
        return destination,18
    end
    local function recover(token,tower,reason)
        if not valid(token) then return end
        status("Recovery: "..tostring(reason))
        if currentParty and (tonumber(currentParty.Leader)~=player.UserId or not matches(currentParty.Dungeon) or type(currentParty.Members)=="table" and #currentParty.Members>1) then
            status("Existing party detected; waiting")
            nextAttempt=os.clock()+10
            return
        end
        local _,holder=nativeUI()
        local closed=false
        if holder then
            local party=holder:FindFirstChild("PartyFrame")
            local team=holder:FindFirstChild("TeamFrame",true)
            local list=holder:FindFirstChild("TowerSelection")
            local frame=visible(party) and currentParty and party or visible(team) and team or visible(list) and list
            local header=frame and frame:FindFirstChild("Header")
            closed=activate(header and header:FindFirstChild("Close"))
            task.wait(0.4)
        end
        if not valid(token) then return end
        if not closed and currentParty and type(currentParty.Members)=="table" and #currentParty.Members==1 and tonumber(currentParty.Leader)==player.UserId and matches(currentParty.Dungeon) then
            local _,_,_,_,_,remotes=modules()
            local rc=tower.Party.Remote
            if remotes and rc.Leave then
                pcall(function() remotes.Get(rc.Namespace,rc.Leave):Fire() end)
                task.wait(0.3)
            end
        end
        local hrp=root()
        if not hrp then return end
        local target,radius=portalTarget(tower)
        local delta=hrp.Position-target.Position
        local away=Vector3.new(delta.X,0,delta.Z)
        if away.Magnitude<1 then
            local look=hrp.CFrame.LookVector
            away=Vector3.new(-look.X,0,-look.Z)
        end
        if away.Magnitude<0.01 then away=Vector3.new(1,0,0) end
        away=away.Unit
        local distance=math.clamp((tonumber(radius) or 18)+12,30,75)
        local origin=target.Position
        for _,direction in ipairs({away,Vector3.new(-away.Z,0,away.X),Vector3.new(away.Z,0,-away.X)}) do
            if not valid(token) or carrying()~=false or not leaveTraining() then return end
            local clear=CFrame.new(Vector3.new(origin.X,hrp.Position.Y,origin.Z)+direction*distance)
            if runTo(clear,function() return valid(token) and carrying()==false and leaveTraining() end,3) then break end
        end
        task.wait(0.7)
        if valid(token) then
            status("Recovery: returning to selected dungeon")
            nextAttempt=os.clock()+0.4
        end
    end
    local function step(token)
        nextAttempt=os.clock()+3
        local tower,dungeon,towerUtil,clock,pd,remotes=modules()
        if not (tower and dungeon and towerUtil and clock and pd and remotes and tower.Party and tower.Party.Remote) then status("Waiting for dungeon modules");return end
        if not (tower.Dungeons and tower.Dungeons[selected]) then status("Selected dungeon unavailable");return end
        local rc=tower.Party.Remote
        connectParty(remotes,rc)
        local open=dungeon.GetPortal(clock.Now())
        if not open then status("Waiting for portal");return end
        local minimum=tonumber(tower.Portal.MinimumSpeed) or 0
        if minimum>0 and (leaderboardSpeed() or 0)<minimum then status("Not enough speed");return end
        local team
        if not valid(token) then return end
        if not leaveTraining() then status("Leaving treadmill");return end
        status("Running to "..selected)
        local reached,reason=runTo(portalTarget(tower),function()
            if not valid(token) or carrying()~=false then return false end
            if not leaveTraining() then return false,"treadmill_reentered" end
            return true
        end,2)
        if not valid(token) or carrying()~=false then return end
        if not reached then status("Portal path unavailable: "..tostring(reason));return end
        if not dungeon.GetPortal(clock.Now()) then status("Portal closed");return end
        local uiDeadline=os.clock()+2
        repeat
            if not valid(token) then return end
            local dungeonUI=pg:FindFirstChild("DungeonUi")
            if dungeonUI and dungeonUI:IsA("ScreenGui") and dungeonUI.Enabled then break end
            task.wait(0.1)
        until os.clock()>=uiDeadline
        local label=dungeonName()
        local native=nativeSelect(token)
        if not valid(token) then return end
        if native=="party" then
            if not nativePartyMatches() then recover(token,tower,"Wrong party");return end
        elseif native~="fallback" then
            recover(token,tower,native)
            return
        end
        if native=="fallback" then
            team=eligibleTeam(tower,pd,towerUtil)
            if not team or #team==0 then status("No eligible dungeon units");nextAttempt=os.clock()+10;return end
            if currentParty then
                if tonumber(currentParty.Leader)~=player.UserId or not matches(currentParty.Dungeon) then status("Finish existing party first");return end
            end
            status("Selecting best units")
            if not request(remotes,rc,"SetTeam",team) then recover(token,tower,"Team refused");return end
            if not valid(token) then return end
            task.wait(0.55)
            if not valid(token) then return end
            if not currentParty then
                status("Opening "..label)
                local revision=partyRevision
                local result=request(remotes,rc,"Open",label)
                if not result or type(result.Party)~="table" then recover(token,tower,"Open refused");return end
                if partyRevision==revision or not currentParty then currentParty=result.Party end
            end
        end
        if not valid(token) then return end
        local deadline=os.clock()+10
        local resentTeam=false
        repeat
            if not valid(token) then return end
            if not currentParty then
                if native=="party" and nativePartyMatches() then break end
                recover(token,tower,"Missing party state");return
            end
            if tonumber(currentParty.Leader)~=player.UserId or not matches(currentParty.Dungeon) then status("Party changed");return end
            local members=currentParty.Members
            local ready=type(members)=="table" and #members>0
            if ready then
                for _,member in ipairs(members) do
                    if member.Ready==false then
                        ready=false
                        if not resentTeam and tonumber(member.UserId)==player.UserId then
                            resentTeam=true
                            team=team or eligibleTeam(tower,pd,towerUtil)
                            if team and #team>0 then request(remotes,rc,"SetTeam",team) end
                        end
                    end
                end
            end
            if ready then break end
            if os.clock()>=deadline then recover(token,tower,"Party readiness timeout");return end
            task.wait(0.25)
        until false
        if not valid(token) then return end
        status("Entering "..label)
        if hub.FlushConfig and not hub:FlushConfig() then status("Config save failed; entry remains enabled") end
        if currentParty then
            if not request(remotes,rc,"Start") then recover(token,tower,"Start refused");return end
        else
            local _,h=nativeUI()
            local party=h and h:FindFirstChild("PartyFrame")
            if not nativePartyMatches() or not activate(party and party:FindFirstChild("Start")) then recover(token,tower,"Start button unavailable");return end
        end
        status("Waiting for dungeon teleport")
        local teleportDeadline=os.clock()+35
        while valid(token) and os.clock()<teleportDeadline do task.wait(0.5) end
        if valid(token) then recover(token,tower,"Teleport not confirmed") end
    end
    hub:Section("Dungeon","Dungeon",false)
    hub:Dropdown("Dungeon","Select Dungeon",{"Double Dugeons","Infinity Castle","Valley Of The End"},"Infinity Castle",function(value)
        selected=value
        generation+=1
        nextAttempt=0
    end)
    hub:Toggle("Dungeon","Auto Dungeon",false,function(value)
        enabled=value
        generation+=1
        nextAttempt=0
        if value then
            enabledAt=os.clock()
            if setTreadmillToggle then setTreadmillToggle(false) end
            treadmillRequested=false
            stopRun()
            resetBoost()
            if hub.LoadingFinishedAt then leaveTraining() end
        end
        status(value and "Enabled" or "Disabled")
        if hub.FlushConfig then hub:FlushConfig() end
    end)
    function controller.DungeonEnabled()
        return enabled
    end
    function controller.DungeonBusy()
        return busy
    end
    function controller.DungeonStep()
        if not enabled then return end
        local loadedAt=hub.LoadingFinishedAt
        if not loadedAt then status("Waiting for loading screen");return end
        if not leaveTraining() then status("Leaving treadmill");return end
        if os.clock()<math.max(loadedAt,enabledAt)+3 then status("Waiting 3 seconds before dungeon");return end
        if os.clock()<nextAttempt then return end
        if carrying()~=false then status("Waiting for carrying state to clear");nextAttempt=os.clock()+2;return end
        busy=true
        local ok,err=pcall(step,generation)
        busy=false
        if not ok then report("dungeon",err);nextAttempt=os.clock()+10 end
    end
    local trainingConnection=player:GetAttributeChangedSignal("TrainingOnTreadmill"):Connect(function()
        if enabled and not disposed and hub.LoadingFinishedAt and isTraining() then
            treadmillRequested=false
            stopRun()
            nextAttempt=0
            leaveTraining()
        end
    end)
    local oldStop=controller.Stop
    function controller.Stop()
        trainingConnection:Disconnect()
        enabled=false
        generation+=1
        if partyConnection and partyConnection~=true then pcall(function() partyConnection:Disconnect() end) end
        oldStop()
    end
end
controller.InstallDungeon(Hub)
Hub:Button("Settings", "Unload UI", "UNLOAD", function()
    controller.Stop()
    Hub:Destroy()
end)
local gui = pg:FindFirstChild("AgonyHubUI")
if gui then gui.Destroying:Connect(controller.Stop) end
Hub:InstallConfig()
Hub:ShowTab("Home")
task.spawn(function()
    while not disposed do
        if controller.DungeonEnabled() and not (requested and carrying()==true) then
            running=true
            controller.DungeonStep()
            stopRun()
            running=false
            task.wait(0.2)
        elseif controller.TutorialDue and controller.TutorialDue() and carrying()==false then
            running=true
            local ok,err=pcall(controller.TutorialStep)
            stopRun()
            releasePrompt()
            running=false
            if not ok then report("tutorial_error",err) end
            task.wait(0.1)
        elseif requested or placeRequested then
            running = true
            local revisionBeforeCycle = spawnRevision
            local ok, nextImmediately = pcall(function()
                if not leaveTraining() then publish("Leaving treadmill");return false end
                if placeRequested and carrying()==false and placeCycle() then return false end
                if requested then return cycle() end
                return false
            end)
            if not ok then
                releasePrompt()
                stopRun()
                if requested then publish("Error - see console") end
                report("error", nextImmediately)
            end
            running = false
            if ok and nextImmediately then
                MovementRunService.Heartbeat:Wait()
            else
                local deadline = os.clock() + CONFIG.RetryDelay
                while (requested or placeRequested) and not disposed and os.clock() < deadline do
                    if spawnRevision ~= revisionBeforeCycle then break end
                    MovementRunService.Heartbeat:Wait()
                end
            end
        elseif treadmillRequested then
            running = true
            local ok, err = pcall(treadmillCycle)
            if not ok then
                stopRun()
                if treadmillRequested then publishTreadmill("Error - see console") end
                report("treadmill_error", err)
            end
            running = false
            task.wait(CONFIG.BoostScanInterval)
        else
            task.wait(0.1)
        end
    end
end)
task.spawn(function()
    while not disposed do
        if boostEnabled and not controller.DungeonEnabled() and (isTraining() or treadmillRequested) then
            local ok,err=pcall(scanBoost)
            if not ok then report("boost_error",err) end
        elseif pendingBoost or boostDiagnosticKey~="" then resetBoost() end
        task.wait(CONFIG.BoostScanInterval)
    end
end)
task.spawn(function()
    while not disposed do
        if equipRequested and not controller.DungeonBusy() then
            local ok,result=invoke("Packs","EquipBest",{})
            if equipRequested and not disposed then setStatus(equipStatusLabel,ok and result~=false and "Requested" or "Request failed") end
            task.wait(4)
        else task.wait(.2) end
    end
end)
task.spawn(function()
    local auraRequested=false
    while not disposed do
        if upgradeRequested and not controller.DungeonBusy() then
            local requests={{"Treadmill","Upgrade",{}},{"BaseUpgrade","Purchase",{}},{"LuckMachine","Upgrade","One"}}
            local sent=0
            for _,entry in ipairs(requests) do
                if disposed or not upgradeRequested then break end
                local ok,result=invoke(entry[1],entry[2],entry[3])
                if ok and result~=false then sent+=1 end
                task.wait(.2)
            end
            if upgradeRequested and not disposed and not auraRequested then
                auraRequested=true
                upgradeAura()
            end
            if upgradeRequested and not disposed then setStatus(upgradeStatusLabel,tostring(sent).."/3 requests sent") end
            task.wait(2)
        else auraRequested=false;task.wait(.2) end
    end
end)
print("[AGONY HUB] V51 ready. Config available; Anti AFK defaults to ON.")
