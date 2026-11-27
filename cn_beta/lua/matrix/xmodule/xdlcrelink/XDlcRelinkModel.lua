---@class XDlcRelinkModel : XModel
---@field ActivityData XDlcRelinkActivity
local XDlcRelinkModel = XClass(XModel, "XDlcRelinkModel", true)

--region 部分类初始化
XClassPartialRequire("XModule/XDlcRelink/ModelPartial/XDlcRelinkModelConfig", "XDlcRelinkModel")
XClassPartialRequire("XModule/XDlcRelink/ModelPartial/XDlcRelinkModelServer", "XDlcRelinkModel")
XClassPartialRequire("XModule/XDlcRelink/ModelPartial/XDlcRelinkModelSave", "XDlcRelinkModel")
--endregion

function XDlcRelinkModel:OnInit()
    --初始化内部变量
    --这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
    self:OnInitConfig()
    self:ResetRecruitment()

    -- 通用弹框-本次登录不再提醒 [key] = true/false
    self.CommonTipNoRemindMap = {}

    -- 结算缓存数据
    ---@type XDlcRelinkSettlementCache
    self.SettlementCacheData = nil

    -- 登录wifi提醒
    self._NeedPopWifiTips = true
    -- 点赞信息缓存
    self.LikeInfoCache = nil

    ---@type XDlcRelinkPrepRoomData
    self.PrepRoomData = nil
end

function XDlcRelinkModel:ClearPrivate()
    --这里执行内部数据清理
    self:ConfigClearPrivate()
end

function XDlcRelinkModel:ResetAll()
    --这里执行重登数据清理
    self:ResetRecruitment()
    self.ActivityData = nil
    self.CommonTipNoRemindMap = {}
    self.SettlementCacheData = nil

    self._NeedPopWifiTips = true
    self.LikeInfoCache = nil

    self.PrepRoomData = nil
end

--region wifi切换提示相关
function XDlcRelinkModel:CheckNeedPopWifiTips()
    return self._NeedPopWifiTips or false
end

function XDlcRelinkModel:ClearWifiTipsPopMark()
    self._NeedPopWifiTips = false
end
--endregion

--region 点赞信息相关
--- 添加点赞信息缓存
function XDlcRelinkModel:AddLikeInfoCache(fromPlayerId, targetPlayerId)
    self.LikeInfoCache = self.LikeInfoCache or {}
    self.LikeInfoCache[fromPlayerId] = self.LikeInfoCache[fromPlayerId] or {}
    self.LikeInfoCache[fromPlayerId][targetPlayerId] = true
end
--endregion

--region 单局备战运行时数据
--- 获取单局备战运行时数据，普通局与终盘Rank共用
---@return XDlcRelinkPrepRoomData
function XDlcRelinkModel:GetPrepRoomData()
    if not XMVCA.XDlcRoom:IsInRoom() then
        return nil
    end
    return self.PrepRoomData
end

function XDlcRelinkModel:ClearPrepRoomData()
    self.PrepRoomData = nil
end

---@return XDlcRelinkPrepRoomData
function XDlcRelinkModel:_EnsurePrepRoomData()
    if not self.PrepRoomData then
        self.PrepRoomData = {
            SubMode = XEnumConst.DlcRelink.RoomSubMode.Casual,
            Stage = XEnumConst.DlcRelink.PrepStage.None,
            PrepStartTime = 0,
            LockTime = 0,
            PrepEndTime = 0,
            ConfirmedPlayerIds = {},
            ChallengeRankId = 0,
            Nodes = {},
            VoteStartTime = 0,
            HasVoted = false,
        }
    end
    return self.PrepRoomData
end

--- 进入备战阶段，普通局与终盘Rank共用
function XDlcRelinkModel:SetPrepEnter(subMode, prepStartTime, lockTime, prepEndTime)
    local data = self:_EnsurePrepRoomData()
    data.SubMode = subMode
    data.Stage = XEnumConst.DlcRelink.PrepStage.Prep
    data.PrepStartTime = prepStartTime or 0
    data.LockTime = lockTime or 0
    data.PrepEndTime = prepEndTime or 0
    data.ConfirmedPlayerIds = {}
end

--- 整包覆盖备战确认集合
function XDlcRelinkModel:SetPrepConfirmedPlayerIds(confirmedPlayerIds)
    local data = self:_EnsurePrepRoomData()
    local set = {}
    if not XTool.IsTableEmpty(confirmedPlayerIds) then
        for _, playerId in pairs(confirmedPlayerIds) do
            if XTool.IsNumberValid(playerId) then
                set[playerId] = true
            end
        end
    end
    data.ConfirmedPlayerIds = set
end

--- 进入锁定阶段
function XDlcRelinkModel:SetPrepLock(lockTime, prepEndTime)
    local data = self:_EnsurePrepRoomData()
    data.Stage = XEnumConst.DlcRelink.PrepStage.Lock
    if XTool.IsNumberValid(lockTime) then
        data.LockTime = lockTime
    end
    if XTool.IsNumberValid(prepEndTime) then
        data.PrepEndTime = prepEndTime
    end
