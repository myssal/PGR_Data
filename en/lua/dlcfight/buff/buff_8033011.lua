--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033011 : XBuffBase
---@field _pendingRemove boolean 首次有效命中后等待当前伤害调用栈结束
---@field _removeRequested boolean 是否已请求移除，避免多段伤害重复触发
local BuffScript = XDlcScriptManager.RegBuffScript(8033011, "XBuffScript8033011", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 与8033007保持一致：属性使用万分比，99999%对应9999900。
local BREAK_BONUS_PERMYRIAD = 9999900
local BUFF_KIND = 8033011

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._pendingRemove = false
    self._removeRequested = false
end

---@param isGainControl boolean 是否接管已同步的Buff
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 接管时加成已随角色同步，不重复叠加；仅首次创建增加本Buff的贡献。
    if not isGainControl then
        self._proxy:AddNpcAttribAdditive(self._uuid, CS.StatusSyncFight.ENpcAttrib.BreakGaugeReductionCOE, BREAK_BONUS_PERMYRIAD, 0)
    end
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次Buff逻辑更新经过的时间，单位为秒
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._pendingRemove or self._removeRequested then
        return
    end

    -- 不在伤害事件栈内移除，确保触发此次命中的削韧结算仍使用强化倍率。
    self._pendingRemove = false
    self._removeRequested = true
    self._proxy:RemoveBuff(self._uuid, BUFF_KIND)
end

---@param eventType number 世界事件类型
---@param eventArgs table 沿用框架的世界事件参数契约
---@return nil
function BuffScript:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType ~= EWorldEvent.NpcDamage or self._pendingRemove or self._removeRequested then
        return
    end
    if eventArgs.LauncherId ~= self._uuid or eventArgs.TargetId <= 0 then
        return
    end
    if self._proxy:CompareNpcCamp(self._uuid, eventArgs.TargetId) then
        return
    end
    -- 纯表现通知不消耗；训练锁血或减伤后的零掉血命中仍可通过基础伤害确认。
    if eventArgs.PhysicalDamage <= 0 and eventArgs.ElementDamage <= 0 and eventArgs.RealDamage <= 0 and eventArgs.ReceiveDamageBase <= 0 then
        return
    end

    -- 只保存布尔状态，不持有框架复用的事件参数。
    self._pendingRemove = true
end

---@return nil
function BuffScript:Terminate()
    -- 只撤回本Buff的贡献，保留8033007及其他来源的削韧加成；世界事件由代理清理。
    self._pendingRemove = false
    self._removeRequested = true
    self._proxy:AddNpcAttribAdditive(self._uuid, CS.StatusSyncFight.ENpcAttrib.BreakGaugeReductionCOE, -BREAK_BONUS_PERMYRIAD, 0)
    Base.Terminate(self)
end

return BuffScript
