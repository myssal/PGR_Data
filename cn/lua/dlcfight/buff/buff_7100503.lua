--v3
-- 20261202_双刀回能：首刀119/initial/7100113、连闪120/chain/7100624均须真实斩杀成功；保留死亡归属和去重。
-- @resource-collect magic 7100504 1
-- @resource-collect reviewed 12cbc3fcd53e37f97461fa995f90b3058a04164ef35813c4854e8dec3bb6e2fa
-- 常驻词缀：本人普攻、红球释放期间弹刀成功，或本人用刀处决敌人，执行回红能效果7100504。
-- 刀处决包括普通、压制、红球、原生一闪和524/529词缀一闪；不包括枪处决、UT斩杀及普通击杀。
-- 刀处决须有本人真实死亡归属；词缀一闪的普通伤害7100113/7100624还须由32005通知确认斩杀成功。
-- 同一目标同一次生命只奖励一次，支持死亡与成功通知任意先后；复活后可再次奖励。
-- 可调参数：普攻、红球技能和刀处决Magic白名单；调试日志开关；同类日志间隔（战斗时间秒）。
-- 词缀等级只接受整数1、2、3，每次生效读取当前等级并传给瞬时效果，不缓存或补成一级。
-- 回能量单位为属性49的能量点，由7100504的三级效果表控制，本脚本没有额外回能数值。
-- 7100504最新导出三级均为49|10||：每次成功固定额外回复10点红球，不改变角色原生回能。

--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100503 : XBuffBase
---@field _enableDebugLog boolean 日志开关
---@field _logIntervalSeconds number 日志间隔秒
---@field _isDebug boolean 构造时读取的项目调试开关
---@field _normalAttackSkillIds table<number, boolean> 普攻技能白名单
---@field _redBallSkillIds table<number, boolean> 红球技能白名单
---@field _knifeExecutionMagics table<number, boolean> 刀处决死亡Magic白名单
---@field _flashSkillIds table<number, boolean> 正式一闪技能白名单
---@field _oldFlashActionIds table<number, boolean> 旧一闪动作白名单
---@field _flashDamageMagic number 首刀及旧524的一闪普通伤害Magic
---@field _executionSuccessEvent number 一闪成功Lua事件
---@field _counterEnergyMagic number 固定10点回能Magic
---@field _logTimes table<string, number> 各日志最近时间
---@field _normalAttackWindowActive boolean 普攻或红球窗有效
---@field _normalAttackWindowSerial number 退出检查序号
---@field _normalAttackActionId number 最近窗口动作ID
---@field _deathRecords table<number, table> 保留原目标死亡记录字典
---@field _pendingExecutions table<number, table> 保留原先到成功通知字典
---@field _active boolean 控制有效
---@field _terminated boolean 已结束
local XBuffScript7100503 = XDlcScriptManager.RegBuffScript(7100503, "XBuffScript7100503", Base)

-- 下方保留原普攻释放窗方法名，现同时覆盖红球；只拓展监听，不接管技能、按键、动作或UI。
-- 技能ID按d单位A100的普攻技能组(1)、切换普攻组(5)和蓄力分支整理。
-- 7000100是普攻键长按分支的蓄力起手；若设计不包含长按蓄力，可从白名单移除。

