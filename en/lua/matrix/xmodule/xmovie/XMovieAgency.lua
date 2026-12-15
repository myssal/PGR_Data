---@class XMovieBookmarkStageInfo
---@field StageId number 原始关卡Id，用于章节和关卡定位
---@field MainId number 所属模块的主章节Id
---@field StageType number XEnumConst.FuBen.StageType，标识所属模块
---@field FunctionType number XFunctionManager.FunctionName，供分包检查使用
---@field ChapterId number|nil 旧浮点纪实、外篇解析时取得的子章节Id

---@class XMovieBookmarkStageHandler
---@field GetMainId? fun(stageId: number): number|nil, number|nil 查询主章节和可选子章节Id；BW在入口优先查询
---@field FunctionType number|nil 固定分包类型
---@field RequireChapterId? boolean 旧浮点纪实、外篇需要有效的子章节Id
---@field GetFunctionType? fun(mainId: number): number|nil 仅MainLine2使用的动态分包类型查询
---@field OpenChapter fun(stageId: number) 调用所属模块的原始章节打开入口
---@field GetName fun(stageInfo: XMovieBookmarkStageInfo): string 生成原格式的书签名称

local XLuaUiDramaNavigator = require("XCommon/XLuaUiDramaNavigator")

---@class XMovieAgency : XAgency
---@field _Model XMovieModel
---@field _BookmarkStageHandlers table<number, XMovieBookmarkStageHandler> 书签支持模块的统一路由

local XMovieAgency = XClass(XAgency, "XMovieAgency")

---初始化模块枚举及书签支持模块的统一路由。
function XMovieAgency:OnInit()
    self.EnumConst = require("XModule/XMovie/XMovieEnumConst")
    self:_InitBookmarkStageHandlers()
end

function XMovieAgency:InitRpc()
    -- 注册服务器事件
end

function XMovieAgency:InitEvent()
    --实现跨Agency事件注册
    --self:AddAgencyEvent()

    self.RequestName = {
        AddStageBookmarkRequest = "AddStageBookmarkRequest",                    -- 添加关卡书签
        GetStageBookmarkRequest = "GetStageBookmarkRequest",                    -- 获取关卡书签
        DeleteStageBookmarkRequest = "DeleteStageBookmarkRequest",              -- 删除关卡书签
    }
end

--region 配置表
-- 获取ClientConfig表配置
function XMovieAgency:GetClientConfig(key, index)
    return self._Model:GetClientConfig(key, index)
end

-- 获取ClientConfig表配置所有参数
function XMovieAgency:GetClientConfigParams(key)
    return self._Model:GetClientConfigParams(key)
end
--endregion

--region rpc
-- 请求剧情选项记录
function XMovieAgency:RequestMovieOptions(movieId)
    if not XLoginManager.IsLogin() then
        return
    end

    local isCfgExit = self._Model:IsRecordOptionsConfigExit(movieId)
    if not isCfgExit then
        return
    end

    local req = { MovieId = movieId }
    XNetwork.CallWithAutoHandleErrorCode("QueryMovieOptionsRequest", req, function(res)
        self._Model:UpdateMovieOptions(movieId, res.MovieList)
    end)
end

-- 请求记录剧情选项
function XMovieAgency:RequestRecordOption(movieId, actionId, optionIndex)
    local isNeed = self._Model:IsOptionNeedRecord(movieId, actionId, optionIndex)
    if not isNeed then
        return
    end

    local optionId = self._Model:PackOptionId(actionId, optionIndex)
    local req = { MovieId = movieId, OptionId = optionId }
    XNetwork.CallWithAutoHandleErrorCode("UpdateMovieOptionsRequest", req, function(res)
        self._Model:AddMovieOption(movieId, optionId)
    end)
end

-- 是否选择过选项
function XMovieAgency:IsOptionPassed(movieId, actionId, optionIndex)
    return self._Model:IsOptionPassed(movieId, actionId, optionIndex)
end

