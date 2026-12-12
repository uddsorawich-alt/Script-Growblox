-- GGRICH_Scan (isi tas): daftar semua item di inventori + mana yang bisa dipakai farm (place + break)
-- Jalankan di Delta SAAT sudah masuk world. Hasil: console, clipboard, workspace/GGRICH/inventory.txt
local out = {}
local function log(s) out[#out + 1] = s end

local RS = game:GetService("ReplicatedStorage")

local function tryRequire(m)
    if typeof(m) ~= "Instance" or not m:IsA("ModuleScript") then return nil end
    local ok, v = pcall(require, m)
    return ok and v or nil
end
local function findMod(name)
    local shared = RS:FindFirstChild("Shared")
    local m = (shared and shared:FindFirstChild(name))
    if m then return m end
    for _, d in ipairs(RS:GetDescendants()) do
        if d.Name == name and d:IsA("ModuleScript") then return d end
    end
end

-- data item: cari lewat nama, kalau gagal lewat bentuk datanya (ada item kind = "seed")
local ItemDB = tryRequire(findMod("ItemDB"))
if not ItemDB then
    for _, m in ipairs(RS:GetDescendants()) do
        local v = m:IsA("ModuleScript") and tryRequire(m)
        if type(v) == "table" then
            local ok, hit = pcall(function()
                for k, e in pairs(v) do
                    if type(k) == "number" and type(e) == "table" and e.kind == "seed" then return true end
                end
            end)
            if ok and hit then ItemDB = v break end
        end
    end
end
local InvModule = tryRequire(findMod("Inventory"))

-- objek inventori milik pemain (punya slots + count)
local inv
if getgc then
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" then
            local ok, hit = pcall(function()
                if rawget(v, "slots") == nil or type(rawget(v, "slots")) ~= "table" then return false end
                if InvModule and getmetatable(v) == InvModule then return true end
                -- cadangan kalau modul Inventory tidak ketemu: ada fungsi count lewat metatable
                local mt = getmetatable(v)
                return type(mt) == "table" and type(rawget(mt, "__index")) == "table"
                    and type(rawget(rawget(mt, "__index"), "count")) == "function"
            end)
            if ok and hit then inv = v break end
        end
    end
else
    log("Executor tidak punya getgc(): inventori tidak bisa dibaca")
end

local function def(id) return ItemDB and ItemDB[id] end
local function nameOf(id) local d = def(id) return (d and d.name) or ("Item #" .. tostring(id)) end

-- aturan sama dengan GGRICH Lite
local function placeable(id)
    local d = def(id)
    if not d then return false end
    if d.kind == "tool" or d.kind == "cloth" or d.kind == "clothes" or d.kind == "consumable" then return false end
    if d.lock or d.area then return false end
    return true
end

local rows = {}
if not ItemDB then log("ItemDB tidak ketemu (struktur game berubah)") end
if not inv then log("Objek inventori tidak ketemu (belum masuk world / struktur game berubah)") end
if inv then
    for i, slot in ipairs(inv.slots) do
        if type(slot) == "table" and slot.id and (slot.n or 0) > 0 then
            rows[#rows + 1] = { slot = i, id = slot.id, n = slot.n, d = def(slot.id) }
        end
    end
    table.sort(rows, function(a, b) return a.id < b.id end)
end

log(("=== ISI TAS (%d item) ==="):format(#rows))
local blocks, seeds = {}, {}
for _, r in ipairs(rows) do
    local d = r.d
    local kind = d and d.kind or "?"
    local flags = {}
    if d then
        if d.solid then flags[#flags + 1] = "solid" end
        if d.seedId then flags[#flags + 1] = "seedId=" .. tostring(d.seedId) end
        if d.lock then flags[#flags + 1] = "lock" end
        if d.area then flags[#flags + 1] = "area" end
        if d.deadly or d.hurts or d.laser then flags[#flags + 1] = "bahaya" end
    end
    local use = ""
    if kind == "seed" then
        use = "SEED (ditanam)"
        seeds[#seeds + 1] = r
    elseif placeable(r.id) then
        use = "BISA place+break"
        blocks[#blocks + 1] = r
    else
        use = "tidak bisa dipakai farm"
    end
    log(("[%d] %-24s x%-4d kind=%-10s %s | %s"):format(r.id, nameOf(r.id), r.n, kind, use, table.concat(flags, ",")))
end

table.sort(blocks, function(a, b) return a.n > b.n end)
log("\n=== BLOCK UNTUK FARM (terbanyak dulu) ===")
for _, r in ipairs(blocks) do log(("[%d] %s x%d"):format(r.id, nameOf(r.id), r.n)) end
log("\n=== SEED ===")
for _, r in ipairs(seeds) do log(("[%d] %s x%d"):format(r.id, nameOf(r.id), r.n)) end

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
