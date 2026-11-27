---@class XRaceFrameLuaModeData 已提交帧的只读入口，不向业务暴露可变容器
---@field private _Receiver XRaceFrameLuaReceiverModeData
local XRaceFrameLuaModeData = XClass(nil, "XRaceFrameLuaModeData")

---region 生命周期

---容量是预分配预算而非玩法上限；超限由 C# 整帧校验失败，同步期间不扩容。
---@param actorCapacity number|nil
---@param capacities XRaceFrameLuaCapacityOptions|nil
function XRaceFrameLuaModeData:Ctor(actorCapacity, capacities)
    local XRaceFrameLuaReceiverModeData = require("XModule/XRace/Fight/XRaceFrameLuaReceiverModeData")
    self._Receiver = XRaceFrameLuaReceiverModeData.New(actorCapacity, capacities)
end

---endregion

---region 业务读取与重置

---仅供基础设施绑定 XRaceFrameDataCS2LuaBridge，业务不直接写接收端。
---@return XRaceFrameLuaReceiverModeData
function XRaceFrameLuaModeData:GetBridgeTarget()
    return self._Receiver
end

---使 Lua 已发布帧失效；桥不保存 C# 快照，下一次 DumpToLua(frame) 将直接发布传入帧。
function XRaceFrameLuaModeData:Reset()
    self._Receiver:Invalidate(0)
end

---@return boolean
function XRaceFrameLuaModeData:GetIsReady()
    return self._Receiver._IsReady
end

---与 C# SyncError 一致：0=无，1=无效帧，2=角色，3=技能，4=球，5=效果组，6=效果，7=时间精度。
---@return number
function XRaceFrameLuaModeData:GetSyncErrorCode()
    return self._Receiver._ErrorCode
end

---@return number 未就绪时为 -1
function XRaceFrameLuaModeData:GetFrameIndex()
    return self._Receiver._IsReady and self._Receiver._FrameIndex or -1
end

---@return number 原始比赛时间，未就绪时为 0；调用方须先判断 GetIsReady
function XRaceFrameLuaModeData:GetCurTime()
    return self._Receiver._IsReady and self._Receiver._CurTime or 0
end

---仅本帧首次触发的全局横幅（与协议 XRaceBannerType 同值：0无/1半程HalfDistance/2冲刺FinalSprint）。
---不是持续状态——仅触发帧该值非 0，后续帧回 0；消费方按边沿处理。
---@return number 未就绪时为 0
function XRaceFrameLuaModeData:GetBannerType()
    return self._Receiver._IsReady and self._Receiver._BannerType or 0
end

---@return number 有效角色数，不是预分配容量
function XRaceFrameLuaModeData:GetActorCount()
    return self._Receiver._IsReady and self._Receiver._ActorCount or 0
end

---@return number 预分配角色容量
function XRaceFrameLuaModeData:GetActorCapacity()
    return self._Receiver.ActorCapacity
end

---@param index number 1 基角色索引，沿用帧数据顺序而非排名顺序
---@return number|nil 原始角色 Id
function XRaceFrameLuaModeData:GetActorId(index)
    local actor = self:_GetActor(index)
    return actor and actor.Id
end

---@param index number
---@return number|nil 原始距离，不做单位转换
function XRaceFrameLuaModeData:GetActorDistance(index)
    local actor = self:_GetActor(index)
    return actor and actor.Distance
end

---@param index number
---@return number|nil
function XRaceFrameLuaModeData:GetActorState(index)
    local actor = self:_GetActor(index)
    return actor and actor.State
end

---@param index number
---@return number|nil
function XRaceFrameLuaModeData:GetActorSignalBallId(index)
    local actor = self:_GetActor(index)
    return actor and actor.SignalBallId
end

---@param index number
---@return number|nil
function XRaceFrameLuaModeData:GetActorAccelerateState(index)
    local actor = self:_GetActor(index)
    return actor and actor.AccelerateState
end

---@param index number
---@return number|nil
function XRaceFrameLuaModeData:GetActorDriftPower(index)
    local actor = self:_GetActor(index)
    return actor and actor.DriftPower
end

---@param index number
---@return number
function XRaceFrameLuaModeData:GetSkillIdCount(index)
    local actor = self:_GetActor(index)
    return actor and actor._SkillCount or 0
end

---@param index number
---@param valueIndex number 1 基列表索引
---@return number|nil
function XRaceFrameLuaModeData:GetSkillId(index, valueIndex)
    local actor = self:_GetActor(index)
    if actor and valueIndex >= 1 and valueIndex <= actor._SkillCount then
        return actor.SkillIdList[valueIndex]
    end
end

---@param index number
---@return number
function XRaceFrameLuaModeData:GetSignalBallCount(index)
    local actor = self:_GetActor(index)
    return actor and actor._SignalBallCount or 0
end

---@param index number
---@param valueIndex number 1 基列表索引
---@return number|nil
function XRaceFrameLuaModeData:GetSignalBall(index, valueIndex)
    local actor = self:_GetActor(index)
    if actor and valueIndex >= 1 and valueIndex <= actor._SignalBallCount then
        return actor.SignalBalls[valueIndex]
    end
end

---@param index number
---@return number
function XRaceFrameLuaModeData:GetMagicEffectGroupCount(index)
    local map = self:_GetEffectMap(index, false)
    return map and map._Count or 0
end

---@param index number
---@return number
function XRaceFrameLuaModeData:GetBuffEffectGroupCount(index)
    local map = self:_GetEffectMap(index, true)
    return map and map._Count or 0
end

