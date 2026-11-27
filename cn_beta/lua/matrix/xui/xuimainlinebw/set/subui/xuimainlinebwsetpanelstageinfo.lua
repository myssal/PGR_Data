local XUiMainLineBWSetPanelOperation = require("XUi/XUiMainLineBW/Set/Panel/XUiMainLineBWSetPanelOperation")
local XUiMainLineBWSetPanelState = require("XUi/XUiMainLineBW/Set/Panel/XUiMainLineBWSetPanelState")
local XUiMainLineBWSetPanelAchievement = require("XUi/XUiMainLineBW/Set/Panel/XUiMainLineBWSetPanelAchievement")

---@class XUiMainLineBWSetPanelStageInfo : XBigWorldUi
---@field private _Control XMainLineBWControl
---@field private _Parent XUiMainLineBWSet
---@field private _StageId number 打开界面时的关卡Id
---@field private _TabButtons XUiComponent.XUiButton[] 按固定页签顺序保存的按钮，activeSelf 作为可见性依据
---@field private _OperationPanel XUiMainLineBWSetPanelOperation 操作说明子面板
---@field private _StatePanel XUiMainLineBWSetPanelState 状态总览子面板
---@field private _AchievementPanel XUiMainLineBWSetPanelAchievement 成就子面板
---@field BtnReset XUiComponent.XUiButton
---@field BtnSave XUiComponent.XUiButton 保存并退出
---@field BtnExit XUiComponent.XUiButton 木桩关和超难关直接退出
---@field TxtStage UnityEngine.UI.Text
---@field TabBtnGroup XUiButtonGroup
---@field BtnTabOperation XUiComponent.XUiButton 操作页签
---@field BtnTabState XUiComponent.XUiButton 状态总览页签
---@field BtnAchievement XUiComponent.XUiButton 成就页签
---@field PanelOperation UnityEngine.Component
---@field PanelState UnityEngine.Component
---@field PanelAchievement UnityEngine.Component
local XUiMainLineBWSetPanelStageInfo = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSetPanelStageInfo")

local Page = {
    Operation = 1,
    State = 2,
    Achievement = 3,
}

---初始化关卡状态、内容子面板和公共按钮。
function XUiMainLineBWSetPanelStageInfo:OnAwake()
    self._StageId = 0
    self._TabButtons = { self.BtnTabOperation, self.BtnTabState, self.BtnAchievement }
    self:InitPanels()
    self:InitComponents()
end

---创建前隐藏节点，避免 XUiNode 在关卡信息和全部面板就绪前触发生命周期。
function XUiMainLineBWSetPanelStageInfo:InitPanels()
    self.PanelOperation.gameObject:SetActiveEx(false)
    self.PanelState.gameObject:SetActiveEx(false)
    self.PanelAchievement.gameObject:SetActiveEx(false)
    self._OperationPanel = XUiMainLineBWSetPanelOperation.New(self.PanelOperation, self)
    self._StatePanel = XUiMainLineBWSetPanelState.New(self.PanelState, self)
    self._AchievementPanel = XUiMainLineBWSetPanelAchievement.New(self.PanelAchievement, self)
end

---注册重开、保存退出和直接退出按钮。
function XUiMainLineBWSetPanelStageInfo:InitComponents()
    self.BtnReset:AddEventListener(handler(self, self.OnBtnResetClick))
    self.BtnSave:AddEventListener(handler(self, self.OnBtnSaveClick))
    self.BtnExit:AddEventListener(handler(self, self.OnBtnExitClick))
end

---按当前关卡的操作说明配置及战中成就范围控制入口，保持三个页签索引固定。
function XUiMainLineBWSetPanelStageInfo:InitTabBtnGroup()
    local stageConfig = self._Control.StageControl:GetStageConfig(self._StageId)
    local hasAchievements = self._Control.StageControl:HasEffectiveAchievements(self._StageId)
    local showNpcSkillDisplay = stageConfig.IsShowNpcSkillDisplay
    self.BtnTabOperation.gameObject:SetActiveEx(showNpcSkillDisplay)
    self.BtnTabState.gameObject:SetActiveEx(true)
    self.BtnAchievement.gameObject:SetActiveEx(hasAchievements)
    local onTabClick = handler(self, self.OnTabBtnGroupClick)
    self.TabBtnGroup:Init(self._TabButtons, onTabClick)
end

