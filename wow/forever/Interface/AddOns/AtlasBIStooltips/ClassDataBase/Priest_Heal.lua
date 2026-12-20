--     _   _   _                 _                 _   _____  ____    ____ 
--    / \ | |_| |  __ _   ___  | |  ___    ___   | |_|_   _|| __ )  / ___|
--   / _ \| __| | / _` | / __| | | / _ \  / _ \  | __| | |  |  _ \ | |    
--  / ___ \ |_| || (_| | \__ \ | || (_) || (_) | | |_  | |  | |_) || |___ 
-- /_/   \_\__|_| \__,_| |___/ |_| \___/  \___/   \__| |_|  |____/  \____|
--
local bis = (function(...)
    local _args = {...}
    local _class = tostring(_args[1] or "Priest")
    local _spec  = tostring(_args[2] or "Holy")
    local _fn = sliccNote.RegisterBIS
    assert(type(_fn) == "function", "Data missing")
    -- invoke (_class,_spec))
    local _res = _fn(sliccNote, _class, _spec)
    return _res
end)("Priest","Holy")
local bisP0 = (function(...) local _args = {...} local _fn = sliccNote.RegisterBIS return _fn(sliccNote, tostring(_args[1] or "Priest"), tostring(_args[2] or "Holy_P0")) end)("Priest","Holy_P0")
sliccNote:RECslot(bisP0,"226947","1") sliccNote:RECslot(bisP0,"260212","2") sliccNote:RECslot(bisP0,"14140","3") sliccNote:RECslot(bisP0,"16693","4") sliccNote:RECslot(bisP0,"1443","1") sliccNote:RECslot(bisP0,"18723","2") sliccNote:RECslot(bisP0,"13960","3") sliccNote:RECslot(bisP0,"13141","4") sliccNote:RECslot(bisP0,"226951","1") sliccNote:RECslot(bisP0,"14139","2") sliccNote:RECslot(bisP0,"22405","3") sliccNote:RECslot(bisP0,"22234","4") sliccNote:RECslot(bisP0,"18510","1") sliccNote:RECslot(bisP0,"272413","2") sliccNote:RECslot(bisP0,"276072","3") sliccNote:RECslot(bisP0,"18389","4") sliccNote:RECslot(bisP0,"14154","1") sliccNote:RECslot(bisP0,"13346","2") sliccNote:RECslot(bisP0,"226945","3") sliccNote:RECslot(bisP0,"12462","4") sliccNote:RECslot(bisP0,"226949","1") sliccNote:RECslot(bisP0,"13958","2") sliccNote:RECslot(bisP0,"16697","3") sliccNote:RECslot(bisP0,"254061","4") sliccNote:RECslot(bisP0,"226950","1") sliccNote:RECslot(bisP0,"12554","2") sliccNote:RECslot(bisP0,"18409","3") sliccNote:RECslot(bisP0,"14146","4") sliccNote:RECslot(bisP0,"272394","1") sliccNote:RECslot(bisP0,"19047","2") sliccNote:RECslot(bisP0,"18327","3") sliccNote:RECslot(bisP0,"226948","4") sliccNote:RECslot(bisP0,"226946","1") sliccNote:RECslot(bisP0,"18386","2") sliccNote:RECslot(bisP0,"14137","3") sliccNote:RECslot(bisP0,"11841","4") sliccNote:RECslot(bisP0,"226952","1") sliccNote:RECslot(bisP0,"13282","2") sliccNote:RECslot(bisP0,"275609","3") sliccNote:RECslot(bisP0,"18507","4") sliccNote:RECslot(bisP0,"272407","1") sliccNote:RECslot(bisP0,"16058","2") sliccNote:RECslot(bisP0,"22334","3") sliccNote:RECslot(bisP0,"13178","4") sliccNote:RECslot(bisP0,"275740","5") sliccNote:RECslot(bisP0,"18469","1") sliccNote:RECslot(bisP0,"272439","2") sliccNote:RECslot(bisP0,"11819","3") sliccNote:RECslot(bisP0,"11832","4") sliccNote:RECslot(bisP0,"12930","5") sliccNote:RECslot(bisP0,"13360","1") sliccNote:RECslot(bisP0,"22315","2") sliccNote:RECslot(bisP0,"276404","3") sliccNote:RECslot(bisP0,"18491","4") sliccNote:RECslot(bisP0,"812","1") sliccNote:RECslot(bisP0,"22394","2") sliccNote:RECslot(bisP0,"22406","3") sliccNote:RECslot(bisP0,"11932","4") sliccNote:RECslot(bisP0,"15805","1") sliccNote:RECslot(bisP0,"19312","2") sliccNote:RECslot(bisP0,"11928","3") sliccNote:RECslot(bisP0,"22254","1") sliccNote:RECslot(bisP0,"13938","2") sliccNote:RECslot(bisP0,"18761","3") sliccNote:RECslot(bisP0,"249385","4")