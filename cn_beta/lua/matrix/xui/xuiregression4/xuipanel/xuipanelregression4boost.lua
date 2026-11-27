
local XRegression4EnumConst = require("XModule/XRegression4/XRegression4EnumConst")
local XUiGridRegression4Quest = require("XUi/XUiRegression4/XUiGrid/XUiGridRegression4Quest")

---@class XUiPanelRegression4Boost: XUiNode
local XUiPanelRegression4Boost = XClass(XUiNode, "XUiPanelRegression4Boost")

--- MainTaskTabControl 表中勤务页签的 TagType
local CanLiverTabTagType = 6

--region   ------------------生命周期 start-------------------
function XUiPanelRegression4Boost:OnStart()
    self.RootUi = self.Parent
    self.ViewModel = self._Control:GetMainViewModel()
    self:InitCb()
    self:InitUi()
end

function XUiPanelRegression4Boost:OnEnable()
    self._Control:MarkBoostEntered()
    self:RefreshView()
end

function XUiPanelRegression4Boost:UpdateTime()
end
--endregion------------------生命周期 finish-------------------

--region   ------------------初始化 start-------------------
function XUiPanelRegression4Boost:InitCb()
    self.Item1 = XTool.InitUiObjectByUi({}, self.GridItem1)
    self.Item2 = XTool.InitUiObjectByUi({}, self.GridItem2)
    self.Item1.BtnGo:AddEventListener(handler(self, self.OnBtnGo1Click))
    self.Item2.BtnGo:AddEventListener(handler(self, self.OnBtnGo2Click))
    self.BtnStrategy:AddEventListener(handler(self, self.OnBtnStrategyClick))
    self.BtnTeam:AddEventListener(handler(self, self.OnBtnTeamClick))
end

function XUiPanelRegression4Boost:InitUi()
    local surveyIds = self._Control:GetSurveyCfgIds() or {}
    local questUis = { self.GridQuest1, self.GridQuest2 }
    for i, surveyId in ipairs(surveyIds) do
        if questUis[i] then
            local cfg = self._Control:GetSurveyCfgById(surveyId)
            XUiGridRegression4Quest.New(questUis[i], self, cfg)
        end
    end

    --双倍次数：属性绑定，服务端推送到达时自动刷新
    self.RootUi:BindViewModelPropertyToObj(self.ViewModel, function()
        self:RefreshDoubleItem()
    end, "_DoubleUsedTimes")
end
--endregion------------------初始化 finish-------------------

--region   ------------------数据刷新 start-------------------
function XUiPanelRegression4Boost:RefreshView()
    self:RefreshDoubleItem()
    self:RefreshCanLiverItem()
    self:RefreshStrategyTeam()
end

function XUiPanelRegression4Boost:RefreshDoubleItem()
    local maxTimes = 0
    local doubleList = self._Control:GetDoubleList(self.ViewModel:GetProperty("_Id")) or {}
    for _, cfg in ipairs(doubleList) do
        maxTimes = math.max(maxTimes, cfg.DoubleTimes)
    end
    local usedTimes = self.ViewModel:GetDoubleUsedTimes(XRegression4EnumConst.DoubleType.RepeatChallengeMultiReward)
    local leftTimes = math.max(maxTimes - usedTimes, 0)

    self.Item1.TxtName.text = self._Control:GetClientConfigValue("BoostDoubleTitle", 1) or ""
    self.Item1.TxtNum.text = XUiHelper.GetText("Regression4BoostDoubleNumPrefix", leftTimes, maxTimes)
    self:RefreshGoButton(self.Item1.BtnGo, usedTimes >= maxTimes, "BoostDoubleEndText")
    self.Item1.BtnGo:ShowReddot(leftTimes > 0)
end

function XUiPanelRegression4Boost:RefreshCanLiverItem()
    local finishCount, totalCount = self:GetCanLiverTaskCount()

    self.Item2.TxtName.text = self._Control:GetClientConfigValue("BoostCanLiverTitle", 1) or ""
    self.Item2.TxtNum.text = XUiHelper.GetText("Regression4BoostCanLiverNumPrefix", finishCount, totalCount)
    self:RefreshGoButton(self.Item2.BtnGo, finishCount >= totalCount, "BoostCanLiverEndText")
    local isItemReachMax = XMVCA.XItemRestrict:IsAllItemsReachMax(XEnumConst.ItemRestrict.Type.DrawCanLiver)
    self.Item2.BtnGo:ShowReddot(finishCount < totalCount and not isItemReachMax)
