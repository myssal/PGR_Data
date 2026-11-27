-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightDanmakuSystemView : XUiNode 弹幕系统视图（滚动调度核心）
---@field GoDanmakuContent UnityEngine.RectTransform
---@field Node2 UnityEngine.RectTransform
---@field Node3 UnityEngine.RectTransform
---@field Node4 UnityEngine.RectTransform
---@field Node5 UnityEngine.RectTransform
---@field DanmakuICell UiObject
---@field GoDanmakuItemPool UnityEngine.RectTransform
---@field DanmakuSendDetailView UiObject
---@field BtnDanmakuHide XUiComponent.XUiButtonExt
---@field BtnSendDanmaku XUiComponent.XUiButtonExt
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain|XUiRaceFightDanmaku
---@field _Control XRaceControl
local XUiRaceFightDanmakuSystemView = XClass(XUiNode, "XUiRaceFightDanmakuSystemView")

function XUiRaceFightDanmakuSystemView:InitChildUis()
    local XUiRaceFightDanmakuSendDetailView = require("XUi/XUiRace/FightMain/Danmaku/Send/XUiRaceFightDanmakuSendDetailView")
    ---@type XUiRaceFightDanmakuSendDetailView
    self._DanmakuSendDetailView = XUiRaceFightDanmakuSendDetailView.New(self.DanmakuSendDetailView, self)
end

function XUiRaceFightDanmakuSystemView:OnStart()
    --调度状态前置初始化：后续子View/轨道/池初始化若失败中断，tick不致每帧连环报错
    self._ActiveCells = {}      -- [cellId] = cell引用，KV飞行表（回收O(1)置nil，状态寄生cell）
    self._NextCellId = 0        -- 飞行cell发射序号
    self._NextSendTime = 0      -- 公共弹幕下次到拍时间
    self._LastTickTime = 0      -- 上帧时间戳
    self._IsHide = false        -- 屏蔽开关（每场默认不屏蔽）

    self:_RegisterButtonClicks()
    self:InitChildUis()
    --发送面板默认收起
    self._DanmakuSendDetailView:Close()

    --发送入口每场重置（上一场完赛延迟关闭后恢复；_IsSendEntryClosed 兜底防重复关闭）
    self._IsSendEntryClosed = false
    self.BtnSendDanmaku.gameObject:SetActiveEx(true)
    self.BtnDanmakuHide.gameObject:SetActiveEx(true)

    self:_InitRails()
    self:_InitCellPool()
end

---按钮绑定统一入口（C# XUiButtonExt 组件无 Remove 接口，随节点销毁回收，XUiFunctionShowBtn 同款先例）
function XUiRaceFightDanmakuSystemView:_RegisterButtonClicks()
    --在此处注册按钮事件
    self.BtnDanmakuHide:AddLuaEventListener(self._OnBtnDanmakuHideClick, self)
    self.BtnSendDanmaku:AddLuaEventListener(self._OnBtnSendDanmakuClick, self)
end

function XUiRaceFightDanmakuSystemView:OnEnable()
    self:_SetEvent(true)
    self:_Refresh()
end

function XUiRaceFightDanmakuSystemView:OnDisable()
    self:_SetEvent(false)
    self:_ClearActiveCells()
end

function XUiRaceFightDanmakuSystemView:OnDestroy()
    self:_ClearActiveCells()
    if self._CellPool then
        self._CellPool:Clear()
        self._CellPool = nil
    end
    self._Rails = nil
    self._ActiveCells = nil
end

--region ui event

function XUiRaceFightDanmakuSystemView:_OnBtnDanmakuHideClick()
    self._IsHide = not self._IsHide
    if self._IsHide then
        --屏蔽：屏上弹幕立即清场回池，不再装填，发送面板收起
        self:_ClearActiveCells()
        if self._DanmakuSendDetailView:IsNodeShow() then
            self._DanmakuSendDetailView:Close()
        end
    end
    self:_Refresh()
end

function XUiRaceFightDanmakuSystemView:_OnBtnSendDanmakuClick()
    --屏蔽弹幕时发送键已置灰，此处兜底拦截
    if self._IsHide then
        return
    end
    --打开发送面板（再次点击收起；发送逻辑归发送线）
    if self._DanmakuSendDetailView:IsNodeShow() then
        self._DanmakuSendDetailView:Close()
    else
        self._DanmakuSendDetailView:Open()
    end
    self:_Refresh()
end

--endregion

--region event

