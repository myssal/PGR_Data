local XUiGridRaceFightCharacter = require("XUi/XUiRace/FightMain/XUiGridRaceFightCharacter")
local XUiGridRaceFightMapCharacter = require("XUi/XUiRace/FightMain/MiniMap/XUiGridRaceFightMapCharacter")

---@class XUiRaceFightMain : XUiRaceFightMainPartial 比赛观赛主界面
---@field _Control XRaceControl
---@field private _AppliedSelectionIndex number|nil 本视图已应用的机位，仅用于表现去重
---@field MiniMapView UnityEngine.RectTransform 地图缩略视图挂载点（XUiRaceFightMiniMapView）
---@field PanelDanmakuSystemView UiObject 弹幕系统视图挂载点
---@field PanelMatchStageView UiObject 赛程阶段提醒视图挂载点
---@field PanelNarrateView UiObject 解说词视图挂载点
---@field GridCharacter XUiComponent.XUiButtonExt 选手头像模板（主头像栏）
---@field SkillTalkView UiObject 左侧技能喊话视图
---@field HeadBg UnityEngine.RectTransform 头像栏背景
---@field PanelRaceMatch UnityEngine.RectTransform 比赛信息面板
---@field PanelRaceData UnityEngine.RectTransform 比赛数据面板
---@field PanelSkillDetaiView UiObject 技能详情视图挂载点（XUiRaceFightSkillDetailView）
---@field PanelCountdown UnityEngine.RectTransform 倒计时面板
---@field PanelFinish UnityEngine.RectTransform 结算面板
---@field PanelWait UnityEngine.RectTransform 等待面板
---@field PanelUiShow UnityEngine.RectTransform 主UI显隐容器
---@field PanleGo UnityEngine.RectTransform 容器（prefab原拼写PanleGo）
---@field BtnDirector XUiComponent.XUiButtonExt 导播按钮
---@field BtnExit XUiComponent.XUiButtonExt 退出按钮
---@field BtnHide XUiComponent.XUiButtonExt 隐藏按钮
---@field BtnMask XUiComponent.XUiButtonExt 遮罩按钮
---@field BtnRaceExit XUiComponent.XUiButtonExt 比赛退出按钮
---@field CountNumber UnityEngine.UI.RawImage 倒计时数字图
---@field XAudioObjectPlayer CS.XAudioObjectPlayer 音频播放器
local XUiRaceFightMain = XLuaUiManager.Register(XLuaUi, "UiRaceFightMain")
local SceneIds = require("XModule/XScene/XScene/XLuaSceneDefine").SceneIds

local MatchStatus = {
    Wait = 0,
    CountDown = 1,
    Matching = 2,
    End = 3,
}

function XUiRaceFightMain:OnAwake()
    self:InitComponents()
end

function XUiRaceFightMain:InitComponents()
    self.BtnDirector:AddLuaEventListener(self._OnBtnDirectorClick, self)
    self.BtnExit:AddLuaEventListener(self._OnBtnExitClick, self)
    self.BtnHide:AddLuaEventListener(self._OnBtnHideClick, self)
    self.BtnMask:AddLuaEventListener(self._OnBtnMaskClick, self)
    self.BtnRaceExit:AddLuaEventListener(self._OnBtnRaceExitClick, self)
end

