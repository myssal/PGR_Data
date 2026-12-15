local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_1B 小节点（Shared）：每层【备弹】提升技能1伤害4%/级（表侧10531254分级终值，白板原文10%/级）
--快照机制：技能1施放前(CastActionBefore)快照备弹层数×天赋等级——表侧清层在动作中途(0.45s)，结算时现读永远是0；
--快照保留到下次技能1施放前刷新，不用ExitAction清：备弹子弹可能在动作结束后才落地，清早了子弹吃不到增伤
--[镜像端兼容] 2026-11-12：快照档位改存NPC黑板（BeidanBonusBlackboardKey，随NPC同步），
--镜像端脚本不执行Init/CastActionBefore，本地变量拿不到，伤害结算时双端统一从黑板现读
---@class XBuffScript10531206 : XBuffBase
local XBuffScript10531206 = XDlcScriptManager.RegBuffScript(10531206, "XBuffScript10531206", Base)

local BeidanBuff = 10531261            --备弹层数buff（与lv4_1同一资源）
local BeidanDamageMagic = 10531254     --伤害增幅+4%×level（仅本次伤害上下文，ChangeDamageAdditive，结构同1052925）
local Skill1Ids = {                    --技能1及其派生（用户确认：1058012二形态强化1不算技能1）
    [1053010] = true,                  --光羽弥撒
    [1053011] = true,                  --纷乱宣誓
}
local Skill1DamageMagics = {           --技能1全部子弹的伤害magic（1053010光羽/1053011纷乱宣誓双形态去重后仅这两个，2026-10-08从子弹表Magics[1]挖出）
    [105302010] = true,                --Mod1
    [10580110] = true,                 --Mod2
}
local MaxTalentLevel = 5
local BeidanBonusBlackboardKey = 10531206 --[镜像端兼容] 增伤档位快照的NPC黑板key（取本buff ID；黑板值随NPC同步到镜像端）

--[已废弃-待review] Init 缓存 _talentLevel 已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--缓存值=nil会在事件里崩——本次报错源头）：
--function XBuffScript10531206:Init()
--    Base.Init(self)
--
--    local talentLevel = self._proxy:GetBuffLevel() or 0
--    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
--    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, BeidanBonusBlackboardKey)
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--黑板同步注册必须放这里，否则重连后注册丢失，档位值不再同步镜像端（镜像端增伤再次失效）
function XBuffScript10531206:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    --[镜像端兼容] 黑板值必须先注册同步才会随NPC同步到镜像端（10519410 同法，注册在主控端即可，镜像端只读）
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, BeidanBonusBlackboardKey)
end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531206:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript10531206:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- 技能1施放前快照备弹层数（Before 一定先于 lv4_1 的 After 消耗）
function XBuffScript10531206:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not Skill1Ids[skillId] then
        return
    end

    local stacks = self._proxy:GetBuffStacks(self._uuid, BeidanBuff) or 0
    --[已废弃-待review] self._bonusLevel = stacks * self._talentLevel
    --[镜像端兼容] 快照写NPC黑板（同步镜像端），结算时双端统一现读；语义同原_bonusLevel：保留到下次技能1施放前重拍
    --[断线重连兼容] 天赋等级现读（重连不跑Init，缓存_talentLevel=nil——本次报错即此处算术崩）
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BeidanBonusBlackboardKey, stacks * self:GetCurrentTalentLevel())
end

-- 技能1伤害结算前：按快照档位施加上下文增伤（不挂常驻buff，不影响其他伤害）
function XBuffScript10531206:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    --[镜像端Debug] 临时排查镜像端增伤不生效：验证事件到达+uuid懒取结果（联机回归后删）
    if eventArgs and Skill1DamageMagics[eventArgs.Id] then
        XLog.Warning("[镜像端Debug] lv4_1B 事件到达: _uuid =", self._uuid, ", Launcher =", eventArgs.Launcher, ", Id =", eventArgs.Id)
    end

    if not eventArgs or eventArgs.Launcher ~= self._uuid then
        return
    end

    if not Skill1DamageMagics[eventArgs.Id] then
        return
    end

    --[镜像端兼容] 增伤档位从NPC黑板现读（镜像端无本地快照变量）
    local ok, bonusLevel = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, BeidanBonusBlackboardKey)
    bonusLevel = bonusLevel or 0
    --[镜像端Debug] 临时排查：黑板读取结果（联机回归后删）
    XLog.Warning("[镜像端Debug] lv4_1B 黑板读取: ok =", ok, ", bonusLevel =", bonusLevel)
    if bonusLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BeidanDamageMagic, bonusLevel, eventArgs.ContextId, 1)
end

return XBuffScript10531206
