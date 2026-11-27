--[[
7100523：枪狙杀后的快速强化射击，单文件实现。

当前入口：从7000004瞄准状态退出并进入7000111/7000112吸附处决，冻结来源和目标。
本轮固定目标由本人7100120实际斩杀、本轮吸附处决动作退出后，施加7100524。
伤害回调用于辅助诊断，不再要求重复的完整伤害通知才承认已经确认的本轮处决死亡。
退出前不开始3秒资格；普通非瞄准处决、未成功杀敌、其它目标或他人击杀不授资格。
保留专用7100136真实伤害及死亡入口，供后续正式枪狙杀接入；当前不依赖它触发吸附处决。
蓝球正式技能7000121/Atk124播放动作7000121/Attack37；成功起手消耗一发，第二发起手移除524。
开火、子弹700012101、发射器700012101、普通伤害7100581全部走正式配置，不在本文件重复发弹或补伤。
监听本轮固定目标的真实伤害、有效削韧和实际弱点破坏；本击打破弱点才请求单目标快速狙杀。
死亡原因使用7100137；真实死亡确认后发布斩杀成功通知，并调用100%UT掉包占位入口。
资格到期不作废已经合法发出的子弹；角色死亡、失控、主Buff移除则清理全部本词缀记录。

配置：D100主Buff脚本7100523；524只作3秒资格，不挂旧524脚本。Skill7000121的ScriptID可保持空。
动作条件检查自身523和524；技能禁止替换列表配Atk37|Atk10|Atk39，避免射击中被旧蓝球动作替换。
原蓝球长按/抬起仍是独立输入入口，这份Buff不接管按键或包装角色函数；迟到抬起等边界须联测。
可手动施加524独立测试后续，不代表自动授予资格已实机通过。
当前以瞄准来源区分同用7100120的普通处决，不将所有7100120死亡泛化成枪狙杀。
热更新旧实例时补齐吸附记录及新增事件订阅，保留原有射击窗口；不补认更新前的处决。
统一32005通知不保证所有旧词缀都已接收新来源。

临时效果：ProcessQuickSnipe的NpcDie是单目标直接死亡；未来可迁移到正式快速狙杀技能/效果。
掉包尚未实现：OnUTPackageRequested默认仅记录日志，不直接加UT，不生成能量包。
]]

local SHOTS_BY_LEVEL = { 2, 2, 2 } -- 一级至三级的射击次数，当前统一2发。
local UT_PACKAGE_PERCENT_BY_LEVEL = { 100, 100, 100 } -- 掉包规格，不是随机概率。
local QUALIFICATION_SECONDS = 3 -- 与D100的7100524持续时间一致；表内到期仍是最终门禁。
local GRANT_DELAY_SECONDS = 1 -- 枪狙杀真实死亡后至少等待的秒数，不占用3秒资格。
local ADSORB_EXIT_DELAY_SECONDS = 0 -- 吸附处决动作退出后的额外等待秒数；0表示退出后首次更新授予，不在退出回调内重入。
local ADSORB_RESULT_TIMEOUT_SECONDS = 12 -- 吸附处决起手至命中、死亡、退出全部确认的最长秒数，覆盖当前5.5秒动作。
local GRANT_TIMEOUT_SECONDS = 8 -- 来源收尾一直不允许释放时，放弃旧资格请求。
local RESULT_TIMEOUT_SECONDS = 6 -- 每发从起手算的命中/破韧等待，覆盖5秒子弹寿命。
local DEATH_TIMEOUT_SECONDS = 5 -- 请求死亡后等待真实死亡确认的上限。
local RECORD_KEEP_SECONDS = 60 -- 尸体去重保留时间；复活时立即清理旧生命。
local ALLOW_ALREADY_BROKEN_TARGET = false -- 首版仅本击打破弱点；需要命中已破韧也斩杀时改true。
local UT_DROP_REQUEST_LUA_EVENT = 0 -- 未定正式掉包通知编号，0只执行占位日志，不发送无效事件。
local ENABLE_DEBUG_LOG = true

-- 已确定的引用编号集中在这里；同号对象仍分别属于不同配置集合。
local MAIN_BUFF = 7100523 -- 主词缀Buff及本脚本注册编号。
local QUALIFICATION_BUFF = 7100524 -- 快速强化射击资格Buff，持续3秒，不挂旧524脚本。
local SHOT_SKILL = 7000121 -- 正式追加射击技能，技能名Atk124，使用基础技能模板。
local SHOT_ACTION = 7000121 -- 正式追加射击动作，沿用Attack37美术动作。
-- 以下四项仅用于核对正式配置和初始化日志，修改本文件不会修改条件或自动发弹。
local SHOT_CONDITION = 7000121 -- 动作释放条件：自身同时拥有7100523和7100524。
local SHOT_FIRE_FRAME_EVENT = 700012101 -- 正式开火帧事件，在动作开始后0.1秒执行。
local SHOT_LAUNCHER = 700012101 -- 开火帧事件引用的子弹发射器编号。
local SHOT_MISSILE = 700012101 -- 发射器引用的子弹编号；由正式配置发出，不在本文件再次发射。
local SHOT_DAMAGE = 7100581 -- 子弹引用的普通伤害Magic，使用D100新伤害，不使用旧7100148。
local GUN_SNIPE_DAMAGE = 7100136 -- 初始枪狙杀伤害Magic，需本人真实伤害与死亡确认。
local AIM_BUFF = 7000004 -- 当前角色的瞄准状态标记；角色离开瞄准后会移除，本脚本只读取。
local ADSORB_EXECUTION_DAMAGE = 7100120 -- 吸附处决正式子弹700011102的伤害，与普通刀处决共用，必须核对瞄准来源。
local ADSORB_ACTIONS = { [7000111] = true, [7000112] = true } -- 近/远距离吸附处决动作及对应正式Skill。
local AIM_ACTIONS = { [7000039] = true, [7000040] = true, [7000041] = true,
    [7000050] = true, [7000053] = true, [7000056] = true, [7000059] = true } -- 与当前角色瞄准动作集合一致。