function XUiRaceFightMain:OnStart(roundId, ids, sceneType)
    -- 后续开启
    self.BtnDirector.gameObject:SetActive(true)
    self.PanelCountdown.gameObject:SetActive(false)
    self.BtnRaceExit.gameObject:SetActive(false)
    self:_ShowFinish(false)

    self._SprintIndexList = {}
    self._FinishIndexList = {}
    self._RaceIds = ids
    self._RoundId = roundId
    self._EnterCount = self._Control:GetEnterRaceCount()
    self._Control:SetEnterRaceCount(self._EnterCount + 1)
    local roundCfg = self._Control:GetEtcdRoundConfig(roundId)

    if not XLoginManager.IsLogin() then
        self:Close()
        return
    end

    if roundCfg then
        local guessList = roundCfg.Guess
        for i = 1, #guessList do
            local guessId = guessList[i]
            local guessCfg = self._Control:GetRaceGuessById(guessId)
            if guessCfg and guessCfg.SpecialType == 1 then
                local needCharacter = self._Control:IsGuessNeedCharacter(guessId)
                if needCharacter then
                    self._GuessId = guessCfg.Id
                    break
                end
            end
        end
        if self._GuessId then
            local mineOptionCId = self._Control:GetGuessProjectOption(self._RoundId, self._GuessId)
            if mineOptionCId then
                for key, value in pairs(self._RaceIds) do
                    if value == mineOptionCId then
                        self._TagIndex = key
                        break
                    end
                end
            end
        end
    end

    self._Control:GetFightControl():SelectIndexWithNotify(-1)
    self._ExtraChangeWaitTime = 2
    self._SceneType = sceneType
    self._WaitingTime = 0
    self._StartCountTime = 3
    self._CurrentTime = XTime.GetServerNowTimestamp()
    if sceneType == XEnumConst.Race.GameMode.LiveStream then
        if not XMVCA.XRace:IsRunninghMatch() then
            XUiManager.TipText("RaceErrorDesc")
            self:_NormalClose()
            return
        end

        -- 开始时间
        local delayTime = tonumber(self._Control:GetClientConfig("RaceStartTime")) or 0
        local activeTime = XMVCA.XRace:GetRaceStartTime()
        self._StartTime = activeTime + delayTime / 1000
    else
        self._ExtraChangeWaitTime = 1
    end

    self._Heads = {}

    local XUiRaceFightSkillTalkView = require("XUi/XUiRace/FightMain/SkillTalk/XUiRaceFightSkillTalkView")
    ---@type XUiRaceFightSkillTalkView
    self._SkillTalkView = XUiRaceFightSkillTalkView.New(self.SkillTalkView, self)

    local XUiRaceFightSkillDetailView = require("XUi/XUiRace/FightMain/SkillDetail/XUiRaceFightSkillDetailView")
    ---@type XUiRaceFightSkillDetailView
    self._SkillDetailView = XUiRaceFightSkillDetailView.New(self.PanelSkillDetail, self)

    local XUiPanelRaceFightRankDetail = require("XUi/XUiRace/FightMain/Rank/XUiPanelRaceFightRankDetail")
    self._PanelRaceDataUi = XUiPanelRaceFightRankDetail.New(self.PanelRaceData, self)
    self._PanelRaceDataUi:Open()
    self._PanelRaceDataUi:InitRace(#self._RaceIds)
    self._PanelRaceDataUi:UpdateRank(self._Control:GetFightControl():GetSelectedIndex())

    self._Scene = XMVCA.XScene:GetScene(SceneIds.XRaceScene)
    self._UpdatePowerCallbackCb = handler(self, self._UpdatePowerCallback)
    self._UpdateSkillCallbackCb = handler(self, self._UpdateSkillCallback)

    local XUiRaceFightMiniMapView = require("XUi/XUiRace/FightMain/MiniMap/XUiRaceFightMiniMapView")
    ---@type XUiRaceFightMiniMapView
    self._MiniMapView = XUiRaceFightMiniMapView.New(self.MiniMapView, self)

    local XUiRaceFightDanmakuSystemView = require("XUi/XUiRace/FightMain/Danmaku/XUiRaceFightDanmakuSystemView")
    ---@type XUiRaceFightDanmakuSystemView
    self._PanelDanmakuSystemView = XUiRaceFightDanmakuSystemView.New(self.PanelDanmakuSystemView, self)
    self._PanelDanmakuSystemView:Open()

    local XUiRaceFightMatchStageView = require("XUi/XUiRace/FightMain/XUiRaceFightMatchStageView")
    ---@type XUiRaceFightMatchStageView
    self._PanelMatchStageView = XUiRaceFightMatchStageView.New(self.PanelMatchStageView, self)
    self._PanelMatchStageView:Open()

    local XUiRaceFightNarrateView = require("XUi/XUiRace/FightMain/Narrate/XUiRaceFightNarrateView")
    ---@type XUiRaceFightNarrateView
    self._PanelNarrateView = XUiRaceFightNarrateView.New(self.PanelNarrateView, self)

    self._Control:InitRacePowerData(#self._RaceIds)
    self:_InitRace()
    self:_Record(1)
end

function XUiRaceFightMain:OnEnable()
    if not self._IsRaceInitialized then return end
    self:_SetEvent(true)
    self:_RefreshSelection(true)
    if self._SceneType ~= XEnumConst.Race.GameMode.LiveStream then
        self:_NotifyMatchViewReady()
    end
end

function XUiRaceFightMain:OnDisable()
    if self._IsRaceInitialized then
        self:_SetEvent(false)
    end
end

function XUiRaceFightMain:OnDestroy()
    self._IsDestroyUi = true
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_EXIT)
    self:_ShowLoadingMask(false)
    self:_RemoveTimer()
    self:_RemoveDelayTimer()
    self:_RemoveCheckTimer()
    self:_RemoveWaitExitTimer()
    self:_RemoveRankShowTimer()
end

---region ui event

function XUiRaceFightMain:OnBtnHeadClick(index)
    self._Control:GetFightControl():SelectIndexWithNotify(index)
end

function XUiRaceFightMain:_OnBtnDirectorClick()
    local fightControl = self._Control:GetFightControl()
    if fightControl:GetSelectedIndex() == -1 then
        --导播态再点：切回上次跟随的角色（无缓存时维持导播）
        if self._LastSelectedIndex then
            fightControl:SelectIndexWithNotify(self._LastSelectedIndex)
        end
        return
    end
    fightControl:SelectIndexWithNotify(-1)
end

function XUiRaceFightMain:_OnBtnExitClick()
    if self._SceneType == XEnumConst.Race.GameMode.LiveStream and self._IsFinish then
        self._Control:OpenSettlePanel(self._RoundId, function()
            self:_NormalClose()
        end)
        return
    end
    XUiManager.DialogTip(nil, XUiHelper.GetText("RaceFightQuitContent"), XUiManager.DialogType.Normal, nil, function()
        self:_NormalClose()
    end)
end

function XUiRaceFightMain:_OnBtnHideClick()
    self:PlayAnimation("Disable", function()
        self:_SetPanelUiShow(false, true)
        self._MiniMapView:Close()
        self.PanelRaceMatch.gameObject:SetActive(false)
        self.BtnExit.gameObject:SetActive(false)
        self.BtnMask.gameObject:SetActive(true)
        self._PanelRaceDataUi:Close()
        self._IsHide = true
    end)
end

function XUiRaceFightMain:_OnBtnMaskClick()
    self.BtnMask.gameObject:SetActive(false)
    self.BtnExit.gameObject:SetActive(true)

    self._PanelRaceDataUi:Open()
    self._PanelRaceDataUi:UpdateRank(self._Control:GetFightControl():GetSelectedIndex())
    self:_SetMatchStatus(self._CurrentStatus)
    self._IsHide = false
    self:PlayAnimation("Enable")
end

function XUiRaceFightMain:_OnBtnRaceExitClick()
    if self._IsFinish and self._SceneType == XEnumConst.Race.GameMode.LiveStream then
        self._Control:OpenSettlePanel(self._RoundId, function()
            self:_NormalClose()
        end)
        return
    end
    self:_NormalClose()
end

---endregion

---region event

function XUiRaceFightMain:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_MATCH_START_AFTER_LOADING, self._OnMatchStartAfterLoading, self)
        self._Control:AddEventListener(EventId.EVENT_CS_INIT_SERVER_DATA_FINISH, self._OnInitServerDataFinish, self)
        self._Control:AddEventListener(EventId.EVENT_CS_PAUSE, self._OnC2LPause, self)
        self._Control:AddEventListener(EventId.EVENT_CS_RESUME, self._OnC2LResume, self)
        self._Control:AddEventListener(EventId.EVENT_CS_FINISH, self._OnC2LFinish, self)
        self._Control:AddEventListener(EventId.EVENT_CS_ERROR, self._OnC2LError, self)
        self._Control:AddEventListener(EventId.EVENT_CS_SPRINT, self._OnC2LSprint, self)
        self._Control:AddEventListener(EventId.EVENT_CS_SPRINT_FINISH, self._OnC2LSprintFinish, self)
        self._Control:AddEventListener(EventId.EVENT_CS_RANK_UPDATE, self._OnC2LUpdateRank, self)
        self._Control:AddEventListener(EventId.EVENT_CS_FINISH_HALF, self._OnC2LFinishHalf, self)
        self._Control:AddEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._OnSelectionChanged, self)
        self._Control:AddEventListener(EventId.EVENT_TIMELINE_RANK_SHOW, self._OnTimelineRankShow, self)
        XEventManager.AddEventListener(XEventId.EVENT_RACE_GAME_END_IN_SCENE, self._OnRaceGameEndInScene, self)
        self:AddUIEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_PLAY_ROOT_UI_ANIM, self._OnPlayRootUiAnim, self)
        XScheduleManagerPro.ScheduleForever(XUiRaceFightMain._OnActivityEndScheduleCb, self, 1000)
    else
        XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnActivityEndScheduleCb, self)
        self._Control:RemoveEventListener(EventId.EVENT_MATCH_START_AFTER_LOADING, self._OnMatchStartAfterLoading, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_INIT_SERVER_DATA_FINISH, self._OnInitServerDataFinish, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_PAUSE, self._OnC2LPause, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_RESUME, self._OnC2LResume, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_FINISH, self._OnC2LFinish, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_ERROR, self._OnC2LError, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_SPRINT, self._OnC2LSprint, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_SPRINT_FINISH, self._OnC2LSprintFinish, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_RANK_UPDATE, self._OnC2LUpdateRank, self)
        self._Control:RemoveEventListener(EventId.EVENT_CS_FINISH_HALF, self._OnC2LFinishHalf, self)
        self._Control:RemoveEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._OnSelectionChanged, self)
        self._Control:RemoveEventListener(EventId.EVENT_TIMELINE_RANK_SHOW, self._OnTimelineRankShow, self)
        XEventManager.RemoveEventListener(XEventId.EVENT_RACE_GAME_END_IN_SCENE, self._OnRaceGameEndInScene, self)
        self:RemoveUIEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_PLAY_ROOT_UI_ANIM, self._OnPlayRootUiAnim, self)
    end
