--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052250 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(1052250, "XBuffScript1052250", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MAX_LAYERS = 2

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 表中留一个位置让满层重施进入初始化。新层尚未加入，此时只移除本盾最早的一层。
    if not isGainControl and self._proxy:GetBuffStacks(self._uuid, self._buffId) >= MAX_LAYERS then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._buffId, 1)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function BuffScript:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    BuffBase.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or buffId ~= self._buffId or buffUUID <= self._buffUUID then
        return
    end
    local npc = self._proxy.Level:GetActor(npcUUID)
    local component = npc.BuffComponent
    local found, buff = component:GetBuffTable():TryGetValue(self._buffUUID)
    if npc.IsLocalControl and found and buff.Caster then
        -- 新层已经生效。存留的旧层用自己的施加者和原始护盾效果补满；计时由表内刷新处理。
        self._proxy:RemoveProtector()
        component:ActivateBuff(buff)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

return BuffScript
