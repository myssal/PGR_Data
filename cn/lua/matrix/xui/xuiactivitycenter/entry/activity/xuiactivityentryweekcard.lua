local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiSignWeekCardGridDay = require("XUi/XUiSignIn/XUiSignWeekCardGridDay")

---@class XUiActivityEntryWeekCard: XUiActivityEntryBase
---@field protected _Control
---@field Parent
---抄的老活动中心的，连prefab也是同一个。prefab还同时被弹窗使用，不能乱动。
local XUiActivityEntryWeekCard = XClass(XUiActivityEntryBase, "XUiActivityEntryWeekCard")

-- 轮次页签名的多语言 key，只有 One~Four，超出退化用序号
local ROUND_NAME_KEYS = { "One", "Two", "Three", "Four" }

--region 生命周期

function XUiActivityEntryWeekCard:OnInitExtra()
    self:_BindPanelRoundUi()
    self:_InitPanelState()
    self:_InitDayTemplates()
    self:_InitTabTemplates()

    if self.BtnHelp then
        self.BtnHelp:AddEventListener(handler(self, self._OnHelpClick))
    end
end

function XUiActivityEntryWeekCard:OnShowContent()
    XEventManager.AddEventListener(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_SING_IN_WEEK_CARD_GOT, self._OnWeekCardGot, self)
    self:OnRefreshExtra()
end

function XUiActivityEntryWeekCard:OnHideContent()
    self.Super.OnHideContent(self)
    self:_RemoveEvents()
end

function XUiActivityEntryWeekCard:OnDisposeExtra()
    self:_RemoveEvents()
    self:_ReleaseDayGrids(self._BigGrids)
    self:_ReleaseDayGrids(self._SmallGrids)
    self._BigGrids = nil
    self._SmallGrids = nil
    self._RoundButtons = nil
    self._WeekCardData = nil
    self._ClaimedDay = nil
end

function XUiActivityEntryWeekCard:_RemoveEvents()
    XEventManager.RemoveEventListener(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SING_IN_WEEK_CARD_GOT, self._OnWeekCardGot, self)
end

---格子已 UnBindParent，不归 Center 管，必须由 Entry 释放（否则定时器与节点泄漏）
---Release 只清引用不销毁节点，动态实例得先 Destroy，否则残留格子会留在界面上
function XUiActivityEntryWeekCard:_ReleaseDayGrids(grids)
    if not grids then
        return
    end
    for _, grid in ipairs(grids) do
        if grid.GameObject then
            CS.UnityEngine.Object.Destroy(grid.GameObject)
        end
        grid:Release()
    end
end

---周卡条件 CONDITION_PURCHASE_GET_WEEK_CARD 没声明 GetSubEvents，事件桥接不生效：
---今天领完后没人把节点标脏，只能由 Entry 主动重算，否则红点不会灭
function XUiActivityEntryWeekCard:OnRefreshExtraRedPoint()
    if not self.Config then return end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

--endregion

--region 刷新

function XUiActivityEntryWeekCard:OnRefreshExtra()
    if not self:IsValid() then return end

    local signInId = self:_GetSignInId()
    if XTool.IsNumberValid(signInId) then
        local signCfg = XSignInConfigs.GetSignInConfig(signInId)
        if signCfg and not string.IsNilOrEmpty(signCfg.FullScreenBg) then
            self:GetCommonComp("Bg"):SetFullScreenBg(signCfg.FullScreenBg)
        end
    end

    local data = self:_GetWeekCardData()
    self._WeekCardData = data

    if not data then
        self:_HideSignContent()
        return
    end

    if self.PanelSign then
        self.PanelSign.gameObject:SetActiveEx(true)
    end
    self:_RefreshRounds(data)
    self:_RefreshDayGrids(data)
    self:_RefreshComplete(data)
end

---未购买或卡已过期：PanelDayContent 是 PanelRound 的直接子节点，不在 PanelSign 下，得单独收
function XUiActivityEntryWeekCard:_HideSignContent()
    if self.PanelSign then
        self.PanelSign.gameObject:SetActiveEx(false)
    end
    self:_ReleaseDayGrids(self._BigGrids)
    self:_ReleaseDayGrids(self._SmallGrids)
    self._BigGrids = nil
    self._SmallGrids = nil
    self:_RefreshComplete(nil)
end

