if BG.IsBlackListPlayer then return end
local _, ns = ...

local L = ns.L
local LibBG = ns.LibBG
local RGB = ns.RGB
local SetClassCFF = ns.SetClassCFF
local AddTexture = ns.AddTexture
local Maxb = ns.Maxb

local RATES = { 1, 2, 0.5, 0 }
local UNITS = { 1, 100, 10000 }
local CLASS_ORDER = {
    "PALADIN", "WARRIOR", "SHAMAN", "HUNTER", "DRUID", "ROGUE", "MAGE", "WARLOCK", "PRIEST",
}
local CLASS_NAMES = {
    PALADIN = "圣骑士", WARRIOR = "战士", SHAMAN = "萨满", HUNTER = "猎人", DRUID = "德鲁伊",
    ROGUE = "盗贼", MAGE = "法师", WARLOCK = "术士", PRIEST = "牧师",
}
local pendingTrade

local function GetOptions()
    if type(BiaoGe) ~= "table" then return end
    BiaoGe.options = BiaoGe.options or {}
    local options = BiaoGe.options.fenG
    if type(options) ~= "table" then
        options = {}
        BiaoGe.options.fenG = options
    end
    if not UNITS[options.unit] then options.unit = 1 end
    if options.showMoney == nil then options.showMoney = true end
    if options.broadcastDetails == nil then options.broadcastDetails = true end
    if options.broadcastUnsold == nil then options.broadcastUnsold = false end
    if options.broadcastParties == nil then options.broadcastParties = true end
    if options.broadcastPlayers == nil then options.broadcastPlayers = false end
    return options
end

local function GetDB(FB)
    if type(BiaoGe) ~= "table" or type(BiaoGe[FB]) ~= "table" then return end
    local db = BiaoGe[FB].fenG
    if type(db) ~= "table" then
        db = {}
        BiaoGe[FB].fenG = db
    end
    db.players = type(db.players) == "table" and db.players or {}
    db.expenses = type(db.expenses) == "table" and db.expenses or {}
    db.partyPayers = type(db.partyPayers) == "table" and db.partyPayers or {}
    db.paid = type(db.paid) == "table" and db.paid or {}
    if db.frozen and type(db.roster) ~= "table" then db.frozen = nil end
    return db
end

local function GetRate(db, name)
    local player = db.players[name]
    local rate = type(player) == "table" and tonumber(player.rate) or 1
    if rate ~= 0 and rate ~= 0.5 and rate ~= 1 and rate ~= 2 then return 1 end
    return rate
end

local function SameName(a, b)
    if not a or not b then return false end
    if a == b then return true end
    if BG.GFN then return BG.GFN(a) == BG.GFN(b) end
    return false
end

local function GetRoster(FB)
    local db = GetDB(FB)
    if not db then return {} end
    if db.frozen then return db.roster end
    return BG.raidRosterInfo or {}
end

local function RoundMoney(money)
    local options = GetOptions()
    local unit = options and UNITS[options.unit] or 1
    money = tonumber(money) or 0
    if money <= 0 then return 0 end
    return floor(money * unit + 1e-7) / unit
end

function BG.FormatFenGMoney(money)
    money = tonumber(money) or 0
    local options = GetOptions()
    local unitID = options and options.unit or 1
    local text
    if unitID == 2 then
        text = format("%.2f", money)
    elseif unitID == 3 then
        text = format("%.4f", money)
    else
        text = format("%d", floor(money + 1e-7))
    end
    text = text:gsub("(%..-)0+$", "%1"):gsub("%.$", "")
    local integer, decimal = text:match("^(%-?%d+)(.*)$")
    if integer then
        integer = integer:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        text = integer .. decimal
    end
    return text
end

local function ContainsText(text, value)
    if not value or value == "" then return false end
    return text:lower():find(tostring(value):lower(), 1, true) ~= nil
end

function BG.GetFenGExpenseKind(name)
    name = tostring(name or "")
    if ContainsText(name, "指挥") or ContainsText(name, RAID_LEADER) then return "LEADER" end
    if ContainsText(name, L["DPS补贴"]) or ContainsText(name, L["输出补贴"]) or ContainsText(name, DAMAGE) then
        return "D"
    end
    if ContainsText(name, L["T补贴"]) or ContainsText(name, L["坦克补贴"]) or ContainsText(name, TANK) then
        return "T"
    end
    if ContainsText(name, L["N补贴"]) or ContainsText(name, L["治疗补贴"]) or ContainsText(name, HEALS) then
        return "N"
    end
    return "OTHER"
end

local function IsAutoRecipient(member, kind)
    if kind == "LEADER" then return member.rank == 2 end
    if kind == "T" then
        return member.combatRole == "TANK" or member.role == "TANK" or member.role == "MAINTANK"
    elseif kind == "N" then
        return member.combatRole == "HEALER" or member.role == "HEALER"
    elseif kind == "D" then
        return member.combatRole == "DAMAGER" or member.role == "DAMAGER"
    end
    return false
end

local function GetExpenseConfig(db, row)
    local config = db.expenses[row]
    if type(config) ~= "table" then
        config = {}
        db.expenses[row] = config
    end
    config.recipients = type(config.recipients) == "table" and config.recipients or {}
    config.excluded = type(config.excluded) == "table" and config.excluded or {}
    if config.billing ~= "each" then config.billing = "total" end
    return config
end

local function GetExpenseRecipients(db, roster, row, kind)
    local config = GetExpenseConfig(db, row)
    local selected = {}
    for _, member in ipairs(roster) do
        local name = member.name
        local auto = not config.manual and IsAutoRecipient(member, kind)
        if config.excluded[name] then auto = false end
        if config.manual then
            selected[name] = config.recipients[name] and true or nil
        elseif auto or config.recipients[name] then
            selected[name] = true
        end
    end
    local recipients = {}
    for _, member in ipairs(roster) do
        if selected[member.name] then tinsert(recipients, member.name) end
    end
    return recipients, selected
end

function BG.GetFenGExpenseRecipients(row, kind, FB)
    FB = FB or BG.FB1
    local db = GetDB(FB)
    if not db then return {} end
    return GetExpenseRecipients(db, GetRoster(FB), row, kind or "OTHER")
end

function BG.GetFenGExpenseInfo(FB, row)
    FB = FB or BG.FB1
    local db = GetDB(FB)
    if not db then return end
    local boss = BiaoGe[FB]["boss" .. Maxb[FB] + 1] or {}
    local name = boss["zhuangbei" .. row] or ""
    local amount = tonumber(boss["jine" .. row]) or 0
    local kind = BG.GetFenGExpenseKind(name)
    local config = GetExpenseConfig(db, row)
    local recipients = GetExpenseRecipients(db, GetRoster(FB), row, kind)
    local count = #recipients
    local perPerson = 0
    local total = amount
    if config.billing == "each" then
        perPerson = RoundMoney(amount)
        total = perPerson * count
    elseif count > 0 then
        perPerson = RoundMoney(amount / count)
    end
    return {
        name = name,
        kind = kind,
        mode = config.billing,
        amount = amount,
        perPerson = perPerson,
        total = total,
        count = count,
        recipients = recipients,
    }
end