---完赛回调（最后一名冲线，弹幕文档常量2）：
---立即隐藏发送/屏蔽按钮并停止装填（不再取新弹幕，屏上已发射的滚完即止）；
---再延迟 DanmakuCloseTime 后隐藏整个弹幕面板清场
function XUiRaceFightDanmakuSystemView:_OnC2LFinish()
    if self._IsSendEntryClosed then
        return
    end
    self._IsSendEntryClosed = true
    --立即：关闭发送入口

    self._DanmakuSendDetailView:Close()
    self.BtnSendDanmaku.gameObject:SetActiveEx(false)
    self.BtnDanmakuHide.gameObject:SetActiveEx(false)
    --延迟：整个弹幕面板隐藏
    local closeDelay = self._Control:GetConfigControl():GetDanmakuSendCloseDelay()
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightDanmakuSystemView._OnHidePanelScheduleCb, self, closeDelay)
end

---延迟隐藏执行：关闭整个弹幕系统视图（滚动清场随 OnDisable 的 _ClearActiveCells）
function XUiRaceFightDanmakuSystemView:_OnHidePanelScheduleCb()
    self:Close()
end

---事件与定时器统一收口（Pro 定时器；按钮监听因组件无 Remove 接口，在 OnStart 一次性绑定随节点销毁回收）
---@param flag boolean
function XUiRaceFightDanmakuSystemView:_SetEvent(flag)
    if XMVCA.XRace.Enum.DebugLog then
        XLog.Warning(string.format("[DanmakuTrace][ViewSchedule] enabled=%s rails=%s width=%s visible=%s",
                tostring(flag), tostring(self._Rails and #self._Rails), tostring(self._ContentWidth), tostring(self.GameObject.activeInHierarchy)))
    end
    if flag then
        self._Control:AddEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL, self._OnCloseDanmakuSendDetail, self)
        --完赛（最后一名冲线）→ 延迟 DanmakuCloseTime 关闭发送/屏蔽入口（弹幕文档常量2；屏上弹幕自然滚完不强制清场）
        self._Control:AddEventListener(XMVCA.XRace.EventIds.EVENT_CS_FINISH, self._OnC2LFinish, self)
        XScheduleManagerPro.ScheduleForever(XUiRaceFightDanmakuSystemView._OnTickScheduleCb, self, 0)
        self._LastTickTime = CS.UnityEngine.Time.realtimeSinceStartup
    else
        self._Control:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL, self._OnCloseDanmakuSendDetail, self)
        self._Control:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_CS_FINISH, self._OnC2LFinish, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightDanmakuSystemView._OnTickScheduleCb, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightDanmakuSystemView._OnHidePanelScheduleCb, self)
    end
end

function XUiRaceFightDanmakuSystemView:_OnCloseDanmakuSendDetail()
    self._DanmakuSendDetailView:Close()
    self:_Refresh()
end

---逐帧调度回调（类级方法，self由调度器传入；与_SetEvent同region收口）
---@param self XUiRaceFightDanmakuSystemView
function XUiRaceFightDanmakuSystemView._OnTickScheduleCb(self)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end
    self:_Tick()
end

--endregion

function XUiRaceFightDanmakuSystemView:_Refresh()
    --子View创建失败（InitChildUis中断）时跳过，避免nil连环报
    if not self._DanmakuSendDetailView then
        return
    end
    local buttonState = CS.UiButtonState
    --发送键：屏蔽弹幕时置灰不可点（屏蔽三联动）；面板展开时Select态
    if self._IsHide then
        self.BtnSendDanmaku:SetDisable(true)
    else
        self.BtnSendDanmaku:SetDisable(false)
        XMVCA.XRace.Util.SetBtnStatusPro(self.BtnSendDanmaku, self._DanmakuSendDetailView:IsNodeShow() and buttonState.Select or buttonState.Normal)
    end
    --屏蔽键：开=Select态
    XMVCA.XRace.Util.SetBtnStatusPro(self.BtnDanmakuHide, self._IsHide and buttonState.Select or buttonState.Normal)
end

--region 初始化

---轨道表初始化：遍历滚动容器子节点（Node按层级从上到下即轨道顺序，不依赖逐个UiObject绑定）
function XUiRaceFightDanmakuSystemView:_InitRails()
    self._Rails = {}
    local content = self.GoDanmakuContent
    --容器宽缓存（GetUIRectWidthHeight 零装箱；宽度整个生命周期不变，_Launch纯读）
    local contentWidth = content:GetUIRectWidthHeight()
    self._ContentWidth = contentWidth or 0
    local childCount = content.childCount
    for i = 0, childCount - 1 do
        local child = content:GetChild(i)
        --GoDanmakuItemPool 是池容器，不是轨道
        if child ~= self.GoDanmakuItemPool then
            self._Rails[#self._Rails + 1] = {
                Node = child,
                BusyUntil = 0,
            }
        end
    end
