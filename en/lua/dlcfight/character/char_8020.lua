local Base = require("Common/XFightBase")
-- 弹刀/拼刀类型判断依赖子弹 Tag，先引入 Tag 枚举和匹配工具。
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

-- 弹刀/拼刀类型枚举：只用于 8020 当前测试阶段记录命中的反制类型，不驱动动作表现。
local ParryType = {
    None = 0, -- 未命中拼刀类型
    Break = 1, -- 打断型拼刀
    UnBreak = 2, -- 不打断型拼刀
    Offset = 3, -- 角力/多人交互型拼刀
}

---@class XChar8020 : XFightBase
-- 8020 怪物脚本：直接继承 XFightBase，不复用 Relink/Haru20 怪物基类的完整战斗 AI。
local XChar8020 = XDlcScriptManager.RegCharScript(8020, "XChar8020", Base)

-- OD 状态。这里只保留状态机需要的最小状态，不接入任何主动战斗行为。
XChar8020.OverDriveState = {
    -- 未进入任何 OD 相关状态。
    None = 0,
    -- 普通状态，预留给后续需要区分普通/OD 的逻辑。
    Normal = 1,
    -- 已正式进入 OverDrive。
    ODState = 2,
    -- OD Break 起始阶段。
    BreakStart = 3,
    -- OD Break 循环阶段。
    BreakLoop = 4,
    -- OD Break 循环中的受击阶段。
    BreakHit = 5,
}

-- 普通破韧状态。普通破韧与 OD 独立维护，不能复用 OverDriveState。
XChar8020.BrokenState = {
    None = 0,
    Start = 1,
    Loop = 2,
    Hit = 3,
    End = 4,
}

--[[ 斩切状态独立于普通破韧和 OD Break，仅由 8020049 Buff 驱动。 ]] XChar8020.SlashState = {
    None = 0,
    Start = 1,
    Loop = 2,
    End = 3,
}

-- 目标距离缓存类型，仅用于脚本侧读取目标信息时判断距离段。
XChar8020.DistanceType = {
    -- 没有目标或未计算距离。
    None = 0,
    -- 近距离。
    Near = 1,
    -- 中距离。
    Mid = 2,
    -- 远距离。
    Far = 3,
    -- 超远距离。
    SoFar = 4,
}

--#region 阅读导览
-- 折叠建议：日常只展开“主流程”，从 ScriptInit / Update 看到调用链后，再按模块展开下面的实现。
-- 模块顺序：初始化配置 -> 索敌与目标缓存 -> 仇恨 -> OverDrive -> 斩切状态 -> 破韧 -> 技能帧事件 -> Parry Missile -> NPC 受伤 -> 技能打断测试 -> 通用工具。
--#endregion

--#region 主流程：初始化 / Update / 事件入口


-- 初始化入口：继承 XFightBase 后，需要自己初始化 8020 要用的最小运行变量。
-- 所有的初始化相关的保存地点如下。
function XChar8020:ScriptInit(isGainControl)
    -- XFightBase 的 ScriptInit 当前为空，这里保留调用，方便以后 Base 增加通用逻辑。
    Base.ScriptInit(self, isGainControl)

    -- 初始化本脚本需要的最小运行状态。
    self:InitRuntimeValue()

    -- 默认开启破韧条，后续如果 8020 有特殊破韧规则，直接改这里或破韧模块里的接口。
    self:SetBreakGaugeActive(true)
    -- 默认开启 OD 条，后续如果 8020 有特殊 OD 规则，直接改这里或 OD 模块里的接口。
    self:SetOverDriveActive(true)
    -- 默认开启 Parry Missile 事件监听，但不主动改写底层碰撞判定。
    self:SetParryMissileActive(true)
    -- nil 表示尊重底层默认判定；true/false 会在 OnNpcBeforeTriggerCounter 中强制改写本次碰撞结果。
    self:SetForceParryMissileSuccess(nil)

    -- 激活破韧系统。
    self:InitBreakGauge()
    -- 常驻初始化：启用 802001 部位配置组。
    self._proxy:PartConfigGroupOperateNpc(self._uuid, 802001, 1)
    -- 常驻初始化：出生时关闭 Bunker13 部位（Magic 8020152）。
    -- 这是正式配置，始终生效。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020152, 1)
    -- 常驻初始化：添加 8025001 与 8025002。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025001, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025002, 1)
    -- 激活 OD 系统。
    self:InitOverDrive()
    -- 进入非 OD 状态的 Buff 标记，用于技能帧事件中释放内容的判断。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020003, 1)
    -- 常驻霸体效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020008, 1)
    -- 常驻免疫牵引效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020009, 1)

    XLog.Warning("初始化完成")


end


-- OD强化表现测试初始化：仅在手动启用测试时于 Center 点创建场景特效。
-- 默认不在 ScriptInit 调用，避免正式建出时播放该测试表现。
function XChar8020:InitODEnhancedVisualTest()
    local centerPosition = self._proxy:GetSpotByName("Center")
    if not centerPosition
        or (centerPosition.x == 0 and centerPosition.y == 0 and centerPosition.z == 0) then
        print("OD强化表现测试初始化：未找到Center点")
        return
    end

    self._proxy:CreateCommonEffect("FxR4WeilaScene", centerPosition, { x = 0, y = 0, z = 0 })
    print("OD强化表现测试初始化：FxR4WeilaScene已创建在Center点")
end



-- 注册事件入口：XFightBase 会在 ScriptInit 之前调用这里，所以这里不要依赖运行变量。
function XChar8020:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 破韧前事件，预留给后续破韧前处理。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenBefore)
    -- 破韧完成事件，预留给后续破韧后处理。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    -- 恢复破韧前事件，预留给后续恢复破韧前处理。
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenBefore)
    -- 恢复破韧后事件，预留给后续恢复破韧后处理。
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    -- OD 满值事件。
    self._proxy:RegisterEvent(EWorldEvent.NpcOverDriveFull)
    -- 进入 OD 事件。
    self._proxy:RegisterEvent(EWorldEvent.NpcEnterOverDrive)
    -- OD Break 前事件，当前只保留入口。
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakBefore)
    -- OD Break 后事件，用于进入 BreakStart。
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)
    -- OD Break 退出事件，用于清理 Break 状态。
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    -- Extra retreat skills need this callback to return to the broken loop.
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionEnd)
    -- Some actions report completion through NpcExitAction instead.
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)

    -- 8052 同款检测入口：受伤可能触发怪物侧格挡检测，先注册用于确认链路是否进入 8020。
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    -- 玩家闪避事件：后续用于识别玩家成功闪避 8020 招式。
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
    -- 子弹命中事件携带子弹 UUID，用于读取子弹表中的特殊受击 Tag。
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
    -- 子弹碰撞事件在闪避判定后、NpcDodge 派发前触发；用于按子弹实例限制闪避收益只结算一次。
    self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    -- 子弹死亡时清理对应闪避收益标记，避免长局内实例 UUID 记录残留。
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    -- 子弹进入子弹触发区时可同时读取双方子弹 UUID，用于缓存拼刀发生位置。
    self._proxy:RegisterEvent(EWorldEvent.MissileEnterMissileTrigger)
    -- 伤害计算前事件，预留给 8020 后续做受伤前处理。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid)
    -- 修改伤害计算前事件，预留给 8020 后续改写受伤参数。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    -- 8052 同款检测入口：加 Buff 可能触发被拼刀检测，先注册用于确认链路是否进入 8020。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    -- 全局监听技能帧事件：PT 倒计时由关卡侧发送，不保证发射者是 8020。
    -- 其余 8020 专属帧事件仍在回调内按发射者 UUID 过滤。
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
    -- 定向监听自身动作帧事件，确保 8020 的帧事件会派发到本脚本。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)

    -- 弹刀/拼刀事件：这里只保留 8020 当前需要的 Counter/Parry 反制事件。
    -- NpcBeforeTriggerCounter 带 contextId，可在回调里通过 SetTriggerCounterContextValue 改这次弹刀/拼刀是否成功。
    -- 这里测试阶段使用全局注册，再在回调里按 8052 的条件过滤，方便确认事件是否真的广播到了 8020。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    -- NpcAfterTriggerCounter 是被弹刀/拼刀后的通知。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterTriggerCounter, self._uuid)
    -- NpcCounterSuccess 是本端判定成功。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)

end



-- 每帧逻辑：只更新基础信息和索敌，不进入任何战斗 AI。
---@param dt number @ delta time
function XChar8020:Update(dt)
    if dt == 0 then
        -- 暂停帧不更新脚本逻辑。
        return
    end

    -- 先刷新时间/血量/坐标，后续索敌依赖这些数据。
    self:UpdateSelfBaseInfo()
    -- 从自定义目标/最近合法玩家中选择当前 FightTarget。
    self:UpdateSearchTarget()
    -- Resolve all BrokenLoop hit Magics collected before this update.
    self:FlushBreakLoopHitWindow(); --[[ 每帧根据 8020049 Buff 同步斩切状态。 ]] self:UpdateSlashState()
    -- 处理技能帧自定义事件。事件先入队再消费，避免在事件回调里直接打断当前流程。
    self:UpdateSlashStateTimeout()
    self:FlushODBreakSpecialHitWindow()
    self:UpdateBreakExtraBackActionFallback()
    -- 独立测试：验证 Lua 主动打断是否会被状态树识别为技能中断。
    self:UpdateInterruptSkillTest()
    self:HandleActionKeyFrameEventLatest()
end



-- 世界事件统一入口：显式保留，方便后续按 8005 的方式扩展事件处理。
---@param eventType number
---@param eventArgs userdata
function XChar8020:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end




function XChar8020:Terminate()
    -- 交给 XFightBase 清理 Lua 事件。
    Base.Terminate(self)
end

--#endregion

--#region 初始化配置






