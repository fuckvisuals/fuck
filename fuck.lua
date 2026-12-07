-- FUCKFREE: standalone Luau client. Uses standard Roblox client APIs only.
-- No external UI libraries, network downloads, remote hooks or watermark.
local function main()
    local Players = game:GetService('Players')
    local UIS = game:GetService('UserInputService')
    local RS = game:GetService('RunService')
    local TS = game:GetService('TweenService')
    local Lighting = game:GetService('Lighting')
    local Workspace = game:GetService('Workspace')
    local deadline = os.clock() + 12
    local player = Players.LocalPlayer
    while not player and os.clock() < deadline do task.wait(.1); player = Players.LocalPlayer end
    assert(player, 'LocalPlayer unavailable')
    local pg = player:WaitForChild('PlayerGui', 12)
    assert(pg, 'PlayerGui unavailable')
    local name = 'FUCKFREE_REWRITE'
    local old = pg:FindFirstChild(name)
    if old then old:Destroy() end
    local root = Instance.new('ScreenGui')
    root.Name = name; root.ResetOnSpawn = false; root.IgnoreGuiInset = true; root.DisplayOrder = 500
    root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; root.Parent = pg
    local C = {base=Color3.fromRGB(20,22,28), card=Color3.fromRGB(37,40,49), edge=Color3.fromRGB(95,102,120), text=Color3.fromRGB(243,245,250), muted=Color3.fromRGB(159,166,182), accent=Color3.fromRGB(190,209,249), white=Color3.new(1,1,1), black=Color3.new(0,0,0)}
    local function new(class, parent, props)
        local o=Instance.new(class)
        for k,v in pairs(props or {}) do o[k]=v end
        o.Parent=parent; return o
    end
    local function xy(x,y) return UDim2.fromOffset(x,y) end
    local function scale(x,y) return UDim2.fromScale(x,y) end
    local function frame(p,pos,size,color,alpha)
        return new('Frame',p,{Position=pos,Size=size,BackgroundColor3=color or C.base,BackgroundTransparency=alpha or 0,BorderSizePixel=0})
    end
    local function round(o,r) return new('UICorner',o,{CornerRadius=UDim.new(0,r or 12)}) end
    local function stroke(o,a) return new('UIStroke',o,{Color=C.edge,Transparency=a or .55,Thickness=1}) end
    local function text(p,s,pos,size,n,color,bold)
        return new('TextLabel',p,{Position=pos,Size=size,BackgroundTransparency=1,Text=s,TextColor3=color or C.text,TextSize=n or 13,Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
    end
    local function button(p,s,pos,size)
        local b=new('TextButton',p,{Position=pos,Size=size,BackgroundColor3=C.card,TextColor3=C.text,Text=s,TextSize=12,Font=Enum.Font.GothamMedium,BorderSizePixel=0,AutoButtonColor=true}); round(b,8); return b
    end
    local function tween(o,d,goal)
        local t=TS:Create(o,TweenInfo.new(d,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),goal); t:Play(); return t
    end
    local connections={}
    local function on(signal,cb) local c=signal:Connect(cb); connections[#connections+1]=c; return c end
    local loader=frame(root,scale(0,0),scale(1,1),Color3.fromRGB(9,10,13)); loader.ZIndex=50
    local ribbon=frame(loader,scale(-.15,.34),scale(1.3,.32),Color3.fromRGB(62,65,74),.3); ribbon.Rotation=-12; round(ribbon,90); ribbon.ZIndex=51
    local grad=new('UIGradient',ribbon,{Rotation=20,Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.5,.25),NumberSequenceKeypoint.new(1,1)})})
    local loading=frame(loader,scale(.5,.5),xy(315,205),C.base,1); loading.AnchorPoint=Vector2.new(.5,.5); loading.ZIndex=52
    local mark=frame(loading,xy(125,0),xy(65,65),C.card); round(mark,16); stroke(mark,.3); mark.ZIndex=53
    local letter=text(mark,'F',xy(0,0),scale(1,1),43,C.white,true); letter.TextXAlignment=Enum.TextXAlignment.Center; letter.ZIndex=54
    local heading=text(loading,'F U C K F R E E',xy(0,74),xy(315,34),26,C.white,true); heading.TextXAlignment=Enum.TextXAlignment.Center; heading.ZIndex=53
    local sub=text(loading,'CLIENT FOR ROBLOX',xy(0,109),xy(315,19),10,C.muted,true); sub.TextXAlignment=Enum.TextXAlignment.Center; sub.ZIndex=53
    local stage=text(loading,'Starting...',xy(0,174),xy(315,24),11,C.muted); stage.ZIndex=53
    local percent=text(loading,'0%',xy(240,133),xy(75,20),11,C.text,true); percent.TextXAlignment=Enum.TextXAlignment.Right; percent.ZIndex=53
    local lt=text(loading,'LOADING',xy(0,133),xy(120,20),10,C.muted,true); lt.ZIndex=53
    local track=frame(loading,xy(0,157),xy(315,4),C.edge,.45); round(track,4); track.ZIndex=53
    local fill=frame(track,xy(0,0),scale(0,1),C.white); round(fill,4); fill.ZIndex=54
    local function progress(p,s) stage.Text=s; percent.Text=tostring(p)..'%'; tween(fill,.24,{Size=scale(p/100,1)}); tween(ribbon,.6,{Rotation=-12+p*.06}); task.wait(.26) end
    progress(18,'Preparing interface...')
    local defs={
        {id='aim',tab='Combat',title='Aimbot',desc='Camera aim assist',key='Q',value=130,min=30,max=300,step=10,unit=' px'},
        {id='trigger',tab='Combat',title='Trigger Bot',desc='Local equipped gun activation',key='R'},
        {id='air',tab='Movement',title='Infinity Jump',desc='One normal jump per new Space press',key='V'},
        {id='speed',tab='Movement',title='WalkSpeed',desc='Local movement speed',key='X',value=20,min=16,max=40,step=2},
        {id='fov',tab='Visuals',title='Camera FOV',desc='Camera viewing angle',key='B',value=85,min=60,max=110,step=5,unit='°'},
        {id='box',tab='Visuals',title='Box ESP',desc='Player outlines',key=''},
        {id='skeleton',tab='Visuals',title='Skeleton ESP',desc='Character joints',key=''},
        {id='names',tab='Visuals',title='Name ESP',desc='Player usernames',key=''},
        {id='health',tab='Visuals',title='Health Bar',desc='Current character health',key=''},
        {id='bright',tab='Visuals',title='Fullbright',desc='Local scene lighting',key=''},
        {id='ring',tab='Visuals',title='FOV Circle',desc='Aim radius indicator',key=''},
        {id='hud',tab='HUD',title='Active Binds',desc='Show active assigned shortcuts',key='',enabled=true},
    }
    local m={}; for _,d in ipairs(defs) do d.enabled=d.enabled or false; d.mode='Toggle'; m[d.id]=d end
    local pressed={}; local function active(d) return d.enabled and (d.mode=='Toggle' or d.key=='' or pressed[d.key]==true) end
    local function keyName(k) return (k==Enum.KeyCode.LeftControl or k==Enum.KeyCode.RightControl) and 'CTRL' or k.Name end
    local function role(char)
        if not char then return nil end
        local who=Players:GetPlayerFromCharacter(char)
        local bag=who and who:FindFirstChildOfClass('Backpack')
        for _,place in ipairs({char,bag}) do
            for _,item in ipairs(place:GetChildren()) do
                if item:IsA('Tool') then
                    local n=item.Name:lower(); if n=='knife' then return 'knife' elseif n=='gun' or n=='revolver' then return 'gun' end
                end
            end
        end
    end
    local overlay=frame(root,xy(0,0),scale(1,1),C.black,1); overlay.ZIndex=1
    local circle=frame(overlay,scale(.5,.5),xy(260,260),C.black,1); circle.AnchorPoint=Vector2.new(.5,.5); round(circle,999); stroke(circle,.3).Color=C.accent; circle.Visible=false
    local hud=frame(root,xy(20,180),xy(180,36),C.base,.15); round(hud,12); stroke(hud,.55); hud.ZIndex=5; hud.Visible=false
    local ht=text(hud,'ACTIVE BINDS',xy(12,0),xy(156,32),10,C.muted,true); ht.ZIndex=6
    local hudList=frame(hud,xy(10,32),xy(160,0),C.base,1); hudList.ZIndex=6
    local window=new('CanvasGroup',root,{Size=xy(790,500),Position=scale(.5,.5),AnchorPoint=Vector2.new(.5,.5),BackgroundColor3=C.base,BackgroundTransparency=.12,BorderSizePixel=0,GroupTransparency=1,ZIndex=10}); round(window,16); stroke(window,.35)
    local sizeScale=new('UIScale',window,{Scale=.96})
    local glass=new('UIGradient',window,{Rotation=115,Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(172,181,205))})
    local header=frame(window,xy(0,0),UDim2.new(1,0,0,59),C.base,1); header.Active=true
    local logo=frame(header,xy(16,12),xy(34,34),C.card); round(logo,9); stroke(logo,.5)
    local f=text(logo,'F',xy(0,0),scale(1,1),22,C.text,true); f.TextXAlignment=Enum.TextXAlignment.Center
    text(header,'FUCKFREE',xy(61,10),xy(160,22),16,C.text,true)
    text(header,'CLIENT  /  V2',xy(61,32),xy(180,15),10,C.muted)
    local close=button(header,'×',xy(743,13),xy(34,32))
    frame(window,xy(13,58),UDim2.new(1,-26,0,1),C.edge,.65)
    local nav=frame(window,xy(10,68),xy(145,420),C.base,.25); round(nav,12)
    text(nav,'FEATURES',xy(13,6),xy(118,22),10,C.muted,true)
    local selector=frame(nav,xy(7,33),xy(131,35),C.card,.05); round(selector,8); stroke(selector,.7)
    local page=frame(window,xy(168,69),xy(610,417),C.base,1)
    local title=text(page,'Combat',xy(3,0),xy(420,31),21,C.text,true)
    local count=text(page,'',xy(445,3),xy(157,25),11,C.muted); count.TextXAlignment=Enum.TextXAlignment.Right
    local scroll=new('ScrollingFrame',page,{Position=xy(0,37),Size=xy(610,373),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=xy(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,ScrollBarImageColor3=C.edge})
    local grid=new('UIGridLayout',scroll,{CellSize=xy(294,106),CellPadding=xy(9,9),SortOrder=Enum.SortOrder.LayoutOrder})
    local pad=new('UIPadding',scroll,{PaddingLeft=UDim.new(0,3),PaddingTop=UDim.new(0,3),PaddingBottom=UDim.new(0,5)})
    local current='Combat'; local isOpen=true; local binding=nil; local transition=0; local pageVersion=0
    local blur=new('BlurEffect',Lighting,{Name='FUCKFREE_MenuBlur',Size=0})
    local status=text(window,'CTRL — toggle menu',xy(170,478),xy(590,16),10,C.muted)
    local function fit() local cam=Workspace.CurrentCamera; if cam then return math.clamp(math.min(1,(cam.ViewportSize.X-16)/790,(cam.ViewportSize.Y-16)/500),.15,1) end; return 1 end
    local function show(open)
        isOpen=open; transition=transition+1; local n=transition
        if open then window.Visible=true; sizeScale.Scale=fit()*.96 end
        tween(blur,.22,{Size=open and 12 or 0}); tween(sizeScale,.24,{Scale=fit()*(open and 1 or .96)})
        local a=tween(window,.22,{GroupTransparency=open and 0 or 1})
        a.Completed:Connect(function() if n==transition and not isOpen then window.Visible=false end end)
        if not open then binding=nil end
    end
    local function drag(o,handle)
        handle.Active=true; local origin,offset
        on(handle.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then origin=Vector2.new(i.Position.X,i.Position.Y); offset=o.Position end end)
        on(UIS.InputChanged,function(i) if origin and i.UserInputType==Enum.UserInputType.MouseMovement then local delta=Vector2.new(i.Position.X,i.Position.Y)-origin; o.Position=UDim2.new(offset.X.Scale,offset.X.Offset+delta.X,offset.Y.Scale,offset.Y.Offset+delta.Y) end end)
        on(UIS.InputEnded,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then origin=nil end end)
    end
    drag(window,header); drag(hud,ht)
    local hudSig=nil
    local function refreshHud()
        local rows={}; for _,d in ipairs(defs) do if d.id~='hud' and d.key~='' and active(d) then rows[#rows+1]=d.title..'   ['..d.key..']' end end
        local sig=table.concat(rows,'\n')..tostring(m.hud.enabled); if sig==hudSig then return end; hudSig=sig
        for _,o in ipairs(hudList:GetChildren()) do o:Destroy() end
        for i,s in ipairs(rows) do local x=text(hudList,s,xy(2,(i-1)*22),xy(156,22),11,C.text); x.ZIndex=7; x.TextTransparency=1; tween(x,.2,{TextTransparency=0}) end
        hud.Visible=m.hud.enabled and #rows>0; tween(hud,.2,{Size=xy(180,36+#rows*22)})
    end
    local function updateCount() local n=0; for _,d in ipairs(defs) do if d.tab==current and active(d) then n=n+1 end end; count.Text=tostring(n)..' ACTIVE'; refreshHud() end
    local renderPage
    local function redraw() renderPage(current,false); updateCount() end
    renderPage=function(tab,animated)
        current=tab; pageVersion=pageVersion+1
        title.Text=tab; for _,o in ipairs(scroll:GetChildren()) do if o:IsA('GuiObject') then o:Destroy() end end
        local n=0
        for _,d in ipairs(defs) do
            if d.tab==tab or tab=='Binds' then
                n=n+1; local card=frame(scroll,xy(0,0),xy(294,106),C.card,.12); round(card,11); stroke(card,.69); card.LayoutOrder=n
                if animated then card.BackgroundTransparency=1; tween(card,.25,{BackgroundTransparency=.12}) end
                text(card,d.title,xy(12,8),xy(190,21),13,C.text,true)
                text(card,d.desc,xy(12,29),xy(270,18),10,C.muted)
                local toggle=button(card,'',xy(245,10),xy(36,20)); round(toggle,12); local knob=frame(toggle,xy(3,3),xy(14,14),C.muted); round(knob,12)
                local function paint() tween(toggle,.16,{BackgroundColor3=d.enabled and C.accent or C.base}); tween(knob,.18,{Position=xy(d.enabled and 19 or 3,3),BackgroundColor3=d.enabled and C.base or C.muted}) end
                paint(); toggle.Activated:Connect(function() d.enabled=not d.enabled; paint(); updateCount() end)
                local bind=button(card,d.key~='' and d.key or 'Bind',xy(12,61),xy(70,28)); bind.Activated:Connect(function() binding=d; bind.Text='Press key'; status.Text='ESC cancel  /  Backspace clear' end)
                local mode=button(card,d.mode,xy(89,61),xy(66,28)); mode.Activated:Connect(function() d.mode=d.mode=='Toggle' and 'Hold' or 'Toggle'; mode.Text=d.mode; updateCount() end)
                if d.value then
                    local minus=button(card,'−',xy(162,61),xy(26,28)); local plus=button(card,'+',xy(256,61),xy(26,28))
                    local val=text(card,tostring(d.value)..(d.unit or ''),xy(191,61),xy(62,28),11,C.text,true); val.TextXAlignment=Enum.TextXAlignment.Center
                    local function set(v) d.value=math.clamp(v,d.min,d.max); val.Text=tostring(d.value)..(d.unit or '') end
                    minus.Activated:Connect(function() set(d.value-d.step) end); plus.Activated:Connect(function() set(d.value+d.step) end)
                end
            end
        end
        if n==0 then
            local info=frame(scroll,xy(0,0),xy(294,106),C.card,.12); round(info,11)
            text(info,'Menu settings',xy(12,12),xy(265,24),13,C.text,true)
            local reset=button(info,'Disable all',xy(12,54),xy(270,30)); reset.Activated:Connect(function() for _,d in ipairs(defs) do d.enabled=false end; m.hud.enabled=true; redraw() end)
        end
        updateCount()
    end
    local tabs={'Combat','Movement','Visuals','HUD','Binds','Settings'}
    for i,tab in ipairs(tabs) do
        local yy=33+(i-1)*39
        local b=button(nav,tab,xy(8,yy),xy(129,35)); b.BackgroundTransparency=1; b.TextXAlignment=Enum.TextXAlignment.Left; new('UIPadding',b,{PaddingLeft=UDim.new(0,14)})
        b.Activated:Connect(function() tween(selector,.23,{Position=xy(7,yy)}); renderPage(tab,true) end)
    end
    close.Activated:Connect(function() show(false) end)
    progress(48,'Building input and HUD...')
    on(UIS.InputBegan,function(i,processed)
        if i.UserInputType~=Enum.UserInputType.Keyboard then return end
        local key=keyName(i.KeyCode)
        if pressed[key] then return end; pressed[key]=true
        if binding then
            local d=binding; binding=nil
            if key~='Escape' and key~='CTRL' then d.key=key=='Backspace' and '' or key end
            status.Text='CTRL — toggle menu'; redraw(); return
        end
        if UIS:GetFocusedTextBox() then return end
        if key=='CTRL' then show(not isOpen); return end
        if processed then return end
        for _,d in ipairs(defs) do if d.key~='' and d.key==key and d.mode=='Toggle' then d.enabled=not d.enabled end end
        if key=='Space' and active(m.air) then local hum=player.Character and player.Character:FindFirstChildOfClass('Humanoid'); if hum and hum.Health>0 and hum.FloorMaterial==Enum.Material.Air then hum:ChangeState(Enum.HumanoidStateType.Jumping) end end
        updateCount(); if isOpen then redraw() end
    end)
    on(UIS.InputEnded,function(i) if i.UserInputType==Enum.UserInputType.Keyboard then pressed[keyName(i.KeyCode)]=nil; updateCount() end end)
    on(UIS.WindowFocusReleased,function() pressed={}; updateCount() end)
    local esp={}
    local bones={{'Head','UpperTorso'},{'UpperTorso','LowerTorso'},{'UpperTorso','LeftUpperArm'},{'LeftUpperArm','LeftLowerArm'},{'LeftLowerArm','LeftHand'},{'UpperTorso','RightUpperArm'},{'RightUpperArm','RightLowerArm'},{'RightLowerArm','RightHand'},{'LowerTorso','LeftUpperLeg'},{'LeftUpperLeg','LeftLowerLeg'},{'LeftLowerLeg','LeftFoot'},{'LowerTorso','RightUpperLeg'},{'RightUpperLeg','RightLowerLeg'},{'RightLowerLeg','RightFoot'},{'Head','Torso'},{'Torso','Left Arm'},{'Torso','Right Arm'},{'Torso','Left Leg'},{'Torso','Right Leg'}}
    local function makeESP(p)
        local base=frame(overlay,xy(0,0),xy(0,0),C.black,1)
        local box=frame(base,xy(0,0),xy(0,0),C.black,1); local edge=stroke(box,0); edge.Thickness=1.4
        local lbl=text(base,p.Name,xy(0,0),xy(160,17),12,C.white,true); lbl.TextXAlignment=Enum.TextXAlignment.Center; lbl.TextStrokeTransparency=.25
        local health=frame(base,xy(0,0),xy(4,0),C.black,.2); local hp=frame(health,scale(0,1),scale(1,0),Color3.fromRGB(91,225,132)); hp.AnchorPoint=Vector2.new(0,1)
        local lines={}; for i=1,#bones do local line=frame(base,xy(0,0),xy(0,1),C.white); line.AnchorPoint=Vector2.new(.5,.5); line.Visible=false; lines[i]=line end
        local e={base=base,box=box,edge=edge,label=lbl,health=health,hp=hp,lines=lines}; esp[p]=e; return e
    end
    local function clearESP(p) if esp[p] then esp[p].base:Destroy(); esp[p]=nil end end
    on(Players.PlayerRemoving,clearESP)
    local function project(cam,world) local v,visible=cam:WorldToViewportPoint(world); return Vector2.new(v.X,v.Y),visible and v.Z>0 end
    local function visiblePart(c,n) local p=c:FindFirstChild(n); return p and p:IsA('BasePart') and p or nil end
    local function draw(cam)
        local enabled=active(m.box) or active(m.skeleton) or active(m.names) or active(m.health)
        for _,p in ipairs(Players:GetPlayers()) do if p~=player then
            local e=esp[p]
            if not enabled then if e then e.base.Visible=false end
            else
                local c=p.Character; local hum=c and c:FindFirstChildOfClass('Humanoid'); local head=c and visiblePart(c,'Head'); local hrp=c and visiblePart(c,'HumanoidRootPart')
                if hum and hum.Health>0 and head and hrp then
                    e=e or makeESP(p)
                    local top,topOK=project(cam,head.Position+Vector3.new(0,.55,0)); local bot,botOK=project(cam,hrp.Position-Vector3.new(0,3,0)); local center,centerOK=project(cam,hrp.Position)
                    e.base.Visible=centerOK and (topOK or botOK)
                    if e.base.Visible then
                        local height=math.clamp(math.abs(bot.Y-top.Y),12,1000); local width=math.clamp(height*.52,8,450); local y=math.min(top.Y,bot.Y)
                        local r=role(c); local color=r=='knife' and Color3.fromRGB(247,115,119) or r=='gun' and Color3.fromRGB(114,185,255) or C.white
                        e.box.Visible=active(m.box); e.box.Position=xy(center.X-width/2,y); e.box.Size=xy(width,height); e.edge.Color=color
                        e.label.Visible=active(m.names); e.label.TextColor3=color; e.label.Position=xy(center.X-80,y-18)
                        e.health.Visible=active(m.health); e.health.Position=xy(center.X-width/2-7,y); e.health.Size=xy(4,height); e.hp.Size=scale(1,math.clamp(hum.Health/math.max(1,hum.MaxHealth),0,1))
                        for i,b in ipairs(bones) do local line=e.lines[i]; local a=visiblePart(c,b[1]); local z=visiblePart(c,b[2]); line.Visible=false; if active(m.skeleton) and a and z then local u,uOK=project(cam,a.Position); local v,vOK=project(cam,z.Position); if uOK and vOK then local d=v-u; line.Position=xy((u.X+v.X)/2,(u.Y+v.Y)/2); line.Size=xy(d.Magnitude,1.5); line.Rotation=math.deg(math.atan2(d.Y,d.X)); line.BackgroundColor3=color; line.Visible=true end end end
                    end
                elseif e then e.base.Visible=false end
            end
        end end
    end
    local originalHum,originalSpeed,originalCam,originalFov=nil,nil,nil,nil
    local lightBackup={Brightness=Lighting.Brightness,Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient}; local brightOn=false
    local function restore()
        if originalHum and originalHum.Parent and originalSpeed then originalHum.WalkSpeed=originalSpeed end
        if originalCam and originalCam.Parent and originalFov then originalCam.FieldOfView=originalFov end
        if brightOn then for k,v in pairs(lightBackup) do Lighting[k]=v end; brightOn=false end
    end
    local function updateWorld()
        local cam=Workspace.CurrentCamera; local c=player.Character; local h=c and c:FindFirstChildOfClass('Humanoid')
        if h~=originalHum then if originalHum and originalHum.Parent and originalSpeed then originalHum.WalkSpeed=originalSpeed end; originalHum=h; originalSpeed=h and h.WalkSpeed end
        if h then if active(m.speed) then h.WalkSpeed=m.speed.value elseif originalSpeed and h.WalkSpeed==m.speed.value then h.WalkSpeed=originalSpeed else originalSpeed=h.WalkSpeed end end
        if cam~=originalCam then originalCam=cam; originalFov=cam and cam.FieldOfView end
        if cam then if active(m.fov) then cam.FieldOfView=m.fov.value elseif originalFov and cam.FieldOfView==m.fov.value then cam.FieldOfView=originalFov else originalFov=cam.FieldOfView end end
        if active(m.bright) and not brightOn then for k in pairs(lightBackup) do lightBackup[k]=Lighting[k] end; Lighting.Brightness=3; Lighting.Ambient=Color3.fromRGB(185,185,185); Lighting.OutdoorAmbient=Lighting.Ambient; brightOn=true elseif not active(m.bright) and brightOn then for k,v in pairs(lightBackup) do Lighting[k]=v end; brightOn=false end
    end
    local function ray(cam,px)
        local r=cam:ViewportPointToRay(px.X,px.Y); local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; if player.Character then params.FilterDescendantsInstances={player.Character} end; return Workspace:Raycast(r.Origin,r.Direction*1000,params)
    end
    local function target(cam,center)
        local result,best=nil,m.aim.value
        for _,p in ipairs(Players:GetPlayers()) do if p~=player then local c=p.Character; local h=c and c:FindFirstChildOfClass('Humanoid'); local part=c and visiblePart(c,'Head'); if h and h.Health>0 and part then local v,ok=project(cam,part.Position); local d=(v-center).Magnitude; if ok and d<best then local hit=ray(cam,v); if hit and hit.Instance:IsDescendantOf(c) then best=d; result=part end end end end end
        return result
    end
    local lastFire=0; local lastDraw=0
    local gunNames={gun=true,revolver=true}
    on(RS.RenderStepped,function(dt)
        local cam=Workspace.CurrentCamera; if not cam then return end
        local center=cam.ViewportSize/2; circle.Position=xy(center.X,center.Y); circle.Size=xy(m.aim.value*2,m.aim.value*2); circle.Visible=active(m.ring)
        if not isOpen and not UIS:GetFocusedTextBox() then
            if active(m.aim) then local part=target(cam,center); if part then cam.CFrame=cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position,part.Position),math.clamp(dt*9,0,1)) end end
            if active(m.trigger) and os.clock()-lastFire>.4 then
                local c=player.Character; local tool=c and c:FindFirstChildOfClass('Tool')
                if tool and gunNames[tool.Name:lower()] then local hit=ray(cam,center); local model=hit and hit.Instance:FindFirstAncestorOfClass('Model'); local who=model and Players:GetPlayerFromCharacter(model); if who and who~=player and role(model)=='knife' then lastFire=os.clock(); tool:Activate() end end
            end
        end
        if os.clock()-lastDraw>.06 then lastDraw=os.clock(); draw(cam); updateWorld() end
    end)
    root.Destroying:Connect(function() for _,c in ipairs(connections) do c:Disconnect() end; restore(); blur:Destroy() end)
    progress(84,'Connecting modules...'); renderPage('Combat',false); show(true); progress(100,'Ready — CTRL opens the menu')
    loader:Destroy(); print('[FUCKFREE] interface initialized')
end
local ok,err=xpcall(main,function(e) return tostring(e) end)
if not ok then warn('[FUCKFREE] Startup error: '..err) end
