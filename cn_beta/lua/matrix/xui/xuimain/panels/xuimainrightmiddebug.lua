--- 主界面右中列活动入口（BtnActivityEntry1~5）调试节点
--- 原 BtnActivityEntry1~4 由 SpecialActivity 配置驱动的整套逻辑（点亮/红点/文案/点击跳转/每秒刷新定时器）
--- 已从 XUiMainRightMid 全部收拢到这里，面板侧只保留一个调试开关调用。
--- 本节点在 Editor/调试包下额外 clone BtnActivityEntry1 得到 BtnActivityEntry5 常亮，
--- 点击跳聚合章节页 MainAggregateChapter/BtnActivity 改版前的旧目标 UiActivityChapter，
--- 用于活动配置没有可用入口时仍能验证旧版活动章节界面。
--- PanelActive 是旧入口容器，后续版本可能整节点删除：节点/模板缺失时对应逻辑静默跳过，
--- 创建与刷新均 xpcall 兜底，失败只打一条错误，不影响主界面其余按钮。
---@class XUiMainRightMidDebugEntry : XUiNode
local XUiMainRightMidDebugEntry = XClass(XUiNode, "XUiMainRightMidDebugEntry")

local TemplateName = "BtnActivityEntry1"
local CloneName = "BtnActivityEntry5"
local PanelActivePath = "RightMid/PanelFirst/PanelActive"
-- 旧入口按配置最多点亮 4 个（Entry1~4），Entry5 是调试副本专用
local EntryMaxCount = 5

---Pro 定时器回调：handler 必须是稳定引用且能按 (handler, handlerObj) 取消，
---因此提成类上的静态方法，实例方法引用每次取值都不稳定
---@param debugEntry XUiMainRightMidDebugEntry
function XUiMainRightMidDebugEntry.OnSecond(debugEntry)
    debugEntry:OnActivityEntrySecond()
end

---宿主面板只提供容器与节点引用，本节点实例作为 handlerObj 交给 Pro 定时器
---构造额外参数由 XUiNode 存进 _arg 并在 OnStart 透传，故不覆写基类 Ctor
---@param rightMid XUiMainRightMid
function XUiMainRightMidDebugEntry:OnStart(rightMid)
    self.RightMid = rightMid
    -- 红点事件 id 列表：旧入口按配置逐条注册，重排前须先注销
    self.BtnActivityEntryRedPointEventIds = {}
    local ok, err = xpcall(self.CreateDebugEntry, debug.traceback, self)
    if not ok then
        XLog.Error("[XUiMainRightMidDebugEntry] 创建调试活动入口失败: " .. tostring(err))
    end
end

function XUiMainRightMidDebugEntry:OnEnable()
    self:InitBtnActivityEntry()
    XScheduleManagerPro.UnSchedule(XUiMainRightMidDebugEntry.OnSecond, self)
    XScheduleManagerPro.ScheduleForever(XUiMainRightMidDebugEntry.OnSecond, self, XScheduleManagerPro.SECOND)
end

function XUiMainRightMidDebugEntry:OnDisable()
    XScheduleManagerPro.UnSchedule(XUiMainRightMidDebugEntry.OnSecond, self)
    self:ClearBtnActivityEntryRedPointEventIds()
end

function XUiMainRightMidDebugEntry:OnDestroy()
    self:ClearBtnActivityEntryRedPointEventIds()
    -- 克隆节点不走 prefab 的池化生命周期，显式撤回调，避免 XLuaCallback 池里留下悬挂的 object+function 引用
    if not XTool.UObjIsNil(self.DebugEntryXButton) then
        self.DebugEntryXButton:RemoveLuaEventListener()
    end
    self.DebugEntryXButton = nil
    local cloneGo = self.DebugEntryGo
    self.DebugEntryGo = nil
    if XTool.UObjIsNil(cloneGo) then
        return
    end
    XUiHelper.Destroy(cloneGo)
end

--region 活动入口（原 XUiMainRightMid 逻辑，整体迁移）

---按配置点亮本期开放的入口：先全藏，再按 GetNowActivityEntryConfig() 的数量逐个点亮并挂跳转与红点
function XUiMainRightMidDebugEntry:InitBtnActivityEntry()
    self:SetBtnActivityEntryHide()
    self:ClearBtnActivityEntryRedPointEventIds()
    if XUiManager.IsHideFunc then
        return
    end
    local configs = XDataCenter.ActivityBriefManager.GetNowActivityEntryConfig()
    for index, config in ipairs(configs) do
        local btn = self.RightMid["BtnActivityEntry" .. index]
        if btn then
            btn:SetSprite(config.Bg)
            -- GroupIndex 承载槽位号，点击时 C# 原样回传给同一个类级回调，无需为每个活动建闭包
            btn.GroupIndex = index
            btn:AddLuaEventListener(self.OnClickBtnActivityEntry, self)
            btn.gameObject:SetActiveEx(true)
            local redPointConditions = XActivityBriefConfigs.GetRedPointConditionsBySkipId(config.SkipId)
            local redPointParam = XActivityBriefConfigs.GetRedPointParamBySkipId(config.SkipId)
            if redPointConditions then
                local redPointEventId = self:AddRedPointEvent(btn, function(_, count) self:OnCheckActivityEntryRedPointByIndex(index, count) end, self, redPointConditions, redPointParam)
                table.insert(self.BtnActivityEntryRedPointEventIds, redPointEventId)
            else
                btn:ShowReddot(false)
            end
        end
    end
    -- Entry5 不参与配置点亮，由调试副本常亮，这里跳过以免被误藏
    for i = #configs + 1, EntryMaxCount - 1 do
        local btn = self.RightMid["BtnActivityEntry" .. i]
        if btn then
            btn:RemoveLuaEventListener()
            btn.gameObject:SetActiveEx(false)
        end
    end
