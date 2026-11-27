-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSmallSkillTalkCellView : XUiNode 小技能提示单格
---@field RImgHead UnityEngine.UI.RawImage 角色头像
---@field ImgBg1 UnityEngine.UI.Image 所属队伍染色背景
---@field TxtTalk UnityEngine.UI.Text 小技能名称 
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightSkillTalkView
---@field _Control XRaceControl
local XUiRaceFightSmallSkillTalkCellView = XClass(XUiNode, "XUiRaceFightSmallSkillTalkCellView")

function XUiRaceFightSmallSkillTalkCellView:OnStart()
end

function XUiRaceFightSmallSkillTalkCellView:OnEnable()
end

function XUiRaceFightSmallSkillTalkCellView:OnDisable()
    self:_SetEvent(false)
end

function XUiRaceFightSmallSkillTalkCellView:OnDestroy()
    self:_SetEvent(false)
end

function XUiRaceFightSmallSkillTalkCellView:Show(charCfg, sequence)
    self:Open()
    self:_Update(charCfg)
    self._Sequence = sequence
    self:_StopShowTimer()
    local duration = tonumber(self._Control:GetConfigControl():GetClientConfig("NormalSkillShowTime")) or 1500
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightSmallSkillTalkCellView._OnShowFinishedScheduleCb, self, duration)
end

function XUiRaceFightSmallSkillTalkCellView:GetSequence()
    return self._Sequence
end

function XUiRaceFightSmallSkillTalkCellView:Recycle()
    self:_StopShowTimer()
    self:Close()
    self._Sequence = nil
end

function XUiRaceFightSmallSkillTalkCellView:_Update(charCfg)
    local skillCfg = self._Control:GetConfigControl():GetRaceCharacterSkillById(charCfg.NormalSkill)
    self.RImgHead:SetRawImage(charCfg.Icon)
    self.TxtTalk.text = skillCfg.Name
    local teamColor = self._Control:GetTeamColorByCharacterId(charCfg.Id)
    if not teamColor then
        XLog.Error("XUiRaceFightSmallSkillTalkCellView 队伍颜色缺失，角色Id=" .. tostring(charCfg.Id))
        return
    end
    self.ImgBg1.color = teamColor
end

---region event

function XUiRaceFightSmallSkillTalkCellView:_SetEvent(flag)
    if not flag then
        self:_StopShowTimer()
    end
end

function XUiRaceFightSmallSkillTalkCellView:_StopShowTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightSmallSkillTalkCellView._OnShowFinishedScheduleCb, self)
end

function XUiRaceFightSmallSkillTalkCellView:_OnShowFinishedScheduleCb()
    self.Parent:HideSmallSkill(self)
end

---endregion

return XUiRaceFightSmallSkillTalkCellView
