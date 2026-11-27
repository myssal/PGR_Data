local tostring = tostring
local tonumber = tonumber
local load = load
local type = type
local ipairs = ipairs
local pairs = pairs
local pcall = pcall
local string = string
local table = table
local math = math

local stringDump = string.dump
local stringFormat = string.format
local stringFind = string.find
local stringGsub = string.gsub
local stringSub = string.sub
local stringByte = string.byte
local stringChar = string.char

local tableInsert = table.insert
local tableSort = table.sort
local tableConcat = table.concat

local mathType = math.type
local mathHuge = math.huge
local mathMinInteger = math.mininteger
local utf8Len = utf8 and utf8.len

---@type Haru.Sqlite.Storage.PlayerPrefs
local PlayerPrefs = CS.Haru.Sqlite.Storage.PlayerPrefs

local PrefsGetString = PlayerPrefs.GetString
local PrefsSetString = PlayerPrefs.SetString
local PrefsDeleteKey = PlayerPrefs.DeleteKey
local PrefsDeleteAll = PlayerPrefs.DeleteAll
local PrefsSave = PlayerPrefs.Save

CS.XLog.Debug(stringFormat("local storage is enable: %s", PlayerPrefs.Enabled))


---@class XSaveTool SQLite版
XSaveTool = XSaveTool or {}

local VisitMark = {}
local Cache = {}
local LuaDataHeader = "LuaData:"
local TrueStr = "true"
local FalseStr = "false"

--逐字节转义: ByteEscape["A"] = "\65"
local ByteEscape = {}
--反转义: ByteUnescape["65"] = "A"
local ByteUnescape = {}
for i = 0, 255 do
    local c = stringChar(i)
    ByteEscape[c] = "\\" .. i
    ByteUnescape[tostring(i)] = c
    ByteUnescape[stringFormat("%02d", i)] = c
    ByteUnescape[stringFormat("%03d", i)] = c
end

--region obj -> string

local Stringify

local function NilStringify(val, needSort, cache) 
    return "nil"
end

local function BoolStringify(val, needSort, cache)
    if val then
        return TrueStr
    end
    return FalseStr
end

local function NumStringify(val, needSort, cache)
    return tostring(val)
end

local function FuncStringify(val, needSort, cache)
    return stringFormat("function(...) return load(%s)(...) end", Stringify(stringDump(val), needSort, cache))
end

local function StrStringify(val, needSort, cache)
    return "\"" .. (stringGsub(val, ".", ByteEscape)) .. "\""
end

local function TbStringify(val, needSort, cache)
    cache = cache or {}
    if cache[val] then
        XLog.Error("loop Stringify")
        return
    end
    cache[val] = true
    local members = {}
    if needSort then
        local keys = {}
        for k, _ in pairs(val) do
            tableInsert(keys, k)
        end
        tableSort(keys)
        for _, v in ipairs(keys) do
            tableInsert(members, "[" .. Stringify(v, needSort, cache) .. "]=" .. Stringify(val[v], needSort, cache))
        end
    else
        for k, v in pairs(val) do
            tableInsert(members, "[" .. Stringify(k, needSort, cache) .. "]=" .. Stringify(v, needSort, cache))
        end
    end
    return stringFormat("{%s}", tableConcat(members, ","))
end

local ValueType2StringFuncMap = {
    ["nil"] = NilStringify,
    ["boolean"] = BoolStringify,
    ["number"] = NumStringify,
    ["function"] = FuncStringify,
    ["string"] = StrStringify,
    ["table"] = TbStringify,
}

Stringify = function(val, needSort, cache)
    local func = ValueType2StringFuncMap[type(val)]
    if not func then
        XLog.Error("cannot Stringify type:" .. type(val), 2)
    end
    return func(val, needSort, cache)
end

--endregion obj - string

--region serialize and deserialize

