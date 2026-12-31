local function S(n) return game:GetService(n) end
local PFS,RunService,VIM,PPS,RS = S"PathfindingService",S"RunService",S"VirtualInputManager",S"ProximityPromptService",S"ReplicatedStorage"
local player,C,V3 = S"Players".LocalPlayer,Color3.fromRGB,Vector3.new
local CFG = { WalkSpeed=24, GlideSpeed=16, PathRadius=4, TpDist=20, ArriveDist=3.4, WpDist=4.2, DotSpacing=4.5, PathShowDelay=0.6, RespawnDelay=1.2, PinkColor=C(0,0,0), LineColor=C(60,170,255),
	Box2Cd=0.25, DropCd=0.25, DropMin=1.2, DropGone=0.35, DropDone=0.05, DropMax=6, DepAmt=200, BankTh=2000, NoMoneyTimeout=120, AtmPos=V3(-318.6,12.6,-83.7),
	Dollies={{name="Basic dolly",key="diablito",price=1500,counter=3,pos=V3(-319.7,12.9,-129.8),match={"basicdolly","diablito"},on=true}}, LvBoxes={{45,5},{30,4},{15,3},{5,2},{1,1}}, JobHolds=1, JobHoldsFirst=1,
	Aprons={{name="Pro apron",key="delantal_pro",price=1000,counter=3,pos=V3(-319.7,12.9,-129.8),match={"proapron","delantalpro","apron","delantal"},on=true}}, -- คำค้นกว้างขึ้น กันชื่อจริงในเกมสะกดไม่ตรงเป๊ะ
	StartPos=V3(66.4,12,-235),
	-- กาแฟ: จุด 1, จุด 2 (สมัครงาน), จุด 3 (ชง)
	CfStart=V3(-322,13,82), CfJob=V3(-306,13,117), CfBrew=V3(-294,13,84),
	-- จุดส่ง: การจับคู่หมุดกับชื่อโซนเป็นการเดา แก้ตัวเลขได้
	CfZones={ {key="table",pins={V3(-261,13,72),V3(-269,13,72)}}, {key="counter",pins={V3(-286,13,80),V3(-290,13,117)}},
		{key="patio",pins={V3(-238,13,108),V3(-225,13,112),V3(-225,13,104),V3(-226,13,72),V3(-239,13,69)}},
		{key="drive",pins={V3(-261,13,113),V3(-266,13,113),V3(-255,13,113)}} },
	JobPos=V3(60.5,12.3,-216.2), BankPos1=V3(65.9,12,-233.6), BankPos2=V3(58.8,12,-153.7), Box1Pos=V3(82.6,12.3,-212.9), Box2Pos=V3(98.8,12.4,-213.7),
	CarryModes = {{name="มือถือกล่อง",pos="Box1Pos",count=1},{name="รถเข็นกล่อง",pos="Box1Pos"},{name="รถเข็นลัง",pos="Box2Pos"}},
	DropSpots = {V3(107,12.3,-185),V3(100.1,12.3,-184.7),V3(120,12.3,-186),V3(114,12.3,-185),V3(93.2,12.3,-185.1),V3(62,12.3,-192),V3(79,12.3,-184),V3(86,12.3,-185)} }
local trail = workspace:FindFirstChild("PinkTrailDots") or Instance.new("Folder"); trail.Name, trail.Parent = "PinkTrailDots", workspace
local running,advancing,boxMode,tapMode,minimized,needRestart,pathing,forceJob,holdBusy = false,false,1,true,false,false,false,false,false
local state,targetPos,waypoints,wpIdx,dropIdx = "IDLE",nil,{},2,1
local stuckT,lastPos,lastPress,boxPressCount,lastScan,lastDropPos,moveAt,pathToken = 0,nil,0,0,0,nil,0,0
local arrivedDrop,dropDoneAt,goneSince,dropSawPrompt,dropFromShelf = nil,nil,nil,nil,false,false
local boxesHeld,peakSeen,extraTries,jobTries = 0,0,0,0
local jobNeed = 1
local sprintOn,shiftDown = true,false
local glideOn,autoRespawn = true,true
local AF = {ver="v30d",grads={},mg={AutoOnUI=true,UseKeyE=true,FallbackDelay=1.42,MinRingWait=0.90,PerfectMin=0.88,PerfectMax=1.03,Cooldown=1.2,TapHold=0.02},openPath=true,tpGuard=true,lastFrame=nil,lastTp=0,moneyChecked=false,logo="rbxassetid://117252142987641"}
local wantBank,bankAuto,bankBusy,bankCooldown,money,lastMoney,moneyAt,jobCache,jobAt = false,false,false,0,0,0,tick(),false,0
local doors,prompts,origHold = {},{},{}
local bought,detectWorks,tradeBusy,buyTries,dollyTarget,ownSrc,dAt,dNeed,shopReturn = {},{},false,0,nil,"",0,nil,"GO_JOB"
local function flat(a,b) return (V3(a.X,0,a.Z)-V3(b.X,0,b.Z)).Magnitude end
local function boxPos() return CFG[CFG.CarryModes[boxMode].pos] end
local function instPos(i)
if i and i:IsA("BasePart") then return i.Position elseif i and i:IsA("Attachment") then return i.WorldPosition
elseif i and i:IsA("Model") then local bp=i.PrimaryPart or i:FindFirstChildWhichIsA("BasePart",true); return bp and bp.Position end
end
local function isJobPrompt(pr) local p=pr and instPos(pr.Parent); return p and ((p-CFG.JobPos).Magnitude<10 or (p-CFG.BankPos2).Magnitude<10) end
local function getChar()
	local c=player.Character; local hrp,hum=c and c:FindFirstChild("HumanoidRootPart"),c and c:FindFirstChildOfClass("Humanoid")
	return (hrp and hum and hum.Health>0) and c or nil,hrp,hum
end
local function isBox(s) s=s:lower(); return s:find("box") or s:find("crate") or s:find("package") or s:find("กล่อง") or s:find("ลัง") end
local function countCarried()
local c,n = player.Character,0; if not c then return 0 end
for _,d in ipairs(c:GetDescendants()) do if (d:IsA("Tool") or d:IsA("Model") or d:IsA("BasePart")) and isBox(d.Name) then
	local p=d.Parent; while p~=c and not isBox(p.Name) do p=p.Parent end; if p==c then n+=1 end end end
return n
end
local function shown(d) local p=d; while p and not p:IsA("PlayerGui") do
	if (p:IsA("GuiObject") and not p.Visible) or (p:IsA("ScreenGui") and not p.Enabled) then return false end; p=p.Parent end; return true end
