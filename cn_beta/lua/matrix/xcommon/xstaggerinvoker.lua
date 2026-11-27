-- 错位叫号调度器: 一组有序槽位按档位依次叫号, 同档位同时叫. 只管节奏, 叫到之后做什么由业务回调决定.
-- 档位由 stepResolver 给出: 线性 return index; 对角波纹 return rowIndex + colIndex - 1.
-- 全程单定时器 (Pro 键为 (handlerObj, handler), 同键后写覆盖, 故不可按槽位各起一个).
-- 生命周期: 不继承 XUiNode. 宿主须在 OnDisable/OnDestroy 调 Reset; 或 Bind(gameObject) 让销毁路径自动兜底 (不覆盖隐藏).

local DEFAULT_INTERVAL = 80
local MIN_INTERVAL = 1
local MIN_STEP = 1
local IsEditorDebug = XMain.IsEditorDebug

---@class XStaggerInvoker
---@field private _Interval number 档间隔 (毫秒)
---@field private _OnInvoke fun(index:number)|nil
---@field private _OnReset fun(index:number)|nil 叫号前逐槽位复位 (置初始态)
---@field private _OnFinish fun()|nil
---@field private _Buckets table<number, number[]> 档位 -> 槽位序号列表 (复用表)
---@field private _MaxStep number
---@field private _CurStep number
---@field private _IsPlaying boolean
---@field private _IsPlayed boolean 防重播位, Reset 后解除
---@field private _IsFinished boolean onFinish 幂等位
---@field private _IsFinishing boolean FinishImmediately 补叫放行标志 (区分"补叫放行"与"用户中断"两个意图)
---@field private _BindGameObject UnityEngine.GameObject|nil 可选存活判定对象
---@field private _OnKilled fun()|nil 被动终止通知 (Bind 对象销毁自停时触发), 供上层收尾 (如关 mask)
---@field private _OrderMode number 内置排序模式 (OrderMode)
---@field private _OrderColCount number 内置排序列数, 1 即线性
---@field private _OrderMaxCount number|nil 内置排序参与错位的槽位上限
---@field private _OrderOffset number 内置排序整体档位偏移
local XStaggerInvoker = XClass(nil, "XStaggerInvoker")

---@param interval number 档间隔 (毫秒), 非 number 回落默认值, 0/负数夹到最小值
---@param onInvoke fun(index:number) 叫号回调, 须为稳定引用
---@param onReset fun(index:number)|nil 叫号前逐槽位复位回调 (置初始态, 如隐藏); 可选
---@param onFinish fun()|nil 全部叫号完毕回调 (非动画播完)
function XStaggerInvoker:Ctor(interval, onInvoke, onReset, onFinish)
    -- 先全量初始化再校验, 校验失败也交出结构完整的对象
    self._Interval = self:_ClampInterval(interval)
    self._OnInvoke = nil
    self._OnReset = nil
    self._OnFinish = nil
    self._Buckets = {}
    self._MaxStep = 0
    self._CurStep = 0
    self._IsPlaying = false
    self._IsPlayed = false
    self._IsFinished = false
    self._IsFinishing = false
    self._BindGameObject = nil
    self._OnKilled = nil
    -- 内置排序默认线性, 宿主可 SetOrder(OrderMode.Diagonal 等) 改形状
    self._OrderMode = XStaggerInvoker.OrderMode.Linear
    self._OrderColCount = 1
    self._OrderMaxCount = nil
    self._OrderOffset = 0

    if type(onInvoke) ~= "function" then
        XLog.Error("XStaggerInvoker:Ctor error, onInvoke 必须是 function, 实际: " .. type(onInvoke))
        return
    end
    self._OnInvoke = onInvoke

    if onReset ~= nil and type(onReset) ~= "function" then
        XLog.Error("XStaggerInvoker:Ctor error, onReset 必须是 function 或 nil, 实际: " .. type(onReset))
        return
    end
    self._OnReset = onReset

    if onFinish ~= nil and type(onFinish) ~= "function" then
        XLog.Error("XStaggerInvoker:Ctor error, onFinish 必须是 function 或 nil, 实际: " .. type(onFinish))
        return
    end
    self._OnFinish = onFinish
