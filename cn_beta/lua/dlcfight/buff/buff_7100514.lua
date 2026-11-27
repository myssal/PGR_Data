-- 【当前流程】监听怪物原生打断反馈：反馈伤害由指挥官发起、怪物承受，代表对应色球打断已成立。
-- 不再检查怪物是否仍持有色球状态；原生流程可能先退出状态，再产生伤害结果。
-- 每次反馈独立追加伤害和回复红球能量，不按技能、动作、子弹或目标去重，没有触发冷却。
-- 当前反馈为带生命伤害的伤害效果，仅监听生命伤害结果，不再同时监听削韧或子弹命中。
-- 额外效果下一次更新执行，让原生伤害和弱点结算先完成；附加伤害编号不作为新的触发源。
-- 触发时读取主增益的一至三级，并传给表内结果效果；数值继续由效果表的三级参数控制。
-- 原伤害已杀死目标时只回能，不追加尸体伤害；增益移除、宿主死亡或失去控制时取消待执行效果。
-- 动作编号和释放代次仅用于日志，原生反馈没有动作归属也能触发。本脚本不接管技能或怪物状态。
local SCRIPT_VERSION = "20261106-原生打断反馈无去重"
local EXTRA_DAMAGE_MAGIC = 7100515 -- 对受打断的敌人追加独立伤害，包含生命和弱点伤害。
local RED_ENERGY_MAGIC = 7100516 -- 对指挥官回复红球能量，效果表按主增益等级取数值。
local ENABLE_DEBUG_LOG = true
local LOG_INTERVAL_SECONDS = 1 -- 仅限制重复拒绝日志，不限制实际结算。
local INTERRUPT_FEEDBACK_MAGICS = {
    [7100146] = true, -- 普通蓝球子弹打断蓝色闪避后的原生伤害反馈。
    [7100147] = true, -- 强化蓝球子弹打断蓝色闪避后的原生伤害反馈。
}

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100514 : XBuffBase
local XBuffScript7100514 = XDlcScriptManager.RegBuffScript(7100514, "XBuffScript7100514", Base)

function XBuffScript7100514:Ctor()
    self._pending, self._logTimes = {}, {}
    self._active, self._terminated = false, false
    self._controlRevision = 0
end

function XBuffScript7100514:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._terminated then return end
    self._controlRevision = self._controlRevision + 1
    self._active = true
    self._pending = {}
    self:Log("开始监听蓝球原生打断反馈，每次反馈独立结算")
end

function XBuffScript7100514:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

function XBuffScript7100514:IsEnabled()
    if not self._active or self._terminated then return false end
    local owner = self._proxy.Level:GetActor(self._uuid)
    return owner ~= nil and owner.IsLocalControl and not self._proxy:IsNpcDead(self._uuid)
end

function XBuffScript7100514:GetEnemy(targetId, allowDead)
    if not targetId or targetId == 0 or targetId == self._uuid or not self._proxy:CheckNpc(targetId)
        or (not allowDead and self._proxy:IsNpcDead(targetId)) then return nil end
    local owner = self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level:GetActor(targetId)
    if owner and target and CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target,
        CS.StatusSyncFight.ENpcTargetType.Enemy) then return target end
end

function XBuffScript7100514:Log(reason, actionId, castId, targetId, magicId, level, limited)
    if not ENABLE_DEBUG_LOG then return end
    if limited then
        local now = self._proxy:GetFightTime()
        local previous = self._logTimes[reason]
        if previous and now >= previous and now - previous < LOG_INTERVAL_SECONDS then return end
        self._logTimes[reason] = now
    end
    if level == nil then level = self._proxy:GetBuffLevel() end
    XLog.Debug("[指挥官蓝球状态词缀7100514] " .. reason .. "，角色=" .. tostring(self._uuid)
        .. "，目标=" .. tostring(targetId) .. "，动作=" .. tostring(actionId)
        .. "，释放代次=" .. tostring(castId) .. "，来源伤害=" .. tostring(magicId)
        .. "，附加伤害=" .. EXTRA_DAMAGE_MAGIC .. "，回能效果=" .. RED_ENERGY_MAGIC
        .. "，等级=" .. tostring(level) .. "，修订=" .. SCRIPT_VERSION)
