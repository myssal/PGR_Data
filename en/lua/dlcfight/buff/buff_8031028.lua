local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031028 : XBuffBase
local XBuffScript8031028 = XDlcScriptManager.RegBuffScript(8031028, "XBuffScript8031028", Base)

local SUMMON_NPC_ID = 8038

-- Fixed world position; it does not depend on the Buff owner's transform.
local SUMMON_POSITION = Vector3(49.12, 7, 74.35)

function XBuffScript8031028:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- Summon only when the Buff is first applied, not on control transfer.
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- Parent to the Buff owner and inherit its camp/rotation; position stays fixed.
    self._proxy:GenerateNpcForParent(self._uuid, SUMMON_NPC_ID, camp, SUMMON_POSITION, rotation)
end

return XBuffScript8031028
