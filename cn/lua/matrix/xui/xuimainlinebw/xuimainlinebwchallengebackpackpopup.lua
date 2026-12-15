local InsufficientCountFormat = "<color=#fe2a2a>%d</color><color=#7a7a7a>/%d</color>"
local MinTakeOutCount = 1
local MinGiftCount = 0

---@class XMainLineBWBackpackConfiguredItem
---@field ItemId number 道具Id
---@field Count number 携带上限或赠送数量

---@class XMainLineBWBackpackItemUi
---@field GameObject UnityEngine.GameObject
---@field Button XUiComponent.XUiButton
---@field RImgIcon UnityEngine.UI.RawImage
---@field TxtItemCount UnityEngine.UI.Text
---@field ImgMask UnityEngine.UI.Image 仅携带格子具有此绑定
---@field ItemId number 当前展示的道具Id，点击时读取以支持格子复用
---@field IsInitialized boolean|nil 是否已初始化交互和固定组件状态

---携带数量达到上限时仅显示上限，不足时区分当前数量与上限。
---@param ownedCount number 常驻背包数量
---@param limitCount number 配置携带上限
---@return string
local function FormatTakeOutCount(ownedCount, limitCount)
    if ownedCount >= limitCount then
        return tostring(limitCount)
    end
    return string.format(InsufficientCountFormat, ownedCount, limitCount)
end

---通用详情沿用其现有库存口径，携带上限和赠送数量不作为库存传入。
---@param grid XMainLineBWBackpackItemUi 被点击的格子
local function OnItemClick(grid)
    local goodsParams = XMVCA.XBigWorldService:GetGoodsShowParamsByTemplateId(grid.ItemId)
    XMVCA.XBigWorldUI:OpenGoodsInfo(goodsParams, nil, "UiHaru2Tip")
end

---@class XUiMainLineBWChallengeBackpackPopup : XLuaUi
---@field private _Control XMainLineBWControl
---@field BtnClose XUiComponent.XUiButton
---@field PanelTakeOutList UnityEngine.RectTransform
---@field GridItemTakeOut UnityEngine.RectTransform
---@field PanelGiftList UnityEngine.RectTransform
---@field GridItemGift UnityEngine.RectTransform
---@field private _StageId number 当前实际关卡Id
---@field private _TakeOutItems XMainLineBWBackpackConfiguredItem[] 已校验的携带道具，保持配置顺序
---@field private _GiftItems XMainLineBWBackpackConfiguredItem[] 已校验的赠送道具，保持配置顺序
---@field private _TakeOutUiObjects XMainLineBWBackpackItemUi[] 携带格子实例缓存
---@field private _GiftUiObjects XMainLineBWBackpackItemUi[] 赠送格子实例缓存
local XUiMainLineBWChallengeBackpackPopup = XLuaUiManager.Register(XLuaUi, "UiMainLineBWChallengeBackpackPopup")

---建立稳定的配置列表与格子实例缓存。
function XUiMainLineBWChallengeBackpackPopup:OnAwake()
    self._StageId = 0
    self._TakeOutItems = {}
    self._GiftItems = {}
    self._TakeOutUiObjects = {}
    self._GiftUiObjects = {}
    self:InitComponents()
end

---隐藏列表模板并初始化关闭按钮。
function XUiMainLineBWChallengeBackpackPopup:InitComponents()
    self.GridItemTakeOut.gameObject:SetActiveEx(false)
    self.GridItemGift.gameObject:SetActiveEx(false)
    local onCloseClick = handler(self, self.OnBtnCloseClick)
    self.BtnClose:AddEventListener(onCloseClick)
end

---读取当前实际关卡的携带限制和赠送配置。
---@param stageId number 当前实际关卡Id
function XUiMainLineBWChallengeBackpackPopup:OnStart(stageId)
    self._StageId = stageId
    self._TakeOutItems = {}
    self._GiftItems = {}

    local config = self._Control.StageControl:GetStageItemLimitConfig(stageId)
    if not config then
        return
    end
    self._TakeOutItems = self:BuildConfiguredItems(config.ItemLimitIds, config.ItemLimitCounts, "携带", MinTakeOutCount)
    self._GiftItems = self:BuildConfiguredItems(config.ExtraTempItemIds, config.ExtraTempItemCounts, "赠送", MinGiftCount)
end

---显示时按当前配置和本地常驻数量刷新两组道具。
function XUiMainLineBWChallengeBackpackPopup:OnEnable()
    self:Refresh()
end

---释放实例持有的格子与数据引用。
function XUiMainLineBWChallengeBackpackPopup:OnRelease()
    self._TakeOutItems = nil
    self._GiftItems = nil
    self._TakeOutUiObjects = nil
    self._GiftUiObjects = nil
