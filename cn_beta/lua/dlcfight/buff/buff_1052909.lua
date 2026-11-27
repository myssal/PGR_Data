local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052909 : XBuffBase
local XBuffScript1052909 = XDlcScriptManager.RegBuffScript(1052909, "XBuffScript1052909", Base)

-- 2.1.1 群体护盾：天赋持有者成功释放二技能时，为附近在场队友提供护盾，不包含自己。
-- 护盾值在 MagicA010.tab 的 105291000，持续时间在 BuffA010.tab 的 1052910。
local SkillActionId = 1052012
local ShieldMagicId = 1052910
local ShieldRadius = 10

function XBuffScript1052909:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052909:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= SkillActionId then
        return
    end

    -- 天赋 Buff 等级传递给护盾 Magic；五档数值由表格配置。
    local talentLevel = self._proxy:GetBuffLevel() or 0
    if talentLevel < 1 then
        return
    end
    talentLevel = math.min(talentLevel, 5)

    -- 与极限技一样按友方阵营选择目标，覆盖玩家和 AI 队友；不包含自己。
    -- 当前关卡未配置跨阵营友军关系，同阵营即友方。
    local visited = {}
    for _, npcId in ipairs(self._proxy:GetNpcList()) do
        if not visited[npcId] then
            visited[npcId] = true
            if npcId ~= self._uuid
                and self._proxy:CheckNpc(npcId)
                and self._proxy:CompareNpcCamp(self._uuid, npcId)
                and not self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Death, -1)
                and self._proxy:GetNpcDistance(self._uuid, npcId, false) <= ShieldRadius then
                self._proxy:ApplyMagic(self._uuid, npcId, ShieldMagicId, talentLevel)
            end
        end
    end
end

return XBuffScript1052909
