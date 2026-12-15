local XUiMainLineBWBtnKeyItem = XClass(XUiNode, "XUiMainLineBWBtnKeyItem")

local XCSInputManager = CS.XInputManager

function XUiMainLineBWBtnKeyItem:OnStart()
    self._KeySetType = self._KeySetType or false

    if self.BtnClear then
        XUiHelper.RegisterClickEvent(self, self.BtnClear, self.OnBtnClearClick)
        self.BtnClear.gameObject:SetActiveEx(true)
    end
end

function XUiMainLineBWBtnKeyItem:OnBtnClearClick()
    if not self.DefaultKeyMapTable then
        return
    end
    -- 清除改键走主线按键接口(EnhancedInput ClearRebind); 接入点未实装前不碰空花 PlayerKeyMappingsNew3
    -- XCSInputManager.InputMapper:ClearKeySetting(...) -- 旧链路, 屏蔽
    self:Refresh()
end

function XUiMainLineBWBtnKeyItem:SetKeySetType(keySetType)
    self._KeySetType = keySetType
end

function XUiMainLineBWBtnKeyItem:IsKeyboard()
    return self._KeySetType == CS.InputDeviceType.Keyboard
end

function XUiMainLineBWBtnKeyItem:SetData(data, cb, curInputMapId, curOperationType)
    if data and not self.Data then
        self.Data = data    --主线行(EnhancedInput): _Mapping 直挂行上
        self.Cb = cb
        -- 主线默认键描述表来自面板接入点5供给(行内 _Mapping 构造), 不再读空花 XSetConfigs.GetDefaultKeyMapTable
        self.DefaultKeyMapTable = self.Parent and self.Parent.GetMainLineDefaultKeyMapTable and self.Parent:GetMainLineDefaultKeyMapTable(data.DefaultKeyMapIds and data.DefaultKeyMapIds[1]) or nil
    end
    self.CurInputMapId = curInputMapId or self.CurInputMapId
    self.CurOperationType = curOperationType or self.CurOperationType
end

function XUiMainLineBWBtnKeyItem:Refresh(data, cb, resetTextOnly, curInputMapId, curOperationType)
    self:SetData(data, cb, curInputMapId, curOperationType)
    
    local isKeyboard = self:IsKeyboard()
    local operationKey = self.DefaultKeyMapTable and self.DefaultKeyMapTable.OperationKey
    local keyCodeType = self.DefaultKeyMapTable and self.DefaultKeyMapTable.KeyCodeType

    self.TxtTitle.text = self.Data.Title
    if operationKey and self._KeySetType then
        local curInputMapIdEnum = CS.XInputMapId.__CastFrom(self.CurInputMapId)
        local curOperationTypeEnum = XCSInputManager.XOperationType.__CastFrom(self.CurOperationType)
        local name = keyCodeType == XSetConfigs.KeyCodeType.NotCustomIgnoreCheck and self.DefaultKeyMapTable.KeyboardKeyCode or XCSInputManager.GetKeyCodeString(self._KeySetType, curInputMapIdEnum, operationKey, curOperationTypeEnum)
        self.BtnKeyItem:SetName(name)

        if isKeyboard then
            self.GroupRecommend.gameObject:SetActiveEx(false)
            if XDataCenter.UiPcManager.IsPc() then
                self.Icon1.gameObject:SetActiveEx(false)
                self.Icon2.gameObject:SetActiveEx(false)
            end
        else
            local icons = keyCodeType == XSetConfigs.KeyCodeType.NotCustomIgnoreCheck and XCSInputManager.GetKeyCodeIcon(self._KeySetType, self.DefaultKeyMapTable.Id)
                    or XCSInputManager.GetKeyCodeIcon(self._KeySetType, curInputMapIdEnum, operationKey, CS.PressKeyIndex.End, curOperationTypeEnum)
            if icons and icons.Count ~= 0 then
                self.Icon1:SetSprite(icons[0])
                self.Icon1.gameObject:SetActiveEx(true)
                if icons.Count > 1 then
                    self.Icon2:SetSprite(icons[1])
                    self.Icon2.gameObject:SetActiveEx(true)
                    self.BtnKeyItem:SetName("+")
                    self.TxtKeyName.gameObject:SetActiveEx(true)
                else
                    self.TxtKeyName.gameObject:SetActiveEx(false)
                    self.Icon2.gameObject:SetActiveEx(false)
                end
            else
                self.Icon1.gameObject:SetActiveEx(false)
                self.Icon2.gameObject:SetActiveEx(false)
                self.TxtKeyName.gameObject:SetActiveEx(false)
            end
        end
        
        local isCustom = XCSInputManager.IsCustomKey(operationKey, 0, self._KeySetType, self.CurInputMapId)
        self.BtnKeyItem.enabled = isCustom
        self.BtnKeyItem:AddEventListener(function()
            self.Cb(operationKey, self)
        end)
        if (resetTextOnly == true) and not XDataCenter.UiPcManager.IsPc() then
            return
        end

        self:SetRecommendText(operationKey)
    else
        self.GroupRecommend.gameObject:SetActiveEx(false)
        self.BtnKeyItem.enabled = false
        self.TxtKeyName.text = ""
    end
end

function XUiMainLineBWBtnKeyItem:SetRecommendText(operationKey)
    local recommendKey = XCSInputManager.GetRecommendKeyIcoPath(self._KeySetType, operationKey)
    if not recommendKey.Count or recommendKey.Count == 0 then
        self.GroupRecommend.gameObject:SetActiveEx(false)
        self.ImgGamePad1.gameObject:SetActiveEx(false)
        self.TxtPlus.gameObject:SetActiveEx(false)
        self.ImgGamePad2.gameObject:SetActiveEx(false)
        return
    end

    if recommendKey.Count == 1 then
        self.Parent:SetUiSprite(self.ImgGamePad1, recommendKey[0])
        self.ImgGamePad1.gameObject:SetActiveEx(true)
        self.TxtPlus.gameObject:SetActiveEx(false)
        self.ImgGamePad2.gameObject:SetActiveEx(false)
    elseif recommendKey.Count == 2 then
        self.ImgGamePad1.gameObject:SetActiveEx(true)
        self.TxtPlus.gameObject:SetActiveEx(true)
        self.ImgGamePad2.gameObject:SetActiveEx(true)
        self.Parent:SetUiSprite(self.ImgGamePad1, recommendKey[0])
        self.Parent:SetUiSprite(self.ImgGamePad2, recommendKey[1])
    end
    self.GroupRecommend.gameObject:SetActiveEx(true)
end

function XUiMainLineBWBtnKeyItem:GetCurOperationType()
    return self.CurOperationType
end

function XUiMainLineBWBtnKeyItem:GetCurInputMapId()
    return self.CurInputMapId
end

function XUiMainLineBWBtnKeyItem:GetDataId()
    return self.Data and self.Data.Id
end

return XUiMainLineBWBtnKeyItem