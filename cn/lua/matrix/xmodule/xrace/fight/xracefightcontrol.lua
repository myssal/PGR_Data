---@class XRaceFightControl : XControl 局内战斗总控（时间/弹幕/调试）
---@field private _Model XRaceModel
---@field private _MainControl XRaceControl
---@field private _DanmakuControl XRaceFightDanmakuControl
---@field private _DebugControl XRaceFightDebugControl
---@field private _CameraControl XRaceFightCameraControl
---@field private _CurFrameIndex number|nil 当前逻辑帧号（唯一时间源，GetRaceTime 现场派生时间）
---@field private _FrameGapSeconds number 每帧时长（秒）：C# 静态常量初始化换算一次，逐帧直接乘
local XRaceFightControl = XClass(XControl, "XRaceFightControl")

--region 生命周期

function XRaceFightControl:OnInit()
    self._DanmakuControl = self:AddSubControl(require("XModule/XRace/Fight/Danmaku/XRaceFightDanmakuControl"))
    self._DebugControl = self:AddSubControl(require("XModule/XRace/Fight/XRaceFightDebugControl"))
    self._CameraControl = self:AddSubControl(require("XModule/XRace/Fight/XRaceFightCameraControl"))
    --每帧时长（秒）：C# FrameGapIntTime 为静态常量，初始化换算一次
    self._FrameGapSeconds = CS.XRace.XRaceResConfig.FrameGapIntTime / 1000
end

function XRaceFightControl:AddAgencyEvent()
    self:_SetEvent(true)
end

function XRaceFightControl:RemoveAgencyEvent()
    self:_SetEvent(false)
end

function XRaceFightControl:OnRelease()
    self._DanmakuControl = nil
    self._DebugControl = nil
    self._CameraControl = nil
end

--region 人造生命周期（比赛启停）

---@param characterIds number[]|nil 本局参赛角色Id列表（Scene 进场透传；测试UI无参进入时不覆盖）
---@param roundId number|nil 本局轮次Id（进场写入 Model，弹幕存量拉取读 Model）
---@param sceneType number|nil XEnumConst.Race.GameMode（进场写入 Model）
function XRaceFightControl:OnEnterRace(characterIds, roundId, sceneType)
    local fightModel = self:GetFightModel()
    fightModel:SetRaceCharacterIds(characterIds)
    fightModel:SetRoundId(roundId)
    fightModel:SetSceneType(sceneType)
    fightModel:ResetSelection()
    self._CurFrameIndex = nil --时间轴未就绪，首个逻辑帧 tick（C# dump）后生效
    self:_InitTimelineModel(roundId)
    self._DanmakuControl:OnEnterRace()
    self._CameraControl:OnEnterRace()
end

function XRaceFightControl:OnExitRace()
    self:GetFightModel():ResetSelection()
    self._CurFrameIndex = nil
    self:GetFightModel():GetTimelineModel():ResetAll()
    self._DanmakuControl:OnExitRace()
    self._CameraControl:OnExitRace()
end

--endregion

--region 子控制器

---@return XRaceFightDanmakuControl
function XRaceFightControl:GetDanmakuControl()
    return self._DanmakuControl
end

---@return XRaceFightDebugControl
function XRaceFightControl:GetDebugControl()
    return self._DebugControl
end

---@return XRaceFightCameraControl
function XRaceFightControl:GetCameraControl()
    return self._CameraControl
end

---@return number|nil
function XRaceFightControl:GetCurFrameIndex()
    return self._CurFrameIndex
end

---@return XRaceFightModel
function XRaceFightControl:GetFightModel()
    return self._Model:GetFightModel()
end

--endregion

--region event

---@param flag boolean
function XRaceFightControl:_SetEvent(flag)
    local mainControl = self._MainControl
    if flag then
        mainControl:AddEventListener(XMVCA.XRace.EventIds.EVENT_FRAME_TICK, self._OnFrameTick, self)
    else
        mainControl:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_FRAME_TICK, self._OnFrameTick, self)
    end
end

---逻辑帧回调：记录当前帧号（唯一时间源），时间由 GetRaceTime 现场派生
---（帧内 CurTime 字段语义不可靠，弃用；弹幕换段等消费方经 GetRaceTime 取；小地图/调试控制各自监听同一事件，互不依赖）
---@param frameIndex number dump 进容器的逻辑帧号
function XRaceFightControl:_OnFrameTick(frameIndex)
    if type(frameIndex) == "number" and frameIndex >= 0 then
        local isFirstFrame = self._CurFrameIndex == nil
        self._CurFrameIndex = frameIndex
        self:_HandleBannerEdge()
        self:_HandleTimeLineEvent()
        self._CameraControl:OnFrameTick(frameIndex, isFirstFrame)
    end
end

