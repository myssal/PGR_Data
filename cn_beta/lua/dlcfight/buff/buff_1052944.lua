local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052944 : XBuffBase
local XBuffScript1052944 = XDlcScriptManager.RegBuffScript(1052944, "XBuffScript1052944", Base)

local PursuitActions = { [1052031] = true, [1052073] = true }
local AttackBuffId = 1052945
local DefenseBuffId = 1052946

function XBuffScript1052944:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript1052944:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not PursuitActions[skillActionId] then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local level = self._proxy:GetBuffLevel() or 0
    if not template or template.Id ~= 1052 or level < 1 then
        return
    end
    level = math.min(level, 5)
    -- 等级决定每层比例，效果 Buff 的 Limit=5 控制层数上限。
    self._proxy:ApplyMagic(self._uuid, self._uuid, AttackBuffId, level)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DefenseBuffId, level)
end

function XBuffScript1052944:Terminate()
    -- 移除天赋时一并撤销已累计的属性。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, AttackBuffId, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DefenseBuffId, 0)
    Base.Terminate(self)
end

return XBuffScript1052944
