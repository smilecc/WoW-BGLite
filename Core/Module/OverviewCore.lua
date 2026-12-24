if BG.IsBlackListPlayer then return end
local AddonName, ns = ...
local ZL = BG.zongLan

local LibBG = ns.LibBG
local L = ZL.L
local GetClassColor = ns.GetClassColor

local RR = ns.RR
local NN = ns.NN
local RN = ns.RN
local Size = ns.Size
local RGB = ns.RGB
local RGB_16 = ns.RGB_16
local GetClassRGB = ns.GetClassRGB
local SetClassCFF = ns.SetClassCFF
local GetText_T = ns.GetText_T
local AddTexture = ns.AddTexture
local GetItemID = ns.GetItemID
local Round = ns.Round

local pt = print

local realmID = ZL.realmID

local FBCD = "RaidCD"
local MONEY = "MONEY"

local fontsize = 13
local fontsize2 = 14
local fontsize3 = 15
local fontsize0 = 12
local r, g, b = GetClassRGB(nil, "player")
local dbNames = { "ZongLan", "ZongLanDB" }

local height = 20
local leftOffset = 15
local width_jiange = 5
local line_height = 4

local isNewUI_TitleWidth = 100
local isNewUI_PlayerNameWidth = 90

local roleOverviewAccountFilter

local function GetRoleOverviewAccountNames()
    local tbl = {}
    if ZongLanDB and type(ZongLanDB.accountName) == "table" then
        for accountName, accountDB in pairs(ZongLanDB.accountName) do
            if type(accountName) == "string" and type(accountDB) == "table" then
                tinsert(tbl, accountName)
            end
        end
        sort(tbl)
    end
    return tbl
end

local function IsRoleOverviewAccountPlayer(accountName, realmID, player)
    return not accountName
        or (ZongLanDB and ZongLanDB.accountName
            and ZongLanDB.accountName[accountName]
            and ZongLanDB.accountName[accountName][realmID]
            and ZongLanDB.accountName[accountName][realmID][player])
end

local function IsCurrentRoleOverviewAccount(accountName)
    return accountName and IsRoleOverviewAccountPlayer(accountName, realmID, ZL.myName)
end

local function GetFactionColor(faction, isNewUI, r, g, b)
    if ZongLan.options.roleOverviewShowFaction == 1 then
        if faction == "Alliance" then
            return "|cffADD8E6"
        elseif faction == "Horde" then
            return "|cffFFAAAA"
        end
    end
    if isNewUI then
        return "|cff" .. RGB_16(nil, r, g, b)
    else
        return "|cff808080"
    end
end

local function GetYesPoint(FBCDchoice_table, ii, text_table, n, playerIndex, isNewUI)
    if isNewUI then
        return leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1 + 0.5), -6 - height * (2.5 + ii)
    else
        return (FBCDchoice_table[ii].width + text_table[ii]:GetWidth() / 2), (-16 - height * n)
    end
end

local function ProfessionCDText(info, record)
    return (record.ready and "|cff00ff00" .. READY .. "|r" or ZL.SecondsToTime(record.resettime, true))
        .. AddTexture(info.icon)
end

local function CraftOverviewRecipe(button)
    if InCombatLockdown() then return end
    local info = button.info
    local current = C_TradeSkillUI.GetBaseProfessionInfo()
    if not (ProfessionsFrame and ProfessionsFrame:IsShown() and current and current.professionID == info.skillLineID) then
        OpenProfessionUIToSkillLine(info.skillLineID)
        if not (ProfessionsFrame and ProfessionsFrame:IsShown()) then return end
    end
    C_TradeSkillUI.CraftRecipe(info.spell, 1, {})
end

local function ShowProfessionTip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if button.info.item then
        GameTooltip:SetItemByID(button.info.item)
    else
        GameTooltip:SetSpellByID(button.info.spell)
    end
    if not InCombatLockdown() then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(AddTexture('LEFT') .. L["点击使用"], 1, 0.82, 0)
    end
    GameTooltip:Show()
end

-- 点击置顶时让总览和安全按钮一起上浮；总览仍可独立移动和隐藏。
local professionWindowLayer
if ZL.canClickProfessionCD then
    professionWindowLayer = CreateFrame("Frame", nil, UIParent)
    professionWindowLayer:SetAllPoints(UIParent)
    professionWindowLayer:SetFrameStrata("HIGH")
    professionWindowLayer:SetToplevel(true)
    -- 信号系统会单独检测置顶框体，即使该框体不接收鼠标。
    professionWindowLayer:SetAttribute("ping-top-level-pass-through", true)
    professionWindowLayer:EnableMouse(false)
end

