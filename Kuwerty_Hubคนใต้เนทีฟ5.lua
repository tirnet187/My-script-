-- Kuwerty Hub | WindUI Base
-- เปลี่ยนเฉพาะ UI และชื่อ ฟังก์ชันทั้งหมดด้านล่างเหมือนเดิม
local env=getgenv()

-- ลิงก์ไฟล์ main.lua ของ WindUI (ใส่ raw link ของ repo ที่ต้องการแทนได้ที่นี่)
local WINDUI_URL="https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"

local UI: any = (function()
    local prev=env.__KuwertyHubUI
    if prev then pcall(function() prev:Destroy() end);env.__KuwertyHubUI=nil end

    local loader,err=loadstring(game:HttpGet(WINDUI_URL))
    assert(loader,tostring(err))
    local WindUI:any=loader()
    assert(WindUI,"WindUI unavailable")

    -- Root จำลอง: สคริปต์ด้านล่างใช้ UI.Root.Parent / AncestryChanged เพื่อเช็กว่า UI ยังอยู่ไหม
    local host:any=nil
    pcall(function() if typeof(gethui)=="function" then host=gethui() end end)
    host=host or game:GetService("CoreGui")
    local root=Instance.new("Folder")
    root.Name="KuwertyHubRoot"
    root.Parent=host

    local Window:any=WindUI:CreateWindow({
        Title="Kuwerty Hub",
        Author="คนใต้เนทีฟ",
        Folder="KuwertyHub",
        Icon="crown",
        Size=UDim2.fromOffset(580,460),
        Theme="Dark",
        ToggleKey=Enum.KeyCode.LeftAlt,
    })
    assert(Window,"WindUI window unavailable")
    pcall(function() Window:SetToggleKey(Enum.KeyCode.LeftAlt) end)

    local ui:any={Root=root,Visible=true}
    local statusLabels:{any}={}
    local lastStatus:string?=nil
    local icons:any={MAIN="home",Rod="fish",Waypoint="map-pin",Durian="shopping-basket",Escape="siren"}

    ui.Tab=function(_:any,name:string)
        local tab:any=Window:Tab({Title=name,Icon=icons[name] or "folder"})
        local label:any=nil
        pcall(function() label=tab:Paragraph({Title="สถานะ",Desc=lastStatus or "กำลังโหลด..."}) end)
        if label then table.insert(statusLabels,label) end
        local wrapper:any={}
        wrapper.Section=function(_:any,title:string)
            pcall(function() tab:Section({Title=title}) end)
            local sec:any={}
            sec.Toggle=function(_:any,opts:any)
                local state=opts.Default==true
                local cb=opts.Callback
                local ready=false
                local inner:any=nil
                local obj:any={}
                inner=tab:Toggle({
                    Title=opts.Name,
                    Value=state,
                    Callback=function(v:any)
                        if not ready then return end
                        v=v==true
                        if v==state then return end
                        state=v
                        if cb then
                            local ok,e=pcall(cb,v)
                            if not ok then warn("[Kuwerty Hub]",e) end
                        end
                    end,
                })
                ready=true
                -- Set(value, silent): silent=true จะไม่เรียก Callback (เหมือน UI เดิม)
                obj.Set=function(_:any,v:any,silent:boolean?)
                    v=v==true
                    local changed=v~=state
                    state=v
                    if inner then pcall(function() inner:Set(v) end) end
                    if changed and not silent and cb then
                        local ok,e=pcall(cb,v)
                        if not ok then warn("[Kuwerty Hub]",e) end
                    end
                end
                obj.Get=function() return state end
                return obj
            end
            return sec
        end
        return wrapper
    end

    ui.SetStatus=function(_:any,message:any)
        message=tostring(message or "")
        if message==lastStatus then return end
        lastStatus=message
        for _,l in ipairs(statusLabels) do
            pcall(function() l:SetDesc(message) end)
        end
    end

    ui.Toggle=function(self:any,show:boolean?)
        local yes=if show==nil then not self.Visible else show
        if yes==self.Visible then return end
        self.Visible=yes
        pcall(function() if yes then Window:Open() else Window:Close() end end)
    end
    pcall(function() Window:OnOpen(function() ui.Visible=true end) end)
    pcall(function() Window:OnClose(function() ui.Visible=false end) end)

    ui.AddSettingsTab=function(self:any)
        pcall(function()
            local tab:any=Window:Tab({Title="Settings",Icon="settings"})
            pcall(function()
                tab:Keybind({
                    Title="ปุ่มเปิด/ปิด UI",
                    Value="LeftAlt",
                    Callback=function(key:any)
                        pcall(function()
                            Window:SetToggleKey(if typeof(key)=="EnumItem" then key else Enum.KeyCode[key])
                        end)
                    end,
                })
            end)
            tab:Button({Title="ปิด UI (Destroy)",Callback=function() self:Destroy() end})
        end)
    end

    ui.Destroy=function(self:any)
        pcall(function() Window:Destroy() end)
        if root.Parent then pcall(function() root:Destroy() end) end
        if env.__KuwertyHubUI==self then env.__KuwertyHubUI=nil end
    end
    -- ถ้าผู้ใช้ปิดหน้าต่างจาก UI เอง ให้ Root หายไปด้วย เพื่อให้ cleanup ของฟังก์ชันทำงาน
    pcall(function() Window:OnDestroy(function() if root.Parent then root:Destroy() end end) end)

    return ui
end)()

env.__KuwertyHubUI=UI

local Main = UI:Tab("MAIN")

-- Tutorial Autoplay: visible tutorial guidance only.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local section = Main:Section("Tutorial")
local running = false
local epoch = 0
local activeTool: Tool? = nil
local lastStatus = ""
local toggle: any
local function status(message: string)
    if message == lastStatus then return end
    lastStatus = message
    UI:SetStatus(message)
end
local function stopMotion()
    local held = activeTool
    activeTool = nil
    if held then pcall(function() held:Deactivate() end) end
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then hum:MoveTo(root.Position) end
        hum:Move(Vector3.zero)
    end
end
local function halt(message: string)
    running = false
    epoch += 1
    stopMotion()
    if toggle then toggle:Set(false, true) end
    status(message)
end
local function visible(obj: Instance): boolean
    local cur: Instance? = obj
    while cur do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") then return cur.Enabled end
        cur = cur.Parent
    end
    return false
end
local function guidance(): (string, string, string)
    local gui = player:FindFirstChildOfClass("PlayerGui")
    local root = gui and gui:FindFirstChild("NS_TutorialSay")
    local say = root and root:FindFirstChild("Say", true)
    if not say or not visible(say) then return "", "", "" end
    local top = say:FindFirstChild("Top")
    local row = say:FindFirstChild("Row")
    local heading = ""
    local action = ""
    local key = ""
    if top then
        for _,v in ipairs(top:GetChildren()) do
            if v:IsA("TextLabel") and visible(v) then heading = v.Text; break end
        end
    end
    if row then
        for _,v in ipairs(row:GetChildren()) do
            if v:IsA("TextLabel") and visible(v) and v.Text ~= "" then action = v.Text; break end
        end
        local k = row:FindFirstChild("Key")
        if k then
            local label = k:FindFirstChildWhichIsA("TextLabel", true)
            if label and visible(label) then key = label.Text end
        end
    end
    return heading, action, key
end
local function marker(): BasePart?
    local folder = workspace:FindFirstChild("NS_TutorialGuide")
    local spot = folder and folder:FindFirstChild("Spot")
    local part = spot and spot:FindFirstChild("Spot")
    return if part and part:IsA("BasePart") then part else nil
end
local function has(s: string, word: string): boolean
    return string.find(s, word, 1, true) ~= nil
end
-- Shared land vehicle Tween + Noclip (only the player's own driven vehicle).
local vehicleTravelBusy=false
local function drivenVehicle(h:any):any
    local seat=h and h.SeatPart
    local v=seat and seat:FindFirstAncestorOfClass("Model")
    local kind=v and v:GetAttribute("VehicleType")
    if v and v.Parent==workspace:FindFirstChild("Vehicles") and v.PrimaryPart
        and v:GetAttribute("OwnerUserId")==player.UserId and v:GetAttribute("Driver")==player.UserId
        and v:GetAttribute("Impounded")~=true
        and (kind=="Motorbike" or kind=="Bike2T" or kind=="FamilyTrike" or kind=="GiftBike") then
        return v
    end
    return nil
end
local function vehicleFly(target:Vector3,valid:()->boolean,speed:number): (boolean,any)
    if vehicleTravelBusy then return false,"รถกำลังเดินทางในระบบอื่น" end
    local c=player.Character
    local h=c and c:FindFirstChildOfClass("Humanoid")
    local root=c and c:FindFirstChild("HumanoidRootPart")
    local v=drivenVehicle(h)
    if not v or not root or not root:IsA("BasePart") or not h then return false,"ต้องขับรถของตนเองที่รองรับ" end
    local seat=h.SeatPart
    local base=v.PrimaryPart
    local pivot=v:GetPivot()
    local rp=RaycastParams.new()
    rp.FilterType=Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances={v,c}
    rp.RespectCanCollide=true
    local function floor(at:Vector3)
        return workspace:Raycast(at+Vector3.new(0,20,0),Vector3.new(0,-60,0),rp)
    end
    local offset=pivot.Position-root.Position
    local xz=target+Vector3.new(offset.X,0,offset.Z)
    local ground=floor(xz)
    local under=floor(pivot.Position)
    if not ground or not under or ground.Material==Enum.Material.Water or under.Material==Enum.Material.Water or ground.Normal.Y<.65 then return false,"ไม่มีพื้นสำหรับจอดรถ" end
    local clearance=math.clamp(pivot.Position.Y-under.Position.Y,.5,6)
    local dest=Vector3.new(xz.X,ground.Position.Y+clearance,xz.Z)
    local high=math.max(pivot.Position.Y,dest.Y)+12
    local rotation=pivot-pivot.Position
    local saved:{[BasePart]:boolean}={}
    local value=Instance.new("CFrameValue")
    value.Value=pivot
    local tween:Tween?=nil
    local expected=pivot.Position
    local maxDeviation=0
    vehicleTravelBusy=true
    local function ready()
        return valid() and player.Character==c and h.Health>0 and h.SeatPart==seat and drivenVehicle(h)==v
            and not player:GetAttribute("Jailed") and (player:GetAttribute("ArrestState") or "")==""
    end
    local ok,a,b=xpcall(function()
        for _,m in ipairs({v,c}) do
            for _,part in ipairs(m:GetDescendants()) do
                if part:IsA("BasePart") then saved[part]=part.CanCollide;part.CanCollide=false end
            end
        end
        local deadline=os.clock()+120
        for _,point in ipairs({Vector3.new(expected.X,high,expected.Z),Vector3.new(dest.X,high,dest.Z),dest}) do
            if not ready() then return false,"ยกเลิกเดินทางด้วยรถ" end
            local length=(point-expected).Magnitude
            if length>.05 then
                local motion=game:GetService("TweenService"):Create(value,TweenInfo.new(length/math.clamp(speed,1,40),Enum.EasingStyle.Linear),{Value=CFrame.new(point)*rotation})
                tween=motion
                motion:Play()
                repeat
                    game:GetService("RunService").Heartbeat:Wait()
                    if not ready() or os.clock()>deadline then return false,"หยุดเดินทางด้วยรถ" end
                    local deviation=(v:GetPivot().Position-expected).Magnitude
                    maxDeviation=math.max(maxDeviation,deviation)
                    if deviation>9 then return false,"เกมดึงตำแหน่งรถกลับ" end
                    expected=value.Value.Position
                    v:PivotTo(value.Value)
                    base.AssemblyLinearVelocity=Vector3.zero
                    base.AssemblyAngularVelocity=Vector3.zero
                until motion.PlaybackState==Enum.PlaybackState.Completed
                tween=nil
            end
        end
        return true,nil
    end,function(e)return tostring(e)end)
    if tween then tween:Cancel() end
    value:Destroy()
    for part,old in pairs(saved) do if part.Parent then pcall(function()part.CanCollide=old end) end end
    if base and base.Parent then base.AssemblyLinearVelocity=Vector3.zero;base.AssemblyAngularVelocity=Vector3.zero end
    if ok and a==true then
        task.wait(.5)
        local err=(Vector2.new(root.Position.X,root.Position.Z)-Vector2.new(target.X,target.Z)).Magnitude
        vehicleTravelBusy=false
        if not ready() or err>5 then return false,"รถลงจอดไม่ตรงจุดหรือหลุดจากเบาะ" end
        return true,{vehicle=v.Name,distanceError=err,maxDeviation=maxDeviation,speed=math.min(speed,40)}
    end
    vehicleTravelBusy=false
    return false,if ok then b else tostring(a)
end
UI.VehicleTravel={State=function() return {busy=vehicleTravelBusy,available=drivenVehicle(player.Character and player.Character:FindFirstChildOfClass("Humanoid"))~=nil,speed=40} end,
    RunOnce=function(target:Vector3,guard:()->boolean) return vehicleFly(target,guard,40) end}

local function run(id: number)
    local previous = ""
    local attempts = 0
    local actedAt = 0
    local best = math.huge
    local progressAt = os.clock()
    local warpedTarget: BasePart? = nil
    local warpedPosition: Vector3? = nil
    while running and id == epoch and UI.Root.Parent do
        if game.PlaceId ~= 129481103505596 then halt("หยุด: ไม่ใช่แมพนี้"); break end
        local heading, action, key = guidance()
        local signature = heading .. "|" .. action .. "|" .. key
        if previous ~= signature then
            previous = signature
            attempts = 0
            actedAt = 0
            best = math.huge
            progressAt = os.clock()
            warpedTarget = nil
            warpedPosition = nil
        end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local target = marker()
        if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
            status("รอตัวละคร")
        elseif heading == "" or action == "" then
            status("รอบทสอน")
        elseif has(action, "เดิน") and target then
            local d = Vector3.new(hrp.Position.X-target.Position.X, 0, hrp.Position.Z-target.Position.Z).Magnitude
            if d < best - .6 then best = d; progressAt = os.clock() end
            if d > 1.8 then
                if char then
                    local position = target.Position
                    if warpedTarget ~= target or not warpedPosition or (position-warpedPosition).Magnitude > 2 then
                        local params = RaycastParams.new()
                        params.FilterType = Enum.RaycastFilterType.Exclude
                        params.FilterDescendantsInstances = {char, target}
                        local floorHit = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0), params)
                        if not floorHit or floorHit.Material == Enum.Material.Water or not floorHit.Instance.CanCollide then
                            halt("หยุด: ไม่พบพื้นปลอดภัยที่จุดหมาย"); break
                        end
                        hum:MoveTo(hrp.Position)
                        local landing = Vector3.new(position.X, floorHit.Position.Y + hum.HipHeight + hrp.Size.Y/2, position.Z)
                        if hum.SeatPart then
                            local ok,why=vehicleFly(landing,function()return running and id==epoch end,40)
                            if not ok then halt(tostring(why));break end
                        else
                            char:PivotTo(char:GetPivot() + (landing-hrp.Position))
                        end
                        warpedTarget = target
                        warpedPosition = position
                        progressAt = os.clock()
                        status(heading .. " | วาร์ปไปจุดหมาย")
                    elseif os.clock()-progressAt > 12 then
                        halt("หยุด: เกมไม่ยืนยันตำแหน่ง"); break
                    end
                end
            else
                status(heading .. " | ถึงจุดหมาย")
                if os.clock() - progressAt > 12 then halt("หยุด: รอขั้นตอนถัดไป"); break end
            end
        elseif has(action,"กดค้างไว้") and has(key,"คลิก") then
            local tool = char and char:FindFirstChildOfClass("Tool")
            if not tool or not tool.Enabled then
                status("รออุปกรณ์ตกปลา")
            elseif attempts > 0 and os.clock()-actedAt >= 8 then
                halt("หยุด: เกมไม่ยืนยันการเหวี่ยงเบ็ด"); break
            elseif attempts == 0 then
                attempts = 1
                status(heading .. " | เรียกอุปกรณ์โดยตรง")
                activeTool = tool
                tool:Activate()
                local untilTime = os.clock() + .85
                while running and id == epoch and os.clock() < untilTime do task.wait(.05) end
                if activeTool == tool then activeTool = nil; tool:Deactivate() end
                if not running or id ~= epoch then break end
                actedAt = os.clock()
            else
                status(heading .. " | รอเกมยืนยัน")
            end
        elseif has(action,"ปลากิน") and has(key,"คลิก") then
            local tool = char and char:FindFirstChildOfClass("Tool")
            if not tool or not tool.Enabled then
                status("รออุปกรณ์ตกปลา")
            elseif attempts == 0 then
                attempts = 1
                actedAt = os.clock()
                status(heading .. " | ดึงเบ็ด")
                activeTool = tool
                tool:Activate()
                task.wait(.12)
                if activeTool == tool then
                    activeTool = nil
                    tool:Deactivate()
                end
            elseif os.clock() - actedAt > 8 then
                halt("หยุด: เกมไม่ยืนยันการดึงเบ็ด"); break
            else
                status(heading .. " | รอผลการดึงเบ็ด")
            end
        elseif has(action,"รอ") then
            status(heading .. " | " .. action)
        else
            status("รอผู้เล่น: " .. action)
        end
        task.wait(.25)
    end
    if id == epoch then running=false; stopMotion() end
