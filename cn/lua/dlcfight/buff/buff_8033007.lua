--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033007 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8033007, "XBuffScript8033007", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 属性使用万分比：99999% = 9999900；原加成项为零时，削韧倍率为 1000.99 倍。
local BREAK_BONUS_PERMYRIAD = 9999900

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否接管已同步的 Buff
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 接管时属性加成已随角色同步，不再次叠加；仅首次创建时增加本 Buff 的贡献。
    if not isGainControl then
        self._proxy:AddNpcAttribAdditive(self._uuid, CS.StatusSyncFight.ENpcAttrib.BreakGaugeReductionCOE, BREAK_BONUS_PERMYRIAD, 0)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function BuffScript:Terminate()
    -- 框架仅在当前主控端执行终止回调，撤回本 Buff 的贡献，不覆盖其他削韧加成。
    self._proxy:AddNpcAttribAdditive(self._uuid, CS.StatusSyncFight.ENpcAttrib.BreakGaugeReductionCOE, -BREAK_BONUS_PERMYRIAD, 0)
    Base.Terminate(self)
end

return BuffScript
