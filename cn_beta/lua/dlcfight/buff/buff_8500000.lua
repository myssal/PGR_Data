--[[
    【脚本用途】
    8500000「格挡」主控 Buff：管理一个持续 8 秒的格挡状态。
    【触发链路】
    状态树使用技能/动作 8500000（0.5s）→ 动作首帧（KeyframeG015 8500000 Key[1] = Magic|8500000）
    施加 Buff 8500000 → 本脚本生效。
    【进入时施加（四个效果）】
    8500001 格挡效果（主效果 NpcBlock → 给 npc 挂 Block 特殊状态，命中才会被判成「格挡」）、
    8500002 格挡护盾、8500003 身体特效、8500004 添加霸体。
    【持续期间（每次「格挡成功」，检测 CD 0.25 秒）】
    触发源：框架的子弹命中事件 OnMissileColliderNpc，且本次命中 result == EMissileCollideNpcResult.Block
    （由引擎在子弹碰撞时判定，比在受击事件里自行判断更准）。
    1. 特效：施加 8500006（格挡护盾受击特效）。
    2. 位移：相对当前位置匀速后退 0.5 米（0.2 秒走完，速度 2.5 米/秒），方向为背对攻击者（水平）。
    3. 有效持续时间 -1 秒（以出生时间为基准，等价于总时长 -1 秒）。
    【霸体打断判定】
    每帧检测当前动作是否仍处于 8500000 / 8500001 / 8500004 三个动作之一：
    - 是（三个动作之间来回切换也算「还在」）→ 格挡保持，继续。
    - 否（跳出这三个动作，含当前没有任何动作）→ 判定霸体被打断
      → 关闭位移、卸载受击特效、并移除主 Buff（本脚本随之结束）。
    【清理口径（Terminate，全部由本脚本自己完成）】
    - 被打断 / 死亡：移除 8500000 / 8500001 / 8500002 / 8500003 / 8500004 / 8500005
    - 正常结束（8 秒到）：移除 8500000 / 8500001 / 8500002（8500003 身体特效保留）
      ※ 8500001 必须移除，否则 Block 特殊状态会残留在怪身上。
    【弹刀/拼刀链路（方案 A：命令角色播动作）】
    1) 状态树播动作 8500004 ⇒ 其帧事件 0s 发射触发子弹 8500212（Tags=6 = Missile.Parry.Trigger.Sustain）；
    2) 玩家攻击/反制盒撞上触发子弹 ⇒ 引擎 XNpc.OnBeCounteredInternal 发 NpcBeforeTriggerCounter（本脚本入口）；
    3) 判定 triggerTag 含 Trigger_Sustain（不打断型拼刀）成立 ⇒ 本脚本：
       a. 命令"对撞的角色"播弹刀/受击硬直动作：CastActionToTarget(角色UUID, 105270, 本怪UUID)；
       b. 给自己施加 8500200（弹刀状态）⇒ 状态树据此播动作 8500200 做怪端表现；
       c. 施加 8500209（免伤兜底）+ SetTriggerCounterContextValue 让这次对撞"成立"。
    4) 引擎多人弹刀（CastMultiParry，方案 B）默认关闭（_engineMultiParryEnabled=false）：
       需要 MultiParryConfig 850301 行 + 角色 CounterConfig 行才可打开。
    【说明】
    - 怪自身不碰动画与动画机（不 CastAction）：受击表现只做「特效 + 位移」。
      ※ 唯一例外：对撞成立时用 CastActionToTarget 命令【玩家角色】播弹刀动作（那是角色端表现，不是怪）。
    - 位移使用 MoveNpc（角色控制器移动），在 Update 中逐帧匀速推进。
    - 本脚本按 BuffKind 移除 Buff，要求表里这组 Buff 的 Kind 等于自身 Id（当前配置满足）。
]]
local Base = require("Buff/BuffBase/XBuffBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
-- ★★ Vector3 不是全局，必须在文件内声明（客户端用 UnityEngine，服务端用 HaruMath）
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3
---@class XBuffScript8500000 : XBuffBase
local XBuffScript8500000 = XDlcScriptManager.RegBuffScript(8500000, "XBuffScript8500000", Base)
-- ★ 调试打印开关：需要看运行日志时置 true（正式可置 false）
local DEBUG_LOG = false
-- ★ 日志输出：⚠️ print 在本工程【不进 Unity 控制台/日志】，运行期排查必须用 XLog
--   （其它兄弟脚本同理，若要日志请统一走这里）
local function LOGW(text)
    if XLog and XLog.Warning then
        XLog.Warning(text)
    else
        print(text)
    end
end
-- ★ 详细日志（噪声类：受击/位移/转向/特效…）—— 受 DEBUG_LOG 开关控制，默认关
local function LOGD(text)
    if not DEBUG_LOG then
        return
    end
    if XLog and XLog.Warning then
        XLog.Warning(text)
    else
        print(text)
    end
end
-- ★ 安全错误日志：XBuffBase 没有 LogError 方法（调用会抛 Lua 异常中断回调），统一用这个
local function LOGERR(text)
    if XLog and XLog.Error then
        XLog.Error(text)
    elseif XLog and XLog.Warning then
        XLog.Warning(text)
    else
        print(text)
    end
end
-- ★ 把 tag 打成可读字符串（兼容 C# List / Lua table）
local function TAGSTR(t)
    if t == nil then
        return "nil"
    end
    if type(t) == "number" or type(t) == "string" then
        return tostring(t)
    end
    local parts = {}
    local ok = pcall(function()
        local n = t.Count or #t or 0
        for i = 0, n - 1 do
            parts[#parts + 1] = tostring(t[i])
        end
    end)
    if ok and #parts > 0 then
        return "[" .. table.concat(parts, ",") .. "]"
    end
    return tostring(t)
end
-- ★ 用标签枚举逐个探测（最直观：能看出这组 tag 到底命中了哪些）
local function TAGPROBE(t)
    if t == nil then
        return "nil"
    end
    local function has(tag)
        if not tag then
            return "?"
        end
        local ok, r = pcall(function() return GameplayTag.CSMatchAnyTag(t, { tag }) end)
        return (ok and r) and "1" or "0"
    end
    return string.format(
        "Interrupt=%s Sustain=%s MultiInteract=%s | Heavy=%s Light=%s Medium=%s Precise=%s Normal=%s",
        has(EGameplayTag.Missile_Parry_Trigger_Interrupt),
        has(EGameplayTag.Missile_Parry_Trigger_Sustain),
        has(EGameplayTag.Missile_Parry_Trigger_MultiInteract),
        has(EGameplayTag.Missile_Parry_Counter_Heavy),
        has(EGameplayTag.Missile_Parry_Counter_Light),
        has(EGameplayTag.Missile_Parry_Counter_Medium),
        has(EGameplayTag.Missile_Parry_Counter_Block_Precise),
        has(EGameplayTag.Missile_Parry_Counter_Block_Normal))
end
-- 格挡体系内的动作：状态树的三个阶段（进入 8500000 → 格挡loop 8500001 → 格挡结束 8500004）
-- 在这三个动作之间来回切换都算「霸体未被打断」
local GUARD_ACTION_IDS = { 8500000, 8500001, 8500004 }
function XBuffScript8500000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- ★ lua 加载确认（只留这一条；噪声日志已改走 LOGD 受 DEBUG_LOG 控制）
    LOGW("[8500000][格挡] ScriptInit OK isGainControl=" .. tostring(isGainControl))
    -- ★★【关键校验】把标签枚举的数值打出来（应为 Interrupt=5 Sustain=6 MultiInteract=7 Heavy=8 Light=9 Medium=10）
    LOGW(string.format("[8500000][弹刀诊断] 标签枚举值: Interrupt=%s Sustain=%s MultiInteract=%s | Heavy=%s Light=%s Medium=%s | Precise=%s Normal=%s",
        tostring(EGameplayTag.Missile_Parry_Trigger_Interrupt),
        tostring(EGameplayTag.Missile_Parry_Trigger_Sustain),
        tostring(EGameplayTag.Missile_Parry_Trigger_MultiInteract),
        tostring(EGameplayTag.Missile_Parry_Counter_Heavy),
        tostring(EGameplayTag.Missile_Parry_Counter_Light),
        tostring(EGameplayTag.Missile_Parry_Counter_Medium),
        tostring(EGameplayTag.Missile_Parry_Counter_Block_Precise),
        tostring(EGameplayTag.Missile_Parry_Counter_Block_Normal)))
    ------------配置------------
    -- 主控 Buff（本脚本挂载的那个）
    self._mainBuffId = 8500000
    -- 进入状态时施加的效果（三个特效都由表格承载，lua 只负责「加 buff id」）
    self._stateBuffIds = {
        8500001, -- 格挡效果（主效果 NpcBlock → Block 特殊状态）
        -- ★ 8500002（护盾特效）不再进状态由 lua 直接加：改为【开始 1 秒后】施加（见 Update）
        -- ★ 8500003（身体特效）改由【动作表】加，lua 不再加
        8500004, -- 添加霸体
    }
    -- 受击表现
    self._hitEffectBuffId = 8500006 -- 受击特效
    self._hitCd = 0.1 -- ★ 受击检测 CD（秒）：本次口径改为 0.1
    self._startTime = -1     -- ★ 进入时刻（用于“开始 1 秒后才生效”）
    self._armed = false      -- ★ 是否已过 1 秒（未过 ⇒ 不加护盾、不做受击反馈）
    -- ★★ 计时器模型（不动 buff 真实时长，纯 lua 记账）
    self._presetTime = 8.0   -- A：预设时间
    self._redTime = 0.0      -- 红光(8500015)添加时刻
    self._windowActive = false -- 是否已关闭受击效果逻辑（红光开始即置 true）
    self._shieldRecycled = false -- ★ 护盾 8500002 是否已回收（红光后 0.4s 回收）
        self._dbgDumped = false -- ★ 首帧复查标记
    self._windowEnd = 0.0    -- 1 秒窗口结束时刻
    self._sent8500011 = false
    self._timeLeft   = 8.0   -- B：倒计时（lua 启动即开始，每帧 -dt，8→0）
    self._realTime   = 8.0   -- C：实际持续时间（每次受击 -1）
    self._cutPerHit  = 1.0   -- 每次受击扣减量（1 秒）
    self._cutTotal   = 0.0   -- C 被减去的总和（= 受击次数 × 1s）
    self._preParry   = false -- 是否进入“预备弹刀状态”
    self._preParryEnd = 0.0  -- 预备弹刀结束时刻（进入时 = now + _cutTotal）
    self._ended8500011 = false
    -- （_noBreakUntil 已删除：打断判定已停用，以闪避为准）
    self._recoilTotal = 0.5 -- 后退总距离（米）
    self._recoilSpeed = 2.5 -- 匀速速度：0.5 米 / 0.2 秒
    self._hitReduceTime = 1.0 -- ★ 每次受击扣 1 秒（本口径；不再改 buff 真实时长，纯 lua 计时）
    -- ★ 弹刀（多人弹刀 MultiParry）配置
    self._enableInteract = true -- 总开关：若 CastMultiParry 未绑定给 lua，置 false 即可整体关闭
    -- ★ 弹刀流程（全部用 85002xx 系列，不引用其它系列 id）
    self._parryCfgId = 850301 -- MultiParryConfig 里弹刀配置行（Id=850301；⚠️ 表里必须先有该行，否则 CastMultiParry 失败）
    self._parryStateBuffId = 8500200 -- 弹刀状态（空 buff；状态树据此播动作 8500200）
    self._windowImmuneBuffId = 8500209 -- 弹刀窗口免伤（AddNpcState 28，1 秒）
    -- ★ 进入弹刀状态的触发方式：
    --   true  = 由「双方子弹对撞」触发（NpcBeforeTriggerCounter + Trigger_Sustain）★ 官方做法（参考 Char_8020）
    --   false = 由「格挡窗口内受击」触发（旧口径，仅作兜底）
    self._enableHitTrigger = false
    -- ★★【调试开关】把"每一次"子弹对撞事件（不管标签是否匹配）都打出来 —— 排查"到底有没有触发"
    --   true = 打印所有对撞（测试期建议开）；false = 安静
    self._debugAllCounter = true
    -- ★★【弹刀链路诊断】进入预备弹刀后，每 0.5 秒打一次快照（定位卡在哪一步）
    self._dbgSnapshot = true
    self._dbgSnapTime = 0.0
    -- ★ 对撞判定成立时，是否用 SetTriggerCounterContextValue 改写这次弹刀是否成功
    self._applyCounterContext = true
    -- ★★【方案 A｜角色端弹刀动作】检测到"同标签子弹对撞"后，由本脚本【命令对撞的角色】播一条
    --     "弹刀 / 受击硬直"动作（1s 级、不可操作），实现"角色进入弹刀状态"。
    --     原理：self._proxy:CastActionToTarget(角色UUID, 动作Id, 本怪UUID) —— 引擎内部走 RPC
    --     （XSkillActionComponent.CastSkillActionToNpc ⇒ HandleCastSkill），主机端命令远端玩家同样有效。
    --     ⚠️ 前提：动作 Id 必须在【该角色模板的 SkillId 列表】里（XSkillActionComponent.Init 只注册模板 SkillId），
    --        所以这里只用"角色已有的动作"，不要填我们自己新编的 85002xx。
    self._charParryActionEnabled = true -- 总开关
    -- ★ 首选：我们自己在 G020 写的动作（「动作」页 8500213，Animation=Hit4，1.0 秒）
    --   ⚠️ 前提：该 id 必须在该角色模板的 SkillId 列表里，否则角色播不出来 ⇒ 会自动走下面的后备动作
    self._charParryActionByNpcId = {    -- 角色模板 Id → 首选动作 Id
        [1052] = 105270,                -- 七实：官方 CounterConfig.MultiParryActionID（角色已有）
        [7009] = 8500213,
    }
    self._charParryActionId = 8500213     -- 角色不在上表/取不到角色Id时的默认动作（= 我们自建的动作）
    -- ★ 后备：角色自己已有的动作（保证"哪怕自建动作没生效，角色也有弹刀表现"）
    self._charFallbackActionByNpcId = { -- 角色模板 Id → 后备动作 Id
        [1052] = 105270,                -- 七实：Attack201，1.5s，SkillPriority=55（官方 CounterConfig.MultiParryActionID）
    }
    self._charFallbackActionId = 0      -- 角色不在上表时的后备动作（0 = 不用后备）
    self._charParryActionNotCheckFallback = true -- 首选失败时，用 CastSkillActionToNpcNotCheck 再试一次
    self._charParryActionCd = 0.2       -- 同一角色的重播 CD（防同拍重复触发）
    self._lastCharActionUUID = 0        -- 上次下发的角色
    self._lastCharActionTime = -9999    -- 上次下发的时刻
    -- ★★【角色锁操作】弹刀成立时禁用角色操作键 = "不可操作"的受击硬直；到时自动恢复
    self._charLockEnabled = true
    self._charLockTime = 1.0            -- 锁定时长（对齐动作 8500213 的 CastTime）
    self._charLockKeys = {              -- ENpcOperationKey：普攻/闪避/跳跃/Ex/技能球/锁定/道具/互动/猎矛/移动
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 26, 40, 41, 42, 43,
    }
    self._charLockUUID = 0              -- 当前被锁的角色
    self._charLockEnd = 0.0             -- 解锁时刻
    -- ★ 弹刀状态保持时长（秒）：进入弹刀状态时，把「1 秒窗口结束」时间往后推这么久，
    --   保证状态树有足够时间播完 8500200 的弹刀动作（对齐角色端动作时长：105270 = 1.5s）
    self._parryStateHoldTime = 1.5
    self._parryStateEnd = 0.0           -- 弹刀状态到期时刻（0 = 当前没有弹刀状态）
    -- ★ 兜底开关：正常由状态树播动作 8500200（状态「格挡弹刀」：存在Buff 8500200 ⇒ 自己向目标放技能 8500200）。
    --   若因状态机不在该父状态下而没播出来，可把这里置 true，由 lua 直接播（⚠️ 会与状态树重复播，平时保持 false）
    self._selfCastParryAction = false
    self._selfCastParryActionId = 8500200
    -- ★★【方案 B｜引擎多人弹刀】默认关闭：需要 MultiParryConfig 里有 850301 行（表未就绪时会报错+发 Fail 事件）
    self._engineMultiParryEnabled = false
    self._interactDelay = 2.0 -- 持续格挡满 2 秒后发起弹刀
    self._interactDone = false -- 本次格挡是否已发起过弹刀
    self._interactStartTime = -1 -- 进入格挡的时间（首次 Update 时记录）
    self._lastAttackerUUID = 0 -- 最近一次格挡的发起者（= 玩家），作为弹刀目标
    -- 被打断或死亡时的清理集合：8500000 / 8500001 / 8500002 / 8500003 / 8500004 / 8500005
    self._breakRemoveBuffIds = {
        8500000,
        8500001, -- 必须移除，否则 Block 特殊状态会残留（8500001 结束时框架会自动摘掉 Block）
        8500002,
        8500003,
        8500004,
        8500005,
    }
    -- 正常结束时的清理集合：8500000 / 8500001 / 8500002
    self._normalRemoveBuffIds = {
        8500000,
        8500001,
        8500002,
    }
    ------------运行数据------------
    -- 是否已判定霸体被打断（打断后只走打断清理，避免重复结算）
    self._isBroken = false
    -- 上次受击处理时间（用于 0.25 秒受击 CD）
    self._lastHitTime = -9999
    -- ★ 扣时统计（调试打印用）：进入时间 / 累计扣减时长 / 表里基础时长（用于推算剩余）
    self._bornTime = -1 -- 首次 Update 时记录（= 进入格挡的时间）
    self._totalReduceTime = 0 -- 累计被扣掉的时长（秒）
    self._baseDuration = 8.0 -- ★ 持续时间 8 秒（本次口径）
    -- （时间模型已回滚：不再使用 plannedTime/newTime）
    -- 剩余后退距离与方向（单位向量，只取水平方向）
    self._recoilLeft = 0
    self._recoilDirX = 0
    self._recoilDirZ = 0
    ------------执行------------
    -- 控制权接管时，已有 Buff 会随 Npc 状态同步，不重复施加组合状态。
    if not isGainControl then
        for _, buffId in ipairs(self._stateBuffIds) do
            local okA = pcall(function() self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1) end)
                LOGD(string.format("[8500000][格挡] 进入施加 buff %d ok=%s", buffId, tostring(okA)))
        end
    end
    -- ★ 首次进入格挡时，挂上「状态树节点追踪」8500009（只加一次：不存在才加）
    --   ⚠️ 全部用 pcall 包住：接口未导出给 lua 时只报错，绝不影响怪物创建
    local hasTracker = false
    local okQuery = pcall(function()
        hasTracker = self._proxy:GetBuffCountByKind(self._uuid, 8500009) > 0
    end)
    if not okQuery then
        LOGERR("8500000 查询 8500009 失败（GetBuffCountByKind 可能未绑定给 lua）")
    end
    if not hasTracker then
        local okApply = pcall(function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500009, 1)
        end)
        if okApply then
            self:DBG("已挂上状态树节点追踪 8500009（首次）")
        else
            LOGERR("8500000 施加 8500009 失败")
        end
    end
