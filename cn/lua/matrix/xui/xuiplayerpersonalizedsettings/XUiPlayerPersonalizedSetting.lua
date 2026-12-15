local XUiPanelHeadPortrait = require("XUi/XUiPlayer/XUiPanelHeadPortrait")
---@class XUiPlayerPersonalizedSetting : XLuaUi
---@field private _PanelHeadPredictionNameplate XUiPanelHeadPredictionNameplate Race铭牌列表控制器
---@field private _PredictionActivityId number|nil 上次检查时的Race活动Id
---@field private _IsSettingStarted boolean 基础页签是否已完成初始化
---@field CurType number 当前内容类型
---@field CurrHeadPortraitId number 当前头像Id
---@field CurrHeadFrameId number 当前头像框Id
---@field CurrHeadMedalId number 当前勋章Id
---@field CurrHeadNameplateId number 当前普通铭牌Id
---@field CurrChatBoardId number 当前聊天框Id
---@field TempHeadPortraitId number 临时选中的头像Id
---@field TempHeadFrameId number 临时选中的头像框Id
---@field TempHeadMedalId number 临时选中的勋章Id
---@field TempHeadNameplateId number 临时选中的普通铭牌Id
---@field TempChatBoardId number 临时选中的聊天框Id
---@field OldPortraitSelectGrig table 旧头像选中格子
---@field OldFrameSelectGrig table 旧头像框选中格子
---@field OldNameplateSelectGrig XUiGridHeadNameplate|nil 旧普通铭牌选中格子
---@field private _CurTabType number|nil 当前页签类型
---@field private _PanelHeadPortraitSetting XUiPanelHeadPortraitSetting 头像设置面板
---@field private _PanelHeadFrameSetting XUiPanelHeadFrameSetting 头像框设置面板
---@field private _PanelHeadMedalSetting XUiPanelHeadMedalSetting 勋章设置面板
---@field private _PanelHeadNameplateSetting XUiPanelHeadNameplateSetting 普通铭牌设置面板
---@field private _PanelChatBoardSetting XUiPanelChatBoardSetting 聊天框设置面板
---@field private _PanelNoSelectInfo XUiPanelNoSelectInfo 未选中详情
---@field private _PanelNameplate XUiPanelNameplate 普通铭牌预览
---@field private _ChatBoradPreview XUiChatBoard 聊天框预览
---@field private _PanelBtnTabGroup XUiPanelBtnTabGroup 页签控制器
local XUiPlayerPersonalizedSetting = XLuaUiManager.Register(XLuaUi, "UiPlayerPersonalizedSetting")

local XUiPanelBtnTabGroup = require("XUi/XUiPlayerPersonalizedSettings/XUiPanelBtnTabGroup")

local XUiPanelHeadPortraitSetting = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelHeadPortraitSetting')
local XUiPanelHeadFrameSetting = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelHeadFrameSetting')
local XUiPanelHeadMedalSetting = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelHeadMedalSetting')
local XUiPanelHeadNameplateSetting = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelHeadNameplateSetting')
local XUiPanelChatBoardSetting = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelChatBoardSetting')
local XUiPanelHeadPredictionNameplate = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelHeadPredictionNameplate')

local XUiPanelNoSelectInfo = require('XUi/XUiPlayerPersonalizedSettings/XUiPanelNoSelectInfo')
local XUiPanelNameplate = require("XUi/XUiNameplate/XUiPanelNameplate")
local XUiChatBoard = require('XUi/XUiChatServe/XUiChatBoard')

local PersonalizedSettings = XEnumConst.PersonalizedSettings

