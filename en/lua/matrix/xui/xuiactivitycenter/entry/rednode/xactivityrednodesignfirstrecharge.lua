local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeSignFirstRecharge : XActivityRedNodeBase
local XActivityRedNodeSignFirstRecharge = XClass(XActivityRedNodeBase, "XActivityRedNodeSignFirstRecharge")

function XActivityRedNodeSignFirstRecharge:OnInitChildren()
    return {
        { Key = "BtnGet", RPCondition = { XRedPointConditions.Types.CONDITION_PURCHASE_GET_RERARGE } },
    }
end

return XActivityRedNodeSignFirstRecharge
