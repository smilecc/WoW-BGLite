if BG.IsBlackListPlayer then return end
local AddonName, ns = ...
local L = ns.L
local AddTexture = ns.AddTexture
local SetClassCFF = ns.SetClassCFF
local GetClassRGB = ns.GetClassRGB
local RGB = ns.RGB

BG = BG or {}
BG.AuctionReadiness = BG.AuctionReadiness or {}
local M = BG.AuctionReadiness

M.READY = "ready"
M.ADDON_ONLY = "addon-only"
M.NO_RESPONSE = "no-response"
M.OFFLINE = "offline"
M.REQUEST_COOLDOWN = 15

-- Pure helpers: classify the current roster and bound locally initiated checks.
function M.status(member, addonVersions, auctionVersions)
    if type(member) ~= "table" or type(member.name) ~= "string" or member.name == "" then
        return M.NO_RESPONSE
    end
    if member.online == false then return M.OFFLINE end
    if type(auctionVersions) == "table" and auctionVersions[member.name] then
        return M.READY
    end
    if type(addonVersions) == "table" and addonVersions[member.name] then
        return M.ADDON_ONLY
    end
    return M.NO_RESPONSE
end

function M.summarize(roster, addonVersions, auctionVersions)
    local ready, total = 0, 0
    for _, member in ipairs(roster or {}) do
        if type(member) == "table" and type(member.name) == "string" and member.name ~= "" then
            total = total + 1
            if M.status(member, addonVersions, auctionVersions) == M.READY then
                ready = ready + 1
            end
        end
    end
    return ready, total
end

function M.footerView(isInRaid, roster, addonVersions, auctionVersions)
    if not isInRaid then return { mode = "solo" } end
    local ready, total = M.summarize(roster, addonVersions, auctionVersions)
    return { mode = "raid", ready = ready, total = total }
end

function M.prune(addonVersions, auctionVersions, roster, compatibleAddonVersions)
    local current = {}
    for _, member in ipairs(roster or {}) do
        if type(member) == "table" and type(member.name) == "string" and member.name ~= "" then
            current[member.name] = true
        end
    end
    for name in pairs(addonVersions or {}) do
        if not current[name] then addonVersions[name] = nil end
    end
    for name in pairs(auctionVersions or {}) do
        if not current[name] then auctionVersions[name] = nil end
    end
    for name in pairs(compatibleAddonVersions or {}) do
        if not current[name] then compatibleAddonVersions[name] = nil end
    end
end

function M.requestDelay(state, now, isController)
    if type(state) ~= "table" or type(now) ~= "number" or not isController then return nil end
    local last = state.lastRequestAt
    if type(last) == "number" then
        if now < last then return nil end
        local remaining = M.REQUEST_COOLDOWN - (now - last)
        if remaining > 0 then return remaining end
    end
    return 0
end

function M.takeRequest(state, now, isController)
    if M.requestDelay(state, now, isController) ~= 0 then return false end
    state.lastRequestAt = now
    return true
end

-- Sender validation, reduced from BGNext PlayerIdentity + AuctionSender.
local function normalizePart(value, removeSeparators)
    if type(value) ~= "string" then return nil end
    value = value:match("^%s*(.-)%s*$") or ""
    if removeSeparators then value = value:gsub("[%s%-]", "") end
    value = value:lower()
    if value == "" then return nil end
    return value
end

function M.key(value, localRealm)
    if type(value) ~= "string" or value == "" then return nil end
    local name, realm = value:match("^([^%-]+)%-(.*)$")
    if not name then
        name = value
        realm = localRealm
    end
    name = normalizePart(name, false)
    if not name then return nil end
    return name .. "-" .. (normalizePart(realm, true) or "")
end

function M.same(left, right, localRealm)
    local lk, rk = M.key(left, localRealm), M.key(right, localRealm)
    return lk ~= nil and rk ~= nil and lk == rk
end

function M.isRaidSender(sender, realm, memberNames)
    if M.key(sender, realm) == nil then return false end
    for _, name in ipairs(memberNames or {}) do
        if M.same(sender, name, realm) then return true end
    end
    return false
end

