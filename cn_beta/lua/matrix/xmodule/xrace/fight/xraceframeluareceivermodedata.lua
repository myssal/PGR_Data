---@class XRaceFrameLuaReceiverModeData C# 专用写入端，数据字段仅供帧读取门面使用
---@field New fun(actorCapacity: number|nil, capacities: XRaceFrameLuaCapacityOptions|nil): XRaceFrameLuaReceiverModeData
---@field ActorCapacity number
---@field SkillCapacity number
---@field SignalBallCapacity number
---@field EffectGroupCapacity number
---@field EffectCapacity number
---@field _FrameIndex number
---@field _CurTime number 原始比赛时间，不做单位转换
---@field _BannerType number 仅本帧首次触发的全局横幅（0无/1半程/2冲刺），与协议 XRaceBannerType 同值
---@field _Actors XRaceFrameLuaActorModeData[]
---@field _ActorCount number
---@field _IsReady boolean
---@field _ErrorCode number
---@field private _Actor XRaceFrameLuaActorModeData|false
---@field private _List number[]|false
---@field private _ListCount number
---@field private _WriteIndex number
local XRaceFrameLuaReceiverModeData = XClass(nil, "XRaceFrameLuaReceiverModeData")

-- 与 XRaceFrameDataCS2LuaBridge.WriteList / WriteEffects 的 kind 保持一致。
local LIST_KIND = {
    Skill = 1,
    SignalBall = 2,
    MagicEffect = 3,
    BuffEffect = 4,
}

---region 接收端初始化

---@class XRaceFrameLuaCapacityOptions 初始化预分配参数，非 C# dump 数据；绑定后不可修改容量
---@field SkillIdList number|nil 默认 32
---@field SignalBalls number|nil 默认 16
---@field EffectGroups number|nil 默认 64
---@field EffectsPerGroup number|nil 默认 32

---@param actorCapacity number|nil
---@param capacities XRaceFrameLuaCapacityOptions|nil
function XRaceFrameLuaReceiverModeData:Ctor(actorCapacity, capacities)
    capacities = capacities or table.empty
    self.ActorCapacity = actorCapacity or 8
    self.SkillCapacity = capacities.SkillIdList or 32
    self.SignalBallCapacity = capacities.SignalBalls or 16
    self.EffectGroupCapacity = capacities.EffectGroups or 64
    self.EffectCapacity = capacities.EffectsPerGroup or 32
    self:_CheckCapacity(self.ActorCapacity, "ActorCapacity")
    self:_CheckCapacity(self.SkillCapacity, "SkillCapacity")
    self:_CheckCapacity(self.SignalBallCapacity, "SignalBallCapacity")
    self:_CheckCapacity(self.EffectGroupCapacity, "EffectGroupCapacity")
    self:_CheckCapacity(self.EffectCapacity, "EffectCapacity")

    self._FrameIndex = -1
    self._CurTime = 0
    self._BannerType = 0
    self._Actors = {}
    local XRaceFrameLuaActorModeData = require("XModule/XRace/Fight/XRaceFrameLuaActorModeData")
    for i = 1, self.ActorCapacity do
        self._Actors[i] = XRaceFrameLuaActorModeData.New(self.SkillCapacity, self.SignalBallCapacity,
            self.EffectGroupCapacity, self.EffectCapacity)
    end
    self:Invalidate(0)
end

---@param capacity number
---@param name string
function XRaceFrameLuaReceiverModeData:_CheckCapacity(capacity, name)
    assert(type(capacity) == "number" and capacity >= 0 and capacity % 1 == 0,
        name .. " must be a nonnegative integer")
end

---endregion

---region C# 写入协议

---仅供桥按 BeginFrame → 角色及列表写入 → CommitFrame 顺序调用。
---C# 在写入前整帧校验容量；提交前业务 getter 不可读到半帧。
---@param frameIndex number
---@param curTime number
---@param actorCount number
---@param bannerType number 仅本帧首次触发的全局横幅（XRaceBannerType：0无/1半程/2冲刺）
function XRaceFrameLuaReceiverModeData:BeginFrame(frameIndex, curTime, actorCount, bannerType)
    self._IsReady = false
    self._ErrorCode = 0
    self._FrameIndex = frameIndex
    self._CurTime = curTime
    self._BannerType = bannerType or 0
    self._ActorCount = actorCount
    self._Actor = false
    self._List = false
    self._ListCount = 0
    self._WriteIndex = 1
end

---@param index number 1 基角色索引
---@param id number
---@param distance number
---@param state number
function XRaceFrameLuaReceiverModeData:BeginActor(index, id, distance, state)
    local actor = self._Actors[index]
    ---@cast actor XRaceFrameLuaActorModeData
    actor.Id = id
    actor.Distance = distance
    actor.State = state
    actor._SkillCount = 0
    actor._SignalBallCount = 0
    actor.MagicEffectIds._Count = 0
    actor.BuffEffectIds._Count = 0
    self._Actor = actor
end

---@param signalBallId number
---@param accelerateState number
---@param driftPower number
function XRaceFrameLuaReceiverModeData:SetActorState(signalBallId, accelerateState, driftPower)
    local actor = self._Actor
    ---@cast actor XRaceFrameLuaActorModeData
    actor.SignalBallId = signalBallId
    actor.AccelerateState = accelerateState
    actor.DriftPower = driftPower
end

---@param kind number 与 C# 列表种类值一致
---@param key number Magic/Buff 的原始键，其他列表为 0
---@param count number 有效元素数
function XRaceFrameLuaReceiverModeData:BeginList(kind, key, count)
    local actor = self._Actor
    ---@cast actor XRaceFrameLuaActorModeData
    if kind == LIST_KIND.Skill then
        actor._SkillCount = count
        self._List = actor.SkillIdList
    elseif kind == LIST_KIND.SignalBall then
        actor._SignalBallCount = count
        self._List = actor.SignalBalls
    elseif kind == LIST_KIND.MagicEffect or kind == LIST_KIND.BuffEffect then
        local map = kind == LIST_KIND.MagicEffect and actor.MagicEffectIds or actor.BuffEffectIds
        local index = map._Count + 1
        map._Count = index
        map._Keys[index] = key
        map._Counts[index] = count
        self._List = map._Values[index]
    else
        error("Invalid frame list kind")
    end
    self._ListCount = count
    self._WriteIndex = 1
end

---每次最多写四个值，末批以有效计数截断；保留空列表预热调用。
---@param a number
---@param b number
---@param c number
---@param d number
function XRaceFrameLuaReceiverModeData:WriteValues(a, b, c, d)
    local list = self._List
    local index = self._WriteIndex
    local count = self._ListCount
    if index <= count then
        list[index] = a
    end
    if index + 1 <= count then
        list[index + 1] = b
    end
    if index + 2 <= count then
        list[index + 2] = c
    end
    if index + 3 <= count then
        list[index + 3] = d
    end
    self._WriteIndex = index + 4
end

function XRaceFrameLuaReceiverModeData:CommitFrame()
    self._Actor = false
    self._List = false
    self._IsReady = true
end

---@param errorCode number 与 C# SyncError 一致
function XRaceFrameLuaReceiverModeData:Invalidate(errorCode)
    self._IsReady = false
    self._ErrorCode = errorCode
    self._ActorCount = 0
    self._BannerType = 0
    self._Actor = false
    self._List = false
    self._ListCount = 0
    self._WriteIndex = 1
end

---endregion

return XRaceFrameLuaReceiverModeData
