local Base = require("Common/XFightBase")
-- 弹刀/拼刀类型判断依赖子弹 Tag，先引入 Tag 枚举和匹配工具。
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

-- 弹刀/拼刀类型枚举：只用于 8040 当前测试阶段记录命中的反制类型，不驱动动作表现。
local ParryType = {
    None = 0, -- 未命中拼刀类型
    Break = 1, -- 打断型拼刀
    UnBreak = 2, -- 不打断型拼刀
    Offset = 3, -- 角力/多人交互型拼刀
}

---@class XChar8040 : XFightBase
-- 8040 怪物脚本：直接继承 XFightBase，不复用 Relink/Haru20 怪物基类的完整战斗 AI。
local XChar8040 = XDlcScriptManager.RegCharScript(8040, "XChar8040", Base)

-- 目标距离缓存类型，仅用于脚本侧读取目标信息时判断距离段。
XChar8040.DistanceType = {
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
-- 模块顺序：初始化配置 -> 索敌与目标缓存 -> 仇恨 -> 技能帧事件 -> Parry Missile -> NPC 受伤 -> Block -> Buff 拼刀检测 -> 技能打断测试 -> 通用工具。
--#endregion

--#region 主流程：初始化 / Update / 事件入口


-- 初始化入口：继承 XFightBase 后，需要自己初始化 8040 要用的最小运行变量。
-- 所有的初始化相关的保存地点如下。
function XChar8040:ScriptInit(isGainControl)
    -- XFightBase 的 ScriptInit 当前为空，这里保留调用，方便以后 Base 增加通用逻辑。
    Base.ScriptInit(self, isGainControl)

    -- 初始化本脚本需要的最小运行状态。
    self:InitRuntimeValue()

    -- 默认开启 Parry Missile 事件监听，但不主动改写底层碰撞判定。
    self:SetParryMissileActive(true)
    -- nil 表示尊重底层默认判定；true/false 会在 OnNpcBeforeTriggerCounter 中强制改写本次碰撞结果。
    self:SetForceParryMissileSuccess(nil)

    -- 常驻初始化：启用动态部位配置中的 1 号组，此参数不是部位 ID。
    self._proxy:PartConfigGroupOperateNpc(self._uuid, 1, 1)
    -- 常驻初始化：出生时关闭 Bunker13 部位（Magic 8020152）。
    -- 这是正式配置，始终生效。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020152, 1)
    -- 常驻初始化：添加 8025001 与 8025002。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025001, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025002, 1)
    -- 常驻霸体效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020008, 1)
    -- 常驻免疫牵引效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8020009, 1)

    XLog.Warning("初始化完成")


end


-- 注册事件入口：XFightBase 会在 ScriptInit 之前调用这里，所以这里不要依赖运行变量。
function XChar8040:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 8052 同款检测入口：受伤可能触发怪物侧格挡检测，先注册用于确认链路是否进入 8040。
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    -- 子弹进入子弹触发区时可同时读取双方子弹 UUID，用于缓存拼刀发生位置。
    self._proxy:RegisterEvent(EWorldEvent.MissileEnterMissileTrigger)
    -- 伤害计算前事件，预留给 8040 后续做受伤前处理。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid)
    -- 修改伤害计算前事件，预留给 8040 后续改写受伤参数。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    -- 8052 同款检测入口：加 Buff 可能触发被拼刀检测，先注册用于确认链路是否进入 8040。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    -- 定向监听自身动作帧事件，确保 8040 的帧事件会派发到本脚本。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)

    -- 弹刀/拼刀事件：这里只保留 8040 当前需要的 Counter/Parry 反制事件。
    -- NpcBeforeTriggerCounter 带 contextId，可在回调里通过 SetTriggerCounterContextValue 改这次弹刀/拼刀是否成功。
    -- 这里测试阶段使用全局注册，再在回调里按 8052 的条件过滤，方便确认事件是否真的广播到了 8040。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    -- NpcAfterTriggerCounter 是被弹刀/拼刀后的通知。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterTriggerCounter, self._uuid)
    -- NpcCounterSuccess 是本端判定成功。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)