-- 初始化脚本运行变量。这里不初始化任何攻击、追击、游走、技能释放相关配置。
function XChar8020:InitRuntimeValue()
    -- 自身基础信息缓存。
    self.hpRate = 1
    self.Pos = nil
    self.fightTime = self._proxy:GetFightTime()
    self.npcTime = self._proxy:GetNpcTime(self._uuid)

    -- 目标信息缓存；只用于索敌和外部读取，不驱动主动行为。
    self.target = nil
    self.lastTarget = nil
    self.targetHpPercent = 0
    self.targetPos = nil
    self.targetDistance = 0
    self.targetDistanceType = XChar8020.DistanceType.None
    self.isThreatSystemActive = true
    self.threatListMagicId = 8052000
    -- 警戒范围：只用于查找最近合法玩家。
    self.vigilantRange = 50
    -- 距离段参考值：近/中/远，当前只做缓存分类，不做行为选择。
    self.basicDistanceReference = { 997, 998, 999 }

    -- 破韧/OD 系统开关与状态。
    self.isBreakGaugeActive = true
    self.isOverDriveActive = true
    self.isODValueFull = false
    -- PT 倒计时帧事件在每次普通 OD 阶段内只能扣除一次最大 OD 值。
    -- 8020156 需在 G015 配置为“直接修改 OD 值”：固定值 0、万分比 -1500。
    self.odPowerTimeCountDownCostMagicId = 8020156
    self.isODPowerTimeCountDownCostApplied = false
    --[[
    OD 延后进入测试逻辑暂时屏蔽：OD 满后锁定、等待当前动作结束再进入 OD。
    状态树的 NpcEnterOverDrive 直跳配置保持启用，待确认 Lua 时机后再恢复这组运行变量。
    self.isODEnterPending = false
    self.pendingODEnterActionId = nil
    self.odEnterImmediateActionIds = {
        [8020029] = true, -- 左右走
        [8020059] = true, -- 待机 / 发呆保底动作
    }
    ]]
    self.curODState = XChar8020.OverDriveState.None
    -- OD Break Start 和标记 Buff 由状态树/技能配置进入，Lua 只接管 Start 之后的衔接。
    self.odBreakStartSkill = 8020046
    self.odBreakLoopSkill = 8020047
    self.odBreakEndSkill = 8020048
    self.odBreakHitSkill = 8020049
    -- 特殊受击默认以命中子弹模板 Tag 为准，旧 Buff ID 入口仅保留作可选兼容。
    self.enableSpecialHitBuffFallback = false
    self.breakSmallHitTag = EGameplayTag.Missile_Haru2_Boss_Broken_SmallTrigger
    self.breakLargeHitTag = EGameplayTag.Missile_Haru2_Boss_Broken_BigTrigger
    self.odBreakSpecialHitTag = EGameplayTag.Missile_Haru2_Boss_ODBreak_Trigger
    -- OD Break 特殊受击的旧 Buff ID，仅在兼容开关开启时使用。
    self.odBreakSpecialHitMagicId = 1000703
    self.odBreakSpecialHitSkill = 8020062
    self.odBreakMarkBuffId = 8020011
    self.isODBreakExitHandled = false
    self.isODBreakHitPlaying = false
    self.isODBreakSpecialHitPlaying = false
    self.isODBreakSpecialHitPending = false
    self.isODBreakUnlockPending = false
    -- 破韧 Start 和标记 Buff 由状态树/技能配置进入，Lua 只接管 Start 之后的循环、受击和恢复。
    self.breakStartSkill = nil
    self.breakLoopSkill = 8020051
    self.breakEndSkill = 8020052
    self.breakHitSkill = 8020053
    self.breakMarkBuffId = 8020010
    self.breakNotifyBuffId = 1000521
    -- nil 表示不走计时切 Loop，需要在 8020050 末帧配置帧事件触发。
    self.breakStartEnterLoopDelayTime = nil
    self.curBrokenState = XChar8020.BrokenState.None
    self.isBreakHitPlaying = false
    self.isBreakExitHandled = false
    -- 8020060/8020061 使用 CastActionEx 截断播放时，动作结束回调可能被标记为中断。
    -- 记录截止时间，确保特殊受击结束后仍能稳定回到破韧 Loop。
    self.breakExtraBackActionEndTime = nil
    self.breakExtraBackActionSkillId = nil
    -- 特殊受击期间韧性条回满时，延后到受击收尾后再播放退出破韧动作。
    self.isBreakExitPending = false
    -- 斩切状态三段技能暂不绑定，避免配置完成前抢占既有动作。
    self.slashStateMarkBuffId = 8020049
    self.slashStateStartSkill = nil
    self.slashStateLoopSkill = nil
    self.slashStateEndSkill = nil
    self.slashStateNormalHitSkill = 8020066
    -- 斩切入口由命中子弹的 Slash.Trigger Tag 驱动，不再依赖 1000710 Buff。
    self.slashStateEnterTag = EGameplayTag.Missile_Haru2_Boss_Slash_Trigger
    -- SlashEnd 的当前枚举名有历史遗留；新枚举生成后优先使用正确命名，旧枚举仍兼容 ID 117。
    self.slashStateSpecialHitTag = EGameplayTag.Missile_Haru2_Boss_Slash_SlashEnd
        or EGameplayTag.Missile_Haru2_Boss_ODBreak_SlashEnd
    -- 斩切特殊受击的状态树分流标记：保留 0.25 秒，确保动作失败后仍可被状态树读取。
    self.slashStateSpecialHitStateTreeMarkMagicId = 8020098
    -- 斩切总时长由 Lua 统一计时；8020097 仅通知状态树转入结束表现。
    self.slashStateTimeoutMarkMagicId = 8020097
    self.slashStateEndTime = nil
    self.curSlashState = XChar8020.SlashState.None
    self.isSlashStateExitHandled = false
    self.isSlashStateWaitMarkBuffRemoved = false
    self.isSlashStateHitPlaying = false
    -- 普通受击延后一帧结算；同帧命中 SlashEnd 时用序号使该次普通受击失效。
    self.pendingSlashStateNormalHitToken = 0
    self.bornSkill = nil

    -- 8020012 三秒打断测试默认关闭；收到“打断测试启动”指令后再开启。
    self.interruptSkillTestEnabled = false
    self.interruptSkillTestActionId = 8020012
    self.interruptSkillTestTime = 3
    self.interruptSkillTestInterruptedCastId = nil

    -- 技能帧自定义事件队列：对齐 8052 的 NpcSkillActionKeyframeSendEvent 处理方式。
    self.actionKeyFrameEventList = {}
    self.maxActionKeyFrameEventCount = 16
    self.lastActionKeyFrameEventData = nil
    self.actionKeyFrameGenerateConfig = {}
    self.generatedNpcUUIDList = {}
    self.customActionKeyFrameEventHandlers = {
        ParryConnect = "BlockConnect",
        ActionKeyFrameGenerate = "GenerateByActionKeyFrame",
        GenerateByActionKeyFrame = "GenerateByActionKeyFrame",
        CreateByActionKeyFrame = "GenerateByActionKeyFrame",
        SpawnByActionKeyFrame = "GenerateByActionKeyFrame",
        BreakStartEnd = "OnBreakStartEnd",
        BreakHitEnd = "OnBreakHitEnd",
        BreakHitEndEx = "OnBreakHitEndEx",
        ODBreakStartEnd = "OnODBreakStartEnd",
        ODBreakHitEnd = "OnODBreakHitEnd",
        ODBreakHitEndEx = "OnODBreakHitEndEx",
        SlashStartEnd = "OnSlashStartEnd",
        SlashLoopEnd = "OnSlashLoopEnd",
        SlashHitEnd = "OnSlashHitEnd",
    }

    -- Parry Missile 运行缓存：只处理 8020 子弹与反制子弹的碰撞事件。
    -- 脚本侧 Parry Missile 检测开关：只控制 8020 Lua 测试逻辑，不关闭底层弹刀系统。
    self.isParryMissileActive = true
    -- 是否强制改写子弹碰撞上下文结果；nil 表示尊重底层默认判定。
    self.forceParryMissileSuccess = nil
    -- 缓存最近一次 Parry Missile 事件参数，方便调试时在断点/日志里查看。
    self.lastParryMissileData = nil
    -- 缓存最近一次受伤事件参数，用于确认 NpcDamage 入口是否触发。
    self.lastNpcDamageData = nil
    -- 缓存最近一次加 Buff 事件参数，用于确认 NpcAddBuff 入口是否触发。
    self.lastNpcDamageBuffData = nil
    -- 缓存最近一次技能帧事件参数，用于确认帧事件入口是否触发。
    self.lastParryKeyframeData = nil
    -- 缓存最近一次通过 TriggerTag / CounterTag 判断出的子弹碰撞类型。
    self.lastParryMissileType = ParryType.None
    -- 测试例子：8020207/8020231 是 Sustain 触发子弹，碰到玩家 Heavy Counter 时删除自身。
    self.destroyOnHeavyCounterSustainMissileIds = {
        [8020207] = true,
        [8020231] = true,
    }
    -- 缓存最近一次被删除的 Sustain 子弹，方便测试时查看。
    self.lastDestroyedParryMissileData = nil
    -- 拼刀触发前销毁自身子弹的总配置表。
    -- Key 是子弹配置 ID，也就是 OnNpcBeforeTriggerCounter 入参里的 triggerMissileTemplateId。
    -- 这里不以技能 ID 为轴，是为了让“哪颗子弹允许被拼刀销毁”直接落在子弹配置上，后续多个技能复用同一子弹时也不用重复配置。
    self.destroyOwnMissileBeforeCounterConfigs = {
        [8021105] = {
        },
        [8021106] = {
        },
        [8021107] = {
        },
        [8021148] = {
        },
        [8021149] = {
        },
        [8021150] = {
        },
        [8020207] = {
        },
        [8020231] = {
        },
    }
    -- 只有这两组剑气子弹拼刀成功时，才给玩家添加 8020030 的镜头位移。
    -- 其余拼子弹保留定帧、FOV 和震屏反馈，不使用镜头坐标偏移。
    self.parryCameraOffsetMissileIds = {
        [8021105] = true,
        [8021106] = true,
        [8021107] = true,
        [8021148] = true,
        [8021149] = true,
        [8021150] = true,
    }
    -- 拼剑气表现逻辑：这四颗特殊子弹使用 8021119，其余剑气子弹使用 8021118。
    self.parryFeedbackMissileBySourceId = {
        [8021148] = 8021119,
        [8021149] = 8021119,
        [8021150] = 8021119,
        [8020231] = 8021119,
    }
    -- 拼近战反馈逻辑：近战子弹不在触发前销毁，拼刀成功后按子弹 ID 执行对应反馈。
    self.parryMeleeFeedbackMissileIds = {
        [8021707] = true,
        [8021708] = true,
        [8021808] = true,
        [8021906] = true,
        [8021907] = true,
        [8020604] = true,
        [8021314] = true,
        [8021511] = true,
        [8021545] = true,
    }
    -- 无反馈近战拼刀：保留子弹与通用 Buff 反馈，但不打断 Boss，也不添加 8020095。
    self.parryMeleeNoFeedbackMissileIds = {
        [8020605] = true,
        [8024314] = true,
    }
    -- 所有近战拼刀子弹共用的延迟表现：成功后 0.2 秒给 Boss 和玩家添加对应 Magic。
    self.parryMeleeCommonDelayedMagicConfig = {
        Delay = 0.2,
        SelfMagicIds = { 8020096 },
        PlayerMagicIds = { 8020031, 8020034, 8020096 },
    }
    -- OD 闪避收益：Key 为被玩家成功闪避的 Boss 子弹 ID。
    -- 仅在普通 ODState 生效；每颗子弹只配置一次对应的 PT 增加与 OD 扣减。
    -- 两次/三次攻击使用拆分后的 Magic，保证整招全部闪避后总值仍等于完整收益。
    self.odDodgeRewardByMissileId = {
        -- 一次攻击：+3% PT，-400 OD 万分比。
        [8020411] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8020605] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8021016] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8021420] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8021708] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8021808] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8021907] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8023711] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        [8024310] = { PtMagicId = 8020100, OdMagicId = 8020039 },
        -- 8020043 的另一颗有效攻击子弹，与 8024310 使用同一档闪避收益。
        [8024312] = { PtMagicId = 8020100, OdMagicId = 8020039 },

        -- 两次攻击：每次 +1.5% PT，-200 OD 万分比。
        [8020115] = { PtMagicId = 8020103, OdMagicId = 8020109 },
        [8020116] = { PtMagicId = 8020103, OdMagicId = 8020109 },
        -- 8020015 的常规伤害子弹：与 OD 分支共用两次闪避收益，兼容底层回传常规子弹 ID 的情况。
        [8021510] = { PtMagicId = 8020103, OdMagicId = 8020109 },
        [8021511] = { PtMagicId = 8020103, OdMagicId = 8020109 },
        [8021544] = { PtMagicId = 8020103, OdMagicId = 8020109 },
        [8021545] = { PtMagicId = 8020103, OdMagicId = 8020109 },

        -- 三次攻击：每次 +1/3 PT，-1/3 OD 值。
        [8020231] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8020238] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8020239] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        -- 内外圈普通伤害子弹不结算；OD 状态实际发射的 8020340/8020341 才结算三次攻击档收益。
        [8020340] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8020341] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8020338] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021148] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021149] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021150] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021221] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021222] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8021223] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8023642] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8023643] = { PtMagicId = 8020104, OdMagicId = 8020112 },
        [8023644] = { PtMagicId = 8020104, OdMagicId = 8020112 },
    }
    -- OD 拼刀收益：Key 为成功拼刀的 Boss 子弹 ID。
    -- 该表和闪避表独立维护：同一颗子弹被闪避时给闪避值，拼刀成功时给拼刀值。
    self.odParryRewardByMissileId = {
        -- 一次拼刀：+7% PT，-800 OD 万分比。
        [8020231] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8020605] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8021314] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8021708] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8021808] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8021907] = { PtMagicId = 8020101, OdMagicId = 8020040 },
        [8024314] = { PtMagicId = 8020101, OdMagicId = 8020040 },

        -- 8020015 的 OD 近战拼刀：每次 +3.5% PT，-250 OD 万分比。
        [8021545] = { PtMagicId = 8020105, OdMagicId = 8020110 },

        -- 三次拼刀：每次 +1/3 PT，-1/3 OD 值。
        [8021148] = { PtMagicId = 8020106, OdMagicId = 8020113 },
        [8021149] = { PtMagicId = 8020106, OdMagicId = 8020113 },
        [8021150] = { PtMagicId = 8020106, OdMagicId = 8020113 },
    }
    -- 拼刀/斩切成功后短暂记录优先结算标记，避免同一命中随后触发闪避回调时重复结算。
    self.odSpecialRewardGuardByPlayerAndMissile = {}
    self.odSpecialRewardGuardDuration = 0.1
    -- 闪避收益按子弹实例 UUID 一次性结算。同一颗子弹后续被反复闪避时，不再重复增加 PT 或扣除 OD。
    self.odDodgeRewardHandledMissileUUIDSet = {}
    -- 碰撞事件先于 NpcDodge 到达，用玩家与模板 ID 临时定位本次闪避对应的子弹实例 UUID。
    self.odDodgeRewardMissileUUIDByPlayerAndTemplate = {}
    -- 缓存最近一次“拼刀触发前销毁自身子弹”的数据，方便测试时确认子弹 ID、UUID 和双方 Npc 都正确。
    self.lastDestroyOwnMissileBeforeCounterData = nil
    -- 8052 用 805201 作为格挡技能；8020 当前只记录配置，不释放动作。
    self.blockSkillId = 805201
    -- 8052 用 805205 作为格挡反击衔接；8020 当前只记录配置，不释放动作。
    self.blockCounterSkillId = 805205
    -- 8052 用 8052026 作为拼刀主检测 Buff；8020 当前沿用它验证机制链路。
    self.parryMainCheckBuffId = 8052026
    -- 8052 用 8052033 作为拼刀次数层数；8020 当前只记录，不加层数。
    self.parryCountBuffId = 8052033
    -- 8052 拼刀次数达到 2 次后结束；8020 当前只记录，不驱动动作。
    self.parryMaxCount = 2
    -- 8052 的被拼刀动作配置；8020 当前只记录，不释放动作。
    self.parryPhase1SkillId = 805233
    self.parryPhase2SkillId = 805214
    self.parryPhase3SkillId = 805233
    -- 8052 不打断拼刀时会发特效子弹；8020 当前只记录，不发特效。
    self.parryEffectCasterId = 80520150
    self.parryEffectMissileId = 80520521
    -- 8052 用 105234/105233 标记可被拼刀目标；8020 当前沿用它验证机制链路。
    self.beParryMarkerBuffKinds = { 105234, 105233 }
end



-- 激活破韧条。继承 XFightBase 后需要脚本自己处理条的开关。
function XChar8020:InitBreakGauge()
    if not self.isBreakGaugeActive then
        return
    end

    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
end



-- 激活 OD 条。这里只打开系统能力，不驱动任何主动 OD 技能。
function XChar8020:InitOverDrive()
    if not self.isOverDriveActive then
        return
    end

    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end




--#endregion

--#region 索敌与目标缓存





-- 更新自身基础信息，供索敌和外部脚本读取。
function XChar8020:UpdateSelfBaseInfo()
    -- 生命值缓存成百分比，方便外部脚本或后续条件判断直接读取。
    local maxHp = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    local curHp = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life)
    self.hpRate = maxHp > 0 and curHp / maxHp or 0
    -- 同步战斗时间、Npc 自身时间和当前位置。
    self.fightTime = self._proxy:GetFightTime()
    self.npcTime = self._proxy:GetNpcTime(self._uuid)
    self.Pos = self._proxy:GetNpcPosition(self._uuid)
end



-- 每帧刷新索敌，并同步到底层 FightTarget。
function XChar8020:UpdateSearchTarget()
    local target = self:SelectSearchTarget()
    if not target then
        -- 没有目标时清理 FightTarget，避免外部读取到旧目标。
        self:ClearSearchTarget()
        return
    end

    self:UpdateThreatTarget(target)

    if target ~= self.target then
        -- 只设置目标，不调用任何跟随组件，也不做技能释放。
        self.target = target
        self.lastTarget = target
        self._proxy:SetFightTarget(self._uuid, target)
    end

    -- 目标相同也要刷新距离、血量等缓存。
    self:UpdateTargetInfo()
end



-- 索敌优先级：自定义目标 > 警戒范围内最近合法玩家。
function XChar8020:SelectSearchTarget()
    -- 先给特殊需求留一个最高优先级入口；默认函数返回 nil。
    local customTarget = self:CombatLogicCustomSelectTarget()
    if self:CheckTargetValidByNpc(customTarget) then
        return customTarget
    end

    -- 直接使用最近合法玩家作为目标。
    return self:GetNearestPlayerEveryFrame()
end



-- 自定义索敌入口。默认不指定目标，后续需要特殊索敌时重写这个函数即可。
function XChar8020:CombatLogicCustomSelectTarget()
    return nil
end



-- 获取指定范围内的合法玩家。
function XChar8020:GetPlayerListInRange(range, needAlive)
    -- 玩家列表来自底层战斗代理，这里只做范围和存活过滤。
    local npcList = self._proxy:GetPlayerNpcList()
    local result = {}

    for _, npc in pairs(npcList) do
        -- 使用底层距离计算，避免脚本侧自己处理坐标结构。
        local distance = self._proxy:CalcNpcDistance(self._uuid, npc)
        if distance < range then
            if not needAlive or self:CheckTargetValidByNpc(npc) then
                -- needAlive 为 true 时，只收集存活且可选中的玩家。
                table.insert(result, npc)
            end
        end
    end

    return result
end



-- 每帧查找警戒范围内最近的合法玩家。
function XChar8020:GetNearestPlayerEveryFrame()
    -- 这个函数是 8020 当前唯一的默认索敌来源：只找最近玩家，不产生任何移动/攻击行为。
    local playerList = self._proxy:GetPlayerNpcList()
    local nearestTarget = nil
    local nearestDistance = nil

    for _, npc in pairs(playerList) do
        if self:CheckTargetValidByNpc(npc) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, npc)
            if distance <= self.vigilantRange and (not nearestDistance or distance < nearestDistance) then
                nearestDistance = distance
                nearestTarget = npc
            end
        end
    end

    return nearestTarget
end



-- 检查目标是否可作为当前索敌目标。
function XChar8020:CheckTargetValidByNpc(npc)
    -- nil 或 0 都不是合法目标。
    if not npc or npc == 0 then
        return false
    end

    -- 底层对象不存在时不能再继续读状态。
    if not self._proxy:CheckNpc(npc) then
        return false
    end

    -- 濒死、死亡、重启状态都不能作为索敌目标。
    if self._proxy:CheckNpcFullActionState(npc, ENpcAction.Dying, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npc, ENpcAction.Death, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npc, ENpcAction.Revive, -1) then
        return false
    end

    return true
end



-- 更新当前目标的缓存信息。
function XChar8020:UpdateTargetInfo()
    if not self.target then
        return
    end

    -- 目标缓存仅供脚本/外部读取，不参与行为筛选。
    self.targetHpPercent = self._proxy:GetNpcAttribRate(self.target, ENpcAttrib.Life)
    self.targetPos = self._proxy:GetNpcPosition(self.target)
    self.targetDistance = self._proxy:CalcNpcDistance(self._uuid, self.target)

    -- 根据距离参考值标记目标距离段。
    if self.targetDistance <= self.basicDistanceReference[1] then
        self.targetDistanceType = XChar8020.DistanceType.Near
    elseif self.targetDistance <= self.basicDistanceReference[2] then
        self.targetDistanceType = XChar8020.DistanceType.Mid
    elseif self.targetDistance <= self.basicDistanceReference[3] then
        self.targetDistanceType = XChar8020.DistanceType.Far
    else
        self.targetDistanceType = XChar8020.DistanceType.SoFar
    end
end



-- 清理当前索敌目标。
function XChar8020:ClearSearchTarget()
    if not self.target then
        return
    end

    self.target = nil
    self.lastTarget = nil
    self.targetHpPercent = 0
    self.targetPos = nil
    self.targetDistance = 0
    self.targetDistanceType = XChar8020.DistanceType.None
    self._proxy:RemoveFightTarget(self._uuid)
end



function XChar8020:CheckNpcIsPlayer(npc)
    local playerList = self._proxy:GetPlayerNpcList()
    for _, player in pairs(playerList) do
        if player == npc then
            return true
        end
    end

    return false
end



-- 判断某个 Npc 是否是当前技能/索敌目标；对齐 8052 的 CheckNpcIsCurSkillTarget 用途。
function XChar8020:CheckNpcIsCurSkillTarget(npc)
    return npc ~= nil and npc ~= 0 and (npc == self.target or npc == self.lastTarget)
end

--#endregion

--#region 仇恨系统桥接





-- 仇恨系统开关接口。
function XChar8020:SetThreatSystemActive(isActive)
    self.isThreatSystemActive = isActive
end



