local XDlcActivityAgency = require("XModule/XBase/XDlcActivityAgency")
local XDlcRelinkRoom = require("XModule/XDlcRelink/XEntity/XDlcRelinkRoom")
local XDlcRelinkWorldFight = require("XModule/XDlcRelink/XEntity/XDlcRelinkWorldFight")

--- 玩法房间界面，多条流程都要回到这里
local ROOM_UI_NAME = "UiDlcRelinkRoom"
--- 邀请弹窗界面
local INVITE_UI_NAME = "UiDlcRelinkPopupInvitation"
--- 创建玩法房间的固定入参：不指定关卡、出生点1、多人房间
local CREATE_ROOM_LEVEL_ID = 0
local CREATE_ROOM_BORN_POINT_ID = 1
local CREATE_ROOM_IS_MULTIPLAYER = true

---@class XDlcRelinkAgency : XDlcActivityAgency
---@field private _Model XDlcRelinkModel
local XDlcRelinkAgency = XClass(XDlcActivityAgency, "XDlcRelinkAgency")

function XDlcRelinkAgency:OnInit()
    self:ResetAll()
    self:DlcRegisterActivity()
end

--- 重置运行时状态
function XDlcRelinkAgency:ResetAll()
    self:DisposeWorld()
    self._IsWorldLaunched = false
    -- 抑制自动返回房间界面的标记
    self._IsSkipBackRoom = false
    -- 教学关战斗退出后是否需要创建房间
    self._IsNeedCreateRoomAfterFight = false
    self:ClearRecruitmentJoinContext()
end

function XDlcRelinkAgency:InitRpc()
    -- 实现服务器事件注册
    self:_AddDataRpc("NotifyDlcRelinkData", self.NotifyDlcRelinkData)
    self:_AddDataRpc("NotifyDlcRelinkNewEquip", self.NotifyDlcRelinkNewEquip)
    self:_AddDataRpc("NotifyDlcRelinkRemoveEquip", self.NotifyDlcRelinkRemoveEquip)
    self:_AddDataRpc("NotifyDlcRelinkEquipPreset", self.NotifyDlcRelinkEquipPreset)
    self:_AddDataRpc("NotifyDlcRelinkCharacterData", self.NotifyDlcRelinkCharacterData)
    self:_AddDataRpc("NotifyDlcRelinkDailyReset", self.NotifyDlcRelinkDailyReset)
    self:_AddDataRpc("DlcRelinkLikeNotify", self.DlcRelinkLikeNotify)
    self:_AddDataRpc("NotifyDlcRelinkItem", self.NotifyDlcRelinkItem)
    self:_AddDataRpc("NotifyDlcRelinkTalentTreeData", self.NotifyDlcRelinkTalentTreeData)
    self:_AddDataRpc("NotifyDlcRelinkFinalRankingStart", self.NotifyDlcRelinkFinalRankingStart)
    self:_AddDataRpc("NotifyDlcRelinkFinalRankingEnterPrep", self.NotifyDlcRelinkFinalRankingEnterPrep)
    self:_AddDataRpc("NotifyDlcRelinkFinalRankingData", self.NotifyDlcRelinkFinalRankingData)
    self:_AddDataRpc("NotifyDlcRelinkCasualEnterPrep", self.NotifyDlcRelinkCasualEnterPrep)
    -- 备战确认/锁定：普通局与终盘Rank下发字段一致、客户端处理完全相同，复用同一实现
    self:_AddDataRpc("NotifyDlcRelinkFinalRankingPrepConfirmChange", self.OnPrepConfirmChange)
    self:_AddDataRpc("NotifyDlcRelinkCasualPrepConfirmChange", self.OnPrepConfirmChange)
    self:_AddDataRpc("NotifyDlcRelinkFinalRankingPrepLock", self.OnPrepLock)
    self:_AddDataRpc("NotifyDlcRelinkCasualPrepLock", self.OnPrepLock)
end

--- 注册一条服务端通知
---@param rpcName string 协议名
---@param method function 本类的处理函数
function XDlcRelinkAgency:_AddDataRpc(rpcName, method)
    self:AddRpc(rpcName, function(data)
        if not data then
            return
        end
        method(self, data)
    end)
end

function XDlcRelinkAgency:InitEvent()
    self:AddAgencyEvent(XEventId.EVENT_DLC_ROOM_LEAVE_ROOM, self.ClearRecruitmentJoinContext, self)
    XMVCA.XDlcHelper:AddDlcModelIdGetterWithWorldType(XEnumConst.DlcWorld.WorldType.Relink, self)
