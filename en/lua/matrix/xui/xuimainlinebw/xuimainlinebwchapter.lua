---@class XUiMainLineBWChapterBase : XLuaUi
---@field BtnTask XUiComponent.XUiButton 章节任务按钮
---@field BtnAchievement XUiComponent.XUiButton 主章节成就按钮
---@field BtnTraining XUiComponent.XUiButton 当前章节的木桩关入口
---@field BtnCharacterCulture XUiComponent.XUiButton 角色养成入口
---@field TxtTaskProgress UnityEngine.UI.Text 章节任务完成进度
---@field TaskComplete UnityEngine.Transform 章节任务全部完成节点
---@field PanelModel UnityEngine.Transform 剧情/挑战切换区域
---@field BtnModelStory XUiComponent.XUiButton 剧情章节按钮
---@field BtnModelChallenge XUiComponent.XUiButton 挑战章节按钮
---@field ChapterOptionType number 当前主章节的选项展示类型
---@field ChapterIds number[] 当前主章节包含的章节标识
---@field CurrentChapterId number 当前章节标识
---@field CurrentChapterIndex number 当前章节在 ChapterIds 中的序号
---@field IsChapterSelectorOpen boolean 章节选项是否展开
---@field ChapterContainers UnityEngine.Transform[] 各章节地图使用的容器
---@field ChapterMapUiNodes table<number, XUiMainLineBWPanelChapterMap> 已创建的章节地图节点
---@field ChapterOptionButtons XUiComponent.XUiButton[] 章节选项按钮
---@field ChapterOptionUiObjects UiObject[] 章节选项 UiObject
---@field RewardUiObjects UiObject[] 进度奖励节点
---@field ChapterJumpButtons XUiComponent.XUiButton[] 章节通关后的跳转按钮
local XUiMainLineBWChapterBase = XClass(XLuaUi, "XUiMainLineBWChapterBase", true)

XClassPartialRequire("XUi/XUiMainLineBW/ChapterPartial/XUiMainLineBWChapterProgress", "XUiMainLineBWChapterBase")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterPartial/XUiMainLineBWChapterSelector", "XUiMainLineBWChapterBase")

---@class XUiMainLineBWChapter : XUiMainLineBWChapterBase
---@field private _Control XMainLineBWControl
local XUiMainLineBWChapter = XLuaUiManager.Register(XUiMainLineBWChapterBase, "UiMainLineBWChapter")

local TAB_ANIMATION_NAME = "TabAnim"

function XUiMainLineBWChapter:OnAwake()
    self.TaskComplete = XUiHelper.TryGetComponent(self.BtnTask.transform, "ImgAchievementComplete")
    self.RewardUiObjects = {}
    if self.GridReward then
        table.insert(self.RewardUiObjects, self.GridReward)
    end
    self.ChapterJumpButtons = { self.BtnJump }

    -- MainLineBW 当前不支持限时章节，静态隐藏预制体默认显示的倒计时节点。
    self.PanelActivityTime.gameObject:SetActiveEx(false)
    self.PanelModel.gameObject:SetActiveEx(false)

    self:RegisterUiEvents()
end

