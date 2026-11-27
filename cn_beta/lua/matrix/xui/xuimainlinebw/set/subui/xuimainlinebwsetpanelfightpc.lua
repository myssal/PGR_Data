local XUiMainLineBWBtnKeyItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWBtnKeyItem")
local XUiMainLineBWNotCustomKeyItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWNotCustomKeyItem")
local XUiMainLineBWNotCustomKeyItemHandle = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWNotCustomKeyItemHandle")
local XUiMainLineBWOneKeyCustomKeyItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWOneKeyCustomKeyItem")
local XUiMainLineBWCameraSensitivitySliderItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWCameraSensitivitySliderItem")
local XUiMainLineBWCursorSliderItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWCursorSliderItem")

local XJoystickCursorHelper = CS.XPc.XJoystickCursorHelper
local CSUnityEngineObjectInstantiate = CS.UnityEngine.Object.Instantiate
local XInputManager = CS.XInputManager
local ToInt32 = CS.System.Convert.ToInt32

--region 主线按键设置接入接口(EnhancedInput)
-- 主线按键映射走新版 EnhancedInput(KeySet/EnhancedInput 四表), 不复用空花 legacy 键位数据链。
-- 数据源: Sheet 17(MainLineBW) 的 contexts(现=IMC_MainLineExplore) 下全部 mappings,
-- 行结构对齐空花面板格子链(Type/Title/DefaultKeyMapIds/KeySetTypes...), 改键走 Rebind。
local CSEnhancedInputSystem = CS.EnhancedInput.EnhancedInputSystem
local CSEnhancedInputConfig = CS.EnhancedInput.XEnhancedInputConfig
local CSEInputMappingContext = CS.EnhancedInput.EInputMappingContext

local MainLineSheetId = 17
local MainLineExploreContext = CSEInputMappingContext.IMC_MainLineExplore

-- 键位展示名: Action 表 Comment 优先, 缺省回退枚举名
local function GetActionTitle(actionId)
    local ok, actionTable = CSEnhancedInputConfig.Inst:TryGetAction(actionId)
    if ok and actionTable and not string.IsNilOrEmpty(actionTable.Comment) then
        return actionTable.Comment
    end
    return tostring(CS.EnhancedInput.EInputActionKind.__CastFrom(actionId))
end

-- 接入点1: 键位行列表(空花格子链消费的字段: Type/Title/DefaultKeyMapIds/KeySetTypes)
local function GetKeyMappingListProvider()
    local result = {}
    local ok, mappings = CSEnhancedInputConfig.Inst:TryGetMappingsByContext(MainLineExploreContext)
    if not ok or not mappings then
        return result
    end

    for i = 0, mappings.Count - 1 do
        local mapping = mappings[i]
        -- 仅键盘行(初版模拟数据只铺了 Device=Keyboard); 手柄行待 IMC 扩展后同构追加
        if (mapping.DeviceMask & CS.EnhancedInput.EInputDeviceMask.Keyboard) ~= 0 then
            table.insert(result, {
                Id = mapping.Id,
                Type = XSetConfigs.ControllerSetItemType.SetButton,
                Title = GetActionTitle(mapping.Action),
                InputMapId = MainLineSheetId,
                -- DefaultKeyMapIds[1] 指回 mapping 自身: 格线经 XSetConfigs.GetDefaultKeyMapTable 拿 KeyCodeType/OperationType 的链路
                -- 由接入点5(GetMainLineDefaultKeyMapTable) 按 mappingId 供给, 不再读空花 DefaultKeyMap 表
                DefaultKeyMapIds = { mapping.Id },
                KeySetTypes = { CS.InputDeviceType.Keyboard },
                _Mapping = mapping,
            })
        end
    end
    table.sort(result, function(a, b) return a.Id < b.Id end)
    return result
end

-- 接入点5: 主线 mappingId -> 面板格线需要的"默认键描述表"(对齐 XTableDefaultKeyMap 字段面)
local function GetMainLineDefaultKeyMapTableProvider(mappingId)
    local cache = XUiMainLineBWSetPanelFightPC._KeyMappingIndexCache
    local row = cache and cache[mappingId]
    if not row or not row._Mapping then
        return nil
    end
    local mapping = row._Mapping
    -- OperationType 用空花 XOperationType.System(格线仅作显示/枚举转换用, 不进空花键位存档)
    return {
        Id = mapping.Id,
        OperationKey = mapping.Key,
        KeyboardKeyCode = tostring(CS.XKeyCode.__CastFrom(mapping.Key)),
        InputMapId = mapping.Context,
        KeyCodeType = XSetConfigs.KeyCodeType.Default,
        OperationType = ToInt32(CS.XInputManager.XOperationType.System),
        InputMapSectionId = 0,
    }
end

