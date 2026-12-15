local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

local XUiGridGachaAlpha700CourseReward = XClass(nil, "XUiGridGachaAlpha700CourseReward")

function XUiGridGachaAlpha700CourseReward:Ctor(rootUi, node)
    self._Grid = XUiGridCommon.New(rootUi, node)
    self._Grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
        XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
    end)
end

function XUiGridGachaAlpha700CourseReward:Refresh(reward, received)
    local grid = self._Grid
    grid.GameObject:SetActiveEx(reward ~= nil)
    if not reward then
        return
    end

    grid:Refresh(reward)
    grid:SetReceived(received)
    grid:ShowCount(not received)
    if received then
        grid.RImgReceivedIcon:SetRawImage(grid.GoodsShowParams.Icon)
    end
end

return XUiGridGachaAlpha700CourseReward
