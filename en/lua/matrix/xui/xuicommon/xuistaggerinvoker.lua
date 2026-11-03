-- UI 层错位叫号编排器: 组合 XStaggerInvoker, 在纯逻辑调度之上叠加 UI 层约定.
-- 与基础版的分工: 基础版管节奏与分档, 本类管 mask 防点击, grid 约定行为, 一次性 grids 持有.
--
-- 约定行为:
-- 1. mask: Play 真正启动后开全局防点击遮罩, 自然播完 / FinishImmediately / Stop / Bind 销毁自停 / Reset
--    五条路径对称关闭 (漏任一条即全局不可点). key 可在构造时设置, 缺省沿用公共 key.
--    关闭时防护性清残: 有限次循环关到该 key 计数归零 (上限 MASK_CLEAR_MAX_TIMES, 防死循环).
-- 2. Reset 阶段 (叫号开始前): grid 实现了 DoBeforeGridEnableAnimPlay 则先执行 (置初始态, 如隐藏),
--    随后再执行传入的 onReset (二者叠加, 钩子在前).
-- 3. 叫号阶段: 传了 onInvoke 即完全接管; 未传且 grid 是 XUiNode 时播放 GridEnable 动画
--    (prefab 须在 Animation/ 下有同名 Timeline 节点, 否则静默不播).
-- 4. count = #grids; 执行期逐格判活, 已销毁的格子静默占位跳过, 保证对角形状不歪.
-- 5. 空序列直接跳过: 不开 mask, 不触发 onFinish.
-- 6. 同 key 的实例禁止并发; 多列表同时播放须为各实例设置不同的 mask key.
--    单实例仍只播一轮, 重播前须 Reset; 需要串行时可使用 Play 的 delay 参数衔接.

local XStaggerInvoker = require("XCommon/XStaggerInvoker")

local MASK_KEY = "XUiStaggerInvoker"
local DEFAULT_ANIM_NAME = "GridEnable"
local MASK_CLEAR_MAX_TIMES = 5 -- 关闭时防护性清残的上限 (一般计数错乱只差两三次, 两位数属异常, 不迁就)
-- 行列判定容差: 相对参考格世界尺寸取比例 (绝对像素容差在 UI 世界缩放 lossyScale << 1 时失真,
-- 1px 绝对值会把相邻列并档/行并档). 参考格取不到有效世界尺寸 (>0) 才回落绝对值
local SAME_ROW_RATIO = 0.25 -- 同行判定: y 差 <= 参考格世界高 x 此比例
local SAME_COL_RATIO = 0.25 -- 同列判定: x 差 <= 参考格世界宽 x 此比例
local SAME_ROW_TOLERANCE = 1 -- 回落容差 (世界单位), 参考格无有效世界尺寸时用
local SAME_COL_TOLERANCE = 1 -- 回落容差 (世界单位), 同上
local MIN_STEP_FALLBACK = 1 -- 坐标取不到的格子回落档位 (第 1 档立即叫, 不会永不被叫)
local IsEditorDebug = XMain.IsEditorDebug

---@class XUiStaggerInvoker
---@field private _Invoker XStaggerInvoker 基础调度器
---@field private _Host XLuaUi|XUiNode 宿主, 用于 Bind 存活判定
---@field private _OnInvoke fun(grid:any, index:number)|nil 自定义叫号回调, 传入即接管默认动画
---@field private _OnReset fun(grid:any, index:number)|nil 自定义复位回调, 与钩子叠加执行
---@field private _OnFinish fun()|nil 序列结束回调
---@field private _Grids any[]|nil 本轮 grids (Play 传入, 一次性, 播完/Reset 释放)
---@field private _IsMaskOn boolean 当前是否持有 mask (防重入计数失衡)
---@field private _MaskKey string 本实例的 mask 分类 key
---@field private _IsOrderAuto boolean 是否 Play 时自动测量列数
---@field private _AutoMode number 自动模式的排序枚举 (OrderMode)
---@field private _AutoMaxCount number|nil 自动模式的错位上限
---@field private _AutoOffset number 自动模式的档位偏移
local XUiStaggerInvoker = XClass(nil, "XUiStaggerInvoker")