end

---关闭背包说明弹窗。
function XUiMainLineBWChallengeBackpackPopup:OnBtnCloseClick()
    self:Close()
end

---校验整组数据后建立展示列表；无效配置清空该组，避免部分成功掩盖配表错误。
---@param itemIds number[] 道具Id列表
---@param itemCounts number[] 与Id一一对应的数量
---@param regionName string 错误日志中的区域名
---@param minimumCount number 本区域允许的最小数量
---@return XMainLineBWBackpackConfiguredItem[]
function XUiMainLineBWChallengeBackpackPopup:BuildConfiguredItems(itemIds, itemCounts, regionName, minimumCount)
    if #itemIds ~= #itemCounts then
        local errorMessage = string.format("超难关背包配置错误：StageId=%s，%s道具Id与数量未一一对应", self._StageId, regionName)
        XLog.Error(errorMessage)
        return {}
    end

    local items = {}
    for index, itemId in ipairs(itemIds) do
        local count = itemCounts[index]
        if itemId <= 0 or count < minimumCount then
            local errorMessage = string.format("超难关背包配置错误：StageId=%s，%s列表第%s项道具Id或数量非法", self._StageId, regionName, index)
            XLog.Error(errorMessage)
            return {}
        end
        local itemExists = XMVCA.XMainLineBWItem:CheckItemExist(itemId)
        if not itemExists then
            local errorMessage = string.format("超难关背包配置错误：StageId=%s，%s道具Id=%s不存在", self._StageId, regionName, itemId)
            XLog.Error(errorMessage)
            return {}
        end
        items[index] = { ItemId = itemId, Count = count }
    end
    return items
end

---两组格子独立取数和刷新。
function XUiMainLineBWChallengeBackpackPopup:Refresh()
    self:RefreshTakeOutItems()
    self:RefreshGiftItems()
end

---每个实例只注册一次按钮；遮罩只影响图标，不遮挡数量和点击。
---@param grid XMainLineBWBackpackItemUi 当前格子实例
---@param isTakeOut boolean 是否为带零数量遮罩的携带格子
function XUiMainLineBWChallengeBackpackPopup:InitItemGrid(grid, isTakeOut)
    if grid.IsInitialized then
        return
    end
    grid.ItemId = 0
    grid.Button:SetButtonState(CS.UiButtonState.Normal)
    local onItemClick = handler(grid, OnItemClick)
    grid.Button:AddEventListener(onItemClick)
    if isTakeOut then
        grid.ImgMask.raycastTarget = false
        grid.ImgMask.gameObject:SetActiveEx(false)
        grid.TxtItemCount.transform:SetAsLastSibling()
    end
    grid.IsInitialized = true
end

---直接读取常驻数量刷新携带状态，未加载或缺道具按零处理。
function XUiMainLineBWChallengeBackpackPopup:RefreshTakeOutItems()
    local count = #self._TakeOutItems
    self._TakeOutUiObjects = XUiHelper.RefreshUiObjectList(self._TakeOutUiObjects, self.PanelTakeOutList, self.GridItemTakeOut, count, function(index, grid)
        self:InitItemGrid(grid, true)
        local item = self._TakeOutItems[index]
        local ownedCount = XMVCA.XMainLineBWItem:GetSaveItemCount(item.ItemId)
        local icon = XMVCA.XMainLineBWItem:GetIconByIdFromDlcMainlineQuestItem(item.ItemId)
        local countText = FormatTakeOutCount(ownedCount, item.Count)
        local isEmpty = ownedCount == 0
        grid.ItemId = item.ItemId
        grid.RImgIcon:SetRawImage(icon)
        grid.TxtItemCount.text = countText
        grid.ImgMask.gameObject:SetActiveEx(isEmpty)
    end)
end

---赠送数量来自配置，不比较库存，也不附加携带格子的状态。
function XUiMainLineBWChallengeBackpackPopup:RefreshGiftItems()
    self._GiftUiObjects = XUiHelper.RefreshUiObjectList(self._GiftUiObjects, self.PanelGiftList, self.GridItemGift, #self._GiftItems, function(index, grid)
        self:InitItemGrid(grid, false)
        local item = self._GiftItems[index]
        local icon = XMVCA.XMainLineBWItem:GetIconByIdFromDlcMainlineQuestItem(item.ItemId)
        local countText = tostring(item.Count)
        grid.ItemId = item.ItemId
        grid.RImgIcon:SetRawImage(icon)
        grid.TxtItemCount.text = countText
    end)
end

return XUiMainLineBWChallengeBackpackPopup