local QUICK_SNIPE_DEATH = 7100137 -- 快速狙杀死亡原因Magic编号，传给NpcDie，不额外施加伤害。
local SUCCESS_LUA_EVENT = 32005 -- 已有斩杀成功通道；新增来源仍需接收方明确识别。

local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100523 = XDlcScriptManager.RegBuffScript(MAIN_BUFF, "XBuffScript7100523", Base)
local EVENTS = {
    EWorldEvent.NpcCastActionBefore, EWorldEvent.NpcCastActionAfter, EWorldEvent.NpcExitAction,
    EWorldEvent.NpcDamage, EWorldEvent.NpcBreak, EWorldEvent.NpcBrokenAfter,
    EWorldEvent.NpcDie, EWorldEvent.NpcRevive, EWorldEvent.NpcAddBuff, EWorldEvent.NpcRemoveBuff,
}
-- 只保护同一角色的新旧Buff实例交接，不新增公共模块或接管正式输入。
local Owners = XDlcScriptManager._RapidShot523Owners or {}
XDlcScriptManager._RapidShot523Owners = Owners

local function runKey(actionId, castId)
    return tostring(actionId) .. ":" .. tostring(castId)
end

function XBuffScript7100523:Ctor()
    self._shots, self._gunProofs, self._deaths, self._processed = {}, {}, {}, {}
    self._adsorbRuns = {}
    self._startedCasts = {}
    self._windowSerial, self._active, self._terminated = 0, false, false
end

function XBuffScript7100523:Now()
    return self._proxy:GetNpcTime(self._uuid)
end

function XBuffScript7100523:Debug(message)
    if ENABLE_DEBUG_LOG then
        XLog.Debug("[快速强化射击523] 角色=" .. tostring(self._uuid) .. "，主Buff=" .. MAIN_BUFF
            .. "，实例=" .. tostring(self._buffUUID) .. "，" .. message)
    end
end

function XBuffScript7100523:LogWait(key, reason)
    self._waitReasons = self._waitReasons or {}
    if self._waitReasons[key] == reason then return end
    self._waitReasons[key] = reason
    if reason then self:Debug("等待或拒绝，项目=" .. key .. "，原因=" .. reason) end
end

function XBuffScript7100523:GetEffectLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > #SHOTS_BY_LEVEL then
        self:LogWait("等级", "仅接受整数等级1至3，实际=" .. tostring(level))
        return nil
    end
    self:LogWait("等级", nil)
    return level
end

function XBuffScript7100523:IsEnabled()
    if not self._active or self._terminated or Owners[self._uuid] ~= self
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then return false end
    local actor = self._proxy.Level:GetActor(self._uuid)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return actor and actor.IsLocalControl and template
        and (template.Id == 7000 or template.BaseNpcId == 7000) and self:GetEffectLevel() ~= nil
end

function XBuffScript7100523:GetEnemy(targetUUID, dead)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) ~= dead then return nil end
    local template = self._proxy:GetNpcTemplate(targetUUID)
    if not template or (template.Kind ~= ENpcKind.NormalMonster and template.Kind ~= ENpcKind.EliteMonster
        and template.Kind ~= ENpcKind.BossMonster) then return nil end
    local owner, target = self._proxy.Level:GetActor(self._uuid), self._proxy.Level:GetActor(targetUUID)
    if not owner or not target
        or not CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target, CS.StatusSyncFight.ENpcTargetType.Enemy) then
        return nil
    end
    return target
end

function XBuffScript7100523:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    for _, eventId in ipairs(EVENTS) do self._proxy:RegisterEvent(eventId) end
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._adsorbEventsReady = true
end

function XBuffScript7100523:EnsureRuntimeState()
    -- 热更新会替换方法，但已有实例不重跑Ctor/事件注册；只补新增字段，不重置两发额度和既有命中。
    self._adsorbRuns = self._adsorbRuns or {}
    if self._adsorbEventsReady or not self._active or self._terminated or Owners[self._uuid] ~= self then return end
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._adsorbEventsReady = true
    self:Debug("热更新旧实例兼容完成，补齐吸附处决记录及NpcCastActionBefore订阅；保留已有射击窗口，不补发过去的524")
end

