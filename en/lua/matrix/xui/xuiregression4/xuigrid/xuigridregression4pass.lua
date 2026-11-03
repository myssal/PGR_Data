
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiGridRegression4Pass: XUiNode
local XUiGridRegression4Pass = XClass(XUiNode, "XUiGridRegression4Pass")

function XUiGridRegression4Pass:OnStart()
    self.RootUi = self.Parent.RootUi
    -- 双轨：GridRewardNormal/GridRewardAdvanced 本身是 Grid256New 实例，状态图标注入在各自实例的 UiObject 上
    self.TrackUis = { self.GridRewardNormal, self.GridRewardAdvanced }
    self.TrackIcons = {}
    self.GridObjs = {}
    for i, ui in ipairs(self.TrackUis) do
        self.TrackIcons[i] = XTool.InitUiObjectByUi({}, ui)
        local grid = XUiGridCommon.New(self.RootUi, ui)
        self.GridObjs[i] = grid
        grid:SetProxyClickFunc(handler(self, self.OnSlotClick))
    end
end

---@param levelInfo table 挡位配置（Level/TotalExp）
---@param fillAmount number 本格进度条填充比例
function XUiGridRegression4Pass:Refresh(levelInfo, fillAmount)
    if not levelInfo then
        self.GameObject:SetActiveEx(false)
        return
    end
    self.GameObject:SetActiveEx(true)

    self.TxtNotReachedLevel.text = tostring(levelInfo.TotalExp)
    self.ImgProgress.fillAmount = fillAmount
    if self.ImgProgress1 then
        self.ImgProgress1.fillAmount = fillAmount
        if levelInfo.Level == 1 then
            self.ImgProgressBg.gameObject:SetActiveEx(false)
            self.ImgProgressBg1.gameObject:SetActiveEx(true)
        else
            self.ImgProgressBg.gameObject:SetActiveEx(true)
            self.ImgProgressBg1.gameObject:SetActiveEx(false)
        end
    end

    local typeInfos = self:GetPassportViewModel():GetPassportTypeInfos()
    for i, typeInfo in ipairs(typeInfos) do
        self:RefreshTrack(i, typeInfo, levelInfo)
    end
end

function XUiGridRegression4Pass:RefreshTrack(slotIndex, typeInfo, levelInfo)
    local viewModel = self:GetPassportViewModel()
    local rewardInfo = viewModel:GetPassportRewardInfo(typeInfo.Id, levelInfo.Level)
    local rewardList = XRewardManager.GetRewardList(rewardInfo.RewardId)
    local icons = self.TrackIcons[slotIndex]
    local grid = self.GridObjs[slotIndex]

    local isReceived = viewModel:CheckReceive(rewardInfo.Id, typeInfo.Id)
    local isCanReceive = viewModel:CheckAvailable(levelInfo.Level, rewardInfo.Id, typeInfo.Id)

    -- 先刷奖励图标（XUiGridCommon.Refresh 内部 ResetUi 会重置 ImgReceived 等节点），再设置状态图标
    grid:Refresh(rewardList and rewardList[1])

    -- 各状态独立显示（购买高级版后与基础版叠加，互不压制）
    icons.ImgReceived.gameObject:SetActiveEx(isReceived)
    icons.ImgCanReceive.gameObject:SetActiveEx(isCanReceive)
    if not typeInfo.IsFree then
        icons.ImgLock.gameObject:SetActiveEx(not viewModel:IsPassportBuy(typeInfo.Id))
    end
end

--- 点击任意轨道奖励：直接一键领取全部可领奖励
function XUiGridRegression4Pass:OnSlotClick()
    self._Control:RequestAvailablePassportReward()
    return false
end

function XUiGridRegression4Pass:GetPassportViewModel()
    return self._Control:GetMainViewModel():GetPassportViewModel()
end

return XUiGridRegression4Pass
