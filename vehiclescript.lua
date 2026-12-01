-- Vehicle Script V1 | Vehicle Control Center
-- F8: show/hide | Backslash: launch | J: jump | F10: unload
local player = game:GetService("Players").LocalPlayer
local mouse = player:GetMouse()
local running, visible, enabled = true, true, false
local speed, power, peak = 100, 500, 0
local jumpPower = 70
local minJump, maxJump = 10, 200
local flingKey, jumpKey = 0xDC, 0x4A
local capture, captureHeld = nil, {}
local jumpRequested = false
local minSpeed, maxSpeed = 16, 500
local minPower, maxPower = 50, 1000
local x, y = 40, 160
local W, H = 360, 472
local drawings, buttons, keys = {}, {}, {}
local drag, selected, offsetX, offsetY = nil, nil, 0, 0
local lastClick, lastError, lastVehicle = false, "", ""
local actual, shownSpeed = 0, 0
local C = {
    bg=Color3.fromRGB(17,17,23),
    panel=Color3.fromRGB(25,25,35),
    border=Color3.fromRGB(43,39,57),
    purple=Color3.fromRGB(164,112,248),
    pale=Color3.fromRGB(200,165,255),
    dim=Color3.fromRGB(145,143,161),
    white=Color3.fromRGB(242,240,249),
    track=Color3.fromRGB(48,42,63),
    button=Color3.fromRGB(39,34,53),
    hover=Color3.fromRGB(59,46,85),
    green=Color3.fromRGB(110,227,163),
    shadow=Color3.fromRGB(8,8,12)
}
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
-- made by kmck
local function rounded(v) return math.floor(v+0.5) end
local function register(o,px,py)
    o.Position=Vector2.new(x+px,y+py)
    o.Visible=visible
    local d={obj=o,x=px,y=py}
    drawings[#drawings+1]=d
    return d
end
local function place(d,px,py)
    d.x,d.y=px,py
    d.obj.Position=Vector2.new(x+px,y+py)
end
local function rect(px,py,w,h,color,z,r)
    local o=Drawing.new("Square")
    o.Size=Vector2.new(w,h)
    o.Color=color
    o.Filled=true
    o.Transparency=1
    o.ZIndex=z
    if r then pcall(function() o.Corner=r end) end
    return register(o,px,py)
end
local function label(px,py,str,size,color,z,bold)
    local o=Drawing.new("Text")
    o.Text=str
    -- Size works in the previous version; FontSize is a fallback.
    local ok=pcall(function() o.Size=size end)
    if not ok then pcall(function() o.FontSize=size end) end
    pcall(function()
        if bold then o.Font=Drawing.Fonts.SystemBold
        else o.Font=Drawing.Fonts.System end
    end)
    o.Color=color
    o.Transparency=1
    o.ZIndex=z or 6
    return register(o,px,py)
end
local function inBox(mx,my,bx,by,bw,bh)
    return mx>=x+bx and mx<=x+bx+bw and my>=y+by and my<=y+by+bh
end
local function button(bx,by,bw,bh,str,action,accent)
    local base=accent and C.purple or C.button
    local b=rect(bx,by,bw,bh,base,3,7)
    local t=label(bx+bw/2,by+5,str,14,C.white,7,true)
    pcall(function() t.obj.Center=true end)
    buttons[#buttons+1]={x=bx,y=by,w=bw,h=bh,draw=b,base=base,action=action,accent=accent}
    return t
end
local function pressed(k)
    local down=iskeypressed(k)
    local edge=down and not keys[k]
    keys[k]=down
    return edge
end
local function reposition()
    for _,d in ipairs(drawings) do
        d.obj.Position=Vector2.new(x+d.x,y+d.y)
    end
end
local function setVisible(v)
    visible=v
    drag=nil
    capture=nil
    for _,d in ipairs(drawings) do d.obj.Visible=v end
end
local function setSpeed(v) speed=clamp(rounded(v),minSpeed,maxSpeed) end
local function setPower(v) power=clamp(rounded(v),minPower,maxPower) end
local launchRequested=false
local function setJump(v) jumpPower=clamp(rounded(v),minJump,maxJump) end
local keyNames={ [0xDC]="\\", [0xE2]="OEM102", [0x20]="SPACE", [0x09]="TAB", [0x0D]="ENTER", [0x08]="BACKSPACE", [0x2D]="INSERT", [0x2E]="DELETE", [0x24]="HOME", [0x23]="END", [0x21]="PGUP", [0x22]="PGDN", [0xBA]=";", [0xBB]="=", [0xBC]=",", [0xBD]="-", [0xBE]=".", [0xBF]="/", [0xC0]="`", [0xDB]="[", [0xDD]="]", [0xDE]="'" }
local keyList={}
for k=0x30,0x39 do keyNames[k]=string.char(k) end
for k=0x41,0x5A do keyNames[k]=string.char(k) end
for k=0x70,0x7B do
    if k~=0x77 and k~=0x79 then keyNames[k]="F"..tostring(k-0x6F) end
end
for k=0x60,0x69 do keyNames[k]="NUM "..tostring(k-0x60) end
for k,_ in pairs(keyNames) do keyList[#keyList+1]=k end
table.sort(keyList)
local function beginCapture(which)
    if capture==which then capture=nil; return end
    capture=which
    captureHeld={}
    for _,k in ipairs(keyList) do captureHeld[k]=iskeypressed(k) end
    captureHeld[0x1B]=iskeypressed(0x1B)
end
local function pollCapture()
    if not capture then return end
    local esc=iskeypressed(0x1B)
    if esc and not captureHeld[0x1B] then capture=nil; return end
    captureHeld[0x1B]=esc
    for _,k in ipairs(keyList) do
        local down=iskeypressed(k)
        local edge=down and not captureHeld[k]
        captureHeld[k]=down
        if edge then
            if capture=="fling" then
                if k==jumpKey then jumpKey=flingKey end
                flingKey=k
            else
                if k==flingKey then flingKey=jumpKey end
                jumpKey=k
            end
            keys[flingKey]=iskeypressed(flingKey)
            keys[jumpKey]=iskeypressed(jumpKey)
            capture=nil
            return
        end
    end
end

-- Main shell
rect(4,5,W,H,C.shadow,0,14)
rect(0,0,W,H,C.border,1,14)
rect(1,1,W-2,H-2,C.bg,2,13)
rect(16,12,4,36,C.purple,3,2)
label(30,10,"Vehicle Script V1",24,C.white,6,true)
label(31,35,"VEHICLE CONTROL CENTER",11,C.dim)
button(321,14,24,24,"-",function() setVisible(false) end)

-- made by kmck
-- Telemetry
rect(16,59,328,95,C.panel,3,9)
label(28,66,"VEHICLE TELEMETRY",11,C.dim,6,true)
local status=label(239,66,"NO VEHICLE",11,C.dim,6,true)
local speedNow=label(28,82,"0",27,C.pale,6,true)
local peakNow=label(188,82,"0",27,C.white,6,true)
label(28,113,"Current / studs/s",12,C.dim)
label(188,113,"Peak / studs/s",12,C.dim)
rect(28,137,304,5,C.track,4,2)
local meter=rect(28,137,1,5,C.purple,5,2)

-- Speed control
label(16,164,"Speed control",16,C.white,6,true)
local toggle=rect(294,162,50,24,C.track,3,12)
local toggleKnob=rect(298,166,16,16,C.dim,4,8)
local speedValue=label(298,192,"100",16,C.pale,6,true)
label(16,193,"Target speed",13,C.dim)
local function makeSlider(name,sy,lo,hi,get,set)
    local s={name=name,x=22,y=sy,w=316,lo=lo,hi=hi,get=get,set=set}
    rect(s.x,sy,s.w,7,C.track,3,4)
    s.fill=rect(s.x,sy,1,7,C.purple,4,4)
    s.knob=rect(s.x-6,sy-3,13,13,C.white,5,6)
    return s
end
local s1=makeSlider("speed",218,minSpeed,maxSpeed,function() return speed end,setSpeed)

-- Fling control
rect(16,239,328,1,C.border,3)
label(16,247,"Fling control",16,C.white,6,true)
local flingBind=button(244,244,100,26,"KEY: "..keyNames[flingKey],function() beginCapture("fling") end)
label(16,277,"Launch power",13,C.dim)
local powerValue=label(298,274,"500",16,C.pale,6,true)
local s2=makeSlider("power",301,minPower,maxPower,function() return power end,setPower)

-- Jump control
rect(16,323,328,1,C.border,3)
label(16,331,"Vehicle jump",16,C.white,6,true)
local jumpBind=button(244,328,100,26,"KEY: J",function() beginCapture("jump") end)
label(16,361,"Jump power",13,C.dim)
local jumpValue=label(298,358,"70",16,C.pale,6,true)
local s3=makeSlider("jump",385,minJump,maxJump,function() return jumpPower end,setJump)
local flingButton=button(16,405,104,28,"Launch",function() launchRequested=true end,true)
local jumpButton=button(126,405,104,28,"Jump",function() jumpRequested=true end,true)
button(236,405,108,28,"Reset",function()
    speed,power,jumpPower,enabled,peak,shownSpeed=100,500,70,false,0,0
    flingKey,jumpKey=0xDC,0x4A
    capture,drag,selected=nil,nil,nil
    launchRequested,jumpRequested=false,false
    keys[flingKey]=iskeypressed(flingKey)
    keys[jumpKey]=iskeypressed(jumpKey)
end)
local hint=label(16,450,"F8 Hide  |  F10 Unload  |  Arrows: Fine tune",11,C.dim)

local function updateSlider(s)
    local t=clamp((s.get()-s.lo)/(s.hi-s.lo),0,1)
    local w=s.w*t
    s.fill.obj.Size=Vector2.new(math.max(1,w),7)
    place(s.knob,s.x+w-6,s.y-3)
end
local function sliderInput(s,mx)
    local t=clamp((mx-x-s.x)/s.w,0,1)
    s.set(s.lo+t*(s.hi-s.lo))
end
local function updateUI(mx,my)
    speedValue.obj.Text=tostring(speed)
    powerValue.obj.Text=tostring(power)
    jumpValue.obj.Text=tostring(jumpPower)
    flingBind.obj.Text=capture=="fling" and "Press key..." or ("KEY: "..keyNames[flingKey])
    jumpBind.obj.Text=capture=="jump" and "Press key..." or ("KEY: "..keyNames[jumpKey])
    flingButton.obj.Text="Launch"
    jumpButton.obj.Text="Jump"
    hint.obj.Text=capture and "Press a key to bind  |  ESC Cancel" or "F8 Hide  |  F10 Unload  |  Arrows: Fine tune"
    speedNow.obj.Text=tostring(rounded(shownSpeed))
    peakNow.obj.Text=tostring(rounded(peak))
    toggle.obj.Color=enabled and C.purple or C.track
    toggleKnob.obj.Color=enabled and C.white or C.dim
    place(toggleKnob,enabled and 324 or 298,166)
    updateSlider(s1)
    updateSlider(s2)
    updateSlider(s3)
    local ratio=clamp(shownSpeed/math.max(speed,1),0,1)
    meter.obj.Size=Vector2.new(math.max(1,304*ratio),5)
    for _,b in ipairs(buttons) do
        local hover=visible and isrbxactive() and inBox(mx,my,b.x,b.y,b.w,b.h)
        b.draw.obj.Color=hover and (b.accent and C.pale or C.hover) or b.base
    end
end

-- Preserve the own-vehicle detection and movement approach from v1.6.
local function getVehicle()
    local char=player.Character
    if not char then return nil end
    local root=char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local crashTest=workspace:FindFirstChild("CrashTest")
    if not crashTest then return nil end
    local cars=crashTest:FindFirstChild("Cars")
    if not cars then return nil end
    local prefix=player.Name.."'s "
    for _,car in ipairs(cars:GetChildren()) do
        if string.sub(car.Name,1,#prefix)==prefix then
            local seat=car:FindFirstChild("DriverSeat")
            local hull=car:FindFirstChild("Hull")
            if seat and hull and (seat.Position-root.Position).Magnitude<=3 then
                return car,hull
            end
        end
    end
    return nil
end
local function changeVelocity(car,delta)
    local parts={}
    for _,obj in ipairs(car:GetDescendants()) do
        if obj:IsA("BasePart") then
            local ok,vel=pcall(function() return obj.AssemblyLinearVelocity end)
            if ok and vel then parts[#parts+1]={part=obj,velocity=vel} end
        end
    end
    local count=0
    for _,entry in ipairs(parts) do
        local ok=pcall(function()
            entry.part.AssemblyLinearVelocity=entry.velocity+delta
        end)
        if ok then count=count+1 end
    end
    return count
end
local function updateVehicle(launch,jump,active)
    local car,hull=getVehicle()
    if not car or not hull then
        status.obj.Text="NO VEHICLE"
        status.obj.Color=C.dim
        actual=0
        lastVehicle=""
        return
    end
    status.obj.Text="CONNECTED"
    status.obj.Color=C.green
    if lastVehicle~=car.Name then
        peak=0
        lastVehicle=car.Name
        print("[Rideables] Detected: "..car.Name)
    end
    local v=hull.AssemblyLinearVelocity
    actual=math.sqrt(v.X*v.X+v.Z*v.Z)
    peak=math.max(peak,actual)
    if launch and active then
        local count=changeVelocity(car,Vector3.new(0,power-v.Y,0))
        print("[Rideables] Launch writes: "..tostring(count))
    elseif jump and active then
        local count=changeVelocity(car,Vector3.new(0,math.max(0,jumpPower-v.Y),0))
        print("[Rideables] Jump writes: "..tostring(count))
    elseif enabled and active and actual>2 and actual<speed then
        local target=Vector3.new(v.X/actual*speed,v.Y,v.Z/actual*speed)
        changeVelocity(car,target-v)
    end
end

-- made by kmck
local physicsTick=0
print("[Vehicle Mod] Loaded | F8 / Backslash / J / F10")
while running do
    local active=isrbxactive()
    local hide=pressed(0x77)
    local unload=pressed(0x79)
    local fling=pressed(flingKey)
    local jump=pressed(jumpKey)
    local wasCapturing=capture~=nil
    if active and wasCapturing then pollCapture() end
    local left=pressed(0x25)
    local right=pressed(0x27)
    local click=ismouse1pressed()
    local mx,my=mouse.X,mouse.Y
    if active then
        if unload then running=false; break end
        if hide then setVisible(not visible) end
        if not wasCapturing and not capture then
            if fling then launchRequested=true end
            if jump then jumpRequested=true end
        end
        if visible then
            if not capture and selected and (left or right) then
                local delta=right and 1 or -1
                if selected=="speed" then setSpeed(speed+delta)
                elseif selected=="power" then setPower(power+delta)
                else setJump(jumpPower+delta) end
            end
            if click and not lastClick then
                local consumed=false
                for _,b in ipairs(buttons) do
                    if inBox(mx,my,b.x,b.y,b.w,b.h) then
                        b.action(); consumed=true; break
                    end
                end
                if not consumed then
                    if inBox(mx,my,294,162,50,24) then
                        enabled=not enabled
                    elseif inBox(mx,my,s1.x-6,s1.y-9,s1.w+12,25) then
                        drag="speed"; selected="speed"; sliderInput(s1,mx)
                    elseif inBox(mx,my,s2.x-6,s2.y-9,s2.w+12,25) then
                        drag="power"; selected="power"; sliderInput(s2,mx)
                    elseif inBox(mx,my,s3.x-6,s3.y-9,s3.w+12,25) then
                        drag="jump"; selected="jump"; sliderInput(s3,mx)
                    elseif inBox(mx,my,0,0,310,55) then
                        drag="window"; offsetX=mx-x; offsetY=my-y
                    end
                end
            end
            if click then
                if drag=="speed" then sliderInput(s1,mx)
                elseif drag=="power" then sliderInput(s2,mx)
                elseif drag=="jump" then sliderInput(s3,mx)
                elseif drag=="window" then
                    x,y=math.max(0,mx-offsetX),math.max(0,my-offsetY)
                    pcall(function()
                        local vp=workspace.CurrentCamera.ViewportSize
                        x=clamp(x,0,math.max(0,vp.X-W))
                        y=clamp(y,0,math.max(0,vp.Y-H))
                    end)
                    reposition()
                end
            else drag=nil end
        end
    else
        drag=nil
    end
    lastClick=click
    -- Poll physics about every three GUI cycles rather than on every frame.
    physicsTick=physicsTick+1
    if physicsTick>=3 or launchRequested or jumpRequested then
        local launch,jumpAction=launchRequested,jumpRequested
        launchRequested,jumpRequested=false,false
        physicsTick=0
        local ok,err=pcall(function() updateVehicle(launch,jumpAction,active) end)
        if not ok and tostring(err)~=lastError then
            lastError=tostring(err)
            print("[Vehicle] "..lastError)
        end
    end
    shownSpeed=shownSpeed+(actual-shownSpeed)*0.25
    if math.abs(actual-shownSpeed)<0.1 then shownSpeed=actual end
    if visible then updateUI(mx,my) end
    wait(0.016)
end
for _,d in ipairs(drawings) do pcall(function() d.obj:Remove() end) end
print("[Vehicle mod] Unloaded")
