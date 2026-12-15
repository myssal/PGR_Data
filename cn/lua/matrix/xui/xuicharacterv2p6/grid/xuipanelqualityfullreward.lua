--- 进化具体品质内部的完整奖励信息显示
---@class XUiPanelQualityFullReward: XUiNode
---@field protected _Control
---@field Parent XUiPanelModelV2P6
---@field GridBtn UnityEngine.Component @点击领取的按钮
---@field Grid256New UiObject @通用奖励显示预制(摆在格子容器节点下,预制只作模板,格子实例化到它的父节点)
---@field BtnGoTo UnityEngine.Component @跳转,仅非领取阶段(不可领取/已领取)显示
---@field PanelTagClaim UnityEngine.Component @可领取时的节点显示
---@field BtnClaimMask UnityEngine.Component @可领取时的遮罩节点
---@field TxtDesc UnityEngine.UI.Text @描述
---@field private _RewardGrids XUiGridCommon[] @奖励格子缓存
---@field private _CharacterId number @本次刷新的角色Id(领取回包后刷新用)
local XUiPanelQualityFullReward = XClass(XUiNode, "XUiPanelQualityFullReward")

function XUiPanelQualityFullReward:OnStart()
    self._RewardGrids = {}

    -- 奖励预制只作模板(格子实例化到它的父节点),模板自身的默认激活态不作依赖,统一先收掉
    if not XTool.UObjIsNil(self.Grid256New) then
        self.Grid256New.gameObject:SetActiveEx(false)
    end

    if not XTool.UObjIsNil(self.GridBtn) then
        self.GridBtn:AddEventListener(handler(self, self.OnGridBtnClick))
    end

    self.BtnGoTo:AddEventListener(handler(self, self.OnBtnGoToClick))
    
    self._SelfRefreshHandler = function()
        self:Refresh(self._CharacterId)
    end
end

---@param characterId number
function XUiPanelQualityFullReward:Refresh(characterId)
    self._CharacterId = characterId

    -- 有配置才显示:是否显示由 XUiPanelModelV2P6:RefreshBigBallFullReward 同条件门控,此处只按配置铺内容
    local cfg = XMVCA.XHeadPortrait:GetTableEvolutionHeadPortraitLinkById(characterId, true)
    if not cfg then
        self:_RefreshRewardGrids(nil)
        self:_SetClaimableShow(false)
        self:_SetNodeShow(self.TxtDesc, false)
        return
    end

    -- 奖励内容:配置未填 RewardId 时按空列表收掉(不报错),领取态仍按角色状态驱动
    local goodsList
    if XTool.IsNumberValidEx(cfg.RewardId) then
        goodsList = XRewardManager.GetRewardList(cfg.RewardId)
    end
    self:_RefreshRewardGrids(goodsList)

    -- 可领取态:角色达 SSS+ 且未领取
    self:_SetClaimableShow(self:_GetIsClaimable(), XMVCA.XHeadPortrait:GetIsCharacterRewardReceived(self._CharacterId), cfg.HeadPortraitId)
    self:_RefreshDesc(self._CharacterId)
end

--- 奖励列表(模板预制缺席时跳过,面板其余表现照常)
---@param goodsList table
function XUiPanelQualityFullReward:_RefreshRewardGrids(goodsList)
    if XTool.UObjIsNil(self.Grid256New) then
        return
    end
    XTool.UpdateDynamicGridCommon(self._RewardGrids, goodsList, self.Grid256New, self)
end

--- 可领取:角色已达 SSS+ 且未领取(与 XUiPanelQualityAvatarReward 同口径)
function XUiPanelQualityFullReward:_GetIsClaimable()
    local character = XMVCA.XCharacter:GetCharacter(self._CharacterId)
    if not character or character.Quality < XEnumConst.CHARACTER.MAX_QUALITY then
        return false
    end
    return not XMVCA.XHeadPortrait:GetIsCharacterRewardReceived(self._CharacterId)
end

