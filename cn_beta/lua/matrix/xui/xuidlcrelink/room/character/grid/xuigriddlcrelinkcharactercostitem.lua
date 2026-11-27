---@class XUiGridDlcRelinkCharacterCostItem : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacterCostItem = XClass(XUiNode, "XUiGridDlcRelinkCharacterCostItem")

function XUiGridDlcRelinkCharacterCostItem:OnStart(clickCb, reduceCb)
    self.ClickCb = clickCb
    self.ReduceCb = reduceCb
    self.BtnClick:AddEventListener(handler(self, self.OnBtnClickClick))
    self.BtnReduce:AddEventListener(handler(self, self.OnBtnReduceClick))
end

---@param itemId number 道具Id
---@param haveCount number 拥有数量
---@param needCount number 需求/已置入数量
---@param isPutIn boolean 是否已置入
function XUiGridDlcRelinkCharacterCostItem:Refresh(itemId, haveCount, needCount, isPutIn)
    self.ItemId = itemId
    local goodsShowParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(itemId)
    -- 图标
    self.RImgIcon:SetRawImageEx(goodsShowParams.Icon)
    -- 品质底框
    local qualityAssets = goodsShowParams.QualityIcon or XArrangeConfigs.GeQualityPath(goodsShowParams.Quality)
    local hasQuality = not string.IsNilOrEmpty(qualityAssets)
    self.ImgQuality.gameObject:SetActiveEx(hasQuality)
    if hasQuality then
        self.ImgQuality:SetSprite(qualityAssets)
    end
    -- 数量：需求 / 拥有，不足标红
    self.TxtNeedCount.text = needCount
    self.TxtHaveCount.text = string.format("/%d", haveCount)
    local colorStr = self._Control:GetClientConfig("CharacterCostCountColor", haveCount >= needCount and 1 or 2)
    self.TxtHaveCount.color = XUiHelper.Hexcolor2Color(colorStr)
    -- 减号按钮与选中标记：只有升级页置入了经验书才显示
    self.BtnReduce.gameObject:SetActiveEx(isPutIn)
    self.ImgSelect.gameObject:SetActiveEx(isPutIn)
end

function XUiGridDlcRelinkCharacterCostItem:OnBtnClickClick()
    if self.ClickCb then
        self.ClickCb(self.ItemId)
    end
end

function XUiGridDlcRelinkCharacterCostItem:OnBtnReduceClick()
    if self.ReduceCb then
        self.ReduceCb(self.ItemId)
    end
end

return XUiGridDlcRelinkCharacterCostItem
