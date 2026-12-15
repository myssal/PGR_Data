local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeAccumulateDraw : XActivityRedNodeBase
---累销活动红点节点（长驻 Agency，UI 未打开也能查）：
---- 有可领取奖励 → 亮（红点树聚合上浮到入口/列表/页签）
---- 溢出文案下发后的一次性提示 → 亮，进入界面后清除
---- 首亮由基类 First(Once) 提供
local XActivityRedNodeAccumulateDraw = XClass(XActivityRedNodeBase, "XActivityRedNodeAccumulateDraw")

---@return boolean
function XActivityRedNodeAccumulateDraw:CheckEntryRedPoint()
    local agency = XMVCA.XAccumulateExpend
    if not agency then
        return false
    end

    if not agency:CheckIsOpen() then
        return false
    end

    return agency:CheckHasReward() or agency:IsOverflowTipNew()
end

return XActivityRedNodeAccumulateDraw
