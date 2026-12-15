local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
--==========================================XUiPanelHeadFrameInfo==================================
local XUiPanelHeadFrameInfo = XClass(XUiNode, 'XUiPanelHeadFrameInfo')

function XUiPanelHeadFrameInfo:OnStart()
    self.BtnHeadSure.CallBack = handler(self, self.OnBtnHeadFrameSureClick)
end

-- 用于访问顶层Ui，主要是方便访问公共变量，后续如果该系统进行MVCA改造后，界面公共变量可转移到Control，直接访问Control
function XUiPanelHeadFrameInfo:SetRootUi(root)
    self._RootUi = root
    self.BtnHeadCancel.CallBack = handler(self._RootUi, self._RootUi.OnBtnCancelClick)
end

function XUiPanelHeadFrameInfo:OnBtnHeadFrameSureClick()
    if self.BtnHeadSure.ButtonState == CS.UiButtonState.Disable then
        return
    end
    if self._RootUi.TempHeadFrameId ~= nil then
        local id = 0
        if self.BtnType == XHeadPortraitConfigs.BtnState.Use then
            id = self._RootUi.TempHeadFrameId
            -- 判断有没过期
            if XTool.IsNumberValid(self.Parent._UnLockMarkMap[id]) and not XDataCenter.HeadPortraitManager.IsHeadPortraitValid(id) then
                -- 提示已过期
                XUiManager.TipText('HeadFrameOutTime')
                return
            end
        end
        XDataCenter.HeadPortraitManager.ChangeHeadFrame(id, function()
            if id == 0 then
                self._RootUi.TempHeadFrameId = 0
                XUiManager.TipText("HeadFrameNonUsecomplete")
            else
                XUiManager.TipText("HeadFrameUsecomplete")
            end
            self.Parent:RefreshHeadFrameDynamicTable()
            self.Parent:SetHeadFrameImgRole(self._RootUi.TempHeadFrameId)
            self.Parent:ShowHeadFramePanel()
        end)
    end
    XEventManager.DispatchEvent(XEventId.EVENT_HEAD_PORTRAIT_RESETINFO)
end

function XUiPanelHeadFrameInfo:SetHeadFrameDesc(info, Id ,curId)
    local isValid = XDataCenter.HeadPortraitManager.IsHeadPortraitValid(Id)

    self.TxtHeadName.text = info.Name
    self.TxtDecs.text = info.WorldDesc
    self.TxtDecs.transform.anchoredPosition = Vector2.zero
    self.TxtCondition.text = info.LockDesc

    if Id == curId then
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Normal)
        self.BtnHeadSure:SetName(CS.XTextManager.GetText("HeadFrameNonUse"))
        self.BtnType = XHeadPortraitConfigs.BtnState.NonUse
    elseif not isValid then
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Disable)
        self.BtnIsUsing.gameObject:SetActiveEx(false)
        self.BtnIsNotHave.gameObject:SetActiveEx(true)
    else
        self.BtnHeadSure:SetButtonState(CS.UiButtonState.Normal)
        self.BtnHeadSure:SetName(CS.XTextManager.GetText("HeadFrameUse"))
        self.BtnType = XHeadPortraitConfigs.BtnState.Use
    end
end

--===========================================XUiPanelHeadFrameSetting===============================
local XUiPanelHeadFrameSetting = XClass(XUiNode, 'XUiPanelHeadFrameSetting')
local XUiGridHeadFrame = require("XUi/XUiPlayer/XUiGridHeadFrame")

function XUiPanelHeadFrameSetting:OnStart(headFrameInfo)
    self._PanelHeadFrameInfo = XUiPanelHeadFrameInfo.New(headFrameInfo, self)
    self._PanelHeadFrameInfo:SetRootUi(self.Parent)
    self._UnLockMarkMap = {} -- 用于记录当前打开时各个头像框的解锁状态
    self:InitHeadFrameDynamicTable()
    -- 当前二级页签取向(SetupHeadFrameDynamicTable 时更新), 默认静态
    self._WantDynamic = false
end

function XUiPanelHeadFrameSetting:OnDisable()
    self._PanelHeadFrameInfo:Close()
    self:ShowPreviewHeadFrameInPreviewPanelOnly()
    self.Parent.TempHeadFrameId = 0
end

function XUiPanelHeadFrameSetting:InitHeadFrameDynamicTable()
    self._HeadFrameDynamicTable = XDynamicTableNormal.New(self.GameObject)
    self._HeadFrameDynamicTable:SetProxy(XUiGridHeadFrame, self, self.Parent)
    self._HeadFrameDynamicTable:SetDelegate(self)
    self.Parent.GridHeadFrame.gameObject:SetActiveEx(false)
end