-- 请求添加关卡书签
function XMovieAgency:RequestAddStageBookmark(cb)
    local stageId = XDataCenter.MovieManager.GetStageId()
    local movieId = XDataCenter.MovieManager.GetCurPlayingMovieId()
    local actionId = XDataCenter.MovieManager.GetCurPlayingActionId()
    if not XTool.IsNumberValidEx(stageId) or string.IsNilOrEmpty(movieId) or not XTool.IsNumberValidEx(actionId) then
        return
    end
    
    local bookmarkData = self._Model:GetBookmarkData()
    if bookmarkData and bookmarkData.StageId == stageId and bookmarkData.MovieId == movieId and bookmarkData.ActionId == actionId then
        if cb then cb() end
        return
    end

    local isCover = bookmarkData ~= nil
    local optionDic = XDataCenter.MovieManager.GetSelectionDataDic()
    XMessagePack.MarkAsTable(optionDic)
    local req = { StageId = stageId, MovieId = movieId, ActionId = actionId, OptionInfos = optionDic }
    XNetwork.CallWithAutoHandleErrorCode(self.RequestName.AddStageBookmarkRequest, req, function(res)
        self._Model:SetBookmarkData(req)
        if cb then cb() end

        -- 埋点
        local dict = {}
        dict["stage_id"] = stageId
        dict["movie_id"] = movieId
        dict["is_cover"] = isCover and 1 or 0
        local content = self._Model:GetClientConfig("BookmarkSuccessTips")
        XLuaUiManager.Open("UiLeftTip", content)
        CS.XRecord.Record(dict, "200020", "StoryBookmarkSave")
    end)
end

-- 请求获取关卡书签
function XMovieAgency:RequestGetStageBookmark(cb)
    local bookmarkData, isRequest = self._Model:GetBookmarkData()
    if bookmarkData or isRequest then
        if cb then cb(bookmarkData) end
        return
    end
    
    local req = {}
    XNetwork.CallWithAutoHandleErrorCode(self.RequestName.GetStageBookmarkRequest, req, function(res)
        self._Model:SetBookmarkData(res.StageBookmarkData, true)
        if cb then cb(res.StageBookmarkData) end
    end)
end

-- 请求删除关卡书签
function XMovieAgency:RequestDeleteStageBookmark()
    XNetwork.CallWithAutoHandleErrorCode(self.RequestName.DeleteStageBookmarkRequest, nil, nil)
    self._Model:SetBookmarkData()
end
--endregion

--region 参数转换
-- 参数转数字
function XMovieAgency:ParamToNumber(param)
    if param and param ~= "" then
        return tonumber(param)
    else
        return 0
    end
end

-- 切割参数
function XMovieAgency:SplitParam(param, splitStr, isNumber)
    if not param or param == "" then
        return {}
    end
    
    local result = string.Split(param, splitStr)
    if isNumber then
        local cnt = #result
        for i = 1, cnt do
            result[i] = tonumber(result[i])
        end
    end
    return result
end

-- 解析运动曲线参数：空 → nil；1..4 → 对应类型号；非法值报错并返回 nil
function XMovieAgency:ParamToCurveType(param)
    if string.IsNilOrEmpty(param) then
        return nil
    end
    local n = tonumber(param)
    local T = XMovieConfigs.MOVIE_CURVE_TYPE
    if n == T.OUT_QUAD or n == T.IN_QUAD or n == T.OUT_CUBIC or n == T.IN_CUBIC then
        return n
    end
    XLog.Error("XMovieAgency:ParamToCurveType invalid value: " .. tostring(param))
    return nil
end

-- Lua 自定义 Tween 用：返回 t -> easedT 的函数（nil 表示线性）
function XMovieAgency:GetCurveEvaluator(curveType)
    local T = XMovieConfigs.MOVIE_CURVE_TYPE
    if curveType == T.OUT_QUAD then
        return function(t) return 1 - (1 - t) * (1 - t) end
    elseif curveType == T.IN_QUAD then
        return function(t) return t * t end
    elseif curveType == T.OUT_CUBIC then
        return function(t) local k = 1 - t; return 1 - k * k * k end
    elseif curveType == T.IN_CUBIC then
        return function(t) return t * t * t end
    end
    return nil
end