end

--- 已叫过号 (未 Reset) 直接返回. count 为 0 空序列跳过: 不回调 onFinish (与 UI 版一致).
--- stepResolver 省略时用内置排序 (默认线性, SetOrder(OrderMode.Diagonal, 列数) 后为对角波纹).
--- delay 期间复位已生效 (藏→等→叫): onReset 在 Play 调用时同步执行, 档位推进等待 delay 后开始.
--- 防重播位在 delay 等待期即置位, delay 中重复调用 Play 直接早退.
---@param count number 槽位总数
---@param stepResolver fun(index:number):number|nil 自定义档位解析, 省略即用内置排序
---@param delay number|nil 首档延迟 (毫秒), 省略即 0
function XStaggerInvoker:Play(count, stepResolver, delay)
    if self._IsPlayed then
        return
    end
    if not self._OnInvoke then
        XLog.Error("XStaggerInvoker:Play error, onInvoke 缺失, 检查构造参数")
        return
    end
    -- 0 是合法值, 不能用 IsNumberValid(Ex)
    if type(count) ~= "number" or count < 0 then
        XLog.Error("XStaggerInvoker:Play error, count 必须是非负数, 实际: " .. tostring(count))
        return
    end
    if stepResolver ~= nil and type(stepResolver) ~= "function" then
        XLog.Error("XStaggerInvoker:Play error, stepResolver 必须是 function 或 nil, 实际: " .. type(stepResolver))
        return
    end
    if delay ~= nil and (type(delay) ~= "number" or delay < 0) then
        XLog.Error("XStaggerInvoker:Play error, delay 必须是非负数, 实际: " .. tostring(delay))
        return
    end
    if self:_IsBindDead() then
        return
    end

    self:_StopTimer()
    self._CurStep = 0
    self._IsFinished = false

    self:_BuildBuckets(count, stepResolver)
    if self._MaxStep <= 0 then
        -- 空序列跳过: 不置 _IsPlayed (否则空数据刷过一次后真实数据到达会被挡死), 也不回调 onFinish
        self._IsPlaying = false
        return
    end

    -- 叫号前逐槽位复位 (如全部隐藏), 覆盖全部 count 不漏空洞档槽位.
    -- 在 delay 等待前同步执行: 格子先就位初始态, 等待期用户看到的是已复位画面
    if self._OnReset then
        for index = 1, count do
            self._OnReset(index)
        end
    end

    self._IsPlayed = true
    self._IsPlaying = true
    if IsEditorDebug then
        XLog.Debug(string.format("[XStaggerInvoker] Play count=%d maxStep=%d interval=%dms colCount=%d delay=%dms",
                count, self._MaxStep, self._Interval, self._OrderColCount, delay or 0))
    end
    XScheduleManagerPro.ScheduleForeverEx(XStaggerInvoker._OnTick, self, self._Interval, delay or 0)
end

--- 只停不还原, 不触发 onFinish. 不解除防重播位, 重播须先 Reset.
function XStaggerInvoker:Stop()
    self:_StopTimer()
    self._IsPlaying = false
end

--- 立刻叫完剩余档位并触发 onFinish. 可在 onInvoke 内调用.
--- 补叫期间 _InvokeStep 的"onInvoke 内主动中断"守卫须放行, 故置 _IsFinishing 区分两个意图.
function XStaggerInvoker:FinishImmediately()
    if not self._IsPlaying then
        return
    end

    self:_StopTimer()
    self._IsPlaying = false
    self._IsFinishing = true

    local stepIndex = self._CurStep + 1
    while stepIndex <= self._MaxStep do
        self:_InvokeStep(stepIndex)
        stepIndex = stepIndex + 1
    end
    self._CurStep = self._MaxStep
    self._IsFinishing = false

    self:_DoFinish()
end