--- 初始化章节页面，并保存跳关和打开详情状态。
---@param mainId number 主线标识
---@param chapterId number|nil 指定章节；为空时自动选择未通关章节
---@param stageId number|nil 需要定位的关卡标识
---@param isOpenStageDetail boolean|nil 定位后是否打开关卡详情
function XUiMainLineBWChapter:OnStart(mainId, chapterId, stageId, isOpenStageDetail)
    self.MainId = mainId
    self.CurrentChapterId = chapterId
    self.SkipStageId = stageId
    self.IsOpenStageDetail = isOpenStageDetail

    local mainConfig = self._Control.ChapterControl:GetMainConfig(mainId)
    if not mainConfig or not mainConfig.ChapterIds or #mainConfig.ChapterIds == 0 then
        XLog.Error("MainLineBW 章节界面无法打开，Main 配置或 ChapterIds 缺失，MainId=" .. tostring(mainId))
        self:Close()
        return
    end
    self.ChapterIds = mainConfig.ChapterIds
    self.ChapterOptionType = mainConfig.ChapterOptionType
    local optionType = XMVCA.XMainLineBW.EnumConst.CHAPTER_OPTION_TYPE
    if self.ChapterOptionType ~= optionType.DIFFICULTY and self.ChapterOptionType ~= optionType.MODE then
        XLog.Error("MainLineBW 章节选项展示类型无效，MainId=" .. tostring(mainId))
        self:Close()
        return
    end
    if self.ChapterOptionType == optionType.MODE and #self.ChapterIds ~= 2 then
        XLog.Error("MainLineBW 模式包装必须按剧情、挑战顺序配置两个 ChapterId，MainId=" .. tostring(mainId))
        self:Close()
        return
    end

    -- 进战斗或播放剧情后恢复退出前记录的章节和关卡位置。
    if self.IsResume then
        local resumeData = self._Control.ChapterControl:TakeMainReleaseData(self.MainId)
        if resumeData then
            self.CurrentChapterId = resumeData.ChapterId
            self:RecordLastOpenedStage(resumeData.LastClickStageId)
            self.IsOpenStageDetail = false
        end
    end

    if not self.CurrentChapterId then
        for _, configuredChapterId in ipairs(self.ChapterIds) do
            if not self._Control.ChapterControl:IsChapterPassed(configuredChapterId) then
                self.CurrentChapterId = configuredChapterId
                break
            end
        end
    end

    -- 全部章节通关或没有指定章节时默认打开首个章节。
    if not self.CurrentChapterId then
        self.CurrentChapterId = self.ChapterIds[1]
    end

    local _, chapterIndex = table.contains(self.ChapterIds, self.CurrentChapterId)
    if not chapterIndex then
        XLog.Error(string.format("MainLineBW 章节%s不属于主章节%s", tostring(self.CurrentChapterId), tostring(self.MainId)))
        self:Close()
        return
    end
    self.CurrentChapterIndex = chapterIndex
    self.ChapterMapUiNodes = {}
    self:InitChapterMapContainers()
    self:InitChapterSelector()

    -- 检测打开生命树章节弹窗。
    local exhibitionFubenType = XMVCA.XMainLineBW.EnumConst.EXHIBITION_FUBEN_TYPE.MAINLINE
    XMVCA.XLifeTree:CheckOpenUiLifeTreeChapterUnlock(exhibitionFubenType, self.MainId)
    -- 检测打开卡牌解锁弹窗。
    XMVCA.XLifeTree:CheckOpenUiLifeTreeCardUnlock(exhibitionFubenType, self.MainId)
end

function XUiMainLineBWChapter:OnEnable()
    XMVCA.XFunction:EnterFunction(XFunctionManager.FunctionName.MainLine)
    -- 关卡结算后服务端会将临时背包落盘到常驻背包，章节界面每次显示时全量刷新背包数据
    XMVCA.XMainLineBWItem:RequestBigworldMainlineItemBagData(self.MainId)

    -- 指挥终端入口蓝点依赖技能与巅峰数据，功能开启时随界面显示刷新
    if XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderSystem) then
        XMVCA.XCommander:RequestCommanderData()
    end

    self:Refresh()
    self._Control.ChapterControl:OpenEggTreasureTips(self.CurrentChapterId)
end

--- 声明章节页启用期间监听的 Lua 事件。
---@return (number|string)[]
function XUiMainLineBWChapter:OnGetLuaEvents()
    return {
        XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_STAGE_DATA_UPDATE,
        XEventId.EVENT_COMMANDER_DATA_UPDATE,
        XEventId.EVENT_COMMANDER_LEVEL_UPDATE,
        XEventId.EVENT_COMMANDER_PEAK_UPDATE,
        XEventId.EVENT_COMMANDER_SKILL_UNLOCK,
        XEventId.EVENT_MAINLINE_BW_OPEN_STAGE,
    }
end

