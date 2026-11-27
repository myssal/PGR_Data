---@class XRaceFightModel : XModelBase
---@field _MainModel XRaceModel
---@field private _DanmakuModel XRaceFightDanmakuModel
---@field private _TimelineModel XRaceFightTimelineModel
---@field private _SelectedIndex number|nil 1 基赛道索引，-1 为导播
---@field private _CameraTimelineId number|nil 当前导播时间轴条目 Id
---@field private _FrameDataLua XRaceFrameLuaModeData|nil C# dump 的帧数据容器（唯一持有源；其他层经各 Control getter 获取）
---@field private _RaceCharacterIds number[]|nil 本局参赛角色Id列表（进场时写入，随 ResetAll 清理）
---@field private _RoundId number|nil 本局轮次Id（进场时写入，随 ResetAll 清理）
---@field private _SceneType number|nil XEnumConst.Race.GameMode（进场时写入，随 ResetAll 清理）
local XRaceFightModel = XClass(XModelBase, "XRaceFightModel")

function XRaceFightModel:OnInit()
    self._DanmakuModel = self:AddSubModel(require("XModule/XRace/Fight/Danmaku/XRaceFightDanmakuModel"))
    self._TimelineModel = self:AddSubModel(require("XModule/XRace/Fight/XRaceFightTimelineModel"))
    self._FrameDataLua = nil
    self:ResetSelection()
end

function XRaceFightModel:ClearPrivate()
end

function XRaceFightModel:ResetAll()
    self:ResetSelection()
    -- 容器长期持有跨场次复用，仅失效当前帧；重置语义见 Scene:_InitFrameDataBridge 调用处
    if self._FrameDataLua then
        self._FrameDataLua:Reset()
    end
    self._RaceCharacterIds = nil
    self._RoundId = nil
    self._SceneType = nil
end

---@return XRaceFightDanmakuModel
function XRaceFightModel:GetDanmakuModel()
    return self._DanmakuModel
end

---@return XRaceFightTimelineModel
function XRaceFightModel:GetTimelineModel()
    return self._TimelineModel
end


---取帧数据容器（Scene 绑帧桥时确保已就绪；未初始化为 nil）
---@return XRaceFrameLuaModeData|nil
function XRaceFightModel:GetFrameDataLua()
    return self._FrameDataLua
end

---确保容器就绪并复位（Scene 绑帧桥前调用；容量不足时重建，容量绑定 C# 桥后不可改）
---@param actorCapacity number|nil 角色预分配容量，nil/小于默认 8 时按 8
function XRaceFightModel:InitFrameData(actorCapacity)
    if self._FrameDataLua and self._FrameDataLua:GetActorCapacity() >= (actorCapacity or 8) then
        self._FrameDataLua:Reset()
        return
    end
    local XRaceFrameLuaModeData = require("XModule/XRace/Fight/XRaceFrameLuaModeData")
    self._FrameDataLua = XRaceFrameLuaModeData.New(actorCapacity and math.max(8, actorCapacity) or nil)
end



function XRaceFightModel:ResetSelection()
    self._SelectedIndex = nil
    self:ResetCameraState()
end

---镜头业务态只存时间轴 Id，不持有配置或场景对象。
function XRaceFightModel:ResetCameraState()
    self._CameraTimelineId = nil
end

---@return number|nil
function XRaceFightModel:GetCameraTimelineId()
    return self._CameraTimelineId
end

---@param id number|nil
function XRaceFightModel:SetCameraTimelineId(id)
    self._CameraTimelineId = id
end

---@return number|nil
function XRaceFightModel:GetSelectedIndex()
    return self._SelectedIndex
end

---@param index number
function XRaceFightModel:SetSelectedIndex(index)
    self._SelectedIndex = index
end

---@return number[]|nil 本局参赛角色Id列表
function XRaceFightModel:GetRaceCharacterIds()
    return self._RaceCharacterIds
end

---@param characterIds number[] 参赛角色Id列表（进场写入）
function XRaceFightModel:SetRaceCharacterIds(characterIds)
    self._RaceCharacterIds = characterIds
end

---@return number|nil 本局轮次Id
function XRaceFightModel:GetRoundId()
    return self._RoundId
end

---@param roundId number|nil 本局轮次Id（进场写入；测试UI无参进入不覆盖）
function XRaceFightModel:SetRoundId(roundId)
    self._RoundId = roundId
end

---@return number|nil XEnumConst.Race.GameMode
function XRaceFightModel:GetSceneType()
    return self._SceneType
end

---@param sceneType number|nil XEnumConst.Race.GameMode（进场写入；测试UI无参进入不覆盖）
function XRaceFightModel:SetSceneType(sceneType)
    self._SceneType = sceneType
end

return XRaceFightModel
