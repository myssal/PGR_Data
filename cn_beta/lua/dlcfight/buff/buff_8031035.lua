--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031035 : XBuffBase
local XBuffScript8031035 = XDlcScriptManager.RegBuffScript(8031035, "XBuffScript8031035", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8035
-- 100108 关卡场景中的世界坐标，与 PB1 点位使用同一坐标系。
local SUMMON_POSITION_X = 1701.867
local SUMMON_POSITION_Y = 422
local SUMMON_POSITION_Z = 6925
local SUMMON_ROTATION_Y = -178.25

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031035:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- Buff 首次添加时召唤一次；控制权转移不重复生成 NPC。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 在指定世界坐标生成子 NPC，绕 Y 轴旋转 -178.25 度，保留父子控制权和回收规则。
    self._proxy:GenerateNpcForParentOptimise(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION_X, SUMMON_POSITION_Y, SUMMON_POSITION_Z, 0, SUMMON_ROTATION_Y, 0)
end

return XBuffScript8031035
