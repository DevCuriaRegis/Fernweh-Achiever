-- Run with the actual XML scripts supplied by check.py. No client or network.
local scripts = ...
local combat, key
function InCombatLockdown() return combat end
function GetBindingKey(action) assert(action=="TOGGLEACHIEVEMENTS") return key end
SlashCmdList, UIPanelWindows = {}, {}
DEFAULT_CHAT_FRAME = {AddMessage=function() end}
function CreateFrame()
    local f={events={},scripts={}}
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:Show() self.visible=true end
    function f:Hide() self.visible=false end
    function f:IsShown() return self.visible end
    return f
end
GameTooltip = CreateFrame()
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:IsOwned(owner) return self.owner==owner end
function GameTooltip:SetText(s) self.title=s end
function GameTooltip:AddLine(s)
    if s==NEWBIE_TOOLTIP_ACHIEVEMENT then self.newbie=s else self.hint=s end
end

for _,file in ipairs({"Achiever_data","Achiever","Target","Protocol","Origin","Sync","myAchievementUI"}) do
    dofile("Achiever/"..file..".lua")
end
Achiever_Minimap, AchieverBottomButton, AchievementFrame = CreateFrame(), CreateFrame(), CreateFrame()
local b = AchieverBottomButton
function b:RegisterForClicks(left,right)
    assert(left=="LeftButtonUp" and right=="RightButtonUp")
end
function b:SetButtonState(state) self.state=state end
function ShowUIPanel(f) assert(f==AchievementFrame) f:Show() UpdateAchievementsButton() end
function HideUIPanel(f) assert(f==AchievementFrame) f:Hide() UpdateAchievementsButton() end
AchievementFrameComparison = CreateFrame()
AchievementFrameAchievements = {GetWidth=function() return 500 end}
function AchievementFrameBaseTab_OnClick(tab) AchievementFrame.selectedTab=tab end
-- 2.4.3 stock single-point chain. Coordinates are in local frame units.
local bar = {left=0,scale=1}
MainMenuBarArtFrame=bar
function bar:GetLeft() return self.left end
function bar:GetWidth() return 1024 end
function bar:GetEffectiveScale() return self.scale end
local function obstacle(x)
    return {x=x, GetLeft=function(f) return f.x+bar.left end, GetEffectiveScale=bar.GetEffectiveScale,
            scale=1}
end
MainMenuBarPerformanceBarFrame=obstacle(781)
CharacterBag3Slot=obstacle(813)
KeyRingButton=obstacle(790)
ActionBarUpButton={x=538,GetRight=function(f) return bar.left+f.x end,
                   GetEffectiveScale=function() return bar.scale end}
ActionBarDownButton=ActionBarUpButton
ActionButton12={GetRight=function() return bar.left+506 end,GetEffectiveScale=ActionBarUpButton.GetEffectiveScale}
local writes=0
local function micro(f)
    f.scale=1
    function f:GetParent() return bar end
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale() return self.scale*bar.scale end
    function f:GetWidth() return 29 end
    function f:GetHeight() return 58 end
    function f:GetPoint() return unpack(self.anchor) end
    function f:GetNumPoints() return self.points or 1 end
    function f:IsProtected() return self.protected end
    function f:SetScale(v)
        assert(not combat and not self.protected)
        writes=writes+1
        self.scale=v
    end
    function f:SetPoint(p,r,rp,x,y)
        assert(not combat and not self.protected and p=="BOTTOMLEFT" and r~=b)
        assert(self==b or self==CharacterMicroButton or self==QuestLogMicroButton)
        writes=writes+1
        self.anchor={p,r,rp,x,y}
    end
    function f:xy()
        local _,r,edge,x,y = self:GetPoint()
        if r==bar then return bar.left+x*self.scale,y*self.scale end
        local a,c = r:xy()
        return a+(edge=="BOTTOMRIGHT" and r.scale*r:GetWidth() or 0)+x*self.scale,c+y*self.scale
    end
end
micro(b)
local native={}
for i,name in ipairs({"Character","Spellbook","Talent","QuestLog","Socials","LFG","MainMenu","Help"}) do
    local f={visible=true}
    micro(f)
    function f:IsShown() return self.visible end
    _G[name.."MicroButton"]=f
    native[i]=f
    f.anchor=i==1 and {"BOTTOMLEFT",bar,"BOTTOMLEFT",552,2}
        or {"BOTTOMLEFT",native[i-1],"BOTTOMRIGHT",-3,0}
end
local t,q=native[3],native[4]
local after
function UpdateTalentButton() end
function hooksecurefunc(name,fn)
    assert(name=="UpdateTalentButton" and not after)
    after=fn
end
local function talentUpdate(visible)
    t.visible=visible
    q.anchor={"BOTTOMLEFT",t,visible and "BOTTOMRIGHT" or "BOTTOMLEFT",visible and -2 or 0,0}
    if after then after() end
end
talentUpdate(true)
local function close(x,y) assert(math.abs(x-y)<.001, x.." vs "..y) end
local function checkRow()
    local x=bar.left+552
    assert(b.visible and HelpMicroButton.visible)
    local factor=t.visible and 227/237 or 1
    for _,f in ipairs({native[1],native[2],t,b,q,native[5],native[6],native[7],native[8]}) do
        assert(f.visible or f==t)
        close(f.scale,factor)
        if f.visible then
            local left,bottom=f:xy()
            close(left,x)
            close(bottom,2)
            assert(left>bar.left+548 and left+29*factor<=bar.left+779.001)
            x=x+26*factor
        end
    end
