local CSXTextManagerGetText = CS.XTextManager.GetText
local DefaultType = 1
local tableInsert = table.insert
local CsXUGuiDragProxy = CS.XUguiDragProxy

local MinDragYDistance = CS.XGame.ClientConfig:GetFloat("MinDragYDistance")

local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
---@class XUiMainRightMid:XUiMainPanelBase
local XUiMainRightMid = XClass(XUiMainPanelBase, "XUiMainRightMid")

local SubPanelState = "SubPanelState"

local MenuType = require("XUi/XUiMain/Components/XUiMainMenuType")

--主界面会频繁打开，采用常量缓存
local RedPointConditionGroup = {
    --任务
    Task = { 
        XRedPointConditions.Types.CONDITION_MAIN_TASK 
    },
    --宿舍
    Dorm = {
        XRedPointConditions.Types.CONDITION_DORM_RED
    },
    --公会
    Guild = {
        XRedPointConditions.Types.CONDITION_GUILD_APPLYLIST,
        XRedPointConditions.Types.CONDITION_GUILD_ACTIVEGIFT,
        XRedPointConditions.Types.CONDITION_GUILD_NEWS,
        XRedPointConditions.Types.CONDITION_GUILDBOSS_BOSSHP,
        XRedPointConditions.Types.CONDITION_GUILDBOSS_SCORE,
        XRedPointConditions.Types.CONDITION_GUILDWAR_Main,
        XRedPointConditions.Types.CONDITION_GUILD_SIGN_REWARD,
        --XRedPointConditions.Types.CONDITION_GUILDWAR_SUPPLY,
        --XRedPointConditions.Types.CONDITION_GUILDWAR_ASSISTANT,
    },
    --辅助机
    Partner = {
        XRedPointConditions.Types.CONDITION_PARTNER_COMPOSE_RED,
        XRedPointConditions.Types.CONDITION_PARTNER_NEWSKILL_RED,
    },
    --成员
    Member = {
        XRedPointConditions.Types.CONDITION_MAIN_MEMBER
    },
    --充值采购
    Recharge = {
        XRedPointConditions.Types.CONDITION_PURCHASE_RED
    },
    --背包
    Bag = {
        -- XRedPointConditions.Types.CONDITION_ITEM_COLLECTION_ENTRANCE
    },
    --展开按钮
    Open = {
        XRedPointConditions.Types.CONDITION_DORM_RED,
        XRedPointConditions.Types.CONDITION_GUILD_APPLYLIST,
        XRedPointConditions.Types.CONDITION_GUILD_ACTIVEGIFT,
        XRedPointConditions.Types.CONDITION_GUILD_NEWS,
        XRedPointConditions.Types.CONDITION_GUILDBOSS_BOSSHP,
        XRedPointConditions.Types.CONDITION_GUILDBOSS_SCORE,
        XRedPointConditions.Types.CONDITION_GUILDWAR_TASK,
        XRedPointConditions.Types.CONDITION_GUILDWAR_SUPPLY,
        XRedPointConditions.Types.CONDITION_GUILDWAR_ASSISTANT,
        XRedPointConditions.Types.CONDITION_GUILD_SIGN_REWARD,
        XRedPointConditions.Types.CONDITION_PARTNER_COMPOSE_RED,
        XRedPointConditions.Types.CONDITION_PARTNER_NEWSKILL_RED,
        XRedPointConditions.Types.CONDITION_MAIN_STORE,
        -- XRedPointConditions.Types.CONDITION_ITEM_COLLECTION_ENTRANCE,
    },
}

