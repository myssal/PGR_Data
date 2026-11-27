-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSkillTalkView : XUiNode 左侧技能喊话列表
---@field SkillTalkCellView UiObject 大招喊话模板
---@field SmallSkillTalkCellView UiObject 小技能提示模板
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
local XUiRaceFightSkillTalkView = XClass(XUiNode, "XUiRaceFightSkillTalkView")

function XUiRaceFightSkillTalkView:OnStart()
    self.SkillTalkCellView.gameObject:SetActiveEx(false)
    self.SmallSkillTalkCellView.gameObject:SetActiveEx(false)
    self._UltraSkillCache = {}
    self._SmallSkillCache = {}
    self._ActiveUltraSkills = {}
    self._ActiveSmallSkills = {}
    self._Sequence = 0
end

function XUiRaceFightSkillTalkView:OnEnable()
end

function XUiRaceFightSkillTalkView:OnDisable()
    for i = #self._ActiveUltraSkills, 1, -1 do
        self:_HideUltraSkill(i)
    end
    for i = #self._ActiveSmallSkills, 1, -1 do
        self:_HideSmallSkill(i)
    end
end

function XUiRaceFightSkillTalkView:OnDestroy()
    table.clear(self._ActiveUltraSkills)
    table.clear(self._ActiveSmallSkills)
    table.clear(self._UltraSkillCache)
    table.clear(self._SmallSkillCache)
end

function XUiRaceFightSkillTalkView:_Refresh()
    for i = 1, #self._ActiveUltraSkills do
        self._ActiveUltraSkills[i].Transform:SetAsLastSibling()
    end
    for i = 1, #self._ActiveSmallSkills do
        self._ActiveSmallSkills[i].Transform:SetAsLastSibling()
    end
end

function XUiRaceFightSkillTalkView:ShowSkill(actorIndex, charCfg, skillId)
    if skillId == charCfg.UltraSkill then
        self:_ShowUltraSkill(actorIndex, charCfg)
    elseif skillId == charCfg.NormalSkill then
        self:_ShowSmallSkill(charCfg)
    end
end

function XUiRaceFightSkillTalkView:_ShowUltraSkill(actorIndex, charCfg)
    self:_PrepareShow()
    local cell = self:_GetUltraSkillCell()
    cell:Show(charCfg, actorIndex, self._Sequence)
    self._ActiveUltraSkills[#self._ActiveUltraSkills + 1] = cell
    self:_Refresh()
end

function XUiRaceFightSkillTalkView:_ShowSmallSkill(charCfg)
    self:_PrepareShow()
    local cell = self:_GetSmallSkillCell()
    cell:Show(charCfg, self._Sequence)
    self._ActiveSmallSkills[#self._ActiveSmallSkills + 1] = cell
    self:_Refresh()
end

function XUiRaceFightSkillTalkView:_PrepareShow()
    self:Open()
    if #self._ActiveUltraSkills + #self._ActiveSmallSkills >= 2 then
        local ultra = self._ActiveUltraSkills[1]
        local small = self._ActiveSmallSkills[1]
        if ultra and (not small or ultra:GetSequence() < small:GetSequence()) then
            self:_HideUltraSkill(1)
        else
            self:_HideSmallSkill(1)
        end
    end
    self._Sequence = self._Sequence + 1
end

function XUiRaceFightSkillTalkView:_GetUltraSkillCell()
    if #self._UltraSkillCache > 0 then
        return table.remove(self._UltraSkillCache)
    end
    local cellClass = require("XUi/XUiRace/FightMain/SkillTalk/XUiGridRaceFightUltraSkillCellView")
    local go = CS.UnityEngine.Object.Instantiate(self.SkillTalkCellView, self.SkillTalkCellView.transform.parent)
    return cellClass.New(go, self)
end

function XUiRaceFightSkillTalkView:_GetSmallSkillCell()
    if #self._SmallSkillCache > 0 then
        return table.remove(self._SmallSkillCache)
    end
    local cellClass = require("XUi/XUiRace/FightMain/SkillTalk/XUiRaceFightSmallSkillTalkCellView")
    local go = CS.UnityEngine.Object.Instantiate(self.SmallSkillTalkCellView, self.SkillTalkCellView.transform.parent)
    return cellClass.New(go, self)
end

function XUiRaceFightSkillTalkView:_HideUltraSkill(index)
    local cell = table.remove(self._ActiveUltraSkills, index)
    cell:Recycle()
    self._UltraSkillCache[#self._UltraSkillCache + 1] = cell
end

function XUiRaceFightSkillTalkView:_HideSmallSkill(index)
    local cell = table.remove(self._ActiveSmallSkills, index)
    cell:Recycle()
    self._SmallSkillCache[#self._SmallSkillCache + 1] = cell
end

function XUiRaceFightSkillTalkView:HideUltraSkill(cell)
    for i = 1, #self._ActiveUltraSkills do
        if self._ActiveUltraSkills[i] == cell then
            self:_HideUltraSkill(i)
            self:_Refresh()
            return
        end
    end
end

function XUiRaceFightSkillTalkView:HideSmallSkill(cell)
    for i = 1, #self._ActiveSmallSkills do
        if self._ActiveSmallSkills[i] == cell then
            self:_HideSmallSkill(i)
            self:_Refresh()
            return
        end
    end
end

return XUiRaceFightSkillTalkView