function XBuffScript7100523:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._active, self._terminated = true, false
    self._shots, self._gunProofs, self._deaths = {}, {}, {}
    self._adsorbRuns, self._aimExit, self._adsorbPrepared = {}, nil, nil
    self._startedCasts = {}
    self._window, self._pendingGrant, self._granting = nil, nil, nil
    Owners[self._uuid] = self
    -- 接管期间不重发旧枪狙杀；仍存活或更换实体的目标不沿用旧生命去重。
    for targetUUID, record in pairs(self._processed) do
        if self:GetEnemy(targetUUID, true) ~= record.target then self._processed[targetUUID] = nil end
    end
    if self:IsEnabled() and self._proxy:CheckBuffByKind(self._uuid, QUALIFICATION_BUFF) then
        self:StartWindow("初始化发现已存在的524，用于独立测试", nil)
    end
    self:Debug("初始化，技能=" .. SHOT_SKILL .. "，动作=" .. SHOT_ACTION .. "，普通伤害=" .. SHOT_DAMAGE
        .. "，释放条件=" .. SHOT_CONDITION .. "，开火帧事件=" .. SHOT_FIRE_FRAME_EVENT
        .. "，发射器=" .. SHOT_LAUNCHER .. "，子弹=" .. SHOT_MISSILE
        .. "，资格=" .. QUALIFICATION_BUFF .. "，获得控制=" .. tostring(isGainControl)
        .. "，自动资格入口=瞄准7000004进入吸附处决111/112，正式7100120命中死亡后等本轮动作退出"
        .. "，UT实体掉包尚未接入")
end

function XBuffScript7100523:StartWindow(reason, buffUUID)
    local level = self:GetEffectLevel()
    if not self:IsEnabled() or not level then return end
    self._windowSerial = self._windowSerial + 1
    self._window = { serial = self._windowSerial, remaining = SHOTS_BY_LEVEL[level],
        expiresAt = self:Now() + QUALIFICATION_SECONDS, level = level, buffUUID = buffUUID }
    self:Debug("开放射击资格，Buff=" .. QUALIFICATION_BUFF .. "，窗口=" .. self._window.serial
        .. "，等级=" .. level .. "，次数=" .. self._window.remaining .. "，持续=" .. QUALIFICATION_SECONDS
        .. "秒，原因=" .. reason)
end

function XBuffScript7100523:CloseWindow(reason, removeBuff)
    local window = self._window
    self._window = nil -- 先取消接新射击，再处理可能同步回流的移除通知。
    if window then
        self:Debug("关闭射击资格，Buff=" .. QUALIFICATION_BUFF .. "，窗口=" .. window.serial
            .. "，剩余=" .. window.remaining .. "，原因=" .. reason .. "；保留已起手子弹的结算")
    end
    if removeBuff and Owners[self._uuid] == self and self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, QUALIFICATION_BUFF)
    end
end

function XBuffScript7100523:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or buffId ~= QUALIFICATION_BUFF or not self:IsEnabled()
        or not self._proxy:CheckBuffByKind(self._uuid, QUALIFICATION_BUFF) then return end
    if self._granting then
        if self._window then self._window.buffUUID = buffUUID end
        return
    end
    if self._window and (not self._window.buffUUID or self._window.buffUUID == buffUUID) then
        self._window.buffUUID = buffUUID -- 同实例重复通知不能刷新成无限两发。
        return
    end
    self:StartWindow("收到外部524资格；不冒认枪狙杀已经实现", buffUUID)
end

function XBuffScript7100523:OnNpcRemoveBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then return end
    if buffId == MAIN_BUFF and buffUUID == self._buffUUID then
        self:ResetFlow("主Buff被移除")
        self._active = false
    elseif buffId == QUALIFICATION_BUFF and not self._granting then
        local window = self._window
        if window and (not window.buffUUID or window.buffUUID == buffUUID) then self:CloseWindow("524已移除或到期", false) end
    end
end

function XBuffScript7100523:RejectShot(castId, reason)
    self:Debug("射击起手校验失败，技能=" .. SHOT_SKILL .. "，动作=" .. SHOT_ACTION
        .. "，批次=" .. tostring(castId) .. "，原因=" .. reason)
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction and actionId == SHOT_ACTION and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == castId then
        self._proxy:AbortAction(self._uuid, true) -- 只终止本次不合法的新动作，不抢断其它角色流程。
    end
end

function XBuffScript7100523:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    -- 引擎先退出旧动作，再提交新动作；只承认同一次提交中的瞄准退出，不能沿用过去的瞄准记录。
    local aimExit = self._aimExit
    self._aimExit, self._adsorbPrepared = nil, nil
    if not ADSORB_ACTIONS[actionId] or not self:IsEnabled() then return end
    if not aimExit or aimExit.time ~= self:Now() or not self._proxy:CheckBuffByKind(self._uuid, AIM_BUFF) then
        self:Debug("处决起手来源不是本次瞄准退出，动作=" .. actionId .. "，目标=" .. tostring(targetId)
            .. "，瞄准Buff=" .. AIM_BUFF .. "；不按枪狙杀授予524")
        return
    end
    local target = self:GetEnemy(targetId, false)
    if not target then
        self:Debug("瞄准吸附处决来源拒绝，动作=" .. actionId .. "，目标=" .. tostring(targetId) .. "，目标不是存活敌方怪物")
        return
    end
    self._adsorbPrepared = { actionId = actionId, targetUUID = targetId, target = target,
        aimActionId = aimExit.actionId, createdAt = self:Now() }
    self:Debug("冻结瞄准吸附处决来源，瞄准动作=" .. aimExit.actionId .. "，动作=" .. actionId
        .. "，目标=" .. targetId .. "，瞄准Buff=" .. AIM_BUFF .. "；等待真实起手，不提前施加524")
