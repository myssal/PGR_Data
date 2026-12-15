--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript1052934 : XBuffBase
---@field _auraTargets table<number, boolean>|false
---@field _nextAuraTargets table<number, boolean>|false
---@field _refreshTimer number
local XBuffScript1052934 = XDlcScriptManager.RegBuffScript(1052934, "XBuffScript1052934", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local pairs = pairs
local ipairs = ipairs
local NpcDie = EWorldEvent.NpcDie
local NpcRevive = EWorldEvent.NpcRevive

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local TALENT_BUFF_ID = 1052934
local AURA_BUFF_ID = 1052935
local REFRESH_INTERVAL = 0.25

--------------------------------------------------------------------临时变量--------------------------------------------------------------------

-- 光环仅修改防御属性，不触发本脚本的死亡/复活回调；收集缓冲不会跨调用传出。
local _players = {}
local _providers = {}

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XBuffScript1052934:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    self:RefreshAura(npcUUID)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XBuffScript1052934:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self:RefreshAura()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

function XBuffScript1052934:Init()
    Base.Init(self)
    self:RefreshAura()
end

---@param dt number
function XBuffScript1052934:Update(dt)
    Base.Update(self, dt)
    self._refreshTimer = (self._refreshTimer or 0) + dt
    if self._refreshTimer >= REFRESH_INTERVAL then
        self._refreshTimer = 0
        self:RefreshAura()
    end
end

function XBuffScript1052934:Terminate()
    -- 此时自身标记可能尚未从 Buff 容器删除，显式排除自己；其他提供者仍可维持光环。
    self:RefreshAura(self._uuid)
    self._auraTargets = false
    self._nextAuraTargets = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript1052934:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcDie)
    self._proxy:RegisterEvent(NpcRevive)
end

-- 不使用 Lua 全局提供者计数：从当前队伍、存活状态和天赋标记重建，兼容多个 1052。
---@param excludedProvider number|nil
function XBuffScript1052934:RefreshAura(excludedProvider)
    for npcUUID in pairs(_players) do
        _players[npcUUID] = nil
    end
    local players = _players
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList(true)) do
        if self._proxy:CheckNpc(npcUUID) then
            players[npcUUID] = true
        end
    end

    for index = #_providers, 1, -1 do
        _providers[index] = nil
    end
    local providers = _providers
    for npcUUID in pairs(players) do
        if npcUUID ~= excludedProvider and not self._proxy:IsNpcDead(npcUUID) then
            local template = self._proxy:GetNpcTemplate(npcUUID)
            if template and (template.Id == 1052 or template.Id == 1057) and (self._proxy:CheckBuffByKind(npcUUID, TALENT_BUFF_ID) or self._proxy:CheckBuffByKind(npcUUID, 1057931)) then
                providers[#providers + 1] = npcUUID
            end
        end
    end

    -- 包含上轮成员，确保离队/换阵营的成员不残留本光环。
    local targets = self._auraTargets or {}
    for npcUUID in pairs(players) do
        targets[npcUUID] = true
    end
    self._nextAuraTargets = self._nextAuraTargets or {}
    local nextTargets = self._nextAuraTargets
    for npcUUID in pairs(nextTargets) do
        nextTargets[npcUUID] = nil
    end
    for targetUUID in pairs(targets) do
        if self._proxy:CheckNpc(targetUUID) then
            local provider = 0
            if players[targetUUID] and not self._proxy:IsNpcDead(targetUUID) then
                for _, sourceUUID in ipairs(providers) do
                    if self._proxy:CompareNpcCamp(sourceUUID, targetUUID) then
                        provider = sourceUUID
                        break
                    end
                end
            end
            if provider ~= 0 then
                nextTargets[targetUUID] = true
                if not self._proxy:CheckBuffByKind(targetUUID, AURA_BUFF_ID) and not self._proxy:CheckBuffByKind(targetUUID, 1057932) then
                    self._proxy:ApplyMagic(provider, targetUUID, AURA_BUFF_ID, 1, 0, 0)
                end
            elseif self._proxy:CheckBuffByKind(targetUUID, AURA_BUFF_ID) or self._proxy:CheckBuffByKind(targetUUID, 1057932) then
                self._proxy:RemoveBuffByKindAndCount(targetUUID, AURA_BUFF_ID, 0)
                self._proxy:RemoveBuffByKindAndCount(targetUUID, 1057932, 0)
            end
        end
    end
    self._auraTargets = nextTargets
    self._nextAuraTargets = targets
end

return XBuffScript1052934
