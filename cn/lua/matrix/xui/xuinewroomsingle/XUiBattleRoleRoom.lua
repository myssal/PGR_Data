local XUiNewRoomFightControl = require("XUi/XUiCommon/XUiNewRoomFightControl")
local XUiButtonLongClick = require("XUi/XUiCommon/XUiButtonLongClick")
local CsXTextManager = CS.XTextManager
local XUiBattleRoleRoomDefaultProxy = require("XUi/XUiNewRoomSingle/XUiBattleRoleRoomDefaultProxy")
local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")

---@class XUiBattleRoleRoom : XLuaUi
---@field TxtFight2 UnityEngine.UI.Text
---@field TxtFight3 UnityEngine.UI.Text
---@field CharacterInfo1 UnityEngine.RectTransform
---@field CharacterInfo2 UnityEngine.RectTransform
---@field CharacterInfo3 UnityEngine.RectTransform
---@field BtnSupportToggle XUiComponent.XUiButton
---@field PanelTip UnityEngine.RectTransform
---@field TxtTips1 UnityEngine.UI.Text
---@field TxtTips2 UnityEngine.UI.Text
---@field BtnBack XUiComponent.XUiButton
---@field BtnMainUi XUiComponent.XUiButton
---@field TxtChapterName UnityEngine.UI.Text
---@field TxtStageName UnityEngine.UI.Text
---@field BtnTeamPrefab XUiComponent.XUiButton
---@field BtnChar1 UnityEngine.UI.Button
---@field ImgAdd1 UnityEngine.UI.Image
---@field BtnChar2 UnityEngine.UI.Button
---@field ImgAdd2 UnityEngine.UI.Image
---@field BtnChar3 UnityEngine.UI.Button
---@field ImgAdd3 UnityEngine.UI.Image
---@field PanelConditionContent UnityEngine.RectTransform
---@field BtnEnterFight XUiComponent.XUiButton
---@field PanelSkill UnityEngine.RectTransform
---@field ImgSkillIcon UnityEngine.UI.Image
---@field TxtSkillName UnityEngine.UI.Text
---@field TxtSkillDesc XUiComponent.XUiRichTextCustomRender
---@field ImgEnterFightOff UnityEngine.UI.Image
---@field ImgRoleRepace UnityEngine.UI.Image
---@field BtnRed XUiComponent.XUiButton
---@field BtnYellow XUiComponent.XUiButton
---@field BtnBlue XUiComponent.XUiButton
---@field PanelTabCaptain XUiButtonGroup
---@field PanelTeamLeader UnityEngine.RectTransform
---@field PanelSwitchRole UnityEngine.RectTransform
---@field BtnSwitchRole XUiComponent.XUiButton
---@field BtnSwitchRole01 XUiComponent.XUiButton
---@field BtnSwitchRole02 XUiComponent.XUiButton
---@field PanelCharacterLimit UnityEngine.RectTransform
---@field ImgCharacterLimit UnityEngine.UI.Image
---@field TxtCharacterLimit UnityEngine.UI.Text
---@field PanelFirstRole1 UnityEngine.RectTransform
---@field PanelFirstRole2 UnityEngine.RectTransform
---@field PanelFirstRole3 UnityEngine.RectTransform
---@field PanelBtnLeader UnityEngine.RectTransform
---@field BtnLeader XUiComponent.XUiButton
---@field PanelRole UnityEngine.RectTransform
---@field RImgCapIcon UnityEngine.UI.RawImage
---@field CharacterPets2 UiObject
---@field CharacterPets1 UiObject
---@field CharacterPets3 UiObject
---@field PanelExtraUiInfo UnityEngine.RectTransform
---@field BtnShowInfoToggle XUiComponent.XUiButton
---@field TxtFight1 UnityEngine.UI.Text
---@field ImgSkillLine UnityEngine.UI.Image
---@field DarkBottom UnityEngine.UI.RawImage
---@field PanelTipContainer UnityEngine.RectTransform
---@field GridTips UnityEngine.RectTransform
---@field PanelFirstInfo UnityEngine.RectTransform
---@field PanelNewRoomFightControl UnityEngine.RectTransform
---@field PanelStaminaBar2 UnityEngine.RectTransform
---@field PanelStaminaBar1 UnityEngine.RectTransform
---@field PanelStaminaBar3 UnityEngine.RectTransform
---@field ImgStaminaExpFill2 UnityEngine.UI.Image
---@field TxtMyStamina2 UnityEngine.UI.Text
---@field ImgStaminaExpFill1 UnityEngine.UI.Image
---@field TxtMyStamina1 UnityEngine.UI.Text
---@field ImgStaminaExpFill3 UnityEngine.UI.Image
---@field TxtMyStamina3 UnityEngine.UI.Text
---@field PanelCharacterCareer UnityEngine.RectTransform
---@field PanelCareerList UnityEngine.RectTransform
---@field GridCareer UiObject
---@field PanelTipGoContainer UnityEngine.RectTransform
---@field PanelGuildwarTips2 UnityEngine.RectTransform
---@field PanelGuildwarTips1 UnityEngine.RectTransform
---@field PanelGuildwarTips3 UnityEngine.RectTransform
---@field PanelAbility1 UnityEngine.RectTransform
---@field PanelAbility2 UnityEngine.RectTransform
---@field PanelAbility3 UnityEngine.RectTransform
---@field TxtAbility1 UnityEngine.UI.Text
---@field TxtAbility2 UnityEngine.UI.Text
---@field TxtAbility3 UnityEngine.UI.Text
---@field RImgArms1 UnityEngine.UI.RawImage
---@field RImgArms2 UnityEngine.UI.RawImage
---@field RImgArms3 UnityEngine.UI.RawImage
---@field TxtAbilityDesc1 UnityEngine.UI.Text
---@field TxtAbilityDesc2 UnityEngine.UI.Text
---@field TxtAbilityDesc3 UnityEngine.UI.Text
---@field TxtLoad2 UnityEngine.UI.Text
---@field TxtLoad1 UnityEngine.UI.Text
---@field TxtLoad3 UnityEngine.UI.Text
---@field BtnPanelLoad UnityEngine.RectTransform
---@field PanelLoad1 UnityEngine.RectTransform
---@field PanelLoad2 UnityEngine.RectTransform
---@field PanelLoad3 UnityEngine.RectTransform
---@field PanelColorTableTips1 UnityEngine.RectTransform
---@field PanelGuildwarUP1 UnityEngine.RectTransform
---@field PanelGuildwarSupport1 UnityEngine.RectTransform
---@field PanelColorTableTips2 UnityEngine.RectTransform
---@field PanelGuildwarUP2 UnityEngine.RectTransform
---@field PanelGuildwarSupport2 UnityEngine.RectTransform
---@field PanelColorTableTips3 UnityEngine.RectTransform
---@field PanelGuildwarUP3 UnityEngine.RectTransform
---@field PanelGuildwarSupport3 UnityEngine.RectTransform
---@field BtnHandbookBuff XUiComponent.XUiButton
---@field PanelBuffDetail UnityEngine.RectTransform
---@field GridBuff UnityEngine.RectTransform
---@field BtnTemplate XUiComponent.XUiButton
---@field BtnBuffDetailClose UnityEngine.RectTransform
---@field PanelRecommendGeneralSkill UnityEngine.RectTransform
---@field BtnLink XUiComponent.XUiButton
---@field PaneGeneralSkill UnityEngine.RectTransform
---@field PanelEffectPlayBuff2 UnityEngine.RectTransform
---@field PanelEffectPlayBuff1 UnityEngine.RectTransform
---@field PanelEffectPlayBuff3 UnityEngine.RectTransform
---@field BtnGarrisonBuff XUiComponent.XUiButton
---@field BtnAuto XUiComponent.XUiButton
---@field BtnAnimationSet XUiComponent.XUiButton
---@field TeamBlendNode2 XUiComponent.XUiStateControl
---@field TeamBlendNode1 XUiComponent.XUiStateControl
---@field TeamBlendNode3 XUiComponent.XUiStateControl
---@field PanelChangeMode1 UnityEngine.RectTransform
---@field PanelChangeMode2 UnityEngine.RectTransform
---@field PanelChangeMode3 UnityEngine.RectTransform
---@field PanelFormationLeader1 UnityEngine.RectTransform
---@field PanelFormationLeader2 UnityEngine.RectTransform
---@field PanelFormationLeader3 UnityEngine.RectTransform
---@field PanelFormationTips UnityEngine.RectTransform
---@field TxtFormationTips UnityEngine.UI.Text
---@field PanelTraitTips UnityEngine.RectTransform
---@field PanelEnterWarn UnityEngine.RectTransform
---@field PanelTraitGroup UnityEngine.RectTransform
---@field PanelEnergy1 UnityEngine.RectTransform
---@field PanelEnergy2 UnityEngine.RectTransform
---@field PanelEnergy3 UnityEngine.RectTransform
---@field BtnType1 XUiComponent.XUiButton
---@field PanelElementGeneralSkill1 UiObject
---@field BtnType2 XUiComponent.XUiButton
---@field PanelElementGeneralSkill2 UiObject
---@field BtnType3 XUiComponent.XUiButton
---@field PanelElementGeneralSkill3 UiObject
---@field PanelCharacterInfo1 UnityEngine.RectTransform
---@field PanelCharacterInfo2 UnityEngine.RectTransform
---@field PanelCharacterInfo3 UnityEngine.RectTransform
---@field PanelTrialRole2 UnityEngine.RectTransform
---@field PanelTrialRole1 UnityEngine.RectTransform
---@field PanelTrialRole3 UnityEngine.RectTransform
---@field PanelTrialRoleInfo2 UnityEngine.RectTransform
---@field PanelTrialRoleInfo1 UnityEngine.RectTransform
---@field PanelTrialRoleInfo3 UnityEngine.RectTransform
-- ======== AUTO FIELDS END ========
---@field private _StageLineupConfig XTableStageLineupType
local XUiBattleRoleRoom = XLuaUiManager.Register(XLuaUi, "UiBattleRoleRoom")
local XSpecialTrainActionRandom = require("XUi/XUiSpecialTrainBreakthrough/XSpecialTrainActionRandom")

local MAX_ROLE_COUNT = 3
local LONG_TIMER = 1
local StageId2ArgData = nil -- 关卡参数缓存，用于重复挑战时读取参数

--[[
    基本描述：通用编队界面，支持所有类型角色编队（XCharacter, XRobot, 其他自定义实体）
    参数说明：stageId : Stage表的Id
             team : XTeam 队伍数据，可通过XTeamManager相关接口获取对应的队伍或自己系统创建的队伍
             proxy : 代理定义，必须传入继承自XUiBattleRoleRoomDefaultProxy的类定义或传入匿名类(如下)
                -- 偷懒的一种写法，来源于1.只想实现一个接口而不想创建整个文件 2.修正旧编队界面带来的耦合逻辑写法
                匿名类：{
                    -- proxy : 等同于self, 属于代理实例, 是匿名类重写的接口的第一个参数
                    GetRoleAbility = function(proxy, entityId)
                        -- eg : 根据id处理自己的角色战力
                    end
                }
            challengeCount : 挑战次数
    使用规则：1.可参考XUiBattleRoleRoomDefaultProxy文件去重写自己玩法需要的接口，接口已基本写明注释，或查询该文件看相关实现
             2.当前页面增加功能时，如果不是通用编队的功能或不是所有玩法大概率能够使用的功能尽量不要直接加，可通过AOP接口切上下去加自己的功能
             3.可任意追加AOP接口，比如AOPOnStartBefore，AOPOnStartAfter，只切上下面去处理自己的逻辑
]]
function XUiBattleRoleRoom:OnAwake()
    -- 重定义 begin
    self.FirstEnterBtnGroup = self.PanelTabCaptain
    self.UiPointerCharacter1 = self.BtnChar1:GetComponent("XUiPointer")
    self.UiPointerCharacter2 = self.BtnChar2:GetComponent("XUiPointer")
    self.UiPointerCharacter3 = self.BtnChar3:GetComponent("XUiPointer")
    self.PanelRightTopTip = self.PanelTip
    self.TxtRightTopTip = self.TxtTips1
    self.FightControlGo = self.PanelNewRoomFightControl
    -- 重定义 end
    self.FubenManager = XDataCenter.FubenManager
    self.TeamManager = XDataCenter.TeamManager
    ---@type XTeam
    self.Team = nil
    self.StageId = nil
    self.Proxy = nil
    self.ChallengeCount = nil
    self.UiPanelRoleModels = nil
    self.LongClickTime = 0
    self.Camera = nil
    self.ChildPanelData = nil
    -- XUiNewRoomFightControl
    self.FightControl = nil
    self:InitUiPanelRoleModels()
    self:RegisterUiEvents()
    self:RegisterListeners()
end