end

function XUiMainRightMidDebugEntry:ClearBtnActivityEntryRedPointEventIds()
    for _, redPointId in pairs(self.BtnActivityEntryRedPointEventIds or {}) do
        self:RemoveRedPointEvent(redPointId)
    end
    self.BtnActivityEntryRedPointEventIds = {}
end

---活动数量变化时重排；Entry5 由调试副本自己负责补亮，不在此处处理
function XUiMainRightMidDebugEntry:UpdateBtnActivityEntry()
    if XDataCenter.ActivityBriefManager.CheckIsNewSpecialActivityOpen() then
        self:InitBtnActivityEntry()
    end
end

---Entry1~4 全部隐藏（不含 Entry5，Entry5 归调试副本管理）
function XUiMainRightMidDebugEntry:SetBtnActivityEntryHide()
    for index = 1, EntryMaxCount - 1 do
        local btn = self.RightMid["BtnActivityEntry" .. index]
        if btn then
            btn.gameObject:SetActiveEx(false)
        end
    end
end

---Entry1~4 点击：index 由 init 时写进 GroupIndex，点击时 C# 原样回传，
---按 index 重新取当前配置（活动列表可能已重排，不能用绑定时捕获的旧 config）
---@param index number 槽位号，对应 GetNowActivityEntryConfig() 的数组下标
function XUiMainRightMidDebugEntry:OnClickBtnActivityEntry(index)
    local config = XDataCenter.ActivityBriefManager.GetNowActivityEntryConfig()[index]
    if not config then
        return
    end
    local id = config.Id
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.MainRightTopActivity, id) then
        return
    end
    local dict = {}
    dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne["BtnUiMainBtnActivityEntry" .. index]
    dict["role_level"] = XPlayer.GetLevel()
    CS.XRecord.Record(dict, "200004", "UiOpen")
    local skipId = XActivityBriefConfigs.GetActivityEntrySkipId(id)
    XFunctionManager.SkipInterface(skipId)
end

function XUiMainRightMidDebugEntry:CheckBtnActivityEntryRedPoint()
    for _, redPointEventId in ipairs(self.BtnActivityEntryRedPointEventIds) do
        XRedPointManager.Check(redPointEventId)
    end
end

function XUiMainRightMidDebugEntry:OnCheckActivityEntryRedPointByIndex(index, count)
    local btn = self.RightMid["BtnActivityEntry" .. index]
    if not btn then
        return
    end
    btn:ShowReddot(count >= 0)
end

---入口文案：ManagerName 是表尾字段，空值可能带回车符，先裁剪再查类
function XUiMainRightMidDebugEntry:UpdateBtnActivityCustomText()
    local configs = XDataCenter.ActivityBriefManager.GetNowActivityEntryConfig()
    for index, config in ipairs(configs) do
        local managerName = config.ManagerName
        if not string.IsNilOrEmpty(managerName) then
            managerName = string.gsub(managerName, "^%s*(.-)%s*$", "%1")
        end
        local btn = self.RightMid[string.format("BtnActivityEntry%s", index)]
        local panelTime = self.RightMid[string.format("PanelTime%s", index)]
        if btn and panelTime then
            local content
            if not string.IsNilOrEmpty(managerName) then
                local cls = XDataCenter[managerName] or XMVCA[managerName]
                if cls and cls.ExGetRightMidCustomText then
                    content = cls:ExGetRightMidCustomText()
                end
            end
            if string.IsNilOrEmpty(content) then
                panelTime.gameObject:SetActiveEx(false)
            else
                panelTime.gameObject:SetActiveEx(true)
                btn:SetNameByGroup(0, content)
            end
        end
    end
end

---每秒刷新：宿主面板的 ActivityBrief 刷新属于正常业务，不能被本调试节点的异常带崩，
---因此整段 xpcall 兜底，单帧失败只记一次错误，下个 tick 继续
function XUiMainRightMidDebugEntry:OnActivityEntrySecond()
    local ok, err = xpcall(self.RefreshAll, debug.traceback, self)
    if not ok then
        XLog.Error("[XUiMainRightMidDebugEntry] 每秒刷新失败: " .. tostring(err))
    end
