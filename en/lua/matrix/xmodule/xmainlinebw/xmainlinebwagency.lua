local XFubenActivityAgency = require("XModule/XBase/XFubenActivityAgency")
local XMainLineBWGamePlayAgency = require("XModule/XMainLineBW/XMainLineBWGamePlayAgency")

---@class XMainLineBWAgency : XFubenActivityAgency
---@field _Model XMainLineBWModel
---@field private _IsAutoEnterNextStage boolean 本次进关是否由通关后的自动下一关触发，进战斗前一次性消费
---@field private _MessageStateRequestMap table<number, XMainLineBWMessageStateRequest> 消息位置对应的在途请求，独立于界面生命周期
---@field EventIds table<string, number> 模块内部状态通知
local XMainLineBWAgency = XClass(XFubenActivityAgency, "XMainLineBWAgency", true)

---@class XMainLineBWMessageStateRequest
---@field DesiredState number 请求期间合并的最高目标状态

local function HandleEnterWorldFailure()
    XMVCA.XBigWorldGamePlay:DoEnterWorldFailure()
end

---按 Quest 与 Objective 配对检查累计记录，相同 Objective 在不同 Quest 下相互独立。
---@param completedTaskIds table<number, number[]> QuestId 对应的已完成 ObjectiveId 列表
---@param questId number 挑战任务所属的 QuestId
---@param objectiveId number 挑战任务目标Id
---@return boolean
local function IsChallengeTaskCompleted(completedTaskIds, questId, objectiveId)
    local completedObjectiveIds = completedTaskIds[questId]
    return completedObjectiveIds ~= nil and table.contains(completedObjectiveIds, objectiveId)
end

--region 生命周期与大世界入口

---初始化模块枚举、章节路由和 Debug 配置校验。
function XMainLineBWAgency:OnInit()
    self._IsAutoEnterNextStage = false
    self._MessageStateRequestMap = {}
    self.EventIds = {
        MessageStateChanged = 1, -- 消息位置阅读状态递增，参数：messagePosId, newState
    }
    self.EnumConst = require("XModule/XMainLineBW/XMainLineBWEnumConst")
    self._BigWorldGamePlayAgency = self:AddSubAgency(XMainLineBWGamePlayAgency)
    self:RegisterFuben(XEnumConst.FuBen.StageType.MainLineBW)
    XMVCA.XFubenEx:RegisterChapterAgency(self)
    self._Model.ConfigModel:RunDebugConfigValidation(self.EnumConst)
end

---获取主线大世界使用的通用玩法承载层。
---@return XMainLineBWGamePlayAgency
function XMainLineBWAgency:GetBigWorldGamePlayAgency()
    return self._BigWorldGamePlayAgency
end

---主线大世界退出战斗时的业务扩展回调。
---由 GamePlayAgency 在结算界面清理后调用。
function XMainLineBWAgency:OnExitBigWorld()
    self._IsAutoEnterNextStage = false
    XLuaUiManager.Remove("UiHaru2MainLineCompleteTips")
end

---登录重置时清理切关提示和请求上下文，使旧会话回包失效。
function XMainLineBWAgency:ResetAll()
    self._MessageStateRequestMap = {}
    self:OnExitBigWorld()
end

---模块释放后不再接受旧请求回包或继续发送排队目标。
function XMainLineBWAgency:OnRelease()
    self._MessageStateRequestMap = {}
end

function XMainLineBWAgency:InitRpc()
    -- 新协议接入后在此注册服务器事件。
end

function XMainLineBWAgency:InitEvent()
    -- 新埋点方案确定前不注册进度上报事件。
end

--endregion

--region 章节与关卡查询

function XMainLineBWAgency:ExGetFunctionNameType()
    return XFunctionManager.FunctionName.MainLine
end

---获取 MainLineBW 对应的副本章节类型。
---@return number
function XMainLineBWAgency:ExGetChapterType()
    return XEnumConst.FuBen.ChapterType.MainLineBW
end

---@param chapterId number
---@return XMainLineBWMain|nil
function XMainLineBWAgency:ExGetChapterViewModelBySubChapterId(chapterId)
    return self._Model:GetMainByChapterId(chapterId)
end

---@param mainId number
---@return boolean
function XMainLineBWAgency:IsMainExit(mainId)
    return self._Model:IsMainConfigured(mainId)
end

---@param mainId number
---@return XMainLineBWMain|nil
function XMainLineBWAgency:GetMain(mainId)
    return self._Model:GetMain(mainId)
end

