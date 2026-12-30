local A=Achiever
local P=A.protocol
local categoriesChanged,dirty,due
local lastWarning = -10
local function diagnostic(reason)
    if achieverDBpc.debug=="enabled" and GetTime()-lastWarning >= 5 then
        lastWarning = GetTime()
        DEFAULT_CHAT_FRAME:AddMessage("Achiever: "..reason)
    end
end
local function refresh()
    if not AchievementFrame or not AchievementFrame:IsShown() then return end
    if categoriesChanged then
        AchievementFrameCategories_GetCategoryList()
        categoriesChanged = false
    end
    STAT_FUNCTIONS.lastCategory = nil
    AchievementFrameHeaderPoints:SetText(A.available and GetTotalAchievementPoints() or "--")
    AchievementFrameCategories_Update()
    if AchievementFrameSummary:IsVisible() then
        AchievementFrameSummary_Update()
        for _, bar in pairs(Achiever.achievementFrameSummaryCategorySubscribers) do
            AchievementFrameSummaryCategory_OnShow(bar)
        end
    else
        AchievementFrame_ForceUpdate()
    end
end
local function changed()
    Achiever.revision = (Achiever.revision or 0)+1
    if not dirty and AchievementFrame and AchievementFrame:IsShown() then
        dirty, due = true, GetTime()+0.25
        A:wake()
    end
end
local function notify(id)
    if not A:visible(id) then return end
    if not pcall(AlertFrame_ShowAchievementEarned,id) then diagnostic("notification failed") end
end

-- Only committed wire rows are saved. Indexes, queues and partial transfers
-- are local to this Lua session. No character identifier goes on the wire.
local kinds={"CA","AC","CR"}
local names={deferred="Waiting for combat to end",CA="Categories",AC="Achievements",CR="Criteria",wait="Waiting for BEGIN",
    character="Character",cache="Checking cache",done="Complete",legacy="Legacy • no END",
    off="Sync off",failed="Incomplete"}
local state,reason="off","No request"
local mode,scope,side,started,token,requested,lastStart,lastProgress
local identity,origin,deferred
local function inCombat()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end
local cachedDB,character,invalidated,scopeLost
local cache,stage,expected,revision,replay,attempt,section,lastID
local seen={CA=0,AC=0,CR=0,CH_CR=0,CH_AC=0}
local rejected,sourceReject,highWater=0,0,0
local sources={CHAT_MSG_ADDON=0,CHAT_MSG_WHISPER=0}
local longest,lastMarker=0,"-"
local pending,pendingCount={},0
local progressCounts={}
local live,liveCounts
local queue,head,size,bytes={},1,0,0
local statusDue=0
local function msg(s) DEFAULT_CHAT_FRAME:AddMessage("Achiever • "..s) end
local function active()
    return state=="wait" or state=="cache" or state=="character" or P.sections[state]~=nil
end
function A:hint()
    if scopeLost then return "Identity changed. Reload the UI." end
    if state=="off" then return "Synchronization is off. See /acsync." end
    if cache and not A.available and active() then return "Provisional cache. Waiting for server confirmation." end
    if invalidated then return "Server reset. Use /acsync full to recover." end
    if state=="failed" then return mode=="token" and "Incomplete. Check /acsync before /acsync full." or "Incomplete. Reconnect with a clean login." end
    return "Waiting for verified achievement data."
end
local function counts()
    if requested and requested==revision and cache and state=="character" then return "Verified cache • r"..revision end
    local t={}
    for i,k in ipairs(kinds) do
        t[i]=k.." "..seen[k]..(expected and expected[k] and "/"..expected[k] or "")
    end
    return table.concat(t,"   ")
end
function A:statusUI()
    if not AchievementFrame or not AchievementFrame:IsShown() then return end
    local label=AchievementFrameSummaryAchievementsHeaderTitle
    if label then
        if state=="done" then label:SetText(LATEST_UNLOCKED_ACHIEVEMENTS)
        elseif state=="failed" then label:SetText((A.available and "Cached • " or "Incomplete • ")..reason.." • /acsync")
        else label:SetText(names[state].."   "..counts()) end
    end
    if not A.available and AchievementFrameSummaryAchievementsEmptyText then
        AchievementFrameSummaryAchievementsEmptyText:SetText(A:hint())
    end
end
local function transition(nextState,why)
    state,reason,statusDue=nextState,why,0
    A:wake()
