--v4
-- 文档见 LuaFastTestDocs.lua，用例清单见 LuaFastTestCases.lua；运行仅需本文件。
-- 独立诊断入口：显式 Run 才创建测试对象；不修改战斗 Proxy 或全局方法表。
-- 本文件有意进行跨语言递归、非法输入及生命周期误用，用于验证错误保护边界。
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
local Test = {}
--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local assert = assert
local error = error
local type = type
local tostring = tostring
local pcall = pcall
local pairs = pairs
local ipairs = ipairs
local select = select
local pack = table.pack
local unpack = table.unpack
local concat = table.concat
local sort = table.sort
local format = string.format
local rep = string.rep
local byte = string.byte
local sub = string.sub
local find = string.find
local min = math.min
local huge = math.huge
--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local VERSION = "2026-11-19.1"
local LIMIT = 32
local LONG_MIN = -9223372036854775807 - 1
local LONG_MAX = 9223372036854775807
local LANGUAGE = "中文日本語한국어Русскийالعربيةहिन्दीé é😀𠮷"
local CONTROL = "\0start\0\r\n\t\"\\end\0"
local LENGTHS = { 0, 1, 7, 8, 9, 39, 40, 41, 255, 256, 257, 4095, 4096, 4097, 65535, 65536, 65537, 131072 }
local DEPTHS = { 1, 2, 8, 16, 31, 32, 33, 64 }
local PATHS = { "FASTCALL" }
local TYPES = { "Int", "Byte", "Long", "Float", "Double", "Bool", "String" }
--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param value string
---@return string
local function StringInfo(value)
    local hash = 2166136261
    local chars = {}
    for i = 1, #value do
        local b = byte(value, i)
        hash = (hash ~ b) * 16777619 & 0xffffffff
        if b < 32 or b > 126 or b == 34 or b == 92 then
            chars[i] = format("\\x%02x", b)
        else
            chars[i] = sub(value, i, i)
        end
    end
    return format("string(bytes=%d,fnv=%08x):\"%s\"", #value, hash, concat(chars))
end

---@param value any
---@param seen table
---@return string
local function Describe(value, seen)
    local kind = type(value)
    if kind == "string" then
        return StringInfo(value)
    end
    if kind == "number" then
        if value ~= value then
            return "number:NaN"
        end
        if value == 0 and 1 / value < 0 then
            return "number:-0"
        end
        return (math.type(value) or kind) .. ":" .. tostring(value)
    end
    if kind ~= "table" then
        return kind .. ":" .. tostring(value)
    end
    if seen[value] then
        return "table-ref:" .. seen[value]
    end
    seen.Count = seen.Count + 1
    local id = seen.Count
    seen[value] = id
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    sort(keys, function(a, b)
        return type(a) .. tostring(a) < type(b) .. tostring(b)
    end)
    local parts = { "table#" .. id .. "{" }
    for _, key in ipairs(keys) do
        parts[#parts + 1] = "[" .. Describe(key, seen) .. "]=" .. Describe(value[key], seen) .. ";"
    end
    parts[#parts + 1] = "}"
    return concat(parts)
end

---@param values table
---@return string
local function DescribeArgs(values)
    local parts = { "count=" .. values.n }
    local seen = { Count = 0 }
    for i = 1, values.n do
        parts[#parts + 1] = " #" .. i .. "=" .. Describe(values[i], seen)
    end
    return concat(parts)
end

---@param actual any
---@param expected any
---@param label string|nil
local function Equal(actual, expected, label)
    if type(expected) == "number" and expected ~= expected then
        assert(type(actual) == "number" and actual ~= actual, (label or "value") .. ": expected NaN")
    else
        assert(type(actual) == type(expected) and actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. " (" .. type(expected) .. "), got " .. tostring(actual) .. " (" .. type(actual) .. ")")
        if type(expected) == "number" and expected == 0 then
            assert(1 / actual == 1 / expected, (label or "value") .. ": zero sign mismatch")
        end
    end
end

---@param actual table
---@param expected table
local function EqualArgs(actual, expected)
    Equal(actual.n, expected.n, "return count")
    for i = 1, expected.n do
        Equal(actual[i], expected[i], "return #" .. i)
    end
end

---@class LuaFastCallTestRunner
---@field Primary StatusSyncFight.XLuaFastCallTest
---@field Peer StatusSyncFight.XLuaFastCallTest
---@field Fast table
---@field Case string
---@field Depth integer
---@field Call integer
---@field Parent integer
---@field Verbose boolean
---@field ReentryPath string
---@field Alternate boolean
---@field CallbackThrows boolean
---@field WriterInCallback boolean
---@field GcInCallback boolean
---@field Comparisons integer
---@field ExpectedDifferences integer
---@field Comparing boolean
---@field ReferenceMode boolean
---@field ReferencePrimary StatusSyncFight.XLuaFastCallTest
---@field ReferencePeer StatusSyncFight.XLuaFastCallTest
---@field CompareFailure string|boolean
---@field Replay string|boolean
---@field CatchInner boolean
---@field CatchLimit boolean
---@field CatchBusy boolean
---@field Notes table
---@param runner LuaFastCallTestRunner
---@param path string
---@param method string
---@param target StatusSyncFight.XLuaFastCallTest
---@param ... any
---@return table
local function InvokeRaw(runner, path, method, target, ...)
    if runner.ReferenceMode then
        if target == runner.Primary then
            target = runner.ReferencePrimary
        elseif target == runner.Peer then
            target = runner.ReferencePeer
        end
    end
    runner.Call = runner.Call + 1
    local call = runner.Call
    local parent = runner.Parent
    runner.Parent = call
    runner.Depth = runner.Depth + 1
    local context = "case=" .. runner.Case .. "][path=" .. path .. "][call=" .. call .. "][parent=" .. parent .. "][depth=" .. runner.Depth .. "][method=" .. method
    target:SetContext(context)
    if runner.Verbose then
        runner.Primary:WriteLog("[LFC][" .. context .. "][LUA_SEND] " .. DescribeArgs(pack(...)))
    end
    local fn = target[method]
    if path == "FASTCALL" then
        fn = assert(runner.Fast[method], "Missing generated FastCall method: " .. method)
    end
    -- 每个边界单独捕获，以记录失败阶段，并恢复测试自己的调用上下文。
    local outcome = pack(pcall(fn, target, ...))
    runner.Depth = runner.Depth - 1
    runner.Parent = parent
    if not outcome[1] then
        runner.Primary:WriteLog("[LFC][" .. context .. "][LUA_ERROR] " .. tostring(outcome[2]))
        error(outcome[2], 0)
    end
    local result = { n = outcome.n - 1 }
    for i = 2, outcome.n do
        result[i - 1] = outcome[i]
    end
    if runner.Verbose then
        runner.Primary:WriteLog("[LFC][" .. context .. "][LUA_RECV] " .. DescribeArgs(result))
    end
    return result
end

---@param runner LuaFastCallTestRunner
---@param path string
---@param method string
---@param target StatusSyncFight.XLuaFastCallTest
---@param ... any
---@return table
local function Invoke(runner, path, method, target, ...)
    if path ~= "FASTCALL" or runner.Depth ~= 0 or runner.Comparing then
        return InvokeRaw(runner, path, method, target, ...)
    end
    runner.Comparing = true
    runner.ReferenceMode = true
    runner.ReentryPath = "WRAP"
    runner.Primary:BeginCapture()
    local ordinary = pack(pcall(InvokeRaw, runner, "WRAP", method, target, ...))
    local received = runner.Primary:EndCapture()
    runner.ReferenceMode = false
    runner.ReentryPath = "FASTCALL"
    runner.Primary:BeginCapture()
    local fast = pack(pcall(InvokeRaw, runner, "FASTCALL", method, target, ...))
    local actualReceived = runner.Primary:EndCapture()
    runner.Comparing = false
    runner.Comparisons = runner.Comparisons + 1
    local firstArgument, secondArgument = ...
    local checked, message = pcall(function()
        -- 只有明确列出的超深重入允许两条路径行为不同。
        if (method == "Reenter" or method == "ReenterOther") and firstArgument > LIMIT then
            assert(ordinary[1], "Wrap depth control failed")
            EqualArgs(ordinary[2], pack(secondArgument, firstArgument))
            assert(not fast[1] and find(tostring(fast[2]), "XLuaFastCall nesting limit", 1, true), "missing FastCall depth limit")
            runner.ExpectedDifferences = runner.ExpectedDifferences + 1
            return
        end
        Equal(fast[1], ordinary[1], "Wrap/FastCall success")
        if not runner.CatchLimit then
            Equal(actualReceived, received, "C# received arguments / method entry sequence")
        else
            runner.ExpectedDifferences = runner.ExpectedDifferences + 1
        end
        if ordinary[1] then
            EqualArgs(fast[2], ordinary[2])
            for i = 1, ordinary[2].n do
                if type(ordinary[2][i]) == "number" then
                    Equal(math.type(fast[2][i]), math.type(ordinary[2][i]), "numeric subtype #" .. i)
                end
            end
        else
            for _, marker in ipairs({ "invalid arguments", "LFC_EXPECTED", "LFC_LEAF", "LFC_LUA_CALLBACK" }) do
                Equal(find(tostring(fast[2]), marker, 1, true) ~= nil, find(tostring(ordinary[2]), marker, 1, true) ~= nil, "error category " .. marker)
            end
        end
    end)
    if not checked then
        runner.CompareFailure = runner.CompareFailure or tostring(message) .. "; replay=" .. tostring(runner.Replay)
        error(message, 0)
    end
    if path == "WRAP" then
        fast = ordinary
    end
    if not fast[1] then
        error(fast[2], 0)
    end
    return fast[2]
end

---@param fn function
---@param fragment string|nil
local function ExpectError(fn, fragment)
    local ok, message = pcall(fn)
    assert(not ok, "expected a catchable error, but call succeeded")
    if fragment then
        assert(find(tostring(message), fragment, 1, true), "unexpected error: " .. tostring(message))
    end
end

---@param runner LuaFastCallTestRunner
local function Recover(runner)
    EqualArgs(Invoke(runner, "FASTCALL", "EchoInt", runner.Primary, 1979), pack(1979))
    EqualArgs(Invoke(runner, "FASTCALL", "StringResults", runner.Primary, "recovery", "safe", "before"), pack("recovery", "safe", "", nil))
    local result = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 9, "", 0)
    Equal(type(result[1]), "table")
    Equal(next(result[1]), nil)
end

---@param cases table
---@param id string
---@param run function
local function Add(cases, id, run)
    cases[#cases + 1] = { Id = id, Run = run }
end

---@param cases table
local function AddPrimitives(cases)
    local samples = {
        Int = { 0, 1, -1, -2147483648, 2147483647 },
        Byte = { 0, 1, 127, 128, 255 },
        Long = { 0, 1, -1, -2147483649, 2147483648, LONG_MIN, LONG_MAX, 9007199254740991, 9007199254740992, 9007199254740993, -9007199254740993 },
        Float = { 0.0, -0.0, 1.25, -1.25, 0 / 0, huge, -huge, 1.401298464324817e-45, 3.4028234663852886e38 },
        Double = { 0.0, -0.0, 0.1, -1.25, 0 / 0, huge, -huge, 4.9406564584124654e-324, 1.7976931348623157e308 },
        Bool = { false, true },
        String = { "", "ASCII", LANGUAGE, CONTROL },
    }
    for _, kind in ipairs(TYPES) do
        for index, value in ipairs(samples[kind]) do
            for _, path in ipairs(PATHS) do
                Add(cases, "Primitive." .. kind .. "." .. index .. "." .. path, function(runner)
                    EqualArgs(Invoke(runner, path, "Echo" .. kind, runner.Primary, value), pack(value))
                    EqualArgs(Invoke(runner, path, "Out" .. kind, runner.Primary, value), pack(value))
                    local replacement = samples[kind][#samples[kind]]
                    EqualArgs(Invoke(runner, path, "Ref" .. kind, runner.Primary, value, replacement), pack(value, replacement, value))
                end)
            end
        end
    end
    for _, path in ipairs(PATHS) do
        Add(cases, "Primitive.NullString." .. path, function(runner)
            EqualArgs(Invoke(runner, path, "EchoString", runner.Primary, nil), pack(nil))
            EqualArgs(Invoke(runner, path, "RefString", runner.Primary, "", nil), pack("", nil, ""))
            EqualArgs(Invoke(runner, path, "RefString", runner.Primary, nil, ""), pack(nil, "", nil))
            EqualArgs(Invoke(runner, path, "OutString", runner.Primary, nil), pack(nil))
        end)
        Add(cases, "Primitive.FloatRounding." .. path, function(runner)
            EqualArgs(Invoke(runner, path, "EchoFloat", runner.Primary, 0.1), pack(0.10000000149011612))
        end)
        Add(cases, "Signature.Basic." .. path, function(runner)
            EqualArgs(Invoke(runner, path, "NoResult", runner.Primary), pack())
            EqualArgs(Invoke(runner, path, "OutOnly", runner.Primary), pack(-17, 255, LONG_MAX, 1.25, -2.5, false, "独立返回😀"))
            EqualArgs(Invoke(runner, path, "AllDefaults", runner.Primary), pack("defaults-ok"))
            EqualArgs(Invoke(runner, path, "AllDefaults", runner.Primary, -17, 255, 9007199254740993, 1.25, -2.5, false, nil), pack("defaults-ok"))
            EqualArgs(Invoke(runner, path, "Mixed", runner.Primary, -17, 255, LONG_MAX, 1.25, -0.5, false, LANGUAGE), pack(LANGUAGE, -17, 255, LONG_MAX, 1.25, -0.5, false, LANGUAGE))
            EqualArgs(Invoke(runner, path, "Defaults", runner.Primary, 10), pack(19))
            EqualArgs(Invoke(runner, path, "Defaults", runner.Primary, 10, 3), pack(15))
            EqualArgs(Invoke(runner, path, "Defaults", runner.Primary, 10, 3, "abc"), pack(16))
            EqualArgs(Invoke(runner, path, "Defaults", runner.Primary, 10, 3, nil, true), pack(13))
            EqualArgs(Invoke(runner, path, "Defaults", runner.Primary, 10, 3, "abc", false), pack(10))
            EqualArgs(Invoke(runner, path, "Overload", runner.Primary, 7), pack("int:7"))
            EqualArgs(Invoke(runner, path, "Overload", runner.Primary, "7"), pack("string:7"))
            EqualArgs(Invoke(runner, path, "Overload", runner.Primary, 7, true), pack("pair:7:True"))
            local inputs = {}
            local expected = 0
            for i = 1, 32 do
                inputs[i] = i * 3 - 41
                expected = expected + inputs[i] * i
            end
            EqualArgs(Invoke(runner, path, "Inputs32", runner.Primary, unpack(inputs)), pack(expected))
            EqualArgs(Invoke(runner, path, "Inputs32", runner.Primary, unpack(inputs, 1, 31)), pack(expected - inputs[32] * 32))
            local outputs = { n = 16 }
            for i = 1, 16 do
                outputs[i] = i - 1
            end
            EqualArgs(Invoke(runner, path, "Outputs16", runner.Primary), outputs)
            local longs = { LONG_MIN, LONG_MAX, 9007199254740991, 9007199254740992, 9007199254740993, -9007199254740993 }
            for index, value in ipairs(longs) do
                EqualArgs(Invoke(runner, path, "LongValue", runner.Primary, index - 1), pack(value))
            end
            local doubles = { 0 / 0, huge, -huge, -0.0, 4.9406564584124654e-324, 1.7976931348623157e308 }
            for index, value in ipairs(doubles) do
                EqualArgs(Invoke(runner, path, "DoubleValue", runner.Primary, index - 1), pack(value))
            end
        end)
    end
end

---@param cases table
local function AddStrings(cases)
    for _, length in ipairs(LENGTHS) do
        Add(cases, "String.ASCII." .. length, function(runner)
            local value = rep("a", length)
            for _, path in ipairs(PATHS) do
                EqualArgs(Invoke(runner, path, "EchoString", runner.Primary, value), pack(value))
                EqualArgs(Invoke(runner, path, "BuildString", runner.Primary, 0, length), pack(value))
                EqualArgs(Invoke(runner, path, "VerifyString", runner.Primary, 0, length, value), pack(true))
                EqualArgs(Invoke(runner, path, "RefString", runner.Primary, value, "replace"), pack(value, "replace", value))
            end
        end)
    end
    local specs = { { 1, LANGUAGE, 1 }, { 1, LANGUAGE, 100 }, { 2, CONTROL, 1 }, { 2, CONTROL, 400 }, { 3, "中", 13 }, { 3, "中", 14 }, { 3, "中", 1365 }, { 3, "中", 1366 }, { 4, "😀", 10 }, { 4, "😀", 11 }, { 4, "😀", 683 }, { 4, "😀", 1024 } }
    for i, spec in ipairs(specs) do
        Add(cases, "String.Unicode." .. i, function(runner)
            local expected = rep(spec[2], spec[3])
            for _, path in ipairs(PATHS) do
                EqualArgs(Invoke(runner, path, "BuildString", runner.Primary, spec[1], spec[3]), pack(expected))
                EqualArgs(Invoke(runner, path, "EchoString", runner.Primary, expected), pack(expected))
                EqualArgs(Invoke(runner, path, "VerifyString", runner.Primary, spec[1], spec[3], expected), pack(true))
            end
        end)
    end
    local totals = { { 2048, 2048 }, { 2048, 2049 }, { 4096, 0 }, { 4097, 1 }, { 0, 65537 } }
    for i, sizes in ipairs(totals) do
        Add(cases, "String.MultiReturn." .. i, function(runner)
            local a = rep("A", sizes[1])
            local b = rep("B", sizes[2])
            for _, path in ipairs(PATHS) do
                EqualArgs(Invoke(runner, path, "StringResults", runner.Primary, a, b, "old"), pack(a, b, "", nil))
                EqualArgs(Invoke(runner, path, "Mixed", runner.Primary, 17, 255, LONG_MIN, 1.25, 0.5, true, b), pack(b, 17, 255, LONG_MIN, 1.25, 0.5, true, b))
            end
        end)
    end
    Add(cases, "String.InvalidUtf16", function(runner)
        EqualArgs(Invoke(runner, "FASTCALL", "BuildString", runner.Primary, 5, 1), pack("�"))
    end)
    Add(cases, "String.MultibyteCacheBoundary", function(runner)
        for padding = 0, 2 do
            local value = rep("中", 13) .. rep("a", padding)
            Equal(#value, 39 + padding)
            EqualArgs(Invoke(runner, "FASTCALL", "EchoString", runner.Primary, value), pack(value))
            EqualArgs(Invoke(runner, "FASTCALL", "RefString", runner.Primary, value, value), pack(value, value, value))
        end
    end)
    local invalid = { "\xff", "\xc0\xaf", "\xe4\xb8", "\xed\xa0\x80", "A\0\xffB", "A\xc2\0B", rep("a", 41) .. "\xc2\0tail" }
    for i, value in ipairs(invalid) do
        Add(cases, "String.InvalidUtf8Compatibility." .. i, function(runner)
            local ordinary = pack(pcall(Invoke, runner, "WRAP", "EchoString", runner.Primary, value))
            local fast = pack(pcall(Invoke, runner, "FASTCALL", "EchoString", runner.Primary, value))
            Equal(fast[1], ordinary[1], "UTF8 success must match xLua")
            if ordinary[1] then
                EqualArgs(fast[2], ordinary[2])
            end
        end)
    end
    Add(cases, "String.InvalidUtf8ByteSweep", function(runner)
        local methods = { "EchoString", "RefString", "Overload" }
        for code = 0, 255 do
            for variant = 1, 2 do
                local value = string.char(code)
                if variant == 2 then
                    value = rep("a", 41) .. value .. "\0tail"
                end
                for _, method in ipairs(methods) do
                    local args = pack(value)
                    if method == "RefString" then
                        args = pack(value, value)
                    end
                    local ordinary = pack(pcall(Invoke, runner, "WRAP", method, runner.Primary, unpack(args, 1, args.n)))
                    local fast = pack(pcall(Invoke, runner, "FASTCALL", method, runner.Primary, unpack(args, 1, args.n)))
                    Equal(fast[1], ordinary[1], "UTF8 byte " .. code .. ", variant " .. variant .. ", method " .. method)
                    if ordinary[1] then
                        EqualArgs(fast[2], ordinary[2])
                    end
                end
            end
        end
    end)
    Add(cases, "String.CacheAndGC", function(runner)
        for round = 1, 3 do
            for i = 1, 300 do
                local value = "cache:" .. round .. ":" .. i .. ":中\0"
                EqualArgs(Invoke(runner, "FASTCALL", "EchoString", runner.Primary, value), pack(value))
            end
            collectgarbage("collect")
        end
    end)
end

---@param cases table
local function AddTolerance(cases)
    local wrongFunction = function()
    end
    local inputs = { pack(), pack(nil), pack(true), pack(false), pack("17"), pack("bad"), pack({}), pack(wrongFunction), pack(1.5), pack(huge), pack(0 / 0), pack(2147483648), pack(-1), pack(256), pack(7, 8, 9) }
    for _, kind in ipairs(TYPES) do
        for index, args in ipairs(inputs) do
            Add(cases, "Tolerance." .. kind .. "." .. index, function(runner)
                local ordinary = pack(pcall(Invoke, runner, "WRAP", "Echo" .. kind, runner.Primary, unpack(args, 1, args.n)))
                local fast = pack(pcall(Invoke, runner, "FASTCALL", "Echo" .. kind, runner.Primary, unpack(args, 1, args.n)))
                Equal(fast[1], ordinary[1], "Wrap/FastCall success differs")
                if ordinary[1] then
                    EqualArgs(fast[2], ordinary[2])
                end
            end)
        end
    end
    Add(cases, "Tolerance.ExcessInputs", function(runner)
        local args = {}
        for i = 1, 128 do
            args[i] = i
        end
        EqualArgs(Invoke(runner, "FASTCALL", "EchoInt", runner.Primary, unpack(args)), pack(1))
        EqualArgs(Invoke(runner, "FASTCALL", "Inputs32", runner.Primary, unpack(args)), pack(11440))
        EqualArgs(Invoke(runner, "FASTCALL", "Inputs32", runner.Primary), pack(0))
    end)
    Add(cases, "Tolerance.StrictArguments", function(runner)
        local wrong = { pack(), pack({}), pack(1, true, 3), pack(true) }
        for _, args in ipairs(wrong) do
            ExpectError(function()
                Invoke(runner, "FASTCALL", "Overload", runner.Primary, unpack(args, 1, args.n))
            end, "invalid arguments")
        end
        ExpectError(function()
            Invoke(runner, "FASTCALL", "Defaults", runner.Primary)
        end, "invalid arguments")
        ExpectError(function()
            Invoke(runner, "FASTCALL", "Defaults", runner.Primary, 1, 2, "a", true, 5)
        end, "invalid arguments")
    end)
    Add(cases, "Tolerance.Receiver", function(runner)
        local fn = runner.Fast.EchoInt
        for _, args in ipairs({ pack(), pack(nil, 1), pack({}, 1), pack({ handle = runner.Primary.handle }, 1), pack(1, 1) }) do
            local ordinary = pack(pcall(runner.Primary.EchoInt, unpack(args, 1, args.n)))
            local fast = pack(pcall(fn, unpack(args, 1, args.n)))
            runner.Comparisons = runner.Comparisons + 1
            Equal(fast[1], ordinary[1], "invalid receiver outcome")
            assert(not fast[1], "invalid receiver unexpectedly accepted")
            runner.Primary:WriteLog("[LFC][RECEIVER_COMPARE] WRAP=" .. tostring(ordinary[2]) .. " FASTCALL=" .. tostring(fast[2]))
        end
        ExpectError(function()
            fn()
        end, "Wrong argument count")
        ExpectError(function()
            fn({}, 1)
        end, "self")
        ExpectError(function()
            fn({ handle = runner.Primary.handle }, 1)
        end, "self")
        ExpectError(function()
            fn(1, 1)
        end, "self")
        local released = runner.Primary:CreatePeer()
        local initialOk, initialError = pcall(function()
            EqualArgs(Invoke(runner, "FASTCALL", "EchoInt", released, 71), pack(71))
        end)
        released:Dispose()
        assert(initialOk, initialError)
        local replacement = runner.Primary:CreatePeer()
        local checked, message = pcall(function()
            ExpectError(function()
                Invoke(runner, "FASTCALL", "EchoInt", released, 1)
            end, "Expired Proxy handle")
            EqualArgs(Invoke(runner, "FASTCALL", "EchoInt", replacement, 83), pack(83))
        end)
        replacement:Dispose()
        assert(checked, message)
    end)
    Add(cases, "Tolerance.CSharpException", function(runner)
        ExpectError(function()
            Invoke(runner, "FASTCALL", "ThrowError", runner.Primary, LANGUAGE .. rep("x", 5000))
        end, "LFC_EXPECTED")
    end)
    for _, kind in ipairs(TYPES) do
        Add(cases, "Tolerance.RefOut." .. kind, function(runner)
            local wrong = { pack(), pack(nil, nil), pack({}, {}), pack("17", false, "excess") }
            for _, args in ipairs(wrong) do
                local ordinary = pack(pcall(Invoke, runner, "WRAP", "Ref" .. kind, runner.Primary, unpack(args, 1, args.n)))
                local fast = pack(pcall(Invoke, runner, "FASTCALL", "Ref" .. kind, runner.Primary, unpack(args, 1, args.n)))
                Equal(fast[1], ordinary[1], "ref/out conversion outcome")
                if ordinary[1] then
                    EqualArgs(fast[2], ordinary[2])
                end
            end
        end)
    end
end

---@param runner LuaFastCallTestRunner
---@param value table
---@param text string
---@param size integer
local function CheckWriter(runner, value, text, size)
    Equal(type(value), "table")
    Equal(value[1], -2147483648)
    Equal(value[2], LONG_MAX)
    Equal(value[3], 1.25)
    Equal(value[4], -2.5)
    Equal(value[5], false)
    Equal(value[6], text)
    Equal(value[0], "zero")
    Equal(value[-1], "negative")
    Equal(value["1"], "string-key")
    Equal(value[""], text)
    Equal(value["中\0😀"], text)
    Equal(value.Deleted, nil)
    Equal(value[7], nil)
    Equal(value.Int, 2147483647)
    Equal(value.Long, LONG_MIN)
    Equal(value.Float, 1.25)
    Equal(value.Double, -2.5)
    Equal(value.Bool, true)
    Equal(value.Child.Text, text)
    assert(rawequal(value.Child, value.Alias) and rawequal(value.Child, value[8]), "shared child identity")
    assert(rawequal(value.Self, value) and rawequal(value.Child.Parent, value), "cycle identity")
    for i = 1, size do
        Equal(value[100 + i], i)
    end
end

---@param cases table
local function AddWriters(cases)
    local texts = { "", LANGUAGE, CONTROL, rep("长😀", 1500), rep("a", 65537) }
    for i, text in ipairs(texts) do
        Add(cases, "Writer.Values." .. i, function(runner)
            local result = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 0, text, 20)
            Equal(result.n, 1)
            CheckWriter(runner, result[1], text, 20)
            collectgarbage("collect")
            Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 0, "different", 2)
            CheckWriter(runner, result[1], text, 20)
        end)
    end
    Add(cases, "Writer.NullAndEmpty", function(runner)
        EqualArgs(Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 1, "", 0), pack(nil))
        local result = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 9, "", 0)
        Equal(type(result[1]), "table")
        Equal(next(result[1]), nil)
        local value = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 0, nil, 0)[1]
        CheckWriter(runner, value, nil, 0)
    end)
    Add(cases, "Writer.Large", function(runner)
        CheckWriter(runner, Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 0, "large", 2048)[1], "large", 2048)
    end)
    Add(cases, "Writer.Deep", function(runner)
        local value = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 10, "", 64)[1]
        for i = 1, 64 do
            value = value.Next
            Equal(value.Index, i)
        end
        Equal(value.Next, nil)
    end)
    Add(cases, "Writer.ChildrenAndOuts", function(runner)
        for _, writeEnum in ipairs({ true, false }) do
            local result = Invoke(runner, "TABLE_WRITER", "WriterWithChildren", runner.Primary, 50, writeEnum)
            Equal(result.n, 9)
            for i = 1, 8 do Equal(result[i + 1], i) end
            local children = result[1]
            Equal(#children, 50)
            for i = 1, 50 do
                Equal(type(children[i]), "table")
                Equal(next(children[i]), nil)
            end
            if writeEnum then
                Equal(children.value, CS.StatusSyncFight.XLuaFastCallWriterTestValue.Second)
            else
                Equal(children.value, nil)
            end
            collectgarbage("collect")
            Equal(#children, 50)
        end
    end)
    Add(cases, "Writer.NestedCallback", function(runner)
        local text = LANGUAGE .. CONTROL
        CheckWriter(runner, Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 11, text, 2)[1], text, 2)
    end)
    local errors = { { 2, "table index is nil" }, { 3, "-4" }, { 4, "LFC_WRITER_THROW" }, { 6, "-3" }, { 8, "-3" } }
    for _, spec in ipairs(errors) do
        Add(cases, "Writer.Invalid." .. spec[1], function(runner)
            ExpectError(function()
                Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, spec[1], "", 0)
            end, spec[2])
        end)
    end
    Add(cases, "Writer.Stale", function(runner)
        Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 5, "", 0)
        ExpectError(function()
            Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 7, "", 0)
        end, "-1")
    end)
    Add(cases, "Writer.Coroutine", function(runner)
        local before = runner.Primary.WriterCalls
        for kind = 0, 1 do
            local thread = coroutine.create(function()
                coroutine.yield("ready")
                Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, kind, "coroutine", 0)
            end)
            local started, ready = coroutine.resume(thread)
            Equal(started, true)
            Equal(ready, "ready")
            local ok, message = coroutine.resume(thread)
            Equal(ok, false)
            assert(find(tostring(message), "main state", 1, true), tostring(message))
            Equal(coroutine.status(thread), "dead")
        end
        Equal(runner.Primary.WriterCalls, before, "coroutine must reject before method body")
    end)
