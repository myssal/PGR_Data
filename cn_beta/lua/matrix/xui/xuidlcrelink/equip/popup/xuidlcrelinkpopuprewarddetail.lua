local XUiPanelDlcRelinkPopupRewardEquip = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkPopupRewardEquip")
local XUiPanelDlcRelinkPopupRewardCatalyst = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkPopupRewardCatalyst")

---@class XUiDlcRelinkPopupRewardDetail : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelTab XUiButtonGroup
local XUiDlcRelinkPopupRewardDetail = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupRewardDetail")

-- 页签：1装备 2材料
local TabIndex = { Equip = 1, Item = 2 }

function XUiDlcRelinkPopupRewardDetail:OnAwake()
    self:RegisterUiEvents()
end

---@param levelId number 关卡Id
---@param isFirst boolean 是否为首通掉落
function XUiDlcRelinkPopupRewardDetail:OnStart(levelId, isFirst)
    self.LevelId = levelId
    self.IsFirst = isFirst or false
    self.CurSelectTabIndex = 0

    self.EquipTemplateIds, self.ItemIds = self._Control:GetLevelDropShowItems(levelId, self.IsFirst)

    self:InitTab()
end

function XUiDlcRelinkPopupRewardDetail:OnEnable()
    self.PanelTab:SelectIndex(self.CurSelectTabIndex > 0 and self.CurSelectTabIndex or TabIndex.Equip)
end

--region 面板（装备/材料）
function XUiDlcRelinkPopupRewardDetail:RefreshPanelEquip()
    if not self.PanelEquipNode then
        ---@type XUiPanelDlcRelinkPopupRewardEquip
        self.PanelEquipNode = XUiPanelDlcRelinkPopupRewardEquip.New(self.PanelEquip, self)
    end
    self.PanelEquipNode:Open()
    self.PanelEquipNode:Refresh(self.EquipTemplateIds)
end

function XUiDlcRelinkPopupRewardDetail:ClosePanelEquip()
    if self.PanelEquipNode then
        self.PanelEquipNode:Close()
    else
        self.PanelEquip.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkPopupRewardDetail:RefreshPanelCatalyst()
    if not self.PanelCatalystNode then
        ---@type XUiPanelDlcRelinkPopupRewardCatalyst
        self.PanelCatalystNode = XUiPanelDlcRelinkPopupRewardCatalyst.New(self.PanelCatalyst, self)
    end
    self.PanelCatalystNode:Open()
    self.PanelCatalystNode:Refresh(self.ItemIds)
end

function XUiDlcRelinkPopupRewardDetail:ClosePanelCatalyst()
    if self.PanelCatalystNode then
        self.PanelCatalystNode:Close()
    else
        self.PanelCatalyst.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 顶部页签（装备/材料）
function XUiDlcRelinkPopupRewardDetail:InitTab()
    self.PanelTab:Init({ self.BtnTabEquip, self.BtnTabItem }, handler(self, self.OnBtnTabClick))
end

function XUiDlcRelinkPopupRewardDetail:OnBtnTabClick(index)
    self.CurSelectTabIndex = index
    if index == TabIndex.Equip then
        self:ClosePanelCatalyst()
        self:RefreshPanelEquip()
    else
        self:ClosePanelEquip()
        self:RefreshPanelCatalyst()
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkPopupRewardDetail:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkPopupRewardDetail:OnBtnCloseClick()
    self:Close()
end
--endregion

return XUiDlcRelinkPopupRewardDetail
