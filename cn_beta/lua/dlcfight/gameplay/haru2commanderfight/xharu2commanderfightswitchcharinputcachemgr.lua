---@class XHaru2CommanderFightSwitchCharInputCacheMgr
local XHaru2CommanderFightSwitchCharInputCacheMgr = XClass(nil, "XHaru2CommanderFightSwitchCharInputCacheMgr")

local SWITCH_INPUT_CACHE_TIME = 0.5

local VALID_EVENT_LIST = {
    Haru2PopSwitchCache = true,
    Haru2PowerTimeComboAtkUiEffect = true, -- PT超combo换人面板开启
}

---@param center XHaru2CommanderFightControlCenter
function XHaru2CommanderFightSwitchCharInputCacheMgr:Ctor(center)
    self._center = center
    self._proxy = center._proxy
    self._switchCache = {}
    self:ClearCache()
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:RefreshSwitchCache(playState, keyId, npcUuid)
    local cache = self._switchCache
    cache.timer = self._proxy:GetFightTime() + SWITCH_INPUT_CACHE_TIME
    cache.playState = playState
    cache.keyId = keyId
    cache.npcUuid = npcUuid
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:OnNpcSkillActionKeyframeSendEvent(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)
    if VALID_EVENT_LIST[EventName] then return self:TryPopCache() end
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:TryPopCache()
    return self:TryPopSwitchCache()
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:TryPopSwitchCache()
    if self:IsSwitchCacheExpired() then return false end

    self:PopSwitchCache()
    return true
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:IsSwitchCacheExpired()
    return self._proxy:GetFightTime() > self._switchCache.timer
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:PopSwitchCache()
    local cache = self._switchCache
    return self._center:OnHaru2PortraitClick(cache.playState, cache.keyId, cache.npcUuid)
end

function XHaru2CommanderFightSwitchCharInputCacheMgr:ClearCache()
    local cache = self._switchCache
    cache.timer = 0
    cache.playState = 0
    cache.keyId = 0
    cache.npcUuid = 0
end

return XHaru2CommanderFightSwitchCharInputCacheMgr