end

function XUiRaceFightMain:_OnSelectionChanged()
    self:_RefreshSelection()
end

---时间轴排名展示（UE R172~）：强制切导播（代替玩家发起选择，走与导播按钮同款的状态方法）、
---隐藏头像栏/技能入口，展示期间排行榜自主逐帧刷新，N 秒后恢复
function XUiRaceFightMain:_OnTimelineRankShow()
    if XScheduleManagerPro.HasSchedule(XUiRaceFightMain._OnRankShowEndScheduleCb, self) then
        return
    end
    self:_PrepareRankDisplay()
    self._PanelRaceDataUi:ShowLiveRank()
    local duration = self._Control:GetConfigControl():GetTimelineRankShowDuration()
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnRankShowEndScheduleCb, self, duration * XScheduleManagerPro.SECOND)
end

function XUiRaceFightMain:_PrepareRankDisplay()
    local fightControl = self._Control:GetFightControl()
    if not fightControl:SelectIndexWithNotify(-1) then
        fightControl:GetCameraControl():RefreshCurrentCamera()
    end
    self:PlayAnimation("HeadBgHide")
end

---排名展示结束：恢复头像栏与排名面板默认显示（比赛已结束则维持收起）
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnRankShowEndScheduleCb(self)
    if self._IsDestroyUi then
        self._PanelRaceDataUi:EndLiveRank()
        return
    end
    if not self._ClientFinish then
        self:StopAnimation("HeadBgHide", false, false)
        self.HeadBg.gameObject:SetActive(true)
        self:PlayAnimation("HeadBgShow")
    end
    self._PanelRaceDataUi:EndLiveRank()
