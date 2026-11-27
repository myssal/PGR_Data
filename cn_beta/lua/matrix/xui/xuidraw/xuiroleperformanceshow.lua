--[[
    角色表演界面特殊版(新手留存专用)
    复制来源: XUi/XUiDraw/XUiNewDrawMainV4P5Performance.lua(抽卡 S 级角色表演 UI, 源界面 OnStart 接抽卡奖励数据)
    用途差异: 解耦抽卡数据, 调用方直传角色 Id, 播放对应角色的表演
    prefab/场景/UiModel/配置表全部复用源界面, 零资源改动; 表演绑定器 XDrawPerformanceBinder 原样复用
    警告: 仅新手留存迭代专用, 调用方勿用于抽卡流程(抽卡流程请使用源界面 UiNewDrawMainV4P5Performance)
    调用方式: XLuaUiManager.Open("UiRolePerformanceShow", characterId, closeCb)
    closeCb 契约: closeCb(), 纯通知无参数; 传 closeCb 时本界面不自行关闭(自行Close会弹栈恢复下层UI造成闪烁),
    后续流程与界面移除由 closeCb 方负责, 移除用 XLuaUiManager.Remove("UiRolePerformanceShow") 按 uiName 移除; 不传 closeCb 则自行关闭
--]]
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local XDrawPerformanceBinder = require("XUi/XUiDraw/XDrawPerformanceBinder")

---@class XUiRolePerformanceShow : XLuaUi
---@field VideoPlayer XVideoPlayerUGUI
local XUiRolePerformanceShow = XLuaUiManager.Register(XLuaUi, "UiRolePerformanceShow")

function XUiRolePerformanceShow:OnAwake()
    self:RegisterUiEvents()
    self:InitScene()
    -- 进入表演场景，设置场景类型为战斗类型
    CS.XGlobalIllumination.SetSceneType(CS.XSceneType.Fight)
end

--- @param characterId number 直传的角色 Id(与抽卡奖励数据无关)
--- @param closeCb function|nil 关闭时的回调, 契约为 closeCb()(无参数, 纯通知); 传了则本界面不自行关闭, 由回调方负责(典型用法: 先打开下一界面, 再按 uiName 用 XLuaUiManager.Remove("UiRolePerformanceShow") 移除本界面); 不传则自行关闭
function XUiRolePerformanceShow:OnStart(characterId, closeCb)
    self.CloseCb = closeCb
    self.IsClosed = false
    self.IsInfoShown = false
    self.ImgBg.gameObject:SetActiveEx(false)
    self.PanelInfo.gameObject:SetActiveEx(false)
    self.PanelPerformance.gameObject:SetActiveEx(false)
    self.RImgIcon.gameObject:SetActiveEx(false)
    self.GridGeneralSkills = {}
    self:Refresh(characterId)
end

function XUiRolePerformanceShow:OnDestroy()
    self:CleanupPerformance()
    -- 离开表演场景，重置场景类型为Ui类型
    CS.XGlobalIllumination.SetSceneType(CS.XSceneType.Ui)
end

function XUiRolePerformanceShow:InitScene()
    self.PerformanceRoot = self.UiModelGo.transform:Find("PerformanceRoot")
    self.NpcRoot = self.PerformanceRoot:Find("NpcRoot")
    self.CameraRoot = self.PerformanceRoot:Find("CameraRoot")
    self.EffectRoot = self.PerformanceRoot:Find("EffectRoot")
    self.PerformancePlayable = self.PerformanceRoot:Find("PerformancePlayable")
    self.AnimEventSender = self.PerformancePlayable:GetComponent(typeof(CS.XTimeLine.XTimeLineAnimEventSender))
    self.PerformanceEventReceiver = self.PerformancePlayable:GetComponent(typeof(CS.XUiPerformanceEventReceiver))
    self.Loader = self.PerformanceRoot:GetLoader()

    self.UiModel.UiFarCamera.gameObject:SetActiveEx(false)
    self.UiModel.UiNearCamera.gameObject:SetActiveEx(false)

    -- XRLTerrainRendering 由 C# 构建，Lua 只传 UiSceneInfo.Transform
    if self.UiSceneInfo and self.UiSceneInfo.Transform then
        self.PerformanceEventReceiver:InitScene(self.UiSceneInfo.Transform)
    end
    -- 通用帧事件钩子
    --self.PerformanceEventReceiver:RegisterCustomCallback(function(param)
    --    self:OnPerformanceCustomEvent(param)
    --end)
