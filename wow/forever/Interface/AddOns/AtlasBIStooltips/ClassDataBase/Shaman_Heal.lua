--     _   _   _                 _                 _   _____  ____    ____ 
--    / \ | |_| |  __ _   ___  | |  ___    ___   | |_|_   _|| __ )  / ___|
--   / _ \| __| | / _` | / __| | | / _ \  / _ \  | __| | |  |  _ \ | |    
--  / ___ \ |_| || (_| | \__ \ | || (_) || (_) | | |_  | |  | |_) || |___ 
-- /_/   \_\__|_| \__,_| |___/ |_| \___/  \___/   \__| |_|  |____/  \____|
--
local bis = (function(...)
    local _args = {...}
    local _class = tostring(_args[1] or "Shaman")
    local _spec  = tostring(_args[2] or "Resto")
    local _fn = sliccNote.RegisterBIS
    assert(type(_fn) == "function", "Data missing")
    -- invoke (_class,_spec))
    local _res = _fn(sliccNote, _class, _spec)
    return _res
end)("Shaman","Resto")
local bisP0 = (function(...) local _args = {...} local _fn = sliccNote.RegisterBIS return _fn(sliccNote, tostring(_args[1] or "Shaman"), tostring(_args[2] or "Resto_P0")) end)("Shaman","Resto_P0")
sliccNote:RECslot(bisP0,"252561","1") sliccNote:RECslot(bisP0,"227013","2") sliccNote:RECslot(bisP0,"14140","3") sliccNote:RECslot(bisP0,"260212","4") sliccNote:RECslot(bisP0,"18723","1") sliccNote:RECslot(bisP0,"13960","2") sliccNote:RECslot(bisP0,"13141","3") sliccNote:RECslot(bisP0,"19426","4") sliccNote:RECslot(bisP0,"10829","5") sliccNote:RECslot(bisP0,"274222","1") sliccNote:RECslot(bisP0,"227011","2") sliccNote:RECslot(bisP0,"15061","3") sliccNote:RECslot(bisP0,"22405","4") sliccNote:RECslot(bisP0,"18510","1") sliccNote:RECslot(bisP0,"272413","2") sliccNote:RECslot(bisP0,"18389","3") sliccNote:RECslot(bisP0,"13386","4") sliccNote:RECslot(bisP0,"13346","1") sliccNote:RECslot(bisP0,"15047","2") sliccNote:RECslot(bisP0,"227016","3") sliccNote:RECslot(bisP0,"12462","4") sliccNote:RECslot(bisP0,"13969","1") sliccNote:RECslot(bisP0,"227009","2") sliccNote:RECslot(bisP0,"13208","3") sliccNote:RECslot(bisP0,"18525","4") sliccNote:RECslot(bisP0,"12554","1") sliccNote:RECslot(bisP0,"227014","2") sliccNote:RECslot(bisP0,"252587","3") sliccNote:RECslot(bisP0,"20133","4") sliccNote:RECslot(bisP0,"14553","1") sliccNote:RECslot(bisP0,"19047","2") sliccNote:RECslot(bisP0,"18391","3") sliccNote:RECslot(bisP0,"227010","4") sliccNote:RECslot(bisP0,"18386","1") sliccNote:RECslot(bisP0,"227012","2") sliccNote:RECslot(bisP0,"18390","3") sliccNote:RECslot(bisP0,"16694","4") sliccNote:RECslot(bisP0,"274217","1") sliccNote:RECslot(bisP0,"227015","2") sliccNote:RECslot(bisP0,"13282","3") sliccNote:RECslot(bisP0,"18507","4") sliccNote:RECslot(bisP0,"16058","1") sliccNote:RECslot(bisP0,"22334","2") sliccNote:RECslot(bisP0,"272407","3") sliccNote:RECslot(bisP0,"275740","4") sliccNote:RECslot(bisP0,"18395","5") sliccNote:RECslot(bisP0,"284079","6") sliccNote:RECslot(bisP0,"272439","1") sliccNote:RECslot(bisP0,"11819","2") sliccNote:RECslot(bisP0,"11832","3") sliccNote:RECslot(bisP0,"12930","4") sliccNote:RECslot(bisP0,"249473","5") sliccNote:RECslot(bisP0,"13360","1") sliccNote:RECslot(bisP0,"18491","2") sliccNote:RECslot(bisP0,"276404","3") sliccNote:RECslot(bisP0,"17710","4") sliccNote:RECslot(bisP0,"812","1") sliccNote:RECslot(bisP0,"18717","2") sliccNote:RECslot(bisP0,"22394","3") sliccNote:RECslot(bisP0,"22406","4") sliccNote:RECslot(bisP0,"19312","1") sliccNote:RECslot(bisP0,"15805","2") sliccNote:RECslot(bisP0,"11928","3")