end

---@return number, number 已完成数, 总数
function XUiPanelRegression4Boost:GetCanLiverTaskCount()
    local tasks = self._Control:GetCanLiverTaskList()

    local finishCount = 0
    local finishState = XDataCenter.TaskManager.TaskState.Finish
    for _, task in ipairs(tasks) do
        if task.State == finishState then
            finishCount = finishCount + 1
        end
    end

    return finishCount, #tasks
end

function XUiPanelRegression4Boost:RefreshGoButton(btn, isDisable, endTextKey)
    btn:SetDisable(isDisable, not isDisable)
    local textKey = isDisable and endTextKey or "BoostGoText"
    btn:SetNameByGroup(0, self._Control:GetClientConfigValue(textKey, 1) or "")
end

function XUiPanelRegression4Boost:RefreshStrategyTeam()
    self.StrategySkipId = self:GetEntrySkipId("StrategySkipId")
    self.TeamSkipId = self:GetEntrySkipId("TeamSkipId")
    local showStrategy = XTool.IsNumberValid(self.StrategySkipId)
    local showTeam = XTool.IsNumberValid(self.TeamSkipId)
    self.PanelQuestionnai.gameObject:SetActiveEx(showStrategy and showTeam)
    self.BtnStrategy.gameObject:SetActiveEx(showStrategy)
    self.BtnTeam.gameObject:SetActiveEx(showTeam)
    -- 两个入口都隐藏时仅剩问卷，标题去掉“与攻略”
    self.TxtTitle.text = (showStrategy or showTeam)
            and XUiHelper.GetText("Regression4BoostSurveyTitle")
            or XUiHelper.GetText("Regression4BoostSurveyOnlyText")
end

--- 入口跳转 Id：仅官服配置生效，渠道服与海外服一律不展示
---@return number|nil
function XUiPanelRegression4Boost:GetEntrySkipId(configKey)
    if not self:IsOfficialChannel() then
        return nil
    end
    return tonumber(self._Control:GetClientConfigValue(configKey, 1))
end

-- 官服渠道：Android(18) / iOS(56) / PC(19)，其余渠道与海外均不展示
function XUiPanelRegression4Boost:IsOfficialChannel()
    if XOverseaManager.IsOverSeaRegion() then
        return false
    end
    local channelId = CS.XHeroSdkAgent.GetChannelId()
    return channelId == XDataCenter.UiPcManager.Channel.Android
        or channelId == XDataCenter.UiPcManager.Channel.IOS
        or channelId == XDataCenter.UiPcManager.Channel.Pc
end
--endregion------------------数据刷新 finish-------------------

--region   ------------------事件回调 start-------------------
function XUiPanelRegression4Boost:OnBtnGo1Click()
    local skipId = tonumber(self._Control:GetClientConfigValue("BoostDoubleSkipId", 1))
    if XTool.IsNumberValid(skipId) then
        XFunctionManager.SkipInterface(skipId)
    end
end

function XUiPanelRegression4Boost:OnBtnGo2Click()
    local index = self:GetCanLiverTabIndex()
    if XTool.IsNumberValid(index) then
        XLuaUiManager.Open("UiTask", index)
    end
end

---@return number 勤务页签在排序配置中的下标
function XUiPanelRegression4Boost:GetCanLiverTabIndex()
    local tabCfgs = XTaskConfig.GetMainTaskTabControlTemplateSortList() or {}
    for index, cfg in ipairs(tabCfgs) do
        if cfg.TagType == CanLiverTabTagType then
            return index
        end
    end
end

function XUiPanelRegression4Boost:OnBtnStrategyClick()
    if XTool.IsNumberValid(self.StrategySkipId) then
        XFunctionManager.SkipInterface(self.StrategySkipId)
    end
end

function XUiPanelRegression4Boost:OnBtnTeamClick()
    if XTool.IsNumberValid(self.TeamSkipId) then
        XFunctionManager.SkipInterface(self.TeamSkipId)
    end
end
--endregion------------------事件回调 finish-------------------

return XUiPanelRegression4Boost