-- DOTween 用：返回 CS.DG.Tweening.Ease 枚举（nil 表示不设置 ease，保持线性）
function XMovieAgency:GetDOTweenEase(curveType)
    local T = XMovieConfigs.MOVIE_CURVE_TYPE
    local Ease = CS.DG.Tweening.Ease
    if curveType == T.OUT_QUAD then
        return Ease.OutQuad
    elseif curveType == T.IN_QUAD then
        return Ease.InQuad
    elseif curveType == T.OUT_CUBIC then
        return Ease.OutCubic
    elseif curveType == T.IN_CUBIC then
        return Ease.InCubic
    end
    return nil
end

-- 格式化剧情文本
function XMovieAgency:FormatContent(content)
    if not content or content == "" then
        return ""
    end
    -- 替换玩家名称
    content = XDataCenter.MovieManager.ReplacePlayerName(content)
    -- 提取指挥官性别文本
    content = self:ExtractGenderContent(content)
    -- 替换十进制特殊符号
    content = self:ReplaceDecimalismCodeToStr(content)
    -- 字符串换行符可用化
    content = XUiHelper.ConvertLineBreakSymbol(content)

    return content
end

-- 提取指挥官性别对应文本
function XMovieAgency:ExtractGenderContent(content, specGender)
    local gender = nil
    if specGender and specGender > 0 then
        gender = specGender
    else
        gender = XPlayer.GetShowGender()
    end
    
    if gender == XEnumConst.PLAYER.GENDER_TYPE.MAN then
        content = string.gsub(content, "<[WT]>.-</[WT]>", "")  -- 同时匹配<W>和<T>
        content = string.gsub(content, "</?M>", "")  -- 匹配<M>和</M>
        return content
    elseif gender == XEnumConst.PLAYER.GENDER_TYPE.WOMAN then
        content = string.gsub(content, "<[MT]>.-</[MT]>", "")  -- 同时匹配<M>和<T>
        content = string.gsub(content, "</?W>", "")  -- 匹配<W>和</W>
        return content
    elseif gender == XEnumConst.PLAYER.GENDER_TYPE.SECRECY then
        local isManOrWoman = string.gmatch(content, "<T>.-</T>")
        if not isManOrWoman() then
            content = string.gsub(content, '<W>.-</W>', "")
            content = string.gsub(content, "</?M>", "")  -- 匹配<M>和</M>
        else
            content = string.gsub(content, "<[MW]>.-</[MW]>", "")  -- 同时匹配<M>和<W>
            content = string.gsub(content, "</?T>", "")  -- 匹配<T>和</T>
        end
    end
    return content
end


-- 将十进制编码转换成字符串
-- 配置表string和List<string>里的文本只要有英文逗号，加载出来的文本会自动增加英文的双引号
-- 配置示例：配置{226|153|170}，运行时转{226,153,170}
function XMovieAgency:ReplaceDecimalismCodeToStr(content)
    local replaceDic = {}
    for matchStr in string.gmatch(content, "{.-}") do
        if not replaceDic[matchStr] then
            local bytesStr = string.gsub(matchStr, "|", ",")
            local bytes = load("return " .. bytesStr)()
            local str = self:BytesToStr(bytes)
            content = string.gsub(content, matchStr, str)
            replaceDic[matchStr] = true
        end
    end
    return content
end

-- 十进制数组转字符串
function XMovieAgency:BytesToStr(bytes)
    local str = ""
    for i, v in ipairs(bytes) do
        str = str .. string.char(v)
    end
    return str
end
--endregion

--region 播放剧情、跳转Bookmark

