--v2
local Base = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
-- 闪避横移使用的向量类型；客户端走 Unity，服务端走 HaruMath。
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XChar8514 : FightBase
-- 8504（仿钳宿体-变异）怪物脚本。
-- 战斗逻辑沿用 9903 那一套（仇恨 / 拼刀弹刀 / 破韧 / 连段护盾 / 反击计数），
-- 这里只按 Char_8020.lua 的组织方式做重排与注释补全，行为与旧版保持一致。
-- 生命周期改为重写 ScriptInit(isGainControl)：引擎 __BaseInit 会先调用 InitEventCallBackRegister，
-- 再调用 ScriptInit，所以事件注册里不要依赖下面这些运行变量。
local XChar8514 = XDlcScriptManager.RegCharScript(8514, "XChar8514", Base)

--#region 配置常量
-- ---------- 动作 / 技能 ----------
-- 连段主技能动作，护盾保护（NpcChangeProtector）逻辑挂在它上面。
local COMBO_SKILL_ACTION_ID = 8504001
-- 目标选取技能动作：释放结束后给本次目标补 SKILL_TARGET_MAGIC_ID。
local TARGET_MAGIC_SKILL_ACTION_ID = 8504006
-- 目标标记 Magic（挂在玩家身上，供选目标 / 仇恨表现使用）。
local SKILL_TARGET_MAGIC_ID = 8500349

-- ---------- 连段护盾 ----------
-- 连段过程中护盾被打掉时施加的标记 Magic。
local SHIELD_BREAK_MAGIC_ID = 8500338

-- ---------- 破韧 ----------
-- 破韧扣减通道 Magic：收到它即视为一次破韧扣减。
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 8500334
-- 默认破韧扣减量（重拼刀走这个值）。
local BREAK_GAUGE_DEDUCT_VALUE = 937
-- 轻拼刀 / 被弹刀时的较小破韧扣减量。
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE = 450
-- 破韧后给攻击者 / 自己的通用标记 Magic（8500310，全组共用的顿帧表现）。
local BROKEN_ATTACKER_MAGIC_ID = 8500310
local BROKEN_SELF_MAGIC_ID = 8500310

-- ---------- 破韧：与 8025 对齐的通用破韧标记（通用表 MagicA / BuffA，全组共用） ----------
-- 破韧通知：Magic 100052100 = SetNpcPoiseBreakAtkTarget，给角色侧通告当前"可破韧追击"的目标。
local NORMAL_BREAK_NOTIFY_MAGIC_ID = 1000521
-- 破韧追击中禁用怪物韧性恢复：1000522 暂时注销，仅保留常量便于回滚。
local NORMAL_BREAK_DISABLE_RECOVER_MAGIC_ID = 1000522
-- 破韧标记：该 buff 没有配 Magic，仅作"破韧中"的标记使用。
local NORMAL_BREAK_STATE_MARK_MAGIC_ID = 1000523
-- 通用瘫痪：Magic 100052400 = SetNpcParalysis 1|Stun|0|0|0，让怪物进入 Stun 瘫痪。
-- 注意该 buff 的 Duration = -1（不会自然过期），进入/退出必须显式施加与移除。
local NORMAL_BREAK_PARALYSIS_MAGIC_ID = 1000524

-- ---------- 低血量通用 Buff ----------
-- 血量低于 30% 时给自己添加一次 1000534（BuffA/MagicA 均为通用低血量暴露状态）。
local LOW_HP_BUFF_ID = 1000534
local LOW_HP_BUFF_RATE = 0.3

-- ---------- 弹刀 / 拼刀（通用模块接管开关）----------
-- ★ 本脚本旧的弹刀/拼刀判定逻辑开关：
--   false = 由「通用模块 Buff（8500208 弹刀主控 / 8500209 拼刀主控）」接管（表驱动，推荐）
--   true  = 沿用本文件内的旧逻辑（一键回滚用，旧代码全部保留在下面对应分支里）
local ENABLE_LUA_PARRY = false
-- 模块接管期间的对照日志（排查用，平时关）
local ENABLE_PARRY_LOG = false
-- 弹刀主控模块 Buff Id（Buff_8500208.lua：被弹刀/弹刀成功标记 + 削韧）
local PARRY_MODULE_BUFF_ID = 8500208
-- 拼刀主控模块 Buff Id（Buff_8500209.lua：拼刀轻/重标记 + 削韧）
local WRESTLE_MODULE_BUFF_ID = 8500209

-- ---------- 拼刀 / 弹刀 ----------
-- 弹刀反馈用的发射器与子弹模板。
local COUNTER_MISSILE_LAUNCH_ID = 8500126
local COUNTER_MISSILE_ID = 8500210
-- 弹刀公共顿帧 Magic（当前实验：已关闭，见 _AddCounterTriggerMagic 内注释）。
local COUNTER_SHARED_MAGIC_ID = 8500310
-- 轻拼刀 / 被弹刀时给双方施加的 Magic 列表。
local LIGHT_COUNTER_MAGIC_IDS = {
    8500329,
    8500306,
}
-- 重拼刀时给双方施加的 Magic 列表。
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {
    8500306,
}

-- ---------- 仇恨 ----------
-- 选中最近玩家时使用的仇恨比例 / 仇恨值。
local DEFAULT_THREAT_RATIO = 100
local DEFAULT_THREAT_VALUE = 1000
-- 仇恨目标兜底重试间隔（当前实验：主流程里已暂停轮询）。
local THREAT_TARGET_RETRY_INTERVAL = 0.5
-- 开场上给每个玩家增加的初始仇恨值。
local INITIAL_PLAYER_THREAT_VALUE = 1
-- 仇恨来源 Magic：身上有它才刷新“仇恨目标 Magic”。
local THREAT_TRIGGER_SOURCE_MAGIC_ID = 105257
-- 仇恨目标 Magic：给当前最高仇恨目标施加。
local THREAT_TARGET_MAGIC_ID = 8500349

-- ---------- 反击计数 ----------
-- 反击计数初值 / 触发阈值 / 每次受击增量 / 无受击归零间隔。
local COUNTER_INITIAL_VALUE = 0
local COUNTER_VALUE_THRESHOLD = 100
local COUNTER_VALUE_PER_HIT = 10
local COUNTER_VALUE_RESET_INTERVAL = 1.2
-- 计数满时触发的 Magic。
local COUNTER_TRIGGER_MAGIC_ID = 8500348

-- ---------- 其他一次性表现 ----------
-- FullChain 结算结束时施加的 Magic。
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 8500351
-- 出生动作期间播放一次的表现 Magic。
local BORN_EFFECT_MAGIC_ID = 8500344

-- Guard takeover: 1000528 grants Char_8504 exclusive control of the guard flow.
local GUARD_TAKEOVER_BUFF_ID = 1000528
local GUARD_START_ACTION_ID = 8500000 -- 动作：格挡起手
local GUARD_LOOP_ACTION_ID = 8500001 -- 动作：格挡循环
local GUARD_HIT_ACTION_ID = 8500002 -- 动作：常规格挡受击；注意同号 Buff 8500002 是护盾特效
local GUARD_RED_ACTION_ID = 8500004 -- 动作：红光阶段
local GUARD_PARRY_ACTION_ID = 8500200 -- 动作：窗口命中后的弹刀/受击硬直
local GUARD_BLOCK_BUFF_ID = 8500001 -- Buff：格挡特殊状态
local GUARD_SHIELD_BUFF_ID = 8500002 -- Buff：格挡护盾特效
local GUARD_HIT_EFFECT_BUFF_ID = 8500006 -- Buff：常规格挡每次受击的命中特效
local GUARD_RED_LIGHT_BUFF_ID = 8500015 -- Buff：红光提示特效
local GUARD_WINDOW_MARK_BUFF_ID = 8500010 -- Buff：红光后受击窗口标记
local GUARD_WINDOW_IMMUNE_BUFF_ID = 8500209 -- Buff：受击窗口免伤
-- 弹刀命中的玩家端表现：动作带目标，因此角色会朝向 8504；完整保留旧格挡的首选与后备动作表。
local GUARD_PLAYER_PARRY_ACTION_BY_NPC_ID = { [1052] = 105270, [7009] = 8500213 }
local GUARD_PLAYER_PARRY_ACTION_ID = 8500213
local GUARD_PLAYER_PARRY_FALLBACK_ACTION_BY_NPC_ID = { [1052] = 105270 }
local GUARD_PLAYER_PARRY_FALLBACK_ACTION_ID = 0
local GUARD_PLAYER_PARRY_ACTION_CD = 0.2
-- 旧格挡口径：弹刀成立后锁玩家 1 秒，禁止普攻、闪避、移动等操作；时间到或 Char 回收时恢复。
local GUARD_PLAYER_LOCK_DURATION = 1.0
local GUARD_PLAYER_LOCK_KEYS = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 26, 40, 41, 42, 43 }
local GUARD_DURATION = 8.0
local GUARD_RED_DELAY = 0.4
local GUARD_WINDOW_DURATION = 1.0
local GUARD_ARM_DELAY = 0.5
local GUARD_HIT_REDUCE_TIME = 1.0
local GUARD_HIT_CD = 0.1
local BALL_COLOR_RED = 1
local BALL_STATE_HIGHLIGHT = 3
local BALL_STATE_GRAY = 4
local BALL_SLOT_MAX_COUNT = 6

-- Dodge takeover: 1000527 grants Char_8504 exclusive control of the dodge flow.
local DODGE_TAKEOVER_BUFF_ID = 1000527
local DODGE_START_ACTION_ID = 8500030 -- 动作：闪避起手
local DODGE_LOOP_ACTION_ID = 8500031 -- 动作：闪避循环
local DODGE_BLUE_ACTION_ID = 8500034 -- 动作：蓝光阶段
local DODGE_WINDOW_ACTION_ID = 8500201 -- 动作：蓝光窗口结束/命中后的闪避结果动作
local DODGE_HIT_EFFECT_BUFF_ID = 8500036 -- Buff：普通闪避受击特效（小）
local DODGE_HIT_SHIELD_BUFF_ID = 8500032 -- Buff：普通闪避受击特效（大）
local DODGE_BLUE_LIGHT_BUFF_ID = 8500046 -- Buff：蓝光提示特效
local DODGE_WINDOW_MARK_BUFF_ID = 8500010 -- Buff：蓝光后窗口标记
local DODGE_DURATION = 8.0
local DODGE_BLUE_DELAY = 0.4
local DODGE_WINDOW_DURATION = 1.0
local DODGE_ARM_DELAY = 0.5
local DODGE_HIT_REDUCE_TIME = 1.0
local DODGE_HIT_CD = 0.25
local DODGE_DASH_DISTANCE = 2.5
local BALL_COLOR_BLUE = 2

