if BG.IsBlackListPlayer then return end
local AddonName, ns = ...
local ZL = BG.zongLan

local LibBG         = ns.LibBG
local L             = ZL.L
local GetClassColor = ns.GetClassColor

local RR            = ns.RR
local NN            = ns.NN
local RN            = ns.RN
local Size          = ns.Size
local RGB           = ns.RGB
local RGB_16        = ns.RGB_16
local GetClassRGB   = ns.GetClassRGB
local GetText_T     = ns.GetText_T
local AddTexture    = ns.AddTexture
local GetItemID     = ns.GetItemID
local Maxb          = ns.Maxb
local Round         = ns.Round

local realmID       = ZL.realmID

local pt            = print

local O             = {}

local IsAddOnLoaded = IsAddOnLoaded or C_AddOns.IsAddOnLoaded

function BG.AddZongLanOption(frame, addOn, position)
    if not ZL.IsRetail then return end
    local category, layout = Settings.RegisterCanvasLayoutCategory(frame, frame.name, frame.name)
    ZL.optionsID = category:GetID()
    Settings.RegisterAddOnCategory(category)
    return category
end

function BG.OpenZongLanOption()
    if ZL.IsRetail then
        if ZL.optionsID then
            Settings.OpenToCategory(ZL.optionsID)
        end
    else
        BG.MainFrame:Show()
        if BG.ClickTabButton and BG.ZongLanMainFrameTabNum then
            BG.ClickTabButton(BG.ZongLanMainFrameTabNum)
        elseif BG.ZongLanMainFrame then
            BG.ZongLanMainFrame:Show()
        end
    end
end

