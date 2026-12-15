--- XUiNode 为框架全局变量（无 return），直接引用，勿 local require
---@class XUiGridActivity : XUiNode
---活动列表 Grid Proxy（DynamicTable 必须有 Proxy 才能创建 Grid 实例）
---宿主在 SetProxy 传入，经 BindParent 挂宿主 _ChildNodes，销毁时级联 OnDestroyUi
local XUiGridActivity = XClass(XUiNode, "XUiGridActivity")

function XUiGridActivity:Ctor(ui)
    -- GridActivity 本身就是 XUiButton，反射不会绑定 Btn 字段
    self.Btn = self.Transform:GetComponent(typeof(CS.XUiComponent.XUiButton))
    -- 限时标签：文本走 XUiButton Text组 group[1]，与活动名 group[0] 同套 SetNameByGroup 机制
    -- TimeLimit 由模板 UiObject 反射
    self._LimitedTimeGo = self.TimeLimit.gameObject
    -- 首次点亮标记（NEW）：独立于限时标签的另一个状态节点，绑定走 XUiObjectUtil 双源
    -- （反射优先，未注册条目时按条目名兜底，宿主布局差异不用改代码）
    -- 不用 Btn:ShowTag()：它写死走 XUiButton.TagObj，而本模板的 TagObj 指向 TimeLimit 节点，
    -- ShowTag(false) 会把刚按数据打开的限时标签关掉——两个状态必须各自控制各自节点
    local newTagTransform = XUiObjectUtil.GetOrFindTransform(self, "New")
    self._NewTagGo = newTagTransform and newTagTransform.gameObject
end

---按钮三态收敛（完成态置灰优先，其次选中态，最后普通态）
---Refresh 与 XUiPanelActivityList:RefreshSelectState 共用同一口径：
---已完成活动被选中时保持置灰，不能被选中态刷新覆盖成 Select/Normal
---@param isCompleted boolean
---@param isSelected boolean
function XUiGridActivity:SetActivityButtonState(isCompleted, isSelected)
    -- 选中框独立于按钮态：已完成活动按钮是 Disable，没有 Select 态，靠按钮态画不出选中框
    self.PanelSelectLine.gameObject:SetActiveEx(isSelected)

    local state = CS.UiButtonState.Normal
    if isCompleted then
        state = CS.UiButtonState.Disable
    elseif isSelected then
        state = CS.UiButtonState.Select
    end
    -- 同态跳过：SetButtonState 要逐个 SetActive 状态节点（实测 0.22ms/行），
    -- 选中切换实际只有"旧选中/新选中"两行真换态，其余行只同步 TempState
    if self.Btn.ButtonState ~= state then
        self.Btn:SetButtonState(state)
    end
    -- C# XUiButton.OnPointerDown 会把当时的按钮态快照进 TempState，OnPointerExit 再用它还原。
    -- 外部写的态不同步进去，格子会在指针移出时被还原成按下瞬间那个态：曾是选中行的格子
    -- 因为按下时是 Select，滑列表/切页签时指针一移出就画回选中框，列表里出现多个选中框
    self.Btn.TempState = state
end

function XUiGridActivity:Refresh(cfg, isSelected, rootUi)
    local control = rootUi:GetControl()
    self.Config = cfg

    -- 名称
    if cfg.Name and cfg.Name ~= "" then
        self.Btn:SetNameByGroup(0, cfg.Name)
    end

    -- 图标
    if cfg.Icon and cfg.Icon ~= "" then
        self.Btn:SetRawImage(cfg.Icon)
    end

    -- 完成态
    local isCompleted = control:IsCompletedActivity(cfg.Id)
    self:SetActivityButtonState(isCompleted, isSelected)

    local provider = rootUi:GetActivityListTimeProvider(cfg)
    local leftTime = provider and provider(cfg)
    -- nil 沿用默认时间，0 表示自定义活动已结束。
    local shouldShow = leftTime ~= nil or control:ShouldShowLimitedTime(cfg.Id)
    self._LimitedTimeGo:SetActiveEx(shouldShow)
    if shouldShow then
        local text = leftTime ~= nil and XTimeUtil.GetEndingSoonText(leftTime)
            or control:GetLimitedTimeLabelStr(cfg.Id)
        self.Btn:SetNameByGroup(1, text)
    end

    -- 红点 GO 注册到 ActivityNode（"tostring(activityId)"），Agency Refresh 自动 SetActiveEx
    -- DynamicTable 复用 Grid 实例显示不同活动，注册关系必须跟随数据换绑：
    -- 不换绑则旧活动的红点持续驱动本 Grid 的红点 GO（红点点在别的活动上）
    -- Register 内部立即应用新节点当前 _LastRed，换绑瞬间显隐即与树推送同源
    -- 注册失败（无节点）不记 id：否则同一活动再次刷新会跳过注册，GO 永远脱离红点树
    if self.Btn.ReddotObj then
        local registeredId = self._RedPointRegisteredId
        if registeredId ~= cfg.Id then
            if registeredId then
                XMVCA.XActivityCenter:UnregisterRedPointGO(tostring(registeredId), self.Btn.ReddotObj)
            end
            local ok = XMVCA.XActivityCenter:RegisterRedPointGO(tostring(cfg.Id), self.Btn.ReddotObj)
            self._RedPointRegisteredId = ok and cfg.Id or nil
        end
    end

    -- Tag(NEW 标签)：Activity 红点亮原因是 First(Once) 首亮时显示，反之隐藏
    self:SetNewTagActive(XMVCA.XActivityCenter:ExIsActivityFirstOnce(cfg.Id))
end

---NEW 标记显隐（首亮未读→显示）：点击活动后由列表统一重算，直接切 New 节点
---不走 Btn:ShowTag：模板 TagObj 错指 TimeLimit 节点，会把限时标签一起关掉（原因见 Ctor 注释）
---@param isShow boolean
function XUiGridActivity:SetNewTagActive(isShow)
    if self._NewTagGo then
        self._NewTagGo:SetActiveEx(isShow)
    end
end

--销毁级联时反注册红点 GO，避免 Agency 持悬挂 Unity 引用
--（DynamicTable 无 OnDispose 钩子：C# 只派 4 事件，回收不等于销毁，唯一可靠时机是面板销毁级联）
function XUiGridActivity:OnDestroyUi()
    XUiNode.OnDestroyUi(self)
    -- 反注册用注册时记录的 id 而非 self.Config.Id：Grid 复用后两者可能不同（Config 是最后显示的活动）
    local registeredId = self._RedPointRegisteredId
    if registeredId and self.Btn.ReddotObj then
        XMVCA.XActivityCenter:UnregisterRedPointGO(tostring(registeredId), self.Btn.ReddotObj)
        self._RedPointRegisteredId = nil
    end
end

return XUiGridActivity