-- 20261130_空中普攻补齐：7000094→7000113→7000114；角色直接CastAction的后两段SubscribeSkill为0，改用正式当前动作查询识别弹刀窗。
-- 7000094已在原普攻集合内，本次保留；7000082补入红球集合。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function XBuffScript7100503:Ctor()
    -- 官方指南要求实例参数和表放在Ctor，不在文件域建立常量或共享状态。
    self._enableDebugLog = true
    self._logIntervalSeconds = 1
    self._normalAttackSkillIds = {
        [7000001] = true, -- 普攻1
        [7000002] = true, -- 普攻2
        [7000003] = true, -- 普攻3
        [7000004] = true, -- 普攻4
        [7000080] = true, -- 普攻技能组中的反击分支
        [7000094] = true, -- 空中普攻起手。
        [7000113] = true, -- 空中普攻下落，角色直接释放的Action。
        [7000114] = true, -- 空中普攻落地，子弹700009401。
        [7000100] = true, -- 普攻键长按蓄力起手
        [7000101] = true, -- 蓄力循环
        [7000102] = true, -- 蓄力攻击
    }
    self._redBallSkillIds = {
        [7000005] = true, [7000006] = true, [7000007] = true,
        [7000008] = true, [7000009] = true, [7000082] = true,
    }
    self._knifeExecutionMagics = {
        [7100114] = true, -- 原生一闪处决。
        [7100115] = true, -- 压制斩、空中红球投技处决。
        [7100116] = true, [7100117] = true, [7100118] = true, -- 红球连段斩杀。
        [7100119] = true, -- 普攻快速刀斩杀。
        [7100120] = true, -- 普通刀处决。
    }
    self._flashSkillIds = { [7000119] = true, [7000120] = true }
    self._oldFlashActionIds = { [7000088] = true, [7000089] = true }
    self._flashDamageMagic = 7100113 -- 普通伤害，单凭击杀不能冒认词缀一闪斩杀。
    self._executionSuccessEvent = 32005 -- 既有524/529真实斩杀成功Lua通知，不是世界事件编号。
    self._counterEnergyMagic = 7100504
    self._isDebug = XMain.IsDebug
    self._logTimes = {}
    self._normalAttackWindowActive = false
    self._normalAttackWindowSerial = 0
    self._normalAttackActionId = 0
    self._deathRecords = {}
    self._pendingExecutions = {}
    self._active = false
    self._terminated = false
end

---@param isGainControl boolean 是否恢复控制
function XBuffScript7100503:ScriptInit(isGainControl)
    if self._terminated then
        return
    end
    Base.ScriptInit(self, isGainControl)

    self._active = true
    self:RegisterLuaEvent(self._executionSuccessEvent)
    self._normalAttackWindowActive = false
    self._normalAttackWindowSerial = (self._normalAttackWindowSerial or 0) + 1
    self._normalAttackActionId = 0
    if isGainControl then
        -- 失控期间可能错过复活；只清理已存活、离场或换实体的旧记录，死者不重复发奖。
        for targetId, record in pairs(self._deathRecords) do
            if record.target ~= self:GetDeadEnemy(targetId) then
                self._deathRecords[targetId] = nil
            end
        end
    end
    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "init"
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "20261130_空中普攻补齐；监听开始：普攻和红球弹刀、刀处决，获得控制=" .. tostring(isGainControl))
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param skillActionId number 当前动作ID
---@param launcherId number 释放者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 场景物件UUID
---@param isAbort boolean 是否中断原动作
function XBuffScript7100503:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if not self._active or self._terminated or launcherId ~= self._uuid then
        return
    end

    if self:IsCurrentNormalAttackAction(skillActionId) then
        self._normalAttackWindowActive = true
        self._normalAttackWindowSerial = self._normalAttackWindowSerial + 1
        self._normalAttackActionId = skillActionId
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "window_begin"
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "普攻或红球释放窗开始或连段续接，目标=" .. tostring(targetId) .. "，动作事件=" .. tostring(skillActionId) .. "，中断=" .. tostring(isAbort))
            end
        end
    elseif self._normalAttackWindowActive then
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "window_wait"
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "开始非普攻、非红球动作，等待一帧确认退出，目标=" .. tostring(targetId) .. "，动作事件=" .. tostring(skillActionId) .. "，中断=" .. tostring(isAbort))
            end
        end
        self:ScheduleNormalAttackWindowExitCheck()
    end
end

---@param skillActionId number 退出动作ID
---@param launcherId number 释放者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 场景物件UUID
---@param isAbort boolean 是否中断
function XBuffScript7100503:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if not self._active or self._terminated or launcherId ~= self._uuid or not self._normalAttackWindowActive then
        return
    end

    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "window_wait"
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "动作退出，等待一帧确认普攻或红球链结束，目标=" .. tostring(targetId) .. "，动作事件=" .. tostring(skillActionId) .. "，中断=" .. tostring(isAbort))
        end
    end
    self:ScheduleNormalAttackWindowExitCheck()
end

