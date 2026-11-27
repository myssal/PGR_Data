-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictTeamOptionCell : XUiNode 队伍选择格子（二期支持队伍投票）
---@field BtnSelf XUiComponent.XUiButtonExt 选中按钮（点击选择；选中态走按钮 Select 状态）
---@field TxtSupportRate UnityEngine.UI.Text 支持率
---@field TxtName UnityEngine.UI.Text 队伍名称
---@field RImgTeamIcon UnityEngine.UI.RawImage 队徽
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredictChooseOptionView
---@field _Control XRaceControl
---@field private _TeamId number|nil RaceTeam.Id（1蓝/2红）
---@field private _IsSelected boolean 选中态（XUiButton Select 状态驱动）
local XUiRacePredictTeamOptionCell = XClass(XUiNode, "XUiRacePredictTeamOptionCell")


function XUiRacePredictTeamOptionCell:OnStart()
    self.BtnSelf:AddLuaEventListener(self._OnGridClick, self)
    --按钮初始态兜底：克隆体可能携带模板序列化/池化残留的 Press 态，显式归 Normal（选中随后经 _RefreshSelected 按 Model 复核）
    local XRaceUtil = require("XModule/XRace/XRaceUtil")
    XRaceUtil.SetBtnStatusPro(self.BtnSelf, XUiButtonState.Normal)
    --选中态初刷（读 Model，建格时已有选中则直接亮）
    self:_RefreshSelected()
end

function XUiRacePredictTeamOptionCell:OnEnable()
    self:_SetEvent(true)
end

function XUiRacePredictTeamOptionCell:OnDisable()
    self:_SetEvent(false)
end

---region ui event

---点击格子：调 PredictControl 写入（TrySelectOption）→ 派发 View 层 UI 事件，各视图（含各格）监听读 Model 刷选中
---同值点击不派发（选中恒定不取消；按钮若为 Toggle 自翻转了状态则读 Model 复核拉回）
function XUiRacePredictTeamOptionCell:_OnGridClick()
    if not self._TeamId then
        return
    end
    local predictControl = self._Control:GetPredictControl()
    if predictControl:TrySelectOption(self._TeamId) then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._TeamId)
    else
        self:_RefreshSelected()
    end
end

---endregion

---region event

---事件增删统一收口（A17）：监听候选选项选中事件刷自己的选中态
---@param flag boolean
function XUiRacePredictTeamOptionCell:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED
    if flag then
        self:AddUIEventListener(eventId, self._OnOptionSelectionChanged, self)
    else
        self:RemoveUIEventListener(eventId, self._OnOptionSelectionChanged, self)
    end
end

---候选选项选中写入完成通知：读 Model 刷新自己的选中态（各格只亮自己）
function XUiRacePredictTeamOptionCell:_OnOptionSelectionChanged()
    self:_RefreshSelected()
end

---endregion

--region 外部接口

---填充队伍数据（队名/队徽/支持率）
---@param teamId number RaceTeam.Id
function XUiRacePredictTeamOptionCell:SetTeamId(teamId)
    self._TeamId = teamId
    --队伍表在 ConfigControl（经根 Control 链式取，A16）
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamById(teamId)
    if not teamCfg then
        XLog.Error("XUiRacePredictTeamOptionCell:SetTeamId 队伍配置缺失 Id=" .. tostring(teamId))
        return
    end
    self.TxtName.text = teamCfg.Name
    -- self.RImgTeamIcon:SetRawImage(teamCfg.Icon)

    local rate = self._Control:GetPredictControl():GetCurGuessVotingRate(teamId)
    if XTool.IsNumberValid(rate) then
        self.TxtSupportRate.text = string.format("%s%%", rate)
    else
        self.TxtSupportRate.text = "-%"
    end
    --数据更新后选中态按 Model 复核（换绑队伍/换题时勾不残留）
    self:_RefreshSelected()
end

---@return number|nil
function XUiRacePredictTeamOptionCell:GetTeamId()
    return self._TeamId
end

---选中态（XUiButton Select 状态驱动，经模块 util；选中视觉=按钮 State 换 Sprite）
---@param isSelected boolean
function XUiRacePredictTeamOptionCell:SetSelected(isSelected)
    self._IsSelected = isSelected
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnSelf, isSelected and XUiButtonState.Select or XUiButtonState.Normal)
end

---endregion

---region 私有

---读 Model 刷新选中态（无数据格不亮，防 nil==nil 误判）
function XUiRacePredictTeamOptionCell:_RefreshSelected()
    self:SetSelected(self._TeamId ~= nil and select(3, self._Control:GetPredictControl():GetCurSelection()) == self._TeamId)
end

---endregion

return XUiRacePredictTeamOptionCell
