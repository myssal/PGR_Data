--v1
local Base = require("Buff/BuffBase/XBuffBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

---@class XBuffScript8060047 : XBuffBase
local XBuffScript8060047 = XDlcScriptManager.RegBuffScript(8060047, "XBuffScript8060047", Base)
--效果说明：周期性触发一次性免死魔法（magicId=8060048），周期按 BUFF 等级查 intervalList（秒）

function XBuffScript8060047:Ctor()
    self.magicId = 8060048 -- 由外部提供的免伤 Magic
    self.buffTemplateId = 8060047 -- 本 BUFF 的模板 ID（用于查询等级）
    self.level = 1
    self.hasLevel=false
    -- 各等级冷却时间（秒），30 级（与 DlcRelinkFactor 10030 / d单位B003 效果表一致）
    self.intervalList = {305,290,275,260,245,230,220,210,200,190,180,175,170,165,165,161,157,153,149,145,143,141,139,137,135,133,131,129,127,125}
    self.interval = self.intervalList[1] -- 会在首帧根据等级重新取值
    self.nextTriggerTime = 0
    self.armed = false      -- 是否处于可消费的一次性免死许可
end

function XBuffScript8060047:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 尝试读取自身 BUFF 等级

end

---@param dt number @ delta time
function XBuffScript8060047:Update(dt)
    Base.Update(self, dt)
    if not self._proxy:CheckNpc(self._uuid) then return end
    --初始化等级，在Init无法获取等级
    if self.hasLevel==false then
    self.hasLevel, self.lvl = self._proxy:TryQueryBuffLevel(self._uuid, 8060047)
    if self.hasLevel and self.lvl and self.lvl > 0 then self.level = self.lvl end
    -- 计算周期并设置下次触发时间
    self.interval = self.intervalList[self.level] or self.intervalList[#self.intervalList]
    end

    local now = self._proxy:GetFightTime(self._uuid)
    if now >= self.nextTriggerTime then
        -- 仅在尚未持有许可时生成一次性免死许可，避免重复无缝衔接
        if not self.armed then
            self.armed = true
            -- 不在此处开启冷却，冷却应在免死被消费后开始，防止无缝连续触发
        end
    end
end

-- 注册事件: 监听自身的伤害计算前事件以便在即将致死时消费许可
function XBuffScript8060047:InitEventCallBackRegister()
    -- 按目标注册，使用 AfterDamageCalc 以便直接修改最终伤害
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
end

-- 在 ChangeDamageBeforeCalc 中判断并消费免死许可（可修改伤害）
-- 在 AfterDamageCalc 中判断并消费免死许可（直接写回最终伤害）
function XBuffScript8060047:AfterDamageCalc(eventArgs)
    -- 仅处理以自身为受击目标的事件
    if eventArgs.Target ~= self._uuid then return end
    if not self.armed then return end
    -- 忽略自伤
    if eventArgs.Launcher == self._uuid then return end

    -- 获取当前生命值与护盾总值之和，后续致死判断和伤害修正均使用该值。
    local curHp = self._proxy:GetNpcAttribValueOptimise(self._uuid, 0) + self._proxy:GetNpcProtector(self._uuid)
    if curHp < 1 then self.armed = false return end

    -- 本项目中敌人造成的伤害为物理伤害，使用 PhysicalDamage 来判断是否致死
    local phys = eventArgs.PhysicalDamage or 0
    if phys >= curHp then
        -- 挂载免伤Magic，将本次物理伤害限制为生命与护盾总值减1。
        local newPhys = math.max(0, curHp - 1)
        self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, newPhys, eventArgs.ElementDamage or 0, eventArgs.FinalHackDamage or 0)
        self.armed = false
        -- 在消费免死许可后开始冷却计时
        self.nextTriggerTime = self._proxy:GetFightTime(self._uuid) + self.interval
        self._proxy:ApplyMagic(self._uuid, self._uuid, self.magicId)
    end
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript8060047:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript8060047:Terminate()
    Base.Terminate(self)
    -- 注销事件监听
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
    self.armed = false
end

return XBuffScript8060047
