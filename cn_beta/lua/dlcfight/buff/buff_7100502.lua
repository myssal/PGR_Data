-- 指挥官普攻词缀：按主 Buff 的当前等级增强白名单伤害与削韧量。
-- 三级数值配置：25/50/80，伤害和削韧同值，单位为百分数。
-- 7.0指挥官正式buff：只修改三级数值，既有监听和结算逻辑保持。
-- 所有可调整的等级数值集中于此；等级只接受整数 1～3，不使用 Buff 层数。
local LEVEL_CONFIG = {
    [1] = { damageBonusPercent = 25, breakBonusPercent = 25 }, -- 1级：正式伤害及削韧提升25%。
    [2] = { damageBonusPercent = 50, breakBonusPercent = 50 }, -- 2级：正式伤害及削韧提升50%。
    [3] = { damageBonusPercent = 80, breakBonusPercent = 80 }, -- 3级：正式伤害及削韧提升80%。
}
local MAX_BUFF_LEVEL = 3

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100502 : XBuffBase
local XBuffScript7100502 = XDlcScriptManager.RegBuffScript(7100502, "XBuffScript7100502", Base)

-- 本脚本中的“弱点伤害”指 DamageV3 的破韧/削韧量，不是命中弱点部位的额外掉血伤害。
-- 配表：7100502 的 BuffScriptId=7100502、Duration=-1、Limit=1。
-- MagicFunc、TriggerMagic、TriggerInterval 留空；由升级配置给角色添加此主 Buff。
-- 无须子 Buff，也不依赖 7000033/7000034/7000035 或角色 Lua 的回能流程。

function XBuffScript7100502:Ctor()
    -- 只缓存日志状态，不缓存等级或增伤数值；同等级多次命中仍逐击增强。
    self._lastLevelRejectReason = nil
    self._lastEffectiveLevel = nil

    -- 白名单填“伤害 Magic ID”，不是动作 ID、子弹 ID，也不是普攻按键。
    self._normalAttackDamageMagics = {
        [7100101] = true, -- 普攻1，也用于普通闪避后的普攻追击。
        [7100102] = true, -- 普攻2的多次斩击。
        [7100103] = true, -- 普攻2的另一段伤害。
        [7100104] = true, -- 普攻3的多段伤害。
        [7100105] = true, -- 普攻4。
        [7100106] = true, -- 表内另一条普攻4；只有实际被调用时才会生效。
        [7100121] = true, -- 长闪松手追击突刺，按设计中的“视为普攻”纳入。
        [7100122] = true, -- 闪避成功后的强化追击普攻。
    }
end

function XBuffScript7100502:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 引擎会分别向攻击者和受击者派发伤害前事件，这里只订阅持有者自己的通道。
    -- 不同时注册全局事件；不按动作或时间去重，保证多段普攻的每一击都能增强。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript7100502:LogLevelState(eventArgs, level, config, reason)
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
        .. "，伤害Magic=" .. tostring(eventArgs.Id) .. "，主Buff=" .. tostring(self._buffId or 7100502)
        .. "，等级=" .. tostring(level) .. "，伤害提升百分比=" .. tostring(config and config.damageBonusPercent or 0)
        .. "，破韧提升百分比=" .. tostring(config and config.breakBonusPercent or 0)
        .. "，状态=" .. (reason or "首次生效或等级改变"))
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XBuffScript7100502:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    -- 每次回调读取当前主 Buff 等级；不得以层数或上一次命中的等级代替。
    local buffLevel = self._proxy:GetBuffLevel()

    -- 自己受伤时也可能收到个人事件，只增强“自己打出”的白名单伤害。
    -- 排除自己打自己，避免自伤获益以及同一实例两侧事件重复处理。
    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid or
        not self._normalAttackDamageMagics[eventArgs.Id] then
        return
    end

    -- ContextId 指向正在结算的这一击。不能把倍率写到角色全局属性或其他伤害上。
    -- BreakPermyriad 已由当前 C# 事件提供，虽然部分旧 Lua 接口注释没有列出它。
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

    -- 在当前上下文倍率上放大，保留此前已经生效的倍率修改；万分比结果向下取整。
    -- 一级示例：物理倍率 3000 -> 3600，破韧倍率 6000 -> 7800。
    -- 物理和元素分别处理，原来为 0 的分量仍为 0，不凭空产生另一种伤害。
    local physicalPermyriad = math.floor(eventArgs.PhysicalPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local elementPermyriad = math.floor(eventArgs.ElementPermyriad * (100 + levelConfig.damageBonusPercent) / 100)
    local breakPermyriad = math.floor(eventArgs.BreakPermyriad * (100 + levelConfig.breakBonusPercent) / 100)

    -- 只改普通伤害倍率；HackDamage/HackPermyriad 属于另一套字段，暴击结果也原样保留。
    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad,
        eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)

    -- 削韧使用专用接口。不是修改全局击破力，也不是额外执行一次伤害 Magic。
    self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    self:LogLevelState(eventArgs, buffLevel, levelConfig)
end

function XBuffScript7100502:Terminate()
    -- 移除主 Buff 后，后续普攻不再增强；已完成的伤害不回滚。
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100502
