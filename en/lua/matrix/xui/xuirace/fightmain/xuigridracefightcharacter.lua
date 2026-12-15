
---@class XUiGridRaceFightCharacter : XUiNode 比赛主界面选手头像格
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
---@field private _IsSelected boolean|nil 当前已应用的选中表现
---@field GridCharacter XUiComponent.XUiButtonExt 头像按钮根（text组0=赛道名）
---@field RImgHead UnityEngine.UI.RawImage 头像
---@field ImgBg UnityEngine.UI.Image 队伍底板（换图：所属队 CharFightColorIcon 整图）
---@field ImgBg01 UnityEngine.UI.Image 队伍底板-叠层（换色：按所属队红/蓝染色）
---@field TxtTalk UnityEngine.UI.Text 技能名（气泡）
---@field GridSkillBall UnityEngine.RectTransform 信号球模板
---@field PanelSkillTalkSmall UnityEngine.RectTransform 技能气泡
---@field ImgBgRainbow UnityEngine.RectTransform|nil 头像炫彩动效容器
---@field PanelBallShow UnityEngine.RectTransform 获球动效容器
---@field PanelBall UnityEngine.RectTransform 获球信息
---@field RImgBall UnityEngine.UI.RawImage 获球图标
---@field TagPredict UnityEngine.RectTransform 竞猜预测角标
---@field PanelNumber UnityEngine.RectTransform 排名角标
---@field Number UnityEngine.UI.Image 排名数字图
---@field PanelEmoji UnityEngine.RectTransform 表情容器
---@field ImgEmoji UnityEngine.UI.Image 表情图
local XUiGridRaceFightCharacter = XClass(XUiNode, "XUiGridRaceFightCharacter")


function XUiGridRaceFightCharacter:OnStart(...)
    self:_RegisterButtonClicks()
    self.GridSkillBall.gameObject:SetActive(false)
    self.PanelSkillTalkSmall.gameObject:SetActive(false)
    self.TagPredict.gameObject:SetActive(false)
    self.PanelBallShow.gameObject:SetActive(false)
    
    if self.PanelNumber then
        self.PanelNumber.gameObject:SetActive(false)
    end
    if self.PanelEmoji then
        self.PanelEmoji.gameObject:SetActive(false)
    end

    self._Balls = {}
    self._SignalBallRollFinishedCb = handler(self, self._OnSignalBallRollFinished)
end

function XUiGridRaceFightCharacter:OnEnable()
    self:_SetEvent(true)
    if self._index then
        self._IsSelected = nil
        self:_Refresh()
    end
end

function XUiGridRaceFightCharacter:OnDisable()
    self:_SetEvent(false)
    self:RemoveTimer()
    self:StopAnimation("SlotEnable", true, false)
    self:StopAnimation("SlotDisable", true, false)
    self._SignalId = nil
    self._IsSignalBallRolling = false
    self._SignalBallResultPending = false
    self:HideGetSignalBall()
    self:_HideAvatarColorful()
end

---region event

function XUiGridRaceFightCharacter:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._Refresh, self)
        self:AddUIEventListener(EventId.EVENT_VIEW_FIGHT_MATCH_STARTED, self._OnMatchStarted, self)
    else
        self._Control:RemoveEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._Refresh, self)
        self:RemoveUIEventListener(EventId.EVENT_VIEW_FIGHT_MATCH_STARTED, self._OnMatchStarted, self)
    end
end

function XUiGridRaceFightCharacter:_OnMatchStarted()
    self._IsSelected = nil
    self:_Refresh()
end

---endregion

