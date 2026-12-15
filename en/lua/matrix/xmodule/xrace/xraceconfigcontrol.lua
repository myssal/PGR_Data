---@class XRaceConfigControl : XControl
---@field private _Model XRaceModel
---@field private _MainControl XRaceControl
---@field private _RaceCharIdByOutCharID table<number,number> 外部角色Id到赛事角色Id的映射
local XRaceConfigControl = XClass(XControl, "XRaceConfigControl")

--region 新版配置：注册与取数都在本类完成，不落Model
local TableKey = {
    RaceDanmaku = { DirPath = XConfigUtil.DirectoryType.Share },
    RaceTeam = { DirPath = XConfigUtil.DirectoryType.Share },
    RaceMainViewStandPos = { DirPath = XConfigUtil.DirectoryType.Client, Identifier = "id" },
    RaceConfig = { DirPath = XConfigUtil.DirectoryType.Share, ReadFunc = XConfigUtil.ReadType.String, Identifier = "Key" },
}
--endregion

function XRaceConfigControl:OnInit()
    self:InitConfigByTabKey("Race", TableKey)
    self:_InitMainStandPositions()
end

function XRaceConfigControl:AddAgencyEvent()
end

function XRaceConfigControl:RemoveAgencyEvent()
end

function XRaceConfigControl:OnRelease()
    self._RaceCharIdByOutCharID = nil
    self._RaceTeamByCharacterId = nil
    self._NarrateTimelineIndex = nil
    self._MainStandPositions = nil
end

function XRaceConfigControl:_InitMainStandPositions()
    local raceEnum = XMVCA.XRace.Enum
    self._MainStandPositions = {}
    for _, config in pairs(self:GetAllConfigByTabKey(TableKey.RaceMainViewStandPos)) do
        local values = { config.BulePos, config.RedPos }
        local positions = { [raceEnum.TeamColor.Blue] = {}, [raceEnum.TeamColor.Red] = {} }
        for index, color in ipairs({ raceEnum.TeamColor.Blue, raceEnum.TeamColor.Red }) do
            local slots = string.Split(values[index], "#", true)
            for i, value in ipairs(slots) do
                slots[i] = tonumber(value)
            end
            positions[color] = slots
        end
        local blueCount = config.BuleCount
        local redCount = config.RedConut
        if not self._MainStandPositions[blueCount] then
            self._MainStandPositions[blueCount] = {}
        end
        self._MainStandPositions[blueCount][redCount] = positions
    end
end

---@param blueCount number
---@param redCount number
---@return table<number, number[]>|nil
function XRaceConfigControl:GetMainStandPositions(blueCount, redCount)
    local bluePositions = self._MainStandPositions[blueCount]
    local positions = bluePositions and bluePositions[redCount]
    if not positions then
        XLog.Error("RaceMainViewStandPos 未配置站位人数：蓝队=" .. blueCount .. "，红队=" .. redCount)
    end
    return positions
end

--region 弹幕/解说常量（读 RaceConfig 表；出处与降级值见各行注释）

---读常量行并转 number（表行缺失或值非法时回退默认值并告警）
---@param key string 常量Key
---@param defaultValue number 降级值（表未导出/漏填时兜底）
---@return number
function XRaceConfigControl:_GetRaceConfigNumber(key, defaultValue)
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.RaceConfig, key, true)
    local value = config and tonumber(config.Param and config.Param[1])
    if value then
        return value
    end
    XLog.Warning("[XRaceConfigControl] RaceConfig 常量缺失或非法，Key=" .. key .. "，使用降级值 " .. tostring(defaultValue))
    return defaultValue
end

--- 常量1：玩家发送弹幕冷却时间（秒）｜表 Key=DanmakuSendCD；出处：系统文档4.9/4.3常量1（2026-10-15 调整为 2.3）
---@return number
function XRaceConfigControl:GetDanmakuSendCd()
    return self:_GetRaceConfigNumber("DanmakuSendCD",2) *1.1  --免得后端不认。。。。
end

--- 常量2：最后一名角色冲线后，再经过该时间关闭发送弹幕（秒）｜表 Key=DanmakuCloseTime；出处：系统文档4.9/4.3常量2，定稿§四=10
---@return number
function XRaceConfigControl:GetDanmakuSendCloseDelay()
    return self:_GetRaceConfigNumber("DanmakuCloseTime", 10)
end

--- 常量3：时间段内弹幕数少于该值时自动装填（条）｜表 Key=MinDanmuku；出处：系统文档4.9/4.3常量3，定稿§四=10
---@return integer
function XRaceConfigControl:GetDanmakuMinCount()
    return self:_GetRaceConfigNumber("MinDanmuku", 10)
end

