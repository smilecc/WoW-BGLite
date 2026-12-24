-- WAImporter：白云飞WA字符串导入器
-- 已由独立插件移植为 BGLite 内置模块（BGLite 主窗口「WA导入」标签页）：
--   * 主面板铺在 BG.WAImporterMainFrame 上，由 BGLite 标签切换，不再独立浮窗
--   * 小地图按钮移除，/wai 斜杠命令保留
--   * SavedVariables 沿用全局 WAImporterDB（TOC 已声明），老数据无缝沿用
local WAImporter = CreateFrame("Frame", "BGLiteWAImporterFrame", UIParent)
WAImporter:RegisterEvent("ADDON_LOADED")
WAImporter:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "BGLite" or addonName == "BGLiteWAImporter" then
        -- BG.MainFrame / 标签页在 PLAYER_LOGIN（BG.Init）才创建，这里延迟到登录后再建
        BG.Init(function()
            self:Initialize()
        end)
    elseif self.mainFrame then
        -- WeakAuras / ForeverAuras 可能比本插件晚加载：别的插件加载完毕就重算「导入目标」标识
        self:UpdateTargetIndicator()
    end
end)

WAImporterDB = WAImporterDB or {}
-- 老存档 / 损坏存档兜底，避免 auras 不是表时整个列表炸掉
if type(WAImporterDB.auras) ~= "table" then
    WAImporterDB.auras = {}
end
WAImporterDB.minimapPos = WAImporterDB.minimapPos or 225
-- 勾上后只导到 ForeverAuras，即便同时装了 WeakAuras（默认关，走自动检测）
WAImporterDB.forceForever = WAImporterDB.forceForever or false


-- ============================================================
--  白云飞爆本风格的扁平 UI 组件（配色 / 字体 / 按钮 / 面板底纹）
--  以下工具直接移植自 BaiYunFeiBoom，保证两款插件观感一致。
-- ============================================================

local function C(text, hex)
    return "|cff" .. hex .. text .. "|r"
end

local WHITE = "Interface\\Buttons\\WHITE8x8"

-- ============================================================
--  全局视觉缩放（UI_K）
--  背景：旧版窗口 750×550、正文 12~13 号字。在 UI 缩放 0.9 的客户端上，
--  12 号字实际只有 ~10.8 个物理像素，中文笔画糊在一起（截图实测就是糊在这）。
--
--  关键：**不能**对窗口 SetScale(1.2) 了事 —— 那只是把已经栅格化好的字形位图
--  整体拉伸 1.2 倍（非整数），边缘插值发虚，反而更糊。
--  正确做法是把「布局尺寸 / 间距」和「字体点数」一起放大，让字形按更大的
--  **整数点数重新栅格化**，放大之后依旧锐利。
-- ============================================================
local UI_K = 1.2

-- 字体额外加点：**只作用于文字，不改变布局**。
-- 用户反馈「字再大 2 点」——如果直接调大 UI_K(1.2→1.3)，窗口/行高/按钮会一起变大，
-- 那不是「字大」而是「整体大」。所以拆成两个独立旋钮：
--   UI_K       控制布局尺寸（窗口、行、按钮、间距）
--   FONT_EXTRA 控制字体点数（在所有文字上再统一 +N 点）
-- 改字号只需动 FONT_EXTRA；改整体大小只需动 UI_K。
local FONT_EXTRA = 2

local function S(v)   -- 尺寸 / 间距：按系数放大（保留小数，布局更精确）
    return v * UI_K
end
local function SZ(v)  -- 字体点数：放大后取整（非整数点数会被客户端四舍五入，反而更糊），再统一加点
    return math.floor(v * UI_K + 0.5) + FONT_EXTRA
end

-- 兼容不同客户端的字体；取不到就回落到中文字体
local function BaseFont()
    local o = GameFontNormal or GameFontNormalSmall or SystemFont
    if o and type(o.GetFont) == "function" then
        local f, s, fl = o:GetFont()
        if f then
            return f, fl or ""
        end
    end
    return "Fonts\\ARKai_T.ttf", ""
end

