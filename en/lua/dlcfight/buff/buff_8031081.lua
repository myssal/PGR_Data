--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031081 : XBuffBase
local XBuffScript8031081 = XDlcScriptManager.RegBuffScript(8031081, "XBuffScript8031081", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8038
-- 100108关卡PB1点位加偏移(49.12, 160, 74.35)换算后的固定世界坐标，不随持有者移动。
local SUMMON_POSITION_X = 1703.5
local SUMMON_POSITION_Y = 450
local SUMMON_POSITION_Z = 6826

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031081:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在 Buff 首次添加时召唤；控制权转移时不重复生成。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 挂到持有者名下并继承其阵营、朝向，出生位置仍使用固定世界坐标。
    self._proxy:GenerateNpcForParentOptimise(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION_X, SUMMON_POSITION_Y, SUMMON_POSITION_Z, rotation.x, rotation.y, rotation.z)
end

return XBuffScript8031081
