local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031058 : XBuffBase
local XBuffScript8031058 = XDlcScriptManager.RegBuffScript(8031058, "XBuffScript8031058", Base)

local TARGET_NPC_ID = 8038

function XBuffScript8031058:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时清除 8038，控制权转移不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- GetNpcList 返回当前关卡的快照；逐一移除所有匹配的 NPC。
    local destroySelf = false
    for _, npcUUID in ipairs(self._proxy:GetNpcList() or {}) do
        if self._proxy:CheckNpc(npcUUID) then
            local template = self._proxy:GetNpcTemplate(npcUUID)
            if template and template.Id == TARGET_NPC_ID then
                if npcUUID == self._uuid then
                    destroySelf = true
                else
                    self._proxy:DestroyNpc(npcUUID)
                end
            end
        end
    end

    -- 如果持有者也是 8038，最后再销毁，避免提前终止当前脚本。
    if destroySelf and self._proxy:CheckNpc(self._uuid) then
        self._proxy:DestroyNpc(self._uuid)
    end
end

return XBuffScript8031058
