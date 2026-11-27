local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv7_1 大节点（恒定1级，不读GetBuffLevel）：致命伤害锁血 +【奥义蓄能】系统
--①受到致命伤害时获得锁血3s + 累计1层【奥义蓄能】，每60s可触发一次：
--  检测=AfterDamageCalc（NpcCalcDamageAfter，结算完后、扣血前——此帧挂锁血，本次致死伤害即被钳到1血；范式参考Buff_1015316）
--  锁血=添加Npc状态|43（锁1血，ENpcFlag.LockLife，XAttribComponent三条写入路径钳制HP≥1）
--  ⭐自残排除双守卫：lv7_1A的耗血（RealDamage 10581257）不触发锁血——a)瞬时锁1血10581267在场=自残进行中，跳过；
--  b)eventArgs.Id==10581257 跳过（lua事件参数若暴露Id则生效，双保险）
--②【奥义蓄能】10581266（Limit=3，Duration=-1，DyingRemove=0死亡保留，AY=105310图标）：
--  下一次释放奥义（动作1053050）消耗所有层数，提升本次奥义伤害15%/层（满3层=45%）
--  实现=CastActionBefore快照N层并清层 → ChangeDamageBeforeCalc滤SkillActionId==1053050 → 10581254增伤带ContextId（多段每段都吃）
--[镜像端兼容] 2026-11-12：快照N改存NPC黑板（UltBonusBlackboardKey，随NPC同步），
--镜像端脚本不执行Init/CastActionBefore，本地_ultBonusN拿不到，伤害结算时双端统一从黑板现读
---@class XBuffScript10581205 : XBuffBase
local XBuffScript10581205 = XDlcScriptManager.RegBuffScript(10581205, "XBuffScript10581205", Base)

local LockLifeBuff = 10581264      --[待配表] 锁血（添加Npc状态|43，Duration=3s，Limit=1，DyingRemove=1）
local LockLifeCdBuff = 10581265    --[待配表] 锁血CD标记（Duration=60s，Limit=1，DyingRemove=0——用户定：死亡不重置CD，buff做外部好改）
local UltChargeBuff = 10581266     --[待配表] 奥义蓄能（Limit=3，Duration=-1，DyingRemove=0死亡保留，AY=105310图标）
local InstantLockBuff = 10581267   --[待配表] lv7_1A瞬时锁1血（添加Npc状态|43，Duration=0.5s）——在场=自残进行中，本节点跳过
local SelfCostMagic = 10581257     --[待配表] lv7_1A自残扣血（RealDamage hpPermyriad分级）——本节点排除项
local UltDamageBoostMagic = 10581254 --[待配表] 奥义增伤（ChangeDamageAdditive 70|1500|3000|4500，3档，level=蓄能层数N，仅本次伤害上下文）
local UltAction = 1053050          --奥义动作（事件SkillActionId=动作ID；⚠️勿与技能ID 105850 混淆）
local LivMod2 = 10580005           --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local UltBonusBlackboardKey = 10581205 --[镜像端兼容] 本次奥义消费蓄能层数N的NPC黑板key（取本buff ID；黑板值随NPC同步到镜像端）

function XBuffScript10581205:Init()
    Base.Init(self)

    --[已废弃-待review] self._ultBonusN = 0 --本次奥义消费的蓄能层数（增伤档位，>0即增伤开关；下次奥义释放时重拍）——改走NPC黑板，本地变量废弃（2026-11-12）
    self._boostLogged = false          --[天赋树Debug] 增伤首次生效打印去重（每cast只打一条，AOE多段不刷屏）
    --[镜像端兼容] 黑板值必须先注册同步才会随NPC同步到镜像端（10519410 同法，注册在主控端即可，镜像端只读）
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, UltBonusBlackboardKey)
end