-- team : XTeam, 不传的话默认使用主线队伍, 如果是旧系统改过来，可以参考下XTeamManager后面新加的接口去处理旧队伍数据
-- challengeCount : number, 挑战次数
function XUiBattleRoleRoom:OnStart(
    stageId,
    team,
    proxy,
    challengeCount,
    isReadArgsByCacheWithAgain,
    proxyArg)

    self.StageId = stageId
    local stageConfig = self:GetStageCfg(stageId)
    
    XMVCA.XFuben:SetCurStageIdInBattleRoom(stageId)

    local isStageHasValidGeneralSkill = XMVCA.XFuben:CheckHasValidGeneralSkillId(stageId) -- 如果关卡有效应推荐 每次强制刷新一遍
    if isStageHasValidGeneralSkill then
        self.TeamManager.SetGeneralSkillRefreshTrigger()
    end
    
    if isReadArgsByCacheWithAgain == nil then
        isReadArgsByCacheWithAgain = false
    end
    self.Camera = self.Transform:GetComponent("Canvas").worldCamera
    -- 判断是否有重复挑战
    if XRoomSingleManager.AgainBtnType[stageConfig.FunctionLeftBtn]
            or XRoomSingleManager.AgainBtnType[stageConfig.FunctionRightBtn] then
        StageId2ArgData = StageId2ArgData or {}
        local argData = StageId2ArgData[stageId]
        if isReadArgsByCacheWithAgain and argData then
            team = argData.team
            proxy = argData.proxy
            challengeCount = argData.challengeCount
        end
        StageId2ArgData[stageId] = {
            stageId = stageId,
            team = team,
            proxy = proxy,
            challengeCount = challengeCount
        }
    end

    -- 判断是否走特殊编队规则
    self._CanStageRobotBlendUse, self._StageLineupConfig = XMVCA.XFuben:GetConfigStageLineupType(stageId)

    local robotIds = stageConfig.RobotId
    if #robotIds > 0 and stageConfig.HideAction ~= 1 then
        -- 说明要使用机器人，默认抛弃传入的队伍和代理
        -- 去掉队伍是因为已经用不到原队伍，强制使用配置的机器人
        team = nil
    end
    -- 若队伍为空，优先根据关卡固定机器人，其次读取默认主线队伍
    if team == nil then
        if #robotIds > 0 then
            if self._CanStageRobotBlendUse then
                team = self:GetBlendTeamDataByStageId(stageId, robotIds)
            else
                team = self.TeamManager.CreateTempTeam(XTool.CloneEx(robotIds, true))
            end
        else
            -- 速通关卡使用不同的队伍
            local speedrunStageId = XMVCA.XPlotExhibition:GetSpeedrunStageId(stageId)
            if speedrunStageId then
                team = self.TeamManager.GetXTeamSpeedrun(stageId)
            else
                team = self.TeamManager.GetMainLineTeam()
            end
        end
    end
    if challengeCount == nil then
        challengeCount = 1
    end
    self.Team = team
    local proxyInstance = nil -- 代理实例
    if proxy == nil then
        -- 使用默认的
        proxyInstance = XUiBattleRoleRoomDefaultProxy.New(team, stageId)
    elseif not CheckIsClass(proxy) then
        -- 使用匿名类
        proxyInstance = CreateAnonClassInstance(proxy, XUiBattleRoleRoomDefaultProxy, team, stageId)
    else
        -- 使用自定义类
        proxyInstance = proxy.New(team, stageId, proxyArg)
    end
    self.Proxy = proxyInstance
    self.ChallengeCount = challengeCount
    -- 避免其他系统队伍数据错乱，预先清除
    self.Proxy:ClearErrorTeamEntityId(team, function(entityId)
        return self.Proxy:GetCharacterViewModelByEntityId(entityId) ~= nil
    end)

    self:CheckTeamMemberValid(self.StageId, self.Team)
    XDataCenter.TeamManager.SetBattleRoomCacheTeam(team)

    local isStop = self.Proxy:AOPOnStartBefore(self)
    if isStop then
        return
    end
    if not self.Proxy:CheckStageRobotIsUseCustomProxy(robotIds) then
        if proxy ~= nil then
            self.Proxy = XUiBattleRoleRoomDefaultProxy.New(team, stageId) -- 写回默认的代理
        end
    end
    -- 编队房界面元素显隐表载入（stageId 关联，缺行=全显；须在代理定稿后调用，故置于写回分支之后）
    self.Proxy:InitStageBattleRoomUi(stageId)
    -- 关卡名字刷新
    self:RefreshStageName()
    -- 效应功能开关，不影响元素显示
    self._IsEnableGeneralSkillSelection = true
    if self.Proxy.CheckIsEnableGeneralSkillSelection then
        self._IsEnableGeneralSkillSelection = self.Proxy:CheckIsEnableGeneralSkillSelection()
    end
    self:RefreshPanelRecommendGeneralSkill()
    self:RefreshGeneralSkill()

    local isShowRoleDetailInfo = self.Team:GetIsShowRoleDetailInfo()
    local isHasGeneralSkillIds = not string.IsNilOrEmpty(stageConfig.GeneralSkillIds)
    -- 如果有新机制  要强行打开信息按钮
    if isHasGeneralSkillIds then
        isShowRoleDetailInfo = true
    end
    -- 注册自动关闭
    local openAutoClose, autoCloseEndTime, callback = self.Proxy:GetAutoCloseInfo()
    if openAutoClose then
        self:SetAutoCloseInfo(autoCloseEndTime, callback)
    end
    -- 设置不可编辑时按钮状态
    local canEditor = self.Proxy:CheckIsCanEditorTeam(self.StageId, false)
    self.BtnTeamPrefab.gameObject:SetActiveEx(canEditor and not XUiManager.IsHideFunc and self.Proxy:CheckShowTeamPrefab())
    self.BtnTeamPrefab:ShowReddot(canEditor and (not XSaveTool.GetData("HasNeverOpenTeamPrefabV4P0" .. XPlayer.Id)) and self.Proxy:CheckShowTeamPrefab())
    self.PanelFirstInfo.gameObject:SetActiveEx(canEditor and self.Proxy:CheckShowFirstSet())
    -- 首发按钮组与 PanelFirstInfo 非 prefab 父子，须同开关双控，否则藏了首发设置入口按钮组仍可点
    self.PanelTabCaptain.gameObject:SetActiveEx(canEditor and self.Proxy:CheckShowFirstSet())
    -- self.BtnShowInfoToggle:SetButtonState(isShowRoleDetailInfo and XUiButtonState.Select or XUiButtonState.Normal)
    -- self.BtnShowInfoToggle.gameObject:SetActiveEx(canEditor)
    -- 常显元素按表一次性开关（房间生命周期内 stageId 不变，一次性设置即幂等）
    -- 模块1控组根 PanelSkill（BtnLeader/技能名/技能描述/技能图标/技能线全在其子树下，关组即整组隐藏）
    self.PanelSkill.gameObject:SetActiveEx(self.Proxy:CheckShowCaptainSet())
    self.BtnBack.gameObject:SetActiveEx(self.Proxy:CheckShowBack())
    self.BtnMainUi.gameObject:SetActiveEx(self.Proxy:CheckShowBack())
    self.Proxy:AOPOnStartAfter(self)
    -- 首次打开编队页时检查彩蛋语音；不放在OnEnable，避免从其他界面返回时重复触发。
    self:TryPlaySameTeamVoice()
end

function XUiBattleRoleRoom:OnEnable()
    XUiBattleRoleRoom.Super.OnEnable(self)
    self:RefreshRoleInfos()
    -- 设置首出信息
    self.FirstEnterBtnGroup:SelectIndex(self.Team:GetFirstFightPos())
    -- 刷新提示
    self:RefreshTipGrids()
    -- 刷新支援状态
    self:RefreshSupportToggle()
    -- 刷新战力控制状态
    self:RefreshFightControlState()
    -- 刷新角色详细信息
    local showRoleDetail = nil
    local canEditor = self.Proxy:CheckIsCanEditorTeam(self.StageId, false)

    if canEditor and not self.FirstInFin then
        local stageConfig = self:GetStageCfg(self.StageId)
        if not string.IsNilOrEmpty(stageConfig.GeneralSkillIds) then
            self:OnBtnShowInfoToggleClicked(1)
            goto SkipCheckShow
        end
    end

    if not canEditor then
        showRoleDetail = false
    end
    if self.Proxy.CheckIsEnableGeneralSkillSelection and self.Proxy:CheckIsEnableGeneralSkillSelection() then
        self.PanelGeneralSkill:Refresh()
    end
    self:RefreshRoleDetalInfo(showRoleDetail)
    :: SkipCheckShow ::
    self:RefreshRobotTeamBlenderShow()
    -- 设置子面板配置
    self.ChildPanelData = self.Proxy:GetChildPanelData()
    self:LoadChildPanelInfo()
    -- 设置进入战斗按钮状态
    self:RefreshBtnEnterFight()
    self:RefreshAnimationSet()
    self.Proxy:AOPOnEnableAfter(self)

    self.FirstInFin = true
    XEventManager.AddEventListener(XEventId.EVENT_FIGHT_ANIM_ENABLE, self.RefreshAnimationSet, self)
    XEventManager.AddEventListener(XEventId.EVENT_TEAM_PREFAB_ENTITY_CHANGE, self.OnTeamEntityChange, self)
end

-- 此方法调用优先级高于所有方法，此时self.Proxy是空的
-- 因此这里只能硬编码
function XUiBattleRoleRoom:OnGetEvents()
    return { XEventId.EVENT_ACTIVITY_ON_RESET }
end

function XUiBattleRoleRoom:OnNotify(evt, ...)
    self.Proxy:OnNotify(evt, ...)
end

function XUiBattleRoleRoom:OnDisable()
    XUiBattleRoleRoom.Super.OnDisable(self)
    XMVCA.XFavorability:StopCv()
    XEventManager.RemoveEventListener(XEventId.EVENT_FIGHT_ANIM_ENABLE, self.RefreshAnimationSet, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TEAM_PREFAB_ENTITY_CHANGE, self.OnTeamEntityChange, self)
end

function XUiBattleRoleRoom:OnDestroy()
    XUiBattleRoleRoom.Super.OnDestroy(self)
    self:UnRegisterListeners()
    if self.ChildPanelData and self.ChildPanelData.instanceProxy
            and self.ChildPanelData.instanceProxy.OnDestroy then
        self.ChildPanelData.instanceProxy:OnDestroy()
    end
    XMVCA.XFavorability:StopCv()

    for k, cuteRandomControllers in pairs(self.CuteRandomControllers) do
        if cuteRandomControllers then
            cuteRandomControllers:Stop()
        end
    end

    self.XUiButtonLongClick1:Destroy()
    self.XUiButtonLongClick2:Destroy()
    self.XUiButtonLongClick3:Destroy()

    XMVCA.XFuben:ClearCacheBattleRoleRoomRobotSkillIdChangeData()

    self.Proxy:AOPOnDestroyAfter(self)

    XMVCA.XFuben:SetCurStageIdInBattleRoom(nil)

    XDataCenter.TeamManager.ClearBattleRoomCacheTeam()
end

--######################## 私有方法 ########################

function XUiBattleRoleRoom:RegisterUiEvents()
    self.BtnBack.CallBack = function()
        if self.Proxy:AOPOnClickBtnBack(self) then
            return
        end
        self:Close()
    end
    self.BtnMainUi.CallBack = function()
        XLuaUiManager.RunMain()
    end
    self.BtnEnterFight.CallBack = function()
        self:OnBtnEnterFightClicked()
    end
    for pos = 1, MAX_ROLE_COUNT do
        local rolePos = pos
        self["BtnType" .. pos].CallBack = function()
            self:OpenCharacterAttributeDetail(rolePos, XEnumConst.UiCharacterAttributeDetail.BtnTab.Career)
        end
        self["PanelElementGeneralSkill" .. pos]:GetObject("BtnRoleDetailToggle").CallBack = function()
            self:OpenCharacterAttributeDetail(rolePos, XEnumConst.UiCharacterAttributeDetail.BtnTab.Element)
        end
    end
    self.BtnLeader.CallBack = function()
        self:OnBtnLeaderClicked()
    end
    -- 首出按钮组
    local firstTabGroup = { self.BtnRed, self.BtnBlue, self.BtnYellow }
    self.FirstEnterBtnGroup:Init(firstTabGroup, function(tabIndex)
        self:OnEnterSortBtnGroupClicked(tabIndex)
    end)
    -- 角色拖动相关
    self.XUiButtonLongClick1 = XUiButtonLongClick.New(self.UiPointerCharacter1, 10, self, nil, self.OnBtnCharacter1LongClicked, self.OnBtnCharacter1LongClickUp, false)
    self.XUiButtonLongClick2 = XUiButtonLongClick.New(self.UiPointerCharacter2, 10, self, nil, self.OnBtnCharacter2LongClicked, self.OnBtnCharacter2LongClickUp, false)
    self.XUiButtonLongClick3 = XUiButtonLongClick.New(self.UiPointerCharacter3, 10, self, nil, self.OnBtnCharacter3LongClicked, self.OnBtnCharacter3LongClickUp, false)
    -- 角色点击
    self:RegisterClickEvent(self.BtnChar1, self.OnBtnChar1Clicked)
    self:RegisterClickEvent(self.BtnChar2, self.OnBtnChar2Clicked)
    self:RegisterClickEvent(self.BtnChar3, self.OnBtnChar3Clicked)
    self.BtnTeamPrefab.CallBack = function()
        self:OnBtnTeamPrefabClicked()
    end

    local uiObjPartner
    for pos = 1, MAX_ROLE_COUNT do
        -- 宠物加号点击
        uiObjPartner = self["CharacterPets" .. pos]
        uiObjPartner:GetObject("BtnClick").CallBack = function()
            --混用规则优先
            if not self._CanStageRobotBlendUse then
                if not self.Proxy:CheckIsCanEditorTeam(self.StageId) then
                    return
                end
            end

            if self.Proxy:AOPGoPartnerCarry(self.Team, pos) then
                return
            end
            local entityId = self.Team:GetEntityIdByTeamPos(pos)
            if XEntityHelper.GetIsRobot(entityId) then
                XUiManager.TipErrorWithKey("RobotParnerTips")
                return
            end
            XDataCenter.PartnerManager.GoPartnerCarry(self.Team:GetEntityIdByTeamPos(pos), false)
        end

        -- 战前切换形态按钮点击
        self["PanelChangeMode" .. pos]:FindTransform("Btn"):GetComponent(typeof(CS.XUiComponent.XUiButton)).CallBack = function()
            self:OnBtnChangeModeClicked(pos)
        end
    end
    -- 支援
    self.BtnSupportToggle.CallBack = function(state)
        self:OnBtnSupportToggleClicked(state)
    end
    -- 入场动画选择
    self.BtnAnimationSet.CallBack = handler(self, self.OnBtnAnimationSetClick)
end

function XUiBattleRoleRoom:OpenCharacterAttributeDetail(pos, tabIndex)
    local entityId = self.Team:GetEntityIdByTeamPos(pos)
    if not XTool.IsNumberValid(entityId) then
        return
    end
    local characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
    if not characterViewModel then
        return
    end
    local sourceEntityId = characterViewModel:GetSourceEntityId()
    local transformElement, targetPosList = self.Team:GetElementActiveTransform()
    transformElement = table.contains(targetPosList, pos) and transformElement or 0
    XLuaUiManager.Open("UiCharacterAttributeDetail", sourceEntityId, tabIndex, nil, transformElement)
end

function XUiBattleRoleRoom:RegisterListeners()
    XEventManager.AddEventListener(XEventId.EVENT_FIGHT_BEGIN_PLAYMOVIE, self.OnBeginBattleAutoRemove, self)
    XEventManager.AddEventListener(XEventId.EVENT_FIGHT_LOADINGFINISHED, self.OnBeginBattleAutoRemove, self)
end

function XUiBattleRoleRoom:UnRegisterListeners()
    XEventManager.RemoveEventListener(XEventId.EVENT_FIGHT_BEGIN_PLAYMOVIE, self.OnBeginBattleAutoRemove, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FIGHT_LOADINGFINISHED, self.OnBeginBattleAutoRemove, self)
end

function XUiBattleRoleRoom:OnBtnChangeModeClicked(pos)
    local entityId = self.Team:GetEntityIdByTeamPos(pos)
    if not XTool.IsNumberValid(entityId) then
        return
    end

    local isRobot = XRobotManager.CheckIsRobotId(entityId)
    ---@type XRobot
    local XRobot = isRobot and XRobotManager.GetRobotById(entityId)

    local skillId, exchangeDesConfig = XMVCA.XCharacter:GetSkillExchangeDesSkillIdAndConfigByCharacterId(entityId)
    if not skillId then
        return
    end

    local finCb = function()
        self:RefreshRoleModels()
    end
    if isRobot then
        local skillLevel = XRobot:GetSkillGroupLevelBySkillId(skillId)
        XLuaUiManager.Open("UiRobotBattleRoomSkillSwitch", skillId, skillLevel, finCb, exchangeDesConfig, XRobot)
    else
        local skillLevel = XMVCA.XCharacter:GetSkillLevel(skillId)
        XLuaUiManager.Open("UiCharacterBattleRoomSkillSwitch", skillId, skillLevel, finCb, exchangeDesConfig)
    end
end

function XUiBattleRoleRoom:OnBtnSupportToggleClicked(state)
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.OtherHelp) then
        return
    end
    HaruPlayerPrefs.SetInt(XPrefs.AssistSwitch .. XPlayer.Id, state)
    if state == 1 then
        self:PlayRightTopTips(XUiHelper.GetText("FightAssistOpen"))
    else
        self:PlayRightTopTips(XUiHelper.GetText("FightAssistClose"))
    end
end

------------------------------------------------------------
-- 当预设队伍成员变更时刷新界面
------------------------------------------------------------
function XUiBattleRoleRoom:OnTeamEntityChange()
    if not self.Team then
        XLog.Warning("[XUiBattleRoleRoom] OnTeamEntityChange: Team is nil")
        return
    end

    -- 刷新角色显示
    self:RefreshRoleModels()
    self:RefreshCharacterRImgType()
    self:RefreshPartners()
    self:RefreshRoleDetalInfo()
    self:RefreshRobotTeamBlenderShow()
    self:RefreshTrialRoleShow()
    self:RefreshBtnEnterFight()
    self:RefreshAnimationSet()
end

function XUiBattleRoleRoom:TryPlaySameTeamVoice()
    local characterIds = {}
    for _, entityId in ipairs(self.Team:GetEntityIds()) do
        if XTool.IsNumberValid(entityId) then
            local characterId = self.Proxy:GetCharacterIdByEntityId(entityId)
            if XTool.IsNumberValid(characterId) then
                table.insert(characterIds, characterId)
            end
        end
    end

    return XMVCA.XFavorability:TryPlaySameTeamVoice(characterIds)
end

function XUiBattleRoleRoom:PlayJoinTeamCv(characterId, soundType)
    -- 选人上阵和应用预设共用此入口：彩蛋语音命中则优先播放，否则保留原队长/队员入队语音。
    if self:TryPlaySameTeamVoice() then return end

    XMVCA.XFavorability:PlayCvByType(characterId, soundType)
end

