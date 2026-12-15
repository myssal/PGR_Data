local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local XUiPanelGachaAlpha700Scene = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Scene")

---@class XUiGachaAlpha700Main : XLuaUi
local XUiGachaAlpha700Main = XLuaUiManager.Register(XLuaUi, "UiGachaAlpha700Main")

function XUiGachaAlpha700Main:OnAwake()
    self._CourseGrids = {}
    self._RewardGrids = {}
    self._PendingRewards = {}
    self._PendingCourseRewards = {}
    self._HasEntered = false
    self._HasBeenKey = XGachaConfigs.GetSkipAnimCacheKey("GachaAlpha700HasBeenKey")
    self._SkipBtnKey = XGachaConfigs.GetSkipAnimCacheKey("UiGachaAlpha700")
    self:InitButton()
    -- 入场跳过勾选沿用往期；视频入口暂不启用，场景提示由配置控制。
    for _, node in pairs({ self.BtnSkipGacha, self.PanelVolume, self.PanelGyroTips, self.Spine }) do
        node.gameObject:SetActiveEx(false)
    end
end

function XUiGachaAlpha700Main:OnStart(gachaId, sceneOptions)
    self._GachaId = gachaId
    self._GachaConfig = XGachaConfigs.GetGachas()[gachaId]
    self._SceneOptions = type(sceneOptions) == "table" and sceneOptions or {}
    self._GourdPreview = self._SceneOptions.GourdPreview or { CurrentStage = XUiPanelGachaAlpha700Scene.GetGourdPreviewStage() }
    self._SceneOptions.GourdPreview = self._GourdPreview
    self._Scene = XUiPanelGachaAlpha700Scene.New(self.Transform, self, self._SceneOptions)
    local isSkip = XSaveTool.GetData(self._SkipBtnKey)
    self.BtnSkip.gameObject:SetActiveEx(true)
    self.BtnSkip:SetButtonState(isSkip and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    -- 长入场音量区域复用往期 Timeline 版本，不显示视频专属跳过按钮。
    self._Volume = require("XUi/XUiGachaBianka/Grid/XUiPanelGachaBiankaVolume").New(self.PanelVolume, self)
    self._Volume.BtnSkip.gameObject:SetActiveEx(false)
    self._Volume:HideAll()
    local interact = XGachaConfigs.GetConfigGachaSceneInteractById(gachaId)
    local sceneId = interact and interact.SceneId
    if interact and XTool.IsNumberValid(sceneId) and XMVCA.XSwitchableScene:IsSceneProxyType(sceneId, XEnumConst.SwitchableScene.SwitchType.CalmStorm) then
        self.GyroTips = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700GyroTips").New(self.PanelGyroTips, self, sceneId)
        self.GyroTips:Open()
    end
    if not self._GachaConfig then
        XLog.Error("UiGachaAlpha700Main 缺少卡池配置: " .. tostring(gachaId))
        return
    end
    self._StoryProgressTexts = { Normal = self.TxtStoryProgressNormal, Press = self.TxtStoryProgressPress }
    -- 三档历程奖励容器，最高档摆放两个奖励。
    for index = 1, 3 do
        local note = {}
        XTool.InitUiObjectByUi(note, self["Note" .. index])
        note.GridContents.gameObject:SetActiveEx(true)
    end
    local config = self._GachaConfig
    self._CourseConfig = XGachaConfigs.GetGachaCourseRewardById(config.CourseRewardId)
    if self._CourseConfig then
        local limits = self._CourseConfig.LimitDrawTimes
        if #limits ~= 3 or #self._CourseConfig.RewardIds ~= 3 or limits[1] <= 0 or limits[2] <= limits[1] or limits[3] <= limits[2] then
            XLog.Error("UiGachaAlpha700Main 课程配置需要三个递增档位: " .. config.CourseRewardId)
            self._CourseConfig = nil
        end
    end
    if self._CourseConfig then
        for index, rewardId in ipairs(self._CourseConfig.RewardIds) do
            local rewards = XRewardManager.GetRewardList(rewardId)
            local slotCount = index == 3 and 2 or 1
            if #rewards ~= slotCount then
                XLog.Error("UiGachaAlpha700Main 课程奖励物品数不匹配: " .. rewardId .. ", expected=" .. slotCount .. ", actual=" .. #rewards)
            end
        end
    end
    self._ExchangeConfig = XGachaConfigs.GetGachaItemExchangeCfgById(config.ExchangeId)
    if self.PanelSpecialTool and config.ConsumeId > 0 then
        local itemIds = XDataCenter.ItemManager.ItemId
        self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe({ itemIds.PaidGem, itemIds.HongKa, config.ConsumeId }, self.PanelSpecialTool, self)
        self.AssetPanel:SetButtonCb(3, function() self:OpenTicketShop() end)
    end
    if config.TimeId > 0 then
        self:SetAutoCloseInfo(XFunctionManager.GetEndTimeByTimeId(config.TimeId), function(isClose)
            if isClose then
                XLuaUiManager.RunMain()
                XUiManager.TipText("ActivityAlreadyOver")
            elseif self.TxtTime then
                local seconds = XFunctionManager.GetEndTimeByTimeId(config.TimeId) - XTime.GetServerNowTimestamp()
                self.TxtTime.text = XUiHelper.GetTime(seconds, XUiHelper.TimeFormatType.CHATEMOJITIMER)
            end
        end)
    end
end

function XUiGachaAlpha700Main:OnEnable()
    self._Active = true
    if self._NeedRestoreGachaButtons then
        self._GachaRequesting = false
    end
    if self._StoryReturn and self._StoryReturn.RestoreLighting then
        self._StoryReturn = nil
        local setting = self.UiSceneInfo.SceneSetting
        CS.XGraphicManager.BindScene(setting)
        setting:ReapplyLighting()
    end
    if not self._Scene:ApplyGourdPreview(self._GourdPreview) then
        XLog.Error("UiGachaAlpha700Main 无法应用葫芦档位，检查角色挂点或特效资源")
    end
    self:Refresh()
    -- 返回时只恢复界面控件，不重播长/短入场。
    if self._NeedRestoreGachaButtons then
        self._NeedRestoreGachaButtons = false
        self._Scene:RestoreGachaScene()
        self.GachaButtonsEnable:PlayTimelineAnimation()
    elseif self._HasEntered then
        self:PlayAnimation("AnimStart1")
    end
    -- 公共入口负责取数，页面直接读取 Manager 缓存。
    if #self._PendingRewards > 0 or #self._PendingCourseRewards > 0 then
        -- 抽卡返回先消费待展示奖励，不重复入场。
        self._HasEntered = true
        self:ShowPendingRewards()
    elseif not self._HasEntered then
        self._HasEntered = true
        self:PlayEnableAnim()
    end
end

function XUiGachaAlpha700Main:OnDisable()
    self:StopEntrySubtitle()
    self.PanelEntryBlock.gameObject:SetActiveEx(false)
    self._Active = false
    if self._NeedRestoreGachaButtons then
        self._GachaRequesting = false
    end
    XSaveTool.SaveData(self._SkipBtnKey, self.BtnSkip:GetToggleState())
    local entry = self._EntryAnimation
    self._EntryAnimation = nil
    self._PageAnimating = false
    self.SafeAreaContentPane.blocksRaycasts = true
    if entry then
        self:StopAnimation(entry.Name, false, false)
        if entry.Name == "AnimEnableLong" then
            XLuaAudioManager.ResetSystemAudioVolume()
        end
    end
    if self._Volume then self._Volume:HideAll() end
end

-- 按配音语种选择字幕时间轴，普通话和粤语均使用 CN。
function XUiGachaAlpha700Main:PlayEntrySubtitle()
    local cvType = CS.XAudioManager.CvType
    local name = "AnimEnableLongCN"
    if cvType == XEnumConst.CV_TYPE.JPN then
        name = "AnimEnableLongJP"
    elseif cvType == XEnumConst.CV_TYPE.EN then
        name = "AnimEnableLongEN"
    end

    self._EntrySubtitleName = name
    self:PlayAnimation(name)
end

-- 停止时间轴后隐藏字幕，处理正常结束和中途离开。
function XUiGachaAlpha700Main:StopEntrySubtitle()
    local name = self._EntrySubtitleName
    self._EntrySubtitleName = nil
    if name then
        self:StopAnimation(name, false, false)
    end

    local panel = self.SafeAreaContentPane.transform:Find("PanelSubTitle")
    if not XTool.UObjIsNil(panel) then
        panel.gameObject:SetActiveEx(false)
    end
end

function XUiGachaAlpha700Main:PlayEnableAnim()
    self:StopEntrySubtitle()
    local isSkip = XSaveTool.GetData(self._SkipBtnKey)
    local name = isSkip and "AnimEnableShort" or "AnimEnableLong"
    local entry = { Name = name, UiFinished = false, SceneFinished = false }
    self._EntryAnimation = entry
    self._PageAnimating = true
    -- 入场期间隐藏剧情蓝点，避免先于剧情按钮显示。
    self.BtnStoryLine:ShowReddot(false)
    self.PanelEntryBlock.gameObject:SetActiveEx(true)
    self.SafeAreaContentPane.blocksRaycasts = false
    self:RefreshDrawButtons()

    -- 界面控件与 3D 镜头各播自己的入场，二者结束后恢复操作。
    local finish = function(isScene)
        if self._EntryAnimation ~= entry then return end
        if isScene then
            entry.SceneFinished = true
        else
            entry.UiFinished = true
        end
        if not entry.UiFinished or not entry.SceneFinished then return end
        self:StopEntrySubtitle()
        self._EntryAnimation = nil
        self._PageAnimating = false
        self.BtnStoryLine:ShowReddot(XDataCenter.GachaManager.CheckGachaStoryRedPoint(self._GachaId))
        self.PanelEntryBlock.gameObject:SetActiveEx(false)
        self.SafeAreaContentPane.blocksRaycasts = true
        if not isSkip then self._Volume:PlayEnd() end
        self:RefreshDrawButtons()
    end
    if not isSkip then
        self._Volume:PlayStart()
        self:PlayEntrySubtitle()
        -- 与往期一致：首次长入场后默认勾上跳过，之后尊重玩家选择。
        if not XSaveTool.GetData(self._HasBeenKey) then
            self.BtnSkip:SetButtonState(CS.UiButtonState.Select)
            XSaveTool.SaveData(self._HasBeenKey, 1)
        end
    end
    self:PlayAnimation(name, function() finish(false) end)
    local onSceneFinished = function() finish(true) end
    if isSkip then
        if not self._Scene:PlayShortEntry(onSceneFinished) then
            onSceneFinished()
        end
    elseif not self._Scene:PlayLongEntry(onSceneFinished) then
        onSceneFinished()
    end
end

-- 播放剧情可能释放界面实例；保留关闭剧情页时写入的同一份状态。
function XUiGachaAlpha700Main:OnReleaseInst()
    return {
        StoryReturn = self._StoryReturn,
        HasEntered = self._HasEntered,
    }
end

function XUiGachaAlpha700Main:OnResume(data)
    self._StoryReturn = data.StoryReturn
    self._HasEntered = data.HasEntered
end

function XUiGachaAlpha700Main:OnDestroy()
    self._Destroyed = true
end

function XUiGachaAlpha700Main:Refresh()
    XMVCA.XActivityCenter:ForceRefresh()
    if self._GachaConfig then
        self.BtnStoryLine:ShowReddot(not self._PageAnimating and XDataCenter.GachaManager.CheckGachaStoryRedPoint(self._GachaId))
        local chapter = XFestivalActivityConfig.GetFestivalsTemplates()[self._GachaConfig.FestivalActivityId]
        local finished, total = 0, 0
        for _, stageId in ipairs(chapter and chapter.StageId or {}) do
            total = total + 1

            local passData = XDataCenter.FubenFestivalActivityManager.GetStagePassData(stageId)
            if passData and passData.Passed then
                finished = finished + 1
            end
        end
        for _, text in pairs(self._StoryProgressTexts or {}) do text.text = finished .. "/" .. total end
    end
    self:RefreshCourseRewards()
    self:RefreshDrawButtons()
    if self._GachaConfig and self._GachaConfig.GroupId and #self._GachaConfig.GroupId > 0 then
        self:RefreshPoolRewards()
    end
    if self.AssetPanel then
        self.AssetPanel:Open()
    end
end

function XUiGachaAlpha700Main:RefreshCourseRewards()
    local config = self._CourseConfig
    local totalTimes = self._GachaConfig and XDataCenter.GachaManager.GetTotalGachaTimes(self._GachaId) or 0
    local maxTimes = self._ExchangeConfig and self._ExchangeConfig.TotalBuyCountMax
    self.TextProgress.text = maxTimes and totalTimes .. "/" .. maxTimes or "--/--"
    for index = 1, 3 do
        local note = {}
        XTool.InitUiObjectByUi(note, self["Note" .. index])
        local limit = config and config.LimitDrawTimes[index]
        local rewardId = config and config.RewardIds[index]
        local rewards = rewardId and rewardId > 0 and XRewardManager.GetRewardList(rewardId) or {}
        local received = limit and totalTimes >= limit or false
        note.Txt.text = limit and tostring(limit) or "--"
        note.TxtSelected.text = note.Txt.text
        note.Select.gameObject:SetActiveEx(received)
        local previousLimit = config and config.LimitDrawTimes[index - 1] or 0
        local progress = 0
        if limit and limit > previousLimit then
            progress = (totalTimes - previousLimit) / (limit - previousLimit)
        end
        self["ProgressImgYellow" .. index].fillAmount = math.max(0, math.min(1, progress))
        local slotCount = index == 3 and 2 or 1
        self._CourseGrids[index] = self._CourseGrids[index] or {}
        for slot = 1, slotCount do
            local node = slot == 1 and note.GridRewards or note.GridRewards2
            local grid = self._CourseGrids[index][slot]
            if not grid then
                local XUiGridGachaAlpha700CourseReward = require("XUi/XUiGachaAlpha700/Grid/XUiGridGachaAlpha700CourseReward")
                grid = XUiGridGachaAlpha700CourseReward.New(self, node)
                self._CourseGrids[index][slot] = grid
            end
            grid:Refresh(rewards[slot], received)
        end
    end
end

function XUiGachaAlpha700Main:RefreshPoolRewards()
    local groups = XDataCenter.GachaManager.GetGachaRewardSplitByRareLevel(self._GachaId)
    for index = 1, 3 do
        local panel = {}
        XTool.InitUiObjectByUi(panel, self["PanelShow" .. index])
        self._RewardGrids[index] = self._RewardGrids[index] or {}
        for slot = 1, index == 3 and 3 or 1 do
            local node = slot == 1 and panel.GridRewards or panel["GridRewards" .. slot]
            local reward = groups[index] and groups[index][slot]
            local grid = self._RewardGrids[index][slot]
            if not grid then
                grid = XUiGridCommon.New(self, node)
                grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                    XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
                end)
                local fashionId = XGachaConfigs.GetClientConfigNumber("WeaponFashionId", self._GachaConfig.CourseRewardId, true)
                grid:SetCustomWeaopnFashionId(fashionId, XGachaConfigs.GetClientConfig("Alpha700LogWeaponFashionDesc"))
                self._RewardGrids[index][slot] = grid
            end
            grid.GameObject:SetActiveEx(reward ~= nil)
            if reward then
                local remain = reward.Cfg.RewardType == XGachaConfigs.RewardType.Count and reward.CurCount or nil
                grid:Refresh({ TemplateId = reward.Cfg.TemplateId, Count = reward.Cfg.Count }, nil, nil, nil, remain)
            end
        end
    end
end

function XUiGachaAlpha700Main:RefreshDrawButtons()
    local config = self._GachaConfig
    local totalTimes = config and XDataCenter.GachaManager.GetTotalGachaTimes(self._GachaId) or 0
    local maxTimes = self._ExchangeConfig and self._ExchangeConfig.TotalBuyCountMax
    local isFinished = maxTimes and totalTimes >= maxTimes or false
    for index, button in ipairs({ self.BtnGacha, self.BtnGacha2 }) do
        local count = config and config.BtnGachaCount[index]
        local canDraw = count and count > 0 and maxTimes and maxTimes - totalTimes >= count
        local disabled = not canDraw
        local canClick = not disabled and not self._GachaRequesting and not self._PageAnimating
        button:SetDisable(disabled, canClick)
        local panel = {}
        XTool.InitUiObjectByUi(panel, button)
        -- 显示真正的禁用背景，并关闭正常发光背景。
        panel.NormalVisual.gameObject:SetActiveEx(not disabled)
        panel.Disable.gameObject:SetActiveEx(disabled)

        -- 只有达到总上限才显示“研发完毕”。
        panel.TxtFinished.gameObject:SetActiveEx(isFinished)
        panel.TxtBtn.gameObject:SetActiveEx(not isFinished)
        panel.ImgUseItemIcon.gameObject:SetActiveEx(true)
        panel.TxtUseItemCount.gameObject:SetActiveEx(true)
        panel.TxtUseItemCount.text = count and config.ConsumeCount * count or "--"
        if config and config.ConsumeId > 0 then
            panel.ImgUseItemIcon:SetRawImage(XDataCenter.ItemManager.GetItemIcon(config.ConsumeId))
        end
    end
end

function XUiGachaAlpha700Main:ShowPendingRewards()
    if not self._Active then
        return false
    end
    if #self._PendingRewards == 0 and #self._PendingCourseRewards == 0 then
        return false
    end
    local rewards = self._PendingRewards
    local courseRewards = self._PendingCourseRewards
    self._PendingRewards = {}
    self._PendingCourseRewards = {}
    self:QueueGachaRewards(rewards, courseRewards)
    return true
end

function XUiGachaAlpha700Main:QueueGachaRewards(rewards, courseRewards)
    -- 先完成单抽逐件/十连汇总，再显示使用弹框及历程奖励；Popup 不依赖 Main 再次 Enable。
    if #rewards > 0 then
        XDataCenter.UiQueueManager.Open("UiGachaAlphaShow", self._GachaId, rewards)
    end
    for _, reward in ipairs(rewards) do
        local canWear = reward.RewardType == XRewardManager.XRewardType.Fashion or reward.RewardType == XRewardManager.XRewardType.Background
        if canWear and not XTool.IsNumberValid(reward.ConvertFrom) then
            XDataCenter.UiQueueManager.Open("UiGachaAlpha700Passport", reward)
        else
            local sceneReward = XDataCenter.GachaManager.GetAutoUseThemePackSceneReward(reward)
            if sceneReward then
                XDataCenter.UiQueueManager.Open("UiGachaAlpha700Passport", sceneReward)
            end
        end
    end
    if #courseRewards > 0 then
        -- 历程奖励随回包发放，只展示服务端的最终奖励（含转化）。
        XDataCenter.UiQueueManager.CallFunc("UiObtain", XUiManager.OpenUiObtain, courseRewards)
    end
end

function XUiGachaAlpha700Main:InitButton()
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.BtnMainUi, function()
        if not self._GachaRequesting then
            XLuaUiManager.RunMain()
        end
    end)
    self:RegisterClickEvent(self.BtnSet, function()
        if not self._GachaRequesting then
            XLuaUiManager.Open("UiSet")
        end
    end)
    self:RegisterClickEvent(self.BtnSkipGacha, function() self._Scene:SkipGacha() end)
    self:RegisterClickEvent(self.BtnGacha, function() self:OnBtnGachaClick(1) end)
    self:RegisterClickEvent(self.BtnGacha2, function() self:OnBtnGachaClick(2) end)
    self:RegisterClickEvent(self.BtnStoryLine, self.OnStoryClick)
    self:RegisterClickEvent(self.BtnAward, function() self:OpenGachaLog(1) end)
    self:RegisterClickEvent(self.BtnHelp, function() self:OpenGachaLog(2) end)
    local preview = {}
    XTool.InitUiObjectByUi(preview, self.PanelUpgradePreview)
    preview.BtnTips:SetNameByGroup(0, XUiHelper.GetText("Alpha700UpgradePreviewName"))
    if preview.Text then
        preview.Text.text = XUiHelper.GetText("Alpha700UpgradePreviewTip")
    end
    self:RegisterClickEvent(preview.BtnTips, function()
        if not self._GachaRequesting then
            XLuaUiManager.Open("UiGachaAlpha700DetailPreview", self._GachaId, self._SceneOptions, self._GourdPreview)
        end
    end)