end



-- 每帧逻辑：只更新基础信息和索敌，不进入任何战斗 AI。
---@param dt number @ delta time
function XChar8040:Update(dt)
    if dt == 0 then
        -- 暂停帧不更新脚本逻辑。
        return
    end

    -- 先刷新时间/血量/坐标，后续索敌依赖这些数据。
    self:UpdateSelfBaseInfo()
    -- 从自定义目标/最近合法玩家中选择当前 FightTarget。
    self:UpdateSearchTarget()
    -- 独立测试：验证 Lua 主动打断是否会被状态树识别为技能中断。
    self:UpdateInterruptSkillTest()
    -- 处理技能帧自定义事件，统一消费已入队的信号。
    self:HandleActionKeyFrameEventLatest()
end



-- 世界事件统一入口：显式保留，方便后续按 8005 的方式扩展事件处理。
---@param eventType number
---@param eventArgs userdata
function XChar8040:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end




function XChar8040:Terminate()
    -- 交给 XFightBase 清理 Lua 事件。
    Base.Terminate(self)
end

--#endregion

--#region 初始化配置






-- 初始化脚本运行变量。这里不初始化任何攻击、追击、游走、技能释放相关配置。
function XChar8040:InitRuntimeValue()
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
    self.targetDistanceType = XChar8040.DistanceType.None
    self.isThreatSystemActive = true
    self.threatListMagicId = 8052000
    -- 警戒范围：只用于查找最近合法玩家。
    self.vigilantRange = 50
    -- 距离段参考值：近/中/远，当前只做缓存分类，不做行为选择。
    self.basicDistanceReference = { 997, 998, 999 }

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
    }

    -- Parry Missile 运行缓存：只处理 8040 子弹与反制子弹的碰撞事件。
    -- 脚本侧 Parry Missile 检测开关：只控制 8040 Lua 测试逻辑，不关闭底层弹刀系统。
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
    -- 缓存最近一次“拼刀触发前销毁自身子弹”的数据，方便测试时确认子弹 ID、UUID 和双方 Npc 都正确。
    self.lastDestroyOwnMissileBeforeCounterData = nil
    -- 8052 用 805201 作为格挡技能；8040 当前只记录配置，不释放动作。
    self.blockSkillId = 805201
    -- 8052 用 805205 作为格挡反击衔接；8040 当前只记录配置，不释放动作。
    self.blockCounterSkillId = 805205
    -- 8052 用 8052026 作为拼刀主检测 Buff；8040 当前沿用它验证机制链路。
    self.parryMainCheckBuffId = 8052026
    -- 8052 用 8052033 作为拼刀次数层数；8040 当前只记录，不加层数。
    self.parryCountBuffId = 8052033
    -- 8052 拼刀次数达到 2 次后结束；8040 当前只记录，不驱动动作。
    self.parryMaxCount = 2
    -- 8052 的被拼刀动作配置；8040 当前只记录，不释放动作。
    self.parryPhase1SkillId = 805233
    self.parryPhase2SkillId = 805214
    self.parryPhase3SkillId = 805233
    -- 8052 不打断拼刀时会发特效子弹；8040 当前只记录，不发特效。
    self.parryEffectCasterId = 80520150
    self.parryEffectMissileId = 80520521
    -- 8052 用 105234/105233 标记可被拼刀目标；8040 当前沿用它验证机制链路。
    self.beParryMarkerBuffKinds = { 105234, 105233 }
end

--#endregion

--#region 索敌与目标缓存





-- 更新自身基础信息，供索敌和外部脚本读取。
function XChar8040:UpdateSelfBaseInfo()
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
function XChar8040:UpdateSearchTarget()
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
function XChar8040:SelectSearchTarget()
    -- 先给特殊需求留一个最高优先级入口；默认函数返回 nil。
    local customTarget = self:CombatLogicCustomSelectTarget()
    if self:CheckTargetValidByNpc(customTarget) then
        return customTarget
    end

    -- 直接使用最近合法玩家作为目标。
    return self:GetNearestPlayerEveryFrame()
