

local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local EAST, WEST, NORTH = "Dire Maul: East", "Dire Maul: West", "Dire Maul: North"
local LIVING, UNDEAD = "Stratholme: Living", "Stratholme: Undead"
local LBRS, UBRS = "Lower Blackrock Spire", "Upper Blackrock Spire"

local ROOMS = {
    ["warpwood quarter"] = EAST, ["the hidden reach"] = EAST, ["the conservatory"] = EAST, ["the shrine of eldretharr"] = EAST,
    ["capital gardens"] = WEST, ["court of the highborne"] = WEST, ["prison of immol'thar"] = WEST, ["the athenaeum"] = WEST,
    ["gordok commons"] = NORTH, ["halls of destruction"] = NORTH, ["the gordok commons"] = NORTH,
    ["king's square"] = LIVING, ["market row"] = LIVING, ["crusaders' square"] = LIVING, ["festival lane"] = LIVING,
    ["the scarlet bastion"] = LIVING, ["the hall of lights"] = LIVING, ["the hoard"] = LIVING, ["the crimson throne"] = LIVING,
    ["hordemar city"] = LBRS, ["tazz'alaor"] = LBRS, ["skitterweb tunnels"] = LBRS, ["mok'doom"] = LBRS,
    ["the storehouse"] = LBRS, ["halycon's lair"] = LBRS, ["chamber of battle"] = LBRS, ["the burning shrine"] = LBRS,
    ["hall of binding"] = UBRS, ["the rookery"] = UBRS, ["hall of blackhand"] = UBRS, ["blackrock stadium"] = UBRS,
    ["dragonspire hall"] = UBRS, ["the beast's lair"] = UBRS, ["spire throne"] = UBRS,
    ["the furnace"] = UBRS,
    ["elders' square"] = UNDEAD, ["the gauntlet"] = UNDEAD, ["slaughter square"] = UNDEAD, ["the slaughter house"] = UNDEAD,
}


do
    local add = {}
    for english, wing in pairs(ROOMS) do
        local name = FDJ.RunLogRoomNames and FDJ.RunLogRoomNames(english)
        if name then add[name:lower()] = wing end
    end
    for key, wing in pairs(add) do
        if ROOMS[key] == nil then ROOMS[key] = wing end
    end
end

function FDJ.WingFromText(n)
    if type(n) ~= "string" or n == "" then return nil end
    n = n:lower()
    if ROOMS[n] then return ROOMS[n] end
    if n:find("dire maul", 1, true) then
        if n:find("east", 1, true) then return EAST end
        if n:find("west", 1, true) then return WEST end
        if n:find("north", 1, true) then return NORTH end
    end
    if n:find("blackrock spire", 1, true) then
        if n:find("upper", 1, true) then return UBRS end
        if n:find("lower", 1, true) then return LBRS end
    end
    if n:find("stratholme", 1, true) then
        if n:find("undead", 1, true) or n:find("service", 1, true) then return UNDEAD end
        if n:find("living", 1, true) or n:find("main gate", 1, true) then return LIVING end
    end
    return nil
end














local DOOR_NEAR, DOOR_APART = 250, 100
local lastOut
local function Plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return tonumber(v)
end
local function Inside()
    if type(IsInInstance) ~= "function" then return false end
    local ok, v = pcall(IsInInstance)
    return ok and (v == true or v == 1)
end
local function Here()
    if type(UnitPosition) ~= "function" then return nil end
    local ok, px, py, _, c = pcall(UnitPosition, "player")
    if not ok then return nil end
    px, py, c = Plain(px), Plain(py), Plain(c)
    if px and py and c then return { px, py, c } end
end
local function World(map, x, y)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function") or type(x) ~= "number" or type(y) ~= "number" then return nil end
    local vector = (type(CreateVector2D) == "function" and CreateVector2D(x, y)) or { x = x, y = y }
    local ok, c, pos = pcall(C_Map.GetWorldPosFromMapPos, map, vector)
    if not ok or type(pos) ~= "table" then return nil end
    local wx, wy = pos.x, pos.y
    if (wx == nil or wy == nil) and pos.GetXY then wx, wy = pos:GetXY() end
    wx, wy = Plain(wx), Plain(wy)
    if wx and wy then return wx, wy, Plain(c) end
end
local function Store()
    return type(ForeverDungeonJournalCharacterDB) == "table" and ForeverDungeonJournalCharacterDB or nil
end
local function Shared(id)
    local group = id and id ~= 189 and FDJ.RunLogWingGroups and FDJ.RunLogWingGroups[id]
    return type(group) == "table" and group or nil
end
local function DoorWing(id)
    local group = Shared(id)
    if not (group and lastOut) then return nil end
    local list = {}
    for _, wing in ipairs(group) do
        local e = FDJ.DB and FDJ.DB[wing] and FDJ.DB[wing].entrance
        local wx, wy, c
        if type(e) == "table" then wx, wy, c = World(e.mapID, e.x, e.y) end
        if wx and c == lastOut[3] then list[#list + 1] = { wing = wing, d = math.sqrt((wx - lastOut[1]) ^ 2 + (wy - lastOut[2]) ^ 2) } end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local best, other = list[1], list[2]
    if not best or best.d > DOOR_NEAR or (other and other.d < best.d + DOOR_APART) then return nil end
    return best.wing
end


function FDJ.InstanceWing(id, fromRoom)
    local db = Store()
    if fromRoom then
        if db and Shared(id) then db.wingHere = { id = id, wing = fromRoom } end
        return fromRoom
    end
    local w = db and db.wingHere
    if type(w) == "table" and w.id == id and FDJ.DB and FDJ.DB[w.wing] then return w.wing end
    return nil
end
local function Room(id)
    if type(GetSubZoneText) ~= "function" then return end
    local ok, sub = pcall(GetSubZoneText)
    if not ok or type(sub) ~= "string" or sub == "" or (type(issecretvalue) == "function" and issecretvalue(sub)) then return end
    local wing = FDJ.WingFromText(sub)



    if id == 229 and wing == LBRS and FDJ.RunLogUpperSpireSure and FDJ.RunLogUpperSpireSure() then wing = UBRS end
    for _, one in ipairs(Shared(id) or {}) do
        if one == wing then FDJ.InstanceWing(id, wing) end
    end
end
local function OnEvent(_, event)
    if not Inside() then
        lastOut = Here() or lastOut
        local db = Store()
        if db and db.wingHere ~= nil then db.wingHere = nil end
        return
    end
    if event == "PLAYER_LEAVING_WORLD" then return end
    local id = type(GetInstanceInfo) == "function" and tonumber((select(8, GetInstanceInfo()))) or nil
    if not Shared(id) then return end
    if event == "PLAYER_ENTERING_WORLD" and lastOut then
        local wing = DoorWing(id)
        if wing then FDJ.InstanceWing(id, wing) end
        lastOut = nil
    end
    Room(id)
end
FDJ.WingDoorEvent = OnEvent
do
    local f = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
        pcall(f.RegisterEvent, f, event)
    end
    f:SetScript("OnEvent", OnEvent)
    local since = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since = since + (tonumber(elapsed) or 0)
        if since < 0.5 then return end
        since = 0
        if not Inside() then OnEvent(nil, "TICK") end
    end)
end