-- 当前生效键(含改键覆盖): 改键存档按 mappingId 记录, KeyRebinder.ResolveKey 由 C# 侧在派发/显示时解析
-- 接入点2: 改键入口。初版交互(用户拍板)=仅占用提示, 不做冲突换绑(Swap)。
local function RequestEditKeyProvider(keyCode, targetItem, pressKeyIndex)
    local mapping = targetItem and targetItem.Data and targetItem.Data._Mapping
    if not mapping then
        return
    end
    -- 提示文案先按"功能未接入"占位(多语言 key 待文案表补; 不复用空花 SetKeyConflict 语义)
    XUiManager.TipMsg("主线改键待接入 EnhancedInput 编辑流")
end

-- 接入点3: 恢复默认(主线 Sheet 全部 mapping 清除改键覆盖)
local function ResetToDefaultProvider(inputMapIds, keySetType)
    local system = CSEnhancedInputSystem.Instance
    if system then
        system:ResetRebind()
    end
end

-- 接入点4: 未保存检测。初版=改键即时保存(Rebind 即写 PlayerPrefs), 面板无"未保存"态, 恒 false
local function CheckKeyMappingChangedProvider()
    return false
end
--endregion

---@class XUiMainLineBWSetPanelFightPC : XBigWorldUI
---@field _Control XBigWorldSetControl
local XUiMainLineBWSetPanelFightPC = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSetPanelFightPC")
local XUiRespondBarrierType = CS.XUiComponent.XUiButton.XUiRespondBarrierType

function XUiMainLineBWSetPanelFightPC:OnStart(parent)
    self:_RegisterButtonClicks()
    self.Parent = parent

    local isPc = XDataCenter.UiPcManager.IsPc()
    self.PanelSwitch.gameObject:SetActiveEx(not isPc)
    if self.KeyboardText then
        self.KeyboardText.gameObject:SetActiveEx(isPc)
    end

    self._Setting = self._Control:GetSettingBySetType(XEnumConst.BWSetting.SetType.Input)
    self._Setting:SetUiCallback(
        handler(self, self.SaveChange),
        handler(self, self.ResetToDefault),
        handler(self, self.CheckDataIsChange),
        handler(self, self.CancelChange))
    -- 主线键位行数据源走接入点1(EnhancedInput), 不再用空花 BigWorldShowInputMap 白名单
    self.KeyMappingList = GetKeyMappingListProvider()
    -- mappingId -> 行索引缓存: 供接入点5(默认键描述表)按 DefaultKeyMapIds[1] 反查
    self._KeyMappingIndexCache = {}
    for _, row in ipairs(self.KeyMappingList) do
        self._KeyMappingIndexCache[row.Id] = row
    end

    self.PanelKeyboardOperationType.gameObject:SetActive(false)
    self.PanelGameControlOperationType.gameObject:SetActive(false)    XEventManager.AddEventListener(XEventId.EVENT_JOYSTICK_TYPE_CHANGED, self.OnJoystickTypeChanged, self)
    XEventManager.AddEventListener(XEventId.EVENT_JOYSTICK_ACTIVE_CHANGED, self.OnJoystickActiveChanged, self)
    
    self:ShowSetKeyTip(false)
    -- self:GetDataThenLoadSchemeName()

    self.PageType = {
        GameController = 1,         --外接手柄键位设置
        Keyboard = 2,               -- 键盘键位设置
    }
    self._CurKeySetType = false
    self.CurSelectBtn = nil
    self.CurSelectKey = nil

    local behaviour = self.GameObject:AddComponent(typeof(CS.XLuaBehaviour))
    if self.Update then
        behaviour.LuaUpdate = function() self:Update() end
    end

    self.CurPageType = self:GetDefaultIndex() -- 在XUiPanelFightSetPc的OnShow设置
    self.PatternGroup:SelectIndex(XInputManager.GetJoystickType())
end

-- 接入点5的面板侧出口: 供 XSetNode 格线 SetData 经 Parent 反查(空花格线原走 XSetConfigs 全表)
function XUiMainLineBWSetPanelFightPC:GetMainLineDefaultKeyMapTable(mappingId)
    return GetMainLineDefaultKeyMapTableProvider(mappingId)
end

function XUiMainLineBWSetPanelFightPC:OnEnable(...)
    self._Control:RefreshSpecialScreenOff(self.SafeAreaContentPane)
    self.BtnTabGroup:SelectIndex(self.CurPageType)
    self:PlayAnimation("QieHuanEnable")
end

function XUiMainLineBWSetPanelFightPC:OnDisable(...)
    self:RefreshKeyboardItem(false)
    self:RefreshJoystickItem(false)
end