--- 常量4：轨道生成弹幕后的忙碌时长（秒）｜表 Key=DanmakuTrackCD；出处：系统文档4.9/4.3常量4，定稿§四=2
---@return number
function XRaceConfigControl:GetDanmakuRailBusyTime()
    return self:_GetRaceConfigNumber("DanmakuTrackCD", 2)
end

--- 时间段间隔时长（秒）｜表 Key=DanmakuSegmentDuration；出处：系统文档4.3（程序设计，示例3秒），定稿§四=3
---@return number
function XRaceConfigControl:GetDanmakuSegmentDuration()
    return self:_GetRaceConfigNumber("DanmakuSegmentDuration", 3)
end

--- 弹幕滚动速度（像素/秒）｜表 Key=DanmakuRollSpeed；出处：系统文档4.3（固定速度），定稿§四=300
---@return number
function XRaceConfigControl:GetDanmakuRollSpeed()
    return self:_GetRaceConfigNumber("DanmakuRollSpeed", 300)
end

--- 单场比赛弹幕池存储上限（条）｜表 Key=DanmakuPoolMaxCount；出处：系统文档4.3（程序设计），定稿§四=100
---@return integer
function XRaceConfigControl:GetDanmakuPoolMaxCount()
    return self:_GetRaceConfigNumber("DanmakuPoolMaxCount", 100)
end

--- 解说词最低显示时长（秒）：语音短于此值时字幕至少停留该时长；0=暂不启用｜表 Key=DefaultMinimumTalkTime；出处：系统文档4.9常量表（值X未定）
---@return number
function XRaceConfigControl:GetNarrateMinTalkTime()
    return self:_GetRaceConfigNumber("DefaultMinimumTalkTime", 0)
end

--- 战斗头像炫彩效果停留时长（毫秒，暂定）
---@return number
function XRaceConfigControl:GetFightAvatarColorfulDuration()
    return self:_GetRaceConfigNumber("FightAvatarColorfulDuration", 1500)
end

--- 成员弹窗首次入场动效延迟（毫秒）
---@return number
function XRaceConfigControl:GetMemberEnterDelay()
    return self:_GetRaceConfigNumber("MemberEnterDelay", 300)
end

--- 成员弹窗格子错帧间隔（毫秒）
---@return number
function XRaceConfigControl:GetMemberEnterInterval()
    return self:_GetRaceConfigNumber("MemberEnterInterval", 50)
end

--- 赛中排名展示持续时长（秒；UE 规格"N秒后自动消失"暂定值，待配置表落地后替换）
---@return number
function XRaceConfigControl:GetTimelineRankShowDuration()
    return  self:_GetRaceConfigNumber("RankShowDuration", 5)
end

--- 直播开赛等待时长（毫秒）：开赛指令后比赛帧经该等待才开始跳，期间服务端照常推弹幕（桶 0 点早于帧 0 点该时长）｜表 Key=RaceStartWaitTime
---@return number 读表失败返回 0（无偏移，行为等同无等待期）
function XRaceConfigControl:GetRaceStartWaitTime()
    return self:_GetRaceConfigNumber("RaceStartWaitTime", 0)
end

--- 弹幕桶号入池偏移段数：服务端桶 0 点=开赛指令（等待期起点），恒比帧 0 点早 RaceStartWaitTime；
--- 入池统一减该偏移归一化到帧轴段号，等待期桶即为负段号
---（ceil 取整：保证横跨 0 点的边界桶归入等待段，首个纯比赛桶精确落到帧轴段 1）
---@return integer
function XRaceConfigControl:GetDanmakuWaitSegmentOffset()
    local waitMs = self:GetRaceStartWaitTime()
    local segmentMs = self:GetDanmakuSegmentDuration() * 1000
    if waitMs <= 0 or segmentMs <= 0 then
        return 0
    end
    return math.ceil(waitMs / segmentMs)
end

--- 导播机位 prefab 路径｜表 Key=DefaultCameraPath｜timeline 不含 prefab 信息，路径归配置；缺失降级一期 AB 内旧路径
---@return string
function XRaceConfigControl:GetDefaultCameraPath()
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.RaceConfig, "DefaultCameraPath", true)
    local value = config and config.Param and config.Param[1]
    return value
end
---@param key string
---@return XTableRaceConfig|nil
function XRaceConfigControl:GetRaceConfigById(key)
    return self:GetConfigByTabKeyAndIdKey(TableKey.RaceConfig, key)
end

--endregion

--region modelconfig  因为新框架要求配置不在存在model里。。。但是我目前又不是很想改完之前的。那就只能是先兼容两套了

local EventRecordRequestDefaultCd = 1.5 -- 小报请求冷却降级值（秒），表未导出/漏填时兜底

---@return XTableRaceActivity
function XRaceConfigControl:GetActivityById(id)
    return self._Model:GetActivityById(id)
end

