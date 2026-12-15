local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

local BossSingleLevelType = XEnumConst.BossSingle.LevelType

-- 子表路径/映射类（活动中心 Control 通用加载器自行注册读，不碰囚笼模块私有 Model/Control）
local BOSS_SINGLE_GRADE_PATH = "Share/Fuben/BossSingle/BossSingleGrade.tab"
local BOSS_SINGLE_GRADE_TABLE = "XTableBossSingleGrade"
local BOSS_SINGLE_CHALLENGE_GRADE_PATH = "Share/Fuben/BossSingle/BossSingleChallengeGrade.tab"
local BOSS_SINGLE_CHALLENGE_GRADE_TABLE = "XTableBossSingleChallengeGrade"

-- 鏖战点在 BossSingleChallengeGrade 里的唯一行
local CHALLENGE_LEVEL_TYPE = 9

-- 初级区/中级区（GradeType 1/2）没有排行榜，与 XFubenBossSingleControl:CheckHasRankData 同口径
local NO_RANK_GRADE_TYPES = { [1] = true, [2] = true }

-- 讨伐值奖励红点；Check() 返回档位计数（无红点时是 -1），ShowPermanentState 的 reddot 只认 boolean
local BOSS_SINGLE_REWARD_CONDITIONS = { "CONDITION_BOSS_SINGLE_REWARD" }

---@class XUiActivityEntryBossSingle : XUiActivityEntryBase
---幻痛囚笼 Entry（SignFubenBossSingle 子 Prefab）：
---- 标题区由子 Prefab 自带，标签组复用 XUiActivityTagComponent 私有实例
---- 时间标签走 XFubenBossSingle 的本期剩余时间（主表 OpenCondition 是等级条件不是 TimeId，共享 Tag 取不到时间）
---- PanelProgress：本周进度 = 已通关关卡/总关卡（挑战次数由服务端每日重置，不适用"本周"口径）
---- PanelInformation：分区卡片（图标/名称/讨伐值/排名），终极区达鏖战点解锁分后出现切换按钮
---- BtnTask：本周奖励（旧囚笼讨伐值奖励层，UiFubenBossSingle 传参直达）；BtnShop：囚笼商店 UIShop(Boss)
local XUiActivityEntryBossSingle = XClass(XUiActivityEntryBase, "XUiActivityEntryBossSingle")

--region 虚方法 override

function XUiActivityEntryBossSingle:_InitComponents()
    self:_InitCardUi()
    self:_InitTitleArea()
end

---只注册点击；显隐由 OnRefreshExtra 据配置表判断
function XUiActivityEntryBossSingle:OnInitFuncBtn()
    -- "本周奖励"复用共享任务按钮；商店走囚笼自己的 UiShop(Boss)
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnRewardClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
end

function XUiActivityEntryBossSingle:OnRegisterTables()
    -- 两张区间表主键是 LevelType 不是 Id，注册时必须带上主键列名，否则控制中心按 Id 解析成空表
    self.RootUi:GetControl():RegisterSubTables({
        { Path = BOSS_SINGLE_GRADE_PATH, TableDefinedName = BOSS_SINGLE_GRADE_TABLE, Identifier = "LevelType" },
        { Path = BOSS_SINGLE_CHALLENGE_GRADE_PATH, TableDefinedName = BOSS_SINGLE_CHALLENGE_GRADE_TABLE,
          Identifier = "LevelType" },
    })
end

function XUiActivityEntryBossSingle:OnShowContent()
    XEventManager.AddEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.AddEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RANK_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.AddEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RESET, self._OnBossSingleDataSync, self)
    self:_RequestRankInfo()
end

function XUiActivityEntryBossSingle:OnHideContent()
    self.Super.OnHideContent(self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RANK_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RESET, self._OnBossSingleDataSync, self)
    self._IsRequestingSelfRank = nil
    self._IsRequestingChallengeRank = nil
    self:_UnregisterRedPointGOs()
end