local function SerializeString(val) 
    local s = stringFormat("%q", val)
    if utf8Len and not utf8Len(val) then --不是合法UTF-8的字符串(如string.dump)把>=0x80的字节写成\ddd
        --%q里的转义都是ASCII,高位字节一定是原文;>=128的\ddd固定3位,不会和后面的数字粘连
        s = stringGsub(s, "[\128-\255]", ByteEscape)
    end
    return s
end

local function SerializeNumber(val)
    if mathType(val) == "integer" then
        --"-9223372036854775808"会被解析成浮点数,十六进制整数会回绕成最小整数
        return val == mathMinInteger and "0x8000000000000000" or tostring(val)
    end
    if val ~= val then
        return "0/0" --NaN
    elseif val == mathHuge then
        return "1/0" -- +inf
    elseif val == -mathHuge then
        return "-1/0" -- -inf
    end
    local s = tostring(val)
    if tonumber(s) ~= val then
        s = stringFormat("%.17g", val)
        if not stringFind(s, "[%.eE]") then
            s = s .. ".0"
        end
    end
    return s
end

local function SerializeScalar(val, t)
    if t == "string" then
        return SerializeString(val)
    elseif t == "number" then
        return SerializeNumber(val)
    elseif t == "boolean" then
        return val and TrueStr or FalseStr
    elseif t == "nil" then
        return "nil"
    elseif t == "function" then
        return stringFormat("function(...) return load(%s)(...) end", SerializeString(stringDump(val)))
    end
    XLog.Error("XSaveTool: 不支持保存的类型 " .. t)
    return "nil"
end

local function SerializeInto(buf, n, val, visiting)
    local t = type(val)
    if t ~= "table" then
        n = n + 1
        buf[n] = SerializeScalar(val, t)
        return n
    end
    if visiting[val] then
        XLog.Error("XSaveTool: 循环引用,该字段存为nil")
        n = n + 1
        buf[n] = "nil"
        return n
    end
    visiting[val] = true
    n = n + 1
    buf[n] = "{"
    local sep = "["
    for k, v in pairs(val) do
        n = n + 1
        buf[n] = sep
        sep = ",["
        n = SerializeInto(buf, n, k, visiting)
        n = n + 1
        buf[n] = "]="
        n = SerializeInto(buf, n, v, visiting)
    end
    n = n + 1
    buf[n] = "}"
    visiting[val] = nil
    return n
end

local function Serialize(val)
    local t = type(val)
    if t ~= "table" then
        return SerializeScalar(val, t)
    end
    local buf = {}
    table.clear(VisitMark)
    local n = SerializeInto(buf, 0, val, VisitMark)
    return tableConcat(buf, "", 1, n)
end

local function Deserialize(text, dbKey)
    local func, err = load("return " .. text, "=XSaveTool", "t")
    if not func then
        XLog.Error("XSaveTool: 数据解析失败 " .. tostring(dbKey) .. " " .. tostring(err))
        return nil
    end
    local ok, value = pcall(func)
    if not ok then
        XLog.Error("XSaveTool: 数据解析失败 " .. tostring(dbKey) .. " " .. tostring(value))
        return nil
    end
    return value
end

