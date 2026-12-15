--region 定义

local tableSort = table.sort

local ClassName = "XChatActivityChannel"

local MethodName = {
    JoinActivityChatChannel = "JoinActivityChatChannelRequest",
    LeaveActivityChatChannel = "LeaveActivityChatChannelRequest",
}

---活动聊天频道订阅状态机。
---服务器不会主动推送"该切到哪个子频道"，频道选择完全由客户端决定，
---唯一的服务端反向通知是频道关闭(NotifyActivityChatChannelClose)。
---频道开放性有两个来源：配置表TimeId是本地推测，服务端关闭通知是权威事实，后者压倒前者。
---本状态机不判断"该加入哪些分组"：分组由活动模块通过ActivateGroup定向指派，
---它只负责被指派分组内的子频道选择与开放性收敛，因此支持多个活动各自持有订阅且互不干扰。
---@class XChatActivityChannel
---@field private _ChannelIds table<number, string> 已订阅频道，分组Id到频道Id
---@field private _ManualGroups table<number, boolean> 该分组当前频道由玩家手动选择，对齐时不得擅自挪动
---@field private _JoinPending table<number, boolean> 该分组的加入请求在途，避免重复发包
---@field private _ClosedChannels table<string, boolean> 服务端已确认关闭的频道，压倒配置表TimeId判断
---@field private _OnChangedCb function 订阅状态变化回调，由持有者注入
local XChatActivityChannel = XClass(nil, ClassName)

--endregion 定义

--region 初始化

---@param onChangedCb function 订阅状态发生变化时触发
function XChatActivityChannel:Ctor(onChangedCb)
    self._ChannelIds = {}
    self._ManualGroups = {}
    self._JoinPending = {}
    self._ClosedChannels = {}
    self._OnChangedCb = onChangedCb
end

---重置本地订阅状态，不发包。用于登出等需要丢弃旧状态的场合
function XChatActivityChannel:Reset()
    self._ChannelIds = {}
    self._ManualGroups = {}
    self._JoinPending = {}
    --关闭记录只在切号/登出时清空：活动轮替后频道Id不复用，已关闭的频道不会重开
    self._ClosedChannels = {}
end

--endregion 初始化

--region 状态查询

---取某分组当前订阅的频道Id
---@return string|nil
function XChatActivityChannel:GetChannelId(groupId)
    return self._ChannelIds[groupId]
end

---频道Id是否处于已订阅状态，用于过滤服务器推送的聊天消息
function XChatActivityChannel:IsSubscribed(channelId)
    if string.IsNilOrEmpty(channelId) then
        return false
    end
    for _, subscribedId in pairs(self._ChannelIds) do
        if subscribedId == channelId then
            return true
        end
    end
    return false
end

---是否存在任意已订阅频道
function XChatActivityChannel:HasAnySubscribed()
    return next(self._ChannelIds) ~= nil
end

