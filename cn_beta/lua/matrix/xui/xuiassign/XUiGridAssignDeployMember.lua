local XUiGridAssignDeployMember = XClass(nil, "XUiGridAssignDeployMember") -- XUiGridEchelonMember

local CONDITION_COLOR = {
    [true] = CS.UnityEngine.Color.white,
    [false] = CS.UnityEngine.Color.red,
}

local MEMBER_POS_COLOR = {
    [1] = "ImgRed",
    [2] = "ImgBlue",
    [3] = "ImgYellow",
}

function XUiGridAssignDeployMember:Ctor(rootUi, ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.RootUi = rootUi
    XTool.InitUiObject(self)
    self._PanelCareer = XTool.InitUiObjectByUi({}, self.PanelCareer)
    self:InitElementGeneralSkill()
    self:InitComponent()
end

function XUiGridAssignDeployMember:InitComponent()
    CsXUiHelper.RegisterClickEvent(self.BtnClick, function() self:OnMemberClick() end)
end

function XUiGridAssignDeployMember:InitElementGeneralSkill()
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
function XUiGridAssignDeployMember:Refresh(groupId, teamOrder, teamData, memberOrder, obsCarrer, obsPos)
    self.GroupId = groupId
    self.TeamOrder = teamOrder
    self.TeamData = teamData
    self.MemberOrder = memberOrder

    self.TeamId = self.TeamData:GetId()

    local memberData = teamData:GetMemberList()[memberOrder]
    self.MemberData = memberData
    self.CurCharacterId = memberData:GetCharacterId() or 0

    local index = memberData:GetIndex()
    local leaderIndex = teamData:GetLeaderIndex()
    local firstFightIndex = teamData:GetFirstFightIndex()
    self.ImgLeaderTag.gameObject:SetActiveEx(index == leaderIndex)
    self.ImgFirstRole.gameObject:SetActiveEx(index == firstFightIndex)
    for pos, goName in ipairs(MEMBER_POS_COLOR) do
        self[goName].gameObject:SetActiveEx(index == pos)
    end

    self.CharacterId = memberData:GetCharacterId()
    -- 边界公约按需求人数创建格子，不使用公共格子的锁定、援助和试用状态
    self.PanelLock.gameObject:SetActiveEx(false)
    self.PanelHelp.gameObject:SetActiveEx(false)
    self.PanelTrial.gameObject:SetActiveEx(false)
    if XTool.IsNumberValid(self.CharacterId) then
        local ability = memberData:GetCharacterAbility()
        self.TxtAbility.text = ability
        self.TxtAbility.color = CONDITION_COLOR[ability >= teamData:GetRequireAbility()]
        self.PanelAbility.gameObject:SetActiveEx(true)
        self.PanelEmpty.gameObject:SetActiveEx(false)
        self.PanelNotEmpty.gameObject:SetActiveEx(true)
        self.RImgRoleHead:SetRawImage(XMVCA.XCharacter:GetCharHalfBodyImage(self.CharacterId))

        -- 1. 职业
        -- 职业转换只改变当前格子的展示，不修改角色原始职业数据
        local isCareerTransformed = XTool.IsNumberValid(obsPos) and obsPos == memberOrder and obsCarrer ~= XEnumConst.CHARACTER.Career.None
        local career = isCareerTransformed and obsCarrer or XMVCA.XCharacter:GetCharacterCareer(self.CharacterId)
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
        local transformElement, targetPosList = teamData:GetElementActiveTransform()
        local isElementTransformed = table.contains(targetPosList, memberOrder) and XTool.IsNumberValid(transformElement)
        local sourceElement = XMVCA.XCharacter:GetCharacterElement(self.CharacterId)
        local elementList = XMVCA.XCharacter:GetCharacterAllElement(self.CharacterId, true)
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
        local selectedSkillId = teamData:GetCurGeneralSkill()
        local generalSkillIds = XMVCA.XCharacter:GetCharacterGeneralSkillIds(self.CharacterId) or {}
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
    else
        self.PanelAbility.gameObject:SetActiveEx(false)
        self.PanelEmpty.gameObject:SetActiveEx(true)
        self.PanelNotEmpty.gameObject:SetActiveEx(false)
        self.PanelCareer.gameObject:SetActiveEx(false)
        self._PanelCareer.TransformEffectRoot.gameObject:SetActiveEx(false)
        self.PanelElementGeneralSkill.gameObject:SetActiveEx(false)
    end
end

function XUiGridAssignDeployMember:OnMemberClick()
    local teamIdMap, teamOrderMap = XDataCenter.FubenAssignManager.GetCharacterTeamOderMapByGroup(self.GroupId)
    self.TeamIdMap = teamIdMap
    self.TeamOrderMap = teamOrderMap

    local teamCharIdMap = {} -- 所有已编队角色
    for i, member in ipairs(self.TeamData:GetMemberList()) do
        teamCharIdMap[i] = member:GetCharacterId() or 0
    end
    -- 其他队角色
    self.OtherCharacterMap = {}
    local memberCount = #teamCharIdMap
    local otherCharacters = XDataCenter.FubenAssignManager.GetOtherTeamCharacters(self.GroupId, self.TeamId)
    for i, v in ipairs(otherCharacters) do  -- v = {teamId, i, characterId}
        teamCharIdMap[memberCount + i] = v[3]
        self.OtherCharacterMap[memberCount + i] = v
    end

    local teamSelectPos = self.MemberOrder
    local cb = handler(self, self.OnCharacterSelected)
    local canQuitCharIdMap = {[self.CurCharacterId] = true }
    local ablityRequire = self.TeamData:GetRequireAbility()
    local curTeamOrder = self.TeamOrder
    local stageId = self.TeamId
    local characterLimitType = XFubenConfigs.GetStageCharacterLimitType(stageId)
    local limitBuffId = XFubenConfigs.GetStageCharacterLimitBuffId(stageId)
    XLuaUiManager.Open("UiAssignRoomCharacter", self.CharacterId, self.TeamId, teamSelectPos, curTeamOrder, self.GroupId, ablityRequire)
end

function XUiGridAssignDeployMember:OnCharacterSelected(teamCharIdMap)
    -- 修改本队
    local memberList = self.TeamData:GetMemberList()
    for i, _ in ipairs(memberList) do
        XDataCenter.FubenAssignManager.SetTeamMember(self.TeamId, i, teamCharIdMap[i])
    end

    -- 修改其他队
    local memberCount = #memberList
    local info
    for i = memberCount + 1, #teamCharIdMap do
        if teamCharIdMap[i] and self.OtherCharacterMap[i] then
            info = self.OtherCharacterMap[i]
            XDataCenter.FubenAssignManager.SetTeamMember(info[1], info[2], teamCharIdMap[i])
        end
    end

    CsXGameEventManager.Instance:Notify(XEventId.EVENT_ON_ASSIGN_TEAM_CHANGED)  -- TODO 细分刷新所有 还是刷新本类
end
return XUiGridAssignDeployMember