---@param triggerNpcUUID number 被弹刀的Npc UUID
---@param counterNpcUUID number 成功弹刀者的Npc UUID
---@param triggerTag table 被弹刀子弹Tag列表
---@param counterTag table 弹刀子弹Tag列表
function XBuffScript7100503:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    if not self._active or self._terminated or counterNpcUUID ~= self._uuid then
        return
    end
    if not self._normalAttackWindowActive or not self:IsCurrentNormalAttackAction() then
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "counter_rejected"
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "弹刀回能未触发：未处于当前普攻或红球释放窗，目标=" .. tostring(triggerNpcUUID) .. "，窗口有效=" .. tostring(self._normalAttackWindowActive))
            end
        end
        return
    end
    if not self:GetEnemy(triggerNpcUUID) then
        return
    end
    local level = self:GetValidLevel(triggerNpcUUID)
    if level == nil then
        return
    end

    -- 7100504是表内属性49的瞬时回能Magic，回复量由效果表配置。
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._counterEnergyMagic, level, 0, 0)
    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "counter_reward"
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "本人弹刀成功，执行回能，目标=" .. tostring(triggerNpcUUID) .. "，回能目标=" .. tostring(self._uuid) .. "，额外红球=10，等级=" .. tostring(level))
        end
    end
end

---@param npcUUID number 死亡单位UUID
---@param npcPlaceId number 关卡放置ID
---@param npcKind number 单位种类
---@param isPlayer boolean 是否玩家
---@param killerUUID number 击杀者UUID
---@param magicId number 最终死亡Magic
---@param deathType number 死亡类型
---@param deathId number 死亡配置ID
---@param reviveType number 复活类型
---@param reviveId number 复活配置ID
function XBuffScript7100503:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
        magicId, deathType, deathId, reviveType, reviveId)
    if not npcUUID or npcUUID == 0 then
        return
    end
    if not self._active or self._terminated or isPlayer or killerUUID ~= self._uuid then
        self._pendingExecutions[npcUUID] = nil
        return
    end
    local target = self:GetDeadEnemy(npcUUID)
    if not target then
        return
    end
    local record = self._deathRecords[npcUUID]
    if record and record.target == target then
        return
    end
    self._deathRecords[npcUUID] = { target = target, magicId = magicId, awarded = false }
    local pending = self._pendingExecutions[npcUUID]
    self._pendingExecutions[npcUUID] = nil
    if self._knifeExecutionMagics[magicId] then
        self:RewardKnifeExecution(npcUUID, "本人刀处决专用伤害确认死亡")
    elseif pending and pending.target == target and pending.magicId == magicId then
        self:RewardKnifeExecution(npcUUID, "词缀一闪成功通知和本人死亡归属均确认", pending.actionId)
    end
end

---@param npcUUID number 复活单位UUID
---@param npcPlaceId number 关卡放置ID
---@param npcKind number 单位种类
---@param isPlayer boolean 是否玩家
function XBuffScript7100503:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if not npcUUID then
        return
    end
    self._deathRecords[npcUUID], self._pendingExecutions[npcUUID] = nil, nil
    self._logTimes["execution_reward_" .. tostring(npcUUID)] = nil
    self._logTimes["execution_wait_" .. tostring(npcUUID)] = nil
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number Lua通知编号
---@param args table 成功通知原有协议字段
function XBuffScript7100503:HandleLuaEvent(eventType, args)
    if self._terminated then
        return
    end
    Base.HandleLuaEvent(self, eventType, args)
    if not self._active or eventType ~= self._executionSuccessEvent or not args
        or args.LauncherUUID ~= self._uuid or args.DeathConfirmed ~= true then
        return
    end
    -- 两套正式刀一闪按技能、阶段和死亡Magic精确配对，普通血量击杀仍不能单凭编号领回能。
    local formalFlash = args.FromBuff7100529 == true and self._flashSkillIds[args.SkillId]
        and args.SkillActionId == args.SkillId
        and ((args.SkillId == 7000119 and args.OriginStage == "initial" and args.DeathMagicId == self._flashDamageMagic)
            or (args.SkillId == 7000120 and args.OriginStage == "chain" and args.DeathMagicId == 7100624))
    local oldFlash = args.FromBuff7100524 == true and self._oldFlashActionIds[args.SkillActionId]
        and args.DeathMagicId == self._flashDamageMagic
    if not formalFlash and not oldFlash then
        return
    end
    local targetId = args.TargetUUID
    local target = self:GetDeadEnemy(targetId)
    if not target then
        return
    end
    local record = self._deathRecords[targetId]
    if record and record.target == target then
        if record.magicId == args.DeathMagicId then
            self:RewardKnifeExecution(targetId, "已有词缀一闪通知确认斩杀", args.SkillActionId)
        end
    else
        self._pendingExecutions[targetId] = { target = target, magicId = args.DeathMagicId,
            actionId = args.SkillActionId }
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "execution_wait_" .. tostring(targetId)
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "一闪成功通知先到，等待本人死亡归属，目标=" .. tostring(targetId) .. "，来源技能=" .. tostring(args.SkillId) .. "，来源动作=" .. tostring(args.SkillActionId) .. "，死亡Magic="
                    .. tostring(args.DeathMagicId))
            end
        end
    end
