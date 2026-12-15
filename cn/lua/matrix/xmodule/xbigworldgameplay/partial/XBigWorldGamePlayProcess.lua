---@type XBigWorldHelper
local CsHelper = CS.XBigWorldHelper

local XLuaUiDramaNavigator = require("XCommon/XLuaUiDramaNavigator")
local XMipStreamingManager = require("XManager/XMipStreamingManager")

---@class (partial) XBigWorldGamePlayAgency : XAgency
---@type XBigWorldGamePlayAgency 战斗流程管理
local XBigWorldGamePlayAgency = XClassPartial("XBigWorldGamePlayAgency")

local TransitionBlackMaskUiName = "UiBigWorldBlackMaskNormal"
local BeginStoryBlackMaskUiName = "UiBiancaTheatreBlack"

---进入失败或退出后也需要清理过渡黑幕，不依赖大世界运行状态。
local function CloseTransitionBlackMask()
    XLuaUiManager.SafeClose(BeginStoryBlackMaskUiName)
    XLuaUiManager.SafeClose(TransitionBlackMaskUiName)
end

---进入不依赖Stage的大世界。
---@param worldId number 世界id
---@param levelId number 关卡id
---@param enterOp number 进入操作
---@param enterParam number 进入操作的参数
---@return boolean 是否成功发起进入请求
--------------------------
function XBigWorldGamePlayAgency:EnterWorld(worldId, levelId, enterOp, enterParam)
    -- 非Stage入口不更新当前Stage，退出大世界时统一清理。
    worldId = worldId or 0
    levelId = levelId or 0
    return self:_RequestEnterWorld(worldId, levelId, nil, enterOp, enterParam)
end

---请求完成大世界纯AVG剧情关；协议成功即通关，剧情播放由调用方处理。
---@param stageId number 关卡Id
---@param successCallback function|nil 协议成功后的回调
function XBigWorldGamePlayAgency:RequestCompleteStoryStage(stageId, successCallback)
    local request = { StageId = stageId }
    XNetwork.Call("BigWorldEnterStoryRequest", request, function(response)
        if response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
            return
        end

        if successCallback then
            successCallback()
        end
    end)
end

---请求进入大世界Stage，必要时先打开指挥官DIY。
---@param stageId number 关卡Id
---@param successCallback function|nil 成功发起进入世界后的回调
---@param isSkipBeginStory boolean|nil 是否跳过开场剧情
---@param chapterId number|nil 业务章节Id，不传时为0
function XBigWorldGamePlayAgency:RequestEnterStage(stageId, successCallback, isSkipBeginStory, chapterId)
    if chapterId == nil then
        chapterId = 0
    end

    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        local errorMessage = "请求进入大世界关卡失败，关卡不存在，StageId=" .. tostring(stageId)
        XLog.Error(errorMessage)
        self:DoEnterWorldFailure()
        return
    end

    local enterStage = function()
        self:_RequestEnterStage(chapterId, stageId, successCallback, isSkipBeginStory)
    end

    if not stageConfig.NeedCommander then
        enterStage()
        return
    end

    XMVCA.XMainLineBW:GetBigWorldGamePlayAgency():ProcessCommanderBeforeEnterStage(enterStage)
end

---请求服务端校验Stage，统一处理战前剧情后再请求世界。
---@param chapterId number 业务章节Id
---@param stageId number 关卡Id
---@param successCallback function|nil 成功发起进入世界后的回调
---@param isSkipBeginStory boolean|nil 是否跳过开场剧情
function XBigWorldGamePlayAgency:_RequestEnterStage(chapterId, stageId, successCallback, isSkipBeginStory)
    local request = { ChapterId = chapterId, StageId = stageId }
    XNetwork.Call("BigWorldEnterStageRequest", request, function(response)
        if response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
            self:DoEnterWorldFailure()
            return
        end

        -- 先添加首次进入关卡的空占位，已有数据不覆盖，等待服务端同步刷新。
        self._Model:AddStageData({ StageId = stageId })

        -- 服务端未指定Level时，由EnterStageWorld使用配置起始Level。
        local levelId = XTool.IsNumberValid(response.LevelId) and response.LevelId or nil

        -- 统一先处理战前剧情；无需播放时立即继续进入世界。
        self:_PlayStageBeginStory(stageId, isSkipBeginStory, function()
            local isRequestSent = self:EnterStageWorld(stageId, levelId)
            if not isRequestSent then
                self:DoEnterWorldFailure()
                return
            end

            -- 世界请求已发出，此回调不表示世界加载完成。
            if successCallback then
                successCallback()
            end
        end)
    end, nil, self._OnEnterWorldFailure, self._OnEnterWorldFailure)