local lvCache,lvAt
local function clean(t) return (tostring(t):gsub("<[^>]+>",""):lower()) end
local function overhead()
	local c=player.Character; if not c then return false end
	local function scan(root)
		for _,d in ipairs(root:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				local t=clean(d.Text)
				if t:find("stocker",1,true) or t:find("stacker",1,true) then return true,tonumber(t:match("lv%.?%s*(%d+)")) end
			end
		end
	end
	local ok,lv=scan(c); if ok then return ok,lv end
	for _,g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("BillboardGui") and g.Adornee and g.Adornee:IsDescendantOf(c) then
			ok,lv=scan(g); if ok then return ok,lv end
		end
	end
	return false
end
local function hasJob(force)
	if not force and tick()-jobAt<0.4 then return jobCache end
	jobAt,jobCache = tick(),false
	local ok,lv=overhead()
	if lv then lvCache,lvAt=lv,tick() end
	jobCache = false
	if not jobCache then for _,d in ipairs(player.PlayerGui:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and not d:FindFirstAncestor("HoodSideAutoFarmUI") then
			local t=d.Text:lower()
			if (t:find("quit job",1,true) or t:find("เลิกงาน",1,true) or (tick()-lastPress<6 and t:find("นำกล่องจาก",1,true))) and shown(d) then jobCache=true; break end
		end end end
	return jobCache
end
local function bodyParts()
	local c,list=player.Character,{}; if not c then return list end
	for _,d in ipairs(c:GetDescendants()) do
		if (d:IsA("BasePart") or d:IsA("Model")) and not d:FindFirstAncestorOfClass("Tool") and not d:FindFirstAncestorOfClass("Accessory") then list[#list+1]=d end
	end
	return list
end
local function carried()
	local n=countCarried(); if n>0 then return n end
	if not AF.base or AF.baseChar~=player.Character then return 0 end
	for _,d in ipairs(bodyParts()) do if not AF.base[d] then n+=1 end end
	return math.min(n,1) -- กล่องอาจมีหลายชิ้นส่วน นับได้แค่ว่า "มี"
end
local function getLevel() -- อ่านเลเวลยกกล่องจากป้ายบนหัวตัวเองเท่านั้น
	if lvAt and tick()-lvAt<2 then return lvCache end; lvAt=tick()
	local c=player.Character; if not c then return lvCache end
	local roots={c}
	for _,g in ipairs(player.PlayerGui:GetChildren()) do if g:IsA("BillboardGui") and g.Adornee and g.Adornee:IsDescendantOf(c) then table.insert(roots,g) end end
	local job,other
	for _,r in ipairs(roots) do for _,d in ipairs(r:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t=d.Text:gsub("<[^>]->",""):lower()
			local n=tonumber(t:match("lv%.?%s*(%d+)") or t:match("level%s*(%d+)") or t:match("เลเวล%s*(%d+)") or t:match("เวล%s*(%d+)"))
			if n and not (t:find("barista",1,true) or t:find("coffee",1,true) or t:find("กาแฟ",1,true)) then
				if t:find("stocker",1,true) or t:find("stacker",1,true) or t:find("เติมสินค้า",1,true) then job=n else other=other or n end
			end
		end
	end end
	lvCache=job or other or lvCache; return lvCache
end
local function wantBoxes()
local m=CFG.CarryModes[boxMode]; if m.count then return m.count end
for _,e in ipairs(CFG.LvBoxes) do if (getLevel() or 1)>=e[1] then return e[2] end end; return 1
end
local function reqServer(a) pcall(function() RS.Remotes.Request:InvokeServer(unpack(a)) end) end
local function getMoney()
	local best,bestX
	for _,d in ipairs(player.PlayerGui:GetDescendants()) do if d:IsA("TextLabel") and d.Visible then
		local s=d.Text:match("^%s*%$%s*([%d,%.]+)%s*$")
		if s and d.AbsolutePosition.Y<120 and d.AbsolutePosition.X>(bestX or -1) then bestX,best=d.AbsolutePosition.X,tonumber((s:gsub(",",""))) end end end
	return best
end
local function isDoorLeaf(p)
	if not p:IsA("BasePart") or p:IsDescendantOf(trail) or (player.Character and p:IsDescendantOf(player.Character)) or math.max(p.Size.X,p.Size.Y,p.Size.Z)>18 then return false end
	local n,pn = p.Name:lower(), p.Parent and p.Parent.Name:lower() or ""
	if n:find("frame") or n:find("wall") or n:find("วงกบ") then return false end
	return n:find("door") or pn:find("door") or n:find("ประตู") or pn:find("ประตู") or p:FindFirstChildOfClass("HingeConstraint") or (p.Parent and p.Parent:FindFirstChildOfClass("HingeConstraint"))
end
local function applyDoorPass(p)
	p.CanCollide,p.CanTouch = false,false
	if not p:FindFirstChild("PassMod") then local m=Instance.new("PathfindingModifier"); m.Name,m.PassThrough,m.Parent="PassMod",true,p end
end
local function setHold(pr) pcall(function() pr.HoldDuration=((running or tapMode) and not isJobPrompt(pr)) and 0 or (origHold[pr] or 0.5) end) end
local function applyHold() for i=#prompts,1,-1 do local pr=prompts[i]
if pr.Parent then setHold(pr) else origHold[pr]=nil; table.remove(prompts,i) end end end
local function track(d)
	if d:IsA("ProximityPrompt") then
		if table.find(prompts,d) then return end; table.insert(prompts,d)
		local ok,v=pcall(function() return d.HoldDuration end); origHold[d]= ok and v or 0.5; setHold(d)
	elseif isDoorLeaf(d) then table.insert(doors,d); if running then applyDoorPass(d) end end
end
for _,d in ipairs(workspace:GetDescendants()) do track(d) end
workspace.DescendantAdded:Connect(track)
PPS.PromptShown:Connect(function(pr) if running or tapMode then setHold(pr) end end)
local function findPrompt(pPos,tPos,rad)
local best,bestD
for _,pr in ipairs(prompts) do local pp=pr.Parent and pr.Enabled and pr:IsDescendantOf(workspace) and instPos(pr.Parent)
	if pp then local dp,m=(pp-pPos).Magnitude,pr.MaxActivationDistance
		if dp<=math.max(m+8,20) and (pp-tPos).Magnitude<=math.max(m+14,rad) and dp<(bestD or math.huge) then best,bestD=pr,dp end end
end
return best
end
local function press(pr,hold)
	local kc=(pr and pr.KeyboardKeyCode~=Enum.KeyCode.Unknown) and pr.KeyboardKeyCode or Enum.KeyCode.E
	if pr then pcall(function() pr.HoldDuration=hold or 0; pr:InputHoldBegin() end) end
	VIM:SendKeyEvent(true,kc,false,game)
	task.delay(hold and hold+0.25 or 0.08,function() if pr then pcall(function() pr:InputHoldEnd() end) end; VIM:SendKeyEvent(false,kc,false,game) end)
end
local function pressE(pr,cd) if tick()-lastPress<cd then return false end; lastPress=tick(); press(pr); return true end
local function holdPrompt(pr)
	if holdBusy then return end; holdBusy=true
	local hd=(origHold[pr] or 0)>0 and origHold[pr] or 0.5
	press(pr,hd); task.delay(hd+0.25,function() holdBusy=false end)
end
local dropPrompt
local dropKeys={"place","put","drop","stock","shelf","deposit","unload","วาง","ใส่","ชั้น"}
local function labelActive(d)
	local p=d
	while p and p~=game do
		if p:IsA("GuiObject") and not p.Visible then return false end
		if p:IsA("LayerCollector") and not p.Enabled then return false end
		p=p.Parent
	end
	return d.TextTransparency<0.95
end
local function dropText(pr)
	local t=((pr.ActionText or "").." "..(pr.ObjectText or "")):lower()
	for _,k in ipairs(dropKeys) do if t:find(k,1,true) then return true end end
	return false
end
-- หา ProximityPrompt ของชั้นที่เกมทำเครื่องหมายไว้ (จุดวางจริง ไม่ใช่แค่ป้ายลอย)
local function snapPrompt(root,pos)
	local best,bd
	local function consider(pr)
		if pr.Enabled and pr.Parent and pr:IsDescendantOf(workspace) and not isJobPrompt(pr) then
			local pp=instPos(pr.Parent)
			if pp then local d=(pp-pos).Magnitude; if d<=16 and d<(bd or math.huge) then best,bd=pr,d end end
		end
	end
	local m=root and (root:IsA("Model") and root or root:FindFirstAncestorOfClass("Model"))
	for _=1,3 do
		if not m then break end
		for _,pr in ipairs(prompts) do if pr:IsDescendantOf(m) then consider(pr) end end
		if best then return best end
		m=m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	for _,pr in ipairs(prompts) do if dropText(pr) then consider(pr) end end
	return best
end
local function findDropPrompt(pPos,tPos)
	local best,bestD
	for _,pr in ipairs(prompts) do
		local pp=pr.Parent and pr.Enabled and pr:IsDescendantOf(workspace) and instPos(pr.Parent)
		if pp and (pp-pPos).Magnitude<=math.max(pr.MaxActivationDistance+8,20) then
			local dt=(pp-tPos).Magnitude
			if dt<=math.max(pr.MaxActivationDistance+14,30) and dt<(bestD or math.huge) then best,bestD=pr,dt end
		end
	end
	return best
end
local function knownSpots()
	local t={CFG.Box1Pos,CFG.Box2Pos,CFG.JobPos,CFG.BankPos1,CFG.BankPos2,CFG.AtmPos}
	for _,d in ipairs(CFG.Dollies) do if d.pos then t[#t+1]=d.pos end end
	return t
end
-- ป้ายที่เกมแปะไว้ (BillboardGui ที่เปิดอยู่ และไม่ใช่ป้ายชื่อบนตัวคน)
local function markers()
	local out,known={},knownSpots()
	local function add(bg)
		if not bg.Enabled then return end
		local root=bg.Adornee or bg.Parent; local pos=root and instPos(root); if not pos then return end
		local mdl=root:IsA("Model") and root or root:FindFirstAncestorOfClass("Model")
		if mdl and mdl:FindFirstChildOfClass("Humanoid") then return end
		local txt=""
		for _,t in ipairs(bg:GetDescendants()) do
			if (t:IsA("TextLabel") or t:IsA("TextButton")) and t.Text~="" and labelActive(t) then txt=txt.." "..clean(t.Text) end
		end
		if txt=="" then return end
		if not (txt:find("shelf",1,true) or txt:find("ชั้นวาง",1,true)) then for _,k in ipairs(known) do if (pos-k).Magnitude<=12 then return end end end
		out[#out+1]={bg=bg,root=root,pos=pos,text=txt}
	end
	for _,d in ipairs(workspace:GetDescendants()) do if d:IsA("BillboardGui") then add(d) end end
	for _,g in ipairs(player.PlayerGui:GetChildren()) do if g:IsA("BillboardGui") and g.Adornee then add(g) end end
	return out
end
local badWords={"storeroom","store room","bank","atm","dolly","job"}
local function dropRank(text,carrying)
	if text:find("shelf",1,true) or text:find("shelves",1,true) or text:find("ชั้นวาง",1,true) then return 1 end
	for _,w in ipairs(badWords) do if text:find(w,1,true) then return nil end end
	for _,k in ipairs({"stock","place","deliver","วาง","ส่งของ","ส่งกล่อง"}) do if text:find(k,1,true) then return 2 end end
	if carrying and text:find("%d+%s*m%f[%A]") then return 3 end
end
local lastLogKey
local function findShelf(pPos,allowNear)
	local best,bestS,bestPr,bestInfo
	local carrying=countCarried()>0
	for _,m in ipairs(markers()) do
		local rk=dropRank(m.text,carrying)
		if rk then
			local pr=snapPrompt(m.root,m.pos)
			local tpos=(pr and instPos(pr.Parent)) or m.pos
			local dd=(tpos-pPos).Magnitude
			if true then -- ป้ายที่เกมปักคือคำตอบ ไม่ตัดออก
				local live=pr and dropText(pr)
				local sc=rk*10000+(live and 0 or 3000)+dd
				if not bestS or sc<bestS then best,bestS,bestPr,bestInfo=tpos,sc,pr,{rank=rk,text=m.text,bg=m.bg,pr=pr} end
			end
		end
	end
	if bestInfo and lastLogKey~=bestInfo.bg then
		lastLogKey=bestInfo.bg
		warn(("[AF] drop target rank%d '%s' bg=%s prompt=%s"):format(bestInfo.rank,bestInfo.text,bestInfo.bg:GetFullName(),
			bestInfo.pr and (bestInfo.pr:GetFullName().." ["..bestInfo.pr.ActionText.."/"..bestInfo.pr.ObjectText.."]") or "none"))
	end
	return best and V3(best.X,pPos.Y,best.Z), bestPr
end
-- รายงานสิ่งที่สคริปเห็นรอบตัว (ปุ่มคัดลอกใน UI)
local function dropReport()
	local _,hrp=getChar(); local pp=hrp and hrp.Position or V3(0,0,0)
	local L={"[AF REPORT] carrying="..countCarried().." state="..tostring(state).." target="..tostring(targetPos)}
	local ms=markers(); table.sort(ms,function(a,b) return (a.pos-pp).Magnitude<(b.pos-pp).Magnitude end)
	for i=1,math.min(#ms,12) do local m=ms[i]
		L[#L+1]=("M%d %.0fm rank=%s '%s' bg=%s root=%s"):format(i,(m.pos-pp).Magnitude,tostring(dropRank(m.text,true)),m.text,m.bg:GetFullName(),m.root:GetFullName())
	end
	local ps={}
	for _,pr in ipairs(prompts) do local pos=pr.Parent and pr:IsDescendantOf(workspace) and instPos(pr.Parent); if pos then ps[#ps+1]={pr=pr,d=(pos-pp).Magnitude} end end
	table.sort(ps,function(a,b) return a.d<b.d end)
	for i=1,math.min(#ps,10) do local e=ps[i]
		L[#L+1]=("P%d %.0fm en=%s hold=%s '%s'/'%s' %s"):format(i,e.d,tostring(e.pr.Enabled),tostring(origHold[e.pr] or e.pr.HoldDuration),e.pr.ActionText,e.pr.ObjectText,e.pr:GetFullName())
	end
	return table.concat(L,"\n")
end
local function drawDots(sPos,wps) -- ลูกศรสีเหลืองติดพื้น
	trail:ClearAllChildren()
	local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances={trail,player.Character}
	local function chevron(p,dir)
		local hit=workspace:Raycast(p+V3(0,2,0),V3(0,-12,0),rp)
		local at=V3(p.X,(hit and hit.Position.Y or p.Y-2.8)+0.06,p.Z)
		local side=V3(-dir.Z,0,dir.X)
		for _,k in ipairs({-1,1}) do
			local tip,tail=at+dir*0.6,at-dir*0.4+side*(0.8*k)
			local a=Instance.new("Part"); a.Material,a.Color,a.Size=Enum.Material.Neon,Color3.fromRGB(255,210,0),V3(0.3,0.08,(tip-tail).Magnitude+0.15)
			a.CFrame,a.Anchored,a.CanCollide,a.CanTouch,a.CanQuery,a.CastShadow,a.Parent=CFrame.lookAt((tip+tail)/2,tip),true,false,false,false,false,trail
		end
	end
	local prev,left=sPos,2
	for _,wp in ipairs(wps) do
		local v=(wp.Position-prev)*V3(1,0,1); local len=v.Magnitude
		if len>0.1 then
			local t=left
			while t<=len do chevron(prev:Lerp(wp.Position,t/len),v.Unit); t+=3 end
			left=t-len
		end
		prev=wp.Position
	end
end
-- เคลื่อนที่: โหมดลอย = ไถ HumanoidRootPart ไปตามพื้นด้วย CFrame ตัวละครยืนท่านิ่ง ไม่ก้าวเดิน
local function moveTo(hrp,hum,dest,dt,keepFace,stopAt)
	if not glideOn then hum:MoveTo(dest); return end
	local pos=hrp.Position
	local d=V3(dest.X-pos.X,0,dest.Z-pos.Z); local m=d.Magnitude
	if m<=(stopAt or 0.05) then return end
	dt=math.min(dt or 0.016,0.1)
	local sp=CFG.GlideSpeed -- ความเร็วโหมดลอย ปรับได้ในหมวด "เคลื่อนที่"
	local dir=d.Unit; local np=pos+dir*math.min(m,sp*dt)
	local rot=hrp.CFrame.Rotation
	if not keepFace then rot=rot:Lerp(CFrame.lookAt(np,np+dir).Rotation,math.min(1,dt*14)) end
	hrp.CFrame=CFrame.new(np)*rot
	local v=hrp.AssemblyLinearVelocity; hrp.AssemblyLinearVelocity=V3(0,v.Y,0)
end
local backing,backoff=false,nil
-- ===== หาเส้นทางโล่ง: ดันจุดทางเดินออกจากกำแพง/ขอบ ให้ไปอยู่กลางทาง =====
local widenPath
do
local rpOpen=RaycastParams.new(); rpOpen.FilterType=Enum.RaycastFilterType.Exclude; rpOpen.RespectCanCollide=true
local DIRS={}; for i=0,7 do local a=i*math.pi/4; DIRS[#DIRS+1]=V3(math.cos(a),0,math.sin(a)) end
local UP3,DOWN10 = V3(0,3,0),V3(0,-10,0)
local function isChar(inst) local m=inst and inst.Parent; return m and m:FindFirstChildOfClass("Humanoid") end
-- แรงผลักออกจากกำแพงรอบตัว + หลีกขอบหน้าผา/พื้นที่ไม่มีพื้น
local function clearancePush(p,R)
	local push=V3(0,0,0); local o=p+V3(0,2.5,0)
	for _,d in ipairs(DIRS) do
		local hit=workspace:Raycast(o,d*R,rpOpen)
		if hit and not isChar(hit.Instance) then push-=d*(R-(hit.Position-o).Magnitude) end
		local q=p+d*(R*0.6)
		local g=workspace:Raycast(q+UP3,DOWN10,rpOpen)
		if not g or math.abs(g.Position.Y-p.Y)>3 then push-=d*(R*0.6) end
	end
	return push
end
local function seg(a,b) -- true = ทางตรงระหว่างสองจุดโล่ง
	local o=V3(0,2.5,0); local d=(b+o)-(a+o)
	return d.Magnitude<0.1 or workspace:Raycast(a+o,d,rpOpen)==nil
end
local function clearLine(a,b)
	local d=b-a; local len=d.Magnitude; if len<0.5 then return true end
	local dir=d.Unit; local side=dir:Cross(V3(0,1,0)); side=side.Magnitude>0.01 and side.Unit*1.6 or V3(1.6,0,0)
	for _,h in ipairs({1.2,3.6}) do
		for _,sd in ipairs({V3(0,0,0),side,-side}) do
			local o=V3(0,h,0)+sd
			local hit=workspace:Raycast(a+o,d,rpOpen)
			if hit and not isChar(hit.Instance) then return false end
		end
	end
	local n=math.max(1,math.floor(len/2.5))
	for k=1,n do -- พื้นต้องต่อเนื่อง ไม่มีบันได/หลุม/ขอบระหว่างทาง
		local p=a+d*(k/n)
		local g=workspace:Raycast(p+V3(0,3,0),V3(0,-10,0),rpOpen)
		if not g or math.abs(g.Position.Y-p.Y)>1.2 then return false end
	end
	return true
end
function AF.smoothPath(wps)
	if #wps<3 then return wps end
	rpOpen.FilterDescendantsInstances={player.Character,trail}
	local out={wps[1]}; local i=1
	while i<#wps do
		local j=math.min(#wps,i+14)
		while j>i+1 do
			local ok=true
			for k=i+1,j-1 do if wps[k].Action==Enum.PathWaypointAction.Jump then ok=false; break end end
			if ok and clearLine(wps[i].Position,wps[j].Position) then break end
			j-=1
		end
		out[#out+1]=wps[j]; i=j
	end
	return out
end
function widenPath(wps)
	if not AF.openPath or #wps<3 then return wps end
	rpOpen.FilterDescendantsInstances={player.Character,trail}
	local R=CFG.PathRadius+2
	local prev=wps[1].Position
	for i=2,#wps-1 do
		local w=wps[i]; local p=w.Position
		if w.Action==Enum.PathWaypointAction.Walk then
			local np=p
			for _=1,2 do
				local push=clearancePush(np,R)
				if push.Magnitude<0.3 then break end
				if push.Magnitude>R then push=push.Unit*R end
				np=np+push*0.5
			end
			if (np-p).Magnitude>0.3 then
				local g=workspace:Raycast(np+UP3,DOWN10,rpOpen)
				if g and math.abs(g.Position.Y-p.Y)<1.5 then
					np=V3(np.X,p.Y,np.Z)
					if seg(prev,np) and seg(np,wps[i+1].Position) then wps[i]=PathWaypoint.new(np,w.Action); p=np end
				end
			end
		end
		prev=p
	end
	return wps
end
end
do -- เส้นทางพิเศษของฟาร์มกาแฟ: เดินผ่านประตู + หลบโต๊ะ/เก้าอี้/ร่ม
local UP=V3(0,1,0)
local function wp(p) return PathWaypoint.new(p,Enum.PathWaypointAction.Walk) end
local doorTries=0
local function doorRoute(from,goal)
	doorTries+=1; if doorTries>3 then return nil end -- ติดหลายรอบ ให้ใช้ Pathfinding ปกติ
	local best,bs
	for _,p in ipairs(doors) do
		if p.Parent and flat(p.Position,CFG.CfStart)<=28 and math.abs(p.Position.Y-CFG.CfStart.Y)<10 then
			local s=flat(p.Position,CFG.CfStart)+flat(p.Position,goal)
			if not bs or s<bs then best,bs=p,s end
		end
	end
	if not best then return {wp(goal)} end
	local n=best.Size.X<best.Size.Z and best.CFrame.RightVector or best.CFrame.LookVector
	n=V3(n.X,0,n.Z).Unit
	local c=V3(best.Position.X,from.Y,best.Position.Z)
	if n:Dot(goal-c)<0 then n=-n end
	if n:Dot(from-c)>-0.5 then return {wp(goal)} end -- ผ่านประตูมาแล้ว
	return {wp(c-n*3),wp(c+n*3),wp(goal)}
end
local shade={}
-- ร่ม/กันสาดเหนือหัว: ปิดการชน (เฉพาะฝั่งเรา) จะได้เดินลอดเข้าไปส่งใต้ร่มได้
function AF.isGlass(p)
	if not p.CanCollide or p.Transparency>=0.97 then return false end
	local n=(p.Name.." "..(p.Parent and p.Parent.Name or "")):lower()
	return p.Material==Enum.Material.Glass or p.Transparency>0.15 or (n:find("glass") or n:find("window") or n:find("กระจก"))~=nil
end
function AF.shade(p,floorY)
	local n=(p.Name.." "..(p.Parent and p.Parent.Name or "")):lower()
	local named=n:find("umbrella") or n:find("parasol") or n:find("canopy") or n:find("awning")
	local s,c=p.Size,p.CFrame
	local bottom=p.Position.Y-(math.abs(c.RightVector.Y)*s.X+math.abs(c.UpVector.Y)*s.Y+math.abs(c.LookVector.Y)*s.Z)/2
	local disc=math.min(s.X,s.Y,s.Z)<=1.5 and math.max(s.X,s.Y,s.Z)>=5 and bottom>=floorY+2.8
	if not AF.isGlass(p) and (named or disc or bottom>=floorY+3.6) then shade[p]=true; p.CanCollide=false; return true end
	return false
end
function AF.shadeRestore()
	for p in pairs(shade) do pcall(function() p.CanCollide=true end) end
	table.clear(shade)
end
local function gridRoute(from,goal,width,token,margin)
	margin=margin or 40
	local CELL=2
	local ignore={player.Character,trail}
	for _,p in ipairs(doors) do ignore[#ignore+1]=p end
	local rc=RaycastParams.new(); rc.FilterType=Enum.RaycastFilterType.Exclude; rc.RespectCanCollide=true; rc.FilterDescendantsInstances=ignore
	local ov=OverlapParams.new(); ov.FilterType=Enum.RaycastFilterType.Exclude; ov.RespectCanCollide=true; ov.FilterDescendantsInstances=ignore
	local function floorAt(x,z,y)
		local h=workspace:Raycast(V3(x,y+2.5,z),V3(0,-8,0),rc); return h and h.Position.Y
	end
	local function free(x,y,z)
		for _,w in ipairs(AF.walls or {}) do
			if tick()-w.t<25 and flat(V3(x,y,z),w.p)<1.6 then return false end
		end
		for _,p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(x,y+3.2,z),V3(width,4,width),ov)) do
			local m=p:FindFirstAncestorOfClass("Model")
			if not (m and m:FindFirstChildOfClass("Humanoid")) and not AF.shade(p,y) then return false end
		end
		return true
	end
	local sy=floorAt(from.X,from.Z,from.Y); if not sy then return end
	local loX,hiX=math.min(from.X,goal.X)-margin,math.max(from.X,goal.X)+margin
	local loZ,hiZ=math.min(from.Z,goal.Z)-margin,math.max(from.Z,goal.Z)+margin
	local goalFree=free(goal.X,sy,goal.Z)
	local nodes,heap={},{}
	local function push(n)
		heap[#heap+1]=n; local i=#heap
		while i>1 and heap[math.floor(i/2)].f>heap[i].f do local u=math.floor(i/2); heap[i],heap[u]=heap[u],heap[i]; i=u end
	end
	local function pop()
		local top=heap[1]; local last=table.remove(heap)
		if #heap>0 then
			heap[1]=last; local i=1
			while true do
				local c=i*2; if c>#heap then break end
				if c<#heap and heap[c+1].f<heap[c].f then c+=1 end
				if heap[i].f<=heap[c].f then break end
				heap[i],heap[c]=heap[c],heap[i]; i=c
			end
		end
		return top
	end
	local function node(i,k,py)
		local key=i..","..k; local n=nodes[key]
		if n~=nil then return n end
		local x,z=from.X+i*CELL,from.Z+k*CELL
		n=false
		if x>=loX and x<=hiX and z>=loZ and z<=hiZ then
			local y=floorAt(x,z,py)
			if y and math.abs(y-py)<=1.3 and free(x,y,z) then n={i=i,k=k,pos=V3(x,y,z),g=math.huge,f=0} end
		end
		nodes[key]=n; return n
	end
	local start={i=0,k=0,pos=V3(from.X,sy,from.Z),g=0,f=0}; nodes["0,0"]=start; push(start)
	local count,found=0,nil
	while #heap>0 and count<3000 do
		local a=pop()
		if not a.done then
			a.done=true; count+=1
			local left=flat(a.pos,goal)
			if left<=2.5 or (not goalFree and left<=5.5) then found=a; break end
			for di=-1,1 do for dk=-1,1 do
				if (di~=0 or dk~=0) and (di==0 or dk==0 or (node(a.i+di,a.k,a.pos.Y) and node(a.i,a.k+dk,a.pos.Y))) then
					local b=node(a.i+di,a.k+dk,a.pos.Y)
					if b and not b.done then
						local g=a.g+flat(a.pos,b.pos)
						if g<b.g then b.g,b.from,b.f=g,a,g+flat(b.pos,goal); push(b) end
					end
				end
			end end
			if count%700==0 then task.wait(); if token~=pathToken then return end end
		end
	end
	if not found then return end
	local raw={}
	while found do table.insert(raw,1,found.pos); found=found.from end
	local function clear(a,b) -- ตัดทางตรงได้เฉพาะเมื่อตัวละครผ่านได้ตลอดเส้น
		local n=math.max(1,math.ceil((b-a).Magnitude))
		for s=1,n do local p=a:Lerp(b,s/n); if not free(p.X,p.Y,p.Z) then return false end end
		return math.abs(a.Y-b.Y)<1.3
	end
	local out,i={},1
	while i<#raw do
		local j=math.min(#raw,i+10)
		while j>i+1 and not clear(raw[i],raw[j]) do j-=1 end
		out[#out+1]=wp(raw[j]); i=j
	end
	if #out==0 then out[1]=wp(raw[1]) end
	return out
end
-- กระจก/ผนังที่ตั้ง CanQuery=false ไว้ ทำให้ระบบหาทางมองไม่เห็น: เปิดให้ตรวจเจอ (เฉพาะฝั่งเรา)
local revealAt=0
function AF.revealWalls()
	if tick()-revealAt<90 then return end; revealAt=tick()
	for _,d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide and not d.CanQuery and flat(d.Position,CFG.CfBrew)<150 then
			local m=d:FindFirstAncestorOfClass("Model")
			if not (m and m:FindFirstChildOfClass("Humanoid")) then pcall(function() d.CanQuery=true end) end
		end
	end
end
-- ประตูหน้าร้าน (พิกัดจริงจากเกม) ไปส่ง Patio / ฝากเงิน / ขากลับ ต้องผ่านจุดนี้
local DOOR=V3(-241.1,13.6,94.1)
local BANK=V3(-280,14,62)
local IN=V3(-1,0,0) -- ทิศเข้าในร้าน
local function region(p)
	if flat(p,BANK)<16 then return "bank" end
	return p.X>DOOR.X+0.6 and "out" or "in"
end
local function viaDoor(from,goal,token)
	local _,hrp,hum=getChar(); if not hrp then return nil end
	local door=V3(DOOR.X,from.Y,DOOR.Z)
	local function side(r) return r=="in" and door+IN*4 or door-IN*4 end
	local function leg(a,b) -- หาทางแบบตาราง ถ้าไม่ได้ใช้ Pathfinding ของเกม
		local r=gridRoute(a,b,2.3,token,45)
		if r or token~=pathToken then return r end
		local path=PFS:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true})
		local ok=pcall(function() path:ComputeAsync(a,b) end)
		if ok and path.Status==Enum.PathStatus.Success then return path:GetWaypoints() end
	end
	local out={}
	local function add(list) for _,w in ipairs(list) do out[#out+1]=w end end
	if flat(from,door)>5 then -- ยังไม่ถึงประตู: เดินมาหน้าประตูก่อน
		local near=side(region(from))
		local first=leg(from,near); if token~=pathToken or not first then return nil end -- ยังไปหน้าประตูไม่ได้
		add(first); add({wp(near)})
	end
	add({wp(door)})
	local far=side(region(goal))
	add({wp(far)})
	local last=leg(far,goal); if token~=pathToken then return nil end
	if last then add(last) end -- ช่วงหลังประตูหาไม่ได้: ไปถึงประตูก่อนแล้วคิดต่อ
	return out
end
function AF.customRoute(from,goal)
	if AF.mode~="coffee" then return nil end
	if state=="GO_ATM" or state=="GO_SHOP" then return nil end -- ไปถอนเงิน/ร้านซื้อของ ใช้เส้นทางปกติเสมอ
	AF.revealWalls()
	if state=="CF_START" then doorTries=0 end
	if state=="CF_JOB" then return doorRoute(from,goal) end
	if state=="CF_SEND" or state=="CF_BREW" or state=="CF_BANK" then
		local token=pathToken
		-- ฝากเงิน / ขากลับจากฝาก / ข้ามใน-นอกร้าน: ต้องผ่านจุดหน้าประตูก่อนเสมอ
		if not AF.doorDone and (state=="CF_BANK" or AF.fromBank or region(from)~=region(goal)) then
			return viaDoor(from,goal,token) or false -- false = รอแล้วคิดใหม่ ห้ามลัดทางอื่น
		end
		return gridRoute(from,goal,2.3,token)
	end
end
end
local function calcPath(tPos)
	local c,hrp,hum=getChar(); if not c then return end
	pathToken+=1; local my=pathToken
	pathing,moveAt = true,0
	targetPos,wpIdx,advancing,stuckT,lastPos,waypoints = tPos,2,false,0,hrp.Position,{}
	arrivedDrop,dropDoneAt,goneSince,dropSawPrompt = nil,nil,nil,false
	pcall(function() hum:MoveTo(hrp.Position) end)
	AF.noLift=false
	local custom=AF.customRoute(hrp.Position,tPos)
	if my~=pathToken then return end
	if custom==false then
		trail:ClearAllChildren(); pathing=false
		task.delay(1.5,function() if my==pathToken and running then calcPath(tPos) end end)
		return
	end
	if custom then
		local _,h2=getChar(); if not h2 then pathing=false; return end
		table.insert(custom,1,PathWaypoint.new(h2.Position,Enum.PathWaypointAction.Walk)) -- จุดที่ 1 = ที่ยืนอยู่ (ระบบเดินเริ่มจากจุดที่ 2)
		AF.noLift,waypoints,targetPos=true,custom,custom[#custom].Position
		drawDots(h2.Position,waypoints); AF.drawn=my
		moveAt,lastPos,stuckT,pathing=0,h2.Position,0,false
		return
	end
	-- ลองรัศมีกว้างก่อน (เส้นทางโล่งสุด) ถ้าหาไม่ได้ค่อยลดลงทีละขั้น
	local radii={}; local r0=AF.openPath and CFG.PathRadius or 2
	for _,r in ipairs({r0,r0*0.75,r0*0.5,2}) do if r<=r0 and r>=2 and radii[#radii]~=r then radii[#radii+1]=r end end
	if #radii==0 then radii[1]=2 end
	local path,okPath
	for _,r in ipairs(radii) do
		path=PFS:CreatePath({AgentRadius=r,AgentHeight=5.0,AgentCanJump=true,AgentCanClimb=true})
		local ok=pcall(function() path:ComputeAsync(hrp.Position,tPos) end)
		if my~=pathToken then return end
		if ok and path.Status==Enum.PathStatus.Success then okPath=true; break end
	end
	if okPath then
		local conn; conn=path.Blocked:Connect(function(i)
			if my~=pathToken or not running then conn:Disconnect(); return end
			if i>=wpIdx and backoff then backoff() end
		end)
	end
	local c2,hrp2=getChar(); if not c2 then pathing=false; return end
	if not okPath and AF.mode=="coffee" and flat(tPos,hrp2.Position)>CFG.ArriveDist+2 then -- หาทางไม่ได้: ไม่เดินตรงทะลุ รอแล้วคิดใหม่
		trail:ClearAllChildren()
		task.delay(1.5,function() if my==pathToken and running then calcPath(tPos) end end); pathing=false
		return
	end
	waypoints = okPath and widenPath(AF.smoothPath(path:GetWaypoints())) or {PathWaypoint.new(tPos,Enum.PathWaypointAction.Walk)}
	drawDots(hrp2.Position,waypoints); AF.drawn=my
	moveAt = 0 -- เส้นขึ้นแล้วเดินเลย
	lastPos,stuckT,pathing = hrp2.Position,0,false
end
local lastBack=0
backoff=function()
	if tick()-(AF.backAt or 0)>=1.5 then AF.backAt=tick(); calcPath(targetPos) end -- ติด: หาเส้นทางใหม่ ไม่ถอยมั่ว
	do return end
	if backing or not running or not targetPos then return end
	if AF.mode=="coffee" then -- ไม่ถอยหลัง แค่คิดเส้นทางใหม่ (เว้นอย่างน้อย 2 วิ)
		if tick()-lastBack>=2 then lastBack=tick(); calcPath(targetPos) end
		return
	end
	if tick()-lastBack<1.5 then calcPath(targetPos); return end
	local c=getChar(); if not c then return end
	backing,lastBack=true,tick(); local my,tp=pathToken,targetPos
	task.spawn(function()
		local t0=tick(); local back
		local dt=0.016
		while tick()-t0<0.7 and my==pathToken and running do
			local c2,h2,hu2=getChar(); if not c2 then break end
			back = back or (h2.Position-h2.CFrame.LookVector*6)
			moveTo(h2,hu2,back,dt,true); dt=RunService.Heartbeat:Wait()
		end
		backing=false
		if my==pathToken and running and getChar() then calcPath(tp) end
	end)
end
local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude
local lastJmp=0
local function obstacleJump(hrp,hum,tp)
	if tick()-lastJmp<0.15 then return end; lastJmp=tick()
	local d=V3(tp.X-hrp.Position.X,0,tp.Z-hrp.Position.Z); if d.Magnitude<0.5 then return end; d=d.Unit*3.2
	rp.FilterDescendantsInstances={player.Character,trail}
	local low=workspace:Raycast(hrp.Position-V3(0,1.8,0),d,rp)
	if low and low.Instance.CanCollide and math.abs(low.Normal.Y)<0.5
		and not (low.Instance.Parent and low.Instance.Parent:FindFirstChildOfClass("Humanoid")) then
		local high=workspace:Raycast(hrp.Position+V3(0,3.5,0),d,rp)
		if not high and hum.FloorMaterial~=Enum.Material.Air then hum.Jump=true end
	end
end
do
local lifting,liftY,liftT=false,0,0
local MAX_LIFT=10 -- สูงเกินนี้ไม่ลอยข้าม ให้เส้นทางอ้อมแทน
-- โหมดลอย: ลอยขึ้นแค่พ้นขอบบนของกำแพง/สิ่งกีดขวางตรงหน้า
function AF.glideAssist(hrp,hum,dt,tp)
	rp.FilterDescendantsInstances={player.Character,trail}
	local pos=hrp.Position
	local d=V3(tp.X-pos.X,0,tp.Z-pos.Z); if d.Magnitude<0.5 then return end; d=d.Unit
	local stand=hum.HipHeight+hrp.Size.Y/2
	local feet=pos.Y-stand
	local function blocked(h)
		local hit=workspace:Raycast(V3(pos.X,feet+h,pos.Z),d*4,rp)
		return hit and hit.Instance.CanCollide and math.abs(hit.Normal.Y)<0.6
			and not (hit.Instance.Parent and hit.Instance.Parent:FindFirstChildOfClass("Humanoid"))
	end
	local wall=blocked(1) or blocked(2.5)
	if wall then
		for h=1.5,MAX_LIFT,0.5 do -- ไล่หาความสูงแรกที่โล่ง = ขอบบนของกำแพง
			if not blocked(h) then
				local y=feet+h+stand+0.3
				if not lifting then liftT,liftY,lifting=tick(),y,true else liftY=math.max(liftY,y) end
				break
			end
		end
	end
	if lifting then
		local y=pos.Y
		if y<liftY-0.05 then hrp.CFrame=hrp.CFrame+V3(0,math.min(24*dt,liftY-y),0) end
		local v=hrp.AssemblyLinearVelocity; hrp.AssemblyLinearVelocity=V3(v.X,0,v.Z)
		if (not wall and y>=liftY-0.4 and workspace:Raycast(pos+d*2,V3(0,-(stand+4),0),rp)) or tick()-liftT>2.5 then lifting,liftY=false,0 end
	end
end
end
local P={GO_START=CFG.StartPos,GO_JOB=CFG.JobPos,GO_BANK1=CFG.BankPos1,GO_BANK2=CFG.BankPos2,GO_ATM=CFG.AtmPos,GO_SHOP=CFG.AtmPos}
local function goNext(nextState,customPos,delaySec)
	AF.doorDone,AF.walls=false,nil
	if not running or advancing then return end; advancing,boxPressCount=true,0
	task.delay(delaySec or 0.3, function()
		advancing=false; if not running then return end; state=nextState; local _,hrp=getChar()
		if nextState=="GO_DROP" then
			local found,fpr; if hrp then found,fpr=findShelf(hrp.Position) end
			local spot = customPos or found or CFG.DropSpots[dropIdx] or CFG.DropSpots[1]
			dropFromShelf = (found~=nil) and (spot==found); dropPrompt = dropFromShelf and fpr or nil
			calcPath(spot)
		else calcPath(customPos or nextState=="GO_BOX2" and boxPos() or nextState=="GO_SHOP" and dollyTarget and dollyTarget.pos or P[nextState]) end
	end)
end
local function resetCarry()
	boxesHeld,peakSeen,extraTries,lastDropPos,boxPressCount,jobTries = 0,0,0,nil,0,0
	arrivedDrop,dropDoneAt,goneSince,dropSawPrompt,dropFromShelf,dropPrompt = nil,nil,nil,false,false,nil
	wantBank,bankAuto,bankBusy,tradeBusy = false,false,false,false
	advancing,pathing,backing = false,false,false; pathToken+=1
end
local function norm(t) return (tostring(t):lower():gsub("[^%a]","")) end
local function ownsDolly(d)
	local function hit(t) t=norm(t); for _,m in ipairs(d.match) do if t:find(m,1,true) then return true end end end
	local function got(src) ownSrc=":"..src; if src=="T" then detectWorks[d.key]=true else bought[d.key]=true end; return true end
	local roots={}; for _,r in ipairs(player:GetChildren()) do if not (r:IsA("PlayerGui") or r.Name=="PlayerScripts") then table.insert(roots,r) end end
	if player.Character then table.insert(roots,player.Character) end
	for _,r in ipairs(roots) do for _,x in ipairs(r:GetDescendants()) do
		if hit(x.Name) or (x:IsA("Tool") and hit(x.ToolTip)) then return got("T") end end end
	local want=norm(d.name)
	for _,x in ipairs(player.PlayerGui:GetDescendants()) do
		if (x:IsA("TextLabel") or x:IsA("TextButton")) and norm(x.Text)==want and shown(x) then return got("G") end
		if hit(x.Name) then local p=x.Parent
			while p and p~=player.PlayerGui do local n=p.Name:lower(); if n:find("backpack") or n:find("inventory") or n:find("bag") then return got("G") end; p=p.Parent end end
	end
	return false
end
local function needItem(list)
	for _,d in ipairs(list) do
		if d.on and not ownsDolly(d) and (detectWorks[d.key] or not bought[d.key]) then return d end
	end
end
local function needDolly() return needItem(CFG.Dollies) end
local function needApron() return needItem(CFG.Aprons) end
-- เรียกเมื่อได้งานแล้ว: ตรวจเงินครั้งเดียว ถ้าต้องซื้อรถเข็นก็ไป ATM/ร้านก่อน ไม่งั้นไปรับกล่องต่อ
function AF.afterJob(delay)
	if advancing then return end
	if not AF.moneyChecked then
		AF.moneyChecked=true
		local d=needDolly()
		if d then
			dollyTarget,buyTries=d,0
			local atm=(getMoney() or money)<d.price
			shopReturn="GO_JOB"; goNext(atm and "GO_ATM" or "GO_SHOP",nil,delay); return
		end
	end
	goNext("GO_BOX2",nil,delay)
end
local function setFarm(on)
	running=on; applyHold(); forceJob=on; jobNeed=CFG.JobHoldsFirst
	if on then
		for _,p in ipairs(doors) do applyDoorPass(p) end
		resetCarry(); dropIdx,moneyAt = 1,tick()
		-- ถึงจุดเริ่มแล้วรับงานก่อนเสมอ แล้วค่อยตรวจเงิน/รถเข็นหลังได้งาน (ดู AF.afterJob)
		AF.moneyChecked,AF.apronChecked,dollyTarget,buyTries,shopReturn = false,false,nil,0,"GO_JOB"
		AF.cf={}
		if AF.mode=="coffee" then state="CF_START"; calcPath(CFG.CfStart)
		else state="GO_START"; calcPath(CFG.StartPos) end -- ไปจุดเริ่มต้นก่อน ยังไม่เปิดระบบฟาร์ม
	else
		state,targetPos,waypoints,wpIdx = "IDLE",nil,{},2
		resetCarry(); trail:ClearAllChildren()
		local _,hrp,hum=getChar(); if hum then pcall(function() hum.WalkSpeed=16; hum:MoveTo(hrp.Position) end) end
	end
end
local killing=false
local function killChar()
	if killing then return end; killing=true
	task.spawn(function()
		local old=player.Character
		local function over()
			local c=player.Character; if not c or c~=old or not c.Parent then return true end
			local h=c:FindFirstChildOfClass("Humanoid")
			return (not h) or h.Health<=0 or h:GetState()==Enum.HumanoidStateType.Dead
		end
		local c,hrp=getChar()
		if c then
			for _,f in ipairs(c:GetChildren()) do if f:IsA("ForceField") then pcall(f.Destroy,f) end end
			local home=hrp.CFrame
			local yDie=math.max(workspace.FallenPartsDestroyHeight,-1e5)-60
			warn("[AF] reset: void kill")
			pcall(function() hrp.AssemblyLinearVelocity=V3(0,0,0); hrp.CFrame=CFrame.new(hrp.Position.X,yDie,hrp.Position.Z) end)
			local t0=tick(); while tick()-t0<3.5 and not over() do task.wait(0.1) end
			if not over() then
				warn("[AF] reset: void failed, fallback")
				local _,h2,hu2=getChar()
				if h2 then pcall(function() h2.AssemblyLinearVelocity=V3(0,0,0); h2.CFrame=home end) end
				if hu2 then pcall(function() hu2:ChangeState(Enum.HumanoidStateType.Dead) end) end
				t0=tick(); while tick()-t0<3 and not over() do task.wait(0.1) end
			end
		end
		killing=false
	end)
end
local TS=S"TweenService"
AF.lang,AF.texts,AF.earned,AF.resets = "th",{},0,0
AF.EN={
["ตัวช่วยกดมินิเกมอัตโนมัติ"]="Auto minigame helper",["ส่งปุ่ม E ตอนกดมินิเกม"]="Send key E on minigame",["ฟาร์มกาแฟ ☕"]="Coffee farm ☕",["กดมินิเกมอัตโนมัติ"]="Auto minigame",["จังหวะกด (วง/ทอง)"]="Press timing (ring/gold)",
["โหมดกาแฟ ☕"]="Coffee mode ☕",["รีเซ็ตตัวละครถ้าเงินไม่เข้า (วิ)"]="Reset if no money (sec)",

["ออโต้ฟาร์มกาแฟ ☕"]="Coffee auto farm ☕",["กำลังเล่นมินิเกมชงกาแฟ"]="Playing coffee minigame",["กำลังชงกาแฟ"]="Making coffee",["กำลังเดินไปชงกาแฟ"]="Going to coffee machine",["กำลังส่งกาแฟ"]="Delivering coffee",
["ตัวละครกำลังทำอะไร"]="Current action",["รีเซ็ตตัวละครถ้าเงินไม่เข้าตามเวลาที่ตั้ง"]="Reset if no money in set time",["คนในเซิร์ฟเวอร์"]="Players in server",
["กำลังรีเซ็ตตัวละคร"]="Resetting character",["ปิดระบบฟาร์มอยู่"]="Auto farm is off",["กำลังรอเกิดใหม่"]="Waiting to respawn",["กำลังเดินไปจุดเริ่มต้น"]="Going to start point",
["กำลังรับงาน"]="Taking the job",["กำลังเดินไปรับงาน"]="Going to the job",["กำลังฟาร์ม : รับกล่อง"]="Farming: picking up box",["กำลังฟาร์ม : เดินไปรับกล่อง"]="Farming: going to boxes",
["กำลังฟาร์ม : วางกล่อง"]="Farming: placing box",["กำลังฟาร์ม : เดินไปวางกล่อง"]="Farming: carrying box",["กำลังฝากเงิน"]="Depositing",["กำลังเดินไปฝากเงิน"]="Going to deposit",
["กำลังถอนเงิน"]="Withdrawing",["กำลังเดินไปถอนเงิน"]="Going to withdraw",["กำลังซื้อรถเข็น"]="Buying dolly",["กำลังเดินไปซื้อรถเข็น"]="Going to buy dolly",["กำลังเตรียมตัว"]="Preparing",
["ยังไม่เริ่มจับเวลา"]="Timer not started",["เหลือ %d วินาที"]="%d seconds left",["%d / %d คน"]="%d / %d players",
["แตะครั้งเดียว"]="Instant tap",["ซื้อรถเข็น"]="Buy dolly",["ฝากเมื่อเงิน ≥"]="Deposit when money ≥",
["โหมด %d : %s (x%s)  ›"]="Mode %d : %s (x%s)  ›",["มือถือกล่อง"]="Carry by hand",["รถเข็นกล่อง"]="Box dolly",["รถเข็นลัง"]="Crate dolly",
["ภาษา"]="Language",["การเคลื่อนที่"]="Movement",["งาน / เกิดใหม่"]="Job / Respawn",["อื่นๆ"]="Other",
["ลอยตัว"]="Glide",["เดิน"]="Walk",["วิ่ง (Shift) - โหมดเดิน"]="Sprint (Shift) - walk mode",["ความเร็วตอนลอย"]="Glide speed",
["เส้นทางโล่ง (เลี่ยงขอบ)"]="Open path (avoid edges)",["ความกว้างเส้นทาง"]="Path width",["โดนเทเลพอร์ต = หาทางใหม่"]="Repath after teleport",
["รับงานตอนเข้าแมพ (รอบ)"]="Job holds on join",["รับงานหลังตาย (รอบ)"]="Job holds after death",["เกิดใหม่อัตโนมัติ"]="Auto respawn",
["คัดลอกข้อมูลจุดวาง (ส่งให้ผู้ช่วย)"]="Copy drop spot info (for helper)",["✓ คัดลอกแล้ว"]="✓ Copied",["พิมพ์ไว้ใน Console แล้ว"]="Printed to Console",
["เงินที่หาได้"]="Money earned",["เฉลี่ยต่อชั่วโมง"]="Average per hour",["เวลาฟาร์ม"]="Farm time",["รีเซ็ตเพราะเงินไม่เข้า"]="No-money resets",["รายได้ต่อนาที (20 นาทีล่าสุด)"]="Income per minute (last 20 min)",["%d ครั้ง"]="%d times",
}
function AF.tr(t) return AF.lang=="en" and AF.EN[t] or t end
function AF.loc(o,t) table.insert(AF.texts,{o,t}); o.Text=AF.tr(t); return o end
local function mk(cls,props,corner)
	local o=Instance.new(cls)
	if cls:find("^Text") then o.Font,o.TextSize,o.TextColor3 = Enum.Font.GothamBold,14,C(236,236,240) end
	for k,v in pairs(props) do o[k]=v end
	if corner then Instance.new("UICorner",o).CornerRadius=UDim.new(0,corner) end
	return o
end
local function stroke(o,col,th) local s=Instance.new("UIStroke"); s.Color,s.Thickness,s.ApplyStrokeMode=col,th or 1,Enum.ApplyStrokeMode.Border; s.Parent=o; return s end
function AF.frame(o,th)
	local st=stroke(o,C(255,255,255),th or 1.4)
	local g=Instance.new("UIGradient"); g.Rotation=35
	g.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,C(90,140,255)),ColorSequenceKeypoint.new(0.5,C(58,64,96)),ColorSequenceKeypoint.new(1,C(70,200,110))})
	g.Parent=st; table.insert(AF.grads,g)
	return o
end
local function vlist(o,pad) local l=Instance.new("UIListLayout"); l.Padding,l.SortOrder,l.HorizontalAlignment=UDim.new(0,pad),Enum.SortOrder.LayoutOrder,Enum.HorizontalAlignment.Center; l.Parent=o; return l end
local function padding(o,t,b,l,r) local p=Instance.new("UIPadding"); p.PaddingTop,p.PaddingBottom,p.PaddingLeft,p.PaddingRight=UDim.new(0,t),UDim.new(0,b),UDim.new(0,l),UDim.new(0,r); p.Parent=o end
local pg = player.PlayerGui
if pg:FindFirstChild("HoodSideAutoFarmUI") then pg.HoodSideAutoFarmUI:Destroy() end
if pg:FindFirstChild("ISoGodToggle") then pg.ISoGodToggle:Destroy() end
local BG,SIDE,CARD,CARD2,LINE,TXT,SUB,ON,OFF = C(14,15,22),C(21,23,34),C(29,32,46),C(43,47,66),C(62,68,94),C(236,236,240),C(150,150,162),C(70,200,110),C(74,74,82)

-- ===== ป้ายสถานะลอยมุมซ้ายบน =====
local lbl={} -- ลูปเดิมเขียนข้อความดีบักไว้ที่นี่ (ไม่แสดง)
local function syncUI() end
AF.sync=syncUI
local panel={}
do
	local gui=mk("ScreenGui",{Name="HoodSideAutoFarmUI",ResetOnSpawn=false,DisplayOrder=10,Parent=pg})
	local root=mk("Frame",{AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,0,0,4),Size=UDim2.fromOffset(280,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundColor3=BG,BackgroundTransparency=0.08,Parent=gui},14)
	AF.frame(root,1.8); vlist(root,4); padding(root,6,6,8,8)
	local head=mk("TextButton",{Size=UDim2.new(1,0,0,40),BackgroundTransparency=1,Text="",LayoutOrder=1,Parent=root})
	AF.frame(mk("ImageLabel",{Size=UDim2.fromOffset(40,40),BackgroundColor3=CARD,Image=AF.logo,ScaleType=Enum.ScaleType.Crop,Parent=head},20))
	mk("TextLabel",{Position=UDim2.fromOffset(50,1),Size=UDim2.new(1,-80,0,20),BackgroundTransparency=1,Font=Enum.Font.GothamBlack,TextSize=17,TextColor3=TXT,TextXAlignment=Enum.TextXAlignment.Left,Text="I SO GOD",Parent=head})
	panel.act=mk("TextLabel",{Position=UDim2.fromOffset(50,22),Size=UDim2.new(1,-80,0,16),BackgroundTransparency=1,Font=Enum.Font.Gotham,TextSize=12,TextColor3=ON,TextXAlignment=Enum.TextXAlignment.Left,Text="-",Parent=head})
	local arrow=mk("TextLabel",{AnchorPoint=Vector2.new(1,0.5),Position=UDim2.new(1,0,0.5,0),Size=UDim2.fromOffset(24,24),BackgroundTransparency=1,Font=Enum.Font.GothamBold,TextSize=14,TextColor3=SUB,Text="▼",Parent=head})
	local body=mk("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,LayoutOrder=2,Parent=root})
	vlist(body,4)
	local function row(k,i)
		local l=mk("TextLabel",{Size=UDim2.new(1,0,0,24),BackgroundColor3=CARD,Font=Enum.Font.GothamMedium,TextSize=13,TextColor3=TXT,TextXAlignment=Enum.TextXAlignment.Left,Text="-",LayoutOrder=i,Parent=body},8)
		padding(l,0,0,10,6); panel[k]=l
	end
	row("money",1); row("clock",2); row("phase",3); row("lv",4); row("hook",5); row("speed",5)
	local function setSpeed(step)
		CFG.GlideSpeed=math.clamp(CFG.GlideSpeed+step,8,30); panel.speed.Text="ความเร็วลอย: "..CFG.GlideSpeed
	end
	for i,v in ipairs({{"−",-1},{"+",1}}) do
		local b=mk("TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,i==1 and -40 or -2,0,0),Size=UDim2.fromOffset(34,24),BackgroundColor3=CARD2,Font=Enum.Font.GothamBold,TextSize=16,TextColor3=TXT,Text=v[1],Parent=panel.speed},8)
		b.Activated:Connect(function() setSpeed(v[2]) end)
	end
	setSpeed(0)
	panel.btn=mk("TextButton",{Size=UDim2.new(1,0,0,28),BackgroundColor3=CARD2,Font=Enum.Font.GothamBold,TextSize=13,TextColor3=TXT,Text="หยุด",LayoutOrder=6,Parent=body},8)
	arrow.Text="▲"
	root.Visible=false
	local fab=mk("ImageButton",{AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,0,0,4),Size=UDim2.fromOffset(52,52),BackgroundColor3=CARD,Image=AF.logo,ScaleType=Enum.ScaleType.Crop,Parent=gui},26)
	AF.frame(fab,2.2)
	fab.Activated:Connect(function() fab.Visible=false; root.Visible=true end)
	head.Activated:Connect(function() root.Visible=false; fab.Visible=true end)
end

local function setShift(v)
	if v==shiftDown then return end; shiftDown=v
	pcall(function() VIM:SendKeyEvent(v,Enum.KeyCode.LeftShift,false,game) end)
end
task.spawn(function()
	while task.wait(0.15) do
		local want = sprintOn and running and targetPos and state~="IDLE" and state~="RESPAWN" and not advancing and not backing
		if want then local _,hrp=getChar(); want = hrp and flat(targetPos,hrp.Position)>CFG.ArriveDist+1 end
		setShift(want and true or false)
	end
end)
local function onDeath()
	resetCarry()
	AF.apronChecked=false
	for _,d in ipairs(CFG.Aprons) do bought[d.key],detectWorks[d.key]=false,false end -- ของตกตอนตาย ต้องเช็กกระเป๋าใหม่จริงๆ
	if running then state,targetPos,waypoints,needRestart = "RESPAWN",nil,{},true end
	trail:ClearAllChildren()
end
local function onChar(char) resetCarry(); needRestart=running
for _,d in ipairs(CFG.Aprons) do bought[d.key],detectWorks[d.key]=false,false end; AF.shopFail=nil
local hum=char:WaitForChild("Humanoid",10); if hum then hum.Died:Connect(onDeath) end end
if player.Character then task.spawn(onChar,player.Character) end
player.CharacterAdded:Connect(onChar)
local function doBank()
if bankBusy then return end; bankBusy=true
task.spawn(function()
	task.wait(0.3); local m=getMoney() or money
	reqServer({"bank.transfer",{op="deposit",amount=(m and m>=1) and math.floor(m) or CFG.DepAmt}}); task.wait(0.6)
	bankBusy,bankAuto,wantBank,bankCooldown = false,false,false,tick()+20; goNext("GO_BOX2",nil,0.1)
end)
end
local function trade(step)
	local d=dollyTarget; if tradeBusy or not d then return end; tradeBusy=true
	local my=pathToken
	task.spawn(function() task.wait(0.3); step(d,my) end)
end
local function doAtm() trade(function(d,my)
	reqServer({"bank.transfer",{op="withdraw",amount=d.price}}); task.wait(0.8)
	tradeBusy=false; if my==pathToken then goNext("GO_SHOP",nil,0.1) end end) end
local function doShop() trade(function(d,my)
	local m0=getMoney() or money
	reqServer({"shop.buy",{kind="tool",qty=1,key=d.key,counter=d.counter}}); task.wait(1)
	buyTries+=1; tradeBusy=false; if my~=pathToken then return end
	if ownsDolly(d) or (getMoney() or m0)<m0 then bought[d.key]=true; AF.shopFail=nil; goNext(shopReturn,nil,0.1)
	elseif buyTries>=2 then AF.shopFail=tick(); goNext(shopReturn,nil,0.1) end -- ซื้อไม่ติด: พัก 60 วิ แล้วลองใหม่ end) end
;(function() -- ออโต้ฟาร์มกาแฟ
	P.CF_START,P.CF_JOB,P.CF_BREW,P.CF_BANK = CFG.CfStart,CFG.CfJob,CFG.CfBrew,V3(-280,14,62)
	local pg,labels = player.PlayerGui,{}
	local function add(d) if d:IsA("TextLabel") or d:IsA("TextButton") then labels[d]=true end end
	for _,d in ipairs(pg:GetDescendants()) do add(d) end
	pg.DescendantAdded:Connect(add); pg.DescendantRemoving:Connect(function(d) labels[d]=nil end)
	local function visible(d)
		if d.TextTransparency>0.9 then return false end
		while d and d~=pg do
			if d:IsA("GuiObject") and not d.Visible then return false end
			if d:IsA("ScreenGui") and (not d.Enabled or d.Name=="HoodSideAutoFarmUI") then return false end
			d=d.Parent
		end
		return true
	end
	local function onScreen(word)
		for d in pairs(labels) do local t=clean(d.Text); if (t:find(word,1,true) or (word=="quit job" and t:find("เลิกงาน",1,true))) and visible(d) then return true end end
		return false
	end
	local function click(x,y,hold)
		pcall(function() VIM:SendMouseButtonEvent(x,y,0,true,game,0); task.wait(hold or 0.03); VIM:SendMouseButtonEvent(x,y,0,false,game,0) end)
	end
	-- ===== กดมินิเกมอัตโนมัติ (ตรรกะเดียวกับสคริปต์ I SO GOD | COFFEE MINI) ควบคุมจากเมนูฟาร์ม > ฟาร์มกาแฟ =====
	if _G.ISOGOD_COFFEE_CONN then pcall(function() _G.ISOGOD_COFFEE_CONN:Disconnect() end); _G.ISOGOD_COFFEE_CONN=nil end
	local M=AF.mg
	local A={LastScan=0,LastPress=0,LastSeen=0,Start=0,Fired=false,PrevRing=0,Cached=nil}
	local function say(t) if AF.mgLbl then AF.mgLbl.Text=t end end
	local function doCleanPress(x,y)
		task.spawn(function()
			pcall(function()
				local useE=M.UseKeyE
				if useE then VIM:SendKeyEvent(true,Enum.KeyCode.E,false,game) end
				VIM:SendMouseButtonEvent(x,y,0,true,game,0)
				task.wait(M.TapHold)
				VIM:SendMouseButtonEvent(x,y,0,false,game,0)
				if useE then VIM:SendKeyEvent(false,Enum.KeyCode.E,false,game) end
			end)
		end)
	end
	local function isVis(obj)
		local cur=obj
		while cur and cur~=pg do
			if cur:IsA("ScreenGui") and (not cur.Enabled or cur.Name=="HoodSideAutoFarmUI") then return false end
			if cur:IsA("GuiObject") and not cur.Visible then return false end
			cur=cur.Parent
		end
		return true
	end
	local function isMinigameText(t)
		return t:find("REACHES THE GOLD",1,true) or t:find("WHEN THE RING",1,true)
			or t:find("TAP THE SCREEN",1,true) or t:find("PRESS E WHEN",1,true)
	end
	local function findPromptAndRings()
		local prompt=A.Cached
		if not (prompt and prompt.Parent and isVis(prompt) and isMinigameText(prompt.Text:upper())) then
			prompt=nil
			for d in pairs(labels) do
				if d.Parent and isVis(d) and isMinigameText(d.Text:upper()) then prompt=d; break end
			end
			A.Cached=prompt
		end
		if not prompt then return end
		local ring,gold,bo,bi=nil,nil,0,math.huge
		if prompt.Parent then
			for _,g in ipairs(prompt.Parent:GetDescendants()) do
				if g:IsA("GuiObject") and g~=prompt and isVis(g) then
					local w,h=g.AbsoluteSize.X,g.AbsoluteSize.Y
					if w>40 and h>40 and math.abs(w-h)<30 then
						local a=(w+h)*0.5
						if a>bo then bo,ring=a,g end
						if a<bi then bi,gold=a,g end
					end
				end
			end
		end
		return prompt,ring,gold
	end
	_G.ISOGOD_COFFEE_CONN=RunService.Heartbeat:Connect(function()
		if not M.AutoOnUI then return end
		local now=os.clock()
		if now-A.LastScan<0.025 then return end
		A.LastScan=now
		local prompt,ring,gold=findPromptAndRings()
		if not prompt then
			if A.Start>0 and now-A.LastSeen>0.15 then A.Start,A.Fired,A.PrevRing,A.Cached=0,false,0,nil end
			say("Status: WAITING..."); return
		end
		A.LastSeen=now
		if running and AF.cf then AF.cf.game=tick() end -- บอกฟาร์มว่ามินิเกมกำลังเล่น
		if A.Start==0 then A.Start,A.Fired,A.PrevRing=now,false,0 end
		if A.Fired or now-A.LastPress<M.Cooldown then return end
		local el=now-A.Start
		local vp=workspace.CurrentCamera.ViewportSize
		local tx,ty=vp.X*0.5,vp.Y*0.63
		if el>=M.MinRingWait and ring and gold then
			local rr=(ring.AbsoluteSize.X+ring.AbsoluteSize.Y)*0.5
			local gg=(gold.AbsoluteSize.X+gold.AbsoluteSize.Y)*0.5
			local shrinking=A.PrevRing==0 or rr<=A.PrevRing+1.5
			A.PrevRing=rr
			if gg>10 and shrinking then
				local ratio=rr/gg
				if ratio<=M.PerfectMax and ratio>=M.PerfectMin then
					A.Fired,A.LastPress=true,now; doCleanPress(tx,ty); say("Status: PERFECT!"); return
				end
			end
		end
		say(("Wait: %.2f/%.2f"):format(el,M.FallbackDelay))
		if el>=M.FallbackDelay then A.Fired,A.LastPress=true,now; doCleanPress(tx,ty); say("Status: PRESSED!") end
	end)
	local function promptNear(pos,rad,ok)
		local best,bd
		for _,pr in ipairs(prompts) do
			if pr.Parent and pr.Enabled and pr:IsDescendantOf(workspace) then
				local p=instPos(pr.Parent); local d=p and flat(p,pos)
				if d and d<=rad and (not bd or d<bd) and ok((pr.ActionText.." "..pr.ObjectText):lower()) then best,bd=pr,d end
			end
		end
		return best
	end
	local function has(t,...) for _,w in ipairs({...}) do if t:find(w,1,true) then return true end end return false end
	-- อ่านจุดส่งจากชื่อ/ไอคอนบนจอ
	local ZONE={table={"🪑","tables?","โต๊ะ"},counter={"☕","counter"},patio={"☀","patio"},drive={"🚗","drive[%s%-]?thru"}}
	local function hasWord(t,pat)
		if pat:byte(1)>127 then return t:find(pat,1,true)~=nil end
		return t:find("%f[%a]"..pat.."%f[%A]")~=nil
	end
	local function readZone()
		local score={}
		for d in pairs(labels) do
			local t=clean(d.Text)
			if #t>0 and #t<=60 and d.Parent and visible(d) then
				for key,pats in pairs(ZONE) do
					local word,icon=hasWord(t,pats[2]),hasWord(t,pats[1])
					if word or (icon and key~="counter") then
						local s=(word and icon) and 3 or (t:find("deliver",1,true) or t:find("serve",1,true) or t:find("order",1,true)) and 2 or 1
						score[key]=math.max(score[key] or 0,s)
					end
				end
			end
		end
		local best,bs,tie=nil,0,false
		for key,s in pairs(score) do
			if s>bs then best,bs,tie=key,s,false elseif s==bs then tie=true end
		end
		if not tie then return best end
	end
	local function route(zone)
		local _,hrp=getChar(); local from=hrp and hrp.Position or CFG.CfBrew
		local list={}
		for _,z in ipairs(CFG.CfZones) do
			if not zone or z.key==zone then
				local pins=table.clone(z.pins)
				table.sort(pins,function(a,b) return flat(a,from)<flat(b,from) end)
				for _,p in ipairs(pins) do list[#list+1]=p end
			end
		end
		return list
	end
	-- หาจุดส่งที่เกมปักป้ายไว้ (แบบเดียวกับจุดวางกล่อง)
	local function seenMarkers()
		local t={}; for _,m in ipairs(markers()) do t[m.bg]=m.text end; return t
	end
	local function findDelivery(before)
		local _,hrp=getChar(); if not hrp then return end
		local best,bs
		for _,m in ipairs(markers()) do
			local t=m.text
			local skip=t:find("studs",1,true) or t:find("#%d") or flat(m.pos,CFG.CfBrew)<8
			for _,w in ipairs({"job","bank","atm","dolly","store","shelf","shop"}) do if t:find(w,1,true) then skip=true end end
			if not skip then
				local order=has(t,"deliver","serve","ส่ง") or t:find("%d+%s*m%f[%A]")
				local zone=false
				for _,pats in pairs(ZONE) do if hasWord(t,pats[1]) or hasWord(t,pats[2]) then zone=true end end
				local new=before and before[m.bg]~=t
				if order or (new and zone) then
					local s=(new and 1000 or 0)+(order and 500 or 0)+(zone and 200 or 0)-flat(m.pos,hrp.Position)*0.1
					if not bs or s>bs then best,bs=m,s end
				end
			end
		end
		if not best then return end
		local pr=promptNear(best.pos,8,function(x) return not has(x,"job","quit","make","brew","สมัคร","ชง") end)
		local p=(pr and instPos(pr.Parent)) or best.pos
		return V3(p.X,hrp.Position.Y,p.Z),best.text
	end
	-- กด E ที่จุดรับน้ำ: ใช้ทีละวิธี สลับกันถ้ามินิเกมยังไม่ขึ้น
	local function brewPress(pr,n)
		if not pr then say("กด E (ไม่เจอปุ่ม)"); press(nil,0.8); return end
		say("กด E: "..pr.ActionText.." "..pr.ObjectText)
		local hold=(origHold[pr] or 0)>0 and origHold[pr] or 0.5
		local way=n%3
		holdBusy=true
		task.spawn(function()
			pcall(function()
				if way==1 and type(fireproximityprompt)=="function" then
					fireproximityprompt(pr)
				elseif way==2 then
					pr.HoldDuration=hold
					VIM:SendKeyEvent(true,Enum.KeyCode.E,false,game); task.wait(hold+0.3)
					VIM:SendKeyEvent(false,Enum.KeyCode.E,false,game)
				else
					pr.HoldDuration=hold
					pr:InputHoldBegin(); task.wait(hold+0.3); pr:InputHoldEnd()
				end
			end)
			holdBusy=false
		end)
	end
	local function go(st,pos)
		local f=AF.cf
		AF.cf={list=f.list,i=f.i,sent=f.sent,pass=f.pass,zone=f.zone,before=f.before,mark=f.mark,goal=pos}; goNext(st,pos,0.2)
	end
	local function send(pass)
		local f=AF.cf
		f.zone=f.zone or readZone()
		f.list,f.i,f.pass = route(f.zone),1,pass
		local mp,text=findDelivery(f.before)
		f.mark=mp
		if mp then table.insert(f.list,1,mp); say("ไปป้ายส่ง: "..text)
		else say("ไม่เจอป้าย ใช้หมุด: "..(f.zone or "ทุกจุด")) end
		f.sent=f.sent or tick()
		go("CF_SEND",f.list[1])
	end
	-- อ่านเลเวลกาแฟจากป้ายงานบนหัวตัวเอง (อ่านไม่ได้ = ยังไม่ซื้อ)
	local function coffeeLevel()
		local c=player.Character; if not c then return end
		local roots={c}
		for _,g in ipairs(pg:GetChildren()) do if g:IsA("BillboardGui") and g.Adornee and g.Adornee:IsDescendantOf(c) then table.insert(roots,g) end end
		local other -- ป้าย Lv บนหัวที่ไม่ได้ระบุชื่องาน
		local function read(d,overheadTag)
			if not d:IsA("TextLabel") then return end
			local t=clean(d.Text)
			if t:find("stocker",1,true) or t:find("stacker",1,true) then return end
			local n=tonumber(t:match("lv%.?%s*(%d+)") or t:match("level%s*(%d+)"))
			if not n then return end
			if t:find("barista",1,true) or t:find("coffee",1,true) or t:find("กาแฟ",1,true) then return n end
			if overheadTag then other=other or n end
		end
		for _,r in ipairs(roots) do for _,d in ipairs(r:GetDescendants()) do local n=read(d,true); if n then return n end end end
		for _,d in ipairs(pg:GetDescendants()) do
			if not d:FindFirstAncestor("HoodSideAutoFarmUI") and d:IsA("TextLabel") and shown(d) then local n=read(d,false); if n then return n end end
		end
		return other
	end
	local function buyApron()
		AF.cfLv=coffeeLevel() or AF.cfLv
		if not AF.cfLv or AF.cfLv<10 then return false end
		if AF.shopFail and tick()-AF.shopFail<60 then return false end
		local d=needApron(); if not d then return false end
		dollyTarget,buyTries,tradeBusy,shopReturn=d,0,false,"CF_JOB" -- ออกจากร้านแล้วงานหลุด ต้องสมัครใหม่
		local atm=(getMoney() or money)<d.price
		goNext(atm and "GO_ATM" or "GO_SHOP",nil,0.2); return true
	end
	local function backToBrew() -- ส่งเสร็จ: ถ้าเงินถึงยอดที่ตั้งไว้ ไปฝากก่อน
		AF.cf={}
		local bank=(getMoney() or money)>=CFG.BankTh and tick()>bankCooldown
		if buyApron() then return end -- แก้วท้ายส่งแล้ว ถึง Lv 10 ไปซื้อผ้าก่อน
		goNext(bank and "CF_BANK" or "CF_BREW",nil,0.1)
	end
	local function deposit()
		local f=AF.cf; if f.banking then return end; f.banking=true
		task.spawn(function()
			task.wait(0.3)
			local m0=getMoney() or money
			say("กำลังฝากเงิน $"..m0)
			local ok=false
			for try=1,2 do
				pcall(reqServer,{"bank.transfer",{op="deposit",amount=math.floor(m0)}}); task.wait(1.2)
				ok=(getMoney() or m0)<m0
				if ok or not running or AF.cf~=f then break end
				local pr=promptNear(P.CF_BANK,14,function(t) return has(t,"atm","bank","deposit","ฝาก") end)
				if pr then holdPrompt(pr); task.wait(1) end
			end
			bankCooldown=tick()+(ok and 20 or 180) -- ฝากไม่เข้า: พักก่อน จะได้ไม่เดินวน
			say(ok and "ฝากเงินแล้ว" or "ฝากไม่สำเร็จ")
			if running and AF.cf==f then AF.cf={}; AF.fromBank=true; goNext("CF_BREW",nil,0.1) end
		end)
	end
	-- วงกลมจุดส่ง: หาพื้นวงกลมใกล้พิกัด เพื่อยืนตรงกลางพอดี
	local function findCircle(pos)
		local best,bd
		for _,p in ipairs(workspace:GetPartBoundsInRadius(pos,8)) do
			local n=(p.Name.." "..(p.Parent and p.Parent.Name or "")):lower()
			local s=p.Size
			local flatCyl=p:IsA("Part") and p.Shape==Enum.PartType.Cylinder and s.X<=1
			local h,sat,v=p.Color:ToHSV()
			local ring=p:IsA("Part") and p.Shape==Enum.PartType.Cylinder and h>0.08 and h<0.2 and sat>0.3 and v>0.5 -- วงสีเหลืองของเกม
			if not p.CanCollide and not p:IsDescendantOf(trail) and (ring or (math.max(s.X,s.Y,s.Z)<=16
				and (flatCyl or has(n,"circle","deliver","dropoff","serve")))) then
				local d=flat(p.Position,pos); if not bd or d<bd then best,bd=p,d end
			end
		end
		return best and V3(best.Position.X,pos.Y,best.Position.Z)
	end
	-- ปิดการชนเก้าอี้/โต๊ะที่ขวางช่วงสุดท้าย (เฉพาะฝั่งเรา) แล้วคืนค่าเมื่อออกจากจุดส่ง
	local off={}
	local function restore()
		for p,v in pairs(off) do pcall(function() p.CanCollide,p.CanTouch=v[1],v[2] end) end
		table.clear(off)
	end
	local function clearWay(a,b,floorY)
		local from,to=V3(a.X,floorY+3.2,a.Z),V3(b.X,floorY+3.2,b.Z)
		local len=(to-from).Magnitude
		local cf=len>0.1 and CFrame.lookAt((from+to)/2,to) or CFrame.new(to)
		for _,p in ipairs(workspace:GetPartBoundsInBox(cf,V3(4,4,len+4))) do
			local m=p:FindFirstAncestorOfClass("Model")
			local n=(p.Name.." "..(m and m.Name or "")):lower()
			local person=m and m:FindFirstChildOfClass("Humanoid")
			if not person and p.CanCollide and not AF.isGlass(p) and not AF.shade(p,floorY) and (p:IsA("Seat") or has(n,"chair","seat","stool","table","umbrella") or math.max(p.Size.X,p.Size.Y,p.Size.Z)<=6) then
				off[p]={p.CanCollide,p.CanTouch}; p.CanCollide,p.CanTouch=false,false
			end
		end
	end
	-- มีแก้ว/ถาดอยู่ในมือแล้วหรือยัง (ดูจากชื่อของที่ติดตัวละคร)
	local function holdingCup()
		local c=player.Character; if not c then return false end
		for _,d in ipairs(c:GetDescendants()) do
			if (d:IsA("Model") or d:IsA("Tool") or d:IsA("BasePart")) and has(d.Name:lower(),"coffee","cup","drink","tray","frapp") then return true end
		end
		return false
	end
	-- เช็กทุก 0.2 วิ ไม่ต้องรอให้เดินถึงจุด
	task.spawn(function()
		while task.wait(0.2) do
			local f=AF.cf
			if not (running and state=="CF_SEND") then restore() end
			if not (running and AF.mode=="coffee") then AF.shadeRestore()
			end
			if not (running and state=="CF_SEND") then AF.sendStart=nil
			else
				AF.sendStart=AF.sendStart or tick()
				if f and not advancing and moneyAt>AF.sendStart then AF.sendStart=nil; backToBrew(); f=nil end
			end
			if running and f and not advancing and getChar() then
				if state=="CF_BREW" or state=="CF_JOB" then
					if onScreen("too late") then f.lateStart=f.lateStart or tick(); f.late=tick(); f.game=nil
					elseif f.lateStart and tick()-f.late>0.3 and tick()-f.lateStart>=3 then
						f.lateStart,f.late=nil,nil; lastPress=0; f.tries=0 -- รอครบ 3 วิ แล้วกดรับน้ำใหม่
					end
					if f.lateStart then
						local _,hrp=getChar(); targetPos,waypoints = hrp.Position,{} -- ยืนรอ
					else
						local over=f.game and tick()-f.game>0.8 -- มินิเกมจบแล้ว (และไม่ขึ้น Too late)
						if over or (not f.game and holdingCup()) then
							f.doneAt=f.doneAt or tick(); f.zone=f.zone or readZone()
							if findDelivery(f.before) or tick()-f.doneAt>1.2 then send(1) end -- รอป้ายจุดส่งขึ้นก่อน ไม่เกิน 2.5 วิ
						elseif f.game then local _,hrp=getChar(); targetPos,waypoints = hrp.Position,{} -- ยืนนิ่งระหว่างเล่น
						end
					end
				elseif state=="CF_SEND" then
					if f.sent and moneyAt>f.sent then backToBrew() -- เงินเข้า = ส่งแล้ว กลับไปรับใหม่ทันที
					end
				end
			end
		end
	end)
	function AF.coffeeStep(cur)
		if advancing then return end
		local f=AF.cf
		-- งานหลุด (ไม่มีปุ่ม Quit Job ต่อเนื่อง 3 วิ) ให้เดินไปสมัครใหม่
		if state=="CF_BREW" and not f.game and not onScreen("quit job") then
			AF.noJobAt=AF.noJobAt or tick()
			if tick()-AF.noJobAt>=3 then AF.noJobAt=nil; AF.cf={}; go("CF_JOB"); return end
		else AF.noJobAt=nil end
		if state=="CF_BREW" and not f.game and tick()-(AF.lvAt or 0)>=2 then
			AF.lvAt=tick()
			if buyApron() then AF.cf={}; return end
		end
		if state=="CF_START" then
			moneyAt=tick()
			if buyApron() then AF.cf={}; return end -- ของตก/ยังไม่มีผ้า ซื้อก่อนเริ่มงาน
			go("CF_JOB")
		elseif state=="CF_JOB" then
			if f.game then return end
			if onScreen("quit job") then if not buyApron() then go("CF_BREW") end
			elseif not holdBusy and tick()-lastPress>=1.5 then
				lastPress=tick()
				local pr=promptNear(cur,20,function() return true end); if pr then holdPrompt(pr) end
			end
		elseif state=="CF_BREW" then
			AF.fromBank=false
			if f.game or f.lateStart then return end -- รอมินิเกมจบ / รอหลัง Too late
			local pr=promptNear(cur,30,function(t) return has(t,"make","brew","frapp","coffee","tea","drink","ชง","กาแฟ") and not has(t,"job","quit","สมัคร") end)
				or promptNear(cur,12,function(t) return not has(t,"job","quit","สมัคร") end)
			local p=pr and instPos(pr.Parent)
			if p and flat(p,cur)>pr.MaxActivationDistance-1 and not f.moved then f.moved=true; goNext("CF_BREW",p,0)
			elseif not holdBusy and tick()-lastPress>=3 then
				lastPress=tick()
				f.before=f.before or seenMarkers() -- จำป้ายที่มีอยู่ก่อนรับน้ำ
				f.tries=(f.tries or 0)+1
				brewPress(pr,f.tries) -- กด E ที่จุด 3 เพื่อเริ่มมินิเกม
			end
		elseif state=="CF_BANK" then moneyAt=tick(); deposit()
		elseif state=="CF_SEND" then
			local _,hrp,hum=getChar(); if not hrp then return end
			if not f.center then
				local g=f.goal or cur
				f.center=findCircle(g) or g
				drawDots(cur,{PathWaypoint.new(V3(f.center.X,cur.Y,f.center.Z),Enum.PathWaypointAction.Walk)})
				clearWay(cur,f.center,cur.Y-(hum.HipHeight+hrp.Size.Y/2))
			end
			local d=V3(f.center.X-cur.X,0,f.center.Z-cur.Z)
			targetPos,waypoints=V3(f.center.X,cur.Y,f.center.Z),{}
			if d.Magnitude>0.6 then -- ขยับเข้ากลางวงกลม
				hrp.CFrame=hrp.CFrame+d.Unit*math.min(d.Magnitude,0.2)
				f.near=f.near or tick()
				if tick()-f.near<4 then return end
			end
			f.at=f.at or tick()
			if tick()-f.at>10 then -- ยืนครบ 10 วิ เงินยังไม่เข้า แปลว่าผิดจุด
				local mp=findDelivery(f.before) -- ป้ายย้ายไปจุดใหม่ ให้ตามป้าย
				if mp and (not f.mark or flat(mp,f.mark)>6) then f.mark=mp; go("CF_SEND",mp); return end
				f.i+=1
				if f.list[f.i] then go("CF_SEND",f.list[f.i])
				elseif f.pass<2 then send(2) -- ยังถือถาดอยู่ วนหาอีกรอบ
				else backToBrew() end
			end
		end
	end
end)() -- จบส่วนฟาร์มกาแฟ (แยกเป็นฟังก์ชัน ไม่ให้ local เกิน 200)
;(function() -- ต่อยกระจกที่ขวางทางให้แตก
	local tries,nextCheck=setmetatable({},{__mode="k"}),0
	local function isGlass(p) return AF.isGlass(p) end
	function AF.checkGlass(hrp,hum,aim)
		if AF.glassOn==false or AF.smashing then return end
		local d=V3(aim.X-hrp.Position.X,0,aim.Z-hrp.Position.Z); if d.Magnitude<0.3 then return end
		local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.RespectCanCollide=true; rp.FilterDescendantsInstances={player.Character,trail}
		local part
		for _,h in ipairs({-1,0.5,1.8}) do
			local hit=workspace:Raycast(hrp.Position+V3(0,h,0),d.Unit*math.min(4,d.Magnitude+1),rp)
			if hit and isGlass(hit.Instance) then part=hit.Instance; break end
		end
		if not part then return end
		if (tries[part] or 0)>=2 then -- ต่อยสองชุดไม่แตก: ห้ามทะลุ จำเป็นกำแพงแล้วอ้อม
			if tick()>=nextCheck then
				nextCheck=tick()+2
				AF.walls=AF.walls or {}; table.insert(AF.walls,{p=hrp.Position+d.Unit*2,t=tick()})
				if targetPos then task.spawn(calcPath,targetPos) end
			end
			return true
		end
		tries[part]=(tries[part] or 0)+1
		AF.smashing=true
		local face=V3(part.Position.X,hrp.Position.Y,part.Position.Z)
		hrp.CFrame=CFrame.lookAt(hrp.Position,hrp.Position+d.Unit)
		hum:MoveTo(hrp.Position)
		task.spawn(function()
			pcall(function()
				local tool
				for _,box in ipairs({player.Character,player:FindFirstChildOfClass("Backpack")}) do
					for _,t in ipairs(box:GetChildren()) do
						local n=t.Name:lower()
						if t:IsA("Tool") and (n:find("fist") or n:find("punch") or n:find("หมัด") or n:find("combat")) then tool=t end
					end
				end
				local prev=player.Character:FindFirstChildOfClass("Tool")
				if tool and tool~=prev then hum:EquipTool(tool); task.wait(0.2) end
				for i=1,3 do
					if not part.Parent or not isGlass(part) then break end
					if tool then tool:Activate()
					else
						local vim,v=game:GetService("VirtualInputManager"),workspace.CurrentCamera.ViewportSize
						vim:SendMouseButtonEvent(v.X*0.65,v.Y*0.45,0,true,game,0); task.wait(0.05)
						vim:SendMouseButtonEvent(v.X*0.65,v.Y*0.45,0,false,game,0)
					end
					task.wait(0.45)
				end
				if tool and prev~=tool then if prev and prev.Parent then hum:EquipTool(prev) else hum:UnequipTools() end end
			end)
			AF.smashing=false
		end)
	end
end)()
;(function() -- กันตาย: เลือดเหลือน้อย ย้ายตัวลงใต้พื้น จนเลือดกลับมา
	local DEPTH,MAXTIME=25,60
	local home,hideAt,since,lock=nil,nil,0,false
	local parts={}
	AF.safeOn=false
	local function leave(hrp)
		AF.hiding=false
		for p,v in pairs(parts) do if p.Parent then p.CanCollide=v end end
		table.clear(parts)
		if hrp and home then
			hrp.CFrame=home+V3(0,1,0); hrp.AssemblyLinearVelocity=V3(0,0,0)
			if running and targetPos then task.spawn(calcPath,targetPos) end
		end
		home=nil
	end
	RunService.Stepped:Connect(function()
		if not AF.hiding then return end
		local ch=player.Character; if not ch then return end
		for _,p in ipairs(ch:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then parts[p]=true; p.CanCollide=false end
		end
	end)
	RunService.Heartbeat:Connect(function()
		local c,hrp,hum=getChar()
		if not c or hum.Health<=0 then if AF.hiding then leave() end; lock=false; return end
		local low=CFG.SafeHp or 1
		local back=math.max(30,low+15)
		if hum.Health>=back then lock=false end
		if not AF.hiding then
			if AF.safeOn and not lock and hum.Health<=low+0.5 then
				home,since=hrp.CFrame,tick()
				hideAt=hrp.CFrame-V3(0,DEPTH,0)
				AF.hiding=true
			end
			return
		end
		moneyAt=tick() -- ไม่ให้ระบบรีเซ็ตเพราะเงินไม่เข้า
		hrp.CFrame=hideAt; hrp.AssemblyLinearVelocity=V3(0,0,0); hrp.AssemblyAngularVelocity=V3(0,0,0)
		if not AF.safeOn or hum.Health>=back or tick()-since>MAXTIME then
			lock=hum.Health<back -- เลือดยังไม่ฟื้น: ไม่มุดซ้ำ
			leave(hrp)
		end
	end)
end)()
;(function() -- สวนกลับ: ตีเฉพาะคนที่อยู่ในระยะหมัดตอนที่เราโดนตี
	local RANGE=7
	local lastHp,lastHum,target,untilT,nextHit,prevTool=nil,nil,nil,0,0,nil
	AF.counterOn=true
	local function alive(plr,from)
		local ch=plr and plr.Parent and plr.Character
		local h=ch and ch:FindFirstChildOfClass("Humanoid")
		local r=ch and ch:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health>0 and not ch:FindFirstChildOfClass("ForceField") then return r,(r.Position-from).Magnitude end
	end
	local BLADE={"knife","katana","sword","machete","axe","blade","dagger","มีด","ดาบ","ขวาน"}
	local BLUNT={"bat","pipe","crowbar","hammer","club","wrench","shovel","ไม้","ท่อ","ค้อน"}
	local FIST={"fist","punch","combat","หมัด"}
	local function findWeapon() -- มีด/ดาบก่อน แล้วอาวุธทุบ สุดท้ายหมัด
		local tools={}
		for _,box in ipairs({player.Character,player:FindFirstChildOfClass("Backpack")}) do
			for _,t in ipairs(box:GetChildren()) do if t:IsA("Tool") then tools[#tools+1]=t end end
		end
		for _,list in ipairs({BLADE,BLUNT,FIST}) do
			for _,t in ipairs(tools) do
				local n=t.Name:lower()
				for _,w in ipairs(list) do if n:find(w,1,true) then return t end end
			end
		end
		if not AF.toolsShown then
			AF.toolsShown=true
			local names={}; for _,t in ipairs(tools) do names[#names+1]=t.Name end
			warn("[ISoGod] ไม่รู้จักอาวุธ รายชื่อ Tool: "..table.concat(names,", "))
		end
	end
	-- อาวุธ: ส่งคำสั่งใส่จากกระเป๋า b2 (ครั้งเดียวต่อชีวิต) แล้วกดช่อง 2 ถือ
	local armed,drawn,angle,turn=nil,false,0,1
	local function key(k)
		pcall(function()
			local vim=game:GetService("VirtualInputManager")
			vim:SendKeyEvent(true,k,false,game); vim:SendKeyEvent(false,k,false,game)
		end)
	end
	local function holdWeapon(c)
		drawn=true
		task.spawn(function()
			if armed~=c then
				armed=c
				reqServer({"inv.equip",{from="b2"}})
				task.wait(0.35)
			end
			if drawn then key(Enum.KeyCode.Two) end
		end)
	end
	local function stop(hum)
		target,AF.fighting=nil,false
		if drawn and hum then key(Enum.KeyCode.One) end -- จบแล้วกลับไปช่อง 1
		drawn=false
	end
	AF.orbitOn,AF.backOn=false,true
	local function orbit(hrp,center,dt)
		if AF.orbitOn then
			local R,SPEED=4.5,16
			angle+=turn*dt*SPEED/R
			local goal=V3(center.X+math.cos(angle)*R,hrp.Position.Y,center.Z+math.sin(angle)*R)
			local d=goal-hrp.Position
			local step=d.Magnitude>0 and d.Unit*math.min(d.Magnitude,SPEED*dt) or V3(0,0,0)
			local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.RespectCanCollide=true
			rp.FilterDescendantsInstances={player.Character,target.Character,trail}
			if step.Magnitude>0.01 then
				if workspace:Raycast(hrp.Position,step.Unit*2,rp) then turn=-turn -- ชนของ: หมุนกลับทาง
				else hrp.CFrame=hrp.CFrame+step end
			end
		end
		local look=V3(center.X,hrp.Position.Y,center.Z)
		if (look-hrp.Position).Magnitude>0.5 then hrp.CFrame=CFrame.lookAt(hrp.Position,look) end
	end
	local function isDown(plr,r) -- เดาว่าล้มแล้ว จากสถานะ/ท่าทาง/ปุ่ม X
		local ch=plr.Character
		local h=ch:FindFirstChildOfClass("Humanoid")
		for _,o in ipairs({plr,ch,h}) do
			for k,v in pairs(o:GetAttributes()) do
				local n=k:lower()
				if v==true and (n:find("down") or n:find("knock") or n:find("ragdoll")) then return true end
			end
		end
		for _,d in ipairs(ch:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled and d.KeyboardKeyCode==Enum.KeyCode.X then return true,d end
		end
		return h.Health<=1.5 or h.PlatformStand or r.CFrame.UpVector.Y<0.4
	end
	local function moveNear(hrp,goal,face,dt)
		local d=V3(goal.X,hrp.Position.Y,goal.Z)-hrp.Position
		if d.Magnitude>0.2 then
			local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.RespectCanCollide=true
			rp.FilterDescendantsInstances={player.Character,target.Character,trail}
			if not workspace:Raycast(hrp.Position,d,rp) then hrp.CFrame=hrp.CFrame+d.Unit*math.min(d.Magnitude,24*dt) end
		end
		local look=V3(face.X,hrp.Position.Y,face.Z)
		if (look-hrp.Position).Magnitude>0.5 then hrp.CFrame=CFrame.lookAt(hrp.Position,look) end
	end
	local downAt,nextX,pressing,lastTHp,startAt=nil,0,false,0,0
	local function findXPrompt(pos,own)
		if own then return own end
		for _,pr in ipairs(prompts) do
			local part=pr.Parent
			if part and pr.Enabled then
				local p=part:IsA("Attachment") and part.WorldPosition or part:IsA("BasePart") and part.Position or part:IsA("Model") and part:GetPivot().Position
				local t=(pr.ActionText.." "..pr.ObjectText):lower()
				if p and (p-pos).Magnitude<8 and (pr.KeyboardKeyCode==Enum.KeyCode.X or t:find("finish") or t:find("execute")) then return pr end
			end
		end
	end
	local function findXButton() -- ปุ่ม X / Finish บนจอ (มือถือ)
		for _,d in ipairs(player.PlayerGui:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
				local t=d.Text:lower():gsub("%s","")
				if t=="x" or t:find("finish") then
					local b=d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
					local gui=d:FindFirstAncestorOfClass("ScreenGui")
					local shown=b~=nil and gui~=nil and gui.Enabled and gui.Name~="ISoGodToggle"
					local o=b
					while shown and o and o:IsA("GuiObject") do shown=o.Visible; o=o.Parent end
					-- ข้ามปุ่มปิดหน้าต่าง: เอาเฉพาะปุ่มที่อยู่ครึ่งล่างของจอ หรือเขียนว่า finish
					if shown and (t:find("finish") or b.AbsolutePosition.Y>workspace.CurrentCamera.ViewportSize.Y*0.4) then return b end
				end
			end
		end
	end
	local function pressX(prompt)
		pressing=true
		local pos=target and target.Character and target.Character:GetPivot().Position
		task.spawn(function()
			pcall(function()
				local vim=game:GetService("VirtualInputManager")
				local pr=pos and findXPrompt(pos,prompt)
				local hold=(pr and math.max(origHold[pr] or pr.HoldDuration,0.3) or 1.2)+0.3
				if pr then
					if type(fireproximityprompt)=="function" then fireproximityprompt(pr) end
					pr.HoldDuration=hold-0.3; pr:InputHoldBegin(); task.wait(hold); pr:InputHoldEnd()
				end
				local b=findXButton()
				if b then
					local at=b.AbsolutePosition+b.AbsoluteSize/2+game:GetService("GuiService"):GetGuiInset()
					vim:SendMouseButtonEvent(at.X,at.Y,0,true,game,0); task.wait(hold)
					vim:SendMouseButtonEvent(at.X,at.Y,0,false,game,0)
				end
				if type(keypress)=="function" then keypress(0x58); task.wait(hold); keyrelease(0x58)
				else vim:SendKeyEvent(true,Enum.KeyCode.X,false,game); task.wait(hold); vim:SendKeyEvent(false,Enum.KeyCode.X,false,game) end
			end)
			pressing=false
		end)
	end
	RunService.Heartbeat:Connect(function(dt)
		local c,hrp,hum=getChar()
		if not c or not AF.counterOn or AF.hiding or hum.Health<=0 then if AF.fighting then stop() end; target=nil; lastHum=nil; return end
		if hum~=lastHum then lastHum,lastHp=hum,hum.Health end
		if hum.Health<lastHp-0.5 then -- โดนตี: หาคนที่ใกล้สุดในระยะหมัด
			local best,bd=nil,RANGE
			for _,p in ipairs(game:GetService("Players"):GetPlayers()) do
				if p~=player then
					local r,d=alive(p,hrp.Position)
					if r and d<=bd then best,bd=p,d end
				end
			end
			if best and AF.isAlly and AF.isAlly(best) then best=nil end -- พวกเดียวกัน ไม่สวนกลับ (และไม่ไปตีคนอื่นแทน)
			if best and (not target or best==target) then
				if not target then
					local r=best.Character.HumanoidRootPart
					angle=math.atan2(hrp.Position.Z-r.Position.Z,hrp.Position.X-r.Position.X)
					downAt,startAt,lastTHp=nil,tick(),best.Character:FindFirstChildOfClass("Humanoid").Health
				end
				target,untilT=best,tick()+4
			end
		end
		lastHp=hum.Health
		if not target then return end
		local r,d=alive(target,hrp.Position)
		if not r or d>RANGE+4 or tick()>untilT or tick()-startAt>20 then stop(hum); return end
		AF.fighting=true
		local down,prompt=isDown(target,r)
		if down then -- ล้มแล้ว: เข้าไปใกล้ กด X (ไม่เกิน 6 วิ)
			downAt=downAt or tick()
			untilT=tick()+1
			if tick()-downAt>10 then stop(hum); return end
			local away=(hrp.Position-r.Position)*V3(1,0,1)
			away=away.Magnitude>0.1 and away.Unit or V3(1,0,0)
			moveNear(hrp,r.Position+away*2,r.Position,dt)
			if d<=5 and not pressing and tick()>=nextX then nextX=tick()+2; pressX(prompt) end
			return
		end
		local th=target.Character:FindFirstChildOfClass("Humanoid").Health
		if th<lastTHp then untilT=tick()+4 end -- ยังตีโดนอยู่ ตามต่อ
		lastTHp=th
		if AF.backOn then
			local back=(r.CFrame.LookVector*V3(1,0,1))
			back=back.Magnitude>0.1 and back.Unit or V3(0,0,1)
			moveNear(hrp,r.Position-back*2.5,r.Position,dt)
		else orbit(hrp,r.Position,dt) end
		if not drawn then holdWeapon(c) end
		if tick()>=nextHit then
			nextHit=tick()+0.3
			local tool=c:FindFirstChildOfClass("Tool")
			if tool then tool:Activate()
			else pcall(function()
				local vp=workspace.CurrentCamera.ViewportSize
				local vim=game:GetService("VirtualInputManager")
				vim:SendMouseButtonEvent(vp.X*0.65,vp.Y*0.45,0,true,game,0)
				vim:SendMouseButtonEvent(vp.X*0.65,vp.Y*0.45,0,false,game,0)
			end) end
		end
	end)
end)()
;(function() -- ติดซ้ำที่เดิม: ลอยข้ามสิ่งกีดขวางเตี้ยๆ (โต๊ะ เก้าอี้ รั้ว) ส่วนกำแพงสูงไม่ข้าม
	local MAX=7
	local lastPosn,lastT=nil,0
	function AF.tryHop(hrp,hum,aim)
		local pos=hrp.Position
		local again=lastPosn and tick()-lastT<6 and flat(pos,lastPosn)<3
		lastPosn,lastT=pos,tick()
		if not again or AF.smashing then return false end
		local d=V3(aim.X-pos.X,0,aim.Z-pos.Z); if d.Magnitude<0.3 then return false end; d=d.Unit
		local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.RespectCanCollide=true; rp.FilterDescendantsInstances={player.Character,trail}
		local stand=hum.HipHeight+hrp.Size.Y/2
		local feet=pos.Y-stand
		local hit,top=false,nil
		for h=0.5,MAX,0.5 do
			if workspace:Raycast(V3(pos.X,feet+h,pos.Z),d*4,rp) then hit,top=true,nil
			elseif hit and not top then top=feet+h end
		end
		if not top then return false end
		local y=top+stand+0.8
		if workspace:Raycast(pos,V3(0,y-pos.Y+2,0),rp) then return false end -- มีเพดาน/กันสาดบัง
		AF.smashing=true
		task.spawn(function()
			pcall(function()
				local t0,moved=tick(),0
				while moved<5 and tick()-t0<1.5 and hrp.Parent and running do
					local dt=RunService.Heartbeat:Wait()
					hrp.AssemblyLinearVelocity=V3(0,0,0)
					if hrp.Position.Y<y-0.1 then
						hrp.CFrame=hrp.CFrame+V3(0,math.min(22*dt,y-hrp.Position.Y),0)
					else
						if workspace:Raycast(hrp.Position,d*2,rp) then break end
						local step=math.min(14*dt,5-moved); hrp.CFrame=hrp.CFrame+d*step; moved+=step
					end
				end
			end)
			AF.smashing,lastPosn,AF.walls=false,nil,nil
			if running and targetPos then calcPath(targetPos) end
		end)
		return true
	end
end)()
RunService.Heartbeat:Connect(function(dt)
	if not running or not targetPos then AF.lastFrame=nil; return end
	local c,hrp,hum = getChar(); if not c then AF.lastFrame=nil; return end
	local cur=hrp.Position; local dist=flat(targetPos,cur)
	if not AF.fighting and not pathing and AF.checkGlass(hrp,hum,waypoints[wpIdx] and waypoints[wpIdx].Position or targetPos) then
		hum:MoveTo(cur); hrp.AssemblyLinearVelocity=V3(0,0,0); return
	end
	if AF.fighting or AF.smashing or AF.hiding then AF.lastFrame,stuckT,lastPos=nil,0,nil; if not glideOn then hum:MoveTo(cur) end; return end -- หยุดเดินระหว่างสวนกลับ
	-- โดนเทเลพอร์ต (ตำแหน่งกระโดดผิดปกติในเฟรมเดียว): หยุด แล้วคำนวณเส้นทางใหม่จากจุดที่ถูกย้ายไป
	if AF.tpGuard and not killing and AF.lastFrame and flat(cur,AF.lastFrame)>math.max(CFG.TpDist,45*dt) and tick()-AF.lastTp>1 then
		AF.lastTp,AF.lastFrame = tick(),cur
		warn("[AF] teleport detected -> repath")
		pcall(function() hum:MoveTo(cur); hrp.AssemblyLinearVelocity=V3(0,0,0) end)
		backing=false; calcPath(targetPos); return
	end
	AF.lastFrame=cur
	if not glideOn then hum.WalkSpeed = (sprintOn and shiftDown) and math.max(hum.WalkSpeed,CFG.WalkSpeed) or CFG.WalkSpeed end
	if backing then return end
	if pathing or tick()<moveAt or AF.drawn~=pathToken then -- ยังไม่มีเส้นทาง: ยืนนิ่ง
		if not glideOn then hum:MoveTo(cur) else local v=hrp.AssemblyLinearVelocity; hrp.AssemblyLinearVelocity=V3(0,v.Y,0) end
		stuckT=0; return
	end
	if state=="GO_DROP" and not dropDoneAt and not advancing and (dist>CFG.ArriveDist or not dropFromShelf) and (tick()-lastScan)>=0.5 then
		lastScan=tick(); local found,fpr=findShelf(cur,true)
		if found and (not dropFromShelf or flat(found,targetPos)>4) then dropFromShelf,dropPrompt,arrivedDrop=true,fpr,nil; calcPath(found); return
		elseif found then dropPrompt=fpr end
	end
	if flat(cur,V3(-241.1,13.6,94.1))<3.5 then AF.doorDone=true end
	stuckT+=dt
	if stuckT>=0.9 then stuckT=0
		if lastPos and ((cur-lastPos).Magnitude<1.0 or (waypoints[wpIdx] and AF.progWp==waypoints[wpIdx] and AF.progD-flat(cur,AF.progWp.Position)<0.6)) and dist>CFG.ArriveDist then
			local w=waypoints[wpIdx]
			if AF.mode=="coffee" and AF.tryHop(hrp,hum,w and w.Position or targetPos) then lastPos=nil; return end
			if AF.mode=="coffee" and w and flat(w.Position,cur)>1 then -- ชนอะไรที่มองไม่เห็น: จำไว้แล้วอ้อม
				AF.walls=AF.walls or {}
				table.insert(AF.walls,{p=cur+(w.Position-cur)*V3(1,0,1)*(math.min(2,flat(w.Position,cur))/flat(w.Position,cur)),t=tick()})
				if #AF.walls>30 then table.remove(AF.walls,1) end
			end
			if not AF.noLift then hum.Jump=true end; lastPos=cur; backoff(); return end
		lastPos=cur
		AF.progWp=waypoints[wpIdx]; AF.progD=AF.progWp and flat(cur,AF.progWp.Position) or 0
	end
	local wp=waypoints[wpIdx]
	if hum.Sit then hum.Sit=false; hum.Jump=true end -- เผลอนั่งเก้าอี้ให้ลุก
	if dist>CFG.ArriveDist and not AF.noLift then obstacleJump(hrp,hum,wp and wp.Position or targetPos) end
	if wp then
		if wp.Action==Enum.PathWaypointAction.Jump then hum.Jump=true end
		if AF.segWp~=wp then AF.segWp,AF.segFrom=wp,(wpIdx>1 and waypoints[wpIdx-1] and waypoints[wpIdx-1].Position) or cur end
		local aim=wp.Position -- เดินตามเส้นนำทางทีละจุด ไม่ตัดมุม
		local ab=V3(aim.X-AF.segFrom.X,0,aim.Z-AF.segFrom.Z)
		if ab.Magnitude>0.5 then
			local t=math.clamp(V3(cur.X-AF.segFrom.X,0,cur.Z-AF.segFrom.Z):Dot(ab)/ab:Dot(ab),0,1)
			local on=AF.segFrom+ab*t
			local off=flat(cur,on)
			if off>6 and tick()-(AF.replanAt or 0)>2 then AF.replanAt=tick(); calcPath(targetPos); return end
			if off>1.2 then aim=V3(on.X,cur.Y,on.Z)+ab.Unit*0.8 end -- หลุดเส้น: กลับเข้าเส้นก่อน
		end
		if glideOn and not AF.noLift then AF.glideAssist(hrp,hum,dt,aim) end
		moveTo(hrp,hum,aim,dt); if flat(wp.Position,hrp.Position)<=(glideOn and 0.6 or 1.8) then wpIdx+=1 end
	else
		if dist>CFG.ArriveDist+1.5 then -- หมดเส้นแล้วแต่ยังไกล: ห้ามพุ่งตรง ถ้ามีอะไรบัง
			local p=RaycastParams.new(); p.FilterType=Enum.RaycastFilterType.Exclude; p.RespectCanCollide=true; p.FilterDescendantsInstances={player.Character,trail}
			if workspace:Raycast(cur,V3(targetPos.X-cur.X,0,targetPos.Z-cur.Z),p) then
				if not glideOn then hum:MoveTo(cur) end
				if tick()-(AF.replanAt or 0)>1.5 then AF.replanAt=tick(); calcPath(targetPos) end
				return
			end
			waypoints[wpIdx]=PathWaypoint.new(targetPos,Enum.PathWaypointAction.Walk) -- วาดเส้นก่อนแล้วค่อยเดิน
			drawDots(cur,{waypoints[wpIdx]}); return
		end
		if glideOn and not AF.noLift then AF.glideAssist(hrp,hum,dt,targetPos) end
		moveTo(hrp,hum,targetPos,dt)
	end
	if dist>CFG.ArriveDist then return end
	moveTo(hrp,hum,targetPos,dt,false,1.5)
	if state=="GO_BOX2" then
		if wantBank and not bankAuto and not advancing then bankAuto=true; goNext("GO_BANK1",nil,0); return end
		if advancing then return end
		if boxPressCount==0 and countCarried()==0 then -- จำสภาพตัวตอนมือเปล่าไว้เทียบ
			AF.base,AF.baseChar={},player.Character
			for _,d in ipairs(bodyParts()) do AF.base[d]=true end
			AF.got,AF.gotAt=0,0
		end
		local have,want=carried(),wantBoxes()
		if have>(AF.got or 0) then AF.got,AF.gotAt=have,boxPressCount end
		-- ไปส่งเมื่อมีกล่องในมือจริง: ครบจำนวน หรือกดต่ออีก 3 ครั้งแล้วไม่เพิ่ม
		if have>0 and (have>=want or boxPressCount-(AF.gotAt or 0)>=3) then
			boxesHeld,peakSeen,extraTries,lastDropPos=have,0,0,nil; AF.boxNote=nil; goNext("GO_DROP",nil,0)
		elseif pressE(findPrompt(cur,targetPos,30), CFG.Box2Cd) then
			boxPressCount+=1
			AF.boxNote=(have==0 and boxPressCount>3) and "กดแล้วแต่ยังไม่มีกล่องในมือ" or nil
		end
	elseif state=="GO_DROP" then
		if not dropDoneAt and not advancing and carried()==0 then boxesHeld,boxPressCount=0,0; arrivedDrop=nil; goNext("GO_BOX2",nil,0); return end
		if not dropDoneAt and not advancing and tick()-(AF.shelfAt or 0)>=1 then
			AF.shelfAt=tick()
			local _,hrp=getChar()
			local spot,fpr=findShelf(hrp.Position,true)
			AF.shelfSeen=spot~=nil
			if spot then
				dropFromShelf,dropPrompt=true,fpr
				if flat(spot,targetPos)>4 then arrivedDrop,dropSawPrompt,goneSince=nil,false,nil; calcPath(spot); return end
			end
		end
		arrivedDrop = arrivedDrop or tick()
		if not dropDoneAt then
			local pr
			if dropPrompt then pr=(dropPrompt.Parent and dropPrompt.Enabled and dropPrompt:IsDescendantOf(workspace)) and dropPrompt or nil
			else pr=findDropPrompt(cur,targetPos) end
			if pr then dropSawPrompt=true; if (origHold[pr] or 0)>0 then holdPrompt(pr) else pressE(pr,CFG.DropCd) end elseif not dropSawPrompt then pressE(nil,CFG.DropCd) end
			if dropSawPrompt and not pr then goneSince = goneSince or tick() else goneSince=nil end
			local stayed,n = tick()-arrivedDrop, countCarried(); if n>peakSeen then peakSeen=n end
			local promptGone = goneSince and (tick()-goneSince)>=CFG.DropGone
			if (peakSeen>0 and n<peakSeen) or (stayed>=CFG.DropMin and promptGone) or stayed>=CFG.DropMax then dropDoneAt,lastDropPos=tick(),targetPos
			elseif not AF.shelfSeen and not dropFromShelf and not dropSawPrompt and not advancing and stayed>=2 then
				dropIdx = dropIdx % #CFG.DropSpots + 1; goNext("GO_DROP",nil,0.3); return
			end
		end
		if dropDoneAt and not advancing and (tick()-dropDoneAt)>=CFG.DropDone then
			local n=carried(); boxesHeld=n==0 and 0 or math.max(1,boxesHeld-1)
			peakSeen=n
			goNext(boxesHeld>0 and "GO_DROP" or "GO_BOX2",nil,0)
		end
	elseif state:sub(1,3)=="CF_" then AF.coffeeStep(cur)
	elseif state=="GO_START" then
		if not advancing then moneyAt=tick(); goNext("GO_JOB",nil,0.3) end -- ถึงแล้ว เริ่มจับเวลาเงินจากตรงนี้
	elseif state=="GO_JOB" then
		if hasJob() then forceJob,jobTries=false,0; AF.afterJob(0.2)
		elseif not holdBusy and tick()-lastPress>=2.5 then
			local pr=findPrompt(cur,targetPos,28)
			if pr then
				if (pr.ActionText..pr.ObjectText):find("จบงาน",1,true) then forceJob,jobTries=false,0; AF.afterJob(0.2) -- ปุ่มจบงาน = รับงานอยู่แล้ว ห้ามกด
				else
					lastPress=tick(); jobTries+=1; holdPrompt(pr)
					if jobTries>=2 and fireproximityprompt then pcall(fireproximityprompt,pr) end
					AF.jobNote="กดรับงานครั้งที่ "..jobTries
				end
			else lastPress=tick(); AF.jobNote="ไม่เจอปุ่มรับงานตรงนี้" end
		end
	elseif state=="GO_BANK1" then goNext("GO_BANK2",nil,0.3)
	elseif state=="GO_BANK2" then doBank()
	elseif state=="GO_ATM" and not advancing then doAtm()
	elseif state=="GO_SHOP" and not advancing then doShop()
	end
end)
task.spawn(function()
	while task.wait(0.5) do
		if running or tapMode then applyHold() end
		if needRestart and getChar() then needRestart=false; task.wait(0.75)
			if running then if getChar() then setFarm(true); forceJob=true; jobNeed=CFG.JobHolds; syncUI(); if moveAt>0 then moveAt=math.max(moveAt,tick()+CFG.RespawnDelay) end else needRestart=true end end
		end
		if running and (state=="GO_BOX2" or state=="GO_DROP") and not hasJob() then
			AF.noBoxJobAt=AF.noBoxJobAt or tick()
			if tick()-AF.noBoxJobAt>=3 then AF.noBoxJobAt=nil; jobTries=0; goNext("GO_JOB",nil,0) end
		else AF.noBoxJobAt=nil end
		money = getMoney() or money
		if money>lastMoney then moneyAt=tick() -- นับเฉพาะเงินเข้า
			if AF.moneySeen and running and state~="GO_ATM" and state~="GO_SHOP" then AF.earned+=money-lastMoney end
		end
		if getMoney() then AF.moneySeen=true end
		lastMoney=money
		local shop = state=="GO_ATM" or state=="GO_SHOP"
		if shop then moneyAt=tick() end
		if state=="GO_START" or state=="CF_START" then moneyAt=tick() end -- ระหว่างเดินมาจุดเริ่ม ไม่นับเวลา
		if running and not killing and state~="RESPAWN" and tick()-moneyAt>CFG.NoMoneyTimeout then
			moneyAt=tick(); AF.resets+=1; warn("[AF] no money timeout -> reset character"); killChar()
		end
		if running and not wantBank and not bankAuto and not shop and money>=CFG.BankTh and tick()>bankCooldown then wantBank=true end
		if tick()-dAt>2 then dAt=tick(); dNeed=needDolly() end
			lbl.Text = state.." $"..money.." h="..boxesHeld.." Lv"..(getLevel() or "?").."x"..wantBoxes().." J:"..(hasJob() and "Y" or "N").." D:"..(dNeed and "N" or "Y"..ownSrc)
	end
end)
local deadSince,lastRespawnReq=nil,0
task.spawn(function()
	while task.wait(0.3) do
		local c=player.Character; local h=c and c:FindFirstChildOfClass("Humanoid")
		local dead = (not c) or (h and (h.Health<=0 or h:GetState()==Enum.HumanoidStateType.Dead))
		if not dead then deadSince=nil
		else
			if not deadSince then deadSince=tick(); onDeath() end
			if autoRespawn and tick()-deadSince>=1 and tick()-lastRespawnReq>=2 then lastRespawnReq=tick(); task.spawn(reqServer,{"respawn"}) end
		end
	end
end)

warn("[AF] HOOD SIDE AUTOFARM v30d loaded")
;(function() task.defer(function() if AF.loadSaved then AF.loadSaved() end end) end)()

-- ===== v31e: สูตรฟาร์ม กล่อง 1 ชม. -> กาแฟ 2 ชม. (วนซ้ำ) + เริ่มเองอัตโนมัติ =====
;(function()
	local PLAN={{mode="box",name="ฟาร์มกล่อง",secs=3600},{mode="coffee",name="ฟาร์มกาแฟ",secs=7200}}
	local idx,phaseSecs,total,switching,enabled=1,0,0,false,false
	local BOX_MODE=2 -- 1=มือถือกล่อง 2=รถเข็นกล่อง 3=รถเข็นลัง
	boxMode=BOX_MODE
	for _,d in ipairs(CFG.Dollies) do d.on=false end -- ไม่ซื้อรถเข็น
	glideOn,AF.openPath,AF.safeOn,AF.hideName=true,true,false,false
	CFG.PathRadius,CFG.BankTh=4,2000

	-- กดปุ่ม Quit Job ก่อนเปลี่ยนอาชีพ
	local function quitButton()
		for _,d in ipairs(player.PlayerGui:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and (clean(d.Text):find("quit job",1,true) or clean(d.Text):find("เลิกงาน",1,true)) and shown(d) then
				return d:IsA("TextButton") and d or d:FindFirstAncestorWhichIsA("GuiButton") or d
			end
		end
	end
	local function quitJob()
		for _=1,3 do
			local b=quitButton(); if not b then return true end
			if firesignal and b:IsA("GuiButton") then
				pcall(firesignal,b.MouseButton1Click); pcall(firesignal,b.Activated)
			else
				local p=b.AbsolutePosition+b.AbsoluteSize/2+game:GetService("GuiService"):GetGuiInset()
				pcall(function() VIM:SendMouseButtonEvent(p.X,p.Y,0,true,game,0); task.wait(0.05); VIM:SendMouseButtonEvent(p.X,p.Y,0,false,game,0) end)
			end
			task.wait(1.5)
		end
		return quitButton()==nil
	end
	local function startPhase()
		AF.mode=PLAN[idx].mode; setFarm(true); AF.sync()
	end
	local function nextPhase()
		switching=true
		task.spawn(function()
			setFarm(false); task.wait(0.5)
			if not quitJob() then warn("[AF] quit job ไม่สำเร็จ กรุณากดเอง") end
			idx,phaseSecs=idx % #PLAN+1,0
			if enabled then startPhase() end
			switching=false
		end)
	end

	local function activity()
		if switching then return "กำลังเปลี่ยนอาชีพ" end
		if killing then return "กำลังรีเซ็ตตัวละคร" end
		if not running then return "หยุดอยู่" end
		local names={RESPAWN="รอเกิดใหม่",GO_START="เดินไปจุดเริ่มต้น",CF_START="เดินไปจุดเริ่มต้น",CF_JOB="รับงานกาแฟ",CF_BREW="ชงกาแฟ",CF_SEND="ส่งกาแฟ",CF_BANK="ฝากเงิน",
			GO_JOB="รับงานกล่อง",GO_BOX2="รับกล่อง",GO_DROP="วางกล่อง",GO_BANK1="เดินไปฝากเงิน",GO_BANK2="ฝากเงิน",GO_ATM="ถอนเงิน",GO_SHOP=AF.mode=="coffee" and "ซื้อผ้ากันเปื้อน" or "ซื้อรถเข็น"}
		if state=="GO_JOB" and AF.jobNote then return AF.jobNote end
		if state=="GO_BOX2" and AF.boxNote then return AF.boxNote end
		return names[state] or "เตรียมตัว"
	end
	local function hms(t) t=math.floor(t); return ("%02d:%02d:%02d"):format(t//3600,t//60%60,t%60) end

	-- ===== รายงานเข้า Discord (ห้ามแชร์ลิงก์นี้) =====
	local WEBHOOK="https://discord.com/api/webhooks/1587727593434779678/rHrVhEFtSqV19o57tGPjw72gCP5Qe_ImQpUe9r_zH5AXGF5fh5MioLjrt7G13SGj9wDo"
	local REPORT_EVERY=3600
	local boxT,cfT,nextSend,lastHour,avatar=0,0,5,0,nil
	local http=(syn and syn.request) or http_request or request or (fluxus and fluxus.request)
	local Http=game:GetService("HttpService")
	local function dur(t) return ("%02d ชม. %02d นาที"):format(t//3600,t//60%60) end
	local function comma(n)
		local v=tostring(math.floor(n))
		return (v:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^(%-?),","%1"))
	end
	local function report()
		if not http then panel.hook.Text="Discord: ตัวรันไม่รองรับ request"; return end
		if not avatar then pcall(function()
			local raw=game:HttpGet("https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds="..player.UserId.."&size=150x150&format=Png")
			avatar=Http:JSONDecode(raw).data[1].imageUrl
		end) end
		local hr=math.floor(total/3600)
		local text=table.concat({
			"👤 ชื่อผู้เล่น: ||"..player.Name.."||",
			"⏱️ เวลาการฟาร์ม: "..dur(total),
			"💰 เงินที่ฟาร์มได้: $"..comma(AF.earned),
			"📦 เวลาฟาร์มกล่อง: "..dur(boxT),
			"☕ เวลาฟาร์มกาแฟ: "..dur(cfT),
			"🔔 สถานะแจ้งเตือน: "..(hr<1 and "ยังไม่ครบ 1 ชั่วโมง" or "ครบ "..hr.." ชั่วโมงแล้ว ✅"),
		},"\n")
		local embed={title="📊 รายงานสถานะการฟาร์ม",description=text,color=4638574}
		if avatar then embed.thumbnail={url=avatar} end
		local ok,res=pcall(http,{Url=WEBHOOK,Method="POST",Headers={["Content-Type"]="application/json"},
			Body=Http:JSONEncode({embeds={embed},allowed_mentions={parse={}}})})
		local code=ok and res and res.StatusCode
		panel.hook.Text=(code==200 or code==204) and "Discord: ส่งแล้ว "..os.date("%H:%M") or "Discord: ส่งไม่สำเร็จ "..tostring(code or res)
	end

	panel.btn.Activated:Connect(function()
		if switching then return end
		enabled=not enabled
		panel.btn.Text=enabled and "หยุด" or "เริ่ม"
		if enabled then startPhase() else setFarm(false) end
	end)
	task.spawn(function()
		local prev=tick()
		while task.wait(0.5) do
			local now=tick(); local dt=now-prev; prev=now
			if running then
				total+=dt
				if AF.mode=="coffee" then cfT+=dt else boxT+=dt end
				-- ส่งรายงาน: ครั้งแรก แล้วทุก 1 ชั่วโมง
				local hr=math.floor(total/3600)
				if total>=nextSend or hr>lastHour then nextSend,lastHour=total+REPORT_EVERY,hr; task.spawn(report) end
			end
			if enabled and running and not switching then
				phaseSecs+=dt
				local over=phaseSecs-PLAN[idx].secs
				local idle=state=="GO_BOX2" or state=="CF_BREW"
				local busy=advancing or bankBusy or tradeBusy or killing or (AF.cf and AF.cf.game)
				-- รอจังหวะว่าง ถ้าเกิน 2 นาทียังไม่ว่างให้เปลี่ยนเลย
				if over>=0 and ((idle and not busy) or over>=120) then nextPhase() end
			end
			panel.act.Text="ตอนนี้: "..activity()
			panel.lv.Text=AF.mode=="coffee" and "เลเวลกาแฟ: "..(AF.cfLv or "ยังอ่านไม่ได้") or "เลเวลกล่อง: "..(getLevel() or "ยังอ่านไม่ได้").." → ยก "..wantBoxes().." กล่อง"
			panel.money.Text="เงินที่ฟาร์มได้: $"..math.floor(AF.earned)
			panel.clock.Text="เวลาฟาร์ม: "..hms(total)
			panel.phase.Text=PLAN[idx].name.." เหลือ "..hms(math.max(0,PLAN[idx].secs-phaseSecs))
		end
	end)
	task.delay(2,function() if not enabled then enabled=true; startPhase() end end)
end)()

-- ===== FPS Booster (เปิดเองตอนรัน) =====
;(function()
	local Lighting=game:GetService("Lighting")
	local CLEAN_INTERVAL,BATCH_SIZE=0.5,140
	local isBoosted,loopRunning,saved,mats=false,false,{},{}
	local KEYS={"GlobalShadows","Brightness","ClockTime","Ambient","OutdoorAmbient","FogEnd","FogStart","EnvironmentSpecularScale","EnvironmentDiffuseScale"}
	local pg=player:WaitForChild("PlayerGui")
	if pg:FindFirstChild("FPSBoosterUI") then pg.FPSBoosterUI:Destroy() end
	local function lighting()
		if not next(saved) then for _,k in ipairs(KEYS) do saved[k]=Lighting[k] end end
		pcall(function()
			Lighting.GlobalShadows=false
			Lighting.FogStart,Lighting.FogEnd=1e6,1e6
			Lighting.EnvironmentSpecularScale,Lighting.EnvironmentDiffuseScale=0,0
			local night=Lighting.ClockTime<6 or Lighting.ClockTime>18
			Lighting.Ambient=night and C(175,185,205) or C(165,172,185)
			Lighting.OutdoorAmbient=night and C(190,200,220) or C(185,192,205)
			Lighting.Brightness=night and 3.2 or 2.2
			for _,o in ipairs(Lighting:GetChildren()) do
				if o:IsA("PostEffect") or o:IsA("Atmosphere") or o:IsA("Clouds") then o:Destroy() end
			end
		end)
	end
	local REMOVE={"ParticleEmitter","Trail","Beam","Smoke","Fire","Sparkles","Explosion","Decal","Texture","PointLight","SpotLight","SurfaceLight"}
	local function optimize(o)
		if o:IsDescendantOf(trail) then return end -- ไม่แตะลูกศรนำทาง
		local ch=player.Character
		if ch and o:IsDescendantOf(ch) then if o:IsA("BasePart") then o.CastShadow=false end; return end
		for _,c in ipairs(REMOVE) do if o:IsA(c) then pcall(o.Destroy,o); return end end
		if o:IsA("BasePart") then pcall(function()
			o.CastShadow=false
			if o.Material~=Enum.Material.Glass then -- เก็บกระจกไว้ ระบบหาทางใช้ตรวจ
				if mats[o]==nil then mats[o]=o.Material end
				o.Material=Enum.Material.SmoothPlastic
			end
			if o:IsA("MeshPart") then o.TextureID="" end
		end) end
	end
	local function loop()
		if loopRunning then return end; loopRunning=true
		task.spawn(function()
			while isBoosted do
				lighting()
				for i,o in ipairs(workspace:GetDescendants()) do
					if not isBoosted then break end
					optimize(o)
					if i%BATCH_SIZE==0 then RunService.Heartbeat:Wait() end
				end
				task.wait(CLEAN_INTERVAL)
			end
			loopRunning=false
		end)
	end
	isBoosted=true; loop()
end)()

-- ===== ค่าย ISOGOD + ถือช่อง 1 =====
;(function()
	-- ใส่ชื่อผู้ใช้ (ไม่ใช่ชื่อที่แสดง) ของคนในค่าย
	local ALLIES={"username1","username2"}
	local set={}; for _,n in ipairs(ALLIES) do set[n:lower()]=true end
	function AF.isAlly(p) return set[p.Name:lower()]==true end
	local pg=player:WaitForChild("PlayerGui")
	for _,g in ipairs(pg:GetChildren()) do if g.Name=="ISoGodAlly" then g:Destroy() end end
	local icons={}
	local Players=game:GetService("Players")
	Players.PlayerRemoving:Connect(function(p) if icons[p] then icons[p]:Destroy(); icons[p]=nil end end)
	task.spawn(function()
		while task.wait(1) do
			for _,p in ipairs(Players:GetPlayers()) do
				local head=p~=player and AF.isAlly(p) and p.Character and p.Character:FindFirstChild("Head")
				local g=icons[p]
				if head and (not g or not g.Parent or g.Adornee~=head) then
					if g then g:Destroy() end
					g=Instance.new("BillboardGui"); g.Name,g.Adornee,g.AlwaysOnTop,g.ResetOnSpawn="ISoGodAlly",head,true,false
					g.Size,g.StudsOffset=UDim2.fromOffset(36,36),Vector3.new(0,3,0)
					local img=Instance.new("ImageLabel"); img.Size,img.BackgroundTransparency,img.Image=UDim2.fromScale(1,1),1,AF.logo
					Instance.new("UICorner",img).CornerRadius=UDim.new(1,0)
					img.Parent=g; g.Parent=pg; icons[p]=g
				end
			end
		end
	end)
	-- มือว่างเมื่อไหร่ กดช่อง 1 (ถ้าถือของอื่นอยู่ เช่น แก้วกาแฟ จะไม่สลับ)
	task.spawn(function()
		while task.wait(1) do
			local c=player.Character
			local h=c and c:FindFirstChildOfClass("Humanoid")
			local pack=player:FindFirstChildOfClass("Backpack")
			if h and h.Health>0 and not AF.fighting and not AF.smashing and not c:FindFirstChildOfClass("Tool") and pack and pack:FindFirstChildOfClass("Tool") then
				pcall(function() VIM:SendKeyEvent(true,Enum.KeyCode.One,false,game); VIM:SendKeyEvent(false,Enum.KeyCode.One,false,game) end)
			end
		end
	end)
end)()
