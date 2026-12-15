--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033009 : XBuffBase
---@field _utRecoveryElapsedTime number 尚未结算的回能时间，单位为秒
local XBuffScript8033009 = XDlcScriptManager.RegBuffScript(8033009, "XBuffScript8033009", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
-- ChangeAttribValue的属性参数为int，使用Lua数值枚举48，不传C#枚举对象。
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UT_RECOVERY_INTERVAL_SECONDS = 1
-- UT 使用项目万倍数值，1点对应10000；恢复固定点数，不按能量上限百分比计算。
local UT_RECOVERY_VALUE = 10000

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XBuffScript8033009:Ctor(proxy)
    self._utRecoveryElapsedTime = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number Buff本次逻辑更新经过的时间，单位为秒
---@return nil
function XBuffScript8033009:Update(dt)
    Base.Update(self, dt)
    -- XBuff.UpdateScript只在Buff的控制端执行；无需重复查询角色控制权，也不注册额外定时器。
    self._utRecoveryElapsedTime = self._utRecoveryElapsedTime + dt
    local recoveryCount = self._utRecoveryElapsedTime // UT_RECOVERY_INTERVAL_SECONDS
    if recoveryCount <= 0 then
        return
    end

    -- 保留不足1秒的余量；低帧率时补齐完整秒数，先结算时间以避免能量通知重入重复回能。
    self._utRecoveryElapsedTime = self._utRecoveryElapsedTime - recoveryCount * UT_RECOVERY_INTERVAL_SECONDS
    -- 原生能量入口负责上限裁剪、同步与UI通知；Buff移除后引擎停止Update，自然结束回能。
    self._proxy:ChangeAttribValue(self._uuid, CustomEnergyGroup1, recoveryCount * UT_RECOVERY_VALUE, 0)
end

return XBuffScript8033009
