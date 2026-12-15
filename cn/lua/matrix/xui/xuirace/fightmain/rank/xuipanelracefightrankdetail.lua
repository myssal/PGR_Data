---@class XRaceRankInfo 完赛排名条目数据（本面板内部过程数据）
---@field Rank number 名次
---@field CharacterId number|nil 完赛角色Id
---@field PassTime number|nil 完赛用时（毫秒）
---@field AddTime number|nil 第一名完赛用时（第一名自身为 0）

---@class XUiPanelRaceFightRankDetail : XUiNode 完赛排名/赛中排名快照展示面板
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
---@field private _Scene XRaceScene
---@field private _RankUI table[] 排名行 UiCache 条目
---@field private _rankData XRaceRankInfo[] 完赛排名数据
---@field private _rankFinishCount number 已完赛条数（C# 冲线推进）
---@field private _SortItems table<number, table> 赛中名次排序过程缓冲（table.clear 复用）
---@field private _LiveActorIds number[] 实时名次结果缓冲（复用表，仅当次调用内有效）
local XUiPanelRaceFightRankDetail = XClass(XUiNode, "XUiPanelRaceFightRankDetail")

-- 距离降序比较（实时名次用；文件级复用，避免闭包）
local function SortItemMore(a, b)
    return a.Distance > b.Distance
end

--region 生命周期

function XUiPanelRaceFightRankDetail:OnStart()
    local SceneIds = require("XModule/XScene/XScene/XLuaSceneDefine").SceneIds
    self._Scene = XMVCA.XScene:GetScene(SceneIds.XRaceScene)
    self._RankUI = {}
    self._rankFinishCount = 0
    self._rankData = {}
    self._SortItems = {}
    self._LiveActorIds = {}
    local XUiStaggerInvoker = require("XUi/XUiCommon/XUiStaggerInvoker")
    self._RankEnterInvoker = XUiStaggerInvoker.New(self, 50, function(row)
        row:PlayAnimation("GridEnable")
    end, function(row)
        row:PlayAnimation("GridEnable")
        row:StopAnimation("GridEnable", true, true)
    end, nil, "RaceFightLiveRankEnter")
end

function XUiPanelRaceFightRankDetail:OnDisable()
    self._IsShowingLiveRank = false
    self:_StopRankEnter()
end

function XUiPanelRaceFightRankDetail:OnDestroy()
    self:_StopRankEnter()
    self._Scene = nil
    self._RankUI = nil
    self._rankData = nil
    self._SortItems = nil
    self._LiveActorIds = nil
end

--endregion

---初始化本局排名行占位（进场由 Main 调用）
---@param count number 参赛人数
function XUiPanelRaceFightRankDetail:InitRace(count)
    for i = 1, count do
        self._rankData[i] = {
            Rank = i,
        }
    end
end

---选中机位变化（随选中角色驱动显示）
---@param index number 1 基赛道索引
---@param characterId number 角色Id
function XUiPanelRaceFightRankDetail:SelectIndex(index, characterId)
    if self._index == index then
        return
    end
    self._index = index
    self._characterId = characterId
    self:UpdateRank(index)
end

