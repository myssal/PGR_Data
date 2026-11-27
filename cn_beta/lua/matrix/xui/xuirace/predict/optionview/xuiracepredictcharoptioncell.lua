-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictCharOptionCell : XUiNode 角色选择格子（扁平结构：头像/队伍色底图/支持率/按钮根下直挂）
---@field BtnCell XUiComponent.XUiButtonExt 选中按钮（点击选择；选中态走按钮 Select 状态）
---@field RImgHead UnityEngine.UI.RawImage 角色头像
---@field ImgBg01 UnityEngine.UI.Image 底图（用途待接）
---@field CharFightColorIcon UnityEngine.UI.Image 队伍色底图（红/蓝整图，取 RaceTeam.CharFightColorIcon）
---@field ImgBgS UnityEngine.UI.Image 选中态底图（同队伍色图）
---@field ImgBgP UnityEngine.UI.Image 按下态底图（同队伍色图）
---@field ImgBgN UnityEngine.UI.Image 常态底图（同队伍色图）
---@field ImgGoodIcon UnityEngine.UI.Image 好球图标（按所属队染红/蓝色号）
---@field TxtNum UnityEngine.UI.Text 支持率
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRacePredictChooseOptionView
---@field _Control XRaceControl
---@field private _RoleId number|nil
---@field private _IsSelected boolean 选中态（XUiButton Select 状态驱动）
local XUiRacePredictCharOptionCell = XClass(XUiNode, "XUiRacePredictCharOptionCell")


local Tween = {
    None = 0,
    Expand = 1,
    Storage = 2,
}

function XUiRacePredictCharOptionCell:OnStart()
    self._Storage = self.Transform:FindTransform("Storage")
    self._Expand = self.Transform:FindTransform("Expand")
    self._CurTween = Tween.None
    --选中按钮绑定（生命周期内；AddLuaEventListener 池化回调，随节点销毁自动回收）
    self.BtnCell:AddLuaEventListener(self._OnGridClick, self)
    --按钮初始态兜底：克隆体可能携带模板序列化/池化残留的 Press 态，显式归 Normal（选中随后经 _RefreshSelected 按 Model 复核）
    local XRaceUtil = require("XModule/XRace/XRaceUtil")
    XRaceUtil.SetBtnStatusPro(self.BtnCell, XUiButtonState.Normal)
    --选中态初刷（读 Model，建格时已有选中则直接亮）
    self:_RefreshSelected()
end

function XUiRacePredictCharOptionCell:OnEnable()
    self:_SetEvent(true)
end

function XUiRacePredictCharOptionCell:OnDisable()
    self:_SetEvent(false)
end

function XUiRacePredictCharOptionCell:OnDestroy()
    if not XTool.UObjIsNil(self._Storage) then
        self._Storage:StopTimelineAnimation()
    end
    if not XTool.UObjIsNil(self._Expand) then
        self._Expand:StopTimelineAnimation()
    end
end

---region ui event

---点击格子：调 PredictControl 写入（TrySelectOption）→ 派发 View 层 UI 事件，各视图（含各格）监听读 Model 刷选中
---同值点击不派发（选中恒定不取消；按钮若为 Toggle 自翻转了状态则读 Model 复核拉回）
function XUiRacePredictCharOptionCell:_OnGridClick()
    if not self._RoleId then
        return
    end
    local predictControl = self._Control:GetPredictControl()
    if predictControl:TrySelectOption(self._RoleId) then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._RoleId)
    else
        self:_RefreshSelected()
    end
end

---endregion

---region event

---事件增删统一收口（A17）：监听候选选项选中事件刷自己的选中态
---@param flag boolean
function XUiRacePredictCharOptionCell:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED
    if flag then
        self:AddUIEventListener(eventId, self._OnOptionSelectionChanged, self)
    else
        self:RemoveUIEventListener(eventId, self._OnOptionSelectionChanged, self)
    end
end

---候选选项选中写入完成通知：读 Model 刷新自己的选中态（各格只亮自己）
function XUiRacePredictCharOptionCell:_OnOptionSelectionChanged()
    self:_RefreshSelected()
end

---endregion

--region 外部接口

---填充角色数据（头像经内嵌赛程头像格/支持率）
---@param roleId number
function XUiRacePredictCharOptionCell:SetRoleId(roleId)
    self._RoleId = roleId

    --扁平结构直填：头像 + 队伍色底图（四张统一取所属队表的 CharFightColorIcon，不做染色）
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    if roleCfg then
        self.RImgHead:SetRawImage(roleCfg.Icon)
    end
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamByCharacterId(roleId)
    if teamCfg then
        self.ImgBgS:SetSprite(teamCfg.CharFightColorIcon)
        self.ImgBgP:SetSprite(teamCfg.CharFightColorIcon)
        self.ImgBgN:SetSprite(teamCfg.CharFightColorIcon)
    end
    --好球图标按所属队染红/蓝色号
    local goodColorHex = self._Control:GetTeamColorByCharacterId(roleId)
    if goodColorHex then
        self.ImgGoodIcon.color = goodColorHex
    end

    local rate = self._Control:GetPredictControl():GetCurGuessVotingRate(roleId)
    if XTool.IsNumberValid(rate) then
        self.TxtNum.text = string.format("%s%%", rate)
    else
        self.TxtNum.text = "-%"
    end
    --数据更新后选中态按 Model 复核（换绑角色/换题时勾不残留）
    self:_RefreshSelected()
end

---@return number|nil
function XUiRacePredictCharOptionCell:GetRoleId()
    return self._RoleId
end

---选中态（选中底图显隐 + XUiButton Select 状态双驱动）
---@param isSelected boolean
function XUiRacePredictCharOptionCell:SetSelected(isSelected)
    self._IsSelected = isSelected
    self.ImgBgS.gameObject:SetActiveEx(isSelected)
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnCell, isSelected and XUiButtonState.Select or XUiButtonState.Normal)
end

function XUiRacePredictCharOptionCell:PlayTween()
    if self._IsSelected then
        if self._CurTween ~= Tween.Expand then
            if not XTool.UObjIsNil(self._Expand) then
                self._Expand:PlayTimelineAnimation()
                self._CurTween = Tween.Expand
            end
        end
    else
        if self._CurTween ~= Tween.Storage then
            if not XTool.UObjIsNil(self._Storage) then
                self._Storage:PlayTimelineAnimation()
                self._CurTween = Tween.Storage
            end
        end
    end
end

---endregion

---region 私有

---读 Model 刷新选中态（无数据格不亮，防 nil==nil 误判）
function XUiRacePredictCharOptionCell:_RefreshSelected()
    self:SetSelected(self._RoleId ~= nil and select(3, self._Control:GetPredictControl():GetCurSelection()) == self._RoleId)
end

---endregion

return XUiRacePredictCharOptionCell
