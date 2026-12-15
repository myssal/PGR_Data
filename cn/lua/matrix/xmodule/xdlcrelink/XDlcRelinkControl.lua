local XDlcRelinkOtherDataProvider = require("XModule/XDlcRelink/SubControl/XDlcRelinkOtherDataProvider")
local XDlcRelinkSelfDataProvider = require("XModule/XDlcRelink/SubControl/XDlcRelinkSelfDataProvider")
local XUiQueueControl = require("XModule/XBase/XUiQueueControl")
---@class XDlcRelinkControl : XControl
---@field private _Model XDlcRelinkModel
---@field OtherDataProvider XDlcRelinkOtherDataProvider
---@field SelfDataProvider XDlcRelinkSelfDataProvider
---@field UiQueue XUiQueueControl
local XDlcRelinkControl = XClass(XControl, "XDlcRelinkControl", true)

--region 部分类初始化
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlNetwork", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlCharacter", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlEquipment", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlAttribute", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlConfig", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlItem", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlFriend", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlCache", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlFinalRanking", "XDlcRelinkControl")
XClassPartialRequire("XModule/XDlcRelink/ControlPartial/XDlcRelinkControlPrepare", "XDlcRelinkControl")
--endregion

function XDlcRelinkControl:OnInit()
    --性能大盘内存标记
    CS.XProfilingLuaUtils.PerfSightRegionEnter("RelinkProcess")
    CS.XProfilingLuaUtils.MarkPerfSightProcessPss("RelinkStart")
    self.OtherDataProvider = self:AddSubControl(XDlcRelinkOtherDataProvider)
    self.SelfDataProvider = self:AddSubControl(XDlcRelinkSelfDataProvider)
    -- Ui串行队列（匹配中界面与备战倒计时浮层需串行打开）
    self.UiQueue = self:AddSubControl(XUiQueueControl)
    self.UiQueue:SetUnique(true)

    self:AddUiBlock(XEnumConst.UiBlockType.ItemTipLinkClick)

    self.RequestName = {
        DlcRelinkSwitchStyleTypeRequest = "DlcRelinkSwitchStyleTypeRequest", -- 切换风格
        DlcRelinkSwitchBattleCharacterRequest = "DlcRelinkSwitchBattleCharacterRequest", -- 切换出战角色
        DlcRelinkSetEmojiWheelRequest = "DlcRelinkSetEmojiWheelRequest", -- 设置表情轮盘
        DlcRelinkEquipAbsorbRequest = "DlcRelinkEquipAbsorbRequest", -- 装备吸收
        DlcRelinkLockEquipRequest = "DlcRelinkLockEquipRequest", -- 装备锁定
        DlcRelinkSetEquipModRuleRequest = "DlcRelinkSetEquipModRuleRequest", -- 装备 自动锁定/弃置标记 配置
        DlcRelinkUnlockEquipRequest = "DlcRelinkUnlockEquipRequest", -- 装备解锁
        DlcRelinkEquipDiscardSignRequest = "DlcRelinkEquipDiscardSignRequest", -- 装备弃置标记
        DlcRelinkWearEquipRequest = "DlcRelinkWearEquipRequest", -- 穿戴装备
        DlcRelinkWearMultiEquipRequest = "DlcRelinkWearMultiEquipRequest", -- 穿戴多件装备
        DlcRelinkUnwearEquipRequest = "DlcRelinkUnwearEquipRequest", -- 卸下装备
        DlcRelinkRecordEquipPresetRequest = "DlcRelinkRecordEquipPresetRequest", -- 记录装备预设
        DlcRelinkDeleteEquipPresetRequest = "DlcRelinkDeleteEquipPresetRequest", -- 删除装备预设
        DlcRelinkUseEquipPresetRequest = "DlcRelinkUseEquipPresetRequest", -- 使用装备预设
        DlcRelinkPinEquipPresetRequest = "DlcRelinkPinEquipPresetRequest", -- 置顶装备预设
        DlcRelinkEquipComposeRequest = "DlcRelinkEquipComposeRequest", -- 装备合成
        DlcRelinkEquipBreakRequest = "DlcRelinkEquipBreakRequest", -- 装备分解
        DlcRelinkEquipRemoveFactorRequest = "DlcRelinkEquipRemoveFactorRequest", -- 装备移除属性
        DlcRelinkLikeRequest = "DlcRelinkLikeRequest", -- 点赞
        DlcRelinkActivateTalentRequest = "DlcRelinkActivateTalentRequest", -- 激活/升级天赋
        DlcRelinkDeactivateTalentRequest = "DlcRelinkDeactivateTalentRequest", -- 回退天赋
        DlcRelinkUseExpBooksRequest = "DlcRelinkUseExpBooksRequest", -- 使用经验书升级
        DlcRelinkSetMatchSubModeRequest = "DlcRelinkSetMatchSubModeRequest", -- 设置当前房间的匹配子模式与偏好关卡
        DlcRelinkCreateRoomAndSetMatchSubModeRequest = "DlcRelinkCreateRoomAndSetMatchSubModeRequest", -- 创建新房间，并设置新房间的匹配子模式与偏好关卡
        DlcRelinkQuitAndCreateRoomRequest = "DlcRelinkQuitAndCreateRoomRequest", -- 退出当前房间并创建新房间
        DlcRelinkFinalRankingQueryRankRequest = "DlcRelinkFinalRankingQueryRankRequest", -- 查询终盘Rank全服排行榜
        DlcRelinkFinalRankingVoteOrderRequest = "DlcRelinkFinalRankingVoteOrderRequest", -- 终盘Rank 备战投票
        DlcRelinkFinalRankingSkipVoteRequest = "DlcRelinkFinalRankingSkipVoteRequest", -- 终盘Rank 放弃投票
        DlcRelinkFinalRankingPrepConfirmRequest = "DlcRelinkFinalRankingPrepConfirmRequest", -- 终盘Rank 备战确认/取消确认
        DlcRelinkFinalRankingSetExactMatchRequest = "DlcRelinkFinalRankingSetExactMatchRequest", -- 终盘Rank 开/关精确匹配
        DlcRelinkCasualPrepConfirmRequest = "DlcRelinkCasualPrepConfirmRequest", -- 普通局 备战确认/取消确认
        DlcRelinkSetNeedMatchTeammateRequest = "DlcRelinkSetNeedMatchTeammateRequest", -- 设置是否需要匹配队友
        DlcRelinkOneKeyUpgradeTalentRequest = "DlcRelinkOneKeyUpgradeTalentRequest", -- 一键分配天赋
        DlcRelinkOneKeyResetTalentRequest = "DlcRelinkOneKeyResetTalentRequest", -- 一键重置天赋
        DlcRoomAnnounceRecruitRequest = "DlcRoomAnnounceRecruitRequest", -- 发布房间招募
        DlcRoomAnnounceRecruitActRequest = "DlcRoomAnnounceRecruitActRequest", -- 确认发送房间招募
    }

    self.FriendCache = nil
    ---@type table<number, number> key:玩家Id value:本地发起邀请的时间戳
    self.FriendInvitedTimeMap = {}
    self.FriendInfoSyncTime = 20
    self.LastFriendInfoSyncTime = 0

    ---@type number[]
    self.CurSelectLevelIds = nil -- 当前选择的关卡Id列表（单选时长度为1，多选时>1）

    ---@type XDlcRelinkFinalRankingQueryRank
    self.FinalRankingQueryRankData = nil -- 排行榜数据

    ---@type table<number, number> key:UiSlotIndex value:EquipSlotIndex
    self.EquipSlotIndexMap = nil -- 装备栏位索引映射

    self._AttribIdToNameMap = nil -- 属性Id → 属性名映射
    self._IsConditionalFactorCache = nil -- 词条是否带条件

    ---@type table|nil 属性快照多槽缓存 { Version:number, Map:table<string, XDlcRelinkAttributeSnapshot>, Keys:string[] }
    self._AttrSnapshotCache = nil
    self._AttrDirtyVersion = 0 -- 属性数据版本号（穿戴/升级等变化时自增，使快照缓存失效）

    -- 需要将玩家状态设置为"备战中"的UI名单
    self.PreparingStateUiNameDict = {
        UiDlcRelinkLvReward = true,
        UiDlcRelinkChooseMode = true,
        UiDlcRelinkPopupDropBag = true,
        UiDlcRelinkRank = true,
        UiDlcRelinkEncyclopedia = true,
        UiDlcRelinkPopupExchangeWheel = true,
        UiChatServeMain = true,
        UiDlcRelinkPopupPlayerInvite = true,
        UiDlcRelinkPopupItemDetail = true,
        UiPopupTeach = true,
        UiDlcRelinkCharacter = true,
        UiDlcRelinkCharacterOther = true,
    }
    -- 备战状态UI打开计数：首个打开时设为Preparing，全部关闭时恢复Normal
    self.PreparingStateUiCount = 0

    self.HiddenLevelRequiredOccupation = { 1, 2, 3 }

    -- 绑定self的Ui事件回调
    self._OnUiAwakeHandler = handler(self, self.OnUiAwake)
    self._OnUiDestroyHandler = handler(self, self.OnUiDestroy)

    self:InitEnum()
