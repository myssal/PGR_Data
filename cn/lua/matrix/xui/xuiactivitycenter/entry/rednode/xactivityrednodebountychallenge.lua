local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeBountyChallenge : XActivityRedNodeBase
local XActivityRedNodeBountyChallenge = XClass(XActivityRedNodeBase, "XActivityRedNodeBountyChallenge")

local function CheckGotoBtnRedPoint()
    return XMVCA.XBountyChallenge:IsRed()
end

---任务按钮蓝点只看可领任务，不含新 boss 关卡（那一路归 GotoBtn）
local function CheckTaskBtnRedPoint()
    return XMVCA.XBountyChallenge:CheckTaskRedPoint()
end

function XActivityRedNodeBountyChallenge:OnInitChildren(config)
    return {
        { Key = "GotoBtn", RPCustomCheck = CheckGotoBtnRedPoint },
        { Key = "FuncBtnTask", RPCustomCheck = CheckTaskBtnRedPoint },
    }
end

return XActivityRedNodeBountyChallenge
