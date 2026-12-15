---@class XUiPurchaseSceneTip:XLuaUi
local XUiPurchaseSceneTip = XLuaUiManager.Register(XLuaUi, "UiPurchaseSceneTip")
local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local PurchaseBuyPayCD = CS.XGame.ClientConfig:GetInt("PurchaseBuyPayCD") / 1000
local UiMainMenuType = {
    Main = 1,
    Second = 2,
}

--region 生命周期

function XUiPurchaseSceneTip:OnAwake()
    self:AddClickListener()
end

---@param data @XPurchaseClientInfo
function XUiPurchaseSceneTip:OnStart(sceneId,openType, data, checkCb, finishCb, beforeBuyCb, uiTypes)
    -- 场景有配套主题包皮肤时，主题包商品重定向到主题包预览，不再进入单独场景预览
    if not data.ShopBuyCb and XMVCA.XMainUiSkin:ExGetThemePackSkinId(sceneId) ~= 0 then
        self:Close()
        XMVCA.XMainUiSkin:ExOpenThemePackPreview(sceneId)
        return
    end

    self.SceneId = sceneId
    self.OpenType = openType
    self.Data = data
    self.CheckBuyFun = checkCb
    self.UpdateCb = finishCb
    self.BeforeBuyReqFun = beforeBuyCb
    self.UiTypeList = uiTypes

    ---@type XUiPanelSwitchableSceneAnim
    self.SwitchableScene = require("XUi/XUiSwitchableScene/XUiPanelSwitchableSceneAnim").New(self)
    
    local sceneTemplate = XDataCenter.PhotographManager.GetSceneTemplateById(self.SceneId)
    local scenePath, modelPath = XSceneModelConfigs.GetSceneAndModelPathById(sceneTemplate.SceneModelId)
    self:LoadUiScene(scenePath, modelPath, function() self:SetBatteryUi() end, false)
    self:AutoSetUi()

    self.PanelGrid.gameObject:SetActiveEx(false)
    self._ShopPurchaseOptionList = data.ShopPurchaseOptionList
    if self._ShopPurchaseOptionList then  -- 商店进入
        self:_InitShopBuy()
        self:_InitThemePackGrid()
    else  -- 采购进入
        self.RawImageConsume:SetRawImage(XItemConfigs.GetItemIconById(self.Data.ConsumeId))
        -- 计算实际价格，与涂装逻辑一致
        local disCountValue = XDataCenter.PurchaseManager.GetLBDiscountValue(data)
        local finalCount = math.modf(data.ConvertSwitch * disCountValue)
        self.FinalCount = finalCount
        self.BtnBuy:SetNameByGroup(0, finalCount)
        self.BtnBuy2.gameObject:SetActiveEx(false)
    end
end

function XUiPurchaseSceneTip:_InitThemePackGrid()
    local skinId = XMVCA.XMainUiSkin:ExGetThemePackSkinId(self.SceneId)
    local isThemePack = XTool.IsNumberValid(skinId)
    self.PanelGrid.gameObject:SetActiveEx(isThemePack)
    if not isThemePack then
        return
    end

    self._GridScene = XUiGridCommon.New(self, self.GridScene)
    self._GridSkin = XUiGridCommon.New(self, self.GridItem2)
    self._GridScene:Refresh(self.SceneId)
    self._GridSkin:Refresh(skinId)
    self._GridScene:SetBtnActive(false)
    self._GridSkin:SetBtnActive(false)
end

function XUiPurchaseSceneTip:_InitShopBuy()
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

function XUiPurchaseSceneTip:OnEnable()
    self:Refresh()
    self:AddEventListener()
    self:RefreshBuyButtonState()
    -- 开启时钟
    self.ClockTimer = XUiHelper.SetClockTimeTempFun(self)
    XUiHelper.SetSceneAnimHandler(self)
end

function XUiPurchaseSceneTip:OnDisable()
    self:RemoveEventListener()
    self.SwitchableScene:Stop()
    -- 关闭时钟
    if self.ClockTimer then
        XUiHelper.StopClockTimeTempFun(self, self.ClockTimer)
        self.ClockTimer = nil
    end
end

function XUiPurchaseSceneTip:OnDestroy()
    self.SwitchableScene:OnDestory()
end

--endregion

