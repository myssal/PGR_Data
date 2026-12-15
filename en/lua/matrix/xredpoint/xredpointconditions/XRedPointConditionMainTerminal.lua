local XRedPointConditionMainTerminal = {}
local subConditions = nil
local subEvent = nil

-- IsBtnSceneSettingShow 配置为 1 时显示场景设置（待机）按钮，口径与 XUiMainTerminal:RefreshSubMenu 一致
local SceneSettingShowConfigValue = 1
local SceneSettingShowConfigKey = "IsBtnSceneSettingShow"

---@class XRedPointConditionMainTerminalButtonDef 二级菜单按钮的红点定义
---@field Conditions string[] 按钮自身的红点条件（任一命中即亮）
---@field HideByFunction string|nil 受该功能屏蔽控制（XFunctionManager.CheckFunctionFitter）
---@field HideInReview boolean|nil 提审模式下隐藏（XUiManager.IsHideFunc）
---@field HideInAndroidReview boolean|nil Android 远端提审开关隐藏（CS.XRemoteConfig.IsHideFuncAndroid）
---@field HideWhenClosed boolean|nil 功能未开放时隐藏（XFunctionManager.JudgeCanOpen）
---@field IsCustomShown (fun(): boolean)|nil 额外显隐判定

local buttonDefs = nil

local function IsSceneSettingEnabled()
    return CS.XGame.ClientConfig:GetInt(SceneSettingShowConfigKey) == SceneSettingShowConfigValue
end

-- 二级菜单按钮的红点：一行一个按钮，条件与显隐都取自按钮自身的口径，
-- 按钮不显示时不参与聚合，避免外层点亮却在二级菜单里找不到对应按钮
local function GetButtonDefs()
    if buttonDefs then
        return buttonDefs
    end

    local Types = XRedPointConditions.Types
    local FunctionName = XFunctionManager.FunctionName

    buttonDefs = {
        {
            -- 公告（BtnNotice）
            Conditions = { Types.CONDITION_MAIN_NOTICE },
            HideInReview = true,
        },
        {
            -- 邮件（BtnMail）
            Conditions = { Types.CONDITION_MAIN_MAIL },
            HideByFunction = FunctionName.Mail,
            HideInReview = true,
        },
        {
            -- 好友（BtnSocial）
            Conditions = { Types.CONDITION_MAIN_FRIEND },
            HideByFunction = FunctionName.SocialFriend,
            HideInReview = true,
            HideWhenClosed = true,
        },
        {
            -- 设置（BtnSet）
            Conditions = { Types.CONDITION_MAIN_SET },
            HideByFunction = FunctionName.Setting,
        },
        {
            -- 指导/师徒（BtnMentor）
            Conditions = {
                Types.CONDITION_MENTOR_APPLY_RED,
                Types.CONDITION_MENTOR_REWARD_RED,
                Types.CONDITION_MENTOR_TASK_RED,
            },
            HideByFunction = FunctionName.MentorSystem,
            HideInReview = true,
            HideWhenClosed = true,
        },
        {
            -- 待机（BtnScreen）
            Conditions = { Types.CONDITION_SCENE_SETTING, Types.CONDITION_UI_SKIN_NEW },
            HideInReview = true,
            IsCustomShown = IsSceneSettingEnabled,
        },
        {
            -- 远端动态菜单列表（GroupBtnLayout2 运营条目）
            Conditions = { Types.CONDITION_SUBMENU_NEW_NOTICES },
            HideInReview = true,
            HideInAndroidReview = true,
        },
    }
    return buttonDefs
end

local function IsButtonShown(buttonDef)
    if buttonDef.HideInReview and XUiManager.IsHideFunc then
        return false
    end

    if buttonDef.HideInAndroidReview and CS.XRemoteConfig.IsHideFuncAndroid then
        return false
    end

    if buttonDef.HideByFunction and XFunctionManager.CheckFunctionFitter(buttonDef.HideByFunction) then
        return false
    end

    if buttonDef.HideWhenClosed and not XFunctionManager.JudgeCanOpen(buttonDef.HideByFunction) then
        return false
    end

    if buttonDef.IsCustomShown and not buttonDef.IsCustomShown() then
        return false
    end

    return true
end

function XRedPointConditionMainTerminal.GetSubEvents()
    subEvent = subEvent or {
        XRedPointEventElement.New(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE),
    }
    return subEvent
end

function XRedPointConditionMainTerminal.GetSubConditions()
    if not subConditions then
        subConditions = {}
        for _, buttonDef in ipairs(GetButtonDefs()) do
            for _, condition in ipairs(buttonDef.Conditions) do
                table.insert(subConditions, condition)
            end
        end
    end
    return subConditions
end

function XRedPointConditionMainTerminal.Check()
    for _, buttonDef in ipairs(GetButtonDefs()) do
        if IsButtonShown(buttonDef) and XRedPointManager.CheckConditions(buttonDef.Conditions) then
            return true
        end
    end
    return false
end

return XRedPointConditionMainTerminal
