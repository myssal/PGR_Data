local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7009900: XBuffBase
local XBuffScript7009900 = XDlcScriptManager.RegBuffScript(7009900, "XBuffScript7009900", Base)

-- NPC7009 测试用：携带期间回退所属小队的所有 PT 能量正向增量。
-- PT变化事件不包含来源效果；移除Buff后自动停止监听并恢复获取。

function XBuffScript7009900:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeEnergyChanged)
end

function XBuffScript7009900:OnPowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    if self._restoringPtEnergy or delta <= 0 then
        return
    end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or npc.Template.Id ~= 7009 or not npc.IsLocalControl then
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

return XBuffScript7009900
