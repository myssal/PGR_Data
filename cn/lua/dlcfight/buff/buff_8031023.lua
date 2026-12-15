--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031023 : XBuffBase
local XBuffScript8031023 = XDlcScriptManager.RegBuffScript(8031023, "XBuffScript8031023", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8036
-- 100108 的 PB1 (1699.63, 425.729, 6756.24951) 加原偏移 (49.12, 6.27, 74.35) 换算为固定世界坐标。
local SUMMON_POSITION_X = 1748.75
local SUMMON_POSITION_Y = 431.999
local SUMMON_POSITION_Z = 6830.59951

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031023:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 初次添加时召唤，控制权转移不会重复生成。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotationX, rotationY, rotationZ = self._proxy:GetNpcRotationOptimise(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 8036 挂到 Buff 持有者名下，继承阵营和朝向；固定出生位置不随持有者移动或旋转。
    self._proxy:GenerateNpcForParentOptimise(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION_X, SUMMON_POSITION_Y, SUMMON_POSITION_Z, rotationX, rotationY, rotationZ)
end

return XBuffScript8031023
