XPgsGameStats = XPgsGameStats or {}

local Json = require("XCommon/Json")

-- 统计和成就分别保存进度；SUM/COUNT 表示累计获得、达标或通关，不随消耗扣减。
local MAX_BATCH_SIZE = 50
local MAX_AMOUNT = 2147483647
local RETRY_INTERVAL = 60000
local SaveKey
local PlayerId
local RegionKey
local State
local RetryTimer
local IsFlushing = false
local IsDirty = false
local Listeners = {}

local function LogFailure(operation)
    -- SDK 异常可能包含调用参数，只记录操作名，不输出玩家数据或原始错误。
    pcall(function()
        XLog.Warning("[PGS Stats] " .. operation .. " failed")
    end)
end

local function SafeCall(operation, callback, ...)
    local ok, result = pcall(callback, ...)
    if not ok then
        LogFailure(operation)
    end
    return ok, result
end

local function GetRegionKey()
    if XOverseaManager.IsENRegion() then
        return "EN"
    elseif XOverseaManager.IsTWRegion() then
        return "TW"
    elseif XOverseaManager.IsJPRegion() then
        return "JP"
    elseif XOverseaManager.IsKRRegion() then
        return "KR"
    end
end

local function IsEnabled()
    local ok, enabled = pcall(function()
        return GetRegionKey() ~= nil and CS.XHeroSdkAgent.IsPGSGameStatsEnable == true
    end)
    return ok and enabled == true
end

local function CanUseState()
    return State ~= nil and XPlayer.Id ~= nil and tostring(XPlayer.Id) == PlayerId
        and GetRegionKey() == RegionKey and IsEnabled()
end

local function IsPositiveInteger(value)
    return type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end

local function LoadState()
    local saved = XSaveTool.GetData(SaveKey)
    saved = type(saved) == "table" and saved or {}
    State = {
        pendingMemory = IsPositiveInteger(saved.pendingMemory) and saved.pendingMemory or 0,
        pendingWeapons = IsPositiveInteger(saved.pendingWeapons) and saved.pendingWeapons or 0,
        pendingResearch = IsPositiveInteger(saved.pendingResearch) and saved.pendingResearch or 0,
        pendingPainCage = IsPositiveInteger(saved.pendingPainCage) and saved.pendingPainCage or 0,
        pendingLevel = IsPositiveInteger(saved.pendingLevel) and saved.pendingLevel or nil,
        reportedLevel = IsPositiveInteger(saved.reportedLevel) and saved.reportedLevel or nil,
        pendingScore = IsPositiveInteger(saved.pendingScore) and saved.pendingScore or nil,
        reportedScore = IsPositiveInteger(saved.reportedScore) and saved.reportedScore or 0,
    }
end

local function SaveState()
    if State and SaveKey and IsDirty then
        XSaveTool.SaveData(SaveKey, State)
        IsDirty = false
    end
end

