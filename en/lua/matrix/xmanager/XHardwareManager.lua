XHardwareManager = XHardwareManager or {}

local XQualityManager = CS.XQualityManager.Instance
local IosHardwareTable = "Client/Hardware/IosHardware.tab";
---@type XHardwareManager
local CSXHardwareManager = CS.XHardwareManager

local XRenderQuality = {
    Lowest = 0,
    Low = 1,
    Middle = 2,
    High = 3,
    Highest = 4
}

local Inited_IOS = false

--ios默认高档配置，其他需要指定的在这里写
local IOS_TABLE = {

    -- 已全部由IosHardware.tab 设置

    -- ["iPad11,1"] = XRenderQuality.Highest,
    -- ["iPad11,2"] = XRenderQuality.Highest,
    -- ["iPad11,3"] = XRenderQuality.Highest,
    -- ["iPad11,4"] = XRenderQuality.Highest,
    -- ["iPad8,1"] = XRenderQuality.Highest,
    -- ["iPad8,2"] = XRenderQuality.Highest,
    -- ["iPad8,3"] = XRenderQuality.Highest,
    -- ["iPad8,4"] = XRenderQuality.Highest,
    -- ["iPad8,5"] = XRenderQuality.Highest,
    -- ["iPad8,6"] = XRenderQuality.Highest,
    -- ["iPad8,7"] = XRenderQuality.Highest,
    -- ["iPad8,8"] = XRenderQuality.Highest,

    -- ["iPad7,1"] = XRenderQuality.Highest,
    -- ["iPad7,2"] = XRenderQuality.Highest,
    -- ["iPad7,3"] = XRenderQuality.Highest,
    -- ["iPad7,4"] = XRenderQuality.Highest,
    -- ["iPad7,5"] = XRenderQuality.Middle,
    -- ["iPad7,6"] = XRenderQuality.Middle,
    -- ["iPad7,7"] = XRenderQuality.Highest,

    -- ["iPad6,11"] = XRenderQuality.Middle,
    -- ["iPad6,12"] = XRenderQuality.Middle,

    -- ["iPad6,1"] = XRenderQuality.Highest,
    -- ["iPad6,2"] = XRenderQuality.Highest,
    -- ["iPad6,3"] = XRenderQuality.Middle,
    -- ["iPad6,4"] = XRenderQuality.Middle,
    -- ["iPad6,5"] = XRenderQuality.Highest,
    -- ["iPad6,6"] = XRenderQuality.Highest,
    -- ["iPad6,7"] = XRenderQuality.Highest,

    -- ["iPad5,1"] = XRenderQuality.Middle,
    -- ["iPad5,2"] = XRenderQuality.Middle,
    -- ["iPad5,3"] = XRenderQuality.Middle,
    -- ["iPad5,4"] = XRenderQuality.Middle,
    -- ["iPad5,5"] = XRenderQuality.Middle,

    -- ["iPad4,1"] = XRenderQuality.Highest,
    -- ["iPad4,2"] = XRenderQuality.Highest,
    -- ["iPad4,3"] = XRenderQuality.Highest,
    -- ["iPad4,7"] = XRenderQuality.Highest,
    -- ["iPad4,8"] = XRenderQuality.Highest,
    -- ["iPad4,9"] = XRenderQuality.Highest,

    -- ["iPad3,1"] = XRenderQuality.Highest,
    -- ["iPad3,2"] = XRenderQuality.Highest,
    -- ["iPad3,3"] = XRenderQuality.Highest,
    -- ["iPad3,4"] = XRenderQuality.Highest,
    -- ["iPad3,5"] = XRenderQuality.Highest,
    -- ["iPad3,6"] = XRenderQuality.Highest,




    -- ["iPhone1,1"] = XRenderQuality.Low,
    -- ["iPhone1,2"] = XRenderQuality.Low,
    -- ["iPhone2,1"] = XRenderQuality.Low,
    -- ["iPhone3,1"] = XRenderQuality.Low,
    -- ["iPhone3,2"] = XRenderQuality.Low,
    -- ["iPhone3,3"] = XRenderQuality.Low,
    -- ["iPhone4,1"] = XRenderQuality.Low,

    -- ["iPhone5,1"] = XRenderQuality.Low,
    -- ["iPhone5,2"] = XRenderQuality.Low,
    -- ["iPhone5,3"] = XRenderQuality.Low,
    -- ["iPhone5,4"] = XRenderQuality.Low,

    -- ["iPhone6,1"] = XRenderQuality.Low,
    -- ["iPhone6,2"] = XRenderQuality.Low,

    -- ["iPhone7,2"] = XRenderQuality.Middle,
    -- ["iPhone7,1"] = XRenderQuality.Middle,

    -- --iphone 6s
    -- ["iPhone8,1"] = XRenderQuality.Middle,
    -- ["iPhone8,2"] = XRenderQuality.Middle,
    -- ["iPhone8,4"] = XRenderQuality.High,

    -- --iphone 7
    -- ["iPhone9,1"] = XRenderQuality.High,
    -- ["iPhone9,2"] = XRenderQuality.High,
    -- ["iPhone9,3"] = XRenderQuality.High,
    -- ["iPhone9,4"] = XRenderQuality.High,

    -- --iphone 8
    -- ["iPhone10,1"] = XRenderQuality.High,
    -- ["iPhone10,4"] = XRenderQuality.High,

    -- --iphone 8 plus
    -- ["iPhone10,2"] = XRenderQuality.High,
    -- ["iPhone10,5"] = XRenderQuality.High,

    -- --iphone x
    -- ["iPhone10,3"] = XRenderQuality.High,
    -- ["iPhone10,6"] = XRenderQuality.High,

    -- --iphone xr
    -- ["iPhone11,8"] = XRenderQuality.Highest,

    -- --iphone xs
    -- ["iPhone11,2"] = XRenderQuality.High,

    -- --iphone xs max
    -- ["iPhone11,6"] = XRenderQuality.High,

    -- --???
    -- ["iPhone11,4"] = XRenderQuality.Highest,
    -- ["iPhone11,1"] = XRenderQuality.Highest,
    -- ["iPhone11,3"] = XRenderQuality.Highest,
    -- ["iPhone11,5"] = XRenderQuality.Highest,
    -- ["iPhone11,7"] = XRenderQuality.Highest,
    -- ["iPhone11,9"] = XRenderQuality.Highest,

    -- ["iPhone12,1"] = XRenderQuality.Highest,
    -- ["iPhone12,2"] = XRenderQuality.Highest,
    -- ["iPhone12,3"] = XRenderQuality.Highest,
    -- ["iPhone12,4"] = XRenderQuality.Highest,
    -- ["iPhone12,5"] = XRenderQuality.Highest,
    -- ["iPhone12,6"] = XRenderQuality.Highest,
    -- ["iPhone12,7"] = XRenderQuality.Highest,
    -- ["iPhone12,8"] = XRenderQuality.Highest,
    -- ["iPhone12,9"] = XRenderQuality.Highest,

    -- --iphone 13

    -- --iphone 14

    -- --iphone 15
}