end

function XDlcRelinkControl:AddAgencyEvent()
    XEventManager.AddEventListener(XEventId.EVENT_DLC_ROOM_MULTI_START_MATCH, self.OnBeginMatching, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_ROOM_MULTI_CANCEL_MATCH, self.OnCancelMatching, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_ROOM_PLAYER_ENTER, self.OnPlayerEnterRoom, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_RECEIVE_INVITE, self.OnReceiveInvite, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_RELINK_MATE_LOAD_FAIL, self.OnMateLoadFail, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_RELINK_ENTER_PREP, self.OnEnterPrepStage, self)
    XEventManager.AddEventListener(XEventId.EVENT_DLC_RELINK_ATTRIBUTE_DATA_CHANGE, self.OnAttributeDataChange, self)

    CS.XGameEventManager.Instance:RegisterEvent(XEventId.EVENT_UI_AWAKE, self._OnUiAwakeHandler)
    CS.XGameEventManager.Instance:RegisterEvent(XEventId.EVENT_UI_DESTROY, self._OnUiDestroyHandler)
end

function XDlcRelinkControl:RemoveAgencyEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_ROOM_MULTI_START_MATCH, self.OnBeginMatching, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_ROOM_MULTI_CANCEL_MATCH, self.OnCancelMatching, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_ROOM_PLAYER_ENTER, self.OnPlayerEnterRoom, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_RECEIVE_INVITE, self.OnReceiveInvite, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_RELINK_MATE_LOAD_FAIL, self.OnMateLoadFail, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_RELINK_ENTER_PREP, self.OnEnterPrepStage, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_RELINK_ATTRIBUTE_DATA_CHANGE, self.OnAttributeDataChange, self)

    CS.XGameEventManager.Instance:RemoveEvent(XEventId.EVENT_UI_AWAKE, self._OnUiAwakeHandler)
    CS.XGameEventManager.Instance:RemoveEvent(XEventId.EVENT_UI_DESTROY, self._OnUiDestroyHandler)
end

function XDlcRelinkControl:OnRelease()
    self.FriendCache = nil
    self.FriendInvitedTimeMap = {}
    self.LastFriendInfoSyncTime = 0
    self.CurSelectLevelIds = nil
    self.FinalRankingQueryRankData = nil
    self.EquipSlotIndexMap = nil
    self._AttribIdToNameMap = nil
    self._IsConditionalFactorCache = nil
    self._AttrSnapshotCache = nil
    self._AttrDirtyVersion = 0
    self.PreparingStateUiCount = 0
    CS.XProfilingLuaUtils.MarkPerfSightProcessPss("RelinkEnd")
    CS.XProfilingLuaUtils.PerfSightRegionExit()
end

--- 使用UI栈同步control的卸载
function XDlcRelinkControl:UseUiStackOperationRef()
    return true
end

function XDlcRelinkControl:InitEnum()
    -- 装备槽位类型
    self.EquipSlotType = {
        All = 0,
        First = 1,
        Second = 2,
        Third = 3,
        Fourth = 4,
        Fifth = 5,
    }
    -- 装备界面类型
    self.EquipUiType = {
        Bg = 1, -- 背包
        ChangeEquipment = 2, -- 装备更换
        EnhanceEquipment = 3, -- 装备强化
        Decompose = 4, -- 分解
    }
    -- 结算称号比较类型
    self.SettleTitleCompareType = {
        Bigger = 1,
        BiggerEquals = 2,
        Equals = 3,
        Smaller = 4,
        SmallerEquals = 5,
        --- 是否将数值转换为比例值
        PercentInMembers = 10,
        --- 当前玩家该值是否全员最大
        MaxInMembers = 100,
        --- 当前玩家该值是否全员最小
        MinInMembers = 200,
        --- 指定全员对应key一起比较（且逻辑）
        AllMembersCompareWithAnd = 300,
        --- 指定全员对应key一起比较（或逻辑）
        AllMembersCompareWithOr = 400,
    }
    -- 对比信息状态
    self.ComparisonStatus = {
        None = 1, -- 未加成(常态)
        Same = 2, -- 有加成且持平
        Up = 3, -- 有加成且提升
        Down = 4, -- 有加成且降低
        Add = 5, -- 有加成且新增
    }
    -- 装备空槽展示状态
    self.EquipNoneState = {
        Normal = 1, -- 常态：未选择消耗装备的空槽
        PendingRandom = 2, -- 随机预览：将继承随机特性
        PendingSelected = 3, -- 自选预览：勾选特性后
        PendingSelect = 4, -- 可填入：使用自选辅料但未勾选
    }
    -- 强化/吸收操作槽位类型
    self.EnhanceOperateSlotType = {
        None = 0, -- 无操作
        Main = 1, -- 目标装备槽（被强化/吸收者）
        Reform = 2, -- 消耗装备槽（被吸收者）
        Catalyst = 3, -- 辅料槽
    }
    -- 天赋节点展示状态
    self.TalentNodeUiState = {
        Lock = 1, -- 未解锁（所在梯度分区未解锁）
        Inactive = 2, -- 未点亮（可点亮）
        NoApplied = 3, -- 已点亮未生效（停用）
        Active = 4, -- 生效中
    }
end

