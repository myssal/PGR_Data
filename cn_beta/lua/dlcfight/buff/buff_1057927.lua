local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1057927 : XBuffBase
local XBuffScript1057927 = XDlcScriptManager.RegBuffScript(1057927, "XBuffScript1057927", Base)

function XBuffScript1057927:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

function XBuffScript1057927:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if not eventArgs or eventArgs.Launcher ~= self._uuid then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1057 then return end
    local target = eventArgs.Target
    if not target or target == 0 or not self._proxy:CheckNpc(target)
        or self._proxy:CompareNpcCamp(self._uuid, target) then return end
    local kind = self._proxy:GetNpcKind(target)
    if kind ~= ENpcKind.NormalMonster and kind ~= ENpcKind.EliteMonster
        and kind ~= ENpcKind.BossMonster then return end
    if not self._proxy:GetNpcInBrokenState(target) then return end
    local level = math.min(self._proxy:GetBuffLevel() or 0, 5)
    if level > 0 then
        -- 仅修改本次伤害上下文，不给自身添加会影响其他目标的常驻增伤。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057928, level, eventArgs.ContextId, 1)
    end
end

return XBuffScript1057927