--- 响应关卡状态、指挥终端更新和打开关卡详情的请求。
---@param eventId number|string
function XUiMainLineBWChapter:OnNotify(eventId)
    if eventId == XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_STAGE_DATA_UPDATE then
        self:RefreshCurrentChapterStageNodes()
        self:RefreshChapterOptions()
    elseif eventId == XEventId.EVENT_COMMANDER_DATA_UPDATE
            or eventId == XEventId.EVENT_COMMANDER_LEVEL_UPDATE
            or eventId == XEventId.EVENT_COMMANDER_PEAK_UPDATE
            or eventId == XEventId.EVENT_COMMANDER_SKILL_UNLOCK then
        self:RefreshCommanderCultureEntry()
    elseif eventId == XEventId.EVENT_MAINLINE_BW_OPEN_STAGE then
        local stageIndex = 1
        local chapterMap = self.ChapterMapUiNodes[self.CurrentChapterIndex]
        if chapterMap then
            chapterMap:OpenStageDetailByNodeIndex(stageIndex)
        end
    end
end

function XUiMainLineBWChapter:OnRelease()
    self.MainId = nil
    self.CurrentChapterId = nil
    self.CurrentChapterIndex = nil
    self.ChapterIds = nil
    self.ChapterOptionType = nil
    self.IsChapterSelectorOpen = nil
    self.ChapterContainers = nil
    self.ChapterMapUiNodes = nil
    self.TaskComplete = nil
    self.ChapterOptionUiObjects = nil
    self.ChapterOptionButtons = nil
    self.RewardUiObjects = nil
    self.ChapterJumpButtons = nil
    self.SkipStageId = nil
    self.LastOpenedStageId = nil
    self.IsOpenStageDetail = nil
    self.IsResume = nil
end

function XUiMainLineBWChapter:OnResume()
    self.IsResume = true
end

function XUiMainLineBWChapter:OnReleaseInst()
    local data = { ChapterId = self.CurrentChapterId, LastClickStageId = self.LastOpenedStageId }
    self._Control.ChapterControl:PushMainReleaseData(self.MainId, data)
end

--- 初始化入口按钮状态并注册界面事件。
function XUiMainLineBWChapter:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.BtnMainUi, self.OnBtnMainUiClick)
    self:RegisterClickEvent(self.BtnCloseDifficult, self.CloseChapterSelector)
    self:RegisterClickEvent(self.BtnAchievement, self.OnBtnAchievementClick)
    self:RegisterClickEvent(self.BtnTask, self.OnBtnTaskClick)
    self.BtnTraining:AddEventListener(handler(self, self.OnBtnTrainingClick))
    self.BtnTraining:ShowReddot(false)
    
    if self.BtnCharacterCulture then
        self.BtnCharacterCulture:AddEventListener(Handler(self, self.OnBtnCharacterCultureClick))
        self.BtnCharacterCulture:ShowReddot(false)
    end
end

function XUiMainLineBWChapter:OnBtnBackClick()
    XLuaUiManager.Remove("UiMainLineBWEggsTreasureTips")
    XMVCA.XFunction:ExitFunction(XFunctionManager.FunctionName.MainLine)
    self:Close()
end

function XUiMainLineBWChapter:OnBtnMainUiClick()
    XLuaUiManager.RunMain()
end

--- 打开当前主章节对应的任务界面。
function XUiMainLineBWChapter:OnBtnTaskClick()
    XLuaUiManager.Open("UiMainLineBWTask", self.MainId)
end

--- 木桩关固定打开支持单关展示的战斗详情。
function XUiMainLineBWChapter:OnBtnTrainingClick()
    local chapterId = self.CurrentChapterId
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(chapterId)
    local stageId = chapterConfig.TrainingStageId
    local stageControl = self._Control.StageControl
    if not XTool.IsNumberValid(stageId)
        or stageControl:GetStageChapterId(stageId) ~= chapterId
        or stageControl:GetCommonStageConfig(stageId) == nil then
        local errorMessage = string.format("MainLineBW无法打开训练场详情，关卡配置缺失或归属错误，ChapterId=%s，StageId=%s", tostring(chapterId), tostring(stageId))
        XLog.Error(errorMessage)
        return
    end

    XLuaUiManager.Open("UiMainLineBWDetailBattle", stageId, chapterId, self.MainId)
end

---根据当前章节的独立木桩关配置刷新入口。
function XUiMainLineBWChapter:RefreshTrainingEntry()
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.CurrentChapterId)
    local hasTrainingStage = XTool.IsNumberValid(chapterConfig.TrainingStageId)
    self.BtnTraining.gameObject:SetActiveEx(hasTrainingStage)
