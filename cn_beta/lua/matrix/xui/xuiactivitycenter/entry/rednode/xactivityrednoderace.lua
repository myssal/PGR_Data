local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeRace : XActivityRedNodeBase
local XActivityRedNodeRace = XClass(XActivityRedNodeBase, "XActivityRedNodeRace")

local function CheckTaskRedPoint()
    return XMVCA.XRace:CheckTaskRedPoint()
end

function XActivityRedNodeRace:OnInitChildren(config)
    return {
        { Key = "FuncBtnTask", RPCustomCheck = CheckTaskRedPoint },
        { Key = "FuncBtnShop", RPCustomCheck = function() return false end },
        { Key = "GotoBtn" },
    }
end

return XActivityRedNodeRace
