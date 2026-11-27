local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv7_2 大节点（Mod1，恒定1级，不读GetBuffLevel）：【破晓】
--极昼释放破韧QTE时，自身获得【破晓】：攻击力+40%（属性1，表侧数值暂定可改），持续8s
--时机=开始释放即挂（CastActionBefore，用户定：QTE被打断效果也生效，只是QTE自己的伤害吃不到）
--⚠️事件SkillActionId=动作ID（XWorldEventArgs.cs:1139 table.Set("SkillActionId", SkillAction.Id) 实锤）：
--破韧QTE动作=1053061，技能105361(Mod1)/105861(Mod2)双形态共用此动作 → 判动作ID后必须补形态守卫排除Mod2
---@class XBuffScript10531215 : XBuffBase
local XBuffScript10531215 = XDlcScriptManager.RegBuffScript(10531215, "XBuffScript10531215", Base)

local BreakQteAction = 1053061     --破韧QTE动作（技能105361/105861双形态共用；事件SkillActionId=动作ID）
local LivMod1 = 10535001           --第一风格标记buff（对齐角色脚本 _LivMod1；本节点Mod1专属，Mod2的QTE同动作需排除）
local DawnBuff = 10531271          --[已配表] 破晓（自身：属性1攻击力+40%，Duration=8s；DyingRemove=0角色死亡不清）

function XBuffScript10531215:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 开始释放破韧QTE → 挂破晓（8s内重复触发=Cover刷新时长）
function XBuffScript10531215:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= BreakQteAction then
        return
    end

    --形态守卫：Mod2的QTE（技能105861）也指向同一动作1053061，本节点Mod1专属需排除
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv7_2 第二形态QTE，跳过: skillId =", skillId)
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_2 破韧QTE开始释放，挂破晓: skillId =", skillId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DawnBuff, 1)
end

return XBuffScript10531215