end

---进入指定大世界Stage；未指定LevelId时使用StageLevel配置的起始Level。
---@param stageId number StageId
---@param levelId number|nil LevelId
---@return boolean 是否成功发起进入请求
function XBigWorldGamePlayAgency:EnterStageWorld(stageId, levelId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        XLog.Error(string.format("进入大世界Stage失败，找不到Stage配置，StageId=%s", tostring(stageId)))
        return false
    end

    local stageLevelConfig = self:GetStageLevelConfig(stageId, true)
    if not stageLevelConfig then
        XLog.Error(string.format("进入大世界Stage失败，找不到StageLevel配置，StageId=%s", tostring(stageId)))
        return false
    end

    local worldId = stageLevelConfig.WorldId
    if not XTool.IsNumberValid(worldId) then
        XLog.Error(string.format("进入大世界Stage失败，WorldId无效，StageId=%s，WorldId=%s", tostring(stageId), tostring(worldId)))
        return false
    end

    if levelId == nil then
        levelId = stageLevelConfig.StartLevelId
    end
    if not XTool.IsNumberValid(levelId) then
        XLog.Error(string.format("进入大世界Stage失败，LevelId无效，StageId=%s，LevelId=%s", tostring(stageId), tostring(levelId)))
        return false
    end

    return self:_RequestEnterWorld(worldId, levelId, stageId)
end

---Stage请求成功后处理战前剧情，需要播放时先开启过渡黑幕，否则立即继续请求世界。
---@param stageId number 本次剧情关联的关卡Id
---@param isSkipBeginStory boolean|nil 是否跳过战前剧情
---@param continueEnter function 剧情播放回调或无需播放后的继续操作
function XBigWorldGamePlayAgency:_PlayStageBeginStory(stageId, isSkipBeginStory, continueEnter)
    if XTool.IsNumberValid(stageId) and not isSkipBeginStory then
        local beginStoryId = self:GetBeginStoryId(stageId)
        local isKeepPlayingStory = self:IsKeepPlayingStory(stageId)
        local isStagePassed = self:IsStagePassed(stageId)
        local isNeedPlayStory = beginStoryId and (isKeepPlayingStory or not isStagePassed)
        if isNeedPlayStory then
            if XLuaUiDramaNavigator.Exists(beginStoryId) then
                self:_PlayStageBeginStoryWithBlackMask(stageId, beginStoryId, continueEnter)
                return
            else
                XLog.Error("战前剧情不存在，已跳过。StageId=", stageId, "StoryId=", beginStoryId)
            end
        end
    end

    continueEnter()
end

---独立于大世界模块的黑幕打开并置黑后播放剧情，进入战斗或失败时统一清理。
---@param stageId number 关卡Id
---@param storyId string 剧情章节标识
---@param continueEnter function 剧情结束后的进关操作
function XBigWorldGamePlayAgency:_PlayStageBeginStoryWithBlackMask(stageId, storyId, continueEnter)
    local playStory = function()
        local blackMaskUi = XLuaUiManager.GetTopLuaUi(BeginStoryBlackMaskUiName)
        -- 共享Prefab默认透明，当前进关流程只修改本次界面实例。
        local backgroundColor = blackMaskUi.ImgBackground.color
        backgroundColor.a = 1
        blackMaskUi.ImgBackground.color = backgroundColor
        XLuaUiDramaNavigator.Open(storyId, continueEnter, 0, stageId)
    end

    if XLuaUiManager.IsUiShow(BeginStoryBlackMaskUiName) then
        playStory()
        return
    end

    XLuaUiManager.OpenWithCallback(BeginStoryBlackMaskUiName, playStory)
end

---发送进入大世界请求。
---@param worldId number 世界Id
---@param levelId number LevelId
---@param stageId number|nil StageId
---@param enterOp number|nil 进入操作
---@param enterParam number|nil 进入操作参数
---@return boolean 是否成功发起进入请求
function XBigWorldGamePlayAgency:_RequestEnterWorld(worldId, levelId, stageId, enterOp, enterParam)
    if self:IsInGame() then
        if self:GetCurrentWorldId() == worldId and self:GetCurrentLevelId() == levelId then
            XLog.Warning(string.format("当前已经在世界[%d]关卡[%d]中", worldId, levelId))
            return false
        end
    end
    self._EnterOperate = enterOp
    self._EnterOpParam = enterParam
    if CS.XAssetCollectManager.SetAutoSkyGardenCollect then
        CS.XAssetCollectManager.SetAutoSkyGardenCollect(true)
    end
    XNetwork.Call("BigWorldEnterWorldRequest", {
        WorldId = worldId,
        LevelId = levelId,
        UniverseType = self._Model:GetUniverseType(XTool.IsNumberValid(worldId) and worldId or 400),
    }, function(response)
        self._CurrentWorldId = worldId
        self:OnEnterWorldResponse(response, stageId)
    end, nil, self._OnEnterWorldFailure, self._OnEnterWorldFailure)
    return true
end

---校验世界响应，使用有效响应初始化世界。
---@param response --Protocol.Protocol.Frontend.BigWorldEnterWorldResponse
---@param stageId number|nil 本次进入关联的StageId
--------------------------
function XBigWorldGamePlayAgency:OnEnterWorldResponse(response, stageId)
    if response.Code ~= XCode.Success then
        XUiManager.TipCode(response.Code)
        self:DoEnterWorldFailure()
        return
    end
    
    local enterResultData = response.EnterResultData
    if not enterResultData then
        XLog.Error("EnterResultData is nil, 进入大世界失败!")
        self:DoEnterWorldFailure()
        return
    end
    local worldData = enterResultData.WorldData
    if not worldData then
        XLog.Error("WorldData is nil, 进入大世界失败!")
        self:DoEnterWorldFailure()
        return
    end
    if stageId ~= nil then
        self._CurrentStageId = stageId
    end

    self:_EnterWorldWithResponse(response, worldData)
end

---使用进入世界协议的有效响应初始化大世界。
---@param response Protocol.Protocol.Frontend.BigWorldEnterWorldResponse
---@param worldData Protocol.Protocol.Frontend.BigWorldData
function XBigWorldGamePlayAgency:_EnterWorldWithResponse(response, worldData)
    self._EnterWorldResponseData = response
    --初始化世界id和关卡id
    local worldId, levelId = worldData.WorldId, worldData.LevelId
    self:_InitWorldId(worldId)
    self:_InitLevelId(levelId)
    self:_InitMVCA()
    self:_InitConfig()
    self:_InitWorld()
    self:_InitBigWorldType()
    self:_InitGamePlayState()
    self:RequestOnModuleLoadComplete()
end

--- 模块加载完成后再请求系统数据
--------------------------
function XBigWorldGamePlayAgency:RequestOnModuleLoadComplete()
    XNetwork.Call("BigWorldOnModuleLoadCompleteRequest", nil, 
            self._OnModuleLoadComplete, nil, self._OnEnterWorldFailure)
end

--- 模块加载完成后再请求系统数据回调
---@param response --Protocol.Protocol.Frontend.BigWorldOnModuleLoadCompleteResponse
--------------------------
function XBigWorldGamePlayAgency:OnModuleLoadComplete(response)
    if response.Code ~= XCode.Success then
        XUiManager.TipCode(response.Code)
        self:DoEnterWorldFailure()
        return
    end
    --更新玩家数据
    self:UpdatePlayerData(self._EnterWorldResponseData)
    -- 加载大世界引导数据，第一次进入DIY时还未进入战斗，所以提前加载
    self:_LoadGuide()
    XMVCA.XBigWorldService:InitQuestItemMap(self._EnterWorldResponseData.DlcQuestBag)
    --初始化战斗
    CS.StatusSyncFight.XFight.Init()
    --触发当前大世界开场引导
    local gameAgency = self:GetCurrentAgency()
    if gameAgency then
        gameAgency:BeginOpenGuide()
    end
    --添加进入操作
    XMVCA.XBigWorldFunction:AddEnterOperate(self._EnterOperate, self._EnterOpParam)
    self._EnterOperate = nil
    self._EnterOpParam = nil
end

--- 退出大世界
--------------------------
---@param exitCallback function|nil 完成全部退出清理后的回调，传入时由调用方接管过渡黑幕
---@param isOpenTransitionBlackMask boolean|nil 清理界面后打开过渡黑幕，立即置黑后退出
function XBigWorldGamePlayAgency:ExitWorld(exitCallback, isOpenTransitionBlackMask)
    self._CurrentStageId = 0
    self._CurrentWorldId = 0
    if not self:IsInGame() then
        return
    end
    self._ExitWorldCallback = exitCallback
    if isOpenTransitionBlackMask and not exitCallback then
        self._ExitWorldCallback = CloseTransitionBlackMask
    end
    self:_DisposeX3C()

    local gameAgency = self:GetCurrentAgency()
    if not gameAgency:IsBigWorldUIClearDelayed() then
        XMVCA.XBigWorldUI:ClearBigWorldUI()
    end
    local exitFight = function()
        -- 黑幕打开期间可能已登出或完成强制清理，不再发起退出。
        if not self:IsInGame() then
            return
        end
        if isOpenTransitionBlackMask then
            local blackMaskUi = XLuaUiManager.GetTopLuaUi(TransitionBlackMaskUiName)
            blackMaskUi:SetBlackImmediately()
        end
        CS.StatusSyncFight.XFightClient.RequestExitFight()
        gameAgency:Exit()
        CS.XProfilingLuaUtils.PerfSightRegionExit()
        if CS.XAssetCollectManager.SetAutoSkyGardenCollect then
            CS.XAssetCollectManager.SetAutoSkyGardenCollect(false)
        end
    end

    if isOpenTransitionBlackMask and not XMVCA.XBigWorldUI:IsShow(TransitionBlackMaskUiName) then
        XMVCA.XBigWorldUI:OpenWithCallback(TransitionBlackMaskUiName, exitFight)
    else
        exitFight()
    end
end

--- 更新进入大世界玩法数据
---@param callback function 协议回调
--------------------------
function XBigWorldGamePlayAgency:RequestGetEnterBigWorldData(callback)
    if not self:IsInGame() then
        XLog.Error("请先进入玩法，再请求更新数据！")
        return
    end
    XNetwork.Call("BigWorldGetEnterWorldDataRequest", nil, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        self._EnterWorldResponseData = res
        if callback then
            callback()
        end
    end)
end

---进入大世界失败
--------------------------
function XBigWorldGamePlayAgency:DoEnterWorldFailure()
    self._EnterOperate = nil
    self._EnterOpParam = nil
    self._EnterWorldResponseData = nil
    if CS.XAssetCollectManager.SetAutoSkyGardenCollect then
        CS.XAssetCollectManager.SetAutoSkyGardenCollect(false)
    end

    if not self:IsInGame() then
        CloseTransitionBlackMask()
        return
    end

    if CS.StatusSyncFight.XFightClient.FightInstance then
        self:ExitWorld(CloseTransitionBlackMask)
        return
    end

    local gameAgency = self:GetCurrentAgency()
    if not gameAgency:IsBigWorldUIClearDelayed() then
        XMVCA.XBigWorldUI:ClearBigWorldUI()
    end

    self._ExitWorldCallback = CloseTransitionBlackMask
    self:_DisposeX3C()
    gameAgency:Exit()
    self:ExitFight()
end

--- 进入战斗
--------------------------
function XBigWorldGamePlayAgency:EnterFight()
    local response = self._EnterWorldResponseData
    local enterResultData = response and response.EnterResultData
    if not enterResultData then
        XLog.Error("enterResultData is nil, 进入大世界失败!")
        self:DoEnterWorldFailure()
        return
    end
    CS.XProfilingLuaUtils.PerfSightRegionEnter("SkyGardenProcess")
    
    local worldData, fightData, levelData = enterResultData.WorldData, enterResultData.FightData, enterResultData.LevelData
    local gameAgency = self:GetCurrentAgency()
    -- 对应大世界执行进入战斗前逻辑
    if gameAgency then
        gameAgency:BeforeEnterGame()
    end
    -- 通知进入战斗前
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BEFORE_ENTER_GAME)
    -- 实际进入战斗
    local args = self:CreateClientArgs()
    CS.StatusSyncFight.XFightClient.EnterFight(worldData, fightData, levelData, XPlayer.Id, args)
    -- 进入战斗前会清理掉系统行为树数据
    XMVCA.XDlcWorld:OnEnterFight(self:GetCurrentWorldId())
    --首次进入战斗会有黑幕进行开场引导，这里尝试关闭
    CloseTransitionBlackMask()
    -- 对应大世界执行进入战斗后逻辑
    if gameAgency then
        gameAgency:AfterEnterGame()
    end
    --置空数据
    self._EnterWorldResponseData = nil