-- 通过GM指令播放剧情
-- c#调用 XDebuggerStoryList.cs
function XMovieAgency.PlayMovieByDebugger(movieId, actionIdStr, optionStr)
    if string.IsNilOrEmpty(movieId) then
        XUiManager.TipError("请先输入MovieId!")
        return
    end
    
    local actionId
    if not string.IsNilOrEmpty(actionIdStr) then
        actionId = tonumber(actionIdStr)
        if not actionId then
            XUiManager.TipError("请检查开始的ActionId，请输入一个整数！")
            return
        end
    end

    local optionDic = {}
    if not string.IsNilOrEmpty(actionIdStr) then
        local result = {}
        -- 使用 gmatch 匹配非逗号、非分号的连续字符
        for word in string.gmatch(optionStr, "[^,;]+") do
            table.insert(result, word)
        end

        for i = 1, #result, 2 do
            local aId = tonumber(result[i])
            local selIndex = tonumber(result[i + 1])
            optionDic[aId] = selIndex
        end
    end
    XDataCenter.MovieManager.PlayMovie(movieId, nil, nil, nil, nil, actionId, optionDic)
end

-- 获取书签数据
function XMovieAgency:GetBookmarkData()
    return self._Model:GetBookmarkData()
end

---统一维护书签目标解析、章节打开和名称生成，避免支持范围分别扩展。
function XMovieAgency:_InitBookmarkStageHandlers()
    self._BookmarkStageHandlers = {
        [XEnumConst.FuBen.StageType.MainLineBW] = {
            FunctionType = XFunctionManager.FunctionName.MainLine,
            OpenChapter = function(stageId)
                XMVCA.XMainLineBW:OpenChapterUiByStageId(stageId)
            end,
            GetName = function(stageInfo)
                return XMVCA.XMainLineBW:GetMovieBookmarkName(stageInfo.StageId)
            end,
        },
        [XEnumConst.FuBen.StageType.Mainline] = {
            GetMainId = function(stageId)
                return XFubenMainLineConfigs.GetStageMainId(stageId)
            end,
            FunctionType = XFunctionManager.FunctionName.MainLine,
            OpenChapter = function(stageId)
                XDataCenter.FubenMainLineManager.OpenMainLineChapterOrStage(stageId)
            end,
            GetName = function(stageInfo)
                local stageConfig = XMVCA.XFuben:GetStageCfg(stageInfo.StageId)
                local chapterOrderId = XDataCenter.FubenMainLineManager.GetChapterOrderIdByStageId(stageInfo.StageId)
                return string.format("%s %s-%s", stageConfig.Name, chapterOrderId, stageConfig.OrderId)
            end,
        },
        [XEnumConst.FuBen.StageType.Mainline2] = {
            GetMainId = function(stageId)
                return XMVCA.XMainLine2:GetStageMainId(stageId)
            end,
            GetFunctionType = function(mainId)
                local main = XMVCA.XMainLine2:GetMain(mainId)
                if main then
                    return main:GetSubPackageFunctionType()
                end
            end,
            OpenChapter = function(stageId)
                XMVCA.XMainLine2:OpenChapterUiByStageId(stageId)
            end,
            GetName = function(stageInfo)
                local stageConfig = XMVCA.XFuben:GetStageCfg(stageInfo.StageId)
                local title = XMVCA.XMainLine2:GetMainTitle(stageInfo.MainId)
                local specialOrder = XMVCA.XMainLine2:GetStageSpecialorder(stageInfo.StageId)
                return string.format("%s%s %s-%s", specialOrder or "", stageConfig.Name, title, stageConfig.OrderId)
            end,
        },
        [XEnumConst.FuBen.StageType.ShortStory] = {
            GetMainId = function(stageId)
                return XFubenShortStoryChapterConfigs.GetStageMainId(stageId)
            end,
            FunctionType = XFunctionManager.FunctionName.ShortStory,
            RequireChapterId = true,
            OpenChapter = function(stageId)
                XDataCenter.ShortStoryChapterManager:ExOpenChapterUiByStageId(stageId)
            end,
            GetName = function(stageInfo)
                local stageConfig = XMVCA.XFuben:GetStageCfg(stageInfo.StageId)
                local title = XFubenShortStoryChapterConfigs.GetStageTitleByChapterId(stageInfo.ChapterId)
                return string.format("%s %s-%s", stageConfig.Name, title, stageConfig.OrderId)
            end,
        },
        [XEnumConst.FuBen.StageType.ExtraChapter] = {
            GetMainId = function(stageId)
                return XFubenExtraChapterConfigs.GetStageMainId(stageId)
            end,
            FunctionType = XFunctionManager.FunctionName.ExtralChapter,
            RequireChapterId = true,
            OpenChapter = function(stageId)
                XDataCenter.ExtraChapterManager:ExOpenChapterUiByStageId(stageId)
            end,
            GetName = function(stageInfo)
                local stageConfig = XMVCA.XFuben:GetStageCfg(stageInfo.StageId)
                local title = XDataCenter.ExtraChapterManager.GetChapterDetailsStageTitle(stageInfo.ChapterId)
                return string.format("%s %s-%s", stageConfig.Name, title, stageConfig.OrderId)
            end,
        },
    }
