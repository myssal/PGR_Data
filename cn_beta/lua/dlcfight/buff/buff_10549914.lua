local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549914 : XBuffBase
local XBuffScript10549914 = XDlcScriptManager.RegBuffScript(10549914, "XBuffScript10549914", Base)
local Skill2Actions = { [1054044] = true }
local TeamPartBonusId = 10549954

function XBuffScript10549914:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

function XBuffScript10549914:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if launcherId ~= self._uuid or not Skill2Actions[actionId] or not template or template.Id ~= 1054 or
        self._proxy:IsNpcDead(self._uuid) or (self._proxy:GetBuffLevel() or 0) <= 0 then return end
    -- 收益跟随独立10秒Buff，重复释放刷新，不与有盾部位加成互相覆盖。
    for _, teammate in ipairs(self._proxy:GetPlayerNpcList(true)) do
        if self._proxy:CheckNpc(teammate) and not self._proxy:IsNpcDead(teammate) and
            self._proxy:CompareNpcCamp(self._uuid, teammate) then
            self._proxy:ApplyMagic(self._uuid, teammate, TeamPartBonusId, 1)
        end
    end
end

return XBuffScript10549914