end

function XBuffScript7100514:HandleInterruptFeedback(args)
    if not self:IsEnabled() or not args or args.LauncherId ~= self._uuid
        or not INTERRUPT_FEEDBACK_MAGICS[args.MagicId] then return end
    -- 反馈可能已致死，敌我归属仍需核对，但此时不能因目标死亡漏掉本次回能。
    local target = self:GetEnemy(args.TargetId, true)
    if not target then
        self:Log("原生反馈目标不是有效敌方单位，取消结算", args.SkillActionId,
            args.SkillActionCastId, args.TargetId, args.MagicId, nil, true)
        return
    end
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level < 1 or level > 3 or level % 1 ~= 0 then
        self:Log("主增益等级不是一至三级整数，取消结算", args.SkillActionId,
            args.SkillActionCastId, args.TargetId, args.MagicId, level, true)
        return
    end

    -- 复制事件字段和实体引用，不能把引擎会回收复用的事件参数对象留到下一帧。
    self._pending[#self._pending + 1] = {
        owner = self._proxy.Level:GetActor(self._uuid), target = target, targetId = args.TargetId,
        actionId = args.SkillActionId, castId = args.SkillActionCastId, magicId = args.MagicId,
        level = level, controlRevision = self._controlRevision,
    }
    self:Log("原生打断反馈确认，已排入独立结算", args.SkillActionId,
        args.SkillActionCastId, args.TargetId, args.MagicId, level)
end

function XBuffScript7100514:HandleEvent(eventType, args)
    Base.HandleEvent(self, eventType, args)
    if eventType == EWorldEvent.NpcDamage then self:HandleInterruptFeedback(args) end
end

function XBuffScript7100514:CanSettle(hit)
    return self:IsEnabled() and self._controlRevision == hit.controlRevision
        and self._proxy.Level:GetActor(self._uuid) == hit.owner
end

function XBuffScript7100514:Update(dt)
    Base.Update(self, dt)
    local pending = self._pending
    self._pending = {}
    for _, hit in ipairs(pending) do
        if self:CanSettle(hit) then
            if self:GetEnemy(hit.targetId) == hit.target then
                self._proxy:ApplyMagic(self._uuid, hit.targetId, EXTRA_DAMAGE_MAGIC, hit.level)
                self:Log("已请求追加独立伤害", hit.actionId, hit.castId, hit.targetId, hit.magicId, hit.level)
            else
                self:Log("原生打断后目标死亡或失效，跳过附加伤害",
                    hit.actionId, hit.castId, hit.targetId, hit.magicId, hit.level)
            end
            -- 附加伤害会同步派发事件；若期间主增益被移除或控制权变化，不再继续旧实例的回能。
            if self:CanSettle(hit) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, RED_ENERGY_MAGIC, hit.level)
                self:Log("已请求回复红球能量", hit.actionId, hit.castId, hit.targetId, hit.magicId, hit.level)
            else
                self:Log("附加伤害期间主增益或控制权变化，取消回能",
                    hit.actionId, hit.castId, hit.targetId, hit.magicId, hit.level)
            end
        else
            self:Log("宿主死亡、失控或实例变化，取消待结算效果",
                hit.actionId, hit.castId, hit.targetId, hit.magicId, hit.level, true)
        end
    end
end

function XBuffScript7100514:CancelControl()
    self._active = false
    self._controlRevision = self._controlRevision + 1
    self._pending = {}
    self:Log("失去控制，取消待结算效果")
    Base.CancelControl(self)
end

function XBuffScript7100514:Terminate()
    if self._terminated then return end
    self._active, self._terminated = false, true
    self._controlRevision = self._controlRevision + 1
    self._pending = {}
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self:Log("主增益结束，清理监听和待结算效果")
    Base.Terminate(self)
end

return XBuffScript7100514
