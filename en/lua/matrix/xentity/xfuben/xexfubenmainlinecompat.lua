-- 统一旧主线、旧浮点纪实、MainLine2 与 MainLineBW 的入口访问方式。
-- 本兼容层依赖四套配置的 MainId 互不重复，并按固定顺序识别归属，避免外部调用方了解各模块的内部结构。
---@class XExFubenMainLineCompat
local XExFubenMainLineCompat = {}

-- OrderId 相同时继续按 Id 排序，避免不同模块返回顺序不稳定导致入口顺序变化。
local function SortByOrderIdAndId(a, b)
    if a.OrderId == b.OrderId then
        return a.Id < b.Id
    end
    return a.OrderId < b.OrderId
end

---获取旧浮点纪实在指定难度下的实际子章节 Id。
---旧浮点纪实的 ShortStoryChapter.Id 在统一入口层承担 mainId 语义，ChapterId 才是旧 Manager 使用的子章节 Id。
---@param config XTableShortStory
---@param mainId number
---@param difficulty number
---@return number|nil chapterId
local function GetLegacyShortStoryChapterId(config, mainId, difficulty)
    local chapterId = config.ChapterId[difficulty]
    if not XTool.IsNumberValid(chapterId) then
        local errorMessage = string.format("旧浮点纪实未配置指定难度的子章节，MainId=%s, Difficulty=%s", mainId, difficulty)
        XLog.Error(errorMessage)
        return nil
    end
    return chapterId
end

---获取关卡所属的主章节Id，支持旧主线、MainLine2和MainLineBW。
---@param stageId number 关卡Id
---@return number mainId 未找到对应主章节或关卡类型不支持时返回0
function XExFubenMainLineCompat.GetStageMainId(stageId)
    -- 与书签入口保持一致，优先识别MainLineBW；直接取值，避免IsStageExit后重复查询。
    local mainId = XMVCA.XMainLineBW:GetStageMainId(stageId)
    if mainId ~= 0 then
        return mainId
    end

    local stageType = XMVCA.XFuben:GetStageType(stageId)
    if stageType == XEnumConst.FuBen.StageType.Mainline2 then
        mainId = XMVCA.XMainLine2:GetStageMainId(stageId)
    elseif stageType == XEnumConst.FuBen.StageType.Mainline then
        mainId = XFubenMainLineConfigs.GetStageMainId(stageId)
    else
        return 0
    end

    -- 已识别为支持的主线类型，缺少章节归属时明确暴露配置问题。
    if not XTool.IsNumberValidEx(mainId) then
        local errorMessage = string.format("主线兼容层未找到关卡对应的主章节，StageId=%s", tostring(stageId))
        XLog.Error(errorMessage)
        return 0
    end

    return mainId
end