end

function XDlcRelinkAgency:RemoveEvent()
    self:RemoveAgencyEvent(XEventId.EVENT_DLC_ROOM_LEAVE_ROOM, self.ClearRecruitmentJoinContext, self)
    XMVCA.XDlcHelper:RemoveDlcModelIdGetterWithWorldType(XEnumConst.DlcWorld.WorldType.Relink, self)
end

--region 服务端信息更新

--- 更新活动数据
function XDlcRelinkAgency:NotifyDlcRelinkData(data)
    if not data.DlcRelinkData then
        return
    end
    self._Model:NotifyActivityData(data.DlcRelinkData)
end

--- 新增装备数据
function XDlcRelinkAgency:NotifyDlcRelinkNewEquip(data)
    if XTool.IsTableEmpty(data.EquipDatas) then
        return
    end
    for _, equipData in pairs(data.EquipDatas) do
        self._Model:AddOrUpdateEquip(equipData)
    end
end

--- 删除装备数据
function XDlcRelinkAgency:NotifyDlcRelinkRemoveEquip(data)
    if XTool.IsTableEmpty(data.EquipUids) then
        return
    end
    for _, equipUid in pairs(data.EquipUids) do
        self._Model:RemoveEquip(equipUid)
    end
    -- 整批装备从 Model 删除完成后，再通知界面刷新。
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_REMOVE, data.EquipUids)
end

--- 装备预设同步（全量）
function XDlcRelinkAgency:NotifyDlcRelinkEquipPreset(data)
    self._Model:SetEquipPresetSets(data.EquipPresetSets)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_SYNC_EQUIP_PRESET)
end

--- 角色数据同步
function XDlcRelinkAgency:NotifyDlcRelinkCharacterData(data)
    if XTool.IsTableEmpty(data.Character) then
        return
    end
    for _, characterData in pairs(data.Character) do
        self._Model:AddOrUpdateCharacter(characterData)
    end
end

--- 每日重置通知
--- 签到与全局匹配奖励次数已废弃，此处只保留事件广播
function XDlcRelinkAgency:NotifyDlcRelinkDailyReset(data)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_DAILY_RESET)
end

--- 点赞通知
function XDlcRelinkAgency:DlcRelinkLikeNotify(data)
    self._Model:AddLikeInfoCache(data.FromPlayerId, data.TargetPlayerId)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_LIKE_NOTIFY, data.FromPlayerId, data.TargetPlayerId)
end

--- Relink道具变化通知
function XDlcRelinkAgency:NotifyDlcRelinkItem(data)
    if XTool.IsTableEmpty(data.ChangedItems) then
        return
    end
    for itemId, count in pairs(data.ChangedItems) do
        self._Model:SetRelinkItemCount(itemId, count)
    end
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_ITEM_CHANGE)
end

--- 天赋数据同步
function XDlcRelinkAgency:NotifyDlcRelinkTalentTreeData(data)
    if not data.TalentTreeData or not XTool.IsNumberValid(data.CharacterId) then
        return
    end
    self._Model:SetTalentTreeData(data.CharacterId, data.StyleType, data.TalentTreeData)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_TALENT_CHANGE, data.CharacterId, data.StyleType)
end

--- 投票阶段开始，关闭投票时不下发本条，直接收 EnterPrep
function XDlcRelinkAgency:NotifyDlcRelinkFinalRankingStart(data)
    self._Model:SetFinalRankingVoteStart(data.ChallengeRankId, data.Nodes, data.VoteStartTime)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_FINAL_RANKING_VOTE_START)
end

--- 终盘Rank进备战唯一协议，开/关投票两条路径都下发本条
function XDlcRelinkAgency:NotifyDlcRelinkFinalRankingEnterPrep(data)
    self._Model:SetPrepEnter(XEnumConst.DlcRelink.RoomSubMode.Rank, data.PrepStartTime, data.LockTime, data.PrepEndTime)
    self._Model:SetFinalRankingPrepNodes(data.ChallengeRankId, data.Nodes)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_ENTER_PREP)
end

--- 更新段位数据
function XDlcRelinkAgency:NotifyDlcRelinkFinalRankingData(data)
    self._Model:SetFinalRankingData(data.FinalRankingId, data.FinalRankingScore, data.FinalRankingProtectNum)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_FINAL_RANKING_DATA_CHANGE)