function XUiActivityEntryWeekCard:_RefreshRounds(data)
    local roundCount = data:GetRoundCount() or 0
    self._CurRound = self:_ClampRound(data:GetCurRound() or 1, roundCount)

    if not self.PanelTabContent then
        return
    end
    if roundCount <= 1 then
        self.PanelTabContent.gameObject:SetActiveEx(false)
        return
    end

    self.PanelTabContent.gameObject:SetActiveEx(true)
    self._RoundButtons = self._RoundButtons or {}
    local btnGroup = {}
    for i = 1, roundCount do
        local btn = self._RoundButtons[i]
        if not btn then
            local go = CS.UnityEngine.GameObject.Instantiate(self.BtnTab.gameObject, self.PanelTabContent.transform, false)
            btn = go.transform:GetComponent("XUiButton")
            self._RoundButtons[i] = btn
        end
        btn:SetName(self:_GetRoundName(i))
        btn.gameObject:SetActiveEx(true)
        btnGroup[i] = btn
    end

    for i = roundCount + 1, #self._RoundButtons do
        self._RoundButtons[i].gameObject:SetActiveEx(false)
    end

    self.PanelTabContent:Init(btnGroup, handler(self, self._OnRoundTabClick))
    self.PanelTabContent:SelectIndex(self._CurRound, false)
end

---GetCurRound 在 CurDay 为 0 时返回 0、奖励表为空时返回 nan，直接喂 SelectIndex 会在 C# 侧空引用
function XUiActivityEntryWeekCard:_ClampRound(round, roundCount)
    if type(round) ~= "number" or round ~= round then
        return 1
    end
    if roundCount <= 0 then
        return 1
    end
    return math.max(1, math.min(math.floor(round), roundCount))
end

---大/小两套模板按「是否好奖励」分流，各自独立计数，与旧界面顺序一致
function XUiActivityEntryWeekCard:_RefreshDayGrids(data)
    local rewardInfos = data:GetRewardInfos()
    if not self.PanelDayContent or XTool.IsTableEmpty(rewardInfos) then
        -- 奖励表为空（服务器漏字段）时 ipairs 会直接抛，先按无内容降级
        self:_ReleaseDayGrids(self._BigGrids)
        self:_ReleaseDayGrids(self._SmallGrids)
        self._BigGrids = nil
        self._SmallGrids = nil
        return
    end

    local round = self._CurRound or 1
    local curRound = data:GetCurRound()
    local curRoundDay = data:GetCurRoundDay()
    -- 今天这格没领到就重开一次触发领取；按 CurDay 记账，跨天自然失效
    local canClaim = not data:GetIsGotToday() and self._ClaimedDay ~= data:GetCurDay()

    self._BigGrids = self._BigGrids or {}
    self._SmallGrids = self._SmallGrids or {}

    local bigCount, smallCount = 0, 0
    for day, rewardId in ipairs(rewardInfos) do
        local isBetter = data:CheckIsBetterRewardByIndex(day)
        local grid
        if isBetter then
            bigCount = bigCount + 1
            grid = self:_EnsureDayGrid(self._BigGrids, bigCount, self.GridDayBig)
        else
            smallCount = smallCount + 1
            grid = self:_EnsureDayGrid(self._SmallGrids, smallCount, self.GridDaySmall)
        end
        if not grid then
            return
        end
        grid:Refresh(data, round, day, true, nil)
        grid.Transform:SetAsLastSibling()

        local isTodayCell = round == curRound and day == curRoundDay
        if canClaim and isTodayCell then
            self._ClaimedDay = data:GetCurDay()
            grid:Close()
        end
        -- 首次 Open 会走 OnEnable → AnimaStart，当天未领即发领取请求
        grid:Open()
    end

    for i = bigCount + 1, #self._BigGrids do
        self._BigGrids[i]:Close()
    end
    for i = smallCount + 1, #self._SmallGrids do
        self._SmallGrids[i]:Close()
    end
end

---@return XUiSignWeekCardGridDay|nil
function XUiActivityEntryWeekCard:_EnsureDayGrid(grids, index, template)
    local grid = grids[index]
    if grid then
        return grid
    end
    if not template then
        XLog.Error("[XUiActivityEntryWeekCard] prefab 缺少单日格子模板")
        return nil
    end

    local go = CS.UnityEngine.GameObject.Instantiate(template.gameObject, self.PanelDayContent.transform, false)
    grid = XUiSignWeekCardGridDay.New(go, self.RootUi)
    -- 不挂到 Center._ChildNodes：否则 Center 复显会重跑这些格子的 OnEnable → AnimaStart（对已销毁 GO 发领取）
    grid:UnBindParent()
    grids[index] = grid
    return grid