end

function XBuffScript7100523:StartAdsorbRun(actionId, targetId, isAbort)
    local prepared = self._adsorbPrepared
    self._adsorbPrepared = nil
    if isAbort or not prepared or prepared.actionId ~= actionId or prepared.targetUUID ~= targetId
        or prepared.createdAt ~= self:Now() or prepared.target ~= self:GetEnemy(targetId, false) then return end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    local _, skillId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not castId or castId <= 0 or skillId ~= actionId then
        self:Debug("瞄准吸附处决起手拒绝，技能=" .. tostring(skillId) .. "，动作=" .. actionId
            .. "，批次=" .. tostring(castId) .. "，目标=" .. tostring(targetId) .. "，缺少正式技能归属或有效批次")
        return
    end
    local key = runKey(actionId, castId)
    if self._startedCasts[key] then return end
    self._startedCasts[key] = self:Now()
    prepared.castId, prepared.skillId = castId, skillId
    prepared.expiresAt = self:Now() + ADSORB_RESULT_TIMEOUT_SECONDS
    self._adsorbRuns[key] = prepared
    self:Debug("瞄准吸附处决动作开始，技能=" .. skillId .. "，动作=" .. actionId .. "，批次=" .. castId
        .. "，目标=" .. targetId .. "，来源瞄准动作=" .. prepared.aimActionId .. "；成功斩杀且退出后才授予524")
end

function XBuffScript7100523:GetAdsorbRun(actionId, castId, targetUUID)
    -- 已核实的正式子弹应携带动作批次；无动作上下文时只兼容此刻确实在执行的同目标吸附处决。
    if not actionId or actionId == 0 then
        local hasAction, currentAction = self._proxy:TryGetCurrentAction(self._uuid)
        if not hasAction or not ADSORB_ACTIONS[currentAction] or castId and castId > 0 then return nil end
        actionId = currentAction
        castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    end
    local run = self._adsorbRuns[runKey(actionId, castId)]
    if run and not run.done and run.targetUUID == targetUUID and self:Now() < run.expiresAt then return run end
end

function XBuffScript7100523:ConfirmAdsorbExecution(run)
    if not self:IsEnabled() or run.done or self:Now() >= run.expiresAt then return end
    local death = self._deaths[run.targetUUID]
    if not death or death.killerUUID ~= self._uuid or death.magicId ~= ADSORB_EXECUTION_DAMAGE
        or death.time < run.createdAt or death.target ~= run.target
        or self:GetEnemy(run.targetUUID, true) ~= run.target then return end
    if not run.deathConfirmed then
        run.deathConfirmed = true
        self:Debug("瞄准吸附处决真实死亡确认，技能=" .. run.skillId .. "，动作=" .. run.actionId .. "，批次=" .. run.castId
            .. "，目标=" .. run.targetUUID .. "，死亡Magic=" .. death.magicId .. "，动作已退出=" .. tostring(run.exited == true)
            .. "，辅助伤害回调=" .. tostring(run.damageConfirmed == true) .. "；以本轮固定目标真实死亡为结算依据")
    end
    if not run.exited then return end
    run.done = true -- 先完成去重，再安排更新阶段施加，避免退出回调重入角色动作流程。
    local previous = self._processed[run.targetUUID]
    if previous and previous.target == run.target then return end
    self._processed[run.targetUUID] = { target = run.target, time = self:Now() }
    self._pendingGrant = { targetUUID = run.targetUUID, actionId = run.actionId, castId = run.castId,
        readyAt = self:Now() + ADSORB_EXIT_DELAY_SECONDS, expiresAt = self:Now() + GRANT_TIMEOUT_SECONDS,
        reason = "本人瞄准吸附处决成功且本轮动作已退出" }
    self:Debug("吸附处决退出条件齐全，技能=" .. run.skillId .. "，动作=" .. run.actionId .. "，批次=" .. run.castId
        .. "，目标=" .. run.targetUUID .. "，安排施加Buff=" .. QUALIFICATION_BUFF .. "，退出后额外等待=" .. ADSORB_EXIT_DELAY_SECONDS .. "秒")
end

