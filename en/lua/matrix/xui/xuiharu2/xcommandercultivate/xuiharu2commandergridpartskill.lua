-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderGridPartSkill : XUiNode
---@field Normal UnityEngine.RectTransform
---@field Disable UnityEngine.RectTransform
---@field RImgSkillIconNormal UnityEngine.UI.RawImage
---@field TxtSkillNameNormal UnityEngine.UI.Text
---@field TxtSkillValueNormal UnityEngine.UI.Text
---@field RImgSkillIconLock UnityEngine.UI.RawImage
---@field TxtSkillNameLock UnityEngine.UI.Text
---@field TxtSkillValueLock UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderGridPartSkill = XClass(XUiNode, "XUiHaru2CommanderGridPartSkill")

function XUiHaru2CommanderGridPartSkill:OnStart()
end

function XUiHaru2CommanderGridPartSkill:OnEnable()
end

function XUiHaru2CommanderGridPartSkill:OnDisable()
end

function XUiHaru2CommanderGridPartSkill:OnDestroy()
end

---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderGridPartSkill:Refresh(skillShow)
    if not skillShow then
        return
    end

    local isUnlocked = skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked

    self.Normal.gameObject:SetActiveEx(isUnlocked)
    self.Disable.gameObject:SetActiveEx(not isUnlocked)

    if not string.IsNilOrEmpty(skillShow.Icon) then
        self.RImgSkillIconNormal:SetImage(skillShow.Icon)
        self.RImgSkillIconLock:SetImage(skillShow.Icon)
    end

    local value = isUnlocked and XUiHelper.GetText("CommanderBonusSkillActivated")
            or XUiHelper.GetText("CommanderPeakSkillUnlockLevel", skillShow.UnlockLevel)
    self.TxtSkillNameNormal.text = skillShow.Name
    self.TxtSkillNameLock.text = skillShow.Name
    self.TxtSkillValueNormal.text = value
    self.TxtSkillValueLock.text = value
    self.Transform:SetAsLastSibling()
end

return XUiHaru2CommanderGridPartSkill
