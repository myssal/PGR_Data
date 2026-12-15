---@class XUiMainLineBWSet : XBigWorldUi
---@field BtnSave XUiComponent.XUiButton 保存当前设置页的改动
---@field BtnDefault XUiComponent.XUiButton 恢复当前设置页的默认值
---@field BtnBack XUiComponent.XUiButton
---@field BtnMainUi XUiComponent.XUiButton
---@field TabBtnGroup XUiButtonGroup
---@field BtnTab UnityEngine.RectTransform
---@field SafeAreaContentPanel XUiSafeAreaAdapter
---@field _Control XBigWorldSetControl
---@field private _TypeDatas XBWSetTypeData[] 当前可见页签，与按钮列表使用相同索引
---@field private _TabList XUiComponent.XUiButton[] 页签按钮实例缓存
---@field private _SelectTypeIndex number 当前已打开的页签索引，初始化时为0
---@field private _TipTitle string 未保存设置确认框标题
---@field private _TipContent string 未保存设置确认框正文
---@field private _CustomConfig table|nil 外部入口传入的面板配置，透传给设置子页
local XUiMainLineBWSet = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSet")

local NoSettingType = 0
local SettingTypeMap = {
    [XEnumConst.BWSetting.SetType.MainLineStageInfo] = NoSettingType,
    [XEnumConst.BWSetting.SetType.MainLineVoice] = XEnumConst.BWSetting.SetType.Voice,
    [XEnumConst.BWSetting.SetType.MainLineGraphics] = XEnumConst.BWSetting.SetType.Graphics,
    [XEnumConst.BWSetting.SetType.MainLineOther] = XEnumConst.BWSetting.SetType.Other,
}

---建立页签缓存和确认文案，按钮事件在界面生命周期内只注册一次。
function XUiMainLineBWSet:OnAwake()
    ---@type XBWSetTypeData[]
    self._TypeDatas = {}

    self._CustomConfig = nil

    self._TabList = {}

    self._SelectTypeIndex = 0

    self._TipTitle = XUiHelper.GetText("TipTitle")
    self._TipContent = XUiHelper.GetText("SettingCheckSave")

    self:_RegisterButtonClicks()
end

---按配置排序构建当前可见页签，云游戏只过滤图像类型。
---@param setTypes number[]|nil 外部指定页签，省略时使用当前玩法默认列表
---@param customConfig table|nil 外部入口传入的面板配置（如 IsShowVoiceSetting），透传给设置子页
---@param defaultSetType number|nil XEnumConst.BWSetting.SetType 初始页签类型，省略或不可见时选择首个可见页签
function XUiMainLineBWSet:OnStart(setTypes, customConfig, defaultSetType)
    if defaultSetType ~= nil then
        local setTypeKey = XTool.FindKeyByValue(XEnumConst.BWSetting.SetType, defaultSetType)
        assert(setTypeKey ~= nil, "主线设置初始页签必须使用 XEnumConst.BWSetting.SetType 中的合法枚举")
    end

    setTypes = setTypes or self._Control:GetDefaultSetTypes()
    self._CustomConfig = customConfig
    local typeDatas = self._Control:GetSetTypeDatas(setTypes)
    local isCloudGame = XDataCenter.UiPcManager.IsCloudGame()
    -- 先过滤数据再生成按钮，避免云游戏隐藏图像页后按钮索引与数据索引错位。
    self._TypeDatas = {}
    for _, typeData in ipairs(typeDatas) do
        local isGraphicPage = typeData:GetType() == XEnumConst.BWSetting.SetType.MainLineGraphics
        if not (isCloudGame and isGraphicPage) then
            table.insert(self._TypeDatas, typeData)
        end
    end
    -- 初次选中页签时不检查上一页的设置改动。
    self._SelectTypeIndex = 0

    self:_InitTabGroup(defaultSetType)
end

---显示期间接入事件、定时器和红点，与隐藏时的移除流程配对。
function XUiMainLineBWSet:OnEnable()
    self:_RegisterListeners()
    self:_RegisterSchedules()
    self:_RegisterRedPointEvents()
end

