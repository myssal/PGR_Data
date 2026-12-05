---@class XUiPanelSignBoard : XSignBoardBase
local XSignBoardBase = require("XUi/XUiMain/XUiChildView/XSignBoardBase")
local XUiPanelSignBoard = XClass(XSignBoardBase, "XUiPanelSignBoard")
local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")

XUiPanelSignBoard.SignBoardOpenType = {
    MAIN = 1,
    FAVOR = 2
}
local UiMainMenuType = {
    Main = 1,
    Second = 2,
}

local DEFAULT_CV_TYPE = CS.XGame.Config:GetInt("DefaultCvType")

-- Ctor 第 6 参 modelParent：MAIN 类型（PanelOther）由场景模型事件注入；FAVOR 类型不传，回退 Parent.UiModel 保持原行为
function XUiPanelSignBoard:Ctor(ui, parent, openType, playCb, StopCb, modelParent)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    XTool.InitUiObject(self)
    self.Parent = parent
    self.OpenType = openType
    self.ModelParent = modelParent

    self.ClickTrigger = true
    self.CanBreakTrigger = false

    self.OperateTrigger = true
    self.DialogTrigger = true
    self.CvTrigger = true

    self.PlayCb = playCb
    self.StopCb = StopCb

    self:InitAutoScript()
    self:Init()
end

function XUiPanelSignBoard:Init()
    --模型
    local clearUiChildren = self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN
    -- 挂载点优先事件注入（MAIN 类型由 PanelOther 传入），FAVOR 未传时回退 Parent.UiModel 保持原行为
    local mountParent = self.ModelParent or (self.Parent.UiModel and self.Parent.UiModel.UiModelParent)
    ---@type XUiPanelRoleModel
    self.RoleModel = XUiPanelRoleModel.New(mountParent, self.Parent.Name, true, false, false, nil, nil, function()
        if self.Parent.PlayChangeActionEffect then
            self.Parent:PlayChangeActionEffect()
        end
    end, clearUiChildren)

    self.DisplayCharacterId = -1
    self.AutoPlay = true
    --播放器
    self.Acceleration = self.GameObject:GetComponent(typeof(CS.XInputAcceleration))
    if not self.Acceleration then
        self.Acceleration = self.GameObject:AddComponent(typeof(CS.XInputAcceleration))
    end
    self.Acceleration.EndAction = handler(self, self.OnRoll)
    local signBoardPlayer = require("XCommon/XSignBoardPlayer").New(self, CS.XGame.ClientConfig:GetInt("SignBoardPlayInterval"), CS.XGame.ClientConfig:GetFloat("SignBoardDelayInterval"))
    local playerData = XMVCA.XFavorability:GetSignBoardPlayerData()
    signBoardPlayer:SetPlayerData(playerData)
    ---@type XSignBoardPlayer
    self.SignBoardPlayer = signBoardPlayer

    local signBoardClickInterval = CS.XGame.ClientConfig:GetFloat("SignBoardClickInterval")
    local signBoardMultClickCountLimit = CS.XGame.ClientConfig:GetInt("SignBoardMultClickCountLimit")

    local multClickHelper = require("XUi/XUiCommon/XUiMultClickHelper").New(self, signBoardClickInterval, signBoardMultClickCountLimit)
    self.MultClickHelper = multClickHelper
    -- 分段播放文本内容
    self.TxtSplitCvContent = require("XUi/XUiMain/XUiChildView/XUiTxtSplitCvContent").New(self.TxtContent)
    self:SetPanelLayoutActive(false)
    if XUiManager.IsHideFunc or self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        self.BtnCommunication.gameObject:SetActiveEx(false)
    end

    -- 播放队列只播放权重最高的动画
    self:SetPlayOne(true)

    --用于驱动播放器和连点检测
    --事件
    self.OnAnimationEnterCb = handler(self, self.OnAnimationEnter)
    self.OnNotifyCb = handler(self, self.OnNotify)
    CsXGameEventManager.Instance:RegisterEvent(XEventId.EVENT_FIGHT_RESULT, self.OnNotifyCb)
    CsXGameEventManager.Instance:RegisterEvent(XEventId.EVENT_FAVORABILITY_GIFT, self.OnNotifyCb)
    CsXGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_HOMECHAR_ACTION_ENTER, self.OnAnimationEnterCb)
end

function XUiPanelSignBoard:SetDisplayCharacterId(displayCharacterId)
    self.DisplayCharacterId = displayCharacterId
    self.IdleTab = XMVCA.XFavorability:GetSignBoardConfigByRoldIdAndCondition(self.DisplayCharacterId, XEnumConst.Favorability.XSignBoardEventType.IDLE)

    self.IdleTab = XMVCA.XFavorability:FitterPlayElementByFavorLimit(self.IdleTab, displayCharacterId)
    self.IdleTab = XMVCA.XFavorability:FitterCurLoginPlayed(self.IdleTab)
    self.IdleTab = XMVCA.XFavorability:FitterDailyPlayed(self.IdleTab)
end
function XUiPanelSignBoard:RefreshCharModel(fixedFashionId)
    if self.Parent.OnRefreshRoleBefore then
        self.Parent:OnRefreshRoleBefore()
    end

    -- 假涂装，当功能开启时仅ui系统的看板使用
    local fashionId = nil
    if XTool.IsNumberValid(fixedFashionId) then
        fashionId = fixedFashionId
    elseif XDataCenter.PhotographManager.GetIsBackgroundRandomFashion() then
        fashionId = XDataCenter.PhotographManager.GetCharRandomBackgroundFashionDic(self.DisplayCharacterId)
    end

    self.DisplayState = XDataCenter.DisplayManager.UpdateRoleModel(self.RoleModel, self.DisplayCharacterId, nil, fashionId)
