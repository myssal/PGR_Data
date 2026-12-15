--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031119 : XBuffBase
local XBuffScript8031119 = XDlcScriptManager.RegBuffScript(8031119, "XBuffScript8031119", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PLAYER_BUFF_MAGIC_ID = 8031119

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---玩家身上的副本不监听转发事件；初始化只注册事件，不执行添加 Buff 的 Magic。
---@param isGainControl boolean
function XBuffScript8031119:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._uuid == self._proxy:GetLocalPlayerNpcId() then
        return
    end

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---原 Buff 添加完成后，将同一 Buff 添加给当前玩家，保留原 Buff 等级。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript8031119:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or buffId ~= self._buffId or buffUUID ~= self._buffUUID then
        return
    end

    local proxy = self._proxy
    local playerUUID = proxy:GetLocalPlayerNpcId()
    if playerUUID == npcUUID then
        return
    end
    if playerUUID == 0 or not proxy:CheckNpc(playerUUID) then
        XLog.Error("[Buff8031119] 未找到有效的当前玩家，无法转发 Buff；来源NpcUUID=" .. npcUUID)
        return
    end

    proxy:ApplyMagic(npcUUID, playerUUID, PLAYER_BUFF_MAGIC_ID, proxy:GetBuffLevel())
end

return XBuffScript8031119