---获取统一主线入口对应的章节 ViewModel。
---@param mainId number
---@param difficulty number|nil
---@param legacyIndex number|nil 仅旧主线 ViewModel 需要的历史索引
---@return XChapterViewModel|nil viewModel
function XExFubenMainLineCompat.GetChapterViewModel(mainId, difficulty, legacyIndex)
    difficulty = difficulty or XDataCenter.FubenManager.DifficultNormal

    -- 路由顺序固定为旧主线、旧浮点纪实、MainLine2、MainLineBW，与历史入口的识别优先级保持一致。
    local legacyMainConfig = XDataCenter.FubenMainLineManager.GetChapterMainTemplate(mainId)
    if legacyMainConfig then
        -- 必须调用旧 Manager 的原始接口，不能回调已接入本兼容层的扩展接口，否则会形成递归。
        local viewModel = XDataCenter.FubenMainLineManager:GetChapterViewModel(mainId, difficulty, legacyIndex)
        if not viewModel then
            local errorMessage = string.format("旧主线无法创建章节 ViewModel，MainId=%s, Difficulty=%s", mainId, difficulty)
            XLog.Error(errorMessage)
        end
        return viewModel
    end

    local legacyShortStoryConfigs = XFubenShortStoryChapterConfigs.GetShortStoryChapterCfg()
    local legacyShortStoryConfig = legacyShortStoryConfigs[mainId]
    if legacyShortStoryConfig then
        local chapterId = GetLegacyShortStoryChapterId(legacyShortStoryConfig, mainId, difficulty)
        if not chapterId then
            return nil
        end

        -- 旧浮点纪实 Manager 仍以实际子章节 Id 查询 ViewModel，并同样使用未经过兼容层的原始接口。
        local viewModel = XDataCenter.ShortStoryChapterManager:GetChapterViewModel(chapterId, difficulty)
        if not viewModel then
            local errorMessage = string.format("旧浮点纪实无法创建章节 ViewModel，MainId=%s, ChapterId=%s, Difficulty=%s", mainId, chapterId, difficulty)
            XLog.Error(errorMessage)
        end
        return viewModel
    end

    local isMainLine2 = XMVCA.XMainLine2:IsMainExit(mainId)
    if isMainLine2 then
        local viewModel = XMVCA.XMainLine2:GetMain(mainId)
        if not viewModel then
            local errorMessage = string.format("MainLine2 无法创建章节 ViewModel，MainId=%s", mainId)
            XLog.Error(errorMessage)
        end
        return viewModel
    end

    local isMainLineBW = XMVCA.XMainLineBW:IsMainExit(mainId)
    if isMainLineBW then
        local viewModel = XMVCA.XMainLineBW:GetMain(mainId)
        if not viewModel then
            local errorMessage = string.format("MainLineBW 无法创建章节 ViewModel，MainId=%s", mainId)
            XLog.Error(errorMessage)
        end
        return viewModel
    end

    local errorMessage = string.format("主线族兼容层未找到对应章节，MainId=%s", mainId)
    XLog.Error(errorMessage)
    return nil
end

---根据关卡Id打开对应主线章节，保留所属模块的子章节和关卡定位行为。
---@param stageId number 关卡Id
---@return boolean handled 是否已分发给三个主线模块之一，不表示界面打开成功
function XExFubenMainLineCompat.OpenChapterByStageId(stageId)
    if XMVCA.XMainLineBW:IsStageExit(stageId) then
        XMVCA.XMainLineBW:OpenChapterUiByStageId(stageId)
        return true
    end

    local stageType = XMVCA.XFuben:GetStageType(stageId)
    if stageType == XEnumConst.FuBen.StageType.Mainline then
        XDataCenter.FubenMainLineManager.OpenMainLineChapterOrStage(stageId)
    elseif stageType == XEnumConst.FuBen.StageType.Mainline2 then
        XMVCA.XMainLine2:OpenChapterUiByStageId(stageId)
    else
        return false
    end

    return true
end

---打开统一主线入口对应的章节界面。
---@param mainId number
---@param difficulty number|nil
function XExFubenMainLineCompat.OpenChapter(mainId, difficulty)
    difficulty = difficulty or XDataCenter.FubenManager.DifficultNormal

    -- 旧系统的打开接口依赖章节 ViewModel，因此先通过兼容层完成 MainId 到 ViewModel 的转换。
    local legacyMainConfig = XDataCenter.FubenMainLineManager.GetChapterMainTemplate(mainId)
    if legacyMainConfig then
        local viewModel = XExFubenMainLineCompat.GetChapterViewModel(mainId, difficulty)
        if viewModel then
            XDataCenter.FubenMainLineManager:ExOpenChapterUi(viewModel, difficulty)
        end
        return
    end

    local legacyShortStoryConfigs = XFubenShortStoryChapterConfigs.GetShortStoryChapterCfg()
    local legacyShortStoryConfig = legacyShortStoryConfigs[mainId]
    if legacyShortStoryConfig then
        local viewModel = XExFubenMainLineCompat.GetChapterViewModel(mainId, difficulty)
        if viewModel then
            XDataCenter.ShortStoryChapterManager:ExOpenChapterUi(viewModel)
        end
        return
    end

    -- MainLine2 与 MainLineBW 已各自封装章节打开流程，直接交还所属模块处理，不在兼容层复制内部逻辑。
    local isMainLine2 = XMVCA.XMainLine2:IsMainExit(mainId)
    if isMainLine2 then
        XMVCA.XMainLine2:OpenChapterUi(mainId)
        return
    end

    local isMainLineBW = XMVCA.XMainLineBW:IsMainExit(mainId)
    if isMainLineBW then
        XMVCA.XMainLineBW:OpenChapterUi(mainId)
        return
    end

    local errorMessage = string.format("主线族兼容层无法打开未知章节，MainId=%s", mainId)
    XLog.Error(errorMessage)