-- ---------- 霸体接管 ----------
local ARMOR_TAKEOVER_BUFF_ID = 1000542
local ARMOR_START_ACTION_ID = 8500060 -- 动作：霸体起手
local ARMOR_LOOP_ACTION_ID = 8500061 -- 动作：霸体循环
local ARMOR_CLASH_ACTION_ID = 8500064 -- 动作：拼刀成功（重拼刀）
local ARMOR_LOOP_BUFF_ID = 8500061 -- Buff：霸体循环状态
local ARMOR_BODY_EFFECT_BUFF_ID = 8500063 -- Buff：霸体身体特效
local ARMOR_STATE_BUFF_ID = 8500064 -- Buff：霸体状态
local ARMOR_HIT_EFFECT_BUFF_ID = 8500066 -- Buff：霸体受击特效
local ARMOR_HIT_STOP_BUFF_ID = 8500062 -- Buff：霸体受击顿帧
local ARMOR_YELLOW_LIGHT_BUFF_ID = 8500076 -- Buff：黄光提示特效
local ARMOR_WINDOW_MARK_BUFF_ID = 8500010 -- Buff：黄光后拼刀窗口标记
local ARMOR_CLASH_SUCCESS_BUFF_ID = 8500011 -- Buff：拼刀成功标记
local ARMOR_HYPER_COMPUTE_BUFF_ID = 8500453 -- Buff：拼刀成功超算空间
local ARMOR_DURATION, ARMOR_ARM_DELAY, ARMOR_HIT_REDUCE_TIME = 8.0, 0.5, 1.0
local ARMOR_HIT_CD, ARMOR_YELLOW_DELAY, ARMOR_WINDOW_DURATION = 0.1, 0.4, 1.0
local BALL_COLOR_YELLOW = 3

-- ---------- 调试：状态树/动作跳转追踪（内嵌版，不挂 8500009 Buff） ----------
-- 直接复用 Buff_8500009 的追踪思路：Char 自己并行轮询当前动作变化并打印。
-- 注意：当前可靠链路是动作级追踪；若引擎未来把状态树节点进入事件派给 Char，OnStateTreeStateEntered 也会打印节点级追踪。
local STATE_TREE_TRACKER_DEBUG_LOG = true

local STATE_TREE_TRACKER_GUID_NAMES = {
    [850400000] = "Root",
    [850400001] = "Root",
    [850400002] = "Root",
    [850400003] = "死亡",
    [850400004] = "存活",
    [850400005] = "非战斗中",
    [850400006] = "挂机idle",
    [850400007] = "战斗中",
    [850400008] = "被动行为",
    [850400009] = "ODBreak",
    [850400010] = "破韧",
    [850400011] = "受击状态",
    [850400012] = "主动行为",
    [850400025] = "徘徊游荡",
    [850400026] = "霸体",
    [850400027] = "通用闪避状态",
    [850400030] = "闪避",
    [850400031] = "游荡",
    [850400032] = "靠近游荡",
    [850400033] = "技能",
    [850400034] = "近距离技能",
    [850400035] = "挥舞巨钳",
    [850400036] = "冲锋起手-远目标",
    [850400037] = "嘲讽技能组",
    [850400038] = "特殊状态",
    [850400039] = "格挡",
    [850400057] = "处决状态",
    [850400068] = "挥舞巨钳",
    [850400069] = "冲锋起手-远目标",
    [850400070] = "远距离技能",
    [850400071] = "冲锋起手",
    [850400072] = "必杀",
    [850400073] = "大防反起手",
    [850400074] = "连招技能",
    [850400075] = "冲锋中",
    [850400076] = "冲锋下砸",
    [850400094] = "被打断状态",
    [850400095] = "delay过渡",
    [850400096] = "破韧行为",
    [850400097] = "FC时瘫痪",
    [850400098] = "被弹刀动作",
    [850400099] = "状态判定",
    [850400100] = "测试节点",
    [850400101] = "反击",
    [850400102] = "强制施放必杀",
    [850400103] = "被嘲讽",
    [850400104] = "近距离抉择",
    [850400105] = "远距离抉择",
    [850400106] = "冲锋结束",
    [850400107] = "大防反收招",
    [850400108] = "大防反破盾",
}

local function ResolveStateTreeTrackerName(guid)
    local name = STATE_TREE_TRACKER_GUID_NAMES[guid]
    return name ~= nil and name or ("未知(" .. tostring(guid) .. ")")
end

local function StateTreeTrackerLog(...)
    if not STATE_TREE_TRACKER_DEBUG_LOG then
        return
    end
    local count = select("#", ...)
    local parts = {}
    for i = 1, count do
        parts[i] = tostring((select(i, ...)))
    end
    local text = "[8504][状态树] " .. table.concat(parts, " ")
    if XLog and XLog.Warning then
        XLog.Warning(text)
    else
        print(text)
    end
end

local function GuardLog(text)
    if XLog and XLog.Warning then
        XLog.Warning("[8504][GuardTakeover] " .. text)
    else
        print("[8504][GuardTakeover] " .. text)
    end
end

local function DodgeLog(text)
    if XLog and XLog.Warning then
        XLog.Warning("[8504][DodgeTakeover] " .. text)
    else
        print("[8504][DodgeTakeover] " .. text)
    end
end

local function ArmorLog(text)
    if XLog and XLog.Warning then
        XLog.Warning("[8504][ArmorTakeover] " .. text)
    else
        print("[8504][ArmorTakeover] " .. text)
    end
end

local function BreakLog(text)
    if XLog and XLog.Warning then
        XLog.Warning("[8504][Break] " .. text)
    else
        print("[8504][Break] " .. text)
    end
end

-- 破韧事件快照：专门给“Npc破韧前 / Npc恢复韧性后”查状态树跳转用。
-- 打印当前动作、韧性状态、韧性值、破韧标记与瘫痪 Buff，方便确认事件触发时机。
local function BuildBreakEventSnapshot(self, eventName, launcherUUID, targetUUID, magicId)
    local currentActionText = "nil"
    local okAction, hasCurrentAction, currentActionId = pcall(function()
        return self._proxy:TryGetCurrentAction(self._uuid)
    end)
    if okAction and hasCurrentAction then
        currentActionText = tostring(currentActionId)
    elseif not okAction then
        currentActionText = "query_failed"
    end

    local breakGaugeText = "query_failed"
    local okGauge, currentBreakGauge, maxBreakGauge = pcall(function()
        return self._proxy:GetNpcBreakGauge(self._uuid)
    end)
    if okGauge then
        breakGaugeText = tostring(currentBreakGauge) .. "/" .. tostring(maxBreakGauge)
    end

    local breakStateText = "query_failed"
    local okState, breakState = pcall(function()
        return self._proxy:GetNpcBreakState(self._uuid)
    end)
    if okState then
        breakStateText = tostring(breakState)
    end

    local inBrokenText = "query_failed"
    local okInBroken, inBroken = pcall(function()
        return self._proxy:GetNpcInBrokenState(self._uuid)
    end)
    if okInBroken then
        inBrokenText = tostring(inBroken)
    end

    local inBreakText = "query_failed"
    local okInBreak, inBreak = pcall(function()
        return self._proxy:GetNpcInBreakState(self._uuid)
    end)
    if okInBreak then
        inBreakText = tostring(inBreak)
    end

    local markCountText = "query_failed"
    local okMarkCount, markCount = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID)
    end)
    if okMarkCount then
        markCountText = tostring(markCount)
    end

    local paralysisCountText = "query_failed"
    local okParalysisCount, paralysisCount = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID)
    end)
    if okParalysisCount then
        paralysisCountText = tostring(paralysisCount)
    end

    return eventName
        .. "; self=" .. tostring(self._uuid)
        .. "; launcher=" .. tostring(launcherUUID)
        .. "; target=" .. tostring(targetUUID)
        .. "; magic=" .. tostring(magicId)
        .. "; action=" .. currentActionText
        .. "; breakGauge=" .. breakGaugeText
        .. "; breakState=" .. breakStateText
        .. "; inBroken=" .. inBrokenText
        .. "; inBreak=" .. inBreakText
        .. "; buff1000523=" .. markCountText
        .. "; buff1000524=" .. paralysisCountText
end
--#endregion

--#region 阅读导览
-- 折叠建议：平时只展开「主流程」看清调用链，再按模块展开实现。
-- 模块顺序：
--   1) 初始化配置     -> Ctor / InitRuntimeValue
--   2) 主流程         -> ScriptInit / InitEventCallBackRegister / Update / HandleEvent / Terminate
--   3) 仇恨系统       -> _AddInitialPlayerThreat / _EnsureThreatTarget / _UpdateThreatTargetMagic
--   4) 反击计数       -> _ResetCounterValue / _AddCounterValue / _UpdateCounterValue
--   5) 连段护盾       -> _ResetComboSkillState / _UpdateComboSkillState / XNpcChangeProtectorArgs
--   6) 破韧           -> _DeductBreakGauge / OnNpcBrokenAfter / OnNpcAddBuffEvent
--   7) 拼刀 / 弹刀    -> _ApplyCounterMagics / _AddCounterTriggerMagic / OnNpcBeforeTriggerCounter
--   8) 出生与收尾     -> _UpdateBornEffect / OnNpcReviveEvent / OnFullChainHyperComputeEnd
--   9) 通用工具       -> _IsTargetValid
-- 注意：所有 magic / 动作 ID 都提在「配置常量」区，函数体里不要出现裸数字 ID。
--#endregion

--#region 主流程：生命周期 / 事件入口 / 每帧

---@param proxy XDlcCSharpFuncs
function XChar8514:Ctor(proxy)
    Base.Ctor(self, proxy)
    -- 构造期就把运行字段准备好，避免后续任何入口读到 nil。
    self:InitRuntimeValue()
end

-- 初始化入口：引擎 entry 是基类 Init() -> _BaseInit()（内部已调用 InitEventCallBackRegister）-> ScriptInit(false)。
-- 注意 GainControl() 也会再走一次 ScriptInit(true)，因此这里的逻辑要能重复执行。
---@param isGainControl boolean 是否由玩家接管视角时触发
function XChar8514:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 初始化时开启自身1号部位配置组；组内需要关联弱点的Part和骨骼配置。
    -- 最后一个1为全部打开，0为全部关闭，2为按组内配置项的操作执行。
    self._proxy:PartConfigGroupOperateNpcOptimise(self._uuid, 1, 1)


    -- 弹刀 / 拼刀：挂载通用模块（幂等；仅在旧逻辑关闭时挂载）
    self:_MountParryModules()

    -- 仇恨实验：暂停开局选择最近玩家，改为给场上所有玩家各增加 1 点仇恨。
    -- self:_SetNearestPlayerAsThreatTarget()
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        self:_AddInitialPlayerThreat(npcUUID)
    end

    -- 调试：Char 内嵌状态树/动作跳转追踪，不挂 8500009 Buff。
    self:_StartStateTreeTracker()
end

-- 事件注册入口：_BaseInit() 内调用，早于 ScriptInit，因此这里不要依赖运行变量。
function XChar8514:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- Lua任务由引擎向自身UUID派发。
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)

    -- 连段护盾：连段动作期间护盾值变化，用于判断护盾是否被打掉。
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    -- 破韧扣减是通过 Magic 通道触发的，需要在加 Buff 事件里识别。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    -- 破韧完成：给攻击者和自己补标记 Magic。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    -- 破韧开始（对齐 8025）：进入破韧的瞬间施加"破韧通知 / 破韧标记 / 通用瘫痪"。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenBefore)
    -- 韧性恢复开始 / 结束（对齐 8025）：分两步移除破韧期间的标记与瘫痪。
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    -- 技能动作结束：目标选取技能结束时给目标补目标标记 Magic。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    -- 受击开始：驱动反击计数累加。
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    -- FullChain 结算结束：施加一次性表现 Magic。
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    -- 复活：给复活的玩家补初始仇恨。
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    -- 弹刀 / 拼刀判定前：按 Tag 分流轻/重反馈，只监听挂在自己身上的这次判定。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)

    -- 851x：关闭自身韧性条 UI；本组不显示/启用破韧条。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, false)