---@param host XLuaUi|XUiNode 宿主, 用于 Bind 存活判定
---@param interval number 档间隔 (毫秒), 非法回落基础版默认值
---@param onInvoke fun(grid:any, index:number)|nil 缺省时走 GridEnable 动画约定
---@param onReset fun(grid:any, index:number)|nil 缺省时仅跑 grid 钩子
---@param onFinish fun()|nil 全部叫号完毕回调
---@param maskKey string|nil 并发列表须使用不同 key, 缺省沿用公共 key
function XUiStaggerInvoker:Ctor(host, interval, onInvoke, onReset, onFinish, maskKey)
    self._Host = host
    self._OnInvoke = onInvoke
    self._OnReset = onReset
    self._OnFinish = onFinish
    self._Grids = nil
    self._IsMaskOn = false
    self._MaskKey = maskKey or MASK_KEY
    self._IsOrderAuto = false
    self._AutoMode = XStaggerInvoker.OrderMode.Diagonal
    self._AutoMaxCount = nil
    self._AutoOffset = 0

    self._Invoker = XStaggerInvoker.New(
        interval,
        handler(self, self._OnGridInvoke),
        handler(self, self._OnGridReset),
        handler(self, self._OnAllFinish)
    )
    -- 宿主销毁时 Bind 自停走的是基础版内部 Stop, 不经过本类 Stop, mask 无人关.
    -- 须挂被动终止通知兜底, 否则宿主销毁即全局不可点
    self._Invoker:SetOnKilled(handler(self, self._OnKilledByHost))
    if host and host.GameObject then
        self._Invoker:Bind(host.GameObject)
    end
end

--- 开始序列. grids 本轮一次性持有, 播完 / Reset 释放.
--- 空序列直接跳过: 不开 mask, 不触发 onFinish.
--- delay 期间钩子/复位已生效 (藏→等→叫), mask 在 Play 时即开启.
---@param grids any[] 格子列表 (槽位序号即列表下标)
---@param stepResolver fun(index:number):number|nil 自定义档位解析, 缺省用内置排序
---@param delay number|nil 首档延迟 (毫秒), 省略即 0
function XUiStaggerInvoker:Play(grids, stepResolver, delay)
    if type(grids) ~= "table" then
        XLog.Error("XUiStaggerInvoker:Play error, grids 必须是 table, 实际: " .. type(grids))
        return
    end
    local count = #grids
    if count <= 0 then
        return
    end
    if not self:_CheckSingleInstance() then
        return
    end

    self._Grids = grids

    -- 自动模式: Play 时格子已就位, 从实际 rect 测量列数 (UI 改版列数变化无需改代码)
    if self._IsOrderAuto then
        local colCount = self:MeasureColCount(grids)
        self._Invoker:SetOrder(self._AutoMode, colCount, self._AutoMaxCount, self._AutoOffset)
    end

    self._Invoker:Play(count, stepResolver, delay)
    if self._Invoker:IsPlaying() then
        if IsEditorDebug then
            XLog.Debug(string.format("[XUiStaggerInvoker] Play grids=%d mask on", count))
        end
        self:_SetMask(true)
    end
end

--- 停止序列并关 mask. 不触发 onFinish.
function XUiStaggerInvoker:Stop()
    self._Invoker:Stop()
    self:_ReleaseGrids()
    self:_SetMask(false)
end

--- 立刻叫完剩余档位并关 mask. 触发 onFinish.
function XUiStaggerInvoker:FinishImmediately()
    self._Invoker:FinishImmediately()
    self:_ReleaseGrids()
    self:_SetMask(false)
end

--- 停止, 解除防重播位, 释放 grids 并关 mask. 不触发 onFinish.
function XUiStaggerInvoker:Reset()
    self._Invoker:Reset()
    self:_ReleaseGrids()
    self:_SetMask(false)
end

---@return boolean
function XUiStaggerInvoker:IsPlaying()
    return self._Invoker:IsPlaying()
end

--- 本轮序列叫号总时长 (毫秒, 不含 delay). 播完后保留最近一轮值 (衔接下一组用), Reset 归 0.
--- 供"下一序列等本序列播完"的衔接编排.
---@return number
function XUiStaggerInvoker:GetDuration()
    return self._Invoker:GetDuration()
end

--- 排序模式枚举 (转发基础版, require 后可直接 XUiStaggerInvoker.OrderMode.Xxx 取值)
XUiStaggerInvoker.OrderMode = XStaggerInvoker.OrderMode