end
toggle = section:Toggle({
    Name="Tutorial Autoplay",
    Default=false,
    Callback=function(on: boolean)
        if not on then halt("Tutorial Autoplay: ปิด"); return end
        if running then return end
        running=true
        epoch+=1
        local id=epoch
        task.spawn(function()
            local ok, err=pcall(run,id)
            if not ok and id==epoch then
                halt("Tutorial: หยุดเนื่องจากข้อผิดพลาด")
                warn("[Kuwerty Hub Tutorial]",err)
            end
        end)
    end,
})
local originalDestroy=UI.Destroy
UI.Destroy=function(self:any)
    running=false
    epoch+=1
    stopMotion()
    originalDestroy(self)
end

-- Normal rod fishing: real cast, server bite, actual minigame.
do
    local sectionRod=UI:Tab("Rod"):Section("Fishing")
    local busy=false
    local enabled=false
    local generation=0
    local rodToggle:any
    local function loadModule(parent:Instance,name:string):any
        local m=parent:FindFirstChild(name)
        assert(m and m:IsA("ModuleScript"),"Missing module: "..name)
        return require(m)
    end
    local function castOnce(alive:()->boolean,progress:any)
        local rs=game:GetService("ReplicatedStorage")
        local rem=rs:FindFirstChild("Remotes")
        local char=player.Character
        local rod=char and char:FindFirstChildOfClass("Tool")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health>0 and (not rod or not rod:GetAttribute("RodLevel")) then
            local bag=player:FindFirstChildOfClass("Backpack")
            if bag then
                for _,tool in ipairs(bag:GetChildren()) do
                    if tool:IsA("Tool") and tool:GetAttribute("RodLevel") then
                        hum:EquipTool(tool)
                        task.wait(.4)
                        if tool.Parent==char then rod=tool end
                        break
                    end
                end
            end
        end
        if not rem or not rod or not rod:GetAttribute("RodLevel") or not root or not root:IsA("BasePart") or not hum or hum.Health<=0 then
            return false,"กรุณาถือเบ็ดตกปลา"
        end
        if rod:GetAttribute("CastState") or rod:GetAttribute("Reeling") or player:GetAttribute("AutoFishOn") then
            return false,"มีการตกปลาอยู่แล้ว"
        end
        local countBefore=tonumber(player:GetAttribute("BucketCount")) or 0
        local bucketCapacity=tonumber(player:GetAttribute("BucketCap")) or 0
        if bucketCapacity<=countBefore then return false,"ถังปลาเต็มหรือไม่พร้อม" end
        local function valid()
            return alive() and rod.Parent==char and player.Character==char and hum.Health>0
        end
        local charge=rem:FindFirstChild("FishCharge")
        local cast=rem:FindFirstChild("CastLine")
        local hook=rem:FindFirstChild("HookFish")
        local result=rem:FindFirstChild("MinigameResult")
        local cancel=rem:FindFirstChild("CancelCast")
        local event=rem:FindFirstChild("FishingEvent")
        if not charge or not charge:IsA("RemoteEvent") or not cast or not cast:IsA("RemoteFunction") or not hook or not hook:IsA("RemoteFunction") or not result or not result:IsA("RemoteFunction") or not cancel or not cancel:IsA("RemoteFunction") or not event or not event:IsA("RemoteEvent") then
            return false,"ไม่พบ Remote ตกปลา"
        end
        local rules=loadModule(rs.Shared,"CastRules")
        local config=loadModule(rs.Shared.Config,"Fishing")
        local mini=loadModule(player.PlayerScripts.Fishing,"Minigame")
        local bar=loadModule(player.PlayerScripts.Ui.CentreBar,"CentreBar")
        local gui=player.PlayerGui:FindFirstChild("FishingUI")
        if not gui or mini.isRunning() then return false,"มินิเกมไม่พร้อม" end
        local block=rules.why(player,char,nil,rules.nearHole(root.Position))
        if block then return false,tostring(block) end
        local id:any=nil
        local charging=false
        local completed=false
        local ownMini=false
        local driver:RBXScriptConnection?=nil
        local events:any={}
        local conn=event.OnClientEvent:Connect(function(kind,data)
            if type(data)=="table" then table.insert(events,{kind=kind,data=data}) end
        end)
        local ok,success,detail=xpcall(function()
            local cam=workspace.CurrentCamera
            local look=cam and cam.CFrame.LookVector or root.CFrame.LookVector
            local flat=Vector3.new(look.X,0,look.Z)
            if flat.Magnitude<.001 then return false,"ทิศทางไม่พร้อม" end
            local rods=loadModule(rs.Shared.Config,"Rods")
            local level=tonumber(rod:GetAttribute("RodLevel")) or 1
            local rodConfig=rods.Levels[level]
            if not rodConfig or not rodConfig.cast then return false,"ไม่พบระยะเบ็ด" end
            local minRange,maxRange=rodConfig.cast.min,rodConfig.cast.max
            local ray=RaycastParams.new()
            ray.FilterType=Enum.RaycastFilterType.Exclude
            ray.FilterDescendantsInstances={char}
            ray.IgnoreWater=false
            ray.RespectCanCollide=true
            local function waterAt(d:Vector3,dist:number)
                local pos=root.Position+d*dist
                local hit=workspace:Raycast(pos+Vector3.new(0,10,0),Vector3.new(0,-40,0),ray)
                return hit and hit.Material==Enum.Material.Water and hit.Position or nil
            end
            local direction:Vector3?=nil
            local power=0
            local best=-math.huge
            local nearby=false
            for i=0,31 do
                local a=i*math.pi/16
                local d=rules.aimFor(player,char,Vector3.new(math.cos(a),0,math.sin(a)))
                for _,dist in ipairs({4,6,8,10,12}) do if waterAt(d,dist) then nearby=true;break end end
                for fraction=.25,1,.125 do
                    local dist=minRange+(maxRange-minRange)*fraction
                    if dist<=30 and waterAt(d,dist) and waterAt(d,math.max(1,dist-1)) and waterAt(d,dist+1) then
                        local score=flat.Unit:Dot(d)*2-dist*.035
                        if score>best then best=score;direction=d;power=fraction end
                    end
                end
            end
            if not nearby or not direction then return false,"ไม่พบน้ำใกล้ตัวในระยะเบ็ด" end
            progress("Charging")
            charging=true
            charge:FireServer(true)
            local began=os.clock()
            local duration=tonumber(config.CHARGE_TIME) or 1.2
            while valid() and os.clock()-began<duration*power do task.wait(.02) end
            if not valid() then return false,"หยุดชาร์จ" end
            local reply=cast:InvokeServer(math.clamp((os.clock()-began)/duration,0,1),direction)
            if type(reply)~="table" or not reply.ok or not reply.args or not reply.args.castId then
                return false,type(reply)=="table" and tostring(reply.key) or "Cast failed"
            end
            charging=false
            id=reply.args.castId
            progress("Waiting for bite")
            local bite=false
            local index=1
            local deadline=os.clock()+65
            while valid() and os.clock()<deadline and not bite do
                while index<=#events do
                    local e=events[index];index+=1
                    if e.data.castId==id then
                        if e.kind=="Bite" then bite=true;break end
                        if e.kind=="Lost" or e.kind=="Ended" then return false,tostring(e.data.key or e.kind) end
                    end
                end
                if not bite then task.wait(.03) end
            end
            if not bite or not valid() then return false,"No bite" end
            progress("Hook")
            local h=hook:InvokeServer(id)
            if type(h)~="table" or not h.ok or not h.args or not h.args.params then
                return false,type(h)=="table" and tostring(h.key) or "Hook failed"
            end
            progress("Reeling")
            ownMini=true
            -- Feedback tracking: steer the actual reel using visible game state.
            local lastZone:number?=nil
            local lastFish:number?=nil
            local zoneVelocity=0
            local fishVelocity=0
            local hold=true
            local lastToggle=0
            local started=os.clock()
            local trackedTime=0
            local insideTime=0
            local errorSum=0
            local switches=0
            driver=game:GetService("RunService").Heartbeat:Connect(function(dt)
                if not valid() or os.clock()-started>55 then mini.abort();return end
                if not mini.isRunning() then return end
                local parts=bar.parts()
                if not parts or not parts.zone or not parts.fish then mini.hold(true);return end
                local w=tonumber(parts.width) or 0
                if w<=0 then return end
                local zoneWidth=parts.zone.Size.X.Scale
                if zoneWidth<=0 then return end
                local z=parts.zone.Position.X.Scale+zoneWidth/2
                local fish=math.clamp(parts.fish.Position.X.Scale+(parts.fish.Position.X.Offset+parts.fish.Size.X.Offset/2)/w,0,1)
                local step=math.clamp(dt,.008,.1)
                local alpha=1-math.exp(-step/.065)
                if lastZone then
                    zoneVelocity+=alpha*(math.clamp((z-lastZone)/step,-1,1)-zoneVelocity)
                end
                if lastFish then
                    fishVelocity+=alpha*(math.clamp((fish-lastFish)/step,-2,2)-fishVelocity)
                end
                lastZone=z;lastFish=fish
                local error=fish-z
                trackedTime+=step
                errorSum+=math.abs(error)*step
                if math.abs(error)<=zoneWidth/2 then insideTime+=step end
                local predicted=math.clamp(fish+fishVelocity*.12,zoneWidth/2,1-zoneWidth/2)
                local desired=math.clamp((predicted-z)*6+fishVelocity*.35,-.5,.5)
                local control=desired-zoneVelocity
                local want=if control>.025 then true elseif control<-.025 then false else hold
                if want~=hold and os.clock()-lastToggle>=.04 then
                    hold=want;lastToggle=os.clock();switches+=1
                end
                mini.hold(hold)
            end)
            local won,toggles,steps=mini.run(h.args.params,gui,function(v)
                if rod.Parent then rod:SetAttribute("ReelHold",v) end
            end)
            print("[MXH Reel]", "won",won,"tracked",trackedTime,"insidePct",math.floor(100*insideTime/math.max(trackedTime,.001)+.5),"meanError",errorSum/math.max(trackedTime,.001),"switches",switches,"steps",steps)
            ownMini=false
            if driver then driver:Disconnect();driver=nil end
            if rod.Parent then rod:SetAttribute("ReelHold",nil) end
            if not valid() then return false,"Stopped" end
            progress("Submitting actual result")
            local response=result:InvokeServer(id,won,toggles or {},steps or 0)
            completed=true
            if type(response)~="table" or not response.ok then return false,type(response)=="table" and tostring(response.key) or "Result rejected" end
            local untilTime=os.clock()+3
            repeat
                for _,e in ipairs(events) do
                    if e.kind=="Caught" and e.data.fish then
                        progress("Putting fish in bucket")
                        local untilHeld=os.clock()+3
                        local held=char:FindFirstChild("HeldFish")
                        while valid() and not held and os.clock()<untilHeld do
                            task.wait(.1);held=char:FindFirstChild("HeldFish")
                        end
                        if not held or held:GetAttribute("BucketOk")~=true then return false,"ปลาที่จับได้ไม่สามารถใส่ถังได้" end
                        local count=tonumber(player:GetAttribute("BucketCount")) or 0
                        local cap=tonumber(player:GetAttribute("BucketCap")) or 0
                        local bucket=rem:FindFirstChild("FishBucket")
                        if cap<=count or not bucket or not bucket:IsA("RemoteFunction") then return false,"ถังเต็มหรือไม่พร้อม" end
                        local put=bucket:InvokeServer("Put")
                        if type(put)~="table" or not put.ok then return false,type(put)=="table" and tostring(put.key) or "Put rejected" end
                        local untilPut=os.clock()+3
                        repeat
                            if (tonumber(player:GetAttribute("BucketCount")) or 0)>count then return true,e.data.fish end
                            task.wait(.1)
                        until os.clock()>=untilPut
                        return false,"ยังไม่ยืนยันจำนวนปลาในถัง"
                    end
                end
                task.wait(.05)
            until os.clock()>=untilTime
            return false,"No Caught event"
        end,function(e) return debug.traceback(tostring(e),2) end)
        conn:Disconnect()
        if driver then driver:Disconnect() end
        if ownMini then pcall(mini.abort) end
        if rod.Parent then pcall(function() rod:SetAttribute("ReelHold",nil) end) end
        if charging then pcall(function() charge:FireServer(false) end) end
        if id and not completed then pcall(function() cancel:InvokeServer() end) end
        if not ok then return false,tostring(success) end
        return success,detail
    end
    local function runOnce(alive:()->boolean,progress:any)
        if busy then return false,"Busy" end
        busy=true
        local ok,success,detail=pcall(castOnce,alive,progress or function() end)
        busy=false
        if not ok then return false,tostring(success) end
        return success,detail
    end
    -- One controller: normal fishing, full bucket sale, and return.
    local function sellTrip(alive:()->boolean,progress:any)
        local c=player.Character
        local root=c and c:FindFirstChild("HumanoidRootPart")
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local rem=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local bucket=rem and rem:FindFirstChild("FishBucket")
        if not c or not root or not root:IsA("BasePart") or not h or h.Health<=0 or (h.SeatPart and not drivenVehicle(h)) or not bucket or not bucket:IsA("RemoteFunction") then
            return false,"ตัวละครหรือระบบขายไม่พร้อม"
        end
        if c:FindFirstChild("HeldFish") then return false,"ยังถือปลาอยู่" end
        local count=tonumber(player:GetAttribute("BucketCount")) or 0
        if count<=0 then return false,"ไม่มีปลาให้ขาย" end
        local origin=root.CFrame
        local auto=h.AutoRotate
        local saved:any={}
        local function valid()
            return alive() and player.Character==c and root.Parent==c and h.Health>0 and (not h.SeatPart or drivenVehicle(h)~=nil)
        end
        local function restore()
            for part,old in pairs(saved) do
                if part.Parent then pcall(function() part.CanCollide=old end) end
            end
            table.clear(saved)
            if h.Parent then h.AutoRotate=auto end
            if root.Parent then root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero end
        end
        local npc:any=nil
        local closest=math.huge
        local folder=workspace:FindFirstChild("RoleNPCs")
        if folder then
            for _,v in ipairs(folder:GetChildren()) do
                if v:IsA("Model") and v:GetAttribute("Role")=="fish_buyer" and v:GetAttribute("NS_Asleep")~=true then
                    local prompt=v:FindFirstChildWhichIsA("ProximityPrompt",true)
                    local d=(v:GetPivot().Position-root.Position).Magnitude
                    if prompt and prompt.Enabled and d<closest then npc=v;closest=d end
                end
            end
        end
        if not npc then return false,"ไม่มีร้านรับซื้อปลาเปิดอยู่" end
        local function landing()
            local center=npc:GetPivot().Position
            local ray=RaycastParams.new()
            ray.FilterType=Enum.RaycastFilterType.Exclude
            ray.FilterDescendantsInstances={c,npc}
            ray.IgnoreWater=true;ray.RespectCanCollide=true
            local best:Vector3?=nil
            local score=math.huge
            for i=0,15 do
                local a=i*math.pi/8
                local at=center+Vector3.new(math.cos(a)*5,0,math.sin(a)*5)
                local hit=workspace:Raycast(at+Vector3.new(0,10,0),Vector3.new(0,-25,0),ray)
                if hit and hit.Normal.Y>.85 and math.abs(hit.Position.Y-center.Y)<4 then
                    local v=hit.Position+Vector3.new(0,h.HipHeight+root.Size.Y/2,0)
                    local d=(v-root.Position).Magnitude
                    if d<score then best=v;score=d end
                end
            end
            return best
        end
        local function fly(target:Vector3)
            if h.SeatPart then return vehicleFly(target,valid,40) end
            local expected=root.Position
            local start=expected
            local high=math.max(start.Y,target.Y)+12
            local rot=root.CFrame-root.Position
            for _,v in ipairs(c:GetDescendants()) do
                if v:IsA("BasePart") then saved[v]=v.CanCollide;v.CanCollide=false end
            end
            h.AutoRotate=false
            for _,point in ipairs({Vector3.new(start.X,high,start.Z),Vector3.new(target.X,high,target.Z),target}) do
                while (point-expected).Magnitude>.12 do
                    if not valid() then return false,"หยุดการบิน" end
                    local dt=game:GetService("RunService").Heartbeat:Wait()
                    if (root.Position-expected).Magnitude>9 then return false,"เกมดึงตำแหน่งกลับ" end
                    local delta=point-expected
                    expected+=delta.Unit*math.min(delta.Magnitude,50*math.min(dt,.1))
                    root.AssemblyLinearVelocity=Vector3.zero
                    root.AssemblyAngularVelocity=Vector3.zero
                    root.CFrame=CFrame.new(expected)*rot
                end
            end
            return true,nil
        end
        local ok,success,detail=xpcall(function()
            local travelled=closest>8
            if travelled then
                local target=landing()
                if not target then return false,"ไม่พบพื้นที่ลงจอด" end
                progress("บินไปร้าน "..npc.Name)
                local went,why=fly(target)
                restore()
                if not went then return false,why end
            end
            if not valid() then return false,"หยุดก่อนขาย" end
            local shopDistance=(root.Position-npc:GetPivot().Position).Magnitude
            if shopDistance>9 then return false,"อยู่นอกระยะร้าน" end
            local prompt=npc:FindFirstChildWhichIsA("ProximityPrompt",true)
            if not prompt or not prompt.Enabled or npc:GetAttribute("NS_Asleep")==true then return false,"ร้านปิด" end
            progress("ขายปลา")
            local money=tonumber(player:GetAttribute("Money")) or 0
            local response=bucket:InvokeServer("Sell")
            if type(response)~="table" or not response.ok then
                return false,type(response)=="table" and tostring(response.key) or "ขายไม่สำเร็จ"
            end
            local deadline=os.clock()+3
            repeat
                if (tonumber(player:GetAttribute("BucketCount")) or 0)<count and (tonumber(player:GetAttribute("Money")) or 0)>money then break end
                if not valid() then return false,"หยุดหลังขาย" end
                task.wait(.1)
            until os.clock()>=deadline
            local after=tonumber(player:GetAttribute("BucketCount")) or 0
            local newMoney=tonumber(player:GetAttribute("Money")) or 0
            if after>=count or newMoney<=money then return false,"ไม่พบการยืนยันยอดขาย" end
            if not valid() then return false,"หยุดหลังขาย" end
            if travelled then
                progress("บินกลับจุดตกปลา")
                local back,why=fly(origin.Position)
                restore()
                if not back then return false,why end
            end
            if (root.Position-origin.Position).Magnitude>3 then return false,"กลับไม่ถึงจุดเดิม" end
            return true,{shop=npc.Name,sold=count-after,earned=newMoney-money,before=count,after=after,returnError=(root.Position-origin.Position).Magnitude}
        end,function(e) return debug.traceback(tostring(e),2) end)
        restore()
        if not ok then return false,tostring(success) end
        return success,detail
    end
    local stage="Idle"
    local lastResult:any=nil
    local lastSale:any=nil
    local saleCount=0
    local testThreshold:number?=nil
    local uiAlive=true
    UI.Root.AncestryChanged:Connect(function(_,parent)
        if parent==nil then uiAlive=false;enabled=false;generation+=1 end
    end)
    local destroyUI=UI.Destroy
    UI.Destroy=function(self:any)
        uiAlive=false;enabled=false;generation+=1
        destroyUI(self)
    end
    local function setEnabled(on:boolean)
        if enabled==on then return end
        generation+=1
        enabled=on
        stage=on and "Queued" or "Idle"
    end
    rodToggle=sectionRod:Toggle({
        Name="Auto Fishing & Sell (ไม่ใช้ตั๋ว)",
        Default=false,
        Callback=setEnabled,
    })
    UI.NormalFishing={
        RunOnce=runOnce,
        SetEnabled=setEnabled,
        Toggle=rodToggle,
        State=function() return {enabled=enabled,busy=busy,stage=stage,lastResult=lastResult,lastSale=lastSale,saleCount=saleCount,testThreshold=testThreshold} end,
        SetTestThreshold=function(n:number?) if not enabled and not busy then testThreshold=n;return true end return false end,
    }
    -- Persistent worker, initialized from the same context as the hub.
    task.spawn(function()
        while uiAlive do
            if enabled and not busy then
                local token=generation
                local function alive() return uiAlive and enabled and token==generation end
                local function progress(s:string)
                    stage=s
                    print("[MXH Rod]",s)
                end
                local cap=tonumber(player:GetAttribute("BucketCap")) or 0
                local count=tonumber(player:GetAttribute("BucketCount")) or 0
                local limit=if testThreshold then math.clamp(testThreshold,1,math.max(1,cap)) else cap
                local ok,detail
                if cap>0 and count>=limit then
                    busy=true
                    local callOK,a,b=pcall(sellTrip,alive,progress)
                    busy=false
                    ok=callOK and a==true
                    detail=if callOK then b else tostring(a)
                    lastSale={ok=ok,detail=detail,count=player:GetAttribute("BucketCount")}
                    if ok then saleCount+=1 end
                elseif cap<=0 then
                    ok=false;detail="ไม่พบความจุถังปลา"
                else
                    ok,detail=runOnce(alive,progress)
                end
                lastResult={ok=ok,detail=detail,count=player:GetAttribute("BucketCount")}
                print("[MXH Rod]",ok,detail)
                if token==generation then
                    if not ok and detail~="No bite" then
                        enabled=false
                        stage=tostring(detail)
                        pcall(function() rodToggle:Set(false,true) end)
                    else
                        stage="Cooldown"
                        task.wait(1)
                    end
                end
            else
                task.wait(.1)
            end
        end
    end)
