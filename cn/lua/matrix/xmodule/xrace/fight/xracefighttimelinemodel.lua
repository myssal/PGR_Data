---@class XRaceFightTimelineModel : XModelBase
---@field _MainModel XRaceFightModel
---@field private _MatchId number|nil 本局比赛Id（=roundId）
---@field private _FrameMap table<number, number[]> 帧号 → timelineId 列表（同一帧可多事件，按 Id 升序）
---@field private _CameraIds number[] 按 Time/Id 排序的导播条目 Id
local XRaceFightTimelineModel = XClass(XModelBase, "XRaceFightTimelineModel")

function XRaceFightTimelineModel:OnInit()
    self:ResetAll()
end

function XRaceFightTimelineModel:ClearPrivate()
    self:ResetAll()
end

function XRaceFightTimelineModel:ResetAll()
    self._MatchId = nil
    self._FrameMap = {}
    self._CameraIds = {}
end

---由 Control 扫描全表后构建塞入（Model 只存 id 映射，不持有 CO）
---@param matchId number 本局比赛Id
---@param frameMap table<number, number[]> 帧号 → timelineId 列表（已按 Id 升序）
---@param cameraIds number[]|nil 镜头条目 Id（已按 Time/Id 升序）
function XRaceFightTimelineModel:SetData(matchId, frameMap, cameraIds)
    self._MatchId = matchId
    self._FrameMap = frameMap or {}
    self._CameraIds = cameraIds or {}
end

---由 Control 按 Time/Id 排好序的镜头 Id 列表。
---@return number[]
function XRaceFightTimelineModel:GetCameraIds()
    return self._CameraIds
end

---@return number|nil
function XRaceFightTimelineModel:GetMatchId()
    return self._MatchId
end

---查某帧的全部时间轴条目 Id（同一帧可多事件）
---@param frame number 帧号
---@return number[]|nil
function XRaceFightTimelineModel:GetIdsByFrame(frame)
    return self._FrameMap[frame]
end

return XRaceFightTimelineModel
