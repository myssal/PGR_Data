---@class XUiGridDlcRelinkSettlementCharacter : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkSettlementCharacter | XUiPanelDlcRelinkSettlementReward
local XUiGridDlcRelinkSettlementCharacter = XClass(XUiNode, "XUiGridDlcRelinkSettlementCharacter")

function XUiGridDlcRelinkSettlementCharacter:OnStart()
    self.BtnLike:AddEventListener(handler(self, self.OnBtnLikeClick), true, true, 0.5)
    self.BtnAdd:AddEventListener(handler(self, self.OnBtnAddClick))
    self.BtnReport:AddEventListener(handler(self, self.OnBtnReportClick))

    if self.GridTag then
        self.GridTag.gameObject:SetActiveEx(false)
    end
    if self.ListTag then
        self.ListTag.gameObject:SetActiveEx(false)
    end
    if self.ExpProgressBg then
        self.ExpProgressBg.gameObject:SetActiveEx(false)
    end

    ---@type UiObject[]
    self.GridTabList = {}
    self.IsLiked = false
end

function XUiGridDlcRelinkSettlementCharacter:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_LIKE_NOTIFY,
    }
end

function XUiGridDlcRelinkSettlementCharacter:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_RELINK_LIKE_NOTIFY then
        self:RefreshLikeBtn()
    end
end

---@param playerSettleResult XDlcRelinkPlayerSettleResult
function XUiGridDlcRelinkSettlementCharacter:Refresh(playerSettleResult, fixedScore)
    if not playerSettleResult then
        return
    end
    self.PlayerSettleResult = playerSettleResult

    -- 职业
    local occupationIcon = self._Control:GetCharacterOccupationIcon(playerSettleResult.CharacterId, playerSettleResult.StyleType)
    self.RImgIconCareer:SetRawImageEx(occupationIcon)
    -- 玩家头像
    XUiPlayerHead.InitPortrait(playerSettleResult.HeadPortraitId, playerSettleResult.HeadFrameId, self.Head)
    -- 名称
    self.TxtName.text = playerSettleResult.Name
    -- 角色评分
    self.TxtLv.text = playerSettleResult.TotalScore
    -- 角色图标
    local fashionId = XMVCA.XDlcRelink:GetCharacterFashionId(playerSettleResult.CharacterId)
    local characterIcon = XDataCenter.FashionManager.GetRoleCharacterBigImage(fashionId)
    self.RImgCharacter:SetRawImageEx(characterIcon)
    -- 分数
    self.TxtNum.text = fixedScore
    -- 刷新按钮
    self:RefreshBtnActive()
    -- 刷新点赞按钮
    self:RefreshLikeBtn()
end

--region 角色等级经验
function XUiGridDlcRelinkSettlementCharacter:RefreshExp()
    if XTool.UObjIsNil(self.ExpProgressBg) then
        return
    end
    if not self.PlayerSettleResult then
        self.ExpProgressBg.gameObject:SetActiveEx(false)
        return
    end
    self.ExpProgressBg.gameObject:SetActiveEx(true)

    local characterId = self.PlayerSettleResult.CharacterId
    local curLevel, curExp, needExp, isMax = self._Control:GetCharacterCurLevelInfo(characterId)
    -- 本局经验加成
    local addExp = self.PlayerSettleResult.IncrExp or 0

    -- 当前等级
    self.TxtCharacterLv.text = curLevel
    -- 满级
    if isMax or needExp <= 0 then
        self.TxtExp.text = self._Control:GetClientConfig("PlayerNextLevelDesc")
        self.TxtExpAdd.gameObject:SetActiveEx(false)
        self.ImgProgress.fillAmount = 1
        self.ImgProgressAdd.fillAmount = 1
        return
    end

    -- 等级经验 / 下一级经验
    self.TxtExp.text = string.format("%d/%d", curExp, needExp)
    self.TxtExpAdd.gameObject:SetActiveEx(addExp > 0)
    if addExp > 0 then
        self.TxtExpAdd.text = string.format("+%d", addExp)
    end

    -- 经验条进度
    local afterValue = curExp / needExp
    local beforeExp = curExp - addExp
    local beforeValue = beforeExp >= 0 and beforeExp / needExp or 0
    self.ImgProgressAdd.fillAmount = afterValue
    self.ImgProgress.fillAmount = beforeValue
