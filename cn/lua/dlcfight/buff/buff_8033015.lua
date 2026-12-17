--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033015 : XBuffBase
---@field _ptRecoveryElapsedTime number 尚未结算的回能时间，单位为秒
local XBuffScript8033015 = XDlcScriptManager.RegBuffScript(8033015, "XBuffScript8033015", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_RECOVERY_INTERVAL_SECONDS = 1
-- 1.25%等于PT上限的1/80，使用小队实际PT上限，不按当前能量或固定点数计算。
local PT_RECOVERY_DIVISOR = 80
local PT_ENERGY_ADD_TYPE = CS.StatusSyncFight.EHaru2PTEnergyModifyType.Add
local PT_PRE_ACTIVATE_STATE = CS.StatusSyncFight.EHaru2PTState.PreActivate

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XBuffScript8033015:Ctor(proxy)
    self._ptRecoveryElapsedTime = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number Buff本次逻辑更新经过的时间，单位为秒
---@return nil
function XBuffScript8033015:Update(dt)
    Base.Update(self, dt)
    -- XBuff.UpdateScript仅在Buff控制端执行，Buff移除后停止更新，不注册额外定时器。
    self._ptRecoveryElapsedTime = self._ptRecoveryElapsedTime + dt
    local recoveryCount = self._ptRecoveryElapsedTime // PT_RECOVERY_INTERVAL_SECONDS
    if recoveryCount <= 0 then
        return
    end

    -- 保留不足1秒的余量；低帧率补齐完整秒数，先结算时钟以避免回能通知重入重复结算。
    self._ptRecoveryElapsedTime = self._ptRecoveryElapsedTime - recoveryCount * PT_RECOVERY_INTERVAL_SECONDS
    local npc = self._proxy.Level:GetActor(self._uuid)
    local controller = npc.OriginController or npc.Controller
    local player = controller and controller.Player
    local powerTime = player and player.PowerTimeComponent
    if not powerTime then
        XLog.Error("[Buff8033015] 持有者所属玩家缺少PT组件；NpcUUID=" .. self._uuid)
        return
    end

    -- 沿用原生PT回能Magic规则，禁止在系统关闭、PT进行中及指挥官预启动阶段回能。
    if not powerTime.IsSystemEnabled or powerTime:IsPtActive() or powerTime.IsCommander and powerTime.CurrentState == PT_PRE_ACTIVATE_STATE then
        return
    end

    -- 读取持有者所属小队，避免回到本端当前玩家；原生入口负责上限裁剪、UI通知和满能量状态切换。
    local recoverEnergy = powerTime:GetPTMaxEnergy() * recoveryCount // PT_RECOVERY_DIVISOR
    if recoverEnergy > 0 then
        powerTime:ModifyPtEnergy(recoverEnergy, PT_ENERGY_ADD_TYPE)
    end
end

return XBuffScript8033015
