local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

-- 活动中心右侧的 SignGachaAlpha700 拼接板；不是卡池主窗口。
---@class XUiActivityEntryGachaAlpha700 : XUiActivityEntryBase
local XUiActivityEntryGachaAlpha700 = XClass(XUiActivityEntryBase, "XUiActivityEntryGachaAlpha700")

function XUiActivityEntryGachaAlpha700:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    -- GridPlayer 已注册进子 Prefab 根 UiObject（SignGachaAlpha700.prefab），局部 UiObject 仍从它身上取。
    self._Player = XTool.InitUiObjectByUi({}, self.GridPlayer)
    self._GachaConfig, self._GachaId = XDataCenter.GachaManager.GetGachaConfigBySkipId(self.Config and self.Config.SkipTo)
    self._RewardIndex = 1
    self._RewardElapsed = 0
    self._RewardGrids = {}
    self._CourseGrids = {}
    -- 研发进度旁的说明气泡：打开后显示三档历程奖励。
    self._Tip = self._Player.PanelTipProgress
    -- Prefab 的内容容器默认隐藏；气泡显隐统一由外层控制。
    self._Player.PaneProgressContent.gameObject:SetActiveEx(true)
    self._Tip.gameObject:SetActiveEx(false)
    -- 绑定拼接板内的前往、进度说明、奖励详情和气泡遮罩。
    XUiHelper.RegisterClickEvent(self, self._Player.BtnGoto, self.OnGotoClick)
    -- 研发进度整条可点；感叹号也保留独立点击响应。
    XUiHelper.RegisterClickEvent(self, self._Player.PanelProgress, self.OnProgressClick)
    XUiHelper.RegisterClickEvent(self, self._Player.BtnHelp, self.OnProgressClick)
    XUiHelper.RegisterClickEvent(self, self._Player.BtnAward, self.OnRewardClick)
    XUiHelper.RegisterClickEvent(self, self._Player.ImgCloseTip, self.OnCloseTipClick)
    -- PanelAwardShow：三组卡池奖品轮播；PanelTipProgress：历程奖励气泡。
    self._Awards = {}
    XTool.InitUiObjectByUi(self._Awards, self._Player.PanelAwardShow)
    self._Course = {}
    XTool.InitUiObjectByUi(self._Course, self._Player.PaneProgressContent)
    -- PanelShow1..3 / Note1..3 的绑定字段挂在各自节点的 UiObject 上；轮播与刷新链反复读取，
    -- 随容器一次性解析成成员缓存。缓存与 Entry 实例同生命周期：实例随其子 Prefab GO 一起创建/释放，
    -- 不存在跨 GO 实例复用，故无需在 OnDispose 逐项清引用（与 _Awards/_Course/_RewardGrids 同一处置约定）
    self._AwardUi = {}
    self._CourseNoteUi = {}
    for index = 1, 3 do
        self._AwardUi[index] = XTool.InitUiObjectByUi({}, self._Awards["PanelShow" .. index])
        self._CourseNoteUi[index] = XTool.InitUiObjectByUi({}, self._Course["Note" .. index])
        self._CourseNoteUi[index].GridContents.gameObject:SetActiveEx(true)
    end
    -- 标题改为子 prefab 自带（主 prefab 共享标题链已删除）：契约字段已注册，这里补程序字
    self.TxtActivityName.text = self.Config.Name
    if self.TxtActivityInfo then
        self.TxtActivityInfo.text = self.Config.ShortDes or ""
    end
end

-- 前往按钮使用拼接板内的 BtnGoto，隐藏活动中心公共前往按钮。
function XUiActivityEntryGachaAlpha700:OnInitFuncBtn()
    self:GetCommonComp("GotoBtn"):Show(false)
end

function XUiActivityEntryGachaAlpha700:OnShowContent()
    self._GotoRedPointId = self:AddRedPointEvent(self._Player.BtnGoto.ReddotObj, self.OnGotoRedPoint, self,
        { XRedPointConditions.Types.CONDITION_GACHA_DRAW_OR_STORY }, self._GachaId)
    if not self._GachaConfig or not XDataCenter.GachaManager.CheckGachaIsOpenById(self._GachaId) then return end
    -- 只在显示时请求；Refresh 不发请求。保留公共 Manager 缓存命中/失败的空回调契约。
    XDataCenter.GachaManager.GetGachaRewardInfoRequest(self._GachaId, function()
        if self:IsValid() and self:IsNodeShow() then self:Refresh(self.Config.Id) end
    end)
end

function XUiActivityEntryGachaAlpha700:OnHideContent()
    self.Super.OnHideContent(self)
    if self._GotoRedPointId then
        self:RemoveRedPointEvent(self._GotoRedPointId)
        self._GotoRedPointId = nil
    end
    self:OnCloseTipClick()
end

-- 刷新拼接板上的研发次数、奖励展示及前往按钮状态。
function XUiActivityEntryGachaAlpha700:OnRefreshExtra()
    if not self._GachaConfig then return end
    local total = XDataCenter.GachaManager.GetTotalGachaTimes(self._GachaId)
    local exchange = XGachaConfigs.GetGachaItemExchangeCfgById(self._GachaConfig.ExchangeId)
    local max = exchange and exchange.TotalBuyCountMax
    self._Player.TxtProgress.text = max and total .. "/" .. max or "--/--"
    self:RefreshRewards()
    self:RefreshCourse()
    self._Player.BtnGoto:SetDisable(not XDataCenter.GachaManager.CheckGachaIsOpenById(self._GachaId))
end

