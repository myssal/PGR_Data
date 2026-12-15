
---@class XRegression4Agency : XAgency
---@field private _Model XRegression4Model
local XRegression4Agency = XClass(XAgency, "XRegression4Agency", true)
-- 配置查询部分类
XClassPartialRequire("XModule/XRegression4/XRegression4AgencyConfig", "XRegression4Agency")

local XRegression4EnumConst = require("XModule/XRegression4/XRegression4EnumConst")

local Version = "Version200"

local PassportRedPoint = "PassportRedPoint"
local GiftShopRedPoint = "GiftShopRedPoint"
local ShopRedPoint = "ShopRedPoint"
local TaskRedPoint = "TaskRedPoint"
local SignRedPoint = "SignRedPoint"
local BoostQuestClicked = "BoostQuestClicked"

local SecondsPerDay = 24 * 60 * 60

-- 助力红点的每日刷新点：凌晨 4 点
local BoostResetClock = 4

local function GetCookiesKey(self, key)
    local activityId = 0
    local viewModel = self._Model:GetMainViewModel()
    if viewModel then
        activityId = viewModel:GetProperty("_Id")
    end
    return string.format("Regression4_%s_%s_%s_%s", XPlayer.Id, activityId, key, Version)
end

function XRegression4Agency:OnInit()
    -- 初始化配置表（Agency 常驻，表与 Agency 生命周期一致）
    self:InitConfig()
end

function XRegression4Agency:InitRpc()
    -- 登录/活动状态改变 下发
    XRpc.NotifyRegression4Data = handler(self, self.OnNotifyData)
    -- 推送签到数据
    XRpc.NotifyRegression4SignInData = handler(self, self.OnNotifySignData)
    -- 通知触发回流立即发放的奖励
    XRpc.NotifyRegression4TriggerReward = handler(self, self.OnNotifyTriggerReward)
    -- 通知双倍次数变化
    XRpc.NotifyRegression4DoubleData = handler(self, self.OnNotifyDoubleData)
    -- 通知通行证自动领取任务奖励列表
    XRpc.NotifyRegression4PassportAutoGetTaskReward = handler(self, self.OnNotifyAutoReward)
    -- 通知战令基础信息
    XRpc.NotifyRegression4PassportBaseInfo = handler(self, self.OnNotifyPassportData)
    -- 推送问卷数据
    XRpc.NotifyRegression4SurveyData = handler(self, self.OnNotifySurveyData)
end

function XRegression4Agency:InitEvent()
    -- 跨 Agency 事件注册（当前无）
end

--region   ------------------RPC Notify start-------------------

--- 登录/活动状态改变 下发
---@param notifyData Server.XRegression4DataDb
function XRegression4Agency:OnNotifyData(notifyData)
    self._Model:UpdateLoginData(notifyData)
    XEventManager.DispatchEvent(XEventId.EVENT_REGRESSION4_ACTIVITY_STATUS_CHANGE)
end

--- 推送签到数据
function XRegression4Agency:OnNotifySignData(signData)
    if not self:IsOpen() then
        return
    end
    local viewModel = self._Model:GetMainViewModel():GetProperty("_SignViewModel")
    viewModel:SetSignTimes(signData.SigninTimes)
    viewModel:ReceiveMultiSign(signData.Rewards)
    XEventManager.DispatchEvent(XEventId.EVENT_REGRESSION4_SIGN_STATUS_CHANGE)
end

--- 通知触发回流立即发放的奖励
---@param data Server.NotifyRegression4TriggerReward
function XRegression4Agency:OnNotifyTriggerReward(data)
    if not self:IsOpen() then
        return
    end
    self._Model:SetTriggerRewardList(data.RewardList)
end

--- 通知双倍次数变化（增量，只带变化的类型）
---@param data Server.NotifyRegression4DoubleData
function XRegression4Agency:OnNotifyDoubleData(data)
    if not self:IsOpen() then
        return
    end
    self._Model:SetDoubleUsedTimes(data.Type, data.UsedTimes)
    XEventManager.DispatchEvent(XEventId.EVENT_REGRESSION4_DOUBLE_STATUS_CHANGE)
end

--- 通知战令基础信息
function XRegression4Agency:OnNotifyPassportData(data)
    if not self:IsOpen() then
        return
    end
    local baseInfo = data.BaseInfo
    if not baseInfo then
        return
    end
    local viewModel = self._Model:GetMainViewModel():GetProperty("_PassportViewModel")
    viewModel:SetProperty("_Level", baseInfo.Level)
    viewModel:SetAccumulated(baseInfo.Exp)