--region 数据源分发
--- 获取角色数据源（自己读Model / 他人读成员数据，接口对称）
---@param isNotSelf boolean 是否非自己角色
---@return XDlcRelinkSelfDataProvider | XDlcRelinkOtherDataProvider
function XDlcRelinkControl:GetDataProvider(isNotSelf)
    if isNotSelf then
        return self.OtherDataProvider
    end
    return self.SelfDataProvider
end
--endregion

--region 活动相关

-- 处理活动结束
function XDlcRelinkControl:HandleActivityEnd()
    XLuaUiManager.RunMain(true)
    XUiManager.TipText("CommonActivityEnd")
end

--endregion

--region 章节相关

--- 检测章节是否解锁
function XDlcRelinkControl:CheckChapterUnlock(chapterId)
    return self._Model:CheckChapterUnlock(chapterId)
end

--- 检测章节是否通关
function XDlcRelinkControl:CheckChapterPassed(chapterId)
    if not XTool.IsNumberValid(chapterId) then
        return false
    end

    local levelIds = self:GetChapterLevelIds(chapterId)
    if XTool.IsTableEmpty(levelIds) then
        return false
    end

    for _, levelId in ipairs(levelIds) do
        if not self:CheckLevelPassed(levelId) then
            return false
        end
    end
    return true
end

--- 获取最后一个解锁未通过的章节Id
function XDlcRelinkControl:GetLastUnlockedChapterId()
    local chapterIds = self:GetActivityNormalChapterIds()
    if XTool.IsTableEmpty(chapterIds) then
        return 0
    end

    local lastChapterId = 0
    for _, chapterId in ipairs(chapterIds) do
        if self:CheckChapterUnlock(chapterId) then
            if not self:CheckChapterPassed(chapterId) then
                return chapterId
            end
            lastChapterId = chapterId
        end
    end

    return lastChapterId
end

--- 获取活动正常章节Id列表（非教学/训练章节）
function XDlcRelinkControl:GetActivityNormalChapterIds()
    return self._Model:GetActivityNormalChapterIds()
end

--- 获取活动训练章节Id列表（IsTutorial 章节）
function XDlcRelinkControl:GetActivityTrainingChapterIds()
    return self._Model:GetActivityTrainingChapterIds()
end

--endregion

--region 等级相关

---教学关是否通关
function XDlcRelinkControl:IsTeachingLevelPass()
    local levelId = self:GetTeachingLevelId()
    if XTool.IsNumberValid(levelId) then
        return self._Model:IsTutorialPassed()
    end
    return true
end

--- 设置当前选择的关卡Id列表
---@param levelIds number[]
function XDlcRelinkControl:SetCurrentSelectLevelIds(levelIds)
    self.CurSelectLevelIds = levelIds
    self:RecordSelectLevelIdsCache(levelIds)
end

--- 获取缓存的选关Id列表
---@return number[]
function XDlcRelinkControl:GetCachedSelectLevelIds()
    if not self.CurSelectLevelIds then
        self.CurSelectLevelIds = self:GetSelectLevelIdsCache()
    end
    return self.CurSelectLevelIds
end

--- 获取当前生效的匹配子模式
function XDlcRelinkControl:GetCurrentRoomSubMode()
    -- 备战流程使用备战子模式
    if self:IsInPrepProcess() then
        return self:GetPrepSubMode()
    end

    -- 教学关未通关时强制训练子模式
    if not self:IsTeachingLevelPass() then
        return XEnumConst.DlcRelink.RoomSubMode.Training
    end

    if XMVCA.XDlcRoom:IsInRoom() then
        ---@type XDlcRoomData
        local roomData = XMVCA.XDlcRoom:GetRoomData()
        return roomData and roomData:GetSubMode() or XEnumConst.DlcRelink.RoomSubMode.Casual
    end

    -- 选择教学/训练关时是训练子模式
    local levelIds = self:GetCachedSelectLevelIds()
    local selectedLevelId = levelIds and levelIds[1] or 0
    if self:IsTutorialLevel(selectedLevelId) then
        return XEnumConst.DlcRelink.RoomSubMode.Training
    end
    return XEnumConst.DlcRelink.RoomSubMode.Casual
end

--- 当前是否为普通匹配子模式
function XDlcRelinkControl:IsCasualRoomSubMode()
    return self:GetCurrentRoomSubMode() == XEnumConst.DlcRelink.RoomSubMode.Casual
end

--- 当前是否为终局Rank匹配子模式
function XDlcRelinkControl:IsRankRoomSubMode()
    return self:GetCurrentRoomSubMode() == XEnumConst.DlcRelink.RoomSubMode.Rank
end

--- 当前是否为教学/训练关子模式
function XDlcRelinkControl:IsTrainingRoomSubMode()
    return self:GetCurrentRoomSubMode() == XEnumConst.DlcRelink.RoomSubMode.Training
end

--- 获取当前选择的关卡Id列表
---@param isIncludeHidden boolean|nil 是否保留终盘Rank隐藏关卡，默认过滤
---@return number[]
function XDlcRelinkControl:GetCurrentSelectLevelIds(isIncludeHidden)
    -- 备战流程中关卡已锁定：终盘Rank取本局节点关卡列表
    if self:IsInPrepProcess() and self:GetPrepSubMode() == XEnumConst.DlcRelink.RoomSubMode.Rank then
        return self:GetFinalRankingPrepLevelIds(not isIncludeHidden)
    end

    -- 教学关未通关时强制打教学关
    if not self:IsTeachingLevelPass() then
        local teachingLevelId = self:GetTeachingLevelId()
        if XTool.IsNumberValid(teachingLevelId) then
            return { teachingLevelId }
        end
    end

    if XMVCA.XDlcRoom:IsInRoom() then
        ---@type XDlcRoomData
        local roomData = XMVCA.XDlcRoom:GetRoomData()
        return roomData and roomData:GetPreferredLevelIds() or {}
    end

    local levelIds = self:GetCachedSelectLevelIds()
    return levelIds or {}
end

--- 获取等级通关时间
function XDlcRelinkControl:GetLevelFinishTime(levelId)
    return self._Model:GetLevelFinishTime(levelId)
end

--- 获取等级通关次数
function XDlcRelinkControl:GetLevelPassCount(levelId)
    return self._Model:GetLevelPassCount(levelId)
end

--- 检查等级是否解锁
function XDlcRelinkControl:CheckLevelUnlock(levelId)
    return self._Model:CheckLevelUnlock(levelId)
end

--- 检查等级是否通关
function XDlcRelinkControl:CheckLevelPassed(levelId)
    return self._Model:CheckLevelPassed(levelId)
end

--- 是否教学/训练关
function XDlcRelinkControl:IsTutorialLevel(levelId)
    if not XTool.IsNumberValid(levelId) then
        return false
    end
    return self:GetChapterIsTutorial(self:GetLevelChapterId(levelId))
end

--- 常规掉落提升是否可用（关卡解锁、通关、提升次数>0、提升掉落配置存在）
function XDlcRelinkControl:IsCasualDropUpActive(levelId)
    if not XTool.IsNumberValid(levelId) then
        return false
    end
    if not self:CheckLevelPassed(levelId) then
        return false
    end
    if self:GetCasualDropUpTimes() <= 0 then
        return false
    end
    local upDropIds = self:GetLevelUpDropIds(levelId)
    if XTool.IsTableEmpty(upDropIds) then
        return false
    end
    return true
end

