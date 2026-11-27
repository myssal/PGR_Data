---@class XUiQueueElement 队列元素
---@field UiName string
---@field CheckFunc fun():boolean|nil 出队时的准入校验，返回false表示打开条件已失效
---@field PackData table table.pack打包的参数
---@field IsOpened boolean 是否已执行过打开
---@field Uuid number|nil 打开完成后记录的XUi实例UUID

-- Ui串行打开队列
-- 职责：保证队首Ui存活期间不打开下一个Ui，队首销毁后自动推进
---@class XUiQueue
local XUiQueue = XClass(nil, "XUiQueue")

--- @param name string 仅用于日志定位
function XUiQueue:Ctor(name)
    self._Name = name or "Unknown"
    ---@type XQueue
    self._Queue = XQueue.New()
    self._IsListening = false
    -- 是否按UiName去重（默认关闭）
    self._IsUnique = false
    -- 已调用Open、等打开回调回填Uuid的元素
    self._PendingElement = false
    self._OnUiOpenedHandler = handler(self, self._OnUiOpened)
    self._OnUiDestroyHandler = handler(self, self._OnUiDestroy)
    self._OnMainUiEnableHandler = handler(self, self._OnMainUiEnable)
end

--region 配置
-- 设置是否按UiName去重：开启后队列中已存在同名Ui时，重复入队会被忽略
---@param isUnique boolean
function XUiQueue:SetUnique(isUnique)
    self._IsUnique = isUnique and true or false
end
--endregion

--region 对外接口
-- 入队并在轮到时打开Ui
---@param uiName string
function XUiQueue:Open(uiName, ...)
    self:_Enqueue(uiName, nil, ...)
end

-- 入队并在轮到时打开Ui，出队瞬间先执行checkFunc做准入校验
-- checkFunc返回false表示排队期间打开条件已失效，队列就地跳过该元素
-- 约定：checkFunc必须是纯查询，不得调用队列写接口(ClearQueue等)，也不得开关Ui
---@param uiName string
---@param checkFunc fun():boolean|nil
function XUiQueue:OpenWithCheck(uiName, checkFunc, ...)
    if type(checkFunc) ~= "function" then
        XLog.Error(string.format("[XUiQueue:%s] OpenWithCheck缺少checkFunc: %s", self._Name, tostring(uiName)))
        return
    end
    self:_Enqueue(uiName, checkFunc, ...)
end

-- 队列中是否存在指定Ui（含已打开的队首）
---@param uiName string
---@return boolean
function XUiQueue:Contains(uiName)
    local isContains = false
    self._Queue:Ergodic(function(element)
        if element.UiName == uiName then
            isContains = true
        end
    end)
    return isContains
end

---@return number
function XUiQueue:Count()
    return self._Queue:Count()
end

---@return boolean
function XUiQueue:IsEmpty()
    return self._Queue:IsEmpty()
end

-- 清空队列并停止监听（不会关闭已打开的Ui）
function XUiQueue:Clear()
    self:_ClearElements()
    self:_StopListen()
end