---隐藏时停止本界面的事件和定时器，避免后台重复处理。
function XUiMainLineBWSet:OnDisable()
    self:_RemoveListeners()
    self:_RemoveSchedules()
end

---销毁扩展入口，当前没有额外资源需要释放。
function XUiMainLineBWSet:OnDestroy()
end

---保存当前设置页，并通知操作提示刷新；关卡信息页隐藏此按钮。
function XUiMainLineBWSet:OnBtnSaveClick()
    local settingType = self:_GetCurrentSettingType()
    if settingType == NoSettingType then
        return
    end

    self._Control:SaveSettingBySetType(settingType)
    XEventManager.DispatchEvent(XEventId.EVENT_CONTROLLER_TIPS_CHNAGE)
    XUiManager.TipText("SettingSave")
end

---恢复当前设置页默认值，具体设置行为由 Control 处理。
function XUiMainLineBWSet:OnBtnDefaultClick()
    local settingType = self:_GetCurrentSettingType()

    if settingType ~= NoSettingType then
        self._Control:RestoreSettingBySetType(settingType)
    end
end

---返回战斗前处理当前设置页的未保存改动。
function XUiMainLineBWSet:OnBtnBackClick()
    self:_ConfirmSettingChanges(handler(self, self.Close))
end

---只在选择目标页与已打开页不同时发起切换，取消确认后恢复选择不会再次切页。
---@param index number 当前可见按钮列表中的目标索引
function XUiMainLineBWSet:OnTabBtnGroupClick(index)
    if self._SelectTypeIndex ~= index then
        self:_TryChangePage(index)
    end
end

---供设置子页刷新异形屏安全区适配。
function XUiMainLineBWSet:UpdateSpecialScreenOff()
    self.SafeAreaContentPanel:UpdateSpecialScreenOff()
end

---父界面只管理设置保存、恢复默认和返回；关卡操作由关卡信息子页管理。
function XUiMainLineBWSet:_RegisterButtonClicks()
    self.BtnSave:AddEventListener(handler(self, self.OnBtnSaveClick))
    self.BtnDefault:AddEventListener(handler(self, self.OnBtnDefaultClick))
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
end

---界面事件监听扩展入口，新增监听时同步补充移除逻辑。
function XUiMainLineBWSet:_RegisterListeners()
    -- 在此处注册事件监听
end

---移除与显示期间对应的界面事件监听。
function XUiMainLineBWSet:_RemoveListeners()
    -- 在此处移除事件监听
end

---显示期间定时任务扩展入口。
function XUiMainLineBWSet:_RegisterSchedules()
    -- 在此处注册定时器
end

---移除本界面注册的定时任务。
function XUiMainLineBWSet:_RemoveSchedules()
    -- 在此处移除定时器
end

---页签红点扩展入口，使用界面生命周期管理红点事件。
function XUiMainLineBWSet:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

---按钮与已过滤的类型列表一一对应，初始化时直接选择指定类型或首个可见页签。
---@param defaultSetType number|nil 已校验的初始页签类型
function XUiMainLineBWSet:_InitTabGroup(defaultSetType)
    if not XTool.IsTableEmpty(self._TypeDatas) then
        local initialTabIndex = 1
        for i, typeData in ipairs(self._TypeDatas) do
            if typeData:GetType() == defaultSetType then
                initialTabIndex = i
            end

            -- 已创建的按钮保留复用，只更新本次页签的名称和图标。
            local tab = self._TabList[i]
            if not tab then
                tab = XUiHelper.Instantiate(self.BtnTab, self.TabBtnGroup.transform)
                self._TabList[i] = tab
            end

            tab.gameObject:SetActiveEx(true)
            tab:SetNameByGroup(0, typeData:GetName())
            tab:SetSprite(typeData:GetIcon())
        end
        -- 重新打开时可见页签数可能减少，隐藏缓存中多出的按钮。
        for i = #self._TypeDatas + 1, #self._TabList do
            self._TabList[i].gameObject:SetActiveEx(false)
        end

        self.TabBtnGroup:Init(self._TabList, Handler(self, self.OnTabBtnGroupClick))
        -- 在排序、过滤后的列表中定位类型，避免先打开首位子页再跳转。
        self.TabBtnGroup:SelectIndex(initialTabIndex)
    end

    -- BtnTab 仅作为克隆模板，不作为实际入口显示。
    self.BtnTab.gameObject:SetActiveEx(false)