--- 获取当前关卡锁定的角色配置Id
function XDlcRelinkControl:GetLockCharacterConfigId()
    local levelIds = self:GetCurrentSelectLevelIds()
    local levelId = levelIds and levelIds[1] or 0
    if not XTool.IsNumberValid(levelId) then
        return 0
    end
    return self:GetLevelLockCharacterId(levelId)
end

--- 获取当前关卡锁定的角色Id
function XDlcRelinkControl:GetCurLevelLockCharacterId()
    local lockCharacterConfigId = self:GetLockCharacterConfigId()
    if not XTool.IsNumberValid(lockCharacterConfigId) then
        return 0
    end
    return self:GetCharacterIdByConfigId(lockCharacterConfigId)
end

--- 当前关卡是否存在锁定角色
function XDlcRelinkControl:IsCurLevelCharacterLocked()
    return XTool.IsNumberValid(self:GetCurLevelLockCharacterId())
end
--endregion

--region 表情相关

--- 获取表情轮盘Id列表
function XDlcRelinkControl:GetEmojiWheelIds()
    return self._Model:GetEmojiWheelIds()
end

--- 获取指定类型的表情轮盘Id列表
function XDlcRelinkControl:GetEmojiWheelIdsByType(wheelType)
    local configs = self._Model:GetTextEmojiConfigs()
    if XTool.IsTableEmpty(configs) then
        return {}
    end

    local wheelIds = {}
    for id, config in pairs(configs) do
        if config.Type == wheelType and (config.DefaultCanUse or not XTool.IsNumberValid(config.EmojiId) or XDataCenter.ChatManager.IsEmojiValid(config.EmojiId)) then
            table.insert(wheelIds, id)
        end
    end
    table.sort(wheelIds, function(a, b)
        return a < b
    end)
    return wheelIds
end

--endregion

--region 商店任务相关

--- 获取指定类型的商店任务配置Id列表
function XDlcRelinkControl:GetShopTaskConfigIdsByType(type)
    local configs = self._Model:GetShopTaskConfigs()
    if XTool.IsTableEmpty(configs) then
        return {}
    end

    local ids = {}
    for _, config in pairs(configs) do
        if config.Type == type then
            table.insert(ids, config.Id)
        end
    end
    table.sort(ids, function(a, b)
        return a < b
    end)
    return ids
end

--- 获取第一个未完成的任务Id
function XDlcRelinkControl:GetFirstUnCompleteTaskId()
    local ids = self:GetShopTaskConfigIdsByType(XEnumConst.DlcRelink.ShopTaskType.Task)
    if XTool.IsTableEmpty(ids) then
        return 0
    end

    for _, id in ipairs(ids) do
        local params = self:GetShopTaskParamId(id)
        local taskTimelineId = params and params[1] or 0
        if XTool.IsNumberValidEx(taskTimelineId) then
            local taskDataList = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(taskTimelineId)
            if not XTool.IsTableEmpty(taskDataList) then
                for _, taskData in ipairs(taskDataList) do
                    local taskId = taskData.Id
                    if taskData and taskData.State ~= XDataCenter.TaskManager.TaskState.Finish then
                        return taskId
                    end
                end
            end
        end
    end
    return 0
end

--endregion

--region 展示关卡掉落相关
--- 获取关卡首通奖励列表
function XDlcRelinkControl:GetShowLevelFirstRewardGoods(levelId)
    if not XTool.IsNumberValid(levelId) then
        return {}, {}
    end

    local rewardGoods = {}
    -- 1.货币
    local firstCoin = self:GetLevelFirstCoin(levelId)
    if firstCoin > 0 then
        table.insert(rewardGoods, XRewardManager.CreateRewardGoods(XDataCenter.ItemManager.ItemId.DlcRelinkStoreCoin, firstCoin))
    end
    -- 2.金币
    local firstGold = self:GetLevelFirstGold(levelId)
    if firstGold > 0 then
        table.insert(rewardGoods, XRewardManager.CreateRewardGoods(XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin, firstGold))
    end
    -- 3.首通掉落（按品质降序，同品质Id升序）
    local firstShowGroupId = self:GetLevelFirstShowGroupId(levelId)
    local showDropIds = self:SortShowDropIds(self:GetShowDropIdsByGroupId(firstShowGroupId))
    return rewardGoods, showDropIds
end

--- 获取关卡普通掉落列表
function XDlcRelinkControl:GetShowLevelRewardGoods(levelId)
    if not XTool.IsNumberValid(levelId) then
        return {}, {}
    end

    local rewardGoods = {}
    -- 1.货币
    local coinCount = self:GetLevelCoin(levelId)
    if coinCount > 0 then
        table.insert(rewardGoods, XRewardManager.CreateRewardGoods(XDataCenter.ItemManager.ItemId.DlcRelinkStoreCoin, coinCount))
    end
    -- 2.金币
    local goldCount = self:GetLevelGold(levelId)
    if goldCount > 0 then
        table.insert(rewardGoods, XRewardManager.CreateRewardGoods(XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin, goldCount))
    end
    -- 3.普通掉落（按品质降序，同品质Id升序）
    local showGroupId = self:GetLevelShowGroupId(levelId)
    local showDropIds = self:SortShowDropIds(self:GetShowDropIdsByGroupId(showGroupId))
    return rewardGoods, showDropIds
end
--endregion

--region 房间相关
function XDlcRelinkControl:OnBeginMatching()
    self:OpenMatchingUi()
end

--- 打开匹配中界面，与备战倒计时浮层串行
function XDlcRelinkControl:OpenMatchingUi()
    -- 排队期间可能已取消匹配/匹配成功，出队时二次校验，返回false让队列跳过
    self.UiQueue:OpenWithCheck("UiDlcRelinkMatching", function()
        return XMVCA.XDlcRoom:IsMatching()
    end)
end

function XDlcRelinkControl:OnCancelMatching()
    ---@type XUiDlcRelinkMatching
    local luaUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkMatching")
    if luaUi then
        luaUi:OnClose()
    end
end

function XDlcRelinkControl:OnPlayerEnterRoom(playerId)
    if not XMVCA.XDlcRoom:IsInRoom() then
        return
    end
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team or not team:IsSelfLeader() then
        return
    end
    local member = team and team:GetMemberById(playerId)
    if member then
        local playerName = member:GetName()
        local msg = string.format(self:GetClientConfig("PlayerEnterRoomTips"), playerName)
        self:OpenCommonLeftTipDialog(msg)
    end
end

--- 玩家收到邀请处理
function XDlcRelinkControl:OnReceiveInvite()
    -- 引导中不处理邀请
    if XDataCenter.GuideManager.CheckIsInGuide() then
        return
    end
    -- 备战流程中不处理邀请
    if self:IsInPrepProcess() then
        return
    end
    -- 只在房间界面处理邀请
    if not XLuaUiManager.IsUiShow("UiDlcRelinkRoom") then
        return
    end
    ---@type XUiDlcRelinkRoom
    local roomUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkRoom")
    if not roomUi or roomUi:IsLoading() then
        return
    end
    XMVCA.XDlcRoom:CheckReceiveInvitation()
end

--- 匹配加载失败处理
function XDlcRelinkControl:OnMateLoadFail()
    self._Model:ClearPrepRoomData()
    self:ClosePrepCountDownUi()
    self:CommonRunRelinkRoomUiHandle(self:GetClientConfig("LoadingReturnRoomTips"), nil, true)