end
-- 监听「子弹命中」事件（框架全局派发），只在本次命中被判定为「格挡」时做受击反馈。
-- 说明：格挡的判定由框架在子弹碰撞时完成（Block 特殊状态来自 8500001 的主效果 NpcBlock），
--       比在 OnNpcBeHitBegin 里自己猜状态更准；事件里 result 为 EMissileCollideNpcResult。
function XBuffScript8500000:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- ★ 与闪避一致：只保留 3081 为主触发；8003 不再注册（如需回退取消注释）
    -- self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)   -- 兜底（与闪避一致）
    -- ★ 双方子弹对撞（弹刀/拼刀判定）⇒ 进入弹刀状态（参考 Char_8020 的注册方式）
    local okReg, errReg = pcall(function()
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    end)
    if okReg then
        LOGW("[8500000][弹刀诊断] ★已注册对撞监听 NpcBeforeTriggerCounter(byTarget)")
    else
        LOGERR("[8500000][弹刀诊断] ✗注册对撞监听失败: " .. tostring(errReg))
    end
    -- ★ 受击开始事件（3081）：免伤(28)/0 伤害时【只有这个会发】—— 受击特效挂这里
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    -- ★ 出伤事件：受击特效改由此事件驱动（与伤害结算 / 跳字同点）
    -- self._proxy:RegisterEvent(EWorldEvent.NpcDamage)   -- 与闪避一致：不再注册
