-- 常驻词缀：本人完成压制斩杀后，按下方可调延迟产生一次冲击波，不等待动作退出。
-- 现有流程：压制斩伤害7100111命中当前破韧目标，角色释放7000083，动作资源为Attack95。
-- 压制处决伤害为7100115；空中红球7000084也使用它，不能只按此伤害编号触发。
-- 本脚本核对：本人7000083起手、固定目标受到7100115、本人真实击杀该目标，结果齐全后开始计时。
-- 命中与死亡允许先后到达；同一次动作最多发射一次，已确认的计时不因退出或下一次动作起手丢失。
-- 新实例预先初始化待发列表；热更新旧实例缺少列表时补建，完整的未结算计时保留原发射时点。
-- 尚未确认完整斩杀的中断、移除词缀和失控仍取消；正常退出后的迟到结果保留短暂核对窗口。
-- 冲击波生成在发射时指挥官的当前位置；即使原目标消失或周围无敌人也按位置发射。
-- 范围、敌方筛选、表现和弱点伤害均由子弹配置承担。
-- Lua只发射子弹，不额外ApplyMagic，避免子弹命中后又重复结算伤害。
-- 下方编号已与当前子弹、发射器和伤害导出核对；改为0可停用发射并保留触发日志。
local SHOCKWAVE_LAUNCH_ID = 70008402 -- 词缀压制冲击波发射器编号，不是技能编号。
local SHOCKWAVE_MISSILE_ID = 70008402 -- 词缀压制冲击波子弹编号。
local SHOCKWAVE_DAMAGE_MAGIC_ID = 7100580 -- 命中目标的弱点伤害Magic，仅用于配置检查和日志。
local SHOCKWAVE_DELAY_SECONDS = 0.1 -- 可修改，单位秒；从命中和本人真实击杀全部确认后开始，0为立即发射。
local SUPPRESSION_ACTION_ID = 7000083 -- 压制处决动作；同号Skill只包含此动作。
local SUPPRESSION_DAMAGE_MAGIC_ID = 7100115 -- 压制处决和空中红球共用的斩杀伤害。
local RESULT_GRACE_SECONDS = 2 -- 动作退出后等待迟到结果的核对窗口，不是额外释放等待时间。
local ENABLE_DEBUG_LOG = true

local Base = require("Buff/BuffBase/XBuffBase")
---@class XBuffScript7100538 : XBuffBase
local XBuffScript7100538 = XDlcScriptManager.RegBuffScript(7100538, "XBuffScript7100538", Base)

function XBuffScript7100538:Ctor()
    self._active, self._terminated, self._serial = false, false, 0
    self._scheduled = {}
end

function XBuffScript7100538:Debug(message, record)
    if not ENABLE_DEBUG_LOG then return end
    record = record or self._pending or {}
    XLog.Debug("[压制斩杀冲击波7100538] 角色=" .. tostring(self._uuid)
        .. "，主Buff=7100538，动作=" .. SUPPRESSION_ACTION_ID .. "，目标=" .. tostring(record.targetId or 0)
        .. "，批次=" .. tostring(record.serial or 0) .. "，发射器=" .. SHOCKWAVE_LAUNCH_ID
        .. "，子弹=" .. SHOCKWAVE_MISSILE_ID .. "，伤害Magic=" .. SHOCKWAVE_DAMAGE_MAGIC_ID .. "，" .. message)
end

function XBuffScript7100538:EnsureScheduled()
    if self._scheduled then return self._scheduled end
    -- 热更新会保留旧Buff实例，不保证重新执行构造和初始化；仅在字段缺失时补建，不复活已取消结果。
    self._scheduled = {}
    local record = self._pending
    if record and not record.settled and record.hit and record.killed
        and record.confirmedTime ~= nil and record.launchTime ~= nil then
        self._scheduled[1] = record
        self:Debug("待发列表缺失，已补建并恢复当前未结算计时，保留预计发射战斗时间=" .. record.launchTime, record)
    else
        self:Debug("待发列表未初始化，已补建空列表，兼容旧Buff实例")
    end
    return self._scheduled