end

function XDlcRelinkControl:IsRoomWaitingForFight()
    local team = XMVCA.XDlcRoom:GetTeam()
    return team and team:HasInGameMember()
end

--- UI界面Awake
function XDlcRelinkControl:OnUiAwake(evt, args)
    if not XMVCA.XDlcRoom:IsInRoom() then
        return
    end
    local uiName = self:_GetUiNameByEventArgs(args)
    if not uiName or not self.PreparingStateUiNameDict[uiName] then
        return
    end
    self.PreparingStateUiCount = self.PreparingStateUiCount + 1
    -- 已准备房员不显示备战中，但仍计数以配对界面关闭。
    if self.PreparingStateUiCount == 1 and not XMVCA.XDlcRoom:IsSelfReady() then
        XMVCA.XDlcRoom:ReqSetShowState(XEnumConst.DlcRoom.PlayerShowState.Preparing)
    end
end

--- UI界面Destroy
function XDlcRelinkControl:OnUiDestroy(evt, args)
    if not XMVCA.XDlcRoom:IsInRoom() then
        return
    end
    local uiName = self:_GetUiNameByEventArgs(args)
    if not uiName or not self.PreparingStateUiNameDict[uiName] then
        return
    end
    self.PreparingStateUiCount = self.PreparingStateUiCount - 1
    -- 全部备战UI关闭后，恢复玩家状态为正常
    if self.PreparingStateUiCount <= 0 then
        self.PreparingStateUiCount = 0
        XMVCA.XDlcRoom:ReqSetShowState(XEnumConst.DlcRoom.PlayerShowState.Normal)
    end
end

--- 从UI事件参数中获取UI名称
function XDlcRelinkControl:_GetUiNameByEventArgs(args)
    local ui = args and args[0]
    return ui and ui.UiData and ui.UiData.UiName or nil
end

--- 检查是否可以同步数据到匹配服务器
function XDlcRelinkControl:AbleSyncDataToMatchServer()
    if XMVCA.XDlcRoom:IsMatching() then
        self:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return false
    end
    if XMVCA.XDlcRoom:IsSelfReady() then
        self:OpenCommonTipCode(XCode.RelinkPlayerIsReady)
        return false
    end
    if self:IsPrepLocked() then
        self:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return false
    end
    return true
end

--- 通用返回主界面处理
function XDlcRelinkControl:CommonRunMainUiHandle()
    local isNotDialogTip = true
    if XMVCA.XDlcRoom:IsInRoom() then
        local team = XMVCA.XDlcRoom:GetTeam()
        if team then
            isNotDialogTip = team:GetMemberAmount() == 1
        end
    else
        if XMVCA.XDlcRoom:IsMatching() then
            isNotDialogTip = false
        end
    end
    XLuaUiManager.RunMain(isNotDialogTip)
end

--- 通过返回Relink房间界面处理
function XDlcRelinkControl:CommonRunRelinkRoomUiHandle(tipContent, callback, isCreateRoom)
    local function openRoomCallback()
        if not string.IsNilOrEmpty(tipContent) then
            self:OpenCommonTipMsg(tipContent)
        end
        if callback then
            callback()
        end
    end

    -- 不在房间时按需创建房间（创建成功后由房间流程打开房间界面）
    if isCreateRoom and not XMVCA.XDlcRoom:IsInRoom() then
        local worldId = self._Model:GetActivityWorldId()
        if not XTool.IsNumberValid(worldId) then
            XLog.Error("XDlcRelinkControl:CommonRunRelinkRoomUiHandle worldId is invalid")
            return
        end
        XMVCA.XDlcRoom:CreateRoom(worldId, 0, 1, true)
        openRoomCallback()
        return
    end

    local roomUiName = "UiDlcRelinkRoom"
    if XLuaUiManager.IsStackUiOpen(roomUiName) then
        XLuaUiManager.CloseAllUpperUiWithCallback(roomUiName, openRoomCallback)
    else
        XLuaUiManager.OpenWithCallback(roomUiName, openRoomCallback)
    end
end

--- 检查当前队伍职业是否合理
---@param team XDlcTeam 队伍对象
---@param levelId number 关卡Id
---@return boolean, number[] 是否合理, 缺少的职业列表
function XDlcRelinkControl:CheckTeamOccupationRational(team, levelId)
    if not team then
        return false, {}
    end

    local trueOccupationList
    if levelId == XEnumConst.DlcRelink.FinalRankingHiddenLevelId then
        -- 隐藏关卡默认需要全部三种职业
        trueOccupationList = self.HiddenLevelRequiredOccupation
    else
        trueOccupationList = self:GetLevelTrueOccupations(levelId)
    end
    if XTool.IsTableEmpty(trueOccupationList) then
        return true, {}
    end

    -- 收集队伍中已有的职业类型
    local occupationMap = {}
    local amount = team:GetMemberNumber()
    for pos = 1, amount do
        local member = team:GetMember(pos)
        if member and not member:IsEmpty() then
            local occupationType = self:GetCharacterOccupationType(member:GetCharacterId(), member:GetStyleType())
            occupationMap[occupationType] = true
        end
    end

    -- 检查缺失的职业类型
    local lackOccupationList = {}
    for _, occupationType in ipairs(trueOccupationList) do
        if not occupationMap[occupationType] then
            table.insert(lackOccupationList, occupationType)
        end
    end

    return #lackOccupationList == 0, lackOccupationList
end

--- 检查当前队伍角色评分是否合理
---@param team XDlcTeam 队伍对象
---@param abilityLimit number 角色评分限制（装备评分 + 天赋评分）
---@return boolean 是否合理
function XDlcRelinkControl:CheckTeamCharacterScoreRational(team, abilityLimit)
    if not team then
        return false
    end

    local amount = team:GetMemberNumber()
    for pos = 1, amount do
        local member = team:GetMember(pos)
        if member and not member:IsEmpty() then
            local characterScore = member:GetRelinkTotalScore()
            if characterScore < abilityLimit then
                return false
            end
        end
    end
    return true
end

--- 队伍中是否存在与房主段位不同的成员（存在时禁止开启精确匹配），段位无效时同样禁止开启
---@return boolean
function XDlcRelinkControl:HasDiffRankMemberInTeam()
    if not XMVCA.XDlcRoom:IsInRoom() then
        return false
    end

    local team = XMVCA.XDlcRoom:GetTeam()
    if not team then
        return false
    end

    local leaderMember = team:GetLeaderMember()
    if not leaderMember or leaderMember:IsEmpty() then
        return false
    end

    local leaderRankId = leaderMember:GetRelinkFinalRankingId()
    if leaderRankId <= 0 then
        return true
    end

    local amount = team:GetMemberNumber()
    for pos = 1, amount do
        local member = team:GetMember(pos)
        if member and not member:IsEmpty() then
            if member:GetRelinkFinalRankingId() ~= leaderRankId then
                return true
            end
        end
    end
    return false
end