function XUiMainRightMid:OnStart(rootUi)
    self.RootUi = rootUi
    
    self.IsShowSubPanel = false
    -- self.Transform = rootUi.PanelRightMid.gameObject.transform
    -- XTool.InitUiObject(self)
    --ClickEvent
    self.BtnFight.CallBack = function() self:OnBtnFight() end
    self.BtnBuilding.CallBack = function() self:OnBtnBuilding() end
    self.BtnReward.CallBack = function() self:OnBtnReward() end
    --self.BtnSkipTask.CallBack = function() self:OnBtnSkipTask() end
    self.BtnActivityBrief.CallBack = function() self:OnBtnActivityBrief() end
    self.BtnPartner.CallBack = function() self:OnBtnPartner() end
    self.BtnGuild.CallBack = function() self:OnBtnGuildClick() end
    -- 展开/收起二级子面板（原 Terminal 按钮改名 BtnOpen；原 GridIcon 改名 BtnClose）
    -- BtnOpen 兼任展开/收起开关；BtnClose 节点被 prefab 删除时跳过绑定，避免面板初始化中断
    self.BtnOpen.CallBack = function() self:OnBtnOpenClick() end
    if self.BtnClose then
        self.BtnClose.CallBack = function() self:OnBtnCloseClick() end
    end
    self.BtnMember.CallBack = function() self:OnBtnMember() end
    self.BtnRecharge.CallBack = function() self:OnBtnRecharge() end
    self.BtnEquipGuide.CallBack = function() XMVCA.XTeamRecommend:OpenFirstServerCharacterTarget() end
    self.BtnBag.CallBack = function() self:OnBtnBag() end
    self.BtnStore.CallBack = function() self:OnBtnStore() end

    -- _FuncBtnTask 包装的节点即 BtnTask（XFunctionShowControl 带功能解锁判定）
    if XUiManager.IsHideFunc then
        self.BtnTask.CallBack = function() self:OnBtnTask() end
    else
        self._FuncBtnTask = XUiHelper.XUiFunctionShowControl(self.BtnTask, self)
        self._FuncBtnTask:Open()

        self._FuncBtnTask:AddButtonClickEvent(handler(self, self.OnBtnTask))
    end
    
    self._FuncBtnStore = XUiHelper.XUiFunctionShowBtn(self.BtnStore, self)
    self._FuncBtnStore:SetId(XFunctionConfig.FunctionalShowId.UiMainBtnStore)
    self._FuncBtnStore:AddButtonClickEvent(handler(self, self.OnBtnStore))
    self._FuncBtnStore:AddAdditionRedPointEvent({ XRedPointConditions.Types.CONDITION_MAIN_STORE })
    
    if XUiManager.IsHideFunc then
        self.BtnActivityBrief.gameObject:SetActiveEx(false)
        self.BtnGuild.gameObject:SetActiveEx(false)
        self.BtnBuilding.gameObject:SetActiveEx(false)
    end

    --Filter
    self:CheckFilterFunctions()
    self:InitDebugActivityEntry()
    self:InitDragProxy()
end

-- 回到主界面（压栈重入/重开）一律回到一级菜单态（需求：非二级展开态）。
-- 必须覆写 OnEnableUi 而非 OnEnable：框架先做 activeInHierarchy 检查并派发子节点、后回调本类 OnEnable，
-- 展开残留时一级按钮区仍禁用，其下节点（BtnTask 的功能解锁包装等）会先被误报"父链不可见"——先把状态收到一级态再交回框架
function XUiMainRightMid:OnEnableUi()
    -- 作废可能在途的展开过渡回调（回调只认 _SwitchSeq 不复查 IsShowSubPanel，防止旧回调把按钮区重新藏掉）
    self._SwitchSeq = (self._SwitchSeq or 0) + 1
    self:RefreshSubPanelState(false)
    self:SetRightMidButtonsVisible(true)
    XUiNode.OnEnableUi(self)
end

function XUiMainRightMid:OnEnable()
    
    -- 充值红点
    XDataCenter.PurchaseManager.LBInfoDataReq()
    XRedPointManager.CheckByNode(self.BtnMember.ReddotObj)
    
    self:CheckRedPoint()
    
    XEventManager.AddEventListener(XEventId.EVENT_DRAW_ACTIVITYCOUNT_CHANGE, self.CheckDrawTag, self)
    XEventManager.AddEventListener(XEventId.EVENT_EQUIP_GUIDE_REFRESH_TARGET_STATE, self.OnCheckMemberTag, self)
    XEventManager.AddEventListener(XEventId.EVENT_DAYLY_REFESH_RECHARGE_BTN, self.OnCheckRechargeNews, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_RIGHTMIDTYPE_CHANGE, self.OnRightMidTypeChange, self)
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnMenuTypeSync, self)

    self:RefreshFubenProgress()
    self:UpdateBtnActivityBrief()
    self:CheckDrawTag()

    local livingQuarters = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Dorm)
    local drawCard = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.DrawCard)
    local partner = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Partner)
    --初始化是否锁定
    self.BtnBuilding:SetDisable(not livingQuarters)
    self.BtnReward:SetDisable(not drawCard)
    self.BtnPartner:SetDisable(not partner)

    self:CheckGuildOpen()
    XDataCenter.DormManager.StartDormRedTimer() -- 优化

    --免费抽卡红点需要先获取抽卡信息 然后根据抽卡信息的时间去判断当前是否需要显示红点
    if drawCard then
        -- 有功能开放标记时才显示免费标签
        if XFunctionManager.JudgeOpen(XFunctionManager.FunctionName.DrawCard) then
            XDataCenter.DrawManager.GetDrawGroupList(function()
                -- 请求异步返回可能晚于面板销毁（Release 已清空按钮字段），过期回调直接丢弃
                if not self:IsValid() then return end
                self:CheckDrawDiscountTag()
                self:AddRedPointEvent(self.BtnReward, self.OnCheckDrawFreeTicketTag, self, { XRedPointConditions.Types.CONDITION_DRAW_FREE_TAG })
                self:AddRedPointEvent(self.BtnReward.ReddotObj, self.OnCheckARewardNews, self, {
                    XRedPointConditions.Types.CONDITION_DEVILMAYCRY_CAN_RECEIVE_CHARACTER,
                    XRedPointConditions.Types.CONDITION_DRAW_CAN_LIVER_JOURNEY_REWARD 
                })
            end)
        end
    else
        self:OnCheckDrawFreeTicketTag(-1)
    end
    
    self:CheckCollaborationTag()
    self:OnCheckMemberTag()
    self:OnCheckRechargeNews()
    self:OnCheckStore()
    -- 回到主界面一律一级菜单态：标志/存档/按钮区已在 OnEnableUi 预对齐，此处补收 Terminal
    -- （压栈重入时 Terminal 已创建；构建期 Terminal 尚未创建，由 SkinNode:OnStart 的 CloseTerminal 收起）
    if self.Parent.Terminal then
        self:SetSubPanelTerminal(false)
    end

    self._FuncBtnStore:RefreshAll()