---@return XTableRaceClientConfig|nil
function XRaceConfigControl:GetClintConfigById(id)
    return self._Model:GetClintConfigById(id)
end

---@return string[]|nil
function XRaceConfigControl:GetClientConfigs(id)
    local cfg = self:GetClintConfigById(id)
    if cfg then
        return cfg.Values
    end
    return nil
end

---@return string|nil
function XRaceConfigControl:GetClientConfig(id, index)
    local values = self:GetClientConfigs(id)
    if not values then
        return nil
    end
    return values[index or 1]
end

---@return number|nil
function XRaceConfigControl:GetIntClientConfig(id)
    local strValue = self:GetClientConfig(id)
    if string.IsNilOrEmpty(strValue) then
        return 0
    end
    return tonumber(strValue)
end

--- 小报请求冷却时间（秒）：距上次实际发起请求不足该时长时不重复请求｜RaceClientConfig 表 Id=EventRecordRequestCD
--- 不复用 GetIntClientConfig：漏填时它返回 0，窗口为 0 会让冷却失效
---@return number
function XRaceConfigControl:GetEventRecordRequestCd()
    local value = tonumber(self:GetClientConfig("EventRecordRequestCD"))
    if value then
        return value
    end
    XLog.Warning("[XRaceConfigControl] RaceClientConfig 缺失或非法，Id=EventRecordRequestCD，使用降级值 " .. tostring(EventRecordRequestDefaultCd))
    return EventRecordRequestDefaultCd
end

---@param rank number
---@return string|nil
function XRaceConfigControl:GetFightRankBackground(rank)
    if rank == 1 then
        return self:GetClientConfig("RankStyle1")
    elseif rank == 2 then
        return self:GetClientConfig("RankStyle2")
    elseif rank == 3 then
        return self:GetClientConfig("RankStyle3")
    else
        return self:GetClientConfig("RankStyle4")
    end
end

---@return XTableRaceHomeNews[]
function XRaceConfigControl:GetRaceHomeNewsConfigs()
    return self._Model:GetRaceHomeNewsConfigs()
end

---@return XTableRaceCharacter
function XRaceConfigControl:GetRaceCharacterById(id)
    return self._Model:GetRaceCharacterById(id)
end

---通过外部角色Id反查赛事角色Id；玩家看板角色可能未参加本期赛事，未命中属合法空态直接返回nil
---@param outCharId number 外部角色Id
---@return number|nil 赛事角色Id
function XRaceConfigControl:GetRaceCharidByOutCharID(outCharId)
    if not self._RaceCharIdByOutCharID then
        self._RaceCharIdByOutCharID = {}
        for _, config in pairs(self:GetRaceCharacterConfigs()) do
            for _, id in ipairs(config.OutCharID or table.empty) do
                if id > 0 then
                    self._RaceCharIdByOutCharID[id] = config.Id
                end
            end
        end
    end
    return self._RaceCharIdByOutCharID[outCharId]
end

---@return XTableRaceCharacter[]
function XRaceConfigControl:GetRaceCharacterConfigs()
    return self._Model:GetRaceCharacterConfigs()
end

---@return XTableRaceCharacterSkill
function XRaceConfigControl:GetRaceCharacterSkillById(id)
    return self._Model:GetRaceCharacterSkillById(id)
end

---@return XTableRaceSignalBall
function XRaceConfigControl:GetRaceSignalBallById(id)
    return self._Model:GetRaceSignalBallById(id)
end

---@return XTableRaceGuess
function XRaceConfigControl:GetRaceGuessById(id)
    return self._Model:GetRaceGuessById(id)
end

---@return XTableRaceGuessOption
function XRaceConfigControl:GetRaceGuessParamsById(id)
    return self._Model:GetRaceGuessParamsById(id)
end

---@return XTableRaceRoundClient
function XRaceConfigControl:GetRaceRoundById(id)
    return self._Model:GetRaceRoundById(id)
end

---@return XTableRaceRoundClient[]
function XRaceConfigControl:GetRaceRoundConfigs()
    return self._Model:GetRaceRoundConfigs()
end

---@return XTableRaceRoundPointGroupAuto
function XRaceConfigControl:GetRaceRoundPointGroupAutoById(id)
    return self._Model:GetRaceRoundPointGroupAutoById(id)
end

---@return XTableRaceRoundPointGroupAuto[]
function XRaceConfigControl:GetRaceRoundPointGroupAutoConfigs()
    return self._Model:GetRaceRoundPointGroupAutoConfigs()
end

---@return XTableRaceCharacterGroupAuto
function XRaceConfigControl:GetRaceCharacterGroupById(id)
    return self._Model:GetRaceCharacterGroupById(id)
end

---@return XTableRaceMap
function XRaceConfigControl:GetRaceMapById(id)
    return self._Model:GetRaceMapById(id)
end