end
---@param contextId number @ 伤害上下文 Id
---@param missileUUID number @ 子弹 UUID
---@param launcherNpcUUID number @ 发起者 Npc UUID
---@param targetNpcUUID number @ 目标 Npc UUID（自己）
---@param result EMissileCollideNpcResult @ 命中结果（Normal=0 / Dodge=1 / Block=2）
---@param type number @ 格挡窗口类型
function XBuffScript8500000:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    -- ★ 排查用醒目标记：任何一次「命中事件」到达都打印一次（含是否打到自己 / result）
    LOGW(string.format(
        "[8500000][格挡] 受击受击受击 事件到达 target=%s 自己=%s result=%s(0=N/1=D/2=B) type=%s launcher=%s",
        tostring(targetNpcUUID), tostring(self._uuid), tostring(result), tostring(type), tostring(launcherNpcUUID)
    ))
    -- ★ 调试：打到自己的**所有**命中都打一条（result: 0=Normal / 1=Dodge / 2=Block）
    --   用途：区分"玩家没打"还是"Block 判定没生效"
    if DEBUG_LOG and targetNpcUUID == self._uuid then
        local inGuard = self:IsInGuardActions()
        local actionId = -1
        local ok, cur = pcall(function()
            local _, id = self._proxy:TryGetCurrentAction(self._uuid, 0, 0)
            return id
        end)
        if ok and cur then
            actionId = cur
        end
        LOGW(string.format(
            "[8500000][格挡] 受击状态检查 result=%s (0=Normal/1=Dodge/2=Block) type=%s 仍在格挡状态=%s 当前动作=%s 已发起弹刀=%s launcher=%s",
            tostring(result),
            tostring(type),
            tostring(inGuard),
            tostring(actionId),
            tostring(self._interactDone),
            tostring(launcherNpcUUID)
        ))
    end
    -- 全局事件：先过滤「打到自己」且「判定为格挡」，再做后续校验
    if targetNpcUUID ~= self._uuid or result ~= EMissileCollideNpcResult.Block then
        return
    end
    -- ★ 记录最近一次「被弹」的发起者（玩家）：作为弹刀的目标
    self._lastAttackerUUID = launcherNpcUUID
    -- ★ 受击时：把自身朝向改为「朝向攻击目标」（面朝攻击者，不播转身动作）
    local okFace = pcall(function()
        self._proxy:SetNpcFaceToNpc(self._uuid, self._lastAttackerUUID)
    end)
    if not okFace then
        LOGERR("8500000 受击转向失败（SetNpcFaceToNpc 可能未绑定给 lua）")
    else
        self:DBG("受击转向：面朝攻击者", self._lastAttackerUUID)
    end
    if self._isBroken
        or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 受击 CD（0.25 秒）：同一时间窗口内只处理一次。
    local now = self._proxy:GetFightTime()
    if now - self._lastHitTime < self._hitCd then
        return
    end
    self._lastHitTime = now
    -- ① 受击特效：已改由 OnNpcDamageEvent（EWorldEvent.NpcDamage）驱动，见本文件下方
    -- ② 位移：后退 0.5 米，方向为「背对攻击者」的水平方向，由 Update 逐帧匀速推进。
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local launcherPos = self._proxy:GetNpcPosition(launcherNpcUUID)
    if selfPos and launcherPos then
        local dx = selfPos.x - launcherPos.x
        local dz = selfPos.z - launcherPos.z
        local len = math.sqrt(dx * dx + dz * dz)
        -- 双方位置过近（< 5cm）时不位移，避免方向抖动。
        if len > 0.05 then
            self._recoilDirX = dx / len
            self._recoilDirZ = dz / len
            self._recoilLeft = (self._recoilTotal or 0.5)
        end
    end
    -- ③ 有效持续时间 -1 秒（以出生时间为基准，等价于总时长 -1 秒）。
    self._proxy:ChangeBuffTimeByTemplateId(
        self._mainBuffId,
        -self._hitReduceTime,
        EBuffModifyType.Value,
        EBuffValueRefType.BornTime
    )
    -- ★ 弹刀：格挡期间受到攻击 → 对「最近攻击自己的玩家」发起多人弹刀（每次格挡只发起一次）
    self:TryStartMultiParry()
    -- ★ 扣时统计 + 打印：本次扣了多少 / 累计扣了多少 / 推算剩余 / 是否仍在格挡状态
    self._totalReduceTime = self._totalReduceTime + self._hitReduceTime
    self:LogHitStateCheck("受击")
