---@class (partial) XCommanderAgency : XAgency
---@field private _Model XCommanderModel
local XCommanderAgency = XClass(XAgency, "XCommanderAgency", true)

XClassPartialRequire("XModule/XCommander/Config/XCommanderAgencyConfig", "XCommanderAgency")

function XCommanderAgency:OnInit()
    self:InitConfig()
    self._IsDramaPlaying = false
    self._IsExitingFight = false
    self._UiAwakeHandler = Handler(self, self.OnUiAwake)
    self._UiDestroyHandler = Handler(self, self.OnUiDestroy)
end

function XCommanderAgency:InitShieldController()
    self._PendingLevelTips = nil
    self._IsDramaPlaying = false
    self._IsExitingFight = false
    XMVCA.XBigWorldFunction:RegisterFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.CommanderTraining, self,
        self.OnShieldControl)
end

function XCommanderAgency:RemoveShieldController()
    XMVCA.XBigWorldFunction:RemoveFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.CommanderTraining, self,
        self.OnShieldControl)

    self._IsExitingFight = true
    self._PendingLevelTips = nil
    self._Model:SetCommanderTrainingShielded(false)
    self:CloseLevelTips()
end

---@param controlData XBWFunctionControlData
function XCommanderAgency:OnShieldControl(controlData)
    local isShielded = controlData and controlData:GetArgByIndex(1)

    if type(isShielded) ~= "boolean" then
        return
    end

    self._Model:SetCommanderTrainingShielded(isShielded)

    if not isShielded then
        self:_FlushLevelTips()
    end

    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CONTROL)
end

function XCommanderAgency:IsCommanderTrainingShielded()
    return self._Model:GetCommanderTrainingShielded()
end

---剧情或退出战斗时强制销毁经验提示；OnDestroy推进队列时会再次被当前屏蔽状态拦截。
function XCommanderAgency:CloseLevelTips()
    XLuaUiManager.Remove("UiHaru2CommanderLevelUp")
    XLuaUiManager.Remove("UiHaru2CommanderEnhanceTip")
end

function XCommanderAgency:OnMovieBegin()
    self._IsDramaPlaying = true
    self._PendingLevelTips = nil
    self:CloseLevelTips()
end

function XCommanderAgency:OnMovieEnd()
    self._IsDramaPlaying = false
end

function XCommanderAgency:_IsDramaUiArgs(args)
    if not args or args.Length <= 0 then
        return false
    end

    local ui = args[0]
    return ui and ui.UiData and ui.UiData.UiName == "UiDrama" or false
end

function XCommanderAgency:OnUiAwake(_, args)
    if self:_IsDramaUiArgs(args) then
        self:OnMovieBegin()
    end
end

function XCommanderAgency:OnUiDestroy(_, args)
    if self:_IsDramaUiArgs(args) then
        self:OnMovieEnd()
    end
end

function XCommanderAgency:InitRpc()
    -- 实现服务器事件注册
    self:AddRpc("NotifyCommanderLevelUpdate", Handler(self, self.OnNotifyCommanderLevelUpdate))
    self:AddRpc("NotifyCommanderSkillUnlocked", Handler(self, self.OnNotifyCommanderSkillUnlocked))
end

function XCommanderAgency:InitEvent()
    XEventManager.AddEventListener(XEventId.EVENT_MOVIE_BEGIN, self.OnMovieBegin, self)
    XEventManager.AddEventListener(XEventId.EVENT_MOVIE_END, self.OnMovieEnd, self)
    CS.XGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_UI_AWAKE, self._UiAwakeHandler)
    CS.XGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_UI_DESTROY, self._UiDestroyHandler)
end

function XCommanderAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_MOVIE_BEGIN, self.OnMovieBegin, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MOVIE_END, self.OnMovieEnd, self)
    CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_UI_AWAKE, self._UiAwakeHandler)
    CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_UI_DESTROY, self._UiDestroyHandler)
end

-- region 数据读取

---读取基础等级和当前版本累计强化点，缓存未加载时返回0。
---@return number baseLevel 当前基础等级
---@return number totalPoints 当前版本累计获得的强化点
function XCommanderAgency:GetCultivateInfo()
    local baseLevel = self._Model:GetBaseLevel()
    local versionId = self._Model:GetCurVersionId()
    local peakData = self._Model:GetPeakData(versionId)
    local totalPoints = peakData and peakData.TotalPoints or 0
    return baseLevel, totalPoints
end

---@return boolean 是否存在需要手动解锁的加成技；自动解锁流程下始终为false
function XCommanderAgency:HasUnlockableBonusSkill()
    return false
end

