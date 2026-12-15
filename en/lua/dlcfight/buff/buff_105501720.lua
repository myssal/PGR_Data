local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501720 : XBuffBase
local XBuffScript105501720 = XDlcScriptManager.RegBuffScript(105501720, "XBuffScript105501720", Base)

local FlyingBladeEnergyAttrib = ENpcAttrib.CustomEnergyGroup3
local FlyingBladeDamageBuff = 105501819
local ExSkillRecoveryPenaltyBuff = 105501823
local MaxTalentLevel = 5
local MaxFlyingBladeCount = 4

-- 720初次获得时同步819和823；重连接管只标记待同步，避免在GainControl遍历Buff时修改集合。
function XBuffScript105501720:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._needsSyncTalentBuffs = isGainControl
    if not isGainControl then
        self:SyncFlyingBladeDamageBuffs()
        self:SyncExSkillRecoveryPenaltyBuff()
    end
end

function XBuffScript105501720:Update(dt)
    Base.Update(self, dt)

    if self._needsSyncTalentBuffs then
        self._needsSyncTalentBuffs = false
        self:SyncFlyingBladeDamageBuffs()
        self:SyncExSkillRecoveryPenaltyBuff()
    end
end

function XBuffScript105501720:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, FlyingBladeEnergyAttrib)
end

-- 飞刃数量属性变化：重新按当前飞刃数维护720派生的819增伤层数。
function XBuffScript105501720:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= FlyingBladeEnergyAttrib then
        return
    end

    -- 接管后的首次更新会读取最新飞刃数量；此前不在Buff接管遍历期间重建819。
    if self._needsSyncTalentBuffs then
        return
    end

    self:SyncFlyingBladeDamageBuffs()
end

function XBuffScript105501720:Terminate()
    Base.Terminate(self)

    -- 移除720时清理派生增伤和必杀充能惩罚，不改变飞刃数量。
    self._needsSyncTalentBuffs = false
    self:ClearFlyingBladeDamageBuffs()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ExSkillRecoveryPenaltyBuff, 0)
end

-- 720持有期间固定保留一层823；重连读取实际Buff状态，已有惩罚时不重复施加或重建。
function XBuffScript105501720:SyncExSkillRecoveryPenaltyBuff()
    if self._proxy:CheckBuffByKind(self._uuid, ExSkillRecoveryPenaltyBuff) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ExSkillRecoveryPenaltyBuff, 1)
end

-- 飞刃数量同步：每把当前飞刃提供一层819，施加等级始终跟随720当前等级。
function XBuffScript105501720:SyncFlyingBladeDamageBuffs()
    self:ClearFlyingBladeDamageBuffs()

    local talentLevel = self:GetCurrentTalentLevel()
    local flyingBladeCount = self:GetFlyingBladeCount()
    if talentLevel <= 0 or flyingBladeCount <= 0 then
        return
    end

    for _ = 1, flyingBladeCount do
        self._proxy:ApplyMagic(self._uuid, self._uuid, FlyingBladeDamageBuff, talentLevel)
    end
end

-- 720等级读取：819的每层等级与720当前等级一致，限制在配置支持的1-5级。
function XBuffScript105501720:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 飞刃数量从1055已同步的CustomEnergyGroup3读取，限制为1062飞刃的0-4把容量。
function XBuffScript105501720:GetFlyingBladeCount()
    local flyingBladeCount = self._proxy:GetNpcAttribValue(self._uuid, FlyingBladeEnergyAttrib) or 0
    return math.min(math.max(math.floor(flyingBladeCount), 0), MaxFlyingBladeCount)
end

-- 819完全由720根据飞刃数派生，重同步或720移除时清掉全部层数。
function XBuffScript105501720:ClearFlyingBladeDamageBuffs()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, FlyingBladeDamageBuff, 0)
end

return XBuffScript105501720
