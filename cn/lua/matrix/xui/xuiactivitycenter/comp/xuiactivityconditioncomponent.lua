local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")

---@class XUiActivityConditionComponent : XUiActivityComponentBase
local XUiActivityConditionComponent = XClass(XUiActivityComponentBase, "XUiActivityConditionComponent")

---活动条件提示显隐：只切槽内内容节点 PanelCondition；共享宿主 ComActivityReward 的 activeSelf 归框架，业务不得改
function XUiActivityConditionComponent:Show(show)
    self.PanelCondition.gameObject:SetActiveEx(show)
end

function XUiActivityConditionComponent:SetText(text)
    self.TxtCondition.text = text
end

function XUiActivityConditionComponent:Refresh(activityId)
    local agency = XMVCA.XActivityCenter
    local isOpen = agency:ExCheckInTime(activityId)
    self:Show(not isOpen)
    if not isOpen then
        local cfg = agency:GetActivityCfgById(activityId)
        local desc = cfg and cfg.ShortDes or ""
        if desc == "" then
            desc = CS.XTextManager.GetText("ActivityNotOpen")
        end
        self:SetText(desc)
    end
end

return XUiActivityConditionComponent
