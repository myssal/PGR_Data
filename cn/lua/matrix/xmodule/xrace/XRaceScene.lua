---@class XRaceScene : XLuaScene
---@field _Control XRaceControl
local XRaceScene = XMVCA.XScene:Register(nil, "XRaceScene")

function XRaceScene:Ctor(sceneId, roundId, mapId, ids, sceneType, reportName)
    -- 初始化内部变量
    -- 这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
    self._sceneId = sceneId
    self._RoundId = roundId or self._Control:GetCurRound() or 1
    self._Ids = ids or { 1, 2, 3, 4, 5, 6, }
    self._MapId = mapId or 2
    self._SceneType = sceneType or XEnumConst.Race.GameMode.Local -- Playback -- LiveStream -- XEnumConst.Race.GameMode.Local
    self._ReportName = reportName or ""
    -- XLog.Warning("XRaceScene:ids", self._Ids)
end

----------public start----------

function XRaceScene:GetActorUiCamera(actor)
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    return self._XRaceViewManager:GetActorUiCamera(actor - 1)
end

function XRaceScene:SetAutoCamera()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._XRaceViewManager:SetAutoCamera()
end

function XRaceScene:GetRankFinishCount()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    return self._XRaceViewManager.RankFinishCount
end

function XRaceScene:GetRankData()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    return self._XRaceViewManager:GetRankData()
end

function XRaceScene:PlayMatch()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._XRaceViewManager:Play()
end

function XRaceScene:MoveCamera2Index(index)
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._XRaceViewManager:MoveCamera2Index(index - 1)
end

--region 小地图 Lua 接管（原 C# UpdateMapHead）数据转发

---@return number 主路径总里程（千分 int）
function XRaceScene:GetTotalDistance()
    if XTool.UObjIsNil(self._XRaceViewManager) then return 0 end
    return self._XRaceViewManager:GetTotalDistance()
end

---@param actorIndex number 0 基角色下标
---@return number 角色路径总里程（千分 int）
function XRaceScene:GetActorTotalDistance(actorIndex)
    if XTool.UObjIsNil(self._XRaceViewManager) then return 0 end
    return self._XRaceViewManager:GetActorTotalDistance(actorIndex)
end

---@return int[]|nil 主路径事件点距离列表（千分 int），未初始化为 nil
function XRaceScene:GetMainEventDistances()
    if XTool.UObjIsNil(self._XRaceViewManager) then return nil end
    return self._XRaceViewManager:GetMainEventDistances()
end

--endregion

function XRaceScene:InitActor(raceIds, powerUpdateCb, skillUpdateCb)
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._XRaceViewManager:InitActorView(raceIds, powerUpdateCb, skillUpdateCb)
end

function XRaceScene:InitMatch()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._LuaCallback = self._LuaCallback or handler(self, self._OnLuaCallback)
    self._XRaceViewManager:SetLuaCallback(self._LuaCallback)
    self._XRaceViewManager:Init(false)
    self:_InitFrameDataBridge()
    self._XRaceViewManager:Enter(self._SceneType, self._RoundId, self._ReportName)
    -- 镜头初始化归 Lua：固定 prefab 建机位并重放当前选择（镜头数据唯一来源 = timeline 烘焙导出）
    self._Control:GetFightControl():GetCameraControl():OnSceneReady(self._XRaceViewManager.ViewCamera)
end

function XRaceScene:PlayTrackAnim(isPlay)
    if not self._CamTrack then return end
    self._CamTrack.gameObject:SetActive(isPlay)
end

function XRaceScene:CheckMapEffect()
    if not self._MapEffect then return end

    local actor = self._XRaceViewManager:GetRankActor(1)
    if actor.Distance >= self._MapCfg.EffectDistance then
        self._MapEffect.gameObject:SetActive(true)
        self._MapEffect = nil
    end
end

function XRaceScene:Stop()
    if XTool.UObjIsNil(self._XRaceViewManager) then return end
    self._XRaceViewManager.IsLockTime = true
end

----------public end----------

----------private start----------

function XRaceScene:OnEnter()
    self._Control:GetFightControl():OnEnterRace(self._Ids, self._RoundId, self._SceneType)
    self._MapCfg = self._Control:GetRaceMapById(self._MapId)
    self:LoadChildAsync(nil, self._MapCfg.ScenePath, function(loadId, obj)
        self._PrefabRoot = obj
        self:LoadChildAsync(obj, self._MapCfg.SceneRoadPath, function(loadId, obj2)
            if not XTool.UObjIsNil(obj2) then
                self._Road = obj2
                self._SceneRaceGameRoot = self._Road.transform:Find("RaceGame")
                self._CamTrack = self._Road.transform:Find("CamTrack")
                if self._CamTrack then
                    self._CamTrack.gameObject:SetActive(false)
                end
                self._MapEffect = self._Road.transform:Find("MapEffect")
                if self._MapEffect then
                    self._MapEffect.gameObject:SetActive(false)
                end
                self._XRaceViewManager = self._SceneRaceGameRoot:GetComponent(typeof(CS.XRace.XRaceViewManager))

                local mainCamera = self._Road.transform:Find("MainCamera")
                local brain = mainCamera:GetComponent(typeof(CS.Cinemachine.CinemachineBrain))
                brain.m_VcamUpdateMethod = CS.Cinemachine.CinemachineBrain.VcamUpdateMethod.LateUpdate
                self:_BindAudioListener(mainCamera)
            end
            XLuaUiManager.OpenWithCallback("UiRaceFightMain", function()
                self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_OPENED)
            end, self._RoundId, self._Ids, self._SceneType)
        end)
    end)
