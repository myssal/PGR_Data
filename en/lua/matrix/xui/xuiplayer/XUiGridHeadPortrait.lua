local XUiGridHeadPortrait = XClass(XUiNode, "XUiGridHeadPortrait")

function XUiGridHeadPortrait:OnStart(rootUi)
    self._RootUi = rootUi
    self:AutoAddListener()
end

function XUiGridHeadPortrait:AutoAddListener()
    self.BtnRole.CallBack = function()
        self:OnBtnRoleClick()
    end
end

function XUiGridHeadPortrait:OnBtnRoleClick()
    local accessor = self._RootUi or self.Base
    local headId = self.HeadPortraitId
    local isValid = XDataCenter.HeadPortraitManager.IsHeadPortraitValid(headId)
    local isSameSelected = accessor.TempHeadPortraitId == headId
    -- 锁定/限时态自上次显示后是否变化(如限时头像过期、重新解锁): 变了才需要刷预览与详情按钮态
    local isLockStateChanged = self._ShownUnlock ~= nil and self._ShownUnlock ~= isValid

    -- 同头像且锁定/限时态未变: 预览/详情均无变化, 不重刷头像资源; 换选中或状态变化时只刷一次
    if not isSameSelected or isLockStateChanged then
        self.Base:ShowHeadPortraitPanel(headId)
    end

    -- 仅当本格仍挂着新获得标记时才清标记并刷新页签红点, 避免每次点击都全量重算
    if XDataCenter.HeadPortraitManager.CheckIsNewHeadPortraitById(headId) then
        self:ShowRedPoint(false, true)
    end

    -- 点击只重算锁定/限时、选中、红点等轻量状态, 不整表 ReloadDataSync(不重刷 CommonPlayerHead 头像资源)
    self.Base:RefreshHeadPortraitSelectState()
end

function XUiGridHeadPortrait:UpdateGrid(chapter, parent)
    self.Base = parent
    self.HeadPortraitId = chapter.Id

    if self.HeadV2P0 then
        self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.HeadV2P0, self, self.CommonPlayerHead, self.HeadPortraitId, nil, nil, nil, self:GetHeadFrontSpineRootEnable())
    end

    local isTimeLimit = chapter.LimitType ~= XHeadPortraitConfigs.HeadTimeLimitType.Forever
    self.LockIconTime.gameObject:SetActiveEx(isTimeLimit)
    self.SelIconTime.gameObject:SetActiveEx(isTimeLimit)

    self:SetSelectShow(parent)
    self:ShowLock(XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self.HeadPortraitId))
end

function XUiGridHeadPortrait:SetSelectShow(parent)
    --这个头像类貌似不仅仅在个性设置里会用到，因此需要支持原逻辑处理
    local accessor = self._RootUi or parent
    
    if accessor.TempHeadPortraitId == self.HeadPortraitId then
        self:ShowSelect(true)
    else
        self:ShowSelect(false)
    end
    if accessor.CurrHeadPortraitId == self.HeadPortraitId then
        self:ShowTxt(true)
        if not self.Base.OldPortraitSelectGrig then
            self.Base.OldPortraitSelectGrig = self
            self:ShowRedPoint(false,true)
        end
    else
        self:ShowTxt(false)
    end
end

function XUiGridHeadPortrait:ShowSelect(bShow)
    self.ImgRoleSelect.gameObject:SetActive(bShow)
end

function XUiGridHeadPortrait:ShowTxt(bShow)
    self.TxtDangqian.gameObject:SetActive(bShow)
end

function XUiGridHeadPortrait:ShowLock(unLock)
    -- 记录当前 UI 反映的锁定/限时态, 供点击时判断是否需要重刷预览与详情
    self._ShownUnlock = unLock
    self.SelRoleHead.gameObject:SetActive(unLock)
    self.LockRoleHead.gameObject:SetActive(not unLock)
end

function XUiGridHeadPortrait:ShowRedPoint(bShow,IsClick)
    if not XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self.HeadPortraitId) then
        self.Red.gameObject:SetActive(false)
    else
        self.Red.gameObject:SetActive(bShow)
    end

    if not bShow and IsClick then
        local accessor = self._RootUi or self.Base
        
        XDataCenter.HeadPortraitManager.SetHeadPortraitForOld(self.HeadPortraitId)
        accessor:ShowHeadPortraitRedPoint()
    end
end

function XUiGridHeadPortrait:SetHeadFrontSpineRootEnable(enable)
    self._HeadFrontSpineRootEnable = enable
end

function XUiGridHeadPortrait:GetHeadFrontSpineRootEnable()
    if not self._HeadFrontSpineRootEnable then
        -- 没设置则默认开启
        return true
    end
    
    return self._HeadFrontSpineRootEnable
end

return XUiGridHeadPortrait