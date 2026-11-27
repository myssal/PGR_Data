-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightMiniMapView : XUiNode 比赛地图缩略视图（PanelMap）
---@field GridMapCharacter XUiComponent.XUiButtonExt 选手头像模板（地图缩略）
---@field GridAreas UnityEngine.RectTransform 赛道区域格子模板
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
local XUiRaceFightMiniMapView = XClass(XUiNode, "XUiRaceFightMiniMapView")

--region 小地图 UI 常量（原 C# XRaceViewManager 序列化字段默认值搬运后调参；小地图表现完全由 Lua 决定）
--类静态字段：所有实例共享，运行期不变

XUiRaceFightMiniMapView._MinMapPercentage = 0.1         --原 UIMinMapPercentage：差距阈值系数（实际差距 ≥ 总里程×该值时 UI 间距封顶）
XUiRaceFightMiniMapView._TrackDistance = 1522           --原 UIHeightDistance：赛道最大间距（UI 单位）
XUiRaceFightMiniMapView._TrackStartOffset = 0           --原 UIHeightStartOffset：赛道起点偏移（UI 单位）

--endregion

-- 升序距离比较（文件级复用，避免每帧建闭包）
local function SortItemLess(a, b)
    return a.Distance < b.Distance
end

function XUiRaceFightMiniMapView:OnStart()
    self.GridMapCharacter.gameObject:SetActive(false)
    self.GridAreas.gameObject:SetActive(false)
    self._MapHeads = {}
    self._SortItems = {}
    self._Id2Index = {}
    self._AreaTips = {}
    self._AreaDistances = {}
    self._ActorTotalDistances = {}
    self._RaceCount = 0
    self._TotalDistance = 0
end

function XUiRaceFightMiniMapView:OnEnable()
    self:_SetEvent(true)
end

function XUiRaceFightMiniMapView:OnDisable()
    self:_SetEvent(false)
end

function XUiRaceFightMiniMapView:OnDestroy()
    self._Scene = nil
    self._MapHeads = nil
    self._SortItems = nil
    self._Id2Index = nil
    self._AreaTips = nil
    self._AreaDistances = nil
    self._ActorTotalDistances = nil
end

---region event

---事件增删统一收口（A17）：C# 帧桥每逻辑帧 dump 成功后经 Scene 派发 EVENT_FRAME_TICK，本视图自主监听
---@param flag boolean
function XUiRaceFightMiniMapView:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_FRAME_TICK, self._OnFrameTick, self)
    else
        self._Control:RemoveEventListener(EventId.EVENT_FRAME_TICK, self._OnFrameTick, self)
    end
end

---逻辑帧 tick：dump 已提交、容器可读，驱动小地图逐帧更新（自主监听，不经父 UI 转发）
---@param frameIndex number dump 进容器的逻辑帧号
function XUiRaceFightMiniMapView:_OnFrameTick(frameIndex)
    self:UpdateMap()
end

---endregion

---初始化地图头像列表：建格 + Id映射 + 缓存小地图UI参数（对应 C# InitMapHead 的头像部分）
---初始化后同步当前机位选中态，选中头像置顶。
function XUiRaceFightMiniMapView:InitMap(raceIds, scene)
    self._Scene = scene
    self._RaceCount = #raceIds
    local id2Index = self._Id2Index
    table.clear(id2Index)
    for i, roleId in ipairs(raceIds) do
        id2Index[roleId] = i - 1
    end
    local XUiGridRaceFightMapCharacter = require("XUi/XUiRace/FightMain/MiniMap/XUiGridRaceFightMapCharacter")
    XTool.UpdateDynamicItem(self._MapHeads, raceIds, self.GridMapCharacter, XUiGridRaceFightMapCharacter, self)
end

---比赛初始化后拉取路径数据并克隆事件区域格（对应 C# Init 中区域格克隆；需在 Scene:InitMatch 之后调用）
function XUiRaceFightMiniMapView:InitMatchData()
    local scene = self._Scene
    if not scene then return end
    self._TotalDistance = scene:GetTotalDistance()
    for i = 1, self._RaceCount do
        self._ActorTotalDistances[i] = scene:GetActorTotalDistance(i - 1)
    end
    local eventDistances = scene:GetMainEventDistances()
    table.clear(self._AreaDistances)
    self.GridAreas.gameObject:SetActive(false)
    for _, go in ipairs(self._AreaTips) do
        go:SetActive(false)
    end
    if eventDistances then
        local count = eventDistances.Length
        for i = 0, count - 1 do
            self._AreaDistances[i + 1] = eventDistances[i]
            if not self._AreaTips[i + 1] then
                local go = CS.UnityEngine.Object.Instantiate(self.GridAreas.gameObject, self.GridAreas.transform.parent)
                go:SetActive(false)
                self._AreaTips[i + 1] = go
            end
        end
    end