end
-- ★ 受击特效播放点：挂在「出伤事件」上（与伤害结算 / 跳字同点）
-- ★ 受击开始事件（3081）回调：免伤(28) 或 0 伤害时【只有这个会发】，受击特效挂这里
-- ★ 兜底事件（3038，与闪避一致）：转调 3081 的处理体（共用 0.25 秒限频，避免双播）
function XBuffScript8500000:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if sourceUUID ~= self._uuid then
        return
    end
    -- ★ 与闪避一致：这里是“受击处理体本体”（3081 只做转发）
    Base.OnNpcBeHitBegin(self, attackerUUID, self._uuid, dodgeType)
    LOGD(string.format("[8500000][格挡] 受击开始事件 target=%s 自己=%s launcher=%s dodgeType=%s", tostring(self._uuid), tostring(self._uuid), tostring(attackerUUID), tostring(dodgeType)))
    if self._uuid ~= self._uuid or self._isBroken then
        return
    end
    -- ★ 已进入 1 秒窗口（红光后 0.4s）：关闭受击效果逻辑；受击只加 8500010 并重置窗口
    -- ★★ 已发过 8500011（技能已结束）⇒ 之后受击【不再跑任何受击表现】（特效/位移/转向/扣时都不跑）
    if self._sent8500011 then
        return
    end
    -- ★ 开始后 0.5 秒内：不做任何受击反馈
    if not self._armed then
        return
    end
    if self._windowActive then
        if self._enableHitTrigger then
            -- 旧口径：受击即进弹刀状态（默认关闭）
            self:EnterParryState(self._lastAttackerUUID, nil)
        else
            -- 默认口径：进入弹刀状态由「子弹对撞」触发（见 OnNpcBeforeTriggerCounter）；这里只续免伤
            self:ApplyMagicLocal(self._windowImmuneBuffId)
        end
        self._windowEnd = self._proxy:GetFightTime() + 1.0   -- 窗口内受击：重置 1 秒窗口
        LOGW("[8500000][格挡] 窗口内受击 → 续窗口（弹刀状态由子弹对撞触发）")
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 与出伤事件共用同一限频（0.25 秒），避免同一拍播两次
    local now = self._proxy:GetFightTime()
    if now - self._lastHitTime < self._hitCd then
        return
    end
    self._lastHitTime = now
    if attackerUUID ~= nil and attackerUUID ~= 0 then
        self._lastAttackerUUID = attackerUUID
    end
    -- ① 强制转向（与闪避一致）：必须朝【目标】—— 优先索敌目标，取不到再退回最近攻击者
    local faceTarget = nil
    local okSearch, searchTarget = pcall(function()
        return self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    end)
    if okSearch and searchTarget ~= nil and searchTarget ~= 0 then
        faceTarget = searchTarget
    else
        faceTarget = self._lastAttackerUUID
    end
    if faceTarget ~= nil and faceTarget ~= 0 then
        local okPos, targetPos = pcall(function() return self._proxy:GetNpcPosition(faceTarget) end)
        if okPos and targetPos then
            local okImm = pcall(function() self._proxy:LookAtPositionImmediately(self._uuid, targetPos) end)
            if not okImm then
                pcall(function() self._proxy:SetNpcFaceToNpc(self._uuid, faceTarget) end)
            end
        end
    end
    -- ② 受击特效：先卸再上（保证每次重播）
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitEffectBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitEffectBuffId, 1)
    LOGD("[8500000][格挡] 受击特效受击特效受击特效 已施加 8500006（受击开始事件 3081 驱动）")
    -- ③ 后退 0.5 米：背对攻击者，一次性下发命令移动（NpcMoveTo，由移动组件执行）
    local selfPos2 = self._proxy:GetNpcPosition(self._uuid)
    local atkPos = nil
    if self._lastAttackerUUID ~= nil and self._lastAttackerUUID ~= 0 then
        local okA, pA = pcall(function() return self._proxy:GetNpcPosition(self._lastAttackerUUID) end)
        if okA then
            atkPos = pA
        end
    end
    if selfPos2 and atkPos then
        local dx = selfPos2.x - atkPos.x
        local dz = selfPos2.z - atkPos.z
        local len = math.sqrt(dx * dx + dz * dz)
        if len > 0.05 then
            local tx = selfPos2.x + dx / len * (self._recoilTotal or 0.5)
            local tz = selfPos2.z + dz / len * (self._recoilTotal or 0.5)
            -- 与闪避一致：先尝试【瞬移】（单次 SetNpcPosition），再用【疾跑】兜底（Sprint=2 最快）
            local okTp = pcall(function()
                self._proxy:SetNpcPosition(self._uuid, Vector3(tx, selfPos2.y, tz), false)
            end)
            if okTp then
                pcall(function()
                    self._proxy:TeleportResetNpcOnGround(self._uuid)
                end)
            end
            pcall(function()
                self._proxy:NpcStopMove(self._uuid)
            end)
            local okSprint = pcall(function()
                self._proxy:NpcMoveTo(self._uuid, Vector3(tx, selfPos2.y, tz), ENpcMoveType.Sprint)
            end)
            LOGD(string.format("[8500000][格挡] 后退/闪现 目标=(%.2f,%.2f) 瞬移=%s 疾跑=%s", tx, tz, tostring(okTp), tostring(okSprint)))
        end
    end
    -- ④ 计时器：实际持续时间 C -= 1（不再改 buff 真实时长）
    self._realTime = self._realTime - self._cutPerHit
    self._cutTotal  = self._cutTotal + self._cutPerHit
    self._totalReduceTime = self._cutTotal
    LOGD(string.format("[8500000][格挡] 受击计时：B=%.2f C=%.2f 已扣=%.2f", self._timeLeft, self._realTime, self._cutTotal))
    -- ⑤ 弹刀（内部 _interactDone 保证每次格挡只发起一次）
    self:TryStartMultiParry()
    -- ★ 与闪避完全一致：受击时【不切动作、不拉回 loop】（打断判定已停用 ⇒ 无需此举）
    --   原 AbortAction + CastActionToTarget(8500001) 已移除（避免与状态树的 格挡loop(850300038) 抢动作）
end
-- ★ 进入格挡立即后退一次（与闪避同样思路：不依赖受击事件）
function XBuffScript8500000:DoEnterBack()
    local pos = self._proxy:GetNpcPosition(self._uuid)
    if not pos then
        LOGD("[8500000][格挡] 进入后退：GetNpcPosition 返回空")
        return
    end
    -- 自身正后方 0.5 米（本地坐标 (0,0,-0.5) 转世界）
    local dist = (self._recoilTotal or 0.5)
    local okWt, wt = pcall(function() return self._proxy:TransformPointByActor(self._uuid, Vector3(0, 0, -dist)) end)
    LOGD(string.format("[8500000][格挡] 进入后退 开始 okWt=%s pos=%s wt=%s", tostring(okWt), tostring(pos), tostring(wt)))
    if not okWt or not wt then
        LOGD("[8500000][格挡] 进入后退：算点失败")
        return
    end
    local okTp = pcall(function()
        self._proxy:SetNpcPosition(self._uuid, Vector3(wt.x, pos.y, wt.z), false)
    end)
    pcall(function() self._proxy:TeleportResetNpcOnGround(self._uuid) end)
    pcall(function() self._proxy:NpcStopMove(self._uuid) end)
    local okRun = pcall(function()
        self._proxy:NpcMoveTo(self._uuid, Vector3(wt.x, pos.y, wt.z), ENpcMoveType.Sprint)
    end)
    LOGD(string.format("[8500000][格挡] 进入后退 目标=(%.2f,%.2f) 瞬移=%s 疾跑=%s", wt.x, wt.z, tostring(okTp), tostring(okRun)))
