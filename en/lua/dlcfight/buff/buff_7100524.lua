-- 【旧一闪参照的三级接入】资格和旧替代伤害传主Buff实际等级1至3。
-- 524保留作参照，不与正式529同时使用；本轮不改它的动作、等待、移动或UI行为。
-- 文件头原有流程参数继续可调；资格3秒/1秒由表控制，不按等级自动改变。
local MAX_BUFF_LEVEL = 3
local Base = require("Buff/BuffBase/XBuffBase")
local SingleTargetDamage

---@class XBuffScript7100524 : XBuffBase
local XBuffScript7100524 = XDlcScriptManager.RegBuffScript(7100524, "XBuffScript7100524", Base)

-- 【临时实现总说明】本词缀暂时代管一闪机会、输入优先级、打断、追击移动、伤害及续链。
-- 各段已标注正式迁移位置；正式技能/动作/Condition接入后应删掉相应临时代管，不能并行双跑。
-- 【正式化迁移清单：本轮仅补中文备注，以下事项均待正式接入，未切换现有运行逻辑】
-- 一、主词缀保留真实斩杀监听、可调接续等待及资格授予；普通斩杀给527，首次一闪及连闪成功只给528。
-- 二、7000088为首次一闪、7000089为连闪；按键105接正式技能组，由技能脚本选择阶段、冻结目标和确认释放。
-- 三、正式技能的IsReady和Exec复用动作释放条件7000088/7000089；当前条件检查7100203，本次不追加地面限制。
-- 四、7100203需在正式技能预检查前存在；它有原生来源且当前仅持续1秒，不能单独代替527/528的阶段和窗口。
-- 五、普通命中由正式子弹携带正常DamageV3；7100113可作为数值参考，7100114当前是巨大伤害，不能原样恢复为普通伤害。
-- 六、正式伤害接入时，同步撤掉旧7100114归零、手动补7100113及同步施加快照；换成正式伤害和破韧事件归因。
-- 七、保留已破韧命中或本击破韧后的单目标斩杀、真实死亡确认和成功通知；普通伤害击杀不冒充一闪斩杀。
-- 八、释放与UI必须一起回到正式技能路径；撤掉空组105001接管和按钮短按采样桥，不能与正式输入同时运行。
-- 九、追击、无敌、动作打断及处决退场仍按下方临时段逐项迁移；正式实现未验收前不单独删掉当前保护和收尾。
-- 7100527为3秒初始资格，7100528为1秒连锁资格；实际持续时间由表控制。
-- 普通斩杀只发初始资格；首次一闪及后续连闪只发连锁资格，不能由破韧或原生资格绕过初始阶段。
-- 【临时接续时间接口】从本次真实斩杀成功确认开始计时，单位为角色时间秒。
-- 等待到期后才添加资格、开放按钮，等待不占用表中的3秒或1秒操作窗口。
-- 优先按真实技能编号查询；Buff直接启动裸动作没有技能编号时，用本次记录的动作编号回退。
-- 当前统一等待1秒；后续按技能分别调手感，不使用0秒，也不强制等待整套动作结束。
local DEFAULT_FLASH_OPEN_DELAY = 1
local FLASH_OPEN_DELAY_BY_SKILL = {
    [7000083] = 1, -- 原有投技斩杀之后，首次一闪的等待时间。
    [7000084] = 1, -- 原有另一套投技斩杀之后，首次一闪的等待时间。
    [7000088] = 1, -- 首次一闪斩杀成功之后，下一次连闪的等待时间。
    [7000089] = 1, -- 连闪斩杀成功之后，后续连闪的等待时间。
    [7000111] = 1, -- 蓝球投技斩杀之后，首次一闪的等待时间。
}
local INITIAL_STATE_MAGIC = 7100527
local CHAIN_STATE_MAGIC = 7100528
local EXECUTE_KEY = 105
local ORIGINAL_EXECUTE_GROUP = 700006
local EMPTY_EXECUTE_GROUP = 105001
local FLASH_ACTIONS = { 7000088, 7000089 }
local FLASH_ACTION_BY_STAGE = { initial = 7000088, chain = 7000089 }
local FLASH_DAMAGE_MAGIC = 7100114
-- 【临时伤害引用】7100114是两颗旧范围子弹的伤害，只在本词缀批次中屏蔽，公共配置不改。
-- 7100113为DamageV3：物理倍率10000、弱点伤害倍率22000；只对本次真实命中的锁定实体施加一次。
-- 后续迁移正式专用技能/子弹时替换此引用，并删除相应临时屏蔽及单体施加逻辑。
-- 【待正式化：伤害配置】当前7100114参数为999999999|0|0|0，7100113参数为10000|0|22000|0。
-- 普通数值伤害与Lua斩杀是两层结算；正式子弹应只命中本次指定目标，并自行限制重复命中。
-- 配好正式伤害后，须连同下方SingleTargetDamage的旧效果归零和手动补伤一起迁移，不能只改此处编号。
local TEMP_FLASH_TARGET_DAMAGE_MAGIC = 7100113
-- 【临时全流程无敌】正式迁移到88/89专用技能的起手及退场帧事件。
-- 在请求动作前增加一份Invincible引用，覆盖起手、追击、穿刺和动作退场。
-- 动作与临时移动均结束后撤销；失败、死亡、换手操及词缀移除也成对撤销。
-- 只撤销本词缀增加的一份，不清除其他技能或Buff持有的无敌；资格等待期不无敌。
local TEMP_FLASH_FULL_FLOW_INVINCIBLE = true
local TEMP_FLASH_INVINCIBLE_FLAG = ENpcFlag.Invincible
-- 10米采用水平距离；配套UI的COMMANDER_FLASH_DISTANCE_SQUARED需保持为本值的平方。
local SEARCH_DISTANCE = 10
local AVAILABILITY_CHECK_INTERVAL = 0.05
local ORIGINAL_FLASH_QUALIFICATION = 7100203
local RECORD_KEEP_SECONDS = 60
-- 合法死亡请求仅等待真实确认，不无限占住斩杀键；此超时不是一闪接续等待参数。
local EXECUTION_CONFIRM_TIMEOUT = 5
-- 投技协议正式收尾可能异步完成；缓存已接受的按键最多2.5秒，不延长527/528的表中持续时间。
local THROW_EXIT_INPUT_TIMEOUT = 2.5
-- 排查阶段开启中文诊断；稳定后可关闭，不在每帧重复输出相同等待原因。
local ENABLE_DEBUG_LOG = true

-- 公共世界事件的Lua参数尚未补齐，本版同时提供同号的Lua通知桥。
-- 世界事件用RegisterEvent监听，Lua桥用RegisterLuaEvent监听，两者不是同一条通道。
-- 后续角色主脚本迁移时保留下面的成功入口即可；不会从Lua伪造世界事件。
local EXECUTE_SUCCESS_EVENT = EWorldEvent.NpcExecuteEnemySuccess
local EXECUTE_SUCCESS_LUA_EVENT = 32005

-- 仅对明确的处决伤害做死亡归因；普通攻击打空血量不能算作任意斩杀。
-- 这些来源还必须确认合法破韧，并等NpcDie确认真实死亡。
local EXECUTE_DAMAGE_TYPES = {
    [7100114] = "一闪斩杀",
    [7100115] = "投技斩杀",
    [7100116] = "红球斩杀",
    [7100117] = "红球斩杀",
    [7100118] = "红球斩杀",
    [7100119] = "普攻斩杀",
    [7100120] = "蓝球斩杀",
    [7100128] = "UT斩杀",
}

-- 【临时普通斩杀启动快照】蓝球投技会在释放伤害前恢复目标状态，不能仅以释放时破韧判断否认合法斩杀。
-- 只允许已核对的7000111/7100120配对，从动作启动前冻结破韧目标；其他来源仍走原有伤害前校验。
local EXECUTION_START_MAGIC_BY_ACTION = { [7000111] = 7100120 }

local function runKey(actionId, castId)
    return tostring(actionId) .. ":" .. tostring(castId)
end

function XBuffScript7100524:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._flashInvincibility then self:ReleaseFlashInvincibility("脚本重新初始化") end
    self._runs = self._runs or {}
    for _, run in pairs(self._runs) do run.executionStart = nil end
    self._deathCandidates = self._deathCandidates or {}
    self._confirmedDeaths = self._confirmedDeaths or {}
    self._externalSuccesses = self._externalSuccesses or {}
    self._executedTargets = self._executedTargets or {}
    self._flashRequests = self._flashRequests or {}
    self._finishedSkills = self._finishedSkills or {}
    self._flowSerial = self._flowSerial or 0
    self._pendingGrant = nil
    self._pendingExecutionRun = nil
    self._executionStart = nil
    self._pendingFlashInput = nil
    self._lastKeyDown = false
    self._lastKeyHold = false
    self._terminated = false
    self._availabilityCheckAt = nil
    self._flashTargetUUID = nil
    self._flashTargetBroken = false
    self._singleDamage = SingleTargetDamage.New(self, FLASH_DAMAGE_MAGIC, TEMP_FLASH_TARGET_DAMAGE_MAGIC)
    self:RegisterLuaEvent(EXECUTE_SUCCESS_LUA_EVENT)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    self:Debug("脚本初始化，版本=20261202_女指适配，持有者=" .. tostring(self._uuid)
        .. "，本地角色=" .. tostring(self._proxy:GetLocalPlayerNpcId())
        .. "，单位配置=" .. tostring(template and template.Id)
        .. "，基础单位=" .. tostring(template and template.BaseNpcId))
    self:RefreshFlashAvailability(true)
    self:UpdateInputRoute()
end

function XBuffScript7100524:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EXECUTE_SUCCESS_EVENT)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript7100524:Now()
    return self._proxy:GetNpcTime(self._uuid)
end

function XBuffScript7100524:Debug(message)
    if ENABLE_DEBUG_LOG then XLog.Warning("7100524：" .. message) end
end

function XBuffScript7100524:GetEffectLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > MAX_BUFF_LEVEL then
        local reason = tostring(level)
        if self._invalidLevelReason ~= reason then
            self._invalidLevelReason = reason
            self:Debug("角色=" .. tostring(self._uuid) .. "，主Buff=7100524，拒绝效果，等级不是1至3的整数，实际=" .. reason)
        end
        return
    end
    self._invalidLevelReason = nil
    return level
end

function XBuffScript7100524:RejectFlash(reason)
    self:Debug("斩杀键未启动一闪：" .. reason)
    return false
end

function XBuffScript7100524:AcquireFlashInvincibility(request)
    if not TEMP_FLASH_FULL_FLOW_INVINCIBLE then return true end
    self:ReleaseFlashInvincibility("新一闪接替旧无敌引用")
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then return false end
    local state = { npc = npc, request = request, flowSerial = request.flowSerial }
    self._flashInvincibility = state
    local ok, reason = pcall(function()
        -- 引擎Flag为引用计数；即使已有无敌也必须增加自己的一份，不能借用别人的持续时间。
        self._proxy:AddNpcFlag(self._uuid, TEMP_FLASH_INVINCIBLE_FLAG)
        state.owned = true
        if not self._proxy:CheckNpcFlag(self._uuid, TEMP_FLASH_INVINCIBLE_FLAG) then
            error("引擎无敌标记未生效")
        end
    end)
    if not ok then
        self:ReleaseFlashInvincibility("无敌申请失败：" .. tostring(reason), state)
        return false
    end
    self:Debug("一闪获得全流程无敌，角色=" .. tostring(self._uuid) .. "，动作=" .. tostring(request.actionId)
        .. "，目标=" .. tostring(request.targetUUID) .. "，来源阶段=" .. tostring(request.originStage)
        .. "，流程编号=" .. tostring(request.flowSerial) .. "，无敌标记=" .. tostring(TEMP_FLASH_INVINCIBLE_FLAG))
    return true, state
end

function XBuffScript7100524:ReleaseFlashInvincibility(reason, expected)
    local state = self._flashInvincibility
    if not state or (expected and state ~= expected) then return end
    -- 先摘除本次记录，动作退出或词缀终止重入时不能重复减引用。
    self._flashInvincibility = nil
    if state.owned then
        state.owned = false
        local ok, failure = pcall(function()
            -- 编号被复用或实体已销毁时，不对新的角色减引用。
            if self._proxy.Level:GetActor(self._uuid) == state.npc then
                self._proxy:RemoveNpcFlag(self._uuid, TEMP_FLASH_INVINCIBLE_FLAG)
            end
        end)
        if not ok then self:Debug("一闪无敌撤销异常，需要核对引擎：" .. tostring(failure)) end
    end
    local run = state.run or state.request
    self:Debug("一闪撤销本次无敌引用，原因=" .. tostring(reason) .. "，角色=" .. tostring(self._uuid)
        .. "，动作=" .. tostring(run.actionId) .. "，释放编号=" .. tostring(run.castId)
        .. "，目标=" .. tostring(run.targetUUID) .. "，流程编号=" .. tostring(state.flowSerial))
end

function XBuffScript7100524:RefreshFlashInvincibility()
    local state = self._flashInvincibility
    if not state then return end
    if self._startingFlash == state.request then return end
    local run = state.run
    if run then
        -- 命中/斩杀成功、到达身后或按钮亮起都不等于退场完成。
        if self._flashMotion and self._flashMotion.run == run then return end
        local active, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not run.exited and active and actionId == run.actionId
            and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == run.castId then return end
    end
    self:ReleaseFlashInvincibility("本次动作及临时移动均已结束", state)
end

function XBuffScript7100524:IsLocalCommander()
    if self._terminated or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
        return false
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then return false end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    -- 男女指的基础模板现在分别为7000/7101；7000脚本编号不能代替单位编号判断。
    return template ~= nil and (template.Id == 7000 or template.Id == 7101
        or template.BaseNpcId == 7000 or template.BaseNpcId == 7101)
end

function XBuffScript7100524:HasQualification()
    return self._proxy:CheckBuffByKind(self._uuid, INITIAL_STATE_MAGIC)
        or self._proxy:CheckBuffByKind(self._uuid, CHAIN_STATE_MAGIC)
end

function XBuffScript7100524:GetFlashStage()
    if self._proxy:CheckBuffByKind(self._uuid, INITIAL_STATE_MAGIC) then
        return "initial", INITIAL_STATE_MAGIC
    end
    if self._proxy:CheckBuffByKind(self._uuid, CHAIN_STATE_MAGIC) then
        return "chain", CHAIN_STATE_MAGIC
    end
    return nil
end

function XBuffScript7100524:IsWordFlashRun(run)
    return run ~= nil and run.isFlash == true
        and (run.originStage == "initial" or run.originStage == "chain")
        and run.actionId == FLASH_ACTION_BY_STAGE[run.originStage]
        and run.qualificationMagic == (run.originStage == "initial" and INITIAL_STATE_MAGIC or CHAIN_STATE_MAGIC)
end

function XBuffScript7100524:CancelPendingGrant(reason)
    local pending = self._pendingGrant
    if not pending then return end
    pending.run.grantCancelled = true
    self._pendingGrant = nil
    self:Debug("取消一闪接续等待，原因=" .. tostring(reason) .. "，来源阶段=" .. tostring(pending.run.originStage)
        .. "，技能=" .. tostring(pending.run.skillId) .. "，动作=" .. tostring(pending.run.actionId)
        .. "，释放编号=" .. tostring(pending.run.castId))
end