local IOS_LOW_MEMORY_THRESHOLD_MB = 4 * 1024
local IOS_MEMORY_TIER = XRenderQuality.Middle

--"iPhone18,6" -> "iPhone", 18
local function ParseIOSModel(name)
    local family, major = string.match(name, "^(iPhone)(%d+),%d+$")
    if not family then
        family, major = string.match(name, "^(iPad)(%d+),%d+$")
    end
    if not family then
        return nil
    end
    return family, tonumber(major)
end

-- 不在配置表中的机型判档
function XHardwareManager.GetUnlistedIOSQuality(iosName)
    local family, major = ParseIOSModel(iosName)
    if not family then
        return nil
    end

    local maxMajor
    local minMajor
    local minTierByMajor = {}
    for name, q in pairs(IOS_TABLE) do
        local f, m = ParseIOSModel(name)
        if f == family then
            if not maxMajor or m > maxMajor then
                maxMajor = m
            end
            if not minMajor or m < minMajor then
                minMajor = m
            end
            if not minTierByMajor[m] or q < minTierByMajor[m] then
                minTierByMajor[m] = q
            end
        end
    end
    if not maxMajor or not minMajor then
        return nil
    end

    if major > maxMajor then
        return XRenderQuality.Highest
    end
    if major < minMajor then
        return XRenderQuality.Low
    end
    --取同型号档位最低的作为目标档
    for m = major, minMajor, -1 do
        if minTierByMajor[m] then
            return minTierByMajor[m]
        end
    end
    return nil