---兜底移除事件监听 + 注销红点 GO（防 Release 路径未走 OnHideContent）
function XUiActivityEntryBossSingle:OnDisposeExtra()
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RANK_SYNC, self._OnBossSingleDataSync, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUBEN_SINGLE_BOSS_RESET, self._OnBossSingleDataSync, self)
    self:_UnregisterRedPointGOs()
end

function XUiActivityEntryBossSingle:OnRefreshExtra()
    local data = XMVCA.XFubenBossSingle:GetBossSingleData()
    self:_RefreshProgress()
    self:_RefreshInfoCard(data)
    self:_RefreshFuncBtn()
    self:_RegisterRedPointGOs()
end

--endregion

--region 节点绑定

---标题区 6 条 + GridPlayer 均由子 Prefab 根 UiObject 反射（SignFubenBossSingle.prefab）；
---分区卡片字段仍从 GridPlayer 的局部 UiObject 取（卡片专属，未进根注册）
function XUiActivityEntryBossSingle:_InitCardUi()
    local cardUiObject = self.GridPlayer:GetComponent(typeof(CS.UiObject))
    self.PanelInformation = cardUiObject:GetObject("PanelInformation", false)
    self.ImgIcon = cardUiObject:GetObject("ImgIcon", false)
    self.TxtName = cardUiObject:GetObject("TxtName", false)
    self.Txtpoint = cardUiObject:GetObject("Txtpoint", false)
    self.TxtScoreNum = cardUiObject:GetObject("TxtScoreNum", false)
    self.TxtProgress = cardUiObject:GetObject("TxtProgress", false)
    self.BtnChange = cardUiObject:GetObject("BtnChange", false)

    XUiHelper.RegisterClickEvent(self, self.BtnChange, self._OnChangeClick)
end

function XUiActivityEntryBossSingle:_InitTitleArea()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self.TitleTag:SetTimeProvider(function()
        return self:_GetRemainTime()
    end)

    self.TxtActivityName.text = self.Config.Name
    self.TxtActivityInfo.text = self.Config.ShortDes

    -- 文本/名图变更后立即重算标题区布局：TxtActivityInfo 挂 ContentSizeFitter，不主动刷会留半排
    CSLayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

--endregion

--region 本周进度

---本周进度：已通关关卡/当前分区总关卡（对齐主线聚合章节 PanelTitle/Text2 的"进度：x/y"写法）；
---不是每日挑战次数——次数由服务端每日重置（平日 3、周末 9），与"本周"语义不同
function XUiActivityEntryBossSingle:_RefreshProgress()
    local total = XMVCA.XFubenBossSingle:GetAllStageCount()
    if total <= 0 then
        -- 无分区数据（新号/数据未下发）属合法空态：进度留空
        self.TxtProgress.text = ""
        return
    end

    local passed = total - XMVCA.XFubenBossSingle:GetNotPassStageCount()
    self.TxtProgress.text = passed .. "/" .. total
end

--endregion

--region 分区卡片

