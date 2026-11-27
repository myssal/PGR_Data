local XUiGridRoleElement = require("XUi/XUiNewRoomSingle/XUiGridRoleElement")
local XUiGridRoleGeneralSkill = require("XUi/XUiNewRoomSingle/XUiGridRoleGeneralSkill")

--===============================XUiPanelRoleElementGeneralSkill==================================
---@class XUiPanelRoleElementGeneralSkill
---@field _usingQueue XQueue
---@field _generalSkillIconPool XObjectPool
local XUiPanelRoleElementGeneralSkill = XClass(XUiNode, 'XUiPanelRoleElementGeneralSkill')

function XUiPanelRoleElementGeneralSkill:OnStart(enableGeneralSkill)
    self._EnableGeneralSkill = enableGeneralSkill
    self._ElementGridList = {}
    for i = 1, 3 do
        local grid = XUiGridRoleElement.New(self["GridElement" .. i], self)
        grid:Close()
        self._ElementGridList[i] = grid
    end
    self.PanelGeneralSkillList.gameObject:SetActiveEx(false)
    self.GridGeneralSkill.gameObject:SetActiveEx(false)
    if not self._EnableGeneralSkill then return end
    self._usingQueue = XQueue.New()
    self._generalSkillIconPool = XObjectPool.New(function()
        local obj = CS.UnityEngine.GameObject.Instantiate(self.GridGeneralSkill, self.GridGeneralSkill.transform.parent)
        local grid = XUiGridRoleGeneralSkill.New(obj, self)
        return grid
    end)
end

-- 元素显示
function XUiPanelRoleElementGeneralSkill:RefreshElement(entityId, transformElement, isTransformed)
    isTransformed = isTransformed and XTool.IsNumberValid(transformElement)
    -- entityId可能是角色Id或机器人Id。查询全部元素时保留原始Id，判断出生元素时统一转成角色Id。
    local characterId = XRobotManager.GetCharacterId(entityId)
    local sourceElement = XMVCA.XCharacter:GetCharacterElement(characterId)
    local elementList = XMVCA.XCharacter:GetCharacterAllElement(entityId, true)
    local displayElementList = {}
    local displayElementIndex = {}

    for _, elementId in ipairs(elementList or {}) do
        local displayElementId = elementId
        local isTransformElement = isTransformed and elementId == sourceElement
        if isTransformElement then
            displayElementId = transformElement
        end

        local displayIndex = displayElementIndex[displayElementId]
        if displayIndex then
            -- 转换后与已有元素重复时只显示一个，并以转换态表现为准
            if isTransformElement then
                displayElementList[displayIndex].IsTransformed = true
            end
        else
            table.insert(displayElementList, {
                ElementId = displayElementId,
                IsTransformed = isTransformElement,
            })
            displayElementIndex[displayElementId] = #displayElementList
        end
    end

    for index, grid in ipairs(self._ElementGridList) do
        local displayElement = displayElementList[index]
        if displayElement then
            grid:Open()
            grid:Refresh(displayElement.ElementId, displayElement.IsTransformed)
        else
            grid:Close()
        end
    end
    self:RefreshLayout()
end

function XUiPanelRoleElementGeneralSkill:ClearElement()
    for _, grid in ipairs(self._ElementGridList) do
        grid:Close()
    end
    self:RefreshLayout()
end

function XUiPanelRoleElementGeneralSkill:RefreshLayout()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelElementList)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelGeneralSkillList)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelContent)
end

-- 效应显示
function XUiPanelRoleElementGeneralSkill:UpdateGeneralSkillCharacter(characterId)
    self._CharacterId = characterId
end

function XUiPanelRoleElementGeneralSkill:ClearGeneralSkill()
    self._CharacterId = nil
    self:ResetGeneralSkill()
    self:RefreshLayout()
end

-- 显示全部效应图标，并区分当前激活和未激活的效应
function XUiPanelRoleElementGeneralSkill:RefreshGeneralSkillIcons()
    if not self._EnableGeneralSkill then return end

    if XTool.IsNumberValid(self._CharacterId) then
        self:ResetGeneralSkill()

        local generalSkillIds = XMVCA.XCharacter:GetCharacterGeneralSkillIds(self._CharacterId)
        local selectedSkillId = self.Parent.Team:GetCurGeneralSkill()
        local isShowGeneralSkill = false

        if not XTool.IsTableEmpty(generalSkillIds) then
            -- XUiNode 铁律：Open 的节点不得挂在 inactive 祖先下；ResetGeneralSkill 刚把列表置灰，须先激活容器再 Open 图标
            self.PanelGeneralSkillList.gameObject:SetActiveEx(true)
            for i, skillId in ipairs(generalSkillIds) do
                local grid = self._generalSkillIconPool:Create(skillId, selectedSkillId == skillId)
                grid:Open()
                self._usingQueue:Enqueue(grid)
                isShowGeneralSkill = true
            end
        end
        self.PanelGeneralSkillList.gameObject:SetActiveEx(isShowGeneralSkill)
        self:RefreshLayout()
    else
        self:ClearGeneralSkill()
    end
end

function XUiPanelRoleElementGeneralSkill:ShowActiveGeneralSkillIcon()
    if not self._EnableGeneralSkill then return end

    if XTool.IsNumberValid(self._CharacterId) then
        self:ResetGeneralSkill()

        local generalSkillIds = XMVCA.XCharacter:GetCharacterGeneralSkillIds(self._CharacterId)
        local selectedSkillId = self.Parent.Team:GetCurGeneralSkill()
        local isShowGeneralSkill = false

        if not XTool.IsTableEmpty(generalSkillIds) then
            -- 同上：Reset 已置灰列表，Open 激活效应图标前先恢复容器
            self.PanelGeneralSkillList.gameObject:SetActiveEx(true)
            for i, skillId in ipairs(generalSkillIds) do
                local isActiveOne = selectedSkillId == skillId

                if isActiveOne then
                    local grid = self._generalSkillIconPool:Create(skillId, isActiveOne)
                    grid:Open()
                    self._usingQueue:Enqueue(grid)
                    isShowGeneralSkill = true
                    break
                end
            end
        end
        self.PanelGeneralSkillList.gameObject:SetActiveEx(isShowGeneralSkill)
        self:RefreshLayout()
    else
        self:ClearGeneralSkill()
    end
end

--回收所有显示的图标
function XUiPanelRoleElementGeneralSkill:ResetGeneralSkill()
    if not self._EnableGeneralSkill then return end

    self.PanelGeneralSkillList.gameObject:SetActiveEx(false)
    while self._usingQueue:IsEmpty() == false do
        local grid = self._usingQueue:Dequeue()
        if grid then
            grid:Close()
            self._generalSkillIconPool:Recycle(grid)
        end
    end
end

return XUiPanelRoleElementGeneralSkill
