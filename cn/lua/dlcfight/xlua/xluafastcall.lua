--v3
-- 每个 LuaEnv 独立加载；全局入口由 C# 注入，不在 Lua 中创建全局变量。
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
local FastCall = {}
--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local type = type
local rawget = rawget
local rawset = rawset
local next = next
local getmetatable = getmetatable
local getupvalue = debug.getupvalue
local gmatch = string.gmatch
local Error = XLog.Error
local tostring = tostring
--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 每个类型保留独立的注册信息及原方法，生命周期与所属 LuaEnv 一致。
local _types = {}
--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

-- 名称与 Binding.Configured.cs 的注册回调约定一致。
---@param mt table
---@param name string
---@param fast table
---@param names string
function FastCall._RegisterType(mt, name, fast, names)
    if type(mt) ~= "table" or type(fast) ~= "table" or type(name) ~= "string" or type(names) ~= "string" then
        Error("FastCall 注册信息无效，调用会走普通 XLua Wrap 函数：" .. tostring(name))
        return
    end
    if _types[name] ~= nil then
        Error("FastCall 类型重复注册，调用仍按之前安装的方式执行：" .. name)
        return
    end
    local index = rawget(mt, "__index")
    if type(index) ~= "function" then
        Error("FastCall 不支持当前 XLua 索引布局，调用会走普通 XLua Wrap 函数：" .. name)
        return
    end
    local _, methods = getupvalue(index, 1)
    if type(methods) ~= "table" then
        Error("FastCall 不支持当前 XLua 方法表布局，调用会走普通 XLua Wrap 函数：" .. name)
        return
    end
    -- 每个类型独立持有配置表，保留到所属 LuaEnv 销毁。
    local allowed = {}
    for method in gmatch(names, "[^\n]+") do
        if type(rawget(methods, method)) == "function" then
            allowed[method] = true
        else
            Error("FastCall 缺少原 Wrap，跳过优化；该方法无法回退：" .. name .. "." .. method)
        end
    end
    _types[name] = { Methods = methods, Fast = fast, Allowed = allowed, Originals = false }
end

---@param typeName string
---@param replacements table<string, function>
function FastCall.InstallProxyMethodsByType(typeName, replacements)
    local info = _types[typeName]
    if info == nil then
        Error("FastCall 类型未注册，调用会走普通 XLua Wrap 函数：" .. tostring(typeName))
        return
    end
    if info.Originals ~= false then
        Error("FastCall 类型已安装，调用仍按之前安装的方式执行：" .. typeName)
        return
    end
    if type(replacements) ~= "table" or getmetatable(replacements) ~= nil then
        Error("FastCall 需要普通适配函数表，调用会走普通 XLua Wrap 函数：" .. typeName)
        return
    end
    local methods = info.Methods
    local fast = info.Fast
    local allowed = info.Allowed
    -- 原方法表由当前类型独立持有，安装后保留，不能与其他类型共用。
    local originals = {}
    for name, fn in next, replacements do
        if type(name) ~= "string" or not allowed[name] then
            Error("FastCall 适配方法未配置或缺少原 Wrap，跳过优化：" .. typeName .. "." .. tostring(name))
        elseif type(fn) ~= "function" or type(rawget(fast, name)) ~= "function" then
            Error("FastCall 适配入口无效，调用会走普通 XLua Wrap 函数：" .. typeName .. "." .. name)
        else
            local old = rawget(methods, name)
            if type(old) ~= "function" then
                Error("FastCall 缺少原方法，跳过优化；该方法无法回退：" .. typeName .. "." .. name)
            else
                originals[name] = old
            end
        end
    end
    for name in next, allowed do
        if rawget(replacements, name) == nil then
            Error("FastCall 缺少适配函数，请重新生成；调用会走普通 XLua Wrap 函数：" .. typeName .. "." .. name)
        end
    end
    -- 只安装校验通过的方法，其他方法保持原 Wrap；不在运行时捕获异常重试，避免重复业务副作用。
    info.Originals = originals
    for name in next, originals do
        rawset(methods, name, rawget(replacements, name))
    end
end

return FastCall