---获取主章节已完成关卡数与关卡总数。
---@param mainId number 主章节Id
---@return number current
---@return number maximum
function XMainLineBWAgency:GetMainProgress(mainId)
    local main = self:GetMain(mainId)
    if not main then
        XLog.Error("MainLineBW获取主章节进度失败，未找到主章节配置，MainId=" .. tostring(mainId))
        return 0, 0
    end
    return main:GetCurrentAndMaxProgress()
end

---获取章节已完成关卡数与关卡总数（Ignore 关卡不计入总数）。
---@param chapterId number 章节Id
---@return number current
---@return number maximum
function XMainLineBWAgency:GetChapterProgress(chapterId)
    return self._Model.QueryModel:GetChapterProgress(chapterId)
end

---获取主章节当前状态对应的成就图标。
---@param mainId number 主章节Id
---@return string|nil icon
---@return boolean isUnlocked
function XMainLineBWAgency:GetMainAchievementIconWithLockState(mainId)
    local main = self:GetMain(mainId)
    if not main then
        XLog.Error("MainLineBW获取主章节成就图标失败，未找到主章节配置，MainId=" .. tostring(mainId))
        return nil, false
    end

    local isUnlocked = main:IsAchievementUnlock()
    local icon
    if isUnlocked then
        icon = main:GetAchievementIcon()
    else
        icon = main:GetAchievementIconLock()
    end
    if not icon then
        XLog.Error("MainLineBW获取主章节成就图标失败，请检查成就配置，MainId=" .. tostring(mainId))
    end
    return icon, isUnlocked
end

---获取指定故事类型和分组的主章节配置。
---@param storyType number
---@param groupId number
---@return XTableBigWorldMainlineMain[]
function XMainLineBWAgency:GetMainCfgsByStoryTypeGroupId(storyType, groupId)
    return self._Model.ConfigModel:GetMainCfgsByStoryTypeGroupId(storyType, groupId)
end

---获取主章节指定展示位置的章节Id。
---@param mainId number
---@param index number ChapterIds 中的展示顺序
---@return number|nil
function XMainLineBWAgency:GetChapterIdByIndex(mainId, index)
    return self._Model.QueryModel:GetChapterIdByIndex(mainId, index)
end

---@param stageId number
---@return boolean
function XMainLineBWAgency:IsStageExit(stageId)
    return self._Model:IsStageInMainLineBW(stageId)
end

---按详情类型判断超难关，木桩身份和困难模式结算类型不参与此判定。
---@param stageId number 当前实际关卡Id
---@return boolean
function XMainLineBWAgency:IsChallengeStage(stageId)
    local stageConfig = self._Model.ConfigModel:GetStageConfig(stageId)
    return stageConfig ~= nil and stageConfig.StageDetailType == self.EnumConst.STAGE_DETAIL_TYPE.FIGHT_CHALLENGE
end

---查询章节是否为主章节剧情/挑战选项中的挑战章节。
---@param chapterId number 章节Id
---@return boolean
function XMainLineBWAgency:IsChallengeChapter(chapterId)
    return self._Model.ConfigModel:IsChallengeChapter(chapterId)
end

---获取章节所属主线的高难关章节，用于活动中心展示章节高难进度。
---@param chapterId number 章节Id
---@return number challengeChapterId 0 表示该章节所属主线没有高难关
function XMainLineBWAgency:GetChapterChallengeId(chapterId)
    return self._Model.QueryModel:GetChapterChallengeId(chapterId)
end

---按关卡所属章节判断挑战模式身份，不依赖详情界面配置。
---@param stageId number 实际关卡Id
---@return boolean
function XMainLineBWAgency:IsStageInChallengeChapter(stageId)
    local chapterId = self._Model.ConfigModel:GetStageChapterId(stageId)
    return self:IsChallengeChapter(chapterId)
end

---@param stageId number
---@return number
function XMainLineBWAgency:GetStageMainId(stageId)
    return self._Model:GetStageMainId(stageId)
end

---查询指定关卡中一组挑战任务的累计完成状态，缺少完成记录时视为未完成。
---@param stageId number 关卡Id
---@param questId number 挑战任务所属的 QuestId
---@param objectiveId number 挑战任务目标Id
---@return boolean
function XMainLineBWAgency:CheckStageChallengeTaskCompleted(stageId, questId, objectiveId)
    local stageData = XMVCA.XBigWorldGamePlay:GetStageData(stageId)
    local completedTaskIds = stageData and stageData.CompletedChallengeTaskIds or table.empty
    return IsChallengeTaskCompleted(completedTaskIds, questId, objectiveId)
end