end

function XUiMainRightMid:CheckRedPoint()
    if XUiManager.IsHideFunc then
        self:AddRedPointEvent(self.BtnTask.ReddotObj, self.OnCheckTaskNews, self, RedPointConditionGroup.Task)
    else
        self._FuncBtnTask:AddAdditionRedPointEvent(RedPointConditionGroup.Task)
    end
    
    self:AddRedPointEvent(self.BtnBuilding.ReddotObj, self.OnCheckBuildingNews, self, RedPointConditionGroup.Dorm)
    self:AddRedPointEvent(self.ImgBuldingRedDot, self.OnCheckGuildRedPoint, self, RedPointConditionGroup.Guild)

    self:AddRedPointEvent(self.BtnPartner, self.OnCheckPartnerRedPoint, self, RedPointConditionGroup.Partner)

    self:AddRedPointEvent(self.BtnMember.ReddotObj, self.OnCheckMemberNews, self, RedPointConditionGroup.Member)
    self:AddRedPointEvent(self.BtnRecharge.ReddotObj, self.OnCheckRechargeNews, self, RedPointConditionGroup.Recharge)

    self:AddRedPointEvent(self.BtnBag, self.OnCheckBagNews, self, RedPointConditionGroup.Bag)
    --self:AddRedPointEvent(self.BtnStore, self.OnCheckStoreBlueDot, self, { XRedPointConditions.Types.CONDITION_MAIN_STORE })

    -- 活动简介红点：改走 Agency RegisterRedPointGO("root")，由红点树 Refresh 自动 SetActive ReddotObj
    XMVCA.XActivityCenter:RegisterRedPointGO("root", self.BtnActivityBrief.ReddotObj)
    XMVCA.XActivityCenter:ForceRefresh()
    -- 展开按钮红点
    self:AddRedPointEvent(self.BtnOpen, self.OnCheckOpenRedPoint, self, RedPointConditionGroup.Open)
end

function XUiMainRightMid:CheckGuildOpen()
    if XUiManager.IsHideFunc then return end

    local guildOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Guild)
    self.BtnGuild:SetDisable(not guildOpen)

    -- PS: 这里因为删除XFunctionManager.IsDuringTime方法，因此直接设置为true
    local guildIsDuringTime = true -- XFunctionManager.IsDuringTime(XFunctionManager.FunctionName.Guild)
    self.BtnGuild.gameObject:SetActiveEx(guildIsDuringTime)
end

function XUiMainRightMid:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_DRAW_ACTIVITYCOUNT_CHANGE, self.CheckDrawTag, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_EQUIP_GUIDE_REFRESH_TARGET_STATE, self.OnCheckMemberTag, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DAYLY_REFESH_RECHARGE_BTN, self.OnCheckRechargeNews, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_RIGHTMIDTYPE_CHANGE, self.OnRightMidTypeChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnMenuTypeSync, self)

    -- 活动简介红点 GO 注销（避免 GO 销毁后 Agency 仍持有悬挂引用）
    XMVCA.XActivityCenter:UnregisterRedPointGO("root", self.BtnActivityBrief.ReddotObj)


    if self.guildTimer then
        XScheduleManager.UnSchedule(self.guildTimer)
        self.guildTimer = nil
    end

    XDataCenter.DormManager.StopDormRedTimer()
end

function XUiMainRightMid:OnDestroy()
    self._FuncBtnStore:ReleaseReddotEvents()
end

function XUiMainRightMid:OnNotify(evt)
end

-- 主界面镜头/二级菜单显示模式被外部强制切换（场景提示/拍照返回主界面等），
-- 菜单态归 MenuState 持有，经 SetRightMidType 同步（不播动画，仅设状态+广播）
function XUiMainRightMid:OnRightMidTypeChange(menuType)
    self.Parent:GetSystem("MenuState"):SetRightMidType(menuType)
end

