-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillEnhanceMainGridEnhance : XUiNode
---@field ImgHig UnityEngine.UI.Image
---@field RImgIconEnhanc UnityEngine.UI.RawImage
---@field ImgIconLv UnityEngine.UI.Image
---@field GridLv UnityEngine.RectTransform
---@field Tag UnityEngine.RectTransform
---@field Red UnityEngine.RectTransform
---@field BtnClick XUiComponent.XUiButtonExt
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillEnhanceMainGridEnhance = XClass(XUiNode, "XUiHaru2CommanderSkillEnhanceMainGridEnhance")

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:OnStart()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:OnEnable()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:OnDisable()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:OnDestroy()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:RegisterComponentListeners()
    self.BtnClick:AddEventListener(Handler(self, self.OnBtnClick))
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhance:OnBtnClick()
    self.Parent:OnGridBonusSkillClick(self._BonusEntity, self.Transform)
end

---@param bonusEntity XCommanderBonusSkillEntity 加成技实体
function XUiHaru2CommanderSkillEnhanceMainGridEnhance:Refresh(bonusEntity)
    if not bonusEntity then
        return
    end

    self._BonusEntity = bonusEntity

    local icon = bonusEntity:GetIcon()

    if not string.IsNilOrEmpty(icon) then
        self.RImgIconEnhanc:SetImage(icon)
    end

    local state = bonusEntity:GetState()

    -- 下级标签：下一级（当前等级+1）解锁的加成技都显示（Locked即未达等级，同级可能多个）
    self.Tag.gameObject:SetActiveEx(state == XEnumConst.Commander.BonusSkillState.Locked
            and bonusEntity:GetUnlockLevel() == self._Control:GetBaseLevel() + 1)

    -- 阶级角标贴图（配置表LevelIcon，未配置时保持预制体默认图）
    local levelIcon = bonusEntity:GetLevelIcon()

    if not string.IsNilOrEmpty(levelIcon) then
        self.ImgIconLv:SetSprite(levelIcon)
    end

    -- 可激活（等级已达未激活）时挂蓝点，并显示可激活特效
    self.Red.gameObject:SetActiveEx(state == XEnumConst.Commander.BonusSkillState.Unlockable)
    self.ImgHig.gameObject:SetActiveEx(state == XEnumConst.Commander.BonusSkillState.Unlockable)

    -- 未解锁（未达等级）：隐藏图标与GridLv；按钮Disable态（仅表现，点击仍触发弹窗），并显示解锁等级文本
    local isLocked = state == XEnumConst.Commander.BonusSkillState.Locked

    self.RImgIconEnhanc.gameObject:SetActiveEx(not isLocked)
    self.GridLv.gameObject:SetActiveEx(not isLocked)

    self.BtnClick:SetDisable(isLocked)

    if isLocked then
        self.BtnClick:SetNameByGroup(0, string.format("Lv.%d", bonusEntity:GetUnlockLevel()))
    end
end

return XUiHaru2CommanderSkillEnhanceMainGridEnhance