-- 【临时效果一：机会与优先级】正式迁移到一闪技能组优先级及释放Condition。
-- 只有527/528才是词缀一闪资格；破韧目标和7100203只影响原生斩杀，不授予词缀阶段。
-- 常驻轮询只负责敌人进入/离开范围；可调等待到期后才授予资格。
function XBuffScript7100524:RefreshFlashAvailability(force)
    if not self:IsLocalCommander() then
        self._flashTargetUUID, self._flashTargetBroken = nil, false
        return
    end
    local now = self:Now()
    if not force and self._availabilityCheckAt and now < self._availabilityCheckAt then return end
    self._availabilityCheckAt = now + AVAILABILITY_CHECK_INTERVAL
    local targetUUID, detail = self:SelectFlashTarget(true)
    self._flashTargetUUID = targetUUID
    self._flashTargetBroken = detail ~= nil and detail.broken == true
    local available = self:HasFlashOpportunity()
    if self._lastFlashAvailable ~= available then
        self._lastFlashAvailable = available
        self:Debug("一闪机会变化，可释放=" .. tostring(available) .. "，范围目标=" .. tostring(targetUUID)
            .. "，有破韧目标=" .. tostring(self._flashTargetBroken) .. "，搜索半径=" .. SEARCH_DISTANCE)
    end
end

function XBuffScript7100524:HasFlashOpportunity()
    if not self:IsLocalCommander() or not self._flashTargetUUID then return false end
    if self._pendingGrant or self._pendingExecutionRun then return false end
    local run = self._flashRun or (self._flashMotion and self._flashMotion.run)
    if run and not run.succeeded then return false end
    return self:HasQualification()
end

function XBuffScript7100524:IsLiveEnemy(targetUUID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        return false
    end
    -- 与按钮侧共用引擎阵营关系规则；不同阵营也可能是友方，不能只判断阵营编号不相等。
    local owner = self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level:GetActor(targetUUID)
    if not CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target,
        CS.StatusSyncFight.ENpcTargetType.Enemy) then return false end
    local template = self._proxy:GetNpcTemplate(targetUUID)
    return template ~= nil and (template.Kind == ENpcKind.NormalMonster
        or template.Kind == ENpcKind.EliteMonster or template.Kind == ENpcKind.BossMonster)
end

function XBuffScript7100524:GetRun(actionId, castId)
    if not actionId or actionId <= 0 or not castId or castId <= 0 then
        return nil
    end
    local key = runKey(actionId, castId)
    local run = self._runs[key]
    if not run then
        run = { actionId = actionId, castId = castId, createdAt = self:Now(), hits = {},
            originStage = "normal", flowSerial = self._flowSerial }
        self._runs[key] = run
    end
    return run
end

function XBuffScript7100524:IsSingleActionSkill(skillId, actionId)
    if not skillId or skillId <= 0 then return false end
    -- 只把标准脚本且表中只有这一段动作的Skill视为单动作流程。
    -- 其他自定义或多动作Skill必须明确通知结束，不能用续段间隙推测。
    local ok, single = pcall(function()
        local template = CS.StatusSyncFight.XSkillConfig.GetSkillTemplate(skillId)
        return template ~= nil and template.ScriptID == 0
            and (template.ScriptType == 1 or template.ScriptType == 2)
            and template.ActionList1.Count == 1 and template.ActionList1[0] == actionId
            and template.ActionList2.Count == 0 and template.ActionList3.Count == 0
    end)
    if not ok or not single then
        self._loggedSkillTemplateErrors = self._loggedSkillTemplateErrors or {}
        local key = runKey(skillId, actionId)
        if not self._loggedSkillTemplateErrors[key] then
            self._loggedSkillTemplateErrors[key] = true
            self:Debug("单动作技能结束校验未通过，技能=" .. tostring(skillId)
                .. "，动作=" .. tostring(actionId) .. "，原因="
                .. (ok and "配置不是受支持的标准单动作技能" or tostring(single)))
        end
    end
    return ok and single
end

function XBuffScript7100524:RestoreInputRoute()
    if not self._savedExecuteGroup then
        return
    end
    -- 只恢复本词缀临时换下的组；其他系统已改路由时，不覆盖它的新选择。
    if self._proxy:CheckNpc(self._uuid)
        and self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY) == EMPTY_EXECUTE_GROUP then
        self._proxy:SetSkillGroup(self._uuid, EXECUTE_KEY, self._savedExecuteGroup)
        self:Debug("恢复斩杀键技能组=" .. tostring(self._savedExecuteGroup))
    end
    self._savedExecuteGroup = nil
end

-- 【待正式化：释放与UI联动】当前切空组105001并由Buff读按键；正式按键105的技能组接入后撤掉此接管及恢复路径。
-- 表格入口：d单位A100.xlsm的操作键、技能组、技能及动作；动作AJ列ConditionId关联Npc条件编辑器中的技能释放条件。
-- 技能预检查和执行位于Skill/Common/XSkillBase.lua的IsReady、Exec；专用Skill由技能页O列ScriptID绑定。
-- UI入口：Dev/Client/Assets/XScript/StatusSyncFight/Ui/XUiHaru2FightPTPanel.cs。
-- 同步迁移RefreshPrStartReadyByLockTarget、HasCommanderFlashQualification、IsCommanderFlashInputRouted及按钮短按采样逻辑。
-- 正式UI按阶段资格、有效范围目标和真实释放门禁显示及放行；改Condition不会自动覆盖现有C#判断，7100203也不是词缀独占标记。
function XBuffScript7100524:UpdateInputRoute()
    local needsRoute = self:IsLocalCommander() and (self:HasQualification() or self._pendingGrant ~= nil
        or self._pendingExecutionRun ~= nil
        or self._flashRun ~= nil or self._flashMotion ~= nil
        or (self._savedExecuteGroup and self._proxy:IsKeyHold(EXECUTE_KEY)))
    if not needsRoute then
        self:RestoreInputRoute()
        return
    end
    if self._savedExecuteGroup then
        return
    end
    if self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY) == ORIGINAL_EXECUTE_GROUP then
        self._savedExecuteGroup = ORIGINAL_EXECUTE_GROUP
        -- 105的默认组为空。填-1切到默认空组；填0会从队列回退，可能仍选回原组。
        -- 等待及资格期间保留空组，配套UI只有资格已获得且范围内有目标才放行105。
        -- 无资格且没有词缀流程时恢复原生入口；有资格但没有目标时不误放原生斩杀。
        self._proxy:SetSkillGroup(self._uuid, EXECUTE_KEY, -1)
        self:Debug("接管斩杀键，当前技能组="
            .. tostring(self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY)))
        -- 接管时若旧按键仍按住，不把同一次按压继承为新追击。
        self._waitKeyRelease = self._proxy:IsKeyDown(EXECUTE_KEY) or self._proxy:IsKeyHold(EXECUTE_KEY)
        if self._waitKeyRelease then
            self:Debug("接管时旧斩杀键仍按住，等待抬起后再接受新按压")
        end
    end
end

-- 【临时效果二：一闪索敌】正式迁移到一闪SearchConfig与目标优先级配置。
-- 普通血量只排除血量归零实体；排序量为GetNpcBreakGauge的当前弱点量，不是普通血量。
function XBuffScript7100524:SelectFlashTarget(silent)
    local ids, candidates = {}, {}
    local enemyCount, zeroLifeCount, outOfRangeCount = 0, 0, 0
    -- 先复制编号，避免后续代理查询改写引擎共享缓冲表。
    for _, uuid in ipairs(self._proxy:GetNpcList()) do
        ids[#ids + 1] = uuid
    end
    for _, uuid in ipairs(ids) do
        if self:IsLiveEnemy(uuid) then
            enemyCount = enemyCount + 1
            -- 普通血量只用于排除已血量击杀、死亡标记尚未更新的实体，不参与弱点排序。
            local life = self._proxy:GetNpcAttribValue(uuid, ENpcAttrib.Life)
            if life <= 0 then
                zeroLifeCount = zeroLifeCount + 1
            else
                local distance = self._proxy:GetNpcDistance(self._uuid, uuid, true)
                if distance <= SEARCH_DISTANCE then
                    -- 接口依次返回当前弱点量与最大弱点量；此处按剩余绝对值，不按百分比排序。
                    local gauge, maxGauge = self._proxy:GetNpcBreakGauge(uuid)
                    candidates[#candidates + 1] = {
                        uuid = uuid, distance = distance, life = life,
                        broken = self._proxy:GetNpcInBrokenState(uuid),
                        gauge = gauge, maxGauge = maxGauge,
                    }
                else
                    outOfRangeCount = outOfRangeCount + 1
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        if a.broken ~= b.broken then return a.broken end
        if a.gauge ~= b.gauge then return a.gauge < b.gauge end
        if a.distance ~= b.distance then return a.distance < b.distance end
        return a.uuid < b.uuid
    end)
    local selected = candidates[1]
    if not selected then
        if not silent then
            self:Debug("一闪索敌失败，关卡单位数=" .. #ids .. "，敌方存活标记怪物数=" .. enemyCount
                .. "，血量已为零=" .. zeroLifeCount .. "，范围外=" .. outOfRangeCount
                .. "，搜索半径=" .. SEARCH_DISTANCE)
        end
        return nil
    end
    if not silent then
        self:Debug("一闪选敌，目标=" .. selected.uuid .. "，已破韧=" .. tostring(selected.broken)
            .. "，普通血量=" .. selected.life .. "，弱点剩余=" .. selected.gauge
            .. "，弱点最大=" .. tostring(selected.maxGauge) .. "，水平距离=" .. selected.distance
            .. "，候选数=" .. #candidates .. "，排序=破韧优先再按弱点剩余绝对值")
    end
    return selected.uuid, selected
end

-- 【临时效果三：正常退出处决】正式迁移到一闪技能打断权限及公共处决退出入口。
-- AbortAction会跑动作退出/必跑帧并先关闭投技关系；PB End负责追击倒计时、换人、UI与目标收尾。
-- 不直接切None，不自行移除其他系统持有的锁血/时停Buff，不伪造旧处决成功。
function XBuffScript7100524:ExitExecutionFlow(reason)
    local state = self._proxy:Haru2GetPBAtkState()
    if state == EHaru2PBState.None or state == EHaru2PBState.End then return true end
    local success = self._proxy:Haru2SetPBAtkState(EHaru2PBState.End)
    self:Debug("正常退出原处决流程，原因=" .. tostring(reason) .. "，原PB状态=" .. tostring(state)
        .. "，切换End结果=" .. tostring(success) .. "，当前PB状态=" .. tostring(self._proxy:Haru2GetPBAtkState()))
    return success
end

function XBuffScript7100524:ConsumeQualification(run)
    if not self:IsWordFlashRun(run) then return false end
    if run.consumed then return true end
    if not self._proxy:CheckBuffByKind(self._uuid, run.qualificationMagic) then
        self:Debug("一闪消费失败，实际资格已失效，阶段=" .. tostring(run.originStage)
            .. "，资格=" .. tostring(run.qualificationMagic) .. "，动作=" .. tostring(run.actionId))
        return false
    end
    run.consumed = true
    self._proxy:RemoveBuff(self._uuid, INITIAL_STATE_MAGIC)
    self._proxy:RemoveBuff(self._uuid, CHAIN_STATE_MAGIC)
    self:Debug("一闪消费资格=" .. tostring(run.qualificationMagic) .. "，来源阶段=" .. tostring(run.originStage)
        .. "，动作=" .. tostring(run.actionId) .. "，释放编号=" .. tostring(run.castId))
    return true
end

-- 【临时效果九：旧投技状态归还】正式迁移到公共处决切换接口。
-- 只在旧动作已正常退出、新一闪尚未启动时调用；Interrupt负责双方投技、锁血、重力及受击状态收尾。
-- IsActive包含等待/结束阶段，不能用Throw标记或ControlsPosition代替；不手工清除任何状态引用。
function XBuffScript7100524:ClosePreviousThrowBeforeFlash(previousRun)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local relation = npc and npc.ThrowComponent
    if not npc or not npc.IsLocalControl then return false, "角色或控制权已变化" end
    if self._proxy:TryGetCurrentAction(self._uuid) then return false, "旧动作尚未退出" end
    if not relation or not relation.IsActive then return true end
    local function logState(phase)
        self:Debug("一闪旧投技收尾，阶段=" .. phase .. "，角色=" .. tostring(self._uuid)
            .. "，旧动作=" .. tostring(previousRun and previousRun.actionId)
            .. "，旧释放编号=" .. tostring(previousRun and previousRun.castId)
            .. "，旧目标=" .. tostring(previousRun and previousRun.targetUUID)
            .. "，关系有效=" .. tostring(relation.IsActive) .. "，释放者=" .. tostring(relation.IsCaster)
            .. "，等待中=" .. tostring(relation.Waiting) .. "，控制位置=" .. tostring(relation.ControlsPosition)
            .. "，投技标记=" .. tostring(self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.Throw))
            .. "，锁血标记=" .. tostring(self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.LockLife))
            .. "，PB状态=" .. tostring(self._proxy:Haru2GetPBAtkState()))
    end
    logState("正式退出前")
    -- 被其他角色投技控制时不能借词缀解除控制；只收尾自己作为释放者的旧关系。
    if not relation.IsCaster then return false, "角色仍被其他投技控制" end
    local ok, reason = pcall(function() relation:Interrupt() end)
    logState("正式退出后")
    if not ok then return false, "正式投技退出异常：" .. tostring(reason) end
    if relation.IsActive then return false, "旧投技仍在等待引擎结束确认，保留资格", true end
    return true
end

function XBuffScript7100524:CancelPendingFlashInput(reason)
    if not self._pendingFlashInput then return end
    self._pendingFlashInput = nil
    self:Debug("取消投技收尾后的待放一闪，原因=" .. reason)
end

function XBuffScript7100524:ProcessPendingFlashInput()
    local pending = self._pendingFlashInput
    if not pending then return end
    local stage, magicId = self:GetFlashStage()
    if not self:IsLocalCommander() or pending.flowSerial ~= self._flowSerial
        or stage ~= pending.stage or magicId ~= pending.magicId then
        self:CancelPendingFlashInput("角色、批次或阶段资格已失效")
        return
    end
    if self:Now() - pending.time >= THROW_EXIT_INPUT_TIMEOUT then
        self:CancelPendingFlashInput("正式投技结束确认超时，不再自动请求动作")
        return
    end
    if self._proxy:TryGetCurrentAction(self._uuid) then
        self:CancelPendingFlashInput("等待期间玩家已进入其他动作")
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc.ThrowComponent and npc.ThrowComponent.IsActive then return end
    self._pendingFlashInput = nil
    self:Debug("旧投技正式结束确认，恢复此前已接受的一闪按键请求，阶段=" .. tostring(stage)
        .. "，资格=" .. tostring(magicId) .. "，等待秒数=" .. tostring(self:Now() - pending.time))
    self:TryCastFlash()
end