function XUiMainRightMid:CheckFilterFunctions()
    self.BtnStore.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.ShopCommon)
    and not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.ShopActive))
    self.BtnBag.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Bag))
    self.BtnRecharge.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Deposit))
    self.BtnMember.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Character))
    self.BtnTask.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Task))
    --self.BtnSkipTask.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.TaskStory))
    if self.BtnSkipTask then
        self.BtnSkipTask.gameObject:SetActiveEx(false)
    end
    self.BtnPartner.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Partner) and not XUiManager.IsHideFunc)
    local isHideForReview = XUiManager.IsHideFunc
    self.BtnBuilding.gameObject:SetActiveEx(not isHideForReview and not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Dorm))
    self.BtnReward.gameObject:SetActiveEx(not isHideForReview and not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.DrawCard))
    self.BtnActivityBrief.gameObject:SetActiveEx(not isHideForReview and not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.ActivityBrief))
end

--副本入口
function XUiMainRightMid:OnBtnFight()
    local dict = {}
    dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnFight
    dict["role_level"] = XPlayer.GetLevel()
    CS.XRecord.Record(dict, "200004", "UiOpen")
    if XFubenConfigs.DebugOpenOldMainUi then
        XLuaUiManager.Open("UiFuben")
    else
        XLuaUiManager.Open("UiNewFuben")
    end
end

--任务入口
function XUiMainRightMid:OnBtnTask()
    if not XUiManager.IsHideFunc and not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Task) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnTask)
    XLuaUiManager.Open("UiTask")
    
    return true
end

--任务跳转按钮点击
function XUiMainRightMid:OnBtnSkipTask()
    if not self.ShowTaskId or self.ShowTaskId <= 0 then
        XLuaUiManager.Open("UiTask", XDataCenter.TaskManager.TaskType.Story)
    else
        local taskData = XDataCenter.TaskManager.GetTaskDataById(self.ShowTaskId)
        local needSkip = taskData and taskData.State < XDataCenter.TaskManager.TaskState.Achieved
        if needSkip then
            if XDataCenter.RoomManager.RoomData ~= nil then
                local title = CSXTextManagerGetText("TipTitle")
                local cancelMatchMsg = CSXTextManagerGetText("OnlineInstanceQuitRoom")
                XUiManager.DialogTip(title, cancelMatchMsg, XUiManager.DialogType.Normal, nil, function()
                    XLuaUiManager.RunMain()
                    local skipId = XDataCenter.TaskManager.GetTaskTemplate(self.ShowTaskId).SkipId
                    XFunctionManager.SkipInterface(skipId)
                end)
            else
                local skipId = XDataCenter.TaskManager.GetTaskTemplate(self.ShowTaskId).SkipId
                XFunctionManager.SkipInterface(skipId)
            end
        else
            XLuaUiManager.Open("UiTask", XDataCenter.TaskManager.TaskType.Story)
        end
    end
end

--宿舍入口
function XUiMainRightMid:OnBtnBuilding()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Dorm) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnBuilding)
    --self.RootUi:ChangeLowPowerState(self.RootUi.LowPowerState.None)
    XHomeDormManager.EnterDorm()
end

--研发入口
function XUiMainRightMid:OnBtnReward()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.DrawCard) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnDrawMain)
    XDataCenter.DrawManager.MarkActivityDraw()
    XDataCenter.DrawManager.OpenDrawUi()
end

--伙伴入口
function XUiMainRightMid:OnBtnPartner()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Partner) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnPartner)
    XDataCenter.PartnerManager.OpenUiPartnerMain(false, DefaultType)
end

function XUiMainRightMid:CheckDrawTag()
    self:OnCheckDrawActivityTag(XDataCenter.DrawManager.CheckDrawActivityCount())
end

--副本入口进度更新
function XUiMainRightMid:RefreshFubenProgress()
    -- 主线
    local isClear = self:RefreshMainLineProgress()
    if not isClear then return end

    -- 提审服屏蔽主线外的关卡
    if XUiManager.IsHideFunc then return end
    
    -- 外篇旧闻
    isClear = self:RefreshExtraProgress()
    if not isClear then return end

    -- 主线与外章普通全部完成，据点战未完成时，显示据点战
    if XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Bfrt) then
        local chapterId = XDataCenter.BfrtManager.GetActiveChapterId()
        if chapterId then
            local passCount = XDataCenter.BfrtManager.GetChapterPassCount(chapterId)
            local stageCount = XDataCenter.BfrtManager.GetChapterGroupCount(chapterId)
            if passCount < stageCount then
                local chapterCfg = XDataCenter.BfrtManager.GetChapterCfg(chapterId)
                self.TxtCurChapter.text = chapterCfg.ChapterEn
                self.TxtCurDifficult.text = CSXTextManagerGetText("BfrtStateNotPassed")
                return
            end
        end
    end
end

