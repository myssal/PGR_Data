--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500609 : XBuffBase
local XBuffScript8500609 = XDlcScriptManager.RegBuffScript(8500609, "XBuffScript8500609", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 8500609：进入时将自身生命上限设为1万、当前生命补满、韧性上限和当前韧性设为25、攻击力设为1。
-- 使用固定加成补差值；沿用原属性调整生命周期，移除本Buff不自动恢复原值。
local TARGET_LIFE = 10000
local TARGET_ATTACK = 1
-- 属性86：韧性值（固定值，不是百分比）。
local TARGET_BREAK_GAUGE = 25

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript8500609:Init()
    Base.Init(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local lifeMax = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    local lifeMaxDelta = TARGET_LIFE - lifeMax
    if lifeMaxDelta ~= 0 then
        self._proxy:AddNpcAttribAdditive(self._uuid, ENpcAttrib.Life, lifeMaxDelta, 0)
    end

    -- 改上限不会自动钳制当前生命；正负差值都处理，确保当前生命精确为1万。
    local currentLife = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life)
    local lifeDelta = TARGET_LIFE - currentLife
    if lifeDelta ~= 0 then
        self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.Life, lifeDelta, 0)
    end

    -- 韧性是上限属性与当前能量两部分；先设上限，再将当前韧性设为25。
    local breakGaugeMax = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.BreakGauge)
    local breakGaugeMaxDelta = TARGET_BREAK_GAUGE - breakGaugeMax
    if breakGaugeMaxDelta ~= 0 then
        self._proxy:AddNpcAttribAdditive(self._uuid, ENpcAttrib.BreakGauge, breakGaugeMaxDelta, 0)
    end

    local currentBreakGauge = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.BreakGauge)
    local breakGaugeDelta = TARGET_BREAK_GAUGE - currentBreakGauge
    if breakGaugeDelta ~= 0 then
        self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.BreakGauge, breakGaugeDelta, 0)
    end

    local currentAttack = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Attack)
    local attackDelta = TARGET_ATTACK - currentAttack
    if attackDelta ~= 0 then
        self._proxy:AddNpcAttribAdditive(self._uuid, ENpcAttrib.Attack, attackDelta, 0)
    end
end

return XBuffScript8500609