end

--- 普通局进入备战
function XDlcRelinkAgency:NotifyDlcRelinkCasualEnterPrep(data)
    self._Model:SetPrepEnter(XEnumConst.DlcRelink.RoomSubMode.Casual, data.PrepStartTime, data.LockTime, data.PrepEndTime)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_ENTER_PREP)
end

--- 任一玩家确认/取消确认成功后下发，普通局与终盘Rank共用
function XDlcRelinkAgency:OnPrepConfirmChange(data)
    self._Model:SetPrepConfirmedPlayerIds(data.ConfirmedPlayerIds)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_PREP_CONFIRM_CHANGE)
end

--- 仅全员确认提前锁定时下发，常规到点锁定由客户端本地判定，普通局与终盘Rank共用
function XDlcRelinkAgency:OnPrepLock(data)
    self._Model:SetPrepLock(data.LockTime, data.PrepEndTime)
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_PREP_LOCK)
end

--endregion

--region 通用

function XDlcRelinkAgency:GetIsOpen(noTips)
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.DlcRelink, false, noTips) then
        return false
    end
    if not XTool.IsNumberValid(self._Model:GetActivityId()) or not self:ExCheckInTime() then
        if not noTips then
            XUiManager.TipText('CommonActivityNotStart')
        end
        return false
    end
    return true
end

--- 打开玩法主界面（房间界面）
--- 流程：活动开启检查 -> 教学关检查 -> worldId 校验 -> 重连检查 -> 创建房间
---@return boolean 是否成功走通打开流程（活动未开启/配置无效返回 false）
function XDlcRelinkAgency:OpenMainUi()
    -- 活动未开启
    if not self:GetIsOpen() then
        return false
    end

    -- 教学关未完成：直接打开房间界面
    if not self:IsTeachingLevelPass() then
        self:CommonRunRelinkRoomUiHandle()
        return true
    end

    -- 玩法重连检查：有战斗可重连则走重连流程，否则创建房间
    XMVCA.XDlcRoom:ReqPreCheckReconnect(self:DlcGetWorldType(), function()
        if XMVCA.XDlcWorld:OnReconnectFight() then
            return
        end
        self:CreateActivityRoom("OpenMainUi")
    end)
    return true
end

--endregion

--region Dlc

function XDlcRelinkAgency:DlcGetRoomProxy()
    return XDlcRelinkRoom.New()
end

function XDlcRelinkAgency:DlcGetFightEvent()
    return XDlcRelinkWorldFight.New()
end

function XDlcRelinkAgency:DlcGetWorldType()
    return XEnumConst.DlcWorld.WorldType.Relink
end

function XDlcRelinkAgency:DlcCheckActivityInTime()
    return self:ExCheckInTime()
end

function XDlcRelinkAgency:DlcReconnect()
    local title = XUiHelper.GetText("TipTitle")
    local message = XUiHelper.GetText("OnlineInstanceReconnect")

    XUiManager.DialogTip(title, message, XUiManager.DialogType.Normal, function()
        XMVCA.XDlcRoom:CancelReconnectToWorld()
    end, function()
        self:DlcInitFight()
        XMVCA.XDlcRoom:ReconnectToWorld()
    end)
end

--- 打开邀请UI
---@param inviteData XChatData 邀请数据
function XDlcRelinkAgency:DlcOpenInviteUi(inviteData)
    if self:DlcCheckInInviteRoom(inviteData.Content) then
        XLog.Debug("已在邀请的房间内，无需再次打开邀请界面")
        return
    end
    XLuaUiManager.Open(INVITE_UI_NAME, inviteData)
end

--- 检查是否已在邀请的房间内
---@param content string 邀请内容
---@return boolean
function XDlcRelinkAgency:DlcCheckInInviteRoom(content)
    local params = XChatData.DecodeRoomMsg(content)
    if not params then
        return false
    end

    if not XMVCA.XDlcRoom:IsInRoom() then
        return false
    end

    local roomData = XMVCA.XDlcRoom:GetRoomData()
    if not roomData then
        return false
    end

    local worldId = tonumber(params[3])
    local roomId = params[4]
    local levelId = tonumber(params[8])
    return roomData:GetWorldId() == worldId and roomData:GetId() == roomId and roomData:GetLevelId() == levelId
end

