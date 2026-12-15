---@class XRaceFightDanmakuControl : XControl
---@field private _Model XRaceModel
---@field private _MainControl XRaceFightControl
---@field private _SendRateBlock XTriggerFrequencyBlock
---@field private _SegmentCounts table<number, integer>
local XRaceFightDanmakuControl = XClass(XControl, "XRaceFightDanmakuControl")

function XRaceFightDanmakuControl:OnInit()
    local XTriggerFrequencyBlock = require("XCommon/XTriggerFrequencyBlock")
    -- 常量1：发送冷却，冷却窗口内最多发送1条
    local sendCd = self._MainControl:GetRootControl():GetConfigControl():GetDanmakuSendCd()
    self._SendRateBlock = XTriggerFrequencyBlock.New(sendCd, 1)
    self._SegmentCounts = {}
end

function XRaceFightDanmakuControl:AddAgencyEvent()
    self:_SetEvent(true)
end

function XRaceFightDanmakuControl:RemoveAgencyEvent()
    self:_SetEvent(false)
end

function XRaceFightDanmakuControl:OnRelease()
    self._SendRateBlock = nil
    self._SegmentCounts = nil
end

---进场：复位弹幕状态、重建可发送词库；仅回放拉本局历史弹幕
function XRaceFightDanmakuControl:OnEnterRace()
    local GameMode = XEnumConst.Race.GameMode
    local fightModel = self._Model:GetFightModel()
    local roundId = fightModel:GetRoundId()
    local sceneType = fightModel:GetSceneType()
    self:_ResetRaceState()
    self:_InitCurUseDanmaku()
    if roundId and sceneType == GameMode.Playback then
        self._MainControl:GetRootControl():GetNetWorkControl():SendGetDanmakuRequest(roundId)
    end
end

function XRaceFightDanmakuControl:OnExitRace()
    self:_ResetRaceState()
end

---region event

---事件增删统一收口（A17）：timeline 伴随弹幕与帧数据同池合入，滚动系统按节拍消费
---@param flag boolean
function XRaceFightDanmakuControl:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._MainControl:GetRootControl():AddEventListener(EventId.EVENT_TIMELINE_DANMAKU, self._OnTimelineDanmaku, self)
    else
        self._MainControl:GetRootControl():RemoveEventListener(EventId.EVENT_TIMELINE_DANMAKU, self._OnTimelineDanmaku, self)
    end
end

---timeline 条目伴随弹幕：按 DamakuID/DamakuCount 合入当前段弹幕池
---（时间轴未起时丢弃；词库外 Id 丢弃防发射查表失败）
---@param co XTableRaceTimeline
function XRaceFightDanmakuControl:_OnTimelineDanmaku(co)
    local index = self:GetCurrentIndex()
    local danmakuId = co.DamakuID
    local count = co.DamakuCount
    if not index or not danmakuId or danmakuId <= 0 or not count or count <= 0 then
        return
    end
    if not self._Model:GetFightModel():GetDanmakuModel():IsDanmakuAvailable(danmakuId) then
        return
    end
    self:AddDanmakuData(index, { [danmakuId] = count })
end

---endregion

function XRaceFightDanmakuControl:_ResetRaceState()
    self._Model:GetFightModel():GetDanmakuModel():ResetAll()
    self._SendRateBlock:Clear()
    table.clear(self._SegmentCounts)
end

