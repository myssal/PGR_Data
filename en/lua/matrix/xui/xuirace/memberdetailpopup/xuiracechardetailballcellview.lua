-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceCharDetailBallCellView : XUiNode 信号球格（头像+万能球标签，CharDetailView 克隆模板的实例类）
---@field RImgPoint UnityEngine.UI.RawImage 信号球头像
---@field TxtTag UnityEngine.RectTransform 万能球标签（0号球显示）
---@field BgTxt UnityEngine.RectTransform 万能球标签（0号球显示）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceCharDetailView
---@field _Control XRaceControl
local XUiRaceCharDetailBallCellView = XClass(XUiNode, "XUiRaceCharDetailBallCellView")

--region 对外接口

---刷新（0=万能球带标签；其余=对应信号球图标）
---@param ballId number
function XUiRaceCharDetailBallCellView:Update(ballId)
    if ballId == 0 then
        self.RImgPoint:SetRawImage(self._Control:GetClientConfig("ZeroBallIcon"))
        self.BgTxt.gameObject:SetActiveEx(true)
    else
        self.RImgPoint:SetRawImage(self._Control:GetRaceSignalBallById(ballId).Icon)
        self.BgTxt.gameObject:SetActiveEx(false)
    end
end

--endregion

return XUiRaceCharDetailBallCellView
