--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7000071 : XBuffBase
---@field _elapsedTime number 累计周期时间，刷新Buff时不重置
---@field _triggerCount number 已处理的周期次数
local XBuffScript7000071 = XDlcScriptManager.RegBuffScript(7000071, "XBuffScript7000071", BuffBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local floor = math.floor
local max = math.max

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TRIGGER_INTERVAL = 0.1
local TRIGGER_MAGIC_ID = 7000072
-- C#计时使用单精度，允许1毫秒误差，避免最后一个周期被浮点误差吞掉。
local TIME_EPSILON = 0.001

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7000071:Ctor()
    self._elapsedTime = 0
    self._triggerCount = 0
end

---@param isGainControl boolean 是否接管控制权
function XBuffScript7000071:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    if not isGainControl then
        return
    end

    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end
    local hasBuff, buff = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if hasBuff then
        -- 接管时对齐原Buff的周期相位，不补发失去控制权期间的效果。
        self._elapsedTime = buff.LogicTime
        self._triggerCount = floor((self._elapsedTime + TIME_EPSILON) / TRIGGER_INTERVAL)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 已应用Buff时间缩放的帧间隔，单位秒
function XBuffScript7000071:Update(dt)
    BuffBase.Update(self, dt)
    if dt <= 0 then
        return
    end

    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end
    local hasBuff, buff = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not hasBuff then
        return
    end

    local activeDt = dt
    local duration = buff.Duration
    if duration >= 0 then
        -- 脚本在到期移除前更新，只累计本帧仍在持续时间内的部分。
        activeDt = max(0, dt - max(0, buff.ElapsedTime - duration - buff.Delay))
    end
    self._elapsedTime = self._elapsedTime + activeDt
    local expectedCount = floor((self._elapsedTime + TIME_EPSILON) / TRIGGER_INTERVAL)

    -- 保留未满周期的余量，卡帧跨过多个周期时逐次补齐。
    while self._triggerCount < expectedCount do
        local targetFound, target = self._proxy.Level:TryGetActor(self._uuid)
        if not targetFound then
            return
        end
        local buffFound, currentBuff = target.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
        if not buffFound then
            return
        end
        self._triggerCount = self._triggerCount + 1
        -- 普通ApplyMagic代理不接受部位和技能来源；沿用原TriggerMagic的执行入口，保留Buff上下文和等级。
        target.Fight.MagicManager:ApplyBuffActivateMagic(currentBuff.Caster, target, currentBuff.TargetPart, TRIGGER_MAGIC_ID, currentBuff.Lv, currentBuff.Context, currentBuff.SkillActionId, currentBuff.SkillActionCastId)
    end
end

return XBuffScript7000071