--- 检测邀请UI是否打开
function XDlcRelinkAgency:DlcCheckInviteUiShow()
    return XLuaUiManager.IsUiShow(INVITE_UI_NAME)
end

--- 自定义进入条件检测
function XDlcRelinkAgency:DlcCheckCustomEnterCondition(roomId, nodeId, worldId, levelId, createTime)
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.DlcRelink) then
        return false
    end

    -- 教学关未通关：不允许跳进别人的房间，拉回自己的房间界面并提示
    if self:IsTeachingLevelPass() then
        return true
    end

    local tipContext = self._Model:GetClientConfig("TeachingNotPassedTips", 1)
    if XLuaUiManager.IsUiShow(ROOM_UI_NAME) then
        XUiManager.TipMsg(tipContext)
        return false
    end
    self:CommonRunRelinkRoomUiHandle(function()
        XUiManager.TipMsg(tipContext)
    end)
    return false
end

--- 战斗侧获取角色模型Id
function XDlcRelinkAgency:ExGetDlcModelIdByCharacterData(characterData)
    -- 4.2没有换装需求 暂时不处理
end

--- 战斗侧获取角色头像
---@param worldNpcData XWorldNpcData
---@return string
function XDlcRelinkAgency:GetFightCharHeadIcon(worldNpcData)
    local character = worldNpcData and worldNpcData.Character
    if not character or not XTool.IsNumberValid(character.Id) then
        return ""
    end

    local fashionId = self:GetCharacterFashionId(character.Id)
    if not XTool.IsNumberValid(fashionId) then
        return ""
    end
    return XDataCenter.FashionManager.GetFashionSmallHeadIcon(fashionId)
end

--- 退出战斗/断线/被踢出房间/战斗Loading关闭时清理单局运行时数据
function XDlcRelinkAgency:ClearPrepRoomData()
    self._Model:ClearPrepRoomData()
end

--endregion

--region 副本扩展入口

function XDlcRelinkAgency:ExCheckInTime()
    local timeId = self._Model:GetActivityTimeId()
    return XFunctionManager.CheckInTimeByTimeId(timeId)
end

--function XDlcRelinkAgency:ExGetChapterType()
--    return XEnumConst.FuBen.ChapterType.DlcRelink
--end

function XDlcRelinkAgency:ExGetProgressTip()
    local passCount, totalCount = self:GetLevelPassProgress()
    local progressTip = self._Model:GetClientConfig("LevelPassProgressTip", 1)
    return string.format(progressTip, string.format("%d/%d", passCount, totalCount))
end

function XDlcRelinkAgency:ExCheckIsShowRedPoint()
    if not self:GetIsOpen(true) then
        return false
    end
    return self:CheckAllTaskRedPoint() or self:CheckAllLevelHasNewUnlock()
end

--endregion

--region 玩法相关

--- 教学关是否已通关（未配置教学关时视为已通关）
---@return boolean
function XDlcRelinkAgency:IsTeachingLevelPass()
    if not XTool.IsNumberValid(self._Model:GetTeachingLevelId()) then
        return true
    end
    return self._Model:IsTutorialPassed()
end

--- 获取关卡通过进度
function XDlcRelinkAgency:GetLevelPassProgress()
    local passCount, totalCount = 0, 0
    local chapterIds = self._Model:GetActivityNormalChapterIds()
    for _, chapterId in pairs(chapterIds) do
        local levelIds = self._Model:GetChapterLevelIds(chapterId)
        for _, levelId in pairs(levelIds) do
            totalCount = totalCount + 1
            if self._Model:CheckLevelPassed(levelId) then
                passCount = passCount + 1
            end
        end
    end
    return passCount, totalCount
end

--- 检查所有关卡是否有新解锁
function XDlcRelinkAgency:CheckAllLevelHasNewUnlock()
    if not self:IsTeachingLevelPass() then
        return false
    end
    local chapterIds = self._Model:GetActivityNormalChapterIds()
    for _, chapterId in pairs(chapterIds) do
        if self._Model:CheckChapterHasAnyNewLevel(chapterId) then
            return true
        end
    end
    return false
end

