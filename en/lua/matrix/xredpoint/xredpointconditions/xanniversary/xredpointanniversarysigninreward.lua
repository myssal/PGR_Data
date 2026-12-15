local Events

local function GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE),
        XRedPointEventElement.New(XEventId.EVENT_PLAYER_LEVEL_CHANGE),
        XRedPointEventElement.New(XEventId.EVENT_FUNCTION_OPEN_TIME_CHANGED),
        XRedPointEventElement.New(XEventId.EVENT_ETCD_TIME_CHANGE),
        XRedPointEventElement.New(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH),
        XRedPointEventElement.New(XEventId.EVENT_ACTIVITY_INFO_UPDATE),
    }
    return Events
end

---@param activityId number
local function CheckSignInReward(activityId)
    local anniversary = XMVCA.XAnniversary
    local activity = anniversary:GetActivityConfig(activityId)
    if not activity or not XTool.IsNumberValid(activity.SkipID) or anniversary:JudgeCanOpen(activityId) ~= true then
        return false
    end

    local skip = XFunctionConfig.GetSkipFuncCfg(activity.SkipID)
    if not skip or skip.Origin ~= XFunctionManager.SkipOrigin.SonSystem
            or skip.UiName ~= "UiSignBanner" or not XTool.IsNumberValid(skip.ParamId) then
        return false
    end

    -- UiSignBanner 的 ParamId 是福利配置 ID，不一定等于签到组 ID。
    local welfare = XSignInConfigs.GetWelfareConfig(skip.ParamId)
    if not welfare or welfare.FunctionType ~= XAutoWindowConfigs.AutoFunctionType.Sign
            or not XTool.IsNumberValid(welfare.SubConfigId) then
        return false
    end

    local signData = XDataCenter.SignInManager.GetSignInData(welfare.SubConfigId)
    return signData ~= nil and signData.Got == false
end

return function(activityId)
    return {
        GetSubEvents = GetSubEvents,
        Check = function()
            return CheckSignInReward(activityId)
        end,
    }
end