---@param index number
---@param keyIndex number 1 基组索引，组顺序不保证跨帧稳定
---@return number|nil
function XRaceFrameLuaModeData:GetMagicId(index, keyIndex)
    local map = self:_GetEffectMap(index, false)
    if map and keyIndex >= 1 and keyIndex <= map._Count then
        return map._Keys[keyIndex]
    end
end

---@param index number
---@param keyIndex number 1 基组索引，组顺序不保证跨帧稳定
---@return number|nil
function XRaceFrameLuaModeData:GetBuffId(index, keyIndex)
    local map = self:_GetEffectMap(index, true)
    if map and keyIndex >= 1 and keyIndex <= map._Count then
        return map._Keys[keyIndex]
    end
end

---@param index number
---@param magicId number
---@return number
function XRaceFrameLuaModeData:GetMagicEffectCount(index, magicId)
    return self:_GetEffectCount(index, magicId, false)
end

---@param index number
---@param buffId number
---@return number
function XRaceFrameLuaModeData:GetBuffEffectCount(index, buffId)
    return self:_GetEffectCount(index, buffId, true)
end

---@param index number
---@param magicId number
---@param valueIndex number 1 基列表索引
---@return number|nil
function XRaceFrameLuaModeData:GetMagicEffectId(index, magicId, valueIndex)
    return self:_GetEffectId(index, magicId, valueIndex, false)
end

---@param index number
---@param buffId number
---@param valueIndex number 1 基列表索引
---@return number|nil
function XRaceFrameLuaModeData:GetBuffEffectId(index, buffId, valueIndex)
    return self:_GetEffectId(index, buffId, valueIndex, true)
end

---endregion

---region 调试日志

---手动输出已提交帧；构造字符串会分配内存，禁止用于正常逐帧更新或 GC 测量。
---@return string
function XRaceFrameLuaModeData:LogFrame()
    if not self:GetIsReady() then
        local message = "[RaceFrame][Lua] unavailable, error=" .. tostring(self:GetSyncErrorCode())
        XLog.Warning(message)
        return message
    end
    local actors = {}
    for i = 1, self:GetActorCount() do
        actors[i] = string.format(
            '{"Id":%d,"Distance":%d,"State":%d,"SignalBallId":%d,"AccelerateState":%d,"DriftPower":%d,"SkillIdList":%s,"SignalBalls":%s,"MagicEffectIds":%s,"BuffEffectIds":%s}',
            self:GetActorId(i), self:GetActorDistance(i), self:GetActorState(i),
            self:GetActorSignalBallId(i), self:GetActorAccelerateState(i), self:GetActorDriftPower(i),
            self:_GetDebugList(i, self:GetSkillIdCount(i), self.GetSkillId),
            self:_GetDebugList(i, self:GetSignalBallCount(i), self.GetSignalBall),
            self:_GetDebugEffects(i, false), self:_GetDebugEffects(i, true))
    end
    local json = string.format('{"FrameIndex":%d,"CurTime":%.0f,"Actors":[%s]}',
        self:GetFrameIndex(), self:GetCurTime(), table.concat(actors, ","))
    XLog.Warning("[RaceFrame][Lua] " .. json)
    return json
end

function XRaceFrameLuaModeData:_GetDebugList(index, count, getter)
    local values = {}
    for i = 1, count do values[i] = string.format("%d", getter(self, index, i)) end
    return "[" .. table.concat(values, ",") .. "]"
end

function XRaceFrameLuaModeData:_GetDebugEffects(index, isBuff)
    local count = isBuff and self:GetBuffEffectGroupCount(index) or self:GetMagicEffectGroupCount(index)
    local keys = {}
    for i = 1, count do
        keys[i] = isBuff and self:GetBuffId(index, i) or self:GetMagicId(index, i)
    end
    table.sort(keys)
    local groups = {}
    for i = 1, count do
        local key = keys[i]
        local valueCount = self:_GetEffectCount(index, key, isBuff)
        local values = {}
        for j = 1, valueCount do
            values[j] = string.format("%d", self:_GetEffectId(index, key, j, isBuff))
        end
        groups[i] = string.format('"%d":[%s]', key, table.concat(values, ","))
    end
    return "{" .. table.concat(groups, ",") .. "}"
end

---endregion

---region 私有查询

---@param index number
---@return XRaceFrameLuaActorModeData|nil
function XRaceFrameLuaModeData:_GetActor(index)
    local receiver = self._Receiver
    if receiver._IsReady and index >= 1 and index <= receiver._ActorCount then
        return receiver._Actors[index]
    end
end

---@param index number
---@param isBuff boolean
---@return XRaceFrameLuaEffectModeData|nil
function XRaceFrameLuaModeData:_GetEffectMap(index, isBuff)
    local actor = self:_GetActor(index)
    if actor then
        return isBuff and actor.BuffEffectIds or actor.MagicEffectIds
    end
end

---@param index number
---@param id number
---@param isBuff boolean
---@return number
function XRaceFrameLuaModeData:_GetEffectCount(index, id, isBuff)
    local map = self:_GetEffectMap(index, isBuff)
    if map then
        for i = 1, map._Count do
            if map._Keys[i] == id then
                return map._Counts[i]
            end
        end
    end
    return 0
end

---@param index number
---@param id number
---@param valueIndex number
---@param isBuff boolean
---@return number|nil
function XRaceFrameLuaModeData:_GetEffectId(index, id, valueIndex, isBuff)
    local map = self:_GetEffectMap(index, isBuff)
    if map then
        for i = 1, map._Count do
            if map._Keys[i] == id and valueIndex >= 1 and valueIndex <= map._Counts[i] then
                return map._Values[i][valueIndex]
            end
        end
    end
end

---endregion


return XRaceFrameLuaModeData
