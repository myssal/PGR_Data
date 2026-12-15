local XUiBfrtBattleRoomDetailRoleGrid = require("XUi/XUiBfrt/BattleRoom/XUiBfrtBattleRoomDetailRoleGrid")
local XUiBattleRoleRoomDefaultProxy = require("XUi/XUiBfrt/TeamDeploy/XUiBfrtBattleRoleRoomProxy")

local CONDITION_COLOR = {
    [true] = CS.UnityEngine.Color.white,
    [false] = CS.UnityEngine.Color.red,
}

local MEMBER_POS_COLOR = {
    [1] = "ImgRed",
    [2] = "ImgBlue",
    [3] = "ImgYellow",
}

---@class XUiGridEchelonMember
local XUiGridEchelonMember = XClass(nil, "XUiGridEchelonMember")

function XUiGridEchelonMember:Ctor(rootUi, ui, data)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    ---@type XUiGridEchelon
    self.RootUi = rootUi
    self.TeamTeamDataDic = {}
    XTool.InitUiObject(self)
    self._PanelCareer = XTool.InitUiObjectByUi({}, self.PanelCareer)
    self:InitElementGeneralSkill()
    self.BtnClick.CallBack = handler(self, self.OnBtnClickClick)
    self:ResetMemberInfo()
    self:UpdateMemberInfo(data)
end

function XUiGridEchelonMember:InitElementGeneralSkill()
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

-- 这里只初始化成员数据，视图状态由 UpdateMemberInfo 统一处理
function XUiGridEchelonMember:ResetMemberInfo()
    self.MemberIndex = nil
    self.RequireAbility = nil
    self.StageId = nil
    self.EchelonRequireCharacterNum = nil
    self.EchelonIndex = nil
    self.EchelonId = nil
    self.EchelonType = nil
    self.TeamList = {}
    self.CharacterIdListWrap = {}
    self.TeamHasLeader = false
    self.TeamHasFirstFight = false
end

-- Prefab 只保证首次默认态；格子复用时先清掉上一份数据，锁定分支会提前返回
function XUiGridEchelonMember:ResetMemberView()
    self.PanelLock.gameObject:SetActiveEx(false)
    self.PanelEmpty.gameObject:SetActiveEx(false)
    self.PanelNotEmpty.gameObject:SetActiveEx(false)
    self.PanelAbility.gameObject:SetActiveEx(false)
    self.PanelCareer.gameObject:SetActiveEx(false)
    self.PanelHelp.gameObject:SetActiveEx(false)
    self.PanelTrial.gameObject:SetActiveEx(false)
    self.ImgLeaderTag.gameObject:SetActiveEx(false)
    self.ImgFirstRole.gameObject:SetActiveEx(false)

    for _, goName in ipairs(MEMBER_POS_COLOR) do
        self[goName].gameObject:SetActiveEx(false)
    end

    self._PanelCareer.TransformEffectRoot.gameObject:SetActiveEx(false)
    self.PanelElementGeneralSkill.gameObject:SetActiveEx(false)
end

