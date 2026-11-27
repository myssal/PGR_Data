local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1057931 : XBuffBase
local XBuffScript1057931 = XDlcScriptManager.RegBuffScript(1057931, "XBuffScript1057931", Base)

local TalentBuffId = 1057931
local AuraBuffId = 1057932
local RefreshInterval = 0.25

function XBuffScript1057931:Init()
    Base.Init(self)
    self:RefreshAura()
end

function XBuffScript1057931:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

-- 不使用 Lua 全局提供者计数：从当前队伍、存活状态和天赋标记重建，兼容多个 1052。
function XBuffScript1057931:RefreshAura(excludedProvider)
    local players = {}
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList(true)) do
        if self._proxy:CheckNpc(npcUUID) then
            players[npcUUID] = true
        end
    end

    local providers = {}
    for npcUUID in pairs(players) do
        if npcUUID ~= excludedProvider and not self._proxy:IsNpcDead(npcUUID) then
            local template = self._proxy:GetNpcTemplate(npcUUID)
            if template and (template.Id == 1052 or template.Id == 1057)
                and (self._proxy:CheckBuffByKind(npcUUID, TalentBuffId) or self._proxy:CheckBuffByKind(npcUUID, 1052934)) then
                providers[#providers + 1] = npcUUID
            end
        end
    end

    -- 包含上轮成员，确保离队/换阵营的成员不残留本光环。
    local targets = self._auraTargets or {}
    for npcUUID in pairs(players) do
        targets[npcUUID] = true
    end
    local nextTargets = {}
    for targetUUID in pairs(targets) do
        if self._proxy:CheckNpc(targetUUID) then
            local provider
            if players[targetUUID] and not self._proxy:IsNpcDead(targetUUID) then
                for _, sourceUUID in ipairs(providers) do
                    if self._proxy:CompareNpcCamp(sourceUUID, targetUUID) then
                        provider = sourceUUID
                        break
                    end
                end
            end
            if provider then
                nextTargets[targetUUID] = true
                if not (self._proxy:CheckBuffByKind(targetUUID, AuraBuffId) or self._proxy:CheckBuffByKind(targetUUID, 1052935)) then
                    self._proxy:ApplyMagic(provider, targetUUID, 1057932, 1)
                end
            elseif (self._proxy:CheckBuffByKind(targetUUID, AuraBuffId) or self._proxy:CheckBuffByKind(targetUUID, 1052935)) then
                self._proxy:RemoveBuffByKindAndCount(targetUUID, AuraBuffId, 0)
                self._proxy:RemoveBuffByKindAndCount(targetUUID, 1052935, 0)
            end
        end
    end
    self._auraTargets = nextTargets
end

function XBuffScript1057931:Update(dt)
    Base.Update(self, dt)
    self._refreshTimer = (self._refreshTimer or 0) + dt
    if self._refreshTimer >= RefreshInterval then
        self._refreshTimer = 0
        self:RefreshAura()
    end
end

function XBuffScript1057931:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
    deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)
    self:RefreshAura(npcUUID)
end

function XBuffScript1057931:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self:RefreshAura()
end

function XBuffScript1057931:Terminate()
    -- 此时自身标记可能尚未从 Buff 容器删除，显式排除自己；其他提供者仍可维持光环。
    self:RefreshAura(self._uuid)
    self._auraTargets = nil
    Base.Terminate(self)
end

return XBuffScript1057931
