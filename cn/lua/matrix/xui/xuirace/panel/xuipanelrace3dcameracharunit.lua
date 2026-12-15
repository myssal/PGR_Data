---@class XUiPanelRace3DCameraCharUnit : XUiNode
---@field _Control XRaceControl
---@field Parent XUiPanelRace3DCamera
---@field EffectRole UnityEngine.Transform
---@field Input UnityEngine.Transform
---@field private _Model UnityEngine.Transform
---@field private _Animator UnityEngine.Animator
local XUiPanelRace3DCameraCharUnit = XClass(XUiNode, "XUiPanelRace3DCameraCharUnit")

local SceneType = XEnumConst.Race.SceneType
local NameToLayer = CS.UnityEngine.LayerMask.NameToLayer
local RandomActionInterval = 123

function XUiPanelRace3DCameraCharUnit:OnStart()
    if self.Parent:GetSceneType() == SceneType.Main then
        self:_BuildUIEvent(true)
    end
end

function XUiPanelRace3DCameraCharUnit:OnEnable()
    self:_StartActionTimer()
end

function XUiPanelRace3DCameraCharUnit:OnDisable()
    self:_StopActionTimer()
end

function XUiPanelRace3DCameraCharUnit:OnDestroy()
    if self.Parent:GetSceneType() == SceneType.Main then
        self:_BuildUIEvent(false)
    end
    self:_StopActionTimer()
    self._Model = nil
    self._Animator = nil
end

--region ui event

function XUiPanelRace3DCameraCharUnit:_BuildUIEvent(flag)
    if flag then
        self._InputHandler = self.Input:GetComponent(typeof(CS.XGoInputHandler))
        self._ClickCallback = handler(self, self._OnClick)
        self._InputHandler:AddPointerClickListener(self._ClickCallback)
    else
        self._InputHandler:RemoveAllListeners()
        self._ClickCallback = nil
        self._InputHandler = nil
    end
end

function XUiPanelRace3DCameraCharUnit:_OnClick()

end

--endregion

---@param roleId number
---@param isChampion boolean
function XUiPanelRace3DCameraCharUnit:SetRoleId(roleId, isChampion)
    self:Open()
    self:SetDisplay(false)
    self.EffectRole.gameObject:SetActiveEx(true)
    self._IsChampion = isChampion
    self:Load(roleId, true, isChampion)
    self:SetDisplay(true)
end

---@param roleId number
---@param isHideSelfCollider boolean|nil
---@param isChampion boolean|nil
function XUiPanelRace3DCameraCharUnit:Load(roleId, isHideSelfCollider, isChampion)
    local sceneType = self.Parent:GetSceneType()
    self:Open()
    self:_StopActionTimer()
    self._IsPredictActionFinished = true
    self._RoleId = roleId
    local characterCfg = self._Control:GetRaceCharacterById(roleId)
    if sceneType == SceneType.Settlement then
        self:_LoadCar(characterCfg)
        return
    end

    self._Model = self.Transform:LoadPrefab(characterCfg.CharacterModel)
    self:_SetupModel(self._Model)
    self._Animator = self._Model:GetComponent(typeof(CS.UnityEngine.Animator))
    self._Animator.applyRootMotion = false
    if isHideSelfCollider then
        self:_DisableCollider()
    end
    self._StateNames = self:_GetActionNameList()
    local randomTime = self:_GetActionRandomTime()
    self._MinTime = tonumber(randomTime[1]) or 100
    self._MaxTime = tonumber(randomTime[2]) or self._MinTime
    self._TimeLeft = math.random(self._MinTime, self._MaxTime)
    self._IsActionPlaying = false
    self._StateName = "Stand02"
    if sceneType == SceneType.Main and isChampion then
        self:_LoadChampionEffect()
    end
    self:_StartActionTimer()
end

---@param isShow boolean
function XUiPanelRace3DCameraCharUnit:SetVisible(isShow)
    if isShow then
        self:Open()
    else
        self:Close()
    end
end

---@return string[]
function XUiPanelRace3DCameraCharUnit:_GetActionNameList()
    local configControl = self._Control:GetConfigControl()
    if self.Parent:GetSceneType() == SceneType.Predict then
        return configControl:GetClientConfigs("RacePredictAnims")
    end
    if self._Control:IsAllMatchFinish() then
        if self._IsChampion then
            return configControl:GetClientConfigs("MainViewFinishWinnererAnims")
        else
            return configControl:GetClientConfigs("MainViewFinishLosserAnims")
        end
    else
        return configControl:GetClientConfigs("RaceMainRoleStateName")
    end
end

---@return string[]
function XUiPanelRace3DCameraCharUnit:_GetActionRandomTime()
    local configControl = self._Control:GetConfigControl()
    if self.Parent:GetSceneType() == SceneType.Predict then
        return configControl:GetClientConfigs("RacePredictAnimsRandomTime")
    end
    if self._Control:IsAllMatchFinish() then
        if self._IsChampion then
            return configControl:GetClientConfigs("MainViewFinishWinnererTime")
        else
            return configControl:GetClientConfigs("MainViewFinishLosserAnimTime")
        end
    else
        return configControl:GetClientConfigs("RaceMainRoleRandomTime")
    end