end

---指挥官养成入口受 FunctionalOpen 10520 条件控制，未解锁时隐藏；存在可激活的加成技或未使用的巅峰点时显示蓝点。
function XUiMainLineBWChapter:RefreshCommanderCultureEntry()
    if self.BtnCharacterCulture then
        local isOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderSystem)
        local hasBluePoint = XMVCA.XCommander:HasUnlockableBonusSkill() or XMVCA.XCommander:HasRemainPeakPoints()

        self.BtnCharacterCulture.gameObject:SetActiveEx(isOpen)
        self.BtnCharacterCulture:ShowReddot(isOpen and hasBluePoint)
    end
end

function XUiMainLineBWChapter:OnBtnCharacterCultureClick()
    XMVCA.XCommander:OpenCultivateMainUi(XEnumConst.DlcWorld.UniverseType.Mainline)
end

--- 切换当前显示章节，刷新后播放切章动画。
---@param index number ChapterIds 中的章节序号
function XUiMainLineBWChapter:SwitchChapter(index)
    self.CurrentChapterIndex = index
    self.CurrentChapterId = self.ChapterIds[index]
    self:CloseChapterSelector()
    self:Refresh()
    self:PlayAnimation(TAB_ANIMATION_NAME)
    self._Control.ChapterControl:OpenEggTreasureTips(self.CurrentChapterId)
end

--- 当前章节是否为剧情/挑战模式中的挑战章节。
---@return boolean
function XUiMainLineBWChapter:IsChallengeChapter()
    local enumConst = XMVCA.XMainLineBW.EnumConst
    return self.ChapterOptionType == enumConst.CHAPTER_OPTION_TYPE.MODE and self.CurrentChapterIndex == enumConst.CHAPTER_MODE_INDEX.CHALLENGE
end

function XUiMainLineBWChapter:Refresh()
    self:RefreshTitle()
    self:RefreshTaskEntry()
    self:RefreshTrainingEntry()
    self:RefreshCommanderCultureEntry()
    self:RefreshChapterOptions()
    self:LoadChapterMap()
    self:RefreshAchievements()
    self:RefreshRewards()
    self:RefreshCurrentChapterUiColor()
    self:RefreshChapterJumpEntries()
end

--- 把关卡推送交给当前地图刷新显示，并处理本次回图仍待播放的动效。
function XUiMainLineBWChapter:RefreshCurrentChapterStageNodes()
    local chapterMapUiNode = self.ChapterMapUiNodes[self.CurrentChapterIndex]
    if chapterMapUiNode then
        chapterMapUiNode:OnStageDataUpdated()
    end
end

--- 挑战章节隐藏任务入口，其他章节按主章节任务组刷新进度和可领取状态。
function XUiMainLineBWChapter:RefreshTaskEntry()
    local mainConfig = self._Control.ChapterControl:GetMainConfig(self.MainId)
    local taskGroupId = mainConfig.TaskGroupId
    local isShowTaskEntry = not self:IsChallengeChapter() and XTool.IsNumberValidEx(taskGroupId)
    self.BtnTask.gameObject:SetActiveEx(isShowTaskEntry)
    if not isShowTaskEntry then
        return
    end

    local finishedCount = 0
    local tasks = XDataCenter.TaskManager.GetStoryTaskListByGroupId(taskGroupId)
    for _, task in ipairs(tasks) do
        if task.State == XDataCenter.TaskManager.TaskState.Finish then
            finishedCount = finishedCount + 1
        end
    end

    local totalCount = #tasks
    local isAllFinished = totalCount > 0 and finishedCount >= totalCount
    self.TxtTaskProgress.text = string.format("<color=#0a82de><size=60>%s</size></color>/%s", finishedCount, totalCount)
    self.TaskComplete.gameObject:SetActiveEx(isAllFinished)

    local hasReward = XDataCenter.TaskManager.CheckStoryTaskCanGet(taskGroupId)
    self.BtnTask:ShowReddot(hasReward)
end