end

---@param cases table
local function AddReentry(cases)
    for _, depth in ipairs(DEPTHS) do
        Add(cases, "Reentry.Depth." .. depth, function(runner)
            if depth <= LIMIT then
                EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, depth, "root", false), pack("root", depth))
            else
                ExpectError(function()
                    Invoke(runner, "FASTCALL", "Reenter", runner.Primary, depth, "root", false)
                end, "XLuaFastCall nesting limit")
                EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, LIMIT, "recovered", false), pack("recovered", LIMIT))
            end
        end)
    end
    Add(cases, "Reentry.AlternateLongString", function(runner)
        runner.Alternate = true
        local value = rep("层😀", 1100)
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 8, value, false), pack(value, 8))
    end)
    Add(cases, "Reentry.LeafException", function(runner)
        ExpectError(function()
            Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 16, "leaf", true)
        end, "LFC_LEAF")
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, LIMIT, "after-error", false), pack("after-error", LIMIT))
    end)
    Add(cases, "Reentry.LuaException", function(runner)
        runner.CallbackThrows = true
        ExpectError(function()
            Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 8, "callback", false)
        end, "LFC_LUA_CALLBACK")
        runner.CallbackThrows = false
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, LIMIT, "after-lua-error", false), pack("after-lua-error", LIMIT))
    end)
    Add(cases, "Reentry.CatchInnerAndContinue", function(runner)
        runner.CatchInner = true
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 32, "outer", false), pack("outer", 32))
        runner.CatchInner = false
    end)
    Add(cases, "Reentry.CatchLimitAndContinue", function(runner)
        runner.CatchLimit = true
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 32, "outer", false), pack("outer", 32))
        runner.CatchLimit = false
    end)
    Add(cases, "Reentry.WriterAndGC", function(runner)
        runner.WriterInCallback = true
        runner.GcInCallback = true
        EqualArgs(Invoke(runner, "FASTCALL", "Reenter", runner.Primary, 8, LANGUAGE, false), pack(LANGUAGE, 8))
    end)
