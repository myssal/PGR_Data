---@class XSubPackageModel : XModel
---@field _SubpackageDict table<number, XSubpackage>
local XSubPackageModel = XClass(XModel, "XSubPackageModel")

local XSubpackage

local TableKey = {
    -- 分包客户端配置
    SubPackageClientConfig = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.String,
    },
    --分包分组
    SubPackageGroup = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    --分包
    SubPackage = {
        CacheType = XConfigUtil.CacheType.Normal,
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    --分包拦截检测
    SubPackageIntercept = {
        CacheType = XConfigUtil.CacheType.Temp,
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    -- 关卡关联视频，运行时再反查包外Res。
    StageVideoDependency = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "StageId",
    },
    --涂装下载配置
    FashionDownloadConfig = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "FashionId",
    },
    --涂装下载人工控制
    FashionDownloadDetailControl = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "FashionId",
    },
    --下载预览控制配置
    UiDownloadPreviewControl = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    --章节下载配置
    ChapterDownloadConfig = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "FunctionType",
    },
    -- 连体章节共用下载检查范围。
    ChapterDownloadGroup = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
        Identifier = "GroupId",
    },
    --章节下载人工控制配置
    ChapterDownloadDetailControl = {
        CacheType = XConfigUtil.CacheType.Normal,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "FunctionTypeChapterConfigId",
    },
    --玩法涂装关联配置
    FunctionIdFashionRelative = {
        CacheType = XConfigUtil.CacheType.Temp,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "FunctionId",
    },
}

function XSubPackageModel:OnInit()
    self._ConfigUtil:InitConfigByTableKey("SubPackage", TableKey)

    self._SubpackageDict = {}
    
    self._ResourceDict = {}
    
    self.HasResIdCheckStoryId = {} -- 是否被检查过

    self._NecessarySubIds = nil --必要资源

    self._SubId2GroupId = {}
    
    self._ResId2PackageId = nil

    self._SubIntercept = nil
    self._ChapterDownloadResIdMap = nil
    self._ChapterDownloadGroupKeys = nil

    self._IsDlcBuild = CS.XInfo.IsDlcBuild

    self._LaunchType = CS.XRemoteConfig.LaunchSelectType
end

function XSubPackageModel:ClearPrivate()
    self:ClearTemp()
end

function XSubPackageModel:ResetAll()
    self:ClearTemp()
end

function XSubPackageModel:ClearTemp()
    self._ChapterDownloadResIdMap = nil
    self._ChapterDownloadGroupKeys = nil
    self._GroupIdList = nil
    self._NecessarySubIds = nil
    self._ResId2PackageId = nil
end

---@return string
function XSubPackageModel:GetClientConfigValue(key, index)
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.SubPackageClientConfig, key)
    return config and config.Values[index or 1] or ""
end

function XSubPackageModel:GetGroupIdList()
    if self._GroupIdList then
        return self._GroupIdList
    end

    local list = {}

    ---@type table<number, XTableSubPackageGroup>
    local templates = self._ConfigUtil:GetByTableKey(TableKey.SubPackageGroup)
    for id, _ in pairs(templates) do
        table.insert(list, id)
    end

    table.sort(list, function(a, b)
        return a < b
    end)

    self._GroupIdList = list

    return list
end

function XSubPackageModel:InitSubIntercept()
    self._SubIntercept = {}
    ---@type table<number, XTableSubPackageIntercept>
    local templates = self._ConfigUtil:GetByTableKey(TableKey.SubPackageIntercept)
    for _, template in pairs(templates) do
        local entryType = template.EntryType
        if not self._SubIntercept[entryType] then
            self._SubIntercept[entryType] = {}
        end
        if XTool.IsTableEmpty(template.Params) then
            self._SubIntercept[entryType][0] = template
        else
            for _, param in pairs(template.Params) do
                self._SubIntercept[entryType][param] = template
            end
        end
    end
end

--- 获取分包组配置
---@param groupId number 组Id
---@return XTableSubPackageGroup
--------------------------
function XSubPackageModel:GetGroupTemplate(groupId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.SubPackageGroup, groupId)
end

--- 获取分包配置
---@param subpackageId number
---@return XTableSubPackage
--------------------------
function XSubPackageModel:GetSubpackageTemplate(subpackageId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.SubPackage, subpackageId)
end

function XSubPackageModel:GetSubPackageName(subpackageId)
    local template = self:GetSubpackageTemplate(subpackageId)
    return template and template.Name or "???"
end

