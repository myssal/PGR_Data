-- 优先级规则链：按 Add 顺序组成判断链，Resolve 时第一条命中（check 返回非 nil）的规则决定结果。
-- 支持链式调用，业务可自由组合判断顺序。按需 require：local XRuleChain = require("XUi/XUiLogin/XRuleChain")
---@class XRuleChain
local XRuleChain = XClass(nil, "XRuleChain")

function XRuleChain:Ctor()
    self._Rules = {} -- 有序规则列表 { reason=, check= }
    self._DefaultValue = nil -- 全不命中时的兜底结果
    self._DefaultReason = nil
end

-- 追加一条规则；check(context) 返回非 nil 即命中（其返回值即结果）。返回 self 以支持链式调用。
---@param reason any 命中时一并返回的原因标识
---@param check fun(context:any):any check 返回非 nil 命中
---@return XRuleChain
function XRuleChain:Add(reason, check)
    table.insert(self._Rules, { reason = reason, check = check })
    return self
end

-- 设置兜底结果（所有规则都不命中时返回）。返回 self 以支持链式调用。
---@return XRuleChain
function XRuleChain:Default(reason, value)
    self._DefaultReason = reason
    self._DefaultValue = value
    return self
end

-- 按 Add 顺序求值，返回 命中结果, 原因；全不命中则返回兜底值。
---@param context any
---@return any result, any reason
function XRuleChain:Resolve(context)
    for _, rule in ipairs(self._Rules) do
        local result = rule.check(context)
        if result ~= nil then
            return result, rule.reason
        end
    end
    return self._DefaultValue, self._DefaultReason
end

return XRuleChain