end

---View 请求播放根动画（技能面板折叠等）：语义 Key → 根动画名 → UiProxy 播放；
---动画完成回调闭包捕获透传参数 parm1，Fin 时连同动画 state 一起经 AnimFin 语义事件抛回 View
---@param animKey string _RootAnim 语义 Key（"Expand"/"Storage"）
---@param parm1 any|nil 透传参数（原样随 Fin 事件带回）
function XUiRaceFightMain:_OnPlayRootUiAnim(animKey)
    local skillDetailRootAnim = self._SkillDetailView._RootAnim
    local animName = skillDetailRootAnim and skillDetailRootAnim[animKey]
    if not animName then
        XLog.Warning("[XUiRaceFightMain] _OnPlayRootUiAnim 未配置的动画 Key=" .. tostring(animKey))
        return
    end
    self:PlayAnimation(animName, function(state)
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_ROOT_UI_ANIM_FIN, animKey, state)
    end)
end

function XUiRaceFightMain:_OnRaceGameEndInScene()
    self._IsFinish = true
    self.BtnRaceExit.gameObject:SetActive(true)

    if self._ClientFinish then return end
    self:_RemoveDelayTimer()
    local delay = tonumber(self._Control:GetClientConfig("RaceFinishWaitTime")) or 3000
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnShowEndDialogScheduleCb, self, delay)
end

---endregion

---@param isInit boolean|nil
function XUiRaceFightMain:_RefreshSelection(isInit) 
    local index = self._Control:GetFightControl():GetSelectedIndex()
    if not index or not self._Scene or self._AppliedSelectionIndex == index then return end
    self._AppliedSelectionIndex = index
    if index == -1 then
        XMVCA.XRace.Util.SetBtnStatusPro(self.BtnDirector, CS.UiButtonState.Select)
        self._SkillDetailView:Close()
        if not isInit then self:_Record(3) end
        return
    end
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnDirector, CS.UiButtonState.Normal)
    self._LastSelectedIndex = index    --跟随态记录角色（导播态再点导播按钮切回用）
    self._SkillDetailView:Open()
    if not self._SkillDetailView:IsExpanded() then
        if not isInit then
            self:_Record(4, index)
        end
    else
        self._SkillDetailView:UpdateSkillInfo(self._RaceIds[index], index)
        if not isInit then
            self:_Record(5, index)
        end
    end
    self._PanelRaceDataUi:SelectIndex(index, self._RaceIds[index])
    if self._FinishIndexList[index] then
        self:_OnEnterSprintMode(false)
    end
end

---直播要等到服务器数据对齐才能开播
function XUiRaceFightMain:_OnInitServerDataFinish()
    self:_NotifyMatchViewReady()
end

