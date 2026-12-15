local XUiGridLuaDramaReview = require("XUi/XUiLuaDramaReview/XUiGridLuaDramaReview")
local LayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder
local Object = CS.UnityEngine.Object
local XUiLuaDramaReview = XLuaUiManager.Register(XLuaUi, "UiLuaDramaReview")

function XUiLuaDramaReview:OnAwake()
    self._PlayingIndex = -1
    self._VoiceChanged = function(index, playing) self:OnVoiceChanged(index, playing) end
    self._SessionClosed = function() self:OnSessionClosed() end
    self._CloseCallback = function() self:OnDeferredClose() end
    self._SizeCallback = function() self:OnViewSizeCheck() end
    self:InitList()
    self:RegisterClickEvent(self.BtnClose, self.OnCloseClick)
    self:RegisterClickEvent(self.BtnTanchuangClose, self.OnCloseClick)
    self.BtnGroup.enabled = false
end

function XUiLuaDramaReview:InitList()
    self._Scroll = self.PanelDialogue:GetComponent(typeof(CS.UnityEngine.UI.ScrollRect))
    self._ContentLayout = self.Content:GetComponent("XAutoLayoutGroup")
    if not self._Scroll or self._Scroll.content ~= self.Content or not self._Scroll.viewport
        or not self._Scroll.enabled or not self._ContentLayout or not self._ContentLayout.enabled then
        error("剧情回顾预制体的滚动区或Content布局绑定无效")
    end
    self._Viewport = self._Scroll.viewport
    self._GridList = {}
    self.PanelGroupDialogue.gameObject:SetActiveEx(false)
end

function XUiLuaDramaReview:GetViewWidth()
    return self._Viewport.rect.width
end

function XUiLuaDramaReview:GetHighlightColor()
    return self._Session.HighlightColor
end

function XUiLuaDramaReview:IsVoicePlaying(index)
    return self._PlayingIndex == index - 1
end

function XUiLuaDramaReview:OnStart(session, callbacks)
    self:TryBind(session, callbacks and callbacks[0], callbacks and callbacks[1])
end

function XUiLuaDramaReview:OnEnable(session, callbacks)
    if not self:TryBind(session, callbacks and callbacks[0], callbacks and callbacks[1]) then return end
    local ok, err = xpcall(function() self:RefreshList() end, debug.traceback)
    if not ok then
        XLog.Error(err)
        self:FinishSession()
        self:ScheduleClose()
    end
end

function XUiLuaDramaReview:TryBind(session, showKeyword, onClosed)
    local ok, err = xpcall(function() self:BindSession(session, showKeyword, onClosed) end, debug.traceback)
    if ok then return true end
    XLog.Error(err)
    self:FinishSession()
    self:ScheduleClose()
    return false
end

function XUiLuaDramaReview:BindSession(session, showKeyword, onClosed)
    if not session or session.IsDisposed or not onClosed then error("剧情回顾Lua界面的会话参数无效") end
    if self._Session == session then return end
    self:FinishSession()
    self._Session = session
    self._ShowKeyword = showKeyword
    self._OnClosed = onClosed
    self._PlayingIndex = -1
    session:VoiceStateChanged("+", self._VoiceChanged)
    session:Closed("+", self._SessionClosed)
end

function XUiLuaDramaReview:CreateGrid(index)
    local root = Object.Instantiate(self.PanelGroupDialogue)
    local ok, grid = xpcall(function()
        root:SetParent(self.Content, false)
        return XUiGridLuaDramaReview.New(root, self)
    end, debug.traceback)
    if not ok then
        Object.Destroy(root.gameObject)
        error(grid)
    end
    self._GridList[index] = grid
    return grid
end

function XUiLuaDramaReview:RefreshList()
    local items = self._Session.Items
    for index = 1, items.Count do
        local grid = self._GridList[index] or self:CreateGrid(index)
        grid.GameObject:SetActiveEx(true)
        grid.Transform:SetSiblingIndex(index)
        grid:Refresh(items[index - 1], index, index == items.Count)
    end
    for index = items.Count + 1, #self._GridList do self:HideGrid(self._GridList[index]) end
    self:RefreshContentLayout(true)
    self:StartSizeWatch()
end

function XUiLuaDramaReview:HideGrid(grid)
    grid:Clear()
    grid.GameObject:SetActiveEx(false)
end

function XUiLuaDramaReview:RefreshContentLayout(scrollToBottom)
    -- 通用布局组先重建子节点缓存，不能只依赖Unity的强制布局重建。
    self._ContentLayout:SetAllDirty()
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)
    self._ViewSize = self._Viewport.rect.size
    if scrollToBottom then
        self._Scroll:StopMovement()
        self._Scroll.verticalNormalizedPosition = 0
    end
