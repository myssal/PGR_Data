--v2
-- 动力甲五级：恢复全来源UT补发。自身属性48实际增加后，额外补同额UT，收益增加100%。
-- 拾取、吸附、斩杀帧事件、药水、蓄力、弹刀及其它词缀的正向UT到账均生效，不区分来源。
-- 回调只累计实例内待补量，Update有待补时统一发放；补发期间屏蔽自身同步回调，避免反复翻倍。
-- 扣能、其他属性和其他角色不补；实际到账受能量上限裁剪，满能无正增量时不补。
-- 失控或移除时清空待补量并注销监听，保留已经获得的UT；仅输出生命周期和明确错误日志。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100825 : XBuffBase
---@field UtAttribId number UT属性编号，48
---@field UtBonusRate number 额外补发倍率，1表示额外100%
---@field _pendingUtBonus number 尚未发放的原始UT增量
---@field _isApplyingBonus boolean 是否正在补发，屏蔽自身同步通知
---@field _hasControl boolean 是否持有本实例控制权
---@field _energyListenerRegistered boolean 是否已经注册能量监听
---@field _terminated boolean 脚本是否已经结束
---@field _isDebug boolean 是否输出离散调试日志
---@field _floor function 向下取整函数缓存
local XBuffScript7100825 = XDlcScriptManager.RegBuffScript(7100825, "XBuffScript7100825", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100825:Ctor()
    self.UtAttribId = 48
    self.UtBonusRate = 1
    self._pendingUtBonus = 0
    self._isApplyingBonus = false
    self._hasControl = false
    self._energyListenerRegistered = false
    self._terminated = false
    -- 官方指南禁止文件作用域普通变量，调试开关与高频函数缓存保存在本实例。
    self._isDebug = XMain.IsDebug
    self._floor = math.floor
end

---@param isGainControl boolean 是否为获得控制权时初始化
function XBuffScript7100825:ScriptInit(isGainControl)
    if self._terminated then
        return
    end
    Base.ScriptInit(self, isGainControl)
    self._pendingUtBonus = 0
    self._isApplyingBonus = false
    if self._proxy:GetBuffLevel() ~= 1 then
        self._hasControl = false
        self:UnregisterUtListener()
        XLog.Error("[动力甲五级UT] 入口只支持等级1，角色=" .. self._uuid .. "，Buff=7100825")
        return
    end
    self._hasControl = true
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, self.UtAttribId)
    self._energyListenerRegistered = true
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 初始化，角色=" .. self._uuid .. "，Buff=7100825，属性=48，额外倍率=" .. self.UtBonusRate .. "，修订=20261211_全来源补发恢复")
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number 能量发生变化的角色
---@param attribId number 能量属性编号
---@param delta number 已经到账的实际原始增量
function XBuffScript7100825:OnNpcEnergyChange(npcUUID, attribId, delta)
    if self._terminated or not self._hasControl or self._isApplyingBonus then
        return
    end
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= self.UtAttribId or delta <= 0 then
        return
    end
    -- 同帧多个来源统一累加，不记录来源，也不在高频到账路径输出日志。
    self._pendingUtBonus = self._pendingUtBonus + delta * self.UtBonusRate
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，秒
function XBuffScript7100825:Update(dt)
    if self._terminated then
        return
    end
    Base.Update(self, dt)
    if not self._hasControl or self._pendingUtBonus <= 0 then
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self._pendingUtBonus = 0
        return
    end
    local bonus = self._floor(self._pendingUtBonus)
    if bonus <= 0 then
        return
    end
    self._pendingUtBonus = self._pendingUtBonus - bonus
    -- 本控角色的ChangeAttribValue同步发出能量通知；仅屏蔽本次补发，不跨帧抑制后续正常到账。
    self._isApplyingBonus = true
    self._proxy:ChangeAttribValue(self._uuid, self.UtAttribId, bonus, 0)
    self._isApplyingBonus = false
end

function XBuffScript7100825:CancelControl()
    self._hasControl = false
    self._pendingUtBonus = 0
    self:UnregisterUtListener()
    Base.CancelControl(self)
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 失去控制，角色=" .. self._uuid .. "，Buff=7100825，清空待补UT并注销监听")
    end
end

function XBuffScript7100825:Terminate()
    if self._terminated then
        return
    end
    self._terminated = true
    self._hasControl = false
    self._pendingUtBonus = 0
    self:UnregisterUtListener()
    Base.Terminate(self)
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 结束，角色=" .. self._uuid .. "，Buff=7100825，清空待补UT并注销监听")
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript7100825:UnregisterUtListener()
    if not self._energyListenerRegistered then
        return
    end
    self._energyListenerRegistered = false
    self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._uuid, self.UtAttribId)
end

return XBuffScript7100825