--- 设置排序. 传枚举值而非调方法, 支持配置表驱动 (值来源 XUiStaggerInvoker.OrderMode).
---@param mode number OrderMode 枚举值
---@param colCount number|nil 列数 (>= 1), Linear 模式忽略
---@param maxCount number|nil 参与错位的槽位上限, 省略即不截断
---@param offset number|nil 整体档位偏移, 省略即 0
function XUiStaggerInvoker:SetOrder(mode, colCount, maxCount, offset)
    self._Invoker:SetOrder(mode, colCount, maxCount, offset)
    self._IsOrderAuto = false
end

--- 设置排序并自动测列: 列数在 Play 时从实际 grids 实时测量, UI 改版列数变化时代码零改动.
--- 测量法: 相邻两格中心在同一水平线则为同行, 行内格数为列数; 非网格布局回落 1 (线性).
---@param mode number OrderMode 枚举值 (Linear 无需测量, 等效 SetOrder)
---@param maxCount number|nil 参与错位的槽位上限, 省略即不截断
---@param offset number|nil 整体档位偏移, 省略即 0
function XUiStaggerInvoker:SetOrderAuto(mode, maxCount, offset)
    self._AutoMode = mode
    self._AutoMaxCount = maxCount
    self._AutoOffset = offset or 0
    self._IsOrderAuto = true
end

-- 具名糖: 语义直达, 内部统一分发 (配置化场景直接传枚举值, 二者等价)

--- 内置排序: 线性逐个 (SetOrder(OrderMode.Linear)).
function XUiStaggerInvoker:SetOrderLinear()
    self:SetOrder(XStaggerInvoker.OrderMode.Linear)
end

--- 内置排序: 对角波纹 (SetOrder(OrderMode.Diagonal, ...)). 透传基础版.
function XUiStaggerInvoker:SetOrderGrid(colCount, maxCount, offset)
    self:SetOrder(XUiStaggerInvoker.OrderMode.Diagonal, colCount, maxCount, offset)
end

--- 内置排序: 按行 (SetOrder(OrderMode.ByRow, ...)). 透传基础版.
function XUiStaggerInvoker:SetOrderByRow(colCount, maxCount, offset)
    self:SetOrder(XUiStaggerInvoker.OrderMode.ByRow, colCount, maxCount, offset)
end

--- 内置排序: 按列 (SetOrder(OrderMode.ByColumn, ...)). 透传基础版.
function XUiStaggerInvoker:SetOrderByColumn(colCount, maxCount, offset)
    self:SetOrder(XUiStaggerInvoker.OrderMode.ByColumn, colCount, maxCount, offset)
end

--- 叫号阶段单格执行: 自定义回调优先, 缺省走 XUiNode 的 GridEnable 动画
---@param index number 槽位序号
function XUiStaggerInvoker:_OnGridInvoke(index)
    local grid = self._Grids and self._Grids[index]
    if not self:_IsGridAlive(grid) then
        return
    end

    if self._OnInvoke then
        self._OnInvoke(grid, index)
    elseif CheckClassSuper(grid, XUiNode) then
        grid:PlayAnimation(DEFAULT_ANIM_NAME)
    end
end

--- Reset 阶段单格执行: 钩子在前, 自定义回调在后 (叠加)
---@param index number 槽位序号
function XUiStaggerInvoker:_OnGridReset(index)
    local grid = self._Grids and self._Grids[index]
    if not self:_IsGridAlive(grid) then
        return
    end

    if grid.DoBeforeGridEnableAnimPlay then
        grid:DoBeforeGridEnableAnimPlay()
    end

    if self._OnReset then
        self._OnReset(grid, index)
    end
end

function XUiStaggerInvoker:_OnAllFinish()
    if IsEditorDebug then
        XLog.Debug("[XUiStaggerInvoker] Finish 全部叫完, mask off")
    end
    self:_ReleaseGrids()
    self:_SetMask(false)

    if self._OnFinish then
        self._OnFinish()
    end
end

--- 宿主销毁被动终止: 只收尾 mask 与 grids, 不触发 onFinish (中断不是结束)
function XUiStaggerInvoker:_OnKilledByHost()
    self:_ReleaseGrids()
    self:_SetMask(false)
end

--- 释放本轮 grids 引用 (一次性持有, 防跨轮残留)
function XUiStaggerInvoker:_ReleaseGrids()
    self._Grids = nil
end

