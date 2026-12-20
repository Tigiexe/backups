















local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local ANCHORS = {
    { 26, 6341.4, 557.7, 16.3 },
    { 38, -1767.6, 3263.9, 4.9 },
    { 41, -4373.8, 3338.6, 12.3 },
    { 73, -6761.8, 772.0, 88.9 },
    { 30, -5407.7, -2414.3, 90.3 },
    { 32, -3825.4, -4516.6, 10.4 },
    { 67, 2271.1, -5340.8, 87.1 },
    { 65, 6205.9, -1949.6, 571.3 },
    { 559, 5283.2, -3306.7, 1658.9 },
}
local OLD = 10
local MAX_MISS = 15

local state = { readings = {}, index = 0 }
local view
local dot
local kept, keptAlpha








local giveBackLater, HookDetails = false, nil
local function QuestDetailsOpen()
    local f = _G.QuestMapFrame
    local d = f and f.DetailsFrame
    return d and d.IsShown and d:IsShown() and true or false
end






local function QuestLogBusy()
    if QuestDetailsOpen() then return true end
    local f = _G.QuestMapFrame
    return f and f.IsVisible and f:IsVisible() and f.IsMouseOver and f:IsMouseOver() and true or false
end
local last = {}

local function Available()

    return type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
        and type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function"
        and type(C_Navigation.HasValidScreenPosition) == "function" and type(C_Navigation.WasClampedToScreen) == "function"
end

