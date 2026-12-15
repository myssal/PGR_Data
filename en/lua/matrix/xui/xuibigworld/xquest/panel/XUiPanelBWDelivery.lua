local XUiGridBWDelivery = require("XUi/XUiBigWorld/XQuest/Grid/XUiGridBWDelivery")
---@class XUiPanelBWDelivery : XUiNode
---@field GameObject UnityEngine.GameObject
---@field Transform UnityEngine.Transform
---@field Parent XUiBigWorldPopupDelivery
---@field _GirdItems XUiGridBWDelivery[]
local XUiPanelBWDelivery = XClass(XUiNode, "XUiPanelBWDelivery")

function XUiPanelBWDelivery:OnStart()
    self._GirdItems = {}
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnRequire:AddEventListener(handler(self, self.OnBtnRequireClick))
end

function XUiPanelBWDelivery:OnEnable()
    self.Parent:PlayAnimation("PanelRightEnable")
end

function XUiPanelBWDelivery:InitCb()
end

function XUiPanelBWDelivery:InitView()
end

function XUiPanelBWDelivery:Refresh(questId, objectiveId, itemList)
    local template = XMVCA.XBigWorldQuest:GetObjectiveNodeConfig(XMVCA.XBigWorldQuest.BTreeClassification.Quest, questId, objectiveId)

    local subTitle = template.DeliverSubTitle
    local itemTitle = template.DeliverBehaviorDesc
    local background = template.DeliverBgPath
    local btnText = template.DeliverBtnText

    self.TxtTitle.text = template.DeliverTitle
    self.TxtDesc.text = template.DeliverDesc

    if not string.IsNilOrEmpty(subTitle) then
        self.TxtName.text = subTitle
    end
    if not string.IsNilOrEmpty(itemTitle) then
        self.TxtItem.text = itemTitle
    end
    if not string.IsNilOrEmpty(background) then
        self.ImgBg:SetImage(background)
    end
    if not string.IsNilOrEmpty(btnText) then
        self.BtnRequire:SetNameByGroup(0, btnText)
    end
    
    XTool.UpdateDynamicItem(self._GirdItems, self:SortDeliver(itemList), self.GridItem, XUiGridBWDelivery, self)
end

function XUiPanelBWDelivery:OnBtnCloseClick()
    self.Parent:DoClose()
end

function XUiPanelBWDelivery:OnBtnRequireClick()
    self.Parent:DoDeliver()
end

function XUiPanelBWDelivery:DoDeliverToBag(data, isBag)
    self.Parent:DoDeliverToBag(data, isBag)
end

function XUiPanelBWDelivery:DoBagToDeliver(data)
    self.Parent:DoBagToDeliver(data)
end

function XUiPanelBWDelivery:IsManualDeliver()
    return self.Parent:IsManualDeliver()
end

function XUiPanelBWDelivery:SortDeliver(list)
    if XTool.IsTableEmpty(list) or #list == 1 then
        return list
    end
    table.sort(list, function(a, b)
        local sortA = a.Sort or 0
        local sortB = b.Sort or 0
        if sortA ~= 0 and sortB ~= 0 then
            return sortA < sortB
        end
        return sortA > sortB
    end)
    return list
end

return XUiPanelBWDelivery