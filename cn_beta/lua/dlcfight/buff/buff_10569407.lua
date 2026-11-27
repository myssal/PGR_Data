local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569407 : XBuffBase
local XBuffScript10569407 = XDlcScriptManager.RegBuffScript(10569407, "XBuffScript10569407", Base)

local CharacterId = 1056
local CoreTalentBuff = 10569407
local DamageTalentBuff = 10569408
local BackwardIaidoDamageMagic = 10569507
local BackwardIaidoDamageSourceMagics = {
    [10562501] = true,
    [10562601] = true,
}

function XBuffScript10569407:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript10569407:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

-- Backward Iaido damage branch: modify only the two confirmed 1056 damage contexts.
function XBuffScript10569407:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or not self:IsCharacter1056() or eventArgs.Launcher ~= self._uuid
        or not BackwardIaidoDamageSourceMagics[eventArgs.Id] then
        return
    end

    local damageLevel = self:GetTalentLevel(DamageTalentBuff)
    if damageLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BackwardIaidoDamageMagic, damageLevel, eventArgs.ContextId, 1)
    end
end

-- Read synced LV6 talent Buff levels; the core level belongs to this script instance.
function XBuffScript10569407:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569407:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569407
