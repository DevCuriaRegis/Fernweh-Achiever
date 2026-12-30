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
    fire("ADDON_LOADED","Achiever")
    fire("PLAYER_ENTERING_WORLD")
    step()
end
local W,D="CHAT_MSG_WHISPER","CHAT_MSG_ADDON"
-- Inject decoded traffic into an emulated, trusted event. This does not
-- identify the real client event. Bind the captured token to the test session.
loadClient(D)
dofile("Achiever/api.lua")
local n=0
local token=tostring(achieverSyncCache.serial)
for s in io.lines(arg[1]) do
    s=s:gsub("^(ACHI#BEGIN#)%d+;",function(p) return p..token..";" end)
       :gsub("^(ACHI#END#)%d+;",function(p) return p..token..";" end)
    fire(D,s,"","WHISPER","")
    n=n+1
    if n%8==0 then step(.01) end
end
for i=1,20 do step(.01) end
assert(Achiever.available)
assert(#Achiever.db.criteria.byAchievement[347]==422)
assert(GetTotalAchievementPoints()==30)
assert(Achiever.progress.criteria[35].counter==12 and Achiever.progress.achievements[6])
assert(alerts==0)
print("PASS ONE capture",n,"messages, 30 points, partial 12/20, 422 criteria, no replay alert")