function XUiActivityEntryBossSingle:_RefreshInfoCard(data)
    local levelType = data:GetBossSingleLevelType()
    if levelType == BossSingleLevelType.ChooseAble then
        -- 未选择分区：设计只留本周进度条，分区卡片整块隐藏
        self.PanelInformation.gameObject:SetActiveEx(false)
        self._ShowChallengeInfo = false
        return
    end
    self.PanelInformation.gameObject:SetActiveEx(true)

    local canShowChallenge = self:_CanShowChallengeInfo(data)
    if self._ShowChallengeInfo and not canShowChallenge then
        self._ShowChallengeInfo = false
    end
    self.BtnChange.gameObject:SetActiveEx(canShowChallenge)

    local isChallenge = canShowChallenge and self._ShowChallengeInfo
    local gradeCfg
    local score
    local hasRank
    local rank
    local totalRank
    if isChallenge then
        gradeCfg = self:_GetChallengeGradeCfg(CHALLENGE_LEVEL_TYPE)
        score = data:GetBossSingleChallengeTotalScore()
        local challengeData = XMVCA.XFubenBossSingle:GetChallengeSingleData()
        hasRank = not challengeData:IsSelfRankInfoEmpty()
        rank = challengeData:GetSelfRank()
        totalRank = challengeData:GetTotalRank()
    else
        gradeCfg = self:_GetGradeCfg(levelType)
        score = data:GetBossSingleTotalScore()
        hasRank = not data:IsSelfRankInfoEmpty()
        rank = data:GetSelfRankInfoRank()
        totalRank = data:GetSelfRankInfoTotalRank()
    end

    if not gradeCfg then
        self.PanelInformation.gameObject:SetActiveEx(false)
        return
    end

    -- 两张区间表图标列名不同：普通分区是 BossSingleGrade.Icon，鏖战点是 BossSingleChallengeGrade.LevelIcon
    local gradeIconPath
    if isChallenge then
        gradeIconPath = gradeCfg.LevelIcon
    else
        gradeIconPath = gradeCfg.Icon
    end
    self.ImgIcon:SetRawImage(gradeIconPath)
    self.TxtName.text = gradeCfg.LevelName

    if score <= 0 then
        -- Text.stab 暂无"暂未挑战"专用 key；补 key 并重导 text bytes 后替换这里
        self.Txtpoint.text = XUiHelper.GetText("None")
        self.TxtScoreNum.text = ""
        return
    end

    self.Txtpoint.text = tostring(score)
    self.TxtScoreNum.text = self:_FormatRankText(gradeCfg, hasRank, rank, totalRank)
end

---排名文本：沿用旧囚笼口径——前 BossSingleMaxRanCount(99) 名显示名次，其余显示百分比（最小 1%）
function XUiActivityEntryBossSingle:_FormatRankText(gradeCfg, hasRank, rank, totalRank)
    if NO_RANK_GRADE_TYPES[gradeCfg.GradeType] then
        return ""
    end
    if not XFunctionManager.CheckInTimeByTimeId(gradeCfg.RankTimeId, true) then
        return ""
    end
    if not hasRank or rank <= 0 or totalRank <= 0 then
        return ""
    end

    local maxRankCount = XMVCA.XFubenBossSingle:GetMaxRankCount()
    if maxRankCount > 0 and rank <= maxRankCount then
        return tostring(math.floor(rank))
    end

    local percent = math.max(math.floor(rank / totalRank * 100), 1)
    return XUiHelper.GetText("BossSinglePercentDesc", percent)
end

---鏖战点信息可切换：新版数据 + 终极区 + 有鏖战数据 + 历史最高讨伐值达解锁分
---（重置功能开启时当前分会归零，解锁状态按 BestRecord 判，与 XFubenBossSingleControl:CheckChallengeOpen 同口径）
function XUiActivityEntryBossSingle:_CanShowChallengeInfo(data)
    if not data:IsNewVersion() then
        return false
    end
    if not XMVCA.XFubenBossSingle:IsInLevelTypeExtreme() then
        return false
    end
    if not data:CheckHasChallengeData() then
        return false
    end
    local challengeGradeCfg = self:_GetChallengeGradeCfg(CHALLENGE_LEVEL_TYPE)
    if not challengeGradeCfg then
        return false
    end
    return data:GetBossSingleTotalScoreBestRecord() >= (challengeGradeCfg.NeedScore or 0)
end

function XUiActivityEntryBossSingle:_GetGradeCfg(levelType)
    if not XTool.IsNumberValid(levelType) then
        return nil
    end
    return self.RootUi:GetControl():GetSubTableRow(BOSS_SINGLE_GRADE_PATH, levelType, BOSS_SINGLE_GRADE_TABLE)
end

function XUiActivityEntryBossSingle:_GetChallengeGradeCfg(levelType)
    return self.RootUi:GetControl():GetSubTableRow(BOSS_SINGLE_CHALLENGE_GRADE_PATH, levelType,
        BOSS_SINGLE_CHALLENGE_GRADE_TABLE)
end

--endregion

--region 功能按钮