end

function XBuffScript7100538:ScriptInit(isGainControl)
    if self._terminated then return end
    Base.ScriptInit(self, isGainControl)
    self._active, self._pending, self._scheduled = true, nil, {}
    self:Debug("监听开始，计时修订=20261105，队列保护修订=1，获得控制=" .. tostring(isGainControl)
        .. "，斩杀确认后延迟秒=" .. tostring(SHOCKWAVE_DELAY_SECONDS))
end

function XBuffScript7100538:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript7100538:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if not self._active or launcherId ~= self._uuid or actionId ~= SUPPRESSION_ACTION_ID then return end
    if not targetId or targetId == 0 then
        self:Debug("动作开始但未获得目标，不建立结算记录")
        return
    end
    local record = self._pending
    if record and not record.exited and record.targetId == targetId then return end
    if record and not record.settled then
        if record.confirmedTime then
            self:Debug("新压制处决开始，上一批斩杀已确认，保留冲击波计时", record)
        else
            record.settled = true
            self:Debug("新压制处决开始，取消上一批未完成结果", record)
        end
    end
    self._serial = self._serial + 1
    self._pending = { serial = self._serial, targetId = targetId }
    self:Debug("压制处决动作开始，等待固定目标的处决命中和死亡")
end

function XBuffScript7100538:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage,
    elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage,
        elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    local record = self._pending
    if not self._active or not record or record.settled or launcherId ~= self._uuid
        or targetId ~= record.targetId or magicId ~= SUPPRESSION_DAMAGE_MAGIC_ID then return end
    -- 伤害事件若有动作归属，必须匹配压制处决；旧链路归属为0时由已记录动作和固定目标约束。
    if skillActionId and skillActionId ~= 0 and skillActionId ~= SUPPRESSION_ACTION_ID then return end
    if not record.hit then
        record.hit = true
        self:Debug("固定目标收到处决伤害，命中Magic=" .. magicId .. "，伤害动作=" .. tostring(skillActionId))
    end
    self:TryLaunchShockwave(record)
end

function XBuffScript7100538:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
        magicId, deathType, deathId, reviveType, reviveId)
    local record = self._pending
    if not self._active or not record or record.settled or isPlayer or npcUUID ~= record.targetId
        or killerUUID ~= self._uuid or magicId ~= SUPPRESSION_DAMAGE_MAGIC_ID then return end
    if not record.killed then
        record.killed = true
        self:Debug("固定目标已由本人压制处决击杀，死亡Magic=" .. magicId)
    end
    self:TryLaunchShockwave(record)
end

function XBuffScript7100538:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    local record = self._pending
    if not self._active or not record or record.exited or record.settled
        or launcherId ~= self._uuid or actionId ~= SUPPRESSION_ACTION_ID then return end
    record.exited = true
    if isAbort and not (record.hit and record.killed) then
        record.settled = true
        self:Debug("压制处决动作被中断且未确认完整斩杀，取消冲击波，已命中=" .. tostring(record.hit == true)
            .. "，已击杀=" .. tostring(record.killed == true))
        return
    end
    record.exitTime = self._proxy:GetFightTime()
    if isAbort then
        self:Debug("压制斩杀已完成，动作以中断标记退出，不取消已确认的冲击波计时")
    else
        self:Debug("压制处决动作正常结束，已命中=" .. tostring(record.hit == true)
            .. "，已击杀=" .. tostring(record.killed == true))
    end
    self:TryLaunchShockwave(record)
end

