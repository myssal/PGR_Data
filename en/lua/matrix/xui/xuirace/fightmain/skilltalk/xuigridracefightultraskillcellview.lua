
---@class XUiGridRaceFightUltraSkillCellView : XUiNode
---@field ImgBg1 UnityEngine.UI.Image 所属队伍染色背景
---@field Parent XUiRaceFightSkillTalkView
local XUiGridRaceFightUltraSkillCellView = XClass(XUiNode, "XUiGridRaceFightUltraSkillCellView")
local SceneIds = require("XModule/XScene/XScene/XLuaSceneDefine").SceneIds

function XUiGridRaceFightUltraSkillCellView:OnStart(...)
    -- self:_RegisterButtonClicks()

    self._Scene = XMVCA.XScene:GetScene(SceneIds.XRaceScene)
    self._renderTexture = CS.XRenderTextureManager.GetTemporary(154, 154, 0, CS.UnityEngine.RenderTextureFormat.Default, CS.UnityEngine.RenderTextureReadWrite.Default, false)
    self.PanelCam.texture = self._renderTexture
end

function XUiGridRaceFightUltraSkillCellView:_ClearCamera()
    if not self._Camera then return end
    if self._Camera.targetTexture == self._renderTexture then
        self._Camera.targetTexture = nil
        self._Camera.gameObject:SetActive(false)
    end
    self._Camera = nil
end

function XUiGridRaceFightUltraSkillCellView:Show(charCfg, actorIndex, sequence)
    self:Open()
    self:_Update(charCfg, actorIndex)
    self._Sequence = sequence
    self:_StopShowTimer()
    local duration = tonumber(self._Control:GetConfigControl():GetClientConfig("UtlraSkillShowTime")) or 3000
    XScheduleManagerPro.ScheduleOnce(XUiGridRaceFightUltraSkillCellView._OnShowFinishedScheduleCb, self, duration)
end

function XUiGridRaceFightUltraSkillCellView:GetSequence()
    return self._Sequence
end

function XUiGridRaceFightUltraSkillCellView:Recycle()
    self:_StopShowTimer()
    self:_ClearCamera()
    self:Close()
    self._Sequence = nil
end

function XUiGridRaceFightUltraSkillCellView:OnDisable()
    self:_SetEvent(false)
end

function XUiGridRaceFightUltraSkillCellView:OnDestroy()
    self:_SetEvent(false)
    self:_ClearCamera()
    CS.XRenderTextureManager.ReleaseTemporary(self._renderTexture)
end

function XUiGridRaceFightUltraSkillCellView:_Update(charCfg, actorIndex, index)
    local skillCfg = self._Control:GetRaceCharacterSkillById(charCfg.UltraSkill)
    self.TxtTalk.text = skillCfg.UltraShout
    self.TxtName.text = charCfg.Name
    self.RImgHead:SetRawImage(charCfg.Icon)
    local teamColor = self._Control:GetTeamColorByCharacterId(charCfg.Id)
    self.ImgBg1.color = teamColor

    
    self:_ClearCamera()
    self._Camera = self._Scene:GetActorUiCamera(actorIndex)
    if self._Camera then
        self._Camera.targetTexture = self._renderTexture
        self._Camera.gameObject:SetActive(true)
    end
end

function XUiGridRaceFightUltraSkillCellView:_RegisterButtonClicks()
    -- self.GridMapCharacter.CallBack = Handler(self, self.OnBtnClick)
end

---region event

function XUiGridRaceFightUltraSkillCellView:_SetEvent(flag)
    if not flag then
        self:_StopShowTimer()
    end
end

function XUiGridRaceFightUltraSkillCellView:_StopShowTimer()
    XScheduleManagerPro.UnSchedule(XUiGridRaceFightUltraSkillCellView._OnShowFinishedScheduleCb, self)
end

function XUiGridRaceFightUltraSkillCellView:_OnShowFinishedScheduleCb()
    self.Parent:HideUltraSkill(self)
end

---endregion

return XUiGridRaceFightUltraSkillCellView