end

--- 退出战斗
---@param targetInputMapId XInputMapId|nil 退出后使用的输入映射，省略时保留当前映射
--------------------------
function XBigWorldGamePlayAgency:ExitFight(targetInputMapId)
    if not self:IsInGame() then
        return
    end
    local exitCallback = self._ExitWorldCallback
    self._ExitWorldCallback = nil
    local gameAgency = self:GetCurrentAgency()
    if gameAgency then
        gameAgency:ExitFight()
    end
    --退出前请求红点
    self:RequestRefreshBigWorldMainRedPoint()
    self:_DisposeBigWorldType()
    self:_DisposeGamePlayState()
    self:_DisposeX3C()
    CS.StatusSyncFight.XWorldSaveSystem.Cleanup()
    self:_UnloadGuide()
    self:_DisposeOpenGuide()
    self:_DisposeConfig()
    self:_DisposeWorld()
    self:_DisposeMVCA()
    --清理掉数据
    self:_DisposeTempVar()
    --关闭流式纹理
    XMipStreamingManager.ExitBigWorld()
    if not XLoginManager.IsLogin() then
        return
    end

    -- 结算页销毁可能恢复战内键位，等旧玩法清理完成后再切回局外输入。
    if targetInputMapId and CS.XInputManager.CurInputMapID ~= targetInputMapId then
        CS.XInputManager.SetCurInputMap(targetInputMapId)
    end

    if exitCallback then
        exitCallback()
    end
