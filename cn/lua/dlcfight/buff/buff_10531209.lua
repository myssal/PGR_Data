--v1
local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_2B 小节点（Shared）：共鸣·借还（2026-10-09 定稿v3）
--【黄道恩典】释放时消耗当前全部颂奏层数(N)，每消耗1层提升本次黄道恩典及纯挚宣誓伤害+1%/级；
--且纯挚宣誓释放窗口延长至8s：表侧1053020帧事件双分支——条件!10531209挂旧窗口buff 105305004(3s)，
--条件10531209挂新窗口buff 10531265(8s)；本脚本接管有天赋路径的全部职责：
--  ·10531265挂上瞬间=消耗时点（换组+8s按钮倒计时+读N层记档+寄清层单；此时纯挚按钮已换上，打断不白亏层）
--  ·10531265移除（8s到期/纯挚放完/死亡）→换回默认组+清增伤
--  ·纯挚宣誓放完(CastActionAfter)主动RemoveBuff(10531265)关窗（对齐旧路径角色脚本删105305004的行为）
--  ·角色死亡兜底：重置技能组+清增伤状态（用户定稿）
--纯挚宣誓每命中敌人判定一次，每次有[(2%+1%/级)×N]概率回复1层颂奏，最高回复8层
--清层/回层不直接碰层数系统：挂标记buff由角色脚本统一入账（消耗计入大颂奏累计，符合"按属性消耗量"原则）
--增伤只作用于这两个技能：_bonusLevel>0当开关（窗口期内只能放这俩技能，窗口外的迟滞命中属于"本次"应吃增伤，
--故不查窗口buff；下次消耗/死亡才清），ChangeDamageBeforeCalc按伤害magic过滤+ContextId上下文增伤
--[已废弃-待review] 原"吃黄道自带+1层"逻辑已废弃（2026-10-10 用户定稿：唯一清层时机=10531265挂上瞬间；
--CastActionAfter的被动+1在窗口keyframe(0.05s)之前入账，被窗口消耗自然包含，无需单独吃）
--[镜像端兼容] 2026-11-12：增伤档位（N×天赋级）改存NPC黑板（BorrowBonusBlackboardKey，随NPC同步），
--镜像端脚本不执行Init/挂窗事件，本地_bonusLevel拿不到，伤害结算时双端统一从黑板现读；">0即增伤开关"语义不变
---@class XBuffScript10531209 : XBuffBase
local XBuffScript10531209 = XDlcScriptManager.RegBuffScript(10531209, "XBuffScript10531209", Base)

local TalentSongAddMarkBuff = 10531262   --[已配] 天赋加层标记buff（Limit建议≥8，防同帧多次回层丢单）
local TalentSongClearMarkBuff = 10531263 --[已配] 天赋清层标记buff（角色脚本收到后清空颂奏）
local BorrowDamageMagic = 10531256       --[已配] 伤害增幅+N%（ChangeDamageAdditive 70|N×100|0，仅本次伤害上下文，1~60档，lua传level=N×天赋级）
local TalentChainWindowBuff = 10531265   --[待配表] 纯挚宣誓8s窗口buff（有lv4_2B天赋时替代105305004；表侧Duration=8s）
local ChainWindowSec = 8                 --窗口时长（秒，对齐表侧buff Duration；按钮倒计时用）
local LivMod2 = 10580005                 --第二风格标记buff（对齐角色脚本 _LivMod2）
local Skill2Id = 1053020                 --黄道恩典
local Skill2ChainId = 1053021            --纯挚宣誓
local Skill2ChainGroupMod1 = 105312      --技能2派生组=纯挚宣誓（对齐角色脚本 _LivMod_SG12Id）
local Skill2ChainGroupMod2 = 105812      --第二风格派生组
local Skill2DefaultGroupMod1 = 105305    --技能2默认组（对齐角色脚本 _LivMod_SG05Id）
local Skill2DefaultGroupMod2 = 105805    --第二风格默认组
local Skill2DamageMagics = {             --黄道恩典/纯挚宣誓伤害magic（子弹母子链挖出：10532001→10532002→伤害magic）
    [105302020] = true,                  --黄道恩典 Mod1
    [105302021] = true,                  --纯挚宣誓 Mod1
    [10580120] = true,                   --黄道恩典 Mod2
    [10580121] = true,                   --纯挚宣誓 Mod2
}
local Skill2ChainDamageMagics = {        --纯挚宣誓伤害magic（回层判定用，SkillActionId失效时的备用过滤）
    [105302021] = true,                  --纯挚宣誓 Mod1
    [10580121] = true,                   --纯挚宣誓 Mod2
}
local MaxRefundPerCast = 8               --每次共鸣借还最高回复8层
local BaseRefundPermyriad = 200          --基础概率2%（万分比200）
local PerLevelRefundPermyriad = 100      --每级+1%（万分比100）
--[已废弃-待review] local EatInherentLayerDelay = 0.1 --吃自带+1层的延迟（随吃层逻辑一并废弃）
local MaxTalentLevel = 5
local BorrowBonusBlackboardKey = 10531209 --[镜像端兼容] 增伤档位（N×天赋级）的NPC黑板key（取本buff ID；黑板值随NPC同步到镜像端）
local BORROW_REFUNDED_BLACKBOARD_KEY = 1053120901 --[断线重连兼容] 本次已回复层数的NPC黑板key（避免与取buff ID的其他黑板key冲突）

