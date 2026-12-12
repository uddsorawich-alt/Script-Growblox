-- GGRICH_Scan: dump struktur game (ReplicatedStorage, GameGui, Remotes, bentuk modul)
-- Jalankan di Delta SAAT sudah masuk world, lalu kirim hasilnya (tersalin ke clipboard
-- kalau executor mendukung, juga disimpan di workspace/GGRICH/scan.txt).
local out = {}
local function log(s) out[#out + 1] = s end

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PG = Players.LocalPlayer:WaitForChild("PlayerGui")

local function tree(inst, depth, maxDepth)
    local pad = string.rep("  ", depth)
    log(("%s%s [%s]"):format(pad, inst.Name, inst.ClassName))
    if depth < maxDepth then
        local kids = inst:GetChildren()
        table.sort(kids, function(a, b) return a.Name < b.Name end)
        for i, c in ipairs(kids) do
            if i > 60 then log(pad .. "  ... +" .. (#kids - 60) .. " lagi") break end
            tree(c, depth + 1, maxDepth)
        end
    end
end

local function shape(v)
    local t = type(v)
    if t ~= "table" then return t end
    local keys, n = {}, 0
    for k, x in pairs(v) do
        n += 1
        if #keys < 25 then keys[#keys + 1] = tostring(k) .. ":" .. type(x) end
    end
    table.sort(keys)
    return ("table(%d) {%s}"):format(n, table.concat(keys, ", "))
end

log("=== ReplicatedStorage ===")
tree(RS, 0, 3)

log("\n=== ModuleScript (bentuk isi) ===")
for _, m in ipairs(RS:GetDescendants()) do
    if m:IsA("ModuleScript") then
        local ok, v = pcall(require, m)
        log(("%s -> %s"):format(m:GetFullName():gsub("^ReplicatedStorage%.", ""), ok and shape(v) or "error"))
    end
end

log("\n=== PlayerGui.GameGui ===")
local gg = PG:FindFirstChild("GameGui")
if gg then
    for _, c in ipairs(gg:GetChildren()) do log(("  %s [%s]"):format(c.Name, c.ClassName)) end
    for _, m in ipairs(gg:GetDescendants()) do
        if m:IsA("ModuleScript") then
            local ok, v = pcall(require, m)
            log(("%s -> %s"):format(m:GetFullName():gsub("^.-GameGui%.", ""), ok and shape(v) or "error"))
        end
    end
else
    log("GameGui tidak ada. Isi PlayerGui:")
    for _, c in ipairs(PG:GetChildren()) do log(("  %s [%s]"):format(c.Name, c.ClassName)) end
end

log("\n=== Lain-lain ===")
log("PlaceId: " .. tostring(game.PlaceId) .. " | GameId: " .. tostring(game.GameId))
for _, svc in ipairs({ "ReplicatedFirst", "StarterPlayer" }) do
    local s = game:FindFirstChild(svc)
    if s then tree(s, 0, 2) end
end

local text = table.concat(out, "\n")
print(text)
pcall(function() if setclipboard then setclipboard(text) end end)
pcall(function()
    if writefile then
        if makefolder and isfolder and not isfolder("GGRICH") then makefolder("GGRICH") end
        writefile("GGRICH/scan.txt", text)
    end
end)
warn("[GGRICH_Scan] selesai: " .. #out .. " baris (clipboard / workspace/GGRICH/scan.txt)")
