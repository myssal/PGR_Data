--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031030 : XBuffBase
local XBuffScript8031030 = XDlcScriptManager.RegBuffScript(8031030, "XBuffScript8031030", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB1 (1.2, 7, 70.12) 偏移对应的世界坐标。
local TARGET_X = 1700.83
local TARGET_Y = 432.729
local TARGET_Z = 6826.3696

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031030:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送；控制权转移时不再次移动 NPC。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 只设置持有者的坐标，保留其朝向和当前动作状态。
    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, false)
end

return XBuffScript8031030