end

-- Waypoint travel uses the same Fly + Noclip movement as fish sale.
do
    local nav=UI:Tab("Waypoint"):Section("Travel")
    local flightSpeed=50
    local alive=true
    local enabled=false
    local busy=false
    local generation=0
    local stage="Idle"
    local remaining:number?=nil
    local lastResult:any=nil
    local navToggle:any
    local function stop()
        local c=player.Character
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if h and r and r:IsA("BasePart") then h:MoveTo(r.Position);h:Move(Vector3.zero) end
    end
    local function update(s:string)
        stage=s
        print("[MXH Waypoint]",s)
        pcall(function() UI:SetStatus(s) end)
    end
    local function setEnabled(on:boolean)
        if enabled==on then return end
        generation+=1
        enabled=on
        if not on then stop();stage="Idle" else stage="Queued" end
    end
    local function travel(token:number)
        local c=player.Character
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if not h or not r or not r:IsA("BasePart") then return false,"ตัวละครไม่พร้อม" end
        local function valid()
            return alive and enabled and generation==token and player.Character==c and h.Health>0 and (not h.SeatPart or drivenVehicle(h)~=nil) and not player:GetAttribute("Jailed") and not running
        end
        local function conflict()
            local rod=UI.NormalFishing.State()
            return rod.enabled or rod.busy or running or player:GetAttribute("AutoFishOn")==true
        end
        local function pin():Vector2?
            local value=player:GetAttribute("Waypoint")
            return if typeof(value)=="Vector2" then value else nil
        end
        local function distance(v:Vector2)
            return (Vector2.new(r.Position.X,r.Position.Z)-v).Magnitude
        end
        local ray=RaycastParams.new()
        ray.FilterType=Enum.RaycastFilterType.Exclude
        ray.FilterDescendantsInstances={c}
        ray.IgnoreWater=false
        ray.RespectCanCollide=true
        local function ground(v:Vector2):Vector3?
            local hit=workspace:Raycast(Vector3.new(v.X,math.max(r.Position.Y+80,120),v.Y),Vector3.new(0,-250,0),ray)
            if hit and hit.Material~=Enum.Material.Water and hit.Normal.Y>.55 then return hit.Position end
            return nil
        end
        if not valid() or conflict() then
            return false,("Waypoint blocked: alive=%s enabled=%s token=%s char=%s HP=%s seat=%s owned=%s jail=%s tutorial=%s rod=%s autoFish=%s"):format(tostring(alive),tostring(enabled),tostring(generation==token),tostring(player.Character==c),tostring(h.Health),tostring(h.SeatPart~=nil),tostring(drivenVehicle(h)~=nil),tostring(player:GetAttribute("Jailed")),tostring(running),tostring(UI.NormalFishing.State().enabled or UI.NormalFishing.State().busy),tostring(player:GetAttribute("AutoFishOn")))
        end
        local target=pin()
        if not target then return false,"ยังไม่ได้ปักหมุด" end
        local function pinStillValid():boolean
            local now=pin()
            return now==target or (now==nil and distance(target)<=12)
        end
        remaining=distance(target)
        if remaining<=5 then return true,{distance=remaining,x=target.X,z=target.Y,alreadyThere=true} end
        local dest=ground(target)
        if not dest then return false,"หมุดไม่มีพื้นลงจอดหรือยังไม่โหลด" end
        local landing=dest+Vector3.new(0,h.HipHeight+r.Size.Y/2,0)
        if h.SeatPart then
            update("กำลัง Tween รถไปหมุด")
            local ok,why=vehicleFly(landing,function() return valid() and not conflict() and pinStillValid() end,40)
            remaining=distance(target)
            if not ok then return false,why end
            return remaining<=5,{distance=remaining,vehicle=why}
        end
        local start=r.Position
        local high=math.max(start.Y,landing.Y)+12
        local rot=r.CFrame-r.Position
        local saved:{[BasePart]:boolean}={}
        local auto=h.AutoRotate
        local maxDeviation=0
        local began=os.clock()
        local expected=start
        local function restore()
            for part,oldValue in pairs(saved) do
                if part.Parent then pcall(function() part.CanCollide=oldValue end) end
            end
            table.clear(saved)
            if h.Parent then h.AutoRotate=auto end
            if r.Parent then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end
        end
        local ok,success,detail=xpcall(function()
            update("กำลังบินไปหมุด")
            h.AutoRotate=false
            for _,v in ipairs(c:GetDescendants()) do
                if v:IsA("BasePart") then saved[v]=v.CanCollide;v.CanCollide=false end
            end
            for _,point in ipairs({Vector3.new(start.X,high,start.Z),Vector3.new(landing.X,high,landing.Z),landing}) do
                while (point-expected).Magnitude>.12 do
                    if not valid() or conflict() then return false,"ยกเลิกหรือระบบอื่นกำลังทำงาน" end
                    if not pinStillValid() then return false,"หมุดถูกเปลี่ยนหรือลบ" end
                    if os.clock()-began>180 then return false,"หมดเวลาเดินทาง" end
                    local dt=game:GetService("RunService").Heartbeat:Wait()
                    if not valid() or conflict() or not pinStillValid() then return false,"ยกเลิกการบิน" end
                    local deviation=(r.Position-expected).Magnitude
                    maxDeviation=math.max(maxDeviation,deviation)
                    if deviation>9 then return false,"เกมดึงตำแหน่งกลับ" end
                    local delta=point-expected
                    expected+=delta.Unit*math.min(delta.Magnitude,flightSpeed*math.min(dt,.1))
                    r.AssemblyLinearVelocity=Vector3.zero
                    r.AssemblyAngularVelocity=Vector3.zero
                    r.CFrame=CFrame.new(expected)*rot
                    remaining=distance(target)
                end
            end
            return true,nil
        end,function(e) return debug.traceback(tostring(e),2) end)
        restore()
        if not ok then return false,tostring(success) end
        if not success then return false,detail end
        task.wait(.5)
        if not valid() then return false,"ยกเลิก" end
        remaining=distance(target)
        if remaining>5 or math.abs(r.Position.Y-landing.Y)>5 then return false,"ยังไม่ถึงจุดลงจอด" end
        return true,{distance=remaining,x=target.X,z=target.Y,maxDeviation=maxDeviation,seconds=os.clock()-began,speed=flightSpeed}
    end
    navToggle=nav:Toggle({Name="บินไปยังหมุดอัตโนมัติ",Default=false,Callback=setEnabled})
    UI.WaypointTravel={
        Toggle=navToggle,
        State=function() return {enabled=enabled,busy=busy,stage=stage,remaining=remaining,lastResult=lastResult} end,
    }
    UI.Root.AncestryChanged:Connect(function(_,parent)
        if parent==nil then alive=false;enabled=false;generation+=1;if busy then stop() end end
    end)
    local priorDestroy=UI.Destroy
    UI.Destroy=function(self:any)
        alive=false;enabled=false;generation+=1;if busy then stop() end
        priorDestroy(self)
    end
    task.spawn(function()
        while alive do
            if enabled and not busy then
                busy=true
                local token=generation
                local ok,a,b=pcall(travel,token)
                if token==generation then
                    stop()
                    enabled=false
                    lastResult={ok=ok and a==true,detail=if ok then b else tostring(a)}
                    update(if ok and a==true then "ถึงหมุดแล้ว" else tostring(lastResult.detail))
                    pcall(function() navToggle:Set(false,true) end)
                end
                busy=false
            end
            task.wait(.1)
        end
    end)
