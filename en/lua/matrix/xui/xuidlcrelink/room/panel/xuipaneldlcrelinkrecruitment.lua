local XUiGridDlcRelinkRecruitmentMode = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkRecruitmentMode")

---@class XUiPanelDlcRelinkRecruitment : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupPlayerInvite
local XUiPanelDlcRelinkRecruitment = XClass(XUiNode, "XUiPanelDlcRelinkRecruitment")

local MAX_RECRUITMENT_SCORE = 99999

--region 生命周期
function XUiPanelDlcRelinkRecruitment:OnStart()
    ---@type XDlcRelinkRecruitmentDraft
    self.Draft = self._Control:GetRecruitmentRecord()
    self.MaxTextLength = self._Control:GetRecruitmentTextMaxLength()
    self.ScoreStep = self._Control:GetTonumberClientConfig("RecruitmentScoreStep")

    self.InputField.characterLimit = 0
    self.TxtSelect.characterLimit = 5
    self.TxtSelect.contentType = CS.UnityEngine.UI.InputField.ContentType.IntegerNumber
    self.GridMode.gameObject:SetActiveEx(false)

    self:RegisterUiEvents()
    self:InitDynamicTable()
    if self.Draft.Text == "" then
        self:RefreshRandomText()
    end
end

function XUiPanelDlcRelinkRecruitment:OnDestroy()
    self.InputField.onValueChanged:RemoveListener(self._OnTextChanged)
    self.InputField.onEndEdit:RemoveListener(self._OnTextEndEdit)
    self.TxtSelect.onEndEdit:RemoveListener(self._OnScoreEndEdit)
end
--endregion

--region 动态列表
function XUiPanelDlcRelinkRecruitment:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    ---@type XDynamicTableNormal
    self.DynamicTable = XDynamicTableNormal.New(self.PanelModeList)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkRecruitmentMode, self)
    self.DynamicTable:SetDelegate(self)
end

---@param grid XUiGridDlcRelinkRecruitmentMode
function XUiPanelDlcRelinkRecruitment:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:RefreshView(self.ModeList[index])
    end
end
--endregion

--region 字符处理
-- 去首尾空白
function XUiPanelDlcRelinkRecruitment:Trim(str)
    return string.gsub(str or "", "^%s*(.-)%s*$", "%1")
end
--endregion

--region 界面刷新
function XUiPanelDlcRelinkRecruitment:RefreshView()
    self:RefreshRecruitmentText(self.Draft.Text, self.Draft.IsCustomText)
    self:RefreshScore()
    self:RefreshChannelButtons()
    self:RefreshModeList()
    self:RefreshReleaseState()
end

---@param text string
---@param isCustom boolean
function XUiPanelDlcRelinkRecruitment:RefreshRecruitmentText(text, isCustom)
    self.Draft.Text = self:Trim(text)
    self.Draft.IsCustomText = isCustom
    self._IsUpdatingText = true
    self.InputField.text = self:Trim(text)
    self._IsUpdatingText = false
    self:RefreshTextLength()
end

function XUiPanelDlcRelinkRecruitment:RefreshTextLength()
    local length = self._Control:GetInputLength(self.Draft.Text)
    self.TxtNum.text = length
    self.TxtMaxNum.text = "/" .. self.MaxTextLength
    local color = self._Control:GetClientConfig("RecruitmentTextLengthColor", length > self.MaxTextLength and 2 or 1)
    self.TxtNum.color = XUiHelper.Hexcolor2Color(color)
end

function XUiPanelDlcRelinkRecruitment:RefreshRandomText()
    local texts = self._Control:GetClientConfigParams("RecruitmentPresetTexts")
    local textCount = #texts
    local lastIndex = self._LastRandomTextIndex
    local index
    if lastIndex and textCount > 1 then
        -- 从剩余索引中随机，再跳过上一次选中的位置。
        index = math.random(textCount - 1)
        if index >= lastIndex then
            index = index + 1
        end
    else
        index = math.random(textCount)
    end
    self._LastRandomTextIndex = index
    self:RefreshRecruitmentText(texts[index], false)
end

function XUiPanelDlcRelinkRecruitment:RefreshScore()
    self.Draft.Score = math.min(self.Draft.Score, MAX_RECRUITMENT_SCORE)
    self.TxtSelect.text = self.Draft.Score
end