--- 是否可以打开其他功能界面：匹配中/等待战斗中/准备中/备战中 不可打开
function XDlcRelinkControl:CheckCanOpenOtherFunction()
    if self:IsRoomWaitingForFight() then
        self:OpenCommonTipText("RoomWaitingForFightTips")
        return false
    end
    if XMVCA.XDlcRoom:IsMatching() then
        self:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return false
    end
    if XMVCA.XDlcRoom:IsSelfReady() then
        self:OpenCommonTipCode(XCode.RelinkPlayerIsReady)
        return false
    end
    if self:IsInPrepProcess() then
        self:OpenCommonTipText("PlayerInfoInPreparing")
        return false
    end
    return true
end
--endregion

--region 房间设置
--- 是否需要匹配队友，新建房间默认开启，不在房间内时按默认开启处理
function XDlcRelinkControl:IsNeedMatchTeammate()
    ---@type XDlcRoomData
    local roomData = XMVCA.XDlcRoom:GetRoomData()
    if not roomData then
        return true
    end
    return roomData:IsNeedMatchTeammate()
end

--- 精确匹配是否开启
function XDlcRelinkControl:IsFinalRankingExactMatchEnabled()
    ---@type XDlcRoomData
    local roomData = XMVCA.XDlcRoom:GetRoomData()
    return roomData and roomData:IsFinalRankingExactMatch() or false
end
--endregion

--region 通用弹框

--- 获取通用提示弹框不再提示状态
function XDlcRelinkControl:GetCommonTipNoRemind(tipsKey)
    return self._Model.CommonTipNoRemindMap[tipsKey]
end

--- 设置通用提示弹框不再提示状态
function XDlcRelinkControl:SetCommonTipNoRemind(tipsKey, isNoRemind)
    self._Model.CommonTipNoRemindMap[tipsKey] = isNoRemind
end

--- 打开通用提示弹框
---@param title string 标题
---@param content string 内容
---@param closeCallback function 关闭回调
---@param sureCallback function 确认回调
---@param extraData { ConfirmText:string, CancelText:string, NoRemindText:string, TipsKey:string, DefaultNoRemind:boolean } 额外数据
function XDlcRelinkControl:OpenCommonTipDialog(title, content, closeCallback, sureCallback, extraData)
    if string.IsNilOrEmpty(title) or string.IsNilOrEmpty(content) then
        return
    end

    extraData = extraData or {}
    local tipsKey = extraData.TipsKey

    if not string.IsNilOrEmpty(tipsKey) then
        local isNoRemind = self:GetCommonTipNoRemind(tipsKey)
        if isNoRemind then
            if sureCallback then
                sureCallback()
            end
            return
        end
        extraData.NoRemindCallback = function(isValue)
            self:SetCommonTipNoRemind(tipsKey, isValue)
        end
        if extraData.DefaultNoRemind == nil then
            extraData.DefaultNoRemind = false
        end
    end

    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, XLuaAudioManager.UiBasicsMusic.Tip_Big)
    XLuaUiManager.Open("UiDlcRelinkPopupCommon", title, content, closeCallback, sureCallback, extraData)
end

--- 打开左上角提示弹框
function XDlcRelinkControl:OpenCommonLeftTipDialog(content)
    if string.IsNilOrEmpty(content) then
        return
    end
    XLuaUiManager.OpenWithCallback("UiDlcRelinkToastCommonSmall", function(ui)
        ui.UiProxy.UiLuaTable:Refresh(content)
    end)
end

--- 打开左上角提示弹框通过Key
function XDlcRelinkControl:OpenCommonLeftTipDialogByKey(key, index)
    if string.IsNilOrEmpty(key) then
        return
    end
    local content = self:GetClientConfig(key, index)
    self:OpenCommonLeftTipDialog(content)
end

--- 打开通用提示消息弹框
function XDlcRelinkControl:OpenCommonTipMsg(msg, type, cb, hideCloseMark, hideUnderlineInfo)
    if string.IsNilOrEmpty(msg) then
        XLog.Error("XDlcRelinkControl:OpenCommonTipMsg msg is nil or empty")
        return
    end

    if not type then
        type = XUiManager.UiTipType.Tip
    end
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, XLuaAudioManager.UiBasicsMusic.Tip_small)
    XLuaUiManager.Open("UiDlcRelinkToastCommon", msg, type, cb, hideCloseMark, hideUnderlineInfo)
end

function XDlcRelinkControl:OpenCommonTipText(key, index, type)
    if string.IsNilOrEmpty(key) then
        return
    end
    local msg = self:GetClientConfig(key, index)
    self:OpenCommonTipMsg(msg, type)
end

function XDlcRelinkControl:OpenCommonTipSuccess(msg, cb, hideCloseMark)
    self:OpenCommonTipMsg(msg, XUiManager.UiTipType.Success, cb, hideCloseMark)
end

function XDlcRelinkControl:OpenCommonTipError(msg)
    self:OpenCommonTipMsg(msg, XUiManager.UiTipType.Wrong)
end

function XDlcRelinkControl:OpenCommonTipCode(code, ...)
    local text = CS.XTextManager.GetCodeText(code, ...)
    if code == XCode.Success then
        self:OpenCommonTipSuccess(text)
    else
        self:OpenCommonTipError(text)
    end
end

--endregion

--region 结算相关

-- 获取结算缓存数据
function XDlcRelinkControl:GetSettlementCacheData()
    return self._Model.SettlementCacheData or {}
end

-- 设置结算缓存关卡数据
function XDlcRelinkControl:SetSettlementCacheLevelData(levelId)
    self._Model.SettlementCacheData = self._Model.SettlementCacheData or {}
    self._Model.SettlementCacheData.LevelId = levelId
    self._Model.SettlementCacheData.IsPassed = self:CheckLevelPassed(levelId)
end

-- 检查结算缓存关卡数据是否为首次通关
function XDlcRelinkControl:CheckSettlementCacheLevelFirstPass(levelId)
    local cacheData = self:GetSettlementCacheData()
    local isValid = cacheData and XTool.IsNumberValid(cacheData.LevelId) and cacheData.LevelId == levelId
    return isValid and not cacheData.IsPassed and self:CheckLevelPassed(levelId) or false
end

--endregion

--region 网络切换提示

function XDlcRelinkControl:CheckNeedPopWifiTips()
    -- 有引导时不弹
    if XDataCenter.GuideManager.CheckIsInGuide() then
        return
    end

    local isWifi = CS.XNetworkReachability.IsViaLocalArea()

    -- 当前网络连接wifi或者不需要提示则跳过
    if isWifi or not self._Model:CheckNeedPopWifiTips() then
        return
    end
    local title = self:GetClientConfig("TipTitle")
    local data = self:GetClientConfig("WifiSwitchTips")

    -- 只弹提示, 确认和取消都不需要其他动作
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, XLuaAudioManager.UiBasicsMusic.Tip_Big)
    XLuaUiManager.OpenWithCloseCallback("UiDlcRelinkPopupCommon", function()
        if self._Model then
            self._Model:ClearWifiTipsPopMark()
        end
    end, title, data)
end

--endregion

--region 战斗称号