end
local function clearQueue() queue,head,size,bytes={},1,0,0 end
local withdraw
local function stop(why)
    deferred=nil
    A:UnregisterEvent("PLAYER_REGEN_ENABLED")
    pending,pendingCount={},0
    stage,replay,live,liveCounts=nil,nil,nil,nil
    clearQueue()
    if A.available then withdraw() end
    transition("failed",why)
    diagnostic(why)
end
local function reject(why)
    rejected=rejected+1
    stop(why)
end
local function resetCounts()
    seen={CA=0,AC=0,CR=0,CH_CR=0,CH_AC=0}
    section,lastID,lastMarker=1,0,"-"
end
local function validTotals(t)
    if type(t)~="table" then return false end
    for _,k in ipairs(kinds) do
        if type(t[k])~="number" or not P.number(t[k],0,P.limits[k]) then return false end
    end
    return true
end
local function emptyProgress() return {criteria={},achievements={}} end
local function totals() return {criteria=0,achievements=0} end
local function newStage(full)
    stage={wireBytes=0,progress=emptyProgress(),last={},db=full and P.empty() or cachedDB}
    if full then stage.rows={CA={},AC={},CR={}} end
end
local function addStatic(kind,payload,fromDisk)
    if type(payload)~="string" then return false end
    stage.wireBytes=stage.wireBytes+#payload
    if stage.wireBytes>16777216 then return false end
    local r=P.parse(kind,payload)
    if not r or r.n~=seen[kind]+1 or r.n>r.c or r.n>P.limits[kind] then return false end
    if mode=="token" and r.id<=lastID then return false end
    if expected[kind] and expected[kind]~=r.c then return false end
    if kind=="AC" and ((r.faction~=-1 and r.faction~=side) or not stage.db.categories.data[r.categoryId]) then return false end
    expected[kind]=r.c
    if not P.insert(stage.db,kind,r) then return false end
    seen[kind],lastID=seen[kind]+1,r.id
    if not fromDisk and mode=="token" then stage.rows[kind][seen[kind]]=payload end
    return true
end
local function publish(db)
    A.db,A.available,categoriesChanged=db,true,true
    changed()
    for id in pairs(pending) do
        if A:visible(id) and A.progress.achievements[id] then
            notify(id)
        end
    end
    pending,pendingCount={},0
end
local function saveCache()
    local store=achieverSyncCache
    cache={schema=3,revision=revision,counts=expected,rows=stage.rows,complete=true}
    store.entries[scope]=cache
    -- Keep the newest four realm/locale/faction combinations.
    local recent={scope}
    for i=1,4 do
        local key=store.recent[i]
        if key~=scope and store.entries[key] and #recent<4 then recent[#recent+1]=key end
    end
    local keep={}
    for _,key in ipairs(recent) do keep[key]=store.entries[key] end
    store.entries,store.recent=keep,recent
end
local function put(data,n,key,id,row,tie)
    local old=data[key][id]
    if not old then
        if n[key]>=P.limits[key] then return false end
        n[key]=n[key]+1
    elseif old.date>row.date or (old.date==row.date and not tie) then return true end
    data[key][id]=row
    return true
end
local function validOwner(db,id,r)
    local cr=db.criteria.data[id]
    return cr and cr.achievementId==r.achievementId
end
local function dismiss()
    for i=1,5 do
        local f=_G["AchievementAlertFrame"..i]
        if f then
            f:SetScript("OnUpdate",nil)
            f.id,f.state=nil,nil
            f:Hide()
        end
    end
end
withdraw=function()
    A.available=false
    A.db=P.empty()
    A.progress=emptyProgress()
    pending,pendingCount,progressCounts={},0,totals()
    categoriesChanged=true
    if AchievementFrameAchievements then AchievementFrameAchievements.selection=nil end
    if AchievementFrameAchievementsObjectives then AchievementFrameAchievementsObjectives.id=nil end
    pcall(dismiss)
    changed()
end
local function invalidate()
    invalidated=true
    achieverDBpc.criteria,achieverDBpc.achievements={},{}
    achieverDBpc.binding=nil
    seen.CH_AC,seen.CH_CR=0,0
    local shown=A.available
    stop("Server reset")
    if not shown then withdraw() end
    if AchievementFrame and AchievementFrame:IsShown() then
        dirty=false
        pcall(refresh)
    end