-- 刷新主线进度
function XUiMainRightMid:RefreshMainLineProgress()
    local isFindViewModel = false
    local isLastChapter = false -- 是否是最后一章
    local chapterViewModel = nil

    local groupCfgs = XDataCenter.FubenMainLineManager:ExGetChapterGroupConfigs()
    for i, config in ipairs(groupCfgs) do
        local chapterViewModels = XDataCenter.FubenMainLineManager:ExGetChapterViewModels(config.Id, XDataCenter.FubenManager.DifficultNormal)
        for j, viewModel in ipairs(chapterViewModels) do
            -- 遍历到上锁，直接结束
            if viewModel:GetIsLocked() then
                isFindViewModel = true
                break

            -- 解锁
            elseif not viewModel:GetIsLocked() then
                chapterViewModel = viewModel
                isLastChapter = i == #groupCfgs and j == #chapterViewModels
                if not viewModel:CheckIsPassed() then
                    isFindViewModel = true
                    break
                end
            end
        end

        if isFindViewModel then
            break
        end
    end

    -- 刷新主线进度
    local progress, difficult = chapterViewModel:GetUiMainProgress()
    if not progress then
        local extralData = chapterViewModel:GetExtralData()
        if extralData.MainId == XDataCenter.FubenMainLineManager.TRPGChapterId then
            progress = chapterViewModel:GetName()
        else
            progress = tostring(extralData.OrderId) .. "-" .. tostring(chapterViewModel:GetNormalChapterNextStageOrderId())
        end
        difficult = CSXTextManagerGetText("DifficultMode") .. CSXTextManagerGetText("Difficult" .. XDataCenter.FubenManager.DifficultNormal)
    end
    self.TxtCurChapter.text = progress
    self.TxtCurDifficult.text = difficult
    
    local isClear = isLastChapter and chapterViewModel:CheckIsPassed()
    return isClear
end

-- 刷新外篇旧闻进度
function XUiMainRightMid:RefreshExtraProgress()
    local clearData = XDataCenter.ExtraChapterManager.GetChapterClearData()
    local extraClear = clearData and clearData.ChapterId and clearData.IsClear and clearData.AllChapterClear
    if not extraClear then
        self.TxtCurChapter.text = clearData.StageTitle .. "-" .. clearData.LastStageOrder
        self.TxtCurDifficult.text = CSXTextManagerGetText("DifficultMode") .. CSXTextManagerGetText("Difficult" .. XDataCenter.FubenManager.DifficultNormal)
    end
    return extraClear
end

function XUiMainRightMid:IsMainLineClear(curChapterOrderId, progressOrder, curStageCount, chapterListTotal)
    if curChapterOrderId == XDataCenter.FubenMainLineManager.TRPGChapterId then
        return XDataCenter.TRPGManager.IsTRPGClear()
    else
        return curChapterOrderId == chapterListTotal and progressOrder == curStageCount
    end
end

-------------活动中心总入口 Begin-------------------
-- 显隐口径归新活动中心（XActivityCenterAgency:ExCheckEntryShow）：常驻开放，只受功能号与服务端屏蔽开关约束，
-- 不再读旧简报表 ActivityBrief.TimeId；旧 CheckActivityBriefOpen 仅供旧简报面板自用，勿在此复用
function XUiMainRightMid:UpdateBtnActivityBrief()
    self.BtnActivityBrief.gameObject:SetActiveEx(XMVCA.XActivityCenter:ExCheckEntryShow())
end

function XUiMainRightMid:OnBtnActivityBrief()
    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    local dict = {}
    dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnActivityBrief
    dict["role_level"] = XPlayer.GetLevel()
    CS.XRecord.Record(dict, "200004", "UiOpen")
    XMVCA.XActivityCenter:ExOpenActivityCenter()
end
-------------活动中心总入口 End-------------------
-------------活动入口 Begin-------------------
-- BtnActivityEntry1~5 的整套逻辑（按配置点亮/红点/文案/点击跳转/每秒刷新定时器）已收拢到
-- XUiMainRightMidDebugEntry，面板侧只保留一个创建入口，见下方「活动入口调试节点」
-------------活动入口 End-------------------
-------------活动入口调试节点 Begin-------------------
-- 调试节点是独立 XUiNode，生命周期由框架随父节点转发，同时承接 ActivityEntry 的全部业务逻辑；
-- Editor/调试包之外 Create 返回 nil，面板对其零依赖
function XUiMainRightMid:InitDebugActivityEntry()
    -- 惰性 require：调试节点文件后续可能随 PanelActive 一起删除，缺失时不应拖垮整个面板
    local XUiMainRightMidDebugEntry = require("XUi/XUiMain/Panels/XUiMainRightMidDebug")
    self.DebugEntry = XUiMainRightMidDebugEntry.Create(self, self.RootUi)
end
-------------活动入口调试节点 End-------------------
-------------回归活动入口 Begin-------------

function XUiMainRightMid:InitDragProxy()
    if not self.PanelFirst then
        return
    end
    
    local dragProxy = self.PanelFirst:GetComponent(typeof(CsXUGuiDragProxy))
    if not dragProxy then
        dragProxy = self.PanelFirst.gameObject:AddComponent(typeof(CsXUGuiDragProxy))
    end
    dragProxy:RegisterHandler(handler(self, self.OnDragSwitch))
end

