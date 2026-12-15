--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031028 : XBuffBase
local XBuffScript8031028 = XDlcScriptManager.RegBuffScript(8031028, "XBuffScript8031028", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8038
-- 按用户截图设置固定世界坐标，不叠加持有者位置或朝向偏移。
local SUMMON_POSITION_X = 1702.946
local SUMMON_POSITION_Y = 432.729
local SUMMON_POSITION_Z = 6830.6

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031028:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 初次添加时召唤，控制权转移不会重复生成。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotationX, rotationY, rotationZ = self._proxy:GetNpcRotationOptimise(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 8038 挂到 Buff 持有者名下，继承阵营和朝向；固定出生位置不随持有者移动或旋转。
    self._proxy:GenerateNpcForParentOptimise(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION_X, SUMMON_POSITION_Y, SUMMON_POSITION_Z, rotationX, rotationY, rotationZ)
end

return XBuffScript8031028
