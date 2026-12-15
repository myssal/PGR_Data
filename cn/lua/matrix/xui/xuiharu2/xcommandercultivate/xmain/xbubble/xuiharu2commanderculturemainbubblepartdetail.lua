local XUiHaru2CommanderGridAttr = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridAttr")
local XUiHaru2CommanderGridPartSkill = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridPartSkill")
local XUiHaru2CommanderBubblePositioner = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainBubblePartDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtPartTitle UnityEngine.UI.Text
---@field TxtLevelUpProgress UnityEngine.UI.Text
---@field PanelAttr UnityEngine.RectTransform
---@field GridAttr UnityEngine.RectTransform
---@field GridSkill UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainBubblePartDetail = XClass(XUiNode, "XUiHaru2CommanderCultureMainBubblePartDetail")

function XUiHaru2CommanderCultureMainBubblePartDetail:InitChildUis()
    ---@type XUiHaru2CommanderGridAttr[]
    self._GridAttrs = {}
    self._GridSkills = {}

    if self.GridSkill then
        self.GridSkill.gameObject:SetActiveEx(false)
    end
end

function XUiHaru2CommanderCultureMainBubblePartDetail:OnStart()
    self:InitChildUis()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderCultureMainBubblePartDetail:OnEnable()
end

function XUiHaru2CommanderCultureMainBubblePartDetail:OnDisable()
end

function XUiHaru2CommanderCultureMainBubblePartDetail:OnDestroy()
end

function XUiHaru2CommanderCultureMainBubblePartDetail:RegisterComponentListeners()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
end

function XUiHaru2CommanderCultureMainBubblePartDetail:OnBtnDetailCloseClick()
    self:Close()
end

---部件属性Tip
---@param entity XCommanderModuleEntity
function XUiHaru2CommanderCultureMainBubblePartDetail:Refresh(entity, anchorRect)
    if not entity then
        return
    end

    self.TxtPartTitle.text = entity:GetName()
    self.TxtLevelUpProgress.text = string.format("%d/%d", entity:GetLevel(), entity:GetMaxLevel())

    local bonusShowList = entity:GetBonusShowList(entity:GetLevel())

    if not XTool.IsTableEmpty(bonusShowList) then
        for i, bonusShow in ipairs(bonusShowList) do
            local grid = self._GridAttrs[i]

            if not grid then
                local ui = i == 1 and self.GridAttr or XUiHelper.Instantiate(self.GridAttr, self.PanelAttr)

                grid = XUiHaru2CommanderGridAttr.New(ui, self)
                self._GridAttrs[i] = grid
            end

            grid:Open()
            grid:Refresh(bonusShow.Name, bonusShow.Type, bonusShow.BaseValue + bonusShow.AddValue, bonusShow.AddValue)
        end

        for i = #bonusShowList + 1, #self._GridAttrs do
            self._GridAttrs[i]:Close()
        end
    else
        for _, grid in ipairs(self._GridAttrs) do
            grid:Close()
        end
    end

    self:RefreshSkills(entity)
    self:_RefreshPosition(anchorRect)
end

---部件技能列表，Normal/Disable复用预制锁态
---@param entity XCommanderModuleEntity
function XUiHaru2CommanderCultureMainBubblePartDetail:RefreshSkills(entity)
    if not self.GridSkill then
        return
    end

    local skillShowList = entity:GetSkillShowList(entity:GetLevel())
    local count = math.min(#skillShowList, 2)

    for i = 1, count do
        local grid = self._GridSkills[i]

        if not grid then
            local ui = i == 1 and self.GridSkill or XUiHelper.Instantiate(self.GridSkill, self.PanelAttr)

            grid = XUiHaru2CommanderGridPartSkill.New(ui, self)
            self._GridSkills[i] = grid
        end

        grid:Open()
        grid:Refresh(skillShowList[i])
    end

    for i = count + 1, #self._GridSkills do
        self._GridSkills[i]:Close()
    end
end

function XUiHaru2CommanderCultureMainBubblePartDetail:_RefreshPosition(anchorRect)
    if XTool.UObjIsNil(anchorRect) then
        return
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
    XUiHaru2CommanderBubblePositioner.RefreshPosition(self.Transform, anchorRect)
end

return XUiHaru2CommanderCultureMainBubblePartDetail