end
function XBuffScript8500000:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    -- ★ 与闪避完全同构：3081 只转发到 OnNpcDodge（受击处理体）
    self:OnNpcDodge(self._uuid, launcherUUID, hitType, 0)
end
function XBuffScript8500000:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, ...)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, ...)
    -- ★ 排查用醒目标记：任何一次出伤事件都打印
    LOGW(string.format(
        "[8500000][格挡] 出伤出伤出伤 事件到达 target=%s 自己=%s magicId=%s kind=%s 物理=%s 元素=%s 元素类型=%s",
        tostring(targetId), tostring(self._uuid), tostring(magicId), tostring(kind),
        tostring(physicalDamage), tostring(elementDamage), tostring(elementType)
    ))
    -- 只处理「自己被打」且格挡未被打断的场合
    if targetId ~= self._uuid or self._isBroken then
        return
    end
    -- ★ 已进入 1 秒窗口（红光后 0.4s）：关闭受击效果逻辑；受击只加 8500010 并重置窗口
    -- ★★ 已发过 8500011（技能已结束）⇒ 之后受击【不再跑任何受击表现】（特效/位移/转向/扣时都不跑）
    if self._sent8500011 then
        return
    end
    -- ★ 开始后 0.5 秒内：不做任何受击反馈
    if not self._armed then
        return
    end
    if self._windowActive then
        if self._enableHitTrigger then
            self:EnterParryState(self._lastAttackerUUID, nil)
        else
            self:ApplyMagicLocal(self._windowImmuneBuffId)
        end
        self._windowEnd = self._proxy:GetFightTime() + 1.0   -- 窗口内受击：重置 1 秒窗口
        LOGW("[8500000][格挡] 窗口内受击 → 续窗口（弹刀状态由子弹对撞触发）")
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- ① 强制转向（先转向）：受击时立刻面朝攻击者（= 角色）
    --    优先「立即转向」LookAtPositionImmediately（瞬转，不会被动作的转向速度拖住），
    --    失败再退回 SetNpcFaceToNpc（平滑）；两者都失败只报错，不影响受击特效。
    local faceTarget = launcherId
    if faceTarget == nil or faceTarget == 0 then
        faceTarget = self._lastAttackerUUID
    end
    if faceTarget ~= nil and faceTarget ~= 0 then
        local okImmediate = false
        local okPos, targetPos = pcall(function()
            return self._proxy:GetNpcPosition(faceTarget)
        end)
        if okPos and targetPos then
            okImmediate = pcall(function()
                self._proxy:LookAtPositionImmediately(self._uuid, targetPos)
            end)
        end
        if okImmediate then
            LOGD("[8500000][格挡] 强制转向(瞬转) 面朝=" .. tostring(faceTarget))
        else
            local okFace = pcall(function()
                self._proxy:SetNpcFaceToNpc(self._uuid, faceTarget)
            end)
            if okFace then
                LOGD("[8500000][格挡] 强制转向(平滑) 面朝=" .. tostring(faceTarget))
            else
                LOGERR("8500000 强制转向失败（LookAtPositionImmediately / SetNpcFaceToNpc 均不可用）")
            end
        end
    end
    -- ② 受击特效（后播放）：先卸再上（buff 的 Activate 有 _isEffectActivated 早退，不卸不会重播）
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitEffectBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitEffectBuffId, 1)
    -- ★ 排查用醒目标记：真正执行到「播放受击特效」这一刻
    LOGD("[8500000][格挡] 受击特效受击特效受击特效 已施加 8500006（出伤事件驱动）")
end
-- ★ 调试打印（开关见文件顶部 DEBUG_LOG）：统一前缀便于日志过滤
function XBuffScript8500000:DBG(...)
    if not DEBUG_LOG then
        return
    end
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = tostring((select(i, ...)))
    end
    LOGD("[8500000][格挡] " .. table.concat(parts, " "))
end
-- ★ 打印「受击后的状态检查」：是否仍在格挡状态 + 累计扣时 + 推算剩余时间
function XBuffScript8500000:LogHitStateCheck(tag)
    if not DEBUG_LOG then
        return
    end
    -- 当前动作 id（TryGetCurrentAction 未绑定给 lua 时用 pcall 兜住，不影响本体）
    local actionId = -1
    local ok, cur = pcall(function()
        local _, id = self._proxy:TryGetCurrentAction(self._uuid, 0, 0)
        return id
    end)
    if ok and cur then
        actionId = cur
    end
    local inGuard = self:IsInGuardActions()
    local remain = self._baseDuration - self._totalReduceTime
    LOGW(string.format(
        "[8500000][格挡] %s 仍在格挡状态=%s 当前动作=%s 累计扣时=%.2f 推算剩余=%.2f",
        tostring(tag),
        tostring(inGuard),
        tostring(actionId),
        self._totalReduceTime,
        remain
    ))
end
-- 当前是否仍处于格挡体系的三个动作之一（三个动作之间来回切换也算「还在」）。
function XBuffScript8500000:IsInGuardActions()
    for _, actionId in ipairs(GUARD_ACTION_IDS) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
            return true
        end
    end
    return false
end
-- 霸体被打断：关闭位移、卸载受击特效、并移除主 Buff（本脚本随之结束，剩余清理交给 Terminate）。
function XBuffScript8500000:BreakGuard()
    if self._isBroken then
        return
    end
    -- 先记录打断标记，保证 Terminate 走「打断清理」。
    self._isBroken = true
    -- 关闭位移
    self._recoilLeft = 0
    -- 卸载受击特效
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitEffectBuffId, 0)
    -- ★ 打印：被打出状态（已跳出 8500000 / 8500001 / 8500004）
    self:LogHitStateCheck("★被打出状态(BreakGuard)")
    -- ★ 摘掉弹刀状态 8500200（打断时也要摘，避免状态残留）
    self:RemoveParryState()
    -- 关闭自身
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._mainBuffId, 0)
end
-- ★★【弹刀状态入口】双方子弹对撞（NpcBeforeTriggerCounter）⇒ 判定标签 ⇒ 进入弹刀状态
--   参考实现：Char_8020.lua（基类 GetParryType + Sustain 标签；8020 放行"Sustain × HeavyCounter"）
--   本怪口径：triggerTag 含 Missile_Parry_Trigger_Sustain(6) ⇒ 不打断型对撞 ⇒ 进入弹刀状态
function XBuffScript8500000:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- ★ 调试：任何一次对撞事件都打一条（含双方 tag + 逐个标签探测），用于确认"事件到底有没有来"
    if self._debugAllCounter then
        LOGW(string.format(
            "[8500000][弹刀调试] 对撞事件 自己=%s trigger=%s counter=%s missile=%s ctx=%s | trigTag=%s [%s] | cntTag=%s [%s]",
            tostring(self._uuid), tostring(triggerNpcUUID), tostring(counterNpcUUID),
            tostring(triggerMissileTemplateId), tostring(contextId),
            TAGSTR(triggerTag), TAGPROBE(triggerTag), TAGSTR(counterTag), TAGPROBE(counterTag)))
    end

    if triggerNpcUUID ~= self._uuid then   -- 只处理"我方（怪）是触发方"的这次对撞
        if self._debugAllCounter then
            LOGW(string.format("[8500000][弹刀调试] trigger(%s) 不是自己(%s) ⇒ 跳过（这次是别人当触发方）",
                tostring(triggerNpcUUID), tostring(self._uuid)))
        end
        return
    end
    if self._isBroken then
        if self._debugAllCounter then
            LOGW("[8500000][弹刀调试] _isBroken=true（已判定被打断）⇒ 跳过")
        end
        return
    end

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    if not isSustain then
        if self._debugAllCounter then
            LOGW(string.format("[8500000][弹刀调试] trigger 是我，但标签不含 Sustain ⇒ 跳过 | trigTag=%s [%s]",
                TAGSTR(triggerTag), TAGPROBE(triggerTag)))
        end
        return
    end

    self:EnterParryState(counterNpcUUID, contextId, triggerTag, counterTag, triggerMissileTemplateId)
