local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

-- 区间类型常量（XEnumConst 全局可见）
local RegionType = XEnumConst.Arena.RegionType

-- Arena 主任务红点条件（XRedPointConditions 注册 key）
local ARENA_MAIN_TASK_CONDITIONS = { "CONDITION_ARENA_MAIN_TASK" }

---@class XUiActivityEntryArenaNew : XUiActivityEntryBase
---纷争战区 Entry（ActivityArenaNew2 精简子 Prefab）：
---- 标题/标签/名图走子 Prefab 自带 PanelTitle(1) (1)（标签组复用 XUiActivityTagComponent 私有实例）
---- GridPlayer：自段位条（字段由子 Prefab 根 UiObject 反射）
---- BtnTask：常驻任务状态，ShowPermanentState，点击→UiArenaTask；ReddotObj 由 Agency 子节点 FuncBtnTask 接管
---- BtnShop：常驻商店状态 + 当前区间核心奖励气泡，点击→UiShop(Arena)；ReddotObj 由 Agency 子节点 FuncBtnShop 接管
---- GotoBtn：基类 _OnGotoClick 读 cfg.SkipTo(90040)→ExOpenMainUi→UiArenaNew
local XUiActivityEntryArenaNew = XClass(XUiActivityEntryBase, "XUiActivityEntryArenaNew")

-- region 虚方法 override

function XUiActivityEntryArenaNew:_InitComponents()
    -- GridPlayer 链字段由子 Prefab 根 UiObject 反射；
    -- 节点自带的 UiObject 因含 TxtScoreNum(1) 非法标识符弃用，语义别名条目配在根上
    self.RankDetailPanel = self.GridPlayer

    self:_InitTitleArea()
end

---子 Prefab 自带标题区：
---标题/说明/名图/标签组字段由子 Prefab 根 UiObject 反射；
---标签组复用 XUiActivityTagComponent 私有实例，随 Entry:Refresh/OnUpdate 驱动
function XUiActivityEntryArenaNew:_InitTitleArea()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    -- 战区是周期活动：时间胶囊取当前阶段剩余时间（与 UiArenaNew 顶部倒计时同源），
    -- 主表 OpenCondition 是 Condition 行不是 TimeId，共享 Tag 的周期分支取不到时间
    self.TitleTag:SetTimeProvider(function()
        return XMVCA.XArena:ExGetActivityRemainSeconds()
    end)

    self.TxtActivityName.text = self.Config.Name
    self.TxtActivityInfo.text = self.Config.ShortDes

    -- 文本/名图变更后立即重算标题区布局：TxtActivityInfo 挂 ContentSizeFitter，不主动刷会留半排
    CSLayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

---只注册点击；显隐由 OnRefreshExtra 据数据判断
function XUiActivityEntryArenaNew:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
end

function XUiActivityEntryArenaNew:OnShowContent()
    XEventManager.AddEventListener(XEventId.EVENT_ARENA_MAIN_INFO, self._OnArenaInfoUpdate, self)
    -- 缓存未命中时按需请求（Model 内部 10s 节流 + 缓存命中直接 callback）
    if not XMVCA.XArena:ExGetSelfRankInfo() then
        XMVCA.XArena:ExRequestGroupMember(function()
            if not self:IsValid() then return end
            self:OnRefreshExtra()
        end)
    end
end

function XUiActivityEntryArenaNew:OnHideContent()
    -- 走基类：GotoBtn/FuncBtnTask/FuncBtnShop 三个共享按钮统一按持有者身份反注册
    -- （原先只反注册 Task/Shop，GotoBtn 在持有者守卫下会一直留着本 Entry 的回调）
    XUiActivityEntryBase.OnHideContent(self)
    XEventManager.RemoveEventListener(XEventId.EVENT_ARENA_MAIN_INFO, self._OnArenaInfoUpdate, self)
    self:_UnregisterRedPointGOs()
end

---兜底移除事件监听 + 注销红点 GO（防 Release 路径未走 OnHideContent）
function XUiActivityEntryArenaNew:OnDisposeExtra()
    XEventManager.RemoveEventListener(XEventId.EVENT_ARENA_MAIN_INFO, self._OnArenaInfoUpdate, self)
    self:_UnregisterRedPointGOs()
end

function XUiActivityEntryArenaNew:OnRefreshExtra()
    self:_RefreshRankDetail()
    self:_RefreshFuncBtns()
    self:_RegisterRedPointGOs()
end

-- endregion

-- region 红点 GO 注册（Agency 子节点 FuncBtnTask/FuncBtnShop 接管 ReddotObj SetActive）

---幂等：_RedPointRegistered side-table 挡重复注册
function XUiActivityEntryArenaNew:_RegisterRedPointGOs()
    if not self.Config then return end
    if self._RedPointRegistered then return end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    local gotoComp = self:GetCommonComp("GotoBtn")
    local gotoBtn = gotoComp and gotoComp.Btn
    if taskBtn and taskBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    if gotoBtn and gotoBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".GotoBtn", gotoBtn.ReddotObj)
    end
    self._RedPointRegistered = true
    agency:ForceRefreshActivity(id)
end