function XUiMainLineBWSetPanelFightPC:OnDestroy()
    XEventManager.RemoveEventListener(XEventId.EVENT_JOYSTICK_TYPE_CHANGED, self.OnJoystickTypeChanged, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_JOYSTICK_ACTIVE_CHANGED, self.OnJoystickActiveChanged, self)
end

function XUiMainLineBWSetPanelFightPC:Update()
    -- 改键编辑态提示(旧链路 StartEditKey 的轮询刷新)已随接入点2屏蔽; CurSelectBtn 不会被赋值, 分支空转
    if self.CurSelectBtn and self.CurSelectKey and XInputManager.GetCurEditKeyNum() > 0 then
        local curKeySetType = self:GetCurKeySetType()
        if curKeySetType == CS.InputDeviceType.Keyboard then
            self.TxtInput.text = XInputManager.GetCurEditKeyString() .. CS.XTextManager.GetText("SetInputFirstKey")
            self.PanelJoypadKeyIcon.gameObject:SetActiveEx(false)
        else
            self.TxtInput.text = ""
            local mainKeyIcon = XInputManager.GetCurEditKeyIcon(CS.KeyPos.MainKey, curKeySetType)
            local subKeyIcon = XInputManager.GetCurEditKeyIcon(CS.KeyPos.SubKey, curKeySetType)
            if not string.IsNilOrEmpty(mainKeyIcon) then
                self.JoypadIcon1:SetSprite(mainKeyIcon)
            end
            
            local subKeyIsNil = string.IsNilOrEmpty(subKeyIcon)
            if not subKeyIsNil then
                self.JoypadIcon2:SetSprite(subKeyIcon)
            end
            self.JoypadIcon2.gameObject:SetActiveEx(not subKeyIsNil)
            self.TxtAdd.gameObject:SetActiveEx(not subKeyIsNil)

            self.PanelJoypadKeyIcon.gameObject:SetActiveEx(true)
        end
    end
end

function XUiMainLineBWSetPanelFightPC:OnJoystickTypeChanged()
    self.PatternGroup:SelectIndex(XInputManager.GetJoystickType())
    self:OnPatternGroupClick()
end

function XUiMainLineBWSetPanelFightPC:OnJoystickActiveChanged()
    self:RefreshJoystickPanel()
    self:OnBtnCloseInputClick()
end

--region 按键回调

function XUiMainLineBWSetPanelFightPC:OnTabClick(index)
    if self.CurPageType ~= index then
        self:PlayAnimation("QieHuan")
    end
    self.CurPageType = index
    self:UpdateKeySetType()
    self:UpdatePanel()
end

function XUiMainLineBWSetPanelFightPC:OnPatternGroupClick(index)
    self:UpdateKeySetType()
    if self.BtnTabGroup.CurSelectId ~= self.PageType.GameController then return end
    self:InitControllerPanel()
end

function XUiMainLineBWSetPanelFightPC:OnBtnCloseInputClick()
    -- EndEdit 属空花键位编辑态(接入点2屏蔽后不会进入), 调用是无害幂等的清态兜底
    XInputManager.EndEdit()
    self:ShowSetKeyTip(false)
end

function XUiMainLineBWSetPanelFightPC:OnTogEnableJoystickClick(value)
    if value ~= nil then
        self:SetEnableInputJoystick(value == 1)
    else
        self:SetEnableInputJoystick(self.TogEnableJoystick:GetToggleState() == XUiButtonState.Select)
    end

    if XInputManager.EnableInputJoystick and not XDataCenter.UiPcManager.IsPc() then
        self:SetEnableInputKeyboard(false)
    end

    self:InitControllerPanel()
    self:RefreshJoystickPanel()
end

function XUiMainLineBWSetPanelFightPC:OnTogEnableKeyboardClick(value)
    if value ~= nil then
        self:SetEnableInputKeyboard(value)
    else
        self:SetEnableInputKeyboard(self.TogEnableKeyboard:GetToggleState())
    end

    if XInputManager.EnableInputKeyboard and not XDataCenter.UiPcManager.IsPc() then
        self:SetEnableInputJoystick(false)
    end

    self:InitKeyboardPanel()
    self:RefreshKeyboardPanel()
end

function XUiMainLineBWSetPanelFightPC:OnToggleSelect(index)
    if index == self._SelectIndex then return end
    self._SelectIndex = index
    if self._isSwichGroupInit then return end
    -- self._IsDirtyPc = true

    -- local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
    -- if CS.XInputManager.SetDefaultMainButton(self._lastJoystickType, not isDefault) then
    --     local curKeySetType = self:GetCurKeySetType()
    --     self:RefreshGridList(curKeySetType)
    -- end
end

