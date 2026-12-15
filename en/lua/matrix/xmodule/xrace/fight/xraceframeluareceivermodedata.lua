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

---@class XRaceFrameLuaCapacityOptions 初始化预分配预算，非数据上限。
---C# 桥按这里的值做上限校验：预算小于真实数据时整帧拒发（表现为小地图/时间轴某段停），所以要留足余量。
---取值依据（12 场帧数据、约 4.6 万帧统计的峰值，括号为余量倍数）：
---  技能 2 条(32×) / 信号球 4 个(8×) / 效果组 12 个(5.3×) / 单组 34 条(7.5×)
---单组 34 条来自维罗妮卡被动 buff 98/99：EffectIds=[9,18] 按层展开，每层 2 条，实测最高 17 层。
---该层数随比赛时长线性增长（约每 190 帧 +1 层），256 条 ≈ 128 层，足够覆盖 5 倍于当前最长场次。
---内存（8 角色）：64/32/64/256 ≈ 4.2MB；若把效果组放到 256 会到 16.5MB，收益不成比例。
---@field SkillIdList number|nil 默认 64
---@field SignalBalls number|nil 默认 32
---@field EffectGroups number|nil 默认 64
---@field EffectsPerGroup number|nil 默认 256

---@param actorCapacity number|nil
---@param capacities XRaceFrameLuaCapacityOptions|nil
function XRaceFrameLuaReceiverModeData:Ctor(actorCapacity, capacities)
    -- 预分配按"实测峰值 × 数倍余量"：C# 桥用这些值做上限校验，槽不够会整帧拒发（小地图/时间轴会停一段）。
    -- 内存主要由 效果组 × 单组条数 决定，技能/信号球很便宜；8 角色整体约 4.2MB、构建约 5ms。
    capacities = capacities or table.empty
    self.ActorCapacity = actorCapacity or 8
    self.SkillCapacity = capacities.SkillIdList or 64
    self.SignalBallCapacity = capacities.SignalBalls or 32
    self.EffectGroupCapacity = capacities.EffectGroups or 64
    self.EffectCapacity = capacities.EffectsPerGroup or 256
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

---仅 Ctor 校验初始化参数；运行期容量只是预分配预算，超出由 _Ensure* 扩容，不校验也不拒收。
---@param capacity number
---@param name string
function XRaceFrameLuaReceiverModeData:_CheckCapacity(capacity, name)
    assert(type(capacity) == "number" and capacity >= 0 and capacity % 1 == 0,
        name .. " must be a nonnegative integer")
end

---角色槽位按需扩容：实际角色数大于预分配预算时补建 Actor 数据对象。
---@param count number 本帧角色数
function XRaceFrameLuaReceiverModeData:_EnsureActorCapacity(count)
    if count <= #self._Actors then
        return
    end
    local XRaceFrameLuaActorModeData = require("XModule/XRace/Fight/XRaceFrameLuaActorModeData")
    for i = #self._Actors + 1, count do
        self._Actors[i] = XRaceFrameLuaActorModeData.New(self.SkillCapacity, self.SignalBallCapacity,
            self.EffectGroupCapacity, self.EffectCapacity)
    end
    self.ActorCapacity = count
end

---endregion

---region C# 写入协议

---仅供桥按 BeginFrame → 角色及列表写入 → CommitFrame 顺序调用。
---预分配只是预算：角色数超出时在这里补槽，列表超出时在 BeginList 补长，整帧数据完整写入（不截断、不弃帧）。
---提交前业务 getter 不可读到半帧。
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
    self:_EnsureActorCapacity(actorCount)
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
---@param count number 有效元素数（可超过预分配预算，超出的元素同样完整写入）
function XRaceFrameLuaReceiverModeData:BeginList(kind, key, count)
    local actor = self._Actor
    ---@cast actor XRaceFrameLuaActorModeData
    if kind == LIST_KIND.Skill then
        actor._SkillCount = count
        self._List = self:_EnsureListSize(actor.SkillIdList, count)
    elseif kind == LIST_KIND.SignalBall then
        actor._SignalBallCount = count
        self._List = self:_EnsureListSize(actor.SignalBalls, count)
    elseif kind == LIST_KIND.MagicEffect or kind == LIST_KIND.BuffEffect then
        local map = kind == LIST_KIND.MagicEffect and actor.MagicEffectIds or actor.BuffEffectIds
        local index = map._Count + 1
        map._Count = index
        map._Keys[index] = key
        map._Counts[index] = count
        self._List = self:_EnsureListSize(map._Values[index], count, map._Values, index)
    else
        error("Invalid frame list kind")
    end
    self._ListCount = count
    self._WriteIndex = 1
end

---列表长度不足时向后补 0 扩容（预分配只是预算，不限制实际条目数）。
---效果组的值列表在组数超出预算时还不存在，这里按 owner[index] 新建并回填。
---@param list number[]|nil 目标列表；nil 时新建
---@param count number 需要的最小长度
---@param owner number[][]|nil 列表容器（效果组用）
---@param ownerIndex number|nil owner 中回填的下标
---@return number[]
function XRaceFrameLuaReceiverModeData:_EnsureListSize(list, count, owner, ownerIndex)
    if not list then
        list = {}
        if owner and ownerIndex then
            owner[ownerIndex] = list
        end
    end
    local size = #list
    if size < count then
        for i = size + 1, count do
            list[i] = 0
        end
    end
    return list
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
