local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052919 : XBuffBase
local XBuffScript1052919 = XDlcScriptManager.RegBuffScript(1052919, "XBuffScript1052919", Base)

local SkillActionId = 1052014
local StrongAttackBuffId = 1052254
local StrongAttackBaseDuration = 3.5 -- BuffA010 中 1052254 的基础持续时间。
local SecondsPerHundred = { 1, 1.2, 1.6, 1.8, 2 }

function XBuffScript1052919:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052919:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= SkillActionId then
        return
    end

    -- 105214 的零秒帧会通过 1052274 消耗资源，必须在 Cast 前保存。
    self._strongAttackDuration = nil
    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end
    local energy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    self._strongAttackDuration = math.floor(math.max(energy, 0) / 100)
        * SecondsPerHundred[math.min(level, 5)]
end

function XBuffScript1052919:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= SkillActionId then
        return
    end

    local duration = self._strongAttackDuration
    self._strongAttackDuration = nil
    if not duration or duration <= 0 then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, StrongAttackBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, StrongAttackBuffId, 1)
        -- 扣除表中自带的 3.5 秒，仅授予本次资源换算时长；保留其他天赋的额外延长。
        duration = duration - StrongAttackBaseDuration
    end
    self._proxy:ChangeBuffTimeByTemplateId(StrongAttackBuffId, duration,
        EBuffModifyType.Value, EBuffValueRefType.BornTime)
end

return XBuffScript1052919