function XDlcRelinkControl:GetBattleTitleIdsByCustomData(customDatas, ownPlayerId)
    if not customDatas then
        return
    end

    local cfgs = self._Model:GetMedalTagConfigs()

    local battleTitleIdMap = {}
    local player2Data = {}

    if cfgs then
        -- 遍历规则要求：
        -- 配置上Id按照连续流水配，并且高级的在低级的后面
        -- 这样才能确保按顺序遍历，且高级称号能够覆盖掉低级称号
        for _, v in pairs(cfgs) do
            local isSatisfy = true

            if not XTool.IsTableEmpty(v.CompareKeys) then
                for index, key in pairs(v.CompareKeys) do
                    local targetVal = v.CompareValues[index] or 0
                    local opType = v.CompareTypes[index] or 0

                    if not self:_CheckResult(customDatas, key, opType, targetVal, ownPlayerId, player2Data) then
                        isSatisfy = false
                        break
                    end
                end
            end

            if isSatisfy then
                battleTitleIdMap[v.Id] = true

                if not XTool.IsTableEmpty(v.CoverIds) then
                    for _, coverId in pairs(v.CoverIds) do
                        battleTitleIdMap[coverId] = nil
                    end
                end
            end
        end
    end

    -- 转成列表
    local list

    if not XTool.IsTableEmpty(battleTitleIdMap) then
        list = {}

        for id, _ in pairs(battleTitleIdMap) do
            table.insert(list, id)
        end

        -- 按照Id降序排序
        table.sort(list, function(a, b)
            local aCfg = self._Model:GetMedalTagConfig(a)
            local bCfg = self._Model:GetMedalTagConfig(b)

            local aPriority = aCfg and aCfg.Priority or 0
            local bPriority = bCfg and bCfg.Priority or 0

            return aPriority > bPriority
        end)

        local curCount = XTool.GetTableCount(list)
        local maxCount = self._Model:GetClientConfigBattleSettleShowTitleMaxCount()

        if curCount > maxCount then
            for i = maxCount + 1, curCount do
                list[i] = nil
            end
        end
    end

    return list
end

---@param player2ValueData table<number, number> @用于table复用的对象，存的是各个玩家用于比较的值
function XDlcRelinkControl:_CheckResult(customDatas, key, opType, rightVal, ownPlayerId, player2ValueData)
    local customData = customDatas[ownPlayerId]
    local ownReocrd = customData and customData.Dict or {}
    local leftValue = ownReocrd[key] or 0

    local totalValue = 0
    local maxValue = 0
    local minValue = math.maxinteger
    local leftPercentValue = leftValue

    local leftValOp = math.floor((math.fmod(opType, 100)))

    player2ValueData = player2ValueData or {}


    -- 默认收集所有玩家该key的总值和上下限
    for playerId, v in pairs(customDatas) do
        if v.Dict then
            local val = v.Dict[key] or 0

            totalValue = totalValue + val

            if val > maxValue then
                maxValue = val
            end

            if val < minValue then
                minValue = val
            end

            player2ValueData[playerId] = val
        else
            player2ValueData[playerId] = 0
        end
    end

    -- 判断是否需要对左操作数进行处理
    -- 后续扩展时从最大的十位数开始向下依次判断
    if leftValOp >= self.SettleTitleCompareType.PercentInMembers then
        -- 需要将各个玩家该key值转换为比例数
        if totalValue > 0 then
            -- 配置表整型，比例数*100
            for playerId, _ in pairs(customDatas) do
                player2ValueData[playerId] = player2ValueData[playerId] / totalValue * 100
            end
            leftPercentValue = player2ValueData[ownPlayerId] or 0
        end
    end

    -- 获取表示比较运算符的部分
    local compareOp = opType

    if compareOp >= 100 then
        compareOp = math.fmod(compareOp, 100)
    end

    if compareOp >= 10 then
        compareOp = math.fmod(compareOp, 10)
    end

    -- 判断是否有特殊的判断
    if opType >= self.SettleTitleCompareType.AllMembersCompareWithOr then
        -- 判断全员中任意值是否满足运算
        for _, value in pairs(player2ValueData) do
            if self:_CheckCompareResult(value, compareOp, rightVal) then
                return true
            end
        end

        -- 没有值或不满足
        return false
    elseif opType >= self.SettleTitleCompareType.AllMembersCompareWithAnd then
        -- 没有值则不满足
        if XTool.IsTableEmpty(player2ValueData) then
            return false
        end

        -- 判断全员中所有值是否满足运算
        for _, value in pairs(player2ValueData) do
            if not self:_CheckCompareResult(value, compareOp, rightVal) then
                return false
            end
        end

        return true

    elseif opType >= self.SettleTitleCompareType.MinInMembers then
        -- 如果全都是0的话则不生效
        if maxValue == 0 and minValue == 0 then
            return false
        end

        return leftValue <= minValue
    elseif opType >= self.SettleTitleCompareType.MaxInMembers then
        -- 如果全都是0的话则不生效
        if maxValue == 0 and minValue == 0 then
            return false
        end

        return leftValue >= maxValue
    else
        -- 右侧变量初始化时已经赋值为leftValue，如果没有经过百分比处理，这里不影响数值
        leftValue = leftPercentValue

        return self:_CheckCompareResult(leftValue, compareOp, rightVal)
    end
end

function XDlcRelinkControl:_CheckCompareResult(leftVal, opType, rightVal)
    if opType == self.SettleTitleCompareType.Bigger then
        return leftVal > rightVal
    elseif opType == self.SettleTitleCompareType.BiggerEquals then
        return leftVal >= rightVal
    elseif opType == self.SettleTitleCompareType.Equals then
        return leftVal == rightVal
    elseif opType == self.SettleTitleCompareType.Smaller then
        return leftVal < rightVal
    elseif opType == self.SettleTitleCompareType.SmallerEquals then
        return leftVal <= rightVal
    end

    return false
end

---@param customData table<any, any>
function XDlcRelinkControl:GetFixedScore(customData)
    local score = 0

    local battleReocrd = customData and customData.Dict or nil

    if not XTool.IsTableEmpty(battleReocrd) then
        for key, value in pairs(battleReocrd) do
            local fixedVal = self:GetFixedValue(key, value)

            score = score + fixedVal
        end
    end

    return math.ceil(score)
end

function XDlcRelinkControl:GetFixedValue(key, value)
    if not XTool.IsNumberValidEx(value) then
        return 0
    end

    local factorCfg = self._Model:GetDlcRelinkSummaryFactorConfig(key, true)

    if factorCfg then
        local factor = factorCfg.Factor or 0

        return value * factor
    else
        -- 没有配置视为不计入分数
        return 0
    end
end

--endregion

--region 点赞相关

--- 获取玩家被点赞次数
---@param playerId number 玩家Id
function XDlcRelinkControl:GetPlayerLikeCount(playerId)
    if not self._Model.LikeInfoCache then
        return 0
    end

    local count = 0
    for _, toPlayerMap in pairs(self._Model.LikeInfoCache) do
        if toPlayerMap and toPlayerMap[playerId] then
            count = count + 1
        end
    end
    return count
end

--- 清理点赞缓存数据
function XDlcRelinkControl:ClearLikeInfoCache()
    self._Model.LikeInfoCache = nil
end

--endregion

--region 排行榜相关
function XDlcRelinkControl:UpdateFinalRankingQueryRankData(rankData)
    if not rankData then
        self.FinalRankingQueryRankData = nil
        return
    end
    self.FinalRankingQueryRankData = rankData
end

--- 排行榜总队伍数
function XDlcRelinkControl:GetFinalRankingQueryRankTotalCount()
    if not self.FinalRankingQueryRankData then
        return 0
    end
    return self.FinalRankingQueryRankData.TotalCount or 0
