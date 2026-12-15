--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032023 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032023, "XBuffScript8032023", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8032023
local SUPER_ARMOR_MAGIC_ID = 8038006

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function BuffScript:Terminate()
    Base.Terminate(self)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 正常移除已清除类型索引；销毁清理时索引仍在，不在清理遍历中重新添加Buff。
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) or proxy:CheckBuffByKind(npcUUID, BUFF_KIND) then
        return
    end
    proxy:ApplyMagic(npcUUID, npcUUID, SUPER_ARMOR_MAGIC_ID, 1)
end

return BuffScript