---@return boolean 当前版本是否存在未使用的巅峰点
function XCommanderAgency:HasRemainPeakPoints()
    local versionId = self._Model:GetCurVersionId()
    local peakData = self._Model:GetPeakData(versionId)
    local totalPoints = peakData and peakData.TotalPoints or 0
    local usedPoints = peakData and peakData.UsedPoints or 0

    return totalPoints > usedPoints
end

-- endregion

-- region 服务器通知

---@param data NotifyCommanderLevelUpdate 等级/经验变化
function XCommanderAgency:OnNotifyCommanderLevelUpdate(data)
    local oldData = self:_GetOldLevelData(data)

    self._Model:UpdateCommanderLevelData(data)

    if self:IsCommanderTrainingShielded() or not self:_IsMainLineHudShow() or self:_IsInCombat() then
        self:_AccumulateLevelTips(oldData, data)
    else
        self:_PlayLevelTips(oldData, data)
    end

    XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, data)
end

---仅在主线关卡内、功能已开启且已有全量数据时记录通知前旧数据，登录初始化不弹窗。
---@return table|nil
function XCommanderAgency:_GetOldLevelData(data)
    local isMainLine = XMVCA.XBigWorldGamePlay:IsInGame() == ModuleId.XMainLineBW
    local isCurrentVersion = data.VersionId == self._Model:GetCurVersionId()
    local isOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderSystem)

    if not self._Model:IsDataValid() or not isMainLine or not isCurrentVersion or not isOpen then
        return nil
    end

    return {
        BaseLevel = self._Model:GetBaseLevel(),
        BaseExp = self._Model:GetBaseExp(),
        PeakData = self._Model:GetPeakData(data.VersionId),
    }
end

---战斗内累计通知：保留首条旧值，持续更新最新值并合并解锁技能。
function XCommanderAgency:_AccumulateLevelTips(oldData, data)
    if not oldData then
        return
    end

    if not self._PendingLevelTips then
        self._PendingLevelTips = {
            OldData = oldData,
            SkillIds = {},
            SkillSet = {},
        }
    end

    local pending = self._PendingLevelTips
    pending.NewData = data
    pending.BaseLevelUp = pending.BaseLevelUp or data.BaseLevelUp

    if not XTool.IsTableEmpty(data.AutoUnlockedSkills) then
        for _, skillId in ipairs(data.AutoUnlockedSkills) do
            if not pending.SkillSet[skillId] then
                pending.SkillSet[skillId] = true
                table.insert(pending.SkillIds, skillId)
            end
        end
    end
end

---主线HUD显示或脱离战斗状态时尝试结算累计提示。
function XCommanderAgency:FlushLevelTips()
    self:_FlushLevelTips()
end

---完整门禁通过后统一结算；门禁未通过时继续保留，剧情打开时直接丢弃本次累计提示。
function XCommanderAgency:_FlushLevelTips()
    local pending = self._PendingLevelTips

    if not pending or not pending.NewData or not self:_CanOpenLevelTip() then
        return
    end

    self._PendingLevelTips = nil
    local data = {}

    for key, value in pairs(pending.NewData) do
        data[key] = value
    end

    data.BaseLevelUp = pending.BaseLevelUp
    data.AutoUnlockedSkills = pending.SkillIds
    table.sort(data.AutoUnlockedSkills)
    self:_PlayLevelTips(pending.OldData, data)
end

function XCommanderAgency:_IsDramaOpening()
    return self._IsDramaPlaying or XLuaUiManager.IsUiShow("UiDrama") or XLuaUiManager.IsUiPushing("UiDrama")
end

function XCommanderAgency:_IsMainLineHudShow()
    return XMVCA.XBigWorldGamePlay:IsInGame() == ModuleId.XMainLineBW
            and XLuaUiManager.IsUiShow("UiMainLineBWHud")
end

function XCommanderAgency:_IsInCombat()
    local gameAgency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    return gameAgency and gameAgency.IsInCombat and gameAgency:IsInCombat() or false
end

function XCommanderAgency:_CanOpenLevelTip()
    return self:_IsMainLineHudShow() and not self._IsExitingFight and not self:_IsDramaOpening()
            and not self:_IsInCombat() and not XMVCA.XBigWorldUI:IsFightBigWorldReviveUiShow()
end