end

-- ===== Shared helpers: choosing a tree and selling at the buyer (used by Durian and Rubber) =====
local kuwertyStreamSkip:{[string]:number}={}
local function kuwertyStream(pos:Vector3,timeout:number)
    local done=false
    task.spawn(function()
        pcall(function() player:RequestStreamAroundAsync(pos,3) end)
        done=true
    end)
    local t=os.clock()+timeout
    while not done and os.clock()<t do task.wait(.1) end
end

-- Nearest tree of a type that is safe to cut. Far trees are not loaded by the game's streaming,
-- so the ground check would fail for them: ask the game to load the nearest few, then check again.
local function kuwertyChoose(treeType:string,skip:{[string]:number}?,clearAt:(Vector3)->boolean,threats:(Vector3)->(number,number)):any
    local c=player.Character
    local r=c and c:FindFirstChild("HumanoidRootPart")
    local h=c and c:FindFirstChildOfClass("Humanoid")
    local folder=workspace:FindFirstChild("OrchardFruit")
    if not c or not r or not r:IsA("BasePart") or not h or not folder then return nil end
    local excluded={c,folder}
    local map=workspace:FindFirstChild("Map")
    local vegetation=map and map:FindFirstChild("Vegetation")
    if vegetation then table.insert(excluded,vegetation) end
    for _,name in ipairs({"PoliceNPCs","MarinePoliceNPCs","OrchardOwners"}) do local f=workspace:FindFirstChild(name);if f then table.insert(excluded,f) end end
    local ray=RaycastParams.new()
    ray.FilterType=Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances=excluded
    ray.IgnoreWater=false
    ray.RespectCanCollide=true
    local function evaluate(v:Instance,tip:Vector3):(any,boolean)
        local delta=Vector3.new(r.Position.X-tip.X,0,r.Position.Z-tip.Z)
        local offset=if delta.Magnitude>.1 then delta.Unit*3 else Vector3.new(3,0,0)
        local xz=tip+offset
        local hit=workspace:Raycast(Vector3.new(xz.X,tip.Y+8,xz.Z),Vector3.new(0,-70,0),ray)
        if not hit then return nil,true end
        if hit.Material~=Enum.Material.Water and hit.Normal.Y>.7 then
            local land=hit.Position+Vector3.new(0,h.HipHeight+r.Size.Y/2,0)
            if (land+Vector3.new(0,1.5,0)-tip).Magnitude<=15.5 and clearAt(land) then
                local pd,od=threats(land)
                return {fruit=v,tree=v,tip=tip,land=land,police=pd,owner=od,distance=(r.Position-land).Magnitude},false
            end
        end
        return nil,false
    end
    local best:any=nil
    local score=math.huge
    local unloaded:{any}={}
    for _,v in ipairs(folder:GetChildren()) do
        local tip=v:GetAttribute("Tip")
        if v:IsA("Model") and v:GetAttribute("TreeType")==treeType and typeof(tip)=="Vector3" and not v:GetAttribute("SackTc")
            and (not skip or (skip[v.Name] or 0)<os.clock()) and (kuwertyStreamSkip[v.Name] or 0)<os.clock() and clearAt(tip) then
            local cand,notLoaded=evaluate(v,tip)
            if cand then
                if cand.distance<score then best=cand;score=cand.distance end
            elseif notLoaded then
                table.insert(unloaded,{v=v,tip=tip,d=(r.Position-tip).Magnitude})
            end
        end
    end
    if not best and #unloaded>0 then
        table.sort(unloaded,function(a:any,b:any) return a.d<b.d end)
        for i=1,math.min(3,#unloaded) do
            local u=unloaded[i]
            kuwertyStream(u.tip,4)
            local cand=evaluate(u.v,u.tip)
            if cand then
                if cand.distance<score then best=cand;score=cand.distance end
            else
                kuwertyStreamSkip[u.v.Name]=os.clock()+60
            end
        end
    end
    return best
end

local function kuwertyBuyerPrompt():ProximityPrompt?
    local map=workspace:FindFirstChild("Map")
    local island=map and map:FindFirstChild("Island")
    local islet=island and island:FindFirstChild("BuyerIslet")
    local buyer=islet and islet:FindFirstChild("Buyer_RubberDurian")
    return buyer and buyer:FindFirstChildWhichIsA("ProximityPrompt",true)
end
local function kuwertyPromptPos(p:ProximityPrompt?):Vector3?
    local parent=p and p.Parent
    if parent and parent:IsA("Attachment") then return parent.WorldPosition end
    if parent and parent:IsA("BasePart") then return parent.Position end
    return nil
end

-- the game's own "ขายของสวน" window: find it, list its buttons, press them like a player would
local function kuwertyButtonText(b:GuiButton):string
    local txt=if b:IsA("TextButton") then b.Text else ""
    for _,t in ipairs(b:GetDescendants()) do
        if t:IsA("TextLabel") and t.Text~="" then txt..=" "..t.Text end
    end
    return txt
end
local function kuwertySellWindow():Instance?
    local pg=player:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    for _,d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text:find("ขายของสวน",1,true) then
            local shown=true
            local o:Instance?=d
            while o and o~=pg do
                if o:IsA("GuiObject") and not o.Visible then shown=false;break end
                if o:IsA("ScreenGui") and not o.Enabled then shown=false;break end
                o=o.Parent
            end
            if shown then
                local root:Instance?=d.Parent
                while root and root~=pg do
                    for _,x in ipairs(root:GetDescendants()) do
                        if x:IsA("GuiButton") then return root end
                    end
                    root=root.Parent
                end
            end
        end
    end
    return nil
end
local function kuwertyPress(btn:GuiButton):boolean
    for _,sig in ipairs({"Activated","MouseButton1Click"}) do
        local okc,conns=false,nil
        if typeof(getconnections)=="function" then okc,conns=pcall(getconnections,(btn :: any)[sig]) end
        if okc and type(conns)=="table" and #conns>0 then
            for _,cn in ipairs(conns) do pcall(function() cn:Fire() end) end
            return true
        end
    end
    if typeof(firesignal)=="function" then
        local ok=pcall(firesignal,btn.MouseButton1Click)
        if ok then return true end
    end
    return false
end
local function kuwertyUiButtons(win:Instance,verbose:boolean):({GuiButton},{GuiButton})
    local put:{GuiButton},sell:{GuiButton}={},{}
    for _,x in ipairs(win:GetDescendants()) do
        if x:IsA("GuiButton") then
            local txt=kuwertyButtonText(x)
            if verbose then print("[Kuwerty Sell] UI button:",x:GetFullName(),"|",txt) end
            local low=txt:lower()
            if txt:find("ใส่",1,true) or low:find("basket",1,true) then
                table.insert(put,x)
            elseif txt:find("ขาย",1,true) or low:find("sell",1,true) or txt:find("ยืนยัน",1,true) or txt:find("ตกลง",1,true) then
                table.insert(sell,x)
            end
        end
    end
    return put,sell
end
local function kuwertyUiClose()
    local win=kuwertySellWindow()
    if not win then return end
    for _,x in ipairs(win:GetDescendants()) do
        if x:IsA("GuiButton") then
            local txt=(kuwertyButtonText(x):gsub("%s",""))
            if x.Name:lower():find("close",1,true) or txt:find("ปิด",1,true) or txt=="X" or txt=="x" or txt:find("✕",1,true) then
                if kuwertyPress(x) then return end
            end
        end
    end
end

-- Selling, rewritten from the Beta flow. Goes to the buyer, then tries (best known way first):
--   ui     = press the shop prompt and use the game's own sell window
--   quote  = QuoteFruit, then SellFruit with the item ids
--   basket = Beta way: press prompt, PutInBasket, SellFruit with no arguments
-- A sale only counts when money went up (or, for Durian, the held fruit is gone). Everything is logged to F9.
local KUWERTY_SHOP_LAND=Vector3.new(-756.923,9.198,1270.371)
local kuwertyLastSellMode:string?=nil
local function kuwertySell(ctx:any):(boolean,any)
    local c,r,valid,waitValid,fly,invoke,accepted,reason,status=ctx.c,ctx.r,ctx.valid,ctx.waitValid,ctx.fly,ctx.invoke,ctx.accepted,ctx.reason,ctx.status
    local function log(...:any) print("[Kuwerty Sell]",...) end
    local function logJson(tag:string,v:any)
        pcall(function() warn("[Kuwerty Sell]",tag,game:GetService("HttpService"):JSONEncode(v)) end)
    end
    local function moneyNow():number return tonumber(player:GetAttribute("Money")) or 0 end

    -- 1) get to the shop (it only exists on the client once that area is loaded)
    local shop=kuwertyPromptPos(kuwertyBuyerPrompt())
    if not shop or (r.Position-shop).Magnitude>10 then
        status("บินไปร้านรับซื้อ")
        kuwertyStream(KUWERTY_SHOP_LAND,3)
        local ok,why=fly(KUWERTY_SHOP_LAND)
        if not ok then return false,why end
        local t=os.clock()+6
        repeat
            shop=kuwertyPromptPos(kuwertyBuyerPrompt())
            if shop then break end
            task.wait(.25)
        until os.clock()>t or not valid()
    end
    if not shop or (r.Position-shop).Magnitude>10 then return false,"ไม่พบจุดขายจริงในระยะ" end
    local function ready():boolean
        local p=kuwertyPromptPos(kuwertyBuyerPrompt())
        return valid() and p~=nil and (r.Position-p).Magnitude<=10
            and (player:GetAttribute("ArrestState") or "")==""
            and not player:GetAttribute("CuffTugRole")
            and r.AssemblyLinearVelocity.Magnitude<2
    end
    status("พักหลังลงจอด")
    if not waitValid(4) then return false,"ยกเลิก" end

    -- 2) how we know it sold
    local start=moneyNow()
    local earned=0
    local function sold():(boolean,number)
        local e=moneyNow()-start
        if e>0 then return true,e end
        if ctx.held and not ctx.held() then return true,0 end
        return false,0
    end
    local function check(secs:number):boolean
        local deadline=os.clock()+secs
        repeat
            local ok,e=sold()
            if ok then earned=e;return true end
            task.wait(.15)
        until os.clock()>deadline or not valid()
        local ok,e=sold()
        if ok then earned=e end
        return ok
    end

    -- 3) the ways to sell
    local function pressPrompt():boolean
        if typeof(fireproximityprompt)~="function" then return false end
        local pp=kuwertyBuyerPrompt()
        if not pp then return false end
        local old=pp.HoldDuration
        pcall(function() pp.HoldDuration=0 end)
        pcall(fireproximityprompt,pp)
        pcall(function() pp.HoldDuration=old end)
        return true
    end
    local uiLogged=false
    local function viaUi():boolean
        if not pressPrompt() then log("fireproximityprompt ใช้ไม่ได้ใน executor นี้");return false end
        local win:Instance?=nil
        local t=os.clock()+3
        repeat
            task.wait(.3)
            win=kuwertySellWindow()
        until win or os.clock()>t or not valid()
        if not win then log("ไม่พบหน้าต่าง ขายของสวน");return false end
        local put,sell=kuwertyUiButtons(win,not uiLogged)
        uiLogged=true
        if #put==0 and #sell==0 then return false end
        for _,b in ipairs(put) do kuwertyPress(b);task.wait(.5) end
        for _,b in ipairs(sell) do
            kuwertyPress(b)
            if check(2) then return true end
        end
        return check(4)
    end
    local function viaQuote():boolean
        local q=invoke("QuoteFruit")
        if not accepted(q) then log("QuoteFruit:",reason(q));return false end
        local items=q.data and q.data.items
        local ids:{any}={}
        local all:{any}={}
        if type(items)=="table" then
            for _,it in ipairs(items) do
                if type(it)=="table" and it.id~=nil then
                    table.insert(all,it.id)
                    if tostring(it.typeId):lower():find(ctx.kind:lower(),1,true) or it.id==ctx.id then table.insert(ids,it.id) end
                end
            end
        end
        if #ids==0 and ctx.id~=nil then ids={ctx.id} end
        if #ids==0 then ids=all end
        if #ids==0 then logJson("QuoteFruit (ไม่มีรายการ):",q);return false end
        local s=invoke("SellFruit",ids)
        if not accepted(s) then logJson("SellFruit(ids):",s);return false end
        return check(6)
    end
    local function viaBasket():boolean
        pressPrompt()
        if not waitValid(.8) then return false end
        local pb=invoke("PutInBasket")
        if not accepted(pb) then logJson("PutInBasket:",pb) end
        task.wait(.3)
        local s=invoke("SellFruit")
        if not accepted(s) then logJson("SellFruit():",s) end
        return check(6)
    end
    local modes={{name="ui",fn=viaUi},{name="quote",fn=viaQuote},{name="basket",fn=viaBasket}}
    if kuwertyLastSellMode then
        table.sort(modes,function(a:any,b:any) return (a.name==kuwertyLastSellMode and 0 or 1)<(b.name==kuwertyLastSellMode and 0 or 1) end)
    end

    -- 4) try them, up to 3 rounds
    for attempt=1,3 do
        if not valid() then return false,"ยกเลิก" end
        local done,e0=sold()
        if done then return true,{earned=e0,mode="late"} end
        local point=kuwertyPromptPos(kuwertyBuyerPrompt())
        if not point or (r.Position-point).Magnitude>10 then return false,"อยู่นอกระยะร้าน: ยังถือของ" end
        if not ready() then
            status("รอพร้อมขาย")
            repeat task.wait(.25) until not valid() or ready()
            if not waitValid(2) then return false,"ยกเลิก" end
        end
        for _,m in ipairs(modes) do
            status(("ลองขายแบบ %s (รอบ %d)"):format(m.name,attempt))
            local ok,res=pcall(m.fn)
            if not ok then warn("[Kuwerty Sell]",m.name,res) end
            if ok and res then
                kuwertyLastSellMode=m.name
                log("ขายสำเร็จด้วยวิธี",m.name,"ได้เงิน",earned)
                task.wait(.4)
                pcall(kuwertyUiClose)
                return true,{earned=earned,mode=m.name}
            end
            if not valid() then return false,"ยกเลิก" end
            task.wait(.5)
        end
        if not waitValid(3) then return false,"ยกเลิก" end
    end
    pcall(kuwertyUiClose)
    return false,"ขายไม่สำเร็จทุกวิธี (ดู F9: [Kuwerty Sell])"