---查询指定关卡配置的全部挑战任务是否累计完成，缺配置或空任务时不满足条件。
---@param stageId number 关卡Id
---@return boolean
function XMainLineBWAgency:CheckStageAllChallengeTasksCompleted(stageId)
    local config = self._Model.ConfigModel:GetChallengeRewardConfig(stageId)
    if not config then
        return false
    end

    local questIds = config.ChallengeQuestIds
    local objectiveIds = config.ChallengeQuestObjectiveIds
    local questCount = #questIds
    if questCount ~= #objectiveIds then
        local errorMessage = string.format("MainLineBW挑战任务配置错误，StageId=%s，ChallengeQuestIds与ChallengeQuestObjectiveIds数量不一致", stageId)
        XLog.Error(errorMessage)
        return false
    end
    if questCount == 0 then
        return false
    end

    local stageData = XMVCA.XBigWorldGamePlay:GetStageData(stageId)
    local completedTaskIds = stageData and stageData.CompletedChallengeTaskIds or table.empty
    for index, questId in ipairs(questIds) do
        local objectiveId = objectiveIds[index]
        if not IsChallengeTaskCompleted(completedTaskIds, questId, objectiveId) then
            return false
        end
    end
    return true
end

---@param key string
---@param index number|nil Params下标，默认1
---@param defaultValue any 缺配置时的返回值
---@param noTips boolean|nil 缺配置时是否不报错
---@return any
function XMainLineBWAgency:GetClientConfig(key, index, defaultValue, noTips)
    local config = self._Model.ConfigModel:GetClientConfig(key, noTips)

    if config and config.Params then
        return config.Params[index or 1] or defaultValue
    end

    return defaultValue
end

function XMainLineBWAgency:GetConfig(key, index, defaultValue)
    local config = self._Model.ConfigModel:GetConfig(key)

    if config and config.Values then
        return config.Values[index or 1] or defaultValue
    end

    return defaultValue
end

--endregion

--region 进入关卡与存档

---请求指定主线当前保存的关卡。
---@param mainId number 主线Id，存档协议的ChapterId字段实际使用此值
---@param successCallback fun(savedStageId:number) 查询成功回调，没有存档时savedStageId为0
---@param errorCallback function|nil 请求失败回调
function XMainLineBWAgency:RequestStageSaveInfo(mainId, successCallback, errorCallback)
    if not XTool.IsNumberValid(mainId) then
        local errorMessage = "MainLineBW请求主线关卡存档失败，主线Id无效，MainId=" .. tostring(mainId)
        XLog.Error(errorMessage)
        if errorCallback then
            errorCallback()
        end
        return
    end

    -- 服务端保留ChapterId字段名，存档查询维度为MainId。
    XNetwork.Call("BigWorldMainlineGetStageSaveRequest", { ChapterId = mainId }, function(response)
        if response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
            if errorCallback then
                errorCallback()
            end
            return
        end

        local savedStageId = XTool.IsNumberValid(response.StageId) and response.StageId or 0
        if savedStageId ~= 0 and self._Model.ConfigModel:GetStageMainId(savedStageId) ~= mainId then
            local errorMessage = string.format("MainLineBW关卡存档不属于当前主线，MainId=%s，StageId=%s", mainId, savedStageId)
            XLog.Error(errorMessage)
            if errorCallback then
                errorCallback()
            end
            return
        end

        successCallback(savedStageId)
    end, nil, errorCallback, errorCallback)
end

---普通关与超难关进关前检查主线存档，木桩关优先使用独立入口。
---@param stageId number 关卡Id
---@param successCallback function|nil 成功发起进入世界后的回调
---@param isSkipBeginStory boolean|nil 是否跳过开场剧情
---@param savedStageId number|nil 已查询的主线存档关卡Id，0表示无存档或重开已完成存档处理
---@param chapterId number|nil 章节Id，省略时从主线配置获取
function XMainLineBWAgency:RequestEnterStage(stageId, successCallback, isSkipBeginStory, savedStageId, chapterId)
    self._IsAutoEnterNextStage = false
    if chapterId == nil then
        chapterId = self._Model.ConfigModel:GetStageChapterId(stageId)
    end
    if self._Model.ConfigModel:IsTrainingStage(stageId) then
        self:RequestEnterTrainingStage(chapterId, successCallback)
    elseif self._Model.ConfigModel:HasChapterStageSave(stageId) or self:IsChallengeStage(stageId) then
        self:RequestEnterStageWithSave(stageId, successCallback, isSkipBeginStory, savedStageId, chapterId)
    else
        XMVCA.XBigWorldGamePlay:RequestEnterStage(stageId, successCallback, isSkipBeginStory, chapterId)
    end
end