--region 初始化
function XUiPurchaseSceneTip:SetBatteryUi()
    -- 采购预览沿用原范围，只接音乐场景播放。
    if XMVCA.XMusicScene:IsMusicScene(self.SceneId) then
        self.SwitchableScene:SetMusicOptions({ ForbidSwitch = true, DontSaveData = true })
        self.SwitchableScene:Play(self.SceneId, self.UiSceneInfo.Transform)
    else
        self.SwitchableScene:Stop()
    end
    if XMVCA.XSwitchableScene:IsSceneGyro(self.SceneId) then
        return
    end
    --self:SetGameObject()
    -- 场景虚拟相机
    self.CamFarMain = self:FindVirtualCamera("CamFarMain")
    if self.CamFarMain then self.CamFarMain.gameObject:SetActive(true) end
    -- 场景动画
    self.AnimationRoot = self.UiSceneInfo.Transform:Find("Animations")
    if XTool.UObjIsNil(self.AnimationRoot) then return end

    self.ToChargeTimeLine = self.AnimationRoot:Find("ToChargeTimeLine")
    self.ToFullTimeLine = self.AnimationRoot:Find("ToFullTimeLine")
    self.FullTimeLine = self.AnimationRoot:Find("FullTimeLine")
    self.ChargeTimeLine = self.AnimationRoot:Find("ChargeTimeLine")

    self.ToChargeTimeLine.gameObject:SetActiveEx(false)
    self.ToFullTimeLine.gameObject:SetActiveEx(false)
    self.FullTimeLine.gameObject:SetActiveEx(false)
    self.ChargeTimeLine.gameObject:SetActiveEx(false)

    -- 全局 PreviewState 会残留上个场景的档位，首次进入时按本场景设置静默回写，再刷新按钮和场景效果。
    -- 从效果预览切回（OpenType 为 SceneSetting）时沿用玩家临时选的档位：购买预览切档不落库，重算会丢失选择。
    if self.OpenType ~= XPhotographConfigs.PreviewOpenType.SceneSetting then
        XMVCA.XSwitchableScene:PlaySceneAnim(self.SceneId,
            function() XDataCenter.PhotographManager.UpdatePreviewState(true, true) end,
            function() XDataCenter.PhotographManager.UpdatePreviewState(false, true) end)
    end
    self:Refresh()
end

function XUiPurchaseSceneTip:AutoSetUi()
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
    self.TogPreview.isOn = false
    self.BtnUiAwake.gameObject:SetActiveEx(false)

    if self.SwitchBtn == nil then return end
    if  not XTool.IsTableEmpty(XPhotographConfigs.GetBackgroundSwitchDescById(self.SceneId))  then
        local btn = require("XUi/XUiSceneTip/XUiSwitchBtn")
        -- 购买预览: 未拥有场景, 切档不落库(persist=false)
        self.BtnSwitch = btn.New(self.SwitchBtn, XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId), self.SceneId, nil, false)
    else
        self.SwitchBtn.gameObject:SetActiveEx(false)
    end
end

function XUiPurchaseSceneTip:AddClickListener()
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.TogPreview, self.OnTogPreview)
    self:RegisterClickEvent(self.BtnBuy, function() self:OnBuyBtnClick(1) end)
    self:RegisterClickEvent(self.BtnBuy2, function() self:OnBuyBtnClick(2) end)
end
--endregion

--region 界面刷新

function XUiPurchaseSceneTip:Refresh()
    self:UpdateBatteryMode()
    self.TogPreview.isOn = false
    local isFirst = XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId)
    if self.BtnSwitch then self.BtnSwitch:RefreshSelect(isFirst) end
    self:RefreshHintText()
end