function XBuffScript10581205:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- 致命伤害检测：结算完后、扣血前——此帧挂锁血即可钳住本次致死伤害
function XBuffScript10581205:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)

    if not eventArgs or eventArgs.Target ~= self._uuid then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    --⭐自残排除守卫a：瞬时锁1血在场=lv7_1A耗血进行中，不触发锁血（防自残骗锁血CD）
    if self._proxy:CheckBuffByKind(self._uuid, InstantLockBuff) then
        --XLog.Warning("[天赋树Debug] Mod2 lv7_1 自残进行中（10581267在场），跳过锁血判定")
        return
    end
    --⭐自残排除守卫b：伤害magic=自残magic直接跳过（eventArgs.Id若暴露则双保险）
    if eventArgs.Id and eventArgs.Id == SelfCostMagic then
        --XLog.Warning("[天赋树Debug] Mod2 lv7_1 自残magic命中，跳过锁血判定: Id =", eventArgs.Id)
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, LockLifeCdBuff) then
        return  --CD中（每60s一次，正常情况不打印防刷屏）
    end
    if self._proxy:CheckBuffByKind(self._uuid, LockLifeBuff) then
        return  --锁血中
    end

    local hp = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life) or 0
    local shield = self._proxy:GetNpcProtector(self._uuid) or 0
    local dmg = (eventArgs.PhysicalDamage or 0) + (eventArgs.ElementDamage or 0) + (eventArgs.FinalHackDamage or 0)
    local effDmg = math.max(0, dmg - shield)  --护盾先吃（ApplyDamage里ProtectorComponent.Hurt先于扣血）
    if effDmg < hp then
        return  --不致死
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, LockLifeBuff, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, LockLifeCdBuff, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, UltChargeBuff, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv7_1 致命伤害锁血触发: hp =", hp, ", shield =", shield, ", effDmg =", effDmg, "，锁血3s+CD60s+奥义蓄能+1")
end

-- 奥义开始释放 → 消费所有蓄能层数记档（isAbort守卫：打断不消费）
function XBuffScript10581205:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end
    if skillId ~= UltAction then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    local stacks = self._proxy:GetBuffStacks(self._uuid, UltChargeBuff) or 0
    --[已废弃-待review] self._ultBonusN = stacks
    --[镜像端兼容] N写NPC黑板（同步镜像端），结算时双端统一现读；语义同原_ultBonusN：下次奥义释放时重拍
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, UltBonusBlackboardKey, stacks)
    self._boostLogged = false
    if stacks > 0 then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, UltChargeBuff, 0)
        --XLog.Warning("[天赋树Debug] Mod2 lv7_1 奥义消费蓄能: N =", stacks, "，本次奥义增伤", stacks * 15, "%")
    end
end

-- 奥义伤害结算前 → 按消费的层数给上下文增伤（滤SkillActionId==奥义动作，多段每段都吃）
function XBuffScript10581205:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    --[镜像端Debug] 临时排查镜像端增伤不生效：验证事件到达+uuid懒取结果（联机回归后删）
    if eventArgs and eventArgs.SkillActionId == UltAction then
        XLog.Warning("[镜像端Debug] lv7_1 事件到达: _uuid =", self._uuid, ", Launcher =", eventArgs.Launcher, ", SkillActionId =", eventArgs.SkillActionId)
    end

    if not eventArgs or eventArgs.Launcher ~= self._uuid then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    if eventArgs.SkillActionId ~= UltAction then
        return
    end
    --[镜像端兼容] 消费层数N从NPC黑板现读（镜像端无本地快照变量）
    local ok, ultBonusN = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, UltBonusBlackboardKey)
    ultBonusN = ultBonusN or 0
    --[镜像端Debug] 临时排查：黑板读取结果（联机回归后删）
    XLog.Warning("[镜像端Debug] lv7_1 黑板读取: ok =", ok, ", ultBonusN =", ultBonusN)
    if ultBonusN <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, UltDamageBoostMagic, ultBonusN, eventArgs.ContextId, 1)
    if not self._boostLogged then
        self._boostLogged = true
        --XLog.Warning("[天赋树Debug] Mod2 lv7_1 奥义增伤生效: 档位 =", ultBonusN, "（同cast后续命中不重复打印）")
    end
end

return XBuffScript10581205