end

--- 获取旧主线列表在指定难度下的入口章节Id。
--- 旧主线和 MainLine2 按难度匹配；MainLineBW 仅在普通入口返回首个章节。
---@param mainId number
---@param difficulty number 旧主线列表的筛选难度，不代表 MainLineBW 内部章节选项
---@return number|nil chapterId
function XExFubenMainLineCompat.GetMainLineSubChapterId(mainId, difficulty)
    -- 此接口只服务主线入口的难度过滤；浮点纪实有独立列表流程，不应在这里混入其子章节转换规则。
    local legacyMainConfig = XDataCenter.FubenMainLineManager.GetChapterMainTemplate(mainId)
    if legacyMainConfig then
        return XDataCenter.FubenMainLineManager.GetChapterIdByChapterMain(mainId, difficulty)
    end

    local isMainLine2 = XMVCA.XMainLine2:IsMainExit(mainId)
    if isMainLine2 then
        return XMVCA.XMainLine2:GetChapterId(mainId, difficulty)
    end

    local isMainLineBW = XMVCA.XMainLineBW:IsMainExit(mainId)
    if isMainLineBW then
        -- MainLineBW 统一挂在普通入口，内部章节选项不映射旧主线难度。
        if difficulty ~= XDataCenter.FubenManager.DifficultNormal then
            return nil
        end
        -- 首个章节作为聚合入口，页面内按 ChapterIds 切换其他章节。
        return XMVCA.XMainLineBW:GetChapterIdByIndex(mainId, 1)
    end

    local errorMessage = string.format("主线族兼容层无法获取未知主线的子章节，MainId=%s", mainId)
    XLog.Error(errorMessage)
    return nil
end

---获取追加到旧主线入口中的 MainLine2 与 MainLineBW 配置。
---@param groupId number
---@return table[] configs
function XExFubenMainLineCompat.GetAdditionalMainLineConfigs(groupId)
    local mainLine2Configs = XMVCA.XMainLine2:GetMainCfgsByStoryTypeGroupId(XEnumConst.MAINLINE2.STORY_TYPE.MAINLINE, groupId)
    local mainlineBigWorldConfigs = XMVCA.XMainLineBW:GetMainCfgsByStoryTypeGroupId(XMVCA.XMainLineBW.EnumConst.STORY_TYPE.MAINLINE, groupId)

    -- 创建新数组承接两个模块的追加配置，避免排序时修改模块内部持有的原始集合。
    local configs = XTool.MergeArray(mainLine2Configs, mainlineBigWorldConfigs)
    table.sort(configs, SortByOrderIdAndId)
    return configs
end

---获取追加到旧浮点纪实入口中的 MainLine2 与 MainLineBW 配置。
---@return table[] configs
function XExFubenMainLineCompat.GetAdditionalShortStoryConfigs()
    local mainLine2Configs = XMVCA.XMainLine2:GetMainCfgsByStoryTypeGroupId(XEnumConst.MAINLINE2.STORY_TYPE.SHORT_STORY, XEnumConst.MAINLINE2.SHORT_STORY_GROUP_ID)
    local mainlineBigWorldConfigs = XMVCA.XMainLineBW:GetMainCfgsByStoryTypeGroupId(XMVCA.XMainLineBW.EnumConst.STORY_TYPE.SHORT_STORY, XMVCA.XMainLineBW.EnumConst.SHORT_STORY_GROUP_ID)

    -- 旧浮点纪实配置由原 Manager 提供，此处只创建并返回新体系的追加配置数组。
    local configs = XTool.MergeArray(mainLine2Configs, mainlineBigWorldConfigs)
    table.sort(configs, SortByOrderIdAndId)
    return configs
end

return XExFubenMainLineCompat
