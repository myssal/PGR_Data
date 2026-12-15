---
---@class XUiCommonQuickWear: XLuaUi
---@field protected _Control
local XUiCommonQuickWear = XLuaUiManager.Register(XLuaUi, "UiCommonQuickWear")

function XUiCommonQuickWear:OnAwake()
    XUiHelper.RegisterClickEvent(self, self.BtnClose, self.OnBtnCloseClick)
    XUiHelper.RegisterClickEvent(self, self.BtnWear, self.OnBtnWearClick)
end

function XUiCommonQuickWear:OnStart(templateId, callBack, title, btnWearName)
    self._CallBack = callBack
    self._TemplateId = templateId
    self.BtnWear.gameObject:SetActiveEx(false)

    ---@type XUiGridCommon
    local grid = XUiHelper.XUiGridCommon(self, self.GridFashion)
    grid:Refresh({ TemplateId = self._TemplateId })

    self._IsHead = XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self._TemplateId)

    -- 低内存设备动态头像/动态头像框会退化为静态展示, 进入快捷穿戴时提示; 普通头像/头像框不提示
    if self._IsHead and XHardwareManager.GetIsLowMemoryDevice()
            and XMVCA.XHeadPortrait:CheckHeadPortraitIsSpineDynamic(self._TemplateId) then
        local headPortraitCfg = XDataCenter.HeadPortraitManager.GetHeadPortraitInfoById(self._TemplateId)
        local textKey = "DynamicHeadLowMemoryTips"
        if headPortraitCfg.Type == XHeadPortraitConfigs.HeadType.HeadFrame then
            textKey = "DynamicHeadFrameLowMemoryTips"
        end
        XUiManager.TipText(textKey, XUiManager.UiTipType.Tip)
    end

    self.TxtDesc.text = title or grid.GoodsShowParams.Name

    if self._IsHead then
        self.BtnWear.gameObject:SetActiveEx(true)
    end

    if not string.IsNilOrEmpty(btnWearName) then
        self.BtnWear:SetNameByGroup(0, btnWearName)
    end
end

function XUiCommonQuickWear:OnBtnCloseClick()
    self:Close()
    if self._CallBack then
        self._CallBack()
    end
end

function XUiCommonQuickWear:OnBtnWearClick()
    if self._IsDone or self._IsLock then
        return
    end

    self.BtnWear:SetDisable(true)

    if XDataCenter.HeadPortraitManager.IsHeadPortraitValid(self._TemplateId) then
        -- 判断是不是动态的
        if XMVCA.XHeadPortrait:CheckHeadPortraitIsSpineDynamic(self._TemplateId) then
            -- 7.0玩家头像不考虑空设置、战斗设置，后续再重新开出来
            local tempLockSet = false
            -- 判断是不是没开动态(7.0只针对空花设置)
            if tempLockSet and not XMVCA.XHeadPortrait:GetSkyGardenDynamicEnableLocal() then
                XUiManager.DialogTip(
                        CS.XTextManager.GetText("TipTitle"), 
                        CS.XTextManager.GetText("DynamicPortraitOffTips"), 
                        XUiManager.DialogType.NormalAndNoBtnTanchuangClose, 
                        nil,
                        function()
                            self:_WearHeadPortraitOrFrame()
                        end,
                        {
                            sureText = CS.XTextManager.GetText("DynamicPortraitOffBtnEquip"),
                            closeText = CS.XTextManager.GetText("DynamicPortraitOffBtnSetting"),
                        },
                        function()
                            self:_WearHeadPortraitOrFrame()
                            XDataCenter.SetManager.OpenOtherSetUi()
                        end)
            else
                self:_WearHeadPortraitOrFrame()
            end
        else
            self:_WearHeadPortraitOrFrame()
        end
    end
    
    self:Close()
end

function XUiCommonQuickWear:_WearHeadPortraitOrFrame()
    local config = XDataCenter.HeadPortraitManager.GetHeadPortraitInfoById(self._TemplateId)
    if config.Type == 1 then
        -- 更换头像
        XDataCenter.HeadPortraitManager.ChangeHeadPortrait(self._TemplateId, function()
            XUiManager.TipText("UseDynamicPortraitSuccess")
            self._IsDone = true
            if self._CallBack then
                self._CallBack()
            end
        end)
    else
        -- 更换头像框
        XDataCenter.HeadPortraitManager.ChangeHeadFrame(self._TemplateId, function()
            XUiManager.TipText("UseDynamicPortraitSuccess")
            self._IsDone = true
            if self._CallBack then
                self._CallBack()
            end
        end)
    end
end

return XUiCommonQuickWear