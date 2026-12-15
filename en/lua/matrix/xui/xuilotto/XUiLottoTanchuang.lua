local XUiLottoTanchuang = XLuaUiManager.Register(XLuaUi, "UiLottoTanchuang")
local XUiGridTicket = require("XUi/XUiLotto/XUiGridTicket")
local UseItemMax = 2

---@param data XLottoDrawEntity
function XUiLottoTanchuang:OnStart(data)
    self.DrawData = data
    self:SetButtonCallBack()
    self.UseItem = {}
    self.TargetItem = {}
    self.UseCard = {self.Card1,self.Card2}
end

function XUiLottoTanchuang:OnEnable()
    self:ShowPanel()
end

function XUiLottoTanchuang:OnDisable()
    if self._RuleCfg and self._RuleCfg.CanSupplement then
        XDataCenter.ItemManager.RemoveCountUpdateListener(self)
    end
end

function XUiLottoTanchuang:SetButtonCallBack()
    self.BtnTanchuangClose.CallBack = function()
        self:OnBtnCloseClick()
    end
    self.BtnClose.CallBack = function()
        self:OnBtnCloseClick()
    end
end

function XUiLottoTanchuang:OnBtnCloseClick()
    self:Close()
end

function XUiLottoTanchuang:ShowPanel()
    local ruleCfg = XLottoConfigs.GetLottoBuyTicketRuleById(self.DrawData:GetBuyTicketRuleId())
    if not ruleCfg then
        self:Close()
        return
    end
    self._RuleCfg = ruleCfg
    local itemIds = {}
    
    for key=1,UseItemMax do
        local itemId = ruleCfg.UseItemId[key]

        if XTool.IsNumberValid(itemId) then
            local useItemData = {}
            useItemData.ItemId = itemId
            useItemData.Sale = ruleCfg.Sale[key]
            useItemData.ItemCount = ruleCfg.UseItemCount[key]
            useItemData.ItemImg = ruleCfg.UseItemImg[key]
            self.UseItem[key] = XUiGridTicket.New(self.UseCard[key], useItemData, function()
                self:BuyTicket(self.DrawData:GetId(), self.DrawData:GetBuyTicketRuleId(), key)
            end)
            table.insert(itemIds, useItemData.ItemId)
        end
        
    end
    
    local targetItemData = {}
    targetItemData.ItemId = self.DrawData:GetConsumeId()
    targetItemData.ItemCount = ruleCfg.TargetItemCount
    targetItemData.ItemImg = ruleCfg.TargetItemImg
    self.TargetItem = XUiGridTicket.New(self.TargetCard, targetItemData)

    if ruleCfg.CanSupplement then
        self:RefreshSupplementCount()
        -- 支付货币或研发券发生变化，都重新计算补全数量
        local targetItemId = self.DrawData:GetConsumeId()
        if not table.contains(itemIds, targetItemId) then
            table.insert(itemIds, targetItemId)
        end

        XDataCenter.ItemManager.AddCountUpdateListener(itemIds, self.RefreshSupplementCount, self, self)
    else
        -- 未开启补全，保持原来的刷新行为
        if not XTool.IsTableEmpty(itemIds) then
            XDataCenter.ItemManager.AddCountUpdateListener(itemIds, function()
                for _, v in pairs(self.UseItem) do
                    v:ShowPanel()
                end
            end, self)
        end
    end
end

function XUiLottoTanchuang:BuyTicket(lottoId, BuyTicketRuleId, ticketKey)
    if self._RuleCfg and self._RuleCfg.CanSupplement then
        if self:GetSupplementCount() <= 0 then
            self:RefreshSupplementCount()
            return
        end
    end
    XDataCenter.LottoManager.BuyTicket(lottoId, BuyTicketRuleId, ticketKey, function (rewardList)
        XUiManager.OpenUiObtain(rewardList, nil, function ()
            self:OnBtnCloseClick()
            XEventManager.DispatchEvent(XEventId.EVENT_LOTTO_AFTER_BUY_DRAW_SKIP_TICKET)
        end)
    end)
end

function XUiLottoTanchuang:GetSupplementCount()
    local needCount = self.DrawData:GetConsumeCount()
    local ownedCount = XDataCenter.ItemManager.GetCount(self.DrawData:GetConsumeId())
    return math.max(0, needCount - ownedCount)
end

function XUiLottoTanchuang:RefreshSupplementCount()
    if not self._RuleCfg or not self._RuleCfg.CanSupplement then
        return
    end

    local count = self:GetSupplementCount()

    self.TargetItem.TicketData.ItemCount = count
    self.TargetItem:ShowPanel()

    for _, grid in pairs(self.UseItem) do
        -- 当前手册的两种支付方式均为 1:1
        grid.TicketData.ItemCount = count
        grid:ShowPanel()

        if grid.BtnBuy then
            grid.BtnBuy:SetDisable(count <= 0)
        end
    end
end