-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSettlementRankCellView : XUiNode 结算排行格（排名/头像/队伍染色/点击详情 + 积分赛/淘汰赛数值与状态组）
---@field ImgRank UnityEngine.UI.Image 名次图标
---@field ImgRankBg UnityEngine.UI.Image 名次底图
---@field RImgHead UnityEngine.UI.RawImage 选手头像
---@field ImgBg UnityEngine.UI.Image 队伍染色底板（红蓝）
---@field BtnHead XUiComponent.XUiButton 头像按钮（点击开选手详情Tip）
---@field WinTxtName UnityEngine.UI.Text 胜者名
---@field FailTxtName UnityEngine.UI.Text 败者名
---@field GoWinDetail UnityEngine.RectTransform 胜者详情容器
---@field GoFailDetail UnityEngine.RectTransform 败者详情容器
---@field TxtAdd1 UnityEngine.UI.Text 积分增加值1
---@field TxtAdd2 UnityEngine.UI.Text 积分增加值2
---@field TxtTotal1 UnityEngine.UI.Text 累计积分1
---@field TxtTotal2 UnityEngine.UI.Text 累计积分2
---@field TxtWinTime UnityEngine.UI.Text 通关时长1（淘汰赛）
---@field TxtFailTime UnityEngine.UI.Text 通关时长2（淘汰赛）
---@field Result UnityEngine.RectTransform 结果区
---@field Win UnityEngine.RectTransform 晋级标记
---@field Fail UnityEngine.RectTransform 淘汰标记
---@field Champion UnityEngine.RectTransform 冠军标记
---@field ImgWinBg01 UnityEngine.UI.Image 胜背景1
---@field ImgFailBg01 UnityEngine.UI.Image 败背景1
---@field ImgWinBgResult01 UnityEngine.UI.Image 胜结果背景
---@field ImgFailBgResult01 UnityEngine.UI.Image 败结果背景
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceFightSettlement
---@field _Control XRaceControl
---@field private _RoleId number|nil 当前绑定的角色Id
local XUiRaceFightSettlementRankCellView = XClass(XUiNode, "XUiRaceFightSettlementRankCellView")

function XUiRaceFightSettlementRankCellView:OnStart()
    --克隆格：OnStart 直接绑（A24 例外），roleId 经 Update 后设、点击时黑板取
    self.BtnHead:AddLuaEventListener(self._OnBtnHeadClick, self)
end

--region ui event

---点击头像：开选手详情Tip
function XUiRaceFightSettlementRankCellView:_OnBtnHeadClick()
    if self._RoleId then
        XLuaUiManager.Open("UiRaceMemberDetail", self._RoleId, self.BtnHead.transform)
    end
end

--endregion

--region 对外接口

---公共填充（纯展示：数据由宿主组装传入，Cell 不查表）
---@param index number 名次（1 起）
---@param mo table { RoleId, Name, Icon, TeamColor }
function XUiRaceFightSettlementRankCellView:Update(index, mo)
    self._RoleId = mo.RoleId
    self.ImgRank:SetSprite(self._Control:GetClientConfig("RankNumIcon", index))
    self.ImgRankBg:SetSprite(self._Control:GetConfigControl():GetFightRankBackground(index))
    self.WinTxtName.text = mo.Name
    self.FailTxtName.text = mo.Name
    self.RImgHead:SetRawImage(mo.Icon)
    if mo.TeamColor then
        self.ImgBg.color = mo.TeamColor
    end
end

---积分赛数值组（新增/累计积分，胜样式底）
---@param addPoint number 本场新增积分
---@param point number 上一场累计积分
function XUiRaceFightSettlementRankCellView:FillPoints(addPoint, point)
    self.TxtAdd1.gameObject:SetActiveEx(true)
    self.TxtAdd2.gameObject:SetActiveEx(true)
    self.TxtTotal1.gameObject:SetActiveEx(true)
    self.TxtTotal2.gameObject:SetActiveEx(true)
    self.TxtWinTime.gameObject:SetActiveEx(false)
    self.TxtFailTime.gameObject:SetActiveEx(false)
    self.TxtAdd1.text = string.format("+%s", addPoint)
    self.TxtAdd2.text = string.format("+%s", addPoint)
    self.TxtTotal1.text = point
    self.TxtTotal2.text = point
    self._IsEliminator = false
    self._ShowAddPoints = true
    self:ShowResultState(false, false, nil, false)
end

---淘汰赛数值组（通关时长）
---@param timeStr string 格式化时长
function XUiRaceFightSettlementRankCellView:FillEliminator(timeStr)
    self.TxtAdd1.gameObject:SetActiveEx(false)
    self.TxtAdd2.gameObject:SetActiveEx(false)
    self.TxtTotal1.gameObject:SetActiveEx(false)
    self.TxtTotal2.gameObject:SetActiveEx(false)
    self._IsEliminator = true
    self._ShowAddPoints = false
    self.TxtWinTime.gameObject:SetActiveEx(true)
    self.TxtFailTime.gameObject:SetActiveEx(false)
    self.TxtWinTime.text = timeStr
    self.TxtFailTime.text = timeStr
    self.Result.gameObject:SetActiveEx(true)
    self.ImgFailBg01.gameObject:SetActiveEx(false)
    self.ImgWinBg01.gameObject:SetActiveEx(false)
