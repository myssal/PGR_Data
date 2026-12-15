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

---任务/商店的限时↔常驻切换统一按时间判定：任务组 TimeId 在时间内、商店开放信息 EndTime 有效即为限时态
---口径与 XUiTheatre6RewardShop 页签过滤一致（不看玩家完成度/买空状态）
function XUiActivityEntryTheatre6:OnRefreshExtra()
    local subTablePath = self:_GetRewardSubTablePath()
    local cfgs = self.RootUi:GetControl():GetSubTableAll(subTablePath, THEATRE6_REWARD_TABLE)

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
        -- 按商店实际开放状态过滤：未开放的行（含限时商店已结束）从限时/常驻判定集合移除
        local visibleCfgByRow = {}
        local hasVisibleShop = false
        for _, cfg in ipairs(shopCfgs) do
            local info = XShopManager.GetShopOpenInfo(cfg.ShopId)
            if not info or XShopManager.IsShopOpen(cfg.ShopId) then
                hasVisibleShop = true
                visibleCfgByRow[cfg.Id] = cfg
            end
        end
        hasShop = hasVisibleShop
        shopCfgByRow = visibleCfgByRow
    end

    local taskComp = self:GetCommonComp("FuncBtnTask")
    ---@type XUiActivityFuncBtnShopComponent
    local shopComp = self:GetCommonComp("FuncBtnShop")

    taskComp:Show(hasTask)
    if hasTask then
        self:_RefreshTaskBtn(taskComp, taskCfgByRow)
    end

    shopComp:Show(hasShop)
    if hasShop then
        local shopPreviewRewardItems = self:_GetShopPreviewRewardItems()
        shopComp:SetBubbleClickFunc(function(rewardData)
            self:_OnShopPreviewRewardClick(rewardData)
        end)
        self:_RefreshShopBtn(shopComp, shopCfgByRow, shopPreviewRewardItems)
    end

    self:_RegisterRedPointGOs()
end

--region 任务/商店按钮刷新（限时/常驻二态切换）

---计算某行任务的完成进度：默认 Achieved(完成未领) 或 Finish(已领) 都算完成
---@param cfg table Theatre6Reward 行配置（含 TaskTimeLimitId）
---@param claimedOnly boolean|nil true=只数已领取(Finish)，完成态压黑打勾按此口径判
---@return number done, number total
function XUiActivityEntryTheatre6:_CalcTaskProgress(cfg, claimedOnly)
    local done, total = 0, 0
    if not cfg then return done, total end
    local tlCfg = XTaskConfig.GetTimeLimitTaskCfg(cfg.TaskTimeLimitId)
    if tlCfg and tlCfg.TaskId then
        local TaskState = XDataCenter.TaskManager.TaskState
        for _, taskId in pairs(tlCfg.TaskId) do
            total = total + 1
            local st = XDataCenter.TaskManager.GetTaskDataById(taskId)
            st = st and st.State
            local isCounted = st == TaskState.Finish or (not claimedOnly and st == TaskState.Achieved)
            if isCounted then
                done = done + 1
            end
        end
    end
    return done, total
end

---常驻任务是否已全部领取：压黑打勾只认 Finish，完成未领(Achieved)不算
---@param cfg table|nil 常驻任务行配置
---@return boolean
function XUiActivityEntryTheatre6:_IsTaskAllClaimed(cfg)
    if not cfg then return false end
    local claimed, total = self:_CalcTaskProgress(cfg, true)
    return total > 0 and claimed >= total
end

---同组多行的择优：Priority 大者优先（表规范「大的排前」），Priority 相同取 Id 大者
---@param cfg table Theatre6Reward 行配置
---@param otherCfg table Theatre6Reward 行配置
---@return boolean cfg 优先于 otherCfg
local function IsRewardCfgPrior(cfg, otherCfg)
    if cfg.Priority ~= otherCfg.Priority then
        return cfg.Priority > otherCfg.Priority
    end
    return cfg.Id > otherCfg.Id
end

---筛选有效期内（任务组 TimeId 在时间中）的限时任务行：同时有多期时限时按同组择优取当期
---@param taskCfgByRow table [Id]=cfg
---@return table|nil 命中的限时行配置，无有效限时行返回 nil
function XUiActivityEntryTheatre6:_GetInTimeTimeLimitTaskCfg(taskCfgByRow)
    local inTimeCfg
    for _, cfg in pairs(taskCfgByRow) do
        if XTaskConfig.IsTimeLimitTaskInTime(cfg.TaskTimeLimitId)
            and (not inTimeCfg or IsRewardCfgPrior(cfg, inTimeCfg)) then
            inTimeCfg = cfg
        end
    end
    return inTimeCfg
end

---取常驻任务行：任务组未配 TimeId（不限时）的那行
---@param taskCfgByRow table [Id]=cfg
---@return table|nil 常驻行配置
function XUiActivityEntryTheatre6:_GetPermanentTaskCfg(taskCfgByRow)
    local permanentCfg
    for _, cfg in pairs(taskCfgByRow) do
        if XTaskConfig.IsTimeLimitTaskOffLine(cfg.TaskTimeLimitId)
            and (not permanentCfg or IsRewardCfgPrior(cfg, permanentCfg)) then
            permanentCfg = cfg
        end
    end
    return permanentCfg
