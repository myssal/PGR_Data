-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightNarrateView : XUiNode 解说词视图（当前句常驻，新句出现时旧句进销毁池自生自灭）
---@field PanelNarrateCellView1 UiObject 解说词条目模板（第二个运行时克隆）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
local XUiRaceFightNarrateView = XClass(XUiNode, "XUiRaceFightNarrateView")

function XUiRaceFightNarrateView:OnStart()
    local XUiRaceFightNarrateCellView = require("XUi/XUiRace/FightMain/Narrate/XUiRaceFightNarrateCellView")
    local cell1 = XUiRaceFightNarrateCellView.New(self.PanelNarrateCellView1, self)
    --第二个格子：克隆模板（prefab 只有一个节点）
    local go = CS.UnityEngine.Object.Instantiate(self.PanelNarrateCellView1, self.PanelNarrateCellView1.transform.parent)
    local cell2 = XUiRaceFightNarrateCellView.New(go, self)
    cell1:Close()
    cell2:Close()
    ---@type XUiRaceFightNarrateCellView[]
    self._IdleCells = { cell1, cell2 } --非活跃池（空闲格，_PlayOne 从这里捞）
    self._ActiveCells = {}             --活跃池（当前句；常驻模型下最多 1 个）
    self._CurCueId = nil               --最近一次播放的语音 Id，用于换句或退出时停播
end

function XUiRaceFightNarrateView:OnEnable()
    self:_SetEvent(true)
    -- 补播：倒计时/开赛瞬间父链未激活时暂存的解说，等面板显示后补上（OnEnable 时父链必可见）
    local pending = self._PendingConfig
    self._PendingConfig = nil
    if pending then
        self:_PlayOne(pending)
    end
end

function XUiRaceFightNarrateView:OnDisable()
    self:_SetEvent(false)
    self:_ClearNarrate()
end

function XUiRaceFightNarrateView:OnDestroy()
    self:_StopNarrateAudio()
    self._IdleCells = nil
    self._ActiveCells = nil
    self._LeavingCell = nil
end

---region event

---监听时间轴解说事件
---@param flag boolean
function XUiRaceFightNarrateView:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_TIMELINE_NARRATE, self._OnTimelineNarrate, self)
    else
        self._Control:RemoveEventListener(EventId.EVENT_TIMELINE_NARRATE, self._OnTimelineNarrate, self)
    end
end

---时间轴解说事件（FightControl:_DispatchTimelineEvents 派发；单一消费源，避免与分发器双查表）
---@param co XTableRaceTimeline Type=2 的时间轴条目
function XUiRaceFightNarrateView:_OnTimelineNarrate(co)
    if co and co.Type == XMVCA.XRace.Enum.TimelineType.Narrate then
        self:_PlayOne(co)
    end
end

---endregion

---region 播放接口


---自身是否可见：activeInHierarchy 会一路检查整条父链（PanelRaceMatch 在倒计时/等待态隐藏时这里就是 false），
---所以判断自己即可——self.GameObject 就是 PanelNarrateView 节点，不需要绕到 Parent.PanelNarrateView（同一个节点）
---@return boolean
function XUiRaceFightNarrateView:IsVisible()
    return self.GameObject ~= nil and self.GameObject.activeInHierarchy
end

---@param config XTableRaceTimeline
function XUiRaceFightNarrateView:_PlayOne(config)
    if not config then
        return
    end

    -- 兼容：解说视图 PanelNarrateView 挂在 PanelRaceMatch（比赛 UI 容器）下，倒计时(CountDown)/等待(Wait) 态该容器隐藏。
    -- 此时对 cell 做 SetActive(true)，activeInHierarchy 仍为 false，触发框架 XUiNode 校验报错。
    -- 自身不可见时暂存这一条，等 OnEnable（容器切到 Matching 显示）时补播，既不报错也不丢解说。
    if not self:IsVisible() then
        self._PendingConfig = config
        return
    end

    local cell = table.remove(self._IdleCells)
    if not cell then
        cell = self._LeavingCell
        if not cell then
            return
        end
        self._LeavingCell = nil
        cell:Hide()
    end

    local oldCell = table.remove(self._ActiveCells)
    if oldCell then
        self._LeavingCell = oldCell
        oldCell:PlayDestroyAnim(self._OnCellMoveUpFinished, self)
    end

    --timeline 表无 Name 列（旧 Narrate 表语义），无值时兜底空串
    cell:Show(config.Name or "", config.Text)
    self._ActiveCells[#self._ActiveCells + 1] = cell
    self:_PlayNarrateAudio(config.CueId)
end

function XUiRaceFightNarrateView:_OnCellMoveUpFinished(cell)
    if self._LeavingCell ~= cell then
        return
    end
    self._LeavingCell = nil
    self._IdleCells[#self._IdleCells + 1] = cell
end

---endregion

---播放解说语音
---@param cueId number
function XUiRaceFightNarrateView:_PlayNarrateAudio(cueId)
    self:_StopNarrateAudio()
    if not XTool.IsNumberValid(cueId) or cueId <= 0 then
        return
    end
    self._CurCueId = cueId
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, cueId)
end

function XUiRaceFightNarrateView:_StopNarrateAudio()
    if self._CurCueId then
        XLuaAudioManager.StopAudioByCueId(self._CurCueId)
        self._CurCueId = nil
    end
end

---停语音并回收当前字幕和退场字幕
function XUiRaceFightNarrateView:_ClearNarrate()
    self:_StopNarrateAudio()
    local leavingCell = self._LeavingCell
    self._LeavingCell = nil
    if leavingCell then
        leavingCell:Hide()
        self._IdleCells[#self._IdleCells + 1] = leavingCell
    end
    for i = #self._ActiveCells, 1, -1 do
        local cell = table.remove(self._ActiveCells, i)
        cell:Hide()
        self._IdleCells[#self._IdleCells + 1] = cell
    end
end

return XUiRaceFightNarrateView