--[[    local face = self.DisplayState.Model.gameObject:FindTransform("R3WeilaMd010011Face")--ZStest
    self.FaceSkinnedMeshRenderer = face and face:GetComponent("SkinnedMeshRenderer")--ZStest
    local path = CS.XGame.ClientConfig:GetString("WeiLaStoryFace")
    local resource = CS.XResourceManager.Load(path)
    if self.FaceSkinnedMeshRenderer and resource then
        self.FaceSkinnedMeshRenderer.sharedMesh = resource.Asset
    end
    ]]
end

-- 这里暂时不考虑使用XGoInputhandler进行检测，而是使用原始的物理射线进行点击模型某个部位（碰撞体）的检测
-- 原因是好感，主界面下的摄像机，并没有设置PhysicsRaycaster，这里做最小化改动避免改坏
-- 此外使用PhysicsRaycaster还会造成UI交互的射线与物理射线产生冲突，可能会出现同时播放特殊动作+常规动作的情况
---@param eventData UnityEngine.EventSystems.PointerEventData
---@return boolean
function XUiPanelSignBoard:_HandleSpecialClick(eventData)
    if not eventData then
        return false
    end

    if self.SignBoardPlayer:IsPlaying() and not self.CanBreakTrigger then
        return false
    end

    local actionId = XMVCA.XFavorability:GetSpecialClickSignBoardActionId(self.DisplayCharacterId)
    if not XTool.IsNumberValid(actionId) then
        return false
    end

    if not XMVCA.XFavorability:CheckCharacterActionUnlockBySignBoardActionId(actionId) then
        return false
    end

    local model = self.RoleModel:GetCurRoleModel()
    if XTool.UObjIsNil(model) then
        return false
    end

    local inputHandler = model:GetComponentInChildren(typeof(CS.XGoInputHandler), true)
    if XTool.UObjIsNil(inputHandler) then
        return false
    end

    local colliders = inputHandler:GetComponentsInChildren(typeof(CS.UnityEngine.Collider), true)
    if not colliders or colliders.Length <= 0 then
        return false
    end

    local uiModel = self.Parent.UiModel
    local uiNearCamera = uiModel and uiModel.UiNearCamera
    if XTool.UObjIsNil(uiNearCamera) then
        return false
    end

    local pointerPosition = eventData.position
    local screenPosition = CS.UnityEngine.Vector3(pointerPosition.x, pointerPosition.y, 0)
    local ray = uiNearCamera:ScreenPointToRay(screenPosition)
    local hits = CS.UnityEngine.Physics.RaycastAll(ray, uiNearCamera.farClipPlane, uiNearCamera.cullingMask)

    for i = 0, hits.Length - 1 do
        local hitCollider = hits[i].collider
        for colliderIndex = 0, colliders.Length - 1 do
            if hitCollider == colliders[colliderIndex] then
                local dict = {}
                dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnRole
                dict["role_level"] = XPlayer.GetLevel()
                dict["ui_second_button"] = 1
                CS.XRecord.Record(dict, "200004", "UiOpen")

                XMVCA.XFavorability:RequestTouchBoard(self.DisplayCharacterId)
                self:PlaySpecialAction(actionId)
                return true
            end
        end
    end

    return false
end

-- 冰毛葫芦涂装彩蛋
-- 1.播放最初的“休怠（点击葫芦）
-- 2.播放SpecialTip选择的“酣饮/赋咏” （点击Tips的两个按钮，通过XUiMainOther做桥接）
---@param actionId number
function XUiPanelSignBoard:PlaySpecialAction(actionId)
    if not self.Enable or not XTool.IsNumberValid(actionId) then
        return
    end

    local favorabilityMain = self.Parent.FavorabilityMain
    local cvType = favorabilityMain and favorabilityMain.CvType
    self.CanBreakTrigger = false
    self:ForcePlayCross(actionId, cvType, true, true)
    local dict = {}
    dict["fashion_id"] = self.RoleModel.NowFashionId
    dict["action_id"] = actionId
    dict["role_id"] = XPlayer.Id
    CS.XRecord.Record(dict, "1000055", "SignBoardSpecialInteraction")
end

-- 这个刷新仅替换角色模型，且用默认战斗涂装
function XUiPanelSignBoard:RefreshCharacterModelById(templateId)
    XDataCenter.DisplayManager.UpdateRoleModel(self.RoleModel, templateId)
    self.RoleModel:SetXPostFaicalControllerActive(true)
end

function XUiPanelSignBoard:OnNotify(event, ...)
    XMVCA.XFavorability:OnNotify(event, ...)
end

--晃动手机
function XUiPanelSignBoard:OnRoll(time)
    if self.SignBoardPlayer:IsPlaying() and not self.CanBreakTrigger then
        return
    end

    self.CanBreakTrigger = false

    local config = XMVCA.XFavorability:GetRandomPlayElementsByRoll(time, self.DisplayCharacterId)
    if config ~= nil then self:ForcePlay(config.Id, nil, self.FromBegin, true) end
end

function XUiPanelSignBoard:ResetPlayList(isClear)

    local playList = XMVCA.XFavorability:GetPlayElements(self.DisplayCharacterId)
    if not playList then
        return
    end

    self.SignBoardPlayer:SetPlayList(playList, isClear)
end

function XUiPanelSignBoard:CheckBtnReplaceDisable()
    -- 场景涂装随机优先级更高
    if XDataCenter.PhotographManager.GetIsBackgroundRandomFashion() then
        local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
        local curBackgroundData = XDataCenter.PhotographManager.GetRandomBackgroundDataInRandomPoolById(curSceneId)
        local curEnableRandomCharIdList = XDataCenter.PhotographManager.GetRandomCharIdListByRandomBackgroundId() 
        -- 只有一个角色且只有一个随机涂装
        if curBackgroundData and curEnableRandomCharIdList and #curEnableRandomCharIdList == 1 then
            local curEnableRandomCharFashionIdList = XDataCenter.PhotographManager.GetRandomFashionIdListByRandomCharId(curEnableRandomCharIdList[1])
            if curEnableRandomCharFashionIdList and #curEnableRandomCharFashionIdList == 1 then
                return true
            end
        end

        return false
    end


    local curDisChar = XDataCenter.DisplayManager.GetDisplayChar()

    -- 当前助理队列只有1人
    local isOnlyOneCharInDisList = #XPlayer.DisplayCharIdList <= 1  

    -- 当前助理是否开启了涂装随机功能
    local isCurListHaveCharRandom = curDisChar.RandomFashion

    -- 当前助理随机涂装数量是否大于1
    local isCurCharHaveOneFashionInRandomList = #XDataCenter.FashionManager.GetCharacterAllRandomFashionList(curDisChar.Id) == 1
    local isDisable = (isOnlyOneCharInDisList and not isCurListHaveCharRandom) or (isOnlyOneCharInDisList and isCurCharHaveOneFashionInRandomList)
    return isDisable