end

--- 登出/强制清理：无论当前是否 InGame，都把大世界相关标记位复位、卸载相关资源
--- 由 XLoginManager.ClearGame 调用
--------------------------
function XBigWorldGamePlayAgency:ClearGame()
    if self:IsInGame() then
        self:ExitFight()
    else
        self:_DisposeMVCA()
        XMipStreamingManager.ExitBigWorld()
    end
end

function XBigWorldGamePlayAgency:ExitDlcFightAndEnterFubenFight()
    local gameAgency = self:GetCurrentAgency()
    if gameAgency then
        gameAgency:ExitFight()
    end
    --退出前请求红点
    self:RequestRefreshBigWorldMainRedPoint()
    self:_DisposeBigWorldType()
    self:_DisposeX3C()
    CS.StatusSyncFight.XWorldSaveSystem.Cleanup()
    self:_UnloadGuide()
    self:_DisposeOpenGuide()
    self:_DisposeConfig()
    self:_DisposeWorld()
    --因为打开fuben战斗的时候会卸载空花，但是Control还在被持有，不可以卸载
    -- self:_DisposeMVCA()
    --清理掉数据
    self:_DisposeActivityAgency()
    self:_DisposeTempVar()

    --关闭流式纹理
    XMipStreamingManager.ExitBigWorld()
