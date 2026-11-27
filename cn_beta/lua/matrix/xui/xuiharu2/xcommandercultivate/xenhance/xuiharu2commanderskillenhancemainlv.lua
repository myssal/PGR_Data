-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillEnhanceMainLv : XUiNode
---@field TxtCurLevel UnityEngine.UI.Text
---@field TxtMaxLevel UnityEngine.UI.Text
---@field ImgExp UnityEngine.UI.Image
---@field TxtExp UnityEngine.UI.Text
---@field TagMAX UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillEnhanceMainLv = XClass(XUiNode, "XUiHaru2CommanderSkillEnhanceMainLv")

function XUiHaru2CommanderSkillEnhanceMainLv:OnStart()
end

function XUiHaru2CommanderSkillEnhanceMainLv:OnEnable()
end

function XUiHaru2CommanderSkillEnhanceMainLv:OnDisable()
end

function XUiHaru2CommanderSkillEnhanceMainLv:OnDestroy()
end

function XUiHaru2CommanderSkillEnhanceMainLv:Refresh()
    if not self._Control:IsDataValid() then
        return
    end

    local curLevel = self._Control:GetBaseLevel()
    local maxLevel = self._Control:GetMaxBaseLevel()
    local curExp, needExp = self._Control:GetBaseExpProgress()
    local isMax = self._Control:IsBaseLevelMax()

    self.TxtCurLevel.text = tostring(curLevel)
    self.TxtMaxLevel.text = string.format("/%d", maxLevel)

    -- 满级后隐藏经验数值，仅显示MAX标记
    self.TxtExp.gameObject:SetActiveEx(not isMax)

    if not isMax then
        self.TxtExp.text = string.format("%d/%d", math.min(curExp, needExp), needExp)
    end

    if isMax then
        self.ImgExp.fillAmount = 1
        self.TagMAX.gameObject:SetActiveEx(true)
    else
        self.ImgExp.fillAmount = needExp > 0 and curExp / needExp or 0
        self.TagMAX.gameObject:SetActiveEx(false)
    end
end

return XUiHaru2CommanderSkillEnhanceMainLv