end

function XUiPanelSignBoard:OnFashionActionCountUpdate()
    local roleModel = self.RoleModel
    roleModel:UpdateFashionAccessoryEffect(roleModel.CurRoleName, roleModel.NowFashionId)
end

function XUiPanelSignBoard:RefreshUiShow()
    if self.BtnSceneSetting then
        local res = XRedPointConditions.Check(XRedPointConditions.Types.CONDITION_SCENE_SETTING)
        self.BtnSceneSetting:ShowReddot(res)
    end
    self.BtnReplace:SetDisable(self:CheckBtnReplaceDisable())
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        self.PanelOpration.gameObject:SetActiveEx(false)
    end
end

function XUiPanelSignBoard:OnEnable()
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        XEventManager.AddEventListener(XEventId.EVENT_FASHION_ACTION_COUNT_UPDATE, self.OnFashionActionCountUpdate, self)
    end
    self:RefreshUiShow()

    XScheduleManagerPro.ScheduleForever(self._OnUpdateTimer, self, 0)

    -- self:RefreshCharModel()

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnEnable()
    end

    if self.MultClickHelper then
        self.MultClickHelper:OnEnable()
    end

    local playList = XMVCA.XFavorability:GetPlayElements(self.DisplayCharacterId)
    if not playList then
        return
    end

    self.SignBoardPlayer:SetPlayList(playList)

    self.Enable = true

    self.RoleModel:SetXPostFaicalControllerActive(true)
end

function XUiPanelSignBoard:OnDisable()
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        XEventManager.RemoveEventListener(XEventId.EVENT_FASHION_ACTION_COUNT_UPDATE, self.OnFashionActionCountUpdate, self)
    end
    self:StopTimerShow()
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        self.PanelOpration.gameObject:SetActiveEx(false)
    end

    XScheduleManagerPro.UnSchedule(self._OnUpdateTimer, self)

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnDisable()
    end

    if self.MultClickHelper then
        self.MultClickHelper:OnDisable()
    end

    if self.PlayingCv then
        self.PlayingCv:Stop()
        self.PlayingCv = nil
    end

    XMVCA.XFavorability:SetStandType(0)

    self.Enable = false
end

function XUiPanelSignBoard:OnDestroy()
    XScheduleManagerPro.UnSchedule(self._OnUpdateTimer, self)
    -- 操作按钮显隐的一次性定时器同样要撤：销毁路径（如 XUiMainOther:ReleaseSignBoard）直调 OnDestroy 不经过 OnDisable，
    -- 残留的回调会在 Parent 置 nil 之后触发，崩在 _OnTimerShowEnd 索引 Parent
    self:StopTimerShow()

    if self.SignBoardPlayer then
        self.SignBoardPlayer:OnDestroy()
    end

    if self.MultClickHelper then
        self.MultClickHelper:OnDestroy()
    end

    -- 角色模型挂在场景模型挂点上（不随本面板 prefab 销毁），面板销毁必须显式回收，
    -- 否则重建看板后旧模型会留在挂点上（同屏两个角色）
    if self.RoleModel then
        self.RoleModel:RemoveRoleModelPool()
        self.RoleModel = nil
    end

    self.Enable = false
    self.Parent = nil
    self.PrepareDestory = false

    CsXGameEventManager.Instance:RemoveEvent(XEventId.EVENT_FIGHT_RESULT, self.OnNotifyCb)
    CsXGameEventManager.Instance:RemoveEvent(XEventId.EVENT_FAVORABILITY_GIFT, self.OnNotifyCb)
    CsXGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_HOMECHAR_ACTION_ENTER, self.OnAnimationEnterCb)
    
    self.OnNotifyCb = nil
    self.OnAnimationEnterCb = nil
end

function XUiPanelSignBoard:StopTimerShow()
    XScheduleManagerPro.UnSchedule(self._OnTimerShowEnd, self)
end

function XUiPanelSignBoard:_OnUpdateTimer()
    self:Update()
end

function XUiPanelSignBoard:_OnTimerShowEnd()
    self.Parent.SkinNode:PlayAnimation("AnimOprationEnd")
    self.PanelOpration.gameObject:SetActiveEx(false)
    self:AOPAfterOperationShowEnd()
end

function XUiPanelSignBoard:Update()
    if not self.Enable then
        return
    end

    local dt = CS.UnityEngine.Time.deltaTime
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Update(dt)
    end

    if self.IdleTab and self.IdleTab[1] then
        local idle = self.IdleTab[1]
        local bBeyondignBoardWaitInterval = XTime.GetServerNowTimestamp() - self.SignBoardPlayer.LastPlayTime >= idle.ConditionParam
        local standType = XMVCA.XFavorability:GetStandType()

        if self.SignBoardPlayer.Status == 0 and self.SignBoardPlayer.LastPlayTime > 0 and standType == 0 and bBeyondignBoardWaitInterval and self.AutoPlay 
        and XDataCenter.AutoWindowManager.CheckCanPlayActionByAutoWindow() and XMVCA.XUiMain:CheckCanPlayActionByMainUi() then
            self:ForcePlay(idle.Id, nil, self.FromBegin, true)

            if idle.ShowType ~= XEnumConst.Favorability.ShowTimesType.Normal then
                -- 该idle动作限制每次登录或者每天只播放一次
                table.remove(self.IdleTab, 1)
            end

            self.SignBoardPlayer.LastPlayTime = -1
            self.CanBreakTrigger = true
        end
    end

    if self.MultClickHelper then
        self.MultClickHelper:Update(dt)
    end
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiPanelSignBoard:InitAutoScript()
    self:AutoInitUi()
    self:AutoAddListener()
