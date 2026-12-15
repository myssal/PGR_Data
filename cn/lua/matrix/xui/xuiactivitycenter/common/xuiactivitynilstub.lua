---@class XUiActivityNilStub 空操作单例：面板/Entry 销毁或组件不存在时的安全兜底
---任意方法调用 → NOOP（空函数），空对象模式（Rule 8）
local XUiActivityNilStub = {}
local NOOP = function() end
setmetatable(XUiActivityNilStub, { __index = function() return NOOP end })
return XUiActivityNilStub
