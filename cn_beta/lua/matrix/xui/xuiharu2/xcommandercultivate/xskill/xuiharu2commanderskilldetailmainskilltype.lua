-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillDetailMainSkillType : XUiNode
---@field ImgBg UnityEngine.UI.Image
---@field TxtSkillType UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillDetailMainSkillType = XClass(XUiNode, "XUiHaru2CommanderSkillDetailMainSkillType")

function XUiHaru2CommanderSkillDetailMainSkillType:OnStart()
end

function XUiHaru2CommanderSkillDetailMainSkillType:OnEnable()
end

function XUiHaru2CommanderSkillDetailMainSkillType:OnDisable()
end

function XUiHaru2CommanderSkillDetailMainSkillType:OnDestroy()
end

function XUiHaru2CommanderSkillDetailMainSkillType:Refresh(tag)
    self.TxtSkillType.text = tag
end

return XUiHaru2CommanderSkillDetailMainSkillType