end

function XUiPanelSignBoard:AutoInitUi()
    --self.BtnRole = self.Transform:Find("BtnRole"):GetComponent("Button")
    self.PanelLayout = self.Transform:Find("PanelLayout")
    self.PanelChat = self.Transform:Find("PanelLayout/PanelChat")
    local txtContent = self.Transform:Find("PanelLayout/PanelChat/TxtList/Viewport/Content/TxtContent")
    self.TxtContent = txtContent:GetComponent("Text") or txtContent:GetComponent("XUiRichTextCustomRender")
    self.PanelOpration = self.Transform:Find("PanelLayout/PanelOpration")
    self.BtnReplace = self.Transform:Find("PanelLayout/PanelOpration/BtnReplace"):GetComponent("Button")
    local btnSceneObj=self.Transform:Find('PanelLayout/PanelOpration/BtnSceneSetting')
    if btnSceneObj then
        self.BtnSceneSetting=btnSceneObj:GetComponent('Button')
    end
    self.BtnCommunication = self.Transform:Find("PanelLayout/PanelOpration/BtnCommunication"):GetComponent("Button")
    
    self.LayoutContent = self.PanelLayout:Find("PanelChat/TxtList/Viewport/Content"):GetComponent(typeof(CS.UnityEngine.RectTransform))
    self.LayoutContentOriginPos = XTool.Clone(self.LayoutContent.localPosition)

    if self.BtnSceneSetting then
        self.BtnSceneSetting.gameObject:SetActiveEx(not XUiManager.IsHideFunc)
    end
end

function XUiPanelSignBoard:RegisterClickEvent(uiNode, func)
    if func == nil then
        XLog.Error("XUiPanelSignBoard:RegisterClickEvent函数参数错误：参数func不能为空")
        return
    end

    if type(func) ~= "function" then
        XLog.Error("XUiPanelSignBoard:RegisterClickEvent函数错误, 参数func需要是function类型, func的类型是" .. type(func))
    end

    local listener = function(...)
        func(self, ...)
    end

    CsXUiHelper.RegisterClickEvent(uiNode, listener)
end

function XUiPanelSignBoard:AutoAddListener()
    self:RegisterClickEvent(self.BtnRole, self.OnBtnRoleClick)
    self:RegisterClickEvent(self.BtnReplace, self.OnBtnReplaceClick)
    if self.BtnSceneSetting then
        self:RegisterClickEvent(self.BtnSceneSetting,self.OnBtnSceneClick)
    end
    self:RegisterClickEvent(self.BtnCommunication, self.OnBtnCommunicationClick)
end

--[[
function XUiPanelSignBoard:OnBtnFaceClick(CvId)--ZStest
    local behaviour = self.RoleModel.Transform:GetComponent(typeof(CS.XLuaBehaviour))
    if not behaviour then
        behaviour = self.RoleModel.GameObject:AddComponent(typeof(CS.XLuaBehaviour))
    else
        behaviour.enabled = true
    end

    local mouthDataList = XMouthAnimeConfigs.GetMouthDataDic()[CvId]

    if self.CVInfo then
        self.CVInfo:Stop()
        self.CVInfo = nil
    end
    self.CVInfo = XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.Voice, CvId)

    local count = 1
    local startTime = CS.XProfiler.Stopwatch.ElapsedMilliseconds
    behaviour.LuaUpdate = function()
        local useTime = math.max(CS.XProfiler.Stopwatch.ElapsedMilliseconds - startTime, 1)

        local group = math.ceil(useTime / XMouthAnimeConfigs.FrameUnit) * XMouthAnimeConfigs.FrameUnit
        local mouthDataGroup = mouthDataList[group]
        local data
        for _, mouthData in pairs(mouthDataGroup or {}) do
            if useTime <= mouthData.Msec then
                data = mouthData
                break
            end
        end

        if data and self.FaceSkinnedMeshRenderer then
            local indexA = self.FaceSkinnedMeshRenderer.sharedMesh:GetBlendShapeIndex("a")
            local indexI = self.FaceSkinnedMeshRenderer.sharedMesh:GetBlendShapeIndex("i")
            local indexU = self.FaceSkinnedMeshRenderer.sharedMesh:GetBlendShapeIndex("u")
            local indexE = self.FaceSkinnedMeshRenderer.sharedMesh:GetBlendShapeIndex("e")
            local indexO = self.FaceSkinnedMeshRenderer.sharedMesh:GetBlendShapeIndex("o")

            self.FaceSkinnedMeshRenderer:SetBlendShapeWeight(indexA, data.A * 100)
            self.FaceSkinnedMeshRenderer:SetBlendShapeWeight(indexI, data.I * 100)
            self.FaceSkinnedMeshRenderer:SetBlendShapeWeight(indexU, data.U * 100)
            self.FaceSkinnedMeshRenderer:SetBlendShapeWeight(indexE, data.E * 100)
            self.FaceSkinnedMeshRenderer:SetBlendShapeWeight(indexO, data.O * 100)

            count = count + 1
        else
            behaviour.enabled = false
        end
    end
end
]]

-- auto 随机替换
function XUiPanelSignBoard:OnBtnReplaceClick()
    if self:CheckBtnReplaceDisable() then
        XUiManager.TipMsg(XUiHelper.GetText("AssistAndCoatingOnlyOne"))
        return
    end
    
    self:DoRandomAndChangeDisplayCharacter()
