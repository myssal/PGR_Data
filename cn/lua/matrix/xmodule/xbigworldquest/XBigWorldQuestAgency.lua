---@class XBigWorldQuestAgency : XAgency
---@field _Model XBigWorldQuestModel
local XBigWorldQuestAgency = XClass(XAgency, "XBigWorldQuestAgency", true)

XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XDefine", "XBigWorldQuestAgency") --枚举/对象池/状态查询/条件检查/红点
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XCSConfig", "XBigWorldQuestAgency") --C#配置访问
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XLuaConfig", "XBigWorldQuestAgency") --Lua配置表访问
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/X3CCommander", "XBigWorldQuestAgency") --3C推送处理/跳转/变量监听
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XTrack", "XBigWorldQuestAgency") --任务追踪
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XInvite", "XBigWorldQuestAgency") --邀约任务
XClassPartialRequire("XModule/XBigWorldQuest/PartialAgency/XEnvironment", "XBigWorldQuestAgency") --环境剧情

local EventId = XMVCA.XBigWorldService.DlcEventId

function XBigWorldQuestAgency:OnInit()
    self:InitDefine()
    self:InitConfig()
    self:InitShield()
    self:InitConditionCheck()
end

function XBigWorldQuestAgency:OnRelease()
    self:ReleaseConditionCheck()
    self:ReleaseShield()
    self:ReleaseConfig()
    self:ReleaseDefine()
end

function XBigWorldQuestAgency:InitRpc()
    self:AddRpc("NotifyDlcInviteQuestResultReward", handler(self, self.NotifyDlcInviteQuestResultReward))
    self:AddRpc("NotifyDlcInviteQuestResultNumReward", handler(self, self.NotifyDlcInviteQuestResultNumReward))
end

function XBigWorldQuestAgency:InitEvent()
    XEventManager.AddEventListener(EventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.OnLevelChanged, self)
end

function XBigWorldQuestAgency:RemoveEvent()
    XEventManager.RemoveEventListener(EventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.OnLevelChanged, self)
end

--region Getter and Setter

function XBigWorldQuestAgency:GetQuestViewData(hostId)
    return self._Model:GetDisplayViewData(self.BTreeClassification.Quest, hostId)
end

function XBigWorldQuestAgency:GetBTViewData(bTreeClassification, hostId)
    return self._Model:GetDisplayViewData(bTreeClassification, hostId)
end


--- 获取所有展示在任务列表的任务
---@return number[]
--------------------------
function XBigWorldQuestAgency:GetDisplayQuestIds()
    local treeDict = self._Model:GetDisplayViewByBTreeClassification(self.BTreeClassification.Quest)
    if not treeDict then
        return table.empty
    end
    local list = {}
    for id, _ in pairs(treeDict) do
        if self:CheckQuestInProgress(id) and not self:IsLevelInstQuest(id) then
            list[#list + 1] = id
        end
    end
    return list
end

--endregion Getter and Setter

--region X3C Command

--endregion X3C Command

--region RPC and Server Data

function XBigWorldQuestAgency:UpdateData(traceQuestIds, traceQuestData, inviteQuestInfo)
    self:InitTrackDataByServer(traceQuestIds, traceQuestData)
    self._Model:InitInviteInfo(inviteQuestInfo)
end

function XBigWorldQuestAgency:NotifyDlcInviteQuestResultReward(data)
    if not data then
        return
    end
    local questId, resultId, rewardItems = data.QuestId, data.ResultId, data.RewardItems
    local showNewTag = not self._Model:CheckInviteResultFinish(resultId)
    self._Model:AddFinishInviteResult(resultId)
    self._Model:InitInviteInfo(data.InviteQuestInfo)
    if rewardItems and not XTool.IsTableEmpty(rewardItems) then
        XMVCA.XBigWorldUI:OpenBigWorldRewardGoods(rewardItems)
    end
    self:OpenInvitationDetail(questId, resultId, true, showNewTag)
end

function XBigWorldQuestAgency:NotifyDlcInviteQuestResultNumReward(data)
    if not data then
        return
    end
    local rewardItems = data.RewardItems

    if rewardItems and not XTool.IsTableEmpty(rewardItems) then
        XMVCA.XBigWorldUI:OpenBigWorldRewardGoods(rewardItems)
    end

    self._Model:InitInviteInfo(data.InviteQuestInfo)
end

--endregion RPC


return XBigWorldQuestAgency