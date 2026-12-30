-- Lua 5.1 offline fixture. Read static messages from replay.py, never the client.
local base, baseline = arg[1].."/", arg[2]=="baseline"
local rows, boundary = {}, nil
for s in io.lines() do
    rows[#rows+1]=s
    if s:match("^ACHI#CR#6997;") then boundary=#rows end
end
assert(#rows==6091 and boundary==68+1+967+1+4211)
assert(rows[boundary]=="ACHI#CR#6997;347;41;33825;0;0;0;0;0;Skullfish Soup;2;0;0;0;397;4211;5053")

local now, sent, messages=10, {}, {}
function GetTime() return now end
function time() return 1000000 end
function UnitFactionGroup() return "Horde" end
function GetRealmName() return "Fixture" end
function UnitGUID() return "offline" end
function GetLocale() return "enGB" end
function GetBuildInfo() return "2.4.3","8606" end
function SendChatMessage(s) sent[#sent+1]=s end
bit={band=function(a,b) assert(b==2); return a%4>=2 and 2 or 0 end}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) messages[#messages+1]=s end}
function CreateFrame()
    local f={events={},scripts={}}
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:GetScript(k) return self.scripts[k] end
    return f
end
local function fire(e,...)
    assert(Achiever.events[e])
    Achiever.scripts.OnEvent(Achiever,e,...)
end
local function tick()
    local update=Achiever.scripts.OnUpdate
    if update then update() end
end
local function loadClient(rev)
    sent={}
    for _,file in ipairs({"Achiever_data","Achiever","Target","Protocol","Origin","Sync","api"}) do
        dofile(base..file..".lua")
    end
    assert(not Achiever.target.trace and (baseline or (Achiever.target.mode=="token" and Achiever.target.origin=="CHAT_MSG_ADDON")))
    Achiever.target={mode="token",origin="CHAT_MSG_ADDON",operator="test",realm=GetRealmName()}
    fire("ADDON_LOADED","Achiever")
    fire("PLAYER_ENTERING_WORLD")
    for i=1,140 do
        if #sent>0 then break end
        assert(not Achiever.available)
        tick()
    end
    assert(#sent==1 and sent[1]==".achievements syncAchiever "..achieverSyncCache.serial.." "..rev)
end
local function status()
    messages={}
    SlashCmdList.ACHIEVERSYNC("")
    return table.concat(messages,"\n")
end
local function incoming(line) fire("CHAT_MSG_ADDON",line,"","WHISPER","") end
local function begin(full)
    incoming("ACHI#BEGIN#"..achieverSyncCache.serial..";16;"..full..";68;967;5053")
    tick()
end
local function finish()
    incoming("ACHI#END#"..achieverSyncCache.serial..";16;1;0")
    tick()
end
local function feed(first,last)
    for i=first,last do
        incoming(rows[i])
        if i%8==0 then tick() end
    end
    tick()
end

loadClient(0)
local P=Achiever.protocol
-- Isolate field parsing from indexing for the actual ID-sorted CR prefix.
local db=P.empty()
for i=68+967+3,boundary-1 do
    assert(P.insert(db,"CR",assert(P.parse("CR",rows[i]:sub(9)))))
end
assert(#db.criteria.byAchievement[347]==256 and db.criteria.data[6996])
local payload=rows[boundary]:sub(9)
local r=assert(P.parse("CR",payload))
assert(r.id==6997 and r.n==4211 and r.c==5053 and r.achievementId==347)
assert(P.insert(P.empty(),"CR",assert(P.parse("CR",payload))))
assert(P.insert(db,"CR",r)==(not baseline))
assert(not P.parse("CR",payload:sub(1,-6)))
assert(not P.parse("CR",payload:gsub("Skullfish Soup","")))
assert(not P.parse("CR",payload:gsub("33825","4294967296")))
assert(not P.parse("CR",payload:gsub("Skullfish Soup","a;b")))
assert(not P.parse("CR",payload:gsub("Skullfish Soup","a#b")))

begin(1)
feed(1,boundary-1)
assert(status():find("CR 4210/5053",1,true))
if not baseline then
    -- A named sender cannot inject even a valid, correctly sequenced row.
    fire("CHAT_MSG_ADDON",rows[boundary],"","WHISPER","named")
    tick()
    assert(status():find("source blocked 1 ",1,true) and status():find("CR 4210/5053",1,true))
end
feed(boundary,boundary)
if baseline then
    assert(status():find("Incomplete • CR invalid row",1,true))
    assert(status():find("CR 4210/5053",1,true))
    assert(status():find("Rejected 1 ",1,true))
    assert(not Achiever.available and not next(achieverSyncCache.entries))
    print("IF5 reproduced: CR 4210/5053, parsed 6997, insertion failed, no publication")
    now=now+6
    SlashCmdList.ACHIEVERSYNC("full")
    begin(1)
    feed(1,boundary)
    assert(status():find("Rejected 2 ",1,true) and status():find("CR 4210/5053",1,true))
    print("IF5 counter reached two after repeating the same failure in one session")
    return
end
assert(status():find("CR 4211/5053",1,true))
feed(boundary+1,#rows)
assert(status():find("CR 5053/5053",1,true))
-- Synthetic progress only. No owner data, no saved files.
incoming("ACHI#CH_CR#6997;3;100")
tick()
assert(not Achiever.available and not next(achieverSyncCache.entries))
finish()
local key,cache=next(achieverSyncCache.entries)
assert(cache.complete and #cache.rows.CR==5053 and cache.rows.CR[4211]==payload)
local function verified()
    assert(Achiever.available and status():find("Rejected 0 ",1,true))
    local cr=Achiever.db.criteria
    assert(GetAchievementNumCriteria(347)==422 and GetStatistic(347)==3)
    local n=0
    for owner,list in pairs(cr.byAchievement) do
        local prev
        for _,id in ipairs(list) do
            local cur=cr.data[id]
            assert(cur.achievementId==owner)
            assert(not prev or prev.order<cur.order or (prev.order==cur.order and prev.id<id))
            prev=cur
            n=n+1
        end
    end
    assert(n==5053 and cr.data[6997].name=="Skullfish Soup")
end
verified()
loadClient(16)
begin(0)
incoming("ACHI#CH_CR#6997;3;100")
tick()
assert(not Achiever.available)
finish()
verified()
print("R1 passed: 6088 static, 5053 CR, all 422 for owner 347, sorted, cold END and warm replay")

-- A damaged full replacement must leave the previous committed cache intact.
now=now+6
SlashCmdList.ACHIEVERSYNC("full")
begin(1)
feed(1,boundary-1)
feed(boundary+1,#rows)
finish()
assert(status():find("Incomplete • CR invalid row",1,true))
assert(not Achiever.available and achieverSyncCache.entries[key]==cache)
assert(cache.rows.CR[4211]==payload)
now=now+6
SlashCmdList.ACHIEVERSYNC("full")
incoming("ACHI#BEGIN#"..achieverSyncCache.serial..";16;1;68;967;65537")
tick()
assert(status():find("BEGIN mismatch",1,true))
assert(not Achiever.available and achieverSyncCache.entries[key]==cache)
-- Unrelated owner, descending order, repeated order keys and duplicate ID.
local other=P.empty()
for i=1,600 do
    local line=i..";81000;41;1;0;0;0;0;0;_;2;0;0;0;"..math.floor((600-i)/2)..";"..i..";600"
    assert(P.insert(other,"CR",assert(P.parse("CR",line))))
    assert(not P.insert(other,"CR",assert(P.parse("CR",line))))
end
local list=other.criteria.byAchievement[81000]
assert(#list==600 and list[1]==599 and list[2]==600 and list[600]==2)
print("R1 passed: missing row withheld, cache preserved, malformed fields and duplicates rejected, 600-row synthetic owner")
