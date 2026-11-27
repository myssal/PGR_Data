--[[
    【脚本用途】
    获取并保存全部玩家角色，将每个角色的属性校准为旧行为树7523570配置的目标值。

    【配置来源】
    1. 新工程效果ID / Lua脚本ID：8030501
    2. 旧工程效果ID：752357
    3. 旧工程行为树ID：7523570
    4. 旧行为树中的752356xx是关卡变量编号，不是新工程属性枚举，因此不能继续使用SetLevelMemoryInt。

    【元素枚举顺序】
    Physical / Element1 / Element2 / Element3 / Element4 / Element5
    对应：物理 / 火 / 冰 / 暗 / 雷 / 空。

    【执行说明】
    1. GetPlayerNpcList(true)会获取场上角色以及编队中的后台角色，并将列表保存到self.targetNpcList。
    2. AddNpcAttribAdditive是增量接口，所以先读取当前属性，再补充“目标值 - 当前值”，保证最终值等于配置值。
    3. 旧配置中的空属性盾开关为0，表示关闭；该开关没有对应的ENpcAttrib，关闭状态无需额外处理。
    4. 本脚本只在Buff初始化时执行一次，不持续覆盖角色后续发生的属性变化。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030501 : XBuffBase
local XBuffScript8030501 = XDlcScriptManager.RegBuffScript(8030501, "XBuffScript8030501", Base)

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

function XBuffScript8030501:Init()
    --初始化
    Base.Init(self)

    ------------配置------------
    local attribValues = {
        --抗性：旧行为树描述为“设置抗性”，在新工程中对应ResistanceReductionP属性组。
        { ENpcAttrib.PhysicalResistanceReductionP, 6000 }, --物理抗性
        { ENpcAttrib.Element1ResistanceReductionP, 2000 }, --火属性抗性
        { ENpcAttrib.Element2ResistanceReductionP, 6000 }, --冰属性抗性
        { ENpcAttrib.Element3ResistanceReductionP, 6000 }, --暗属性抗性
        { ENpcAttrib.Element4ResistanceReductionP, 6000 }, --雷属性抗性
        { ENpcAttrib.Element5ResistanceReductionP, 6000 }, --空属性抗性

        --弱点：数值单位为万分比，10000表示100%。
        { ENpcAttrib.PhysicalWeaknessP, 0 },     --物理属性弱点
        { ENpcAttrib.Element1WeaknessP, 10000 }, --火属性弱点
        { ENpcAttrib.Element2WeaknessP, 0 },     --冰属性弱点
        { ENpcAttrib.Element3WeaknessP, 0 },     --暗属性弱点
        { ENpcAttrib.Element4WeaknessP, 0 },     --雷属性弱点
        { ENpcAttrib.Element5WeaknessP, 0 },     --空属性弱点
    }

    ------------执行------------
    --true表示同时获取当前出场角色与编队后台角色，并保存列表供本次初始化使用。
    self.targetNpcList = self._proxy:GetPlayerNpcList(true)

    for _, targetUUID in ipairs(self.targetNpcList or {}) do
        --过滤空UUID和已经不存在的角色，避免属性接口接收到无效目标。
        if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
            for _, attribConfig in ipairs(attribValues) do
                SetNpcAttribToTargetValue(self._proxy, targetUUID, attribConfig[1], attribConfig[2])
            end
        end
    end
end

return XBuffScript8030501
