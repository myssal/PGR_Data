local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031024 : XBuffBase
local XBuffScript8031024 = XDlcScriptManager.RegBuffScript(8031024, "XBuffScript8031024", Base)

local SUMMON_NPC_ID = 8037

-- 固定出生点使用世界坐标，不随 Buff 持有者的位置或朝向变化。
local SUMMON_POSITION = Vector3(49.12, 6.27, 74.35)

function XBuffScript8031024:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 初次添加时召唤，控制权转移不会重复生成。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- 8037 挂到 Buff 持有者名下，继承阵营和朝向，方便控制权与回收同步。
    self._proxy:GenerateNpcForParent(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION, rotation)
end

return XBuffScript8031024