function XUiPlayerPersonalizedSetting:OnAwake()
    self._IsSettingStarted = false
    self.TempHeadPortraitId = 0
    self.TempHeadFrameId = 0
    self.TempHeadMedalId = 0
    self.TempHeadNameplateId = 0
    self.TempChatBoardId = 0
    self.CurrHeadPortraitId = 0
    self.CurrHeadFrameId = 0
    self.CurrHeadMedalId = 0
    self.CurrHeadNameplateId = 0
    self.CurrChatBoardId = 0
    self.OldPortraitSelectGrig = {}
    self.OldFrameSelectGrig = {}

    self._PanelHeadPortraitSetting = XUiPanelHeadPortraitSetting.New(self.HeadPortraitScrollView, self, self.PanelHeadPortraitInfoObj)
    self._PanelHeadFrameSetting = XUiPanelHeadFrameSetting.New(self.HeadFrameScrollView, self, self.PanelHeadFrameInfoObj)
    self._PanelHeadMedalSetting = XUiPanelHeadMedalSetting.New(self.HeadMedalScrollView, self, self.PanelHeadMedal)
    self._PanelHeadNameplateSetting = XUiPanelHeadNameplateSetting.New(self.HeadNameplateScrollView, self, self.PanelHeadNameplate)
    self._PanelChatBoardSetting = XUiPanelChatBoardSetting.New(self.HeadChatBoardScrollView, self, self.PanelHeadChatBoard)

    self._PanelNoSelectInfo = XUiPanelNoSelectInfo.New(self.PanelNoSelectInfoObj, self)
    self._PanelNameplate = XUiPanelNameplate.New(self.PanelNameplate, self)
    self._ChatBoradPreview = XUiChatBoard.New(self.ChatBoardPreview, self)
    self._ChatBoradPreview:SetPlayEnableAnimOnRefresh(true)
    -- 内容类型(XHeadPortraitConfigs.HeadType)由页签选中回调维护, 预置头像避免选中回调触发前子面板读 nil
    self.CurType = XHeadPortraitConfigs.HeadType.HeadPortrait
    self._PanelBtnTabGroup = XUiPanelBtnTabGroup.New(self.PanelTouxiangGroup, self)
    --先建立基础页签，再初始化竞猜；即使数量文本不存在也不会阻断基础界面。
    self._PanelHeadNameplateSetting:CallStart()
    self:InitPredictionNameplateUi()
end

---@param defaultSelectHeadType number|nil 默认选中的内容类型(XHeadPortraitConfigs.HeadType)
---@param defaultSelectOptionId number|nil 默认选中的选项 Id(隶属于所选页签); 不存在或不属于该页签时退化默认展示
function XUiPlayerPersonalizedSetting:OnStart(defaultSelectHeadType, defaultSelectOptionId)
    self:AutoAddListener()
    if not self._PanelBtnTabGroup then
        return
    end
    self._PanelBtnTabGroup:Init(defaultSelectHeadType, Handler(self, self.OnSelectTab))
    self._IsSettingStarted = true
    self:RefreshPreviewPanel()
    self:RefreshAllRedPoint()
    -- 预览刷新会把临时选中回写为当前穿戴, 选项预选必须在其后
    self:_TrySelectDefaultOption(defaultSelectOptionId)
end

--- 页签选中回调
--- 一级页签与首入/跨一级的二级页签走 SelectType 全量切换; 同一一级内的二级切换走面板内换数据源
--- (禁 Close/Open: 面板 OnDisable 会重置临时选中并回写预览, 二级切换须规避该副作用链)
function XUiPlayerPersonalizedSetting:OnSelectTab(tabType)
    -- 重复点击同一页签不重入(避免列表重定位导致的滚动跳变)
    if tabType == self._CurTabType then
        return
    end

    self:_ShowDynamicTabLowMemoryTip(tabType)

    local headType = PersonalizedSettings.Tab2Type[tabType]
    if headType == XHeadPortraitConfigs.HeadType.PredictionNameplate
        and not XMVCA.XRace:GetTitleActivityId() then
        self:ReturnFromPredictionNameplate()
        return
    end
    local isDynamicTab = tabType == PersonalizedSettings.BtnTabType.HeadPortraitDynamic
        or tabType == PersonalizedSettings.BtnTabType.HeadFrameDynamic
    local isSecondLevelTab = isDynamicTab
        or tabType == PersonalizedSettings.BtnTabType.HeadPortraitStatic
        or tabType == PersonalizedSettings.BtnTabType.HeadFrameStatic

    -- 二级页签且同父一级内容已在展示: 面板内换数据源(静态/动态筛分)
    if isSecondLevelTab and self._CurTabType ~= nil
        and PersonalizedSettings.Tab2Type[self._CurTabType] == headType then
        self._CurTabType = tabType
        if headType == XHeadPortraitConfigs.HeadType.HeadPortrait then
            self._PanelHeadPortraitSetting:SwitchSubTab(isDynamicTab)
        else
            self._PanelHeadFrameSetting:SwitchSubTab(isDynamicTab)
        end
        self:PlayAnimation("QieHuan")
        return
    end

    self._CurTabType = tabType
    self:SelectType(headType, isDynamicTab)
