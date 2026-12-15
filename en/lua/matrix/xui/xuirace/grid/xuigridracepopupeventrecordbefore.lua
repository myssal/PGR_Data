-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRacePopupEventRecordBefore : XUiNode
---@field RImgZs UnityEngine.UI.RawImage
---@field StandIcon UnityEngine.UI.RawImage
---@field TxtName UnityEngine.UI.Text
---@field TxtRecordDetail UnityEngine.UI.Text
---@field BtnLike XUiComponent.XUiButton
---@field BtnFunny XUiComponent.XUiButton
-- ======== AUTO FIELDS END ========
local XUiGridRacePopupEventRecordBefore = XClass(XUiNode, "XUiGridRacePopupEventRecordBefore")

function XUiGridRacePopupEventRecordBefore:OnStart()
end

function XUiGridRacePopupEventRecordBefore:OnEnable()
end

function XUiGridRacePopupEventRecordBefore:OnDisable()
end

function XUiGridRacePopupEventRecordBefore:OnDestroy()
end

---@param data XRaceEventRecord
function XUiGridRacePopupEventRecordBefore:Refresh(data)
    self.TxtName.text = data.Name
    self.TxtRecordDetail.text = data.Decs
    self.StandIcon:SetRawImage(data.Icon)
    self.RImgZs:SetRawImage(data.IconBg)
    self.BtnLike:SetButtonState(CS.UiButtonState.Normal)
    self.BtnFunny:SetButtonState(CS.UiButtonState.Normal)
end

return XUiGridRacePopupEventRecordBefore