---@return XTableRacePoint
function XRaceConfigControl:GetRacePointById(id)
    return self._Model:GetRacePointById(id)
end

---@return XTableRaceGuessType
function XRaceConfigControl:GetRaceGuessTypeById(id)
    return self._Model:GetRaceGuessTypeById(id)
end

---@return XTableRaceCharacterGrade[]
function XRaceConfigControl:GetRaceCharacterGradeConfigs()
    return self._Model:GetRaceCharacterGradeConfigs()
end

---@return XTableRaceBroadcast[]
function XRaceConfigControl:GetRaceBroadcastConfigs()
    return self._Model:GetRaceBroadcastConfigs()
end


---@return boolean
function XRaceConfigControl:IsExistEtcdConfig()
    return self._Model:IsExistEtcdConfig()
end

---@return RaceRoundEtcdConfig|nil
function XRaceConfigControl:GetEtcdRoundConfig(roundId)
    return self._Model:GetEtcdRoundConfig(roundId)
end

---@return table<number, RaceRoundEtcdConfig>|nil
function XRaceConfigControl:GetEtcdRoundConfigs()
    return self._Model:GetEtcdRoundConfigs()
end

---@return number
function XRaceConfigControl:GetResultOptionIdx(guessId, value)
    return self._Model:GetResultOptionIdx(guessId, value)
end

---@return number
function XRaceConfigControl:GetMaxCharacterGrade()
    return self._Model:GetMaxCharacterGrade()
end

---@return XTableRaceCharacterGrade|nil
function XRaceConfigControl:GetCharacterGrade(value)
    return self._Model:GetCharacterGrade(value)
end

---@return number|nil
function XRaceConfigControl:GetEliminatorOpenTime()
    return self._Model:GetEliminatorOpenTime()
end

---@return number[]
function XRaceConfigControl:GetSortRoundId()
    return self._Model:GetSortRoundId()
end

---@return XTableRaceBroadcast[]|nil
function XRaceConfigControl:GetSortBroadcasts(uiType)
    return self._Model:GetSortBroadcasts(uiType)
end

---@return number|nil
function XRaceConfigControl:GetMainRightMidShowTime()
    return self._Model:GetMainRightMidShowTime()
end

--endregion



-- 弹幕
---@return XTableRaceDanmaku
function XRaceConfigControl:GetRaceDanmakuById(id)
    return self:GetConfigByTabKeyAndIdKey(TableKey.RaceDanmaku, id)
end

---@return XTableRaceDanmaku[]
function XRaceConfigControl:GetRaceDanmakuConfigs()
    return self:GetAllConfigByTabKey(TableKey.RaceDanmaku)
end


---region 队伍配置

---@param id number
---@return XTableRaceTeam
function XRaceConfigControl:GetRaceTeamById(id)
    return self:GetConfigByTabKeyAndIdKey(TableKey.RaceTeam, id)
end

---@return XTableRaceTeam[]
function XRaceConfigControl:GetRaceTeamConfigs()
    return self:GetAllConfigByTabKey(TableKey.RaceTeam)
end

---@param characterId number
---@return XTableRaceTeam|nil
function XRaceConfigControl:GetRaceTeamByCharacterId(characterId)
    if not characterId or characterId <= 0 then
        return nil
    end
    if not self._RaceTeamByCharacterId then
        self:_InitRaceTeamByCharacterId()
    end
    return self._RaceTeamByCharacterId[characterId]
end

function XRaceConfigControl:_InitRaceTeamByCharacterId()
    ---@type table<number, XTableRaceTeam>
    local teamByCharacterId = {}
    local configs = self:GetRaceTeamConfigs()
    for _, config in pairs(configs) do
        for _, characterId in ipairs(config.Characters or table.empty) do
            if characterId > 0 then
                local previous = teamByCharacterId[characterId]
                if previous and previous.Id ~= config.Id then
                    XLog.Error(string.format("RaceTeam: character %s belongs to multiple teams (%s, %s)", characterId, previous.Id, config.Id))
                    if config.Id < previous.Id then
                        teamByCharacterId[characterId] = config
                    end
                else
                    teamByCharacterId[characterId] = config
                end
            end
        end
    end
    self._RaceTeamByCharacterId = teamByCharacterId
end

---endregion

---region 时间轴配置

--时间轴读取入场前主动请求并写入 Model 的本轮数据，不读本地表。
--本局帧索引由 FightControl + XRaceFightTimelineModel 构建。

---@return table<number,XRaceTimeLineConfigProtocol>
function XRaceConfigControl:GetRaceTimelineConfigs()
    return self._Model:GetRaceTimelineConfigs()
end

---@param id number
---@return XRaceTimeLineConfigProtocol|nil
function XRaceConfigControl:GetRaceTimelineById(id)
    return self._Model:GetRaceTimelineById(id)
end


---endregion

return XRaceConfigControl