end

-- 每帧逻辑：出生表现 / 反击计数归零 / 仇恨目标 Magic / 连段护盾状态。
---@param dt number @ delta time
function XChar8514:Update(dt)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self:_UpdateBornEffect()
    self:_UpdateCounterValue(dt)
    self:_UpdateThreatTargetMagic()
    self:_UpdateStateTreeTracker()
    self:_UpdateLowHpBuff()

    self:_UpdateComboSkillState()

    -- 三状态入口：外部 Buff 先让状态树把对应球设为高亮；Char 只在观察到高亮后才启动。
    self:_TryEnterTakeoversByHighlightedBall()

    -- 格挡接管：1000528 存在期间，动作与计时均由 Char 负责。
    self:_UpdateGuardTakeover(dt)
    -- 格挡弹刀命中的角色端输入锁：到 1 秒自动恢复。
    self:_UpdateGuardPlayerOperateLock()
    -- 闪避接管：1000527 存在期间，动作、受击表现、位移与计时均由 Char 负责。
    self:_UpdateDodgeTakeover(dt)
    -- 霸体接管：1000542 存在期间，动作、受击、黄光与拼刀均由 Char 负责。
    self:_UpdateArmorTakeover(dt)

    -- 仇恨实验：暂停每 0.5 秒持续维护仇恨目标。
    -- self._threatTargetRetryTimer = self._threatTargetRetryTimer + dt
    -- if self._threatTargetRetryTimer >= THREAT_TARGET_RETRY_INTERVAL then
    --     self._threatTargetRetryTimer = 0
    --     self:_EnsureThreatTarget()
    -- end
end

-- 状态树无有效目标待机任务：通过正式代理停止自身移动。
---@param npcUUID number
---@param contextId number
---@param eventName string
function XChar8514:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then
        return
    end
    if eventName == "NoTargetStopMove" then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName)
    end
end

-- 世界事件统一入口：基类已按 eventType 分发到各个 OnXxx 回调，这里保留给后续扩展。
---@param eventType number
---@param eventArgs userdata
function XChar8514:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

-- 脚本回收前的收尾：停移动、清战斗目标，避免残留目标影响下一轮。
function XChar8514:Terminate()
    -- 角色销毁时只回收子效果，不主动摘接管锁。
    self:_FinishGuardTakeover("Char terminated", false)
    -- 兜底恢复弹刀命中角色的输入，避免 Char 被回收时角色遗留不可操作。
    self:_ReleaseGuardPlayerOperateLock("Char terminated")
    self:_FinishDodgeTakeover("Char terminated", false)
    self:_FinishArmorTakeover("Char terminated", false)
    self:_TerminateStateTreeTracker()
    Base.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

--#endregion

--#region 初始化配置

-- 观察交互球是否已由状态树置为高亮。对应接管 Buff 仍须存在，它只负责状态树卡点和流程持续锁。
---@param color number
---@return boolean
function XChar8514:_HasHighlightedBall(color)
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(ballIndex, self._uuid)
        end)
        if ok and context ~= nil
            and (tonumber(context.Color) or 0) == color
            and (tonumber(context.State) or 0) == BALL_STATE_HIGHLIGHT then
            return true
        end
    end
    return false
end

-- 三状态的唯一启动判定：Buff 已存在且对应球已被状态树点亮。不会因 Buff 到达事件直接启动。
function XChar8514:_TryEnterTakeoversByHighlightedBall()
    if not self._guardActive
        and self._proxy:CheckBuffByKind(self._uuid, GUARD_TAKEOVER_BUFF_ID)
        and self:_HasHighlightedBall(BALL_COLOR_RED) then
        self:_EnterGuardTakeover()
    end
    if not self._dodgeActive
        and self._proxy:CheckBuffByKind(self._uuid, DODGE_TAKEOVER_BUFF_ID)
        and self:_HasHighlightedBall(BALL_COLOR_BLUE) then
        self:_EnterDodgeTakeover()
    end
    if not self._armorActive
        and self._proxy:CheckBuffByKind(self._uuid, ARMOR_TAKEOVER_BUFF_ID)
        and self:_HasHighlightedBall(BALL_COLOR_YELLOW) then
        self:_EnterArmorTakeover()
    end
end

-- 运行变量初始化：本脚本所有状态字段集中在这里，便于排查与重置。
function XChar8514:InitRuntimeValue()
    -- 仇恨目标维护重试计时（当前实验：轮询已暂停，字段先保留）。
    self._threatTargetRetryTimer = 0
    -- 连段护盾：是否正在释放连段动作 / 本次连段是否出现过护盾。
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
    -- 出生表现是否已播放（保证只播一次）。
    self._bornEffectPlayed = false
    -- 反击计数：初值 / 当前值 / 阈值 / 归零计时。
    self._counterInitialValue = COUNTER_INITIAL_VALUE
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueThreshold = COUNTER_VALUE_THRESHOLD
    self._counterValueResetTimer = 0
    -- 仇恨目标 Magic 状态：是否处于激活窗口 / 本轮是否已施加。
    self._threatTargetMagicActive = false
    self._threatTargetMagicApplied = false
    -- 格挡接管：1000528 进入时初始化，流程结束后全部归零。
    self._guardActive = false
    self._guardStartTime = 0
    self._guardElapsed = 0
    self._guardHitReduceTotal = 0
    self._guardLastHitTime = -9999
    self._guardRedStarted = false
    self._guardRedTime = 0
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardParryCasting = false
    self._guardHitActionCasting = false
    self._guardShieldApplied = false
    self._guardRedBallIndex = 0
    -- 格挡弹刀命中玩家：记录动作重播 CD 与当前输入锁，避免同一拍重复下发或角色残留不可操作。
    self._guardLastPlayerParryUUID = 0
    self._guardLastPlayerParryTime = -9999
    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    -- 闪避接管：1000527 进入时初始化。
    self._dodgeActive = false
    self._dodgeElapsed = 0
    self._dodgeHitReduceTotal = 0
    self._dodgeLastHitTime = -9999
    self._dodgeBlueStarted = false
    self._dodgeBlueTime = 0
    self._dodgeWindowStarted = false
    self._dodgeWindowEnd = 0
    self._dodgeWindowActionCasting = false
    self._dodgeGoLeft = true
    self._dodgeBlueBallIndex = 0
    -- 霸体接管的运行数据。
    self._armorActive = false
    self._armorElapsed = 0
    self._armorHitReduceTotal = 0
    self._armorLastHitTime = -9999
    self._armorYellowStarted = false
    self._armorYellowTime = 0
    self._armorWindowStarted = false
    self._armorWindowEnd = 0
    self._armorClashCasting = false
    self._armorYellowBallIndex = 0
    self._armorLastPlayerClashUUID = 0
    self._armorLastPlayerClashTime = -9999
    -- 调试：状态树/动作跳转追踪（Char 内嵌版）。
    self._stateTreeTrackerActive = false
    self._stateTreeTrackerSeq = 0
    self._stateTreeTrackerPrevId = nil
    self._stateTreeTrackerPrevName = nil
    self._stateTreeTrackerLastActionId = nil
    -- 低血量 Buff：只在首次低于阈值时添加一次，避免每帧重复 AddBuff。
    self._lowHpBuffApplied = false
end

-- 调试：启动 Char 内嵌状态树/动作追踪。ScriptInit 会重复调用，因此这里必须幂等。
-- 低血量通用 Buff：血量低于 30% 时给自己添加 1000534。
function XChar8514:_UpdateLowHpBuff()
    if self._lowHpBuffApplied then
        return
    end

    if self._proxy:IsNpcDead(self._uuid) then
        return
    end

    local hpRate = self._proxy:GetNpcAttribRate(self._uuid, ENpcAttrib.Life) or 1
    if hpRate > LOW_HP_BUFF_RATE then
        return
    end

    if self._proxy:GetBuffCountByKind(self._uuid, LOW_HP_BUFF_ID) <= 0 then
        self._proxy:AddBuff(self._uuid, LOW_HP_BUFF_ID)
    end

    self._lowHpBuffApplied = true
end

function XChar8514:_StartStateTreeTracker()
    if self._stateTreeTrackerActive then
        return
    end
    self._stateTreeTrackerActive = true
    self._stateTreeTrackerSeq = 0
    self._stateTreeTrackerPrevId = nil
    self._stateTreeTrackerPrevName = nil
    self._stateTreeTrackerLastActionId = nil
    StateTreeTrackerLog("挂载(Char内嵌状态树/动作追踪)")
end

-- 调试：状态树每进入一个节点时打印。当前工程主要依赖动作轮询；若引擎派发该回调，节点级日志也会出现。
---@param stateId number @ 节点 id
---@param stateName string @ 节点名称
function XChar8514:OnStateTreeStateEntered(stateId, stateName)
    if Base.OnStateTreeStateEntered then
        Base.OnStateTreeStateEntered(self, stateId, stateName)
    end
    if not self._stateTreeTrackerActive then
        return
    end

    self._stateTreeTrackerSeq = self._stateTreeTrackerSeq + 1
    local fromText = "(起始)"
    if self._stateTreeTrackerPrevId ~= nil then
        fromText = "[" .. tostring(self._stateTreeTrackerPrevId) .. "]" .. tostring(self._stateTreeTrackerPrevName)
    end

    local name = (stateName ~= nil and stateName ~= "") and stateName or ResolveStateTreeTrackerName(stateId)
    local toText = "[" .. tostring(stateId) .. "]" .. tostring(name)
    StateTreeTrackerLog("#" .. tostring(self._stateTreeTrackerSeq), fromText, "→", toText, "t=", string.format("%.3f", self._proxy:GetFightTime()))

    self._stateTreeTrackerPrevId = stateId
    self._stateTreeTrackerPrevName = name
end

-- 调试：每帧比对当前动作，动作变化即打印（直接搬 Buff_8500009 的可靠链路到 Char）。
function XChar8514:_UpdateStateTreeTracker()
    if not self._stateTreeTrackerActive or not STATE_TREE_TRACKER_DEBUG_LOG then
        return
    end

    local actionId = nil
    local actionType = -1
    local ok = pcall(function()
        local _, id, actionTypeValue = self._proxy:TryGetCurrentAction(self._uuid, 0, 0)
        actionId = id
        actionType = actionTypeValue
    end)
    if not ok or actionId == nil then
        return
    end

    if actionId ~= self._stateTreeTrackerLastActionId then
        self._stateTreeTrackerSeq = self._stateTreeTrackerSeq + 1

        local fromText = "(起始)"
        if self._stateTreeTrackerLastActionId ~= nil then
            fromText = "动作" .. tostring(self._stateTreeTrackerLastActionId)
        end

        StateTreeTrackerLog("#" .. tostring(self._stateTreeTrackerSeq), fromText, "→ 动作", tostring(actionId), "(type=" .. tostring(actionType) .. ")", "t=", string.format("%.3f", self._proxy:GetFightTime()))
        self._stateTreeTrackerLastActionId = actionId
    end
