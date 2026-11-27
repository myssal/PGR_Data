local XUiHaru2CommanderGridAttr = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridAttr")
local XUiHaru2CommanderBubblePositioner = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainBubblePartDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtPartTitle UnityEngine.UI.Text
---@field TxtLevelUpProgress UnityEngine.UI.Text
---@field PanelAttr UnityEngine.RectTransform
---@field GridAttr UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainBubblePartDetail = XClass(XUiNode, "XUiHaru2CommanderCultureMainBubblePartDetail")

function XUiHaru2CommanderCultureMainBubblePartDetail:InitChildUis()
    ---@type XUiHaru2CommanderGridAttr[]
    self._GridAttrs = {}
    self._GridSkills = {}
    self._GridSkillTemplate = self.PanelAttr:Find("GridSkill")

    if self._GridSkillTemplate then
        self._GridSkillTemplate.gameObject:SetActiveEx(false)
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
    if not self._GridSkillTemplate then
        return
    end

    local skillShowList = entity:GetSkillShowList(entity:GetLevel())
    local count = math.min(#skillShowList, 2)

    for i = 1, count do
        local grid = self._GridSkills[i]

        if not grid then
            local ui = i == 1 and self._GridSkillTemplate or XUiHelper.Instantiate(self._GridSkillTemplate, self.PanelAttr)

            grid = { Transform = ui, States = {}, Icons = {}, Names = {}, Values = {} }

            for _, stateName in ipairs({ "Normal", "Disable" }) do
                local state = ui:Find(stateName)

                grid.States[stateName] = state
                grid.Icons[stateName] = state:Find("GridSkill/RImgSkillIcon"):GetComponent(typeof(CS.UnityEngine.UI.RawImage))
                grid.Names[stateName] = state:Find("TxtSkillName"):GetComponent(typeof(CS.UnityEngine.UI.Text))
                grid.Values[stateName] = state:Find("TxtSkillValue"):GetComponent(typeof(CS.UnityEngine.UI.Text))
            end

            self._GridSkills[i] = grid
        end

        local skillShow = skillShowList[i]
        local activeState = skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked and "Normal" or "Disable"

        for stateName, state in pairs(grid.States) do
            state.gameObject:SetActiveEx(stateName == activeState)

            if not string.IsNilOrEmpty(skillShow.Icon) then
                grid.Icons[stateName]:SetImage(skillShow.Icon)
            end

            grid.Names[stateName].text = skillShow.Name
            grid.Values[stateName].text = skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked
                    and XUiHelper.GetText("CommanderBonusSkillActivated")
                    or XUiHelper.GetText("CommanderBonusSkillUnlockLevel", skillShow.UnlockLevel)
        end

        grid.Transform:SetAsLastSibling()
        grid.Transform.gameObject:SetActiveEx(true)
    end

    for i = count + 1, #self._GridSkills do
        self._GridSkills[i].Transform.gameObject:SetActiveEx(false)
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