function XUiMainLineBWSetPanelFightPC:_RegisterButtonClicks()
    self.BtnTabGroup:Init({ self.BtnTabGameController, self.BtnTabKeyboard }, function(index)
        self:OnTabClick(index)
    end)
    self.PatternGroup:Init({ self.BtnXbox, self.BtnPS4 }, function(index)
        self:OnPatternGroupClick(index)
    end)

    self.TogEnableJoystick:AddEventListener(handler(self, self.OnTogEnableJoystickClick))
    self.TogEnableKeyboard:AddEventListener(handler(self, self.OnTogEnableKeyboardClick))
    self.BtnCloseInput:AddEventListener(handler(self, self.OnBtnCloseInputClick))
    self.BtnCloseInput:SetBarrierType(XUiRespondBarrierType.Mouse2)
end

--endregion

--region 界面设置

function XUiMainLineBWSetPanelFightPC:GetDefaultIndex()
    return self.PageType.Keyboard
end

function XUiMainLineBWSetPanelFightPC:GetCurKeySetType()
    return self._CurKeySetType or CS.InputDeviceType.Xbox --默认会显示xbox
end

function XUiMainLineBWSetPanelFightPC:IsShowInputMapId(inputMapId)
    -- 空花 ShowInputMaps 白名单已随数据源换 EnhancedInput 移除, 行可见性由接入点1返回的行集直接决定
    return true
end

function XUiMainLineBWSetPanelFightPC:GetInputMapId()
    return ToInt32(CS.XInputMapId.Fight) -- CS.XInputMapId.SkyGarden
end

function XUiMainLineBWSetPanelFightPC:GetCursorMoveSensitivity()
    return XJoystickCursorHelper.CursorMoveSensitivity
end

function XUiMainLineBWSetPanelFightPC:SetCursorMoveSensitivity(value)
    XJoystickCursorHelper.PreSetCursorMoveSensitivity(value)
end

function XUiMainLineBWSetPanelFightPC:GetCameraMoveSensitivity(viewType)
    viewType = viewType or CS.CameraViewType.ThirdPerson
    local value = XInputManager.GetCameraMoveSensitivity(self:GetCurKeySetType(), viewType)
    return math.max(0, value - 1)
end

function XUiMainLineBWSetPanelFightPC:SetCameraMoveSensitivity(value, viewType)
    value = value + 1
    viewType = viewType or CS.CameraViewType.ThirdPerson
    XInputManager.SetCameraMoveSensitivity(self:GetCurKeySetType(), value, viewType)
end

function XUiMainLineBWSetPanelFightPC:ShowSetKeyTip(show)
    XDataCenter.UiPcManager.SetEditingKeyState(show)
    self.PanelSetKeyTip.gameObject:SetActiveEx(show)
end

function XUiMainLineBWSetPanelFightPC:SetEnableInputJoystick(value)
    XInputManager.SetEnableInputJoystick(value)
    self.TogEnableJoystick:SetButtonState(XInputManager.EnableInputJoystick and XUiButtonState.Select or XUiButtonState.Normal)
end

function XUiMainLineBWSetPanelFightPC:SetEnableInputKeyboard(value)
    XInputManager.SetEnableInputKeyboard(value)
    self.TogEnableKeyboard:SetButtonState(XInputManager.EnableInputKeyboard and XUiButtonState.Select or XUiButtonState.Normal)
end


function XUiMainLineBWSetPanelFightPC:RefreshGridList(curKeySetType, blockTip)
    if not curKeySetType then return end

    local gridList
    if curKeySetType == CS.InputDeviceType.Xbox or curKeySetType == CS.InputDeviceType.Ps then
        gridList = self.CtrlKeyItemList
    elseif curKeySetType == CS.InputDeviceType.Keyboard then
        gridList = self._KeyboardGridList
    end
    if gridList then
        for _, v in pairs(gridList) do
            if v.SetKeySetType then
                v:SetKeySetType(self:GetCurKeySetType())
            end
            if v.Refresh then
                v:Refresh(nil, nil, true)
            end
        end
    end

    if blockTip then return end
    XUiManager.TipSuccess(XUiHelper.GetText("SetJoyStickSuccess"))
end

function XUiMainLineBWSetPanelFightPC:CheckDataIsChange()
    if self._CurKeySetTypeInt and self._CurKeySetTypeInt ~= XInputManager.GetJoystickType() then
        return true
    end

    if self.PanelBtnGroup then
        local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
        local defaultIndex = isDefault and 1 or 2
        if defaultIndex ~= self._SelectIndex then
            return true
        end
    end
    -- 键位改动检测走接入点4(EnhancedInput); 相机灵敏度仍是共享设置(空花/主线共用 XInputManager 层)
    return CheckKeyMappingChangedProvider() or XInputManager.IsCameraMoveSensitivitiesChange()
end

