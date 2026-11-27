---@class (partial) XCommanderAgency : XAgency
---@field private _Model XCommanderModel
local XCommanderAgency = XClass(XAgency, "XCommanderAgency", true)

XClassPartialRequire("XModule/XCommander/Config/XCommanderAgencyConfig", "XCommanderAgency")

function XCommanderAgency:OnInit()
    self:InitConfig()
end

function XCommanderAgency:InitShieldController()
    XMVCA.XBigWorldFunction:RegisterFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.CommanderTraining, self,
        self.OnShieldControl)
end

function XCommanderAgency:RemoveShieldController()
    XMVCA.XBigWorldFunction:RemoveFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.CommanderTraining, self,
        self.OnShieldControl)
end

---@param controlData XBWFunctionControlData
function XCommanderAgency:OnShieldControl(controlData)
    local isShielded = controlData and controlData:GetArgByIndex(1)

    if type(isShielded) ~= "boolean" then
        return
    end

    self._Model:SetCommanderTrainingShielded(isShielded)
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CONTROL)
end

function XCommanderAgency:IsCommanderTrainingShielded()
    return self._Model:GetCommanderTrainingShielded()
end

function XCommanderAgency:InitRpc()
    -- 实现服务器事件注册
    self:AddRpc("NotifyCommanderLevelUpdate", Handler(self, self.OnNotifyCommanderLevelUpdate))
    self:AddRpc("NotifyCommanderSkillUnlocked", Handler(self, self.OnNotifyCommanderSkillUnlocked))
end

function XCommanderAgency:InitEvent()
    -- 实现跨Agency事件注册
    -- self:AddAgencyEvent()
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

-- endregion

-- region 服务器通知

---@param data NotifyCommanderLevelUpdate 等级/经验变化
function XCommanderAgency:OnNotifyCommanderLevelUpdate(data)
    local tipData = self:_CreateLevelTipData(data)

    self._Model:UpdateCommanderLevelData(data)
    self:_UpdateLevelTipData(tipData, data)
    self:_PlayLevelTips(tipData, data.BaseLevelUp == true)
    XEventManager.DispatchEvent(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, data)
end

---仅在主线功能已开启且已有全量数据时记录单次通知表现，登录初始化不弹窗。
---@return table|nil
function XCommanderAgency:_CreateLevelTipData(data)
    local isMainLine = XMVCA.XBigWorldGamePlay:IsInGame() == ModuleId.XMainLineBW
    local isCurrentVersion = data.VersionId == self._Model:GetCurVersionId()
    local isOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderSystem)

    if not self._Model:IsDataValid() or not isMainLine or not isCurrentVersion or not isOpen then
        return nil
    end

    local oldPeakData = self._Model:GetPeakData(data.VersionId)
    local skillIds = {}

    if not XTool.IsTableEmpty(data.AutoUnlockedSkills) then
        for _, skillId in ipairs(data.AutoUnlockedSkills) do
            if not self._Model:IsSkillUnlocked(skillId) then
                table.insert(skillIds, skillId)
            end
        end
        table.sort(skillIds)
    end

    return {
        VersionId = data.VersionId,
        OldBaseLevel = self._Model:GetBaseLevel(),
        OldBaseExp = self._Model:GetBaseExp(),
        OldPeakLevel = oldPeakData and oldPeakData.PeakLevel or 0,
        OldPeakExp = oldPeakData and oldPeakData.PeakExp or 0,
        OldTotalPoints = oldPeakData and oldPeakData.TotalPoints or 0,
        SkillIds = skillIds,
    }
end

---更新单次通知的新值，旧值保留通知前的快照。
function XCommanderAgency:_UpdateLevelTipData(tipData, data)
    if not tipData then
        return
    end

    local newPeakData = self._Model:GetPeakData(data.VersionId)

    tipData.NewBaseLevel = data.BaseLevel
    tipData.NewBaseExp = data.BaseExp
    tipData.NewPeakLevel = newPeakData and newPeakData.PeakLevel or 0
    tipData.NewPeakExp = newPeakData and newPeakData.PeakExp or 0
    tipData.NewTotalPoints = newPeakData and newPeakData.TotalPoints or 0
end

---通知到达后立即入队播放，连续通知按到达顺序依次展示。
function XCommanderAgency:_PlayLevelTips(tipData, isBaseLevelUp)
    if not tipData then
        return
    end

    local peakExpDelta = tipData.NewPeakExp - tipData.OldPeakExp
    local hasEnhanceTip = peakExpDelta > 0 or tipData.NewPeakLevel ~= tipData.OldPeakLevel

    if isBaseLevelUp then
        XTipManager.Add(function()
            XLuaUiManager.Open("UiHaru2CommanderLevelUp", tipData)
        end)
    end

    if hasEnhanceTip then
        XTipManager.Add(function()
            XLuaUiManager.Open("UiHaru2CommanderEnhanceTip", tipData)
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
function XCommanderAgency:OpenCultivateMainUi()
    if self:IsCommanderTrainingShielded() then
        return
    end

    self:RequestCommanderData(function()
        if self:IsCommanderTrainingShielded() then
            return
        end

        XLuaUiManager.Open("UiHaru2CommanderCultureMain")
    end)
end

return XCommanderAgency