end

function XUiActivityEntryWeekCard:_RefreshComplete(data, playAnim)
    if not self.PanelComplete then
        return
    end

    local isGot = data ~= nil and data:GetIsGotToday()
    self.PanelComplete.gameObject:SetActiveEx(isGot)
    if isGot and playAnim and self.PanelCompleteEnable then
        self.PanelCompleteEnable:PlayTimelineAnimation()
    end
end

---领取由格子链路里的 SetWeekCardGotToday 派发，这里只补完成态与红点
function XUiActivityEntryWeekCard:_OnWeekCardGot()
    if not self:IsValid() then return end
    self:_RefreshComplete(self._WeekCardData, true)
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

--endregion

--region 交互

function XUiActivityEntryWeekCard:_OnRoundTabClick(index)
    local data = self._WeekCardData
    if not data then
        return
    end
    self._CurRound = self:_ClampRound(index, data:GetRoundCount() or 0)
    self:_RefreshDayGrids(data)
end

function XUiActivityEntryWeekCard:_OnHelpClick()
    local signCfg = XSignInConfigs.GetSignInConfig(self:_GetSignInId())
    if not signCfg or not signCfg.SubRoundId then
        return
    end

    local subRoundCfg = XSignInConfigs.GetSubRoundConfig(signCfg.SubRoundId[1])
    XUiManager.UiFubenDialogTip("", subRoundCfg and subRoundCfg.SubRoundDesc or "")
end

function XUiActivityEntryWeekCard:_GetRoundName(index)
    local nameKey = ROUND_NAME_KEYS[index]
    if not nameKey then
        return tostring(index)
    end
    return CS.XTextManager.GetText("WeekCardRoundName", CS.XTextManager.GetText(nameKey))
end

--endregion

--region 初始化

---XTool.InitUiObject 只读自身那层 UiObject，而 prefab 的绑定全在 PanelRound 上，这里手动接管
function XUiActivityEntryWeekCard:_BindPanelRoundUi()
    local panelRound = self.Transform:Find("PanelRound")
    if not panelRound then
        XLog.Error("[XUiActivityEntryWeekCard] prefab 缺少 PanelRound 节点")
        return
    end

    local uiObject = panelRound:GetComponent("UiObject")
    if uiObject then
        XTool.InitUiObjectByInstance(uiObject, self)
    end
end

---活动中心只做签到态：购买区永不显示（购买入口在商城），与福利页一致
function XUiActivityEntryWeekCard:_InitPanelState()
    if self.PanelBuy then
        self.PanelBuy.gameObject:SetActiveEx(false)
    end
    if self.PanelSign then
        self.PanelSign.gameObject:SetActiveEx(true)
    end
end

---模板必须保持 inactive：clone 若以激活态创建会在 InitNode 里自动 Open（此时 IsShow 还是 nil，
---AnimaStart 早退），此后显式 Open 成为 no-op，当日领取就永远不触发了
function XUiActivityEntryWeekCard:_InitDayTemplates()
    if self.GridDayBig then
        self.GridDayBig.gameObject:SetActiveEx(false)
    end
    if self.GridDaySmall then
        self.GridDaySmall.gameObject:SetActiveEx(false)
    end
end

---PanelTabContent 下原有子节点和 BtnTab 都只是模板，真页签按轮次克隆生成
function XUiActivityEntryWeekCard:_InitTabTemplates()
    if self.BtnTab then
        self.BtnTab.gameObject:SetActiveEx(false)
    end
    if not self.PanelTabContent then
        return
    end

    local content = self.PanelTabContent.transform
    for i = 0, content.childCount - 1 do
        content:GetChild(i).gameObject:SetActiveEx(false)
    end
end

function XUiActivityEntryWeekCard:_GetSignInId()
    return tonumber(self.Config.SubTableKey) or 0
end

---@return XPurchaseWeekCardData|nil
function XUiActivityEntryWeekCard:_GetWeekCardData()
    local signInId = self:_GetSignInId()
    if not XTool.IsNumberValid(signInId) then
        return nil
    end
    return XDataCenter.PurchaseManager.GetWeekCardDataBySignInId(signInId)
end

--endregion

return XUiActivityEntryWeekCard