local professionButtons = {}
local function SyncProfessionButton(slot)
    if InCombatLockdown() then return end
    local left, bottom, width, height = slot:GetRect()
    if not left or not bottom then return end

    local info = slot.info
    local button = professionButtons[info]
    if not button then
        button = CreateFrame("Button", nil, professionWindowLayer, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
        button:Hide()
        button.info = info
        button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
        button:SetAttribute("type1", info.action)
        if info.action == "item" then
            button:SetAttribute("item1", "item:" .. info.item)
        else
            button:SetAttribute("spell1", info.spell)
        end
        button:SetAttribute("_onstate-combat", "if newstate == '1' then self:Hide() end")
        RegisterStateDriver(button, "combat", "[combat] 1; 0")
        button:SetScript("OnEnter", ShowProfessionTip)
        button:SetScript("OnLeave", GameTooltip_Hide)
        professionButtons[info] = button
    end

    local scale = slot:GetEffectiveScale() / UIParent:GetEffectiveScale()
    left, bottom, width, height = left * scale, bottom * scale, width * scale, height * scale
    if left ~= button.slotLeft or bottom ~= button.slotBottom then
        button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        button.slotLeft, button.slotBottom = left, bottom
    end
    if width ~= button.slotWidth or height ~= button.slotHeight then
        button:SetSize(width, height)
        button.slotWidth, button.slotHeight = width, height
    end
    local strata, level = slot:GetFrameStrata(), slot:GetFrameLevel() + 1
    if button:GetFrameStrata() ~= strata then button:SetFrameStrata(strata) end
    if button:GetFrameLevel() ~= level then button:SetFrameLevel(level) end
    button.slot = slot
    if not button:IsShown() then button:Show() end
end

local function HideProfessionButton(slot)
    local button = professionButtons[slot.info]
    if button and button.slot == slot and not InCombatLockdown() then button:Hide() end
end

local function DrawProfessionCD(mainFrame, records, x, y, isNewUI, interactive)
    if not interactive then
        local parts = {}
        for profession, record in pairs(records) do
            local info = ZL.professionCDInfo[profession]
            if info and info.icon then tinsert(parts, ProfessionCDText(info, record)) end
        end
        local text = mainFrame:CreateFontString()
        text:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
        text:SetFont(ZL.Font, isNewUI and fontsize0 or fontsize, "OUTLINE")
        text:SetTextColor(1, .82, 0)
        text:SetText(table.concat(parts, isNewUI and "" or " "))
        return
    end
    local width = 0
    local group = CreateFrame("Frame", nil, mainFrame)
    group:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
    for profession, record in pairs(records) do
        local info = ZL.professionCDInfo[profession]
        if info and info.icon then
            local text = group:CreateFontString()
            text:SetFont(ZL.Font, isNewUI and fontsize0 or fontsize, "OUTLINE")
            text:SetTextColor(1, .82, 0)
            text:SetText(ProfessionCDText(info, record))
            local gap = width > 0 and not isNewUI and 3 or 0
            text:SetPoint("LEFT", group, "LEFT", width + gap, 0)
            width = width + gap + text:GetWidth()
            if info.action then
                local slot = CreateFrame("Button", nil, group)
                slot.info = info
                slot:SetPoint("CENTER", text)
                slot:SetSize(text:GetWidth(), height)
                if info.action == "recipe" then
                    slot:SetScript("OnEnter", ShowProfessionTip)
                    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    slot:SetScript("OnClick", CraftOverviewRecipe)
                else
                    slot:SetScript("OnUpdate", SyncProfessionButton)
                    slot:SetScript("OnHide", HideProfessionButton)
                end
            end
        end
    end
    group:SetSize(width, height)
end

local function GetProCDMaxWidth()
    local professionCDStrWidth = 0
    for _, db in pairs(dbNames) do
        if _G[db] and _G[db].tradeSkillCooldown then
            for realmID in pairs(_G[db].tradeSkillCooldown) do
                for player in pairs(_G[db].tradeSkillCooldown[realmID]) do
                    local str = ''
                    for profession, v in pairs(_G[db].tradeSkillCooldown[realmID][player]) do
                        if ZL.professionCDInfo[profession] then
                            local icon = ZL.professionCDInfo[profession].icon
                            if icon then
                                str = str .. (str == '' and '' or ' ') .. ProfessionCDText(ZL.professionCDInfo[profession], v)
                            end
                        end
                    end
                    if str ~= '' then
                        local t = UIParent:CreateFontString()
                        t:SetPoint("TOPLEFT")
                        t:SetFont(ZL.Font, fontsize, "OUTLINE")
                        t:SetText(str)
                        t:Hide()
                        professionCDStrWidth = max(professionCDStrWidth, t:GetWidth() + 10)
                    end
                end
            end
        end
    end
    return professionCDStrWidth
end

-- 检查子账号名称
local function CheckSameName(bt, realmID, player, mainFrame, showAccountName)
    if ZongLanDB and ZongLanDB.accountName then
        ZL.After(0, function()
            local tbl = {}
            for accountName in pairs(ZongLanDB.accountName) do
                for _realmID in pairs(ZongLanDB.accountName[accountName]) do
                    if realmID == _realmID then
                        for _player in pairs(ZongLanDB.accountName[accountName][realmID]) do
                            if player == _player then
                                tinsert(tbl, accountName)
                            end
                        end
                    end
                end
            end
            if showAccountName or #tbl > 1 then
                local isNewUI = ZongLan.options.roleOverviewLayout == "new"
                local str = ""
                for i, accountName in ipairs(tbl) do
                    str = str .. accountName .. (i ~= #tbl and (isNewUI and "\n" or L["，"]) or "")
                end
                local t = bt:CreateFontString()
                t:SetFont(ZL.Font, 11, "OUTLINE")
                if #tbl > 1 then
                    t:SetTextColor(1, 0, 0)
                else
                    t:SetTextColor(1, 1, 1)
                end
                t:SetText(str)
                if ZongLan.options.roleOverviewLayout == "new" then
                    t:SetPoint("BOTTOM", bt, "TOP", 0, 0)
                else
                    t:SetPoint("RIGHT", bt, "LEFT", -15, 0)
                end

                if #tbl > 1 then
                    local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
                    f:SetBackdrop({
                        bgFile = "Interface/ChatFrame/ChatFrameBackground",
                        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
                        edgeSize = 12,
                        insets = { left = 3, right = 3, top = 3, bottom = 3 }
                    })
                    f:SetBackdropColor(0, 0, 0, 0.8)
                    f:SetBackdropBorderColor(1, 0, 0)
                    -- f:SetPoint("BOTTOM", mainFrame, "TOP", 0, -2)
                    f:SetPoint("TOP", mainFrame, "TOP", 0, -2)
                    local t = f:CreateFontString()
                    t:SetFont(ZL.Font, 16, "OUTLINE")
                    t:SetPoint("CENTER")
                    t:SetTextColor(1, 0, 0)
                    t:SetText(L["由于你的部分角色同时存在于多个子战网，导致同步异常。输入该命令查看解决办法：|cffffffff/zle"])
                    f:SetSize(t:GetStringWidth() + 30, t:GetHeight() + 16)
                end
            end
        end)
    end
end
local function CheckBiaoGeAccounts(frame)
    local type = select(5, C_AddOns.GetAddOnInfo("ZongLanDB"))
    if type ~= "MISSING" and not C_AddOns.IsAddOnLoaded("ZongLanDB") then
        local t = frame:CreateFontString()
        t:SetFont(ZL.Font, 15, "OUTLINE")
        t:SetPoint("BOTTOM", frame, "TOP", -0, 0)
        t:SetTextColor(1, 0, 0)
        t:SetText(L["总览DB插件被你禁用了，导致无法显示多战网角色"])
    end
end

local function SetFactionText(f, info, x, y, isNewUI)
    local t = f:CreateFontString()
    t:SetPoint("CENTER", f, "TOPLEFT", x, y)
    if info.standingID == 8 then
        t:SetFont(ZL.Font, fontsize, "OUTLINE")
        t:SetTextColor(0, 1, 0)
        t:SetText(_G["FACTION_STANDING_LABEL" .. info.standingID])
    else
        t:SetFont(ZL.Font, isNewUI and fontsize0 or 9, "OUTLINE")

        local infoText = format("%s%s%s",
            _G["FACTION_STANDING_LABEL" .. info.standingID],
            isNewUI and "/" or "\n",
            info.currentValue)
        t:SetText(infoText)
        if info.standingID == 7 then
            t:SetTextColor(0, .9, 0)
        elseif info.standingID == 6 then
            t:SetTextColor(0, .8, 0)
        elseif info.standingID == 5 then
            t:SetTextColor(0, .7, 0)
        elseif info.standingID == 4 then
            t:SetTextColor(1, .82, 0)
        else
            t:SetTextColor(.51, 0, .02)
        end
    end
end

local itemWidth = 19
local function OnEnter(self)
    GameTooltip:SetOwner(self, ZL.ButtonIsInRight(self) and "ANCHOR_LEFT" or "ANCHOR_RIGHT", 0, 0)
    GameTooltip:ClearLines()
    if self.link then
        GameTooltip:SetHyperlink(self.link)
    else
        GameTooltip:SetItemByID(self.itemID)
    end
    if not self.ds then
        local tex = self:CreateTexture()
        tex:SetAllPoints()
        tex:SetColorTexture(1, 1, 1, .2)
        self.ds = tex
    end
    self.ds:Show()
end
local function OnLeave(self)
    GameTooltip:Hide()
    if self.ds then
        self.ds:Hide()
    end
end
local function CreateItem(t_paizi, i, v, isNewUI, host)
    local itemID = v.id
    local count = v.count
    Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
        local name, link, quality, level, _, _, _, stackCount, EquipLoc, Texture,
        _, typeID, subclassID, bindType = GetItemInfo(itemID)
        local f = CreateFrame("Frame", nil, host, "BackdropTemplate")
        f:SetSize(itemWidth, itemWidth)
        f:SetPoint("RIGHT", t_paizi, "RIGHT", -(itemWidth + 1) * (i - 1), isNewUI and 0 or 1)
        f.itemID = itemID
        local tex = f:CreateTexture(nil, "BACKGROUND")
        tex:SetAllPoints()
        tex:SetTexture(Texture)
        tex:SetTexCoord(unpack(ZL.iconTexCoord))
        if stackCount > 1 then
            f.count = f:CreateFontString()
            f.count:SetFont(ZL.Font, 9, "OUTLINE")
            f.count:SetPoint("BOTTOMRIGHT", 1, 0)
            f.count:SetText(count)
        else
            if count > 1 then
                f.count = f:CreateFontString()
                f.count:SetFont(ZL.Font, 9, "OUTLINE")
                f.count:SetPoint("TOPRIGHT", 1, 0)
                f.count:SetText(count)
            end
            f.iLevel = f:CreateFontString()
            f.iLevel:SetFont(ZL.Font, 8, "OUTLINE")
            f.iLevel:SetPoint("BOTTOM", 1, 0)
            f.iLevel:SetText(level)
        end
        f:SetScript("OnEnter", OnEnter)
        f:SetScript("OnLeave", OnLeave)
    end)
end
local function GetCustomItems(realmID, player, isAccounts, configuredItems)
    local items = {}
    local playerBag
    if ZL.IsMe(realmID, player) and not isAccounts then
        for _, info in ipairs(configuredItems) do
            local itemID = tonumber(info.id)
            local count = itemID and GetItemCount(itemID, true)
            if count and count > 0 then
                tinsert(items, {
                    id = itemID,
                    count = count,
                })
            end
        end
        return items
    end

    local db = isAccounts and ZongLanDB or ZongLan
    playerBag = db and db.bag and db.bag[realmID] and db.bag[realmID][player]
    if not playerBag or not ZL.GetItemBagCount then
        return nil
    end
    for _, info in ipairs(configuredItems) do
        local itemID = tonumber(info.id)
        local count = itemID and ZL.GetItemBagCount(playerBag, itemID)
        if count and count > 0 then
            tinsert(items, {
                id = itemID,
                count = count,
            })
        end
    end
    return items
end
local trinketSlots = { "13", "14" }
local weaponSlots = { "16", "17" }
local hunterWeaponSlots = { "16", "17", "18" }
local function GetOtherEquipSlots()
    local slots = {}
    local choices = ZongLan.options.roleOverviewOtherEquipSlots
    for _, equipInfo in ipairs(ZL.RoleOverviewOtherEquipSlots or {}) do
        if choices and choices[equipInfo.id] == 1 then
            for _, slotInfo in ipairs(equipInfo.slots) do
                tinsert(slots, slotInfo.id)
            end
        end
    end
    return slots
end
local function GetEmptyEquipTexture(slot)
    for _, equipInfo in ipairs(ZL.RoleOverviewOtherEquipSlots or {}) do
        for _, slotInfo in ipairs(equipInfo.slots) do
            if slotInfo.id == slot then
                return select(2, GetInventorySlotInfo(slotInfo.name))
            end
        end
    end
end
local function GetEquipSlots(id, class)
    if id == "weapons" then
        if not ZL.verOver4 then
            return hunterWeaponSlots
        end
        return weaponSlots
    elseif id == "otherEquips" then
        return GetOtherEquipSlots()
    end
    return trinketSlots
end
local function GetEquipCount(equip, slots)
    local count = 0
    for _, slot in ipairs(slots) do
        local info = equip and equip[slot]
        if info and info.link then
            count = count + 1
        end
    end
    return count
end
local function CreateEquips(t_paizi, equip, id, class, isNewUI, host)
    local slots = GetEquipSlots(id, class)
    local showEmpty = id == "otherEquips"
    local count = showEmpty and #slots or GetEquipCount(equip, slots)
    t_paizi:SetWidth(count > 0 and (itemWidth * count + count - 1) or 0)
    local index = 0
    for _, slot in ipairs(slots) do
        local info = equip and equip[slot]
        if (info and info.link) or showEmpty then
            index = index + 1
            local f = CreateFrame("Frame", nil, host, "BackdropTemplate")
            f:SetSize(itemWidth, itemWidth)
            f:SetPoint("LEFT", t_paizi, "LEFT", (index - 1) * (itemWidth + 1), isNewUI and 0 or 1)

            local tex = f:CreateTexture(nil, "BACKGROUND")
            tex:SetAllPoints()
            if info and info.link then
                f:EnableMouse(true)
                f.link = info.link
                tex:SetTexture(select(5, GetItemInfoInstant(info.link)))
            else
                tex:SetTexture(GetEmptyEquipTexture(slot))
                tex:SetDesaturated(true)
                tex:SetVertexColor(.6, .6, .6)
            end
            tex:SetTexCoord(unpack(ZL.iconTexCoord))

            if info and info.link then
                local level = f:CreateFontString()
                level:SetFont(ZL.Font, 8, "OUTLINE")
                level:SetPoint("BOTTOM", 1, 0)
                level:SetText(info.level or "")

                f:SetScript("OnEnter", OnEnter)
                f:SetScript("OnLeave", OnLeave)
            end
        end
    end
end
local function SetEquipFrameFuc(bt, isAccounts, realmID, player, colorplayer, level, class, iLevel, showAllServer)
    local r, g, b = GetClassColor(class)
    local tex = bt:CreateTexture()
    tex:SetPoint("CENTER")
    tex:SetSize(bt.width + 20, bt:GetHeight() - 5)
    tex:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
    tex:SetVertexColor(r, g, b)
    bt:SetHighlightTexture(tex)
    ZL.OnEnterDelay(bt, function(self)
        local f = ZL.equipFrame
        if not (f and f:IsVisible()) then
            ZL.ShowEquipFrame(nil, bt, isAccounts, realmID, player, colorplayer, level, class, iLevel, nil, nil, nil, showAllServer)
        end
    end, ZL.itemOnEnterDelay)
    ZL.OnLeaveDelay(bt, function(self)
        if ZL.equipFrame and not ZL.equipFrame.click then
            ZL.equipFrame:Hide()
        end
        GameTooltip:Hide()
    end)
    bt:SetScript("OnClick", function(self)
        ZL.ShowEquipFrame(true, bt, isAccounts, realmID, player, colorplayer, level, class, iLevel, nil, nil, nil, showAllServer)
    end)
end

function ZL.RoleOverviewShowAllServer()
    local isShiftKeyDown = IsShiftKeyDown()
    if ZongLan.options.roleOverviewDefaultShow == "one" and isShiftKeyDown then
        return true
    end
    if ZongLan.options.roleOverviewDefaultShow == "all" and not isShiftKeyDown then
        return true
    end
end

function ZL.SortRoleOverview(newTbl)
    local isCustom = ZongLan.options["roleOverviewSort1"] == "custom"
    local showAllServer = ZL.RoleOverviewShowAllServer()
    local customRanks = {}
    if isCustom and ZongLan.RoleOverviewSort then
        for sortRealmID, realmSortDB in pairs(ZongLan.RoleOverviewSort) do
            if type(realmSortDB) == "table" then
                customRanks[sortRealmID] = {}
                for i, info in ipairs(realmSortDB) do
                    customRanks[sortRealmID][info.player] = i
                end
            end
        end
    end
    local sortKeys = isCustom and { "iLevel", "class", "player" }
        or { strsplit("-", ZongLan.options["roleOverviewSort1"]) }
    local originalIndex = {}
    for i, info in ipairs(newTbl) do
        originalIndex[info] = i
    end

    sort(newTbl, function(a, b)
        if a == b then return false end
        if not a then return false end
        if not b then return true end
        if showAllServer then
            local a_val = a.realmID
            local b_val = b.realmID
            if a_val ~= b_val then
                if a_val == realmID then
                    return true
                elseif b_val == realmID then
                    return false
                end
                if a_val == nil then return false end
                if b_val == nil then return true end
                return a_val > b_val
            end
        end

        if isCustom then
            local aRank = customRanks[a.realmID] and customRanks[a.realmID][a.player] or math.huge
            local bRank = customRanks[b.realmID] and customRanks[b.realmID][b.player] or math.huge
            if aRank ~= bRank then
                return aRank < bRank
            end
        end

        for _, key in ipairs(sortKeys) do
            local aValue = a[key]
            local bValue = b[key]
            if aValue ~= bValue then
                if aValue == nil then return false end
                if bValue == nil then return true end
                return aValue > bValue
            end
        end

        return originalIndex[a] < originalIndex[b]
    end)
    return newTbl
end

local function FormatTitanRealmName(realmName)
    if ZL.IsTitan then
        -- local a = realmName:find(" - ", 1, true)
        -- if a then
        --     realmName = realmName:sub(1, a - 1)
        -- end
        if realmName:find("时光III") then
            return "时光III"
        elseif realmName:find("时光II") then
            return "时光II"
        elseif realmName:find("时光IV") then
            return "时光IV"
        elseif realmName:find("时光VI") then
            return "时光VI"
        elseif realmName:find("时光V") then
            return "时光V"
        end
    elseif ZL.IsForever then
        if realmName:find("PvP") then
            return "PvP"
        elseif realmName:find("PvE") then
            return "PvE"
        elseif realmName:find("RP") then
            return "RP"
        end
    end
    return realmName
end
local function GetCount(db, id, _type)
    local count
    local v = db[id]
    if _type == "skill" then -- 专业点数
        local v = db[_type]  -- 这个才是skill数据库
        if v then
            local isNewUI = ZongLan.options.roleOverviewLayout == "new"
            if id == 0 then -- 如果是主专业
                local text = ""
                local tbl = {}
                for _id, info in pairs(v) do
                    if info.isMain and v[_id] then
                        tinsert(tbl, {
                            id = _id,
                            text = v[_id].level .. (isNewUI and "" or " ") .. AddTexture(info.icon)
                        })
                    end
                end
                if next(tbl) then
                    sort(tbl, function(a, b)
                        return a.id < b.id
                    end)
                    for i, v in ipairs(tbl) do
                        text = text .. (text == "" and "" or (isNewUI and "" or " ")) .. v.text
                    end
                    count = text
                else
                    count = L["未学"]
                end
            elseif v[id] then
                count = v[id].level
            else
                count = L["未学"]
            end
        else
            count = UNKNOWN
        end
    elseif _type == "pvpRank" then
        count = type(v) == "table" and v.level and format(L["%d级"], v.level) or UNKNOWN
    elseif type(v) == "table" then -- 牌子/物品
        if v.isNotKnow then
            count = UNKNOWN
        elseif id == "xp" then
            count = v.perNow .. "%" -- 经验
        else
            count = tonumber(v.count) or 0
        end
    else
        count = tonumber(v) or 0 -- 金币
    end
    return count
end

local moneyMeasure
local function GetMoneyColumnWidth(info, players, totals, isNewUI)
    if not moneyMeasure then
        moneyMeasure = UIParent:CreateFontString()
        moneyMeasure:Hide()
    end
    moneyMeasure:SetFont(ZL.Font, fontsize, "OUTLINE")
    moneyMeasure:SetText(isNewUI and "" or (info.name2 or info.name))
    local width = moneyMeasure:GetStringWidth()
    local icon = " " .. AddTexture(info.tex)
    local suffix = isNewUI and "" or icon
    for _, player in ipairs(players) do
        local amount = GetCount(player.tbl, info.id, info.type)
        moneyMeasure:SetText(ZL.FormatNumber(amount, 0) .. suffix)
        width = max(width, moneyMeasure:GetStringWidth())
    end
    if next(players) then
        moneyMeasure:SetText(ZL.FormatNumber(GetCount(totals, info.id, info.type), 0) .. icon)
        width = max(width, moneyMeasure:GetStringWidth())
    end
    return math.ceil(width) + 15
end

-- 获取团本CD数据
local GetRaidCDdb
do
    local function _AddDB(newTbl, db, realmID, isAccounts, accountName, includeLocal)
        if db[FBCD][realmID] then
            for player, v in pairs(db[FBCD][realmID]) do
                if (not isAccounts or IsRoleOverviewAccountPlayer(accountName, realmID, player))
                    and (not isAccounts or not includeLocal or not (ZongLan[FBCD][realmID] and ZongLan[FBCD][realmID][player])) then
                    local level = db.playerInfo[realmID] and db.playerInfo[realmID][player] and db.playerInfo[realmID][player].level
                    if level and level >= ZongLan.options["roleOverviewNotShowLevel"]
                        and (ZongLan.options.roleOverviewLayout == 'left_right' or level >= ZL.fullLevel_RoleOverview) then
                        local class = db.playerInfo[realmID][player].class
                        local iLevel = db.playerInfo[realmID][player].iLevel or (db.PlayerItemsLevel and db.PlayerItemsLevel[realmID] and db.PlayerItemsLevel[realmID][player])
                        local talent = db.playerInfo[realmID][player].talent
                        if class and iLevel and iLevel >= ZongLan.options["roleOverviewNotShowiLevel"] then
                            local faction = db.playerInfo[realmID][player].faction
                            local colorplayer = "|c" .. select(4, GetClassColor(class)) .. player .. (isAccounts and "*" or "") .. "|r"
                            tinsert(newTbl, {
                                player = player,
                                colorplayer = colorplayer,
                                class = class,
                                iLevel = iLevel,
                                level = level,
                                talent = talent,
                                faction = faction,
                                realmID = realmID,
                                realmName = (db.realmName and db.realmName[realmID]) or ZongLan.realmName[realmID] or realmID,
                                isAccounts = isAccounts,
                                tbl = ZL.Copy(v)
                            })
                        end
                    end
                end
            end
        end
    end
    local function AddDB(db, newTbl, showAllServer, isAccounts, accountName, includeLocal)
        if db and db[FBCD] then
            if showAllServer then
                for realmID, v in pairs(db[FBCD]) do
                    if type(realmID) == "number" and type(v) == "table" then
                        _AddDB(newTbl, db, realmID, isAccounts, accountName, includeLocal)
                    end
                end
            else
                _AddDB(newTbl, db, realmID, isAccounts, accountName, includeLocal)
            end
        end
    end
    function GetRaidCDdb(showAllServer, accountName)
        local newTbl = {}
        local onlyLocal = IsAltKeyDown()
        local selectedLocal = IsCurrentRoleOverviewAccount(accountName)
        local includeLocal = onlyLocal or not accountName or selectedLocal
        if includeLocal then
            AddDB(ZongLan, newTbl, showAllServer)
        end
        if not onlyLocal and not selectedLocal then
            AddDB(ZongLanDB, newTbl, showAllServer, true, accountName, includeLocal)
        end
        return newTbl
    end
end

-- 获取货币数据
local GetMoneydb
do
    local function _DefaultDB(db, realmID, copyTbl, MONEYchoice_table, accountName)
        if db[MONEY][realmID] then
            copyTbl[realmID] = copyTbl[realmID] or {}
            for player, vv in pairs(db[MONEY][realmID]) do
                if IsRoleOverviewAccountPlayer(accountName, realmID, player) then
                    copyTbl[realmID][player] = ZL.Copy(vv)
                    for i, v in ipairs(MONEYchoice_table) do
                        if (not v.type or v.type == "currency") and not copyTbl[realmID][player][v.id] then -- 牌子，给空值设为0，主要是为了填补一些旧角色缺少某些新数据
                            copyTbl[realmID][player][v.id] = {
                                count = 0,
                                tex = ZL.verLess2 and v.tex or C_CurrencyInfo.GetCurrencyInfo(v.id).iconFileID,
                                isNotKnow = true
                            }
                        elseif v.type == "money" and not copyTbl[realmID][player][v.id] then -- 金币
                            copyTbl[realmID][player][v.id] = 0
                        elseif v.type == "item" and not copyTbl[realmID][player][v.id] then  -- 物品
                            copyTbl[realmID][player][v.id] = {
                                count = 0,
                                tex = select(5, GetItemInfoInstant(v.id)),
                                isNotKnow = true
                            }
                        elseif v.type == "xp" and not copyTbl[realmID][player][v.id] then -- 双倍经验                                      -- 物品
                            copyTbl[realmID][player][v.id] = {
                                count = 0,
                                tex = v.tex,
                                isNotKnow = true
                            }
                        end
                    end
                    if not copyTbl[realmID][player].player then
                        copyTbl[realmID][player].player = player
                    end
                    if not copyTbl[realmID][player].colorplayer then
                        copyTbl[realmID][player].colorplayer = ZL.STC_dis(player)
                    end
                end
            end
        end
    end
    local function DefaultDB(db, copyTbl, showAllServer, MONEYchoice_table, accountName)
        if db and db[MONEY] then
            if showAllServer then
                for realmID, v in pairs(db[MONEY]) do
                    if type(realmID) == "number" and type(v) == "table" then
                        _DefaultDB(db, realmID, copyTbl, MONEYchoice_table, accountName)
                    end
                end
            else
                _DefaultDB(db, realmID, copyTbl, MONEYchoice_table, accountName)
            end
        end
    end

    local function AddDB(db, newTbl, copyTbl, isAccounts, includeLocal)
        for realmID in pairs(copyTbl) do
            for player, v in pairs(copyTbl[realmID]) do
                if not isAccounts or not includeLocal or not (ZongLan[MONEY][realmID] and ZongLan[MONEY][realmID][player]) then
                    local level = db.playerInfo[realmID] and db.playerInfo[realmID][player] and db.playerInfo[realmID][player].level
                    if (level and level >= ZongLan.options["roleOverviewNotShowLevel"]) then
                        local class = db.playerInfo[realmID][player].class
                        local talent = db.playerInfo[realmID][player].talent
                        local iLevel = db.playerInfo[realmID][player].iLevel or (db.PlayerItemsLevel and db.PlayerItemsLevel[realmID] and db.PlayerItemsLevel[realmID][player])
                        if class and iLevel and iLevel >= ZongLan.options["roleOverviewNotShowiLevel"] then
                            local faction = db.playerInfo[realmID][player].faction
                            local colorplayer = "|c" .. select(4, GetClassColor(class)) .. player .. (isAccounts and "*" or "")
                            tinsert(newTbl, {
                                player = player,
                                colorplayer = colorplayer,
                                class = class,
                                iLevel = iLevel,
                                level = level,
                                talent = talent,
                                faction = faction,
                                realmID = realmID,
                                realmName = (db.realmName and db.realmName[realmID]) or ZongLan.realmName[realmID] or realmID,
                                isAccounts = isAccounts,
                                tbl = v,
                                equip = db.equip and db.equip[realmID] and db.equip[realmID][player],
                            })
                        end
                    end
                end
            end
        end
    end
    function GetMoneydb(showAllServer, MONEYchoice_table, accountName)
        local newTbl = {}
        local copyTbl = {} -- 用于复制数据
        local onlyLocal = IsAltKeyDown()
        local selectedLocal = IsCurrentRoleOverviewAccount(accountName)
        local includeLocal = onlyLocal or not accountName or selectedLocal
        if includeLocal then
            DefaultDB(ZongLan, copyTbl, showAllServer, MONEYchoice_table)
        end
        if not onlyLocal and not selectedLocal then
            DefaultDB(ZongLanDB, copyTbl, showAllServer, MONEYchoice_table, accountName)
        end
        if includeLocal then
            AddDB(ZongLan, newTbl, copyTbl)
        end
        if not onlyLocal and not selectedLocal then
            AddDB(ZongLanDB, newTbl, copyTbl, true, includeLocal)
        end

        -- 计算合计
        local sum = {}
        for ii in ipairs(newTbl) do
            local pz = newTbl[ii].tbl
            for _, info in ipairs(MONEYchoice_table) do
                if info.type ~= "title" and info.type ~= "equip" and info.type ~= "pvpRank" then
                    local id = info.id
                    sum[id] = sum[id] or 0
                    sum[id] = sum[id] + (tonumber(GetCount(pz, id, info.type)) or 0)
                end
            end
        end
        return newTbl, sum
    end
end

local function AddLine(mainFrame, offsetH, isNewUI, h, r, g, b, a)
    h = h or 1
    r = r or .5
    g = g or .5
    b = b or .5
    a = a or (isNewUI and .5 or 1)
    local l = mainFrame:CreateLine()
    l:SetStartPoint("TOPLEFT", 4, offsetH)
    l:SetEndPoint("TOPRIGHT", -4, offsetH)
    l:SetThickness(h)
    l:SetColorTexture(r, g, b, a)
end

local function AddBar(mainFrame, n, color, offset)
    offset = offset or 0
    local tex = mainFrame:CreateTexture()
    tex:SetPoint("TOPLEFT", 4, -6 - offset - height * n)
    tex:SetPoint("BOTTOMRIGHT", mainFrame, "TOPRIGHT", -4, -6 + offset - height * (n + 1))
    if color then
        tex:SetColorTexture(unpack(color))
    else
        tex:SetColorTexture(1, 1, 1, 0.13)
    end
end

local function AddBarOrLine(mainFrame, realmID, player, n, DB, playerIndex, v, isNewUI, isMoney)
    if ZL.IsMe(realmID, player) and not (ZongLan.options.roleOverviewLayout == "left_right" and isMoney) then
        if ZongLan.options.roleOverviewblackWhite == 1 then
            AddBar(mainFrame, n, { r, g, b, .4 })
        else
            AddBar(mainFrame, n, { r, g, b, .4 }, 1)
        end
    else
        if ZongLan.options.roleOverviewblackWhite == 1 and
            not (ZongLan.options.roleOverviewLayout == "left_right" and isMoney) then
            mainFrame.titleIndex = (mainFrame.titleIndex or 0) + 1
            if mainFrame.titleIndex % 2 == 0 then
                AddBar(mainFrame, n)
            end
        end
    end

    n = n + 1
    if ZongLan.options.roleOverviewblackWhite ~= 1 then
        local _r, _g, _b, h
        if DB[playerIndex + 1] and DB[playerIndex + 1].realmID ~= v.realmID then
            _r, _g, _b, h = 1, 1, 1, 1.5
        else
            _r, _g, _b, h = .5, .5, .5, 1
        end
        AddLine(mainFrame, -6 - height * n, isNewUI, h, _r, _g, _b)
    end
    return n
end

local function CreateRaidCDTitle(mainFrame, FBCDchoice_table, n, FBCDwidth, text_table, isNewUI, professionCDStrWidth)
    local lastwidth = leftOffset
    if isNewUI then
        n = n + 1
        AddLine(mainFrame, -6 - height * n, isNewUI)
    end
    for i, v in ipairs(FBCDchoice_table) do
        local diff = ZL.GetDiffShortName(v.diff) or ""
        local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
        local t = f:CreateFontString()
        t:SetFont(ZL.Font, fontsize, "OUTLINE")
        t:SetPoint("CENTER")
        t:SetText("|cff" .. v.color .. diff .. (v.name3 or v.name2 or v.name):gsub("sod", "") .. RR)
        local textWidth = t:GetWidth()
        if v.name == 'professionCD' then
            textWidth = max(textWidth, professionCDStrWidth)
            t:SetWidth(textWidth)
        end
        if isNewUI then
            f:SetPoint("TOPLEFT", leftOffset, -6 - height * n)
            f:SetSize(isNewUI_TitleWidth, height)
            t:SetWidth(f:GetWidth())
            t:SetJustifyH("LEFT")
            t:SetWordWrap(false)
        else
            f:SetPoint("TOPLEFT", lastwidth, -7 - height * n)
            f:SetSize(textWidth, height)
        end
        local width = FBCDchoice_table[i].width or textWidth
        FBCDchoice_table[i].width = lastwidth
        lastwidth = lastwidth + width_jiange
        lastwidth = lastwidth + width
        FBCDwidth = lastwidth + leftOffset
        tinsert(text_table, t)
        if isNewUI then
            mainFrame.titleIndex = (mainFrame.titleIndex or 0) + 1
            if mainFrame.titleIndex % 2 == 0 then
                AddBar(mainFrame, n)
            end
            n = n + 1
        else

        end
    end
    return n, FBCDwidth
end
local function CreateMoneyTitle(mainFrame, MONEYchoice_table, n, isNewUI, FBCDwidth)
    local last
    for i, v in ipairs(MONEYchoice_table) do
        local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
        local t = f:CreateFontString()
        t:SetFont(ZL.Font, fontsize, "OUTLINE")
        t:SetPoint("LEFT")
        if not isNewUI and i == 1 and ZongLan.options.roleOverviewLayout == "left_right" then
            t:SetText("")
        else
            t:SetText((isNewUI and v.tex ~= "" and AddTexture(v.tex) or "") .. (v.name2 or v.name))
        end
        t:SetTextColor(RGB(v.color))
        t:SetWordWrap(false)
        if isNewUI then
            f:SetPoint("TOPLEFT", leftOffset, -6 - height * n)
            f:SetSize(isNewUI_TitleWidth, height)
            t:SetJustifyH("LEFT")
        else
            if i == 1 and ZongLan.options.roleOverviewLayout == "left_right" then
                f:SetSize(1, height)
            else
                f:SetSize(MONEYchoice_table[i].width - 10, height)
            end
            if i == 1 then
                if ZongLan.options.roleOverviewLayout == "left_right" then
                    f:SetPoint("TOPLEFT", FBCDwidth, -7 - height * n)
                else
                    f:SetPoint("TOPLEFT", leftOffset, -7 - height * n)
                end
                t:SetJustifyH("LEFT")
            else
                local width
                if i == 2 then
                    width = MONEYchoice_table[i - 1].width + MONEYchoice_table[i].width
                    f:SetPoint("TOPRIGHT", last, "TOPLEFT", width, 0)
                else
                    width = MONEYchoice_table[i].width
                    f:SetPoint("TOPRIGHT", last, "TOPRIGHT", width, 0)
                end
                t:SetJustifyH("RIGHT")
            end
        end
        t:SetWidth(f:GetWidth())
        last = f
        if isNewUI then
            mainFrame.titleIndex = (mainFrame.titleIndex or 0) + 1
            if mainFrame.titleIndex % 2 == 0 then
                AddBar(mainFrame, n)
            end
            n = n + 1
        end
    end
    return n
end

local function AddUseTips(mainFrame)
    local accountsText = ""
    if ZongLanDB then
        accountsText = L["，长按ALT仅显示本账号角色"]
    end
    local tipsText
    if ZongLan.options.roleOverviewDefaultShow == "one" then
        tipsText = L["|cff808080左键固定显示，长按SHIFT显示全服务器角色%s|r"]
    else
        tipsText = L["|cff808080左键固定显示，长按SHIFT显示当前服务器角色%s|r"]
    end
    local t = mainFrame:CreateFontString()
    t:SetPoint('TOP', mainFrame, 'BOTTOM', 0, -0)
    t:SetFont(ZL.Font, 13, "OUTLINE")
    t:SetText(tipsText:format(accountsText))
end

local function IsFrameOutsideScreen(frame)
    local left, right = frame:GetLeft(), frame:GetRight()
    local top, bottom = frame:GetTop(), frame:GetBottom()
    if not (left and right and top and bottom) then
        return false
    end

    local visibleMargin = 100
    return right < visibleMargin
        or left > UIParent:GetWidth() - visibleMargin
        or top < visibleMargin
        or bottom > UIParent:GetHeight() - visibleMargin
end

function ZL.RefreshFBCDFrame()
    if ZL.FBCDFrame and ZL.FBCDFrame:IsVisible() then
        ZL.SetFBCD(nil, nil, true, true)
    end
    -- 内嵌总览视图（设置→总览视图）打开时同步重建
    if ZL.RebuildEmbeddedOverview and ZL.FBCDFrameEmbedded and ZL.FBCDFrameEmbedded:IsVisible() then
        ZL.RebuildEmbeddedOverview()
    end
end

function ZL.AddRoleOverviewNote(realmID, realmName, player, colorplayer, note)
    note = note or ""
    local popupName = "BiaoGe_AddRoleOverviewNote"
    if not StaticPopupDialogs[popupName] then
        StaticPopupDialogs[popupName] = {
            text = L["正在修改%s|r的备注"],
            button1 = L["是"],
            button2 = L["否"],
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            hasEditBox = true,
            editBoxWidth = 230,
            OnShow = function(self, currentNote)
                local edit = self.EditBox or self.editBox
                edit:SetFocus()
                edit:SetText(currentNote)
                edit:HighlightText()
            end,
            EditBoxOnEnterPressed = function(self)
                self:GetParent():GetButton1():Click()
            end,
            EditBoxOnEscapePressed = function(self)
                self:GetParent():Hide()
            end,
        }
    end
    StaticPopupDialogs[popupName].OnAccept = function(self)
        local edit = self.EditBox or self.editBox
        ZongLan.roleOverviewNote = ZongLan.roleOverviewNote or {}
        ZongLan.roleOverviewNote[realmID] = ZongLan.roleOverviewNote[realmID] or {}
        ZongLan.roleOverviewNote[realmID][player] = edit:GetText()
        ZL.SetFBCD(nil, nil, true, true)
    end
    StaticPopup_Show(popupName, realmName .. colorplayer, nil, note)
end

-- 角色总览UI
-- container：可选。传入时以内嵌模式渲染（父框架为 container、不写 ZL.FBCDFrame、不建浮窗部件），
-- 用于设置面板「总览视图」子页签；不传时保持原有浮动窗口行为。
function ZL.SetFBCD(self, position, click, refresh, container)
    local frameName
    if click then
        if container then
            -- 内嵌模式：收起上一次的内嵌表格，不影响总览浮动窗口（ZL.FBCDFrame）
            if ZL.FBCDFrameEmbedded then
                ZL.FBCDFrameEmbedded:Hide()
                ZL.FBCDFrameEmbedded = nil
            end
        else
            if ZL.FBCDFrame then
                if ZL.FBCDFrame.click and ZL.FBCDFrame:IsVisible() and not refresh then
                    ZL.FBCDFrame:Hide()
                    return
                end
                ZL.FBCDFrame:Hide()
            end
        end
        frameName = ("BGFBCDFrame" .. GetTime()):gsub("%.", "")
    else
        if ZL.FBCDFrame and ZL.FBCDFrame.click and ZL.FBCDFrame:IsVisible() then
            return
        end
    end
    ZL.UpdateFBCD()
    ZL.UpdateXP()
    if ZL.UpdateBuffCD then
        ZL.UpdateBuffCD()
    end
    local yes = true
    local showNote
    local showAllServer = ZL.RoleOverviewShowAllServer()
    local showAccountName = (not click or refresh) and IsControlKeyDown()
    local isNewUI = ZongLan.options.roleOverviewLayout == "new"
    local customItems = ZongLan.options.roleOverviewCustomItems
    local showCustomItems = ZongLan.options.roleOverviewShowCustomItem == 1
        and type(customItems) == "table" and #customItems > 0
    isNewUI_PlayerNameWidth = 90
    if isNewUI and ZongLan.options.roleOverviewShowOtherEquip == 1 then
        local count = #GetOtherEquipSlots()
        if count > 0 then
            isNewUI_PlayerNameWidth = max(isNewUI_PlayerNameWidth, (itemWidth + 1) * count + 15)
        end
    end
    local chengpiIndex, professionCDIndex
    local accountNames
    local accountFilter
    if click and C_AddOns.IsAddOnLoaded("ZongLanDB") then
        accountNames = GetRoleOverviewAccountNames()
        if roleOverviewAccountFilter then
            local hasAccount
            for _, accountName in ipairs(accountNames) do
                if accountName == roleOverviewAccountFilter then
                    hasAccount = true
                    break
                end
            end
            if not hasAccount then
                roleOverviewAccountFilter = nil
            end
        end
        accountFilter = roleOverviewAccountFilter
    end
    local hasAccountDropDown = click and accountNames and #accountNames > 0

    local FBCDchoice_table = {}
    local MONEYchoice_table = {}
    -- 根据你选择的副本，生成table
    for i, v in ipairs(ZL.FBCDall_table) do
        for choicefbname, yes in pairs(ZongLan.FBCDchoice) do
            if v.name == choicefbname then
                if not (v.name == "holiday" and not ZL.hasHoliday) and not v.name:find('^ignore') then
                    v.width = nil
                    tinsert(FBCDchoice_table, v)
                end
            end
        end
    end
    tinsert(FBCDchoice_table, 1, {
        name = isNewUI and L["装等/等级"] or L["角色"] .. " " .. ZL.STC_dis(L["(装等)"]),
        type = "title",
        color = "FFFFFF",
        width = (showAllServer and 200 or 140) + (yes and 20 or 0),
    })

    if ZongLan.options.roleOverviewShowNote == 1 then
        showNote = true
        tinsert(FBCDchoice_table, 2, {
            name = L["备注"],
            type = "title",
            color = "FFFFFF",
            width = ZongLan.options.roleOverviewShowNote_width,
        })
    end
    if ZL.IsMOP then
        for ii, vv in ipairs(FBCDchoice_table) do
            if vv.name == 'chengpi' then
                chengpiIndex = ii
            end
        end
    end
    for ii, vv in ipairs(FBCDchoice_table) do
        if vv.name == 'professionCD' then
            professionCDIndex = ii
        end
    end

    -- 根据你选择的专业技能，生成table
    if ZL.SKILLall_table then
        for i, v in ipairs(ZL.SKILLall_table) do
            for id, yes in pairs(ZongLan.SKILLchoice) do
                if v.id == id then
                    tinsert(MONEYchoice_table, v)
                end
            end
        end
    end

    -- 根据你选择的货币，生成table
    for i, v in ipairs(ZL.MONEYall_table) do
        for id, yes in pairs(ZongLan.MONEYchoice) do
            if v.id == id then
                tinsert(MONEYchoice_table, v)
            end
        end
    end
    if ZongLan.options.roleOverviewShowOtherEquip == 1 and #GetOtherEquipSlots() > 0 then
        local insertIndex = 1
        for i, info in ipairs(MONEYchoice_table) do
            if info.type == "skill" or info.id == "xp" or info.id == "weapons" then
                insertIndex = i + 1
            elseif info.id == "trinkets" then
                insertIndex = i + 1
                break
            end
        end
        tinsert(MONEYchoice_table, insertIndex, ZL.RoleOverviewOtherEquipInfo)
    end
    if showCustomItems then
        local insertIndex = 1
        for i, info in ipairs(MONEYchoice_table) do
            if info.id == "trinkets" or info.id == "otherEquips" then
                insertIndex = i + 1
            end
        end
        tinsert(MONEYchoice_table, insertIndex, ZL.RoleOverviewCustomItemsInfo)
    end
    if not isNewUI then
        tinsert(MONEYchoice_table, 1, {
            name = L["角色"] .. " " .. ZL.STC_dis("(" .. LEVEL .. ")"),
            type = "title",
            color = "FFFFFF",
            width = ZongLan.options.roleOverviewLayout == "left_right" and 0
                or (showAllServer and 165 or 105) + (yes and 20 or 0),
        })
    end

    local Moneywidth

    local n = 1
    local totalwidth
    local FBCDwidth = 0
    -- 创建主框体
    local mainFrame = CreateFrame("Frame", container and nil or frameName,
        container or (click and professionWindowLayer) or UIParent, "BackdropTemplate")
    do
        mainFrame:SetBackdrop({
            bgFile = "Interface/ChatFrame/ChatFrameBackground",
            edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
            edgeSize = 16,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        mainFrame:SetBackdropColor(0, 0, 0, ZongLan.options.roleOverviewAlpha or 0.9)
        mainFrame:SetBackdropBorderColor(r, g, b)
        mainFrame.lastPosition = position
        mainFrame.lastSelf = self
        mainFrame:HookScript("OnHide", function()
            if ZL.HideBagFrame then
                ZL.HideBagFrame()
            end
        end)
        if container then
            -- 内嵌模式：作为子页签内容渲染，尺寸在函数末尾按表格内容设置；
            -- 不建关闭/拖拽/缩放等浮窗部件，不注册 UISpecialFrames，不写 ZL.FBCDFrame
            ZL.FBCDFrameEmbedded = mainFrame
            -- 必须显式锚点：无锚点框架没有有效几何，内容相对它的锚定会全部失效（表格整体不可见）
            mainFrame:ClearAllPoints()
            mainFrame:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
            mainFrame:EnableMouse(false)
            mainFrame:SetMovable(false)
        else
            mainFrame:SetFrameLevel(100)
            mainFrame:SetSize(400, 100)
            ZL.FBCDFrame = mainFrame
            ZL.UpdateFBCDFrameScale()
            ZL.CreateCloseButton(mainFrame)
        if click then
            for i = #UISpecialFrames, 1, -1 do
                local name = UISpecialFrames[i]
                if name:match("BGFBCDFrame") then
                    _G[name] = nil
                    tremove(UISpecialFrames, i)
                end
            end
            tinsert(UISpecialFrames, frameName)
            mainFrame.click = true
            mainFrame:SetFrameStrata("HIGH")
            mainFrame:SetToplevel(not professionWindowLayer)
            mainFrame:SetClampedToScreen(false)
            mainFrame:EnableMouse(true)
            mainFrame:SetMovable(true)
            if ZongLan.point.roleOverview then
                mainFrame:SetPoint(unpack(ZongLan.point.roleOverview))
            else
                mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            end
            mainFrame:SetScript("OnMouseUp", function(self)
                self:StopMovingOrSizing()
                ZongLan.point.roleOverview = { self:GetPoint(1) }
                ZongLan.point.roleOverview[2] = nil
            end)
            mainFrame:SetScript("OnMouseDown", function(self)
                self:StartMoving()
            end)

            local lastbt
            local bt = CreateFrame("Button", nil, mainFrame)
            bt:SetSize(18, 18)
            bt:SetNormalTexture(851904)
            bt:SetHighlightTexture(851904)
            bt:SetPoint("TOPRIGHT", -30, -5)
            bt:RegisterForClicks("AnyUp")
            lastbt=bt
            bt:SetScript("OnClick", function(self)
                ZL.PlaySound(1)
                ZL.SetFBCD(nil, nil, true, true)
            end)

            local bt = CreateFrame("Button", nil, mainFrame)
            bt:SetSize(18, 18)
            bt:SetNormalTexture([[Interface\Buttons\UI-OptionsButton]])
            bt:SetHighlightTexture([[Interface\Buttons\UI-OptionsButton]])
            bt:SetPoint("RIGHT", lastbt, "LEFT", -5, 0)
            bt:RegisterForClicks("AnyUp")
            lastbt = bt
            bt:SetScript("OnClick", function(self)
                BG.OpenZongLanOption()
            end)

            local bt = CreateFrame("Button", nil, mainFrame)
            bt:SetSize(18, 18)
            bt:SetNormalTexture([[Interface\Buttons\UI-GuildButton-PublicNote-Up]])
            bt:SetHighlightTexture([[Interface\Buttons\UI-GuildButton-PublicNote-Up]])
            bt:SetPoint("RIGHT", lastbt, "LEFT", -5, 0)
            bt:RegisterForClicks("AnyUp")
            lastbt = bt
            bt:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -5)
                GameTooltip:ClearLines()
                GameTooltip:AddLine(L["更新日志"], 1, 1, 1, true)
                GameTooltip:AddLine(' ')
                for i, t in ipairs(ZL.updateText_before) do
                    GameTooltip:AddLine(L[t], 1, 0.82, 0)
                end
                GameTooltip:Show()
            end)
            bt:SetScript("OnLeave", GameTooltip_Hide)

            if hasAccountDropDown then
                local dropDown = LibBG:Create_UIDropDownMenu(nil, mainFrame)
                dropDown:SetScale(.85)
                dropDown:SetPoint("RIGHT", lastbt, "LEFT", -5, -0)
                LibBG:UIDropDownMenu_SetWidth(dropDown, 150)
                LibBG:UIDropDownMenu_SetAnchor(dropDown, 0, 0, "TOP", dropDown, "BOTTOM")
                LibBG:UIDropDownMenu_SetText(dropDown, accountFilter or L["全部子账号"])
                LibBG:UIDropDownMenu_Initialize(dropDown, function(self, level)
                    local info = LibBG:UIDropDownMenu_CreateInfo()
                    info.text = L["全部子账号"]
                    info.checked = not roleOverviewAccountFilter
                    info.func = function()
                        roleOverviewAccountFilter = nil
                        LibBG:UIDropDownMenu_SetText(dropDown, L["全部子账号"])
                        ZL.SetFBCD(nil, nil, true, true)
                    end
                    LibBG:UIDropDownMenu_AddButton(info)

                    for _, name in ipairs(accountNames) do
                        local accountName = name
                        local info = LibBG:UIDropDownMenu_CreateInfo()
                        info.text = accountName
                        info.checked = roleOverviewAccountFilter == accountName
                        info.func = function()
                            roleOverviewAccountFilter = accountName
                            LibBG:UIDropDownMenu_SetText(dropDown, accountName)
                            ZL.SetFBCD(nil, nil, true, true)
                        end
                        LibBG:UIDropDownMenu_AddButton(info)
                    end
                end)
            end

            ZL.CreateFrameResizeHandle(mainFrame, "roleOverviewScale", .5, 1.5, 15, -2, 2)
        else
            mainFrame.click = nil
            mainFrame:SetFrameStrata("FULLSCREEN_DIALOG")
            mainFrame:SetClampedToScreen(true)
            mainFrame:EnableMouse(false)
            mainFrame:SetMovable(false)
            if position and position == "minimap" then
                if ZL.ButtonIsInRight(self) then
                    if ZL.ButtonIsInTop(self) then
                        mainFrame:SetPoint("TOPRIGHT", self, "BOTTOMLEFT", 0, 0)
                    else
                        mainFrame:SetPoint("BOTTOMRIGHT", self, "TOPLEFT", 0, 0)
                    end
                else
                    if ZL.ButtonIsInTop(self) then
                        mainFrame:SetPoint("TOPLEFT", self, "BOTTOMRIGHT", 0, 0)
                    else
                        mainFrame:SetPoint("BOTTOMLEFT", self, "TOPRIGHT", 0, 0)
                    end
                end
            else
                mainFrame:SetPoint("BOTTOMRIGHT", self, "TOPRIGHT", 0, 0)
            end

            AddUseTips(mainFrame)
        end
        end
    end
    CheckBiaoGeAccounts(mainFrame)

    local DB = GetRaidCDdb(showAllServer, accountFilter)
    DB = ZL.SortRoleOverview(DB)
    local DB2, DB2sum = GetMoneydb(showAllServer, MONEYchoice_table, accountFilter)
    DB2 = ZL.SortRoleOverview(DB2)

    if showCustomItems then
        for _, playerInfo in ipairs(DB2) do
            playerInfo.tbl.customItems = GetCustomItems(
                playerInfo.realmID,
                playerInfo.player,
                playerInfo.isAccounts,
                customItems
            )
        end
    end

    if isNewUI and showCustomItems then
        local maxItemCount = 0
        for _, playerInfo in ipairs(DB2) do
            local items = playerInfo.tbl.customItems
            if type(items) == "table" then
                maxItemCount = max(maxItemCount, #items)
            end
        end
        isNewUI_PlayerNameWidth = max(isNewUI_PlayerNameWidth, (itemWidth + 1) * maxItemCount + 15)
    end

    -- 根据当前显示角色的数据调整列宽
    for _, info in ipairs(MONEYchoice_table) do
        if info.type == "money" then
            info.width = max(info.minWidth, GetMoneyColumnWidth(info, DB2, DB2sum, isNewUI))
        elseif info.type == "items" and info.minWidth then
            local maxItemCount = 0
            for _, playerInfo in ipairs(DB2) do
                local items = playerInfo.tbl[info.id]
                if type(items) == "table" then
                    maxItemCount = max(maxItemCount, #items)
                end
            end
            info.width = max(info.minWidth, (itemWidth + 1) * maxItemCount + 15)
        elseif info.id == "weapons" then
            local maxWeaponCount = 0
            for _, playerInfo in ipairs(DB2) do
                local slots = GetEquipSlots(info.id, playerInfo.class)
                maxWeaponCount = max(maxWeaponCount, GetEquipCount(playerInfo.equip, slots))
            end
            info.width = maxWeaponCount >= 3 and 75 or 55
        elseif info.id == "otherEquips" then
            local count = #GetEquipSlots(info.id)
            info.width = max(55, (itemWidth + 1) * count + 15)
        end
    end

    -- 计算货币表格的总宽度
    Moneywidth = 30
    for _, info in ipairs(MONEYchoice_table) do
        Moneywidth = Moneywidth + info.width
    end
    if not isNewUI then
        FBCDchoice_table[1].name = format(L["%d个"], #DB) .. FBCDchoice_table[1].name
        MONEYchoice_table[1].name = format(L["%d个"], #DB2) .. MONEYchoice_table[1].name
    end

    local professionCDStrWidth = professionCDIndex and GetProCDMaxWidth() or 0
    if ZL.canClickProfessionCD and isNewUI then
        isNewUI_PlayerNameWidth = max(isNewUI_PlayerNameWidth, professionCDStrWidth)
    end

    --------- 角色团本完成总览 ---------
    do
        local t = mainFrame:CreateFontString()
        t:SetFont(ZL.Font, fontsize2, "OUTLINE")
        t:SetPoint("TOPLEFT", 15, -10 - (n - 1) * height)
        t:SetText(L["<%s> 木瓜版·角色总览 |cffFFFFFF%s|r"]:format(AddonName, BG.ver))
        t:SetTextColor(0,1,0)
        t:SetJustifyH("LEFT")
        n = n + 1
        -- 设置重置时间
        -- local text3 = ""
        -- local text7 = ""
        -- local function IsSmallRaid(FBID)
        --     if ZL.IsTitan then return end
        --     -- ZUG ZA AQL 黑暗深渊 诺莫瑞根 风暴悬崖 腐烂之痕 水晶谷
        --     local tbl = { 309, 568, 509, 48, 90, 2791, 2789, 2804 }
        --     if ZL.IsVanilla_Sod then
        --         tinsert(tbl, 249) -- 奥妮克希亚
        --     end
        --     for i, _FBID in ipairs(tbl) do
        --         if FBID == _FBID then
        --             return true
        --         end
        --     end
        -- end
        -- for p, v in pairs(ZongLan[FBCD][realmID]) do
        --     for i, cd in pairs(ZongLan[FBCD][realmID][p]) do
        --         if cd.resettime then
        --             if IsSmallRaid(cd.fbId) then
        --                 text3 = format(L["小团本%s"], SecondsToTime(cd.resettime, true, nil, 2))
        --             elseif cd.num ~= 5 then
        --                 text7 = SecondsToTime(cd.resettime, true, nil, 2)
        --             end
        --         end
        --     end
        -- end
        -- if text3 ~= "" or text7 ~= "" then
        --     local douhao = ""
        --     if text3 ~= "" and text7 ~= "" then
        --         douhao = ", "
        --     end
        --     local resettext = format("|cff808080" .. L["（团本重置时间：%s）"] .. RR, text7 .. douhao .. text3)
        --     t:SetText(t:GetText() .. resettext)
        -- end
    end
    -- FB标题
    local text_table = {}
    do
        n, FBCDwidth = CreateRaidCDTitle(mainFrame, FBCDchoice_table, n, FBCDwidth, text_table, isNewUI, professionCDStrWidth)
        if isNewUI then
            totalwidth = leftOffset * 2 + isNewUI_TitleWidth + (#DB2 + 1) * isNewUI_PlayerNameWidth
            n = CreateMoneyTitle(mainFrame, MONEYchoice_table, n, isNewUI)
        else
            n = n + 1
            -- 比较团本CD和货币的总宽度哪个高，取出最大值
            if tonumber(FBCDwidth) > tonumber(Moneywidth) then
                totalwidth = FBCDwidth
            else
                totalwidth = Moneywidth
            end
            AddLine(mainFrame, -6 - height * n)
        end
    end

    -- 角色CD
    do
        local num = 1
        for playerIndex, v in ipairs(DB) do
            local colorplayer = v.colorplayer
            local player = v.player
            local iLevel = v.iLevel
            local realmID = v.realmID
            local r, g, b, color = GetClassColor(v.class)
            -- 玩家名字
            local realmName = showAllServer and format("|c%s%s-|r", color, FormatTitanRealmName(v.realmName)) or ""
            if not isNewUI then
                local talentText = ZongLan.options.roleOverviewShowTalent == 1 and ZL.GetTalentIcon(v.class, v.talent, 15) or ""
                local bt = CreateFrame("Button", nil, mainFrame)
                bt:SetPoint("TOPLEFT", FBCDchoice_table[1].width, -7 - height * n)
                local t = bt:CreateFontString()
                t:SetFont(ZL.Font, fontsize, "OUTLINE")
                if isNewUI then
                    t:SetPoint("CENTER")
                    t:SetText(talentText .. colorplayer)
                else
                    t:SetPoint("LEFT")
                    t:SetText(talentText .. realmName .. colorplayer .. " " .. GetFactionColor(v.faction, isNewUI) .. "(" .. Round(iLevel, 0) .. ")|r")
                end
                bt.width = isNewUI and isNewUI_PlayerNameWidth or t:GetWidth()
                bt.isFBCD = true
                bt:SetFontString(t)
                bt:SetSize(bt.width, 20)

                SetEquipFrameFuc(bt, v.isAccounts, realmID, player, colorplayer, v.level, v.class, v.iLevel, showAllServer)
                CheckSameName(bt, realmID, player, mainFrame, showAccountName)
            end

            if showNote then
                local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
                f:SetBackdrop({
                    bgFile = "Interface/ChatFrame/ChatFrameBackground",
                })
                f:SetBackdropColor(.5, .5, .5, 0)
                local t = f:CreateFontString()
                t:SetFont(ZL.Font, fontsize, "OUTLINE")
                t:SetAllPoints()
                local note = (ZongLan.roleOverviewNote[realmID] and ZongLan.roleOverviewNote[realmID][player])
                    or (ZongLanDB and ZongLanDB.roleOverviewNote and ZongLanDB.roleOverviewNote[realmID]
                        and ZongLanDB.roleOverviewNote[realmID][player])
                if ZongLan.options.roleOverviewShowNote_useClassColor == 1 then
                    t:SetTextColor(r, g, b)
                else
                    t:SetTextColor(1, 1, 1)
                end
                t:SetText(note)
                if isNewUI then
                    f:SetSize(isNewUI_PlayerNameWidth, height)
                    local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1)
                    f:SetPoint("TOPLEFT", x, -6 - height * 4)
                    t:SetJustifyH("CENTER")
                else
                    f:SetSize(ZongLan.options.roleOverviewShowNote_width, height)
                    f:SetPoint("TOPLEFT", FBCDchoice_table[2].width, -7 - height * n)
                    t:SetJustifyH("LEFT")
                end
                f:SetScript("OnMouseUp", function(self)
                    if not v.isAccounts then
                        ZL.AddRoleOverviewNote(realmID, realmName, player, colorplayer, note)
                    end
                end)
                f:SetScript("OnEnter", function(self)
                    self:SetBackdropColor(.5, .5, .5, 0.5)
                    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                    GameTooltip:ClearLines()
                    GameTooltip:AddLine((realmName .. colorplayer), 1, 1, 1, true)
                    local note = t:GetText()
                    if not note or note == "" then
                        note = L["无"]
                    end
                    GameTooltip:AddLine(L["备注："] .. note, 1, 0.82, 0, true)
                    GameTooltip:AddLine(" ", 1, 0.82, 0, true)
                    if v.isAccounts then
                        GameTooltip:AddLine(L["需要登录该角色所在的账号才能修改备注。"], 1, 0.82, 0, true)
                    else
                        GameTooltip:AddLine(AddTexture("LEFT") .. L["修改备注"], 1, 0.82, 0, true)
                    end
                    GameTooltip:Show()
                end)
                f:SetScript("OnLeave", function(self)
                    self:SetBackdropColor(.5, .5, .5, 0)
                    GameTooltip_Hide()
                end)
            end

            -- 副本CD
            for _, cd in pairs(v.tbl) do
                for ii, vv in pairs(FBCDchoice_table) do
                    if (cd.fbId and cd.fbId == vv.fbId)
                        and (not vv.num or cd.num == vv.num)
                        and (not vv.diff or cd.diff == vv.diff)
                    then
                        local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
                        f:SetBackdrop({
                            bgFile = "Interface/ChatFrame/ChatFrameBackground",
                        })
                        f:SetBackdropColor(.5, .5, .5, 0)
                        if isNewUI then
                            f:SetSize(isNewUI_PlayerNameWidth, height)
                            local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1)
                            f:SetPoint("TOPLEFT", x, -6 - height * (2 + ii))
                        else
                            f:SetSize(text_table[ii]:GetWidth(), height)
                            f:SetPoint("TOPLEFT", FBCDchoice_table[ii].width, -7 - height * n)
                        end
                        if ZongLan.options.showRaidCDKillNum == 1 and cd.killNum and cd.bossSum and cd.killNum < cd.bossSum and cd.killInfo then
                            local t = f:CreateFontString()
                            t:SetFont(ZL.Font, fontsize0, "OUTLINE")
                            t:SetPoint("CENTER")
                            t:SetText(format("%s/%s", cd.killNum, cd.bossSum))
                        else
                            local tx = f:CreateTexture(nil, "OVERLAY")
                            tx:SetSize(16, 16)
                            tx:SetPoint("CENTER")
                            tx:SetTexture("interface/raidframe/readycheck-ready")
                        end
                        f:SetScript("OnEnter", function(self)
                            if cd.killInfo then
                                self:SetBackdropColor(.5, .5, .5, 0.5)
                                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, 0)
                                GameTooltip:ClearLines()
                                GameTooltip:AddLine(format("%s（%s）", text_table[ii]:GetText(), realmName .. colorplayer), 1, 1, 1, true)
                                for i, v in ipairs(cd.killInfo) do
                                    local r, g, b, killText
                                    if v.isKilled then
                                        r, g, b, killText = 1, 0, 0, BOSS_DEAD
                                    else
                                        r, g, b, killText = 0, 1, 0, BOSS_ALIVE
                                    end
                                    GameTooltip:AddDoubleLine(v.name, killText, 1, 1, 1, r, g, b)
                                end
                                GameTooltip:Show()
                            end
                        end)
                        f:SetScript("OnLeave", function(self)
                            self:SetBackdropColor(.5, .5, .5, 0)
                            GameTooltip_Hide()
                        end)
                    end
                end
            end

            -- 世界BOSS/橙披进度
            if ZL.IsMOP then
                for _, db in pairs(dbNames) do
                    if _G[db] and _G[db].worldBossCD and _G[db].worldBossCD[realmID] and _G[db].worldBossCD[realmID][player] then
                        for name in pairs(_G[db].worldBossCD[realmID][player]) do
                            for ii, vv in ipairs(FBCDchoice_table) do
                                if name == vv.name then
                                    local x, y = GetYesPoint(FBCDchoice_table, ii, text_table, n, playerIndex, isNewUI)
                                    local t = mainFrame:CreateTexture(nil, "OVERLAY")
                                    t:SetSize(16, 16)
                                    t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                                    t:SetTexture("interface/raidframe/readycheck-ready")
                                end
                            end
                        end
                    end
                    if chengpiIndex then
                        if _G[db] and _G[db].legendaryCloak and _G[db].legendaryCloak[realmID] and _G[db].legendaryCloak[realmID][player] then
                            local x, y = GetYesPoint(FBCDchoice_table, chengpiIndex, text_table, n, playerIndex, isNewUI)
                            local t = mainFrame:CreateFontString()
                            t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                            t:SetFont(ZL.Font, fontsize, "OUTLINE")
                            t:SetTextColor(1, .82, 0)
                            t:SetText(_G[db].legendaryCloak[realmID][player])
                        end
                    end
                end
            end

            -- 日常
            for _, db in pairs(dbNames) do
                if _G[db] and _G[db].QuestCD and _G[db].QuestCD[realmID] and _G[db].QuestCD[realmID][player] then
                    for questName, v in pairs(_G[db].QuestCD[realmID][player]) do
                        for ii, vv in ipairs(FBCDchoice_table) do
                            if questName == vv.name then
                                local x, y = GetYesPoint(FBCDchoice_table, ii, text_table, n, playerIndex, isNewUI)
                                if v.count then
                                    local t = mainFrame:CreateFontString()
                                    t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                                    t:SetFont(ZL.Font, fontsize, "OUTLINE")
                                    t:SetText(v.count)
                                    local max = GetMaxDailyQuests()
                                    if max > 0 and v.count >= max then
                                        t:SetTextColor(1, 0, 0)
                                    else
                                        t:SetTextColor(1, .82, 0)
                                    end
                                else
                                    local t = mainFrame:CreateTexture(nil, "OVERLAY")
                                    t:SetSize(16, 16)
                                    t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                                    if v.notFinish then
                                        t:SetTexture("interface/raidframe/readycheck-notready")
                                        t:SetAlpha(.5)
                                    else
                                        t:SetTexture("interface/raidframe/readycheck-ready")
                                    end
                                end
                            end
                        end
                    end
                    break
                end
            end

            -- BuffCD
            if ZL.IsTitan then
                for _, db in pairs(dbNames) do
                    if _G[db] and _G[db].buffCD and _G[db].buffCD[realmID] and _G[db].buffCD[realmID][player] then
                        for buffID, v in pairs(_G[db].buffCD[realmID][player]) do
                            for ii, vv in ipairs(FBCDchoice_table) do
                                if vv.type == "buff" and buffID == vv.id then
                                    local x, y = GetYesPoint(FBCDchoice_table, ii, text_table, n, playerIndex, isNewUI)
                                    local t = mainFrame:CreateFontString()
                                    t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                                    t:SetFont(ZL.Font, fontsize0, "OUTLINE")
                                    t:SetTextColor(1, .82, 0)
                                    t:SetText(ZL.SecondsToTime(v.resettime))
                                end
                            end
                        end
                        break
                    end
                end
            end

            -- 专业CD
            if professionCDIndex then
                local db = v.isAccounts and ZongLanDB or ZongLan
                local byRealm = db.tradeSkillCooldown and db.tradeSkillCooldown[realmID]
                if byRealm and byRealm[player] then
                    local x, y = GetYesPoint(FBCDchoice_table, professionCDIndex, text_table, n, playerIndex, isNewUI)
                    local interactive = ZL.canClickProfessionCD and click and not v.isAccounts and ZL.IsMe(realmID, player)
                    DrawProfessionCD(mainFrame, byRealm[player], x, y, isNewUI, interactive)
                end
            end

            -- 声望
            for _, db in pairs(dbNames) do
                if _G[db] and _G[db].bag and _G[db].bag[realmID] and _G[db].bag[realmID][player] and _G[db].bag[realmID][player].faction then
                    for id in pairs(_G[db].bag[realmID][player].faction) do
                        for ii, vv in ipairs(FBCDchoice_table) do
                            if vv.type == "faction" and id == vv.id then
                                local info = _G[db].bag[realmID][player].faction[id]
                                local x, y = GetYesPoint(FBCDchoice_table, ii, text_table, n, playerIndex, isNewUI)
                                SetFactionText(mainFrame, info, x, y, isNewUI)
                            end
                        end
                    end
                    break
                end
            end

            if not isNewUI then
                n = AddBarOrLine(mainFrame, realmID, player, n, DB, playerIndex, v, isNewUI)
            end
            num = num + 1
        end

        if not isNewUI and not next(DB) then
            local t = mainFrame:CreateFontString()
            t:SetFont(ZL.Font, fontsize, "OUTLINE")
            t:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", FBCDchoice_table[1].width, -10 - height * n)
            t:SetText(ZL.STC_dis(L["当前没有满级角色"]))
            n = n + 1
        end
    end

    if ZongLan.options.roleOverviewLayout == "left_right" then
        FBCDwidth = FBCDwidth - 15
    end
    --------- 角色货币总览 ---------
    local allWidth = totalwidth
    if not isNewUI then
        if ZongLan.options.roleOverviewLayout == "left_right" then
            n = 1
            allWidth = FBCDwidth + Moneywidth - 15
        end
        n = n + 1

        -- 货币标题
        n = CreateMoneyTitle(mainFrame, MONEYchoice_table, n, isNewUI, FBCDwidth)
        n = n + 1
        AddLine(mainFrame, -6 - height * n)
    else
        n = n - 3
    end

    -- 角色货币
    do
        for playerIndex, v in ipairs(DB2) do
            local colorplayer = v.colorplayer
            local player = v.player
            local iLevel = v.iLevel
            local level = v.level
            local realmID = v.realmID
            local r, g, b, color = GetClassColor(v.class)
            local right
            -- 名字
            local realmName
            if showAllServer then
                realmName = "|c" .. color .. FormatTitanRealmName(v.realmName) .. "-|r"
            else
                realmName = ""
            end
            local talentText = ZongLan.options.roleOverviewShowTalent == 1 and ZL.GetTalentIcon(v.class, v.talent, 15) or ""

            local bt = CreateFrame("Button", nil, mainFrame)
            local t = bt:CreateFontString()
            t:SetFont(ZL.Font, fontsize, "OUTLINE")
            if isNewUI then
                bt:SetPoint("TOPLEFT", leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1), -6 - height * 2)
                t:SetPoint("CENTER")
                t:SetText(talentText .. colorplayer)
                t:SetWidth(isNewUI_PlayerNameWidth)
                t:SetWordWrap(false)
                bt.width = isNewUI_PlayerNameWidth
                bt.isFBCD = true
            else
                if ZongLan.options.roleOverviewLayout == "left_right" then
                    bt:SetPoint("TOPLEFT", FBCDwidth, -7 - height * n)
                else
                    bt:SetPoint("TOPLEFT", FBCDchoice_table[1].width, -7 - height * n)
                end
                t:SetPoint("LEFT")
                if ZongLan.options.roleOverviewLayout == "left_right" then
                    t:SetText("")
                else
                    t:SetText(talentText .. realmName .. colorplayer .. " " .. GetFactionColor(v.faction, isNewUI) .. "(" .. level .. ")|r")
                end
                bt.width = ZongLan.options.roleOverviewLayout == "left_right" and 1 or t:GetWidth()
                bt.isMoney = true
            end
            bt:SetFontString(t)
            bt:SetSize(bt.width, 20)
            right = bt
            if ZongLan.options.roleOverviewLayout ~= "left_right" then
                SetEquipFrameFuc(bt, v.isAccounts, realmID, player, colorplayer, v.level, v.class, v.iLevel, showAllServer)
                CheckSameName(bt, realmID, player, mainFrame, showAccountName)
            end

            if isNewUI then
                if showAllServer then
                    local t = bt:CreateFontString()
                    t:SetFont(ZL.Font, fontsize, "OUTLINE")
                    t:SetPoint("BOTTOM", bt, "TOP", 0, 0)
                    t:SetText(FormatTitanRealmName(v.realmName))
                    t:SetTextColor(r, g, b)
                    t:SetWidth(isNewUI_PlayerNameWidth - 5)
                    t:SetWordWrap(false)
                end
                local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1 + 0.5)
                local y = -6 - height * 3.5
                local t = mainFrame:CreateFontString()
                t:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                t:SetFont(ZL.Font, fontsize, "OUTLINE")
                t:SetText(format("%s%s/%s", GetFactionColor(v.faction, isNewUI, r, g, b), max(1, Round(iLevel, 0)), level))
            end
            -- 牌子
            local pzDB = v.tbl
            for ii = isNewUI and 1 or 2, #MONEYchoice_table do
                local vv = MONEYchoice_table[ii]
                local id = vv.id
                local info = pzDB[id]
                local count = tostring(GetCount(pzDB, vv.id, vv.type))
                local countString, setSmall
                if vv.type == "skill" and id == 0 then
                    countString = ZL.FormatNumber(count)
                    if isNewUI and countString ~= L["未学"] and countString ~= UNKNOW then
                        setSmall = true
                    end
                elseif not isNewUI and vv.type == "pvpRank" and info and info.level and info.level > 0 then
                    countString = format("%s |A:UI-Character-Info-Honor-Icon-%d:0:0|a", count, info.level)
                else
                    countString = ZL.FormatNumber(count, vv.type == 'money' and 0 or nil) .. (isNewUI and "" or " " .. AddTexture(vv.tex))
                end

                local t_paizi = mainFrame:CreateFontString()
                if isNewUI then
                    local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1 + 0.5)
                    local y = -6 - height * (2.5 + n - #MONEYchoice_table + ii)
                    t_paizi:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                else
                    t_paizi:SetJustifyH("RIGHT")
                    local width
                    if ii == 2 then
                        width = MONEYchoice_table[ii - 1].width + MONEYchoice_table[ii].width
                        t_paizi:SetPoint("RIGHT", right, "LEFT", width, 0)
                    else
                        width = MONEYchoice_table[ii].width
                        t_paizi:SetPoint("TOPRIGHT", right, "TOPRIGHT", width, 0)
                    end
                end

                if count:match("^%d+") == "0" or count:find(UNKNOWN) or count:find(L["未学"]) then
                    t_paizi:SetTextColor(0.5, 0.5, 0.5)
                end
                if vv.type == "currency" and tonumber(count) then
                    local isFull
                    local weekTimestamp = info.weekTimestamp
                    if info.isFull or (weekTimestamp and weekTimestamp > GetServerTime()) then
                        t_paizi:SetTextColor(1, 0, 0)
                        isFull = true
                    end

                    if ZL.showCurrencyTop then
                        local totalCount = info.totalCount
                        local totalMax = info.totalMax
                        if totalCount and totalMax then
                            if isNewUI then setSmall = true end
                            countString = format("|cff%s%s/%s|r %s%s",
                                isFull and "ff0000" or "808080",
                                ZL.FormatNumber(totalCount, 3),
                                totalMax == 0 and UNKNOWN or ZL.FormatNumber(totalMax, 3),
                                count,
                                isNewUI and "" or " " .. AddTexture(vv.tex))
                        end
                    end

                    local weekCount = info.weekCount
                    local weekMax = info.weekMax
                    if weekCount and weekMax then
                        if isNewUI then setSmall = true end
                        countString = format("|cff%s%s/%s|r %s%s", isFull and "ff0000" or "808080",
                            ZL.FormatNumber(weekCount, 3),
                            ZL.FormatNumber(weekMax, 3),
                            count,
                            isNewUI and "" or " " .. AddTexture(vv.tex))
                    end
                end

                t_paizi:SetFont(ZL.Font, setSmall and fontsize0 or fontsize, "OUTLINE")
                if type(info) == "table" and info.isItem and info.quest then
                    t_paizi:SetText(L["完成"] .. (isNewUI and "" or " " .. AddTexture(vv.tex)))
                    t_paizi:SetTextColor(0, 1, 0)
                elseif vv.type == "equip" then
                    t_paizi:SetText(" ")
                    CreateEquips(t_paizi, v.equip, vv.id, v.class, isNewUI, mainFrame)
                elseif vv.type == "items" then
                    t_paizi:SetText(" ")
                    if type(info) == "table" then
                        if next(info) then
                            if isNewUI then
                                t_paizi:SetWidth(itemWidth * #info + (#info - 1))
                            end
                            for i, v in ipairs(info) do
                                CreateItem(t_paizi, i, v, isNewUI, mainFrame)
                            end
                        else
                            t_paizi:SetText(L["无"])
                        end
                    else
                        t_paizi:SetText(UNKNOWN)
                    end
                elseif id == "xp" and level and level >= ZL.fullLevel then
                    t_paizi:SetText(L["满级"] .. (isNewUI and "" or " " .. AddTexture(vv.tex)))
                    t_paizi:SetTextColor(0, 1, 0)
                else
                    t_paizi:SetText(countString)
                end
                if vv.type == "pvpRank" and info and info.level then
                    local hover = CreateFrame("Frame", nil, mainFrame)
                    hover:SetAllPoints(t_paizi)
                    hover:EnableMouseMotion(true)
                    hover:SetScript("OnEnter", function(self)
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(info.title or vv.name)
                        if info.season and info.season > 0 then
                            GameTooltip:AddLine(format(EXPANSION_SEASON_NAME, "", info.season))
                        end
                        if info.points and info.threshold then
                            GameTooltip:AddLine(format(PVP_RANK_CURRENT_PROGRESS, info.points, info.threshold))
                        end
                        GameTooltip:Show()
                    end)
                    hover:SetScript("OnLeave", GameTooltip_Hide)
                end
                right = t_paizi
            end

            if isNewUI and ZL.IsMe(realmID, player) then
                local l = mainFrame:CreateLine()
                local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (playerIndex - 1 + 0.5)
                l:SetStartPoint("TOPLEFT", x, -6 - height * (showAllServer and 1 or 2))
                l:SetEndPoint("BOTTOMLEFT", x, 4)
                l:SetThickness(isNewUI_PlayerNameWidth)
                l:SetColorTexture(r, g, b, .3)
            end
            if not isNewUI then
                n = AddBarOrLine(mainFrame, realmID, player, n, DB2, playerIndex, v, isNewUI, true)
            end
        end

        -- 合计
        if next(DB2) then
            local right
            if isNewUI then
                local bt = CreateFrame("Button", nil, mainFrame)
                bt:SetPoint("TOPLEFT", leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * #DB2, -6 - height * 2)
                bt:SetSize(isNewUI_PlayerNameWidth, 20)
                local t = bt:CreateFontString()
                t:SetFont(ZL.Font, fontsize, "OUTLINE")
                t:SetAllPoints()
                t:SetText(L["合计"])
                bt:SetFontString(t)
            else
                local t_name = mainFrame:CreateFontString()
                t_name:SetFont(ZL.Font, fontsize, "OUTLINE")
                if ZongLan.options.roleOverviewLayout == "left_right" then
                    t_name:SetPoint("TOPLEFT", FBCDwidth, -10 - height * n)
                else
                    t_name:SetPoint("TOPLEFT", leftOffset, -10 - height * n)
                end
                if ZongLan.options.roleOverviewLayout == "left_right" then
                    t_name:SetText("")
                else
                    t_name:SetText(L["合计"])
                end
                right = t_name
            end

            for ii = isNewUI and 1 or 2, #MONEYchoice_table do
                local vv = MONEYchoice_table[ii]
                local id = vv.id
                local count = ZL.FormatNumber(GetCount(DB2sum, id, vv.type), vv.type == 'money' and 0 or nil) .. " " .. AddTexture(vv.tex) -- 牌子
                local t_paizi = mainFrame:CreateFontString()
                t_paizi:SetFont(ZL.Font, fontsize, "OUTLINE")
                if isNewUI then
                    local x = leftOffset + isNewUI_TitleWidth + isNewUI_PlayerNameWidth * (#DB2 + 0.5)
                    local y = -6 - height * (2.5 + n - #MONEYchoice_table + ii)
                    t_paizi:SetPoint("CENTER", mainFrame, "TOPLEFT", x, y)
                else
                    local width
                    if ii == 2 then
                        width = MONEYchoice_table[ii - 1].width + MONEYchoice_table[ii].width
                        t_paizi:SetPoint("TOPRIGHT", right, "TOPLEFT", width, 0)
                    else
                        width = MONEYchoice_table[ii].width
                        t_paizi:SetPoint("TOPRIGHT", right, "TOPRIGHT", width, 0)
                    end
                end
                if id == "xp" or vv.type == "pvpRank" or vv.type == "skill" or vv.type == "items" or vv.type == "equip" then
                    t_paizi:SetText("")
                else
                    t_paizi:SetText(count)
                end
                if count:match("^%d+") == "0" then
                    t_paizi:SetTextColor(0.5, 0.5, 0.5)
                end
                right = t_paizi
            end
            if not isNewUI then
                n = n + 1
            end
        end
    end
    if isNewUI then
        n = n + 3
    end
    allWidth = max(allWidth, hasAccountDropDown and 450 or 300)
    mainFrame:SetSize(allWidth, 10 + height * n + 5)
    if click and not container and IsFrameOutsideScreen(mainFrame) then
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        ZongLan.point.roleOverview = { "CENTER" }
    end
end

function ZL.UpdateFBCDFrameScale()
    if ZL.FBCDFrame then
        ZL.FBCDFrame:SetScale(ZongLan.options.roleOverviewScale or 1)
    end
end

ZL.RegisterEvent("MODIFIER_STATE_CHANGED", function(self, event, enter)
    if ZL.FBCDFrame and not ZL.FBCDFrame.click and ZL.FBCDFrame:IsVisible() then
        ZL.FBCDFrame:Hide()
        ZL.SetFBCD(ZL.FBCDFrame.lastSelf, ZL.FBCDFrame.lastPosition)
    end
end)