end

---关卡信息页使用自己的底部操作，其他页面保留设置按钮。
---@param index number 可见页签索引
function XUiMainLineBWSet:_RefreshSubPage(index)
    local typeData = self._TypeDatas[index]

    if typeData then
        local isSettingPage = typeData:GetType() ~= XEnumConst.BWSetting.SetType.MainLineStageInfo
        self.BtnSave.gameObject:SetActiveEx(isSettingPage)
        self.BtnDefault.gameObject:SetActiveEx(isSettingPage)
        local uiName = typeData:GetUiName()
        self:OpenOneChildUi(uiName, self, self._CustomConfig)
        -- 只有实际打开目标页后才更新状态，确认期间仍保留原页索引。
        self._SelectTypeIndex = index
    end
end

---离开设置页时保留保存确认；关卡信息页不参与设置变更检查。
---@param index number 目标可见页签索引
function XUiMainLineBWSet:_TryChangePage(index)
    self:_ConfirmSettingChanges(function()
        self:_RefreshSubPage(index)
    end, function()
        -- 关闭确认只恢复按钮选择，原子界面没有被替换。
        self.TabBtnGroup:SelectIndex(self._SelectTypeIndex)
    end)
end

---页签类型只用于导航，设置操作统一使用子页初始化时的通用类型。
---@return number 当前通用设置类型；首次进入或关卡信息页返回 NoSettingType
function XUiMainLineBWSet:_GetCurrentSettingType()
    local currentTypeData = self._TypeDatas[self._SelectTypeIndex]
    if not currentTypeData then
        return NoSettingType
    end

    local pageType = currentTypeData:GetType()
    local settingType = SettingTypeMap[pageType]
    assert(settingType, "主线设置页签未声明对应的通用设置类型")
    return settingType
end

---保存或丢弃改动后继续操作；关闭切页确认时恢复原页签选择。
---@param continueCallback function 确认完成或无改动时执行的操作
---@param closeCallback function|nil 关闭确认框时执行，省略时沿用丢弃改动并继续的返回流程
function XUiMainLineBWSet:_ConfirmSettingChanges(continueCallback, closeCallback)
    local settingType = self:_GetCurrentSettingType()
    if settingType == NoSettingType or not self._Control:CheckSettingChangedBySetType(settingType) then
        continueCallback()
        return
    end

    -- 保存和丢弃都继续原操作，关闭确认的行为由返回/切页调用方决定。
    self:_OpenConfirmDialog(function()
        self._Control:SaveSettingBySetType(settingType)
        continueCallback()
    end, function()
        self._Control:ResetSettingBySetType(settingType)
        continueCallback()
    end, closeCallback)
end

---组装未保存设置确认框：切页可单独取消，返回时关闭确认等同于丢弃并返回。
---@param confirmCallback function 保存改动后执行
---@param cancelCallback function 丢弃改动后执行
---@param closeCallback function|nil 关闭确认时执行；省略时与取消共用行为
function XUiMainLineBWSet:_OpenConfirmDialog(confirmCallback, cancelCallback, closeCallback)
    local dialogData = XMVCA.XBigWorldCommon:GetPopupConfirmData()

    dialogData:InitInfo(self._TipTitle, self._TipContent)
    dialogData:InitSureClick(nil, confirmCallback, true):InitToggleActive(false)
    -- 切页需要区分“丢弃并切换”和“留在原页”；返回则合并取消与关闭。
    if closeCallback then
        dialogData:InitCloseClick(nil, closeCallback, true)
        dialogData:InitCancelClick(nil, cancelCallback, true)
    else
        dialogData:InitCancelAndCloseClick(nil, cancelCallback, true)
    end

    XMVCA.XBigWorldUI:OpenConfirmPopup(dialogData)
end

return XUiMainLineBWSet