end

---@param cases table
---@param options table
local function AddStress(cases, options)
    Add(cases, "Stress.Seeded", function(runner)
        local state = options.Seed or 20261118
        local iterations = options.Iterations or 1000
        for i = 1, iterations do
            state = state * 48271 % 2147483647
            local value = state - 1073741823
            local target = runner.Primary
            if i % 2 == 0 then
                target = runner.Peer
            end
            EqualArgs(Invoke(runner, "FASTCALL", "RefInt", target, value, -value), pack(value, -value, value))
            local text = rep("x", state % 100) .. ":" .. state .. ":" .. LANGUAGE
            EqualArgs(Invoke(runner, "FASTCALL", "EchoString", target, text), pack(text))
            if i % 100 == 0 then
                collectgarbage("collect")
            end
        end
    end)
end

---@param cases table
local function AddExtended(cases)
    local values = pack(nil, false, true, 0, -0.0, 1, -1, 254, 255, 256, 257, -1.5, 1.5,
        -2147483649, -2147483648, -2147483647, 2147483646, 2147483647, 2147483648,
        LONG_MIN, LONG_MIN + 1, LONG_MAX - 1, LONG_MAX, 2147483647.0, -2147483648.0, 9223372036854775808.0, -9223372036854775808.0,
        9007199254740993.0, 1.0000000596046448, -1.0000000596046448, 16777215, 16777216, 16777217, 16777219,
        9007199254740991, 9007199254740992, 9007199254740993, -9007199254740993,
        1.1754942106924411e-38, 1.1754943508222875e-38, 1.401298464324817e-45, 7.006492321624085e-46,
        3.4028234663852886e38, 3.4028235677973366e38, 4.9406564584124654e-324, 2.2250738585072014e-308,
        1.7976931348623157e308, 0 / 0, huge, -huge, "", " ", "17", " +17 ", "-17", "0x10", "0x1p4", "1e2", "1.5",
        "nan", "inf", "9223372036854775808", "-9223372036854775809", "1\0x", "17x", LANGUAGE, {}, function()
        end, coroutine.create(function()
        end))
    for _, kind in ipairs(TYPES) do
        Add(cases, "Matrix.Userdata." .. kind, function(runner)
            pcall(Invoke, runner, "FASTCALL", "Echo" .. kind, runner.Primary, runner.Primary)
            pcall(Invoke, runner, "FASTCALL", "Ref" .. kind, runner.Primary, runner.Primary, runner.Primary)
            pcall(Invoke, runner, "FASTCALL", "Out" .. kind, runner.Primary, runner.Primary)
        end)
        for i = 1, values.n do
            for _, shape in ipairs({ "Echo", "Ref", "Out", "Excess" }) do
                Add(cases, "Matrix." .. kind .. "." .. shape .. "." .. i, function(runner)
                    local args = pack(values[i])
                    local method = shape .. kind
                    if shape == "Ref" then
                        args = pack(values[i], values[i])
                    elseif shape == "Excess" then
                        method = "Echo" .. kind
                        args = pack(values[i], 123, nil)
                    end
                    -- 对照入口会记录不匹配；两边一致的异常是此矩阵的合法结果。
                    pcall(Invoke, runner, "FASTCALL", method, runner.Primary, unpack(args, 1, args.n))
                end)
            end
        end
    end
    for _, kind in ipairs({ "Byte", "Int", "Long", "Float", "Double" }) do
        for i = 1, values.n do
            Add(cases, "Matrix.Strict." .. kind .. "." .. i, function(runner)
                pcall(Invoke, runner, "FASTCALL", "Strict" .. kind, runner.Primary, values[i])
            end)
        end
    end
    for i = 1, values.n do
        Add(cases, "Matrix.NumericOverload." .. i, function(runner)
            pcall(Invoke, runner, "FASTCALL", "NumericOverload", runner.Primary, values[i])
        end)
    end
    local defaults = pack(-17, 255, 9007199254740993, 1.25, -2.5, false, nil)
    for count = 0, 9 do
        Add(cases, "Matrix.DefaultArity." .. count, function(runner)
            pcall(Invoke, runner, "FASTCALL", "AllDefaults", runner.Primary, unpack(defaults, 1, count))
        end)
    end
    for slot = 1, 7 do
        for i = 1, values.n do
            Add(cases, "Matrix.DefaultSlot." .. slot .. "." .. i, function(runner)
                local args = pack(unpack(defaults, 1, defaults.n))
                args[slot] = values[i]
                pcall(Invoke, runner, "FASTCALL", "AllDefaults", runner.Primary, unpack(args, 1, args.n))
            end)
        end
    end
    local mixed = pack(-17, 255, LONG_MAX, 1.25, -2.5, false, LANGUAGE)
    for count = 0, 34 do
        Add(cases, "Matrix.Slots32x16.Arity." .. count, function(runner)
            local args = { n = count }
            for i = 1, count do
                args[i] = mixed[(i - 1) % 7 + 1]
            end
            Invoke(runner, "FASTCALL", "Slots32x16", runner.Primary, unpack(args, 1, args.n))
            Invoke(runner, "FASTCALL", "RefSlots32x16", runner.Primary, unpack(args, 1, args.n))
        end)
    end
    for slot = 1, 32 do
        for _, invalid in ipairs({ pack(nil), pack({}), pack("17\0bad") }) do
            Add(cases, "Matrix.Slots32x16.Slot." .. slot .. "." .. type(invalid[1]), function(runner)
                local args = { n = 32 }
                for i = 1, 32 do
                    args[i] = mixed[(i - 1) % 7 + 1]
                end
                args[slot] = invalid[1]
                pcall(Invoke, runner, "FASTCALL", "Slots32x16", runner.Primary, unpack(args, 1, args.n))
                pcall(Invoke, runner, "FASTCALL", "RefSlots32x16", runner.Primary, unpack(args, 1, args.n))
            end)
        end
    end
    for i = 1, values.n do
        Add(cases, "Matrix.Interleaved." .. i, function(runner)
            pcall(Invoke, runner, "FASTCALL", "Interleaved", runner.Primary, 17, values[i], true, -0.0)
        end)
    end
    local sequences = { "\xc2\x80", "\xdf\xbf", "\xe0\xa0\x80", "\xed\x9f\xbf", "\xee\x80\x80", "\xef\xbf\xbf",
        "\xf0\x90\x80\x80", "\xf4\x8f\xbf\xbf", "\xc0\x80", "\xc1\xbf", "\xe0\x9f\xbf", "\xed\xa0\x80",
        "\xf0\x8f\xbf\xbf", "\xf4\x90\x80\x80", "\xf5\x80\x80\x80", "\xff\xfe", "\x80\xbf", "\xe4", "\xe4\xb8",
        "\xf0", "\xf0\x9f", "\xf0\x9f\x98", "\xe4A\xad", "\xf0\x9fA\x80", "\xe4\0\xad", "\xef\xbb\xbf", "\xef\xbf\xbd" }
    for i, sequence in ipairs(sequences) do
        for _, offset in ipairs({ 0, 7, 39, 40, 41, 255, 4095, 4096 }) do
            Add(cases, "Encoding.Structure." .. i .. ".Offset." .. offset, function(runner)
                local text = rep("a", offset) .. sequence .. "中\0" .. sequence
                pcall(Invoke, runner, "FASTCALL", "EchoString", runner.Primary, text)
                pcall(Invoke, runner, "FASTCALL", "RefString", runner.Primary, text, sequence)
                pcall(Invoke, runner, "FASTCALL", "Overload", runner.Primary, text)
            end)
        end
    end
    for kind = 5, 11 do
        for _, count in ipairs({ 1, 39, 40, 41, 1365, 1366, 21845, 21846 }) do
            Add(cases, "Encoding.Utf16." .. kind .. "." .. count, function(runner)
                Invoke(runner, "FASTCALL", "BuildString", runner.Primary, kind, count)
            end)
        end
    end
    for _, size in ipairs({ 0, 1, 255, 256, 257, 1364, 1365, 1366, 4095, 4096, 4097, 65535, 65536, 65537 }) do
        for position = 1, 3 do
            Add(cases, "Encoding.Returns16." .. size .. "." .. position, function(runner)
                local args = pack("", nil, "short\0中")
                args[position] = rep("x", size) .. "😀"
                Invoke(runner, "FASTCALL", "Strings16", runner.Primary, unpack(args, 1, args.n))
                Invoke(runner, "FASTCALL", "Strings16", runner.Primary, "short", "", nil)
            end)
        end
    end
    Add(cases, "Coroutine.FastCall", function(runner)
        local threads = {}
        for i = 1, 4 do
            threads[i] = coroutine.create(function()
                for round = 1, 8 do
                    Invoke(runner, "FASTCALL", "RefString", runner.Primary, LANGUAGE .. i, rep("中", round * 700))
                    ExpectError(function()
                        Invoke(runner, "FASTCALL", "ThrowError", runner.Primary, "coroutine")
                    end, "LFC_EXPECTED")
                    coroutine.yield(round)
                end
            end)
        end
        for round = 1, 9 do
            for _, thread in ipairs(threads) do
                local ok, message = coroutine.resume(thread)
                assert(ok, tostring(message))
            end
        end
    end)
    Add(cases, "Registry.GrowAndReuse", function(runner)
        local objects = {}
        local ok, message = pcall(function()
            for i = 1, 65 do
                objects[i] = runner.Primary:CreatePeer()
                Invoke(runner, "FASTCALL", "EchoInt", objects[i], i)
            end
            for i = 1, 65, 2 do
                objects[i]:Dispose()
                objects[i] = runner.Primary:CreatePeer()
                Invoke(runner, "FASTCALL", "EchoString", objects[i], LANGUAGE .. i)
            end
        end)
        for _, object in ipairs(objects) do
            object:Dispose()
        end
        assert(ok, message)
    end)