end

function XHardwareManager.CheckIOS()
    XHardwareManager.InitIOSTable()
    local iosName = CS.UnityEngine.SystemInfo.deviceModel
    XLog.Debug("IOS Model name:" .. tostring(iosName))

    if not iosName or iosName == "" then
        return XRenderQuality.High
    end

    local quality = IOS_TABLE[iosName]

    if not quality then
        quality = XHardwareManager.GetUnlistedIOSQuality(iosName)
        XLog.Debug("XHardwareManager.CheckIOS: model not in table, unlisted quality=" .. tostring(quality))
    end

    if not quality then
        quality = XRenderQuality.High
    end

    -- 内存降档
    local memoryMB = CS.UnityEngine.SystemInfo.systemMemorySize
    if memoryMB and memoryMB > 0 and memoryMB <= IOS_LOW_MEMORY_THRESHOLD_MB then
        if quality > IOS_MEMORY_TIER then
            XLog.Debug("XHardwareManager.CheckIOS: low memory downgrade, memoryMB=" .. tostring(memoryMB))
            return IOS_MEMORY_TIER
        end
    end

    return quality
end

function XHardwareManager.InitIOSTable()
    if Inited_IOS then
        return
    end
    Inited_IOS = true

    -- 加载IOS配置
    local config = XTableManager.ReadAllByStringKey(IosHardwareTable, XTable.XTableIosHardware, "PhoneName");
    for k, v in pairs(config) do
        if IOS_TABLE[k] == nil then
            IOS_TABLE[k] = v["Quality"]
        end
    end
end


--设置硬件相关分辨率
function XHardwareManager.SetHardwareResolution()
    local model = CS.UnityEngine.SystemInfo.deviceModel
    if not model then
        XQualityManager:SetHardwareScale(1)
        return
    end

    if model then

        --iphone x 设置一个0.9分辨率进去
        if model == "iPhone10,3" or model == "iPhone10,6" or model == "iPhone11,6" then
            XQualityManager:SetHardwareScale(0.9)
            return
        end

    end


    XQualityManager:SetHardwareScale(1)
end


local ANDROID_LOW_MEMORY_THRESHOLD_MB = 6 * 1024
local ANDROID_MEMORY_TIER = XRenderQuality.Middle

function XHardwareManager.CheckAndroid()
    local quality = XHardwareManager.CheckGpuAndroid(CS.UnityEngine.SystemInfo.graphicsDeviceName)

    -- 模拟器不做内存降档
    if XQualityManager.IsSimulator then
        return quality
    end

    -- 内存降档
    local memoryMB = CS.UnityEngine.SystemInfo.systemMemorySize
    if memoryMB and memoryMB > 0 and memoryMB <= ANDROID_LOW_MEMORY_THRESHOLD_MB then
        if quality > ANDROID_MEMORY_TIER then
            XLog.Debug("XHardwareManager.CheckAndroid: low memory downgrade, memoryMB=" .. tostring(memoryMB))
            return ANDROID_MEMORY_TIER
        end
    end

    return quality
end

--- "642l" -> 642
local function FindLeadingNumber(tokens, startIndex)
    for i = startIndex or 1, #tokens do
        local num = string.match(tokens[i], "^(%d+)")
        if num then
            return tonumber(num)
        end
    end
    return nil
end
function XHardwareManager.CheckGpuAdreno(tokens)
    local num = FindLeadingNumber(tokens, 2)
    if not num then
        XLog.Warning("XHardwareManager.CheckGpuAdreno: Getting quality fail, unknow device.")
        return XRenderQuality.High
    end

    if num >= 820 then
        return XRenderQuality.Highest
    elseif num >= 800 then
        return XRenderQuality.Middle
    elseif num >= 750 then
        return XRenderQuality.Highest
    elseif num >= 722 then
        return XRenderQuality.High
    elseif num >= 640 then
        return XRenderQuality.Middle
    else
        return XRenderQuality.Low
    end
