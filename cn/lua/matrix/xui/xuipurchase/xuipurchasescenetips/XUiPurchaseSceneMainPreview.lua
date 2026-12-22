local XUiPurchaseSceneMainPreview = XLuaUiManager.Register(XLuaUi, "UiPurchaseSceneMainPreview")
local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")

local ShowCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideCD")
local HideDelayCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideDelay")
local PurchaseBuyPayCD = CS.XGame.ClientConfig:GetInt("PurchaseBuyPayCD") / 1000

--region 生命周期

function XUiPurchaseSceneMainPreview:OnAwake()
    self:AddClickListener()
end

function XUiPurchaseSceneMainPreview:OnStart(sceneId, openType, data, checkCb, finishCb, beforeBuyCb, uiTypes)
    self.SceneId = sceneId
    self.OpenType = openType
    self.CloseByHand = false
    self.Data = data
    self._IsMainUiSkinPreview = data.IsMainUiSkinPreview  -- 是否是直接通过UI皮肤点进来的
    self.CheckBuyFun = checkCb
    self.UpdateCb = finishCb
    self.BeforeBuyReqFun = beforeBuyCb
    self.UiTypeList = uiTypes
    self:AutoSetUi()
    
    self._ShopPurchaseOptionList = data.ShopPurchaseOptionList
    if self._ShopPurchaseOptionList then
        self:_InitShopBuy()
    else
        self.RawImageConsume:SetRawImage(XItemConfigs.GetItemIconById(self.Data.ConsumeId))
        -- 计算实际价格，与涂装逻辑一致
        local disCountValue = XDataCenter.PurchaseManager.GetLBDiscountValue(data)
        local finalCount = math.modf(data.ConvertSwitch * disCountValue)

        self.BtnBuy:SetNameByGroup(0, finalCount)
        self.BtnBuy2.gameObject:SetActiveEx(false)
    end
end

function XUiPurchaseSceneMainPreview:_InitShopBuy()
    local rawImageConsume2 = XUiHelper.TryGetComponent(self.BtnBuy2.transform, "RawImageConsume", "RawImage")
    self._BuyBtns = { self.BtnBuy, self.BtnBuy2 }
    self._RawImageConsumes = { self.RawImageConsume, rawImageConsume2 }
    local assetItemIds = {}
    for index, purchaseOption in ipairs(self._ShopPurchaseOptionList) do
        local btnBuy = self._BuyBtns[index]
        btnBuy.gameObject:SetActiveEx(true)
        btnBuy:SetButtonState(CS.UiButtonState.Normal)
        btnBuy:SetNameByGroup(0, purchaseOption.ItemCount)
        self._RawImageConsumes[index]:SetRawImage(XItemConfigs.GetItemIconById(purchaseOption.ConsumeId))
        assetItemIds[index] = purchaseOption.ConsumeId
    end
    self.BtnBuy2.gameObject:SetActiveEx(#self._ShopPurchaseOptionList > 1)

    local panelAsset = self.PanelAsset or XUiHelper.TryGetComponent(self.Transform, "SafeAreaContentPane/PanelAsset")
    self.AssetPanel = XUiPanelAsset.New(self, panelAsset, table.unpack(assetItemIds))
end

function XUiPurchaseSceneMainPreview:OnEnable()
    self:StartScheduleToHideUi(HideDelayCD)
    self:Refresh()
    self:RefreshHintText()
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_PREVIEW)
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE)

    self:AddEventListener()
    self:RefreshBuyButtonState()
end

function XUiPurchaseSceneMainPreview:OnDisable()
    self:StopScheduleToHideUi()
    self:RemoveEventListener()
end

function XUiPurchaseSceneMainPreview:OnDestroy()
    if not self.CloseByHand then
        self.CloseByHand = true
        self:_ClearThemePackPreview()
        XDataCenter.PhotographManager.ClearPreviewSceneId()
        if self.OpenType ~= XPhotographConfigs.PreviewOpenType.SceneSetting then
            XDataCenter.GuideManager.SetDisableGuide(false)
        end
    end
end
--endregion