-- 将当前索敌到的玩家纳入仇恨列表，并设为最高仇恨目标。
function XChar8020:UpdateThreatTarget(target)
    if not self.isThreatSystemActive then
        return
    end

    if not self:CheckTargetValidByNpc(target) or not self:CheckNpcIsPlayer(target) then
        return
    end

    self:TryAddAllPlayerToThreatValueList()
    self:SetMaxThreatTarget(target)
end



-- 搜索场上玩家角色，并加入仇恨值列表。
function XChar8020:TryAddAllPlayerToThreatValueList()
    local playerList = self._proxy:GetPlayerNpcList()
    for _, player in pairs(playerList) do
        self:TryAddNpcToThreatValueList(player)
    end
end



-- 尝试把玩家加入仇恨值列表。
function XChar8020:TryAddNpcToThreatValueList(npc)
    if not self:CheckTargetValidByNpc(npc) or not self:CheckNpcIsPlayer(npc) then
        return false
    end

    if self._proxy:CheckNpcInThreatList(self._uuid, npc) then
        return true
    end

    self:AddNpcToThreatValueList(npc)
    return true
end



-- 通过通用 Magic 将玩家加入仇恨值列表。
function XChar8020:AddNpcToThreatValueList(npc)
    self._proxy:ApplyMagic(self._uuid, npc, self.threatListMagicId, 1)
end



-- 将玩家设置为最高仇恨目标。
function XChar8020:SetMaxThreatTarget(npc)
    if not self:CheckTargetValidByNpc(npc) or not self:CheckNpcIsPlayer(npc) then
        return false
    end

    self._proxy:SetMaxThreatValueNpc(self._uuid, npc)
    return true
end

--#endregion

--#region OverDrive 系统





-- OD 系统开关接口。
function XChar8020:SetOverDriveActive(isActive)
    self.isOverDriveActive = isActive
end



-- 设置 OD 值满。
function XChar8020:SetOverDriveValueFull()
    -- 1000473：通用设置 OD 满值 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000473, 1)
    self.isODValueFull = true
end



-- 设置 OD 值接近满。
function XChar8020:SetOverDriveValueAlmostFull()
    -- 1000481：通用 OD 即将满值提示 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000481, 1)
end



-- 清空 OD 值。
function XChar8020:SetOverDriveValueClear()
    -- 8020014：通过负向 OD 修改走正式 OD Break 触发链路。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020014, 1)
    self.isODValueFull = false
end



-- 锁定 OD 值。
function XChar8020:LockOverDriveValue()
    -- 1000465：通用锁 OD 值 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1)
end



-- 解锁 OD 值。
function XChar8020:UnLockOverDriveValue()
    -- 1000466：通用解锁 OD 值 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1)
end



-- 获取当前 OD 状态。
function XChar8020:GetCurOverDriveState()
    return self.curODState
end



-- 检查当前 OD 状态。
function XChar8020:CheckCurOverDriveState(state)
    return self.curODState == state
end



-- 设置当前 OD 状态。继承 XFightBase 后不做黑板同步，只维护脚本本地状态。
function XChar8020:SetCurOverDriveState(state)
    self.curODState = state
end



-- OD 满事件。
function XChar8020:OnNpcOverDriveFull(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    self.isODValueFull = true
    --[[
    -- 1000465 会阻止满 OD 后立即自动切入 OD，给当前普通技能留下自然收尾的时间。
    -- 已在等待时不重复加锁，避免同一满值事件重复处理。
    if self.isODEnterPending then
        return
    end

    self.isODEnterPending = true
    self:LockOverDriveValue()

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not hasCurrentAction then
        -- 没有技能正在播放时无需等待，直接放行给状态树播放 OD 开局。
        self:EnterPendingOverDrive()
        return
    end

    if self.odEnterImmediateActionIds[currentActionId] then
        -- 左右走和待机不属于需要完整播完的攻击动作，立即打断后进入 OD。
        self._proxy:AbortAction(self._uuid, true)
        self:EnterPendingOverDrive()
        return
    end

    -- 普通技能不打断。记录本次动作，等自然结束回调放行 OD。
    self.pendingODEnterActionId = currentActionId
    print("OD已满，等待当前技能结束后进入OD", currentActionId)
    ]]
end


--[[
-- 将已满的 OD 正式放行。底层会派发 NpcEnterOverDrive，状态树随即跳到 OD启动技能。
function XChar8020:EnterPendingOverDrive()
    if not self.isODEnterPending then
        return
    end

    self.isODEnterPending = false
    self.pendingODEnterActionId = nil
    self:UnLockOverDriveValue()
    print("OD放行，状态树播放OD开局")
end


-- 仅在记录的普通技能自然结束后放行 OD；被其他逻辑打断时不将其误判为技能收尾。
function XChar8020:TryEnterPendingOverDriveAfterAction(skillActionId, isAbort)
    if not self.isODEnterPending
        or self.pendingODEnterActionId ~= skillActionId
        or isAbort then
        return
    end

    self:EnterPendingOverDrive()
end
]]



-- 进入 OD 事件。
function XChar8020:OnNpcEnterOverDrive(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    -- 真正进入 OD 后，满值标记清掉，状态切到 ODState。
    self.isODValueFull = false
    -- 新的一次 OD 阶段开始，允许本阶段首次 PT 倒计时帧事件扣除 15% 最大 OD 值。
    self.isODPowerTimeCountDownCostApplied = false
    -- self.isODEnterPending = false
    -- self.pendingODEnterActionId = nil
    self:SetCurOverDriveState(XChar8020.OverDriveState.ODState)
    self:OnMonsterEnterOverDriveAfter()
end

-- 玩家成功闪避 8020 招式时，根据被闪避的 Boss 子弹发放 OD 阶段收益。
-- SourceUUID 是闪避成功的玩家；AttackerUUID 是被闪避的攻击方；Type == 1 为成功闪避。
-- 为同一位玩家和同一颗 Boss 子弹生成优先级结算 Key。
function XChar8020:GetODRewardGuardKey(playerUUID, missileTemplateId)
    return tostring(playerUUID) .. "_" .. tostring(missileTemplateId)
end

-- 标记本次拼刀已结算。闪避回调在短暂延后结算时会读取该标记并跳过自身收益。
function XChar8020:MarkODSpecialRewardHandled(playerUUID, missileTemplateId)
    if not playerUUID or not missileTemplateId then
        return
    end

    local key = self:GetODRewardGuardKey(playerUUID, missileTemplateId)
    self.odSpecialRewardGuardByPlayerAndMissile[key] = true
    self._proxy:AddTimerTask(self.odSpecialRewardGuardDuration or 0.1, function()
        self.odSpecialRewardGuardByPlayerAndMissile[key] = nil
    end)
end

-- 统一结算 PT 奖励给玩家当前主控角色；传入 OD Magic 时才额外扣减 Boss OD。
-- 仅普通 ODState 可用。
function XChar8020:ApplyODReward(playerUUID, ptMagicId, odMagicId, rewardType, missileTemplateId)
    if not playerUUID
        or not self._proxy:CheckNpc(playerUUID)
        or not self._proxy:IsPlayerNpc(playerUUID) then
        return false
    end

    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.ODState) then
        return false
    end

    local playerMainControlUUID = self._proxy:GetLocalPlayerNpcId()
    self._proxy:ApplyMagic(self._uuid, playerMainControlUUID, ptMagicId, 1)
    if odMagicId then
        self._proxy:ApplyMagic(self._uuid, self._uuid, odMagicId, 1)
    end
    print("OD" .. tostring(rewardType) .. "收益成功：MissileId=" .. tostring(missileTemplateId)
            .. ", PlayerPtMagic=" .. tostring(ptMagicId)
            .. ", BossOdMagic=" .. tostring(odMagicId))
    return true
end

-- 拼刀成功结算。拼刀优先于闪避，按对应子弹的一次/两次/三次拆分 Magic 发放。
function XChar8020:TryApplyODParryReward(playerUUID, missileTemplateId)
    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.ODState) then
        return false
    end

    local rewardConfig = self.odParryRewardByMissileId
        and self.odParryRewardByMissileId[missileTemplateId]
    if not rewardConfig then
        return false
    end

    self:MarkODSpecialRewardHandled(playerUUID, missileTemplateId)
    return self:ApplyODReward(playerUUID, rewardConfig.PtMagicId, rewardConfig.OdMagicId, "拼刀", missileTemplateId)
end

-- 斩切击破进入时仅结算全额 20% PT，不扣除 Boss OD，也不按攻击次数拆分。
-- 释放者仅用于确认本次触发来自玩家；PT 始终交给当前主控角色。
function XChar8020:TryApplyODSlashReward(launcherNpcUUID, triggerMissileTemplateId)
    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.ODState) then
        return false
    end

    return self:ApplyODReward(launcherNpcUUID, 8020102, nil, "斩切", triggerMissileTemplateId)
end

function XChar8020:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)

    -- NpcDodge 事件本身已表示闪避成功；dodgeType 仅表示闪避窗口类型，不能限定为某个数值。
    -- 只处理玩家闪避当前 Boss 的事件，其他单位的闪避事件不进入本模块。
    if attackerUUID ~= self._uuid
        or not self._proxy:IsPlayerNpc(sourceUUID) then
        return
    end

    -- 先记录底层实际回传的子弹 ID，便于核对动作帧事件分支与闪避收益表是否一致。
    print("OD闪避事件：MissileId=" .. tostring(missileTemplateId)
        .. ", DodgeType=" .. tostring(dodgeType))

    local rewardConfig = self.odDodgeRewardByMissileId
        and self.odDodgeRewardByMissileId[missileTemplateId]
    if not rewardConfig then
        return
    end

    -- 只使用本次碰撞刚记录的子弹实例 UUID；读取后立即清理，避免影响下一次同模板子弹的闪避。
    local dodgeGuardKey = self:GetODRewardGuardKey(sourceUUID, missileTemplateId)
    local missileUUID = self.odDodgeRewardMissileUUIDByPlayerAndTemplate[dodgeGuardKey]
    self.odDodgeRewardMissileUUIDByPlayerAndTemplate[dodgeGuardKey] = nil

    if not missileUUID then
        print("OD闪避收益跳过：未找到本次闪避的子弹实例，MissileId=" .. tostring(missileTemplateId))
        return
    end

    if self.odDodgeRewardHandledMissileUUIDSet[missileUUID] then
        print("OD闪避收益跳过：该子弹已结算，MissileId=" .. tostring(missileTemplateId)
            .. ", MissileUUID=" .. tostring(missileUUID))
        return
    end

    -- 首次闪避立刻占用该实例，避免同一颗多段子弹在收益延迟期间再次排队结算。
    self.odDodgeRewardHandledMissileUUIDSet[missileUUID] = true

    print("OD闪避收益检测：MissileId=" .. tostring(missileTemplateId)
        .. ", DodgeType=" .. tostring(dodgeType)
        .. ", MissileUUID=" .. tostring(missileUUID))

    -- 拼刀结果可能和闪避事件同帧到达；延后一小段时间，确保拼刀标记已先写入。
    self._proxy:AddTimerTask(self.odSpecialRewardGuardDuration or 0.1, function()
        local key = self:GetODRewardGuardKey(sourceUUID, missileTemplateId)
        if self.odSpecialRewardGuardByPlayerAndMissile[key] then
            print("OD闪避收益跳过：本次已由拼刀或斩切优先结算，MissileId=" .. tostring(missileTemplateId))
            return
        end

        self:ApplyODReward(sourceUUID, rewardConfig.PtMagicId, rewardConfig.OdMagicId, "闪避", missileTemplateId)
    end)
end

-- 子弹碰撞结果已确定为闪避时，缓存本次对应的子弹实例 UUID。
-- 不改写底层碰撞结果，玩家仍会正常闪避；OnNpcDodge 只据此决定是否结算收益。
function XChar8020:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, hitType)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, hitType)

    if launcherNpcUUID ~= self._uuid
        or not self._proxy:IsPlayerNpc(targetNpcUUID)
        or result ~= EMissileCollideNpcResult.Dodge then
        return
    end

    local isTemplateFound, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not isTemplateFound or not self.odDodgeRewardByMissileId[missileTemplateId] then
        return
    end

    local dodgeGuardKey = self:GetODRewardGuardKey(targetNpcUUID, missileTemplateId)
    self.odDodgeRewardMissileUUIDByPlayerAndTemplate[dodgeGuardKey] = missileUUID
end

-- 子弹生命周期结束后释放一次性收益标记；实例 UUID 只在这颗子弹存活期间有效。
function XChar8020:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)

    if self.odDodgeRewardHandledMissileUUIDSet then
        self.odDodgeRewardHandledMissileUUIDSet[missileUUID] = nil
    end
end



-- OD Break 前事件入口。当前不做行为，保留给后续脚本扩展。
function XChar8020:OnNpcODBreakBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    -- 确认底层已将自身切入 OD Break，供 Unity 日志验证事件链路。
    print("进入Break")
    self:EnsureODBreakEntered(targetUUID)
end



-- 进入 OD Break 事件。
function XChar8020:OnNpcODBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    -- 确认底层已完成 OD Break 进入事件，供 Unity 日志验证事件链路。
    print("进入Break")
    -- 部分流程（例如斩切结束）可能只派发 After；这里补齐 OD Break 初始化和锁韧性。
    self:EnsureODBreakEntered(targetUUID)
end



-- 退出 OD Break 事件。
function XChar8020:OnNpcODExitBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    -- 仅当底层实际发出自身的 OD Break 退出事件时才会打印。
    print("退出OD Break")
    self:OnMonsterExitODBreak()
end



-- 进入 OD 后添加属性 67 的减伤加成；OD Break 会用 8020151 取消该加成。
function XChar8020:OnMonsterEnterOverDriveAfter()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020150, 1)
end

-- Before/After 都可能成为不同流程的首个 OD Break 事件；只允许首次事件完成初始化。
function XChar8020:EnsureODBreakEntered(targetUUID)
    if self:IsInODBreakState() then
        return
    end

    -- OD Break 会独占表现：先停止普通破韧，避免两个状态同时抢占动作。
    self:StopBrokenStateForODBreak()
    -- Start 动作和标记 Buff 由状态树/技能配置触发，Lua 这里只维护本地状态与锁韧性。
    self:MonsterEnterODBreak(targetUUID)
end



-- 进入 OD Break：Start 动作和标记 Buff 由外部配置完成，Lua 只记录等待 Start 结束的状态。
function XChar8020:MonsterEnterODBreak(targetUUID)
    self.isODBreakExitHandled = false
    self.isODBreakHitPlaying = false
    self.isODBreakSpecialHitPlaying = false
    self.isODBreakSpecialHitPending = false
    self.isODBreakUnlockPending = false
    -- OD Break 开始时取消 OD 阶段的属性 67 减伤加成，避免两个阶段的效果叠加。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020151, 1)
    -- OD Break 期间锁定韧性，避免该阶段被普通破韧流程打断。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1)
    -- 进入 OD Break 时仅给自身添加 8020027，用于触发对应的 OD 表现。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020027, 1); self._proxy:ApplyMagic(self._uuid, self._uuid, 8020047, 1) -- 进入 OD Break 时播放并常驻 BuffMA 特效。
    -- 8020042 需要覆盖后台角色：遍历关卡全部 NPC 后按玩家身份过滤。
    for _, playerUUID in pairs(self._proxy:GetNpcList()) do
        if playerUUID ~= 0
            and self._proxy:CheckNpc(playerUUID)
            and self._proxy:IsPlayerNpc(playerUUID)
            and not self._proxy:IsNpcDead(playerUUID) then
            self._proxy:ApplyMagic(self._uuid, playerUUID, 8020042, 1)
        end
    end

    self:SetCurOverDriveState(XChar8020.OverDriveState.BreakStart)
end

-- 判断当前是否由 OD Break 接管表现；普通破韧流程在此期间必须保持静默。
function XChar8020:IsInODBreakState()
    return self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit)
end

-- OD 条清空触发 Break 时，静默收束正在进行的普通破韧，不播放 8020052。
function XChar8020:StopBrokenStateForODBreak()
    local isInBrokenState = self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Hit)
    if not isInBrokenState then
        return
    end

    -- 清除普通破韧的残留状态，避免旧帧事件、受击或计时器重新播放普通破韧表现。
    self.isBreakHitPlaying = false
    -- 标记普通破韧已收束，拦住之后延迟到达的恢复事件，避免补播 8020052。
    self.isBreakExitHandled = true
    self:ClearBreakExtraBackActionState()
    self.isBreakExitPending = false
    self.breakLoopHitMagicIds = {}
    self.breakLoopHitPending = false
    self:SetCurBrokenState(XChar8020.BrokenState.None)
    self._proxy:CanceAllPlayerForceLockTarget()
    self._proxy:RemoveBuff(self._uuid, self.breakNotifyBuffId)
    self._proxy:RemoveBuff(self._uuid, self.breakMarkBuffId)

    -- 打断正在播放的普通破韧动作，随后由状态树继续播放 OD Break Start。
    self._proxy:AbortAction(self._uuid, true)