local function MakeFS(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local f, fl = BaseFont()
    -- 字号在这里统一放大：所有经 MakeFS 创建的文本自动跟着 UI_K 变大，
    -- 调用处继续传「设计稿原始字号」即可，不必逐个改。
    fs:SetFont(f, SZ(size), fl)
    if r then
        fs:SetTextColor(r, g, b)
    end
    return fs
end

-- ============================================================
--  扁平 1px 描边（手绘 4 条贴图，不用 SetBackdrop 的 edgeFile）
--
--  坑（截图逐像素实测）：`SetBackdrop{edgeFile=WHITE, edgeSize=1}` 的边在 UI 缩放
--  0.9 时只有 0.9 个物理像素，客户端会把某些边**整条**舍成 0 宽度而不画。同一份代码
--  不同的框缺不同的边 —— 实测名称输入框缺**上**边、搜索框缺**右**边、对话框缺上下边
--  （表现为"蓝色 UI 框不对 / 框看起来是断的"）。
--
--  修法：边框一律手绘。4 条贴图用「两个对角点」拉伸（不用「单点锚定 + SetSize」，
--  后者在亚像素缩放下会塌成 0），厚度按有效缩放反算 px = max(1, 1/effScale)，
--  保证任何缩放下每条边至少占 1 个物理像素。与 MakeButton 的描边同一套做法。
-- ============================================================
local function FlatEdges(frame, r, g, b, a)
    if not frame or not frame.CreateTexture then
        return
    end
    -- 幂等：重复调用先隐藏上一批，避免叠出两条边
    if frame._flatEdges then
        for i = 1, #frame._flatEdges do
            frame._flatEdges[i]:Hide()
        end
    end
    local edges = {}
    frame._flatEdges = edges

    local eff = 1
    if frame.GetEffectiveScale then
        local okS, s = pcall(function() return frame:GetEffectiveScale() end)
        if okS and type(s) == "number" and s > 0 then eff = s end
    end
    local px = math.max(1, 1 / eff)

    local cr = r or 0.35
    local cg = g or 0.62
    local cb = b or 0.95
    local ca = a or 0.90

    local function edge(p1, rp1, d1x, d1y, p2, rp2, d2x, d2y)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetPoint(p1, frame, rp1, d1x, d1y)
        t:SetPoint(p2, frame, rp2, d2x, d2y)
        t:SetVertexColor(cr, cg, cb, ca)
        tinsert(edges, t)
        return t
    end
    edge("TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "TOPRIGHT", 0, -px)        -- 上
    edge("TOPLEFT", "BOTTOMLEFT", 0, px, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)  -- 下
    edge("TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "BOTTOMLEFT", px, 0)      -- 左
    edge("TOPLEFT", "TOPRIGHT", -px, 0, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)   -- 右
    return edges
end

-- 逻辑 1px 的细装饰线（行分隔线、行号竖线、按钮顶部高光）：在小数 UI 缩放下
-- 只有 0.9 个物理像素，可能被整条舍掉。按有效缩放反算，保证至少 1 个物理像素。
local function ThinPx(frame)
    local eff = 1
    local f = frame or UIParent
    if f and f.GetEffectiveScale then
        local okS, s = pcall(function() return f:GetEffectiveScale() end)
        if okS and type(s) == "number" and s > 0 then eff = s end
    end
    return math.max(1, 1 / eff)
end

-- 给任意框套上白云飞风格的扁平深色底 + 蓝边（带 pcall 兜底）
-- 注意：边框不走 backdrop 的 edgeFile（见 FlatEdges 注释），只留背景填充。
local function SetFlatBackdrop(frame, r, g, b, a)
    if not frame.SetBackdrop then
        return
    end
    pcall(function()
        frame:SetBackdrop({
            bgFile = WHITE,
            tile = true, tileSize = 8,
        })
        frame:SetBackdropColor(r or 0.06, g or 0.07, b or 0.10, a or 0.86)
    end)
    FlatEdges(frame, 0.35, 0.62, 0.95, 0.90)
end

-- 扁平输入框：去掉原版银边，改成深底蓝框
local function StyleEditBox(eb, w, h, multiline)
    eb:SetSize(w, h)
    eb:SetFontObject("ChatFontNormal")
    -- ChatFontNormal 会把字号钉死在 12 号（和 GameFontNormal 一样的坑），
    -- 不显式覆盖的话，搜索框/名称/描述/字符串框里的字永远不会跟着 SZ() 变大。
    if eb.SetFont then
        local ebf, ebfl = BaseFont()
        pcall(function() eb:SetFont(ebf, SZ(13), ebfl) end)
    end
    eb:SetTextInsets(8, 8, 5, 5)
    eb:SetJustifyH("LEFT")
    if multiline then
        -- 必须显式开多行：单行 EditBox 的高度会被客户端强制压成一行高，
        -- 之前框有 200 高但实际可输入区只有顶部一条，长字符串不会换行。
        eb:SetMultiLine(true)
        eb:SetMaxLetters(0)
        eb:SetJustifyV("TOP")
        if eb.SetAltArrowKeyMode then
            eb:SetAltArrowKeyMode(false)
        end
    end
    -- 多行框外面已经套了 ScrollFrame 的底纹，再画一层会出双边框
    if not multiline then
        pcall(function()
            eb:SetBackdrop({
                bgFile = WHITE,
                tile = true, tileSize = 8,
            })
            eb:SetBackdropColor(0.10, 0.12, 0.17, 0.95)
        end)
        -- 边框手绘：backdrop 的 edgeSize=1 在 0.9 缩放下会让某条边整条不画
        -- （实测名称框缺上边、搜索框缺右边 —— 就是"蓝色 UI 框不对"）
        FlatEdges(eb)
    end
    eb:SetTextColor(1, 1, 1)  -- 输入框文字：纯白
    if eb.SetCursorColor then
        eb:SetCursorColor(0.55, 0.70, 0.95)
    end
end

-- 配色表：[描边, 悬停描边, 按下填充, 文字]（同白云飞爆本）
local BTN_THEME = {
    normal = { "3d5f8c", "6f9ede", "2a4a72", "c8d8ee" },
    gold   = { "a07d28", "ffd75e", "6b5116", "ffe9a8" },
    orange = { "a35a25", "ff9d55", "6e3a14", "ffcf9e" },
    red    = { "8f3232", "ff6b6b", "5e1c1c", "ffc4c4" },
    teal   = { "2f7a78", "5fd8d2", "1d4f4e", "b6f2ee" },
    slate  = { "4a5262", "8b9ab5", "313846", "c3cbd9" },
    green  = { "3f7a3a", "6fd465", "24501f", "bff0b8" },
}

local function MakeButton(parent, text, w, h, onClick, themeName, fontSize, compact)
    local th = BTN_THEME[themeName] or BTN_THEME.normal
    local b = CreateFrame("Button", nil, parent)
    -- 尺寸在这里统一放大：调用处一律传设计稿原始值。若改成在调用处放大，
    -- MakeXButton 的叉号计算会与调用处重复乘一次系数。
    b:SetSize(S(w), S(h))

    -- 填充层（用顶点色改亮度实现悬停 / 按下）
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(b)
    fill:SetTexture(WHITE)
    fill:SetVertexColor(0.10, 0.12, 0.17, 0.92)

    -- 描边：4 条贴图（比 edgeFile 更好控色）。
    --
    -- 坑（实测踩到）：逻辑 1px 的边，在 UI 缩放 0.9 时只有 0.9 个「物理」像素，
    -- 某些客户端会把这条边四舍五入成 0 宽度而整条不画 —— 表现就是列表行最右的 ×
    -- 缺右边框、对话框关闭 × 缺下边框（其它三条都在，同一份代码的非正方形按钮却正常）。
    -- 修法：按有效缩放反算，保证任何缩放下这条边都至少占 1 个物理像素（视觉上仍是 1px）。
    local effScale = 1
    if b.GetEffectiveScale then
        local okS, s = pcall(function() return b:GetEffectiveScale() end)
        if okS and type(s) == "number" and s > 0 then effScale = s end
    end
    local px = math.max(1, 1 / effScale)

    -- 每条边都用「两个对角点」拉伸定位（不用「单点锚定 + SetSize」，少一层贴边隐患）。
    local edges = {}
    local function edge(p1, rp1, d1x, d1y, p2, rp2, d2x, d2y)
        local t = b:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetPoint(p1, b, rp1, d1x, d1y)
        t:SetPoint(p2, b, rp2, d2x, d2y)
        tinsert(edges, t)
        return t
    end
    edge("TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "TOPRIGHT", 0, -px)       -- 上边
    edge("TOPLEFT", "BOTTOMLEFT", 0, px, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0) -- 下边
    edge("TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "BOTTOMLEFT", px, 0)     -- 左边
    edge("TOPLEFT", "TOPRIGHT", -px, 0, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)  -- 右边

    -- 顶部一道极淡的高光，增加层次；小按钮不要
    if not compact then
        local gloss = b:CreateTexture(nil, "ARTWORK")
        gloss:SetTexture(WHITE)
        gloss:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        gloss:SetPoint("TOPRIGHT", b, "TOPRIGHT", -1, -1)
        gloss:SetHeight(ThinPx(b))
        gloss:SetVertexColor(1, 1, 1, 0.10)
    end

    local fs = MakeFS(b, fontSize or 13)
    fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    fs:SetJustifyH("CENTER")
    fs:SetText(text)
    b.label = fs

    local function setEdge(r, g, bl)
        for i = 1, #edges do
            edges[i]:SetVertexColor(r, g, bl, 1)
        end
    end
    local function setLabel(hex)
        b.labelHex = hex
        b.label:SetTextColor(tonumber(hex:sub(1, 2), 16) / 255,
                tonumber(hex:sub(3, 4), 16) / 255,
                tonumber(hex:sub(5, 6), 16) / 255)
    end

    b:SetScript("OnEnter", function(self)
        setEdge(tonumber(th[2]:sub(1, 2), 16) / 255, tonumber(th[2]:sub(3, 4), 16) / 255,
                tonumber(th[2]:sub(5, 6), 16) / 255)
        fill:SetVertexColor(0.17, 0.21, 0.30, 0.96)
        setLabel(th[2])
        b.hovered = true
    end)
    b:SetScript("OnLeave", function(self)
        setEdge(tonumber(th[1]:sub(1, 2), 16) / 255, tonumber(th[1]:sub(3, 4), 16) / 255,
                tonumber(th[1]:sub(5, 6), 16) / 255)
        fill:SetVertexColor(0.10, 0.12, 0.17, 0.92)
        setLabel(th[4])
        b.hovered = false
    end)

    -- 按下时整块压暗一档；抬起后恢复（若鼠标已移出则用常态色）
    local function applyDown()
        local c = th[3]
        fill:SetVertexColor(tonumber(c:sub(1, 2), 16) / 255 - 0.02,
                tonumber(c:sub(3, 4), 16) / 255 - 0.02,
                tonumber(c:sub(5, 6), 16) / 255 - 0.02, 0.98)
    end
    b:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            applyDown()
        end
    end)
    b:SetScript("OnMouseUp", function(self)
        if self.hovered then
            self:GetScript("OnEnter")(self)
        else
            self:GetScript("OnLeave")(self)
        end
    end)

    b:SetScript("OnDisable", function(self)
        fill:SetVertexColor(0.08, 0.09, 0.12, 0.80)
        setEdge(0.30, 0.32, 0.36)
        b.label:SetTextColor(0.45, 0.47, 0.52)
    end)
    b:SetScript("OnEnable", function(self)
        self:GetScript("OnLeave")(self)
    end)

    b:SetScript("OnClick", onClick)

    -- 记住主题，供 SetButtonText 这类动态改文案时复用
    b.theme = th
    setEdge(tonumber(th[1]:sub(1, 2), 16) / 255, tonumber(th[1]:sub(3, 4), 16) / 255,
            tonumber(th[1]:sub(5, 6), 16) / 255)
    setLabel(th[4])
    return b
end

-- 只改文案，不动配色
local function SetButtonText(btn, text)
    if btn and btn.label then
        btn.label:SetText(text)
    end
end

local function HexRGB(hex)
    return tonumber(hex:sub(1, 2), 16) / 255,
            tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255
end

-- 扁平 × 按钮。
-- 用字体里的 "×"（U+00D7）画叉号有个硬伤：它是数学符号，字形本身只有 x-height 那么高，
-- 14px 字号下实测只有 4~5px，缩在 26px 的大红框里看着就是个小点（截图里那一堆点就是这个原因）。
-- 这里改成两条 45° 旋转的自绘线条拼出叉号：清晰、绝对居中、并且随按钮尺寸自动缩放。
-- 老客户端若不支持贴图旋转（SetRotation），自动退回加大字号的字体叉号，不会画不出来。
local function MakeXButton(parent, w, h, onClick)
    local b = MakeButton(parent, "", w, h, onClick, "red", 14, true)
    local th = b.theme
    if b.label then
        b.label:Hide() -- 不再用字体画叉号
    end

    -- 叉号尺寸随按钮大小缩放：
    --   28px 按钮 -> 线长 17 / 粗 3，旋转后外接框约 14px（占按钮一半），比原 12/2 更醒目；
    --   22px 按钮 -> 13 / 2，同样约一半。
    -- 注意旋转 45° 后的外接框是 (len+thick)/√2，所以想「看起来多长」要按这个换算，不能只看 len。
    -- w/h 是设计稿原始值，叉号要按「放大后的实际边长」算，否则按钮变大、叉号没跟上
    local m = math.min(w, h) * UI_K
    local len = math.floor(m * 0.62)
    local thick = math.max(2, math.floor(m * 0.11))
    local ok = pcall(function()
        b.xStrokes = {}
        for _, ang in ipairs({ 45, -45 }) do
            local t = b:CreateTexture(nil, "ARTWORK")
            t:SetTexture(WHITE)
            t:SetSize(len, thick)
            t:SetPoint("CENTER", b, "CENTER", 0, 0)
            t:SetRotation(math.rad(ang))
            tinsert(b.xStrokes, t)
        end
    end)

    if ok and b.xStrokes and #b.xStrokes == 2 then
        local function tint(hex)
            local r, g, bl = HexRGB(hex)
            for i = 1, #b.xStrokes do
                b.xStrokes[i]:SetVertexColor(r, g, bl, 1)
            end
        end
        tint(th[4])
        b:HookScript("OnEnter", function() tint(th[2]) end)
        b:HookScript("OnLeave", function() tint(th[4]) end)
        b:HookScript("OnEnable", function() tint(th[4]) end)
        b:HookScript("OnDisable", function() tint("737885") end)
    else
        b.xStrokes = nil
        if b.label then
            b.label:Show()
            b.label:SetText("×")
            local f, fl = BaseFont()
            b.label:SetFont(f, math.max(SZ(14), math.floor(S(h) * 0.8)), fl)
        end
    end
    return b
end

-- 左上角一个扁平 × 关闭按钮（点自身即隐藏）
local function MakeCloseButton(parent)
    return MakeXButton(parent, 22, 22, function() parent:Hide() end)
end

-- 把 UIPanelScrollFrameTemplate 自带的银灰滚动条改成扁平蓝条。
-- 全程 pcall：某些客户端结构不一样，失败时就保持原版长相，绝不报错。
local function StyleScrollBar(sf)
    local sb = sf and sf.ScrollBar
    if not sb or not sb.SetThumbTexture then
        return
    end
    pcall(function()
        sb:SetWidth(S(7))
        local thumb = sb.GetThumbTexture and sb:GetThumbTexture() or nil
        local name = sb.GetName and sb:GetName() or nil
        -- 原版的三段底纹与上下箭头
        local kill = { sb.Top, sb.Bottom, sb.BG, sb.Middle, sb.ScrollUpButton, sb.ScrollDownButton }
        -- 箭头按钮在模板里叫 <前缀>ScrollUpButton / <前缀>ScrollDownButton，但「前缀」在各客户端
        -- 不一样（有的挂在 ScrollBar 上、有的挂在 ScrollFrame 上），所以把所有可能的前缀都试一遍。
        local prefixes = {}
        if name then prefixes[#prefixes + 1] = name end
        if sf.GetName then prefixes[#prefixes + 1] = sf:GetName() end
        if sf.ScrollBar and sf.ScrollBar.GetName then prefixes[#prefixes + 1] = sf.ScrollBar:GetName() end
        for i = 1, #prefixes do
            local p = prefixes[i]
            if p then
                kill[#kill + 1] = _G[p .. "Top"]
                kill[#kill + 1] = _G[p .. "Bottom"]
                kill[#kill + 1] = _G[p .. "BG"]
                kill[#kill + 1] = _G[p .. "Middle"]
                kill[#kill + 1] = _G[p .. "ScrollUpButton"]
                kill[#kill + 1] = _G[p .. "ScrollDownButton"]
                kill[#kill + 1] = _G[p .. "UpButton"]
                kill[#kill + 1] = _G[p .. "DownButton"]
            end
        end
        -- 兜底：直接遍历子框架，凡名字里带 Up/Down 的一律隐藏（不依赖命名规则）
        local function killArrows(frame)
            if not (frame and frame.GetChildren) then
                return
            end
            local kids = { frame:GetChildren() }
            for i = 1, #kids do
                local c = kids[i]
                local cn = c and c.GetName and c:GetName() or nil
                if cn and (cn:find("ScrollUp") or cn:find("ScrollDown")
                        or cn:find("UpButton") or cn:find("DownButton")) then
                    kill[#kill + 1] = c
                end
            end
        end
        killArrows(sb)
        killArrows(sf)
        for i = 1, #kill do
            local r = kill[i]
            if r and r.Hide then
                r:Hide()
            end
        end
        -- 滑块自身以外的区域全部透明（滑块要留着，否则会连滑块一起抹掉）
        for i = 1, select("#", sb:GetRegions()) do
            local r = select(i, sb:GetRegions())
            if r and r ~= thumb and r.SetAlpha then
                r:SetAlpha(0)
            end
        end
        sb:SetThumbTexture(WHITE)
        local th = sb:GetThumbTexture()
        if th then
            th:SetWidth(S(5))
            th:SetVertexColor(0.35, 0.62, 0.95, 0.95)
        end
    end)
end

-- 按 UTF-8 字符边界安全截断；超出可用宽度就补省略号。
-- 直接按字节切会把汉字切成半个，所以先记下每个字符的起始字节位置再二分。
local function FitText(fs, text, maxWidth)
    fs:SetText(text)
    if (fs:GetStringWidth() or 0) <= maxWidth then
        return text
    end
    local cuts = {}
    local i = 1
    while i <= #text do
        cuts[#cuts + 1] = i
        local b = string.byte(text, i) or 0
        if b >= 240 then
            i = i + 4
        elseif b >= 224 then
            i = i + 3
        elseif b >= 192 then
            i = i + 2
        else
            i = i + 1
        end
    end
    cuts[#cuts + 1] = #text + 1
    local lo, hi, best = 1, #cuts - 1, 0
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        fs:SetText(string.sub(text, 1, cuts[mid + 1] - 1) .. "...")
        if (fs:GetStringWidth() or 0) <= maxWidth then
            best = mid
            lo = mid + 1
        else
            hi = mid - 1
        end
    end
    local out = best > 0 and (string.sub(text, 1, cuts[best + 1] - 1) .. "...") or "..."
    fs:SetText(out)
    return out
end

-- 列表行右键菜单的尺寸
local MENU_W, MENU_ROW_H, MENU_MAX = 132, 20, 8

-- 行内名字可用的最大宽度（行宽 690、右侧按钮区从 x=530 起、名字从 x=58 起，
-- 整体随 UI_K 一起放大，否则窗口变大后名字右边会空出一大块）。
local NAME_MAX_W = S(464)

function WAImporter:Initialize()
    -- 已并入 BGLite 标签页：不再创建小地图按钮
    self:CreateMainFrame()
    self:RegisterChatCommand()
    self:UpdateTargetIndicator()
end

function WAImporter:RegisterChatCommand()
    SLASH_WAIMPORTER1 = "/wai"
    SLASH_WAIMPORTER2 = "/waimporter"
    SlashCmdList["WAIMPORTER"] = function(msg)
        msg = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
        if msg == "add" then
            self:ShowAddDialog()
        elseif msg == "reset" then
            self:ResetMainFramePos()
        else
            self:ToggleMainFrame()
        end
    end
end

function WAImporter:CreateMinimapButton()
    local btn = CreateFrame("Button", "BGLiteWAImporterMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\WAImporter\\WAImporter.tga")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", btn, "CENTER")
    btn.icon = icon

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\COMMON\\RingBorder")
    bg:SetSize(36, 36)
    bg:SetPoint("CENTER", btn, "CENTER")
    btn.bg = bg

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    btn:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            WAImporter:ToggleMainFrame()
        elseif button == "RightButton" then
            WAImporter:ShowAddDialog()
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", WAImporter.MinimapButton_OnUpdate)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("白云飞WA字符串导入器", 1, 1, 1)
        GameTooltip:AddLine("左键：打开主界面")
        GameTooltip:AddLine("右键：添加WA字符串")
        GameTooltip:AddLine("列表行右键：置顶 / 置底 / 编辑 / 删除", 0.7, 0.75, 0.85)
        GameTooltip:AddLine("/wai reset：面板归位", 0.7, 0.75, 0.85)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.minimapButton = btn
    self:UpdateMinimapButtonPosition()
end

function WAImporter:UpdateMinimapButtonPosition()
    local pos = WAImporterDB.minimapPos or 225
    local angle = pos / 180 * math.pi
    local radius = Minimap:GetWidth() / 2
    local x = math.sin(angle) * radius
    local y = math.cos(angle) * radius
    self.minimapButton:ClearAllPoints()
    self.minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function WAImporter.MinimapButton_OnUpdate(self)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    local cx, cy = Minimap:GetCenter()
    x = x / scale - cx
    y = cy - y / scale
    local angle = math.atan2(x, y)
    WAImporterDB.minimapPos = angle / math.pi * 180
    if WAImporterDB.minimapPos < 0 then
        WAImporterDB.minimapPos = WAImporterDB.minimapPos + 360
    end
    WAImporter:UpdateMinimapButtonPosition()
end

function WAImporter:CreateMainFrame()
    -- 已并入 BGLite：主面板不再是独立浮窗，直接铺在「WA导入」标签页上，
    -- 位置/大小跟随 BGLite 主窗口，不再单独记忆坐标；背景沿用 BGLite 主窗口的底色。
    local host = BG.WAImporterMainFrame or UIParent
    self.mainFrame = CreateFrame("Frame", "BGLiteWAImporterMainFrame", host, "BackdropTemplate")
    self.mainFrame:SetAllPoints(host)
    self.mainFrame:Hide()

    -- 标题：白云飞(白) + WA字符串导入器(金)（页面框架已避开主窗口标题条；关闭用主窗口自带的 ×）
    self.mainFrame.title = MakeFS(self.mainFrame, 18)
    self.mainFrame.title:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 15, -12)
    self.mainFrame.title:SetText(C("白云飞", "ffffff") .. C("WA字符串导入器", "ffb400"))

    -- 当前导入目标小标识（WA / FA）：点行名之前就知道会导到哪里
    self.mainTargetText = MakeFS(self.mainFrame, 12)
    self.mainTargetText:SetPoint("TOPRIGHT", self.mainFrame, "TOPRIGHT", -15, -15)
    self.mainTargetText:SetJustifyH("RIGHT")

    -- 原先用 CreateFontString(..., "GameFontNormal")：字体对象死钉在 12 号，不跟随放大；
    -- 改用 MakeFS，字号自动按 UI_K 放大。
    local searchLabel = MakeFS(self.mainFrame, 12, 1, 1, 1)
    searchLabel:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 20, -S(48))
    searchLabel:SetText("搜索:")

    self.searchEditBox = CreateFrame("EditBox", "BGLiteWAImporterSearchEditBox", self.mainFrame, "BackdropTemplate")
    StyleEditBox(self.searchEditBox, S(600), S(28), false)
    self.searchEditBox:SetPoint("TOPLEFT", searchLabel, "TOPRIGHT", 10, -2)
    self.searchEditBox:SetMaxLetters(50)
    self.searchEditBox:SetAutoFocus(false)
    self.searchEditBox:SetScript("OnTextChanged", function()
        self:RefreshAuraList()
    end)

    self.scrollFrame = CreateFrame("ScrollFrame", "BGLiteWAImporterScrollFrame", self.mainFrame, "UIPanelScrollFrameTemplate, BackdropTemplate")
    self.scrollFrame:SetSize(S(710), S(420))
    self.scrollFrame:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 15, -S(80))
    SetFlatBackdrop(self.scrollFrame, 0.08, 0.09, 0.13, 0.85)
    -- 原版银灰滚动条 → 扁平蓝条
    StyleScrollBar(self.scrollFrame)
    -- 行框开了鼠标（整行悬停要用），滚轮得自己在 ScrollFrame 上接
    self.scrollFrame:EnableMouseWheel(true)
    self.scrollFrame:SetScript("OnMouseWheel", function(sf, delta)
        local range = 0
        if sf.GetVerticalScrollRange then
            range = sf:GetVerticalScrollRange() or 0
        end
        local next = (sf:GetVerticalScroll() or 0) - delta * 50
        if next < 0 then
            next = 0
        elseif next > range then
            next = range
        end
        sf:SetVerticalScroll(next)
    end)

    self.scrollChild = CreateFrame("Frame", "BGLiteWAImporterScrollChild", self.scrollFrame)
    self.scrollChild:SetSize(S(690), 1)
    self.scrollFrame:SetScrollChild(self.scrollChild)

    self.addButton = MakeButton(self.mainFrame, "添加", 100, 25, function() self:ShowAddDialog() end, "gold")
    self.addButton:SetPoint("BOTTOMLEFT", self.mainFrame, "BOTTOMLEFT", S(15), S(15))

    self.closeButton = MakeButton(self.mainFrame, "关闭", 100, 25, function() BG.MainFrame:Hide() end, "slate")
    self.closeButton:SetPoint("BOTTOMRIGHT", self.mainFrame, "BOTTOMRIGHT", -15, 15)

    self:RefreshAuraList()
end

-- 已并入 BGLite 标签页：位置跟随 BGLite 主窗口，以下坐标函数保留为兼容空实现
function WAImporter:SaveMainFramePos()
end

function WAImporter:ApplyMainFramePos()
end

function WAImporter:ResetMainFramePos()
    self:ShowMessage("WA导入已并入BGLite，面板跟随主窗口，无需归位")
end

function WAImporter:ToggleMainFrame()
    if self.mainFrame:IsShown() then
        self.mainFrame:Hide()
    else
        self.mainFrame:Show()
        self:RefreshAuraList()
    end
end

function WAImporter:SearchAuras(keyword)
        if not keyword or keyword == "" then
            return WAImporterDB.auras
        end

        keyword = string.lower(keyword)
        local results = {}
        for _, aura in ipairs(WAImporterDB.auras) do
            local name = string.lower(aura.name or "")
            local desc = string.lower(aura.description or "")
            if string.find(name, keyword, 1, true) or string.find(desc, keyword, 1, true) then
                table.insert(results, aura)
            end
        end
        return results
    end

function WAImporter:FindAuraIndex(aura)
    for idx, a in ipairs(WAImporterDB.auras) do
        if a == aura then
            return idx
        end
    end
    return nil
end

---------------------------------------------------------------- 行右键菜单（仿白云飞爆本的 ≡ 菜单）
-- 置顶/置底 从行内按钮收进这里，避免原来两按钮重叠 11px 的布局 bug。
local rowMenu, rowMenuBlocker, rowMenuRows = nil, nil, {}
local ROW_MENU_W, ROW_MENU_ROW_H = S(120), S(22)

local function WAI_HideRowMenu()
    if rowMenu then rowMenu:Hide() end
    if rowMenuBlocker then rowMenuBlocker:Hide() end
end

local function WAI_BuildRowMenu()
    rowMenu = CreateFrame("Frame", "BGLiteWAImporterRowMenu", UIParent)
    rowMenu:SetFrameStrata("TOOLTIP")
    rowMenu:SetFrameLevel(100)
    rowMenu:SetClampedToScreen(true)
    rowMenu:SetSize(ROW_MENU_W, 8)
    rowMenu:Hide()
    local ok = false
    if rowMenu.SetBackdrop then
        ok = pcall(function()
            rowMenu:SetBackdrop({ bgFile = WHITE, tile = true, tileSize = 8 })
            rowMenu:SetBackdropColor(0.08, 0.09, 0.13, 0.97)
        end)
    end
    if not ok then
        local bg = rowMenu:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(rowMenu)
        bg:SetTexture(WHITE)
        bg:SetVertexColor(0.08, 0.09, 0.13, 0.97)
    end
    -- 边框手绘：菜单高度是按行数动态设的，贴图用锚点拉伸会自动跟随，
    -- 而 backdrop 的 edgeSize=1 在 0.9 缩放下可能整条边不画（同 FlatEdges 注释）
    FlatEdges(rowMenu)

    -- 点空白处关闭（全屏遮挡层）。
    -- 关键坑：这里必须用 OnMouseUp 而不是 OnClick。OnClick 默认只对【左键】生效，
    -- 右键不会触发它 —— 于是"右键开菜单、再右键关"时右键被遮挡层吞掉、菜单关不掉，
    -- 而遮挡层又一直吃着全屏输入，表现就是"右键一下就卡死"。OnMouseUp 对任意鼠标键
    -- 都会触发，所以左键、右键都能关。
    rowMenuBlocker = CreateFrame("Button", nil, UIParent)
    rowMenuBlocker:SetFrameStrata("FULLSCREEN_DIALOG")
    rowMenuBlocker:SetAllPoints(UIParent)
    rowMenuBlocker:Hide()
    rowMenuBlocker:SetScript("OnMouseUp", function() WAI_HideRowMenu() end)

    for i = 1, 8 do
        local r = CreateFrame("Button", nil, rowMenu)
        r:SetSize(ROW_MENU_W - 8, ROW_MENU_ROW_H)
        r:SetPoint("TOPLEFT", rowMenu, "TOPLEFT", 4, -4)
        local hl = r:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints(r)
        hl:SetTexture(WHITE)
        hl:SetVertexColor(0.25, 0.50, 0.85, 0)
        local fs = MakeFS(r, 12)
        fs:SetPoint("LEFT", r, "LEFT", 8, 0)
        fs:SetTextColor(1, 1, 1)
        r:SetScript("OnEnter", function() hl:SetVertexColor(0.25, 0.50, 0.85, 0.55) end)
        r:SetScript("OnLeave", function() hl:SetVertexColor(0.25, 0.50, 0.85, 0) end)
        r:SetScript("OnClick", function()
            if r._fn then
                WAI_HideRowMenu()
                r._fn()
            end
        end)
        r:Hide()
        rowMenuRows[i] = { row = r, text = fs }
    end
end

function WAImporter:OpenRowMenu(row)
    local aura = row.aura
    local origIndex = row.origIndex
    if not aura or not origIndex then return end
    if not rowMenu then WAI_BuildRowMenu() end
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end

    local items = {}
    local n = #WAImporterDB.auras
    if origIndex > 1 then
        tinsert(items, { text = "上移", fn = function() WAImporter:MoveUp(origIndex) end })
        tinsert(items, { text = "置顶", fn = function() WAImporter:MoveToTop(origIndex) end })
    end
    if origIndex < n then
        tinsert(items, { text = "下移", fn = function() WAImporter:MoveDown(origIndex) end })
        tinsert(items, { text = "置底", fn = function() WAImporter:MoveToBottom(origIndex) end })
    end
    tinsert(items, { text = "编辑", fn = function() WAImporter:EditAura(origIndex) end })
    tinsert(items, { text = "删除", fn = function() WAImporter:DeleteAura(origIndex) end })

    local y = -4
    for i = 1, #rowMenuRows do
        local r = rowMenuRows[i]
        local it = items[i]
        if it then
            r.row:ClearAllPoints()
            r.row:SetPoint("TOPLEFT", rowMenu, "TOPLEFT", 4, y)
            r.text:SetText(it.text)
            r.row._fn = it.fn
            r.row:Show()
            y = y - ROW_MENU_ROW_H
        else
            r.row:Hide()
        end
    end
    rowMenu:SetSize(ROW_MENU_W, (-y) + 8)

    rowMenu:ClearAllPoints()
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    rowMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / scale, cy / scale)
    rowMenu:Show()
    if rowMenuBlocker then rowMenuBlocker:Show() end
end

function WAImporter:CreateRowFrame(parent, index)
    local row = CreateFrame("Frame", "BGLiteWAImporterRow"..index, parent)
    row:SetSize(S(690), S(50))
    row:EnableMouse(true)

    -- 斑马纹底色：整行 hover 时高亮；奇偶行深浅不同
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints(row)
    row.bg:SetTexture(WHITE)
    row.bg:SetVertexColor(0.06, 0.07, 0.10, 0.40)

    -- 编号与名字之间的竖线分隔
    row.sep = row:CreateTexture(nil, "BORDER")
    row.sep:SetSize(ThinPx(row), S(30))
    row.sep:SetPoint("LEFT", row, "LEFT", S(47), 0)
    row.sep:SetColorTexture(0.30, 0.40, 0.60, 0.35)

    row.numText = MakeFS(row, 12, 1, 1, 1)  -- 行号：纯白
    row.numText:SetSize(S(40), S(25))
    row.numText:SetPoint("TOPLEFT", row, "TOPLEFT", 5, -S(12))
    row.numText:SetJustifyH("RIGHT")

    row.nameButton = CreateFrame("Button", nil, row)
    row.nameButton:SetHeight(S(30))
    row.nameButton:SetPoint("TOPLEFT", row, "TOPLEFT", S(52), -S(10))
    -- 名字字体：不再走 GameFontNormal（死钉 12 号，0.9 缩放下中文糊成一团）。
    -- 也绝不能再用 SetHighlightFontObject —— 悬停时它会把字体换成 12 号的
    -- GameFontHighlight，字会「一悬停就缩小」。悬停高亮改由文字颜色实现（见下）。
    row.nameButton:SetNormalFontObject("GameFontNormal")  -- 只为确保 FontString 存在，字号随后被覆盖
    local nameFS = row.nameButton:GetFontString()
    if nameFS then
        local nf, nfl = BaseFont()
        nameFS:SetFont(nf, SZ(13), nfl)
        nameFS:SetWordWrap(false)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetPoint("TOPLEFT", row.nameButton, "TOPLEFT")
        nameFS:SetPoint("BOTTOMRIGHT", row.nameButton, "BOTTOMRIGHT")
    else
        row.nameButton:SetWidth(100)
    end

    row.upButton = MakeButton(row, "▲", 30, 30, nil, "slate", 13, true)
    row.upButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -S(135), -S(10))

    row.downButton = MakeButton(row, "▼", 30, 30, nil, "slate", 13, true)
    row.downButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -S(100), -S(10))

    row.editButton = MakeButton(row, "编辑", 44, 30, nil, "gold", 12, true)
    row.editButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -S(50), -S(10))

    -- 删除按钮：自绘叉号，28×28 居中于行（原来是 26×26 + 字体 ×，叉号只有 5px，看着像个小点）
    row.deleteButton = MakeXButton(row, 28, 28, nil)
    row.deleteButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -S(5), -S(11))

    row.line = row:CreateTexture(nil, "BACKGROUND")
    row.line:SetSize(S(690), ThinPx(row))
    row.line:SetPoint("BOTTOM", row, "BOTTOM")
    row.line:SetColorTexture(0.30, 0.40, 0.60, 0.30)

    -- 整行 hover 高亮（离开时还原到奇偶底色）
    row:SetScript("OnEnter", function()
        row.bg:SetVertexColor(0.16, 0.22, 0.34, 0.92)
    end)
    row:SetScript("OnLeave", function()
        if row._baseR then
            row.bg:SetVertexColor(row._baseR, row._baseG, row._baseB, row._baseA)
        else
            row.bg:SetVertexColor(0.06, 0.07, 0.10, 0.40)
        end
    end)
    -- 右键弹出行操作菜单：整行任意位置（含名字与各按钮）都能触发
    local function openRowMenu()
        WAImporter:OpenRowMenu(row)
    end
    row:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then openRowMenu() end
    end)
    for _, b in ipairs({ row.nameButton, row.upButton, row.downButton, row.editButton, row.deleteButton }) do
        b:HookScript("OnMouseUp", function(_, button)
            if button == "RightButton" then openRowMenu() end
        end)
    end

    return row
end

function WAImporter:RefreshAuraList()
    self.rowPool = self.rowPool or {}
    for _, row in ipairs(self.rowPool) do
        row:Hide()
    end

    local keyword = self.searchEditBox and self.searchEditBox:GetText() or ""
    local isSearchMode = keyword and keyword ~= ""
    local auras = self:SearchAuras(keyword)
    local yOffset = 0
    local count = #auras

    for i, aura in ipairs(auras) do
        local origIndex = self:FindAuraIndex(aura)
        local row = self.rowPool[i]
        if not row then
            row = self:CreateRowFrame(self.scrollChild, i)
            self.rowPool[i] = row
        end

        row:SetParent(self.scrollChild)
        row:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 0, -yOffset)
        row:Show()

        row.numText:SetText(origIndex or i)

        -- 名字做 UTF-8 安全截断，避免长名字压住右侧按钮（原来的 maxWidth=500 会越界）
        row.aura = aura
        row.origIndex = origIndex
        local nameFS = row.nameButton:GetFontString()
        if nameFS then
            FitText(nameFS, aura.name, NAME_MAX_W)
            nameFS:SetTextColor(1, 1, 1)  -- 名字：纯白（用户要求；原来是偏蓝的 0.78/0.85/0.95）
            row.nameButton:SetWidth(min(nameFS:GetStringWidth() + 10, NAME_MAX_W + 10))
        else
            row.nameButton:SetText(aura.name)
            row.nameButton:SetWidth(NAME_MAX_W)
        end

        -- 斑马纹：奇数行略亮，偶数行更暗（hover 时整行高亮，离开还原）
        if i % 2 == 1 then
            row._baseR, row._baseG, row._baseB, row._baseA = 0.09, 0.10, 0.15, 0.55
        else
            row._baseR, row._baseG, row._baseB, row._baseA = 0.05, 0.06, 0.09, 0.38
        end
        row.bg:SetVertexColor(row._baseR, row._baseG, row._baseB, row._baseA)

        row.nameButton:SetScript("OnClick", function()
            self:ImportAura(aura)
        end)
        row.nameButton:SetScript("OnEnter", function(btn)
            -- 悬停高亮：改文字颜色即可；不能再靠切换字体对象，那会把字号缩小
            local hfs = btn.GetFontString and btn:GetFontString()
            if hfs then hfs:SetTextColor(1, 0.96, 0.72) end
            GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
            GameTooltip:SetText(aura.name, 1, .82, 0)
            if aura.description and aura.description ~= "" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("描述:", .6, .6, .6)
                GameTooltip:AddLine(aura.description, .8, .8, .8, true)
            else
                GameTooltip:AddLine(" ")
                -- 注意：这里的第一个参数是按钮（SetScript 传进来的），不是本插件对象，
                -- 所以要显式用 WAImporter:GetImporter()，写 self: 会取到按钮上不存在的方法而报错。
                local _, targetName = WAImporter:GetImporter()
                GameTooltip:AddLine("点击导入到 " .. (targetName or "WeakAuras / ForeverAuras"), .5, .5, .5)
            end
            GameTooltip:Show()
        end)
        row.nameButton:SetScript("OnLeave", function(btn)
            local fs = btn.GetFontString and btn:GetFontString()
            if fs then fs:SetTextColor(1, 1, 1) end  -- 离开悬停：还原为纯白
            GameTooltip:Hide()
        end)

        if isSearchMode or i == 1 then
            row.upButton:Disable()
        else
            row.upButton:Enable()
        end
        row.upButton:SetScript("OnClick", function()
            if origIndex then self:MoveUp(origIndex) end
        end)

        if isSearchMode or i == count then
            row.downButton:Disable()
        else
            row.downButton:Enable()
        end
        row.downButton:SetScript("OnClick", function()
            if origIndex then self:MoveDown(origIndex) end
        end)

        -- 置顶/置底 已收进右键菜单（OpenRowMenu），这里不再挂行内按钮

        row.editButton:SetScript("OnClick", function()
            if origIndex then self:EditAura(origIndex) end
        end)

        row.deleteButton:SetScript("OnClick", function()
            if origIndex then self:DeleteAura(origIndex) end
        end)

        yOffset = yOffset + S(50)
    end

    self.scrollChild:SetSize(S(690), max(yOffset, 1))
end

function WAImporter:MoveUp(index)
    if index <= 1 then return end
    local temp = WAImporterDB.auras[index]
    WAImporterDB.auras[index] = WAImporterDB.auras[index - 1]
    WAImporterDB.auras[index - 1] = temp
    self:RefreshAuraList()
end

function WAImporter:MoveDown(index)
    if index >= #WAImporterDB.auras then return end
    local temp = WAImporterDB.auras[index]
    WAImporterDB.auras[index] = WAImporterDB.auras[index + 1]
    WAImporterDB.auras[index + 1] = temp
    self:RefreshAuraList()
end

function WAImporter:MoveToTop(index)
    if index <= 1 then return end
    local aura = WAImporterDB.auras[index]
    table.remove(WAImporterDB.auras, index)
    table.insert(WAImporterDB.auras, 1, aura)
    self:RefreshAuraList()
end

function WAImporter:MoveToBottom(index)
    if index >= #WAImporterDB.auras then return end
    local aura = WAImporterDB.auras[index]
    table.remove(WAImporterDB.auras, index)
    table.insert(WAImporterDB.auras, aura)
    self:RefreshAuraList()
end

-- 对话框必须盖在主窗口之上。
-- 两者同为 DIALOG 层，同层内的层叠顺序由 frame level 决定；
-- 而主窗口的子控件（滚动框、按钮、输入框）level 天生比主窗口本身高 1~3，
-- 所以对话框只设 strata 还不够，得把 level 显式抬到主窗口整棵子树之上。
local DIALOG_LEVEL_GAP = 40

function WAImporter:RaiseAddDialog()
    local d = self.addDialog
    if not d then return end
    local base = 1
    if self.mainFrame and self.mainFrame.GetFrameLevel then
        base = self.mainFrame:GetFrameLevel() or 1
    end
    d:SetFrameStrata("DIALOG")
    if d.Raise then
        d:Raise()   -- 先顶到同层最上面，压过别的 DIALOG 面板
    end
    -- 定级放在 Raise 之后：Raise 会按「同级最大值+1」重算 level，
    -- 若排在前面会被它重新算低，主窗口的子控件就会反过来盖住对话框。
    d:SetFrameLevel(base + DIALOG_LEVEL_GAP)
end

function WAImporter:ShowAddDialog(editIndex)
    if self.addDialog then
        self:ResetDialog(editIndex)
        self:RaiseAddDialog()   -- 每次打开都重新抬高
        self:UpdateTargetIndicator()
        self.addDialog:Show()
        return
    end

    self.addDialog = CreateFrame("Frame", "BGLiteWAImporterAddDialog", UIParent, "BackdropTemplate")
    self.addDialog:SetSize(S(550), S(450))   -- 550×450 → 660×540
    self.addDialog:SetPoint("CENTER", UIParent, "CENTER")
    self.addDialog:SetFrameStrata("DIALOG")
    self.addDialog:SetToplevel(true)          -- 点对话框任意处即自动置顶
    self.addDialog:SetClampedToScreen(true)   -- 标题栏拖出去也拉得回来

    -- 定级必须赶在子控件创建之前：子控件的 level 是「创建瞬间父级 level + 1」，
    -- 先把父级抬上去，之后建的输入框/滚动框就整片跟在对话框上层；
    -- 反过来（先建子控件再抬父级）子控件会留在低位，被主窗口的子控件压住。
    self:RaiseAddDialog()

    self.addDialog:SetMovable(true)
    SetFlatBackdrop(self.addDialog)

    -- ★ 整窗拖动层：铺满整个对话框，于是「除控件以外处处可拖」，不必再去瞄准标题栏。
    --   命中的关键是层级：这一层停在「父级 level」，而所有控件都是「父级 level + 1」
    --   （子级的 level 在创建瞬间就冻结了），所以控件处永远命中控件、空白处落到这一层。
    --   同时它也建在所有控件之前，双保险（即便将来有人动过 level）。
    local dragLayer = CreateFrame("Frame", nil, self.addDialog)
    dragLayer:SetAllPoints(self.addDialog)
    -- 显式压到「父级 level」：子控件都是「父级 level + 1」（创建瞬间冻结），
    -- 所以这一层必定在所有控件之下 —— 不依赖「同级按创建顺序排」这条隐含规则。
    dragLayer:SetFrameLevel(self.addDialog:GetFrameLevel())
    dragLayer:EnableMouse(true)
    dragLayer:RegisterForDrag("LeftButton")   -- 只认左键
    dragLayer:SetScript("OnDragStart", function() WAImporter.addDialog:StartMoving() end)
    dragLayer:SetScript("OnDragStop", function() WAImporter.addDialog:StopMovingOrSizing() end)
    self.addDialog.dragLayer = dragLayer

    -- 标题：白云飞(白) + WA字符串导入器(金)
    self.addDialog.title = MakeFS(self.addDialog, 16)
    self.addDialog.title:SetPoint("TOP", self.addDialog, "TOP", 0, -12)
    self.addDialog.title:SetText(C("白云飞", "ffffff") .. C("WA字符串导入器", "ffb400"))

    -- 标题栏拖动（保留：标题是最顺手的抓取点，拖动层同样覆盖这块区域）
    local titleFrame = CreateFrame("Frame", nil, self.addDialog)
    titleFrame:SetSize(S(550), S(35))
    titleFrame:SetPoint("TOP", self.addDialog, "TOP", 0, 5)
    titleFrame:EnableMouse(true)
    titleFrame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then WAImporter.addDialog:StartMoving() end
    end)
    titleFrame:SetScript("OnMouseUp", function(self) WAImporter.addDialog:StopMovingOrSizing() end)

    local closeButton = MakeCloseButton(self.addDialog)
    closeButton:SetPoint("TOPRIGHT", self.addDialog, "TOPRIGHT", -8, -8)
    -- 关键修复：关闭 × 与 dragLayer(全屏拖动层) / titleFrame(标题拖动条) 同为
    -- addDialog 的子级，且创建顺序在它们之后 —— 理论上应盖在最上层；但在部分客户端
    -- （Classic Beta / Midnight）同层级的叠放顺序不稳，titleFrame 会反过来压住右上角的
    -- 关闭按钮，导致点 X 实际抓到了标题条（只拖动窗口、关不掉）。
    -- 这里把关闭按钮的层级显式抬到所有覆盖层之上，保证点击一定命中它。
    closeButton:SetFrameLevel(self.addDialog:GetFrameLevel() + 20)

    -- 同样在对话框右上角标出当前导入目标
    self.dialogTargetText = MakeFS(self.addDialog, 12)
    self.dialogTargetText:SetPoint("TOPRIGHT", self.addDialog, "TOPRIGHT", -38, -15)
    self.dialogTargetText:SetJustifyH("RIGHT")

    -- 「强制导入到 ForeverAuras」开关：勾上后即便装了 WeakAuras 也只导到 ForeverAuras
    self.forceFACheck = CreateFrame("CheckButton", "BGLiteWAImporterForceFACheck", self.addDialog, "UICheckButtonTemplate")
    self.forceFACheck:SetSize(S(20), S(20))
    self.forceFACheck:SetPoint("TOPLEFT", self.addDialog, "TOPLEFT", S(15), -S(55))
    self.forceFACheck:SetChecked(WAImporterDB.forceForever or false)
    self.forceFACheck:SetScript("OnClick", function(cb)
        WAImporterDB.forceForever = cb:GetChecked() and true or false
        WAImporter:UpdateTargetIndicator()   -- 立即刷新右上角 WA/FA 标识与「测试」按钮文案
    end)
    local forceFAText = MakeFS(self.addDialog, 12, 1, 1, 1)
    forceFAText:SetPoint("LEFT", self.forceFACheck, "RIGHT", 6, 0)
    forceFAText:SetText("强制导入到 ForeverAuras")

    tinsert(UISpecialFrames, "BGLiteWAImporterAddDialog")

    local nameLabel = MakeFS(self.addDialog, 12, 1, 1, 1)
    nameLabel:SetPoint("TOPLEFT", self.addDialog, "TOPLEFT", S(15), -S(85))
    nameLabel:SetText("名称:")

    self.nameEditBox = CreateFrame("EditBox", "BGLiteWAImporterNameEditBox", self.addDialog, "BackdropTemplate")
    StyleEditBox(self.nameEditBox, S(480), S(28), false)
    self.nameEditBox:SetPoint("TOPLEFT", nameLabel, "TOPRIGHT", 10, -2)
    self.nameEditBox:SetMaxLetters(50)
    self.nameEditBox:SetAutoFocus(false)

    local descLabel = MakeFS(self.addDialog, 12, 1, 1, 1)
    descLabel:SetPoint("TOPLEFT", self.addDialog, "TOPLEFT", S(15), -S(120))
    descLabel:SetText("描述:")

    self.descEditBox = CreateFrame("EditBox", "BGLiteWAImporterDescEditBox", self.addDialog, "BackdropTemplate")
    StyleEditBox(self.descEditBox, S(480), S(28), false)
    self.descEditBox:SetPoint("TOPLEFT", descLabel, "TOPRIGHT", 10, -2)
    self.descEditBox:SetMaxLetters(100)
    self.descEditBox:SetAutoFocus(false)

    local stringLabel = MakeFS(self.addDialog, 12, 1, 1, 1)
    stringLabel:SetPoint("TOPLEFT", self.addDialog, "TOPLEFT", S(15), -S(155))
    stringLabel:SetText("WA字符串:")

    self.stringScrollFrame = CreateFrame("ScrollFrame", "BGLiteWAImporterStringScrollFrame", self.addDialog, "UIPanelScrollFrameTemplate, BackdropTemplate")
    self.stringScrollFrame:SetSize(S(500), S(200))
    self.stringScrollFrame:SetPoint("TOPLEFT", self.addDialog, "TOPLEFT", S(15), -S(175))
    self.stringScrollFrame:EnableMouse(true)
    SetFlatBackdrop(self.stringScrollFrame, 0.08, 0.09, 0.13, 0.85)
    self.stringScrollFrame:SetScript("OnMouseDown", function(self)
        WAImporter.stringEditBox:SetFocus()
    end)

    self.stringEditBox = CreateFrame("EditBox", "BGLiteWAImporterStringEditBox", self.stringScrollFrame, "BackdropTemplate")
    StyleEditBox(self.stringEditBox, S(480), S(200), true)
    self.stringEditBox:SetAutoFocus(false)
    self.stringEditBox:SetScript("OnTextChanged", function(self)
        self:GetParent():UpdateScrollChildRect()
    end)
    self.stringScrollFrame:SetScrollChild(self.stringEditBox)
    -- 对话框里的这个滚动框同样把银灰滚动条换成扁平蓝条（顺带隐藏上下箭头按钮）
    StyleScrollBar(self.stringScrollFrame)

    local pasteButton = MakeButton(self.addDialog, "粘贴", 100, 25, function()
        self:PasteWAString()
    end, "normal")
    pasteButton:SetPoint("BOTTOMLEFT", self.addDialog, "BOTTOMLEFT", S(15), S(15))

    self.testButton = MakeButton(self.addDialog, "测试", 100, 25, function()
        self:TestAura()
    end, "orange")
    self.testButton:SetPoint("BOTTOMLEFT", self.addDialog, "BOTTOMLEFT", S(125), S(15))

    local saveButton = MakeButton(self.addDialog, "保存", 100, 25, function()
        self:SaveAura()
    end, "gold")
    saveButton:SetPoint("BOTTOMRIGHT", self.addDialog, "BOTTOMRIGHT", -S(120), S(15))

    local cancelButton = MakeButton(self.addDialog, "取消", 100, 25, function()
        self.addDialog:Hide()
    end, "slate")
    cancelButton:SetPoint("BOTTOMRIGHT", self.addDialog, "BOTTOMRIGHT", -S(15), S(15))

    self:ResetDialog(editIndex)
    self:UpdateTargetIndicator()
end

function WAImporter:ResetDialog(editIndex)
    self.editIndex = editIndex
    -- 复用对话框时把「强制走 ForeverAuras」勾选框同步到存档状态
    if self.forceFACheck then
        self.forceFACheck:SetChecked(WAImporterDB.forceForever or false)
    end
    if editIndex then
        local aura = WAImporterDB.auras[editIndex]
        if aura then
            self.addDialog.title:SetText(C("白云飞", "ffffff") .. C("编辑WA字符串", "ffb400"))
            self.nameEditBox:SetText(aura.name or "")
            self.descEditBox:SetText(aura.description or "")
            self.stringEditBox:SetText(aura.string or "")
        end
    else
        self.addDialog.title:SetText(C("白云飞", "ffffff") .. C("添加WA字符串", "ffb400"))
        self.nameEditBox:SetText("")
        self.descEditBox:SetText("")
        self.stringEditBox:SetText("")
    end
end

function WAImporter:EditAura(index)
    self:ShowAddDialog(index)
end

function WAImporter:SaveAura()
    local name = self.nameEditBox:GetText()
    local desc = self.descEditBox:GetText()
    local stringData = self.stringEditBox:GetText()

    if not name or name == "" then
        self:ShowMessage("请输入名称")
        return
    end

    if not stringData or stringData == "" then
        self:ShowMessage("请输入WA字符串")
        return
    end

    if self.editIndex then
        local aura = WAImporterDB.auras[self.editIndex]
        if aura then
            aura.name = name
            aura.description = desc
            aura.string = stringData
            self:ShowMessage("更新成功: " .. name)
        end
    else
        table.insert(WAImporterDB.auras, {
            name = name,
            description = desc,
            string = stringData
        })
        self:ShowMessage("保存成功: " .. name)
    end

    self.addDialog:Hide()
    self.editIndex = nil
    self:RefreshAuraList()
end

function WAImporter:DeleteAura(index)
    local aura = WAImporterDB.auras[index]
    if not aura then return end

    StaticPopupDialogs["WAIMPORTER_CONFIRM_DELETE"] = {
        text = "确定要删除 \"" .. aura.name .. "\" 吗？",
        button1 = "确定",
        button2 = "取消",
        OnAccept = function()
            table.remove(WAImporterDB.auras, index)
            self:RefreshAuraList()
            self:ShowMessage("已删除: " .. aura.name)
        end,
        timeout = 0,
        exclusive = 1,
        whileDead = 1,
        hideOnEscape = 1
    }
    StaticPopup_Show("WAIMPORTER_CONFIRM_DELETE")
end

-- 选择一个可用的导入目标：优先 WeakAuras，其次 ForeverAuras。
-- 注意：ForeverAuras 只在自己的 aura 沙盒里把全局 WeakAuras 别名成自己，
-- 并不会在全局环境里设置 WeakAuras，所以在只装了 ForeverAuras 的服上
-- 全局 WeakAuras 为 nil，必须直接调用 ForeverAuras.Import。
function WAImporter:GetImporter()
    -- 强制模式：只认 ForeverAuras；勾了却没装就返回 nil，让上层报「未检测到 ForeverAuras」
    if WAImporterDB.forceForever then
        if ForeverAuras and ForeverAuras.Import then
            return ForeverAuras, "ForeverAuras"
        end
        return nil, nil
    end
    if WeakAuras and WeakAuras.Import then
        return WeakAuras, "WeakAuras"
    end
    if ForeverAuras and ForeverAuras.Import then
        return ForeverAuras, "ForeverAuras"
    end
    return nil, nil
end

-- 当前导入目标的短标签与配色，供界面上的小标识使用（WA / FA / 无）
function WAImporter:GetImporterShort()
    local _, fullName = self:GetImporter()
    if fullName == "WeakAuras" then
        return "WA", "ffd75e"      -- WeakAuras 主色（金）
    elseif fullName == "ForeverAuras" then
        return "FA", "5fd8d2"      -- ForeverAuras 主色（青）
    end
    return "无", "ff6b6b"          -- 红：两个导入目标都没装
end

-- 刷新界面上的「导入目标」小标识（主面板右上角 + 对话框右上角 + 对话框「测试」按钮文案）
function WAImporter:UpdateTargetIndicator()
    local tag, hex = self:GetImporterShort()
    local text = C("导入目标 ", "8b9ab5") .. C(tag, hex)
    if self.mainTargetText then
        self.mainTargetText:SetText(text)
    end
    if self.dialogTargetText then
        self.dialogTargetText:SetText(text)
    end
    -- 让「测试」按钮的文案带上目标：点之前就知道会导到哪个插件
    if self.testButton then
        SetButtonText(self.testButton, "测试(" .. tag .. ")")
    end
end

-- 统一的导入结果判定：
--   WeakAuras.Import    成功时返回 true（err 可能为 nil）
--   ForeverAuras.Import 成功（弹出导入窗口 / 战斗后延迟导入）时返回 nil 且无错误串；
--                       失败时返回 nil, err 或 false, err
local function ImportOk(ok, err)
    return ok or (ok == nil and err == nil)
end

function WAImporter:ImportAura(aura)
    local importer, name = self:GetImporter()
    if not importer then
        self:ShowMessage("未检测到 WeakAuras / ForeverAuras 插件", "ffff4444")
        return
    end

    local ok, err = importer.Import(aura.string)
    if ImportOk(ok, err) then
        self:ShowMessage(name .. " 导入请求已发送: " .. aura.name)
    else
        self:ShowMessage(name .. " 导入失败: " .. tostring(err or "未知错误"), "ffff4444")
    end
end

function WAImporter:TestAura()
    local stringData = self.stringEditBox:GetText()
    if not stringData or stringData == "" then
        self:ShowMessage("请输入WA字符串")
        return
    end

    local importer, name = self:GetImporter()
    if not importer then
        self:ShowMessage("未检测到 WeakAuras / ForeverAuras 插件", "ffff4444")
        return
    end

    local ok, err = importer.Import(stringData)
    if ImportOk(ok, err) then
        self:ShowMessage(name .. " 测试导入请求已发送")
    else
        self:ShowMessage(name .. " 测试失败: " .. tostring(err or "未知错误"), "ffff4444")
    end
end

function WAImporter:PasteWAString()
    local text = ""
    local editBox = self.stringEditBox
    if editBox then
        editBox:SetFocus()
        editBox:HighlightText()
    end

    self:ShowMessage("请使用 Ctrl+V 贴WA字符串")
end

function WAImporter:ShowMessage(msg, color)
    local c = color or "ff00ff00"
    DEFAULT_CHAT_FRAME:AddMessage("|c" .. c .. "BGLiteWAImporter:|r " .. msg)
end
