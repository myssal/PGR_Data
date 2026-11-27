local XUiBattery = require("XUi/XUiBuyAsset/XUiBattery")
---@class XUiFavorabilityNew:XLuaUi
local XUiFavorabilityNew = XLuaUiManager.Register(XLuaUi, "UiFavorabilityNew")
-- 看板宿主身份：配表 IsUseSelfUiAnims 列与场景动画 prefab Animation 节点名均以本界面名为键
XUiFavorabilityNew.SignBoardUiName = XEnumConst.Favorability.XSignBoardUiName.UiFavorabilityNew
local XUiPanelSignBoard = require("XUi/XUiMain/XUiChildView/XUiPanelSignBoard")
local XUiPanelFavorabilityMain =require("XUi/XUiFavorability/XUiPanelFavorabilityMain")
local XUiPanelFavorabilityExchangeRole=require("XUi/XUiFavorability/XUiPanelFavorabilityExchangeRole")

local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")

local XFavorabilityType = {
    UILikeMain = 1,
    UILikeSwitchRole = 2,
    UILikeFile = 3,
    UILikePlot = 4,
    UILikeGift = 5,
}

local FuncType = {
    Auido = 1,
    Action = 2,
}

local XQualityManager = CS.XQualityManager.Instance
local LowPowerValue = CS.XGame.ClientConfig:GetFloat("UiMainLowPowerValue")
local DateStartTime = CS.XGame.ClientConfig:GetString("BackgroundChangeTimeStr")
local DateEndTime = CS.XGame.ClientConfig:GetString("BackgroundChangeTimeEnd")
local BatteryComponent = CS.XUiBattery

--region 生命周期

function XUiFavorabilityNew:OnAwake()
    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local curSceneTemplate = XDataCenter.PhotographManager.GetSceneTemplateById(curSceneId)
    local curSceneUrl, _ = XSceneModelConfigs.GetSceneAndModelPathById(curSceneTemplate.SceneModelId)
    local modelUrl = self:GetDefaultUiModelUrl()
    ---@type XUiPanelSwitchableSceneAnim
    self.SwitchableScene = require("XUi/XUiSwitchableScene/XUiPanelSwitchableSceneAnim").New(self)
    -- 好感度界面只展示平静/风云场景的当前状态，不响应陀螺仪。
    self.SwitchableScene:SetCalmStormOptions({ DisableGyro = true })
    self:LoadUiScene(curSceneUrl, modelUrl, function() self:OnUiSceneLoaded() end, false)
    self.ThemeCtrl=XUiMainPanelBase.New(self.PanelTheme,self)
    self.ThemeCtrl:InitTheme(self.PanelTheme.transform)
end


function XUiFavorabilityNew:OnStart(characterId)
    if XTool.IsNumberValid(characterId) then
        if XMVCA.XCharacter:IsOwnCharacter(characterId) then
            self:SetCurrFavorabilityCharacter(characterId)
        end
    end
    self.CvType = CS.XAudioManager.CvType
    self:OpenMainView(true)

    self.CurShowFuncType = FuncType.Auido
    self.IsCurShowAudioType = true
    self._Control:BoardMutualRequest()

    local curCharacterId = self:GetCurrFavorabilityCharacter()
    
    self.RedPointSwitchId = self:AddRedPointEvent(self.ImgReddot, nil, self, { XRedPointConditions.Types.CONDITION_FAVORABILITY_RED }, { CharacterId = curCharacterId })
end

function XUiFavorabilityNew:OnEnable()
    if self.SignBoard then
        self.SignBoard:OnEnable()
    end
    self:RefreshSelectedModel()
    if self.FavorabilityMain then
        self.FavorabilityMain:UpdateAllInfos()
    end
    XMVCA.XFavorability:AddRoleActionUiAnimListener(self)

    -- 开启时钟
    self.ClockTimer = XUiHelper.SetClockTimeTempFun(self)
    XUiHelper.SetSceneAnimHandler(self)

    --刷新主题
    self:UpdateTheme()
    self.SwitchableScene:Resume()
end

function XUiFavorabilityNew:OnDisable()
    if self.SignBoard then
        self.SignBoard:OnDisable()
    end
    XMVCA.XFavorability:RemoveRoleActionUiAnimListener(self)

    -- 关闭时钟
    if self.ClockTimer then
        XUiHelper.StopClockTimeTempFun(self, self.ClockTimer)
        self.ClockTimer = nil
    end
    self.SwitchableScene:Stop()