function XBuffScript7100523:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self:IsEnabled() then return end
    self._aimExit = nil
    if ADSORB_ACTIONS[actionId] then self:StartAdsorbRun(actionId, targetId, isAbort); return end
    self._adsorbPrepared = nil
    if actionId ~= SHOT_ACTION then return end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if isAbort then self:Debug("射击起手未成功，动作=" .. actionId .. "，不消费资格"); return end
    local key = runKey(actionId, castId)
    if self._startedCasts[key] then return end
    local _, skillId, skillCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    local window, target = self._window, self:GetEnemy(targetId, false)
    if not castId or castId <= 0 or skillId ~= SHOT_SKILL then
        self:RejectShot(castId, "缺少正式7000121技能归属或有效动作批次"); return
    end
    if not window or window.remaining <= 0 or self:Now() >= window.expiresAt
        or not self._proxy:CheckBuffByKind(self._uuid, QUALIFICATION_BUFF) then
        self:RejectShot(castId, "没有有效524射击资格"); return
    end
    if not target then self:RejectShot(castId, "正式目标不是存活敌方怪物"); return end
    local shot = { actionId = actionId, castId = castId, skillId = skillId, skillCastId = skillCastId,
        targetUUID = targetId, target = target, windowSerial = window.serial, level = window.level,
        createdAt = self:Now(), expiresAt = self:Now() + RESULT_TIMEOUT_SECONDS }
    self._shots[key] = shot -- 消费前登记批次，防止同步Buff移除通知重复扣次数。
    self._startedCasts[key] = self:Now()
    window.remaining = window.remaining - 1
    self:Debug("正式射击动作开始，技能=" .. skillId .. "，动作=" .. actionId .. "，批次=" .. castId
        .. "，目标=" .. targetId .. "，伤害=" .. SHOT_DAMAGE .. "，窗口=" .. window.serial
        .. "，消费一发，剩余=" .. window.remaining .. "；不扣库存或蓝球能量")
    if window.remaining == 0 then self:CloseWindow("两发已用完", true) end
end

function XBuffScript7100523:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    if AIM_ACTIONS[actionId] and self:IsEnabled() and self._proxy:CheckBuffByKind(self._uuid, AIM_BUFF) then
        self._aimExit = { actionId = actionId, time = self:Now() }
    end
    if ADSORB_ACTIONS[actionId] then
        local run = self._adsorbRuns[runKey(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))]
        if not run or run.done or run.exited then return end
        run.exited = true
        self:Debug("瞄准吸附处决动作退出，技能=" .. run.skillId .. "，动作=" .. actionId .. "，批次=" .. run.castId
            .. "，目标=" .. run.targetUUID .. "，中断=" .. tostring(isAbort)
            .. "，辅助伤害回调=" .. tostring(run.damageConfirmed == true) .. "，真实死亡=" .. tostring(run.deathConfirmed == true))
        self:ConfirmAdsorbExecution(run)
        return
    end
    if actionId ~= SHOT_ACTION then return end
    local shot = self._shots[runKey(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))]
    if not shot or shot.exited then return end
    shot.exited = true
    self:Debug("射击动作结束，技能=" .. SHOT_SKILL .. "，动作=" .. actionId .. "，批次=" .. shot.castId
        .. "，目标=" .. shot.targetUUID .. "，中断=" .. tostring(isAbort)
        .. "；已合法发出的独立子弹继续按批次结算，不补回次数")
end

function XBuffScript7100523:ChangeDamageBeforeCalc(args)
    Base.ChangeDamageBeforeCalc(self, args)
    if not args or args.Launcher ~= self._uuid or not self:IsEnabled() then return end
    local target = self:GetEnemy(args.Target, false)
    if not target then return end
    if args.Id == GUN_SNIPE_DAMAGE then
        self._gunProofs[args.Target] = { target = target, actionId = args.SkillActionId or 0,
            castId = args.SkillActionCastId or 0, createdAt = self:Now(), confirmed = false }
    elseif args.Id == ADSORB_EXECUTION_DAMAGE then
        local run = self:GetAdsorbRun(args.SkillActionId, args.SkillActionCastId, args.Target)
        if run and run.target == target then run.damageRecorded = true end
    elseif args.Id == SHOT_DAMAGE then
        local shot = self._shots[runKey(args.SkillActionId, args.SkillActionCastId)]
        if not shot or shot.done or shot.requested or self:Now() >= shot.expiresAt
            or shot.targetUUID ~= args.Target or shot.target ~= target then return end
        -- 只冻结值，不保存会被对象池复用的伤害事件对象。
        if not shot.hit then
            shot.hit = { beforeBroken = self._proxy:GetNpcInBrokenState(args.Target),
                beforeGauge = self._proxy:GetNpcBreakGauge(args.Target), confirmed = false, breakConfirmed = false }
        end
    end
end

function XBuffScript7100523:ConfirmGunSnipe(targetUUID)
    local proof, death = self._gunProofs[targetUUID], self._deaths[targetUUID]
    if not self:IsEnabled() or not proof or not proof.confirmed or not death
        or death.magicId ~= GUN_SNIPE_DAMAGE or death.killerUUID ~= self._uuid
        or proof.target ~= death.target or self:GetEnemy(targetUUID, true) ~= proof.target
        or self:Now() - proof.createdAt >= RESULT_TIMEOUT_SECONDS then return end
    local previous = self._processed[targetUUID]
    if previous and previous.target == proof.target then return end
    self._processed[targetUUID] = { target = proof.target, time = self:Now() }
    self._pendingGrant = { targetUUID = targetUUID, actionId = proof.actionId, castId = proof.castId,
        readyAt = self:Now() + GRANT_DELAY_SECONDS, expiresAt = self:Now() + GRANT_TIMEOUT_SECONDS }
    self:Debug("本人枪狙杀真实确认，目标=" .. targetUUID .. "，来源动作=" .. proof.actionId .. "，批次=" .. proof.castId
        .. "，伤害=" .. GUN_SNIPE_DAMAGE .. "，等待至少=" .. GRANT_DELAY_SECONDS .. "秒后开放524")
end