function XUiBattleRoleRoom:OnBtnTeamPrefabClicked()
    local oldCaptainEntityId = self.Team:GetCaptainPosEntityId()
    local oldEntityIds = XTool.Clone(self.Team:GetEntityIds())

    -- 打开预设界面
    XLuaUiManager.OpenWithCloseCallback("UiTeamPrefabMain", function()
        ------------------------------------------------------------
        -- [1] 播放 CV 逻辑（保持原逻辑）
        ------------------------------------------------------------
        local playEntityId = 0
        local soundType = XEnumConst.Favorability.SoundEventType.MemberJoinTeam
        local newCaptainEntityId = self.Team:GetCaptainPosEntityId()

        if XTool.IsNumberValid(newCaptainEntityId) and oldCaptainEntityId ~= newCaptainEntityId then
            playEntityId = newCaptainEntityId
            soundType = XEnumConst.Favorability.SoundEventType.CaptainJoinTeam
        else
            for pos, newEntityId in ipairs(self.Team:GetEntityIds()) do
                if XTool.IsNumberValid(newEntityId) and oldEntityIds[pos] ~= newEntityId then
                    playEntityId = newEntityId
                    soundType = XEnumConst.Favorability.SoundEventType.MemberJoinTeam
                    break
                end
            end
        end

        if XTool.IsNumberValid(playEntityId) then
            self:PlayJoinTeamCv(self.Proxy:GetCharacterIdByEntityId(playEntityId), soundType)
        end

        ------------------------------------------------------------
        -- [2] 若有差异检查角色（纯回调逻辑）
        ------------------------------------------------------------
        local nowEntityIds = self.Team:GetEntityIds()
        local isDiff = false
        for pos, entityId in ipairs(nowEntityIds) do
            if oldEntityIds[pos] ~= entityId then
                isDiff = true
                break
            end
        end
        if isDiff and self.Proxy and self.Proxy.FilterPresetTeamEntitiyIdsCallback then
            local teamInfoData = {
                TeamData = XTool.Clone(self.Team:GetEntityIds()),
                CaptainPos = self.Team:GetCaptainPos(),
                FirstFightPos = self.Team:GetFirstFightPos(),
                EnterCgIndex = self.Team.GetEnterCgIndex and self.Team:GetEnterCgIndex() or 0,
                SettleCgIndex = self.Team.GetSettleCgIndex and self.Team:GetSettleCgIndex() or 0,
                SelectedGeneralSkill = self.Team.GetSelectedGeneralSkill and self.Team:GetSelectedGeneralSkill() or 0,
            }
    
            self.Proxy:FilterPresetTeamEntitiyIdsCallback(teamInfoData, function()
                ------------------------------------------------------------
                -- [3] 所有弹窗交互结束后刷新 UI
                ------------------------------------------------------------
                self:RefreshRoleModels()
                self:RefreshPartners()
                self:RefreshRoleDetalInfo()
                self:RefreshRobotTeamBlenderShow()
                self:RefreshTrialRoleShow()
                self:RefreshBtnEnterFight()
                self:RefreshAnimationSet()
                XEventManager.DispatchEvent(XEventId.EVENT_BFRT_TEAM_UPDATE)
            end)
        end

    end, self.Team, nil, self.Proxy:IsTeamPrefabHideBtnCover())
end

function XUiBattleRoleRoom:OnBeginBattleAutoRemove()
    self:Remove()
end

function XUiBattleRoleRoom:OnBtnLeaderClicked()
    local characterViewModelDic = {}
    local viewModel = nil
    for pos, entityId in pairs(self.Team:GetEntityIds()) do
        characterViewModelDic[pos] = self.Proxy:GetCharacterViewModelByEntityId(entityId)
    end
    XLuaUiManager.Open("UiBattleRoleRoomCaptain", characterViewModelDic, self.Team:GetCaptainPos(), function(newCaptainPos)
        if self.Proxy:AOPOnCaptainPosChangeBefore(newCaptainPos, self.Team) then
            return
        end
        self.Team:UpdateCaptainPos(newCaptainPos)
        self:RefreshCaptainPosInfo()
    end)
end

-- val : 1 or 0 , 1是开启，0是关闭
function XUiBattleRoleRoom:OnBtnShowInfoToggleClicked(val)
    self.Team:SaveIsShowRoleDetailInfo(val)
    self:RefreshRoleDetalInfo(val == 1)
end

--- 低内存设备专用：进入编队详情前释放指定角色位的模型
--- 触发缓存淘汰策略，在低内存策略下会立刻执行 Destroy
---@param index number 队伍位置索引
function XUiBattleRoleRoom:__ReleaseRoleModelOnLowMemory(index)
    -- 初始化模型缓存池（默认使用普通策略）
    local isHarwareLowMemory = XHardwareManager.GetIsLowMemoryDevice()
    local isInSkyGarden = CS.XBigWorldHelper.IsInsideSkyGarden()

    -- 设备是低内存的情况下，处于空花环境，或者未约束仅空花环境，则启用
    local isEnableLowMemoryMode = isHarwareLowMemory and (isInSkyGarden or not XTool.IsNumberValidEx(CS.XGame.ClientConfig:GetInt("UiRoleLowMemoryOnlyInSG")))
    
    if not isEnableLowMemoryMode then
        return
    end
    
    local panelRoleModel = self.UiPanelRoleModels[index]
    
    if panelRoleModel then
        panelRoleModel:ReleaseCurrentModel()
    end
end

function XUiBattleRoleRoom:OnBtnChar1Clicked()
    self:OnBtnCharacterClicked(1)
end

function XUiBattleRoleRoom:OnBtnChar2Clicked()
    self:OnBtnCharacterClicked(2)
end

function XUiBattleRoleRoom:OnBtnChar3Clicked()
    self:OnBtnCharacterClicked(3)
end

function XUiBattleRoleRoom:OnBtnCharacter1LongClicked(time)
    self:OnBtnCharacterLongClick(1, time)
end

function XUiBattleRoleRoom:OnBtnCharacter2LongClicked(time)
    self:OnBtnCharacterLongClick(2, time)
end

function XUiBattleRoleRoom:OnBtnCharacter3LongClicked(time)
    self:OnBtnCharacterLongClick(3, time)
end

function XUiBattleRoleRoom:OnBtnCharacter1LongClickUp()
    self:OnBtnCharacterLongClickUp(1)
end

function XUiBattleRoleRoom:OnBtnCharacter2LongClickUp()
    self:OnBtnCharacterLongClickUp(2)
end

function XUiBattleRoleRoom:OnBtnCharacter3LongClickUp()
    self:OnBtnCharacterLongClickUp(3)
end

function XUiBattleRoleRoom:OnBtnCharacterLongClick(index, time)
    if not self.Proxy:CheckIsCanMoveUpCharacter(index, time) then
        return
    end
    -- 混用规则优先
    if not self._CanStageRobotBlendUse then
        if not self.Proxy:CheckIsCanEditorTeam(self.StageId) then
            return
        end
    end
    if not self.Proxy:CheckIsCanDrag(self.StageId) then
        return
    end
    -- 无实体直接不处理
    if self.Team:GetEntityIdByTeamPos(index) == 0 then
        return
    end
    self.LongClickTime = self.LongClickTime + time / 1000
    if self.LongClickTime > LONG_TIMER then
        self.ImgRoleRepace.gameObject:SetActiveEx(true)
        self.ImgRoleRepace.transform.localPosition = self:GetClickPosition()
    end
end

function XUiBattleRoleRoom:OnBtnCharacterLongClickUp(index)
    -- 未激活不处理
    if not self.ImgRoleRepace or not self.ImgRoleRepace.gameObject.activeSelf then
        return
    end
    self.LongClickTime = 0
    self.ImgRoleRepace.gameObject:SetActiveEx(false)
    local transformWidth = self.Transform.rect.width
    local targetX = math.floor(self:GetClickPosition().x + transformWidth / 2)
    local targetIndex
    if targetX <= transformWidth / 3 then
        targetIndex = 2
    elseif targetX > transformWidth / 3 and targetX <= transformWidth / 3 * 2 then
        targetIndex = 1
    else
        targetIndex = 3
    end
    -- 相同直接不处理
    if index == targetIndex then
        return
    end
    if not self.Proxy:CheckIsCanMoveDownCharacter(targetIndex) then
        return
    end

    -- 判断关卡固定机器人混编
    if self._CanStageRobotBlendUse then
        -- 只有自由位才能相互交换
        local toType = self._StageLineupConfig.Type[targetIndex]
        local fromType = self._StageLineupConfig.Type[index]
        if fromType ~= XEnumConst.FuBen.StageLineupType.Free then
            XUiManager.TipText('BattleRoleRoomMoveFromInvalid')
            return
        end
        if toType ~= XEnumConst.FuBen.StageLineupType.Free then
            XUiManager.TipText('BattleRoleRoomMoveToInvalid')
            return
        end
    end

    self.Team:SwitchEntityPos(index, targetIndex)
    -- 刷新角色信息
    -- self:ActiveSelectColorEffect(targetIndex)
    self:RefreshRoleInfos()
    self:LoadChildPanelInfo()
    self:RefreshPartners()
    self:RefreshRoleDetalInfo()
    self:RefreshCharacterRImgType()
end

function XUiBattleRoleRoom:OnBtnCharacterClicked(index)
    local isStop = self.Proxy:AOPOnCharacterClickBefore(self, index)
    if isStop then
        return
    end
    --关卡固定队伍混编优先
    if self._CanStageRobotBlendUse then
        local type = self._StageLineupConfig.Type[index]
        if type == XEnumConst.FuBen.StageLineupType.RobotOnly then
            XUiManager.TipText('BattleRoleRoomRoleCannotEditTips')
            return
        elseif type == XEnumConst.FuBen.StageLineupType.Lock then
            XUiManager.TipText('BattleRoleRoomPosCannotEditTips')
            return
        end
    else
        if not self.Proxy:CheckIsCanEditorTeam(self.StageId) then
            return
        end
    end

    RunAsyn(function()
        local oldEntityId = self.Team:GetEntityIdByTeamPos(index)
        self:__ReleaseRoleModelOnLowMemory(index)
        XLuaUiManager.Open("UiBattleRoomRoleDetail"
        , self.StageId
        , self.Team
        , index
        , self.Proxy:GetRoleDetailProxy())
        local signalCode, newEntityId = XLuaUiManager.AwaitSignal("UiBattleRoomRoleDetail", "UpdateEntityId", self)
        if signalCode ~= XSignalCode.SUCCESS then
            return
        end
        if oldEntityId == newEntityId then
            return
        end
        if self.Team:GetEntityIdByTeamPos(index) <= 0 then
            return
        end
        -- 播放音效
        local soundType = XEnumConst.Favorability.SoundEventType.MemberJoinTeam
        if self.Team:GetCaptainPos() == index then
            soundType = XEnumConst.Favorability.SoundEventType.CaptainJoinTeam
        end
        self:PlayJoinTeamCv(self.Proxy:GetCharacterIdByEntityId(newEntityId), soundType)

        -- 播放脚底选中特效
        self:ActiveSelectColorEffect(index)
    end)
end

function XUiBattleRoleRoom:OnBtnEnterFightClicked()
    if self.Proxy:AOPOnClickFight(self) then
        return
    end
    self:EnterFight()
end

function XUiBattleRoleRoom:EnterFight()
    local canEnterFight, errorTip = self.Proxy:GetIsCanEnterFight(self.Team, self.StageId)
    if not canEnterFight then
        if errorTip then
            XUiManager.TipError(errorTip)
        end
        return
    end
    RunAsyn(function()
        -- 战力警告
        if self.FightControl then
            local fightControlResult, tipContent = self.FightControl:GetResult()
            if fightControlResult == XUiFightControlState.Ex then
                XUiManager.DialogTip(XUiHelper.GetText("AbilityInsufficient"), tipContent, XUiManager.DialogType.Normal)
                local signalCode, isOK = XLuaUiManager.AwaitSignal("UiDialog", "Close", self)
                if signalCode ~= XSignalCode.SUCCESS then
                    return
                end
                if not isOK then
                    return
                end
            end
        end
        local isAssist = HaruPlayerPrefs.GetInt(XPrefs.AssistSwitch .. XPlayer.Id) == 1
        self.Proxy:EnterFight(self.Team, self.StageId, self.ChallengeCount, isAssist)
    end)
end

function XUiBattleRoleRoom:OnEnterSortBtnGroupClicked(index)
    if self.Proxy:AOPOnFirstFightBtnClick(self.FirstEnterBtnGroup, index, self.Team) then
        return
    end
    if self.Team:GetFirstFightPos() ~= index then
        self.Team:UpdateFirstFightPos(index)
    end
    self:RefreshFirstFightInfo()
end

function XUiBattleRoleRoom:GetTeamCharacterTypes()
    local result = {}
    for _, entityId in ipairs(self.Team:GetEntityIds()) do
        if entityId > 0 then
            table.insert(result, self.Proxy:GetCharacterViewModelByEntityId(entityId):GetCharacterType())
        end
    end
    return result
end

function XUiBattleRoleRoom:GetClickPosition()
    return XUiHelper.GetScreenClickPosition(self.Transform, self.Camera)
end

function XUiBattleRoleRoom:GetCharacterLimitType()
    return XFubenConfigs.GetStageCharacterLimitType(self.StageId)
end

function XUiBattleRoleRoom:InitUiPanelRoleModels()
    local uiModelRoot = self.UiModelGo.transform
    self.UiPanelRoleModels = {}
    self.CuteRandomControllers = {}
    for i = 1, MAX_ROLE_COUNT do
        self.UiPanelRoleModels[i] = XUiPanelRoleModel.New(uiModelRoot:FindTransform("PanelRoleModel" .. i)
        , self.Name, nil, true, nil, true, true)
        self.CuteRandomControllers[i] = XSpecialTrainActionRandom.New()
    end
end

function XUiBattleRoleRoom:GetCurPosEntityRealCharId(pos)
    local entityId = self.Team:GetEntityIdByTeamPos(pos)
    local characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
    if not characterViewModel then
        return
    end
    local sourceEntityId = characterViewModel:GetSourceEntityId()
    if XRobotManager.CheckIsRobotId(sourceEntityId) then
        return XRobotManager.GetCharacterId(sourceEntityId)
    end
    return self.Proxy:GetCharacterIdByEntityId(entityId)
end