function XUiMainLineBWSetPanelFightPC:SaveChange()
    if self.PanelBtnGroup then
        local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
        local defaultIndex = isDefault and 1 or 2
        if defaultIndex ~= self._SelectIndex and CS.XInputManager.SetDefaultMainButton(self._lastJoystickType, not isDefault) then
            self:RefreshGridList(self:GetCurKeySetType())
        end
    end
    if self._CurKeySetTypeInt then
        XInputManager.SetJoystickType(self._CurKeySetTypeInt)
    end
    XInputManager.SaveChange()
end

function XUiMainLineBWSetPanelFightPC:CancelChange()
    if self.PanelBtnGroup then
        local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
        local defaultIndex = isDefault and 1 or 2
        self.PanelBtnGroup:SelectIndex(defaultIndex)
    end
    self.PatternGroup:SelectIndex(XInputManager.GetJoystickType())
    self._CurKeySetTypeInt = XInputManager.GetJoystickType()
    -- 键位回滚走接入点3语义(取消未保存的 EnhancedInput 改键), 不再回滚空花 PlayerKeyMappingsNew3
end

function XUiMainLineBWSetPanelFightPC:ResetToDefaultTips(callFunc)
    local dialogData = XMVCA.XBigWorldCommon:GetPopupConfirmData()
    dialogData:InitInfo(nil, XUiHelper.GetText("DefaultKeyCodesTip"))
    dialogData:InitSureClick(nil, callFunc, true):InitToggleActive(false)
    XMVCA.XBigWorldUI:OpenConfirmPopup(dialogData)
end

function XUiMainLineBWSetPanelFightPC:GetInputMapIdEnum(inputMapId)
    return CS.XInputMapId.__CastFrom(inputMapId)
end

function XUiMainLineBWSetPanelFightPC:ResetToDefault()
    if self.CurPageType == self.PageType.GameController then
        self:ResetToDefaultTips(function()
            local curKeySetType = self:GetCurKeySetType()
            -- 键位恢复默认走接入点3(EnhancedInput), 不再重置空花 DefaultKeyMap 键位
            ResetToDefaultProvider(nil, curKeySetType)
            XInputManager.DefaultCameraMoveSensitivitySetting(curKeySetType, CS.CameraViewType.ThirdPerson)
            XInputManager.DefaultCameraMoveSensitivitySetting(curKeySetType, CS.CameraViewType.FirstPerson)
            XJoystickCursorHelper.SetDefaultSensitivity()
            if self.PanelBtnGroup then
                local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
                local defaultIndex = isDefault and 1 or 2
                self.PanelBtnGroup:SelectIndex(defaultIndex)
            end
            self.PatternGroup:SelectIndex(XInputManager.GetJoystickType())
            self:InitControllerPanel(true)
        end)
    elseif self.CurPageType == self.PageType.Keyboard then
        self:ResetToDefaultTips(function()
            -- 键位恢复默认走接入点3(EnhancedInput), 不再重置空花 DefaultKeyMap 键位
            ResetToDefaultProvider(nil, CS.InputDeviceType.Keyboard)
            XInputManager.DefaultCameraMoveSensitivitySetting(CS.InputDeviceType.Keyboard, CS.CameraViewType.ThirdPerson)
            XInputManager.DefaultCameraMoveSensitivitySetting(CS.InputDeviceType.Keyboard, CS.CameraViewType.FirstPerson)
            self:InitKeyboardPanel(true)
        end)
    end
end

function XUiMainLineBWSetPanelFightPC:EditKey(keyCode, targetItem, pressKeyIndex)
    if not pressKeyIndex then
        pressKeyIndex = XSetConfigs.PressKeyIndex.One
    end

    -- 改键走接入点2(EnhancedInput Rebind), 不再进空花 StartEditKey 编辑态
    RequestEditKeyProvider(keyCode, targetItem, pressKeyIndex)
end

function XUiMainLineBWSetPanelFightPC:_UpdatePanelBtnGroup(lastJoystickType)
    local defaultIndex
    if lastJoystickType then
        if lastJoystickType ~= self._lastJoystickType then
            self._lastJoystickType = lastJoystickType
            local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType)
            defaultIndex = isDefault and 1 or 2
        else
            defaultIndex = self._SelectIndex
        end
    else
        local isDefault = CS.XInputManager.IsDefaultMainButton(self._lastJoystickType or self:GetCurKeySetType())
        defaultIndex = isDefault and 1 or 2
    end
    self._isSwichGroupInit = true
    self.PanelBtnGroup:SelectIndex(defaultIndex)
    self._isSwichGroupInit = false
end

