--region 头衔详情声明

local XUiGridRaceNameplateDetailNameplateDetail = require("XUi/XUiRace/Grid/XUiGridRaceNameplateDetailNameplateDetail")
local XUiRaceNameplateDetailPositioner = require("XUi/XUiRace/NameplateDetail/XUiRaceNameplateDetailPositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiPanelRaceNameplateDetailPanelNameplateDetail : XUiNode
---@field PanelNameplateDetail UnityEngine.RectTransform
---@field GridNameplateDetail UnityEngine.RectTransform
---@field ScrollView UnityEngine.UI.ScrollRect
---@field ScrollViewRect UnityEngine.RectTransform
---@field Content XAutoLayoutGroup
---@field BtnToNameplate XUiComponent.XUiButton
---@field BtnCloseNameplateDetail XUiComponent.XUiButton
---@field BtnBack XUiComponent.XUiButton
-- ======== AUTO FIELDS END ========
---@field private _Grids XUiGridRaceNameplateDetailNameplateDetail[] 按显示顺序复用的头衔节点池，池内索引1为模板本体
---@field private _IsSelf boolean|nil 当前展示的是否为自己的头衔
---@field private _RaceTitle table|nil 当前展示的赛事头衔快照
---@field private _AnchorRect UnityEngine.RectTransform|nil 详情贴靠的锚点，由调用方传入
local XUiPanelRaceNameplateDetailPanelNameplateDetail = XClass(XUiNode, "XUiPanelRaceNameplateDetailPanelNameplateDetail")

---池内索引1固定为模板本体，不做克隆
local TemplateIndex = 1

--endregion 头衔详情声明

--region 生命周期

function XUiPanelRaceNameplateDetailPanelNameplateDetail:InitChildUis()
    --模板本体直接作为池内首项使用，数量不够时才克隆
    self.GridNameplateDetail.gameObject:SetActiveEx(false)
    self._Grids = {
        [TemplateIndex] = XUiGridRaceNameplateDetailNameplateDetail.New(self.GridNameplateDetail, self),
    }
end

function XUiPanelRaceNameplateDetailPanelNameplateDetail:OnStart()
    self:InitChildUis()
    self.BtnToNameplate:AddEventListener(handler(self, self.OnBtnToNameplateClick))
end

function XUiPanelRaceNameplateDetailPanelNameplateDetail:OnEnable()
    XMVCA.XRace:AddEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self._RefreshDetails, self)
end

function XUiPanelRaceNameplateDetailPanelNameplateDetail:OnDisable()
    XMVCA.XRace:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self._RefreshDetails, self)
    self._RaceTitle = nil
    self._IsSelf = nil
    self._AnchorRect = nil
end

function XUiPanelRaceNameplateDetailPanelNameplateDetail:OnDestroy()
    XMVCA.XRace:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self._RefreshDetails, self)
end

--endregion 生命周期

--region 头衔详情显示

---@param raceTitle table 该玩家当前佩戴的赛事头衔快照
---@param isSelf boolean 是否为自己的头衔
---@param anchorRect UnityEngine.RectTransform 详情贴靠的锚点
function XUiPanelRaceNameplateDetailPanelNameplateDetail:Refresh(raceTitle, isSelf, anchorRect)
    self._RaceTitle = raceTitle
    self._IsSelf = isSelf
    self._AnchorRect = anchorRect
    self.BtnToNameplate.gameObject:SetActiveEx(isSelf)
    self.ScrollView:StopMovement()
    self.ScrollView.verticalNormalizedPosition = 1
    self:_RefreshDetails()
    if self._RaceTitle then
        XMVCA.XRace:RequestChatRoundResults()
    end
end

function XUiPanelRaceNameplateDetailPanelNameplateDetail:_RefreshDetails()
    local details = XMVCA.XRace:ExGetChatNameplateDetails(self._RaceTitle)
    for index, detail in ipairs(details) do
        local grid = self:_GetOrCreateGrid(index)
        grid:Refresh(detail)
        grid:Open()
    end

    for index = #details + 1, #self._Grids do
        self._Grids[index]:Close()
    end

    self.Content:SetAllDirty()
    self:_RefreshScrollViewHeight(#details)
    self:_RefreshPosition()
end

---@param index number 节点池内的序号，从1开始
---@return XUiGridRaceNameplateDetailNameplateDetail
function XUiPanelRaceNameplateDetailPanelNameplateDetail:_GetOrCreateGrid(index)
    local grid = self._Grids[index]
    if grid then
        return grid
    end

    --克隆到Content下，由其XAutoLayoutGroup负责排版
    local uiObject = XUiHelper.Instantiate(self.GridNameplateDetail, self.Content.transform)
    grid = XUiGridRaceNameplateDetailNameplateDetail.New(uiObject, self)
    self._Grids[index] = grid
    return grid
end

---根据配置限制可见的完整条目数量及超出部分的高度
---@param detailCount number 当前详情数量
function XUiPanelRaceNameplateDetailPanelNameplateDetail:_RefreshScrollViewHeight(detailCount)
    local contentHeight = self.Content.rectTransform.rect.height
    local countLimit, extraHeight = XMVCA.XRace:GetChatNameplateDetailLimit()
    local height = contentHeight
    if countLimit and countLimit > 0 and countLimit == math.floor(countLimit)
        and extraHeight and extraHeight >= 0 and detailCount > countLimit then
        local padding = self.Content.Padding
        local limitHeight = padding.top + padding.bottom + self.Content.Spacing.y * (countLimit - 1)
        for index = 1, countLimit do
            limitHeight = limitHeight + self._Grids[index].Transform.rect.height
        end
        height = math.min(contentHeight, limitHeight + extraHeight)
    end
    self.ScrollViewRect:SetSizeWithCurrentAnchors(CS.UnityEngine.RectTransform.Axis.Vertical, height)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
end

---锚点失效说明触发源已隐藏，交由界面整体关闭
function XUiPanelRaceNameplateDetailPanelNameplateDetail:_RefreshPosition()
    local isPositioned = XUiRaceNameplateDetailPositioner.RefreshPosition(
        self.Transform, self._AnchorRect, self.ScrollViewRect)
    if not isPositioned then
        self.Parent:Close()
    end
end

---活动开放时关闭当前详情并跳转至赛事铭牌设置
function XUiPanelRaceNameplateDetailPanelNameplateDetail:OnBtnToNameplateClick()
    if not XMVCA.XRace:GetTitleActivityId() then
        XUiManager.TipText("CommonActivityNotStart")
        return
    end
    XLuaUiManager.PopThenOpen("UiPlayerPersonalizedSetting", XHeadPortraitConfigs.HeadType.PredictionNameplate)
end

--endregion 头衔详情显示

--region 模块导出

return XUiPanelRaceNameplateDetailPanelNameplateDetail

--endregion 模块导出