end

-- Durian: use actual orchard cut, pickup and buyer responses.
do
    local sec=UI:Tab("Durian"):Section("Harvest")
    local enabled=false
    local busy=false
    local alive=true
    local generation=0
    local stage="Idle"
    local lastResult:any=nil
    local sales=0
    local totalEarned=0
    local button:any
    local softFails=0
    local SOFT={"เกมดึงตำแหน่งกลับ","เกมดึงตำแหน่งรถกลับ","ลงจอดไม่สำเร็จ","อยู่นอกระยะร้าน","ไกลเกินไป","ไม่พบจุดขายจริงในระยะ","หมดเวลาเดินทาง"}
    local function softRetry(detail:any):boolean
        local d=tostring(detail)
        for _,k in ipairs(SOFT) do
            if d:find(k,1,true) then
                softFails+=1
                return softFails<=40
            end
        end
        return false
    end
    local rs=game:GetService("ReplicatedStorage")
    local heartbeat=game:GetService("RunService").Heartbeat
    local function statusNow(s:string)
        stage=s
        print("[MXH Durian]",s)
        pcall(function() UI:SetStatus(s) end)
    end
    local function setEnabled(on:boolean)
        if on==enabled then return end
        enabled=on;generation+=1;softFails=0
        stage=if on then "Queued" else "Idle"
    end
    local POLICE_CLEAR=70
    local OWNER_CLEAR=40
    local function threatDistances(pos:Vector3):(number,number)
        local pd,od=math.huge,math.huge
        local function dist(a:Vector3):number
            return (Vector2.new(a.X,a.Z)-Vector2.new(pos.X,pos.Z)).Magnitude
        end
        for _,name in ipairs({"PoliceNPCs","MarinePoliceNPCs","OrchardOwners"}) do
            local f=workspace:FindFirstChild(name)
            if f then
                for _,v in ipairs(f:GetChildren()) do
                    if v:IsA("Model") then
                        local root=v:FindFirstChild("HumanoidRootPart",true)
                        if root and root:IsA("BasePart") then
                            if name=="OrchardOwners" then od=math.min(od,dist(root.Position))
                            else pd=math.min(pd,dist(root.Position)) end
                        end
                    end
                end
            end
        end
        for _,v in ipairs(game:GetService("Players"):GetPlayers()) do
            if v~=player and v:GetAttribute("PoliceOnDuty")==true then
                local root=v.Character and v.Character:FindFirstChild("HumanoidRootPart")
                if root and root:IsA("BasePart") then pd=math.min(pd,dist(root.Position)) end
            end
        end
        return pd,od
    end
    local function clearAt(pos:Vector3):boolean
        if not workspace:FindFirstChild("PoliceNPCs") then return false end
        local a,b=threatDistances(pos)
        return a>=POLICE_CLEAR and b>=OWNER_CLEAR
    end
    local function chooseFruit():any
        return kuwertyChoose("Durian",nil,clearAt,threatDistances)
    end
    local function cycle(token:number)
        local c=player.Character
        local r=c and c:FindFirstChild("HumanoidRootPart")
        local h=c and c:FindFirstChildOfClass("Humanoid")
        if not c or not r or not r:IsA("BasePart") or not h then return false,"ตัวละครไม่พร้อม" end
        local function valid()
            local rod=UI.NormalFishing.State()
            local nav=UI.WaypointTravel.State()
            return alive and enabled and token==generation and player.Character==c and h.Health>0 and (not h.SeatPart or drivenVehicle(h)~=nil) and not player:GetAttribute("Jailed") and not running and not rod.enabled and not rod.busy and not nav.enabled and not nav.busy and not (UI.Rubber~=nil and UI.Rubber.State().busy)
        end
        local function waitValid(n:number)
            local t=os.clock()+n
            repeat if not valid() then return false end;task.wait(.1) until os.clock()>=t
            return valid()
        end
        local function flyOnce(dest:Vector3)
            if h.SeatPart then return vehicleFly(dest,valid,40) end
            local saved:{[BasePart]:boolean}={}
            local auto=h.AutoRotate
            local expected=r.Position
            local rot=r.CFrame-r.Position
            local high=math.max(expected.Y,dest.Y)+12
            local maxError=0
            local began=os.clock()
            local ok,a,b=xpcall(function()
                h.AutoRotate=false
                for _,v in ipairs(c:GetDescendants()) do if v:IsA("BasePart") then saved[v]=v.CanCollide;v.CanCollide=false end end
                for _,point in ipairs({Vector3.new(expected.X,high,expected.Z),Vector3.new(dest.X,high,dest.Z),dest}) do
                    while (point-expected).Magnitude>.12 do
                        if not valid() then return false,"ยกเลิก" end
                        if os.clock()-began>90 then return false,"หมดเวลาเดินทาง" end
                        local dt=heartbeat:Wait()
                        if not valid() then return false,"ยกเลิก" end
                        local e=(r.Position-expected).Magnitude
                        maxError=math.max(maxError,e)
                        if e>9 then return false,"เกมดึงตำแหน่งกลับ" end
                        local delta=point-expected
                        expected+=delta.Unit*math.min(delta.Magnitude,40*math.min(dt,.1))
                        r.AssemblyLinearVelocity=Vector3.zero
                        r.AssemblyAngularVelocity=Vector3.zero
                        r.CFrame=CFrame.new(expected)*rot
                    end
                end
                return true,nil
            end,function(e) return tostring(e) end)
            for v,old in pairs(saved) do if v.Parent then pcall(function() v.CanCollide=old end) end end
            if h.Parent then h.AutoRotate=auto end
            if r.Parent then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end
            if not ok then return false,tostring(a) end
            if not a then return false,b end
            if not waitValid(.7) then return false,"ยกเลิก" end
            if (r.Position-dest).Magnitude>5 then return false,"ลงจอดไม่สำเร็จ" end
            print("[MXH Durian Flight]",maxError)
            return true,nil
        end
        local function fly(dest:Vector3)
            local ok,why=flyOnce(dest)
            local tries=0
            while not ok and tries<6 and (why=="เกมดึงตำแหน่งกลับ" or why=="เกมดึงตำแหน่งรถกลับ" or why=="ลงจอดไม่สำเร็จ") do
                tries+=1
                statusNow(("เกมดึงตำแหน่งกลับ ลองบินใหม่ (%d/6)"):format(tries))
                if not waitValid(1.5) then return false,"ยกเลิก" end
                ok,why=flyOnce(dest)
            end
            return ok,why
        end
        local rem=rs:WaitForChild("Remotes",5)
        if not rem then return false,"ไม่พบ Remotes" end
        local function invoke(name:string,...:any):any
            local f=rem:FindFirstChild(name)
            if not f or not f:IsA("RemoteFunction") then return {ok=false,key="MISSING_REMOTE"} end
            return f:InvokeServer(...)
        end
        local function reason(v:any):string
            return if type(v)=="table" then tostring(v.key) else "NO_RESPONSE"
        end
        local function accepted(v:any):boolean return type(v)=="table" and v.ok==true end
        if not valid() then return false,"ระบบอื่นกำลังทำงาน" end
        local id=c:GetAttribute("HarvestFruit")
        if not id then
            if (tonumber(player:GetAttribute("WantedStars")) or 0)>0 then
                statusNow("รอดาวหมายจับลด")
                local t=os.clock()+120
                while valid() and (tonumber(player:GetAttribute("WantedStars")) or 0)>0 and os.clock()<t do task.wait(.25) end
                if not valid() or (tonumber(player:GetAttribute("WantedStars")) or 0)>0 then return false,"ดาวยังไม่หายหรือยกเลิก" end
            end
            local choice=chooseFruit()
            if not choice then return false,"ไม่พบต้นทุเรียนที่ห่างตำรวจและเจ้าของสวน" end
            local fruit=choice.fruit
            if (r.Position-choice.land).Magnitude>5 then
                statusNow(("บินไปต้นที่ห่างตำรวจ %.0f studs"):format(math.min(choice.police,9999)))
                local ok,why=fly(choice.land)
                if not ok then return false,why end
            end
            if not fruit.Parent or not clearAt(choice.tip) or not clearAt(r.Position) then return false,"ตำรวจหรือเจ้าของสวนเข้าใกล้" end
            if h.SeatPart then return false,"ถึงต้นทุเรียนแล้ว: ลงรถเพื่อสอย แล้วเปิดระบบต่อ" end
            local pole=player.Backpack:FindFirstChild("Durian Pole") or c:FindFirstChild("Durian Pole")
            if not pole or not pole:IsA("Tool") then return false,"ไม่มีไม้สอยทุเรียน" end
            h:EquipTool(pole)
            if not waitValid(.4) then return false,"ยกเลิก" end
            id=fruit.Name
            local tip=fruit:GetAttribute("Tip")
            if typeof(tip)~="Vector3" then return false,"ไม่พบขั้วทุเรียน" end
            local flat=(Vector2.new(r.Position.X,r.Position.Z)-Vector2.new(tip.X,tip.Z)).Magnitude
            if flat>5 then
                h:MoveTo(Vector3.new(tip.X,r.Position.Y,tip.Z))
                local t=os.clock()+2
                while valid() and os.clock()<t and (Vector2.new(r.Position.X,r.Position.Z)-Vector2.new(tip.X,tip.Z)).Magnitude>4 do task.wait(.1) end
                h:MoveTo(r.Position)
            end
            if not valid() then return false,"ยกเลิก" end
            if not clearAt(tip) or not clearAt(r.Position) then return false,"ตำรวจหรือเจ้าของสวนเข้าใกล้" end
            statusNow("กำลังสอยทุเรียน")
            local a=invoke("StartCut",id)
            if not accepted(a) then return false,reason(a) end
            local t=tonumber(a.args and a.args.cutTime)
            if not t or t<=0 or t>20 then invoke("CancelCut");return false,"เวลาสอยไม่ถูกต้อง" end
            local deadline=os.clock()+t+.12
            while os.clock()<deadline do
                if not valid() or not clearAt(tip) or not clearAt(r.Position) then invoke("CancelCut");return false,"หยุดสอย: ตำรวจหรือเจ้าของสวนเข้าใกล้" end
                task.wait(.1)
            end
            if not valid() or not clearAt(tip) or not clearAt(r.Position) then invoke("CancelCut");return false,"หยุดสอย: พื้นที่ไม่ปลอดภัย" end
            local b=invoke("FinishCut",id)
            if not accepted(b) then return false,reason(b) end
            local dropped:Model?=nil
            local deadline=os.clock()+3
            repeat
                local f=workspace:FindFirstChild("OrchardDropped")
                local candidate=f and f:FindFirstChild(id)
                if candidate and candidate:IsA("Model") then dropped=candidate end
                task.wait(.05)
            until dropped or not valid() or os.clock()>deadline
            if not dropped then return false,"ไม่พบลูกทุเรียนที่ตก" end
            local endTime=(tonumber(dropped:GetAttribute("FallT0")) or workspace:GetServerTimeNow())+(tonumber(dropped:GetAttribute("FallEnd")) or .8)+.12
            while valid() and workspace:GetServerTimeNow()<endTime do task.wait(.05) end
            if not valid() or not dropped.Parent or (r.Position-dropped:GetPivot().Position).Magnitude>8 then return false,"เก็บไม่ได้: ผลหายหรือไกลเกินไป" end
            if not clearAt(r.Position) or not clearAt(dropped:GetPivot().Position) then return false,"หยุดเก็บ: ตำรวจหรือเจ้าของสวนเข้าใกล้" end
            statusNow("เก็บทุเรียน")
            local pickup=invoke("PickUpFruit",id)
            if not accepted(pickup) then return false,reason(pickup) end
            if not waitValid(.4) or c:GetAttribute("HarvestFruit")~=id then return false,"เกมไม่ยืนยันว่าถือทุเรียน" end
        end
        local okSell,res=kuwertySell({
            kind="Durian",id=id,c=c,r=r,valid=valid,waitValid=waitValid,fly=fly,invoke=invoke,accepted=accepted,reason=reason,status=statusNow,
            held=function() return c:GetAttribute("HarvestFruit")==id end,
        })
        if not okSell then return false,res end
        sales+=1;totalEarned+=res.earned
        return true,{id=id,earned=res.earned,sales=sales,mode=res.mode}
    end
    button=sec:Toggle({Name="ขโมยทุเรียนและขายอัตโนมัติ",Default=false,Callback=setEnabled})
    UI.Durian={Toggle=button,Preview=function()
        local v=chooseFruit()
        if not v then return {ok=false,reason="No clear fruit"} end
        return {ok=true,id=v.fruit.Name,land=tostring(v.land),police=math.min(v.police,9999),owner=math.min(v.owner,9999),distance=v.distance}
    end,State=function() return {enabled=enabled,busy=busy,stage=stage,lastResult=lastResult,sales=sales,totalEarned=totalEarned,policeClear=POLICE_CLEAR,ownerClear=OWNER_CLEAR} end}
    UI.Root.AncestryChanged:Connect(function(_,parent) if parent==nil then alive=false;enabled=false;generation+=1 end end)
    local prior=UI.Destroy
    UI.Destroy=function(self:any) alive=false;enabled=false;generation+=1;prior(self) end
    task.spawn(function()
        while alive do
            if enabled and not busy then
                busy=true
                local token=generation
                local ok,a,b=pcall(cycle,token)
                lastResult={ok=ok and a==true,detail=if ok then b else tostring(a)}
                if token==generation then
                    if not lastResult.ok then
                        local d=tostring(lastResult.detail)
                        if d:find("ไม่พบต้น",1,true) then
                            statusNow("ไม่พบต้นที่ปลอดภัย — รอ แล้วสแกนใหม่ทุก 5 วินาที")
                            task.wait(5)
                        elseif softRetry(d) then
                            statusNow(d.." → ลองใหม่ ("..softFails..")")
                            task.wait(math.min(3+softFails*2,30))
                        else
                            enabled=false;statusNow(tostring(lastResult.detail));pcall(function() button:Set(false,true) end)
                        end
                    else
                        softFails=0;statusNow("ขายทุเรียนสำเร็จ")
                        task.wait(1)
                    end
                end
                busy=false
            end
            task.wait(.1)
        end
    end)