-- 【待正式化：技能释放接管】本方法目前自行取按键、选动作、打断并以NotCheck启动，不会经过正式Skill的IsReady和Exec。
-- 正式接入后将阶段选择、目标设置和释放确认迁入专用Skill，使用正常动作释放及打断条件；不能保留两条释放入口。
-- 7100203应在预检查前由资格流程提供；预检查只读、不消费资格，实际释放确认成功后才消费本阶段527或528。
-- 当前全流程无敌、旧投技正常退出及释放失败保留资格的规则必须同步迁移，不能仅替换下面一个接口。
function XBuffScript7100524:TryCastFlash()
    if not self:IsLocalCommander() then return self:RejectFlash("持有者不是当前手操指挥官") end
    if self._pendingFlashInput then return self:RejectFlash("上次一闪按键正在等旧投技正式结束") end
    self:RefreshFlashAvailability(true)
    if not self:HasFlashOpportunity() then return self:RejectFlash("没有范围内的一闪机会或上一段尚未斩杀") end
    local stage, qualificationMagic = self:GetFlashStage()
    if not stage then return self:RejectFlash("没有527或528，保留原生斩杀入口") end
    if not self._proxy:CheckCanCastSkill(self._uuid) then
        return self:RejectFlash("引擎判定角色当前不可释放技能")
    end
    local targetUUID = self:SelectFlashTarget()
    if not targetUUID then return self:RejectFlash("范围内没有符合条件的存活敌人") end
    local controlled, controlReason = self._singleDamage:ValidateTargetAuthority(targetUUID)
    if not controlled then return self:RejectFlash("单体结算前置校验失败：" .. tostring(controlReason)) end
    self:UpdateInputRoute()
    -- 原生技能组未成功让出入口时不强行抢放，避免同一次按键启动两个动作。
    if self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY) ~= EMPTY_EXECUTE_GROUP then
        return self:RejectFlash("斩杀键未切到空组，当前组="
            .. tostring(self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY)))
    end
    local previousRun = self._flashRun or (self._flashMotion and self._flashMotion.run) or self._currentRun
    if self:IsWordFlashRun(previousRun) then
        self._singleDamage:CancelRun(previousRun, "新一闪接续，清除旧释放残弹")
    end
    self:StopFlashMotion("新一闪接续，退出上一段临时移动")
    local inAction, currentAction = self._proxy:TryGetCurrentAction(self._uuid)
    if inAction then
        self:Debug("一闪优先打断当前动作，动作=" .. tostring(currentAction) .. "，目标=" .. targetUUID)
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:TryGetCurrentAction(self._uuid) then return self:RejectFlash("当前动作正常退出失败") end
    end
    if not self:ExitExecutionFlow("一闪释放前退出旧处决") then return self:RejectFlash("旧处决End收尾失败") end
    local closed, closeReason, waiting = self:ClosePreviousThrowBeforeFlash(previousRun)
    if not closed then
        if waiting then
            self._pendingFlashInput = { stage = stage, magicId = qualificationMagic,
                flowSerial = self._flowSerial, time = self:Now() }
            self:Debug("缓存一闪按键等待旧投技正式结束，阶段=" .. stage .. "，资格=" .. tostring(qualificationMagic)
                .. "，不消费资格、不提前获得无敌、不重复发送投技中断")
        end
        return self:RejectFlash(closeReason)
    end
    if not self:IsLiveEnemy(targetUUID) or self._proxy:GetNpcAttribValue(targetUUID, ENpcAttrib.Life) <= 0 then
        self:RefreshFlashAvailability(true)
        return self:RejectFlash("打断旧动作后目标已死亡，保留资格")
    end
    if self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.Throw) then return self:RejectFlash("角色投技关系未正常退出") end
    local actionId = FLASH_ACTION_BY_STAGE[stage]
    local previousCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    self._flowSerial = self._flowSerial + 1
    -- 必须在同步动作回调之前固定来源；同号原生动作、按键或破韧目标不能冒充本词缀释放。
    self._startingFlash = { actionId = actionId, targetUUID = targetUUID,
        originStage = stage, qualificationMagic = qualificationMagic, flowSerial = self._flowSerial }
    local protected, protection = self:AcquireFlashInvincibility(self._startingFlash)
    if not protected then
        self._startingFlash = nil
        return self:RejectFlash("全流程无敌申请失败，保留资格")
    end
    -- 目标实体通过此接口明确写入本次动作的目标，不使用镜头锁定或怪物行为目标代替。
    -- 传入目标不会自动移动；下方StartFlashMotion补临时追击，实际命中仍由引擎子弹负责。
    -- 本词缀已自行检查资格、手操者、目标和可释放状态；暂不依赖旧7100203条件。
    -- 底层仍检查死亡和投技关系；上方已经通过正常退出路径打断旧动作。
    local castOk, success = pcall(function()
        return self._proxy:CastSkillActionToNpcNotCheck(self._uuid, actionId, targetUUID, 0, 0)
    end)
    self._startingFlash = nil
    if not castOk or not success then
        self:ReleaseFlashInvincibility("动作请求失败", protection)
        return self:RejectFlash("引擎拒绝动作=" .. tostring(actionId)
            .. (castOk and "" or "，接口异常=" .. tostring(success)))
    end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if castId == previousCastId then
        self._proxy:AbortAction(self._uuid, true)
        self:ExitExecutionFlow("释放回报仍为旧动作批次，拒绝收编")
        self:ReleaseFlashInvincibility("释放回报仍为旧批次", protection)
        return self:RejectFlash("没有取得新动作批次，动作=" .. tostring(actionId) .. "，旧编号=" .. tostring(previousCastId))
    end
    local run = self:GetRun(actionId, castId)
    if not run then
        self._proxy:AbortAction(self._uuid, true)
        self:ExitExecutionFlow("一闪请求未取得有效释放编号，正常收尾")
        self:ReleaseFlashInvincibility("没有有效释放编号", protection)
        return self:RejectFlash("动作已请求，但没有有效释放编号=" .. tostring(castId))
    end
    run.isFlash = true
    run.originStage, run.qualificationMagic = stage, qualificationMagic
    run.targetUUID, run.flowSerial = targetUUID, self._flowSerial
    if protection then protection.run = run end
    if not run.exited then self._flashRun = run end
    local registered, damageReason = self._singleDamage:RegisterRun(run)
    if not registered then
        self._proxy:AbortAction(self._uuid, true)
        self:ExitExecutionFlow("一闪伤害批次登记失败")
        self:ReleaseFlashInvincibility("伤害批次登记失败", protection)
        return self:RejectFlash("单体伤害批次登记失败：" .. tostring(damageReason))
    end
    if not self:StartFlashMotion(run, targetUUID) then
        self._singleDamage:CancelRun(run, "临时追击移动启动失败")
        self._proxy:AbortAction(self._uuid, true)
        self:ReleaseFlashInvincibility("追击移动启动失败", protection)
        return self:RejectFlash("临时追击移动启动失败，保留资格")
    end
    if not self:ConsumeQualification(run) then
        self._singleDamage:CancelRun(run, "释放过程中实际资格消费失败")
        self:StopFlashMotion("释放过程中资格失效，结束本次一闪")
        self._proxy:AbortAction(self._uuid, true)
        self:ExitExecutionFlow("一闪未能消费阶段资格")
        self:ReleaseFlashInvincibility("实际资格消费失败", protection)
        return self:RejectFlash("动作已启动，但实际资格消费失败")
    end
    self:Debug("一闪启动，来源阶段=" .. stage .. "，动作=" .. actionId .. "，目标=" .. targetUUID
        .. "，动作回报目标=" .. tostring(run.targetUUID))
    return true
end

function XBuffScript7100524:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    self._executionStart = nil
    local magicId = EXECUTION_START_MAGIC_BY_ACTION[actionId]
    if not magicId or isAbort or self._startingFlash or not self:IsLocalCommander() then return end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local action = npc and npc.SkillActionComponent.CurrentSkillAction
    local broken = self:IsLiveEnemy(targetId) and self._proxy:GetNpcInBrokenState(targetId)
    self:Debug("普通斩杀启动校验，动作=" .. tostring(actionId) .. "，目标=" .. tostring(targetId)
        .. "，启动时已破韧=" .. tostring(broken) .. "，对应伤害=" .. tostring(magicId))
    if not broken or not action or action.Id ~= actionId then return end
    -- Before事件先于Cast中的Reset(true)，此刻还是旧CastId；只允许After确认的下一批次接走。
    self._executionStart = { action = action, actionId = actionId, castId = action.CastId + 1,
        targetUUID = targetId, target = self._proxy.Level:GetActor(targetId), magicId = magicId,
        flowSerial = self._flowSerial }
end

function XBuffScript7100524:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or isAbort then return end
    local run = self:GetRun(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))
    if not run then
        self:Debug("动作开始但无法记录有效释放编号，动作=" .. tostring(actionId))
        return
    end
    local _, skillId, skillCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    run.skillId, run.skillCastId = skillId, skillCastId
    run.targetUUID = targetId
    local start = self._executionStart
    self._executionStart = nil
    local npc = self._proxy.Level:GetActor(self._uuid)
    if start and start.actionId == actionId and start.castId == run.castId and start.targetUUID == targetId
        and start.flowSerial == self._flowSerial and npc and npc.SkillActionComponent.CurrentSkillAction == start.action then
        run.executionStart = start
        self:Debug("冻结普通斩杀合法启动，动作=" .. tostring(actionId) .. "，释放编号=" .. tostring(run.castId)
            .. "，目标=" .. tostring(targetId) .. "，启动破韧有效，释放时允许使用同一目标快照")
    end
    run.singleActionSkill = self:IsSingleActionSkill(skillId, actionId)
    self._currentRun = run
    self:Debug("动作开始，动作=" .. tostring(actionId) .. "，释放编号=" .. tostring(run.castId)
        .. "，技能=" .. tostring(skillId) .. "，技能释放编号=" .. tostring(skillCastId)
        .. "，目标=" .. tostring(targetId))
    -- 只接本词缀已经发出的明确请求，绝不按同号动作、按键或附近破韧目标收编原生斩杀。
    local request = self._startingFlash
    if request and request.actionId == actionId and request.targetUUID == targetId then
        run.isFlash = true
        run.originStage, run.qualificationMagic = request.originStage, request.qualificationMagic
        run.flowSerial = request.flowSerial
        if self._flashInvincibility and self._flashInvincibility.request == request then
            self._flashInvincibility.run = run
        end
        self._flashRun = run
        self:Debug("确认词缀一闪请求，来源阶段=" .. tostring(run.originStage)
            .. "，资格=" .. tostring(run.qualificationMagic) .. "，动作=" .. tostring(actionId)
            .. "，释放编号=" .. tostring(run.castId) .. "，目标=" .. tostring(targetId))
    end
end

function XBuffScript7100524:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    local run = self._runs[runKey(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))]
    if not run then
        self:Debug("动作结束但没有关联释放记录，动作=" .. tostring(actionId))
        return
    end
    run.exited, run.aborted = true, isAbort
    run.ownExecutionExit = self._executingRun == run
    local awaitingDeath = run.executionRequested and not run.succeeded and not isAbort
    if self._singleDamage and self:IsWordFlashRun(run) then
        self._singleDamage:OnActionEnd(run, not run.ownExecutionExit and (isAbort or (not run.succeeded and not awaitingDeath)),
            run.ownExecutionExit and "本次合法斩杀导致动作退出" or "本次动作结束或外部中断")
    end
    self:Debug("动作结束，动作=" .. tostring(actionId) .. "，释放编号=" .. tostring(run.castId)
        .. "，是否中断=" .. tostring(isAbort) .. "，单动作技能=" .. tostring(run.singleActionSkill))
    if run.isFlash then
        self:Debug("一闪动作结束核对，动作=" .. tostring(actionId) .. "，释放编号=" .. tostring(run.castId)
            .. "，指定目标=" .. tostring(run.targetUUID) .. "，实际命中次数=" .. tostring(run.hitCount or 0)
            .. "，指定目标已命中=" .. tostring(run.hitTargets ~= nil and run.hitTargets[run.targetUUID] == true)
            .. "，本次已斩杀=" .. tostring(run.succeeded == true)
            .. "，自身斩杀退出=" .. tostring(run.ownExecutionExit == true)
            .. "，退出时无敌=" .. tostring(self._proxy:CheckNpcFlag(self._uuid, TEMP_FLASH_INVINCIBLE_FLAG))
            .. "，角色时刻=" .. tostring(self:Now()))
    end
    if run.singleActionSkill then self:OnSkillExecutionFinished(run.skillId, run.skillCastId) end
    if self._currentRun == run then self._currentRun = nil end
    if self._flashRun == run then self._flashRun = nil end
    if run.isFlash and not run.ownExecutionExit and not run.succeeded then
        if not awaitingDeath then
            run.grantCancelled = true
            if self._pendingExecutionRun == run then self._pendingExecutionRun = nil end
        end
        if self._pendingGrant and self._pendingGrant.run == run then
            self:CancelPendingGrant("一闪外部中断或没有合法斩杀")
        end
        if self._flashMotion and self._flashMotion.run == run then
            self:StopFlashMotion("一闪动作正常结束或外部中断")
        end
        self:ExitExecutionFlow(awaitingDeath and "动作自然结束，保留已请求斩杀的死亡确认" or "一闪没有确认斩杀，结束本次流程")
    end
    self:RefreshFlashInvincibility()
    self:RefreshFlashAvailability(true)
end

-- 【临时效果四：一闪伤害与真实命中】正式迁移到独立一闪伤害Magic及正式命中事件。
-- 只改本词缀实际启动的一闪伤害，不扩大碰撞框、不给索敌目标伪造命中。
function XBuffScript7100524:ChangeDamageBeforeCalc(args)
    Base.ChangeDamageBeforeCalc(self, args)
    if self._singleDamage and self._singleDamage:OnBeforeCalc(args) then
        self._deathCandidates[args.Target] = nil
        return
    end
    if not args or not self:IsLocalCommander() or args.Launcher ~= self._uuid then return end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    -- 角色Lua直接ApplyMagic的UTKill等效果不带来源动作，使用当时仍活动的动作快照。
    -- 只为明确的处决Magic做这项归因；不能把普通伤害或旧子弹随便归给当前技能。
    if not run and EXECUTE_DAMAGE_TYPES[args.Id] and (args.SkillActionId or 0) == 0 then
        local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if active then run = self._runs[runKey(actionId, castId)] end
    end
    if EXECUTE_DAMAGE_TYPES[args.Id] then
        self:Debug("处决伤害到达，伤害=" .. tostring(args.Id) .. "，目标=" .. tostring(args.Target)
            .. "，动作=" .. tostring(args.SkillActionId) .. "，释放编号=" .. tostring(args.SkillActionCastId)
            .. "，已关联动作=" .. tostring(run ~= nil)
            .. "，目标已破韧=" .. tostring(self:IsLiveEnemy(args.Target)
                and self._proxy:GetNpcInBrokenState(args.Target)))
    end
    if not run then return end
    if self:IsWordFlashRun(run) then
        -- 词缀一闪仅经固定单体伤害快照结算，不能从旧范围效果或其它伤害补做普通斩杀归因。
        self._deathCandidates[args.Target] = nil
    elseif EXECUTE_DAMAGE_TYPES[args.Id] and self:IsLiveEnemy(args.Target) then
        local broken = self._proxy:GetNpcInBrokenState(args.Target)
        local start = run.executionStart
        local legalStart = start and not run.aborted and start.magicId == args.Id
            and start.actionId == args.SkillActionId and start.castId == args.SkillActionCastId
            and start.targetUUID == args.Target and start.target == self._proxy.Level:GetActor(args.Target)
            and start.flowSerial == self._flowSerial
        if not broken and not legalStart then
            self._deathCandidates[args.Target] = nil
            return
        end
        if not broken then
            self:Debug("普通斩杀释放使用启动破韧快照，动作=" .. tostring(run.actionId)
                .. "，释放编号=" .. tostring(run.castId) .. "，目标=" .. tostring(args.Target)
                .. "，伤害=" .. tostring(args.Id) .. "，释放时已退出破韧，仍等待真实死亡确认")
        end
        self._deathCandidates[args.Target] = {
            run = run, magicId = args.Id, executeType = EXECUTE_DAMAGE_TYPES[args.Id],
            sourceActionId = args.SkillActionId, sourceCastId = args.SkillActionCastId,
        }
    else
        self._deathCandidates[args.Target] = nil
    end
end

function XBuffScript7100524:AfterDamageCalc(args)
    Base.AfterDamageCalc(self, args)
    if self._singleDamage then self._singleDamage:OnAfterCalc(args) end
end

function XBuffScript7100524:QueueFlashExecution(run, targetUUID, magicId)
    if not self:IsWordFlashRun(run) or not run.consumed or targetUUID ~= run.targetUUID
        or run.succeeded or self._executedTargets[targetUUID] or not self:IsLiveEnemy(targetUUID)
        or self._proxy:GetNpcAttribValue(targetUUID, ENpcAttrib.Life) <= 0 then
        return
    end
    self._flashRequests[targetUUID] = { run = run, magicId = magicId }
end

