local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XUiPanelGachaLiverDrawBase = require("XUi/XUiGachaCanLiver/XUiGachaCanLiverMain/XUiPanelGachaLiverDrawBase")

local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

-- 子节点 Key：红点树里声明的共享按钮节点（见 XActivityRedNodeGachaCanLiver:OnInitChildren）
local FUNC_BTN_TASK_KEY = "FuncBtnTask"
local FUNC_BTN_SHOP_KEY = "FuncBtnShop"

---@class XUiActivityEntryGachaCanLiver : XUiActivityEntryBase
---可肝卡池 Entry：子 Prefab 承载卡池展示（抽卡/卡池切换/倒计时等由 XUiPanelGachaLiverDrawBase 驱动），
---任务与商店走活动中心通用按钮（FuncBtnTask/FuncBtnShop），点击复用卡池界面 XUiPanelGachaLiverDrawBase 的同名处理
local XUiActivityEntryGachaCanLiver = XClass(XUiActivityEntryBase, "XUiActivityEntryGachaCanLiver")

--region 虚方法 override

---标题区字段由子 Prefab 根 UiObject 反射（UiGachaCanLiverDraw.prefab 已注册 6 条契约字段）；
---标签组复用 XUiActivityTagComponent 私有实例，随 _Components 循环被 Entry:Refresh 驱动，无需手动刷
function XUiActivityEntryGachaCanLiver:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    self.TxtActivityName.text = self.Config.Name
    self.TxtActivityInfo.text = self.Config.ShortDes
end

---先请求常驻卡池奖励信息（GetGachaRewardInfoRequest 30s 节流缓存），数据就绪后才实例化驱动 Panel
function XUiActivityEntryGachaCanLiver:OnInitExtra()
    -- 主表 OpenCondition(TimeId 908) 是静态功能时间，活动数据由服务器动态下发，两者错配时中心条目仍在；
    -- 未开（功能开关/活动数据/常驻卡池任一未就绪）不挂 Panel、不发注定被拒的请求，只显示共享区，
    -- GotoBtn 跳转由 OpenMainUi 内同款 GetIsOpen 把关并提示未开原因
    if not XMVCA.XGachaCanLiver:GetIsOpen() then
        return
    end

    local gachaId = XMVCA.XGachaCanLiver:GetCurActivityResidentGachaId()
    XDataCenter.GachaManager.GetGachaRewardInfoRequest(gachaId, function()
        -- 网络回调时 Entry 可能已被 Center 切换 Release（_EnsureSelected 直调 entry:Release）
        if not self:IsValid() then return end
        self:_CreateDrawPanel(gachaId)
    end)
end

---与其他 Entry（ArenaNew / BossSingle）同款：Entry 刷新时强制重算本活动红点节点，
---否则节点保持 clean，GotoBtn/列表红点要等下一次整树 ForceRefresh 才更新
function XUiActivityEntryGachaCanLiver:OnRefreshExtraRedPoint()
    if not self.Config then return end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

---标题区（PanelTitle）挂 VerticalLayoutGroup、TxtActivityInfo 挂 ContentSizeFitter：
---标题/简介文本与标签文本同帧赋值后布局不会自动重排，简介会压在标签行上；
---标签文本由 _Components 先于本方法刷新，这里统一强制重建父级布局
function XUiActivityEntryGachaCanLiver:OnRefreshExtra()
    self:_RebuildTitleLayout()
    self:_RefreshFuncBtns()
    self:_RegisterRedPointGOs()
end

function XUiActivityEntryGachaCanLiver:_RebuildTitleLayout()
    CSLayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

--endregion

--region 驱动 Panel