-- PanelAwardShow：刷新当前奖品组，以及下方 Nomal/Select 轮播指示。
function XUiActivityEntryGachaAlpha700:RefreshRewards()
    local groups = XDataCenter.GachaManager.GetGachaRewardSplitByRareLevel(self._GachaId)
    for index = 1, 3 do
        local panel = self._Awards["PanelShow" .. index]
        panel.gameObject:SetActiveEx(index == self._RewardIndex)
        self._Awards["Nomal" .. index].gameObject:SetActiveEx(index ~= self._RewardIndex)
        self._Awards["Select" .. index].gameObject:SetActiveEx(index == self._RewardIndex)
        local ui = self._AwardUi[index]
        self._RewardGrids[index] = self._RewardGrids[index] or {}
        for slot = 1, index == 3 and 3 or 1 do
            local node = slot == 1 and ui.GridRewards or ui["GridRewards" .. slot]
            local grid = self._RewardGrids[index][slot]
            if not grid then
                grid = XUiGridCommon.New(self.RootUi, node)
                grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                    XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
                end)
                local fashionId = XGachaConfigs.GetClientConfigNumber("WeaponFashionId", self._GachaConfig.CourseRewardId, true)
                grid:SetCustomWeaopnFashionId(fashionId, XGachaConfigs.GetClientConfig("Alpha700LogWeaponFashionDesc"))
                self._RewardGrids[index][slot] = grid
            end
            local reward = groups[index] and groups[index][slot]
            grid.GameObject:SetActiveEx(reward ~= nil)
            if reward then
                local remain = reward.Cfg.RewardType == XGachaConfigs.RewardType.Count and reward.CurCount or nil
                grid:Refresh({ TemplateId = reward.Cfg.TemplateId, Count = reward.Cfg.Count }, nil, nil, nil, remain)
            end
        end
    end
end

-- 历程气泡的 Note1/2/3：档位次数、奖励及已达成标记，顶档展示两个物品。
function XUiActivityEntryGachaAlpha700:RefreshCourse()
    local config = XGachaConfigs.GetGachaCourseRewardById(self._GachaConfig.CourseRewardId)
    if not config then return end
    local total = XDataCenter.GachaManager.GetTotalGachaTimes(self._GachaId)
    self._Course.TextProgress.text = self._Player.TxtProgress.text
    for index = 1, 3 do
        local note = self._CourseNoteUi[index]
        local rewards = XRewardManager.GetRewardList(config.RewardIds[index])
        local received = total >= config.LimitDrawTimes[index]
        note.Txt.text = tostring(config.LimitDrawTimes[index])
        note.TxtSelected.text = note.Txt.text
        note.Select.gameObject:SetActiveEx(received)
        note.PanelEffect.gameObject:SetActiveEx(received)
        local previousLimit = config.LimitDrawTimes[index - 1] or 0
        local progress = (total - previousLimit) / (config.LimitDrawTimes[index] - previousLimit)
        self._Course["ProgressImgYellow" .. index].fillAmount = math.max(0, math.min(1, progress))
        self._CourseGrids[index] = self._CourseGrids[index] or {}
        for slot = 1, index == 3 and 2 or 1 do
            local grid = self._CourseGrids[index][slot]
            if not grid then
                grid = XUiGridCommon.New(self.RootUi, slot == 1 and note.GridRewards or note.GridRewards2)
                grid.RImgReceivedIcon = XUiHelper.TryGetComponent(grid.Transform, "ImgReceived/RImgIcon", "RawImage")
                grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                    XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
                end)
                self._CourseGrids[index][slot] = grid
            end
            grid.GameObject:SetActiveEx(rewards[slot] ~= nil)
            if rewards[slot] then
                grid:Refresh(rewards[slot])
                grid:SetReceived(received)
                grid:ShowCount(not received)

                if received then
                    grid.RImgReceivedIcon:SetRawImage(grid.GoodsShowParams.Icon)
                end
            end
        end
    end
end

function XUiActivityEntryGachaAlpha700:OnGotoRedPoint(count)
    self._Player.BtnGoto:ShowReddot(count >= 0)
end

function XUiActivityEntryGachaAlpha700:OnRefreshExtraRedPoint()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    if self._GotoRedPointId then
        XRedPointManager.Check(self._GotoRedPointId)
    end
end

-- 活动中心每帧驱动：定时轮换三组奖品，不在这里请求数据。
function XUiActivityEntryGachaAlpha700:OnUpdateExtra(dt)
    if not self._GachaConfig then return end
    self._RewardElapsed = self._RewardElapsed + dt
    if self._RewardElapsed >= 3 then
        self:SwitchRewardGroup()
    end
end

-- 轮播到时，切换下一组卡池奖品。Prefab 没有单独的手动轮换按钮。
function XUiActivityEntryGachaAlpha700:SwitchRewardGroup()
    if not self._GachaConfig then return end
    self._RewardElapsed = 0
    self._RewardIndex = self._RewardIndex % 3 + 1
    self:RefreshRewards()
end

-- 点击拼接板前往按钮，经主表 SkipTo 进入卡池主界面。
function XUiActivityEntryGachaAlpha700:OnGotoClick()
    self:_OnGotoClick()
end

-- 点击研发进度旁的 BtnHelp，展开/收起历程奖励气泡。
function XUiActivityEntryGachaAlpha700:OnProgressClick()
    self._Tip.gameObject:SetActiveEx(not self._Tip.gameObject.activeSelf)
end

-- 点击气泡外遮罩，或离开本活动页时，收起历程奖励气泡。
function XUiActivityEntryGachaAlpha700:OnCloseTipClick()
    self._Tip.gameObject:SetActiveEx(false)
end

-- 点击奖品展示区，打开本期奖励详情页。
function XUiActivityEntryGachaAlpha700:OnRewardClick()
    if self._GachaConfig then XLuaUiManager.Open("UiGachaAlpha700Log", self._GachaConfig, 1) end
end

return XUiActivityEntryGachaAlpha700
