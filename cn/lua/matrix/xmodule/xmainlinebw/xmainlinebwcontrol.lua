---X3C返回的UIBuffIcon配置，不创建额外的展示数据对象。
---@class XMainLineBWBuffDisplayConfig
---@field Id number UIBuffIcon配置Id
---@field Name string 状态名称
---@field Icon string 图标路径
---@field Priority number 展示优先级
---@field DetailDesc userdata C# IReadOnlyList<string>，通过Count和0起始索引访问

---@class XMainLineBWControl : XControl
---@field _Model XMainLineBWModel
---@field ChapterControl XMainLineBWChapterControl
---@field StageControl XMainLineBWStageControl
---@field MessageControl XMainLineBWMessageControl
---@field UiStageAreaControl XMainLineBWUiStageAreaControl
local XMainLineBWControl = XClass(XControl, "XMainLineBWControl", true)

function XMainLineBWControl:OnInit()
    self.ChapterControl = self:AddSubControl(require("XModule/XMainLineBW/SubControl/XMainLineBWChapterControl"))
    self.StageControl = self:AddSubControl(require("XModule/XMainLineBW/SubControl/XMainLineBWStageControl"))
    self.MessageControl = self:AddSubControl(require("XModule/XMainLineBW/SubControl/XMainLineBWMessageControl"))
    self.UiStageAreaControl = self:AddSubControl(require("XModule/XMainLineBW/SubControl/XMainLineBWUiStageAreaControl"))

    self.EventIds = {
        FOCUS_STAGE = 1, -- 请求当前章节地图滚动聚焦到指定关卡，参数：stageId
    }
end

--- XControl 基类要求子类覆盖 OnRelease，当前没有需要手工释放的资源。
function XMainLineBWControl:OnRelease()
end

---@param key string
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineClientConfig|nil
function XMainLineBWControl:GetClientConfig(key, noTips)
    return self._Model.ConfigModel:GetClientConfig(key, noTips)
end

---@param chapterId number
---@return XUiMainLineBWPanelChapterMap
function XMainLineBWControl:GetChapterMapUiClass(chapterId)
    local enumConst = XMVCA.XMainLineBW.EnumConst
    local classPath = enumConst.CHAPTER_MAP_UI_CLASS_PATH[chapterId] or enumConst.DEFAULT_CHAPTER_MAP_UI_CLASS_PATH
    return require(classPath)
end

--- 按关卡详情类型打开 MainLineBW 剧情、战斗或超难关详情。
---@param stageId number
---@param chapterId number
---@param mainId number
function XMainLineBWControl:OpenStageDetailUi(stageId, chapterId, mainId)
    local stageConfig = self.StageControl:GetStageConfig(stageId)
    local detailType = stageConfig.StageDetailType
    local stageDetailType = XMVCA.XMainLineBW.EnumConst.STAGE_DETAIL_TYPE
    if detailType == stageDetailType.MOVIE or detailType == stageDetailType.CG then
        XLuaUiManager.Open("UiMainLineBWDetailStory", stageId, chapterId, mainId)
    elseif detailType == stageDetailType.FIGHT_CHALLENGE then
        XLuaUiManager.Open("UiMainLineBWDetailBattleChallenge", stageId, chapterId, mainId)
    elseif detailType == stageDetailType.FIGHT_NORMAL
        or detailType == stageDetailType.FIGHT_SPECIAL
        or detailType == stageDetailType.FIGHT_BOSS then
        XLuaUiManager.Open("UiMainLineBWDetailBattle", stageId, chapterId, mainId)
    else
        XLog.Error(string.format("MainLineBW关卡%s不支持详情类型%s", tostring(stageId), tostring(detailType)))
    end
end