end

-- Rubber: cut up to the bag cap, then sell. Same safety rules as Durian; every step is confirmed by the server's reply.
do
    local sec=UI:Tab("Rubber"):Section("Harvest")
    local enabled=false
    local busy=false
    local alive=true
    local generation=0
    local stage="Idle"
    local lastResult:any=nil
    local sales=0
    local totalEarned=0
    local bagCut=0
    local button:any
    local softFails=0
    local SOFT={"เกมดึงตำแหน่งกลับ","เกมดึงตำแหน่งรถกลับ","ลงจอดไม่สำเร็จ","อยู่นอกระยะร้าน","ไกลเกินไป","ไม่พบจุดขายจริงในระยะ","หมดเวลาเดินทาง","หนีตำรวจไม่สำเร็จ"}
    local function softRetry(detail:any):boolean
        local d=tostring(detail)
        for _,k in ipairs(SOFT) do
            if d:find(k,1,true) then
                softFails+=1
                return softFails<=40
            end
        end
        return false
    end
    local rs=game:GetService("ReplicatedStorage")
    local heartbeat=game:GetService("RunService").Heartbeat
    local BAG_CAP=3
    local POLICE_CLEAR=70
    local OWNER_CLEAR=40
    local SHOP_LAND=Vector3.new(-756.923,9.198,1270.371)
    local skipUntil:{[string]:number}={}
    local function statusNow(s:string)
        stage=s
        print("[Kuwerty Rubber]",s)
        pcall(function() UI:SetStatus(s) end)
    end
    local function setEnabled(on:boolean)
        if on==enabled then return end
        enabled=on;generation+=1;bagCut=0;softFails=0
        stage=if on then "Queued" else "Idle"
    end
    local function flatDist(a:Vector3,b:Vector3):number
        return (Vector2.new(a.X,a.Z)-Vector2.new(b.X,b.Z)).Magnitude
    end
    local function threatDistances(pos:Vector3):(number,number)
        local pd,od=math.huge,math.huge
        for _,name in ipairs({"PoliceNPCs","MarinePoliceNPCs","OrchardOwners"}) do
            local f=workspace:FindFirstChild(name)
            if f then
                for _,v in ipairs(f:GetChildren()) do
                    if v:IsA("Model") then
                        local root=v:FindFirstChild("HumanoidRootPart",true)
                        if root and root:IsA("BasePart") then
                            if name=="OrchardOwners" then od=math.min(od,flatDist(root.Position,pos))
                            else pd=math.min(pd,flatDist(root.Position,pos)) end
                        end
                    end
                end
            end
        end
        for _,v in ipairs(game:GetService("Players"):GetPlayers()) do
            if v~=player and v:GetAttribute("PoliceOnDuty")==true then
                local root=v.Character and v.Character:FindFirstChild("HumanoidRootPart")
                if root and root:IsA("BasePart") then pd=math.min(pd,flatDist(root.Position,pos)) end
            end
        end
        return pd,od
    end
    local function clearAt(pos:Vector3):boolean
        if not workspace:FindFirstChild("PoliceNPCs") then return false end
        local a,b=threatDistances(pos)
        return a>=POLICE_CLEAR and b>=OWNER_CLEAR
    end
    local function chooseTree():any
        return kuwertyChoose("Rubber",skipUntil,clearAt,threatDistances)
    end
    local function cycle(token:number)
        local c=player.Character
        local r=c and c:FindFirstChild("HumanoidRootPart")
        local h=c and c:FindFirstChildOfClass("Humanoid")
        if not c or not r or not r:IsA("BasePart") or not h then return false,"ตัวละครไม่พร้อม" end
        local function otherOn(m:any,busyOnly:boolean):boolean
            if not m or not m.State then return false end
            local ok,st=pcall(m.State)
            if not ok or type(st)~="table" then return false end
            return st.busy==true or (not busyOnly and st.enabled==true)
        end
        local function valid()
            return alive and enabled and token==generation and player.Character==c and h.Health>0 and (not h.SeatPart or drivenVehicle(h)~=nil)
                and not player:GetAttribute("Jailed") and not running
                and not otherOn(UI.NormalFishing,false) and not otherOn(UI.WaypointTravel,false) and not otherOn(UI.Durian,true)
        end
        local function waitValid(n:number)
            local t=os.clock()+n
            repeat if not valid() then return false end;task.wait(.1) until os.clock()>=t
            return valid()
        end
        local function flyOnce(dest:Vector3)
            if h.SeatPart then return vehicleFly(dest,valid,40) end
            local saved:{[BasePart]:boolean}={}
            local auto=h.AutoRotate
            local expected=r.Position
            local rot=r.CFrame-r.Position
            local high=math.max(expected.Y,dest.Y)+12
            local began=os.clock()
            local ok,a,b=xpcall(function()
                h.AutoRotate=false
                for _,v in ipairs(c:GetDescendants()) do if v:IsA("BasePart") then saved[v]=v.CanCollide;v.CanCollide=false end end
                for _,point in ipairs({Vector3.new(expected.X,high,expected.Z),Vector3.new(dest.X,high,dest.Z),dest}) do
                    while (point-expected).Magnitude>.12 do
                        if not valid() then return false,"ยกเลิก" end
                        if os.clock()-began>90 then return false,"หมดเวลาเดินทาง" end
                        local dt=heartbeat:Wait()
                        if not valid() then return false,"ยกเลิก" end
                        if (r.Position-expected).Magnitude>9 then return false,"เกมดึงตำแหน่งกลับ" end
                        local delta=point-expected
                        expected+=delta.Unit*math.min(delta.Magnitude,40*math.min(dt,.1))
                        r.AssemblyLinearVelocity=Vector3.zero
                        r.AssemblyAngularVelocity=Vector3.zero
                        r.CFrame=CFrame.new(expected)*rot
                    end
                end
                return true,nil
            end,function(e) return tostring(e) end)
            for v,old in pairs(saved) do if v.Parent then pcall(function() v.CanCollide=old end) end end
            if h.Parent then h.AutoRotate=auto end
            if r.Parent then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end
            if not ok then return false,tostring(a) end
            if not a then return false,b end
            if not waitValid(.7) then return false,"ยกเลิก" end
            if (r.Position-dest).Magnitude>5 then return false,"ลงจอดไม่สำเร็จ" end
            return true,nil
        end
        local function fly(dest:Vector3)
            local ok,why=flyOnce(dest)
            local tries=0
            while not ok and tries<6 and (why=="เกมดึงตำแหน่งกลับ" or why=="เกมดึงตำแหน่งรถกลับ" or why=="ลงจอดไม่สำเร็จ") do
                tries+=1
                statusNow(("เกมดึงตำแหน่งกลับ ลองบินใหม่ (%d/6)"):format(tries))
                if not waitValid(1.5) then return false,"ยกเลิก" end
                ok,why=flyOnce(dest)
            end
            return ok,why
        end
        local rem=rs:WaitForChild("Remotes",5)
        if not rem then return false,"ไม่พบ Remotes" end
        local function invoke(name:string,...:any):any
            local f=rem:FindFirstChild(name)
            if not f or not f:IsA("RemoteFunction") then return {ok=false,key="MISSING_REMOTE"} end
            return f:InvokeServer(...)
        end
        local function reason(v:any):string
            return if type(v)=="table" then tostring(v.key) else "NO_RESPONSE"
        end
        local function accepted(v:any):boolean return type(v)=="table" and v.ok==true end
        local function logJson(tag:string,v:any)
            pcall(function() warn("[Kuwerty Rubber]",tag,game:GetService("HttpService"):JSONEncode(v)) end)
        end
        local function bagFullKey(key:string):boolean
            local k=key:upper()
            return k:find("FULL")~=nil or k:find("BAG")~=nil or k:find("CAPACITY")~=nil or k:find("LIMIT")~=nil or k:find("MAX")~=nil
        end
        local function holdCan():boolean
            local function find():Tool?
                for _,parent in ipairs({c,player.Backpack}) do
                    for _,t in ipairs(parent:GetChildren()) do
                        if t:IsA("Tool") and t:GetAttribute("HarvestTool")=="Can" then return t end
                    end
                end
                for _,parent in ipairs({c,player.Backpack}) do
                    for _,t in ipairs(parent:GetChildren()) do
                        local n=t.Name:lower()
                        if t:IsA("Tool") and (n=="can" or n:find("rubber")~=nil) then return t end
                    end
                end
                return nil
            end
            local tool=find()
            if not tool then return false end
            if tool.Parent~=c then
                h:EquipTool(tool)
                local t=os.clock()+2
                while valid() and tool.Parent~=c and os.clock()<t do task.wait(.1) end
            end
            return tool.Parent==c
        end
        local function stars():number return tonumber(player:GetAttribute("WantedStars")) or 0 end
        -- pick a ground point far from police/owners (tries 120, 200, 300 studs around us)
        local function safeSpot():Vector3?
            local origin=r.Position
            local excluded:{Instance}={c}
            for _,name in ipairs({"PoliceNPCs","MarinePoliceNPCs","OrchardOwners","OrchardFruit"}) do
                local f=workspace:FindFirstChild(name)
                if f then table.insert(excluded,f) end
            end
            local map=workspace:FindFirstChild("Map")
            local vegetation=map and map:FindFirstChild("Vegetation")
            if vegetation then table.insert(excluded,vegetation) end
            local ray=RaycastParams.new()
            ray.FilterType=Enum.RaycastFilterType.Exclude
            ray.FilterDescendantsInstances=excluded
            ray.IgnoreWater=false
            ray.RespectCanCollide=true
            local best:Vector3?=nil
            local bestScore=-1
            for _,radius in ipairs({120,200,300}) do
                for i=0,15 do
                    local ang=i/16*math.pi*2
                    local x=origin.X+math.cos(ang)*radius
                    local z=origin.Z+math.sin(ang)*radius
                    local hit=workspace:Raycast(Vector3.new(x,origin.Y+60,z),Vector3.new(0,-140,0),ray)
                    if hit and hit.Material~=Enum.Material.Water and hit.Normal.Y>.7 then
                        local land=hit.Position+Vector3.new(0,h.HipHeight+r.Size.Y/2,0)
                        local pd,od=threatDistances(land)
                        local score=math.min(pd,od*1.75)
                        if score>=POLICE_CLEAR+30 and score>bestScore then best=land;bestScore=score end
                    end
                end
                if best then break end
            end
            return best
        end
        -- run away, hide until the stars are gone and nobody is near, then let the caller carry on
        local function retreat(why:string):(boolean,string?)
            pcall(function() invoke("CancelCut") end)
            statusNow("หนีตำรวจ: "..why)
            local moved=false
            for _=1,3 do
                local spot=safeSpot()
                if spot then
                    local ok=fly(spot)
                    if ok then moved=true;break end
                    if not valid() then return false,"ยกเลิก" end
                end
                if not waitValid(1.5) then return false,"ยกเลิก" end
            end
            if not moved then return false,"หนีตำรวจไม่สำเร็จ" end
            local verify=workspace:FindFirstChild("PoliceNPCs")~=nil
            local giveUp=os.clock()+180
            local lastMove=os.clock()
            while valid() do
                if stars()<=0 and (not verify or clearAt(r.Position)) then
                    statusNow("ปลอดภัยแล้ว ทำงานต่อ")
                    return true,nil
                end
                if os.clock()>giveUp then return false,"หลบนานเกินไป ดาวหมายจับยังไม่หาย" end
                if verify and not clearAt(r.Position) and os.clock()-lastMove>3 then
                    lastMove=os.clock()
                    local spot=safeSpot()
                    if spot then fly(spot) end
                end
                statusNow(if stars()>0 then "หลบอยู่ รอดาวหมายจับลด" else "หลบอยู่ รอตำรวจไป")
                task.wait(.5)
            end
            return false,"ยกเลิก"
        end
        if not valid() then return false,"ระบบอื่นกำลังทำงาน" end
        if stars()>0 or (workspace:FindFirstChild("PoliceNPCs")~=nil and not clearAt(r.Position)) then
            local ok,why=retreat("ติดดาวหมายจับหรือตำรวจอยู่ใกล้")
            if not ok then return false,why end
        end

        -- 1) fill the bag
        local fails=0
        while bagCut<BAG_CAP do
            if not valid() then return false,"ยกเลิก" end
            local choice=chooseTree()
            if not choice then
                if bagCut>0 then break end
                return false,"ไม่พบต้นยางที่ห่างตำรวจและเจ้าของสวน (หรือเพิ่งตัดครบทุกต้น)"
            end
            local tree=choice.tree
            local id=tree.Name
            if (r.Position-choice.land).Magnitude>5 then
                statusNow(("บินไปต้นยาง %d/%d (ห่างตำรวจ %.0f studs)"):format(bagCut+1,BAG_CAP,math.min(choice.police,9999)))
                local ok,why=fly(choice.land)
                if not ok then return false,why end
            end
            if not tree.Parent or not clearAt(choice.tip) or not clearAt(r.Position) then
                if not clearAt(r.Position) then
                    local ok,why=retreat("ตำรวจหรือเจ้าของสวนเข้าใกล้")
                    if not ok then return false,why end
                end
                skipUntil[id]=os.clock()+20
                continue
            end
            if h.SeatPart then return false,"ถึงต้นยางแล้ว: ลงรถเพื่อกรีด แล้วเปิดระบบต่อ" end
            if not holdCan() then return false,"ไม่มีถังรองยาง (Can) ในกระเป๋า" end
            if not waitValid(.3) then return false,"ยกเลิก" end
            local tip=choice.tip
            if flatDist(r.Position,tip)>5 then
                h:MoveTo(Vector3.new(tip.X,r.Position.Y,tip.Z))
                local t=os.clock()+2
                while valid() and os.clock()<t and flatDist(r.Position,tip)>4 do task.wait(.1) end
                h:MoveTo(r.Position)
            end
            if not valid() then return false,"ยกเลิก" end
            if not clearAt(tip) or not clearAt(r.Position) then
                if not clearAt(r.Position) then
                    local ok,why=retreat("ตำรวจหรือเจ้าของสวนเข้าใกล้")
                    if not ok then return false,why end
                end
                skipUntil[id]=os.clock()+20
                continue
            end
            statusNow(("กรีดยาง ต้นที่ %d/%d"):format(bagCut+1,BAG_CAP))
            local a=invoke("StartCut",id)
            if not accepted(a) then
                invoke("CancelCut")
                local key=reason(a)
                warn("[Kuwerty Rubber] StartCut",id,key)
                if bagFullKey(key) then
                    bagCut=math.max(bagCut,1)
                    break
                end
                skipUntil[id]=os.clock()+90
                fails+=1
                if fails>=4 then return false,"กรีดยางไม่สำเร็จติดกัน: "..key end
                continue
            end
            local cutTime=tonumber(a.args and a.args.cutTime) or 2
            if cutTime<=0 or cutTime>20 then
                invoke("CancelCut")
                skipUntil[id]=os.clock()+90
                continue
            end
            local deadline=os.clock()+cutTime+.12
            local scared=false
            while os.clock()<deadline do
                if not valid() then invoke("CancelCut");return false,"ยกเลิก" end
                if not clearAt(tip) or not clearAt(r.Position) or stars()>0 then scared=true;break end
                task.wait(.1)
            end
            if not scared and (not valid() or not clearAt(tip) or not clearAt(r.Position) or stars()>0) then
                if not valid() then invoke("CancelCut");return false,"ยกเลิก" end
                scared=true
            end
            if scared then
                local ok,why=retreat("ตำรวจหรือเจ้าของสวนเข้าใกล้ขณะกรีด")
                if not ok then return false,why end
                skipUntil[id]=os.clock()+30
                continue
            end
            local b=invoke("FinishCut",id)
            if not accepted(b) then
                local key=reason(b)
                warn("[Kuwerty Rubber] FinishCut",id,key)
                skipUntil[id]=os.clock()+90
                fails+=1
                if fails>=4 then return false,"จบการกรีดไม่สำเร็จ: "..key end
                continue
            end
            fails=0
            skipUntil[id]=os.clock()+240
            -- if the game drops an item for this cut, pick it up; otherwise it goes straight into the bag
            local dropped:Model?=nil
            local until1=os.clock()+1.5
            repeat
                local f=workspace:FindFirstChild("OrchardDropped")
                local cand=f and f:FindFirstChild(id)
                if cand and cand:IsA("Model") then dropped=cand end
                task.wait(.05)
            until dropped or not valid() or os.clock()>until1
            if dropped then
                local endTime=(tonumber(dropped:GetAttribute("FallT0")) or workspace:GetServerTimeNow())+(tonumber(dropped:GetAttribute("FallEnd")) or .8)+.12
                while valid() and workspace:GetServerTimeNow()<endTime do task.wait(.05) end
                if not valid() or not dropped.Parent or (r.Position-dropped:GetPivot().Position).Magnitude>8 then return false,"เก็บยางไม่ได้: ของหายหรือไกลเกินไป" end
                if not clearAt(r.Position) or not clearAt(dropped:GetPivot().Position) or stars()>0 then
                    local ok,why=retreat("ตำรวจหรือเจ้าของสวนเข้าใกล้ตอนเก็บ")
                    if not ok then return false,why end
                    continue
                end
                local p=invoke("PickUpFruit",id)
                if not accepted(p) then return false,reason(p) end
            end
            bagCut+=1
            statusNow(("ได้ยางแล้ว %d/%d"):format(bagCut,BAG_CAP))
            if not waitValid(.4) then return false,"ยกเลิก" end
        end

        -- 2) sell at the buyer
        statusNow("ไปขายยาง")
        local okSell,res=kuwertySell({
            kind="Rubber",c=c,r=r,valid=valid,waitValid=waitValid,fly=fly,invoke=invoke,accepted=accepted,reason=reason,status=statusNow,
        })
        if not okSell then return false,res end
        sales+=1;totalEarned+=res.earned;bagCut=0
        return true,{earned=res.earned,sales=sales,mode=res.mode}
    end
    button=sec:Toggle({Name="เก็บยาง (3 ต้น) และขายอัตโนมัติ",Default=false,Callback=setEnabled})
    UI.Rubber={Toggle=button,Preview=function()
        local v=chooseTree()
        if not v then return {ok=false,reason="No clear tree"} end
        return {ok=true,id=v.tree.Name,land=tostring(v.land),police=math.min(v.police,9999),owner=math.min(v.owner,9999),distance=v.distance}
    end,State=function() return {enabled=enabled,busy=busy,stage=stage,lastResult=lastResult,sales=sales,totalEarned=totalEarned,bag=bagCut,bagCap=BAG_CAP} end}
    UI.Root.AncestryChanged:Connect(function(_,parent) if parent==nil then alive=false;enabled=false;generation+=1 end end)
    local prior=UI.Destroy
    UI.Destroy=function(self:any) alive=false;enabled=false;generation+=1;prior(self) end
    task.spawn(function()
        while alive do
            if enabled and not busy then
                busy=true
                local token=generation
                local ok,a,b=pcall(cycle,token)
                lastResult={ok=ok and a==true,detail=if ok then b else tostring(a)}
                if token==generation then
                    if not lastResult.ok then
                        local d=tostring(lastResult.detail)
                        if d:find("ไม่พบต้น",1,true) then
                            statusNow("ไม่พบต้นที่ปลอดภัย — รอ แล้วสแกนใหม่ทุก 5 วินาที")
                            task.wait(5)
                        elseif softRetry(d) then
                            statusNow(d.." → ลองใหม่ ("..softFails..")")
                            task.wait(math.min(3+softFails*2,30))
                        else
                            enabled=false;statusNow(tostring(lastResult.detail));pcall(function() button:Set(false,true) end)
                        end
                    else
                        softFails=0;statusNow(("ขายยางสำเร็จ (รวม %d ครั้ง)"):format(sales))
                        task.wait(1)
                    end
                end
                busy=false
            end
            task.wait(.1)
        end
    end)