function XSubPackageModel:GetSubpackageIndex(subpackageId)
    local template = self:GetSubpackageTemplate(subpackageId)
    return template and template.Index or "???"
end

function XSubPackageModel:GetSubpackageDownloadTaskId(subpackageId)
    local template = self:GetSubpackageTemplate(subpackageId)
    return template and template.DownloadTaskId or "???"
end

---@return XTableStageVideoDependency|nil
function XSubPackageModel:GetStageVideoDependencyConfigByStageId(stageId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.StageVideoDependency, stageId, true)
end

---@return XSubpackage
function XSubPackageModel:GetSubpackageItem(subpackageId)
    if not XTool.IsNumberValid(subpackageId) then return end

    local groupId = self:GetSubpackageGroupId(subpackageId)
    if not groupId then
        XLog.Warning("Could not found subpackageId = " .. tostring(subpackageId))
        return
    end
    local item = self._SubpackageDict[subpackageId]
    if not item then
        if not XSubpackage then
            XSubpackage = require("XModule/XSubPackage/XEntity/XSubpackage")
        end
        item = XSubpackage.New(subpackageId)
        self._SubpackageDict[subpackageId] = item
    end

    return item
end

function XSubPackageModel:GetSubpackageDict()
    return self._SubpackageDict
end

---@return XResource
function XSubPackageModel:GetResourceItem(resId)
    if not XTool.IsNumberValid(resId) then return end

    local item = self._ResourceDict[resId]
    if not item then
        local XResource = require("XModule/XSubPackage/XEntity/XResource")
        item = XResource.New(resId)
        self._ResourceDict[resId] = item
    end

    return item
end

function XSubPackageModel:ResolveComplete()
    -- 1. 先初始化已有 Res 的状态，供父 Sub 判断使用。
    for _, item in pairs(self._ResourceDict) do
        if not item:FileInitComplete() then
            return false
        end
    end

    -- 2. 再初始化已有 Sub 的状态。
    for _, item in pairs(self._SubpackageDict) do
        if not item:FileInitComplete() then
            return false
        end
    end
    return true
end

