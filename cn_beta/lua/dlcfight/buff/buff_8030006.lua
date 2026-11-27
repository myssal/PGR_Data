--[[
    脚本说明：
    1. 新工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 新工程目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 新工程效果配置：
       新效果ID：8030006
       Lua脚本ID：8030006
       游戏内效果名：烬火袄现Ⅰ
       效果名称/说明：
       烬火袄现-行为树：BOSS登场后给全部角色挂上信号球消耗识别器
    4. 旧工程复现来源：
       F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    5. 旧工程行为树来源：
       “行为树”工作表中的行为树ID 785335
    6. 对应老工程逻辑：
       旧工程中，效果 785335 不是直接结算伤害，而是作为一个入口行为树，
       当 BOSS 登场时，激活“全体角色信号球识别”链路，随后给全部玩家角色
       挂上效果 785336。也就是：BOSS 登场 -> 触发集体布置 -> 玩家角色开始监听
       自己的信号球消耗状态。
    7. 本脚本职责：
       这是 8030006 的入口逻辑，用于在 Boss 身上挂载后立即遍历当前场上与后台
       的全部玩家角色，并给每个角色施加 8030007。8030007 才是具体负责检测
       “是否消耗了信号球、消耗了多少、对应加成如何触发”的脚本。
    8. 关键语义：
       775335 / 8030006 的本质是“布置触发器”，而不是最终的伤害/弱点结算。
       真正的数值和层数结算，后续由 785336 / 8030007 来承接。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030006 : XFightBase
local XBuffScript8030006 = XDlcScriptManager.RegBuffScript(8030006, "XBuffScript8030006", Base)

function XBuffScript8030006:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 8030006 只是布置监听器入口：把 8030007 挂到所有角色身上。
    -- 这里直接写死 8030007，避免任何中间变量被清空导致 ApplyMagic 收到 0。
    if self._proxy:CheckNpc(self._uuid) then
        for _, playerUUID in ipairs(self._proxy:GetPlayerNpcList(true)) do
            if playerUUID and playerUUID ~= 0 and self._proxy:CheckNpc(playerUUID) then
                self._proxy:ApplyMagic(self._uuid, playerUUID, 8030007, 1)
            end
        end
    end
end

return XBuffScript8030006