end



-- 兼容旧接口：OD Break 不再按时间轮询，改由 8020046 的 ODBreakStartEnd 帧事件进入 Loop。
function XChar8020:TryEnterODBreakLoop()
end



-- 进入 OD BreakLoop；Start 结束和受击结束都会回到这里。
function XChar8020:MonsterEnterODBreakLoop()
    if self.odBreakLoopSkill then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self.odBreakLoopSkill)
    end

    self.isODBreakHitPlaying = false
    self.isODBreakSpecialHitPlaying = false
    self:SetCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
end



-- 退出 OD Break：删除 OD Break 标记 Buff，并播放 BreakEnd 动作。
function XChar8020:OnMonsterExitODBreak()
    if self.isODBreakExitHandled then
        return
    end

    self.isODBreakExitHandled = true
    self.isODBreakHitPlaying = false
    self.isODBreakSpecialHitPlaying = false
    self.isODBreakSpecialHitPending = false
    self._proxy:RemoveBuff(self._uuid, self.odBreakMarkBuffId); self._proxy:ApplyMagic(self._uuid, self._uuid, 8020048, 1) -- 进入 OD Break 退出阶段时清除 BuffMA 常驻特效。
    -- 退出动作播放完后再解锁韧性，避免解锁状态抢占 8020048。
    self.isODBreakUnlockPending = true

    if self.odBreakEndSkill then
        self._proxy:AbortAction(self._uuid, true)
        local isSuccess = self._proxy:CastAction(self._uuid, self.odBreakEndSkill)
        print("OD Break退出动作播放结果", self.odBreakEndSkill, isSuccess)
        if not isSuccess then
            -- 退出动作未能启动时立即解锁，避免锁韧性残留。
            self.isODBreakUnlockPending = false
            self:UnlockODBreakGauge()
        end
    else
        -- 没有退出动作配置时，不需要等待动作回调。
        self.isODBreakUnlockPending = false
        self:UnlockODBreakGauge()
    end

    self:SetCurOverDriveState(XChar8020.OverDriveState.None)
    self:OnMonsterExitODBreakAfter()
end



-- 退出 OD Break 后回调。当前为空，后续按 8020 需求扩展。
function XChar8020:OnMonsterExitODBreakAfter()
    -- 当前没有退出 Break 后行为；后续可以在这里接表现、镜头或关卡事件。
end

-- OD Break 退出动作结束后解锁韧性；中断退出动作也必须完成清理。
function XChar8020:FinishODBreakExitAction(actionId)
    if not self.isODBreakUnlockPending
        or actionId ~= self.odBreakEndSkill then
        return
    end

    self.isODBreakUnlockPending = false
    self:UnlockODBreakGauge()
end

-- OD Break 退出后解除锁定削韧限制。
function XChar8020:UnlockODBreakGauge()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1)
end

-- OD Break 特殊受击动作结束后，恢复 OD Break Loop。
function XChar8020:FinishODBreakSpecialHitAction(actionId, isAbort)
    -- 重播 8020062 时，旧动作会因 Abort 结束；该回调不能结束新动作。
    if isAbort then
        return
    end

    if not self.isODBreakSpecialHitPlaying
        or actionId ~= self.odBreakSpecialHitSkill then
        return
    end

    self.isODBreakSpecialHitPlaying = false

    -- OD Break 已退出时由退出流程接管，不能重新进入 Loop。
    local isInODBreak = self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit)
    if not isInODBreak then
        return
    end

    self:MonsterEnterODBreakLoop()
end

-- OD Break 中的 1000703 专用受击：允许在 Start/Loop 阶段抢占当前动作。
-- 专用动作播放期间直接吞掉普通受击；动作结束由回调恢复 OD Break Loop。
function XChar8020:TryCastODBreakSpecialHitActionOnDamage(hitMagicId, isTagTrigger)
    if not isTagTrigger and hitMagicId ~= self.odBreakSpecialHitMagicId then
        return false
    end

    -- 常规 OD Break 受击会临时进入 BreakHit；此时也必须允许 1000703 打断并抢占动作。
    local isInODBreak = self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit)
    if not isInODBreak then
        print("OD Break特殊受击未触发，当前状态", self:GetCurOverDriveState())
        return false
    end

    -- 重复命中特殊 Tag 时同样打断当前 8020062，并从 0.4 秒重新播放。
    local wasSpecialHitPlaying = self.isODBreakSpecialHitPlaying
    self.isODBreakHitPlaying = false
    self._proxy:AbortAction(self._uuid, true)
    local isSuccess = self._proxy:CastActionEx(self._uuid, self.odBreakSpecialHitSkill, 0.4, 1.1)
    print("OD Break特殊受击播放结果", self.odBreakSpecialHitSkill, isSuccess)
    if not isSuccess then
        -- 重播失败时旧动作已被打断，必须回到 Loop，不能遗留播放中状态。
        if wasSpecialHitPlaying then
            self.isODBreakSpecialHitPlaying = false
            self:MonsterEnterODBreakLoop()
        end
        return false
    end

    -- Tag 触发不依赖目标身上的 Buff；仅兼容旧入口时才清除对应 Buff。
    self.isODBreakSpecialHitPlaying = true
    if not isTagTrigger then
        self._proxy:RemoveBuff(self._uuid, self.odBreakSpecialHitMagicId)
    end
    return true
end

--[[ OD Break 特殊攻击标记通过加 Buff 事件送达时，缓存到当前帧末尾再统一处理。 ]] function XChar8020:QueueODBreakSpecialHitMagic(magicId)
    if magicId == self.odBreakSpecialHitMagicId then
        self.isODBreakSpecialHitPending = true
        print("OD Break收到1000703")
    end
end

function XChar8020:FlushODBreakSpecialHitWindow()
    if not self.isODBreakSpecialHitPending then
        return
    end
    self.isODBreakSpecialHitPending = false
    self:TryCastODBreakHitActionOnDamage(self.odBreakSpecialHitMagicId)
end

-- OD Break 受伤入口：优先处理 1000703，其他伤害再按普通受击处理。
function XChar8020:TryCastODBreakHitActionOnDamage(hitMagicId, isTagTrigger)
    -- 特殊动作期间无视普通受击；再次命中特殊 Tag 时允许重播特殊动作。
    if self.isODBreakSpecialHitPlaying then
        if not isTagTrigger and hitMagicId ~= self.odBreakSpecialHitMagicId then
            return true
        end
    end

    if self:TryCastODBreakSpecialHitActionOnDamage(hitMagicId, isTagTrigger) then
        return true
    end

    if not self.odBreakHitSkill then
        return false
    end

    if self.isODBreakHitPlaying then
        return true
    end

    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop) then
        return false
    end

    self.isODBreakHitPlaying = true
    self:SetCurOverDriveState(XChar8020.OverDriveState.BreakHit)
    self._proxy:AbortAction(self._uuid, true)
    local isSuccess = self._proxy:CastAction(self._uuid, self.odBreakHitSkill)
    if not isSuccess then
        self.isODBreakHitPlaying = false
        self:SetCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
    end
    return isSuccess
end

--#endregion

--[[ 斩切状态：8020049 存在时进入 Start/Loop，移除后进入 End。 ]] function XChar8020:GetCurSlashState()
    return self.curSlashState
end

function XChar8020:CheckCurSlashState(state)
    return self.curSlashState == state
end

function XChar8020:SetCurSlashState(state)
    self.curSlashState = state
end

function XChar8020:HasSlashStateMarkBuff()
    return (self._proxy:GetBuffStacks(self._uuid, self.slashStateMarkBuffId) or 0) > 0
end

--[[ 斩切状态：8020049 仅作为待触发标记；Start 由 1000710 受击触发，帧事件切入 Loop。 ]] function XChar8020:UpdateSlashState()
    local hasSlashStateMark = self:HasSlashStateMarkBuff()
    if not hasSlashStateMark then
        self.isSlashStateWaitMarkBuffRemoved = false
        if self:CheckCurSlashState(XChar8020.SlashState.Start)
            or self:CheckCurSlashState(XChar8020.SlashState.Loop) then
            self:ExitSlashState()
        end
        return
    end
    if self.isSlashStateWaitMarkBuffRemoved then
        return
    end
end

function XChar8020:EnterSlashStateStart()
    self.isSlashStateExitHandled = false
    self:SetCurSlashState(XChar8020.SlashState.Start)
    -- 进入斩切击破流程时添加锁定韧性 Magic，避免流程中被普通破韧链路抢占。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1)
    print("进入斩切开始阶段")
    if self.slashStateStartSkill then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self.slashStateStartSkill)
    end
end

function XChar8020:OnSlashStartEnd(eventData)
    if self:CheckCurSlashState(XChar8020.SlashState.Start)
        and self:HasSlashStateMarkBuff()
        and not self.isSlashStateWaitMarkBuffRemoved then
        self:EnterSlashStateLoop()
    end
end

function XChar8020:OnSlashLoopEnd(eventData)
    if not self:CheckCurSlashState(XChar8020.SlashState.Loop) then
        return
    end
    --[[ Loop 主动结束后，等待 8020049 消失，避免同一轮状态重复进入。 ]] self.isSlashStateWaitMarkBuffRemoved = true; self:ExitSlashState()
end

function XChar8020:EnterSlashStateLoop()
    -- 总时长只在首次进入 Loop 时起算，普通受击重播不会刷新这 10 秒。
    if not self.slashStateEndTime then
        self.slashStateEndTime = self.fightTime + 10
    end
    if self.slashStateLoopSkill then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self.slashStateLoopSkill)
    end
    self.isSlashStateHitPlaying = false; self:SetCurSlashState(XChar8020.SlashState.Loop)
    print("进入斩切循环阶段")
end

function XChar8020:ExitSlashState()
    if self.isSlashStateExitHandled then
        return
    end
    self.isSlashStateExitHandled = true; self.isSlashStateHitPlaying = false; self.slashStateEndTime = nil
    -- 斩切击破结束时添加对应的解除 Magic，恢复后续常规韧性处理。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1)
    --[[ 退出斩切状态时强制清除 8020049，避免标记残留导致下一轮状态误触发。 ]] self:SetCurSlashState(XChar8020.SlashState.End); self._proxy:RemoveBuff(self._uuid, self.slashStateMarkBuffId); if self.slashStateEndSkill then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self.slashStateEndSkill)
    end
    print("进入斩切结束阶段")
end

-- 斩切总时长由 Lua 统一维护。普通受击不会重置计时；特殊受击已在前一阶段处理，优先级更高。
function XChar8020:UpdateSlashStateTimeout()
    if not self:CheckCurSlashState(XChar8020.SlashState.Loop)
        or not self.slashStateEndTime
        or self.fightTime < self.slashStateEndTime then
        return
    end

    -- 先添加短暂标记，再打断当前 8020064/8020066，由状态树进入 8020065 收尾。
    self._proxy:ApplyMagic(self._uuid, self._uuid, self.slashStateTimeoutMarkMagicId, 1)
    self._proxy:AbortAction(self._uuid, true)
    self:ExitSlashState()
end

--[[ 自身已有 8020049 标记且命中子弹带 Slash.Trigger 时，打断当前动作并进入斩切 Start。 ]]
function XChar8020:TryEnterSlashStateOnDamage(launcherNpcUUID, triggerMissileTemplateId, isTagTrigger)
    if not isTagTrigger then
        return false
    end
    if not self:HasSlashStateMarkBuff()
        or (not self:CheckCurSlashState(XChar8020.SlashState.None)
            and not self:CheckCurSlashState(XChar8020.SlashState.End)) then
        return false
    end
    print("收到斩切触发")
    self._proxy:AbortAction(self._uuid, true)
    self:EnterSlashStateStart()
    -- 仅在状态真正进入 Start 后结算，重复 Slash.Trigger 命中不会重复发奖。
    self:TryApplyODSlashReward(launcherNpcUUID, triggerMissileTemplateId)
    return true
end

--[[ 斩切 Loop 的普通受击：保留 8020066 配置，表现由状态树播放，SlashHitEnd 回到 Loop。 ]] function XChar8020:TryCastSlashStateNormalHitActionOnDamage()
    if not self:CheckCurSlashState(XChar8020.SlashState.Loop) then
        return false
    end
    if not self.slashStateNormalHitSkill then
        return false
    end
    -- 普通受击表现由状态树播放。即使当前正在播放 8020066，也继续打断，
    -- 由状态树的“失败 -> 自身”跳转重播普通受击。
    self.isSlashStateHitPlaying = true
    -- 为本次斩切普通受击添加状态树识别标记，再打断当前动作进入对应受击节点。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020093, 1)
    self._proxy:AbortAction(self._uuid, true)
    return true
end

-- NpcDamage 早于 MissileHit 时，先延后一帧等待命中子弹 Tag；避免 SlashEnd 同时触发普通受击。
function XChar8020:QueueSlashStateNormalHitActionOnDamage()
    if not self:CheckCurSlashState(XChar8020.SlashState.Loop) then
        return false
    end

    self.pendingSlashStateNormalHitToken = self.pendingSlashStateNormalHitToken + 1
    local hitToken = self.pendingSlashStateNormalHitToken
    self._proxy:AddTimerTask(0, function()
        if hitToken ~= self.pendingSlashStateNormalHitToken then
            return
        end
        self:TryCastSlashStateNormalHitActionOnDamage()
    end)
    return true
end

--[[ 斩切特殊受击：命中 SlashEnd Tag 后，只要 8020049 标记仍在，就立即打断当前技能并进入结束流程。 ]] function XChar8020:TryCastSlashStateSpecialHitActionOnDamage(isTagTrigger)
    if not isTagTrigger or not self:HasSlashStateMarkBuff() then
        return false
    end
    print("收到斩切结束触发")
    -- 取消同一帧已排队的普通受击，确保 SlashEnd 不会添加 8020093。
    self.pendingSlashStateNormalHitToken = self.pendingSlashStateNormalHitToken + 1
    -- Tag 只负责本次命中判定；8020098 用于保留状态树分流所需的短暂标记。
    self._proxy:ApplyMagic(self._uuid, self._uuid, self.slashStateSpecialHitStateTreeMarkMagicId, 1)
    self._proxy:AbortAction(self._uuid, true)
    -- 移除 8020049 并切入 End；结束动作及后续表现完全由状态树决定。
    self:ExitSlashState()
    return true
end

function XChar8020:OnSlashHitEnd(eventData)
    if not self.isSlashStateHitPlaying then
        return
    end
    self.isSlashStateHitPlaying = false
    if self:CheckCurSlashState(XChar8020.SlashState.Loop)
        and self:HasSlashStateMarkBuff()
        and not self.isSlashStateWaitMarkBuffRemoved then
        self:EnterSlashStateLoop()
    end
end

--#region 破韧系统





-- 破韧系统开关接口。
function XChar8020:SetBreakGaugeActive(isActive)
    self.isBreakGaugeActive = isActive
end



-- 清空破韧/OD 通用值的接口，沿用原怪物基类里的通用 Magic。
function XChar8020:SetBreakGaugeClear()
    -- 1000476：通用清破韧/相关条值 Magic，沿用原怪物基类写法。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000476, 1)
end



-- 锁定破韧接口。
function XChar8020:GetCurBrokenState()
    return self.curBrokenState
end



function XChar8020:CheckCurBrokenState(state)
    return self.curBrokenState == state
end



function XChar8020:SetCurBrokenState(state)
    self.curBrokenState = state
end



function XChar8020:EnterBrokenStart()
    if self:IsInODBreakState() then
        return
    end

    -- 进入普通破韧的 Start 阶段，此时已经处于破韧状态，可以消费额外后退 Magic。
    self:SetCurBrokenState(XChar8020.BrokenState.Start)
    -- 破韧开始时，让所有玩家强制锁定当前 Boss 的指定部位。
    self._proxy:SetAllPlayerForceLockToPart(self._uuid, 802001)
    self.isBreakHitPlaying = false
    self.isBreakExitHandled = false
    self.breakMagicPollLogged = false
    self.breakMagicDebugPollCount = 0
    self.breakExtraBackSkillPlaying = false
    self.breakExtraBackActionEndTime = nil
    self.breakExtraBackActionSkillId = nil
    self.isBreakExitPending = false
    self.breakLoopHitMagicIds = {}
    self.breakLoopHitPending = false
    print("进入破韧开始，准备检测额外后退")
