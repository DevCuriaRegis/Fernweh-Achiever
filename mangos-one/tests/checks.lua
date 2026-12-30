-- Lua 5.1 offline protocol and lifecycle checks. No WoW client or sockets.
local now,combat,id,sent,alerts=10,false,"char1",{},0
function GetTime() return now end
time=os.time
function UnitFactionGroup() return "Alliance" end
function GetBuildInfo() return "2.4.3","8606" end
function GetRealmName() return "Fixture" end
function GetLocale() return "enGB" end
function UnitGUID() return id end
function InCombatLockdown() return combat end
function SendChatMessage(line) sent[#sent+1]=line end
function AlertFrame_ShowAchievementEarned() alerts=alerts+1 end
bit={band=function(a,b) assert(b==2); return a%4>=2 and 2 or 0 end}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function() end}
function CreateFrame()
    local f={events={},scripts={}}
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:UnregisterAllEvents() self.events={} end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:GetScript(k) return self.scripts[k] end
    return f
end
local function fire(e,...)
    if Achiever.events[e] then Achiever.scripts.OnEvent(Achiever,e,...) end
end
local function step(delta)
    now=now+(delta or 0)
    if Achiever.scripts.OnUpdate then Achiever.scripts.OnUpdate(Achiever,delta or 0) end
end
local function loadClient(origin)
    sent={}
    for _,name in ipairs({"Achiever_data","Achiever","Target","Protocol","Origin","Sync"}) do
        dofile("Achiever/"..name..".lua")
    end
    if origin then Achiever.target={mode="token",operator="fixture",realm=GetRealmName(),origin=origin} end
    if not origin then Achiever.target={mode="off", origin="", trace=false} end
    fire("ADDON_LOADED","Achiever")
    fire("PLAYER_ENTERING_WORLD")
    step()
end
local W,D="CHAT_MSG_WHISPER","CHAT_MSG_ADDON"
local function row(s) fire(W,"ACHI#"..s,"") end
loadClient()
SlashCmdList.ACHIEVERORIGIN("on")
assert(Achiever.events[W] and Achiever.events[D])
row("PROBE#")
SlashCmdList.ACHIEVERORIGIN("off")
SlashCmdList.ACHIEVERSYNC("full")
assert(not Achiever.events[W] and not Achiever.scripts.OnUpdate and #sent==0)
loadClient("")
assert(#sent==0)
combat=true
loadClient(W)
assert(#sent==0 and not Achiever.scripts.OnUpdate)
combat=false
fire("PLAYER_REGEN_ENABLED")
fire("PLAYER_ENTERING_WORLD")
local t=achieverSyncCache.serial
assert(#sent==1 and sent[1]==".achievements syncAchiever "..t.." 0")
local begin="BEGIN#"..t..";16;1;1;1;1"
fire(W,"ACHI#"..begin,"named")
fire(W,"ACHI#"..begin,nil)
fire(D,"ACHI#"..begin,"","WHISPER","")
row("BEGIN#"..(t+1)..";16;1;1;1;1")
row(begin)
row("CA#1;-1;General;1;1;1")
row("CAV#16")
row("AC#6;-1;0;Level;Reach ten;1;10;1;0;1;_;0;0;1;1")
row("ACV#16")
row("CR#34;6;5;0;10;0;0;0;0;Level;0;0;0;0;1;1;1")
row("CRV#16")
row("ACU#34;6;5;100")
row("CH_CR#34;3;100")
step()
assert(not Achiever.available)
row("END#"..t..";16;1;0")
step()
assert(Achiever.available and Achiever.progress.criteria[34].counter==5)
row("ACU#34;9;3;105")
fire(W,"ACHI#AE#6;101","other")
step()
assert(Achiever.progress.criteria[34].counter==5 and alerts==0)
for i=1,49 do row("ACU#34;6;"..i..";101") end
assert(Achiever.progress.criteria[34].counter==5)
step()
assert(Achiever.progress.criteria[34].counter==48)
row("AE#6;102")
row("AE#6;102")
step()
assert(Achiever.progress.criteria[34].counter==49 and alerts==1 and not Achiever.scripts.OnUpdate)
row("INVALIDATE#"..(t+1))
assert(Achiever.available)
fire("PLAYER_LOGOUT")
assert(not next(Achiever.events) and not next(Achiever.scripts) and achieverDBpc.achievements[6])
loadClient(W)
t=achieverSyncCache.serial
assert(sent[1]==".achievements syncAchiever "..t.." 16" and not Achiever.available)
row("BEGIN#"..t..";16;0;1;1;1")
row("END#"..t..";16;0;0")
row("INVALIDATE#"..t)
step()
assert(not Achiever.available and not achieverDBpc.binding and not Achiever.scripts.OnUpdate)
loadClient(W)
t=achieverSyncCache.serial
row("BEGIN#"..t..";16;0;1;1;1")
row("END#"..t..";16;0;0")
step()
assert(Achiever.available and not next(Achiever.progress.criteria))
step(6)
id="char2"
SlashCmdList.ACHIEVERSYNC("full")
assert(#sent==1 and not Achiever.available)
loadClient(D)
step(6)
step(6)
assert(#sent==2)
t=achieverSyncCache.serial
fire(D,"ACHI#BEGIN#"..t..";16;0;1;1;1","","WHISPER","")
fire(D,"ACHI#END#"..t..";16;0;0","","WHISPER","")
step()
assert(Achiever.available and not Achiever.scripts.OnUpdate)
row("INVALIDATE#"..t)
assert(Achiever.available)
fire(D,"ACHI#INVALIDATE#"..t,"","WHISPER","")
assert(not Achiever.available)
print("PASS offline Lua 5.1 fixture: off, trace, combat deferral, origin, ordered commit, live budget, warm replay, logout, scope, retry and reset")
-- A native menu is a sentinel. Only the two private lists may be touched.
local touches=0
local function native() touches=touches+1 end
local function hide(self) self.hidden=true end
dofile("Achiever/myUIDropDownMenu.lua")
for level=1,2 do
    local suffix="DropDownList"..level
    _G[suffix]={Hide=native,numButtons=12}
    _G["my"..suffix]={Hide=hide}
    for i=1,8 do
        _G[suffix.."Button"..i]={Hide=native}
        _G["my"..suffix.."Button"..i]={Hide=hide}
    end
end
myUIDropDownMenu_InitializeHelper({SetHeight=function() end})
myCloseDropDownMenus()
assert(touches==0 and DropDownList1.numButtons==12 and myDropDownList1.hidden and myDropDownList2Button8.hidden)
print("PASS private dropdown initialization and close")