end

--- 推送问卷数据
function XRegression4Agency:OnNotifySurveyData(data)
    if not self:IsOpen() then
        return
    end
    local activeSurveyData = data.SurveyData
    if not activeSurveyData then
        return
    end
    local activeSurveyList = activeSurveyData.ActiveSurveyList
    if not activeSurveyList then
        return
    end
    ---@type XRegression4Survey
    local viewModel = self._Model:GetMainViewModel():GetProperty("_SurveyViewModel")
    for _, v in pairs(activeSurveyList) do
        viewModel:AddSurveyData(v)
    end
end

--- 通知通行证自动领取任务奖励列表
---@param data Server.NotifyRegression4PassportAutoGetTaskReward
function XRegression4Agency:OnNotifyAutoReward(data)
    if not self:IsOpen() then
        return
    end
    local viewModel = self._Model:GetMainViewModel()
    local oldList = viewModel:GetProperty("_AutoRewardList")
    if not XTool.IsTableEmpty(oldList) then
        oldList = appendArray(oldList, data.RewardList)
    else
        oldList = data.RewardList
    end
    viewModel:SetProperty("_AutoRewardList", oldList)
end

--endregion------------------RPC Notify finish------------------

--region   ------------------状态查询 start-------------------

---@return XRegression4
function XRegression4Agency:GetMainViewModel()
    return self._Model:GetMainViewModel()
end

function XRegression4Agency:IsOpen()
    return self._Model:IsOpen()
end

---@return boolean
function XRegression4Agency:HasSignRewardToReceive()
    if not self:IsOpen() then
        return false
    end
    local viewModel = self:GetMainViewModel()
    local signViewModel = viewModel and viewModel:GetSignViewModel()
    return signViewModel ~= nil and signViewModel:CheckHasReward()
end

--- 最后一档有奖励的等级。
---@param passportId number
---@return number
local function GetLastPassportRewardLevel(self, passportId)
    local lastRewardLevel = 0
    for _, rewards in pairs(self:GetPassportRewardInfos(passportId) or table.empty) do
        for level in pairs(rewards) do
            if level > lastRewardLevel then
                lastRewardLevel = level
            end
        end
    end
    return lastRewardLevel
end

---@return number accumulated
---@return number totalExp
function XRegression4Agency:GetPassportEntryProgress()
    if not self:IsOpen() then
        return 0, 0
    end
    local viewModel = self._Model:GetMainViewModel()
    local passport = viewModel and viewModel:GetPassportViewModel()
    if not passport then
        return 0, 0
    end
    local accumulated = passport:GetProperty("_Accumulated") or 0
    local passportId = passport:GetProperty("_Id")
    if not XTool.IsNumberValid(passportId) then
        return accumulated, 0
    end
    local lastRewardLevel = GetLastPassportRewardLevel(self, passportId)
    for _, info in ipairs(self:GetPassportLevelInfos(passportId) or table.empty) do
        if info.Level == lastRewardLevel then
            return accumulated, info.TotalExp or 0
        end
    end
    return accumulated, 0
end

--- 战令最后一档奖励是否已领取（免费轨）
---@return boolean
function XRegression4Agency:IsPassportLastRewardReceived()
    local viewModel = self._Model:GetMainViewModel()
    local passport = viewModel and viewModel:GetPassportViewModel()
    if not passport then
        return false
    end
    local passportId = passport:GetProperty("_Id")
    if not XTool.IsNumberValid(passportId) then
        return false
    end
    local lastRewardLevel = GetLastPassportRewardLevel(self, passportId)
    if lastRewardLevel <= 0 then
        return false
    end
    for _, typeInfo in ipairs(self:GetPassportTypeInfos(passportId) or table.empty) do
        if typeInfo.IsFree then
            local rewardInfo = self:GetPassportRewardInfo(passportId, typeInfo.Id, lastRewardLevel)
            return passport:CheckReceive(rewardInfo.Id, typeInfo.Id) == true
        end
    end
    return false
end

--- 回归活动状态, 1 开放 0 关闭
---@param activityId number 活动Id,可选参数，不填则判断当期
---@return number
function XRegression4Agency:ActivityState(activityId)
    if not XTool.IsNumberValid(activityId) then
        return self:IsOpen() and 1 or 0
    end
    if not self:IsOpen() then
        return 0
    end
    return self._Model:GetMainViewModel():GetProperty("_Id") == tonumber(activityId) and 1 or 0