--- 检查任务红点 已完成未领取奖励
function XDlcRelinkAgency:CheckAllTaskRedPoint()
    local configs = self._Model:GetShopTaskConfigs()
    if XTool.IsTableEmpty(configs) then
        return false
    end
    for _, config in pairs(configs) do
        if config.Type == XEnumConst.DlcRelink.ShopTaskType.Task then
            local taskTimelineIds = config.ParamId or {}
            for _, taskTimelineId in ipairs(taskTimelineIds) do
                local taskDataList = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(taskTimelineId)
                if not XTool.IsTableEmpty(taskDataList) then
                    for _, taskData in ipairs(taskDataList) do
                        if taskData and taskData.State == XDataCenter.TaskManager.TaskState.Achieved then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

-- 活动中心使用的任务组 ID / 商店 ID。
-- 与现有任务商店页面一致，每行取 ParamId[1]。
function XDlcRelinkAgency:_GetActivityCenterParamIds(shopTaskType)
    local ids = {}
    local configs = self._Model:GetShopTaskConfigs()

    for _, config in pairs(configs or {}) do
        local paramId = config.ParamId and config.ParamId[1]
        if config.Type == shopTaskType and XTool.IsNumberValid(paramId) then
            table.insert(ids, paramId)
        end
    end

    return ids
end

-- 返回：完成数、当前可见任务总数、是否配置了任务入口。
function XDlcRelinkAgency:GetActivityCenterTaskProgress()
    local taskManager = XDataCenter.TaskManager
    local groupIds = self:_GetActivityCenterParamIds(XEnumConst.DlcRelink.ShopTaskType.Task)
    local tasksById = {}

    for _, groupId in ipairs(groupIds) do
        local tasks = taskManager.GetTimeLimitTaskListByGroupId(groupId, false)
        for _, task in ipairs(tasks) do
            tasksById[task.Id] = task
        end
    end

    local done, total = 0, 0
    local taskState = taskManager.TaskState

    for _, task in pairs(tasksById) do
        total = total + 1
        if task.State == taskState.Achieved or task.State == taskState.Finish then
            done = done + 1
        end
    end

    return done, total, #groupIds > 0
end

function XDlcRelinkAgency:HasActivityCenterShop()
    local shopIds = self:_GetActivityCenterParamIds(XEnumConst.DlcRelink.ShopTaskType.Shop)
    return #shopIds > 0
end

--- 获取角色涂装，未配置时使用角色模板的默认涂装。
---@return number fashionId
function XDlcRelinkAgency:GetCharacterFashionId(characterId)
    local config = self._Model:GetDefaultCharacterConfig(characterId)
    if config and XTool.IsNumberValid(config.FashionId) then
        return config.FashionId
    end
    local template = XMVCA.XCharacter:GetCharacterTemplate(characterId)
    return template and template.DefaultNpcFashtionId
end

--- 未指定武器时返回 nil，让模型面板使用角色默认武器
---@return number
function XDlcRelinkAgency:GetCharacterWeaponId(characterId)
    local config = self._Model:GetDefaultCharacterConfig(characterId)
    local weaponId = config and config.WeaponId
    return XTool.IsNumberValid(weaponId) and weaponId or nil
end

--endregion

--region 房间逻辑

--- 回到房间界面
---@param callback function 房间界面打开后的回调
function XDlcRelinkAgency:CommonRunRelinkRoomUiHandle(callback)
    if self._IsSkipBackRoom then
        return
    end
    if XLuaUiManager.IsStackUiOpen(ROOM_UI_NAME) then
        XLuaUiManager.CloseAllUpperUiWithCallback(ROOM_UI_NAME, callback)
    else
        XLuaUiManager.OpenWithCallback(ROOM_UI_NAME, callback)
    end
end

--- 设置是否抑制自动返回房间界面
---@param isSkip boolean
function XDlcRelinkAgency:SetSkipBackRoom(isSkip)
    self._IsSkipBackRoom = isSkip and true or false
end

--- 创建玩法房间（创建成功后由房间流程负责打开房间界面）
---@param logTag string 报错日志中用于定位调用方的标记
---@return boolean 是否发起了创建请求
function XDlcRelinkAgency:CreateActivityRoom(logTag)
    local worldId = self._Model:GetActivityWorldId()
    if not XTool.IsNumberValid(worldId) then
        XLog.Error(string.format("XDlcRelinkAgency:%s worldId is invalid", tostring(logTag)))
        return false
    end
    XMVCA.XDlcRoom:CreateRoom(worldId, CREATE_ROOM_LEVEL_ID, CREATE_ROOM_BORN_POINT_ID, CREATE_ROOM_IS_MULTIPLAYER)
    return true
end

