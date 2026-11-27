---@class XMainLineBWMessageModel: XModel
---@field _MainModel XMainLineBWModel
local XMainLineBWMessageModel = XClass(XModel, 'XMainLineBWMessageModel')

function XMainLineBWMessageModel:OnInit()
    self._MessageState = {}
end

--- XModelBase 基类要求子类覆盖 ClearPrivate，当前没有需要单独清理的数据。
function XMainLineBWMessageModel:ClearPrivate()
end

function XMainLineBWMessageModel:ResetAll()
    self._MessageState = {}
end

---@param data table|nil
function XMainLineBWMessageModel:UpdateServerData(data)
    -- 缓存服务端原始数据
    self._MessageState = data and data.MessageState or {}
end

function XMainLineBWMessageModel:GetMessageStateById(messageId)
    local messageState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE
    if XTool.IsTableEmpty(self._MessageState) then
        return messageState.NONE
    end

    return self._MessageState[messageId] or messageState.NONE
end

function XMainLineBWMessageModel:UpdateMessageStateById(messageId, state)
    local oldState = self._MessageState[messageId]
    if not oldState or state > oldState then
        self._MessageState[messageId] = state
    end
end

--region 本地缓存记录

function XMainLineBWMessageModel:_GetContentChoiceMarkKey(contentId, index)
    return "MessageContentChoiceMark" .. contentId .. '_' .. index
end

--- 检查选项是否选择过
function XMainLineBWMessageModel:GetContentChoiceMark(contentId, index)
    local key = self:_GetContentChoiceMarkKey(contentId, index)
    return self._MainModel._SaveUtil:GetData(key)
end

function XMainLineBWMessageModel:SetContentChoiceMark(contentId, index, isMark)
    -- 默认记录
    if isMark == nil then
        isMark = true
    end

    local key = self:_GetContentChoiceMarkKey(contentId, index)
    self._MainModel._SaveUtil:SaveData(key, isMark)
end

--endregion

return XMainLineBWMessageModel