--region 初始化
function XUiPurchaseSceneMainPreview:AutoSetUi()
    local tags = XPhotographConfigs.GetBackgroundTagById(self.SceneId)
    local sceneName = XPhotographConfigs.GetBackgroundNameById(self.SceneId)

    for i = 1, 2 do
        local name = "Function" .. i
        local txtName = "TxtFunction" .. i
        if not string.IsNilOrEmpty(tags[i])then
            self[name].gameObject:SetActiveEx(true)
            self[txtName].text = tags[i]
        else
            self[name].gameObject:SetActiveEx(false)
        end
    end

    self.SceneName.text = sceneName
    self.TogPreview.isOn = true
    self.Scene.gameObject:SetActiveEx(false)
    self.SceneText.gameObject:SetActiveEx(false)

    if self._IsMainUiSkinPreview then
        self.TogPreview.gameObject:SetActiveEx(false)
        if self.SwitchBtn then
            self.SwitchBtn.gameObject:SetActiveEx(false)
        end
        return
    end

    if self.SwitchBtn == nil then return end
    if not XTool.IsTableEmpty(XPhotographConfigs.GetBackgroundSwitchDescById(self.SceneId)) then
        local btn = require("XUi/XUiSceneTip/XUiSwitchBtn")
        local isFirst = XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId)
        -- 购买预览: 未拥有场景, 切档不落库(persist=false)
        self.BtnSwitch = btn.New(self.SwitchBtn, isFirst, self.SceneId, function ()
            self:OnBtnUiClick()
        end, false)
    else
        self.SwitchBtn.gameObject:SetActiveEx(false)
    end
    self.SceneText.gameObject:SetActiveEx(false)
end

function XUiPurchaseSceneMainPreview:AddClickListener()
    self:RegisterClickEvent(self.TogPreview, self.OnTogPreviewClick)
    self:RegisterClickEvent(self.BtnBack, self.Close)
    self:RegisterClickEvent(self.BtnUiAwake, self.OnBtnUiClick)
    self:RegisterClickEvent(self.BtnBuy, function() self:OnBuyBtnClick(1) end)
    self:RegisterClickEvent(self.BtnBuy2, function() self:OnBuyBtnClick(2) end)
end
--endregion

--region 界面刷新
function XUiPurchaseSceneMainPreview:Refresh()
    self.TogPreview.isOn = true
    local isFirst = XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId)
    if self.BtnSwitch then
        self.BtnSwitch:RefreshSelect(isFirst)
    end
    -- Todo 角色特效
end

function XUiPurchaseSceneMainPreview:RefreshBuyButtonState()
    self._PackageIsEmpty = false
    self._SceneIsHave = false

    if self._ShopPurchaseOptionList then
        return
    end

    -- 无礼包数据或全部购买时不可购买
    if not self.Data or (XTool.IsNumberValid(self.Data.BuyTimes) and self.Data.BuyTimes == self.Data.BuyLimitTimes) then
        self._PackageIsEmpty = true
        self.BtnBuy:SetButtonState(CS.UiButtonState.Disable)
        return
    end

    -- 该场景已拥有时不可重复购买
    if XDataCenter.PhotographManager.CheckSceneIsHaveById(self.SceneId) then
        self._SceneIsHave = true
        self.BtnBuy:SetButtonState(CS.UiButtonState.Disable)
        return
    end

    self.BtnBuy:SetButtonState(CS.UiButtonState.Normal)
end
--endregion

--region 事件回调
-- 唤醒Ui
function XUiPurchaseSceneMainPreview:OnBtnUiClick()
    if not self.InTimer then
        self:PlayUiShowAnim()
    else
        self:StartScheduleToHideUi(ShowCD)
    end
end

function XUiPurchaseSceneMainPreview:OnTogPreviewClick()
    if not self.InTimer then
        self:PlayUiShowAnim()
        self.TogPreview.isOn = true
    else
        -- 仅切回纯场景预览（非退出预览），保留主题包皮肤预览态避免再次打开开关丢失
        XDataCenter.PhotographManager.ClearPreviewSceneId()
        XLuaUiManager.Open("UiPurchaseSceneTip", self.SceneId,self.OpenType, self.Data, self.CheckBuyFun, self.UpdateCb, self.BeforeBuyReqFun, self.UiTypeList)
        XDataCenter.GuideManager.SetDisableGuide(false)
    end
end

function XUiPurchaseSceneMainPreview:OnBuyBtnClick(currencyIndex)
    -- 如果所属界面隐藏，则显示UI，不触发购买请求
    if not self.InTimer then
        self:PlayUiShowAnim()
        return
    end
    
    if self._ShopPurchaseOptionList then
        self:_BuyPurchaseRequest(currencyIndex)
        return
    elseif self._PackageIsEmpty then
        XUiManager.TipText("PurchaseLiSellOut")
    elseif self._SceneIsHave then
        XUiManager.TipText("PurchaseRewardAllHaveErrorTips")
    else
        local now = CS.UnityEngine.Time.realtimeSinceStartup
        if not self.LastBuyTime or (self.LastBuyTime and now - self.LastBuyTime > PurchaseBuyPayCD) then
            self.LastBuyTime = now
            if self.CheckBuyFun then
                -- 存在检测函数
                local result = self.CheckBuyFun(1, nil)
                if result == 1 then
                    if self.BeforeBuyReqFun then
                        -- 购买前执行函数
                        self.BeforeBuyReqFun(function()
                            self:_BuyPurchaseRequest()
                        end)
                        return
                    end
                    self:_BuyPurchaseRequest()
                elseif result ~= 3 then
                    self:CloseTips()
                end
            else
                self:_BuyPurchaseRequest()
            end
        end
    end