---主线战斗关进关前处理主线存档，再按实际章节交给通用入口处理DIY与进关。
---@param stageId number 关卡Id
---@param successCallback function|nil 成功发起进入世界后的回调
---@param isSkipBeginStory boolean|nil 是否跳过开场剧情
---@param savedStageId number|nil 已查询的主线存档关卡Id
---@param chapterId number 由主线入口确定的章节Id
function XMainLineBWAgency:RequestEnterStageWithSave(stageId, successCallback, isSkipBeginStory, savedStageId, chapterId)
    self._IsAutoEnterNextStage = false
    local stageConfig = XMVCA.XBigWorldGamePlay:GetStageCfg(stageId)
    if not stageConfig then
        HandleEnterWorldFailure()
        return
    end

    local mainId = self._Model.ConfigModel:GetStageMainId(stageId)
    local enterStage = function(isResumeStage)
        local shouldSkipBeginStory = isSkipBeginStory or isResumeStage
        XMVCA.XBigWorldGamePlay:RequestEnterStage(stageId, successCallback, shouldSkipBeginStory, chapterId)
    end
    self:_PrepareStageSave(mainId, stageId, enterStage, savedStageId)
end

---进入章节独立配置的木桩关，跳过章节存档与开场剧情。
---@param chapterId number 章节Id
---@param successCallback function|nil 成功发起进入世界后的回调
function XMainLineBWAgency:RequestEnterTrainingStage(chapterId, successCallback)
    self._IsAutoEnterNextStage = false
    local chapterConfig = self._Model.ConfigModel:GetChapterConfig(chapterId, true)
    local stageId = chapterConfig and chapterConfig.TrainingStageId or 0
    if not XTool.IsNumberValid(stageId) or self._Model.ConfigModel:GetStageChapterId(stageId) ~= chapterId then
        local errorMessage = "MainLineBW请求木桩关失败，木桩关配置缺失或归属错误，ChapterId=" .. tostring(chapterId)
        XLog.Error(errorMessage)
        HandleEnterWorldFailure()
        return
    end

    XMVCA.XBigWorldGamePlay:RequestEnterStage(stageId, successCallback, true, chapterId)
end

---查询并处理主线存档；仅支持自身存档的关卡可以直接续玩，超难关需确认清除。
---@param mainId number 主线Id
---@param stageId number 目标关卡Id
---@param continueEnter fun(isResumeStage:boolean) 继续进关，续玩存档时跳过开场剧情
---@param savedStageId number|nil 已查询的主线存档关卡Id，nil表示需要查询，0表示没有存档
function XMainLineBWAgency:_PrepareStageSave(mainId, stageId, continueEnter, savedStageId)
    if savedStageId == nil then
        self:RequestStageSaveInfo(mainId, function(queriedStageId)
            self:_PrepareStageSave(mainId, stageId, continueEnter, queriedStageId)
        end, HandleEnterWorldFailure)
        return
    end

    if savedStageId == 0 then
        continueEnter(false)
        return
    end

    local isResumeStage = savedStageId == stageId and not self:IsChallengeStage(stageId) and self._Model.ConfigModel:HasChapterStageSave(stageId)
    if isResumeStage then
        continueEnter(true)
        return
    end

    local enterNewStage = function()
        continueEnter(false)
    end
    local clientConfig = self._Model.ConfigModel:GetClientConfig("StageSaveConfirmTips")
    local savedStageName = self:GetStageDisplayName(savedStageId)
    local dialogContent = XUiHelper.FormatTextEx(clientConfig.Params[1], savedStageName)
    local dialogTitle = XUiHelper.GetText("TipTitle")
    XUiManager.DialogTip(dialogTitle, dialogContent, XUiManager.DialogType.Normal, nil, function()
        self:_RequestDeleteStageSave(mainId, savedStageId, enterNewStage)
    end, {
        closeText = clientConfig.Params[2],
        sureText = clientConfig.Params[3],
    })
end

---自动切换至当前章节的指定关卡；按章节所属MainId查询并删除旧存档。
---@param chapterId number 当前章节Id
---@param targetStageId number 目标关卡Id
function XMainLineBWAgency:RequestAutoEnterStage(chapterId, targetStageId)
    local exitWorldAndEnterStage = function()
        XMVCA.XBigWorldGamePlay:ExitWorld(function()
            -- 退出流程会清理提示，须在退出完成后标记本次自动进关。
            self._IsAutoEnterNextStage = true
            XMVCA.XBigWorldGamePlay:RequestEnterStage(targetStageId, nil, nil, chapterId)
        end, true)
    end

    if not self._Model.ConfigModel:HasChapterStageSave(targetStageId) then
        exitWorldAndEnterStage()
        return
    end

    local mainId = self._Model.ConfigModel:GetChapterMainId(chapterId)
    self:RequestStageSaveInfo(mainId, function(savedStageId)
        if savedStageId ~= 0 then
            self:_RequestDeleteStageSave(mainId, savedStageId, exitWorldAndEnterStage)
        else
            exitWorldAndEnterStage()
        end
    end, HandleEnterWorldFailure)
