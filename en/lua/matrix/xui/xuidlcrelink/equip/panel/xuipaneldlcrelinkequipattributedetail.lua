local XUiGridDlcRelinkEquipAttributeDetail = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipAttributeDetail")
---@class XUiPanelDlcRelinkEquipAttributeDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkEquipDetail
---@field BtnSelect XUiComponent.XUiButton
local XUiPanelDlcRelinkEquipAttributeDetail = XClass(XUiNode, "XUiPanelDlcRelinkEquipAttributeDetail")

function XUiPanelDlcRelinkEquipAttributeDetail:OnStart()
    self.GridAttribute1.gameObject:SetActiveEx(false)
    self.GridAttribute2.gameObject:SetActiveEx(false)
    self.ImgChoose.gameObject:SetActiveEx(false)
    self.ImgDark.gameObject:SetActiveEx(false)
    self.BtnSelect:AddEventListener(handler(self, self.OnBtnSelectClick))
    self.BtnRemove:AddEventListener(handler(self, self.OnBtnRemoveClick))

    ---@type XUiGridDlcRelinkEquipAttributeDetail[]
    self.EquipAttributeGridList = {}

    self.OwnerEquipUid = 0
end

---@param attributes XDlcRelinkEquipAttribute[]
function XUiPanelDlcRelinkEquipAttributeDetail:Refresh(attributes, gridIndex, slotIndex, forceRefresh)
    self.Attributes = attributes
    self.SlotIndex = slotIndex or 0
    if XTool.IsTableEmpty(attributes) then
        return
    end

    local count = #attributes
    for index = 1, count do
        local grid = self.EquipAttributeGridList[index]
        if not grid then
            local go = self[string.format("GridAttribute%s", index)]
            if not go then
                XLog.Error("XUiPanelDlcRelinkEquipAttributeDetail:Refresh error: grid is nil, index:", index)
                return
            end
            grid = XUiGridDlcRelinkEquipAttributeDetail.New(go, self)
            self.EquipAttributeGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(attributes[index], gridIndex, forceRefresh)
    end
    for index = count + 1, #self.EquipAttributeGridList do
        self.EquipAttributeGridList[index]:Close()
    end
end

function XUiPanelDlcRelinkEquipAttributeDetail:SetBtnSelectActive(isActive)
    self.BtnSelect.gameObject:SetActiveEx(isActive)
end

function XUiPanelDlcRelinkEquipAttributeDetail:SetBtnRemoveActive(isActive)
    self.BtnRemove.gameObject:SetActiveEx(isActive)
end

-- 设置自选继承勾选态
---@param isChooseMode boolean 是否处于勾选模式
---@param isChosen boolean 是否已勾选
---@param reachMax boolean 是否已达到最大可选数量
function XUiPanelDlcRelinkEquipAttributeDetail:SetChooseState(isChooseMode, isChosen, reachMax)
    self:SetBtnSelectActive(isChooseMode)
    self.ImgChoose.gameObject:SetActiveEx(isChooseMode and isChosen)
    if isChooseMode then
        self.BtnSelect:SetButtonState(isChosen and CS.UiButtonState.Select or CS.UiButtonState.Normal)
        self.ImgDark.gameObject:SetActiveEx(reachMax and not isChosen)
    else
        self.ImgDark.gameObject:SetActiveEx(false)
    end
end

-- 自选继承按钮：转发给 EquipDetail 处理
function XUiPanelDlcRelinkEquipAttributeDetail:OnBtnSelectClick()
    if self.Parent and self.Parent.OnAttributeChooseClick then
        local result = self.Parent:OnAttributeChooseClick(self.SlotIndex)
        if not result then
            self.BtnSelect:SetButtonState(CS.UiButtonState.Normal)
        end
    end
end

-- 删除特性按钮：转发给 EquipDetail 处理
function XUiPanelDlcRelinkEquipAttributeDetail:OnBtnRemoveClick()
    if self.Parent and self.Parent.OnAttributeRemoveClick then
        self.Parent:OnAttributeRemoveClick(self.SlotIndex)
    end
end

return XUiPanelDlcRelinkEquipAttributeDetail