function M.shouldRespondVersion(state, sender, realm, memberNames, now)
    if type(state) ~= "table" or type(now) ~= "number" then return false end
    if not M.isRaidSender(sender, realm, memberNames) then return false end
    local senderCooldown, globalWindow, globalLimit = 30, 10, 3
    local senderKey = M.key(sender, realm)
    local lastResponse = state.bySender and state.bySender[senderKey]
    if lastResponse and now >= lastResponse and now - lastResponse < senderCooldown then return false end
    if type(state.windowStart) ~= "number" or now < state.windowStart or now - state.windowStart >= globalWindow then
        state.windowStart = now
        state.windowCount = 0
    end
    if (state.windowCount or 0) >= globalLimit then return false end
    state.bySender = state.bySender or {}
    state.bySender[senderKey] = now
    state.windowCount = (state.windowCount or 0) + 1
    return true
end

-- Isolated runtime: private version tables only; existing version frames untouched.
local addonVersions = {}
local auctionVersions = {}
M.addonVersions = addonVersions
M.auctionVersions = auctionVersions
local raidMemberNames = {}
local versionResponseState = {}
local readinessRequestState = {}
local pendingRequestGeneration = 0
local lastRosterKey = ""
local rosterGeneration = 0
local frame

local function GetRaidMemberNames()
    local members = {}
    for i = 1, GetNumGroupMembers() do
        local name = GetRaidRosterInfo(i)
        if name and name ~= "" then members[#members + 1] = name end
    end
    return members
end

local function NormalizedRoster()
    local out = {}
    for _, v in ipairs(BG.raidRosterInfo or {}) do
        if type(v) == "table" and type(v.name) == "string" and v.name ~= "" then
            out[#out + 1] = {
                name = BG.GSN and BG.GSN(v.name) or v.name,
                online = v.online,
                rank = v.rank,
                isML = v.isML,
                class = v.class,
            }
        end
    end
    return out
end

local function IsRaidController(manual)
    if manual then
        return (BG.ImMLorLeader and BG.ImMLorLeader() and true) or false
    end
    return (BG.ImML and BG.ImML() and true) or false
end

local function RequestReadiness(manual, scheduleIfLimited)
    if not IsInRaid(1) then return false end
    local now = GetTime()
    local isController = IsRaidController(manual)
    local delay = M.requestDelay(readinessRequestState, now, isController)
    if delay == nil then return false end
    if delay > 0 then
        if scheduleIfLimited then
            pendingRequestGeneration = pendingRequestGeneration + 1
            local generation = pendingRequestGeneration
            BG.After(delay, function()
                if generation ~= pendingRequestGeneration then return end
                RequestReadiness(false, false)
            end)
        end
        return false
    end
    if not M.takeRequest(readinessRequestState, now, isController) then return false end
    pendingRequestGeneration = pendingRequestGeneration + 1
    C_ChatInfo.SendAddonMessage("BiaoGe", "VersionCheck", "RAID")
    C_ChatInfo.SendAddonMessage("BiaoGeAuction", "VersionCheck", "RAID")
    return true
end

local function UpdateReadinessFrame()
    if not frame then return end
    local view = M.footerView(IsInRaid(1), NormalizedRoster(), addonVersions, auctionVersions)
    if view.mode == "solo" then
        wipe(addonVersions)
        wipe(auctionVersions)
        frame.text:SetText(L["团队拍卖：未组团"])
    else
        frame.text:SetFormattedText(L["团队拍卖：已就绪 %s"], view.ready .. "/" .. view.total)
    end
    frame:SetWidth(frame.text:GetWidth() + 10)
end

local function Readiness_OnEnter(self)
    self.isOnEnter = true
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
    GameTooltip:ClearLines()
    GameTooltip:AddLine(L["团队拍卖就绪检查"], 0, 1, 0)
    if not IsInRaid(1) then
        GameTooltip:AddLine(L["进入团队后可检查团员的拍卖兼容状态。"], .6, .6, .6, true)
        GameTooltip:Show()
        return
    end
    GameTooltip:AddLine(L["左键：重新检测（仅团长或拾取负责人）"], 1, 1, 1, true)
    GameTooltip:AddLine(L["未响应不代表未安装，可让团员重载界面后重新检测。"], .6, .6, .6, true)
    GameTooltip:AddLine(" ")
    for _, v in ipairs(NormalizedRoster()) do
        local status = M.status(v, addonVersions, auctionVersions)
        local statusText = L["未响应"]
        local r, g, b = 1, .82, 0
        if status == M.READY then
            statusText = L["已就绪"]
            r, g, b = 0, 1, 0
        elseif status == M.ADDON_ONLY then
            statusText = L["插件已响应，拍卖端未响应"]
            r, g, b = 1, .5, 0
        elseif status == M.OFFLINE then
            statusText = L["离线"]
            r, g, b = .5, .5, .5
        end
        local role = ""
        local y
        if v.rank == 2 then
            role = role .. AddTexture("interface/groupframe/ui-group-leadericon", y)
        elseif v.rank == 1 then
            role = role .. AddTexture("interface/groupframe/ui-group-assistanticon", y)
        end
        if v.isML then
            role = role .. AddTexture("interface/groupframe/ui-group-masterlooter", y)
        end
        local c1, c2, c3 = GetClassRGB(v.name)
        GameTooltip:AddDoubleLine(v.name .. role, statusText, c1, c2, c3, r, g, b)
    end
    GameTooltip:Show()
end

BG.Init(function()
    frame = CreateFrame("Frame", nil, BG.MainFrame)
    frame:SetSize(1, 20)
    if BG.ButtonRaidAuction then
        frame:SetPoint("LEFT", BG.ButtonRaidAuction, "RIGHT", 0, 0)
    else
        frame:SetPoint("BOTTOMLEFT", 10, 2)
    end
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", Readiness_OnEnter)
    frame:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self.isOnEnter = false
    end)
    frame:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" then return end
        RequestReadiness(true, false)
        Readiness_OnEnter(self)
    end)
    frame.text = frame:CreateFontString()
    frame.text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
    frame.text:SetPoint("LEFT")
    frame.text:SetTextColor(RGB(BG.g1))
    M.frame = frame
    UpdateReadinessFrame()

    BG.RegisterEvent("GROUP_ROSTER_UPDATE", function()
        rosterGeneration = rosterGeneration + 1
        local generation = rosterGeneration
        BG.After(1, function()
            if generation ~= rosterGeneration then return end
            if not IsInRaid(1) then
                lastRosterKey = ""
                raidMemberNames = {}
                readinessRequestState.lastRequestAt = nil
                pendingRequestGeneration = pendingRequestGeneration + 1
                UpdateReadinessFrame()
                return
            end
            raidMemberNames = GetRaidMemberNames()
            local names = {}
            for i, name in ipairs(raidMemberNames) do
                names[i] = BG.GSN and BG.GSN(name) or name
            end
            table.sort(names)
            local rosterKey = table.concat(names, "\031")
            local rosterChanged = rosterKey ~= lastRosterKey
            lastRosterKey = rosterKey
            M.prune(addonVersions, auctionVersions, NormalizedRoster())
            if rosterChanged then
                C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                RequestReadiness(false, true)
            end
            UpdateReadinessFrame()
        end)
    end)

    BG.RegisterEvent("CHAT_MSG_ADDON", function(self, event, ...)
        local prefix, msg, distType, rawSender = ...
        if distType ~= "RAID" then return end
        local realm = BG.realmName or ""
        local sender = BG.GSN and BG.GSN(rawSender) or rawSender
        if prefix == "BiaoGe" then
            if msg == "VersionCheck" then
                if M.shouldRespondVersion(versionResponseState, rawSender, realm, raidMemberNames, GetTime()) then
                    C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                end
            elseif strfind(msg, "MyVer") == 1 and M.isRaidSender(rawSender, realm, raidMemberNames) then
                local _, version = strsplit("-", msg)
                addonVersions[sender] = version
                UpdateReadinessFrame()
            end
        elseif prefix == "BiaoGeAuction" then
            local arg1, version = strsplit(",", msg)
            if arg1 == "MyVer" and M.isRaidSender(rawSender, realm, raidMemberNames) then
                auctionVersions[sender] = version
                UpdateReadinessFrame()
            end
        end
    end)

    BG.Init2(function()
        C_Timer.After(3, function()
            if #raidMemberNames == 0 and IsInRaid(1) then
                raidMemberNames = GetRaidMemberNames()
            end
            UpdateReadinessFrame()
            RequestReadiness(false, false)
        end)
    end)
end)

return M
