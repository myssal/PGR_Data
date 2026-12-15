local XUiPanelNameplate = require("XUi/XUiNameplate/XUiPanelNameplate")

---@class XUiPanelWorldChatMyRelinkItem : XUiNode
---@field Parent XUiPanelChatContent
local XUiPanelWorldChatMyRelinkItem = XClass(XUiNode, "XUiPanelWorldChatMyRelinkItem")

--region 生命周期
function XUiPanelWorldChatMyRelinkItem:OnStart()
    self:RegisterUiEvents()
    self.TxtWord.supportRichText = false
    self._DefaultTagColor = self.ImgTag.color
    local prefab = self.PanelMsg:Find("PanelName"):LoadPrefab(XMedalConfigs.XNameplatePanelPath)
    self.UiPanelNameplate = XUiPanelNameplate.New(prefab, self)
end
--endregion

--region 界面刷新
---@param chatData XChatData
function XUiPanelWorldChatMyRelinkItem:Refresh(chatData)
    self.ChatContent = chatData
    self.SenderId = chatData.SenderId
    self.CreateTime = chatData.CreateTime
    ---@type XDlcRoomRecruitInfo
    self.RecruitmentData = chatData.DlcRoomRecruitInfo
    self:RefreshView()
end

function XUiPanelWorldChatMyRelinkItem:RefreshView()
    self:RefreshRecruitment(self.RecruitmentData)
    self:RefreshSender(self.ChatContent)
end

---@param recruitmentData XDlcRoomRecruitInfo
function XUiPanelWorldChatMyRelinkItem:RefreshRecruitment(recruitmentData)
    local display = XMVCA.XDlcRelink:GetRecruitmentChatDisplay(recruitmentData.World, recruitmentData.Level, recruitmentData.SubMode)
    self.RImgBoss:SetRawImageEx(display.Icon)
    self.TxtTitle.text = XMVCA.XDlcRelink:GetRecruitmentTeamTitleText()
    self.TxtNum.text = string.format(XMVCA.XDlcRelink:GetRecruitmentTeamCountText(), recruitmentData.CurNum, recruitmentData.MaxNum)
    self.TxtTag.text = display.Tag
    self.ImgTag.color = display.TagColor and XUiHelper.Hexcolor2Color(display.TagColor) or self._DefaultTagColor
    local hasAbilityLimit = recruitmentData.AbilityLimit > 0
    self.ImgScore.gameObject:SetActiveEx(hasAbilityLimit)
    self.TxtScore.text = hasAbilityLimit and string.format(XMVCA.XDlcRelink:GetRecruitmentScoreText(), recruitmentData.AbilityLimit) or ""
    self.TxtWord.text = recruitmentData.Title
end

---@param chatData XChatData
function XUiPanelWorldChatMyRelinkItem:RefreshSender(chatData)
    self.TxtName.text = chatData.NickName
    --self.TxtNameGuild.text = chatData.GuildName
    ---@type XUiCommonPlayerHead
    self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Head, self, self.CommonPlayerHead, chatData.Icon, chatData.HeadFrameId, chatData.SenderId ~= XPlayer.Id)
    self:RefreshMedal(chatData.CurrMedalId)
    self:RefreshNameplate(chatData.NameplateId)
end

---@param medalId number
function XUiPanelWorldChatMyRelinkItem:RefreshMedal(medalId)
    local hasMedal = XTool.IsNumberValid(medalId)
    self.ImgMedalIcon.gameObject:SetActiveEx(hasMedal)
    if not hasMedal then
        return
    end
    local medalConfig = XMedalConfigs.GetMeadalConfigById(medalId)
    self.ImgMedalIcon:SetRawImageEx(medalConfig.MedalIcon)
end

---@param nameplateId number
function XUiPanelWorldChatMyRelinkItem:RefreshNameplate(nameplateId)
    local hasNameplate = XTool.IsNumberValid(nameplateId)
    self.UiPanelNameplate.GameObject:SetActiveEx(hasNameplate)
    if hasNameplate then
        self.UiPanelNameplate:UpdateDataById(nameplateId)
    end
end
--endregion

--region 按钮
function XUiPanelWorldChatMyRelinkItem:RegisterUiEvents()
    self.BtnEnter:AddEventListener(handler(self, self.OnBtnEnterClick), true, true, 0.5)
    XUiHelper.RegisterClickEvent(self, self.BtnView, self.OnBtnViewClick)
end

function XUiPanelWorldChatMyRelinkItem:OnBtnEnterClick()
    XMVCA.XDlcRelink:RequestJoinRecruitment(self.RecruitmentData, function()
        if XDataCenter.GuildDormManager.GetIsRunning() then
            XLuaUiManager.SafeClose("UiGuildDormMain")
        end
        XLuaUiManager.SafeClose("UiChatServeMain")
    end)
end

function XUiPanelWorldChatMyRelinkItem:OnBtnViewClick()
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.SenderId, nil, nil, self.ChatContent)
end
--endregion

return XUiPanelWorldChatMyRelinkItem
