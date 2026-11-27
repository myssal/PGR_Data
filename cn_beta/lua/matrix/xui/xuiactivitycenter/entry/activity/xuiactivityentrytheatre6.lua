local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

-- Theatre6Reward.tab 的 C# 映射类（路径由主表 SubTablePath 字段配置，配置驱动）
-- 该表是 Theatre6 模块私有表，跨模块经 XMVCA.XTheatre6 读取会触发 control ref 检查（活动中心未开 Theatre6 UI 时无 ref）
-- 改由活动中心 control 自己注册读（ActivityCenter control 有 view ref，且注册 CacheType 非 Private，不触发检查）
local THEATRE6_REWARD_TABLE = "XTableTheatre6Reward"
local THEATRE6_REWARD_PATH = "Share/Theatre6/Theatre6Reward.tab"
local THEATRE6_ACTIVITY_TABLE = "XTableTheatre6Activity"
local THEATRE6_ACTIVITY_PATH = "Share/Theatre6/Theatre6Activity.tab"
local THEATRE6_ACTIVITY_ID = 1

---@class XUiActivityEntryTheatre6 : XUiActivityEntryBase
---雾夜镇魂曲 Entry：任务/商店按钮接入 XTheatre6（任务/商店合一，均开 UiTheatre6RewardShop）
---GotoBtn 复用基类 _OnGotoClick 读 cfg.SkipTo
local XUiActivityEntryTheatre6 = XClass(XUiActivityEntryBase, "XUiActivityEntryTheatre6")

--region 虚方法 override

---子 Prefab 自带标题区（PanelTitle(1)(1) 链，字段由子 Prefab 根 UiObject 反射）
function XUiActivityEntryTheatre6:_InitComponents()
    self:_InitTitleArea()
end

---标题/说明/名图/标签组走子 Prefab 自带节点；标签组复用 XUiActivityTagComponent 私有实例，随 Entry:Refresh 驱动
function XUiActivityEntryTheatre6:_InitTitleArea()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    -- prefab 默认是名图态（文字节点关闭），文字态需显式打开
    self.TxtActivityName.gameObject:SetActiveEx(true)
    self.TxtActivityName.text = self.Config.Name
    self.TxtActivityInfo.text = self.Config.ShortDes

    -- 文本/名图变更后立即重算标题区布局：TxtActivityInfo 挂 ContentSizeFitter，不主动刷会留半排
    CSLayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

-- OnInitContent 无需 override：基类已注册 GotoBtn 点击

---只注册点击；显隐由 OnRefreshExtra 据配置表判断
function XUiActivityEntryTheatre6:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
end

---Show 时注册要读的子表（活动中心 control 自己注册读，避免 Theatre6 私有表 control ref 检查）
function XUiActivityEntryTheatre6:OnRegisterTables()
    self.RootUi:GetControl():RegisterSubTables({
        {Path = self:_GetRewardSubTablePath(), TableDefinedName = THEATRE6_REWARD_TABLE},
        {Path = THEATRE6_ACTIVITY_PATH, TableDefinedName = THEATRE6_ACTIVITY_TABLE},
    })
end

function XUiActivityEntryTheatre6:OnHideContent()
    self.Super.OnHideContent(self)
    self:_UnregisterRedPointGOs()
end

---兜底注销红点 GO（防 Release 路径未走 OnHideContent）
function XUiActivityEntryTheatre6:OnDisposeExtra()
    self:_UnregisterRedPointGOs()
end

function XUiActivityEntryTheatre6:_GetRewardSubTablePath()
    local subTablePath = self.Config and self.Config.SubTablePath
    if not subTablePath or subTablePath == "" or subTablePath == "0" then
        return THEATRE6_REWARD_PATH
    end
    return subTablePath
end

---取商店自身最早结束时间（限时商店倒计时优先用此，比入口 TimeId 更准）
function XUiActivityEntryTheatre6:_GetShopLimitedEndTime(shopIds)
    if XTool.IsTableEmpty(shopIds) then return nil end
    local now = XTime.GetServerNowTimestamp()
    local limitedEndTime
    for _, shopId in ipairs(shopIds) do
        local info = XShopManager.GetShopOpenInfo and XShopManager.GetShopOpenInfo(shopId)
        if info and XTool.IsNumberValid(info.EndTime) and info.EndTime > now then
            limitedEndTime = limitedEndTime and math.min(limitedEndTime, info.EndTime) or info.EndTime
        end
    end
    return limitedEndTime
