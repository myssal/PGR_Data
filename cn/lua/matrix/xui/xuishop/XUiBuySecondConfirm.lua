local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

-- ProxyClickFunc 返回 false 时 XUiGridCommon 不再走默认跳转分发
local function ForbidGridClickJump()
    return false
end

local XUiBuySecondConfirm = XLuaUiManager.Register(XLuaUi, "UiBuySecondConfirm")

function XUiBuySecondConfirm:OnAwake()
    self.Grid = XUiGridCommon.New(self, self.FurnitureBlueItem)
    self:AddOnClickListener()
end

function XUiBuySecondConfirm:OnStart(secondConfirmData)
    self.ConsumeId = secondConfirmData.ConsumeId
    self.ConsumeCount = secondConfirmData.ConsumeCount
    self.BuyCount = secondConfirmData.BuyCount
    self.TargetId = secondConfirmData.TargetId
    self.CancelCB = secondConfirmData.CancelCB
    self.ConfirmCB = secondConfirmData.ConfirmCB

    self:RefreshUi()
end

function XUiBuySecondConfirm:RefreshUi()
    -- 消耗的货币数量文本
    local consumeNum = self.ConsumeCount
    self.TxtConsumeCount.text = consumeNum
    -- 消耗的货币名称文本
    local consumeName = XDataCenter.ItemManager.GetItemName(self.ConsumeId)
    self.TxtConsumeName.text = consumeName
    -- 消耗的货币图标
    local consumeIconUrl = XDataCenter.ItemManager.GetItemIcon(self.ConsumeId)
    self.IconConsume:SetRawImage(consumeIconUrl)
    self.IconRemain:SetRawImage(consumeIconUrl)
    -- 剩下的货币数量文本
    local afterCoinNum = XShopManager.GetAfterSecondConfirmCoin(self.ConsumeId, self.ConsumeCount)
    self.AfterConfirmCount.text = afterCoinNum
    -- 购买的商品数量文本
    self.TxtTargetCount.text = XUiHelper.GetText("ShopGridCommonCount", self.BuyCount)
    -- 购买的商品名称文本
    self.TxtTargetName.text = XDataCenter.ItemManager.GetItemName(self.TargetId)
    -- 购买的商品图标
    self.Grid:Refresh(self.TargetId)
    self:RefreshGridClick()
end

---二次确认弹窗只做展示（bug 1295606）：场景/UI皮肤/主题包礼包 item 不跳详情，
---判定统一收口 XMVCA.XMainUiSkin:ExIsPurchaseNoJumpReward，与采购购买详情弹窗同源。
function XUiBuySecondConfirm:RefreshGridClick()
    local goodsShowParams = self.Grid.GoodsShowParams
    if not goodsShowParams then
        return
    end
    local isNoJump = XMVCA.XMainUiSkin:ExIsPurchaseNoJumpReward(goodsShowParams.RewardType, self.Grid.TemplateId)
    self.Grid:SetProxyClickFunc(isNoJump and ForbidGridClickJump or nil)
end

function XUiBuySecondConfirm:AddOnClickListener()
    self:RegisterClickEvent(self.BtnConfirm, self.OnBtnConfirmClick)
    self:RegisterClickEvent(self.BtnCancel, self.OnBtnCancelClick)
    self:RegisterClickEvent(self.BtnTanchuangClose, self.OnBtnCancelClick)
end

-- 确认
function XUiBuySecondConfirm:OnBtnConfirmClick()
    self:Close()
    if self.ConfirmCB then
        self.ConfirmCB()
    end

    self.CancelCB = nil
    self.ConfirmCB = nil
end

-- 取消或关闭
function XUiBuySecondConfirm:OnBtnCancelClick()
    self:Close()
    if self.CancelCB then
        self.CancelCB()
    end

    self.CancelCB = nil
    self.ConfirmCB = nil
end