function XUiPurchaseSceneTip:UpdateBatteryMode()
    if XTool.UObjIsNil(self.AnimationRoot) then return end
    local particleGroupName = XDataCenter.PhotographManager.GetSceneTemplateById(self.SceneId).ParticleGroupName
    local chargeAnimator = nil
    if particleGroupName and particleGroupName ~= "" then
        local chargeAnimatorTrans = self.UiSceneInfo.Transform:FindTransform(particleGroupName)
        if chargeAnimatorTrans then
            chargeAnimator = chargeAnimatorTrans:GetComponent(typeof(CS.UnityEngine.Animator))
        else
            XLog.Error("Can't Find \"" .. particleGroupName .. "\", Plase Check \"ParticleGroupName\" In Share/PhotoMode/Background.tab")
        end
    end

    if XDataCenter.PhotographManager.GetPreviewState() == XPhotographConfigs.BackGroundState.Full then --满电状态
        if chargeAnimator then chargeAnimator:Play("Full") end
        self.FullTimeLine.gameObject:SetActiveEx(true)
        self.ChargeTimeLine.gameObject:SetActiveEx(false)
    else
        if chargeAnimator then chargeAnimator:Play("Low") end
        self.FullTimeLine.gameObject:SetActiveEx(false)
        self.ChargeTimeLine.gameObject:SetActiveEx(true)
    end
end

function XUiPurchaseSceneTip:RefreshBuyButtonState()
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
function XUiPurchaseSceneTip:OnBtnBackClick()
    -- 清除预览场景Id避免返回主界面场景未恢复原有场景
    XDataCenter.PhotographManager.ClearPreviewSceneId()
    XLuaUiManager.Remove("UiPurchaseSceneMainPreview")
    XDataCenter.GuideManager.SetDisableGuide(false)
    if self.OpenType==XPhotographConfigs.PreviewOpenType.SceneSetting then
        XLuaUiManager.RemoveTopOne('UiMain')
    end
    self:Close()

end

function XUiPurchaseSceneTip:OnTogPreview()
    self:PlayAnimationWithMask("DarkEnable", function ()
        if self.OpenType==XPhotographConfigs.PreviewOpenType.SceneSetting then
            XDataCenter.PhotographManager.SetPreviewSceneId(self.SceneId)
            XDataCenter.GuideManager.SetDisableGuide(true)
            XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_RIGHTMIDTYPE_CHANGE, UiMainMenuType.Main)
            self:Close()
        else
            local skinId = XMVCA.XMainUiSkin:ExGetThemePackSkinId(self.SceneId)
            if self._ShopPurchaseOptionList and XTool.IsNumberValid(skinId) then
                XMVCA.XMainUiSkin:ExSetPreviewMainUiSkinId(skinId)
            end
            XLuaUiManager.RemoveTopOne('UiPurchaseSceneTip')
            XDataCenter.PhotographManager.OpenScenePreview(self.SceneId, 'UiPurchaseSceneMainPreview', nil, self.Data, self.CheckBuyFun, self.UpdateCb, self.BeforeBuyReqFun, self.UiTypeList)
        end
    end)
end

function XUiPurchaseSceneTip:OnBuyBtnClick(currencyIndex)
    if self._ShopPurchaseOptionList then
        self:_BuyPurchaseRequest(currencyIndex)
        return
    end

    if self._PackageIsEmpty then
        XUiManager.TipText("PurchaseLiSellOut")
    elseif self._SceneIsHave then
        XUiManager.TipText("PurchaseRewardAllHaveErrorTips")
    else
        local now = CS.UnityEngine.Time.realtimeSinceStartup
        if not self.LastBuyTime or (self.LastBuyTime and now - self.LastBuyTime > PurchaseBuyPayCD) then
            self.LastBuyTime = now
            if self.CheckBuyFun then
                -- 存在检测函数: 检查参数[购买数量，价格]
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
function XUiPurchaseSceneTip:AddEventListener()
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
    XEventManager.AddEventListener(XEventId.EVENT_PURCHASE_QUICK_BUY_SKIP, self.OnBtnBackClick, self)
end

function XUiPurchaseSceneTip:RemoveEventListener()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_PURCHASE_QUICK_BUY_SKIP, self.OnBtnBackClick, self)
end

function XUiPurchaseSceneTip:PlayChangeModeAnim()
    self:PlayAnimationWithMask("DarkEnable", function ()
        self:Refresh()
        self:PlayAnimationWithMask("DarkDisable", function ()
        end)
    end)
end

function XUiPurchaseSceneTip:_BuyPurchaseRequest(currencyIndex)
    if self._ShopPurchaseOptionList then
        self.Data.ShopBuyCb(currencyIndex, function()
            self:OnBtnBackClick()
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
        self:OnBtnBackClick()
    end
end

function XUiPurchaseSceneTip:CloseTips()

end
--endregion

function XUiPurchaseSceneTip:RefreshHintText()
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

return XUiPurchaseSceneTip