end

-- 调试：Char 回收时输出追踪汇总。
function XChar8514:_TerminateStateTreeTracker()
    if not self._stateTreeTrackerActive then
        return
    end
    StateTreeTrackerLog("结束(Terminate) 共记录跳转", self._stateTreeTrackerSeq, "次")
    self._stateTreeTrackerActive = false
end

--#endregion

--#region 格挡接管（1000528 -> Char_8504）

-- 找到现有红球的槽位。不能假定红球始终是第 1 槽：球可能被别的机制删除或重建。
---@return number redBallIndex 0 表示当前没有红球
function XChar8514:_FindRedBallIndex()
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(ballIndex, self._uuid)
        end)
        if ok and context ~= nil then
            local color = tonumber(context.Color) or 0
            if color == BALL_COLOR_RED then
                return tonumber(context.Index) or ballIndex
            end
        end
    end
    return 0
end

-- 设置格挡专用红球。进入时没有红球则补一颗，再把该红球设为目标状态。
---@param state number 3=高亮，4=灰置
function XChar8514:_SetGuardRedBallState(state)
    local redBallIndex = self:_FindRedBallIndex()
    if redBallIndex == 0 and state == BALL_STATE_HIGHLIGHT then
        local ok, err = pcall(function()
            return self._proxy:AddBall(BALL_COLOR_RED, 1, self._uuid)
        end)
        if not ok then
            GuardLog("AddBall red failed: " .. tostring(err))
            return false
        end
        redBallIndex = self:_FindRedBallIndex()
    end

    if redBallIndex == 0 then
        GuardLog("red ball missing; skip state=" .. tostring(state))
        return false
    end

    local ok, result = pcall(function()
        return self._proxy:SetBallSlotState(state, redBallIndex, self._uuid)
    end)
    if not ok or result == false then
        GuardLog("SetBallSlotState failed index=" .. tostring(redBallIndex) .. " state=" .. tostring(state))
        return false
    end

    self._guardRedBallIndex = redBallIndex
    return true
end

-- 封装怪物自身播动作。失败只记日志，避免一个动作问题打断接管锁的清理。
---@param actionId number
---@return boolean
function XChar8514:_CastGuardAction(actionId)
    local ok, result = pcall(function()
        return self._proxy:CastAction(self._uuid, actionId)
    end)
    if not ok or result == false then
        GuardLog("CastAction failed id=" .. tostring(actionId) .. " result=" .. tostring(result))
        return false
    end
    GuardLog("CastAction id=" .. tostring(actionId))
    return true
end

-- 读取玩家模板，选择旧格挡配置的弹刀硬直动作；当前 1052 使用角色已有的 105270。
---@param roleUUID number
---@return number primaryActionId
---@return number fallbackActionId
function XChar8514:_GetGuardPlayerParryActionId(roleUUID)
    local templateIds = {}
    local ok, template = pcall(function()
        return self._proxy:GetNpcTemplate(roleUUID)
    end)
    if ok and template ~= nil then
        for _, fieldName in ipairs({ "BaseNpcId", "Id", "NpcId", "TemplateId", "Kind" }) do
            local gotValue, value = pcall(function()
                return tonumber(template[fieldName])
            end)
            if gotValue and value and value ~= 0 then
                templateIds[#templateIds + 1] = value
            end
        end
    end

    for _, templateId in ipairs(templateIds) do
        local primaryActionId = GUARD_PLAYER_PARRY_ACTION_BY_NPC_ID[templateId] or GUARD_PLAYER_PARRY_ACTION_ID
        local fallbackActionId = GUARD_PLAYER_PARRY_FALLBACK_ACTION_BY_NPC_ID[templateId]
            or GUARD_PLAYER_PARRY_FALLBACK_ACTION_ID
        return primaryActionId, fallbackActionId
    end
    return GUARD_PLAYER_PARRY_ACTION_ID, GUARD_PLAYER_PARRY_FALLBACK_ACTION_ID
end

-- 设置角色操作锁。locked=true 禁用旧格挡定义的 18 个操作键；false 全部恢复。
---@param roleUUID number
---@param locked boolean
function XChar8514:_SetGuardPlayerOperateLock(roleUUID, locked)
    if not roleUUID or roleUUID == 0 then
        return
    end

    local appliedCount = 0
    for _, operationKey in ipairs(GUARD_PLAYER_LOCK_KEYS) do
        local ok = pcall(function()
            return self._proxy:SetLevelButtonOpEnabled(operationKey, roleUUID, not locked)
        end)
        if ok then
            appliedCount = appliedCount + 1
        end
    end
    GuardLog("player operate " .. (locked and "locked" or "released")
        .. "; uuid=" .. tostring(roleUUID)
        .. "; keys=" .. tostring(appliedCount) .. "/" .. tostring(#GUARD_PLAYER_LOCK_KEYS))
end

-- 立即释放当前格挡弹刀造成的角色输入锁；流程结束、超时和 Char 回收都会走这里。
---@param reason string
function XChar8514:_ReleaseGuardPlayerOperateLock(reason)
    local roleUUID = self._guardPlayerLockUUID or 0
    if roleUUID == 0 then
        return
    end

    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    self:_SetGuardPlayerOperateLock(roleUUID, false)
    GuardLog("player lock released: " .. tostring(reason))
end

-- 格挡弹刀命中时，强制命中者播放角色端动作 105270 并朝向 8504；失败时不影响怪物自身 8500200。
---@param roleUUID number
function XChar8514:_ForceGuardPlayerParry(roleUUID)
    if not roleUUID or roleUUID == 0 or roleUUID == self._uuid then
        return
    end
    if not self._proxy:CheckNpc(roleUUID) or self._proxy:IsNpcDead(roleUUID) then
        return
    end

    local isPlayerOk, isPlayer = pcall(function()
        return self._proxy:IsPlayerNpc(roleUUID)
    end)
    if not isPlayerOk or isPlayer == false then
        GuardLog("window attacker is not a player; skip player parry uuid=" .. tostring(roleUUID))
        return
    end

    local now = self._proxy:GetFightTime()
    if roleUUID == self._guardLastPlayerParryUUID
        and now - (self._guardLastPlayerParryTime or -9999) < GUARD_PLAYER_PARRY_ACTION_CD then
        return
    end
    self._guardLastPlayerParryUUID = roleUUID
    self._guardLastPlayerParryTime = now

    local primaryActionId, fallbackActionId = self:_GetGuardPlayerParryActionId(roleUUID)
    local actionIds = {}
    if primaryActionId and primaryActionId ~= 0 then
        actionIds[#actionIds + 1] = primaryActionId
    end
    if fallbackActionId and fallbackActionId ~= 0 and fallbackActionId ~= primaryActionId then
        actionIds[#actionIds + 1] = fallbackActionId
    end

    local actionPlayed = false
    for _, actionId in ipairs(actionIds) do
        -- 【格挡步骤 7：角色端弹刀动作】105270/8500213 是角色受击硬直表现；带 self._uuid 让角色强制朝向怪物。
        local castOk, castResult = pcall(function()
            return self._proxy:CastActionToTarget(roleUUID, actionId, self._uuid)
        end)
        if not castOk or castResult == false then
            castOk, castResult = pcall(function()
                return self._proxy:CastSkillActionToNpcNotCheck(roleUUID, actionId, self._uuid, 0, 0)
            end)
        end
        if castOk and castResult ~= false then
            actionPlayed = true
            GuardLog("player parry action " .. tostring(actionId) .. "; uuid=" .. tostring(roleUUID) .. "; success=true")
            break
        end
    end
    if not actionPlayed then
        GuardLog("player parry action failed or missing; uuid=" .. tostring(roleUUID))
    end

    -- 【格挡步骤 7：角色端不可操作】无论角色动作是否成功插入，都按旧格挡口径锁定输入 1 秒。
    self:_ReleaseGuardPlayerOperateLock("replace previous player lock")
    self:_SetGuardPlayerOperateLock(roleUUID, true)
    self._guardPlayerLockUUID = roleUUID
    self._guardPlayerLockEnd = now + GUARD_PLAYER_LOCK_DURATION
end

-- 每帧检查旧格挡的 1 秒角色操作锁是否到期，到期立即恢复输入。
function XChar8514:_UpdateGuardPlayerOperateLock()
    if (self._guardPlayerLockUUID or 0) == 0 then
        return
    end
    if self._proxy:GetFightTime() >= (self._guardPlayerLockEnd or 0) then
        self:_ReleaseGuardPlayerOperateLock("one-second player lock timeout")
    end
end

-- 受击转向：格挡、闪避、霸体均优先立即朝攻击者转向，失败才退回平滑转向。
function XChar8514:_FaceAttackerImmediately(attackerUUID)
    if not attackerUUID or attackerUUID == 0 or not self._proxy:CheckNpc(attackerUUID) then return end
    local ok, pos = pcall(function() return self._proxy:GetNpcPosition(attackerUUID) end)
    local faced = ok and pos ~= nil and pcall(function() return self._proxy:LookAtPositionImmediately(self._uuid, pos) end)
    if not faced then pcall(function() return self._proxy:SetNpcFaceToNpc(self._uuid, attackerUUID) end) end
end

-- 格挡常规受击：面朝攻击者后，完整迁入旧逻辑的背向后退 0.5 米。
function XChar8514:_MoveGuardBackFromAttacker(attackerUUID)
    local okSelf, selfPos = pcall(function() return self._proxy:GetNpcPosition(self._uuid) end)
    local okAtk, atkPos = pcall(function() return self._proxy:GetNpcPosition(attackerUUID) end)
    if not okSelf or not okAtk or not selfPos or not atkPos then return end
    local dx, dz = selfPos.x - atkPos.x, selfPos.z - atkPos.z
    local length = math.sqrt(dx * dx + dz * dz)
    if length <= 0.05 then return end
    local target = Vector3(selfPos.x + dx / length * 0.5, selfPos.y, selfPos.z + dz / length * 0.5)
    local moved = pcall(function() return self._proxy:SetNpcPosition(self._uuid, target, false) end)
    if moved then pcall(function() return self._proxy:TeleportResetNpcOnGround(self._uuid) end) end
    pcall(function() return self._proxy:NpcStopMove(self._uuid) end)
    pcall(function() return self._proxy:NpcMoveTo(self._uuid, target, ENpcMoveType.Sprint) end)
end

-- 外部给自身加 1000528 后进入。幂等保护避免同一 buff 刷新时重复播起手动作。
function XChar8514:_EnterGuardTakeover()
    if self._guardActive then
        return
    end

    self._guardActive = true
    self._guardStartTime = self._proxy:GetFightTime()
    self._guardElapsed = 0
    self._guardHitReduceTotal = 0
    self._guardLastHitTime = -9999
    self._guardRedStarted = false
    self._guardRedTime = 0
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardParryCasting = false
    self._guardHitActionCasting = false
    self._guardShieldApplied = false
    self._guardRedBallIndex = 0

    -- 【格挡步骤 2：进场条件已满足】红球已由状态树高亮；Char 不补球、不重复设置球状态。
    -- 【格挡步骤 3：起手】怪物自身播 8500000。
    self:_CastGuardAction(GUARD_START_ACTION_ID)
    GuardLog("takeover entered by buff 1000528")
end

-- 格挡收尾：先把红球置灰，再移除接管锁，避免状态树恢复的同帧仍看到高亮红球。
---@param reason string
---@param removeTakeoverBuff boolean
function XChar8514:_FinishGuardTakeover(reason, removeTakeoverBuff)
    if not self._guardActive then
        return
    end

    -- 【格挡步骤 9：收尾】先把红球设为灰置，再移除 1000528 解锁。
    self._guardActive = false
    self._guardParryCasting = false
    self._guardHitActionCasting = false
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    -- 【格挡步骤 9：角色端收尾】弹刀造成的操作锁也在怪物流程结束时立即恢复。
    self:_ReleaseGuardPlayerOperateLock("guard finished: " .. tostring(reason))
    self:_SetGuardRedBallState(BALL_STATE_GRAY)

    -- 新流程不再由旧主控 buff Terminate 清场，Char 侧明确回收短期状态。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_BLOCK_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_SHIELD_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_HIT_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_RED_LIGHT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_WINDOW_MARK_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_WINDOW_IMMUNE_BUFF_ID, 0)

    if removeTakeoverBuff then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_TAKEOVER_BUFF_ID, 0)
    end
    GuardLog("takeover finished: " .. tostring(reason))
end

-- 红光后 1 秒窗口内命中：直接播放 8500200；动作退出后统一收尾。
---@param launcherUUID number
function XChar8514:_OnGuardWindowHit(launcherUUID)
    if not self._guardActive or not self._guardWindowStarted or self._guardParryCasting then
        return
    end

    local now = self._proxy:GetFightTime()
    if now > self._guardWindowEnd then
        return
    end

    self._guardParryCasting = true
    -- 【格挡步骤 7：角色端弹刀】强制命中的玩家播 105270、朝向 8504，并锁操作 1 秒。
    self:_ForceGuardPlayerParry(launcherUUID)
    -- 【格挡步骤 7：怪物端弹刀】播放动作 8500200，不是只加特效。
    self:_CastGuardAction(GUARD_PARRY_ACTION_ID)
    GuardLog("window hit by=" .. tostring(launcherUUID) .. "; play 8500200")
end

-- 每帧推进格挡流程：起手结束由 ExitAction 接 loop；红光、窗口和超时在此处管理。
---@param dt number
function XChar8514:_UpdateGuardTakeover(dt)
    if not self._guardActive then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, GUARD_TAKEOVER_BUFF_ID) then
        self:_FinishGuardTakeover("takeover buff removed externally", false)
        return
    end

    self._guardElapsed = self._guardElapsed + dt
    local now = self._proxy:GetFightTime()

    -- 【格挡步骤 4：常规格挡】进入 0.5 秒后挂护盾；此阶段受击会累计缩短格挡时长。
    if not self._guardShieldApplied and self._guardElapsed >= GUARD_ARM_DELAY then
        self._guardShieldApplied = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_SHIELD_BUFF_ID, 1)
        GuardLog("guard shield applied after arm delay")
    end

    -- 旧 8500000 的口径：8 秒基础时长，每次受击扣 1 秒，到点再进入红光。
    local guardRealTime = GUARD_DURATION - self._guardHitReduceTotal
    -- 【格挡步骤 5：红光】格挡时长到点，播 8500004 并进入红光阶段。
    if not self._guardRedStarted and self._guardElapsed >= guardRealTime then
        self._guardRedStarted = true
        self._guardRedTime = now
        -- 红光初始：播放动作 8500004，并添加 Buff 8500015 的红光提示特效。
        self:_CastGuardAction(GUARD_RED_ACTION_ID)
        self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_RED_LIGHT_BUFF_ID, 1)
        GuardLog("red phase started")
    end

    -- 【格挡步骤 6：受击窗口】红光后 0.4 秒，开启 1 秒窗口。
    if self._guardRedStarted and not self._guardWindowStarted and now >= self._guardRedTime + GUARD_RED_DELAY then
        self._guardWindowStarted = true
        self._guardWindowEnd = now + GUARD_WINDOW_DURATION
        -- 窗口初始：关闭 Buff 8500002 护盾特效，添加 8500010 标记和 8500209 免伤；此处不播动作。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_SHIELD_BUFF_ID, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_WINDOW_MARK_BUFF_ID, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_WINDOW_IMMUNE_BUFF_ID, 1)
        GuardLog("red delay elapsed; one-second hit window opened")
    end

    -- 【格挡步骤 8：窗口超时】一秒内未受击，直接收尾。
    if self._guardWindowStarted and not self._guardParryCasting and now >= self._guardWindowEnd then
        self:_FinishGuardTakeover("one-second window timeout", true)
    end