end

---@return nil
function XBuffScript7100503:CancelControl()
    if self._terminated or not self._active then
        return
    end
    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "cancel_control"
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "失去控制，停止弹刀和处决回能，保留本次死亡去重记录")
        end
    end
    self._active = false
    self._normalAttackWindowActive = false
    self._normalAttackWindowSerial = self._normalAttackWindowSerial + 1
    for targetId in pairs(self._pendingExecutions) do
        self._pendingExecutions[targetId] = nil
    end
    Base.CancelControl(self)
end

---@return nil
function XBuffScript7100503:Terminate()
    if self._terminated then
        return
    end
    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "terminate"
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "词缀移除，结束释放窗并作废待执行退出检查，目标=" .. tostring(self._uuid) .. "，窗口有效=" .. tostring(self._normalAttackWindowActive))
        end
    end
    self._normalAttackWindowActive = false
    self._normalAttackWindowSerial = self._normalAttackWindowSerial + 1
    self._active = false
    self._terminated = true
    for targetId in pairs(self._deathRecords) do
        self._deathRecords[targetId] = nil
    end
    for targetId in pairs(self._pendingExecutions) do
        self._pendingExecutions[targetId] = nil
    end

    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param targetUUID number 日志目标UUID
---@return number|nil 当前有效等级
function XBuffScript7100503:GetValidLevel(targetUUID)
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level ~= level or level < 1 or level > 3 or level % 1 ~= 0 then
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "invalid_level"
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "释放失败：等级非法，额外红球=10，等级=" .. tostring(level) .. "，目标=" .. tostring(targetUUID) .. "，要求整数1至3，不执行回能")
            end
        end
        return nil
    end
    return level
end

---@return nil
function XBuffScript7100503:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 动作事件为全局事件，在回调中按launcherUUID限定到此Buff持有者。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)

    -- 本端弹刀成功事件只注册到Buff持有者，避免广播事件在多人端重复发奖。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

---@param skillActionId number|nil 已收到的动作ID
---@return boolean 是否当前普攻或红球链
function XBuffScript7100503:IsCurrentNormalAttackAction(skillActionId)
    if self._normalAttackSkillIds[skillActionId] or self._redBallSkillIds[skillActionId] then
        return true
    end

    -- 弹刀和延迟退出检查不传事件动作；正式读取当前Action，不能把SubscribeSkill=0当成普攻已退出。
    if skillActionId == nil then
        local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and (self._normalAttackSkillIds[currentActionId] or self._redBallSkillIds[currentActionId]) then
            return true
        end
    end

    -- 连段可能切换Action；保留有所属Skill的其他普攻及红球分支判断。
    local hasCurrentAction, subscribeSkillId = self._proxy:TryGetCurrentActionSubscribeSkill(self._uuid)
    return hasCurrentAction and (self._normalAttackSkillIds[subscribeSkillId] == true
        or self._redBallSkillIds[subscribeSkillId] == true)
end