function XSubPackageModel:InitSubpackage()
    ---@type table<number, XTableSubPackage>
    local templates = self._ConfigUtil:GetByTableKey(TableKey.SubPackage)
    local nType = XEnumConst.SUBPACKAGE.SUBPACKAGE_TYPE.NECESSARY
    local list = {}
    local dict = {}
    for _, template in pairs(templates) do
        if template.Type == nType then
            table.insert(list, template.Id)
        end
        local resIds = template.ResIds
        for _, resId in pairs(resIds) do
            local lst = dict[resId]
            if not lst then
                lst = {}
                dict[resId] = lst
            end
            lst[#lst + 1] = template.Id
        end
    end

    table.sort(list, function(a, b)
        local templateA = self:GetSubpackageTemplate(a)
        local templateB = self:GetSubpackageTemplate(b)
        return templateA.Index < templateB.Index
    end)

    self._ResId2PackageId = dict
    self._NecessarySubIds = list
end

function XSubPackageModel:GetNecessarySubIds()
    if self._NecessarySubIds then
        return self._NecessarySubIds
    end
    self:InitSubpackage()

    return self._NecessarySubIds
end

-- [XSubPackageModel.lua] 新增方法
function XSubPackageModel:RemoveResCache(resId)
    -- 1. 从 Model 缓存中移除 (下次 GetResourceItem 会 New 一个新的)
    self._ResourceDict[resId] = nil

    -- 2. 通知所有包含该 Res 的 Subpackage 也移除引用
    local subIds = self:GetSubpackageIdByResId(resId)
    if subIds then
        for _, subId in ipairs(subIds) do
            local subItem = self._SubpackageDict[subId]
            if subItem then
                subItem:RemoveResCache(resId)
            end
        end
    end
end

function XSubPackageModel:GetSubpackageIdByResId(resId)
    if self._ResId2PackageId and self._ResId2PackageId[resId] then
        return self._ResId2PackageId[resId]
    end
    self:InitSubpackage()

    return self._ResId2PackageId[resId]
end

function XSubPackageModel:GetSubpackageGroupId(subpackageId)
    if not XTool.IsTableEmpty(self._SubId2GroupId) then
        return self._SubId2GroupId[subpackageId]
    end
    self._SubId2GroupId = {}

    ---@type table<number, XTableSubPackageGroup>
    local templates = self._ConfigUtil:GetByTableKey(TableKey.SubPackageGroup)
    for _, template in pairs(templates) do
        for _, subId in pairs(template.SubPackageId) do
            self._SubId2GroupId[subId] = template.Id
        end
    end

    return self._SubId2GroupId[subpackageId]
end

--- 获取入口策略，参数未命中时使用默认配置。
function XSubPackageModel:GetSubpackageInterceptConfig(entryType, param)
    if not self._SubIntercept then
        self:InitSubIntercept()
    end
    local entryConfig = self._SubIntercept[entryType]
    return entryConfig and (entryConfig[param or 0] or entryConfig[0])
end

function XSubPackageModel:GetEntrySubpackageId(entryType, param)
    -- 未指定入口时检查必要资源。
    if not entryType then
        return XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.NECESSARY
    end
    if not self._SubIntercept then
        self:InitSubIntercept()
    end
    local entryConfig = self._SubIntercept[entryType]
    if not entryConfig then
        return XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.INVALID
    end
    -- 保留旧强Sub规则：入口存在但参数未命中时检查必要资源。
    local config = entryConfig[param or 0]
    if not config then
        return XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.NECESSARY
    end
    if config.CheckMode == XEnumConst.SUBPACKAGE.CHECK_MODE.SPECIFIED then
        return config.MainSubPackageId
    end
    if config.CheckMode == XEnumConst.SUBPACKAGE.CHECK_MODE.NECESSARY then
        return XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.NECESSARY
    end
    return XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.INVALID
end

--玩法入口依赖的所有Subpackage
function XSubPackageModel:GetAllSubpackageIds(entryType, param)
    local subId = self:GetEntrySubpackageId(entryType, param)
    -- XLog.Debug("SP/DN GetAllSubpackageIds 拿到 ", entryType,param,  subId)
    --不依赖分包
    if subId == XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.INVALID then
        return nil
    elseif subId == XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.NECESSARY then
        -- 必要资源SubPackageId
        -- 追加额外包前复制，避免污染必要包缓存。
        local list = {}
        for _, necessarySubId in ipairs(self:GetNecessarySubIds()) do
            list[#list + 1] = necessarySubId
        end

        -- XLog.Debug("SP/DN GetAllSubpackageIds 拿 NECESSARY ", entryType,param,  list)

        -- ExtraSubPackageIds 的作用是策划可以自定义配置不同的SubPackageId
        if entryType then
            local config = self:GetSubpackageInterceptConfig(entryType, param)
            local extraSubPackageIds = config and config.CheckMode == XEnumConst.SUBPACKAGE.CHECK_MODE.NECESSARY and config.ExtraSubPackageIds

            -- XLog.Debug("SP/DN  GetAllSubpackageIds 追 NECESSARY", entryType,  extraSubPackageIds)

            if not XTool.IsTableEmpty(extraSubPackageIds) then
                for _, subpackageId in ipairs(extraSubPackageIds) do
                    list[#list + 1] = subpackageId
                end
            end
        end
        return list
    else
        -- 自定义的SubPackageId
        local template = self:GetSubpackageTemplate(subId)
        local list = { subId }
        for _, subpackageId in ipairs(template.PreIds or {}) do
            list[#list + 1] = subpackageId
        end

        -- XLog.Debug("SP/DN GetAllSubpackageIds 拿 普通 ", entryType,param,  list)

        if entryType then
            local config = self._SubIntercept[entryType][param or 0]
            local extraSubPackageIds = config and config.ExtraSubPackageIds

            -- XLog.Debug("SP/DN  GetAllSubpackageIds 追 普通", entryType,  extraSubPackageIds)

            if not XTool.IsTableEmpty(extraSubPackageIds) then
                for _, subpackageId in ipairs(extraSubPackageIds) do
                    list[#list + 1] = subpackageId
                end
            end
        end

        return list
    end
end

--- 获取玩法入口的弱拦截SubPackageIds
---@param entryType number 入口类型
---@param param number 附加参数
---@return table|nil 弱拦截subId列表
function XSubPackageModel:GetWeakSubpackageIds(entryType, param)
    local config = self:GetSubpackageInterceptConfig(entryType, param)
    return config and config.WeakSubPackageIds
end

function XSubPackageModel:GetCookieKey(key)
    --资源只与包体有关，跟账号无关联
    return string.format("SUBPACKAGE_LOCAL_RECORD_%s", key)
end

function XSubPackageModel:GetWifiAutoSelect(groupId)
    local key = self:GetCookieKey("WIFI_SELECT" .. groupId)
    local data = XSaveTool.GetData(key)
    if not data then
        return false
    end
    return data
end

function XSubPackageModel:SaveWifiAutoSelect(groupId, value)
    local key = self:GetCookieKey("WIFI_SELECT" .. groupId)
    XSaveTool.SaveData(key, value)
end

--region 章节下载配置

local function GetChapterDownloadKey(functionType, chapterConfigId)
    return functionType * 10000 + chapterConfigId
end

-- 同一章节只能属于一个组；按组号排序使误配处理稳定。
function XSubPackageModel:GetChapterDownloadGroupKeys(functionType, chapterConfigId)
    self:_InitChapterDownloadConfig()
    if not self._ChapterDownloadGroupKeys then
        self._ChapterDownloadGroupKeys = {}
        local configs = self._ConfigUtil:Get("Client/SubPackage/ChapterDownloadGroup.tab") or {}
        local groupIds = {}
        for groupId in pairs(configs) do
            groupIds[#groupIds + 1] = groupId
        end
        table.sort(groupIds)
        for _, groupId in ipairs(groupIds) do
            local members = {}
            for _, key in ipairs(configs[groupId].FunctionTypeChapterConfigIds or {}) do
                if not self._ChapterDownloadResIdMap[key] then
                    XLog.Error(string.format("[章节下载配置错误] 连体组%s成员%s没有章节映射", groupId, key))
                elseif self._ChapterDownloadGroupKeys[key] then
                    XLog.Error(string.format("[章节下载配置错误] 连体组%s成员%s重复", groupId, key))
                else
                    members[#members + 1] = key
                    self._ChapterDownloadGroupKeys[key] = members
                end
            end
        end
    end
    local key = GetChapterDownloadKey(functionType, chapterConfigId)
    return self._ChapterDownloadGroupKeys[key] or { key }
end

function XSubPackageModel:_InitChapterDownloadConfig()
    if self._ChapterDownloadResIdMap then
        return
    end

    self._ChapterDownloadResIdMap = {}
    local resIdOwnerMap = {}
    local configs = self._ConfigUtil:GetByTableKey(TableKey.ChapterDownloadConfig) or {}
    for functionType, config in pairs(configs) do
        if functionType == XFunctionManager.FunctionName.MainLine or functionType == XFunctionManager.FunctionName.ShortStory or functionType == XFunctionManager.FunctionName.ExtralChapter then
            local chapterConfigIds = config.ChapterConfigIds or {}
            local resIds = config.ResIds or {}
            if #chapterConfigIds ~= #resIds then
                XLog.Error(string.format("[章节下载配置错误] FunctionType=%s的ChapterConfigIds与ResIds数量不一致: %d/%d",
                    tostring(functionType), #chapterConfigIds, #resIds))
            end

            local count = math.min(#chapterConfigIds, #resIds)
            local lineResIdSet = {}
            for index = 1, count do
                local chapterConfigId = chapterConfigIds[index]
                local resId = resIds[index]
                if not XTool.IsNumberValid(chapterConfigId) or chapterConfigId >= 10000 then
                    XLog.Error(string.format("[章节下载配置错误] FunctionType=%s存在非法ChapterConfigId=%s",
                        tostring(functionType), tostring(chapterConfigId)))
                elseif not XTool.IsNumberValid(resId) then
                    XLog.Error(string.format("[章节下载配置错误] FunctionType=%s ChapterConfigId=%s存在非法ResId=%s",
                        tostring(functionType), tostring(chapterConfigId), tostring(resId)))
                else
                    local key = GetChapterDownloadKey(functionType, chapterConfigId)
                    if self._ChapterDownloadResIdMap[key] then
                        XLog.Error(string.format("[章节下载配置错误] FunctionType=%s ChapterConfigId=%s重复",
                            tostring(functionType), tostring(chapterConfigId)))
                    else
                        self._ChapterDownloadResIdMap[key] = resId
                    end
                    if lineResIdSet[resId] then
                        XLog.Error(string.format("[章节下载配置错误] FunctionType=%s的ResId=%s重复",
                            tostring(functionType), tostring(resId)))
                    end
                    lineResIdSet[resId] = true
                    if resIdOwnerMap[resId] and resIdOwnerMap[resId] ~= key then
                        XLog.Error(string.format("[章节下载配置错误] ResId=%s同时映射多个章节", tostring(resId)))
                    end
                    resIdOwnerMap[resId] = key
                end
            end
        end
    end

    local controls = self._ConfigUtil:GetByTableKey(TableKey.ChapterDownloadDetailControl) or {}
    for key in pairs(controls) do
        if type(key) == "number" then
            local functionType = math.floor(key / 10000)
            local chapterConfigId = key % 10000
            if not self._ChapterDownloadResIdMap[GetChapterDownloadKey(functionType, chapterConfigId)] then
                XLog.Error(string.format("[章节下载配置错误] 人工控制项FunctionTypeChapterConfigId=%s无法命中章节配置", tostring(key)))
            end
        end
    end
end

---@return table<number, XTableChapterDownloadConfig>
function XSubPackageModel:GetAllChapterDownloadConfigs()
    self:_InitChapterDownloadConfig()
    return self._ConfigUtil:GetByTableKey(TableKey.ChapterDownloadConfig)
end

---@return XTableChapterDownloadConfig|nil
function XSubPackageModel:GetChapterDownloadConfig(functionType)
    self:_InitChapterDownloadConfig()
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.ChapterDownloadConfig, functionType, true)
end

---@return XTableChapterDownloadDetailControl|nil
function XSubPackageModel:GetChapterDownloadDetailControl(functionType, chapterConfigId)
    if not XTool.IsNumberValid(functionType) or not XTool.IsNumberValid(chapterConfigId) or chapterConfigId >= 10000 then
        return nil
    end
    self:_InitChapterDownloadConfig()
    local key = GetChapterDownloadKey(functionType, chapterConfigId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.ChapterDownloadDetailControl, key, true)
end

---@return number|nil
function XSubPackageModel:GetChapterDownloadResId(functionType, chapterConfigId)
    if not XTool.IsNumberValid(functionType) or not XTool.IsNumberValid(chapterConfigId) or chapterConfigId >= 10000 then
        return nil
    end
    self:_InitChapterDownloadConfig()
    return self._ChapterDownloadResIdMap[GetChapterDownloadKey(functionType, chapterConfigId)]
end

--endregion

--region 涂装分包配置

--- 获取涂装下载配置
---@param fashionId number 涂装Id
---@return XTableFashionDownloadConfig|nil
function XSubPackageModel:GetFashionDownloadConfig(fashionId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.FashionDownloadConfig, fashionId, true)
end

--- 获取涂装下载人工控制，未配置时返回nil。
---@return XTableFashionDownloadDetailControl|nil
function XSubPackageModel:GetFashionDownloadDetailControl(fashionId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.FashionDownloadDetailControl, fashionId, true)
end

--- 获取所有涂装下载配置
---@return table<number, XTableFashionDownloadConfig>
function XSubPackageModel:GetAllFashionDownloadConfigs()
    return self._ConfigUtil:GetByTableKey(TableKey.FashionDownloadConfig)
end

--endregion

--region 玩法涂装关联配置

--- 获取玩法涂装关联配置
---@param functionId number 玩法/功能Id
---@return XTableFunctionIdFashionRelative|nil
function XSubPackageModel:GetFunctionIdFashionRelativeConfig(functionId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.FunctionIdFashionRelative, functionId, true)
end

--endregion

--region 下载预览控制配置

--- 获取下载预览控制配置
---@param id number 配置Id
---@return XTableUiDownloadPreviewControl|nil
function XSubPackageModel:GetDownloadPreviewControlConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.UiDownloadPreviewControl, id)
end

--- 获取所有下载预览控制配置
---@return table<number, XTableUiDownloadPreviewControl>
function XSubPackageModel:GetAllDownloadPreviewControlConfigs()
    return self._ConfigUtil:GetByTableKey(TableKey.UiDownloadPreviewControl)
end

--- 根据ResType获取下载预览控制配置
---@param resType number 资源类型枚举
---@return number|nil controlId
---@return XTableUiDownloadPreviewControl|nil config
function XSubPackageModel:GetControlConfigByResType(resType)
    local configs = self:GetAllDownloadPreviewControlConfigs()
    for id, config in pairs(configs) do
        if config.ResType == resType then
            return id, config
        end
    end
    return nil, nil
end

--- 获取Sub模式（ResType为空或0）的配表行，按Order升序排列
--- 约定：返回列表中第1个为强Sub选项，第2个为弱Sub选项
---@return table[] {Id=number, Config=XTableUiDownloadPreviewControl}
function XSubPackageModel:GetSortedSubModeConfigs()
    local configs = self:GetAllDownloadPreviewControlConfigs()
    local result = {}
    for id, config in pairs(configs) do
        if not XTool.IsNumberValid(config.ResType) or config.ResType == 0 then
            table.insert(result, {Id = id, Config = config})
        end
    end
    table.sort(result, function(a, b)
        return (a.Config.Order or 0) < (b.Config.Order or 0)
    end)
    return result
end

--endregion

return XSubPackageModel