XFashionConfigs = XConfigCenter.CreateTableConfig(XFashionConfigs, "XFashionConfigs", "Fashion")

local TABLE_FASHION_SERIES = "Client/Fashion/FashionSeries.tab"
local TABLE_FASHION_PATH = "Share/Fashion/Fashion.tab"
local TABLE_FASHION_VOICE_PATH = "Client/Fashion/FashionVoice.tab"

--=============
--配置表枚举
--TableName : 表名，对应需要读取的表的文件名字，不写即为枚举的Key字符串
--TableDefindName : 表定于名，默认同表名
--ReadFuncName : 读取表格的方法，默认为ReadByIntKey
--ReadKeyName : 读取表格的主键名，默认为Id
--DirType : 读取的文件夹类型XConfigCenter.DirectoryType，默认是Share
--LogKey : GetCfgByIdKey方法idKey找不到时所输出的日志信息，默认是唯一Id
--=============
XFashionConfigs.TableKey = enum({
    FashionAureole = {},
    FashionAccessory = { DirType = XConfigCenter.DirectoryType.Client },
    Fashion = {}
})

--涂装头像类型
XFashionConfigs.HeadPortraitType = {
    Default = 0, --默认
    Liberation = 1, --终解
    Fashion = 2, --涂装头像
    EvolutionDynamic = 3, -- 进化动态头像
}

--- 角色头像样式
XFashionConfigs.RoleHeadStyle = {
    Small = 1,
    Big = 2,
    Roundness = 3,
    BigRoundness = 4,
}

local FashionSeriesConfig = {}
local FashionVoiceConfig = nil
local FashionAccessoryConfigsByFashionId = {}
-- local CharacterAureoleIdDic = {} -- 角色id和终解环数据字典

---------------------------------------------------FashionAccessory.tab数据读取---------------------------------------------------------
local function InitFashionAccessoryConfigs()
    FashionAccessoryConfigsByFashionId = {}
    local configs = XFashionConfigs.GetAllConfigs(XFashionConfigs.TableKey.FashionAccessory)
            or {}
    for _, config in pairs(configs) do
        local fashionId = config.FashionId
        local configList = FashionAccessoryConfigsByFashionId[fashionId]
        if not configList then
            configList = {}
            FashionAccessoryConfigsByFashionId[fashionId] = configList
        end
        configList[#configList + 1] = config
    end
end

function XFashionConfigs.Init()
    FashionSeriesConfig = XTableManager.ReadByIntKey(TABLE_FASHION_SERIES, XTable.XTableFashionSeries, "Id")
    InitFashionAccessoryConfigs()
end

---@param fashionId number
---@return XTableFashionAccessory[]
function XFashionConfigs.GetFashionAccessoryConfigsByFashionId(fashionId)
    if not XTool.IsNumberValid(fashionId) then
        return {}
    end

    return FashionAccessoryConfigsByFashionId[fashionId] or {}
end

---------------------------------------------------FashionSeries.tab数据读取---------------------------------------------------------
local function GetFashionSeriesConfig(id)
    local cfg = FashionSeriesConfig[id]
    if cfg == nil then
        XLog.ErrorTableDataNotFound("XFashionConfigs.GetFashionSeriesConfig",
        "涂装系列",
        TABLE_FASHION_SERIES,
        "Id",
        tostring(id))
        return {}
    end
    return cfg
end

function XFashionConfigs.GetAureoleEffectPathById(id)
    local cfg = XFashionConfigs.GetAllConfigs(XFashionConfigs.TableKey.FashionAureole)[id]
    return cfg and cfg.EffectPath
end

function XFashionConfigs.GetFashionCfgById(id)
    return XFashionConfigs.GetAllConfigs(XFashionConfigs.TableKey.Fashion)[id]
end

---
--- 获取涂装系列名称
function XFashionConfigs.GetSeriesName(id)
    local cfg = GetFashionSeriesConfig(id)
    if not cfg.Name then
        XLog.ErrorTableDataNotFound("XFashionConfigs.GetSeriesName",
        "涂装名称",
        TABLE_FASHION_SERIES,
        "Id",
        tostring(id))
        return ""
    end
    return cfg.Name
end

---@return XTableFashion
function XFashionConfigs.GetFashionTemplate(fashionId)
    local template = XFashionConfigs.GetAllConfigs(XFashionConfigs.TableKey.Fashion)[fashionId]
    if not template then
        XLog.ErrorTableDataNotFound("XFashionConfigs.GetFashionTemplate", 
                "Fashion", TABLE_FASHION_PATH, "Id", tostring(fashionId))
        return {}
    end
    return template
end 

---@return XTableFashion[]
function XFashionConfigs.GetFashionTemplates()
    return XFashionConfigs.GetAllConfigs(XFashionConfigs.TableKey.Fashion)
end 

function XFashionConfigs.GetFashionLiberationEffectRootAndPath(fashionId)
    local template = XFashionConfigs.GetFashionTemplate(fashionId)

    local rootName, fxPath = template.EffectRootName, template.EffectPath

    if not rootName or not fxPath then
        XLog.ErrorTableDataNotFound("XFashionManager.GetFashionLiberationEffectRootAndPath", "EffectRootName/EffectPath", TABLE_FASHION_PATH, "Id", tostring(fashionId))
        return "", ""
    end
    return rootName, fxPath
end

--- 涂装头像是否为动态头像（配了动态列即动态，动态列落地前恒返回false走静态）
---@param fashionId number 涂装Id
---@param headPortraitType number XFashionConfigs.HeadPortraitType
---@return boolean
function XFashionConfigs.CheckFashionHeadIsDynamic(fashionId, headPortraitType)
    local mainSpineSrc = XFashionConfigs.GetFashionHeadMainSpineSrc(fashionId, headPortraitType)
    return not string.IsNilOrEmpty(mainSpineSrc)
end

--- 获取涂装头像的动态主Spine路径
---@param fashionId number 涂装Id
---@param headPortraitType number XFashionConfigs.HeadPortraitType
---@return string
function XFashionConfigs.GetFashionHeadMainSpineSrc(fashionId, headPortraitType)
    local template = XFashionConfigs.GetFashionTemplate(fashionId)
    if headPortraitType == XFashionConfigs.HeadPortraitType.Liberation then
        return template.SmallHeadIconDynamicLiberation
    elseif headPortraitType == XFashionConfigs.HeadPortraitType.Fashion then
        return template.SmallHeadIconDynamicFashion
    elseif headPortraitType == XFashionConfigs.HeadPortraitType.EvolutionDynamic then
        return template.EvolutionSpineAssets
    end
end

--region 涂装音效相关
local function GetFashionVoiceCfgs()
    if not FashionVoiceConfig then
        FashionVoiceConfig = XTableManager.ReadByIntKey(TABLE_FASHION_VOICE_PATH, XTable.XTableFashionVoice, "FashionId")
    end
    
    return FashionVoiceConfig
end

local function GetFashionVoiceConfig(fashionId)
    local configs = GetFashionVoiceCfgs()
    
    return configs[fashionId]
end

function XFashionConfigs.GetFashionCueIdByFashionId(fashionId)
    local config = GetFashionVoiceConfig(fashionId)

    if not config then
        return
    end
    
    return config.CueId
end
--endregion