end

--- 战斗事件通知，进入战斗（已经进入）
function XBigWorldGamePlayAgency:OnEventEnterFight()
    if not self:IsInGame() then
        return
    end
    local gameAgency = self:GetCurrentAgency()
    if gameAgency then
        gameAgency:EnterFight()
    end
    -- 通知进入大世界
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_AFTER_ENTER_GAME)
    --开启流式纹理
    XMipStreamingManager.EnterBigWorld()
end

--- 大世界内关卡切换（如传送出/入法奥斯）时同步流式纹理 / LOD mesh 状态
--- 由 EVENT_FIGHT_ENTER_LEVEL 触发；levelId 已写入 Model，IsInFaos() 返回新值
function XBigWorldGamePlayAgency:_RefreshStreamingOnLevelEnter()
    XMipStreamingManager.Refresh()
end

--- 战斗事件通知，退出战斗
function XBigWorldGamePlayAgency:OnEventExitFight()
    --战斗事件通知的退出战斗，如果此时已经登出了，则不通过事件去清除数据
    --会在登出时调用 OnExitFight
    --否则会出现，界面还引用control,但是已经去释放Agency了
    if not XLoginManager.IsLogin() then
        return
    end
    if self:_HasGamePlayState(self.BigWorldGamePlayState.InFight) then
        self:ExitDlcFightAndEnterFubenFight()
    else
        self:ExitFight(CS.XInputMapId.System)
    end
