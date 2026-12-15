--region 定义

local tableSort = table.sort

local ClassName = "XChatActivityChannel"

local MethodName = {
    JoinActivityChatChannel = "JoinActivityChatChannelRequest",
    LeaveActivityChatChannel = "LeaveActivityChatChannelRequest",
}

---单轮自动分配连续命中已关闭频道时允许的最大补发次数，防止异常服务端导致无限重试
local MaxClosedJoinRetryCount = 1

---活动聊天频道订阅状态机。
---服务器不会主动推送"该切到哪个子频道"，频道选择完全由客户端决定，
---唯一的服务端反向通知是频道关闭(NotifyActivityChatChannelClose)。
---频道开放性有两个来源：配置表TimeId是本地推测，服务端关闭通知是权威事实，后者压倒前者。
---本状态机不判断"该加入哪些分组"：分组由活动模块通过ActivateGroup定向指派，
---它只负责被指派分组内的子频道选择与开放性收敛，因此支持多个活动各自持有订阅且互不干扰。
---
---【新活动接入活动聊天频道方法】
---  1. 在 Share/Chat/ChatActivityChannel.tab 中为新活动配置同一 GroupId 下的子频道及开放 TimeId；
---  2. 活动模块在确认活动开启/数据下发时调用 XDataCenter.ChatManager.ActivateActivityChannelGroup(groupId)（可重复调用，内部幂等）；
---  3. 活动模块在确认活动结束或跨期轮替时调用 XDataCenter.ChatManager.DeactivateActivityChannelGroup(groupId)；
---  4. 参考实现：XRaceAgency:_TryBindActivityChatChannel()。无需在 XChatManager 中硬编码依赖新活动模块。
---@class XChatActivityChannel
---@field private _ActiveGroupIds table<number, boolean> 业务模块当前已激活的频道分组集合
---@field private _ActiveGroupOrder number[] 按激活先后顺序记录的分组列表，用于单活动页签稳定遍历
---@field private _ChannelIds table<number, string> 已订阅频道，分组Id到频道Id
---@field private _ManualGroups table<number, boolean> 该分组当前频道由玩家手动选择，对齐时不得擅自挪动
---@field private _JoinPending table<number, boolean> 该分组的加入请求在途，避免重复发包
---@field private _ClosedChannels table<string, boolean> 服务端已确认关闭的频道，压倒配置表TimeId判断
---@field private _ClosedJoinRetryCount table<number, number> 自动分配回包命中已关闭频道的连续重试计数，按分组记录
---@field private _GroupLoginTokens table<number, string> 各分组发起Join时的登录Token，用于重登区分旧会话订阅
---@field private _GroupVersions table<number, number> 按分组记录的订阅版本号，重登清理陈旧分组时仅递增对应分组版本
---@field private _SessionVersion number 全局会话版本号，登出重置时递增以丢弃全部在途旧回包
---@field private _OnChangedCb function 订阅状态变化回调，由持有者注入
local XChatActivityChannel = XClass(nil, ClassName)

--endregion 定义

--region 初始化

---@param onChangedCb function 订阅状态发生变化时触发
function XChatActivityChannel:Ctor(onChangedCb)
    self._ActiveGroupIds = {}
    self._ActiveGroupOrder = {}
    self._ChannelIds = {}
    self._ManualGroups = {}
    self._JoinPending = {}
    self._ClosedChannels = {}
    self._ClosedJoinRetryCount = {}
    self._GroupLoginTokens = {}
    self._GroupVersions = {}
    self._SessionVersion = 0
    self._OnChangedCb = onChangedCb
end

---重置本地订阅状态，不发包。用于登出等需要丢弃旧状态的场合
function XChatActivityChannel:Reset()
    self._SessionVersion = self._SessionVersion + 1
    self._ActiveGroupIds = {}
    self._ActiveGroupOrder = {}
    self._ChannelIds = {}
    self._ManualGroups = {}
    self._JoinPending = {}
    --关闭记录只在切号/登出时清空：活动轮替后频道Id不复用，已关闭的频道不会重开
    self._ClosedChannels = {}
    self._ClosedJoinRetryCount = {}
    self._GroupLoginTokens = {}
    self._GroupVersions = {}