end

function XUiActivityEntryTheatre6:_RequestShopValidInfo(shopIds)
    if XTool.IsTableEmpty(shopIds) or self._IsRequestingShopValidInfo then return end
    for _, shopId in ipairs(shopIds) do
        if not XShopManager.GetShopOpenInfo(shopId) then
            self._IsRequestingShopValidInfo = true
            XShopManager.RequestShopValidInfo(shopIds, function()
                self._IsRequestingShopValidInfo = false
                if not self:IsValid() then return end
                self:OnRefreshExtra()
            end)
            return
        end
    end
end

---活动中心商店特殊商品：对齐 XUiTheatre6Main 的活动展示奖励数据结构
---@return table[] {TemplateId, Count}[]
function XUiActivityEntryTheatre6:_GetShopPreviewRewardItems()
    local activityCfg = self.RootUi:GetControl():GetSubTableRow(THEATRE6_ACTIVITY_PATH, THEATRE6_ACTIVITY_ID, THEATRE6_ACTIVITY_TABLE)
    if not activityCfg or XTool.IsTableEmpty(activityCfg.ShowItems) then
        return table.empty
    end

    local rewardItems = {}
    for index, templateId in ipairs(activityCfg.ShowItems) do
        if XTool.IsNumberValid(templateId) then
            rewardItems[#rewardItems + 1] = {
                TemplateId = templateId,
                Count = activityCfg.ShowNum and activityCfg.ShowNum[index] or 1,
            }
        end
    end

    return XTool.IsTableEmpty(rewardItems) and nil or rewardItems
end

---限时/常驻切换规则：限时任务未全完成→限时态，全完成→常驻态；商店按限时商店是否全买完同理
function XUiActivityEntryTheatre6:OnRefreshExtra()
    local subTablePath = self:_GetRewardSubTablePath()
    local cfgs = self.RootUi:GetControl():GetSubTableAll(subTablePath, THEATRE6_REWARD_TABLE)

    -- Theatre6Reward.tab 行 Id 约定（硬编码）：2=限时商店 4=限时任务；1=常驻商店 3=常驻任务
    local TIME_LIMIT_TASK_ID = 4
    local TIME_LIMIT_SHOP_ID = 2

    -- 按 Id 收集行配置
    local taskCfgByRow = {}     -- [Id] = cfg（TaskTimeLimitId 有效行）
    local shopCfgByRow = {}     -- [Id] = cfg（ShopId 有效行）
    local hasTask, hasShop = false, false
    local shopIds = {}
    local shopCfgs = {}
    for _, cfg in pairs(cfgs) do
        if XTool.IsNumberValid(cfg.TaskTimeLimitId) then
            hasTask = true
            taskCfgByRow[cfg.Id] = cfg
        elseif XTool.IsNumberValid(cfg.ShopId) then
            hasShop = true
            shopCfgByRow[cfg.Id] = cfg
            table.insert(shopIds, cfg.ShopId)
            table.insert(shopCfgs, cfg)
        end
    end

    if hasShop then
        self:_RequestShopValidInfo(shopIds)
        -- 按商店实际开放状态过滤：未开放的行（含限时商店已结束）从 shopCfgByRow 移除，影响限时/常驻判定
        local visibleShopIds = {}
        local visibleCfgByRow = {}
        local hasVisibleShop = false
        for _, cfg in ipairs(shopCfgs) do
            local info = XShopManager.GetShopOpenInfo(cfg.ShopId)
            if not info or XShopManager.IsShopOpen(cfg.ShopId) then
                hasVisibleShop = true
                visibleCfgByRow[cfg.Id] = cfg
                table.insert(visibleShopIds, cfg.ShopId)
            end
        end
        hasShop = hasVisibleShop
        shopIds = visibleShopIds
        shopCfgByRow = visibleCfgByRow
    end

    local taskComp = self:GetCommonComp("FuncBtnTask")
    ---@type XUiActivityFuncBtnShopComponent
    local shopComp = self:GetCommonComp("FuncBtnShop")

    taskComp:Show(hasTask)
    if hasTask then
        self:_RefreshTaskBtn(taskComp, taskCfgByRow, TIME_LIMIT_TASK_ID)
    end

    shopComp:Show(hasShop)
    if hasShop then
        local shopPreviewRewardItems = self:_GetShopPreviewRewardItems()
        shopComp:SetBubbleClickFunc(function(rewardData)
            self:_OnShopPreviewRewardClick(rewardData)
        end)
        local shopEndTime = self:_GetShopLimitedEndTime(shopIds)
        self:_RefreshShopBtn(shopComp, shopCfgByRow, TIME_LIMIT_SHOP_ID, shopEndTime, shopPreviewRewardItems)
    end

    self:_RegisterRedPointGOs()
