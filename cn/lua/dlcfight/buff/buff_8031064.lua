--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031064 : XBuffBase
---@field _removeForDeath boolean 已倒地或等待复活，结束时禁止恢复时缓
---@field _slowEndRequested boolean 已收到合击解除时缓通知，禁止继续输入或恢复减速
local XBuffScript8031064 = XDlcScriptManager.RegBuffScript(8031064, "XBuffScript8031064", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COUNTER_BUFF_KIND = 8031064
local SLOW_END_BUFF_ID = 8031062
local SLOW_END_CASTER_NPC_ID = 8036
local SLOW_MAGIC_ID = 8031060
local INVINCIBLE_BUFF_KIND = 7008001

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XBuffScript8031064:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._removeForDeath = self._removeForDeath == true or self._proxy:IsNpcDead(self._uuid)
    self._slowEndRequested = self._slowEndRequested == true
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XBuffScript8031064:Update(dt)
    Base.Update(self, dt)
    if self._slowEndRequested then
        self._proxy:RemoveBuff(self._uuid, COUNTER_BUFF_KIND)
        return
    end
    -- 兜底清理在倒地后才创建或接管的 Buff；正常死亡清理由事件执行，不依赖时缓下的更新。
    if self._removeForDeath or self._proxy:IsNpcDead(self._uuid) then
        self._removeForDeath = true
        self._proxy:RemoveBuff(self._uuid, COUNTER_BUFF_KIND)
    end
end

---@param eventType number
---@param eventArgs table
---@return nil
function XBuffScript8031064:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcAddBuff and eventArgs.BuffTableId == SLOW_END_BUFF_ID then
        local casterTemplate = self._proxy:GetNpcTemplate(eventArgs.CasterUUID)
        if casterTemplate and casterTemplate.Id == SLOW_END_CASTER_NPC_ID then
            -- 8036007给范围内的玩家施加减速，结束帧事件却只作用于技能目标；所有持有者都监听这次结束通知。
            -- 这里只锁存，下一次正常Update再移除自身，避免事件派发中销毁正在读取的时缓脚本。
            self._slowEndRequested = true
        end
    end
    if (eventType == EWorldEvent.NpcGoingDie or eventType == EWorldEvent.NpcWaitRevive or eventType == EWorldEvent.NpcDie) and eventArgs.NpcId == self._uuid then
        -- 倒地事件早于死亡状态切换，先锁存，避免结束回调在复活后恢复时缓。
        self._removeForDeath = true
        -- 框架会在本 Buff 的事件占用结束后执行移除，不在此处清理其他 Buff。
        self._proxy:RemoveBuff(self._uuid, COUNTER_BUFF_KIND)
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XBuffScript8031064:Terminate()
    Base.Terminate(self)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 销毁清理时原 Buff 的类型索引仍在，不能在遍历清理期间重新添加 Buff。
    -- 正常移除先清除类型与互斥索引，再进入脚本结束回调。
    if self._removeForDeath or not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) or proxy:CheckBuffByKind(npcUUID, COUNTER_BUFF_KIND) then
        return
    end

    -- 起手保护照常移除；合击结束后，不再把已清理的减速补回到PT切出的角色上。
    proxy:RemoveBuff(npcUUID, INVINCIBLE_BUFF_KIND)
    if not self._slowEndRequested then
        proxy:ApplyMagic(npcUUID, npcUUID, SLOW_MAGIC_ID, 1, 0, 1)
    end
end

return XBuffScript8031064