function XUiRaceFightMain:_NotifyMatchViewReady()
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_READY, true)
end

function XUiRaceFightMain:_OnMatchStartAfterLoading()
    if self._SceneType == XEnumConst.Race.GameMode.LiveStream then
        local leftTime = math.max(0, math.ceil(self._StartTime - XTime.GetServerNowTimestamp()))
        if leftTime <= 0 then
            self:_SetPanelUiShow(false, true)
            self:_StartMatch()
            if self.XAudioObjectPlayer then
                self.XAudioObjectPlayer:PlayByKeyName("BGMStart")
            end
            return
        end
        self._StartCountTime = math.min(leftTime, self._StartCountTime)
        leftTime = leftTime - self._StartCountTime
        self._ExtraChangeWaitTime = math.min(leftTime, self._ExtraChangeWaitTime)
        self._WaitingTime = leftTime - self._ExtraChangeWaitTime
        self._IsHide = true
    end

    if self._SceneType == XEnumConst.Race.GameMode.Playback then
        self:ForceSkipToEndAnimation("PanelUiShowDisable")
        self:_SetPanelUiShow(false, true)
        self:_ShowCountDown(self._StartCountTime)
    elseif self._WaitingTime > 0 then
        self:_ShowWaiting()
    elseif self._ExtraChangeWaitTime > 0 then
        self:_ShowExtraWaiting()
    else
        self:_ShowCountDown(self._StartCountTime)
    end
end

function XUiRaceFightMain:_StartMatch()
    if self._IsPlaying or self._IsDestroyUi or self._IsCloseUiRaceFightMain then return end
    self._IsPlaying = true
    self._IsHide = false
    self:_SetMatchStatus(MatchStatus.Matching)
    self._Scene:PlayMatch()
    self:_AddCheckTimer()
end

---PanelWait 与 PanelUiShow 统一绑定显隐入口
---@param isShow boolean
---@param immediate boolean|nil 隐藏时是否跳过退场动画直接关闭
function XUiRaceFightMain:_SetPanelUiShow(isShow, immediate)
    local isPanelUiShown = self.PanelUiShow.gameObject.activeSelf
    local isPanelWaitShown = self.PanelWait.gameObject.activeSelf
    if isPanelUiShown == isShow and isPanelWaitShown == isShow then
        return
    end

    if isShow then
        self.PanelWait.gameObject:SetActive(true)
        self.PanelUiShow.gameObject:SetActive(true)
        if self._SceneType ~= XEnumConst.Race.GameMode.Playback then
            self:PlayAnimation("PanelUiShowEnable")
        else
            self:ForceSkipToEndAnimation("PanelUiShowDisable")
        end
    elseif immediate then
        self.PanelUiShow.gameObject:SetActive(false)
        self.PanelWait.gameObject:SetActive(false)
    else
        self:PlayAnimation("PanelUiShowDisable", function()
            if not XTool.UObjIsNil(self.PanelUiShow) then
                self.PanelUiShow.gameObject:SetActive(false)
            end
            if not XTool.UObjIsNil(self.PanelWait) then
                self.PanelWait.gameObject:SetActive(false)
            end
        end)
    end
end

-- 没数据暂停
function XUiRaceFightMain:_OnC2LPause()
    if not self._IsPlaying then return end
    self:_ShowLoadingMask(true)
    self:_AddWaitExitTimer()
end

-- 数据恢复
function XUiRaceFightMain:_OnC2LResume()
    -- self:_SetPanelUiShow(false)
    self:_RemoveWaitExitTimer()
    self:_ShowLoadingMask(false)
end

-- 更新排行榜
function XUiRaceFightMain:_OnC2LUpdateRank()
    if self._ClientFinish then
        return
    end
    if not self._IsFirstFinishRankShown and self._Scene:GetRankFinishCount() > 0 then
        self._IsFirstFinishRankShown = true
        self:_RemoveRankShowTimer()
        self:_PrepareRankDisplay()
        self._PanelRaceDataUi:ShowFinishRank(-1)
        return
    end
    if self._ShowingFinishIndex ~= self._Control:GetFightControl():GetSelectedIndex() or self._Control:GetFightControl():GetSelectedIndex() == -1 then
        self._PanelRaceDataUi:UpdateRank(self._Control:GetFightControl():GetSelectedIndex(), nil, self._Control:GetFightControl():GetSelectedIndex() == -1)
    end
end

-- 进入中段路程
function XUiRaceFightMain:_OnC2LFinishHalf()
    if self.XAudioObjectPlayer then
        self.XAudioObjectPlayer:PlayByKeyName("BGMMiddle")
    end
end

function XUiRaceFightMain:_OnC2LError()
    if self._IsCloseUiRaceFightMain then return end
    self._IsCloseUiRaceFightMain = true
    self:Close()
    self:_Record(7)