function BG.SetFenGExpenseBilling(row, mode, FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    GetExpenseConfig(db, row).billing = mode == "each" and "each" or "total"
end

function BG.ToggleFenGRecipient(row, name, kind, FB)
    FB = FB or BG.FB1
    local db = GetDB(FB)
    if not db then return end
    local roster = GetRoster(FB)
    local config = GetExpenseConfig(db, row)
    local _, selected = GetExpenseRecipients(db, roster, row, kind)
    if selected[name] then
        if config.manual then
            config.recipients[name] = nil
        else
            config.recipients[name] = nil
            for _, member in ipairs(roster) do
                if member.name == name and IsAutoRecipient(member, kind) then
                    config.excluded[name] = true
                    break
                end
            end
        end
    elseif config.manual then
        config.recipients[name] = true
    else
        config.excluded[name] = nil
        config.recipients[name] = true
    end
end

function BG.ResetFenGExpense(row, FB)
    local db = GetDB(FB or BG.FB1)
    if db then db.expenses[row] = nil end
end

function BG.SetFenGExpenseManual(row, manual, FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    local config = GetExpenseConfig(db, row)
    config.manual = manual and true or nil
    config.recipients = {}
    config.excluded = {}
end

function BG.SetFenGRate(name, rate, FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    db.players[name] = db.players[name] or {}
    db.players[name].rate = rate
end

function BG.SetFenGPartyPayer(subgroup, name, FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    if db.partyPayers[subgroup] == name then
        db.partyPayers[subgroup] = nil
    else
        db.partyPayers[subgroup] = name
    end
end

function BG.FreezeFenGRoster(FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    db.roster = BG.Copy(BG.raidRosterInfo or {})
    db.frozen = true
    db.rosterTime = GetServerTime()
end

function BG.UnfreezeFenGRoster(FB)
    local db = GetDB(FB or BG.FB1)
    if not db then return end
    db.frozen = nil
    db.roster = nil
    db.rosterTime = nil
end

local function GetDebt(FB, name)
    local debt = 0
    for b = 1, Maxb[FB] - 1 do
        local boss = BiaoGe[FB]["boss" .. b] or {}
        for i = 1, BG.GetMaxi(FB, b) do
            if SameName(boss["maijia" .. i], name) then
                debt = debt + (tonumber(boss["qiankuan" .. i]) or 0)
            end
        end
    end
    return debt
end

local function GetFine(FB, name)
    local fine = 0
    local boss = BiaoGe[FB]["boss" .. Maxb[FB]] or {}
    for i = 1, BG.GetMaxi(FB, Maxb[FB]) do
        if SameName(boss["maijia" .. i], name) then
            fine = fine + (tonumber(boss["jine" .. i]) or 0)
        end
    end
    return fine
end

function BG.CalculateFenG(FB)
    FB = FB or BG.FB1
    local db = GetDB(FB)
    if not db or not Maxb[FB] then return end
    local roster = GetRoster(FB)
    local result = {
        FB = FB,
        db = db,
        roster = roster,
        hasRoster = #roster > 0,
        itemIncome = 0,
        fineIncome = 0,
        totalIncome = 0,
        totalExpenses = 0,
        allocatedExpenses = 0,
        unassignedExpenses = 0,
        netIncome = 0,
        theoreticalWage = 0,
        wages = { [0] = 0, [0.5] = 0, [1] = 0, [2] = 0 },
        players = {},
        playerByName = {},
        parties = {},
        expenses = {},
        classCounts = {},
        rateCounts = { [0] = 0, [0.5] = 0, [1] = 0, [2] = 0 },
        subsidyCounts = { T = 0, N = 0, D = 0, LEADER = 0, OTHER = 0 },
        warnings = {},
        wageAssigned = 0,
        remainder = 0,
        participants = 0,
        fineDeducted = 0,
        remainingFines = 0,
    }
    for i = 1, 8 do
        result.parties[i] = { id = i, members = {}, wage = 0, subsidies = 0, fine = 0, total = 0 }
    end
    for _, class in ipairs(CLASS_ORDER) do result.classCounts[class] = 0 end

    for b = 1, Maxb[FB] do
        local boss = BiaoGe[FB]["boss" .. b] or {}
        local target = b == Maxb[FB] and "fineIncome" or "itemIncome"
        for i = 1, BG.GetMaxi(FB, b) do
            local rawMoney = boss["jine" .. i]
            if rawMoney ~= nil and rawMoney ~= "" and not tonumber(rawMoney) and rawMoney ~= L["打包交易"] then
                tinsert(result.warnings, format(L["收入金额“%s”无效，已按0处理。"], tostring(rawMoney)))
            end
            result[target] = result[target] + (tonumber(rawMoney) or 0)
        end
    end
    result.totalIncome = result.itemIncome
    result.totalExpenses = BG.GetTotalExpenditure and BG.GetTotalExpenditure(FB) or 0
    result.netIncome = result.totalIncome - result.totalExpenses

    for _, member in ipairs(roster) do
        local name = member.name
        if name then
            local rate = GetRate(db, name)
            local player = {
                name = name,
                class = member.class,
                subgroup = member.subgroup or 1,
                rank = member.rank,
                online = member.online,
                member = member,
                rate = rate,
                wage = 0,
                wageAfterFine = 0,
                fine = GetFine(FB, name),
                fineDeduction = 0,
                remainingFine = 0,
                subsidies = 0,
                subsidyDetails = {},
                subsidyKinds = {},
                debt = GetDebt(FB, name),
                total = 0,
                paid = db.paid[name],
            }
            tinsert(result.players, player)
            result.playerByName[name] = player
            result.rateCounts[rate] = result.rateCounts[rate] + 1
            if player.class and result.classCounts[player.class] then
                result.classCounts[player.class] = result.classCounts[player.class] + 1
            end
            if rate ~= 0 then result.participants = result.participants + 1 end
            local party = result.parties[player.subgroup] or result.parties[1]
            tinsert(party.members, player)
        end
    end

    local n = #result.players
    local d = result.rateCounts[2]
    local h = result.rateCounts[0.5]
    local z = result.rateCounts[0]
    local theoreticalDivisor = n - z + d
    local fullDivisor = theoreticalDivisor - h
    local theoretical, full, half = 0, 0, 0
    if result.netIncome > 0 and theoreticalDivisor > 0 then
        theoretical = result.netIncome / theoreticalDivisor
        half = theoretical * 0.5
        if h > 0 and fullDivisor > 0 then
            full = theoretical + theoretical * 0.5 * h / fullDivisor
        elseif h == 0 then
            full = theoretical
        end
        result.theoreticalWage = RoundMoney(theoretical)
        result.wages[1] = RoundMoney(full)
        result.wages[2] = RoundMoney(full * 2)
        result.wages[0.5] = RoundMoney(half)
    elseif result.hasRoster then
        if theoreticalDivisor <= 0 then
            tinsert(result.warnings, L["当前没有参与分金的成员。"])
        else
            tinsert(result.warnings, L["当前没有可分配的净收入。"])
        end
    end

    for _, player in ipairs(result.players) do
        player.wage = result.wages[player.rate] or 0
        player.fineDeduction = min(player.wage, player.fine)
        player.remainingFine = player.fine - player.fineDeduction
        player.wageAfterFine = player.wage - player.fineDeduction
        player.total = player.wageAfterFine
        result.wageAssigned = result.wageAssigned + player.wage
        result.fineDeducted = result.fineDeducted + player.fineDeduction
        result.remainingFines = result.remainingFines + player.remainingFine
    end
    result.remainder = RoundMoney(max(0, result.netIncome - result.wageAssigned))

    local expenseBoss = Maxb[FB] + 1
    local expenseData = BiaoGe[FB]["boss" .. expenseBoss] or {}
    for row = 1, BG.GetMaxi(FB, expenseBoss) do
        local name = expenseData["zhuangbei" .. row] or ""
        local rawMoney = expenseData["jine" .. row]
        local info = BG.GetFenGExpenseInfo(FB, row)
        local money = info.total
        if rawMoney ~= nil and rawMoney ~= "" and not tonumber(rawMoney) then
            tinsert(result.warnings, format(L["支出“%s”的金额无效，已按0处理。"], name ~= "" and name or L["支出"]))
        end
        if name ~= "" or info.amount ~= 0 then
            local recipients = info.recipients
            local expense = {
                row = row,
                name = name ~= "" and name or L["支出"],
                kind = info.kind,
                mode = info.mode,
                amount = info.amount,
                money = money,
                count = info.count,
                recipients = recipients,
                shares = {},
            }
            tinsert(result.expenses, expense)
            if info.amount ~= 0 and #recipients == 0 then
                if info.mode ~= "each" then
                    result.unassignedExpenses = result.unassignedExpenses + money
                end
                tinsert(result.warnings, format(L["支出“%s”尚未指定领取人。"], expense.name))
            elseif money > 0 then
                result.allocatedExpenses = result.allocatedExpenses + money
                local base = info.mode == "each" and info.perPerson or RoundMoney(money / #recipients)
                local allocated = 0
                for index, name in ipairs(recipients) do
                    local share = base
                    if info.mode ~= "each" and index == #recipients then
                        share = RoundMoney(money - allocated)
                    end
                    allocated = RoundMoney(allocated + share)
                    expense.shares[name] = share
                    local player = result.playerByName[name]
                    if player then
                        player.subsidies = player.subsidies + share
                        player.total = player.total + share
                        player.subsidyKinds[info.kind] = true
                        tinsert(player.subsidyDetails, {
                            row = row,
                            name = expense.name,
                            kind = info.kind,
                            money = share,
                        })
                    end
                end
            end
        end
    end

    for _, player in ipairs(result.players) do
        for kind in pairs(player.subsidyKinds) do
            result.subsidyCounts[kind] = result.subsidyCounts[kind] + 1
        end
        local party = result.parties[player.subgroup] or result.parties[1]
        party.wage = party.wage + player.wageAfterFine
        party.subsidies = party.subsidies + player.subsidies
        party.fine = party.fine + player.fineDeduction
        party.total = party.total + player.total
    end
    return result
end

function BG.GetFenGWages(FB)
    local result = BG.CalculateFenG(FB)
    if not result or not result.hasRoster then return end
    return result.wages[1], result.participants
end

function BG.SyncFenGSummary(FB)
    FB = FB or BG.FB1
    local result = BG.CalculateFenG(FB)
    if not result or not result.hasRoster or not BG.Frame or not BG.Frame[FB] then return end
    local summary = BG.Frame[FB]["boss" .. Maxb[FB] + 2]
    if not summary then return end
    local expenseText = tostring(result.totalExpenses)
    if summary.jine2:GetText() ~= expenseText then summary.jine2:SetText(expenseText) end
    local netText = tostring(result.netIncome)
    if summary.jine3:GetText() ~= netText then summary.jine3:SetText(netText) end
end

function BG.RefreshFenG(FB)
    FB = FB or BG.FB1
    BG.SyncFenGSummary(FB)
    if BG.FenGMainFrame and BG.FenGMainFrame:IsShown() and BG.UpdateFenGFrame then
        BG.UpdateFenGFrame()
    end
end

function BG.GetFenGTradeInfo(name, FB)
    local result = BG.CalculateFenG(FB)
    if not result or not result.hasRoster then return end
    local player = result.playerByName[name]
    if not player then return end
    return player, result.parties[player.subgroup], result
end

local function CreateTradeContext(name, amount, mode, members, FB)
    amount = RoundMoney(amount)
    return {
        FB = FB or BG.FB1,
        name = name,
        amount = amount,
        copper = floor(amount * 10000 + 0.5),
        mode = mode or "player",
        members = BG.Copy(members or { name }),
    }
end

function BG.PrepareFenGTrade(name, amount, mode, members, FB)
    local context = CreateTradeContext(name, amount, mode, members, FB)
    BG.fenGTradeContext = context
    return context
end

local function StartTrade(context)
    BG.fenGTradeContext = context
    pendingTrade = nil
    InitiateTrade(context.name)
end

function BG.StartFenGTrade(name, amount, mode, members, FB)
    FB = FB or BG.FB1
    amount = RoundMoney(amount)
    if amount <= 0 then
        BG.SendSystemMessage(L["分金金额必须大于0。"])
        return
    end
    if name == BG.myName then
        BG.SendSystemMessage(L["不能向自己发起分金交易。"])
        return
    end
    if not IsInRaid(1) or BG.raidRosterIsOnline[name] == nil or BG.raidRosterIsOnline[name] == false then
        BG.SendSystemMessage(format(L["%s已离线或不在当前团队，无法交易。"], SetClassCFF(name)))
        return
    end
    if TradeFrame and TradeFrame:IsShown() then
        BG.SendSystemMessage(L["请先完成当前交易。"])
        return
    end
    local context = CreateTradeContext(name, amount, mode, members, FB)
    local db = GetDB(FB)
    local paidName = db and db.paid[name] and name or nil
    if db and context.mode == "party" and not paidName then
        for _, memberName in ipairs(context.members) do
            if db.paid[memberName] then
                paidName = memberName
                break
            end
        end
    end
    if db and paidName then
        pendingTrade = context
        StaticPopup_Show("BiaoGe_FenG_ReTrade", SetClassCFF(paidName), BG.FormatFenGMoney(db.paid[paidName].amount))
        return
    end
    StartTrade(context)
end

function BG.CompleteFenGTrade(trade)
    local context = BG.fenGTradeContext
    if not context or not trade or not SameName(trade.target, context.name) then return end
    local copper = trade.playermoneyCopper
    if copper == nil and trade.playermoney then copper = trade.playermoney * 10000 end
    if copper ~= context.copper then return end
    local db = GetDB(context.FB)
    if not db then return end
    if context.mode == "party" then
        local result = BG.CalculateFenG(context.FB)
        for _, name in ipairs(context.members) do
            local player = result and result.playerByName[name]
            db.paid[name] = {
                amount = player and player.total or 0,
                time = GetServerTime(),
                mode = "party",
                payer = context.name,
            }
        end
        BG.SendSystemMessage(format(L["已将小队分金%s金交给%s。"], BG.FormatFenGMoney(context.amount), SetClassCFF(context.name)))
    else
        db.paid[context.name] = {
            amount = context.amount,
            time = GetServerTime(),
            mode = "player",
            payer = context.name,
        }
        BG.SendSystemMessage(format(L["已向%s发放工资%s金。"], SetClassCFF(context.name), BG.FormatFenGMoney(context.amount)))
    end
    BG.fenGTradeContext = nil
    BG.RefreshFenG(context.FB)
end

local function AddReportLine(messages, text)
    tinsert(messages, { text })
end

function BG.GetFenGReport()
    local FB = BG.FB1
    local result = BG.CalculateFenG(FB)
    if not result then return end
    local options = GetOptions()
    local messages = {}
    AddReportLine(messages, BG.STC_w1(L["———分金账单———"]))
    AddReportLine(messages, BG.STC_w1(format(L["表格：%s"], BG.GetFBinfo(FB, "shortName"))))
    AddReportLine(messages, BG.STC_g1(format(L["总收入：%s金"], BG.FormatFenGMoney(result.totalIncome))))
    AddReportLine(messages, BG.STC_r1(format(L["总支出：%s金"], BG.FormatFenGMoney(result.totalExpenses))))
    AddReportLine(messages, BG.STC_b1(format(L["净收入：%s金"], BG.FormatFenGMoney(result.netIncome))))
    AddReportLine(messages, BG.STC_y1(format(L["人数：%s人"], result.participants)))
    AddReportLine(messages, BG.STC_y1(format(L["人均：%s金"], BG.FormatFenGMoney(result.theoreticalWage))))

    if options.broadcastUnsold then
        local unsold = {}
        for b = 1, Maxb[FB] - 1 do
            local boss = BiaoGe[FB]["boss" .. b] or {}
            for i = 1, BG.GetMaxi(FB, b) do
                local item = boss["zhuangbei" .. i]
                local buyer = boss["maijia" .. i]
                local money = tonumber(boss["jine" .. i]) or 0
                if item and item ~= "" and (not buyer or buyer == "") and money == 0 then
                    tinsert(unsold, item)
                end
            end
        end
        if #unsold > 0 then
            AddReportLine(messages, BG.STC_w1(L["———流拍物品———"]))
            for i = 1, #unsold, 2 do
                AddReportLine(messages, unsold[i] .. (unsold[i + 1] and "，" .. unsold[i + 1] or ""))
            end
        end
    end

    if options.broadcastDetails then
        local hasExpenses
        for _, expense in ipairs(result.expenses) do
            if expense.money ~= 0 then
                hasExpenses = true
                break
            end
        end
        if hasExpenses then
            AddReportLine(messages, BG.STC_w1(L["———补贴/支出明细———"]))
            for _, expense in ipairs(result.expenses) do
                if expense.money ~= 0 then
                    if #expense.recipients == 0 then
                        AddReportLine(messages, BG.STC_g1(format(L["%s：%s金"], expense.name, BG.FormatFenGMoney(expense.money))))
                    else
                        local shares = {}
                        for _, name in ipairs(expense.recipients) do
                            tinsert(shares, format("%s=%s", BG.SPN(name), BG.FormatFenGMoney(expense.shares[name] or 0)))
                        end
                        for i = 1, #shares, 4 do
                            AddReportLine(messages, BG.STC_g1(format(L["%s：%s金（%s）"], expense.name,
                                BG.FormatFenGMoney(expense.money), table.concat(shares, "，", i, min(i + 3, #shares)))))
                        end
                    end
                end
            end
        end
        local fineBoss = BiaoGe[FB]["boss" .. Maxb[FB]] or {}
        local hasFine
        for i = 1, BG.GetMaxi(FB, Maxb[FB]) do
            local money = tonumber(fineBoss["jine" .. i]) or 0
            if money ~= 0 then
                if not hasFine then
                    AddReportLine(messages, BG.STC_r1(L["———罚款明细———"]))
                    AddReportLine(messages, BG.STC_r1(format(L["总罚款：%s金（工资内扣）"], BG.FormatFenGMoney(result.fineIncome))))
                    hasFine = true
                end
                AddReportLine(messages, BG.STC_r1(format("%s %s %s金", fineBoss["zhuangbei" .. i] or L["罚款"],
                    fineBoss["maijia" .. i] or L["未知买家"], BG.FormatFenGMoney(money))))
            end
        end
    end

    if options.broadcastParties then
        AddReportLine(messages, BG.STC_w1(L["———小队分金———"]))
        for _, party in ipairs(result.parties) do
            if #party.members > 0 then
                AddReportLine(messages, BG.STC_y1(format(L["%s队：%s金（工资%s，补贴%s）"], party.id,
                    BG.FormatFenGMoney(party.total), BG.FormatFenGMoney(party.wage), BG.FormatFenGMoney(party.subsidies))))
            end
        end
    end
    if options.broadcastPlayers then
        AddReportLine(messages, BG.STC_w1(L["———个人分金明细———"]))
        for _, player in ipairs(result.players) do
            local details = {}
            if player.subsidies > 0 then
                tinsert(details, L["补贴"] .. BG.FormatFenGMoney(player.subsidies))
            end
            if player.fine > 0 then
                tinsert(details, L["罚款"] .. BG.FormatFenGMoney(player.fine))
            end
            local text = format("%s：%s金", BG.SPN(player.name), BG.FormatFenGMoney(player.total))
            if #details > 0 then
                text = text .. format("（%s）", table.concat(details, " "))
            end
            AddReportLine(messages, BG.STC_b1(text))
        end
    end
    return messages
end

function BG.SendFenGReport()
    local messages = BG.GetFenGReport()
    for _, group in ipairs(messages) do
        for index, text in ipairs(group) do
            group[index] = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        end
    end
    BG.After(.2, function()
        BG.SendMsgToRaid(messages)
    end)
end

StaticPopupDialogs["BiaoGe_FenG_ReTrade"] = {
    text = L["%s已有分金记录（%s金），仍要再次发起交易吗？"],
    button1 = L["是"],
    button2 = L["否"],
    OnAccept = function()
        if pendingTrade then StartTrade(pendingTrade) end
    end,
    OnCancel = function() pendingTrade = nil end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
}

function BG.CreateFenGExpenseMode(edit)
    local FB = edit.FB
    local row = edit.i
    local dropdown = LibBG:Create_UIDropDownMenu(nil, edit)
    dropdown:SetPoint("LEFT", edit, "RIGHT", 2, 0)
    LibBG:UIDropDownMenu_SetWidth(dropdown, 42)
    LibBG:UIDropDownMenu_SetAnchor(dropdown, 0, 0, "TOP", dropdown, "BOTTOM")
    edit.expenseModeDropDown = dropdown

    local function RefreshText()
        local info = BG.GetFenGExpenseInfo(FB, row)
        LibBG:UIDropDownMenu_SetText(dropdown, info and info.mode == "each" and L["每人"] or L["总额"])
    end
    LibBG:UIDropDownMenu_Initialize(dropdown, function()
        local info = BG.GetFenGExpenseInfo(FB, row)
        local current = info and info.mode or "total"
        for _, value in ipairs({
            { "total", L["总额"], L["当前金额是该项补贴的总池，由全部领取人平分。"], L["百分比金额先按总收入计算总池，再由领取人平分。"] },
            { "each", L["每人"], L["当前金额是每名领取人的补贴，总支出按领取人数累计。"], L["百分比金额先按总收入计算每人所得，再乘以领取人数。"] },
        }) do
            local item = LibBG:UIDropDownMenu_CreateInfo()
            item.text = value[2]
            item.checked = current == value[1]
            item.tooltipTitle = value[2]
            item.tooltipText = value[3] .. "\n" .. value[4]
            item.func = function()
                BG.SetFenGExpenseBilling(row, value[1], FB)
                RefreshText()
                BG.RefreshFenG(FB)
                LibBG:CloseDropDownMenus()
            end
            LibBG:UIDropDownMenu_AddButton(item)
        end
    end)
    dropdown:HookScript("OnEnter", function(self)
        local info = BG.GetFenGExpenseInfo(FB, row)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
        GameTooltip:ClearLines()
        if info then
            GameTooltip:AddLine(format(L["共%s人，合计支出：%s金"], info.count,
                BG.FormatFenGMoney(info.total)), 0, 1, 0)
        end
        GameTooltip:Show()
    end)
    dropdown:HookScript("OnLeave", GameTooltip_Hide)
    RefreshText()
    return dropdown
end

local function CreateText(parent, text, size, color)
    local font = parent:CreateFontString()
    font:SetFont(BIAOGE_TEXT_FONT, size or 14, "OUTLINE")
    font:SetText(text or "")
    if color then font:SetTextColor(RGB(color)) end
    return font
end

local function CreatePanel(parent)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetBackdrop({
        bgFile = "Interface/ChatFrame/ChatFrameBackground",
        edgeFile = "Interface/ChatFrame/ChatFrameBackground",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0, 0, 0, 0.18)
    frame:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.8)
    return frame
end

local function SetTooltip(frame, title, lines)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
        GameTooltip:ClearLines()
        GameTooltip:AddLine(title, 1, 1, 1, true)
        if type(lines) == "function" then lines = lines() end
        for _, line in ipairs(lines or {}) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function CreateCheck(parent, text, point, callback)
    local check = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
    check:SetSize(22, 22)
    check:SetPoint(unpack(point))
    check.Text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
    check.Text:SetText(text)
    check.Text:SetTextColor(1, 0.82, 0)
    check:SetHitRectInsets(0, -check.Text:GetStringWidth(), 0, 0)
    check:SetScript("OnClick", function(self)
        callback(self:GetChecked() and true or false)
        BG.PlaySound(1)
    end)
    return check
end

local function CreateDropDown(name, parent, point, width, values, getValue, setValue)
    local dropdown = LibBG:Create_UIDropDownMenu(name, parent)
    dropdown:SetPoint(unpack(point))
    LibBG:UIDropDownMenu_SetWidth(dropdown, width)
    LibBG:UIDropDownMenu_Initialize(dropdown, function()
        for _, value in ipairs(values) do
            local info = LibBG:UIDropDownMenu_CreateInfo()
            info.text = value.text
            info.checked = getValue() == value.value
            info.func = function()
                setValue(value.value)
                LibBG:UIDropDownMenu_SetText(dropdown, value.text)
            end
            LibBG:UIDropDownMenu_AddButton(info)
        end
    end)
    dropdown.Refresh = function()
        for _, value in ipairs(values) do
            if getValue() == value.value then
                LibBG:UIDropDownMenu_SetText(dropdown, value.text)
                break
            end
        end
    end
    dropdown.Refresh()
    return dropdown
end

local function GetClassColor(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return 1, 1, 1
end

local function GetRoleInfo(player)
    local member = player.member or player
    if IsAutoRecipient(member, "T") then return "T", "00BFFF" end
    if IsAutoRecipient(member, "N") then return "N", "00FF00" end
    return "", "FFFFFF"
end

local function FitNameText(font)
    for size = 13, 10, -1 do
        font:SetFont(BIAOGE_TEXT_FONT, size, "OUTLINE")
        if not font:IsTruncated() then break end
    end
end

local function GetRateText(rate)
    if rate == 2 then return L["双工"] end
    if rate == 0.5 then return L["半工"] end
    if rate == 0 then return L["不分"] end
    return L["全工"]
end

local function NotifyPlayer(player)
    if not player then return end
    if BG.raidRosterIsOnline[player.name] == nil or BG.raidRosterIsOnline[player.name] == false then
        BG.SendSystemMessage(format(L["%s已离线或不在当前团队，无法通知。"], player.name))
        return
    end
    if player.fine > 0 then
        SendChatMessage(format(L["[BGLite分金] 工资%s - 罚款%s + 补贴%s = %s金。"], BG.FormatFenGMoney(player.wage),
            BG.FormatFenGMoney(player.fine), BG.FormatFenGMoney(player.subsidies), BG.FormatFenGMoney(player.total)),
            "WHISPER", nil, player.name)
    else
        SendChatMessage(format(L["[BGLite分金] 工资%s + 补贴%s = %s金。"], BG.FormatFenGMoney(player.wage),
            BG.FormatFenGMoney(player.subsidies), BG.FormatFenGMoney(player.total)), "WHISPER", nil, player.name)
    end
    if player.remainingFine > 0 then
        SendChatMessage(format(L["[罚款] 尚有%s金未从工资抵扣。"], BG.FormatFenGMoney(player.remainingFine)),
            "WHISPER", nil, player.name)
    end
    for _, detail in ipairs(player.subsidyDetails) do
        SendChatMessage(format(L["[补贴] %s：%s金"], detail.name, BG.FormatFenGMoney(detail.money)),
            "WHISPER", nil, player.name)
    end
    if player.debt > 0 then
        SendChatMessage(format(L["[欠款] 当前账单尚有%s金欠款。"], BG.FormatFenGMoney(player.debt)),
            "WHISPER", nil, player.name)
    end
end

local function CreateAllocationFrame(main)
    local frame = CreateFrame("Frame", "BiaoGe_FenGAllocation", UIParent, "BackdropTemplate")
    frame:SetSize(850, 570)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetBackdrop({
        bgFile = "Interface/ChatFrame/ChatFrameBackground",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0, 0, 0, 0.95)
    frame:SetBackdropBorderColor(1, 1, 1, 1)
    frame:SetScript("OnMouseDown", function(self) self:StartMoving() end)
    frame:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)
    frame:Hide()
    tinsert(UISpecialFrames, "BiaoGe_FenGAllocation")
    main:HookScript("OnHide", function() frame:Hide() end)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    local title = CreateText(frame, L["补贴分配"], 17, "00BFFF")
    title:SetPoint("TOP", 0, -10)
    local currentText = CreateText(frame, "", 15, "FFFF00")
    currentText:SetPoint("TOPLEFT", 18, -42)
    local hint = CreateText(frame, L["左侧选择支出，右侧勾选领取人"], 13, "AAAAAA")
    hint:SetPoint("TOPRIGHT", -45, -44)

    local left, leftChild = BG.CreateScrollFrame(frame, 350, 410)
    left:SetPoint("TOPLEFT", 15, -72)
    local right, rightChild = BG.CreateScrollFrame(frame, 450, 410)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)

    frame.expenseButtons = {}
    frame.playerButtons = {}
    for i = 1, 40 do
        local button = BG.CreateButton(leftChild)
        button:SetSize(315, 25)
        button:SetPoint("TOPLEFT", 0, -(i - 1) * 27)
        button:GetFontString():SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
        button:GetFontString():SetJustifyH("LEFT")
        button.row = i
        button:SetScript("OnClick", function(self)
            frame.selectedRow = self.row
            frame:Refresh()
            BG.PlaySound(1)
        end)
        frame.expenseButtons[i] = button
    end
    for i = 1, 40 do
        local button = CreateFrame("CheckButton", nil, rightChild, "ChatConfigCheckButtonTemplate")
        button:SetSize(20, 20)
        button:SetPoint("TOPLEFT", i > 20 and 215 or 0, -((i - 1) % 20) * 20)
        button.Text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
        button.RoleText = CreateText(button, "", 13)
        button.RoleText:SetPoint("LEFT", button, "RIGHT", 0, 0)
        button.RoleText:SetWidth(16)
        button.Text:ClearAllPoints()
        button.Text:SetPoint("LEFT", button.RoleText, "RIGHT", 2, 0)
        button:SetHitRectInsets(0, -180, 0, 0)
        button:SetScript("OnClick", function(self)
            if not self.name or not frame.selectedKind then return end
            BG.ToggleFenGRecipient(frame.selectedRow, self.name, frame.selectedKind)
            BG.RefreshFenG()
            BG.PlaySound(1)
        end)
        frame.playerButtons[i] = button
    end

    local manual = CreateCheck(frame, L["仅使用手工名单（关闭为职责自动+手工调整）"], { "BOTTOMLEFT", frame, "BOTTOMLEFT", 15, 70 }, function(checked)
        if frame.selectedRow then
            BG.SetFenGExpenseManual(frame.selectedRow, checked)
            BG.RefreshFenG()
        end
    end)
    frame.manual = manual

    local all = BG.CreateButton(frame)
    all:SetSize(80, 25)
    all:SetPoint("BOTTOMLEFT", 15, 35)
    all:SetText(L["全选"])
    all:SetScript("OnClick", function()
        local db = GetDB(BG.FB1)
        if not db or not frame.selectedRow then return end
        BG.SetFenGExpenseManual(frame.selectedRow, true)
        local config = GetExpenseConfig(db, frame.selectedRow)
        for _, member in ipairs(GetRoster(BG.FB1)) do config.recipients[member.name] = true end
        BG.RefreshFenG()
    end)
    local clear = BG.CreateButton(frame)
    clear:SetSize(80, 25)
    clear:SetPoint("LEFT", all, "RIGHT", 8, 0)
    clear:SetText(L["清空"])
    clear:SetScript("OnClick", function()
        if not frame.selectedRow then return end
        BG.SetFenGExpenseManual(frame.selectedRow, true)
        BG.RefreshFenG()
    end)
    local reset = BG.CreateButton(frame)
    reset:SetSize(120, 25)
    reset:SetPoint("LEFT", clear, "RIGHT", 8, 0)
    reset:SetText(L["重置为自动"])
    reset:SetScript("OnClick", function()
        if not frame.selectedRow then return end
        BG.ResetFenGExpense(frame.selectedRow)
        BG.RefreshFenG()
    end)
    local countText = CreateText(frame, "", 13, "00FF00")
    countText:SetPoint("BOTTOMRIGHT", -20, 42)
    frame.countText = countText

    function frame:Refresh()
        local result = BG.CalculateFenG(BG.FB1)
        if not result then return end
        if not self.selectedRow and result.expenses[1] then self.selectedRow = result.expenses[1].row end
        local selectedExpense
        for _, expense in ipairs(result.expenses) do
            if expense.row == self.selectedRow then selectedExpense = expense end
        end
        if not selectedExpense then
            self.selectedRow = result.expenses[1] and result.expenses[1].row or nil
            selectedExpense = result.expenses[1]
        end
        self.selectedKind = selectedExpense and selectedExpense.kind or nil
        for i, button in ipairs(self.expenseButtons) do
            local expense = result.expenses[i]
            if expense then
                button:Show()
                button:SetText(format("%s  %s金  [%s人]", expense.name, BG.FormatFenGMoney(expense.money), #expense.recipients))
                button:SetBackdropBorderColor(expense.row == self.selectedRow and 0 or 0.35,
                    expense.row == self.selectedRow and 1 or 0.35, 0.35, 1)
            else
                button:Hide()
            end
        end
        leftChild:SetHeight(max(left:GetHeight(), #result.expenses * 27 + 5))
        local selected = {}
        if selectedExpense then
            for _, name in ipairs(selectedExpense.recipients) do selected[name] = true end
            currentText:SetText(format(L["当前：%s，合计%s金"], selectedExpense.name, BG.FormatFenGMoney(selectedExpense.money)))
            local config = GetExpenseConfig(result.db, selectedExpense.row)
            manual:SetChecked(config.manual and true or false)
            countText:SetText(format(L["已选%s人"], #selectedExpense.recipients))
        else
            currentText:SetText(L["当前账本没有支出项目。"])
            manual:SetChecked(false)
            countText:SetText("")
        end
        for i, button in ipairs(self.playerButtons) do
            local member = result.roster[i]
            if member then
                button:Show()
                button.name = member.name
                local roleText, roleColor = GetRoleInfo(member)
                button.RoleText:SetText(roleText)
                button.RoleText:SetTextColor(RGB(roleColor))
                button.Text:SetText(BG.SPN(member.name))
                button.Text:SetTextColor(GetClassColor(member.class))
                button:SetChecked(selected[member.name] and true or false)
                button:SetEnabled(selectedExpense ~= nil)
            else
                button.name = nil
                button:Hide()
            end
        end
        rightChild:SetHeight(right:GetHeight())
    end
    frame:SetScript("OnShow", frame.Refresh)
    return frame
end

local function CreateStatRow(parent, rightFrame, definitions, y)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 10, y)
    row:SetPoint("RIGHT", rightFrame, "LEFT", -10, 0)
    row:SetHeight(34)
    row.items = {}
    for index, definition in ipairs(definitions) do
        local item = CreateFrame("Button", nil, row)
        item:SetHeight(34)
        item:SetPoint("TOPLEFT", index == 1 and row or row.items[index - 1], index == 1 and "TOPLEFT" or "TOPRIGHT",
            index == 1 and 0 or 4, 0)
        item.bg = item:CreateTexture(nil, "BACKGROUND")
        item.bg:SetAllPoints()
        item.bg:SetTexture("Interface\\Buttons\\WHITE8x8")
        item.bg:SetColorTexture(.08, .12, .20, .32)
        item.label = CreateText(item, definition.label, 14, definition.labelColor or "94A3B8")
        item.label:SetPoint("LEFT", 8, 0)
        item.label:SetJustifyH("LEFT")
        item.value = CreateText(item, "0", 15, definition.valueColor or "F8FAFC")
        item.value:SetPoint("RIGHT", -8, 0)
        item.value:SetJustifyH("RIGHT")
        item.value:SetWordWrap(false)
        SetTooltip(item, definition.tooltipTitle or definition.label,
            definition.tooltipLines or { definition.tooltip })
        item:HookScript("OnEnter", function() item.bg:SetColorTexture(.12, .20, .32, .55) end)
        item:HookScript("OnLeave", function() item.bg:SetColorTexture(.08, .12, .20, .32) end)
        row.items[index] = item
    end
    local function Layout()
        local spacing = 4
        local width = max(1, row:GetWidth() - (#row.items - 1) * spacing) / #row.items
        for _, item in ipairs(row.items) do item:SetWidth(width) end
    end
    row:SetScript("OnSizeChanged", Layout)
    BG.After(0, Layout)
    function row:SetValues(values)
        for index, value in ipairs(values) do self.items[index].value:SetText(value) end
    end
    return row
end

local function CreateFenGUI()
    local frame = BG.FenGMainFrame
    if not frame or frame.fenGInitialized then return end
    frame.fenGInitialized = true
    BG.BackBiaoGe(frame)

    local ledgerText = CreateText(frame, "", 15, "00FF00")
    ledgerText:SetPoint("TOPLEFT", 20, -34)
    local stateText = CreateText(frame, "", 13, "AAAAAA")
    stateText:SetPoint("LEFT", ledgerText, "RIGHT", 12, 0)
    local allocationButton = BG.CreateButton(frame)
    allocationButton:SetSize(120, 25)
    allocationButton:SetPoint("TOPRIGHT", -20, -28)
    allocationButton:SetText(L["补贴分配"])
    SetTooltip(allocationButton, L["补贴分配"], { L["金额读取当前表格支出区，可设置自动职责或手工领取人。"] })

    local grid = CreateFrame("Frame", nil, frame)
    grid:SetPoint("TOPLEFT", 12, -62)
    grid:SetPoint("TOPRIGHT", -12, -62)
    grid:SetHeight(350)
    frame.groups = {}
    frame.playerRows = {}

    for subgroup = 1, 8 do
        local group = CreatePanel(grid)
        group:SetHeight(156)
        group.id = subgroup
        frame.groups[subgroup] = group
        local trade = BG.CreateButton(group)
        trade:SetSize(38, 19)
        trade:SetPoint("TOPLEFT", 4, -3)
        trade:SetText(L["发放"])
        trade:GetFontString():SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
        group.trade = trade
        local title = CreateText(group, format(L["%s队"], subgroup), 14, "00FF00")
        title:SetPoint("LEFT", trade, "RIGHT", 5, 0)
        group.title = title
        local total = CreateText(group, "", 13, "FFFFFF")
        total:SetPoint("TOPRIGHT", -6, -4)
        group.total = total
        group.rows = {}
        frame.playerRows[subgroup] = group.rows

        trade:SetScript("OnClick", function()
            local result = BG.CalculateFenG(BG.FB1)
            local party = result and result.parties[subgroup]
            if not party or #party.members == 0 then return end
            local payer = result.db.partyPayers[subgroup]
            if not payer then
                BG.SendSystemMessage(format(L["请先选择%s队的分金人。"], subgroup))
                return
            end
            local members = {}
            for _, player in ipairs(party.members) do tinsert(members, player.name) end
            BG.StartFenGTrade(payer, party.total, "party", members)
        end)
        SetTooltip(trade, L["发放小队工资"], { L["先点击成员左侧圆圈选择分金人，再把小队合计交易给该成员。"] })

        for index = 1, 5 do
            local row = CreateFrame("Frame", nil, group)
            row:SetHeight(24)
            row:SetPoint("TOPLEFT", 4, -25 - (index - 1) * 25)
            row:SetPoint("TOPRIGHT", -4, -25 - (index - 1) * 25)
            group.rows[index] = row

            local payer = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
            payer:SetSize(18, 18)
            payer:SetPoint("LEFT", 0, 0)
            payer:SetScript("OnClick", function()
                if row.player then
                    BG.SetFenGPartyPayer(subgroup, row.player.name)
                    BG.RefreshFenG()
                end
            end)
            SetTooltip(payer, L["设为小队分金人"], { L["小队合计将交易给选中的成员。"] })
            row.payer = payer

            local tradeButton = BG.CreateButton(row)
            tradeButton:SetSize(20, 18)
            tradeButton:SetPoint("LEFT", payer, "RIGHT", 1, 0)
            tradeButton:SetText("G")
            tradeButton:GetFontString():SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
            tradeButton:SetScript("OnClick", function()
                if row.player then BG.StartFenGTrade(row.player.name, row.player.total, "player") end
            end)
            row.trade = tradeButton

            local rate = BG.CreateButton(row)
            rate:SetSize(35, 18)
            rate:SetPoint("LEFT", tradeButton, "RIGHT", 2, 0)
            rate:GetFontString():SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
            rate:SetScript("OnClick", function()
                if not row.player then return end
                local current = row.player.rate
                for i, value in ipairs(RATES) do
                    if value == current then
                        BG.SetFenGRate(row.player.name, RATES[i % #RATES + 1])
                        break
                    end
                end
                BG.RefreshFenG()
            end)
            SetTooltip(rate, L["工资倍率"], { L["点击依次切换：全工、双工、半工、不分金。"] })
            row.rate = rate

            local subsidy = BG.CreateButton(row)
            subsidy:SetSize(22, 18)
            subsidy:SetPoint("LEFT", rate, "RIGHT", 2, 0)
            subsidy:GetFontString():SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
            subsidy:SetScript("OnClick", function() frame.allocationFrame:Show() end)
            subsidy:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                GameTooltip:ClearLines()
                GameTooltip:AddLine(L["补贴明细"], 1, 1, 1)
                if row.player and #row.player.subsidyDetails > 0 then
                    for _, detail in ipairs(row.player.subsidyDetails) do
                        GameTooltip:AddLine(format("%s：%s金", detail.name, BG.FormatFenGMoney(detail.money)), 1, 0.82, 0)
                    end
                else
                    GameTooltip:AddLine(L["当前没有补贴，点击打开分配面板。"], 1, 0.82, 0, true)
                end
                GameTooltip:Show()
            end)
            subsidy:SetScript("OnLeave", GameTooltip_Hide)
            row.subsidy = subsidy

            local role = CreateText(row, "", 13)
            role:SetPoint("LEFT", subsidy, "RIGHT", 3, 0)
            role:SetWidth(16)
            row.role = role
            local nameButton = CreateFrame("Button", nil, row)
            nameButton:SetPoint("LEFT", role, "RIGHT", 2, 0)
            nameButton:SetPoint("RIGHT", -72, 0)
            nameButton:SetHeight(22)
            local nameText = CreateText(nameButton, "", 13)
            nameText:SetAllPoints()
            nameText:SetJustifyH("LEFT")
            nameText:SetWordWrap(false)
            row.name = nameText
            nameButton:SetScript("OnClick", function(_, button)
                if button == "RightButton" and row.player then NotifyPlayer(row.player) end
            end)
            nameButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            nameButton:SetScript("OnEnter", function(self)
                if not row.player then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                GameTooltip:ClearLines()
                GameTooltip:AddLine(BG.SPN(row.player.name), 1, 1, 1)
                GameTooltip:AddLine(format(L["工资：%s金"], BG.FormatFenGMoney(row.player.wage)), 1, 0.82, 0)
                if row.player.fine > 0 then
                    GameTooltip:AddLine(format(L["罚款：%s金"], BG.FormatFenGMoney(row.player.fine)), 1, 0, 0)
                    GameTooltip:AddLine(format(L["扣款后工资：%s金"], BG.FormatFenGMoney(row.player.wageAfterFine)), 1, 0.82, 0)
                    if row.player.remainingFine > 0 then
                        GameTooltip:AddLine(format(L["未抵扣罚款：%s金"], BG.FormatFenGMoney(row.player.remainingFine)), 1, 0, 0)
                    end
                end
                GameTooltip:AddLine(format(L["补贴：%s金"], BG.FormatFenGMoney(row.player.subsidies)), 1, 0.82, 0)
                GameTooltip:AddLine(format(L["应发：%s金"], BG.FormatFenGMoney(row.player.total)), 0, 1, 0)
                if row.player.debt > 0 then
                    GameTooltip:AddLine(format(L["欠款：%s金（交易时确认扣减）"], BG.FormatFenGMoney(row.player.debt)), 1, 0, 0)
                end
                if row.player.paid then
                    GameTooltip:AddLine(format(L["已发放：%s金"], BG.FormatFenGMoney(row.player.paid.amount)), 0, 1, 0)
                end
                GameTooltip:AddLine(AddTexture("RIGHT") .. L["发送个人明细"], 1, 0.82, 0)
                GameTooltip:Show()
            end)
            nameButton:SetScript("OnLeave", GameTooltip_Hide)
            row.nameButton = nameButton

            local paid = row:CreateTexture(nil, "OVERLAY")
            paid:SetSize(14, 14)
            paid:SetPoint("RIGHT", -70, 0)
            paid:SetTexture("interface/raidframe/readycheck-ready")
            paid:Hide()
            row.paid = paid
            local money = CreateText(row, "", 13, "FFFF00")
            money:SetPoint("RIGHT", -2, 0)
            money:SetWidth(68)
            money:SetJustifyH("RIGHT")
            row.money = money
            row:Hide()
        end
    end

    local function LayoutGroups()
        local spacing = 8
        local width = (grid:GetWidth() - spacing * 3) / 4
        for subgroup, group in ipairs(frame.groups) do
            group:ClearAllPoints()
            group:SetWidth(width)
            if subgroup == 1 then
                group:SetPoint("TOPLEFT", 0, 0)
            elseif subgroup == 5 then
                group:SetPoint("TOPLEFT", frame.groups[1], "BOTTOMLEFT", 0, -12)
            else
                group:SetPoint("TOPLEFT", frame.groups[subgroup - 1], "TOPRIGHT", spacing, 0)
            end
        end
        if BG.UpdateFenGFrame then BG.UpdateFenGFrame() end
    end
    grid:SetScript("OnSizeChanged", LayoutGroups)
    LayoutGroups()

    local stats = CreatePanel(frame)
    stats:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -8)
    stats:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 122)
    local controls = CreatePanel(stats)
    controls:SetPoint("TOPRIGHT", -6, -6)
    controls:SetPoint("BOTTOMRIGHT", -6, 6)
    controls:SetWidth(210)

    local totalText = CreateText(stats, "", 14, "00FF00")
    totalText:SetPoint("TOPLEFT", 10, -10)
    frame.totalText = totalText
    local totalHotspot = CreateFrame("Button", nil, stats)
    totalHotspot:SetPoint("TOPLEFT", totalText)
    totalHotspot:SetPoint("BOTTOMRIGHT", totalText, "BOTTOMRIGHT", 0, 0)
    totalHotspot:SetFrameLevel(stats:GetFrameLevel() + 2)
    SetTooltip(totalHotspot, L["总人数"], { L["当前分金名单中的玩家总数，包含不分钱成员。"] })
    frame.totalHotspot = totalHotspot
    frame.classTexts = {}
    frame.classIcons = {}
    frame.classHotspots = {}
    local previous
    for _, class in ipairs(CLASS_ORDER) do
        local icon = stats:CreateTexture(nil, "ARTWORK")
        icon:SetSize(17, 17)
        icon:SetTexture("Interface/TargetingFrame/UI-Classes-Circles")
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then icon:SetTexCoord(unpack(coords)) end
        if previous then
            icon:SetPoint("LEFT", previous, "RIGHT", 18, 0)
        else
            icon:SetPoint("LEFT", totalText, "RIGHT", 30, 0)
        end
        local count = CreateText(stats, "0", 13, "FFFFFF")
        count:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        frame.classIcons[class] = icon
        frame.classTexts[class] = count
        local className = L[CLASS_NAMES[class]] or class
        local hotspot = CreateFrame("Button", nil, stats)
        hotspot:SetPoint("TOPLEFT", icon)
        hotspot:SetPoint("BOTTOMRIGHT", count, 2, 0)
        hotspot:SetFrameLevel(stats:GetFrameLevel() + 2)
        SetTooltip(hotspot, className, function()
            return { format(L["职业人数：%s人"], count:GetText()) }
        end)
        frame.classHotspots[class] = hotspot
        previous = count
    end
    frame.rateRow = CreateStatRow(stats, controls, {
        { label = L["全工人数"], tooltip = L["工资倍率为1倍的成员人数。"] },
        { label = L["双工人数"], tooltip = L["工资倍率为2倍的成员人数。"] },
        { label = L["半工人数"], tooltip = L["工资倍率为0.5倍的成员人数。"] },
        { label = L["不分钱人数"], tooltip = L["工资倍率为0，不参与工资分配的成员人数。"] },
        { label = L["分钱人数"], tooltip = L["当前参与工资分配的人数，不包含不分钱成员。"] },
    }, -42)
    frame.subsidyRow = CreateStatRow(stats, controls, {
        { label = L["坦克人数"], tooltip = L["当前领取坦克补贴的人数，可在“补贴分配”中调整领取人。"] },
        { label = L["治疗人数"], tooltip = L["当前领取治疗补贴的人数，可在“补贴分配”中调整领取人。"] },
        { label = L["输出人数"], tooltip = L["当前领取输出补贴的人数，可在“补贴分配”中调整领取人。"] },
        { label = L["指挥人数"], tooltip = L["当前领取指挥补贴的人数，可在“补贴分配”中调整领取人。"] },
        { label = L["其他补贴人数"], tooltip = L["当前领取其他补贴的人数，可在“补贴分配”中调整领取人。"] },
    }, -84)
    frame.incomeRow = CreateStatRow(stats, controls, {
        { label = L["收入金额"], tooltip = L["装备、杂项等收入合计，不包含罚款。"], valueColor = "34D399" },
        { label = L["罚款金额"], tooltip = L["罚款从对应玩家的工资中扣除，不计入总收入。"], valueColor = "F87171" },
        { label = L["支出金额"], valueColor = "FBBF24", tooltipLines = function()
            local result = BG.CalculateFenG(BG.FB1)
            return { L["补贴及其他支出合计。"], format(L["已分配：%s金，未分配：%s金"],
                BG.FormatFenGMoney(result.allocatedExpenses), BG.FormatFenGMoney(result.unassignedExpenses)) }
        end },
        { label = L["净收入金额"], tooltip = L["总收入减去总支出后的可分配金额。"], valueColor = "38BDF8" },
    }, -146)
    frame.wageRow = CreateStatRow(stats, controls, {
        { label = L["人均工资"], tooltip = L["按净收入及工资倍率计算的基础人均金额，不含个人补贴和罚款。"] },
        { label = L["全工工资"], tooltip = L["全工成员的基础工资，不含个人补贴和罚款。"] },
        { label = L["双工工资"], tooltip = L["双工成员的基础工资，不含个人补贴和罚款。"] },
        { label = L["半工工资"], tooltip = L["半工成员的基础工资，不含个人补贴和罚款。"] },
    }, -188)
    local warningText = CreateText(stats, "", 13, "FF4040")
    warningText:SetPoint("TOPLEFT", frame.wageRow, "BOTTOMLEFT", 0, -10)
    warningText:SetPoint("RIGHT", controls, "LEFT", -10, 0)
    warningText:SetJustifyH("LEFT")
    warningText:SetWordWrap(true)
    frame.warningText = warningText

    local freeze = BG.CreateButton(controls)
    freeze:SetSize(130, 25)
    freeze:SetPoint("TOP", 0, -12)
    freeze:SetScript("OnClick", function()
        if not IsInRaid(1) or #(BG.raidRosterInfo or {}) == 0 then
            BG.SendSystemMessage(L["当前没有可冻结的团队名单。"])
            return
        end
        BG.FreezeFenGRoster()
        BG.RefreshFenG()
    end)
    SetTooltip(freeze, L["冻结队伍信息"], { L["冻结后新增、移动、退组和离线不改变分金名单。"] })
    frame.freeze = freeze
    local unfreeze = BG.CreateButton(controls)
    unfreeze:SetSize(55, 25)
    unfreeze:SetPoint("LEFT", freeze, "RIGHT", 5, 0)
    unfreeze:SetText(L["解除"])
    unfreeze:SetScript("OnClick", function()
        BG.UnfreezeFenGRoster()
        BG.RefreshFenG()
    end)
    frame.unfreeze = unfreeze
    local showMoney = BG.CreateButton(controls)
    showMoney:SetSize(130, 25)
    showMoney:SetPoint("TOP", freeze, "BOTTOM", 0, -14)
    showMoney:SetScript("OnClick", function()
        GetOptions().showMoney = not GetOptions().showMoney
        BG.UpdateFenGFrame()
    end)
    frame.showMoney = showMoney
    local unitLabel = CreateText(controls, L["分金单位"], 13, "FFFF00")
    unitLabel:SetPoint("TOPLEFT", showMoney, "BOTTOMLEFT", 0, -16)
    local unitDropDown = CreateDropDown("BiaoGeFenGUnitDropDown", controls,
        { "TOPLEFT", unitLabel, "BOTTOMLEFT", -15, -2 }, 80,
        {
            { text = GOLD_AMOUNT_SYMBOL, value = 1 },
            { text = SILVER_AMOUNT_SYMBOL, value = 2 },
            { text = COPPER_AMOUNT_SYMBOL, value = 3 },
        }, function() return GetOptions().unit end, function(value)
            GetOptions().unit = value
            BG.RefreshFenG()
        end)
    frame.unitDropDown = unitDropDown

    local send = BG.CreateButton(frame)
    send:SetSize(90, 25)
    send:SetPoint("BOTTOMLEFT", 30, 72)
    send:SetText(AddTexture("interface/common/voicechat-speaker") .. L["发送到"])
    send:SetScript("OnClick", function(self)
        BG.FrameHide(0)
        if BG.IsErrorSendChannel() then return end
        self:SetEnabled(false)
        C_Timer.After(3, function()
            self:SetEnabled(true)
        end)
        BG.SendFenGReport()
        BG.PlaySound(1)
    end)
    send:SetScript("OnEnter", function(self)
        local messages = BG.GetFenGReport()
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
        GameTooltip:ClearLines()
        for _, group in ipairs(messages or {}) do
            for _, text in ipairs(group) do GameTooltip:AddLine(text, 1, 1, 1, true) end
        end
        GameTooltip:SetClampedToScreen(false)
        GameTooltip:Show()
    end)
    send:SetScript("OnLeave", function()
        GameTooltip:Hide()
        GameTooltip:SetClampedToScreen(true)
    end)
    local channels = {
        { text = _G.RAID, value = "RAID" },
        { text = _G.GUILD, value = "GUILD" },
        { text = _G.SAY, value = "SAY" },
        { text = _G.YELL, value = "YELL" },
    }
    local channelDropDown = CreateDropDown("BiaoGeFenGChannelDropDown", frame,
        { "LEFT", send, "RIGHT", 8, 0 }, 65, channels,
        function() return BiaoGe.NotifyChannel or "RAID" end, function(value)
            BiaoGe.NotifyChannel = value
        end)
    frame.channelDropDown = channelDropDown
    frame.broadcastUnsold = CreateCheck(frame, L["流拍物品"], { "LEFT", channelDropDown, "RIGHT", 15, 0 }, function(checked)
        GetOptions().broadcastUnsold = checked
    end)
    frame.broadcastDetails = CreateCheck(frame, L["奖罚/补贴明细"], { "LEFT", frame.broadcastUnsold, "RIGHT", 70, 0 }, function(checked)
        GetOptions().broadcastDetails = checked
    end)
    frame.broadcastParties = CreateCheck(frame, L["小队分金"], { "LEFT", frame.broadcastDetails, "RIGHT", 115, 0 }, function(checked)
        GetOptions().broadcastParties = checked
    end)
    frame.broadcastPlayers = CreateCheck(frame, L["个人分金明细"], { "LEFT", frame.broadcastParties, "RIGHT", 75, 0 }, function(checked)
        GetOptions().broadcastPlayers = checked
    end)

    frame.allocationFrame = CreateAllocationFrame(frame)
    allocationButton:SetScript("OnClick", function()
        frame.allocationFrame:SetShown(not frame.allocationFrame:IsShown())
    end)

    function BG.UpdateFenGFrame()
        if not frame:IsShown() then return end
        local result = BG.CalculateFenG(BG.FB1)
        if not result then return end
        local options = GetOptions()
        ledgerText:SetText(format(L["当前账本：%s"], BG.GetFBinfo(BG.FB1, "shortName")))
        stateText:SetText(result.db.frozen and L["名单已冻结"] or L["实时团队名单"])
        for subgroup, group in ipairs(frame.groups) do
            local party = result.parties[subgroup]
            group.total:SetText(format("(%s)", BG.FormatFenGMoney(party.total)))
            group.total:SetShown(options.showMoney and #party.members > 0)
            local allPaid = #party.members > 0
            for _, player in ipairs(party.members) do
                if not player.paid then allPaid = false end
            end
            group.title:SetTextColor(0, allPaid and 1 or 0.7, 0)
            for index, row in ipairs(group.rows) do
                local player = party.members[index]
                row.player = player
                if player then
                    row:Show()
                    local roleText, roleColor = GetRoleInfo(player)
                    row.role:SetText(roleText)
                    row.role:SetTextColor(RGB(roleColor))
                    row.name:SetText(BG.SPN(player.name) or player.name)
                    row.nameButton:ClearAllPoints()
                    if roleText ~= "" then
                        row.nameButton:SetPoint("LEFT", row.role, "RIGHT", 2, 0)
                    else
                        row.nameButton:SetPoint("LEFT", row.subsidy, "RIGHT", 3, 0)
                    end
                    row.nameButton:SetPoint("RIGHT", -72, 0)
                    FitNameText(row.name)
                    local r, g, b = GetClassColor(player.class)
                    if player.online == false then r, g, b = 0.5, 0.5, 0.5 end
                    row.name:SetTextColor(r, g, b)
                    row.rate:SetText(GetRateText(player.rate))
                    row.subsidy:SetText(#player.subsidyDetails > 0 and tostring(#player.subsidyDetails) or L["补"])
                    row.money:SetText(BG.FormatFenGMoney(player.total))
                    row.money:SetShown(options.showMoney)
                    row.payer:SetChecked(result.db.partyPayers[subgroup] == player.name)
                    row.paid:SetShown(player.paid ~= nil)
                    row.trade:SetEnabled(player.online ~= false)
                else
                    row:Hide()
                end
            end
        end
        frame.totalText:SetText(format(L["总人数：%s"], #result.players))
        for _, class in ipairs(CLASS_ORDER) do
            frame.classTexts[class]:SetText(result.classCounts[class] or 0)
        end
        frame.rateRow:SetValues({ result.rateCounts[1], result.rateCounts[2], result.rateCounts[0.5],
            result.rateCounts[0], result.participants })
        frame.subsidyRow:SetValues({ result.subsidyCounts.T, result.subsidyCounts.N, result.subsidyCounts.D,
            result.subsidyCounts.LEADER, result.subsidyCounts.OTHER })
        frame.incomeRow:SetValues({ BG.FormatFenGMoney(result.itemIncome), BG.FormatFenGMoney(result.fineIncome),
            BG.FormatFenGMoney(result.totalExpenses), BG.FormatFenGMoney(result.netIncome) })
        frame.wageRow:SetValues({ BG.FormatFenGMoney(result.theoreticalWage), BG.FormatFenGMoney(result.wages[1]),
            BG.FormatFenGMoney(result.wages[2]), BG.FormatFenGMoney(result.wages[0.5]) })
        frame.warningText:SetText(table.concat(result.warnings, "\n"))
        frame.freeze:SetText(result.db.frozen and L["更新冻结"] or L["冻结队伍信息"])
        frame.unfreeze:SetShown(result.db.frozen)
        frame.showMoney:SetText(options.showMoney and L["隐藏金额"] or L["显示金额"])
        frame.unitDropDown.Refresh()
        frame.channelDropDown.Refresh()
        frame.broadcastUnsold:SetChecked(options.broadcastUnsold)
        frame.broadcastDetails:SetChecked(options.broadcastDetails)
        frame.broadcastParties:SetChecked(options.broadcastParties)
        frame.broadcastPlayers:SetChecked(options.broadcastPlayers)
        if frame.allocationFrame:IsShown() then frame.allocationFrame:Refresh() end
    end
end

BG.Init(function()
    GetOptions()
    for _, FB in ipairs(BG.FBtable) do GetDB(FB) end
    CreateFenGUI()
    BG.RegisterEvent({ "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION" }, function()
        BG.After(0.7, function() BG.RefreshFenG(BG.FB1) end)
    end)
    BG.RegisterEvent("TRADE_CLOSED", function()
        local context = BG.fenGTradeContext
        BG.After(1, function()
            if BG.fenGTradeContext == context then BG.fenGTradeContext = nil end
        end)
    end)
    BG.RefreshFenG(BG.FB1)
end)

BG.Init2(function()
    BG.After(1, function() BG.RefreshFenG(BG.FB1) end)
end)
