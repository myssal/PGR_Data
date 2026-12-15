---@class XUiGridDlcRelinkRole : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkRole = XClass(XUiNode, "XUiGridDlcRelinkRole")

function XUiGridDlcRelinkRole:OnStart()
    if self.BtnDetail then
        self.BtnDetail:AddEventListener(handler(self, self.OnBtnDetailClick))
    end
end

---@param playerInfo XDlcRelinkFinalRankingRankPlayerInfo 玩家信息
function XUiGridDlcRelinkRole:Refresh(playerInfo)
    self.PlayerInfo = playerInfo
    if not self.PlayerInfo then
        return
    end

    self.TxtPlayerName.text = self.PlayerInfo.Name
    XUiPlayerHead.InitPortrait(self.PlayerInfo.HeadPortraitId, self.PlayerInfo.HeadFrameId, self.Head)
    if XTool.IsNumberValid(self.PlayerInfo.CharacterId) then
        self.StandIcon.gameObject:SetActiveEx(true)
        local fashionId = XMVCA.XDlcRelink:GetCharacterFashionId(self.PlayerInfo.CharacterId)
        self.StandIcon:SetRawImage(XDataCenter.FashionManager.GetFashionBigHeadIcon(fashionId))
    else
        self.StandIcon.gameObject:SetActiveEx(false)
    end
end

function XUiGridDlcRelinkRole:OnBtnDetailClick()
    if not self.PlayerInfo then
        return
    end
    if not self._Control:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.PlayerInfo.PlayerId)
end

return XUiGridDlcRelinkRole
