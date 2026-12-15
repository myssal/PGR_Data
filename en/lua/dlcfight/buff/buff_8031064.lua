--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031064 : XBuffBase
local XBuffScript8031064 = XDlcScriptManager.RegBuffScript(8031064, "XBuffScript8031064", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COUNTER_BUFF_KIND = 8031064
local SLOW_MAGIC_ID = 8031060
local INVINCIBLE_BUFF_KIND = 7008001

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function XBuffScript8031064:Terminate()
    Base.Terminate(self)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 销毁清理时原 Buff 的类型索引仍在，不能在遍历清理期间重新添加 Buff。
    -- 正常移除先清除类型与互斥索引，再进入脚本结束回调。
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) or proxy:CheckBuffByKind(npcUUID, COUNTER_BUFF_KIND) then
        return
    end

    -- 先移除无敌 Buff，再恢复缓速。
    proxy:RemoveBuff(npcUUID, INVINCIBLE_BUFF_KIND)
    proxy:ApplyMagic(npcUUID, npcUUID, SLOW_MAGIC_ID, 1, 0, 1)
end

return XBuffScript8031064
