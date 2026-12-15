--v1
-- @resource-collect magic 7100826 1
-- 只由7100823挂载，主Magic加生命上限，脚本在入表时挂闪避上限Buff。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100821 : XBuffBase
local XBuffScript7100821 = XDlcScriptManager.RegBuffScript(7100821, "XBuffScript7100821", Base)

function XBuffScript7100821:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

function XBuffScript7100821:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or buffId ~= 7100823 or buffUUID ~= self._buffUUID then
        return
    end

    -- 此时父Buff已入表并激活，同一次添加立即挂上闪避加成。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100826, 1)
end

function XBuffScript7100821:Terminate()
    -- 同标签会批量清理，这里兼顾单独移除7100823的情况。
    if self._proxy:CheckActorExist(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, 7100826)
    end
    Base.Terminate(self)
end

return XBuffScript7100821