end

function XUiLuaDramaReview:OnVoiceChanged(index, playing)
    self._PlayingIndex = playing and index or -1
    local grid = self._GridList and self._GridList[index + 1]
    if grid and grid._Item then grid:SetVoicePlaying(playing) end
end

function XUiLuaDramaReview:PlayVoice(index, source)
    local session = self._Session
    if session and not session.IsDisposed then session:PlayVoice(index - 1, source) end
end

function XUiLuaDramaReview:ShowKeyword(arg)
    local id = tonumber(arg)
    local session = self._Session
    if not id or id <= 0 or id ~= math.floor(id) or not session or session.IsDisposed then return end
    local ok, err = xpcall(function()
        local keyword = session:GetKeyword(id)
        if self._ShowKeyword then self._ShowKeyword(keyword) end
    end, debug.traceback)
    if not ok then XLog.Error(err) end
end

function XUiLuaDramaReview:OnCloseClick()
    self:Close()
end

function XUiLuaDramaReview:OnSessionClosed()
    self:FinishSession()
    self:ScheduleClose()
end

function XUiLuaDramaReview:ScheduleClose()
    if self._CloseTimer then return end
    self._CloseTimer = XScheduleManager.ScheduleOnce(self._CloseCallback, 0)
end

function XUiLuaDramaReview:OnDeferredClose()
    self._CloseTimer = nil
    if not self:IsDestroy() then self:Close() end
end

function XUiLuaDramaReview:StartSizeWatch()
    if self._SizeTimer then return end
    -- 尺寸不变时不刷新条目，避免常态滚动中重复遍历和重建。
    self._SizeTimer = XScheduleManager.ScheduleForever(self._SizeCallback, 200)
end

function XUiLuaDramaReview:OnViewSizeCheck()
    if not self._Session or self._Session.IsDisposed then return end
    local size, oldSize = self._Viewport.rect.size, self._ViewSize
    if oldSize and math.abs(size.x - oldSize.x) < 0.01 and math.abs(size.y - oldSize.y) < 0.01 then return end
    local position = self._Scroll.verticalNormalizedPosition
    for _, grid in ipairs(self._GridList) do
        if grid._Item then
            grid:SetWidth(size.x)
            grid:RefreshLayout()
        end
    end
    self:RefreshContentLayout(false)
    self._Scroll.verticalNormalizedPosition = position
end

function XUiLuaDramaReview:OnContentUp()
    self:ScrollContent(1)
end

function XUiLuaDramaReview:OnContentDown()
    self:ScrollContent(-1)
end

function XUiLuaDramaReview:ScrollContent(direction)
    if not self._Session or self._Session.IsDisposed then return end
    local range = self.Content.rect.height - self._Viewport.rect.height
    if range <= 0 then return end
    self._Scroll:StopMovement()
    self._Scroll.verticalNormalizedPosition = math.max(0, math.min(1,
        self._Scroll.verticalNormalizedPosition + direction * self._Scroll.scrollSensitivity / range))
end

function XUiLuaDramaReview:ClearRows()
    if not self._GridList then return end
    for _, grid in ipairs(self._GridList) do self:HideGrid(grid) end
    if self._Scroll then self._Scroll:StopMovement() end
end

function XUiLuaDramaReview:FinishSession()
    local session, onClosed = self._Session, self._OnClosed
    self._Session, self._OnClosed, self._ShowKeyword = nil, nil, nil
    self._PlayingIndex = -1
    if session then
        session:VoiceStateChanged("-", self._VoiceChanged)
        session:Closed("-", self._SessionClosed)
        local ok, err = xpcall(function() session:StopVoice() end, debug.traceback)
        if not ok then XLog.Error(err) end
    end
    self:ClearRows()
    if session and onClosed then onClosed(session) end
end

function XUiLuaDramaReview:StopTimers()
    XScheduleManager.UnSchedule(self._SizeTimer)
    XScheduleManager.UnSchedule(self._CloseTimer)
    self._SizeTimer, self._CloseTimer = nil, nil
end

function XUiLuaDramaReview:OnDisable()
    self:StopTimers()
    self:FinishSession()
end

function XUiLuaDramaReview:OnDestroy()
    self:StopTimers()
    self:FinishSession()
    if self._GridList then
        for _, grid in ipairs(self._GridList) do grid:Dispose() end
    end
    self._Session, self._GridList, self._ContentLayout = nil, nil, nil
    self._Scroll, self._Viewport, self._ViewSize = nil, nil, nil
    self._VoiceChanged, self._SessionClosed = nil, nil
    self._CloseCallback, self._SizeCallback = nil, nil
end

return XUiLuaDramaReview