---刷新完赛排名（默认显示：选中角色完赛/导播强制时展示，否则收起）
---@param selectIndex number|nil 当前选中索引
---@param skipAnim boolean|nil 跳过进场动画
---@param isShowForce boolean|nil 强制显示（导播/触发场景）
function XUiPanelRaceFightRankDetail:UpdateRank(selectIndex, skipAnim, isShowForce)
    if self._IsShowingLiveRank then
        return
    end
    local XRaceEnum = XMVCA.XRace.Enum
    local isShow = isShowForce or false
    local rankCount = self._Scene:GetRankFinishCount()
    if rankCount ~= self._rankFinishCount then
        local rankData = self._Scene:GetRankData()
        local minGapMs = XRaceEnum.MinRankPassTimeGapMs
        local add = 0
        local prevPassTime = nil
        for i = 0, rankData.Count - 1 do
            local data = rankData[i]
            local rankInfo = self._rankData[i + 1] or {}
            local passTime = data.PassTime
            if passTime and passTime >= 0 then
                if prevPassTime and passTime < prevPassTime + minGapMs then
                    passTime = prevPassTime + minGapMs
                end
                prevPassTime = passTime
            end
            rankInfo.CharacterId = data.CharacterId
            rankInfo.Rank = data.Rank
            rankInfo.PassTime = passTime
            rankInfo.AddTime = add
            if add == 0 then
                add = passTime
            end
        end
        self._rankFinishCount = rankCount
    end

    if not isShow then
        for i = 1, #self._rankData do
            local rankData = self._rankData[i]
            if self._rankFinishCount >= rankData.Rank and rankData.CharacterId == self._characterId then
                isShow = true
                break
            end
        end
    end

    if isShow then
        self:_ShowInfo(isShow, selectIndex, skipAnim)
        XTool.UpdateDynamicItemByUiCache(self._RankUI, self._rankData, self.GridRankData.transform.parent, nil, self)
        for i = 1, #self._RankUI do
            local rankInfo = self._rankData[i]
            local ui = self._RankUI[i]
            if self._rankFinishCount >= i and rankInfo.CharacterId and rankInfo.AddTime then
                local finishTime = math.floor(rankInfo.PassTime)
                local firstFinishTime = math.floor(rankInfo.AddTime)
                ui.TxtTime01.text = self._Control:GetPassTimeStr(finishTime)
                if rankInfo.AddTime > 0 then
                    ui.TxtTime02.text = "+" .. self._Control:GetPassTimeStr(finishTime - firstFinishTime)
                else
                    ui.TxtTime02.text = ""
                end

                local characterCfg = self._Control:GetRaceCharacterById(rankInfo.CharacterId)
                ui.RImgHead:SetRawImage(characterCfg.Icon)
                ui.TxtName.text = characterCfg.Name
                self:_RefreshTeamColor(ui, rankInfo.CharacterId, XRaceEnum)

                ui.PanelDetail.gameObject:SetActive(true)
                ui.PanelNone.gameObject:SetActive(false)
            else
                ui.PanelDetail.gameObject:SetActive(false)
                ui.PanelNone.gameObject:SetActive(true)
            end
            ui.ImgRank:SetSprite(self._Control:GetClientConfig("RankNumIcon" .. i))
            ui.ImgRankBg:SetSprite(self._Control:GetConfigControl():GetFightRankBackground(i))
        end
    else
        self:_StopRankEnter()
        if #self._RankUI > 0 then
            XTool.UpdateDynamicItemByUiCache(self._RankUI, table.empty, self.GridRankData.transform.parent, nil, self)
        end
        self:_ShowInfo(isShow, selectIndex, skipAnim)
    end
end

