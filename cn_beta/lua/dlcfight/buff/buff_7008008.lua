local Base = require("Buff/BuffBase/XBuffBase")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local EGameplayTag = require("Enum/XGameplayTag")

---@class XBuffScript7008008: XBuffBase
local XBuffScript7008008 = XDlcScriptManager.RegBuffScript(7008008, "XBuffScript7008008", Base)

---监听有关事件 添加或移除锁评分buff

function XBuffScript7008008:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    local playerNpcList = self._proxy:GetPlayerNpcList(true)
    if table.contains(playerNpcList,self._uuid) then
        self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
        self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged)
    else
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008020)
    end
end

function XBuffScript7008008:Terminate()
    Base.Terminate(self)
    if not self._proxy:CheckActorExist(self._uuid) then
        return
    end
    if not self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid,7008710) then
        return
    end
    self._proxy:RemoveBuff(self._uuid,7008710)
end

---@param dt number @ delta time 
function XBuffScript7008008:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008008:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.PowerTimeStateChanged then
        self:OnCarrierPtStateChanged(eventArgs.PrevState,eventArgs.NextState)
    elseif eventType == EWorldEvent.NpcSkillBeginBefore then
        self:OnCarrierSkillBegin(eventArgs.LauncherNpcUUID, eventArgs.TargetNpcUUID, eventArgs.SkillId, eventArgs.Tags)
    end
end


function XBuffScript7008008:OnCarrierPtStateChanged(PrevState,NextState)

    if NextState == 5 then
        ---进入pt合击执行状态时 添加锁评分buff
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008710)
    elseif PrevState == 5 or NextState == 1 then
        ---退出pt时 或 退出pt合击执行状态时 移除锁评分Buff
        if self._proxy:CheckBuffByKind(self._uuid,7008710) then
            self._proxy:RemoveBuff(self._uuid,7008710)
        end
    end
end

function XBuffScript7008008:OnCarrierSkillBegin(LauncherNpcUUID, TargetNpcUUID, SkillId, Tags)
    if self._uuid ~= LauncherNpcUUID then
        return
    end
    ---释放超必杀时 添加锁评分buff
    if GameplayTag.CSMatchAnyTag(Tags,{EGameplayTag.Skill_Haru2_Type_SuperUltra}) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008710)
    end
end
return XBuffScript7008008
