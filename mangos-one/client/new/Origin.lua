-- Local-only structure samples. Never retain argument strings, even temporarily
-- in the sample list. Collect distinct shapes rather than the entire stream.
local A=Achiever
A.tracing=A.target.trace==true
local syncing=false
function A:listen(enabled)
    if enabled~=nil then syncing=enabled end
    if syncing or self.tracing then
        self:RegisterEvent("CHAT_MSG_WHISPER")
        self:RegisterEvent("CHAT_MSG_ADDON")
    else
        self:UnregisterEvent("CHAT_MSG_WHISPER")
        self:UnregisterEvent("CHAT_MSG_ADDON")
    end
end
local rows,seen={},{}
local markers={PROBE=true,BEGIN=true,END=true,INVALIDATE=true,AC=true,CA=true,CR=true,
    CAV=true,ACV=true,CRV=true,CH_CR=true,CH_AC=true,AE=true,ACU=true}
local channels={WHISPER=true,GUILD=true,RAID=true,PARTY=true,BATTLEGROUND=true}
local function shape(v)
    if type(v)~="string" then return type(v) end
    return v=="" and "empty" or "str"..#v
end
local function emit(t) DEFAULT_CHAT_FRAME:AddMessage("Achiever trace • "..t) end
function A:observe(event,...)
    if not A.tracing or #rows>=24 then return end
    local a,b,c,d=...
    local position,value
    if type(a)=="string" and (a=="ACHI" or a:sub(1,5)=="ACHI#") then position,value=1,a
    elseif type(b)=="string" and b:sub(1,5)=="ACHI#" then position,value=2,b
    else return end
    local marker=value:sub(1,22):match("^ACHI#([A-Z_]+)#")
    if not markers[marker] then marker="split/unknown" end
    local sender=b
    if event=="CHAT_MSG_ADDON" then sender=d end
    local who=type(sender)=="string" and (sender=="" and "empty" or "named") or type(sender)
    local channel=channels[c] and c or shape(c)
    local n=select("#",...)
    local match=(event=="CHAT_MSG_WHISPER" and b=="") or
        (event=="CHAT_MSG_ADDON" and b=="" and c=="WHISPER" and d=="")
    local eligible=position==1 and match and value:sub(1,5)=="ACHI#"
    local key=event.." "..marker.." arg"..position.." sender="..who.." channel="..channel.." argc="..n.." shape="..(eligible and "match" or "blocked")
    if seen[key] then return end
    seen[key]=true
    local types={}
    for i=1,math.min(n,12) do types[i]=shape(select(i,...)) end
    rows[#rows+1]=string.format("%.2f ",GetTime())..key.." ["..table.concat(types,",").."]"
end
SLASH_ACHIEVERORIGIN1="/acorigin"
SlashCmdList.ACHIEVERORIGIN=function(input)
    if input=="on" then A.tracing=true; A:listen()
    elseif input=="off" then A.tracing=false; A:listen()
    elseif input=="clear" then rows,seen={},{}
    elseif input=="show" then for _,line in ipairs(rows) do emit(line) end end
    emit((A.tracing and "on" or "off").." • "..#rows.."/24 • on, off, show, clear")
end
