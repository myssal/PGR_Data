-- 指挥官压制斩词缀：按主 Buff 的当前等级增强专用伤害与削韧量。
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

---@class XBuffScript7100535 : XBuffBase
local XBuffScript7100535 = XDlcScriptManager.RegBuffScript(7100535, "XBuffScript7100535", Base)

-- “弱点伤害”按 DamageV3 的削韧量处理，不代表命中弱点部位后的额外掉血。
-- 仅增强压制斩的专用伤害 Magic 7100111。

function XBuffScript7100535:Ctor()
    -- 只缓存日志状态，不缓存等级或增伤数值；同等级多次命中仍逐击增强。
    self._lastLevelRejectReason = nil
    self._lastEffectiveLevel = nil

    -- 7100112 是空中红球，7100115 是红球与压制斩共用的处决伤害，均不纳入专用白名单。
    self._suppressionSlashDamageMagics = {
        [7100111] = true,
    }
end

function XBuffScript7100535:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 只监听 Buff 持有者自己的伤害前事件，避免攻击者与受击者两侧重复修改。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript7100535:LogLevelState(eventArgs, level, config, reason)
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
        .. "，伤害Magic=" .. tostring(eventArgs.Id) .. "，主Buff=" .. tostring(self._buffId or 7100535)
        .. "，等级=" .. tostring(level) .. "，伤害提升百分比=" .. tostring(config and config.damageBonusPercent or 0)
        .. "，破韧提升百分比=" .. tostring(config and config.breakBonusPercent or 0)
        .. "，状态=" .. (reason or "首次生效或等级改变"))
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XBuffScript7100535:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    -- 每次回调读取当前主 Buff 等级；不得以层数或上一次命中的等级代替。
    local buffLevel = self._proxy:GetBuffLevel()

    -- 只增强持有者打出的压制斩专用伤害，不增强受击、自伤或其它技能伤害。
    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid or
        not self._suppressionSlashDamageMagics[eventArgs.Id] then
        return
    end

    -- ContextId 指向正在结算的这一击；必要倍率缺失时不做部分修改。
    if eventArgs.ContextId == nil or eventArgs.ContextId == 0 or eventArgs.PhysicalPermyriad == nil or
        eventArgs.ElementPermyriad == nil or eventArgs.BreakPermyriad == nil then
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

    -- 在当前伤害倍率上乘算，保留其它效果已经写入的修改。
    local physicalPermyriad = math.floor(eventArgs.PhysicalPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local elementPermyriad = math.floor(eventArgs.ElementPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local breakPermyriad = math.floor(eventArgs.BreakPermyriad * (100 + levelConfig.breakBonusPercent) / 100)

    -- 只修改普通伤害倍率，保留 Hack、暴击和其它伤害上下文内容。
    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad,
        eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)

    -- 削韧量通过专用接口修改，不额外执行伤害 Magic。
    self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    self:LogLevelState(eventArgs, buffLevel, levelConfig)
end

function XBuffScript7100535:Terminate()
    -- 移除 Buff 后不再增强后续压制斩伤害。
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100535
