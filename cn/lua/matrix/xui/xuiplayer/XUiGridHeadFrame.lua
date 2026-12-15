local XUiGridHeadFrame = XClass(XUiNode, "XUiGridHeadFrame")

function XUiGridHeadFrame:OnStart(rootUi)
    self._RootUi = rootUi
    self:AutoAddListener()
end

function XUiGridHeadFrame:AutoAddListener()
    self.BtnRole.CallBack = function()
        self:OnBtnRoleClick()
    end
end

function XUiGridHeadFrame:OnBtnRoleClick()
    local accessor = self._RootUi or self.Base
    local frameId = self.HeadFrameId
    local isValid = XDataCenter.HeadPortraitManager.IsHeadPortraitValid(frameId)
    local isSameSelected = accessor.TempHeadFrameId == frameId
    -- 锁定/限时态自上次显示后是否变化(如限时头像框过期、重新解锁): 变了才需要刷预览与详情按钮态
    local isLockStateChanged = self._ShownUnlock ~= nil and self._ShownUnlock ~= isValid

    -- 同头像框且锁定/限时态未变: 预览/详情均无变化, 不重刷头像资源; 换选中或状态变化时只刷一次
    if not isSameSelected or isLockStateChanged then
        self.Base:ShowHeadFramePanel(frameId)
    end

    -- 仅当本格仍挂着新获得标记时才清标记并刷新页签红点, 避免每次点击都全量重算
    if XDataCenter.HeadPortraitManager.CheckIsNewHeadPortraitById(frameId) then
        self:ShowRedPoint(false, true)
    end

    -- 点击只重算锁定/限时、选中、红点等轻量状态, 不整表 ReloadDataSync(不重刷 CommonPlayerHead 头像资源)
    self.Base:RefreshHeadFrameSelectState()
end

function XUiGridHeadFrame:UpdateGrid(chapter, parent)
    self.Base = parent
    self.HeadFrameId = chapter.Id

    if self.HeadV2P0 then
        self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.HeadV2P0, self, self.CommonPlayerHead, nil, self.HeadFrameId)
    end

    local isTimeLimit = chapter.LimitType ~= XHeadPortraitConfigs.HeadTimeLimitType.Forever
    self.LockIconTime.gameObject:SetActiveEx(isTimeLimit)
    self.SelIconTime.gameObject:SetActiveEx(isTimeLimit)

    self:SetSelectShow(parent)
    self:ShowLock(XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self.HeadFrameId))
end

function XUiGridHeadFrame:SetSelectShow(parent)
    local accessor = self._RootUi or parent
    
    if accessor.TempHeadFrameId == self.HeadFrameId then
        self:ShowSelect(true)
    else
        self:ShowSelect(false)
    end
    if accessor.CurrHeadFrameId == self.HeadFrameId then
        self:ShowTxt(true)
        if not self.Base.OldFrameSelectGrig then
            self.Base.OldFrameSelectGrig = self
            self:ShowRedPoint(false,true)
        end
    else
        self:ShowTxt(false)
    end
end

function XUiGridHeadFrame:ShowSelect(bShow)
    self.ImgRoleSelect.gameObject:SetActive(bShow)
end

function XUiGridHeadFrame:ShowTxt(bShow)
    self.TxtDangqian.gameObject:SetActive(bShow)
end

function XUiGridHeadFrame:ShowLock(unLock)
    -- 记录当前 UI 反映的锁定/限时态, 供点击时判断是否需要重刷预览与详情
    self._ShownUnlock = unLock
    self.Base:SetFrameUnLockMark(self.HeadFrameId, unLock)
    self.SelRoleHead.gameObject:SetActive(unLock)
    self.LockRoleHead.gameObject:SetActive(not unLock)
end

function XUiGridHeadFrame:ShowRedPoint(bShow,IsClick)
    if not XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self.HeadFrameId) then
        self.Red.gameObject:SetActive(false)
    else
        self.Red.gameObject:SetActive(bShow)
    end

    if not bShow and IsClick then
        local accessor = self._RootUi or self.Base

        XDataCenter.HeadPortraitManager.SetHeadPortraitForOld(self.HeadFrameId)
        accessor:ShowHeadFrameRedPoint()
    end
end

return XUiGridHeadFrame