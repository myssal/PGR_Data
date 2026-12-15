--- 选关界面特殊交互相关的控制器
---@class XMainLineBWMessageControl : XControl
---@field private _Model XMainLineBWModel
---@field _MainControl XMainLineBWControl
local XMainLineBWMessageControl = XClass(XControl, "XMainLineBWMessageControl", true)

function XMainLineBWMessageControl:OnInit()
    self.EventIds = {
        MessageStateChanged = 1, -- 消息位置阅读状态改变，参数：messagePosId, newState
    }
end

---界面存活期间将模块级阅读状态通知转发给现有消息节点。
function XMainLineBWMessageControl:AddAgencyEvent()
    local agency = XMVCA.XMainLineBW
    agency:AddEventListener(agency.EventIds.MessageStateChanged, self._OnMessageStateChanged, self)
end

---Control 释放仅移除界面监听，不终止 Agency 中的请求。
function XMainLineBWMessageControl:RemoveAgencyEvent()
    local agency = XMVCA.XMainLineBW
    agency:RemoveEventListener(agency.EventIds.MessageStateChanged, self._OnMessageStateChanged, self)
end

---转发已确认的状态递增事件。
---@param id number 消息位置标识
---@param state number 已确认阅读状态
function XMainLineBWMessageControl:_OnMessageStateChanged(id, state)
    if self:GetIsRelease() then
        return
    end
    self:DispatchEvent(self.EventIds.MessageStateChanged, id, state)
end

--- XControl 基类要求子类覆盖 OnRelease，当前没有需要手工释放的资源。
function XMainLineBWMessageControl:OnRelease()
end

---@param chapterId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return number[]
function XMainLineBWMessageControl:GetMessagePositionIdsByChapterId(chapterId, noTips)
    local config = self._Model.ConfigModel:GetMessageGroupConfig(chapterId, noTips)
    return config and config.MessagePositionIds or table.empty
end

---@param contentId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineMessageContents|nil
function XMainLineBWMessageControl:GetMessageContentConfig(contentId, noTips)
    return self._Model.ConfigModel:GetMessageContentConfig(contentId, noTips)
end

---@param positionId number
---@return number
function XMainLineBWMessageControl:GetMessageUiPositionIndex(positionId)
    local config = self._Model.ConfigModel:GetMessagePositionConfig(positionId)
    return config and config.UiPosIndex or 0
end

---@param positionId number
---@return string
function XMainLineBWMessageControl:GetMessageIcon(positionId)
    local positionConfig = self._Model.ConfigModel:GetMessagePositionConfig(positionId)
    if not positionConfig then
        return ""
    end

    local iconConfig = self._MainControl:GetClientConfig("MessageTypeIcon")
    return iconConfig and iconConfig.Params[positionConfig.Type] or ""
end

---@param positionId number
---@return number
function XMainLineBWMessageControl:GetMessageBeginContentId(positionId)
    local config = self._Model.ConfigModel:GetMessagePositionConfig(positionId)
    return config and config.BeginContentId or 0
end

---获取交互点的首条内容；入口引用无效时返回 nil。
---@param positionId number 交互点位置标识
---@return XTableBigWorldMainlineMessageContents|nil
function XMainLineBWMessageControl:GetMessageBeginContentConfig(positionId)
    return self._Model.ConfigModel:GetMessageBeginContentConfig(positionId)
end

--region Condition

--- 判断指定章节是否存在信息内容
--- 作为章节界面信息相关初始化的开关
---@param chapterId number 章节标识
---@return boolean
function XMainLineBWMessageControl:CheckChapterHasMessage(chapterId)
    local config = self._Model.ConfigModel:GetMessageGroupConfig(chapterId, true)
    return config ~= nil
end

--- 判断消息位置的条件是否全部满足。
---@param messagePosId number 消息位置标识
---@return boolean isShow
function XMainLineBWMessageControl:CheckMessageCanShowById(messagePosId)
    local config = self._Model.ConfigModel:GetMessagePositionConfig(messagePosId)
    if config then
        if XTool.IsTableEmpty(config.Conditions) then
            return true
        end

        -- conditions是“且”逻辑
        for _, conditionId in ipairs(config.Conditions) do
            if not XConditionManager.CheckCondition(conditionId) then
                return false
            end
        end

        return true
    end

    return false
end

--- 检查选项是否选择过
--- 本地缓存记录
function XMainLineBWMessageControl:CheckContentChoiceHasSelected(contentId, index)
    return self._Model.MessageModel:GetContentChoiceMark(contentId, index)
end
--endregion

--- 记录消息内容的指定选项已被选择。
---@param contentId number 消息内容标识
---@param index number 选项序号
function XMainLineBWMessageControl:SetContentChoiceHasSelected(contentId, index)
    self._Model.MessageModel:SetContentChoiceMark(contentId, index)
end

--- 获取消息当前的本地阅读状态。
---@param messageId number 消息标识
---@return number state 取自 XMainLineBWEnumConst.MESSAGE_STATE
function XMainLineBWMessageControl:GetMessageStateById(messageId)
    return self._Model.MessageModel:GetMessageStateById(messageId)
end

--- 根据本都缓存判断是否全部选项都选完
---@param messageId number 消息标识
---@return boolean isAllRead
function XMainLineBWMessageControl:CheckMessageAllReadFromCache(messageId)
    local beginContentId = self:GetMessageBeginContentId(messageId)
    if not XTool.IsNumberValidEx(beginContentId) then
        return false
    end

    -- 广度优先遍历
    ---@type XQueue
    local queue = XQueue.New()
    local visitedContentIds = {}
    queue:Enqueue(beginContentId)

    while queue:Count() > 0 do
        local id = queue:Dequeue()
        if visitedContentIds[id] then
            goto CONTINUE
        end
        visitedContentIds[id] = true

        local messageConfig = self:GetMessageContentConfig(id)

        --- 按照显示的选项文本来判断，而不是跳转Id
        if messageConfig and not XTool.IsTableEmpty(messageConfig.ConfirmContents) then
            -- 先判断当前内容的选项是否都选过
            for index in ipairs(messageConfig.ConfirmContents) do
                -- 任意一个选项未选择过，则返回
                if not self:CheckContentChoiceHasSelected(id, index) then
                    return false
                end
            end

            for _, nextId in ipairs(messageConfig.NextContentIds) do
                queue:Enqueue(nextId)
            end
        end

        ::CONTINUE::
    end

    return true
end

--region Network

---由模块级 Agency 串行上报，保证界面关闭后仍能确认状态并发送排队目标。
---@param id number 消息位置标识
---@param state number 目标状态，取自 XMainLineBWEnumConst.MESSAGE_STATE
function XMainLineBWMessageControl:DoMainLineBWMessageStateUpdateRequest(id, state)
    XMVCA.XMainLineBW:RequestMessageStateUpdate(id, state)
end

--endregion

return XMainLineBWMessageControl
