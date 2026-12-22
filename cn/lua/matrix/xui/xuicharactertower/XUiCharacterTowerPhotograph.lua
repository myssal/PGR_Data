local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")
local XSignBoardPlayer = require("XCommon/XSignBoardPlayer")

---@class XUiCharacterTowerPhotograph : XLuaUi
local XUiCharacterTowerPhotograph = XLuaUiManager.Register(XLuaUi, "UiCharacterTowerPhotograph")

function XUiCharacterTowerPhotograph:OnAwake()
    self:RegisterUiEvents()
    local signBoardPlayer = XSignBoardPlayer.New(self, CS.XGame.ClientConfig:GetInt("SignBoardPlayInterval"), CS.XGame.ClientConfig:GetFloat("SignBoardDelayInterval"))
    local playerData = XMVCA.XFavorability:GetSignBoardPlayerData()
    signBoardPlayer:SetPlayerData(playerData)
    self.SignBoardPlayer = signBoardPlayer
end

function XUiCharacterTowerPhotograph:OnStart(signBoardActionId)
    self.SignBoardActionId = signBoardActionId
    local actionConfig = XMVCA.XFavorability:GetCharacterActionBySignBoardActionId(signBoardActionId)
    self.CurCharacterId = actionConfig.CharacterId
    self._SpecialActionConfig = XMVCA.XFavorability:GetSignBoardSpecialActionConfig(signBoardActionId)
    if self._SpecialActionConfig then
        self._PreviewFashionId = self:_GetPreviewFashionId(actionConfig)
        if not XMVCA.XSubPackage:CheckFashionDownloaded(self._PreviewFashionId) then
            self._SpecialActionConfig = nil
        end
    end
    self:InitLoadScene()
    self.Parent = self
    
    -- 名字
    self.TxtActionName.text = actionConfig.Name
end

function XUiCharacterTowerPhotograph:OnEnable()
    -- 重启计时器
    XScheduleManagerPro.UnSchedule(XUiCharacterTowerPhotograph._OnUpdateScheduleCb, self)
    XScheduleManagerPro.ScheduleForeverEx(XUiCharacterTowerPhotograph._OnUpdateScheduleCb, self, 0)

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnEnable()
    end

    self.Enable = true
    
    -- 播放动作
    self:ForcePlay(self.SignBoardActionId)
end

function XUiCharacterTowerPhotograph:Update()
    if not self.Enable then
        return
    end
    
    local dt = CS.UnityEngine.Time.deltaTime
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Update(dt)
    end
end

function XUiCharacterTowerPhotograph:OnDisable()
    if self._SpecialActionConfig then
        self:_StopSpecialAction()
    end
    XScheduleManagerPro.UnSchedule(XUiCharacterTowerPhotograph._OnUpdateScheduleCb, self)

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnDisable()
    end

    self.Enable = false
end

function XUiCharacterTowerPhotograph:OnDestroy()
    XScheduleManagerPro.UnSchedule(XUiCharacterTowerPhotograph._OnUpdateScheduleCb, self)

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnDestroy()
    end
end

function XUiCharacterTowerPhotograph:InitLoadScene()
    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local curSceneTemplate = XDataCenter.PhotographManager.GetSceneTemplateById(curSceneId)
    local curSceneUrl, modelUrl = XSceneModelConfigs.GetSceneAndModelPathById(curSceneTemplate.SceneModelId)
    self:LoadUiScene(curSceneUrl, modelUrl, handler(self, self.OnUiSceneLoaded), false)
end

function XUiCharacterTowerPhotograph:OnUiSceneLoaded()
    --self:SetGameObject()
    self:InitSceneRoot()
    self:UpdateRoleModel(self.CurCharacterId)
    self:UpdateCamera()
end

function XUiCharacterTowerPhotograph:InitSceneRoot()
    local root = self.UiModelGo.transform
    self.CameraFar = self:FindVirtualCamera("CamFarMain")
    self.CameraNear = self:FindVirtualCamera("CamNearMain")
    self.UiModelParent = root:FindTransform("UiModelParent")
    self.ChangeActionEffect = root:FindTransform("ChangeActionEffect")
    self.RoleModel = XUiPanelRoleModel.New(self.UiModelParent, self.Name, true, true, false, true, nil, nil, true)
end

