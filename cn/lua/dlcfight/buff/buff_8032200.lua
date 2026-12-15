--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032200 : XBuffBase
---@field _lastElapsedTime number 上次读取的Buff计时，负数表示本端尚未开始恢复。
---@field _healRemainder number 不足一点生命值的恢复余量。
local BuffScript = XDlcScriptManager.RegBuffScript(8032200, "XBuffScript8032200", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Life = ENpcAttrib.Life
local floor = math.floor
local min = math.min
local max = math.max

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._lastElapsedTime = -1
    self._healRemainder = 0
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 控制权迁移后从当前剩余时间重新分摊，不补算镜像期间已经执行过的恢复。
    self._lastElapsedTime = -1
    self._healRemainder = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if dt <= 0 then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    local npc = proxy.Level:GetActor(npcUUID)
    if not npc or npc.IsDead then
        return
    end
    -- 初始化早于Buff加入容器；在更新时按运行UUID取本实例，避免同类Buff或对象池复用串读。
    local found, buff = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found or not buff.IsAlive or buff.Duration < 0 then
        return
    end
    local elapsedTime = buff.ElapsedTime
    local delay = buff.Delay
    local lastElapsedTime = self._lastElapsedTime
    local elapsedDelta = 0
    if lastElapsedTime < 0 then
        elapsedDelta = min(dt, max(0, elapsedTime - delay))
    elseif elapsedTime < lastElapsedTime then
        -- 刷新Buff会重置计时；丢弃旧周期小数余量，按新周期继续恢复。
        elapsedDelta = max(0, elapsedTime - delay)
        self._healRemainder = 0
    else
        elapsedDelta = elapsedTime - lastElapsedTime
    end
    self._lastElapsedTime = elapsedTime
    if elapsedDelta <= 0 then
        return
    end
    local currentHp = proxy:GetNpcAttribValue(npcUUID, Life)
    if currentHp <= 0 then
        return
    end
    local maxHp = proxy:GetNpcAttribMaxValue(npcUUID, Life)
    local missingHp = maxHp - currentHp
    if missingHp <= 0 then
        self._healRemainder = 0
        return
    end
    -- C#先推进Buff计时再调用Update；分母加回本步时间，使用本步开始时的剩余周期。
    local remainingTime = buff.Duration + delay - elapsedTime
    local healAmount = 0
    if remainingTime <= 0 then
        -- 正常到期的最后一次更新仍在移除前执行，在这里补齐，不在Terminate中强行回血。
        healAmount = missingHp
        self._healRemainder = 0
    else
        local expectedHeal = missingHp * elapsedDelta / (remainingTime + elapsedDelta) + self._healRemainder
        local wholeHeal = floor(expectedHeal)
        self._healRemainder = expectedHeal - wholeHeal
        -- 只保留最后一点整数尾差到正常到期，避免小数累计让本效果提前回满。
        healAmount = min(wholeHeal, max(0, missingHp - 1))
    end
    if healAmount > 0 then
        proxy:ChangeAttribValue(npcUUID, Life, healAmount, 0)
    end
end

return BuffScript