end

function XUiRaceFightMain:_ShowFinish(isFinish)
    if not isFinish and isFinish == self.PanelFinish.gameObject.activeSelf then
        return
    end
    if isFinish and self.PanelFinish.gameObject.activeSelf then
        self.PanelFinish.gameObject:SetActive(false)
    end
    self.PanelFinish.gameObject:SetActive(isFinish)
    if isFinish then
        self._ShowingFinishIndex = self._Control:GetFightControl():GetSelectedIndex()
        self:PlayAnimation("Finish", function()
            self._ShowingFinishIndex = nil
            if self._ClientFinish then
                return
            end
            self._PanelRaceDataUi:UpdateRank(self._Control:GetFightControl():GetSelectedIndex(), true)
            self:_OnEnterSprintMode(false)
        end)
    end
end

function XUiRaceFightMain:PlayRaceDataEnable()
    self:PlayAnimation("RaceDataEnable")
end

function XUiRaceFightMain:_OnEnterSprintMode(isSprintMode)
    if self._IsShowSprintMode == isSprintMode then return end
    if isSprintMode then
        self:PlayAnimation("Disable", function()
            self._MiniMapView:SetVisible(not isSprintMode and not self._ClientFinish)
            self.HeadBg.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
            self.BtnDirector.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
            if not isSprintMode and not self._ClientFinish then
                self._SkillDetailView:Open()
            else
                self._SkillDetailView:Close()
            end
            self.BtnHide.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
        end)
    else
        self._MiniMapView:SetVisible(not isSprintMode and not self._ClientFinish)
        self.HeadBg.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
        self.BtnDirector.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
        if not isSprintMode and not self._ClientFinish then
            self._SkillDetailView:Open()
        else
            self._SkillDetailView:Close()
        end
        self.BtnHide.gameObject:SetActive(not isSprintMode and not self._ClientFinish)
        self:PlayAnimation("Enable")
    end
    self._IsShowSprintMode = isSprintMode
    -- self:_ShowFinish(false)
    -- if not isSprintMode then
    --     self._PanelRaceDataUi:UpdateRank(self._Control:GetFightControl():GetSelectedIndex())
    -- end
end

function XUiRaceFightMain:_OnC2LSprint(csActorIndex)
    local actorIndex = csActorIndex + 1
    self._SprintIndexList[actorIndex] = true
    -- if actorIndex == self._Control:GetFightControl():GetSelectedIndex() then
    --     self:_OnEnterSprintMode(true)
    -- end
    if not self._FirstFinish then
        self._FirstFinish = true
        if self.XAudioObjectPlayer then
            self.XAudioObjectPlayer:PlayByKeyName("BGMEnd")
        end
    end
end

function XUiRaceFightMain:_OnC2LSprintFinish(csActorIndex)
    local actorIndex = csActorIndex + 1
    self._SprintIndexList[actorIndex] = false
    self._FinishIndexList[actorIndex] = true
    if actorIndex == self._Control:GetFightControl():GetSelectedIndex() then
        self:_OnEnterSprintMode(true)
        self:_ShowFinish(self._FinishIndexList[self._Control:GetFightControl():GetSelectedIndex()])
    end
    self._Heads[actorIndex]:SetRank(table.nums(self._FinishIndexList))
end

function XUiRaceFightMain:_OnC2LFinish()
    self:_RemoveCheckTimer()
    self:_RemoveRankShowTimer()
    self._ClientFinish = true
    self:_PrepareRankDisplay()
    self._PanelRaceDataUi:ShowFinishRank(self._Control:GetFightControl():GetSelectedIndex())
    self:_SetPanelUiShow(false)
    self._SkillDetailView:Close()
    self._PanelNarrateView:Close()
    self._MiniMapView:Close()
    self.BtnDirector.gameObject:SetActive(false)
    self._NotTips = true
    self:_Record(6)
    if self._SceneType ~= XEnumConst.Race.GameMode.LiveStream then
        self.BtnRaceExit.gameObject:SetActive(true)
    end
end

function XUiRaceFightMain:_UpdateSkillCallback(actorIndex, skillId)
    local luaActorIndex = actorIndex + 1
    XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_SKILL_UPDATE, luaActorIndex, skillId)

    if self._IsHide then return end
    local charId = self._RaceIds[luaActorIndex]
    local charCfg = self._Control:GetConfigControl():GetRaceCharacterById(charId)
    self._SkillTalkView:ShowSkill(luaActorIndex, charCfg, skillId)
end