function XUiBattleRoleRoom:RefreshRoleModels()
    local characterViewModel
    local entityId
    local sourceEntityId
    local uiPanelRoleModel
    local cuteRandomController
    for pos = 1, MAX_ROLE_COUNT do
        cuteRandomController = self.CuteRandomControllers[pos]
        uiPanelRoleModel = self.UiPanelRoleModels[pos]
        entityId = self.Team:GetEntityIdByTeamPos(pos)
        characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        self["ImgAdd" .. pos].gameObject:SetActiveEx(characterViewModel == nil)
        if characterViewModel then
            --先展示模型根节点，避免隐藏后，重新显示时，动画无法播放
            uiPanelRoleModel:ShowRoleModel()
            sourceEntityId = characterViewModel:GetSourceEntityId()
            if XRobotManager.CheckIsRobotId(sourceEntityId) then
                local robot2CharEntityId = XRobotManager.GetCharacterId(sourceEntityId) -- charId
                local isOwn = XMVCA.XCharacter:IsOwnCharacter(robot2CharEntityId)

                -- 检测启用q版
                if self.Proxy:CheckUseCuteModel() and XCharacterCuteConfig.CheckHasCuteModel(robot2CharEntityId) then
                    if isOwn then
                        uiPanelRoleModel:UpdateCuteModel(nil, robot2CharEntityId, nil, nil, nil, nil, true)
                    else
                        local robotConfig = XRobotManager.GetRobotTemplate(sourceEntityId)
                        uiPanelRoleModel:UpdateCuteModel(nil, robotConfig.CharacterId, nil, nil, nil, nil, true)
                    end
                else
                    if XRobotManager.CheckUseFashion(sourceEntityId) and isOwn then
                        local character2 = XMVCA.XCharacter:GetCharacter(robot2CharEntityId)
                        local robot2CharViewModel = character2:GetCharacterViewModel()
                        uiPanelRoleModel:UpdateCharacterModel(robot2CharEntityId, nil, nil, nil, nil, robot2CharViewModel:GetFashionId())
                    else
                        local robotConfig = XRobotManager.GetRobotTemplate(sourceEntityId)
                        uiPanelRoleModel:UpdateRobotModel(sourceEntityId, robotConfig.CharacterId
                        , nil, robotConfig.FashionId, robotConfig.WeaponId, nil, nil, nil, "UiBattleRoleRoom")
                    end
                end
            else
                if self.Proxy:CheckUseCuteModel() and XCharacterCuteConfig.CheckHasCuteModel(sourceEntityId) then
                    uiPanelRoleModel:UpdateCuteModel(nil, sourceEntityId, nil, nil, nil, nil, true)
                else
                    uiPanelRoleModel:UpdateCharacterModel(sourceEntityId, nil, self.Name, nil, nil, characterViewModel:GetFashionId())
                end
            end
        else
            uiPanelRoleModel:HideRoleModel()
        end

        -- 检测技能切换
        local tempEntityId = nil
        if characterViewModel then
            tempEntityId = characterViewModel:GetSourceEntityId()
        end
        local xRobot = nil
        if tempEntityId and XRobotManager.CheckIsRobotId(tempEntityId) then
            xRobot = XRobotManager.GetRobotById(tempEntityId)
        end

        local xCharacter = XMVCA.XCharacter:GetCharacter(tempEntityId)
        local isHasSwitchSkill = false
        local switchSkillId = nil
        local skillExchangeConfig = nil

        local skillList = nil
        if xRobot then
            skillList = xRobot.Character.SkillList
        elseif xCharacter then
            skillList = xCharacter.SkillList
        end

        if skillList then
            for i, v in ipairs(skillList) do
                local skillId = v.Id
                local skillLevel = v.Level
                local groupSkillIds = XMVCA.XCharacter:GetGroupSkillIds(skillId)
                for index, skillId2 in ipairs(groupSkillIds) do
                    skillExchangeConfig = XMVCA.XCharacter:GetCharacterSkillExchangeDesBySkillIdAndLevel(skillId2, skillLevel)
                    if skillExchangeConfig ~= nil then
                        isHasSwitchSkill = true
                        switchSkillId = skillId2
                        break
                    end
                end

                if skillExchangeConfig ~= nil then
                    break
                end
            end
        end

        local curPanelChangeMode = self["PanelChangeMode" .. pos]
        local isShowCurPanelChangeMode = false
        if xRobot and XTool.IsNumberValid(xRobot:GetConfig().SwitchSkillGroupId) then
            if isHasSwitchSkill then
                local groupSkillIds = XMVCA.XCharacter:GetGroupSkillIds(switchSkillId)
                local curSelectSkillId = nil
                for index, skillId in ipairs(groupSkillIds) do
                    if xRobot:IsSkillUsing(skillId) then
                        curSelectSkillId = skillId
                        local skillLevel = xRobot:GetSkillLevel(curSelectSkillId)
                        local skillDetail = XMVCA.XCharacter:GetSkillGradeDesWithDetailConfig(curSelectSkillId, skillLevel)
                        curPanelChangeMode:FindTransform("RImgModeIcon"):GetComponent(typeof(CS.UnityEngine.UI.RawImage)):SetRawImage(skillDetail.Icon)
                        curPanelChangeMode:FindTransform("TxtMode"):GetComponent(typeof(CS.UnityEngine.UI.Text)).text = skillDetail.Name
                        curPanelChangeMode:FindTransform("TxtModeName"):GetComponent(typeof(CS.UnityEngine.UI.Text)).text = skillExchangeConfig.Title[index]
                        break
                    end
                end
                XMVCA.XFuben:SetCacheBattleRoleRoomRobotSkillIdChangeData(xRobot:GetId(), curSelectSkillId) -- 该行代码会将数据同步到服务器
                isShowCurPanelChangeMode = true
            else
                isShowCurPanelChangeMode = false
            end
        elseif xCharacter then
            if isHasSwitchSkill then
                local groupSkillIds = XMVCA.XCharacter:GetGroupSkillIds(switchSkillId)
                local curSelectSkillId = nil
                for index, skillId in ipairs(groupSkillIds) do
                    if XMVCA.XCharacter:IsSkillUsing(skillId) then
                        curSelectSkillId = skillId
                        local skillLevel = XMVCA.XCharacter:GetSkillLevel(curSelectSkillId)
                        local skillDetail = XMVCA.XCharacter:GetSkillGradeDesWithDetailConfig(curSelectSkillId, skillLevel)
                        curPanelChangeMode:FindTransform("RImgModeIcon"):GetComponent(typeof(CS.UnityEngine.UI.RawImage)):SetRawImage(skillDetail.Icon)
                        curPanelChangeMode:FindTransform("TxtMode"):GetComponent(typeof(CS.UnityEngine.UI.Text)).text = skillDetail.Name
                        curPanelChangeMode:FindTransform("TxtModeName"):GetComponent(typeof(CS.UnityEngine.UI.Text)).text = skillExchangeConfig.Title[index]
                        break
                    end
                end
                isShowCurPanelChangeMode = true
            else
                isShowCurPanelChangeMode = false
            end
        end

        -- 设置技能UiType为2，则不打显示切换模式
        if XTool.IsNumberValidEx(entityId) and isShowCurPanelChangeMode then
            local _, exchangeDesConfig = XMVCA.XCharacter:GetSkillExchangeDesSkillIdAndConfigByCharacterId(entityId)
            if exchangeDesConfig and exchangeDesConfig.UiType == XEnumConst.CHARACTER.SKILL_EXCHANGE_UI_TYPE.FORM then
                isShowCurPanelChangeMode = false
            end
        end

        curPanelChangeMode.gameObject:SetActiveEx(isShowCurPanelChangeMode)
        self:RefreshSelectColorEffect(pos)
    end

    -- 最后再刷新q版状态机
    if self.Proxy:CheckUseCuteModel() then
        for pos = 1, MAX_ROLE_COUNT do
            cuteRandomController = self.CuteRandomControllers[pos]
            uiPanelRoleModel = self.UiPanelRoleModels[pos]
            cuteRandomController:Stop()

            -- 如果有人物再刷新
            if uiPanelRoleModel:GetAnimator() then
                cuteRandomController:SetAnimator(uiPanelRoleModel:GetAnimator(), {}, uiPanelRoleModel)
                cuteRandomController:Play()
            end
        end
    end
end

function XUiBattleRoleRoom:RefreshPartners()
    local isStop = self.Proxy:AOPOnRefreshPartnersBefore(self)
    if isStop then
        return
    end
    local entityId = 0
    local partner = nil
    local characterViewModel = nil
    local uiObjPartner
    local rImgParnetIcon = nil
    local rImgPlus = nil
    for pos = 1, MAX_ROLE_COUNT do
        entityId = self.Team:GetEntityIdByTeamPos(pos)
        partner = self.Proxy:GetPartnerByEntityId(entityId)
        characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        uiObjPartner = self["CharacterPets" .. pos]
        uiObjPartner.gameObject:SetActiveEx(characterViewModel ~= nil and not XUiManager.IsHideFunc and self.Proxy:CheckShowRoleTypeInfo())
        rImgParnetIcon = uiObjPartner:GetObject("RImgType")
        rImgParnetIcon.gameObject:SetActiveEx(partner ~= nil)
        -- 资源构建滞后兼容：旧资源节点名 Img+，新资源改名 ImgPlus
        rImgPlus = uiObjPartner:GetObject("ImgPlus", false) or uiObjPartner:GetObject("Img+", false)
        if rImgPlus then
            rImgPlus.gameObject:SetActiveEx(not partner)
        end
        if partner then
            rImgParnetIcon:SetRawImage(partner:GetIcon())
        end
    end
end

function XUiBattleRoleRoom:RefreshCharacterRImgType()
    local entityId = 0
    local characterViewModel = nil
    local btnType = nil
    local iconPath = nil

    local tankCharInTeamCount = 0
    local amplifierInTeamCount = 0
    for pos = 1, MAX_ROLE_COUNT do
        entityId = self.Team:GetEntityIdByTeamPos(pos)
        characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        if characterViewModel and characterViewModel:GetProfessionType() == XEnumConst.CHARACTER.Career.Tank then
            tankCharInTeamCount = tankCharInTeamCount + 1
        elseif characterViewModel and characterViewModel:GetProfessionType() == XEnumConst.CHARACTER.Career.Amplifier then
            amplifierInTeamCount = amplifierInTeamCount + 1
        end
    end

    local obsActiveCarrer, obsPos = self.Team:GetObservationActiveCareer()
    for pos = 1, MAX_ROLE_COUNT do
        entityId = self.Team:GetEntityIdByTeamPos(pos)
        characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        -- 观测者职业的特殊处理
        btnType = self["BtnType" .. pos]
        btnType.gameObject:SetActiveEx(XTool.IsNumberValid(entityId) and self.Proxy:CheckShowRoleTypeInfo())
        local btnTypeUiObject = XTool.InitUiObjectByUi({}, btnType)
        local transformEffectRoot = btnTypeUiObject.TransformEffectRoot

        local isObsPos = XTool.IsNumberValid(obsPos) and obsPos == pos and obsActiveCarrer ~= XEnumConst.CHARACTER.Career.None
        transformEffectRoot.gameObject:SetActiveEx(isObsPos)
        local effectNameMap = XEnumConst.CHARACTER.TransformEffectName.Career
        local activeEffectName = isObsPos and effectNameMap[obsActiveCarrer] or nil
        for _, effectName in pairs(effectNameMap) do
            btnTypeUiObject[effectName].gameObject:SetActiveEx(effectName == activeEffectName)
        end

        if isObsPos then
            iconPath = XMVCA.XCharacter:GetNpcTypeIconObs(obsActiveCarrer)
        elseif characterViewModel then
            iconPath = characterViewModel:GetProfessionIcon()
        end

        if not string.IsNilOrEmpty(iconPath) then
            btnType:SetRawImage(iconPath)
        end
    end
end

-- 刷新脚底特效显隐
function XUiBattleRoleRoom:RefreshSelectColorEffect(index)
    local uiModelRoot = self.UiModelGo.transform
    local panelRoleEffect = uiModelRoot:FindTransform("PanelRoleEffect" .. index)
    local shengmingshuEffect = panelRoleEffect:FindTransform("FxUiShengmingshuFormation" .. index)
    local footEffect = panelRoleEffect:FindTransform("FxUiCharacterV2Foot0" .. index)
    panelRoleEffect.gameObject:SetActiveEx(true)
    local entityId = self.Team:GetEntityIdByTeamPos(index)
    local characterId = self.Proxy:GetCharacterIdByEntityId(entityId)
    local powerConfig = XMVCA.XCharacter:GetCharacterPowerConfig(characterId)
    if powerConfig and not XTool.IsTableEmpty(powerConfig) then
        shengmingshuEffect.gameObject:SetActiveEx(true)
        footEffect.gameObject:SetActiveEx(false)
    else
        shengmingshuEffect.gameObject:SetActiveEx(false)
        footEffect.gameObject:SetActiveEx(true)
    end
end

-- 激活脚底选人特效（含选中动画）
function XUiBattleRoleRoom:ActiveSelectColorEffect(index)
    self:RefreshSelectColorEffect(index)
    local uiModelRoot = self.UiModelGo.transform
    local panelRoleEffect = uiModelRoot:FindTransform("PanelRoleEffect" .. index)
    local entityId = self.Team:GetEntityIdByTeamPos(index)
    local characterId = self.Proxy:GetCharacterIdByEntityId(entityId)
    local powerConfig = XMVCA.XCharacter:GetCharacterPowerConfig(characterId)
    if not (powerConfig and not XTool.IsTableEmpty(powerConfig)) then
        local activeAnim = panelRoleEffect:FindTransform("DimianStart")
        activeAnim:GetComponent(typeof(CS.UnityEngine.ParticleSystem)):Play()
    end
end

function XUiBattleRoleRoom:RefreshFirstFightInfo()
    for i = 1, MAX_ROLE_COUNT do
        self["PanelFirstRole" .. i].gameObject:SetActiveEx(self.Team:GetFirstFightPos() == i and self.Proxy:CheckShowFirstTag())
    end
end

function XUiBattleRoleRoom:RefreshCaptainPosInfo()
    local captainPos = self.Team:GetCaptainPos()
    local entityId = self.Team:GetEntityIdByTeamPos(captainPos)
    local characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
    -- 三件套均在 PanelSkill 组根子树下，组根已被 OnStart 模块1开关控制，此处只按队长是否在场显隐
    self.RImgCapIcon.gameObject:SetActiveEx(characterViewModel ~= nil)
    self.TxtSkillDesc.gameObject:SetActiveEx(characterViewModel ~= nil)
    if characterViewModel then
        local captainSkillInfo = characterViewModel:GetCaptainSkillInfo()
        self.RImgCapIcon:SetRawImage(characterViewModel:GetSmallHeadIcon())
        self.TxtSkillName.text = captainSkillInfo.Name
        self.TxtSkillDesc.text = captainSkillInfo.Level > 0 and
                captainSkillInfo.Intro or CsXTextManager.GetText("CaptainSkillLock")
    else
        self.TxtSkillName.text = CsXTextManager.GetText("TeamDoNotChooseCaptain")
    end
end

function XUiBattleRoleRoom:RefreshRoleInfos()
    -- 刷新角色模型
    self:RefreshRoleModels()
    -- 刷新伙伴
    self:RefreshPartners()
    -- 刷新队长信息
    self:RefreshCaptainPosInfo()
    -- 刷新职业信息
    self:RefreshCharacterRImgType()
    -- 刷新战术投影角标与机器人信息卡
    self:RefreshTrialRoleShow()
    self.Proxy:AOPRefreshRoleInfosAfter(self)
end

