local XRedPointConditionStageMemory = {}
local Events

function XRedPointConditionStageMemory.GetSubEvents()
    if not Events then
        Events = {
            XRedPointEventElement.New(XEventId.EVENT_STAGE_MEMORY_UPDATE_RED_POINT),
            XRedPointEventElement.New(XEventId.EVENT_STAGE_MEMORY_UPDATE_REWARD),
            XRedPointEventElement.New(XEventId.EVENT_FUBEN_STAGE_SYNC),
            XRedPointEventElement.New(XEventId.EVENT_FUBEN_REFRESH_STAGE_DATA),
            XRedPointEventElement.New(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE),
            XRedPointEventElement.New(XEventId.EVENT_FUNCTION_EVENT_COMPLETE),
            XRedPointEventElement.New(XEventId.EVENT_FUNCTION_EVENT_END),
            XRedPointEventElement.New(XEventId.EVENT_PLAYER_LEVEL_CHANGE),
        }
    end
    return Events
end

function XRedPointConditionStageMemory.Check()
    return XMVCA.XStageMemory:IsShowRewardRedPoint() or XMVCA.XStageMemory:IsShowChallengeRedPoint()
end

return XRedPointConditionStageMemory