function XBuffScript7100523:HandleDamage(args)
    if not args or args.LauncherId ~= self._uuid or not self:IsEnabled() then return end
    if args.MagicId == ADSORB_EXECUTION_DAMAGE then
        local run = self:GetAdsorbRun(args.SkillActionId, args.SkillActionCastId, args.TargetId)
        if run and run.damageRecorded and run.target == self._proxy.Level:GetActor(args.TargetId) and (args.RealDamage or 0) > 0 then
            if not run.damageConfirmed then
                run.damageConfirmed = true
                self:Debug("瞄准吸附处决正式伤害确认，技能=" .. run.skillId .. "，动作=" .. run.actionId
                    .. "，批次=" .. run.castId .. "，目标=" .. run.targetUUID .. "，伤害Magic=" .. ADSORB_EXECUTION_DAMAGE)
            end
            self:ConfirmAdsorbExecution(run)
        end
        return
    end
    if args.MagicId == GUN_SNIPE_DAMAGE then
        local proof = self._gunProofs[args.TargetId]
        if proof and proof.actionId == (args.SkillActionId or 0) and proof.castId == (args.SkillActionCastId or 0)
            and proof.target == self._proxy.Level:GetActor(args.TargetId) and (args.RealDamage or 0) > 0 then
            proof.confirmed = true
            self:ConfirmGunSnipe(args.TargetId)
        end
        return
    end
    if args.MagicId ~= SHOT_DAMAGE then return end
    local shot = self._shots[runKey(args.SkillActionId, args.SkillActionCastId)]
    if not shot or shot.done or shot.targetUUID ~= args.TargetId or not shot.hit
        or shot.target ~= self._proxy.Level:GetActor(args.TargetId) or self:Now() >= shot.expiresAt then return end
    if shot.hit.confirmed then return end
    shot.hit.confirmed = true
    self:Debug("追加子弹真实命中，技能=" .. shot.skillId .. "，动作=" .. shot.actionId .. "，批次=" .. shot.castId
        .. "，目标=" .. shot.targetUUID .. "，伤害=" .. SHOT_DAMAGE .. "，命中前弱点=" .. shot.hit.beforeGauge)
end

function XBuffScript7100523:HandleBreak(args)
    if not args or args.LauncherId ~= self._uuid or args.MagicId ~= SHOT_DAMAGE or not self:IsEnabled() then return end
    local shot = self._shots[runKey(args.SkillActionId, args.SkillActionCastId)]
    if not shot or shot.done or not shot.hit or shot.targetUUID ~= args.TargetId
        or shot.target ~= self:GetEnemy(args.TargetId, false) or self:Now() >= shot.expiresAt
        or (args.BreakValue or 0) <= 0 then return end
    local gauge = self._proxy:GetNpcBreakGauge(args.TargetId)
    shot.hit.breakConfirmed = true
    if not shot.hit.beforeBroken and shot.hit.beforeGauge > 0 and gauge <= 0 then shot.hit.brokeTarget = true end
    self:Debug("追加子弹有效削韧，动作=" .. shot.actionId .. "，批次=" .. shot.castId .. "，目标=" .. shot.targetUUID
        .. "，剩余弱点=" .. gauge .. "，本击打空=" .. tostring(shot.hit.brokeTarget == true))
end

function XBuffScript7100523:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)
    if launcherUUID ~= self._uuid or magicId ~= SHOT_DAMAGE or not self:IsEnabled() then return end
    for _, shot in pairs(self._shots) do
        if not shot.done and shot.targetUUID == targetUUID and shot.hit and shot.hit.brokeTarget then
            self:Debug("本击实际进入弱点破坏，动作=" .. shot.actionId .. "，批次=" .. shot.castId .. "，目标=" .. targetUUID)
        end
    end
end

function XBuffScript7100523:OnUTPackageRequested(payload)
    -- 【空事件占位】后续在此接正式能量包生成；当前不加UT、不生成实体。
    self:Debug("快速狙杀UT掉包请求占位，目标=" .. payload.TargetUUID .. "，动作=" .. payload.SkillActionId
        .. "，批次=" .. payload.SkillActionCastId .. "，能量包规格=" .. payload.PackagePercent
        .. "%，通知编号=" .. UT_DROP_REQUEST_LUA_EVENT .. "，实体掉包尚未实现")
    if UT_DROP_REQUEST_LUA_EVENT > 0 then
        self._proxy:DispatchLuaEvent(ELuaEventTarget.NpcAllScript, UT_DROP_REQUEST_LUA_EVENT, payload)
    end
end

function XBuffScript7100523:ConfirmQuickSnipe(shot)
    local death = self._deaths[shot.targetUUID]
    if not self:IsEnabled() or shot.done or not shot.requested or not death
        or death.killerUUID ~= self._uuid or death.magicId ~= QUICK_SNIPE_DEATH
        or death.target ~= shot.target or self:GetEnemy(shot.targetUUID, true) ~= shot.target
        or self:Now() >= shot.deathDeadline then return end
    shot.done = true -- 先终结本批次，再发布可能同步回流的通知与掉包请求。
    self:Debug("快速狙杀真实死亡确认，目标=" .. shot.targetUUID .. "，技能=" .. shot.skillId
        .. "，动作=" .. shot.actionId .. "，批次=" .. shot.castId .. "，死亡原因=" .. QUICK_SNIPE_DEATH)
    self._proxy:DispatchLuaEvent(ELuaEventTarget.NpcAllScript, SUCCESS_LUA_EVENT, {
        LauncherUUID = self._uuid, TargetUUID = shot.targetUUID, SkillId = shot.skillId,
        SkillCastId = shot.skillCastId, SkillActionId = shot.actionId, SkillActionCastId = shot.castId,
        DeathMagicId = QUICK_SNIPE_DEATH, ExecuteType = "快速狙杀", DeathConfirmed = true, FromBuff7100523 = true,
    })
    if not self:IsEnabled() then return end
    self:OnUTPackageRequested({ LauncherUUID = self._uuid, TargetUUID = shot.targetUUID,
        SkillActionId = shot.actionId, SkillActionCastId = shot.castId,
        PackagePercent = UT_PACKAGE_PERCENT_BY_LEVEL[shot.level], TargetPosition = shot.targetPosition,
        FromBuff7100523 = true })