-- 【待正式化：正式伤害监听入口】现在真实命中由SingleTargetDamage接管；撤掉替代结算后，需要在此接上正式子弹的伤害确认。
-- 按施放者、冻结目标、动作及释放批次关联伤害前后与破韧证据，并按本次命中去重；不能只凭同一个Magic编号归因。
-- 正式正常伤害不再手动ApplyMagic；先完整结算普通伤害和弱点伤害，再决定是否请求单目标斩杀。
-- 同步改下方OnNpcBrokenAfter及斩杀门禁，不能只删掉下一行而不补命中记录，否则一闪不会获得有效斩杀请求。
function XBuffScript7100524:HandleDamage(args)
    if not args then return end
    if self._singleDamage and self._singleDamage:HandleDamage(args) then return end
    local external = self._externalSuccesses[args.TargetId]
    if external and (args.LauncherId ~= self._uuid or args.MagicId ~= external.magicId
        or args.SkillActionId ~= external.run.actionId or args.SkillActionCastId ~= external.run.castId) then
        self._externalSuccesses[args.TargetId] = nil
    end
    local candidate = self._deathCandidates[args.TargetId]
    if candidate and (args.LauncherId ~= self._uuid or args.MagicId ~= candidate.magicId
        or args.SkillActionId ~= candidate.sourceActionId or args.SkillActionCastId ~= candidate.sourceCastId) then
        self._deathCandidates[args.TargetId] = nil
    end
    if args.LauncherId ~= self._uuid then return end
end

function XBuffScript7100524:OnNpcBrokenAfter(launcherId, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherId, targetUUID, magicId)
    local handled = self._singleDamage and self._singleDamage:OnNpcBrokenAfter(launcherId, targetUUID, magicId)
    self:RefreshFlashAvailability(true)
    self:UpdateInputRoute()
    if handled then return end
end

-- 【临时效果五：命中破韧目标后的斩杀】正式迁移到统一斩杀请求及死亡结算入口。
-- 两个分支：伤害前已经破韧；本次真实命中造成破韧。血量击杀、空挥、他人破韧均不冒充成功。
-- 只处理本次冻结的技能目标；旁边怪物即使已经破韧，也不能计入本次一闪斩杀。
-- 【待正式化：保留斩杀层】普通Damage负责数值，符合破韧条件后才走NpcDie和真实死亡确认，不再补一段巨大伤害。
-- 正式伤害接入后，当前_singleDamage的校验及执行快照须改接正式命中批次；不能连同替代伤害一起删掉合法性与防重复校验。
-- 死亡归因、统一成功通知、动作目标死亡后的穿刺保留和处决退出仍需保留，成功确认后才安排下一次528资格。
function XBuffScript7100524:ProcessFlashExecutions()
    for targetUUID, request in pairs(self._flashRequests) do
        local run = request.run
        if not self:IsWordFlashRun(run) or targetUUID ~= run.targetUUID or run.succeeded
            or self._executedTargets[targetUUID] or not self:IsLiveEnemy(targetUUID)
            or not self._proxy:GetNpcInBrokenState(targetUUID)
            or self._proxy:GetNpcAttribValue(targetUUID, ENpcAttrib.Life) <= 0
            or (run.aborted and not run.ownExecutionExit) then
            self._flashRequests[targetUUID] = nil
        elseif not self._proxy:CheckNpcFlag(targetUUID, ENpcFlag.LockLife)
            and not self._singleDamage:CanProcessFlashExecution(request, targetUUID) then
            -- 只接受完成一次真实单体伤害后形成的请求，不接受手工命中或旧范围效果补出的斩杀。
            self._flashRequests[targetUUID] = nil
        elseif not self._proxy:CheckNpcFlag(targetUUID, ENpcFlag.LockLife)
            and self:PreserveFlashActionBeforeExecution(run, targetUUID) then
            -- 不在伤害回调中杀死目标，先让本次普通伤害及削韧完整结算。
            -- 保留目标的锁血关系；每次释放最多斩杀冻结的一个技能目标。
            self._flashRequests[targetUUID] = nil
            self._deathCandidates[targetUUID] = { run = run, magicId = request.magicId, executeType = "一闪斩杀" }
            run.executionRequested, run.executionRequestedAt = true, self:Now()
            self._pendingExecutionRun = run
            self._executingRun = run
            local executed, executeError = self._singleDamage:WithFlashExecution(request, targetUUID, function()
                self._proxy:NpcDie(targetUUID, request.magicId, self._uuid)
            end)
            self._executingRun = nil
            if not executed then
                if self._pendingExecutionRun == run then self._pendingExecutionRun = nil end
                self._deathCandidates[targetUUID] = nil
                run.grantCancelled = true
                self:Debug("一闪单目标斩杀失败，目标=" .. tostring(targetUUID) .. "，动作=" .. tostring(run.actionId)
                    .. "，释放编号=" .. tostring(run.castId) .. "，原因=" .. tostring(executeError))
            end
        elseif run.exited then
            self._flashRequests[targetUUID] = nil
        end
    end
end

-- 【临时效果八：斩杀后保留穿刺动作】正式迁移到专用一闪动作的目标失效策略及退场阶段。
-- 旧88/89带处决Tag，实体目标死亡会自动Abort；只在真实命中后、斩杀指定目标前改成本次位置目标。
-- 不修改IsThrow、共享模板或投技关系；伤害/死亡归因仍使用run.targetUUID，目标切换走正常镜像同步。
function XBuffScript7100524:PreserveFlashActionBeforeExecution(run, targetUUID)
    if not run.isFlash or run.targetUUID ~= targetUUID or run.targetDetached or run.exited then return true end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local action = npc and npc.SkillActionComponent.CurrentSkillAction
    if not action or action.Id ~= run.actionId or action.CastId ~= run.castId then return false end
    if npc.ThrowComponent and npc.ThrowComponent.IsActive then
        if run.detachWaitReason ~= "真实投技关系尚未结束" then
            run.detachWaitReason = "真实投技关系尚未结束"
            self:Debug("一闪斩杀等待：" .. run.detachWaitReason .. "，目标=" .. tostring(targetUUID))
        end
        return false
    end
    local ok, reason = pcall(function()
        local data = CS.StatusSyncFight.XRepTargetPosition()
        data.TargetType = CS.StatusSyncFight.EUnifiedTargetType.Position
        data.UID, data.BelongingUUID = 0, 0
        data.Position = self._proxy:GetNpcPosition(targetUUID)
        local proto = CS.StatusSyncFight.RpcSkillActionTargetChanged()
        proto.SkillActionId, proto.NewTargetData = run.actionId, data
        action:HandleTargetChanged(proto)
        if not action.UnifiedTarget or action.UnifiedTarget.TargetType ~= data.TargetType
            or action.UnifiedTarget.HasBelongingActor then error("本次动作未成功切换为位置目标") end
        npc.SkillActionComponent:OnSkillActionTargetChanged(action)
    end)
    if not ok then
        reason = tostring(reason)
        if run.detachWaitReason ~= reason then
            run.detachWaitReason = reason
            self:Debug("一闪位置目标切换失败，暂不斩杀：" .. reason .. "，动作=" .. tostring(run.actionId)
                .. "，释放编号=" .. tostring(run.castId) .. "，目标=" .. tostring(targetUUID))
        end
        return false
    end
    run.targetDetached = true
    run.detachWaitReason = nil
    self:Debug("真实命中后将一闪动作目标转成位置，保留穿刺动画；动作=" .. tostring(run.actionId)
        .. "，释放编号=" .. tostring(run.castId) .. "，已命中敌人=" .. tostring(targetUUID))
    return true
end

function XBuffScript7100524:ConfirmExecution(targetUUID, run, executeType)
    if self._executedTargets[targetUUID] or not run then return end
    local death = self._confirmedDeaths[targetUUID]
    if not death or death.killerUUID ~= self._uuid then return end
    local wordFlash = self:IsWordFlashRun(run)
    if wordFlash then
        if not run.consumed or targetUUID ~= run.targetUUID or run.grantCancelled then
            self:Debug("忽略非法一闪斩杀归因，阶段=" .. tostring(run.originStage)
                .. "，已消费资格=" .. tostring(run.consumed) .. "，实际目标=" .. tostring(targetUUID)
                .. "，技能目标=" .. tostring(run.targetUUID))
            return
        end
    elseif run.originStage ~= "normal" or run.isFlash then
        -- 未消费资格的错误一闪记录不能退回普通斩杀，再补发527。
        self:Debug("拒绝来源不完整的斩杀奖励，阶段=" .. tostring(run.originStage)
            .. "，动作=" .. tostring(run.actionId) .. "，释放编号=" .. tostring(run.castId))
        return
    end
    -- 目标生命周期去重先于通知，防止Lua桥回流或其他效果引发嵌套事件。
    self._executedTargets[targetUUID] = true
    if not run.succeeded then
        -- 成功桥可以晚于NpcDie到达，等待仍从已记录的真实死亡时刻起算。
        run.succeeded, run.successAt = true, death.time
        if self._pendingExecutionRun == run then self._pendingExecutionRun = nil end
        run.chainSuccess = wordFlash
        -- 每次释放只安排一次资格；旧普通斩杀晚到的事件不能覆盖已经开始的首次/连闪阶段。
        if run.flowSerial == self._flowSerial and not run.granted and not run.grantCancelled then
            self:CancelPendingGrant("新的一次合法斩杀接替旧等待")
            local sourceId = run.skillId and run.skillId > 0 and run.skillId or run.actionId
            local delay = math.max(0, FLASH_OPEN_DELAY_BY_SKILL[sourceId] or DEFAULT_FLASH_OPEN_DELAY)
            local grantMagic = wordFlash and CHAIN_STATE_MAGIC or INITIAL_STATE_MAGIC
            run.grantScheduled = true
            self._pendingGrant = { run = run, magicId = grantMagic,
                readyAt = run.successAt + delay, flowSerial = self._flowSerial }
            self:Debug("斩杀后安排一闪窗口，来源阶段=" .. tostring(run.originStage)
                .. "，来源技能=" .. tostring(run.skillId) .. "，动作=" .. tostring(run.actionId)
                .. "，释放编号=" .. tostring(run.castId) .. "，等待秒数=" .. tostring(delay)
                .. "，确认时刻=" .. tostring(run.successAt) .. "，开放时刻=" .. tostring(self._pendingGrant.readyAt)
                .. "，届时授予资格=" .. tostring(grantMagic))
        else
            run.grantCancelled = true
            self:Debug("旧释放斩杀仍发送统一通知，但不覆盖当前资格，动作=" .. tostring(run.actionId)
                .. "，释放编号=" .. tostring(run.castId) .. "，来源阶段=" .. tostring(run.originStage))
        end
    end
    self:Debug("斩杀确认，来源阶段=" .. tostring(run.originStage) .. "，类型=" .. tostring(executeType)
        .. "，目标=" .. targetUUID)
    self._proxy:DispatchLuaEvent(ELuaEventTarget.NpcAllScript, EXECUTE_SUCCESS_LUA_EVENT, {
        LauncherUUID = self._uuid, TargetUUID = targetUUID,
        SkillActionId = run.actionId, SkillActionCastId = run.castId,
        SkillId = run.skillId, SkillCastId = run.skillCastId, OriginStage = run.originStage,
        DeathMagicId = death.magicId,
        ExecuteType = executeType, DeathConfirmed = true,
        FromBuff7100524 = true,
    })
    -- 【临时效果六：可调接续窗口】真实斩杀后按来源技能等待，未到期时不发资格、不开放按钮。
    -- 正式迁移到统一斩杀成功事件及正式接续帧事件；不在发子弹或播放动画时提前当作斩杀。
    self:ProcessGrants()
    self:RefreshFlashAvailability(true)
    self:UpdateInputRoute()
end

-- 统一成功入口：接受未来补齐的世界事件，或其他斩杀流程发送的Lua桥通知。
-- 字段约定见本目录接入说明；事件早于真实死亡时暂存，不提前发资格。
function XBuffScript7100524:OnExecuteEnemySuccess(args)
    if not args then
        if not self._loggedEmptyExecuteEvent then
            self._loggedEmptyExecuteEvent = true
            self:Debug("统一斩杀事件没有Lua参数，本次无法关联斩杀目标")
        end
        return
    end
    if not args or not self:IsLocalCommander() or args.LauncherUUID ~= self._uuid then return end
    if args.SkillFinished then
        self:OnSkillExecutionFinished(args.SkillId, args.SkillCastId)
    end
    if not args.TargetUUID or args.TargetUUID == self._uuid or args.DeathMagicId == nil
        or self._executedTargets[args.TargetUUID] then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run then return end
    self._externalSuccesses[args.TargetUUID] = {
        run = run, executeType = args.ExecuteType, magicId = args.DeathMagicId, time = self:Now(),
    }
    local death = self._confirmedDeaths[args.TargetUUID]
    if death and death.magicId == args.DeathMagicId then
        self:ConfirmExecution(args.TargetUUID, run, args.ExecuteType)
    end
end

-- 多动作Skill没有可靠的全流程结束查询，不能用“当前没有Action”代替结束。
-- 后续该Skill最后一段真正结束时，从统一通知桥携带SkillFinished及本批次编号调用。
function XBuffScript7100524:OnSkillExecutionFinished(skillId, skillCastId)
    if skillId and skillId > 0 and skillCastId and skillCastId > 0 then
        if not self._finishedSkills[runKey(skillId, skillCastId)] then
            self:Debug("整套技能结束，技能=" .. tostring(skillId) .. "，释放编号=" .. tostring(skillCastId))
        end
        self._finishedSkills[runKey(skillId, skillCastId)] = true
    end
end

function XBuffScript7100524:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
    deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, reviveType, reviveId)
    local singleHandled, singleRun, singleKind
    if self._singleDamage then
        singleHandled, singleRun, singleKind = self._singleDamage:OnNpcDieEvent(npcUUID, killerUUID, magicId)
    end
    if singleHandled then
        self._externalSuccesses[npcUUID] = nil
        self._deathCandidates[npcUUID] = singleKind == "一闪斩杀"
            and { run = singleRun, magicId = magicId, executeType = singleKind } or nil
    end
    -- 此接口的第一个参数来自事件NpcId，实际是Npc.UUID，不是单位表的配置编号。
    local previousDeath = self._confirmedDeaths[npcUUID]
    if not previousDeath or previousDeath.killerUUID ~= killerUUID or previousDeath.magicId ~= magicId then
        self._confirmedDeaths[npcUUID] = { killerUUID = killerUUID, magicId = magicId, time = self:Now() }
    end
    local candidate = self._deathCandidates[npcUUID]
    local external = self._externalSuccesses[npcUUID]
    if not isPlayer and killerUUID == self._uuid then
        self:Debug("敌人死亡，目标=" .. tostring(npcUUID) .. "，死亡伤害=" .. tostring(magicId)
            .. "，有处决记录=" .. tostring(candidate ~= nil)
            .. "，有成功通知=" .. tostring(external ~= nil))
    end
    if self:IsLocalCommander() and not isPlayer and killerUUID == self._uuid then
        if candidate and candidate.magicId == magicId then
            self:ConfirmExecution(npcUUID, candidate.run, candidate.executeType)
        elseif external and external.magicId == magicId
            and self:Now() - external.time <= RECORD_KEEP_SECONDS then
            self:ConfirmExecution(npcUUID, external.run, external.executeType)
        end
    end
    self._deathCandidates[npcUUID] = nil
    self._externalSuccesses[npcUUID] = nil
    self._flashRequests[npcUUID] = nil
    if npcUUID == self._uuid then
        self:CancelPendingGrant("指挥官死亡")
        self:CancelPendingFlashInput("指挥官死亡")
        self._executionStart = nil
        for _, run in pairs(self._runs) do run.executionStart = nil end
        self._pendingExecutionRun = nil
        if self._singleDamage then self._singleDamage:Stop("指挥官死亡") end
        self:StopFlashMotion("指挥官死亡，停止临时追击")
        self:ReleaseFlashInvincibility("指挥官死亡")
        self:RestoreInputRoute()
    end
    self:RefreshFlashAvailability(true)
    self:UpdateInputRoute()
