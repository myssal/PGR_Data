---@class XUiGridBWObjective : XUiNode
---@field _Control XBigWorldQuestControl
local XUiGridBWObjective = XClass(XUiNode, "XUiGridBWObjective")

--- 刷新为目标节点
---@param node XBWQuestNodeViewData
function XUiGridBWObjective:Refresh(node)
    self:RefreshView(node:GetTitle(), node:IsFinished())
end

--- 刷新为步骤标题(展示的是激活中的步骤，必未完成)
function XUiGridBWObjective:RefreshAsStep(text)
    self:RefreshView(text, false)
end

---@private
function XUiGridBWObjective:RefreshView(title, isFinish)
    self:Open()
    self.UiGroup:SetTextWithGroup(0, title)
    self.UiGroup:SetTextWithGroup(1, "")
    local hasTitle = not string.IsNilOrEmpty(title)
    if self.PanelOff then
        self.PanelOff.gameObject:SetActiveEx(hasTitle and not isFinish)
        self.PanelOn.gameObject:SetActiveEx(hasTitle and isFinish)
    end
end


---@class XUiPanelBWTaskContent : XUiNode
---@field GameObject UnityEngine.GameObject
---@field Transform UnityEngine.Transform
---@field Parent XUiBigWorldTaskMain
---@field _Control XBigWorldQuestControl
---@field _StepGrid XUiGridBWObjective
local XUiPanelBWTaskContent = XClass(XUiNode, "XUiPanelBWTaskContent")

local XUiGridBWItem = require("XUi/XUiBigWorld/XCommon/Grid/XUiGridBWItem")

function XUiPanelBWTaskContent:OnStart()
    self:InitCb()
    self:InitView()
end

function XUiPanelBWTaskContent:OnDisable()
    if self._StepGrid then
        self._StepGrid:Close()
    end
end

function XUiPanelBWTaskContent:InitCb()
    self.BtnGo:AddEventListener(handler(self, self.OnBtnGoClick))

    self.BtnTrack:AddEventListener(handler(self, self.OnBtnTrackClick))

    self.BtnUntrack:AddEventListener(handler(self, self.OnBtnUntrackClick))

    self.BtnOccupy:AddEventListener(handler(self, self.OnBtnOccupyClick))
end

function XUiPanelBWTaskContent:InitView()
    if not self.PanelRewardRoot then
        self.PanelRewardRoot = self.Transform:FindTransform("PanelRewardRoot")
    end
    self.GridCommonTask.gameObject:SetActiveEx(false)
    self._RewardGrids = {}
    self._ObjectiveGrids = {}

    self.BtnGo:ShowReddot(false)
    self.BtnTrack:ShowReddot(false)
    self.BtnUntrack:ShowReddot(false)
    self.BtnOccupy:ShowReddot(false)
end

function XUiPanelBWTaskContent:RefreshView(questId)
    self._QuestId = questId
    local agency = XMVCA.XBigWorldQuest
    self.TxtTitle.text = agency:GetQuestName(questId)
    --快照制：Spawn当前状态快照渲染，用完即回池；缓存未建立(未进战斗)时详情区为空
    local viewData = agency:SpawnCurrentQuestViewData(agency.BTreeClassification.Quest, questId)
    self:RefreshDetail(viewData)
    if viewData then
        agency:DespawnQuestViewData(viewData)
    end
    self:RefreshReward(questId)
    self:RefreshBtn()
    local isFavorableQuestType = agency:GetQuestType(questId) == agency.QuestClassification.HeartWhisper
    self.ImgRoot.gameObject:SetActiveEx(isFavorableQuestType)
    self.PanelImg.gameObject:SetActiveEx(isFavorableQuestType)
    if isFavorableQuestType then
        self.RImgBanner:SetRawImage(agency:GetQuestBanner(questId))
    end
end

function XUiPanelBWTaskContent:RefreshBtn()
    local questId = self._QuestId
    local isOccupy = XMVCA.XBigWorldQuest:IsQuestOccupied(questId)
    local isTrack = XMVCA.XBigWorldQuest:IsTrackQuest(questId)
    self.ImgTips.gameObject:SetActiveEx(isOccupy)
    self.BtnOccupy.gameObject:SetActiveEx(isOccupy)
    self.BtnGo.gameObject:SetActiveEx(not isOccupy and isTrack)
    self.BtnTrack.gameObject:SetActiveEx(not isOccupy and not isTrack)
    self.BtnUntrack.gameObject:SetActiveEx(not isOccupy and isTrack)
end

