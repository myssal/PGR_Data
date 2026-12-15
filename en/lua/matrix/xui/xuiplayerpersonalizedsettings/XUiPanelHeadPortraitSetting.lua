local XUiPanelHeadPortrait = require("XUi/XUiPlayer/XUiPanelHeadPortrait")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
--==========================================XUiPanelHeadPortraitInfo==================================
local XUiPanelHeadPortraitInfo = XClass(XUiNode, 'XUiPanelHeadPortraitInfo')

function XUiPanelHeadPortraitInfo:OnStart()
    self.BtnHeadSure.CallBack = handler(self, self.OnBtnHeadPortraitSureClick)
end

-- 用于访问顶层Ui，主要是方便访问公共变量，后续如果该系统进行MVCA改造后，界面公共变量可转移到Control，直接访问Control
function XUiPanelHeadPortraitInfo:SetRootUi(root)
    self._RootUi = root
    self.BtnHeadCancel.CallBack = handler(self._RootUi, self._RootUi.OnBtnCancelClick)
end

function XUiPanelHeadPortraitInfo:OnBtnHeadPortraitSureClick()
    if self.BtnHeadSure.ButtonState == CS.UiButtonState.Disable then
        return
    end
    if self._RootUi.TempHeadPortraitId ~= nil then
        if self._RootUi.TempHeadPortraitId == XPlayer.CurrHeadPortraitId then
            return
        end

        XDataCenter.HeadPortraitManager.ChangeHeadPortrait(self._RootUi.TempHeadPortraitId, function()
            self.Parent:RefreshHeadPortraitDynamicTable()
            self.Parent:SetHeadPortraitImgRole(self._RootUi.TempHeadPortraitId)
            XUiManager.TipText("HeadPortraitUsecomplete")
        end)
    end
    XEventManager.DispatchEvent(XEventId.EVENT_HEAD_PORTRAIT_RESETINFO)
end

function XUiPanelHeadPortraitInfo:SetHeadPortraitDesc(info, Id ,curId)
    local isValid = XDataCenter.HeadPortraitManager.IsHeadPortraitValid(Id)

    self.TxtHeadName.text = info.Name
    self.TxtDecs.text = info.WorldDesc
    self.TxtDecs.transform.anchoredPosition = Vector2.zero
    self.TxtCondition.text = info.LockDesc

    if Id == curId then
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Disable)
        self.BtnIsUsing.gameObject:SetActiveEx(true)
        self.BtnIsNotHave.gameObject:SetActiveEx(false)
    elseif not isValid then
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Disable)
        self.BtnIsUsing.gameObject:SetActiveEx(false)
        self.BtnIsNotHave.gameObject:SetActiveEx(true)
    else
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Normal)
    end
end


--===========================================XUiPanelHeadPortraitSetting===============================
local XUiPanelHeadPortraitSetting = XClass(XUiNode, 'XUiPanelHeadPortraitSetting')
local XUiGridHeadPortrait = require("XUi/XUiPlayer/XUiGridHeadPortrait")

function XUiPanelHeadPortraitSetting:OnStart(headProtraitInfo)
    self._PanelHeadProtraitInfo = XUiPanelHeadPortraitInfo.New(headProtraitInfo, self)
    self._PanelHeadProtraitInfo:SetRootUi(self.Parent)
    self:InitHeadPortraitDynamicTable()
    -- 当前二级页签取向(SetupHeadPortraitDynamicTable 时更新), 默认静态
    self._WantDynamic = false
end

function XUiPanelHeadPortraitSetting:OnDisable()
    self._PanelHeadProtraitInfo:Close()
    self:ShowPreviewHeadPortraitInPreviewPanelOnly()
    self.Parent.TempHeadPortraitId = 0
end

function XUiPanelHeadPortraitSetting:InitHeadPortraitDynamicTable()
    self._HeadPortraitDynamicTable = XDynamicTableNormal.New(self.GameObject)
    self._HeadPortraitDynamicTable:SetProxy(XUiGridHeadPortrait, self, self.Parent)
    self._HeadPortraitDynamicTable:SetDelegate(self)
    self.Parent.GridHeadPortrait.gameObject:SetActiveEx(false)
end

---@param headId number|nil 指定预览头像, 缺省沿用临时选中/当前穿戴
function XUiPanelHeadPortraitSetting:ShowPreviewHeadPortrait(headId)
    self.Parent.CurrHeadPortraitId = XPlayer.CurrHeadPortraitId or 0
    self.Parent.OldPortraitSelectGrig = nil
    local previewHeadId = headId
            or (self.Parent.TempHeadPortraitId ~= 0 and self.Parent.TempHeadPortraitId or self.Parent.CurrHeadPortraitId)
    local IsTrueHeadPortrait = self:SetHeadPortraitImgRole(previewHeadId)
    return IsTrueHeadPortrait
end