end

function XUiRolePerformanceShow:Refresh(characterId)
    self.IsInfoShown = false
    self.CharacterId = characterId
    if not self.CharacterId or XTypeManager.GetTypeById(self.CharacterId) ~= XArrangeConfigs.Types.Character then
        XLog.Error("XUiRolePerformanceShow:Refresh error: characterId is not Character")
        self:DoClose()
        return
    end
    self.RolePerformanceConfig = XDrawConfigs.GetDrawRolePerformance(self.CharacterId)
    if not self.RolePerformanceConfig then
        XLog.Error("XUiRolePerformanceShow:Refresh error: RolePerformanceConfig is nil, CharacterId = " .. tostring(self.CharacterId))
        self:DoClose()
        return
    end
    self:RefreshInfo()
    self:LoadAsset()
    self:PlayEnterPerformance(function()
        self.PanelPerformance.gameObject:SetActiveEx(false)
        self:PlayCharacterPerformance()
    end)
end

function XUiRolePerformanceShow:RefreshInfo()
    local charConfig = XMVCA.XCharacter:GetCharacterTemplate(self.CharacterId)
    self.TxtCharacterName.text = charConfig.LogName

    local elementConfig = XMVCA.XCharacter:GetCharElement(charConfig.Element)
    local careerConfig = XMVCA.XCharacter:GetNpcTypeTemplate(charConfig.Career)
    self.TxtCharacterType.text = XUiHelper.GetText("DrawBannerRoleTypeText", elementConfig.ElementName, careerConfig.Name)

    -- 元素
    self.RImgTypeIcon:SetRawImage(elementConfig.Icon2)

    -- 机制
    local generalSkillIds = XMVCA.XCharacter:GetCharactersActiveGeneralSkillIdList(self.CharacterId)
    for index, id in ipairs(generalSkillIds) do
        local grid = self.GridGeneralSkills[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.RImgIcon, self.PanelType)
            self.GridGeneralSkills[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        local generalSkillConfig = XMVCA.XCharacter:GetModelCharacterGeneralSkill()[id]
        grid:SetRawImageEx(generalSkillConfig.IconTranspose)
    end

    for index = #generalSkillIds + 1, #self.GridGeneralSkills do
        local grid = self.GridGeneralSkills[index]
        if grid then
            grid.gameObject:SetActiveEx(false)
        end
    end

    -- 解耦②: 无抽卡碎片转换概念, 固定走源界面的非转换支行为
    self.NewBg.gameObject:SetActiveEx(true)
    self.Icon01.gameObject:SetActiveEx(true)
    self.Icon02.gameObject:SetActiveEx(false)
    if not self.GridChallengeUi1 then
        ---@type XUiGridCommon
        self.GridChallengeUi1 = XUiGridCommon.New(nil, self.GridChallenge1)
    end
    -- 解耦③: 最小数据形, XUiGridCommon:Refresh 支持带 TemplateId 的 table
    self.GridChallengeUi1:Refresh({ TemplateId = self.CharacterId })
end

function XUiRolePerformanceShow:LoadAsset()
    ---@type XDrawPerformanceBinder
    self.Binder = XDrawPerformanceBinder.New(self)
    self.Binder:Bind()
end

function XUiRolePerformanceShow:PlayEnterPerformance(callback)
    self.ImgBg.gameObject:SetActiveEx(false)
    self.PanelInfo.gameObject:SetActiveEx(false)
    self.PanelPerformance.gameObject:SetActiveEx(true)
    self.BtnSkip.gameObject:SetActiveEx(true)
    -- Q1: 特殊版不设置 EnterPerformanceVideoId(OnStart 不赋值), 守卫走假分支直接回调, 跳过入场视频
    -- 视频管线保留, 未来配置专用视频 Id 时给 self.EnterPerformanceVideoId 赋值即可启用
    if XTool.IsNumberValid(self.EnterPerformanceVideoId) then
        self.VideoPlayer.ActionEnded = callback
        self.VideoPlayer.ActionError = callback
        self.VideoPlayer:SetInfoByVideoId(self.EnterPerformanceVideoId)
        self.VideoPlayer:Prepare()
    else
        if callback then
            callback()
        end
    end
end

function XUiRolePerformanceShow:PlayCharacterPerformance()
    if not self.Binder:HasDirector() then
        self:ShowCharacterInfo()
        return
    end
    -- 播放表演
    self.Binder:Play()
    -- 播放音频
    local voiceId = self.RolePerformanceConfig.VoiceId or 0
    if voiceId > 0 then
        self.VoiceInfo = XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.Voice, voiceId)
    end
    -- 根据 UiShowTime 延迟显示角色信息；与 Timeline 时长取最小值，避免 UiShowTime > Timeline 时长导致空白等待
    local showTime = self.RolePerformanceConfig.UiShowTime or 0
    local duration = self.Binder:GetDuration()
    if duration > 0 and showTime > duration then
        showTime = duration
    end
    if showTime > 0 then
        local delay = math.floor(showTime * XScheduleManagerPro.SECOND)
        XScheduleManagerPro.ScheduleOnce(self._OnShowInfoTimer, self, delay)
    else
        self:ShowCharacterInfo()
    end