end



-- 自定义索敌入口。默认不指定目标，后续需要特殊索敌时重写这个函数即可。
function XChar8040:CombatLogicCustomSelectTarget()
    return nil
end



-- 获取指定范围内的合法玩家。
function XChar8040:GetPlayerListInRange(range, needAlive)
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
function XChar8040:GetNearestPlayerEveryFrame()
    -- 这个函数是 8040 当前唯一的默认索敌来源：只找最近玩家，不产生任何移动/攻击行为。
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
function XChar8040:CheckTargetValidByNpc(npc)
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
function XChar8040:UpdateTargetInfo()
    if not self.target then
        return
    end

    -- 目标缓存仅供脚本/外部读取，不参与行为筛选。
    self.targetHpPercent = self._proxy:GetNpcAttribRate(self.target, ENpcAttrib.Life)
    self.targetPos = self._proxy:GetNpcPosition(self.target)
    self.targetDistance = self._proxy:CalcNpcDistance(self._uuid, self.target)

    -- 根据距离参考值标记目标距离段。
    if self.targetDistance <= self.basicDistanceReference[1] then
        self.targetDistanceType = XChar8040.DistanceType.Near
    elseif self.targetDistance <= self.basicDistanceReference[2] then
        self.targetDistanceType = XChar8040.DistanceType.Mid
    elseif self.targetDistance <= self.basicDistanceReference[3] then
        self.targetDistanceType = XChar8040.DistanceType.Far
    else
        self.targetDistanceType = XChar8040.DistanceType.SoFar
    end
end



-- 清理当前索敌目标。
function XChar8040:ClearSearchTarget()
    if not self.target then
        return
    end

    self.target = nil
    self.lastTarget = nil
    self.targetHpPercent = 0
    self.targetPos = nil
    self.targetDistance = 0
    self.targetDistanceType = XChar8040.DistanceType.None
    self._proxy:RemoveFightTarget(self._uuid)
end



function XChar8040:CheckNpcIsPlayer(npc)
    local playerList = self._proxy:GetPlayerNpcList()
    for _, player in pairs(playerList) do
        if player == npc then
            return true
        end
    end

    return false
end



-- 判断某个 Npc 是否是当前技能/索敌目标；对齐 8052 的 CheckNpcIsCurSkillTarget 用途。
function XChar8040:CheckNpcIsCurSkillTarget(npc)
    return npc ~= nil and npc ~= 0 and (npc == self.target or npc == self.lastTarget)
end

--#endregion

--#region 仇恨系统桥接





-- 仇恨系统开关接口。
function XChar8040:SetThreatSystemActive(isActive)
    self.isThreatSystemActive = isActive
end



-- 将当前索敌到的玩家纳入仇恨列表，并设为最高仇恨目标。
function XChar8040:UpdateThreatTarget(target)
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
function XChar8040:TryAddAllPlayerToThreatValueList()
    local playerList = self._proxy:GetPlayerNpcList()
    for _, player in pairs(playerList) do
        self:TryAddNpcToThreatValueList(player)
    end
end



-- 尝试把玩家加入仇恨值列表。
function XChar8040:TryAddNpcToThreatValueList(npc)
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
function XChar8040:AddNpcToThreatValueList(npc)
    self._proxy:ApplyMagic(self._uuid, npc, self.threatListMagicId, 1)
end



-- 将玩家设置为最高仇恨目标。
function XChar8040:SetMaxThreatTarget(npc)
    if not self:CheckTargetValidByNpc(npc) or not self:CheckNpcIsPlayer(npc) then
        return false
    end

    self._proxy:SetMaxThreatValueNpc(self._uuid, npc)
    return true
end

--#endregion

--#region 技能帧事件队列





