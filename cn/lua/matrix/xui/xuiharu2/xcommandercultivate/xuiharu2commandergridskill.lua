-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderGridSkill : XUiNode
---@field RImgSkillIcon UnityEngine.UI.RawImage
---@field PanelLock UnityEngine.RectTransform
---@field GridSkillLevel UnityEngine.RectTransform
---@field ImgSkillLevel UnityEngine.UI.Image
---@field TagNext UnityEngine.RectTransform
---@field Red UnityEngine.RectTransform
---@field BtnClick XUiComponent.XUiButtonExt
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderGridSkill = XClass(XUiNode, "XUiHaru2CommanderGridSkill")

function XUiHaru2CommanderGridSkill:OnStart()
    self.BtnClick:AddEventListener(Handler(self, self.OnBtnClick))
end

function XUiHaru2CommanderGridSkill:OnEnable()
end

function XUiHaru2CommanderGridSkill:OnDisable()
end

function XUiHaru2CommanderGridSkill:OnDestroy()
end

---@param skillId number 技能id
---@param icon string 技能图标
---@param state number|nil 加成技三态 XEnumConst.Commander.BonusSkillState（主动技为nil）
---@param isNextTarget boolean|nil 是否下一个等级目标
---@param isSelect boolean|nil 是否选中
function XUiHaru2CommanderGridSkill:Refresh(skillId, icon, state, isNextTarget, isSelect)
    self._SkillId = skillId

    if not string.IsNilOrEmpty(icon) then
        self.RImgSkillIcon:SetImage(icon)
    end

    -- 加成技按三态显示，主动技按Condition显示锁
    local skillEntity = self._Control:GetSkillEntityById(skillId)
    local isLocked = state == XEnumConst.Commander.BonusSkillState.Locked
            or (skillEntity ~= nil and not skillEntity:IsUnlocked())
    self.PanelLock.gameObject:SetActiveEx(isLocked)
    self.BtnClick:SetDisable(isLocked)

    -- 下一个等级目标（特殊底板+下级标签）
    self.TagNext.gameObject:SetActiveEx(isNextTarget)

    -- 选中态
    -- self.ImgSelect.gameObject:SetActiveEx(isSelect)

    -- 阶级角标：有技能数据时显示，0阶同样读取对应图标
    local stage = 0

    if skillEntity then
        stage = skillEntity:GetActiveStage()
    end

    self.GridSkillLevel.gameObject:SetActiveEx(skillEntity ~= nil)

    if skillEntity then
        -- 阶级角标贴图（Const表按阶级配置，未配置时保持预制体默认图）
        local levelIcon = self._Control:GetBonusSkillStageIcon(stage)

        if not string.IsNilOrEmpty(levelIcon) then
            self.ImgSkillLevel:SetSprite(levelIcon)
        end
    end

    self.Red.gameObject:SetActiveEx(false)
end

---@param cb fun(skillId:number)
function XUiHaru2CommanderGridSkill:SetClickCallback(cb)
    self._ClickCb = cb
end

function XUiHaru2CommanderGridSkill:OnBtnClick()
    if self._ClickCb then
        self._ClickCb(self._SkillId)
    end
end

return XUiHaru2CommanderGridSkill