end

--- 倒计时文本（主界面入口用）
function XRegression4Agency:GetLeftTime()
    local viewModel = self._Model:GetMainViewModel()
    return XUiHelper.GetTime(viewModel:GetLeftTime(), XUiHelper.TimeFormatType.ACTIVITY)
end

--- 复刷关双倍奖励次数：总次数与已消耗次数
---@return number, number 总次数, 已消耗次数
function XRegression4Agency:GetRepeatChallengeDoubleTimes()
    local viewModel = self._Model:GetMainViewModel()
    if not viewModel then
        return 0, 0
    end
    local totalTimes = 0
    for _, cfg in ipairs(self:GetDoubleList(viewModel:GetProperty("_Id")) or table.empty) do
        totalTimes = math.max(totalTimes, cfg.DoubleTimes)
    end
    local usedTimes = viewModel:GetDoubleUsedTimes(XRegression4EnumConst.DoubleType.RepeatChallengeMultiReward)
    return totalTimes, usedTimes
end

--- 回归的额外勤务任务
--- 因为不是限时任务配TaskTimeLimit会起不来服，只能按 Task.tab.GroupId 反查
---@param refTaskDatas table|nil 复用表
---@return table
function XRegression4Agency:GetCanLiverTaskList(refTaskDatas)
    refTaskDatas = refTaskDatas or {}

    if not self:IsOpen() then
        return refTaskDatas
    end

    local groupId = tonumber(self:GetClientConfigValue("CanLiverTaskGroupId", 1))
    if not XTool.IsNumberValid(groupId) then
        return refTaskDatas
    end

    return XDataCenter.TaskManager.GetTaskListByGroupId(groupId, refTaskDatas)
end

--- 该勤务任务是否是回归注入的（与 GetCanLiverTaskList 同一个组）
---@param taskId number
---@return boolean
function XRegression4Agency:IsCanLiverTask(taskId)
    local groupId = tonumber(self:GetClientConfigValue("CanLiverTaskGroupId", 1))
    return XTool.IsNumberValid(groupId) and XTaskConfig.GetTaskGroupId(taskId) == groupId
end

--- 回归活动剩余秒数（勤务页格子倒计时用）
---@return number
function XRegression4Agency:GetLeftSeconds()
    local viewModel = self._Model:GetMainViewModel()
    if not viewModel then
        return 0
    end
    return viewModel:GetLeftTime()
end

--- 助力入口是否已到解锁日
---@param cfg XTableRegression4Survey
---@return boolean
function XRegression4Agency:IsBoostQuestUnLock(cfg)
    local viewModel = self._Model:GetMainViewModel()
    if not viewModel or not cfg.OpenDay then
        return false
    end
    local beginTime = viewModel:GetProperty("_BeginTime")
    return XTime.GetServerNowTimestamp() >= beginTime + cfg.OpenDay * SecondsPerDay
end

--- 助力入口是否已点击过跳转
---@param questId number
---@return boolean
function XRegression4Agency:IsBoostQuestClicked(questId)
    return XSaveTool.GetData(GetCookiesKey(self, BoostQuestClicked .. tostring(questId))) == true
end

---@param questId number
function XRegression4Agency:MarkBoostQuestClicked(questId)
    XSaveTool.SaveData(GetCookiesKey(self, BoostQuestClicked .. tostring(questId)), true)
end

--- 助力页双倍/勤务红点：双倍还有剩余次数，或勤务任务未全部完成
---@return boolean
function XRegression4Agency:CheckBoostItemRedPoint()
    if not self:IsOpen() then
        return false
    end
    local totalTimes, usedTimes = self:GetRepeatChallengeDoubleTimes()
    if totalTimes - usedTimes > 0 then
        return true
    end
    if XMVCA.XItemRestrict:IsAllItemsReachMax(XEnumConst.ItemRestrict.Type.DrawCanLiver) then
        return false
    end
    local finishState = XDataCenter.TaskManager.TaskState.Finish
    for _, task in ipairs(self:GetCanLiverTaskList()) do
        if task.State ~= finishState then
            return true
        end
    end
    return false
end

--- 助力页签红点：问卷/攻略入口未点击，或双倍/勤务未完成
---@return boolean
function XRegression4Agency:CheckBoostTabRedPoint()
    return self:CheckBoostQuestRedPoint() or self:CheckBoostItemRedPoint()