--[已废弃-待review] Init 缓存 _talentLevel + 运行时状态初值已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，
--不跑Init——_talentLevel=nil 算术崩（10531206 同型报错），_consumeN/_refunded/_swappedToChain=nil 比较崩，RegisterBBSync 丢失镜像端增伤失效）：
--function XBuffScript10531209:Init()
--    Base.Init(self)
--    ...（原Init全部内容，已迁移到 ScriptInit）
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--黑板同步注册 + 运行时状态初值必须放这里，重连后才能正常工作
function XBuffScript10531209:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._consumeN = 0                   --本次共鸣借还消耗的颂奏层数（回层概率基数）
    --[已废弃-待review] self._bonusLevel = 0 --本次增伤档位（N×天赋级），>0即增伤开关——改走NPC黑板，本地变量废弃（2026-11-12）
    self._refunded = 0                   --本次已回复层数（上限8）
    --[已废弃-待review] self._consumePending = false --吃自带+1层的标记（随吃层逻辑一并废弃：时序证据表明+1在窗口keyframe前入账，被窗口消耗自然包含，2026-10-10 用户定稿唯一清层时机=10531265挂上瞬间）
    self._swappedToChain = false         --技能2当前是否被本脚本换成了纯挚宣誓
    self._boostLogged = false            --[天赋树Debug] 增伤首次生效打印去重（每cast只打一条，AOE多命中不刷屏）
    --[镜像端兼容] 黑板值必须先注册同步才会随NPC同步到镜像端（10519410 同法，注册在主控端即可，镜像端只读）
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, BORROW_REFUNDED_BLACKBOARD_KEY)
    self:RestoreChainWindowOnGainControl(isGainControl)
end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531209:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

--[断线重连兼容] 重连快照恢复窗口buff，但不恢复技能组/按钮倒计时，也不重放NpcAddBuff事件；
--GainControl时按仍在场的窗口buff补回表现与回层状态，不重新执行开窗消耗，避免重复清层/累计大颂奏。
---@param isGainControl boolean
function XBuffScript10531209:RestoreChainWindowOnGainControl(isGainControl)
    if not isGainControl then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, TalentChainWindowBuff) then
        return
    end

    self:SwapToChain()
    --按钮倒计时没有剩余时间读取接口，这里重启8s表现；实际窗口仍由10531265到期/移除收口，不会延长可释放时间
    local _, bonusLevel = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey)
    local talentLevel = self:GetCurrentTalentLevel()
    bonusLevel = bonusLevel or 0
    if bonusLevel > 0 and talentLevel > 0 then
        self._consumeN = math.floor(bonusLevel / talentLevel)
    end
    local _, refunded = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, BORROW_REFUNDED_BLACKBOARD_KEY)
    self._refunded = math.min(math.max(refunded or 0, 0), MaxRefundPerCast)
end

function XBuffScript10531209:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
end

--[天赋树] 换组工具：技能2换成纯挚宣誓+8s按钮倒计时（接管旧105305004窗口的换组职责）
function XBuffScript10531209:SwapToChain()
    if self._swappedToChain then
        return
    end
    local groupId = Skill2ChainGroupMod1
    if self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        groupId = Skill2ChainGroupMod2
    end
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, groupId)
    self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Ball2, ChainWindowSec)
    self._swappedToChain = true
end

