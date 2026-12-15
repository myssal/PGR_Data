--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8025292 : XBuffBase
---@field _recoveryElapsedTime number 距离上次恢复经过的时间
local BuffScript = XDlcScriptManager.RegBuffScript(8025292, "XBuffScript8025292", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local RECOVERY_MAGIC_ID = 802529300
local RECOVERY_INTERVAL = 1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因取得控制权而初始化
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    self._recoveryElapsedTime = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧经过的时间
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    local proxy = self._proxy
    local npcId = self._uuid
    -- 唯一恢复实例独立计时，重复提供效果不会重置或叠加恢复。
    self._recoveryElapsedTime = self._recoveryElapsedTime + dt
    while self._recoveryElapsedTime >= RECOVERY_INTERVAL do
        self._recoveryElapsedTime = self._recoveryElapsedTime - RECOVERY_INTERVAL
        proxy:ApplyMagic(npcId, npcId, RECOVERY_MAGIC_ID, 1)
    end
end

return BuffScript
