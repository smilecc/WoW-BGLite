if BG.IsBlackListPlayer then return end
local AddonName, ns = ...

local GetItemInfo = GetItemInfo or C_Item.GetItemInfo
local GetItemQualityColor = GetItemQualityColor or C_Item.GetItemQualityColor

local LibBG         = ns.LibBG
local L             = ns.L
local GetClassColor = ns.GetClassColor

local RR            = ns.RR
local NN            = ns.NN
local RN            = ns.RN
local Size          = ns.Size
local RGB           = ns.RGB
local RGB_16        = ns.RGB_16
local GetClassRGB   = ns.GetClassRGB
local SetClassCFF   = ns.SetClassCFF
local GetText_T     = ns.GetText_T
local AddTexture    = ns.AddTexture
local GetItemID     = ns.GetItemID

local Maxb          = ns.Maxb
local HopeMaxn      = ns.HopeMaxn
local HopeMaxb      = ns.HopeMaxb
local HopeMaxi      = ns.HopeMaxi

local pt            = print
local RealmId       = BG.realmID
local IsAddOnLoaded = IsAddOnLoaded or C_AddOns.IsAddOnLoaded
local LoadAddOn     = LoadAddOn or C_AddOns.LoadAddOn

BG.Init(function()
    BiaoGe.Auction = BiaoGe.Auction or {}
    if BG.verLess2 then
        BiaoGe.Auction.money = BiaoGe.Auction.money or 1
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 100, 300, 500, 1000, 2000 }
    elseif BG.IsTitan then
        BG.Once("fastMoney", 251201, function()
            BiaoGe.Auction.money = nil
            BiaoGe.Auction.fastMoney = nil
        end)
        BiaoGe.Auction.money = BiaoGe.Auction.money or 1000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 300, 500, 1000, 2000, 3000 }
        BG.Once('fastMoney', 250528, function()
            BiaoGe.Auction.fastMoney = { 100, 300, 500, 1000, 2000 }
        end)
    elseif BG.IsWLK then
        BiaoGe.Auction.money = BiaoGe.Auction.money or 1000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 1000, 2000, 3000, 5000, 10000 }
    elseif BG.IsMOP then
        BG.Once("fastMoney", 260110, function()
            BiaoGe.Auction.money = nil
            BiaoGe.Auction.fastMoney = nil
        end)
        BiaoGe.Auction.money = BiaoGe.Auction.money or 10000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 10000, 20000, 30000, 50000, 100000 }
    else
        BiaoGe.Auction.money = BiaoGe.Auction.money or 100000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 10000, 50000, 100000, 200000, 500000 }
    end
    BiaoGe.Auction.duration = BiaoGe.Auction.duration or 40
    BiaoGe.Auction.mod = "normal"
    BiaoGe.Auction.aotoSendLate = BiaoGe.Auction.aotoSendLate or 3
    BiaoGe.Auction.gen = BiaoGe.Auction.gen or 2 -- 默认第二代拍卖；下拉选择后存档，选哪个存哪个
    BiaoGe.Auction.resetThreshold = BiaoGe.Auction.resetThreshold or 20

    local sending = {}
    local sendDone = {}
    local sendingCount = {}
    local notShowSendingText = {}

    local function UpdateGuildFrame(frame)
        if IsInRaid(1) then
            frame:SetWidth(1)
            frame:Hide()
        elseif IsInGuild() then
            local numTotal, numOnline, numOnlineAndMobile = GetNumGuildMembers()
            frame.text:SetFormattedText(frame.title2, (Size(frame.table) .. "/" .. numOnline))
            frame:SetWidth(frame.text:GetWidth() + 10)
            frame:Show()
        end
    end

    local function UpdateAddonFrame(frame)
        if IsInRaid(1) then
            local count = 0
            for name in pairs(frame.table) do
                name = BG.GSN(name)
                if BG.raidRosterName[name] then
                    count = count + 1
                end
            end
            frame.text:SetFormattedText(frame.title2, (count .. "/" .. GetNumGroupMembers()))
            frame:SetWidth(frame.text:GetWidth() + 10)
            frame:Show()
        else
            wipe(frame.table)
            frame:Hide()
        end
    end
    local function Guild_OnEnter(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
        GameTooltip:ClearLines()
        GameTooltip:AddLine(self.title, 0, 1, 0)
        GameTooltip:AddLine(" ")
        local ii = 0
        for i = 1, GetNumGuildMembers() do
            local name, rankName, rankIndex, level, classDisplayName, zone,
            publicNote, officerNote, isOnline, status, class, achievementPoints,
            achievementRank, isMobile, canSoR, repStanding, guid = GetGuildRosterInfo(i)
            if isOnline then
                name = BG.GSN(name)
                if ii > 40 then
                    GameTooltip:AddLine("......")
                    break
                end
                ii = ii + 1
                local line = 2
                local Ver = self.table[name] or L["无"]
                local r, g, b = GetClassColor(class)
                GameTooltip:AddDoubleLine(BG.GSN(name), Ver, r, g, b, 1, 1, 1)
                if Ver == L["无"] then
                    local alpha = 0.3
                    if _G["GameTooltipTextLeft" .. (ii + line)] then
                        _G["GameTooltipTextLeft" .. (ii + line)]:SetAlpha(alpha)
                    end
                    if _G["GameTooltipTextRight" .. (ii + line)] then
                        _G["GameTooltipTextRight" .. (ii + line)]:SetAlpha(alpha)
                    end
                end
            end
        end
        GameTooltip:Show()
    end

    local function Addon_OnEnter(self, _, tooltip)
        if not self then return end
        if tooltip then
            self.title = L["BiaoGe版本"] .. "(" .. RAID .. ")"
            self.table = BG.raidBiaoGeVersion
            tooltip:SetOwner(self, "ANCHOR_NONE", 0, 0)
            tooltip:ClearLines()
            if BG.ButtonIsInTop(self) then
                tooltip:SetPoint('TOP', self, 'BOTTOM', 0, -0)
            else
                tooltip:SetPoint('BOTTOM', self, 'TOP', 0, 0)
            end
        else
            tooltip = GameTooltip
            self.isOnEnter = true
            tooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
            tooltip:ClearLines()
        end
        local line = 2
        tooltip:AddLine(self.title, 0, 1, 0)
        --[[         if self.isAuciton then
            tooltip:AddLine(L["需全团安装%s，没安装的人将会看不到拍卖窗口。"]:format(BG.IsRetail and "BiaoGe插件" or L["拍卖WA"]), 0.5, 0.5, 0.5, true)
            if not BG.IsRetail then
                local text = ""
                if not WeakAurasOptions then
                    text = BG.STC_r1(L["（WA面板尚未初始化）"])
                elseif BG.ButtonRaidAuction.loadProgressNum and BG.ButtonRaidAuction.total then
                    text = BG.STC_y1(format(L["（WA面板正在初始化：%s/%s）"],
                        BG.ButtonRaidAuction.loadProgressNum, BG.ButtonRaidAuction.total))
                else
                    text = BG.STC_g1(L["（WA面板已初始化，可以发送了）"])
                end
                tooltip:AddLine(L["SHIFT+点击：把WA字符串通过密语发送给没有的团员。"] .. text, 1, 1, 1, true)
                line = line + 2
            else
                line = line + 1
            end
        end ]]
        tooltip:AddLine(" ")
        for i, v in ipairs(BG.SortRaidRosterInfo()) do
            local name = v.name
            local Ver = self.table[name]
            local r, g, b = 1, 1, 1
            if not Ver then
                if v.online then
                    Ver = L["无"]
                else
                    Ver = L["未知(离线)"]
                end
                if self.isAuciton then
                    if sendDone[name] then
                        Ver = L["接收完毕，但未导入"]
                    elseif sending[name] then
                        Ver = L["正在接收拍卖WA"]
                    end
                end
            elseif not self.isAuciton then
                if BG.GetVerNum(BG.ver) > BG.GetVerNum(Ver) then
                    r = .6
                    g, b = r, r
                elseif BG.GetVerNum(BG.ver) < BG.GetVerNum(Ver) then
                    r, g, b = 0, 1, 0
                end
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
            local c1, c2, c3 = GetClassRGB(name)
            tooltip:AddDoubleLine(name .. role, Ver, c1, c2, c3, r, g, b)
            if Ver == L["无"] or Ver == L["未知(离线)"] then
                local alpha = 0.4
                if _G[tooltip:GetName() .. "TextLeft" .. (i + line)] then
                    _G[tooltip:GetName() .. "TextLeft" .. (i + line)]:SetAlpha(alpha)
                end
                if _G[tooltip:GetName() .. "TextRight" .. (i + line)] then
                    _G[tooltip:GetName() .. "TextRight" .. (i + line)]:SetAlpha(alpha)
                end
            end
        end
        tooltip:Show()
    end

    local function UpdateOnEnter(self)
        if self and self.isOnEnter then
            self:GetScript("OnEnter")(self)
        end
    end

    local cd
    local function CanSend()
        if IsAddOnLoaded("WeakAuras") then
            if not IsAddOnLoaded("WeakAurasOptions") then
                if not LoadAddOn("WeakAurasOptions") then
                    BG.SendSystemMessage(L["你没有启用WeakAurasOptions插件。"])
                    return
                end
            end
            return true
        else
            BG.SendSystemMessage(L["你没有安装WeakAuras插件。"])
        end
    end
    local function StartSend()
        if cd then return end
        for i = 1, 10 do
            local header = _G["WeakAurasLoadedHeaderButton" .. i]
            if header then
                local titleString = _G[header:GetName() .. "Text"]:GetText()
                if titleString:match("/") then
                    -- if titleString:match("Loaded/Standby") or titleString:match("已载入") then
                    local tbl = { header:GetParent():GetChildren() }
                    for i, bt in ipairs(tbl) do
                        if bt.id and WeakAuras.IsAuraLoaded(bt.id) then
                            local ver = bt.id:match("<BiaoGe>拍卖%s-v(%d+%.%d+)")
                            if ver then
                                if IsShiftKeyDown() then
                                    cd = true
                                    BG.After(2, function() cd = nil end)
                                    BG.PlaySound(2)
                                    local edit = ChatEdit_ChooseBoxForSend()
                                    edit:SetText("")
                                    ChatEdit_ActivateChat(edit)
                                    bt:Click()
                                    BG.ButtonRaidAuction.WACode = edit:GetText()
                                    edit:SetText("")
                                    edit:Hide()
                                    GameTooltip:Hide()
                                    if BG.ButtonRaidAuction.isOnEnter then
                                        BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                                    end
                                    if BG.ButtonRaidAuction.WACode ~= "" then
                                        for _, v in ipairs(BG.raidRosterInfo) do
                                            if not BG.raidAuctionVersion[v.name] and v.online then
                                                SendChatMessage(BG.ButtonRaidAuction.WACode, "WHISPER", nil, v.name)
                                            end
                                        end
                                    end
                                else
                                    BG.SendSystemMessage(L["需要按下SHIFT才能发送WA。"])
                                end
                                return
                            end
                        end
                    end
                    break
                end
            end
        end
        BG.SendSystemMessage(L["在你的WA面板里未找到拍卖WA字符串，你需要先从表格左上角的\"拍卖WA\"按钮导入该字符串。"])
    end
    local function SendWACode()
        if not CanSend() then return end
        if not IsShiftKeyDown() then return end
        if not WeakAurasOptions then
            WeakAuras.OpenOptions()
            WeakAurasOptions:Hide()
            BG.ButtonRaidAuction.total = 0
            for _, _ in pairs(WeakAurasSaved.displays) do
                BG.ButtonRaidAuction.total = BG.ButtonRaidAuction.total + 1
            end
            BG.OnUpdateTime(function(self)
                BG.ButtonRaidAuction.loadProgressNum = WeakAurasOptions.loadProgressNum
                if BG.ButtonRaidAuction.isOnEnter then
                    BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                end
                if not WeakAurasOptions.loadProgress:IsShown() then
                    self:SetScript("OnUpdate", nil)
                    self:Hide()
                    BG.ButtonRaidAuction.total = nil
                    BG.ButtonRaidAuction.loadProgressNum = nil
                    if BG.ButtonRaidAuction.isOnEnter then
                        BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                    end
                    BG.After(0, function()
                        StartSend()
                    end)
                end
            end)
        else
            StartSend()
        end
    end

    -- 团长开始拍卖UI
    do
        local mods = {
            normal = L["常规模式"],
            -- anonymous = L["匿名模式"],
            -- roll = L["Roll点"],
        }
        local gens = {
            [1] = L["第一代拍卖"],
            [2] = L["第二代拍卖"],
        }
        if not mods[BiaoGe.Auction.mod] then
            BiaoGe.Auction.mod = "normal"
        end
        local mainFrameWidth = 250
        local mainFrameHeight = 217
        local mainFrameHeight_roll = 100
        local maxCount = 10
        local errorMsg = L['错误：同时拍卖的数量不能超过%s个']:format(maxCount)
        local oldBiaoGeVer = '2.3.0'
        local function HasOldBiaoGeVersion()
            for name, ver in pairs(BG.raidBiaoGeVersion) do
                name = BG.GSN(name)
                if BG.raidRosterName[name] and BG.GetVerNum(ver) < BG.GetVerNum(oldBiaoGeVer) then
                    return true
                end
            end
        end

        function BG.SendStartAuctionMsg(isGen2, itemID, money, duration, mod, link, resetThreshold)
            local channel, text
            if isGen2 then
                channel = BGA.aura_env.GetAddonChannelName()
                text = format("StartAuction^%s^%s^%s^%s^^%s^%s^%s",
                    GetTime(), itemID, money, duration, mod, link, resetThreshold)
            else
                channel = "BiaoGeAuction"
                text = format("StartAuction,%s,%s,%s,%s,,%s,%s",
                    GetTime(), itemID, money, duration, mod, link)
            end
            C_ChatInfo.SendAddonMessage(channel, text, "RAID")
        end

        local function OverAuctionMaxCount(i)
            local j = 0
            for _, f in pairs(BGA.Frames) do
                j = j + 1
            end
            if i + j > maxCount then
                UIErrorsFrame:AddMessage(errorMsg, 1, 0, 0)
                return true
            end
        end

        local function ClearAllFocus(f)
            local i = 1
            while f['Edit' .. i] do
                f['Edit' .. i]:ClearFocus()
                i = i + 1
            end
            LibBG:CloseDropDownMenus()
        end
        local function item_OnEnter(self)
            if BG.ButtonIsInRight(self) then
                GameTooltip:SetOwner(self, "ANCHOR_LEFT", 0, 0)
            else
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 0, 0)
            end
            GameTooltip:ClearLines()
            GameTooltip:SetHyperlink(self.link)
            self.isOnEnter = true
            if self.isIcon then
                self.owner.lastIcon = self
                if not self.isChooseTex then
                    self.isChooseTex = self:CreateTexture()
                    self.isChooseTex:SetAllPoints()
                    self.isChooseTex:SetColorTexture(1, 1, 1, .2)
                    self.isChooseTex:Hide()
                end
                self.isChooseTex:Show()
            end
        end
        local function item_OnLeave(self)
            GameTooltip_Hide()
            self.isOnEnter = nil
            if self.isIcon then
                self.owner.lastIcon = nil
                self.isChooseTex:Hide()
            end
        end
        local function Start_OnClick(self)
            if not self.noSound then
                BG.PlaySound(1)
            end
            local mod = BiaoGe.Auction.mod
            if mod == "roll" then
                if #self.items > 1 then
                    return
                end
                SendChatMessage(format(L["{rt1}Roll点开始{rt1} %s"], self.items[1].link), "RAID_WARNING")
            else
                local money = self.money or tonumber(BiaoGe.Auction.money)
                local _duration = tonumber(BiaoGe.Auction.duration)
                local duration = _duration and _duration > 0 and _duration
                if not (money and duration) then return end
                local isGen2 = BiaoGe.Auction.gen == 2
                local resetThreshold = max(tonumber(BiaoGe.Auction.resetThreshold) or 0, 10)
                local delay = 0
                if #self.items > 1 then
                    for i, v in ipairs(self.items) do
                        local itemID = v.id
                        local link = v.link
                        BG.After(delay, function()
                            BG.SendStartAuctionMsg(isGen2, itemID, money, duration, mod, link, resetThreshold)
                        end)
                        delay = delay + 1
                    end
                else
                    local count = tonumber(self:GetParent().Edit4:GetText()) or 1
                    for i = 1, count do
                        local itemID = self.items[1].id
                        local link = self.items[1].link
                        BG.After(delay, function()
                            BG.SendStartAuctionMsg(isGen2, itemID, money, duration, mod, link, resetThreshold)
                        end)
                        delay = delay + 1
                    end
                end
                if self.callback then
                    self.callback()
                end
            end
            self:GetParent():Hide()
        end
        local function resetThreshold_OnEnter(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", -5, 0)
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["重置阈值(秒)"], 1, 1, 1, true)
            GameTooltip:AddLine(L["当剩余时间低于此阈值时有人出价，拍卖时间会自动重置回该阈值。"], 1, 0.82, 0, true)
            GameTooltip:AddLine(L["阈值不能低于10秒。"], 1, 0.82, 0, true)
            if BiaoGe.Auction.gen ~= 2 then
                GameTooltip:AddLine(L["仅第二代拍卖可以修改。"], 1, 0, 0, true)
            end
            GameTooltip:Show()
        end
        local function Start_OnEnter(self)
            local text
            if BiaoGe.Auction.mod == "roll" and #self.items > 1 then
                text = L["不能同时发起多件装备Roll点。"]
            else
                local money = self.money or tonumber(BiaoGe.Auction.money)
                if not money then
                    text = L["你需设置拍卖金额。"]
                else
                    local duration = tonumber(BiaoGe.Auction.duration)
                    if not (duration and duration > 0) then
                        text = L["你需设置拍卖时长。"]
                    end
                end
            end
            if text then
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                GameTooltip:ClearLines()
                GameTooltip:AddLine(self:GetText(), 1, 1, 1, true)
                GameTooltip:AddLine(text, 1, 0, 0, true)
                GameTooltip:Show()
            end
        end
        local function OnTextChanged(self)
            BiaoGe.Auction[self._type] = self:GetText()
        end
        local function OnEnterPressed(self)
            if self.num == 1 then
                self:GetParent().Edit2:SetFocus()
            elseif self.num == 2 then
                Start_OnClick(self:GetParent().bt)
            else
                self:ClearFocus()
            end
        end
        local matchStr = ITEM_CLASSES_ALLOWED:gsub("%%s", "")
        function BG.GetTooltipClassText(itemID)
            BG.Tooltip_SetItemByID(itemID)
            for i = 1, BiaoGeTooltip:NumLines() do
                local str = _G["BiaoGeTooltipTextLeft" .. i]:GetText()
                if str then
                    local classStr = str:match(matchStr .. "(.+)")
                    if classStr then
                        local colorCls = ""
                        for _, className in ipairs({ strsplit(",", classStr) }) do
                            className = className:gsub("^%s+", "")
                            colorCls = colorCls .. (BG.classColorNames[className] or className) .. "  "
                        end
                        return colorCls
                    end
                end
            end
            return ""
        end

        local function UpdateFrame()
            local mainFrame = BG.StartAucitonFrame
            if BiaoGe.Auction.gen == 2 then
                mainFrame.Edit3:SetEnabled(true)
                mainFrame.Edit3:SetTextColor(1, 1, 1)
                mainFrame.Text5:SetTextColor(1, .82, 0)
            else
                mainFrame.Edit3:SetEnabled(false)
                mainFrame.Edit3:SetTextColor(0.5, 0.5, 0.5)
                mainFrame.Edit3:SetText(20)
                mainFrame.Text5:SetTextColor(0.5, 0.5, 0.5)
                if BiaoGe.Auction.mod == "anonymous" then
                    BiaoGe.Auction.mod = "normal"
                    if mainFrame.dropDown then
                        LibBG:UIDropDownMenu_SetText(mainFrame.dropDown, mods[BiaoGe.Auction.mod])
                    end
                end
            end
            if BiaoGe.Auction.mod == "anonymous" and HasOldBiaoGeVersion() then
                mainFrame.anonymousVersionWarning:Show()
            else
                mainFrame.anonymousVersionWarning:Hide()
            end
        end

        hooksecurefunc(LibBG, "ToggleDropDownMenu", function(_, _, _, dropDown)
            local _dropDown = BG.StartAucitonFrame and BG.StartAucitonFrame.dropDown2
            if _dropDown and dropDown == _dropDown then
                if ns.Menu:GetPanel(1):IsVisible() then
                    Addon_OnEnter(BG.StartAucitonFrame, _, BiaoGeTooltip2)
                else
                    BiaoGeTooltip2:Hide()
                end
            end
        end)
        ns.Menu:GetPanel(1):HookScript('OnHide', function(self)
            BiaoGeTooltip2:Hide()
        end)

        function BG.StartAuction(link, bt, isNotAuctioned, notAlt, isRightButton, noSound, callback)
            if BiaoGe.options["autoAuctionStart"] ~= 1 and not notAlt then return end
            if not link then return end
            if not BG.IsML then return end
            local link = BG.Copy(link)
            local items = {}
            if type(link) == "table" then
                items = link
            else
                items[1] = { id = GetItemID(link), link = link }
            end
            if OverAuctionMaxCount(#items) then return end
            if BG.StartAucitonFrame then BG.StartAucitonFrame:Hide() end
            GameTooltip:Hide()
            local name, link, quality, level, _, itemType, itemSubType, _, itemEquipLoc, Texture,
            _, classID, subclassID, bindType = GetItemInfo(items[1].link)

            local mainFrame
            local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            do
                f:SetBackdrop({
                    bgFile = "Interface/ChatFrame/ChatFrameBackground",
                    edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                    edgeSize = 2,
                })
                f:SetBackdropColor(0.3, 0.3, 0.3, 0.8)
                f:SetBackdropBorderColor(0, 0, 0, 1)
                f:SetSize(mainFrameWidth, mainFrameHeight)
                if bt then
                    if isNotAuctioned then
                        f:SetPoint("TOP", bt, "BOTTOM", 10, 0)
                    else
                        f:SetPoint("BOTTOM", bt, "TOP", 0, 0)
                    end
                else
                    local x, y = GetCursorPosition()
                    x, y = x / UIParent:GetEffectiveScale(), y / UIParent:GetEffectiveScale()
                    f:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x + 10, y + 10)
                end
                f:SetFrameStrata("DIALOG")
                f:SetFrameLevel(300)
                f:SetClampedToScreen(true)
                f:SetToplevel(true)
                f:EnableMouse(true)
                f:SetMovable(true)
                f:SetScript("OnMouseUp", function(self)
                    f:StopMovingOrSizing()
                    f:SetScript("OnUpdate", nil)
                end)
                f:SetScript("OnMouseDown", function(self)
                    f:StartMoving()
                    ClearAllFocus(f)

                    f.time = 0
                    f:SetScript("OnUpdate", function(self, time)
                        f.time = f.time + time
                        if f.time >= 0.2 then
                            f.time = 0
                            if f.itemFrame.isOnEnter then
                                GameTooltip:Hide()
                                f.itemFrame:GetScript("OnEnter")(f.itemFrame)
                            elseif f.lastIcon then
                                GameTooltip:Hide()
                                f.lastIcon:GetScript("OnEnter")(f.lastIcon)
                            end
                        end
                    end)
                end)
                mainFrame = f
                BG.StartAucitonFrame = mainFrame

                BG.CreateCloseButton(f, 0, 0)
                f.CloseButton:SetSize(35, 35)
                f.CloseButton:SetFrameLevel(f.CloseButton:GetParent():GetFrameLevel() + 50)

                local warning = CreateFrame("Frame", nil, f, "BackdropTemplate")
                warning:SetPoint("BOTTOM", f, "TOP", 0, 2)
                warning:SetWidth(mainFrameWidth)
                warning:SetBackdrop({
                    bgFile = "Interface/ChatFrame/ChatFrameBackground",
                })
                warning:SetBackdropColor(0, 0, 0, .8)
                warning:EnableMouse(true)
                local t = warning:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetPoint("CENTER")
                t:SetWidth(mainFrameWidth - 10)
                t:SetFormattedText(L["部分团员的BiaoGe版本低于%s，不建议你使用匿名模式，否则会出现拍卖结果不一致的情况。"], oldBiaoGeVer)
                t:SetTextColor(1, 0, 0)
                warning:SetHeight(t:GetStringHeight() + 8)
                warning:Hide()
                f.anonymousVersionWarning = warning
                f.UpdateFrame = UpdateFrame
            end

            -- 装备显示
            do
                local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
                f:SetPoint("TOPLEFT", f:GetParent(), "TOPLEFT", 2, -2)
                f:SetPoint("BOTTOMRIGHT", f:GetParent(), "TOPRIGHT", -2, -35)
                f:SetFrameLevel(f:GetParent():GetFrameLevel() + 10)
                f.itemID = items[1].id
                f.link = items[1].link
                f:SetScript("OnMouseUp", function(self)
                    mainFrame:GetScript("OnMouseUp")(mainFrame)
                end)
                f:SetScript("OnMouseDown", function(self)
                    mainFrame:GetScript("OnMouseDown")(mainFrame)
                end)
                mainFrame.itemFrame = f
                -- 黑色背景
                local s = CreateFrame("StatusBar", nil, f)
                s:SetAllPoints()
                s:SetFrameLevel(s:GetParent():GetFrameLevel() - 5)
                s:SetStatusBarTexture("Interface/ChatFrame/ChatFrameBackground")
                s:SetStatusBarColor(0, 0, 0, 0.8)

                local icons = {}
                for i, v in ipairs(items) do
                    local itemID = v.id
                    local link = v.link
                    local name, link, quality, level, _, itemType, itemSubType, _, itemEquipLoc, Texture,
                    _, classID, subclassID, bindType = GetItemInfo(link)

                    -- 图标
                    local r, g, b = GetItemQualityColor(quality)
                    local ftex = CreateFrame("Frame", nil, f, "BackdropTemplate")
                    ftex:SetBackdrop({
                        edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                        edgeSize = 1.5,
                    })
                    ftex:SetBackdropBorderColor(r, g, b, 1)
                    if i == 1 then
                        ftex:SetPoint("TOPLEFT", 0, 0)
                    else
                        ftex:SetPoint("TOPLEFT", icons[i - 1], "TOPRIGHT", 3, 0)
                    end
                    ftex:SetSize(f:GetHeight() - 2, f:GetHeight() - 2)
                    ftex.itemID = itemID
                    ftex.link = link
                    tinsert(icons, ftex)

                    ftex.isIcon = true
                    ftex.owner = mainFrame
                    ftex:SetScript("OnEnter", item_OnEnter)
                    ftex:SetScript("OnLeave", item_OnLeave)
                    ftex:SetScript("OnMouseUp", function(self)
                        mainFrame:GetScript("OnMouseUp")(mainFrame)
                    end)
                    ftex:SetScript("OnMouseDown", function(self)
                        mainFrame:GetScript("OnMouseDown")(mainFrame)
                    end)

                    ftex.tex = ftex:CreateTexture(nil, "BACKGROUND")
                    ftex.tex:SetAllPoints()
                    ftex.tex:SetTexture(Texture)
                    ftex.tex:SetTexCoord(0.1, 0.9, 0.1, 0.9)
                    -- 装备等级
                    local t = ftex:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
                    t:SetPoint("BOTTOM", ftex, "BOTTOM", 0, 1)
                    t:SetText(level)
                    t:SetTextColor(r, g, b)
                    -- 装绑
                    if bindType == 2 then
                        local t = ftex:CreateFontString()
                        t:SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
                        t:SetPoint("TOP", ftex, 0, -2)
                        t:SetText(L["装绑"])
                        t:SetTextColor(0, 1, 0)
                    end
                end

                if #items == 1 then
                    -- 装备名称
                    local t = f:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                    t:SetPoint("TOPLEFT", icons[1], "TOPRIGHT", 2, -2)
                    t:SetWidth(f:GetWidth() - f:GetHeight() - 10)
                    t:SetText(link:gsub("%[", ""):gsub("%]", ""))
                    t:SetJustifyH("LEFT")
                    t:SetWordWrap(false)
                    local itemNameText = t
                    -- 装备类型
                    local t = f:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
                    t:SetPoint("BOTTOMLEFT", icons[1], "BOTTOMRIGHT", 2, 1)
                    t:SetHeight(12)
                    t:SetWidth(itemNameText:GetWidth())
                    local classText = BG.GetTooltipClassText(items[1].id) or ""
                    if _G[itemEquipLoc] then
                        if classID == 2 then
                            t:SetText(itemSubType .. "  " .. classText)
                        else
                            t:SetText(_G[itemEquipLoc] .. " " .. itemSubType .. "  " .. classText)
                        end
                    else
                        t:SetText(classText)
                    end
                    t:SetJustifyH("LEFT")
                end
            end

            local width = 90
            local textWidth = width + 12
            local dropDownWidth = width - 5

            -- 拍卖版本
            do
                local t = mainFrame:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.itemFrame, "BOTTOMLEFT", 10, -2)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100拍卖版本|r"])
                mainFrame.Text1 = t

                local dropDown2 = LibBG:Create_UIDropDownMenu(nil, mainFrame)
                dropDown2:SetScale(0.92)
                dropDown2:SetPoint("TOPLEFT", mainFrame.Text1, "BOTTOMLEFT", 0, 2)
                LibBG:UIDropDownMenu_SetText(dropDown2, gens[BiaoGe.Auction.gen])
                dropDown2.Text:SetJustifyH("LEFT")
                LibBG:UIDropDownMenu_SetWidth(dropDown2, dropDownWidth)
                LibBG:UIDropDownMenu_SetAnchor(dropDown2, 0, 0, "BOTTOM", dropDown2, "TOP")
                mainFrame.dropDown2 = dropDown2
                LibBG:UIDropDownMenu_Initialize(dropDown2, function(self, level)
                    ClearAllFocus(mainFrame)
                    if IsInRaid(1) then
                        local counts = { [1] = 0, [2] = 0 }
                        for name, ver in pairs(BG.raidAuctionVersion) do
                            name = BG.GSN(name)
                            if BG.raidRosterName[name] then
                                counts[1] = counts[1] + 1
                            end
                        end
                        for name, ver in pairs(BG.raidBiaoGeVersion) do
                            name = BG.GSN(name)
                            if BG.raidRosterName[name] and BG.raidBiaoGeNewVersion[name] then
                                counts[2] = counts[2] + 1
                            end
                        end
                        for gen, name in pairs(gens) do
                            local info = LibBG:UIDropDownMenu_CreateInfo()
                            info.text = format('%s|cff00ff00（%s/%s）|r'
                            , name, counts[gen], GetNumGroupMembers())
                            info.arg1 = gen
                            info.func = function(self, arg1, arg2)
                                BiaoGe.Auction.gen = arg1
                                LibBG:UIDropDownMenu_SetText(dropDown2, gens[BiaoGe.Auction.gen])
                                UpdateFrame()
                            end
                            info.checked = info.arg1 == BiaoGe.Auction.gen
                            if gen == 2 then
                                info.tooltipTitle = L['第二代拍卖']
                                info.tooltipText = L['需要团员的BiaoGe版本高于v2.0.0，否则团员无法看见拍卖框。']
                                info.tooltipOnButton = true
                            end
                            LibBG:UIDropDownMenu_AddButton(info)
                        end
                    end
                end)
            end

            -- 拍卖模式
            do
                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetJustifyH("LEFT")
                t:SetText(L["|cffFFD100拍卖模式|r"])
                t:SetPoint("LEFT", mainFrame.Text1, "RIGHT", 18, 0)
                mainFrame.Text2 = t

                local dropDown = LibBG:Create_UIDropDownMenu(nil, mainFrame)
                dropDown:SetScale(0.92)
                dropDown:SetPoint("TOPLEFT", mainFrame.Text2, "BOTTOMLEFT", 0, 2)
                LibBG:UIDropDownMenu_SetText(dropDown, mods[BiaoGe.Auction.mod])
                dropDown.Text:SetJustifyH("LEFT")
                LibBG:UIDropDownMenu_SetWidth(dropDown, dropDownWidth)
                LibBG:UIDropDownMenu_SetAnchor(dropDown, 0, 0, "BOTTOM", dropDown, "TOP")
                mainFrame.dropDown = dropDown
                LibBG:UIDropDownMenu_Initialize(dropDown, function(self, level)
                    ClearAllFocus(mainFrame)
                    for mod, name in pairs(mods) do
                        local info = LibBG:UIDropDownMenu_CreateInfo()
                        info.arg1 = mod
                        info.func = function(self, arg1, arg2)
                            BiaoGe.Auction.mod = arg1
                            LibBG:UIDropDownMenu_SetText(dropDown, mods[BiaoGe.Auction.mod])
                            UpdateFrame()
                        end
                        info.checked = info.arg1 == BiaoGe.Auction.mod
                        if BiaoGe.Auction.gen ~= 2 and mod == "anonymous" then
                            info.disabled = true
                            info.text = name .. L['（需要第二代拍卖）']
                        else
                            info.text = name
                        end
                        LibBG:UIDropDownMenu_AddButton(info)
                    end
                end)
            end

            -- 拍卖时长、起拍价
            do
                local t = mainFrame:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.Text1, "BOTTOMLEFT", 0, -24)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100拍卖时长(秒)"])
                mainFrame.Text3 = t

                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "duration"
                edit.num = 1
                edit:SetText(BiaoGe.Auction[edit._type])
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(3)
                edit:SetScript("OnTextChanged", OnTextChanged)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                mainFrame.Edit1 = edit

                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.Text3, "BOTTOMLEFT", 0, -20)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100起拍价|r"])
                mainFrame.Text4 = t

                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "money"
                edit.num = 2
                edit:SetText(BiaoGe.Auction[edit._type])
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(8)
                edit:SetScript("OnTextChanged", OnTextChanged)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                mainFrame.Edit2 = edit
            end

            -- 重置阈值、拍卖数量
            do
                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetJustifyH("LEFT")
                t:SetText(L["重置阈值(秒)"])
                t:SetPoint("TOPLEFT", mainFrame.Text2, "BOTTOMLEFT", 0, -24)
                mainFrame.Text5 = t
                local edit3 = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit3:SetSize(textWidth, 20)
                edit3:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit3._type = "resetThreshold"
                edit3:SetText(BiaoGe.Auction.resetThreshold)
                edit3:SetAutoFocus(false)
                edit3:SetNumeric(true)
                edit3:SetMaxLetters(3)
                edit3:SetScript("OnTextChanged", OnTextChanged)
                edit3:SetScript("OnEnterPressed", OnEnterPressed)
                edit3:SetScript("OnEnter", resetThreshold_OnEnter)
                edit3:SetScript("OnLeave", GameTooltip_Hide)
                mainFrame.Edit3 = edit3

                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.Text5, "BOTTOMLEFT", 0, -20)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100拍卖数量|r"])
                mainFrame.Text6 = t
                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "count"
                edit.num = 3
                edit:SetText(1)
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(1)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                edit:SetScript("OnMouseWheel", function(self, delta)
                    local val = tonumber(self:GetText()) or 1
                    val = val + delta
                    if val < 1 then val = 1 end
                    if val > 9 then val = 9 end
                    self:SetText(val)
                end)
                mainFrame.Edit4 = edit
                -- 右侧 +/- 按钮（左右分布）
                local a = .13
                local coord = { a, 1 - a, a, 1 - a }
                local w, h = 18, 18
                local btnDown = CreateFrame("Button", nil, mainFrame)
                btnDown:SetSize(w, h)
                btnDown:SetPoint("RIGHT", edit, "RIGHT", 0, 0)
                btnDown:SetFrameLevel(edit:GetFrameLevel() + 2)
                btnDown:SetNormalTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Up")
                btnDown:GetNormalTexture():SetTexCoord(unpack(coord))
                btnDown:SetPushedTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Down")
                btnDown:GetPushedTexture():SetTexCoord(unpack(coord))
                btnDown:SetDisabledTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Disabled")
                btnDown:GetDisabledTexture():SetTexCoord(unpack(coord))
                btnDown:SetHighlightTexture("Interface/Buttons/UI-Common-MouseHilight")
                btnDown:SetScript("OnClick", function()
                    local val = tonumber(edit:GetText()) or 1
                    if val > 1 then edit:SetText(val - 1) end
                    BG.PlaySound(1)
                end)
                local btnUp = CreateFrame("Button", nil, mainFrame)
                btnUp:SetSize(w, h)
                btnUp:SetPoint("RIGHT", btnDown, "LEFT", 0, 0)
                btnUp:SetFrameLevel(edit:GetFrameLevel() + 2)
                btnUp:SetNormalTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Up")
                btnUp:GetNormalTexture():SetTexCoord(unpack(coord))
                btnUp:SetPushedTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Down")
                btnUp:GetPushedTexture():SetTexCoord(unpack(coord))
                btnUp:SetDisabledTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Disabled")
                btnUp:GetDisabledTexture():SetTexCoord(unpack(coord))
                btnUp:SetHighlightTexture("Interface/Buttons/UI-Common-MouseHilight")
                btnUp:SetScript("OnClick", function()
                    local val = tonumber(edit:GetText()) or 1
                    if val < 9 then edit:SetText(val + 1) end
                    BG.PlaySound(1)
                end)
                if #items > 1 then
                    mainFrame.Edit4:SetEnabled(false)
                    mainFrame.Edit4:SetTextColor(0.5, 0.5, 0.5)
                    mainFrame.Text6:SetTextColor(0.5, 0.5, 0.5)
                    btnUp:Hide()
                    btnDown:Hide()
                end
            end

            -- 开始拍卖
            do
                local bt = BG.CreateButton(mainFrame)
                bt:SetSize(width + 19, 25)
                bt:SetPoint("TOPLEFT", mainFrame, "BOTTOMLEFT", 10, BiaoGe.options["fastMoney"] == 1 and 50 or 30)
                bt:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, BiaoGe.options["fastMoney"] == 1 and 25 or 5)
                bt:SetText(L["开始拍卖"])
                bt.items = items
                bt.noSound = noSound
                bt.callback = callback
                mainFrame.bt = bt
                bt:SetScript("OnClick", Start_OnClick)
                bt:SetScript("OnEnter", Start_OnEnter)
                bt:SetScript("OnLeave", GameTooltip_Hide)
                if BiaoGe.Auction.mod ~= "roll" and isRightButton then
                    local _duration = tonumber(BiaoGe.Auction.duration)
                    local duration = _duration and _duration > 0 and _duration
                    if duration then
                        local money = BG.GetPresetMoney(items[1].link)
                        if money then
                            bt.money = money
                            Start_OnClick(bt)
                        end
                    end
                end
            end

            -- 底部文字
            if BiaoGe.options["fastMoney"] == 1 then
                mainFrame.fastMoneyFrame = CreateFrame("Frame", nil, mainFrame)
                local tex = mainFrame.fastMoneyFrame:CreateTexture()
                tex:SetPoint("TOPLEFT", mainFrame, "BOTTOMLEFT", 2, 18)
                tex:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -2, 2)
                tex:SetColorTexture(0.2, 0.2, 0.2, 1)

                local buttons = {}
                local function CreateButton()
                    local money = BiaoGe.Auction.fastMoney[#buttons + 1]
                    local bt = CreateFrame("Button", nil, mainFrame.fastMoneyFrame)
                    bt:SetSize(50, 18)
                    if #buttons == 0 then
                        bt:SetPoint("BOTTOMLEFT", mainFrame, 0, 1)
                    else
                        bt:SetPoint("BOTTOMLEFT", buttons[#buttons], "BOTTOMRIGHT", 0, 0)
                    end
                    if BiaoGe.Auction.fastMoney[#buttons + 1] == "" then
                        bt:Hide()
                    end
                    bt.money = money
                    local t = bt:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 10, "OUTLINE")
                    t:SetWidth(bt:GetWidth())
                    t:SetPoint("CENTER")
                    t:SetText(BG.FormatNumber(money, 2))
                    t:SetTextColor(1, 0.82, 0)
                    t:SetWordWrap(false)
                    bt:SetFontString(t)
                    tinsert(buttons, bt)
                    bt:SetScript("OnClick", function(self)
                        mainFrame.Edit2:SetText(self.money)
                        BiaoGe.Auction.money = self.money
                        Start_OnClick(mainFrame.bt)
                    end)
                    bt:SetScript("OnEnter", function(self)
                        t:SetTextColor(1, 1, 1)
                        if t:GetStringWidth() > bt:GetWidth() then
                            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                            GameTooltip:ClearLines()
                            GameTooltip:AddLine(t:GetText(), 1, 0.82, 0, true)
                            GameTooltip:Show()
                        end
                    end)
                    bt:SetScript("OnLeave", function(self)
                        t:SetTextColor(1, .82, 0)
                        GameTooltip:Hide()
                    end)
                end
                for i = 1, #BiaoGe.Auction.fastMoney do
                    CreateButton()
                end
            else
                mainFrame:SetHeight(mainFrameHeight - 20)
            end

            UpdateFrame()
        end

        -- ALT点击背包生效
        local function func(self, button)
            if not IsAltKeyDown() then return end
            local bagID = BG.IsNewUI and self:GetBagID() or self:GetParent():GetID()
            local link = C_Container.GetContainerItemLink(bagID, self:GetID())
            BG.StartAuction(link, self, nil, nil, button == "RightButton")
        end
        if BG.IsNewUI then
            hooksecurefunc(ContainerFrameItemButtonMixin, "OnModifiedClick", func)
            hooksecurefunc("ContainerFrameItemButton_OnClick", func)
        else
            hooksecurefunc("ContainerFrameItemButton_OnModifiedClick", func)
        end
    end

    -- 插件版本
    do
        BG.guildBiaoGeVersion = {}
        BG.guildClass = {}
        BG.raidBiaoGeVersion = {}
        BG.raidBiaoGeNewVersion = {}
        BG.raidAuctionVersion = {}

        -- 会员插件
        local guild = CreateFrame("Frame", nil, BG.MainFrame)
        do
            guild:SetSize(1, 20)
            guild:SetPoint("BOTTOMLEFT", 10, 2)
            guild:Hide()
            guild.title = L["BiaoGe版本"] .. "(" .. GUILD .. ")"
            guild.title2 = GUILD .. L["插件：%s"]
            guild.table = BG.guildBiaoGeVersion
            guild.isGuild = true
            guild:SetScript("OnEnter", Guild_OnEnter)
            guild:SetScript("OnLeave", GameTooltip_Hide)
            guild.text = guild:CreateFontString()
            guild.text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
            guild.text:SetPoint("LEFT")
            guild.text:SetTextColor(RGB(BG.g1))
            BG.ButtonGuildVer = guild
        end

        -- 团员插件
        local addon = CreateFrame("Frame", nil, BG.MainFrame)
        do
            addon:SetSize(1, 20)
            addon:SetPoint("LEFT", BG.ButtonGuildVer, "RIGHT", 0, 0)
            addon:Hide()
            addon.title = L["BiaoGe版本"] .. "(" .. RAID .. ")"
            addon.title2 = L["插件：%s"]
            addon.table = BG.raidBiaoGeVersion
            addon.isAddon = true
            addon:SetScript("OnEnter", Addon_OnEnter)
            addon:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                self.isOnEnter = false
            end)
            addon.text = addon:CreateFontString()
            addon.text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
            addon.text:SetPoint("LEFT")
            addon.text:SetTextColor(RGB(BG.g1))
            BG.ButtonRaidVer = addon
        end

        -- 拍卖WA
        local auction = CreateFrame("Frame", nil, BG.MainFrame)
        do
            auction:SetSize(1, 20)
            auction:SetPoint("LEFT", addon, "RIGHT", 0, 0)
            auction:Hide()
            auction.title = L["自动拍卖版本"]
            auction.title2 = L["拍卖：%s"]
            auction.table = BG.raidAuctionVersion
            auction.isAuciton = true
            auction:SetScript("OnEnter", Addon_OnEnter)
            auction:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                self.isOnEnter = false
            end)
            -- if not BG.IsRetail then
            --     auction:SetScript("OnMouseUp", function(self)
            --         SendWACode()
            --     end)
            -- end
            auction.text = auction:CreateFontString()
            auction.text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
            auction.text:SetPoint("LEFT")
            auction.text:SetTextColor(RGB(BG.g1))
            BG.ButtonRaidAuction = auction
        end

        local lastNum = 0
        function BG.CanSend_BiaoGeVer()
            local n
            local canSend = true
            if IsInRaid(1) then
                n = GetNumGroupMembers(1)
                if lastNum >= n then
                    canSend = false
                end
            else
                canSend = false
                n = 0
            end
            lastNum = n
            return canSend
        end

        BG.RegisterEvent("GROUP_ROSTER_UPDATE", function(self, event, ...)
            local canSend = BG.CanSend_BiaoGeVer()
            BG.After(1, function()
                if IsInRaid(1) then
                    if canSend then
                        C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                    end
                else
                    UpdateAddonFrame(addon)
                    UpdateAddonFrame(auction)
                end
                if BG.StartAucitonFrame then
                    BG.StartAucitonFrame:UpdateFrame()
                end
                UpdateGuildFrame(guild)
            end)
        end)
        BG.RegisterEvent("GUILD_ROSTER_UPDATE", function(self, event, ...)
            BG.After(1, function()
                for i = 1, GetNumGuildMembers() do
                    local name, rankName, rankIndex, level, classDisplayName, zone,
                    publicNote, officerNote, isOnline, status, class, achievementPoints,
                    achievementRank, isMobile, canSoR, repStanding, guid = GetGuildRosterInfo(i)
                    if name then
                        name = BG.GSN(name)
                        if not isOnline then
                            BG.guildBiaoGeVersion[name] = nil
                            BG.guildClass[name] = nil
                        else
                            BG.guildClass[name] = class
                        end
                    end
                end
                UpdateGuildFrame(guild)
            end)
        end)
        BG.RegisterEvent("CHAT_MSG_SYSTEM", function(self, event, ...) -- 如果团队里有人退出，就删掉
            local msg = ...
            if BG.IsSecret(msg) then return end
            local leave = ERR_RAID_MEMBER_REMOVED_S:gsub("%%s", "(.+)")
            local name = strmatch(msg, leave)
            if name then
                BG.raidBiaoGeVersion[name] = nil
                BG.raidAuctionVersion[name] = nil
                UpdateAddonFrame(addon)
                UpdateAddonFrame(auction)
            end
        end)
        BG.RegisterEvent("CHAT_MSG_ADDON", function(self, event, ...)
            local prefix, msg, distType, sender = ...
            sender = BG.GSN(sender)
            if prefix == "BiaoGe" and distType == "GUILD" then
                if strfind(msg, "MyVer") then
                    local _, version = strsplit("-", msg)
                    BG.guildBiaoGeVersion[sender] = version
                    UpdateGuildFrame(guild)
                end
            elseif prefix == "BiaoGe" and distType == "RAID" then -- 插件版本
                if msg == "VersionCheck" then
                    C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                elseif strfind(msg, "MyVer") then
                    local _, version = strsplit("-", msg)
                    BG.raidBiaoGeVersion[sender] = version
                    if BG.GetVerNum(version) >= 20000 then
                        BG.raidBiaoGeNewVersion[sender] = true
                    end
                    UpdateAddonFrame(addon)
                    if BG.StartAucitonFrame then
                        BG.StartAucitonFrame:UpdateFrame()
                    end
                    if BG.worldBossCDFrame then
                        BG.worldBossCDFrame:UpdateFrame(sender)
                    end
                end
            elseif prefix == "BiaoGeAuction" and distType == "RAID" then -- 拍卖版本
                local arg1, version = strsplit(",", msg)
                if arg1 == "MyVer" then
                    BG.raidAuctionVersion[sender] = version
                    UpdateAddonFrame(auction)
                    if sendDone[sender] then
                        sendDone[sender] = nil
                        if not notShowSendingText[sender] and sendingCount[sender] <= 2 then
                            BG.SendSystemMessage(format(BG.STC_g1(L["%s已成功导入拍卖WA。"]), SetClassCFF(sender)))
                        end
                        UpdateOnEnter(BG.ButtonRaidAuction)
                        UpdateOnEnter(BG.StartAucitonFrame)
                    end
                end
            end
        end)
        BG.Init2(function()
            C_Timer.After(3, function()
                if IsInRaid(1) then
                    C_ChatInfo.SendAddonMessage("BiaoGe", "VersionCheck", "RAID")
                    C_ChatInfo.SendAddonMessage("BiaoGeAuction", "VersionCheck", "RAID")
                end
            end)
        end)
    end

    -- 移除屏蔽
    local CheckIgnore
    do
        local link = "|cffFFFF00|Hgarrmission:" .. "BiaoGeIgnore:" .. "|h[" .. L["禁用此功能"] .. "]|h|r"
        local function Send(ignoreName)
            BG.SendSystemMessage((format(L["已把%s从屏蔽名单中移除，防止你看不到对方的拍卖聊天信息。"],
                SetClassCFF(ignoreName)) .. link))
        end
        function CheckIgnore()
            if BiaoGe.options.ignore ~= 1 then return end
            for i = 1, C_FriendList.GetNumIgnores() do
                local ignoreName = C_FriendList.GetIgnoreName(i)
                if UnitInRaid(ignoreName) then
                    C_FriendList.DelIgnore(ignoreName)
                    Send(ignoreName)
                end
            end
        end

        local str = ERR_IGNORE_ADDED_S:gsub("%%s", "(.+)")
        BG.RegisterEvent("CHAT_MSG_SYSTEM", function(self, event, msg)
            if BiaoGe.options.ignore ~= 1 then return end
            if BG.IsSecret(msg) then return end
            local ignoreName = msg:match(str)
            if ignoreName and UnitInRaid(ignoreName) then
                C_FriendList.DelIgnore(ignoreName)
                BG.After(0, function()
                    Send(ignoreName)
                end)
            end
        end)

        hooksecurefunc("SetItemRef", function(link, _, button)
            local arg1, arg2, arg3, arg4 = strsplit(":", link)
            if arg2 == "BiaoGeIgnore" then
                local name = "ignore"
                BiaoGe.options[name] = 0
                BG.options["button" .. name]:SetChecked(false)
                BG.SendSystemMessage(L["已禁用自动移除屏蔽对象功能。"])
            end
        end)
    end

    -- 删除aaa插件
    if IsAddOnLoaded("aaa") then
        BG.After(10, function()
            BG.SendSystemMessage(L["请你删除aaa插件，该插件会破坏系统的通讯功能，导致其他插件功能失效。"])
        end)
    end

    -- 给拍卖WA设置关注和心愿
    local LibCustomGlow = LibStub("LibCustomGlow-1.0")
    local function ShowTooltipGlow(frame)
        local startColor = nil
        LibCustomGlow.PixelGlow_Start(
            frame,      -- 目标帧（必填）
            startColor, -- 颜色 {r,g,b,a}，默认 {0.95,0.95,0.32,1}
            10,         -- 线条数量 N，默认 8
            0.2,        -- 旋转频率（负数反转方向），默认 0.25
            nil,        -- 线条长度（默认随帧大小/线条数自适应）
            2,          -- 线条厚度，默认 2
            0,          -- X 轴偏移（相对边框）
            0,          -- Y 轴偏移（相对边框）
            true,       -- 是否显示线条下方的边框，默认 false
            nil         -- 发光标识（同一帧可加多个发光，用 key 区分）
        )
        BG.After(.5, function()
            frame:HookScript("OnEnter", function(self)
                LibCustomGlow.PixelGlow_Stop(frame)
            end)
            frame.autoFrame:HookScript("OnEnter", function(self)
                LibCustomGlow.PixelGlow_Stop(frame)
            end)
        end)
    end
    local function SetBestPriceAuto(f, itemID)
        if not BG.GetBestPrice then return end
        if not (f and f.autoFrame and f.autoMoneyEdit and f.autoButton) then return end
        if f.isAuto then return end
        local price = tonumber(BG.GetBestPrice(itemID))
        if not price or price <= 0 then return end
        local money = tonumber(f.money) or 0
        if f.start then
            if price < money then return end
        elseif price <= money then
            return
        end
        BG.After(random(400, 800) / 1000, function()
            f.autoFrame:Show()
            f.autoMoneyEdit:SetText(price)
            f.autoMoneyEdit:SetCursorPosition(0)
            BG.After(0, function()
                if f.autoButton:IsEnabled() then
                    f.autoButton:Click()
                    if f.isAuto and BG.DisableBestPrice then
                        BG.DisableBestPrice(itemID)
                    end
                    if BG.SendSystemMessage then
                        BG.SendSystemMessage(format(L["已开始自动出价：%s %s。"], f.link, BG.FormatNumber(price, 2)))
                    end
                end
            end)
        end)
        return true
    end
    function BG.HookCreateAuction(f)
        local leiting
        for _, FB in ipairs(BG.GetAllFB()) do
            if BG.GetLeiTingItem(f.itemID, FB) ~= f.itemID then
                leiting = BG.GetLeiTingItem(f.itemID, FB)
                break
            end
        end
        local itemID = leiting or f.itemID
        -- 关注
        local hasGZ, hasHope
        for _, FB in ipairs(BG.GetAllFB()) do
            for b = 1, Maxb[FB] do
                for i = 1, BG.GetMaxi(FB, b) do
                    local zb = BG.Frame[FB]["boss" .. b]["zhuangbei" .. i]
                    if zb and itemID == GetItemID(zb:GetText()) and BiaoGe[FB]["boss" .. b]["guanzhu" .. i] then
                        local itemType = f.itemFrame.itemTypeText
                        itemType:SetText((itemType:GetText() or "") .. BG.STC_b1(L["<关注>"]))
                        hasGZ = true
                        break
                    end
                end
                if hasGZ then break end
            end
            if hasGZ then break end
        end
        -- 心愿
        for _, FB in ipairs(BG.GetAllFB()) do
            for n = 1, HopeMaxn[FB] do
                for b = 1, HopeMaxb[FB] do
                    for i = 1, HopeMaxi do
                        local zb = BG.HopeFrame[FB]["nandu" .. n]["boss" .. b]["zhuangbei" .. i]
                        if zb and itemID == GetItemID(zb:GetText()) then
                            local itemType = f.itemFrame.itemTypeText
                            itemType:SetText((itemType:GetText() or "") .. (hasGZ and " " or "") .. BG.STC_g1(L["<心愿>"]))
                            hasHope = true
                            break
                        end
                    end
                    if hasHope then break end
                end
                if hasHope then break end
            end
            if hasHope then break end
        end
        local hasBestPrice = SetBestPriceAuto(f, itemID)
        local isFold
        if hasGZ or hasHope then
            BG.After(0.5, function()
                f.autoFrame:Show()
            end)
            ShowTooltipGlow(f)
        elseif not hasBestPrice and BiaoGe.options.autoAuctionFoldIfNotHope == 1 then
            f.notClick = true
            f.hide:Click()
            f.notClick = false
            isFold = true
        end
        -- 过滤
        f.filter = nil
        local num = BiaoGe.FilterClassItemDB[RealmId][BG.myName].chooseID
        if num then
            local name, link, quality, level, _, _, _, _, EquipLoc, Texture, _, typeID, subclassID, bindType = GetItemInfo(f.itemID)
            if BG.FilterAll(f.link or link or f.itemID, typeID, EquipLoc, subclassID) then
                f.filter = true
                if not (f.player and (f.player == BG.myName or f.player == f.playerID)) then
                    BGA.aura_env.SetFrameColor(f, 2)
                end
                if not hasGZ and not hasHope and not hasBestPrice and not isFold and bindType ~= 2 and BiaoGe.options.autoAuctionFold == 1 then
                    f.notClick = true
                    f.hide:Click()
                    f.notClick = false
                end
            end
        end

        tinsert(BG.auctionLogFrame.auctioning, f.itemID)
        BG.UpdateAuctioning()
        CheckIgnore()
    end

    -- 被顶价语音提醒
    local tipTime = 10
    function BG.PlayTopPriceSound(f, player)
        if BiaoGe.options.autoAuctionAutoEndTips == 1 and f.remaining and f.player then
            if f.remaining <= tipTime and (f.player == BG.myName or f.player == f.playerID)
                and player ~= BG.myName and player ~= f.playerID then
                BG.PlaySound("auctionTopPrice")
            end
        end
    end

    -- 拍卖欢呼语
    do
        if BG.IsVanilla or BG.IsForever then
            BG.autoAuctionHappySay_minMoney = 20000
        elseif BG.IsTBC then
            BG.autoAuctionHappySay_minMoney = 50000
        elseif BG.IsWLK_80 then
            BG.autoAuctionHappySay_minMoney = 100000
        elseif BG.IsTitan then
            BG.autoAuctionHappySay_minMoney = 20000
        elseif BG.IsMOP then
            BG.autoAuctionHappySay_minMoney = 1000000
        elseif BG.IsRetail then
            BG.autoAuctionHappySay_minMoney = 5000000
        else
            BG.autoAuctionHappySay_minMoney = 100000
        end
        if not BG.IsTitan then
            local tbl = {
                [[<%s>这波操作，直接把竞拍场变成了 "金币战场"，敌方全员溃败！]],
                [[天呐！<%s>的金币像 "冰霜新星"一样冻住了所有竞争者！太强了！]],
                [[<%s>出价如 "炎爆术"般炸裂，直接秒杀全场竞拍者！]],
                [[救命！<%s>的金币大军开着 "奥术飞弹"来了，谁顶得住啊！]],
                [[这波出价，堪比 "星辰坠落"！<%s>这是要把装备砸穿地心啊！]],
                [[<%s>一喊价，就像按下了 "群体驱散"，其他出价瞬间消失！]],
                [[别人竞拍靠 "普通攻击"，<%s>竞拍直接 "开大"！这谁受得了！]],
                [[<%s>的金币如 "复活币"般珍贵，这波操作直接让装备 "起死回生"！]],
                [[哇塞！<%s>这波 "闪现"出价，直接把其他玩家甩到外太空！]],
                [[<%s>的金币像 "治疗链"一样疯狂跳，直接把竞拍值抬到天花板！]],
                [[这出价，是要发动 "末日决战"吗？<%s>太强了！]],
                [[<%s>一出手，就像 "圣骑士开无敌"，其他竞拍者完全无法抵抗！]],
                [[救命！<%s>的金币如 "恶魔之怒"般汹涌，直接把竞拍场炸翻！]],
                [[<%s>这波 "影遁"出价，其他玩家根本找不到机会反击！]],
                [[别人出价是 "普通任务"，<%s>出价是 "史诗级成就"！瑞斯拜！]],
                [[<%s>的金币像 "狂暴战"一样疯狂输出，直接把竞拍值打崩！]],
                [[这波操作，堪比 "法师偷取增益"，<%s>直接把装备buff拉满！]],
                [[<%s>一喊价，就像 "猎人开威慑"，其他出价全成了挠痒痒！]],
                [[<%s>的金币如 "盗贼伏击"般突然，直接把竞拍节奏带飞！]],
                [[哇哦！<%s>这波 "牧师渐隐术"出价，其他玩家完全跟不上节奏！]],
                [[这出价，是要发动 "萨满嗜血"吗？<%s>直接让竞拍速度翻倍！]],
                [[<%s>一出手，就像 "术士召唤末日守卫"，其他竞拍者直接吓退！]],
                [[救命！<%s>的金币如 "猎人瞄准射击"般精准，直接命中装备！]],
                [[<%s>这波 "战士冲锋"出价，直接把其他玩家撞出竞拍圈！]],
                [[别人出价是 "小怪巡逻"，<%s>出价是 "BOSS碾压"！太强了！]],
                [[<%s>的金币像 "德鲁伊变熊"一样坚挺，直接把竞拍价稳住！]],
                [[这波操作，堪比 "潜行者偷袭"，<%s>直接把装备偷走啦！]],
                [[<%s>一喊价，就像 "死亡骑士开大军"，其他出价全成了炮灰！]],
                [[<%s>的金币如 "法师暴风雪"般覆盖全场，其他玩家根本无处可逃！]],
                [[哇塞！<%s>这波 "圣骑士制裁"出价，其他竞拍者直接被沉默！]],
                [[这出价，是要发动 "猎人误导"吗？<%s>直接把装备骗到手！]],
                [[<%s>一出手，就像 "萨满开英勇"，其他玩家只能看着干瞪眼！]],
                [[救命！<%s>的金币如 "术士生命虹吸"般疯狂，直接吸干所有竞争者！]],
                [[<%s>这波 "盗贼消失"出价，其他玩家根本反应不过来！]],
                [[别人出价是 "普通攻击"，<%s>出价是 "暴击秒杀"！太狠了！]],
                [[<%s>的金币像 "牧师治疗祷言"一样慷慨，直接把装备价格抬到天际！]],
                [[这波操作，堪比 "法师奥术飞弹连发"，<%s>直接把竞拍值打穿！]],
                [[<%s>一喊价，就像 "战士破甲"，其他玩家的抵抗瞬间瓦解！]],
                [[<%s>的金币如 "德鲁伊回春术"般持续，直接把竞拍热度拉满！]],
                [[哇哦！<%s>这波 "圣骑士奉献"出价，其他竞拍者全被烧死啦！]],
                [[这出价，是要发动 "猎人假死"吗？<%s>直接让其他玩家放弃抵抗！]],
                [[<%s>一出手，就像 "萨满地震术"，其他玩家的出价全被震碎！]],
                [[救命！<%s>的金币如 "术士恐惧术"般可怕，其他玩家直接吓跑！]],
                [[<%s>这波 "盗贼闷棍"出价，其他玩家根本无法反击！]],
                [[别人出价是 "新手村练习"，<%s>出价是 "团本开荒"！太强了！]],
                [[<%s>的金币像 "法师炎爆术"一样高伤害，直接秒杀所有竞争者！]],
                [[这波操作，堪比 "潜行者毁伤"，<%s>直接把装备拆分成碎片！]],
                [[<%s>一喊价，就像 "死亡骑士冰链术"，其他玩家的出价全被冻结！]],
                [[<%s>的金币如 "猎人爆炸射击"般炸裂，直接把竞拍场炸上天！]],
                [[哇塞！<%s>这波 "圣骑士神恩术"出价，其他玩家只能望尘莫及！]],

                [[救命！<%s>这手速和魄力，是吃了“竞拍开挂套餐”吧！太强了！]],
                [[<%s>出价，寸草不生！这波直接把竞拍门槛抬到外太空！]],
                [[家人们快看！大佬<%s>的金币正在组团冲锋，势不可挡！]],
                [[这出价，是要把装备焊在身上的节奏啊！<%s>太狠了！]],
                [[<%s>这波操作，直接让竞拍变成了个人秀场，瑞斯拜！]],
                [[别人出价靠犹豫，<%s>出价靠霸气！膝盖已献上！]],
                [[哇哦！<%s>这一嗓子，整个服务器都在颤抖！]],
                [[竞拍界的“钞能力”天花板出现了！<%s>yyds！]],
                [[<%s>的金币如瀑布般倾泻，这谁顶得住啊！]],
                [[这波出价，直接给竞拍结果盖棺定论！<%s>太会了！]],
                [[救命！<%s>的金币大军已抵达战场，宣告胜利！]],
                [[<%s>一出手，就知有没有！这格局，爱了爱了！]],
                [[别人出价是试水，<%s>出价是海啸！太强了！]],
                [[<%s>这波操作，直接把竞拍玩成了“金币交响乐”！]],
                [[天呐！<%s>的金币正在疯狂上分，无人能敌！]],
                [[<%s>出价，直接“杀疯了”！这装备妥妥是你的！]],
                [[这出价，是要把其他竞拍者“卷”到地心吗？<%s>牛！]],
                [[别人竞拍靠运气，<%s>竞拍靠实力！瑞斯拜！]],
                [[<%s>的金币正在上演“速度与激情”，太刺激了！]],
                [[哇塞！<%s>这气势，直接把竞拍现场变成了“土豪专属区”！]],
                [[救命！<%s>这波操作，直接让竞拍进入“碾压局”！]],
                [[<%s>一喊价，空气都凝固了！这威慑力绝了！]],
                [[别人出价是小打小闹，<%s>出价是惊天动地！]],
                [[<%s>的金币如火箭般发射，这谁能拦得住！]],
                [[这波出价，直接给装备贴上了“<%s>专属”标签！]],
                [[天呐！<%s>的金币正在疯狂刷屏，太壕了！]],
                [[<%s>出价，直接“封神”！这操作太秀了！]],
                [[别人竞拍是过家家，<%s>竞拍是打BOSS！太强了！]],
                [[<%s>的金币正在谱写“竞拍传奇”，太牛了！]],
                [[哇哦！<%s>这一出手，直接把竞拍变成了“降维打击”！]],
                [[救命！<%s>的金币大军已势不可挡，宣告胜利！]],
                [[<%s>一喊价，全场都沸腾了！这魅力谁能抗拒！]],
                [[别人出价是毛毛雨，<%s>出价是倾盆大雨！]],
                [[<%s>的金币正在上演“王者归来”，太霸气了！]],
                [[这波出价，直接把装备“拿捏”得死死的！<%s>牛！]],
                [[天呐！<%s>的金币正在疯狂输出，太猛了！]],
                [[<%s>出价，直接“炸场”！这操作太顶了！]],
                [[别人竞拍是青铜，<%s>竞拍是王者！瑞斯拜！]],
                [[<%s>的金币正在书写“竞拍神话”，太厉害了！]],
                [[哇塞！<%s>这气势，直接把竞拍现场变成了“个人演唱会”！]],
                [[救命！<%s>这波操作，直接让竞拍进入“无敌模式”！]],
                [[<%s>一喊价，世界都安静了！这实力太震撼了！]],
                [[别人出价是小浪花，<%s>出价是惊涛骇浪！]],
                [[<%s>的金币正在发起“总攻”，胜利在望！]],
                [[这波出价，直接给装备插上了“<%s>的翅膀”！]],
                [[天呐！<%s>的金币正在疯狂收割，太绝了！]],
                [[<%s>出价，直接“起飞”！这操作太帅了！]],
                [[别人竞拍是新手村，<%s>竞拍是终极大本营！太强了！]],
                [[<%s>的金币正在创造“竞拍奇迹”，太牛啦！]],
                [[哇哦！<%s>这一出手，直接把竞拍变成了“老板的Show Time”！]],
            }

            BG.RegisterEvent("CHAT_MSG_ADDON", function(self, event, ...)
                if not (BG.IsLeader and BiaoGe.options.autoAuctionHappySay == 1) then return end
                local prefix, msg, distType, sender = ...
                local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10
                if prefix == "BiaoGeAuction" then
                    arg1, arg2, arg3, arg4, arg5, arg6, arg7 = strsplit(",", msg)
                elseif prefix:match("BiaoGeAuction(%d+)") then
                    arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10 = strsplit("^", msg)
                end
                if not arg1 then return end
                sender = BG.GSN(sender)
                if arg1 == "SendMyMoney" and distType == "RAID" then
                    local auctionID = tonumber(arg2)
                    local money = tonumber(arg3)
                    if money and money >= BG.autoAuctionHappySay_minMoney then
                        for _, f in pairs(_G.BGA.Frames) do
                            if not f.IsEnd and not f.isPaused and f.mod ~= "anonymous" and f.auctionID == auctionID then
                                if random(10) > 5 then
                                    local text = tbl[random(#tbl)]
                                    if text and sender then
                                        SendChatMessage(format(text, sender), "RAID")
                                    end
                                end
                                return
                            end
                        end
                    end
                end
            end)
        end
    end

    -- 团长拍的装备询问记账
    BG.Init2(function()
        local function HasEmptyGeZi(link, FB)
            for b = 1, BG.Maxb[FB] do
                for i = 1, BG.GetMaxi and BG.GetMaxi(FB, b) or BG.Maxi do
                    local zhuangbei = BG.Frame[FB]["boss" .. b]["zhuangbei" .. i]
                    local maijia = BG.Frame[FB]["boss" .. b]["maijia" .. i]
                    local jine = BG.Frame[FB]["boss" .. b]["jine" .. i]

                    if zhuangbei and GetItemID(zhuangbei:GetText()) == GetItemID(link) and
                        maijia:GetText() == "" and jine:GetText() == "" and
                        not BiaoGe[FB]["boss" .. b]["qiankuan" .. i] then
                        return b, i, zhuangbei, maijia, jine, FB
                    end
                end
            end
        end
        local function OnClick(zhuangbei, maijia, jine, saveQianKuan, FB)
            local b, i, _, _maijia, _jine = HasEmptyGeZi(zhuangbei, FB)
            if b then
                _maijia:SetText(maijia or "")
                _maijia:SetTextColor(GetClassRGB(nil, "player"))
                _jine:SetText(jine)
                BiaoGe[FB]["boss" .. b]["maijia" .. i] = maijia
                BiaoGe[FB]["boss" .. b]["jine" .. i] = jine
                for k, v in pairs(BG.playerClass) do
                    BiaoGe[FB]["boss" .. b][k .. i] = select(v.select, v.func("player"))
                end
                if saveQianKuan then
                    BiaoGe[FB]["boss" .. b]["qiankuan" .. i] = tonumber(jine)
                    BG.Frame[FB]["boss" .. b]["qiankuan" .. i]:Show()
                end
                BG.SendSystemMessage(zhuangbei .. BG.STC_g1(L["记账成功！"]))
            else
                BG.SendSystemMessage(zhuangbei .. BG.STC_r1(L["记账失败！表格里没有匹配到合适的装备！"]))
            end
        end
        local function MoneyIsError(money)
            return money:match("[!@#$%^&*]")
        end

        local frameName = 'BiaoGe_SaveRaidLeaderBuyItem'
        for i = 1, 4 do
            StaticPopupDialogs[frameName .. i] = {
                text = L["你以|cffffff00%s金|r成功竞拍%s，需要记账进表格吗？"],
                button1 = YES,
                button2 = L["记为欠款"],
                button3 = NO,
                OnButton3 = function()
                    StaticPopup_Hide(frameName .. i)
                end,
                selectCallbackByIndex = true,
                timeout = 0,
                whileDead = true,
                hideOnEscape = true,
            }
        end

        function BG.SaveRLAuction(zhuangbei, maijia, jine, FB)
            if BG.ImMLorLeader() and zhuangbei and maijia and jine and maijia == BG.myName then
                for i = 1, 4 do
                    local _, dialog = StaticPopup_Visible(frameName .. i)
                    if not dialog then
                        StaticPopupDialogs[frameName .. i].OnButton1 = function()
                            OnClick(zhuangbei, maijia, jine, nil, FB)
                        end
                        StaticPopupDialogs[frameName .. i].OnButton2 = function()
                            OnClick(zhuangbei, maijia, jine, true, FB)
                        end
                        StaticPopup_Show(frameName .. i, jine, zhuangbei)
                        return
                    end
                end
            end
        end
    end)

    -- 拍卖WA字符串
    local wa
    -- WA字符串
    wa = [[
!WA:2!S3xx3XXTvcozEKpTN8W(CD69490DuZ2nPmvK1kPDjPOO4g(HoIuX7S(4dtXURwSg1DvD6QAjXyRCKThhjlBz5eB5OOOmYFpASJKC8mXwFA92(dy(jSd7MKpL)clU4Rcafq9rtkpojlp2QRQWfxCXfxCXfxCbW37WF)wF)6F)6x4)wh)UHnD9C6SWXxA2zMFQp0TMV3I(D7uZ579Vz3nCv)ol0o013lyO27QUBq7M2RTKZzcxUHFNw2Hl3E5q3wolxFnp7wU1woC1oobR63S(AFyTUbH(Tay)B7S2cnAe4eEK)h)K)3F25(B(B(B)sBVAimFuFxVWvMCQ5xAQJ9VvZhLn)t7T4PDB78tABzUWiV99A)FkQioE762HoR0f)Z)xeD7JGWT2Z5wpC1jgh9Ah7A4AXEowqODNW)ZVsD)Ld876vF1jC9Cd)V(RqVtq3pzfYVN77DK)pn9Rz30YUBhBRdG)zzhVtz53X6fp7qWRvoLthukfo1URmAHHgQrxpCPGbTY0oH)yNoZ3TvXGWoLgYc9xhNWUD8Sc9962AfNoqcUENOcIwRTk8szeQk(u131tvb9pLkuQeuwvhYXR(qd52WYZp0A5PRmX0JBfUQJhgL03paqsrVx5WDSB5eq(StZahCAiuOqzSkrjR9Fa10OycNkV4IQf4xbkd(LHEAEgVlMpmNTRhMqKZVbG23rCR7uSKeEJq5uNYXlulEWPSVJ71X5eUbHoDgVzt8NcmIlkZrczGuxrP0JYn8)rCdQOa8i7RCrdssdreogVEDFVjx12ZZPjiLmHRT)0o0QDHHMCzuAHZ41WVYXyKoKJ5CccSpHZr740W9mfJHPsdnerSCweorDQA5eAhAVstNIV4zlB9IrCNLD9Q7CgeqmXYIyWkBDsN1kXbtsSKipwucaOYF2s0YC8gHygWKlVeQNyNk43PPTSnPMnZHwgQT83kWjy4FDqPHKXipJAHqTkfzjGY1pB1LEUccYBZ(8fgVz4U24vUxVZ)G(V(L28vF0gV7n6FLlu4fGcbsBRh8p2)DUOuASS27YFw)R)69(TF4wx5X9VW7TXR)p37DE5Ex4xS1RDPnp3RHsQ)V7v363829U871)RUq)34s9U07rWlnJx)QBDLVwFg)9xumJB(V8r8cT)7FV(x62R)O3FJR9p0783F9h819U4n7FUxU)7EVEx(Q9(W)XEN)Y9U3R17(FkPSa4FNRXHV3REVEVXv6)AVbc(nV9frW3)U)wk8SIaQoV5R37Y3z9h8j9E8NV15UXMFXR2)k)ROYQ)7)qcAbkxbMp7Xiyq4hGHZIU(n38BENEV2N0)d(fR)OhVX7EZ(p4AB(OBV(9UbkVMqoKRhEx5C9nB(Wptkx6kUdEqlun1A)7NGNOxzaGELKe8aNiVWNS(9VFXEV5J792xQeLeK)gN1C9ZT1NF11V)B17rVtVx)ssCeCs9FVhUXv(kuskugpJq79TED0dB(h)AutlcdkzNaa6bcai8iiWfxssJiYMF0RTXd(Lea28J(DB8vVmpPxQwJgh(WhAKQvfRa)PhETxQdb(iaeRgeaIJeEDqlg4vatzNi)2hxZrc(ArcrMvbM4OA)wKMQ(38d69WlBDW4isdeC(kMoOCuC5f1D7wFuV7ExsEODOe)chdcOMIhXVWXgUPBJh8o9)D3GInCt3g)X3g(IC1Qk6V()XxgbrmgJAsIzSAvi9(x4Tx)(FC8wgXu12Yqay979f9U9xPnVB(LFnpjwgFXoH75SKkhc19U4nWFW6Pci)hbfmGq1xTajGSFifzeXB8herZpKIgLKLraM9OlRYji30qWOytd9lCWWQVq1Et6UiAQIaqNAkIc2eqcr7AYiHmOfaZhFPEx4Re7p37EFfmqWfP66idHHGCZp(8B(rpsSJ9639tPqYRGx8Q9UmnJON349UyKq(F4k9E45OI3)HRS179gkCpsZQi3J(foyyEpfaYZCLw3(B24r3U3JF1nE7FHiRyZBEl(3vhC5HNR3BFNnp)NHgbuSlmIW6DLBaF)nUIs3zsRz8Se99yzjoWAb7GheumGg4sa8OXHIsJLrHbLeR0B9UVCVBFT1V7TO0Lq9ER369OjzU207TFlIPkR)4BJgH)F)CVIP6xVV5nvHKJ2p9v6)pE9Ex4ZrJasvrFN3fnGjm(0Vg1Z)nPL4DbZqiaG(y)7C5()(pajkHED97EFKg71F0BrSSaLkbS1V7Lw)HxJmqikVO2CuncmmrGderZuY4tiKbWe4KXV5vOKbQ6CVpNqgy1zrKb61nEfnKb67iYO)1FvYWTazCZBjsgeUTedjMuPw5ruz17lUmHdqkreFGP7HNiW7fsKL5)0dVWtf8NE4RtGM)gh3F5hGSlK3GqX5x(R4FuskhdZM3(l69ORioQ2M38QB9M)dcD5IaqjP)9Z9YKVdpipiN4WBXkXVbvPqkAKl0BHAhGpQJDgbSahve41V75Pu4B)71O77sxz97(zIkM4k769E3U35Edf9uJp7s7kkZV2n36vVPyMHKJqalzreOuYIAlvk5()Y7lQ8utjlMznLSccaH8V(l7F178ubCt)fml6nHrOHXOrJU)LFqVh)AB(PVm0b5R)dB9bFf5HxQdsOEJRFdu2rjUXd(N24b3IQ24cFbmi8F6H3GBDSCzjBcMuz9RKkR3)v0ww37HBCFANpHYIlq8XNV))YnJefELFZM38bIcbOrRhHzsasP))0BG)aGgrlqfgMFeQfcWqbXGMy3JqFpYu4IkF8eZKSkIuz38oFcY2Ae1I0LlAkhsR7639CB8B)xHEPV7xHQHem27Y)suDg4GOxV6n26CxBJB8jGoQx)COPnHyY9V63SXhdaeHnKgVlFhqTmsh1T(On(GBdk6UZx37xEruEjOLRHuGY(N)sKL(ighHY4MuI0YZOSFfLYWvUn(npKszOxV2fJtzB9b3HtzuSPqzF49bk7ZFdkLHrROsZiIJq1B8PpyJ7)yCTHYftUERPwskKT(TF4gF91aeXQ0jtMM0KN6uYKg8nltpthYJprrTOvEsJGp1uCDHJ3XxmNUUyYMU1oPvOVf4DYtzh6S99CXcEnxdObRt0XVBBRMo21D6aUrSPVFOvlBWntwRAhy12Ptl3GaWDLicOMTxnNM4mAZCq1a6pJLq4W1Rwhh7aNNUUd5blu522I6My7MiAS2Q2ENWjWAfuQ1TquXA(D7yTIB9C5LJz99oHv7oobby2y9)(UbHO3DR5y9t7IyUnxBB6PJfR1XVjHX0YVlQIC6vDqmkxp8NC9A3n0Af)ZKAPh3Xh)D(D164d03t0XhlGk4obfh3Z3BnGKYKVpMdOSvCSw19eOCJODBsfOw3oDahRIj6S7leDOdjJ58t7A3eyfaQXoA3f18i2MgxGDsSKNwxJmH)udIFrokux2N1a4pKfbs2Ac36gYDwChYs(TbmG61zajzXri8gxR58R7y0vitiWzJ7hK5H1jPjgdj4ge5IkbhHqDCT1uE1DQNppHCyB3MoXzQzXri6Bmt1hit0DnLgGS7bewfDXU1QHuS0OBZTHFqyiJiMJ4c50ziS8tyHzWPi8ck7Ee55avA7ZA8K0FLQhrWAIpkOjofmLD3IGhECFwt63Enzfvw2E15JXO1XitIuAB3wirXjrm1zAJqqcUgjQLxRJriTfP6yKfDcTMZ(mwI9sn5reynkhgbO1cEP6kKiyB0ibNGWalJoab0zH0wNnVEGQwUT62cQAWY6CsN6dGlpGbaBbYj1DdGvMYIxXqJG0YVUBdWsg3GkFxZVhZ0WkWVLJVNdm2wG0OGiRykB5gADA3MWkhtxiASfpiyJSZXzv7MnqqfUkX2cxpmdflu3cjOxglJJXcSSVoNPMdYmjCEdiYvSgGkj4febWYMtqMJshaTYPflxj1EYocP4tjybIwNGmVpHn1UPDnrbLy(abA6pIBqOFN106ce104(aPILwxGWhAlzVGaflWtd93NvYUarGDkak3bivpzw8)bvRgrjK1IO(Cir)zcDALhFGiJKXB2ml()GRpLOBmRLTQxqurJyP)TPpqa9h2Dqdg0enoqDYSEWDfbBtXwGz1azu6tfuXkQyrcJEqpjKkg)UHGyo0NkWPzJxQtfRXrOd9Uvqx6dN2gI6aSaSfA6uONEQG)7MClY8(HobccgdGtr42EawIIhVNKHfzgtJf9m7zKPXZ6Bw8S(eOK)CWdjOwMo2i2msDNBdKktmFOrh)wXNo7PrZFTJtnh3tHAjH2yyycKwxNww24iuqyESqam4uVIfmTuAmfHYelrK9kDBcZlEny6minE(iZmQfwX6OnXtBftmXNqDff7r3HDJYsQvyuTZVrdiqTivefYxMfeRYio7H84EfXr5BLHz8jkKMxFUKwzb4FsQnGhLmzvCyrPeZvZxSRNBij6vGNqOg)dIulGB6PSc3g0KrfDyb5qbIMVcOAZjCclifer0qLzANWJJGAE7wo4cSSvyNUoL0sshE(IEi4kXkxy4CpwqrXqid)KiLbsUmkj7MTGG8jSdsS1nSyHHlu2kcxS0j)IQHiQ6yWZyYskIZWLxf0WKdxa(bNdTe7IpPiwkU40kfEeBUG0RY1bDbEggPKgfwGTLwnvmqUuQXlE08uJPVQRsQb3hB6jkUQZzkJgHS9Q2Le4zDqQGW8ki8)c6UcbSrkBnQiuNOJdIeId3UlB9mIWTsZUoAaBSYw7Puu45rktEShIEfvI7PK1tBn6yJHHGvECyWFqfkAPXbcExfggZexX12iIlEk(jyadRX2vv4tSn1jCYM2bbtE4dxKiDs66J6LUw7OwA4fPwzCZUSW9YLTQbOILhcIuIdrkmiMcOuax0fjawkE9rl0YD(KJBrcHuZVPFhmbcDzyKdbtsuJa44aeSjAeGIptzOJfHPaPueNXsrr5Ne6FPA4(oeCGEG3NInqIq7cpJLjpMyhZYmsN3Wn8Ww9U7D368xEO6(4uWCcCK5ocIuwCHJp)H(rZSeI3S8sZS0StT8chDPzwy(Lx4hPa9OiOhBpp7yp7UJsy6Jn1uZpc2YCStHkeL0XM6q4ei(NQqKqlo1w2Nz(UTiHU6bSgTAukp3mhAPJG(2Uhr4JhzQzM(ilH(6ivhl6Rlo34Zo7Y80gD3IL(rNA8Lq1O5Msb)hzMdn1Hp24ZnflXrIsZP(jCw09NHjPkcf0k21oz9o(TNK2M)Iwvlt)Vk7X6SXbCc)oiJkIaFeSQhe4JOdAmCl3WTjj0pFrRkifl8)F3PuaMYOsrLmWv2RzcBMG5CWzGRYf1A)SplQrfQ(LsJ84zVQwMayr6X8Hfnbcu3OWSM0G4vFUGte9XOuGPrpNVNZAlTce6VrrLliV)fxgm16oFcX8hIJle9rb31eupvi8roEErRXiemIAll81rQcFUQUVZsOQCkJrtH8pXZf67JPnXDxLLtciAYkkHr1N8URYrnfh6YonjTq452KKDkwyPE2ifl36xV(JEhMIfz9IfM2Vz9r2BbObbhY3(EHKpjff98VcX8mYwIqh4tflWsmspzj95BFOXIGnOarRliGvzVJI(3eahxclU04ZFOXp2HwEPP(FT0YhEH5xcXd2ls)jDFAuqyGDLA2HCduQy4VOwG4pM)QfoBY1QOEQMHopvkn1NXIvFgtxrn2GvFglx1NXsU(mwMAKMgSKrPAr)wmjdYNhajqsgLRCu1Cjb82TUD6vrtdvPUr)MAP(CKpN)6gnJX6Eb)xsaN16MERkNQUB4eNOOtD2umHNQmRtdy(IWZ7JunasQBh(MzHbeqa498uXcZo1Hxcna1WJXBlKGcgMV4EbTNAsKH9cim50PHDnNNUMFRw(E0FcCS7uB1c6Z5K(Ob)kwzViKx5zbH8QJaJIpIqZjolhdn370RvyOeQwhdm2PaX6dDGPTEXtn)vmXSsQzGrpv)HqvA3qvCp7EVQ1S5CRxhVnusUQraJt0JuvHQJsxUjLZWrYtgyhXYkdUO6ekZu8zmV5NBjL3i21EnkfW6XSWk)9WSiG9Re8kzHLljb2I1642gvvwWBj7vWldOtDe1J7X4FMLf)SPmovqn72oXZ7Knr1Kd7xRBGXCI(cgGzrMQPMZJG4NnbEAQ5EABxpPsMNvGxRvPWHX7fX5jZegnHyj3iWNImKa4Ld1OfsE2NDBjUx1YmSWZhiAZBXjcIw5MmpiGEqIaHe2V1ygrlj7NeLz0x3h4uHHrZIC4rer(PfsDeqBw0CRzv9twcQcv16dGtd63zlGs8jocE10fMcuzRNXIAfN8SCLQCNSKoiSdaTyNetInbNhG(hzabEbgkyEIkUcK93j54yemgSgMnmdFBYjs5S)wbPC5KYGr5UQplYrkubpW3jJZD07UJzcogAwkeF(l72VzcMXdsR4iLWlNi4WHzcWRrafCMtrlPhXZnRKJmOY16Ccc9BhG7h2yB(YImqoq0uRiubUVHAYKqvBwF)qdBavSlxtIVq2uWhtAgCfRz7Ticwc1H30NAMNxj5jasOsqw3TPOtcIiqH0q1ur2UeHlirpTdO1a3umNd0tjOyj9c5u)RA7DYYwijq86cacHNYPj1vsJs)TS1pdnNZYw(EWkfuwwkp4qOAbcp(Wwa1f1YcoSP1k2HhZNTPmvyvUX6N4fBV8ktQ2sZ1v8pQRLW1fTaa1pWx2q1ulaSQo0HNXf0ciMZGGIWH0ccHRHGHY(mdedg9GaSBeeyUUwaiTeiq01Ki30GaI2gPN)qALWnFgWYCZIXbQLvF9rS1o6LyWE2yFj0fzmrNqD9ukBzxkg8ijfsZ5bSgvV4IHUxmh7BsJPqbGRUjJB1oOzb7M0pd(ALO5iEHkSrUbae3e3X3(2id7MBTFmsJlwtFz8pSTtoyX44ZCOcLIrcSFbfilx2Qbe)PTTDrknK3Y6IAqOkRBGuJpfISb9)rA1lfVA0OcjiG33IR6F6ILusdcLfWkOj6gIgBFFylRgVztSbSbPbDKLUlTWrr2x1avtrprTWvf8k(4tlcK9eJkWjuhFLtUchBapHi3QkKIqJcEyNitnMhBlwvLbIOsoffnDYtCMZujRdenKwsJI4r0wRo8HGbjutAaQ5Gib)4T1rLydBrglVQj(rta7HRQslvbNf4jAgcfbAxWrNqAipGSD9WD8BHRXswBOYhuxtoglwcvI8Y82)ucrfK7uIpWdaJa5hQcYYsMiMioh24dnCcqmgnnjCW1ueIhfrPLgKLYPrf)t750HXDGU2lIMjwZNZ1RU)P1Toq8YajtpH7jWaguSHAhaz8O2qtGzvebYM3zrHWTugxQMma5Jojk9QRfaOsdKa0QyH69TyOF7ILscADD8vvNJjaO3nw)y6KIgqZerPjFzH8uP1e1pNMoATZajjTKQutC9G6giOP)jsdeAS6IxaeYr7IwWqmZKbrzemdCKwRHXYu451RHTeRwcbjdUmhvh8YaZ9)t0Q)vwCr)kzc3PnKteGsJ2WgsuAas5v)BxW0hgM2FePN5ioG4gsIzyRDNLszIfwAPfMJ5YjAjXEDyPYcMs)ygXzf4SIkFvwHSOTAhbPediYhyzfNkvsd4vKbjWjXSxTPKrIyI4l0yXUETrFTO28uH4K7eWo6jiIyGEE5GzlMRu43reJSaXOY2(OweRCIStoiyreHzixXUtAidazaRi6KHKrxsYmYPjJlL5jmtW4nd)roRDi0y1ATZoh2WZ(lPrVLMYI6yaMYOwd9IBYqKvbXkw8qRUbqm7R1SmZgxWnmZSTfSWD()VTf7m2wiGf9ZxkhZLslmYwfOViIzvGwWKTkqliIJ4RfaHr41KEwhHxmaE2zgNpFJqUdnOQ6i6sV)T4OQi7tujftqUlRbHi1nQlDjHt2(HDYbxtzajHHvRUtoQ6ovRUe2KBUvnnmrm(NpJLNXQ13odYNW4TPnmVHSQ6brHvgb10SG3uWIhZACKtKqQ0KoAt71wec0YIcrOzsoYaJ4m6id2YyH7(JZImhDAOFMVFZq32qB8cqElcZCz85N8ilCSLJVu5ImO0YTMvPNYSeZjwAEwxpohjnhWiM5XRxhYQOPnmftJW27aPKpd7OmIYnsqLLrmLW2lZe2mYpfqlZFqBZkMeA22vS0WMUwAbNcGfvDdOsZmBx1i0t21150)DjPejVoTKqaSdx2OfxqwR0ZlCiT(cXxUbdDYtynw517)IV7UozoG2bdxWtBPKwbFtIQgozymjNAszYGCmXafWyI)J(IH2nqtJ(SIg7RPTxFVM)QrQi2EBwRGbRA)Fbp5PanrjJj9SQ7X6YsXkVSsBHc4GwJmw6fqHk4)kycPIHXadZdBnYZuM)MILn6kexAOTq2a3ONjz95DFHkTGz2H)eoYQkkTFZllainUuWCv9JsO1hhcHGX3DjyZdkLHEJZ6yFkNK6ngT4oIfaDIYAkG)NU2O)ZRiUMcR8v9ULTwwARuHFdhbv7QG2y1HWL2foZIcNrzCyLmIsKKPHXzcj(wnUz2syF4iSluceYgkcivsCqr(0phjfKkkP7ZhTwDtbTQ5vgwMrIKMWOLXjf4HefJusnk65WFGElai6HoA1elmx26uWSmCjtZi22prxmbCQNFKxaqkP82p594ZHby7haL4OVWqMJQnvHwktjnjhYB64sibsSn1XmMG62hr(J8aWXyuIUCsAmhsVwnCEwzmSuE3ry2seJjEoxQhay3VGEFjszXaaPVcGuGJVIU6c1fZryy0OYS(8rCtOfyshSraLq9tp(mh1gQPsFEqcGpys75ZYsDtit1X0dQPgaCBlRnKrWoGbhimFeuFPonD9it5Oc8uPOPxmPVxyh)MgMIbSnz72jWVtXcZWdHCYxE6z8cA7ulSGmLz2WoE71m6sfrmtmDm17tmDfyuTLhVzZJy2556GsTYQXbnq2qShYjgdPpNwulddbX46XHkL1EheXu1HD1m2AkJgRLhgLCuZLNBZsjZxX(Gjv(AmOkMe7eGov(PkqfZmxmkCzaZYRJ(e8kj7uV7fnVCIoGqEaiXD)xuu9tCJvbHi1H0)ZbFO1ux25AaMcrMNqtutu42XPLTllYIyd)qn5RWtvz3nker0OrpclPlA0TXNwdme908mOb0LlB1YgF7TGRAivPOXzMZ(m)y7MDDuDMkjl4RFgRFaKp9(gfN3INk264frs7h2dZ6h0bRDLU)CbBOGH2k2GAvl(l8xoGquGxYCqAg1OfAh2nycB5vkx8I1rDhcxk(cLPDWVKkMryBs6Qv2tPmf2PnQW5uW1Ft892zm3sBixg3fAJwn2oSlX63Fj2OmYoBJs0ocCqBu0SThnhCrAjMIrAkGTxehgyLUgPe2zDbfkzctIknsC9WL6hxTYyzjIP0S(OjvrkunOqQllUeDmCceIzL28H4mwF1rLgRmqbzmrs0LPjUesBPX1strdnjTo0r7V1fj7tR4OkmrPWDBw1apZrRLwMw5lypno8yzUormlIxXM5qgGdSlddf8GbyihCv61NPt71phFqbzuRf9CW6aXp)xyyOeXRnrZ7tldKhBRshjOLsodA2y1AKIeM9hBjJzLwcNfUreTEelYWe1WBMvjhLfMjf5dxx8P)ckTO9Ra9WvH4xmHt3A90PXbcgyYPbjO5e3EAzz4cTY3gSLw9pK9TbWz(bqPZ6d6Lv)c5QHmJ5)5z9JEbsVf)tem6os9qZUcm5kgjQ2RmQXWAx3FWYsbRrfBvPI8)zQh1YLPkhkZfElZfZJVQuAyhzV92OGhxLHWH7BgumqHmtQemAsy2ujO7y1on9bg6kvWa7ChtckrHH4hV1mbGuAT12GQ5BdPxGwZjQuMKWfcdc8iNQHIHrHqd0XUZuPsDxOWjl0ZZupKiRxSjty70fTFFN03ZZPwOt9IX23TPIywB7IRfGOfwRlvV8eh(WhE)KB10d(sDSITCZg13ZfoGLjHSwj4tW0YweTcK(MLYk((o7bCAYkrtCmX)8K5VnobutHxzyiWCm6TU(z4iCyYdLTmYvnWYLHPmyEe28naBcLlBZMN2FghQmp82Ks3GgA9tr00wFtCGWLxWBo4Ewb7WALfXKVydrtyKdBHsfnCVsN5I84TZYQm0qdbC825S4PZahowuaRfWxfo1ZsPByDcnUoy45hGVjwmS6Q7Nzpr8(ayKMUbnnQqw6zqt1CK61(oe5e9VOMTmq0e6szYkAWBL6Ubn0TPTsc(kHi6NyNxIN4XzpAl1YyI7NjDmMP80Wxmwtv85Gyane1aEa9TGzRzj7njdU0GXwT80IjFIrVTABuyJAw0z5AFgQ5zJzNvEtA8LOHWnExouwx1sZcvMb2vMeJZIiSWcWMnrxi2buyJYXYJiCsKuQr7CI6KX60Xxko01mQUtZqPZVzAyRarTcRkHHb8bJsmLWbDxfu5cMd(fJ6)Zt0qiPSNcno6xOpBI9hTc9gdYdrXMIYX2IAmrsc3Ju44QRXVX1pNWkIwfDIhnLwg9ChVEXpiVuyK843lXy(lXRzPSexNdsChN46oVC6R7S5W9kpX0BIsKvWN4AMdsNLlZI0iLGKIGUYKctiwPsluoZRmbFBMtStIToAIhCk6hJesjI4yH)ww6ILsyJgD90W87k5ViVVkjUkZ3OfyzGyOYUPfr)uFYx26eLTwHeCKaVtubs86zCDg88t9fU2GjWuCutrouHTmupXbWxzw5KXnfqEU(khG9CqI3lApP31brDvZ82oya7Q(Fa9rIii9d0ilNR30MKYVo9lLY(ELk7BiQOwjDZSvnuwOVVCD40gVk9CENnE7tGWBH2YIlbOXeSIQUP5KLaDODfBvmJWW6fhcNsr4AS2cft9qQdJ4hJOLMsQDwJGTM28yoBX8WGz1TgkT7sUxingPW5kLW(XNBBDXgc7bT4MNBSD0G7dKdjaD9)hKTKKafLTnKKWrIgRRTYIditOrhmSfZ0EysYf9A0Or8MQWJv8Bd0wGMpvbxgAdG3oiO9BvCKQLWXtLEH6jMUseLw4iDdwbLRj9B5SGxcbyHAm0PEcvZz45(KKkhcrgxK(KxaAkdhc4h3Ah1VD32hY1gV5ikqyTupNT8XCA7yhcKsbdl9roXHPdLYi3m8T11wN(tMXvW8E4(iz5PR83n1Ijb1OeOMFb9aHA2j3K3hinpnJyn6rrOBlh)UH4RZe9qC6vDB6qpZkbtt0dfCMEWouNteWaKLpJ30PtOrOoBIJGKpPb0uMgVwnN2HjZI0OSndL)YyR4mx6rl8D209wkPT8TwcmLOSfnKdnlLz6y1Ca)M4(AUrLUrlnACxxfDCLyamgfsdCx(oViAJwKHvg30fbU25nqwVCwOeZpPIjpWkYOGjrxyejYKmEKJXglrmQTJUZOmRDm54FjXRE8bjUCAiEyzifDNgUEDkziVAoERs8E2PKw5KTd1OhlBl6IDueroK7fo97JFzziMn25YxUZy8ZE0CIaLdKVCMF2z7lj(JkB9IwsDilhDWENKCgsiJjm2PG1znH(r3rXVKkrSrjT8RJNHPn)I)v3XC72PZg4KMl8jRF)7xKCrdxsDHRZo)u8Yk(SjEq3UDi4ectUStQYQhpR(DjsoAQnIpX4zpElxE0uOnK0hyTx6X2GPdlp4AhGgZI(m81AKHJeSbjR5tNMwuKlTAkyiExOC0(SdjYSJiRSJlKmqshXgZyBnI3oYOE7eJ8PSd3KomdhYqWecaagEplYW2ILsnAEKYJ5ztKYP1K(GfrYku5JucEvHm7CIw4dEakBFoDl4kU9WnSPJ6ymBE7VzJhDBXlXzjtj1Nr(kjlEz3rpQXWugci1GBGGQO2s(rb5dpxV3(oWKSV4nzN4fgYLMvLMxHNs8EWcFvZwCeZaYVxPsfYO7ujnGsBguppT1j(Z53jwrLZZZ5wpC1IXszAYUiHTptG3jqwYy1i1qaig0mFdPCYGOWDCdM1V2jDQRHfG18eRftQhZuE1J8rMMjpk6FEUuaR)vIoVNFN0iUnRWt4gCzxS7OvPolA2TQQzOuYtbx0lDzEnw)wDjXX4fCpgF74L)tjit8(CEhwiPNtyvXIPMwBifOrlPwD)rbssQfH6cdiM5SucBNcib8lnyysLH64MsHZiopfkvubOekx1o8jx3G(PaGcvojeKqbbkmsf)sh(GK8K6f3bxSn6iiv5suBvh6THy1HuodHGBmTHTgruMnQhSKC9Z7(cs1hToiprhVXDSkJAOpSln3307YAS039WgqKjuyyDieoqpi4rlVDYvDQDs2Hk5cNYPtt72ckeOSZy3(2daFnATPT9CBbk2JXfPRXQpCzsrc0NyN9Y0BwFFK0FlgutGFtnigZg1RS7(tSAiuDwoQ(SCufIyxhi79Zpa8D4jJHWolI1W12LnuDvaMxVx2CfxGklcihnWjUqaId(fzWjfpK73nkofbJ(jritms8t48jv)w8k2QpNNDwuIhqokI3Yefsaq(Y(HETaji7rUxWp7tIoaXyHKIh(3DznIYyb80KDn0knFE03WBmrJD6LOcyTBwPzI2bi1EzIHLBRdGvpAsBVq8YDs4zIrNsIAtXtIviNgUotKGPs04aMrZahPgsb1qiZkqtXUHA8zHdKIk7n5or5ngoKYNHDbVHUp6hnVH5tg6gAV7TIgxglVwQu636Js7BVOqSzKH4LY2kuAg2uO0GBbmCcQ0iAwIHz5Q7jpnsYAeWSPxWW(eYyJOHnWc(Mjyo)tHg4zHol6(Z0F4fq2aw44Ky6KcBcWApAjC82AcxA1Hwr6cwoxNI2sdEIvVTFRugHKZa0Qnr3THvU2gFMqBIBEmtB6ktFpJdnAAmotXWeyXrX24JZncYipxbPufItaHquJMqy8pXSArOgtsjBDdv6ROQzCyRWH0RlC)SEIr5PAmgatBiPFjAK3IJGqjndpn5bALfcLZQJuQ0q61MA30zaZV86jZoMVoQFGlMnuTuAvq9XexeFxNAG8omaXlOvZ0oymbJ93wBuWy3v3coobdaCbeItMkFmKWaxcxL36DyXI2NYzk8gVUiSXRfh7GF0NWdBd4l7RLDyTvlwa)CXNQ(UkTpwKOshYH0fbS4g9K4HSVYg8(ayqfUHb3Jr(mBhlPIbck0loOVivLkIZ9hEylr)r278pQ)v(IHOkDvp(2i(GutGNjV)nLxddWGlVISaqngeZe8JDdCXUimzCvXnaxSoXoiFs5mnpksuIvDmU7mZ6o0jZ7stfxNkfnmMD0PmbLOp3sPMk5rMCup1VtmIAvs0PKP6ysrLDChjByU8TeoIxJyXXSot5C1vBNft7ndHLazR39L7D7RT(DVfDn21EYpBmoK06t1eTMiFKuY4xz8pJhS8WjgVuN)3(Tihv9R)4B3)DVhEp7N0(Liwf5BRgk5vqX4Trro4T8TIJPM0elK80IMdApRnKF6Rah4cx4Z5hy89VZ7U(JE)T(8R2)x)vWz0aPiVlSfziaah(f35Y9)9FazFLU(DVF)RFU1F0Br2LmOujGT(DV06p8AKDNlkVBE7VbjacrpRaNlDPed7miLjIB(GNnbnBPOWuNMnqLm3UHSU(IuxURBhBl7HCnNX)Xkd97C(uli6Ezw7E9xdHKWU(pwX5ty6lXdwAj1ozEh1NXAQ(ABk3RR8AVqnmHn36au9mS9Zh4MpLkKQR1mmon)m(xNjwjosnpWEfOv1a8x3n4yIbgHXf4EBftbdsCfKsSfm4XxqUIIG8fjb5mAcg0ah4jqWdK)aiixbrqUcKGKcManHsjxGvZLqQr51bwsTQHREqUCQw)nBqonMfzPiNQF7rLUaTAQ2WxZLq(aGbvb)mJc9Dgo4b7FRpQ31VPi7k(Ht532DlmioySBbwspZ9lIjrNLOpJ21j(WwIdcK4ul3EZX24Di13bM7PolQnz6GX5CzWO2uylgAX4JINY9UC23HE6YTc)3Z50YEJij7mzaBDGyh2UX0glaBc7S7y7HqwUoOK9EIH64(nhPJAPtoSPU8VX2bPm0S)dKCz(eyVZM4(NLryX3cTz0utdXFhBPEYZoLvyjFWoBYR(sUTdmS2pY7lw9zDWQnKy2DWRf(rOXaTlUy)CpyqrdTwiHM4Y2MwLkcoB56HxHb0BG1vLT0C2DtGKTfKT(bWM4e)r4PswpT4fALCCseliam1bGDTxrxLht3mK4d8CA1UixkTm1x68TFi7oWGT9qGeQZolkrA7W(dFWIna5ohyDF0xZ9bEKyWCGhCHqF)0U2nDdr1IMoNc63UmP6T0ATDipTy3viVqtzQFAx32OHSlBbJA0TdDZUIsTgSvdb(sq3v4pVIlsINC(rHS4ygGZHuHueFcRdbnIWfvdDSbCsQBxBibgR0u8TJVjiZs8SN3gw8X2WyABE16vRsji0j1MqAoOecweiQPcVtWSk4H3qafI((WdBT(DFWgx5n3639H4pOn(AOhw)4yiOa(hYQIv20AKdNT(0DBXsoTq10qNcg20KfJVx0x5eh2Tj(mct4EycnCbg1rpby4eDafJfIVfPHBS6DgSa371SHK5xl2Cip7GTps3b2cPQOq)L2V611pCbyQeOs6DcNsKNusBCsnscZTmFXbiTxPAKCL0fZcHeC1NAocCMyIFs3NF5jA4iLmz6k4Z4e1TdGIg4ifWIBsc2ARQCPsq2P8OVlDnsq3KNqhC59aBqu80f9TrL)OOUcPqBZq4Z0yidbJd7uFvjyfkziCpBX0tef7EQAqILZw5o(Bamhzrd)TkTbXcZcwkaYOmGZjqetZeVgPK1zZ0HYUqfi9OmqsVFICD8H973s8D0uCimE9mCLqoWihwgoZ(Ljvozfwm3KBMTAm142YXC4BeR8u(WUIIwbdrELsgGyIRYOPhawzOIQj(WgOWdt2b3S7iNK2FbM(ZWf9xA)juQM2cgCa2(NH3sRbuSyRi7vwreir1GVnWenp9)d(Gh3GgfLq1nrJ9AKIzDAc7xTb1Qg4WpmlmPHIJwTAcWAEWv6L2YEs0Q9y4l(rkTwUKWz3Y2JfjDiW8eZk4ZMHIuAPjkBv5zsip6BgvasOnCKXQAaqINRr1QkJzaGq)q7Mlr03v5zmuCX2SSk0IshXuhFKebHMuYM9JBWKhirSuIEoLHpOxvMu2gnakHxgwah0iRmI39deGmPrMiOA)SidLvmvtuzJCqIQzTimOImUyvgYpnKNa1Re4lLqGEUtey)zj4(tRYLswZU2AgKkHE4GmxDrR9twnLIDcPnF9DQ5SVZnV9Sn3DfnLFh5KXGpx(rGB)0F4Uvt28iGg3ndSO55aX9oKUPcgjtlnNpnZajBkxtztUOBwejCzKN0u9LVqhvf4XjsVOYh14frwYxnFXkmk(0ww8BwYekTK2LqBNzAR2OM7RPLCtvzBMOzGUs7(RjrkZSuTY(wtuipBknvWqY6qZCXl7PkQ4udD3Li5fDYcHBduMSkNmz4D2lmn6VsUrEhZ688AH(oX4ENnJfVQ167oL8zsrBMTApvBUtyjYXh5JjDf)QyGr4GEFthQ1nV7vdqYxwn6IxUCgsEXgWKhZtWQDMfUeCgCRkUcbXYe(NjJcSkSr2P0jgjNOOJ05hbXKisa1GnVOHqq7GMlbCFkpAv9WlPpHm45O)q9GcRUmXxEAIwhgqZ3TLth3AA0LWGyo7ZmXAHobfF24PNUXmo8qKcMd5UtUDJTftQMbWMI0Kb4xpJLpqMWoLPqzt7HMsPGeSRVoAhNGazSih3RzclIzxC7TKwMXxNkSmtFn1cuEtPfLBLesqNEwMptC5BrRZyd7nciSAYe7rrQwgDSmybTK4apEfJzEmv9hjfQcq6cBRGWqiAhnRMMMmlVfC5dUaxxPnWdUGWE91QbBTWHXpwWqjOe4SjOrALy6JisAIQJo(mh12ZPjjH01jTIwfivJfRgRyuXemlOrhvh0zpKLrWRps0xjCaMAePUJYYkH6Qd8(b4ENzTFRg5iiY4ZUXPruMmIjXxVzrnDBFc23HGZxxOuItlvghRKtqvKC8owkLSZugPENovklTxvOSt4hJX1YWdB1)DU06p66Qoybs4IxT3LF)C2LrKyIitIKsUoEgjzHVTD1NRNBv3qN45Ik7xptNwOROyufFsSsErboLNGj2QMp(fdoMzj2puOh(kHjeaXiv27vnxcgPsY7rXByEs(esSeCIUivxswknXES0ZolL(QRK0ORIh3wMZsYJPkj(crJSSIgrjYnV9x07rx5V6KiPZrwwECxjlpsyv7eYJjlrj16jDMXj3mMOy0SI5lNYtQ5vr6su8HSfkixe1)vNquCF2PizHJIkCaIA9dS2DLDNK0LiN8jVmwIATi33j5uVfptzusZ8aWQ(4HC3Rii4h5H35Mv3kTVsySndOQdzrGKfFrOBjt(lFj802)BdUizJgboHSvtrQ3XEewN2CPGuExfLSgYywtlE8AukxYxzvpaVwl33xNaPo)qnAPKSZCZp6169XNV)v)Mn(47)KD58AO3fZI2rfx9NYaRXSkzFrbtj29r6lofxqhVi1BDj69XgtbJcM51intaLI(GefhZD8wMGwuabXuH2iHXQjzqze6bDbF2rwShjpTp4lYdQt4mblUQBJWFKZA4l4XewepAO)on(GEcAtr5zcF7o1PXeyYl)h4IDSdTghrqNcj4dFOi)RtUQVFGZe(N5W(DG9zsXsLY15ighrZGVnpMfjlG3UbAIurYMUFMGjrku743md18dbU274TH9Xqki(j9YOPjIMnmMopi8KC(fvH1OjV8lPHsi7ngvCa8TEWVCZx)l38vFZ()M7muw8YgUGkmX4t(JM(ylC85f3PxgD52)V27z95M466dLpKoA6hAs7qNs6h8O(lbPjevBzSHKjntT8dStTneztCYWqf6XklresQALmp6KoGtcGbmgCEaempSdeiPbmX)sDamuMPZ0V7HP)fKQvs(tDM8xqpN7D3v7J7DFy7qtNw)bzPDV3Z915EUN75P6RikiqbsnQ4aJngOf764bIrcNBc7xh71x4Vu5khLBsfw2bwEnQlZq1nHS)ZyYLpPJ1LVzNjp(SqxwR6(lrq2wJMHEIw7Kqnpg3K5YZsbPA(LEfBAOsMudQXdbvogdo1r3V1dXaYiCiWDmoNsf5AeDAEVc4K)p3c1EoysZxJbikY6fXpOFZqfiPuiIvRRGZ922HfNoUgNbWa2mLDLQ3CSQ376Su3xqR03Nnk4litf8XuYXy3s1(kOR8nzOkeoGjoGgJxOdvZ2T1eOysNE0zJQlCgTmDw310aCFUHyBBNPCWSvtUqDO0PldmJAwBNKrJPu3Ld8wFEKdLNmSuDOQivsNE8Qx)2UvhYllLgZwssYivAyhnO(zSIAcfc61orsd8bRvf6AWgHd2FPHflfZN3NDNa4961VYp3f9NgQ1RwsSy6KhOBFEjDrJ9eGaWqfIM3Oow5TTg(w)4n2zGiJP51PgtNxaRg2ALpHQDGyFrwpZNS)wIrD9gr)VKXlLDQrAr4TRGsynilYQBOTWdo02c)B3atLBrTtUw2ydgtgs6obyd4C4gGEcaoLVswfHPW8cjuVWBJR66GJZcskGH)eu9hQLklZnhv)YfKU0j(3ffx9Bq0FsQEfRsLYbDJqtnR7(4r26o16RV7Iz44s2hF5q(u)2jnEsSdITC1RNPocgGaAGeGa4dsdXvlour96Ltwa0YDZwSHLj5tD7Cp0K1U10vo78vU40gqpenYSiMsEljgkAbgSIl6qsI65Xs0sgS0)eg1uZf2fT6Y8gQM64qDtPt5vLhG0AxveE9B1qj7lnCNP9)6rZusqKCgyJA9pfrxiSRyrXYjYEXCSpR8dopSyU0z)kJ3yqjHmj7tewVVxxPxoNqAcagSNcC5vvOnTOBL1uvTicyPBMX4qu3Vnk3mQ5yXwIzykAAFi5C0XJFXgnkYxIugvEFWwm8A10)sqDxbvBOUBzlGow(QTANvVHxXwADSPuy0QMrLu0SJeGdr(tAZR0r08EhimkU1Fh5DSS3wDy0Bt8pkJ5v9TKGC90tnYVJ8xbEx8YiZ5UAMgUzUTWC2Z2MdH01pud8KRoDcD2aI2t4ORIgtr56KoKELcPPKMfKe3IA6SqDLCVmJt04Ux9zcyxTb2yZBZMyk9d72iBeOg3cR)WYVxVfXCKtr7scR8kp7vzNNQ5nI75MTRojZZB3w7vVKoptz4U8Z872bUvqkG3ApeAvUpVQNa75ERa0R8Dq6rFzJryBMr3sr776MJ3okNfrfwMyHF3Ga(DbU331OD(Tnym7eKnoR6VCduuOk3yAP7prdVcUMZMEOUXKsAY3Mdz1Mn95EzZA)L3x69UwLPpI79Hbwh4Xxvfw6dd68FbJA)kSQm4m2I6FBZ6z32Gpoy5b1CVnSTE)G1E(GGMqJQmhzECIhryV3q4ihtGzc12Vh35xc6tJVgmkdZGGCxHHsjiKXCVO(7STtyUYgu)UB9OHvdVzqpNPhGRNJqypDcxAxsieCGz4R1mFQFTx9wsph7QuUf0XvQHB67aZGkxMeMTJx7TNjxzgCbeymRcposrAmc07l4LL1rPuc(25MPBkxpheZ4sYmRD9BjBOUAVGSL24u965gt5Zq2sEvXkKRNqN1BIwic8XVY3tqGzjOK6DCnsTQX)Jev(5)FOYRQOYMXKxowjQRqMTwOEQ9mRy0GH7uPuqDKT1u7xWOCjmy6YmSq0LlYkptPJX4ud7cUWSpTKjdxjBNygfud70VQP4medhIYolm0cmC9JhNz5Go02RL92PKAxFm9m9SDZKpqF84MHrGBVEkY0SSVLnBxYJrHxP38vvcoU(RdmDQIU7C5ElDbAx9xEIvjy0hudnZAIG)HJMor4CIWmpjuc7N(omydP2x7QqU9IfdEPhDbmxz9p4e8nKcbEDc(3(XHbX1vq0gVUI10p7v38AhOiSme1NtaH8mQwbyycoBOBOFVb9ikKc1EMO7nVqIbZbO3ccz1CDiJM6BtkABJ8IbZLNysogRqF5gH4CNgEmnjK6MPRDQneRtQU3DrYlHkMxfhRPuDxLhvDEBvWhLXZcWeXMtH2zqJjSsncBwwufCQQFElCm84pyYhTdgLLa1TpYtcDocGqZgR3VUY8sHfgonUfJ8lFEBV72gmsFdS1iT1rhBRFBkmAtDBps4TnWGDgoYo2EhTnyN2uJT3BBVju2o7hQrp9V1idTTW92Hn1PVT1rpD1duRbgeAGiqpS)T2zhoDCG5uGi92zBD0zyJvrpXF8rmYS2JqOmeiqaDIzxGo)cm)zycJNH0KVGqY07FJnSxXH3i6NRfPXADryrJC(uadPmbuK4KQGYm3uAxGBcXqtuPRWWy8DUWWbjF2m5Znr(SfYNTs(CZKp3cQ97IfeZNjnmzSrVY9ZTymbal3zP0HhOFF0NyoRVcTnzYrxUHa3zPmYjVLKUhylxx5XGAqWxtwkahsCJIUgZJP4iNrOMCzgnwvtQjy(ilbnrE4Mi3VbyXn1KWuG4KejYV26SHNX)uezNC6zrnG3ZADJ1Fgs1aUX681jFvLKGId76RKUTnDz3KSYnfaWOdN6y34QNmT7hlO3MZTZSXV5Vzyt8kSAkqqF5BHx5RRuqGsc3oqcAb2mNci7fpibiwkbI(AvvgQuC4SvMlxRw5YdZdzpwel8aMpb2)b0sR8Mez2qvY6ialSVEpBhZpmQMGQFBcYOfLlmkVbVwruHYybaEnSqb)kquw8Wyr7flJ(aspZqUhLoAxHQtify3VRqfro(CAmTgQnSgtQxtop6oxmnXPF8b9tI9l1viheeNTk8bYf4ocYRGWdnJT3AsGk9KfoJiRD4iMwmstxnGbGJwgQBIwqRBcNzNDfAxus3YPKDIA1rmsgjovgRWe46Iv26y6udafffYfMzPp8HQz3yeIocyStyeRMlFw9ozg0ugrUY72QJsWJveZ5phtfcQnmnI4skMOcCFzB8PnB3PWhQ90HpT55hNouttGuUSW2UscBllP)LlAcF2eZczEwcbwY7FidsNuxGzx8wIQ5g9)qHIn920qgagaJU(jipOHNvSbTwU1ZcO)B0AOtsDqg0AOJOX7QtiKXhag4Zaxyhhm4we566VHxUHGT0IZ2)rNimaHveLn8gaOr)QKb5i3RGWAuKHAlC)WDa9YfzXVR5iJgSeE8Ws2k4sewDPbSpR9sgwUUPXg004QM25eto3HMWipihhAYcNBs1EKzynSAeGbQ6sBGPAilIUxKekpyzSoC8lQMyfxvTKXU6cowVftBtqdpjAb52xi6kkJG2L(IPrsU2dtAG8WUYzzCM3nCYYBFToINB(T1UGrEqdeQLYEUVFZ56r3qxH7lOH7wQCz7PJo7kCB91zKb7PVoTn(3A6Ee7OE0v1xsl7M(9SmUk6Y56M6e8nxIB4JLfuZF0wJPCfqdZNgIu(LZPPQ7zm97xHRRdXKfuVAhO1tvOCZHOQHkcTpIE)xgPIuL)KlPpnDu)AGGp1Crlml51RHxHxUL(C(X)a3LjvlsTKPH6UNb2ENH9AT4owoiqwI9O0SUdb6)6fKXJl2cSCVZkKqdZXXkxAk(Tez81fkiMgX(fI)wUJtn3MGI77aqBPLmcPqJG9swNcXWarRlTFwA8GNi)HtMX(NI8YL)Pp)RKmAktfJkdzRspPghhS1dJ5rcjzRSJSfCMwCmpWcUcgw2eO5PnqZoRb4P0yNpJXrlu8w8jstu2aHyOBhFk2CCVTpy4E9INKO8KWKNWHElknf5Tinzzy7rnig1JZstCdqcXpIatZA9BtYt(v9KvmVq8IEDXjr8KFq9MHzE(XYm5PXveMQ4J76b5MTgxjOV7GPkfn7WXesVrmT(Th0mF2t6S6haCkd92YVeW6B8u(qwFBvM13kh70sh)YKh0GVaVGFLpEE)mYt8aNu(uBacTqABq(k2mCWgCvNQ2))N44oLX1HhpDsf1SpqP4Xb65jlLz51vxwDtQoNIoIaWpBFIdxhg(94GJBn2lyJ7yAmdxu6pFyyTHEfj(yh1HG1tX6BGFhbSkZQDfnDgHe1BP)p7NiTPzx9MYKnFb)XscCHlMYZOflKE4Hboe6)5ki)1pnes4luPSPl(nLefIenZ(IEar8M07(BelfJqwyGsjtME)ZfP92gyqKoD4bdtE(mTNllCzA0ksw8zIrzrzuGMwMm9Kq0ZOi4q4whqBNO69WadX92BymlQl6zMecXaWJmOuO7o7D7DTJENSuw5oNN5aMx2d5COrecgn7bY)urjFFq677lxcHV4jY)mqPWwNeEeP3yosE5VegtwCj(wsKSiB0mYShn73(wcc5BJq)nmYIvQjrJ4IWSvRl(uDT46dLfyb7VkeveTShHSdxm1t(if2Xi2FAbrH4WWxCuSmy3FXGHizV0fx)IbxS5NCXnTyll2k81FMXNK3lZ(l2rJaNwfbAeHDhkHGy89V2KLFWuu3EQ2jgV6ND3Y39eln1uE8u5MxDO2QCUzLUWmsN5Cv)tZ(pV)jR(b3O89ovLtDTkFW8ub7lnXzKo69Q(XVRmXZ5pwLdJLSYCtlDRXWyGZh)UuiqdkJLVZ4LV3rOfEh98po0O1M9RPqQYXpETzV2qTbqS6cNNwhkiGsj9PJw5stj)WVEUQlmb9vaSOk9OYetwEH5HgwAIzlVW1GMb6R0YqGkadyiDHVQYhDBAulggVEgP5abH)x5dMTYjpCTt8L1M9MvM6lKM62sN8JWx2e8YYp8wsxf7ZQERJ0eNR6cpegxlD2BT0mNdlyJAlO8mX0hPYLMhkv57COY35Zx6OJlnXvuQrWaViudToGu57Cc60q1tDBPPUbDuu5SxP21pcTyWaaHXvhx2D1o780sU0uhQ2NE4QJExPJUq1PVvTBDvSlE6tvzSXR9opq2(BHgClqdsRbTS0yjELto2stElayWmx57)Xqlatqvo1Ksh7SLFW4vFWTGMT69)SQx(M0rv1fE)kx8Ya4R(5NvAIpbwULU6xIR(0GSa0oBgNqh7esh)g0jm8LtDOYp4uuN3EPZFAPJb4oxQ2TFhPJDBaztASXXY8H3w6q3hATY3)CWSVm4P9Xp8yWApc7wryt7hK3lDSVg7U0E)Dgx6iJRDai9E3yP35g0scfO2HojGnx(HxewRLo1LHHhwLjiRgTOc4Lo6zwAMlwB(3R2dpAtLVZrbGdZl1E4fQn9jHjcPJCEOp2wVd(86MfvM)KM9U0wvBVKwM5sNLUpe2D7juYCzlM)h3vH0hSHxRu0eOH91WGdodq6so058U)iM0CIl)LfdgJAbYhEgGgOSLRMkuMCrtmpk34c5kLFDXeHVLriegzDMejvsmZVupknrZKXfiez8eMeKywx49wcGbqSmnqjoo89d8Cl2b0ifYLo(I94zoS(YaE3XkgndqRDDWZjWnla3cPcH06ipdBWifYLrWtiX0huaF2JetfnrU99MBJe6x)fpr(NJpfQmcdhn(bIKmtUCfsnkovHwW5ppMyUsfIlel9EZNRqXGLsNyUdouHFF3d7pztT2NCd8g0gyTJUp5W50OkX1PVfgYPYvGCzEKyASbAhDO45sw32kx7m41LYLfFDiuOoHWG32UNjU6HqEMboOjmPqIRFDlU(hb)mMAar5VghwiGor2otmSqQ8)uLFIJrfxBiv(Fj)rE(ccXtJNES2c7Noq6(3S)WF(ta)fM4)PV6AH)cDWC527AkShQZKhcT79zkMl(i0dE(H)TU8Mor(FYltjm(kuuXgqADWjHIrlIhXa9UNgw5AxUdcNYfgpsimXFqoCysA(zTXGXDY0d7bqOqylKAon98FWC0jCI86F11SM1SwL32duTyn1CZBElBAuLzGDpjEFuIIgIrvNWtlgRLabBmqRp9i)934Fn
    ]]
    --[[

    -- 更新记录
    local updateTbl = {
        L["v3.2：支持英语本地化"],
        L["v3.1：修复了输入框变绿的问题"],
        L["v3.0：修复了拍卖框架的一个重叠问题"],
        L["v2.9：匿名模式下团长现在可以无视匿名。重复出价时现在需要点击确认框后才能出价"],
        L["v2.8：现在点击折叠按钮时，会重新排列位置。缩短拍卖结束后窗口消失的时间"],
        L["v2.7：手动输入的最低价格限制回调到之前的数值。优化窗口折叠效果"],
        L["v2.6：拍卖窗口刷新时，不再重新排列全部窗口，而是保持原位不变"],
        L["v2.5：拍卖金额超过1万时会进行缩写。ALT+点击折叠时，会对全部拍卖窗口折叠"],
        -- L["v2.4：3千-5千的加价幅度改为100，3万-5万的加价幅度改为1000"],
        -- L["v2.3：拍卖框体右上角的隐藏按钮改为折叠按钮"],
        -- L["v2.2：按加价时，可以直接把出价设置为合适的价格"],
        -- L["v2.1：如果你的出价太低时，出价框显示为红色"],
        -- L["v2.0：重做进入动画；按组合键时可以发送或观察装备"],
        -- L["v1.9：增加一个绿色钩子，用来表示你是否已经拥有该物品"],
        -- L["v1.8：增加出价记录；UI缩小了一点；提高了最小加价幅度"],
        -- L["v1.7：增加自动出价功能"],
        -- L["v1.6：增加显示正在拍卖的装备类型"],
        -- L["v1.5：拍卖价格为100~3000的加价幅度现在为100一次"],
        -- L["v1.4：增加一个开始拍卖时的动画效果"],
        -- L["v1.3：修复有部分玩家不显示拍卖界面的问题；当你是出价最高者时的高亮效果更加显眼"],
        -- L["v1.2：现在物品分配者也可以开始拍卖装备了"],
    }
     do
        local function OnClick(self, button)
            if button == "LeftButton" then
                if not CanSend() then return end
                if not WeakAurasOptions then
                    WeakAuras.OpenOptions()
                    BG.OnUpdateTime(function(self)
                        if not WeakAurasOptions.loadProgress:IsShown() then
                            self:SetScript("OnUpdate", nil)
                            self:Hide()
                            WeakAuras.Import(wa)
                        end
                    end)
                else
                    WeakAuras.Import(wa)
                end
            elseif button == "RightButton" then
                if self.frame and self.frame:IsVisible() then
                    self.frame:Hide()
                else
                    local f = CreateFrame("Frame", nil, self, "BackdropTemplate")
                    f:SetBackdrop({
                        bgFile = "Interface/ChatFrame/ChatFrameBackground",
                        insets = { left = 3, right = 3, top = 3, bottom = 3 }
                    })
                    f:SetBackdropColor(0, 0, 0, 1)
                    f:SetBackdropBorderColor(1, 1, 1, 0.6)
                    f:SetPoint("TOPLEFT", BG.MainFrame, "TOPLEFT", 0, -20)
                    f:SetPoint("BOTTOMRIGHT", BG.MainFrame, "BOTTOMRIGHT", 0, 0)
                    f:SetFrameLevel(310)
                    f:EnableMouse(true)
                    self.frame = f
                    local edit = CreateFrame("EditBox", nil, f)
                    edit:SetWidth(f:GetWidth())
                    edit:SetAutoFocus(true)
                    edit:EnableMouse(true)
                    edit:SetTextInsets(5, 20, 5, 10)
                    edit:SetMultiLine(true)
                    edit:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
                    edit:SetText(wa)
                    edit:HighlightText()
                    edit:SetCursorPosition(0)
                    self.edit = edit
                    local scroll = CreateFrame("ScrollFrame", nil, f, BG.scrollTemplate)
                    scroll:SetWidth(f:GetWidth() - 10)
                    scroll:SetHeight(f:GetHeight() - 10)
                    scroll:SetPoint("CENTER")
                    scroll.ScrollBar.scrollStep = BG.scrollStep
                    BG.CreateSrollBarBackdrop(scroll.ScrollBar)
                    BG.HookScrollBarShowOrHide(scroll)
                    scroll:SetScrollChild(edit)
                    edit:SetScript("OnEscapePressed", function()
                        f:Hide()
                    end)
                end
            end
            BG.PlaySound(1)
        end
        local function OnEnter(self)
            GameTooltip:SetOwner(self, "ANCHOR_NONE")
            GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMLEFT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self:GetText(), 1, 1, 1, true)
            if not BG.IsRetail then
                GameTooltip:AddLine(AddTexture("LEFT") .. L["一键导入WA字符串"])
                GameTooltip:AddLine(AddTexture("RIGHT") .. L["复制WA字符串"])
                GameTooltip:AddLine(" ", 1, 0, 0, true)
            end
            GameTooltip:AddDoubleLine(BG.IsRetail and L["拍卖版本："] or L["拍卖WA版本："], BGA.ver)
            if BG.IsRetail then
                GameTooltip:AddLine(" ", 1, 0, 0, true)
            end
            GameTooltip:AddLine(L["全新的拍卖方式，不再通过传统的聊天栏来拍卖装备，而是使用新的UI来拍卖。"], 1, 0.82, 0, true)
            GameTooltip:AddLine(" ", 1, 0, 0, true)
            if not BG.IsRetail then
                GameTooltip:AddLine(L["|cffFFFFFF安装WA：|r此WA是团员端，用于接收团长发出的拍卖消息，没安装的团员显示不了拍卖UI。请团长安装该WA字符串后发给团员安装。如果团员已经安装了BiaoGe插件，可以不用安装该WA。"], 1, 0.82, 0, true)
                GameTooltip:AddLine(" ", 1, 0, 0, true)
            end
            GameTooltip:AddLine(L["|cffFFFFFF拍卖教程：|r团长/物品分配者ALT+点击表格/背包/聊天框的装备来打开拍卖面板，填写起拍价、拍卖时长、拍卖模式即可开始拍卖。可同时拍卖多件装备。"], 1, 0.82, 0, true)
            GameTooltip:AddLine(" ", 1, 0, 0, true)
            GameTooltip:AddLine(L["更新记录："], 1, 1, 1, true)
            for i, text in ipairs(updateTbl) do
                GameTooltip:AddLine(text, 1, 0.82, 0, true)
            end
            GameTooltip:Show()
        end

        local bt = CreateFrame("Button", nil, BG.MainFrame)
        bt:SetPoint("LEFT", BG.ButtonMove, "RIGHT", BG.TopLeftButtonJianGe, 0)
        bt:SetNormalFontObject(BG.FontGreen15)
        bt:SetDisabledFontObject(BG.FontDis15)
        bt:SetHighlightFontObject(BG.FontWhite15)
        bt:RegisterForClicks("AnyUp")
        bt:SetText(BG.IsRetail and L["拍卖教程"] or L["拍卖WA"])
        bt:SetSize(bt:GetFontString():GetWidth(), 20)
        BG.SetTextHighlightTexture(bt)
        if not BG.IsRetail then
            bt:SetScript("OnClick", OnClick)
        end
        bt:SetScript("OnEnter", OnEnter)
        BG.GameTooltip_Hide(bt)
        BG.ButtonAucitonWA = bt
    end

    -- WA链接版本提醒
    local function ChangSendLink(self, event, msg, player, l, cs, t, flag, channelId, ...)
        if not _G.BGA.ver then
            return false, msg, player, l, cs, t, flag, channelId, ...
        end
        msg = msg:gsub("(%[WeakAuras:.+<BiaoGe>拍卖%s-v(%d+%.%d+)%])", function(wa, ver)
            ver = tonumber(ver)
            if ver then
                local myver = tonumber(_G.BGA.ver:match("v(%d+%.%d+)"))
                if myver and myver >= ver then
                    return wa .. "  " .. format(BG.STC_g1(L["（你当前版本是%s，无需下载）"]), _G.BGA.ver)
                else
                    return wa
                end
            end
        end)
        return false, msg, player, l, cs, t, flag, channelId, ...
    end

    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_YELL", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_GUILD", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_OFFICER", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_PARTY", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_PARTY_LEADER", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_RAID", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_RAID_LEADER", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_SAY", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_BN_WHISPER", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_BN_WHISPER_INFORM", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_INSTANCE_CHAT", ChangSendLink)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_INSTANCE_CHAT_LEADER", ChangSendLink)

    ------------------正在发送WA------------------
    hooksecurefunc(C_ChatInfo, "SendAddonMessage", function(prefix, msg, channel, player)
        local done, total, displayName, ver = strsplit(" ", msg)
        if not (prefix == "WeakAurasProg" and displayName:find("<BiaoGe>拍卖")) then return end
        if not sending[player] then
            sending[player] = true
            sendingCount[player] = sendingCount[player] or 0
            sendingCount[player] = sendingCount[player] + 1
            if sendingCount[player] > 2 then
                if not notShowSendingText[player] then
                    notShowSendingText[player] = true
                    BG.SendSystemMessage(format(L["由于%s多次点击WA链接，不再提示他的相关文本了。"], SetClassCFF(player)))
                end
            else
                BG.SendSystemMessage(format(L["%s正在接收拍卖WA。"], SetClassCFF(player)))
            end
            UpdateOnEnter(BG.ButtonRaidAuction)
            UpdateOnEnter(BG.StartAucitonFrame)
        end
        if done == total then
            sending[player] = nil
            sendDone[player] = true
            UpdateOnEnter(BG.ButtonRaidAuction)
            UpdateOnEnter(BG.StartAucitonFrame)
        end
    end)
     ]]
end)