end

---@return XDlcRelinkFinalRankingRankTeamInfo[]
function XDlcRelinkControl:GetFinalRankingQueryRankTeamInfos()
    if not self.FinalRankingQueryRankData then
        return {}
    end
    return self.FinalRankingQueryRankData.RankTeamInfos or {}
end

---@return XDlcRelinkFinalRankingRankTeamInfo
function XDlcRelinkControl:GetFinalRankingQueryRankMyTeamInfo()
    if not self.FinalRankingQueryRankData then
        return nil
    end
    return self.FinalRankingQueryRankData.SelfTopRankTeamInfos or nil
end

--- 自己的排行榜名次
function XDlcRelinkControl:GetFinalRankingQueryRankMyRank()
    if not self.FinalRankingQueryRankData then
        return 0
    end
    return self.FinalRankingQueryRankData.SelfRank or 0
end
--endregion

--region Loading提示
--- 从指定分组随机取一条Loading提示文本
function XDlcRelinkControl:GetRandomLoadingTips(tipsGroup)
    local configs = self._Model:GetLoadingTipsConfigsByGroup(tipsGroup)
    if XTool.IsTableEmpty(configs) then
        return ""
    end
    local index = math.random(1, #configs)
    return configs[index].Desc or ""
end
--endregion

--region 埋点相关
--- 记录本局自身贡献分。
---@param resultData XDlcFightResultData
---@param relinkSettleResult XDlcRelinkSettleResult
function XDlcRelinkControl:RecordSettlementContributionScore(resultData, relinkSettleResult)
    local settleResults = relinkSettleResult and relinkSettleResult.SettleResults
    if not resultData or not settleResults then
        return
    end

    for _, playerSettleResult in pairs(settleResults) do
        if playerSettleResult.PlayerId == XPlayer.Id then
            local customData = resultData.CustomData
            local dict = {
                s_group_uid = resultData.FightUid,
                character_id = playerSettleResult.CharacterId,
                fixedScore = self:GetFixedScore(customData and customData[playerSettleResult.PlayerId]),
            }
            if XMain.IsWindowsEditor then
                CS.XRecord.RecordTest(dict, "1000056", "DlcRelinkSettlementContributionScore")
            else
                CS.XRecord.Record(dict, "1000056", "DlcRelinkSettlementContributionScore")
            end
            return
        end
    end
end
--endregion

return XDlcRelinkControl

---@class XDlcRelinkEquipFilterCache
---@field ReformedType number 改造类型，0 未选择，1 已改造，2 未改造
---@field EquipQuality number 装备品质 对应 XEnumConst.DlcRelink.EquipQualityType
---@field EquipDiscard number 装备弃用状态，0 未选择，1 已弃置，2 未弃置
---@field FactorIds table<number> 词条Id列表

---@class XDlcRelinkSettlementCache
---@field LevelId number 关卡Id
---@field IsPassed boolean 关卡是否已通关

---@class XDlcRelinkFinalRankingQueryRank
---@field TotalCount number 排行榜总队伍数
---@field RankTeamInfos XDlcRelinkFinalRankingRankTeamInfo[]
---@field SelfTopRankTeamInfos XDlcRelinkFinalRankingRankTeamInfo
---@field SelfRank number 个人数据排名

---@class XDlcRelinkFriend 好友信息
---@field Id number 玩家Id
---@field Name string 玩家名
---@field Level number 玩家等级
---@field IsOnline boolean 是否在线
---@field LastLoginTime number 最后登录时间
---@field CurrHeadPortraitId number 当前头像Id
---@field CurrHeadFrameId number 当前头像框Id
---@field DlcMultiplayerTitle number Dlc联机称号Id
---@field FriendExp number 亲密度

---@class XDlcRelinkLevelUpPreview 升级预览
---@field CurLevel number 升级前等级
---@field CurExp number 升级前经验
---@field AddExp number 本次置入经验
---@field PreviewLevel number 预计提升后等级
---@field PreviewExp number 预计提升后当前经验
---@field IsMax boolean 当前等级是否已满级
---@field IsLevelUp boolean 是否触发升级
---@field IsMaxAfter boolean 升级后是否满级
---@field GainedTalentPoint number 本次累计获得天赋点
---@field CurNeedExp number 升级前等级升下一级所需经验

---@class XDlcRelinkEquipAbsorbMaterialEnhance 辅料为装备吸收带来的加成
---@field AbsorbDoubleProbabilityEnhance number 双词条概率加成，万分比
---@field FactorLevelUpProbability number 词条等级提升概率
---@field FactorLevelUp number 词条额外提升等级，-1说明提升到最大
---@field InheritSlotNum number 可以主动选择几个词条槽位进行继承
---@field IsResetFactorLevel boolean 是否重置词条等级

---@class XDlcRelinkConditionalFactor
---@field FactorId number 词条Id
---@field Level number 词条等级
---@field SecondFactors XDlcRelinkEquipAttribute[]|nil 子词条列表

---@class XDlcRelinkAttributeSnapshot
---@field CharacterId number 角色Id
---@field CharacterAttributes table<string, number> 角色基础属性
---@field LevelAttributes table<string, number> 角色等级属性
---@field TalentAttributes table<string, table<number, number>> 激活天赋属性（key: 属性名, value: { [属性类型] = 值 }）
---@field EquipAttributeMap table<number, { FactorId:number, CurLevel:number }> 装备属性映射（含子词条，条件词条已解析）
---@field ConditionalFactorList XDlcRelinkConditionalFactor[] 条件词条列表
---@field BaseAttributeDict table<string, XDlcRelinkTotalAttribute> 无条件总属性字典（条件词条的判定依据）
---@field TotalAttributeDict table<string, XDlcRelinkTotalAttribute> 最终总属性字典（含满足条件的词条）
---@field TotalAttributeList XDlcRelinkTotalAttribute[] 总属性列表
---@field TotalValueMap table<string, number> 属性名 → 值合计
---@field DisplayFactorMap table<number, XDlcRelinkDisplayFactor> UI显示用词条映射（不含子词条）
---@field DisplayFactorList XDlcRelinkDisplayFactor[] UI显示用词条列表（按Order排序）

---@class XDlcRelinkTotalAttribute
---@field AttrStr string 属性名
---@field CharacterValue number 角色基础值
---@field LevelValue number 等级属性值
---@field TalentValue number 激活天赋属性值
---@field EquipValue number 装备属性值

---@class XDlcRelinkDisplayFactor UI显示用词条
---@field FactorId number 词条Id
---@field CurLevel number 词条等级
---@field IsUnlock boolean 条件词条是否满足生效条件（非条件词条恒为true）
---@field UnlockDesc string 未生效时的条件描述

---@class XDlcRoomRecruitInfo 房间招募信息
---@field NodeId string
---@field RoomId string
---@field Title string
---@field World number
---@field Level number
---@field CurNum number
---@field MaxNum number
---@field AbilityLimit number
---@field Version number
---@field SubMode number

---@class XDlcRelinkRecruitmentDraft
---@field Text string
---@field IsCustomText boolean
---@field SubMode number|nil 未选择时为 nil，普通模式的枚举值为 0
---@field LevelId number
---@field Score number
---@field ToWorld boolean
---@field ToGuild boolean
