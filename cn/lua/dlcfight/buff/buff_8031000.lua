local Base = require("Common/XFightBase")

---@class XBuffScript8031000 : XFightBase
local XBuffScript8031000 = XDlcScriptManager.RegBuffScript(8031000, "XBuffScript8031000", Base)

---效果说明：添加 Buff 后，根据目标 NPC 单位 ID 和 Buff 等级释放对应技能。
---技能 ID 规则：前四位为目标 NPC 单位 ID，后三位为 Buff 等级。
function XBuffScript8031000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template then
        return
    end

    local hasBuffLevel, buffLevel = self._proxy:TryQueryBuffLevel(self._uuid, 8031000)
    if not hasBuffLevel then
        return
    end

    buffLevel = math.floor(buffLevel)
    if buffLevel <= 0 or buffLevel > 999 then
        return
    end

    local skillId = template.Id * 1000 + buffLevel
    self._proxy:CastAction(self._uuid, skillId)
end

---@param dt number
function XBuffScript8031000:Update(dt)
    Base.Update(self, dt)
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript8031000:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript8031000:Terminate()
    Base.Terminate(self)
end

return XBuffScript8031000