---进入赛中排名展示（timeline 触发，由 Main 调用）
---冻结快照语义（系统文档4.5）：以呼出瞬间的排名为准，展示期间不随名次变化刷新
function XUiPanelRaceFightRankDetail:ShowLiveRank()
    self._IsShowingLiveRank = false
    self:_StopRankEnter()
    local actorIds = self:_GetLiveRankActorIds()
    if actorIds then
        self:UpdateLiveRank(actorIds)
    else
        self:UpdateRank(-1, nil, true)
    end
    self._IsShowingLiveRank = true
    self:_PlayRankEnter(actorIds and #actorIds or #self._rankData)
end

function XUiPanelRaceFightRankDetail:ShowFinishRank(selectIndex)
    self._IsShowingLiveRank = false
    self:_StopRankEnter()
    self:Open()
    self:UpdateRank(selectIndex, true, true)
    self:_PlayRankEnter(#self._rankData)
end

function XUiPanelRaceFightRankDetail:_PlayRankEnter(count)
    if count == 0 then
        return
    end
    local rows = {}
    for i = 1, count do
        rows[i] = self._RankUI[i]
    end
    self._RankEnterRows = rows
    self._RankEnterInvoker:Play(rows)
end

function XUiPanelRaceFightRankDetail:_StopRankEnter()
    local rows = self._RankEnterRows
    if not rows then
        return
    end
    self._RankEnterRows = nil
    self._RankEnterInvoker:Reset()
    for _, row in ipairs(rows) do
        if row:IsValid() then
            row:StopAnimation("GridEnable", true, false)
            row:ForceSkipToEndAnimation("GridEnable")
        end
    end
end

---结束赛中排名展示：恢复默认显示
function XUiPanelRaceFightRankDetail:EndLiveRank()
    self._IsShowingLiveRank = false
    self:_StopRankEnter()
    self:UpdateRank(self._Control:GetFightControl():GetSelectedIndex())
end

---按传入名次序显示全部行（数据源已排序；无完赛时间列）
---@param actorIds number[] 按名次排序的角色Id（1 基名次序）
function XUiPanelRaceFightRankDetail:UpdateLiveRank(actorIds)
    local XRaceEnum = XMVCA.XRace.Enum
    self:_ShowInfo(true, -1, false)
    XTool.UpdateDynamicItemByUiCache(self._RankUI, actorIds, self.GridRankData.transform.parent, nil, self)
    for i = 1, #self._RankUI do
        local ui = self._RankUI[i]
        local characterId = actorIds[i]
        local characterCfg = characterId and self._Control:GetRaceCharacterById(characterId)
        if characterCfg then
            ui.TxtTime01.text = ""
            ui.TxtTime02.text = ""
            ui.RImgHead:SetRawImage(characterCfg.Icon)
            ui.TxtName.text = characterCfg.Name
            self:_RefreshTeamColor(ui, characterId, XRaceEnum)
            ui.PanelDetail.gameObject:SetActive(true)
            ui.PanelNone.gameObject:SetActive(false)
        else
            ui.PanelDetail.gameObject:SetActive(false)
            ui.PanelNone.gameObject:SetActive(true)
        end
        ui.ImgRank:SetSprite(self._Control:GetClientConfig("RankNumIcon" .. i))
        ui.ImgRankBg:SetSprite(self._Control:GetConfigControl():GetFightRankBackground(i))
    end
end

---按当前帧距离降序计算名次序（过程缓冲 table.clear 复用）
---⚠️ 返回的是复用表：仅限当次调用内使用，不可跨帧持有
---@return number[]|nil 帧数据未就绪时返回 nil
function XUiPanelRaceFightRankDetail:_GetLiveRankActorIds()
    local frameData = self._Control:GetFightControl():GetCurFrameDataLua()
    if not frameData or not frameData:GetIsReady() then
        return nil
    end
    local count = frameData:GetActorCount()
    local items = self._SortItems
    table.clear(items)
    for i = 1, count do
        items[i] = {
            Id = frameData:GetActorId(i),
            Distance = frameData:GetActorDistance(i),
        }
    end
    table.sort(items, SortItemMore)
    local actorIds = self._LiveActorIds
    table.clear(actorIds)
    for i = 1, count do
        actorIds[i] = items[i].Id
    end
    return actorIds
end

---行队伍底板染色（红/蓝，无队伍跳过）
---@param ui table UiCache 行条目
---@param characterId number
---@param XRaceEnum XRaceEnum
function XUiPanelRaceFightRankDetail:_RefreshTeamColor(ui, characterId, XRaceEnum)
    local teamColor = self._Control:GetTeamColorByCharacterId(characterId)
    ui.ImgBg.color = teamColor
end

---面板显隐与进场动画控制
---@param isShow boolean
---@param selectIndex number|nil 选中索引（变化时播进场动画）
---@param skipAnim boolean|nil
function XUiPanelRaceFightRankDetail:_ShowInfo(isShow, selectIndex, skipAnim)
    if isShow then
        if self._selectIndex ~= selectIndex then
            if not skipAnim then
                self.Parent:PlayRaceDataEnable()
            end
            self._selectIndex = selectIndex
        end
    else
        self._selectIndex = nil
    end
    self.GameObject:SetActive(isShow)
end

return XUiPanelRaceFightRankDetail