end

function XBuffScript7100523:ProcessQuickSnipe(shot)
    if shot.done then return end
    if shot.requested then
        if self:Now() >= shot.deathDeadline then
            shot.done = true
            self:Debug("快速狙杀死亡确认超时，目标=" .. shot.targetUUID .. "，批次=" .. shot.castId .. "，不掉包")
        else self:ConfirmQuickSnipe(shot) end
        return
    end
    if self:Now() >= shot.expiresAt then
        shot.done = true
        self:Debug("射击结果等待结束，目标=" .. shot.targetUUID .. "，批次=" .. shot.castId
            .. "，真实命中=" .. tostring(shot.hit and shot.hit.confirmed == true) .. "，没有快速狙杀")
        return
    end
    if shot.target ~= self:GetEnemy(shot.targetUUID, false) then return end
    local hit = shot.hit
    if not hit or not hit.confirmed or not (hit.brokeTarget and hit.breakConfirmed
        or ALLOW_ALREADY_BROKEN_TARGET and hit.beforeBroken) then return end
    if not self._proxy:GetNpcInBrokenState(shot.targetUUID) then return end
    if self._proxy:CheckNpcFlag(shot.targetUUID, ENpcFlag.LockLife) then
        self:LogWait("锁血" .. shot.castId, "目标=" .. shot.targetUUID .. "仍被正式锁血保护，不强行解除")
        return
    end
    self:LogWait("锁血" .. shot.castId, nil)
    local position = self._proxy:GetNpcPosition(shot.targetUUID)
    shot.targetPosition = { x = position.x, y = position.y, z = position.z }
    shot.requested, shot.deathDeadline = true, self:Now() + DEATH_TIMEOUT_SECONDS
    self:Debug("请求单目标快速狙杀，目标=" .. shot.targetUUID .. "，技能=" .. shot.skillId
        .. "，动作=" .. shot.actionId .. "，批次=" .. shot.castId .. "，死亡原因=" .. QUICK_SNIPE_DEATH)
    local ok, reason = pcall(function() self._proxy:NpcDie(shot.targetUUID, QUICK_SNIPE_DEATH, self._uuid) end)
    if not ok then
        shot.done = true
        self:Debug("快速狙杀接口失败，目标=" .. shot.targetUUID .. "，批次=" .. shot.castId .. "，原因=" .. tostring(reason))
    end
end

function XBuffScript7100523:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
    deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        if self._proxy:CheckNpc(npcUUID) and self._proxy:IsNpcDead(npcUUID) then self:ResetFlow("指挥官死亡") end
        return
    end
    if not self:IsEnabled() or isPlayer then return end
    local target = self:GetEnemy(npcUUID, true)
    if not target then return end -- 生存实体上的伪死亡事件不能授资格或掉包。
    if self._deaths[npcUUID] and self._deaths[npcUUID].target == target then return end
    self._deaths[npcUUID] = { target = target, killerUUID = killerUUID, magicId = magicId, time = self:Now() }
    if killerUUID ~= self._uuid then return end
    if magicId == ADSORB_EXECUTION_DAMAGE then
        for _, run in pairs(self._adsorbRuns) do
            if run.targetUUID == npcUUID and run.target == target then self:ConfirmAdsorbExecution(run) end
        end
    elseif magicId == GUN_SNIPE_DAMAGE then self:ConfirmGunSnipe(npcUUID)
    elseif magicId == QUICK_SNIPE_DEATH then
        for _, shot in pairs(self._shots) do
            if shot.targetUUID == npcUUID and shot.target == target then self:ConfirmQuickSnipe(shot) end
        end
    end
end

function XBuffScript7100523:OnNpcReviveEvent(npcUUID)
    Base.OnNpcReviveEvent(self, npcUUID)
    self._gunProofs[npcUUID], self._deaths[npcUUID], self._processed[npcUUID] = nil, nil, nil
    for _, shot in pairs(self._shots) do if shot.targetUUID == npcUUID then shot.done = true end end
    for _, run in pairs(self._adsorbRuns) do if run.targetUUID == npcUUID then run.done = true end end
    if self._pendingGrant and self._pendingGrant.targetUUID == npcUUID then self._pendingGrant = nil end
    if npcUUID == self._uuid then self:ResetFlow("指挥官复活，不继承旧射击资格") end
end