end

--- 低内存设备进入动态头像/动态头像框页签时提示(动态资源在低内存设备上会退化为静态展示)
---@param tabType number 页签类型(PersonalizedSettings.BtnTabType)
function XUiPlayerPersonalizedSetting:_ShowDynamicTabLowMemoryTip(tabType)
    local textKey
    if tabType == PersonalizedSettings.BtnTabType.HeadPortraitDynamic then
        textKey = "DynamicHeadLowMemoryTips"
    elseif tabType == PersonalizedSettings.BtnTabType.HeadFrameDynamic then
        textKey = "DynamicHeadFrameLowMemoryTips"
    end

    if textKey == nil or not XHardwareManager.GetIsLowMemoryDevice() then
        return
    end

    XUiManager.TipText(textKey, XUiManager.UiTipType.Tip)
end

--- wantDynamic 仅头像/头像框分支消费(二级页签的动态/静态取向), 其余页签忽略
---@param headType number 内容类型(XHeadPortraitConfigs.HeadType)
---@param wantDynamic boolean|nil true=动态二级页签, false/nil=静态(默认)
function XUiPlayerPersonalizedSetting:SelectType(headType, wantDynamic)
    self.CurType = headType
    
    --关闭全部切页
    self._PanelHeadPortraitSetting:Close()
    self._PanelHeadFrameSetting:Close()
    self._PanelHeadMedalSetting:Close()
    self._PanelHeadNameplateSetting:Close()
    self._PanelChatBoardSetting:Close()
    if self._PanelHeadPredictionNameplate then
        self._PanelHeadPredictionNameplate:Close()
    end
    
    if self.CurType == XHeadPortraitConfigs.HeadType.HeadPortrait then
        self._PanelHeadPortraitSetting:Open()
        -- Setup 先确立页签取向, Show 再在取向下判定详情展示(与 SwitchSubTab 同序)
        self._PanelHeadPortraitSetting:SetupHeadPortraitDynamicTable(wantDynamic)
        self._PanelHeadPortraitSetting:ShowHeadPortraitPanel()
        self:PlayAnimation("QieHuan")
    elseif self.CurType == XHeadPortraitConfigs.HeadType.HeadFrame then
        self._PanelHeadFrameSetting:Open()
        -- Setup 先确立页签取向, Show 再在取向下判定详情展示(与 SwitchSubTab 同序)
        self._PanelHeadFrameSetting:SetupHeadFrameDynamicTable(wantDynamic)
        self._PanelHeadFrameSetting:ShowHeadFramePanel()
        self:PlayAnimation("QieHuan")
    elseif self.CurType == XHeadPortraitConfigs.HeadType.Medal then
        self._PanelHeadMedalSetting:Open()
        self._PanelHeadMedalSetting:ShowHeadMedalPanel()
        self._PanelHeadMedalSetting:SetupHeadMedalDynamicTable(XDataCenter.MedalManager.GetMedalIndexById(self.CurrHeadMedalId))
        self:PlayAnimation("QieHuan")
    elseif self.CurType == XHeadPortraitConfigs.HeadType.Nameplate then
        self._PanelHeadNameplateSetting:Open()
        self._PanelHeadNameplateSetting:ShowHeadNameplatePanel()
        self._PanelHeadNameplateSetting:SetupHeadNameplateDynamicTable()
        self:PlayAnimation("QieHuan")
    elseif self.CurType == XHeadPortraitConfigs.HeadType.PredictionNameplate then
        if self._PanelHeadPredictionNameplate then
            self._PanelHeadPredictionNameplate:Open()
        end
        self:PlayAnimation("QieHuan")
    elseif self.CurType == XHeadPortraitConfigs.HeadType.ChatBoard then
        if XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialChat) then
            self._PanelChatBoardSetting:Open()
            self._PanelChatBoardSetting:ShowChatBoardPanel()
            self._PanelChatBoardSetting:SetupChatBoardDynamicTable()
            self:PlayAnimation("QieHuan")
        end
    end