end

---对象池初始化（复用项目 XObjectPool 全局模块，模板为 DanmakuICell）
function XUiRaceFightDanmakuSystemView:_InitCellPool()
    local XUiRaceFightDanmakuDanmakuIRollCell = require("XUi/XUiRace/FightMain/Danmaku/XUiRaceFightDanmakuDanmakuIRollCell")
    local template = self.DanmakuICell
    local poolParent = self.GoDanmakuItemPool
    self._CellPool = XObjectPool.New(function()
        local ui = XUiHelper.Instantiate(template, poolParent)
        local cell = XUiRaceFightDanmakuDanmakuIRollCell.New(ui, self)
        --出生即关本人FX（防prefab默认active/池复用残留；引用未绑定时按子节点名兜底）
        cell:_ResetSelfFx()
        return cell
    end)
    --模板自身隐藏，仅作Instantiate母本
    template.gameObject:SetActiveEx(false)
end

--endregion

--region tick 调度

function XUiRaceFightDanmakuSystemView:_Tick()
    local now = CS.UnityEngine.Time.realtimeSinceStartup
    local dt = now - self._LastTickTime
    self._LastTickTime = now
    local raceTime = self._Control:GetFightControl():GetRaceTime()
    if XMVCA.XRace.Enum.DebugLog and now >= (self._NextTraceTime or 0) then
        self._NextTraceTime = now + 3
        local fightControl = self._Control:GetFightControl()
        local danmakuControl = fightControl:GetDanmakuControl()
        local index = danmakuControl:GetCurrentIndex()
        local activeCount = 0
        for _ in pairs(self._ActiveCells) do
            activeCount = activeCount + 1
        end
        local _, sampleCell = next(self._ActiveCells)
        XLog.Warning(string.format("[DanmakuTrace][ViewTick] dt=%.3f raceTime=%s index=%s count=%s localPending=%s hide=%s rails=%s freeRail=%s active=%s width=%s speed=%s wait=%s sampleX=%s visible=%s",
                dt, tostring(raceTime), tostring(index), tostring(danmakuControl:GetDanmakuCount(index)),
                tostring(danmakuControl:HasLocalDanmaku()), tostring(self._IsHide), tostring(#self._Rails),
                tostring(raceTime and self:_ScanRail(raceTime) ~= nil),
                tostring(activeCount), tostring(self._ContentWidth), tostring(self._Control:GetConfigControl():GetDanmakuRollSpeed()),
                raceTime and string.format("%.3f", math.max(0, self._NextSendTime - raceTime)) or "-",
                tostring(sampleCell and sampleCell._X), tostring(self.GameObject.activeInHierarchy)))
    end

    --①滚动：每帧必做（纯表现，用实时帧间隔；屏蔽/完赛后已发射的弹幕滚完即止）
    self:_UpdateRoll(dt)
    --②屏蔽或完赛：不装填（完赛后不再取新弹幕）
    if self._IsHide or self._IsSendEntryClosed then
        return
    end
    --③装填：节拍走比赛时间（时间轴未起/暂停时不装填，与比赛同步）
    --    直播等待期例外：帧未 tick（未到 0 帧）但服务端照常推弹幕（入池归一化后为负段），
    --    此时池非空或本人有待播弹幕，用本地 realtime 累计时钟驱动装填（消费"当前最新段"，不追精确对齐）
    if not raceTime then
        if self._Control:GetFightControl():GetFightModel():GetSceneType() == XEnumConst.Race.GameMode.LiveStream then
            local danmakuControl = self._Control:GetFightControl():GetDanmakuControl()
            if danmakuControl:HasLocalDanmaku() or danmakuControl:HasWaitDanmaku() then
                self._WaitClock = (self._WaitClock or 0) + dt
                self:_UpdateFill(self._WaitClock)
            end
        end
        return
    end
    if self._WaitClock ~= nil then
        --开赛首个有效帧：等待钟按两钟差值整体平移切回比赛时钟——
        --节拍相位与轨道忙碌状态随 delta 平移保持连续（轨道不挤叠、装填不跳拍），
        --delta 同时吸收本地 realtime 钟与服务器帧钟的漂移
        local delta = raceTime - self._WaitClock
        self._WaitClock = nil
        self._NextSendTime = self._NextSendTime + delta
        for _, rail in ipairs(self._Rails) do
            rail.BusyUntil = rail.BusyUntil + delta
        end
    end
    self:_UpdateFill(raceTime)
end

---滚动更新：KV飞行表遍历（值=cell引用，状态寄生cell），出界回收
---@param dt number 帧间隔秒
function XUiRaceFightDanmakuSystemView:_UpdateRoll(dt)
    if not next(self._ActiveCells) then
        return
    end
    local speed = self._Control:GetConfigControl():GetDanmakuRollSpeed()
    local activeCells = self._ActiveCells
    for cellId, cell in pairs(activeCells) do
        if cell:UpdateRoll(dt, speed) then
            self:_RecycleCell(cellId, cell)
        end
    end
end

---装填调度：本人弹幕排他；公共弹幕匀速节拍+轨道全忙吞掉
---节拍与轨道忙碌均使用比赛时间（暂停即冻结；时间轴未起时 _Tick 已拦截不进入）
---@param raceTime number 比赛运行时间（秒）
function XUiRaceFightDanmakuSystemView:_UpdateFill(raceTime)
    local danmakuControl = self._Control:GetFightControl():GetDanmakuControl()

    --本人弹幕排他：预检轨道→消费→第一时间播放；未播完前公共流冻结
    if danmakuControl:HasLocalDanmaku() then
        local rail = self:_ScanRail(raceTime)
        if rail then
            local danmakuId = danmakuControl:ConsumeDanmaku()
            if danmakuId then
                self:_Launch(rail, danmakuId, raceTime, true)
            end
        end
        return
    end

    --公共弹幕：匀速节拍（到拍即取，吞掉不回滚）
    if raceTime < self._NextSendTime then
        return
    end
    local configControl = self._Control:GetConfigControl()
    local segmentCount = danmakuControl:GetDanmakuCount(danmakuControl:GetCurrentIndex())
    ---@type number
    local interval = configControl:GetDanmakuSegmentDuration() / math.max(1, segmentCount or 1)

    local danmakuId = danmakuControl:ConsumeDanmaku()
    if not danmakuId then
        return
    end
    self._NextSendTime = raceTime + interval
    local rail = self:_ScanRail(raceTime)
    if not rail then
        --轨道全忙：直接吞掉（节拍已推进，不重试）
        return
    end
    self:_Launch(rail, danmakuId, raceTime, false)
end

---从上到下扫描第一条空闲轨道
---@param raceTime number 比赛运行时间（秒）
---@return table|nil rail {Node, BusyUntil}
function XUiRaceFightDanmakuSystemView:_ScanRail(raceTime)
    for _, rail in ipairs(self._Rails) do
        if raceTime >= rail.BusyUntil then
            return rail
        end
    end
end

---发射：池取cell→装填（按Id查表）→挂轨→记录繁忙→入飞行表
---@param rail table {Node, BusyUntil}
---@param danmakuId number
---@param raceTime number 比赛运行时间（秒）
---@param isLocalPlayer boolean 本人弹幕（带框选样式）
function XUiRaceFightDanmakuSystemView:_Launch(rail, danmakuId, raceTime, isLocalPlayer)
    --先分配飞行Id（与弹幕Id一并传入，cell自查表）
    self._NextCellId = self._NextCellId + 1
    local cellId = self._NextCellId

    local cell = self._CellPool:Create()
    if not cell:Refresh(danmakuId, cellId, isLocalPlayer) then
        --查表失败（配置缺失）：直接回收，不占用轨道
        if XMVCA.XRace.Enum.DebugLog and raceTime >= (self._NextLaunchFailTraceTime or 0) then
            self._NextLaunchFailTraceTime = raceTime + 3
            XLog.Warning(string.format("[DanmakuTrace][LaunchFail] id=%s(%s) reason=config_missing", tostring(danmakuId), type(danmakuId)))
        end
        self:_RecycleCellDirect(cell)
        return
    end

    local cellWidth = cell:GetWidth()
    local halfContent = (self._ContentWidth or 0) / 2
    local startX = halfContent + cellWidth / 2
    local endX = -halfContent - cellWidth / 2

    --挂轨（Y由轨道锚定）+ 飞行范围寄生于cell（X/EndX）
    cell.GameObject.transform:SetParent(rail.Node, false)
    cell:Show()
    cell:SetFlyRange(startX, endX)
    cell:SetAnchoredPosition(startX)
    rail.BusyUntil = raceTime + self._Control:GetConfigControl():GetDanmakuRailBusyTime()

    --入飞行表（值=cell引用，不new额外表）
    self._ActiveCells[cellId] = cell
    if XMVCA.XRace.Enum.DebugLog and raceTime >= (self._NextLaunchTraceTime or 0) then
        self._NextLaunchTraceTime = raceTime + 3
        XLog.Warning(string.format("[DanmakuTrace][Launch] id=%s cell=%s localPlayer=%s rail=%s width=%s startX=%s endX=%s visible=%s",
                tostring(danmakuId), tostring(cellId), tostring(isLocalPlayer), tostring(rail.Node.name), tostring(cellWidth),
                tostring(startX), tostring(endX), tostring(cell.GameObject.activeInHierarchy)))
    end
end

---回收飞行中弹幕：置nil→回池
---@param cellId number
---@param cell XUiRaceFightDanmakuDanmakuIRollCell
function XUiRaceFightDanmakuSystemView:_RecycleCell(cellId, cell)
    self._ActiveCells[cellId] = nil
    self:_RecycleCellDirect(cell)
end

---直接回收cell（隐藏→归位池容器→入池）
---@param cell XUiRaceFightDanmakuDanmakuIRollCell
function XUiRaceFightDanmakuSystemView:_RecycleCellDirect(cell)
    if XTool.UObjIsNil(cell.GameObject) then
        return
    end
    cell:Hide()
    cell.GameObject.transform:SetParent(self.GoDanmakuItemPool, false)
    self._CellPool:Recycle(cell)
end

---清空全部活跃弹幕（屏蔽切换/OnDisable）
function XUiRaceFightDanmakuSystemView:_ClearActiveCells()
    for cellId, cell in pairs(self._ActiveCells) do
        self:_RecycleCell(cellId, cell)
    end
end

--endregion

return XUiRaceFightDanmakuSystemView

-- ======== UI INFO BEGIN ========
--[[
# PanelDanmakuSystemView UI 信息
- GameObject: `PanelDanmakuSystemView`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
PanelDanmakuSystemView
└─ BtnDanmakuHide (被UiObject引用: BtnDanmakuHide)
  └─ Normal
    └─ ImgBg
    └─ Icon
  └─ Press
    └─ ImgBg
    └─ Icon
  └─ Select
    └─ ImgBg
    └─ Icon
  └─ Disable
    └─ ImgBg
    └─ Icon
└─ BtnSendDanmaku (被UiObject引用: BtnSendDanmaku)
  └─ Normal
    └─ ImgBg
    └─ Icon
  └─ Press
    └─ ImgBg
    └─ Icon
  └─ Select
    └─ ImgBg
    └─ Icon
  └─ Disable
    └─ ImgBg
    └─ Icon
└─ PanelDanmakuContent (被UiObject引用: GoDanmakuContent)
  └─ Node1
  └─ Node2 (被UiObject引用: Node2)
  └─ Node3 (被UiObject引用: Node3)
  └─ Node4 (被UiObject引用: Node4)
  └─ Node5 (被UiObject引用: Node5)
  └─ GoDanmakuItemPool (被UiObject引用: GoDanmakuItemPool)
    └─ DanmakuIRollCell
      └─ TxtDanmaku
      └─ RImgDanmaku
└─ PanelDanmakuSendDetailView
  └─ RImgBg
  └─ TxtSendTitle
  └─ ScrollView
    └─ Viewport
      └─ Content
        └─ GridDanmaku
          └─ PanelText
            └─ GridText
              └─ ImgBg
              └─ TxtDanmaku
          └─ PanelEmoji
            └─ GridEmoji
              └─ ImgBg
              └─ RImgDanmaku
  └─ GoPageTagGroup
    └─ PageTag
      └─ ImgOn
      └─ ImgOff
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `GoDanmakuContent` | RectTransform | `PanelDanmakuContent` |
| `Node2` | RectTransform | `PanelDanmakuContent/Node2` |
| `Node3` | RectTransform | `PanelDanmakuContent/Node3` |
| `Node4` | RectTransform | `PanelDanmakuContent/Node4` |
| `Node5` | RectTransform | `PanelDanmakuContent/Node5` |
| `DanmakuICell` | UiObject | `PanelDanmakuContent/GoDanmakuItemPool/DanmakuIRollCell` |
| `GoDanmakuItemPool` | RectTransform | `PanelDanmakuContent/GoDanmakuItemPool` |
| `DanmakuSendDetailView` | UiObject | `PanelDanmakuSendDetailView` |
| `BtnDanmakuHide` | XUiButtonExt | `BtnDanmakuHide` |
| `BtnSendDanmaku` | XUiComponent.XUiButtonExt | `BtnSendDanmaku` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `DanmakuICell` | `DanmakuIRollCell` |
| `DanmakuSendDetailView` | `PanelDanmakuSendDetailView` |
]]
-- ======== UI INFO END ========