--- 构建头像框列表(按二级页签取向取缓存源)并定位当前选中
--- 数据源在 _BuildSubTabDataSources 分类缓存中, 子页签切换/页签重入只换源不重算
---@param wantDynamic boolean|nil true=仅动态头像框, false/nil=仅静态头像框(默认)
function XUiPanelHeadFrameSetting:SetupHeadFrameDynamicTable(wantDynamic)
    self._WantDynamic = wantDynamic == true
    if self._StaticPageDatas == nil then
        self:_BuildSubTabDataSources()
    end
    self.PageDatas = self._WantDynamic and self._DynamicPageDatas or self._StaticPageDatas
    self:_ResolveTempSelect()
    self._HeadFrameDynamicTable:SetDataSource(self.PageDatas)
    self._HeadFrameDynamicTable:ReloadDataSync(self:_GetCurHeadFrameIndex())
end

--- 二级页签(静态/动态)切换: 面板内换数据源刷新, 禁走 Close/Open
--- (面板 OnDisable 会重置临时选中并回写预览, 二级切换须规避该副作用链)
--- Setup 先行确立页签取向, Show 再按取向判定详情展示
function XUiPanelHeadFrameSetting:SwitchSubTab(wantDynamic)
    self:SetupHeadFrameDynamicTable(wantDynamic)
    self:ShowHeadFramePanel()
end

--- 分类缓存: 头像框动态性由配置决定(界面会话内不变), 首次 Setup 一趟遍历分类出静态/动态两份数据源,
--- 之后子页签切换/页签重入只取缓存, 不再遍历(界面销毁重建即随面板重置)
--- 动态判定收口 Config 接口(CheckHeadPortraitIsDynamic), 外部不感知内部实现
function XUiPanelHeadFrameSetting:_BuildSubTabDataSources()
    local staticPageDatas = {}
    local dynamicPageDatas = {}
    local unlockedList = XDataCenter.HeadPortraitManager.GetUnlockedHeadPortraitIds(XHeadPortraitConfigs.HeadType.HeadFrame)
    for _, headFrameCfg in ipairs(unlockedList) do
        if XMVCA.XHeadPortrait:CheckHeadPortraitIsDynamic(headFrameCfg.Id) then
            table.insert(dynamicPageDatas, headFrameCfg)
        else
            table.insert(staticPageDatas, headFrameCfg)
        end
    end
    self._StaticPageDatas = staticPageDatas
    self._DynamicPageDatas = dynamicPageDatas
end

--- 指定头像框是否在当前页签数据源内
---@param headId number
---@return boolean
function XUiPanelHeadFrameSetting:_IsInPageDatas(headId)
    for _, headFrameCfg in ipairs(self.PageDatas) do
        if headFrameCfg.Id == headId then
            return true
        end
    end
    return false
end

--- 进入页签时解析默认选中: 临时选中属于本页签则保留, 否则回落当前穿戴(仍不属于则清空)
--- 须在 ReloadDataSync 前完成: Setup→Show 顺序下, Show 回写 Temp 晚于格子刷新, 否则列表拿不到选中态
function XUiPanelHeadFrameSetting:_ResolveTempSelect()
    if self:_IsInPageDatas(self.Parent.TempHeadFrameId) then
        return
    end

    local currFrameId = XPlayer.CurrHeadFrameId or 0
    self.Parent.TempHeadFrameId = self:_IsInPageDatas(currFrameId) and currFrameId or 0
end

--- 定位当前选中(临时选中优先)在列表中的位置, 未命中回退第一项
function XUiPanelHeadFrameSetting:_GetCurHeadFrameIndex()
    local headFrameId = self.Parent.TempHeadFrameId ~= 0 and self.Parent.TempHeadFrameId or self.Parent.CurrHeadFrameId
    for index, headFrameCfg in ipairs(self.PageDatas) do
        if headFrameCfg.Id == headFrameId then
            return index
        end
    end
    return 1
end

--- 头像框是否属于当前二级页签(动态/静态取向), 详情展示判定与列表过滤同口径
function XUiPanelHeadFrameSetting:_IsMatchCurSubTab(headId)
    return XMVCA.XHeadPortrait:CheckHeadPortraitIsDynamic(headId) == self._WantDynamic
end

--- 查询指定头像框在二级页签分类中的归属, 供外部按 Id 预选选项
---@param headId number 头像框 Id
---@return boolean isExist 是否在可用列表内(不存在/不可见均为 false)
---@return boolean wantDynamic 所属二级页签是否为动态
function XUiPanelHeadFrameSetting:GetOptionSubTabInfo(headId)
    if self._StaticPageDatas == nil then
        self:_BuildSubTabDataSources()
    end

    for _, headFrameCfg in ipairs(self._StaticPageDatas) do
        if headFrameCfg.Id == headId then
            return true, false
        end
    end

    for _, headFrameCfg in ipairs(self._DynamicPageDatas) do
        if headFrameCfg.Id == headId then
            return true, true
        end
    end

    return false, false
end

function XUiPanelHeadFrameSetting:RefreshHeadFrameDynamicTable()
    self.Parent.CurrHeadFrameId = XPlayer.CurrHeadFrameId or 0
    self._HeadFrameDynamicTable:ReloadDataSync()
end

