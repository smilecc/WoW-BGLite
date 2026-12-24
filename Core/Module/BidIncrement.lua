local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return key end })
BG = BG or {}

local M = {}
BG.BidIncrement = M

-- 默认值：无限服 50（当前 100-999 与 1000-1999 两档加价均为 50），其他版本 100。
local function defaultIncrement()
    return BG.IsForever and 50 or 100
end

local function normalize(value)
    if type(value) == "string" then
        if not value:match("^%d+$") then return defaultIncrement() end
        value = tonumber(value)
    end
    if type(value) ~= "number" or value ~= value or value < 1
        or value > 9007199254740991 or value % 1 ~= 0 then
        return defaultIncrement()
    end
    return value
end

function M.read(root)
    local auction = type(root) == "table" and root.Auction
    return normalize(type(auction) == "table" and auction.bidIncrement or nil)
end

-- 合并两段统一改：
--   无限服：同时改加价表“小于1000”与“小于2000”两档（即 100-999 与 1000-1999 金币档）；
--   其他版本：只改“小于2000”一档。
-- 加价幅度与最小加价都写为该值，与 BGNext 行为一致。
function M.apply(root)
    local wa = BGA and BGA.aura_env
    local rows = wa and wa.MiniMoneyTbl
    if type(rows) ~= "table" then return end
    local value = M.read(root)
    for _, row in ipairs(rows) do
        local isTarget = row[1] == 2000 or (BG.IsForever and row[1] == 1000)
        if isTarget then
            row[2], row[3] = value, value
        end
    end
end

function M.save(root, value)
    if type(root) ~= "table" then return end
    root.Auction = type(root.Auction) == "table" and root.Auction or {}
    root.Auction.bidIncrement = normalize(value)
    M.apply(root)
end

-- 供设置面板读取当前值（永远返回合法正整数）
function M.current()
    return M.read(type(BiaoGe) == "table" and BiaoGe or nil)
end

if BG.Init then
    BG.Init(function() M.apply(type(BiaoGe) == "table" and BiaoGe or nil) end)
end

return M