end

--- 创建进入战斗的回调参数 
--------------------------
function XBigWorldGamePlayAgency:CreateClientArgs()
    if not self._ClientArgs then
        self._ClientArgs = CS.StatusSyncFight.XFightClientArgs()
    end

    self._ClientArgs.LoadProgressCb = Handler(self, self.OnLoadingProgress)
    self._ClientArgs.OpenLoadingUiCb = Handler(self, self.OnOpenLoadingUi)
    self._ClientArgs.CloseLoadingUiCb = Handler(self, self.OnCloseLoadingUi)

    return self._ClientArgs
end

-- 进大世界加载进度
---@param progress number
function XBigWorldGamePlayAgency:OnLoadingProgress(progress)
end

--- 战斗打开loading
---@param worldId number 世界Id
---@param levelId number 关卡Id
---@param groupId number 界面组Id
function XBigWorldGamePlayAgency:OnOpenLoadingUi(worldId, levelId, groupId)
    XMVCA.XBigWorldLoading:OpenLoadingByGroupId(groupId)
end

--- 战斗关闭loading；玩法退出且Loading模块已注销时，跳过尾部回调的模块访问。
--------------------------
function XBigWorldGamePlayAgency:OnCloseLoadingUi()
    if self:_HasGamePlayState(self.BigWorldGamePlayState.InFight) then
        self:_RemoveGamePlayState(self.BigWorldGamePlayState.InFight)
    end
    if not self:IsInGame() and not XMVCA:IsRegisterAgency(ModuleId.XBigWorldLoading) then
        return
    end
    XMVCA.XBigWorldLoading:CloseCurrentLoading()
end

--- 开场引导完成
--------------------------
function XBigWorldGamePlayAgency:OnOpenGuideFinished()
    self:RequestFightWorldSave()
    self:_InitX3C()
    self:_InitActivityAgency()
    self:_DisposeOpenGuide()
end

--- 异步退出Dlc战斗
---@param cb function 执行完成时，该协程才算完成 
--------------------------
function XBigWorldGamePlayAgency:DoExitDlcFightAsync(cb)
    if not self:IsInGame() then
        if cb then cb() end
        return
    end
    XEventManager.AddEventListener(XEventId.EVENT_FIGHT_FINISH_SETTLE, self.OnExitFubenFightAndEnterDlcFight, self)
    self:_AddGamePlayState(self.BigWorldGamePlayState.InFight)
    --退出战斗
    CS.StatusSyncFight.XFightClient.RequestExitFight(true)
    while self:IsInGame() do
        asynWaitSecond(0.1)
    end
    if cb then cb() end
end