---@param data XBfrtEchelonData
function XUiGridEchelonMember:UpdateMemberInfo(data)
    self:ResetMemberView()
    self.GroupId = data.BfrtGroupId
    self.MemberIndex = data.MemberIndex
    self.EchelonRequireCharacterNum = data.EchelonRequireCharacterNum
    if self.MemberIndex > self.EchelonRequireCharacterNum then
        self.PanelLock.gameObject:SetActiveEx(true)
        return
    end

    self.RequireAbility = data.RequireAbility
    self.StageId = data.StageId
    self.EchelonIndex = data.EchelonIndex
    self.EchelonId = data.EchelonId
    self.EchelonType = data.EchelonType
    self.TeamList = data.TeamList
    self.CharacterIdListWrap = data.CharacterIdListWrap
    self.TeamHasLeader = data.TeamHasLeader
    self.TeamHasFirstFight = data.TeamHasFirstFight
    self._IsRecordPass = data.IsRecordPass
    self:CheckTeamNum()
    local captainPos = XDataCenter.BfrtManager.GetTeamCaptainPos(self.EchelonId, self.GroupId, self.EchelonIndex)
    local firstFightPos = XDataCenter.BfrtManager.GetTeamFirstFightPos(self.EchelonId, self.GroupId, self.EchelonIndex)
    self.ImgLeaderTag.gameObject:SetActiveEx(self.TeamHasLeader and self.MemberIndex == captainPos)
    self.ImgFirstRole.gameObject:SetActiveEx(self.TeamHasFirstFight and self.MemberIndex == firstFightPos)
    for pos, goName in ipairs(MEMBER_POS_COLOR) do
        self[goName].gameObject:SetActiveEx(self.TeamHasLeader and self.MemberIndex == pos)
    end
    self:UpdateCharacterInfo()
end

function XUiGridEchelonMember:CheckTeamNum()
    self.TeamList[self.EchelonIndex] = self.TeamList[self.EchelonIndex] or { 0, 0, 0 }
    for i = #self.TeamList[self.EchelonIndex], self.EchelonRequireCharacterNum + 1, -1 do
        self.TeamList[self.EchelonIndex][i] = 0
    end
end

--region Ui - Member
function XUiGridEchelonMember:UpdateCharacterInfo()
    if self.MemberIndex > self.EchelonRequireCharacterNum then
        return
    end

    local entityId = self.TeamList[self.EchelonIndex][self.MemberIndex]
    local team = XDataCenter.BfrtManager.GetTeam({
        BfrtGroupId = self.GroupId,
        EchelonIndex = self.EchelonIndex,
        EchelonId = self.EchelonId,
        EchelonType = self.EchelonType,
    })
    local isEmpty = not XTool.IsNumberValid(entityId)
    self.PanelEmpty.gameObject:SetActiveEx(isEmpty)
    self.PanelNotEmpty.gameObject:SetActiveEx(not isEmpty)
    self.PanelAbility.gameObject:SetActiveEx(not isEmpty)
    if isEmpty then
        self.PanelCareer.gameObject:SetActiveEx(false)
        self._PanelCareer.TransformEffectRoot.gameObject:SetActiveEx(false)
        self.PanelElementGeneralSkill.gameObject:SetActiveEx(false)
        return
    end

    local characterId = XRobotManager.GetCharacterId(entityId)
    self.RImgRoleHead:SetRawImage(XMVCA.XCharacter:GetCharHalfBodyImage(characterId))
    local char = XMVCA.XCharacter:GetCharacter(characterId)
    local nowAbility = char and char.Ability or 0
    self.TxtAbility.text = math.floor(nowAbility)
    self.TxtAbility.color = CONDITION_COLOR[nowAbility >= self.RequireAbility]

    -- 1. 职业
    -- 职业转换只改变当前格子的展示，不修改角色原始职业数据
    local transformCareer, transformPos = team:GetObservationActiveCareer()
    local isCareerTransformed = XTool.IsNumberValid(transformPos) and transformPos == self.MemberIndex and transformCareer ~= XEnumConst.CHARACTER.Career.None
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
    local transformElement, targetPosList = team:GetElementActiveTransform()
    local isElementTransformed = table.contains(targetPosList, self.MemberIndex) and XTool.IsNumberValid(transformElement)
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
    local selectedSkillId = team:GetCurGeneralSkill()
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
--endregion

