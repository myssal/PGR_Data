local XUiHaru2CommanderBubblePositioner = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainSkillDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtSkillName UnityEngine.UI.Text
---@field TxtSkillDesc UnityEngine.UI.Text
---@field TxtActiveCondition UnityEngine.UI.Text
---@field RImgSkillIcon UnityEngine.UI.RawImage
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainSkillDetail = XClass(XUiNode, "XUiHaru2CommanderCultureMainSkillDetail")

function XUiHaru2CommanderCultureMainSkillDetail:OnStart()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
    self._BubbleRect = self.Transform:Find("BubbleDetail")
end

function XUiHaru2CommanderCultureMainSkillDetail:OnEnable()
end

function XUiHaru2CommanderCultureMainSkillDetail:OnDisable()
end

function XUiHaru2CommanderCultureMainSkillDetail:OnDestroy()
end

function XUiHaru2CommanderCultureMainSkillDetail:OnBtnDetailCloseClick()
    self:Close()
end

---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderCultureMainSkillDetail:Refresh(skillShow, anchorRect)
    if not skillShow then
        return
    end

    if not string.IsNilOrEmpty(skillShow.Icon) then
        self.RImgSkillIcon:SetImage(skillShow.Icon)
    end

    self.TxtSkillName.text = skillShow.Name
    self.TxtSkillDesc.text = XUiHelper.ReplaceTextNewLine(skillShow.Desc)
    self.TxtActiveCondition.gameObject:SetActiveEx(true)
    self.TxtActiveCondition.text = skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked
            and XUiHelper.GetText("CommanderBonusSkillActivated")
            or XUiHelper.GetText("CommanderPeakSkillUnlockLevel", skillShow.UnlockLevel)

    self:_RefreshPosition(anchorRect)
end

function XUiHaru2CommanderCultureMainSkillDetail:_RefreshPosition(anchorRect)
    if XTool.UObjIsNil(anchorRect) or XTool.UObjIsNil(self._BubbleRect) then
        return
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._BubbleRect)
    XUiHaru2CommanderBubblePositioner.RefreshPosition(self._BubbleRect, anchorRect)
end

return XUiHaru2CommanderCultureMainSkillDetail
