-- GGRICH_Scan v2: isi tas (dengan nama item dari memori game) + cek komponen game yang dipakai Lite.
-- Jalankan di Delta SAAT sudah masuk world. Hasil: console, clipboard, workspace/GGRICH/inventory.txt
local out = {}
local function log(s) out[#out + 1] = s end

local RS = game:GetService("ReplicatedStorage")
local PG = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local function gcAll(pred)
    local res = {}
    if not getgc then return res end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" then
            local ok, hit = pcall(pred, v)
            if ok and hit then res[#res + 1] = v end
        end
    end
    return res
end

local function count(t) local n = 0 for _ in pairs(t) do n += 1 end return n end

-- 1) data item (ItemDB): tabel besar [id] = { name, kind, ... }
local ItemDB, dbN = nil, 0
for _, v in ipairs(gcAll(function(t)
    local n, seeds = 0, 0
    for k, e in pairs(t) do
        if type(k) == "number" and type(e) == "table" and type(rawget(e, "name")) == "string" then
            n += 1
            if rawget(e, "kind") == "seed" then seeds += 1 end
        end
    end
    return n >= 20 and seeds >= 1
end)) do
    local n = count(v)
    if n > dbN then ItemDB, dbN = v, n end
end
log("ItemDB: " .. (ItemDB and ("ketemu, " .. dbN .. " entri") or "TIDAK ketemu"))
if ItemDB then
    -- contoh bentuk entri (supaya nama field bisa dicek)
    local shown = 0
    for k, e in pairs(ItemDB) do
        if type(k) == "number" and type(e) == "table" and shown < 3 then
            local keys = {}
            for kk, vv in pairs(e) do keys[#keys + 1] = tostring(kk) .. "=" .. (type(vv) == "table" and "{}" or tostring(vv)) end
            table.sort(keys)
            log(("  contoh [%d]: %s"):format(k, table.concat(keys, ", ")))
            shown += 1
        end
    end
end
local function def(id) return ItemDB and ItemDB[id] end
local function nameOf(id) local d = def(id) return (d and d.name) or ("Item #" .. tostring(id)) end

-- 2) objek tas
local inv = gcAll(function(t)
    return type(rawget(t, "slots")) == "table" and rawget(t, "capacity") ~= nil
end)[1]
log("Tas: " .. (inv and "ketemu" or "TIDAK ketemu"))

local function placeable(id)
    local d = def(id)
    if not d then return false end
    if d.kind == "tool" or d.kind == "cloth" or d.kind == "clothes" or d.kind == "consumable" then return false end
    if d.lock or d.area then return false end
    return true
end

local rows = {}
if inv then
    for i, slot in ipairs(inv.slots) do
        if type(slot) == "table" and slot.id and (slot.n or 0) > 0 then
            rows[#rows + 1] = { id = slot.id, n = slot.n }
        end
    end
    table.sort(rows, function(a, b) return a.id < b.id end)
end

log(("\n=== ISI TAS (%d item) ==="):format(#rows))
local blocks, seeds = {}, {}
for _, r in ipairs(rows) do
    local d = def(r.id)
    local kind = d and d.kind or "?"
    local flags = {}
    if d then
        if d.solid then flags[#flags + 1] = "solid" end
        if d.seedId then flags[#flags + 1] = "seedId=" .. tostring(d.seedId) end
        if d.lock then flags[#flags + 1] = "lock" end
        if d.area then flags[#flags + 1] = "area" end
        if d.deadly or d.hurts or d.laser then flags[#flags + 1] = "bahaya" end
    end
    local use
    if kind == "seed" then use = "SEED"; seeds[#seeds + 1] = r
    elseif placeable(r.id) then use = "BISA place+break"; blocks[#blocks + 1] = r
    else use = "tidak bisa" end
    log(("[%d] %s x%d | %s | %s | %s"):format(r.id, nameOf(r.id), r.n, kind, use, table.concat(flags, ",")))
end
table.sort(blocks, function(a, b) return a.n > b.n end)
log("\n=== BLOCK UNTUK FARM (terbanyak dulu) ===")
for _, r in ipairs(blocks) do log(("[%d] %s x%d"):format(r.id, nameOf(r.id), r.n)) end
log("\n=== SEED ===")
for _, r in ipairs(seeds) do log(("[%d] %s x%d"):format(r.id, nameOf(r.id), r.n)) end

-- 3) komponen game lain yang dibutuhkan Lite
log("\n=== CEK KOMPONEN GAME ===")
local function check(label, pred)
    local t = gcAll(pred)[1]
    log(("%-10s %s"):format(label, t and "OK" or "TIDAK ketemu"))
    return t
end
local world = check("World", function(t)
    return type(rawget(t, "fg")) == "table" and type(rawget(t, "bg")) == "table"
        and type(rawget(t, "w")) == "number" and type(rawget(t, "h")) == "number" and rawget(t, "spawn") ~= nil
end)
if world then log(("  world: name=%s w=%s h=%s"):format(tostring(rawget(world, "name")), tostring(world.w), tostring(world.h))) end
check("Menu", function(t) return type(rawget(t, "openBackpack")) == "function" and type(rawget(t, "ui")) == "table" end)
check("Menu.isDown", function(t) return type(rawget(t, "isDown")) == "function" and type(rawget(t, "openBackpack")) == "function" end)
check("Hud", function(t) return type(rawget(t, "punchRange")) == "function" and type(rawget(t, "handPower")) == "function" end)
check("Gems", function(t) return type(rawget(t, "addGems")) == "function" end)
check("Pemain", function(t)
    return type(rawget(t, "list")) == "function" and type(rawget(t, "where")) == "function" and type(rawget(t, "playerAt")) == "function"
end)
check("Posisi", function(t)
    local f = rawget(t, "state")
    if type(f) ~= "function" then return false end
    local ok, s = pcall(f)
    return ok and type(s) == "table" and type(s.x) == "number" and s.facing ~= nil and s.vx ~= nil
end)

-- 4) struktur singkat (untuk cek perubahan lokasi script)
log("\n=== STRUKTUR SINGKAT ===")
local function kids(label, inst)
    local t = {}
    for _, c in ipairs(inst:GetChildren()) do t[#t + 1] = c.Name .. "[" .. c.ClassName .. "]" end
    table.sort(t)
    log(label .. ": " .. (#t > 0 and table.concat(t, ", ") or "(kosong)"))
end
kids("ReplicatedStorage", RS)
kids("PlayerGui", PG)
local gg = PG:FindFirstChild("GameGui")
if gg then kids("GameGui", gg) end
local shared = RS:FindFirstChild("Shared")
if shared then kids("Shared", shared) end
local wr = RS:FindFirstChild("WorldRemotes")
if wr then kids("WorldRemotes", wr) end

local text = table.concat(out, "\n")
print(text)
pcall(function() if setclipboard then setclipboard(text) end end)
pcall(function()
    if writefile then
        if makefolder and isfolder and not isfolder("GGRICH") then makefolder("GGRICH") end
        writefile("GGRICH/inventory.txt", text)
    end
end)
warn("[GGRICH_Scan] selesai: " .. #rows .. " item (clipboard / workspace/GGRICH/inventory.txt)")