end

--- 进入弹刀状态（方案 A）：
---   ① 命令【对撞的角色】播弹刀/受击硬直动作（CastActionToTarget；角色端表现）
---   ② 给自己施加 8500200（弹刀状态；状态树据此播动作 8500200，怪端表现）
---   ③ 免伤兜底 8500209  ④ 让对撞"成立"  ⑤（可选）引擎多人弹刀
function XBuffScript8500000:EnterParryState(counterNpcUUID, contextId, triggerTag, counterTag, triggerMissileTemplateId)
    if counterNpcUUID and counterNpcUUID ~= 0 then
        self._lastAttackerUUID = counterNpcUUID   -- 对撞方 = 玩家角色（引擎 XNpc.OnBeCounteredInternal 传入）
    end
    -- ① 角色端：强制命令对撞的角色播「弹刀 / 受击硬直」动作（失败只在日志报错，不影响后续）
    self:ForceCharacterParryAction(counterNpcUUID)
    -- ①.1 【角色锁操作】禁用角色操作键 ⇒ 真正"不可操作"，_charLockTime 秒后自动恢复
    if self._charLockEnabled and counterNpcUUID and counterNpcUUID ~= 0 then
        self:SetCharOperateLock(counterNpcUUID, true)
        self._charLockUUID = counterNpcUUID
        self._charLockEnd = self._proxy:GetFightTime() + self._charLockTime
    end
    -- ② 怪自身：弹刀状态（状态树：XBuffKindExistsCondition(8500200) ⇒ XCastActionTask(8500200)）
    self:ApplyMagicLocal(self._parryStateBuffId)
    -- ②.1 延长「1 秒窗口」+ 启动独立计时：保证 8500200 至少保持 _parryStateHoldTime 秒
    --      （否则窗口到期逻辑会立刻把弹刀状态摘掉，状态树来不及播动作）
    local now = self._proxy:GetFightTime()
    self._parryStateEnd = now + self._parryStateHoldTime
    if self._windowEnd < self._parryStateEnd then
        self._windowEnd = self._parryStateEnd
    end
    -- ②.2 兜底（默认关）：由 lua 直接播怪端弹刀动作 8500200，避免状态树没播出来时表现全丢
    if self._selfCastParryAction then
        local okCast, errCast = pcall(function()
            self._proxy:CastAction(self._uuid, self._selfCastParryActionId)
        end)
        if not okCast then
            LOGERR("lua 直接播 8500200 失败: " .. tostring(errCast))
        end
    end
    -- ②.3 补"成功弹刀标记"（喂给状态树的既有节点，避免它变成死节点）：
    --     8500203 成功弹刀标记（buff 名：弹刀镜头-抬升）→ 状态 850300077「成功弹刀」的进门条件
    --     ⚠️ 它是该条件的【唯一来源】，必须保留
    -- ⚠️ 8500202「被弹刀标记」（buff 名：弹刀镜头-广角）【不在 lua 里施加】：
    --     动作 8500200 的帧事件 Key[2] 已经施加了 magic 8500202（= AddBuff 8500202 = 弹刀镜头-广角）
    --     ⇒ 状态 850300067「被弹刀」的进门条件已由动作侧满足；
    --     若这里也施加，就是【同一个镜头广角播两次】。
    self:ApplyMagicLocal(8500203)
    -- ③ 免伤兜底（对撞这一段里防止被结算伤害/受击）
    self:ApplyMagicLocal(self._windowImmuneBuffId)
    -- ④ 让这次对撞"成立"（引擎据此取消伤害并走弹刀结算）
    if self._applyCounterContext and contextId and contextId ~= 0 then
        pcall(function() self._proxy:SetTriggerCounterContextValue(contextId, true) end)
    end
    -- ⑤ （可选）引擎多人弹刀/角力：需要 MultiParryConfig 行（850301），默认关闭
    self:TryStartMultiParry()

    LOGW(string.format("[8500000][格挡] ★子弹对撞(Sustain) → 进入弹刀状态 8500200 对撞方=%s missile=%s",
        tostring(counterNpcUUID), tostring(triggerMissileTemplateId)))
end

--- 施加一个效果 magic（给自身；防御式调用，失败只报错不影响格挡本体）
---@param magicId number
function XBuffScript8500000:ApplyMagicLocal(magicId)
    if not magicId or magicId == 0 then
        return
    end
    local ok, err = pcall(function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end)
    if not ok then
        LOGERR(string.format("8500000 ApplyMagic(%d) 失败: %s", magicId, tostring(err)))
    end
end

--- 摘除弹刀状态 8500200（窗口结束 / 被打断 / 脚本结束 三处都要摘）
function XBuffScript8500000:RemoveParryState()
    pcall(function()
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._parryStateBuffId, 0)
    end)
end