end
local function checkRestored()
    assert(not b.visible and HelpMicroButton.visible)
    for _,f in ipairs(native) do assert(f.scale==1) end
    close(native[1]:xy(),bar.left+552)
    local _,ref,edge,x=q:GetPoint()
    assert(ref==t and edge==(t.visible and "BOTTOMRIGHT" or "BOTTOMLEFT") and x==(t.visible and -2 or 0))
end

this=b
scripts.OnLoad()
local function fire(e)
    assert(b.events[e])
    event=e
    scripts.OnEvent()
end
local enter="PLAYER_ENTERING_WORLD"
Achiever.scripts.OnEvent(Achiever,"ADDON_LOADED","Achiever")
assert(achieverDBpc.standalone=="disabled")
fire(enter)
assert(b.visible and b.state=="NORMAL" and not Achiever_Minimap.visible)
for _,legacy in ipairs({"enabled","disabled"}) do
    achieverDBpc={standalone=legacy, buttonmain="disabled", buttonsmall="disabled"}
    fire(enter)
    assert(b.visible and not Achiever_Minimap.visible)
    local before=writes
    arg1="RightButton"
    scripts.OnClick()
    assert(AchievementFrame.visible and AchievementFrame.selectedTab==1)
    AchievementFrame.selectedTab=2
    scripts.OnClick()
    assert(AchievementFrame.visible and AchievementFrame.selectedTab==1)
    scripts.OnClick()
    assert(not AchievementFrame.visible and b.state=="NORMAL")
    arg1="LeftButton"
    scripts.OnClick()
    assert(AchievementFrame.visible and AchievementFrame.selectedTab==1 and b.state=="PUSHED")
    scripts.OnClick()
    assert(not AchievementFrame.visible and b.state=="NORMAL")
    assert(SLASH_ACHIEVER1=="/ac")
    SlashCmdList.ACHIEVER()
    assert(AchievementFrame.visible and b.state=="PUSHED")
    AchievementFrame.selectedTab=2
    scripts.OnClick()
    assert(not AchievementFrame.visible)
    scripts.OnClick()
    SlashCmdList.ACHIEVER()
    assert(not AchievementFrame.visible)
    assert(writes==before)
    SlashCmdList.ACHIEVERBUTTONMAIN()
    checkRestored()
    fire(enter)
    assert(not b.visible and achieverDBpc.bottomButton=="disabled")
    assert(achieverDBpc.standalone==legacy)
    combat=true
    SlashCmdList.ACHIEVERBUTTONMAIN()
    assert(Achiever.layoutPending and not b.visible)
    combat=false
    fire("PLAYER_REGEN_ENABLED")
    assert(b.visible and not Achiever.layoutPending)
end
scripts.OnEnter()
assert(GameTooltip.visible and GameTooltip.title=="Achievements" and GameTooltip.hint:find("/ac"))
scripts.OnLeave()
assert(not GameTooltip.visible)
assert(not GameTooltip.newbie)
key="F8"
SHOW_NEWBIE_TIPS="1"
scripts.OnEnter()
assert(GameTooltip.newbie==NEWBIE_TOOLTIP_ACHIEVEMENT)
assert(GameTooltip.title:find(key))
GameTooltip:SetOwner({})
scripts.OnLeave()
scripts.OnHide()
assert(GameTooltip.visible)
scripts.OnEnter()
scripts.OnHide()
assert(not GameTooltip.visible)
print("PASS left and right clicks, R1 profiles, /ac, tabs, combat deferral and owned tooltip")
local cases=0
for _,size in ipairs({{800,600},{1024,768},{1280,720},{1600,900},{1920,1080},{3440,1440},{1133,757}}) do
    for _,scale in ipairs({.65,.8,1,1.1}) do
        bar.scale=scale
        bar.left=(size[1]*768/size[2]/scale-1024)/2
        for _,o in ipairs({MainMenuBarPerformanceBarFrame,CharacterBag3Slot,KeyRingButton}) do o.scale=scale end
        checkRow()
        for _,show in ipairs({false,true}) do
            talentUpdate(show)
            checkRow()
            local before=writes
            fire(enter)
            fire(enter)
            checkRow()
            assert(writes==before)
            combat=true
            talentUpdate(show)
            assert(not b.visible and Achiever.layoutPending and writes==before)
            combat=false
            fire("PLAYER_REGEN_ENABLED")
            checkRow()
            SlashCmdList.ACHIEVERBUTTONMAIN()
            checkRestored()
            SlashCmdList.ACHIEVERBUTTONMAIN()
            checkRow()
            cases=cases+1
        end
    end
end
combat=true
talentUpdate(false)
talentUpdate(true)
assert(not b.visible)
combat=false
fire("PLAYER_REGEN_ENABLED")
checkRow()
SlashCmdList.ACHIEVERBUTTONMAIN()
checkRestored()
local before=writes
HelpMicroButton.protected=true
SlashCmdList.ACHIEVERBUTTONMAIN()
assert(not b.visible and writes==before)
HelpMicroButton.protected=nil
q.points=2
fire(enter)
assert(not b.visible and writes==before)
q.points=nil
KeyRingButton.x=755
fire(enter)
assert(not b.visible and writes==before)
KeyRingButton.x=790
ActionBarUpButton.x=558
fire(enter)
assert(not b.visible and writes==before)
ActionBarUpButton.x=538
fire(enter)
checkRow()
q.anchor={"BOTTOMLEFT",bar,"BOTTOMLEFT",620,2}
fire(enter)
assert(not b.visible and q.anchor[2]==bar and q.anchor[4]==620)
SlashCmdList.ACHIEVER()
assert(AchievementFrame.visible)
print("PASS",cases,"geometry cases, native rebuilds, no drift, restoration, protected and foreign layouts")
