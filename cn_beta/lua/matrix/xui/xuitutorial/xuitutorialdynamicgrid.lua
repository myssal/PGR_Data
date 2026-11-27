local XUiFightTutorialDynamicGrid = require("XUi/XUiFightTutorial/XUiFightTutorialDynamicGrid")

---@class XUiTutorialDynamicGrid : XUiFightTutorialDynamicGrid
local XUiTutorialDynamicGrid = XClass(XUiFightTutorialDynamicGrid, "XUiTutorialDynamicGrid")

function XUiTutorialDynamicGrid:SetIsSelected(isSelected)
    self.Super.SetIsSelected(self, isSelected)

    if not isSelected or not self.Data or self.Data.AssetType ~= 1 then
        return
    end

    if self.Video:IsPlaying() and not self.Video:IsPaused() then
        return
    end

    self:Play()
end

return XUiTutorialDynamicGrid