function XBuffScript7100523:ProcessGrant()
    local grant = self._pendingGrant
    if not grant then return end
    if self:Now() >= grant.expiresAt then
        self._pendingGrant = nil
        self:Debug("枪狙杀资格等待超时，来源目标=" .. grant.targetUUID .. "，不迟到补发524")
        return
    end
    if self:Now() < grant.readyAt then return end
    -- 资格尚未添加，不能用要求524的动作条件来检查自己；这里只检查正式收尾/打断和角色状态。
    if not self._proxy:CheckCanCastSkill(self._uuid)
        or not self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, SHOT_SKILL)
        or not self._proxy:CheckNpcCanAbortCurrentAction(self._uuid, SHOT_ACTION, 0) then
        self:LogWait("授予时机", "来源动作尚未允许进入7000121，资格计时尚未开始")
        return
    end
    self:LogWait("授予时机", nil)
    self._pendingGrant = nil
    self._granting = true
    self:CloseWindow("新的真实枪狙杀开放新窗口，来源=" .. tostring(grant.reason or "专用7100136"), true)
    if not self:IsEnabled() then self._granting = nil; return end
    self:StartWindow((grant.reason or "本人专用7100136枪狙杀完成") .. "且正式收尾门禁通过；来源目标="
        .. grant.targetUUID .. "，动作=" .. grant.actionId .. "，批次=" .. grant.castId, nil)
    local window = self._window
    local ok, reason = pcall(function() self._proxy:ApplyMagic(self._uuid, self._uuid, QUALIFICATION_BUFF, window.level) end)
    self._granting = nil
    if not ok or self._window ~= window or not self:IsEnabled()
        or not self._proxy:CheckBuffByKind(self._uuid, QUALIFICATION_BUFF) then
        self:CloseWindow("524施加未成功：" .. tostring(reason), false)
    end
end

function XBuffScript7100523:HandleEvent(eventType, args)
    if self._terminated then return end
    self:EnsureRuntimeState()
    if eventType == EWorldEvent.NpcDamage then self:HandleDamage(args)
    elseif eventType == EWorldEvent.NpcBreak then self:HandleBreak(args)
    else Base.HandleEvent(self, eventType, args) end
end

function XBuffScript7100523:ResetFlow(reason)
    self._pendingGrant, self._granting = nil, nil
    self._shots, self._gunProofs, self._deaths = {}, {}, {}
    self._adsorbRuns, self._aimExit, self._adsorbPrepared = {}, nil, nil
    self:CloseWindow(reason, Owners[self._uuid] == self)
    self:Debug("清理本词缀流程，原因=" .. reason .. "；不修改原蓝球库存、角色动作或529状态")
end

function XBuffScript7100523:Update(dt)
    self:EnsureRuntimeState()
    Base.Update(self, dt)
    if not self:IsEnabled() then
        if self._window or self._pendingGrant or next(self._shots) or next(self._adsorbRuns)
            or self._aimExit or self._adsorbPrepared then self:ResetFlow("死亡、失控、等级无效或主Buff不可用") end
        return
    end
    local window = self._window
    if window and (self:Now() >= window.expiresAt or not self._proxy:CheckBuffByKind(self._uuid, QUALIFICATION_BUFF)) then
        self:CloseWindow("3秒到期或524不再存在", true)
    end
    for key, run in pairs(self._adsorbRuns) do
        if self:Now() >= run.expiresAt and not run.done then
            run.done = true
            self:Debug("瞄准吸附处决确认超时，技能=" .. run.skillId .. "，动作=" .. run.actionId .. "，批次=" .. run.castId
                .. "，目标=" .. run.targetUUID .. "，命中=" .. tostring(run.damageConfirmed == true)
                .. "，死亡=" .. tostring(run.deathConfirmed == true) .. "，退出=" .. tostring(run.exited == true) .. "；不补发524")
        else self:ConfirmAdsorbExecution(run) end
        if run.done then self._adsorbRuns[key] = nil end
    end
    self:ProcessGrant()
    for key, shot in pairs(self._shots) do
        if not self:IsEnabled() then break end
        self:ProcessQuickSnipe(shot)
        if shot.done then self._shots[key] = nil end
    end
    for targetUUID, proof in pairs(self._gunProofs) do
        if self:Now() - proof.createdAt >= RESULT_TIMEOUT_SECONDS then self._gunProofs[targetUUID] = nil end
    end
    for targetUUID, death in pairs(self._deaths) do
        if self:Now() - death.time >= RECORD_KEEP_SECONDS then self._deaths[targetUUID] = nil end
    end
    for targetUUID, record in pairs(self._processed) do
        if self:Now() - record.time >= RECORD_KEEP_SECONDS then self._processed[targetUUID] = nil end
    end
    for key, startedAt in pairs(self._startedCasts) do
        if self:Now() - startedAt >= RECORD_KEEP_SECONDS then self._startedCasts[key] = nil end
    end
end

function XBuffScript7100523:CancelControl()
    self._active = false
    self:ResetFlow("失去控制权")
    Base.CancelControl(self)
end

function XBuffScript7100523:Terminate()
    if self._terminated then return end
    self._active = false
    self:ResetFlow("主Buff终止")
    self._terminated = true
    if Owners[self._uuid] == self then Owners[self._uuid] = nil end
    for _, eventId in ipairs(EVENTS) do self._proxy:UnregisterEvent(eventId) end
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100523
