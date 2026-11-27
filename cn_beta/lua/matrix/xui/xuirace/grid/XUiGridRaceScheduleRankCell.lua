local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceScheduleRankCell : XUiNode
---@field BtnHead UnityEngine.RectTransform
---@field BtnTips XUiComponent.XUiButton
---@field Win UnityEngine.RectTransform
---@field Fail UnityEngine.RectTransform
---@field TxtRank1 UnityEngine.UI.Text
---@field TxtRank1Fail UnityEngine.UI.Text
---@field TxtRank2 UnityEngine.UI.Text
---@field TxtRank2Fail UnityEngine.UI.Text
---@field TxtTime1 UnityEngine.UI.Text
---@field TxtTime1Fail UnityEngine.UI.Text
---@field TxtTime2 UnityEngine.UI.Text
---@field TxtTime2Fail UnityEngine.UI.Text
---@field TxtTime3 UnityEngine.UI.Text
---@field TxtTime3Fail UnityEngine.UI.Text
---@field TxtPoint UnityEngine.UI.Text
---@field TxtPointFail UnityEngine.UI.Text
---@field PanelWin UnityEngine.RectTransform
---@field PanelFail UnityEngine.RectTransform
---@field TxtWin1 UnityEngine.RectTransform
---@field TxtWin2 UnityEngine.UI.Text
---@field ImgNormalBg UnityEngine.RectTransform
---@field UiRaceCourseHead UnityEngine.RectTransform
---@field TxtName UnityEngine.UI.Text
---@field TxtNameFail UnityEngine.UI.Text
---@field RankBg01 UnityEngine.RectTransform
---@field RankBg02 UnityEngine.RectTransform
---@field RankBg03 UnityEngine.RectTransform
---@field RankBg04 UnityEngine.RectTransform
---@field ImgRank UnityEngine.UI.Image
---@field ImgRankFail UnityEngine.UI.Image
-- ======== AUTO FIELDS END ========
---@field Parent XUiPanelRaceScheduleRank
---@field _Control XRaceControl
---@field private _Head XUiGridRaceScheduleHead|nil 角色头像子节点
---@field private _Index number 当前排名序号
---@field private _RoleId number 当前角色Id
---@field private _IsUp boolean 是否晋级
---@field private _IsDown boolean 是否淘汰
---@field private _IsGridEnableReset boolean|nil 入场动画是否已恢复到末态
local XUiGridRaceScheduleRankCell = XClass(XUiNode, "XUiGridRaceScheduleRankCell")

local Empty = "/"
local TopRankCount = 3
local CommonRankBackgroundIndex = TopRankCount + 1
local RankNumberConfigKey = "RankNumIcon"
local GridEnableAnimName = "GridEnable"

function XUiGridRaceScheduleRankCell:OnStart()
    if not XTool.UObjIsNil(self.UiRaceCourseHead) then
        self._Head = XUiGridRaceScheduleHead.New(self.UiRaceCourseHead, self, false, false)
    end
    if not XTool.UObjIsNil(self.BtnHead) then
        XUiHelper.RegisterClickEvent(self, self.BtnHead, self.OnBtnHeadClick)
    end
    self.BtnTips.CallBack = handler(self, self.OnBtnTipsClick)
end

function XUiGridRaceScheduleRankCell:OnDisable()
    self:ResetGridEnableAnimation()
end

---@param data XRacePointsRaceData
function XUiGridRaceScheduleRankCell:SetPointsRaceData(index, roleId, data, isShowTime, isShowBtnTip)
    local rankData = data:GetRoleRankData(roleId)
    self._Index = index
    self._RoleId = roleId
    self._IsUp = data:IsRoleUp(roleId)
    self._IsDown = data:IsRoleDown(roleId)

    local rank1 = Empty
    local rank2 = Empty
    local time1 = Empty
    local time2 = Empty
    local point = Empty

    if rankData then
        rank1 = data:GetInRoleRank(roleId, 1) or Empty
        rank2 = data:GetInRoleRank(roleId, 2) or Empty
        time1 = self._Control:GetPassTimeStr(data:GetRoleTime(roleId, 1)) or Empty
        time2 = self._Control:GetPassTimeStr(data:GetRoleTime(roleId, 2)) or Empty
        point = data:GetRoleTotalPoint(roleId) or Empty
    end

    self.TxtRank1.text = rank1
    self.TxtRank1Fail.text = rank1
    self.TxtRank2.text = rank2
    self.TxtRank2Fail.text = rank2
    self.TxtTime1.text = time1
    self.TxtTime1Fail.text = time1
    self.TxtTime2.text = time2
    self.TxtTime2Fail.text = time2
    self.TxtPoint.text = point
    self.TxtPointFail.text = point

    self:ShowRankIndex()
    self:ShowRole()
    self:ShowResult()
    self:ShowNode(true, isShowTime, isShowBtnTip)
end

---@param data XRaceEliminatorData
function XUiGridRaceScheduleRankCell:SetEliminatorData(index, roleId, data)
    self._Index = index
    self._RoleId = roleId
    self._IsUp = data:IsRoleUp(roleId)
    self._IsDown = data:IsRoleDown(roleId)

    local time3 = self._Control:GetPassTimeStr(data:GetRolePassTime(roleId)) or Empty
    self.TxtTime3.text = time3
    self.TxtTime3Fail.text = time3

    self:ShowRankIndex()
    self:ShowRole()
    self:ShowResult(data:IsFinal())
    self:ShowNode(false)
