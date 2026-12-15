---@class XRaceUtil 赛马模块工具集
local XRaceUtil = XClass(nil, "XRaceUtil")

---设置按钮状态并缓存 TempState（按钮选中态由 XUiButton State 驱动，不自行控制勾节点）
---@param btnInstance XUiComponent.XUiButtonExt
---@param status XUiButtonState
function XRaceUtil.SetBtnStatusPro(btnInstance, status)
    btnInstance:SetButtonState(status)
    btnInstance.TempState = status
end

return XRaceUtil
