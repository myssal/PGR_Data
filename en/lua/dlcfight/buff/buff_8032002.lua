local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032002 : XBuffBase
local XBuffScript8032002 = XDlcScriptManager.RegBuffScript(8032002, "XBuffScript8032002", Base)

local MISSILE_ID = 8032041
-- PosToPos 只使用发射配置的角度修正；8032001 已在新发射编辑器中保存。
local LAUNCH_ID = 8032002
local ORIGIN = Vector3(53.59011, 16.2732, 48.14848) -- 起始坐标；修改后十个发射点一起移动。

-- 相对起点的世界坐标偏移；按需求修改这十个位置。
local OFFSETS = {
    Vector3(-4, 10, -1),
    Vector3(-2, 10, -1),
    Vector3(0, 10, -1),
    Vector3(2, 10, -1),
    Vector3(4, 10, -1),
    Vector3(-4, 10, 1),
    Vector3(-2, 10, 1),
    Vector3(0, 10, 1),
    Vector3(2, 10, 1),
    Vector3(4, 10, 1),
}

function XBuffScript8032002:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加 Buff 时发射，控制权切换不重复发射。
    if isGainControl or not self._proxy:CheckNpc(self._uuid)
            or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    for index, offset in ipairs(OFFSETS) do
        local spawnPos = Vector3(ORIGIN.x + offset.x, ORIGIN.y + offset.y, ORIGIN.z + offset.z)
        -- 目标位于出生点正下方，线性子弹沿世界 -Y 方向飞行。
        local aimPos = Vector3(spawnPos.x, spawnPos.y - 1, spawnPos.z)
        local success = self._proxy:LaunchMissileFromPosToPos(
                self._uuid, LAUNCH_ID, MISSILE_ID, spawnPos, aimPos, 1)
        if not success then
            print(string.format("[Buff_8032002] Failed to launch missile %d at offset %d", MISSILE_ID, index))
        end
    end
end

return XBuffScript8032002