end

--region 任务/商店按钮刷新（限时/常驻二态切换）

---计算某行任务的完成进度：Achieved(完成未领) 或 Finish(已领) 都算完成
---@param cfg table Theatre6Reward 行配置（含 TaskTimeLimitId）
---@return number done, number total
function XUiActivityEntryTheatre6:_CalcTaskProgress(cfg)
    local done, total = 0, 0
    if not cfg then return done, total end
    local tlCfg = XTaskConfig.GetTimeLimitTaskCfg(cfg.TaskTimeLimitId)
    if tlCfg and tlCfg.TaskId then
        local TaskState = XDataCenter.TaskManager.TaskState
        for _, taskId in pairs(tlCfg.TaskId) do
            total = total + 1
            local st = XDataCenter.TaskManager.GetTaskDataById(taskId)
            st = st and st.State
            if st == TaskState.Achieved or st == TaskState.Finish then
                done = done + 1
            end
        end
    end
    return done, total
end

---限时/常驻切换只看限时任务是否全完成；限时态倒计时用限时任务自身 TimeId（与 RewardShop 同源），无效时 comp 返回空串
---@param taskComp XUiActivityFuncBtnTaskComponent
---@param taskCfgByRow table [Id]=cfg
---@param timeLimitRowId number 限时任务行 Id（硬编码 4）
function XUiActivityEntryTheatre6:_RefreshTaskBtn(taskComp, taskCfgByRow, timeLimitRowId)
    local limitCfg = taskCfgByRow[timeLimitRowId]
    local permanentCfg = taskCfgByRow[timeLimitRowId - 1]  -- 常驻行 Id = 限时行 Id - 1（3）

    -- 红点与 XActivityRedNodeTheatre6 子节点同源：Button.ReddotObj 即 TaskRed 节点，
    -- 组件每次 ShowXxxState 都会重设它，不推实时值会盖掉红点树刚点亮的状态
    local reddot = XMVCA.XTheatre6:CheckTaskRedPoint() and true or false
    if limitCfg then
        local lDone, lTotal = self:_CalcTaskProgress(limitCfg)
        if lTotal > 0 and lDone >= lTotal then
            -- 限时任务全完成 → 常驻态
            local pDone, pTotal = self:_CalcTaskProgress(permanentCfg)
            taskComp:ShowPermanentState(permanentCfg and permanentCfg.Name, pDone, pTotal, reddot)
        else
            -- 限时态：限时名 + 倒计时(限时任务自身 TimeId) + 限时进度
            local tlCfg = XTaskConfig.GetTimeLimitTaskCfg(limitCfg.TaskTimeLimitId)
            local timeId = tlCfg and tlCfg.TimeId
            taskComp:ShowTimeLimitState(limitCfg.Name, lDone, lTotal, timeId, reddot)
        end
    else
        -- 无限时任务行：直接常驻态
        local pDone, pTotal = self:_CalcTaskProgress(permanentCfg)
        taskComp:ShowPermanentState(permanentCfg and permanentCfg.Name, pDone, pTotal, reddot)
    end
end

