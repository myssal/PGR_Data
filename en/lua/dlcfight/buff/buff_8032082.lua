--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032082 : XBuffBase
---@field _blocking boolean 是否仍拦截玩家PT能量增长
---@field _pendingClear boolean 是否等待玩家组件就绪或PT系统开放后清零
---@field _playerUUID number|false 本次绑定的玩家UUID；换人不改变小队玩家UUID
---@field _powerTime XPlayerPowerTimeComponent|false 玩家共享PT组件；移除或失去控制权后释放引用
local BuffScript = XDlcScriptManager.RegBuffScript(8032082, "XBuffScript8032082", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_ENERGY_SET_TYPE = CS.StatusSyncFight.EHaru2PTEnergyModifyType.Set

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    self._blocking = true
    self._pendingClear = true
    self._playerUUID = false
    self._powerTime = false
    -- 只直接修改PT能量，不执行添加Buff的Magic；组件未就绪时由更新补齐。
    self:TryBindPlayer()
    self:ClearPtEnergy()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param playerUUID number
---@param currentEnergy number
---@param maxEnergy number
---@param delta number
---@return nil
function BuffScript:OnPowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    if not self._blocking or delta <= 0 or currentEnergy <= 0 then
        return
    end
    if not self._powerTime then
        self:TryBindPlayer()
    end
    if playerUUID ~= self._playerUUID then
        return
    end
    -- 清零产生的事件是负增量，会在上方直接返回；多个实例也只清除实际仍大于0的能量。
    self._pendingClear = true
    self:ClearPtEnergy()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._blocking or not self._pendingClear then
        return
    end
    if not self._powerTime then
        self:TryBindPlayer()
    end
    self:ClearPtEnergy()
end

---@return nil
function BuffScript:CancelControl()
    self:StopBlocking()
    BuffBase.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self:StopBlocking()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeEnergyChanged)
end

---@return nil
function BuffScript:TryBindPlayer()
    local proxy = self._proxy
    local npcUUID = proxy:GetLocalPlayerNpcId()
    if npcUUID == 0 or not proxy:CheckNpc(npcUUID) then
        return
    end
    local npc = proxy.Level:GetActor(npcUUID)
    if not npc.IsLocalControl then
        return
    end
    local controller = npc.OriginController or npc.Controller
    local player = controller and controller.Player
    local powerTime = player and player.PowerTimeComponent
    if not powerTime then
        return
    end
    -- 绑定本端玩家而非Buff持有者的小队，8032等Boss持有此Buff时同样作用于玩家。
    self._playerUUID = player.UUID
    self._powerTime = powerTime
end

---@return nil
function BuffScript:ClearPtEnergy()
    local powerTime = self._powerTime
    if not self._blocking or not powerTime or not powerTime.IsSystemEnabled then
        return
    end
    if powerTime:GetPTEnergy() == 0 then
        self._pendingClear = false
        return
    end
    -- 使用共享组件的统一修改入口，保留PT状态刷新、能量通知和联机同步。
    if powerTime:ModifyPtEnergy(0, PT_ENERGY_SET_TYPE) then
        self._pendingClear = false
    end
end

---@return nil
function BuffScript:StopBlocking()
    -- C#代理会在移除和控制权交接时注销本实例事件；不恢复旧能量，也不改写系统原有锁0状态。
    self._blocking = false
    self._pendingClear = false
    self._playerUUID = false
    self._powerTime = false
end

return BuffScript
