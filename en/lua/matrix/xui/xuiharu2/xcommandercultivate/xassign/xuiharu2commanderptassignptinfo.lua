-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderPtAssignPtInfo : XUiNode
---@field RImgChapterLogo UnityEngine.UI.RawImage
---@field TxtActiveTitle UnityEngine.UI.Text
---@field TxtNextPtLabel UnityEngine.UI.Text
---@field TxtActiveNum UnityEngine.UI.Text
---@field BtnAttrInfo XUiComponent.XUiButton
---@field TxtNextPtValue UnityEngine.UI.Text
---@field ImgBar UnityEngine.UI.Image
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderPtAssignPtInfo = XClass(XUiNode, "XUiHaru2CommanderPtAssignPtInfo")

function XUiHaru2CommanderPtAssignPtInfo:OnStart()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderPtAssignPtInfo:OnEnable()
end

function XUiHaru2CommanderPtAssignPtInfo:OnDisable()
end

function XUiHaru2CommanderPtAssignPtInfo:OnDestroy()
end

function XUiHaru2CommanderPtAssignPtInfo:RegisterComponentListeners()
    self.BtnAttrInfo:AddEventListener(Handler(self, self.OnBtnAttrInfoClick))
end

function XUiHaru2CommanderPtAssignPtInfo:OnBtnAttrInfoClick()
    if self._VersionEntity then
        self.Parent:ShowBubblePtDetail(self._VersionEntity)
    end
end

---@param entity XCommanderVersionEntity
function XUiHaru2CommanderPtAssignPtInfo:Refresh(entity)
    if not entity then
        return
    end

    self._VersionEntity = entity

    local chapterLogo = entity:GetChapterLogo()

    if self.RImgChapterLogo and not string.IsNilOrEmpty(chapterLogo) then
        self.RImgChapterLogo:SetImage(chapterLogo)
    end

    -- 已激活强化点数量
    self.TxtActiveNum.text = tostring(entity:GetTotalPoints())

    -- 距离下一点数进度（满级后只显示MAX，隐藏“距离下一点数”标签，进度条置空）
    local isPeakMax = entity:IsPeakMax()

    if self.TxtNextPtLabel then
        self.TxtNextPtLabel.gameObject:SetActiveEx(not isPeakMax)
    end

    if isPeakMax then
        self.TxtNextPtValue.text = XUiHelper.GetText("CommanderPtMax")
        self.ImgBar.fillAmount = 0
    else
        local curExp, needExp = entity:GetPeakExpProgress()

        self.TxtNextPtValue.text = string.format("%d/%d", curExp, needExp)
        self.ImgBar.fillAmount = needExp > 0 and curExp / needExp or 0
    end
end

return XUiHaru2CommanderPtAssignPtInfo