---@return nil
function XBuffScript7100503:ScheduleNormalAttackWindowExitCheck()
    self._normalAttackWindowSerial = self._normalAttackWindowSerial + 1
    local serial = self._normalAttackWindowSerial

    -- 普攻连段会先退出旧Action再进入新Action，延后一帧确认整条技能链已结束。
    self._proxy:AddTimerTask(0, function()
        if self._terminated or not self._active or serial ~= self._normalAttackWindowSerial then
            return
        end
        if self:IsCurrentNormalAttackAction() then
            if self._isDebug and self._enableDebugLog then
                local now = self._proxy:GetFightTime()
                local logKey = "window_continue"
                local previous = self._logTimes[logKey]
                if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                    self._logTimes[logKey] = now
                    XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                        .. "一帧退出检查仍在普攻或红球链内，保留释放窗，目标=" .. tostring(self._uuid))
                end
            end
            return
        end

        self._normalAttackWindowActive = false
        if self._isDebug and self._enableDebugLog then
            local now = self._proxy:GetFightTime()
            local logKey = "window_end"
            local previous = self._logTimes[logKey]
            if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
                self._logTimes[logKey] = now
                XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                    .. "普攻或红球释放窗结束，目标=" .. tostring(self._uuid))
            end
        end
    end)
end

---@param targetId number 目标Npc UUID
---@return userdata|nil 实际敌方XNp；此处保留已有Actor身份边界
function XBuffScript7100503:GetEnemy(targetId)
    if not targetId or targetId == 0 or targetId == self._uuid or not self._proxy:CheckNpc(targetId) or not self._proxy:CheckNpc(self._uuid) then
        return nil
    end
    -- GetNpcCamp只返回掩码，CompareNpcCamp只比较相等；均不能覆盖自定义EnemyCamp关系及实体身份。
    -- 本轮保留既有Actor判断，不创造代理API；后续由程序提供等价代理及生命代次后再迁移。
    local owner, target = self._proxy.Level:GetActor(self._uuid), self._proxy.Level:GetActor(targetId)
    if not owner or not target or not CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target, CS.StatusSyncFight.ENpcTargetType.Enemy) then
        return nil
    end
    return target
end

---@param targetId number 死亡目标Npc UUID
---@return userdata|nil 死亡敌方怪物的XNp
function XBuffScript7100503:GetDeadEnemy(targetId)
    if not targetId or targetId == 0 or targetId == self._uuid or not self._proxy:CheckNpc(targetId) or not self._proxy:IsNpcDead(targetId) then
        return nil
    end
    local template = self._proxy:GetNpcTemplate(targetId)
    if not template or template.Kind ~= ENpcKind.NormalMonster and template.Kind ~= ENpcKind.EliteMonster and template.Kind ~= ENpcKind.BossMonster then
        return nil
    end
    return self:GetEnemy(targetId)
end

---@param targetId number 真实死亡目标UUID
---@param reason string 奖励原因
---@param actionId number|nil 来源动作ID
function XBuffScript7100503:RewardKnifeExecution(targetId, reason, actionId)
    local record = self._deathRecords[targetId]
    if not self._active or self._terminated or not record or record.awarded
        or record.target ~= self:GetDeadEnemy(targetId) then
        return
    end
    local level = self:GetValidLevel(targetId)
    if not level then
        return
    end
    -- 先消费本次死亡，再执行表内固定10点Magic，防止同步通知回流重复发奖；满能量也不补发。
    record.awarded = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._counterEnergyMagic, level, 0, 0)
    if self._isDebug and self._enableDebugLog then
        local now = self._proxy:GetFightTime()
        local logKey = "execution_reward_" .. tostring(targetId)
        local previous = self._logTimes[logKey]
        if previous == nil or now < previous or now - previous >= self._logIntervalSeconds then
            self._logTimes[logKey] = now
            XLog.Debug("[指挥官弹刀刀处决回能7100503] 角色=" .. tostring(self._uuid) .. "，主词缀=7100503，动作=" .. tostring(self._normalAttackActionId) .. "，回能效果=7100504，"
                .. "刀处决成功，执行回能，目标=" .. tostring(targetId) .. "，死亡Magic=" .. tostring(record.magicId) .. "，来源动作=" .. tostring(actionId or 0) .. "，额外红球=10，等级=" .. tostring(level)
                .. "，原因=" .. reason)
        end
    end
end

return XBuffScript7100503