end
local function onLive(kind,r)
    local key=kind=="AE" and "achievements" or "criteria"
    local id=r.id
    r.id=nil
    if live then
        -- Hold until END. An ACU can precede its CR or even BEGIN.
        if key=="criteria" and (state=="character" or (stage and stage.db.criteria.data[id])) and not validOwner(stage.db,id,r) then
            rejected=rejected+1
            return
        end
        if not put(live,liveCounts,key,id,r,true) then return reject("Live overlay limit") end
        if kind=="AE" and not pending[id] and pendingCount<64 then
            pending[id],pendingCount=true,pendingCount+1
        end
        return
    end
    if mode=="token" and state~="done" then return end
    if key=="criteria" and mode=="legacy" and stage then
        if not put(stage.progress,progressCounts,key,id,r,true) then reject("Legacy live limit") end
        return
    end
    if key=="criteria" and (not A.available or not validOwner(A.db,id,r)) then
        rejected=rejected+1
        return
    end
    local old=A.progress[key][id]
    if not put(A.progress,progressCounts,key,id,r,true) then return reject("Progress limit") end
    if A.progress[key][id]~=r then return end
    if kind=="AE" and not old then
        if A.available then notify(id)
        elseif pendingCount<64 and not pending[id] then pending[id],pendingCount=true,pendingCount+1 end
    end
    if A.available and (not old or old.date~=r.date or old.counter~=r.counter) then changed() end
end
local function commit(r)
    if r.revision~=revision or r.progress~=seen.CH_CR or r.earned~=seen.CH_AC then return reject("END mismatch") end
    local n={criteria=r.progress,achievements=r.earned}
    -- Do not replay an already committed award during a manual resync.
    local bound=achieverDBpc.binding
    if bound and bound.scope==scope and bound.character==character and bound.revision==revision
        and type(achieverDBpc.achievements)=="table" then
        for id in pairs(pending) do
            local old=achieverDBpc.achievements[id]
            if type(old)=="table" and old.date==live.achievements[id].date then pending[id]=nil end
        end
    end
    for key,list in pairs(live) do
        for id,v in pairs(list) do
            if key=="criteria" and not validOwner(stage.db,id,v) then
                rejected=rejected+1
            elseif not put(stage.progress,n,key,id,v,true) then return reject("Merge limit") end
        end
    end
    if stage.rows then saveCache() end
    achieverDBpc.criteria,achieverDBpc.achievements=stage.progress.criteria,stage.progress.achievements
    achieverDBpc.binding={scope=scope,character=character,revision=revision}
    A.progress=stage.progress
    cachedDB=stage.db
    progressCounts=n
    local db=stage.db
    stage,live,liveCounts=nil,nil,nil
    transition("done","Matching END")
    publish(db)
end
local function begin(r)
    if not validTotals(r) or (r.full==1)~=(requested~=r.revision) then return reject("BEGIN mismatch") end
    local binding=achieverDBpc.binding
    if binding and binding.revision~=r.revision then
        achieverDBpc.criteria,achieverDBpc.achievements={},{}
        achieverDBpc.binding=nil
    end

    revision=r.revision
    expected={CA=r.CA,AC=r.AC,CR=r.CR}
    if r.full==0 then
        if not cache or not cachedDB or cache.revision~=revision then return reject("Cache miss") end
        for _,k in ipairs(kinds) do
            if cache.counts[k]~=expected[k] then return reject("Cache counts differ") end
        end
        newStage(false)
        transition("character","Cache hit")
    else
        newStage(true)
        transition("CA","Full transfer")
    end
end
local function snapshot(kind,r)
    local key=kind=="CH_AC" and "achievements" or "criteria"
    local id=r.id
    r.id=nil
    if state=="legacy" then
        if kind=="CH_CR" and not A.db.criteria.data[id] then rejected=rejected+1; return end
        if not put(A.progress,progressCounts,key,id,r,false) then return reject("Legacy limit") end
        changed()
    else
        if kind=="CH_CR" and not stage.db.criteria.data[id] then return reject("Unknown criterion") end
        if (kind=="CH_CR" and seen.CH_AC>0) or id<=(stage.last[kind] or 0)
            or seen[kind]>=P.limits[key] then return reject("Snapshot order") end
        stage.last[kind]=id
        stage.progress[key][id]=r
    end
    seen[kind]=seen[kind]+1