end

-- 面板随机角色
function XUiPanelSignBoard:DoRandomAndChangeDisplayCharacter()
    -- 随机角色
    local displayCharacterId = XDataCenter.DisplayManager.GetRandomDisplayCharByList().Id
    XDataCenter.DisplayManager.SetNextDisplayChar(nil)
    self:SetDisplayCharacterId(displayCharacterId)

    -- 刷新
    local refreshFun = function ()
        if not self.Parent then
            return
        end

        self:SetDisplayCharacterId(displayCharacterId)
        self:RefreshCharModel()
        if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
            XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CHANGE_MODEL)
        end
        self.SignBoardPlayer:Stop()
    end

    -- 随机涂装(1战斗随机涂装时进行一次协议请求，2场景随机涂装时保存随机出来的涂装id，在看板模型刷新时使用该Id)
    XDataCenter.FashionManager.SetCharacterRandomFashion(displayCharacterId, refreshFun)
end

function XUiPanelSignBoard:OnBtnSceneClick()
    XDataCenter.PhotographManager.OpenUiSceneSetting(UiMainMenuType.Main)
end

function XUiPanelSignBoard:OnBtnCommunicationClick()
    if XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.FavorabilityMain) then
        XUiManager.TipMsg(CS.XTextManager.GetText("FunctionalMaintain"))
        return
    end
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.FavorabilityMain) then
        return
    end
    self:SetPanelLayoutActive(false)
    XLuaUiManager.Open("UiFavorabilityNew")
end

--播放


---场景模型根：镜头 prefab 的挂载父节点，其下才有场景自带的 UiNearRoot/UiModelParent。
---事件注入的挂载点自身位于 模型根/UiNearRoot/UiModelParent，取它的父会少一级落成 UiNearRoot，
---Story 镜头在那里取不到 SceneUiModelParent（XSignBoardCamAnimStory:387 绑定 nil Animator）。
---@return UnityEngine.Transform|nil
function XUiPanelSignBoard:_GetSceneModelRoot()
    if self.ModelParent and not XTool.UObjIsNil(self.ModelParent) then
        local uiModel = self.ModelParent:GetComponentInParent(typeof(CS.XUiModel))
        if uiModel and not XTool.UObjIsNil(uiModel) then
            return uiModel.transform
        end
    end
    -- FAVOR 类型由 Ctor 不传挂载点，回退宿主界面自己的场景模型
    local uiModelGo = self.Parent.UiModelGo
    if uiModelGo and not XTool.UObjIsNil(uiModelGo) then
        return uiModelGo.transform
    end
end

-- v1.32 播放角色特殊动作场景动画
function XUiPanelSignBoard:PlaySceneAnim(element)
    local animRoot = self:_GetSceneModelRoot()
    if not element or not animRoot then
        return
    end
    local cameraFar = self.Parent:FindVirtualCamera("CamFarMain")
    local cameraNear = self.Parent:FindVirtualCamera("CamNearMain")
    local uiFarCam = animRoot:FindTransform("UiFarCamera")
    local uiNearCam = animRoot:FindTransform("UiNearCamera")
    if not cameraFar or not cameraNear then
        return
    end
    XMVCA.XFavorability:LoadSceneAnim(animRoot, cameraFar, cameraNear, uiFarCam, uiNearCam, XDataCenter.PhotographManager.GetCurSceneId(), element.SignBoardConfig.Id, self.Parent)
    return XMVCA.XFavorability:SceneAnimPlay()
end

-- v1.32 播放角色特殊动作播放动画
function XUiPanelSignBoard:PlayUiAnim()
    -- 合法空态：无模型挂载点时跳过（UiModel 不存在/未加载）
    if not self.ModelParent or XTool.UObjIsNil(self.ModelParent) then
        return
    end
    -- 隐藏Operation按钮完全交给策划用IsShowBtn控制
end

--显示对白
function XUiPanelSignBoard:ShowNormalContent(show)
    self:SetPanelLayoutActive(show)
    self.BtnReplace:SetButtonState(CS.UiButtonState.Normal)
    -- local isDisable = not XPlayer.DisplayCharIdList or #XPlayer.DisplayCharIdList <= 1
    self.BtnReplace:SetDisable(self:CheckBtnReplaceDisable())
    self.BtnCommunication:SetButtonState(CS.UiButtonState.Normal)
end

--显示操作按钮
function XUiPanelSignBoard:ShowOprationBtn()
    -- self.PanelOpration.gameObject:SetActiveEx(self.OperateTrigger)
end

--显示对白
function XUiPanelSignBoard:ShowContent(cvId, cvType)
    local content = XMVCA.XFavorability:GetCvContentByIdAndType(cvId, cvType)
    if self.LayoutContent then
        self.LayoutContent.localPosition = self.LayoutContentOriginPos
    end
    self:SetPanelLayoutActive(not string.IsNilOrEmpty(content))
    self.TxtSplitCvContent:ShowContent(cvId, cvType, content)
end


--是否在播放看板系统下语音页签的语音
function XUiPanelSignBoard:SetPlayingAudio(value)
    self.PlayingAudio = value
end

function XUiPanelSignBoard:CheckToLoadPanelCharacterMappingPrefab(actionId)
    local xCharacter = XMVCA.XCharacter:GetCharacter(self.DisplayCharacterId)
    if not xCharacter then
        return
    end
    local fashionId = XMVCA.XCharacter:GetShowFashionId(self.DisplayCharacterId)
    local pid = string.format("%s%s", fashionId, actionId)
    local targetNodeEffectMappingConfig = XMVCA.XCharacter:GetModelCharacterModelNodeEffectMapping()[pid]
    if not targetNodeEffectMappingConfig then
        return
    end
    self.RoleModel:SetCharacterModelNodeEffectMappingPrefab(targetNodeEffectMappingConfig)
end