--[天赋树] 换组工具：技能2换回默认组（只在被本脚本换过时才动）
function XBuffScript10531209:RevertChain()
    if not self._swappedToChain then
        return
    end
    local groupId = Skill2DefaultGroupMod1
    if self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        groupId = Skill2DefaultGroupMod2
    end
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, groupId)
    self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball2)
    self._swappedToChain = false
end

-- 8s窗口buff挂上瞬间 = 消耗时点：换组+读层数记档+寄清层单
function XBuffScript10531209:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= TalentChainWindowBuff then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    --幂等守卫：窗口已开时再收到添加事件（刷新/重复触发）直接忽略——否则第二遍会把consumeN冲成0，回层判定被_consumeN<=0拦死
    if self._swappedToChain then
        --XLog.Warning("[天赋树Debug] lv4_2B 窗口重复开启事件，忽略（_swappedToChain = true）")
        return
    end

    --窗口挂上=纯挚按钮已换上来，此刻消耗玩家不亏（黄道在0.05s前被打断则窗口不挂，不消耗）
    self:SwapToChain()
    --XLog.Warning("[天赋树Debug] lv4_2B 8s窗口开启，技能2换纯挚宣誓: _swappedToChain =", self._swappedToChain)

    local songEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) or 0
    local consumeN = math.floor(songEnergy / 10)
    self._consumeN = consumeN
    self._refunded = 0
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BORROW_REFUNDED_BLACKBOARD_KEY, 0) --[断线重连兼容] 新一轮回层进度归零
    self._boostLogged = false
    --[已废弃-待review] self._consumePending = consumeN > 0
    if consumeN <= 0 then
        --[已废弃-待review] self._bonusLevel = 0
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey, 0) --[镜像端兼容] 档位改存NPC黑板
        --XLog.Warning("[天赋树Debug] lv4_2B 窗口开启: consumeN = 0，无层可耗，不触发增伤/清层")
        return
    end

    --每消耗1层提升本次两技能伤害+1%/级 → 总档位 = N × 天赋级
    --[已废弃-待review] self._bonusLevel = consumeN * self._talentLevel
    --[镜像端兼容] 档位写NPC黑板（同步镜像端），结算时双端统一现读
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey, consumeN * talentLevel)
    --XLog.Warning("[天赋树Debug] lv4_2B 窗口开启，消耗颂奏: consumeN =", consumeN, ", bonusLevel =", consumeN * talentLevel, ", talentLevel =", talentLevel)
    --清层标记（角色脚本统一走层数系统清空：属性48清零 + lua计数/档位/UI同步）
    self._proxy:ApplyMagic(self._uuid, self._uuid, TalentSongClearMarkBuff, 1)
    --XLog.Warning("[天赋树Debug] lv4_2B 已寄清层标记 TalentSongClearMarkBuff =", TalentSongClearMarkBuff)
end

-- 8s窗口buff移除（到期/纯挚放完/死亡）→ 换回默认组
function XBuffScript10531209:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= TalentChainWindowBuff then
        return
    end

    --XLog.Warning("[天赋树Debug] lv4_2B 窗口关闭，技能2换回默认组")
    self:RevertChain()
end

-- 动作结束：纯挚放完主动关窗；黄道动作结束吃自带+1层
function XBuffScript10531209:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    --[已废弃-待review] 纯挚关窗改由表侧执行（2026-11-19 CD跳变修复）：动作1053021的0.25s帧事件magic 1053050041
    --（buff 1053050041 Mutex/Cover 同清 105305004|10531265），与CD结算同刻，换组即显示最终CD；
    --lua提前关窗会早于CD结算导致按钮CD跳变。打断（<0.25s）帧事件不触发→窗口自然保留可重放，语义与原isAbort守卫一致
    --if skillId == Skill2ChainId then
    --    if not isAbort then
    --        self._proxy:RemoveBuffByKindAndCount(self._uuid, TalentChainWindowBuff, 0)
    --        --XLog.Warning("[天赋树Debug] lv4_2B 纯挚宣誓放完，主动关窗")
    --    end
    --    return
    --end

    --[已废弃-待review] 吃自带+1层逻辑（2026-10-10 用户定稿删除：唯一清层时机=10531265挂上瞬间）：
    --时序证据：CastActionAfter(被动叠层+1)实际在窗口keyframe(0.05s)之前触发，+1被窗口消耗自然包含，无需单独吃；
    --且After与keyframe的先后受帧率影响不稳定，_consumePending跨cast残留曾导致空放黄道误清层（consumeN=0事故）
    --if skillId == Skill2Id and self._consumePending then
    --    self._consumePending = false
    --    self._proxy:AddTimerTask(EatInherentLayerDelay, function()
    --        XLog.Warning("[天赋树Debug] lv4_2B 黄道恩典自带+1层已入账，吃掉：寄清层标记 TalentSongClearMarkBuff =", TalentSongClearMarkBuff)
    --        self._proxy:ApplyMagic(self._uuid, self._uuid, TalentSongClearMarkBuff, 1)
    --    end)
    --end