--- 记录教学关战斗前的通关状态，战斗结束后根据状态决定是否创建房间
function XDlcRelinkAgency:RecordTeachingLevelPassState(levelId)
    local isTeachingLevelUnpassed = not self:IsTeachingLevelPass()
    -- 进战斗前教学关未通关，从战斗退出后需要创建房间
    self._IsNeedCreateRoomAfterFight = isTeachingLevelUnpassed and levelId == self._Model:GetTeachingLevelId()
end

--- 从教学关战斗内退出时创建房间，创建前打开黑幕过渡
---@return boolean 是否执行了创建房间
function XDlcRelinkAgency:CreateRoomAfterTeachingFight()
    if not self._IsNeedCreateRoomAfterFight then
        return false
    end
    self._IsNeedCreateRoomAfterFight = false

    -- 创建房间前打开黑幕，避免露出战斗残留画面
    XLuaUiManager.Open("UiBlackScreen", nil, nil, nil, nil, 1)
    if not self:CreateActivityRoom("CreateRoomAfterTeachingFight") then
        -- 创建失败时黑幕没人负责关，这里兜底关掉，避免玩家卡黑屏
        XLuaUiManager.SafeClose("UiBlackScreen")
        return false
    end
    return true
end

--- 检查是否可以打开其他功能（房间界面未打开或房间界面允许打开其他功能）
---@return boolean
function XDlcRelinkAgency:CheckCanOpenOtherFunction()
    ---@type XUiDlcRelinkRoom
    local roomUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkRoom")
    return not roomUi or roomUi:CheckCanOpenOtherFunction()
end

--endregion

--region 埋点相关

---教学关结束时发送教学引导相关的埋点信息
function XDlcRelinkAgency:RecordTeachingLevel(settleData)
    local worldData = settleData and settleData.ResultData and settleData.ResultData.WorldData
    if not worldData then
        return
    end

    local teachingLevelId = self._Model:GetTeachingLevelId()
    if not XTool.IsNumberValid(teachingLevelId) or worldData.LevelId ~= teachingLevelId then
        return
    end

    local guideId = tonumber(self._Model:GetClientConfig("TeachingLevelGuideId", 1))
    local isGuiding = XTool.IsNumberValid(guideId) and XDataCenter.GuideManager.CheckIsGuide(guideId)
    local dict = {
        guide_id = guideId,
        guide_state = isGuiding and 1 or 0,
    }
    CS.XRecord.Record(dict, "1000012", "DlcRelinkTeachingLevelGuide")
end

--endregion

--region Condition相关

--- 关卡是否命中条件配置的章节/关卡范围
---@param levelId number 待判定的关卡Id
---@param condChapterId number 条件章节Id 为 0 表示任意章节
---@param condLevelId number 条件关卡Id 为 0 表示任意关卡
---@return boolean
function XDlcRelinkAgency:_IsLevelMatchCondition(levelId, condChapterId, condLevelId)
    if condLevelId ~= 0 and levelId ~= condLevelId then
        return false
    end
    local levelCfg = self._Model:GetLevelConfig(levelId)
    if not levelCfg then
        return false
    end
    return condChapterId == 0 or levelCfg.ChapterId == condChapterId
end

--- 章节通关次数
---@param chapterId number 章节Id 为 0 表示 任意章节
---@param levelId number 关卡Id 为 0 表示 某章节下的 任意关卡
---@param count number 通关次数
---@return boolean
function XDlcRelinkAgency:CheckChapterPassCount(chapterId, levelId, count)
    local levelDict = self._Model:GetLevelDict()
    if XTool.IsTableEmpty(levelDict) then
        return false
    end

    local totalPassCount = 0
    for _, levelInfo in pairs(levelDict) do
        if self:_IsLevelMatchCondition(levelInfo.Level, chapterId, levelId) then
            totalPassCount = totalPassCount + (levelInfo.PassCount or 0)
        end
    end

    return totalPassCount >= count
end

--- 角色等级是否达到要求
---@param characterId number 大于0检查指定角色，否则检查任意角色最高等级
---@param needLevel number 所需等级
---@return boolean
function XDlcRelinkAgency:CheckCharacterLevel(characterId, needLevel)
    local level = 0
    if characterId > 0 then
        local character = self._Model:GetCharacterDataByCharacterId(characterId)
        level = character and character.Level or 0
    else
        for _, character in pairs(self._Model:GetCharacterDataList()) do
            level = math.max(level, character.Level)
        end
    end
    return level >= needLevel