--- 停止并解除防重播位. 不解除 Bind.
function XStaggerInvoker:Reset()
    self:_StopTimer()
    self._IsPlaying = false
    self._IsPlayed = false
    self._IsFinished = false
    self._IsFinishing = false
    self._CurStep = 0
    self._MaxStep = 0
    self:_ClearBuckets()
end

--- 可选. 设置被动终止通知: Bind 对象销毁导致的自停时触发 (Stop/Reset/FinishImmediately 不触发).
--- 供上层在宿主已销毁, 无法再显式调 Stop 的场景收尾 (如 UI 版关 mask).
---@param onKilled fun()|nil
function XStaggerInvoker:SetOnKilled(onKilled)
    if onKilled ~= nil and type(onKilled) ~= "function" then
        XLog.Error("XStaggerInvoker:SetOnKilled error, onKilled 必须是 function 或 nil, 实际: " .. type(onKilled))
        return
    end
    self._OnKilled = onKilled
end

--- 可选. 绑定后叫号前检查对象存活, 已销毁自动 Stop. 只判销毁不判隐藏.
---@param gameObject UnityEngine.GameObject|nil 传 nil 解除绑定
function XStaggerInvoker:Bind(gameObject)
    self._BindGameObject = gameObject
end

---@return boolean
function XStaggerInvoker:IsPlaying()
    return self._IsPlaying
end

--- 本轮序列的叫号总时长 (毫秒, 不含 delay): 档数 × 档间隔.
--- Play 前或未启动返回 0; 自然播完/Stop 后保留最近一轮值不清零 (衔接场景在前轮结束后仍可取到), Reset 才归 0.
--- 供上层做"下一序列等本序列播完"的衔接编排.
---@return number
function XStaggerInvoker:GetDuration()
    if not self._IsPlaying and not self._IsPlayed then
        return 0
    end
    if self._MaxStep <= 0 then
        return 0
    end
    return self._MaxStep * self._Interval
end

---@return boolean
function XStaggerInvoker:_IsBindDead()
    -- 未绑定与已销毁须分开判: UObjIsNil 对 nil 也返回 true
    if self._BindGameObject == nil then
        return false
    end
    return XTool.UObjIsNil(self._BindGameObject)
end

--- 内置排序模式 (配置化: 值可存配置表, 经 SetOrder 传入)
XStaggerInvoker.OrderMode = {
    Linear = 1,     -- 逐个
    Diagonal = 2,   -- 对角波纹: 行+列-1
    ByRow = 3,      -- 按行: 同行共档, 整行出现
    ByColumn = 4,   -- 按列: 同列共档, 整列出现 (纵向扫)
}

--- 设置排序. 传枚举值而非调方法, 支持配置表驱动 (值来源 XStaggerInvoker.OrderMode).
--- Linear 不需要网格参数; 其余三式 colCount 须取列表实际每行格数
--- (空间参数, 管形状; 快慢由 interval 管, 两者正交; 与视觉列数不符时形状歪斜).
---@param mode number XStaggerInvoker.OrderMode 枚举值
---@param colCount number|nil 列数 (>= 1), Linear 模式忽略
---@param maxCount number|nil 参与错位的槽位上限 (通常为首屏可见数); 超出者归档位 1 立即叫号, 省略即不截断
---@param offset number|nil 整体档位偏移 (让位给宿主自身入场动画), 省略即 0
function XStaggerInvoker:SetOrder(mode, colCount, maxCount, offset)
    if mode ~= XStaggerInvoker.OrderMode.Linear
            and mode ~= XStaggerInvoker.OrderMode.Diagonal
            and mode ~= XStaggerInvoker.OrderMode.ByRow
            and mode ~= XStaggerInvoker.OrderMode.ByColumn then
        XLog.Error("XStaggerInvoker:SetOrder error, mode 必须是 OrderMode 枚举值, 实际: " .. tostring(mode))
        return
    end

    if mode ~= XStaggerInvoker.OrderMode.Linear then
        if not XTool.IsNumberValidEx(colCount) or colCount < 1 then
            XLog.Error("XStaggerInvoker:SetOrder error, 非线性模式的 colCount 必须是正数, 实际: " .. tostring(colCount))
            return
        end
        colCount = math.floor(colCount)
    end

    self._OrderMode = mode
    self._OrderColCount = mode == XStaggerInvoker.OrderMode.Linear and 1 or colCount
    self._OrderMaxCount = maxCount
    self._OrderOffset = offset or 0
