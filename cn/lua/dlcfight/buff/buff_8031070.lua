--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031070 : XBuffBase
---@field _elapsedTime number
---@field _followupApplied boolean
local XBuffScript8031070 = XDlcScriptManager.RegBuffScript(8031070, "XBuffScript8031070", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local min = math.min

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SINK_DURATION = 3
local RISE_DURATION = 1
local SINK_DEPTH = -5
local TOTAL_DURATION = SINK_DURATION + RISE_DURATION
local FOLLOWUP_BUFF_ID = 8031075
local HIDE_BUFF_ID = 7009002

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript8031070:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._elapsedTime = 0
    self._followupApplied = false
    self._proxy:SetNpcRLPositionOffsetOptimise(self._uuid, 0, 0, 0)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031070:Update(dt)
    Base.Update(self, dt)

    if not dt or dt <= 0 or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local elapsedTime = min((self._elapsedTime or 0) + dt, TOTAL_DURATION)
    self._elapsedTime = elapsedTime

    -- 3 秒下沉 5 米，底部不停顿，再用 1 秒恢复初始高度。
    local offsetY = 0
    if elapsedTime < SINK_DURATION then
        offsetY = SINK_DEPTH * elapsedTime / SINK_DURATION
    else
        offsetY = SINK_DEPTH * (TOTAL_DURATION - elapsedTime) / RISE_DURATION
    end
    self._proxy:SetNpcRLPositionOffsetOptimise(self._uuid, 0, offsetY, 0)

    -- 首次到达 -5 米时添加后续 Buff；回升阶段不重复添加。
    if elapsedTime >= SINK_DURATION and not self._followupApplied then
        local casterUUID = self._casterUUID
        if not self._proxy:CheckNpc(casterUUID) then
            casterUUID = self._uuid
        end
        -- 后续血球保留投技施加者，供退出流程读取该 Boss 的真实动作时间。
        self._proxy:ApplyMagic(casterUUID, self._uuid, FOLLOWUP_BUFF_ID, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, HIDE_BUFF_ID, 1, 0, 0)
        self._followupApplied = true
    end
end

---自然到期或提前移除时恢复表现层偏移；后续 Buff 只在下沉满 3 秒时添加。
function XBuffScript8031070:Terminate()
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcRLPositionOffsetOptimise(self._uuid, 0, 0, 0)
    end

    Base.Terminate(self)
end

return XBuffScript8031070