--- 点击后只重算锁定/限时、选中、红点等轻量状态
--- 不重刷 CommonPlayerHead 头像资源(UpdateGrid 中最重的一步), 也不整表 ReloadDataSync;
--- 数据源/穿戴态变更仍走 RefreshHeadFrameDynamicTable
function XUiPanelHeadFrameSetting:RefreshHeadFrameSelectState()
    local grids = self._HeadFrameDynamicTable:GetGrids()
    for _, grid in pairs(grids) do
        if grid.Base then
            -- 限时过期会改变锁定态, 每次点击按当前时间重算
            grid:ShowLock(XDataCenter.HeadPortraitManager.IsHeadPortraitValid(grid.HeadFrameId))
            grid:SetSelectShow(self)
            self:SetHeadFrameRedPoint(grid)
        end
    end
end

function XUiPanelHeadFrameSetting:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:UpdateGrid(self.PageDatas[index], self)
        self:SetHeadFrameRedPoint(grid)
    end
end

function XUiPanelHeadFrameSetting:SetHeadFrameRedPoint(grid)
    grid:ShowRedPoint(XDataCenter.HeadPortraitManager.CheckIsNewHeadPortraitById(grid.HeadFrameId), false)
end

---@param headId number|nil 指定预览头像框, 缺省沿用临时选中/当前穿戴
function XUiPanelHeadFrameSetting:ShowPreviewHeadFrame(headId)
    self.Parent.CurrHeadFrameId = XPlayer.CurrHeadFrameId or 0
    self.Parent.OldFrameSelectGrig = nil
    local previewFrameId = headId
            or (self.Parent.TempHeadFrameId ~= 0 and self.Parent.TempHeadFrameId or self.Parent.CurrHeadFrameId)
    local IsTrueHeadFrame = self:SetHeadFrameImgRole(previewFrameId)
    return IsTrueHeadFrame
end

function XUiPanelHeadFrameSetting:ShowPreviewHeadFrameInPreviewPanelOnly()
    self.Parent.CurrHeadFrameId = XPlayer.CurrHeadFrameId or 0
    self.Parent.OldFrameSelectGrig = nil

    local info = XPlayerManager.GetHeadPortraitInfoById(self.Parent.CurrHeadFrameId)

    if self.Parent.HeadV2P0 then
        self.Parent.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Parent.HeadV2P0, self, self.Parent.CommonPlayerHead, self.Parent.CurrHeadPortraitId, self.Parent.CurrHeadFrameId)
    else
        XUiPlayerHead.InitPortrait(nil, self.Parent.CurrHeadFrameId, self.Parent.Head)
    end
    
    if (info ~= nil) then
        self.Parent.TempHeadFrameId = self.Parent.CurrHeadFrameId
    end
end

---@param headId number|nil 点击指定头像框时直传, 避免先 SetHeadFrameImgRole 再 Show 造成预览二次刷新
function XUiPanelHeadFrameSetting:ShowHeadFramePanel(headId)
    local isTrueHeadFrame = self:ShowPreviewHeadFrame(headId)
    
    if isTrueHeadFrame then
        self._PanelHeadFrameInfo:Open()
        self.Parent._PanelNoSelectInfo:Close()
    else
        self.Parent._PanelNoSelectInfo:Open()
        self._PanelHeadFrameInfo:Close()
        self.Parent._PanelNoSelectInfo:RefreshData(CS.XTextManager.GetText("HeadFrameNoSelectTitle"), CS.XTextManager.GetText("HeadFrameNoSelectHint"))
    end

end

function XUiPanelHeadFrameSetting:SetHeadFrameImgRole(headId)
    local info = XPlayerManager.GetHeadPortraitInfoById(headId)

    if self.Parent.HeadV2P0 then
        self.Parent.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Parent.HeadV2P0, self, self.Parent.CommonPlayerHead, self.Parent.CurrHeadPortraitId, headId)
    else
        XUiPlayerHead.InitPortrait(nil, headId, self.Parent.Head)
    end
    
    if (info ~= nil) then
        self.Parent.TempHeadFrameId = headId
        -- 详情仅展示属于当前二级页签的头像框: 当前穿戴/临时选中不在本页签列表(如静态页签穿戴动态头像框)时,
        -- 不刷 Info, 返回 false 由调用方走未选择提示(_PanelNoSelectInfo)
        local isMatchSubTab = self:_IsMatchCurSubTab(headId)
        if isMatchSubTab and self.Parent.CurType == XHeadPortraitConfigs.HeadType.HeadFrame then
            self.Parent:SetHeadTime(info,self._PanelHeadFrameInfo, headId)
            self._PanelHeadFrameInfo:SetHeadFrameDesc(info, headId, self.Parent.CurrHeadFrameId)
        end
        return isMatchSubTab
    else
        return false
    end
end

--- 用于记录打开界面那一刻头像框的解锁情况，用于指导头像框未解锁时点击装备是提示“未解锁"还是提示”已过期“
function XUiPanelHeadFrameSetting:SetFrameUnLockMark(frameId, unlock)
    self._UnLockMarkMap[frameId] = unlock
end


return XUiPanelHeadFrameSetting