end



function XChar8020:EnterBrokenLoop(isActionFinished)
    if self:IsInODBreakState() then
        return
    end

    -- Start 动作结束后进入普通破韧循环，并检查是否有新的额外后退请求。
    -- 特殊受击已自然收尾时直接衔接 Loop，避免再次 AbortAction 短暂回到 Idle。
    -- 进入破韧循环时立即解除 Start 阶段设置的强制部位锁定。
    self._proxy:CanceAllPlayerForceLockTarget()

    if self.breakLoopSkill then
        if not isActionFinished then
            self._proxy:AbortAction(self._uuid, true)
        end
        self._proxy:CastAction(self._uuid, self.breakLoopSkill)
        print("触发切换到LOOP的事件了")
    end

    self.isBreakHitPlaying = false
    self:SetCurBrokenState(XChar8020.BrokenState.Loop)
    self.breakMagicPollLogged = false
    self.breakMagicDebugPollCount = 0
    self.breakExtraBackSkillPlaying = false
    self.breakExtraBackActionEndTime = nil
    self.breakExtraBackActionSkillId = nil
    print("进入破韧持续，准备检测额外后退")
end



-- 检查破韧期间的额外后退 Magic，并播放对应技能。
-- 1000700：破韧小后退，播放 8020060。
-- 1000701：破韧大后退，播放 8020061。
-- 两个 Magic 同时存在时，8020061 优先，并同时清除两个 Magic。
-- 这个函数只在 EnterBrokenStart 和 EnterBrokenLoop 中调用，其他状态不会触发。
function XChar8020:TryCastBreakMagicAction(forcedSkillId)
    if self:IsInODBreakState() then
        return false
    end

    -- Check the extra retreat markers during the broken state.
    local smallBackMagicId = 1000700
    local largeBackMagicId = 1000701
    local smallBackSkillId = 8020060
    local largeBackSkillId = 8020061

    -- 默认不查询旧 Buff；只有兼容开关开启时，才允许旧的 1000700/1000701 入口参与判断。
    local hasSmallBackMagic = false
    local hasLargeBackMagic = false
    local smallBackMagicLevel = 0
    local largeBackMagicLevel = 0
    if self.enableSpecialHitBuffFallback then
        hasSmallBackMagic, smallBackMagicLevel =
            self._proxy:TryQueryBuffLevel(self._uuid, smallBackMagicId)
        hasLargeBackMagic, largeBackMagicLevel =
            self._proxy:TryQueryBuffLevel(self._uuid, largeBackMagicId)
    end

    -- A hit carrying one of these Magic IDs directly selects the matching skill.
    if forcedSkillId == smallBackSkillId then
        hasSmallBackMagic = true
    elseif forcedSkillId == largeBackSkillId then
        hasLargeBackMagic = true
    end

    -- Print only the first few polls to identify query timing without flooding Unity.
    self.breakMagicDebugPollCount = (self.breakMagicDebugPollCount or 0) + 1
    if self.breakMagicDebugPollCount <= 5 then
        print("破韧后退查询", hasSmallBackMagic, smallBackMagicLevel,
            hasLargeBackMagic, largeBackMagicLevel)
    end

    if hasSmallBackMagic then
        print("收到小受击")
    end

    if hasLargeBackMagic then
        print("收到大受击")
    end

    if not hasSmallBackMagic and not hasLargeBackMagic then
        return false
    end

    -- If both markers exist, play the large-retreat skill first.
    local skillId = forcedSkillId
        or (hasLargeBackMagic and largeBackSkillId or smallBackSkillId)
    self._proxy:AbortAction(self._uuid, true)
    local isSuccess
    if skillId == smallBackSkillId or skillId == largeBackSkillId then
        -- Start both retreat actions from 0.4 seconds into their timelines.
        isSuccess = self._proxy:CastActionEx(self._uuid, skillId, 0.4, 1.1)
    else
        isSuccess = self._proxy:CastAction(self._uuid, skillId)
    end
    print("破韧后退技能播放结果", skillId, isSuccess)
    if isSuccess then
        self.breakExtraBackSkillPlaying = true
        -- CastActionEx 的结束点是 1.1 秒；若引擎将该结束通知标为中断，计时兜底仍会切回 Loop。
        self.breakExtraBackActionEndTime = (self.npcTime or self._proxy:GetNpcTime(self._uuid)) + 1.1
        self.breakExtraBackActionSkillId = skillId
    end

    -- Remove markers only after the selected skill has been accepted.
    if isSuccess then
        if hasLargeBackMagic then
            print("大受击已播放")
        else
            print("小受击已播放")
        end

        if self.enableSpecialHitBuffFallback and hasSmallBackMagic then
            self:ClearBreakHitMagic(smallBackMagicId)
        end

        if self.enableSpecialHitBuffFallback and hasLargeBackMagic then
            self:ClearBreakHitMagic(largeBackMagicId)
        end
    end

    return isSuccess
end

-- Remove the current retreat Magic after the current hit has been handled.
function XChar8020:ClearBreakHitMagic(magicId)
    self._proxy:RemoveBuff(self._uuid, magicId)
end

-- 特殊受击动作的统一收尾：清理播放状态，避免旧计时器在重播后错误生效。
function XChar8020:ClearBreakExtraBackActionState()
    self.breakExtraBackSkillPlaying = false
    self.breakExtraBackActionEndTime = nil
    self.breakExtraBackActionSkillId = nil
end

-- CastActionEx 到达指定结束时间时可能回调 isAbort=true。
-- 该兜底只在破韧 Start/Loop 内生效，保证特殊受击结束后能稳定回到破韧 Loop。
function XChar8020:UpdateBreakExtraBackActionFallback()
    local actionEndTime = self.breakExtraBackActionEndTime
    if not actionEndTime or (self.npcTime or 0) < actionEndTime then
        return
    end

    local skillId = self.breakExtraBackActionSkillId
    self:ClearBreakExtraBackActionState()

    if self.isBreakExitPending then
        self:ExitBroken()
        return
    end

    if not (self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop)) then
        return
    end

    print("额外后退计时结束，继续破韧循环", skillId)
    self:EnterBrokenLoop(true)
end

-- Resume broken loop after an extra retreat action exits.
function XChar8020:FinishBreakExtraBackAction(skillId, isAbort)
    -- 重播小/大受击时，旧动作因打断触发的结束回调不能抢先回到破韧循环。
    if isAbort then
        return
    end

    if not self.breakExtraBackSkillPlaying then
        return
    end

    if skillId ~= 8020060 and skillId ~= 8020061 then
        return
    end

    self:ClearBreakExtraBackActionState()
    print("额外后退动作结束", skillId)

    if self.isBreakExitPending then
        self:ExitBroken()
        return
    end

    -- The normal broken-state events own exit handling. If recovery has already
    -- started, OnNpcRecoverBrokenBefore will call ExitBroken and this callback
    -- must not start the loop again.
    local isStillBroken = self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop)
    if not isStillBroken then
        return
    end

    print("额外后退结束，继续破韧循环")
    self:EnterBrokenLoop(true)
end

function XChar8020:OnNpcSkillActionEnd(sourceUUID, skillId, skillActionId, isAbort)
    Base.OnNpcSkillActionEnd(self, sourceUUID, skillId, skillActionId, isAbort)
    if sourceUUID ~= self._uuid then
        return
    end

    self:FinishODBreakSpecialHitAction(skillId, isAbort)
    self:FinishODBreakExitAction(skillId)
    self:FinishBreakExtraBackAction(skillId, isAbort)
    -- OD 延后进入测试逻辑暂时屏蔽。
    -- self:TryEnterPendingOverDriveAfterAction(skillActionId, isAbort)
end

function XChar8020:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    self:FinishODBreakSpecialHitAction(skillActionId, isAbort)
    self:FinishODBreakExitAction(skillActionId)
    self:FinishBreakExtraBackAction(skillActionId, isAbort)
    -- OD 延后进入测试逻辑暂时屏蔽。
    -- self:TryEnterPendingOverDriveAfterAction(skillActionId, isAbort)
end

-- The previous duplicated implementation was kept out of the active method.
-- It is intentionally disabled below for reference only.
--[[
function XChar8020:TryCastBreakMagicActionLegacy()
    -- 将 Magic ID 和技能 ID 集中定义，方便后续改配置。
    local smallBackMagicId = 1000700
    local largeBackMagicId = 1000701
    local smallBackSkillId = 8020060
    local largeBackSkillId = 8020061
    -- 检查自身当前是否拥有对应 Magic。
    local hasSmallBackMagic = self._proxy:CheckBuffByKind(self._uuid, smallBackMagicId)
    local hasLargeBackMagic = self._proxy:CheckBuffByKind(self._uuid, largeBackMagicId)

    if not hasSmallBackMagic and not hasLargeBackMagic then
        -- 没有触发 Magic 时，不打断当前动作，也不释放额外技能。
        return false
    end

    -- 只要存在大后退 Magic，就优先释放 8020061；否则释放 8020060。
    local skillId = hasLargeBackMagic and largeBackSkillId or smallBackSkillId
    -- 先终止当前破韧动作并播放额外后退技能。
    self._proxy:AbortAction(self._uuid, true)
    -- Large retreat has priority when both markers exist.
    local skillId = hasLargeBackMagic and largeBackSkillId or smallBackSkillId
    self._proxy:AbortAction(self._uuid, true)
    local isSuccess = self._proxy:CastAction(self._uuid, skillId)

    -- Remove markers only after the retreat skill was accepted.
    if isSuccess then
        if hasSmallBackMagic then
            self._proxy:RemoveBuff(self._uuid, smallBackMagicId)
        end
        if hasLargeBackMagic then
            self._proxy:RemoveBuff(self._uuid, largeBackMagicId)
        end
    end

    -- 技能释放成功后再清除触发 Magic，避免在技能切换前丢失触发状态。
    -- 两个 Magic 同时存在时，大后退已经优先播放，但两个 Magic 都要清除。
    if isSuccess then
        if hasSmallBackMagic then
            self._proxy:RemoveBuff(self._uuid, smallBackMagicId)
        end
        if hasLargeBackMagic then
            self._proxy:RemoveBuff(self._uuid, largeBackMagicId)
        end
    end

    return isSuccess
end

]]



function XChar8020:ExitBroken()
    if self:IsInODBreakState() then
        return
    end

    if self.isBreakExitHandled then
        return
    end

    -- 韧性条在特殊受击期间回满时，不打断当前动作；由受击结束回调负责继续退出。
    if self.breakExtraBackSkillPlaying then
        self.isBreakExitPending = true
        return
    end

    self.isBreakExitHandled = true
    self.isBreakHitPlaying = false
    self:ClearBreakExtraBackActionState()
    self.isBreakExitPending = false
    self:SetCurBrokenState(XChar8020.BrokenState.End)
    -- 若 Start 阶段被提前打断、尚未进入 Loop，则在这里兜底解除强制部位锁定。
    self._proxy:CanceAllPlayerForceLockTarget()
    self._proxy:RemoveBuff(self._uuid, self.breakNotifyBuffId)
    self._proxy:RemoveBuff(self._uuid, self.breakMarkBuffId)

    if self.breakEndSkill then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self.breakEndSkill)
    end
end



function XChar8020:LockBroken()
    -- 1000469：通用锁破韧 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1)
end



-- 解锁破韧接口。
function XChar8020:UnLockBroken()
    -- 1000470：通用解锁破韧 Magic。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1)
end



-- 破韧前事件：当前只准备入口，后续可在这里追加破韧前处理。
function XChar8020:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    if self:IsInODBreakState() then
        return
    end

    print("破韧前触发")
    self._proxy:ApplyMagic(self._uuid, self._uuid, self.breakNotifyBuffId, 1)
end






-- 破韧后事件：当前只准备入口，后续可在这里追加破韧后处理。
function XChar8020:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    if self:IsInODBreakState() then
        return
    end

    self:EnterBrokenStart()
end






-- 恢复破韧前事件：当前只准备入口，后续可在这里追加恢复前处理。
function XChar8020:OnNpcRecoverBrokenBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    if self:IsInODBreakState() then
        return
    end

    self:ExitBroken()
end






-- 恢复破韧后事件：当前只准备入口，后续可在这里追加恢复后处理。
function XChar8020:OnNpcRecoverBrokenAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:SetCurBrokenState(XChar8020.BrokenState.None)
    self.isBreakHitPlaying = false
end




--#endregion

--#region 技能帧事件队列





-- 技能帧事件入队接口：技能帧里填写的 eventName 会在 Update 中统一消费。
function XChar8020:ActionKeyFrameEventListAdd(eventName, eventData)
    if not eventName or eventName == "" then
        return
    end

    self.actionKeyFrameEventList = self.actionKeyFrameEventList or {}
    self.maxActionKeyFrameEventCount = self.maxActionKeyFrameEventCount or 16
    if #self.actionKeyFrameEventList >= self.maxActionKeyFrameEventCount then
        table.remove(self.actionKeyFrameEventList, 1)
    end

    table.insert(self.actionKeyFrameEventList, {
        EventName = eventName,
        EventData = eventData,
    })
end



-- 技能帧事件消费接口：对齐 8052 的“先收集，再执行”方式。
function XChar8020:HandleActionKeyFrameEventLatest()
    if not self.actionKeyFrameEventList then
        return
    end

    while #self.actionKeyFrameEventList > 0 do
        local eventData = table.remove(self.actionKeyFrameEventList, 1)
        self:HandleActionKeyFrameEvent(eventData.EventName, eventData.EventData)
    end
end



-- 技能帧事件分发接口：只分发白名单中的帧事件，避免事件名误调用其他函数。
function XChar8020:HandleActionKeyFrameEvent(eventName, eventData)
    if not eventName then
        return
    end

    self.lastActionKeyFrameEventData = {
        EventName = eventName,
        EventData = eventData,
    }

    self.customActionKeyFrameEventHandlers = self.customActionKeyFrameEventHandlers or {}
    local handlerName = self.customActionKeyFrameEventHandlers[eventName]
    if not handlerName then
        self:OnCustomActionKeyFrameEvent(eventName, eventData)
        return
    end

    local handler = self[handlerName]
    if type(handler) ~= "function" then
        return
    end

    handler(self, eventData)
end



-- 中文接口：技能帧自定义事件兜底扩展口。默认只记录，不执行动作。
function XChar8020:OnCustomActionKeyFrameEvent(eventName, eventData)
end



-- 生成接口：技能帧事件填 ActionKeyFrameGenerate / GenerateByActionKeyFrame 等名字时会走到这里。
-- 8020050 末帧事件：Start 动作结束后进入破韧循环。
function XChar8020:OnBreakStartEnd(eventData)
    if not self:CheckCurBrokenState(XChar8020.BrokenState.Start) then
        return
    end
    self:EnterBrokenLoop()
end

-- 8020053 末帧事件：常规破韧受击结束后回到破韧循环。
function XChar8020:OnBreakHitEnd(eventData)
    print("chufazhegeshijianle")

    if not self.isBreakHitPlaying then
        return
    end

    if not self:CheckCurBrokenState(XChar8020.BrokenState.Hit) then
        self.isBreakHitPlaying = false
        return
    end

    self:EnterBrokenLoop()
end

-- 8020060/8020061 末帧事件：特殊受击在动作结束前主动切回破韧循环。
-- 与常规受击 BreakHitEnd 分离，避免两类动作共用状态标记造成互相抢占。
function XChar8020:OnBreakHitEndEx(eventData)
    if not self.breakExtraBackSkillPlaying then
        return
    end

    self:ClearBreakExtraBackActionState()
    if self.isBreakExitPending then
        self:ExitBroken()
        return
    end

    if self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop) then
        -- 帧事件在特殊受击结束前触发，需要立即打断并切换 Loop，不能等待动作自然结束。
        self:EnterBrokenLoop()
    end
end






-- 生成接口：技能帧事件填 ActionKeyFrameGenerate / GenerateByActionKeyFrame 等名字时会走到这里。
-- 8020046 末帧事件：OD Break Start 结束后进入 OD Break Loop。
function XChar8020:OnODBreakStartEnd(eventData)
    -- Start 被特殊受击打断后，旧动作残留的帧事件不能抢先切入 Loop。
    if self.isODBreakSpecialHitPlaying then
        return
    end

    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart) then
        return
    end

    self:MonsterEnterODBreakLoop()
