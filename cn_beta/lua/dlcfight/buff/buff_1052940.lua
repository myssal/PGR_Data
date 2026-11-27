local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052940 : XBuffBase
local XBuffScript1052940 = XDlcScriptManager.RegBuffScript(1052940, "XBuffScript1052940", Base)

-- breakqte 技能组：剑盾 atk1qte、盾斧 atk2qtenew。每次施放仅触发一次。
local PursuitActions = { [1052031] = true, [1052073] = true }
local ShieldMagicId = 1052941
local StrongAttackBuffId = 1052254
local StrongAttackBaseDuration = 3.5 -- 与 BuffA010 的 Duration 保持一致。
local StrongAttackExtraDuration = 5

function XBuffScript1052940:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052940:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not PursuitActions[skillActionId] then
        return
    end

    -- 本天赋当前各级效果相同；护盾比例和持续时间由表控制。
    self._proxy:ApplyMagic(self._uuid, self._uuid, ShieldMagicId, 1)

    local duration = StrongAttackExtraDuration
    if not self._proxy:CheckBuffByKind(self._uuid, StrongAttackBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, StrongAttackBuffId, 1)
        -- 新增只给 5 秒，扣除默认 3.5 秒；保留其他天赋在添加时给予的额外延长。
        duration = duration - StrongAttackBaseDuration
    end
    self._proxy:ChangeBuffTimeByTemplateId(StrongAttackBuffId, duration,
        EBuffModifyType.Value, EBuffValueRefType.BornTime)
end

return XBuffScript1052940