end

--- 主界面入口的双倍/勤务/问卷红点：今天未进入过助力页才亮（进入后当天暂时消除）
---@param hasRedPoint boolean 原始红点亮否
---@return boolean
function XRegression4Agency:CheckBoostMainRedPointBy(hasRedPoint)
    if not hasRedPoint then
        return false
    end
    local expireTime = XSaveTool.GetData(self:GetBoostEnterDailyKey()) or 0
    return XTime.GetServerNowTimestamp() >= expireTime
end

--- 主界面入口的双倍/勤务红点
---@return boolean
function XRegression4Agency:CheckBoostMainRedPoint()
    return self:CheckBoostMainRedPointBy(self:CheckBoostItemRedPoint())
end

--- 主界面入口的问卷内容红点
---@return boolean
function XRegression4Agency:CheckBoostSurveyMainRedPoint()
    return self:CheckBoostMainRedPointBy(self:CheckSurveyRedPoint())
end

---@return string
function XRegression4Agency:GetBoostEnterDailyKey()
    local viewModel = self._Model:GetMainViewModel()
    local activityId = viewModel and viewModel:GetProperty("_Id") or 0
    return string.format("Regression4BoostEnter_%s_%s", XPlayer.Id, activityId)
end

--- 标记进入过助力页：红点存续到下一个凌晨 4 点
function XRegression4Agency:MarkBoostEntered()
    if not self:IsOpen() then
        return
    end
    local key = self:GetBoostEnterDailyKey()
    if not self:CheckBoostMainRedPointBy(true) then
        return
    end
    XSaveTool.SaveData(key, XTime.GetServerNextTargetTime(BoostResetClock))
    XEventManager.DispatchEvent(XEventId.EVENT_REGRESSION4_BOOST_ENTER)
end

--- 助力问卷是否已完成
---@param questId number
---@return boolean
function XRegression4Agency:IsBoostQuestAchieve(questId)
    local surveyViewModel = self._Model:GetMainViewModel():GetProperty("_SurveyViewModel")
    local cfg = self:GetSurveyCfgById(questId)
    local taskId = surveyViewModel:GetSurveyTaskIdBySurveyId(questId) or cfg.TaskId
    return XTool.IsNumberValid(taskId) and XDataCenter.TaskManager.CheckTaskFinished(taskId)
end

--- 助力入口红点：任一已解锁、未完成且未点击过跳转
---@return boolean
function XRegression4Agency:CheckBoostQuestRedPoint()
    if not self:IsOpen() then
        return false
    end
    local activityId = self._Model:GetMainViewModel():GetProperty("_Id")
    for _, questId in ipairs(self:GetSurveyCfgIds() or table.empty) do
        local cfg = self:GetSurveyCfgById(questId)
        if cfg.ActivityId == activityId
                and self:IsBoostQuestUnLock(cfg)
                and not self:IsBoostQuestAchieve(questId)
                and not self:IsBoostQuestClicked(questId) then
            return true
        end
    end
    return false
end

--- 主界面入口的问卷入口红点
---@return boolean
function XRegression4Agency:CheckBoostQuestMainRedPoint()
    return self:CheckBoostMainRedPointBy(self:CheckBoostQuestRedPoint())
end

--endregion------------------状态查询 finish------------------

--region   ------------------入口/CG start-------------------

--- 播放回归CG，播完回调（已播过则直接回调）
function XRegression4Agency:PlayStory(cb)
    local viewModel = self._Model:GetMainViewModel()
    if not viewModel then
        -- 无活动数据时不播CG
        XLog.Error("[XRegression4] PlayStory: viewModel 为空，跳过播放回归CG")
        return
    end
    if viewModel:IsClientSeeReward() then
        if cb then cb() end
        return
    end
    local storyId = viewModel:GetStoryId()
    XDataCenter.MovieManager.PlayMovie(storyId, function()
        XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_REFRESH_SCENE_LIGHTING)
        if cb then cb() end
    end, nil, false, false)
end

--- Ui入口
---@param activityType number|nil
function XRegression4Agency:EnterUiMain(activityType)
    if not self:IsOpen() then
        return
    end
    --活动分包资源检测
    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    self:PlayStory(function()
        XLuaUiManager.Open("UiRegression4Activity", activityType)
    end)
end

