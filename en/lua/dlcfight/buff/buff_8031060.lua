--v6
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031060 : XBuffBase
---@field _removeForDeath boolean 已倒地或等待复活，需要清理本次时缓
local XBuffScript8031060 = XDlcScriptManager.RegBuffScript(8031060, "XBuffScript8031060", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SLOW_BUFF_KIND = 8031060

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XBuffScript8031060:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._removeForDeath = self._removeForDeath == true or self._proxy:IsNpcDead(self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XBuffScript8031060:Update(dt)
    Base.Update(self, dt)
    -- 兜底清理在倒地后才创建或接管的 Buff；正常死亡清理由事件执行，不依赖时缓下的更新。
    if self._removeForDeath or self._proxy:IsNpcDead(self._uuid) then
        self._removeForDeath = true
        self._proxy:RemoveBuff(self._uuid, SLOW_BUFF_KIND)
    end
end

---@param eventType number
---@param eventArgs table
---@return nil
function XBuffScript8031060:HandleEvent(eventType, eventArgs)
    if (eventType == EWorldEvent.NpcGoingDie or eventType == EWorldEvent.NpcWaitRevive or eventType == EWorldEvent.NpcDie) and eventArgs.NpcId == self._uuid then
        -- 倒地事件早于死亡状态切换，先锁存，避免结束回调在复活后恢复时缓。
        self._removeForDeath = true
        -- 框架会在本 Buff 的事件占用结束后执行移除，不在此处清理其他 Buff。
        self._proxy:RemoveBuff(self._uuid, SLOW_BUFF_KIND)
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

-- 缓速由配置中的 Magic 实现；反击输入由 8031063 窗口独立处理。
return XBuffScript8031060
