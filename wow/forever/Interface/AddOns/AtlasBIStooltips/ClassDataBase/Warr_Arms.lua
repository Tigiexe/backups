--     _   _   _                 _                 _   _____  ____    ____ 
--    / \ | |_| |  __ _   ___  | |  ___    ___   | |_|_   _|| __ )  / ___|
--   / _ \| __| | / _` | / __| | | / _ \  / _ \  | __| | |  |  _ \ | |    
--  / ___ \ |_| || (_| | \__ \ | || (_) || (_) | | |_  | |  | |_) || |___ 
-- /_/   \_\__|_| \__,_| |___/ |_| \___/  \___/   \__| |_|  |____/  \____|
--
local bis = (function(...)
    local _args = {...}
    local _class = tostring(_args[1] or "Warrior")
    local _spec  = tostring(_args[2] or "Arms")
    local _fn = sliccNote.RegisterBIS
    assert(type(_fn) == "function", "Data missing")
    -- invoke (_class,_spec))
    local _res = _fn(sliccNote, _class, _spec)
    return _res
end)("Warrior","Arms")
local bisP0 = (function(...) local _args = {...} local _fn = sliccNote.RegisterBIS return _fn(sliccNote, tostring(_args[1] or "Warrior"), tostring(_args[2] or "Arms_P0")) end)("Warrior","Arms_P0")
sliccNote:RECslot(bisP0,"12640","1") sliccNote:RECslot(bisP0,"20521","2") sliccNote:RECslot(bisP0,"12587","3") sliccNote:RECslot(bisP0,"13404","4") sliccNote:RECslot(bisP0,"15411","1") sliccNote:RECslot(bisP0,"19491","2") sliccNote:RECslot(bisP0,"22150","3") sliccNote:RECslot(bisP0,"11933","4") sliccNote:RECslot(bisP0,"17044","5") sliccNote:RECslot(bisP0,"22241","1") sliccNote:RECslot(bisP0,"271956","2") sliccNote:RECslot(bisP0,"272106","3") sliccNote:RECslot(bisP0,"272637","4") sliccNote:RECslot(bisP0,"12927","5") sliccNote:RECslot(bisP0,"275737","6") sliccNote:RECslot(bisP0,"272414","1") sliccNote:RECslot(bisP0,"13340","2") sliccNote:RECslot(bisP0,"22337","3") sliccNote:RECslot(bisP0,"252484","1") sliccNote:RECslot(bisP0,"226862","2") sliccNote:RECslot(bisP0,"11726","3") sliccNote:RECslot(bisP0,"13944","4") sliccNote:RECslot(bisP0,"280073","5") sliccNote:RECslot(bisP0,"13400","1") sliccNote:RECslot(bisP0,"12936","2") sliccNote:RECslot(bisP0,"280061","3") sliccNote:RECslot(bisP0,"280010","4") sliccNote:RECslot(bisP0,"15063","1") sliccNote:RECslot(bisP0,"271940","2") sliccNote:RECslot(bisP0,"272095","3") sliccNote:RECslot(bisP0,"226861","4") sliccNote:RECslot(bisP0,"18722","5") sliccNote:RECslot(bisP0,"272403","1") sliccNote:RECslot(bisP0,"20041","2") sliccNote:RECslot(bisP0,"20204","3") sliccNote:RECslot(bisP0,"13142","4") sliccNote:RECslot(bisP0,"13959","5") sliccNote:RECslot(bisP0,"15062","1") sliccNote:RECslot(bisP0,"22672","2") sliccNote:RECslot(bisP0,"22651","3") sliccNote:RECslot(bisP0,"226859","4") sliccNote:RECslot(bisP0,"280024","5") sliccNote:RECslot(bisP0,"12963","6") sliccNote:RECslot(bisP0,"21995","1") sliccNote:RECslot(bisP0,"272477","2") sliccNote:RECslot(bisP0,"14616","3") sliccNote:RECslot(bisP0,"287033","4") sliccNote:RECslot(bisP0,"19325","1") sliccNote:RECslot(bisP0,"272408","2") sliccNote:RECslot(bisP0,"12548","3") sliccNote:RECslot(bisP0,"17713","4") sliccNote:RECslot(bisP0,"13098","5") sliccNote:RECslot(bisP0,"2246","6") sliccNote:RECslot(bisP0,"22321","1") sliccNote:RECslot(bisP0,"13965","2") sliccNote:RECslot(bisP0,"11815","3") sliccNote:RECslot(bisP0,"19289","4") sliccNote:RECslot(bisP0,"13209","5") sliccNote:RECslot(bisP0,"13382","6") sliccNote:RECslot(bisP0,"647","1") sliccNote:RECslot(bisP0,"12592","2") sliccNote:RECslot(bisP0,"13505","3") sliccNote:RECslot(bisP0,"19323","4") sliccNote:RECslot(bisP0,"1263","5") sliccNote:RECslot(bisP0,"18520","6")