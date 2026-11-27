local XUiGridDlcRelinkPopupEquipAttribute = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkPopupEquipAttribute")
---@class XUiDlcRelinkPopupEquipReformResult : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkPopupEquipReformResult = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupEquipReformResult")

function XUiDlcRelinkPopupEquipReformResult:OnAwake()
    self:RegisterUiEvents()
    self.GridAttribute.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkPopupEquipAttribute[]
    self.AttributeGridList = {}
end

---@param attributeSlots XDlcRelinkEquipAttributeSlot[]
function XUiDlcRelinkPopupEquipReformResult:OnStart(attributeSlots)
    if XTool.IsTableEmpty(attributeSlots) then
        for index = 1, #self.AttributeGridList do
            self.AttributeGridList[index]:Close()
        end
        return
    end

    local attributeCount = 0
    for _, slot in ipairs(attributeSlots) do
        if slot and slot.Attributes then
            for _, attribute in ipairs(slot.Attributes) do
                attributeCount = attributeCount + 1
                local grid = self.AttributeGridList[attributeCount]
                if not grid then
                    local go = XUiHelper.Instantiate(self.GridAttribute, self.PanelAttribute)
                    grid = XUiGridDlcRelinkPopupEquipAttribute.New(go, self)
                    self.AttributeGridList[attributeCount] = grid
                end
                grid:Open()
                grid:Refresh(attribute, attributeCount)
            end
        end
    end

    for index = attributeCount + 1, #self.AttributeGridList do
        self.AttributeGridList[index]:Close()
    end
end

function XUiDlcRelinkPopupEquipReformResult:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
end

function XUiDlcRelinkPopupEquipReformResult:OnBtnBackClick()
    self:Close()
end

return XUiDlcRelinkPopupEquipReformResult
