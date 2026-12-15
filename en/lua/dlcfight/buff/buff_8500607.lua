local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8500607 : XBuffBase
local XBuffScript8500607 = XDlcScriptManager.RegBuffScript(8500607, "XBuffScript8500607", Base)

--[[
    Buff 8500607：怪物数值调整。

    用途：
    1. 本 Buff 对自身使用。
    2. 先把生命上限调整为 100000。
    3. 再把当前生命回复到 100000。
    4. 最后把攻击力调整为 10。

    属性枚举参考：
    - ENpcAttrib.Life   = Npc属性枚举.tab 中的 Life / 生命
    - ENpcAttrib.Attack = Npc属性枚举.tab 中的 Attack / 攻击

    实现方式：
    - 生命上限、攻击力使用 AddNpcAttribAdditive 补差值，
      即“目标值 - 当前值”，最终把属性校准到目标值。
    - 当前生命在生命上限调整后重新读取，再用 ChangeAttribValue 回血到目标值。
]]

local TARGET_LIFE = 100000
local TARGET_ATTACK = 10

---@param proxy XDlcCSharpFuncs
---@param targetUUID number
---@param attribType ENpcAttrib
---@param targetValue number
local function SetNpcAttribMaxToTargetValue(proxy, targetUUID, attribType, targetValue)
    local currentMaxValue = proxy:GetNpcAttribMaxValue(targetUUID, attribType) or 0
    local additiveValue = targetValue - currentMaxValue
    if additiveValue ~= 0 then
        proxy:AddNpcAttribAdditive(targetUUID, attribType, additiveValue, 0)
    end
end

---@param proxy XDlcCSharpFuncs
---@param targetUUID number
---@param attribType ENpcAttrib
---@param targetValue number
local function SetNpcAttribValueToTargetValue(proxy, targetUUID, attribType, targetValue)
    local currentValue = proxy:GetNpcAttribValue(targetUUID, attribType) or 0
    local additiveValue = targetValue - currentValue
    if additiveValue ~= 0 then
        proxy:AddNpcAttribAdditive(targetUUID, attribType, additiveValue, 0)
    end
end

---@param proxy XDlcCSharpFuncs
---@param targetUUID number
---@param targetValue number
local function RecoverNpcLifeToTargetValue(proxy, targetUUID, targetValue)
    local currentLife = proxy:GetNpcAttribValue(targetUUID, ENpcAttrib.Life) or 0
    local recoverValue = targetValue - currentLife
    if recoverValue > 0 then
        proxy:ChangeAttribValue(targetUUID, ENpcAttrib.Life, recoverValue, 0)
    end
end

function XBuffScript8500607:Init()
    Base.Init(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- ① 先把生命上限调整为 100000。
    SetNpcAttribMaxToTargetValue(self._proxy, self._uuid, ENpcAttrib.Life, TARGET_LIFE)

    -- ② 生命上限调整后，再把当前生命回复到 100000。
    RecoverNpcLifeToTargetValue(self._proxy, self._uuid, TARGET_LIFE)

    -- ③ 最后把攻击力调整为 10。
    SetNpcAttribValueToTargetValue(self._proxy, self._uuid, ENpcAttrib.Attack, TARGET_ATTACK)
end

return XBuffScript8500607
