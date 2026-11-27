local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

---Haru20 怪物标准编写模板。
---本文件集中列出具体怪物通常需要关心的生命周期与事件扩展接口。
---使用时可以继承本模板，也可以将所需接口复制到具体 Char_xxxx 脚本中。
---不要覆写 XHaru20MonsterBase 的 OnNpc... 引擎事件入口，避免截断 UUID 过滤和模块分发。
---@class XHaru20MonsterCopyBase : XHaru20MonsterBase
local XHaru20MonsterCopyBase = XClass(Base, "XHaru20MonsterCopyBase")

-- region 基础生命周期

---脚本初始化入口。
---Base.ScriptInit 会依次执行 Awake、Config 和 HaruInit，并在其中调用本模板的扩展接口。
---确实需要等所有 Base 模块初始化完成后才创建的怪物专属变量，可以写在父类调用之后。
function XHaru20MonsterCopyBase:ScriptInit()
    Base.ScriptInit(self)

    -- 在这里创建必须晚于 Base 模块初始化的怪物专属变量。
end

---每帧更新入口。
---Base.Update 会处理时间、首帧 OnFirstUpdate、模块更新，并在最后调用 OnUpdate。
---@param dt number 当前帧间隔
function XHaru20MonsterCopyBase:Update(dt)
    Base.Update(self, dt)
end

---Awake 扩展口：用于创建怪物专属运行变量和默认值。
---此时不要执行 Magic、注册事件或调用依赖模块已安装的接口。
function XHaru20MonsterCopyBase:OnAwake()
    Base.OnAwake(self)

    -- 示例位置：self.customValue = 0
end

---Config 扩展口：用于调整模块配置。
---这里只保存配置，不执行 Magic 或事件效果。
function XHaru20MonsterCopyBase:OnConfig()
    Base.OnConfig(self)

    -- 示例位置：self.moduleConfigs.OverDriveModule.EnterMagicIds = {}
    -- 需要使用怪物专用闪避状态时开启；该模块默认关闭。
    -- self.moduleConfigs.MonsterDodgeStateModule.Enabled = true
    -- 需要使用怪物专用格挡状态时开启；该模块默认关闭。
    -- self.moduleConfigs.MonsterBlockStateModule.Enabled = true

    -- 弹刀模块默认开启，两条路径独立判定，满足其中一条即可，不要求同时满足。
    -- 不写以下配置就沿用 Base 默认值；需要改标签时，直接替换对应列表。
    -- local parry = self.moduleConfigs.CounterModule
    -- parry.BuffHitEnabled = true
    -- parry.MissileCollisionEnabled = true
    -- parry.BuffKind = 1000544 -- 窗口 Buff 类型，任意配置 ID 的 Buff 带有此 Kind 即可。
    -- parry.TriggerTags = { EGameplayTag.Missile_Parry_Trigger_Interrupt }
    -- parry.CounterTags = { EGameplayTag.Missile_Parry_Counter_Heavy }
    -- 例如允许轻、重两类攻击：
    -- parry.CounterTags = { EGameplayTag.Missile_Parry_Counter_Light, EGameplayTag.Missile_Parry_Counter_Heavy }
    -- BuffHit 只检查窗口 Buff 和角色 CounterTags，不检查怪物 TriggerTags。
    -- MissileCollision 同时检查两侧标签，不要求怪物持有窗口 Buff。
    -- 列表内任意标签匹配即可，支持子标签；空列表表示不接受该侧标签。
end

---Init 扩展口：所有 Base 模块完成安装、事件注册和初始化后调用。
---适合创建依赖模块的初始状态；需要延后执行的出生效果放在 OnFirstUpdate。
function XHaru20MonsterCopyBase:OnInit()
    Base.OnInit(self)
end

---首帧效果扩展口：每次初始化后的首个非暂停帧调用一次，早于各模块本帧更新。
---接管控制权重新初始化后也会调用，不能假设此时仇恨列表已由本帧模块更新补齐。
---@param dt number 当前帧间隔
function XHaru20MonsterCopyBase:OnFirstUpdate(dt)
    Base.OnFirstUpdate(self, dt)

    -- 在这里执行需要延后到首帧的出生效果，不要在 ScriptInit 或 OnInit 中重复执行。