end

--#endregion


--#region 闪避接管（1000527 -> Char_8504）

-- 找到现有蓝球的槽位；不能假定蓝球固定在第 2 槽。
---@return number blueBallIndex 0 表示当前没有蓝球
function XChar8514:_FindDodgeBlueBallIndex()
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(ballIndex, self._uuid)
        end)
        if ok and context ~= nil and (tonumber(context.Color) or 0) == BALL_COLOR_BLUE then
            return tonumber(context.Index) or ballIndex
        end
    end
    return 0
end

-- 设置闪避专用蓝球。进入时没有蓝球则补一颗，再设目标状态。
---@param state number 3=高亮，4=灰置
function XChar8514:_SetDodgeBlueBallState(state)
    local blueBallIndex = self:_FindDodgeBlueBallIndex()
    if blueBallIndex == 0 and state == BALL_STATE_HIGHLIGHT then
        local ok, result = pcall(function()
            return self._proxy:AddBall(BALL_COLOR_BLUE, 1, self._uuid)
        end)
        if not ok or result == false or result == 0 then
            DodgeLog("AddBall blue failed: " .. tostring(result))
            return false
        end
        blueBallIndex = self:_FindDodgeBlueBallIndex()
    end

    if blueBallIndex == 0 then
        DodgeLog("blue ball missing; skip state=" .. tostring(state))
        return false
    end

    local ok, result = pcall(function()
        return self._proxy:SetBallSlotState(state, blueBallIndex, self._uuid)
    end)
    if not ok or result == false then
        DodgeLog("SetBallSlotState failed index=" .. tostring(blueBallIndex) .. " state=" .. tostring(state))
        return false
    end

    self._dodgeBlueBallIndex = blueBallIndex
    return true
end

-- 闪避专用播动作封装。
---@param actionId number
---@return boolean
function XChar8514:_CastDodgeAction(actionId)
    local ok, result = pcall(function()
        return self._proxy:CastAction(self._uuid, actionId)
    end)
    if not ok or result == false then
        DodgeLog("CastAction failed id=" .. tostring(actionId) .. " result=" .. tostring(result))
        return false
    end
    DodgeLog("CastAction id=" .. tostring(actionId))
    return true
end

-- 【闪避步骤 2：进场】1000527 到达后，高亮蓝球并播放 8500030 起手动作。
function XChar8514:_EnterDodgeTakeover()
    if self._dodgeActive then
        return
    end

    self._dodgeActive = true
    self._dodgeElapsed = 0
    self._dodgeHitReduceTotal = 0
    self._dodgeLastHitTime = -9999
    self._dodgeBlueStarted = false
    self._dodgeBlueTime = 0
    self._dodgeWindowStarted = false
    self._dodgeWindowEnd = 0
    self._dodgeWindowActionCasting = false
    self._dodgeGoLeft = self._proxy:Random(0, 2) == 0
    self._dodgeBlueBallIndex = 0

    -- 【闪避步骤 2：进场条件已满足】蓝球已由状态树高亮；Char 不补球、不重复设置球状态。
    -- 【闪避步骤 2：入场位移】完整迁入旧闪避：按初始左右方向主动侧移 2.5 米。
    self:_DoDodgeEnterDash()
    -- 播放动作 8500030：闪避起手。
    self:_CastDodgeAction(DODGE_START_ACTION_ID)
    DodgeLog("takeover entered by buff 1000527")
end

-- 【闪避步骤 9：收尾】先灰置蓝球，清理闪避子 Buff，最后移除 1000527。
---@param reason string
---@param removeTakeoverBuff boolean
function XChar8514:_FinishDodgeTakeover(reason, removeTakeoverBuff)
    if not self._dodgeActive then
        return
    end

    self._dodgeActive = false
    self._dodgeWindowStarted = false
    self._dodgeWindowActionCasting = false
    self._dodgeWindowEnd = 0
    self:_SetDodgeBlueBallState(BALL_STATE_GRAY)

    -- 清理动作表/受击过程中的闪避状态与表内特效。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_LOOP_ACTION_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_HIT_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_HIT_SHIELD_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_ACTION_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_WINDOW_MARK_BUFF_ID, 0)

    if removeTakeoverBuff then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_TAKEOVER_BUFF_ID, 0)
    end
    DodgeLog("takeover finished: " .. tostring(reason))
end

-- 【闪避步骤 7：结果动作】窗口内命中或窗口超时，都只播放一次 8500201。
---@param reason string
function XChar8514:_PlayDodgeWindowAction(reason)
    if not self._dodgeActive or not self._dodgeWindowStarted or self._dodgeWindowActionCasting then
        return
    end

    self._dodgeWindowActionCasting = true
    -- 播放动作 8500201：无论窗口是否受击，闪避结果动作都必播。
    self:_CastDodgeAction(DODGE_WINDOW_ACTION_ID)
    DodgeLog("play 8500201: " .. tostring(reason))
end

-- 【闪避步骤 2：入场位移】沿自身朝向左右侧移 2.5 米，保留旧闪避的疾跑位移口径。
function XChar8514:_DoDodgeEnterDash()
    local sign = self._dodgeGoLeft and -1 or 1
    self._dodgeGoLeft = not self._dodgeGoLeft
    local okPos, pos = pcall(function() return self._proxy:GetNpcPosition(self._uuid) end)
    local okTarget, target = pcall(function() return self._proxy:TransformPointByActor(self._uuid, Vector3(DODGE_DASH_DISTANCE * sign, 0, 0)) end)
    if not okPos or not okTarget or not pos or not target then return end
    pcall(function() return self._proxy:NpcStopMove(self._uuid) end)
    pcall(function() return self._proxy:NpcMoveTo(self._uuid, Vector3(target.x, pos.y, target.z), ENpcMoveType.Sprint) end)
end

