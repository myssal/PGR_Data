--[[
    脚本说明：
    1. 新工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 新工程目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G1015副本2
    3. 新工程效果配置：
       新效果ID：8030054
       Lua脚本ID：8030054
       脚本作用：周期性为场上角色补充8030055，并为破甲角色额外添加8030057
    4. 旧工程来源：
       老工程行为树：1059320
       老工程效果表：F:\kuro-7.0\Doc\ToolTable\x效果A089.xlsm
    5. 旧行为树逻辑：
       - 获取并记录玩家场上的角色列表
       - 进入无限循环，每1秒执行一次
    - 按新工程配置为记录到的每个角色添加Buff 8030055
    - 读取角色兵种，符合条件时额外添加Buff 8030057
       - 读取角色Npc表Type字段
       - Type为8时，说明角色属于破甲兵种，额外添加8030057

    【兵种判断说明】
    新工程Npc配置表：
    F:\kuro-7.0\Product\Language\TW\Share\Fight\Npc\Npc\Npc.tab
    兵种字段：Type列，也就是E列
    Type = 8：破甲
    Lua通过GetNpcTemplate获取已经加载的Npc模板，不直接读取Npc.tab文件。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030054 : XBuffBase
local XBuffScript8030054 = XDlcScriptManager.RegBuffScript(8030054, "XBuffScript8030054", Base)

function XBuffScript8030054:Init()
    --初始化
    Base.Init(self)
    ------------配置------------
    self.normalBuffId = 8030055
    self.breakArmorBuffId = 8030057
    self.breakArmorType = 8
    self.triggerInterval = 1
    ------------执行------------
    --行为树1059320只记录初始化时获取到的玩家角色列表。
    --列表中的角色即使死亡，后续复活后仍可在下一轮重新补挂Buff。
    self.targetNpcList = self._proxy:GetPlayerNpcList(true)
    self.triggerTimer = self._proxy:GetNpcTime(self._uuid) + self.triggerInterval
end

---@param dt number @ delta time
function XBuffScript8030054:Update(dt)
    --每帧执行
    Base.Update(self, dt)
    ------------执行------------
    --未到下一次触发时间时，不执行补Buff逻辑。
    if self._proxy:GetNpcTime(self._uuid) < self.triggerTimer then
        return
    end

    --行为树中的无限循环节点每1秒执行一次。
    --等待时间放在本轮所有角色的Buff添加逻辑之后。
    for _, targetUUID in ipairs(self.targetNpcList) do
        --角色已经不存在时跳过，避免对无效UUID执行加Buff。
        if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
            --角色死亡时本轮不添加；角色复活后，下一轮会再次补挂Buff。
            if not self._proxy:IsNpcDead(targetUUID) then
                --对应行为树中为场上角色添加基础效果的Magic节点。
                self._proxy:ApplyMagic(self._uuid, targetUUID, self.normalBuffId, 1)

                --读取Npc模板中的Type字段。
                --Type字段对应Npc.tab的E列，Type=8表示破甲兵种。
                local template = self._proxy:GetNpcTemplate(targetUUID)
                if template and template.Type == self.breakArmorType then
                    --只有破甲角色才额外添加8030057。
                    self._proxy:ApplyMagic(self._uuid, targetUUID, self.breakArmorBuffId, 1)
                end
            end
        end
    end

    --本轮角色处理完成后，等待1秒再执行下一轮。
    self.triggerTimer = self._proxy:GetNpcTime(self._uuid) + self.triggerInterval
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript8030054:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript8030054:Terminate()
    Base.Terminate(self)
end

return XBuffScript8030054
