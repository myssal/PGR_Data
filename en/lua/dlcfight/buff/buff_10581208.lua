local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv9_1 大节点（恒定1级，不读GetBuffLevel）：【裁决印记】系统
--①极昼的所有攻击有10%概率给敌人附加【裁决印记】10581268（Limit=10，Duration=-1，AV=1随怪死清，AY=105311图标）
--  叠层判定=OnNpcDamageEvent（launcher=自己、目标非自己）；⭐排除自残（lv7_1A耗血target==self，不叠）
--  纷乱宣誓命中（伤害magic 10580111/10580112）概率额外+5/10/15/20/35%——lv9_1A(10581209)是 pure 等级标记无脚本，
--  本脚本 TryQueryBuffLevel 读其等级合并进单次判定（防一次命中叠2层）
--②【裁决印记】满10层后，技能1-光羽弥撒命中（伤害magic 10580110=动作1053010/1053011的子弹，备弹同源自动覆盖）→ 引爆：
--  清空该怪10层 + LaunchMissileToSearchTarget(10581117发射, 10581117伤害子弹) ——子弹自带伤害magic 10581259 + 携带对自身效果105309011|1（奥义能量，用户配）
--  发射走SearchTarget体系（2026-10-14 用户定）：searchTarget UID=npcUUID<<36|Part(1)<<32|部位0，保留部位瞄准
--  ⭐只有10580110能引爆（用户定：纷乱宣誓只叠层不引爆）；AOE每只满层怪独立引爆（按目标逐只判定天然独立）
--  引爆子弹伤害也会过叠层判定（10%概率叠回1层）——设计未禁止，视为引爆后重新开始积累
---@class XBuffScript10581208 : XBuffBase
local XBuffScript10581208 = XDlcScriptManager.RegBuffScript(10581208, "XBuffScript10581208", Base)

local JudgementMarkBuff = 10581268 --[待配表] 裁决印记（Limit=10，Duration=-1，DyingRemove=1随怪死清，AY=105311图标）
local Talent1AId = 10581209        --lv9_1A小节点本体（纯等级标记无脚本，纷乱宣誓叠层概率加成）
local Skill1DamageMagic = 10580110 --光羽弥撒伤害magic（Mod2技能1子弹=备弹同源，唯一能引爆的magic）
local ChaosDamageMagics = {        --纷乱宣誓伤害magic（叠层概率加成用）
    [10580111] = true,
    [10580112] = true,
}
local DetonateLaunchId = 10581117  --[待配表] 引爆子弹发射ID（10536114克隆，OffsetY -2→0：QTE配置在目标脚下-2m生成，平地战斗会埋进地板）
local DetonateMissileId = 10581117 --[待配表] 引爆伤害子弹（复10536114行，携带效果=10581259，特效=10536115的，携带对自身=105309011|1）
local BasePermyriad = 1000         --基础叠层概率10%（万分比）
local ChaosBonusPermyriad = { 500, 1000, 1500, 2000, 3500 } --lv9_1A纷乱宣誓额外概率/级（注意lv5=35%非线性，照图）
local MaxStacks = 10               --印记满层10层
local LivMod2 = 10580005           --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）

function XBuffScript10581208:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- 非主控怪清层走RPC；即使没有命中，也要观察清层回同步，避免漏掉下一轮满层。
function XBuffScript10581208:Update(dt)
    Base.Update(self, dt)
    local pending = self._pendingDetonations
    if not pending then
        return
    end
    for targetId in pairs(pending) do
        if not self._proxy:CheckNpc(targetId) or (self._proxy:GetBuffStacks(targetId, JudgementMarkBuff) or 0) < MaxStacks then
            pending[targetId] = nil
        end
    end
end