function XUiMainLineBWSetPanelFightPC:InitControllerPanel(resetTextOnly)
    self.CtrlKeyItemList = self.CtrlKeyItemList or {}
    -- 行列表走接入点1(EnhancedInput); 手柄行待 IMC 数据铺 Device 后自动出现
    local list = self.KeyMappingList

    for id, v in ipairs(list) do
        local grid = self.CtrlKeyItemList[id]
        if self:IsShowInputMapId(v.InputMapId) and self:IsSameKeySet(v.KeySetTypes) then
            if v.Type == XSetConfigs.ControllerSetItemType.SetButton then
                local defaultKeyMapTable = GetMainLineDefaultKeyMapTableProvider(v.DefaultKeyMapIds[1])
                if not defaultKeyMapTable then
                    goto CONTINUE
                end

                local keyCodeType = defaultKeyMapTable.KeyCodeType
                if keyCodeType == XSetConfigs.KeyCodeType.NotCustom or keyCodeType == XSetConfigs.KeyCodeType.NotCustomIgnoreCheck then
                    grid = grid or XUiMainLineBWNotCustomKeyItemHandle.New(CSUnityEngineObjectInstantiate(self.NotCustomKeyItemHandle, self.ControllerSetContent), self)
                else
                    grid = grid or XUiMainLineBWBtnKeyItem.New(CSUnityEngineObjectInstantiate(self.BtnKeyItem, self.ControllerSetContent), self)
                end

                grid:SetKeySetType(self:GetCurKeySetType())
                grid:Refresh(v, handler(self, self.EditKey), resetTextOnly, v.InputMapId, defaultKeyMapTable.OperationType)
            elseif v.Type == XSetConfigs.ControllerSetItemType.Section then
                grid = grid or CSUnityEngineObjectInstantiate(self.TxtSection, self.ControllerSetContent)
                local txtTitle = grid:Find("TxtTitle"):GetComponent("Text")
                txtTitle.text = v.Title
            elseif v.Type == XSetConfigs.ControllerSetItemType.Slider then
                if not grid then
                    if v.InputMapId == 1 or v.InputMapId == 11 then
                        local ui = CSUnityEngineObjectInstantiate(self.GridSlider, self.ControllerSetContent)
                        grid = XUiMainLineBWCameraSensitivitySliderItem.New(ui, self, v)
                    elseif v.InputMapId == 4 then
                        local ui = CSUnityEngineObjectInstantiate(self.VirtualCursorPC, self.ControllerSetContent)
                        grid = XUiMainLineBWCursorSliderItem.New(ui, self, v)
                    end
                end
                grid:Update(v)
            elseif v.Type == XSetConfigs.ControllerSetItemType.DoubleToggle then
                local isNotClone = not grid
                if isNotClone then
                    grid = XUiHelper.Instantiate(self.XboxBtnGroup, self.ControllerSetContent)
                end
                local gridTypeTr = grid:Find("GroupType")
                self.PanelBtnGroup = gridTypeTr:GetComponent("XUiButtonGroup")

                local button1 = gridTypeTr:Find("PanelBtn1/TogType1"):GetComponent("XUiButton")
                local button2 = gridTypeTr:Find("PanelBtn2/TogType2"):GetComponent("XUiButton")
                self.PanelBtnGroup:InitBtns({button1, button2}, handler(self, self.OnToggleSelect))

                local lastJoystickType = self:GetCurKeySetType()
                self:_UpdatePanelBtnGroup(lastJoystickType)
                local isDefaultUi = self._SelectIndex == 1

                local image1a = gridTypeTr:Find("PanelBtn1/TogType1/ImgA"):GetComponent("Image")
                local image1b = gridTypeTr:Find("PanelBtn1/TogType1/ImgB"):GetComponent("Image")
                local image2a = gridTypeTr:Find("PanelBtn2/TogType2/ImgA"):GetComponent("Image")
                local image2b = gridTypeTr:Find("PanelBtn2/TogType2/ImgB"):GetComponent("Image")
                
                local defaultKeyMapTable1 = XSetConfigs.GetDefaultKeyMapTable(v.DefaultKeyMapIds[isDefaultUi and 1 or 2])
                local defaultKeyMapTable2 = XSetConfigs.GetDefaultKeyMapTable(v.DefaultKeyMapIds[isDefaultUi and 2 or 1])
                local operationTypeInt1 = XInputManager.XOperationType.__CastFrom(defaultKeyMapTable1.OperationType)
                local operationTypeInt2 = XInputManager.XOperationType.__CastFrom(defaultKeyMapTable2.OperationType)
                local curInputMapIdInt1 = CS.XInputMapId.__CastFrom(defaultKeyMapTable1.InputMapId)
                local curInputMapIdInt2 = CS.XInputMapId.__CastFrom(defaultKeyMapTable2.InputMapId)
                local icons1 = XInputManager.GetKeyCodeIcon(lastJoystickType, curInputMapIdInt1, defaultKeyMapTable1.OperationKey, CS.PressKeyIndex.One, operationTypeInt1)
                if icons1 and icons1.Count ~= 0 then
                    image1a:SetSprite(icons1[0])
                    image2b:SetSprite(icons1[0])
                end
                local icons2 = XInputManager.GetKeyCodeIcon(lastJoystickType, curInputMapIdInt2, defaultKeyMapTable2.OperationKey, CS.PressKeyIndex.One, operationTypeInt2)
                if icons2 and icons2.Count ~= 0 then
                    image1b:SetSprite(icons2[0])
                    image2a:SetSprite(icons2[0])
                end
            end

            self.CtrlKeyItemList[id] = grid
            
            :: CONTINUE ::
        end
    end
    self.BtnKeyItem.gameObject:SetActiveEx(false)
