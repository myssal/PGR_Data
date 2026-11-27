local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7000207: XBuffBase
local XBuffScript7000207 = XDlcScriptManager.RegBuffScript(7000207, "XBuffScript7000207", Base)
local Haru2Control = EFightUiType.Haru2Control
-- PT变化事件不包含来源效果；移除Buff后自动停止监听并恢复获取。

function XBuffScript7000207:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeEnergyChanged)
end

function XBuffScript7000207:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcOperationUiState(Haru2Control, 53, self._uuid, 3)
    self._proxy:SetNpcButtonOpEnabled(53, self._uuid, false)
end
function XBuffScript7000207:Terminate()
    -- 在这里写 Buff 结束时的逻辑
    -- 例如恢复状态、结算效果、执行 Magic
    Base.Terminate(self)
    self._proxy:SetNpcOperationUiState(Haru2Control, 53, self._uuid, 1)
    self._proxy:SetNpcButtonOpEnabled(53, self._uuid, true)
end

function XBuffScript7000207:OnPowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    if self._restoringPtEnergy or delta <= 0 then
        return
    end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end

    local player = npc.Controller and npc.Controller.Player
    if not player or player.UUID ~= playerUUID then
        return
    end

    local powerTime = player.PowerTimeComponent
    if not powerTime then
        return
    end

    -- delta是钳制上限后的实际增量，回退后保留这次增长前的能量。
    local previousEnergy = math.max(0, currentEnergy - delta)
    if powerTime:GetPTEnergy() <= previousEnergy then
        return
    end

    self._restoringPtEnergy = true
    local ok, err = pcall(function()
        powerTime:ModifyPtEnergy(previousEnergy, CS.StatusSyncFight.EHaru2PTEnergyModifyType.Set)
    end)
    self._restoringPtEnergy = false
    if not ok then
        error(err)
    end
end

return XBuffScript7000207
