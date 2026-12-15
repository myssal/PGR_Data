-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictRoleSkillDetailView : XUiNode 角色详情基础信息面板（四维评级+技能+信号球，一期结构复用）
---@field ImgSpeed UnityEngine.UI.Image 速度评级图
---@field ImgAcc UnityEngine.UI.Image 加速评级图
---@field ImgDrift UnityEngine.UI.Image 漂移评级图
---@field ImgLuck UnityEngine.UI.Image 运气评级图
---@field ImgSpeedProgress UnityEngine.UI.Image 速度评级进度条
---@field ImgAccProgress UnityEngine.UI.Image 加速评级进度条
---@field ImgDriftProgress UnityEngine.UI.Image 漂移评级进度条
---@field ImgLuckProgress UnityEngine.UI.Image 运气评级进度条
---@field TxtSpeed UnityEngine.UI.Text 速度说明文案
---@field TxtAcc UnityEngine.UI.Text 加速说明文案
---@field TxtDrift UnityEngine.UI.Text 漂移说明文案
---@field TxtLuck UnityEngine.UI.Text 运气说明文案
---@field TxtRoleName UnityEngine.UI.Text 角色名
---@field TxtNormalName UnityEngine.UI.Text 普通技能名
---@field TxtNormalSkillDetail UnityEngine.UI.Text 普通技能描述
---@field TxtUltraName UnityEngine.UI.Text 大招名
---@field TxtUltraSkillDetail UnityEngine.UI.Text 大招描述
---@field RImgPoint UnityEngine.RectTransform 大招信号球模板（克隆体子节点：RImgHead 头像+TxtTag 万能球标签）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredictDetailInfoRootView
---@field _Control XRaceControl
local XUiRacePredictRoleSkillDetailView = XClass(XUiNode, "XUiRacePredictRoleSkillDetailView")

function XUiRacePredictRoleSkillDetailView:OnStart()
    --详情背景默认收起
    self.TxtSpeed.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceSpeed"))
    self.TxtAcc.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceAcc"))
    self.TxtDrift.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceDrift"))
    self.TxtLuck.text = XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("RaceLuck"))
end

function XUiRacePredictRoleSkillDetailView:ShowDetail(roleId)
    self._RoleId = roleId

    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    local maxValue = self._Control:GetMaxCharacterGrade()

    self.TxtRoleName.text = roleCfg.Name
    self.ImgSpeed:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowSpeed))
    self.ImgDrift:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowDrift))
    self.ImgAcc:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowAcc))
    self.ImgLuck:SetSprite(self._Control:GetCharacterGradeIcon(roleCfg.ShowLuck))
    self.ImgSpeedProgress.fillAmount = maxValue <= 0 and 0 or roleCfg.ShowSpeed / maxValue
    self.ImgAccProgress.fillAmount = maxValue <= 0 and 0 or roleCfg.ShowAcc / maxValue
    self.ImgDriftProgress.fillAmount = maxValue <= 0 and 0 or roleCfg.ShowDrift / maxValue
    self.ImgLuckProgress.fillAmount = maxValue <= 0 and 0 or roleCfg.ShowLuck / maxValue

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
    XUiHelper.RefreshCustomizedList(self.RImgPoint.parent, self.RImgPoint, #balls, function(i, go)
        local cell = XUiRaceCharDetailBallCellView.New(go, self)
        cell:Update(balls[i])
    end)
end

function XUiRacePredictRoleSkillDetailView:OnCloseDetail()
end

return XUiRacePredictRoleSkillDetailView
