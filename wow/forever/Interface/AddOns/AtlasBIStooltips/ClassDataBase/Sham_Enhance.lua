--     _   _   _                 _                 _   _____  ____    ____ 
--    / \ | |_| |  __ _   ___  | |  ___    ___   | |_|_   _|| __ )  / ___|
--   / _ \| __| | / _` | / __| | | / _ \  / _ \  | __| | |  |  _ \ | |    
--  / ___ \ |_| || (_| | \__ \ | || (_) || (_) | | |_  | |  | |_) || |___ 
-- /_/   \_\__|_| \__,_| |___/ |_| \___/  \___/   \__| |_|  |____/  \____|
--
local bis = (function(...)
    local _args = {...}
    local _class = tostring(_args[1] or "Shaman")
    local _spec  = tostring(_args[2] or "Enhance")
    local _fn = sliccNote.RegisterBIS
    assert(type(_fn) == "function", "Data missing")
    -- invoke (_class,_spec))
    local _res = _fn(sliccNote, _class, _spec)
    return _res
end)("Shaman","Enhance")
local bisP0 = (function(...) local _args = {...} local _fn = sliccNote.RegisterBIS return _fn(sliccNote, tostring(_args[1] or "Shaman"), tostring(_args[2] or "Enhance_P0")) end)("Shaman","Enhance_P0")
sliccNote:RECslot(bisP0,"227021","1") sliccNote:RECslot(bisP0,"252605","2") sliccNote:RECslot(bisP0,"20134","3") sliccNote:RECslot(bisP0,"12587","4") sliccNote:RECslot(bisP0,"22403","1") sliccNote:RECslot(bisP0,"22150","2") sliccNote:RECslot(bisP0,"15411","3") sliccNote:RECslot(bisP0,"227003","1") sliccNote:RECslot(bisP0,"277117","2") sliccNote:RECslot(bisP0,"14503","3") sliccNote:RECslot(bisP0,"19050","4") sliccNote:RECslot(bisP0,"272411","1") sliccNote:RECslot(bisP0,"272414","2") sliccNote:RECslot(bisP0,"13340","3") sliccNote:RECslot(bisP0,"18496","4") sliccNote:RECslot(bisP0,"227024","1") sliccNote:RECslot(bisP0,"252484","2") sliccNote:RECslot(bisP0,"11726","3") sliccNote:RECslot(bisP0,"13944","4") sliccNote:RECslot(bisP0,"227017","1") sliccNote:RECslot(bisP0,"12966","2") sliccNote:RECslot(bisP0,"16714","3") sliccNote:RECslot(bisP0,"227006","1") sliccNote:RECslot(bisP0,"14615","2") sliccNote:RECslot(bisP0,"20133","3") sliccNote:RECslot(bisP0,"15063","4") sliccNote:RECslot(bisP0,"227018","1") sliccNote:RECslot(bisP0,"18405","2") sliccNote:RECslot(bisP0,"272410","3") sliccNote:RECslot(bisP0,"13956","4") sliccNote:RECslot(bisP0,"252486","1") sliccNote:RECslot(bisP0,"252606","2") sliccNote:RECslot(bisP0,"14612","3") sliccNote:RECslot(bisP0,"15062","4") sliccNote:RECslot(bisP0,"14616","1") sliccNote:RECslot(bisP0,"227023","2") sliccNote:RECslot(bisP0,"22240","3") sliccNote:RECslot(bisP0,"22231","4") sliccNote:RECslot(bisP0,"19325","1") sliccNote:RECslot(bisP0,"272406","2") sliccNote:RECslot(bisP0,"17713","3") sliccNote:RECslot(bisP0,"18314","4") sliccNote:RECslot(bisP0,"13965","1") sliccNote:RECslot(bisP0,"22321","2") sliccNote:RECslot(bisP0,"11815","3") sliccNote:RECslot(bisP0,"272437","4") sliccNote:RECslot(bisP0,"19323","1") sliccNote:RECslot(bisP0,"1263","2") sliccNote:RECslot(bisP0,"280056","3") sliccNote:RECslot(bisP0,"280018","4") sliccNote:RECslot(bisP0,"13285","5") sliccNote:RECslot(bisP0,"12969","6") sliccNote:RECslot(bisP0,"272432","1") sliccNote:RECslot(bisP0,"23199","2") sliccNote:RECslot(bisP0,"22395","3")