function XUiRaceFightMain:_UpdatePowerCallback(actorIndex, powerIndex, powerCnt)
    local luaActorIndex = actorIndex + 1
    if powerIndex >= 0 then
        local luaPowerIndex = powerIndex + 1
        local lastPowerCnt = self._Control:GetRacePowerCount(luaActorIndex, luaPowerIndex)
        self._Control:UpdateRacePowerData(luaActorIndex, luaPowerIndex, powerCnt, self._IsPlaying)
        XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_POWER_UPDATE, luaActorIndex, luaPowerIndex, powerCnt, lastPowerCnt < powerCnt)
    else
        if powerIndex == -1 then
            XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_POWER_UPDATE_START, luaActorIndex, powerCnt)
        else
            XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_STATE_UPDATE, luaActorIndex, powerCnt)
        end
    end
end

function XUiRaceFightMain:_InitRace()
    -- ui初始化
    self:_InitHeadsUI()
    -- 场景数据初始化
    self._Scene:InitActor(self._RaceIds, self._UpdatePowerCallbackCb, self._UpdateSkillCallbackCb)
    -- 场景数据初始化
    self._Scene:InitMatch()
    -- 比赛路径数据就绪后初始化小地图区域格
    self._MiniMapView:InitMatchData()

    -- 切换默认目标
    self:_RefreshSelection(true)

    self._IsRaceInitialized = true
end

-- set loadingMask
function XUiRaceFightMain:_ShowLoadingMask(isTrue)
    if self._SetLoadingMask == isTrue or (not isTrue and self._SetLoadingMask == nil) then return end
    XLuaUiManager.SetAnimationMask("XUiRaceFightMain", isTrue)
    self._SetLoadingMask = isTrue
end

function XUiRaceFightMain:_RemoveTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnCountDownScheduleCb, self)
end

function XUiRaceFightMain:_RemoveDelayTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnDelayStartRaceScheduleCb, self)
end

function XUiRaceFightMain:_CheckTimerUpdate()
    self._Scene:CheckMapEffect()
end

function XUiRaceFightMain:_AddCheckTimer()
    if XScheduleManagerPro.HasSchedule(XUiRaceFightMain._CheckTimerUpdate, self) then return end
    XScheduleManagerPro.ScheduleForever(XUiRaceFightMain._CheckTimerUpdate, self, 1000)
end

function XUiRaceFightMain:_RemoveCheckTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._CheckTimerUpdate, self)
end

function XUiRaceFightMain:_AddWaitExitTimer()
    self:_RemoveWaitExitTimer()
    local delay = tonumber(self._Control:GetClientConfig("ErrorTime")) or 5000
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnWaitExitScheduleCb, self, delay)
end

function XUiRaceFightMain:_RemoveWaitExitTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnWaitExitScheduleCb, self)
end

function XUiRaceFightMain:_RemoveRankShowTimer()
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnRankShowEndScheduleCb, self)
end

--region 活动到期自查
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnActivityEndScheduleCb(self)
    local endTime = XFunctionManager.GetEndTimeByTimeId(XMVCA.XRace:GetActivityTimeId())
    if endTime <= 0 or XTime.GetServerNowTimestamp()  < endTime then
        return
    end
    XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnActivityEndScheduleCb, self)
    self:_NormalClose()
end

--endregion

function XUiRaceFightMain:_ShowWaiting()
    self:_SetMatchStatus(MatchStatus.Wait)
    self._Scene:PlayTrackAnim(true)

    self:_RemoveTimer()
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnShowExtraWaitingScheduleCb, self, self._WaitingTime * 1000)
end


function XUiRaceFightMain:_ShowExtraWaiting()
    self:_SetMatchStatus(MatchStatus.Wait)
    self._Scene:PlayTrackAnim(false)

    self:_RemoveTimer()
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnShowCountDownScheduleCb, self, self._ExtraChangeWaitTime * 1000)
end

function XUiRaceFightMain:_InitHeadsUI()
    self.PanelRaceMatch.gameObject:SetActive(true)

    XTool.UpdateDynamicItem(self._Heads, self._RaceIds, self.GridCharacter, XUiGridRaceFightCharacter, self)
    self._MiniMapView:InitMap(self._RaceIds, self._Scene)
    if self._TagIndex then
        self._Heads[self._TagIndex]:ShowTagPredict(true)
    end
end

function XUiRaceFightMain:_ShowTextInfo(index)
    local path = self._Control:GetClientConfig("CountdownUI", index)
    self.CountNumber:SetRawImage(path)
    self:PlayAnimation("Countdown")
    if self.XAudioObjectPlayer then
        self.XAudioObjectPlayer:PlayByKeyName("AudioStart321")
    end
end

function XUiRaceFightMain:_DelayStartRace()
    self:_RemoveDelayTimer()
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMain._OnDelayStartRaceScheduleCb, self, 150)
    self._IsHide = false
end

