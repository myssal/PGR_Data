local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8039000 : XBuffBase
local XBuffScript8039000 = XDlcScriptManager.RegBuffScript(8039000, "XBuffScript8039000", Base)

function XBuffScript8039000:InitEventCallBackRegister()
    -- 自动软锁和技能硬锁都会通知锁定变化，监听它以拦截重新锁定。
    if XMain.IsClient then
        self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)
    end
end

function XBuffScript8039000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if not XMain.IsClient or not self._proxy:CheckNpc(self._uuid)
            or not self._proxy:IsPlayerNpc(self._uuid) then
        return
    end

    -- 只对本机持有者起作用；代理接口会忽略其他玩家的角色。
    self._proxy:SetPlayerButtonOpEnabled(ENpcOperationKey.Focus, self._uuid, false)
    self._proxy:CancelHardLockTarget(self._uuid)
    self._proxy:CancelSoftLockTarget(self._uuid)
end

function XBuffScript8039000:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)

    if eventType ~= EWorldEvent.LockTargetChanged or not XMain.IsClient
            or self._clearingLock or eventArgs.CurTargetUID == 0
            or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    -- 关闭锁定键挡不住技能自动选目标；新软锁/硬锁出现时立即取消。
    -- 强锁只提供全玩家取消接口，不能在这里解除，否则会影响其他玩家。
    local lockType = self._proxy:GetCurLockTargetType()
    if lockType == 1 or lockType == 2 then
        self._clearingLock = true
        if lockType == 1 then
            self._proxy:CancelSoftLockTarget(self._uuid)
        else
            self._proxy:CancelHardLockTarget(self._uuid)
        end
        self._clearingLock = false
    end
end

function XBuffScript8039000:Terminate()
    if XMain.IsClient then
        self._proxy:UnregisterEvent(EWorldEvent.LockTargetChanged)
        if self._proxy:CheckNpc(self._uuid) and self._proxy:IsPlayerNpc(self._uuid) then
            -- 输入开关以角色 UUID 为粒度，Buff 结束时只恢复持有者。
            self._proxy:SetPlayerButtonOpEnabled(ENpcOperationKey.Focus, self._uuid, true)
        end
    end
    Base.Terminate(self)
end

return XBuffScript8039000
