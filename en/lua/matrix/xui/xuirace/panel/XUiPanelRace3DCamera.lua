local XUiPanelRace3DCameraCharUnit = require("XUi/XUiRace/Panel/XUiPanelRace3DCameraCharUnit")

---@class XUiPanelRace3DCamera : XUiNode 主界面场景相机
---@field Parent XUiRaceMain
---@field _Control XRaceControl
---@field MainViewRole3DCharRoot UnityEngine.Transform
---@field FxUiRacelmgRedTeam UnityEngine.Transform 预测选中红队特效
---@field FxUiRacelmgBlueTeam UnityEngine.Transform 预测选中蓝队特效
---@field private _CharUnits table<number|string, XUiPanelRace3DCameraCharUnit[]|XUiPanelRace3DCameraCharUnit>
---@field private _PredictCharUnit XUiPanelRace3DCameraCharUnit
---@field private _SettleCharUnit XUiPanelRace3DCameraCharUnit
local XUiPanelRace3DCamera = XClass(XUiNode, "XUiPanelRace3DCamera")

local NodeCount = 8
local NameToLayer = CS.UnityEngine.LayerMask.NameToLayer
local SceneType = XEnumConst.Race.SceneType
local MainCam = 1
local GuessRoleCam = 2
local GuessOptionCam = 3
local SettlementCam = 4

function XUiPanelRace3DCamera:OnStart(sceneType)
    self._SceneType = sceneType
    self:SetPredictTeamEffect(nil)
    
    local teamColor = XMVCA.XRace.Enum.TeamColor
    self._CharUnits = {}
    self._MainRoleIds = { [teamColor.Blue] = {}, [teamColor.Red] = {} }
    self._RoleUnitById = {}
    if sceneType == SceneType.Main then
        local configControl = self._Control:GetConfigControl()
        local preDelay = configControl:GetIntClientConfig("MainViewCharPreDelay")
        self._MainRoleLoadInterval = configControl:GetIntClientConfig("MainViewCharLoadDelay")
        self._MainRoleLoadReadyTime = CS.UnityEngine.Time.realtimeSinceStartup + preDelay / XScheduleManagerPro.SECOND
        local root = self.MainViewRole3DCharRoot.transform
        for i = 1, 13 do
            local node = root:GetChild(i - 1)
            node.gameObject:SetActiveEx(true)
            local unit = XUiPanelRace3DCameraCharUnit.New(node, self)
            self._CharUnits[i] = unit
            unit:SetVisible(false)
        end
    end

    self._Offset = CS.UnityEngine.Vector3(0, self._Control:GetIntClientConfig("HUDOffsetY"), 0)
    self._Pivot = CS.UnityEngine.Vector2(0.5, 0.5)
    self._RoleIds = {}

    self.UiChangeCamFarMatch = self.Transform:FindTransform("UiChangeCamFarMatch")
    self.UiChangeCamFarOption = self.Transform:FindTransform("UiChangeCamFarOption")

end

function XUiPanelRace3DCamera:PlayRoleEffect()
    self.Effect01.gameObject:SetActiveEx(false)
    self.Effect01.gameObject:SetActiveEx(true)
end

function XUiPanelRace3DCamera:PlayOptionEffect()
    self.Effect02.gameObject:SetActiveEx(false)
    self.Effect02.gameObject:SetActiveEx(true)
end

function XUiPanelRace3DCamera:PlaySettleEffect()
    self.Effect03.gameObject:SetActiveEx(false)
    self.Effect03.gameObject:SetActiveEx(true)
end

function XUiPanelRace3DCamera:ShowRoundRole()
    self:_CancelMainRoleLoading()
    self:_ShowMainViewChar3D()
end

function XUiPanelRace3DCamera:_ShowMainViewChar3D()
    local roles = self:_BuildMainViewCharData()
    self:_ApplyMainViewCharData(roles)
end

