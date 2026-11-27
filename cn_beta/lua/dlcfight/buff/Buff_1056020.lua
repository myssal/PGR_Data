local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1056020 : XBuffBase
local XBuffScript1056020 = XDlcScriptManager.RegBuffScript(1056020, "XBuffScript1056020", Base)
local SwordScarBuff = 1056020
local SwordScarDamageMagic = 1056021
local SwordScarEffectMagic = 1056038
local SmallSwordScarBuff = 1056024
local ReleasedSwordScarBuff = 1056025

-- 剑损管理：提供易伤，每秒按存在的剑损种类分别结算一次伤害并各消耗一层。

function XBuffScript1056020:ScriptInit(isGainControl)
    --初始化
    Base.ScriptInit(self, isGainControl)
    ------------配置------------
    self.AddTime = 1
    self.damageTime = 1          --增加时间
    self.isDamageApply = false

    ------------执行------------
    self.damageTimer = self._proxy:GetFightTime() + self.damageTime    --造成伤害时间

    if isGainControl then
        local hasKey, val = self._proxy:TryGetBBFloat(XVarDomain.Npc,self._uuid, SwordScarBuff)
        if hasKey then
            self.damageTimer = val
        end
    else
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, SwordScarBuff)
        self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, SwordScarBuff, self.damageTimer)
    end
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
end

---@param dt number @ delta time 
function XBuffScript1056020:Update(dt)
    --每帧执行
    Base.Update(self, dt)
    ------------执行------------
    if (self._proxy:GetFightTime() > self.damageTimer) then
        -- 固定本周期开始时的剑损种类，两种共存时分别造成一次伤害，特效只播放一次。
        local hasSmallSwordScar = self._proxy:GetBuffStacks(self._uuid, SmallSwordScarBuff) > 0
        local hasReleasedSwordScar = self._proxy:GetBuffStacks(self._uuid, ReleasedSwordScarBuff) > 0
        if self._proxy:CheckNpc(self._casterUUID) then
            if hasSmallSwordScar then
                self._proxy:ApplyMagic(self._casterUUID, self._uuid, SwordScarDamageMagic)
            end
            if hasReleasedSwordScar then
                self._proxy:ApplyMagic(self._casterUUID, self._uuid, SwordScarDamageMagic)
            end
            if hasSmallSwordScar or hasReleasedSwordScar then
                self._proxy:ApplyMagic(self._casterUUID, self._uuid, SwordScarEffectMagic)
            end
        end
        self.damageTimer = self._proxy:GetFightTime() + self.damageTime
        self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, SwordScarBuff, self.damageTimer)
        if hasSmallSwordScar then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, SmallSwordScarBuff, 1)
        end
        if hasReleasedSwordScar then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, ReleasedSwordScarBuff, 1)
        end

        if (self._proxy:GetBuffStacks(self._uuid, SmallSwordScarBuff) < 1
            and self._proxy:GetBuffStacks(self._uuid, ReleasedSwordScarBuff) < 1) then
            self._proxy:RemoveBuff(self._uuid, SwordScarBuff)
        end
    end
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript1056020:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript1056020:Terminate()
    Base.Terminate(self)
end

function XBuffScript1056020:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) --删除buff事件
    -- if (buffId == 1056022) then
    --     self._proxy:RemoveBuffByKindAndCount(self._uuid,1056020,0)
    -- end     
end

return XBuffScript1056020
