--[[
    【脚本用途】
    本脚本用于在新工程中，以Lua复刻旧工程“除物理外其他弱点减少”的效果。

    【新工程配置】
    1. 工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 效果ID：
       8030010
    4. Lua脚本ID：
       8030010
    5. 游戏内效果名：
       唯兵见骸

    【旧工程来源】
    1. 工程路径：
       F:\kuro-7.0\Doc\ToolTable
    2. 来源表格：
       F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    3. 旧效果ID：
       786001
    4. 旧效果说明：
       行为树：除物理外其他弱点减少
    5. 实际执行的旧行为树ID：
       7860010
]]
local Base = require("Buff/BuffBase/XBuffBase")
---@class XBuffScript8030010 : XFightBase
local XBuffScript8030010 = XDlcScriptManager.RegBuffScript(8030010, "XBuffScript8030010", Base)

function XBuffScript8030010:ScriptInit(isGainControl)
    -- 7860010带0后缀，表示旧行为树只在首次载入时运行一次。
    -- 新Lua显式增加执行标记，防止同一脚本实例重复添加整组弱点Buff。
    if self._hasRunOnce then return end
    self._hasRunOnce = true
    Base.ScriptInit(self, isGainControl)
    -- 旧行为树中的“比较NPC类型是否为Boss”节点。
    if self._proxy:GetNpcKind(self._uuid) ~= ENpcKind.BossMonster then return end
    -- 786016（物理弱点减少）被排除，其余旧Buff替换为8030026～8030036。
    local magicIds = {8030026, 8030027, 8030028, 8030029, 8030030, 8030031,
        8030032, 8030033, 8030034, 8030035, 8030036}
    -- 旧行为树的多个Magic节点属于并行分支，Lua中逐个施加。
    for _, magicId in ipairs(magicIds) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end
return XBuffScript8030010
