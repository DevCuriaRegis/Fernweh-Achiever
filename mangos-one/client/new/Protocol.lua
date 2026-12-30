local P = {}
Achiever.protocol = P
local sections = { AC="achievements", CA="categories", CR="criteria" }
local limits = { AC=16384, CA=1024, CR=65536, achievements=16384, criteria=65536 }
local fields = {
    BEGIN={"token","revision","full","CA","AC","CR"}, END={"token","revision","progress","earned"},
    CAV={"revision"}, ACV={"revision"}, CRV={"revision"},
    AC={"id","faction","previousId","name","description","categoryId","points","order","flags","icon","titleReward","count","refAchievement","n","c"},
    CA={"id","parentId","name","order","n","c"},
    CR={"id","achievementId","type","assetId","count","assetId1","count1","assetId2","count2","name","flags","timedType","timerStartEvent","timeLimit","order","n","c"},
    CH_AC={"id","date"}, AE={"id","date"},
    CH_CR={"id","counter","date"}, ACU={"id","achievementId","counter","date"}
}
local function number(v, low, high)
    if type(v) == "string" and (#v > 16 or not v:match("^%-?%d+$")) then return end
    if type(v)~="number" and type(v)~="string" then return end
    local n = tonumber(v)
    if n and n >= (low or 0) and n <= (high or 4294967295) and n == math.floor(n) then return n end
end

P.sections, P.limits, P.number = sections, limits, number
-- Skip plain ASCII runs. Reject overlong sequences, surrogate code points,
-- truncated continuations and values above U+10FFFF.
local function validText(s)
    local pos=1
    while true do
        local i=s:find("[^ -~]",pos)
        if not i then return true end
        local a,b,c,d=s:byte(i,i+3)
        if a<194 or a>244 or not b or b<128 or b>191 then return false end
        if a<224 then pos=i+2
        else
            if not c or c<128 or c>191 or (a==224 and b<160) or (a==237 and b>=160) then return false end
            if a<240 then pos=i+3
            else
                if not d or d<128 or d>191 or (a==240 and b<144) or (a==244 and b>143) then return false end
                pos=i+4
            end
        end
    end
end
local signed={parentId=true,faction=true,order=true,assetId=true,assetId1=true,assetId2=true,
    count=true,count1=true,count2=true,flags=true,timerStartEvent=true}
function P.parse(kind,payload)
    local keys,row,i=fields[kind],{},0
    if not keys or type(payload)~="string" or #payload>16384 or payload:find("#",1,true) then return end
    for value in (payload..";"):gmatch("([^;]*);") do
        i=i+1
        local k=keys[i]
        if not k or value=="" then return end
        if k=="name" or k=="description" or k=="titleReward" then
            if not validText(value) then return end
            row[k]=value=="_" and "" or value
        elseif k=="token" or k=="revision" then row[k]=number(value,1,2147483647)
        elseif k=="date" then row[k]=number(value,0,2147483647)
        elseif k=="counter" then row[k]=number(value,0,9007199254740991)
        else row[k]=number(value,signed[k] and -2147483648 or 0) end
        if not row[k] then return end
    end
    if i~=#keys or row.id==0 or row.achievementId==0 or row.categoryId==0 then return end
    if row.parentId==4294967295 then row.parentId=-1 end
    if row.faction==4294967295 then row.faction=-1 end
    if row.parentId and (row.parentId==row.id or row.parentId< -1) then return end
    if row.faction and (row.faction< -1 or row.faction>1) then return end
    if row.full and row.full>1 then return end
    return row
end

function P.empty()
    return {achievements={version=0,data={},byCategory={},previousById={},nextById={},totalPoints=0},
        categories={version=0,data={},byParent={}}, criteria={version=0,data={},byAchievement={}}}
end
-- Store sorted, dense lists. Packet order and uiOrder need not be contiguous.
local function insertRow(section, index, group, row)
    local list = index[group] or {}
    index[group] = list
    local lo, hi = 1, #list+1
    while lo < hi do
        local mid = math.floor((lo+hi)/2)
        local other = section.data[list[mid]]
        if other.order < row.order or (other.order==row.order and other.id < row.id) then
            lo = mid+1
        else hi = mid end
    end
    table.insert(list,lo,row.id)
end

function P.insert(db,kind,row)
    local section,id=db[sections[kind]],row.id
    if section.data[id] then return false end
    row.n,row.c=nil,nil
    if kind=="AC" then
        local prev = row.previousId
        local cursor = prev
        for depth=1,65 do
            if cursor==0 then break end
            if cursor==id or depth==65 then return false end
            cursor = section.previousById[cursor] or 0
        end
        local child = id
        for depth=1,65 do
            child = section.nextById[child]
            if not child then break end
            if depth==65 then return false end
        end
        if prev > 0 then
            section.previousById[id] = prev
            section.nextById[prev] = section.nextById[prev] or id
        end
        insertRow(section,section.byCategory,row.categoryId,row)
        section.totalPoints = section.totalPoints + row.points
    elseif kind=="CA" then
        local parent=row.parentId
        for depth=1,65 do
            if parent==id or depth==65 then return false end
            local ancestor=section.data[parent]
            if not ancestor then break end
            parent=ancestor.parentId
        end
        insertRow(section,section.byParent,tostring(row.parentId),row)

    else
        -- A single owner can account for the entire CR section. addStatic in Sync.lua
        -- bounds the section by its declared count and limits.CR on load and replay.
        insertRow(section,section.byAchievement,row.achievementId,row)
    end
    section.data[id] = row
    return true
end
