-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderBubblePtDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtNextPt UnityEngine.UI.Text
---@field ImgExp UnityEngine.UI.Image
---@field TxtDesc UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderBubblePtDetail = XClass(XUiNode, "XUiHaru2CommanderBubblePtDetail")

function XUiHaru2CommanderBubblePtDetail:OnStart()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderBubblePtDetail:OnEnable()
end

function XUiHaru2CommanderBubblePtDetail:OnDisable()
end

function XUiHaru2CommanderBubblePtDetail:OnDestroy()
end

function XUiHaru2CommanderBubblePtDetail:RegisterComponentListeners()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
end

function XUiHaru2CommanderBubblePtDetail:OnBtnDetailCloseClick()
    self:Close()
end

---强化点发放规则Tip
---@param entity XCommanderVersionEntity
function XUiHaru2CommanderBubblePtDetail:Refresh(entity)
    if not entity then
        return
    end

    if entity:IsPeakMax() then
        -- 巅峰满级后点数不再发放
        self.TxtNextPt.text = XUiHelper.GetText("CommanderPtMax")
        self.ImgExp.fillAmount = 1
    else
        local curExp, needExp = entity:GetPeakExpProgress()

        self.TxtNextPt.text = XUiHelper.GetText("CommanderPtNextProgress", curExp, needExp)
        self.ImgExp.fillAmount = needExp > 0 and curExp / needExp or 0
    end

    self.TxtDesc.text = XUiHelper.GetText("CommanderPtDetailDesc")
end

return XUiHaru2CommanderBubblePtDetail