end

function XUiFavorabilityNew:OnDestroy()
    if self.SignBoard then
        self.SignBoard:OnDestroy()
    end

    self.SwitchableScene:OnDestory()
    self.FavorabilityMain:OnClose()
    self.CurrentCharacterId = nil
end
--endregion

--region 初始化
function XUiFavorabilityNew:InitUiAfterAuto()
    local characterId = self:GetCurrFavorabilityCharacter()
    characterId = (characterId == nil) and XDataCenter.DisplayManager.GetDisplayChar().Id or characterId
    self:SetCurrFavorabilityCharacter(characterId)
    self.PanelFavorabilityExchangeRole.gameObject:SetActiveEx(false)
    ---@type XUiPanelFavorabilityExchangeRole
    self.FavorabilityChangeRole = XUiPanelFavorabilityExchangeRole.New(self.PanelFavorabilityExchangeRole, self)
    ---@type XUiPanelSignBoard
    self.SignBoard = XUiPanelSignBoard.New(self.PanelFavorabilityBoard, self, XUiPanelSignBoard.SignBoardOpenType.FAVOR)
    self.SignBoard.OperateTrigger = false
    self.SignBoard:SetAutoPlay(true)
    self.SignBoard.SignBoardPlayer:IgnoreInteractionAnim()
    ---@type XUiPanelFavorabilityMain
    self.FavorabilityMain = XUiPanelFavorabilityMain.New(self.PanelFavorabilityMain, self)
    self.FavorabilityMain:Close()
    ---@type XUiPanelCharacterCG
    self.FavorabilityCG = require("XUi/XUiCharacterCG/XUiPanelCharacterCG").New(self.PanelVideo, self)
    self.FavorabilityCG:SetDestroyOnStopWithoutLanguagePreparing(true)

    self._CGFinishCallBack = function()
        self.SwitchableScene:OnVideoEnd()
    end

    self.FavorabilityCG:AddVideoDestroyCallBack(self._CGFinishCallBack)

    self.BtnMask.CallBack = function() self:OnBtnMaskClick() end
    self.BtnSwitch.CallBack = function() self:OnBtnSwitchClick() end
end

--endregion

--region 数据更新
function XUiFavorabilityNew:UpdateTheme()
    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local theme = XUiConfigs.GetUiTheme(curSceneId)

    local colors = {}
    for _, colorStr in ipairs(theme.Color) do
        local color = XUiHelper.Hexcolor2Color(colorStr)
        table.insert(colors, color)
    end

    ---@type ThemeData
    local themeTemplate = {
        Colors = colors,
        Backgrounds = theme.Background,
        Effects = theme.Effect,
    }
    self.ThemeCtrl:UpdateTheme(themeTemplate)
end

function XUiFavorabilityNew:SetCurrFavorabilityCharacter(characterId)
    self.CurrentCharacterId = characterId
end

function XUiFavorabilityNew:SetWhetherPlayChangeActionEffect(value)
    self.WhetherPlayChangeActionEffect = value
end

-- [更换模型]
function XUiFavorabilityNew:ChangeCharacterModel(templateId)
    self.SignBoard:SetDisplayCharacterId(templateId)
    self.SignBoard:RefreshCharacterModelById(templateId)
    self.SignBoard:ResetPlayList(true)
end

function XUiFavorabilityNew:RefreshSelectedModel()
    local characterId = self:GetCurrFavorabilityCharacter()
    characterId = (characterId == nil) and XDataCenter.DisplayManager.GetDisplayChar().Id or characterId
    self:SetCurrFavorabilityCharacter(characterId)
    self:ChangeCharacterModel(characterId)
end
--endregion 

--region 数据处理
function XUiFavorabilityNew:GetCurrFavorabilityCharacter()
    return self.CurrentCharacterId
end

-- [打开main:isAnim是否伴随动画]
function XUiFavorabilityNew:OpenMainView(isAnim)
    self:RefreshSelectedModel()

    self.FavorabilityMain:Open()
    if isAnim then
        self.FavorabilityMain:RefreshDatas()
    else
        self.FavorabilityMain:UpdateDatas()
    end
    self.LastViewType = self.CurrViewType or XFavorabilityType.UILikeMain
    local characterId = self:GetCurrFavorabilityCharacter()
    XRedPointManager.Check(self.RedPointSwitchId, { CharacterId = characterId })
end