function XRaceFightDanmakuControl:_InitCurUseDanmaku()
    local characterIds = self._Model:GetFightModel():GetRaceCharacterIds() or table.empty
    local characterSet = {}
    for _, characterId in ipairs(characterIds) do
        characterSet[characterId] = true
    end
    local danmakuIds = {}
    local configs = self._MainControl:GetRootControl():GetConfigControl():GetRaceDanmakuConfigs() or table.empty
    for _, config in pairs(configs) do
        if config.CharacterLimit == 0 or characterSet[config.CharacterLimit] then
            danmakuIds[#danmakuIds + 1] = config.Id
        end
    end
    table.sort(danmakuIds)
    local model = self._Model:GetFightModel():GetDanmakuModel()
    model:SetAvailableDanmakuIds(danmakuIds)
    model:SetSendPageList(self:_BuildSendPageList())
end


---@return boolean
function XRaceFightDanmakuControl:CanSendDanmaku()
    return self._SendRateBlock:CheckCanTrigger()
end

---@return number|nil danmakuId
---@return boolean isLocalPlayer
function XRaceFightDanmakuControl:ConsumeDanmaku()
    local model = self._Model:GetFightModel():GetDanmakuModel()
    if model:HasLocalDanmaku() then
        return model:ConsumeDanmaku(self:GetCurrentIndex())
    end

    local index = self:GetCurrentIndex()
    if index == nil then
        --帧未 tick（未到 0 帧=等待期）：扫描等待池（负段独立池）消费——收口在消费端，GetCurrentIndex 保持纯帧轴语义
        return model:ConsumeWaitDanmaku()
    end
    -- 有网络波动。尽可能多hit之前的一段时间（0 基段号，回看下界含段 0）
    for candidateIndex = index, math.max(0, index - 3), -1 do
        local danmakuId, isLocalPlayer = model:ConsumeDanmaku(candidateIndex)
        if danmakuId ~= nil then
            return danmakuId, isLocalPlayer
        end
    end
    return nil, false
end

---@return boolean 本地队列是否有待播弹幕（本人弹幕排他依据）
function XRaceFightDanmakuControl:HasLocalDanmaku()
    return self._Model:GetFightModel():GetDanmakuModel():HasLocalDanmaku()
end

---@param index number|nil 时间段索引
---@return integer 该时间段弹幕总数
function XRaceFightDanmakuControl:GetDanmakuCount(index)
    return self._Model:GetFightModel():GetDanmakuModel():GetDanmakuCount(index)
end

---@param danmakuId number
---@return boolean
function XRaceFightDanmakuControl:SendLocalDanmaku(danmakuId)
    if not self:CanSendDanmaku() then
        return false
    end
    local model = self._Model:GetFightModel():GetDanmakuModel()
    if not model:IsDanmakuAvailable(danmakuId) then
        return false
    end
    --本地立即入队（本人弹幕必播，不等网络）+ 服务端上报（存储/分发他人）
    --回放（Playback）不发：历史比赛上下文已不存在，服务端必拒；本地队列照播
    model:AddLocalDanmaku(danmakuId)
    self._SendRateBlock:TriggerRecord()
    local fightModel = self._Model:GetFightModel()
    local sceneType = fightModel:GetSceneType()
    local playType
    if sceneType == XEnumConst.Race.GameMode.LiveStream then
        self._MainControl:GetRootControl():GetNetWorkControl():SendRaceSendDanmakuRequest(danmakuId)
        playType = 1
    elseif sceneType == XEnumConst.Race.GameMode.Playback then
        playType = 2
    end

    if playType then
        CS.XRecord.Record({opt_int = playType,roundId = tostring(fightModel:GetRoundId()), danmakuId = tostring(danmakuId)}, "900016", "RaceClientRecord")
    end
    return true
end


---@return number|nil
function XRaceFightDanmakuControl:GetCurrentIndex()
    --从战斗控制器取本局运行时间换算段索引（时间来源归战斗层，弹幕只做除法）
    --帧轴 0 基段号，与入池归一化后的服务器 0 基桶号同轴（直播/录播无感知）；帧未 tick 返回 nil=无游标
    local raceTime = self._MainControl:GetRaceTime()
    if not raceTime then
        return nil
    end
    local segmentDuration = self._MainControl:GetRootControl():GetConfigControl():GetDanmakuSegmentDuration()
    return math.floor(raceTime / segmentDuration)
end

---等待池是否非空（帧未 tick 时 UI 等待期装填驱动判定用）
---@return boolean
function XRaceFightDanmakuControl:HasWaitDanmaku()
    return self._Model:GetFightModel():GetDanmakuModel():HasWaitDanmaku()
end


---@return number[]
function XRaceFightDanmakuControl:GetDanmakuIdList()
    return self._Model:GetFightModel():GetDanmakuModel():GetAvailableDanmakuIds()
end

---往指定时间段入池弹幕（服务端下发落库用；测试容器也经此灌假数据，不越层直碰Model）
---@param index number 时间段索引
---@param group table<number, integer> {[弹幕Id]=数量}
function XRaceFightDanmakuControl:AddDanmakuData(index, group)
    self._Model:GetFightModel():GetDanmakuModel():AddDanmakuData(index, group)
end

--region 发送面板

---获取发送面板分页数据（进场时随词库一起构建，纯取数；未进场时返回空表）
---@return XRaceFightDanmakuSendPageMO[]
function XRaceFightDanmakuControl:GetDanmakuSendPageList()
    return self._Model:GetFightModel():GetDanmakuModel():GetSendPageList() or table.empty
end

---构建发送面板分页：词库按类型分成两组各自切页（文本页TextCount条/页、表情页EmojiCount个/页），页序连续编号（文本页在前）
---@return XRaceFightDanmakuSendPageMO[]
function XRaceFightDanmakuControl:_BuildSendPageList()
    local XRaceEnum = XMVCA.XRace.Enum
    local XRaceFightDanmakuSendPageMO = require("XModule/XRace/Fight/Danmaku/XRaceFightDanmakuSendPageMO")
    local configControl = self._MainControl:GetRootControl():GetConfigControl()

    --扫描词库按类型分成两组
    local textIdList = {}
    local emojiIdList = {}
    for _, danmakuId in ipairs(self:GetDanmakuIdList()) do
        local config = configControl:GetRaceDanmakuById(danmakuId)
        if config and config.Type == XRaceEnum.DanmakuType.Emoji then
            table.insert(emojiIdList, danmakuId)
        else
            table.insert(textIdList, danmakuId)
        end
    end

    --各自按每页容量切页，页序连续编号
    local pageList = {}
    self:_AppendTypedPages(pageList, XRaceEnum.DanmakuType.Text, textIdList, XRaceEnum.DanmakuSendPage.TextCount)
    self:_AppendTypedPages(pageList, XRaceEnum.DanmakuType.Emoji, emojiIdList, XRaceEnum.DanmakuSendPage.EmojiCount)

    if XMVCA.XRace.Enum.DebugLog then
        local logList = {}
        for i, pageMO in ipairs(pageList) do
            logList[#logList + 1] = string.format("[page%s type=%s count=%s ids=%s]", i, pageMO:GetType(), pageMO:GetCount(), table.concat(pageMO:GetIdList(), ","))
        end
        XLog.Warning(string.format("[Danmaku] BuildSendPageList: 词库%s条(文本%s/表情%s) 分页%s页 | %s",
                #self:GetDanmakuIdList(), #textIdList, #emojiIdList, #pageList, table.concat(logList, " ")))
    end
    return pageList
end

---把一组同类型Id按容量切页追加进分页列表（页序接续编号）
---@param pageList XRaceFightDanmakuSendPageMO[]
---@param danmakuType number XRaceEnum.DanmakuType
---@param idList number[]
---@param perCount number 每页容量
function XRaceFightDanmakuControl:_AppendTypedPages(pageList, danmakuType, idList, perCount)
    local XRaceFightDanmakuSendPageMO = require("XModule/XRace/Fight/Danmaku/XRaceFightDanmakuSendPageMO")
    for fromIndex = 1, #idList, perCount do
        local toIndex = math.min(fromIndex + perCount - 1, #idList)
        local pageMO = XRaceFightDanmakuSendPageMO.New()
        pageMO:SetData(#pageList + 1, danmakuType, self:_SliceIdList(idList, fromIndex, toIndex))
        table.insert(pageList, pageMO)
    end
end

---Id列表切片（toIndex越界自动截断；切出的列表由分页MO持有，须新建不可复用缓冲）
---@param idList number[]
---@param fromIndex number
---@param toIndex number
---@return number[]
function XRaceFightDanmakuControl:_SliceIdList(idList, fromIndex, toIndex)
    local slice = {}
    for i = fromIndex, math.min(toIndex, #idList) do
        table.insert(slice, idList[i])
    end
    return slice
end

--endregion

return XRaceFightDanmakuControl
