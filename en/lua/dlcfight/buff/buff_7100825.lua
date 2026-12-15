-- 动力甲五级：当前角色实际获得UT后，额外补同额UT，收益增加100%。
-- 20261202_实际UT到账增幅：不依赖7100546，不再监听击杀、处决或请求独立奖励池。
-- 帧事件直接取奖、能量包拾取、吸取均最终改变属性48，通过正式NpcEnergyChange通知统一处理。
-- 只记实际正增量；扣能、满能无增量、其他属性和其他角色均不结算。上限仍由引擎裁剪。
-- 正式通知没有回能来源字段，所以其他方式产生的正向UT到账也会增幅；不猜测动作或死亡归属。
-- 回调只累计实例内数字，Update有待结算时补一次；补奖期间屏蔽自己的同步到账通知，避免反复翻倍。
-- 移除/失控清空尚未发放的补奖并注销指定属性监听；已获得UT保留，不追溯Buff获得前的回能。
-- 可修改参数：Ctor中UtBonusRate=1表示额外100%，UtAttribId=48是指挥官UT；数值均为原始属性单位。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100825 : XBuffBase
local XBuffScript7100825 = XDlcScriptManager.RegBuffScript(7100825, "XBuffScript7100825", Base)

function XBuffScript7100825:Ctor()
    self.UtAttribId = 48
    self.UtBonusRate = 1
    self._pendingUtBonus = 0
    self._isApplyingBonus = false
    self._hasControl = false
    self._energyListenerRegistered = false
    self._terminated = false
    self._isDebug = XMain.IsDebug
end

function XBuffScript7100825:ScriptInit(isGainControl)
    if self._terminated then return end
    Base.ScriptInit(self, isGainControl)
    self._pendingUtBonus = 0
    self._isApplyingBonus = false
    if self._proxy:GetBuffLevel() ~= 1 then
        self._hasControl = false
        self:UnregisterUtListener()
        XLog.Error("[动力甲五级UT] 入口只支持等级1，角色=" .. tostring(self._uuid) .. "，Buff=7100825")
        return
    end
    self._hasControl = true
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, self.UtAttribId)
    self._energyListenerRegistered = true
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 初始化，角色=" .. tostring(self._uuid) .. "，Buff=7100825，属性=48，额外倍率="
            .. tostring(self.UtBonusRate) .. "，修订=20261202_实际UT到账增幅，监听帧事件/拾取/吸取到账")
    end
end

---@param npcUUID number
---@param attribId number
---@param delta number 实际到账原始增量
function XBuffScript7100825:OnNpcEnergyChange(npcUUID, attribId, delta)
    if self._terminated or not self._hasControl or self._isApplyingBonus then return end
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= self.UtAttribId or delta <= 0 then return end
    -- 只累计已经到账的实际值。多个能量包同帧到账，累加后统一补奖，不建立目标/死亡记录。
    self._pendingUtBonus = self._pendingUtBonus + delta * self.UtBonusRate
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] UT实际到账，角色=" .. tostring(self._uuid) .. "，Buff=7100825，属性=48，原始增量="
            .. tostring(delta) .. "，待补原始值=" .. tostring(self._pendingUtBonus))
    end
end

---@param dt number
function XBuffScript7100825:Update(dt)
    if self._terminated then return end
    Base.Update(self, dt)
    if not self._hasControl or self._pendingUtBonus <= 0 then return end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self._pendingUtBonus = 0
        return
    end
    local bonus = math.floor(self._pendingUtBonus)
    if bonus <= 0 then return end
    self._pendingUtBonus = self._pendingUtBonus - bonus
    -- 本控Npc的ChangeAttribValue同步通知能量变化；守卫只屏蔽本次补奖，不留下下一帧的抑制状态。
    self._isApplyingBonus = true
    local ok, reason = pcall(self._proxy.ChangeAttribValue, self._proxy, self._uuid, self.UtAttribId, bonus, 0)
    self._isApplyingBonus = false
    if not ok then
        XLog.Error("[动力甲五级UT] UT补奖调用失败，角色=" .. tostring(self._uuid) .. "，Buff=7100825，原始值="
            .. tostring(bonus) .. "，原因=" .. tostring(reason))
        return
    end
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 同额UT补奖请求，角色=" .. tostring(self._uuid) .. "，Buff=7100825，属性=48，额外原始值="
            .. tostring(bonus) .. "；实际到账受UT上限裁剪")
    end
end

function XBuffScript7100825:UnregisterUtListener()
    if not self._energyListenerRegistered then return end
    self._energyListenerRegistered = false
    self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._uuid, self.UtAttribId)
end

function XBuffScript7100825:CancelControl()
    self._hasControl = false
    self._pendingUtBonus = 0
    self:UnregisterUtListener()
    Base.CancelControl(self)
end

function XBuffScript7100825:Terminate()
    if self._terminated then return end
    self._terminated = true
    self._hasControl = false
    self._pendingUtBonus = 0
    self:UnregisterUtListener()
    Base.Terminate(self)
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 结束，角色=" .. tostring(self._uuid) .. "，Buff=7100825，清空待补UT并注销到账监听")
    end
end

return XBuffScript7100825