--- 位置直读分档: Play 的免算版. 组件直接读每格世界坐标分行列, 接入侧不算列数/不写 resolver/
--- 不做 corner 归一化 (坐标事实天然包含一切布局配置, 摆放乱序也不影响).
--- 行 = y 相同 (容差 1px); 列 = 行内按 x 升序的序号. mode 决定档位公式 (与 SetOrder 同源枚举).
--- 前置条件: 调用时布局须已就位 (动态表 Reload 完成事件后), 须在格子被隐藏前调用
--- (scale=0 不影响坐标, 但 SetActiveEx(false) 会剔除布局导致坐标失真).
--- 适合格子来源序与视觉序可能不一致的场景 (动态表回收复用); 规则网格场景用 Play+SetOrder 即可.
--- 坐标公式为世界包围盒近似 (position + rect 尺寸一半, 未计 pivot 偏心/lossyScale):
--- 同批格子同 prefab 同缩放时行列判定不受影响; 混排不同 pivot/缩放的格子时以实测为准.
---@param grids any[] 格子列表 (任意顺序)
---@param mode number OrderMode.Diagonal / ByRow / ByColumn
---@param delay number|nil 首档延迟 (毫秒), 省略即 0
function XUiStaggerInvoker:PlayPositions(grids, mode, delay)
    if type(grids) ~= "table" then
        XLog.Error("XUiStaggerInvoker:PlayPositions error, grids 必须是 table, 实际: " .. type(grids))
        return
    end
    local OrderModeEnum = XStaggerInvoker.OrderMode
    if mode ~= OrderModeEnum.Diagonal and mode ~= OrderModeEnum.ByRow
            and mode ~= OrderModeEnum.ByColumn then
        XLog.Error("XUiStaggerInvoker:PlayPositions error, mode 必须是 Diagonal/ByRow/ByColumn 枚举值, 实际: " .. tostring(mode))
        return
    end

    local count = #grids
    if count <= 0 then
        return
    end
    if not self:_CheckSingleInstance() then
        return
    end

    self._Grids = grids
    -- 不经 SetOrder: 档位由位置 resolver 全权决定 (基础版 Play 传了 resolver 即不用内置排序),
    -- SetOrder 的 colCount 校验对位置模式无意义. 落 Linear 仅为兜底语义一致
    self._Invoker:SetOrderLinear()
    local positionResolver = self:_BuildPositionResolver(grids, mode)
    self._Invoker:Play(count, positionResolver, delay)
    if self._Invoker:IsPlaying() then
        if IsEditorDebug then
            XLog.Debug(string.format("[XUiStaggerInvoker] PlayPositions grids=%d mode=%d mask on", count, mode))
        end
        self:_SetMask(true)
    end
end

