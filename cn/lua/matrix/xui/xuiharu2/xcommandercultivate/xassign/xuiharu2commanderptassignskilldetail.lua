local XUiHaru2CommanderBubblePositioner = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderPtAssignSkillDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtSkillName UnityEngine.UI.Text
---@field TxtSkillDesc UnityEngine.UI.Text
---@field TxtActiveCondition UnityEngine.UI.Text
---@field BtnActive XUiComponent.XUiButton
---@field RImgSkillIcon UnityEngine.UI.RawImage
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderPtAssignSkillDetail = XClass(XUiNode, "XUiHaru2CommanderPtAssignSkillDetail")

function XUiHaru2CommanderPtAssignSkillDetail:OnStart()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
    self._BubbleRect = self.Transform:Find("BubbleDetail")
end

function XUiHaru2CommanderPtAssignSkillDetail:OnEnable()
end

function XUiHaru2CommanderPtAssignSkillDetail:OnDisable()
end

function XUiHaru2CommanderPtAssignSkillDetail:OnDestroy()
end

function XUiHaru2CommanderPtAssignSkillDetail:OnBtnDetailCloseClick()
    self:Close()
end

---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderPtAssignSkillDetail:Refresh(skillShow, anchorRect)
    if not skillShow then
        return
    end

    if not string.IsNilOrEmpty(skillShow.Icon) then
        self.RImgSkillIcon:SetImage(skillShow.Icon)
    end

    self.TxtSkillName.text = skillShow.Name
    self.TxtSkillDesc.text = XUiHelper.ReplaceTextNewLine(skillShow.Desc)
    self.TxtActiveCondition.gameObject:SetActiveEx(true)
    self.BtnActive.gameObject:SetActiveEx(false)

    if skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked then
        self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillActivated")
    elseif skillShow.State == XEnumConst.Commander.BonusSkillState.Unlockable then
        self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillPendingActivation")
    else
        self.TxtActiveCondition.text = XUiHelper.GetText("CommanderPeakSkillUnlockLevel", skillShow.UnlockLevel)
    end

    self:_RefreshPosition(anchorRect)
end

function XUiHaru2CommanderPtAssignSkillDetail:_RefreshPosition(anchorRect)
    if XTool.UObjIsNil(anchorRect) or XTool.UObjIsNil(self._BubbleRect) then
        return
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._BubbleRect)
    XUiHaru2CommanderBubblePositioner.RefreshPosition(self._BubbleRect, anchorRect)
end

return XUiHaru2CommanderPtAssignSkillDetail
