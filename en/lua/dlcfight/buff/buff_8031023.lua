local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031023 : XBuffBase
local XBuffScript8031023 = XDlcScriptManager.RegBuffScript(8031023, "XBuffScript8031023", Base)

local SUMMON_NPC_ID = 8036
-- 固定出生点使用世界坐标，不随 Buff 持有者的位置或朝向变化。
local SUMMON_POSITION = Vector3(49.12, 6.27, 74.35)

function XBuffScript8031023:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 初次添加时召唤，控制权转移不会重复生成。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 子 NPC 从自身 NPC 表装载 8031051；挂到 8031 名下便于控制权与回收同步。
    self._proxy:GenerateNpcForParent(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION, rotation)
end

return XBuffScript8031023