function XUiCharacterTowerPhotograph:UpdateRoleModel(characterId)
    XDataCenter.DisplayManager.UpdateRoleModel(self.RoleModel, characterId, nil, self._PreviewFashionId)
    self.RoleAnimator = self.RoleModel:GetAnimator()
end

function XUiCharacterTowerPhotograph:UpdateCamera()
    self.CameraFar.gameObject:SetActiveEx(true)
    self.CameraNear.gameObject:SetActiveEx(true)
end

function XUiCharacterTowerPhotograph:ForcePlay(signBoardActionId)
    local config = XMVCA.XFavorability:GetSignBoardConfigById(signBoardActionId)
    if self.SignBoardPlayer:GetInterruptDetection() and self.SignBoardPlayer.PlayerData.PlayingElement.Id ~= config.Id then
        self:PlayChangeActionEffect()
    end
    self:ChangeAnimationState(false)
    self:SetBtnPlayState(false)
    XScheduleManager.ScheduleNextFrame(function()
        self.SignBoardPlayer:ForcePlayCross(config)
    end)
    self.SignBoardPlayer:SetInterruptDetection(true)
end

function XUiCharacterTowerPhotograph:Replay()
    if not XTool.IsNumberValid(self.SignBoardActionId) then
        return
    end
    if self._SpecialActionConfig then
        self:_StopSpecialAction()
    else
        self.SignBoardPlayer:Stop()
    end
    self:ForcePlay(self.SignBoardActionId)
end

function XUiCharacterTowerPhotograph:PlayCross(element)
    if not element then
        return
    end
    if self._SpecialActionConfig then
        self._IsSpecialActionWaiting = false
        self.TxtActionName.text = element.SignBoardConfig.Content
    end
    self:RefreshAction(true, self.SignBoardActionId ~= nil)
    if element.SignBoardConfig.CvId and element.SignBoardConfig.CvId > 0 then
        if element.CvType then
            self.PlayingCv = XLuaAudioManager.PlayCvWithCvType(element.SignBoardConfig.CvId, element.CvType)
        else
            self.PlayingCv = XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.Voice, element.SignBoardConfig.CvId)
        end
    end

    local actionId = element.SignBoardConfig.ActionId
    if actionId then
        self.RoleModel:PlayAnimaCross(actionId, true)
        self.RoleModel:LoadCharacterUiEffect(tonumber(element.SignBoardConfig.RoleId), actionId)
        -- 按预览模型实际加载的涂装查表，兼容未下载时的默认模型。
        local pid = string.format("%s%s", self.RoleModel.NowFashionId, actionId)
        local targetNodeEffectMappingConfig = XMVCA.XCharacter:GetModelCharacterModelNodeEffectMapping()[pid]
        if targetNodeEffectMappingConfig then
            self.RoleModel:SetCharacterModelNodeEffectMappingPrefab(targetNodeEffectMappingConfig)
        end
    end
end

--停止
function XUiCharacterTowerPhotograph:OnStop(playingElement, force)
    if self.RoleModel then
        self.RoleModel:StopAllManagedAudio()
        self.RoleModel:DisposeCharacterModelNodeEffectMappingPrefab()
    end

    if self.PlayingCv then
        self.PlayingCv:Stop()
        self.PlayingCv = nil
    end
    if self._SpecialActionConfig then
        self:_OnSpecialActionStop(playingElement, force)
        return
    end
    self:RefreshAction(false, self.SignBoardActionId ~= nil)
    if playingElement then
        self.RoleModel:StopAnima(playingElement.SignBoardConfig.ActionId, force)
        self.RoleModel:LoadCurrentCharacterDefaultUiEffect()
    end
    self.SignBoardPlayer:SetInterruptDetection(false)
end

function XUiCharacterTowerPhotograph:PlayChangeActionEffect()
    if self.ChangeActionEffect then
        self.ChangeActionEffect.gameObject:SetActive(false)
        self.ChangeActionEffect.gameObject:SetActive(true)
    end
end

function XUiCharacterTowerPhotograph:ChangeAnimationState(pause)
    if not self.RoleAnimator then
        return
    end
    local speed
    if pause then
        speed = 0
        self.RoleModel:PauseCurrentAnimationSfx()
        self.SignBoardPlayer:Pause()
        if self.PlayingCv then
            self.PlayingCv:Pause()
        end
    else
        speed = 1
        self.RoleModel:ResumeCurrentAnimationSfx()
        self.SignBoardPlayer:Resume()
        if self.PlayingCv then
            self.PlayingCv:Resume()
        end
    end
    self.RoleAnimator.speed = speed
    self.RoleModel:SetUiEffectPaused(pause)
