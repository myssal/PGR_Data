-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderGridSpecialSkill : XUiNode
---@field TxtSkillName UnityEngine.UI.Text
---@field TxtSkillValue UnityEngine.UI.Text
---@field RImgSkillIcon UnityEngine.UI.RawImage
---@field BtnClick XUiComponent.XUiButton
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderGridSpecialSkill = XClass(XUiNode, "XUiHaru2CommanderGridSpecialSkill")

function XUiHaru2CommanderGridSpecialSkill:OnStart()
    self.BtnClick:AddEventListener(Handler(self, self.OnBtnClick))
end

function XUiHaru2CommanderGridSpecialSkill:OnEnable()
end

function XUiHaru2CommanderGridSpecialSkill:OnDisable()
end

function XUiHaru2CommanderGridSpecialSkill:OnDestroy()
end

function XUiHaru2CommanderGridSpecialSkill:OnBtnClick()
    if self._SkillShow then
        self.Parent:OnSpecialSkillClick(self._SkillShow, self.Transform)
    end
end

---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderGridSpecialSkill:Refresh(skillShow)
    if not skillShow then
        return
    end

    self._SkillShow = skillShow

    if not string.IsNilOrEmpty(skillShow.Icon) then
        self.RImgSkillIcon:SetImage(skillShow.Icon)
    end

    self.TxtSkillName.text = skillShow.Name
    self.TxtSkillValue.text = skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked
            and XUiHelper.GetText("CommanderBonusSkillActivated")
            or XUiHelper.GetText("CommanderPeakSkillUnlockLevel", skillShow.UnlockLevel)
end

return XUiHaru2CommanderGridSpecialSkill