function XUiActivityEntryBossSingle:_RefreshFuncBtn()
    local data = XMVCA.XFubenBossSingle:GetBossSingleData()
    -- 未选择分区（ChooseAble=0）属合法空态：讨伐值奖励按分区配置，旧奖励面板也依赖分区行；
    -- 此时只留商店入口，避免打开没有档位的奖励层
    local canShowReward = data:GetBossSingleLevelType() ~= BossSingleLevelType.ChooseAble
    local taskComp = self:GetCommonComp("FuncBtnTask")
    taskComp:SetDefaultNameKey("ActivityCenterSeasonMissions") -- 本期任务
    taskComp:Show(canShowReward)
    if canShowReward then
        -- CheckConditions 把条件返回值归一成 boolean；直接透传 -1 会让 SetActiveEx 恒真，领完奖红点也灭不掉
        local reddot = XRedPointManager.CheckConditions(BOSS_SINGLE_REWARD_CONDITIONS)
        local gotCount, totalCount = self:_GetScoreRewardProgress()
        -- name 传空 → 落 SetDefaultNameKey 声明的默认文案
        taskComp:ShowPermanentState(nil, gotCount, totalCount, reddot)
        -- 无档位数据属合法空态：隐藏进度文本，避免露出 ShowPermanentState 的 0/0 占位
        taskComp:SetTextActive(taskComp.TxtType.TaskNum, totalCount > 0)
    end

    local shopComp = self:GetCommonComp("FuncBtnShop")
    shopComp:SetDefaultShopNameKey("ActivityCenterSpecialShop2") -- 囚笼商店
    shopComp:Show(true)
    -- shopName 传空 → 落 SetDefaultShopNameKey 声明的默认文案
    shopComp:ShowPermanentState(false, nil)
end

---讨伐值奖励档位进度：已领取档位数 / 当前分区总档位数
---口径对齐面板 XUiGridBossScore：领取状态以配置表主键 Id 记录（服务端回写 AddRewardId(Id)），
---不是 RewardId 字段；档位集合取当前 LevelType 的 RewardGroupId 分组，Score 已升序
---@return number gotCount
---@return number totalCount
function XUiActivityEntryBossSingle:_GetScoreRewardProgress()
    local data = XMVCA.XFubenBossSingle:GetBossSingleData()
    local configs = XMVCA.XFubenBossSingle:GetScoreRewardConfig(data:GetBossSingleLevelType())
    if not configs or #configs <= 0 then
        return 0, 0
    end

    local rewardIds = data:GetBossSingleRewardIdList()
    local gotMap = {}
    for _, rewardId in pairs(rewardIds or {}) do
        gotMap[rewardId] = true
    end

    local gotCount = 0
    for _, config in ipairs(configs) do
        if gotMap[config.Id] then
            gotCount = gotCount + 1
        end
    end

    return gotCount, #configs
end

--endregion

--region 点击

function XUiActivityEntryBossSingle:_OnShopClick()
    XLuaUiManager.Open("UiShop", XShopManager.ShopType.Boss)
end

---本周奖励：打开囚笼讨伐值奖励独立面板（UiFubenBossSinglePanelScoreInfo，与 UiObtain 同在 Normal 栈）；
---与囚笼主面板"本周奖励"共用同一面板，数据链 Agency 直取，不再直达 UiFubenBossSingle 全屏主面板
function XUiActivityEntryBossSingle:_OnRewardClick()
    XLuaUiManager.Open("UiFubenBossSinglePanelScoreInfo")
end

function XUiActivityEntryBossSingle:_OnChangeClick()
    self._ShowChallengeInfo = not self._ShowChallengeInfo
    self:_RequestRankInfo()
    self:OnRefreshExtra()
end

--endregion

--region 数据请求