function XUiMainRightMid:OnDragSwitch(state, eventData)
    if state == CsXUGuiDragProxy.BEGIN_DRAG then
        self.DragY = eventData.position.y
    elseif state == CsXUGuiDragProxy.END_DRAG then
        local tmpY = eventData.position.y
        local subY = tmpY - self.DragY
        if math.abs(subY) < MinDragYDistance then
            return
        end
        local isShow = tmpY > self.DragY
        -- 拖拽展开/收起与点击同链路（SetSubPanelShown：解锁不通过时静默忽略，不弹提示）
        self:SetSubPanelShown(isShow)

        -- 埋点
        if isShow then
            XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.DragAnimPanelRightMidSecond)
        else
            XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.DragAnimPanelRightMid)
        end
    end
end

-- 用户交互（点击/拖拽/大弹窗关闭）展开/收起二级面板的统一入口，恢复旧版完整过渡：
-- 本面板只管存档、IsShowSubPanel 与一级按钮区显隐；
-- 过渡动画（RightMidSecondEnable/Disable + Left/Right UiEnable/Disable）、Terminal 开关、菜单态、相机推近归 MenuState System 编排
-- 返回 isUnlock, desc（仅展开方向判定解锁；拖拽等静默入口可忽略返回值不提示）
function XUiMainRightMid:SetSubPanelShown(isShow)
    if self.IsShowSubPanel == isShow then
        return true
    end

    if isShow then
        -- 判断是否开启
        local isUnlock, desc = XFunctionManager.CheckUiNodeIsUnlockByFunctionShowId(XFunctionConfig.FunctionalShowId.UiMainBtnOpen)
        if not isUnlock then
            return false, desc
        end
    end

    self:UpdateSubPanelState(isShow)
    self.IsShowSubPanel = isShow
    self:SetBtnOpenSelectState(isShow)

    -- 过渡完成回调是"本次切换"的收尾：中途再发生任何切换（计数已变）说明本次动作已被取代，回调作废，
    -- 防止旧的展开回调在主菜单态下把按钮区藏掉
    self._SwitchSeq = (self._SwitchSeq or 0) + 1
    local seq = self._SwitchSeq

    local menuState = self.Parent:GetSystem("MenuState")
    if isShow then
        -- 展开时一级按钮区等 RightMidSecondEnable 播完再收起（BtnOpen 在底部栏可再点收起）；
        -- 过渡回调可能晚于面板销毁到达，IsValid 闸门丢弃过期回调（Release 已清空 Transform）
        menuState:OnShowTerminal(true, function()
            if not self:IsValid() or self._SwitchSeq ~= seq then return end
            self:SetRightMidButtonsVisible(false)
        end)
    else
        -- 收起时恢复一级按钮区与底部栏
        self:SetRightMidButtonsVisible(true)
        menuState:OnShowMain(true)
    end
    return true
end

function XUiMainRightMid:OnBtnOpenClick()
    -- 二级面板已展开时再次点击收起（原收起按钮已从设计中移除，BtnOpen 兼任展开/收起开关）
    if self.IsShowSubPanel then
        self:OnBtnCloseClick()
        return
    end

    local isUnlock, desc = self:SetSubPanelShown(true)
    if not isUnlock then
        XUiManager.TipMsg(desc)
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.ClickAnimPanelRightMidSecond)
end

function XUiMainRightMid:OnBtnCloseClick()
    self:SetSubPanelShown(false)
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.ClickAnimPanelRightMid)
end

-- BtnOpen 选中态跟随二级面板开关：展开置 Select、收起回 Normal
-- （prefab 上 BtnOpen 是 Button 类型，指针抬起时框架会把状态回成 Normal，故在状态切换处显式补设；
-- Select 态框架不自恢复位，指针移出与二次按下都不会丢）
function XUiMainRightMid:SetBtnOpenSelectState(isSelected)
    local state = isSelected and CS.UiButtonState.Select or CS.UiButtonState.Normal
    self.BtnOpen:SetButtonState(state)
    -- TempState 是指针移出时框架恢复的缓存态（OnPointerDown 存按下前状态）：
    -- 收起置 Normal 后若残留旧 Select，鼠标移出会被 OnPointerExit 灌回，故同步清成目标态
    self.BtnOpen.TempState = state
end

-- 构建期/压栈恢复专用（OnEnable 调用）：按存档设菜单态不播动画，
-- Terminal 显隐随后由 SkinNode:OnEnable 的 UpdateRightMenu→OnShow* 驱动（含相机与二级面板恢复）；
-- 用户交互路径走 SetSubPanelShown（播完整过渡动画），不再经本方法
function XUiMainRightMid:RefreshSubPanelState(show, checkUnlock)
    if self.IsShowSubPanel == show then
        return
    end

    if checkUnlock and show then
        -- 判断是否开启
        local isUnlock = XFunctionManager.CheckUiNodeIsUnlockByFunctionShowId(XFunctionConfig.FunctionalShowId.UiMainBtnOpen)

        if not isUnlock then
            show = false
        end
    end

    self:UpdateSubPanelState(show)
    self.IsShowSubPanel = show
    -- 构建期/压栈恢复也要对齐 BtnOpen 选中态（如关主界面时二级面板展开，重开时按钮须直接是 Select）
    self:SetBtnOpenSelectState(show)

    -- 同步菜单态（仅设态广播，不播动画）
    -- （OnEnable 构建期调用时 Terminal 尚未创建，故不在本方法内直接 Open/Close）
    local menuState = self.Parent:GetSystem("MenuState")
    menuState:SetRightMidType(show and MenuType.Second or MenuType.Main)
