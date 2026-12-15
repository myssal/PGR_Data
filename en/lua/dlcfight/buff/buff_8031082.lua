--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031082 : XBuffBase
local XBuffScript8031082 = XDlcScriptManager.RegBuffScript(8031082, "XBuffScript8031082", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DEFENSE_BUFF_MAGIC_ID = 8031011
local SUPER_ARMOR_BUFF_MAGIC_ID = 8038002

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---受击窗口结束时添加格挡窗口及永久霸体；8031 角色脚本只在 0.5 秒后移除格挡窗口。
function XBuffScript8031082:Terminate()
    Base.Terminate(self)

    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 死亡清理或持有者离场时不再补加格挡窗口。
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end

    proxy:ApplyMagic(npcUUID, npcUUID, DEFENSE_BUFF_MAGIC_ID, 1, 0, 0)
    proxy:ApplyMagic(npcUUID, npcUUID, SUPER_ARMOR_BUFF_MAGIC_ID, 1, 0, 0)
end

return XBuffScript8031082
