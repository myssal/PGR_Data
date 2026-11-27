---@class XUiGridDlcRelinkCharacterLevelUpTalent : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacterLevelUpTalent = XClass(XUiNode, "XUiGridDlcRelinkCharacterLevelUpTalent")

--- 刷新天赋点提升
---@param talentPoint number 获得的天赋点
function XUiGridDlcRelinkCharacterLevelUpTalent:Refresh(talentPoint)
    if self.TxtTalentName then
        self.TxtTalentName.text = self._Control:GetClientConfig("CharacterLevelUpTalentPointName")
    end
    if self.TxtTalent then
        self.TxtTalent.text = talentPoint
    end
    if self.ImgIconTalent then
        local icon = self._Control:GetClientConfig("CharacterTalentPointIcon")
        if not string.IsNilOrEmpty(icon) then
            self.ImgIconTalent:SetSprite(icon)
        end
    end
end

return XUiGridDlcRelinkCharacterLevelUpTalent
