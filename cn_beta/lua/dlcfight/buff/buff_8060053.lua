--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060053 : XBuffBase
local XBuffScript8060053 = XDlcScriptManager.RegBuffScript(8060053, "XBuffScript8060053", Base)
-- 效果说明：自身攻击距离小于等于10米的目标时，按本体Buff当前等级直接执行806005400，修改本次伤害上下文。

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DISTANCE_LIMIT = 10

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function XBuffScript8060053:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs 本次伤害计算前的事件参数
---@return nil
function XBuffScript8060053:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    if eventArgs.Launcher ~= self._uuid or eventArgs.Target <= 0 or eventArgs.Target == self._uuid then
        return
    end

    -- 距离查询失败会返回0，先排除已销毁单位，避免误判为近距离。
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(eventArgs.Target) then
        return
    end

    local distance = self._proxy:GetNpcDistance(self._uuid, eventArgs.Target)
    if distance <= DISTANCE_LIMIT then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 806005400, self._proxy:GetBuffLevel(), eventArgs.ContextId, 1)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs userdata
---@return nil
function XBuffScript8060053:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript8060053