function XUiBattleRoleRoom:LoadChildPanelInfo()
    if not self.ChildPanelData then
        return
    end
    local childPanelData = self.ChildPanelData
    -- 加载panel asset
    local instanceGo = childPanelData.instanceGo
    if XTool.UObjIsNil(instanceGo) then
        instanceGo = self.PanelExtraUiInfo:LoadPrefab(childPanelData.assetPath)
        childPanelData.instanceGo = instanceGo
        -- 加载panel proxy
        childPanelData.instanceProxy = childPanelData.proxy.New(instanceGo)
    end
    -- 加载proxy参数
    local proxyArgs = {}
    if childPanelData.proxyArgs then
        for _, argName in ipairs(childPanelData.proxyArgs) do
            if type(argName) == "string" then
                proxyArgs[#proxyArgs + 1] = self[argName]
            else
                proxyArgs[#proxyArgs + 1] = argName
            end
        end
    end
    childPanelData.instanceProxy:SetData(table.unpack(proxyArgs))
end

function XUiBattleRoleRoom:RefreshStageName()
    local chapterName, stageName = XMVCA.XFuben:GetFubenNames(self.StageId)
    self.TxtChapterName.text = chapterName
    self.TxtStageName.text = stageName
end

function XUiBattleRoleRoom:RefreshRoleDetalInfo(isShow)
    if isShow == nil then
        isShow = self.Team:GetIsShowRoleDetailInfo()
    end
    local entityId
    local characterViewModel
    local transformElement, targetPosList = self.Team:GetElementActiveTransform()
    for pos = 1, 3 do
        -- 模块9组根：角色信息整卡 PanelCharacterInfo（CharacterInfo/BtnType/PanelElementGeneralSkill 均在其下；CharacterPets 在 BtnChar 下由 :1017 另控）
        local characterInfoPanel = self["CharacterInfo" .. pos].transform.parent
        characterInfoPanel.gameObject:SetActiveEx(self.Proxy:CheckShowRoleTypeInfo())

        local panelElementGeneralSkill = nil

        if self._PanelElementGeneralSkillList == nil then
            self._PanelElementGeneralSkillList = {}
        end
        panelElementGeneralSkill = self._PanelElementGeneralSkillList[pos]

        if not panelElementGeneralSkill then
            local uiName = "PanelElementGeneralSkill" .. pos
            self[uiName].gameObject:SetActiveEx(false)
            panelElementGeneralSkill = require('XUi/XUiNewRoomSingle/XUiPanelRoleElementGeneralSkill').New(self[uiName], self, self._IsEnableGeneralSkillSelection)
            panelElementGeneralSkill:Close()

            self._PanelElementGeneralSkillList[pos] = panelElementGeneralSkill
        end

        entityId = self.Team:GetEntityIdByTeamPos(pos)
        characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        if characterViewModel then
            local sourceEntityId = characterViewModel:GetSourceEntityId()
            local charId = characterViewModel:GetId()
            self["TxtFight" .. pos].text = self.Proxy:GetRoleAbility(entityId)

            if self.Proxy:CheckShowRoleTypeInfo() then
                panelElementGeneralSkill:Open()
                -- 元素显示（肉鸽等自定义实体Id需经ViewModel还原为真实角色/机器人Id）
                panelElementGeneralSkill:RefreshElement(sourceEntityId, transformElement, table.contains(targetPosList, pos))

                -- 效应显示
                if isShow then
                    if self._IsEnableGeneralSkillSelection then
                        panelElementGeneralSkill:UpdateGeneralSkillCharacter(charId)
                        panelElementGeneralSkill:RefreshGeneralSkillIcons()
                    end
                else
                    if self._IsEnableGeneralSkillSelection then
                        panelElementGeneralSkill:UpdateGeneralSkillCharacter(charId)
                        panelElementGeneralSkill:ShowActiveGeneralSkillIcon()
                    end
                end
            else
                -- 宿主面板隐藏：元素格与效应 icon 池连坐（XUiNode 生命周期收口，禁裸 SetActiveEx）
                panelElementGeneralSkill:Close()
            end
        else
            characterInfoPanel.gameObject:SetActiveEx(false)
            panelElementGeneralSkill:Close()
        end
    end
end

-- 刷新机制提示
function XUiBattleRoleRoom:RefreshPanelRecommendGeneralSkill()
    self.PanelRecommendGeneralSkill.gameObject:SetActiveEx(false)

    if self.Proxy and self.Proxy.AOPOnRefreshRecommendGeneralSkillBefore then
        if self.Proxy:AOPOnRefreshRecommendGeneralSkillBefore(self, self.PanelRecommendGeneralSkill) then
            return
        end
    end

    -- 效应隐藏时推荐面板不创建（root 已被上方置 inactive，实例不创建即无生命周期问题）
    if self.Proxy.CheckIsEnableGeneralSkillSelection and not self.Proxy:CheckIsEnableGeneralSkillSelection() then
        return
    end

    local generalSkillIds = XMVCA.XFuben:GetGeneralSkillIds(self.StageId)
    if XTool.IsTableEmpty(generalSkillIds) then
        return
    end

    local XUiPanelRecommendGeneralSkill = require("XUi/XUiNewRoomSingle/XUiPanelRecommendGeneralSkill")
    self.XUiPanelRecommendGeneralSkill = XUiPanelRecommendGeneralSkill.New(self.PanelRecommendGeneralSkill, self, self.StageId)
    self.XUiPanelRecommendGeneralSkill:Open()
end

-- 刷新提示
function XUiBattleRoleRoom:RefreshTipGrids()
    -- 创建玩法自定义提示
    self.Proxy:CreateCustomTipGo(self.PanelTipGoContainer)
    -- 自身提示
    local descs = {}
    -- 关卡条件描述
    local suggestedConditionIds, forceConditionIds = XDataCenter.FubenManager.GetConditonByMapId(self.StageId)
    local conditions = {}
    appendArray(conditions, suggestedConditionIds)
    appendArray(conditions, forceConditionIds)
    for _, id in ipairs(conditions) do
        local _, desc = XConditionManager.CheckCondition(id, self.Team:GetEntityIds())
        table.insert(descs, desc)
    end
    -- 关卡事件配置描述
    local eventDesc = XRoomSingleManager.GetEventDescByMapId(self.StageId)
    if eventDesc then
        table.insert(descs, eventDesc)
    end
    -- 追加代理提示
    descs = appendArray(descs, self.Proxy:GetTipDescs())
    -- 创建提示
    XUiHelper.RefreshCustomizedList(self.PanelTipContainer, self.GridTips, #descs, function(i, grid)
        grid:GetComponent("UiObject"):GetObject("TxtDesc").text = descs[i]
    end)
    self.PanelTipContainer.gameObject:SetActiveEx(#descs > 0)
    -- 将所有的限制，职业，试用提示隐藏
    self.PanelCharacterLimit.gameObject:SetActiveEx(false)
    self.PanelCharacterCareer.gameObject:SetActiveEx(false)
    if self.Proxy:AOPHideCharacterLimits() then
        return
    end
    local viewModels = {}
    local teamEntityIds = {}
    for _, entityId in ipairs(self.Team:GetEntityIds()) do
        if entityId > 0 then
            table.insert(viewModels, self.Proxy:GetCharacterViewModelByEntityId(entityId))
            table.insert(teamEntityIds, entityId)
        end
    end
    -- 检查是否满足角色限制条件
    if XEntityHelper.CheckIsNeedRoleLimit(self.StageId, viewModels) then
        self:RefreshRoleLimitTip()
        return
    end
    -- 检查职业推荐
    local needCareerTip, types, indexDic = XEntityHelper.CheckIsNeedCareerLimit(self.StageId, viewModels)
    if needCareerTip then
        self.PanelCharacterCareer.gameObject:SetActiveEx(true)
        XUiHelper.RefreshCustomizedList(self.PanelCareerList, self.GridCareer, #types, function(index, grid)
            local uiObject = grid.transform:GetComponent("UiObject")
            local isActive = indexDic[index] or false
            local professionIcon = XMVCA.XCharacter:GetNpcTypeIcon(types[index])
            uiObject:GetObject("Normal").gameObject:SetActiveEx(isActive)
            uiObject:GetObject("Disable").gameObject:SetActiveEx(not isActive)
            uiObject:GetObject("RImgNormalIcon"):SetRawImage(professionIcon)
            uiObject:GetObject("RImgDisableIcon"):SetRawImage(professionIcon)
        end)
        return
    end
    -- 检查试用角色
    if XFubenConfigs.GetStageAISuggestType(self.StageId) ~= XFubenConfigs.AISuggestType.Robot then
        return
    end
    local compareAbility = false
    -- 拿到试玩角色的战力字典
    local characterId2AbilityDicWithRobot = {}
    local viewModel
    local entities = self.Proxy:GetEntities()
    if #entities <= 0 then
        XLog.Error(string.format("关卡Id%s字段AISuggestType配置为AISuggestType.Robot，但GetEntities获取数据为空，请实现GetEntities接口，可支持机器人战力提示"
        , self.StageId))
    end
    for _, entity in ipairs(entities) do
        viewModel = self.Proxy:GetCharacterViewModelByEntityId(entity:GetId())
        if XEntityHelper.GetIsRobot(viewModel:GetSourceEntityId()) then
            characterId2AbilityDicWithRobot[viewModel:GetId()] = self.Proxy:GetRoleAbility(entity:GetId())
        end
    end
    -- 与队伍比较
    for index, value in ipairs(viewModels) do
        if self.Proxy:GetRoleAbility(teamEntityIds[index])
                < (characterId2AbilityDicWithRobot[value:GetId()] or 0) then
            compareAbility = true
            break
        end
    end
    if compareAbility then
        self.PanelCharacterLimit.gameObject:SetActiveEx(true)
        self.ImgCharacterLimit.gameObject:SetActiveEx(false)
        self.TxtCharacterLimit.text = XUiHelper.GetText("TeamRobotTips")
    end
end

function XUiBattleRoleRoom:RefreshRoleLimitTip()
    -- XFubenConfigs.CharacterLimitType
    local limitType = self:GetCharacterLimitType()
    local isShow = XFubenConfigs.IsStageCharacterLimitConfigExist(limitType)
    self.PanelCharacterLimit.gameObject:SetActiveEx(isShow or false)
    if not isShow then
        return
    end
    -- 图标
    self.ImgCharacterLimit:SetSprite(XFubenConfigs.GetStageCharacterLimitImageTeamEdit(limitType))
    -- 文案
    if limitType == XFubenConfigs.CharacterLimitType.IsomerDebuff or
            limitType == XFubenConfigs.CharacterLimitType.NormalDebuff then
        self.TxtCharacterLimit.text = XFubenConfigs.GetStageMixCharacterLimitTips(limitType
        , self:GetTeamCharacterTypes())
        return
    end
    local limitBuffId = XFubenConfigs.GetStageCharacterLimitBuffId(self.StageId)
    self.TxtCharacterLimit.text = XFubenConfigs.GetStageCharacterLimitTextTeamEdit(limitType
    , self.Team:GetCharacterType(), limitBuffId)
end

function XUiBattleRoleRoom:RefreshSupportToggle()
    -- 表开关仅否决（藏），不改动 HaveAssist/功能锁/PlayerPrefs 既有逻辑
    if not self.Proxy:CheckShowSupportToggle() then
        self.BtnSupportToggle.gameObject:SetActiveEx(false)
        return
    end
    local stageInfo = XMVCA.XFuben:GetStageInfo(self.StageId)
    -- 关卡不需要支援直接隐藏返回
    if stageInfo and stageInfo.HaveAssist ~= 1 then
        self.BtnSupportToggle.gameObject:SetActiveEx(false)
        return
    end
    -- 主线，或者HaveAssist为1显示支援
    self.BtnSupportToggle.gameObject:SetActiveEx(true)
    -- 设置是否开启支援功能
    local canOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.OtherHelp)
    self.BtnSupportToggle:SetButtonState(canOpen and XUiButtonState.Normal or XUiButtonState.Disable)
    if not canOpen then
        return
    end
    -- 设置上一次支援状态
    local assistSwitch = HaruPlayerPrefs.GetInt(XPrefs.AssistSwitch .. XPlayer.Id)
    self.BtnSupportToggle:SetButtonState(assistSwitch == 1
            and XUiButtonState.Select or XUiButtonState.Normal)
end

function XUiBattleRoleRoom:PlayRightTopTips(message)
    self.PanelRightTopTip.gameObject:SetActiveEx(true)
    self.TxtRightTopTip.text = message
    self:PlayAnimation("PanelTipEnable")
end

-- 刷新激活效应
function XUiBattleRoleRoom:RefreshGeneralSkill()
    if self._IsEnableGeneralSkillSelection then
        self.PanelGeneralSkill = require('XUi/XUiNewRoomSingle/XUiGridGeneralSkill').New(self.PaneGeneralSkill, self, self.StageId)
        self.PanelGeneralSkill:Open()
    else
        self.PaneGeneralSkill.gameObject:SetActiveEx(false)
    end
end

-- 刷新战力控制状态
function XUiBattleRoleRoom:RefreshFightControlState()
    local isStop = self.Proxy:AOPRefreshFightControlStateBefore(self)
    if isStop then
        return
    end
    local stageConfig = self:GetStageCfg(self.StageId)
    local teamAbilities = {}
    local viewModel = nil
    for pos, entityId in ipairs(self.Team:GetEntityIds()) do
        viewModel = self.Proxy:GetCharacterViewModelByEntityId(entityId)
        if viewModel == nil then
            table.insert(teamAbilities, 0)
        else
            table.insert(teamAbilities, self.Proxy:GetRoleAbility(entityId))
        end
    end
    if self.FightControl == nil then
        self.FightControl = XUiNewRoomFightControl.New(self.FightControlGo)
    end
    self.FightControl:UpdateInfo(stageConfig.FightControlId
    , teamAbilities
    , self.Proxy:CheckStageForceConditionWithTeamEntityId(self.Team, self.StageId, false)
    , self.StageId
    , self.Team:GetEntityIds())
end

function XUiBattleRoleRoom:RefreshBtnEnterFight()
    local isEmpty = self.Team:GetIsEmpty()
    self.BtnEnterFight:SetDisable(isEmpty, not isEmpty)
    local proxyName = self.Proxy:GetBtnEnterName()
    if proxyName == nil or proxyName == "" then
        proxyName = CsXTextManager.GetText("UIBattleRoleRoomBtnEnter")
    end
    self.BtnEnterFight:SetName(proxyName)
end

--- 刷新机器人队伍混编显示
function XUiBattleRoleRoom:RefreshRobotTeamBlenderShow()
    if self._CanStageRobotBlendUse then
        for i = 1, 3 do
            ---@type XUiComponent.XUiStateControl
            local stateCtrl = self['TeamBlendNode' .. i]
            local imgAdd = self['ImgAdd' .. i]

            local isImgAddShow
            if imgAdd then
                isImgAddShow = imgAdd.gameObject.activeSelf
                imgAdd.gameObject:SetActiveEx(false)
            end

            if stateCtrl then
                local type = self._StageLineupConfig.Type[i] or 0

                if type == XEnumConst.FuBen.StageLineupType.Lock then
                    stateCtrl:ChangeState('Disable')
                elseif type == XEnumConst.FuBen.StageLineupType.RobotOnly then
                    stateCtrl:ChangeState('Lock')
                elseif type == XEnumConst.FuBen.StageLineupType.CharacterOnly then
                    stateCtrl:ChangeState('Change')
                    -- 只能选同角色的自机或机器人，仍属"可选择上阵"，空位保留加号
                    if imgAdd then
                        imgAdd.gameObject:SetActiveEx(isImgAddShow)
                    end
                else
                    stateCtrl:ChangeState('None')

                    if imgAdd then
                        imgAdd.gameObject:SetActiveEx(isImgAddShow)
                    end
                end
            end
        end
    end
end

--- 刷新战术投影角标与机器人信息卡
--- 配置数组均按 RobotIds 下标对齐；显示位置以队伍当前编队为准，机器人上阵/换位后自动跟随
function XUiBattleRoleRoom:RefreshTrialRoleShow()
    -- 互斥显隐成对：先整体收起，再按队伍实际编队逐槽点亮
    for pos = 1, MAX_ROLE_COUNT do
        self["PanelTrialRole" .. pos].gameObject:SetActiveEx(false)
        self["PanelTrialRoleInfo" .. pos].gameObject:SetActiveEx(false)
    end

    local lineupConfig = self._StageLineupConfig
    if not self._CanStageRobotBlendUse or lineupConfig == nil or self.Team == nil then
        return
    end

    if XTool.IsTableEmpty(lineupConfig.RobotIds) then
        return
    end

    -- 遍历队伍实际槽位而非配置 RobotPos：换位/换人后角标与信息卡随之移动或收起
    for pos = 1, MAX_ROLE_COUNT do
        local robotId = self.Team:GetEntityIdByTeamPos(pos)
        local configIndex = self:_GetTrialRoleConfigIndex(robotId)
        if configIndex ~= nil then
            self:_RefreshTrialRoleNode(pos, configIndex, robotId)
        end
    end
end

--- 查找该实体在战术投影配置中的条目下标（RobotLabels/IsRobotShowNames 与 RobotIds 下标对齐）
---@param robotId number 队伍槽位上的实体Id
---@return number 配置条目下标；未配置该实体时返回 nil
function XUiBattleRoleRoom:_GetTrialRoleConfigIndex(robotId)
    if not XTool.IsNumberValid(robotId) then
        return nil
    end

    local robotIds = self._StageLineupConfig and self._StageLineupConfig.RobotIds
    if XTool.IsTableEmpty(robotIds) then
        return nil
    end

    for index, configRobotId in ipairs(robotIds) do
        if configRobotId == robotId then
            return index
        end
    end

    return nil
end

--- 刷新单个槽位的战术投影角标与机器人信息卡
---@param pos number 队伍槽位 1~3
---@param index number 配置条目序号
---@param robotId number 该槽位配置的机器人实体Id
function XUiBattleRoleRoom:_RefreshTrialRoleNode(pos, index, robotId)
    local lineupConfig = self._StageLineupConfig

    -- 角标文本直接取配置字符串；未配置文本时保持收起（RefreshTrialRoleShow 已统一置灰）
    local labelNode = self["PanelTrialRole" .. pos]
    local labelContent = lineupConfig.RobotLabels and lineupConfig.RobotLabels[index]
    if not string.IsNilOrEmpty(labelContent) then
        local labelUiObject = labelNode:GetComponent(typeof(CS.UiObject))
        local labelText = labelUiObject:GetObject("Text")
        labelText.text = labelContent
        labelNode.gameObject:SetActiveEx(true)
    end

    -- IsRobotShowNames 控制整套信息卡显隐
    local isRobotShowNames = lineupConfig.IsRobotShowNames
    if not (isRobotShowNames and isRobotShowNames[index] == true) then
        return
    end

    local characterViewModel = self.Proxy:GetCharacterViewModelByEntityId(robotId)
    if characterViewModel == nil then
        return
    end

    local infoNode = self["PanelTrialRoleInfo" .. pos]
    local infoUiObject = infoNode:GetComponent(typeof(CS.UiObject))
    local rawCharacter = infoUiObject:GetObject("RawCharacter")
    local textName = infoUiObject:GetObject("TextName")
    local textType = infoUiObject:GetObject("Text1")
    local iconElement = infoUiObject:GetObject("IconElement")

    -- RawCharacter 显示角色职业图标；名字显示完全限定名
    rawCharacter:SetRawImage(characterViewModel:GetProfessionIcon())
    textName.text = characterViewModel:GetLogName()

    -- 类型文本 = 元素名 + 职业名，文案模板与抽卡横幅同源（“火系进攻型”）
    local elementName = ""
    local elementIcon = nil
    local elementList = characterViewModel:GetObtainElements()
    if not XTool.IsTableEmpty(elementList) then
        local elementConfig = XMVCA.XCharacter:GetCharElement(elementList[1])
        if elementConfig then
            elementName = elementConfig.ElementName or ""
            elementIcon = elementConfig.Icon
        end
    end
    local careerName = ""
    local careerId = characterViewModel:GetCareer()
    if XTool.IsNumberValid(careerId) then
        careerName = XMVCA.XCharacter:GetCareerName(careerId) or ""
    end
    if not string.IsNilOrEmpty(elementName) and not string.IsNilOrEmpty(careerName) then
        textType.text = XUiHelper.GetText("DrawBannerRoleTypeText", elementName, careerName)
    else
        -- 缺元素或职业时模板会残留连接字，退回拼接避免出现“系进攻型”
        textType.text = elementName .. careerName
    end

    local isHasElementIcon = not string.IsNilOrEmpty(elementIcon)
    if isHasElementIcon then
        iconElement:SetRawImage(elementIcon)
    end
    iconElement.gameObject:SetActiveEx(isHasElementIcon)

    infoNode.gameObject:SetActiveEx(true)
end

function XUiBattleRoleRoom:CheckTeamMemberValid(stageId, team)
    local entityList = self.Proxy:GetValidEntityIdList(stageId, team)

    if not XTool.IsTableEmpty(entityList) then
        self.Team:CheckEntitiesValid(entityList)
    end

end

function XUiBattleRoleRoom:RefreshAnimationSet()
    if self.Proxy.CheckShowAnimationSet then
        self.BtnAnimationSet.gameObject:SetActiveEx(self.Proxy:CheckShowAnimationSet() and XMVCA.XFuben:IsFightCgEnable())
    else
        self.BtnAnimationSet.gameObject:SetActiveEx(false)
    end
end

function XUiBattleRoleRoom:OnBtnAnimationSetClick()
    XLuaUiManager.Open("UiPopupAnimationSet", self.Team)
end

function XUiBattleRoleRoom:GetBlendTeamDataByStageId(stageId, robotIds)
    ---@type XTeam
    local team = self.TeamManager.GetXTeamByStageIdEx(stageId)
    team:UpdateAutoSave(true)

    -- RobotPos 与 RobotIds 下标对齐：0 表示该机器人不上阵，1~3 为实际上阵槽位
    -- 未配置 RobotPos 时沿用旧规则「RobotIds 下标即上阵槽位」
    local robotTargetPos = nil
    local lineupConfig = self._StageLineupConfig
    if lineupConfig and not XTool.IsTableEmpty(lineupConfig.RobotPos)
            and not XTool.IsTableEmpty(lineupConfig.RobotIds) then
        robotTargetPos = {}
        for index, robotId in ipairs(lineupConfig.RobotIds) do
            local pos = lineupConfig.RobotPos[index]
            if pos ~= nil then
                robotTargetPos[robotId] = pos
            end
        end
    end

    -- 汇总目标槽位：posRobotIds[pos] = 该槽位要上阵的机器人
    local posRobotIds = {}
    for index, robotId in ipairs(robotIds) do
        local targetPos = index
        if robotTargetPos and robotTargetPos[robotId] ~= nil then
            targetPos = robotTargetPos[robotId]
        end
        if targetPos >= 1 and targetPos <= MAX_ROLE_COUNT then
            posRobotIds[targetPos] = robotId
        end
    end

    local isTeamEmpty = team:GetIsEmpty()
    if isTeamEmpty then
        -- 空队伍先按旧规则落位（不补零，避免 UpdateEntityIds 查重把 0 与被占位归一成同一 charId 而误删）
        team:UpdateEntityIds(XTool.CloneEx(robotIds, true))
    end

    -- 配置了 RobotPos 时先撤下不在目标槽位的试玩机器人，避免重定位后残留在旧槽位
    if robotTargetPos ~= nil then
        for index, robotId in ipairs(robotIds) do
            local targetPos = robotTargetPos[robotId]
            if targetPos ~= nil then
                for pos = 1, MAX_ROLE_COUNT do
                    if pos ~= targetPos and team:GetEntityIdByTeamPos(pos) == robotId then
                        team:UpdateEntityTeamPos(robotId, pos, false)
                    end
                end
            end
        end
    end

    -- 根据各个位置的权限和上阵角色进行校验和修正
    for pos = 1, MAX_ROLE_COUNT do
        local robotId = posRobotIds[pos]
        if robotId ~= nil then
            local entityId = team:GetEntityIdByTeamPos(pos)

            if lineupConfig.Type[pos] == XEnumConst.FuBen.StageLineupType.Lock then
                -- 锁定的位置不能有角色
                if XTool.IsNumberValid(entityId) then
                    team:UpdateEntityTeamPos(entityId, pos, false)
                end
            elseif lineupConfig.Type[pos] == XEnumConst.FuBen.StageLineupType.RobotOnly then
                -- 机器人位必须和配置一致
                if entityId ~= robotId then
                    team:UpdateEntityTeamPos(robotId, pos, true)
                end
            elseif lineupConfig.Type[pos] == XEnumConst.FuBen.StageLineupType.CharacterOnly then
                -- 角色位, 不是指定机器人或关联角色，则强制上机器人
                local characterId = XRobotManager.GetCharacterId(robotId)

                if XMVCA.XCharacter:CheckIsCharOrRobot(entityId) then
                    if (entityId ~= robotId and entityId ~= characterId) or (entityId == characterId and not XMVCA.XCharacter:IsOwnCharacter(characterId)) then
                        team:UpdateEntityTeamPos(robotId, pos, true)
                    end
                else
                    team:UpdateEntityTeamPos(robotId, pos, true)
                end
            elseif robotTargetPos ~= nil and entityId ~= robotId then
                -- RobotPos 显式指定落位：Free 槽位也按配置上阵该机器人
                team:UpdateEntityTeamPos(robotId, pos, true)
            end
        end
    end

    return team
end

function XUiBattleRoleRoom:GetStageCfg()
    -- 速通模式下，要是用速通关卡的配置来替换掉，原关卡的配置
    if XMVCA.XPlotExhibition:GetIsSpeedrun(self.StageId) then
        local stageId = XMVCA.XPlotExhibition:GetSpeedrunStageId(self.StageId)
        if stageId then
            local config = XMVCA.XFuben:GetStageCfg(stageId)
            if config then
                return config
            end
        end
    end
    return XMVCA.XFuben:GetStageCfg(self.StageId)
end

return XUiBattleRoleRoom

-- ======== UI INFO BEGIN ========
--[[
# UiBattleRoleRoom UI 信息
- GameObject: `UiBattleRoleRoom`
- Hierarchy 路径: `UiBattleRoleRoom`
- 基类: XLuaUi

## 节点树（被 UiObject 引用的物体会标注变量名）
```
UiBattleRoleRoom
└─ Animation
  └─ AnimEnable
  └─ PanelTipEnable
└─ FullScreenBackground
  └─ RawImage
└─ SafeAreaContentPane
  └─ PanelRoom
    └─ DarkBottom (被UiObject引用: DarkBottom)
    └─ PanelTop
      └─ PanelStageInfo
        └─ Image
        └─ TxtChapterName (被UiObject引用: TxtChapterName)
          └─ TxtStageName (被UiObject引用: TxtStageName)
      └─ BtnTeamPrefab (被UiObject引用: BtnTeamPrefab)
        └─ Normal
          └─ bg
          └─ Text
        └─ Press
          └─ bg
          └─ Text
        └─ Disable
          └─ Image
          └─ Text
        └─ Red
          └─ ImgBg
            └─ Text
    └─ PanelTraitGroup (被UiObject引用: PanelTraitGroup)
      └─ PanelTraitTips
        └─ ImgBg
        └─ TxtTraitName
          └─ ImgTrait
        └─ BtnTrait
    └─ PanelButtonTop
      └─ BtnBack
        └─ Normal
          └─ ImgNormal
            └─ TextBack
          └─ ImgNormalTxt
            └─ Txt
            └─ TextBack
          └─ ImgNormalTxtHandle
            └─ PcHandle
            └─ TextBack
        └─ Press
          └─ ImgNormal
            └─ TextBack
          └─ ImgNormalTxt
            └─ Txt
            └─ TextBack
          └─ ImgNormalHandle
            └─ PcHandle
            └─ TextBack
        └─ Select
        └─ Disable
      └─ BtnMainUi
        └─ Normal
          └─ ImgNormal
            └─ TextMainUi
          └─ ImgNormalTxt
            └─ Txt
            └─ TextMainUi
          └─ ImgNormalHandle
            └─ PcHandle
            └─ TextMainUi
        └─ Press
          └─ ImgNormal
            └─ TextMainUi
          └─ ImgNormalTxt
            └─ Txt
            └─ TextMainUi
          └─ ImgNormalHandle
            └─ PcHandle
            └─ TextMainUi
        └─ Select
        └─ Disable
    └─ PanelTeam
      └─ BtnChar2 (被UiObject引用: BtnChar2)
        └─ PanelAbility2 (被UiObject引用: PanelAbility2)
          └─ TxtAbility2 (被UiObject引用: TxtAbility2)
          └─ TxtAbilityDesc2 (被UiObject引用: TxtAbilityDesc2)
          └─ RImgArms2 (被UiObject引用: RImgArms2)
        └─ ImgAdd2 (被UiObject引用: ImgAdd2)
          └─ ImgNormal
          └─ Image
        └─ PanelCharacterInfo2 (被UiObject引用: PanelCharacterInfo2)
          └─ BtnType2
            └─ RImgType
            └─ TransformEffectRoot
              └─ TankEffect
              └─ AmplifierEffect
              └─ BreakerEffect
              └─ OverlinkerEffect
            └─ Normal
            └─ Press
              └─ ImgPressMask
          └─ PanelElementGeneralSkill2
            └─ PanelContent
              └─ PanelElementList
                └─ GridElement1
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ IceEffect
                      └─ FireEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ PhysicalEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement2
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ IceEffect
                      └─ FireEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ PhysicalEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement3
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ IceEffect
                      └─ FireEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ PhysicalEffect
                      └─ NihilityEffect
                      └─ MixedEffect
              └─ PanelGeneralSkillList
                └─ GridGeneralSkill
                  └─ RImgGeneralSkill
                  └─ RImgGeneralSkillNotActive
              └─ BtnRoleDetailToggle
                └─ Normal
                └─ Press
                  └─ ImgPress
            └─ ImgLine
          └─ CharacterInfo2 (被UiObject引用: CharacterInfo2)
            └─ line
            └─ TxtDis
            └─ TxtFight2 (被UiObject引用: TxtFight2)
            └─ line
            └─ ExpeditionPanelLevel
              └─ ImgLevel
              └─ ImgLevelMax
                └─ Text
            └─ ListGeneralSkill2
              └─ RImgGeneralSkill1
                └─ Mask
                  └─ Line
              └─ RImgGeneralSkill2
                └─ Line
        └─ PanelTrialRoleInfo2
          └─ RawImage
            └─ RawCharacter
          └─ Line
          └─ Text1
          └─ TextName
            └─ IconBg
              └─ IconElement
        └─ CharacterPets2
          └─ TxtDis
          └─ TxtFight
          └─ Image
          └─ ImgPlus
          └─ RImgType
          └─ BtnClick
        └─ PanelFirstRole2 (被UiObject引用: PanelFirstRole2)
          └─ Bg
          └─ Text
          └─ Text2
          └─ Text3
        └─ PanelTrialRole2
          └─ Bg
          └─ BgIcon1
          └─ BgIcon2
          └─ Text
        └─ PanelStaminaBar2 (被UiObject引用: PanelStaminaBar2)
          └─ ImgStaminaExpFill2 (被UiObject引用: ImgStaminaExpFill2)
          └─ Image
            └─ Image
          └─ TxtMyStamina2 (被UiObject引用: TxtMyStamina2)
        └─ PanelGuildwarTips2
          └─ PanelGuildwarUP2
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport2
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelColorTableTips2
          └─ PanelGuildwarUP2
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport2
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelLoad2 (被UiObject引用: PanelLoad2)
          └─ RImgDi
          └─ TxtLoad2 (被UiObject引用: TxtLoad2)
          └─ TxtFuZai
        └─ PanelDead
          └─ ImgBg
          └─ Text
        └─ PanelEffectPlayBuff
          └─ UiEffectPlayBuff
            └─ ImgBg
            └─ RImgBuff
            └─ PanelLock
              └─ ImgMask
              └─ ImgLock
            └─ Red
              └─ Image2
              └─ Image1
              └─ Animation
                └─ AnimEnable
        └─ ImgLock
          └─ Image
        └─ ImgDisable
          └─ Image
        └─ TeamBlendNode2 (被UiObject引用: TeamBlendNode2)
        └─ PanelChangeMode2 (被UiObject引用: PanelChangeMode2)
          └─ BattleRoleRoomChangeMode
            └─ TxtMode
            └─ TxtModeName
            └─ RImgModeIcon
            └─ Btn
        └─ PanelFormationLeader2 (被UiObject引用: PanelFormationLeader2)
          └─ BattleRoleRoomFormationLeader
            └─ ImgIcon
            └─ TxtLeader
        └─ PanelEnergy2
          └─ TxtEnergy2
          └─ BattleRoleRoomEnergy
            └─ ImgEnergy1
            └─ ImgEnergy2
            └─ ImgEnergy3
            └─ ImgIconInfinite
      └─ BtnChar1 (被UiObject引用: BtnChar1)
        └─ PanelAbility1 (被UiObject引用: PanelAbility1)
          └─ TxtAbility1 (被UiObject引用: TxtAbility1)
          └─ TxtAbilityDesc1 (被UiObject引用: TxtAbilityDesc1)
          └─ RImgArms1 (被UiObject引用: RImgArms1)
        └─ ImgAdd1 (被UiObject引用: ImgAdd1)
          └─ ImgNormal
          └─ Image
        └─ PanelCharacterInfo1 (被UiObject引用: PanelCharacterInfo1)
          └─ BtnType1
            └─ RImgType
            └─ TransformEffectRoot
              └─ TankEffect
              └─ AmplifierEffect
              └─ BreakerEffect
              └─ OverlinkerEffect
            └─ Normal
            └─ Press
              └─ ImgPressMask
          └─ ImgLine
          └─ PanelElementGeneralSkill1
            └─ PanelContent
              └─ PanelElementList
                └─ GridElement1
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement2
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement3
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
              └─ PanelGeneralSkillList
                └─ GridGeneralSkill
                  └─ RImgGeneralSkill
                  └─ RImgGeneralSkillNotActive
              └─ BtnRoleDetailToggle
                └─ Normal
                └─ Press
                  └─ ImgPress
          └─ CharacterInfo1 (被UiObject引用: CharacterInfo1)
            └─ line
            └─ line
            └─ TxtDis
            └─ TxtFight1 (被UiObject引用: TxtFight1)
            └─ ExpeditionPanelLevel
              └─ ImgLevel
              └─ ImgLevelMax
                └─ Text
        └─ PanelTrialRoleInfo1
          └─ RawImage
            └─ RawCharacter
          └─ Line
          └─ Text1
          └─ TextName
            └─ IconBg
              └─ IconElement
        └─ CharacterPets1
          └─ TxtDis
          └─ TxtFight
          └─ Image
          └─ ImgPlus
          └─ RImgType
          └─ BtnClick
        └─ PanelFirstRole1 (被UiObject引用: PanelFirstRole1)
          └─ Bg
          └─ Text
          └─ Text2
          └─ Text3
        └─ PanelTrialRole1
          └─ Bg
          └─ BgIcon1
          └─ BgIcon2
          └─ Text
        └─ PanelStaminaBar1 (被UiObject引用: PanelStaminaBar1)
          └─ ImgStaminaExpFill1 (被UiObject引用: ImgStaminaExpFill1)
          └─ Image
            └─ Image
          └─ TxtMyStamina1 (被UiObject引用: TxtMyStamina1)
        └─ PanelGuildwarTips1
          └─ PanelGuildwarUP1
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport1
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelColorTableTips1
          └─ PanelGuildwarUP1
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport1
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelLoad1 (被UiObject引用: PanelLoad1)
          └─ RImgDi
          └─ TxtLoad1 (被UiObject引用: TxtLoad1)
          └─ TxtFuZai
        └─ PanelDead
          └─ ImgBg
          └─ Text
        └─ PanelEffectPlayBuff
          └─ UiEffectPlayBuff
            └─ ImgBg
            └─ RImgBuff
            └─ PanelLock
              └─ ImgMask
              └─ ImgLock
            └─ Red
              └─ Image2
              └─ Image1
              └─ Animation
                └─ AnimEnable
        └─ ImgLock
          └─ Image
        └─ ImgDisable
          └─ Image
        └─ TeamBlendNode1 (被UiObject引用: TeamBlendNode1)
        └─ PanelChangeMode1 (被UiObject引用: PanelChangeMode1)
          └─ BattleRoleRoomChangeMode
            └─ TxtMode
            └─ TxtModeName
            └─ RImgModeIcon
            └─ Btn
        └─ PanelFormationLeader1 (被UiObject引用: PanelFormationLeader1)
          └─ BattleRoleRoomFormationLeader
            └─ ImgIcon
            └─ TxtLeader
        └─ PanelEnergy1
          └─ TxtEnergy
          └─ BattleRoleRoomEnergy
            └─ ImgEnergy1
            └─ ImgEnergy2
            └─ ImgEnergy3
            └─ ImgIconInfinite
      └─ BtnChar3 (被UiObject引用: BtnChar3)
        └─ PanelAbility3 (被UiObject引用: PanelAbility3)
          └─ TxtAbility3 (被UiObject引用: TxtAbility3)
          └─ TxtAbilityDesc3 (被UiObject引用: TxtAbilityDesc3)
          └─ RImgArms3 (被UiObject引用: RImgArms3)
        └─ ImgAdd3 (被UiObject引用: ImgAdd3)
          └─ ImgNormal
          └─ Image
        └─ PanelCharacterInfo3 (被UiObject引用: PanelCharacterInfo3)
          └─ BtnType3
            └─ RImgType
            └─ TransformEffectRoot
              └─ TankEffect
              └─ AmplifierEffect
              └─ BreakerEffect
              └─ OverlinkerEffect
            └─ Normal
            └─ Press
              └─ ImgPressMask
          └─ ImgLine
          └─ PanelElementGeneralSkill3
            └─ PanelContent
              └─ PanelElementList
                └─ GridElement1
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement2
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
                └─ GridElement3
                  └─ RImgElement
                  └─ PanelElementTransform
                    └─ RImgElementTransform
                    └─ TransformEffectRoot
                      └─ PhysicalEffect
                      └─ FireEffect
                      └─ IceEffect
                      └─ ElectricEffect
                      └─ DarkEffect
                      └─ NihilityEffect
                      └─ MixedEffect
              └─ PanelGeneralSkillList
                └─ GridGeneralSkill
                  └─ RImgGeneralSkill
                  └─ RImgGeneralSkillNotActive
              └─ BtnRoleDetailToggle
                └─ Normal
                └─ Press
                  └─ ImgPress
          └─ CharacterInfo3 (被UiObject引用: CharacterInfo3)
            └─ line
            └─ TxtDis
            └─ TxtFight3 (被UiObject引用: TxtFight3)
            └─ line
            └─ ExpeditionPanelLevel
              └─ ImgLevel
              └─ ImgLevelMax
                └─ Text
            └─ ListGeneralSkill3
              └─ RImgGeneralSkill1
                └─ Mask
                  └─ Line
              └─ RImgGeneralSkill2
                └─ Line
        └─ PanelTrialRoleInfo3
          └─ RawImage
            └─ RawCharacter
          └─ Line
          └─ Text1
          └─ TextName
            └─ IconBg
              └─ IconElement
        └─ CharacterPets3
          └─ TxtDis
          └─ TxtFight
          └─ Image
          └─ ImgPlus
          └─ RImgType
          └─ BtnClick
        └─ PanelFirstRole3 (被UiObject引用: PanelFirstRole3)
          └─ Bg
          └─ Text
          └─ Text2
          └─ Text3
        └─ PanelTrialRole3
          └─ Bg
          └─ BgIcon1
          └─ BgIcon2
          └─ Text
        └─ PanelStaminaBar3 (被UiObject引用: PanelStaminaBar3)
          └─ ImgStaminaExpFill3 (被UiObject引用: ImgStaminaExpFill3)
          └─ Image
            └─ Image
          └─ TxtMyStamina3 (被UiObject引用: TxtMyStamina3)
        └─ PanelGuildwarTips3
          └─ PanelGuildwarUP3
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport3
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelColorTableTips3
          └─ PanelGuildwarUP3
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarUP
            └─ RImgGuildwarUP
          └─ PanelGuildwarSupport3
            └─ Bg
              └─ Bg2
            └─ TxtGuildwarSupport 
            └─ RImgGuildwarSupport 
        └─ PanelLoad3 (被UiObject引用: PanelLoad3)
          └─ RImgDi
          └─ TxtLoad3 (被UiObject引用: TxtLoad3)
          └─ TxtFuZai
        └─ PanelDead
          └─ ImgBg
          └─ Text
        └─ PanelEffectPlayBuff
          └─ UiEffectPlayBuff
            └─ ImgBg
            └─ RImgBuff
            └─ PanelLock
              └─ ImgMask
              └─ ImgLock
            └─ Red
              └─ Image2
              └─ Image1
              └─ Animation
                └─ AnimEnable
        └─ ImgLock
          └─ Image
        └─ ImgDisable
          └─ Image
        └─ TeamBlendNode3 (被UiObject引用: TeamBlendNode3)
        └─ PanelChangeMode3 (被UiObject引用: PanelChangeMode3)
          └─ BattleRoleRoomChangeMode
            └─ TxtMode
            └─ TxtModeName
            └─ RImgModeIcon
            └─ Btn
        └─ PanelFormationLeader3 (被UiObject引用: PanelFormationLeader3)
          └─ BattleRoleRoomFormationLeader
            └─ ImgIcon
            └─ TxtLeader
        └─ PanelEnergy3
          └─ TxtEnergy
          └─ BattleRoleRoomEnergy
            └─ ImgEnergy1
            └─ ImgEnergy2
            └─ ImgEnergy3
            └─ ImgIconInfinite
      └─ ImageLine1
      └─ ImageLine2
    └─ PanelNewRoomFightControl
      └─ BtnTishen
        └─ Normal
          └─ ImgNormal
            └─ Triangle
          └─ Text
          └─ Image
        └─ Press
          └─ ImgNormal
            └─ Triangle
          └─ Text
          └─ Image
        └─ Select
        └─ Disable
      └─ Normal
        └─ ImageTitleBg
          └─ Triangle0
          └─ Triangle1
          └─ Triangle2
          └─ Triangle3
        └─ TxtNormalControlName
        └─ Text
        └─ TxtNormalCurFight
        └─ TxtNormalMaxFight
        └─ Image
          └─ Bg
            └─ Bg
            └─ Bg
            └─ Text
          └─ Icon
            └─ Text
        └─ TxtHard
        └─ Text1
          └─ Icon
      └─ Hard
        └─ ImageTitleBg
          └─ Triangle0
          └─ Triangle1
          └─ Triangle2
          └─ Triangle3
        └─ PanelTxt
          └─ TxtHardControlName
          └─ TxtHardMaxFight
        └─ TxtHardCurFight
        └─ Image
          └─ Bg
            └─ Bg
            └─ Bg
            └─ Text
          └─ Icon
            └─ Text
        └─ TxtHard
        └─ Text
          └─ Icon
      └─ Ex
        └─ ImageTitleBg
          └─ Triangle0
          └─ Triangle1
          └─ Triangle2
          └─ Triangle3
        └─ PanelTxt
          └─ TxtExControlName
          └─ TxtExMaxFight
        └─ TxtExCurFight
        └─ Image
          └─ Bg
            └─ Bg
            └─ Bg
            └─ Text
          └─ Icon
            └─ Text
        └─ Text
        └─ Text1
          └─ Icon
    └─ PanelInfo
      └─ PanelTipContainer (被UiObject引用: PanelConditionContent、PanelTipContainer)
        └─ GridTips
          └─ ImageBg
          └─ TxtDesc
      └─ PanelCharacterLimit2 (被UiObject引用: PanelCharacterCareer)
        └─ ImageTitleBg
        └─ TxtRecommend
        └─ PanelCharElement (被UiObject引用: PanelCareerList)
          └─ OccupationIcon
            └─ Normal
              └─ RImgCharElement1
            └─ Disable
              └─ RImgCharElement1
        └─ PanelEffect
          └─ FxUiBattleRoleRoomTishi
            └─ hua
              └─ hua
              └─ liang
      └─ PanelCharacterLimit (被UiObject引用: PanelCharacterLimit)
        └─ ImageTitleBg
        └─ ImgCharacterLimit (被UiObject引用: ImgCharacterLimit)
        └─ TxtCharacterLimit (被UiObject引用: TxtCharacterLimit)
      └─ PanelTipGoContainer (被UiObject引用: PanelTipGoContainer)
      └─ PanelFormationTips (被UiObject引用: PanelFormationTips)
        └─ Image
        └─ TxtFormationTips (被UiObject引用: TxtFormationTips)
      └─ PanelGeneralSkillGroup
        └─ PanelRecommendGeneralSkill
          └─ Bg
            └─ Image (1)
          └─ TxtRecommend
          └─ PanelGeneralSkillBubble
            └─ TxtGeneralSKillName
              └─ Line
            └─ TxtGeneralSKillDesc
          └─ BtnCloseBubble
          └─ ListGeneralSkill
            └─ BtnGeneralSkill
              └─ Normal
                └─ RImgIcon
              └─ Press
                └─ RImgIcon
          └─ PanelEffect
            └─ FxUiBattleRoleRoomTishiBlue
              └─ hua
                └─ hua
                └─ liang
        └─ PaneGeneralSkill
          └─ BtnGeneralSkill
            └─ ImageTitleBg
              └─ Image
              └─ Triangle
            └─ ImgBgRecommendOff
            └─ TxtRecommend
            └─ TxtGenera
            └─ Normal
              └─ SkillIcon
            └─ Press
              └─ SkillIcon
            └─ Select
              └─ SkillIcon
            └─ Disable
              └─ SkillIcon
          └─ BtnGeneralSkillNotactive
            └─ ImageTitleBg
            └─ ImgBgRecommendOff
            └─ TxtRecommend
            └─ TxtGenera
            └─ Normal
              └─ NotActive
                └─ NotActive
            └─ Press
              └─ NotActive
                └─ NotActive
            └─ Select
              └─ NotActive
                └─ NotActive
            └─ Disable
              └─ NotActive
                └─ NotActive
      └─ PanelSkill (被UiObject引用: PanelSkill)
        └─ ImgSkillLine (被UiObject引用: ImgSkillLine)
        └─ PanelRole (被UiObject引用: PanelRole)
          └─ Bg
          └─ RImgCapIcon (被UiObject引用: RImgCapIcon)
        └─ ImgSkillIcon (被UiObject引用: ImgSkillIcon)
        └─ TxtSkillName (被UiObject引用: TxtSkillName)
        └─ TxtSkillDesc (被UiObject引用: TxtSkillDesc)
        └─ PanelBtnLeader (被UiObject引用: PanelBtnLeader)
          └─ BtnLeader (被UiObject引用: BtnLeader)
            └─ Normal
              └─ ImgNormal
              └─ Txt
              └─ Icon
            └─ Press
              └─ ImgNormal
              └─ Txt
              └─ Icon
    └─ PanelUnder
      └─ BtnEnterFight (被UiObject引用: BtnEnterFight)
        └─ Normal
          └─ ImgNormal
          └─ Txt
          └─ PClHandle
          └─ PCTextBg2
            └─ PCText
        └─ Press
          └─ ImgNormal
          └─ Txt
          └─ PClHandle
          └─ PCTextBg2
            └─ PCText
        └─ Select
        └─ Disable
          └─ Image
          └─ Txt
          └─ PClHandle
          └─ PCTextBg2
            └─ PCText
        └─ Red
          └─ Red
            └─ Image2
            └─ Image1
            └─ Animation
              └─ AnimEnable
        └─ Timeline
          └─ Triangle
          └─ Triangle1
          └─ Triangle2
          └─ Triangle3
          └─ Triangle4
      └─ PanelEnterWarn (被UiObject引用: PanelEnterWarn)
        └─ ImgBg
        └─ TxtEnterWarn
      └─ ImgEnterFightOff (被UiObject引用: ImgEnterFightOff)
        └─ Text
      └─ PanelSwitchRole (被UiObject引用: PanelSwitchRole)
        └─ Image
        └─ GridHead
          └─ HeadObject
            └─ ImgIcon
              └─ Effect
            └─ ImgIconKuang
              └─ Effect
        └─ BtnSwitchRole01 (被UiObject引用: BtnSwitchRole、BtnSwitchRole01)
          └─ Normal
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
          └─ Press
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
          └─ Select
          └─ Disable
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
        └─ BtnSwitchRole02 (被UiObject引用: BtnSwitchRole02)
          └─ Normal
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
          └─ Press
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
          └─ Select
          └─ Disable
            └─ ImgNormal
            └─ Txt
            └─ ImgIcon
            └─ Image
    └─ BtnHandbookBuff (被UiObject引用: BtnHandbookBuff)
      └─ Normal
        └─ ImgBlue
        └─ Text
      └─ Press
        └─ ImgBlue
        └─ Text
    └─ BtnBuffDetailClose (被UiObject引用: BtnBuffDetailClose)
    └─ PanelBuffDetail (被UiObject引用: PanelBuffDetail)
      └─ GridBuff
        └─ ImgBg
        └─ TxtName
        └─ TxtNum
    └─ BtnPanelLoad
      └─ Normal
        └─ ImgBlack
        └─ ImgBlue
        └─ RImgIcon
        └─ TxtLv
        └─ TxtZi
        └─ Txt01
          └─ TxtSu01
        └─ Txt02
          └─ TxtSu02
        └─ Txt03
          └─ TxtSu03
        └─ Txt04
          └─ TxtSu04
      └─ Press
        └─ ImgBlack
        └─ ImgBlue
        └─ RImgIcon
        └─ TxtLv
        └─ TxtZi
        └─ Txt01
          └─ TxtSu01
        └─ Txt02
          └─ TxtSu02
        └─ Txt03
          └─ TxtSu03
        └─ Txt04
          └─ TxtSu04
      └─ Red
        └─ Image2
        └─ Image1
        └─ Animation
          └─ AnimEnable
    └─ BtnTemplate (被UiObject引用: BtnTemplate)
      └─ Normal
        └─ ImgBlue
        └─ Text
      └─ Press
        └─ ImgBlue
        └─ Text
    └─ ImgRoleRepace (被UiObject引用: ImgRoleRepace)
    └─ PanelRight
      └─ BtnShowInfoToggle (被UiObject引用: BtnShowInfoToggle)
        └─ Normal
          └─ ImgNormal
          └─ Txt
        └─ Select
          └─ ImgNormal
          └─ Txt
        └─ Disable
          └─ ImgNormal
          └─ Txt
      └─ BtnSupportToggle (被UiObject引用: BtnSupportToggle)
        └─ Normal
          └─ ImgNormal
          └─ Txt
        └─ Select
          └─ ImgNormal
          └─ Txt
        └─ Disable
          └─ ImgNormal
          └─ Txt
      └─ PanelInfo (被UiObject引用: PanelFirstInfo)
        └─ PanelTeamLeader (被UiObject引用: PanelTeamLeader)
          └─ Text
          └─ Bg
          └─ PanelTabCaptain (被UiObject引用: PanelTabCaptain)
            └─ BtnBlue (被UiObject引用: BtnBlue)
              └─ Normal
                └─ ImgNormal
                └─ Txt
              └─ Press
                └─ ImgNormal
                └─ Txt
              └─ Select
                └─ ImgNormal
                └─ Kuang
                └─ Txt
            └─ BtnRed (被UiObject引用: BtnRed)
              └─ Normal
                └─ ImgNormal
                └─ Txt
              └─ Press
                └─ ImgNormal
                └─ Txt
              └─ Select
                └─ ImgNormal
                └─ Kuang
                └─ Txt
            └─ BtnYellow (被UiObject引用: BtnYellow)
              └─ Normal
                └─ ImgNormal
                └─ Txt
              └─ Press
                └─ ImgNormal
                └─ Txt
              └─ Select
                └─ ImgNormal
                └─ Kuang
                └─ Txt
    └─ PanelExtraUiInfo (被UiObject引用: PanelExtraUiInfo)
    └─ BtnLink
      └─ Normal
        └─ ImgBg
      └─ Press
        └─ ImgBg
      └─ GridSkill1
        └─ ImgBg
        └─ RImgSkill
        └─ Img
      └─ GridSkill2
        └─ ImgBg
        └─ RImgSkill
        └─ Img
      └─ GridSkill3
        └─ ImgBg
        └─ RImgSkill
      └─ TxtName
    └─ BtnGarrisonBuff (被UiObject引用: BtnGarrisonBuff)
      └─ Normal
        └─ ImgBlue
        └─ Text
      └─ Press
        └─ ImgBlue
        └─ Text
    └─ BtnAuto (被UiObject引用: BtnAuto)
      └─ Normal
        └─ ImgBlue
        └─ Text
      └─ Press
        └─ ImgBlue
        └─ Text
    └─ BtnAnimationSet (被UiObject引用: BtnAnimationSet)
      └─ Normal
        └─ ImgNormal
        └─ Txt
      └─ Press
        └─ ImgNormal
        └─ Txt
      └─ Select
      └─ Disable
    └─ DARK
  └─ PanelTip (被UiObject引用: PanelTip)
    └─ Bg
    └─ B1
    └─ TxtTips1 (被UiObject引用: TxtTips1)
    └─ TxtTips2 (被UiObject引用: TxtTips2)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `TxtFight2` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelCharacterInfo2/CharacterInfo2/TxtFight2` |
| `TxtFight3` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelCharacterInfo3/CharacterInfo3/TxtFight3` |
| `CharacterInfo1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelCharacterInfo1/CharacterInfo1` |
| `CharacterInfo2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelCharacterInfo2/CharacterInfo2` |
| `CharacterInfo3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelCharacterInfo3/CharacterInfo3` |
| `BtnSupportToggle` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelRight/BtnSupportToggle` |
| `PanelTip` | RectTransform | `SafeAreaContentPane/PanelTip` |
| `TxtTips1` | Text | `SafeAreaContentPane/PanelTip/TxtTips1` |
| `TxtTips2` | Text | `SafeAreaContentPane/PanelTip/TxtTips2` |
| `BtnBack` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelButtonTop/BtnBack` |
| `BtnMainUi` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelButtonTop/BtnMainUi` |
| `TxtChapterName` | Text | `SafeAreaContentPane/PanelRoom/PanelTop/PanelStageInfo/TxtChapterName` |
| `TxtStageName` | Text | `SafeAreaContentPane/PanelRoom/PanelTop/PanelStageInfo/TxtChapterName/TxtStageName` |
| `BtnTeamPrefab` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelTop/BtnTeamPrefab` |
| `BtnChar1` | Button | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1` |
| `ImgAdd1` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/ImgAdd1` |
| `BtnChar2` | Button | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2` |
| `ImgAdd2` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/ImgAdd2` |
| `BtnChar3` | Button | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3` |
| `ImgAdd3` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/ImgAdd3` |
| `PanelConditionContent` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelTipContainer` |
| `BtnEnterFight` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelUnder/BtnEnterFight` |
| `PanelSkill` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill` |
| `ImgSkillIcon` | Image | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/ImgSkillIcon` |
| `TxtSkillName` | Text | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/TxtSkillName` |
| `TxtSkillDesc` | XUiRichTextCustomRender | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/TxtSkillDesc` |
| `ImgEnterFightOff` | Image | `SafeAreaContentPane/PanelRoom/PanelUnder/ImgEnterFightOff` |
| `ImgRoleRepace` | Image | `SafeAreaContentPane/PanelRoom/ImgRoleRepace` |
| `BtnRed` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo/PanelTeamLeader/PanelTabCaptain/BtnRed` |
| `BtnYellow` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo/PanelTeamLeader/PanelTabCaptain/BtnYellow` |
| `BtnBlue` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo/PanelTeamLeader/PanelTabCaptain/BtnBlue` |
| `PanelTabCaptain` | XUiButtonGroup | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo/PanelTeamLeader/PanelTabCaptain` |
| `PanelTeamLeader` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo/PanelTeamLeader` |
| `PanelSwitchRole` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelUnder/PanelSwitchRole` |
| `BtnSwitchRole` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelUnder/PanelSwitchRole/BtnSwitchRole01` |
| `BtnSwitchRole01` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelUnder/PanelSwitchRole/BtnSwitchRole01` |
| `BtnSwitchRole02` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelUnder/PanelSwitchRole/BtnSwitchRole02` |
| `PanelCharacterLimit` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit` |
| `ImgCharacterLimit` | Image | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit/ImgCharacterLimit` |
| `TxtCharacterLimit` | Text | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit/TxtCharacterLimit` |
| `PanelFirstRole1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelFirstRole1` |
| `PanelFirstRole2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelFirstRole2` |
| `PanelFirstRole3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelFirstRole3` |
| `PanelBtnLeader` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/PanelBtnLeader` |
| `BtnLeader` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/PanelBtnLeader/BtnLeader` |
| `PanelRole` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/PanelRole` |
| `RImgCapIcon` | RawImage | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/PanelRole/RImgCapIcon` |
| `CharacterPets2` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/CharacterPets2` |
| `CharacterPets1` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/CharacterPets1` |
| `CharacterPets3` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/CharacterPets3` |
| `PanelExtraUiInfo` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelExtraUiInfo` |
| `BtnShowInfoToggle` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelRight/BtnShowInfoToggle` |
| `TxtFight1` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelCharacterInfo1/CharacterInfo1/TxtFight1` |
| `ImgSkillLine` | Image | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelSkill/ImgSkillLine` |
| `DarkBottom` | RawImage | `SafeAreaContentPane/PanelRoom/DarkBottom` |
| `PanelTipContainer` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelTipContainer` |
| `GridTips` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelTipContainer/GridTips` |
| `PanelFirstInfo` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelRight/PanelInfo` |
| `PanelNewRoomFightControl` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelNewRoomFightControl` |
| `PanelStaminaBar2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelStaminaBar2` |
| `PanelStaminaBar1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelStaminaBar1` |
| `PanelStaminaBar3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelStaminaBar3` |
| `ImgStaminaExpFill2` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelStaminaBar2/ImgStaminaExpFill2` |
| `TxtMyStamina2` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelStaminaBar2/TxtMyStamina2` |
| `ImgStaminaExpFill1` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelStaminaBar1/ImgStaminaExpFill1` |
| `TxtMyStamina1` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelStaminaBar1/TxtMyStamina1` |
| `ImgStaminaExpFill3` | Image | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelStaminaBar3/ImgStaminaExpFill3` |
| `TxtMyStamina3` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelStaminaBar3/TxtMyStamina3` |
| `PanelCharacterCareer` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit2` |
| `PanelCareerList` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit2/PanelCharElement` |
| `GridCareer` | UiObject | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelCharacterLimit2/PanelCharElement/OccupationIcon` |
| `PanelTipGoContainer` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelTipGoContainer` |
| `PanelGuildwarTips2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelGuildwarTips2` |
| `PanelGuildwarTips1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelGuildwarTips1` |
| `PanelGuildwarTips3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelGuildwarTips3` |
| `PanelAbility1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelAbility1` |
| `PanelAbility2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelAbility2` |
| `PanelAbility3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelAbility3` |
| `TxtAbility1` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelAbility1/TxtAbility1` |
| `TxtAbility2` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelAbility2/TxtAbility2` |
| `TxtAbility3` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelAbility3/TxtAbility3` |
| `RImgArms1` | RawImage | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelAbility1/RImgArms1` |
| `RImgArms2` | RawImage | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelAbility2/RImgArms2` |
| `RImgArms3` | RawImage | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelAbility3/RImgArms3` |
| `TxtAbilityDesc1` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelAbility1/TxtAbilityDesc1` |
| `TxtAbilityDesc2` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelAbility2/TxtAbilityDesc2` |
| `TxtAbilityDesc3` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelAbility3/TxtAbilityDesc3` |
| `TxtLoad2` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelLoad2/TxtLoad2` |
| `TxtLoad1` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelLoad1/TxtLoad1` |
| `TxtLoad3` | Text | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelLoad3/TxtLoad3` |
| `BtnPanelLoad` | RectTransform | `SafeAreaContentPane/PanelRoom/BtnPanelLoad` |
| `PanelLoad1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelLoad1` |
| `PanelLoad2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelLoad2` |
| `PanelLoad3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelLoad3` |
| `PanelColorTableTips1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelColorTableTips1` |
| `PanelGuildwarUP1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelColorTableTips1/PanelGuildwarUP1` |
| `PanelGuildwarSupport1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelColorTableTips1/PanelGuildwarSupport1` |
| `PanelColorTableTips2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelColorTableTips2` |
| `PanelGuildwarUP2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelColorTableTips2/PanelGuildwarUP2` |
| `PanelGuildwarSupport2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelColorTableTips2/PanelGuildwarSupport2` |
| `PanelColorTableTips3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelColorTableTips3` |
| `PanelGuildwarUP3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelColorTableTips3/PanelGuildwarUP3` |
| `PanelGuildwarSupport3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelColorTableTips3/PanelGuildwarSupport3` |
| `BtnHandbookBuff` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnHandbookBuff` |
| `PanelBuffDetail` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelBuffDetail` |
| `GridBuff` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelBuffDetail/GridBuff` |
| `BtnTemplate` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnTemplate` |
| `BtnBuffDetailClose` | RectTransform | `SafeAreaContentPane/PanelRoom/BtnBuffDetailClose` |
| `PanelRecommendGeneralSkill` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelGeneralSkillGroup/PanelRecommendGeneralSkill` |
| `BtnLink` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnLink` |
| `PaneGeneralSkill` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelGeneralSkillGroup/PaneGeneralSkill` |
| `PanelEffectPlayBuff2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelEffectPlayBuff` |
| `PanelEffectPlayBuff1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelEffectPlayBuff` |
| `PanelEffectPlayBuff3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelEffectPlayBuff` |
| `BtnGarrisonBuff` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnGarrisonBuff` |
| `BtnAuto` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnAuto` |
| `BtnAnimationSet` | XUiButton | `SafeAreaContentPane/PanelRoom/BtnAnimationSet` |
| `TeamBlendNode2` | XUiStateControl | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/TeamBlendNode2` |
| `TeamBlendNode1` | XUiStateControl | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/TeamBlendNode1` |
| `TeamBlendNode3` | XUiStateControl | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/TeamBlendNode3` |
| `PanelChangeMode1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelChangeMode1` |
| `PanelChangeMode2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelChangeMode2` |
| `PanelChangeMode3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelChangeMode3` |
| `PanelFormationLeader1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelFormationLeader1` |
| `PanelFormationLeader2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelFormationLeader2` |
| `PanelFormationLeader3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelFormationLeader3` |
| `PanelFormationTips` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelFormationTips` |
| `TxtFormationTips` | Text | `SafeAreaContentPane/PanelRoom/PanelInfo/PanelFormationTips/TxtFormationTips` |
| `PanelTraitTips` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTraitGroup/PanelTraitTips` |
| `PanelEnterWarn` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelUnder/PanelEnterWarn` |
| `PanelTraitGroup` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTraitGroup` |
| `PanelEnergy1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelEnergy1` |
| `PanelEnergy2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelEnergy2` |
| `PanelEnergy3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelEnergy3` |
| `BtnType1` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelCharacterInfo1/BtnType1` |
| `PanelElementGeneralSkill1` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelCharacterInfo1/PanelElementGeneralSkill1` |
| `BtnType2` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelCharacterInfo2/BtnType2` |
| `PanelElementGeneralSkill2` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelCharacterInfo2/PanelElementGeneralSkill2` |
| `BtnType3` | XUiButton | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelCharacterInfo3/BtnType3` |
| `PanelElementGeneralSkill3` | UiObject | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelCharacterInfo3/PanelElementGeneralSkill3` |
| `PanelCharacterInfo1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelCharacterInfo1` |
| `PanelCharacterInfo2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelCharacterInfo2` |
| `PanelCharacterInfo3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelCharacterInfo3` |
| `PanelTrialRole2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelTrialRole2` |
| `PanelTrialRole1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelTrialRole1` |
| `PanelTrialRole3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelTrialRole3` |
| `PanelTrialRoleInfo2` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar2/PanelTrialRoleInfo2` |
| `PanelTrialRoleInfo1` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar1/PanelTrialRoleInfo1` |
| `PanelTrialRoleInfo3` | RectTransform | `SafeAreaContentPane/PanelRoom/PanelTeam/BtnChar3/PanelTrialRoleInfo3` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `CharacterPets2` | `CharacterPets2` |
| `CharacterPets1` | `CharacterPets2` |
| `CharacterPets3` | `CharacterPets2` |
| `GridTips` | `GridTips` |
| `PanelNewRoomFightControl` | `PanelNewRoomFightControl` |
| `GridCareer` | `OccupationIcon` |
| `PanelGuildwarTips2` | `PanelGuildwarTips2` |
| `PanelGuildwarTips1` | `PanelGuildwarTips2` |
| `PanelGuildwarTips3` | `PanelGuildwarTips2` |
| `BtnPanelLoad` | `BtnPanelLoad` |
| `PanelColorTableTips1` | `PanelGuildwarTips2` |
| `PanelColorTableTips2` | `PanelGuildwarTips2` |
| `PanelColorTableTips3` | `PanelGuildwarTips2` |
| `GridBuff` | `GridBuff` |
| `PanelRecommendGeneralSkill` | `PanelRecommendGeneralSkill` |
| `BtnLink` | `BtnLink` |
| `PaneGeneralSkill` | `PaneGeneralSkill` |
| `PanelEffectPlayBuff2` | `PanelEffectPlayBuff` |
| `PanelEffectPlayBuff1` | `PanelEffectPlayBuff` |
| `PanelEffectPlayBuff3` | `PanelEffectPlayBuff` |
| `PanelTraitTips` | `PanelTraitTips` |
| `PanelEnergy1` | `PanelEnergy2` |
| `PanelEnergy2` | `PanelEnergy2` |
| `PanelEnergy3` | `PanelEnergy2` |
| `BtnType1` | `BtnType2` |
| `PanelElementGeneralSkill1` | `PanelElementGeneralSkill2` |
| `BtnType2` | `BtnType2` |
| `PanelElementGeneralSkill2` | `PanelElementGeneralSkill2` |
| `BtnType3` | `BtnType2` |
| `PanelElementGeneralSkill3` | `PanelElementGeneralSkill2` |
| `PanelTrialRole2` | `PanelTrialRole2` |
| `PanelTrialRole1` | `PanelTrialRole2` |
| `PanelTrialRole3` | `PanelTrialRole2` |
| `PanelTrialRoleInfo2` | `PanelTrialRoleInfo2` |
| `PanelTrialRoleInfo1` | `PanelTrialRoleInfo2` |
| `PanelTrialRoleInfo3` | `PanelTrialRoleInfo2` |
]]
-- ======== UI INFO END ========