local function PinType()
    return (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
end


local function Solve(points, x, y, z)
    if #points < 4 then return nil end
    local function Miss(px, py, pz)
        local sum = 0
        for _, p in ipairs(points) do
            local e = math.sqrt((px - p[1]) ^ 2 + (py - p[2]) ^ 2 + (pz - p[3]) ^ 2) - p[4]
            sum = sum + e * e
        end
        return sum
    end
    local miss = Miss(x, y, z)
    local damp = 0.001
    for _ = 1, 80 do

        local m = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
        local r = { 0, 0, 0 }
        for _, p in ipairs(points) do
            local dx, dy, dz = x - p[1], y - p[2], z - p[3]
            local len = math.sqrt(dx * dx + dy * dy + dz * dz)
            if len < 0.001 then len = 0.001 end
            local g = { dx / len, dy / len, dz / len }
            local e = len - p[4]
            for a = 1, 3 do
                r[a] = r[a] + g[a] * e
                for b = 1, 3 do m[(a - 1) * 3 + b] = m[(a - 1) * 3 + b] + g[a] * g[b] end
            end
        end
        m[1], m[5], m[9] = m[1] * (1 + damp) + 1e-9, m[5] * (1 + damp) + 1e-9, m[9] * (1 + damp) + 1e-6
        local det = m[1] * (m[5] * m[9] - m[6] * m[8]) - m[2] * (m[4] * m[9] - m[6] * m[7]) + m[3] * (m[4] * m[8] - m[5] * m[7])
        if math.abs(det) < 1e-18 then return nil end
        local sx = (r[1] * (m[5] * m[9] - m[6] * m[8]) - m[2] * (r[2] * m[9] - m[6] * r[3]) + m[3] * (r[2] * m[8] - m[5] * r[3])) / det
        local sy = (m[1] * (r[2] * m[9] - m[6] * r[3]) - r[1] * (m[4] * m[9] - m[6] * m[7]) + m[3] * (m[4] * r[3] - r[2] * m[7])) / det
        local sz = (m[1] * (m[5] * r[3] - r[2] * m[8]) - m[2] * (m[4] * r[3] - r[2] * m[7]) + r[1] * (m[4] * m[8] - m[5] * m[7])) / det
        local nx, ny, nz = x - sx, y - sy, z - sz
        local now = Miss(nx, ny, nz)
        if now < miss then
            x, y, z, miss = nx, ny, nz, now
            damp = math.max(damp / 3, 1e-7)
            if math.abs(sx) + math.abs(sy) + math.abs(sz) < 0.01 then break end
        else
            damp = damp * 4
            if damp > 1e6 then break end
        end
    end
    return x, y, z, math.sqrt(miss / #points)
end
FDJ.DungeonPosSolve = Solve












local GLIDE = 0.12
local function SolveMoving(points, x, y, z, now)
    if #points < 8 then return nil end
    local vx, vy = 0, 0
    for _ = 1, 10 do
        local m, r = {}, { 0, 0, 0, 0, 0 }
        for i = 1, 25 do m[i] = 0 end
        for _, p in ipairs(points) do
            local tau = (tonumber(p[5]) or now) - now
            local dx, dy, dz = x + vx * tau - p[1], y + vy * tau - p[2], z - p[3]
            local len = math.sqrt(dx * dx + dy * dy + dz * dz)
            if len < 0.001 then len = 0.001 end
            local g = { dx / len, dy / len, dz / len, dx / len * tau, dy / len * tau }
            local e = p[4] - len
            for a = 1, 5 do
                r[a] = r[a] + g[a] * e
                for b = 1, 5 do m[(a - 1) * 5 + b] = m[(a - 1) * 5 + b] + g[a] * g[b] end
            end
        end
        m[1], m[7], m[13], m[19], m[25] = m[1] + 1e-9, m[7] + 1e-9, m[13] + 1e-6, m[19] + 1e-9, m[25] + 1e-9

        for c = 1, 5 do
            local best = c
            for k = c + 1, 5 do
                if math.abs(m[(k - 1) * 5 + c]) > math.abs(m[(best - 1) * 5 + c]) then best = k end
            end
            if math.abs(m[(best - 1) * 5 + c]) < 1e-15 then return nil end
            if best ~= c then
                for b = 1, 5 do m[(c - 1) * 5 + b], m[(best - 1) * 5 + b] = m[(best - 1) * 5 + b], m[(c - 1) * 5 + b] end
                r[c], r[best] = r[best], r[c]
            end
            for k = c + 1, 5 do
                local f = m[(k - 1) * 5 + c] / m[(c - 1) * 5 + c]
                for b = c, 5 do m[(k - 1) * 5 + b] = m[(k - 1) * 5 + b] - f * m[(c - 1) * 5 + b] end
                r[k] = r[k] - f * r[c]
            end
        end
        local step = {}
        for c = 5, 1, -1 do
            local sum = r[c]
            for b = c + 1, 5 do sum = sum - m[(c - 1) * 5 + b] * step[b] end
            step[c] = sum / m[(c - 1) * 5 + c]
        end
        x, y, z, vx, vy = x + step[1], y + step[2], z + step[3], vx + step[4], vy + step[5]
        if math.abs(step[1]) + math.abs(step[2]) + math.abs(step[3]) + math.abs(step[4]) + math.abs(step[5]) < 0.001 then break end
    end
    if x ~= x or y ~= y or vx ~= vx or vy ~= vy or vx * vx + vy * vy > 3600 then return nil end
    return x, y
end
FDJ.DungeonPosSolveMoving = SolveMoving



















local MarkStep, MarkReset, MarkInfo, MarkIdle
do
local MARKS = {
    { 10, 478.9, 1536.6, 131.1 },
    { 11, 1568.6, 268.0, -43.3 },
    { 26, 6341.4, 557.7, 16.3 },
    { 27, 8643.6, 841.0, 23.4 },
    { 28, 2827.3, -289.2, 107.0 },
    { 30, -5407.7, -2414.3, 90.3 },
    { 32, -3825.4, -4516.6, 10.4 },
    { 33, 2681.1, 1461.7, 232.7 },
    { 37, 139.2, 1325.8, 193.3 },
    { 38, -1767.6, 3263.9, 4.9 },
    { 41, -4373.8, 3338.6, 12.3 },
    { 48, 5068.4, -337.2, 367.4 },
    { 49, 7458.5, -2487.2, 462.4 },
    { 52, 6799.2, -4742.4, 701.5 },
    { 53, 6813.1, -4611.1, 710.7 },
    { 58, 3374.7, 997.0, 5.1 },
    { 62, 7793.6, -2403.5, 489.4 },
    { 63, 7787.7, -2404.1, 489.6 },
    { 65, 6205.9, -1949.6, 571.3 },
    { 67, 2271.1, -5340.8, 87.1 },
    { 69, 7470.4, -2123.4, 492.4 },
    { 73, -6761.8, 772.0, 88.9 },
    { 559, 5283.2, -3306.7, 1658.9 },


    { 4, -10628.9, 1036.7, 34.07 },
    { 5, -9429.1, -2231.4, 68.62 },
    { 6, -4821.8, -1155.4, 502.21 },
    { 7, -3792.3, -783.3, 9.06 },
    { 8, -5421.9, -2930.0, 347.24 },
    { 12, -10515.5, -1261.7, 41.29 },
    { 13, -0.1, -859.9, 58.80 },
    { 14, -711.5, -515.5, 25.93 },
    { 16, -1240.5, -2515.1, 22.14 },
    { 18, -14444.3, 509.6, 26.20 },
    { 19, -14473.0, 464.1, 36.46 },
    { 20, -12414.2, 146.3, 3.31 },
    { 21, -6634.0, -2180.1, 244.13 },
    { 22, -1197.2, 29.7, 176.83 },
    { 23, 1677.6, -4315.7, 61.17 },
    { 25, -441.8, -2596.1, 96.04 },
    { 29, 966.6, 1040.3, 104.05 },
    { 31, -4491.9, -775.9, -39.53 },
    { 39, -7224.0, -3734.6, 8.39 },
    { 40, -7048.9, -3780.4, 10.19 },
    { 42, -4419.9, 199.3, 25.03 },
    { 43, 283.7, -2002.8, 194.71 },
    { 44, 3661.5, -4390.4, 113.06 },
    { 45, -11112.2, -3435.7, 79.14 },
    { 55, -3147.4, -2842.2, 34.59 },
    { 56, -10457.0, -3279.2, 21.39 },
    { 61, 2302.4, -2524.6, 104.38 },
    { 64, 2722.0, -3880.6, 100.87 },
    { 66, 931.3, -1430.1, 64.65 },
    { 68, 2327.4, -5286.9, 81.79 },
    { 70, -7504.0, -2187.5, 165.50 },
    { 71, -8364.6, -2738.4, 185.46 },
    { 72, -6811.4, 836.7, 49.81 },
    { 74, -6552.6, -1168.3, 309.29 },
    { 75, -6554.9, -1100.1, 309.56 },
    { 76, -635.3, -4720.5, 5.37 },
    { 77, -2380.7, -1882.7, 95.83 },
    { 79, -6113.8, -1142.7, -187.64 },
    { 80, -894.6, -3773.0, 11.47 },
}
local mk = { read = {}, turn = 0 }
local MARK_WINDOW = 0.6





local MARK_FIT = 0.1
local MARK_FIT_MOVING = 0.15
local function MarkSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end























local MARK_BACK = 1.27414
local MARK_PACE = 16
local function MarkBackScale(w, h, F, edge)
    local key = string.format("%dx%d/%.1f", w, h, F)
    if mk.backFor ~= key then
        mk.backFor, mk.backK, mk.backS = key, nil, {}
        local kept = type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.markBack
        if type(kept) == "table" and kept.key == key and tonumber(kept.span) and kept.span > 0.5 and kept.span < 3 then
            mk.backK = (w / 2 - edge) / kept.span
        elseif math.abs(w / h - 16 / 9) < 0.01 and math.abs(F - (h / 2) / math.tan(math.rad(27))) < 0.5 then
            mk.backK = (w / 2 - edge) / MARK_BACK
        end
    end
    return mk.backK or nil
end


local function MarkBackLearn(r, cam, w, edge)
    local m = r.mark
    local cyw, syw, cp, sp = math.cos(cam[4]), math.sin(cam[4]), math.cos(cam[5]), math.sin(cam[5])
    local dx, dy, dz = m[2] - cam[1], m[3] - cam[2], m[4] - cam[3]
    local xc, zc = dx * syw - dy * cyw, dx * cyw * cp + dy * syw * cp + dz * sp
    if zc >= 0 then return end
    local th = math.atan2(xc, zc)
    local beta = th >= 0 and (math.pi - th) or (-math.pi - th)
    if math.abs(beta) < 0.3 or math.abs(r.x - w / 2) < 100 then return end
    local span = (w / 2 - edge) * beta / (r.x - w / 2)
    if not (span > 0.5 and span < 3) then return end
    local S = mk.backS or {}
    mk.backS = S
    S[#S + 1] = span
    if #S > 15 then table.remove(S, 1) end
    if #S < 5 then return end
    local sorted = {}
    for i = 1, #S do sorted[i] = S[i] end
    table.sort(sorted)
    local mid = sorted[math.floor((#sorted + 1) / 2)]
    local agree = 0
    for i = 1, #sorted do if math.abs(sorted[i] - mid) <= 0.003 * mid then agree = agree + 1 end end
    if agree >= 5 then
        mk.backK = (w / 2 - edge) / mid
        if type(ForeverDungeonJournalDB) == "table" then ForeverDungeonJournalDB.markBack = { key = mk.backFor, span = mid } end
    elseif #S >= 15 then
        mk.backK = false
    end
end







do
    local ev = CreateFrame and CreateFrame("Frame")
    if ev then
        local okA = pcall(ev.RegisterEvent, ev, "PLAYER_STARTED_MOVING")
        local okB = pcall(ev.RegisterEvent, ev, "PLAYER_STOPPED_MOVING")
        if okA and okB then
            ev:SetScript("OnEvent", function(_, event)
                mk.walk = event == "PLAYER_STARTED_MOVING"
                mk.walkAt = (GetTime and GetTime()) or 0
                mk.walkSeen = (mk.walkSeen or 0) + 1
            end)
        end
    end
end


local function MarkScreen()
    local w, h = 0, 0
    if type(GetPhysicalScreenSize) == "function" then
        local ok, pw, ph = pcall(GetPhysicalScreenSize)
        if ok then w, h = tonumber(pw) or 0, tonumber(ph) or 0 end
    end
    if w <= 0 or h <= 0 then return nil end
    local fov = 90
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, "cameraFov")
        if ok and tonumber(v) and tonumber(v) > 10 and tonumber(v) < 170 then fov = tonumber(v) end
    end
    return w, h, (h / 2) / math.tan(math.rad(fov * 0.3))
end


local function MarkRead(h)
    local N = C_Navigation
    local okF, f = pcall(N.GetFrame)
    if not okF or not f or not f.GetCenter then return nil end
    local okV, valid = pcall(N.HasValidScreenPosition)
    if not okV or MarkSecret(valid) or not valid then return nil end
    local okC, clamped = pcall(N.WasClampedToScreen)
    if not okC or MarkSecret(clamped) then return nil end
    local ok, cx, cy = pcall(f.GetCenter, f)
    if not ok or MarkSecret(cx) or MarkSecret(cy) or not cx or not cy then return nil end
    local okS, scale = pcall(f.GetEffectiveScale, f)
    scale = (okS and tonumber(scale) or 1) * (h / 768)
    return cx * scale, cy * scale, clamped and true or false
end


local function MarkMiss(p, list, w, h, F, now)
    local out, sum, lines = {}, 0, 0
    for i, r in ipairs(list) do
        local m = r.mark
        local tau = p[6] and (r.at - now) or 0
        local yaw, pitch = p[4] + (p[8] or 0) * tau, p[5] + (p[9] or 0) * tau
        local cyw, syw, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
        local dx, dy, dz = m[2] - (p[1] + (p[6] or 0) * tau), m[3] - (p[2] + (p[7] or 0) * tau), m[4] - p[3]
        local xc = dx * syw - dy * cyw
        local yc = -dx * cyw * sp - dy * syw * sp + dz * cp
        local zc = dx * cyw * cp + dy * syw * cp + dz * sp
        local ex, ey
        if r.back then


            local th = math.atan2(xc, zc)
            ex, ey = w / 2 + (mk.backK or 0) * (th >= 0 and (math.pi - th) or (-math.pi - th)) - r.x, 0
            lines = lines + 1
        elseif zc < 1 then
            ex, ey = 1e4, 1e4
            lines = lines + 2
        else
            ex, ey = w / 2 + F * xc / zc - r.x, h / 2 + F * yc / zc - r.y
            lines = lines + 2
        end
        out[2 * i - 1], out[2 * i] = ex, ey
        sum = sum + ex * ex + ey * ey
    end


    if list.feet then
        local e = p[3] + list.zoom * math.sin(p[5]) - 2 - list.feet
        out[#out + 1] = e
        sum = sum + e * e
        lines = lines + 1
    end
    return out, sum, lines
end

local MARK_STEP = { 0.5, 0.5, 0.5, 1e-5, 1e-5, 0.05, 0.05, 1e-4, 1e-4 }
local function MarkSolve(list, guess, w, h, F, now, rounds)
    local n = #guess
    local p = {}
    for i = 1, n do p[i] = guess[i] end
    local res, cost, lines = MarkMiss(p, list, w, h, F, now)
    local damp = 1e-3
    for _ = 1, rounds or 40 do

        local J = {}
        for j = 1, n do
            local keep = p[j]
            p[j] = keep + MARK_STEP[j]
            local r2 = MarkMiss(p, list, w, h, F, now)
            p[j] = keep
            local col = {}
            for i = 1, #res do col[i] = (r2[i] - res[i]) / MARK_STEP[j] end
            J[j] = col
        end
        local A, g = {}, {}
        for a = 1, n do
            A[a] = {}
            local s = 0
            for i = 1, #res do s = s + J[a][i] * res[i] end
            g[a] = -s
            for b = 1, n do
                local t = 0
                for i = 1, #res do t = t + J[a][i] * J[b][i] end
                A[a][b] = t
            end
        end
        local stepped = false
        for _ = 1, 8 do

            local M = {}
            for a = 1, n do
                M[a] = {}
                for b = 1, n do M[a][b] = A[a][b] end
                M[a][a] = M[a][a] * (1 + damp) + 1e-12
                M[a][n + 1] = g[a]
            end
            local okSolve = true
            for a = 1, n do
                local big = a
                for b = a + 1, n do if math.abs(M[b][a]) > math.abs(M[big][a]) then big = b end end
                M[a], M[big] = M[big], M[a]
                if math.abs(M[a][a]) < 1e-20 then okSolve = false break end
                for b = a + 1, n do
                    local k = M[b][a] / M[a][a]
                    for c = a, n + 1 do M[b][c] = M[b][c] - k * M[a][c] end
                end
            end
            if okSolve then
                local d = {}
                for a = n, 1, -1 do
                    local s = M[a][n + 1]
                    for b = a + 1, n do s = s - M[a][b] * d[b] end
                    d[a] = s / M[a][a]
                end
                local q = {}
                for a = 1, n do q[a] = p[a] + d[a] end
                local r2, c2 = MarkMiss(q, list, w, h, F, now)
                if c2 < cost then
                    local gain = cost - c2
                    p, res, cost = q, r2, c2
                    damp = math.max(damp / 4, 1e-9)
                    stepped = gain > 1e-9 * (1 + cost)
                    break
                end
            end
            damp = damp * 6
            if damp > 1e9 then break end
        end
        if not stepped then break end
    end
    return p, math.sqrt(cost / math.max(1, lines or #res)), res
end
FDJ.DungeonPosMarkSolve = MarkSolve

local function MarkSee(cam, x, y, z, w, h, F)
    local cyw, syw, cp, sp = math.cos(cam[4]), math.sin(cam[4]), math.cos(cam[5]), math.sin(cam[5])
    local dx, dy, dz = x - cam[1], y - cam[2], z - cam[3]
    local zc = dx * cyw * cp + dy * syw * cp + dz * sp
    if zc < 1 then return nil end
    return w / 2 + F * (dx * syw - dy * cyw) / zc, h / 2 + F * (-dx * cyw * sp - dy * syw * sp + dz * cp) / zc, zc
end


local function MarkPace(p, zoom)
    if not p[6] then return 0 end
    local turn, tilt = p[8] or 0, p[9] or 0
    local cyw, syw, cp, sp = math.cos(p[4]), math.sin(p[4]), math.cos(p[5]), math.sin(p[5])
    local vx = p[6] + zoom * (-syw * cp * turn - cyw * sp * tilt)
    local vy = p[7] + zoom * (cyw * cp * turn - syw * sp * tilt)
    return math.sqrt(vx * vx + vy * vy)
end


local function MarkBehind(cam, x, y, z)
    local cyw, syw, cp, sp = math.cos(cam[4]), math.sin(cam[4]), math.cos(cam[5]), math.sin(cam[5])
    local dx, dy, dz = x - cam[1], y - cam[2], z - cam[3]
    local zc = dx * cyw * cp + dy * syw * cp + dz * sp
    if zc >= 0 then return false end
    local th = math.atan2(dx * syw - dy * cyw, zc)
    return math.abs(th >= 0 and (math.pi - th) or (-math.pi - th)) < MARK_BACK - 0.1
end



local function MarkTurn(cam, r, w, h, F)
    local a, b = (r.x - w / 2) / F, (r.y - h / 2) / F
    local n = math.sqrt(a * a + b * b + 1)
    local cx, cy, cz = a / n, b / n, 1 / n
    local m = r.mark
    local dx, dy, dz = m[2] - cam[1], m[3] - cam[2], m[4] - cam[3]
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len < 1 then return nil end
    dx, dy, dz = dx / len, dy / len, dz / len
    local R = math.sqrt(cy * cy + cz * cz)
    if math.abs(dz) > R then return nil end
    local base, off = math.atan2(cz, cy), math.acos(dz / R)
    local p1, p2 = base + off, base - off
    local function Near(t) return math.abs(math.atan2(math.sin(t - cam[5]), math.cos(t - cam[5]))) end
    local pitch = Near(p1) < Near(p2) and p1 or p2
    pitch = math.atan2(math.sin(pitch), math.cos(pitch))
    if math.abs(pitch) > 1.55 then return nil end
    local ahead = cz * math.cos(pitch) - cy * math.sin(pitch)
    return math.atan2(dy, dx) - math.atan2(-cx, ahead), pitch
end












local MARK_MORE = {
    { 2, -8840.6, 489.7 },
    { 17, -916.3, -3496.9 },
}
local function MarkNodes()
    if mk.nodes then return mk.nodes end
    local nodes = {}
    for _, m in ipairs(MARKS) do nodes[#nodes + 1] = { m[1], m[2], m[3], m[4] } end
    local kept = type(ForeverDungeonJournalDB) == "table" and type(ForeverDungeonJournalDB.markHeights2) == "table" and ForeverDungeonJournalDB.markHeights2 or {}
    for _, m in ipairs(MARK_MORE) do
        local k = kept[m[1]]
        nodes[#nodes + 1] = { m[1], m[2], m[3], (type(k) == "table" and (tonumber(k.n) or 0) >= 3 and tonumber(k.z)) or nil }
    end
    mk.nodes = nodes
    return nodes
end
local function MarkLearn(node, r, cam, w, h, F)
    local cyw, syw, cp, sp = math.cos(cam[4]), math.sin(cam[4]), math.cos(cam[5]), math.sin(cam[5])
    local dx, dy = node[2] - cam[1], node[3] - cam[2]
    local b = (r.y - h / 2) / F

    local K, L = dx * cyw * cp + dy * syw * cp, -dx * cyw * sp - dy * syw * sp
    local den = cp - b * sp
    if math.abs(den) < 0.05 then return end
    local dz = (b * K - L) / den
    local zc = K + dz * sp
    if zc < 100 then return end
    if math.abs(w / 2 + F * (dx * syw - dy * cyw) / zc - r.x) > 0.3 then return end
    local z = cam[3] + dz
    if type(ForeverDungeonJournalDB) ~= "table" then return end
    if type(ForeverDungeonJournalDB.markHeights2) ~= "table" then ForeverDungeonJournalDB.markHeights2 = {} end
    local k = ForeverDungeonJournalDB.markHeights2[node[1]]
    if type(k) ~= "table" or math.abs((tonumber(k.z) or 1e9) - z) > 0.75 then
        ForeverDungeonJournalDB.markHeights2[node[1]] = { z = z, n = 1 }
        return
    end
    k.z = (k.z * k.n + z) / (k.n + 1)
    k.n = math.min(k.n + 1, 50)
    if k.n >= 3 then node[4] = k.z end
end

















local function MarkWake()
    local pause = mk.pause
    mk.pause = nil
    if not pause then return end
    local gap = (pause.seen or pause.from) - pause.from
    if not (gap > 0) then return end
    if mk.fix then mk.fix.at = mk.fix.at + gap end
    if mk.run then mk.run.at = mk.run.at + gap end
    for _, key in ipairs({ "camAt", "stepAt", "stillAt" }) do
        if mk[key] then mk[key] = mk[key] + gap end
    end
    if (pause.crept or 0) > 0.15 then return end
    for _, r in pairs(mk.read) do
        r.at = r.at + gap
        if r.out then r.out = r.out + gap end
    end
    for i, t in pairs(mk.tried or {}) do mk.tried[i] = t + gap end
    for _, e in ipairs(mk.trail or {}) do e[3] = e[3] + gap end
    for _, e in ipairs(mk.feetLog or {}) do e[2] = e[2] + gap end
    if mk.tiltWas then mk.tiltWas[2] = mk.tiltWas[2] + gap end
    for _, key in ipairs({ "swungAt", "tryAt", "searchAt", "backRest", "walkOff", "walkBad" }) do
        if mk[key] then mk[key] = mk[key] + gap end
    end
end



MarkStep = function(now)
    if mk.pause then MarkWake() end


    mk.t0 = type(debugprofilestop) == "function" and debugprofilestop() or nil
    local w, h, F = MarkScreen()
    if not w then return nil end
    local nodes = MarkNodes()
    local edge = 8 * h / 768
    local backK = MarkBackScale(w, h, F, edge)
    local fresh
    if mk.cur then
        local x, y, clamped = MarkRead(h)
        fresh = x and { x = x, y = y, clamped = clamped, at = now, mark = nodes[mk.cur] } or nil

        if fresh and clamped and y <= edge + 0.5 and x > edge + 40 and x < w - edge - 40 then fresh.back = true end


        local prev = mk.read[mk.cur]
        if fresh and prev and not fresh.clamped and not prev.clamped and now - prev.at < 1
            and (math.abs(fresh.x - prev.x) > 0.3 or math.abs(fresh.y - prev.y) > 0.3) then
            mk.swungAt = now
        end
        if fresh and prev and fresh.back and prev.back and now - prev.at < 1 and math.abs(fresh.x - prev.x) > 0.3 then
            mk.swungAt = now
        end
        mk.read[mk.cur] = fresh
    end

    local moving = true
    local speedNow
    if type(GetUnitSpeed) == "function" then
        local ok, speed = pcall(GetUnitSpeed, "player")
        if ok and not MarkSecret(speed) then speedNow = tonumber(speed) or 0 moving = speedNow > 0 end
    end



    if speedNow then
        if mk.walk ~= nil and mk.walk ~= moving then
            mk.walkOff = mk.walkOff or now
            if now - mk.walkOff > 0.5 then mk.walkBad, mk.walk = now, moving end
        else
            mk.walkOff = nil
            if mk.walk == nil then mk.walk = moving end
        end
    elseif mk.walk == false and (mk.walkSeen or 0) >= 2 and now - (mk.walkBad or -1e9) > 60 then
        speedNow, moving = 0, false
    end




    local window = MARK_WINDOW
    if moving then
        local ages = {}
        for i = 1, #nodes do
            local r = mk.read[i]
            if r and nodes[i][4] and not r.clamped and now - r.at <= 0.35 then ages[#ages + 1] = now - r.at end
        end
        table.sort(ages)
        window = ages[5] or 0.35
    end
    local list, listLong = {}, {}
    for i = 1, #nodes do
        local r = mk.read[i]
        if r and nodes[i][4] and not r.clamped and now - r.at <= MARK_WINDOW then
            listLong[#listLong + 1] = r
            if now - r.at <= window then list[#list + 1] = r end
        end
    end
    mk.count = #list
    local dt = math.max(0, math.min(0.25, now - (mk.stepAt or now)))
    mk.stepAt = now
    local limit = moving and MARK_FIT_MOVING or MARK_FIT
    local p, rms



    local zoom = 0
    if type(GetCameraZoom) == "function" then
        local ok, v = pcall(GetCameraZoom)
        if ok and not MarkSecret(v) then zoom = tonumber(v) or 0 end
    end
    if #list >= 3 then
        local from = mk.hold or mk.cam
        if from then
            local guess = { from[1], from[2], from[3], from[4], from[5] }
            if moving and #list >= 5 then guess[6], guess[7] = mk.vx or 0, mk.vy or 0 end
            p, rms = MarkSolve(list, guess, w, h, F, now)




            if mk.still and mk.hold and mk.cam and rms > 0.05 and not (mk.t0 and debugprofilestop() - mk.t0 > 3) then
                local q, e = MarkSolve(list, { mk.cam[1], mk.cam[2], mk.cam[3], mk.cam[4], mk.cam[5] }, w, h, F, now)
                if e < rms then p, rms = q, e end
            end


            if rms > limit and #listLong >= (moving and 8 or 6) and not (mk.t0 and debugprofilestop() - mk.t0 > 4) then
                local q, e = MarkSolve(listLong, { guess[1], guess[2], guess[3], guess[4], guess[5], moving and (mk.vx or 0) or 0, moving and (mk.vy or 0) or 0, 0, 0 }, w, h, F, now)


                if e < rms and e <= MARK_FIT then p, rms = q, e end
            end
        end
        if (not p or rms > limit) and ((mk.searchK or 0) > 0 or (mk.searchAt or 0) + 0.25 <= now) then




            mk.searchAt = now
            local k = mk.searchK or 0
            repeat
                local q, e = MarkSolve(list, { mk.cam and mk.cam[1] or 0, mk.cam and mk.cam[2] or 0, mk.cam and mk.cam[3] or 0, math.floor(k / 2) * math.pi / 4, (k % 2 == 0) and -0.4 or 0 }, w, h, F, now)
                if not rms or e < rms then p, rms = q, e end
                k = k + 1
            until k >= 16 or (mk.t0 and debugprofilestop() - mk.t0 > 5)
            mk.searchK = (k < 16 and rms > limit) and k or 0
        end
    end



    if p and p[6] and not speedNow and MarkPace(p, zoom) > MARK_PACE then p, rms = nil, nil end












    local cnt, usedBack, heldFeet = #list, false, false
    local clock = mk.t0 and debugprofilestop
    if backK and (not p or rms > limit) and mk.searchAt ~= now and now >= (mk.backRest or 0)
        and not (clock and clock() - mk.t0 > 4) then
        local both, backs = {}, 0
        for i = 1, #list do both[i] = list[i] end
        local fresh16 = {}
        for i = 1, #nodes do
            local r = mk.read[i]
            if r and r.back and nodes[i][4] and now - r.at <= window and now - (r.out or -10) > 1 then fresh16[#fresh16 + 1] = r end
        end
        table.sort(fresh16, function(a, b) return a.at > b.at end)
        for i = 1, math.min(16, #fresh16) do both[#both + 1] = fresh16[i] backs = backs + 1 end
        local began = clock and clock()
        local from = mk.hold or mk.cam or { 0, 0, 0, 0, -0.4 }
        local fastest = speedNow and math.max(1.5 * speedNow, 3) or MARK_PACE

        local feetOk = true
        if #list == 0 then
            if mk.feet then both.feet, both.zoom = mk.feet, zoom else feetOk = false backs = 0 end
        end
        local tried = false
        if backs >= 4 and 2 * #list + backs >= (moving and 10 or 7) then
            tried = true
            local guess = { from[1], from[2], from[3], from[4], from[5] }
            if moving then guess[6], guess[7] = mk.vx or 0, mk.vy or 0 end
            local q, e, res = MarkSolve(both, guess, w, h, F, now, 8)


            local tooFast = moving and MarkPace(q, zoom) > fastest
            if e <= limit and not tooFast then
                p, rms, usedBack = q, e, true
                cnt = #list + math.floor(backs / 3)
                heldFeet = both.feet ~= nil
            elseif not tooFast and e <= 20 then

                local worst, miss = nil, 2
                for i = #list + 1, #both do
                    local m = math.abs(res[2 * i - 1])
                    if m > miss then worst, miss = i, m end
                end
                if worst then both[worst].out = now end
            end
        end



        if not usedBack and moving and not tried then
            local long, backsLong = {}, 0
            for i = 1, #listLong do long[i] = listLong[i] end
            for i = 1, #nodes do
                local r = mk.read[i]
                if r and r.back and nodes[i][4] and now - r.at <= MARK_WINDOW and now - (r.out or -10) > 1 and backsLong < 16 then long[#long + 1] = r backsLong = backsLong + 1 end
            end
            if #listLong == 0 then long.feet, long.zoom = mk.feet, zoom end
            if feetOk and (#listLong > 0 or mk.feet) and backsLong >= 6 and 2 * #listLong + backsLong >= 14 then
                local q, e = MarkSolve(long, { from[1], from[2], from[3], from[4], from[5], mk.vx or 0, mk.vy or 0, 0, 0 }, w, h, F, now, 8)
                if e <= MARK_FIT and MarkPace(q, zoom) <= fastest then
                    p, rms, usedBack = q, e, true
                    cnt = #listLong + math.floor(backsLong / 3)
                    heldFeet = long.feet ~= nil
                end
            end
        end
        if began and clock() - began > 6 then mk.backRest = now + 0.1 end
    end
    mk.rms = rms
    local fixed = p ~= nil and rms <= limit






    local hx, hy
    if p then
        local cp = math.cos(p[5])
        hx, hy = p[1] + zoom * math.cos(p[4]) * cp, p[2] + zoom * math.sin(p[4]) * cp
    end
    if fixed then
        local last = mk.fix
        local run = speedNow and math.max(1.5 * speedNow, 3) or 10
        local near = last ~= nil and now - last.at < 5
            and math.sqrt((hx - last.x) ^ 2 + (hy - last.y) ^ 2) <= ((moving or not mk.still) and (4 + run * (now - last.at)) or 3)


        local loose = rms > MARK_FIT and cnt < 6 and not (last and now - last.at < 1.5)
        if loose then near = false end
        if not near then
            if not moving and (mk.still or mk.rest) and now - (mk.swungAt or -10) <= MARK_WINDOW then


                fixed = false
                mk.tryN = nil
            else
                local gap = mk.tryAt and now - mk.tryAt or 1e9
                local agree = mk.tryX ~= nil and gap <= ((speedNow and cnt >= 6) and 0.5 or 0.1)
                    and math.sqrt((hx - mk.tryX) ^ 2 + (hy - mk.tryY) ^ 2) <= 2 + (speedNow or 0) * gap
                mk.tryN = agree and (mk.tryN or 0) + 1 or 1
                mk.tryX, mk.tryY, mk.tryAt, mk.tryMany = hx, hy, now, cnt >= 6
                if mk.tryN < ((cnt >= 6 or (loose and last and now - last.at < 5 and math.sqrt((hx - last.x) ^ 2 + (hy - last.y) ^ 2) <= 4 + run * (now - last.at))) and 3 or 6) then
                    fixed = false



                    mk.hold = { p[1], p[2], p[3], p[4], p[5] }
                end
            end
        end
    elseif not speedNow or not mk.tryMany then
        mk.tryN = nil
    end






    if moving then mk.still, mk.rest = nil, nil end
    local turned
    if fixed then
        mk.fix = { x = hx, y = hy, at = now }
        mk.tryN, mk.tryX, mk.hold = nil, nil, nil
        mk.cam = { p[1], p[2], p[3], p[4], p[5] }
        mk.camAt = now
        mk.vx, mk.vy = p[6], p[7]
        if not moving then mk.stillAt = mk.still and mk.stillAt or now mk.still = true end
        mk.rest = nil
        if rms <= 0.05 then turned = true end


        if not usedBack and not moving and rms <= 0.05 and #list >= 4 and now - (mk.swungAt or -10) > MARK_WINDOW
            and fresh and fresh.back and fresh.mark[4] then
            MarkBackLearn(fresh, mk.cam, w, edge)
        end
    elseif fresh and not fresh.clamped and fresh.mark[4] then


        if not mk.cam then mk.cam = { 0, 0, 0, 0, -0.4 } end
        local yaw, pitch = MarkTurn(mk.cam, fresh, w, h, F)
        if yaw then
            mk.cam[4], mk.cam[5] = yaw, pitch
            mk.camAt = now
            if (mk.still or mk.rest) and mk.out then


                for _ = 1, 2 do
                    local c = math.cos(mk.cam[5])
                    mk.cam[1] = mk.out[1] - zoom * math.cos(mk.cam[4]) * c
                    mk.cam[2] = mk.out[2] - zoom * math.sin(mk.cam[4]) * c
                    mk.cam[3] = mk.out[3] + 2 - zoom * math.sin(mk.cam[5])
                    local y2, p2 = MarkTurn(mk.cam, fresh, w, h, F)
                    if not y2 then break end
                    mk.cam[4], mk.cam[5] = y2, p2
                end
            end
            if mk.still then turned = true end
        end
    end
    local anchored = not fixed and (mk.still == true or mk.rest == true) and mk.cam ~= nil and mk.out ~= nil



    if not moving and fixed and turned and not usedBack and #list >= 4 and now - (mk.swungAt or -10) > MARK_WINDOW
        and fresh and not fresh.clamped and not fresh.mark[4] then
        MarkLearn(fresh.mark, fresh, mk.cam, w, h, F)
    end



    mk.turn = mk.turn + 1
    mk.tried = mk.tried or {}





    local camFresh = mk.cam ~= nil and (not backK or (mk.camAt ~= nil and now - mk.camAt <= 0.5))
    local on, off, new, back, onAt, offAt, newAt, backAt
    local onCount = 0
    for i = 1, #nodes do
        local n = nodes[i]
        local at = mk.tried[i] or 0
        local seen, behind
        if camFresh then
            local sx, sy = MarkSee(mk.cam, n[2], n[3], n[4] or 100, w, h, F)
            seen = sx ~= nil and sx > 30 and sx < w - 30 and sy > 30 and sy < h - 30
            if backK and not seen and n[4] then behind = MarkBehind(mk.cam, n[2], n[3], n[4]) end
        else
            local r = mk.read[i]
            seen = r ~= nil and not r.clamped and now - r.at < 3
            behind = backK and r ~= nil and r.back == true and now - r.at < 3
        end
        if not n[4] then
            if seen and (not newAt or at < newAt) then new, newAt = i, at end
        elseif seen then
            onCount = onCount + 1
            if not onAt or at < onAt then on, onAt = i, at end
        else
            if behind and (not backAt or at < backAt) then back, backAt = i, at end
            if not offAt or at < offAt then off, offAt = i, at end
        end
    end
    local nextOne
    if new and (fixed or anchored) and not moving and mk.turn % 4 == 2 then
        nextOne = new
    elseif back and onCount <= 2 and mk.turn % 8 ~= 0 and not (on and mk.turn % 4 == 2) then
        nextOne = back
    elseif back and onCount <= 4 and mk.turn % 2 == 1 then
        nextOne = back
    elseif on and (mk.turn % 4 ~= 0 or not off) then
        nextOne = on
    else
        nextOne = off or on
    end
    mk.cur = nextOne
    if nextOne then
        mk.tried[nextOne] = now
        pcall(C_SuperTrack.SetSuperTrackedMapPin, PinType(), nodes[nextOne][1])
    end
    if anchored then return mk.out[1], mk.out[2], mk.out[3], #list end









    if not fixed then
        local run = mk.run
        if not (run and mk.out and now - run.at <= 1.5) then return nil end



        if speedNow == 0 then mk.rest = true end
        local speed = speedNow or run.speed
        if not speedNow and run.speed > 10 then speed = 0 end
        if speed > 0 and run.speed > 0.5 then
            local heading = run.heading + (mk.cam[4] - run.yaw)
            local sx, sy = speed * dt * math.cos(heading), speed * dt * math.sin(heading)
            mk.out[1], mk.out[2] = mk.out[1] + sx, mk.out[2] + sy
            mk.cam[1], mk.cam[2] = mk.cam[1] + sx, mk.cam[2] + sy
        end
        return mk.out[1], mk.out[2], mk.out[3], #list
    end
    local cp = math.cos(p[5])

    mk.out = { p[1] + zoom * math.cos(p[4]) * cp, p[2] + zoom * math.sin(p[4]) * cp, p[3] + zoom * math.sin(p[5]) - 2 }







    local tilt = mk.tiltWas
    local steady = tilt ~= nil and now - tilt[2] < 0.5 and math.abs(p[5] - tilt[1]) <= 0.005
    mk.tiltWas = { p[5], now }
    if not heldFeet and steady then
        local log = mk.feetLog or {}
        mk.feetLog = log
        if #log == 0 or now - log[#log][2] >= 0.04 or (log[#log][3] and not usedBack) then
            log[#log + 1] = { mk.out[3], now, usedBack }
        end
        while log[1] and now - log[1][2] > 1 do table.remove(log, 1) end
        local good, all = {}, {}
        for i = #log, 1, -1 do
            all[#all + 1] = log[i][1]
            if not log[i][3] and #good < 5 then good[#good + 1] = log[i][1] end
        end
        local from = (#good > 0 and good) or (#all >= 5 and all) or nil
        if from then
            table.sort(from)
            mk.feet = from[math.floor((#from + 1) / 2)]
        end
    end

    local trail = mk.trail or {}
    mk.trail = trail
    trail[#trail + 1] = { mk.out[1], mk.out[2], now }
    while trail[2] and (now - trail[2][3] >= 0.3 or now - trail[1][3] > 1) do table.remove(trail, 1) end
    local first = trail[1]
    if now - first[3] >= 0.25 then
        local vx, vy = (mk.out[1] - first[1]) / (now - first[3]), (mk.out[2] - first[2]) / (now - first[3])
        mk.run = { heading = math.atan2(vy, vx), speed = math.sqrt(vx * vx + vy * vy), yaw = p[4], at = now }
    elseif mk.run then
        mk.run.at = now
        mk.run.yaw = mk.run.yaw
    end
    return mk.out[1], mk.out[2], mk.out[3], #list
end


MarkReset = function()
    mk.read, mk.cur, mk.tried, mk.tryN, mk.tryX, mk.hold = {}, nil, nil, nil, nil, nil
    mk.still, mk.pend, mk.ori, mk.run, mk.trail, mk.stepAt = nil, nil, nil, nil, nil, nil
    mk.rest, mk.tryAt, mk.tryMany, mk.swungAt = nil, nil, nil, nil
    mk.feet, mk.feetLog, mk.tiltWas, mk.camAt, mk.backSearchAt = nil, nil, nil, nil, nil
    mk.pause, mk.stillAt = nil, nil
end


MarkIdle = function(now, placed)
    local standing
    if type(GetUnitSpeed) == "function" then
        local ok, s = pcall(GetUnitSpeed, "player")
        if ok and not MarkSecret(s) then standing = (tonumber(s) or 0) == 0 end
    end
    if standing == nil then
        standing = mk.walk == false and (mk.walkSeen or 0) >= 2 and now - (mk.walkBad or -1e9) > 60
    end
    local x, y, clamped
    if placed and standing and mk.cur then
        local _, h = MarkScreen()
        if h then x, y, clamped = MarkRead(h) end
        if clamped then x = nil end
    end
    local pause = mk.pause
    if pause then
        local off = x and pause.cur == mk.cur and math.max(math.abs(x - pause.x), math.abs(y - pause.y))
        if off and off <= 0.3 then
            pause.seen = now


            pause.ex = pause.ex + (x - pause.x - pause.ex) * 0.1
            pause.ey = pause.ey + (y - pause.y - pause.ey) * 0.1
            pause.crept = math.max(pause.crept, math.abs(pause.ex), math.abs(pause.ey))
            return true
        end
        MarkWake()
        return false
    end
    if not x then return false end





    local r, fix = mk.read[mk.cur], mk.fix
    if not (r and fix and mk.still and mk.stillAt and now - mk.stillAt >= 3 and mk.feet
        and mk.stepAt and fix.at == mk.stepAt and (mk.rms or 1) <= MARK_FIT
        and not mk.tryN and not mk.hold and now - (mk.swungAt or -10) > MARK_WINDOW
        and not r.clamped and now - r.at < 1
        and math.abs(r.x - x) <= 0.3 and math.abs(r.y - y) <= 0.3) then
        return false
    end
    mk.pause = { cur = mk.cur, x = x, y = y, from = mk.stepAt, seen = now, crept = 0, ex = 0, ey = 0 }
    return true
end
MarkInfo = function()
    local known = 0
    for _, n in ipairs(MarkNodes()) do if n[4] then known = known + 1 end end
    return string.format("markers on screen %s, fit %s px, standing on the last fit %s%s, flight masters with a height %d of %d", tostring(mk.count), mk.rms and string.format("%.3f", mk.rms) or "-", tostring(mk.still == true), mk.pause and " (resting: you stand still)" or "", known, #MarkNodes())
end
FDJ.DungeonPosMarkInfo = MarkInfo
end



local corners = {}
local function Corners(uiMapID)
    if corners[uiMapID] ~= nil then return corners[uiMapID] or nil end
    local out = false
    if C_Map and type(C_Map.GetWorldPosFromMapPos) == "function" and type(CreateVector2D) == "function" then
        local function At(u, v)
            local ok, _, pos = pcall(C_Map.GetWorldPosFromMapPos, uiMapID, CreateVector2D(u, v))
            if not ok or type(pos) ~= "table" then return nil end
            local x, y = pos.x, pos.y
            if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
            return tonumber(x), tonumber(y)
        end
        local x0, y0 = At(0, 0)
        local x1, y1 = At(1, 0)
        local x2, y2 = At(0, 1)
        if x0 and x1 and x2 then
            local ax, ay, bx, by = x1 - x0, y1 - y0, x2 - x0, y2 - y0
            local det = ax * by - ay * bx
            if math.abs(det) > 1e-6 then out = { x0, y0, ax, ay, bx, by, det } end
        end
    end
    corners[uiMapID] = out
    return out or nil
end









local MEASURED = {
    [213] = { 0.616315, -0.001246546, 0.078312, -0.002005860 },




    ["Hall of Thanes|1"] = { 0.512185, -0.001194136, 0.774060, -0.001747679 },












    ["Hyjal Summit|1"] = { 2.838086, -0.000502072, -3.294092, -0.000752741 },







    ["Hyjal Summit|2"] = { 2.802073, -0.000541269, -3.779399, -0.000849107 },







    ["Onyxia's Lair|1"] = { 0.205209, -0.002182995, 0.304586, -0.002834715 },











    ["City of Dalaran|1"] = { 1.284702, -0.000801526, -0.149176, -0.001203416, -0.002121127, 0.003184757 },








    ["City of Dalaran|2"] = { 0.717061, -0.000949088, 1.077767, -0.001424983, 0.000390159, -0.000585807 },











    ["Krol'dok Stronghold|1"] = { -1.847957, -0.000553031, -5.491856, -0.000829134 },
    ["Ruins of Lordaeron|1"] = { 0.762644, -0.000984826, 2.926303, -0.001509147 },





    ["Zul'Farrak|1"] = { 1.154404, -0.000710574, 2.160130, -0.001049833 },












    [235] = { 0.700051, -0.000789798, 1.233409, -0.001184532 },








    [236] = { 1.177554, -0.001751715, 0.564715, -0.002627554 },





    [238] = { 1.443031, -0.001346712, 0.499875, -0.002020137 },
    [237] = { 1.541263, -0.002175831, 0.563394, -0.003263879 },
    [239] = { -0.127848, -0.001258969, 0.478035, -0.001888473 },
    [240] = { 0.121488, -0.000988726, 0.685147, -0.001483170 },







    [280] = { 0.151214, -0.001018918, 1.834653, -0.001528446 },
    [281] = { 0.291050, -0.000608476, 0.810508, -0.000912775 },



















    [226] = { 0.636090, -0.001351477, -0.386906, -0.002027063 },
    [227] = { 0.925068, -0.001393683, -0.472835, -0.002090430 },













    [228] = { 0.872702, -0.001212097, -0.738601, -0.001818013 },








    [229] = { 1.106294, -0.001185629, -0.667236, -0.001778349 },






    [318] = { -3.082887, -0.001031211, 6.441311, -0.001546849 },






    [225] = { 0.498921, -0.002701747, 0.883551, -0.004052627 },












    [291] = { -0.416956, -0.001792928, 0.088020, -0.002689476 },
    [292] = { -1.081451, -0.002056849, 0.196206, -0.003085225 },







    [230] = { 0.724228, -0.001122364, 0.333675, -0.001683409 },





    [231] = { 1.153711, -0.002222040, 0.835233, -0.003333080 },































    ["Upper Blackrock Spire|1"] = { parts = {
        { zMax = 85, m = { -0.238180, -0.001330239, 1.153711, -0.002366904 } },
        { zMax = 98, stay = 1.5, m = { -0.257256, -0.001493654, 0.575944, -0.001979433 } },
        { m = { 0.057042, -0.001326833, 0.746561, -0.002002499 } },
    } },














    [221] = { 0.570169, -0.001159807, -0.172379, -0.001739743 },
    [222] = { 0.348806, -0.001113531, -0.554957, -0.001670213 },




    [223] = { 0.034360, -0.003340449, -3.382443, -0.005010570 },






    [279] = { 0.595732, -0.001059320, 0.340089, -0.001589070 },









































    ["Shaper's Terrace|1"] = { -0.525626, -0.000783507, -5.810949, -0.001097499 },
    ["Excavation Site: Wetlands|1"] = { -1.663491, -0.001058842, -5.414404, -0.001523783 },






    [301] = { 2.837657, -0.001382538, 4.862548, -0.002073891 },











    [300] = { 1.819179, -0.001423282, 5.727437, -0.002134878 },








    [317] = { -4.105180, -0.001411056, 8.065143, -0.002116511 },








    [302] = { 2.517811, -0.001602642, 4.886605, -0.002403921 },









    [303] = { -0.504720, -0.003118601, 1.434904, -0.004677975 },







    ["The Drowned City|1"] = { 2.095837, -0.000568143, -10.813318, -0.000852161 },








    ["The Drowned City|2"] = { 27.699431, -0.001384057, -20.647235, -0.002075091, 0.001737389, -0.002604738 },















    [304] = { 0.094549, -0.001602860, 4.837451, -0.002404235 },













    [305] = { 2.472351, -0.001416283, 2.725900, -0.002124364 },















    ["Blackmaw Hold|1"] = { 5.102397, -0.001290529, 8.707928, -0.002219383, -0.000025358, -0.000142985 },







    ["Blackmaw Hold|2"] = { 6.317304, -0.001655375, 9.544242, -0.002483066 },












    ["Blackmaw Hold|6"] = { 6.080243, -0.000000400, -6.661119, -0.000000613, -0.001590076, 0.002383971 },










    ["Blackmaw Hold|5"] = { 5.221696, 0.000049492, -5.683375, 0.000074178, -0.001341881, 0.002011815 },














    ["Blackmaw Hold|4"] = { 5.627777, 0.000139123, -1.631508, -0.001189193, -0.001666558, 0.002025698 },






    ["Blackmaw Hold|7"] = { -8.911145, 0.002452890, -9.390216, 0.003677561, 0.000629343, -0.000943593 },














    [310] = { 6.642267, -0.002807846, -0.030385, -0.004022859, 0.000100179, -0.000131858 },











    [316] = { 8.282116, -0.003597527, -0.180090, -0.005606078, 0.000051690, -0.000174539 },






    [313] = { 14.686400, -0.006507356, -0.899159, -0.009761038 },






    [315] = { 11.565853, -0.005075630, -0.389878, -0.007613424 },











    [306] = { 0.821628, -0.003699189, 1.472280, -0.004628847 },




    [307] = { 0.705108, -0.002248385, 1.135527, -0.003372553 },













    [309] = { 0.672629, -0.001867887, 0.832366, -0.003004944 },











    ["Alcaz Prison|1"] = { -26.853731, -0.000035284, -13.549990, -0.000052871, -0.003103648, 0.004653216 },
    ["Alcaz Prison|2"] = { -26.841864, -0.000035284, -13.551649, -0.000052871, -0.003103648, 0.004653216 },








    ["Sunken Temple|1"] = { 0.639636, -0.001442548, -0.554423, -0.002163850 },








    [242] = { 0.369557, -0.000698690, 1.256980, -0.001047840 },








    [243] = { 0.381842, -0.000658725, 1.482239, -0.000988170 },
}



local BY_HEIGHT = {
    ["Dire Maul: East"] = { { floor = 1, zMin = -25 }, { floor = 2 } },
}











local PART_AREA = {
    ["Upper Blackrock Spire|1"] = {
        { x = { 93, 245 }, y = { -366, -249 } },
        { x = { 31, 234 }, y = { -359, -178 } },
    },
}
local STAY, CONFIRM = 4, 3
local shownPart, nextPart = {}, {}


local function ByHeight(key, list, x, y, z, areas, extra)
    extra = extra or 0
    local function Fits(i, give)
        local a = areas and areas[i]


        local ag = (list[i].areaStay or 0) * ((give > 0 and 1) or (give < 0 and -1) or 0)
        if a and (not x or x < a.x[1] - ag or x > a.x[2] + ag or y < a.y[1] - ag or y > a.y[2] + ag) then return false end


        if a and a.past and (x - a.past[1]) * a.past[3] + (y - a.past[2]) * a.past[4] < -ag then return false end

        if list[i].sub and (type(GetSubZoneText) ~= "function" or GetSubZoneText() ~= list[i].sub) then return false end
        local top = list[i].zMax or (list[i - 1] and list[i - 1].zMin)
        local bottom = list[i].zMin or (list[i - 1] and list[i - 1].zMax)
        if (top or bottom) and not z then return false end
        if top and z >= top + give then return false end
        if bottom and z < bottom - give then return false end
        return true
    end
    local now = shownPart[key]

    if now and list[now] and Fits(now, (list[now].stay or STAY) + extra) then






        local over
        for i = 1, now - 1 do
            if Fits(i, -((list[i].stay or STAY) + extra)) then over = i break end
        end
        if not over then
            nextPart[key] = nil
            return list[now]
        end
    end
    local want
    for i = 1, #list do
        if Fits(i, 0) then want = i break end
    end
    want = want or #list
    if now and list[now] and want ~= now then
        local ask = nextPart[key]
        if ask and ask.i == want then ask.n = ask.n + 1 else ask = { i = want, n = 1 } nextPart[key] = ask end
        if ask.n < (list[want].confirm or CONFIRM) then return list[now] end
    end
    nextPart[key] = nil
    shownPart[key] = want
    return list[want]
end













local LEVEL_BY_PLACE = {
    ["The Deadmines"] = { list = { { floor = 1, zMin = 35 }, { floor = 2 } }, areas = { { x = { -400, 100 }, y = { -640, -200 } } } },





    ["Uldaman"] = { list = { { floor = 2, zMax = -40 }, { floor = 1 } }, areas = { { x = { 40, 160 }, y = { 190, 315 } } } },





















    ["Blackfathom Deeps"] = {
        list = { { floor = 3 }, { floor = 3 }, { floor = 3, zMax = -50 }, { floor = 2, zMin = -1000, zMax = 1000 }, { floor = 2, zMin = -1000, zMax = 1000 }, { floor = 1 } },
        areas = { { x = { -766, -602 }, y = { -360, -131 } }, { x = { -801, -766 }, y = { -182, -130 } }, { x = { -880, -690 }, y = { -220, -90 } }, { x = { -720, -440 }, y = { -120, 0 } }, { x = { -900, -660 }, y = { -560, 80 } } },
    },












    ["Dire Maul: West"] = {
        list = { { floor = 3, zMin = -1000, zMax = -36 }, { floor = 3, zMin = -1000, zMax = -14 }, { floor = 3, zMin = -1000, zMax = 1000 }, { zMin = -1000, zMax = 1000 } },
        areas = { { x = { -2000, 2000 }, y = { -2000, 3000 } }, { x = { -2000, 2000 }, y = { 509, 3000 } }, { x = { -2000, 2000 }, y = { 615, 3000 } } },
    },




































    ["Gnomeregan"] = {
        list = { { floor = 4, zMin = -1000, zMax = -268, stay = 3 }, { floor = 4, zMin = -1000, zMax = -268, stay = 3 }, { floor = 4, zMin = -1000, zMax = -290, stay = 3 }, { floor = 3, zMin = -1000, zMax = -248, stay = 3 }, { floor = 2, zMin = -1000, zMax = 1000 }, { floor = 1, zMin = -1000, zMax = 1000 }, { floor = 2, zMin = -1000, zMax = -198, stay = 2 }, { floor = 2, zMin = -1000, zMax = -203 }, { floor = 1, zMin = -1000, zMax = 1000 } },
        areas = { { x = { -2000, -650 }, y = { 480, 2000 } }, { x = { -2000, 2000 }, y = { 580, 2000 } }, { x = { -2000, -740 }, y = { 260, 480 } }, { x = { -2000, 2000 }, y = { -2000, 2000 } }, { x = { -2000, 2000 }, y = { 260, 2000 } }, { x = { -2000, 2000 }, y = { -2000, -60 } }, { x = { -600, -490 }, y = { 80, 180 } }, { x = { -2000, 2000 }, y = { -2000, 2000 } } },
    },


















    ["City of Dalaran"] = {
        list = { { floor = 1, zMin = 70, zMax = 103, stay = 1, areaStay = 2, confirm = 1 }, { floor = 2, zMin = 80, zMax = 1000, stay = 1, areaStay = 2, confirm = 1 },
            { floor = 2, zMin = 80, zMax = 1000, stay = 2 }, { floor = 1, zMin = -1000, zMax = 1000 } },
        areas = { { x = { 110, 156.7 }, y = { 255, 305 } }, { x = { 156.7, 200 }, y = { 255, 305 } } },
    },


















    ["The Drowned City"] = {
        current = true,
        list = { { floor = 2, zMin = -1000, zMax = -45, stay = 1, areaStay = 1, confirm = 1 }, { floor = 1, zMin = -1000, zMax = 1000, stay = 1, areaStay = 1, confirm = 1 },
            { floor = 2, zMin = -1000, zMax = -45, stay = 1, areaStay = 1, confirm = 1 }, { floor = 1, zMin = -1000, zMax = 1000, stay = 1, areaStay = 1, confirm = 1 },
            { floor = 2, zMin = -1000, zMax = -40, stay = 3 }, { floor = 1, zMin = -1000, zMax = 1000 } },
        areas = {

            { x = { -13425, -13370 }, y = { 2670, 2730 }, past = { -13401.7, 2698.9, -0.63, -0.78 } },
            { x = { -13425, -13370 }, y = { 2670, 2730 }, past = { -13401.7, 2698.9, 0.63, 0.78 } },

            { x = { -13740, -13640 }, y = { 2630, 2700 }, past = { -13660.8, 2659.0, 0.925, -0.379 } },
            { x = { -13740, -13640 }, y = { 2630, 2700 }, past = { -13660.8, 2659.0, -0.925, 0.379 } },

            { x = { -13695, -13405 }, y = { 2565, 2720 } },
        },
    },
    ["Maraudon"] = {
        list = { { floor = 2, zMin = -1000, zMax = 1000 }, { floor = 2, zMin = -1000, zMax = 1000 }, { floor = 2, zMin = -1000, zMax = -72 }, { floor = 1, zMin = -1000, zMax = 1000 } },
        areas = { { x = { -2000, 546 }, y = { -2000, 2000 } }, { x = { 546, 900 }, y = { 30, 2000 } }, { x = { 546, 900 }, y = { -70, 30 } } },
    },










































    ["Scholomance"] = {
        byName = true,
        list = {
            { floor = 2, sub = "The Coven", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 2, sub = "Hall of the Damned", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 2, sub = "Hall of Secrets", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 4, sub = "The Shadow Vault", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 4, sub = "Barov Family Vault", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 4, sub = "Vault of the Ravenian", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 4, sub = "The Laboratory", zMin = -1000, zMax = 1000, confirm = 1 },
            { floor = 4, zMin = -1000, zMax = 1000, confirm = 1 }, { floor = 4, zMin = -1000, zMax = 98.6 }, { floor = 2, zMin = 89.5, zMax = 112.5, stay = 1.5 }, { floor = 1, zMin = 112.5, zMax = 160, stay = 1.5 }, { floor = 2, zMin = 98.6, zMax = 112.5, stay = 1.5 }, { floor = 3, zMin = 92, zMax = 98.6, stay = 1.5 }, { zMin = -1000, zMax = 1000 },
        },
        areas = { false, false, false, false, false, false, false, { x = { 71.4, 79.4 }, y = { 132.1, 140.1 } }, { x = { 50, 82 }, y = { 128, 152 } }, { x = { 72, 288 }, y = { -107, 55 } } },
    },






    ["Alcaz Prison"] = { list = { { floor = 2, sub = "Maximum Security", confirm = 1 }, { floor = 1, confirm = 1 } } },







    ["Blackrock Depths"] = { list = {
        { floor = 1, sub = "Detention Block", confirm = 1 },
        { floor = 2, sub = "Ring of the Law", confirm = 1 },
        { floor = 2, sub = "East Garrison", confirm = 1 },
        { floor = 2, sub = "Hall of Crafting", confirm = 1 },
        {},
    } },



































































    ["Shadowfang Keep"] = {
        current = true,
        list = { { floor = 2, zMin = 88, zMax = 125, stay = 2, areaStay = 1, confirm = 1 }, { floor = 1, zMin = -1000, zMax = 125, stay = 1, areaStay = 1, confirm = 1 },
            { floor = 2, zMin = 88, zMax = 125, stay = 2, areaStay = 1 }, { floor = 2, zMin = 88, zMax = 125, stay = 2, areaStay = 1 },
            { floor = 2, zMin = 86, zMax = 125, stay = 2, areaStay = 1 },
            { floor = 4, zMin = 145, zMax = 180, stay = 2, areaStay = 12, confirm = 1 }, { floor = 3, zMin = 125, zMax = 160, stay = 2, confirm = 1 },
            { floor = 1, zMin = -1000, zMax = 125, stay = 1, areaStay = 1, confirm = 1 },
            { floor = 3, zMin = 125, zMax = 149, stay = 2 }, { floor = 4, zMin = 149, zMax = 180, stay = 2, confirm = 1 },
            { floor = 2, zMin = 92, zMax = 125, stay = 1 }, { floor = 1, zMin = -1000, zMax = 92, stay = 1 }, { zMin = -1000, zMax = 1000 } },
        areas = {
            { x = { -256, -232 }, y = { 2218, 2242 }, past = { -243.3, 2229.95, 0.837, -0.547 } },
            { x = { -256, -232 }, y = { 2218, 2242 }, past = { -243.3, 2229.95, -0.837, 0.547 } },
            { x = { -258, -228 }, y = { 2160, 2224 }, past = { -226.48, 2227.44, -0.960, 0.280 } },
            { x = { -270, -248.5 }, y = { 2135, 2166 } },
            { x = { -184.5, -100 }, y = { 2140, 2205 } },
            { x = { -180, -60 }, y = { 2140, 2190 }, past = { -165.8, 2180.5, 0.413, -0.910 } },
            { x = { -185, -125 }, y = { 2172, 2215 }, past = { -165.8, 2180.5, -0.413, 0.910 } },
            { x = { -277, -216 }, y = { 2226, 2276 }, past = { -220.5, 2250.4, -0.310, 0.951 } },
        },
    },





    ["Blackmaw Hold"] = { list = { { floor = 7, zMin = -1000, zMax = 40 }, { zMin = -1000, zMax = 1000 } } },






    ["Hyjal Summit"] = { list = { { floor = 2, zMin = -1000, zMax = 750 }, { floor = 1, zMin = 900, zMax = 1500 }, { zMin = -1000, zMax = 5000 } } },
}
local levelNow = {}









local NEAR = {




    ["Hall of Thanes|1"] = {
        { x = -12.3, y = 43.0, du = -0.000537244, dv = -0.012500, full = 0, r = 60 },
    },


    ["Hyjal Summit|1"] = {
        { x = -5051.7, y = 4855.3, du = 0.010927, dv = -0.004930, full = 0, r = 271 },
        { x = -5049.7, y = 4584.7, du = -0.035534, dv = -0.005925, full = 0, r = 86 },
        { x = -5061.8, y = 4499.1, du = 0.025989, dv = -0.013733, full = 0, r = 86 },
        { x = -4997.0, y = 4354.3, du = -0.009812, dv = 0.031345, full = 0, r = 136 },
        { x = -5052.4, y = 4229.7, du = 0.008430, dv = -0.006757, full = 0, r = 136 },
    },


    ["Onyxia's Lair|1"] = {
        { x = 39.9, y = -60.7, du = 0.001369, dv = 0.011682, full = 0, r = 52 },
        { x = -6.5, y = -83.6, du = -0.001607, dv = -0.016412, full = 0, r = 52 },
        { x = -121.1, y = -215.6, du = 0.000237, dv = 0.004730, full = 0, r = 175 },
    },


    [243] = {
        { x = 595.6, y = -188.9, du = -0.002614036, dv = 0.002059019, full = 0, r = 68 },
        { x = 583.8, y = -121.1, du = -0.004854065, dv = -0.005500083, full = 0, r = 43 },
        { x = 627.2, y = -119.2, du = 0.001998021, dv = 0.001381016, full = 0, r = 43 },
        { x = 896.8, y = -354.1, du = 0.005469052, dv = 0.002060056, full = 0, r = 343 },
    },


    [242] = {
        { x = 396.9, y = -123.5, du = 0.004293053, dv = -0.002746011, full = 0, r = 88 },
    },


    ["The Drowned City|2"] = {
        { x = -13401.7, y = 2698.9, du = 0.003067012, dv = -0.001285028, full = 0, r = 129 },
        { x = -13660.8, y = 2659.0, du = 0.006801082, dv = 0.004431065, full = 0, r = 64 },
        { x = -13601.8, y = 2634.8, du = -0.006700077, dv = -0.005674066, full = 0, r = 64 },
    },


    [304] = {
        { x = 1713.7, y = -363.1, du = -0.001389005, dv = 0.010642, full = 0, r = 114 },
        { x = 1815.4, y = -428.5, du = 0.000488045, dv = 0.005169094, full = 0, r = 35 },
        { x = 1850.7, y = -427.4, du = 0.001151041, dv = -0.004463002, full = 0, r = 8 },
        { x = 1856.9, y = -421.9, du = -0.000134057, dv = 0.004644053, full = 0, r = 8 },
        { x = 1925.6, y = -394.1, du = -0.001576055, dv = -0.007188029, full = 0, r = 74 },
    },


    ["The Drowned City|1"] = {
        { x = -13319.4, y = 2765.7, du = -0.002912029, dv = -0.004190029, full = 0, r = 98 },
        { x = -13323.7, y = 2864.1, du = 0.004888074, dv = -0.001354001, full = 0, r = 48 },
        { x = -13323.8, y = 2912.1, du = -0.002144049, dv = -0.005640088, full = 0, r = 48 },
    },


    [303] = {
        { x = 200.9, y = -232.9, du = 0.000847028, dv = -0.002100000, full = 0, r = 59 },
        { x = 174.4, y = -295.9, du = 0.000774089, dv = 0.000735065, full = 0, r = 50 },
        { x = 220.9, y = -315.2, du = -0.002115078, dv = 0.000358049, full = 0, r = 45 },
        { x = 265.3, y = -306.7, du = 0.001993016, dv = 0.003158010, full = 0, r = 45 },
    },


    [302] = {
        { x = 1758.8, y = 1103.1, du = -0.001400064, dv = -0.005374083, full = 0, r = 29 },
        { x = 1797.2, y = 1173.3, du = -0.001096028, dv = -0.005063000, full = 0, r = 56 },
    },


    [300] = {
        { x = 2549.8, y = 1007.5, du = -0.001422943, dv = 0.001276524, full = 0, r = 66 },
        { x = 2580.4, y = 949.5, du = 0.003927942, dv = -0.008199077, full = 0, r = 66 },
        { x = 2593.0, y = 767.9, du = 0.001760898, dv = 0.006502669, full = 0, r = 42 },
        { x = 2609.8, y = 729.9, du = -0.002727032, dv = 0.003666613, full = 0, r = 42 },
        { x = 2447.5, y = 1000.1, du = -0.004354773, dv = -0.006523118, full = 0, r = 103 },
    },


    [305] = {
        { x = 858.9, y = 1321.9, du = 0.001074840, dv = 0.001161648, full = 0, r = 81 },
        { x = 881.0, y = 1399.4, du = 0.000530333, dv = -0.003292287, full = 0, r = 81 },
        { x = 967.5, y = 1379.5, du = -0.001352101, dv = 0.003060227, full = 0, r = 89 },
        { x = 1070.7, y = 1399.0, du = -0.000036285, dv = -0.000812021, full = 0, r = 105 },
    },


    ["City of Dalaran|2"] = {
        { x = 162.9, y = 276.5, du = -0.002536095, dv = -0.009122093, full = 0, r = 85 },
        { x = 324.8, y = 300.1, du = 0.002398007, dv = 0.006602029, full = 0, r = 84 },
    },


    ["Krol'dok Stronghold|1"] = {
        { x = -7537.9, y = -3832.0, du = -0.011825, dv = 0.010991, full = 0, r = 102 },
        { x = -7369.3, y = -3942.0, du = 0.003197011, dv = -0.006312081, full = 0, r = 184 },
        { x = -7478.5, y = -4089.9, du = 0.000204068, dv = 0.002146033, full = 0, r = 26 },
        { x = -7503.8, y = -4084.3, du = -0.000399009, dv = -0.000732035, full = 0, r = 26 },
        { x = -7548.1, y = -4199.3, du = 0.003002052, dv = -0.005163066, full = 0, r = 123 },
        { x = -7359.1, y = -4373.1, du = 0.000085086, dv = -0.005854086, full = 0, r = 165 },
        { x = -7260.6, y = -4505.4, du = 0.008418079, dv = -0.012129, full = 0, r = 165 },
        { x = -7047.2, y = -4369.9, du = -0.001746020, dv = -0.002344037, full = 0, r = 253 },
        { x = -6843.2, y = -4579.8, du = -0.000427067, dv = 0.022202, full = 0, r = 293 },
        { x = -7502.5, y = -3736.7, du = -0.000564083, dv = -0.002754049, full = 0, r = 102 },
    },


    ["City of Dalaran|1"] = {
        { x = 338.1, y = 419.7, du = -0.022006, dv = 0.027297, full = 0, r = 147 },
        { x = 243.5, y = 306.9, du = 0.024103, dv = -0.025617, full = 0, r = 97 },
        { x = 224.7, y = 175.8, du = 0.013479, dv = 0.037130, full = 0, r = 128 },
        { x = 133.8, y = 288.1, du = -0.014890, dv = -0.025514, full = 0, r = 19 },
        { x = 150.5, y = 279.9, du = -0.000792037, dv = -0.013388, full = 0, r = 19 },
    },




















    [226] = {
        { x = -497.8, y = 180.8, z = -193.8, dz = 15, du = -0.009455031, dv = 0.027060, full = 0, r = 56 },
        { x = -526.5, y = 204.6, z = -193.8, dz = 15, du = 0.001734021, dv = -0.037140, full = 0, r = 56 },
        { x = -487.3, y = 226.2, z = -172.9, dz = 15, du = 0.013233, dv = 0.019077, full = 0, r = 33 },
        { x = -508.0, y = 232.5, z = -175.6, dz = 15, du = 0.021151, dv = -0.008446007, full = 0, r = 33 },
        { x = -495.7, y = 196.4, z = -155.6, dz = 15, du = 0.011505, dv = -0.011962, full = 0, r = 53 },
    },


    [227] = {
        { x = -516.2, y = 133.6, du = 0.005701005, dv = 0.002100026, full = 0, r = 123 },
        { x = -494.9, y = 254.7, du = -0.009332008, dv = 0.003526043, full = 0, r = 123 },
        { x = -575.1, y = 370.2, du = 0.003631061, dv = -0.005626051, full = 0, r = 141 },
    },


    [228] = {
        { x = -646.0, y = 362.2, du = 0.013141, dv = -0.002828001, full = 0, r = 122 },
        { x = -751.4, y = 251.8, du = -0.000860068, dv = -0.004842080, full = 0, r = 46 },
        { x = -688.1, y = 521.9, du = -0.015890, dv = 0.008599051, full = 0, r = 111 },
        { x = -800.2, y = 315.1, du = 0.002058027, dv = -0.008659066, full = 0, r = 36 },
        { x = -753.3, y = 205.7, du = -0.009133022, dv = 0.015664, full = 0, r = 46 },
        { x = -764.9, y = 306.2, du = -0.000028017, dv = 0.001815065, full = 0, r = 36 },
        { x = -748.4, y = 428.8, du = 0.010756, dv = -0.009688, full = 0, r = 111 },
    },


    [229] = {
        { x = -693.9, y = 529.2, du = 0.000044071, dv = -0.007073021, full = 0, r = 143 },
        { x = -832.8, y = 494.3, du = -0.001832090, dv = 0.002115057, full = 0, r = 60 },
        { x = -842.4, y = 435.0, du = -0.003236006, dv = 0.008243074, full = 0, r = 60 },
        { x = -615.8, y = 691.3, du = 0.005023015, dv = -0.003285036, full = 0, r = 180 },
    },












    [291] = {
        { x = -17.7, y = -382.1, du = 0.007559006, dv = -0.005324058, full = 0, r = 25 },
        { x = -39.3, y = -378.5, du = -0.011643, dv = -0.005316098, full = 0, r = 25 },



        { x = -246.6, y = -493.4, du = -0.016241, dv = 0.000655001, full = 10, r = 40 },
    },
    [292] = {




        { x = -159.8, y = -579.8, du = 0.015664, dv = 0.001275069, full = 10, r = 40 },
        { x = -86.4, y = -942.9, du = -0.015507, dv = -0.030720, full = 25, r = 80 },
    },
    ["Zul'Farrak|1"] = {


        { x = 1750.9, y = 1144.0, du = 0.006148990, dv = 0, full = 40, r = 100 },
    },
    [240] = {









        { x = 75.5, y = -492.8, du = 0.014454, dv = 0.003858000, full = 10, r = 45 },
        { x = 36.0, y = -493.2, du = 0.012061, dv = 0.000221062, full = 10, r = 45 },
    },
    [221] = {






        { x = -632.6, y = 94.2, du = -0.000715033, dv = -0.005082063, full = 25, r = 80 },
        { x = -621.7, y = 206.8, du = -0.000621088, dv = -0.003919075, full = 25, r = 80 },
    },
    ["Shaper's Terrace|1"] = {







        { x = -5921.3, y = -975.5, du = 0.003794051, dv = 0.008555011, full = 0, r = 146 },
        { x = -5876.2, y = -873.0, du = -0.029270, dv = -0.009251003, full = 0, r = 146 },
        { x = -5680.4, y = -743.9, du = 0.029000, dv = -0.017657, full = 0, r = 305 },
        { x = -5443.7, y = -795.2, du = 0.007981061, dv = -0.022683, full = 0, r = 315 },
        { x = -5869.8, y = -1183.8, du = -0.036206, dv = -0.011962, full = 0, r = 79 },
        { x = -5926.1, y = -1222.7, du = -0.004416063, dv = 0.011177, full = 0, r = 89 },
        { x = -5953.1, y = -1473.9, du = -0.000561062, dv = 0.009971037, full = 0, r = 179 },
        { x = -5855.4, y = -1737.2, du = 0.010642, dv = -0.012683, full = 0, r = 187 },
        { x = -5528.2, y = -1327.5, du = -0.003920007, dv = 0.044832, full = 0, r = 359 },
        { x = -5841.3, y = -1594.1, du = 0.011240, dv = -0.008759011, full = 0, r = 187 },
        { x = -6033.3, y = -1585.9, du = -0.003588006, dv = 0.050883, full = 0, r = 179 },
        { x = -5821.3, y = -1116.0, du = -0.005278066, dv = 0.041672, full = 0, r = 108 },
        { x = -5811.1, y = -1199.5, du = -0.016045, dv = -0.023221, full = 0, r = 79 },
        { x = -5800.7, y = -1284.5, du = -0.008773086, dv = -0.055974, full = 0, r = 111 },
    },
    ["Excavation Site: Wetlands|1"] = {




        { x = -3698.4, y = -2355.7, du = 0.058020, dv = 0.037392, full = 10, r = 128 },
        { x = -3823.2, y = -2057.7, du = 0.045611, dv = -0.060707, full = 10, r = 86 },
        { x = -3886.6, y = -1856.2, du = -0.004161233, dv = -0.022955, full = 10, r = 82 },
        { x = -3862.1, y = -1639.6, du = 0.010642, dv = -0.004933926, full = 10, r = 283 },
        { x = -3998.7, y = -1905.9, du = -0.030123, dv = 0.008916902, full = 10, r = 159 },
        { x = -3862.5, y = -1914.2, du = 0.015030, dv = 0.013141, full = 10, r = 82 },
        { x = -3864.2, y = -2005.8, du = -0.028068, dv = 0.016170, full = 10, r = 86 },
        { x = -3764.1, y = -2140.6, du = -0.010386, dv = 0.015779, full = 10, r = 98 },
        { x = -3744.0, y = -2212.9, du = -0.025713, dv = 0.007423983, full = 10, r = 68 },
        { x = -3719.3, y = -2259.4, du = 0.004621767, dv = -0.034855, full = 10, r = 68 },
    },



    ["Blackmaw Hold|1"] = {
        { x = 3389.3, y = 3765.1, du = 0.016036, dv = 0.016894, full = 0, r = 132 },
        { x = 3360.0, y = 3636.6, du = -0.013883, dv = -0.036532, full = 0, r = 132 },
        { x = 3427.4, y = 3449.4, du = -0.011500, dv = 0.010756, full = 0, r = 40 },
        { x = 3311.0, y = 3321.6, du = 0.006468388, dv = 0.016974, full = 0, r = 153 },
        { x = 3479.0, y = 3385.5, du = 0.020483, dv = 0.020378, full = 0, r = 48 },
        { x = 3461.9, y = 3430.0, du = -0.022268, dv = 0.001967149, full = 0, r = 40 },
        { x = 3459.3, y = 3283.8, du = 0.004638315, dv = -0.030208, full = 0, r = 104 },
        { x = 3570.8, y = 3325.5, du = -0.009687872, dv = 0.020378, full = 0, r = 110 },
    },


    ["Blackmaw Hold|2"] = {
        { x = 3680.9, y = 3362.7, du = 0.004025512, dv = 0.009975621, full = 0, r = 49 },
        { x = 3570.8, y = 3325.5, du = -0.007954490, dv = -0.006009931, full = 0, r = 116 },
    },



    ["Blackmaw Hold|6"] = {
        { x = 3506.3, y = 2975.4, du = -0.010525, dv = 0.015664, full = 0, r = 44 },
        { x = 3425.5, y = 2935.5, du = 0.003248108, dv = -0.001411820, full = 0, r = 51 },
        { x = 3484.5, y = 3105.5, du = -0.009368964, dv = -0.004938204, full = 0, r = 16 },
        { x = 3469.3, y = 3099.9, du = 0.005060132, dv = 0.001702268, full = 0, r = 16 },
        { x = 3486.2, y = 3028.3, du = 0.009602114, dv = -0.008500027, full = 0, r = 57 },
    },

    ["Blackmaw Hold|4"] = {
        { x = 3599.8, y = 3217.7, du = 0.009713037, dv = -0.001889090, full = 0, r = 35 },
        { x = 3568.2, y = 3203.6, du = -0.011346, dv = 0.002198079, full = 0, r = 35 },
    },



    ["Upper Blackrock Spire|1"] = {
        { x = 228.0, y = -301.6, z = 76.8, dz = 8, du = -0.000121185, dv = 0.008514020, full = 0, r = 21 },
        { x = 213.3, y = -286.2, z = 76.9, dz = 8, du = 0.000064402, dv = -0.009979522, full = 0, r = 21 },




        { x = 108.3, y = -337.8, z = 99.7, dz = 3, part = 3, du = -0.029140, dv = 0.001810062, full = 0, r = 15 },
    },


    [310] = {
        { x = -245.8, y = 2110.5, du = 0.002225249, dv = -0.005542052, full = 0, r = 13 },
        { x = -241.5, y = 2157.9, du = -0.010215, dv = 0.001303887, full = 0, r = 18 },
        { x = -224.3, y = 2151.1, du = 0.008914158, dv = -0.000441901, full = 0, r = 7 },
        { x = -217.8, y = 2149.8, du = -0.008975807, dv = 0.004718337, full = 0, r = 7 },
        { x = -224.0, y = 2239.2, du = -0.008649182, dv = -0.012500, full = 0, r = 10 },
        { x = -229.7, y = 2246.9, du = 0.002455359, dv = -0.016927, full = 0, r = 10 },
        { x = -177.6, y = 2224.7, du = -0.004651303, dv = 0.001966080, full = 0, r = 43 },
        { x = -201.5, y = 2259.9, du = 0.011062, dv = 0.015207, full = 0, r = 27 },
        { x = -242.0, y = 2229.1, du = 0.000251011, dv = 0.007077383, full = 0, r = 11 },
        { x = -249.1, y = 2237.6, du = 0.000028251, dv = 0.022863, full = 0, r = 11 },
        { x = -227.3, y = 2266.1, du = 0.000559083, dv = -0.016464, full = 0, r = 19 },
    },
    [316] = {
        { x = -233.2, y = 2229.4, du = -0.001375628, dv = 0.001662261, full = 0, r = 11 },
        { x = -252.1, y = 2164.6, du = 0.003182501, dv = -0.002400702, full = 0, r = 21 },
        { x = -247.3, y = 2188.0, du = -0.003599857, dv = 0.003690938, full = 0, r = 7 },
        { x = -244.6, y = 2230.8, du = 0.001349532, dv = -0.005101520, full = 0, r = 11 },
        { x = -215.6, y = 2101.9, du = 0.005335131, dv = 0.000273943, full = 0, r = 43 },
        { x = -242.4, y = 2183.4, du = -0.000169526, dv = 0.003959896, full = 0, r = 7 },
        { x = -163.0, y = 2167.4, du = -0.003944507, dv = -0.006622972, full = 0, r = 21 },
        { x = -135.4, y = 2169.8, du = -0.004735859, dv = 0.003124121, full = 0, r = 28 },
        { x = -177.8, y = 2182.1, du = -0.001628911, dv = -0.001835651, full = 0, r = 7 },
        { x = -175.5, y = 2188.5, du = 0.011780, dv = 0.004002366, full = 0, r = 7 },
    },
    [313] = {
        { x = -166.4, y = 2180.4, du = -0.000435452, dv = 0.000238065, full = 0, r = 22 },
        { x = -128.5, y = 2165.9, du = 0.002909501, dv = -0.010975, full = 0, r = 16 },
        { x = -115.2, y = 2174.5, du = -0.000929809, dv = 0.007606180, full = 0, r = 16 },
    },
    [315] = {
        { x = -165.8, y = 2180.5, du = 0.000215063, dv = -0.009007587, full = 0, r = 24 },
        { x = -153.2, y = 2200.4, du = -0.002987029, dv = 0.010365, full = 0, r = 24 },
    },


    [306] = {
        { x = 201.2, y = 61.5, du = 0.003148099, dv = -0.001886093, full = 0, r = 39 },
        { x = 238.2, y = 50.7, du = -0.002603015, dv = 0.000078016, full = 0, r = 39 },
        { x = 199.6, y = 113.0, du = -0.000546098, dv = 0.001807017, full = 0, r = 51 },
    },


    [307] = {
        { x = 279.1, y = 154.6, du = 0.000592377, dv = 0.001752566, full = 0, r = 75 },
        { x = 262.1, y = 63.5, du = -0.000635651, dv = 0.000119101, full = 0, r = 67 },
    },


    ["Alcaz Prison|1"] = {
        { x = -8790.0, y = 2932.8, du = -0.007454093, dv = -0.006098024, full = 0, r = 94 },
    },
    ["Alcaz Prison|2"] = {
        { x = -8807.9, y = 2931.8, du = -0.000211685, dv = -0.000632233, full = 0, r = 35 },
    },


    ["Sunken Temple|1"] = {
        { x = -406.7, y = 131.5, du = 0.000859103, dv = -0.001814846, full = 0, r = 71 },
        { x = -405.4, y = 60.7, du = 0.000426735, dv = -0.001101832, full = 0, r = 70 },
        { x = -445.4, y = 3.7, du = -0.001198777, dv = 0.002644594, full = 0, r = 30 },
        { x = -509.1, y = 8.1, du = -0.001951443, dv = 0.002107042, full = 0, r = 45 },
        { x = -467.6, y = 24.3, du = -0.000081515, dv = -0.000394021, full = 0, r = 30 },
    },





    [318] = {
        { x = 3609.0, y = -3649.8, du = 0.004673175, dv = -0.020059, full = 0, r = 36 },
        { x = 3725.7, y = -3600.1, du = 0.007224312, dv = -0.009015756, full = 0, r = 122 },
        { x = 3847.9, y = -3596.6, du = 0.005133592, dv = -0.009590798, full = 0, r = 55 },


        { x = 3965.4, y = -3392.9, du = 0.012713, dv = 0.000064006, full = 0, r = 81 },



        { x = 3918.8, y = -3546.2, du = 0.006906645, dv = -0.000719162, full = 0, r = 53 },
    },
}


MEASURED["Blackmaw Hold|3"] = MEASURED["Blackmaw Hold|1"]
NEAR["Blackmaw Hold|3"] = NEAR["Blackmaw Hold|1"]






local function Calibrated(name)
    if not name then return false end
    if BY_HEIGHT[name] then return true end
    local data = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[name]
    for i, fd in ipairs((data and data.floors) or {}) do
        if MEASURED[tostring(name) .. "|" .. i] or (tonumber(fd.uiMapID) and MEASURED[tonumber(fd.uiMapID)]) then return true end
    end
    return false
end
FDJ.DungeonPosHas = Calibrated
local function Nudge(key, x, y, u, v, z, part)
    local list = NEAR[key]
    if not list or not u then return u, v end
    local su, sv, sw = 0, 0, 0
    for _, n in ipairs(list) do
        local d = math.sqrt((x - n.x) ^ 2 + (y - n.y) ^ 2)
        local full = n.full or 0


        if d < n.r and (n.part == nil or n.part == part) then
            local t = d <= full and 0 or (d - full) / (n.r - full)
            local w = 1 - t * t * (3 - 2 * t)

            if n.z and n.dz then
                local h = z and math.abs(z - n.z) / n.dz or 1
                w = h >= 1 and 0 or w * (1 - h * h * (3 - 2 * h))
            end
            su, sv, sw = su + w * n.du, sv + w * n.dv, sw + w
        end
    end
    if sw > 1 then su, sv = su / sw, sv / sw end
    return u + su, v + sv
end












local PATHS = {
    [226] = {
        world = { { -495.7, 196.4, -155.6 }, { -487.3, 226.2, -172.9 }, { -508.0, 232.5, -175.6 }, { -526.5, 204.6, -193.8 } },
        map = { { 0.3822, 0.6060 }, { 0.3452, 0.6144 }, { 0.3414, 0.6399 }, { 0.3590, 0.6565 } },
        near = 6, far = 12, zNear = 8, zFar = 16,
    },
}
local function PathSnap(key, x, y, z, u, v)
    local path = PATHS[key]
    if not (path and u and z) then return u, v end
    if not path.ws then
        local function Curve(P, dim)
            local n, Q, out = #P, {}, {}
            Q[1] = {}
            for d = 1, dim do Q[1][d] = 2 * P[1][d] - P[2][d] end
            for i = 1, n do Q[i + 1] = P[i] end
            Q[n + 2] = {}
            for d = 1, dim do Q[n + 2][d] = 2 * P[n][d] - P[n - 1][d] end
            for k = 2, n do
                local p0, p1, p2, p3 = Q[k - 1], Q[k], Q[k + 1], Q[k + 2]
                for i = 0, 23 do
                    local t = i / 24
                    local pt = {}
                    for d = 1, dim do
                        pt[d] = 0.5 * (2 * p1[d] + (p2[d] - p0[d]) * t + (2 * p0[d] - 5 * p1[d] + 4 * p2[d] - p3[d]) * t * t
                            + (3 * p1[d] - p0[d] - 3 * p2[d] + p3[d]) * t * t * t)
                    end
                    out[#out + 1] = pt
                end
            end
            out[#out + 1] = { unpack(P[n]) }
            return out
        end
        path.ws, path.ms = Curve(path.world, 3), Curve(path.map, 2)
    end
    local ws, ms = path.ws, path.ms
    local bd, bi, bt
    for i = 1, #ws - 1 do
        local a, b = ws[i], ws[i + 1]
        local ax, ay = b[1] - a[1], b[2] - a[2]
        local len = ax * ax + ay * ay
        local t = len > 0 and math.max(0, math.min(1, ((x - a[1]) * ax + (y - a[2]) * ay) / len)) or 0
        local dx, dy = x - (a[1] + t * ax), y - (a[2] + t * ay)
        local d = math.sqrt(dx * dx + dy * dy)
        if not bd or d < bd then bd, bi, bt = d, i, t end
    end
    local zexp = ws[bi][3] + bt * (ws[bi + 1][3] - ws[bi][3])
    local function Fade(lo, hi, q)
        if q <= lo then return 1 end
        if q >= hi then return 0 end
        local f = (q - lo) / (hi - lo)
        return 1 - f * f * (3 - 2 * f)
    end
    local w = Fade(path.near, path.far, bd) * Fade(path.zNear, path.zFar, math.abs(z - zexp))
    if w <= 0 then return u, v end
    local pu = ms[bi][1] + bt * (ms[bi + 1][1] - ms[bi][1])
    local pv = ms[bi][2] + bt * (ms[bi + 1][2] - ms[bi][2])
    return u + (pu - u) * w, v + (pv - v) * w
end
local function OnMap(uiMapID, x, y, z)
    local m = MEASURED[uiMapID]
    local partNo
    if m and m.parts then
        local part = ByHeight(uiMapID, m.parts, x, y, z, PART_AREA[uiMapID])
        for i, p in ipairs(m.parts) do if p == part then partNo = i end end
        m = part and part.m
    end
    if m then
        local u, v = Nudge(uiMapID, x, y, m[1] + m[2] * y + (m[5] or 0) * x, m[3] + m[4] * x + (m[6] or 0) * y, z, partNo)
        return PathSnap(uiMapID, x, y, z, u, v)
    end
    if type(uiMapID) ~= "number" then return nil end
    local c = Corners(uiMapID)
    if not c then return nil end
    local px, py = x - c[1], y - c[2]
    return Nudge(uiMapID, x, y, (px * c[6] - py * c[5]) / c[7], (c[3] * py - c[4] * px) / c[7], z)
end
FDJ.DungeonPosOnMap = OnMap

local function Keep()
    if kept then return end
    kept = {}
    local ST = C_SuperTrack
    if ST.GetSuperTrackedMapPin then
        local ok, kind, id = pcall(ST.GetSuperTrackedMapPin)
        if ok then kept.kind, kept.id = kind, id end
    end
    if ST.GetSuperTrackedQuestID then
        local ok, quest = pcall(ST.GetSuperTrackedQuestID)
        if ok then kept.quest = quest end
    end
    if ST.IsSuperTrackingUserWaypoint then
        local ok, on = pcall(ST.IsSuperTrackingUserWaypoint)
        if ok then kept.waypoint = on end
    end
    local marker = _G.SuperTrackedFrame
    if marker and marker.GetAlpha and marker.SetAlpha then
        keptAlpha = marker:GetAlpha() or 1
        marker:SetAlpha(0)
    end
end
local function GiveBack()
    if QuestDetailsOpen() then
        giveBackLater = true
        if HookDetails then HookDetails() end
        return
    end
    giveBackLater = false
    local ST = C_SuperTrack
    if kept and ST then
        if ST.ClearSuperTrackedMapPin then pcall(ST.ClearSuperTrackedMapPin) end
        if kept.kind and kept.id then pcall(ST.SetSuperTrackedMapPin, kept.kind, kept.id) end
        if kept.quest and kept.quest ~= 0 and ST.SetSuperTrackedQuestID then pcall(ST.SetSuperTrackedQuestID, kept.quest) end
        if kept.waypoint and ST.SetSuperTrackedUserWaypoint then pcall(ST.SetSuperTrackedUserWaypoint, true) end
    end
    kept = nil
    local marker = _G.SuperTrackedFrame
    if keptAlpha ~= nil and marker and marker.SetAlpha then marker:SetAlpha(keptAlpha) end
    keptAlpha = nil
end






local function DotTip(d)
    if not (d and GameTooltip) then return end
    local over = d:IsShown() and d.IsMouseOver and d:IsMouseOver()
    if over and (d:GetAlpha() or 1) < 1 then
        if not GameTooltip:IsOwned(d) then
            GameTooltip:SetOwner(d, "ANCHOR_RIGHT")
            GameTooltip:SetText(FDJ.L and FDJ.L("MAP_LIVE_POS_UPDATING") or "Live position updating", 1, 1, 1)
            GameTooltip:Show()
        end
    elseif GameTooltip:IsOwned(d) then
        GameTooltip:Hide()
    end
end






























local introBox
local function IntroMapOpen()
    local wm, j = _G.WorldMapFrame, _G.ForeverDungeonJournalFrame
    return (wm and wm:IsShown()) or (j and j:IsShown())
end
local function IntroSeen()
    return type(ForeverDungeonJournalDB) ~= "table" or ForeverDungeonJournalDB.livePosPopupSeen == true
end
local function LiveIntro(spot)
    spot = spot or dot
    if IntroSeen() or not IntroMapOpen() or not (spot and spot:IsVisible()) then return end
    local p = introBox
    if p and p:IsShown() then return end
    if not p then
        p = CreateFrame("Frame", "ForeverDungeonJournalLivePosPopup", UIParent, "BackdropTemplate")
        introBox = p
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetToplevel(true)
        p:SetClampedToScreen(true)
        p:EnableMouse(true)
        p:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        p:SetBackdropColor(0, 0, 0, 0.92)
        p:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        p.arrow = p:CreateTexture(nil, "OVERLAY")
        p.arrow:SetTexture("Interface\\AddOns\\ForeverDungeonJournal\\Media\\QuestPrevArrow")
        p.arrow:SetVertexColor(1, 0.12, 0.08)
        p.arrow:SetSize(24, 24)
        p.ok = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        if FDJ.OwnFonts then FDJ.OwnFonts(p.ok) end
        p.ok:SetSize(34, 16)
        p.ok:SetNormalFontObject("ForeverDJ_GameFontNormalSmall")
        p.ok:SetHighlightFontObject("ForeverDJ_GameFontHighlightSmall")
        p.ok:SetText(OKAY or "OK")
        p.ok:SetPoint("BOTTOM", p, "BOTTOM", 0, 8)
        p.ok:SetScript("OnClick", function()
            if type(ForeverDungeonJournalDB) == "table" then ForeverDungeonJournalDB.livePosPopupSeen = true end
            p:Hide()
        end)
        p.text = p:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightLarge")
        p.text:SetPoint("TOPLEFT", 14, -11)
        p.text:SetJustifyH("LEFT")
        p.text:SetTextColor(1, 1, 1)
        p.text:SetShadowColor(0, 0, 0, 1)
        p.text:SetShadowOffset(1, -1)
        p.hint = p:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightMedium")
        p.hint:SetPoint("TOPLEFT", p.text, "BOTTOMLEFT", 0, -6)
        p.hint:SetJustifyH("LEFT")
        p.hint:SetTextColor(1, 1, 1)
        p.hint:SetShadowColor(0, 0, 0, 1)
        p.hint:SetShadowOffset(1, -1)
        p:SetScript("OnUpdate", function(self, elapsed)
            local spot = self.spot
            if IntroSeen() or not IntroMapOpen() or not (spot and spot:IsVisible()) then
                self:Hide()
                return
            end
            self.t = (self.t or 0) + elapsed
            self:SetAlpha(math.min(1, self.t / 0.3))
            local wave = math.sin(self.t * 4)
            self.arrow:SetAlpha(0.55 + 0.45 * wave)
            self.arrow:ClearAllPoints()
            if self.below then
                self.arrow:SetPoint("TOP", spot, "BOTTOM", 0, -1 - 3 * math.abs(wave))
            else
                self.arrow:SetPoint("BOTTOM", spot, "TOP", 0, 1 + 3 * math.abs(wave))
            end
        end)
        p:Hide()
    end

    local words = FDJ.L and FDJ.L("MAP_LIVE_POS_INTRO") or "Live position is back.\nWhen the dot fades, it means it's updating."
    local first, second = tostring(words):match("^(.-)\n(.*)$")
    p.text:SetWidth(0)
    p.hint:SetWidth(0)
    p.text:SetText(first or words)
    p.hint:SetText(second or "")
    local w = math.min(420, math.max(160, p.text:GetStringWidth() or 0, (p.hint:GetStringWidth() or 0) + 2))
    p.text:SetWidth(w)
    p.hint:SetWidth(w)
    local hh = (second and second ~= "") and ((p.hint:GetStringHeight() or 0) + 6) or 0
    local bh = 11 + (p.text:GetStringHeight() or 0) + hh + 8 + 16 + 8
    p:SetSize(w + 28, bh)


    p.spot = spot
    local top, ui = spot:GetTop(), UIParent:GetTop()
    local room = top and ui and (ui - top * spot:GetEffectiveScale() / UIParent:GetEffectiveScale()) or 999
    p.below = room < bh + 34
    if p.arrow.SetRotation then pcall(p.arrow.SetRotation, p.arrow, p.below and -math.pi / 2 or math.pi / 2) end
    p:ClearAllPoints()
    if p.below then
        p:SetPoint("TOP", spot, "BOTTOM", 0, -30)
    else
        p:SetPoint("BOTTOM", spot, "TOP", 0, 30)
    end
    p.t = 0
    p:SetAlpha(0)
    p:Show()
end


local function Dot(holder)
    if not dot then
        dot = CreateFrame("Frame", nil, holder)
        dot:SetSize(16, 16)
        if dot.SetMouseMotionEnabled and dot.SetMouseClickEnabled then
            dot:SetMouseMotionEnabled(true)
            dot:SetMouseClickEnabled(false)
            dot:SetScript("OnEnter", DotTip)
            dot:SetScript("OnLeave", DotTip)
        end
        dot.edge = dot:CreateTexture(nil, "OVERLAY", nil, 1)
        dot.edge:SetAllPoints()
        dot.edge:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        dot.edge:SetVertexColor(0, 0, 0, 1)
        dot.fill = dot:CreateTexture(nil, "OVERLAY", nil, 2)
        dot.fill:SetPoint("TOPLEFT", 2, -2)
        dot.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        dot.fill:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        local r, g, b = 1, 1, 1
        if type(UnitClass) == "function" and RAID_CLASS_COLORS then
            local ok, _, token = pcall(UnitClass, "player")
            local color = ok and token and RAID_CLASS_COLORS[token]
            if color then r, g, b = color.r, color.g, color.b end
        end
        dot.fill:SetVertexColor(r, g, b, 1)
    end
    if dot:GetParent() ~= holder then dot:SetParent(holder) end
    dot:SetFrameLevel(holder:GetFrameLevel() + 40)
    return dot
end











local function LevelHeight(now, z, miss, full)
    local h = state.zHist or {}
    state.zHist = h
    if full then h[#h + 1] = { at = now, z = z } end
    while h[1] and now - h[1].at > 4 do table.remove(h, 1) end
    local moving = miss > 0.6
    if not moving and type(GetUnitSpeed) == "function" then



        local ok, speed = pcall(GetUnitSpeed, "player")
        if ok and not (type(issecretvalue) == "function" and issecretvalue(speed)) then
            moving = (tonumber(speed) or 0) > 0
        end
    end
    if not moving then return z, 0 end
    if not h[1] or now - h[1].at < 2 then return nil end
    local sum = 0
    for _, e in ipairs(h) do sum = sum + e.z end
    return sum / #h, 2
end

local driver = CreateFrame("Frame")
driver:Hide()
local running = false
local share = { wantedUntil = 0 }


local detailsHooked = false
HookDetails = function()
    if detailsHooked then return end
    local f = _G.QuestMapFrame
    local d = f and f.DetailsFrame
    if not (d and d.HookScript) then return end
    detailsHooked = true
    d:HookScript("OnHide", function()

        local function later()
            if giveBackLater and not running and not QuestDetailsOpen() then GiveBack() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, later) else later() end
    end)
end

local function Stop()
    if not running then return end
    running = false
    driver:Hide()
    GiveBack()
    if dot then dot:Hide() end
    state = { readings = {}, index = 0 }
    MarkReset()
    shownPart, nextPart = {}, {}
    levelNow = {}
end



local function Floor()
    if not view or not view.holder or not view.holder.IsVisible or not view.holder:IsVisible() then return nil end
    if type(IsInInstance) ~= "function" or not IsInInstance() then return nil end
    local here = FDJ.CurrentDungeon and FDJ.CurrentDungeon() or nil


    if not here and FDJ.CurrentRaidPage then
        local okR, page = pcall(FDJ.CurrentRaidPage)
        if okR and page then here = page end
    end
    if not here or here ~= view.name then


        local id = type(GetInstanceInfo) == "function" and select(8, GetInstanceInfo()) or nil
        local wings = FDJ.RunLogWingGroups and FDJ.RunLogWingGroups[tonumber(id) or -1]
        local ours = false
        for _, wing in ipairs(type(wings) == "table" and wings or {}) do
            if wing == view.name then ours = true end
        end
        if not ours then return nil end
    end
    if not Calibrated(view.name) then return nil end

    if FDJ.dungeonMapBoth and FDJ.dungeonMapBoth.fdjName == view.name then
        return BY_HEIGHT[view.name] and "both" or nil
    end
    local key = tostring(view.name) .. "|" .. tostring(view.floor or 1)
    if MEASURED[key] then return key end
    local data = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[view.name]
    local floor = data and type(data.floors) == "table" and data.floors[view.floor or 1]
    return floor and tonumber(floor.uiMapID) or nil
end







local SETTLE, WAIT = 0.1, 0.8
local MIN_SHOWN = 6
local shownFor
driver:SetScript("OnUpdate", function(_, elapsed)
    local uiMapID = Floor()

    if not uiMapID and not state.probe and not (share.Wanted and share.Wanted()) then Stop() return end
    if not state.probe and FDJ.LivePositionOff and FDJ.LivePositionOff() then Stop() return end
    local now = (GetTime and GetTime()) or 0

    if dot and state.gu and state.du and view and view.holder and dot:IsShown() and dot:GetParent() == view.holder then
        local k = math.min(1, (tonumber(elapsed) or 0) / GLIDE)
        state.du = state.du + (state.gu - state.du) * k
        state.dv = state.dv + (state.gv - state.dv) * k
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", view.holder, "TOPLEFT", state.du * view.w, -state.dv * view.h)
    end
    if QuestLogBusy() then return end


    local placed = not state.probe and dot ~= nil and view ~= nil and dot:IsShown() and (dot:GetAlpha() or 0) >= 1
        and dot:GetParent() == view.holder and shownFor == uiMapID and last.x ~= nil and last.uiMapID == uiMapID


    if not uiMapID and not state.probe and last.x ~= nil then placed = true end
    if MarkIdle(now, placed) then
        if share.Still then share.Still(now) end
        return
    end


    local points = {}
    last = { points = 0, uiMapID = uiMapID, u = last.u, v = last.v }
    local x, y, z, count = MarkStep(now)
    local miss = x and 0 or nil
    last.points = count or 0
    last.x, last.y, last.z, last.miss = x, y, z, miss


    local probe = state.probe
    if probe and (x or now - probe.at > 15) then
        state.probe = nil
        local done = probe.done
        local result = { x = x, y = y, z = z, miss = miss, points = count or 0 }
        if not uiMapID then Stop() end
        if done then pcall(done, result) end
        if not uiMapID then return end
    end
    if x and share.Send then share.Send(x, y, z, now) end
    if not uiMapID or not view then return end








    if uiMapID ~= "both" then
        local lv = LEVEL_BY_PLACE[view.name]
        if lv and lv.byName and type(GetSubZoneText) == "function" then
            local sub = GetSubZoneText()
            for i, e in ipairs(lv.list) do
                if e.sub and e.sub == sub and not (lv.areas and lv.areas[i]) then
                    local lkey = tostring(view.name) .. "|level"
                    shownPart[lkey], nextPart[lkey] = i, nil
                    if e.floor and e.floor ~= levelNow[view.name] then
                        levelNow[view.name] = e.floor
                        local data = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[view.name]
                        if e.floor ~= (view.floor or 1) and data and FDJ.RenderCustomDungeonMap then
                            if dot then dot:Hide() end
                            if FDJ.ResetDungeonMapView then pcall(FDJ.ResetDungeonMapView) end
                            pcall(FDJ.RenderCustomDungeonMap, data, e.floor)
                            return
                        end
                    end
                    break
                end
            end
        end
    end
    if not x then
        if dot and dot:IsShown() then
            dot:SetAlpha(0.45)
            DotTip(dot)
        end
        return
    end
    state.x, state.y, state.z = x, y, z
    local lz, extra = LevelHeight(now, z, miss, true)


    local px, py = x, y
    if miss > 0.6 then
        local mx, my = SolveMoving(points, x, y, z, now)
        if mx then px, py = mx, my end
    end
    local u, v
    if uiMapID == "both" then


        local both = FDJ.dungeonMapBoth
        local data = both and both.fdjSource
        local floor
        local list = BY_HEIGHT[view.name] or {}
        local level = lz and ByHeight(view.name, list, x, y, lz, nil, extra)
            or (shownPart[view.name] and list[shownPart[view.name]]) or ByHeight(view.name, list, x, y, z)
        floor = level and level.floor
        local fd = data and floor and data.floors[floor]
        local key = floor and MEASURED[tostring(view.name) .. "|" .. floor] and (tostring(view.name) .. "|" .. floor) or (fd and tonumber(fd.uiMapID))
        local lu, lv = nil, nil
        if key then lu, lv = OnMap(key, px, py, z) end
        if lu and FDJ.BothLevelsRemap then u, v = FDJ.BothLevelsRemap(both, floor, lu, lv) end
    else


        local lv = LEVEL_BY_PLACE[view.name]
        if lv then
            local lkey = tostring(view.name) .. "|level"
            local lx, ly = x, y
            if lv.current then lx, ly = px, py end
            local at

            if lv.byName and type(GetSubZoneText) == "function" then
                local sub = GetSubZoneText()
                for i, e in ipairs(lv.list) do
                    if e.sub and e.sub == sub and not (lv.areas and lv.areas[i]) then
                        at = e
                        shownPart[lkey], nextPart[lkey] = i, nil
                        break
                    end
                end
            end
            at = at or (lz and ByHeight(lkey, lv.list, lx, ly, lz, lv.areas, extra))
                or (shownPart[lkey] and lv.list[shownPart[lkey]]) or ByHeight(lkey, lv.list, lx, ly, z, lv.areas)
            local level = at and at.floor
            if not level then levelNow[view.name] = nil end
            if level and level ~= levelNow[view.name] then
                levelNow[view.name] = level
                local data = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[view.name]
                if level ~= (view.floor or 1) and data and FDJ.RenderCustomDungeonMap then
                    if dot then dot:Hide() end
                    if FDJ.ResetDungeonMapView then pcall(FDJ.ResetDungeonMapView) end
                    pcall(FDJ.RenderCustomDungeonMap, data, level)
                    return
                end
            end
            if level and level ~= (view.floor or 1) then
                if dot then dot:Hide() end
                return
            end
        end
        u, v = OnMap(uiMapID, px, py, z)
    end
    last.u, last.v = u, v
    if not u or u < 0 or u > 1 or v < 0 or v > 1 then
        if dot then dot:Hide() end
        return
    end
    local d = Dot(view.holder)


    if not d:IsShown() or (d:GetAlpha() or 1) < 1 or shownFor ~= uiMapID or not state.du
        or math.abs(u - state.du) > 0.1 or math.abs(v - state.dv) > 0.1 then
        state.du, state.dv = u, v
    end
    state.gu, state.gv = u, v
    d:ClearAllPoints()
    d:SetPoint("CENTER", view.holder, "TOPLEFT", state.du * view.w, -state.dv * view.h)
    d:SetAlpha(1)
    d:Show()
    DotTip(d)
    LiveIntro()
    shownFor = uiMapID
end)




function FDJ.LivePositionOff()
    return type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.livePositionOff == true
end
local function Start()
    if running or not Available() or not Floor() or FDJ.LivePositionOff() then return end
    running = true
    Keep()
    state = { readings = {}, index = 0 }
    driver:Show()
end



do
    local draw = FDJ.RenderMapQuestPins
    if type(draw) == "function" then
        FDJ.RenderMapQuestPins = function(name, floor, holder, baseW, baseH, ...)
            view = { holder = holder, name = name, floor = floor, w = baseW, h = baseH }
            if share.OnView then pcall(share.OnView) end
            if not running then
                Start()

                local floorNow = running and Floor() or nil
                if floorNow and shownFor == floorNow and last.u and last.v and last.u >= 0 and last.u <= 1 and last.v >= 0 and last.v <= 1 then
                    local d = Dot(holder)
                    d:ClearAllPoints()
                    d:SetPoint("CENTER", holder, "TOPLEFT", last.u * baseW, -last.v * baseH)
                    d:SetAlpha(0.45)
                    d:Show()
                end
            elseif dot and dot:IsShown() and last.u then
                if Floor() ~= shownFor then
                    dot:Hide()
                else
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", holder, "TOPLEFT", last.u * baseW, -last.v * baseH)
                end
            end
            return draw(name, floor, holder, baseW, baseH, ...)
        end
    end
    local watch = CreateFrame("Frame")
    pcall(watch.RegisterEvent, watch, "PLAYER_ENTERING_WORLD")
    pcall(watch.RegisterEvent, watch, "PLAYER_LOGOUT")
    watch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGOUT" then Stop() return end
        if not running then Start() end
    end)
end


function FDJ.DungeonPosLiveChanged()
    if FDJ.LivePositionOff() then
        if share.Clear then share.Clear() end
        if running and not state.probe then Stop() end
    elseif not running then
        Start()
    end
end


