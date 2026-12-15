local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeBountyChallenge : XActivityRedNodeBase
local XActivityRedNodeBountyChallenge = XClass(XActivityRedNodeBase, "XActivityRedNodeBountyChallenge")

local function CheckGotoBtnRedPoint()
    return XMVCA.XBountyChallenge:IsRed()
end

function XActivityRedNodeBountyChallenge:OnInitChildren(config)
    return {
        { Key = "GotoBtn", RPCustomCheck = CheckGotoBtnRedPoint },
    }
end

return XActivityRedNodeBountyChallenge