function XUiGridRaceFightCharacter:_Refresh()
    if not self._index then return end
    local isSelected = self._Control:GetFightControl():GetSelectedIndex() == self._index
    if self._IsSelected == isSelected then return end
    self._IsSelected = isSelected
    self.GridCharacter:SetButtonState(isSelected and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    self:PlayAnimation(isSelected and "Expand" or "Storage")
end

function XUiGridRaceFightCharacter:OnGetLuaEvents()
    return {
        XEventId.EVENT_RACE_GAME_POWER_UPDATE, 
        XEventId.EVENT_RACE_GAME_POWER_UPDATE_START,
        XEventId.EVENT_RACE_GAME_SKILL_UPDATE,
        XEventId.EVENT_RACE_GAME_STATE_UPDATE,
    }
end

function XUiGridRaceFightCharacter:OnNotify(event, actorIndex, powerIndex, powerCnt, isShowSignalBall)
    if actorIndex ~= self._index then return end
    if event == XEventId.EVENT_RACE_GAME_POWER_UPDATE then
        self:UpdatePower()
    elseif event == XEventId.EVENT_RACE_GAME_POWER_UPDATE_START then
        self:ShowGetSignalBall(powerIndex)
    elseif event == XEventId.EVENT_RACE_GAME_SKILL_UPDATE then
        self:ShowSkill(powerIndex)
    elseif event == XEventId.EVENT_RACE_GAME_STATE_UPDATE then
        self:SetState(powerIndex)
    end
end

function XUiGridRaceFightCharacter:ShowTagPredict(isShow)
    self.TagPredict.gameObject:SetActive(isShow)
end

function XUiGridRaceFightCharacter:_ShowAvatarColorful()
    self:_HideAvatarColorful()
    self.ImgBgRainbow.gameObject:SetActive(true)
    local duration = self._Control:GetConfigControl():GetFightAvatarColorfulDuration()
    XScheduleManagerPro.ScheduleOnce(XUiGridRaceFightCharacter._HideAvatarColorful, self, duration)
end

function XUiGridRaceFightCharacter:_HideAvatarColorful()
    XScheduleManagerPro.UnSchedule(XUiGridRaceFightCharacter._HideAvatarColorful, self)
    if not XTool.UObjIsNil(self.ImgBgRainbow) then
        self.ImgBgRainbow.gameObject:SetActive(false)
    end
end

-- 显示表情
function XUiGridRaceFightCharacter:ShowEmoji(path, time)
    if not self.PanelEmoji then return end
    if string.IsNilOrEmpty(path) then
        return
    end

    self.PanelEmoji.gameObject:SetActive(true)
    self.ImgEmoji:SetSprite(path)
    self:RemoveEmojiTimer()
    XScheduleManagerPro.ScheduleOnce(XUiGridRaceFightCharacter._OnHideEmojiScheduleCb, self, time or 1000)
end

function XUiGridRaceFightCharacter:SetRank(rank)
    if not self.PanelNumber then return end
    self.PanelNumber.gameObject:SetActive(true)
    self.Number:SetSprite(self._Control:GetClientConfig("RankNumIcon", rank))
end

function XUiGridRaceFightCharacter:SetState(state)
    -- 3 受击
    if state ~= 3 then return end
    self:ShowEmoji(self._Control:GetClientConfig("HitEmoji"), tonumber(self._Control:GetClientConfig("HitEmojiTime")))
end

function XUiGridRaceFightCharacter:ShowSkill(skillId)
    if self._config.NormalSkill == skillId then
        self:ShowEmoji(self._normalSkConfig.Emoji, self._normalSkConfig.EmojiTime)
    else
        self:ShowEmoji(self._ultraSkConfig.Emoji, self._ultraSkConfig.EmojiTime)
    end
end

function XUiGridRaceFightCharacter:ShowGetSignalBall(signalId)
    if signalId > 0 then
        self:RemoveTimer()
        self:StopAnimation("SlotEnable", true, false)
        self:StopAnimation("SlotDisable", true, false)
        self._SignalId = signalId
        self._SignalBallResultPending = false
        self.PanelBallShow.gameObject:SetActive(true)
        self.PanelBall.gameObject:SetActive(false)
        if self:GetTimelineTransform("SlotEnable") then
            self._IsSignalBallRolling = true
            self:PlayAnimation("SlotEnable", self._SignalBallRollFinishedCb)
        else
            self:_OnSignalBallRollFinished(true)
        end
    else
        if self._SignalId then
            self:ShowGetSignalBallInfo(self._SignalId)
        end
    end
end

function XUiGridRaceFightCharacter:_OnSignalBallRollFinished(finished)
    if not finished then
        return
    end
    self._IsSignalBallRolling = false
    if self._SignalBallResultPending then
        self:ShowGetSignalBallInfo(self._SignalId)
    end
end

function XUiGridRaceFightCharacter:ShowGetSignalBallInfo(powerIndex)
    if not powerIndex or not self._SignalId then
        return
    end

    if self._IsSignalBallRolling then
        self._SignalBallResultPending = true
        return
    end

    self._SignalBallResultPending = false
    self.PanelBall.gameObject:SetActive(true)
    self:PlayAnimation("SlotDisable")
    
    local ballConfig = self._Control:GetRaceSignalBallById(powerIndex)
    self.RImgBall:SetRawImage(ballConfig.RollIcon)
    self:ShowEmoji(ballConfig.Emoji, ballConfig.EmojiTime)
    self:_ShowAvatarColorful()
    
    self._SignalId = false
    self:RemoveTimer()
    local delay = tonumber(self._Control:GetClientConfig("SignalBallShowTime")) or 500
    XScheduleManagerPro.ScheduleOnce(XUiGridRaceFightCharacter._OnHideSignalBallScheduleCb, self, delay)
end

function XUiGridRaceFightCharacter:HideGetSignalBall()
    self.PanelBallShow.gameObject:SetActive(false)
    self.PanelBall.gameObject:SetActive(false)
end

function XUiGridRaceFightCharacter:Update(id, index)
    self._config = self._Control:GetRaceCharacterById(id)
    self.RImgHead:SetRawImage(self._config.Icon)

    --队伍底板双份：ImgBg 换图（所属队 CharFightColorIcon 整图）/ ImgBg01 换色（色号经根 Control GetTeamColorByCharacterId）
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamByCharacterId(id)
    if teamCfg then
        self.ImgBg:SetSprite(teamCfg.CharFightColorIcon)
    end
    local colorHex = self._Control:GetTeamColorByCharacterId(id)
    self.ImgBg01.color = colorHex

    self._index = index
    --赛道名：新 prefab 挪进按钮 text 组0（原 TxtNum 引用废弃）
    self.GridCharacter:SetNameByGroup(0, self._Control:GetRoadNameByIndex(index))

    self:_Refresh()
    self._ultraSkConfig = self._Control:GetRaceCharacterSkillById(self._config.UltraSkill)
    self._normalSkConfig = self._Control:GetRaceCharacterSkillById(self._config.NormalSkill)

    self:UpdatePower()
end

function XUiGridRaceFightCharacter:UpdatePower()
    local hasShow = self._Control:GetSkillShowList(self._index, self._ultraSkConfig)
    local singalBallCosts = self._ultraSkConfig.SignalBallCosts
    local cellIndex = 1
    for i = 1, 5 do
        local signalBallIndex = i == 5 and 0 or i
        local needCnt = singalBallCosts[signalBallIndex] or 0
        if needCnt > 0 then
            for j = 1, needCnt do
                local cell = self._Balls[cellIndex]
                if not cell then
                    local go = CS.UnityEngine.Object.Instantiate(self.GridSkillBall, self.GridSkillBall.transform.parent)
                    cell = XUiNode.New(go, self)
                    cell:Open()
                    
                    local iconPath = self._Control:GetRaceSignalBallIconById(signalBallIndex)
                    cell.Off:SetRawImage(iconPath)
                    cell.On:SetRawImage(iconPath)
                    self._Balls[cellIndex] = cell
                end
                cell.On.gameObject:SetActive(j <= (hasShow[signalBallIndex] or 0))
                cellIndex = cellIndex + 1
            end
        end
    end

    self:ShowGetSignalBallInfo(self._SignalId)
end

function XUiGridRaceFightCharacter:OnBtnClick()
    self._Control:GetFightControl():SelectIndexWithNotify(self._index)
end

function XUiGridRaceFightCharacter:_RegisterButtonClicks()
    self.GridCharacter:AddLuaEventListener(self.OnBtnClick, self)
end

function XUiGridRaceFightCharacter:OnDestroy()
    self:_SetEvent(false)
    self:RemoveTimer()
    self:RemoveEmojiTimer()
    self:_HideAvatarColorful()
end

function XUiGridRaceFightCharacter:RemoveTimer()
    XScheduleManagerPro.UnSchedule(XUiGridRaceFightCharacter._OnHideSignalBallScheduleCb, self)
end

function XUiGridRaceFightCharacter:RemoveEmojiTimer()
    XScheduleManagerPro.UnSchedule(XUiGridRaceFightCharacter._OnHideEmojiScheduleCb, self)
end

---region 定时器回调

---表情显示时长结束：隐藏表情面板
---@param self XUiGridRaceFightCharacter
function XUiGridRaceFightCharacter._OnHideEmojiScheduleCb(self)
    if XTool.UObjIsNil(self.PanelEmoji) then
        return
    end
    self.PanelEmoji.gameObject:SetActive(false)
end

---信号球展示时长结束：隐藏信号球面板
---@param self XUiGridRaceFightCharacter
function XUiGridRaceFightCharacter._OnHideSignalBallScheduleCb(self)
    self:HideGetSignalBall()
end

---endregion

return XUiGridRaceFightCharacter
