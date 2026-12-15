local XRedPointAnniversarySignInRewardAny = {}
local SubConditions = {
    XRedPointConditions.Types.CONDITION_ANNIVERSARY_SIGN_IN_REWARD_THREE_DAY,
    XRedPointConditions.Types.CONDITION_ANNIVERSARY_SIGN_IN_REWARD_FOURTEEN_DAY,
}

function XRedPointAnniversarySignInRewardAny.GetSubConditions()
    return SubConditions
end

function XRedPointAnniversarySignInRewardAny.Check()
    -- ActivityBtn 整组条件共用 Once key，签到条件不使用该参数。
    return XRedPointManager.CheckConditions(SubConditions)
end

return XRedPointAnniversarySignInRewardAny
