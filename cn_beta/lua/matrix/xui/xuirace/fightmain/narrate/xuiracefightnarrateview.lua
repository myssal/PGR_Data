-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightNarrateView : XUiNode 解说词视图（当前句常驻，新句出现时旧句进销毁池自生自灭）
---@field PanelNarrateCellView1 UiObject 解说词条目模板（第二个运行时克隆）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
local XUiRaceFightNarrateView = XClass(XUiNode, "XUiRaceFightNarrateView")

--region TODO
-- TODO A（后端时间轴下发）：时间轴为纯后端表（防解包），正式数据源待后端协议确定；
--   当前由 FightControl 逐帧消费 RaceTimeline 客户端调试占位表（统一三 Type：1镜头/2解说/3排名展示），
--   经 EVENT_TIMELINE_NARRATE 事件派发，本 View 监听该事件播 Type=2；后端接入后替换为真实来源。
-- TODO C（过渡动效）：当前为临时 Tween 实现——进场透明度 0→1、销毁透明度降至 0 加上浮（Cell 内 CanvasGroup 驱动）；
--   正式 Timeline 到位后删 Cell 的"临时过渡动效"region，Show/PlayDestroyAnim 改回 PlayAnimation。
--endregion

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
    self._CurCueId = nil               --当前句语音 Id（播完/停止时清空；非 nil=语音播放中）
    self._CacheConfig = nil            --Cache 待播句（当前句播完空闲后立即播，最多缓存 1 条，后到覆盖）
    self._AudioPlayToken = 0           --播放代数（停播/换曲后使在途完成回调失效）
end

function XUiRaceFightNarrateView:OnEnable()
    self:_SetEvent(true)
end

function XUiRaceFightNarrateView:OnDisable()
    self:_SetEvent(false)
    self:_ClearNarrate()
end

function XUiRaceFightNarrateView:OnDestroy()
    self:_StopNarrateAudio() --兜底：未经过 OnDisable 的销毁路径停语音+作废在途回调
    self._IdleCells = nil
    self._ActiveCells = nil
    self._CurCueId = nil
    self._CacheConfig = nil
end

---region event

---事件增删统一收口（A17）：监听逻辑帧 tick（帧桥每逻辑帧 dump 成功后派发），
---逐帧假查解说配置（正式来源=后端时间轴下发，见文件头 TODO A）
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


---@param config XTableRaceTimeline
function XUiRaceFightNarrateView:_PlayOne(config)
    if not config then
        return
    end

    --CueBreak 打断规则（XRaceEnum.NarrateCueBreak）：仅当前语音播放中才生效
    local NarrateCueBreak = XMVCA.XRace.Enum.NarrateCueBreak
    local cueBreak = config.CueBreak or NarrateCueBreak.Interrupt
    if self._CurCueId then
        if cueBreak == NarrateCueBreak.Drop then
            --不可打断：新句直接丢弃（当前句继续）
            return
        end
        if cueBreak == NarrateCueBreak.Cache then
            --不可打断：新句缓存（后到覆盖），当前句播完空闲立即播
            self._CacheConfig = config
            return
        end
    end

    --Interrupt（或当前空闲）：顶替旧句立即播；缓存句一并作废（打断=清空重来）
    self._CacheConfig = nil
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

---播放解说语音（带完成回调：播完清 _CurCueId 并补播 Cache 句）
---@param cueId number
function XUiRaceFightNarrateView:_PlayNarrateAudio(cueId)
    self:_StopNarrateAudio()
    if not XTool.IsNumberValid(cueId) or cueId <= 0 then
        --无语音句：立即视为播完空闲（补播缓存）
        self:_OnNarrateAudioFinish()
        return
    end
    self._CurCueId = cueId
    self._AudioPlayToken = self._AudioPlayToken + 1
    local token = self._AudioPlayToken
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.Voice, cueId, function()
        --停播/换曲后旧回调作废（token 不匹配即忽略）
        if self._AudioPlayToken == token then
            self:_OnNarrateAudioFinish()
        end
    end)
end

---语音播完（回调触发）：空闲并补播 Cache 句
function XUiRaceFightNarrateView:_OnNarrateAudioFinish()
    self._CurCueId = nil
    local cacheConfig = self._CacheConfig
    if cacheConfig then
        self._CacheConfig = nil
        self:_PlayOne(cacheConfig)
    end
end

function XUiRaceFightNarrateView:_StopNarrateAudio()
    if self._CurCueId then
        --先递增播放代数：手动停止后即使完成回调仍触发也作废（不误补播缓存）
        self._AudioPlayToken = self._AudioPlayToken + 1
        XLuaAudioManager.StopAudioByCueId(self._CurCueId)
        self._CurCueId = nil
    end
end

---清场（OnDisable）：停语音、清缓存、活跃格回收进非活跃池
function XUiRaceFightNarrateView:_ClearNarrate()
    self:_StopNarrateAudio()
    self._CacheConfig = nil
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
