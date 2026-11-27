-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderGridSkillEnhance : XUiNode
---@field RImgSkillIcon UnityEngine.UI.RawImage
---@field RImgLockSkillIcon UnityEngine.UI.RawImage
---@field PanelLock UnityEngine.RectTransform
---@field Activated UnityEngine.RectTransform
---@field GridSkillLevel UnityEngine.RectTransform
---@field ImgSkillLevel UnityEngine.UI.Image
---@field GridLockSkillLevel UnityEngine.RectTransform
---@field ImgLockSkillLevel UnityEngine.UI.Image
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderGridSkillEnhance = XClass(XUiNode, "XUiHaru2CommanderGridSkillEnhance")

function XUiHaru2CommanderGridSkillEnhance:OnStart()
end

function XUiHaru2CommanderGridSkillEnhance:OnEnable()
end

function XUiHaru2CommanderGridSkillEnhance:OnDisable()
end

function XUiHaru2CommanderGridSkillEnhance:OnDestroy()
end

---@param icon string 技能图标
---@param state number|nil 加成技三态 XEnumConst.Commander.BonusSkillState（主动技为nil）
---@param stage number|nil 阶级（角标贴图按阶级读Const表，0/空隐藏角标）
function XUiHaru2CommanderGridSkillEnhance:Refresh(icon, state, stage)
    local isLocked = state == XEnumConst.Commander.BonusSkillState.Locked

    -- 双形态根节点切换：Activated=常态（含可激活/已激活），PanelLock=锁定
    self.Activated.gameObject:SetActiveEx(not isLocked)
    self.PanelLock.gameObject:SetActiveEx(isLocked)

    if not string.IsNilOrEmpty(icon) then
        if isLocked then
            self.RImgLockSkillIcon:SetImage(icon)
        else
            self.RImgSkillIcon:SetImage(icon)
        end
    end

    -- 罗马角标：双形态各有一套，按当前形态显示；0阶/主动技隐藏
    stage = stage or 0
    self.GridSkillLevel.gameObject:SetActiveEx(not isLocked and stage > 0)
    self.GridLockSkillLevel.gameObject:SetActiveEx(isLocked and stage > 0)

    if stage > 0 then
        local levelIcon = self._Control:GetBonusSkillStageIcon(stage)

        if not string.IsNilOrEmpty(levelIcon) then
            -- 未配置时保持预制体默认图
            if isLocked then
                self.ImgLockSkillLevel:SetSprite(levelIcon)
            else
                self.ImgSkillLevel:SetSprite(levelIcon)
            end
        end
    end
end

return XUiHaru2CommanderGridSkillEnhance