function XUiFavorabilityNew:UpdateCamera(isChangeRoleOpen)
    self.PanelCamFarMain.gameObject:SetActiveEx(true)
    self.PanelCamFarrExchange.gameObject:SetActiveEx(not isChangeRoleOpen)
    self.PanelCamNearrExchange.gameObject:SetActiveEx(isChangeRoleOpen)
end

function XUiFavorabilityNew:UpdateBeginCamera(isOpen)
    self.PanelCamFarrBegin.gameObject:SetActiveEx(isOpen)
    self.PanelCamNearBegin.gameObject:SetActiveEx(not isOpen)
end

function XUiFavorabilityNew:OnResume(value)
    local curselectCharacterId = value.CurrentCharacterId
    if curselectCharacterId then
        self:SetCurrFavorabilityCharacter(curselectCharacterId)
    end
    self.FavorabilityMain:UpdateResume(value)
end

function XUiFavorabilityNew:OnGetEvents()
    return { 
        XEventId.EVENT_FAVORABILITY_MAIN_REFRESH, 
        XEventId.EVENT_FAVORABILITY_RUMORS_PREVIEW, 
        XEventId.EVENT_FAVORABILITY_ON_GIFT_CHANGED, 
        CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYING,
        CS.XEventId.EVENT_VIDEO_ACTION_STOP,
        CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYEND,
        CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_STOP_WITHOUT_LANGUAGEPREPARING
    }
end
--endregion

--region 事件

-- [预览]
function XUiFavorabilityNew:OnPreView(previewArgs)
    if previewArgs and previewArgs[1] then
        self.PanelPreView.gameObject:SetActiveEx(true)
        self:SetUiSprite(self.ImgPreview, previewArgs[1])
    end
end

-- [标记显示的界面]
function XUiFavorabilityNew:ChangeViewType(currViewType)
    self.LastViewType = self.CurrViewType
    self.CurrViewType = currViewType
end

-- [获取剧情界面类型]
function XUiFavorabilityNew:GetCurUILikePlotType()
    return XFavorabilityType.UILikePlot
end

-- [设置互动界面类型]
function XUiFavorabilityNew:SetCurShowFuncType(funcType)
    self.CurShowFuncType = funcType
    self.IsCurShowAudioType = funcType == FuncType.Auido
end

function XUiFavorabilityNew:PlayChangeActionEffect()
    if self.ChangeActionEffect and self.WhetherPlayChangeActionEffect then
        self.ChangeActionEffect.gameObject:SetActiveEx(false)
        self.ChangeActionEffect.gameObject:SetActiveEx(true)
    end
    self.WhetherPlayChangeActionEffect = false
end

function XUiFavorabilityNew:OnReleaseInst()
    return self.FavorabilityMain:GetReleaseData()
end

function XUiFavorabilityNew:OnNotify(evt, ...)
    local args = { ... }

    if evt == XEventId.EVENT_FAVORABILITY_MAIN_REFRESH then
        self.FavorabilityMain:UpdateAllInfos(true)
        self:OnCurrentCharacterFavorabilityLevelChanged(args[1])
    elseif evt == XEventId.EVENT_FAVORABILITY_RUMORS_PREVIEW then
        self:OnPreView(args)

    elseif evt == XEventId.EVENT_FAVORABILITY_ON_GIFT_CHANGED then
        self.FavorabilityMain:UpdatePreviewExp(args)
    elseif evt == CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYING then
        self.SwitchableScene:OnVideoStart()
        self.FavorabilityCG:OnCGPlay()
    elseif evt == CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYEND  or evt == CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_STOP_WITHOUT_LANGUAGEPREPARING then
        self.FavorabilityCG:OnCGStop()
    end
end


function XUiFavorabilityNew:OnBtnMainUIClick()
    self:SetCurrFavorabilityCharacter(nil)
    XLuaUiManager.RunMain()
end

function XUiFavorabilityNew:OnBtnMaskClick()
    self.PanelPreView.gameObject:SetActiveEx(false)
end

-- [打开切换角色]
function XUiFavorabilityNew:OpenChangeRoleView()
    self:CloseOtherViewWhenExchagneRoleOpen(self.CurrViewType)
    self.FavorabilityChangeRole:Open()
    self.FavorabilityChangeRole:RefreshDatas()
    self:ChangeViewType(XFavorabilityType.UILikeSwitchRole)
    self:UpdateCamera(true)
    self.FavorabilityMain:SetTopControlActive(false)
    self.FavorabilityMain:SetPanelBgActive(false)
    --策划要求开启切换角色时不能播放动作
    self:PauseCvContent()
    self:PlaySaftyAnimation("CharacterExchangeEnable")