end

function XUiRolePerformanceShow:_OnShowInfoTimer()
    if XTool.UObjIsNil(self.GameObject) then
        return
    end
    self:ShowCharacterInfo()
end

function XUiRolePerformanceShow:ShowCharacterInfo()
    if self.IsInfoShown then
        return
    end
    self.IsInfoShown = true
    self.BtnSkip.gameObject:SetActiveEx(false)
    self.ImgBg.gameObject:SetActiveEx(true)
    self.PanelInfo.gameObject:SetActiveEx(true)
end

-- 通用帧事件回调占位（由 PerformanceEvent 轨道的 CustomEvent 帧事件触发）
--function XUiRolePerformanceShow:OnPerformanceCustomEvent(param)
--end

function XUiRolePerformanceShow:CleanupPerformance()
    XScheduleManagerPro.UnSchedule(self._OnShowInfoTimer, self)
    -- 还原被隐藏的 UI 场景渲染
    if not XTool.UObjIsNil(self.PerformanceEventReceiver) then
        self.PerformanceEventReceiver:RestoreScene()
    end
    if self.Binder then
        self.Binder:Stop()
        self.Binder = nil
    end
    if not XTool.UObjIsNil(self.AnimEventSender) then
        self.AnimEventSender:StopAllFramePlayedAudio()
    end
    if self.VoiceInfo then
        self.VoiceInfo:Stop()
        self.VoiceInfo = nil
    end
    if self.VideoPlayer then
        self.VideoPlayer:Stop()
    end
end

function XUiRolePerformanceShow:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.DoClose))
    self.BtnSkip:AddEventListener(handler(self, self.DoClose))
end

function XUiRolePerformanceShow:DoClose()
    if self.IsClosed then
        return
    end
    self.IsClosed = true
    if self.CloseCb then
        -- 有 closeCb 时本界面不自行 Close(弹栈会恢复下层UI造成闪烁), 后续流程与界面移除交由回调方处理(回调方按 uiName Remove)
        self.CloseCb()
        return
    end
    self:Close()
end

return XUiRolePerformanceShow