end

function XUiGachaAlpha700Main:OpenGachaLog(index)
    if not self._GachaConfig or self._GachaRequesting then
        return
    end
    local rule = XGachaConfigs.GetGachaRuleCfgById(self._GachaId)
    if rule and XGachaConfigs.GetGachaProbShows()[self._GachaId] then
        XLuaUiManager.Open("UiGachaAlpha700Log", self._GachaConfig, index)
    end
end

function XUiGachaAlpha700Main:OpenTicketShop(drawCount)
    local config = self._ExchangeConfig
    if not config or self._GachaRequesting then
        return
    end
    local leftCount = config.TotalBuyCountMax - XDataCenter.GachaManager.GetCurExchangeItemCount(self._GachaId)
    if leftCount <= 0 or not XDataCenter.GachaManager.CheckGachaIsOpenById(self._GachaId, true) then
        return
    end
    -- 双支付兑换参数沿用原流程，打开本期购票页。
    local cards = {}
    for index = 1, 2 do
        if not config.UseItemIds[index] or not config.UseItemCounts[index] then
            return
        end
        cards[index] = {
            ItemId = config.UseItemIds[index],
            CostNum = config.UseItemCounts[index],
            Sale = config.Sales[index],
            ItemImg = config.UseItemImgs[index],
        }
    end
    local count = math.min(drawCount or 1, config.BuyCountMax, leftCount)
    XLuaUiManager.Open("UiGachaAlpha700BuyTicket", self._GachaConfig, cards[1], cards[2], { ItemId = self._GachaConfig.ConsumeId }, count)