end

function XUiPanelRace3DCameraCharUnit:_SetupModel(model)
    model:SetLayerRecursively(NameToLayer("UiNear"))
    CS.XShadowHelper.AddShadow(model.gameObject, true)
    -- 朝向 + 位置强制归零：朝向/位置统一由站位节点（prefab 预设）决定。
    -- 角色 prefab 根节点若自带 localRotation/localPosition（美术导出偏移），实例化后会叠加到站位节点上，
    -- 表现为偶现错位、背身，以及和相邻角色模型重叠（两个小人挤一起）。归零后模型严格贴合站位节点。
    -- XTool.SetLocalRotation/SetLocalPosition 在 C# 侧复用静态缓存，Lua 只传数字，零 GC。
    -- 结算页 _LoadCar 后续会用 localEulerAngles(90,0,0) 覆盖旋转，不受影响。
    XTool.SetLocalRotation(model, 0, 0, 0)
    XTool.SetLocalPosition(model, 0, 0, 0)
end

function XUiPanelRace3DCameraCharUnit:_DisableCollider()
    local bip001 = self._Model:FindTransform("Bip001")
    if not XTool.UObjIsNil(bip001) then
        local collider = bip001:GetComponent("CapsuleCollider")
        if not XTool.UObjIsNil(collider) then
            collider.enabled = false
        end
    end
end

function XUiPanelRace3DCameraCharUnit:_LoadChampionEffect()
    local configControl = self._Control:GetConfigControl()
    local effectRoot = CS.UnityEngine.GameObject("ChamptionEffect")
    effectRoot.transform:SetParent(self._Model.transform, false)
    effectRoot:SetLayerRecursively(NameToLayer("UiNear"))
    local effect = effectRoot:LoadPrefab(configControl:GetClientConfig("FxHuangguan"))
    effect:SetLayerRecursively(NameToLayer("UiNear"))
    effect.transform.localPosition = Vector3(0, configControl:GetIntClientConfig("FxHuangguanOffsetY"), 0)
end

function XUiPanelRace3DCameraCharUnit:_LoadCar(characterCfg)
    self._Model = self.Transform:LoadPrefab(characterCfg.CarModel)
    self:_SetupModel(self._Model)
    local carAnim = self._Model:GetComponent(typeof(CS.UnityEngine.Animator))
    carAnim.applyRootMotion = false
    local charRoot = self._Model.transform:Find("Root")
    local charGo = charRoot:LoadPrefab(characterCfg.CharacterModel)
    self:_SetupModel(charGo)
    charGo.transform.localEulerAngles = Vector3(90, 0, 0)
    self._Animator = charGo:GetComponent(typeof(CS.UnityEngine.Animator))
    self._Animator.runtimeAnimatorController = CS.LoadHelper.LoadUiController(characterCfg.AnimPath, self._Animator.gameObject)
    self._Animator.applyRootMotion = false
end

function XUiPanelRace3DCameraCharUnit:_StartActionTimer()
    if not self._Animator then
        return
    end
    local sceneType = self.Parent:GetSceneType()
    if (sceneType == SceneType.Main or sceneType == SceneType.Predict) and self._TimeLeft then
        XScheduleManagerPro.ScheduleForever(XUiPanelRace3DCameraCharUnit._OnRandomActionTick, self, RandomActionInterval)
    end
end

function XUiPanelRace3DCameraCharUnit:_StopActionTimer()
    XScheduleManagerPro.UnSchedule(XUiPanelRace3DCameraCharUnit._OnPredictActionTick, self)
    XScheduleManagerPro.UnSchedule(XUiPanelRace3DCameraCharUnit._OnRandomActionTick, self)
end

function XUiPanelRace3DCameraCharUnit:_OnPredictActionTick()
    if not self._Animator.gameObject.activeInHierarchy then
        return
    end
    local info = self._Animator:GetCurrentAnimatorStateInfo(0)
    if (info:IsName("Greet01") and info.normalizedTime >= 1) or not info:IsName("Greet01") then
        self._Animator:CrossFade("Stand02", 0.2, 0)
        self._IsPredictActionFinished = true
        self:_StopActionTimer()
    end
end

function XUiPanelRace3DCameraCharUnit:_OnRandomActionTick()
    if not self._Animator.gameObject.activeInHierarchy then
        return
    end
    self._TimeLeft = self._TimeLeft - RandomActionInterval
    if self._TimeLeft > 0 then
        return
    end
    local info = self._Animator:GetCurrentAnimatorStateInfo(0)
    if (info:IsName(self._StateName) and info.normalizedTime >= 1) or not info:IsName(self._StateName) then
        if not self._IsActionPlaying then
            self._IsActionPlaying = true
            self._StateName = self._StateNames[math.random(1, #self._StateNames)]
            self._TimeLeft = RandomActionInterval * 4
        else
            self._IsActionPlaying = false
            self._StateName = "Stand02"
            self._TimeLeft = math.random(self._MinTime, self._MaxTime)
        end
        self._Animator:CrossFade(self._StateName, 0.2, 0)
    end
end

return XUiPanelRace3DCameraCharUnit
