--v1
-- 20261130_空中普攻补齐：动作7000114、落地子弹700009401、伤害Magic7100123沿用地面逐击增伤及削韧，旧数值不变。
-- 指挥官普攻词缀：按主 Buff 的当前等级增强白名单伤害与削韧量。
-- 三级数值配置：25/50/80，伤害和削韧同值，单位为百分数。
-- 7.0指挥官正式buff：只修改三级数值，既有监听和结算逻辑保持。
-- 所有可调整的等级数值集中于Ctor开头；等级只接受整数 1～3，不使用 Buff 层数。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100502 : XBuffBase
---@field _damageBonusPercents table<number> 按等级1至3排列的伤害提升百分数
---@field _breakBonusPercents table<number> 按等级1至3排列的削韧提升百分数
---@field _maxBuffLevel integer 最大合法等级
---@field _isDebug boolean 中文调试日志开关
---@field _normalAttackDamageMagics table<integer,boolean> 普攻伤害Magic白名单
---@field _lastLevelRejectReason string 上次拒绝原因，空串表示无拒绝
---@field _lastEffectiveLevel integer 上次记录等级，0表示未生效
---@field _hasLoggedAirDamage boolean 本实例首次空中落地增强日志去重
local XBuffScript7100502 = XDlcScriptManager.RegBuffScript(7100502, "XBuffScript7100502", Base)

-- 本脚本中的“弱点伤害”指 DamageV3 的破韧/削韧量，不是命中弱点部位的额外掉血伤害。
-- 配表：7100502 的 BuffScriptId=7100502、Duration=-1、Limit=1。
-- MagicFunc、TriggerMagic、TriggerInterval 留空；由升级配置给角色添加此主 Buff。
-- 无须子 Buff，也不依赖 7000033/7000034/7000035 或角色 Lua 的回能流程。

function XBuffScript7100502:Ctor()
    self._damageBonusPercents = { 25, 50, 80 }
    self._breakBonusPercents = { 25, 50, 80 }
    self._maxBuffLevel = 3
    self._isDebug = XMain.IsDebug
    self._hasLoggedAirDamage = false
    -- 只缓存日志状态，不缓存等级或增伤数值；同等级多次命中仍逐击增强。
    self._lastLevelRejectReason = ""
    self._lastEffectiveLevel = 0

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
        [7100123] = true, -- 空中普攻落地：动作7000114，子弹700009401。
    }
end

function XBuffScript7100502:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 引擎会分别向攻击者和受击者派发伤害前事件，这里只订阅持有者自己的通道。
    -- 不同时注册全局事件；不按动作或时间去重，保证多段普攻的每一击都能增强。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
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

    -- 非法等级不增强，不截成三级、不补成一级；拒绝只在原因变化时记录。
    local rejectReason = ""
    if type(buffLevel) ~= "number" or buffLevel ~= math.floor(buffLevel) then
        rejectReason = "等级不是有效整数"
    elseif buffLevel < 1 then
        rejectReason = "等级小于一级"
    elseif buffLevel > self._maxBuffLevel then
        rejectReason = "等级超过三级"
    end
    if rejectReason ~= "" then
        if self._isDebug and self._lastLevelRejectReason ~= rejectReason then
            XLog.Debug("[指挥官词缀7100502] 拒绝增强：" .. rejectReason .. "；角色=" .. self._uuid .. "；目标=" .. eventArgs.Target .. "；伤害Magic=" .. eventArgs.Id .. "；等级=" .. tostring(buffLevel))
        end
        self._lastLevelRejectReason = rejectReason
        self._lastEffectiveLevel = 0
        return
    end
    local damageBonusPercent = self._damageBonusPercents[buffLevel]
    local breakBonusPercent = self._breakBonusPercents[buffLevel]

    -- 在当前上下文倍率上放大，保留此前已经生效的倍率修改；万分比结果向下取整。
    -- 一级示例：物理倍率 3000 -> 3750，破韧倍率 6000 -> 7500。
    -- 物理和元素分别处理，原来为 0 的分量仍为 0，不凭空产生另一种伤害。
    local physicalPermyriad = math.floor(eventArgs.PhysicalPermyriad * (100 + damageBonusPercent) / 100)
    local elementPermyriad = math.floor(eventArgs.ElementPermyriad * (100 + damageBonusPercent) / 100)
    local breakPermyriad = math.floor(eventArgs.BreakPermyriad * (100 + breakBonusPercent) / 100)

    -- 只改普通伤害倍率；HackDamage/HackPermyriad 属于另一套字段，暴击结果也原样保留。
    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad,
        eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)

    -- 削韧使用专用接口。不是修改全局击破力，也不是额外执行一次伤害 Magic。
    self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    if self._isDebug and (self._lastEffectiveLevel ~= buffLevel or self._lastLevelRejectReason ~= "" or eventArgs.Id == 7100123 and not self._hasLoggedAirDamage) then
        XLog.Debug("[指挥官词缀7100502] 20261130_空中普攻补齐；伤害及弱点伤害增强；角色=" .. self._uuid .. "；目标=" .. eventArgs.Target .. "；动作=" .. tostring(eventArgs.SkillActionId)
            .. "；伤害Magic=" .. eventArgs.Id .. "；等级=" .. buffLevel .. "；伤害提升百分数=" .. damageBonusPercent .. "；削韧提升百分数=" .. breakBonusPercent)
    end
    self._lastLevelRejectReason = ""
    self._lastEffectiveLevel = buffLevel
    if eventArgs.Id == 7100123 then
        self._hasLoggedAirDamage = true
    end
end

function XBuffScript7100502:Terminate()
    -- 移除主 Buff 后，后续普攻不再增强；已完成的伤害不回滚。
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
end

return XBuffScript7100502
