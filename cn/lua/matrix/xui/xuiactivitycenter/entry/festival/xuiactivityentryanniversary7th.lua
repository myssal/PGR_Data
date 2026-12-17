local XUiActivityEntryFestivalBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryFestivalBase")
-- 时间块图标靠本类自己贴（没走 XUiActivityTagComponent），取节点走 GetOrFindRawImage 的 Find 兜底
require("XCommon/XUiObjectUtil")

---@class XUiActivityEntryAnniversary7th : XUiActivityEntryFestivalBase
local XUiActivityEntryAnniversary7th = XClass(XUiActivityEntryFestivalBase, "XUiActivityEntryAnniversary7th")

-- 周年九个模块：均按 AnniversaryActivity 表中 SkipID 跳转，名字读 Activityname。
local ButtonConfigs = {
    { Name = "BtnSignin", ActivityId = XEnumConst.Anniversary.ActivityType.SignIn },
    { Name = "BtnResearch", ActivityId = XEnumConst.Anniversary.ActivityType.AnniversaryDraw },
    { Name = "BtnFourteenDay", ActivityId = XEnumConst.Anniversary.ActivityType.DayDraw },
    { Name = "BtnMemory", ActivityId = XEnumConst.Anniversary.ActivityType.RepeatChallenge },
    { Name = "Btn1stRecharge", ActivityId = XEnumConst.Anniversary.ActivityType.FirstRecharge },
    { Name = "BtnReview", ActivityId = XEnumConst.Anniversary.ActivityType.Review },
    { Name = "BtnRecall", ActivityId = XEnumConst.Anniversary.ActivityType.ReCall },
    { Name = "BtnBasicDraw", ActivityId = XEnumConst.Anniversary.ActivityType.BasicDraw },
    { Name = "BtnVideo", ActivityId = XEnumConst.Anniversary.ActivityType.Video },
}

-- 按钮 XUiButton.TxtGroupList：组0=锁定态状态文案（Disable/lock/Text），组1=模块名（Normal/Press/Disable 三态 Text）
local TXT_GROUP_LOCK = 0
local TXT_GROUP_NAME = 1

-- 有红点的按钮：与 XActivityRedNodeAnniversary7th 子节点 Key 同名
local RED_POINT_BTN_KEYS = { "BtnResearch", "BtnFourteenDay", "BtnSignin", "BtnMemory", "BtnRecall" }

local function GetAnniversaryConfig(activityId)
    local cfg = XMVCA.XAnniversary:GetActivityConfig(activityId)
    if cfg and XTool.IsNumberValid(cfg.SkipID) then
        return cfg
    end
end

-- 视频模块只在指定渠道开放，其余渠道点击无反应
local function IsVideoChannelAllowed()
    local Channel = XDataCenter.UiPcManager.Channel
    local channelId = CS.XHeroSdkAgent.GetChannelId()
    return channelId == Channel.Android       -- 18 安卓官方
        or channelId == Channel.Pc            -- 19 官方PC
        or channelId == Channel.IOS           -- 56 iOS
        or channelId == Channel.Bilibili      -- 46 B站
        or channelId == Channel.WeGame        -- 167 WeGame
        or channelId == Channel.Migration     -- 201 迁移用户入库，无实际线上渠道
end

function XUiActivityEntryAnniversary7th:OnInitExtra()
    self._ButtonState = {}
    self._RefreshElapsed = 0
    for _, config in ipairs(ButtonConfigs) do
        local btn = self[config.Name]
        if btn then
            btn:AddEventListener(function() self:_OnClick(config) end)
            -- 模块名读 AnniversaryActivity.Activityname；未绑定活动/未配名字的保留预制体文字
            local cfg = config.ActivityId and XMVCA.XAnniversary:GetActivityConfig(config.ActivityId)
            if cfg and not string.IsNilOrEmpty(cfg.Activityname) then
                btn:SetNameByGroup(TXT_GROUP_NAME, cfg.Activityname)
            end
        else
            XLog.Error("[Anniversary7th] 预制缺少按钮绑定: " .. config.Name)
        end
    end
    local timeTag = self.ComActivityTagTime
    if timeTag then
        local text = timeTag:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
        self._TimeTagText = text
        self._TimeTagIcon = XUiObjectUtil.GetOrFindRawImage(self, "IconCategory", timeTag)
        self:_RefreshTimeTagIcon()
    end
end

function XUiActivityEntryAnniversary7th:_RefreshTimeTagIcon()
    if not self._TimeTagIcon then return end
    local icon = self.Config and self.Config.TitleIcon
    local hasIcon = not string.IsNilOrEmpty(icon)
    self._TimeTagIcon.gameObject:SetActiveEx(hasIcon)
    if hasIcon then
        self._TimeTagIcon:SetRawImage(icon)
    end
end