function XUiPanelRace3DCamera:_BuildMainViewCharData()
    local roles = self._MainRoleIds
    local teamColor = XMVCA.XRace.Enum.TeamColor
    table.clear(roles[teamColor.Blue])
    table.clear(roles[teamColor.Red])
    roles.Champion = nil
    local configControl = self._Control:GetConfigControl()
    if self._Control:IsAllMatchFinish() then
        local roundId = self._Control:GetFinalRoundId()
        local data = self._Control:GetEliminatorData(roundId)
        local upIds = data and data:GetUpRoleIds()
        if not XTool.IsTableEmpty(upIds) then
            roles.Champion = upIds[1]
        end
        local blueTeam = configControl:GetRaceTeamById(teamColor.Blue)
        local redTeam = configControl:GetRaceTeamById(teamColor.Red)
        for _, roleId in ipairs(blueTeam.Characters) do
            if roleId > 0 and roleId ~= roles.Champion then
                roles[teamColor.Blue][#roles[teamColor.Blue] + 1] = roleId
            end
        end
        for _, roleId in ipairs(redTeam.Characters) do
            if roleId > 0 and roleId ~= roles.Champion then
                roles[teamColor.Red][#roles[teamColor.Red] + 1] = roleId
            end
        end
    else
        local roundId = self._Control:GetCurRound()
        for _, roleId in ipairs(self._Control:GetRoleIdsByRoundId(roundId)) do
            local teamCfg = configControl:GetRaceTeamByCharacterId(roleId)
            if teamCfg.Id == teamColor.Blue then
                roles[teamColor.Blue][#roles[teamColor.Blue] + 1] = roleId
            elseif teamCfg.Id == teamColor.Red then
                roles[teamColor.Red][#roles[teamColor.Red] + 1] = roleId
            else
                error("主界面角色所属队伍不是红队或蓝队：" .. tostring(roleId))
            end
        end
    end
    return roles
end

function XUiPanelRace3DCamera:_ApplyMainViewCharData(roles)
    self:_HideMainViewCharUnits()
    table.clear(self._RoleUnitById)
    local teamColor = XMVCA.XRace.Enum.TeamColor
    self._IsMainViewFinished = roles.Champion ~= nil
    local blueCount = #roles[teamColor.Blue]
    local redCount = #roles[teamColor.Red]
    if self._Control:IsAllMatchFinish() then
        local counts = self._Control:GetConfigControl():GetClientConfigs("MainFinishTeamShowCount")
        blueCount, redCount = tonumber(counts[1]), tonumber(counts[2])
    end

    local positions = self._Control:GetConfigControl():GetMainStandPositions(blueCount, redCount)
    if not positions then
        XLog.Error(string.format("RaceMainViewStandPos 未配置主界面站位组合：蓝队=%s，红队=%s", blueCount, redCount))
        return
    end
    local queue = {}
    self:_QueueMainTeamCharUnits(queue, positions[teamColor.Blue], roles[teamColor.Blue])
    self:_QueueMainTeamCharUnits(queue, positions[teamColor.Red], roles[teamColor.Red])
    if roles.Champion then
        local position = self._Control:GetConfigControl():GetIntClientConfig("MainWinnerPos")
        local unit = self._CharUnits[position]
        if not unit then
            XLog.Error("MainWinnerPos 冠军点位不存在：" .. tostring(position))
            return
        end
        queue[#queue + 1] = { unit, roles.Champion, true }
    end
    self:_ShowCamera(MainCam)
    if #queue > 0 then
        self._MainRoleLoadQueue = queue
        self._MainRoleLoadIndex = 1
        local delay = math.max(0, self._MainRoleLoadReadyTime - CS.UnityEngine.Time.realtimeSinceStartup)
        XScheduleManagerPro.ScheduleOnce(self._LoadNextMainRole, self, math.ceil(delay * XScheduleManagerPro.SECOND))
    end
end

---@return boolean
function XUiPanelRace3DCamera:IsMainViewFinished()
    return self._IsMainViewFinished == true
end

function XUiPanelRace3DCamera:_QueueMainTeamCharUnits(queue, positions, roleIds)
    XTool.Shuffle(roleIds)
    for i, position in ipairs(positions) do
        local roleId = roleIds[i]
        if roleId ~= nil then
            queue[#queue + 1] = { self._CharUnits[position], roleId, false }
        end
    end
end

function XUiPanelRace3DCamera:_LoadNextMainRole()
    local queue = self._MainRoleLoadQueue
    if not queue then
        return
    end

    local index = self._MainRoleLoadIndex
    local unit, roleId, isChampion = table.unpack(queue[index])
    unit:SetRoleId(roleId, isChampion)
    self._RoleUnitById[roleId] = unit
    if index < #queue then
        self._MainRoleLoadIndex = index + 1
        XScheduleManagerPro.ScheduleOnce(self._LoadNextMainRole, self, self._MainRoleLoadInterval)
    else
        self._MainRoleLoadQueue = nil
        self._MainRoleLoadIndex = nil
    end
end

function XUiPanelRace3DCamera:_CancelMainRoleLoading()
    if self._MainRoleLoadQueue then
        XScheduleManagerPro.UnSchedule(self._LoadNextMainRole, self)
        self._MainRoleLoadQueue = nil
        self._MainRoleLoadIndex = nil
    end
end

function XUiPanelRace3DCamera:_HideMainViewCharUnits()
    for _, unit in ipairs(self._CharUnits) do
        unit:SetVisible(false)
    end
end

function XUiPanelRace3DCamera:_GetPredictCharUnit()
    if not self._PredictCharUnit then
        self._PredictCharUnit = XUiPanelRace3DCameraCharUnit.New(self.RoleMatch.transform, self)
    end
    return self._PredictCharUnit
end

function XUiPanelRace3DCamera:_GetSettleCharUnit()
    if not self._SettleCharUnit then
        self._SettleCharUnit = XUiPanelRace3DCameraCharUnit.New(self.PanelSettleRoleModel.transform, self)
    end
    return self._SettleCharUnit
end

---@return number XEnumConst.Race.SceneType
function XUiPanelRace3DCamera:GetSceneType()
    return self._SceneType
end

function XUiPanelRace3DCamera:_LoadRole(node, roleId, isHideSelfCollider)
    self:_GetPredictCharUnit():Load(roleId, isHideSelfCollider)
end

function XUiPanelRace3DCamera:_LoadCar(node, roleId)
    self:_GetSettleCharUnit():Load(roleId)
end

---@param teamId number|nil nil 时隐藏队伍特效
function XUiPanelRace3DCamera:SetPredictTeamEffect(teamId)
    self.FxUiRacelmgRedTeam.gameObject:SetActiveEx(false)
    self.FxUiRacelmgBlueTeam.gameObject:SetActiveEx(false)
    if self._SceneType ~= SceneType.Predict then
        return
    end
    local teamColor = XMVCA.XRace.Enum.TeamColor
    if teamId == teamColor.Red then
        self.FxUiRacelmgRedTeam.gameObject:SetActiveEx(true)
    elseif teamId == teamColor.Blue then
        self.FxUiRacelmgBlueTeam.gameObject:SetActiveEx(true)
    end
end

function XUiPanelRace3DCamera:LoadOption()
    local path = self._Control:GetClientConfig("GuessOptionModel")
    local model = self.Option:LoadPrefab(path)
    model:SetLayerRecursively(NameToLayer("UiNear"))
    ---@type UnityEngine.Animator
    local anim = model:GetComponent(typeof(CS.UnityEngine.Animator))
    anim:Play("RaceCarIdle", 0, 0)
    --加载不等于显示：Option 节点加载后即收起（防进入瞬间模型闪现），显示由 ShowOption 驱动
    self.Option.gameObject:SetActiveEx(false)
end

function XUiPanelRace3DCamera:LookAt(roleId)
    if not roleId then
        return
    end
    
    self.Option.gameObject:SetActiveEx(false)
    self:SetModelActive(self._SceneType ~= SceneType.Settlement)
    self:_GetSettleCharUnit():SetVisible(self._SceneType == SceneType.Settlement)
    
    if self._SceneType == SceneType.Predict then
        self:_LoadRole(self.RoleMatch, roleId) --直接替换角色
        self:_ShowCamera(GuessRoleCam)
    elseif self._SceneType == SceneType.Settlement then
        self:_LoadCar(self.PanelSettleRoleModel, roleId)
        self:_ShowCamera(SettlementCam)
    end
end

function XUiPanelRace3DCamera:ShowOption()
    self.Option.gameObject:SetActiveEx(true)
    self:SetModelActive(false)
    self:_HideMainViewCharUnits()
    self:_ShowCamera(GuessOptionCam)
end

---模型节点显隐（显式接口：选中队伍等场景藏 / 选回角色时显；只管 RoleMatch 模型位——主界面站位组归 ShowRoundRole 管）
---@param isShow boolean
function XUiPanelRace3DCamera:SetModelActive(isShow)
    self:_GetPredictCharUnit():SetVisible(isShow)
end

---Option 场景节点显隐（与 SetModelActive 对称；梗项等无候选态恢复角色态表现时收 Option）
---@param isShow boolean
function XUiPanelRace3DCamera:SetOptionActive(isShow)
    self.Option.gameObject:SetActiveEx(isShow)
end

function XUiPanelRace3DCamera:_ShowCamera(cameraType, camIndex)
    self.UiMainCamFar.gameObject:SetActiveEx(cameraType == MainCam)
    self.UiMainCamNear.gameObject:SetActiveEx(cameraType == MainCam)
    self.UiChangeCamNearMatch.gameObject:SetActiveEx(cameraType == GuessRoleCam)
    self.UiChangeCamFarMatch.gameObject:SetActiveEx(cameraType == GuessRoleCam)
    self.UiChangeCamNearOption.gameObject:SetActiveEx(cameraType == GuessOptionCam)
    self.UiChangeCamFarOption.gameObject:SetActiveEx(cameraType == GuessOptionCam)
    self.UiChangeCamFarFightSettlement.gameObject:SetActiveEx(cameraType == SettlementCam)
    self.UiChangeCamNearFightSettlement.gameObject:SetActiveEx(cameraType == SettlementCam)

    --已废弃
    for i = 1, NodeCount do
        local farCam = self[string.format("UiChangeCamFar%s", i)]
        if not XTool.UObjIsNil(farCam) then
            farCam.gameObject:SetActiveEx(false)
        end

        local nearCam = self[string.format("UiChangeCamNear%s", i)]
        if not XTool.UObjIsNil(nearCam) then
            nearCam.gameObject:SetActiveEx(false)
        end
    end
end

function XUiPanelRace3DCamera:_SetViewPosToTransformLocalPosition(uiTransform, roleId)
    if XTool.UObjIsNil(self.UiNearCamera) then
        return
    end
    if self._SceneType == SceneType.Predict then
        if not XTool.UObjIsNil(self.RoleMatch) then
            CS.XUiHelper.SetViewPosToTransformLocalPosition(self.UiNearCamera, uiTransform, self.RoleMatch, self._Offset, self._Pivot)
        end
        return
    end
    local unit = self._RoleUnitById[roleId]
    if not unit then
        return
    end
    CS.XUiHelper.SetViewPosToTransformLocalPosition(self.UiNearCamera, uiTransform, unit.Transform, self._Offset, self._Pivot)
end

function XUiPanelRace3DCamera:OnDisable()
    self:_CancelMainRoleLoading()
end

function XUiPanelRace3DCamera:OnDestroy()
    self:_CancelMainRoleLoading()
    self._CharUnits = nil
end

return XUiPanelRace3DCamera