--播放动作
function XUiPanelSignBoard:PlayAnima(actionId)
    local isCanPlay = self.RoleModel:PlayAnima(actionId, self.FromBegin)
    -- 检测 actionId + fashionId 去读表判断是否生成特效prefab
    self:CheckToLoadPanelCharacterMappingPrefab(actionId)
    self.FromBegin = nil
    return isCanPlay
end

function XUiPanelSignBoard:PlayAnimaCross(actionId)
    local isCanPlay = self.RoleModel:PlayAnimaCross(actionId, self.FromBegin)
    -- 检测 actionId + fashionId 去读表判断是否生成特效prefab
    self:CheckToLoadPanelCharacterMappingPrefab(actionId)
    self.FromBegin = nil
    return isCanPlay
end

--暂停
function XUiPanelSignBoard:Pause()
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Pause()
    end
end

--冻结
function XUiPanelSignBoard:Freeze()
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Freeze()
    end
end

--恢复播放
function XUiPanelSignBoard:Resume()
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Resume()
    end
end

--停止
function XUiPanelSignBoard:Stop(force)
    if self.SignBoardPlayer then
        self.SignBoardPlayer:Stop(force)
    end
end

--停止
function XUiPanelSignBoard:CvStop()

    if self.SignBoardPlayer then
        self.SignBoardPlayer:Stop()
    end

    if self.PlayingCv then
        self.PlayingCv:Stop()
        self.PlayingCv = nil
    end

    self:ShowNormalContent(false)
end

--停止
function XUiPanelSignBoard:OnStop(playingElement, force)
    -- 停动作音效：StopActionAudio 属主干音效改造（v7.0_xf 尚未合入），存在时才调用
    if self.SignBoardPlayer and self.SignBoardPlayer.StopActionAudio then
        self.SignBoardPlayer:StopActionAudio()
    end
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        if not self.Parent.GameObject.activeSelf then
            return
        end
    end

    if self.PlayingCv then
        self.PlayingCv:Stop()
        self.PlayingCv = nil
    end

    self:ShowNormalContent(false)

    if playingElement then
        local isChanged = XMVCA.XFavorability:ChangeStandType(playingElement.SignBoardConfig.ChangeToStandType)
        if isChanged then
            self:ResetPlayList()
        end
        self.RoleModel:StopAnima(playingElement.SignBoardConfig.ActionId, force)
        self.RoleModel:LoadCurrentCharacterDefaultUiEffect()
        self.RoleModel:DisposeCharacterModelNodeEffectMappingPrefab()
    end
end

--点击
---@param eventData UnityEngine.EventSystems.PointerEventData
function XUiPanelSignBoard:OnBtnRoleClick(eventData)
    if not self.ClickTrigger then
        return
    end

    -- 处理看板模型的特殊点击，如果不满足所需要的条件，会退化成常规点击的逻辑
    if self:_HandleSpecialClick(eventData) then
        return
    end

    -- 处理看板模型的常规点击
    self.MultClickHelper:Click()
end