end

-- 业务校验通过后发请求，回包后再播放演出和展示奖励。
function XUiGachaAlpha700Main:OnBtnGachaClick(index)
    local config = self._GachaConfig
    local count = config and config.BtnGachaCount[index]
    if not self:CheckIsCanGacha(count) then
        return
    end
    self:DoGacha(count)
end

function XUiGachaAlpha700Main:CheckIsCanGacha(count)
    if not self._GachaConfig or self._GachaRequesting or self._PageAnimating then
        return false
    end
    local config = self._GachaConfig
    if not self._ExchangeConfig then
        return false
    end
    if not XDataCenter.GachaManager.CheckGachaIsOpenById(self._GachaId, true) then
        return false
    end
    local totalTimes = XDataCenter.GachaManager.GetTotalGachaTimes(self._GachaId)
    if totalTimes + count > self._ExchangeConfig.TotalBuyCountMax or XMVCA.XEquip:CheckBoxOverLimitOfDraw() then
        return false
    end
    if XDataCenter.ItemManager.GetCount(config.ConsumeId) < count * config.ConsumeCount then
        self:OpenTicketShop(count)
        return false
    end
    return true
end

function XUiGachaAlpha700Main:DoGacha(count)
    self._GachaRequesting = true
    self:RefreshDrawButtons()
    XDataCenter.GachaManager.DoGacha(self._GachaId, count, function(rewards, _, res)
        local courseRewards = res.GachaCourseResult.RewardList or {}
        if self._Destroyed then
            self:QueueGachaRewards(rewards, courseRewards)
            return
        end
        self._PendingRewards = rewards
        self._PendingCourseRewards = courseRewards
        if self._Active then
            self:PlayGachaAnimation(rewards)
        else
            self._GachaRequesting = false
        end
    end, function()
        self._GachaRequesting = false
        if not self._Destroyed and self._Active then
            self:RefreshDrawButtons()
        end
    end)