--只是设置个预览图片，不做其他逻辑
function XUiPanelHeadPortraitSetting:ShowPreviewHeadPortraitInPreviewPanelOnly()
    self.Parent.CurrHeadPortraitId = XPlayer.CurrHeadPortraitId or 0
    self.Parent.OldPortraitSelectGrig = nil
    local info = XPlayerManager.GetHeadPortraitInfoById(self.Parent.CurrHeadPortraitId)

    if self.Parent.HeadV2P0 then
        self.Parent.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Parent.HeadV2P0, self, self.Parent.CommonPlayerHead, self.Parent.CurrHeadPortraitId, self.Parent.CurrHeadFrameId)
    else
        XUiPlayerHead.InitPortrait(self.Parent.CurrHeadPortraitId, nil, self.Parent.Head)
    end
    
    if (info ~= nil) then
        self.Parent.TempHeadPortraitId = self.Parent.CurrHeadPortraitId
    end
end

---@param headId number|nil 点击指定头像时直传, 避免先 SetHeadPortraitImgRole 再 Show 造成预览二次刷新
function XUiPanelHeadPortraitSetting:ShowHeadPortraitPanel(headId)
    local isTrueHeadPortrait = self:ShowPreviewHeadPortrait(headId)
    

    if not isTrueHeadPortrait then
        self.Parent._PanelNoSelectInfo:Open()
        -- Info 可能残留打开(如子页签切换后临时选中已不在本页签), 对齐头像框面板未选择分支的显隐闭环
        self._PanelHeadProtraitInfo:Close()
        self.Parent._PanelNoSelectInfo:RefreshData(CS.XTextManager.GetText("HeadFrameNoSelectTitle"), CS.XTextManager.GetText("HeadPortraitNoSelectHint"))
    else
        self.Parent._PanelNoSelectInfo:Close()
        self._PanelHeadProtraitInfo:Open()
    end
end

--- 构建头像列表(按二级页签取向取缓存源)并定位当前选中
--- 数据源在 _BuildSubTabDataSources 分类缓存中, 子页签切换/页签重入只换源不重算
---@param wantDynamic boolean|nil true=仅动态头像, false/nil=仅静态头像(默认)
function XUiPanelHeadPortraitSetting:SetupHeadPortraitDynamicTable(wantDynamic)
    self._WantDynamic = wantDynamic == true
    if self._StaticPageDatas == nil then
        self:_BuildSubTabDataSources()
    end
    self.PageDatas = self._WantDynamic and self._DynamicPageDatas or self._StaticPageDatas
    self:_ResolveTempSelect()
    self._HeadPortraitDynamicTable:SetDataSource(self.PageDatas)
    self._HeadPortraitDynamicTable:ReloadDataSync(self:_GetCurHeadPortraitIndex())
end

--- 二级页签(静态/动态)切换: 面板内换数据源刷新, 禁走 Close/Open
--- (面板 OnDisable 会重置临时选中并回写预览, 二级切换须规避该副作用链)
--- Setup 先行确立页签取向, Show 再按取向判定详情展示
function XUiPanelHeadPortraitSetting:SwitchSubTab(wantDynamic)
    self:SetupHeadPortraitDynamicTable(wantDynamic)
    self:ShowHeadPortraitPanel()
end

--- 分类缓存: 头像动态性由配置决定(界面会话内不变), 首次 Setup 一趟遍历分类出静态/动态两份数据源,
--- 之后子页签切换/页签重入只取缓存, 不再遍历(界面销毁重建即随面板重置)
--- 动态判定收口 Config 接口(CheckHeadPortraitIsDynamic), 外部不感知内部实现
function XUiPanelHeadPortraitSetting:_BuildSubTabDataSources()
    local staticPageDatas = {}
    local dynamicPageDatas = {}
    local unlockedList = XDataCenter.HeadPortraitManager.GetUnlockedHeadPortraitIds(XHeadPortraitConfigs.HeadType.HeadPortrait)
    for _, headPortraitCfg in ipairs(unlockedList) do
        if XMVCA.XHeadPortrait:CheckHeadPortraitIsDynamic(headPortraitCfg.Id) then
            table.insert(dynamicPageDatas, headPortraitCfg)
        else
            table.insert(staticPageDatas, headPortraitCfg)
        end
    end
    self._StaticPageDatas = staticPageDatas
    self._DynamicPageDatas = dynamicPageDatas
end

--- 指定头像是否在当前页签数据源内
---@param headId number
---@return boolean
function XUiPanelHeadPortraitSetting:_IsInPageDatas(headId)
    for _, headPortraitCfg in ipairs(self.PageDatas) do
        if headPortraitCfg.Id == headId then
            return true
        end
    end
    return false
end

