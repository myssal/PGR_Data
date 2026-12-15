---@class XRaceFrameLuaActorModeData
---@field New fun(skillCapacity: number, signalBallCapacity: number, effectGroupCapacity: number, effectCapacity: number): XRaceFrameLuaActorModeData
---@field Id number
---@field Distance number
---@field State number
---@field SignalBallId number
---@field AccelerateState number
---@field DriftPower number
---@field SkillIdList number[]
---@field SignalBalls number[]
---@field MagicEffectIds XRaceFrameLuaEffectModeData
---@field BuffEffectIds XRaceFrameLuaEffectModeData
---@field _SkillCount number
---@field _SignalBallCount number
local XRaceFrameLuaActorModeData = XClass(nil, "XRaceFrameLuaActorModeData")

---region 生命周期

---@param skillCapacity number
---@param signalBallCapacity number
---@param effectGroupCapacity number
---@param effectCapacity number
function XRaceFrameLuaActorModeData:Ctor(skillCapacity, signalBallCapacity, effectGroupCapacity, effectCapacity)
    local XRaceFrameLuaEffectModeData = require("XModule/XRace/Fight/XRaceFrameLuaEffectModeData")
    self.Id = 0
    self.Distance = 0
    self.State = 0
    self.SignalBallId = 0
    self.AccelerateState = 0
    self.DriftPower = 0
    self.SkillIdList = self:_NewList(skillCapacity)
    self.SignalBalls = self:_NewList(signalBallCapacity)
    self.MagicEffectIds = XRaceFrameLuaEffectModeData.New(effectGroupCapacity, effectCapacity)
    self.BuffEffectIds = XRaceFrameLuaEffectModeData.New(effectGroupCapacity, effectCapacity)
    self._SkillCount = 0
    self._SignalBallCount = 0
end

---endregion

---region 私有初始化

---@param capacity number
---@return number[]
function XRaceFrameLuaActorModeData:_NewList(capacity)
    local list = {}
    for i = 1, capacity do
        list[i] = 0
    end
    return list
end

---endregion

return XRaceFrameLuaActorModeData