end

-- 角色死亡兜底：重置技能组 + 清增伤状态（用户定稿；buff死亡移除若触发了OnNpcRemoveBuffEvent，这里双保险）
function XBuffScript10531209:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcWaitReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)

    if npcUUID ~= self._uuid then
        return
    end

    --XLog.Warning("[天赋树Debug] lv4_2B 角色死亡：重置技能组+清增伤状态")
    self:RevertChain()
    --[已废弃-待review] self._bonusLevel = 0
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey, 0) --[镜像端兼容] 档位改存NPC黑板，死亡清零语义不变
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BORROW_REFUNDED_BLACKBOARD_KEY, 0) --[断线重连兼容] 死亡清空回层进度
    self._consumeN = 0
    self._refunded = 0
    self._consumePending = false
end

-- 黄道恩典/纯挚宣誓伤害结算前：_bonusLevel>0才给上下文增伤（只作用于这两个技能的伤害magic，不影响其他任何伤害）
function XBuffScript10531209:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    --[镜像端Debug] 临时排查镜像端增伤不生效：验证事件到达+uuid懒取结果（联机回归后删）
    if eventArgs and Skill2DamageMagics[eventArgs.Id] then
        XLog.Warning("[镜像端Debug] lv4_2B 事件到达: _uuid =", self._uuid, ", Launcher =", eventArgs.Launcher, ", Id =", eventArgs.Id)
    end

    if not eventArgs or eventArgs.Launcher ~= self._uuid then
        return
    end

    if not Skill2DamageMagics[eventArgs.Id] then
        return
    end

    --[镜像端兼容] 增伤档位从NPC黑板现读（镜像端无本地记档）；>0即增伤开关，语义同原_bonusLevel
    local ok, bonusLevel = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, BorrowBonusBlackboardKey)
    bonusLevel = bonusLevel or 0
    --[镜像端Debug] 临时排查：黑板读取结果（联机回归后删）
    XLog.Warning("[镜像端Debug] lv4_2B 黑板读取: ok =", ok, ", bonusLevel =", bonusLevel)
    if bonusLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BorrowDamageMagic, bonusLevel, eventArgs.ContextId, 1)
    if not self._boostLogged then
        self._boostLogged = true
        --XLog.Warning("[天赋树Debug] lv4_2B 增伤生效: 伤害magicId =", eventArgs.Id, ", bonusLevel =", bonusLevel, "（同cast后续命中不重复打印）")
    end
end

-- 纯挚宣誓每命中一名敌人判定一次：[(2%+1%/级)×N] 概率回复1层颂奏（最高8层）
function XBuffScript10531209:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid then
        return
    end

    if skillActionId ~= Skill2ChainId and not Skill2ChainDamageMagics[magicId] then
        return
    end

    if self._consumeN <= 0 or self._refunded >= MaxRefundPerCast then
        return
    end

    local permyriad = (BaseRefundPermyriad + PerLevelRefundPermyriad * self:GetCurrentTalentLevel()) * self._consumeN
    if self._proxy:Random(1, 10000) > permyriad then
        return
    end

    self._refunded = self._refunded + 1
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, BORROW_REFUNDED_BLACKBOARD_KEY, self._refunded) --[断线重连兼容] 回层进度随NPC快照恢复
    --XLog.Warning("[天赋树Debug] lv4_2B 回层成功: _refunded =", self._refunded, ", permyriad =", permyriad, ", _consumeN =", self._consumeN)
    --回层标记（极昼形态期间角色脚本会丢弃，符合"极昼期间不可累计颂奏"）
    self._proxy:ApplyMagic(self._uuid, self._uuid, TalentSongAddMarkBuff, 1)
end

return XBuffScript10531209