end

function XBuffScript7100524:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self._executedTargets[npcUUID] = nil
    self._confirmedDeaths[npcUUID] = nil
    self._deathCandidates[npcUUID] = nil
    self._externalSuccesses[npcUUID] = nil
    self._flashRequests[npcUUID] = nil
    for _, run in pairs(self._runs) do
        if run.executionStart and run.executionStart.targetUUID == npcUUID then run.executionStart = nil end
    end
    if npcUUID == self._uuid and self._singleDamage and self._singleDamage.stopped and self:IsLocalCommander() then
        local resumed, reason = self._singleDamage:Resume()
        if not resumed then self:Debug("复活后单体伤害恢复失败：" .. tostring(reason)) end
    end
    self:RefreshFlashAvailability(true)
    self:UpdateInputRoute()
end

function XBuffScript7100524:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and (buffId == INITIAL_STATE_MAGIC or buffId == CHAIN_STATE_MAGIC
        or buffId == ORIGINAL_FLASH_QUALIFICATION) then
        self:RefreshFlashAvailability(true)
        self:UpdateInputRoute()
    end
end

-- 【待正式化：资格与放行标记】这里仍负责合法斩杀后等待到期再授予527/528，不改为等待整套技能结束。
-- 后续在可释放窗口开放时提供7100203，保证正式IsReady检查前已存在；授予前不能要求已持有将要授予的标记。
-- 527的3秒、528的1秒及来源阶段继续独立维护；7100203的时长、消费和回收须与窗口衔接，并避免删掉原生流程的标记实例。
-- 当前仅监听原生7100203，尚未由本词缀添加；本次备注不表示已完成标记或正式技能接入。
function XBuffScript7100524:ProcessGrants()
    if not self:IsLocalCommander() then return end
    local pending = self._pendingGrant
    if not pending then return end
    local run = pending.run
    if pending.flowSerial ~= self._flowSerial or run.granted or run.grantCancelled or not run.succeeded then
        self:CancelPendingGrant("来源批次已失效或奖励已经处理")
        return
    end
    if self:Now() < pending.readyAt then return end
    local level = self:GetEffectLevel()
    if not level then self:CancelPendingGrant("主Buff等级无效，不授予资格"); return end
    -- 先摘除等待、标记已奖励，再施加Magic，避免同步Buff事件和成功通知重入奖励。
    self._pendingGrant, run.granted = nil, true
    self._proxy:RemoveBuff(self._uuid, INITIAL_STATE_MAGIC)
    self._proxy:RemoveBuff(self._uuid, CHAIN_STATE_MAGIC)
    self._proxy:ApplyMagic(self._uuid, self._uuid, pending.magicId, level)
    self:Debug("一闪等待到期授予资格=" .. tostring(pending.magicId) .. "，来源阶段=" .. tostring(run.originStage)
        .. "，主Buff等级=" .. level
        .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. tostring(run.actionId)
        .. "，释放编号=" .. tostring(run.castId) .. "，实际开放时刻=" .. tostring(self:Now())
        .. "，动作是否结束=" .. tostring(run.exited == true) .. "，资格施加结果=" .. tostring(self:HasQualification()))
end

function XBuffScript7100524:HandleEvent(eventType, args)
    if self._terminated then return end
    if eventType == EXECUTE_SUCCESS_EVENT then
        self:OnExecuteEnemySuccess(args)
    elseif eventType == EWorldEvent.NpcDamage then
        -- 保留原始事件的SkillActionCastId，基类伤害转发没有传出这个字段。
        self:HandleDamage(args)
    else
        Base.HandleEvent(self, eventType, args)
    end
end

function XBuffScript7100524:HandleLuaEvent(eventType, args)
    Base.HandleLuaEvent(self, eventType, args)
    if not self._terminated and eventType == EXECUTE_SUCCESS_LUA_EVENT then
        self:OnExecuteEnemySuccess(args)
    end
end

function XBuffScript7100524:Update(dt)
    Base.Update(self, dt)
    local localCommander = self:IsLocalCommander()
    if self._lastLocalCommander ~= localCommander then
        self._lastLocalCommander = localCommander
        self:Debug("手操指挥官校验=" .. tostring(localCommander))
        if self._singleDamage then
            if not localCommander then
                self._singleDamage:Stop("手操指挥官或控制权已变化，取消旧伤害批次")
            elseif self._singleDamage.stopped then
                local resumed, reason = self._singleDamage:Resume()
                if not resumed then self:Debug("恢复手操后单体伤害恢复失败：" .. tostring(reason)) end
            end
        end
    end
    if not localCommander then
        self:CancelPendingGrant("手操指挥官或控制权已变化")
        self:CancelPendingFlashInput("手操指挥官或控制权已变化")
        self._executionStart = nil
        for _, run in pairs(self._runs) do run.executionStart = nil end
        if self._pendingExecutionRun then
            self._pendingExecutionRun.grantCancelled = true
            self._pendingExecutionRun = nil
        end
        self:StopFlashMotion("手操指挥官或控制权已变化")
        self:ReleaseFlashInvincibility("手操指挥官或控制权已变化")
        self:RestoreInputRoute()
        return
    end
    local motion = self._flashMotion
    local _, motionReason = self:UpdateFlashMotion(dt)
    self._singleDamage:ProcessPendingDamage()
    self:ProcessFlashExecutions()
    local waitingExecution = self._pendingExecutionRun
    if waitingExecution and self:Now() - waitingExecution.executionRequestedAt >= EXECUTION_CONFIRM_TIMEOUT then
        waitingExecution.grantCancelled = true
        self._pendingExecutionRun = nil
        self._deathCandidates[waitingExecution.targetUUID] = nil
        self:Debug("一闪合法死亡请求确认超时，结束本次接续，动作=" .. tostring(waitingExecution.actionId)
            .. "，释放编号=" .. tostring(waitingExecution.castId) .. "，目标=" .. tostring(waitingExecution.targetUUID))
    end
    self:ProcessGrants()
    -- 临时追击失败不能留旧动画位移继续推人；先结算已确认命中，再正常结束本次动作。
    -- 到达后的自然归还、其他动作接管和已经退出的动作不在这里重复打断。
    if motion and not self._flashMotion and not motion.arrived then
        local inAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if inAction and actionId == motion.actionId
            and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == motion.castId then
            self:Debug("临时追击停止，正常退出本次一闪，原因=" .. tostring(motionReason)
                .. "，动作=" .. tostring(actionId) .. "，释放编号=" .. tostring(motion.castId))
            self._proxy:AbortAction(self._uuid, true)
            self:ExitExecutionFlow("临时追击失败或失效，结束本次一闪")
        end
    end
    self:RefreshFlashInvincibility()
    self:RefreshFlashAvailability(false)
    self:UpdateInputRoute()
    self:ProcessPendingFlashInput()
    local down = self._proxy:IsKeyDown(EXECUTE_KEY)
    local hold = self._proxy:IsKeyHold(EXECUTE_KEY)
    if down and not self._lastKeyDown then
        self:Debug("收到斩杀键按下，角色=" .. tostring(self._uuid)
            .. "，当前组=" .. tostring(self._proxy:GetSkillGroupByOperationKey(self._uuid, EXECUTE_KEY))
            .. "，有资格=" .. tostring(self:HasQualification()))
    elseif not hold and self._lastKeyHold then
        self:Debug("收到斩杀键抬起，角色=" .. tostring(self._uuid))
    end
    if self._waitKeyRelease then
        if not down and not hold then
            self._waitKeyRelease = false
            self:Debug("旧斩杀键已抬起，可以接受下一次按压")
        end
    -- 【临时输入补偿】按下边沿逐渲染帧清除，Buff低频采样时也接受新一轮长按起沿。
    -- 仍需上一轮已经抬起；成功后继续按住不会自动连闪，正式Skill接入后移除此补偿。
    elseif ((down and not self._lastKeyDown) or (hold and not self._lastKeyHold)) and self:HasQualification() then
        self:TryCastFlash()
    end
    self._lastKeyDown = down
    self._lastKeyHold = hold
    self:UpdateInputRoute()
    local now = self:Now()
    for key, run in pairs(self._runs) do
        if run.exited and now - run.createdAt > RECORD_KEEP_SECONDS then self._runs[key] = nil end
    end
    for targetUUID, death in pairs(self._confirmedDeaths) do
        if now - death.time > RECORD_KEEP_SECONDS then self._confirmedDeaths[targetUUID] = nil end
    end
    for targetUUID, external in pairs(self._externalSuccesses) do
        if now - external.time > RECORD_KEEP_SECONDS then self._externalSuccesses[targetUUID] = nil end
    end
end

function XBuffScript7100524:CancelControl()
    -- 引擎失去本控后停止更新Buff，不能只等下一次Update才归还无敌。
    self:CancelPendingGrant("本控取消回调")
    self:CancelPendingFlashInput("本控取消回调")
    if self._pendingExecutionRun then self._pendingExecutionRun.grantCancelled = true end
    self._pendingExecutionRun = nil
    self._executionStart = nil
    for _, run in pairs(self._runs) do run.executionStart = nil end
    if self._singleDamage then self._singleDamage:Stop("本控取消回调，停止本次伤害批次") end
    self:StopFlashMotion("本控取消回调，停止本次临时追击")
    self:ReleaseFlashInvincibility("本控取消回调")
    self:RestoreInputRoute()
    Base.CancelControl(self)
end

function XBuffScript7100524:Terminate()
    self._terminated = true
    self:CancelPendingGrant("主词缀移除")
    self:CancelPendingFlashInput("主词缀移除")
    self._pendingExecutionRun = nil
    self:StopFlashMotion("主词缀移除，停止临时追击")
    if self._singleDamage then self._singleDamage:Terminate() end
    self:ReleaseFlashInvincibility("主词缀移除")
    self:RestoreInputRoute()
    self._proxy:RemoveBuff(self._uuid, INITIAL_STATE_MAGIC)
    self._proxy:RemoveBuff(self._uuid, CHAIN_STATE_MAGIC)
    for _, eventType in ipairs({ EWorldEvent.NpcCastActionBefore, EWorldEvent.NpcCastActionAfter, EWorldEvent.NpcExitAction,
        EWorldEvent.NpcDamage, EWorldEvent.NpcBrokenAfter, EWorldEvent.NpcDie,
        EWorldEvent.NpcRevive, EWorldEvent.NpcAddBuff, EXECUTE_SUCCESS_EVENT }) do
        self._proxy:UnregisterEvent(eventType)
    end
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
    self._runs, self._deathCandidates, self._confirmedDeaths = {}, {}, {}
    self._flashRequests, self._externalSuccesses, self._executedTargets = {}, {}, {}
    self._finishedSkills = {}
    self._currentRun, self._flashRun = nil, nil
    self._executionStart = nil
end

-- 【临时效果七：动作期间追击位移】本段已内嵌主词缀，不另部署模块。
-- 正式迁移：三个方法与快照移入指挥官专用 Skill；时间、动画与命中窗口移入专用 Action/帧事件。
-- 经真实 Level/GetActor 入口只覆盖本次动作的动画位移与旧停距；MoveNpc仍保留真实碰撞与地形。
local TempFlashMotion = {}
local TempMotionVector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3
local TempMotionFlags = CS.StatusSyncFight.ENpcFlag

-- 临时调试参数：发射前实时接近同一目标，真实命中或发射阶段开始时冻结后穿刺。
-- 正式版仍需要结合真实子弹碰撞验收；跟踪不是命中保证。
local TEMP_MOTION_SEARCH = SEARCH_DISTANCE
local TEMP_MOTION_BEHIND = 3
local TEMP_MOTION_APPROACH_TIME = 0.2
local TEMP_MOTION_NEAR_DISTANCE = 1
local TEMP_MOTION_PIERCE_TIME = 0.35
local TEMP_MOTION_MAX_TIME = 1.2
local TEMP_MOTION_STALL_TIME = 0.18
local TEMP_MOTION_MAX_FRAME_TIME = 0.05
local TEMP_MOTION_MAX_STEP = 0.25
local TEMP_MOTION_POSITION_EPSILON = 0.05
local TEMP_MOTION_SIDE_LIMIT = 0.15

local function tempMotionFinite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function tempMotionId(value)
    return tempMotionFinite(value) and value > 0 and value == math.floor(value)
end

local function tempMotionPosition(proxy, uuid)
    local position = proxy:GetNpcPosition(uuid)
    if not position or not tempMotionFinite(position.x) or not tempMotionFinite(position.y)
        or not tempMotionFinite(position.z) then
        error("引擎未返回有效位置，角色=" .. tostring(uuid))
    end
    -- 只保存标量，避免共享向量或实体死亡后的位置引用改变快照。
    return { x = position.x, y = position.y, z = position.z }
end

local function tempMotionLog(self, state, message)
    local prefix = "7100524临时一闪位移：角色=" .. tostring(self._uuid)
        .. "，目标=" .. tostring(state and state.targetUUID)
        .. "，技能=" .. tostring(state and state.skillId or 0)
        .. "，动作=" .. tostring(state and state.actionId)
        .. "，释放编号=" .. tostring(state and state.castId)
        .. "，主Buff=7100524，位移效果=0，"
    -- 调试输出异常不得改变动作流程；位移片段不施加或消费任何 Buff/Magic。
    pcall(function() XLog.Warning(prefix .. message) end)
end

local function tempMotionWait(self, state, reason)
    if state.waitReason ~= reason then
        state.waitReason = reason
        tempMotionLog(self, state, "等待原因变化=" .. reason)
    end
end

local function tempMotionMeasure(state, position)
    local dx, dz = position.x - state.start.x, position.z - state.start.z
    local progress = dx * state.dirX + dz * state.dirZ
    local side = math.abs(dx * state.dirZ - dz * state.dirX)
    local endX, endZ = state.finish.x - position.x, state.finish.z - position.z
    return progress, side, math.sqrt(endX * endX + endZ * endZ)
end

local function tempMotionHolderReason(self)
    local proxy = self._proxy
    if self._terminated then return "主脚本已终止" end
    if not proxy:CheckNpc(self._uuid) then return "持有角色已销毁" end
    if proxy:IsNpcDead(self._uuid) then return "持有角色已死亡" end
    if proxy:GetLocalPlayerNpcId() ~= self._uuid then return "手操角色或控制权已变化" end
    if proxy:CheckNpcFlag(self._uuid, TempMotionFlags.ForbidMove) then return "引擎禁止角色移动" end
    if proxy:CheckNpcFlag(self._uuid, TempMotionFlags.Throw) then return "投技正在接管角色" end
end

local function tempMotionStop(self, reason)
    TempFlashMotion.StopFlashMotion(self, reason)
    return false, reason
end

local function tempMotionReleaseAction(self, state)
    local action = state.action
    -- 动作对象可被同号下一次释放复用；旧释放不得恢复新Cast的参数。
    if not action or action.Id ~= state.actionId or action.CastId ~= state.castId then return end
    if state.ownsStopType and action.SkillXZStopType == 0 then
        action:SetSkillXZStopType(state.savedStopType)
    end
    if state.ownsAnimationMove and action.UseAnimationMove == false then
        action.UseAnimationMove = state.savedAnimationMove
    end
    state.ownsStopType, state.ownsAnimationMove = false, false
    tempMotionLog(self, state, "归还本次动作移动参数，旧水平停距类型=" .. tostring(state.savedStopType)
        .. "，旧动画位移=" .. tostring(state.savedAnimationMove))
end