end

---具体怪物每帧逻辑扩展口。
---它在所有已启用模块完成本帧更新后调用；不要在这里重复调用 Base.Update。
---@param dt number 当前帧间隔
function XHaru20MonsterCopyBase:OnUpdate(dt)
    Base.OnUpdate(self, dt)
end

---脚本销毁扩展口。
---Base 会在逆序卸载模块后调用本接口，随后继续清理父类资源。
function XHaru20MonsterCopyBase:OnTerminate()
    Base.OnTerminate(self)
end

-- endregion

-- region 通用事件扩展口

---任一已启用模块处理完世界事件后调用。
---通常优先使用下面的具体事件接口；只有需要统一观察多个模块事件时才使用这里。
---@param eventName string Base 内部模块事件名称
function XHaru20MonsterCopyBase:OnEvent(eventName, ...)
    Base.OnEvent(self, eventName, ...)
end

---Base 分发自定义 Lua 事件后调用。
---@param eventType number Lua 事件类型
---@param eventArgs table|userdata Lua 事件参数
function XHaru20MonsterCopyBase:OnLuaEvent(eventType, eventArgs)
    Base.OnLuaEvent(self, eventType, eventArgs)
end

-- endregion

-- region 受击与伤害事件

---自身进入受击流程时调用。
---该事件只表示进入受击流程，不代表已经产生伤害数值。
---@param launcherUUID number 攻击者 Npc UUID
---@param targetUUID number 受击者 Npc UUID，经过 Base 过滤后恒为自身
---@param hitType EConfigHitType 受击动作类型
function XHaru20MonsterCopyBase:OnHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnHitBegin(self, launcherUUID, targetUUID, hitType)
end