-- 技能帧事件入队接口：技能帧里填写的 eventName 会在 Update 中统一消费。
function XChar8040:ActionKeyFrameEventListAdd(eventName, eventData)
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
function XChar8040:HandleActionKeyFrameEventLatest()
    if not self.actionKeyFrameEventList then
        return
    end

    while #self.actionKeyFrameEventList > 0 do
        local eventData = table.remove(self.actionKeyFrameEventList, 1)
        self:HandleActionKeyFrameEvent(eventData.EventName, eventData.EventData)
    end
end



-- 技能帧事件分发接口：只分发白名单中的帧事件，避免事件名误调用其他函数。
function XChar8040:HandleActionKeyFrameEvent(eventName, eventData)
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
function XChar8040:OnCustomActionKeyFrameEvent(eventName, eventData)
end



-- 生成接口：技能帧事件填 ActionKeyFrameGenerate / GenerateByActionKeyFrame 等名字时会走到这里。
function XChar8040:GenerateByActionKeyFrame(eventData)
    self:OnGenerateByActionKeyFrame(eventData)
end



-- 中文接口：技能帧触发生成的最终扩展口。配置 NpcId 后会直接生成；没有配置时只保留扩展入口。
function XChar8040:OnGenerateByActionKeyFrame(eventData)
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
function XChar8040:GenerateNpcByActionKeyFrameConfig(generateConfig)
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
function XChar8040:MoveByFacingKeyFrame(angle, distance)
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



-- 技能帧事件入口：8052 用它做动作衔接；8040 当前先入队，再统一走预留接口。
function XChar8040:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    -- 仅处理自身发出的帧事件，避免接管其他单位的动作事件。
    if launcher ~= self._uuid then
        return
    end

    self.customActionKeyFrameEventHandlers = self.customActionKeyFrameEventHandlers or {}
    local hasActionKeyFrameHandler = self.customActionKeyFrameEventHandlers[eventName] ~= nil

    if eventName == "Bianzhao" then
        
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
    -- 8052 会把事件加入队列再执行；8040 也先入队，随后在 Update 中统一分发。
    self:ActionKeyFrameEventListAdd(eventName, self.lastParryKeyframeData)
end


-- 在自身当前位置发射一枚子弹。
-- 发射 ID 与子弹 ID 相同，出生点由调用方直接传入。
-- LaunchMissileFromPosToPos 的参数依次为：释放者、发射 ID、子弹 ID、出生点、目标点、等级。
-- 出生点和目标点都使用自身位置，因此子弹会在自身位置生成并以自身位置为目标。
function XChar8040:LaunchMissileAtSelfPosition(missileId)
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
function XChar8040:LaunchMissileAtRootPosition(launchId, missileId)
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
function XChar8040:GetNearestPlayerForFrontAbsorbMissile()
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






-- Parry Missile 开关。这里只控制 8040 的脚本侧回调逻辑，不关闭底层系统能力。
function XChar8040:SetParryMissileActive(isActive)
    self.isParryMissileActive = isActive
end



-- 设置是否强制改写本次子弹碰撞结果。
-- success 为 nil 时不改写底层结果；true/false 会写入 SetTriggerCounterContextValue。
function XChar8040:SetForceParryMissileSuccess(success)
    self.forceParryMissileSuccess = success
end



-- 是否与 8040 相关的 Parry Missile 事件。
function XChar8040:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID)
    return triggerNpcUUID == self._uuid or counterNpcUUID == self._uuid
end



-- 修改 Parry Missile 上下文结果。只能在 OnNpcBeforeTriggerCounter 拿到有效 contextId 时调用。
function XChar8040:SetParryMissileContextSuccess(contextId, success)
    if not contextId then
        return
    end

    self._proxy:SetTriggerCounterContextValue(contextId, success)
end