--根据好感度决定动作的播放
function XUiPanelSignBoard:TrasformPlayConfigByFavorability(config)
    if config == nil then return end
    --确定当前动作是否满足好感度条件
    local isUnlock , conditionDescript = XMVCA.XFavorability:CheckCharacterActionUnlockBySignBoardActionId(config.Id)
    if isUnlock then
        return config
    end
    --如果没满足则从同样播放条件的动作里随机抽取
    local SignBoardActionDatas = XMVCA.XFavorability:GetSignBoardConfigByRoldIdAndCondition(tonumber(config.RoleId), config.ConditionId)
    local randomDatas = {}
    for _, signBoardActionData in ipairs(SignBoardActionDatas) do
        if signBoardActionData.ConditionParam == config.ConditionParam and XMVCA.XFavorability:CheckCharacterActionUnlockBySignBoardActionId(signBoardActionData.Id) then
            table.insert(randomDatas,signBoardActionData)
        end
    end
    if #randomDatas > 0 then
        local index = math.random(1, #randomDatas)
        return randomDatas[index]
    end
    --如果没动作可以播放 则什么都不发生
    return nil
end

-- 强制播放
-- 当动作页签调用时，会传入当前选择的CvType
-- isRecord决定是否记录当前播放的动作
function XUiPanelSignBoard:ForcePlay(playId, cvType, fromBegin, isRecord)
    local config = XMVCA.XFavorability:GetSignBoardConfigById(playId)
    --好感度系统检查动作播放
    config = self:TrasformPlayConfigByFavorability(config)
    if config == nil then return end
    -- 从头开始播放动画，避免重复播放同一动画时继承上一个动画的进度
    self.FromBegin = fromBegin
    self.SignBoardPlayer:ForcePlay(config, cvType, isRecord)
end

-- 强制播放
-- 当动作页签调用时，会传入当前选择的CvType
-- isRecord决定是否记录当前播放的动作
function XUiPanelSignBoard:ForcePlayCross(playId, cvType, fromBegin, isRecord)
    local config = XMVCA.XFavorability:GetSignBoardConfigById(playId)
    --好感度系统检查动作播放
    config = self:TrasformPlayConfigByFavorability(config)
    if config == nil then return end
    -- 从头开始播放动画，避免重复播放同一动画时继承上一个动画的进度
    self.FromBegin = fromBegin
    self.SignBoardPlayer:ForcePlayCross(config, cvType, isRecord)
end

function XUiPanelSignBoard:IsPlaying()
    return self.SignBoardPlayer:IsPlaying()
end

--多点回调
---@param isIgnoreFashion @播放动画对应角色是否要查找涂装（有些特殊npc角色没有相关配置，需要忽略）
function XUiPanelSignBoard:OnMultClick(clickTimes, isIgnoreFashion)
    local dict = {}
    dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnRole
    dict["role_level"] = XPlayer.GetLevel()
    local param = clickTimes > 1 and 2 or 1 --描述区分单次、多次
    dict["ui_second_button"] = param
    CS.XRecord.Record(dict, "200004", "UiOpen")

    XMVCA.XFavorability:RequestTouchBoard(self.DisplayCharacterId)
    
    local config
    if self.SignBoardPlayer:IsPlaying() and not self.CanBreakTrigger then
        return false
    end
    self.CanBreakTrigger = false
    -- 从头开始播放动画，避免重复播放同一动画时继承上一个动画的进度
    config = XMVCA.XFavorability:GetRandomPlayElementsByClick(clickTimes, self.DisplayCharacterId, isIgnoreFashion)
    -- 特殊动作屏蔽处理（本我回廊功能）
    if config ~= nil and self.SpecialFilterAnimId and self.SpecialFilterAnimId[config.Id] then
        return
    end
    if config ~= nil then
        -- 标记这次播放是“点击触发”的，后面真正播放动作时再决定要不要播 CG
        self.PendingClickCg = true
        self.PendingClickCgRawId = config.Id   -- 原始点击 Id，有需要可以用来做调试
        -- 点击语义 = 只播这一行：PlayNextCross 在 PlayOne 模式按「最高权重 + 全队列随机」挑行，而 OnEnable 会
        -- SetPlayList 填满队列（播完才清空），不清队列时点击可能播成别的行（实测请求 1530514 实播 1020110）
        self.SignBoardPlayer:ClearPlayList()

        if self.Parent.FavorabilityMain then
            self:ForcePlayCross(config.Id, self.Parent.FavorabilityMain.CvType, true, true)
        else
            self:ForcePlayCross(config.Id, nil, true, true)
        end
        -- 注意：这里不再调用 TryPlayCG，避免用“错误的上游 Id”
    end
end

--设置自动播放
function XUiPanelSignBoard:SetAutoPlay(bAutoPlay)
    self.AutoPlay = bAutoPlay
    self.SignBoardPlayer:SetAutoPlay(bAutoPlay)
end

-- 播放队列是否只播放权重最高的动画
function XUiPanelSignBoard:SetPlayOne(bPlayOne)
    self.PlayOne = bPlayOne
    self.SignBoardPlayer:SetPlayOne(bPlayOne)
end

--操作开关
function XUiPanelSignBoard:SetOperateTrigger(bTriggeer)
    self.OperateTrigger = bTriggeer
    if not bTriggeer then
        -- self.PanelOpration.gameObject:SetActiveEx(false)
    end
end

--对话开关
function XUiPanelSignBoard:SetDialogTrigger(bTriggeer)
    self.DialogTrigger = bTriggeer
    if not bTriggeer then
        self:SetPanelLayoutActive(false)
    end
end

--点击开关
function XUiPanelSignBoard:SetClickTrigger(bTriggeer)
    self.ClickTrigger = bTriggeer
end

---====================
--- 设置是否检测陀螺仪摇晃
---@param value boolean
---====================
function XUiPanelSignBoard:SetRoll(value)
    if not XTool.UObjIsNil(self.Acceleration) then
        self.Acceleration.enabled = value
    end
end

function XUiPanelSignBoard:SetPanelLayoutActive(isActive)
    self.PanelChat.gameObject:SetActiveEx(isActive)
    -- 增加设置控制字幕是否显示
    local isShowCaption
    if XDataCenter.SetManager.CaptionType == XSetConfigs.RechargeEnum.Close then
        isShowCaption = false
    else
        isShowCaption = isActive
    end
    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        self.PanelChat.gameObject:SetActiveEx(isShowCaption)
    else
        -- 剧情界面不屏蔽字幕
        if self.Parent.CurrViewType and self.Parent.CurrViewType == self.Parent:GetCurUILikePlotType() then
            if self.Parent.IsCurShowAudioType then
                self.PanelLayout.gameObject:SetActiveEx(isActive)
            else
                self.PanelLayout.gameObject:SetActiveEx(isShowCaption)
            end
        else
            self.PanelLayout.gameObject:SetActiveEx(isShowCaption)
        end
    end
    if not isShowCaption then
        self.TxtSplitCvContent:HideContent()
    end
    self.RoleModel:SetXPostFaicalControllerActive(not isActive)
end

-- 特殊动作屏蔽处理（本我回廊功能）
function XUiPanelSignBoard:SetSpecialFilterAnimId(animId)
    self.SpecialFilterAnimId = animId
end

-- 开关角色看板动作功能
function XUiPanelSignBoard:SetEnable(enable)
    self.Enable = enable
    if enable and self.SignBoardPlayer and self.SignBoardPlayer.LastPlayTime > 0 then
        -- 处理长待机计时
        self.SignBoardPlayer.LastPlayTime = XTime.GetServerNowTimestamp()
    end
end

function XUiPanelSignBoard:SetPrepareDestory()
    self.PrepareDestory = true
end

function XUiPanelSignBoard:IsPrepareDestory()
    return self.PrepareDestory
end

--- 动画开始播放
---@param args System.Object[]
--------------------------
function XUiPanelSignBoard:OnAnimationEnter(evt, args)
    --参数数组 0：UnityEngine.Animator
    --参数数组 1：UnityEngine.AnimatorStateInfo
    if not args or args.Length < 2 then
        return
    end
    local stateInfo = args[1]
    if not self.RoleModel or not self.DisplayCharacterId or self.DisplayCharacterId <= 0 
            or not stateInfo then
        return
    end
    --获取身体层正在播放的动画名
    local actionId = self.RoleModel:GetPlayingStateName(0)
    if not stateInfo:IsName(actionId) then
        return
    end
    self.RoleModel:DoAnimaCrossFinishCallBack()
    self.RoleModel:LoadCharacterUiEffect(self.DisplayCharacterId, actionId)
end

--============================
-- 通用CV播放
--============================
function XUiPanelSignBoard:_DoPlayCv(cvId, cvType, signBoardConfig)
    if not (cvId and cvId > 0) then return end

    -- 如果正在播放，需要打断
    if self.PlayingAudio then
        self.Parent.FavorabilityMain.FavorabilityShow:UnScheduleAudioPlay()
        self.Parent:PlayChangeActionEffect()
        self.PlayingAudio = false
    end

    local targetFace = self.RoleModel and self.RoleModel:GetSkinMeshFace()
    if targetFace and signBoardConfig.IsUseLipSync then
        self.PlayingCv = CS.XNpcSpeechUtility.PlayCvWithLipRealTime(cvId, targetFace, cvType or -1)
    elseif cvType then
        self.PlayingCv = XLuaAudioManager.PlayCvWithCvType(cvId, cvType)
    else
        self.PlayingCv = XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.Voice, cvId or -1)
    end