---赛程横幅边沿：帧数据 BannerType 仅触发帧非 0（服务端保证），检测到即派发。
---同帧去重不缓存上一帧值（BannerType 是"仅本帧首触发"语义，回看倒帧重播也正确）。
---派发值为 XMVCA.XRace.Enum.BannerType 枚举（与协议 XRaceBannerType 同值：1半程/2冲刺）。
function XRaceFightControl:_HandleBannerEdge()
    local frameData = self:GetFightModel():GetFrameDataLua()
    if not frameData or not frameData:GetIsReady() then
        return
    end
    local bannerType = frameData:GetBannerType()
    local BannerEnum = XMVCA.XRace.Enum.BannerType
    if bannerType == BannerEnum.HalfDistance or bannerType == BannerEnum.FinalSprint then
        self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_FIGHT_BANNER, bannerType)
    end
end

--endregion

--region 普通逻辑

---@return number|nil 1 基赛道索引，-1 为导播，nil 为未初始化
function XRaceFightControl:GetSelectedIndex()
    return self:GetFightModel():GetSelectedIndex()
end

---@param index number
---@return boolean 是否变更
function XRaceFightControl:SelectIndexWithNotify(index)
    local EventId = XMVCA.XRace.EventIds
    local model = self:GetFightModel()
    if type(index) ~= "number" or index % 1 ~= 0 then
        return false
    end
    if index ~= -1 and index < 1 then
        return false
    end
    if model:GetSelectedIndex() == index then
        return false
    end
    model:SetSelectedIndex(index)
    self._MainControl:DispatchEvent(EventId.EVENT_FIGHT_SELECTION_CHANGED)
    return true
end

---查询当前帧数据容器的唯一权威入口（UI/调试/其他消费方统一从这里取，勿直碰 Scene/Model）
---@return XRaceFrameLuaModeData|nil 未初始化时为 nil
function XRaceFightControl:GetCurFrameDataLua()
    return self:GetFightModel():GetFrameDataLua()
end

---@return number|nil 本局已运行时间（秒；nil=未在局内或首个逻辑帧未 tick）
---帧号派生，换算与 C# 权威时间轴一致：frameIndex * FrameGapIntTime / 1000
function XRaceFightControl:GetRaceTime()
    local frameIndex = self._CurFrameIndex
    if not frameIndex then
        return nil
    end
    return frameIndex * self._FrameGapSeconds
end

---获取根 Control（XRaceControl），供子级 Control 打断链式访问
---@return XRaceControl
function XRaceFightControl:GetRootControl()
    return self._MainControl
end

--endregion

--region 时间轴

---进场初始化本局时间轴：扫描整表、只留本局（MatchId==matchId）、只存 id 映射（不把 CO 给 Model）
---@param matchId number 本局比赛Id（=roundId）
function XRaceFightControl:_InitTimelineModel(matchId)
    local configControl = self._MainControl:GetConfigControl()
    local frameMap = {}
    local cameraIds = {}
    local TimelineType = XMVCA.XRace.Enum.TimelineType
    for _, co in pairs(configControl:GetRaceTimelineConfigs() or table.empty) do
        if co.MatchId == matchId then
            local ids = frameMap[co.Time]
            if not ids then
                ids = {}
                frameMap[co.Time] = ids
            end
            ids[#ids + 1] = co.Id
            if co.Type == TimelineType.Camera then cameraIds[#cameraIds + 1] = co.Id end
        end
    end
    for _, ids in pairs(frameMap) do
        table.sort(ids)
    end
    table.sort(cameraIds, function(a, b)
        local configA = configControl:GetRaceTimelineById(a)
        local configB = configControl:GetRaceTimelineById(b)
        if configA.Time == configB.Time then return a < b end
        return configA.Time < configB.Time
    end)
    self:GetFightModel():GetTimelineModel():SetData(matchId, frameMap, cameraIds)
end

---处理当前帧的时间轴事件：直接按帧映射 Id 逐条查表派发，不建中间列表（零 GC）
---未进场或当前帧无事件时直接返回；同帧多事件按 Id 升序依次处理
function XRaceFightControl:_HandleTimeLineEvent()
    local frame = self._CurFrameIndex
    if frame == nil then
        return
    end
    local ids = self:GetFightModel():GetTimelineModel():GetIdsByFrame(frame)
    if not ids then return end
    
    local EventId = XMVCA.XRace.EventIds
    local TimelineType = XMVCA.XRace.Enum.TimelineType
    local configControl =  self._MainControl:GetConfigControl()
    for _, id in ipairs(ids) do
        local co = configControl:GetRaceTimelineById(id)
        if co then
            if co.Type == TimelineType.Camera then
                self._MainControl:DispatchEvent(EventId.EVENT_TIMELINE_CAMERA, co)
            elseif co.Type == TimelineType.Narrate then
                self._MainControl:DispatchEvent(EventId.EVENT_TIMELINE_NARRATE, co)
            elseif co.Type == TimelineType.RankShow then
                self._MainControl:DispatchEvent(EventId.EVENT_TIMELINE_RANK_SHOW, co)
            end
            -- 字段级伴随：条目带弹幕 Id 时派发（查 RaceDanmaku 表到点出弹幕，DamakuCount 条）
            if co.DamakuID and co.DamakuID > 0 then
                self._MainControl:DispatchEvent(EventId.EVENT_TIMELINE_DANMAKU, co)
            end
        end
    end
end

--endregion

return XRaceFightControl