function XUiRaceFightMain:_ShowCountDown(count)
    if self._IsPlaying then return end

    self:_SetMatchStatus(MatchStatus.CountDown)

    self.PanelCountdown.gameObject:SetActive(true)
    self.PanleGo.gameObject:SetActive(false)

    self._TimeCount = count
    self:_ShowTextInfo(self._TimeCount)

    self:_RemoveTimer()
    XScheduleManagerPro.ScheduleForever(XUiRaceFightMain._OnCountDownScheduleCb, self, XScheduleManagerPro.SECOND)
end

---region 定时器回调

---倒计时循环：每秒递减 _TimeCount，归零播报开赛并停表
---@param self XUiRaceFightMain
function XUiRaceFightMain:_OnCountDownScheduleCb()
    local timeGap = 1
    self._TimeCount = self._TimeCount - timeGap
    if self._TimeCount >= 0 then
        if self._TimeCount == 0 then
            self:_DelayStartRace()
            self:_SetMatchStatus(MatchStatus.Matching)
            self.PanleGo.gameObject:SetActive(true)
            self:PlayAnimation("Go")
            self.PanelCountdown.gameObject:SetActive(false)
            self:PlayAnimation("Enable")
            if self.XAudioObjectPlayer then
                self.XAudioObjectPlayer:PlayByKeyName("AudioStartGo")
                self.XAudioObjectPlayer:PlayByKeyName("BGMStart")
            end
        else
            if self._TimeCount - math.floor(self._TimeCount) < 0.2 then
                self:_ShowTextInfo(self._TimeCount)
            end
        end
    else
        self.PanleGo.gameObject:SetActive(false)
        XScheduleManagerPro.UnSchedule(XUiRaceFightMain._OnCountDownScheduleCb, self)
    end
end

---等待面板计时结束：进入额外等待阶段
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnShowExtraWaitingScheduleCb(self)
    self:_ShowExtraWaiting()
end

---额外等待结束：进入倒计时
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnShowCountDownScheduleCb(self)
    self:_ShowCountDown(self._StartCountTime)
end

---延迟开赛：正式播放比赛并开启地图特效轮询
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnDelayStartRaceScheduleCb(self)
    self:_StartMatch()
end

---断流等待超时：停止比赛并弹窗引导退出
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnWaitExitScheduleCb(self)
    if self._IsDestroyUi then return end
    self._OpenTips = true
    self._Scene:Stop()
    self:_ShowLoadingMask(false)
    local contentStr = self._IsFinish and XUiHelper.GetText("RaceEndDesc") or XUiHelper.GetText("RaceErrorDesc")
    XUiManager.DialogTip(nil, contentStr, XUiManager.DialogType.OnlySure, nil, function()
        self:_OnBtnRaceExitClick()
    end)
end

---比赛结束延迟弹结算确认框
---@param self XUiRaceFightMain
function XUiRaceFightMain._OnShowEndDialogScheduleCb(self)
    if self._NotTips or self._IsDestroyUi or self._OpenTips or self._ClientFinish then return end
    XUiManager.DialogTip(nil, XUiHelper.GetText("RaceEndDesc"), XUiManager.DialogType.OnlySure, nil, function()
        self:_OnBtnRaceExitClick()
    end)
end

---endregion

function XUiRaceFightMain:_SetMatchStatus(status)
    self:_SetPanelUiShow(status == MatchStatus.Wait)
    self._MiniMapView:SetVisible(status == MatchStatus.Matching and not self._ClientFinish)
    local isMatching = status == MatchStatus.Matching
    self.PanelRaceMatch.gameObject:SetActive(isMatching)
    local isMatchStarted = isMatching and self._CurrentStatus ~= MatchStatus.Matching
    self._CurrentStatus = status
    if isMatchStarted then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_FIGHT_MATCH_STARTED)
    end
end

function XUiRaceFightMain:_NormalClose()
    if self._IsCloseUiRaceFightMain then return end
    self._IsCloseUiRaceFightMain = true
    self:Close()
    self:_Record(2)
end

function XUiRaceFightMain:_Record(optId, selectId)
    if self._SceneType ~= XEnumConst.Race.GameMode.LiveStream and self._SceneType ~= XEnumConst.Race.GameMode.Playback then
        return
    end
    local dict = {}
    dict.opt_int = optId
    dict.play_type_int = self._SceneType == XEnumConst.Race.GameMode.LiveStream and 0 or 1
    dict.id_str = tostring(selectId and self._RaceIds[selectId] or 0)
    dict.round_id_str = tostring(self._RoundId)
    dict.guess_int = self._GuessId or 0
    dict.enter_count_int = self._EnterCount
    dict.enter_time_int = self._CurrentTime
    CS.XRecord.Record(dict, "900013", "RaceClientRecord")
end

return XUiRaceFightMain
