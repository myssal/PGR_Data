-- Level 70101服务端逻辑：沿用9025/9026的Level BB同步模式，接收Present的Npc加载请求。
---@class XLevelScript70101Logic : XDlcScript
---@field _proxy XFightScriptProxy
---@field _submittedPlaceIds table<number, boolean>
local XLevelScript70101Logic = XDlcScriptManager.RegLevelLogicScript(70101, "XLevelScript70101Logic")

-- 每个Npc使用独立请求键，保证第一、二、三批同帧提交时不会覆盖其他加载请求。
local LOAD_NPC_REQUESTS = {
    { PlaceId = 80000002, BBKey = 70101101 },
    { PlaceId = 80000003, BBKey = 70101102 },
    { PlaceId = 80000004, BBKey = 70101103 },
    { PlaceId = 80000005, BBKey = 70101104 },
    { PlaceId = 80000014, BBKey = 70101105 },
    { PlaceId = 80000013, BBKey = 70101106 },
    { PlaceId = 80000017, BBKey = 70101107 },
    { PlaceId = 80000007, BBKey = 70101108 },
    { PlaceId = 80000018, BBKey = 70101109 },
    { PlaceId = 80000012, BBKey = 70101110 },
}

---@param proxy XFightScriptProxy
function XLevelScript70101Logic:Ctor(proxy)
    self._proxy = proxy
    self._submittedPlaceIds = {}
end

function XLevelScript70101Logic:Init()
    for _, request in ipairs(LOAD_NPC_REQUESTS) do
        self._proxy:RegisterBBSync(XVarDomain.Level, 0, request.BBKey)
        self._proxy:SetBBInt(XVarDomain.Level, 0, request.BBKey, 0)
    end
end

---@param dt number
function XLevelScript70101Logic:Update(dt)
    for _, request in ipairs(LOAD_NPC_REQUESTS) do
        local placeId = request.PlaceId
        if not self._submittedPlaceIds[placeId] then
            local hasRequest, requestValue = self._proxy:TryGetBBInt(
                XVarDomain.Level,
                0,
                request.BBKey
            )
            if hasRequest and requestValue == 1 then
                -- 请求消费后立即归零；加载失败时允许Present后续重新提交。
                self._proxy:SetBBInt(XVarDomain.Level, 0, request.BBKey, 0)
                if self._proxy:LoadLevelNpc(placeId) then
                    self._submittedPlaceIds[placeId] = true
                else
                    XLog.Error("[Level70101] Logic加载Npc失败，PlaceId=" .. tostring(placeId))
                end
            end
        end
    end
end

---@param eventType number
---@param eventArgs table
function XLevelScript70101Logic:HandleEvent(eventType, eventArgs)
end

---@param eventType number
---@param eventArgs table
function XLevelScript70101Logic:HandleLuaEvent(eventType, eventArgs)
end

function XLevelScript70101Logic:Terminate()
    for _, request in ipairs(LOAD_NPC_REQUESTS) do
        self._proxy:UnregisterBBSync(XVarDomain.Level, 0, request.BBKey)
    end
    self._submittedPlaceIds = {}
end

return XLevelScript70101Logic