end

--region 排名数字与底图

function XUiGridRaceScheduleRankCell:ShowRankIndex()
    local rank = self._Index
    local isValidRank = type(rank) == "number" and rank > 0 and rank < math.huge and rank == math.floor(rank)
    local isDown = self._IsDown == true
    if not XTool.UObjIsNil(self.ImgRank) then
        self.ImgRank.gameObject:SetActiveEx(isValidRank and not isDown)
    end
    if not XTool.UObjIsNil(self.ImgRankFail) then
        self.ImgRankFail.gameObject:SetActiveEx(isValidRank and isDown)
    end

    local backgrounds = { self.RankBg01, self.RankBg02, self.RankBg03, self.RankBg04 }
    local backgroundIndex
    if isValidRank and not isDown then
        backgroundIndex = rank <= TopRankCount and rank or CommonRankBackgroundIndex
    end
    --固定遍历四个位置，缺少中间底图也不影响后面的显隐刷新。
    for index = 1, CommonRankBackgroundIndex do
        local background = backgrounds[index]
        if not XTool.UObjIsNil(background) then
            background.gameObject:SetActiveEx(index == backgroundIndex)
        end
    end

    if not isValidRank then
        return
    end
    local image
    if isDown then
        image = self.ImgRankFail
    else
        image = self.ImgRank
    end
    if not XTool.UObjIsNil(image) then
        image:SetSprite(self._Control:GetClientConfig(RankNumberConfigKey, rank))
    end
end

--endregion 排名数字与底图

function XUiGridRaceScheduleRankCell:ShowRole()
    local config
    if XTool.IsNumberValid(self._RoleId) then
        config = self._Control:GetRaceCharacterById(self._RoleId)
    end
    local name = config and config.Name or ""
    if not XTool.UObjIsNil(self.TxtName) then
        self.TxtName.text = name
    end
    if not XTool.UObjIsNil(self.TxtNameFail) then
        self.TxtNameFail.text = name
    end
    if self._Head then
        self._Head:SetRoleId(self._RoleId)
    end
end

function XUiGridRaceScheduleRankCell:ShowResult(isFinal)
    self.PanelWin.gameObject:SetActiveEx(not self._IsDown)
    self.PanelFail.gameObject:SetActiveEx(self._IsDown)
    self.Win.gameObject:SetActiveEx(self._IsUp)
    self.Fail.gameObject:SetActiveEx(self._IsDown and not isFinal)
    self.TxtWin1.gameObject:SetActiveEx(self._IsUp and not isFinal)
    if not XTool.UObjIsNil(self.TxtWin2) then
        self.TxtWin2.gameObject:SetActiveEx(self._IsUp and isFinal)
    end
end

function XUiGridRaceScheduleRankCell:ShowNode(isPointRace, isShowTime, isShowBtnTip)
    local isShowRank = isPointRace and not isShowTime
    local isShowPointRaceTime = isPointRace and isShowTime
    self.TxtRank1.gameObject:SetActiveEx(isShowRank)
    self.TxtRank1Fail.gameObject:SetActiveEx(isShowRank)
    self.TxtRank2.gameObject:SetActiveEx(isShowRank)
    self.TxtRank2Fail.gameObject:SetActiveEx(isShowRank)
    self.TxtTime1.gameObject:SetActiveEx(isShowPointRaceTime)
    self.TxtTime1Fail.gameObject:SetActiveEx(isShowPointRaceTime)
    self.TxtTime2.gameObject:SetActiveEx(isShowPointRaceTime)
    self.TxtTime2Fail.gameObject:SetActiveEx(isShowPointRaceTime)
    self.TxtTime3.gameObject:SetActiveEx(not isPointRace)
    self.TxtTime3Fail.gameObject:SetActiveEx(not isPointRace)
    self.TxtPoint.gameObject:SetActiveEx(isPointRace)
    self.TxtPointFail.gameObject:SetActiveEx(isPointRace)
    self.BtnTips.gameObject:SetActiveEx(isPointRace and isShowBtnTip)
end

function XUiGridRaceScheduleRankCell:OnBtnHeadClick()
    if not XTool.IsNumberValid(self._RoleId) or XTool.UObjIsNil(self.BtnHead) then
        return
    end
    XLuaUiManager.Open("UiRaceMemberDetail", self._RoleId, self.BtnHead.transform)
end

function XUiGridRaceScheduleRankCell:OnBtnTipsClick()
    self.Parent:ShowPointTip(self.BtnTips.transform)
end

--region 入场动效

---复位钩子：XUiStaggerInvoker 叫号前自动调用，采样并停在第 0 帧置屏幕外初态
function XUiGridRaceScheduleRankCell:DoBeforeGridEnableAnimPlay()
    self:PlayAnimation(GridEnableAnimName)
    self:StopAnimation(GridEnableAnimName, true, true)
    self._IsGridEnableReset = false
end

---中断或隐藏时恢复到入场末态
function XUiGridRaceScheduleRankCell:ResetGridEnableAnimation()
    if self._IsGridEnableReset then
        return
    end
    self:StopAnimation(GridEnableAnimName, true, false)
    self:ForceSkipToEndAnimation(GridEnableAnimName)
    self._IsGridEnableReset = self.GameObject.activeInHierarchy
end

--endregion 入场动效

return XUiGridRaceScheduleRankCell