end

--- 按 Open 入参预选页签内选项; 非法/不存在时保持页签默认展示
---@param optionId number|nil 选项 Id
function XUiPlayerPersonalizedSetting:_TrySelectDefaultOption(optionId)
    if not XTool.IsNumberValid(optionId) then
        return
    end

    if self.CurType == XHeadPortraitConfigs.HeadType.HeadPortrait then
        self:_TrySelectHeadPortraitOption(optionId)
    elseif self.CurType == XHeadPortraitConfigs.HeadType.HeadFrame then
        self:_TrySelectHeadFrameOption(optionId)
    elseif self.CurType == XHeadPortraitConfigs.HeadType.Medal then
        self:_TrySelectMedalOption(optionId)
    elseif self.CurType == XHeadPortraitConfigs.HeadType.Nameplate then
        self:_TrySelectNameplateOption(optionId)
    elseif self.CurType == XHeadPortraitConfigs.HeadType.PredictionNameplate and self._PanelHeadPredictionNameplate then
        self._PanelHeadPredictionNameplate:SelectTitle(optionId)
    elseif self.CurType == XHeadPortraitConfigs.HeadType.ChatBoard then
        self:_TrySelectChatBoardOption(optionId)
    end
end

--- 预选头像: 选项可能位于另一二级页签, 需先同步页签按钮态再换源
---@param headId number 头像 Id
function XUiPlayerPersonalizedSetting:_TrySelectHeadPortraitOption(headId)
    local isExist, wantDynamic = self._PanelHeadPortraitSetting:GetOptionSubTabInfo(headId)
    if not isExist then
        return
    end

    self.TempHeadPortraitId = headId
    local subTabType = wantDynamic and PersonalizedSettings.BtnTabType.HeadPortraitDynamic or PersonalizedSettings.BtnTabType.HeadPortraitStatic
    if self._CurTabType == subTabType then
        self._PanelHeadPortraitSetting:SetupHeadPortraitDynamicTable(wantDynamic)
        self._PanelHeadPortraitSetting:ShowHeadPortraitPanel()
        return
    end

    -- 选项属于另一二级页签: 同步按钮选中态, 由 OnSelectTab -> SwitchSubTab 完成换源/定位/展示
    self._PanelBtnTabGroup:SelectTabType(subTabType)
end

--- 预选头像框: 选项可能位于另一二级页签, 需先同步页签按钮态再换源
---@param headFrameId number 头像框 Id
function XUiPlayerPersonalizedSetting:_TrySelectHeadFrameOption(headFrameId)
    local isExist, wantDynamic = self._PanelHeadFrameSetting:GetOptionSubTabInfo(headFrameId)
    if not isExist then
        return
    end

    self.TempHeadFrameId = headFrameId
    local subTabType = wantDynamic and PersonalizedSettings.BtnTabType.HeadFrameDynamic or PersonalizedSettings.BtnTabType.HeadFrameStatic
    if self._CurTabType == subTabType then
        self._PanelHeadFrameSetting:SetupHeadFrameDynamicTable(wantDynamic)
        self._PanelHeadFrameSetting:ShowHeadFramePanel()
        return
    end

    -- 选项属于另一二级页签: 同步按钮选中态, 由 OnSelectTab -> SwitchSubTab 完成换源/定位/展示
    self._PanelBtnTabGroup:SelectTabType(subTabType)
end