end

---解析书签支持模块的目标信息，仅查询配置，不消费书签或触发界面、下载。
---@param stageId number 关卡Id
---@return XMovieBookmarkStageInfo|nil stageInfo 不支持的模块或缺少有效章节归属时返回nil
function XMovieAgency:GetBookmarkStageInfo(stageId)
    if not XTool.IsNumberValidEx(stageId) then
        return nil
    end

    -- MainLineBW优先识别，与原书签入口一致；直接取MainId，避免重复查询。
    local mainId = XMVCA.XMainLineBW:GetStageMainId(stageId)
    local stageType = XEnumConst.FuBen.StageType.MainLineBW
    if not XTool.IsNumberValidEx(mainId) then
        stageType = XMVCA.XFuben:GetStageType(stageId)
    end

    local handler = self._BookmarkStageHandlers[stageType]
    if not handler then
        return nil
    end

    local chapterId
    if handler.GetMainId then
        mainId, chapterId = handler.GetMainId(stageId)
    end
    if not XTool.IsNumberValidEx(mainId) then
        local errorMessage = string.format("书签关卡缺少主章节归属，StageId=%s, StageType=%s", tostring(stageId), tostring(stageType))
        XLog.Error(errorMessage)
        return nil
    end
    if handler.RequireChapterId and not XTool.IsNumberValidEx(chapterId) then
        local errorMessage = string.format("书签关卡缺少子章节归属，StageId=%s, MainId=%s", tostring(stageId), tostring(mainId))
        XLog.Error(errorMessage)
        return nil
    end

    local functionType = handler.FunctionType
    if handler.GetFunctionType then
        functionType = handler.GetFunctionType(mainId)
    end
    if not XTool.IsNumberValidEx(functionType) then
        local errorMessage = string.format("书签关卡缺少分包功能类型，StageId=%s, MainId=%s", tostring(stageId), tostring(mainId))
        XLog.Error(errorMessage)
        return nil
    end

    return {
        StageId = stageId,
        MainId = mainId,
        StageType = stageType,
        FunctionType = functionType,
        ChapterId = chapterId,
    }
end

---打开已解析书签目标的章节，保留各模块原始StageId定位和打开条件。
---@param stageInfo XMovieBookmarkStageInfo GetBookmarkStageInfo返回的有效目标信息
function XMovieAgency:OpenBookmarkChapter(stageInfo)
    local handler = self._BookmarkStageHandlers[stageInfo.StageType]
    handler.OpenChapter(stageInfo.StageId)
end

---通过统一目标信息生成原格式书签名称。
---@return string name 没有书签或缺少有效目标信息时返回空字符串
function XMovieAgency:GetBookmarkName()
    local bookmarkData = self:GetBookmarkData()
    if not bookmarkData then return "" end

    local stageInfo = self:GetBookmarkStageInfo(bookmarkData.StageId)
    if not stageInfo then return "" end

    local handler = self._BookmarkStageHandlers[stageInfo.StageType]
    return handler.GetName(stageInfo)
end