end

---自动进关时一次性消费进入来源标记，用当前章节最近通关记录显示提示。
function XMainLineBWAgency:ShowPendingCompleteTips()
    if not self._IsAutoEnterNextStage then
        return
    end
    self._IsAutoEnterNextStage = false

    local currentStageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()
    local chapterId = self._Model.ConfigModel:GetStageChapterId(currentStageId)
    local lastPassStageId = self._Model.RuntimeModel:GetLastPassStage(chapterId)
    if lastPassStageId == 0 then
        return
    end

    local mainId = self._Model.ConfigModel:GetChapterMainId(chapterId)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId)
    local stageConfig = self._Model.ConfigModel:GetCommonStageConfig(lastPassStageId)
    local clientConfig = self._Model.ConfigModel:GetClientConfig("StageCompleteTips")
    local title = XUiHelper.FormatTextEx(clientConfig.Params[1], mainConfig.Title, stageConfig.OrderId)
    local showTime = tonumber(clientConfig.Params[2])
    XLuaUiManager.Open("UiHaru2MainLineCompleteTips", title, showTime)
end

---弹窗确认并删除指定关卡所属主线的当前存档。
---@param stageId number 关卡Id
---@param successCallback function|nil 删除成功后的回调
function XMainLineBWAgency:RequestResetStageSave(stageId, successCallback)
    local clientConfig = self._Model.ConfigModel:GetClientConfig("StageSaveResetConfirmTips")
    local stageName = self:GetStageDisplayName(stageId)
    local content = XUiHelper.FormatTextEx(clientConfig.Params[1], stageName)
    local dialogTitle = XUiHelper.GetText("TipTitle")
    XUiManager.DialogTip(dialogTitle, content, XUiManager.DialogType.Normal, nil, function()
        self:RequestDeleteStageSave(stageId, successCallback)
    end, {
        closeText = clientConfig.Params[2],
        sureText = clientConfig.Params[3],
    })
end

---请求删除指定关卡所属主线的当前存档。
---@param stageId number 关卡Id
---@param successCallback function|nil 删除成功后的回调
function XMainLineBWAgency:RequestDeleteStageSave(stageId, successCallback)
    local mainId = self._Model.ConfigModel:GetStageMainId(stageId)
    if mainId == 0 then
        local errorMessage = "MainLineBW删除关卡存档失败，关卡不存在或主线归属缺失，StageId=" .. tostring(stageId)
        XLog.Error(errorMessage)
        HandleEnterWorldFailure()
        return
    end

    self:RequestStageSaveInfo(mainId, function(savedStageId)
        self:_RequestDeleteStageSave(mainId, savedStageId, successCallback)
    end, HandleEnterWorldFailure)
end

---请求删除主线的当前关卡存档，成功后清理实际存档关卡的Pending成就。
---@param mainId number 主线Id，存档协议的ChapterId字段实际使用此值
---@param savedStageId number 已查询的存档关卡Id，0表示没有存档
---@param successCallback function|nil 删除成功后的回调
function XMainLineBWAgency:_RequestDeleteStageSave(mainId, savedStageId, successCallback)
    XNetwork.Call("BigWorldMainlineDeleteStageSaveRequest", { ChapterId = mainId, }, function(response)
        if response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
            HandleEnterWorldFailure()
            return
        end

        if XTool.IsNumberValid(savedStageId) then
            XMVCA.XBigWorldGamePlay:ClearStagePendingCompletedAchievements(savedStageId)
        end
        if successCallback then
            successCallback()
        end
    end, nil, HandleEnterWorldFailure, HandleEnterWorldFailure)
end

--endregion

--region 剧情与界面跳转

---请求完成主线大世界剧情Stage，并在协议成功后记录主线通关信息。
---@param stageId number 关卡Id
---@param successCallback function|nil 完成主线通关记录后的回调
function XMainLineBWAgency:RequestCompleteStoryStage(stageId, successCallback)
    XMVCA.XBigWorldGamePlay:RequestCompleteStoryStage(stageId, function()
        self:RecordStageFinish(stageId)
        if successCallback then
            successCallback()
        end
    end)
end

