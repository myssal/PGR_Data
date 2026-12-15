---复刷关双倍奖励可领提示（活动中心入口条目红点）
---口径：双倍奖励活动开启 且 还有可用双倍次数；玩家点开条目当天不再亮，到每日重置点自动重亮
---日界用游戏真实重置时刻（0 点 + DailyResetTimestamp）；XMVCA.XDailyReset:GetDayZero 返回的是当日 0 点，
---比真实重置早一个偏移量，直接用它会让红点在重置前几小时就亮，故这里自己算"刷新日"
local XRedPointConditionRepeatChallengeDoubleReward = {}

local SAVE_KEY_PREFIX = "RepeatChallengeDoubleRewardEnter"

---每日重置相对当日 0 点的偏移（配置 DailyResetTimestamp）：真实重置时刻 = 0 点 + 本偏移
---不能用 XMVCA.XDailyReset:GetDayZero，那是当日 0 点，会让红点在重置前就重亮
local RESET_SPAN = CS.XGame.Config:GetInt("DailyResetTimestamp")

local Events = nil
function XRedPointConditionRepeatChallengeDoubleReward.GetSubEvents()
    Events = Events or {
        -- 登录数据就绪 / 跨天 / 双倍次数消耗后都立刻重算
        XRedPointEventElement.New(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE),
        XRedPointEventElement.New(XEventId.EVENT_DAILY_RESET),
        XRedPointEventElement.New(XEventId.EVENT_REPEAT_CHALLENGE_MULTI_REWARD_CHANGED),
    }
    return Events
end

---@return string
local function GetSaveKey()
    return SAVE_KEY_PREFIX .. "_" .. XPlayer.Id
end

---当前刷新日的起点：把时间往回拨一个重置偏移再取游戏日期 0 点
---该值只在每日重置那一刻变化，可当"今天"的指纹用
---@return number
local function GetResetDayZero()
    return CS.XDateUtil.GetGameDateTime(XTime.GetServerNowTimestamp() - RESET_SPAN).Date:ToTimestamp()
end

---@return boolean
function XRedPointConditionRepeatChallengeDoubleReward.Check()
    if XDataCenter.FubenRepeatChallengeManager.GetMultiRewardRemainCount() <= 0 then
        return false
    end

    return XSaveTool.GetData(GetSaveKey()) ~= GetResetDayZero()
end

---点开活动条目时调：本次刷新日内不再亮
---次数已用光时不写：否则服务端当天补发次数（购买/签到/任务）会让红点当天都不亮
function XRedPointConditionRepeatChallengeDoubleReward.MarkRead()
    if XDataCenter.FubenRepeatChallengeManager.GetMultiRewardRemainCount() <= 0 then
        return
    end

    local key = GetSaveKey()
    local dayZero = GetResetDayZero()
    if XSaveTool.GetData(key) ~= dayZero then
        XSaveTool.SaveData(key, dayZero)
    end
end

return XRedPointConditionRepeatChallengeDoubleReward
