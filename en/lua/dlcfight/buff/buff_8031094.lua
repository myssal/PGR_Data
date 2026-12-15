--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031094 : XBuffBase
local XBuffScript8031094 = XDlcScriptManager.RegBuffScript(8031094, "XBuffScript8031094", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local NEXT_BUFF_MAGIC_ID = 8031095

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---8031094 自然到期或提前移除后，为仍存活的持有者添加 8031095。
function XBuffScript8031094:Terminate()
    Base.Terminate(self)

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not npcUUID or npcUUID == 0 or not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end

    proxy:ApplyMagic(npcUUID, npcUUID, NEXT_BUFF_MAGIC_ID, 1, 0, 0)
end

return XBuffScript8031094