-- 【闪避步骤 4：普通受击】重播 8500036 与 8500032 两个特效，并按自身朝向左右横移 2.5 米。
---@param launcherUUID number
function XChar8514:_OnDodgeRegularHit(launcherUUID)
    local now = self._proxy:GetFightTime()
    if self._dodgeElapsed < DODGE_ARM_DELAY or now - self._dodgeLastHitTime < DODGE_HIT_CD then
        return
    end

    self._dodgeLastHitTime = now
    -- 不播放动作：先卸后加 Buff 8500036（小）与 8500032（大），确保连续受击也会重播表内特效。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_HIT_EFFECT_BUFF_ID, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_HIT_EFFECT_BUFF_ID, 1)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_HIT_SHIELD_BUFF_ID, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_HIT_SHIELD_BUFF_ID, 1)

    local sign = self._dodgeGoLeft and -1 or 1
    self._dodgeGoLeft = not self._dodgeGoLeft
    local okTarget, target = pcall(function()
        return self._proxy:TransformPointByActor(self._uuid, Vector3(DODGE_DASH_DISTANCE * sign, 0, 0))
    end)
    local okPosition, position = pcall(function()
        return self._proxy:GetNpcPosition(self._uuid)
    end)
    if okTarget and okPosition and target ~= nil and position ~= nil then
        -- 位移：按怪物当前朝向换算出的左/右侧目标点闪现，随后贴地校正。
        local moved = pcall(function()
            self._proxy:SetNpcPosition(self._uuid, Vector3(target.x, position.y, target.z), false)
        end)
        if moved then
            pcall(function()
                self._proxy:TeleportResetNpcOnGround(self._uuid)
            end)
        end
    end
    -- 【闪避步骤 4：位移后转向】完整迁入旧闪避：横移结束后重新朝向攻击者。
    self:_FaceAttackerImmediately(launcherUUID)

    self._dodgeHitReduceTotal = self._dodgeHitReduceTotal + DODGE_HIT_REDUCE_TIME
    DodgeLog("regular hit: effects 8500036+8500032; duration reduction=" .. tostring(self._dodgeHitReduceTotal) .. "; launcher=" .. tostring(launcherUUID))
end

-- 每帧推进闪避：8 秒基础时长、受击扣时、蓝光、0.4 秒后窗口、窗口必播 8500201。
---@param dt number
function XChar8514:_UpdateDodgeTakeover(dt)
    if not self._dodgeActive then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, DODGE_TAKEOVER_BUFF_ID) then
        self:_FinishDodgeTakeover("takeover buff removed externally", false)
        return
    end

    self._dodgeElapsed = self._dodgeElapsed + dt
    local now = self._proxy:GetFightTime()
    local dodgeRealTime = DODGE_DURATION - self._dodgeHitReduceTotal

    -- 【闪避步骤 5：蓝光】时长到点，播放动作 8500034，并添加 Buff 8500046 的蓝光提示特效。
    if not self._dodgeBlueStarted and self._dodgeElapsed >= dodgeRealTime then
        self._dodgeBlueStarted = true
        self._dodgeBlueTime = now
        self:_CastDodgeAction(DODGE_BLUE_ACTION_ID)
        self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 1)
        DodgeLog("blue phase started")
    end

    -- 【闪避步骤 6：窗口】蓝光后 0.4 秒，添加 Buff 8500010，开启 1 秒窗口。
    if self._dodgeBlueStarted and not self._dodgeWindowStarted and now >= self._dodgeBlueTime + DODGE_BLUE_DELAY then
        self._dodgeWindowStarted = true
        self._dodgeWindowEnd = now + DODGE_WINDOW_DURATION
        -- 此处不播动作；8500201 在窗口受击时立即播，或未受击时在窗口到点必播。
        self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_WINDOW_MARK_BUFF_ID, 1)
        DodgeLog("blue delay elapsed; one-second result window opened")
    end

    -- 【闪避步骤 8：窗口超时】无论是否受击都必须播 8500201；未受击则到点播放。
    if self._dodgeWindowStarted and not self._dodgeWindowActionCasting and now >= self._dodgeWindowEnd then
        self:_PlayDodgeWindowAction("one-second window timeout")
    end
end

--#endregion

--#region 霸体接管（1000542 -> Char_8504）

function XChar8514:_FindArmorYellowBallIndex()
    for index = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function() return self._proxy:GetBallSlotContext(index, self._uuid) end)
        if ok and context ~= nil and (tonumber(context.Color) or 0) == BALL_COLOR_YELLOW then return tonumber(context.Index) or index end
    end
    return 0
end

function XChar8514:_SetArmorYellowBallState(state)
    local index = self:_FindArmorYellowBallIndex()
    if index == 0 and state == BALL_STATE_HIGHLIGHT then
        local ok = pcall(function() return self._proxy:AddBall(BALL_COLOR_YELLOW, 1, self._uuid) end)
        if not ok then return false end
        index = self:_FindArmorYellowBallIndex()
    end
    if index == 0 then return false end
    local ok, result = pcall(function() return self._proxy:SetBallSlotState(state, index, self._uuid) end)
    if ok and result ~= false then self._armorYellowBallIndex = index; return true end
    return false
end

function XChar8514:_CastArmorAction(actionId)
    local ok, result = pcall(function() return self._proxy:CastAction(self._uuid, actionId) end)
    if not ok or result == false then ArmorLog("CastAction failed id=" .. tostring(actionId)); return false end
    return true
end

-- 旧霸体拼刀角色端：强制拼刀硬直并朝向 8504；不锁输入。
function XChar8514:_ForceArmorPlayerClashAction(roleUUID)
    if not roleUUID or roleUUID == 0 or roleUUID == self._uuid or not self._proxy:CheckNpc(roleUUID) or self._proxy:IsNpcDead(roleUUID) then return end
    local okPlayer, isPlayer = pcall(function() return self._proxy:IsPlayerNpc(roleUUID) end)
    if not okPlayer or isPlayer == false then return end
    local now = self._proxy:GetFightTime()
    if roleUUID == self._armorLastPlayerClashUUID and now - self._armorLastPlayerClashTime < ARMOR_PLAYER_CLASH_ACTION_CD then return end
    self._armorLastPlayerClashUUID, self._armorLastPlayerClashTime = roleUUID, now
    local primary, fallback = ARMOR_PLAYER_CLASH_ACTION_ID, ARMOR_PLAYER_CLASH_FALLBACK_ACTION_ID
    local okT, t = pcall(function() return self._proxy:GetNpcTemplate(roleUUID) end)
    if okT and t ~= nil then
        local okId, id = pcall(function() return tonumber(t.BaseNpcId) or tonumber(t.Id) end)
        if okId and id then primary=ARMOR_PLAYER_CLASH_ACTION_BY_NPC_ID[id] or primary; fallback=ARMOR_PLAYER_CLASH_FALLBACK_BY_NPC_ID[id] or fallback end
    end
    for _, actionId in ipairs({primary, fallback}) do
        if actionId and actionId ~= 0 then
            local ok, ret = pcall(function() return self._proxy:CastActionToTarget(roleUUID, actionId, self._uuid) end)
            if not ok or ret == false then ok, ret=pcall(function() return self._proxy:CastSkillActionToNpcNotCheck(roleUUID, actionId, self._uuid, 0, 0) end) end
            if ok and ret ~= false then return end
        end
    end
end

-- 1000542：高亮黄球，播 8500060；动作表负责 8500061/8500063/8500064 状态与特效。
function XChar8514:_EnterArmorTakeover()
    if self._armorActive then return end
    self._armorActive=true; self._armorElapsed=0; self._armorHitReduceTotal=0; self._armorLastHitTime=-9999
    self._armorYellowStarted=false; self._armorYellowTime=0; self._armorWindowStarted=false; self._armorWindowEnd=0; self._armorClashCasting=false
    -- 【霸体步骤 2：进场条件已满足】黄球已由状态树高亮；Char 不补球、不重复设置球状态。
    self:_CastArmorAction(ARMOR_START_ACTION_ID)
end

function XChar8514:_FinishArmorTakeover(reason, removeTakeoverBuff)
    if not self._armorActive then return end
    self._armorActive=false; self._armorWindowStarted=false; self._armorClashCasting=false; self._armorWindowEnd=0
    self:_SetArmorYellowBallState(BALL_STATE_GRAY)
    for _, id in ipairs({ARMOR_LOOP_BUFF_ID,ARMOR_BODY_EFFECT_BUFF_ID,ARMOR_STATE_BUFF_ID,ARMOR_HIT_EFFECT_BUFF_ID,ARMOR_HIT_STOP_BUFF_ID,ARMOR_YELLOW_LIGHT_BUFF_ID,ARMOR_WINDOW_MARK_BUFF_ID,ARMOR_CLASH_SUCCESS_BUFF_ID}) do self._proxy:RemoveBuffByKindAndCount(self._uuid,id,0) end
    if removeTakeoverBuff then self._proxy:RemoveBuffByKindAndCount(self._uuid,ARMOR_TAKEOVER_BUFF_ID,0) end
    ArmorLog("takeover finished: " .. tostring(reason))
end

-- 霸体普通受击：转向、8500066 命中特效、8500062 顿帧、无位移、每次扣 1 秒。
function XChar8514:_OnArmorRegularHit(launcherUUID)
    local now=self._proxy:GetFightTime()
    if self._armorElapsed<ARMOR_ARM_DELAY or now-self._armorLastHitTime<ARMOR_HIT_CD then return end
    self._armorLastHitTime=now; self:_FaceAttackerImmediately(launcherUUID)
    self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_HIT_EFFECT_BUFF_ID,1)
    self._proxy:RemoveBuffByKindAndCount(self._uuid,ARMOR_HIT_STOP_BUFF_ID,0)
    self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_HIT_STOP_BUFF_ID,1)
    self._armorHitReduceTotal=self._armorHitReduceTotal+ARMOR_HIT_REDUCE_TIME
end

function XChar8514:_RefreshArmorWindowOnHit()
    if not self._armorActive or not self._armorWindowStarted or self._armorClashCasting then return end
    self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_WINDOW_MARK_BUFF_ID,1)
    self._armorWindowEnd=self._proxy:GetFightTime()+ARMOR_WINDOW_DURATION
end

-- 黄光窗口对撞成功：玩家拼刀硬直 + 8500011 + 8500453 + 怪物 8500064。
function XChar8514:_TryArmorClash(triggerUUID,counterUUID)
    if triggerUUID~=self._uuid or not self._armorActive or not self._armorWindowStarted or self._armorClashCasting or self._proxy:GetFightTime()>self._armorWindowEnd then return false end
    self._armorClashCasting=true; self:_ForceArmorPlayerClashAction(counterUUID)
    self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_CLASH_SUCCESS_BUFF_ID,1)
    self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_HYPER_COMPUTE_BUFF_ID,1)
    if not self:_CastArmorAction(ARMOR_CLASH_ACTION_ID) then self:_FinishArmorTakeover("8500064 cast failed",true) end
    return true
end

-- 总时长到点才进黄光；黄光后 0.4 秒开 1 秒拼刀窗口。
function XChar8514:_UpdateArmorTakeover(dt)
    if not self._armorActive then return end
    if not self._proxy:CheckBuffByKind(self._uuid,ARMOR_TAKEOVER_BUFF_ID) then self:_FinishArmorTakeover("takeover buff removed externally",false); return end
    self._armorElapsed=self._armorElapsed+dt
    local now=self._proxy:GetFightTime()
    if not self._armorYellowStarted and self._armorElapsed>=ARMOR_DURATION-self._armorHitReduceTotal then
        self._armorYellowStarted=true; self._armorYellowTime=now
        self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_YELLOW_LIGHT_BUFF_ID,1)
    end
    if self._armorYellowStarted and not self._armorWindowStarted and now>=self._armorYellowTime+ARMOR_YELLOW_DELAY then
        self._armorWindowStarted=true; self._armorWindowEnd=now+ARMOR_WINDOW_DURATION
        self._proxy:ApplyMagic(self._uuid,self._uuid,ARMOR_WINDOW_MARK_BUFF_ID,1)
    end
    if self._armorWindowStarted and not self._armorClashCasting and now>=self._armorWindowEnd then self:_FinishArmorTakeover("one-second clash window timeout",true) end
end

--#endregion

