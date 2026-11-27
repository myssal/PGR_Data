local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031026 : XBuffBase
local XBuffScript8031026 = XDlcScriptManager.RegBuffScript(8031026, "XBuffScript8031026", Base)

function XBuffScript8031026:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在 Buff 初次生效时切锁；控制权转移不重复向所有玩家广播。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 所有 NPC 都能使用此 Buff；默认锁定部位 0，8031 沿用原有的 HitCase 部位。
    local partId = 0
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if template and template.Id == 8031 then
        partId = 8031001
    end

    -- 传入 Buff 持有者的实例 UUID，而不是单位模板 ID。
    self._proxy:SetAllPlayerForceLockToPart(self._uuid, partId)
end

return XBuffScript8031026
