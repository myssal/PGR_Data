--[[
    【脚本用途】
    本脚本用于将老工程效果 199974 的行为树逻辑迁移到新工程。
    效果 8030500 挂在角色身上后，为当前所有角色添加“索敌无视几何范围”标记。

    【新工程配置】
    1. 新工程目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015 - 副本 (2).xlsm
    2. 新工程效果ID：8030500
    3. Lua脚本ID：8030500
    4. 脚本目标：当前持有8030500的角色自身

    【旧工程来源】
    1. 旧工程效果表：
       F:\kuro-7.0\Doc\ToolTable\x效果A.xlsm
    2. 旧工程效果ID：199974
    3. 旧工程行为树ID：1999740
    4. 旧工程效果说明：给角色加上永久无视距离索敌特判

    【执行规则】
    角色获得8030500后，记录当前所有角色。
    为记录到的每个角色添加 ENpcFlag.IgnoreSearchGeometryRange。
    NPC Flag 使用引用计数，因此每个脚本实例只添加一次，并在脚本结束时对应移除一次。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030500 : XBuffBase
local XBuffScript8030500 = XDlcScriptManager.RegBuffScript(8030500, "XBuffScript8030500", Base)

function XBuffScript8030500:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self.targetNpcFlag = ENpcFlag.IgnoreSearchGeometryRange
    self.targetNpcList = self._proxy:GetPlayerNpcList(true)
    self.flaggedNpcList = {}

    -- 控制权接管时Npc Flag已经随Npc状态同步，只恢复目标记录，避免重复增加引用计数。
    for _, targetUuid in ipairs(self.targetNpcList or {}) do
        if targetUuid and targetUuid ~= 0 and self._proxy:CheckNpc(targetUuid) then
            if not isGainControl then
                self._proxy:AddNpcFlag(targetUuid, self.targetNpcFlag)
            end
            table.insert(self.flaggedNpcList, targetUuid)
        end
    end
end

function XBuffScript8030500:Terminate()
    for _, targetUuid in ipairs(self.flaggedNpcList or {}) do
        self._proxy:RemoveNpcFlag(targetUuid, self.targetNpcFlag)
    end

    Base.Terminate(self)
end

return XBuffScript8030500
