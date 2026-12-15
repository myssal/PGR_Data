---@class XUiGridDyeMergeColorTips: XUiNode
---@field protected _Control
---@field Parent
local XUiGridDyeMergeColorTips = XClass(XUiNode, "XUiGridDyeMergeColorTips")

function XUiGridDyeMergeColorTips:OnStart()
    self.GridColorTips:AddEventListener(handler(self, self._OnColorTipsClick))
end

---@param colorId number
function XUiGridDyeMergeColorTips:SetColorId(colorId)
    self._ColorId = colorId
end

---@return number
function XUiGridDyeMergeColorTips:GetColorId()
    return self._ColorId
end

---@param clickHandler fun(tipsGrid:XUiGridDyeMergeColorTips)
function XUiGridDyeMergeColorTips:SetColorTipsClickHandler(clickHandler)
    self._ColorTipsClickHandler = clickHandler
end

---@param isSelected boolean
function XUiGridDyeMergeColorTips:SetSelected(isSelected)
    self.ImgSelect.gameObject:SetActiveEx(isSelected)
end

function XUiGridDyeMergeColorTips:PlayUnlockFx()
    self.FxUnlocked.gameObject:SetActiveEx(true)
end

function XUiGridDyeMergeColorTips:StopUnlockFx()
    self.FxUnlocked.gameObject:SetActiveEx(false)
end

function XUiGridDyeMergeColorTips:_OnColorTipsClick()
    if self._ColorTipsClickHandler then
        self._ColorTipsClickHandler(self)
    end
end

---@param icons string[]
function XUiGridDyeMergeColorTips:RefreshIcons(icons)
    if self.ImgJia then
        self.ImgJia.gameObject:SetActiveEx(not string.IsNilOrEmpty(icons[3]))
    end

    for i = 1, 10 do
        local ui = self["RImgColor" .. i]

        if ui then
            if not string.IsNilOrEmpty(icons[i]) then
                ui.gameObject:SetActiveEx(true)
                ui:SetRawImage(icons[i])
            else
                ui.gameObject:SetActiveEx(false)    
            end
        else
            -- 索引是连续的
            break
        end
    end
end

return XUiGridDyeMergeColorTips