--- 预选勋章
---@param medalId number 勋章 Id
function XUiPlayerPersonalizedSetting:_TrySelectMedalOption(medalId)
    local index = XDataCenter.MedalManager.GetMedalIndexById(medalId)
    if index <= 0 then
        return
    end

    self.TempHeadMedalId = medalId
    self._PanelHeadMedalSetting:SetupHeadMedalDynamicTable(index)
    self._PanelHeadMedalSetting:ShowHeadMedalPanel()
end

--- 预选铭牌(列表项为铭牌组数据, 按数据 Id 定位)
---@param nameplateId number 铭牌 Id
function XUiPlayerPersonalizedSetting:_TrySelectNameplateOption(nameplateId)
    local index = 0
    local nameplateGroupList = XDataCenter.MedalManager.GetNameplateGroupList()
    for dataIndex, nameplateData in ipairs(nameplateGroupList) do
        if nameplateData.Id == nameplateId then
            index = dataIndex
            break
        end
    end
    if index <= 0 then
        return
    end

    self.TempHeadNameplateId = nameplateId
    self._PanelHeadNameplateSetting:SetupHeadNameplateDynamicTable(index)
    self._PanelHeadNameplateSetting:ShowHeadNameplatePanel()
end

--- 预选聊天框
---@param chatBoardId number 聊天框 Id
function XUiPlayerPersonalizedSetting:_TrySelectChatBoardOption(chatBoardId)
    local index = 0
    local chatBoardCfgList = XDataCenter.ChatManager.GetShowedChatBoardCfgList()
    for cfgIndex, chatBoardCfg in ipairs(chatBoardCfgList) do
        if chatBoardCfg.Id == chatBoardId then
            index = cfgIndex
            break
        end
    end
    if index <= 0 then
        return
    end

    self.TempChatBoardId = chatBoardId
    self._PanelChatBoardSetting:SetupChatBoardDynamicTable(index)
    self._PanelChatBoardSetting:ShowChatBoardPanel()
end

function XUiPlayerPersonalizedSetting:AutoAddListener()
    self.BtnClose.CallBack = function()
        self:OnBtnCancelClick()
    end
end

function XUiPlayerPersonalizedSetting:SetHeadTime(info, panel, headId, type)
    if not panel then
        return
    end
    if info.LimitType == XHeadPortraitConfigs.HeadTimeLimitType.FixedTime then
        local beginTime = XDataCenter.HeadPortraitManager.GetBeginTimestamp(headId)
        local endTime = XDataCenter.HeadPortraitManager.GetEndTimestamp(headId)

        panel.PanelTime.gameObject:SetActiveEx(true)
        panel.TxtTime.text = XTime.TimestampToGameDateTimeString(beginTime, "yyyy/MM/dd") .. "-" .. XTime.TimestampToGameDateTimeString(endTime, "yyyy/MM/dd")
    elseif info.LimitType == XHeadPortraitConfigs.HeadTimeLimitType.Duration then
        panel.PanelTime.gameObject:SetActiveEx(true)
        if XDataCenter.HeadPortraitManager.IsHeadPortraitValid(headId) then
            panel.TxtTime.text = XDataCenter.HeadPortraitManager.GetHeadLeftTime(headId)
        else
            panel.TxtTime.text = XDataCenter.HeadPortraitManager.GetHeadValidDuration(headId)
        end
    elseif XTool.IsNumberValid(info.KeepTime) then -- 勋章
        panel.PanelTime.gameObject:SetActiveEx(true)
        if XPlayer.IsMedalUnlock(info.Id) then
            local data = XDataCenter.MedalManager.GetMedalById(info.Id)
            if data then
                if not XDataCenter.MedalManager.CheckMedalIsExpired(info.Id) then
                    panel.TxtTime.text = XUiHelper.GetText('HeadLeftTimeText', XUiHelper.GetTime(data.KeepTime + data.Time - XTime.GetServerNowTimestamp(), XUiHelper.TimeFormatType.HEADPORTRAIT))
                else
                    panel.TxtTime.text = XUiHelper.GetText('MedalOverdue')
                end
            end
        else
            panel.TxtTime.text = XUiHelper.GetText('HeadValidTimeText', XUiHelper.GetTime(info.KeepTime, XUiHelper.TimeFormatType.HEADPORTRAIT))
        end
    elseif type == XHeadPortraitConfigs.HeadType.Nameplate then -- 铭牌
        local data = XDataCenter.MedalManager.CheckNameplateGroupUnluck(info.Group)
        if data and not data:IsNamepalteForever() then
            panel.PanelTime.gameObject:SetActiveEx(true)
            local leftTime = data:GetNamepalteLeftTime()

            if leftTime >0 then
                panel.TxtTime.text = XUiHelper.GetText('HeadLeftTimeText', XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.HEADPORTRAIT))
            else
                panel.TxtTime.text = XUiHelper.GetText('NameplateOutTime')
            end
        else
            panel.PanelTime.gameObject:SetActiveEx(false)
        end
    elseif type == XHeadPortraitConfigs.HeadType.ChatBoard then -- 聊天框
        local data = XDataCenter.ChatManager.GetChatBoardDataById(info.Id)
        if data and XTool.IsNumberValid(data.EndTime) then
            panel.PanelTime.gameObject:SetActiveEx(true)
            if not XDataCenter.ChatManager.CheckChatBoardIsLockById(info.Id) then
                local leftTime = data.EndTime - XTime.GetServerNowTimestamp()
                if leftTime < 0 then
                    leftTime = 0
                end
                panel.TxtTime.text = XUiHelper.GetText('HeadLeftTimeText', XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.HEADPORTRAIT))
            else
                panel.TxtTime.text = XUiHelper.GetText('ChatBoardOverdue')
            end
        else
            panel.PanelTime.gameObject:SetActiveEx(false)
        end
    else
        panel.PanelTime.gameObject:SetActiveEx(false)
    end