end

---静默自动重登（长时间断线重连失败后重走LoginRequest）时恢复已激活分组的频道订阅：
---服务端换新Token后已清空旧订阅，本地仅清理属于旧Token的陈旧订阅并重新申请加入，
---按分组递增版本号避免误丢其他已用新Token发出Join请求的分组回包
function XChatActivityChannel:OnRelogin()
    local curToken = XUserManager.ReconnectedToken or ""
    local staleGroupIds = nil
    for _, groupId in ipairs(self._ActiveGroupOrder) do
        if self._ActiveGroupIds[groupId]
            and (curToken == "" or self._GroupLoginTokens[groupId] ~= curToken) then
            staleGroupIds = staleGroupIds or {}
            staleGroupIds[#staleGroupIds + 1] = groupId
        end
    end
    if not staleGroupIds then
        return
    end

    for _, groupId in ipairs(staleGroupIds) do
        self._GroupVersions[groupId] = (self._GroupVersions[groupId] or 0) + 1
        self._ChannelIds[groupId] = nil
        self._JoinPending[groupId] = nil
        self._ManualGroups[groupId] = nil
        self._ClosedJoinRetryCount[groupId] = nil
        self._GroupLoginTokens[groupId] = nil
    end
    self:_NotifyChanged()

    for _, groupId in ipairs(staleGroupIds) do
        if next(self:_GetOpenChannels(groupId)) ~= nil then
            self:_AlignGroup(groupId)
        end
    end
end

--endregion 初始化

--region 状态查询

---取当前生效的首个激活分组Id（需存在未关闭的开放子频道）。
---当前聊天界面只有一个通用活动页签，按激活先后顺序取首个可用分组即可；
---状态机本身保留多分组结构以兼容未来扩展多个独立活动页签，届时由各页签显式传入对应 groupId 调用带参接口。
---@return number|nil
function XChatActivityChannel:GetCurrentGroupId()
    for _, groupId in ipairs(self._ActiveGroupOrder) do
        if self._ActiveGroupIds[groupId] and next(self:_GetOpenChannels(groupId)) ~= nil then
            return groupId
        end
    end
    return nil
end

---是否存在已激活且仍有未关闭开放子频道的活动分组（供聊天页签显隐判定）
---@return boolean
function XChatActivityChannel:HasOpenActiveChannel()
    return self:GetCurrentGroupId() ~= nil
end

---取当前激活分组已订阅且仍开放的频道Id
---@return string|nil
function XChatActivityChannel:GetCurrentChannelId()
    local groupId = self:GetCurrentGroupId()
    if not groupId then
        return nil
    end
    local channelId = self._ChannelIds[groupId]
    if not self:_IsChannelOpen(channelId) then
        return nil
    end
    return channelId
end

---取指定分组（缺省为当前激活分组）内仍开放且未被服务端关闭的子频道配置列表
---@param groupId number|nil 频道分组Id，缺省取当前激活分组
---@return table[]
function XChatActivityChannel:GetOpenChannels(groupId)
    local targetGroupId = groupId or self:GetCurrentGroupId()
    if not XTool.IsNumberValid(targetGroupId) then
        return {}
    end
    return self:_GetOpenChannels(targetGroupId)
end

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
---@param groupId number
---@return boolean 是否为新加入的激活分组
function XChatActivityChannel:_AddActiveGroup(groupId)
    if self._ActiveGroupIds[groupId] then
        return false
    end
    self._ActiveGroupIds[groupId] = true
    self._ActiveGroupOrder[#self._ActiveGroupOrder + 1] = groupId
    return true
end

---@param groupId number
---@return boolean 原先是否处于激活态
function XChatActivityChannel:_RemoveActiveGroup(groupId)
    self._ClosedJoinRetryCount[groupId] = nil
    if not self._ActiveGroupIds[groupId] then
        return false
    end
    self._ActiveGroupIds[groupId] = nil
    for index = #self._ActiveGroupOrder, 1, -1 do
        if self._ActiveGroupOrder[index] == groupId then
            table.remove(self._ActiveGroupOrder, index)
            break
        end
    end
    return true
end

---@param groupId number 活动模块指派的频道分组Id
function XChatActivityChannel:ActivateGroup(groupId)
    if not XTool.IsNumberValid(groupId) then
        return
    end

    --整组频道都已到期或被服务端关闭，视为该分组已结束：清掉残留订阅与激活态而不是重新加入
    if not next(self:_GetOpenChannels(groupId)) then
        local wasActive = self:_RemoveActiveGroup(groupId)
        local channelId = self._ChannelIds[groupId]
        if channelId then
            self:_Leave(groupId, channelId)
        elseif wasActive then
            self:_NotifyChanged()
        end
        return
    end

    if self:_AddActiveGroup(groupId) then
        self:_NotifyChanged()
    end
    if not self._JoinPending[groupId] then
        self._ClosedJoinRetryCount[groupId] = nil
    end

    self:_AlignGroup(groupId)
end

---解除某个分组的订阅：活动模块确认活动已结束时主动调用，不必等配置表TimeId到期。
---只动指定分组，未订阅该分组时也清除激活态并通知界面收起页签
---@param groupId number 待解除的频道分组Id
function XChatActivityChannel:DeactivateGroup(groupId)
    if not XTool.IsNumberValid(groupId) then
        return
    end

    local wasActive = self:_RemoveActiveGroup(groupId)

    local channelId = self._ChannelIds[groupId]
    if channelId then
        self:_Leave(groupId, channelId)
    elseif wasActive then
        self:_NotifyChanged()
    end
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

---幂等按需补连：当前存在已激活分组但尚未订阅（且无请求在途）时补发一次加入请求
function XChatActivityChannel:EnsureCurrentJoined()
    local groupId = self:GetCurrentGroupId()
    if not groupId then
        return
    end
    self:_AlignGroup(groupId)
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

---在当前激活分组内手动切换子频道，由状态机自行定位当前分组
---@param channelId string 玩家选择的频道Id
---@param failedCb function|nil 被驳回时回调，参数为提示用的错误码(本地驳回时为nil)
function XChatActivityChannel:JoinCurrentManual(channelId, failedCb)
    local groupId = self:GetCurrentGroupId()
    if not groupId then
        if failedCb then
            failedCb(nil)
        end
        return
    end
    self:JoinManual(groupId, channelId, failedCb)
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

    if hitGroupId then
        --服务器已把玩家移出，本地直接丢弃订阅，不再发Leave
        self._ChannelIds[hitGroupId] = nil
        self._ManualGroups[hitGroupId] = nil

        --同组还有未被关闭的开放频道且仍激活才续上，否则清理该分组激活态
        local hasOpenChannel = next(self:_GetOpenChannels(hitGroupId)) ~= nil
        if not hasOpenChannel then
            self:_RemoveActiveGroup(hitGroupId)
        end
        self:_NotifyChanged()

        if hasOpenChannel and self._ActiveGroupIds[hitGroupId] then
            self._ClosedJoinRetryCount[hitGroupId] = nil
            self:_AlignGroup(hitGroupId)
        end
        return true
    end

    --未命中订阅但可能令某个已激活分组失去最后一条开放频道，及时收敛激活态并通知界面
    local config = XChatConfigs.GetActivityChannelConfig(channelId)
    local configGroupId = config and config.GroupId
    if configGroupId and self._ActiveGroupIds[configGroupId]
        and not next(self:_GetOpenChannels(configGroupId)) then
        self:_RemoveActiveGroup(configGroupId)
        self:_NotifyChanged()
    end
    return false
end

---发言时服务端返回未加入该活动频道：仅在本地仍订阅该channelId时清缓存并自动重连
---@param channelId string 服务端报错对应的频道Id
function XChatActivityChannel:OnNotJoinedError(channelId)
    if string.IsNilOrEmpty(channelId) then
        return
    end
    local hitGroupId = nil
    for groupId, subscribedId in pairs(self._ChannelIds) do
        if subscribedId == channelId then
            hitGroupId = groupId
            break
        end
    end
    if not hitGroupId then
        return
    end
    self._ChannelIds[hitGroupId] = nil
    self._ManualGroups[hitGroupId] = nil
    self._GroupLoginTokens[hitGroupId] = nil
    self:_NotifyChanged()

    if self._ActiveGroupIds[hitGroupId] and next(self:_GetOpenChannels(hitGroupId)) ~= nil then
        self:_AlignGroup(hitGroupId)
    end
end

--endregion 服务端通知

--region 收发协议

---@param groupId number 频道分组Id
---@param channelId string|nil 指定频道Id，为nil时由服务器在分组内分配
---@param failedCb function|nil
function XChatActivityChannel:_Join(groupId, channelId, failedCb)
    self._JoinPending[groupId] = true
    self._GroupLoginTokens[groupId] = XUserManager.ReconnectedToken or ""
    local sessionVersion = self._SessionVersion
    local groupVersion = self._GroupVersions[groupId] or 0
    local isAutoAssign = string.IsNilOrEmpty(channelId)

    local request = {
        GroupId = groupId,
        ChannelId = channelId or "",
    }
    XNetwork.Call(MethodName.JoinActivityChatChannel, request, function(response)
        if sessionVersion ~= self._SessionVersion or groupVersion ~= (self._GroupVersions[groupId] or 0) then
            return
        end
        self._JoinPending[groupId] = nil

        if response.Code ~= XCode.Success then
            --手动切换失败保持原订阅不动；自动分配失败且本地无有效订阅时收起激活态，避免留空页签
            self._ManualGroups[groupId] = nil
            self._ClosedJoinRetryCount[groupId] = nil
            if isAutoAssign and not self._ChannelIds[groupId] then
                self:_RemoveActiveGroup(groupId)
                self:_NotifyChanged()
            end
            if failedCb then
                failedCb(response.Code)
            end
            --手动切换在途期间若原订阅已失效（如OnNotJoinedError/OnChannelClose清空），失败后自动补连避免停在无频道空态
            if not isAutoAssign and not self._ChannelIds[groupId]
                and self._ActiveGroupIds[groupId] and next(self:_GetOpenChannels(groupId)) ~= nil then
                self:_AlignGroup(groupId)
            end
            return
        end

        local joinedChannelId = response.ChannelId
        --在途期间活动已解绑：不写回订阅态，若因解绑残留则补发退订
        if not self._ActiveGroupIds[groupId] then
            self._ClosedJoinRetryCount[groupId] = nil
            if not string.IsNilOrEmpty(joinedChannelId) and not self._ClosedChannels[joinedChannelId] then
                self:_Leave(groupId, joinedChannelId)
            end
            return
        end

        --目标频道为空或已在途收到关闭通知：按手动/自动语义分别收敛，自动分配按上限补连剩余开放频道
        if string.IsNilOrEmpty(joinedChannelId) or self._ClosedChannels[joinedChannelId] then
            local hasOpenChannel = next(self:_GetOpenChannels(groupId)) ~= nil
            if not isAutoAssign then
                self._ManualGroups[groupId] = nil
                if not hasOpenChannel then
                    self:_RemoveActiveGroup(groupId)
                end
                self:_NotifyChanged()
                if failedCb then
                    failedCb(nil)
                end
                return
            end

            local retryCount = (self._ClosedJoinRetryCount[groupId] or 0) + 1
            if hasOpenChannel and not self._ChannelIds[groupId] and retryCount <= MaxClosedJoinRetryCount then
                self._ClosedJoinRetryCount[groupId] = retryCount
                self:_AlignGroup(groupId)
                return
            end

            self._ClosedJoinRetryCount[groupId] = nil
            if not self._ChannelIds[groupId] then
                self:_RemoveActiveGroup(groupId)
            end
            self:_NotifyChanged()
            return
        end

        --以服务器返回的实际频道Id为准
        self._ClosedJoinRetryCount[groupId] = nil
        self._ChannelIds[groupId] = joinedChannelId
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
