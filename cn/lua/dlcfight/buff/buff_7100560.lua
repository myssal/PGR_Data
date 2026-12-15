--v1
-- 指挥官巅峰枪效果1：按主 Buff 当前等级提升本人蓝球伤害和削韧量。
-- 蓝球伤害 Magic 为7100129至7100135、7100581、7100593，蓝球处决伤害 Magic 为7100136、7100137。
-- “弱点伤害”指 DamageV3 的破韧倍率，不代表命中弱点部位后的额外掉血。
-- 数值单位为百分数，20表示在当前伤害/破韧倍率上提高20%。
-- 一级、二级采用20%伤害、30%破韧；三级为夸张验收值，验收后须重新定值。
-- 所有可调整的等级数值集中于此；等级只接受整数 1～3，不使用 Buff 层数。
local LEVEL_CONFIG = {
    [1] = { damageBonusPercent = 25, breakBonusPercent = 25 }, -- 1级：正式伤害及削韧提升25%。
    [2] = { damageBonusPercent = 50, breakBonusPercent = 50 }, -- 2级：正式伤害及削韧提升50%。
    [3] = { damageBonusPercent = 80, breakBonusPercent = 80 }, -- 3级：正式伤害及削韧提升80%。
}
local MAX_BUFF_LEVEL = 3

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100560 : XBuffBase
local XBuffScript7100560 = XDlcScriptManager.RegBuffScript(7100560, "XBuffScript7100560", Base)

-- 配置要求：BuffD100中主Buff的BuffScriptId填7100560，Duration=-1、Limit=1。
-- MagicFunc、TriggerMagic、TriggerInterval留空；由词缀升级配置添加主Buff。

function XBuffScript7100560:Ctor()
    -- 只缓存日志状态，不缓存等级或增伤数值；同等级多次命中仍逐击增强。
    self._lastLevelRejectReason = nil
    self._lastEffectiveLevel = nil

    -- 蓝球伤害 Magic 白名单；多段伤害按每次实际伤害结算分别增强。
    self._blueOrbDamageMagics = {
        [7100129] = true, -- 蓝球攻击一段伤害。
        [7100130] = true, -- 蓝球攻击二段伤害。
        [7100131] = true, -- 蓝球攻击三段伤害。
        [7100132] = true, -- 蓝球攻击四段伤害。
        [7100133] = true, -- 蓝球攻击五段伤害。
        [7100134] = true, -- 蓝球攻击六段伤害。
        [7100135] = true, -- 蓝球攻击七段伤害。
        [7100136] = true, -- 蓝球精准射击处决伤害。
        [7100137] = true, -- 蓝球一闪射击处决伤害。
        [7100581] = true, -- 枪一闪快速射击直击伤害。
        [7100593] = true, -- 枪一闪爆点伤害。
    }
end

function XBuffScript7100560:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 只监听 Buff 持有者自己的伤害前事件，避免攻击者与受击者两侧重复修改。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript7100560:LogLevelState(eventArgs, level, config, reason)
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
    XLog.Debug("[指挥官巅峰枪560等级] 角色=" .. tostring(self._uuid) .. "，目标=" .. tostring(eventArgs.Target)
        .. "，伤害Magic=" .. tostring(eventArgs.Id) .. "，主Buff=" .. tostring(self._buffId or 7100560)
        .. "，等级=" .. tostring(level) .. "，伤害提升百分比=" .. tostring(config and config.damageBonusPercent or 0)
        .. "，破韧提升百分比=" .. tostring(config and config.breakBonusPercent or 0)
        .. "，状态=" .. (reason or "首次生效或等级改变"))
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XBuffScript7100560:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    -- 每次回调读取当前主 Buff 等级；不得以层数或上一次命中的等级代替。
    local buffLevel = self._proxy:GetBuffLevel()

    -- 仅增强持有者打出的蓝球伤害，不增强受击、自伤或其他技能伤害。
    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid or
        not self._blueOrbDamageMagics[eventArgs.Id] then
        return
    end

    -- ContextId 指向正在结算的这一击；削韧字段缺失时不做部分修改。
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

    -- 在当前伤害倍率上乘算，保留其他效果已经写入的修改。
    local physicalPermyriad = math.floor(eventArgs.PhysicalPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local elementPermyriad = math.floor(eventArgs.ElementPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local breakPermyriad = math.floor(eventArgs.BreakPermyriad * (100 + levelConfig.breakBonusPercent) / 100)

    -- 只修改普通伤害倍率，保留 Hack、暴击和其他伤害上下文内容。
    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad,
        eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)

    -- 削韧量通过专用接口修改，不额外执行伤害 Magic。
    self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    self:LogLevelState(eventArgs, buffLevel, levelConfig)
end

function XBuffScript7100560:Terminate()
    -- 移除 Buff 后不再增强后续蓝球伤害。
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100560
