--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100690 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(7100690, "XBuffScript7100690", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TARGET_MAGIC_ID = 7100692
local TARGET_MAGIC_LEVEL = 1

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
---@return nil
function BuffScript:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    BuffBase.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    local ownerUUID = self._uuid
    if npcUUID ~= ownerUUID or buffUUID ~= self._buffUUID then
        return
    end

    -- 当前实例添加成功后才触发，避免在Buff初始化期间嵌套添加。
    local proxy = self._proxy
    local npcList = proxy:GetNpcList()
    for index = 1, #npcList do
        local targetUUID = npcList[index]
        if targetUUID ~= ownerUUID then
            if proxy:CheckNpc(targetUUID) then
                -- 7100692是顿帧Magic；以持有者为来源，由Magic流程处理跨端控制权。
                proxy:ApplyMagic(ownerUUID, targetUUID, TARGET_MAGIC_ID, TARGET_MAGIC_LEVEL)
            end
        end
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

return BuffScript