function XBuffScript7100538:TryLaunchShockwave(record)
    if not self._active or record.settled or not record.hit or not record.killed then return end
    local scheduled = self:EnsureScheduled()
    local now = self._proxy:GetFightTime()
    if not record.confirmedTime then
        if type(SHOCKWAVE_DELAY_SECONDS) ~= "number" or SHOCKWAVE_DELAY_SECONDS < 0
            or SHOCKWAVE_DELAY_SECONDS ~= SHOCKWAVE_DELAY_SECONDS or SHOCKWAVE_DELAY_SECONDS == math.huge then
            record.settled = true
            self:Debug("释放失败：冲击波延迟须为有限非负秒数，延迟=" .. tostring(SHOCKWAVE_DELAY_SECONDS), record)
            return
        end
        record.confirmedTime = now
        record.launchTime = now + SHOCKWAVE_DELAY_SECONDS
        scheduled[#scheduled + 1] = record
        self:Debug("压制斩杀结果已确认，开始冲击波计时，延迟秒=" .. SHOCKWAVE_DELAY_SECONDS
            .. "，确认战斗时间=" .. now .. "，预计发射战斗时间=" .. record.launchTime, record)
    end
    if now < record.launchTime then return end
    -- 调用底层前消耗本次机会，防止同步回调或重复死亡事件重入造成多次发射。
    record.settled = true
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level < 1 or level > 3 or level % 1 ~= 0 then
        self:Debug("释放失败：词缀等级须为整数1至3，等级=" .. tostring(level), record)
        return
    end
    if SHOCKWAVE_LAUNCH_ID <= 0 or SHOCKWAVE_MISSILE_ID <= 0 or SHOCKWAVE_DAMAGE_MAGIC_ID <= 0 then
        self:Debug("触发条件已满足，暂不发射：新发射器、子弹或伤害Magic编号尚未配置，等级=" .. level, record)
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:Debug("释放失败：指挥官已死亡或实体不存在", record)
        return
    end
    local position = self._proxy:GetNpcPosition(self._uuid)
    if not position then
        self:Debug("释放失败：无法取得指挥官当前位置", record)
        return
    end
    local ok, success, missileUUID = pcall(function()
        return self._proxy:LaunchMissileFromPosToPos(self._uuid, SHOCKWAVE_LAUNCH_ID,
            SHOCKWAVE_MISSILE_ID, position, position, level)
    end)
    if not ok or not success then
        self:Debug("释放失败：子弹发射接口未成功，等级=" .. level .. "，原因=" .. tostring(success), record)
        return
    end
    self:Debug("冲击波已发射，等级=" .. level .. "，子弹实体=" .. tostring(missileUUID)
        .. "，实际等待秒=" .. (now - record.confirmedTime), record)
end

function XBuffScript7100538:Update(dt)
    Base.Update(self, dt)
    if not self._active then return end
    local scheduled = self:EnsureScheduled()
    -- 已确认批次独立计时，下一次动作起手不会覆盖；同步回调若失控或移除主Buff则立即停止处理。
    for index = #scheduled, 1, -1 do
        local record = scheduled[index]
        self:TryLaunchShockwave(record)
        if not self._active or self._scheduled ~= scheduled then return end
        if record.settled then table.remove(scheduled, index) end
    end
    local record = self._pending
    if self._active and record and record.exited and not record.settled
        and not record.confirmedTime
        and self._proxy:GetFightTime() - record.exitTime > RESULT_GRACE_SECONDS then
        record.settled = true
        self:Debug("动作已结束但未确认完整斩杀，取消冲击波，已命中=" .. tostring(record.hit == true)
            .. "，已击杀=" .. tostring(record.killed == true), record)
    end
end

function XBuffScript7100538:CancelControl()
    if self._active then self:Debug("失去控制，取消未完成的冲击波结算") end
    self._active, self._pending, self._scheduled = false, nil, nil
    Base.CancelControl(self)
end

function XBuffScript7100538:Terminate()
    if self._terminated then return end
    self:Debug("主Buff移除或脚本结束，停止监听并取消待发冲击波")
    self._active, self._terminated, self._pending, self._scheduled = false, true, nil, nil
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    Base.Terminate(self)
end

return XBuffScript7100538
