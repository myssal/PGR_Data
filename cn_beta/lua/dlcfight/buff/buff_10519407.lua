local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10519407 : XBuffBase
local XBuffScript10519407 = XDlcScriptManager.RegBuffScript(10519407, "XBuffScript10519407", Base)

local CharacterId = 1051
local CoreTalentBuff = 10519407
local DamageTalentBuff = 10519408
local BackwardIaidoDamageMagic = 10519507
local BackwardIaidoDamageSourceMagics = {
    [10512601] = true,
}

function XBuffScript10519407:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript10519407:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

-- 后合伤害分支：仅修改后合与回位后合的伤害上下文。
function XBuffScript10519407:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or not self:IsCharacter1051() or eventArgs.Launcher ~= self._uuid or not BackwardIaidoDamageSourceMagics[eventArgs.Id] then
        return
    end

    local damageLevel = self:GetTalentLevel(DamageTalentBuff)
    if damageLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BackwardIaidoDamageMagic, damageLevel, eventArgs.ContextId, 1)
    end
end

function XBuffScript10519407:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519407:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519407
