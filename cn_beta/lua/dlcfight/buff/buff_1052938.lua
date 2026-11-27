local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052938 : XBuffBase
local XBuffScript1052938 = XDlcScriptManager.RegBuffScript(1052938, "XBuffScript1052938", Base)

local ArmorBuffId = 105294
local RestoreEnergyMagicId = 1052939
local GuardActions = { [1052020] = true, [1052034] = true, [1052040] = true, [1052043] = true }

function XBuffScript1052938:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052938:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    -- 普通/精确盾斧格挡一定先进入 105234/105220，再切 105239/105238。
    -- 只结算前者。旧弹刀分支可能先 105240 再 105243，仅跳过这对连续动作。
    local now = self._proxy:GetFightTime()
    local duplicateAxeCounter = skillActionId == 1052043
        and self._lastOwnAction == 1052040 and self._lastOwnActionTime == now
    self._lastOwnAction = skillActionId
    self._lastOwnActionTime = now
    if not GuardActions[skillActionId] or duplicateAxeCounter then
        return
    end

    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1052 or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, ArmorBuffId) then
        return
    end
    local level = self._proxy:GetBuffLevel() or 0
    if level >= 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, RestoreEnergyMagicId, math.min(level, 5))
    end
end

return XBuffScript1052938