---取当前已订阅的全部分组Id。
---界面据此得知活动页签该绑哪个分组，不必自行推导，分组归属由活动模块指派
---@return number[] 升序，保证界面取值稳定
function XChatActivityChannel:GetSubscribedGroupIds()
    local groupIds = {}
    for groupId in pairs(self._ChannelIds) do
        groupIds[#groupIds + 1] = groupId
    end
    tableSort(groupIds)
    return groupIds
end

---频道是否开放。配置表TimeId只是本地推测，服务端关闭通知是权威事实，
---因此即便本地TimeId校验通过，只要收到过该频道的关闭通知就判为未开放
---@param channelId string 频道Id
---@return boolean
function XChatActivityChannel:_IsChannelOpen(channelId)
    if string.IsNilOrEmpty(channelId) then
        return false
    end
    if self._ClosedChannels[channelId] then
        return false
    end
    return XChatConfigs.CheckActivityChannelOpen(channelId)
end

---分组内仍然开放的频道，已被服务端关闭的不计入
---@param groupId number 频道分组Id
---@return table[] 顺序沿用配置表
function XChatActivityChannel:_GetOpenChannels(groupId)
    local openChannels = {}
    for _, config in ipairs(XChatConfigs.GetOpenActivityChannels(groupId)) do
        if not self._ClosedChannels[config.Id] then
            openChannels[#openChannels + 1] = config
        end
    end
    return openChannels
end

--endregion 状态查询

--region 订阅对齐

---定向激活某个分组的订阅：由活动模块指派分组，本状态机只收敛该分组。
---"该不该加入这个分组"由活动模块判断(活动是否开启、本活动配了哪个分组)，
---这里只判断该分组当前是否还有开放频道，以及组内该落在哪个子频道。
---不触碰其他分组的既有订阅，多个活动可各自持有订阅。多余的调用无副作用。
---@param groupId number 活动模块指派的频道分组Id
function XChatActivityChannel:ActivateGroup(groupId)
    if not XTool.IsNumberValid(groupId) then
        return
    end

    --整组频道都已到期或被服务端关闭，视为该分组已结束：清掉残留订阅而不是重新加入
    if not next(self:_GetOpenChannels(groupId)) then
        local channelId = self._ChannelIds[groupId]
        if channelId then
            self:_Leave(groupId, channelId)
        end
        return
    end

    self:_AlignGroup(groupId)
end

---解除某个分组的订阅：活动模块确认活动已结束时主动调用，不必等配置表TimeId到期。
---只动指定分组，未订阅该分组时什么都不做
---@param groupId number 待解除的频道分组Id
function XChatActivityChannel:DeactivateGroup(groupId)
    if not XTool.IsNumberValid(groupId) then
        return
    end

    local channelId = self._ChannelIds[groupId]
    if not channelId then
        return
    end

    self:_Leave(groupId, channelId)
end

---对齐单个分组的订阅状态
function XChatActivityChannel:_AlignGroup(groupId)
    --请求在途，等回包后自然收敛，不重复发
    if self._JoinPending[groupId] then
        return
    end

    local channelId = self._ChannelIds[groupId]
    --已订阅且频道仍开放：保持不动，尊重玩家可能的手动选择
    if channelId and self:_IsChannelOpen(channelId) then
        return
    end

    --未订阅，或订阅的频道已关闭：交由服务器在分组内分配
    self._ManualGroups[groupId] = nil
    self:_Join(groupId, nil)
end

--endregion 订阅对齐

--region 手动选择

---玩家在子频道选单里手动选择频道。
---选单由本地TimeId推导，玩家处于非关闭频道时收不到其他频道的关闭通知，
---因此选单可能过期，这里先做一次本地校验，服务端错误码作为第二道兜底。
---@param groupId number 频道分组Id
---@param channelId string 玩家选择的频道Id
---@param failedCb function 被驳回时回调，参数为提示用的错误码(本地驳回时为nil)
function XChatActivityChannel:JoinManual(groupId, channelId, failedCb)
    if not self:_IsChannelOpen(channelId) then
        if failedCb then
            failedCb(nil)
        end
        return
    end

    if self._ChannelIds[groupId] == channelId then
        return
    end

    self._ManualGroups[groupId] = true
    self:_Join(groupId, channelId, failedCb)
end

--endregion 手动选择

--region 服务端通知

---收到频道关闭通知：该频道已被服务器关闭，这是权威事实。
---即便本地配置表TimeId仍判定开放也必须退订，并记入关闭集合压倒后续的本地判断。
---同组若还有其他开放频道，立刻重新申请加入，玩家留在活动页签。
---@param channelId string 被关闭的频道Id
---@return boolean 是否命中了本地订阅状态
function XChatActivityChannel:OnChannelClose(channelId)
    if string.IsNilOrEmpty(channelId) then
        return false
    end

    --未命中本地订阅也要记：避免随后的对齐把玩家送进这个已关闭的频道
    self._ClosedChannels[channelId] = true

    local hitGroupId = nil
    for groupId, subscribedId in pairs(self._ChannelIds) do
        if subscribedId == channelId then
            hitGroupId = groupId
            break
        end
    end

    if not hitGroupId then
        return false
    end

    --服务器已把玩家移出，本地直接丢弃订阅，不再发Leave
    self._ChannelIds[hitGroupId] = nil
    self._ManualGroups[hitGroupId] = nil
    self:_NotifyChanged()

    --同组还有未被关闭的开放频道才续上，否则该分组彻底结束，不再空发加入请求
    if next(self:_GetOpenChannels(hitGroupId)) then
        self:_AlignGroup(hitGroupId)
    end
    return true
end

--endregion 服务端通知

--region 收发协议

---@param groupId number 频道分组Id
---@param channelId string|nil 指定频道Id，为nil时由服务器在分组内分配
---@param failedCb function|nil
function XChatActivityChannel:_Join(groupId, channelId, failedCb)
    self._JoinPending[groupId] = true

    local request = {
        GroupId = groupId,
        ChannelId = channelId or "",
    }
    XNetwork.Call(MethodName.JoinActivityChatChannel, request, function(response)
        self._JoinPending[groupId] = nil

        if response.Code ~= XCode.Success then
            --失败时保持原订阅状态不动，不要替玩家挪到别的频道
            self._ManualGroups[groupId] = nil
            if failedCb then
                failedCb(response.Code)
            end
            return
        end

        --以服务器返回的实际频道Id为准
        self._ChannelIds[groupId] = response.ChannelId
        self:_NotifyChanged()
    end)
end

---@param groupId number 频道分组Id
---@param channelId string 待退订的频道Id
function XChatActivityChannel:_Leave(groupId, channelId)
    self._ChannelIds[groupId] = nil
    self._ManualGroups[groupId] = nil
    self:_NotifyChanged()

    XNetwork.Call(MethodName.LeaveActivityChatChannel, { ChannelId = channelId }, function(response)
        --退订失败无需回滚：本地已不认这个订阅，频道到期后服务器也会移除订阅者
        if response.Code ~= XCode.Success then
            XLog.Warning("退订活动聊天频道失败，ChannelId：", channelId, "，Code：", response.Code)
        end
    end)
end

function XChatActivityChannel:_NotifyChanged()
    if self._OnChangedCb then
        self._OnChangedCb()
    end
end

--endregion 收发协议

--region 模块导出

return XChatActivityChannel

--endregion 模块导出
