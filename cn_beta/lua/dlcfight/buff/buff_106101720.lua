local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101720 : XBuffBase
local XBuffScript106101720 = XDlcScriptManager.RegBuffScript(106101720, "XBuffScript106101720", Base)

local FlyingBladeBuff = 106101823
local DamageLimitBuff = 106101824
local DamageReductionBuff = 106101825
local MaxTalentLevel = 5
local MaxFlyingBladeStacks = 3

function XBuffScript106101720:Init()
    Base.Init(self)

    -- 支持先获得飞刃、后获得720天赋：初始化时直接按同步层数补齐派生属性Buff。
    self:SyncFlyingBladeEnhances()
end

function XBuffScript106101720:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
end

function XBuffScript106101720:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= FlyingBladeBuff then
        return
    end

    self:SyncFlyingBladeEnhances()
end

function XBuffScript106101720:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= FlyingBladeBuff then
        return
    end

    self:SyncFlyingBladeEnhances()
end

function XBuffScript106101720:Terminate()
    Base.Terminate(self)

    -- 移除720天赋时只清理其派生属性，不影响1061已有的飞刃资源。
    self:ClearFlyingBladeEnhanceBuffs()
end

-- 飞刃层数变化：清空旧派生Buff后，以720当前等级为每把飞刃分别补一层上限和减伤。
function XBuffScript106101720:SyncFlyingBladeEnhances()
    self:ClearFlyingBladeEnhanceBuffs()

    local talentLevel = self:GetCurrentTalentLevel()
    local bladeStacks = self:GetFlyingBladeStacks()
    if talentLevel <= 0 or bladeStacks <= 0 then
        return
    end

    for _ = 1, bladeStacks do
        self._proxy:ApplyMagic(self._uuid, self._uuid, DamageLimitBuff, talentLevel)
        self._proxy:ApplyMagic(self._uuid, self._uuid, DamageReductionBuff, talentLevel)
    end
end

-- 720等级读取：824和825始终跟随天赋当前等级，不读取飞刃Buff等级。
function XBuffScript106101720:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

-- 飞刃资源只从同步Buff读取，重连及死亡扣刃都会通过823的当前层数重新同步。
function XBuffScript106101720:GetFlyingBladeStacks()
    local stacks = self._proxy:GetBuffStacks(self._uuid, FlyingBladeBuff) or 0
    return math.min(math.max(stacks, 0), MaxFlyingBladeStacks)
end

-- 824/825完全由720派生，重同步和天赋移除时都应清空全部层数。
function XBuffScript106101720:ClearFlyingBladeEnhanceBuffs()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DamageLimitBuff, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DamageReductionBuff, 0)
end

return XBuffScript106101720