end

-- 播放场景动画
function XUiCharacterTowerPhotograph:PlaySceneAnim(element)
    if not element then
        return
    end
    local animRoot = self.UiModelGo.transform
    local sceneId = XDataCenter.PhotographManager.GetCurSelectSceneId()
    local sighBoardId = element.SignBoardConfig.Id
    XMVCA.XFavorability:LoadSceneAnim(animRoot, self.CameraFar, self.CameraNear, nil, nil, sceneId, sighBoardId, self)
    XMVCA.XFavorability:SceneAnimPlay()
end

function XUiCharacterTowerPhotograph:RefreshAction(isPlaying, cacheAnim)
    self.BtnPaly.gameObject:SetActiveEx(isPlaying)
    self.BtnAgain.gameObject:SetActiveEx(cacheAnim)
    if self.TxtActionName then
        self.TxtActionName.gameObject:SetActiveEx(isPlaying or cacheAnim)
    end
    self:SetBtnPlayState(self.SignBoardPlayer.Status == 3)
end

function XUiCharacterTowerPhotograph:SetBtnPlayState(select)
    self.BtnPaly:SetButtonState(select and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiCharacterTowerPhotograph:RegisterUiEvents()
    XUiHelper.RegisterClickEvent(self, self.BtnBack, self.OnBtnBackClick)
    XUiHelper.RegisterClickEvent(self, self.BtnPaly, self.OnBtnPalyClick)
    XUiHelper.RegisterClickEvent(self, self.BtnAgain, self.OnBtnAgainClick)
end

function XUiCharacterTowerPhotograph:OnBtnBackClick()
    self:Close()
end

function XUiCharacterTowerPhotograph:OnBtnPalyClick()
    self:ChangeAnimationState(self.BtnPaly:GetToggleState())
end

function XUiCharacterTowerPhotograph:OnBtnAgainClick()
    self:Replay()
end

-- 特殊动作预览使用解锁条件里的目标涂装，不改变玩家实际穿戴。
function XUiCharacterTowerPhotograph:_GetPreviewFashionId(actionConfig)
    for _, conditionId in ipairs(actionConfig.UnlockCondition) do
        local condition = XConditionManager.GetConditionTemplate(conditionId)
        -- 13119：使用指定涂装且资源已下载，Params[1] 为目标涂装 Id。
        if condition.Type == 13119 then
            return condition.Params[1]
        end
    end
    return 0
end

function XUiCharacterTowerPhotograph:_OnSpecialActionStop(playingElement, force)
    self.SignBoardPlayer:SetInterruptDetection(false)
    if playingElement and playingElement.Id == self.SignBoardActionId and not force then
        -- 休怠自然结束，让状态机进入 stand2，保留镜头及暂停按钮。
        self._IsSpecialActionWaiting = true
        self:RefreshAction(true, true)
        XLuaUiManager.Open("UiFullScreenSpecialActionTip", self._SpecialActionConfig,
            handler(self, self.ForcePlay), false)
        return
    end

    if playingElement then
        self.RoleModel:StopAnima(playingElement.SignBoardConfig.ActionId, force)
        self.RoleModel:LoadCurrentCharacterDefaultUiEffect()
    end
    self.RoleModel:PlayDefaultStandAnima()
    local actionConfig = XMVCA.XFavorability:GetCharacterActionBySignBoardActionId(self.SignBoardActionId)
    self.TxtActionName.text = actionConfig.Name
    self:RefreshAction(false, true)
end

function XUiCharacterTowerPhotograph:_StopSpecialAction()
    local isWaiting = self._IsSpecialActionWaiting
    self:ChangeAnimationState(false)
    self._IsSpecialActionWaiting = false
    if XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip") then
        XLuaUiManager.Close("UiFullScreenSpecialActionTip")
    end
    self.SignBoardPlayer:Stop(true, true)
    -- stand2 阶段已没有 PlayingElement，需要单独恢复镜头。
    if isWaiting then
        XMVCA.XFavorability:SceneAnimStop()
    end
end

function XUiCharacterTowerPhotograph:_OnUpdateScheduleCb()
    self:Update()
end

return XUiCharacterTowerPhotograph