end



-- 8020049 末帧事件：OD Break 受击结束后回到 OD Break Loop。
function XChar8020:OnODBreakHitEnd(eventData)
    if not self.isODBreakHitPlaying then
        return
    end

    if not self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit) then
        self.isODBreakHitPlaying = false
        return
    end

    self:MonsterEnterODBreakLoop()
end

-- 8020062 末帧事件：OD Break 特殊受击结束后回到 OD Break Loop。
-- 与常规 OD Break 受击的 ODBreakHitEnd 分离，避免共用播放状态。
function XChar8020:OnODBreakHitEndEx(eventData)
    if not self.isODBreakSpecialHitPlaying then
        return
    end

    self.isODBreakSpecialHitPlaying = false
    if self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
        or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit) then
        self:MonsterEnterODBreakLoop()
    end
end



function XChar8020:GenerateByActionKeyFrame(eventData)
    self:OnGenerateByActionKeyFrame(eventData)
end



-- 中文接口：技能帧触发生成的最终扩展口。配置 NpcId 后会直接生成；没有配置时只保留扩展入口。
function XChar8020:OnGenerateByActionKeyFrame(eventData)
    eventData = eventData or {}

    local generateConfig = eventData.GenerateConfig
    if not generateConfig and eventData.EventName then
        self.actionKeyFrameGenerateConfig = self.actionKeyFrameGenerateConfig or {}
        generateConfig = self.actionKeyFrameGenerateConfig[eventData.EventName]
    end

    if not generateConfig or not generateConfig.NpcId then
        return
    end

    self:GenerateNpcByActionKeyFrameConfig(generateConfig)
end



-- 中文接口：按配置生成 NPC。默认使用自身阵营、当前位置和当前朝向，并缓存生成出的 UUID。
function XChar8020:GenerateNpcByActionKeyFrameConfig(generateConfig)
    if not generateConfig or not generateConfig.NpcId then
        return nil
    end

    local camp = generateConfig.Camp or self._proxy:GetNpcCamp(self._uuid)
    local pos = generateConfig.Pos or self._proxy:GetNpcPosition(self._uuid)
    local rotation = generateConfig.Rotation or self._proxy:GetNpcRotation(self._uuid)
    local isNotSync = generateConfig.IsNotSync
    local uuid = self._proxy:GenerateNpc(generateConfig.NpcId, camp, pos, rotation, isNotSync)

    self.generatedNpcUUIDList = self.generatedNpcUUIDList or {}
    table.insert(self.generatedNpcUUIDList, uuid)
    self.lastGeneratedNpcUUID = uuid
    return uuid
end



-- 以 Boss 当前朝向为基准计算偏移落点，用于位移后从实时位置衔接子弹表现。
function XChar8020:MoveByFacingKeyFrame(angle, distance)
    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    if not selfPosition then
        return
    end

    -- 正 Y 角度按角色朝向顺时针偏移；返回的是世界坐标，可直接作为传送和后续子弹发射位置。
    local targetPosition = self._proxy:GetNpcOffsetPositionByFacing(
        self._uuid,
        { x = 0, y = angle, z = 0 },
        distance
    )
    if not targetPosition then
        -- 读取朝向偏移失败时保留原地，避免帧事件因空坐标报错。
        targetPosition = selfPosition
        print("方向传送：未读取到偏移坐标，原地传送")
    end

    self._proxy:SetNpcPosition(self._uuid, targetPosition, false)
    print("方向传送成功：角度=" .. tostring(angle) .. "，距离=" .. tostring(distance))
end



-- 技能帧事件入口：8052 用它做动作衔接；8020 当前先入队，再统一走预留接口。
function XChar8020:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    -- PT 倒计时是全局技能帧事件：不检查发射者，整次 OD 只允许扣除一次。
    if eventName == "Haru2PowerTimeCountDown" then
        -- PT 倒计时仅在普通 OD 阶段结算；OD Break 和非 OD 阶段的同名帧事件不扣除 OD。
        if not self:CheckCurOverDriveState(XChar8020.OverDriveState.ODState)
            or self.isODPowerTimeCountDownCostApplied then
            return
        end

        -- 先占用本次 OD 的结算资格，防止同帧或后续重复帧事件重复扣除。
        self.isODPowerTimeCountDownCostApplied = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, self.odPowerTimeCountDownCostMagicId, 1)
        print("收到PT信号，扣除15%OD值")
        return
    end

    -- 除 PT 倒计时外，所有帧事件仍只允许 8020 自己发出，避免接管其他单位的动作事件。
    if launcher ~= self._uuid then
        return
    end

    self.customActionKeyFrameEventHandlers = self.customActionKeyFrameEventHandlers or {}
    local hasActionKeyFrameHandler = self.customActionKeyFrameEventHandlers[eventName] ~= nil

    if eventName == "BreakEnd" then
        -- 仅确认事件已到达；必须继续走后面的入队流程，不能在这里截断帧事件链路。
        print("收到了技能事件BreakEnd")
    elseif eventName == "Bianzhao" then
        
        if self._proxy:CheckFightTarget(self._uuid) == true then
           --self._proxy:AbortAction(self._uuid,true)
            print("我接受到了bianzhao事件啊")
        end
    elseif eventName == "CenterArc260" or eventName == "CenterArc110" or eventName == "CenterArc180" then
        -- 三个方向传送事件只属于 8020036，避免同名帧事件影响其他动作。
        if skillActionId ~= 8020036 then
            return
        end

        -- 按原三段方向比例缩小，整段结束后的净后退约为 3m。
        local centerArcConfigByEventName = {
            CenterArc260 = { Angle = 260, Distance = 2.95 },
            CenterArc110 = { Angle = 110, Distance = 2.95 },
            CenterArc180 = { Angle = 180, Distance = 1.48 },
        }
        local centerArcConfig = centerArcConfigByEventName[eventName]
        self:MoveByFacingKeyFrame(centerArcConfig.Angle, centerArcConfig.Distance)
        return
    elseif eventName == "TranslatieCenter" then
        -- 仅传送到当前场地显式命名为 Center 的点位，避免不同关卡复用错误的固定点位 ID。
        print("收到TranslatieCenter技能帧事件")
        local centerPosition = self._proxy:GetSpotByName("Center")
        if not centerPosition
            or (centerPosition.x == 0 and centerPosition.y == 0 and centerPosition.z == 0) then
            -- 场地没有 Center 点位时不改变位置和朝向。
            print("TranslatieCenter：未找到Center点位，取消传送")
            return
        end

        self._proxy:SetNpcPosition(self._uuid, centerPosition, false)
        print("传送成功")

        -- 没有当前技能目标时只做传送，不强行计算朝向，避免空目标导致报错。
        if self._proxy:CheckFightTarget(self._uuid) then
            local targetId = self._proxy:GetFightTargetId(self._uuid)
            local targetPosition = self._proxy:GetNpcPosition(targetId)
            if targetPosition then
                self._proxy:SetNpcFaceToPosition(self._uuid, targetPosition)
            end
        end
        return
    elseif eventName == "发射前方吸附子弹" then
        -- 802000315 会改为发送此事件：仅当前方 140 度、26m 内存在玩家主控角色时，才发射 8020315。
        local targetPlayerUUID = self:GetNearestPlayerForFrontAbsorbMissile()
        if targetPlayerUUID then
            -- Boss 自身处于普通 OD 阶段时，使用对应的 8020316 版本；OD Break 等其他状态仍使用 8020315。
            local missileId = self._proxy:GetNpcOverDriveState(self._uuid) == ENpcOverDriveState.OverDrive
                and 8020316
                or 8020315
            self._proxy:LaunchMissile(self._uuid, targetPlayerUUID, missileId, missileId, 1)
        end
        return
    elseif eventName == "发射脚底旋转子弹" then
        -- 从 Boss 当前 Root（脚底）位置生成 8020349；子弹生命周期内的旋转跟随由 G015 子弹配置控制。
        self:LaunchMissileAtRootPosition(8020349, 8020349)
        return
    elseif eventName == "发射脚底旋转子弹2" then
        -- 第二段复用 8020349 发射配置，改用独立的 8020350 子弹模板。
        self:LaunchMissileAtRootPosition(8020349, 8020350)
        return
    elseif eventName == "发送斩切预警特效" then
        print("发送斩切预警特效")
        -- 向所有存活玩家施加屏幕效果 Magic，确保多人战斗中的每位玩家都能收到提示。
        for _, playerUUID in ipairs(self._proxy:GetPlayerNpcList()) do
            if self._proxy:CheckNpc(playerUUID)
                and self._proxy:IsPlayerNpc(playerUUID)
                and not self._proxy:IsNpcDead(playerUUID) then
                self._proxy:ApplyMagic(self._uuid, playerUUID, 8020155, 1)
            end
        end
        return
    elseif eventName == "将玩家推开1" then
        -- 8020012 的 5m 推开帧事件：在 Boss 当前坐标生成圆形判定子弹。
        -- 8020117 命中玩家后，由 G015 携带的 8020088 以 Boss 为中心向外推开目标。
        local isSuccess = self:LaunchMissileAtSelfPosition(8020117)
        print(isSuccess and "5m推开子弹发射成功" or "5m推开子弹发射失败")
        return
    elseif eventName == "将玩家推开2" then
        -- 8020012 的 10m 推开帧事件：与 5m 版本共用同一推开 Magic，仅扩大命中半径。
        local isSuccess = self:LaunchMissileAtSelfPosition(8020118)
        print(isSuccess and "10m推开子弹发射成功" or "10m推开子弹发射失败")
        return
    elseif eventName == "内圈子弹" then
        -- 技能帧事件名：内圈子弹。
        -- 普通模式的内圈由两枚子弹组成：8020331 和 8020332。
        -- 两枚子弹都从自身当前位置生成，并以自身当前位置作为目标点。
        self:LaunchMissileAtSelfPosition(8020331)
        self:LaunchMissileAtSelfPosition(8020332)
        return
    elseif eventName == "外圈子弹" then
        -- 技能帧事件名：外圈子弹。
        -- 普通模式的外圈由两枚子弹组成：8020336 和 8020337。
        self:LaunchMissileAtSelfPosition(8020336)
        self:LaunchMissileAtSelfPosition(8020337)
        return
    elseif eventName == "内圈子弹OD" then
        -- 技能帧事件名：内圈子弹OD。
        -- OD 模式的内圈由 OD 特效子弹 8020347 和 OD 伤害子弹 8020340 组成。
        self:LaunchMissileAtSelfPosition(8020347)
        self:LaunchMissileAtSelfPosition(8020340)
        return
    elseif eventName == "外圈子弹OD" then
        -- 技能帧事件名：外圈子弹OD。
        -- OD 模式的外圈由 OD 特效子弹 8020348 和 OD 伤害子弹 8020341 组成。
        self:LaunchMissileAtSelfPosition(8020348)
        self:LaunchMissileAtSelfPosition(8020341)
        return
    elseif eventName == "BreakSkill" then
        -- 收到 BreakSkill 技能帧事件后，只强制打断当前技能。
        self._proxy:AbortAction(self._uuid, true)
        return
    elseif eventName == "Interrupt" then
        -- 收到 Interrupt 技能帧事件后，立即强制打断 Boss 当前正在播放的技能。
        -- 事件入口已校验 launcher 为自身，因此不会响应其他单位的同名帧事件。
        self._proxy:AbortAction(self._uuid, true)
        return
    elseif not hasActionKeyFrameHandler then
        return
    end





    -- 缓存最近一次自身技能帧事件，方便确认是否存在格挡/反击衔接事件。
    self.lastParryKeyframeData = {
        EventName = eventName,
        SkillActionId = skillActionId,
        KeyFrameId = keyFrameId,
        SkillId = skillId,
    }
    -- 8052 会把事件加入队列再执行；8020 也先入队，随后在 Update 中统一分发。
    self:ActionKeyFrameEventListAdd(eventName, self.lastParryKeyframeData)
end


-- 在自身当前位置发射一枚子弹。
-- 发射 ID 与子弹 ID 相同，出生点由调用方直接传入。
-- LaunchMissileFromPosToPos 的参数依次为：释放者、发射 ID、子弹 ID、出生点、目标点、等级。
-- 出生点和目标点都使用自身位置，因此子弹会在自身位置生成并以自身位置为目标。
function XChar8020:LaunchMissileAtSelfPosition(missileId)
    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    if not selfPosition then
        -- 无法取得自身位置时不发射子弹，避免向底层传入空坐标。
        return false
    end

    local isSuccess = self._proxy:LaunchMissileFromPosToPos(
        self._uuid,
        missileId,
        missileId,
        selfPosition,
        selfPosition,
        1
    )
    -- 将底层发射结果返回给调用方，方便后续扩展日志或失败处理。
    return isSuccess
end

-- 从 Boss 当前 Root 位置按指定发射配置和子弹模板发射子弹。出生点与目标点相同，避免发射方向改变脚底特效的位置。
-- Root 旋转跟随配置由 G015 的子弹行维护，不在 Lua 中逐帧更新旋转。
function XChar8020:LaunchMissileAtRootPosition(launchId, missileId)
    local rootPosition = self._proxy:GetNpcPosition(self._uuid)
    if not rootPosition then
        return false
    end

    local isSuccess = self._proxy:LaunchMissileFromPosToPos(
        self._uuid,
        launchId,
        missileId,
        rootPosition,
        rootPosition,
        1
    )
    if isSuccess then
        print("脚底旋转子弹发射成功")
    end
    return isSuccess
end


-- 选择前方扇形中最近的有效玩家主控角色，作为 8020315 吸附子弹的发射目标。
function XChar8020:GetNearestPlayerForFrontAbsorbMissile()
    local nearestPlayerUUID = nil
    local nearestDistance = nil

    for _, playerUUID in pairs(self._proxy:GetPlayerNpcList()) do
        if self._proxy:CheckNpc(playerUUID)
            and self._proxy:IsPlayerNpc(playerUUID)
            and not self._proxy:IsNpcDead(playerUUID)
            -- CheckNpcInAngle 的参数是与正前方的最大夹角；总计 140 度扇形，因此左右各取 70 度。
            and self._proxy:CheckNpcInAngle(self._uuid, playerUUID, 70) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, playerUUID)
            if distance <= 26 and (not nearestDistance or distance < nearestDistance) then
                nearestPlayerUUID = playerUUID
                nearestDistance = distance
            end
        end
    end

    return nearestPlayerUUID
end


--#endregion

--#region Parry Missile：子弹碰撞






-- Parry Missile 开关。这里只控制 8020 的脚本侧回调逻辑，不关闭底层系统能力。
function XChar8020:SetParryMissileActive(isActive)
    self.isParryMissileActive = isActive
end



-- 设置是否强制改写本次子弹碰撞结果。
-- success 为 nil 时不改写底层结果；true/false 会写入 SetTriggerCounterContextValue。
function XChar8020:SetForceParryMissileSuccess(success)
    self.forceParryMissileSuccess = success
end



-- 是否与 8020 相关的 Parry Missile 事件。
function XChar8020:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID)
    return triggerNpcUUID == self._uuid or counterNpcUUID == self._uuid
end



-- 修改 Parry Missile 上下文结果。只能在 OnNpcBeforeTriggerCounter 拿到有效 contextId 时调用。
function XChar8020:SetParryMissileContextSuccess(contextId, success)
    if not contextId then
        return
    end

    self._proxy:SetTriggerCounterContextValue(contextId, success)
end








-- 根据 TriggerTag / CounterTag 判断 Parry Missile 类型。
-- 当前 8020 测试链路只放行“触发盒 Sustain + 玩家 Heavy Counter”，其它组合先不继续执行后续逻辑。
function XChar8020:GetParryType(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    -- 某些测试事件可能没有带 Tag，置空表避免 Tag 匹配工具报错。
    triggerTag = triggerTag or {}
    counterTag = counterTag or {}

    -- 只有 Sustain 触发盒碰到 Heavy Counter 时，才认为本次拼刀链路成立。
    local isSustainTrigger = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Heavy })
    print("拼刀Tag判定：Sustain=" .. tostring(isSustainTrigger)
            .. ", HeavyCounter=" .. tostring(isHeavyCounter))
    if isSustainTrigger and isHeavyCounter then
        return ParryType.Break
    end

    -- 没有命中当前指定组合时，记录为无类型，后续逻辑会直接停在这里。
    return ParryType.None
