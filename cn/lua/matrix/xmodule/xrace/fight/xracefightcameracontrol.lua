---@class XRaceFightCameraControl : XControl
---@field private _MainControl XRaceFightControl
---@field private _ViewCamera CS.XRace.XRaceViewCamera|nil Scene 交接的镜头执行器引用
local XRaceFightCameraControl = XClass(XControl, "XRaceFightCameraControl")

-- 手选/时间轴平滑过渡时长（秒），替代原 C# 序列化默认过渡值。
local SmoothBlendTime = 0

--region 生命周期

function XRaceFightCameraControl:AddAgencyEvent()
end

function XRaceFightCameraControl:RemoveAgencyEvent()
end

function XRaceFightCameraControl:OnRelease()
    self._ViewCamera = nil
    self._LastActorState = nil
end

function XRaceFightCameraControl:OnEnterRace()
    self:_SetEvent(true)
    self._MainControl:GetFightModel():ResetCameraState()
end

function XRaceFightCameraControl:OnExitRace()
    self:_SetEvent(false)
    self._ViewCamera = nil
    self._MainControl:GetFightModel():ResetCameraState()
end

---完成角色/镜头/帧桥初始化后建机位、绑定引用并重放当前选择。
---镜头数据唯一来源 = timeline 烘焙导出；机位 prefab 读 RaceConfig 表（Key=DefaultCameraPath；timeline 不含 prefab 信息，路径归配置）。
---默认信任 Scene 交接的执行器可用；prefab 加载失败由 C# 日志暴露，后续命令经空机位检查自动拒绝。
---@param viewCamera CS.XRace.XRaceViewCamera|nil
function XRaceFightCameraControl:OnSceneReady(viewCamera)
    if XTool.UObjIsNil(viewCamera) then return false end
    local prefabPath = self._MainControl:GetRootControl():GetConfigControl():GetDefaultCameraPath()
    viewCamera:InitDirectorCamera(prefabPath)
    self._ViewCamera = viewCamera
    return self:_ApplyCurrentCamera()
end

---选中角色的状态边沿驱动镜头刷新（受击/冲线/完赛切专用机位），替代原 C# ActorRefresh 回调链。
---选择切换后的首次采样也视为边沿；此时镜头已由选择事件切好，SelectActor 同机位短路无副作用。
function XRaceFightCameraControl:_CheckActorCameraState()
    local model = self._MainControl:GetFightModel()
    local index = model:GetSelectedIndex()
    if not index or index < 1 then
        self._LastActorState = nil
        return
    end
    local frameData = self._MainControl:GetCurFrameDataLua()
    local state = frameData and frameData:GetActorState(index)
    if state == nil or state == self._LastActorState then return end
    self._LastActorState = state
    if XTool.UObjIsNil(self._ViewCamera) then return end
    local ViewStatus = CS.XRace.XRaceViewStatus
    -- 冲线/完赛瞬切，其余平滑过渡（blend 秒数显式传给执行器）。
    local blendTime = (state == ViewStatus.CrossLine or state == ViewStatus.Done) and 0 or SmoothBlendTime
    self._ViewCamera:SelectActor(index - 1, blendTime)
end

--endregion

--region event

function XRaceFightCameraControl:_SetEvent(flag)
    local rootControl = self._MainControl:GetRootControl()
    local EventId = XMVCA.XRace.EventIds
    if flag then
        rootControl:AddEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._OnSelectionChanged, self)
        rootControl:AddEventListener(EventId.EVENT_TIMELINE_CAMERA, self._OnTimelineCamera, self)
    else
        rootControl:RemoveEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._OnSelectionChanged, self)
        rootControl:RemoveEventListener(EventId.EVENT_TIMELINE_CAMERA, self._OnTimelineCamera, self)
    end
end


---@param co XTableRaceTimeline
function XRaceFightCameraControl:_OnTimelineCamera(co)
    local model = self._MainControl:GetFightModel()
    if not self:_CheckTimelineCameraISGood(co) then return end
    model:SetCameraTimelineId(co.Id) --仅更新当前的使用摄像机状态
    if model:GetSelectedIndex() == -1 then  -- 导播的情况下才会强制切换一波
        self:_ApplyCurrentCamera()
    end
end

-- 选中导播或者角色  切换镜头。
function XRaceFightCameraControl:_OnSelectionChanged()
    self:_ApplyCurrentCamera()
end

function XRaceFightCameraControl:RefreshCurrentCamera()
    return self:_ApplyCurrentCamera()
end
--endregion

--region 普通逻辑

---倒查首帧之前最近的有效导播镜头。
---@param frameIndex number
function XRaceFightCameraControl:_RestoreDirectorCameraBeforeFrame(frameIndex)
    local model = self._MainControl:GetFightModel()
    local ids = model:GetTimelineModel():GetCameraIds()
    local configControl = self._MainControl:GetRootControl():GetConfigControl()
    for i = #ids, 1, -1 do
        local co = configControl:GetRaceTimelineById(ids[i])
        if co and co.Time < frameIndex and self:_CheckTimelineCameraISGood(co) then
            model:SetCameraTimelineId(co.Id)
            if model:GetSelectedIndex() == -1 then
                self:_ApplyCurrentCamera()
            end
            return
        end
    end