end

-- [关闭切换角色,回到上一个界面]
function XUiFavorabilityNew:CloseChangeRoleView()
    --界面关闭恢复状态
    self:ResumeCvContent()
    self:SetWhetherPlayChangeActionEffect(false)
    self:PlaySaftyAnimation("CharacterExchangeDisable", function()
        self.FavorabilityChangeRole:Close()
        self:OpenOtherViewWhenExchangeRoleClose(self.LastViewType)
        --  self.FavorabilityMain:UpdateAllInfos()
        self.FavorabilityMain:SetTopControlActive(true)
        self.FavorabilityMain:SetPanelBgActive(true)
    end)
end

-- [打开档案界面]
function XUiFavorabilityNew:OpenInformationView()
    self:ChangeViewType(XFavorabilityType.UILikeFile)
end

-- [打开礼物界面]
function XUiFavorabilityNew:OpenGiftView()
    self:ChangeViewType(XFavorabilityType.UILikeGift)
end

-- [关闭换人界面时打开上一个界面]
function XUiFavorabilityNew:OpenOtherViewWhenExchangeRoleClose(lastViewType)
    self.FavorabilityMain:OpenFuncBtns()
    self:OpenMainView()
    self:ChangeViewType(lastViewType)
end

-- [打开换人界面时关闭其他界面]CloseOtherViewWhenExchagneRoleOpen
function XUiFavorabilityNew:CloseOtherViewWhenExchagneRoleOpen()
    self.FavorabilityMain:CloseFuncBtns()
end

-- [切换角色]
function XUiFavorabilityNew:OnBtnSwitchClick()
    self:SetWhetherPlayChangeActionEffect(false)
    self:StopCvContent()
    self:OpenChangeRoleView()
end

function XUiFavorabilityNew:PlayCvContent(cvId, cvType)

    if not self.SignBoard then return end
    self.SignBoard:Stop()
    self.SignBoard:Freeze()
    self.SignBoard:ShowContent(cvId, cvType)
end

function XUiFavorabilityNew:StopCvContent()
    if not self.SignBoard then return end
    self.SignBoard:CvStop()
end

function XUiFavorabilityNew:PauseCvContent()
    if not self.SignBoard then return end
    self.SignBoard:Freeze()
end

function XUiFavorabilityNew:ResumeCvContent()
    if not self.SignBoard then return end
    self.SignBoard:Resume()
end