end

function XUiPlayerPersonalizedSetting:SetHeadTimeText(panel, text)
    panel.PanelTime.gameObject:SetActiveEx(true)
    panel.TxtTime.text = text
end
--region 红点
function XUiPlayerPersonalizedSetting:RefreshAllRedPoint()
    self:ShowHeadPortraitRedPoint()
    self:ShowHeadFrameRedPoint()
    self:ShowHeadMedalRedPoint()
    self:ShowHeadNameplateRedPoint()
    self:ShowPredictionNameplateRedPoint()
    self:ShowHeadChatBoardRedPoint()
end

function XUiPlayerPersonalizedSetting:ShowHeadPortraitRedPoint()
    local headType = XHeadPortraitConfigs.HeadType.HeadPortrait
    local hasNewStatic, hasNewDynamic = self:_RefreshHeadSubTabRedPoint(headType,
            PersonalizedSettings.BtnTabType.HeadPortraitStatic,
            PersonalizedSettings.BtnTabType.HeadPortraitDynamic)
    -- 一级蓝点只聚合二级结果, 不重复统计
    self.BtnTouxiang:ShowReddot(hasNewStatic or hasNewDynamic)
end

function XUiPlayerPersonalizedSetting:ShowHeadFrameRedPoint()
    local headType = XHeadPortraitConfigs.HeadType.HeadFrame
    local hasNewStatic, hasNewDynamic = self:_RefreshHeadSubTabRedPoint(headType,
            PersonalizedSettings.BtnTabType.HeadFrameStatic,
            PersonalizedSettings.BtnTabType.HeadFrameDynamic)
    self.BtnTouxiangKuang:ShowReddot(hasNewStatic or hasNewDynamic)
end

--- 二级页签蓝点: 一趟统计出静态/动态两组结果, 分别下发后返回给一级页签做或运算
---@param headType number XHeadPortraitConfigs.HeadType
---@param staticTabType number PersonalizedSettings.BtnTabType
---@param dynamicTabType number PersonalizedSettings.BtnTabType
---@return boolean hasNewStatic
---@return boolean hasNewDynamic
function XUiPlayerPersonalizedSetting:_RefreshHeadSubTabRedPoint(headType, staticTabType, dynamicTabType)
    local hasNewStatic, hasNewDynamic = XMVCA.XHeadPortrait:CheckIsNewHeadPortraitByDynamic(headType)

    if self._PanelBtnTabGroup then
        self._PanelBtnTabGroup:ShowTabRedPoint(staticTabType, hasNewStatic)
        self._PanelBtnTabGroup:ShowTabRedPoint(dynamicTabType, hasNewDynamic)
    end

    return hasNewStatic, hasNewDynamic