---HUD就绪的非屏蔽通知立即入队，累计通知在HUD恢复显示后入队。
function XCommanderAgency:_PlayLevelTips(oldData, data)
    if not oldData or not self:_CanOpenLevelTip() then
        return
    end

    local oldPeakData = oldData.PeakData
    local newPeakData = data.PeakData
    local oldPeakLevel = oldPeakData and oldPeakData.PeakLevel or 0
    local oldPeakExp = oldPeakData and oldPeakData.PeakExp or 0
    local hasLevelTip = data.BaseLevelUp or data.BaseExp > oldData.BaseExp
    local hasEnhanceTip = newPeakData ~= nil
            and (newPeakData.PeakExp > oldPeakExp or newPeakData.PeakLevel ~= oldPeakLevel)

    if hasLevelTip then
        XTipManager.Add(function()
            if not self:_CanOpenLevelTip() then
                XTipManager.Execute()
                return
            end

            XLuaUiManager.Open("UiHaru2CommanderLevelUp", oldData, data)
        end)
    end

    if hasEnhanceTip then
        XTipManager.Add(function()
            if not self:_CanOpenLevelTip() then
                XTipManager.Execute()
                return
            end

            XLuaUiManager.Open("UiHaru2CommanderEnhanceTip", oldData, data)
        end)
    end
end

---@param data NotifyCommanderSkillUnlocked 技能解锁通知
function XCommanderAgency:OnNotifyCommanderSkillUnlocked(data)
    self._Model:UpdateCommanderUnlockedSkillsData(data.UnlockedSkills)
    XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, data.SkillId)
end

-- endregion

-- region 请求

---拉取指挥官系统数据
function XCommanderAgency:RequestCommanderData(cb)
    -- 功能开放Mark未同步时不请求，避免服务端返回功能未开启。
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.CommanderSystem, true, true) then
        return
    end

    XNetwork.CallWithAutoHandleErrorCode("CommanderDataRequest", nil, function(res)
        self._Model:UpdateCommanderData(res.CommanderData)
        XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_DATA_UPDATE)

        if cb then
            cb()
        end
    end)
end

---解锁基础等级技能
---@param skillId number 要解锁的技能id(MagicId)
function XCommanderAgency:RequestCommanderUnlockSkill(skillId, cb)
    XNetwork.CallWithAutoHandleErrorCode("CommanderUnlockSkillRequest", {
        SkillId = skillId,
    }, function(res)
        self._Model:UpdateCommanderUnlockedSkillsData(res.UnlockedSkills)
        XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, skillId)

        if cb then
            cb()
        end
    end)
end

---巅峰模块升级（单模块目标等级，服务端按累计消耗一次性扣点）
function XCommanderAgency:RequestCommanderModuleUp(versionId, moduleId, targetLevel, cb)
    XNetwork.CallWithAutoHandleErrorCode("CommanderModuleUpRequest", {
        VersionId = versionId,
        ModuleId = moduleId,
        TargetLevel = targetLevel,
    }, function(res)
        self._Model:UpdateCommanderPeakData(res.PeakData)
        XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_PEAK_UPDATE, versionId)

        if cb then
            cb()
        end
    end)
end

---巅峰加点整份提交（退出界面时一次性提交全量 ModuleLevels）
---@param moduleLevels table<number, number> 全量模块等级 moduleId -> level
function XCommanderAgency:RequestCommanderAllocatePeak(versionId, moduleLevels, cb)
    XMessagePack.MarkAsTable(moduleLevels)
    XNetwork.CallWithAutoHandleErrorCode("CommanderAllocatePeakRequest", {
        VersionId = versionId,
        ModuleLevels = moduleLevels,
    }, function(res)
        self._Model:UpdateCommanderPeakData(res.PeakData)
        XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_PEAK_UPDATE, versionId)

        if cb then
            cb()
        end
    end)
end

---巅峰模块一键重置（退还全部已用点数）
function XCommanderAgency:RequestCommanderModuleReset(versionId, cb)
    XNetwork.CallWithAutoHandleErrorCode("CommanderModuleResetRequest", {
        VersionId = versionId,
    }, function(res)
        self._Model:UpdateCommanderPeakData(res.PeakData)
        XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_PEAK_UPDATE, versionId)

        if cb then
            cb()
        end
    end)
end

-- endregion

---打开指挥官养成主界面（先请求数据，回调里再打开界面）
---@param universeType number|nil Npc属性映射使用的宇宙类型，未传时取当前玩法
function XCommanderAgency:OpenCultivateMainUi(universeType)
    if self:IsCommanderTrainingShielded() then
        return
    end

    -- 在数据请求和UI创建前设置，保证子面板初始化读取Npc属性时已生效
    self._Model:SetNpcUniverseType(universeType)
    self:RequestCommanderData(function()
        if self:IsCommanderTrainingShielded() then
            return
        end

        XLuaUiManager.Open("UiHaru2CommanderCultureMain")
    end)
end

return XCommanderAgency
