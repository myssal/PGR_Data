-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceCharDetailView : XUiNode 角色详情内容视图（四维评级+技能+信号球；MemberDetail 弹框与 Predict 角色详情共用）
---@field UiRaceCourseHead UiObject 内嵌赛程头像格（XUiGridRaceScheduleHead：头像+队伍色边框+点击开选手详情）
---@field TxtName UnityEngine.UI.Text 角色名
---@field ImgSpeed UnityEngine.UI.Image 速度评级图
---@field ImgDrift UnityEngine.UI.Image 漂移评级图
---@field ImgAcc UnityEngine.UI.Image 加速评级图
---@field ImgLuck UnityEngine.UI.Image 运气评级图
---@field TxtSpeed UnityEngine.UI.Text 速度属性说明
---@field TxtDrift UnityEngine.UI.Text 漂移属性说明
---@field TxtAcc UnityEngine.UI.Text 加速属性说明
---@field TxtLuck UnityEngine.UI.Text 运气属性说明
---@field ImgSpeedProgress UnityEngine.UI.Image 速度评级进度条
---@field ImgDriftProgress UnityEngine.UI.Image 漂移评级进度条
---@field ImgAccProgress UnityEngine.UI.Image 加速评级进度条
---@field ImgLuckProgress UnityEngine.UI.Image 运气评级进度条
---@field TxtNormalName UnityEngine.UI.Text 普通技能名
---@field TxtNormalSkillDetail UnityEngine.UI.Text 普通技能描述
---@field TxtUltraName UnityEngine.UI.Text 大招名
---@field TxtUltraSkillDetail UnityEngine.UI.Text 大招描述
---@field RImgPoint UnityEngine.RectTransform 大招信号球模板（克隆体子节点：RImgPoint 头像+TxtTag 万能球标签）
-- ======== AUTO FIELDS END ========
---@field Parent UnityEngine.RectTransform|XLuaUi 宿主（弹框壳或页签壳）
---@field _Control XRaceControl
---@field private _MaxValue number 评级上限
local XUiRaceCharDetailView = XClass(XUiNode, "XUiRaceCharDetailView")

function XUiRaceCharDetailView:OnStart()
    self._MaxValue = self._Control:GetMaxCharacterGrade()

    --四维属性说明（静态多语言文案，初始化一次）
    self.TxtSpeed.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceSpeed"))
    self.TxtAcc.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceAcc"))
    self.TxtDrift.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceDrift"))
    self.TxtLuck.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceLuck"))

    --内嵌赛程头像格（头像+队伍色边框）；屏蔽点击覆盖默认开详情行为——弹框内点头像会递归开自己
    local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")
    --第三参 resetPosition=false：保持内嵌格摆位（不归零——弹窗内位置由 prefab 摆定）
    self._HeadCell = XUiGridRaceScheduleHead.New(self.UiRaceCourseHead, self, nil, nil, false)
    self._HeadCell:SetClickBtnCallBack(self, self._OnHeadCellClick)
end

--region ui event

---内嵌头像格点击（弹框内屏蔽：覆盖默认开详情防递归）
function XUiRaceCharDetailView:_OnHeadCellClick()
end

--endregion

--region 对外接口

---填充角色全部内容（头像格+四维评级+进度条+技能+信号球）
---@param roleId number
function XUiRaceCharDetailView:SetRoleId(roleId)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)

    self._HeadCell:SetRoleId(roleId)
    self.TxtName.text = roleCfg.Name
    --角色名按所属队红蓝染色（GetTeamColorByCharacterId 返回 Color 对象直赋）
    local teamColor = self._Control:GetTeamColorByCharacterId(roleId)
    self.TxtName.color = teamColor
    self.ImgSpeed:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowSpeed))
    self.ImgDrift:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowDrift))
    self.ImgAcc:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowAcc))
    self.ImgLuck:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowLuck))

    self.ImgSpeedProgress.fillAmount = self:_GetProgress(roleCfg.ShowSpeed)
    self.ImgDriftProgress.fillAmount = self:_GetProgress(roleCfg.ShowDrift)
    self.ImgAccProgress.fillAmount = self:_GetProgress(roleCfg.ShowAcc)
    self.ImgLuckProgress.fillAmount = self:_GetProgress(roleCfg.ShowLuck)

    self.TxtNormalName.gameObject:SetActiveEx(false)
    self.TxtNormalSkillDetail.gameObject:SetActiveEx(false)
    self.TxtNormalName.text = ""
    self.TxtNormalSkillDetail.text = ""
    if XTool.IsNumberValid(roleCfg.NormalSkill) then
        local normalSkill = self._Control:GetRaceCharacterSkillById(roleCfg.NormalSkill)
        if normalSkill then
            self.TxtNormalName.gameObject:SetActiveEx(true)
            self.TxtNormalSkillDetail.gameObject:SetActiveEx(true)
            self.TxtNormalName.text = normalSkill.Name
            self.TxtNormalSkillDetail.text = normalSkill.Desc
        end
    end

    self.TxtUltraName.gameObject:SetActiveEx(false)
    self.TxtUltraSkillDetail.gameObject:SetActiveEx(false)
    self.TxtUltraName.text = ""
    self.TxtUltraSkillDetail.text = ""
    local ultraSkill
    if XTool.IsNumberValid(roleCfg.UltraSkill) then
        ultraSkill = self._Control:GetRaceCharacterSkillById(roleCfg.UltraSkill)
        if ultraSkill then
            self.TxtUltraName.gameObject:SetActiveEx(true)
            self.TxtUltraSkillDetail.gameObject:SetActiveEx(true)
            self.TxtUltraName.text = ultraSkill.Name
            self.TxtUltraSkillDetail.text = ultraSkill.Desc
        end
    end

    --大招信号球（按消耗逐个克隆模板；0=万能球带标签）
    local balls = {}
    for ballType, ballCount in pairs(ultraSkill and ultraSkill.SignalBallCosts or table.empty) do
        if ballCount and ballCount > 0 then
            for _ = 1, ballCount do
                table.insert(balls, ballType)
            end
        end
    end
    local ultraBallType = XMVCA.XRace.Enum.SignalBallType.Ultra
    table.sort(balls, function(left, right)
        if left == ultraBallType then
            return false
        elseif right == ultraBallType then
            return true
        end
        return left < right
    end)
    local XUiRaceCharDetailBallCellView = require("XUi/XUiRace/MemberDetailPopup/XUiRaceCharDetailBallCellView")
    XUiHelper.RefreshCustomizedList(self.RImgPoint.transform.parent, self.RImgPoint, #balls, function(i, go)
        local cell = XUiRaceCharDetailBallCellView.New(go, self)
        cell:Update(balls[i])
    end)
end

--endregion

--region 私有

---评级数值→进度条填充比例
function XUiRaceCharDetailView:_GetProgress(value)
    if not value or value <= 0 or self._MaxValue <= 0 then
        return 0
    end
    return math.min(value / self._MaxValue, 1)
end

--endregion

return XUiRaceCharDetailView