end

function XUiMainLineBWSetPanelFightPC:InitKeyboardPanel(resetTextOnly)
    self._KeyboardGridList = self._KeyboardGridList or {}
    -- 行列表走接入点1(EnhancedInput); DefaultKeyMap 描述由行内 _Mapping 直接供给
    local list = self.KeyMappingList

    for id, item in ipairs(list) do
        local grid = self._KeyboardGridList[id]
        if self:IsShowInputMapId(item.InputMapId) and self:IsSameKeySet(item.KeySetTypes) then
            if item.Type == XSetConfigs.ControllerSetItemType.SetButton then
                local mapping = item._Mapping
                if not mapping then
                    goto CONTINUE
                end
                -- 主线行键位显示走接入点5构造的描述表(改键覆盖经 KeyRebinder 解析后的当前键)
                local defaultKeyMapTable = GetMainLineDefaultKeyMapTableProvider(item.DefaultKeyMapIds[1])
                if not defaultKeyMapTable then
                    goto CONTINUE
                end

                local keyCodeType = defaultKeyMapTable.KeyCodeType
                if keyCodeType == XSetConfigs.KeyCodeType.NotCustom or keyCodeType == XSetConfigs.KeyCodeType.NotCustomIgnoreCheck then
                    grid = grid or XUiMainLineBWNotCustomKeyItem.New(CSUnityEngineObjectInstantiate(self.NotCustomKeyItem, self.KeyboardSetContent), self)
                elseif keyCodeType == XSetConfigs.KeyCodeType.OneKeyCustom or
                        keyCodeType == XSetConfigs.KeyCodeType.KeyMouseCustom or
                        keyCodeType == XSetConfigs.KeyCodeType.SingleKey or
                        keyCodeType == XSetConfigs.KeyCodeType.Default
                then
                    grid = grid or XUiMainLineBWOneKeyCustomKeyItem.New(CSUnityEngineObjectInstantiate(self.OneKeyCustomKeyItem, self.KeyboardSetContent), self)
                end

                grid:SetKeySetType(CS.InputDeviceType.Keyboard)
                grid:Refresh(item, handler(self, self.EditKey), resetTextOnly, item.InputMapId, defaultKeyMapTable.OperationType)
            elseif item.Type == XSetConfigs.ControllerSetItemType.Section then
                grid = grid or CSUnityEngineObjectInstantiate(self.TxtSection, self.KeyboardSetContent)
                local txtTitle = grid:Find("TxtTitle"):GetComponent("Text")
                txtTitle.text = item.Title
            elseif item.Type == XSetConfigs.ControllerSetItemType.Slider then
                if not grid then
                    local ui = XUiHelper.Instantiate(self.GridSliderPC, self.KeyboardSetContent)
                    grid = XUiMainLineBWCameraSensitivitySliderItem.New(ui, self, item)
                end
                grid:Update(item)
            end

            self._KeyboardGridList[id] = grid
        end
        
        :: CONTINUE ::
    end
    self.BtnKeyItem.gameObject:SetActiveEx(false)
    self.KeyboardPanelInit = true
end

function XUiMainLineBWSetPanelFightPC:ShowBtnDefault(enable)
    self.Parent.BtnDefault.gameObject:SetActive(enable)
end

function XUiMainLineBWSetPanelFightPC:ShowBtnSave(enable)
    self.Parent.BtnSave.gameObject:SetActive(enable)
end

function XUiMainLineBWSetPanelFightPC:RefreshJoystickPanel()
    self:UpdatePanelGrid()

    local enable = XInputManager.EnableInputJoystick
    self.TogEnableJoystick:SetButtonState(XInputManager.EnableInputJoystick and XUiButtonState.Select or XUiButtonState.Normal)
    self:ShowBtnSave(enable)
    self:ShowBtnDefault(enable)
    
    local isPc = XDataCenter.UiPcManager.IsPc()
    if enable then
        if not isPc then
            self:SetEnableInputKeyboard(false)
        end
    else
        if isPc then  -- pc时,手柄被禁用了则要立即开启键盘
            self:SetEnableInputKeyboard(true)
        end
    end
    self.PanelJoystickSet.gameObject:SetActiveEx(enable)
    self.TipDisableJoyStick.gameObject:SetActiveEx(not enable)
    
    self:RefreshJoystickItem(self.CurPageType == self.PageType.GameController and self.TogEnableJoystick:GetToggleState())
