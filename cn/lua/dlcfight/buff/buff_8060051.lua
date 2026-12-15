--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060051 : XBuffBase
local XBuffScript8060051 = XDlcScriptManager.RegBuffScript(8060051, "XBuffScript8060051", Base)
-- 效果说明：自身攻击距离大于等于20米的目标时，按本体Buff当前等级直接执行806005200，修改本次伤害上下文。

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DISTANCE_LIMIT = 20

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function XBuffScript8060051:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs 本次伤害计算前的事件参数
---@return nil
function XBuffScript8060051:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    if eventArgs.Launcher ~= self._uuid or eventArgs.Target <= 0 or eventArgs.Target == self._uuid then
        return
    end

    local distance = self._proxy:GetNpcDistance(self._uuid, eventArgs.Target)
    if distance >= DISTANCE_LIMIT then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 806005200, self._proxy:GetBuffLevel(), eventArgs.ContextId, 1)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs userdata
---@return nil
function XBuffScript8060051:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript8060051