---记录 MainLineBW Stage 的最近通关与首次通关时间。
---@param stageId number
function XMainLineBWAgency:RecordStageFinish(stageId)
    local stageConfig = self._Model.ConfigModel:GetStageConfig(stageId)
    local chapterId = stageConfig.ChapterId

    self._Model.RuntimeModel:SetLastPassStage(chapterId, stageId)
    self._Model.RuntimeModel:SetFirstPassTime(stageId, XTime.GetServerNowTimestamp())
end

---获取主线大世界关卡展示名称，挑战章节直接使用配置名称。
---@param stageId number
---@return string
function XMainLineBWAgency:GetStageDisplayName(stageId)
    local mainId = self._Model.ConfigModel:GetStageMainId(stageId)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId, true)
    local stageConfig = self._Model.ConfigModel:GetCommonStageConfig(stageId, true)
    if not mainConfig or not stageConfig then
        XLog.Error("MainLineBW获取关卡展示名称失败，关卡配置不完整，StageId=" .. tostring(stageId))
        return ""
    end

    if self:IsStageInChallengeChapter(stageId) then
        return stageConfig.Name
    end

    return string.format("%s %s-%s", stageConfig.Name, mainConfig.Title, stageConfig.OrderId)
end

---获取 Movie 书签显示名称。
---@param stageId number
---@return string
function XMainLineBWAgency:GetMovieBookmarkName(stageId)
    return self:GetStageDisplayName(stageId)
end

---@param stageId number
---@param storyId string
---@return boolean
function XMainLineBWAgency:IsStageBeginStory(stageId, storyId)
    return XMVCA.XBigWorldGamePlay:IsStageBeginStory(stageId, storyId)
end

---处理 MainLineBW 书签剧情播放结束后的关卡恢复。
---@param stageId number
---@param storyId string
function XMainLineBWAgency:OnMovieBookmarkEnd(stageId, storyId)
    -- 仅战前剧情结束后进入关卡；战后或无效剧情结束后直接返回。
    if not self:IsStageBeginStory(stageId, storyId) then
        return
    end

    local stageConfig = self._Model.ConfigModel:GetStageConfig(stageId, true)
    if not stageConfig then
        XLog.Error("MainLineBW处理Movie书签失败，未找到模块关卡配置，StageId=" .. tostring(stageId))
        return
    end

    local stageDetailType = self.EnumConst.STAGE_DETAIL_TYPE
    local detailType = stageConfig.StageDetailType
    if detailType == stageDetailType.MOVIE then
        return
    end
    if detailType == stageDetailType.CG then
        XLog.Error("MainLineBW的CG关卡不应进入Movie书签恢复流程，StageId=" .. tostring(stageId))
        return
    end

    local isFightStage = detailType == stageDetailType.FIGHT_NORMAL
        or detailType == stageDetailType.FIGHT_SPECIAL
        or detailType == stageDetailType.FIGHT_BOSS
        or detailType == stageDetailType.FIGHT_CHALLENGE
    if not isFightStage then
        XLog.Error(string.format("MainLineBW处理Movie书签失败，不支持关卡详情类型%s，StageId=%s", tostring(detailType), tostring(stageId)))
        return
    end

    -- 书签恢复已播放战前剧情，进入关卡时跳过开场剧情。
    self:RequestEnterStage(stageId, nil, true)
end

--- 校验章节界面跳转目标及其配置归属。
---@param mainId number 主章节Id
---@param chapterId number|nil 章节Id
---@param stageId number|nil 关卡Id
---@param isOpenStageDetail boolean 是否打开关卡详情
---@return boolean
function XMainLineBWAgency:_ValidateChapterUiTarget(mainId, chapterId, stageId, isOpenStageDetail)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId, true)
    if not mainConfig then
        XLog.Error("MainLineBW主章节不存在，MainId=" .. tostring(mainId))
        return false
    end
    if not mainConfig.ChapterIds or #mainConfig.ChapterIds == 0 then
        XLog.Error("BigWorldMainlineMain 未配置 ChapterIds，MainId=" .. tostring(mainId))
        return false
    end

    if chapterId then
        local chapterMainId = self._Model.ConfigModel:GetChapterMainId(chapterId)
        if chapterMainId == 0 then
            XLog.Error("MainLineBW章节不存在，ChapterId=" .. tostring(chapterId))
            return false
        end
        if chapterMainId ~= mainId then
            XLog.Error(string.format("MainLineBW章节不属于指定主章节，MainId=%s，ChapterId=%s", mainId, chapterId))
            return false
        end
    end

    if stageId then
        if not chapterId then
            XLog.Error("MainLineBW指定关卡时必须同时指定章节，StageId=" .. tostring(stageId))
            return false
        end

        local stageChapterId = self._Model.ConfigModel:GetStageChapterId(stageId)
        if stageChapterId == 0 then
            XLog.Error("MainLineBW关卡不存在，StageId=" .. tostring(stageId))
            return false
        end
        if stageChapterId ~= chapterId then
            XLog.Error(string.format("MainLineBW关卡不属于指定章节，ChapterId=%s，StageId=%s", chapterId, stageId))
            return false
        end
    end

    if isOpenStageDetail and not stageId then
        XLog.Error("MainLineBW打开关卡详情时必须指定关卡Id，MainId=" .. tostring(mainId))
        return false
    end
    return true
