local XUiPanelDlcRelinkDropBgEquip = require("XUi/XUiDlcRelink/Room/Bag/Panel/XUiPanelDlcRelinkDropBgEquip")
local XUiPanelDlcRelinkDropBgCatalyst = require("XUi/XUiDlcRelink/Room/Bag/Panel/XUiPanelDlcRelinkDropBgCatalyst")

---@class XUiDlcRelinkPopupDropBag : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkPopupDropBag = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupDropBag")

-- 页签：1辅料 2装备
local TabIndex = { Catalyst = 1, Equip = 2 }

function XUiDlcRelinkPopupDropBag:OnAwake()
    self:RegisterUiEvents()

    local itemIds = { XDataCenter.ItemManager.ItemId.DlcRelinkStoreCoin, XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin }
    ---@type XUiPanelActivityAsset
    self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe(itemIds, self.PanelSpecialTool, self, nil, function(data, index)
        local itemId = itemIds[index]
        XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
    end)
end

function XUiDlcRelinkPopupDropBag:OnStart(defaultTab)
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self:InitTab()
    self.DefaultTab = defaultTab or TabIndex.Catalyst
    self.CurSelectTabIndex = 0
end

function XUiDlcRelinkPopupDropBag:OnEnable()
    self.PanelTab:SelectIndex(self.CurSelectTabIndex > 0 and self.CurSelectTabIndex or self.DefaultTab)
end

--region 面板（辅料/装备）
function XUiDlcRelinkPopupDropBag:RefreshPanelEquip()
    if not self.PanelEquipNode then
        ---@type XUiPanelDlcRelinkDropBgEquip
        self.PanelEquipNode = XUiPanelDlcRelinkDropBgEquip.New(self.PanelEquip, self)
    end
    self.PanelEquipNode:Open()
    self.PanelEquipNode:Refresh()
end

function XUiDlcRelinkPopupDropBag:ClosePanelEquip()
    if self.PanelEquipNode then
        self.PanelEquipNode:Close()
    else
        self.PanelEquip.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkPopupDropBag:RefreshPanelCatalyst()
    if not self.PanelCatalystNode then
        ---@type XUiPanelDlcRelinkDropBgCatalyst
        self.PanelCatalystNode = XUiPanelDlcRelinkDropBgCatalyst.New(self.PanelCatalyst, self)
    end
    self.PanelCatalystNode:Open()
    self.PanelCatalystNode:Refresh()
end

function XUiDlcRelinkPopupDropBag:ClosePanelCatalyst()
    if self.PanelCatalystNode then
        self.PanelCatalystNode:Close()
    else
        self.PanelCatalyst.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 页签（辅料/装备）
function XUiDlcRelinkPopupDropBag:InitTab()
    local btnTabs = { self.BtnCatalyst, self.BtnEquip }
    self.PanelTab:Init(btnTabs, handler(self, self.OnBtnTabClick))
end

function XUiDlcRelinkPopupDropBag:OnBtnTabClick(index)
    self.CurSelectTabIndex = index
    if index == TabIndex.Catalyst then
        self:ClosePanelEquip()
        self:RefreshPanelCatalyst()
    else
        self:ClosePanelCatalyst()
        self:RefreshPanelEquip()
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkPopupDropBag:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
end

function XUiDlcRelinkPopupDropBag:OnBtnBackClick()
    self:Close()
end
--endregion

return XUiDlcRelinkPopupDropBag