end

-- Debug: logs what the game itself sends when YOU sell by hand (read-only, off by default).
-- Turn it on, sell once manually at the buyer, then copy the "[Kuwerty Spy]" lines from F9.
do
    local sec=UI:Tab("Debug"):Section("Remote Spy")
    local genv=getgenv()
    local WATCH={SellFruit=true,QuoteFruit=true,PutInBasket=true,TakeFromBasket=true,PickUpFruit=true,StartCut=true,FinishCut=true,CancelCut=true,SellLoad=true,CounterSale=true,RubberJob=true}
    local function show(v:any):string
        local ok,s=pcall(function() return game:GetService("HttpService"):JSONEncode(v) end)
        return if ok then s else tostring(v)
    end
    local canHook=typeof(hookmetamethod)=="function" and typeof(getnamecallmethod)=="function" and typeof(checkcaller)=="function"
    if canHook and not genv.__KuwertySpyInstalled then
        local ok,err=pcall(function()
            local old:any
            local wrap:any=newcclosure or function(f:any) return f end
            old=hookmetamethod(game,"__namecall",wrap(function(self:any,...:any)
                local method=getnamecallmethod()
                if genv.__KuwertySpyOn and (method=="InvokeServer" or method=="FireServer")
                    and typeof(self)=="Instance" and WATCH[self.Name] and not checkcaller() then
                    local args=table.pack(...)
                    local res=table.pack(old(self,...))
                    pcall(function() print("[Kuwerty Spy]",method,self.Name,"args=",show(args),"reply=",show(res)) end)
                    return table.unpack(res,1,res.n)
                end
                return old(self,...)
            end))
        end)
        if ok then genv.__KuwertySpyInstalled=true else warn("[Kuwerty Spy] hook failed:",err) end
    end
    sec:Toggle({Name=if canHook then "บันทึก Remote ที่เกมส่ง (ขายมือ 1 ครั้ง แล้วดู F9)" else "Remote Spy (executor นี้ไม่รองรับ)",Default=false,Callback=function(on:boolean)
        genv.__KuwertySpyOn=on
        pcall(function() UI:SetStatus(if on then "Spy เปิด: ลองขายเองที่ร้าน แล้วคัดลอก [Kuwerty Spy] จาก F9" else "Spy ปิด") end)
    end})