end

function XUiGachaAlpha700Main:PlayGachaAnimation(rewards)
    local maxQuality = 4
    for _, reward in ipairs(rewards) do
        local id = reward.Id and reward.Id > 0 and reward.Id or reward.TemplateId
        if XTool.IsNumberValid(reward.ConvertFrom) then
            id = reward.ConvertFrom
        end
        local rewardType = XTypeManager.GetTypeById(id)
        local showParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(id)
        local quality
        if rewardType == XArrangeConfigs.Types.Wafer or rewardType == XArrangeConfigs.Types.Weapon then
            quality = showParams.Star
        elseif rewardType == XArrangeConfigs.Types.Character then
            quality = XMVCA.XCharacter:GetCharMinQuality(id)
        elseif rewardType == XArrangeConfigs.Types.Partner then
            quality = showParams.Quality
        else
            quality = XTypeManager.GetQualityById(id)
        end
        if XDataCenter.ItemManager.IsWeaponFashion(id) then
            quality = XTypeManager.GetQualityById(id)
        end
        local override = XGachaConfigs.GetGachaShowRewardConfigById(id)
        maxQuality = math.max(maxQuality, override and override.EffectQualityType or quality)
    end
    self._NeedRestoreGachaButtons = true
    if not self._Scene:PlayGacha(maxQuality, function(isFinished)
        self:OnGachaAnimationFinish(isFinished)
    end) then
        XLog.Error("UiGachaAlpha700Main 抽卡镜头 Timeline 无效，直接进入专用结果页")
        self:OnGachaAnimationFinish(true)
    else
        self.GachaButtonsDisable:PlayTimelineAnimation()
    end
