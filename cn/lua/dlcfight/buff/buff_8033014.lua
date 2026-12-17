--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033014 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8033014, "XBuffScript8033014", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UT_ENERGY_ATTRIB = ENpcAttrib.CustomEnergyGroup1
local CLEAR_UT_PERCENT = -10000

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否接管已存在的Buff
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 仅首次触发清空UT，接管控制权时不重复清空，不修改PT及能量上限。
    if not isGainControl then
        self._proxy:ChangeAttribValue(self._uuid, UT_ENERGY_ATTRIB, 0, CLEAR_UT_PERCENT)
    end
end

return BuffScript