--- 在加载任意章节地图前创建全部地图容器，避免复制已经加载到首个容器中的地图资源。
function XUiMainLineBWChapter:InitChapterMapContainers()
    self.ChapterContainers = { self.Chapter }
    local instantiate = CS.UnityEngine.Object.Instantiate
    for index = 2, #self.ChapterIds do
        self.ChapterContainers[index] = instantiate(self.Chapter.gameObject, self.Chapter.transform.parent).transform
    end
end

function XUiMainLineBWChapter:RefreshTitle()
    local mainConfig = self._Control.ChapterControl:GetMainConfig(self.MainId)
    self.TxtChapter.text = mainConfig.Title
    self.TxtChapterName.text = mainConfig.Name

    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.CurrentChapterId)
    local description = chapterConfig.Desc
    local isShowDescription = description and description ~= ""
    self.TextChapterDesc.gameObject:SetActiveEx(isShowDescription)
    if isShowDescription then
        self.TextChapterDesc.text = description
    end
end

--- 复用章节地图；正常首次打开或切章时请求入场。
function XUiMainLineBWChapter:LoadChapterMap()
    local chapterIndex = self.CurrentChapterIndex
    local chapterMapUiNodes = self.ChapterMapUiNodes
    for index, mapNode in pairs(chapterMapUiNodes) do
        if index ~= chapterIndex then
            mapNode:Close()
        end
    end

    local chapterMapUiNode = chapterMapUiNodes[chapterIndex]
    if not chapterMapUiNode then
        local playEnter = not self.IsResume or next(chapterMapUiNodes) ~= nil
        local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.CurrentChapterId)
        local chapterContainer = self.ChapterContainers[chapterIndex]
        local prefab = chapterContainer:LoadPrefab(chapterConfig.PrefabName)
        XUiHelper.SetCanvasesSortingOrder(prefab.transform)

        local chapterMapUiClass = self._Control:GetChapterMapUiClass(self.CurrentChapterId)
        chapterMapUiNode = chapterMapUiClass.New(prefab, self, self.CurrentChapterId, self.SkipStageId, self.LastOpenedStageId, self.IsOpenStageDetail, playEnter)
        chapterMapUiNodes[chapterIndex] = chapterMapUiNode

        self.SkipStageId = nil
        self.LastOpenedStageId = nil
        self.IsOpenStageDetail = nil
    elseif not chapterMapUiNode:IsNodeShow() then
        chapterMapUiNode:SetChapterAnimationEntry(true)
    end
    chapterMapUiNode:Open()
end

---地图和奖励列表就绪后，同步当前章节的主题颜色；也覆盖背景下标相同的切章。
function XUiMainLineBWChapter:RefreshCurrentChapterUiColor()
    local chapterMap = self.ChapterMapUiNodes[self.CurrentChapterIndex]
    if chapterMap then
        local bgIndex = chapterMap:CalculateBgIndex()
        self:RefreshChapterUiColor(bgIndex)
    end
end

--- 按配置刷新章节界面的主题颜色。
---@param index number 颜色配置序号
function XUiMainLineBWChapter:RefreshChapterUiColor(index)
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.CurrentChapterId)
    local colorUtility = CS.UnityEngine.ColorUtility

    if #chapterConfig.TitleTextColors > 0 then
        local colorString = chapterConfig.TitleTextColors[index]
        local isSuccess, color = colorUtility.TryParseHtmlString(colorString)
        if isSuccess then
            self.TxtChapter.color = color
            self.TxtChapterName.color = color
            self.BtnBack:SetColor(color)
            self.BtnMainUi:SetColor(color)
        end
    end

    if #chapterConfig.ProgressTextColors > 0 then
        local colorString = chapterConfig.ProgressTextColors[index]
        local isSuccess, color = colorUtility.TryParseHtmlString(colorString)
        if isSuccess then
            for _, uiObject in ipairs(self.RewardUiObjects) do
                uiObject:GetObject("TxtValue").color = color
            end
        end
    end
end

--- 记录最近打开的关卡，用于战斗或剧情返回后的章节定位。
---@param stageId number 最近打开的关卡标识
function XUiMainLineBWChapter:RecordLastOpenedStage(stageId)
    self.LastOpenedStageId = stageId
end

return XUiMainLineBWChapter