local BYTE_QUOTE = 34 -- "
local BYTE_BRACE = 123 -- {

local function Decode(text, dbKey) 
    local c = stringByte(text, 1)

    -- load 每次都要编译一段代码，开销比查表大得多。
    if c == BYTE_QUOTE then
        if stringByte(text, -1) == BYTE_QUOTE and #text >= 2 then
            local inner = stringSub(text, 2, -2)        -- 去掉首尾引号
            -- ① 没有反斜杠：内容就是原文
            if not stringFind(inner, "\\", 1, true) then
                return inner
            end
            -- ② 只由 \ddd 组成：旧版 Stringify 的格式，查表还原
            if not stringFind(inner, "[^\\%d]") and not stringFind(inner, "\\\\") then
                return (stringGsub(inner, "\\(%d%d?%d?)", ByteUnescape))
            end
        end
        
    elseif c == BYTE_BRACE then
        return Deserialize(text, dbKey)
    elseif text == "true" then
        return true
    elseif text == "false" then
        return false
    elseif text == "nil" then
        return nil
    else
        local n = tonumber(text)
        if n then
            return n
        end
    end
    return Deserialize(text, dbKey)
end

--endregion

local DbKeyCacheLimit = 2048
local DbKeyCache = {}
local DbKeyCacheCount = 0

--已确认库里没有这个key,GetData直接返回nil,减少跨语言的开销
local MissCache = {}
local MissCount = 0
local MissLimit = 2048

local function GetDbKey(key)
    -- 这俩类型就不缓存了
    if type(key) == "function" or type(key) == "table" then
        return LuaDataHeader .. Stringify(key, true)
    end
    
    local dbKey = DbKeyCache[key]
    if dbKey then
        return dbKey
    end
    dbKey = LuaDataHeader .. Stringify(key, true)
    if DbKeyCacheCount >= DbKeyCacheLimit then
        DbKeyCache = {}
        DbKeyCacheCount = 0
    end
    DbKeyCache[key] = dbKey
    DbKeyCacheCount = DbKeyCacheCount + 1
    return dbKey
end

local function MarkMiss(key)
    if MissCache[key] then
        return
    end
    if MissCount >= MissLimit then
        MissCache = {}
        MissCount = 0
    end
    MissCache[key] = true
    MissCount = MissCount + 1
end

local function UnmarkMiss(key)
    if MissCache[key] then
        MissCache[key] = nil
        MissCount = MissCount - 1
    end
end

function XSaveTool.SaveData(key, value)
    if not key then
        return
    end
    --兼容之前的旧逻辑，存false时也会干掉对应的Key，外部有很多地方是存false，使用的时又当成了其他类型去处理
    if value == nil or value == false then
        XSaveTool.RemoveData(key)
        return
    end
    local cached = Cache[key]
    --与已存的值相同(table可能被就地修改过,总是写)
    if value == cached and type(value) ~= "table" then
        return
    end
    Cache[key] = value
    UnmarkMiss(key)
    PrefsSetString(GetDbKey(key), Serialize(value))
end

function XSaveTool.RemoveData(key)
    if not key then
        return
    end
    local dbKey = GetDbKey(key)
    Cache[key] = nil
    MarkMiss(key)
    PrefsDeleteKey(dbKey)
end

function XSaveTool.GetData(key)
    if not key then
        return
    end
    local cached = Cache[key]
    if cached ~= nil then
        return cached
    end
    --减少跨语言消耗
    if MissCache[key] then
        return nil
    end
    local dbKey = GetDbKey(key)
    local value = PrefsGetString(dbKey)
    if string.IsNilOrEmpty(value) or value == "nil" then
        MarkMiss(key)
        return nil
    end
    value = Decode(value, dbKey)
    if value == nil then
        MarkMiss(key)
    else
        Cache[key] = value
    end
    return value
end

--- 立即同步到数据库中, SQLite版默认由C#每1s/失焦/切后台/退出时提交;充值等关键标记写完后调用
--------------------------
function XSaveTool.Flush()
    PrefsSave()
end

--- 删除所有缓存数据(调试)
--------------------------
function XSaveTool.RemoveAll()
    local enable1 = XDataCenter.GuideManager.GetDisableState()
    local enable2 = XDataCenter.CommunicationManager.CheckFuncDisable()
    local enable3 = XDataCenter.FunctionEventManager.CheckFuncDisable()
    local enable4 = XRpc.CheckLuaNetLogEnable()
    
    Cache = {}
    MissCache = {}
    MissCount = 0
    PrefsDeleteAll()
    
    XDataCenter.GuideManager.ChangeFuncDisable(enable1)
    XDataCenter.CommunicationManager.ChangeFuncDisable(enable2)
    XDataCenter.FunctionEventManager.ChangeFuncDisable(enable3)
    XRpc.SetLuaNetLogEnable(enable4)
    PrefsSave()
end
