---@class XHaru2SwitchCharInputCacheMgr
local XHaru2SwitchCharInputCacheMgr = XClass(nil, "XHaru2SwitchCharInputCacheMgr")

local SWITCH_INPUT_CACHE_TIME = 0.5
local TEAM_ATK_INPUT_CACHE_TIME = 0.5

local VALID_EVENT_LIST = {
    Haru2PopSwitchCache = true,
    Haru2SuperQteActivate = true, -- 超qte换人特效开启
    Haru2PoiseBreakQteAtkUiEffect = true, -- 破韧追击换人面板开启
    Haru2PowerTimeComboAtkUiEffect = true, -- PT超combo换人面板开启
}

---@param center XHaru2FightControlCenter
function XHaru2SwitchCharInputCacheMgr:Ctor(center)
    self._center = center
    self._proxy = center._proxy
    self._switchCache = {}
    self._teamAtkCache = {}
    self:ClearCache()
end

function XHaru2SwitchCharInputCacheMgr:RefreshTeamAtkCache(isBreak, keyId, npcUuid)
    local cache = self._teamAtkCache
    cache.timer = self._proxy:GetFightTime() + TEAM_ATK_INPUT_CACHE_TIME
    cache.isBreak = isBreak
    cache.keyId = keyId
    cache.npcUuid = npcUuid
    -- XLog.Error("RefreshTeamAtkCache", isBreak, keyId, npcUuid)
end

function XHaru2SwitchCharInputCacheMgr:RefreshSwitchCache(playState, keyId, npcUuid)
    local cache = self._switchCache
    cache.timer = self._proxy:GetFightTime() + SWITCH_INPUT_CACHE_TIME
    cache.playState = playState
    cache.keyId = keyId
    cache.npcUuid = npcUuid
end

function XHaru2SwitchCharInputCacheMgr:OnNpcSkillActionKeyframeSendEvent(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)
    if VALID_EVENT_LIST[EventName] then return self:TryPopCache() end
end

function XHaru2SwitchCharInputCacheMgr:TryPopCache()
    -- XLog.Error("TryPopCache")
    return self:TryPopTeamAtkCache() or self:TryPopSwitchCache()
end

function XHaru2SwitchCharInputCacheMgr:TryPopTeamAtkCache()
    -- 如果当前没有处于合击预备状态, 直接返回
    if self._proxy:Haru2GetPTState() ~= EHaru2PTState.TeamAtkPrepare and
        self._proxy:Haru2GetPBAtkState() ~= EHaru2PBState.TeamAtkPrepare
    then
        return false
    end

    if self:IsTeamAtkCacheExpired() then return false end

    self:PopTeamAtkCache()
    return true
end

function XHaru2SwitchCharInputCacheMgr:TryPopSwitchCache()
    if self:IsSwitchCacheExpired() then return false end

    self:PopSwitchCache()
    return true
end

function XHaru2SwitchCharInputCacheMgr:IsTeamAtkCacheExpired()
    return self._proxy:GetFightTime() > self._teamAtkCache.timer
end

function XHaru2SwitchCharInputCacheMgr:PopTeamAtkCache()
    local cache = self._teamAtkCache
    return self._center:OnHaru2ComboPortraitClick(cache.isBreak, cache.keyId, cache.npcUuid)
end

function XHaru2SwitchCharInputCacheMgr:IsSwitchCacheExpired()
    return self._proxy:GetFightTime() > self._switchCache.timer
end

function XHaru2SwitchCharInputCacheMgr:PopSwitchCache()
    local cache = self._switchCache
    return self._center:OnHaru2PortraitClick(cache.playState, cache.keyId, cache.npcUuid)
end

function XHaru2SwitchCharInputCacheMgr:ClearCache()
    local cache = self._switchCache
    cache.timer = 0
    cache.playState = 0
    cache.keyId = 0
    cache.npcUuid = 0

    cache = self._teamAtkCache
    cache.timer = 0
    cache.isBreak = false
    cache.keyId = 0
    cache.npcUuid = 0
end

return XHaru2SwitchCharInputCacheMgr