---按操作说明、状态总览、成就的顺位选择首个可见页，状态页保证至少一个入口可用。
---@return number 固定页签索引
function XUiMainLineBWSetPanelStageInfo:GetFirstVisiblePageIndex()
    for index, button in ipairs(self._TabButtons) do
        if button.gameObject.activeSelf then
            return index
        end
    end
    error("UiMainLineBWSetPanelStageInfo缺少可见页签")
end

---供内容子面板查询打开设置时保存的关卡Id。
---@return number
function XUiMainLineBWSetPanelStageInfo:GetStageId()
    return self._StageId
end

---记录父设置界面和当前关卡，退出时不依赖被清理的运行期Id。
---@param parent XUiMainLineBWSet 父设置界面
function XUiMainLineBWSetPanelStageInfo:OnStart(parent)
    self._Parent = parent
    self._StageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()
    assert(XTool.IsNumberValid(self._StageId), "UiMainLineBWSetPanelStageInfo缺少有效的StageId")
    self:InitTabBtnGroup()
    self:Refresh()
end

---每次重新显示关卡信息时，按顺位打开首个可见页签。
function XUiMainLineBWSetPanelStageInfo:OnEnable()
    local defaultPageIndex = self:GetFirstVisiblePageIndex()
    self.TabBtnGroup:SelectIndex(defaultPageIndex)
end

---刷新关卡标题及当前关卡适用的重开和退出按钮。
function XUiMainLineBWSetPanelStageInfo:Refresh()
    self:RefreshStageTitle()
    self:RefreshResetButton()
    self:RefreshExitButtons()
end

---挑战章节直接显示关卡名称，其余章节使用多语言编号格式。
function XUiMainLineBWSetPanelStageInfo:RefreshStageTitle()
    local stageTitle = self._Control.StageControl:GetStageCurrentTitle(self._StageId)
    self.TxtStage.text = stageTitle
end

---木桩关隐藏重开按钮，其余关卡显示。
function XUiMainLineBWSetPanelStageInfo:RefreshResetButton()
    local isTrainingStage = self._Control.StageControl:IsTrainingStage(self._StageId)
    local showResetButton = not isTrainingStage
    self.BtnReset.gameObject:SetActiveEx(showResetButton)
end

---普通关卡保存退出，木桩关和超难关直接退出。
function XUiMainLineBWSetPanelStageInfo:RefreshExitButtons()
    local isDirectExitStage = self._Control.StageControl:IsDirectExitStage(self._StageId)
    self.BtnExit.gameObject:SetActiveEx(isDirectExitStage)
    self.BtnSave.gameObject:SetActiveEx(not isDirectExitStage)
end

---隐藏入口被程序选中时回到首个可见页，通过 XUiNode 配对执行面板显示和隐藏生命周期。
---@param index number 内部页签索引
function XUiMainLineBWSetPanelStageInfo:OnTabBtnGroupClick(index)
    local button = self._TabButtons[index]
    if not button.gameObject.activeSelf then
        local defaultPageIndex = self:GetFirstVisiblePageIndex()
        self.TabBtnGroup:SelectIndex(defaultPageIndex)
        return
    end
    local isOperationPage = index == Page.Operation
    local isStatePage = index == Page.State
    local isAchievementPage = index == Page.Achievement
    self._OperationPanel:SetVisible(isOperationPage)
    self._StatePanel:SetVisible(isStatePage)
    self._AchievementPanel:SetVisible(isAchievementPage)
end

---交由现有主线重开流程处理存档确认，确认后通过过渡黑幕重开。
function XUiMainLineBWSetPanelStageInfo:OnBtnResetClick()
    local gamePlayAgency = XMVCA.XMainLineBW:GetBigWorldGamePlayAgency()
    gamePlayAgency:RequestRestartStage(self._StageId, true)
end

---先关闭设置，再处理保存退出；无待结算时通过过渡黑幕退出。
function XUiMainLineBWSetPanelStageInfo:OnBtnSaveClick()
    local saveOption = XMVCA.XBigWorldInstance.LevelSaveOption.SaveExit
    local gamePlayAgency = XMVCA.XMainLineBW:GetBigWorldGamePlayAgency()
    XLuaUiManager.CloseWithCallback(self._Parent.Name, function()
        gamePlayAgency:RequestLeaveInstLevel(saveOption)
    end)
end

---先关闭设置，再通过过渡黑幕退出木桩关或超难关。
function XUiMainLineBWSetPanelStageInfo:OnBtnExitClick()
    XLuaUiManager.CloseWithCallback(self._Parent.Name, function()
        XMVCA.XBigWorldGamePlay:ExitWorld(nil, true)
    end)
end

return XUiMainLineBWSetPanelStageInfo