--- 进入页签时解析默认选中: 临时选中属于本页签则保留, 否则回落当前穿戴(仍不属于则清空)
--- 须在 ReloadDataSync 前完成: Setup→Show 顺序下, Show 回写 Temp 晚于格子刷新, 否则列表拿不到选中态
function XUiPanelHeadPortraitSetting:_ResolveTempSelect()
    if self:_IsInPageDatas(self.Parent.TempHeadPortraitId) then
        return
    end

    local currHeadId = XPlayer.CurrHeadPortraitId or 0
    self.Parent.TempHeadPortraitId = self:_IsInPageDatas(currHeadId) and currHeadId or 0
end

--- 定位当前选中(临时选中优先)在列表中的位置, 未命中回退第一项
function XUiPanelHeadPortraitSetting:_GetCurHeadPortraitIndex()
    local headId = self.Parent.TempHeadPortraitId ~= 0 and self.Parent.TempHeadPortraitId or self.Parent.CurrHeadPortraitId
    for index, headPortraitCfg in ipairs(self.PageDatas) do
        if headPortraitCfg.Id == headId then
            return index
        end
    end
    return 1
end

--- 头像是否属于当前二级页签(动态/静态取向), 详情展示判定与列表过滤同口径
function XUiPanelHeadPortraitSetting:_IsMatchCurSubTab(headId)
    return XMVCA.XHeadPortrait:CheckHeadPortraitIsDynamic(headId) == self._WantDynamic
end

--- 查询指定头像在二级页签分类中的归属, 供外部按 Id 预选选项
---@param headId number 头像 Id
---@return boolean isExist 是否在可用列表内(不存在/不可见均为 false)
---@return boolean wantDynamic 所属二级页签是否为动态
function XUiPanelHeadPortraitSetting:GetOptionSubTabInfo(headId)
    if self._StaticPageDatas == nil then
        self:_BuildSubTabDataSources()
    end

    for _, headPortraitCfg in ipairs(self._StaticPageDatas) do
        if headPortraitCfg.Id == headId then
            return true, false
        end
    end

    for _, headPortraitCfg in ipairs(self._DynamicPageDatas) do
        if headPortraitCfg.Id == headId then
            return true, true
        end
    end

    return false, false
end

function XUiPanelHeadPortraitSetting:RefreshHeadPortraitDynamicTable()
    self.Parent.CurrHeadPortraitId = XPlayer.CurrHeadPortraitId or 0
    self._HeadPortraitDynamicTable:ReloadDataSync()
end

--- 点击后只重算锁定/限时、选中、红点等轻量状态
--- 不重刷 CommonPlayerHead 头像资源(UpdateGrid 中最重的一步), 也不整表 ReloadDataSync;
--- 数据源/穿戴态变更仍走 RefreshHeadPortraitDynamicTable
function XUiPanelHeadPortraitSetting:RefreshHeadPortraitSelectState()
    local grids = self._HeadPortraitDynamicTable:GetGrids()
    for _, grid in pairs(grids) do
        if grid.Base then
            -- 限时过期会改变锁定态, 每次点击按当前时间重算
            grid:ShowLock(XDataCenter.HeadPortraitManager.IsHeadPortraitValid(grid.HeadPortraitId))
            grid:SetSelectShow(self)
            self:SetHeadPortraitRedPoint(grid)
        end
    end
end

function XUiPanelHeadPortraitSetting:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:SetHeadFrontSpineRootEnable(false)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:UpdateGrid(self.PageDatas[index], self)
        self:SetHeadPortraitRedPoint(grid)
    end
end

function XUiPanelHeadPortraitSetting:SetHeadPortraitRedPoint(grid)
    grid:ShowRedPoint(XDataCenter.HeadPortraitManager.CheckIsNewHeadPortraitById(grid.HeadPortraitId), false)
end

function XUiPanelHeadPortraitSetting:SetHeadPortraitImgRole(headId)
    local info = XPlayerManager.GetHeadPortraitInfoById(headId)

    if self.Parent.HeadV2P0 then
        self.Parent.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Parent.HeadV2P0, self, self.Parent.CommonPlayerHead, headId, self.Parent.CurrHeadFrameId)
    else
        XUiPlayerHead.InitPortrait(headId, nil, self.Parent.Head)
    end
    
    if (info ~= nil) then
        self.Parent.TempHeadPortraitId = headId
        -- 详情仅展示属于当前二级页签的头像: 当前穿戴/临时选中不在本页签列表(如静态页签穿戴动态头像)时,
        -- 不刷 Info, 返回 false 由调用方走未选择提示(_PanelNoSelectInfo)
        local isMatchSubTab = self:_IsMatchCurSubTab(headId)
        if isMatchSubTab and self.Parent.CurType == XHeadPortraitConfigs.HeadType.HeadPortrait then
            self.Parent:SetHeadTime(info, self._PanelHeadProtraitInfo, headId)
            self._PanelHeadProtraitInfo:SetHeadPortraitDesc(info, headId, self.Parent.CurrHeadPortraitId)
        end
        return isMatchSubTab
    else
        return false
    end
end

return XUiPanelHeadPortraitSetting