--[[
    【脚本用途】
    获取并保存全部玩家角色，将每个角色的抗性与弱点属性校准为配置的目标值。

    【配置来源】
    1. 新工程效果ID / Lua脚本ID：8030505
    2. 旧工程效果ID：752361
    3. 旧工程行为树ID：7523610
    4. 当前暂时无法取得8030505的正式数值，下面全部沿用8030501的数值作为占位。

    【元素枚举顺序】
    Physical / Element1 / Element2 / Element3 / Element4 / Element5
    对应：物理 / 火 / 冰 / 暗 / 雷 / 空。

    【执行说明】
    1. GetPlayerNpcList(true)会获取场上角色以及编队中的后台角色，并将列表保存到self.targetNpcList。
    2. AddNpcAttribAdditive是增量接口，所以先读取当前属性，再补充“目标值 - 当前值”，保证最终值等于配置值。
    3. 空属性盾开关暂按8030501的值0占位；该开关没有对应的ENpcAttrib，关闭状态无需额外处理。
    4. 取得正式数值后，只需要替换attribValues中的目标值，不需要改动角色获取和执行结构。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030505 : XBuffBase
local XBuffScript8030505 = XDlcScriptManager.RegBuffScript(8030505, "XBuffScript8030505", Base)

---@param proxy XDlcCSharpFuncs
---@param targetUUID number
---@param attribType ENpcAttrib
---@param targetValue number
local function SetNpcAttribToTargetValue(proxy, targetUUID, attribType, targetValue)
    local currentValue = proxy:GetNpcAttribValue(targetUUID, attribType)
    local additiveValue = targetValue - currentValue
    if additiveValue ~= 0 then
        proxy:AddNpcAttribAdditive(targetUUID, attribType, additiveValue, 0)
    end
end

function XBuffScript8030505:Init()
    --初始化
    Base.Init(self)

    ------------配置------------
    --TODO：以下数值临时沿用8030501，取得8030505正式配置后需要整体替换。
    local attribValues = {
        { ENpcAttrib.PhysicalResistanceReductionP, 6000 }, --物理抗性
        { ENpcAttrib.Element1ResistanceReductionP, 2000 }, --火属性抗性
        { ENpcAttrib.Element2ResistanceReductionP, 6000 }, --冰属性抗性
        { ENpcAttrib.Element3ResistanceReductionP, 6000 }, --暗属性抗性
        { ENpcAttrib.Element4ResistanceReductionP, 6000 }, --雷属性抗性
        { ENpcAttrib.Element5ResistanceReductionP, 6000 }, --空属性抗性

        { ENpcAttrib.PhysicalWeaknessP, 0 },     --物理属性弱点
        { ENpcAttrib.Element1WeaknessP, 10000 }, --火属性弱点
        { ENpcAttrib.Element2WeaknessP, 0 },     --冰属性弱点
        { ENpcAttrib.Element3WeaknessP, 0 },     --暗属性弱点
        { ENpcAttrib.Element4WeaknessP, 0 },     --雷属性弱点
        { ENpcAttrib.Element5WeaknessP, 0 },     --空属性弱点
    }

    ------------执行------------
    self.targetNpcList = self._proxy:GetPlayerNpcList(true)

    for _, targetUUID in ipairs(self.targetNpcList or {}) do
        if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
            for _, attribConfig in ipairs(attribValues) do
                SetNpcAttribToTargetValue(self._proxy, targetUUID, attribConfig[1], attribConfig[2])
            end
        end
    end
end

return XBuffScript8030505
