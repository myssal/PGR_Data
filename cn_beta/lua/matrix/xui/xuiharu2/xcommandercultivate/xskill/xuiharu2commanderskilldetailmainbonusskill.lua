local XUiHaru2CommanderGridSkillEnhance = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridSkillEnhance")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillDetailMainBonusSkill : XUiNode
---@field TxtBonusSkillName UnityEngine.UI.Text
---@field TxtBonusSkillDesc UnityEngine.UI.Text
---@field GridActive UnityEngine.RectTransform
---@field PnlLock UnityEngine.RectTransform
---@field GridEnhance UnityEngine.RectTransform
---@field TxtLock UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillDetailMainBonusSkill = XClass(XUiNode, "XUiHaru2CommanderSkillDetailMainBonusSkill")

function XUiHaru2CommanderSkillDetailMainBonusSkill:OnStart()
    ---@type XUiHaru2CommanderGridSkillEnhance
    self._GridSkill = XUiHaru2CommanderGridSkillEnhance.New(self.GridEnhance, self)
end

function XUiHaru2CommanderSkillDetailMainBonusSkill:OnEnable()
end

function XUiHaru2CommanderSkillDetailMainBonusSkill:OnDisable()
end

function XUiHaru2CommanderSkillDetailMainBonusSkill:OnDestroy()
end

---@param entity XCommanderBonusSkillEntity
function XUiHaru2CommanderSkillDetailMainBonusSkill:Refresh(entity)
    if not entity then
        return
    end

    -- 图标节点复用强化格子：锁定/常态双形态 + 阶级罗马角标
    self._GridSkill:Refresh(entity:GetIcon(), entity:GetState(), entity:GetStage())

    self.TxtBonusSkillName.text = entity:GetName()
    self.TxtBonusSkillDesc.text = XUiHelper.ReplaceTextNewLine(entity:GetDesc())

    if entity:IsUnlocked() then
        self.GridActive.gameObject:SetActiveEx(true)
        self.PnlLock.gameObject:SetActiveEx(false)
    else
        self.GridActive.gameObject:SetActiveEx(false)
        self.PnlLock.gameObject:SetActiveEx(true)
        self.TxtLock.text = XUiHelper.GetText("CommanderBonusSkillUnlockLevel", entity:GetUnlockLevel())
    end
end

return XUiHaru2CommanderSkillDetailMainBonusSkill