--- 解锁条件描述:已领取/待领取显示"已解锁动态头像", 反之显示"达成后可获得动态头像"
---@param characterId number
function XUiPanelQualityFullReward:_RefreshDesc(characterId)
    if XTool.UObjIsNil(self.TxtDesc) then
        return
    end

    self:_SetNodeShow(self.TxtDesc, true)

    local isUnlock = XMVCA.XHeadPortrait:GetIsCharacterUnlockEvolutionDynamicHead(characterId)

    if isUnlock then
        self.GridBtn:SetButtonState(CS.UiButtonState.Normal)
        self.TxtDesc.text = XUiHelper.GetText("EvolutionRewardUnlocked")
    else
        self.GridBtn:SetButtonState(CS.UiButtonState.Disable)
        self.TxtDesc.text = XUiHelper.GetText("EvolutionRewardLocked")
    end
end

--- 按可领取态全量写入两侧互斥节点(可领取节点 / 跳转按钮)
---@param isClaimable boolean
function XUiPanelQualityFullReward:_SetClaimableShow(isClaimable, isRecieved, headOrFrameId)
    self:_SetNodeShow(self.PanelTagClaim, isClaimable)
    self:_SetNodeShow(self.BtnClaimMask, isClaimable)

    --跳转按钮只在非领取阶段显示(不可领取/已领取),与可领取态互斥
    local isShowBtnGoTo = not isClaimable
    self:_SetNodeShow(self.BtnGoTo, isShowBtnGoTo)

    if isShowBtnGoTo then
        if isRecieved then
            if headOrFrameId == XPlayer.CurrHeadPortraitId or headOrFrameId == XPlayer.CurrHeadFrameId then
                self.BtnGoTo:SetNameByGroup(0, XUiHelper.GetText("QualityMaxHeadUsing"))
            else
                self.BtnGoTo:SetNameByGroup(0, XUiHelper.GetText("QualityMaxHeadToUse"))
            end
        else
            self.BtnGoTo:SetNameByGroup(0, XUiHelper.GetText("QualityMaxHeadPreview"))
        end
    end
    
    self.GridBtn:ShowReddot(isClaimable)
end

function XUiPanelQualityFullReward:OnGridBtnClick()
    if not self:_GetIsClaimable() then
        return
    end

    local cfg = XMVCA.XHeadPortrait:GetTableEvolutionHeadPortraitLinkById(self._CharacterId, true)
    if not cfg or not XTool.IsNumberValidEx(cfg.HeadPortraitId) then
        return
    end

    XMVCA.XHeadPortrait.NetworkAgency:DoReceiveEvolutionHeadPortraitRewardRequest(cfg.HeadPortraitId, function(isSuccess, rewardGoods)
        if not isSuccess then
            return
        end
        
        XMVCA.XHeadPortrait:AddReceivedRewardCharacterId(self._CharacterId)
        
        local HeadPortraitCfg = XHeadPortraitConfigs.GetHeadPortraitsCfgById(cfg.HeadPortraitId)
        
        local titleName = XUiHelper.GetText("EvolutionHeadPortraitRewardTitle", HeadPortraitCfg and HeadPortraitCfg.Name)
        
        XUiManager.OpenUiObtain(rewardGoods, nil, nil, nil, nil, {
            QuickUseCallback = function()
                -- 穿戴成功/关闭弹窗后回刷本面板, 否则跳转按钮仍停留在"前往使用"
                XLuaUiManager.Open("UiCommonQuickWear", cfg.HeadPortraitId, self._SelfRefreshHandler, titleName, XUiHelper.GetText("EvolutionHeadPortraitRewardWearName"))
            end
        }) 
        self:Refresh(self._CharacterId)
    end)
end

function XUiPanelQualityFullReward:OnBtnGoToClick()
    -- 跳转并预选该角色进化头像奖励对应的玩家头像; 无配置/Id 非法时由设置界面退化默认展示
    local cfg = XMVCA.XHeadPortrait:GetTableEvolutionHeadPortraitLinkById(self._CharacterId, true)
    XLuaUiManager.OpenWithCloseCallback('UiPlayerPersonalizedSetting', self._SelfRefreshHandler, XHeadPortraitConfigs.HeadType.HeadPortrait, cfg and cfg.HeadPortraitId)
end

---@param node UnityEngine.Component
---@param isShow boolean
function XUiPanelQualityFullReward:_SetNodeShow(node, isShow)
    if XTool.UObjIsNil(node) then
        return
    end
    node.gameObject:SetActiveEx(isShow)
end

return XUiPanelQualityFullReward
