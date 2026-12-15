--v7
local XLevelScript100105Present = XDlcScriptManager.RegLevelPresentScript(100105, "XLevelScript100105Present")

---@param proxy StatusSyncFight.XFightScriptProxy
function XLevelScript100105Present:Ctor(proxy)
    self._proxy = proxy
    self.MODEL_NODE_NAME = "ModelCase"
    self._hiddenPlayerNpcUUID = 0
end

function XLevelScript100105Present:Init()
    self:HidePlayerModel()
end

---@param dt number
function XLevelScript100105Present:Update(dt)
    if self._hiddenPlayerNpcUUID == 0 then
        self:HidePlayerModel()
    end
end

function XLevelScript100105Present:Terminate()
    if self._hiddenPlayerNpcUUID ~= 0 then
        self._proxy:SetNpcJointActive(self._hiddenPlayerNpcUUID, self.MODEL_NODE_NAME, true)
        self._hiddenPlayerNpcUUID = 0
    end
end

function XLevelScript100105Present:HidePlayerModel()
    if self._hiddenPlayerNpcUUID ~= 0 then
        return
    end

    local proxy = self._proxy
    local playerNpcUUID = proxy:GetLocalPlayerNpcId()
    if playerNpcUUID == 0 then
        return
    end

    proxy:SetNpcJointActive(playerNpcUUID, self.MODEL_NODE_NAME, false)
    self._hiddenPlayerNpcUUID = playerNpcUUID
end

return XLevelScript100105Present
