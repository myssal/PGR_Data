local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv7_2B 小节点（Mod1，1~5级）：释放破韧QTE时额外获得团队极限技能量15/20/25/30/35
--走magic实现（用户定：方便数值策划表上调数值）：lua只负责在QTE开始释放时按天赋等级ApplyMagic 10531259
--（表侧magic=团队极限技能量增加，5档15|20|25|30|35，type=0=AddEnergy加算），lua本身不碰能量系统
--时机=开始释放即给（CastActionBefore，用户定：QTE被打断也生效）
--⚠️事件SkillActionId=动作ID：破韧QTE动作=1053061（技能105361/105861共用），需形态守卫排除Mod2
---@class XBuffScript10531217 : XBuffBase
local XBuffScript10531217 = XDlcScriptManager.RegBuffScript(10531217, "XBuffScript10531217", Base)

local BreakQteAction = 1053061     --破韧QTE动作（技能105361/105861双形态共用；事件SkillActionId=动作ID）
local LivMod1 = 10535001           --第一风格标记buff（本节点Mod1专属，Mod2的QTE同动作需排除）
local TeamEnergyMagic = 10531259   --[已配表] 团队极限技能量增加，5档15|20|25|30|35（ApplyMagic的level=天赋等级）
local MaxTalentLevel = 5

function XBuffScript10531217:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 开始释放破韧QTE → 按天赋等级发团队能量magic
function XBuffScript10531217:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= BreakQteAction then
        return
    end

    --形态守卫：Mod2的QTE（技能105861）也指向同一动作1053061，本节点Mod1专属需排除
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv7_2B 第二形态QTE，跳过: skillId =", skillId)
        return
    end

    local talentLevel = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), MaxTalentLevel)
    --[天赋树Debug] 触发前后各读一次团队极限技能量，差值=实际加上的量（验证分级数值用，上线前随打印规范一起删）
    local energyBefore = self._proxy:GetTeamWorkEnergy(self._uuid)
    self._proxy:ApplyMagic(self._uuid, self._uuid, TeamEnergyMagic, talentLevel)
    local energyAfter = self._proxy:GetTeamWorkEnergy(self._uuid)
    --XLog.Warning("[天赋树Debug] lv7_2B 破韧QTE开始释放，发团队能量magic: skillId =", skillId, "talentLevel =", talentLevel, "energyBefore =", energyBefore, "energyAfter =", energyAfter)
end

return XBuffScript10531217