end

---限时/常驻/完成三态：限时任务组在期内且奖励未领完 → 限时态（该行名/进度 + 该组 TimeId 倒计时）；
---限时奖励全部领完 或 已不在期 → 常驻态；常驻任务全部领取后 → 完成态（压黑打勾）
---@param taskComp XUiActivityFuncBtnTaskComponent
---@param taskCfgByRow table [Id]=cfg
function XUiActivityEntryTheatre6:_RefreshTaskBtn(taskComp, taskCfgByRow)
    -- 红点与 XActivityRedNodeTheatre6 子节点同源：Button.ReddotObj 即 TaskRed 节点，
    -- 组件每次 ShowXxxState 都会重设它，不推实时值会盖掉红点树刚点亮的状态
    local reddot = XMVCA.XTheatre6:CheckTaskRedPoint() and true or false
    local inTimeCfg = self:_GetInTimeTimeLimitTaskCfg(taskCfgByRow)
    -- 转常驻的时机是「该期限时奖励全部领完」，不是倒计时结束：领完了不必继续挂限时态
    if inTimeCfg and not self:_IsTaskAllClaimed(inTimeCfg) then
        local done, total = self:_CalcTaskProgress(inTimeCfg)
        local timeId = XTaskConfig.GetTimeLimitTaskTimeId(inTimeCfg.TaskTimeLimitId)
        taskComp:ShowTimeLimitState(inTimeCfg.Name, done, total, timeId, reddot)
        return
    end

    local permanentCfg = self:_GetPermanentTaskCfg(taskCfgByRow)
    local permanentName = permanentCfg and permanentCfg.Name
    local permanentDone, permanentTotal = self:_CalcTaskProgress(permanentCfg)
    if self:_IsTaskAllClaimed(permanentCfg) then
        taskComp:ShowCompletedState(permanentName, permanentDone, permanentTotal, reddot)
        return
    end

    taskComp:ShowPermanentState(permanentName, permanentDone, permanentTotal, reddot)
end

---筛选在开放期且配了结束时间的限时商店行：EndTime 有效即限时商店（与 XUiTheatre6RewardShop 的常驻判定同口径）；多行时按同组择优取当期
---@param shopCfgByRow table [Id]=cfg
---@return table|nil 命中的限时商店行配置
function XUiActivityEntryTheatre6:_GetActiveTimeLimitShopCfg(shopCfgByRow)
    local activeCfg
    for _, cfg in pairs(shopCfgByRow) do
        local shopInfo = XShopManager.GetShopOpenInfo(cfg.ShopId)
        if shopInfo and XTool.IsNumberValid(shopInfo.EndTime)
            and (not activeCfg or IsRewardCfgPrior(cfg, activeCfg)) then
            activeCfg = cfg
        end
    end
    return activeCfg
end

---取常驻商店行：开放信息里 EndTime 无效（不限期）的那行
---@param shopCfgByRow table [Id]=cfg
---@return table|nil 常驻商店行配置
function XUiActivityEntryTheatre6:_GetPermanentShopCfg(shopCfgByRow)
    local permanentCfg
    for _, cfg in pairs(shopCfgByRow) do
        local shopInfo = XShopManager.GetShopOpenInfo(cfg.ShopId)
        if shopInfo and not XTool.IsNumberValid(shopInfo.EndTime)
            and (not permanentCfg or IsRewardCfgPrior(cfg, permanentCfg)) then
            permanentCfg = cfg
        end
    end
    return permanentCfg
end

---限时/常驻切换：有在开放期的限时商店 → 限时态（该行名 + 该商店自身结束时间倒计时），否则 → 常驻态
---@param shopComp XUiActivityFuncBtnShopComponent
---@param shopCfgByRow table [Id]=cfg
---@param shopPreviewRewardItems table[]|nil 特殊商品预览，数据结构对齐 XUiTheatre6Main:RefreshShowItems
function XUiActivityEntryTheatre6:_RefreshShopBtn(shopComp, shopCfgByRow, shopPreviewRewardItems)
    local timeLimitCfg = self:_GetActiveTimeLimitShopCfg(shopCfgByRow)
    if timeLimitCfg then
        local shopInfo = XShopManager.GetShopOpenInfo(timeLimitCfg.ShopId)
        shopComp:ShowTimeLimitState(nil, false, shopPreviewRewardItems, timeLimitCfg.Name, shopInfo.EndTime)
        return
    end

    local permanentCfg = self:_GetPermanentShopCfg(shopCfgByRow)
    shopComp:ShowPermanentState(false, shopPreviewRewardItems, permanentCfg and permanentCfg.Name)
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
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.Theatre6) then
        return
    end
    XLuaUiManager.Open("UiTheatre6RewardShop")
end

function XUiActivityEntryTheatre6:_OnShopClick()
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.Theatre6) then
        return
    end
    XLuaUiManager.Open("UiTheatre6RewardShop")
end

function XUiActivityEntryTheatre6:_OnShopPreviewRewardClick(rewardData)
    if XTool.IsTableEmpty(rewardData) then return end
    XLuaUiManager.Open("UiTheatre6PopupRewardDetail", rewardData)
end

--endregion

return XUiActivityEntryTheatre6
