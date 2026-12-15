local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052911 : XBuffBase
local XBuffScript1052911 = XDlcScriptManager.RegBuffScript(1052911, "XBuffScript1052911", Base)

-- 2.1.2 超大护盾：成功释放二技能后，仅给天赋持有者添加对应等级的护盾。
local SkillActionId = 1052012
local ShieldMagicId = 1052912

function XBuffScript1052911:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052911:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= SkillActionId then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ShieldMagicId, math.min(level, 5))
end

return XBuffScript1052911