--region Ui - BattleRoom
function XUiGridEchelonMember:GetProxyInstance(viewData)
    return {
        AOPCloseBefore = function(proxy, rootUi)
            local entityIds = XTool.Clone(rootUi.Team:GetEntityIds())
            for pos, entityId in ipairs(entityIds) do
                XDataCenter.BfrtManager.SetViewGroupFightTeamData(self.EchelonIndex, pos, entityId)
            end
            self.RootUi:UpdateTeamInfo(entityIds)
        end,
        --v2.6 新编队角色筛选器不用AOP
        --AOPOnDynamicTableEventAfter = function(proxy, rootUi, event, index, grid)
        --local entity = rootUi.DynamicTable.DataSource[index]
        --if not entity then
        --    return
        --end
        --local inEchelonIndex, inEchelonType = self.RootUi:CheckIsInTeamList(entity:GetId())
        --if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        --    grid.ImgInTeam.gameObject:SetActiveEx(false)
        --    grid.PanelTeamSupport.gameObject:SetActiveEx(false)
        --    if inEchelonIndex then
        --        if inEchelonType == XDataCenter.BfrtManager.EchelonType.Fight then
        --            grid.TxtInTeam.text = CS.XTextManager.GetText("BfrtFightEchelonTitleSimple", inEchelonIndex)
        --            grid.ImgInTeam.gameObject:SetActiveEx(true)
        --        elseif inEchelonType == XDataCenter.BfrtManager.EchelonType.Logistics then
        --            grid.TxtTeamSupport.text = CS.XTextManager.GetText("BfrtLogisticEchelonTitleSimple", inEchelonIndex)
        --            grid.PanelTeamSupport.gameObject:SetActiveEx(true)
        --        end
        --    end
        --end
        --end,
        AOPOnBtnJoinTeamClickedBefore = function(proxy, rootUi)
            local inEchelonIndex, inEchelonType = XDataCenter.BfrtManager.CheckIsInTeamList(rootUi.CurrentEntityId)
            local groupId = self.GroupId
            if inEchelonIndex and inEchelonType then
                local stageIds = XDataCenter.BfrtManager.GetStageIdList(groupId)
                if XDataCenter.BfrtManager.CheckIsGroupStageRecordStage(groupId, stageIds[inEchelonIndex]) then
                    XDataCenter.BfrtManager.TipStageIsPass()
                    return true
                end
                local oldCharacterId = rootUi.Team:GetEntityIdByTeamPos(rootUi.Pos)
                local newCharacterId = rootUi.CurrentEntityId
                local finishCallback = function()
                    XEventManager.DispatchEvent(XEventId.EVENT_BFRT_TEAM_SWAP, oldCharacterId, newCharacterId, self.MemberIndex)
                    --rootUi.Team:UpdateEntityTeamPos(rootUi.CurrentEntityId, rootUi.Pos, true)
                    rootUi:Close(true)
                end
                local sureCallback = function()
                    if not rootUi:CheckCanJoin(rootUi.CurrentEntityId, finishCallback) then
                        return
                    end
                    finishCallback()
                end
                local title = CS.XTextManager.GetText("BfrtDeployTipTitle")
                local characterName = XMVCA.XCharacter:GetCharacterName(newCharacterId)
                local oldEchelon = XDataCenter.BfrtManager.GetEchelonNameTxt(inEchelonType, inEchelonIndex)
                local newEchelon = XDataCenter.BfrtManager.GetEchelonNameTxt(viewData.EchelonType, viewData.EchelonIndex)
                local content = CS.XTextManager.GetText("BfrtDeployTipContent", characterName, oldEchelon, newEchelon)
                XUiManager.DialogTip(title, content, XUiManager.DialogType.Normal, nil, sureCallback)
                return true
            end
        end,
        GetChildPanelData = function(proxy)
            if proxy.ChildPanelData == nil then
                proxy.ChildPanelData = {
                    assetPath = XUiConfigs.GetComponentUrl("UiPanelBfrtRoomRoleDetail"),
                    proxy = require("XUi/XUiBfrt/BattleRoom/XUiPanelBfrtRoomRoleDetail"),
                    proxyArgs = { viewData, "CurrentEntityId", "Team", function(characterId)
                        return self.RootUi:CheckIsInPassTeam(characterId, self.EchelonIndex)
                    end }
                }
            end
            return proxy.ChildPanelData
        end,
        GetIsShowRoleDetail = function()
            return false
        end,
        GetGridProxy = function()
            return XUiBfrtBattleRoomDetailRoleGrid
        end,
        GetGridExParams = function()
            return { function(characterId)
                return XDataCenter.BfrtManager.CheckIsInTeamList(characterId)
            end }
        end,
        -- v2.6 新编队角色筛选器
        GetFilterControllerConfig = function()
            return
        end
    }