end

-- 菜单态广播对齐（收口旁路失步）：二级面板被不经 SetSubPanelShown 的链路收起/展开时
-- （如引导 EVENT_GUIDE_START→MenuState:OnShowMain→Terminal:Close），IsShowSubPanel/存档/BtnOpen 选中态无人刷新；
-- MenuState 广播即唯一事实源，此处对齐三件套。用户交互链（SetSubPanelShown/RefreshSubPanelState）先置标志再广播，一致时 no-op
-- 一级按钮区显隐归用户交互链与 OnEnableUi 收口（不与 Timeline 激活轨道抢写），旁路链在此对齐防"二级已关按钮区仍藏"残态
function XUiMainRightMid:OnMenuTypeSync(menuType)
    if not self:IsValid() then return end
    local show = menuType == MenuType.Second
    if self.IsShowSubPanel == show then
        return
    end
    self.IsShowSubPanel = show
    self:UpdateSubPanelState(show)
    self:SetBtnOpenSelectState(show)
    self:SetRightMidButtonsVisible(not show)
end

-- 一级按钮区显隐（RightMid/PanelRightBottom 均为本面板子节点）：
-- 展开时仅隐藏一级按钮区，PanelRightBottom 底部栏保持显示（BtnOpen 可再次点击收起二级面板）
function XUiMainRightMid:SetRightMidButtonsVisible(visible)
    local rightMid = self.Transform:Find("RightMid")
    rightMid.gameObject:SetActiveEx(visible)
    if visible then
        local bottom = self.Transform:Find("PanelRightBottom")
        if bottom then
            bottom.gameObject:SetActiveEx(true)
        end
    end
end

-- 构建期/压栈恢复专用（OnEnable 调用，Terminal 就绪时）：Terminal 直开不播动画（对齐旧 UiMain 栈恢复保持展开）
function XUiMainRightMid:SetSubPanelTerminal(show)
    local skinNode = self.Parent
    if show then
        skinNode.Terminal:Open()
        self:SetRightMidButtonsVisible(false)
    else
        skinNode.Terminal:Close()
        self:SetRightMidButtonsVisible(true)
    end
end

function XUiMainRightMid:GetSubPanelState()
    local key = string.format("UiMain_%s_%s", SubPanelState, XPlayer.Id)
    local state = XSaveTool.GetData(key)
    if state == nil then
        return false
    end
    return state
end

function XUiMainRightMid:UpdateSubPanelState(state)
    local key = string.format("UiMain_%s_%s", SubPanelState, XPlayer.Id)
    XSaveTool.SaveData(key, state)
end

--商店入口
function XUiMainRightMid:OnBtnStore()
    if XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.ShopCommon)or XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.ShopActive) then
        XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnStore)
        XLuaUiManager.Open("UiShop", XShopManager.ShopType.Common)
        
        -- 消除首次蓝点
        XPlayerManager.RequestRecordPlayerPoint(XFunctionConfig.FunctionalShowId.UiMainBtnStore, XFunctionConfig.RedPointType.NewbieFirstShow)

        -- 消除更新蓝点
        if XSaveTool.GetData("IsUiMainBtnStoreBlue"..XPlayer.Id) == 1 then
            XSaveTool.SaveData("IsUiMainBtnStoreBlue"..XPlayer.Id, 0)
            self.BtnStore:ShowReddot(false)
        end
    end
end

function XUiMainRightMid:OnCheckStoreBlueDot(count)
    self.BtnStore:ShowReddot(count >= 0)
end

--商店开启状态
function XUiMainRightMid:OnCheckStore()
    local isOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ShopCommon)
            or XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ShopActive)
    --self.BtnStore:SetDisable(not isOpen)
    self._FuncBtnStore:SetUnlockByHand(isOpen)
end

--仓库入口
function XUiMainRightMid:OnBtnBag()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Bag) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnBag)
    XLuaUiManager.Open("UiBag")
end

--充值入口
function XUiMainRightMid:OnBtnRecharge()
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnRecharge)
    XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.Recommend)
end

--成员入口
function XUiMainRightMid:OnBtnMember()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Character) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnMember)

    --region 【v2.8，主干】【联机邀请提示】在主界面收到好友邀请后进入成员界面，邀请弹窗会有残留
    XEventManager.DispatchEvent(XEventId.EVENT_ARENA_HIDE_INVITATION)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_HIDE_INVITE)
    --endregion
    XLuaUiManager.Open("UiCharacterSystemV2P6")
