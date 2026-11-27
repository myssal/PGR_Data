-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSkillDetailLayoutView : XUiNode 技能详情内容面板（技能文本+信号球）
---@field TxtSSName UnityEngine.UI.Text 小技能名
---@field TxtSSkillDetail UnityEngine.UI.Text 小技能详情
---@field TxtBSName UnityEngine.UI.Text 大招名
---@field TxtBSkillDetail UnityEngine.UI.Text 大招详情
---@field GridSkillBall UnityEngine.RectTransform 信号球模板
---@field GridSkillCountBall UnityEngine.RectTransform 信号球计数模板
---@field ImgIconBall UnityEngine.UI.RawImage 信号球计数图标（模板子节点）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightSkillDetailView
---@field _Control XRaceControl
local XUiRaceFightSkillDetailLayoutView = XClass(XUiNode, "XUiRaceFightSkillDetailLayoutView")

function XUiRaceFightSkillDetailLayoutView:OnStart()
    self.GridSkillBall.gameObject:SetActive(false)
    self._SignalSkillBallUi = {}
    self._SignalSkillBallCounUi = {}
    self._SkillDefaultCount = {}
    self._SkillCount = {0,0,0,0}
end

function XUiRaceFightSkillDetailLayoutView:OnGetLuaEvents()
    return { XEventId.EVENT_RACE_GAME_POWER_UPDATE, }
end

function XUiRaceFightSkillDetailLayoutView:OnNotify(event, actorIndex, powerIndex, powerCnt)
    if actorIndex == self._index and event == XEventId.EVENT_RACE_GAME_POWER_UPDATE then
        self:_UpdatePower()
    end
end

function XUiRaceFightSkillDetailLayoutView:_UpdatePower()
    if not self._skConfig then return end

    local hasShow = self._Control:GetSkillShowList(self._index, self._skConfig)
    local singalBallCosts = self._skConfig.SignalBallCosts
    local cellIndex = 1
    for i = 1, 5 do
        local signalBallIndex = i == 5 and 0 or i
        local needCnt = singalBallCosts[signalBallIndex] or 0
        if needCnt > 0 then
            for j = 1, needCnt do
                local cell = self._SignalSkillBallUi[cellIndex]
                if not cell then
                    local go = CS.UnityEngine.Object.Instantiate(self.GridSkillBall, self.GridSkillBall.transform.parent)
                    cell = XUiNode.New(go, self)
                    self._SignalSkillBallUi[cellIndex] = cell
                end
                local iconPath = self._Control:GetRaceSignalBallIconById(signalBallIndex)
                cell.Off:SetRawImage(iconPath)
                cell.On:SetRawImage(iconPath)
                cell:Open()
                cell.On.gameObject:SetActive(j <= (hasShow[signalBallIndex] or 0))
                cellIndex = cellIndex + 1
            end
        end
    end
    for i = cellIndex, #self._SignalSkillBallUi do
        self._SignalSkillBallUi[i]:Close()
    end

    for i = 1, 4 do
        self._SignalSkillBallCounUi[i].TxtNum.text = "x" .. self._Control:GetRacePowerCount(self._index, i) or 0
    end
end

function XUiRaceFightSkillDetailLayoutView:SetRaceId(id, index)
    self._index = index
    self._config = self._Control:GetRaceCharacterById(id)

    local skillConfig1 = self._Control:GetRaceCharacterSkillById(self._config.NormalSkill)
    self.TxtSSName.text = skillConfig1.Name
    self.TxtSSkillDetail.text = skillConfig1.Desc
    self._skConfig = self._Control:GetRaceCharacterSkillById(self._config.UltraSkill)
    self.TxtBSName.text = self._skConfig.Name
    self.TxtBSkillDetail.text = self._skConfig.Desc

    XTool.UpdateDynamicItemByUiCache(self._SignalSkillBallCounUi, self._SkillCount, self.GridSkillCountBall.transform.parent, nil, self, 0)

    for i = 1, 4 do
        local iconPath1 = self._Control:GetRaceSignalBallIconById(i)
        self._SignalSkillBallCounUi[i].ImgIconBall:SetRawImage(iconPath1)
    end

    self:_UpdatePower()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
end

return XUiRaceFightSkillDetailLayoutView
