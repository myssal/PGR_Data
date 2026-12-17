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
    self._SceneOptions = type(sceneOptions) == "table" and sceneOptions or {}
    self._GourdPreview = self._SceneOptions.GourdPreview or { CurrentStage = XUiPanelGachaAlpha700Scene.GetGourdPreviewStage() }
    self._SceneOptions.GourdPreview = self._GourdPreview
    self._Scene = XUiPanelGachaAlpha700Scene.New(self.Transform, self, self._SceneOptions)
    self._GachaConfig = XGachaConfigs.GetGachas()[gachaId]
    local festivalId = self._GachaConfig and self._GachaConfig.FestivalActivityId
    self._ChapterConfig = XFestivalActivityConfig.GetFestivalsTemplates()[festivalId]
end

function XUiGachaAlpha700StageLine:OnEnable()
    XDataCenter.GachaManager.MarkGachaStoryRead(self._GachaId)
    XMVCA.XActivityCenter:ForceRefresh()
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
    if not self._Scene:ApplyGourdPreview(self._GourdPreview) then
        XLog.Error("UiGachaAlpha700StageLine 无法应用葫芦档位，检查角色挂点或特效资源")
    end
    self._Scene:PlayStoryEntry(function() end)
end

function XUiGachaAlpha700StageLine:RefreshChapter(focusLatestStage)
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
    local latestStageHost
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
            if canOpen then
                latestStageHost = host
            end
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
                -- LineN 接入 StageN，用当前关的解锁状态。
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
    self._Chapter.PanelStageContentSizeFitter:SetLayoutHorizontal()
    if focusLatestStage and latestStageHost then
        local viewport = self._Chapter.ViewPort
        local stageRight = viewport:InverseTransformPoint(latestStageHost:TransformPoint(CS.UnityEngine.Vector3(latestStageHost.rect.xMax, 0, 0)))
        if stageRight.x > viewport.rect.xMax then
            self._Chapter.PaneStageList.horizontalNormalizedPosition = 1
        end
    end
end

function XUiGachaAlpha700StageLine:InitButton()
    self:RegisterClickEvent(self.SceneBtnBack, self.OnGotoGacha)
    self:RegisterClickEvent(self.SceneBtnMainUi, function() XLuaUiManager.RunMain() end)
    self:RegisterClickEvent(self.BtnGacha, self.OnGotoGacha)
end

function XUiGachaAlpha700StageLine:OnGotoGacha()
    if self._Closing then
        return
    end
    self._Closing = true
    local function FinishExit(isFinished)
        self._Closing = false
        if not isFinished or not self.Ui.IsEnable then
            return
        end
        if XLuaUiManager.IsStackUiOpen("UiGachaAlpha700Main") then
            self:Close()
        else
            XLuaUiManager.PopThenOpen("UiGachaAlpha700Main", self._GachaId, self._SceneOptions)
        end
    end
    local isStoryExitPlaying = self._Scene:PlayStoryExit(FinishExit)
    self:PlayAnimation("Disable", not isStoryExitPlaying and FinishExit or nil)
end

function XUiGachaAlpha700StageLine:OnStageClick(stageId)
    local stage = XDataCenter.FubenFestivalActivityManager.GetFestivalStageByFestivalIdAndStageId(self._ChapterConfig.Id, stageId)
    local canOpen, description = stage:GetCanOpen()
    if not canOpen then
        XUiManager.TipMsg(description)
        return
    end
    for id, grid in pairs(self._Stages) do
        grid.ImageSelected.gameObject:SetActiveEx(id == stageId)
    end
    local config = XDataCenter.FubenManager.GetStageCfg(stageId)
    XLuaUiManager.Open("UiGachaAlpha700StageDetail", stageId, function()
        if not self.Ui or not self.Ui.IsEnable then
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
        if not self.Ui or not self.Ui.IsEnable then
            return
        end
        local chapterId = self._ChapterConfig.Id
        XDataCenter.MovieManager.PlayMovie(movieId, function()
            local ui = XLuaUiManager.GetTopLuaUi("UiGachaAlpha700StageLine")
            if ui and ui.Ui and ui.Ui.IsEnable and ui._ChapterConfig.Id == chapterId then
                local setting = ui.UiSceneInfo and ui.UiSceneInfo.SceneSetting
                if not XTool.UObjIsNil(setting) then
                    CS.XGraphicManager.BindScene(setting)
                    setting:ReapplyLighting()
                end

                -- 默认光照恢复后，立即重新应用当前天气。
                ui._Scene:ReapplySceneWeather()
                ui:RefreshChapter(true)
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