end

-- 公会
function XUiMainRightMid:OnBtnGuildClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Guild) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnGuild)
    --self.RootUi:ChangeLowPowerState(self.RootUi.LowPowerState.None)
    XDataCenter.GuildDormManager.EnterGuildDorm(nil, nil, function()
        --工会在场景加载完成才会打开界面，需要在加载场景时就暂停陀螺仪动画，否则陀螺仪动画会影响公会场景
        -- SwitchableScene 由 Ui 层持有（新 UiMain / 旧 UiMain），经 RootUi 访问
        if self.RootUi and self.RootUi.SwitchableScene then
            self.RootUi.SwitchableScene:Stop()
        end
    end)
end

function XUiMainRightMid:OnCheckGuildRedPoint(count)
    if not XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Guild) then
        self.ImgBuldingRedDot.gameObject:SetActiveEx(false)
        return
    end
    self.ImgBuldingRedDot.gameObject:SetActiveEx(count >= 0)
end
-------------回归活动入口 End-------------

--伙伴红点
function XUiMainRightMid:OnCheckPartnerRedPoint(count)
    self.BtnPartner:ShowReddot(count >= 0)
end

--任务红点
--[[
function XUiMainRightMid:OnCheckTaskNews(count)
    self.BtnTask:ShowReddot(count >= 0)
end--]]

--宿舍红点
function XUiMainRightMid:OnCheckBuildingNews(count)
    self.BtnBuilding:ShowReddot(count >= 0)
end

--研发红点
function XUiMainRightMid:OnCheckARewardNews(count)
    self.BtnReward:ShowReddot(count >= 0)
end

--成员红点
function XUiMainRightMid:OnCheckMemberNews(count)
    self.BtnMember:ShowReddot(count >= 0)
end

--成员装备推荐Tag
function XUiMainRightMid:OnCheckMemberTag()
    local hasTarget = XMVCA.XTeamRecommend:GetFirstServerCharacterTargetId() ~= nil
    self.BtnMember:ShowTag(hasTarget)
    self.BtnEquipGuide.ReddotObj.gameObject:SetActiveEx(hasTarget and XMVCA.XTeamRecommend:CheckHasTargetEquipCanWear())
end

function XUiMainRightMid:SetBtnEquipGuideState(state)
    self.BtnEquipGuide.enabled = state
end

--充值红点
function XUiMainRightMid:OnCheckRechargeNews()
    local isShowRedPoint = XDataCenter.PurchaseManager.FreeLBRed() or XDataCenter.PurchaseManager.AccumulatePayRedPoint() or XDataCenter.PurchaseManager.CheckYKContinueBuy()
            or XDataCenter.PurchaseManager.GetRecommendManager():GetIsShowRedPoint()
    if self.BtnRecharge then
        self.BtnRecharge:ShowReddot(isShowRedPoint)
    end
end

--研发活动标签
--鬼泣五联动卡池【联动】标签
function XUiMainRightMid:CheckCollaborationTag()
    local devilMayCryTag = XUiHelper.TryGetComponent(self.BtnReward.transform, "Tab3", nil)
    -- 新皮肤 prefab 的 BtnReward 未迁 Tab3 节点（Tab2/Tab4 同款判空，见 OnCheckDrawFreeTicketTag/CheckDrawDiscountTag）
    if not devilMayCryTag then
        return
    end
    devilMayCryTag.gameObject:SetActiveEx(XDataCenter.DrawManager.CheckCollaborationDrawOpen())
end

function XUiMainRightMid:OnCheckDrawActivityTag(IsShow)
    if XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.DrawCard) then
        self.BtnReward:ShowTag(IsShow)
    else
        self.BtnReward:ShowTag(false)
    end
end

function XUiMainRightMid:OnCheckDrawFreeTicketTag(isShow)
    local freeTag = XUiHelper.TryGetComponent(self.BtnReward.transform, "Tab2", nil)
    if not freeTag then
        return
    end
    if XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.DrawCard) then
        freeTag.gameObject:SetActiveEx(isShow >= 0)
    else
        freeTag.gameObject:SetActiveEx(false)
    end
end

-- 检查是否有抽卡折扣Tag
function XUiMainRightMid:CheckDrawDiscountTag()
    local discountTag = XUiHelper.TryGetComponent(self.BtnReward.transform, "Tab4", nil)
    if not discountTag then
        return
    end
    if XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.DrawCard) then
        discountTag.gameObject:SetActiveEx(XDataCenter.DrawManager.IsShowMainButtonDiscount())
    else
        discountTag.gameObject:SetActiveEx(false)
    end
end

--展开按钮红点
function XUiMainRightMid:OnCheckOpenRedPoint(count)
    self.BtnOpen:ShowReddot(count >= 0)
end

--仓库红点
function XUiMainRightMid:OnCheckBagNews(count)
    self.BtnBag:ShowReddot(count >= 0)
end

return XUiMainRightMid