---XUiNode.Ctor(ui, parent, ...)：Panel 挂为 Entry 子节点，OnEnable/OnDisable/Release 随 Entry 父子链级联；
---GO 已 active 时 New 内部自动 Open→CallStart→OnEnableUi(RefreshAll)，无需显式 Open；
---_Control 按 __cname 查 UIBindControl 绑定 XGachaCanLiverControl，跨宿主挂载不受父级影响
function XUiActivityEntryGachaCanLiver:_CreateDrawPanel(gachaId)
    -- 防重入：节流缓存同步回调与网络回调可能先后到达
    if self._DrawPanel then return end

    -- isHideTimelimit=true：隐藏限时/常驻切换按钮，中心内只展示常驻卡池
    self._DrawPanel = XUiPanelGachaLiverDrawBase.New(self.GameObject, self, gachaId, nil, self.RootUi, true)
    XUiHelper.SetCanvasesSortingOrder(self._DrawPanel.Transform)
end

--endregion

-- 任务按钮红点条件（与卡池界面 BtnTask 同源）
local TASK_REDDOT_CONDITIONS = { XRedPointConditions.Types.CONDITION_GACHACANLIVER_TASK }

--region 通用任务/商店按钮

function XUiActivityEntryGachaCanLiver:OnInitFuncBtn()
    self:GetCommonComp(FUNC_BTN_TASK_KEY):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp(FUNC_BTN_SHOP_KEY):RegisterClick(self, self._OnShopClick)
end

---三态推给通用按钮，显隐/红点口径对齐卡池界面（XUiPanelGachaLiverDrawBase:RefreshTaskButtonState / OnBtnTaskClick）；任务/商店文案走 SetDefaultNameKey/SetDefaultShopNameKey 默认 key
function XUiActivityEntryGachaCanLiver:_RefreshFuncBtns()
    self:_RefreshTaskBtn()
    self:_RefreshShopBtn()
end

function XUiActivityEntryGachaCanLiver:_RefreshTaskBtn()
    local taskComp = self:GetCommonComp(FUNC_BTN_TASK_KEY)
    taskComp:SetDefaultNameKey("ActivityCenterSeasonMissions") -- 本期任务
    local isOpen = XMVCA.XGachaCanLiver:GetIsOpen()

    -- 卡池界面在免费次数领完后按钮变灰并提示 NoFreeItemCanGetTips，这里用「任务已全部领完」表达同一状态：
    -- 完成态按钮置灰不可点，点击走同一个提示
    local done, total = self:_CalcTaskProgress()
    local leftCanGetCount = XMVCA.XGachaCanLiver:GetLeftCanGetFreeItemCount() or 0
    local isAllDone = total > 0 and done >= total and leftCanGetCount <= 0
    local reddot = XRedPointManager.SafeCheckSingleRedCondition(TASK_REDDOT_CONDITIONS[1])

    taskComp:Show(isOpen)
    if not isOpen then
        return
    end

    if isAllDone then
        -- name 传空 → 落 SetDefaultNameKey 声明的默认文案
        taskComp:ShowCompletedState(nil, done, total, reddot)
        taskComp:SetState(CS.UiButtonState.Disable)
    else
        taskComp:ShowPermanentState(nil, done, total, reddot)
        taskComp:SetState(CS.UiButtonState.Normal)
    end
end

---任务进度：已完成(已达到/已领取) / 任务总数，数据源同 UiGachaCanLiverTask 列表（常驻任务 + 限时任务）
---@return number done
---@return number total
function XUiActivityEntryGachaCanLiver:_CalcTaskProgress()
    local TaskState = XDataCenter.TaskManager.TaskState
    local taskDataList = XMVCA.XGachaCanLiver:GetCurActivityTaskDataList() or {}
    local done, total = 0, 0

    for _, taskData in pairs(taskDataList) do
        total = total + 1
        if taskData.State == TaskState.Achieved or taskData.State == TaskState.Finish then
            done = done + 1
        end
    end

    return done, total
end

