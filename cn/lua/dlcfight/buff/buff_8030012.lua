--[[
    【脚本用途】
    本脚本用于在新工程中，以Lua复刻旧工程“除冰外其他弱点减少”的效果。

    【新工程配置】
    1. 工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 效果ID：
       8030012
    4. Lua脚本ID：
       8030012
    5. 游戏内效果名：
       行为树：除冰外其他弱点减少

    【旧工程来源】
    1. 工程路径：
       F:\kuro-7.0\Doc\ToolTable
    2. 来源表格：
       F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    3. 旧效果ID：
       786003
    4. 旧效果说明：
       行为树：除冰外其他弱点减少
    5. 实际执行的旧行为树ID：
       7860030
]]
local Base = require("Buff/BuffBase/XBuffBase")
---@class XBuffScript8030012 : XFightBase
local XBuffScript8030012 = XDlcScriptManager.RegBuffScript(8030012, "XBuffScript8030012", Base)

function XBuffScript8030012:ScriptInit(isGainControl)
    -- 7860030带0后缀，表示旧行为树只在首次载入时运行一次。
    if self._hasRunOnce then return end
    self._hasRunOnce = true
    Base.ScriptInit(self, isGainControl)
    -- 只有Boss宿主才执行旧行为树的后续弱点处理。
    if self._proxy:GetNpcKind(self._uuid) ~= ENpcKind.BossMonster then return end
    -- 786018（冰弱点减少）被排除，其余旧Buff替换为8030025～8030036。
    local magicIds = {8030025, 8030026, 8030028, 8030029, 8030030, 8030031,
        8030032, 8030033, 8030034, 8030035, 8030036}
    -- 对应旧行为树中的“平行”节点，逐个给Boss施加弱点Buff。
    for _, magicId in ipairs(magicIds) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end
return XBuffScript8030012
