--v1
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8060055 : XBuffBase
local XBuffScript8060055 = XDlcScriptManager.RegBuffScript(8060055, "XBuffScript8060055", Base)
-- 效果说明：当挂载 NPC 受到伤害后，获得一段短时的霸体，持续到时间结束后自动移除。
--   1. 霸体由 Magic 承载：8060056 = 弱霸体，8060057 = 强霸体，按质变等级二选一（互斥由配表保证）；
--   2. 持续时间 = 默认值(1 秒) + BUFF 等级 * 放大系数；
--   3. 霸体持续期间再次受击【不会】重复施加，也【不会】刷新结束时间。

function XBuffScript8060055:Ctor()
    -- 霸体 Magic：弱霸体 / 强霸体，由质变等级二选一
    self.weakMagicId = 8060056
    self.strongMagicId = 8060057
    -- 质变等级：BUFF 等级 >= 该值时施加【强霸体】，否则施加【弱霸体】
    self.upgradeLevel = 3 -- ★ 策划待定，先给占位值
    -- 持续时间 = 默认值 + BUFF 等级 * 放大系数
    self.baseDuration = 1.0 -- 默认持续时间（秒）
    self.durationPerLevel = 0.5 -- ★ 放大系数（秒/级），策划待定，先给占位值
    -- 兼容外部挂载时的 Buff 等级传入，初始化时先给默认值
    self.level = 1
    self.hasLevel = false
    -- 当前霸体运行数据
    self.armorMagicId = 0 -- 当前挂在身上的霸体 Magic（0 表示当前没有霸体）
    self.armorEndTime = 0 -- 霸体结束时间（GetFightTime 时间轴）
end

function XBuffScript8060055:Init()
    Base.Init(self)
end

function XBuffScript8060055:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 本地受伤和远端伤害通知均走全局频道，回调内再过滤自身受伤。
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

---@param dt number @ delta time
function XBuffScript8060055:Update(dt)
    Base.Update(self, dt)
    if not self._proxy:CheckNpc(self._uuid) then return end

    -- 等级只查一次（BUFF 等级在生命周期内不变）
    self:EnsureLevel()

    -- 当前没有霸体时不做事
    if self.armorMagicId == 0 then return end

    -- 持续时间结束：移除霸体 Magic
    if self._proxy:GetFightTime() >= self.armorEndTime then
        self:RemoveArmor()
        return
    end

    -- 霸体在持续期间被外部移除（驱散等）：直接结束本次霸体，不补挂也不重新计时；
    -- 之后再次受击时才会重新获得霸体
    if not self._proxy:CheckBuffByKind(self._uuid, self.armorMagicId) then
        self.armorMagicId = 0
        self.armorEndTime = 0
    end
end

-- 由于初始化时拿不到 Buff 等级，延后到 Update / 首次受击时读取一次，并保存到 self.level
function XBuffScript8060055:EnsureLevel()
    if self.hasLevel then return end

    self.hasLevel, self.level = self._proxy:TryQueryBuffLevel(self._uuid, 8060055)
    if not self.hasLevel or not self.level or self.level <= 0 then
        self.level = 1
    end
end

---@param launcherId number @ 伤害发起者的UUID
---@param targetId number @ 伤害目标的UUID（自己）
function XBuffScript8060055:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)
    -- 只处理自己受到伤害
    if targetId ~= self._uuid then return end
    -- 自伤不触发
    if launcherId == self._uuid then return end
    if not self._proxy:CheckNpc(self._uuid) then return end

    -- 霸体持续期间：不重复施加、也不刷新结束时间
    if self.armorMagicId ~= 0 then return end

    self:EnsureLevel()
    self:ApplyArmor()
end

-- 按质变等级施加强/弱霸体 Magic，并记录结束时间
function XBuffScript8060055:ApplyArmor()
    local magicId = self.weakMagicId
    if self.level >= self.upgradeLevel then
        magicId = self.strongMagicId
    end

    -- 两个霸体 Magic 的互斥由配置表保证，脚本不做额外处理
    -- 第四参传 BUFF 等级；若霸体 Magic 不跟随等级，改成固定值（如 1）即可
    self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, self.level, 0, 0)

    self.armorMagicId = magicId
    self.armorEndTime = self._proxy:GetFightTime() + self.baseDuration + self.level * self.durationPerLevel
end

-- 移除当前霸体 Magic 并清空霸体状态
function XBuffScript8060055:RemoveArmor()
    if self.armorMagicId == 0 then return end

    if self._proxy:CheckBuffByKind(self._uuid, self.armorMagicId) then
        self._proxy:RemoveBuff(self._uuid, self.armorMagicId)
    end

    self.armorMagicId = 0
    self.armorEndTime = 0
end

-- 清理残留的霸体 Magic，避免脚本结束后状态残留
function XBuffScript8060055:Terminate()
    Base.Terminate(self)

    -- 对应注销全局伤害事件监听。
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self:RemoveArmor()
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript8060055:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript8060055