end

--============================
-- 播放入口: 普通
--============================
function XUiPanelSignBoard:Play(element)
    if not element then return end
    if self.PlayCb then self.PlayCb() end

    self:_PlayUi(element)
    self:_PlayCv(element)
    local actionStarted, fashionId = self:_PlayAction(element, false)

    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        -- AnimOprationBegan/End 在皮肤根 Animation 节点下（Parent=RootUi 无 Animation），经 RootUi.SkinNode 播放
        self.Parent.SkinNode:PlayAnimation("AnimOprationBegan")
        self:AOPAfterOperationShowBegin()
        self:StopTimerShow()
        XScheduleManagerPro.ScheduleOnce(self._OnTimerShowEnd, self, CS.XGame.ClientConfig:GetInt("Interactionbuttonshowtime"))
    end
    return actionStarted, fashionId
end

function XUiPanelSignBoard:AOPAfterOperationShowEnd()
    
end

function XUiPanelSignBoard:AOPAfterOperationShowBegin()
    
end

--============================
-- 播放入口: Cross
--============================
function XUiPanelSignBoard:PlayCross(element)
    if not element then return end
    if self.PlayCb then self.PlayCb() end

    self:_PlayUi(element)
    self:_PlayCv(element)
    local actionStarted, fashionId = self:_PlayAction(element, true)

    -- ★ 在这里决定是否播放 CG：此时 element 就是 PlayNextCross 真正选中的 head
    if self.PendingClickCg then
        -- 只响应“由点击触发”的那一次播放，避免自动播/Idle 也乱放 CG
        self.PendingClickCg = nil

        local finalId = element.SignBoardConfig and element.SignBoardConfig.Id
        if finalId and self.Parent and self.Parent.TryPlayCG then
            local curDisChar = XDataCenter.DisplayManager.GetDisplayChar()
            -- 这里传的是最终动作 Id，而不是 OnMultClick 那个原始 Id
            self.Parent:TryPlayCG(curDisChar.FashionId, finalId)
        end
    end

    XMVCA.XUiMain:SetLastPlaySignBoardCfgId(element.SignBoardConfig.Id)

    if self.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        -- AnimOprationBegan/End 在皮肤根 Animation 节点下（Parent=RootUi 无 Animation），经 RootUi.SkinNode 播放
        self.Parent.SkinNode:PlayAnimation("AnimOprationBegan")
        self:AOPAfterOperationShowBegin()
        self:StopTimerShow()
        XScheduleManagerPro.ScheduleOnce(self._OnTimerShowEnd, self, CS.XGame.ClientConfig:GetInt("Interactionbuttonshowtime"))
    end
    return actionStarted, fashionId
end


--============================
-- UI显示
--============================
function XUiPanelSignBoard:_PlayUi(element)
    local cvId = element.SignBoardConfig.CvId
    local cvType = element.CvType or HaruPlayerPrefs.GetInt("CV_TYPE", DEFAULT_CV_TYPE)
    local content = XTool.IsNumberValid(cvId) and XMVCA.XFavorability:GetCvContentByIdAndType(cvId, cvType) or ""

    self.TxtSplitCvContent:ShowContent(cvId, cvType, content)
    self:ShowNormalContent(not string.IsNilOrEmpty(element.SignBoardConfig.Content) and self.DialogTrigger)
    if not XUiManager.IsHideFunc then
        self.PanelOpration.gameObject:SetActiveEx(element.SignBoardConfig.ShowButton ~= nil and self.OperateTrigger)
    end
end


--============================
-- CV播放调度
--============================
function XUiPanelSignBoard:_PlayCv(element)
    local cvId = element.SignBoardConfig.CvId
    if not (cvId and cvId > 0 and self.CvTrigger) then return end
    
    local cvType = element.CvType or HaruPlayerPrefs.GetInt("CV_TYPE", DEFAULT_CV_TYPE)
    self:_DoPlayCv(cvId, cvType, element.SignBoardConfig)

    -- 播放某些看板Cv时检测静音Bgm
    self.CurElement = element
    if element.SignBoardConfig.TurnOffBgm then
        if self.PlayingCv then
            XLuaAudioManager.MuteAisacByPlayType(XLuaAudioManager.SoundType.Music, true, 0.5)
            self.PlayingCv:AddFinishCallback(function()
                if self.CurElement and element.SignBoardConfig.Id ~= self.CurElement.SignBoardConfig.Id and self.CurElement.SignBoardConfig.TurnOffBgm then
                    -- 还处于Mute的config播放中，暂不做处理
                else
                    XLuaAudioManager.MuteAisacByPlayType(XLuaAudioManager.SoundType.Music, false, 0.5)
                end
            end)
        end
    end
end


--============================
-- 动作/特效
--============================
function XUiPanelSignBoard:_PlayAction(element, isCross)
    local fashionId = self.RoleModel.NowFashionId
    local actionId = element.SignBoardConfig.ActionId
    if not actionId then return false, fashionId end

    local isCanPlay
    if isCross then
        isCanPlay = self:PlayAnimaCross(actionId)
    else
        isCanPlay = self:PlayAnima(actionId)
    end
    self.RoleModel:LoadCharacterUiEffect(tonumber(element.SignBoardConfig.RoleId), actionId)
    return isCanPlay, fashionId
end

return XUiPanelSignBoard
