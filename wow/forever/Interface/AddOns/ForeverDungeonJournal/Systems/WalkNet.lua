















local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

do
    local OFF = 1.5
    local NEAR = 300
    local FAR = 900
    local BUCKET = 250
    local PASSED = 12
    local BESIDE = 35
    local ONROAD = 12
    local LONGER = 1.35
    local CONTINENT_MAP = { [0] = 1415, [1] = 1414 }

    local function Number(v)
        if type(v) ~= "number" then return nil end
        if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
        return v
    end
    local function Yards(ax, ay, bx, by)
        local dx, dy = ax - bx, ay - by
        return math.sqrt(dx * dx + dy * dy)
    end


    local zoneCache, zoneCount = {}, 0










    local placeZones, placeCount = {}, 0
    local function CellKey(c, x, y)
        return c * 100000000 + (math.floor(x / 12) + 3000) * 10000 + math.floor(y / 12) + 3000
    end
    function FDJ.WalkNetPlaceZone(c, x, y, mapID)
        local continentMap = CONTINENT_MAP[c]
        if not (continentMap and Number(x) and Number(y) and Number(mapID)) then return end
        if not (C_Map and type(C_Map.GetMapInfo) == "function") then return end
        local ok, info = pcall(C_Map.GetMapInfo, mapID)

        if not (ok and type(info) == "table" and Number(info.mapType) == 3 and Number(info.parentMapID) == continentMap) then return end
        if placeCount > 2000 then placeZones, placeCount = {}, 0 end
        local key = CellKey(c, x, y)
        if placeZones[key] == nil then placeCount = placeCount + 1 end
        placeZones[key] = mapID
    end
    local function ZoneAt(c, x, y)
        local continentMap = CONTINENT_MAP[c]
        if not continentMap or not (C_Map and type(C_Map.GetMapInfoAtPosition) == "function" and type(C_Map.GetMapPosFromWorldPos) == "function") then return nil end
        local key = CellKey(c, x, y)
        local hit = zoneCache[key]
        if hit ~= nil then return hit or nil end
        local vector = (type(CreateVector2D) == "function" and CreateVector2D(x, y)) or { x = x, y = y }
        local okPos, _, pos = pcall(C_Map.GetMapPosFromWorldPos, c, vector, continentMap)
        local mx, my
        if okPos and type(pos) == "table" then
            mx, my = pos.x, pos.y
            if (mx == nil or my == nil) and pos.GetXY then mx, my = pos:GetXY() end
        end
        local id
        if Number(mx) and Number(my) then
            local okInfo, info = pcall(C_Map.GetMapInfoAtPosition, continentMap, mx, my)
            id = okInfo and type(info) == "table" and Number(info.mapID) or nil
        end
        if not id then return nil end
        if zoneCount > 4000 then zoneCache, zoneCount = {}, 0 end
        zoneCache[key], zoneCount = id, zoneCount + 1
        return id
    end


    local nets = {}
    local function Net(c)
        local net = nets[c]
        if net ~= nil then return net or nil end
        local data = FDJ.WALKNET and FDJ.WALKNET[c]
        if not data then nets[c] = false return nil end
        local X, Y, n = {}, {}, 0
        for _, chunk in ipairs(data.nodes) do
            for x, y in string.gmatch(chunk, "(-?%d+) (-?%d+) ") do
                n = n + 1
                X[n], Y[n] = tonumber(x), tonumber(y)
            end
        end
        local A, B, L, C, F, m = {}, {}, {}, {}, {}, 0
        local at = {}
        local buckets = {}


        local closed = {}
        for _, pair in ipairs((FDJ.WALKNET_CLOSED and FDJ.WALKNET_CLOSED[c]) or {}) do
            local a, b = string.match(pair, "(%d+) (%d+)")
            if a then
                closed[tonumber(a) * 100000 + tonumber(b)] = true
                closed[tonumber(b) * 100000 + tonumber(a)] = true
            end
        end
        for _, chunk in ipairs(data.edges) do
            for a, b, l, cost, f in string.gmatch(chunk, "(%d+) (%d+) (%d+) (%d+) (%d+) ") do
                a, b = tonumber(a), tonumber(b)
                if X[a] and X[b] and not closed[a * 100000 + b] then
                    m = m + 1
                    A[m], B[m], L[m], C[m], F[m] = a, b, tonumber(l), tonumber(cost), tonumber(f)
                    at[a] = at[a] or {}
                    at[b] = at[b] or {}
                    at[a][#at[a] + 1] = m
                    at[b][#at[b] + 1] = m
                    local x0, x1 = math.floor(math.min(X[a], X[b]) / BUCKET), math.floor(math.max(X[a], X[b]) / BUCKET)
                    local y0, y1 = math.floor(math.min(Y[a], Y[b]) / BUCKET), math.floor(math.max(Y[a], Y[b]) / BUCKET)
                    for bx = x0, x1 do
                        for by = y0, y1 do
                            local key = bx * 4096 + by
                            local list = buckets[key]
                            if not list then list = {} buckets[key] = list end
                            list[#list + 1] = m
                        end
                    end
                end
            end
        end
        net = { X = X, Y = Y, A = A, B = B, L = L, C = C, F = F, at = at, buckets = buckets, n = n, m = m, mesh = tonumber(data.mesh) }
        nets[c] = net
        FDJ.WALKNET[c] = { nodes = {}, edges = {} }
        return net
    end


    local function Side()
        if type(UnitFactionGroup) ~= "function" then return 3 end
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok and faction == "Alliance" then return 1 end
        if ok and faction == "Horde" then return 2 end
        return 3
    end
    local function Bit(flags, bit)
        return math.floor(flags / bit) % 2 == 1
    end




    local avoid = {}
    local function Crosses(c, side, px, py, tx, ty)
        if side ~= 1 and side ~= 2 then return false end
        local camps = avoid[c]
        if camps == nil then
            camps = {}
            for _, a in ipairs(FDJ.WALKNET_AVOID and FDJ.WALKNET_AVOID[c] or {}) do
                local list = {}
                for x, y in string.gmatch(a.points or "", "(-?%d+) (-?%d+) ") do list[#list + 1] = { tonumber(x), tonumber(y) } end
                camps[#camps + 1] = { side = a.side, r = tonumber(a.r) or 90, list = list }
            end
            avoid[c] = camps
        end
        local dx, dy = tx - px, ty - py
        local len2 = dx * dx + dy * dy
        for i = 1, #camps do
            local camp = camps[i]
            if camp.side == side or camp.side == 3 then
                for j = 1, #camp.list do
                    local q = camp.list[j]
                    local t = 0
                    if len2 > 0 then t = math.max(0, math.min(1, ((q[1] - px) * dx + (q[2] - py) * dy) / len2)) end
                    if Yards(q[1], q[2], px + t * dx, py + t * dy) <= camp.r then return true end
                end
            end
        end
        return false
    end




    local CORRIDOR = 30
    local function InCorridor(net, side, x, y)
        local X, Y, A, B, F = net.X, net.Y, net.A, net.B, net.F
        local bx0, bx1 = math.floor((x - CORRIDOR) / BUCKET), math.floor((x + CORRIDOR) / BUCKET)
        local by0, by1 = math.floor((y - CORRIDOR) / BUCKET), math.floor((y + CORRIDOR) / BUCKET)
        for bx = bx0, bx1 do
            for by = by0, by1 do
                local list = net.buckets[bx * 4096 + by]
                for i = 1, list and #list or 0 do
                    local e = list[i]
                    local f = F[e]
                    if Bit(f, 16) and (side == 3 or Bit(f, side)) then
                        local ax, ay = X[A[e]], Y[A[e]]
                        local dx, dy = X[B[e]] - ax, Y[B[e]] - ay
                        local len2 = dx * dx + dy * dy
                        local t = 0
                        if len2 > 0 then t = math.max(0, math.min(1, ((x - ax) * dx + (y - ay) * dy) / len2)) end
                        if Yards(x, y, ax + t * dx, ay + t * dy) <= CORRIDOR then return true end
                    end
                end
            end
        end
        return false
    end




    local function Joins(net, c, side, x, y, reach)
        local zone = ZoneAt(c, x, y)
        local also = placeZones[CellKey(c, x, y)]
        if also == zone then also = nil end




        local X, Y, A, B, F = net.X, net.Y, net.A, net.B, net.F
        local found, seen = {}, {}
        local bx0, bx1 = math.floor((x - reach) / BUCKET), math.floor((x + reach) / BUCKET)
        local by0, by1 = math.floor((y - reach) / BUCKET), math.floor((y + reach) / BUCKET)
        for bx = bx0, bx1 do
            for by = by0, by1 do
                local list = net.buckets[bx * 4096 + by]
                if list then
                    for i = 1, #list do
                        local e = list[i]
                        if not seen[e] then
                            seen[e] = true
                            local f = F[e]
                            if side == 3 or Bit(f, side) then
                                local ax, ay = X[A[e]], Y[A[e]]
                                local dx, dy = X[B[e]] - ax, Y[B[e]] - ay
                                local len2 = dx * dx + dy * dy
                                local t = 0
                                if len2 > 0 then t = math.max(0, math.min(1, ((x - ax) * dx + (y - ay) * dy) / len2)) end
                                local qx, qy = ax + t * dx, ay + t * dy
                                local d = Yards(x, y, qx, qy)
                                if d <= reach then found[#found + 1] = { d = d, e = e, t = t, x = qx, y = qy } end
                            end
                        end
                    end
                end
            end
        end
        table.sort(found, function(p, q) return p.d < q.d end)
        local out, limit = {}, nil
        for i = 1, #found do
            local j = found[i]
            if limit and j.d > limit then break end
            local z = zone and ZoneAt(c, j.x, j.y)
            if not zone or z == zone or (also and z == also) then
                if not limit then limit = j.d * 1.3 + 40 end
                out[#out + 1] = j
                if #out >= 12 then break end
            end
        end


        if #out == 0 and #found > 0 and also then
            limit = found[1].d * 1.3 + 40
            for i = 1, math.min(#found, 12) do
                if found[i].d > limit then break end
                out[#out + 1] = found[i]
            end
        end
        return out
    end




    local fields = {}
    local function Field(net, c, side, tx, ty, plain)
        for i = 1, #fields do
            local f = fields[i]
            if f.c == c and f.side == side and f.plain == plain and Yards(f.tx, f.ty, tx, ty) < 2 then return f end
        end
        local joins = Joins(net, c, side, tx, ty, NEAR)
        if joins and #joins == 0 then joins = Joins(net, c, side, tx, ty, FAR) end
        local field = { c = c, side = side, tx = tx, ty = ty, plain = plain, dist = {}, walk = {}, next = {} }
        if #fields >= 4 then table.remove(fields, 1) end
        fields[#fields + 1] = field
        if not joins or #joins == 0 then field.none = true return field end
        local A, B, L, C, F, at = net.A, net.B, net.L, net.C, net.F, net.at
        local OFF = OFF
        if plain then C, OFF = L, 1 end
        local dist, walk, nextOf = field.dist, field.walk, field.next

        local heapCost, heapNode, size = {}, {}, 0
        local function Push(cost, node)
            size = size + 1
            local i = size
            while i > 1 do
                local parent = math.floor(i / 2)
                if heapCost[parent] <= cost then break end
                heapCost[i], heapNode[i] = heapCost[parent], heapNode[parent]
                i = parent
            end
            heapCost[i], heapNode[i] = cost, node
        end
        local function Pop()
            local cost, node = heapCost[1], heapNode[1]
            local lastCost, lastNode = heapCost[size], heapNode[size]
            heapCost[size], heapNode[size] = nil, nil
            size = size - 1
            if size > 0 then
                local i = 1
                while true do
                    local child = i * 2
                    if child > size then break end
                    if child < size and heapCost[child + 1] < heapCost[child] then child = child + 1 end
                    if heapCost[child] >= lastCost then break end
                    heapCost[i], heapNode[i] = heapCost[child], heapNode[child]
                    i = child
                end
                heapCost[i], heapNode[i] = lastCost, lastNode
            end
            return cost, node
        end
        for i = 1, #joins do
            local j = joins[i]
            local e = j.e
            local f = F[e]

            if Bit(f, 4) then
                local cost = OFF * j.d + j.t * C[e]
                if not dist[A[e]] or cost < dist[A[e]] then
                    dist[A[e]], walk[A[e]], nextOf[A[e]] = cost, j.d + j.t * L[e], nil
                    Push(cost, A[e])
                end
            end
            if Bit(f, 8) then
                local cost = OFF * j.d + (1 - j.t) * C[e]
                if not dist[B[e]] or cost < dist[B[e]] then
                    dist[B[e]], walk[B[e]], nextOf[B[e]] = cost, j.d + (1 - j.t) * L[e], nil
                    Push(cost, B[e])
                end
            end
        end
        while size > 0 do
            local cost, u = Pop()
            if cost <= dist[u] then
                local list = at[u]
                for i = 1, #list do
                    local e = list[i]
                    local f = F[e]
                    if side == 3 or Bit(f, side) then
                        local v, open
                        if B[e] == u then v, open = A[e], Bit(f, 4) else v, open = B[e], Bit(f, 8) end
                        if open then
                            local to = cost + C[e]
                            if not dist[v] or to < dist[v] then
                                dist[v], walk[v], nextOf[v] = to, walk[u] + L[e], u
                                Push(to, v)
                            end
                        end
                    end
                end
            end
        end
        return field
    end










    local PULL, LANE = 160, 18
    local function PullAhead(net, field, node, px, py)
        local X, Y, A, B, L, C, at = net.X, net.Y, net.A, net.B, net.L, net.C, net.at
        local passed = { node }
        local best, cur, walked = node, node, Yards(px, py, X[node], Y[node])
        for _ = 1, 40 do
            local nxt = field.next[cur]
            if not nxt then break end
            local edge
            for _, e in ipairs(at[cur] or {}) do
                if (A[e] == cur and B[e] == nxt) or (B[e] == cur and A[e] == nxt) then edge = e break end
            end
            if not edge then break end
            if L[edge] <= 0 or C[edge] / L[edge] > 1.15 then break end
            walked = walked + L[edge]
            if walked > PULL then break end
            local qx, qy = X[nxt], Y[nxt]
            local dx, dy = qx - px, qy - py
            local len2 = dx * dx + dy * dy
            if len2 <= 0 then break end
            local inLane = true
            for i = 1, #passed do
                local mx, my = X[passed[i]], Y[passed[i]]
                local t = math.max(0, math.min(1, ((mx - px) * dx + (my - py) * dy) / len2))
                if Yards(mx, my, px + t * dx, py + t * dy) > LANE then inLane = false break end
            end
            if not inLane then break end
            best = nxt
            passed[#passed + 1] = nxt
            cur = nxt
        end
        return best
    end












    local function RidgeBlock(c, px, py, tx, ty)
        if not (FDJ.WalkNetRidge and FDJ.WalkNetClear) then return false end
        if FDJ.WalkNetClear(c, px, py, tx, ty) then return false end
        return FDJ.WalkNetRidge(c, px, py, tx, ty) >= 100 or FDJ.WalkNetRidge(c, px, py, tx, ty, true) >= 150
    end

    local function Aim(memo, tx, ty, px, py, c)
        if not (Number(tx) and Number(ty) and Number(px) and Number(py)) or not CONTINENT_MAP[c] then return nil end
        local state = memo.walknet
        if state and state.c == c and Yards(state.tx, state.ty, tx, ty) < 2 then
            if Yards(px, py, state.px, state.py) < 4 then return state.aim, state.rest end
        else
            state = { c = c, tx = tx, ty = ty }
            memo.walknet = state
        end
        state.px, state.py, state.aim, state.rest = px, py, nil, nil
        local straight = Yards(px, py, tx, ty)
        local function Off(done)
            state.on, state.node, state.field = nil, nil, nil
            state.done = done and straight or nil
            return nil
        end
        if straight < 40 then return Off(true) end


        if state.done then
            if straight < state.done + 150 and not RidgeBlock(c, px, py, tx, ty) then return nil end
            state.done = nil
        end
        local net = Net(c)
        if not net then return nil end
        local X, Y = net.X, net.Y
        local here, there = ZoneAt(c, px, py), ZoneAt(c, tx, ty)
        local node, field = state.node, state.field










        local crossing = Crosses(c, Side(), px, py, tx, ty) or InCorridor(net, Side(), px, py)
        if here and here == there and not crossing then
            local side = Side()
            local plain = Field(net, c, side, tx, ty, true)
            local joins = not plain.none and Joins(net, c, side, px, py, NEAR) or nil
            local short
            for i = 1, joins and #joins or 0 do
                local j = joins[i]
                local e = j.e
                local f = net.F[e]
                local a, b = plain.walk[net.A[e]], plain.walk[net.B[e]]
                if Bit(f, 8) and a then
                    local w = j.d + j.t * net.L[e] + a
                    if not short or w < short then short = w end
                end
                if Bit(f, 4) and b then
                    local w = j.d + (1 - j.t) * net.L[e] + b
                    if not short or w < short then short = w end
                end
            end


            if short and short < straight * 1.2 + 60 and not RidgeBlock(c, px, py, tx, ty) then return Off(true) end
        end
        if node then



            local d = Yards(px, py, X[node], Y[node])
            if d > state.closest + 30 then
                node = nil
            else
                if d < state.closest then state.closest = d end







                if not state.lookX or Yards(px, py, state.lookX, state.lookY) >= 15 then
                    state.lookX, state.lookY = px, py
                    local side = Side()
                    local joins = Joins(net, c, side, px, py, NEAR)
                    local best, fresh, way
                    for i = 1, joins and #joins or 0 do
                        local j = joins[i]
                        local e = j.e
                        local f = net.F[e]
                        local na, nb = net.A[e], net.B[e]
                        if Bit(f, 8) and field.dist[na] then
                            local cost = OFF * j.d + j.t * net.C[e] + field.dist[na]
                            if not best or cost < best then best, fresh, way = cost, na, j.d + j.t * net.L[e] + field.walk[na] end
                        end
                        if Bit(f, 4) and field.dist[nb] then
                            local cost = OFF * j.d + (1 - j.t) * net.C[e] + field.dist[nb]
                            if not best or cost < best then best, fresh, way = cost, nb, j.d + (1 - j.t) * net.L[e] + field.walk[nb] end
                        end
                    end
                    if fresh and fresh ~= node and field.walk[node] and way + 25 < d + field.walk[node] then
                        node = fresh
                        state.closest = Yards(px, py, X[node], Y[node])
                    end
                end
            end
        end
        if not node then
            if not there then return Off() end
            local sameZone = here ~= nil and here == there and not state.on
            local side = Side()
            field = Field(net, c, side, tx, ty)
            if field.none then return Off() end
            local joins = Joins(net, c, side, px, py, NEAR)
            if joins and #joins == 0 then joins = Joins(net, c, side, px, py, FAR) end
            if not joins or #joins == 0 then return Off() end
            local A, B, C, F = net.A, net.B, net.C, net.F
            local dist = field.dist
            local L = net.L
            local best, way, pick
            for i = 1, #joins do
                local j = joins[i]
                local e = j.e
                local f = F[e]

                if Bit(f, 8) and dist[A[e]] then
                    local cost = OFF * j.d + j.t * C[e] + dist[A[e]]
                    if not best or cost < best then best, node, way, pick = cost, A[e], j.d + j.t * L[e] + field.walk[A[e]], j end
                end
                if Bit(f, 4) and dist[B[e]] then
                    local cost = OFF * j.d + (1 - j.t) * C[e] + dist[B[e]]
                    if not best or cost < best then best, node, way, pick = cost, B[e], j.d + (1 - j.t) * L[e] + field.walk[B[e]], j end
                end
            end
            if not node then return Off() end








            local onRoad = pick and pick.d <= ONROAD and L[pick.e] > 0 and C[pick.e] / L[pick.e] <= 0.9













            if way > straight * 6 + 600 and not memo.netTrust then
                state.node, state.field = nil, nil
                return nil
            end








            if sameZone and not onRoad and not crossing and FDJ.WalkNetClear and FDJ.WalkNetClear(c, px, py, tx, ty)
                and not (FDJ.WalkNetHostile and FDJ.WalkNetHostile(c, Side(), px, py, tx, ty)) then
                state.node, state.field = nil, nil
                return nil
            end














            if sameZone and not onRoad and not crossing and way < straight * LONGER + 60
                and not (FDJ.WalkNetRidge and FDJ.WalkNetRidge(c, px, py, tx, ty) >= 200)
                and not RidgeBlock(c, px, py, tx, ty) then
                state.node, state.field = nil, nil
                return nil
            end
            state.closest = Yards(px, py, X[node], Y[node])
        end


        if here and here == there and straight < 80 then return Off(true) end






        local guard = 0
        while guard < 50 do
            local following = field.next[node]
            local fx, fy = tx, ty
            if following then fx, fy = X[following], Y[following] end
            local nx, ny = X[node], Y[node]
            local past = Yards(px, py, nx, ny) <= PASSED
            if not past and Yards(px, py, fx, fy) < Yards(nx, ny, fx, fy) then
                local dx, dy = fx - nx, fy - ny
                local len2 = dx * dx + dy * dy
                local t = 0
                if len2 > 0 then t = math.max(0, math.min(1, ((px - nx) * dx + (py - ny) * dy) / len2)) end
                past = t > 0 and Yards(px, py, nx + t * dx, ny + t * dy) <= BESIDE
            end
            if not past then break end
            if not following then return Off(true) end
            node, guard = following, guard + 1
            state.closest = Yards(px, py, X[node], Y[node])
        end
        state.on, state.node, state.field = true, node, field



        local far = node
        if net.mesh then
            for _ = 1, 3 do
                local following = field.next[far]
                if not (following and far >= net.mesh and following >= net.mesh) then break end
                far = following
            end
        end
        local okPull, pulled = pcall(PullAhead, net, field, far, px, py)
        if okPull and pulled and field.walk[pulled] then far = pulled end
        if far ~= node then





            state.node, state.closest = far, Yards(px, py, X[far], Y[far])
            state.aim, state.rest = { X[far], Y[far] }, field.walk[far]
            return state.aim, state.rest
        end
        state.aim, state.rest = { X[node], Y[node] }, field.walk[node]
        return state.aim, state.rest
    end











    local DIRS = { { 1, 1, 0 }, { 2, -1, 0 }, { 4, 0, 1 }, { 8, 0, -1 }, { 16, 1, 1 }, { 32, 1, -1 }, { 64, -1, 1 }, { 128, -1, -1 } }
    local KIND_COST = { [1] = 1.0, [2] = 0.8, [3] = 1.3, [4] = 2.5, [5] = 1.0, [6] = 3.0 }

    local BITT = {}
    for k = 0, 7 do
        local bit, t = 2 ^ k, {}
        for m = 0, 255 do t[m] = math.floor(m / bit) % 2 == 1 end
        BITT[bit] = t
    end
    local function HasBit(mask, bit)
        local t = BITT[bit]
        local v = t and t[mask]
        if v ~= nil then return v end
        return math.floor(mask / bit) % 2 == 1
    end
    local grids


    local function Grids()
        if grids then return grids end
        grids = {}
        for _, data in ipairs(FDJ.WALKGRIDS or {}) do
            grids[#grids + 1] = { c = data.continent, x0 = data.x0, y0 = data.y0, cell = data.cell, nx = data.nx, ny = data.ny, data = data, fields = {},
                leave = data.leave == true, exits = type(data.exits) == "table" and data.exits or nil }
        end
        FDJ.WALKGRIDS = nil
        return grids
    end
    local function Ready(g)
        local data = g.data
        if not data then return g end
        g.data = nil
        do
            local nx, ny = data.nx, data.ny
            local open, cost = {}, {}

            local HEX = {}
            for k = 0, 9 do HEX[48 + k] = k end
            for k = 0, 5 do HEX[65 + k], HEX[97 + k] = 10 + k, 10 + k end
            local byte = string.byte
            for i = 1, nx do
                local row, kinds = data.open[i] or "", data.kind[i] or ""
                local ob = { byte(row, 1, 2 * ny) }
                local kb = { byte(kinds, 1, ny) }
                local base = (i - 1) * ny
                for j = 1, ny do
                    local idx = base + j
                    local hi, lo = HEX[ob[2 * j - 1] or 48], HEX[ob[2 * j] or 48]
                    local c = KIND_COST[(kb[j] or 48) - 48]
                    if c and hi and lo then
                        open[idx], cost[idx] = hi * 16 + lo, c
                    else
                        open[idx] = 0
                    end
                end
            end

            for i = 1, nx do
                for j = 1, ny do
                    local idx = (i - 1) * ny + j
                    local mask = open[idx]
                    if mask ~= 0 then
                        for d = 1, 8 do
                            local dir = DIRS[d]
                            if BITT[dir[1]][mask] then
                                local a, b = i + dir[2], j + dir[3]
                                if a < 1 or b < 1 or a > nx or b > ny or open[(a - 1) * ny + b] == 0 then
                                    mask = mask - dir[1]
                                elseif d > 4 then


                                    local viaX = HasBit(open[idx], dir[2] > 0 and 1 or 2) and HasBit(open[(a - 1) * ny + j] or 0, dir[3] > 0 and 4 or 8)
                                    local viaY = HasBit(open[idx], dir[3] > 0 and 4 or 8) and HasBit(open[(i - 1) * ny + b] or 0, dir[2] > 0 and 1 or 2)
                                    if viaX ~= viaY then mask = mask - dir[1] end
                                end
                            end
                        end
                        open[idx] = mask
                    end
                end
            end
            g.open, g.cost = open, cost
        end
        return g
    end

    local function CellAt(g, x, y)
        local i, j = math.floor((x - g.x0) / g.cell), math.floor((y - g.y0) / g.cell)
        if i < 0 or j < 0 or i >= g.nx or j >= g.ny then return nil end
        return i, j
    end

    local function Stand(g, x, y)
        local i, j = CellAt(g, x, y)
        if not i then return nil end
        if g.open[i * g.ny + j + 1] ~= 0 then return i * g.ny + j + 1 end
        local best, bestD
        for di = -3, 3 do
            for dj = -3, 3 do
                local a, b = i + di, j + dj
                if a >= 0 and b >= 0 and a < g.nx and b < g.ny and g.open[a * g.ny + b + 1] ~= 0 then
                    local d = Yards(x, y, g.x0 + (a + 0.5) * g.cell, g.y0 + (b + 0.5) * g.cell)
                    if not bestD or d < bestD then best, bestD = a * g.ny + b + 1, d end
                end
            end
        end
        return best
    end
    local function Centre(g, idx)
        local i = math.floor((idx - 1) / g.ny)
        local j = idx - 1 - i * g.ny
        return g.x0 + (i + 0.5) * g.cell, g.y0 + (j + 0.5) * g.cell
    end










    local function GridField(g, goal, tx, ty, from)
        for i = 1, #g.fields do
            local f = g.fields[i]
            if f.goal == goal then
                if not f.limit or not from or (f.dist[from] and f.dist[from] <= f.limit) then return f end
                table.remove(g.fields, i)
                break
            end
        end
        local limit
        local ny, open, cost, cell = g.ny, g.open, g.cost, g.cell
        local dist, walk, heapCost, heapNode, size
        if type(goal) == "number" then
            dist, walk = { [goal] = 0 }, { [goal] = 0 }
            heapCost, heapNode, size = { 0 }, { goal }, 1
        else
            dist, walk, heapCost, heapNode, size = {}, {}, {}, {}, 0
            local edge = {}


            local north, south = tx >= g.x0 + g.nx * cell, tx < g.x0
            local west, east = ty >= g.y0 + ny * cell, ty < g.y0
            local ex = g.exits or {}
            local function Mark(s, k) return type(s) ~= "string" or string.sub(s, k, k) == "1" end
            local function Add(i, j)
                local idx = i * ny + j + 1
                local out = (i == 0 and south and Mark(ex.south, j + 1)) or (i == g.nx - 1 and north and Mark(ex.north, j + 1))
                    or (j == 0 and east and Mark(ex.east, i + 1)) or (j == ny - 1 and west and Mark(ex.west, i + 1))
                if out and open[idx] ~= 0 and not dist[idx] then
                    local x, y = Centre(g, idx)
                    local d = Yards(x, y, tx, ty)
                    dist[idx], walk[idx] = d, d
                    edge[#edge + 1] = idx
                end
            end
            for i = 0, g.nx - 1 do Add(i, 0) Add(i, ny - 1) end
            for j = 1, ny - 2 do Add(0, j) Add(g.nx - 1, j) end

            table.sort(edge, function(a, b) return dist[a] < dist[b] end)
            for k = 1, #edge do heapCost[k], heapNode[k] = dist[edge[k]], edge[k] end
            size = #edge
        end
        while size > 0 do
            local c, u = heapCost[1], heapNode[1]
            local lastCost, lastNode = heapCost[size], heapNode[size]
            heapCost[size], heapNode[size] = nil, nil
            size = size - 1
            if size > 0 then
                local i = 1
                while true do
                    local child = i * 2
                    if child > size then break end
                    if child < size and heapCost[child + 1] < heapCost[child] then child = child + 1 end
                    if heapCost[child] >= lastCost then break end
                    heapCost[i], heapNode[i] = heapCost[child], heapNode[child]
                    i = child
                end
                heapCost[i], heapNode[i] = lastCost, lastNode
            end
            if limit and c > limit then break end
            if u == from then limit = c * 1.3 + 150 end
            if c <= dist[u] then
                for d = 1, 8 do
                    local dir = DIRS[d]


                    local v = u - dir[2] * ny - dir[3]
                    if HasBit(open[v] or 0, dir[1]) then
                        local len = (d > 4 and 1.41421356 or 1) * cell
                        local to = c + len * (cost[u] + (cost[v] or 1)) / 2
                        if not dist[v] or to < dist[v] then
                            dist[v], walk[v] = to, walk[u] + len
                            size = size + 1
                            local i = size
                            while i > 1 do
                                local parent = math.floor(i / 2)
                                if heapCost[parent] <= to then break end
                                heapCost[i], heapNode[i] = heapCost[parent], heapNode[parent]
                                i = parent
                            end
                            heapCost[i], heapNode[i] = to, v
                        end
                    end
                end
            end
        end
        local field = { goal = goal, dist = dist, walk = walk, limit = (size > 0) and limit or nil }
        if #g.fields >= 4 then table.remove(g.fields, 1) end
        g.fields[#g.fields + 1] = field
        return field
    end


    local function Clear(g, ax, ay, bx, by)
        local i, j = CellAt(g, ax, ay)
        local ei, ej = CellAt(g, bx, by)
        if not i or not ei then return false end
        local ny, open, cell = g.ny, g.open, g.cell
        if open[i * ny + j + 1] == 0 then return false end

        local dx, dy = bx - ax, by - ay
        local si, sj = dx > 0 and 1 or -1, dy > 0 and 1 or -1
        local huge = math.huge
        local tMaxX = dx ~= 0 and ((g.x0 + (i + (dx > 0 and 1 or 0)) * cell) - ax) / dx or huge
        local tMaxY = dy ~= 0 and ((g.y0 + (j + (dy > 0 and 1 or 0)) * cell) - ay) / dy or huge
        local tDX = dx ~= 0 and cell / math.abs(dx) or huge
        local tDY = dy ~= 0 and cell / math.abs(dy) or huge
        local guard = 0
        while (i ~= ei or j ~= ej) and guard < 400 do
            guard = guard + 1
            local mask = open[i * ny + j + 1]
            if tMaxX < tMaxY then
                if not HasBit(mask, si > 0 and 1 or 2) then return false end
                i, tMaxX = i + si, tMaxX + tDX
            else
                if not HasBit(mask, sj > 0 and 4 or 8) then return false end
                j, tMaxY = j + sj, tMaxY + tDY
            end
            if i < 0 or j < 0 or i >= g.nx or j >= ny then return false end
        end
        return i == ei and j == ej
    end


    local function Edge(g, ax, ay, bx, by)
        local dx, dy = bx - ax, by - ay
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 0.001 then return nil end
        local x1, y1 = g.x0 + g.nx * g.cell, g.y0 + g.ny * g.cell
        local t = 1
        if dx > 0 and bx >= x1 then t = math.min(t, (x1 - ax) / dx) elseif dx < 0 and bx < g.x0 then t = math.min(t, (g.x0 - ax) / dx) end
        if dy > 0 and by >= y1 then t = math.min(t, (y1 - ay) / dy) elseif dy < 0 and by < g.y0 then t = math.min(t, (g.y0 - ay) / dy) end
        t = t - g.cell * 0.25 / len
        if t <= 0 then return nil end
        local ex, ey = ax + dx * t, ay + dy * t
        if not CellAt(g, ex, ey) then return nil end
        return ex, ey
    end



    local function GridAim(memo, tx, ty, px, py, c)
        if not (Number(tx) and Number(ty) and Number(px) and Number(py)) then return false end
        local g, off
        for _, grid in ipairs(Grids()) do
            if grid.c == c and CellAt(grid, px, py) then
                if CellAt(grid, tx, ty) then g = grid break end
                if grid.leave and not off then off = grid end
            end
        end
        g = g or off
        if not g then memo.walkgrid = nil return false end
        Ready(g)
        local state = memo.walkgrid
        if state and state.g == g and Yards(state.tx, state.ty, tx, ty) < 1 and Yards(state.px, state.py, px, py) < 2 then
            return true, state.aim, state.rest
        end
        local away = CellAt(g, tx, ty) == nil
        local goal = away and string.format("off:%.0f:%.0f", tx, ty) or Stand(g, tx, ty)
        local from = Stand(g, px, py)
        if not goal or not from then memo.walkgrid = nil return false end
        local field = GridField(g, goal, tx, ty, from)
        local dist = field.dist
        if not dist[from] then memo.walkgrid = nil return false end
        state = { g = g, tx = tx, ty = ty, px = px, py = py }
        memo.walkgrid = state

        local ny, open = g.ny, g.open
        local way, at = {}, from
        for n = 1, 80 do
            if at == goal then break end
            local best, bestD
            local mask = open[at]
            for d = 1, 8 do
                local dir = DIRS[d]
                if HasBit(mask, dir[1]) then
                    local v = at + dir[2] * ny + dir[3]
                    if dist[v] and (not bestD or dist[v] < bestD) then best, bestD = v, dist[v] end
                end
            end
            if not best or bestD >= dist[at] then break end
            at = best
            way[n] = at
        end

        local sx, sy = px, py
        local si, sj = CellAt(g, px, py)
        if not si or si * ny + sj + 1 ~= from then sx, sy = Centre(g, from) end
        if away then

            local ex, ey = Edge(g, sx, sy, tx, ty)
            if ex and Clear(g, sx, sy, ex, ey) then return true, nil, nil end
        else
            if at == goal and Clear(g, sx, sy, tx, ty) then return true, nil, nil end
            if at == goal then
                local gx, gy = Centre(g, goal)
                if Clear(g, sx, sy, gx, gy) then return true, nil, nil end
            end
        end
        local aimCell
        for n = #way, 1, -1 do
            local x, y = Centre(g, way[n])
            if Clear(g, sx, sy, x, y) then aimCell = way[n] break end
        end
        aimCell = aimCell or way[1]
        if not aimCell then return true, nil, nil end
        local ax, ay = Centre(g, aimCell)
        state.aim, state.rest = { ax, ay }, field.walk[aimCell]
        return true, state.aim, state.rest
    end




    function FDJ.WalkNetYards(px, py, tx, ty, c)
        if not (Number(tx) and Number(ty) and Number(px) and Number(py)) or not CONTINENT_MAP[c] then return nil end
        local ok, yards = pcall(function()
            local net = Net(c)
            if not net then return nil end
            local side = Side()
            local field = Field(net, c, side, tx, ty)
            if field.none then return nil end
            local joins = Joins(net, c, side, px, py, NEAR)
            if joins and #joins == 0 then joins = Joins(net, c, side, px, py, FAR) end
            local A, B, C, F, L, dist = net.A, net.B, net.C, net.F, net.L, field.dist
            local best, way
            for i = 1, joins and #joins or 0 do
                local j = joins[i]
                local e = j.e
                if Bit(F[e], 8) and dist[A[e]] then
                    local cost = OFF * j.d + j.t * C[e] + dist[A[e]]
                    if not best or cost < best then best, way = cost, j.d + j.t * L[e] + field.walk[A[e]] end
                end
                if Bit(F[e], 4) and dist[B[e]] then
                    local cost = OFF * j.d + (1 - j.t) * C[e] + dist[B[e]]
                    if not best or cost < best then best, way = cost, j.d + (1 - j.t) * L[e] + field.walk[B[e]] end
                end
            end
            return way
        end)
        return ok and yards or nil
    end





















    local function Barred(c, side, ax, ay, bx, by)
        if Crosses(c, side, ax, ay, bx, by) then return true end
        return (FDJ.WalkNetHostile and FDJ.WalkNetHostile(c, side, ax, ay, bx, by)) and true or false
    end
    local function CoarseAim(memo, tx, ty, px, py, c)
        if not (FDJ.WalkNetPath and FDJ.WalkNetClear and CONTINENT_MAP[c]) then return false end
        if not (Number(tx) and Number(ty) and Number(px) and Number(py)) then return false end
        local straight = Yards(px, py, tx, ty)
        if straight < 60 or straight > 1500 then memo.coarse = nil return false end



        if not (FDJ.WalkNetSolid and FDJ.WalkNetSolid(c, tx, ty)) then return false end







        local hold = false
        if not FDJ.WalkNetSolid(c, px, py) then
            local held = memo.coarse
            if not (held and held.on and held.path and held.tx == tx and held.ty == ty and held.c == c
                and held.x and Yards(px, py, held.x, held.y) < 60) then return false end
            hold = true
        end









        local side = Side()
        do
            local okNet, net = pcall(Net, c)
            if okNet and net and InCorridor(net, side, px, py) then return false end
        end
        local st = memo.coarse
        if not (st and st.tx == tx and st.ty == ty and st.c == c) then
            st = { tx = tx, ty = ty, c = c }
            memo.coarse = st
        end
        if not hold and (not st.x or Yards(px, py, st.x, st.y) >= 20) then
            st.x, st.y, st.ax = px, py, nil
            st.path = nil
            st.clear = (FDJ.WalkNetClear(c, px, py, tx, ty) and not Barred(c, side, px, py, tx, ty)) and true or false
            if not st.clear then
                local corners, yards = FDJ.WalkNetPath(c, px, py, tx, ty,
                    function(x, y) return Barred(c, side, x, y, x, y) end,
                    function(ax, ay, bx, by) return Barred(c, side, ax, ay, bx, by) end)
                if corners then
                    local way = FDJ.WalkNetYards(px, py, tx, ty, c)

                    if not way or yards <= way * (st.on and 1.15 or 1) then st.path = corners end
                end
            end
            st.on = st.path ~= nil
        end
        if st.clear then return true, nil, nil end
        local path = st.path
        if not path then return false end
        if hold then


            local k = st.k
            if k and st.aim and k < #path and Yards(px, py, st.aim[1], st.aim[2]) <= 12 then
                k = k + 1
                st.k = k
                if k == #path then
                    st.aim, st.rest = nil, nil
                else
                    local rest = 0
                    for i = k, #path - 1 do rest = rest + Yards(path[i][1], path[i][2], path[i + 1][1], path[i + 1][2]) end
                    st.aim, st.rest = { path[k][1], path[k][2] }, rest
                end
            end
            return true, st.aim, st.rest
        end
        if not st.ax or Yards(px, py, st.ax, st.ay) >= 5 then
            st.ax, st.ay = px, py
            local k = 1
            for i = #path, 1, -1 do
                if FDJ.WalkNetClear(c, px, py, path[i][1], path[i][2]) and not Barred(c, side, px, py, path[i][1], path[i][2]) then k = i break end
            end
            st.k = k
            if k == #path then
                st.aim, st.rest = nil, nil
            else
                local rest = 0
                for i = k, #path - 1 do rest = rest + Yards(path[i][1], path[i][2], path[i + 1][1], path[i + 1][2]) end
                st.aim, st.rest = { path[k][1], path[k][2] }, rest
            end
        end
        return true, st.aim, st.rest
    end













    local function SwimLine(memo, tx, ty, px, py, c)
        if not (FDJ.WalkNetWater and CONTINENT_MAP[c]) then return false end
        if not (Number(tx) and Number(ty) and Number(px) and Number(py)) then return false end
        local straight = Yards(px, py, tx, ty)
        if straight < 60 or straight > 1000 then memo.swim = nil return false end
        local st = memo.swim
        if not (st and st.tx == tx and st.ty == ty and st.c == c) then
            st = { tx = tx, ty = ty, c = c }
            memo.swim = st
        end
        if not st.x or Yards(px, py, st.x, st.y) >= 20 then
            st.x, st.y, st.go = px, py, false
            local wet = FDJ.WalkNetWater(c, px, py, tx, ty)
            local side = Side()
            local okNet, net = pcall(Net, c)

            if wet >= 30 and not (FDJ.WalkNetRidge and FDJ.WalkNetRidge(c, px, py, tx, ty) >= 100)
                and not Barred(c, side, px, py, tx, ty) and not (okNet and net and InCorridor(net, side, px, py)) then
                local dry = FDJ.WalkNetYards(px, py, tx, ty, c)
                if FDJ.WalkNetPath and FDJ.WalkNetSolid and FDJ.WalkNetSolid(c, px, py) and FDJ.WalkNetSolid(c, tx, ty) then
                    local _, yards = FDJ.WalkNetPath(c, px, py, tx, ty,
                        function(x, y) return Barred(c, side, x, y, x, y) end,
                        function(ax, ay, bx, by) return Barred(c, side, ax, ay, bx, by) end)
                    if yards and (not dry or yards < dry) then dry = yards end
                end

                if dry and (straight - wet) / 7 + wet / 4.67 < dry / 11.2 * (st.on and 1.25 or 1) then st.go = true end
            end
            st.on = st.go
        end
        return st.go == true
    end

    function FDJ.WalkNetAim(memo, tx, ty, px, py, continent, gridOnly)
        if type(memo) ~= "table" then return nil end
        local okGrid, handled, aim, rest = pcall(GridAim, memo, tx, ty, px, py, continent)
        if okGrid and handled then return aim, rest end
        if gridOnly then return nil end
        local okSwim, swim = pcall(SwimLine, memo, tx, ty, px, py, continent)
        if okSwim and swim then return nil end
        local okCoarse, used, coarseAim, coarseRest = pcall(CoarseAim, memo, tx, ty, px, py, continent)
        if okCoarse and used then return coarseAim, coarseRest end
        local ok, netAim, netRest = pcall(Aim, memo, tx, ty, px, py, continent)
        if ok and netAim then return netAim, netRest end
        return nil
    end
end
