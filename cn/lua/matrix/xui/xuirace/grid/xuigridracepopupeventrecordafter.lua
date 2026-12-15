-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRacePopupEventRecordAfter : XUiNode
---@field RImgZs UnityEngine.UI.RawImage
---@field StandIcon UnityEngine.UI.RawImage
---@field TxtName UnityEngine.UI.Text
---@field TxtEventDetail UnityEngine.UI.Text
---@field BtnLike XUiComponent.XUiButton
---@field BtnFunny XUiComponent.XUiButton
-- ======== AUTO FIELDS END ========
local XUiGridRacePopupEventRecordAfter = XClass(XUiNode, "XUiGridRacePopupEventRecordAfter")

function XUiGridRacePopupEventRecordAfter:OnStart()
end

function XUiGridRacePopupEventRecordAfter:OnEnable()
end

function XUiGridRacePopupEventRecordAfter:OnDisable()
end

function XUiGridRacePopupEventRecordAfter:OnDestroy()
end

---@param data XRaceEventRecord
function XUiGridRacePopupEventRecordAfter:Refresh(data)
    self.TxtName.text = data.Name
    self.TxtEventDetail.text = data.Decs
    self.StandIcon:SetRawImage(data.Icon)
    self.RImgZs:SetRawImage(data.IconBg)
    self.BtnLike:SetButtonState(CS.UiButtonState.Normal)
    self.BtnFunny:SetButtonState(CS.UiButtonState.Normal)
end

return XUiGridRacePopupEventRecordAfter