---自身收到伤害结算时调用。
---这里用于具体怪物响应已产生的伤害结果，不要在模板中编写通用伤害计算规则。
---@param launcherId number 伤害来源 Npc UUID
---@param targetId number 受伤目标 Npc UUID，经过 Base 过滤后恒为自身
---@param magicId number 造成伤害的 Magic ID
---@param kind number 伤害类型
---@param physicalDamage number 物理伤害
---@param elementDamage number 元素伤害
---@param elementType number 元素类型
---@param realDamage number 真实伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 技能动作 ID
---@param magicTags table Magic 标签
---@param customValue number 自定义数值
---@param partId number 命中部位 ID
function XHaru20MonsterCopyBase:OnDamageReceived(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnDamageReceived(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
end

---自身护盾被消耗时调用。
---护盾受损与生命伤害是两类不同事件，不要在这里默认视为生命值扣减。
---@param launcherId number 伤害来源 Npc UUID
---@param targetId number 护盾所属 Npc UUID
---@param value number 本次护盾损失值
---@param totalValue number 事件携带的护盾总值
function XHaru20MonsterCopyBase:OnProtectorDamaged(launcherId, targetId, value, totalValue)
    Base.OnProtectorDamaged(self, launcherId, targetId, value, totalValue)
end

-- endregion

-- region 怪物专用闪避状态事件

---自身获得 Kind 1000527 的 Buff、进入怪物专用闪避状态时调用。
---Buff 的添加、持续时间、次数统计和删除均由具体怪物自行负责。
---@param casterNpcUUID number Buff 施加者 Npc UUID
---@param npcUUID number Buff 所属 Npc UUID，经过 Base 过滤后恒为自身
---@param buffTableId number 被添加 Buff 的模板 ID
---@param buffKinds table 被添加 Buff 的 Kind 列表
---@param buffUUID number 被添加 Buff 的运行实例 ID
function XHaru20MonsterCopyBase:OnEnterMonsterDodgeState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnEnterMonsterDodgeState(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

---自身处于怪物专用闪避状态并进入受击流程时调用。
---这是普通 OnHitBegin 之后的附加通知，不替代普通受击接口。
---@param launcherUUID number 攻击者 Npc UUID
---@param targetUUID number 受击者 Npc UUID，经过 Base 过滤后恒为自身
---@param hitType EConfigHitType 受击动作类型
function XHaru20MonsterCopyBase:OnMonsterDodgeStateHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnMonsterDodgeStateHitBegin(self, launcherUUID, targetUUID, hitType)
end

---自身处于怪物专用闪避状态并完成伤害结算时调用。
---这是普通 OnDamageReceived 之后的附加通知，不能在这里取消已经结算的伤害。
---@param launcherId number 伤害来源 Npc UUID
---@param targetId number 受伤目标 Npc UUID，经过 Base 过滤后恒为自身
---@param magicId number 造成伤害的 Magic ID
---@param kind number 伤害类型
---@param physicalDamage number 物理伤害
---@param elementDamage number 元素伤害
---@param elementType number 元素类型
---@param realDamage number 真实伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 技能动作 ID
---@param magicTags table Magic 标签
---@param customValue number 自定义数值
---@param partId number 命中部位 ID
function XHaru20MonsterCopyBase:OnMonsterDodgeStateDamage(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnMonsterDodgeStateDamage(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
end

---自身删除 Kind 1000527 的 Buff、退出怪物专用闪避状态时调用。
---Base 只转发删除通知，不会主动删除 Buff 或卸载模块。
---@param casterNpcUUID number 原 Buff 施加者 Npc UUID
---@param npcUUID number Buff 所属 Npc UUID，经过 Base 过滤后恒为自身
---@param buffTableId number 被删除 Buff 的模板 ID
---@param buffKinds table 被删除 Buff 的 Kind 列表
---@param buffUUID number 被删除 Buff 的运行实例 ID
function XHaru20MonsterCopyBase:OnExitMonsterDodgeState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnExitMonsterDodgeState(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

-- endregion

-- region 怪物专用格挡状态事件

---自身获得 Kind 1000528 的 Buff、进入怪物专用格挡状态时调用。
---Buff 的添加、持续时间、次数统计和删除均由具体怪物自行负责。
---@param casterNpcUUID number Buff 施加者 Npc UUID
---@param npcUUID number Buff 所属 Npc UUID，经过 Base 过滤后恒为自身
---@param buffTableId number 被添加 Buff 的模板 ID
---@param buffKinds table 被添加 Buff 的 Kind 列表
---@param buffUUID number 被添加 Buff 的运行实例 ID
function XHaru20MonsterCopyBase:OnEnterMonsterBlockState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnEnterMonsterBlockState(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

---自身处于怪物专用格挡状态并进入受击流程时调用。
---这是普通 OnHitBegin 之后的附加通知，不替代普通受击接口。
---@param launcherUUID number 攻击者 Npc UUID
---@param targetUUID number 受击者 Npc UUID，经过 Base 过滤后恒为自身
---@param hitType EConfigHitType 受击动作类型
function XHaru20MonsterCopyBase:OnMonsterBlockStateHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnMonsterBlockStateHitBegin(self, launcherUUID, targetUUID, hitType)
end

---自身处于怪物专用格挡状态并完成伤害结算时调用。
---这是普通 OnDamageReceived 之后的附加通知，不能在这里取消已经结算的伤害。
---@param launcherId number 伤害来源 Npc UUID
---@param targetId number 受伤目标 Npc UUID，经过 Base 过滤后恒为自身
---@param magicId number 造成伤害的 Magic ID
---@param kind number 伤害类型
---@param physicalDamage number 物理伤害
---@param elementDamage number 元素伤害
---@param elementType number 元素类型
---@param realDamage number 真实伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 技能动作 ID
---@param magicTags table Magic 标签
---@param customValue number 自定义数值
---@param partId number 命中部位 ID
function XHaru20MonsterCopyBase:OnMonsterBlockStateDamage(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnMonsterBlockStateDamage(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
end

---自身删除 Kind 1000528 的 Buff、退出怪物专用格挡状态时调用。
---Base 只转发删除通知，不会主动删除 Buff 或卸载模块。
---@param casterNpcUUID number 原 Buff 施加者 Npc UUID
---@param npcUUID number Buff 所属 Npc UUID，经过 Base 过滤后恒为自身
---@param buffTableId number 被删除 Buff 的模板 ID
---@param buffKinds table 被删除 Buff 的 Kind 列表
---@param buffUUID number 被删除 Buff 的运行实例 ID
function XHaru20MonsterCopyBase:OnExitMonsterBlockState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnExitMonsterBlockState(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

-- endregion

-- region 技能帧事件

---自身技能动作触发配置帧事件时调用。
---@param launcherUUID number 技能释放者 UUID，经过 Base 过滤后恒为自身
---@param eventName string 配置的帧事件名称
---@param skillActionId number 技能动作 ID
---@param keyFrameId number 关键帧 ID
---@param skillId number 技能 ID
function XHaru20MonsterCopyBase:OnSelfSkillActionKeyframeEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    Base.OnSelfSkillActionKeyframeEvent(self, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
end

-- endregion

-- region 通用弹刀扩展口

---基础条件通过后，决定是否接受这次弹刀。
---只有显式 return false 才拒绝；拒绝不消费窗口 Buff/怪物判定子弹，也不占成功次数。
---默认不限制怪物当前技能或动作，需要限制时在这里查询。
---BuffHit：TriggerMissileUUID/TriggerMissileTemplateId 为 0，TriggerTags 为空表。
---MissileCollision：Before 暂无角色子弹 UUID/配置 ID，CounterMissileUUID/CounterMissileTemplateId 为 0。
---ContextId 仅在碰撞 Before 内有效，退出后会清空；用返回值否决，不要延迟改写引擎上下文。
---双方 UUID、子弹 ID、SourceType、Tags 等 Base 字段按只读使用；自定义数据可放在 CustomData。
---TriggerTags/CounterTags 是普通 Lua 数组；当前不提供伤害 ID，也不保存技能/动作快照。
---@param context XHaru20ParryContext
---@return boolean|nil false 拒绝；true 或 nil 放行。
function XHaru20MonsterCopyBase:OnBeforeParry(context)
    -- 示例：只允许指定技能中的弹刀。请将 123456 替换为实际技能 ID 后再启用。
    -- local hasSkill, skillId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    -- if not hasSkill or skillId ~= 123456 then
    --     return false
    -- end
    -- context.CustomData.FeedbackType = "Heavy"
    return Base.OnBeforeParry(self, context)
end

---已确认成功后的消费规则。可覆写本接口，决定保留、替换或额外消费哪些判定资源。
---默认 BuffHit 删除所有带 context.BuffKind 的窗口 Buff；碰撞只删除 context.TriggerMissileUUID。
---若需完全接管消费规则，去掉父类调用后自行实现；若需追加消费，保留父类调用。
---成功资格在进入这里前已占用：同 Kind 的不同 Buff 共用一个连续窗口，每颗 Trigger 实例也只成功一次。
---保留 Buff 或子弹不会恢复资格；该 Kind 的所有 Buff 完全消失后重新添加才形成新窗口。
---BuffHit 不自动删除角色攻击子弹，也不会取消正常命中和伤害流程。
---碰撞时 C# 会无条件销毁角色 Counter 子弹，Lua 消费覆写无法阻止这一行为。
---@param context XHaru20ParryContext
function XHaru20MonsterCopyBase:OnConsumeParry(context)
    Base.OnConsumeParry(self, context)
end

---确认成功且完成消费后调用，用于怪物侧效果和表现。
---BuffHit 在 Lua 条件通过后成功；碰撞必须等 NpcCounterSuccessBroadcast 确认才进入这里。
---此时 EventName 为 "parrysuccess"，碰撞双方的子弹 UUID/配置 ID 已补齐，ContextId 已清空。
---两条路径都可通过 context.CounterTags 读取实际角色攻击子弹的完整 Tag 列表，与配置的允许列表区分。
---本接口返回后，Base 发送独立 Lua 事件 EFightLuaEvent.Haru20ParrySuccess。
---角色继承 XRelinkCharBase 并覆写 OnParrySuccess(context)，即可接收发给自己的成功事件。
---不要在这里手动重复发送事件，也不要把原生 NpcCounterSuccess 当作本流程成功通知。
---@param context XHaru20ParryContext
function XHaru20MonsterCopyBase:OnAfterParry(context)
    Base.OnAfterParry(self, context)

    -- 示例：按本次角色子弹的 Tag 区分成功反馈；CounterTags 为普通 Lua 数组。
    -- local counterTags = context.CounterTags
    -- if GameplayTag.MatchAnyTag(counterTags, { EGameplayTag.Missile_Parry_Counter_Heavy }) then
    --     在这里填写重弹刀反馈。
    -- end
    -- 使用 MatchAnyTag，不要将此 Lua 数组传给 CSMatchAnyTag。

    -- 示例：根据此刻正在执行的技能决定反馈；这是实时查询，不是触发时快照。
    -- local hasSkill, skillId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    -- if hasSkill and skillId == 123456 then
    --     在这里填写该技能的反馈。
    -- end
    -- context.SourceType 可区分 "BuffHit" / "MissileCollision"。
    -- context.TriggerNpcUUID 为怪物，context.CounterNpcUUID 为弹刀角色。
    -- context.CustomData 可读取 Before 中填写的怪物自定义数据。
end

-- endregion

-- region 原生碰撞盒反制事件（与通用弹刀成功事件独立）

---自身作为被反制方的原生前置回调，保留给旧逻辑使用。
---新弹刀 Tag 和 OnBeforeParry 均通过后才调用这里；新条件应统一写在 OnBeforeParry。
---旧逻辑仍可在这里通过 contextId 写 false；没有成功广播就不会调用 OnAfterParry。
---旧接口直接写 false 的结果无法在 Lua 读取，待确认状态会在下一次有效 Update 清理。
---通用弹刀已按 Buff 窗口、Trigger 实例分别去重，不再对整只怪物使用一帧锁。
---@param triggerNpcUUID number 被反制方 Npc UUID
---@param counterNpcUUID number 反制方 Npc UUID
---@param triggerTag userdata 被反制方标签，C# 列表
---@param counterTag userdata 反制方标签，C# 列表
---@param triggerMissileTemplateId number 触发子弹模板 ID
---@param triggerMissileUUID number 触发子弹 UUID
---@param contextId number 本次反制上下文 ID
function XHaru20MonsterCopyBase:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end

---自身作为被反制方的原生后置通知，早于成功广播；不要在这里重复实现 OnAfterParry 反馈。
---@param triggerNpcUUID number 被反制方 Npc UUID
---@param counterNpcUUID number 反制方 Npc UUID
---@param triggerTag userdata 被反制方标签，C# 列表
---@param counterTag userdata 反制方标签，C# 列表
function XHaru20MonsterCopyBase:OnAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnAfterTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---自身作为反制方收到的原生早期通知，此时对手可能还没有通过 Before 判定。
---它不代表 Haru20 通用弹刀已确认成功，也不会转调角色 OnParrySuccess。
---@param triggerNpcUUID number 被反制方 Npc UUID
---@param counterNpcUUID number 反制方 Npc UUID，通常为自身
---@param triggerTag userdata 被反制方标签，C# 列表
---@param counterTag userdata 反制方标签，C# 列表
function XHaru20MonsterCopyBase:OnCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---自身作为反制方收到的原生确认通知；它与独立 Lua parrysuccess 事件分别处理。
---@param triggerNpcUUID number 原生事件携带的 TriggerNpcUUID
---@param counterNpcUUID number 反制方 Npc UUID，通常为自身
---@param triggerTag userdata 被反制方标签，C# 列表
---@param counterTag userdata 反制方标签，C# 列表
function XHaru20MonsterCopyBase:OnAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

-- endregion

-- region 极限闪避事件

---玩家成功极限闪避当前怪物攻击时调用。
---Base 已确认 attackerUUID 为当前怪物，并按现有 Haru2 约定过滤 dodgeType == 1。
---当前模块只开放事件接口，没有默认 Magic、状态或其他玩法效果。
---@param sourceUUID number 成功极限闪避的 Npc UUID
---@param attackerUUID number 被闪避的攻击者 UUID，恒为当前怪物
---@param dodgeType number 闪避窗口类型，当前极限闪避约定值为 1
---@param missileTemplateId number 被闪避的子弹配置 ID；非子弹来源时可能为 0
function XHaru20MonsterCopyBase:OnExtremeDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnExtremeDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
end

-- endregion

-- region 普通破韧事件

---普通破韧 Before。
---必须保留父类调用：Base 会在这里添加通用破韧通知 Magic 1000521，以及破韧状态标记 Magic 1000523。
---@param launcherUUID number 造成破韧的 Npc UUID
---@param targetUUID number 被破韧的 Npc UUID，恒为自身
---@param magicId number 触发破韧的 Magic ID
function XHaru20MonsterCopyBase:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)
end

---普通破韧 After。
---此时 Base 已将 isNormalBroken 更新为 true；它与 OD Break 完全独立。
---@param launcherUUID number 造成破韧的 Npc UUID
---@param targetUUID number 被破韧的 Npc UUID，恒为自身
---@param magicId number 触发破韧的 Magic ID
function XHaru20MonsterCopyBase:OnNormalBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNormalBrokenAfter(self, launcherUUID, targetUUID, magicId)
end

---普通韧性恢复 Before。
---恢复由 C# 推进，具体怪物只响应事件，不应在这里模拟恢复计时。
---必须保留父类调用：Base 会在这里移除破韧状态标记 Buff 1000523。
---@param targetUUID number 恢复韧性的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnNormalBrokenRecoverBefore(targetUUID)
    Base.OnNormalBrokenRecoverBefore(self, targetUUID)
end

---普通韧性恢复 After。
---必须保留父类调用：Base 会在这里移除通用破韧通知 Magic 1000521。
---@param targetUUID number 恢复韧性的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
end

-- endregion

-- region OverDrive 与 OD Break 事件

---OD 值达到满值时调用。
---@param targetUUID number OD 值满的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnOverDriveFull(targetUUID)
    Base.OnOverDriveFull(self, targetUUID)
end

---正式进入 OverDrive 后调用。
---Base 已在调用本接口前切换 OD 状态并执行配置的进入效果。
---@param targetUUID number 进入 OD 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnEnterOverDrive(targetUUID)
    Base.OnEnterOverDrive(self, targetUUID)
end

---退出 OverDrive 后调用。
---当前由 OD Break 退出 After 流程触发，Base 已执行退出效果并将 OD 状态重置为 None。
---@param targetUUID number 退出 OD 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnExitOverDrive(targetUUID)
    Base.OnExitOverDrive(self, targetUUID)
end

---OD Break Before。
---Base 已将 OD 独立状态切换为 ODBreakStart，不会修改普通破韧状态。
---@param targetUUID number 进入 OD Break 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnODBreakBefore(targetUUID)
    Base.OnODBreakBefore(self, targetUUID)
end

---OD Break After。
---Base 已将 OD 独立状态切换为 ODBreakLoop，不会触发普通破韧接口。
---@param targetUUID number 进入 OD Break 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnODBreakAfter(targetUUID)
    Base.OnODBreakAfter(self, targetUUID)
end

---OD Break 退出 Before 预留接口。
---当前 Base 不模拟不存在的引擎事件；只有上层明确调用该入口时才会执行。
---@param targetUUID number 退出 OD Break 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnODExitBreakBefore(targetUUID)
    Base.OnODExitBreakBefore(self, targetUUID)
end

---OD Break 退出 After。
---随后 Base 会执行 OD 退出效果、重置 OD 状态，并调用 OnExitOverDrive。
---@param targetUUID number 退出 OD Break 的 Npc UUID，恒为自身
function XHaru20MonsterCopyBase:OnODExitBreakAfter(targetUUID)
    Base.OnODExitBreakAfter(self, targetUUID)
end

-- endregion

return XHaru20MonsterCopyBase