---@param questId number
function XUiPanelBWTaskContent:RefreshReward(questId)
    local count = 0
    if questId and questId > 0 then
        local rewardId = XMVCA.XBigWorldQuest:GetQuestRewardId(questId)
        if rewardId and rewardId > 0 then
            local rewardList = XRewardManager.GetRewardList(rewardId)
            self.PanelRewardRoot.gameObject:SetActiveEx(true)
            for _, reward in pairs(rewardList) do
                count = count + 1
                local grid = self._RewardGrids[count]
                if not grid then
                    local ui = count == 0 and self.GridCommonTask or XUiHelper.Instantiate(self.GridCommonTask, self.PanelReward.transform)
                    ui.name = count
                    
                    grid = XUiGridBWItem.New(ui, self)
                    self._RewardGrids[count] = grid
                end
                grid:Open()
                grid:Refresh(reward)
            end
        end
    end
    local hasReward = count > 0
    self.PanelRewardRoot.gameObject:SetActiveEx(hasReward)
    for index, grid in pairs(self._RewardGrids) do
        if index > count then
           grid:Close()
        end
    end
end

---@param viewData XBWQuestViewData 任务当前状态快照
function XUiPanelBWTaskContent:RefreshDetail(viewData)
    self:RefreshStep(viewData)
    self:RefreshObjective(viewData and viewData:GetDisplayChildren())
end

--- 刷新步骤标题(快照的组合节点文本)
---@param viewData XBWQuestViewData
function XUiPanelBWTaskContent:RefreshStep(viewData)
    local stepDesc = viewData and viewData:GetCompositeText()
    local hasStep = not string.IsNilOrEmpty(stepDesc)
    self.StepRoot.gameObject:SetActiveEx(hasStep)
    if hasStep then
        local grid = self._StepGrid
        if not grid then
            grid = XUiGridBWObjective.New(self.GridStep, self)
            self._StepGrid = grid
        end
        grid:RefreshAsStep(stepDesc)
    end
end

--- 刷新目标列表(快照的子节点)
---@param children XBWQuestNodeViewData[]
function XUiPanelBWTaskContent:RefreshObjective(children)
    local count = 0
    local desc = ""
    self.ObjectiveRoot.gameObject:SetActiveEx(true)
    if not XTool.IsTableEmpty(children) then
        for i = 1, #children do
            local grid = self._ObjectiveGrids[i]
            if not grid then
                local ui = i == 1 and self.GridObjective or XUiHelper.Instantiate(self.GridObjective, self.ObjectiveRoot.transform)
                grid = XUiGridBWObjective.New(ui, self.Parent)
                self._ObjectiveGrids[i] = grid
            end
            grid:Refresh(children[i])
            count = i
        end
        desc = children[1]:GetDescription()
    end
    for i = count + 1, #self._ObjectiveGrids do
        local grid = self._ObjectiveGrids[i]
        grid:Close()
    end
    self.ObjectiveRoot.gameObject:SetActiveEx(count > 0)
    self.TxtStep.text = desc
end

function XUiPanelBWTaskContent:OnBtnGoClick()
    local questId = self._QuestId
    local data = XMVCA.XBigWorldQuest:GetQuestSkipInfo(questId)
    XMVCA.XBigWorldQuest:TrySkipToByFightSkipInfo(data)
end

function XUiPanelBWTaskContent:OnBtnTrackClick()
    local questId = self._QuestId
    XMVCA.XBigWorldQuest:TrackQuest(XMVCA.XBigWorldQuest.BTreeClassification.Quest, questId, function()
        self:RefreshBtn()
        self.Parent:RefreshTabButton()
        local data = XMVCA.XBigWorldQuest:GetQuestSkipInfo(questId)
        local state = XMVCA.XBigWorldQuest:CheckSkipToByFightSkipInfo(data)
        if state  == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.None then
            self.Parent:Close()
        elseif state == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.NotExistMap
                or state == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.NotExistMessage
                or state == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.NotExistPin then
            self.Parent:Close()
        elseif state == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.SameAreaGroup then
            self.Parent:Close()
        elseif state == XMVCA.XBigWorldQuest.EQuestSkipToByFightState.LevelInValid then
            self.Parent:Close()
        else
            XMVCA.XBigWorldQuest:TrySkipToByFightSkipInfo(data)
        end
    end)
end

function XUiPanelBWTaskContent:OnBtnUntrackClick()
    XMVCA.XBigWorldQuest:UnTrackQuest(XMVCA.XBigWorldQuest.BTreeClassification.Quest, self._QuestId, function()
        self:RefreshBtn()
        self.Parent:RefreshTabButton()
    end)
end

function XUiPanelBWTaskContent:OnBtnOccupyClick()
    local holderIds = XMVCA.XBigWorldQuest:GetQuestOccupationHolderIds(self._QuestId)
    XMVCA.XBigWorldUI:Open("UiBigWorldPopupAdvance", nil, nil, holderIds)
end

return XUiPanelBWTaskContent