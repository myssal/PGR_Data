local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052954 : XBuffBase
local XBuffScript1052954 = XDlcScriptManager.RegBuffScript(1052954, "XBuffScript1052954", Base)

local MeteorSummonedEvent = 1052954 -- Char_1052每颗10523209生成成功后发送。
local StrongAttackBuffId = 1052254
local StrongAttackBaseDuration = 3.5 -- 与BuffA010中1052254的Duration一致。
local SecondsPerLevel = { 1, 1.5, 2, 3, 4 }

function XBuffScript1052954:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterLuaEvent(MeteorSummonedEvent)
end

function XBuffScript1052954:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType ~= MeteorSummonedEvent or not eventArgs
        or eventArgs.LauncherUUID ~= self._uuid then
        return
    end
    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then return end
    local duration = SecondsPerLevel[math.min(level, 5)]
    if not self._proxy:CheckBuffByKind(self._uuid, StrongAttackBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, StrongAttackBuffId, 1)
        duration = duration - StrongAttackBaseDuration
    end
    self._proxy:ChangeBuffTimeByTemplateId(StrongAttackBuffId, duration,
        EBuffModifyType.Value, EBuffValueRefType.BornTime)
end

return XBuffScript1052954