--- 获取退出Dlc战斗的异步函数
---@return function
--------------------------
function XBigWorldGamePlayAgency:GetExitDlcFightAsyncFunc()
    if not self:IsInGame() then
        return
    end
    return asynTask(function(cb)
        self:DoExitDlcFightAsync(cb)
    end)
end

--- 退出副本战斗，恢复Dlc战斗，策划需要在结算界面关闭时从新进入dlc战斗
--------------------------
function XBigWorldGamePlayAgency:OnExitFubenFightAndEnterDlcFight()
    XEventManager.RemoveEventListener(XEventId.EVENT_FIGHT_FINISH_SETTLE, self.OnExitFubenFightAndEnterDlcFight, self)
    if not self:_HasGamePlayState(self.BigWorldGamePlayState.InFight) then
        return
    end
    --锁住UI自动恢复
    CsXUiManager.Instance:SetRevertAndReleaseLock(true)
    self:EnterWorld(self._CurrentWorldId or 400)
end

--- 组装数据，发送战斗侧，战斗同步服务器
--------------------------
function XBigWorldGamePlayAgency:RequestFightWorldSave()
    local worldId = self:GetCurrentWorldId()
    
    local worldSystem = CS.StatusSyncFight.XWorldSaveSystem

    if worldSystem.ReceivedWorldSaveDataCb == nil then
        worldSystem.ReceivedWorldSaveDataCb = self._OnReceivedWorldSaveData
    else
        worldSystem.ReceivedWorldSaveDataCb = worldSystem.ReceivedWorldSaveDataCb + self._OnReceivedWorldSaveData
    end
    
    CS.StatusSyncFight.XWorldSaveSystem.RequestWorldSave(worldId)
end 

--- 玩家进入DlcWorld时，服务器返回消息的回调
---@param worldSaveData Protocol.Protocol.Frontend.DlcWorldSaveDataResponse
---@return 
--------------------------
function XBigWorldGamePlayAgency:OnReceivedWorldSaveData(worldSaveData)
    self:UpdateWorldData(worldSaveData)
    self:EnterFight()
    --收到数据后，取消注册
    local worldSystem = CS.StatusSyncFight.XWorldSaveSystem
    if worldSystem.ReceivedWorldSaveDataCb == nil then
        return
    end
    if not self._OnReceivedWorldSaveData then
        return
    end
    worldSystem.ReceivedWorldSaveDataCb = worldSystem.ReceivedWorldSaveDataCb - self._OnReceivedWorldSaveData
end


--region 初始化-销毁

function XBigWorldGamePlayAgency:_InitWorldId(worldId)
    self._Model:SetCurrentWorldId(worldId)
    self:SetCurrentGameAgency(worldId)
end

function XBigWorldGamePlayAgency:_InitLevelId(levelId)
    self._Model:SetCurrentLevelId(levelId)
end

function XBigWorldGamePlayAgency:_InitX3C()
    if not self:IsInGame() then
        return
    end

    self:_DisposeX3C()
    local gameAgency = self:GetCurrentAgency()
    if gameAgency then
        gameAgency:InitX3C()
    end
end

function XBigWorldGamePlayAgency:_DisposeX3C()
    XMVCA.X3CProxy:ClearHandlers()
end

function XBigWorldGamePlayAgency:_InitWorld()
    CS.XWorldEngine.Launch()
end

function XBigWorldGamePlayAgency:_DisposeWorld()
    CS.XWorldEngine.Exit()
    self._CurrentUniverseType = XEnumConst.DlcWorld.UniverseType.None
end

function XBigWorldGamePlayAgency:_InitConfig()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:InitConfig()
end

function XBigWorldGamePlayAgency:_DisposeConfig()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:DisposeConfig()
end