end

function XHardwareManager.CheckGpuPowerVR(tokens)
    for i = 1, #tokens do
        if string.match(tokens[i], "^dxt") or string.match(tokens[i], "^cxt") then
            return XRenderQuality.High
        end
    end
    return XRenderQuality.Low
end

--- 解析 Mali / Immortalis：返回 型号数字、核数（无则 nil）、是否 Immortalis、是否 Ultra、是否 T 系列
--- 如"mali g1 ultra mc12" -> 1, 12, false, true
function XHardwareManager.ParseMali(tokens)
    local model, cores, isTSeries
    local immortalis, ultra = false, false
    for i = 1, #tokens do
        local token = tokens[i]
        if token == "immortalis" then
            immortalis = true
        elseif token == "ultra" then
            ultra = true
        else
            local c = string.match(token, "^m[cp](%d+)$")
            if c then
                cores = tonumber(c)
            elseif not model then
                local series, num = string.match(token, "^([gt])(%d+)%a?$")
                if num then
                    model = tonumber(num)
                    isTSeries = series == "t"
                end
            end
        end
    end
    return model, cores, immortalis, ultra, isTSeries
end

--- Mali
function XHardwareManager.CheckGpuMali(tokens)
    local model, cores, immortalis, ultra, isTSeries = XHardwareManager.ParseMali(tokens)
    if not model then
        XLog.Warning("XHardwareManager.CheckGpuMali: Getting quality fail, unknow device.")
        return XRenderQuality.High
    end
    if ultra then
        return XRenderQuality.Highest
    end
    if isTSeries then
        return XRenderQuality.Low
    end
    if immortalis then
        if model >= 720 then
            return XRenderQuality.Highest
        end
        return XRenderQuality.High
    end

    cores = cores or 0
    if model >= 900 then
        return XRenderQuality.Highest
    elseif model >= 715 then
        return XRenderQuality.High
    elseif model >= 700 then
        if cores >= 10 then
            return XRenderQuality.High
        end
        return XRenderQuality.Middle
    elseif model >= 615 then
        if cores >= 5 then
            return XRenderQuality.High
        end
        return XRenderQuality.Middle
    elseif model >= 600 then
        return XRenderQuality.Middle
    elseif model == 68 or model == 77 or model == 78 then
        return XRenderQuality.Middle
    elseif model == 76 then
        if cores >= 10 then
            return XRenderQuality.Middle
        end
        return XRenderQuality.Low
    elseif model == 57 then
        if cores >= 5 then
            return XRenderQuality.Middle
        end
        return XRenderQuality.Low
    end
    return XRenderQuality.Low
end

function XHardwareManager.CheckGpuTegra(tokens)
    for i = 1, #tokens do
        local text = tokens[i]
        if text == "k1" then
            return XRenderQuality.Lowest
        end
        if text == "x1" then
            return XRenderQuality.Low
        end
    end
    XLog.Error("XHardwareManager.CheckGpuTegra: Getting quality fail, unknow device.")
    return XRenderQuality.High
end

--- Maleoon（麒麟）
function XHardwareManager.CheckGpuMaleoon(tokens)
    local num = FindLeadingNumber(tokens, 2)
    if not num then
        return XRenderQuality.High
    end
    if num >= 930 then
        return XRenderQuality.High
    end
    return XRenderQuality.Middle
end

--- Xclipse（三星 Exynos）
function XHardwareManager.CheckGpuXclipse(gpuName)
    local num = tonumber(string.match(gpuName, "xclipse%s*(%d+)"))
    if not num then
        return XRenderQuality.High
    end
    if num >= 950 then
        return XRenderQuality.Highest
    elseif num >= 900 then
        return XRenderQuality.High
    end
    return XRenderQuality.Middle
end

