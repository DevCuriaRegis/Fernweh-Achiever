-- Exercise the real Target, Sync, Protocol, API, icon and alert code with a
-- native session capture. Only the Windows frame, clock and audio API are fake.
local cold,warm,realm=assert(arg[1]),assert(arg[2]),assert(arg[3])
local now,sounds,shown,commands=0,0,0,{}
function GetTime() return now end
time,date=os.time,os.date
function UnitFactionGroup() return "Alliance" end
function UnitGUID() return "ordinary-player" end
function UnitName() return "Ivwin" end
function GetBuildInfo() return "2.4.3","8606" end
function GetRealmName() return realm end
function GetLocale() return "enGB" end
function InCombatLockdown() return false end
function SendChatMessage(text) commands[#commands+1]=text end
bit={band=function(a,b) assert(b==2); return a%4>=2 and 2 or 0 end}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function() end}
function PlaySoundFile(path,channel)
    assert(path==[[Interface\AddOns\Achiever\sounds\AchievementEarned.mp3]] and channel=="SFX")
    sounds=sounds+1
end
local function widget()
    local f={events={},scripts={}}
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:UnregisterAllEvents() self.events={} end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:GetScript(k) return self.scripts[k] end
    function f:SetText(v) self.text=v end
    function f:SetTexture(v) self.texture=v end
    function f:SetPoint(...) self.point={...} end
    function f:Hide() self.shown=false end
    function f:IsShown() return self.shown end
    function f:Show() self.shown=true; shown=shown+1 end
    function f:EnableMouse(v) self.mouse=v end
    return f
end
function CreateFrame(kind,name,parent,template)
    local f=widget()
    if name and template=="AchievementAlertFrameTemplate" then
        function f:GetName() return name end
        _G[name]=f
        for _,part in ipairs({"Glow","Shine","IconTexture","Name"}) do _G[name..part]=widget() end
        _G[name.."Shield"]={points=widget(),icon=widget()}
        AchievementAlertFrame_OnLoad(f)
    end
    return f
end
function AchievementShield_SetPoints(points,field) field:SetText(points) end
local function fire(e,...)
    if Achiever.events[e] then Achiever.scripts.OnEvent(Achiever,e,...) end
end
local function tick()
    now=now+.01
    if Achiever.scripts.OnUpdate then Achiever.scripts.OnUpdate(Achiever,.01) end
end
local function login(rev)
    commands={}
    for _,name in ipairs({"Achiever_data","Achiever","Target","Protocol","Origin","Sync","iconTable","api","myAlertFrames"}) do
        dofile("Achiever/"..name..".lua")
    end
    assert(Achiever.target.mode=="token" and Achiever.target.realm==realm and
        Achiever.target.origin=="CHAT_MSG_ADDON" and Achiever.target.trace==false)
    fire("ADDON_LOADED","Achiever")
    fire("PLAYER_ENTERING_WORLD")
    for i=1,400 do if #commands>0 then break end; tick() end
    assert(#commands==1 and commands[1]==".achievements syncAchiever "..achieverSyncCache.serial.." "..rev)
end
local D,W="CHAT_MSG_ADDON","CHAT_MSG_WHISPER"
local function server(s) fire(D,s,"","WHISPER","") end
local function blocked(s)
    fire(W,s,"")
    fire(W,s,"Other")
    fire(D,s,"","WHISPER","Ivwin")
    fire(D,s,"","WHISPER","Other")
    fire(D,s,"","WHISPER",nil)
    fire(D,s,"name","WHISPER","")
    fire(D,s,nil,"WHISPER","")
    fire(D,s,"","PARTY","")
    fire(D,"ACHI",s,"WHISPER","")
    tick()
end
local function stream(path,live)
    local ae,count=nil,0
    local token=tostring(achieverSyncCache.serial)
    for line in io.lines(path) do
        line=line:gsub("^(ACHI#BEGIN#)%d+;",function(p) return p..token..";" end)
                 :gsub("^(ACHI#END#)%d+;",function(p) return p..token..";" end)
        if count==0 then
            assert(line:match("^ACHI#BEGIN#"))
            blocked(line)
            assert(not Achiever.available)
        end
        server(line)
        count=count+1
        if line:match("^ACHI#END#") then
            tick()
            assert(Achiever.available)
            blocked("ACHI#INVALIDATE#"..token)
            assert(Achiever.available)
            if live then
                blocked("ACHI#AE#1157;123")
                blocked("ACHI#ACU#3680;1157;1;123")
                assert(not Achiever.progress.achievements[1157] and sounds==0 and shown==0)
                assert(not Achiever.progress.criteria[3680] or Achiever.progress.criteria[3680].counter==0)
            end
        elseif line:match("^ACHI#AE#1157;") then
            assert(live and not ae)
            ae=line
        end
        if count%8==0 then tick() end
    end
    for i=1,10 do tick() end
    if live then server(assert(ae)); tick() end
    assert(Achiever.available and GetTotalAchievementPoints()==10)
    assert(#Achiever.db.criteria.byAchievement[347]==422)
    assert(Achiever.progress.achievements[1157] and Achiever.progress.criteria[12698].counter==10)
    assert(shown==1 and sounds==1)
    print("PASS native capture",count,live and "cold and earned" or "warm, no alert replay")
end
login(0)
stream(cold,true)
assert(AchievementAlertFrame1.mouse==false and AchievementAlertFrame1.id==1157)
assert(AchievementAlertFrame1Name.text=="Duel-icious" and AchievementAlertFrame1Shield.points.text==10)
assert(AchievementAlertFrame1IconTexture.texture and AchievementAlertFrame1.scripts.OnUpdate)
fire("PLAYER_LOGOUT")
login(16)
stream(warm,false)
print("PASS generated target, rejected sender/shape controls, one popup and one SFX call, 10 points")