function XBigWorldGamePlayAgency:_InitMVCA()
    local moduleId
    if self:IsInGame() then
        moduleId = self._CurrentModuleId
    else
        XLog.Error("_InitMVCA 调用时未设置 _CurrentModuleId")
        return
    end

    -- 懒注册职责集中在这里：注册 + InitDynamicRegister 由本入口负责，GetCurrentAgency 不再有副作用
    if not XMVCA:IsRegisterAgency(moduleId) then
        XMVCA:RegisterAgency(moduleId)
        local agency = XMVCA:GetAgency(moduleId)
        if agency then
            agency:InitDynamicRegister()
        end
    end

    -- 经 GetCurrentAgency 解包：MainLineBW 等模块把玩法承载层挂在子 Agency 上（GetBigWorldGamePlayAgency），
    -- 直接 XMVCA:GetAgency(moduleId) 拿到的是模块壳，没有 DoRegisterMVCA
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:DoRegisterMVCA()
end

function XBigWorldGamePlayAgency:_DisposeMVCA()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:DoUnRegisterMVCA()
    self:_DisposeActivityAgency()
end

function XBigWorldGamePlayAgency:_LoadGuide()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:LoadGuide()
end

function XBigWorldGamePlayAgency:_UnloadGuide()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:UnloadGuide()
end

function XBigWorldGamePlayAgency:_DisposeOpenGuide()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency then
        return
    end
    gameAgency:TryExitOpenGuide()
end

--- 初始化大世界类型
function XBigWorldGamePlayAgency:_InitBigWorldType()
    local worldId = self:GetCurrentWorldId()
    local worldType = XMVCA.XDlcWorld:GetWorldTypeById(worldId)

    if XTool.IsNumberValid(worldType) then
        CsHelper.SetBigWorldType(worldType)
    else
        XLog.Error("当前WorldId = " .. tostring(worldId) .. "未配置WorldType!")
    end
end
function XBigWorldGamePlayAgency:_DisposeBigWorldType()
    CsHelper.SetBigWorldType(CsHelper.BigWorldType.None)
end

function XBigWorldGamePlayAgency:_InitGamePlayState()
    --从战斗切换
    if self:_HasGamePlayState(self.BigWorldGamePlayState.InFight) then
        return
    end
    --进入大世界后切换状态
    self._GamePlayState = self.BigWorldGamePlayState.InBigWorld
end

function XBigWorldGamePlayAgency:_DisposeGamePlayState()
    --退出大世界后切换状态
    self._GamePlayState = self.BigWorldGamePlayState.None
end

function XBigWorldGamePlayAgency:_AddGamePlayState(state)
    --添加大世界游玩状态
    self._GamePlayState = self._GamePlayState | state
end

function XBigWorldGamePlayAgency:_RemoveGamePlayState(state)
    --移除大世界游玩状态
    self._GamePlayState = self._GamePlayState & (~state)
end

function XBigWorldGamePlayAgency:_HasGamePlayState(state)
    return (self._GamePlayState & state) ~= 0
end

function XBigWorldGamePlayAgency:_InitActivityAgency()
    local gameAgency = self:GetCurrentAgency()
    if not gameAgency:IsActivityAgencyEnabled() then
        return
    end

    local templates = self._Model:GetAllActivityTemplates()
    for _, t in pairs(templates) do
        local moduleId = t.ModuleId
        if moduleId then
            ---@type XBigWorldActivityAgency
            local agency = XMVCA:GetAgency(moduleId)
            agency:SetConfig(t)
            agency:RegisterActivityAgency()
        else
            XLog.Error(string.format("活动：%s 未找到对应模块", t.Id))
        end
    end
end

function XBigWorldGamePlayAgency:_DisposeActivityAgency()
    self._ActivityAgency = {}
    self._Level2Agency = {}
end

---清理本次大世界玩法的临时状态，避免带入下次玩法。
function XBigWorldGamePlayAgency:_DisposeTempVar()
    if self:IsInGame() then
        local gameAgency = self:GetCurrentAgency()
        if gameAgency:IsModuleReleaseOnExitEnabled() then
            XMVCA:ReleaseModule(self._CurrentModuleId)
        end
    end
    self._Camera = false
    self._CurrentModuleId = false
    self._CurrentStageId = 0
    self._MarkUiName = {}
    XEventManager.DispatchEvent(XEventId.EVENT_BIG_WORLD_GAME_PLAY_CHANGED, false)
    self._Model:Clear()
    self:ClearDebugState()

    CS.XTableManager.ReleaseTable()
end

--endregion