end

--- 使用指定的角色ID通过关卡X次
---@param characterId number 角色Id
---@param styleType number 角色风格类型 为0 表示任意风格
---@param chapterId number 章节Id 为 0 表示 任意章节
---@param levelId number 关卡Id 为 0 表示 某章节下的 任意关卡
---@param times number 次数
---@return boolean
function XDlcRelinkAgency:CheckUseCharacterPassLevelTimes(characterId, styleType, chapterId, levelId, times)
    local characterPassInfo = self._Model:GetCharacterStyleTypePassInfoDict(characterId)
    if XTool.IsTableEmpty(characterPassInfo) then
        return false
    end

    local totalCount = 0
    for _, passInfo in pairs(characterPassInfo) do
        if styleType == 0 or styleType == passInfo.StyleType then
            local levelAndPassCountDict = passInfo.LevelAndPassCountDict or {}
            for curLevelId, passCount in pairs(levelAndPassCountDict) do
                if self:_IsLevelMatchCondition(curLevelId, chapterId, levelId) then
                    totalCount = totalCount + (passCount or 0)
                end
            end
        end
    end

    return totalCount >= times
end

--- 是否显示网络切换提示
--- 1. 仅在房间界面显示
--- 2. 当前网络为非wifi且之前未弹过提示则显示
---@param isShow boolean 是否显示
---@return boolean
function XDlcRelinkAgency:IsShowNetworkSwitchTip(isShow)
    if not XLuaUiManager.IsUiShow(ROOM_UI_NAME) then
        return false
    end

    local isWifi = CS.XNetworkReachability.IsViaLocalArea()
    local needPopTip = not isWifi and self._Model:CheckNeedPopWifiTips()
    return isShow == needPopTip
end

--- 历史最高段位是否达到要求
---@param rankId number 目标段位Id
---@return boolean
function XDlcRelinkAgency:IsFinalRankingHistoryMaxReach(rankId)
    local historyMaxRankId = self._Model:GetFinalRankingHistoryMaxRankId()
    local targetIndex = 0
    local historyIndex = 0
    for index, curRankId in ipairs(self._Model:GetFinalRankingSortedIds()) do
        if curRankId == rankId then
            targetIndex = index
        end
        if curRankId == historyMaxRankId then
            historyIndex = index
        end
    end
    return targetIndex > 0 and historyIndex >= targetIndex
end

--- 指定章节首通关卡数是否达到要求
---@param chapterId number 章节Id，必须大于0
---@param needCount number 所需首通关卡数，必须大于0
---@return boolean
function XDlcRelinkAgency:CheckChapterFirstPassLevelCount(chapterId, needCount)
    if chapterId <= 0 or needCount <= 0 then
        return false
    end
    local chapterConfig = self._Model:GetChapterConfig(chapterId)
    if not chapterConfig then
        return false
    end
    local count = 0
    for _, levelId in ipairs(chapterConfig.LevelIds) do
        if self._Model:IsLevelPassed(levelId) then
            count = count + 1
        end
    end
    return count >= needCount
end

--endregion

--region 物品相关
---@return XTableDlcRelinkItem
function XDlcRelinkAgency:GetItemConfig(itemId)
    return self._Model:GetItemConfig(itemId)
end

function XDlcRelinkAgency:GetItemCount(itemId)
    return self._Model:GetRelinkItemCount(itemId)
end

