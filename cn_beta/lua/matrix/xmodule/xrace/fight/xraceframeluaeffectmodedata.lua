---@class XRaceFrameLuaEffectModeData 固定容量效果组，仅前 _Count 组有效
---@field New fun(groupCapacity: number, valueCapacity: number): XRaceFrameLuaEffectModeData
---@field _Count number
---@field _Keys number[]
---@field _Counts number[] 每组有效元素数
---@field _Values number[][] 每组仅前 _Counts[i] 个元素有效，尾部保留复用
local XRaceFrameLuaEffectModeData = XClass(nil, "XRaceFrameLuaEffectModeData")

---region 生命周期

---@param groupCapacity number
---@param valueCapacity number
function XRaceFrameLuaEffectModeData:Ctor(groupCapacity, valueCapacity)
    self._Count = 0
    self._Keys = {}
    self._Counts = {}
    self._Values = {}
    for i = 1, groupCapacity do
        self._Keys[i] = 0
        self._Counts[i] = 0
        local values = {}
        for j = 1, valueCapacity do
            values[j] = 0
        end
        self._Values[i] = values
    end
end

---endregion

return XRaceFrameLuaEffectModeData