---避免 Agency 持悬挂 Unity 引用（隐藏/释放时调）
function XUiActivityEntryArenaNew:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then return end
    if not self.Config then return end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    local gotoComp = self:GetCommonComp("GotoBtn")
    local gotoBtn = gotoComp and gotoComp.Btn
    if taskBtn and taskBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    if gotoBtn and gotoBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".GotoBtn", gotoBtn.ReddotObj)
    end
    self._RedPointRegistered = nil
end

-- endregion

-- region GridPlayer 渲染

---对齐战区主界面（XUiArenaNewLeft）：无数据整块隐藏 GridPlayer，不做占位
function XUiActivityEntryArenaNew:_RefreshRankDetail()
    local info = XMVCA.XArena:ExGetSelfRankInfo()
    self.RankDetailPanel.gameObject:SetActiveEx(info ~= nil)
    if not info then
        return
    end

    self.ImgRank:SetRawImage(XMVCA.XArena:GetArenaLevelIconByLevel(info.ArenaLevel))
    -- 卡面显示所在分区（ChallengeArea.Name，如"尖兵小队"），不是指挥官名
    self.TxtName.text = XMVCA.XArena:ExGetChallengeName()

    -- TxtRankNum=排名「第X名」/ TxtScoreNum=积分「积分：X」：键名复用自他模块文案，换专属键只需改这里 + bytes 重烘后生效
    self.TxtRankNum.text = info.Rank > 0 and XUiHelper.GetText("RaceGuessPropertyRank", info.Rank) or "--"
    self.TxtScoreNum.text = XUiHelper.GetText("GuildBossTopPlayerScoreName", info.Point)

    self:_SetRegionVisual(info.RegionType)
end

---三态面板：升级区(PanelRankUp)/保级区(PanelRankHold)/降级区(PanelRankDown)，各面板自带文案图标
---regionType nil（未上榜）时比较全 false 天然三态全关，对齐战区原版语义
---@param regionType number
function XUiActivityEntryArenaNew:_SetRegionVisual(regionType)
    self.PanelRankUp.gameObject:SetActiveEx(regionType == RegionType.Up)
    self.PanelRankHold.gameObject:SetActiveEx(regionType == RegionType.Keep)
    self.PanelRankDown.gameObject:SetActiveEx(regionType == RegionType.Down)
end

-- endregion

-- region 功能按钮推数

function XUiActivityEntryArenaNew:_RefreshFuncBtns()
    local info = XMVCA.XArena:ExGetSelfRankInfo()
    local hasData = info ~= nil

    local taskComp = self:GetCommonComp("FuncBtnTask")
    taskComp:SetDefaultNameKey("ActivityCenterSeasonMissions") -- 本期任务
    -- 进度口径为「已领取奖励数/总任务数」：GetTaskProgressByTaskList 只把 TaskState.Finish（已领奖）计入分子，
    -- Achieved（完成未领）不计入；可领奖提示由 CONDITION_ARENA_MAIN_TASK 红点单独承担
    local taskGot, taskTotal = 0, 0
    if hasData then
        taskGot, taskTotal = XDataCenter.TaskManager.GetTaskProgressByTaskList(XMVCA.XArena:GetCurrentChallengeTasks())
    end
    local taskReddot = XRedPointManager.CheckConditions(ARENA_MAIN_TASK_CONDITIONS)
    taskComp:Show(hasData)
    if hasData then
        -- Arena 任务无单独限时概念，走常驻态；name 传空 → 落 SetDefaultNameKey 声明的默认文案
        taskComp:ShowPermanentState(nil, taskGot, taskTotal, taskReddot)
    end

    local shopComp = self:GetCommonComp("FuncBtnShop")
    shopComp:SetDefaultShopNameKey("ActivityCenterSpecialShop1") -- 战区商店
    local coreRewardTplId = hasData and XMVCA.XArena:ExGetCurrentChallengeCoreRewardTplId() or 0
    local shopPreviewRewardItems = XTool.IsNumberValid(coreRewardTplId) and {
        { TemplateId = coreRewardTplId, Count = 1 }
    } or nil
    shopComp:SetBubbleClickFunc(nil)
    shopComp:Show(hasData)
    if hasData then
        -- shopName 传空 → 落 SetDefaultShopNameKey 声明的默认文案
        shopComp:ShowPermanentState(false, shopPreviewRewardItems)
    end
end

-- endregion

-- region 点击

function XUiActivityEntryArenaNew:_OnTaskClick()
    XLuaUiManager.Open("UiArenaTask")
end

function XUiActivityEntryArenaNew:_OnShopClick()
    XLuaUiManager.Open("UiShop", XShopManager.ShopType.Arena)
end

---ReddotObj 已注册到 Agency 子节点，由 Agency Refresh 自动 SetActive；
---本方法只触发活动节点重算，不直调 XRedPointManager.CheckConditions（子节点 RPCondition 已接管）
function XUiActivityEntryArenaNew:OnRefreshExtraRedPoint()
    if not self.Config then return end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

-- endregion

-- region 事件

---Arena 数据回流（GroupMemberRequest/ScoreQueryRequest 完成时派发 EVENT_ARENA_MAIN_INFO）
function XUiActivityEntryArenaNew:_OnArenaInfoUpdate()
    if not self:IsValid() then return end
    self:OnRefreshExtra()
end

-- endregion

return XUiActivityEntryArenaNew
