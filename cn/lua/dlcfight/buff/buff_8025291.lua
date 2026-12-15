--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8025291 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8025291, "XBuffScript8025291", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local RECOVERY_BUFF_KIND = 8025292
local RECOVERY_BUFF_MAGIC_ID = 8025292

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧经过的时间
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    local proxy = self._proxy
    if proxy:IsNpcDead(self._uuid) then
        return
    end

    local playerId = proxy:GetLocalPlayerNpcId()
    if playerId == 0 or proxy:IsNpcDead(playerId) or proxy:CheckBuffByKind(playerId, RECOVERY_BUFF_KIND) then
        return
    end

    -- 延后到更新阶段施加，避免在初始化时嵌套添加 Buff。
    proxy:ApplyMagic(self._uuid, playerId, RECOVERY_BUFF_MAGIC_ID, 1)
end

return BuffScript