end
--endregion

--region 其他
function XUiPurchaseSceneMainPreview:StartScheduleToHideUi(time)
    self:StopScheduleToHideUi()
    XScheduleManagerPro.ScheduleAtTimestamp(self._OnHideUiTimer, self, XTime.GetServerNowTimestamp() + time)
    self.InTimer = true
end

function XUiPurchaseSceneMainPreview:_OnHideUiTimer()
    self:PlayAnimationWithMask("UiDisable")
    self.InTimer = false
end

function XUiPurchaseSceneMainPreview:StopScheduleToHideUi()
    XScheduleManagerPro.UnSchedule(self._OnHideUiTimer, self)
    self.InTimer = false
end

-- 播放Ui渐显动画
function XUiPurchaseSceneMainPreview:PlayUiShowAnim()
    self:PlayAnimationWithMask("UiEnable", function ()
        -- 开启自动重启倒计时
        self:StartScheduleToHideUi(ShowCD)
    end)
end

function XUiPurchaseSceneMainPreview:Close()
    if not self.InTimer then
        self:PlayUiShowAnim()
    else
        self:ClearPreviewData()
    end
    self.CloseByHand = true
end

function XUiPurchaseSceneMainPreview:AddEventListener()
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
end

function XUiPurchaseSceneMainPreview:RemoveEventListener()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
end

function XUiPurchaseSceneMainPreview:PlayChangeModeAnim()
    self:PlayAnimationWithMask("DarkEnable", function ()
        XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE)
        self:Refresh()
        self:PlayAnimationWithMask("DarkDisable")
    end)
end

function XUiPurchaseSceneMainPreview:ClearPreviewData()
    self:_ClearThemePackPreview()
    XDataCenter.PhotographManager.ClearPreviewSceneId()
    if self._IsMainUiSkinPreview then
        self.CloseByHand = true
        XLuaUiManager.RemoveTopOne("UiMain")
        XDataCenter.GuideManager.SetDisableGuide(false)
    end
    self.Super.Close(self)
    if self.OpenType == XPhotographConfigs.PreviewOpenType.SceneSetting then
        XLuaUiManager.CloseWithCallback("UiMain", function()
            XDataCenter.GuideManager.SetDisableGuide(false)
        end)
    end

end

function XUiPurchaseSceneMainPreview:_ClearThemePackPreview()
    if not self._ShopPurchaseOptionList or XMVCA.XMainUiSkin:ExGetPreviewMainUiSkinId() == 0 then
        return
    end
    XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE,
            XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
end

function XUiPurchaseSceneMainPreview:_BuyPurchaseRequest(currencyIndex)
    if self._ShopPurchaseOptionList then
        self.Data.ShopBuyCb(currencyIndex, function()
            self:ClearPreviewData()
        end)
        return
    end
    if self.Data and self.Data.Id then
        if not self.CurrentBuyCount or self.CurrentBuyCount == 0 then
            self.CurrentBuyCount = 1
        end
        local discountCouponId = nil
        if self.CurDiscountCouponIndex and self.CurDiscountCouponIndex ~= 0 then
            discountCouponId = self.CurData.DiscountCouponInfos[self.CurDiscountCouponIndex].Id
        end

        XDataCenter.PurchaseManager.PurchaseRequest(self.Data.Id, self.UpdateCb, self.CurrentBuyCount, discountCouponId, self.UiTypeList)
        self:ClearPreviewData()
    end
end

function XUiPurchaseSceneMainPreview:CloseTips()

end
--endregion

function XUiPurchaseSceneMainPreview:RefreshHintText()
    if not self.PanelHintText then
        return
    end

    local hintText = XPhotographConfigs.GetBackgroundHintText(self.SceneId)
    if string.IsNilOrEmpty(hintText) then
        self.PanelHintText.gameObject:SetActiveEx(false)
    else
        self.PanelHintText.gameObject:SetActiveEx(true)
        self.HintText.text = XUiHelper.ReplaceTextNewLine(hintText)
    end
end

return XUiPurchaseSceneMainPreview