end

---刷新顺序沿用迁移前语义：先刷新三项，最后判断到期并自取消
---总入口 BtnActivityBrief 的显隐已归新活动中心（常驻开放，不随旧 ActivityBrief 时间变化），此处不再每秒重算
---Entry5 的补亮放在到期判断之前，活动到期后调试入口仍要保持可用
function XUiMainRightMidDebugEntry:RefreshAll()
    self:UpdateBtnActivityEntry()
    self:CheckBtnActivityEntryRedPoint()
    self:UpdateBtnActivityCustomText()
    self:RefreshShow()
    if self.ActivityEntryEndTimeStamp <= XTime.GetServerNowTimestamp() then
        -- 派发期间取消走 _Pendings 挂起删除，本帧末统一移除，自取消安全
        XScheduleManagerPro.UnSchedule(XUiMainRightMidDebugEntry.OnSecond, self)
    end
end

--endregion

--region 调试副本入口（Entry5）

---旧入口容器：prefab 改版后可能已不存在
---@return UnityEngine.Transform|nil
function XUiMainRightMidDebugEntry:GetPanelActive()
    if XTool.UObjIsNil(self.RightMid.Transform) then
        return nil
    end
    local panelActive = self.RightMid.Transform:Find(PanelActivePath)
    if XTool.UObjIsNil(panelActive) then
        return nil
    end
    return panelActive
end

---clone 模板得到独立的第 5 个入口，避免与旧入口共用同一按钮的状态、回调与红点
function XUiMainRightMidDebugEntry:CreateDebugEntry()
    local panelActive = self:GetPanelActive()
    if not panelActive then
        return
    end
    local templateXButton = self.RightMid[TemplateName]
    if XTool.UObjIsNil(templateXButton) then
        return
    end
    local templateTransform = templateXButton.transform
    local cloneGo = XUiHelper.Instantiate(templateTransform.gameObject, panelActive)
    cloneGo.name = CloneName
    -- 模板可能带着旧入口的红点/选中/按下态，克隆体从干净态起
    local cloneXButton = cloneGo.transform:GetComponent("XUiButton")
    cloneXButton:ShowReddot(false)
    cloneXButton:SetButtonState(CS.UiButtonState.Normal)
    -- PanelActive 上是 XAutoLayoutGroup，位置由布局组按激活子节点顺序重排，
    -- 不写死坐标，挂在末尾即作为第 5 个入口随 Entry1~4 一起排布
    cloneGo:SetActiveEx(true)
    self.DebugEntryGo = cloneGo
    -- AddLuaEventListener(类级方法, self)：C# 池化 Lua 回调，只记 object+function 不建闭包，
    -- 零 GC 且泄露时能直接看出是哪个类的哪个方法；随节点销毁自动回收
    cloneXButton:AddLuaEventListener(self.OnClickEntry, self)
    self.DebugEntryXButton = cloneXButton
end

---每次刷新后复查：Entry5 被布局变化或旧入口重排压掉时补亮
function XUiMainRightMidDebugEntry:RefreshShow()
    if XTool.UObjIsNil(self.DebugEntryGo) then
        return
    end
    if self.DebugEntryGo.activeSelf then
        return
    end
    self.DebugEntryGo:SetActiveEx(true)
end

---Entry5 点击：跳聚合章节页 MainAggregateChapter/BtnActivity 改版前的旧目标 UiActivityChapter，
---改版后（6d22733a88）该入口已改跳活动中心，旧界面无其他打开方，调试入口用来回看旧版。
---index 不传时 UiActivityChapter:RefreshActivityList 默认落到第 1 项。
---AddLuaEventListener 以 (self, groupIndex) 调用，这里不需要 groupIndex
---@param groupIndex number C# 传入的按钮分组下标
function XUiMainRightMidDebugEntry:OnClickEntry(groupIndex)
    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    XLuaUiManager.Open("UiActivityChapter")
end

--endregion

---调试节点唯一入口：仅 Editor/调试包且创建成功才返回实例，其余情况返回 nil 由面板静默跳过
---@param rightMid XUiMainRightMid
---@param rootUi XLuaUi
---@return XUiMainRightMidDebugEntry|nil
function XUiMainRightMidDebugEntry.Create(rightMid, rootUi)
    if not XMain.IsEditorDebug then
        return nil
    end
    local ok, node = xpcall(XUiMainRightMidDebugEntry.New, debug.traceback, rightMid.Transform, rootUi, rightMid)
    if not ok then
        XLog.Error("[XUiMainRightMidDebugEntry] 创建调试活动入口失败: " .. tostring(node))
        return nil
    end
    node.ActivityEntryEndTimeStamp = XDataCenter.ActivityBriefManager.GetSpecialActivityMaxEndTime()
    return node
end

return XUiMainRightMidDebugEntry