end

---打开MainLineBW章节界面，支持定位指定章节、关卡及关卡详情。
---@param mainId number 主章节Id
---@param chapterId number|nil 章节Id；不传时由界面选择默认章节
---@param stageId number|nil 关卡Id；传入时必须属于指定章节
---@param isOpenStageDetail boolean|nil 是否在定位后打开关卡详情
---@return boolean
function XMainLineBWAgency:OpenChapterUi(mainId, chapterId, stageId, isOpenStageDetail)
    local openStageDetail = isOpenStageDetail == true
    if not self:_ValidateChapterUiTarget(mainId, chapterId, stageId, openStageDetail) then
        return false
    end

    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.MainLine, mainId) then
        return false
    end

    local isUnlocked, tips
    if chapterId then
        isUnlocked, tips = self._Model.QueryModel:IsChapterUnlocked(chapterId)
    else
        isUnlocked, tips = self._Model.QueryModel:IsMainUnlocked(mainId)
    end
    if not isUnlocked then
        if not string.IsNilOrEmpty(tips) then
            XUiManager.TipError(tips)
        end
        return false
    end

    -- 背包数据统一由 UiMainLineBWChapter.OnEnable 全量刷新，此处不再重复请求
    XLuaUiManager.Open("UiMainLineBWChapter", mainId, chapterId, stageId, openStageDetail)

    return true
end

---根据章节Id打开MainLineBW章节界面。
---@param chapterId number 章节Id
---@param stageId number|nil 需要定位的关卡Id
---@param isOpenStageDetail boolean|nil 是否在定位后打开关卡详情
---@return boolean
function XMainLineBWAgency:OpenChapterUiByChapterId(chapterId, stageId, isOpenStageDetail)
    local mainId = self._Model.ConfigModel:GetChapterMainId(chapterId)
    if mainId == 0 then
        XLog.Error("MainLineBW章节不存在，ChapterId=" .. tostring(chapterId))
        return false
    end

    return self:OpenChapterUi(mainId, chapterId, stageId, isOpenStageDetail)
end

---根据关卡Id打开MainLineBW章节界面。
---@param stageId number 关卡Id
---@param isOpenStageDetail boolean|nil 是否在定位后打开关卡详情
---@return boolean
function XMainLineBWAgency:OpenChapterUiByStageId(stageId, isOpenStageDetail)
    local chapterId = self._Model.ConfigModel:GetStageChapterId(stageId)
    if chapterId == 0 then
        XLog.Error("MainLineBW关卡不存在，StageId=" .. tostring(stageId))
        return false
    end

    return self:OpenChapterUiByChapterId(chapterId, stageId, isOpenStageDetail)
end

--endregion

--region 消息阅读状态

---打开交互点 AVG，播放请求受理后即提交完成态。
---@param positionId number 交互点位置标识
---@return boolean accepted 是否已受理播放请求
function XMainLineBWAgency:TryPlayMessageStory(positionId)
    local contentConfig = self._Model.ConfigModel:GetMessageBeginContentConfig(positionId)
    if not contentConfig or contentConfig.Type ~= self.EnumConst.MESSAGE_CONTENT_TYPE.AVG then
        local positionIdText = tostring(positionId)
        XLog.Error("MainLineBW AVG 交互点内容无效，PositionId=" .. positionIdText)
        return false
    end

    local storyId = contentConfig.StoryId or ""
    if not string.find(storyId, "%S") then
        local message = string.format("MainLineBW AVG 交互点缺少 StoryId，PositionId=%s", positionId)
        XLog.Error(message)
        return false
    end

    -- 通用接口可能因已有待启动请求而抛错，详情页需要收到未受理结果才能恢复按钮。
    local callSucceeded, acceptedOrError = pcall(CS.XUiDramaNavigator.Open, storyId)
    if not callSucceeded then
        local message = string.format("MainLineBW AVG 打开失败，PositionId=%s，StoryId=%s：%s", positionId, storyId, acceptedOrError)
        XLog.Error(message)
        return false
    end
    if not acceptedOrError then
        return false
    end

    self:RequestMessageStateUpdate(positionId, self.EnumConst.MESSAGE_STATE.ALL_READ)
    return true