function XUiQueue:Debug()
    local list = {}
    self._Queue:Ergodic(function(element)
        local info = string.format("IsOpened=%s,Uuid=%s", tostring(element.IsOpened), tostring(element.Uuid))
        list[#list + 1] = string.format("%s(%s)", element.UiName, info)
    end)
    XLog.Debug(string.format("[XUiQueue:%s] Count=%d, Listening=%s, [%s]", self._Name, self._Queue:Count(), tostring(self._IsListening), table.concat(list, ", ")))
end
--endregion

--region 内部实现
-- 清空元素（不动监听）
function XUiQueue:_ClearElements()
    self._PendingElement = false
    self._Queue:Clear()
end

---@return XUiQueueElement
function XUiQueue:_DequeueElement()
    local element = self._Queue:Dequeue()
    if self._PendingElement == element then
        self._PendingElement = false
    end
    return element
end

function XUiQueue:_Enqueue(uiName, checkFunc, ...)
    if string.IsNilOrEmpty(uiName) then
        XLog.Error(string.format("[XUiQueue:%s] 入队的UiName为空", self._Name))
        return
    end
    if self._IsUnique and self:Contains(uiName) then
        return
    end

    ---@type XUiQueueElement
    local element = {
        UiName = uiName,
        CheckFunc = checkFunc,
        PackData = table.pack(...),
        IsOpened = false,
        Uuid = nil,
    }
    self._Queue:Enqueue(element)
    self:_StartListen()
    self:_CheckNextUi()
end

-- 打开队首元素
---@param element XUiQueueElement
---@return boolean 是否真正打开了Ui
function XUiQueue:_TryOpenElement(element)
    element.IsOpened = true
    local checkFunc = element.CheckFunc
    if checkFunc then
        -- 置空避免重复执行，也断开闭包引用
        element.CheckFunc = nil
        local isOk, ret = pcall(checkFunc)
        if not isOk then
            XLog.Error(string.format("[XUiQueue:%s] %s准入校验出错: %s", self._Name, element.UiName, tostring(ret)))
            return false
        end
        if ret == false then
            return false
        end
        if self._Queue:Peek() ~= element then
            return false
        end
    end

    local packData = element.PackData
    element.PackData = nil
    self._PendingElement = element
    XLuaUiManager.OpenWithCallback(element.UiName, self._OnUiOpenedHandler, table.unpack(packData, 1, packData.n))
    if XLuaUiManager.IsUiLoad(element.UiName) or XLuaUiManager.IsUiPushing(element.UiName) then
        return true
    end
    self._PendingElement = false
    XLog.Warning(string.format("[XUiQueue:%s] %s未进入打开流程，跳过", self._Name, element.UiName))
    return false
end

-- 推进队列：队首未打开则打开它；打开失败（未真正开Ui）则就地跳过继续推进
function XUiQueue:_CheckNextUi()
    if CS.XUiManager.Instance.ClosingAll then
        XLog.Warning(string.format("[XUiQueue:%s] 界面全关，清空队列", self._Name))
        self:_ClearElements()
        return
    end

    while not self._Queue:IsEmpty() do
        ---@type XUiQueueElement
        local element = self._Queue:Peek()
        if element.IsOpened then
            break
        end
        if self:_TryOpenElement(element) then
            -- 真正打开了Ui，等其销毁事件驱动出队
            break
        end
        -- 未真正打开Ui时不会有销毁事件驱动出队，需就地推进
        -- 判队首未变：打开过程中若同步触发了销毁事件会重入出队，这里不能再删一个
        if self._Queue:Peek() ~= element then
            break
        end
        self:_DequeueElement()
    end

    if self._Queue:IsEmpty() then
        self:_ClearElements()
    end
end

-- 打开完成回调：记录实例UUID，供销毁时精确匹配
---@param ui XUi
function XUiQueue:_OnUiOpened(ui)
    if not ui then
        return
    end
    ---@type XUiQueueElement
    local element = self._PendingElement
    if not element then
        return
    end
    if ui.UiData.UiName ~= element.UiName then
        return
    end
    self._PendingElement = false
    element.Uuid = ui.UUID
end

-- 队首Ui销毁：按UUID精确匹配，其它Ui的销毁直接忽略
function XUiQueue:_OnUiDestroy(evt, args)
    ---@type XUi
    local ui = args and args[0]
    if not ui then
        return
    end
    ---@type XUiQueueElement
    local element = self._Queue:Peek()
    if not element or not element.IsOpened then
        return
    end
    if element.Uuid then
        if ui.UUID ~= element.Uuid then
            return
        end
    elseif ui.UiData.UiName ~= element.UiName then
        -- 打开回调还没回来，退化为按名匹配
        return
    end
    self:_DequeueElement()
    self:_CheckNextUi()
end

-- 回到主界面
function XUiQueue:_OnMainUiEnable()
    self:Clear()
end

function XUiQueue:_StartListen()
    if self._IsListening then
        return
    end
    self._IsListening = true
    CS.XGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_UI_DESTROY, self._OnUiDestroyHandler)
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_ENABLE, self._OnMainUiEnableHandler)
end

function XUiQueue:_StopListen()
    if not self._IsListening then
        return
    end
    self._IsListening = false
    CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_UI_DESTROY, self._OnUiDestroyHandler)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_ENABLE, self._OnMainUiEnableHandler)
end
--endregion

return XUiQueue