function XUiFavorabilityNew:OnCurrentCharacterFavorabilityLevelChanged()
    local characterId = self:GetCurrFavorabilityCharacter()
    local favorUp = XMVCA.XFavorability:GetSignBoardConfigByRoldIdAndCondition(characterId, XEnumConst.Favorability.XSignBoardEventType.FAVOR_UP)
    favorUp = self._Control:FilterSignBoardActionsByFavorabilityUnlock(favorUp)
    if favorUp and #favorUp > 0 and (not self.SignBoard:IsPlaying()) then
        local index = math.random(1, #favorUp)
        self.SignBoard:ForcePlay(favorUp[index].Id)
    end
end

function XUiFavorabilityNew:PlaySubTabAnim()
    --self:PlaySaftyAnimation("YeMianTwo")
end

function XUiFavorabilityNew:PlayBaseTabAnim()
    --self:PlaySaftyAnimation("YeMianOne")
end

function XUiFavorabilityNew:PlaySaftyAnimation(animName, endCb, startCb)
    self:PlayAnimation(animName, function()
        if endCb then
            endCb()
        end
        XLuaUiManager.SetMask(false)
    end,
    function()
        if startCb then
            startCb()
        end
        XLuaUiManager.SetMask(true)
    end)
end

function XUiFavorabilityNew:OnUiSceneLoaded()
    --self:SetGameObject()
    local root = self.UiModelGo
    self.PanelCamFarrExchange = self:FindVirtualCamera("PanelCamFarrExchange")
    self.PanelCamNearrExchange = self:FindVirtualCamera("PanelCamNearrExchange")
    self.PanelCamFarMain = self:FindVirtualCamera("CamFarMain")
    self.PanelCamFarrBegin = self:FindVirtualCamera("PanelCamFarrBegin")
    self.PanelCamNearBegin = self:FindVirtualCamera("PanelCamNearrBegin")
    self.ChangeActionEffect = self:FindVirtualCamera("ChangeActionEffect")
    self:InitUiAfterAuto()
    self:UpdateCamera(false)
    self:UpdateBatteryMode()
    self.SwitchableScene:SetMusicOptions({ ForbidSwitch = true })
    self.SwitchableScene:Play(XDataCenter.PhotographManager.GetCurSceneId(), self.UiSceneInfo.Transform)
end

function XUiFavorabilityNew:UpdateBatteryMode() -- editor模式下 BatteryComponent.BatteryLevel 默认值为-1
    --if XQualityManager.IsSimulator and not BatteryComponent.DebugMode then
    --    return
    --end

    if XMVCA.XSwitchableScene:IsCurSceneGyro() then
        return
    end

    local animationRoot = self.UiSceneInfo.Transform:Find("Animations")
    if XTool.UObjIsNil(animationRoot) then return end

    local toChargeTimeLine = animationRoot:Find("ToChargeTimeLine")
    local toFullTimeLine = animationRoot:Find("ToFullTimeLine")
    local fullTimeLine = animationRoot:Find("FullTimeLine")
    local chargeTimeLine = animationRoot:Find("ChargeTimeLine")

    toChargeTimeLine.gameObject:SetActiveEx(false)
    toFullTimeLine.gameObject:SetActiveEx(false)
    fullTimeLine.gameObject:SetActiveEx(false)
    chargeTimeLine.gameObject:SetActiveEx(false)

    local curSelectSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local particleGroupName = XDataCenter.PhotographManager.GetSceneTemplateById(curSelectSceneId).ParticleGroupName
    local chargeAnimator = nil
    if particleGroupName and particleGroupName ~= "" then
        local chargeAnimatorTrans = self.UiSceneInfo.Transform:FindTransform(particleGroupName)
        if chargeAnimatorTrans then
            chargeAnimator = chargeAnimatorTrans:GetComponent(typeof(CS.UnityEngine.Animator))
        else
            XLog.Error("Can't Find \"" .. particleGroupName .. "\", Plase Check \"ParticleGroupName\" In Share/PhotoMode/Background.tab")
        end
    end

    XMVCA.XSwitchableScene:PlaySceneAnim(curSelectSceneId, function()
        if chargeAnimator then
            chargeAnimator:Play("Full")
        end
        fullTimeLine.gameObject:SetActiveEx(true)
    end, function()
        if chargeAnimator then
            chargeAnimator:Play("Low")
        end
        chargeTimeLine.gameObject:SetActiveEx(true)
    end)
end

-- v1.32 播放角色特殊动作Ui动画
-- ===================================================
-- IsShowHideUi=True的看板动作正式开始播放时，通过事件调用的（主界面的交互也是监听了这个事件）
function XUiFavorabilityNew:PlayRoleActionUiDisableAnim(signBoardId, stopTime)
    XMVCA.XFavorability:StartBreakTimer(stopTime)

    -- SpecialTips中选择喝酒/念诗时，界面已经处于隐藏状态，不重复播放隐藏动画
    if self._IsPlayingSpecialActionOption then
        return
    end

    local specialActionConfig = XMVCA.XFavorability:GetSignBoardSpecialActionConfig(signBoardId)
    if specialActionConfig then
        self._SpecialActionConfig = specialActionConfig
        self._SpecialActionSignBoardId = signBoardId
        self._IsPlayingSpecialActionOption = false
    end

    self:_PlayRoleActionUiDisableAnim(signBoardId)
end

function XUiFavorabilityNew:_PlayRoleActionUiDisableAnim(signBoardId)
    if XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya() then
        self:PlayAnimation("UiDisableLamiya")
    elseif XMVCA.XFavorability:CheckIsUseNormalUiAnim(signBoardId, self.Name) then
        self:PlayAnimation("UiDisable")
    end
end

function XUiFavorabilityNew:PlayRoleActionUiEnableAnim(signBoardId)
    if self._SpecialActionConfig then
        self:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
        return
    end

    self:_RestoreRoleActionUi(signBoardId)
end

function XUiFavorabilityNew:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
    -- 第一阶段休怠结束后保持界面隐藏，只显示SpecialTip
    if not self._IsPlayingSpecialActionOption then
        XLuaUiManager.Open(
            "UiFullScreenSpecialActionTip",
            self._SpecialActionConfig,
            handler(self, self.PlaySpecialActionOption),
            true
        )
        return
    end

    -- 第二阶段喝酒/念诗结束后恢复界面
    self:_ClearSpecialActionState()
    self:_RestoreRoleActionUi(signBoardId)
end

function XUiFavorabilityNew:_RestoreRoleActionUi(signBoardId)
    if XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya() then
        self:PlayAnimation("UiEnableLamiya")
    elseif XMVCA.XFavorability:CheckIsUseNormalUiAnim(signBoardId, self.Name) then
        self:PlayAnimationWithMask("UiEnable")
    end
end

---@param actionId number
function XUiFavorabilityNew:PlaySpecialActionOption(actionId)
    if not self._SpecialActionConfig or not XTool.IsNumberValid(actionId) then
        return
    end

    local actionConfig = XMVCA.XFavorability:GetSignBoardConfigById(actionId)
    if not actionConfig then
        return
    end

    if not XMVCA.XFavorability:CheckCharacterActionUnlockBySignBoardActionId(actionId) then
        return
    end

    self._IsPlayingSpecialActionOption = true
    self.SignBoard:PlaySpecialAction(actionId)
end

function XUiFavorabilityNew:_ClearSpecialActionState()
    self._SpecialActionConfig = nil
    self._SpecialActionSignBoardId = nil
    self._IsPlayingSpecialActionOption = false
end

function XUiFavorabilityNew:_ResetRoleToDefaultStand()
    local roleModel = self:GetRoleModel()
    if roleModel then
        roleModel:PlayDefaultStandAnima()
    end
end

function XUiFavorabilityNew:PlayRoleActionUiBreakAnim()
    if self._SpecialActionConfig then
        self:_PlaySpecialRoleActionUiBreakAnim()
        return
    end

    self:_PlayNormalRoleActionUiBreakAnim()
end

function XUiFavorabilityNew:_PlayNormalRoleActionUiBreakAnim()
    if self.FavorabilityCG:IsCGExist() then
        self.SignBoard:OnStop(self.SignBoard.SignBoardPlayer.PlayerData.PlayingElement, true)
        self.FavorabilityCG:StopCG(true, function()
            self.SignBoard:Stop(true)
        end)
        return
    end

    local darkEnable = "DarkEnable"
    local darkDisable = "DarkDisable"
    if XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya() then
        darkEnable = "DarkEnableLamiya"
        darkDisable = "DarkDisableLamiya"
    end
    self:PlayAnimationWithMask(darkEnable, function ()
        self.SignBoard:Stop(true)
        self:PlayAnimationWithMask(darkDisable)
    end)
end

function XUiFavorabilityNew:_PlaySpecialRoleActionUiBreakAnim()
    -- SpecialTip阶段休怠已经自然结束，SignBoard:Stop()不会再触发Ui恢复，需要在本流程手动恢复
    local needRestoreUi = XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip")
    local signBoardId = self._SpecialActionSignBoardId
    self:_ClearSpecialActionState()
    if needRestoreUi then
        XLuaUiManager.Close("UiFullScreenSpecialActionTip")
    end

    local completeBreak = function()
        if needRestoreUi then
            XMVCA.XFavorability:SceneAnimStop()
        end
        self.SignBoard:Stop(true)
        self:_ResetRoleToDefaultStand()
        if needRestoreUi and XTool.IsNumberValid(signBoardId) then
            -- Normal模式通过好感界面自己的UiEnable恢复
            self:_RestoreRoleActionUi(signBoardId)
        end
    end

    if self.FavorabilityCG:IsCGExist() then
        self.SignBoard:OnStop(self.SignBoard.SignBoardPlayer.PlayerData.PlayingElement, true)
        self.FavorabilityCG:StopCG(true, completeBreak)
        return
    end

    local darkEnable = "DarkEnable"
    local darkDisable = "DarkDisable"
    if XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya() then
        darkEnable = "DarkEnableLamiya"
        darkDisable = "DarkDisableLamiya"
    end
    self:PlayAnimationWithMask(darkEnable, function()
        completeBreak()
        self:PlayAnimationWithMask(darkDisable)
    end)
end

---@return XUiPanelRoleModel
function XUiFavorabilityNew:GetRoleModel()
    if self.SignBoard then
        return self.SignBoard.RoleModel
    end
    return false
end

-- ===================================================

--endregion