end

---结果状态组（晋级/淘汰/冠军；积分赛末轮与淘汰赛共用）
---@param isUp boolean 晋级
---@param isDown boolean 淘汰
---@param isChampion boolean|nil 冠军（仅淘汰赛决赛传，nil 走晋级/淘汰分支）
function XUiRaceFightSettlementRankCellView:ShowResultState(isUp, isDown, isChampion, showResult)
    self._ShowResult = showResult ~= false
    self._IsUp = isUp == true
    self._IsDown = isDown == true and not self._IsUp
    self._IsChampion = isChampion
    self:_ApplyDisplayState()
end

function XUiRaceFightSettlementRankCellView:_ApplyDisplayState()
    local showResult = self._ShowResult == true
    local useFail
    if self._IsChampion ~= nil then
        useFail = not self._IsChampion
    else
        useFail = self._IsDown == true
    end
    self.Result.gameObject:SetActiveEx(showResult)
    self.Win.gameObject:SetActiveEx(showResult and self._IsChampion == nil and self._IsUp)
    self.Fail.gameObject:SetActiveEx(showResult and self._IsChampion == nil and self._IsDown)
    self.Champion.gameObject:SetActiveEx(showResult and self._IsChampion == true)
    if useFail then
        self.GoWinDetail.gameObject:SetActiveEx(false)
        self.GoFailDetail.gameObject:SetActiveEx(true)
        self.WinTxtName.gameObject:SetActiveEx(false)
        self.FailTxtName.gameObject:SetActiveEx(true)
        self.TxtWinTime.gameObject:SetActiveEx(false)
        if self._IsEliminator then
            self.TxtFailTime.gameObject:SetActiveEx(true)
        else
            self.TxtFailTime.gameObject:SetActiveEx(false)
        end
    else
        self.GoWinDetail.gameObject:SetActiveEx(true)
        self.GoFailDetail.gameObject:SetActiveEx(false)
        self.WinTxtName.gameObject:SetActiveEx(true)
        self.FailTxtName.gameObject:SetActiveEx(false)
        self.TxtFailTime.gameObject:SetActiveEx(false)
        if self._IsEliminator then
            self.TxtWinTime.gameObject:SetActiveEx(true)
        else
            self.TxtWinTime.gameObject:SetActiveEx(false)
        end
    end
    self.TxtAdd1.gameObject:SetActiveEx(self._ShowAddPoints == true and not showResult)
    self.TxtAdd2.gameObject:SetActiveEx(self._ShowAddPoints == true and not showResult)
    self.ImgWinBgResult01.gameObject:SetActiveEx(showResult and not useFail)
    self.ImgFailBgResult01.gameObject:SetActiveEx(showResult and useFail)
    self.ImgWinBg01.gameObject:SetActiveEx(not showResult and not useFail)
    self.ImgFailBg01.gameObject:SetActiveEx(not showResult and useFail)
end

---积分赛排位变化重填（累计积分+末轮晋级淘汰）
---@param point number 累计积分
---@param isUp boolean 晋级
---@param isDown boolean 淘汰
---@param showPromotion boolean 是否展示当前场次晋级淘汰
function XUiRaceFightSettlementRankCellView:FillRankChange(point, isUp, isDown, showPromotion)
    self.TxtTotal1.text = point
    self.TxtTotal2.text = point
    self._IsEliminator = false
    self._ShowAddPoints = false
    self.TxtTotal1.gameObject:SetActiveEx(true)
    self.TxtTotal2.gameObject:SetActiveEx(true)
    self:ShowResultState(isUp, isDown, nil, showPromotion)
end

---错帧入场（点亮+播 Timeline；Timeline 节点返回宿主登记，Cell 不碰宿主状态）
---@return UnityEngine.RectTransform|nil Timeline 节点（可能不存在）
function XUiRaceFightSettlementRankCellView:PlayStaggerIn()
    self.GameObject:SetActiveEx(true)
    local gridDataEnable = self.Transform:FindTransform("GridDataEnable")
    if not XTool.UObjIsNil(gridDataEnable) then
        gridDataEnable:PlayTimelineAnimation(handler(self, self._OnStaggerInFinished))
    else
        self:_ApplyDisplayState()
    end
    return gridDataEnable
end

function XUiRaceFightSettlementRankCellView:_OnStaggerInFinished()
    if self:IsValid() then
        self:_ApplyDisplayState()
    end
end

--endregion

return XUiRaceFightSettlementRankCellView
