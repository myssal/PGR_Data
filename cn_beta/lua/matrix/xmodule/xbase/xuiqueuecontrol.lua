local XUiQueue = require("XCommon/XUiQueue")
-- Ui串行打开队列的Control封装
-- 用法：
--     self.UiQueue = self:AddSubControl(XUiQueueControl)             -- 在主Control的OnInit中
--     self.UiQueue:Open("UiXxx", arg1)                               -- 排队打开
--     self.UiQueue:OpenWithCheck("UiXxx", function() return ok end)  -- 排队打开，出队时先校验
---@class XUiQueueControl : XControl
---@field private _UiQueue XUiQueue
local XUiQueueControl = XClass(XControl, "XUiQueueControl")

function XUiQueueControl:OnInit()
    self._UiQueue = false
    self._IsUnique = false
end

function XUiQueueControl:OnRelease()
    if self._UiQueue then
        self._UiQueue:Clear()
        self._UiQueue = false
    end
end

---@param uiName string 仅用于日志定位
---@return boolean 是否已释放
function XUiQueueControl:_CheckReleased(uiName)
    if not self:GetIsRelease() then
        return false
    end
    XLog.Error(string.format("[XUiQueueControl:%s] Control已释放，忽略入队: %s", self:GetId(), tostring(uiName)))
    return true
end

---@private
---@return XUiQueue
function XUiQueueControl:_GetQueue()
    if not self._UiQueue then
        self._UiQueue = XUiQueue.New(self:GetId())
        self._UiQueue:SetUnique(self._IsUnique)
    end
    return self._UiQueue
end

--region 队列接口转发
-- 入队并在轮到时打开Ui
---@param uiName string
function XUiQueueControl:Open(uiName, ...)
    if self:_CheckReleased(uiName) then
        return
    end
    self:_GetQueue():Open(uiName, ...)
end

-- 入队并在轮到时打开Ui，出队瞬间先执行checkFunc校验，返回false则跳过该元素
-- checkFunc须为纯查询：不得调用队列写接口(ClearQueue等)，也不得开关Ui
---@param uiName string
---@param checkFunc fun():boolean|nil
function XUiQueueControl:OpenWithCheck(uiName, checkFunc, ...)
    if self:_CheckReleased(uiName) then
        return
    end
    self:_GetQueue():OpenWithCheck(uiName, checkFunc, ...)
end

-- 设置是否按UiName去重
---@param isUnique boolean
function XUiQueueControl:SetUnique(isUnique)
    self._IsUnique = isUnique and true or false
    if self._UiQueue then
        self._UiQueue:SetUnique(self._IsUnique)
    end
end

-- 队列中是否存在指定Ui
---@param uiName string
---@return boolean
function XUiQueueControl:Contains(uiName)
    if not self._UiQueue then
        return false
    end
    return self._UiQueue:Contains(uiName)
end

---@return number
function XUiQueueControl:Count()
    if not self._UiQueue then
        return 0
    end
    return self._UiQueue:Count()
end

---@return boolean
function XUiQueueControl:IsEmpty()
    if not self._UiQueue then
        return true
    end
    return self._UiQueue:IsEmpty()
end

-- 清空队列（不会关闭已打开的Ui）
function XUiQueueControl:ClearQueue()
    if not self._UiQueue then
        return
    end
    self._UiQueue:Clear()
end

function XUiQueueControl:Debug()
    if not self._UiQueue then
        XLog.Debug(string.format("[XUiQueueControl:%s] 队列未创建", self:GetId()))
        return
    end
    self._UiQueue:Debug()
end
--endregion

return XUiQueueControl
