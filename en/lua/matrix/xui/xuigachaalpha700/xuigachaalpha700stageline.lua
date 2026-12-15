local XUiPanelGachaAlpha700Scene = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Scene")

---@class XUiGachaAlpha700StageLine : XLuaUi
local XUiGachaAlpha700StageLine = XLuaUiManager.Register(XLuaUi, "UiGachaAlpha700StageLine")

function XUiGachaAlpha700StageLine:OnAwake()
    self._Stages = {}
    self:InitButton()
    self.BtnCloseDetail.gameObject:SetActiveEx(false)
end

function XUiGachaAlpha700StageLine:OnStart(gachaId, sceneOptions)
    self._GachaId = gachaId
    self._SceneOptions = sceneOptions
    self._Scene = XUiPanelGachaAlpha700Scene.New(self.Transform, self, self._SceneOptions)
    self._GachaConfig = XGachaConfigs.GetGachas()[gachaId]
    local festivalId = self._GachaConfig and self._GachaConfig.FestivalActivityId
    self._ChapterConfig = XFestivalActivityConfig.GetFestivalsTemplates()[festivalId]
end

function XUiGachaAlpha700StageLine:OnEnable()
    require("XUi/XUiGachaAlpha700/XGachaAlpha700Helper").MarkStoryRead(self._GachaId)
    XMVCA.XActivityCenter:ForceRefresh()
    self._Closing = false
    self:RefreshChapter()
    local timeId = self._ChapterConfig.TimeId
    local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self:Close()
        else
            local time = XFunctionManager.GetEndTimeByTimeId(timeId) - XTime.GetServerNowTimestamp()
            self._Chapter.TxtDay.text = XUiHelper.GetTime(time, XUiHelper.TimeFormatType.CHATEMOJITIMER)
        end
    end, nil, 0)
    self._EnteringStory = true
    if not self._Scene:PlayStoryEntry(function()
        self:OnStoryEntryFinished()
    end) then
        self:OnStoryEntryFinished()
    end
end

-- 入场结束后消费退出请求；页面已经离开时不再发起退场。
function XUiGachaAlpha700StageLine:OnStoryEntryFinished()
    self._EnteringStory = false
    if not self._Closing then
        return
    end
    self._Closing = false
    if self.Ui.IsEnable then
        self:PlayExitThenClose()
    end
end

function XUiGachaAlpha700StageLine:RefreshChapter()
    local config = self._ChapterConfig
    if not config or string.IsNilOrEmpty(config.FubenPrefab) then
        return
    end
    if not self._ChapterLoaded or XTool.UObjIsNil(self._ChapterGameObject) then
        local chapter = self.PanelChapter:LoadPrefab(config.FubenPrefab)
        if XTool.UObjIsNil(chapter) then
            return
        end
        self._ChapterGameObject = chapter
        self._Stages = {}
        self._Chapter = {}
        XTool.InitUiObjectByUi(self._Chapter, chapter.transform)
        self._ChapterLoaded = true
        if not string.IsNilOrEmpty(config.EffectUrl) then
            self.PanelEffect.gameObject:LoadUiEffect(config.EffectUrl)
        end
        self.PanelEffect.gameObject:SetActiveEx(not string.IsNilOrEmpty(config.EffectUrl))
        if self._Chapter.BtnSet then
            self:RegisterClickEvent(self._Chapter.BtnSet, function() XLuaUiManager.Open("UiSet") end)
        end
    end
    self.TxtChapterName.text = config.Name
    self.TxtChapter.text = tostring(config.Id)
    self.RImgFestivalBg.gameObject:SetActiveEx(false)
    if not self._Chapter.PanelStageContent then
        return
    end
    for index, stageId in ipairs(config.StageId) do
        local host = self._Chapter.PanelStageContent:Find("Stage" .. index)
        local stage = XDataCenter.FubenFestivalActivityManager.GetFestivalStageByFestivalIdAndStageId(config.Id, stageId)
        if host and stage then
            local grid = self._Stages[stageId]
            if not grid then
                local prefab = host:LoadPrefab(stage:GetStagePrefab())
                if not XTool.UObjIsNil(prefab) then
                    grid = {}
                    XTool.InitUiObjectByUi(grid, prefab.transform)
                    self._Stages[stageId] = grid
                    self:RegisterClickEvent(grid.BtnStage, function() self:OnStageClick(stageId) end)
                end
            end
            local canOpen = stage:GetCanOpen()
            host.gameObject:SetActiveEx(canOpen)
            if grid then
                grid.PanelStageNormal.gameObject:SetActiveEx(canOpen)
                grid.PanelStageLock.gameObject:SetActiveEx(not canOpen)
                grid.PanelStagePass.gameObject:SetActiveEx(stage:GetIsPass())
                if grid.TxtStageName then
                    grid.TxtStageName.text = stage:GetName()
                end
                grid.TxtStageOrder.text = stage:GetOrderName()
                if grid.RImgStory then
                    grid.RImgStory:SetRawImage(stage:GetStoryIcon())
                end
            end
            local line = self._Chapter.PanelStageContent:Find("Line" .. index)
            if line then
                line.gameObject:SetActiveEx(canOpen)
            end
        end
    end
    local index = #config.StageId + 1
    local extra = self._Chapter.PanelStageContent:Find("Stage" .. index)
    while extra do
        extra.gameObject:SetActiveEx(false)
        local line = self._Chapter.PanelStageContent:Find("Line" .. index)
        if line then
            line.gameObject:SetActiveEx(false)
        end
        index = index + 1
        extra = self._Chapter.PanelStageContent:Find("Stage" .. index)
    end