local function AddEvent(events, eventName, properties)
    events[#events + 1] = { eventName = eventName, properties = properties }
end

local function BuildBatch()
    local events = {}
    local accepted = { memory = 0, weapons = 0, research = 0, painCage = 0 }
    if State.pendingResearch > 0 then
        accepted.research = math.min(State.pendingResearch, MAX_AMOUNT)
        AddEvent(events, "ResearchNum", { amount = accepted.research })
    end
    if State.pendingMemory > 0 then
        accepted.memory = math.min(State.pendingMemory, MAX_AMOUNT)
        AddEvent(events, "MemoryNum", { amount = accepted.memory })
    end
    if State.pendingLevel then
        accepted.level = State.pendingLevel
        -- CommandantLv 是后台 StatId，Progression 使用 Google 规定的事件名。
        AddEvent(events, "progressUpdate", { currentProgress = accepted.level })
    end
    if State.pendingScore then
        accepted.score = State.pendingScore
        AddEvent(events, "PainCageScore", { bossScore = accepted.score })
    end
    accepted.weapons = math.min(State.pendingWeapons, MAX_BATCH_SIZE - #events)
    for _ = 1, accepted.weapons do
        AddEvent(events, "SixWeaponNum", { isOwned = true })
    end
    accepted.painCage = math.min(State.pendingPainCage, MAX_BATCH_SIZE - #events)
    for _ = 1, accepted.painCage do
        -- COUNT 按事件条数累计，不能用 amount 合并多次通关。
        AddEvent(events, "PainCageNum", { isCompleted = true })
    end
    return events, accepted
end

local function AcknowledgeBatch(accepted)
    State.pendingResearch = State.pendingResearch - accepted.research
    State.pendingPainCage = State.pendingPainCage - accepted.painCage
    State.pendingMemory = State.pendingMemory - accepted.memory
    State.pendingWeapons = State.pendingWeapons - accepted.weapons
    if accepted.level then
        State.reportedLevel = accepted.level
        if State.pendingLevel == accepted.level then
            State.pendingLevel = nil
        end
    end
    if accepted.score then
        State.reportedScore = math.max(State.reportedScore, accepted.score)
        if State.pendingScore == accepted.score then
            State.pendingScore = nil
        end
    end
    IsDirty = true
    SaveState()
end

local function RecordBatch()
    -- 也保存上次已获 SDK 确认但落盘失败的状态，避免再次发送已确认批次。
    SaveState()
    local events, accepted = BuildBatch()
    if #events == 0 then
        return
    end
    -- 待报数量已持久化；SDK 明确接受后扣除该批数量。
    local result = CS.XHeroSdkAgent.PGSRecordEvents(Json.encode(events))
    local ok, response = pcall(Json.decode, result)
    if ok and type(response) == "table" and response.isSuccessful == true then
        -- isSuccessful 仅表示 SDK 已接受，Google 异步上传失败由 SDK 处理，不能重复累加。
        AcknowledgeBatch(accepted)
    else
        LogFailure("recordEvents")
    end
end

local function Flush()
    if not CanUseState() or IsFlushing then
        return
    end
    IsFlushing = true
    SafeCall("flush", RecordBatch)
    IsFlushing = false
end

local function RequestUpload()
    if CanUseState() then
        SafeCall("requestEventsUpload", function()
            CS.XHeroSdkAgent.PGSRequestEventsUpload()
        end)
    end
end

local function SaveAndFlush()
    IsDirty = true
    Flush()
end

local function HasReachedMemoryLevel(equip, level, breakthrough)
    -- 与成就共用当前等级达标条件；已完成的突破阶段也代表曾达到该阶段等级上限。
    if XPgsAchievementManager.IsAwarenessLv20(equip, level) then
        return true
    end
    if not equip:IsAwareness() then
        return false
    end
    for times = 0, (breakthrough or 0) - 1 do
        local limit = XMVCA.XEquip:GetEquipBreakthroughLevelLimit(equip.TemplateId, times)
        if XPgsAchievementManager.IsAwarenessLv20(equip, limit) then
            return true
        end
    end
    return false
end

local function OnEquipStrengthen(equipId, oldLevel, oldBreakthrough)
    if not CanUseState() or oldLevel == nil or oldBreakthrough == nil then
        return
    end
    local equip = XMVCA.XEquip:GetEquipDic()[equipId]
    if equip and not HasReachedMemoryLevel(equip, oldLevel, oldBreakthrough)
        and HasReachedMemoryLevel(equip, equip.Level, equip.Breakthrough) then
        State.pendingMemory = State.pendingMemory + 1
        SaveAndFlush()
    end
end

local function CaptureEquipChanges(equipDataList)
    if not CanUseState() or not equipDataList or next(equipDataList) == nil then
        return
    end
    local snapshot = {}
    local equips = XMVCA.XEquip:GetEquipDic()
    for _, data in pairs(equipDataList or {}) do
        local equip = equips[data.Id]
        -- 只保存本次下推涉及的旧状态；返回后由调用方持有，不存入模块或本地存档。
        snapshot[data.Id] = equip and { Level = equip.Level, Breakthrough = equip.Breakthrough } or false
    end
    return snapshot
end

local function OnEquipDataChanged(equipDataList, snapshot)
    if not CanUseState() or not snapshot then
        return
    end
    local memory, weapons = 0, 0
    local equips = XMVCA.XEquip:GetEquipDic()
    for _, data in pairs(equipDataList or {}) do
        local old = snapshot[data.Id]
        local equip = equips[data.Id]
        if old ~= nil and equip then
            if old == false and equip:IsWeapon() and equip:GetStar() == 6 then
                weapons = weapons + 1
            end
            if (old == false or not HasReachedMemoryLevel(equip, old.Level, old.Breakthrough))
                and HasReachedMemoryLevel(equip, equip.Level, equip.Breakthrough) then
                memory = memory + 1
            end
            snapshot[data.Id] = nil
        end
    end
    if memory > 0 or weapons > 0 then
        State.pendingMemory = State.pendingMemory + memory
        State.pendingWeapons = State.pendingWeapons + weapons
        SaveAndFlush()
    end
end

-- 两个入口供装备同步前后调用；关闭统计时不创建快照，统计异常不影响装备更新。
function XPgsGameStats.CaptureEquipChanges(equipDataList)
    local ok, snapshot = SafeCall("capture equips", CaptureEquipChanges, equipDataList)
    return ok and snapshot or nil
end

function XPgsGameStats.OnEquipDataChanged(equipDataList, snapshot)
    SafeCall("equip changes", OnEquipDataChanged, equipDataList, snapshot)
end

local function OnDrawResult(drawId, count)
    if not CanUseState() or not drawId or not IsPositiveInteger(count) then
        return
    end
    local config = XDrawConfigs.GetDrawSceneCfg(drawId)
    if config and config.Type == XDrawConfigs.ModelType.Role then
        State.pendingResearch = State.pendingResearch + count
        SaveAndFlush()
    end
end

local function OnFubenSettleReward(settle)
    if not CanUseState() or not settle or not settle.IsWin or not settle.StageId then
        return
    end
    if XMVCA.XFubenBossSingle:IsBossSingleStage(settle.StageId) then
        State.pendingPainCage = State.pendingPainCage + 1
        SaveAndFlush()
    end
end

local function OnPlayerLevelChanged()
    if not CanUseState() then
        return
    end
    -- 同一事件也用于荣耀等级变化，始终查询指挥官等级，忽略事件参数。
    local level = XPlayer.GetLevel()
    if IsPositiveInteger(level) and level ~= (State.pendingLevel or State.reportedLevel) then
        State.pendingLevel = level
        SaveAndFlush()
    end
end

local function OnBossSingleDataSync()
    if not CanUseState() then
        return
    end
    local data = XMVCA.XFubenBossSingle:GetBossSingleData()
    if not data or data:IsBossSingleEmpty() then
        return
    end
    -- 口径为曾达到的最高总讨伐值；取本期最佳总分，不能使用单场结算分。
    -- 重置或跨周后的低分不会覆盖待报高分，Google MAX 也保留历史最大值。
    local score = data:GetBossSingleTotalScoreBestRecord()
    if IsPositiveInteger(score) and score > math.max(State.reportedScore, State.pendingScore or 0) then
        State.pendingScore = score
        SaveAndFlush()
    end
end

local function OnRetry()
    Flush()
    RequestUpload()
end

local function OnApplicationPause(isPaused)
    if isPaused then
        OnRetry()
    end
end

local function Clear()
    if RetryTimer then
        SafeCall("cancel retry", XScheduleManager.UnSchedule, RetryTimer)
        RetryTimer = nil
    end
    for _, listener in ipairs(Listeners) do
        SafeCall("remove listener", XEventManager.RemoveEventListener, listener.id, listener.callback)
    end
    Listeners = {}
    State = nil
    SaveKey = nil
    PlayerId = nil
    RegionKey = nil
    IsFlushing = false
    IsDirty = false
end

function XPgsGameStats.Shutdown()
    SafeCall("logout flush", OnRetry)
    SafeCall("save logout state", SaveState)
    Clear()
end

local function Listen(eventId, callback)
    local listener = {
        id = eventId,
        callback = function(...)
            SafeCall(eventId, callback, ...)
        end,
    }
    Listeners[#Listeners + 1] = listener
    XEventManager.AddEventListener(listener.id, listener.callback)
end

local function Init()
    -- 登录事件表会被清空；模块本身由 require 缓存，因此先注销旧会话再重建。
    SafeCall("save previous state", SaveState)
    Clear()
    if not IsEnabled() or not XPlayer.Id or XPlayer.Id == 0 then
        return
    end
    PlayerId = tostring(XPlayer.Id)
    RegionKey = GetRegionKey()
    -- v1 为未发布的库存补报方案；v2 不加载其历史 ID 表，只累计启用后发生的变化。
    -- 按区服隔离待报数据；EN 保留原键，兼容已有 v2 存档。
    SaveKey = "PgsGameStats_" .. RegionKey .. "_v2_" .. PlayerId
    LoadState()
    Listen(XEventId.EVENT_PGS_DRAW_RESULT, OnDrawResult)
    Listen(XEventId.EVENT_FUBEN_SETTLE_REWARD, OnFubenSettleReward)
    Listen(XEventId.EVENT_EQUIP_STRENGTHEN_NOTYFY, OnEquipStrengthen)
    Listen(XEventId.EVENT_PLAYER_LEVEL_CHANGE, OnPlayerLevelChanged)
    Listen(XEventId.EVENT_FUBEN_SINGLE_BOSS_SYNC, OnBossSingleDataSync)
    Listen(XEventId.EVENT_APPLICATION_PAUSE, OnApplicationPause)
    Listen(XEventId.EVENT_APPLICATION_QUIT, XPgsGameStats.Shutdown)
    Listen(XEventId.EVENT_USER_LOGOUT, XPgsGameStats.Shutdown)
    Listen(XEventId.EVENT_FORCE_LOGOUT, XPgsGameStats.Shutdown)
    -- BackToLogin 会清空全局事件和重置 timer ID，必须在该清理之前释放旧会话。
    Listen(XEventId.EVENT_LOGIN_UI_OPEN, XPgsGameStats.Shutdown)
    RetryTimer = XScheduleManager.ScheduleForever(function()
        SafeCall("retry", OnRetry)
    end, RETRY_INTERVAL)
    -- 不扫描或补报库存；仅恢复已保存的待报数量。
    Flush()
    SafeCall("initial level", OnPlayerLevelChanged)
    SafeCall("initial boss score", OnBossSingleDataSync)
    RequestUpload()
end

function XPgsGameStats.Init()
    local ok = SafeCall("init", Init)
    if not ok then
        Clear()
    end
end