--- 活动结束
function XRegression4Agency:OnActivityEnd()
    if self:IsOpen() then
        return
    end
    local uiNameList = { "UiRegression4Activity", "UiRegression4AutoWindow", "UiRegression4Tips" }
    --处于玩法界面内
    for _, uiName in ipairs(uiNameList) do
        if XLuaUiManager.IsUiShow(uiName) then
            XLuaUiManager.RunMain()
            XUiManager.TipText("CommonActivityEnd")
            return
        end
    end
    --通过玩法跳转到其他界面
    for _, uiName in ipairs(uiNameList) do
        if XLuaUiManager.IsUiLoad(uiName) then
            XLuaUiManager.Remove(uiName)
        end
    end
end

--endregion------------------入口/CG finish------------------

--region   ------------------红点 start-------------------

local function CheckTabActivityLocalRedPoint(self, key)
    return XSaveTool.GetData(GetCookiesKey(self, key))
end

local function MarkabActivityLocalRedPoint(self, key)
    XSaveTool.SaveData(GetCookiesKey(self, key), true)
end

function XRegression4Agency:CheckPassportLocalRedPointData()
    return CheckTabActivityLocalRedPoint(self, PassportRedPoint)
end

function XRegression4Agency:CheckShopLocalRedPointData()
    return CheckTabActivityLocalRedPoint(self, ShopRedPoint)
end

function XRegression4Agency:CheckTaskLocalRedPointData()
    return CheckTabActivityLocalRedPoint(self, TaskRedPoint)
end

function XRegression4Agency:CheckSignLocalRedPointData()
    return CheckTabActivityLocalRedPoint(self, SignRedPoint)
end

function XRegression4Agency:CheckGiftShopRedPointData()
    return CheckTabActivityLocalRedPoint(self, GiftShopRedPoint)
end

function XRegression4Agency:MarkPassportLocalRedPointData()
    MarkabActivityLocalRedPoint(self, PassportRedPoint)
end

function XRegression4Agency:MarkShopLocalRedPointData()
    MarkabActivityLocalRedPoint(self, ShopRedPoint)
end

function XRegression4Agency:MarkTaskLocalRedPointData()
    MarkabActivityLocalRedPoint(self, TaskRedPoint)
end

function XRegression4Agency:MarkSignLocalRedPointData()
    MarkabActivityLocalRedPoint(self, SignRedPoint)
end

function XRegression4Agency:MarkGiftShopRedPointData()
    MarkabActivityLocalRedPoint(self, GiftShopRedPoint)
end

local function CheckRedPointBase(self)
    return self:IsOpen()
end

function XRegression4Agency:CheckMainRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    -- v4.5 回归活动中主页红点不再包含礼品商城
    return false
end

function XRegression4Agency:CheckTaskRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    if not self:CheckTaskLocalRedPointData() then
        return true
    end
    local taskViewModel = self._Model:GetMainViewModel():GetProperty("_TaskVideModel")
    local taskIds = taskViewModel:GetAchievedTaskList()
    return not XTool.IsTableEmpty(taskIds)
end

function XRegression4Agency:CheckSignRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    if not self:CheckSignLocalRedPointData() then
        return true
    end
    local signVideModel = self._Model:GetMainViewModel():GetProperty("_SignViewModel")
    return signVideModel:CheckHasReward()
end

function XRegression4Agency:CheckPassportRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    if not self:CheckPassportLocalRedPointData() then
        return true
    end
    local passportViewModel = self._Model:GetMainViewModel():GetProperty("_PassportViewModel")
    return passportViewModel:IsRewardsAvailable()
end

function XRegression4Agency:CheckShopRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    if not XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ShopCommon) then
        return false
    end
    if not self:CheckShopLocalRedPointData() then
        return true
    end
    return false
end

function XRegression4Agency:CheckSurveyRedPoint()
    if not CheckRedPointBase(self) then
        return false
    end
    ---@type XRegression4Survey
    local surveyViewModel = self._Model:GetMainViewModel():GetProperty("_SurveyViewModel")
    if surveyViewModel:CheckHasAnySurvey() and not surveyViewModel:CheckHasFinished() then
        return XMVCA.XDailyReset:CheckDailyRedPoint(self:GetSurveyDailyRedPointKey())
    end
    return false
end

function XRegression4Agency:GetSurveyDailyRedPointKey()
    return 'Regression4Survey' .. XPlayer.Id
end

--endregion------------------红点 finish------------------

return XRegression4Agency
