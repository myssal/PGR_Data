--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031044 : XBuffBase
local XBuffScript8031044 = XDlcScriptManager.RegBuffScript(8031044, "XBuffScript8031044", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local FIRST_AIR_WALL_ID = 90000007
local LAST_AIR_WALL_ID = 90000014

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031044:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- Buff 生效及控制权切换时，让持有者忽略指定空气墙。
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end

    for obstacleId = FIRST_AIR_WALL_ID, LAST_AIR_WALL_ID do
        proxy:SetNpcIgnoreObstacle(npcUUID, obstacleId, true)
    end
end

function XBuffScript8031044:Terminate()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:CheckNpc(npcUUID) then
        -- Buff 结束时恢复持有者与这些空气墙的碰撞。
        for obstacleId = FIRST_AIR_WALL_ID, LAST_AIR_WALL_ID do
            proxy:SetNpcIgnoreObstacle(npcUUID, obstacleId, false)
        end
    end

    Base.Terminate(self)
end

return XBuffScript8031044