function XUiPanelDlcRelinkRecruitment:RefreshChannelButtons()
    local isWorldOpen = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.World)
    local isGuildOpen = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Guild)
    self.BtnWorld.gameObject:SetActiveEx(isWorldOpen)
    self.BtnGuild.gameObject:SetActiveEx(isGuildOpen)
    self.BtnWorld:SetButtonState(self.Draft.ToWorld and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    self.BtnGuild:SetButtonState(self.Draft.ToGuild and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiPanelDlcRelinkRecruitment:RefreshModeList()
    ---@type { SubMode: number, LevelId: number, ChapterId: number }[]
    self.ModeList = self._Control:GetRecruitmentModeList()
    local isSelectedValid = false
    for _, mode in ipairs(self.ModeList) do
        if self:IsModeSelected(mode) then
            isSelectedValid = true
        end
    end
    -- 清空失效选择
    if not isSelectedValid then
        self.Draft.SubMode = nil
        self.Draft.LevelId = 0
    end
    self.DynamicTable:SetDataSource(self.ModeList)
    self.DynamicTable:ReloadDataASync()
end

function XUiPanelDlcRelinkRecruitment:RefreshReleaseState()
    local cooldown = self._Control:GetRecruitmentCooldown()
    self.BtnRelease:SetDisable(cooldown > 0 or not self._Control:CanPublishRecruitment())
    self.BtnRelease:SetName(cooldown > 0 and string.format(self._Control:GetClientConfig("RecruitmentReleaseCooldown"), cooldown) or self._Control:GetClientConfig("RecruitmentRelease"))
end
--endregion

--region 关卡选择
---@param mode { SubMode: number, LevelId: number }
---@return boolean
function XUiPanelDlcRelinkRecruitment:IsModeSelected(mode)
    return self.Draft.SubMode == mode.SubMode and self.Draft.LevelId == mode.LevelId
end

---@param mode { SubMode: number, LevelId: number }
function XUiPanelDlcRelinkRecruitment:OnSelectMode(mode)
    if not self._Control:CanPublishRecruitment() then
        self.Parent:RefreshInviteIdentity()
        return
    end
    self.Draft.SubMode = mode.SubMode
    self.Draft.LevelId = mode.LevelId
    for _, grid in pairs(self.DynamicTable:GetGrids()) do
        grid:RefreshSelected()
    end
end
--endregion

--region 按钮
function XUiPanelDlcRelinkRecruitment:RegisterUiEvents()
    self.BtnRandom:AddEventListener(handler(self, self.OnBtnRandomClick))
    self.BtnAddSelect:AddEventListener(handler(self, self.OnBtnAddSelectClick))
    self.BtnMinusSelect:AddEventListener(handler(self, self.OnBtnMinusSelectClick))
    self.BtnWorld:AddEventListener(handler(self, self.OnBtnWorldClick))
    self.BtnGuild:AddEventListener(handler(self, self.OnBtnGuildClick))
    self.BtnRelease:AddEventListener(handler(self, self.OnBtnReleaseClick))
    self._OnTextChanged = handler(self, self.OnTextChanged)
    self._OnTextEndEdit = handler(self, self.OnTextEndEdit)
    self._OnScoreEndEdit = handler(self, self.OnScoreEndEdit)
    self.InputField.onValueChanged:AddListener(self._OnTextChanged)
    self.InputField.onEndEdit:AddListener(self._OnTextEndEdit)
    self.TxtSelect.onEndEdit:AddListener(self._OnScoreEndEdit)
end

---@param text string
function XUiPanelDlcRelinkRecruitment:OnTextChanged(text)
    if self._IsUpdatingText then
        return
    end
    self.Draft.Text = self:Trim(text)
    self.Draft.IsCustomText = true
    self:RefreshTextLength()
end

---@param text string
function XUiPanelDlcRelinkRecruitment:OnTextEndEdit(text)
    if not string.find(text, "%S") then
        self:RefreshRandomText()
    end
end

---@param text string
function XUiPanelDlcRelinkRecruitment:OnScoreEndEdit(text)
    self.Draft.Score = self._Control:NormalizeRecruitmentScore(text)
    self:RefreshScore()
end

function XUiPanelDlcRelinkRecruitment:OnBtnRandomClick()
    self:RefreshRandomText()
end

function XUiPanelDlcRelinkRecruitment:OnBtnAddSelectClick()
    self:OnScoreEndEdit(self.TxtSelect.text)
    if self.Draft.Score >= MAX_RECRUITMENT_SCORE then
        self._Control:OpenCommonTipText("RecruitmentScoreMaxTips")
        return
    end
    self.Draft.Score = self._Control:NormalizeRecruitmentScore(self.Draft.Score + self.ScoreStep)
    self:RefreshScore()
end

function XUiPanelDlcRelinkRecruitment:OnBtnMinusSelectClick()
    self:OnScoreEndEdit(self.TxtSelect.text)
    if self.Draft.Score <= 0 then
        self._Control:OpenCommonTipText("RecruitmentScoreMinTips")
        return
    end
    self.Draft.Score = self._Control:NormalizeRecruitmentScore(self.Draft.Score - self.ScoreStep)
    self:RefreshScore()
end

function XUiPanelDlcRelinkRecruitment:OnBtnWorldClick()
    self.Draft.ToWorld = self.BtnWorld:GetToggleState()
end

function XUiPanelDlcRelinkRecruitment:OnBtnGuildClick()
    self.Draft.ToGuild = self.BtnGuild:GetToggleState()
end

function XUiPanelDlcRelinkRecruitment:OnBtnReleaseClick()
    self:OnTextEndEdit(self.InputField.text)
    self:OnScoreEndEdit(self.TxtSelect.text)
    local draft = XTool.CloneEx(self.Draft)
    self._Control:RequestPublishRecruitment(draft, function()
        if XTool.UObjIsNil(self.GameObject) or not self:IsNodeShow() then
            return
        end
        self._Control:OpenCommonTipText("RecruitmentPublishSuccess")
        self.Parent:Close()
    end)
    self:RefreshReleaseState()
end
--endregion

return XUiPanelDlcRelinkRecruitment