---查询当前战斗队伍的技能展示配置，保持接口顺序，缺行由配置读取接口报告。
---@return XTableBigWorldNpcSkillDisplay[]
function XMainLineBWControl:QueryTeamNpcSkillDisplayConfigs()
    local response = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_GET_PLAYER_TEAM_NPC_TEMPLATE_IDS)
    if not response then
        XLog.Error("主线操作说明：查询当前玩家小队失败")
        return table.empty
    end

    local npcIds = response.NpcTemplateIds
    if type(npcIds) ~= "userdata" then
        XLog.Error("主线操作说明：NpcTemplateIds不符合C# List<int>契约")
        return table.empty
    end

    local configs = {}
    for index = 0, npcIds.Count - 1 do
        local npcId = npcIds[index]
        local config = self._Model.ConfigModel:GetNpcSkillDisplayConfig(npcId)
        if config then
            configs[#configs + 1] = config
        end
    end

    return configs
end

---查询当前操作角色的Buff展示配置。
---@return XMainLineBWBuffDisplayConfig[]
function XMainLineBWControl:QueryCurrentPlayerBuffDisplayConfigs()
    return self:_QueryBuffDisplayConfigs(CS.X3CCommand.CMD_GET_CURRENT_PLAYER_NPC_BUFF_TEMPLATE_IDS, "我方")
end

---查询当前锁定敌人的Buff展示配置，未锁定时返回空列表。
---@return XMainLineBWBuffDisplayConfig[]
function XMainLineBWControl:QueryLockTargetBuffDisplayConfigs()
    return self:_QueryBuffDisplayConfigs(CS.X3CCommand.CMD_GET_LOCK_TARGET_NPC_BUFF_TEMPLATE_IDS, "敌方")
end

---BuffId已由战斗端去重；直接查询展示配置，按优先级和配置Id稳定排序。
---@param command number 获取BuffId的X3C命令
---@param targetName string 日志中的目标名称
---@return XMainLineBWBuffDisplayConfig[]
function XMainLineBWControl:_QueryBuffDisplayConfigs(command, targetName)
    local response = XMVCA.X3CProxy:Send(command)
    if not response then
        XLog.Error("主线状态总览：查询BuffId失败", targetName)
        return table.empty
    end

    local buffIds = response.BuffTemplateIds
    if type(buffIds) ~= "userdata" then
        XLog.Error("主线状态总览：BuffTemplateIds不符合C# List<int>契约", targetName)
        return table.empty
    end

    ---@type XMainLineBWBuffDisplayConfig[]
    local configs = {}
    for index = 0, buffIds.Count - 1 do
        local buffId = buffIds[index]
        local config = self:_QueryBuffDisplayConfig(buffId, targetName)
        if config then
            configs[#configs + 1] = config
        end
    end

    table.sort(configs, function(left, right)
        if left.Priority ~= right.Priority then
            return left.Priority > right.Priority
        end
        return left.Id < right.Id
    end)
    return configs
end

---查询单个Buff的展示配置；未获取到配置时提示检查位置，接口异常记录错误。
---@param buffId number 战斗Buff模板Id
---@param targetName string 日志中的目标名称
---@return XMainLineBWBuffDisplayConfig|nil
function XMainLineBWControl:_QueryBuffDisplayConfig(buffId, targetName)
    local request = { BuffTemplateId = buffId }
    local response = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_GET_BUFF_DISPLAY_CONFIG, request)
    if not response then
        XLog.Error("主线状态总览：查询Buff展示配置失败", targetName, buffId)
        return nil
    end

    local hasConfig = response.HasConfig
    ---@type XMainLineBWBuffDisplayConfig|nil
    local config = response.Config
    if hasConfig == false then
        local message = string.format("[MainLineBWState] 未获取到Buff展示配置：对象=%s，BuffId=%s，HasConfig=false\n"
            .. "检查Buff配置：Product/Table/Share/StatusSyncFight/Buff/，对应Buff的ConfigId字段\n"
            .. "检查展示配置：Product/Table/Client/StatusSyncFight/UiNode/UIBuffIcon.tab，Id应对应Buff.ConfigId", targetName, buffId)
        XLog.Warning(message)
        return nil
    end
    if hasConfig ~= true or type(config) ~= "table" then
        XLog.Error("主线状态总览：Buff展示配置返回不符合接口契约", targetName, buffId)
        return nil
    end
    return config
end

return XMainLineBWControl
