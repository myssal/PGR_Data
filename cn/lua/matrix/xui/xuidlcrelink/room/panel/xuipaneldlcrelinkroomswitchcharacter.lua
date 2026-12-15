local XUiGridDlcRelinkRoomSwitchCharacter = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkRoomSwitchCharacter")

---@class XUiPanelDlcRelinkRoomSwitchCharacter : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkRoom
local XUiPanelDlcRelinkRoomSwitchCharacter = XClass(XUiNode, "XUiPanelDlcRelinkRoomSwitchCharacter")

function XUiPanelDlcRelinkRoomSwitchCharacter:OnStart()
    self.GridCharacter.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkRoomSwitchCharacter[]
    self.CharacterGridList = {}
end

function XUiPanelDlcRelinkRoomSwitchCharacter:GetCurrentCharacterId()
    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    local member = team and team:GetSelfMember()
    return member and member:GetCharacterId() or 0
end

function XUiPanelDlcRelinkRoomSwitchCharacter:Refresh()
    local characterIds = self._Control:GetCharacterIdList()
    if XTool.IsTableEmpty(characterIds) then
        return
    end

    local curCharacterId = self:GetCurrentCharacterId()
    for index, characterId in ipairs(characterIds) do
        local grid = self.CharacterGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridCharacter, self.Content)
            grid = XUiGridDlcRelinkRoomSwitchCharacter.New(go, self, handler(self, self.OnCharacterClick))
            self.CharacterGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(characterId)
        grid:SetNow(characterId == curCharacterId)
    end

    -- 多余的格子隐藏
    for i = #characterIds + 1, #self.CharacterGridList do
        self.CharacterGridList[i]:Close()
    end
end

-- 刷新上阵标记
function XUiPanelDlcRelinkRoomSwitchCharacter:RefreshSelectState()
    local curCharacterId = self:GetCurrentCharacterId()
    for _, grid in ipairs(self.CharacterGridList) do
        grid:SetNow(grid:GetCharacterId() == curCharacterId)
    end
end

-- 点击卡片：选中并换为上阵
---@param characterId number
function XUiPanelDlcRelinkRoomSwitchCharacter:OnCharacterClick(characterId)
    if not XTool.IsNumberValid(characterId) then
        return
    end
    -- 检查角色是否解锁
    local isUnlock, desc = self._Control:CheckCharacterUnlock(characterId)
    if not isUnlock then
        self._Control:OpenCommonTipMsg(desc)
        return
    end
    -- 已是上阵角色无需重复请求
    if characterId == self:GetCurrentCharacterId() then
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestSwitchBattleCharacter(characterId, function()
        self:RefreshSelectState()
    end)
end

return XUiPanelDlcRelinkRoomSwitchCharacter
