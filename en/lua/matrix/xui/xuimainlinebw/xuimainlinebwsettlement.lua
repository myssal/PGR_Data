local XUiGridMainLineBWSettlement = require("XUi/XUiMainLineBW/XUiGridMainLineBWSettlement")

---@class XUiMainLineBWSettlement : XBigWorldUi
---@field private _Control XMainLineBWControl
---@field private _SettlementStageIds number[]
---@field private _UnderwayStageId number
---@field private _StageGrids XUiGridMainLineBWSettlement[]
---@field private _IsFinished boolean
local XUiMainLineBWSettlement = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSettlement")

function XUiMainLineBWSettlement:OnAwake()
    self._SettlementStageIds = {}
    self._UnderwayStageId = 0
    self._StageGrids = {}
    self._IsFinished = false
    self:RegisterUiEvents()
end

---@param winData { SettlementStageIds: number[], UnderwayStageId: number|nil }
function XUiMainLineBWSettlement:OnStart(winData)
    assert(winData and winData.SettlementStageIds and #winData.SettlementStageIds > 0, "UiMainLineBWSettlement缺少有效的SettlementStageIds")

    self._SettlementStageIds = winData.SettlementStageIds
    self._UnderwayStageId = winData.UnderwayStageId or 0
    self._IsFinished = false
end

function XUiMainLineBWSettlement:OnEnable()
    self:Refresh()
end

function XUiMainLineBWSettlement:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnLeave, self.OnBtnLeaveClick)
end

---锁定本次结算退出，在黑幕覆盖后结束战斗。
function XUiMainLineBWSettlement:OnBtnLeaveClick()
    if self._IsFinished then
        return
    end

    self._IsFinished = true
    XMVCA.XBigWorldGamePlay:ExitWorld(nil, true)
end

function XUiMainLineBWSettlement:Refresh()
    self:RefreshInfo()
    self:RefreshStages()
end

---刷新最后一个通关关卡的公共结算信息。
function XUiMainLineBWSettlement:RefreshInfo()
    local latestStageId = self._SettlementStageIds[#self._SettlementStageIds]
    local mainId = self._Control.StageControl:GetStageMainId(latestStageId)
    local mainConfig = self._Control.ChapterControl:GetMainConfig(mainId)
    local settlementBg = mainConfig.SettlementBg

    -- 章节标题
    self.TxtStageName.text = mainConfig.Title .. "-" .. mainConfig.Name

    -- 章节结算背景图
    if not string.IsNilOrEmpty(settlementBg) then
        self.Bg:SetRawImage(settlementBg)
    end
end

---按通关顺序动态创建并刷新全部关卡结算。
function XUiMainLineBWSettlement:RefreshStages()
    XTool.UpdateDynamicItem(self._StageGrids, self._SettlementStageIds, self.GridStage, XUiGridMainLineBWSettlement, self)
end

---指定关卡是否为保存退出时的进行中关卡。
---@param stageId number
---@return boolean
function XUiMainLineBWSettlement:IsStageUnderway(stageId)
    return self._UnderwayStageId == stageId
end

return XUiMainLineBWSettlement