---按当前显示态请求自身排名（普通/终极区与鏖战点是两套数据，服务端回包走 EVENT_FUBEN_SINGLE_BOSS_RANK_SYNC）
function XUiActivityEntryBossSingle:_RequestRankInfo()
    local data = XMVCA.XFubenBossSingle:GetBossSingleData()
    local useChallenge = self._ShowChallengeInfo and self:_CanShowChallengeInfo(data)

    if useChallenge then
        local challengeData = XMVCA.XFubenBossSingle:GetChallengeSingleData()
        if not challengeData:IsSelfRankInfoEmpty() or self._IsRequestingChallengeRank then
            return
        end
        self._IsRequestingChallengeRank = true
        XMVCA.XFubenBossSingle:RequestChallengeSelfRank(function()
            self._IsRequestingChallengeRank = nil
            if self:IsValid() then
                self:OnRefreshExtra()
            end
        end)
        return
    end

    if not data:IsSelfRankInfoEmpty() or self._IsRequestingSelfRank then
        return
    end
    self._IsRequestingSelfRank = true
    XMVCA.XFubenBossSingle:RequestSelfRank(function()
        self._IsRequestingSelfRank = nil
        if self:IsValid() then
            self:OnRefreshExtra()
        end
    end)
end

---标题区倒计时：本期剩余时间（秒），与旧入口 XCountDown("SingleBossReset") 同源
function XUiActivityEntryBossSingle:_GetRemainTime()
    return XMVCA.XFubenBossSingle:GetBossSingleData():GetBossSingleRemainTime()
end

--endregion

--region 红点 GO 注册（Agency 子节点接管 ReddotObj SetActive）

function XUiActivityEntryBossSingle:_RegisterRedPointGOs()
    if not self.Config or self._RedPointRegistered then
        return
    end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    local gotoComp = self:GetCommonComp("GotoBtn")
    local gotoBtn = gotoComp and gotoComp.Btn
    if taskBtn and taskBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    if gotoBtn and gotoBtn.ReddotObj then
        agency:RegisterRedPointGO(id .. ".GotoBtn", gotoBtn.ReddotObj)
    end
    self._RedPointRegistered = true
    agency:ForceRefreshActivity(id)
end

function XUiActivityEntryBossSingle:_UnregisterRedPointGOs()
    if not self._RedPointRegistered or not self.Config then
        return
    end
    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    local taskBtn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    local shopBtn = self:GetCommonComp("FuncBtnShop"):GetBtn()
    local gotoComp = self:GetCommonComp("GotoBtn")
    local gotoBtn = gotoComp and gotoComp.Btn
    if taskBtn and taskBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnTask", taskBtn.ReddotObj)
    end
    if shopBtn and shopBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".FuncBtnShop", shopBtn.ReddotObj)
    end
    if gotoBtn and gotoBtn.ReddotObj then
        agency:UnregisterRedPointGO(id .. ".GotoBtn", gotoBtn.ReddotObj)
    end
    self._RedPointRegistered = nil
end

---ReddotObj 已注册到 Agency 子节点，由 Agency Refresh 自动 SetActive；
---本方法只触发活动节点重算，不直调 XRedPointManager.CheckConditions
function XUiActivityEntryBossSingle:OnRefreshExtraRedPoint()
    if not self.Config then
        return
    end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

--endregion

--region 事件

function XUiActivityEntryBossSingle:_OnBossSingleDataSync()
    if not self:IsValid() then
        return
    end
    self:OnRefreshExtra()
end

---XUiNode:InitNode 在 Ctor 期取事件列表，那时 self.Config 还是 nil，列表必须静态
function XUiActivityEntryBossSingle:OnGetLuaEvents()
    return { XEventId.EVENT_BOSS_SINGLE_GET_REWARD }
end

---领奖只派 EVENT_BOSS_SINGLE_GET_REWARD（不派 BOSS_SYNC），按钮计数与红点不会自行刷新
function XUiActivityEntryBossSingle:OnNotify(event)
    if event ~= XEventId.EVENT_BOSS_SINGLE_GET_REWARD then
        return
    end
    -- FuncBtnTask 的红点条件没声明 GetSubEvents，不主动标脏整棵活动子树就不会重算
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    self:OnRefreshExtra()
end

--endregion

return XUiActivityEntryBossSingle
