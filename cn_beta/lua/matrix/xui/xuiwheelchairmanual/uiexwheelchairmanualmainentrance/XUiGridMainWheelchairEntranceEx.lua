---@class XUiGridMainWheelchairEntranceEx: XUiNode
---@field _Control XWheelchairManualControl
local XUiGridMainWheelchairEntranceEx = XClass(XUiNode, 'XUiGridMainWheelchairEntranceEx')
local XUiGridBubbleShow = require('XUi/XUiWheelchairManual/UiExWheelchairManualMainEntrance/XUiGridBubbleShow')

---@param rootUi XLuaUi
function XUiGridMainWheelchairEntranceEx:OnStart(rootUi)
    self.RootUi = rootUi
    self.CommonTaskRewardLeft = self.Transform:LoadPrefabEx(XMVCA.XWheelchairManual:GetWheelchairManualConfigString('ExmainEntranceBubbleResPath'))
    
    if self.CommonTaskRewardLeft then
        self.CommonTaskRewardLeft.transform:SetAsFirstSibling()
        self.CommonTaskRewardLeft.gameObject:SetActiveEx(false)
        self.BubbleShow = XUiGridBubbleShow.New(self.CommonTaskRewardLeft, self, self.RootUi)
    end
end

function XUiGridMainWheelchairEntranceEx:OnEnable()
    self:RefreshBubbleShow()
end

function XUiGridMainWheelchairEntranceEx:OnGetLuaEvents()
    return {
        XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE,
    }
end

function XUiGridMainWheelchairEntranceEx:OnNotify(event)
    if event == XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE then
        self:RefreshBubbleShow()
    end
end

function XUiGridMainWheelchairEntranceEx:RefreshBubbleShow()
    if not self.BubbleShow then
        return
    end

    local showList = self._Control:GetMainEntranceRewardPreviewList()

    if XTool.IsTableEmpty(showList) then
        self.BubbleShow:Close()
        return
    end

    self.BubbleShow:Open()
    self.BubbleShow:RefreshBubbleShow(showList)
end


return XUiGridMainWheelchairEntranceEx