local function tempMotionArrive(self, state, hasAction)
    state.arrived = true
    if not state.loggedArrival then
        state.loggedArrival = true
        tempMotionLog(self, state, "已实测到达快照目标后方3米，结束平移；原动作仍在播放时保留动画位移占用")
    end
    if hasAction and not state.run.exited then
        -- 原动作尚未结束，提前恢复动画位移会让后半段Root Motion再次把角色推离终点。
        -- 仅等待原动作自然退出，不延长动作，不继续MoveNpc；父外部Stop仍可立即释放。
        return true, "已到达，等待原动作退出归还移动参数"
    end
    return tempMotionStop(self, "已实测到达快照目标后方3米")
end

local function tempMotionFace(self, state, position, dirX, dirZ)
    self._proxy:SetNpcFaceToPosition(self._uuid,
        TempMotionVector3(position.x + dirX, position.y, position.z + dirZ))
    state.dirX, state.dirZ = dirX, dirZ
end

local function tempMotionTrackTarget(self, state)
    if self._proxy:CheckNpc(state.targetUUID) and not self._proxy:IsNpcDead(state.targetUUID) then
        local target = tempMotionPosition(self._proxy, state.targetUUID)
        local dx, dz = target.x - state.origin.x, target.z - state.origin.z
        local distance = math.sqrt(dx * dx + dz * dz)
        -- 起始搜索与实时追击共用一个距离来源；容差沿用位置精度，不增加第二份半径。
        if distance > TEMP_MOTION_SEARCH + TEMP_MOTION_POSITION_EPSILON then
            return "选定目标超出本次追击范围，触发点水平距离=" .. tostring(distance)
                .. "米，允许距离=" .. tostring(TEMP_MOTION_SEARCH)
                .. "米，位置容差=" .. tostring(TEMP_MOTION_POSITION_EPSILON) .. "米；停止追击，不换目标"
        end
        state.target = target
    elseif not state.loggedTargetMissing then
        state.loggedTargetMissing = true
        tempMotionLog(self, state, "目标死亡或销毁，保留最后实际观测位置，不重新索敌")
    end
end

local function tempMotionHitConfirmed(state)
    return state.run.hitTargets ~= nil and state.run.hitTargets[state.targetUUID] == true
end

local function tempMotionFreeze(self, state, position, startedAt, reason)
    if state.pierceFrozen then return end
    -- 命中回调可能在MoveNpc内同步触发；目标仍存活时最后读取一次真实位置。
    local trackReason = tempMotionTrackTarget(self, state)
    if trackReason then return trackReason end
    local dx, dz = state.target.x - position.x, state.target.z - position.z
    local distance = math.sqrt(dx * dx + dz * dz)
    local dirX, dirZ = state.dirX, state.dirZ
    if distance > 0.0001 then dirX, dirZ = dx / distance, dz / distance end
    -- 前进方向取冻结时释放者看向目标的方向；重合时沿用最后有效方向，不取敌人朝向。
    state.start = position
    state.targetDistance, state.totalDistance = distance, distance + TEMP_MOTION_BEHIND
    state.finish = { x = state.target.x + dirX * TEMP_MOTION_BEHIND, y = position.y,
        z = state.target.z + dirZ * TEMP_MOTION_BEHIND }
    state.pierceStartedAt, state.pierceFrozen = startedAt, true
    tempMotionFace(self, state, position, dirX, dirZ)
    tempMotionLog(self, state, "进入固定穿刺阶段，冻结原因=" .. reason
        .. "，目标最新位置XZ=(" .. state.target.x .. "," .. state.target.z .. ")"
        .. "，前进方向XZ=(" .. dirX .. "," .. dirZ .. ")，终点XZ=("
        .. state.finish.x .. "," .. state.finish.z .. ")；位置通过不代表真实命中")
end

local function tempMotionMoveSegment(self, state, before, dirX, dirZ, budget, desired, isPierce)
    local origin, moved, progress = before, 0, 0
    if isPierce then progress = tempMotionMeasure(state, before) end
    -- 接近段每次更新允许重新转向；只检查本次申请直线的碰撞侧滑。
    -- 穿刺段则检查冻结后整条直线，不使用最初T0直线误判正常追踪。
    while budget > 0.00001 do
        local step = math.min(budget, TEMP_MOTION_MAX_STEP)
        local noCollision = self._proxy:MoveNpc(self._uuid,
            TempMotionVector3(dirX * step, 0, dirZ * step))
        if self._flashMotion ~= state then return moved, before, "移动调用期间已被父流程停止" end
        local after = tempMotionPosition(self._proxy, self._uuid)
        local actual = (after.x - before.x) * dirX + (after.z - before.z) * dirZ
        local side = math.abs((after.x - origin.x) * dirZ - (after.z - origin.z) * dirX)
        local nextProgress, remaining = progress + actual, nil
        if isPierce then nextProgress, side, remaining = tempMotionMeasure(state, after) end
        if state.noCollision ~= noCollision then
            state.noCollision = noCollision
            tempMotionLog(self, state, "控制器无碰撞标记=" .. tostring(noCollision)
                .. "，本子步申请=" .. tostring(step) .. "，实测前进=" .. tostring(actual))
        end
        if side > TEMP_MOTION_SIDE_LIMIT then
            return moved, after, "真实碰撞滑移超出本段移动直线容差"
        end
        if actual > step + TEMP_MOTION_POSITION_EPSILON then
            return moved, after, "控制器去穿透或其他位移超过申请量，终点无法几何保证"
        end
        if isPierce then
            if not state.loggedCrossing and nextProgress >= state.targetDistance then
                state.loggedCrossing = true
                tempMotionLog(self, state, "实测通过冻结目标所在横截面，经过时刻="
                    .. tostring(state.elapsed) .. "，只记录位移；不发伤害、斩杀或成功事件")
            end
            if remaining <= TEMP_MOTION_POSITION_EPSILON then
                return moved, after, "已实测到达快照目标后方3米"
            end
            if nextProgress > state.totalDistance + TEMP_MOTION_POSITION_EPSILON then
                return moved, after, "实测位置越过终点，未伪造到达"
            end
        end
        moved = moved + math.max(0, actual)
        progress, before = nextProgress, after
        budget = math.min(budget - step, math.max(0, desired - progress))
        if not isPierce and tempMotionHitConfirmed(state) then break end
        -- true也可能被失效控制器裁成零，必须按实际位置判断。
        if actual < math.min(step * 0.1, 0.001) then break end
    end
    return moved, before
end

local function tempMotionAdvance(self, dt, state)
    local holderReason = tempMotionHolderReason(self)
    if holderReason then return tempMotionStop(self, holderReason) end
    if not tempMotionFinite(dt) or dt < 0 then return tempMotionStop(self, "更新时间参数无效") end

    local proxy, run = self._proxy, state.run
    if state.npc.ThrowComponent and state.npc.ThrowComponent.ControlsPosition then
        return tempMotionStop(self, "真实投技关系正在接管释放者位置")
    end
    -- 父负责确认合法斩杀退出；目标死亡本身不能作为免除外部打断的依据。
    if run.exited and not run.ownExecutionExit then
        return tempMotionStop(self, "动作外部退出或普通结束")
    end
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        if actionId ~= state.actionId
            or proxy:GetNpcSkillActionCastId(self._uuid, actionId) ~= state.castId then
            return tempMotionStop(self, "其他动作或新一闪批次接管")
        end
    elseif not (run.exited and run.ownExecutionExit) then
        return tempMotionStop(self, "原动作已丢失且未确认合法斩杀退出")
    end
    if run.exited and run.ownExecutionExit and not state.loggedExecutionExit then
        state.loggedExecutionExit = true
        tempMotionLog(self, state, "合法斩杀导致动作退出，继续位置快照；不延长旧动作或伪造命中")
    end
    if state.arrived then return tempMotionArrive(self, state, hasAction) end

    local now = proxy:GetNpcTime(self._uuid)
    if not tempMotionFinite(now) or now < state.lastTime then
        return tempMotionStop(self, "角色时钟无效或回退")
    end
    local delta = now - state.lastTime
    state.lastTime = now
    state.elapsed = now - state.startedAt
    -- 位移读取角色缩放时钟；冻结时不使用外部 dt 偷跑，也不累计阻挡超时。
    if delta <= 0 then
        tempMotionWait(self, state, "角色时钟暂停")
        return true, "等待角色时钟"
    end

    if state.elapsed >= TEMP_MOTION_MAX_TIME then
        return tempMotionStop(self, "移动超时，真实终点尚未到达")
    end
    local previousElapsed = state.elapsed - delta
    local frameTime = math.min(delta, TEMP_MOTION_MAX_FRAME_TIME)
    if delta > TEMP_MOTION_MAX_FRAME_TIME then
        if not state.loggedHitch then
            state.loggedHitch = true
            tempMotionLog(self, state, "更新间隔过大，限制本次位移；无法补造错过的0.2秒命中窗口")
        end
    end

    local before, moved, attempted = tempMotionPosition(proxy, self._uuid), 0, false
    if not state.pierceFrozen then
        local trackReason = tempMotionTrackTarget(self, state)
        if trackReason then return tempMotionStop(self, trackReason) end
        if tempMotionHitConfirmed(state) or (run.exited and run.ownExecutionExit) then
            local freezeReason = tempMotionFreeze(self, state, before, state.elapsed, "选定目标真实命中或合法斩杀已确认")
            if freezeReason then return tempMotionStop(self, freezeReason) end
        else
            local dx, dz = state.target.x - before.x, state.target.z - before.z
            local distance = math.sqrt(dx * dx + dz * dz)
            if distance > 0.0001 then tempMotionFace(self, state, before, dx / distance, dz / distance) end
            local approachTime = math.min(frameTime, math.max(0,
                math.min(state.elapsed, TEMP_MOTION_APPROACH_TIME) - previousElapsed))
            local remainingTime = TEMP_MOTION_APPROACH_TIME - previousElapsed
            local remainingDistance = math.max(0, distance - TEMP_MOTION_NEAR_DISTANCE)
            local budget = remainingTime > 0 and remainingDistance * approachTime / remainingTime or 0
            -- 目标在半径内骤变也不能临近发射帧爆发补齐距离；每帧上限仍由同一搜索距离推导。
            budget = math.min(budget, (TEMP_MOTION_SEARCH + TEMP_MOTION_POSITION_EPSILON)
                / TEMP_MOTION_APPROACH_TIME * approachTime)
            frameTime = frameTime - approachTime
            if budget > 0.00001 then
                -- 从本次实测位置向实时接近点插值；不追旧T0直线，也不补设绝对坐标。
                local reason
                attempted = true
                moved, before, reason = tempMotionMoveSegment(self, state, before,
                    state.dirX, state.dirZ, budget, remainingDistance, false)
                if self._flashMotion ~= state then return false, reason end
                if reason then return tempMotionStop(self, reason) end
            end
            if tempMotionHitConfirmed(state) then
                local freezeReason = tempMotionFreeze(self, state, before, state.elapsed, "接近移动期间真实命中选定目标")
                if freezeReason then return tempMotionStop(self, freezeReason) end
            elseif state.elapsed >= TEMP_MOTION_APPROACH_TIME then
                local freezeReason = tempMotionFreeze(self, state, before, TEMP_MOTION_APPROACH_TIME, "进入0.2秒发射后穿刺阶段")
                if freezeReason then return tempMotionStop(self, freezeReason) end
            end
        end
    end
    if state.pierceFrozen then
        local progress, side, remaining = tempMotionMeasure(state, before)
        if side > TEMP_MOTION_SIDE_LIMIT then
            return tempMotionStop(self, "碰撞滑移或其他位移使角色偏离冻结穿刺直线")
        end
        if remaining <= TEMP_MOTION_POSITION_EPSILON then return tempMotionArrive(self, state, hasAction) end
        if progress > state.totalDistance + TEMP_MOTION_POSITION_EPSILON then
            return tempMotionStop(self, "原动画或其他位移越过终点，未伪造到达或回拉")
        end
        local pierceElapsed = math.max(0, state.elapsed - state.pierceStartedAt)
        local desired = state.totalDistance * math.min(1, pierceElapsed / TEMP_MOTION_PIERCE_TIME)
        local pierceDelta = math.min(frameTime,
            math.max(0, state.elapsed - math.max(previousElapsed, state.pierceStartedAt)))
        local budget = math.max(0, math.min(desired - progress,
            state.totalDistance / TEMP_MOTION_PIERCE_TIME * pierceDelta))
        if budget > 0.00001 then
            local amount, after, reason = tempMotionMoveSegment(self, state, before,
                state.dirX, state.dirZ, budget, desired, true)
            if self._flashMotion ~= state then return false, reason end
            attempted, moved, before = true, moved + amount, after
            if reason == "已实测到达快照目标后方3米" then return tempMotionArrive(self, state, hasAction) end
            if reason then return tempMotionStop(self, reason) end
        end
    end
    if not attempted then
        tempMotionWait(self, state, "等待计划位置或0.2秒发射帧")
        return true, "等待计划位置"
    end
    if moved <= 0.001 then
        state.stalledFor = state.stalledFor + delta
        tempMotionWait(self, state, "实际前进不足：停距、碰撞、地形或控制器接管")
        if state.stalledFor >= TEMP_MOTION_STALL_TIME then
            return tempMotionStop(self, "真实移动持续受阻，未到达目标后方；检查旧动作停距2米和碰撞")
        end
    else
        state.stalledFor = 0
        state.waitReason = nil
    end
    return true, "移动中"
end

function TempFlashMotion:StartFlashMotion(run, targetUUID)
    local valid = type(run) == "table" and (run.actionId == 7000088 or run.actionId == 7000089)
        and tempMotionId(run.castId) and tempMotionId(targetUUID) and run.targetUUID == targetUUID
    if not valid then
        tempMotionLog(self, type(run) == "table" and run or nil, "启动失败：释放合同无效")
        return false, "释放合同无效"
    end
    local old = self._flashMotion
    if old then
        if old.run == run and old.actionId == run.actionId and old.castId == run.castId
            and old.targetUUID == targetUUID then
            return true, "同一释放已启动，保留原快照"
        end
        TempFlashMotion.StopFlashMotion(self, "新一闪启动，完整释放旧位移快照")
    end
    local ok, state, reason = pcall(function()
        local holderReason = tempMotionHolderReason(self)
        if holderReason then return nil, holderReason end
        local proxy = self._proxy
        if targetUUID == self._uuid or not proxy:CheckNpc(targetUUID) then
            return nil, "目标不存在或目标为自己，无法取得启动快照"
        end
        if run.exited or not proxy:CheckNpcCurrentAction(self._uuid, run.actionId)
            or proxy:GetNpcSkillActionCastId(self._uuid, run.actionId) ~= run.castId then
            return nil, "动作未成功开始或释放编号已变化"
        end
        local start, target = tempMotionPosition(proxy, self._uuid), tempMotionPosition(proxy, targetUUID)
        local dx, dz = target.x - start.x, target.z - start.z
        local distance = math.sqrt(dx * dx + dz * dz)
        if distance > TEMP_MOTION_SEARCH then
            return nil, "触发点水平距离超过" .. tostring(TEMP_MOTION_SEARCH) .. "米"
        end
        if distance <= 0.0001 then return nil, "起点与目标水平重合，初始穿刺方向无定义" end
        local now = proxy:GetNpcTime(self._uuid)
        if not tempMotionFinite(now) then return nil, "角色时钟无效" end
        -- 真实入口：XFightScriptProxy.Level -> XLevel.GetActor(int) -> XNpc.SkillActionComponent。
        -- 项目Char_1057.lua已有相同实例读取方式；不反射私有成员、不修改共享Template。
        local npc = proxy.Level:GetActor(self._uuid)
        local action = npc and npc.SkillActionComponent and npc.SkillActionComponent.CurrentSkillAction
        if not npc or not npc.IsLocalControl or not action or action.Id ~= run.actionId
            or action.CastId ~= run.castId then
            return nil, "无法取得本端本次动作实例，临时移动覆盖未获得"
        end
        if npc.ThrowComponent and npc.ThrowComponent.ControlsPosition then
            return nil, "真实投技关系正在接管释放者位置"
        end
        local dirX, dirZ = dx / distance, dz / distance
        return {
            run = run, actionId = run.actionId, castId = run.castId, targetUUID = targetUUID,
            skillId = run.skillId or 0, origin = start, start = start, target = target, dirX = dirX, dirZ = dirZ,
            finish = { x = target.x + dirX * TEMP_MOTION_BEHIND, y = start.y,
                z = target.z + dirZ * TEMP_MOTION_BEHIND },
            targetDistance = distance, totalDistance = distance + TEMP_MOTION_BEHIND,
            startedAt = now, lastTime = now, elapsed = 0, stalledFor = 0,
            npc = npc, action = action, savedStopType = action.SkillXZStopType,
            savedAnimationMove = action.UseAnimationMove,
        }
    end)
    if not ok or not state then
        reason = ok and reason or ("真实接口异常：" .. tostring(state))
        tempMotionLog(self, run, "启动失败：" .. tostring(reason))
        return false, reason
    end
    self._flashMotion = state
    local acquired, acquireError = pcall(function()
        -- XSkillAction真实公开字段/方法：只解除旧技能保持距离，不解除物理控制器碰撞。
        state.ownsAnimationMove = true
        state.action.UseAnimationMove = false
        state.ownsStopType = true
        state.action:SetSkillXZStopType(0)
        if state.action.UseAnimationMove ~= false or state.action.SkillXZStopType ~= 0 then
            error("动作实例移动覆盖未生效")
        end
    end)
    if not acquired then
        TempFlashMotion.StopFlashMotion(self, "本次动作移动覆盖失败：" .. tostring(acquireError))
        return false, "本次动作移动覆盖失败：" .. tostring(acquireError)
    end
    tempMotionLog(self, state, "获得本次动作移动覆盖：动画位移暂停，旧水平停距类型="
        .. tostring(state.savedStopType) .. "改为0；控制器碰撞、地形和目标实体碰撞规则保留")
    tempMotionLog(self, state, "获得临时移动状态，开始跟踪同一目标；触发起点=(" .. state.start.x .. ","
        .. state.start.y .. "," .. state.start.z .. ")，目标快照=(" .. state.target.x .. ","
        .. state.target.y .. "," .. state.target.z .. ")，搜索=" .. tostring(TEMP_MOTION_SEARCH) .. "米，接近=0.2秒"
        .. "，真实命中或进入穿刺时冻结最新位置和前进方向，冻结目标后方=3米，穿刺=0.35秒")
    return true, "已启动"