end

---重置（界面复用/再进一局时由父级调用；只复位状态不动格子引用）
function XUiRaceFightMiniMapView:ResetRaceState()
    for _, head in ipairs(self._MapHeads) do
        head:HideProgress()
    end
    for _, go in ipairs(self._AreaTips) do
        go:SetActive(false)
    end
end

---逻辑帧刷新：沿用 C# XRaceViewManager.UpdateMapHead 的距离公式，仅将 Y 轴换为 X 轴。
function XUiRaceFightMiniMapView:UpdateMap()
    if not self._Scene or not self.GameObject.activeSelf then return end
    local frameData = self._Control:GetFightControl():GetCurFrameDataLua()
    if not frameData or not frameData:GetIsReady() then return end
    local count = frameData:GetActorCount()
    local runCount = math.min(count, self._RaceCount)
    if runCount < 1 or self._TotalDistance <= 0 then return end

    -- 填充排序缓冲（元素对象复用，仅写字段）
    local items = self._SortItems
    local id2Index = self._Id2Index
    for i = 1, count do
        local item = items[i]
        if not item then
            item = { Index = 0, Distance = 0 }
            items[i] = item
        end
        item.Index = id2Index[frameData:GetActorId(i)] or -1
        item.Distance = frameData:GetActorDistance(i)
    end
    if #items > count then
        items[count + 1] = nil
    end
    table.sort(items, SortItemLess)

    -- 头像区间：落后者 → 领先者（与 C# 原版一致：排序取两端）
    local startDist = items[count - runCount + 1].Distance
    local endDist = items[count].Distance
    local realGap = math.max(1, endDist - startDist)

    -- 差距参考宽（C# 原版语义：maxDistance = 总里程 × 系数；maxGap = max(realGap, maxDistance)）
    local maxDistance = math.floor(self._TotalDistance * XUiRaceFightMiniMapView._MinMapPercentage)
    local maxGap = math.max(realGap, maxDistance)

    -- 赛道条 UI 长度与基准（C# 原版公式：uiPercentage = 条长 × realGap / maxGap；startUi = 偏移 - 一半）
    local trackLength = XUiRaceFightMiniMapView._TrackDistance * realGap / maxGap
    local startPos = XUiRaceFightMiniMapView._TrackStartOffset - trackLength * 0.5

    local heads = self._MapHeads
    local actorDistances = self._ActorTotalDistances
    local headCount = 0
    for i = 1, count do
        local item = items[i]
        local actorIndex = item.Index
        if actorIndex >= 0 and actorIndex < #heads then
            local totalDistInt = actorDistances[actorIndex + 1]
            if totalDistInt and totalDistInt > 0 then
                local head = heads[actorIndex + 1]
                local runDistance = math.min(item.Distance, totalDistInt)
                local tr = head.Transform
                local _, y, z = tr:GetLocalPosition(0, 0, 0)
                -- C# 原版公式：条起点 + 超出落后者的部分（clamp 到 realGap）按 realGap 比例映射到条长
                tr:SetLocalPosition(startPos + math.min(runDistance - startDist, realGap) / realGap * trackLength, y, z)
                if headCount == 0 then
                    head:ShowLastProgress(runDistance / totalDistInt)
                elseif headCount == runCount - 1 then
                    head:ShowFirstProgress(runDistance / totalDistInt)
                else
                    head:HideProgress()
                end
                headCount = headCount + 1
            end
        end
    end

    -- 事件区域格仅在落后者与领先者之间显示，领先者尚未到达或落后者已经跑过时隐藏。
    local areaCount = #self._AreaDistances
    if areaCount > 0 then
        local areaDistances = self._AreaDistances
        local totalDistance = self._TotalDistance
        for i = 1, areaCount do
            local dist = areaDistances[i]
            local offset = math.max(0, math.min(dist - startDist, realGap))
            local posX = startPos + offset / realGap * trackLength
            local isShow = dist > startDist and dist <= endDist and dist < totalDistance
            local go = self._AreaTips[i]
            go:SetActive(isShow)
            if isShow then
                local tr = go.transform
                local _, y, z = tr:GetLocalPosition(0, 0, 0)
                tr:SetLocalPosition(posX, y, z)
            end
        end
    end
end

return XUiRaceFightMiniMapView