end
--endregion

---@class XUiGridEchelonMemberViewData
---@field EchelonId
---@field BfrtGroupId
---@field RequireAbility
---@field TeamCharacterIdList
---@field TeamSelectPos
---@field EchelonIndex
---@field EchelonType
---@field StageId
---@field EchelonRequireCharacterNum
---@field CheckIsInTeamListCb
---@field CharacterSwapEchelonCb
---@field TeamResultCb

function XUiGridEchelonMember:OnOpenBattleRoleRoomDetail()
    if self._IsRecordPass then
        XDataCenter.BfrtManager.TipStageIsPass()
        return
    end
    if self.MemberIndex > self.EchelonRequireCharacterNum then
        return
    end

    ---@type XUiGridEchelonMemberViewData
    local viewData = {
        EchelonId = self.EchelonId,
        BfrtGroupId = self.GroupId,
        RequireAbility = self.RequireAbility,
        TeamCharacterIdList = self.TeamList[self.EchelonIndex],
        TeamSelectPos = self.MemberIndex,
        EchelonIndex = self.EchelonIndex,
        EchelonType = self.EchelonType,
        StageId = self.StageId,
        EchelonRequireCharacterNum = self.EchelonRequireCharacterNum,
        CheckIsInTeamListCb = function(characterId)
            return XDataCenter.BfrtManager.CheckIsInTeamList(characterId)
        end,
        CharacterSwapEchelonCb = function(oldCharacterId, newCharacterId)
            XEventManager.DispatchEvent(XEventId.EVENT_BFRT_TEAM_SWAP, oldCharacterId, newCharacterId, self.MemberIndex)
        end,
        TeamResultCb = function(team)
            self.RootUi:UpdateTeamInfo(team)
        end,
    }

    -- [修改点] 增加 EchelonType 字段
    local teamQuery = {
        BfrtGroupId = self.GroupId,
        EchelonIndex = self.EchelonIndex,
        EchelonId = self.EchelonId,
        EchelonType = self.EchelonType -- [新增] 必传！否则会默认去拿作战队
    }
    local team = XDataCenter.BfrtManager.GetTeam(teamQuery)
    
    XDataCenter.BfrtManager.SetCurSelectTeamIdx(self.EchelonIndex)     -- [必须加]
    XDataCenter.BfrtManager.SetCurSelectFightType(self.EchelonType)    -- [必须加]

    RunAsyn(function()
        XLuaUiManager.Open("UiBattleRoomRoleDetail", self.StageId, team, self.MemberIndex, self:GetProxyInstance(viewData))
    end)
end

function XUiGridEchelonMember:OnBtnClickClick()
    -- [修改点]：构造查询参数
    local teamQuery = {
        EchelonIndex = self.EchelonIndex,
        BfrtGroupId = self.GroupId,
        EchelonId = self.EchelonId,
        EchelonType = self.EchelonType -- [新增] 必传！
    }
    local team = XDataCenter.BfrtManager.GetTeam(teamQuery)
    
    XDataCenter.BfrtManager.SetCurSelectTeamIdx(self.EchelonIndex)
    XDataCenter.BfrtManager.SetCurSelectFightType(self.EchelonType)
    
    -- 传入这个真正的 team 对象
    XMVCA.XFuben:OpenUiBattleRoleRoom(self.StageId, team, XUiBattleRoleRoomDefaultProxy)
end

return XUiGridEchelonMember