end

-- Cuff Pull: observe the game's real UI, call its existing press callback.
do
    local sec=UI:Tab("Escape"):Section("Cuff Pull")
    local ps=player:WaitForChild("PlayerScripts")
    local cbFolder=ps:WaitForChild("Ui"):WaitForChild("CentreBar")
    local cb=require(if cbFolder:IsA("ModuleScript") then cbFolder else cbFolder:WaitForChild("CentreBar"))
    local rs=game:GetService("RunService")
    local alive=true
    local enabled=false
    local stage="Idle"
    local presses=0
    local lastResult:any=nil
    local current:any=nil
    local busy=false
    local seenResult:any=nil
    local oldShow=cb.show
    local oldSet=cb.set
    local function statusNow(s:string)
        stage=s
        pcall(function() UI:SetStatus(s) end)
        print("[MXH Escape]",s)
    end
    local function pauseWorkers()
        if UI.Durian.State().enabled then UI.Durian.Toggle:Set(false,false) end
        if UI.NormalFishing.State().enabled then UI.NormalFishing.Toggle:Set(false,false) end
        if UI.WaypointTravel.State().enabled then UI.WaypointTravel.Toggle:Set(false,false) end
    end
    local function show(kind:any,opts:any,...:any)
        local result=oldShow(kind,opts,...)
        if result and kind=="cuff" and type(opts)=="table" and type(opts.onPull)=="function" then
            current={callback=opts.onPull,zone=opts.zone,window=opts.zoneWidth,sweep=nil,beat=0,pressed=-1,dim=false,lastPress=-math.huge}
        end
        return result
    end
    local function set(opts:any,...:any)
        local result=oldSet(opts,...)
        if current and cb.kind()=="cuff" and type(opts)=="table" then
            if type(opts.zone)=="number" then current.zone=opts.zone end
            if type(opts.zoneWidth)=="number" then current.window=opts.zoneWidth end
            if type(opts.sweep)=="number" then current.sweep=opts.sweep end
            if type(opts.dim)=="boolean" then current.dim=opts.dim end
            if type(opts.results)=="table" then current.beat=#opts.results end
        end
        return result
    end
    cb.show=show
    cb.set=set
    local function policeClear(pos:Vector3):number
        local closest=math.huge
        local function add(root:any)
            if root and root:IsA("BasePart") then
                local v=root.Position
                closest=math.min(closest,(Vector2.new(v.X,v.Z)-Vector2.new(pos.X,pos.Z)).Magnitude)
            end
        end
        for _,name in ipairs({"PoliceNPCs","MarinePoliceNPCs"}) do
            local f=workspace:FindFirstChild(name)
            if f then for _,v in ipairs(f:GetChildren()) do if v:IsA("Model") then add(v:FindFirstChild("HumanoidRootPart",true)) end end end
        end
        for _,v in ipairs(game:GetService("Players"):GetPlayers()) do
            if v~=player and v:GetAttribute("PoliceOnDuty")==true then add(v.Character and v.Character:FindFirstChild("HumanoidRootPart")) end
        end
        return closest
    end
    local function escape()
        if busy then return end
        busy=true
        local c=player.Character
        local r=c and c:FindFirstChild("HumanoidRootPart")
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local saved:{[BasePart]:boolean}={}
        local auto=h and h.AutoRotate
        local function valid()
            return alive and enabled and c~=nil and player.Character==c and r~=nil and h~=nil and h.Health>0 and (not h.SeatPart or drivenVehicle(h)~=nil) and not player:GetAttribute("Jailed") and (player:GetAttribute("ArrestState") or "")==""
        end
        local ok,a,b=xpcall(function()
            pauseWorkers()
            statusNow("รอเกมปล่อยตัว")
            local t=os.clock()+5
            repeat task.wait(.1) until (valid() and not player:GetAttribute("CuffTugRole") and not UI.Durian.State().busy and not UI.NormalFishing.State().busy and not UI.WaypointTravel.State().busy) or not alive or not enabled or os.clock()>t
            if not valid() or player:GetAttribute("CuffTugRole") or UI.Durian.State().busy or UI.NormalFishing.State().busy or UI.WaypointTravel.State().busy then return false,"ยังไม่หลุดจากการจับ" end
            if not workspace:FindFirstChild("PoliceNPCs") then return false,"ไม่พบข้อมูลตำรวจ" end
            local pin=player:GetAttribute("Waypoint")
            local candidates={}
            if typeof(pin)=="Vector2" then table.insert(candidates,pin) end
            -- Known public in-game landing locations, not official safe zones.
            for _,v in ipairs({Vector2.new(-756.923,1270.371),Vector2.new(-23.4,238.45),Vector2.new(-37.54,-47.24)}) do table.insert(candidates,v) end
            local rp=RaycastParams.new()
            rp.FilterType=Enum.RaycastFilterType.Exclude
            rp.FilterDescendantsInstances={c}
            rp.IgnoreWater=false
            rp.RespectCanCollide=true
            local best:any=nil
            local bestDist=math.huge
            for _,v in ipairs(candidates) do
                local hit=workspace:Raycast(Vector3.new(v.X,100,v.Y),Vector3.new(0,-170,0),rp)
                if hit and hit.Material~=Enum.Material.Water and hit.Normal.Y>.7 then
                    local land=hit.Position+Vector3.new(0,h.HipHeight+r.Size.Y/2,0)
                    local dist=(land-r.Position).Magnitude
                    if dist<bestDist and policeClear(land)>=250 then best=land;bestDist=dist end
                end
            end
            if not best then return false,"ไม่พบจุดลงจอดห่างตำรวจ 250 studs" end
            statusNow("กำลังไปจุดพักที่ตรวจสอบแล้ว")
            if h.SeatPart then return vehicleFly(best,function()return valid() and policeClear(best)>=250 end,40) end
            local expected=r.Position
            local rot=r.CFrame-r.Position
            local high=math.max(expected.Y,best.Y)+12
            h.AutoRotate=false
            for _,v in ipairs(c:GetDescendants()) do if v:IsA("BasePart") then saved[v]=v.CanCollide;v.CanCollide=false end end
            local deadline=os.clock()+90
            for _,dest in ipairs({Vector3.new(expected.X,high,expected.Z),Vector3.new(best.X,high,best.Z),best}) do
                while (expected-dest).Magnitude>.12 do
                    if not valid() or os.clock()>deadline or policeClear(best)<250 then return false,"ยกเลิกเดินทาง: จุดพักไม่ผ่านเกณฑ์" end
                    local dt=rs.Heartbeat:Wait()
                    if not valid() then return false,"ยกเลิก" end
                    if (r.Position-expected).Magnitude>9 then return false,"เกมดึงตำแหน่งกลับ" end
                    local delta=dest-expected
                    expected+=delta.Unit*math.min(delta.Magnitude,40*math.min(dt,.1))
                    r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
                    r.CFrame=CFrame.new(expected)*rot
                end
            end
            return true,{position=tostring(best),police=policeClear(best)}
        end,function(e)return tostring(e)end)
        for v,old in pairs(saved) do if v.Parent then pcall(function()v.CanCollide=old end) end end
        if h and h.Parent and auto~=nil then h.AutoRotate=auto end
        if r and r.Parent then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end
        lastResult={ok=ok and a==true,detail=if ok then b else tostring(a)}
        statusNow(if lastResult.ok then "ถึงจุดพักแล้ว" else tostring(lastResult.detail))
        busy=false
    end
    local toggle=sec:Toggle({Name="เล่นมินิเกมดิ้นและไปจุดพัก",Default=false,Callback=function(v:boolean) enabled=v;stage=if v then "รอมินิเกม" else "Idle" end})
    local conn=rs.Heartbeat:Connect(function()
        if not alive or not enabled then return end
        local role=player:GetAttribute("CuffTugRole")
        local gameMode=player:GetAttribute("CuffTugGame")
        local result=player:GetAttribute("CuffTugResult")
        if result==nil then seenResult=nil end
        if role=="thief" and gameMode=="pull" and result==nil then
            if stage~="กำลังดิ้น" then pauseWorkers();statusNow("กำลังดิ้น") end
            local m=current
            if m and cb.kind()=="cuff" and type(m.zone)=="number" and type(m.sweep)=="number" and type(m.window)=="number" and not m.dim and m.beat~=m.pressed and os.clock()-m.lastPress>=.45 and math.abs(m.zone-m.sweep)<=m.window*.32 then
                m.pressed=m.beat;m.lastPress=os.clock()
                presses+=1
                pcall(m.callback)
            end
        end
        if result=="thief" and seenResult~=result and (role=="thief" or stage=="กำลังดิ้น") then
            seenResult=result
            task.spawn(escape)
        elseif result=="officer" and stage=="กำลังดิ้น" then
            lastResult={ok=false,detail="แพ้มินิเกม"};statusNow("แพ้มินิเกม")
        end
    end)
    UI.Escape={Toggle=toggle,State=function() return {enabled=enabled,busy=busy,stage=stage,presses=presses,lastResult=lastResult,hooked=cb.show==show and cb.set==set} end}
    local function cleanup()
        if not alive then return end
        alive=false;enabled=false;conn:Disconnect()
        if cb.show==show then cb.show=oldShow end
        if cb.set==set then cb.set=oldSet end
    end
    UI.Root.AncestryChanged:Connect(function(_,parent) if parent==nil then cleanup() end end)
    local prior=UI.Destroy
    UI.Destroy=function(self:any) cleanup();prior(self) end
end

UI:AddSettingsTab()
UI:SetStatus("พร้อมใช้งาน")
UI:Toggle(true)
task.defer(function() if UI.Root.Parent then UI:Toggle(true) end end)
