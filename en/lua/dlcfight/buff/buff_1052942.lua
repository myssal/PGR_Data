local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052942 : XBuffBase
local XBuffScript1052942 = XDlcScriptManager.RegBuffScript(1052942, "XBuffScript1052942", Base)

local DamageBonusMagicId = 1052943
-- 剑盾 105231 的两段，以及盾斧 105273 的各段破韧追击伤害。
local PursuitDamageMagics = { [1052020] = true, [1052018] = true, [1052019] = true }

function XBuffScript1052942:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

function XBuffScript1052942:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if not eventArgs or eventArgs.Launcher ~= self._uuid or not PursuitDamageMagics[eventArgs.Id] then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local level = self._proxy:GetBuffLevel() or 0
    if not template or template.Id ~= 1052 or level < 1 then
        return
    end
    -- 修改当前伤害上下文；每段伤害均享受加成，不添加全局属性 Buff。
    self._proxy:ApplyMagic(self._uuid, self._uuid, DamageBonusMagicId,
        math.min(level, 5), eventArgs.ContextId, 1)
end

return XBuffScript1052942