end

function XRaceScene:_BindAudioListener(mainCamera)
    if XTool.UObjIsNil(CS.XAudioManager.CriAtomListener) then return end
    CS.XAudioManager.ListenerSetParent(mainCamera)
    self._AudioListenerParent = mainCamera
end

function XRaceScene:_ReleaseAudioListener()
    local parent = self._AudioListenerParent
    self._AudioListenerParent = nil
    local listener = CS.XAudioManager.CriAtomListener
    if not XTool.UObjIsNil(parent) and not XTool.UObjIsNil(listener) and listener.transform.parent == parent then
        CS.XAudioManager.ListenerSetParent(nil)
    end
end

function XRaceScene:OnExit()
    self:_ReleaseAudioListener()
    self:_ReleaseFrameDataBridge()
    self._Control:GetFightControl():OnExitRace()
    if not XTool.UObjIsNil(self._XRaceViewManager) then
        if XLoginManager.IsLogin() then
            self._XRaceViewManager:Exit()
        end
    end
end

function XRaceScene:OnDestroy()
end


function XRaceScene:_OnLuaCallback(notifyId, value)
    -- C# 侧传 XRaceEnum.RaceCsNotify 枚举的 int 值（xlua_pushinteger 零装箱）；
    -- if/elseif 展开便于逐分支断点。
    --按运行期频率降序，提高下调用的性能开销（FrameTick 每逻辑帧最高频在最前）
    local EventId = XMVCA.XRace.EventIds
    local CsNotify = XMVCA.XRace.Enum.CsNotify
    local eventId
    if notifyId == CsNotify.FrameTick then
        eventId = EventId.EVENT_FRAME_TICK
    elseif notifyId == CsNotify.Sprint then
        eventId = EventId.EVENT_CS_SPRINT
    elseif notifyId == CsNotify.SprintFinish then
        eventId = EventId.EVENT_CS_SPRINT_FINISH
    elseif notifyId == CsNotify.UpdateRank then
        eventId = EventId.EVENT_CS_RANK_UPDATE
    elseif notifyId == CsNotify.FinishHalf then
        eventId = EventId.EVENT_CS_FINISH_HALF
    elseif notifyId == CsNotify.InitServerDataFinish then
        eventId = EventId.EVENT_CS_INIT_SERVER_DATA_FINISH
    elseif notifyId == CsNotify.Resume then
        eventId = EventId.EVENT_CS_RESUME
    elseif notifyId == CsNotify.Pause then
        eventId = EventId.EVENT_CS_PAUSE
    elseif notifyId == CsNotify.Finish then
        eventId = EventId.EVENT_CS_FINISH
    elseif notifyId == CsNotify.TryAgain then
        eventId = EventId.EVENT_CS_TRY_AGAIN
    elseif notifyId == CsNotify.Error then
        eventId = EventId.EVENT_CS_ERROR
    end
    if eventId then
        self._Control:DispatchEvent(eventId, value)
    end
end



---region FrameDataBridge

---帧数据容器唯一持有源是 XRaceFightModel；Scene 只负责确保就绪并把写入端提供给 C#
function XRaceScene:_InitFrameDataBridge()
    local model = self._Control:GetFightControl():GetFightModel()
    local actorCapacity = math.max(8, #self._Ids, self._XRaceViewManager.RaceActors.Count)
    model:InitFrameData(actorCapacity)
    -- C# 绑定的是 XRaceFrameLuaReceiverModeData 写入端，业务经 GetCurFrameDataLua 等 getter 读取。
    self._XRaceViewManager:SetFrameLuaTarget(model:GetFrameDataLua():GetBridgeTarget())
end

function XRaceScene:_ReleaseFrameDataBridge()
    if not XTool.UObjIsNil(self._XRaceViewManager) then
        self._XRaceViewManager:SetLuaCallback(nil)
        self._XRaceViewManager:SetFrameLuaTarget(nil)
    end
    local frameData = self:GetFrameDataLua()
    if frameData then
        frameData:Reset()
    end
end

---转发查询（历史入口保留；权威获取方为 XRaceFightControl:GetCurFrameDataLua）
---@return XRaceFrameLuaModeData|nil
function XRaceScene:GetFrameDataLua()
    return self._Control:GetFightControl():GetFightModel():GetFrameDataLua()
end


---手动核对同一帧的 C# Raw 与 Lua 两份日志；成功会派发 EVENT_FRAME_TICK（含历史帧），不推进 C# 表现。
---@param frameIndex number
---@return boolean
function XRaceScene:DebugLogFrameSync(frameIndex)
    local frameData = self:GetFrameDataLua()
    if XTool.UObjIsNil(self._XRaceViewManager) or not frameData then return false end
    local success = self._XRaceViewManager:DebugDumpFrameToLua(frameIndex)
    frameData:LogFrame()
    return success
end

---endregion FrameDataBridge

return XRaceScene