--- 按 GPU 判档
function XHardwareManager.CheckGpuAndroid(gpuName)

    XQualityManager.IsSimulator = false

    if not gpuName or gpuName == "" then
        XLog.Error("XHardwareManager.CheckGpuAndroid: Getting quality fail, gpuName is nil.")
        return XRenderQuality.High
    end

    -- Pretreatment
    gpuName = string.lower(gpuName)
    local separators = { '\t', '\r', '\n', '+', '-', ':', '_', '(', ')' }
    for i = 1, #separators do
        gpuName = string.gsub(gpuName, "%" .. separators[i], ' ')
    end
    local tokens = string.Split(gpuName, ' ', true)
    local tokenLength = #tokens
    if not tokens or tokenLength == 0 then
        XLog.Error("XHardwareManager.CheckGpuAndroid: Split gpu name fail.")
        return XRenderQuality.High
    end

    local token1 = tokens[1]
    local token2 = nil
    if tokenLength >= 2 then
        token2 = tokens[2]
    end

    local cpuName = string.lower(CS.UnityEngine.SystemInfo.processorType or "")

    local deviceModel = CS.UnityEngine.SystemInfo.deviceModel

    if deviceModel and deviceModel ~= "" then
        deviceModel = string.lower(deviceModel)
    else
        deviceModel = ""
    end

    --检查模拟器
    if string.match(gpuName, "direct3d") or string.match(gpuName, "geforce") or string.match(gpuName, "gtx") or string.match(gpuName, "mumu") or string.match(gpuName, "nvidia")
    or string.match(cpuName, "intel") or string.match(cpuName, "amd") or string.match(cpuName, "Kirin9000s")
    or string.match(deviceModel, "mumu") then
        XLog.Debug("XHardwareManager.SetAndroidSimulator")
        XQualityManager.IsSimulator = true
        return XRenderQuality.Highest
    end

    --检查手机
    if string.find(gpuName, "xclipse", 1, true) then
        return XHardwareManager.CheckGpuXclipse(gpuName)
    elseif string.match(token1, "vivante") then
        return XRenderQuality.High
    elseif token1 == "adreno" then
        return XHardwareManager.CheckGpuAdreno(tokens)
    elseif token1 == "powervr" or token1 == "imagination" or token1 == "img" or token1 == "sgx" or token1 == "rogue" then
        return XHardwareManager.CheckGpuPowerVR(tokens)
    elseif token1 == "arm" or token1 == "mali" or token1 == "immortalis" or (tokenLength > 1 and token2 and token2 == "mali") then
        return XHardwareManager.CheckGpuMali(tokens)
    elseif token1 == "tegra" then
        return XHardwareManager.CheckGpuTegra(tokens)
    elseif token1 == "maleoon" then
        return XHardwareManager.CheckGpuMaleoon(tokens)
    end

    XLog.Error("XHardwareManager.CheckGpuAndroid: Getting quality fail, unknow device, gpu name = \"" .. gpuName .. "\"." .. " cpuName=" .. cpuName)

    return XRenderQuality.High
end

local IsLowMemoryDeviceLua = nil
local LowMemoryLimitMB = 1024 * 4

function XHardwareManager.GetIsLowMemoryDevice()
    -- 非debug环境只算一次就行，debug可能会有测试过程重载，所以每次重算
    if not XMain.IsEditorDebug then
        if IsLowMemoryDeviceLua ~= nil then
            return IsLowMemoryDeviceLua
        end
    end
    
    -- 热更修复：移动端低内存设备计算单独算
    if not XMain.IsWindowsEditor then
        if CS.UnityEngine.Application.platform == CS.UnityEngine.RuntimePlatform.Android or CS.UnityEngine.Application.platform == CS.UnityEngine.RuntimePlatform.IPhonePlayer then
            local memorySize = CS.UnityEngine.SystemInfo.systemMemorySize

            -- 取不到内存信息，或者内存值不超过阈值，都属于低内存设备环境
            if not XTool.IsNumberValidEx(memorySize) or memorySize <= LowMemoryLimitMB then
                IsLowMemoryDeviceLua = true
            else
                IsLowMemoryDeviceLua = false
            end
            
            return IsLowMemoryDeviceLua
        end
    end

    IsLowMemoryDeviceLua = CSXHardwareManager.LowMemoryDevice
    
    return IsLowMemoryDeviceLua
end

function XHardwareManager.GetDriveTotalSize()
    return CS.XAppPlatBridge.GetTotalDiskSize()
end

function XHardwareManager.GetDriveTotalFreeSpace()
    return CS.XAppPlatBridge.GetAvailableDiskSize()
end