---判断某商店有限购的商品是否全部买完（达限购上限）
---口径与 XShopManager 排序的"售罄"一致：BuyTimesLimit>0 且 BuyTimesLimit==TotalBuyTimes
---无限购商品(BuyTimesLimit<=0)不计入；无任何有限购商品视为"无买完概念"，返回 false
---@param shopId number
---@return boolean
function XUiActivityEntryTheatre6:_IsShopAllBoughtOut(shopId)
    if not XTool.IsNumberValid(shopId) then return false end
    local goodsList = XShopManager.GetShopGoodsList(shopId, true, true)
    if XTool.IsTableEmpty(goodsList) then return false end
    local hasLimited = false
    for _, goods in pairs(goodsList) do
        local limit = goods.BuyTimesLimit
        if limit and limit > 0 then
            hasLimited = true
            local bought = goods.TotalBuyTimes or 0
            if bought < limit then
                return false  -- 有限购商品未达上限 → 未全买完
            end
        end
    end
    return hasLimited  -- 有有限购商品且全部达上限 → 全买完；无有限购商品 → false
end

---限时态倒计时用商店自身结束时间(shopEndTime)，无则限时态但无倒计时
---@param shopComp XUiActivityFuncBtnShopComponent
---@param shopCfgByRow table [Id]=cfg
---@param timeLimitRowId number 限时商店行 Id（硬编码 2）
---@param shopEndTime number|nil 商店自身结束时间（倒计时用）
---@param shopPreviewRewardItems table[]|nil 特殊商品预览，数据结构对齐 XUiTheatre6Main:RefreshShowItems
function XUiActivityEntryTheatre6:_RefreshShopBtn(shopComp, shopCfgByRow, timeLimitRowId, shopEndTime, shopPreviewRewardItems)
    local limitCfg = shopCfgByRow[timeLimitRowId]
    local permanentCfg = shopCfgByRow[timeLimitRowId - 1]  -- 常驻商店行 Id（1）

    local isTimeLimit = limitCfg and not self:_IsShopAllBoughtOut(limitCfg.ShopId)
    if isTimeLimit then
        local name = limitCfg and limitCfg.Name or (permanentCfg and permanentCfg.Name)
        if XTool.IsNumberValid(shopEndTime) then
            shopComp:ShowTimeLimitState(nil, false, shopPreviewRewardItems, name, shopEndTime)
        else
            -- 限时商店物品未买完但无自身结束时间：限时名，不挂倒计时
            shopComp:ShowPermanentState(false, shopPreviewRewardItems, name)
        end
    else
        local name = permanentCfg and permanentCfg.Name or (limitCfg and limitCfg.Name)
        shopComp:ShowPermanentState(false, shopPreviewRewardItems, name)
    end
end

--endregion

--endregion

--region 红点 GO 注册（Agency 子节点 FuncBtnTask/FuncBtnShop 接管 ReddotObj SetActive）

---幂等：_RedPointRegistered 挡重复注册
function XUiActivityEntryTheatre6:_RegisterRedPointGOs()
    if not self.Config then return end
    if self._RedPointRegistered then return end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    -- 子节点缓存只在建树时算过；注册前强制重算一次，避免把陈旧值应用到按钮（组件已推实时值）
    agency:ForceRefreshNode(id .. ".FuncBtnTask")
    agency:ForceRefreshNode(id .. ".FuncBtnShop")
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    if taskBtn and taskBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    self._RedPointRegistered = true
end

---避免 Agency 持悬挂 GameObject 引用（隐藏/释放时调）
function XUiActivityEntryTheatre6:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then return end
    if not self.Config then return end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    if taskBtn and taskBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    self._RedPointRegistered = nil
end

--endregion

--region 点击

---任务按钮点击 → 打开奖励商店（Theatre6 任务/商店合一）
function XUiActivityEntryTheatre6:_OnTaskClick()
    XLuaUiManager.Open("UiTheatre6RewardShop")
end

function XUiActivityEntryTheatre6:_OnShopClick()
    XLuaUiManager.Open("UiTheatre6RewardShop")
end

function XUiActivityEntryTheatre6:_OnShopPreviewRewardClick(rewardData)
    if XTool.IsTableEmpty(rewardData) then return end
    XLuaUiManager.Open("UiTheatre6PopupRewardDetail", rewardData)
end

--endregion

return XUiActivityEntryTheatre6