function XDlcRelinkAgency:GetEquipQualityAssets(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.QualityAssets or ""
end
--endregion

--region 其他

function XDlcRelinkAgency:InitWorld()
    if self._IsWorldLaunched then
        return
    end
    self._IsWorldLaunched = true
    CS.XWorldEngine.Launch()
end

function XDlcRelinkAgency:DisposeWorld()
    if not self._IsWorldLaunched then
        return
    end
    self._IsWorldLaunched = false
    CS.XWorldEngine.Exit()
end

--endregion

--region 聊天招募
--- 获取招募聊天显示信息
function XDlcRelinkAgency:GetRecruitmentChatDisplay(worldId, levelId, subMode)
    if worldId == self._Model:GetActivityWorldId() then
        if subMode == XEnumConst.DlcRelink.RoomSubMode.Rank then
            return {
                Icon = self._Model:GetClientConfig("RecruitmentRankChatIcon", 1),
                Tag = self._Model:GetClientConfig("RecruitmentRankName", 1),
                TagColor = self._Model:GetClientConfig("RecruitmentRankTagColor", 1),
            }
        elseif subMode == XEnumConst.DlcRelink.RoomSubMode.Casual and levelId > 0 then
            local config = self._Model:GetLevelConfig(levelId)
            if config then
                return {
                    Icon = config.RecruitmentChatIcon,
                    Tag = self._Model:GetChapterName(config.ChapterId),
                    TagColor = self._Model:GetClientConfig("RecruitmentChapterTagColor", config.ChapterId),
                }
            end
        end
    end
    return { Icon = "", Tag = XMVCA.XDlcWorld:GetWorldNameById(worldId) }
end

function XDlcRelinkAgency:GetRecruitmentTeamTitleText()
    return self._Model:GetClientConfig("RecruitmentTeamTitle", 1)
end

function XDlcRelinkAgency:GetRecruitmentTeamCountText()
    return self._Model:GetClientConfig("RecruitmentTeamCount", 1)
end

function XDlcRelinkAgency:GetRecruitmentScoreText()
    return self._Model:GetClientConfig("RecruitmentScore", 1)
end

--- 检查招募入房条件，失败时提示原因。
---@param recruitmentData XDlcRoomRecruitInfo
---@return boolean
function XDlcRelinkAgency:CheckJoinRecruitmentCondition(recruitmentData)
    if not self:GetIsOpen() then
        return false
    end
    if not self:IsTeachingLevelPass() then
        XUiManager.TipMsg(self._Model:GetClientConfig("TeachingNotPassedTips", 1))
        return false
    end

    local levelId, subMode = recruitmentData.Level, recruitmentData.SubMode
    if subMode == XEnumConst.DlcRelink.RoomSubMode.Casual then
        local chapterId = self._Model:GetLevelChapterId(levelId)
        local isUnlock, desc = self._Model:CheckChapterUnlock(chapterId)
        if isUnlock then
            isUnlock, desc = self._Model:CheckLevelUnlock(levelId)
        end
        if not isUnlock then
            if string.IsNilOrEmpty(desc) then
                XUiManager.TipCode(XCode.RelinkLevelNotOpen)
            else
                XUiManager.TipMsg(desc)
            end
            return false
        end
    elseif subMode == XEnumConst.DlcRelink.RoomSubMode.Rank then
        local isOpen, desc = self._Model:CheckFinalRankingIsOpen()
        if not isOpen then
            XUiManager.TipMsg(desc)
            return false
        end
    end
    return true
end

--- 加入招募请求
---@param recruitmentData XDlcRoomRecruitInfo
function XDlcRelinkAgency:RequestJoinRecruitment(recruitmentData, callback)
    if not self:CheckJoinRecruitmentCondition(recruitmentData) then
        return
    end

    local roomId, nodeId = recruitmentData.RoomId, recruitmentData.NodeId
    local worldId, levelId = recruitmentData.World, recruitmentData.Level
    local context = { RoomId = roomId, NodeId = nodeId }
    self._RecruitmentJoinContext = context
    XMVCA.XDlcRoom:ReqEnterTargetWorld(roomId, nodeId, false, worldId, levelId, false, recruitmentData.Version, function(roomData)
        if callback then
            callback()
        end
        local preferredLevelId = roomData.PreferredLevelIds and roomData.PreferredLevelIds[1] or 0
        if roomData.Id ~= roomId or roomData.NodeId ~= nodeId or (roomData.WorldId == worldId and preferredLevelId == levelId) then
            self:ClearRecruitmentJoinContext()
            return
        end
        -- 关卡等级发生变化，标记为已变化并派发事件
        context.IsLevelChanged = true
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_RECRUITMENT_LEVEL_CHANGED)
    end)
end

function XDlcRelinkAgency:ClearRecruitmentJoinContext()
    self._RecruitmentJoinContext = nil
end

---@return boolean
function XDlcRelinkAgency:TryConsumeRecruitmentLevelChanged()
    local context = self._RecruitmentJoinContext
    if not context or not context.IsLevelChanged then
        return false
    end
    self:ClearRecruitmentJoinContext()
    local roomData = XMVCA.XDlcRoom:GetRoomData()
    return roomData and roomData:GetId() == context.RoomId and roomData:GetNodeId() == context.NodeId
end
--endregion

return XDlcRelinkAgency
