
local XRedPointConditionRegression4All = {}
local SubConditions = nil

function XRedPointConditionRegression4All.GetSubConditions()
    SubConditions = SubConditions or {
        XRedPointConditions.Types.CONDITION_REGRESSION4_SIGN,
        XRedPointConditions.Types.CONDITION_REGRESSION4_PASSPORT,
        XRedPointConditions.Types.CONDITION_REGRESSION4_TASK,
        XRedPointConditions.Types.CONDITION_REGRESSION4_MAIN,
        XRedPointConditions.Types.CONDITION_REGRESSION4_SURVEY,
        XRedPointConditions.Types.CONDITION_REGRESSION4_BOOST,
    }
    return SubConditions
end 

function XRedPointConditionRegression4All.Check()
    if XMVCA.XRegression4:CheckTaskRedPoint() then
        return true
    end

    if XMVCA.XRegression4:CheckSignRedPoint() then
        return true
    end

    if XMVCA.XRegression4:CheckPassportRedPoint() then
        return true
    end

    if XMVCA.XRegression4:CheckMainRedPoint() then
        return true
    end

    -- 助力页各红点（问卷入口/双倍勤务/问卷内容）：进过助力页当天不透传到主界面
    if XMVCA.XRegression4:CheckBoostQuestMainRedPoint() then
        return true
    end

    if XMVCA.XRegression4:CheckBoostMainRedPoint() then
        return true
    end

    if XMVCA.XRegression4:CheckBoostSurveyMainRedPoint() then
        return true
    end

    return false
end

return XRedPointConditionRegression4All

