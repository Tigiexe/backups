--     _   _   _                 _                 _   _____  ____    ____ 
--    / \ | |_| |  __ _   ___  | |  ___    ___   | |_|_   _|| __ )  / ___|
--   / _ \| __| | / _` | / __| | | / _ \  / _ \  | __| | |  |  _ \ | |    
--  / ___ \ |_| || (_| | \__ \ | || (_) || (_) | | |_  | |  | |_) || |___ 
-- /_/   \_\__|_| \__,_| |___/ |_| \___/  \___/   \__| |_|  |____/  \____|
--
local bis = (function(...)
    local _args = {...}
    local _class = tostring(_args[1] or "Druid")
    local _spec  = tostring(_args[2] or "Tank")
    local _fn = sliccNote.RegisterBIS
    assert(type(_fn) == "function", "Data missing")
    -- invoke (_class,_spec))
    local _res = _fn(sliccNote, _class, _spec)
    return _res
end)("Druid","Tank")
local bisP0 = (function(...) local _args = {...} local _fn = sliccNote.RegisterBIS return _fn(sliccNote, tostring(_args[1] or "Druid"), tostring(_args[2] or "Tank_P0")) end)("Druid","Tank_P0")
sliccNote:RECslot(bisP0,"226801","1") sliccNote:RECslot(bisP0,"252485","2") sliccNote:RECslot(bisP0,"13404","3") sliccNote:RECslot(bisP0,"275736","1") sliccNote:RECslot(bisP0,"19491","2") sliccNote:RECslot(bisP0,"22150","3") sliccNote:RECslot(bisP0,"226798","1") sliccNote:RECslot(bisP0,"10783","2") sliccNote:RECslot(bisP0,"12927","3") sliccNote:RECslot(bisP0,"272415","1") sliccNote:RECslot(bisP0,"272414","2") sliccNote:RECslot(bisP0,"18413","3") sliccNote:RECslot(bisP0,"226804","1") sliccNote:RECslot(bisP0,"252484","2") sliccNote:RECslot(bisP0,"13378","3") sliccNote:RECslot(bisP0,"226796","1") sliccNote:RECslot(bisP0,"12966","2") sliccNote:RECslot(bisP0,"13258","1") sliccNote:RECslot(bisP0,"252549","2") sliccNote:RECslot(bisP0,"226802","3") sliccNote:RECslot(bisP0,"287040","1") sliccNote:RECslot(bisP0,"252475","2") sliccNote:RECslot(bisP0,"13252","3") sliccNote:RECslot(bisP0,"226797","4") sliccNote:RECslot(bisP0,"226789","5") sliccNote:RECslot(bisP0,"226799","1") sliccNote:RECslot(bisP0,"22741","2") sliccNote:RECslot(bisP0,"22750","3") sliccNote:RECslot(bisP0,"15065","4") sliccNote:RECslot(bisP0,"226803","1") sliccNote:RECslot(bisP0,"252470","2") sliccNote:RECslot(bisP0,"22472","3") sliccNote:RECslot(bisP0,"15855","1") sliccNote:RECslot(bisP0,"260216","2") sliccNote:RECslot(bisP0,"12544","3") sliccNote:RECslot(bisP0,"13373","4") sliccNote:RECslot(bisP0,"11669","5") sliccNote:RECslot(bisP0,"19325","6") sliccNote:RECslot(bisP0,"272437","1") sliccNote:RECslot(bisP0,"20072","2") sliccNote:RECslot(bisP0,"20071","3") sliccNote:RECslot(bisP0,"10418","4") sliccNote:RECslot(bisP0,"13966","5") sliccNote:RECslot(bisP0,"18370","6") sliccNote:RECslot(bisP0,"9449","1") sliccNote:RECslot(bisP0,"18531","2") sliccNote:RECslot(bisP0,"280059","3") sliccNote:RECslot(bisP0,"11809","4") sliccNote:RECslot(bisP0,"19323","5") sliccNote:RECslot(bisP0,"23198","1") sliccNote:RECslot(bisP0,"272428","2")