end

function TempFlashMotion:UpdateFlashMotion(dt)
    local state = self._flashMotion
    if not state then return false, "无持有移动状态" end
    local ok, active, reason = pcall(tempMotionAdvance, self, dt, state)
    if not ok then
        return tempMotionStop(self, "真实移动接口异常：" .. tostring(active))
    end
    return active, reason
end

function TempFlashMotion:StopFlashMotion(reason)
    local state = self._flashMotion
    if not state then return false, "无持有移动状态" end
    -- 先释放唯一状态，保证重复停止及移动调用内的同步退出安全。
    -- MoveNpc是一次性位移请求；另外归还本次动作的两个移动参数占用。
    -- 不调用全局NpcStopMove/AbortAction，不清理父持有的资格、伤害或斩杀记录。
    self._flashMotion = nil
    local stopReason = tostring(reason or "父流程要求停止")
    local released, releaseError = pcall(tempMotionReleaseAction, self, state)
    if not released then
        tempMotionLog(self, state, "归还动作参数失败，需核对Lua绑定：" .. tostring(releaseError))
    end
    tempMotionLog(self, state, "位移结束，释放临时移动快照，原因=" .. stopReason
        .. "，实测到达=" .. tostring(state.arrived == true) .. "，运动用时=" .. tostring(state.elapsed))
    return true, stopReason
end

XBuffScript7100524.StartFlashMotion = TempFlashMotion.StartFlashMotion
XBuffScript7100524.UpdateFlashMotion = TempFlashMotion.UpdateFlashMotion
XBuffScript7100524.StopFlashMotion = TempFlashMotion.StopFlashMotion

-- 【临时效果九：指定目标真实伤害】内嵌独立验证的片段，不另部署模块。
-- 后续移入正式单体子弹与技能伤害来源；此处保留碰撞、阶段及释放批次的严格归因。
-- 本地独立片段：父手动接入，不注册主词缀，不修改公共效果或动作模板。
-- 真实碰撞来自旧子弹的计算回调；替代效果在下一次更新同步施加，不能从位移伪造命中。
-- 【待正式化：伤害替代段整体迁移】此段是临时代理，不是正式子弹伤害的第二次结算入口。
-- 配置侧先把两套一闪子弹改为正常伤害并限制单目标、重复命中；原7100114巨大伤害不能同时保留。
-- 代码侧同时撤掉OnBeforeCalc/OnAfterCalc的旧效果归零，以及ProcessPendingDamage中的手动补伤。
-- 将HandleDamage、OnNpcBrokenAfter、CanProcessFlashExecution和WithFlashExecution改接正式事件证据与同一次释放批次。
-- 当前替代效果来自直接ApplyMagic，动作来源为0/-1；正式子弹携带真实动作及释放编号，不能沿用旧同步快照约束。
-- 必须先补齐正式命中归因、斩杀门禁和生命周期清理，再停用本段；只改伤害编号会认不到命中，只恢复旧伤害会重复或误杀。
SingleTargetDamage = {}
SingleTargetDamage.__index = SingleTargetDamage

local OLD_MAGIC = 7100114
local TARGET_MAGIC = 7100113
local STAGES = {
    initial = { actionId = 7000088, qualificationMagic = 7100527, missileId = 700008801 },
    chain = { actionId = 7000089, qualificationMagic = 7100528, missileId = 700008901 },
}

local function positiveId(value)
    return type(value) == "number" and value > 0 and value % 1 == 0
end

local function runKey(actionId, castId)
    return tostring(actionId) .. ":" .. tostring(castId)
end

function SingleTargetDamage.New(owner, oldMagicId, targetMagicId)
    assert(owner and owner._proxy and positiveId(owner._uuid), "单目标伤害缺少词缀持有者")
    assert(type(owner.IsWordFlashRun) == "function", "单目标伤害必须接入IsWordFlashRun")
    assert(type(owner.Debug) == "function" and type(owner.IsLiveEnemy) == "function",
        "单目标伤害缺少中文诊断或敌人校验接口")
    assert(type(owner.QueueFlashExecution) == "function", "单目标伤害缺少父斩杀队列接口")
    oldMagicId, targetMagicId = oldMagicId or OLD_MAGIC, targetMagicId or TARGET_MAGIC
    assert(positiveId(oldMagicId) and positiveId(targetMagicId) and oldMagicId ~= targetMagicId,
        "旧效果与替代效果编号必须有效且不同")
    local self = setmetatable({ owner = owner, records = {}, targets = {}, pending = {},
        oldMagicId = oldMagicId, targetMagicId = targetMagicId, destroyRequested = {},
        level = owner._proxy.Level, proxyHandle = owner._proxy.Handle, proxyId = owner._proxy.Id }, SingleTargetDamage)
    self:_trackAfter(owner._uuid)
    return self
end

function SingleTargetDamage:_log(record, reason, targetUUID, magicId)
    local message = "单目标伤害：" .. reason .. "，角色=" .. tostring(self.owner._uuid)
        .. "，指定目标=" .. tostring(record and record.targetUUID)
        .. "，实际目标=" .. tostring(targetUUID)
        .. "，阶段=" .. tostring(record and record.originStage)
        .. "，资格效果=" .. tostring(record and record.qualificationMagic)
        .. "，技能=" .. tostring(record and record.skillId or "父未提供技能编号")
        .. "，技能释放编号=" .. tostring(record and record.skillCastId)
        .. "，动作=" .. tostring(record and record.actionId)
        .. "，释放编号=" .. tostring(record and record.castId)
        .. "，伤害效果=" .. tostring(magicId)
    -- 日志异常不能改变动作流程或伤害结算。
    pcall(self.owner.Debug, self.owner, message)
end

function SingleTargetDamage:_once(record, key, reason, targetUUID, magicId)
    record.logged = record.logged or {}
    if record.logged[key] then return end
    record.logged[key] = true
    self:_log(record, reason, targetUUID, magicId)
end

function SingleTargetDamage:_trackAfter(targetUUID)
    if positiveId(targetUUID) and not self.targets[targetUUID] then
        -- After只有实体频道，旁目标也必须监听其后置计算，覆盖目标方再次写入的伤害和削韧。
        self.owner._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, targetUUID)
        self.targets[targetUUID] = true
    end
end

function SingleTargetDamage:ValidateTargetAuthority(targetUUID)
    local level = self.owner._proxy.Level
    local launcher = level and level:GetActor(self.owner._uuid)
    local target = level and level:GetActor(targetUUID)
    if not launcher or not target or not launcher.IsLocalControl or not target.IsLocalControl then
        return false, "施加者或目标非本控，无法保证同步施加及后置归零"
    end
    return true
end

function SingleTargetDamage:RegisterRun(run)
    if self.stopped or self.terminateRequested or self.terminated then return false, "伤害片段已停止" end
    if not self.owner:IsWordFlashRun(run) then return false, "不是明确词缀一闪批次" end
    local stage = STAGES[run.originStage]
    if not stage or run.actionId ~= stage.actionId or run.qualificationMagic ~= stage.qualificationMagic
        or not positiveId(run.castId) or not positiveId(run.targetUUID) then
        return false, "固定阶段、资格、动作、释放编号或目标不匹配"
    end
    local key = runKey(run.actionId, run.castId)
    local previous = self.records[key]
    if previous then
        if previous.cancelled then return false, "旧释放批次已取消，恢复只允许新批次" end
        if previous.run ~= run or previous.targetUUID ~= run.targetUUID
            or previous.originStage ~= run.originStage then
            self:_log(previous, "拒绝复用已有释放批次或改变目标", run.targetUUID, self.oldMagicId)
            return false, "已有释放批次不能重新归属"
        end
        return true
    end
    local record = {
        run = run, actionId = run.actionId, castId = run.castId, targetUUID = run.targetUUID,
        originStage = run.originStage, qualificationMagic = run.qualificationMagic,
        skillId = run.skillId, skillCastId = run.skillCastId,
        missileId = stage.missileId,
        oldBefore = {},
    }
    self.records[key] = record
    self:_trackAfter(record.targetUUID)
    self:_log(record, "动作开始并冻结伤害批次", record.targetUUID, self.oldMagicId)
    return true
end

function SingleTargetDamage:_record(run)
    local record = run and self.records[runKey(run.actionId, run.castId)]
    return record and record.run == run and record or nil
end

function SingleTargetDamage:_old(args, launcherField, magicField)
    if not args or args[launcherField] ~= self.owner._uuid or args[magicField] ~= self.oldMagicId then return end
    -- 只查已有固定批次，绝不调用GetRun收编原生动作，且不依赖父当前动作。
    return self.records[runKey(args.SkillActionId, args.SkillActionCastId)]
end

function SingleTargetDamage:_eligible(record)
    local run = record.run
    return not self.stopped and not record.cancelled and self.owner:IsWordFlashRun(run)
        and run.actionId == record.actionId and run.castId == record.castId
        and run.originStage == record.originStage and run.qualificationMagic == record.qualificationMagic
        and run.targetUUID == record.targetUUID and run.consumed == true and not run.succeeded
        and not (run.aborted and not run.ownExecutionExit)
end

function SingleTargetDamage:_matches(args, launcherField, targetField, magicField)
    local snapshot = self.active
    return snapshot and args and args[launcherField] == self.owner._uuid
        and args[targetField] == snapshot.record.targetUUID and args[magicField] == self.targetMagicId
        and snapshot or nil
end

function SingleTargetDamage:OnBeforeCalc(args)
    if self.terminated then return false end
    local record = self:_old(args, "Launcher", "Id")
    if record then
        self:_trackAfter(args.Target)
        self.owner._proxy:SetBeforeDamageMagicContext(args.ContextId, 0, 0, 0, 0, args.IsCrit)
        self.owner._proxy:SetBeforeDamageMagicContextBreak(args.ContextId, 0)
        record.oldBefore[args.ContextId] = args.Target
        self:_once(record, "屏蔽:" .. tostring(args.Target), "旧范围效果前置归零", args.Target, self.oldMagicId)
        return true
    end
    local snapshot = self:_matches(args, "Launcher", "Target", "Id")
    if not snapshot or snapshot.kind ~= "damage" then return false end
    -- 直接ApplyMagic原始来源固定为0/-1；只允许第一个同步上下文，后续同效果嵌套视为歧义。
    if args.SkillActionId ~= 0 or args.SkillActionCastId ~= -1 or not positiveId(args.ContextId) then
        snapshot.ambiguous = true
    elseif not snapshot.contextId then
        snapshot.contextId = args.ContextId
        snapshot.sourceActionId, snapshot.sourceCastId = args.SkillActionId, args.SkillActionCastId
        snapshot.hit.sourceActionId, snapshot.hit.sourceCastId = args.SkillActionId, args.SkillActionCastId
        snapshot.hit.sourceContextId = args.ContextId
        snapshot.hit.brokenBefore = self.owner:IsLiveEnemy(args.Target)
            and self.owner._proxy:GetNpcInBrokenState(args.Target) == true
        snapshot.record.run.hits = snapshot.record.run.hits or {}
        snapshot.record.run.hits[args.Target] = snapshot.hit
        self:_log(snapshot.record, "替代效果Before绑定同步施加快照", args.Target, self.targetMagicId)
    elseif snapshot.contextId ~= args.ContextId then
        snapshot.ambiguous = true
    end
    if snapshot.ambiguous then
        self:_once(snapshot.record, "施加歧义", "同效果嵌套或来源异常，禁止归因和斩杀", args.Target, self.targetMagicId)
    end
    return true
end

