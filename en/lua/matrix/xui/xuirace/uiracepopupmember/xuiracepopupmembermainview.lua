-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePopupMemberMainView : XLuaUi 队伍成员弹窗（队伍页签+红蓝队伍信息区+全队成员列表，淘汰沉底）
---@field BtnTanchuangCloseBig XUiComponent.XUiButtonExt 关闭按钮（大）
---@field BtnTanchuangClose XUiComponent.XUiButtonExt 关闭按钮
---@field BtnTab1 XUiComponent.XUiButtonExt 页签1（红队）
---@field BtnTab2 XUiComponent.XUiButtonExt 页签2（蓝队）
---@field ScrollViewMemberList UiObject 成员列表滚动容器
---@field GridMember UiObject 成员格模板（XUiRacePopupMemberCellView）
---@field GridTeamInfoRed UiObject 红队信息区（复用 XUiRaceCommonTeamInfoCellView：队徽/队名/出场人数；选中红队时显示）
---@field GridTeamInfoBlue UiObject 蓝队信息区（复用 XUiRaceCommonTeamInfoCellView；选中蓝队时显示）
-- ======== AUTO FIELDS END ========
---@field _Control XRaceControl
---@field private _CurTeamId number|nil 当前选中队伍Id
---@field private _MemberRoleIds number[] 成员Id列表（未淘汰在前、淘汰沉底；格子拿Id自取数刷新）
---@field private _DynamicTable XDynamicTableNormal 成员列表动态表
---@field private _TeamInfoBlue XUiRaceCommonTeamInfoCellView 蓝队信息卡实例
---@field private _TeamInfoRed XUiRaceCommonTeamInfoCellView 红队信息卡实例
local XUiRacePopupMemberMainView = XLuaUiManager.Register(XLuaUi, "UiRacePopupMember")

function XUiRacePopupMemberMainView:OnAwake()
    self:_BuildUIEvent(true)
end

function XUiRacePopupMemberMainView:OnDisable()
    self:_StopMemberEnter()
end

function XUiRacePopupMemberMainView:OnDestroy()
    self:_StopMemberEnter()
    self:_BuildUIEvent(false)
end

---按钮事件绑定收口（生命周期式，OnAwake 建/OnDestroy 收；新增按钮在此登记一对即可）
---@param flag boolean
function XUiRacePopupMemberMainView:_BuildUIEvent(flag)
    if flag then
        self.BtnTanchuangCloseBig:AddLuaEventListener(self._OnBtnCloseClick, self)
        self.BtnTanchuangClose:AddLuaEventListener(self._OnBtnCloseClick, self)
        self.BtnTab1:AddLuaEventListener(self._OnBtnTab1Click, self)
        self.BtnTab2:AddLuaEventListener(self._OnBtnTab2Click, self)
    else
        self.BtnTanchuangCloseBig:RemoveLuaEventListener()
        self.BtnTanchuangClose:RemoveLuaEventListener()
        self.BtnTab1:RemoveLuaEventListener()
        self.BtnTab2:RemoveLuaEventListener()
    end
end

---@param teamId number|nil 进入带入的默认选中队伍Id（预测/主界面点击的队伍）
function XUiRacePopupMemberMainView:OnStart(teamId)
    local XUiRacePopupMemberCellView = require("XUi/XUiRace/UiRacePopupMember/XUiRacePopupMemberCellView")
    self._DynamicTable = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal").New(self.ScrollViewMemberList)
    self._DynamicTable:SetProxy(XUiRacePopupMemberCellView, self)
    self._DynamicTable:SetDelegate(self)
    local XUiStaggerInvoker = require("XUi/XUiCommon/XUiStaggerInvoker")
    local interval = self._Control:GetConfigControl():GetMemberEnterInterval()
    self._MemberEnterInvoker = XUiStaggerInvoker.New(self, interval, nil, nil, nil, "RacePopupMemberEnter")
    self._MemberEnterInvoker:SetOrderLinear()
    self.GridMember.gameObject:SetActiveEx(false)
    --列表复用表（OnStart 定义，_SelectTeam 里 clear 复用，不重复新建）
    self._TeamRoleIds = {}
    self._NormalRoleIds = {}
    self._ObsoleteRoleIds = {}
    self._MemberRoleIds = {}

    --页签文字：toggle 两态各一个 text 组（同名），队伍名经 ConfigControl 查表（Tab1=红队 / Tab2=蓝队）
    local XRaceEnum = XMVCA.XRace.Enum
    local configControl = self._Control:GetConfigControl()
    local redCfg = configControl:GetRaceTeamById(XRaceEnum.TeamColor.Red)
    local blueCfg = configControl:GetRaceTeamById(XRaceEnum.TeamColor.Blue)
    self.BtnTab1:SetNameByGroup(0, redCfg.Name)
    self.BtnTab1:SetNameByGroup(1, redCfg.Name)
    self.BtnTab2:SetNameByGroup(0, blueCfg.Name)
    self.BtnTab2:SetNameByGroup(1, blueCfg.Name)

    --红蓝队伍信息区：复用主界面队伍信息卡（队徽/队名/出场人数，各自填自己队伍；显隐由 _SelectTeam 切换）
    --第三参 false=不绑 BtnSelf（弹窗内嵌无按钮节点；点击也不该递归开弹窗）
    local XUiRaceCommonTeamInfoCellView = require("XUi/XUiRace/common/XUiRaceCommonTeamInfoCellView")
    self._TeamInfoBlue = XUiRaceCommonTeamInfoCellView.New(self.GridTeamInfoBlue, self, false)
    self._TeamInfoBlue:SetTeamId(XRaceEnum.TeamColor.Blue)
    self._TeamInfoRed = XUiRaceCommonTeamInfoCellView.New(self.GridTeamInfoRed, self, false)
    self._TeamInfoRed:SetTeamId(XRaceEnum.TeamColor.Red)

    self:_SelectTeam(teamId or XMVCA.XRace.Enum.TeamColor.Red)