end

function XUiGachaAlpha700StageLine:OnDisable()
    self._EnteringStory = false
    self._Closing = false
end

function XUiGachaAlpha700StageLine:InitButton()
    self:RegisterClickEvent(self.SceneBtnBack, function()
        self:PlayExitThenClose()
    end)
    self:RegisterClickEvent(self.SceneBtnMainUi, function() XLuaUiManager.RunMain() end)
    self:RegisterClickEvent(self.BtnGacha, self.OnGotoGacha)
end

-- 手动退出等退场演出播完再关闭。
function XUiGachaAlpha700StageLine:PlayExitThenClose()
    if self._Closing then
        return
    end
    self._Closing = true
    if self._EnteringStory then
        return
    end
    if not self._Scene:PlayStoryExit(function()
        -- 演出中断但页面仍在时，也要完成玩家已经请求的退出。
        if self._Closing and self.Ui.IsEnable then
            self._Closing = false
            self:Close()
        end
    end) then
        self._Closing = false
        self:Close()
    end
end

function XUiGachaAlpha700StageLine:OnGotoGacha()
    if XLuaUiManager.IsStackUiOpen("UiGachaAlpha700Main") then
        self:PlayExitThenClose()
    else
        XLuaUiManager.Open("UiGachaAlpha700Main", self._GachaId, self._SceneOptions)
    end
end

function XUiGachaAlpha700StageLine:OnStageClick(stageId)
    if self._Closing then
        return
    end
    local stage = XDataCenter.FubenFestivalActivityManager.GetFestivalStageByFestivalIdAndStageId(self._ChapterConfig.Id, stageId)
    local canOpen, description = stage:GetCanOpen()
    if not canOpen then
        XUiManager.TipMsg(description)
        return
    end
    local config = XDataCenter.FubenManager.GetStageCfg(stageId)
    XLuaUiManager.Open("UiGachaAlpha700StageDetail", stageId, function()
        if not self.Ui or not self.Ui.IsEnable or self._Closing then
            return
        end
        local stillOpen, blockedDescription = stage:GetCanOpen()
        if not stillOpen then
            XUiManager.TipMsg(blockedDescription)
            return
        end
        if config.StageType == XDataCenter.FubenFestivalActivityManager.StageFuben then
            XMVCA.XFuben:OpenUiBattleRoleRoom(stageId)
        elseif config.StageType == XDataCenter.FubenFestivalActivityManager.StageStory then
            self:PlayStory(stageId)
        end
    end)
end

function XUiGachaAlpha700StageLine:PlayStory(stageId)
    local movieId = XMVCA.XFuben:GetBeginStoryId(stageId)
    local play = function()
        if not self.Ui or not self.Ui.IsEnable or self._Closing then
            return
        end
        XDataCenter.MovieManager.PlayMovie(movieId, function()
            if self.Ui and self.Ui.IsEnable and not self._Closing then
                self:RefreshChapter()
            end
        end, nil, nil, nil, nil, nil, stageId)
    end
    local stageInfo = XDataCenter.FubenManager.GetStageInfo(stageId)
    if stageInfo.Passed then
        play()
    else
        XDataCenter.FubenFestivalActivityManager.FinishStoryRequest(stageId, function()
            XDataCenter.FubenFestivalActivityManager.RefreshStagePassedBySettleDatas({ StageId = stageId })
            play()
        end)
    end
end

return XUiGachaAlpha700StageLine