-- 根据 TriggerTag / CounterTag 判断 Parry Missile 类型。
-- 当前 8040 测试链路只放行“触发盒 Sustain + 玩家 Heavy Counter”，其它组合先不继续执行后续逻辑。
function XChar8040:GetParryType(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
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
function XChar8040:GetParryTypeName(parryType)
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
function XChar8040:GetParryFeedbackMissileId(triggerMissileTemplateId)
    if self:CheckCurIsOverDriveForParryTest() then
        return 8021119
    end

    return self.parryFeedbackMissileBySourceId[triggerMissileTemplateId] or 8021118
end
-- 处理 8040 子弹与反制子弹碰撞后的分类结果。
function XChar8040:HandleParryMissileCollisionResult(counterNpcUUID, parryType, triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)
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
function XChar8040:OnParryMissileCollision(counterNpcUUID, parryType, triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)
    -- 测试例子：玩家 Heavy Counter 子弹撞到指定 Sustain 子弹时，删除发生碰撞的 8040 子弹。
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
function XChar8040:CheckDestroySustainMissileByHeavyCounter(triggerMissileTemplateId, triggerTag, counterTag)
    if not self.destroyOnHeavyCounterSustainMissileIds
            or not self.destroyOnHeavyCounterSustainMissileIds[triggerMissileTemplateId] then
        return false
    end

    local isSustainTrigger = GameplayTag.CSMatchAnyTag(triggerTag or {}, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag or {}, { EGameplayTag.Missile_Parry_Counter_Heavy })
    return isSustainTrigger and isHeavyCounter
end



-- 拼刀触发前，检查是否需要销毁 8040 自己释放出去的被拼子弹。
-- 这条逻辑以子弹配置 ID 为轴：只有写进 destroyOwnMissileBeforeCounterConfigs 的子弹才会被处理。
-- 当前包含拼剑气表现逻辑；拼近战反馈逻辑只在触发前记录事件，单独处理成功回调。
function XChar8040:TryDestroyOwnMissileBeforeCounter(triggerNpcUUID, counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID, contextId)
    -- 没有子弹 UUID 时无法精确销毁实例，必须直接跳过。
    if not triggerMissileUUID then
        return false
    end

    -- 只销毁 8040 自己作为触发方释放出去的子弹。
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
    print("8040 子弹销毁成功：MissileId=" .. tostring(triggerMissileTemplateId)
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
    return true
end



-- 近战拼刀反馈不等待底层 NpcCounterSuccess：只要碰撞且 Tag 匹配，就立即按来源子弹执行反馈。
function XChar8040:HandleParryMeleeFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
    -- 近战拼刀反馈固定从 8040 的 HitCaseEX（部位 802001）发射，避免反馈子弹跟随被拼子弹落到地面或远处。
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
function XChar8040:HandleParryMeleeNoFeedback(counterNpcUUID, triggerMissileTemplateId, triggerMissileUUID)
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
function XChar8040:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- 子弹碰撞前入口日志：先把底层给到的关键参数全部打出来，方便确认事件是否进入 8040。
    print("8040 子弹碰撞前成功：TriggerNpcUUID=" .. tostring(triggerNpcUUID)
            .. ", CounterNpcUUID=" .. tostring(counterNpcUUID)
            .. ", MissileId=" .. tostring(triggerMissileTemplateId)
            .. ", MissileUUID=" .. tostring(triggerMissileUUID)
            .. ", Target=" .. tostring(self.target)
            .. ", LastTarget=" .. tostring(self.lastTarget)
            .. ", ContextId=" .. tostring(contextId))

    -- 只保留与 8040 自己相关的事件，避免其他怪物/玩家的子弹碰撞事件污染测试。
    if not self.isParryMissileActive or not self:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID) then
        return
    end

    -- 只要求 8040 是触发方；反制方不再限制为当前目标，方便验证所有与自身子弹相关的拼刀碰撞。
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

    -- 8040 指定子弹的拼刀销毁逻辑。
    -- 这里已经确认触发方是自己且 Tag 组合成立；函数内部还会按子弹 ID 白名单再做一次保护。
    self:TryDestroyOwnMissileBeforeCounter(
            triggerNpcUUID,
            counterNpcUUID,
            triggerMissileTemplateId,
            triggerMissileUUID,
            contextId)

    -- Parry Missile 只处理 8040 发出的子弹与反制子弹的碰撞结果，不再进入 NPC 受伤或格挡链。
    self:HandleParryMissileCollisionResult(counterNpcUUID, self.lastParryMissileType,
            triggerMissileTemplateId, triggerMissileUUID, triggerTag, counterTag)

    -- 如需临时强制成功/失败，可通过配置 forceParryMissileSuccess 改写底层上下文结果。
    if self.forceParryMissileSuccess ~= nil then
        self:SetParryMissileContextSuccess(contextId, self.forceParryMissileSuccess)
    end

    -- 预留扩展回调：当前为空，后续如果 8040 要接正式表现可以从这里扩展。
    self:OnParryMissileBefore(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end



-- Parry Missile 触发后。
function XChar8040:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    -- 触发后只关心 8040 自己作为触发方的事件。
    if not self.isParryMissileActive or triggerNpcUUID ~= self._uuid then
        return
    end

    -- 预留扩展回调：当前为空，正式表现后续再接。
    self:OnParryMissileAfter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



-- 本端 Parry Missile 成功。
function XChar8040:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    if not self.isParryMissileActive or not self:IsSelfParryMissileEvent(triggerNpcUUID, counterNpcUUID) then
        return
    end

    -- 预留扩展回调：当前为空，正式表现后续再接。
    self:OnParryMissileSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



-- 以下是给 8040 后续扩展的空回调。Parry Missile 在理解和命名上都走这一组接口。
function XChar8040:OnParryMissileBefore(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end



function XChar8040:OnParryMissileAfter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end



function XChar8040:OnParryMissileSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

--#endregion

--#region NPC 受伤


-- 伤害计算前入口：当前只转发到预留扩展口，不改写伤害。
function XChar8040:BeforeDamageCalc(eventArgs)
    Base.BeforeDamageCalc(self, eventArgs)
    self:OnNpcDamageBefore(eventArgs)
end



-- 修改伤害计算前入口：当前只转发到预留扩展口，不改写伤害。
function XChar8040:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self:OnNpcDamageBeforeChange(eventArgs)
end



-- 受伤前扩展口。需要改写伤害时，通过 eventArgs.ContextId 调底层 SetBeforeDamageMagicContext。
function XChar8040:OnNpcDamageBefore(eventArgs)
end



-- 修改伤害前扩展口。当前为空，后续按 8040 需求接入。
function XChar8040:OnNpcDamageBeforeChange(eventArgs)
end



-- 受伤入口：对齐 8052 的 OnNpcDamageEvent 检测，但这里只保留检测，不释放反击动作。
function XChar8040:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    -- 只关心 8040 自己受伤；其他单位受伤不参与 8040 的弹刀测试。
    if targetId ~= self._uuid then
        return
    end

    -- 缓存本次受伤数据，方便确认是谁打到了 8040、由哪个 Magic/Skill 触发。
    self.lastNpcDamageData = {
        LauncherId = launcherId,
        TargetId = targetId,
        MagicId = magicId,
        SkillId = skillId,
    }

    -- 8052 在这里会尝试释放格挡；8040 当前只继续检测链路。
    if self:CheckBlockNpc(launcherId) then
        self:BlockToNpc(launcherId)
    end
end

--#endregion

--#region Block：格挡与反击



-- 检查是否满足“自己受伤后触发格挡/拼刀检测”的基础条件，对齐 8052 的 CheckBlockNpc。
function XChar8040:CheckBlockNpc(npc)
    local angle = 135

    -- 8052 要求攻击者是当前目标；8040 当前只维护 FightTarget 缓存，也沿用这个判断。
    if npc ~= self.target then
        return false
    end

    -- 攻击者无效、死亡或不可作为目标时，不认为可触发弹刀测试链路。
    if not self:CheckTargetValidByNpc(npc) then
        return false
    end

    -- 8052 要求目标在 3.5 米内；8040 只做距离判断，不释放动作。
    if self._proxy:CalcNpcDistance(self._uuid, npc) > 3.5 then
        return false
    end

    -- 8052 要求格挡技能 CD 完成；8040 没有接技能 CD 系统，测试阶段视为通过。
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



-- 8040 当前没有接 8052 的技能 CD 系统，格挡 CD 检查先恒定通过。
function XChar8040:CheckBlockSkillCdDone()
    return true
end



-- 8052 这里会释放 805201 格挡；8040 测试阶段不播放表现。
function XChar8040:BlockToNpc(triggerNpc)
end



-- 8052 的 ParryConnect 会释放格挡反击；8040 测试阶段不播放表现。
function XChar8040:BlockConnect()
end

--#endregion



--#region Buff 拼刀检测

-- 加 Buff 入口：对齐 8052 的 OnNpcAddBuffEvent 检测，但这里只保留检测，不释放被拼刀动作。
function XChar8040:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    -- 8052 只检查自己施加出去的 Buff；8040 当前也沿用这个过滤，避免其他来源误触发测试日志。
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
function XChar8040:ParryMainLogic(npcUUID, buffId)
    -- 只有命中主检测 Buff，且目标身上带有 8052 同款被拼刀标记时，才继续往下走检测链路。
    if buffId == self.parryMainCheckBuffId and self:CheckBeParryByNpc(npcUUID) then
        self:BeParryByNpc(npcUUID)
    end
end



-- 对齐 8052：目标身上有 105234 或 105233 时认为可触发被拼刀检测。
function XChar8040:CheckBeParryByNpc(npc)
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



-- 8052 这里会选择 805233/805214 等动作；8040 测试阶段不播放表现。
function XChar8040:BeParryByNpc(triggerNpc)
    -- 记录 8052 原本会使用的拼刀次数层数，但不实际 ApplyMagic。
    local nextCount = (self.lastParryTestCount or 0) + 1
    self.lastParryTestCount = nextCount

    -- 8052 一阶段会直接小受击；8040 只记录原本会走的动作。
    if self:CheckCurPhaseForParryTest() <= 1 and (not self:CheckIsOnSoftFuryForParryTest()) and (not self:CheckCurIsOverDriveForParryTest()) then
        self:HandleBeParry(self.parryPhase1SkillId, triggerNpc)
        return
    end

    -- 8052 二阶段/OD/软狂暴会根据拼刀次数选择反击或结束；8040 只记录分支。
    if nextCount >= self.parryMaxCount then
        self:HandleBeParry(self.parryPhase3SkillId, triggerNpc)
        return
    end

    self:HandleBeParry(self.parryPhase2SkillId, triggerNpc)
end



-- 8040 当前没有 8052 的阶段系统，测试阶段默认按一阶段处理。
function XChar8040:CheckCurPhaseForParryTest()
    return 1
end



-- 8040 当前没有软狂暴系统，测试阶段默认不处于软狂暴。
function XChar8040:CheckIsOnSoftFuryForParryTest()
    return false
end



-- 拼刀反馈仅查询底层 OD 状态，不维护本地 OD 状态或控制阶段流程。
function XChar8040:CheckCurIsOverDriveForParryTest()
    return self._proxy:GetNpcOverDriveState(self._uuid) == ENpcOverDriveState.OverDrive
end



-- 被拼刀处理占位：当前不播放动作，便于后续接正式表现。
function XChar8040:HandleBeParry(skill, npc)
end

--#endregion

--#region 技能打断测试

-- 测试 AbortAction 对状态树动作任务的实际反馈：8020012 播放至三秒后主动打断。
function XChar8040:UpdateInterruptSkillTest()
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





-- 给范围内玩家挂 Magic 的通用工具接口。
function XChar8040:ApplyMagicToPlayerInRange(magicId, level, range)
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

return XChar8040