---播放书签剧情，前置分包策略检查放行后才消费书签并打开章节。
function XMovieAgency:PlayBookmarkMovie()
    local bookmarkData = self:GetBookmarkData()
    if not bookmarkData then return end

    local stageInfo = self:GetBookmarkStageInfo(bookmarkData.StageId)
    if not stageInfo then return end

    local canEnter = XMVCA.XSubPackage:CheckSubpackage(stageInfo.FunctionType, stageInfo.MainId)
    if not canEnter then return end

    self:RequestDeleteStageBookmark()
    self:OpenBookmarkChapter(stageInfo)

    local stageId = stageInfo.StageId
    if stageInfo.StageType == XEnumConst.FuBen.StageType.MainLineBW then
        local storyId = bookmarkData.MovieId
        XLuaUiDramaNavigator.Open(storyId, function()
            XMVCA.XMainLineBW:OnMovieBookmarkEnd(stageId, storyId)
        end, bookmarkData.ActionId or 0, stageId, bookmarkData.OptionInfos)
        return
    end

    XDataCenter.MovieManager.PlayMovie(bookmarkData.MovieId, function()
        self:OnBookmarkMovieEnd(bookmarkData)
    end, nil, nil, nil, bookmarkData.ActionId, bookmarkData.OptionInfos, stageId)
end

-- 书签剧情播放结束回调
function XMovieAgency:OnBookmarkMovieEnd(bookmarkData)
    local stageId = bookmarkData.StageId
    if not XTool.IsNumberValidEx(stageId) then return end

    local movieId = bookmarkData.MovieId
    local isMainLineBWStage = XMVCA.XMainLineBW:IsStageExit(stageId)
    local isBeginStory
    if isMainLineBWStage then
        isBeginStory = XMVCA.XMainLineBW:IsStageBeginStory(stageId, movieId)
    else
        isBeginStory = XMVCA.XFuben:IsStageBeginStory(stageId, movieId)
    end
    if not isBeginStory then return end

    if isMainLineBWStage then
        XMVCA.XMainLineBW:OnMovieBookmarkEnd(stageId, movieId)
        return
    end

    -- 新主线纯剧情关卡，不需要进战斗
    if XMVCA.XMainLine2:IsStageExit(stageId) then
        local detailType = XMVCA.XMainLine2:GetStageDetailType(stageId)
        if detailType == XEnumConst.MAINLINE2.STAGE_DETAIL_TYPE.MOVIE then
            return
        end
    end
    -- 旧主线纯剧情关卡，不需要进战斗
    local stageCfg = XMVCA.XFuben:GetStageCfg(stageId)
    if stageCfg.StageType == XFubenConfigs.STAGETYPE_STORY or stageCfg.StageType == XFubenConfigs.STAGETYPE_STORYEGG then
        return
    end
    
    -- 速通关卡战斗
    local isSpeedrun = XMVCA.XPlotExhibition:GetIsSpeedrun(stageId)
    if isSpeedrun then
        local stageConfig = XDataCenter.FubenManager.GetStageCfg(stageId)
        local team = XDataCenter.TeamManager.GetXTeamSpeedrun(stageId)
        XMVCA.XFuben:EnterFight(stageConfig, team:GetId(), nil, nil, nil, nil, true)
        return
    end
    
    -- 主线关卡战斗
    local team
    local stageConfig = XMVCA.XFuben:GetStageCfg(stageId)
    local robots = stageConfig.RobotId
    if #robots > 0 then
        team = XDataCenter.TeamManager.GetXTeamByStageId(stageId)
        team:UpdateEntityIds(XTool.Clone(robots))
    else
        team = XDataCenter.TeamManager.GetMainLineTeam()
    end
    XMVCA.XFuben:EnterFightByStageId(stageId, team:GetId(), nil, nil, nil, nil, true)
end

--endregion


-- 检查需要设置性别
function XMovieAgency:CheckTipsSetGender(movieId)
    -- 已设置性别
    if XPlayer.Gender and  XPlayer.Gender ~= 0 then return false end

    --local movieCfg = XMovieConfigs.GetMovieCfg(movieId)
    XLuaUiManager.Open("UiPlayer")
    XLuaUiManager.Open('UiPlayerPopupSetGender')
    return true
end

-- 获取第三性别开关配置
function XMovieAgency:GetOpenMovieThirdGender()
   return self._Model:IsOpenMovieThirdGender()
end

function XMovieAgency:GetOpenMovieSkipThirdGender()
    return self._Model:IsOpenMovieSkipThirdGender()
end

return XMovieAgency
