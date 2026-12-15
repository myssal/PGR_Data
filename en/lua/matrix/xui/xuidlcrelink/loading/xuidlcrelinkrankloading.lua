local FULL_PROGRESS = 100

---@class XUiDlcRelinkRankLoading : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkRankLoading = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkRankLoading")

function XUiDlcRelinkRankLoading:OnEnable()
    self:InitProgress()
    self.ImgBar.fillAmount = 0
    self:RefreshLoadingText()
end

function XUiDlcRelinkRankLoading:InitProgress()
    self._PlayerProgress = {}
    self._PlayerCount = 0

    local fightBeginData = XMVCA.XDlcRoom:GetFightBeginData()
    local worldData = not fightBeginData:IsWorldClear() and fightBeginData:GetWorldData() or nil
    if not worldData then
        XLog.Error("XUiDlcRelinkRankLoading:InitProgress error: worldData is nil")
        return
    end

    -- 使用本场战斗阵容，不使用可能已重建的大厅房间成员。
    local playerDataList = worldData:GetPlayerDataList()
    self._PlayerCount = #playerDataList
    for _, playerData in ipairs(playerDataList) do
        self._PlayerProgress[playerData:GetPlayerId()] = 0
    end
end

function XUiDlcRelinkRankLoading:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_FIGHT_LOADING,
        XEventId.EVENT_DLC_SELF_RECONNECT_LOADING_PROCESS,
    }
end

function XUiDlcRelinkRankLoading:OnNotify(event, ...)
    local args = { ... }
    self:RefreshProgress(args[1], args[2])
end

---@param playerId number
---@param progress number 玩家加载进度，取值为 0~100 的整数
function XUiDlcRelinkRankLoading:RefreshProgress(playerId, progress)
    local currentProgress = self._PlayerProgress[playerId]
    if currentProgress == nil then
        return
    end

    progress = math.max(currentProgress, math.min(progress, FULL_PROGRESS))
    self._PlayerProgress[playerId] = progress
    if playerId == XPlayer.Id then
        self.ImgBar.fillAmount = progress / FULL_PROGRESS
    end
    self:RefreshLoadingText()
end

function XUiDlcRelinkRankLoading:RefreshLoadingText()
    local selfProgress = self._PlayerProgress[XPlayer.Id] or 0
    self.TxtProgress.text = XUiHelper.FormatText("{0}%", math.floor(selfProgress))
    if selfProgress < FULL_PROGRESS then
        self.TxtLoading.text = self._Control:GetClientConfig("RankLoadingText")
        return
    end

    local completedCount = 0
    for _, progress in pairs(self._PlayerProgress) do
        if progress >= FULL_PROGRESS then
            completedCount = completedCount + 1
        end
    end
    self.TxtLoading.text = string.format(self._Control:GetClientConfig("RankLoadingWaitPlayersText"), completedCount, self._PlayerCount)
end

return XUiDlcRelinkRankLoading
