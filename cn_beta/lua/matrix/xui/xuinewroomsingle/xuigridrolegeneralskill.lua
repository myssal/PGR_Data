---@class XUiGridRoleGeneralSkill
local XUiGridRoleGeneralSkill = XClass(XUiNode, "XUiGridRoleGeneralSkill")

function XUiGridRoleGeneralSkill:Init(skillId, isActive)
    local generalSkillConfig = XMVCA.XCharacter:GetModelCharacterGeneralSkill()[skillId]
    if generalSkillConfig then
        self.RImgGeneralSkill.gameObject:SetActiveEx(isActive)
        self.RImgGeneralSkillNotActive.gameObject:SetActiveEx(not isActive)

        if isActive then
            self.RImgGeneralSkill:SetRawImage(generalSkillConfig.Icon)
        else
            self.RImgGeneralSkillNotActive:SetRawImage(generalSkillConfig.Icon)
        end
    end
end

return XUiGridRoleGeneralSkill