end
local function marker(k,r)
    if r.revision~=revision then return reject("Marker revision") end
    -- Old AC advertises the total before faction filtering. It cannot prove
    -- completeness. Only expose it provisionally in this legacy session.
    if (mode=="token" or k~="AC") and seen[k]~=(expected[k] or 0) then return reject(k.." incomplete") end
    if mode=="legacy" and seen[k]==0 then return reject(k.." empty") end
    lastMarker=k.."V"
    stage.db[P.sections[k]].version=revision
    section,lastID=section+1,0
    if kinds[section] then transition(kinds[section],"Received "..k.."V")
    elseif mode=="legacy" then
        local db=stage.db
        for id,v in pairs(stage.progress.criteria) do
            if validOwner(db,id,v) then A.progress.criteria[id]=v
            else progressCounts.criteria=progressCounts.criteria-1; rejected=rejected+1 end
        end
        stage=nil
        transition("legacy","Provisional only • no END")
        publish(db)
    else transition("character","All static markers") end
end
local function receive(line)
    local kind,payload=line:match("^ACHI#([A-Z_]+)#(.*)$")
    -- Apply live messages in FIFO order under the same frame budget as snapshots.
    -- They are not snapshot progress and must not extend its timeout.
    if kind=="AE" or kind=="ACU" then
        local row=P.parse(kind,payload)
        if row then onLive(kind,row) else rejected=rejected+1; diagnostic("Invalid live row") end
        return
    end
    if kind=="BEGIN" or kind=="END" then
        if mode~="token" then return end
        local r=P.parse(kind,payload)
        if not r then return reject("Malformed boundary") end
        if r.token~=token then return end
        if kind=="BEGIN" and state=="wait" then begin(r)
        elseif kind=="END" and state=="character" then commit(r)
        elseif active() then return reject("Unexpected boundary")
        else return end
    elseif state=="wait" or state=="done" or state=="failed" then return
    elseif P.sections[state] and kind==state then
        if not addStatic(kind,payload,false) then return reject(state.." invalid row") end
    elseif P.sections[state] and kind==state.."V" then
        local r=P.parse(kind,payload)
        if not r then return reject("Invalid marker") end
        marker(state,r)
    elseif (state=="character" or state=="legacy") and (kind=="CH_CR" or kind=="CH_AC") then
        local r=P.parse(kind,payload)
        if not r then return reject("Invalid snapshot") end
        snapshot(kind,r)
    else return reject("Unexpected section") end
    lastProgress=GetTime()
end

local function loseScope()
    scopeLost=true
    cache,cachedDB,token=nil,nil,nil
    stop("Identity changed")
    A:listen(false)
end
local function request(force,retry)
    local current,id=identity()
    if scopeLost or current~=scope or id~=character then return loseScope() end
    if inCombat() then
        if not retry then
            deferred={force=force}
            A:RegisterEvent("PLAYER_REGEN_ENABLED")
            transition("deferred","No request sent")
        end
        return
    end
    local now=GetTime()
    if lastStart and now-lastStart<5 then return end
    if not retry and A.available then withdraw() end
    invalidated=false
    lastStart,lastProgress=now,now
    resetCounts()
    clearQueue()
    expected,revision={},nil
    local command
    if mode=="legacy" then
        revision=1
        newStage(true)
        transition("CA","Legacy request")
        command=".achievements enableAchiever 0"
    else
        if not retry then
            live,liveCounts=emptyProgress(),totals()
            attempt=1
        else attempt=2 end
        local store=achieverSyncCache
        local seed=P.number(store.serial,1,2147483647) or math.floor((time()+now*1000)%2147483647)
        token=seed%2147483647+1
        store.serial=token
        requested=(not force and cache and cache.revision) or 0
        transition("wait",retry and "One retry" or "Request sent")
        command=string.format(".achievements syncAchiever %d %d",token,requested)
    end
    if not pcall(SendChatMessage,command) then stop("Send failed") end
end
local function cold()
    stage,replay,cache=nil,nil,nil
    request(true,false)
end
local function checkCache()
    local c=achieverSyncCache.entries[scope]
    if type(c)~="table" or c.schema~=3 or c.complete~=true or type(c.revision)~="number"
        or not P.number(c.revision,1,2147483647) or not validTotals(c.counts) or type(c.rows)~="table" then
        return cold()
    end
    for _,k in ipairs(kinds) do
        if type(c.rows[k])~="table" or #c.rows[k]~=c.counts[k] then return cold() end
    end
    replay,expected=c,c.counts
    newStage(true)
    resetCounts()
    transition("cache","Rechecking static rows")