-- 【待正式化：撤掉前后归零】正式伤害生效时，须与OnBeforeCalc一并停用旧7100114屏蔽；不得对正式数值伤害继续归零。
-- 真实碰撞证据改从正式命中批次获取，不再用旧巨大伤害的归零回调排入手动补伤队列。
function SingleTargetDamage:OnAfterCalc(args)
    if self.terminated then return false end
    local record = self:_old(args, "Launcher", "Id")
    if record then
        -- DamageV3在双方After返回后读取这两个最终值，单改Before倍率不能保证归零。
        self.owner._proxy:SetAfterDamageMagicContext(args.ContextId, 0, 0, 0)
        self.owner._proxy:SetAfterDamageMagicContextBreak(args.ContextId, 0)
        local observed = record.oldBefore[args.ContextId] == args.Target
        record.oldBefore[args.ContextId] = nil
        if observed and args.Target == record.targetUUID and not record.arrived then
            record.arrived = true
            if self:_eligible(record) then
                record.pending = true
                self.pending[#self.pending + 1] = record
                self:_log(record, "指定目标真实碰撞到达，排入一次替代结算", args.Target, self.oldMagicId)
            else
                self:_log(record, "真实碰撞到达但批次无效或资格未消费，停止替代结算", args.Target, self.oldMagicId)
            end
        elseif not observed then
            self:_once(record, "无前置", "后置归零但缺少同上下文前置证据，不伪造命中", args.Target, self.oldMagicId)
        end
        return true
    end
    local snapshot = self:_matches(args, "Launcher", "Target", "Id")
    if not snapshot or snapshot.kind ~= "damage" then return false end
    if snapshot.contextId == args.ContextId and args.SkillActionId == snapshot.sourceActionId
        and args.SkillActionCastId == snapshot.sourceCastId then
        snapshot.afterSeen = true
    else
        snapshot.ambiguous = true
    end
    return true
end

function SingleTargetDamage:HandleDamage(args)
    if self.terminated then return false end
    local old = self:_old(args, "LauncherId", "MagicId")
    if old then
        self:_once(old, "旧伤害漏出", "旧效果出现正伤害事件，后置覆盖或控制权不满足保证，禁止奖励", args.TargetId, self.oldMagicId)
        old.invalid = true
        return true
    end
    local snapshot = self:_matches(args, "LauncherId", "TargetId", "MagicId")
    if not snapshot or snapshot.kind ~= "damage" then return false end
    if snapshot.ambiguous or not snapshot.contextId or not snapshot.afterSeen
        or args.SkillActionId ~= snapshot.sourceActionId or args.SkillActionCastId ~= snapshot.sourceCastId then
        snapshot.ambiguous = true
        return true
    end
    local hit = snapshot.hit
    if not hit.damaged then
        hit.damaged = true
        self:_log(snapshot.record, "替代效果Damage确认一次真实结算", args.TargetId, self.targetMagicId)
    end
    return true
end

function SingleTargetDamage:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if self.terminated or launcherUUID ~= self.owner._uuid or magicId ~= self.targetMagicId then return false end
    local snapshot = self.active
    if not snapshot or snapshot.kind ~= "damage" or targetUUID ~= snapshot.record.targetUUID then
        -- 该事件不带上下文和动作编号；禁止回退到父_currentRun给替代效果猜归属。
        return true
    end
    if not snapshot.ambiguous and snapshot.contextId then
        snapshot.hit.brokenByThisHit = true
        self:_once(snapshot.record, "本次破韧", "替代效果BrokenAfter绑定原释放批次", targetUUID, self.targetMagicId)
    end
    return true
end

function SingleTargetDamage:OnNpcDieEvent(targetUUID, killerUUID, magicId)
    if self.terminated then return false end
    local snapshot = self.active
    if not snapshot or targetUUID ~= snapshot.record.targetUUID or killerUUID ~= self.owner._uuid
        or magicId ~= self.targetMagicId then return false end
    if snapshot.deathSeen then return true end
    snapshot.deathSeen = true
    local kind = snapshot.kind == "execution" and "一闪斩杀" or "普通伤害死亡"
    self:_log(snapshot.record, kind .. "绑定同步快照", targetUUID, self.targetMagicId)
    if snapshot.kind == "damage" and (not snapshot.contextId or not snapshot.afterSeen
        or not snapshot.hit.damaged) then
        snapshot.ambiguous = true
    end
    if snapshot.ambiguous then return true end
    -- 普通伤害致死只提供原run归因，父不得将其当作处决成功或授予下一次资格。
    return true, snapshot.record.run, kind, snapshot
end

-- 【待正式化：撤掉手动补伤】正式子弹已造成正常数值伤害时，本方法不能再施加7100113，否则同次命中会重复扣血和削韧。
-- 将本段的结算完成确认、伤害前破韧及本击破韧归因移到正式事件监听，保留单目标、防重复和只在真实命中后斩杀的规则。
function SingleTargetDamage:ProcessPendingDamage()
    if self.terminated or self.stopped or self.processing or self.active then return false end
    self.processing = true
    local queue = self.pending
    self.pending = {}
    local ok, errorMessage = xpcall(function()
        for _, record in ipairs(queue) do
            record.pending = nil
            if not record.applied and self:_eligible(record) and not record.invalid
                and self.owner:IsLiveEnemy(record.targetUUID)
                and self.owner._proxy:GetNpcAttribValue(record.targetUUID, ENpcAttrib.Life) > 0 then
                local controlled, reason = self:ValidateTargetAuthority(record.targetUUID)
                local level = self.owner:GetEffectLevel()
                if controlled and level then
                    -- 先置防重入，再进入实体施加；不传旧子弹上下文，也不冒充其来源动作。
                    record.applied = true
                    record.hit = { magicId = self.targetMagicId, damaged = false }
                    local snapshot = { kind = "damage", record = record, hit = record.hit }
                    self.active = snapshot
                    self:_log(record, "同步施加开始", record.targetUUID, self.targetMagicId)
                    self.owner._proxy:ApplyMagic(self.owner._uuid, record.targetUUID, self.targetMagicId,
                        level, 0, 1)
                    self.active = nil
                    record.settled = true
                    record.invalid = record.invalid or snapshot.ambiguous or not snapshot.contextId or not snapshot.afterSeen
                    if not record.invalid and record.hit.damaged then
                        local run = record.run
                        run.hitCount = (run.hitCount or 0) + 1
                        run.hitTargets = run.hitTargets or {}
                        run.hitTargets[record.targetUUID] = true
                    end
                    self:_log(record, "同步施加结束，伤害=" .. tostring(record.hit.damaged)
                        .. "，本次破韧=" .. tostring(record.hit.brokenByThisHit)
                        .. "，归因有效=" .. tostring(not record.invalid), record.targetUUID, self.targetMagicId)
                    if not record.invalid and not snapshot.deathSeen and self:_eligible(record)
                        and record.hit.damaged and (record.hit.brokenBefore or record.hit.brokenByThisHit) then
                        record.hit.executionQueued = true
                        self.owner:QueueFlashExecution(record.run, record.targetUUID, self.targetMagicId)
                    end
                else
                    record.invalid = true
                    self:_log(record, "替代结算失败：" .. reason, record.targetUUID, self.targetMagicId)
                end
            else
                self:_log(record, "替代结算取消：批次中断、已成功、旧效果漏出或目标死亡", record.targetUUID, self.targetMagicId)
            end
        end
    end, debug.traceback)
    local failed = self.active and self.active.record
    self.active, self.processing = nil, false
    if not ok then
        if failed then failed.invalid = true end
        -- 异常后的未执行记录不重试，避免实体施加部分成功后重复扣血。
        for _, record in ipairs(queue) do record.pending = nil; record.invalid = true end
        pcall(self.owner.Debug, self.owner,
            "单目标伤害：同步结算异常，已释放施加快照，禁止重试：" .. tostring(errorMessage))
    end
    if self.terminateRequested then self:TryFinishTerminate() end
    return ok, errorMessage
end

-- 【待正式化：替换证据而非删除门禁】arrived/applied/settled及同步快照来自临时补伤，正式伤害不应被要求再经过手动施加。
-- 改为同一正式命中已结算且确实符合破韧条件的证据；仍保留目标、来源阶段、释放批次、存活与锁血校验及一次斩杀限制。
function SingleTargetDamage:CanProcessFlashExecution(request, targetUUID)
    local record = request and self:_record(request.run)
    local hit = record and record.hit
    return not self.active and not self.processing and record ~= nil and not record.invalid
        and self:_eligible(record) and record.targetUUID == targetUUID and request.magicId == self.targetMagicId
        and record.arrived and record.applied and record.settled and hit and hit.damaged
        and hit.executionQueued and not hit.executionAttempted
        and record.run.hits and record.run.hits[targetUUID] == hit
        and (hit.brokenBefore or hit.brokenByThisHit)
        and self.owner:IsLiveEnemy(targetUUID) and self.owner._proxy:GetNpcInBrokenState(targetUUID)
        and self.owner._proxy:GetNpcAttribValue(targetUUID, ENpcAttrib.Life) > 0
        and not self.owner._proxy:CheckNpcFlag(targetUUID, ENpcFlag.LockLife)
        or false
end

function SingleTargetDamage:WithFlashExecution(request, targetUUID, operation)
    if not self:CanProcessFlashExecution(request, targetUUID) then return false, "斩杀请求不符合本批次真实命中" end
    local record = self:_record(request.run)
    record.hit.executionAttempted = true
    self.active = { kind = "execution", record = record, hit = record.hit }
    self:_log(record, "指定目标斩杀开始", targetUUID, self.targetMagicId)
    local ok, result = xpcall(operation, debug.traceback)
    self.active = nil
    self:_log(record, ok and "指定目标斩杀调用结束" or "指定目标斩杀异常，禁止重复请求", targetUUID, self.targetMagicId)
    if self.terminateRequested then self:TryFinishTerminate() end
    return ok, result
end

function SingleTargetDamage:OnActionEnd(run, interrupted, reason)
    local record = self:_record(run)
    if not record then return end
    self:_once(record, "动作结束", "动作结束：" .. tostring(reason), record.targetUUID, self.oldMagicId)
    if not run.ownExecutionExit and (interrupted or not run.succeeded) then self:CancelRun(run, reason) end
    -- 合法斩杀自身退出不取消批次；新一闪可显式CancelRun清其残弹，不修改父已确认资格。
end

function SingleTargetDamage:CancelRun(run, reason)
    local record = self:_record(run)
    if not record then return false, "未登记词缀批次" end
    record.cancelled = true
    record.pending = nil
    self:_once(record, "中断", "伤害批次中断：" .. tostring(reason), record.targetUUID, self.oldMagicId)
    -- 屏蔽记录一直保留，父清理_runs或下一次同号动作开始也不能放过旧范围子弹。
    return self:_destroyOwnedMissiles(reason, record)
end

function SingleTargetDamage:Stop(reason)
    self.stopped = true
    self.pending = {}
    for _, record in pairs(self.records) do
        record.cancelled, record.pending = true, nil
        self:_once(record, "中断", "伤害批次中断：" .. tostring(reason), record.targetUUID, self.oldMagicId)
    end
    -- 停止和取消可在回调中调用；正在占用的子弹允许引擎延迟销毁，期间继续归零。
    return self:_destroyOwnedMissiles(reason)
end

function SingleTargetDamage:Resume()
    if self.terminated or self.terminateRequested then return false, "终止请求不能恢复" end
    if not self:_proxyAvailable() then return false, "脚本代理已回收或复用，不能恢复旧伤害片段" end
    self.stopped = false
    -- CancelControl会在Lua回调后撤全部频道；代理注册本身幂等，恢复时重新建立已知实体After监听。
    for targetUUID in pairs(self.targets) do
        self.owner._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, targetUUID)
    end
    -- cancelled标记、到达防重入及旧释放屏蔽记录全部保留，重新登记旧run仍会被拒绝。
    pcall(self.owner.Debug, self.owner, "单目标伤害：持有者恢复，只接受新的明确词缀释放批次，角色=" .. tostring(self.owner._uuid))
    return true
end

function SingleTargetDamage:_proxyAvailable()
    local proxy = self.owner._proxy
    return proxy and proxy.Level ~= nil and proxy.Level == self.level
        and proxy.Handle == self.proxyHandle and proxy.Id == self.proxyId
end

function SingleTargetDamage:_ownedMissile(actor, onlyRecord)
    if not actor or actor.ActorType ~= CS.StatusSyncFight.EActorType.Missile
        or not actor.Launcher or actor.Launcher.UUID ~= self.owner._uuid or not actor.Template then return end
    local record = self.records[runKey(actor.SkillActionId, actor.SkillActionCastId)]
    if record and (not onlyRecord or record == onlyRecord) and actor.Template.Id == record.missileId then
        return record
    end
end

function SingleTargetDamage:_destroyOwnedMissiles(reason, onlyRecord)
    if self.cleaningMissiles then return false, "残弹清理回调正在执行" end
    if not next(self.records) then return true end
    if not self:_proxyAvailable() then return false, "脚本代理已回收或复用，不能再通过旧代理清理残弹" end
    self.cleaningMissiles = true
    local ok, cleared, detail = xpcall(function()
        local proxy, level = self.owner._proxy, self.owner._proxy.Level
        -- 返回的是版本校验引用的列表快照，不能直接遍历活动Actor集合并在其中销毁。
        local actors = level:GetActorListCopy()
        for i = 0, actors.Count - 1 do
            local actor = actors[i].Actor
            local record = self:_ownedMissile(actor, onlyRecord)
            if record then
                local uuid = actor.UUID
                if not self.destroyRequested[uuid] or actor.IsLocalControl then
                    self.destroyRequested[uuid] = true
                    self:_once(record, "清残弹:" .. tostring(uuid), "按释放批次销毁残弹，子弹=" .. tostring(uuid)
                        .. "，模板=" .. tostring(actor.Template.Id) .. "，原因=" .. tostring(reason),
                        record.targetUUID, self.oldMagicId)
                    proxy:DestroyMissileByUUID(uuid)
                end
            end
        end
        -- true只表示销毁请求执行；必须复查，非本控请求和isOccupying延迟销毁可能仍有实体。
        local remaining = level:GetActorListCopy()
        for i = 0, remaining.Count - 1 do
            local record = self:_ownedMissile(remaining[i].Actor, onlyRecord)
            if record then
                self:_once(record, "等待清残弹", "残弹仍存在，保留后置归零监听等待真实销毁", record.targetUUID, self.oldMagicId)
                return false, "残弹尚未完成实际销毁"
            end
        end
        return true
    end, debug.traceback)
    self.cleaningMissiles = false
    if not ok then
        pcall(self.owner.Debug, self.owner, "单目标伤害：残弹清理异常，保留归零监听：" .. tostring(cleared))
        return false, cleared
    end
    return cleared, detail
end

function SingleTargetDamage:_stopOwnedAction()
    if not self:_proxyAvailable() then return false, "脚本代理已回收，无法确认旧词缀动作退出" end
    local launcher = self.level:GetActor(self.owner._uuid)
    local action = launcher and launcher.SkillActionComponent and launcher.SkillActionComponent.CurrentSkillAction
    local record = action and self.records[runKey(action.Id, action.CastId)]
    if record and not action.IsDone then
        -- 只结束已登记的本次词缀动作，防止撤监听后旧帧事件又生成范围子弹；原生动作不匹配记录。
        if not launcher.IsLocalControl then return false, "旧词缀动作非本控，无法保证终止后不再发弹" end
        self.owner._proxy:AbortAction(self.owner._uuid, true)
        action = launcher.SkillActionComponent.CurrentSkillAction
        if action and action.Id == record.actionId and action.CastId == record.castId and not action.IsDone then
            return false, "旧词缀动作尚未真实退出，不能撤销归零监听"
        end
    end
    return true
end

function SingleTargetDamage:TryFinishTerminate()
    if self.terminated then return true end
    if not self.terminateRequested then return false, "尚未请求终止" end
    if self.active or self.processing or self.finishingTerminate or self.cleaningMissiles then
        return false, "等待同步回调退出后完成终止"
    end
    self.finishingTerminate = true
    local ok, finished, detail = xpcall(function()
        local stopped, stopReason = self:_stopOwnedAction()
        if not stopped then return false, stopReason end
        local cleared, reason = self:_destroyOwnedMissiles("伤害片段终止")
        if not cleared then return false, reason end
        for targetUUID in pairs(self.targets) do
            self.owner._proxy:UnregisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, targetUUID)
        end
        self.targets, self.records, self.pending, self.destroyRequested = {}, {}, {}, {}
        self.terminated = true
        return true
    end, debug.traceback)
    self.finishingTerminate = false
    if not ok then
        pcall(self.owner.Debug, self.owner, "单目标伤害：延迟终止异常，保留归零监听：" .. tostring(finished))
        return false, finished
    end
    return finished, detail
end

function SingleTargetDamage:Terminate()
    if self.terminated then return true end
    self.terminateRequested = true
    self:Stop("伤害片段终止")
    -- 引擎移除Buff会在Lua终止返回后回收代理；仍在本次回调中时先停本词缀动作，不能留到代理失效后。
    if not self.stoppingAction then
        self.stoppingAction = true
        local ok, stopped, reason = xpcall(function() return self:_stopOwnedAction() end, debug.traceback)
        self.stoppingAction = false
        if not ok or not stopped then
            pcall(self.owner.Debug, self.owner, "单目标伤害：终止时无法确认动作停止：" .. tostring(ok and reason or stopped))
        end
    end
    -- 回调内移除词缀不抛异常；ProcessPendingDamage和WithFlashExecution的清理段自动接续。
    return self:TryFinishTerminate()
end

-- 【临时效果九结束】

return XBuffScript7100524