end

function XUiGachaAlpha700Main:OnGachaAnimationFinish(isFinished)
    if self._Destroyed then
        return
    end
    self.BtnSkipGacha.gameObject:SetActiveEx(false)
    if isFinished then
        if self._Active and self:ShowPendingRewards() then
            -- 页面切换前继续禁止抽卡；
            -- OnDisable / 返回 OnEnable 时解除。
            return
        end
    end

    self._GachaRequesting = false

    if self._Active and self._NeedRestoreGachaButtons then
        self._NeedRestoreGachaButtons = false
        self._Scene:RestoreGachaScene()
        self.GachaButtonsEnable:PlayTimelineAnimation()
        self:Refresh()
    end
end

function XUiGachaAlpha700Main:OnStoryClick()
    if not self._GachaConfig or self._GachaRequesting then
        return
    end
    local festivalConfig = XFestivalActivityConfig.GetFestivalsTemplates()[self._GachaConfig.FestivalActivityId]
    if not festivalConfig then
        return
    end
    if XLuaUiManager.IsUiLoad("UiGachaAlpha700StageLine") then
        self:Close()
    else
        local functionId = festivalConfig.FunctionOpenId
        if XTool.IsNumberValid(functionId) and not XMVCA.XSubPackage:CheckSubpackage(functionId) then
            return
        end
        local storyReturn = {}
        self._StoryReturn = storyReturn
        XLuaUiManager.OpenWithCloseCallback("UiGachaAlpha700StageLine", function()
            storyReturn.RestoreLighting = true
        end, self._GachaId, self._SceneOptions)
    end
end

function XUiGachaAlpha700Main:OnBtnBackClick()
    if not self._GachaRequesting then
        self:Close()
    end
end

return XUiGachaAlpha700Main
