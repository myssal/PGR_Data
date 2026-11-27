local XUiGridStrongHoldTeamMember = XClass(nil, "XUiGridStrongHoldTeamMember")

local CONDITION_COLOR = {
    [true] = CS.UnityEngine.Color.white,
    [false] = CS.UnityEngine.Color.red,
}

local MEMBER_POS_COLOR = {
    [1] = "ImgRed",
    [2] = "ImgBlue",
    [3] = "ImgYellow",
}

function XUiGridStrongHoldTeamMember:Ctor(ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform

    XTool.InitUiObject(self)
    self._PanelCareer = XTool.InitUiObjectByUi({}, self.PanelCareer)
    self:InitElementGeneralSkill()

    self.BtnClick.CallBack = function() self:OnMemberClick() end
end

function XUiGridStrongHoldTeamMember:InitElementGeneralSkill()
    self._PanelElementGeneralSkill = XTool.InitUiObjectByUi({}, self.PanelElementGeneralSkill)
    self._ElementGridList = {}
    for index = 1, 3 do
        local grid = XTool.InitUiObjectByUi({}, self._PanelElementGeneralSkill["GridElement" .. index])
        grid._PanelElementTransform = XTool.InitUiObjectByUi({}, grid.PanelElementTransform)
        grid.GameObject:SetActiveEx(false)
        self._ElementGridList[index] = grid
    end

    self._PanelElementGeneralSkill.PanelGeneralSkillList.gameObject:SetActiveEx(false)
    self._PanelElementGeneralSkill.GridGeneralSkill.gameObject:SetActiveEx(false)
    self._GeneralSkillGridList = {}
end

-- Prefab 负责首次默认态，刷新负责覆盖本模式的业务状态
function XUiGridStrongHoldTeamMember:Refresh(teamList, teamIndex, memberIndex, groupId, teamPropId)
    ---@type XStrongholdTeam[]
    self.TeamList = teamList
    self.TeamPropId = teamPropId
    self.MemberIndex = memberIndex
    self.GroupId = groupId
    self.TeamIndex = teamIndex

    ---@type XStrongholdTeam
    local team = teamList[teamPropId]

    local leaderIndex = team:GetCaptainPos()
    local firstFightIndex = team:GetFirstPos()
    self.ImgLeaderTag.gameObject:SetActiveEx(memberIndex == leaderIndex)
    self.ImgFirstRole.gameObject:SetActiveEx(memberIndex == firstFightIndex)
    for pos, goName in ipairs(MEMBER_POS_COLOR) do
        self[goName].gameObject:SetActiveEx(memberIndex == pos)
    end

    local member = team:GetMember(memberIndex)
    local isEmpty = member:IsEmpty()
    local isAssistant = member:IsAssitant()
    local isRobot = member:IsRobot()
    self.PanelLock.gameObject:SetActiveEx(false)
    self.PanelEmpty.gameObject:SetActiveEx(isEmpty)
    self.PanelNotEmpty.gameObject:SetActiveEx(not isEmpty)
    self.PanelHelp.gameObject:SetActiveEx(isAssistant)
    self.PanelTrial.gameObject:SetActiveEx(isRobot)
    self.PanelAbility.gameObject:SetActiveEx(not isEmpty)

    local entityId = member:GetRoleId()
    if isEmpty then
        self.PanelCareer.gameObject:SetActiveEx(false)
        self._PanelCareer.TransformEffectRoot.gameObject:SetActiveEx(false)
        self.PanelElementGeneralSkill.gameObject:SetActiveEx(false)
        return
    end

    local characterId = XRobotManager.GetCharacterId(entityId)
    self.RImgRoleHead:SetRawImage(XMVCA.XCharacter:GetCharHalfBodyImage(characterId))
    local ability = team:GetTeamMemberAbility(self.MemberIndex) + team:GetPluginAddAbility()
    self.TxtAbility.text = ability
    if groupId then
        local requireAbility = XDataCenter.StrongholdManager.GetGroupRequireAbility(groupId)
        self.TxtAbility.color = CONDITION_COLOR[ability >= requireAbility]
    else
        self.TxtAbility.color = CONDITION_COLOR[true]
    end

    local displayTeam = team:GetOrCreateTempTeam()

    -- 1. 职业
    -- 职业转换只改变当前格子的展示，不修改角色原始职业数据
    local transformCareer, transformPos = displayTeam:GetObservationActiveCareer()
    local isCareerTransformed = XTool.IsNumberValid(transformPos) and transformPos == memberIndex and transformCareer ~= XEnumConst.CHARACTER.Career.None
    local career = isCareerTransformed and transformCareer or XMVCA.XCharacter:GetCharacterCareer(characterId)
    local iconPath = isCareerTransformed and XMVCA.XCharacter:GetNpcTypeIconObs(career) or XMVCA.XCharacter:GetNpcTypeIcon(career)
    self.PanelCareer.gameObject:SetActiveEx(not string.IsNilOrEmpty(iconPath))
    if not string.IsNilOrEmpty(iconPath) then self._PanelCareer.RImgCareer:SetRawImage(iconPath) end

    self._PanelCareer.TransformEffectRoot.gameObject:SetActiveEx(isCareerTransformed)
    local careerEffectNameMap = XEnumConst.CHARACTER.TransformEffectName.Career
    local activeCareerEffectName = isCareerTransformed and careerEffectNameMap[career] or nil
    for _, effectName in pairs(careerEffectNameMap) do
        self._PanelCareer[effectName].gameObject:SetActiveEx(effectName == activeCareerEffectName)
    end

    -- 2. 元素
    -- 元素转换只改变当前格子的显示，不修改角色原始元素数据
    local transformElement, targetPosList = displayTeam:GetElementActiveTransform()
    local isElementTransformed = table.contains(targetPosList, memberIndex) and XTool.IsNumberValid(transformElement)
    local sourceElement = XMVCA.XCharacter:GetCharacterElement(characterId)
    local elementList = XMVCA.XCharacter:GetCharacterAllElement(entityId, true)
    local displayElementList = {}
    local displayElementIndex = {}
    for _, elementId in ipairs(elementList or {}) do
        local displayElementId = elementId
        local isTransformElement = isElementTransformed and elementId == sourceElement
        if isTransformElement then displayElementId = transformElement end

        local displayIndex = displayElementIndex[displayElementId]
        if displayIndex then
            if isTransformElement then displayElementList[displayIndex].IsTransformed = true end
        else
            table.insert(displayElementList, {
                ElementId = displayElementId,
                IsTransformed = isTransformElement,
            })
            displayElementIndex[displayElementId] = #displayElementList
        end
    end

    self.PanelElementGeneralSkill.gameObject:SetActiveEx(true)
    for index, grid in ipairs(self._ElementGridList) do
        local displayElement = displayElementList[index]
        grid.GameObject:SetActiveEx(displayElement ~= nil)
        if displayElement then
            local elementId = displayElement.ElementId
            local isTransformElement = displayElement.IsTransformed
            local elementConfig = XMVCA.XCharacter:GetCharElement(elementId)
            local panelElementTransform = grid._PanelElementTransform
            grid.RImgElement.gameObject:SetActiveEx(not isTransformElement)
            grid.PanelElementTransform.gameObject:SetActiveEx(isTransformElement)
            if isTransformElement then
                panelElementTransform.RImgElementTransform:SetRawImage(elementConfig.IconTrans)
            else
                grid.RImgElement:SetRawImage(elementConfig.Icon)
            end

            panelElementTransform.TransformEffectRoot.gameObject:SetActiveEx(isTransformElement)
            for effectElementId, effectName in pairs(XEnumConst.CHARACTER.TransformEffectName.Element) do
                panelElementTransform[effectName].gameObject:SetActiveEx(isTransformElement and effectElementId == elementId)
            end
        end
    end

    -- 3. 效应
    local selectedSkillId = displayTeam:GetCurGeneralSkill()
    local generalSkillIds = XMVCA.XCharacter:GetCharacterGeneralSkillIds(characterId) or {}
    local generalSkillConfigs = XMVCA.XCharacter:GetModelCharacterGeneralSkill()
    for index, skillId in ipairs(generalSkillIds) do
        local grid = self._GeneralSkillGridList[index]
        if not grid then
            local template = self._PanelElementGeneralSkill.GridGeneralSkill
            local obj = CS.UnityEngine.GameObject.Instantiate(template, template.transform.parent)
            grid = XTool.InitUiObjectByUi({}, obj)
            self._GeneralSkillGridList[index] = grid
        end

        local generalSkillConfig = generalSkillConfigs[skillId]
        if generalSkillConfig then
            local isActive = selectedSkillId == skillId
            grid.RImgGeneralSkill.gameObject:SetActiveEx(isActive)
            grid.RImgGeneralSkillNotActive.gameObject:SetActiveEx(not isActive)
            if isActive then
                grid.RImgGeneralSkill:SetRawImage(generalSkillConfig.Icon)
            else
                grid.RImgGeneralSkillNotActive:SetRawImage(generalSkillConfig.Icon)
            end
        end
        grid.GameObject:SetActiveEx(true)
    end
    for index = #generalSkillIds + 1, #self._GeneralSkillGridList do
        self._GeneralSkillGridList[index].GameObject:SetActiveEx(false)
    end
    self._PanelElementGeneralSkill.PanelGeneralSkillList.gameObject:SetActiveEx(#generalSkillIds > 0)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._PanelElementGeneralSkill.PanelElementList)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._PanelElementGeneralSkill.PanelGeneralSkillList)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._PanelElementGeneralSkill.PanelContent)
end

function XUiGridStrongHoldTeamMember:OnMemberClick()
    -- 走矿区自己特殊的BattleRoleRoom
    XLuaUiManager.Open("UiStrongholdBattleRoleRoom", self.TeamList, self.TeamIndex, self.GroupId, self.MemberIndex, self.TeamPropId)
end

return XUiGridStrongHoldTeamMember