--- 由实际坐标构建档位解析: 分行分列后按 mode 取档位. 返回的 resolver 传给基础版 Play.
--- 行 = y 聚类 (容差 1px), 行号是整数 (做行桶 key, 规避浮点 key 微差分裂);
--- 列 = 行内按 x 升序的序号. 乱序摆放 / 行间跳跃 / 空洞均能正确分档.
---@param grids any[]
---@param mode number
---@return fun(index:number):number
function XUiStaggerInvoker:_BuildPositionResolver(grids, mode)
    -- 行列判定容差: 相对参考格 (首格) 的世界尺寸, 构建期定一次.
    -- 绝对容差在 UI 世界缩放很小时会把相邻列并档 (实测 lossyScale 0.0053 时列距 0.98 < 1 误并)
    local rowTolerance = self:_CalcRowTolerance(grids[1])
    local colTolerance = self:_CalcColTolerance(grids[1])

    local OrderModeEnum = XStaggerInvoker.OrderMode

    -- 全部 y 排序去重 = 行坐标表 (rowYList[rowIndex] = 该行基准 y)
    local yList = {}
    for index = 1, #grids do
        local centerY = self:_GetGridCenterY(grids[index])
        if centerY ~= nil then
            yList[#yList + 1] = centerY
        end
    end
    -- y 降序 = 视觉从上到下: UGUI 世界坐标 y 向上, 升序会把视觉最底行当第 1 行, 波纹起点跑到底部
    table.sort(yList, function(a, b) return a > b end)

    local rowYList = {}
    for position = 1, #yList do
        local y = yList[position]
        local lastRowY = rowYList[#rowYList]
        if lastRowY == nil or math.abs(y - lastRowY) > rowTolerance then
            rowYList[#rowYList + 1] = y
        end
    end

    -- 逐格归行 (与行基准 y 容差比对) 后收进行桶; 坐标一次性采样缓存
    -- (resolver 被基础版 Play 即时全量消费, 但缓存保证同批坐标一致性, 且不重复读 Transform)
    -- rowIndexList[index] = 行号; centerXList[index] = x; rowXList[行号] = 该行 x 数组 (乱序)
    local rowIndexList = {}
    local centerXList = {}
    local rowXList = {}
    for index = 1, #grids do
        local centerY = self:_GetGridCenterY(grids[index])
        if centerY ~= nil then
            local rowIndex = 1
            for rowNumber = 1, #rowYList do
                if math.abs(centerY - rowYList[rowNumber]) <= rowTolerance then
                    rowIndex = rowNumber
                    break
                end
            end
            rowIndexList[index] = rowIndex

            local centerX = self:_GetGridCenterX(grids[index])
            if centerX ~= nil then
                centerXList[index] = centerX
                local rowX = rowXList[rowIndex]
                if rowX == nil then
                    rowX = {}
                    rowXList[rowIndex] = rowX
                end
                rowX[#rowX + 1] = centerX
            end
        end
    end

    -- 各行 x 排序; 逐格列号 = 其 x 在行内 x 数组的排名 (容差内视为同 x)
    for _, rowX in pairs(rowXList) do
        table.sort(rowX)
    end

    local FindIndex = function(valueList, value)
        for position = 1, #valueList do
            if math.abs(value - valueList[position]) <= colTolerance then
                return position
            end
        end
        return 1
    end

    return function(index)
        local rowIndex = rowIndexList[index]
        if rowIndex == nil then
            return MIN_STEP_FALLBACK
        end

        local centerX = centerXList[index]
        local colIndex = 1
        if centerX ~= nil then
            colIndex = FindIndex(rowXList[rowIndex], centerX)
        end

        if mode == OrderModeEnum.ByRow then
            return rowIndex
        end
        if mode == OrderModeEnum.ByColumn then
            return colIndex
        end
        return rowIndex + colIndex - 1
    end
end

--- 从实际格位测量列数: 同一水平线上的格子为同行, 首行格数即列数.
--- 公开供自定义 resolver 也要用列数的场景 (如按 startCorner 归一化).
--- 不读布局组件 (不关心 GridLayout/循环列表差异), 只认格子真实摆放位置.
--- 非网格布局 (竖排/卡片流) 测不出同行 → 回落 1, 波纹退化为线性, 不报错.
--- 同行判定容差与 _BuildPositionResolver 同源 (相对参考格世界尺寸, 见文件头容差说明).
---@param grids any[]
---@return number
function XUiStaggerInvoker:MeasureColCount(grids)
    local firstGrid = grids[1]
    local firstY = self:_GetGridCenterY(firstGrid)
    if firstY == nil then
        return 1
    end

    local rowTolerance = self:_CalcRowTolerance(firstGrid)
    local colCount = 1
    for index = 2, #grids do
        local gridY = self:_GetGridCenterY(grids[index])
        if gridY == nil then
            -- 坐标取不到的格子跳过不计, 不能 break: 混排场景后面可能还有有效行首格
            goto continue
        end
        if math.abs(gridY - firstY) > rowTolerance then
            break
        end
        colCount = colCount + 1
        ::continue::
    end

    return math.max(1, colCount)
end

--- 计算同行判定容差: 相对参考格世界高 (绝对容差在世界缩放很小时会把相邻行并档).
--- 参考格有有效世界高 (>0) 即用相对值 (它可能远小于 1, math.max 会反吃掉, 不取 max);
--- 取不到才回落绝对值
---@param referenceGrid any 参考格 (尺寸来源)
---@return number
function XUiStaggerInvoker:_CalcRowTolerance(referenceGrid)
    local transform = referenceGrid and referenceGrid.Transform
    if transform and not XTool.UObjIsNil(transform) then
        local worldHeight = math.abs(transform.rect.height * transform.lossyScale.y)
        if worldHeight > 0 then
            return worldHeight * SAME_ROW_RATIO
        end
    end
    return SAME_ROW_TOLERANCE
end

--- 计算同列判定容差: 相对参考格世界宽, 与 _CalcRowTolerance 同理.
---@param referenceGrid any 参考格 (尺寸来源)
---@return number
function XUiStaggerInvoker:_CalcColTolerance(referenceGrid)
    local transform = referenceGrid and referenceGrid.Transform
    if transform and not XTool.UObjIsNil(transform) then
        local worldWidth = math.abs(transform.rect.width * transform.lossyScale.x)
        if worldWidth > 0 then
            return worldWidth * SAME_COL_RATIO
        end
    end
    return SAME_COL_TOLERANCE
end

--- 取格子中心 X (世界坐标)
---@param grid any
---@return number|nil 取不到返回 nil
function XUiStaggerInvoker:_GetGridCenterX(grid)
    if not self:_IsGridAlive(grid) or grid.Transform == nil then
        return nil
    end
    local transform = grid.Transform
    if XTool.UObjIsNil(transform) then
        return nil
    end
    return transform.position.x + transform.rect.width * 0.5
end

--- 取格子中心 Y (世界坐标, 不受父节点偏移影响)
---@param grid any
---@return number|nil 取不到返回 nil
function XUiStaggerInvoker:_GetGridCenterY(grid)
    if not self:_IsGridAlive(grid) or grid.Transform == nil then
        return nil
    end
    local transform = grid.Transform
    if XTool.UObjIsNil(transform) then
        return nil
    end
    -- 世界包围盒中心 y; UGUI y 向上, 行号排序由 _BuildPositionResolver 的 y 降序定 (1 = 视觉最上行)
    return transform.position.y + transform.rect.height * 0.5
end

--- 格子存活判定: 纯逻辑格子无 Transform 视为存活; XUiNode 系判 GameObject
---@param grid any
---@return boolean
function XUiStaggerInvoker:_IsGridAlive(grid)
    if grid == nil then
        return false
    end
    if grid.Transform == nil and grid.GameObject == nil then
        return true
    end
    return not XTool.UObjIsNil(grid.GameObject or grid.Transform)
end

--- 同 key 的其他实例正在播放时拒绝启动, 不同 key 可并发.
---@return boolean
function XUiStaggerInvoker:_CheckSingleInstance()
    if not self._IsMaskOn and XLuaUiManager.IsMaskShow(self._MaskKey) then
        XLog.Error("XUiStaggerInvoker:_CheckSingleInstance error, 已有同 key 实例在播放, 本次 Play 拒绝")
        return false
    end
    return true
end

---@param visible boolean
function XUiStaggerInvoker:_SetMask(visible)
    if self._IsMaskOn == visible then
        return
    end
    self._IsMaskOn = visible
    XLuaUiManager.SetMask(visible, self._MaskKey)

    if not visible then
        -- 只清本 key 的残留, 不影响其他 key 的并发序列.
        for _ = 1, MASK_CLEAR_MAX_TIMES do
            if not XLuaUiManager.IsMaskShow(self._MaskKey) then
                break
            end
            XLuaUiManager.SetMask(false, self._MaskKey)
        end
    end
end

--[[ 用法示例:
local XUiStaggerInvoker = require("XUi/XUiCommon/XUiStaggerInvoker")

-- 方式一: 纯约定 (格子是 XUiNode, prefab 带 Animation/GridEnable 节点, 叫号前自动折叠初始态)
-- grid 类实现钩子: function Grid:DoBeforeGridEnableAnimPlay() self.Transform.localScale = Vector3.zero end
local invoker = XUiStaggerInvoker.New(self, 200)
invoker:SetOrderAuto(XUiStaggerInvoker.OrderMode.Diagonal)  -- 列数 Play 时实测; 配置化场景枚举值可来自配置表
-- 已知确定列数时也可 SetOrder(OrderMode.Diagonal, 6); 省略两者即线性 (Linear)
invoker:Play(self.GridList)              -- 波纹期间自动开 mask, 播完自动关

-- 方式二: 自定义叫号/复位 (onInvoke 传入后不再播默认 GridEnable 动画)
local invoker = XUiStaggerInvoker.New(self, 200,
    handler(self, self._OnGridInvoke),   -- function(grid, index)
    handler(self, self._OnGridReset))    -- function(grid, index), 可选; 钩子先跑
invoker:SetOrder(XUiStaggerInvoker.OrderMode.Diagonal, 6)
invoker:Play(self.GridList, nil, 500)     -- 可选第 3 参 delay(ms): 复位立即生效, 首档延迟 500ms 后才开始叫号

-- 中断/跳过/重播: Stop() / FinishImmediately() / Reset(); 宿主销毁由 Bind 兜底, 无需手动清理
-- 排序枚举: OrderMode.Linear 逐个 / Diagonal 对角 / ByRow 整行 / ByColumn 整列
]]
return XUiStaggerInvoker
