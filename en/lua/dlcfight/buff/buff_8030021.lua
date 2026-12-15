--[[
    【脚本用途】
    本脚本用于在新工程中，以Lua复刻旧工程“除熠光外其他弱点减少”的效果。
    【新工程配置】
    1. 工程路径：F:\kuro-7.0\Doc\ToolTable3D
    2. 目标表格：F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 效果ID：8030021；Lua脚本ID：8030021
    4. 游戏内效果名：行为树：除熠光外其他弱点减少
    【旧工程来源】
    1. 工程路径：F:\kuro-7.0\Doc\ToolTable
    2. 来源表格：F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    3. 旧效果ID：786012；旧效果说明：行为树：除熠光外其他弱点减少
    4. 实际执行的旧行为树ID：7860120
]]
local Base = require("Buff/BuffBase/XBuffBase")
---@class XBuffScript8030021 : XFightBase
local XBuffScript8030021 = XDlcScriptManager.RegBuffScript(8030021, "XBuffScript8030021", Base)
function XBuffScript8030021:ScriptInit(isGainControl)
    -- 带0后缀表示旧行为树只运行一次，新Lua显式保留该规则。
    if self._hasRunOnce then return end
    self._hasRunOnce = true
    Base.ScriptInit(self, isGainControl)
    -- 旧行为树只有在宿主为Boss时才继续执行。
    if self._proxy:GetNpcKind(self._uuid) ~= ENpcKind.BossMonster then return end
    -- 786027（熠光弱点减少）未在7860120中执行；786028（熠光弱点增加）被旧树引用。
    -- 因此旧Buff 786016～786026替换为8030025～8030035，并额外执行8030037。
    local magicIds = {8030025, 8030026, 8030027, 8030028, 8030029, 8030030, 8030031,
        8030032, 8030033, 8030034, 8030035, 8030037}
    -- 对应旧行为树的并行Magic节点，逐个给Boss施加弱点Buff。
    for _, magicId in ipairs(magicIds) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end
return XBuffScript8030021
