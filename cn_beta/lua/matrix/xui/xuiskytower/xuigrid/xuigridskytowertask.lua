local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
-- 任务单元
-- ================================================================================
---@class XUiGridSkyTowerTask : XUiNode
---@field _Control XSkyTowerControl
local XUiGridSkyTowerTask = XClass(XUiNode, "XUiGridSkyTowerTask")

function XUiGridSkyTowerTask:OnStart()
    self.RewardPanelList = {}
    self.TaskDescText = self._Control:GetTaskDescText(1)

    XUiHelper.RegisterClickEvent(self, self.BtnReceive, self.OnBtnFinishClick)
    --XUiHelper.RegisterClickEvent(self, self.HangInTheAir, self.OnHangInTheAirClick)
end

function XUiGridSkyTowerTask:ResetData(data, taskType)
    if not data then
        self.GameObject:SetActiveEx(false)
        return
    end
    self.GameObject:SetActiveEx(true)
    self:ResetGridEnableAnimation()
    self.Data = data
    self.TaskType = taskType
    self.TaskConfig = XDataCenter.TaskManager.GetTaskTemplate(self.Data.Id)

    self:RefreshTxt()       -- 文本
    self:RefreshState()     -- 状态
    self:RefreshReward()    -- 奖励
    self:RefreshProcess()   -- 进度
end

function XUiGridSkyTowerTask:DoBeforeGridEnableAnimPlay()
    if not self._IsGridEnableReset then
        self:StopAnimation("GridEnable", true, false)
    end
    self._IsGridEnableReset = false
    self.PanelAnimationGroup.alpha = 0
end

function XUiGridSkyTowerTask:ResetGridEnableAnimation()
    if self._IsGridEnableReset then
        return
    end
    self:StopAnimation("GridEnable", true, false)
    self:ForceSkipToEndAnimation("GridEnable")
    self._IsGridEnableReset = self.GameObject.activeInHierarchy
end

-- Ui刷新相关
--------------------------------------------------------------------------------

function XUiGridSkyTowerTask:RefreshTxt()
    self.TxtTaskName.text = self.TaskConfig.Title
    self.TxtTaskDescribe.text = self.TaskConfig.Desc
end

function XUiGridSkyTowerTask:RefreshProcess()
    if #self.TaskConfig.Condition < 2 then
        --显示进度
        self.ImgProgress.transform.parent.gameObject:SetActive(true)
        -- self.TxtTaskNumQian.gameObject:SetActive(true)
        local result = self.TaskConfig.Result > 0 and self.TaskConfig.Result or 1
        XTool.LoopMap(self.Data.Schedule, function(_, pair)
            self.ImgProgress.fillAmount = pair.Value / result
            pair.Value = (pair.Value >= result) and result or pair.Value
            self.TxtTaskNumQian.text = string.format(self.TaskDescText, pair.Value, result)
        end)
    else
        self.ImgProgress.transform.parent.gameObject:SetActive(false)
    end
end

function XUiGridSkyTowerTask:RefreshState()
    local isFinish = self.Data.State == XDataCenter.TaskManager.TaskState.Finish
    local isAchieved = self.Data.State == XDataCenter.TaskManager.TaskState.Achieved
    self.Received.gameObject:SetActiveEx(isFinish)
    self.BtnReceive.gameObject:SetActiveEx(isAchieved)
    self.HangInTheAir.gameObject:SetActiveEx(not isAchieved and not isFinish)
    self.BgAvailable.gameObject:SetActiveEx(isFinish or isAchieved)
    self.BgConduct.gameObject:SetActiveEx(not isAchieved and not isFinish)
    if self.BgReceived then
        self.BgReceived.gameObject:SetActiveEx(isFinish)
    end
end

function XUiGridSkyTowerTask:RefreshReward()
    local rewards = XRewardManager.GetRewardList(self.TaskConfig.RewardId)
    for i = 1, #self.RewardPanelList do
        self.RewardPanelList[i]:Refresh()
    end
    if not rewards then
        return
    end
    for i = 1, #rewards do
        local panel = self.RewardPanelList[i]
        local reward = rewards[i]
        if not panel then
            if #self.RewardPanelList == 0 then
                panel = XUiGridCommon.New(self.RootUi, self.GridCommon)
            else
                local ui = CS.UnityEngine.Object.Instantiate(self.GridCommon)
                ui.transform:SetParent(self.GridCommon.parent, false)
                panel = XUiGridCommon.New(self.RootUi, ui)
            end

            if self.ClickFunc then
                XUiHelper.RegisterClickEvent(panel, panel.BtnClick, function()
                    self.ClickFunc(reward)
                end)
            end
            table.insert(self.RewardPanelList, panel)
        end
        panel:Refresh(reward)
    end
end

--------------------------------------------------------------------------------

-- 按钮相关
--------------------------------------------------------------------------------

function XUiGridSkyTowerTask:OnBtnFinishClick()
    local weaponCount = 0
    local chipCount = 0
    local rewards = XRewardManager.GetRewardList(self.TaskConfig.RewardId)
    for i = 1, #rewards do
        local rewardsId = self.RewardPanelList[i].TemplateId
        if XMVCA.XEquip:IsClassifyEqualByTemplateId(rewardsId, XEnumConst.EQUIP.CLASSIFY.WEAPON) then
            weaponCount = weaponCount + 1
        elseif XMVCA.XEquip:IsClassifyEqualByTemplateId(rewardsId, XEnumConst.EQUIP.CLASSIFY.AWARENESS) then
            chipCount = chipCount + 1
        end
    end
    if weaponCount > 0 and XMVCA.XEquip:CheckBagCount(weaponCount, XEnumConst.EQUIP.CLASSIFY.WEAPON) == false or
        chipCount > 0 and XMVCA.XEquip:CheckBagCount(chipCount, XEnumConst.EQUIP.CLASSIFY.AWARENESS) == false then
        return
    end
    local taskType = self.TaskType
    XDataCenter.TaskManager.FinishTask(self.Data.Id, function(rewardGoodsList)
        XUiManager.OpenUiObtain(rewardGoodsList)
    end)
end

--function XUiGridSkyTowerTask:OnHangInTheAirClick()
--    XUiManager.TipError(self.TaskConfig.Desc)
--end

--------------------------------------------------------------------------------

return XUiGridSkyTowerTask