-- ★★【方案 A】解析"角色该播的弹刀动作"：返回【按顺序尝试】的动作列表（首选 → 后备）
--   首选 = 我们在 G020 写的动作（8500213）；后备 = 角色自己已有的动作（保证一定有表现）
---@param roleUUID number @ 对撞的角色（玩家）UUID
---@return table tryList @ 动作 Id 列表（依次尝试）
---@return number npcId @ 角色模板 Id（仅用于日志）
function XBuffScript8500000:GetCharParryActionId(roleUUID)
    -- 角色模板 Id 的取法做兼容：C# 侧 CounterConfig 用 BaseNpcId；Lua 侧别处有用 Template.Id 的
    local candidates = {}
    local ok, template = pcall(function() return self._proxy:GetNpcTemplate(roleUUID) end)
    -- ★ 注意：XLua 里 C# 对象是 userdata（不是 table），所以这里只判非空
    if ok and template ~= nil then
        -- ★ 兼容不同字段名（C# XTableNpc 可能是 Id / BaseNpcId / NpcId / TemplateId）
        local function getnum(k)
            local okv, v = pcall(function() return tonumber(template[k]) end)
            return (okv and v) or nil
        end
        candidates[#candidates + 1] = getnum('BaseNpcId')
        candidates[#candidates + 1] = getnum('Id')
        candidates[#candidates + 1] = getnum('NpcId')
        candidates[#candidates + 1] = getnum('TemplateId')
        candidates[#candidates + 1] = getnum('Kind')
        -- ★ 排查看：把模板对象的真实字段打印一次
        if self._dbgTemplateDumped ~= roleUUID then
            self._dbgTemplateDumped = roleUUID
            local parts = {}
            for _, k in ipairs({ 'Id', 'BaseNpcId', 'NpcId', 'TemplateId', 'Kind', 'Name' }) do
                local okv, v = pcall(function() return template[k] end)
                parts[#parts + 1] = k .. '=' .. ((okv and v ~= nil) and tostring(v) or 'nil')
            end
            LOGW(string.format("[8500000][弹刀诊断] GetNpcTemplate(%s) 字段: %s | candidates[1]=%s",
                tostring(roleUUID), table.concat(parts, ", "),
                (#candidates > 0 and tostring(candidates[1]) or 'nil')))
        end
    end
    local npcId = 0
    for i = 1, #candidates do
        local id = candidates[i]
        if id and id ~= 0 and (self._charParryActionByNpcId[id] or self._charFallbackActionByNpcId[id]) then
            npcId = id
            break
        end
    end
    if npcId == 0 then
        npcId = candidates[1] or 0
    end
    local tryList = {}
    local primary = self._charParryActionByNpcId[npcId] or self._charParryActionId
    local backup = self._charFallbackActionByNpcId[npcId] or self._charFallbackActionId
    if primary and primary ~= 0 then
        tryList[#tryList + 1] = primary
    end
    if backup and backup ~= 0 and backup ~= primary then
        tryList[#tryList + 1] = backup
    end
    return tryList, npcId
end

-- ★★【方案 A】强制让"角色"播「弹刀 / 受击硬直」动作（1s 级、不可操作），并让它朝向本怪。
--   链路：CastActionToTarget(角色, 动作, 本怪) ⇒ XSkillActionComponent.CastSkillActionToNpc
--        ⇒ XRpcSkillActionCastSkillAction（RPC 同步到角色所在客户端）⇒ HandleCastSkill
--   ⚠️ 能否插进角色当前动作由优先级决定：XSkillAction.CanBeInterrupt ⇒
--      newAction.InterruptPriority > 当前动作.AntiInterruptPriority（105270 = SkillPriority 55，足够高）
---@param roleUUID number @ 对撞的角色（玩家）UUID
---@return boolean @ 是否下发成功
--- 角色锁操作：locked=true 禁用角色操作键（不可操作），false 恢复
--- 用 SetLevelButtonOpEnabled(操作键, npcId, state)（= InputManager.SetButtonOpEnabled，Level 来源）
function XBuffScript8500000:SetCharOperateLock(roleUUID, locked)
    if not self._charLockEnabled or not roleUUID or roleUUID == 0 then
        return
    end
    local cnt = 0
    for i = 1, #self._charLockKeys do
        local key = self._charLockKeys[i]
        local ok = pcall(function()
            self._proxy:SetLevelButtonOpEnabled(key, roleUUID, not locked)
        end)
        if ok then
            cnt = cnt + 1
        end
    end
    LOGW(string.format("[8500000][格挡] ★角色锁操作 %s 角色=%s 生效键数=%d/%d",
        (locked and "禁用" or "恢复"), tostring(roleUUID), cnt, #self._charLockKeys))
end

function XBuffScript8500000:ForceCharacterParryAction(roleUUID)
    if not self._charParryActionEnabled then
        return false
    end
    if not roleUUID or roleUUID == 0 or roleUUID == self._uuid then
        return false
    end
    if not self._proxy:CheckNpc(roleUUID) or self._proxy:IsNpcDead(roleUUID) then
        return false
    end
    -- 只对"玩家角色"下发，避免误伤支援/召唤物/其它怪
    local okPlayer, isPlayer = pcall(function() return self._proxy:IsPlayerNpc(roleUUID) end)
    if okPlayer and isPlayer == false then
        LOGW("[8500000][格挡] 对撞方不是玩家角色，跳过角色弹刀动作 UUID=" .. tostring(roleUUID))
        return false
    end
    -- 同一角色的重播 CD（防同一拍重复下发）
    local now = self._proxy:GetFightTime()
    if roleUUID == self._lastCharActionUUID
        and (now - (self._lastCharActionTime or 0)) < (self._charParryActionCd or 0.2) then
        return false
    end

    local tryList, npcId = self:GetCharParryActionId(roleUUID)
    if not tryList or #tryList == 0 then
        return false
    end
    self._lastCharActionUUID = roleUUID
    self._lastCharActionTime = now

    -- 依次尝试：【首选】G020 自建动作 8500213 → 【后备】角色自己已有的动作
    for i = 1, #tryList do
        local actionId = tryList[i]
        -- ① 带目标（角色会朝向本怪）
        local ok, ret = pcall(function()
            return self._proxy:CastActionToTarget(roleUUID, actionId, self._uuid)
        end)
        -- ② 兜底：不检查版本再试一次
        if (not ok or not ret) and self._charParryActionNotCheckFallback then
            ok, ret = pcall(function()
                return self._proxy:CastSkillActionToNpcNotCheck(roleUUID, actionId, self._uuid, 0, 0)
            end)
        end
        if ok and ret then
            LOGW(string.format("[8500000][格挡] ★已命令角色播弹刀动作 角色=%d(模板%d) 动作=%d%s",
                roleUUID, npcId, actionId, (i > 1 and "（后备动作）" or "（G020自建动作）")))
            return true
        end
    end
    LOGERR(string.format(
        "角色弹刀动作下发失败 UUID=%d 模板=%d 尝试动作=%s（检查：动作是否在角色模板 SkillId 里 / 打断优先级是否够）",
        roleUUID, npcId, table.concat(tryList, ",")))
    return false
end

-- ★ 弹刀（方案 B：引擎多人弹刀；默认关闭，需要 MultiParryConfig 850301 行 + 角色 CounterConfig 行）
-- 【角色端固定弹刀流程】由 CastMultiParry 触发引擎流程，引擎会自动：
--     · 怪（launcher） 播 MultiParryConfig.PursuitActionID（追击）→ 结算时 ReversalActionID（反制）
--     · 角色（target） 播 CounterConfig.MultiParryActionID（角色的弹刀动作，朝向怪）+ 引擎加无敌/切状态
--   ⇒ 方案 B 不需要我们写角色表现，但强依赖两张表；方案 A（本文件默认）用 CastActionToTarget 直接命令角色
-- 成功/失败由状态树监听 NpcMultiParrySucceed / NpcMultiParryFail 分支处理
function XBuffScript8500000:TryStartMultiParry()
    if not self._engineMultiParryEnabled then
        return
    end
    if not self._enableInteract or self._interactDone then
        return
    end
    if self._lastAttackerUUID == 0 then
        return
    end
    self._interactDone = true
    -- 防御式调用：该 API 若未导出给 lua（attempt to call a nil value），只报错不影响格挡本体
    local ok, err = pcall(function()
        self._proxy:CastMultiParry(self._uuid, self._lastAttackerUUID, self._parryCfgId)
    end)
    if not ok then
        LOGERR("8500000 发起弹刀失败（CastMultiParry 可能未绑定给 lua）: " .. tostring(err))
    else
        LOGW(string.format("[8500000][格挡] ★已调用 CastMultiParry 目标=%d 配置=%d（等待引擎弹刀流程）", self._lastAttackerUUID, self._parryCfgId))
    end
end
---@param dt number @ delta time
function XBuffScript8500000:Update(dt)
    Base.Update(self, dt)
    -- ★ 首帧：记录进入时刻
    if self._startTime < 0 then
        self._startTime = self._proxy:GetFightTime()
    end
    -- ★ 开始 0.5 秒后：添加护盾特效 8500002，并开启受击反馈（_armed）
    if not self._armed and self._startTime > 0 and (self._proxy:GetFightTime() - self._startTime) >= 0.5 then
        self._armed = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500002, 1)
        LOGD("[8500000][格挡] 开始 0.5 秒 → 施加护盾 8500002，并开启受击反馈")
    end
    -- ★★ 计时器：B 每帧递减；B > C ⇒ 进入“预备弹刀状态”
    self._timeLeft = self._timeLeft - dt
    if self._timeLeft < 0 then
        self._timeLeft = 0
    end
    if not self._preParry then
        -- ★★ 正确公式：流逝时间 t = (8 - _timeLeft) ；剩余受击计数 = _realTime（= 8 - 受击次数）
        --    进入结束流程 ⇔  t >= 剩余计数  ⇔  (8 - _timeLeft) >= _realTime
        if (self._presetTime - self._timeLeft) >= self._realTime then
            self._preParry = true
            self._redTime = self._proxy:GetFightTime()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500015, 1)   -- ★ 红光 buff
        self:ApplyMagicLocal(8500613)   -- ★★ 交互球：格挡=红球 → 第1颗 高亮(3)（提示光 8500015 时）
            self._windowActive = true   -- ★★ 红光开始 ⇒ 立刻关闭受击表现逻辑（不再跑转向/特效/位移/扣时）
            LOGW("[8500000][格挡] 进入预备弹刀 → 已施加 8500015(红光)")
            self._preParryEnd = self._proxy:GetFightTime() + self._cutTotal  -- 时长 = C 被减去的总和
            LOGW(string.format("[8500000][格挡] 进入预备弹刀 B=%.2f C=%.2f 已扣=%.2f", self._timeLeft, self._realTime, self._cutTotal))
            -- ★★【路线1·测试】红光出现 ⇒ 立即发起弹刀（不依赖状态树；成功与否看日志）
            if self._lastAttackerUUID == 0 then
                LOGW("[8500000][格挡] 红光触发弹刀：跳过（尚未记录到攻击者 _lastAttackerUUID=0）")
            else
                self:TryStartMultiParry()
            end
        end
    else
        -- ① 红光(8500015)后 0.4s ⇒ 关闭受击效果逻辑，并回收护盾特效 8500002
        if self._preParry and not self._shieldRecycled and self._proxy:GetFightTime() >= self._redTime + 0.4 then
            self._shieldRecycled = true
            self._windowEnd = self._proxy:GetFightTime() + 1.0
            -- ★ 已在弹刀状态中时，不要把窗口结束时间提前（否则弹刀状态会被提前摘掉）
            if self._parryStateEnd > self._windowEnd then
                self._windowEnd = self._parryStateEnd
            end
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500002, 0)   -- ★ 回收护盾特效
            -- ★【新流程】红光后 0.4s：施加 8500010（触发攻击标记）+ 窗口免伤 8500209 ⇒ 之后"再受击"即进弹刀
            self:ApplyMagicLocal(8500010)
            self:ApplyMagicLocal(self._windowImmuneBuffId)
            LOGW(string.format("[8500000][格挡] 红光后0.4s ⇒ 关闭受击效果逻辑，回收护盾8500002；已施加8500010+窗口免伤；1秒窗口至 %.2f", self._windowEnd))
        end
        -- ② 1 秒窗口内未受击 ⇒ 施加 8500011（技能结束）
        if self._preParry and self._windowActive and not self._sent8500011 and self._proxy:GetFightTime() >= self._windowEnd then
            self._sent8500011 = true
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500011, 1)
            self._interactDone = false   -- 允许下一次格挡重新发起弹刀
            LOGW(string.format("[8500000][格挡] 1秒窗口内未受击 ⇒ 施加 8500011（技能结束）t=%.2f", self._proxy:GetFightTime()))
        end
        -- ②.1 弹刀状态独立到期 ⇒ 摘掉 8500200（进入弹刀状态时已把 _windowEnd 推到保持时长之后，
        --      所以这里一定是「弹刀表现播完之后」才摘；没有进过弹刀状态时 _parryStateEnd = 0，不会执行）
        if self._parryStateEnd > 0 and self._proxy:GetFightTime() >= self._parryStateEnd then
            self._parryStateEnd = 0.0
            self:RemoveParryState()
            LOGW(string.format("[8500000][格挡] 弹刀状态保持 %.2f 秒结束 ⇒ 已摘除 8500200 t=%.2f",
                self._parryStateHoldTime, self._proxy:GetFightTime()))
        end
    end
    -- ★★【弹刀链路诊断】红光之后每 0.5 秒打一次快照：
    --    能看到「8500010 标记在不在」「状态树有没有播 8500004」「弹刀状态 8500200 有没有加上」
    if self._dbgSnapshot and self._preParry and (self._proxy:GetFightTime() - self._dbgSnapTime) >= 0.5 then
        self._dbgSnapTime = self._proxy:GetFightTime()
        local tNow = self._proxy:GetFightTime()
        local c0010, c0200, c0209, c0015 = -1, -1, -1, -1
        pcall(function() c0015 = self._proxy:GetBuffCountByKind(self._uuid, 8500015) end)
        pcall(function() c0010 = self._proxy:GetBuffCountByKind(self._uuid, 8500010) end)
        pcall(function() c0200 = self._proxy:GetBuffCountByKind(self._uuid, 8500200) end)
        pcall(function() c0209 = self._proxy:GetBuffCountByKind(self._uuid, 8500209) end)
        local okA, hasA, curA = pcall(function() return self._proxy:TryGetCurrentAction(self._uuid, 0, 0) end)
        LOGW(string.format(
            "[8500000][弹刀诊断] t=%.2f 红光后=%.2f 窗口剩余=%.2f | 红光8500015=%s 标记8500010=%s 弹刀状态8500200=%s 免伤8500209=%s | 当前动作=%s",
            tNow, (self._redTime > 0 and (tNow - self._redTime) or -1), (self._windowEnd - tNow),
            tostring(c0015), tostring(c0010), tostring(c0200), tostring(c0209),
            (okA and tostring(curA) or ('取不到' .. tostring(hasA)))))
    end

    -- ★★【角色锁操作】到期自动恢复（防止角色一直不能动）
    if self._charLockEnd > 0 and self._proxy:GetFightTime() >= self._charLockEnd then
        local lockU = self._charLockUUID
        self._charLockUUID = 0
        self._charLockEnd = 0.0
        self:SetCharOperateLock(lockU, false)
    end

    -- ★ 记录进入格挡的时间（调试打印用，只需一次）+ 播放进入特效（护盾/身体 各一次）
    if self._bornTime < 0 then
        -- ★ 首帧复查：确认 8500002（护盾）/8500003（身体）等效果 buff 是否真的在身上
            if not self._dbgDumped then
                self._dbgDumped = true
                for _, bid in ipairs({ 8500001, 8500002, 8500003, 8500004 }) do
                    local okC, cnt = pcall(function() return self._proxy:GetBuffCountByKind(self._uuid, bid) end)
                    LOGD(string.format("[8500000][格挡] 首帧复查 buff %d ok=%s 计数=%s", bid, tostring(okC), tostring(cnt)))
                end
            end
            -- ★ 进入格挡：立刻后退一次（脚本/事件可能不可靠，此刻一定执行得到）
        pcall(function() self:DoEnterBack() end)
        self._bornTime = self._proxy:GetFightTime()
        self:DBG("进入格挡", "t=", string.format("%.3f", self._bornTime), "基础时长=", self._baseDuration)
    end
    if self._isBroken then
        return
    end
    -- ★★ 与闪避完全一致：格挡【不做打断判定】—— 格挡只由“时长到期 / 清场 buff”结束
    --     （原打断判定已停用；如需恢复，取消下面 6 行注释即可）
    -- local nowGuard = self._proxy:GetFightTime()
    -- if nowGuard < (self._noBreakUntil or 0) then
    --     -- 宽限期内：跳过打断判定
    -- elseif not self:IsInGuardActions() then
    --     self:BreakGuard()
    --     return
    -- end
    -- 匀速后退：每帧移动 速度 x dt，走满 0.5 米即停（0.2 秒走完）。
    if self._recoilLeft > 0 then
        local step = self._recoilSpeed * dt
        if step > self._recoilLeft then
            step = self._recoilLeft
        end
        self._proxy:MoveNpc(self._uuid, Vector3(self._recoilDirX * step, 0, self._recoilDirZ * step))
        self._recoilLeft = self._recoilLeft - step
    end
end
function XBuffScript8500000:Terminate()
    -- ★ 8500010 / 8500011 已改由 Update 计时器施加（此处不再重复，且不清理任何 buff）
    -- ★ 打印：结束（正常 8s 到期 / 被打断 / 死亡）+ 扣时统计
    self:DBG(
        "结束(Terminate)",
        "结束口径=",
        (self._isBroken or self._proxy:IsNpcDead(self._uuid)) and "打断或死亡(含8500003/8500004/8500005)" or "正常结束(保留8500003)",
        "累计扣时=", string.format("%.2f", self._totalReduceTime)
    )
    -- 注销子弹命中事件监听（全局事件），避免脚本结束后残留。
    self._proxy:UnregisterEvent(EWorldEvent.OnMissileColliderNpc)
    self._proxy:UnregisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDodge)
    -- ★★【角色锁操作】脚本结束兜底：若还锁着角色，恢复它的操作（防止角色卡住不能动）
    if self._charLockUUID ~= 0 then
        self:SetCharOperateLock(self._charLockUUID, false)
        self._charLockUUID = 0
        self._charLockEnd = 0.0
    end

    -- Npc 已不存在时不再清理 Buff，避免空引用。
    if self._proxy:CheckNpc(self._uuid) then
        -- 被打断或死亡走另一套清理（含身体特效）；正常结束保留身体特效。
        local removeIds = self._normalRemoveBuffIds
        if self._isBroken or self._proxy:IsNpcDead(self._uuid) then
            removeIds = self._breakRemoveBuffIds
        end
        for _, buffId in ipairs(removeIds) do
            self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        end
    end
    -- ★ 摘掉弹刀状态 8500200（脚本结束时必须摘，避免状态残留导致状态树反复播动作）
    self:RemoveParryState()
    Base.Terminate(self)
end
return XBuffScript8500000
