local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv7_2A 小节点（Mod1，1~5级）：【破晓】攻击力额外+8%/级
--与lv7_2（10531215）完全解耦：各自监听破韧QTE开始释放，各挂各的buff，攻击力加成并列叠加
--不跨节点读lv7_2的状态；本节点只管自己的10531272（8%/级，与破晓同为8s，表侧数值暂定可改）
--⚠️事件SkillActionId=动作ID：破韧QTE动作=1053061（技能105361/105861共用），需形态守卫排除Mod2
---@class XBuffScript10531216 : XBuffBase
local XBuffScript10531216 = XDlcScriptManager.RegBuffScript(10531216, "XBuffScript10531216", Base)

local BreakQteAction = 1053061     --破韧QTE动作（技能105361/105861双形态共用；事件SkillActionId=动作ID）
local LivMod1 = 10535001           --第一风格标记buff（本节点Mod1专属，Mod2的QTE同动作需排除）
local DawnAmpBuff = 10531272       --[已配表] 破晓·强化（自身：属性1攻击力+8%/级，5档800|1600|2400|3200|4000，Duration=8s；DyingRemove=0角色死亡不清）
local MaxTalentLevel = 5

function XBuffScript10531216:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 开始释放破韧QTE → 挂破晓·强化，level=天赋等级（8s内重复触发=Cover刷新时长）
function XBuffScript10531216:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= BreakQteAction then
        return
    end

    --形态守卫：Mod2的QTE（技能105861）也指向同一动作1053061，本节点Mod1专属需排除
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv7_2A 第二形态QTE，跳过: skillId =", skillId)
        return
    end

    local talentLevel = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), MaxTalentLevel)
    --XLog.Warning("[天赋树Debug] lv7_2A 破韧QTE开始释放，挂破晓·强化: skillId =", skillId, "talentLevel =", talentLevel)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DawnAmpBuff, talentLevel)
end

return XBuffScript10531216