end
--endregion

--region 终盘Rank 单局专有数据
--- 进入投票阶段，仅终盘Rank
---@param nodes XDlcRelinkFinalRankingNode[] 初始节点列表
function XDlcRelinkModel:SetFinalRankingVoteStart(challengeRankId, nodes, voteStartTime)
    local data = self:_EnsurePrepRoomData()
    data.SubMode = XEnumConst.DlcRelink.RoomSubMode.Rank
    data.Stage = XEnumConst.DlcRelink.PrepStage.Vote
    data.ChallengeRankId = challengeRankId or 0
    data.Nodes = nodes or {}
    data.VoteStartTime = voteStartTime or 0
    data.HasVoted = false
    data.ConfirmedPlayerIds = {}
end

--- 写入终盘Rank备战节点数据
---@param nodes XDlcRelinkFinalRankingNode[] 最终节点顺序
function XDlcRelinkModel:SetFinalRankingPrepNodes(challengeRankId, nodes)
    local data = self:_EnsurePrepRoomData()
    data.ChallengeRankId = challengeRankId or 0
    data.Nodes = nodes or {}
end

--- 标记本地已投票或已跳过
function XDlcRelinkModel:SetFinalRankingHasVoted(hasVoted)
    local data = self:_EnsurePrepRoomData()
    data.HasVoted = hasVoted and true or false
end
--endregion

return XDlcRelinkModel

--=============
-- 服务端下发数据类型注解
--=============

---@class XDlcRelinkActivity
---@field ActivityId number
---@field FightCharacterId number 当前设置出战的CharacterId
---@field FinishedTutorial boolean 是否完成教学关
---@field Characters table<number, XDlcRelinkCharacter> key:CharacterId 当前角色列表
---@field EquipsDatas XDlcRelinkEquipData[] 装备仓库
---@field EquipsMarkSettingDatas table<number, XDlcRelinkEquipMarkSettingData> key:EquipRuleType 装备 锁定/舍弃 配置
---@field LevelDict table<number, XDlcRelinkLevelInfo> key:levelId 关卡信息
---@field EmojiWheelIds number[] 表情轮盘Id列表
---@field EquipPresetSets table<number, XDlcRelinkEquipPreset> key:presetIndex 装备预设套装
---@field CasualDropUpTimesUsed number 常规模式本周期已用掉落Up数
---@field RankDropUpTimesUsed number Rank模式本周期已用掉落Up次数
---@field RelinkItemDatas table<number, XDlcRelinkItem> key:itemId Relink专属道具仓库
---@field FinalRankingId number 当前段位 RankId
---@field FinalRankingHistoryMaxRankId number 历史最高段位 RankId
---@field FinalRankingScore number 累计天梯积分
---@field FinalRankingProtectNum number 当前段位剩余降段保护次数
---@field FinalRankingTopRankTeamInfoList XDlcRelinkFinalRankingRankTeamInfo[] 终盘Rank 个人最好成绩列表(Top5)

---@class XDlcRelinkTalentTreeData 角色单个形态的天赋树数据
---@field TreeId number 天赋树Id
---@field UsedTalentPoints number 该天赋树已使用的天赋点总数
---@field Talents table<number, XDlcRelinkTalentData> key:TalentId 天赋数据字典

---@class XDlcRelinkTalentData 单个天赋数据
---@field TalentId number 天赋Id
---@field Level number 当前天赋等级
---@field State number 天赋状态
---@field UsedPoints number 实际消耗的天赋点累计（回退返还用）
---@field PaidCostBitmap string|nil 已支付等级的二进制字符串（回退后保留；bit i = level i+1 已支付）

---@class XDlcRelinkItem Relink专属道具
---@field Id number 道具Id
---@field Count number 数量

---@class XDlcRelinkCharacter
---@field CharacterId number
---@field StyleType number 风格
---@field Level number 角色等级（默认1）
---@field Exp number 角色当前经验值
---@field TotalTalentPoint number 累计获得的天赋点
---@field CharacterStyleTypePassInfoDict table<number, XDlcRelinkCharacterPassInfo> StyleType→角色风格的通关信息
---@field Equip table<number, number> 装备栏位→EquipUid 当前角色已穿戴的装备
---@field TalentTreeDataDict table<number, XDlcRelinkTalentTreeData> key:StyleType 各形态天赋树数据

---@class XDlcRelinkEquipData
---@field Uid number 装备唯一Id
---@field IsLocked boolean 是否被锁定保护
---@field IsDiscarded boolean 是否标记为自动弃置
---@field TemplateId number 配置表Id
---@field EquipAbility number 装备战力
---@field MainFactors XDlcRelinkEquipAttribute[] 主词条
---@field AttributeSlots table<number, XDlcRelinkEquipAttributeSlot> 副词缀组 key:SlotId

---@class XDlcRelinkLevelInfo
---@field Level number 等级Id
---@field FirstPass boolean 是否首次通关
---@field Score number 最高分
---@field GoodFinishTime number 最佳完成时间
---@field PassCount number 通关次数
---@field FightTimes number 战斗场次

