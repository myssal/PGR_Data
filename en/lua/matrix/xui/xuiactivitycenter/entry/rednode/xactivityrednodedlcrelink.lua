local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeDlcRelink : XActivityRedNodeBase
local XActivityRedNodeDlcRelink = XClass(XActivityRedNodeBase, "XActivityRedNodeDlcRelink")

function XActivityRedNodeDlcRelink:CheckEntryRedPoint()
    return XMVCA.XDlcRelink:ExCheckIsShowRedPoint()
end

return XActivityRedNodeDlcRelink
