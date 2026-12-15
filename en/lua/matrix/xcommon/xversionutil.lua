-- 版本号工具。按需 require（不全局预加载）：local XVersionUtil = require("XCommon/XVersionUtil")
local XVersionUtil = {}

local stringFind = string.find
local stringSub = string.sub

-- 取版本号前若干段，例如 GetVersionPrefix("4.5.12", 2) -> "4.5"
-- segmentCount 默认 2；大于实际段数时返回全部；nil/空返回 ""
-- 实现按 "." 定位截断，不分配中间表，降低 GC 开销
function XVersionUtil.GetVersionPrefix(versionString, segmentCount)
    if versionString == nil or versionString == "" then
        return ""
    end
    versionString = tostring(versionString)
    segmentCount = segmentCount or 2
    local position = 0
    for _ = 1, segmentCount do
        local dot = stringFind(versionString, ".", position + 1, true)
        if not dot then
            return versionString
        end
        position = dot
    end
    return stringSub(versionString, 1, position - 1)
end

-- 客户端资源版本号（C# 侧 XRemoteConfig.DocumentVersion）
function XVersionUtil.GetDocumentVersion()
    return CS.XRemoteConfig.DocumentVersion
end

-- 客户端应用版本号（C# 侧 XRemoteConfig.ApplicationVersion）
function XVersionUtil.GetApplicationVersion()
    return CS.XRemoteConfig.ApplicationVersion
end

return XVersionUtil