end

--region ui event

---关闭（两个关闭按钮同款）
function XUiRacePopupMemberMainView:_OnBtnCloseClick()
    self:Close()
end

function XUiRacePopupMemberMainView:_OnBtnTab1Click()
    self:_SelectTeam(XMVCA.XRace.Enum.TeamColor.Red)
end

function XUiRacePopupMemberMainView:_OnBtnTab2Click()
    self:_SelectTeam(XMVCA.XRace.Enum.TeamColor.Blue)
end

--endregion

--region 私有

---选中队伍：页签选中态 + 红蓝信息区显隐 + 成员列表（淘汰沉底）整体刷新
---@param teamId number XRaceEnum.TeamColor
function XUiRacePopupMemberMainView:_SelectTeam(teamId)
    if self._CurTeamId == teamId then
        return
    end
    self._CurTeamId = teamId

    --页签选中态（BtnTab1=红队 / BtnTab2=蓝队）
    local XRaceEnum = XMVCA.XRace.Enum
    local isBlue = teamId == XRaceEnum.TeamColor.Blue
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnTab1, isBlue and XUiButtonState.Normal or XUiButtonState.Select)
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnTab2, isBlue and XUiButtonState.Select or XUiButtonState.Normal)

    --红蓝队伍信息区显隐（选中哪队显示哪块；内部字段待点名后接）
    self.GridTeamInfoBlue.gameObject:SetActiveEx(isBlue)
    self.GridTeamInfoRed.gameObject:SetActiveEx(not isBlue)

    --成员列表：直查 RaceTeam.Characters（静态表数据，0 值过滤）——弹窗独立于预测界面，不依赖 PredictViewModel 初始化时机
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamById(teamId)
    table.clear(self._TeamRoleIds)
    for _, rId in ipairs(teamCfg and teamCfg.Characters or table.empty) do
        if rId and rId > 0 then
            self._TeamRoleIds[#self._TeamRoleIds + 1] = rId
        end
    end
    --全队按原序分桶（未淘汰在前、淘汰沉底），格子拿 roleId 自取数刷新
    table.clear(self._NormalRoleIds)
    table.clear(self._ObsoleteRoleIds)
    for _, roleId in ipairs(self._TeamRoleIds) do
        table.insert(self._Control:IsCharacterObsoleteNow(roleId) and self._ObsoleteRoleIds or self._NormalRoleIds, roleId)
    end
    table.clear(self._MemberRoleIds)
    for _, roleId in ipairs(self._NormalRoleIds) do
        self._MemberRoleIds[#self._MemberRoleIds + 1] = roleId
    end
    for _, roleId in ipairs(self._ObsoleteRoleIds) do
        self._MemberRoleIds[#self._MemberRoleIds + 1] = roleId
    end

    --成员列表经 DynamicTable 重载（格子代理=CellView，回调走 OnDynamicTableEvent）
    self:_StopMemberEnter()
    self._DynamicTable:SetDataSource(self._MemberRoleIds)
    self._DynamicTable:ReloadDataSync(#self._MemberRoleIds > 0 and 1 or -1)
end

function XUiRacePopupMemberMainView:_PlayMemberEnter()
    local grids = {}
    for index = 1, #self._MemberRoleIds do
        local grid = self._DynamicTable:GetGridByIndex(index)
        if grid then
            grids[#grids + 1] = grid
        end
    end
    if #grids == 0 then
        return
    end
    local delay = self._HasPlayedMemberEnter and 0 or self._Control:GetConfigControl():GetMemberEnterDelay()
    self._HasPlayedMemberEnter = true
    self._MemberEnterInvoker:Play(grids, nil, delay)
end

function XUiRacePopupMemberMainView:_StopMemberEnter()
    if not self._MemberEnterInvoker then return end
    self._MemberEnterInvoker:Reset()
    for _, grid in pairs(self._DynamicTable:GetGrids()) do
        grid:ResetMemberEnter()
    end
end

--region 动态表回调

function XUiRacePopupMemberMainView:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        self:_PlayMemberEnter()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        if self._MemberEnterInvoker:IsPlaying() then
            self:_StopMemberEnter()
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:ResetMemberEnter()
        local roleId = self._MemberRoleIds[index]
        if roleId then
            grid:Update(roleId)
        end
    end
end

--endregion

return XUiRacePopupMemberMainView