end

function XUiPlayerPersonalizedSetting:ShowHeadMedalRedPoint()
    self.BtnXunZhang:ShowReddot(XDataCenter.MedalManager.CheckHaveNewMedalByType(XMedalConfigs.MedalType.Normal))
end

function XUiPlayerPersonalizedSetting:ShowHeadNameplateRedPoint()
    self.BtnMMingPai:ShowReddot(XDataCenter.MedalManager.CkeckHaveNewNameplate())
end

function XUiPlayerPersonalizedSetting:ShowPredictionNameplateRedPoint()
    self._PanelBtnTabGroup:ShowPredictionNameplateRedPoint(XMVCA.XRace:CheckAnyTitleRedPoint())
end

function XUiPlayerPersonalizedSetting:ShowHeadChatBoardRedPoint()
    self.BtnliaoTianKuang:ShowReddot(XDataCenter.ChatManager.CheckHasNewChatBoard())
end
--endregion
function XUiPlayerPersonalizedSetting:Release()
end

function XUiPlayerPersonalizedSetting:OnEnable()
    XDataCenter.UiPcManager.OnUiEnable(self, "OnBtnCancelClick")
    if not self._IsSettingStarted then
        return
    end
    XMVCA.XRace:AddEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self.RefreshPredictionActivity, self)
    self:RefreshPredictionActivity()
    XMVCA.XRace:RequestTitleData()
end

function XUiPlayerPersonalizedSetting:OnDisable()
    XDataCenter.UiPcManager.OnUiDisableAbandoned(true, self)
    XMVCA.XRace:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self.RefreshPredictionActivity, self)
end

function XUiPlayerPersonalizedSetting:OnBtnCancelClick()
    self.TempHeadFrameId = XPlayer.CurrHeadFrameId or 0
    self.TempHeadPortraitId = XPlayer.CurrHeadPortraitId or 0
    XEventManager.DispatchEvent(XEventId.EVENT_HEAD_PORTRAIT_RESETINFO)
    self:Close()
end

function XUiPlayerPersonalizedSetting:RefreshPreviewPanel()
    self._PanelHeadPortraitSetting:ShowPreviewHeadPortraitInPreviewPanelOnly()
    self._PanelHeadFrameSetting:ShowPreviewHeadFrameInPreviewPanelOnly()
    self._PanelHeadMedalSetting:ShowPreviewHeadMedalInPreviewPanelOnly()
    if self:IsPredictionNameplateMode() and self._PanelHeadPredictionNameplate then
        self._PanelHeadPredictionNameplate:Refresh()
    else
        self._PanelHeadNameplateSetting:ShowPreviewHeadNameplateInPreviewPanelOnly()
    end
    self._PanelChatBoardSetting:ShowPreviewChatBoardInPreviewPanelOnly()
    self:RefreshBaseData()
end

--设置名称公会等在设置界面不会变更的预览数据
function XUiPlayerPersonalizedSetting:RefreshBaseData()
    self.TxtName.text = XPlayer.Name
    self:RefreshGuildRankLevel()
    self:RefreshBabelTowerLevel()
end