end

-- 具名糖: 语义直达, 内部统一分发到 SetOrder (配置化场景直接传枚举值, 二者等价)

--- 内置排序: 线性逐个 (SetOrder(OrderMode.Linear)).
function XStaggerInvoker:SetOrderLinear()
    self:SetOrder(XStaggerInvoker.OrderMode.Linear)
end

--- 内置排序: 对角波纹, 同一条反对角线共档, 从左上扫向右下 (SetOrder(OrderMode.Diagonal, ...)).
--- colCount 为 1 时自动退化为线性 (公式恒等于 index).
function XStaggerInvoker:SetOrderGrid(colCount, maxCount, offset)
    self:SetOrder(XStaggerInvoker.OrderMode.Diagonal, colCount, maxCount, offset)
end

--- 内置排序: 按行, 同行共档, 整行整行出现, 上→下 (SetOrder(OrderMode.ByRow, ...)).
function XStaggerInvoker:SetOrderByRow(colCount, maxCount, offset)
    self:SetOrder(XStaggerInvoker.OrderMode.ByRow, colCount, maxCount, offset)
end

--- 内置排序: 按列, 同列共档, 整列整列出现, 左→右 (SetOrder(OrderMode.ByColumn, ...)).
function XStaggerInvoker:SetOrderByColumn(colCount, maxCount, offset)
    self:SetOrder(XStaggerInvoker.OrderMode.ByColumn, colCount, maxCount, offset)
end

--- 内置档位解析, Play 未传 stepResolver 时使用
---@param index number
---@return number
function XStaggerInvoker:_ResolveOrderStep(index)
    if self._OrderMaxCount and index > self._OrderMaxCount then
        return MIN_STEP
    end

    local colCount = self._OrderColCount
    local rowIndex = math.ceil(index / colCount)
    local colIndex = (index - 1) % colCount + 1

    if self._OrderMode == XStaggerInvoker.OrderMode.ByRow then
        return rowIndex + self._OrderOffset
    end
    if self._OrderMode == XStaggerInvoker.OrderMode.ByColumn then
        return colIndex + self._OrderOffset
    end
    -- Diagonal (Linear 走 colCount=1 的退化形态, 不会进这)
    return rowIndex + colIndex - 1 + self._OrderOffset
end