---@class XDlcRelinkFinalRankingRankPlayerInfo
---@field PlayerId number 玩家Id
---@field Name string 玩家名字
---@field CharacterId number 使用的角色Id
---@field StyleType number 风格
---@field HeadPortraitId number 头像Id
---@field HeadFrameId number 头像框Id
---@field TeamId number 队伍职业(是否是队长)

---@class CustomRankInfoBase
---@field MemberKey string 成员Key
---@field Score number 分数

---@class XDlcRelinkFinalRankingRankTeamInfo : CustomRankInfoBase
---@field PlayerInfos XDlcRelinkFinalRankingRankPlayerInfo[] 小组成员
---@field ChallengeRankId number 单局挑战段位，撮合定格的队伍平均段位
---@field FinishTime number 完成时间(秒)
---@field RecordTime number 记录时间戳，兼容删榜使用

---@class XDlcRelinkEquipPreset
---@field Slot2EquipUid table<number, number> key:装备槽位 value:装备Uid
---@field Name string 预设名称

---@class XDlcRelinkEquipMarkSettingData
---@field EquipTypes number 装备类型状态(二进制)
---@field QualityTypes number 品质类型状态(二进制)
---@field FactorIds number[] 词条Id列表

---@class XDlcRelinkCharacterPassInfo
---@field CharacterId number 角色Id
---@field StyleType number 风格类型
---@field LevelAndPassCountDict table<number, number> key:levelId value:passCount

---@class XDlcRelinkEquipAttribute
---@field FactorId number 词条Id
---@field Level number 词条等级
---@field EquipTemplate number 首次生成时的装备Id
---@field IsActive boolean 词条是否生效
---@field SecondFactors XDlcRelinkEquipAttribute[] 该词条如果为复合词条时，其拥有的子词条

---@class XDlcRelinkEquipAttributeSlot
---@field Attributes XDlcRelinkEquipAttribute[] 词条列表

--=============
-- 终盘Rank 数据类型注解
--=============

---@class XDlcRelinkFinalRankingNode
---@field NodeId number 节点配置Id，节点类型等静态配置按此回节点表读
---@field LevelId number 本局该节点实际关卡，隐藏节点下发为 -1
---@field OrderIndex number 顺序下标，从0开始

---@class XDlcRelinkFinalRankingVoteItem
---@field NodeId number 期望调序的节点配置Id
---@field OrderIndex number 期望的顺序号（0..N-1）

---@class XDlcRelinkPrepRoomData 单局备战运行时数据，房间级，不入档，重登清空
---@field SubMode number 见 XEnumConst.DlcRelink.RoomSubMode
---@field Stage number 当前阶段，见 XEnumConst.DlcRelink.PrepStage
---@field PrepStartTime number 备战开始时间戳（Unix秒）
---@field LockTime number 进入锁定阶段时间戳（Unix秒）
---@field PrepEndTime number 开战时间戳（Unix秒）
---@field ConfirmedPlayerIds table<number, boolean> 已确认玩家Id集合
---@field ChallengeRankId number 本局挑战段位，仅终盘Rank
---@field Nodes XDlcRelinkFinalRankingNode[] 节点列表，仅终盘Rank
---@field VoteStartTime number 投票开始时间戳（Unix秒），仅终盘Rank
---@field HasVoted boolean 本地是否已投票或已跳过，仅终盘Rank

---@class XDlcRelinkFinalRankingSettleResult
---@field BeforeRankId number 结算前段位
---@field AfterRankId number 结算后段位
---@field BeforeScore number 结算前积分
---@field AfterScore number 结算后积分
---@field IsProtectTriggered boolean 本次结算是否触发了降段保护

---@class XDlcRelinkPlayerSettleResult
---@field PlayerId number 玩家Id
---@field Name string 玩家名字
---@field HeadPortraitId number 头像Id
---@field HeadFrameId number 头像框Id
---@field EquLevel number 装分
---@field TalentScore number 天赋评分
---@field TotalScore number 总评分 = 装分 + 天赋评分
---@field Score number 分数
---@field IncrExp number 增量经验
---@field BattleTitle table<number, boolean> 战斗称号集合
---@field StyleType number 风格
---@field CharacterId number 使用的角色Id

---@class XDlcRelinkSettleResult
---@field SettleResults XDlcRelinkPlayerSettleResult[] 各玩家结算数据
---@field RewardGoodsList XDlcRelinkRewardGoods[] 奖励
---@field IsNewRecord boolean 是否是新记录
---@field FinalRankingSettle XDlcRelinkFinalRankingSettleResult 普通局为 nil

---@class XDlcRelinkRewardGoods
---@field RewardGoods table 通用奖励货物
---@field EquipUid number 装备Uid

---@class XDlcRelinkAbsorbEquipInfo
---@field EquipUid number 装备Uid
---@field InheritSlotsIndex number[] 定向继承的槽位，0代表主槽位，1~代表副槽位