end
local function replayBatch()
    local remaining=65536
    for i=1,48 do
        if remaining<=0 then return end
        local k=kinds[section]
        if not k then
            cache,replay=replay,nil
            local db=stage.db
            stage=nil
            cachedDB=db
            return request(false,false)
        elseif seen[k]==expected[k] then
            stage.db[P.sections[k]].version=replay.revision
            section,lastID=section+1,0
        else
            local payload=replay.rows[k][seen[k]+1]
            if not addStatic(k,payload,true) then rejected=rejected+1; return cold() end
            remaining=remaining-#payload
        end
    end
end

-- The proposed transport is an untabbed server whisper with zero GUIDs.
-- Do not accept named players, prefix/body joins, or a missing sender field.
local function incoming(event,...)
    if A.tracing then A:observe(event,...) end
    if not mode or scopeLost or deferred then return end
    local line,arg2,arg3,arg4=...
    if type(line)~="string" or line:sub(1,5)~="ACHI#" then return end
    local trusted=(event=="CHAT_MSG_WHISPER" and arg2=="") or
        (event=="CHAT_MSG_ADDON" and arg2=="" and arg3=="WHISPER" and arg4=="")
    if not trusted or event~=origin then sourceReject=sourceReject+1; return end
    sources[event]=sources[event]+1
    longest=math.max(longest,#line)
    if #line>16384 then
        if active() then return reject("Message too long") end
        rejected=rejected+1
        return
    end
    -- Reset takes precedence over an already queued END, even after commit.
    if line:sub(1,16)=="ACHI#INVALIDATE#" then
        local digits=line:match("^ACHI#INVALIDATE#(%d+)$")
        local t=digits and P.number(digits,1,2147483647)
        if not t then rejected=rejected+1
        elseif mode=="token" and t==token and not invalidated then invalidate() end
        return
    end
    if invalidated or state=="failed" or state=="cache" then return end
    if state=="done" and line:sub(1,8)~="ACHI#AE#" and line:sub(1,9)~="ACHI#ACU#" then return end
    if size>=8192 or bytes+#line>8388608 then return reject("Receive queue full") end
    queue[(head-1+size)%8192+1]=line
    size,bytes=size+1,bytes+#line
    highWater=math.max(highWater,size)
    A:wake()
end
local function step()
    if replay then replayBatch() end
    local processed,workBytes=0,0
    while size>0 and processed<48 and workBytes<65536 do
        local line=queue[head]
        queue[head]=nil
        head,size,bytes=head%8192+1,size-1,bytes-#line
        processed=processed+1
        workBytes=workBytes+#line
        receive(line)
    end
    local now=GetTime()
    if active() and not replay then
        if state=="wait" and now-lastStart>=6 then
            if now-lastStart>=120 then stop("No BEGIN")
            elseif attempt==1 and size==0 and not inCombat() then request(requested==0,true) end
        elseif now-lastProgress>=120 then stop("Timeout in "..names[state]) end
    end
    if dirty and now>=due then
        dirty=false
        if not pcall(refresh) then diagnostic("Display refresh failed") end
    end
    if now>=statusDue or (not active() and size==0) then
        statusDue=now+0.4
        if not pcall(A.statusUI,A) then diagnostic("Status unavailable") end
    end
    if not active() and size==0 and not dirty then A:SetScript("OnUpdate",nil) end
end
local function tick()
    if not pcall(step) then
        stop("Processing error")
        A:SetScript("OnUpdate",nil)
    end
end
function A:wake()
    if not self:GetScript("OnUpdate") then self:SetScript("OnUpdate",tick) end
end
local function initialize()
    A.db=P.empty()
    if type(achieverDBpc)~="table" then achieverDBpc={} end
    local pc=achieverDBpc
    pc.debug=pc.debug or "disabled"
    pc.standalone=pc.standalone or "disabled"
    pc.buttonsmall=pc.buttonsmall or "disabled"
    -- Saved character maps are archival until a fresh END. Never rehydrate
    -- counters from a previous identity, timer epoch or unverified revision.
    A.progress=emptyProgress()
    progressCounts=totals()
end
identity=function()
    local faction=UnitFactionGroup("player")
    local realm=GetRealmName()
    local t=A.target
    local id=UnitGUID and UnitGUID("player") or UnitName("player")
    if not realm or not faction or type(id)~="string" or id=="" then return end
    local endpoint=""
    if GetCVar then
        local ok,value=pcall(GetCVar,"realmList")
        if ok and type(value)=="string" then endpoint=value end
    end
    local function part(s) return tostring(#s)..":"..s end
    return "IE3/8606/"..part(t.mode)..part(t.operator)..part(endpoint)..part(realm)..part(GetLocale())..part(faction),id
end
local function start()
    started=true
    if A.tracing then A:listen() end
    local t=A.target
    local realm=GetRealmName()
    local faction=UnitFactionGroup("player")
    local _,build=GetBuildInfo()
    if not t or type(t.operator)~="string" or (t.mode~="legacy" and t.mode~="token") or t.operator=="" or not realm
        or realm=="" or realm~=t.realm or tonumber(build)~=8606
        or (faction~="Horde" and faction~="Alliance") then
        return transition("off","Check Target.lua, realm and build")
    end
    side=faction=="Horde" and 0 or 1
    scope,character=identity()
    if not character then return transition("off","No character identity") end
    if t.origin~="CHAT_MSG_WHISPER" and t.origin~="CHAT_MSG_ADDON" then
        return transition("off","No verified server event")
    end
    origin,mode=t.origin,t.mode
    local binding=achieverDBpc.binding
    if mode=="legacy" or type(binding)~="table" or binding.scope~=scope or binding.character~=character or
        not P.number(binding.revision,1,2147483647) then
        achieverDBpc.criteria,achieverDBpc.achievements={},{}
        achieverDBpc.binding=nil
    end
    A:listen(true)
    if mode=="legacy" then return request(true,false) end
    if type(achieverSyncCache)~="table" then achieverSyncCache={} end
    if type(achieverSyncCache.entries)~="table" then achieverSyncCache.entries={} end
    if type(achieverSyncCache.recent)~="table" then achieverSyncCache.recent={} end
    checkCache()
end
local function dispatch(self,event,...)
    if event=="ADDON_LOADED" then
        if (...)=="Achiever" then initialize(); self:UnregisterEvent(event) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        if not started then start()
        elseif mode and not scopeLost then
            local current,id=identity()
            if scope~=current or character~=id then loseScope() end
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        local job=deferred
        deferred=nil
        if job and not scopeLost then request(job.force,false) end
    elseif event=="PLAYER_LOGOUT" then
        -- Keep only previously committed SavedVariables. Never send on logout.
        scopeLost=true
        self:UnregisterAllEvents()
        self:SetScript("OnUpdate",nil)
        self:SetScript("OnEvent",nil)
        clearQueue()
        pending,pendingCount={},0
        stage,replay,live,liveCounts,deferred,cachedDB,cache=nil,nil,nil,nil,nil,nil,nil
        self.available=false
        self.db,self.progress=P.empty(),emptyProgress()
        pcall(dismiss)
    else incoming(event,...) end
end
A:RegisterEvent("ADDON_LOADED")
A:RegisterEvent("PLAYER_ENTERING_WORLD")
A:RegisterEvent("PLAYER_LOGOUT")
A:SetScript("OnEvent",function(...)
    if not pcall(dispatch,...) then stop("Event processing error") end
end)
SLASH_ACHIEVERSYNC1="/acsync"
SlashCmdList.ACHIEVERSYNC=function(input)
    if input=="full" then
        if scopeLost or mode~="token" or not lastStart then return msg("Full recovery requires a verified token session.") end
        if active() or deferred or size>0 or inCombat() or GetTime()-lastStart<5 then return msg("Busy or cooling down. No command sent.") end
        return request(true,false)
    end
    msg((mode or "off").." • "..names[state].." • "..reason)
    msg(counts().."   CH_CR "..seen.CH_CR.."   CH_AC "..seen.CH_AC)
    msg("Cache "..(cache and ("verified r"..cache.revision.." • "..cache.counts.CA.."/"..cache.counts.AC.."/"..cache.counts.CR) or "none in use")..
        " • requested "..(requested or 0).." • stream "..(revision or "-"))
    msg("Rejected "..rejected.." • source blocked "..sourceReject.." • queue peak "..highWater)
    if achieverDBpc.debug=="enabled" then
        msg("Token "..(token or "-").." • last marker "..lastMarker.." • current section ID "..lastID)
        msg("Accepted origin • whisper "..sources.CHAT_MSG_WHISPER.." • addon "..sources.CHAT_MSG_ADDON.." • max bytes "..longest)
    end
    if state=="failed" or state=="off" then msg(A:hint()) end
end