end

---当前帧时间轴处理后，补齐直播首帧缺失的导播状态，再检查选中角色的机位。
function XRaceFightCameraControl:OnFrameTick(frameIndex, isFirstFrame)
    if isFirstFrame then
        local model = self._MainControl:GetFightModel()
        if model:GetSceneType() == XEnumConst.Race.GameMode.LiveStream and not model:GetCameraTimelineId() then
            self:_RestoreDirectorCameraBeforeFrame(frameIndex)
        end
    end
    self:_CheckActorCameraState()
end

 
---初始化/重开及显式点击同一目标仍可重发执行命令。
function XRaceFightCameraControl:_ApplyCurrentCamera()
    local viewCamera = self._ViewCamera
    if XTool.UObjIsNil(viewCamera) then return false end
    local model = self._MainControl:GetFightModel()
    local index = model:GetSelectedIndex()
    if index == -1 then
        local id = model:GetCameraTimelineId()
        local co = id and self._MainControl:GetRootControl():GetConfigControl():GetRaceTimelineById(id)
        if co then return self:_ApplyDirectorCamera(co) end
        -- 无当前条目（首条镜头前/回跳到起点）：应用第一条镜头条目，无条目则保持当前镜头。
        return self:_ApplyFirstDirectorCamera()
    elseif index then
        return viewCamera:SelectActor(index - 1, SmoothBlendTime)
    end
    return false
end

---C# 集合字段取前两个目标编码（缺省 0）；表结构固定两列，直接下标取值（越界返回 nil 走缺省）。
---@param values int[]|nil 配置行集合字段
---@return number, number
function XRaceFightCameraControl:_GetTargetPair(values)
    return values and values[1] or 0, values and values[2] or 0
end

---C# 集合字段取前三轴分量（缺省 0）；表结构固定三列，直接下标取值（越界返回 nil 走缺省）。
---@param values float[]|int[]|nil 配置行集合字段
---@return number, number, number
function XRaceFightCameraControl:_GetXYZ(values)
    return values and values[1] or 0, values and values[2] or 0, values and values[3] or 0
end

---目标必须是本局参赛角色 Id；0 是空目标，不按排名或赛道索引兜底。
---@param co XTableRaceTimeline
---@return boolean
function XRaceFightCameraControl:_CheckTimelineCameraISGood(co)
    local characterIds = self._MainControl:GetFightModel():GetRaceCharacterIds() or table.empty
    local valid = true
    for _, field in ipairs({ "FollowTarget", "LookAtTarget" }) do
        local values = co[field]
        for i = 1, 2 do
            local target = values and values[i] or 0
            if target ~= 0 then
                local found = false
                for _, characterId in ipairs(characterIds) do
                    if characterId == target then
                        found = true
                        break
                    end
                end
                if not found then
                    XLog.Error(string.format("【赌马】%s角色id不存在 无法切镜头。TimelineId=%s，Time=%s，字段=%s[%s]",
                        tostring(target), tostring(co.Id), tostring(co.Time), field, i))
                    valid = false
                end
            end
        end
    end
    return valid
end

---时间轴导播命令。CamChangeTime 为烘焙侧提前量参数（提前打镜头，已折算进条目 Time），运行时不消费；
---切换过渡时长走 SmoothBlendTime 常量。
---@param co XTableRaceTimeline
---@return boolean 
function XRaceFightCameraControl:_ApplyDirectorCamera(co)
    if not self:_CheckTimelineCameraISGood(co) then return false end
    local viewCamera = self._ViewCamera
    if XTool.UObjIsNil(viewCamera) then return false end
    local blendTime = SmoothBlendTime
    local follow1, follow2 = self:_GetTargetPair(co.FollowTarget)
    local look1, look2 = self:_GetTargetPair(co.LookAtTarget)
    local px, py, pz = self:_GetXYZ(co.Position)
    local ex, ey, ez = self:_GetXYZ(co.EulerAngles)
    return viewCamera:SetupDirectorCamera(follow1, follow2, look1, look2, px, py, pz, ex, ey, ez, blendTime)
end

---无当前条目时的导播命令：应用本局第一条镜头条目（镜头数据唯一来源 = timeline 烘焙导出）。
---提前应用不改变到点行为：到点 EVENT_TIMELINE_CAMERA 重发同条目，同机位同参数硬切无视觉变化。
---@return boolean 
function XRaceFightCameraControl:_ApplyFirstDirectorCamera()
    local viewCamera = self._ViewCamera
    if XTool.UObjIsNil(viewCamera) then return false end
    local ids = self._MainControl:GetFightModel():GetTimelineModel():GetCameraIds()
    local co = ids and ids[1] and self._MainControl:GetRootControl():GetConfigControl():GetRaceTimelineById(ids[1])
    if not co then return false end
    return self:_ApplyDirectorCamera(co)
end

--endregion

return XRaceFightCameraControl
