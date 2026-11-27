-- 指挥官 UT 词缀：按主 Buff 的当前等级增强白名单动作的伤害与削韧量。
-- 三级数值配置：单位为百分数，20 表示在当前倍率上提升 20%。
-- 一级、二级保持伤害20%、破韧30%；三级为夸张验收值，验收后须重新定值。
-- 所有可调整的等级数值集中于此；等级只接受整数 1～3，不使用 Buff 层数。
local LEVEL_CONFIG = {
    [1] = { damageBonusPercent = 20, breakBonusPercent = 30 }, -- 一级：保持原值。
    [2] = { damageBonusPercent = 20, breakBonusPercent = 30 }, -- 二级：暂同一级，待调整。
    [3] = { damageBonusPercent = 9999, breakBonusPercent = 9999 }, -- 三级：夸张验收值。
}
local MAX_BUFF_LEVEL = 3

local Base = require("Buff/BuffBase/XBuffBase")

local XBuffScript7100521 = XDlcScriptManager.RegBuffScript(7100521, "XBuffScript7100521", Base)

-- 弱点伤害按DamageV3的削韧量处理，不代表命中弱点部位后的额外掉血。

local UT_ACTIONS = {
    [7000103] = true, -- UT第一段。
    [7000104] = true, -- UT第二段。
    [7000105] = true, -- UT第三段。
}

local UT_DAMAGE_MAGICS = {
    [7100124] = true, -- UT第一段伤害。
    [7100125] = true, -- UT第二段伤害。
    [7100126] = true, -- UT第三段多段伤害。
    [7100127] = true, -- UT第三段最后一发伤害。
}

function XBuffScript7100521:Ctor()
    -- 只缓存日志状态，不缓存等级或增伤数值；同等级多次命中仍逐击增强。
    self._lastLevelRejectReason = nil
    self._lastEffectiveLevel = nil
end

function XBuffScript7100521:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript7100521:LogLevelState(eventArgs, level, config, reason)
    -- 拒绝只在原因变化时记录；首次生效、等级改变或从拒绝状态恢复时记录一次。
    if reason then
        if self._lastLevelRejectReason == reason then
            return
        end
        self._lastLevelRejectReason = reason
        self._lastEffectiveLevel = nil
    else
        self._lastLevelRejectReason = nil
        if self._lastEffectiveLevel == level then
            return
        end
        self._lastEffectiveLevel = level
    end
    XLog.Debug("[指挥官词缀等级] 角色=" .. tostring(self._uuid) .. "，目标=" .. tostring(eventArgs.Target)
        .. "，伤害Magic=" .. tostring(eventArgs.Id) .. "，主Buff=" .. tostring(self._buffId or 7100521)
        .. "，等级=" .. tostring(level) .. "，伤害提升百分比=" .. tostring(config and config.damageBonusPercent or 0)
        .. "，破韧提升百分比=" .. tostring(config and config.breakBonusPercent or 0)
        .. "，状态=" .. (reason or "首次生效或等级改变"))
end

function XBuffScript7100521:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    -- 每次回调读取当前主 Buff 等级；不得以层数或上一次命中的等级代替。
    local buffLevel = self._proxy:GetBuffLevel()

    -- 同时按动作和伤害Magic筛选，避免把其他技能或UT之外的伤害算入。
    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid
        or not UT_ACTIONS[eventArgs.SkillActionId] or not UT_DAMAGE_MAGICS[eventArgs.Id] then
        return
    end

    if eventArgs.ContextId == nil or eventArgs.ContextId == 0 or eventArgs.BreakPermyriad == nil then
        return
    end

    -- 非法等级不增强；超过三级直接拒绝，不截成三级，也不将零级补成一级。
    if type(buffLevel) ~= "number" or buffLevel ~= math.floor(buffLevel) then
        self:LogLevelState(eventArgs, buffLevel, nil, "拒绝增强：等级不是有效整数")
        return
    elseif buffLevel < 1 then
        self:LogLevelState(eventArgs, buffLevel, nil, "拒绝增强：等级小于一级")
        return
    elseif buffLevel > MAX_BUFF_LEVEL then
        self:LogLevelState(eventArgs, buffLevel, nil, "拒绝增强：等级超过三级")
        return
    end
    local levelConfig = LEVEL_CONFIG[buffLevel]

    -- 在当前伤害上下文倍率上乘算，保留其他效果已写入的修改。
    local physicalPermyriad = math.floor(eventArgs.PhysicalPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local elementPermyriad = math.floor(eventArgs.ElementPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local breakPermyriad = math.floor(eventArgs.BreakPermyriad * (100 + levelConfig.breakBonusPercent) / 100)

    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad,
        eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
    self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    self:LogLevelState(eventArgs, buffLevel, levelConfig)
end

function XBuffScript7100521:Terminate()
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100521