end



-- 将 Parry Missile 类型转成日志文本，方便测试时阅读。
function XChar8020:GetParryTypeName(parryType)
    if parryType == ParryType.Break then
        return "Break"
    elseif parryType == ParryType.UnBreak then
        return "UnBreak"
    elseif parryType == ParryType.Offset then
        return "Offset"
    end
    return "None"
end



-- 统一选择拼刀反馈子弹：常规 OD 中优先使用 8021119，非 OD 时沿用来源子弹的既有映射。
function XChar8020:GetParryFeedbackMissileId(triggerMissileTemplateId)
    if self:CheckCurIsOverDriveForParryTest() then
        return 8021119
    end

    return self.parryFeedbackMissileBySourceId[triggerMissileTemplateId] or 8021118
end
-- 处理 8020 子弹与反制子弹碰撞后的分类结果。
function XChar8020:HandleParryMissileCollisionResult(counterNpcUUID, parryType, triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)
    if parryType == ParryType.None then
        return
    end

    self.lastParryMissileCollisionData = {
        CounterNpcUUID = counterNpcUUID,
        ParryType = parryType,
        ParryTypeName = self:GetParryTypeName(parryType),
        TriggerMissileTemplateId = triggerMissileTemplateId,
        TriggerMissileUUID = triggerMissileUUID,
        TriggerTag = triggerTag,
        CounterTag = counterTag,
    }

    self:OnParryMissileCollision(counterNpcUUID, parryType, triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)
end





-- Parry Missile 碰撞结果扩展口。这里处理指定 Sustain 子弹被玩家 Heavy Counter 碰撞后的删除逻辑。
function XChar8020:OnParryMissileCollision(counterNpcUUID, parryType, triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)
    -- 测试例子：玩家 Heavy Counter 子弹撞到指定 Sustain 子弹时，删除发生碰撞的 8020 子弹。
    if not self:CheckDestroySustainMissileByHeavyCounter(triggerMissileTemplateId, triggerTag, counterTag) then
        return
    end

    if not triggerMissileUUID then
        return
    end

    self.lastDestroyedParryMissileData = {
        CounterNpcUUID = counterNpcUUID,
        ParryType = parryType,
        ParryTypeName = self:GetParryTypeName(parryType),
        TriggerMissileTemplateId = triggerMissileTemplateId,
        TriggerMissileUUID = triggerMissileUUID,
    }
    self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    print("子弹销毁")
end



-- 判断本次碰撞是否命中“指定 Sustain 子弹 + 玩家 Heavy Counter 子弹”的删除规则。
function XChar8020:CheckDestroySustainMissileByHeavyCounter(triggerMissileTemplateId, triggerTag, counterTag)
    if not self.destroyOnHeavyCounterSustainMissileIds
            or not self.destroyOnHeavyCounterSustainMissileIds[triggerMissileTemplateId] then
        return false
    end

    local isSustainTrigger = GameplayTag.CSMatchAnyTag(triggerTag or {}, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag or {}, { EGameplayTag.Missile_Parry_Counter_Heavy })
    return isSustainTrigger and isHeavyCounter
end



-- 拼刀触发前，检查是否需要销毁 8020 自己释放出去的被拼子弹。
-- 这条逻辑以子弹配置 ID 为轴：只有写进 destroyOwnMissileBeforeCounterConfigs 的子弹才会被处理。
-- 当前包含拼剑气表现逻辑；拼近战反馈逻辑只在触发前记录事件，单独处理成功回调。
function XChar8020:TryDestroyOwnMissileBeforeCounter(triggerNpcUUID, counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID, contextId)
    -- 没有子弹 UUID 时无法精确销毁实例，必须直接跳过。
    if not triggerMissileUUID then
        return false
    end

    -- 只销毁 8020 自己作为触发方释放出去的子弹。
    -- counter 方通常是目标或玩家的反制盒，不能在这里被误删。
    if triggerNpcUUID ~= self._uuid then
        return false
    end

    -- 子弹 ID 不在白名单配置里时，不进入销毁逻辑。
    -- 后续新增可拼刀子弹，只需要在 InitRuntimeValue 的配置表里补一条。
    local config = self.destroyOwnMissileBeforeCounterConfigs
            and self.destroyOwnMissileBeforeCounterConfigs[triggerMissileTemplateId]
    if not config then
        return false
    end

    -- 根据来源子弹记录本次使用的表现逻辑名称，便于后续分别扩展两套配置。
    local feedbackLogicName = "拼剑气表现逻辑"
    if self.parryMeleeFeedbackMissileIds[triggerMissileTemplateId] then
        feedbackLogicName = "拼近战反馈逻辑"
    end

    -- 表现和销毁都需要明确的对方单位；对方无效时不处理本次拼刀。
    if not counterNpcUUID or not self._proxy:CheckNpc(counterNpcUUID) then
        return false
    end

    -- 记录本次销毁信息，测试时可以直接确认：是谁触发、碰撞对方是谁、哪颗子弹被删、上下文是什么。
    self.lastDestroyOwnMissileBeforeCounterData = {
        TriggerNpcUUID = triggerNpcUUID,
        CounterNpcUUID = counterNpcUUID,
        TriggerMissileTemplateId = triggerMissileTemplateId,
        TriggerMissileUUID = triggerMissileUUID,
        ContextId = contextId,
        FeedbackLogicName = feedbackLogicName,
    }

    -- 先读取被拼子弹实例的实时位置；角色根部位置不能代表子弹当前高度。
    local missilePositionSuccess, missilePosition = self._proxy:TryGetMissilePositionByUUID(triggerMissileUUID)
    if not missilePositionSuccess or not missilePosition then
        return false
    end

    -- 使用原子弹的实时位置发射反馈子弹，不复用原子弹的发射配置。
    local feedbackMissileId = self:GetParryFeedbackMissileId(triggerMissileTemplateId)
    self._proxy:LaunchMissileFromPosToPos(
            self._uuid,
            feedbackMissileId,
            feedbackMissileId,
            missilePosition,
            missilePosition,
            1)

    self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    print("子弹销毁")
    print("8020 子弹销毁成功：MissileId=" .. tostring(triggerMissileTemplateId)
            .. ", MissileUUID=" .. tostring(triggerMissileUUID)
            .. ", CounterNpcUUID=" .. tostring(counterNpcUUID))

    -- 反馈子弹已在原子弹的实时位置发射；具体 ID 由上面的来源子弹映射决定。

    -- 8021105/8021106/8021107 这组三颗子弹拼刀成功后，销毁子弹与表现必须在同一条链路执行。
    -- 8020028 给自己和对方定帧；8020029 的 FOV 与 8020020 的震屏表现只给对方。
    -- 8020030 的镜头位移只给指定的两组剑气子弹，避免其他拼子弹也产生相机偏移。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020028, 1)
    print("自己添加特效8020028成功")
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8020028, 1)
    print("敌人添加特效8020028成功")
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8020029, 1)
    print("敌人添加特效8020029成功")
    if self.parryCameraOffsetMissileIds[triggerMissileTemplateId] then
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8020030, 1)
        print("敌人添加特效8020030成功")
    end
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8020020, 1)

    -- 拼刀成功并完成双方 Buff 添加后，将目标沿自身到目标的水平
    -- 方向推开 5 米。使用实时坐标和 MoveNpc，不修改子弹发射配置。
    
    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    local targetPosition = self._proxy:GetNpcPosition(counterNpcUUID)
    if selfPosition and targetPosition then
        local offsetX = targetPosition.x - selfPosition.x
        local offsetZ = targetPosition.z - selfPosition.z
        local horizontalDistance = math.sqrt(offsetX * offsetX + offsetZ * offsetZ)

        if horizontalDistance > 0.0001 then
            local pushDistance = 3
            self._proxy:MoveNpc(counterNpcUUID, {
                x = offsetX / horizontalDistance * pushDistance,
                y = 0,
                z = offsetZ / horizontalDistance * pushDistance,
            })
            print("parry target pushed 5m")
            --[[
            print("拼刀成功：目标推开5米")
            ]]
        else
            print("拼刀成功：目标与自身位置重合，无法计算推开方向")
        end
    else
        print("拼刀成功：读取自身或目标位置失败，未执行推开")
    end
    print("敌人添加特效8020020成功")
    -- 剑气拼刀同样是拼刀成功，按对应子弹的次数档位结算，并压过后续可能到达的闪避事件。
    self:TryApplyODParryReward(counterNpcUUID, triggerMissileTemplateId)
    return true
end



-- 近战拼刀反馈不等待底层 NpcCounterSuccess：只要碰撞且 Tag 匹配，就立即按来源子弹执行反馈。
function XChar8020:HandleParryMeleeFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
    -- 普通拼刀成功优先于闪避：先写入优先标记并按该子弹的拆分档位结算。
    self:TryApplyODParryReward(counterNpcUUID, triggerMissileTemplateId)

    -- 近战拼刀反馈固定从 8020 的 HitCaseEX（部位 802001）发射，避免反馈子弹跟随被拼子弹落到地面或远处。
    if triggerMissileUUID then
        local hitCasePosition = self._proxy:GetNpcPartBonePosition(self._uuid, 802001)
        if hitCasePosition then
            local feedbackMissileId = self:GetParryFeedbackMissileId(triggerMissileTemplateId)
            self._proxy:LaunchMissileFromPosToPos(
                self._uuid,
                feedbackMissileId,
                feedbackMissileId,
                hitCasePosition,
                hitCasePosition,
                1
            )
            self._proxy:DestroyMissileByUUID(triggerMissileUUID)
            print("拼近战反馈：已销毁自身子弹并发射反馈子弹，MissileId="
                    .. tostring(triggerMissileTemplateId)
                    .. ", FeedbackMissileId=" .. tostring(feedbackMissileId))
        else
            print("拼近战反馈：未读取到 HitCaseEX 位置，未销毁子弹")
        end
    end

    -- 普通近战拼刀统一只打断 Boss 当前技能，不再按来源子弹额外播放技能。
    self._proxy:AbortAction(self._uuid, true)
    print("拼近战反馈已打断当前技能：MissileId=" .. tostring(triggerMissileTemplateId))

    -- 所有近战拼刀成功后立即给 Boss 添加统一标记 Buff，供后续状态或表现读取。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020095, 1)
    print("近战拼刀成功：Boss添加8020095成功")

    -- 所有近战拼刀子弹在成功后都延迟添加同一组反馈 Buff。
    local commonDelayedMagicConfig = self.parryMeleeCommonDelayedMagicConfig
    if commonDelayedMagicConfig then
        self._proxy:AddTimerTask(commonDelayedMagicConfig.Delay or 0, function()
            if not self._proxy:CheckNpc(self._uuid) then
                return
            end

            for _, magicId in ipairs(commonDelayedMagicConfig.SelfMagicIds) do
                self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
                print("自己延迟添加特效" .. tostring(magicId) .. "成功")
            end

            if counterNpcUUID
                and self._proxy:CheckNpc(counterNpcUUID)
                and self._proxy:IsPlayerNpc(counterNpcUUID) then
                for _, magicId in ipairs(commonDelayedMagicConfig.PlayerMagicIds) do
                    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, magicId, 1)
                    print("玩家延迟添加特效" .. tostring(magicId) .. "成功")
                end
            end
        end)
    end
end



-- 无反馈近战拼刀仅保留子弹与通用 Buff 表现：不打断 Boss，也不添加 8020095 状态标记。
function XChar8020:HandleParryMeleeNoFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
    -- 无反馈近战拼刀仍属于拼刀成功，按对应子弹的次数档位结算。
    self:TryApplyODParryReward(counterNpcUUID, triggerMissileTemplateId)

    -- 无反馈近战拼刀统一从 Boss 的 HitCaseEX 实时位置发射反馈子弹。
    if triggerMissileUUID then
        local feedbackPosition = self._proxy:GetNpcPartBonePosition(self._uuid, 802001)

        if feedbackPosition then
            local feedbackMissileId = self:GetParryFeedbackMissileId(triggerMissileTemplateId)
            self._proxy:LaunchMissileFromPosToPos(
                self._uuid,
                feedbackMissileId,
                feedbackMissileId,
                feedbackPosition,
                feedbackPosition,
                1
            )
            self._proxy:DestroyMissileByUUID(triggerMissileUUID)
            print("无反馈近战拼刀：已销毁自身子弹并发射反馈子弹，MissileId="
                    .. tostring(triggerMissileTemplateId) .. ", FeedbackMissileId=" .. tostring(feedbackMissileId))
        else
            print("无反馈近战拼刀：未读取到 HitCaseEX 位置，未销毁子弹")
        end
    end

    -- 无反馈拼刀的通用 Buff 立即添加；不添加 8020095，也不播放或打断技能。
    local commonDelayedMagicConfig = self.parryMeleeCommonDelayedMagicConfig
    if commonDelayedMagicConfig then
        for _, magicId in ipairs(commonDelayedMagicConfig.SelfMagicIds) do
            self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
            print("自己添加特效" .. tostring(magicId) .. "成功")
        end

        if counterNpcUUID
            and self._proxy:CheckNpc(counterNpcUUID)
            and self._proxy:IsPlayerNpc(counterNpcUUID) then
            for _, magicId in ipairs(commonDelayedMagicConfig.PlayerMagicIds) do
                self._proxy:ApplyMagic(self._uuid, counterNpcUUID, magicId, 1)
                print("玩家添加特效" .. tostring(magicId) .. "成功")
            end
        end
    end
end