end

function XUiMainLineBWSetPanelFightPC:RefreshKeyboardPanel()
    self:UpdatePanelGrid()

    local enable = XInputManager.EnableInputKeyboard
    self.TogEnableKeyboard:SetButtonState(enable and XUiButtonState.Select or XUiButtonState.Normal)
    self:ShowBtnSave(enable)
    self:ShowBtnDefault(enable)

    local isPc = XDataCenter.UiPcManager.IsPc()
    if enable then
        if not isPc then
            self:SetEnableInputJoystick(false)
        end
    -- else
    --     if isPc then  -- pc时,键盘被禁用了则要立即开启手柄 maybe
    --         self:SetEnableInputJoystick(true)
    --     end
    end
    self.PanelKeyboardSet.gameObject:SetActiveEx(enable)
    self.TipDisableKeyboard.gameObject:SetActiveEx(not enable)

    self:RefreshKeyboardItem(self.CurPageType == self.PageType.Keyboard and self.TogEnableKeyboard:GetToggleState())
end

function XUiMainLineBWSetPanelFightPC:UpdatePanelGrid()
    local isKeyboard = self.CurPageType == self.PageType.Keyboard
    self.PanelKeyboard.gameObject:SetActiveEx(isKeyboard)

    local isGameController = self.CurPageType == self.PageType.GameController
    self.PanelGameController.gameObject:SetActiveEx(isGameController)
end

function XUiMainLineBWSetPanelFightPC:UpdatePanel()
    if self.CurPageType == self.PageType.GameController then
        local enableInputJoystick = XInputManager.EnableInputJoystick
        self:ShowBtnSave(enableInputJoystick)
        self:ShowBtnDefault(enableInputJoystick)
        self:InitControllerPanel()
        self:RefreshJoystickPanel()
    elseif self.CurPageType == self.PageType.Keyboard then
        local enableInputKeyboard = XInputManager.EnableInputKeyboard
        self:ShowBtnSave(enableInputKeyboard)
        self:ShowBtnDefault(enableInputKeyboard)
        self:InitKeyboardPanel()
        self:RefreshKeyboardPanel()
    end
end

function XUiMainLineBWSetPanelFightPC:UpdateKeySetType()
    if self.BtnTabGroup.CurSelectId == self.PageType.Keyboard then
        self._CurKeySetType = CS.InputDeviceType.Keyboard
        self._CurKeySetTypeInt = nil
        return
    end
    if self.BtnTabGroup.CurSelectId == self.PageType.GameController then
        if self.PatternGroup.CurSelectId == 1 then
            self._CurKeySetType = CS.InputDeviceType.Xbox
            self._CurKeySetTypeInt = 1
            return
        end
        if self.PatternGroup.CurSelectId == 2 then
            self._CurKeySetType = CS.InputDeviceType.Ps
            self._CurKeySetTypeInt = 2
            return
        end
    end
end

function XUiMainLineBWSetPanelFightPC:IsSameKeySet(keySetTypes)
    if XTool.IsTableEmpty(keySetTypes) then
        return true
    end

    local curKeySetType = ToInt32(self:GetCurKeySetType())
    for _, keySetType in ipairs(keySetTypes) do
        if curKeySetType == keySetType then
            return true
        end
    end
    return false
end

function XUiMainLineBWSetPanelFightPC:SetGridActive(grid, enable)
    if not grid then return end

    if grid.GameObject then
        if enable then
            grid:Open()
        else
            grid:Close()
        end
    elseif grid.gameObject then
        grid.gameObject:SetActiveEx(enable)
    end
end

function XUiMainLineBWSetPanelFightPC:RefreshKeyboardItem(enable)
    if self._KeyboardGridList then
        for i, grid in pairs(self._KeyboardGridList) do
            local list = self.KeyMappingList
            local item = list[i]
            if item then
                local isActive = self:IsShowInputMapId(item.InputMapId) and self:IsSameKeySet(item.KeySetTypes)
                self:SetGridActive(grid, enable and isActive)
            end
        end
    end
end

function XUiMainLineBWSetPanelFightPC:RefreshJoystickItem(enable)
    if self.CtrlKeyItemList then
        for i, grid in pairs(self.CtrlKeyItemList) do
            local list = self.KeyMappingList
            local item = list[i]
            if item then
                local isActive = self:IsShowInputMapId(item.InputMapId) and self:IsSameKeySet(item.KeySetTypes)
                self:SetGridActive(grid, enable and isActive)
            end
        end
    end
end

--endregion

return XUiMainLineBWSetPanelFightPC