end
--endregion

--region 战斗称号
function XUiGridDlcRelinkSettlementCharacter:RefreshTag(customData)
    if XTool.UObjIsNil(self.ListTag) then
        return
    end

    local tagIds = self._Control:GetBattleTitleIdsByCustomData(customData, self.PlayerSettleResult.PlayerId)
    if XTool.IsTableEmpty(tagIds) then
        self.ListTag.gameObject:SetActiveEx(false)
        return
    end

    self.ListTag.gameObject:SetActiveEx(true)
    for _, tagId in pairs(tagIds) do
        local grid = self.GridTabList[tagId]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridTag, self.ListTag)
            self.GridTabList[tagId] = grid
        end
        grid.gameObject:SetActiveEx(true)
        local tagName = self._Control:GetMedalTagName(tagId)
        grid:GetObject("BtnTag"):SetNameByGroup(0, tagName)
        grid:GetObject("BtnTag").enabled = false
        --grid:GetObject("BtnTag"):AddEventListener(function()
        --    if self.Parent and self.Parent.Parent and self.Parent.Parent.OnShowPanelDetail then
        --        self.Parent.Parent:OnShowPanelDetail(grid.transform, tagId)
        --    end
        --end)
    end

    local tagCount = XTool.GetTableCount(tagIds)
    for i = tagCount + 1, #self.GridTabList do
        local grid = self.GridTabList[i]
        if grid then
            grid.gameObject:SetActiveEx(false)
        end
    end
end
--endregion

function XUiGridDlcRelinkSettlementCharacter:RefreshBtnActive()
    local isSelf = self.PlayerSettleResult.PlayerId == XPlayer.Id
    self.BtnAdd.gameObject:SetActiveEx(not isSelf)
    self.BtnReport.gameObject:SetActiveEx(not isSelf)
end

function XUiGridDlcRelinkSettlementCharacter:RefreshLikeBtn()
    local likeCount = self._Control:GetPlayerLikeCount(self.PlayerSettleResult.PlayerId)
    local isSelf = self.PlayerSettleResult.PlayerId == XPlayer.Id
    self.BtnLike.gameObject:SetActiveEx(likeCount > 0 or not isSelf)
    self.BtnLike:SetNameByGroup(0, string.format("×%d", likeCount))
    self.BtnLike:SetDisable(likeCount > 0, not isSelf and not self.IsLiked)
end

function XUiGridDlcRelinkSettlementCharacter:SetTagBest(isBest)
    self.TagBest.gameObject:SetActiveEx(isBest)
    self.PanelTips.gameObject:SetActiveEx(not isBest)
end

function XUiGridDlcRelinkSettlementCharacter:OnBtnLikeClick()
    if not self.PlayerSettleResult then
        return
    end
    if self.PlayerSettleResult.PlayerId == XPlayer.Id then
        return
    end

    if not self.IsLiked then
        self._Control:RequestLike(self.PlayerSettleResult.PlayerId, function()
            self.IsLiked = true
            self:RefreshLikeBtn()
            self._Control:OpenCommonTipMsg(XUiHelper.GetText("DlcRoomAddLikeSuccess"))
        end)
    end
end

function XUiGridDlcRelinkSettlementCharacter:OnBtnAddClick()
    if not self.PlayerSettleResult then
        return
    end
    if self.PlayerSettleResult.PlayerId == XPlayer.Id then
        return
    end

    XDataCenter.SocialManager.ApplyFriend(self.PlayerSettleResult.PlayerId)
end

function XUiGridDlcRelinkSettlementCharacter:OnBtnReportClick()
    if not self.PlayerSettleResult then
        return
    end
    if self.PlayerSettleResult.PlayerId == XPlayer.Id then
        return
    end

    local data = {
        Id = self.PlayerSettleResult.PlayerId,
        TitleName = self.PlayerSettleResult.Name,
    }
    XLuaUiManager.Open("UiReport", data, nil, nil, XReportConfigs.EnterType.DlcMultiplayer)
end

return XUiGridDlcRelinkSettlementCharacter
