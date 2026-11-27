-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightDanmakuSendDetailView : XUiNode 弹幕发送面板（滚动分页+页码标签）
---@field ScrollView XDynamicTableCurve
---@field GroupPage UnityEngine.RectTransform
---@field PageTagCell UnityEngine.RectTransform
---@field GridDanmaku UiObject
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightDanmakuSystemView
---@field _Control XRaceControl
local XUiRaceFightDanmakuSendDetailView = XClass(XUiNode, "XUiRaceFightDanmakuSendDetailView")

function XUiRaceFightDanmakuSendDetailView:OnStart()
    local XUiRaceFightDanmakuGridDanmaku = require("XUi/XUiRace/FightMain/Danmaku/Send/XUiRaceFightDanmakuGridDanmaku")
    local XDynamicTableCurve = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableCurve")
    self._DynamicTable = XDynamicTableCurve.New(self.ScrollView)
    self._DynamicTable:SetProxy(XUiRaceFightDanmakuGridDanmaku, self)
    self._DynamicTable:SetDelegate(self)
    --隐藏分页格模板（克隆由动态表自行激活，模板常亮会触发子节点XLoadRawImage脏加载；同CD列表范式）
    self.GridDanmaku.gameObject:SetActiveEx(false)
    ---@type XRaceFightDanmakuSendPageMO[]
    self._PageList = {}
    ---@type XUiRaceFightDanmakuPageTag[]
    self._PageTags = {}
    --页码序号过程数据（复用缓冲，翻页不新建）
    self._PageTagData = {}
    local XUiStaggerInvoker = require("XUi/XUiCommon/XUiStaggerInvoker")
    self._EnterInvoker = XUiStaggerInvoker.New(self, 50, nil, function(cell)
        cell:PlayAnimation("GridEnable")
        cell:StopAnimation("GridEnable", true, true)
    end, nil, "RaceDanmakuSendEnter")
    self._EnterCells = {}

    self:_Refresh()
end

function XUiRaceFightDanmakuSendDetailView:OnEnable()
    self._IsEnterEnabled = true
    self:_PlayPageEnter(self._DynamicTable:GetTweenIndex())
end

function XUiRaceFightDanmakuSendDetailView:OnDisable()
    self._IsEnterEnabled = false
    self:_StopPageEnter()
end

function XUiRaceFightDanmakuSendDetailView:OnDestroy()
    self._IsEnterEnabled = false
    self:_StopPageEnter()
end

---打开面板时按控制器的分页数组初始化滚动表（进比赛后词库固定）
function XUiRaceFightDanmakuSendDetailView:_Refresh()
    local danmakuControl = self._Control:GetFightControl():GetDanmakuControl()
    if not danmakuControl then
        return
    end
    self._PageList = danmakuControl:GetDanmakuSendPageList()
    if XMVCA.XRace.Enum.DebugLog then
        local logList = {}
        for i, pageMO in ipairs(self._PageList) do
            logList[#logList + 1] = string.format("[p%s t%s c%s]", i, pageMO:GetType(), pageMO:GetCount())
        end
        XLog.Warning(string.format("[Danmaku] SendPanel MOList: %s页 %s", #self._PageList, table.concat(logList, " ")))
    end
    self._DynamicTable:SetDataSource(self._PageList)
    local pageCount = #self._PageList
    self._DynamicTable:ReloadData(pageCount > 0 and 0 or -1)
    self:_RefreshPageTags(1)
end

--region 动态表格回调

function XUiRaceFightDanmakuSendDetailView:OnDynamicTableEvent(event, index, grid, curSelectLuaIndex)
    local pageCount = #self._PageList
    if pageCount == 0 then
        return
    end
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local pageMO = self._PageList[index % pageCount + 1]
        if grid and pageMO then
            if grid == self._EnterPageGrid then
                self:_StopPageEnter()
            end
            grid:Refresh(pageMO)
        end
        self:_RefreshPageTags((curSelectLuaIndex - 1) % pageCount + 1)
        self:_PlayPageEnter(curSelectLuaIndex - 1)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_END_DRAG
        or event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_TWEEN_OVER then
        self:_RefreshPageTags((curSelectLuaIndex - 1) % pageCount + 1)
        self:_PlayPageEnter(curSelectLuaIndex - 1)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE and grid == self._EnterPageGrid then
        self:_StopPageEnter()
    end
end

--endregion

function XUiRaceFightDanmakuSendDetailView:_PlayPageEnter(index)
    if not self._IsEnterEnabled then
        return
    end
    local grid = self._DynamicTable:GetGridByIndex(index)
    if not grid or grid == self._EnterPageGrid then
        return
    end
    self:_StopPageEnter()
    for _, cell in ipairs(grid:GetVisibleCells() or table.empty) do
        if cell:IsNodeShow() then
            self._EnterCells[#self._EnterCells + 1] = cell
        end
    end
    if #self._EnterCells > 0 then
        self._EnterPageGrid = grid
        self._EnterInvoker:Play(self._EnterCells)
    end
end

function XUiRaceFightDanmakuSendDetailView:_StopPageEnter()
    if not self._EnterInvoker then
        return
    end
    self._EnterInvoker:Reset()
    for _, cell in ipairs(self._EnterCells) do
        if cell:IsValid() then
            cell:StopAnimation("GridEnable", true, false)
            cell:ForceSkipToEndAnimation("GridEnable")
        end
    end
    table.clear(self._EnterCells)
    self._EnterPageGrid = nil
end

---刷新页码标签选中态
---@param curPage number 当前停留页（1基）
function XUiRaceFightDanmakuSendDetailView:_RefreshPageTags(curPage)
    local XUiRaceFightDanmakuPageTag = require("XUi/XUiRace/FightMain/Danmaku/Send/XUiRaceFightDanmakuPageTag")
    local pageCount = #self._PageList
    local pageTagData = self._PageTagData
    table.clear(pageTagData)
    for i = 1, pageCount do
        pageTagData[i] = i
    end
    XTool.UpdateDynamicItem(self._PageTags, pageTagData, self.PageTagCell, XUiRaceFightDanmakuPageTag, self)
    for i, pageTag in ipairs(self._PageTags) do
        pageTag:Refresh(i == curPage)
    end
end

return XUiRaceFightDanmakuSendDetailView

-- ======== UI INFO BEGIN ========
--[[
# PanelDanmakuSendDetailView UI 信息
- GameObject: `PanelDanmakuSendDetailView`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuSendDetailView`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
PanelDanmakuSendDetailView
└─ RImgBg
└─ TxtSendTitle
└─ ScrollView (被UiObject引用: ScrollView)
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
└─ GoPageTagGroup (被UiObject引用: GroupPage)
  └─ PageTag
    └─ ImgOn
    └─ ImgOff
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `ScrollView` | XDynamicTableCurve | `ScrollView` |
| `GroupPage` | RectTransform | `GoPageTagGroup` |
| `PageTagCell` | RectTransform | `GoPageTagGroup/PageTag` |
| `GridDanmaku` | UiObject | `ScrollView/Viewport/Content/GridDanmaku` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `PageTagCell` | `PageTag` |
| `GridDanmaku` | `GridDanmaku` |
]]
-- ======== UI INFO END ========