function XUiActivityEntryAnniversary7th:OnRefreshExtra()
    if self._TimeTagText and XTool.IsNumberValid(self.Config.TemporaryShowTime) then
        local leftTime = XTimeUtil.GetLeftTimeByTimeId(self.Config.TemporaryShowTime)
        local value = XTimeUtil.IsExpired(leftTime) and ""
            -- 时间为精度最小到秒的单单位显示
            or XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
        if self._TimeTagText.text ~= value then
            self._TimeTagText.text = value
        end
    end
    local openStateChanged = false
    for _, config in ipairs(ButtonConfigs) do
        local btn = self[config.Name]
        if btn then
            local canOpen, desc = self:_GetOpenState(config)
            local last = self._ButtonState[config.Name]
            if not last or last.CanOpen ~= canOpen then
                btn:SetButtonState(canOpen and CS.UiButtonState.Normal or CS.UiButtonState.Disable)
                -- 停在界面上等到分活动开池
                openStateChanged = openStateChanged or (last ~= nil)
            end
            if not canOpen and (not last or last.Desc ~= desc) then
                btn:SetNameByGroup(TXT_GROUP_LOCK, desc)
            end
            self._ButtonState[config.Name] = { CanOpen = canOpen, Desc = desc }
        end
    end
    if openStateChanged then
        XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    end
    self:_RegisterRedPointGOs()
end

function XUiActivityEntryAnniversary7th:OnRefreshExtraRedPoint()
    if not self.Config then return end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

function XUiActivityEntryAnniversary7th:OnUpdateExtra(dt)
    self._RefreshElapsed = self._RefreshElapsed + dt
    if self._RefreshElapsed < 1 then return end
    self._RefreshElapsed = 0
    self:OnRefreshExtra()
end

-- region 红点 GO 注册（Agency 子节点接管 ReddotObj 显隐）

function XUiActivityEntryAnniversary7th:_RegisterRedPointGOs()
    if not self.Config then return end
    if self._RedPointRegistered then return end
    local agency, id, registered = XMVCA.XActivityCenter, self.Config.Id, true
    for _, key in ipairs(RED_POINT_BTN_KEYS) do
        local go = self[key] and self[key].ReddotObj
        if go then
            registered = agency:RegisterRedPointGO(id .. "." .. key, go) and registered
        end
    end
    self._RedPointRegistered = registered
    agency:ForceRefreshActivity(id)
end

function XUiActivityEntryAnniversary7th:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then return end
    if not self.Config then return end
    local agency, id = XMVCA.XActivityCenter, self.Config.Id
    for _, key in ipairs(RED_POINT_BTN_KEYS) do
        local go = self[key] and self[key].ReddotObj
        if go then
            agency:UnregisterRedPointGO(id .. "." .. key, go)
        end
    end
    self._RedPointRegistered = false
end

function XUiActivityEntryAnniversary7th:OnHideContent()
    self.Super.OnHideContent(self)
    self:_UnregisterRedPointGOs()
end

function XUiActivityEntryAnniversary7th:OnDisposeExtra()
    self:_UnregisterRedPointGOs()
end

-- endregion

function XUiActivityEntryAnniversary7th:_GetOpenState(config)
    if not config.ActivityId then
        return false, XUiHelper.GetText("CommonActivityNotStart")
    end
    local cfg = GetAnniversaryConfig(config.ActivityId)
    if not cfg then
        return false, XUiHelper.GetText("CommonActivityNotStart")
    end
    local canOpen, desc = XMVCA.XAnniversary:JudgeCanOpen(config.ActivityId)
    local activityType = XEnumConst.Anniversary.ActivityType
    if canOpen and (config.ActivityId == activityType.SignIn or config.ActivityId == activityType.DayDraw) then
        local skipCfg = XFunctionConfig.GetSkipFuncCfg(cfg.SkipID)
        local signCfg = skipCfg and XSignInConfigs.GetSignInConfig(skipCfg.ParamId)
        if not signCfg then
            return false, XUiHelper.GetText("CommonActivityNotStart")
        end
        local openLevel = signCfg.OpenLevel or 0
        if XPlayer.GetLevel() < openLevel then
            return false, XUiHelper.GetText("FubenNeedLevel", openLevel)
        end
    elseif canOpen and config.ActivityId == activityType.Review then
        canOpen, desc = XMVCA.XAnniversary:CheckHasActivityInTime()
    end
    return canOpen == true, desc or XUiHelper.GetText("CommonActivityNotStart")
end

function XUiActivityEntryAnniversary7th:_OnClick(config)
    local canOpen, desc = self:_GetOpenState(config)
    if not canOpen then
        XUiManager.TipMsg(desc)
        return
    end
    if config.ActivityId == XEnumConst.Anniversary.ActivityType.Video and not IsVideoChannelAllowed() then
        XUiManager.TipMsg(XUiHelper.GetText("AnniversaryNotOfficial"))
        return
    end
    XFunctionManager.SkipInterface(GetAnniversaryConfig(config.ActivityId).SkipID)
end

return XUiActivityEntryAnniversary7th