-- 极昼所有攻击命中：满层技能1命中→引爆；否则→概率叠印记
function XBuffScript10581208:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    if not targetId or targetId == 0 or targetId == self._uuid then
        return  --排除自残（lv7_1A耗血 target==self）与无效目标
    end

    --②引爆判定（先于叠层）：光羽弥撒命中满10层的怪 → 清层+引爆子弹
    local pending = self._pendingDetonations
    if magicId == Skill1DamageMagic or (pending and pending[targetId]) then
        local stacks = self._proxy:GetBuffStacks(targetId, JudgementMarkBuff) or 0
        if stacks < MaxStacks then
            if pending then
                pending[targetId] = nil
            end
        elseif magicId == Skill1DamageMagic and not (pending and pending[targetId]) then
            -- 先占用该怪本轮满层，再清层和发射；等待期间的后续命中仍可正常叠印记。
            pending = pending or {}
            self._pendingDetonations = pending
            pending[targetId] = true
            self._proxy:RemoveBuffByKindAndCount(targetId, JudgementMarkBuff, 0)
            --2026-10-14 用户定：发射走LaunchMissileToSearchTarget（保留部位瞄准，与技能帧事件发射同体系）
            --searchTarget UID = npcUUID<<36 | Part类型(1)<<32 | partId（C# XSearchTargetManager.CreateSearchTargetUID:198 实锤）
            --⭐UID来源优先级（10-14局测修正：部位0不在搜索注册表内——注册表只按PartComponent.Parts逐部位登记，
            --  裸组合localIndex=0查不到 → 发射false）：①命中怪=锁定目标→直接用锁UID（已注册+保留玩家锁定部位）
            --  ②命中部位的partId组合（伤害事件自带partId，与注册表同ID空间）③索敌首选兜底（可能不是同一只怪，仅保底）
            local searchUID = 0
            local lockUID, lockNpcUUID = self._proxy:GetLockTarget()
            if lockUID and lockUID ~= 0 and lockNpcUUID == targetId then
                searchUID = lockUID
            elseif partId and partId > 0 then
                searchUID = targetId * 68719476736 + 4294967296 + partId
            end
            if searchUID == 0 then
                searchUID = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy) or 0
            end
            local launchOk, missileUUID = self._proxy:LaunchMissileToSearchTarget(self._uuid, searchUID, DetonateLaunchId, DetonateMissileId, 1)
            --XLog.Warning("[天赋树Debug] Mod2 lv9_1 裁决印记引爆: target =", targetId, "，清", stacks, "层，partId =", partId, "，searchUID =", searchUID, "，发射结果 =", launchOk, ", missileUUID =", missileUUID)
            if not launchOk then
                --失败探针：打印当前索敌列表里实际存在的UID（看注册表到底登记了哪些部位）
                local list = self._proxy:GetSearchTargetList(self._uuid, ENpcTargetType.Enemy)
                if list then
                    for i, uid in ipairs(list) do
                        --XLog.Warning("[天赋树Debug] Mod2 lv9_1 索敌列表[", i, "] UID =", uid)
                    end
                else
                    --XLog.Warning("[天赋树Debug] Mod2 lv9_1 索敌列表为空")
                end
            end
            return  --本次命中用于引爆，不再叠层
        end
    end

    --①叠层判定：基础10%；纷乱宣誓命中按lv9_1A等级加成（单次判定合并，防双层）
    local permyriad = BasePermyriad
    if ChaosDamageMagics[magicId] then
        local queryOk, talent1ALevel = self._proxy:TryQueryBuffLevel(self._uuid, Talent1AId)
        talent1ALevel = (queryOk and talent1ALevel) or 0
        if talent1ALevel > 0 and ChaosBonusPermyriad[talent1ALevel] then
            permyriad = permyriad + ChaosBonusPermyriad[talent1ALevel]
        end
    end

    if self._proxy:Random(1, 10000) > permyriad then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetId, JudgementMarkBuff, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv9_1 裁决印记+1: target =", targetId, ", magicId =", magicId, ", 概率 =", permyriad / 100, "%，当前层数 =", self._proxy:GetBuffStacks(targetId, JudgementMarkBuff))
end

return XBuffScript10581208