-- Parry Missile 触发前。这里是最关键的预留口：可读双方 Tag、触发盒、contextId，并决定是否改写结果。
function XChar8020:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- 子弹碰撞前入口日志：先把底层给到的关键参数全部打出来，方便确认事件是否进入 8020。
    print("8020 子弹碰撞前成功：TriggerNpcUUID=" .. tostring(triggerNpcUUID)
            .. ", CounterNpcUUID=" .. tostring(counterNpcUUID)
            .. ", MissileId=" .. tostring(triggerMissileTemplateId)
            .. ", MissileUUID=" .. tostring(triggerMissileUUID)
            .. ", Target=" .. tostring(self.target)
            .. ", LastTarget=" .. tostring(self.lastTarget)
            .. ", ContextId=" .. tostring(contextId))

    -- 只保留与 8020 自己相关的事件，避免其他怪物/玩家的子弹碰撞事件污染测试。
    if not self.isParryMissileActive or not self:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID) then
        return
    end

    -- 只要求 8020 是触发方；反制方不再限制为当前目标，方便验证所有与自身子弹相关的拼刀碰撞。
    if triggerNpcUUID ~= self._uuid then
        return
    end

    -- 缓存触发前事件的全部关键参数，方便测试时检查双方 UUID、Tag、触发盒和上下文。
    self.lastParryMissileData = {
        TriggerNpcUUID = triggerNpcUUID,
        CounterNpcUUID = counterNpcUUID,
        TriggerTag = triggerTag,
        CounterTag = counterTag,
        TriggerMissileTemplateId = triggerMissileTemplateId,
        TriggerMissileUUID = triggerMissileUUID,
        ContextId = contextId,
    }
    -- 记录本次事件按 Tag 判断出的 Parry Missile 类型，只用于测试观察。
    self.lastParryMissileType = self:GetParryType(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    -- 只有命中“Missile.Parry.Trigger.Sustain + Missile.Parry.Counter.Heavy”后，才继续执行后续销毁链路。
    if self.lastParryMissileType ~= ParryType.Break then
        return
    end
    print("匹配成功")

    -- 无反馈近战拼刀：保留子弹与通用 Buff 反馈，但不打断 Boss，也不添加 8020095。
    if self.parryMeleeNoFeedbackMissileIds[triggerMissileTemplateId] then
        self:HandleParryMeleeNoFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
        return
    end

    -- 近战反馈逻辑与剑气一致：碰撞且 Tag 匹配后立即反馈，不等待底层成功回调。
    if self.parryMeleeFeedbackMissileIds[triggerMissileTemplateId] then
        self:HandleParryMeleeFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
        return
    end

    -- 8020 指定子弹的拼刀销毁逻辑。
    -- 这里已经确认触发方是自己且 Tag 组合成立；函数内部还会按子弹 ID 白名单再做一次保护。
    self:TryDestroyOwnMissileBeforeCounter(
            triggerNpcUUID,
            counterNpcUUID,
            triggerMissileTemplateId,
            triggerMissileUUID,
            contextId)

    -- Parry Missile 只处理 8020 发出的子弹与反制子弹的碰撞结果，不再进入 NPC 受伤或格挡链。
    self:HandleParryMissileCollisionResult(counterNpcUUID, self.lastParryMissileType,
            triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)

    -- 如需临时强制成功/失败，可通过配置 forceParryMissileSuccess 改写底层上下文结果。
    if self.forceParryMissileSuccess ~= nil then
        self:SetParryMissileContextSuccess(contextId, self.forceParryMissileSuccess)
    end

    -- 预留扩展回调：当前为空，后续如果 8020 要接正式表现可以从这里扩展。
    self:OnParryMissileBefore(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end



-- Parry Missile 触发后。
function XChar8020:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    -- 触发后只关心 8020 自己作为触发方的事件。
    if not self.isParryMissileActive or triggerNpcUUID ~= self._uuid then
        return
    end

    -- 预留扩展回调：当前为空，正式表现后续再接。
    self:OnParryMissileAfter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



-- 本端 Parry Missile 成功。
function XChar8020:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    if not self.isParryMissileActive or not self:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID) then
        return
    end

    -- 预留扩展回调：当前为空，正式表现后续再接。
    self:OnParryMissileSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



-- 以下是给 8020 后续扩展的空回调。Parry Missile 在理解和命名上都走这一组接口。
function XChar8020:OnParryMissileBefore(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end



function XChar8020:OnParryMissileAfter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



function XChar8020:OnParryMissileSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

--#endregion

--#region NPC 受伤


-- 伤害计算前入口：当前只转发到预留扩展口，不改写伤害。
function XChar8020:BeforeDamageCalc(eventArgs)
    Base.BeforeDamageCalc(self, eventArgs)
    self:OnNpcDamageBefore(eventArgs)
end



-- 修改伤害计算前入口：当前只转发到预留扩展口，不改写伤害。
function XChar8020:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self:OnNpcDamageBeforeChange(eventArgs)
end



-- 受伤前扩展口。需要改写伤害时，通过 eventArgs.ContextId 调底层 SetBeforeDamageMagicContext。
function XChar8020:OnNpcDamageBefore(eventArgs)
end



-- 修改伤害前扩展口。当前为空，后续按 8020 需求接入。
function XChar8020:OnNpcDamageBeforeChange(eventArgs)
end



--[[ 旧 Buff ID 入口默认关闭；特殊受击改由子弹命中事件读取子弹模板 Tag。 ]] function XChar8020:QueueSpecialHitMagic(magicId)
    if not self.enableSpecialHitBuffFallback then
        return false
    end

    if magicId == 1000700 or magicId == 1000701 then
        if self:CheckCurBrokenState(XChar8020.BrokenState.Start)
            or self:CheckCurBrokenState(XChar8020.BrokenState.Loop) then
            self:QueueBreakLoopHitMagic(magicId)
            return true
        end
        return false
    end
    if magicId == self.odBreakSpecialHitMagicId then
        if self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakStart)
            or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakLoop)
            or self:CheckCurOverDriveState(XChar8020.OverDriveState.BreakHit) then
            self:QueueODBreakSpecialHitMagic(magicId)
            return true
        end
        return false
    end
    return false
end

-- 受伤入口：对齐 8052 的 OnNpcDamageEvent 检测，但这里只保留检测，不释放反击动作。
function XChar8020:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    -- 只关心 8020 自己受伤；其他单位受伤不参与 8020 的弹刀测试。
    if targetId ~= self._uuid then
        return
    end

    -- 缓存本次受伤数据，方便确认是谁打到了 8020、由哪个 Magic/Skill 触发。
    self.lastNpcDamageData = {
        LauncherId = launcherId,
        TargetId = targetId,
        MagicId = magicId,
        SkillId = skillId,
    }

    if self:QueueSpecialHitMagic(magicId) then
        return
    end

    if self:QueueSlashStateNormalHitActionOnDamage() then
        return
    end

    local isInBrokenStartOrLoop = self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop)
    if isInBrokenStartOrLoop then
        if self:CheckCurBrokenState(XChar8020.BrokenState.Start) then
            -- Start 阶段只响应 1000700/1000701；普通受击仍等待进入 Loop 后处理。
            return
        end

        if self.breakExtraBackSkillPlaying then
            -- Ignore ordinary hits while a special retreat reaction is playing.
            return
        end

        -- Defer the decision until all same-window hit Magics are collected.
        self:QueueBreakLoopHitMagic(magicId)
        return
    end

    if self:TryCastBreakHitActionOnDamage(magicId) then
        return
    end

    if self:TryCastODBreakHitActionOnDamage(magicId, false) then
        return
    end

    -- 8052 在这里会尝试释放格挡；8020 当前只继续检测链路。
    if self:CheckBlockNpc(launcherId) then
        self:BlockToNpc(launcherId)
    end
end

-- 子弹命中入口：特殊受击 Tag 读取命中子弹所属配置表的模板 Tag，不能读取伤害 MagicTags。
function XChar8020:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)

    if targetNpcUUID ~= self._uuid or not missileUUID then
        return
    end

    local isTemplateFound, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not isTemplateFound or not missileTemplateId then
        print("特殊受击：未找到命中子弹模板")
        return
    end

    local missileTags = self._proxy:GetMissileTemplateTags(missileTemplateId)
    if not missileTags then
        return
    end

    -- 同时存在大小受击 Tag 时，大受击优先。
    if self:ContainsGameplayTag(missileTags, self.breakLargeHitTag) then
        print("破韧特殊受击：命中子弹模板匹配大受击 Tag，MissileId=" .. tostring(missileTemplateId))
        self:TryCastBreakHitActionOnDamage(1000701)
        return
    end

    if self:ContainsGameplayTag(missileTags, self.breakSmallHitTag) then
        print("破韧特殊受击：命中子弹模板匹配小受击 Tag，MissileId=" .. tostring(missileTemplateId))
        self:TryCastBreakHitActionOnDamage(1000700)
        return
    end

    if self:ContainsGameplayTag(missileTags, self.odBreakSpecialHitTag) then
        print("OD Break特殊受击：命中子弹匹配 Tag，MissileId=" .. tostring(missileTemplateId))
        self:TryCastODBreakHitActionOnDamage(nil, true)
        return
    end

    if self:ContainsGameplayTag(missileTags, self.slashStateEnterTag) then
        print("斩切触发：命中子弹匹配 Trigger Tag，MissileId=" .. tostring(missileTemplateId))
        self:TryEnterSlashStateOnDamage(launcherNpcUUID, missileTemplateId, true)
        return
    end

    if self:ContainsGameplayTag(missileTags, self.slashStateSpecialHitTag) then
        print("斩切特殊受击：命中子弹匹配 SlashEnd Tag，MissileId=" .. tostring(missileTemplateId))
        self:TryCastSlashStateSpecialHitActionOnDamage(true)
    end
end

--#region Block：格挡与反击



-- 检查是否满足“自己受伤后触发格挡/拼刀检测”的基础条件，对齐 8052 的 CheckBlockNpc。
-- 破韧循环中受伤时播放破韧受击动作，动作结束由 BreakHitEnd 帧事件切回 Loop。
function XChar8020:TryCastBreakHitActionOnDamage(hitMagicId)
    if self:IsInODBreakState() then
        return false
    end

    local isInBrokenStartOrLoop = self:CheckCurBrokenState(XChar8020.BrokenState.Start)
        or self:CheckCurBrokenState(XChar8020.BrokenState.Loop)
    if not isInBrokenStartOrLoop then
        return false
    end

    -- 破韧 Start/Loop 的特殊受击优先级：大受击 > 小受击；普通受击只在 Loop 中处理。
    if hitMagicId == 1000701 then
        return self:TryCastBreakMagicAction(8020061)
    end

    if hitMagicId == 1000700 then
        return self:TryCastBreakMagicAction(8020060)
    end

    if self:CheckCurBrokenState(XChar8020.BrokenState.Start) then
        return false
    end

    -- Do not let normal broken-hit handling interrupt an extra retreat skill.
    if self.breakExtraBackSkillPlaying then
        return true
    end

    if self.isBreakHitPlaying then
        return true
    end

    -- Only ordinary hits reach the self-owned extra-retreat Magic check.
    if self:TryCastBreakMagicAction() then
        return true
    end

    if not self.breakHitSkill then
        return false
    end

    self.isBreakHitPlaying = true
    self:SetCurBrokenState(XChar8020.BrokenState.Hit)
    self._proxy:AbortAction(self._uuid, true)
    local isSuccess = self._proxy:CastAction(self._uuid, self.breakHitSkill)
    if not isSuccess then
        self.isBreakHitPlaying = false
        self:SetCurBrokenState(XChar8020.BrokenState.Loop)
    end
    return isSuccess
end

-- Collect hit Magics first, then resolve one BrokenLoop reaction by priority.
function XChar8020:QueueBreakLoopHitMagic(magicId)
    self.breakLoopHitMagicIds = self.breakLoopHitMagicIds or {}
    table.insert(self.breakLoopHitMagicIds, magicId)
    self.breakLoopHitPending = true
end

function XChar8020:FlushBreakLoopHitWindow()
    if not self.breakLoopHitPending then
        return
    end

    self.breakLoopHitPending = false
    local hitMagicIds = self.breakLoopHitMagicIds or {}
    self.breakLoopHitMagicIds = {}

    local hasLargeHit = false
    local hasSmallHit = false
    for _, magicId in ipairs(hitMagicIds) do
        if magicId == 1000701 then
            hasLargeHit = true
        elseif magicId == 1000700 then
            hasSmallHit = true
        end
    end

    if hasLargeHit then
        self:TryCastBreakHitActionOnDamage(1000701)
    elseif hasSmallHit then
        self:TryCastBreakHitActionOnDamage(1000700)
    else
        self:TryCastBreakHitActionOnDamage(nil)
    end
end








function XChar8020:CheckBlockNpc(npc)
    local angle = 135

    -- 8052 要求攻击者是当前目标；8020 当前只维护 FightTarget 缓存，也沿用这个判断。
    if npc ~= self.target then
        return false
    end

    -- 攻击者无效、死亡或不可作为目标时，不认为可触发弹刀测试链路。
    if not self:CheckTargetValidByNpc(npc) then
        return false
    end

    -- 8052 要求目标在 3.5 米内；8020 只做距离判断，不释放动作。
    if self._proxy:CalcNpcDistance(self._uuid, npc) > 3.5 then
        return false
    end

    -- 8052 要求格挡技能 CD 完成；8020 没有接技能 CD 系统，测试阶段视为通过。
    if not self:CheckBlockSkillCdDone() then
        return false
    end

    -- 8052 要求目标在正面角度内。
    if not self._proxy:CheckNpcInAngle(self._uuid, npc, angle) then
        return false
    end

    -- 条件通过时只代表“可以继续测试”，不代表已经播放任何格挡动作。
    return true
end



-- 8020 当前没有接 8052 的技能 CD 系统，格挡 CD 检查先恒定通过。
function XChar8020:CheckBlockSkillCdDone()
    return true
end



-- 8052 这里会释放 805201 格挡；8020 测试阶段不播放表现。
function XChar8020:BlockToNpc(triggerNpc)
end



-- 8052 的 ParryConnect 会释放格挡反击；8020 测试阶段不播放表现。
function XChar8020:BlockConnect()
end

--#endregion



-- 加 Buff 入口：对齐 8052 的 OnNpcAddBuffEvent 检测，但这里只保留检测，不释放被拼刀动作。
function XChar8020:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    -- 旧 Buff 入口由兼容开关控制；当前默认关闭，特殊受击仅由伤害 MagicTags 驱动。
    if npcUUID == self._uuid and self:QueueSpecialHitMagic(buffId) then
        return
    end

    -- 8052 只检查自己施加出去的 Buff；8020 当前也沿用这个过滤，避免其他来源误触发测试日志。
    if casterNpcUUID ~= self._uuid then
        return
    end

    -- 缓存本次加 Buff 数据，方便确认是否命中了拼刀主检测 Buff。
    self.lastNpcDamageBuffData = {
        CasterNpcUUID = casterNpcUUID,
        NpcUUID = npcUUID,
        BuffId = buffId,
        BuffUUId = buffUUId,
    }
    -- 继续走 8052 同款 Buff 检测链路；当前不播动作。
    self:ParryMainLogic(npcUUID, buffId)
end



-- Buff 触发的拼刀主检测。
function XChar8020:ParryMainLogic(npcUUID, buffId)
    -- 只有命中主检测 Buff，且目标身上带有 8052 同款被拼刀标记时，才继续往下走检测链路。
    if buffId == self.parryMainCheckBuffId and self:CheckBeParryByNpc(npcUUID) then
        self:BeParryByNpc(npcUUID)
    end
end



-- 对齐 8052：目标身上有 105234 或 105233 时认为可触发被拼刀检测。
function XChar8020:CheckBeParryByNpc(npc)
    -- 目标不存在时直接跳过，避免测试过程中空 UUID 报错。
    if not self._proxy:CheckNpc(npc) then
        return false
    end

    -- 逐个检查 8052 使用的被拼刀标记 Buff。
    for _, buffKind in ipairs(self.beParryMarkerBuffKinds) do
        if self._proxy:CheckBuffByKind(npc, buffKind) then
            return true
        end
    end
    -- 没有任何标记 Buff 时，不进入被拼刀测试链路。
    return false
end



-- 8052 这里会选择 805233/805214 等动作；8020 测试阶段不播放表现。
function XChar8020:BeParryByNpc(triggerNpc)
    -- 记录 8052 原本会使用的拼刀次数层数，但不实际 ApplyMagic。
    local nextCount = (self.lastParryTestCount or 0) + 1
    self.lastParryTestCount = nextCount

    -- 8052 一阶段会直接小受击；8020 只记录原本会走的动作。
    if self:CheckCurPhaseForParryTest() <= 1 and (not self:CheckIsOnSoftFuryForParryTest()) and (not self:CheckCurIsOverDriveForParryTest()) then
        self:HandleBeParry(self.parryPhase1SkillId, triggerNpc)
        return
    end

    -- 8052 二阶段/OD/软狂暴会根据拼刀次数选择反击或结束；8020 只记录分支。
    if nextCount >= self.parryMaxCount then
        self:HandleBeParry(self.parryPhase3SkillId, triggerNpc)
        return
    end

    self:HandleBeParry(self.parryPhase2SkillId, triggerNpc)
end



-- 8020 当前没有 8052 的阶段系统，测试阶段默认按一阶段处理。
function XChar8020:CheckCurPhaseForParryTest()
    return 1
end



-- 8020 当前没有软狂暴系统，测试阶段默认不处于软狂暴。
function XChar8020:CheckIsOnSoftFuryForParryTest()
    return false
end



-- 8020 当前只维护最小 OD 状态，测试阶段按已有 OD 状态判断。
function XChar8020:CheckCurIsOverDriveForParryTest()
    return self.curODState == XChar8020.OverDriveState.ODState
end



-- 被拼刀处理占位：当前不播放动作，便于后续接正式表现。
function XChar8020:HandleBeParry(skill, npc)
end

--#endregion

--#region 技能打断测试

-- 测试 AbortAction 对状态树动作任务的实际反馈：8020012 播放至三秒后主动打断。
function XChar8020:UpdateInterruptSkillTest()
    if not self.interruptSkillTestEnabled then
        return
    end

    local actionId = self.interruptSkillTestActionId
    if not self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
        return
    end

    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if castId < 0 or castId == self.interruptSkillTestInterruptedCastId then
        return
    end

    local success, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not success or elapsedTime < self.interruptSkillTestTime then
        return
    end

    -- 使用强制打断，确保本次测试不会受动作自身可打断窗口影响。
    self._proxy:AbortAction(self._uuid, true)
    self.interruptSkillTestInterruptedCastId = castId
    print("8020012三秒打断测试：已打断")
end

--#endregion

--#region 通用工具





-- 给范围内玩家挂 Magic 的工具接口，供破韧/OD 通用流程使用。
function XChar8020:ApplyMagicToPlayerInRange(magicId, level, range)
    -- 只遍历玩家，避免误给非玩家单位挂玩家侧 Magic。
    local playerList = self._proxy:GetPlayerNpcList()
    for _, player in pairs(playerList) do
        if self._proxy:CheckNpc(player) and self._proxy:CalcNpcDistance(self._uuid, player) <= range then
            -- 只给范围内有效玩家挂 Magic。
            self._proxy:ApplyMagic(self._uuid, player, magicId, level)
        end
    end
end

--#endregion

return XChar8020