--#region 仇恨系统

-- 给单个玩家补初始仇恨：开局（ScriptInit）与玩家复活（OnNpcReviveEvent）都会调用。
---@param npcUUID number 目标玩家 UUID
function XChar8514:_AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    -- 第 3 个参数是仇恨比例（0 表示不改比例），第 4 个是仇恨值。
    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

-- 选择“最近的合法玩家”作为仇恨目标。
-- 当前实验：ScriptInit 里已暂停调用这个过程，保留代码方便随时切回。
function XChar8514:_SetNearestPlayerAsThreatTarget()
    local nearestTarget = 0
    local nearestDistance = nil
    local playerNpcList = self._proxy:GetPlayerNpcList()

    for _, npcId in pairs(playerNpcList) do
        if self:_IsTargetValid(npcId) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, npcId)
            if not nearestDistance or distance < nearestDistance then
                nearestDistance = distance
                nearestTarget = npcId
            end
        end
    end

    if nearestTarget == 0 then
        return
    end

    self._proxy:AddThreat(self._uuid, nearestTarget, DEFAULT_THREAT_RATIO, DEFAULT_THREAT_VALUE)
    self._proxy:SetMaxThreatValueNpc(self._uuid, nearestTarget)
    self._proxy:SetFightTarget(self._uuid, nearestTarget)
end

-- 仇恨目标兜底链：最高仇恨目标 -> 当前战斗目标 -> 最近玩家。
function XChar8514:_EnsureThreatTarget()
    local maxThreatTarget = 0
    if self._proxy:CheckThreatList(self._uuid) then
        maxThreatTarget = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    if self:_IsTargetValid(maxThreatTarget) then
        self._proxy:SetFightTarget(self._uuid, maxThreatTarget)
        return
    end

    local fightTarget = self._proxy:GetFightTargetId(self._uuid) or 0
    if self:_IsTargetValid(fightTarget) then
        self._proxy:SetMaxThreatValueNpc(self._uuid, fightTarget)
        return
    end

    self:_SetNearestPlayerAsThreatTarget()
end

-- 每帧维护“仇恨目标 Magic”：
-- 1) 身上没有仇恨来源 Magic（105257）时关闭窗口并清标记；
-- 2) 窗口刚开启时允许施加一次；
-- 3) 取当前最高仇恨目标，合法才施加 THREAT_TARGET_MAGIC_ID。
function XChar8514:_UpdateThreatTargetMagic()
    local hasSourceMagic = self._proxy:CheckBuffByKind(self._uuid, THREAT_TRIGGER_SOURCE_MAGIC_ID)
    if not hasSourceMagic then
        self._threatTargetMagicActive = false
        self._threatTargetMagicApplied = false
        return
    end

    if not self._threatTargetMagicActive then
        self._threatTargetMagicActive = true
        self._threatTargetMagicApplied = false
    end

    if self._threatTargetMagicApplied then
        return
    end

    local targetNpcId = 0
    if self._proxy:CheckThreatList(self._uuid) then
        targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    -- 仇恨实验：暂停 Magic 选目标时的仇恨补充。
    -- if not self:_IsTargetValid(targetNpcId) then
    --     self:_EnsureThreatTarget()
    --     if self._proxy:CheckThreatList(self._uuid) then
    --         targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    --     end
    -- end

    if not self:_IsTargetValid(targetNpcId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetNpcId, THREAT_TARGET_MAGIC_ID, 1)
    self._threatTargetMagicApplied = true
end

--#endregion

--#region 反击计数（Counter）

-- 计数归零：把当前值与计时器都复位。
function XChar8514:_ResetCounterValue()
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueResetTimer = 0
end

-- 每次受击累加计数；达到阈值立即触发 COUNTER_TRIGGER_MAGIC_ID 并归零。
function XChar8514:_AddCounterValue()
    self._counterCurrentValue = self._counterCurrentValue + COUNTER_VALUE_PER_HIT
    self._counterValueResetTimer = 0

    if self._counterCurrentValue < self._counterValueThreshold then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, COUNTER_TRIGGER_MAGIC_ID, 1)
    self:_ResetCounterValue()
end

-- 每帧推进归零计时：超过 COUNTER_VALUE_RESET_INTERVAL 没有新受击就清零。
---@param dt number
function XChar8514:_UpdateCounterValue(dt)
    if self._counterCurrentValue == self._counterInitialValue then
        return
    end

    self._counterValueResetTimer = self._counterValueResetTimer + dt
    if self._counterValueResetTimer >= COUNTER_VALUE_RESET_INTERVAL then
        self:_ResetCounterValue()
    end
end

--#endregion

--#region 连段护盾（Combo Protector）

-- 护盾值变化事件：连段动作期间护盾从“有”到“无”即视为护盾被打掉。
function XChar8514:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    -- 不在连段里、当前动作也不是连段动作时，不参与护盾判定。
    if not self._comboSkillCasting and not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        return
    end

    if totalValue > 0 then
        self._comboSkillCasting = true
        self._comboSkillHadProtector = true
        return
    end

    if self._comboSkillHadProtector and totalValue <= 0 then
        self:_OnComboSkillShieldBreak()
    end
end

-- 连段护盾状态复位：退出连段、护盾结算后都要调用，避免残留标记误触发。
function XChar8514:_ResetComboSkillState()
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
end

-- 护盾被打掉：施加护盾破碎标记 Magic，并复位状态。
function XChar8514:_OnComboSkillShieldBreak()
    self._proxy:AddBuff(self._uuid, SHIELD_BREAK_MAGIC_ID)
    self:_ResetComboSkillState()
end

-- 每帧同步连段护盾状态（事件可能漏帧，这里做兜底）：
-- 动作结束后复位；动作中护盾值 > 0 记一次“曾经有护盾”，随后护盾归零即判定破碎。
---@return boolean 是否仍处于受护盾保护的连段动作中
function XChar8514:_UpdateComboSkillState()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        if self._comboSkillCasting then
            self:_ResetComboSkillState()
        end
        return false
    end

    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self:_ResetComboSkillState()
        return false
    end

    self._comboSkillCasting = true

    local protectorValue = self._proxy:GetNpcProtector(self._uuid)
    if protectorValue > 0 then
        self._comboSkillHadProtector = true
    end

    if self._comboSkillHadProtector and protectorValue <= 0 then
        self:_OnComboSkillShieldBreak()
        return false
    end

    return true
end

--#endregion

--#region 破韧（Break Gauge）

-- 破韧扣减：优先使用传入值，未传则用默认扣减量；减到 0 时以 Break 条件清零。
---@param deductValue number|nil
function XChar8514:_DeductBreakGauge(deductValue)
    -- 851x：注销韧性相关逻辑；本组不主动扣减/清零怪物韧性。
    do return end

    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid) or 0
    local resultBreakGauge = currentBreakGauge - (deductValue or BREAK_GAUGE_DEDUCT_VALUE)

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGauge(self._uuid, 0, ENpcBreakStateCondition.Break)
        return
    end

    self._proxy:SetNpcBreakGauge(self._uuid, resultBreakGauge, ENpcBreakStateCondition.Break)
end

-- 破韧开始（对齐 8025 的 OnNormalBrokenBefore）：进入破韧瞬间补"破韧通知 + 禁用韧性恢复 + 破韧标记 + 通用瘫痪"。
-- 说明：8504 继承 XFightBase，基类不会自动施加这组 buff（8025 继承 XHaru20MonsterBase，
-- 它会在 OnNormalBrokenBefore 里自动加前两个），因此这里按 8025 的最终效果显式施加。
function XChar8514:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 851x：注销韧性相关逻辑；本组不参与破韧通知/破韧标记/瘫痪/恢复链。
    do return end
    Base.OnNpcBrokenBefore(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    BreakLog(BuildBreakEventSnapshot(self, "事件：Npc破韧前（EWorldEvent.NpcBrokenBefore / 状态树事件名：Npc破韧前）- 加Buff前", launcherUUID, targetUUID, magicId))

    -- 破韧通知：SetNpcPoiseBreakAtkTarget（角色侧破韧追击用）。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_NOTIFY_MAGIC_ID, 1)
    -- 破韧追击中禁用怪物韧性恢复：和破韧通知 / 通用瘫痪同条件添加。
    -- 1000522 暂时注销：先验证是否因禁用韧性恢复导致 RecoverBrokenAfter 不触发。
    -- self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_DISABLE_RECOVER_MAGIC_ID, 1)
    -- 破韧标记：纯标记，无实际效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID, 1)
    -- 通用瘫痪：SetNpcParalysis 1|Stun|0|0|0（参数与 8025 保持一致，用 0,0,0）。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID, 0, 0, 0)

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    BreakLog("enter broken; currentAction=" .. tostring(hasCurrentAction and currentActionId or "nil")
        .. "; paralysisMagic=" .. tostring(NORMAL_BREAK_PARALYSIS_MAGIC_ID)
        .. " SetNpcParalysis(Stun); launcher=" .. tostring(launcherUUID)
        .. "; triggerMagic=" .. tostring(magicId))
end

-- 韧性恢复开始（对齐 8025 的 OnNormalBrokenRecoverBefore）：先摘破韧标记。
function XChar8514:OnNpcRecoverBrokenBefore(targetUUID)
    -- 851x：注销韧性相关逻辑；本组不参与破韧通知/破韧标记/瘫痪/恢复链。
    do return end
    Base.OnNpcRecoverBrokenBefore(self, targetUUID)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID)
end

-- 韧性恢复结束（对齐 8025 的 OnNormalBrokenRecoverAfter）：再摘破韧通知与通用瘫痪。
function XChar8514:OnNpcRecoverBrokenAfter(targetUUID)
    -- 851x：注销韧性相关逻辑；本组不参与破韧通知/破韧标记/瘫痪/恢复链。
    do return end
    Base.OnNpcRecoverBrokenAfter(self, targetUUID)

    if targetUUID ~= self._uuid then
        return
    end

    BreakLog(BuildBreakEventSnapshot(self, "事件：Npc恢复韧性后（EWorldEvent.NpcRecoverBrokenAfter / 状态树事件名：Npc恢复韧性后）- 移除Buff前", nil, targetUUID, nil))

    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_NOTIFY_MAGIC_ID)
    -- 1000522 暂时注销：进入时未添加，这里也不再移除。
    -- self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_DISABLE_RECOVER_MAGIC_ID)
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID)

    BreakLog(BuildBreakEventSnapshot(self, "事件：Npc恢复韧性后（EWorldEvent.NpcRecoverBrokenAfter / 状态树事件名：Npc恢复韧性后）- 移除Buff后", nil, targetUUID, nil))
end

-- 破韧完成：自己挂破韧标记，并给攻击者挂标记 + 顿帧表现。
function XChar8514:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    -- 851x：注销韧性相关逻辑；本组不参与破韧通知/破韧标记/瘫痪/恢复链。
    do return end
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_SELF_MAGIC_ID, 1)

    if not self:_IsTargetValid(launcherUUID) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, launcherUUID, BROKEN_ATTACKER_MAGIC_ID, 1)
    -- 8500306 为全组共用的顿帧表现（与拼刀共用同一 Magic）。
    self._proxy:ApplyMagic(self._uuid, launcherUUID, 8500306, 1)
end