---@param count number
---@param stepResolver fun(index:number):number|nil
function XStaggerInvoker:_BuildBuckets(count, stepResolver)
    self:_ClearBuckets()
    self._MaxStep = 0

    for index = 1, count do
        local step = self:_ResolveStep(stepResolver, index)
        local indexList = self._Buckets[step]
        if not indexList then
            indexList = {}
            self._Buckets[step] = indexList
        end
        indexList[#indexList + 1] = index

        if step > self._MaxStep then
            self._MaxStep = step
        end
    end
end

--- 非法档位回落 MIN_STEP 而非丢弃, 丢弃会让该槽位永不被叫号.
---@param stepResolver fun(index:number):number|nil nil 即用内置排序
---@param index number
---@return number
function XStaggerInvoker:_ResolveStep(stepResolver, index)
    if stepResolver == nil then
        return self:_ResolveOrderStep(index)
    end

    local step = stepResolver(index)
    if type(step) ~= "number" then
        XLog.Error(string.format("XStaggerInvoker: stepResolver 返回值必须是 number, index: %d, 实际: %s",
                index, type(step)))
        return MIN_STEP
    end

    step = math.floor(step)
    if step < MIN_STEP then
        XLog.Error(string.format("XStaggerInvoker: stepResolver 返回档位号必须 >= %d, index: %d, 实际: %d",
                MIN_STEP, index, step))
        return MIN_STEP
    end
    return step
end

function XStaggerInvoker:_OnTick()
    if self:_IsBindDead() then
        self:Stop()
        if self._OnKilled then
            self._OnKilled()
        end
        return
    end

    self._CurStep = self._CurStep + 1
    self:_InvokeStep(self._CurStep)

    -- onInvoke 内可能已调 FinishImmediately 收尾, 判 _IsPlaying 防重复收尾
    if self._IsPlaying and self._CurStep >= self._MaxStep then
        self:_StopTimer()
        self._IsPlaying = false
        if IsEditorDebug then
            XLog.Debug(string.format("[XStaggerInvoker] Finish %d/%d 档全部叫完", self._MaxStep, self._MaxStep))
        end
        self:_DoFinish()
    end
end

---@param step number
function XStaggerInvoker:_InvokeStep(step)
    local indexList = self._Buckets[step]
    if not indexList then
        return
    end

    for listIndex = 1, #indexList do
        -- 仅拦"onInvoke 内用户主动 Stop/FinishImmediately"的中断 (此时序列已死);
        -- FinishImmediately 自身的补叫由 _IsFinishing 放行, 否则补叫循环第一步就被拦死
        if not self._IsPlaying and not self._IsFinishing then
            break
        end
        self._OnInvoke(indexList[listIndex])
    end
end

function XStaggerInvoker:_DoFinish()
    if self._IsFinished then
        return
    end
    self._IsFinished = true

    if self._OnFinish then
        self._OnFinish()
    end
end

function XStaggerInvoker:_StopTimer()
    XScheduleManagerPro.UnSchedule(XStaggerInvoker._OnTick, self)
end

function XStaggerInvoker:_ClearBuckets()
    for _, indexList in pairs(self._Buckets) do
        table.clear(indexList)
    end
end

---@param interval number
---@return number
function XStaggerInvoker:_ClampInterval(interval)
    -- 语义统一: 非 number 回落默认值; number 但低于 MIN (含 0 与负数) 夹到 MIN.
    -- (IsNumberValid 系不校验类型且把 0 当非法, 用它会让 0 错误地回落默认值而非最快档)
    if type(interval) ~= "number" then
        return DEFAULT_INTERVAL
    end
    if interval < MIN_INTERVAL then
        return MIN_INTERVAL
    end
    return interval
end

--[[ 用法示例:
local XStaggerInvoker = require("XCommon/XStaggerInvoker")

-- 线性逐个叫号 (每 100ms 叫一个)
local invoker = XStaggerInvoker.New(100, onInvoke, onReset, onFinish)
invoker:Bind(self.GameObject)            -- 可选: 绑定对象销毁时自动停
invoker:Play(10)

-- 对角波纹 (同一条反对角线共档, 每 200ms 扫一排)
-- colCount 传列表实际每行格数 (如 6 列布局传 6), 是形状参数: 传错不报错, 只是斜线歪/错拍.
-- 总档数 = 行数 + colCount - 1; 24 卡 6 列 = 9 档, 同档槽位数呈 1,2,3,4,4,4,3,2,1 橄榄形.
invoker:SetOrder(XStaggerInvoker.OrderMode.Diagonal, 6)   -- 可选 maxCount 首屏截断 / offset 整体偏移
invoker:Play(#dataList)

-- 按行 / 按列: 同行 (或同列) 共档, 整行 (整列) 一起出现
invoker:SetOrder(XStaggerInvoker.OrderMode.ByRow, 6)      -- 上→下逐行; ByColumn 为左→右逐列
invoker:Play(#dataList)

-- 首档延迟 (藏→等→叫): 复位在 Play 时同步执行, 档位推进延迟 500ms 后才开始
invoker:Play(#dataList, nil, 500)

-- 自定义节奏: Play 传 stepResolver, 返回档位号 (>= 1), 同号同档
invoker:Play(10, function(index) return index end)
]]
return XStaggerInvoker