end


---@param cases table
---@param settings table
local function AddStateAndFuzz(cases, settings)
    for _, size in ipairs({ 0, 39, 40, 41, 4095, 4096, 4097, 65535, 65536, 65537 }) do
        Add(cases, "Environment.Isolation." .. size, function(runner)
            EqualArgs(Invoke(runner, "FASTCALL", "EnvironmentIsolation", runner.Primary, rep("a", size) .. LANGUAGE), pack(true))
        end)
        Add(cases, "Registry.PooledReceiver." .. size, function(runner)
            EqualArgs(Invoke(runner, "FASTCALL", "PooledReceiver", runner.Primary, rep("a", size) .. LANGUAGE), pack(true))
        end)
    end
    for i, text in ipairs({ "", "\0", LANGUAGE, rep("中", 1366), rep("😀", 16385) }) do
        Add(cases, "Writer.Overwrite." .. i, function(runner)
            local value = Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 13, text, 0)[1]
            Equal(value[text], text)
            Equal(value.Deleted, nil)
        end)
    end
    Add(cases, "Writer.CrossEnvironment", function(runner)
        ExpectError(function()
            Invoke(runner, "TABLE_WRITER", "Writer", runner.Primary, 12, "cross-env", 0)
        end, "-3")
    end)
    for _, total in ipairs({ 4095, 4096, 4097, 65535, 65536, 65537 }) do
        for position = 1, 3 do
            Add(cases, "Encoding.AggregateBoundary." .. total .. "." .. position, function(runner)
                -- Strings16 中 a 出现四次，b、d 各出现三次，确保累计字节数精确落在边界。
                local aLength = total // 4
                while aLength % 3 ~= total % 3 do
                    aLength = aLength - 1
                end
                local bLength = (total - aLength * 4) // 3
                if position ~= 1 then
                    aLength = total % 3
                    bLength = (total - aLength * 4) // 3
                end
                local args = pack(rep("a", aLength), rep("b", bLength), "")
                if position == 3 then
                    args[2] = ""
                    args[3] = rep("d", bLength)
                end
                Equal(#args[1] * 4 + #args[2] * 3 + #args[3] * 3, total, "aggregate UTF8 bytes")
                Invoke(runner, "FASTCALL", "Strings16", runner.Primary, unpack(args, 1, args.n))
            end)
        end
    end
    for seedIndex = 1, 8 do
        Add(cases, "Fuzz.BytesAndNumbers." .. seedIndex, function(runner)
            local state = ((settings.Seed or 20261118) + seedIndex * 7919) % 2147483647
            local chunks = {}
            for iteration = 1, 128 do
                state = state * 48271 % 2147483647
                local length = state % 257
                for i = 1, length do
                    state = state * 48271 % 2147483647
                    chunks[i] = string.char(state % 256)
                end
                local value = concat(chunks, "", 1, length)
                runner.Replay = "seed=" .. (settings.Seed or 20261118) .. " seedIndex=" .. seedIndex .. " iteration=" .. iteration .. " bytes=" .. StringInfo(value)
                pcall(Invoke, runner, "FASTCALL", "RefString", runner.Primary, value, value .. "\0" .. LANGUAGE)
                Invoke(runner, "FASTCALL", "EchoFloat", runner.Primary, (state - 1073741823) * 16777217)
                if iteration % 16 == 0 then
                    collectgarbage("collect")
                end
            end
            runner.Replay = false
        end)
    end
end


---@param settings table
---@return table
local PROXY_SIGNATURES = {
-- BEGIN PROXY SIGNATURE CASES
    { "ProxySignature001", "", 0, "t" },
    { "ProxySignature002", "f", 1, "t" },
    { "ProxySignature003", "ftf", 1, "t" },
    { "ProxySignature004", "ffffffift", 9, "tfff" },
    { "ProxySignature005", "ffffffif", 8, "tfff" },
    { "ProxySignature006", "ffff", 4, "tf" },
    { "ProxySignature007", "f", 1, "tfff" },
    { "ProxySignature008", "i", 1, "t" },
    { "ProxySignature009", "it", 1, "t" },
    { "ProxySignature010", "ibi", 3, "t" },
    { "ProxySignature011", "id", 2, "t" },
    { "ProxySignature012", "if", 2, "t" },
    { "ProxySignature013", "iff", 3, "t" },
    { "ProxySignature014", "ifff", 4, "t" },
    { "ProxySignature015", "iffff", 5, "t" },
    { "ProxySignature016", "ifffft", 6, "t" },
    { "ProxySignature017", "iffffffff", 9, "t" },
    { "ProxySignature018", "ifffffff", 8, "tfff" },
    { "ProxySignature019", "ifffiii", 7, "ti" },
    { "ProxySignature020", "ifi", 2, "t" },
    { "ProxySignature021", "ii", 2, "t" },
    { "ProxySignature022", "iit", 3, "t" },
    { "ProxySignature023", "iit", 2, "t" },
    { "ProxySignature024", "iif", 3, "t" },
    { "ProxySignature025", "iift", 4, "t" },
    { "ProxySignature026", "iiff", 4, "t" },
    { "ProxySignature027", "iifff", 5, "t" },
    { "ProxySignature028", "iifffff", 7, "t" },
    { "ProxySignature029", "iif", 2, "t" },
    { "ProxySignature030", "iii", 3, "t" },
    { "ProxySignature031", "iiiff", 5, "t" },
    { "ProxySignature032", "iiiffffffi", 10, "ti" },
    { "ProxySignature033", "iiiff", 3, "t" },
    { "ProxySignature034", "iiiiii", 6, "t" },
    { "ProxySignature035", "iiiii", 5, "ti" },
    { "ProxySignature036", "iiiis", 5, "t" },
    { "ProxySignature037", "iiiii", 4, "ti" },
    { "ProxySignature038", "iii", 3, "tt" },
    { "ProxySignature039", "iii", 3, "tf" },
    { "ProxySignature040", "iii", 3, "tff" },
    { "ProxySignature041", "iii", 3, "tfff" },
    { "ProxySignature042", "iii", 3, "ti" },
    { "ProxySignature043", "iii", 2, "t" },
    { "ProxySignature044", "iii", 2, "t" },
    { "ProxySignature045", "iii", 2, "t" },
    { "ProxySignature046", "iil", 3, "t" },
    { "ProxySignature047", "iilff", 5, "t" },
    { "ProxySignature048", "iil", 2, "t" },
    { "ProxySignature049", "iisifff", 4, "t" },
    { "ProxySignature050", "ii", 2, "tfff" },
    { "ProxySignature051", "ii", 2, "ti" },
    { "ProxySignature052", "ii", 2, "tii" },
    { "ProxySignature053", "iii", 1, "t" },
    { "ProxySignature054", "ili", 3, "t" },
    { "ProxySignature055", "iliii", 4, "ti" },
    { "ProxySignature056", "isf", 3, "t" },
    { "ProxySignature057", "isi", 3, "t" },
    { "ProxySignature058", "iss", 3, "t" },
    { "ProxySignature059", "i", 1, "tt" },
    { "ProxySignature060", "i", 1, "tf" },
    { "ProxySignature061", "i", 1, "tfff" },
    { "ProxySignature062", "i", 1, "ti" },
    { "ProxySignature063", "i", 1, "tii" },
    { "ProxySignature064", "i", 1, "tiiii" },
    { "ProxySignature065", "", 0, "tt" },
    { "ProxySignature066", "", 0, "tff" },
    { "ProxySignature067", "", 0, "f" },
    { "ProxySignature068", "ff", 2, "f" },
    { "ProxySignature069", "ffft", 4, "f" },
    { "ProxySignature070", "i", 1, "f" },
    { "ProxySignature071", "ibi", 3, "f" },
    { "ProxySignature072", "ifff", 4, "f" },
    { "ProxySignature073", "iffft", 5, "f" },
    { "ProxySignature074", "ii", 2, "f" },
    { "ProxySignature075", "iit", 2, "f" },
    { "ProxySignature076", "iii", 3, "f" },
    { "ProxySignature077", "", 0, "i" },
    { "ProxySignature078", "t", 1, "i" },
    { "ProxySignature079", "ffffffsit", 9, "i" },
    { "ProxySignature080", "i", 1, "i" },
    { "ProxySignature081", "it", 2, "i" },
    { "ProxySignature082", "itffffff", 8, "i" },
    { "ProxySignature083", "ibi", 3, "i" },
    { "ProxySignature084", "iffffff", 7, "i" },
    { "ProxySignature085", "ii", 2, "i" },
    { "ProxySignature086", "iifffffftt", 8, "i" },
    { "ProxySignature087", "iii", 3, "i" },
    { "ProxySignature088", "iiifffffft", 9, "i" },
    { "ProxySignature089", "iiifi", 5, "i" },
    { "ProxySignature090", "iiifii", 6, "i" },
    { "ProxySignature091", "iiissst", 6, "i" },
    { "ProxySignature092", "iii", 2, "i" },
    { "ProxySignature093", "ii", 1, "i" },
    { "ProxySignature094", "iiifffffff", 1, "i" },
    { "ProxySignature095", "i", 1, "ii" },
    { "ProxySignature096", "i", 0, "i" },
    { "ProxySignature097", "sisii", 4, "i" },
    { "ProxySignature098", "sisisffff", 9, "i" },
    { "ProxySignature099", "sisisfffff", 10, "i" },
    { "ProxySignature100", "ii", 2, "l" },
    { "ProxySignature101", "iiii", 2, "lt" },
    { "ProxySignature102", "", 0, "li" },
    { "ProxySignature103", "i", 1, "s" },
    { "ProxySignature104", "", 0, "" },
    { "ProxySignature105", "t", 1, "" },
    { "ProxySignature106", "ttt", 2, "" },
    { "ProxySignature107", "tf", 2, "" },
    { "ProxySignature108", "tfti", 4, "" },
    { "ProxySignature109", "ti", 2, "" },
    { "ProxySignature110", "tif", 3, "" },
    { "ProxySignature111", "tii", 3, "" },
    { "ProxySignature112", "ti", 1, "" },
    { "ProxySignature113", "ts", 2, "" },
    { "ProxySignature114", "f", 1, "" },
    { "ProxySignature115", "ff", 2, "" },
    { "ProxySignature116", "fff", 3, "" },
    { "ProxySignature117", "fffffffff", 9, "" },
    { "ProxySignature118", "ffffff", 6, "fff" },
    { "ProxySignature119", "fffi", 4, "fff" },
    { "ProxySignature120", "fi", 2, "" },
    { "ProxySignature121", "ff", 0, "" },
    { "ProxySignature122", "ffffff", 0, "" },
    { "ProxySignature123", "i", 1, "" },
    { "ProxySignature124", "it", 2, "" },
    { "ProxySignature125", "itt", 3, "" },
    { "ProxySignature126", "itf", 3, "" },
    { "ProxySignature127", "itf", 2, "" },
    { "ProxySignature128", "iti", 3, "" },
    { "ProxySignature129", "its", 3, "" },
    { "ProxySignature130", "it", 1, "" },
    { "ProxySignature131", "it", 1, "" },
    { "ProxySignature132", "ibit", 4, "" },
    { "ProxySignature133", "ibif", 4, "" },
    { "ProxySignature134", "ibifff", 6, "" },
    { "ProxySignature135", "ibii", 4, "" },
    { "ProxySignature136", "ibiii", 5, "" },
    { "ProxySignature137", "ibi", 3, "fff" },
    { "ProxySignature138", "id", 2, "" },
    { "ProxySignature139", "idd", 3, "" },
    { "ProxySignature140", "iddd", 4, "" },
    { "ProxySignature141", "iddiit", 5, "" },
    { "ProxySignature142", "idd", 2, "" },
    { "ProxySignature143", "if", 2, "" },
    { "ProxySignature144", "iff", 3, "" },
    { "ProxySignature145", "ifftttftif", 8, "" },
    { "ProxySignature146", "iffbt", 4, "" },
    { "ProxySignature147", "ifff", 4, "" },
    { "ProxySignature148", "iffft", 4, "" },
    { "ProxySignature149", "iffffftt", 8, "" },
    { "ProxySignature150", "iffffff", 7, "" },
    { "ProxySignature151", "ifffffft", 8, "fff" },
    { "ProxySignature152", "ifffffft", 7, "" },
    { "ProxySignature153", "iffffffff", 9, "fff" },
    { "ProxySignature154", "ifffffff", 8, "fff" },
    { "ProxySignature155", "iffff", 5, "fff" },
    { "ProxySignature156", "ifffi", 5, "" },
    { "ProxySignature157", "ifffi", 4, "" },
    { "ProxySignature158", "ifffst", 4, "" },
    { "ProxySignature159", "ifff", 4, "fff" },
    { "ProxySignature160", "iffiiitti", 3, "" },
    { "ProxySignature161", "ifii", 4, "" },
    { "ProxySignature162", "ifst", 2, "" },
    { "ProxySignature163", "iffffff", 1, "" },
    { "ProxySignature164", "if", 1, "" },
    { "ProxySignature165", "ii", 2, "" },
    { "ProxySignature166", "iit", 3, "" },
    { "ProxySignature167", "iib", 3, "" },
    { "ProxySignature168", "iid", 3, "" },
    { "ProxySignature169", "iidd", 4, "" },
    { "ProxySignature170", "iif", 3, "" },
    { "ProxySignature171", "iiff", 4, "" },
    { "ProxySignature172", "iifff", 5, "" },
    { "ProxySignature173", "iifffffft", 9, "" },
    { "ProxySignature174", "iifffi", 6, "" },
    { "ProxySignature175", "iii", 3, "" },
    { "ProxySignature176", "iiit", 4, "" },
    { "ProxySignature177", "iiit", 3, "" },
    { "ProxySignature178", "iiif", 4, "" },
    { "ProxySignature179", "iiiff", 5, "" },
    { "ProxySignature180", "iiifff", 6, "" },
    { "ProxySignature181", "iiifffl", 7, "" },
    { "ProxySignature182", "iiii", 4, "" },
    { "ProxySignature183", "iiiii", 5, "" },
    { "ProxySignature184", "iiiiiiitt", 9, "" },
    { "ProxySignature185", "iiiiiiiiii", 10, "" },
    { "ProxySignature186", "iiiisf", 6, "" },
    { "ProxySignature187", "iiiiii", 3, "" },
    { "ProxySignature188", "iiis", 4, "" },
    { "ProxySignature189", "iii", 2, "" },
    { "ProxySignature190", "iis", 3, "" },
    { "ProxySignature191", "iis", 2, "" },
    { "ProxySignature192", "iist", 2, "" },
    { "ProxySignature193", "ii", 2, "fff" },
    { "ProxySignature194", "ii", 1, "" },
    { "ProxySignature195", "iii", 1, "" },
    { "ProxySignature196", "il", 2, "" },
    { "ProxySignature197", "il", 2, "fff" },
    { "ProxySignature198", "is", 2, "" },
    { "ProxySignature199", "ist", 3, "" },
    { "ProxySignature200", "isf", 3, "" },
    { "ProxySignature201", "isft", 3, "" },
    { "ProxySignature202", "isfftffft", 8, "" },
    { "ProxySignature203", "isfffti", 6, "" },
    { "ProxySignature204", "isfffffffff", 11, "" },
    { "ProxySignature205", "isffiffffffiiit", 15, "" },
    { "ProxySignature206", "isfis", 5, "" },
    { "ProxySignature207", "isf", 2, "" },
    { "ProxySignature208", "isit", 4, "" },
    { "ProxySignature209", "is", 1, "" },
    { "ProxySignature210", "i", 1, "fff" },
    { "ProxySignature211", "l", 1, "fff" },
    { "ProxySignature212", "st", 1, "" },
    { "ProxySignature213", "sf", 2, "" },
    { "ProxySignature214", "sffffff", 7, "" },
    { "ProxySignature215", "sffffffi", 7, "" },
    { "ProxySignature216", "sfff", 2, "" },
    { "ProxySignature217", "si", 2, "" },
    { "ProxySignature218", "siffit", 5, "" },
    { "ProxySignature219", "ss", 2, "" },
    { "ProxySignature220", "s", 1, "fff" },
    { "ProxySignature221", "", 0, "fff" },
-- END PROXY SIGNATURE CASES
}

local function ProxyInput(kind, slot)
    if kind == "i" then return -1000 - slot end
    if kind == "b" then return 240 + slot end
    if kind == "l" then return 9007199254740992 + slot end
    if kind == "f" then return -slot - 0.25 end
    if kind == "d" then return slot + 0.5 end
    if kind == "t" then return slot % 2 == 0 end
    assert(kind == "s", "unknown input kind")
    return "input-" .. slot .. CONTROL
end

local function ProxyOutput(kind, slot)
    if kind == "i" then return -100 - slot end
    if kind == "b" then return 200 + slot end
    if kind == "l" then return 9007199254740992 + slot end
    if kind == "f" then return slot + 0.25 end
    if kind == "d" then return -slot - 0.5 end
    if kind == "t" then return slot % 2 == 1 end
    assert(kind == "s", "unknown output kind")
    return "result-" .. slot .. "\0尾"
end

local function AddProxySignatures(cases)
    Add(cases, "Encoding.OddResultOffsets", function(runner)
        for offset = 0, 7 do
            local first = rep("a", offset)
            for _, second in ipairs({ "abcd", "abcd尾😀", "a\0bc", rep("z", 4096) }) do
                EqualArgs(Invoke(runner, "FASTCALL", "StringResults", runner.Primary, first, second, "before"),
                    pack(first, second, "", nil))
            end
        end
    end)
    for _, spec in ipairs(PROXY_SIGNATURES) do
        local method, inputs, required, outputs = unpack(spec)
        Add(cases, "ProxySignature." .. method, function(runner)
            local args, expected = {}, { n = #outputs }
            for i = 1, #inputs do args[i] = ProxyInput(sub(inputs, i, i), i) end
            for i = 1, #outputs do expected[i] = ProxyOutput(sub(outputs, i, i), i) end
            for count = required, #inputs do
                local actual = Invoke(runner, "FASTCALL", method, runner.Primary, unpack(args, 1, count))
                EqualArgs(actual, expected)
            end
            if find(inputs, "s", 1, true) then
                for i = 1, #inputs do
                    if sub(inputs, i, i) == "s" then args[i] = nil end
                end
                EqualArgs(Invoke(runner, "FASTCALL", method, runner.Primary, unpack(args, 1, #inputs)), expected)
            end
        end)
    end
end

local function BuildCases(settings)
    local cases = {}
    AddPrimitives(cases)
    AddStrings(cases)
    AddTolerance(cases)
    AddWriters(cases)
    AddReentry(cases)
    AddStress(cases, settings)
    AddExtended(cases)
    AddStateAndFuzz(cases, settings)
    AddProxySignatures(cases)
    local ids = {}
    for _, case in ipairs(cases) do
        assert(not ids[case.Id], "duplicate case: " .. case.Id)
        ids[case.Id] = true
    end
    return cases
end

---@return table
function Test.List()
    local result = {}
    for _, case in ipairs(BuildCases({})) do
        result[#result + 1] = case.Id
    end
    return result
end

---@param options table|nil
---@return table report
function Test.Run(options)
    local settings = options or {}
    local fast = assert(XLuaFastCall and XLuaFastCall.XLuaFastCallTest, "FastCall test binding is missing: compile, XLua/Generate Code, then restart this LuaEnv with FastCall enabled")
    local primary = CS.StatusSyncFight.XLuaFastCallTest.Create()
    local report = { Version = VERSION, Passed = 0, Failed = 0, Total = 0, Failures = {}, Notes = {}, PairedGroups = 0, WriterGroups = 0, RecoveryComparisons = 0, LogPath = primary.LogPath, Seed = settings.Seed or 20261118 }
    local runner = { Primary = primary, Fast = fast, Case = "setup", Depth = 0, Call = 0, Parent = 0, Verbose = settings.Verbose ~= false,
        Comparisons = 0, ExpectedDifferences = 0, Comparing = false, ReferenceMode = false, ReentryPath = "FASTCALL", Alternate = false, CallbackThrows = false, WriterInCallback = false, GcInCallback = false, Notes = report.Notes }
    local ok, fatal = pcall(function()
        local peer = primary:CreatePeer()
        runner.Peer = peer
        runner.ReferencePrimary = primary:CreatePeer()
        runner.ReferencePeer = primary:CreatePeer()
        primary:SetVerbose(runner.Verbose)
        primary:WriteLog("[LFC][START] version=" .. VERSION .. " lua=" .. _VERSION .. " seed=" .. report.Seed .. " " .. primary.EnvironmentInfo)
        primary:WriteLog("[LFC][LOG_PATH] " .. report.LogPath)
        for _, kind in ipairs(TYPES) do
            assert(type(fast["Echo" .. kind]) == "function" and type(fast["Ref" .. kind]) == "function" and type(fast["Out" .. kind]) == "function", "incomplete generated binding: " .. kind)
        end
        local callback = function(remaining, value, throwAtLeaf)
            if runner.CatchInner and remaining == 4 then
                ExpectError(function()
                    Invoke(runner, runner.ReentryPath, "ThrowError", primary, "caught-inner")
                end, "LFC_EXPECTED")
            end
            if runner.CatchLimit and remaining == 1 and not runner.CatchBusy then
                runner.CatchBusy = true
                local innerOk, innerError = pcall(Invoke, runner, runner.ReentryPath, "Reenter", primary, 2, "inner-limit", false)
                runner.CatchBusy = false
                if runner.ReentryPath == "FASTCALL" then
                    assert(not innerOk and find(tostring(innerError), "XLuaFastCall nesting limit", 1, true), "inner limit must be caught")
                else
                    assert(innerOk, tostring(innerError))
                end
            end
            if runner.CallbackThrows and remaining == 4 then
                error("LFC_LUA_CALLBACK")
            end
            if runner.GcInCallback then
                collectgarbage("collect")
            end
            if runner.WriterInCallback then
                CheckWriter(runner, Invoke(runner, "TABLE_WRITER", "Writer", primary, 0, value, 1)[1], value, 1)
            end
            local target = primary
            local method = "Reenter"
            if runner.Alternate and remaining % 2 == 0 then
                target = peer
                method = "ReenterOther"
            end
            local result = Invoke(runner, runner.ReentryPath, method, target, remaining, value, throwAtLeaf)
            return unpack(result, 1, result.n)
        end
        primary:SetCallback(callback)
        peer:SetCallback(callback)
        runner.ReferencePrimary:SetCallback(callback)
        runner.ReferencePeer:SetCallback(callback)
        local cases = BuildCases(settings)
        for _, case in ipairs(cases) do
            if (not settings.CaseId or case.Id == settings.CaseId) and (not settings.Filter or find(case.Id, settings.Filter, 1, true)) then
                report.Total = report.Total + 1
                runner.Case = case.Id
                runner.CompareFailure = false
                runner.Replay = false
                runner.CatchInner = false
                runner.CatchLimit = false
                runner.CatchBusy = false
                runner.Alternate = false
                runner.CallbackThrows = false
                runner.WriterInCallback = false
                runner.GcInCallback = false
                primary:WriteLog("[LFC][BEGIN] " .. case.Id)
                local comparisonsBefore = runner.Comparisons
                local passed, message = pcall(case.Run, runner)
                local comparisonsAfter = runner.Comparisons
                if sub(case.Id, 1, 7) == "Writer." then
                    report.WriterGroups = report.WriterGroups + 1
                else
                    report.PairedGroups = report.PairedGroups + 1
                    if comparisonsBefore == comparisonsAfter then
                        passed = false
                        message = "case did not execute Wrap/FastCall comparison"
                    end
                end
                local recovered, recoveryError = pcall(Recover, runner)
                report.RecoveryComparisons = report.RecoveryComparisons + runner.Comparisons - comparisonsAfter
                if runner.CompareFailure then
                    passed = false
                    message = runner.CompareFailure
                end
                if passed and recovered then
                    report.Passed = report.Passed + 1
                    primary:WriteLog("[LFC][PASS] " .. case.Id)
                else
                    report.Failed = report.Failed + 1
                    local reason = "case=" .. tostring(message) .. "; recovery=" .. tostring(recoveryError)
                    report.Failures[#report.Failures + 1] = { Id = case.Id, Error = reason }
                    primary:WriteLog("[LFC][FAIL] " .. case.Id .. " " .. reason)
                end
                primary:WriteLog("[LFC][END] " .. case.Id)
                if not recovered then
                    error("recovery failed; stopping after " .. case.Id)
                end
            end
        end
        assert(report.Total > 0, "Filter matched no cases")
        report.Comparisons = runner.Comparisons - report.RecoveryComparisons
        report.ExpectedDifferences = runner.ExpectedDifferences
        report.Calls = runner.Call
        primary:WriteLog("[LFC][SUMMARY] pairedGroups=" .. report.PairedGroups .. " writerGroups=" .. report.WriterGroups .. " comparisons=" .. report.Comparisons .. " recoveryComparisons=" .. report.RecoveryComparisons
            .. " expectedDifferences=" .. runner.ExpectedDifferences .. " total=" .. report.Total .. " passed=" .. report.Passed .. " failed=" .. report.Failed .. " calls=" .. runner.Call)
    end)
    if not ok then
        report.Fatal = tostring(fatal)
        primary:WriteLog("[LFC][FATAL] " .. report.Fatal)
    end
    if runner.Peer then
        runner.Peer:Dispose()
    end
    if runner.ReferencePrimary then
        runner.ReferencePrimary:Dispose()
        runner.ReferencePeer:Dispose()
    end
    primary:Dispose()
    if not ok then
        error("LuaFastCallTest fatal: " .. tostring(fatal) .. "; log=" .. report.LogPath, 0)
    end
    return report
end

return Test
