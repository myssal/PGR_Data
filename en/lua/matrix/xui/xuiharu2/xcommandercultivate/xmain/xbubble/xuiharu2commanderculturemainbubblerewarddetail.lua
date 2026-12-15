-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainBubbleRewardDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtDesc UnityEngine.UI.Text
---@field TxtNum UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainBubbleRewardDetail = XClass(XUiNode, "XUiHaru2CommanderCultureMainBubbleRewardDetail")

function XUiHaru2CommanderCultureMainBubbleRewardDetail:OnStart()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderCultureMainBubbleRewardDetail:OnEnable()
end

function XUiHaru2CommanderCultureMainBubbleRewardDetail:OnDisable()
end

function XUiHaru2CommanderCultureMainBubbleRewardDetail:OnDestroy()
end

function XUiHaru2CommanderCultureMainBubbleRewardDetail:RegisterComponentListeners()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
end

function XUiHaru2CommanderCultureMainBubbleRewardDetail:OnBtnDetailCloseClick()
    self:Close()
end

---补给包说明Tip
---@param entity XCommanderVersionEntity
function XUiHaru2CommanderCultureMainBubbleRewardDetail:Refresh(entity)
    if not entity then
        return
    end

    -- 显示当前已发放（背包中）的补给包数量：背包个数除以单次获得补给的阈值
    local threshold = entity:GetSupplyThreshold()
    
    self.TxtDesc.text = XUiHelper.GetText("CommanderSupplyDetailDesc")
    self.TxtNum.text = XUiHelper.GetText("CommanderSupplyIssuedCount",
            threshold > 0 and math.floor(entity:GetSupplyBoxCount() / threshold) or 0)
end

return XUiHaru2CommanderCultureMainBubbleRewardDetail