end

---同一位置只允许一个请求在途；期间记下尚未确认的最高目标。
---@param positionId number 消息位置标识
---@param targetState number 目标状态，取自 MESSAGE_STATE.READ 或 MESSAGE_STATE.ALL_READ
function XMainLineBWAgency:RequestMessageStateUpdate(positionId, targetState)
    local messageState = self.EnumConst.MESSAGE_STATE
    if targetState ~= messageState.READ and targetState ~= messageState.ALL_READ then
        local positionIdText = tostring(positionId)
        local stateText = tostring(targetState)
        local errorMessage = "MainLineBW 消息阅读状态无效，PositionId=" .. positionIdText .. ", State=" .. stateText
        XLog.Error(errorMessage)
        return
    end

    local confirmedState = self._Model.MessageModel:GetMessageStateById(positionId)
    if targetState <= confirmedState then
        return
    end

    local request = self._MessageStateRequestMap[positionId]
    if request then
        if targetState > request.DesiredState then
            request.DesiredState = targetState
        end
        return
    end

    request = { DesiredState = targetState }
    self._MessageStateRequestMap[positionId] = request

    local function clearCurrentRequest()
        if self._MessageStateRequestMap[positionId] == request then
            self._MessageStateRequestMap[positionId] = nil
        end
    end

    local payload = { Id = positionId, State = targetState }
    XNetwork.Call("BigWorldMainlineMessageStateUpdateRequest", payload, function(response)
        self:_OnMessageStateUpdateResponse(positionId, targetState, request, response)
    end, nil, clearCurrentRequest, clearCurrentRequest)
end

---只确认已发出的状态，再处理在途期间积累的目标；失败结束本轮请求。
---@param positionId number 消息位置标识
---@param sentState number 本次发出的状态，可能低于排队目标
---@param request XMainLineBWMessageStateRequest 本次发包上下文
---@param response table 服务端回包
function XMainLineBWAgency:_OnMessageStateUpdateResponse(positionId, sentState, request, response)
    if self._MessageStateRequestMap[positionId] ~= request then
        return
    end

    if response.Code ~= XCode.Success then
        self._MessageStateRequestMap[positionId] = nil
        XUiManager.TipCode(response.Code)
        return
    end

    local messageModel = self._Model.MessageModel
    local oldState = messageModel:GetMessageStateById(positionId)
    messageModel:UpdateMessageStateById(positionId, sentState)
    local confirmedState = messageModel:GetMessageStateById(positionId)
    if confirmedState > oldState then
        self:DispatchEvent(self.EventIds.MessageStateChanged, positionId, confirmedState)
    end

    -- 状态事件可能触发新目标或登录重置，通知后重新确认上下文和状态。
    if self._MessageStateRequestMap[positionId] ~= request then
        return
    end

    local desiredState = request.DesiredState
    confirmedState = messageModel:GetMessageStateById(positionId)
    self._MessageStateRequestMap[positionId] = nil
    if desiredState > confirmedState then
        self:RequestMessageStateUpdate(positionId, desiredState)
    end
end

--endregion

--region 副本接口

---@param data table|nil
function XMainLineBWAgency:OnLoginNotify(data)
    self._MessageStateRequestMap = {}
    local loginData = data or table.empty
    self._Model.RuntimeModel:UpdateLoginData(loginData)
    self._Model.MessageModel:UpdateServerData(loginData)
end

---使用登录全量快照同步消息状态，并使旧请求回包失效。
---@param messageStates table<number, number>|nil 消息位置对应的已确认阅读状态
function XMainLineBWAgency:OnLoginMessageState(messageStates)
    self._MessageStateRequestMap = {}
    local loginData = { MessageState = messageStates }
    self._Model.MessageModel:UpdateServerData(loginData)
end

---接收登录下发的主线Main奖励领取数据。
---@param mainDataList BigWorldMainlineMainData[]|nil
function XMainLineBWAgency:OnLoginMainData(mainDataList)
    self._Model.RuntimeModel:ResetMainData(mainDataList)
end

---@param stage XTableBigWorldStage
function XMainLineBWAgency:PreFight(stage, teamId, isAssist, challengeCount)
    local preFight = {
        CardIds = { 0, 0, 0 },
        RobotIds = { 0, 0, 0 },
        StageId = stage.StageId,
        IsHasAssist = isAssist and true or false,
        ChallengeCount = challengeCount or 1,
    }
    -- MainLineBW当前不支持编队与机器人，保留空队伍协议结构。
    return preFight
end

--endregion

return XMainLineBWAgency
