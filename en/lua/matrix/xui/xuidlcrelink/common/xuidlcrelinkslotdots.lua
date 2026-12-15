---@class XUiDlcRelinkSlotDots
---@field private _Control XDlcRelinkControl
---@field private _PanelDot UnityEngine.RectTransform
---@field private _SlotDotList UiObject[]
local XUiDlcRelinkSlotDots = XClass(nil, "XUiDlcRelinkSlotDots")

-- 共用装备节点的 UiObject 固定绑定 ImgDot1～ImgDot4
local SlotDotCount = 4

---@param ui XUiNode 星点所属节点，提供 PanelDot、ImgDot1～ImgDot4 和 Control
function XUiDlcRelinkSlotDots:Ctor(ui)
    self._Control = ui._Control
    self._PanelDot = ui.PanelDot
    self._SlotDotList = {}
    -- 首次刷新前缓存全部星点
    for index = 1, SlotDotCount do
        self._SlotDotList[index] = ui[string.format("ImgDot%s", index)]
    end
end

function XUiDlcRelinkSlotDots:Hide()
    if self._PanelDot then
        self._PanelDot.gameObject:SetActiveEx(false)
    end
end

---@param templateId number|nil 装备模板，空模板隐藏星点
---@param equipUid number|nil 实例装备Uid，模板预览时为空
---@param isNotSelf boolean|nil 是否读取他人装备
function XUiDlcRelinkSlotDots:Refresh(templateId, equipUid, isNotSelf)
    if not self._PanelDot then
        return
    end
    local maxSlotsNum = 0
    if XTool.IsNumberValid(templateId) then
        maxSlotsNum = self._Control:GetEquipDeputyFactorMaxSlotCount(templateId)
    end
    if maxSlotsNum <= 0 then
        self:Hide()
        return
    end

    local doubleFactorQualityList = self._Control:GetEquipDeputyFactorSlotDoubleFactorQualityList(equipUid, maxSlotsNum, isNotSelf)
    if XTool.IsTableEmpty(doubleFactorQualityList) then
        self:Hide()
        return
    end
    self._PanelDot.gameObject:SetActiveEx(true)

    for index = 1, maxSlotsNum do
        local grid = self._SlotDotList[index]
        if not grid then
            XLog.Error("XUiDlcRelinkSlotDots:Refresh missing dot grid: ImgDot" .. index)
            return
        end
        grid.gameObject:SetActiveEx(true)
        local imgDotOn = grid:GetObject("ImgDotOn", false)
        local imgDotOff = grid:GetObject("ImgDotOff", false)
        if not imgDotOn or not imgDotOff then
            XLog.Error("XUiDlcRelinkSlotDots:Refresh missing ImgDotOn or ImgDotOff in ImgDot" .. index)
            return
        end
        local factorQualityList = doubleFactorQualityList[index]
        local hasDoubleFactor = not XTool.IsTableEmpty(factorQualityList)
        imgDotOff.gameObject:SetActiveEx(not hasDoubleFactor)
        imgDotOn.gameObject:SetActiveEx(hasDoubleFactor)
        if hasDoubleFactor then
            local dotOnIcon = self._Control:GetClientConfig("EquipDeputyFactorSlotDotOnIcon" .. factorQualityList[1], factorQualityList[2])
            if not string.IsNilOrEmpty(dotOnIcon) then
                imgDotOn:SetSprite(dotOnIcon)
            end
        end
    end

    for index = maxSlotsNum + 1, SlotDotCount do
        local grid = self._SlotDotList[index]
        if grid then
            grid.gameObject:SetActiveEx(false)
        end
    end
end

return XUiDlcRelinkSlotDots