---商店按钮：奖励气泡用活动配置的商店预览奖励（与卡池界面 GridReward 同源），商店名走 SetDefaultShopNameKey 默认 key
function XUiActivityEntryGachaCanLiver:_RefreshShopBtn()
    local shopComp = self:GetCommonComp(FUNC_BTN_SHOP_KEY)
    shopComp:SetDefaultShopNameKey("ActivityCenterNormalShop") -- 活动商店
    local isOpen = XMVCA.XGachaCanLiver:GetIsOpen()
    local shopIds = XMVCA.XGachaCanLiver:GetCurActivityShopIds(true)
    local canShow = isOpen and not XTool.IsTableEmpty(shopIds)

    shopComp:Show(canShow)
    if not canShow then
        return
    end

    local shopRewardShowId = XMVCA.XGachaCanLiver:GetCurActivityShopShowRewardId()
    local rewardItems = XTool.IsNumberValid(shopRewardShowId) and XRewardManager.GetRewardListNotCount(shopRewardShowId) or nil

    -- shopName 传空 → 落 SetDefaultShopNameKey 声明的默认文案
    shopComp:ShowPermanentState(false, rewardItems)
end

--endregion

--region 通用按钮红点

---红点在红点树里已经算好（XActivityRedNodeGachaCanLiver 的子节点），这里只接管对应 GO 的显示：
---按钮每次 ShowXxxState 都会重设 ReddotObj，不交给红点树会被推入的实时值盖掉
function XUiActivityEntryGachaCanLiver:_RegisterRedPointGOs()
    if not self.Config then return end
    if self._RedPointRegistered then return end

    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id

    -- 子节点在活动节点建树时才算过，注册前强制重算一次，避免把陈旧值应用到按钮（组件已推实时值）
    agency:ForceRefreshNode(id .. "." .. FUNC_BTN_TASK_KEY)
    agency:ForceRefreshNode(id .. "." .. FUNC_BTN_SHOP_KEY)

    local taskBtn = self:GetCommonComp(FUNC_BTN_TASK_KEY):GetBtn()
    local shopBtn = self:GetCommonComp(FUNC_BTN_SHOP_KEY):GetBtn()

    if taskBtn and taskBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. "." .. FUNC_BTN_TASK_KEY, taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. "." .. FUNC_BTN_SHOP_KEY, shopBtn.ReddotObj)
    end

    self._RedPointRegistered = true
end

---避免 Agency 持悬挂 Unity 引用（隐藏/释放时调）
function XUiActivityEntryGachaCanLiver:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then return end
    if not self.Config then return end

    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp(FUNC_BTN_TASK_KEY):GetBtn()
    local shopBtn = self:GetCommonComp(FUNC_BTN_SHOP_KEY):GetBtn()

    if taskBtn and taskBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. "." .. FUNC_BTN_TASK_KEY, taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. "." .. FUNC_BTN_SHOP_KEY, shopBtn.ReddotObj)
    end

    self._RedPointRegistered = nil
end

--endregion

--region 点击

---任务：与卡池界面 OnBtnTaskClick 同一套判断（免费次数领完只提示，不再开任务界面）
function XUiActivityEntryGachaCanLiver:_OnTaskClick()
    local leftCanGetCount = XMVCA.XGachaCanLiver:GetLeftCanGetFreeItemCount() or 0
    if leftCanGetCount <= 0 then
        XUiManager.TipMsg(XGachaConfigs.GetClientConfig('NoFreeItemCanGetTips'))
        return
    end

    XLuaUiManager.OpenWithCloseCallback("UiGachaCanLiverTask", function()
        self:OnRefreshExtra()
        self:OnRefreshExtraRedPoint()
    end)
end

---商店：先拉商店数据再开界面（与卡池界面 OnBtnShopClick 一致）
function XUiActivityEntryGachaCanLiver:_OnShopClick()
    local shopIds = XMVCA.XGachaCanLiver:GetCurActivityShopIds(true)

    XShopManager.GetShopInfoList(shopIds, function()
        if not self:IsValid() then return end
        XLuaUiManager.Open("UiGachaCanLiverShop", shopIds)
    end, XShopManager.ShopType.Activity)
end

--endregion

--region 生命周期

---Panel 是 Entry 的 XUiNode child，随父链级联清理（OnDisable 停倒计时定时器 / Release 级联 UnBindControl），这里只清引用
function XUiActivityEntryGachaCanLiver:OnDisposeExtra()
    self._DrawPanel = nil
    self:_UnregisterRedPointGOs()
end

--endregion

return XUiActivityEntryGachaCanLiver