ZL.optionsName = L["角色总览"]
ZL.Init(function()
    -- 零售端：画布仍注册进暴雪设置面板（SettingsPanel.Container）；
    -- 非零售端：画布嵌入主界面「角色总览」页签宿主 BG.ZongLanMainFrame
    local SettingsContainer = ZL.IsRetail and SettingsPanel and SettingsPanel.Container or BG.ZongLanMainFrame
    local main = CreateFrame("Frame", nil, ZL.IsRetail and UIParent or BG.ZongLanMainFrame)
    do
        if ZL.IsRetail then main:Hide() end
        main.name = ZL.optionsName
        if not ZL.IsRetail then
            main:SetAllPoints(BG.ZongLanMainFrame)

            main:EnableMouse(true)
            main:SetScript("OnMouseDown", function(self, button)
                if button == "LeftButton" then
                    BG.MainFrame:GetScript("OnMouseDown")(BG.MainFrame)
                end
            end)
            main:SetScript("OnMouseUp", function(self, button)
                if button == "LeftButton" then
                    BG.MainFrame:GetScript("OnMouseUp")(BG.MainFrame)
                end
            end)
        end
        BG.AddZongLanOption(main)

        local top
        if ZL.IsRetail then
            local t = main:CreateFontString()
            t:SetFont(ZL.Font, 16, "OUTLINE")
            t:SetText(L["|cff00BFFF<%s> 角色总览|r"]:format(AddonName))
            t:SetPoint("TOPLEFT", main, 15, 0)
            top = t
        end
        -- 重载
        local rlButton = ZL.CreateButton(main)
        rlButton:SetSize(80, 22)
        rlButton:SetPoint("TOPRIGHT", ZL.IsRetail and -5 or -45, 0)
        rlButton:SetText(L["重载界面"])
        rlButton:SetScript("OnClick", function(self)
            ReloadUI()
        end)
        rlButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self:GetText(), 1, 1, 1, true)
            GameTooltip:AddLine(L["不能即时生效的设置在重载后生效。"], 1, .82, 0, true)
            GameTooltip:Show()
        end)
        rlButton:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
        end)
        -- 重置配置
        local bt = ZL.CreateButton(main)
        bt:SetSize(80, 22)
        bt:SetPoint("RIGHT", rlButton, "LEFT", -10, 0)
        bt:SetText(L["重置配置"])
        bt:SetScript("OnClick", function(self)
            if not StaticPopupDialogs["BiaoGe_Overview_Reset"] then
                StaticPopupDialogs["BiaoGe_Overview_Reset"] = {
                    text = L["确认重置总览插件的所有配置文件？包括角色总览、设置选项等等全部都会被重置。"],
                    button1 = L["是"],
                    button2 = L["否"],
                    OnAccept = function()
                        -- 存档实际保存在 BiaoGe.zongLan（全局 ZongLan 只是运行时别名）。
                        -- 旧写法 ZongLan = nil 既清不掉存档，还会让 PLAYER_LOGOUT 钩子索引 nil 报错。
                        -- 这里清掉 BiaoGe.zongLan，重载后 Overview.lua 会重建空表；别名保留，登出钩子写入随登出丢弃。
                        if type(BiaoGe) == "table" then
                            BiaoGe.zongLan = nil
                        end
                        ReloadUI()
                    end,
                    OnCancel = function()
                    end,
                    timeout = 0,
                    whileDead = true,
                    hideOnEscape = true,
                    showAlert = true,
                }
            end
            StaticPopup_Show("BiaoGe_Overview_Reset")
        end)
        bt:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self:GetText(), 1, 1, 1, true)
            GameTooltip:AddLine(L["重置总览插件的所有配置文件，包括角色总览、设置选项等等全部都会被重置。"], 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        bt:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
        end)

        -- 打开角色总览
        do
            local bt = ZL.CreateButton(main)
            bt:SetSize(170, 22)
            bt:SetPoint("TOPRIGHT", -5, -35)
            bt:SetText(L["打开角色总览"])
            bt:SetScript("OnClick", function(self)
                ZL.SetFBCD(nil, nil, true)
            end)
        end
    end
    -- 背景框
    do
        local f = CreateFrame("Frame", nil, main, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface/ChatFrame/ChatFrameBackground",
            edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
            edgeSize = 16,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        f:SetBackdropColor(0, 0, 0, 0.4)
        f:SetPoint("TOPLEFT", SettingsContainer, 5, -60)
        f:SetPoint("BOTTOMRIGHT", SettingsContainer, -5, 0)
        ZL.optionsBackground = f
        if not ZL.IsRetail then
            f:EnableMouse(false)
        end

        SettingsContainer:HookScript("OnMouseDown", function(self, enter)
            local f = GetCurrentKeyBoardFocus()
            if f then
                f:ClearFocus()
            end
        end)
    end

    -- 子选项
    local Frames = {}
    local base, roleOverview
    do
        local last

        function ZL.OptionsCreateTab(name, text) -- "Options_biaoge",L["表格"]
            local bt = CreateFrame("Button", "ZL.Button" .. name, main)
            bt:SetHeight(25)
            bt:SetNormalFontObject(ZL.FontBlue15)
            bt:SetDisabledFontObject(ZL.FontWhite18)
            bt:SetHighlightFontObject(ZL.FontWhite15)
            local tex = bt:CreateTexture(nil, "ARTWORK") -- 高亮材质
            tex:SetTexture("interface/paperdollinfoframe/ui-character-tab-highlight")
            bt:SetHighlightTexture(tex)
            if not last then
                bt:SetPoint("TOPLEFT", 15, -35)
            else
                bt:SetPoint("LEFT", last, "RIGHT", 0, 0)
            end
            bt:SetText(text)
            local t = bt:GetFontString()
            bt:SetWidth(t:GetStringWidth() + 20)
            ZL["Button" .. name] = bt
            last = bt
            bt:SetScript("OnClick", function(self)
                ZL.HideTab(Frames, ZL["Frame" .. name])
                ZongLan.options.lastFrame = "Frame" .. name
                ZL.PlaySound(1)
            end)

            local f = CreateFrame("Frame", nil, bt)
            tinsert(Frames, f)
            f:Hide()
            ZL["Frame" .. name] = f
            local frame = CreateFrame("Frame", nil, f)
            frame:SetSize(1, 1)
            local scroll = CreateFrame("ScrollFrame", nil, f, ZL.scrollTemplate)
            local frameName = "Frame" .. name
            scroll:SetPoint("TOPLEFT", SettingsContainer, 15, -70)
            scroll:SetPoint("BOTTOMRIGHT", SettingsContainer, -35, 10)
            scroll.ScrollBar.scrollStep = ZL.scrollStep
            ZL.CreateSrollBarBackdrop(scroll.ScrollBar)
            ZL.HookScrollBarShowOrHide(scroll)
            scroll:SetScrollChild(frame)
            frame.scroll = scroll
            ZongLan.options.optionsScrollPosition = ZongLan.options.optionsScrollPosition or {}
            scroll:HookScript("OnVerticalScroll", function(self, offset)
                ZongLan.options.optionsScrollPosition[frameName] = offset
            end)
            f:HookScript("OnShow", function()
                ZL.After(0, function()
                    if not f:IsShown() then return end
                    local offset = ZongLan.options.optionsScrollPosition[frameName] or 0
                    local _, maxOffset = scroll.ScrollBar:GetMinMaxValues()
                    scroll:SetVerticalScroll(min(offset, maxOffset))
                end)
            end)
            -- 非零售端：内容区左键拖拽转发给主界面（在设置页任意空白处按住可拖动主框）
            local function ForwardDrag(self, button)
                if button == "LeftButton" and BG.MainFrame and BG.MainFrame.GetScript then
                    BG.MainFrame:GetScript("OnMouseDown")(BG.MainFrame)
                end
            end
            local function ForwardDragStop(self, button)
                if button == "LeftButton" and BG.MainFrame and BG.MainFrame.GetScript then
                    BG.MainFrame:GetScript("OnMouseUp")(BG.MainFrame)
                end
            end

            scroll:EnableMouse(true)
            scroll:SetScript("OnMouseDown", ForwardDrag)
            scroll:SetScript("OnMouseUp", ForwardDragStop)

            f:EnableMouse(true)
            f:SetScript("OnMouseDown", ForwardDrag)
            f:SetScript("OnMouseUp", ForwardDragStop)

            return frame
        end

        base = ZL.OptionsCreateTab("Options_base", L["常规"])
        roleOverview = ZL.OptionsCreateTab("Options_roleOverview", L["显示内容"])
        -- 「角色管理」子页签已移除：角色数据统一在主界面「设置 → 角色配置」里管理（双层并集+删除）
        -- 总览视图：专门用来看角色总览表格本体
        local viewTab = ZL.OptionsCreateTab("Options_view", L["总览视图"])

        do
            local f = ZL.FrameOptions_view
            -- 自建内嵌视图：滚动框 + 内容宿主，由 SetFBCD 内嵌模式把总览表格渲染进来（不借用总览浮动窗口）
            local embedScroll = CreateFrame("ScrollFrame", nil, f, ZL.scrollTemplate)
            embedScroll:SetPoint("TOPLEFT", SettingsContainer, 15, -70)
            embedScroll:SetPoint("BOTTOMRIGHT", SettingsContainer, -35, 10)
            embedScroll.ScrollBar.scrollStep = ZL.scrollStep
            ZL.CreateSrollBarBackdrop(embedScroll.ScrollBar)
            ZL.HookScrollBarShowOrHide(embedScroll)
            local embedHost = CreateFrame("Frame", nil, embedScroll)
            embedHost:SetSize(1, 1)
            embedScroll:SetScrollChild(embedHost)

            local contentW, contentH
            -- 等比适配：表格比内容区宽时整体缩小（滚动框放大自身尺寸抵消缩放，屏幕上仍占满内容区）
            local function RefitEmbed()
                local availW = SettingsContainer:GetWidth() - 50
                local availH = SettingsContainer:GetHeight() - 80
                if availW <= 0 or availH <= 0 then
                    return
                end
                local s = 1
                if contentW and contentW > availW then
                    s = availW / contentW
                end
                embedScroll:ClearAllPoints()
                embedScroll:SetPoint("TOPLEFT", SettingsContainer, 15, -70)
                embedScroll:SetSize(availW / s, availH / s)
                embedScroll:SetScale(s)
                embedHost:SetSize(contentW or 1, contentH or 1)
            end

            -- 在内嵌视图里重建总览表格
            local function ShowOverviewInTab()
                ZL.SetFBCD(nil, nil, true, true, embedHost)
                local ov = ZL.FBCDFrameEmbedded
                if ov then
                    contentW, contentH = ov:GetSize()
                    RefitEmbed()
                    if embedScroll.UpdateScrollChildRect then
                        embedScroll:UpdateScrollChildRect()
                    end
                    embedScroll:SetVerticalScroll(0)
                end
            end
            -- 供总览数据/设置变动时同步重建内嵌视图（ZL.RefreshFBCDFrame 调用）
            ZL.RebuildEmbeddedOverview = function()
                if f:IsShown() then
                    ShowOverviewInTab()
                end
            end

            -- 子页签显示：自动打开总览
            f:HookScript("OnShow", function()
                ZL.After(0, function()
                    if f:IsShown() then
                        ShowOverviewInTab()
                    end
                end)
            end)
            -- 子页签已显示时再点页签按钮：重建刷新
            if ZL.ButtonOptions_view then
                ZL.ButtonOptions_view:HookScript("OnClick", function()
                    if f:IsShown() then
                        ShowOverviewInTab()
                    end
                end)
            end
            -- 主窗口尺寸变化时重新适配
            SettingsContainer:HookScript("OnSizeChanged", function()
                if f:IsShown() then
                    RefitEmbed()
                end
            end)
            -- 子页签隐藏：内嵌表格随宿主自动隐藏，这里顺手收起并清引用
            f:HookScript("OnHide", function()
                if ZL.FBCDFrameEmbedded then
                    ZL.FBCDFrameEmbedded:Hide()
                end
            end)
        end

        local function RestoreZongLanTab()
            local target = ZL.FrameOptions_roleOverview
            if ZongLan.options.lastFrame and ZL[ZongLan.options.lastFrame] then
                target = ZL[ZongLan.options.lastFrame]
            end
            ZL.HideTab(Frames, target)
        end

        ZL.Init2(function()
            RestoreZongLanTab()

            -- 显示「角色总览」页签时隐藏主界面顶行按钮，关闭时还原（与「设置」页签一致）
            if BG.ZongLanMainFrame then
                local topButtons = { BG.ShuoMingShu, BG.ButtonSheZhi, BG.ButtonMove, BG.ButtonMap, BG.ButtonAuctionLog }
                BG.ZongLanMainFrame:HookScript("OnShow", function()
                    RestoreZongLanTab()

                    for _, bt in ipairs(topButtons) do
                        if bt then bt:Hide() end
                    end
                end)
                BG.ZongLanMainFrame:HookScript("OnHide", function()
                    for _, bt in ipairs(topButtons) do
                        if bt then bt:Show() end
                    end
                end)
            end
        end)
    end

    -- 模板
    do
        -- 滑块
        do
            local function OnValueChanged(self, value)
                value = Round(tonumber(value), 2)
                ZongLan.options[self.name] = value
                self.Text:SetText(value)
                local minValue, maxValue = self:GetMinMaxValues()
                if value == minValue then
                    self.leftButton:Disable()
                else
                    self.leftButton:Enable()
                end
                if value == maxValue then
                    self.rightButton:Disable()
                else
                    self.rightButton:Enable()
                end
            end
            local function Button_OnClick(self)
                local slider = self:GetParent()
                local value = slider:GetValue()
                if self.type == "left" then
                    slider:SetValue(value - slider.step)
                else
                    slider:SetValue(value + slider.step)
                end
                ZL.PlaySound(1)
            end
            function O.CreateSlider(name, text, parent, minValue, maxValue, step, x, y, ontext, width, isSmall)
                local f = CreateFrame("Frame", nil, parent)
                f:SetSize(30, 30)
                f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                local t = f:CreateFontString()
                t:SetFont(ZL.Font, 15, "OUTLINE")
                t:SetPoint("CENTER")
                t:SetTextColor(1, 1, 1)
                t:SetText(text)
                f:SetWidth(t:GetStringWidth())
                f:SetScript("OnEnter", function(self)
                    if ontext then
                        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                        GameTooltip:ClearLines()
                        for i, text in ipairs(ontext) do
                            if i == 1 then
                                GameTooltip:AddLine(text, 1, 1, 1, true)
                            else
                                GameTooltip:AddLine(text, 1, 0.82, 0, true)
                            end
                        end
                        GameTooltip:Show()
                    end
                end)
                f:SetScript("OnLeave", GameTooltip_Hide)
                f:SetScript("OnMouseDown", function(self, button)
                    if button == "RightButton" and ZongLan.options[name .. "reset"] then
                        self.slider:SetValue(ZongLan.options[name .. "reset"])
                    end
                end)

                local slider = CreateFrame("Slider", nil, f, "MinimalSliderTemplate")
                slider:SetPoint("LEFT", f, "RIGHT", isSmall and 20 or 30, 0)
                slider:SetWidth(width or 150)
                slider:SetMinMaxValues(minValue, maxValue)
                slider:SetValueStep(step)
                slider:SetObeyStepOnDrag(true)
                slider:SetHitRectInsets(0, 0, 0, 0)
                slider:SetValue(ZongLan.options[name])
                slider.name = name
                slider.step = step
                f.slider = slider
                slider:SetScript("OnValueChanged", OnValueChanged)
                ZL.options["button" .. name] = slider

                local bt = CreateFrame("Button", nil, slider)
                bt:SetSize(13, 19)
                bt:SetPoint("RIGHT", slider, "LEFT", -4, 0)
                bt:RegisterForClicks("AnyUp")
                bt.type = "left"
                bt:SetNormalAtlas("Minimal_SliderBar_Button_Left")
                slider.leftButton = bt
                bt:SetScript("OnClick", Button_OnClick)

                local bt = CreateFrame("Button", nil, slider)
                bt:SetSize(13, 19)
                bt:SetPoint("LEFT", slider, "RIGHT", 4, 0)
                bt:RegisterForClicks("AnyUp")
                bt.type = "right"
                bt:SetNormalAtlas("Minimal_SliderBar_Button_Right")
                slider.rightButton = bt
                bt:SetScript("OnClick", Button_OnClick)

                local t = slider:CreateFontString()
                t:SetFont(ZL.Font, 15, "OUTLINE")
                t:SetPoint("LEFT", slider, "RIGHT", isSmall and 20 or 30, 0)
                t:SetTextColor(1, .82, 0)
                t:SetText(ZongLan.options[name])
                slider.Text = t

                return slider, f
            end
        end
        -- 多选按钮
        do
            local function OnClick(self)
                if self:GetChecked() then
                    ZongLan.options[self.name] = 1
                else
                    ZongLan.options[self.name] = 0
                end
                if self.child then
                    for _, f in pairs(self.child) do
                        f:SetShown(self:GetChecked())
                    end
                end
                if self.callback then
                    local func, arg1, arg2, arg3, arg4, arg5 = unpack(self.callback)
                    func(arg1, arg2, arg3, arg4, arg5)
                end
                ZL.PlaySound(1)
            end
            local function OnEnter(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                GameTooltip:ClearLines()
                if type(self.ontext) == "table" then
                    for i, text in ipairs(self.ontext) do
                        if i == 1 then
                            GameTooltip:AddLine(text, 1, 1, 1, true)
                        else
                            GameTooltip:AddLine(text, 1, 0.82, 0, true)
                        end
                        GameTooltip:Show()
                    end
                else
                    GameTooltip:SetText(self.ontext)
                end
            end
            local function OnLeave(self)
                GameTooltip:Hide()
            end
            local function OnShow(self)
                self:SetChecked(ZongLan.options[self.name] == 1)
            end
            function O.CreateCheckButton(name, text, parent, x, y, ontext, long, callback)
                local bt = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
                bt:SetSize(30, 30)
                bt:SetPoint("TOPLEFT", parent, x, y)
                bt.Text:SetFont(ZL.Font, 15, "OUTLINE")
                bt.Text:SetText(text)
                bt.Text:SetWordWrap(false)
                bt.Text:SetWidth(min(bt.Text:GetStringWidth() + 20, (type(long) == 'number' and long) or (long and 500 or 160)))
                bt:SetHitRectInsets(0, -bt.Text:GetWidth(), 0, 0)
                bt.name = name
                bt.ontext = ontext
                bt.callback = callback
                ZL.options["button" .. name] = bt
                bt:SetChecked(ZongLan.options[name] == 1)
                bt:SetScript("OnClick", OnClick)
                bt:SetScript("OnEnter", OnEnter)
                bt:SetScript("OnLeave", OnLeave)
                bt:SetScript("OnShow", OnShow)
                return bt
            end
        end
        -- 输入框
        do
            function O.CreateEditBox(name, text, parent, x, y, isNumeric, callback, width)
                local t = parent:CreateFontString()
                t:SetFont(ZL.Font, 15, "OUTLINE")
                t:SetPoint("TOPLEFT", parent, x, y)
                t:SetTextColor(1, 1, 1)
                t:SetText(text)
                ZL.options["Text" .. name] = t

                local edit = CreateFrame("EditBox", nil, parent, ZL.editTemplate)
                edit:SetSize(width or 50, 20)
                edit:SetPoint("LEFT", t, "RIGHT", 10, 0)
                edit:SetText(ZongLan.options[name] or (isNumeric and 0 or ""))
                edit:SetAutoFocus(false)
                edit:SetNumeric(isNumeric)
                ZL.SetEditBaseClass(edit)
                ZL.options["button" .. name] = edit
                edit:SetScript("OnTextChanged", function(self)
                    local value = self:GetText()
                    if isNumeric then
                        value = tonumber(value) or 0
                    end
                    ZongLan.options[name] = value
                    if callback then
                        callback(self, value)
                    end
                end)

                return edit
            end
        end
        -- 线
        do
            function O.CreateLine(parent, y, height)
                local l = parent:CreateLine()
                l:SetColorTexture(RGB("808080", 1))
                l:SetStartPoint("TOPLEFT", 5, y)
                l:SetEndPoint("TOPLEFT", SettingsContainer:GetWidth() - 20, y)
                l:SetThickness(height or 1.5)
                return l
            end
        end
        -- 快捷键
        do
            function O.CreateBindKey(parent, x, y, wdith, bindKey, name)
                local bt = ZL.CreateButton(parent)
                bt:SetSize(wdith or 130, 25)
                bt.bindKey = bindKey
                bt:SetScript("OnClick", function(self)
                    local category
                    for i, v in pairs(SettingsPanel:GetAllCategories()) do
                        if v.name == SETTINGS_KEYBINDINGS_LABEL then
                            category = v
                            break
                        end
                    end
                    if category then
                        SettingsPanel:SelectCategory(category)
                        SettingsPanel.Container.SettingsList.ScrollBox:ScrollToEnd()
                        for _, f in pairs({ SettingsPanel.Container.SettingsList.ScrollBox.ScrollTarget:GetChildren() }) do
                            if f.Button and f.Button.Text and f.Button.Text:GetText() == ZL.optionsName then
                                local initializer = f:GetElementData()
                                local data = initializer.data
                                data.expanded = nil;
                                f.Button:Click()
                            end
                        end
                        ZL.After(0, function()
                            SettingsPanel.Container.SettingsList.ScrollBox:ScrollToEnd()
                        end)
                    end
                end)
                bt:SetScript("OnShow", function(self)
                    local key1, key2 = GetBindingKey(self.bindKey)
                    if key1 or key2 then
                        bt:SetText(key1 or key2)
                    else
                        bt:SetText(L["无"])
                    end
                end)
                local f = CreateFrame("Frame", nil, parent)
                f:SetSize(20, 20)
                f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                local t = f:CreateFontString()
                t:SetFont(ZL.Font, 15, "OUTLINE")
                t:SetPoint("CENTER")
                t:SetText(name)
                f:SetWidth(t:GetStringWidth())
                bt:SetPoint("LEFT", f, "RIGHT", 15, 0)
            end
        end
        -- 下拉菜单
        do
            function O.CreateDropDown(name, text, parent, tbl, x, y, callback, width)
                local t = parent:CreateFontString()
                t:SetFont(ZL.Font, 15, "OUTLINE")
                t:SetPoint("TOPLEFT", parent, x, y)
                t:SetTextColor(1, 1, 1)
                t:SetText(text)
                ZL.options["Text" .. name] = t

                local function GetText(key)
                    for _, v in ipairs(tbl) do
                        if v.key == key then
                            return v.text
                        end
                    end
                end

                local dropDown = LibBG:Create_UIDropDownMenu(nil, parent)
                dropDown:SetPoint("LEFT", t, "RIGHT", 5, 0)
                LibBG:UIDropDownMenu_SetWidth(dropDown, width or 150)
                LibBG:UIDropDownMenu_SetText(dropDown, GetText(ZongLan.options[name]))
                LibBG:UIDropDownMenu_SetAnchor(dropDown, 0, 0, "TOP", dropDown, "BOTTOM")
                ZL.options["button" .. name] = dropDown

                LibBG:UIDropDownMenu_Initialize(dropDown, function(self, level)
                    for _, v in ipairs(tbl) do
                        local option = v
                        local info = LibBG:UIDropDownMenu_CreateInfo()
                        info.text = option.text
                        info.arg1 = option.key
                        info.func = function()
                            ZongLan.options[name] = option.key
                            LibBG:UIDropDownMenu_SetText(dropDown, GetText(option.key))
                            if callback then
                                callback(dropDown, option.key, option)
                            end
                        end
                        info.checked = ZongLan.options[name] == option.key
                        LibBG:UIDropDownMenu_AddButton(info)
                    end
                end)

                return dropDown
            end
        end
    end

    local function SetParent(self, key)
        if ZongLan.options[key] ~= 1 then
            self:Hide()
        end
        local parent = ZL.options["button" .. key]
        parent.child = parent.child or {}
        tinsert(parent.child, self)
        if not parent.hookDisable then
            parent.hookDisable = true
            hooksecurefunc(parent, "Disable", function()
                if parent.Text then
                    parent.Text:SetTextColor(.5, .5, .5)
                end
                for i, child in ipairs(parent.child) do
                    child:Hide()
                end
            end)
        end
    end
    --------------------------------------------------------------------------------------------------------------------------------------------------------
    --------------------------------------------------------------------------------------------------------------------------------------------------------

    -- 常规
    do
        local parent = base
        local height = 0
        local h = 10

        -- UI缩放
        do
            local name = "roleOverviewScale"
            ZL.options[name .. "reset"] = 1
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local ontext = nil
            local f = O.CreateSlider(name, (L["UI缩放："]), parent, 0.5, 1.5, 0.01, 15, height - h, ontext)
            f:HookScript("OnValueChanged", function(self, value)
                ZL.UpdateFBCDFrameScale()
            end)
        end
        h = h + 30
        -- 背景透明度
        do
            local name = "roleOverviewAlpha"
            ZL.options[name .. "reset"] = .9
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local ontext = nil
            local f = O.CreateSlider(name, (L["背景透明度："]), parent, 0.1, 1.0, 0.01, 15, height - h, ontext)
            f:HookScript("OnValueChanged", function(self, value)
                if ZL.FBCDFrame then
                    ZL.FBCDFrame:SetBackdropColor(0, 0, 0, value)
                end
            end)
        end
        h = h + 35
        -- 快捷键
        do
            O.CreateBindKey(parent, 15, -h, nil, "ZONGLAN_ROLEOVERVIEW", L["快捷键："])
        end
        h = h + 35
        -- 字体
        if ZL.fontList then
            local name = "font"
            local tbl = {}
            for _, font in ipairs(ZL.fontList) do
                tinsert(tbl, { key = font, text = font })
            end
            ZongLan.options[name] = ZongLan.font
            local dropDown = O.CreateDropDown(name, L["字体（需重载）"] .. "：", parent, tbl, 15, -h,
                function(_, key)
                    ZongLan.font = key
                end)

            local preview = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            preview:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeSize = 1,
            })
            preview:SetBackdropColor(0, 0, 0, 0.5)
            preview:SetBackdropBorderColor(0, 0, 0, 1)
            preview.text = preview:CreateFontString()
            preview.text:SetPoint("CENTER")
            preview.text:SetTextColor(1, 1, 1)
            preview.text:SetJustifyH("LEFT")
            preview:Hide()

            function preview:Update(button, font)
                self:SetParent(button)
                self:ClearAllPoints()
                self:SetPoint("BOTTOMLEFT", button, "TOPRIGHT", 0, 0)
                self.text:SetFont(format("Fonts\\%s", font), 15, "OUTLINE")
                self.text:SetText(font .. L["字体预览\n\n总览插件\n1234567890"])
                self:SetSize(self.text:GetStringWidth() + 10, self.text:GetStringHeight() + 10)
                self:Show()
            end

            LibBG:ForEachRow(function(button)
                button:HookScript("OnEnter", function()
                    if not LibBG:IsOpen(dropDown) then return end
                    if button.arg1 then
                        preview:Update(button, button.arg1)
                    end
                end)
                button:HookScript("OnLeave", function() preview:Hide() end)
                button:HookScript("OnHide", function() preview:Hide() end)
            end)
        end

        h = h + 35
        -- 排序
        do
            local name = "roleOverviewSort1"
            ZL.options[name .. "reset"] = "iLevel-class-player"
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local tbl = {
                { key = "iLevel-class-player", text = L["装等-职业-名字"] },
                { key = "class-iLevel-player", text = L["职业-装等-名字"] },
                { key = "iLevel-player", text = L["装等-名字"] },
                { key = "class-player", text = L["职业-名字"] },
                { key = "player", text = L["名字"] },
                { key = "custom", text = L["自定义排序"] },
            }

            local dropDown = O.CreateDropDown(name, L["排序方式："], parent, tbl, 15, -h,
                function(self, key)
                    if key == "custom" and ZL.InitializeRoleOverviewCustomSort then
                        ZL.InitializeRoleOverviewCustomSort()
                    elseif ZL.RoleOverviewSortFrame and ZL.RoleOverviewSortFrame:IsVisible() then
                        ZL.RoleOverviewSortFrame:Hide()
                    end
                    self.bt:SetShown(key == "custom")
                    ZL.RefreshFBCDFrame()
                end)

            dropDown.bt = ZL.CreateButton(dropDown)
            dropDown.bt:SetSize(100, 25)
            dropDown.bt:SetPoint("LEFT", dropDown, "RIGHT", 5, 0)
            dropDown.bt:SetText(L["修改排序"])
            dropDown.bt:SetShown(ZongLan.options[name] == "custom")
            dropDown.bt:SetScript("OnClick", function(self)
                ZL.PlaySound(1)
                if ZL.RoleOverviewSortFrame and ZL.RoleOverviewSortFrame:IsVisible() then
                    ZL.RoleOverviewSortFrame:Hide()
                else
                    ZL.CreateRoleOverviewSortFrame(self)
                end
            end)
        end

        h = h + 35
        -- 默认显示
        do
            local name = "roleOverviewDefaultShow"
            ZL.options[name .. "reset"] = "one"
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local tbl = {
                { key = "one", text = L["当前服务器角色"] },
                { key = "all", text = L["全部服务器角色"] },
            }

            O.CreateDropDown(name, L["默认显示："], parent, tbl, 15, -h,
                function()
                    ZL.RefreshFBCDFrame()
                end)
        end

        h = h + 35
        -- 布局
        do
            local name = "roleOverviewLayout"
            if ZL.IsRetail then
                ZL.options[name .. "reset"] = "new"
            else
                ZL.options[name .. "reset"] = "up_down"
            end
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local tbl = {
                { key = "up_down", text = L["横向布局1"] },
                { key = "left_right", text = L["横向布局2"] },
                { key = "new", text = L["竖向布局"] },
            }

            O.CreateDropDown(name, L["布局方式："], parent, tbl, 15, -h,
                function()
                    ZL.RefreshFBCDFrame()
                end)
        end

        h = h + 35
        -- 屏蔽等级
        do
            local name = "roleOverviewNotShowLevel"
            ZL.options[name .. "reset"] = 0
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]

            O.CreateEditBox(name, L["仅显示高于该等级的角色："], parent, 15, -h, true)
        end

        h = h + 35
        -- 屏蔽装等
        do
            local name = "roleOverviewNotShowiLevel"
            ZL.options[name .. "reset"] = 0
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]

            O.CreateEditBox(name, L["仅显示高于该装等的角色："], parent, 15, -h, true)
        end

        h = h + 30
        -- 悬浮框
        local mainIconOptions
        do
            local name = "mainIcon"
            ZL.options[name .. "reset"] = 0
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local ontext = {
                L["显示悬浮框"],
            }
            local check = O.CreateCheckButton(name, L["显示悬浮框"], parent, 15, -h, ontext, true, {
                function()
                    if ZL.MainIcon then
                        ZL.MainIcon:SetShown(ZongLan.options[name] == 1)
                    end
                end,
            })
            local more = CreateFrame("Button", nil, parent)
            more:SetNormalFontObject(ZL.FontGold15)
            more:SetHighlightFontObject(ZL.FontWhite15)
            more:SetText(L["更多选项"])
            more:SetSize(more:GetFontString():GetStringWidth() + 10, 25)
            more:SetPoint("LEFT", check.Text, "RIGHT", 0, 0)
            SetParent(more, "mainIcon")

            mainIconOptions = CreateFrame("Frame", nil, more, "BackdropTemplate")
            mainIconOptions:SetSize(300, 120)
            mainIconOptions:SetPoint("TOPLEFT", more, "BOTTOMLEFT", 5, -5)
            mainIconOptions:SetFrameLevel(parent:GetFrameLevel() + 20)
            mainIconOptions:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
                edgeSize = 16,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            mainIconOptions:SetBackdropColor(0, 0, 0, .95)
            mainIconOptions:SetBackdropBorderColor(.5, .5, .5)
            mainIconOptions:EnableMouse(true)
            mainIconOptions:Hide()

            local close = CreateFrame("Button", nil, mainIconOptions, "UIPanelCloseButton")
            close:SetPoint("TOPRIGHT", -2, -2)
            close:SetScript("OnClick", function()
                mainIconOptions:Hide()
            end)
            more:SetScript("OnClick", function()
                mainIconOptions:SetShown(not mainIconOptions:IsShown())
                ZL.PlaySound(1)
            end)
            more:SetScript("OnHide", function()
                mainIconOptions:Hide()
            end)
        end

        -- 悬浮框缩放
        do
            local name = "mainIconScale"
            ZL.options[name .. "reset"] = 1
            ZongLan.options[name] = tonumber(ZongLan.options[name]) or ZL.options[name .. "reset"]
            local ontext = {
                L["悬浮框缩放"] .. L["|cff808080（右键还原设置）|r"],
                L["调整悬浮框UI的大小。"],
            }
            local slider, sliderLabel = O.CreateSlider(name, L["悬浮框缩放："], mainIconOptions, 0.5, 1.5, 0.01, 10, -5, ontext, 70)
            sliderLabel:EnableMouse(true)
            sliderLabel:SetScript("OnMouseDown", function(_, button)
                if button == "RightButton" then
                    slider:SetValue(ZL.options[name .. "reset"])
                    ZL.PlaySound(1)
                end
            end)
            slider:HookScript("OnValueChanged", function(_, value)
                if ZL.MainIcon then
                    ZL.MainIcon:SetScale(value)
                end
            end)
        end

        -- 悬浮框层级
        do
            local name = "mainIconFrameLevel"
            ZL.options[name .. "reset"] = "HIGH"
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local tbl = {}
            for _, strata in ipairs({ "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }) do
                tinsert(tbl, { key = strata, text = strata })
            end
            O.CreateDropDown(name, L["悬浮框层级："], mainIconOptions, tbl, 10, -47,
                function(_, key)
                    if ZL.MainIcon then
                        ZL.MainIcon:SetFrameStrata(key)
                    end
                end, 100)
        end

        -- 悬浮框插件名字
        do
            local name = "mainIconShowName"
            ZL.options[name .. "reset"] = 1
            if ZongLan.options[name] == nil then
                ZongLan.options[name] = ZL.options[name .. "reset"]
            end
            local ontext = {
                L["悬浮框显示插件名字"],
                L["取消勾选后，悬浮框仅显示插件图标"],
            }
            O.CreateCheckButton(name, L["悬浮框显示插件名字"], mainIconOptions, 5, -80, ontext, true, {
                function()
                    if ZL.MainIcon then
                        ZL.MainIcon:UpdateNameVisibility()
                    end
                end,
            })
        end

        h = h + 30
        -- 团本CD显示为BOSS击杀数量
        do
            local name = "showRaidCDKillNum"
            ZL.options[name .. "reset"] = ZL.IsRetail and 1 or 0
            ZongLan.options[name] = ZongLan.options[name] or ZL.options[name .. "reset"]
            local ontext = {
                L["团本CD显示为BOSS击杀数量"],
                L["没全通的副本，现在会显示击杀的BOSS数量，而不是显示一个绿色钩子。"],
            }
            O.CreateCheckButton(name, L["团本CD显示为BOSS击杀数量"], base, 15, -h, ontext, true, { ZL.RefreshFBCDFrame })
        end

        -- 显示牌子总上限
        if ZL.IsMOP then
            h = h + 30
            local name = "showCurrencyTop"
            local ontext = {
                L["显示牌子总上限"],
                L["像勇气点数、征服点数有总上限的牌子，在角色总览里会显示其总上限。"],
            }
            O.CreateCheckButton(name, L["显示牌子总上限"] .. L["（需重载）"], base, 15, -h, ontext, true, { ZL.RefreshFBCDFrame })
        end

        h = h + 30
        -- 显示专精图标
        do
            local name = "roleOverviewShowTalent"
            ZongLan.options[name] = ZongLan.options[name] or 1
            local ontext = {
                L["显示角色专精图标"],
                L["在角色名字前面增加显示专精图标。"],
            }
            O.CreateCheckButton(name, L["显示角色专精图标"], base, 15, -h, ontext, true, { ZL.RefreshFBCDFrame })
        end

        h = h + 30
        -- 显示阵营
        do
            local name = "roleOverviewShowFaction"
            ZongLan.options[name] = ZongLan.options[name] or 0
            local ontext = {
                L["显示角色阵营"],
                L["角色装等和等级会根据阵营染色为浅蓝色（联盟）或浅红色（部落），用来区分该角色是哪个阵营。"],
            }
            O.CreateCheckButton(name, L["显示角色阵营"], base, 15, -h, ontext, true, { ZL.RefreshFBCDFrame })
        end

        h = h + 30
        -- 使用黑白着色
        do
            local name = "roleOverviewblackWhite"
            ZongLan.options[name] = ZongLan.options[name] or 0
            local ontext = {
                L["使用黑白着色"],
                L["勾选后每行使用黑白着色。否则使用下横线作分割。该选项仅对横向布局有效。"],
            }
            O.CreateCheckButton(name, L["使用黑白着色"], base, 15, -h, ontext, true, { ZL.RefreshFBCDFrame })
        end

        h = h + 30
        -- 显示小地图图标
        do
            local name = "miniMap"
            ZongLan.options[name] = ZongLan.options[name] or 1
            local ontext = {
                L["显示小地图图标"],
                L["显示小地图图标。"],
            }
            local function UpdateMinimapIcon()
                ZongLan.minimap = ZongLan.minimap or {}
                ZongLan.minimap.hide = ZongLan.options[name] ~= 1
                if ZL.MinimapIcon then
                    if ZongLan.minimap.hide then
                        ZL.MinimapIcon:Hide(AddonName)
                    else
                        ZL.MinimapIcon:Show(AddonName)
                    end
                end
            end
            O.CreateCheckButton(name, L["显示小地图图标"], base, 15, -h, ontext, true, { UpdateMinimapIcon })
        end
    end

    -- 显示内容
    do
        local h = 0

        -- 创建多选按钮
        local lastFrame
        local titles = {}
        local frameWidth = roleOverview.scroll:GetWidth() - 20
        local frameHeight = 25
        local function CreateFBCDbutton(n1, n2, collapse, tblName, dbName)
            local right
            local first
            local buttonWidth = 100
            local buttonHeight = 25
            local row = 1
            tblName = tblName or "FBCDall_table"
            dbName = dbName or "FBCDchoice"
            for i = n1, n2 do
                local name = dbName == "FBCDchoice" and ZL[tblName][i].name or ZL[tblName][i].id
                local name2 = ZL[tblName][i].name2
                local color = ZL[tblName][i].color
                local fbId = ZL[tblName][i].fbId
                local type = ZL[tblName][i].type
                local diff = ZL.GetDiffShortName(ZL[tblName][i].diff) or ""
                local bt = CreateFrame("CheckButton", nil, lastFrame.child2, "ChatConfigCheckButtonTemplate")
                bt:SetSize(buttonHeight, buttonHeight)
                bt:SetHitRectInsets(0, -buttonWidth + 45, 0, 0)
                if not right then
                    bt:SetPoint("TOPLEFT", 0, -5)
                    first = bt
                elseif roleOverview.scroll:GetRight() - right.Text:GetRight() > buttonWidth then
                    bt:SetPoint("TOPLEFT", right, "TOPLEFT", buttonWidth, 0)
                else
                    bt:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, 0)
                    first = bt
                    row = row + 1
                end
                right = bt
                bt.Text:SetFont(ZL.Font, 15, "OUTLINE")
                bt.Text:SetText("|cff" .. color .. diff .. (name2 or name):gsub("sod", "") .. RR)
                bt.Text:SetWidth(buttonWidth - buttonHeight)
                bt.Text:SetWordWrap(false)
                if not ZongLan[dbName][name] or ZongLan[dbName][name] == 0 then
                    ZongLan[dbName][name] = nil
                    bt:SetChecked(false)
                else
                    ZongLan[dbName][name] = 1
                    bt:SetChecked(true)
                end
                bt:SetScript("OnClick", function(self)
                    if self:GetChecked() then
                        ZongLan[dbName][name] = 1
                    else
                        ZongLan[dbName][name] = nil
                    end
                    ZL.RefreshFBCDFrame()
                    ZL.PlaySound(1)
                end)
                bt:SetScript("OnEnter", function(self)
                    local text
                    if dbName == "FBCDchoice" then
                        local maxplayers = ZL[tblName][i].num and (ZL[tblName][i].num .. L["人"]) or ""
                        text = "|cff" .. color .. maxplayers .. diff .. (name2 or GetRealZoneText(fbId)) .. RR
                        if type ~= "fb" then
                            text = self.Text:GetText()
                        end
                    else
                        text = self.Text:GetText()
                    end
                    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                    GameTooltip:ClearLines()
                    GameTooltip:SetText(text)
                end)
                bt:SetScript("OnLeave", GameTooltip_Hide)
            end
            lastFrame.height = buttonHeight * row + 5
            lastFrame.child:SetHeight(lastFrame.height)
            if collapse then
                lastFrame:GetScript("OnMouseDown")(lastFrame)
            end
        end
        local function CreateMONEYbutton(n1, n2, hide)
            local right
            local first
            local buttonWidth = 65
            local buttonHeight = 25
            local row = 1
            for i = n1, n2 do
                local name = ZL.MONEYall_table[i].name
                local tex = ZL.MONEYall_table[i].tex
                local color = ZL.MONEYall_table[i].color
                local id = ZL.MONEYall_table[i].id
                local itemType = ZL.MONEYall_table[i].type
                local bt = CreateFrame("CheckButton", nil, lastFrame.child2, "ChatConfigCheckButtonTemplate")
                bt:SetSize(buttonHeight, buttonHeight)
                bt:SetHitRectInsets(0, -buttonWidth + 40, 0, 0)
                if not right then
                    bt:SetPoint("TOPLEFT", 0, -5)
                    first = bt
                elseif roleOverview.scroll:GetRight() - right.Text:GetRight() > buttonWidth then
                    bt:SetPoint("TOPLEFT", right, "TOPLEFT", buttonWidth, 0)
                else
                    bt:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, 0)
                    first = bt
                    row = row + 1
                end
                right = bt
                bt.Text:SetFont(ZL.Font, 15, "OUTLINE")
                bt.Text:SetText(AddTexture(tex))
                if not ZongLan.MONEYchoice[id] or ZongLan.MONEYchoice[id] == 0 then
                    ZongLan.MONEYchoice[id] = nil
                    bt:SetChecked(false)
                else
                    ZongLan.MONEYchoice[id] = 1
                    bt:SetChecked(true)
                end
                bt:SetScript("OnClick", function(self)
                    if self:GetChecked() then
                        ZongLan.MONEYchoice[id] = 1
                    else
                        ZongLan.MONEYchoice[id] = nil
                    end
                    ZL.RefreshFBCDFrame()
                    ZL.PlaySound(1)
                end)
                bt:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                    GameTooltip:ClearLines()
                    GameTooltip:SetText("|cff" .. color
                        .. (itemType and (itemType:find('item') or itemType:find('equip')) and L['物品：'] or '')
                        .. name .. RR)
                end)
                bt:SetScript("OnLeave", GameTooltip_Hide)
            end
            lastFrame.height = buttonHeight * row + 5
            lastFrame.child:SetHeight(lastFrame.height)
            if hide then
                lastFrame:GetScript("OnMouseDown")(lastFrame)
            end
        end
        local function CreateTitle(name, color)
            local frame = CreateFrame("Frame", nil, roleOverview, "BackdropTemplate")
            frame:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
            })
            frame:SetBackdropColor(0, 0, 0, 0)
            if lastFrame then
                frame:SetPoint("TOPLEFT", lastFrame.child, "BOTTOMLEFT", 0, 0)
            else
                frame:SetPoint("TOPLEFT", 15, -h)
            end
            frame:SetSize(frameWidth, frameHeight)
            frame.name = name
            tinsert(titles, frame)
            frame.tex = frame:CreateTexture()
            frame.tex:SetPoint("BOTTOMLEFT", 0, 0)
            frame.tex:SetSize(18, 18)
            frame.tex:SetTexture(130821)
            frame.text = frame:CreateFontString()
            frame.text:SetFont(ZL.Font, 15, "OUTLINE")
            frame.text:SetPoint("LEFT", frame.tex, "RIGHT", 2, 0)
            frame.text:SetText(name)
            frame.open = true
            if type(color) == "table" then
                frame.text:SetTextColor(unpack(color))
            else
                frame.text:SetTextColor(RGB(color))
            end
            local l = frame:CreateLine()
            l:SetColorTexture(.5, .5, .5)
            l:SetStartPoint("BOTTOMLEFT", 0, 0)
            l:SetEndPoint("BOTTOMLEFT", frameWidth, 0)
            l:SetThickness(1.5)
            local child = CreateFrame("Frame", nil, frame)
            child:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
            child:SetSize(frameWidth, 20)
            frame.child = child
            local child2 = CreateFrame("Frame", nil, child)
            child2:SetAllPoints()
            frame.child2 = child2
            frame:SetScript("OnMouseDown", function(self, button)
                if self.open then
                    self.child2:Hide()
                    self.child:SetHeight(1)
                    self.tex:SetTexture(130838)
                    self.open = nil
                    ZongLan.options['roleOverviewTitleCollapse' .. name] = true
                else
                    self.child2:Show()
                    self.child:SetHeight(self.height)
                    self.tex:SetTexture(130821)
                    self.open = true
                    ZongLan.options['roleOverviewTitleCollapse' .. name] = nil
                end
                if button then
                    ZL.PlaySound(1)
                end
            end)
            frame:SetScript("OnEnter", function(self)
                self:SetBackdropColor(1, 1, 0, .1)
            end)
            frame:SetScript("OnLeave", function(self)
                self:SetBackdropColor(0, 0, 0, 0)
            end)
            return frame
        end
        if ZL.IsVanilla_Sod then
            local z = { 10, 3 } -- 3是专业
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsVanilla_60 then
            local z = { 7, ZL.skillCount, #ZL.factionTbl } -- 3是专业
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsTBC then
            local z = { ZL.FBCount, ZL.dayQuestCount, #ZL.factionTbl }
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsWLK_80 then
            local z = { 18, 11, 5, 6, 10, #ZL.factionTbl } -- 6是日常，10是专业
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(EXPANSION_NAME2, "00BFFF")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(EXPANSION_NAME1, "FF69B4")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(LFG_LIST_LEGACY, "40c040")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsTitan then
            local z = { ZL.FBCount, ZL.dayQuestCount, ZL.skillCount, #ZL.factionTbl }
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsCTM then
            local z = { 7, 18, 11, 5, 3, #ZL.factionTbl } -- 3是日常
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(EXPANSION_NAME3, "FF4500")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(EXPANSION_NAME2, "00BFFF")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(EXPANSION_NAME1, "FF69B4")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(LFG_LIST_LEGACY, "40c040")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsMOP then
            local z = { ZL.FBCount, 7, 18, 11, 5, ZL.dayQuestCount, ZL.skillCount, #ZL.factionTbl }
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(EXPANSION_NAME4, "00FF00")
            CreateFBCDbutton(1, x[startNum])
            lastFrame = CreateTitle(EXPANSION_NAME3, "FF4500")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(EXPANSION_NAME2, "00BFFF")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(EXPANSION_NAME1, "FF69B4")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(LFG_LIST_LEGACY, "40c040")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1], true)
            startNum = startNum + 1
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
            startNum = startNum + 1
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(x[startNum] + 1, x[startNum + 1])
        elseif ZL.IsRetail then
            local z = { ZL.FBCount, }
            local x = {}
            for i, v in ipairs(z) do
                x[i] = (x[i - 1] or 0) + v
            end
            local startNum = 1
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, x[startNum])
        elseif ZL.IsForever then
            local questEnd = ZL.FBCount + ZL.dayQuestCount
            local professionEnd = questEnd + ZL.skillCount
            lastFrame = CreateTitle(L["团本"], "00BFFF")
            CreateFBCDbutton(1, ZL.FBCount)
            lastFrame = CreateTitle(QUESTS_LABEL, "FF8C00")
            CreateFBCDbutton(ZL.FBCount + 1, questEnd)
            lastFrame = CreateTitle(L["专业CD"], "ADFF2F")
            CreateFBCDbutton(questEnd + 1, professionEnd)
            lastFrame = CreateTitle(L["声望"], "FFFF00")
            CreateFBCDbutton(professionEnd + 1, #ZL.FBCDall_table)
        end
        if not ZL.IsRetail then
            lastFrame = CreateTitle(L["专业技能点"], ZL.SKILLall_table[1].color)
            CreateFBCDbutton(1, #ZL.SKILLall_table, nil, "SKILLall_table", "SKILLchoice")
        end
        lastFrame = CreateTitle(L["货币"], "FFFFFF")
        CreateMONEYbutton(1, #ZL.MONEYall_table)

        local parent = CreateFrame("Frame", nil, roleOverview)
        parent:SetPoint("TOPLEFT", lastFrame.child, "BOTTOMLEFT", 0, -10)
        parent:SetSize(frameWidth, 90)
        h = -30

        local roleOverviewPopups = {}
        local function ToggleRoleOverviewPopup(frame)
            local shown = not frame:IsShown()
            if shown then
                for _, popup in ipairs(roleOverviewPopups) do
                    if popup ~= frame then
                        popup:Hide()
                    end
                end
            end
            frame:SetShown(shown)
        end

        h = h + 30
        -- 显示其他装备部位
        do
            local name = "roleOverviewShowOtherEquip"
            ZongLan.options[name] = ZongLan.options[name] or 0
            local choiceName = "roleOverviewOtherEquipSlots"
            if type(ZongLan.options[choiceName]) ~= "table" then
                ZongLan.options[choiceName] = {}
            end
            local ontext = {
                L["显示其他装备部位"],
                L["在饰品后面增加显示其他装备部位。"],
            }
            local f = O.CreateCheckButton(name, L["显示其他装备部位"], parent, 0, -h, ontext, true, { ZL.RefreshFBCDFrame })

            local chooseBT = ZL.CreateButton(f)
            chooseBT:SetSize(120, 22)
            chooseBT:SetPoint("LEFT", f.Text, "RIGHT", 0, 0)
            SetParent(chooseBT, name)

            local function UpdateChooseButtonText()
                local count = 0
                for _, equipInfo in ipairs(ZL.RoleOverviewOtherEquipSlots) do
                    if ZongLan.options[choiceName][equipInfo.id] == 1 then
                        count = count + 1
                    end
                end
                local color = count == 0 and "808080" or "00ff00"
                chooseBT:SetText(format("%s(|cff%s%d|r)", L["选择部位"], color, count))
            end
            UpdateChooseButtonText()

            local chooseFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            chooseFrame:SetPoint("TOPLEFT", chooseBT, "BOTTOMLEFT", 0, -5)
            chooseFrame:SetSize(230, 195)
            chooseFrame:SetFrameStrata("HIGH")
            chooseFrame:SetClampedToScreen(true)
            chooseFrame:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
                edgeSize = 16,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            chooseFrame:SetBackdropColor(0, 0, 0, .95)
            chooseFrame:SetBackdropBorderColor(.5, .5, .5)
            chooseFrame:EnableMouse(true)
            chooseFrame:Hide()
            tinsert(roleOverviewPopups, chooseFrame)

            ZL.CreateCloseButton(chooseFrame)

            local title = chooseFrame:CreateFontString()
            title:SetFont(ZL.Font, 15, "OUTLINE")
            title:SetPoint("TOP", 0, -7)
            title:SetText(L["显示其他装备部位"])
            title:SetTextColor(1, 1, 1)

            for i, equipInfo in ipairs(ZL.RoleOverviewOtherEquipSlots) do
                local bt = CreateFrame("CheckButton", nil, chooseFrame, "ChatConfigCheckButtonTemplate")
                local column = floor((i - 1) / 6)
                local row = (i - 1) % 6
                bt:SetPoint("TOPLEFT", 10 + column * 110, -30 - row * 25)
                bt:SetSize(25, 25)
                bt.Text:SetFont(ZL.Font, 15, "OUTLINE")
                bt.Text:SetText(equipInfo.name)
                bt.Text:SetTextColor(1, .82, 0)
                bt:SetHitRectInsets(0, -75, 0, 0)
                bt:SetChecked(ZongLan.options[choiceName][equipInfo.id] == 1)
                bt:SetScript("OnClick", function(self)
                    if self:GetChecked() then
                        ZongLan.options[choiceName][equipInfo.id] = 1
                    else
                        ZongLan.options[choiceName][equipInfo.id] = nil
                    end
                    UpdateChooseButtonText()
                    ZL.RefreshFBCDFrame()
                    ZL.PlaySound(1)
                end)
            end

            chooseBT:SetScript("OnClick", function()
                ZL.PlaySound(1)
                ToggleRoleOverviewPopup(chooseFrame)
            end)
            chooseBT:HookScript("OnHide", function()
                chooseFrame:Hide()
            end)
        end

        h = h + 30
        -- 显示自定义物品
        do
            local name = "roleOverviewShowCustomItem"
            ZongLan.options[name] = ZongLan.options[name] or 1
            local itemListName = "roleOverviewCustomItems"
            local presetPotionIDs = ns.presetPotionIDs or {}
            local presetFlaskIDs = ns.presetFlaskIDs or {}
            if type(ZongLan.options[itemListName]) ~= "table" then
                ZongLan.options[itemListName] = {}
                local oldItemID = tonumber(ZongLan.options.roleOverviewCustomItemID)
                local oldItemLink = ZongLan.options.roleOverviewCustomItemLink
                if oldItemID and oldItemLink then
                    tinsert(ZongLan.options[itemListName], {
                        id = oldItemID,
                        link = oldItemLink,
                    })
                end
            end
            local defaultItemsName = "roleOverviewDefaultCustomItemsAdded"
            if not ZongLan.options[defaultItemsName] then
                local existing = {}
                for _, info in ipairs(ZongLan.options[itemListName]) do
                    if info.id then
                        existing[info.id] = true
                    end
                end
                local function AddDefaultItem(itemID)
                    if existing[itemID] then return end
                    existing[itemID] = true
                    local info = {
                        id = itemID,
                        link = select(2, GetItemInfo(itemID)),
                    }
                    tinsert(ZongLan.options[itemListName], info)
                    Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
                        info.link = select(2, GetItemInfo(itemID))
                    end)
                end
                for _, itemID in ipairs(presetPotionIDs) do
                    AddDefaultItem(itemID)
                end
                for _, itemID in ipairs(presetFlaskIDs) do
                    AddDefaultItem(itemID)
                end
                ZongLan.options[defaultItemsName] = true
            end
            local ontext = {
                L["显示自定义物品"],
                L["在角色总览中显示自定义物品。"],
            }
            local function RefreshCustomItems()
                if ZL.MONEYupdate then
                    ZL.MONEYupdate()
                end
                ZL.RefreshFBCDFrame()
            end
            local f = O.CreateCheckButton(name, L["显示自定义物品"], parent, 0, -h, ontext, true, { RefreshCustomItems })

            local itemBT = ZL.CreateButton(f)
            itemBT:SetSize(120, 22)
            itemBT:SetPoint("LEFT", f.Text, "RIGHT", 10, 0)
            SetParent(itemBT, name)

            local itemFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            itemFrame:SetPoint("TOPLEFT", itemBT, "BOTTOMLEFT", 0, -5)
            itemFrame:SetSize(280, 300)
            itemFrame:SetFrameStrata("HIGH")
            itemFrame:SetClampedToScreen(true)
            itemFrame:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
                edgeSize = 16,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            itemFrame:SetBackdropColor(0, 0, 0, .95)
            itemFrame:SetBackdropBorderColor(.5, .5, .5)
            itemFrame:EnableMouse(true)
            itemFrame:Hide()
            tinsert(roleOverviewPopups, itemFrame)

            ZL.CreateCloseButton(itemFrame)

            local title = itemFrame:CreateFontString()
            title:SetFont(ZL.Font, 15, "OUTLINE")
            title:SetPoint("TOP", 0, -9)
            title:SetText(L["自定义物品"])
            title:SetTextColor(1, 1, 1)

            local idText = itemFrame:CreateFontString()
            idText:SetFont(ZL.Font, 15, "OUTLINE")
            idText:SetPoint("TOPLEFT", 15, -40)
            idText:SetText(L["物品ID："])
            idText:SetTextColor(1, 1, 1)

            local edit = CreateFrame("EditBox", nil, itemFrame, ZL.editTemplate)
            edit:SetSize(100, 20)
            edit:SetPoint("LEFT", idText, "RIGHT", 10, 0)
            edit:SetText("")
            edit:SetAutoFocus(false)
            edit:SetNumeric(true)
            ZL.SetEditBaseClass(edit)

            local addBT = ZL.CreateButton(itemFrame)
            addBT:SetSize(60, 22)
            addBT:SetPoint("LEFT", edit, "RIGHT", 10, 0)
            addBT:SetText(L["添加"])

            local listFrame, listChild = ZL.CreateScrollFrame(itemFrame, itemFrame:GetWidth() - 20, itemFrame:GetHeight() - 110)
            listFrame:SetBackdrop({
                bgFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                edgeSize = 1,
            })
            listFrame:SetPoint("TOPLEFT", 10, -70)
            listFrame:SetBackdropColor(0, 0, 0, .35)
            listFrame:SetBackdropBorderColor(.5, .5, .5)

            local presetPotionBT = ZL.CreateButton(itemFrame)
            presetPotionBT:SetSize(120, 22)
            presetPotionBT:SetPoint("TOPLEFT", listFrame, "BOTTOMLEFT", 0, -8)
            presetPotionBT:SetText(L["添加爆发药水"])

            local presetFlaskBT = ZL.CreateButton(itemFrame)
            presetFlaskBT:SetSize(120, 22)
            presetFlaskBT:SetPoint("TOPRIGHT", listFrame, "BOTTOMRIGHT", 0, -8)
            presetFlaskBT:SetText(L["添加合剂"])

            local function ShowPresetTooltip(self, presetIDs)
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                GameTooltip:ClearLines()
                GameTooltip:AddLine(self:GetText(), 1, 1, 1, true)
                GameTooltip:AddLine(' ', 1, 1, 1, true)
                for _, itemID in ipairs(presetIDs) do
                    local itemLink = select(2, GetItemInfo(itemID))
                    local tex = select(5, GetItemInfoInstant(itemID))
                    GameTooltip:AddLine(AddTexture(tex) .. (itemLink or format("%s%d", L["物品ID："], itemID)), 1, .82, 0, true)
                end
                GameTooltip:Show()
            end
            presetPotionBT:SetScript("OnEnter", function(self)
                ShowPresetTooltip(self, presetPotionIDs)
            end)
            presetFlaskBT:SetScript("OnEnter", function(self)
                ShowPresetTooltip(self, presetFlaskIDs)
            end)
            presetPotionBT:SetScript("OnLeave", GameTooltip_Hide)
            presetFlaskBT:SetScript("OnLeave", GameTooltip_Hide)

            local loadID = 0
            local function SetAddButtonsEnabled(enabled)
                if enabled then
                    addBT:Enable()
                    presetPotionBT:Enable()
                    presetFlaskBT:Enable()
                else
                    addBT:Disable()
                    presetPotionBT:Disable()
                    presetFlaskBT:Disable()
                end
            end
            local rows = {}
            local emptyText = listChild:CreateFontString()
            emptyText:SetFont(ZL.Font, 15, "OUTLINE")
            emptyText:SetPoint("TOPLEFT", 5, -5)
            emptyText:SetText(L["尚未添加物品。"])
            emptyText:SetTextColor(.5, .5, .5)

            local function UpdateItemList()
                local items = ZongLan.options[itemListName]
                table.sort(items, function(a, b)
                    return (a.id or 0) < (b.id or 0)
                end)
                for _, row in ipairs(rows) do
                    row.linkBT:Hide()
                    row.deleteBT:Hide()
                end

                for i, info in ipairs(items) do
                    local row = rows[i]
                    if not row then
                        row = {}
                        rows[i] = row

                        row.linkBT = CreateFrame("Button", nil, listChild)
                        row.linkBT:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                        local linkText = row.linkBT:CreateFontString()
                        linkText:SetFont(ZL.Font, 15, "OUTLINE")
                        linkText:SetPoint("LEFT")
                        linkText:SetPoint("RIGHT")
                        linkText:SetJustifyH("LEFT")
                        linkText:SetWordWrap(false)
                        row.linkBT:SetFontString(linkText)
                        row.linkBT:SetScript("OnEnter", function(self)
                            if not self.link then return end
                            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                            GameTooltip:SetHyperlink(self.link)
                            GameTooltip:Show()
                        end)
                        row.linkBT:SetScript("OnLeave", GameTooltip_Hide)

                        row.deleteBT = ZL.CreateButton(listChild)
                        row.deleteBT:SetSize(50, 20)
                        row.deleteBT:SetText(L["删除"])
                        row.deleteBT:SetScript("OnClick", function(self)
                            ZL.PlaySound(1)
                            tremove(ZongLan.options[itemListName], self.index)
                            UpdateItemList()
                            RefreshCustomItems()
                        end)
                    end

                    row.linkBT:ClearAllPoints()
                    row.linkBT:SetPoint("TOPLEFT", 5, -(i - 1) * 24)
                    row.linkBT:SetSize(listChild:GetWidth() - 60, 22)
                    local texture = select(5, GetItemInfoInstant(info.id))
                    row.linkBT:SetText(AddTexture(texture) .. (info.link or info.id))
                    row.linkBT.link = info.link
                    row.linkBT:Show()

                    row.deleteBT:ClearAllPoints()
                    row.deleteBT:SetPoint("LEFT", row.linkBT, "RIGHT", 5, 0)
                    row.deleteBT.index = i
                    row.deleteBT:Show()
                end

                local count = #items
                local color = count == 0 and "808080" or "00ff00"
                itemBT:SetText(format("%s(|cff%s%d|r)", L["设置物品"], color, count))
                emptyText:SetShown(count == 0)
                listChild:SetHeight(max(listFrame.scroll:GetHeight(), count * 24))
            end
            UpdateItemList()

            local function AddPresetItems(presetIDs)
                local existing = {}
                for _, info in ipairs(ZongLan.options[itemListName]) do
                    existing[info.id] = true
                end

                local itemIDs = {}
                for _, itemID in ipairs(presetIDs) do
                    if not existing[itemID] and GetItemInfoInstant(itemID) then
                        existing[itemID] = true
                        tinsert(itemIDs, itemID)
                    end
                end
                if #itemIDs == 0 then
                    return
                end

                loadID = loadID + 1
                local expectedLoadID = loadID
                local pending = #itemIDs
                local added = 0
                SetAddButtonsEnabled(false)

                for _, itemID in ipairs(itemIDs) do
                    Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
                        if expectedLoadID ~= loadID then return end
                        local _, link = GetItemInfo(itemID)
                        if link then
                            tinsert(ZongLan.options[itemListName], {
                                id = itemID,
                                link = link,
                            })
                            added = added + 1
                        end
                        pending = pending - 1
                        if pending == 0 then
                            SetAddButtonsEnabled(true)
                            UpdateItemList()
                            RefreshCustomItems()
                        end
                    end)
                end
            end

            local function AddItem()
                local itemID = tonumber(edit:GetText())
                if not itemID or itemID <= 0 or itemID ~= floor(itemID) or not GetItemInfoInstant(itemID) then
                    return
                end

                for _, info in ipairs(ZongLan.options[itemListName]) do
                    if info.id == itemID then
                        return
                    end
                end

                loadID = loadID + 1
                local expectedLoadID = loadID
                SetAddButtonsEnabled(false)
                Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
                    if expectedLoadID ~= loadID then return end
                    SetAddButtonsEnabled(true)
                    local _, link = GetItemInfo(itemID)
                    if not link then
                        return
                    end
                    tinsert(ZongLan.options[itemListName], {
                        id = itemID,
                        link = link,
                    })
                    edit:SetText("")
                    edit:ClearFocus()
                    UpdateItemList()
                    RefreshCustomItems()
                end)
            end

            addBT:SetScript("OnClick", function()
                ZL.PlaySound(1)
                AddItem()
            end)
            presetPotionBT:SetScript("OnClick", function()
                ZL.PlaySound(1)
                AddPresetItems(presetPotionIDs)
            end)
            presetFlaskBT:SetScript("OnClick", function()
                ZL.PlaySound(1)
                AddPresetItems(presetFlaskIDs)
            end)
            edit:SetScript("OnEnterPressed", AddItem)
            edit:SetScript("OnEscapePressed", function(self)
                self:ClearFocus()
                itemFrame:Hide()
            end)
            itemBT:SetScript("OnClick", function()
                ZL.PlaySound(1)
                ToggleRoleOverviewPopup(itemFrame)
                if itemFrame:IsShown() then
                    edit:SetText("")
                    UpdateItemList()
                    edit:SetFocus()
                end
            end)
            itemFrame:SetScript("OnHide", function()
                loadID = loadID + 1
                SetAddButtonsEnabled(true)
            end)
            itemBT:HookScript("OnHide", function()
                itemFrame:Hide()
            end)
        end

        h = h + 30
        -- 备注
        do
            local name = "roleOverviewShowNote"
            ZongLan.options[name] = ZongLan.options[name] or 0
            local ontext = {
                L["显示角色备注"],
                L["在角色名字后面，增加显示一段自定义文本。"],
                " ",
                L["使用方法：/zl，把角色总览面板固定，然后鼠标点击角色对应的备注栏即可修改备注。"]
            }
            local f = O.CreateCheckButton(name, L["显示角色备注"], parent, 0, -h, ontext, true, { ZL.RefreshFBCDFrame })

            local t = f:CreateFontString()
            t:SetFont(ZL.Font, 15, "OUTLINE")
            t:SetPoint("LEFT", f.Text, "RIGHT", 10, 0)
            t:SetTextColor(1, 1, 1)
            t:SetText(L["文本宽度："])
            SetParent(t, "roleOverviewShowNote")

            local miniWidth = 60
            local name2 = "roleOverviewShowNote_width"
            ZongLan.options[name2] = ZongLan.options[name2] or 100
            local edit = CreateFrame("EditBox", nil, f, ZL.editTemplate)
            edit:SetSize(100, 20)
            edit:SetPoint("LEFT", t, "RIGHT", 5, 0)
            edit:SetText(ZongLan.options[name2])
            edit:SetAutoFocus(false)
            edit:SetNumeric(true)
            ZL.SetEditBaseClass(edit)
            SetParent(edit, "roleOverviewShowNote")
            edit:SetScript("OnTextChanged", function(self)
                ZongLan.options[name2] = max(miniWidth, tonumber(self:GetText()) or 0)
            end)

            local t = f:CreateFontString()
            t:SetFont(ZL.Font, 15, "OUTLINE")
            t:SetPoint("LEFT", edit, "RIGHT", 20, 0)
            t:SetTextColor(1, 1, 1)
            t:SetText(L["文本使用职业颜色："])
            SetParent(t, "roleOverviewShowNote")

            local name3 = "roleOverviewShowNote_useClassColor"
            ZongLan.options[name3] = ZongLan.options[name3] or 1
            local buttons = {}
            local numOptions = {
                { name = L["是"], key = 1, },
                { name = L["否"], key = 0, },
            }
            for i = 1, #numOptions do
                local bt = CreateFrame("CheckButton", nil, f, "UIRadioButtonTemplate")
                bt:SetPoint("LEFT", t, "RIGHT", (i - 1) * 40 + 2, -1)
                bt:SetSize(15, 15)
                SetParent(bt, "roleOverviewShowNote")
                tinsert(buttons, bt)
                bt.Text = bt:CreateFontString()
                bt.Text:SetFont(ZL.Font, 15, "OUTLINE")
                bt.Text:SetPoint("LEFT", bt, "RIGHT", 0, 0)
                bt.Text:SetText(numOptions[i].name)
                bt.Text:SetTextColor(1, .82, 0)
                bt:SetHitRectInsets(0, -bt.Text:GetWidth(), -5, -5)
                if numOptions[i].key == ZongLan.options[name3] then
                    bt:SetChecked(true)
                    bt.Text:SetTextColor(0, 1, 0)
                end
                bt:SetScript("OnClick", function(self)
                    ZL.PlaySound(1)
                    for _, radioButton in ipairs(buttons) do
                        if radioButton ~= self then
                            radioButton:SetChecked(false)
                            radioButton.Text:SetTextColor(1, .82, 0)
                        end
                    end
                    self:SetChecked(true)
                    self.Text:SetTextColor(0, 1, 0)
                    ZongLan.options.roleOverviewShowNote_useClassColor = numOptions[i].key
                end)
            end
        end

        for i, title in ipairs(titles) do
            if ZongLan.options['roleOverviewTitleCollapse' .. title.name] and title.open then
                title:GetScript("OnMouseDown")(title)
            end
        end
    end

    -- 「角色管理」设置内容已移除：角色数据统一在主界面「设置 → 角色配置」里管理
end)

-- debug
-- ZL.Init2(function(self, event, ...)
--     BG.OpenZongLanOption()
-- end)