function XUiPlayerPersonalizedSetting:RefreshBabelTowerLevel()
    local babelTowerScoreTitleCfg = XDataCenter.FubenBabelTowerManager.GetCurBableScoreTitleCfg()

    if XTool.IsTableEmpty(babelTowerScoreTitleCfg) or not XDataCenter.MedalManager.CheckScoreTitleIsShow(XMedalConfigs.MedalType.Babel) then
        self.ImgBabelTowerLv.gameObject:SetActiveEx(false)
        return
    else
        self.ImgBabelTowerLv.gameObject:SetActiveEx(true)
    end
    
    local babelTowerIcon = babelTowerScoreTitleCfg.MedalIcon
    local babelTowerLevel = XDataCenter.FubenBabelTowerManager.GetCurrentActivityMaxScore()

    if babelTowerIcon then
        self.ImgBabelTowerLv:SetRawImage(babelTowerIcon)
        self.TxtBabelTowerLv.text = babelTowerLevel
        self.ImgBabelTowerLv.gameObject:SetActiveEx(true)
    else
        self.ImgBabelTowerLv.gameObject:SetActiveEx(false)
    end

end

function XUiPlayerPersonalizedSetting:RefreshGuildRankLevel()
    local guildName = XDataCenter.GuildManager.GetGuildName()
    if guildName and guildName ~= "" then
        self.TxtNameGuild.gameObject:SetActiveEx(true)
        self.TxtNameGuild.text = string.format("[%s]", guildName)
    else
        self.TxtNameGuild.gameObject:SetActiveEx(false)
    end
end

--region Race铭牌页签协调

function XUiPlayerPersonalizedSetting:InitPredictionNameplateUi()
    self.HeadPredictionNameplateScrollView.gameObject:SetActiveEx(false)
    self._PanelHeadPredictionNameplate = XUiPanelHeadPredictionNameplate.New(
        self.HeadPredictionNameplateScrollView, self, self.PanelHeadNameplate, self.PanelNameplate)
    self._PanelHeadPredictionNameplate:CallStart()
end

---只协调共用空提示与普通铭牌预览，竞猜详情由竞猜面板管理。
---@param isPrediction boolean 是否进入竞猜模式
function XUiPlayerPersonalizedSetting:SetPredictionNameplateMode(isPrediction)
    self:RefreshPredictionNoSelectInfo(false)
    if isPrediction then
        self.PanelNameplate.gameObject:SetActiveEx(false)
    else
        self._PanelHeadNameplateSetting:ShowPreviewHeadNameplateInPreviewPanelOnly()
    end
end

---@param show boolean 是否显示竞猜的未选中提示
function XUiPlayerPersonalizedSetting:RefreshPredictionNoSelectInfo(show)
    if show and self:IsPredictionNameplateMode() then
        self._PanelNoSelectInfo:Open()
        self._PanelNoSelectInfo:RefreshData(XUiHelper.GetText("HeadFrameNoSelectTitle"), XUiHelper.GetText("HeadNameplateNoSelectHint"))
    else
        self._PanelNoSelectInfo:Close()
    end
end

function XUiPlayerPersonalizedSetting:IsPredictionNameplateMode()
    return self.CurType == XHeadPortraitConfigs.HeadType.PredictionNameplate
end

function XUiPlayerPersonalizedSetting:ReturnFromPredictionNameplate()
    if not self._PanelBtnTabGroup then
        return
    end
    if not self._PanelBtnTabGroup:SelectTabType(PersonalizedSettings.BtnTabType.Nameplate) then
        self._PanelBtnTabGroup:SelectTabType(PersonalizedSettings.BtnTabType.HeadPortrait)
    end
end

function XUiPlayerPersonalizedSetting:RefreshPredictionActivity()
    if not self._IsSettingStarted or not self._PanelBtnTabGroup or not self._PanelHeadPredictionNameplate then
        return
    end
    local activityId = XMVCA.XRace:GetTitleActivityId()
    local previousActivityId = self._PredictionActivityId
    self._PredictionActivityId = activityId
    self._PanelBtnTabGroup:RefreshPredictionNameplateVisible()
    self:ShowPredictionNameplateRedPoint()
    if self.CurType == XHeadPortraitConfigs.HeadType.PredictionNameplate then
        if not activityId then
            self:ReturnFromPredictionNameplate()
        elseif activityId ~= previousActivityId then
            self._PanelHeadPredictionNameplate:Refresh()
        end
    end
end

--endregion Race铭牌页签协调

return XUiPlayerPersonalizedSetting