-- 破韧扣减入口：走加 Buff 事件，buffTableId 或 buffId 命中破韧通道 Magic 时扣一次。
function XChar8514:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    -- 三个接管 Buff 不再是 Char 入口：状态树会先据此点亮红/蓝/黄球，Update 观察到高亮球才启动。
    if buffTableId == GUARD_TAKEOVER_BUFF_ID
        or buffId == GUARD_TAKEOVER_BUFF_ID
        or buffTableId == DODGE_TAKEOVER_BUFF_ID
        or buffId == DODGE_TAKEOVER_BUFF_ID
        or buffTableId == ARMOR_TAKEOVER_BUFF_ID
        or buffId == ARMOR_TAKEOVER_BUFF_ID then
        return
    end

    if buffTableId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID and buffId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID then
        return
    end

    self:_DeductBreakGauge()
end

--#endregion

--#region 拼刀 / 弹刀（Parry / Counter）

-- 挂载弹刀 / 拼刀通用模块（幂等：ScriptInit 会在 GainControl 时重复执行）
-- 逻辑在 Buff 脚本里：Buff_8500208.lua（弹刀）/ Buff_8500209.lua（拼刀）
function XChar8514:_MountParryModules()
    if self._parryModuleMounted then
        return
    end

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._parryModuleMounted = true

    if ENABLE_LUA_PARRY then
        -- 旧逻辑仍在跑时不要挂模块，避免双份削韧/双份标记
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MODULE_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_MODULE_BUFF_ID, 1)
end

-- 给目标批量施加弹刀相关 Magic（先校验目标存活/合法，避免打空气）。
---@param targetNpcUUID number
---@param magicIds table<number, number>
function XChar8514:_ApplyCounterMagics(targetNpcUUID, magicIds)
    if not self._proxy:CheckNpc(targetNpcUUID) then
        return
    end

    for _, magicId in ipairs(magicIds) do
        self._proxy:AddBuff(targetNpcUUID, magicId)
    end
end

-- 弹刀触发主逻辑：
-- 1) 对自己：可选施加顿帧与破韧扣减 Magic，并施加本次拼刀 Magic；
-- 2) 对弹刀者：发射反馈子弹 + 施加拼刀 Magic；
-- 3) 重拼刀额外补镜头表现，并把角色顿帧延后 0.1 秒（等进入弹刀动作后再顿）。
---@param counterNpcUUID number
---@param magicIds table<number, number>
---@param addExtraBreakGaugeMagic boolean
function XChar8514:_AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic)
    if not self._proxy:CheckNpc(counterNpcUUID) then
        return
    end

    if self._proxy:CheckNpc(self._uuid) then
        if addExtraBreakGaugeMagic then
            -- 重弹刀：怪物立即顿帧，角色仍延后0.1秒。
            self._proxy:AddBuff(self._uuid, 8500310)
        end
        self:_ApplyCounterMagics(self._uuid, magicIds)
        if addExtraBreakGaugeMagic then
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
        end
    end

    -- self._proxy:AddBuff(counterNpcUUID, COUNTER_SHARED_MAGIC_ID) -- 试验：关闭弹刀公共顿帧8500310
    self._proxy:LaunchMissile(counterNpcUUID, counterNpcUUID, COUNTER_MISSILE_LAUNCH_ID, COUNTER_MISSILE_ID, 1)
    self:_ApplyCounterMagics(counterNpcUUID, magicIds)
    if addExtraBreakGaugeMagic then
        -- 重弹刀镜头仅作用于弹刀者。
        self._proxy:AddBuff(counterNpcUUID, 8500335)
        self._proxy:AddBuff(counterNpcUUID, 8500336)
        self._proxy:AddBuff(counterNpcUUID, 8500356)
        -- 角色顿帧延后0.1秒，等待进入弹刀动作。
        self._proxy:AddTimerTask(0.1, function()
            if self._proxy:CheckNpc(counterNpcUUID) then
                self._proxy:AddBuff(counterNpcUUID, 8500337)
            end
        end)
    end
end

-- 弹刀 / 拼刀判定前事件：按双方 Tag 分流
--   - 持续拼刀（Sustain）或轻拼刀（Counter_Light）-> 轻反馈：少量破韧 + 轻拼刀 Magic；
--   - 打断型（Interrupt）-> 重反馈：顿帧 + 破韧扣减 + 镜头表现。
function XChar8514:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- 【霸体步骤 7：拼刀对撞】霸体黄光窗口内优先由 Char 消费本次对撞，成功时播 8500064。
    if self:_TryArmorClash(triggerNpcUUID, counterNpcUUID) then
        return
    end

    -- ★ 模块接管：弹刀/拼刀的判定与表现已交给通用模块 Buff（8500208 / 8500209）
    --   这里只留对照日志；若要回滚旧逻辑，把文件顶部 ENABLE_LUA_PARRY 改成 true 即可
    if not ENABLE_LUA_PARRY then
        if ENABLE_PARRY_LOG then
            print(string.format("[8504][模块接管] triggerTag=%s counterTag=%s missileTemplate=%s",
                tostring(triggerTag), tostring(counterTag), tostring(triggerMissileTemplateId)))
        end
        return
    end

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light })
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Interrupt })

    if isSustain or isLightCounter then
        self:_AddCounterTriggerMagic(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS, false)
        self:_DeductBreakGauge(LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE)
        return
    end

    if isInterrupt then
        self:_AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true)
    end
end

--#endregion

--#region 出生 / 复活 / 一次性表现

-- 出生表现：检测到出生动作时施加一次表现 Magic（用标记保证只播一次）。
function XChar8514:_UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1)
end

-- 复活事件：玩家复活时补一次初始仇恨，保证重新进场后仇恨关系还在。
function XChar8514:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not isPlayer then
        return
    end

    self:_AddInitialPlayerThreat(npcUUID)
end

-- 受击开始：只统计打到自己的那次受击，用于反击计数。
function XChar8514:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID ~= self._uuid then
        return
    end

    self:_AddCounterValue()

    if self._guardActive then
        local now = self._proxy:GetFightTime()
        -- 【格挡步骤 7：窗口命中】只要在一秒窗口内受击，即播 8500200。
        if self._guardWindowStarted then
            self:_OnGuardWindowHit(launcherUUID)
            return
        end

        -- 处于常规格挡段时，保留旧主控的「受击特效 + 每次扣 1 秒」口径。
        if self._guardElapsed >= GUARD_ARM_DELAY
            and now - self._guardLastHitTime >= GUARD_HIT_CD
            and not self._guardHitActionCasting then
            self._guardLastHitTime = now
            self._guardHitReduceTotal = self._guardHitReduceTotal + GUARD_HIT_REDUCE_TIME
            -- 【格挡步骤 4：受击转向与后退】面朝攻击者，并背对攻击者后退 0.5 米。
            self:_FaceAttackerImmediately(launcherUUID)
            self:_MoveGuardBackFromAttacker(launcherUUID)
            -- 常规格挡受击：重播 Buff 8500006 表内的命中特效。
            self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_HIT_EFFECT_BUFF_ID, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_HIT_EFFECT_BUFF_ID, 1)
            -- 常规格挡受击：播放动作 8500002；该动作结束后由 ExitAction 回到动作 8500001。
            self._guardHitActionCasting = self:_CastGuardAction(GUARD_HIT_ACTION_ID)
            GuardLog("guard hit: effect 8500006 + action 8500002; accumulated duration reduction=" .. tostring(self._guardHitReduceTotal))
        end
        return
    end

    if self._armorActive then
        if self._armorWindowStarted then
            -- 【霸体步骤 7：窗口内普通受击】旧逻辑只刷新 8500010 并把拼刀窗口续 1 秒。
            self:_RefreshArmorWindowOnHit()
            return
        end
        self:_OnArmorRegularHit(launcherUUID)
        return
    end

    if self._dodgeActive then
        -- 【闪避步骤 7：窗口命中】窗口内受击时立即播放动作 8500201。
        if self._dodgeWindowStarted then
            -- 窗口内也是真实受击：先重播 8500036 + 8500032 并横移，再播放动作 8500201。
            self:_OnDodgeRegularHit(launcherUUID)
            self:_PlayDodgeWindowAction("window hit by=" .. tostring(launcherUUID))
            return
        end

        self:_OnDodgeRegularHit(launcherUUID)
    end
end

-- 格挡接管的动作返回：起手完成后进 loop，弹刀动作完成后收尾。
function XChar8514:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    -- 【格挡动作返回】8500000 起手完成后转 8500001；8500200 完成后收尾。
    if skillActionId == GUARD_START_ACTION_ID and self._guardActive then
        if isAbort then
            self:_FinishGuardTakeover("8500000 aborted", true)
        else
            self:_CastGuardAction(GUARD_LOOP_ACTION_ID)
        end
        return
    end

    if skillActionId == GUARD_PARRY_ACTION_ID and self._guardActive and self._guardParryCasting then
        self:_FinishGuardTakeover("8500200 finished", true)
        return
    end

    -- 【格挡受击动作返回】动作 8500002 结束后，直接回到格挡循环动作 8500001。
    if skillActionId == GUARD_HIT_ACTION_ID and self._guardActive and self._guardHitActionCasting then
        self._guardHitActionCasting = false
        self:_CastGuardAction(GUARD_LOOP_ACTION_ID)
        return
    end

    -- 【闪避动作返回】8500030 起手完成后转 8500031；8500201 完成后收尾。
    if skillActionId == DODGE_START_ACTION_ID and self._dodgeActive then
        if isAbort then
            self:_FinishDodgeTakeover("8500030 aborted", true)
        else
            -- 播放动作 8500031：闪避循环。
            self:_CastDodgeAction(DODGE_LOOP_ACTION_ID)
        end
        return
    end

    if skillActionId == DODGE_WINDOW_ACTION_ID and self._dodgeActive and self._dodgeWindowActionCasting then
        self:_FinishDodgeTakeover("8500201 finished", true)
        return
    end

    -- 【霸体动作返回】8500060 起手完成后转 8500061；8500064 拼刀成功动作结束后收尾。
    if skillActionId == ARMOR_START_ACTION_ID and self._armorActive then
        if isAbort then self:_FinishArmorTakeover("8500060 aborted", true) else self:_CastArmorAction(ARMOR_LOOP_ACTION_ID) end
        return
    end
    if skillActionId == ARMOR_CLASH_ACTION_ID and self._armorActive and self._armorClashCasting then
        self:_FinishArmorTakeover(isAbort and "8500064 aborted" or "8500064 finished", true)
    end
end

-- 技能动作结束：目标选取技能（8504006）结束时，给本次选中的目标补目标标记 Magic。
function XChar8514:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillId ~= TARGET_MAGIC_SKILL_ACTION_ID then
        return
    end

    if targetId ~= nil and targetId ~= 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1)
    end
end

-- FullChain 结算结束：施加一次性表现 Magic。
function XChar8514:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1)
end

--#endregion

--#region 通用工具

-- 目标合法性：存在、未进入濒死/死亡/重生流程。
---@param npcId number
---@return boolean
function XChar8514:_IsTargetValid(npcId)
    if not npcId or npcId == 0 then
        return false
    end

    if not self._proxy:CheckNpc(npcId) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Dying, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Death, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Revive, -1) then
        return false
    end

    return true
end

--#endregion

return XChar8514
