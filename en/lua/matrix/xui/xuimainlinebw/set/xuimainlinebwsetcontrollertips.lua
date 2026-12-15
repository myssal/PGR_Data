
---@class XUiMainLineBWSetControllerTips : XUiBigWorldSetControllerTipsPartial
local XUiMainLineBWSetControllerTips = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSetControllerTips")
local XUiSetControllerTipsGroup = require("XUi/XUiCommon/XUiSetControllerTipsGroup")

function XUiMainLineBWSetControllerTips:OnStart()
    if self.UIHaru2SetControllerTipsGroup then
        self.UISetControllerTipsGroup = XUiSetControllerTipsGroup.New(self.UIHaru2SetControllerTipsGroup, self)
    end
end

function XUiMainLineBWSetControllerTips:OnGetLuaEvents()
    return { XEventId.EVENT_CONTROLLER_TIPS_CHNAGE, }
end

function XUiMainLineBWSetControllerTips:OnGetEvents()
    return { XEventId.EVENT_INPUT_DEVICE_CHANGE, }
end

function XUiMainLineBWSetControllerTips:OnNotify(event, ...)
    if event == XEventId.EVENT_CONTROLLER_TIPS_CHNAGE or event == XEventId.EVENT_INPUT_DEVICE_CHANGE then
        local uiName = XUiManager.GetShowUIControllerTipsName()
        self:SetUIName(uiName)
    end
end

function XUiMainLineBWSetControllerTips:SetUIName(uiName)
    if self.UISetControllerTipsGroup then
        self.UISetControllerTipsGroup:SetUIName(uiName)
    end
end

return XUiMainLineBWSetControllerTips
