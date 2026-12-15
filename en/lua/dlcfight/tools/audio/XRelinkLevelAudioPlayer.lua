--v9
---@class XRelinkLevelAudioPlayer Relink关卡交互语音播放器
---@field _wrestleEffortStage number 发力阶段：0未开始，1已播发力1，2发力2阶段，3发力3阶段
---@field _wrestleEffortDuration number 本场角力发力累计时长，Clash和Punish均持续计时
---@field _wrestleEffortCdTimer number 下一次发力语音的剩余冷却时间
---@field _wrestleEffortActive boolean 当前是否处于Clash或Punish发力计时阶段
local XRelinkLevelAudioPlayer = XClass(nil, "XRelinkLevelAudioPlayer")
local EFightCVAction = require("Enum/XFightCVAction")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")

--[角力语音] Boss身份与CvKind按模板Name解析，避免多难度NPC模板ID变化导致漏判/漏配。
--Name为内部配置名（非本地化显示名）；新难度沿用同一Boss名即可，无需维护ID列表。
local BOSS_CV_KIND_BY_NAME = {
    ["千子"] = 8056,
    ["巴拉德·铁殇"] = 8112,
}
local WRESTLE_EFFORT2_INTERVAL = 2
local WRESTLE_EFFORT3_INTERVAL = 3
local WRESTLE_EFFORT3_START_TIME = 4.5
local CHAIN_FINAL_ACTION_ID = 1200001

local function NormalizeBossName(name)
    if type(name) ~= "string" then
        return ""
    end
    --兼容配置中“千子”与千子两种写法；精确匹配，左右触手不会误判。
    name = name:gsub("“", ""):gsub("”", ""):gsub("%s+", "")
    return name
end

---按Boss名称取FightCV的NpcCvKind；未知Boss返回0，沿用NPC自身CvKind（查不到配置时静默不播）。
function XRelinkLevelAudioPlayer:GetBossCvKind(bossUUID)
    if not bossUUID or bossUUID == 0 then
        return 0
    end
    local template = self._proxy:GetNpcTemplate(bossUUID)
    if not template then
        return 0
    end
    return BOSS_CV_KIND_BY_NAME[NormalizeBossName(template.Name)] or 0
end

function XRelinkLevelAudioPlayer:IsChikoBoss(bossUUID)
    return self:GetBossCvKind(bossUUID) == 8056
end

function XRelinkLevelAudioPlayer:IsChikoWrestleSpeaker(npcUUID)
    if not self:IsChikoBoss(self._wrestleBossUUID) then
        return false
    end
    local template = self._proxy:GetNpcTemplate(npcUUID)
    return template and template.Id == 1054
end

--region 生命周期
---构造器
---@param proxy XDlcCSharpFuncs
function XRelinkLevelAudioPlayer:Ctor(proxy)
    self._proxy = proxy --脚本代理对象，通过它来调用战斗程序开放的函数接口。
end

---初始化
---@param cvKind number @关卡使用的CV种类(一般使用1200)
function XRelinkLevelAudioPlayer:Init(cvKind)
    --- cv种类
    self._cvKind = cvKind

    -- cv种类如果不合法则默认设置为1200
    if self._cvKind == nil or math.type(cvKind) ~= "integer" then
        self._cvKind = 1200
    end

    self._cvEventMagics = {
        CounterWarning = 1000507,
        HighDmgSkillWarning = 1000508,
        PraiseCounterSuccess = 1000509,
        PlayerLowLife = 1000511,
        --[TC/FC分句] 仅1000552保留为FC/TC共用首左T0，其余旧分句buff在此屏蔽，防止旧Logic播放器双响
        TCCastLine1 = 1000552,
        TCCastLine2 = 1000553,
        FCCastLine1 = 1000554,
        FCCastLine2 = 1000555,
        FCCastLine3 = 1000556,
        --[破韧追击/角力成功QTE] 通用CVEvent标记buff
        BreakPursuit = 1000557,
        WrestleSuccessUltimate = 1000558,
        --[角力2.0语音] 入场/非T弹刀成功（僵持发力由3064与Clash/Punish计时驱动，Loop为混合树无帧事件）
        WrestleEnter = 1000559,
        NonTParrySuccess = 1000561,
        --[已废弃-待review] 联弹/旧版TC·FC齐播驱动buff：1000501/1000502/1000503/1000504/1000505/1000506（表侧配置保留不删）
    }

    ---@class CVActionCoolDown
    ---@field coolDown number
    ---@field timer number
    ---@field beginTimer number

    ---@type table<int, CVActionCoolDown>
    self._actionCDs = {
        [EFightCVAction.CounterWarning] = { coolDown = 14, timer = 0, beginTimer = 0 },
        [EFightCVAction.PraiseCounterSuccess] = { coolDown = 10, timer = 0, beginTimer = 0 },
        [EFightCVAction.HighDmgSkillWarning] = { coolDown = 14, timer = 0, beginTimer = 0 }
    }

    ---@type table<int, bool>
    self._actionValidations = {}
    for k, actionId in pairs(EFightCVAction) do
        self._actionValidations[actionId] = true
    end

    for actionType, coolDown in pairs(self._actionCDs) do
        coolDown.timer = coolDown.beginTimer
    end

    --- 上一个说弹刀警告的NpcUUID
    self._counterWarningLastNpcUUID = nil

    self._bufferedChainLevel = 2

    --[角力2.0语音] 当前角力上下文与僵持发力计时控制
    self._wrestleId = 0
    self._wrestleBossUUID = 0
    self._wrestleTRoleUUID = 0
    self._wrestleEffortStage = 0
    self._wrestleEffortDuration = 0
    self._wrestleEffortCdTimer = 0
    self._wrestleEffortActive = false
    self._wrestleBossNearLossPlayed = false --boss将要失败嘲笑只播一次

    self._canPraiseFullChainSuccess = false
    self._praiseFullChainSuccessTimer = 0

    self._hasSelicaPraiseFullChainSuccess = false
    self._praiseFullChainSuccessMemberADelay = 2.75
    self._hasMemberAPraiseFullChainSuccess = false
    self._praiseFullChainSuccessMemberA = nil
    self._praiseFullChainSuccessMemberBDelay = 4
    self._hasMemberBPraiseFullChainSuccess = false
    self._praiseFullChainSuccessMemberB = nil

    --[已废弃-待review] 旧版TC/FC齐播字段：_hasFullChainShowCv/_fullChainShowCvTimer/_fullChainShowCvDelay=2/_chainNpcListBuffer（分句改由buff 1000512-1000516驱动）

    -- 注册事件
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcEnterOverDrive)
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.CastFullChainFinalSkill)
    self._proxy:RegisterEvent(EWorldEvent.FullChainShowStart)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent) -- TC/FC共用碎镜终结动作的结束帧
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Start)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2StageChanged)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Result)
end

---更新
function XRelinkLevelAudioPlayer:Update(dt)
    if self._canPraiseFullChainSuccess then
        if self._praiseFullChainSuccessMemberA ~= nil and
                not self._hasMemberAPraiseFullChainSuccess and
                self._praiseFullChainSuccessTimer >= self._praiseFullChainSuccessMemberADelay then
            self:PlayNpcCV(self._praiseFullChainSuccessMemberA, 0, EFightCVAction.PraiseLinkTime, EAudioLuaFuncSyncType.All)
            self._hasMemberAPraiseFullChainSuccess = true
        end

        if self._praiseFullChainSuccessMemberB ~= nil and
                not self._hasMemberBPraiseFullChainSuccess and
                self._praiseFullChainSuccessTimer >= self._praiseFullChainSuccessMemberBDelay then
            self:PlayNpcCV(self._praiseFullChainSuccessMemberB, 0, EFightCVAction.PraiseLinkTime, EAudioLuaFuncSyncType.All)
            self._hasMemberBPraiseFullChainSuccess = true
        end

        self._praiseFullChainSuccessTimer = self._praiseFullChainSuccessTimer + dt
        if self._hasSelicaPraiseFullChainSuccess and self._hasMemberAPraiseFullChainSuccess and self._hasMemberBPraiseFullChainSuccess then
            self._canPraiseFullChainSuccess = false
        end
    end

    --[已废弃-待review] 旧版TC/FC 2s齐播逻辑已移除（FullChainShowStart驱动，分句改由buff 1000512-1000516驱动）

    self:UpdateWrestleEffort(dt)
    self:CoolDownUpdate(dt)
end

---结束
function XRelinkLevelAudioPlayer:Terminate()
    -- 避免关卡其他地方注册事件，不进行取消注册，关卡生命周期结束自动取消
end
--endregion

--region 事件处理
---事件处理入口
---@param eventType @事件类型
---@param eventArgs @事件数据
function XRelinkLevelAudioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcBrokenAfter then
        self:OnNpcBrokenAfter(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.MagicId)
    end
    if eventType == EWorldEvent.NpcEnterOverDrive then
        self:OnNpcEnterOverDrive(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcODBreakAfter then
        self:OnNpcODBreakAfter(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcWaitRevive then
        self:OnNpcWaitReviveEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.NpcAddBuff then
        self:OnNpcAddBuffEvent(eventArgs.CasterUUID, eventArgs.NpcUUID, eventArgs.BuffTableId, eventArgs.BuffKinds, eventArgs.BuffId)
    end
    if eventType == EWorldEvent.CastFullChainFinalSkill then
        self:OnCastFullChainFinalSkill(eventArgs.GamePlayActive, eventArgs.IsInChain, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel)
    end
    if eventType == EWorldEvent.FullChainShowStart then
        self:OnFullChainShowStart(eventArgs.GamePlayActive, eventArgs.ChainNpcList, eventArgs.ChainLevel)
    end
    if eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent
        and eventArgs.SkillActionId == CHAIN_FINAL_ACTION_ID
        and eventArgs.EventName == "FullChainMirrorEnd" then
        -- TC与FC都在碎镜收尾帧直接播放赛利卡播报。
        self:PlayLevelCV(self._cvKind, EFightCVAction.PraiseFullChainSuccess, EAudioLuaFuncSyncType.All)
    end
    if eventType == EWorldEvent.Wrestle2Start then
        self:OnWrestle2Start(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.IsResume)
    end
    if eventType == EWorldEvent.Wrestle2StageChanged then
        self:OnWrestle2StageChanged(eventArgs.Stage, eventArgs.IsResume, eventArgs.TRoleUUID, eventArgs.BossUUID)
    end
    if eventType == EWorldEvent.Wrestle2Result then
        self:OnWrestle2Result(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.Result)
    end
end

---Npc破韧后
---@param launcherUUID number 发起者的UUID
---@param targetUUID number 目标的UUID
---@param magicId number Magic的配表Id
function XRelinkLevelAudioPlayer:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    self:PlayLevelCV(self._cvKind, EFightCVAction.Broken, EAudioLuaFuncSyncType.All)
end

---Npc 进入OD
---@param targetUUID number 目标的UUID
function XRelinkLevelAudioPlayer:OnNpcEnterOverDrive(targetUUID)
    self:PlayLevelCV(self._cvKind, EFightCVAction.EnterOverDriveWarning, EAudioLuaFuncSyncType.All)
end


---Npc OD Break后
---@param targetUUID number 目标的UUID
function XRelinkLevelAudioPlayer:OnNpcODBreakAfter(targetUUID)
    self:PlayLevelCV(self._cvKind, EFightCVAction.OverDriveBreak, EAudioLuaFuncSyncType.All)
end

---Npc等待复活
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XRelinkLevelAudioPlayer:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    -- 存货玩家大于1时才考虑播放
    if #self:GetValidPlayers(true, nil) <= 1 then
        return
    end
    self:PlayLevelCV(self._cvKind, EFightCVAction.TeammateDown, EAudioLuaFuncSyncType.All)
end

---Npc添加Buff
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XRelinkLevelAudioPlayer:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if buffId == self._cvEventMagics.BreakPursuit or buffId == self._cvEventMagics.WrestleSuccessUltimate then
        XLog.Warning("[QTECVDebug] 收到CV标记 buffId=", buffId, " npcUUID=", npcUUID, " casterNPCUUID=", casterNpcUUID)
    end
    -- 弹刀技警告
    if buffId == self._cvEventMagics.CounterWarning then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.CounterWarning, EAudioLuaFuncSyncType.All)
    end

    -- 弹刀成功的提示
    if buffId == self._cvEventMagics.PraiseCounterSuccess then
        local playerId = self:GetArrRandomEle(self:GetValidPlayers(true, { npcUUID }))
        if playerId ~= nil then
            self:PlayNpcCV(playerId, 0, EFightCVAction.PraiseCounterSuccess, EAudioLuaFuncSyncType.All)
        end
    end

    -- 高强度普通技能警告
    if buffId == self._cvEventMagics.HighDmgSkillWarning then
        self:PlayLevelCV(self._cvKind, EFightCVAction.HighDmgSkillWarning, EAudioLuaFuncSyncType.All)
    end

    --[已废弃-待review] 角力联弹CV四分支已移除（buff 1000501/1000502/1000505/1000506，表侧配置保留不删）

    -- 残血提醒
    if buffId == self._cvEventMagics.PlayerLowLife then
        local targetPlayer = self:GetArrRandomEle(self:GetValidPlayers(true, { npcUUID }))
        if targetPlayer ~= nil then
            self:PlayNpcCV(targetPlayer, 0, EFightCVAction.LowLifeWarning, EAudioLuaFuncSyncType.All)
        end
    end

    --[TC/FC分句] 连锁演出分句语音：演出动作帧事件按时间点挂定制buff；TC与FC共用左/右位次特写动作，按连锁段数过滤
    if buffId == self._cvEventMagics.TCCastLine1 and self._bufferedChainLevel == 2 then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.TCCastLine1, EAudioLuaFuncSyncType.All)
    end
    if buffId == self._cvEventMagics.TCCastLine2 and self._bufferedChainLevel == 2 then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.TCCastLine2, EAudioLuaFuncSyncType.All)
    end
    if buffId == self._cvEventMagics.FCCastLine1 and self._bufferedChainLevel == 3 then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.FCCastLine1, EAudioLuaFuncSyncType.All)
    end
    if buffId == self._cvEventMagics.FCCastLine2 and self._bufferedChainLevel == 3 then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.FCCastLine2, EAudioLuaFuncSyncType.All)
    end
    if buffId == self._cvEventMagics.FCCastLine3 and self._bufferedChainLevel == 3 then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.FCCastLine3, EAudioLuaFuncSyncType.All)
    end

    XRelinkChainAudioPlayer.PlayTeamSkillCvOnBuff(self, npcUUID, buffId)

    --[角力2.0] 坦克位成功触发角力：T位Enter动作0帧挂载
    if buffId == self._cvEventMagics.WrestleEnter then
        self:PlayNpcCV(npcUUID, 0, EFightCVAction.WrestleEnter, EAudioLuaFuncSyncType.All)
    end

    --[角力2.0] 非T位弹刀成功：随机二选一（单条角色37/38配同CvId，随机无感）
    if buffId == self._cvEventMagics.NonTParrySuccess then
        local cvAction = self._proxy:Random(1, 2) == 1 and EFightCVAction.NonTParrySuccessA or EFightCVAction.NonTParrySuccessB
        self:PlayNpcCV(npcUUID, 0, cvAction, EAudioLuaFuncSyncType.All)
    end

end

---FullChainSkill释放！
---@param gameplayActive number 是否开启玩法
---@param isInChain number 是否在连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
function XRelinkLevelAudioPlayer:OnCastFullChainFinalSkill(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel)
    -- 缓存连锁段数
    self._bufferedChainLevel = chainLevel

    self._canPraiseFullChainSuccess = true
    self._hasSelicaPraiseFullChainSuccess = true -- 赛利卡由碎镜结束帧另行调度，此处仅保留队员夸夸完成判定。

    self._hasMemberAPraiseFullChainSuccess = false
    self._praiseFullChainSuccessMemberA = self:GetArrRandomEle(self:GetValidPlayersInList(chainNpcList, true, { }))

    self._hasMemberBPraiseFullChainSuccess = false
    if self._praiseFullChainSuccessMemberA ~= nil then
        self._praiseFullChainSuccessMemberB = self:GetArrRandomEle(self:GetValidPlayersInList(chainNpcList, true, {self._praiseFullChainSuccessMemberA}))
    end

    self._praiseFullChainSuccessTimer = 0
end
--endregion

--region 关卡音效播放接口
--- 关卡播放语音接口：战斗胜利
function XRelinkLevelAudioPlayer:PlayAudioFightWin()
    self:PlayLevelCV(self._cvKind, EFightCVAction.NotifyEnemyDead, EAudioLuaFuncSyncType.All)
end

--- 关卡播放语音接口：战斗失败（玩家团灭）
function XRelinkLevelAudioPlayer:PlayAudioFightLose()
    self:PlayLevelCV(self._cvKind, EFightCVAction.AllCharacterEliminated, EAudioLuaFuncSyncType.All)
end

---FullChainSkill表演开始
---@param gameplayActive number 是否开启玩法
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
function XRelinkLevelAudioPlayer:OnFullChainShowStart(gameplayActive, chainNpcList, chainLevel)
    --[TC/FC分句] 仅缓存连锁段数供分句buff过滤
    self._bufferedChainLevel = chainLevel
end

--region 角力2.0语音
---角力开始：缓存上下文 + boss挑衅（快照对齐不重播一次性语音）
function XRelinkLevelAudioPlayer:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
    self._wrestleBossUUID = bossUUID
    self._wrestleTRoleUUID = tRoleUUID
    self._wrestleId = wrestleId
    self._wrestleEffortStage = 0
    self._wrestleEffortDuration = 0
    self._wrestleEffortCdTimer = 0
    self._wrestleEffortActive = false
    self._wrestleBossNearLossPlayed = false
    if isResume then
        return
    end
    self:PlayNpcCV(bossUUID, self:GetBossCvKind(bossUUID), EFightCVAction.BossWrestleEnterTaunt, EAudioLuaFuncSyncType.All)
end

---进僵持：仅每场首次播放发力1；惩罚返回后接续原计时，不重复播放
---@param stage number
---@param isResume boolean
---@param tRoleUUID number
---@param bossUUID number
function XRelinkLevelAudioPlayer:OnWrestle2StageChanged(stage, isResume, tRoleUUID, bossUUID)
    self._wrestleEffortActive = stage == EWrestle2Stage.Clash or stage == EWrestle2Stage.Punish
    if isResume then
        return
    end
    if stage == EWrestle2Stage.Clash and self._wrestleEffortStage == 0 and tRoleUUID and tRoleUUID ~= 0 then
        self:PlayNpcCV(tRoleUUID, 0, EFightCVAction.WrestleClashEffort1, EAudioLuaFuncSyncType.All)
        self._wrestleEffortStage = 1
        self._wrestleEffortCdTimer = WRESTLE_EFFORT2_INTERVAL
    end

    --[角力2.0] 进入惩罚阶段（配置 PunishThresholdList[0]=30）：boss嘲笑玩家，每场角力只播一次
    if stage == EWrestle2Stage.Punish and not self._wrestleBossNearLossPlayed and bossUUID and bossUUID ~= 0 then
        self:PlayNpcCV(bossUUID, self:GetBossCvKind(bossUUID), EFightCVAction.BossWrestleNearLoss, EAudioLuaFuncSyncType.All)
        self._wrestleBossNearLossPlayed = true
    end
end

---角力发力计时：Clash和Punish均持续计时，发力2每2秒一次，累计4.5秒后切换为发力3并改为每3秒一次
---@param dt number
function XRelinkLevelAudioPlayer:UpdateWrestleEffort(dt)
    if not self._wrestleEffortActive or self._wrestleEffortStage == 0 then
        return
    end
    self._wrestleEffortDuration = self._wrestleEffortDuration + dt
    self._wrestleEffortCdTimer = self._wrestleEffortCdTimer - dt
    if self._wrestleEffortCdTimer > 0 then
        return
    end

    local cvAction = EFightCVAction.WrestleClashEffort2
    local interval = WRESTLE_EFFORT2_INTERVAL
    if self._wrestleEffortDuration >= WRESTLE_EFFORT3_START_TIME then
        cvAction = EFightCVAction.WrestleClashEffort3
        interval = WRESTLE_EFFORT3_INTERVAL
        self._wrestleEffortStage = 3
    else
        self._wrestleEffortStage = 2
    end
    self:PlayNpcCV(self._wrestleTRoleUUID, 0, cvAction, EAudioLuaFuncSyncType.All)
    self._wrestleEffortCdTimer = interval
end

---角力结果：T位失败受击气音 + boss成功认可 + 千子对比安卡彩蛋（延迟1.5s形成对话）
function XRelinkLevelAudioPlayer:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result)
    --[角力2.0语音] 失败：T位本人受击气音（通用HurtVoiceA/B/C），Random同步随机三选一；Abort不播
    if result == EWrestle2Result.Fail then
        if tRoleUUID and tRoleUUID ~= 0 then
            local roll = self._proxy:Random(1, 3)
            local cvAction = roll == 1 and EFightCVAction.HurtVoiceA
                or roll == 2 and EFightCVAction.HurtVoiceB
                or EFightCVAction.HurtVoiceC
            self:PlayNpcCV(tRoleUUID, 0, cvAction, EAudioLuaFuncSyncType.All)
        end
        return
    end
    if result ~= EWrestle2Result.Success then
        return
    end
    self:PlayNpcCV(bossUUID, self:GetBossCvKind(bossUUID), EFightCVAction.BossWrestleSuccessPraise, EAudioLuaFuncSyncType.All)

    if self:IsChikoBoss(bossUUID) then
        local tTemplate = self._proxy:GetNpcTemplate(tRoleUUID)
        if tTemplate and tTemplate.Id == 1054 then
            self._proxy:AddTimerTask(1.5, function()
                self:PlayNpcCV(bossUUID, 8056, EFightCVAction.BossWrestleChikoBiankaEgg, EAudioLuaFuncSyncType.All)
            end)
        end
    end
end
--endregion
--endregion

--region音效播放
---播放关卡CV，代理无效则不执行逻辑
function XRelinkLevelAudioPlayer:PlayLevelCV(npcCvKind, actionId, syncType)
    if self._proxy == nil then
        return
    end
    if self:IsActionInCD(actionId) then
        return
    end
    if not self:CheckCvActionValidation(actionId) then
        return
    end

    self._proxy:PlayLevelCV(npcCvKind, actionId, syncType)
    self:EnterCD(actionId)
end

---播放角色CV，代理无效则不执行逻辑
function XRelinkLevelAudioPlayer:PlayNpcCV(npcUUID, npcCvKind, actionId, syncType)
    if self._proxy == nil then
        return
    end
    if self:IsActionInCD(actionId) then
        return
    end
    if not self:CheckCvActionValidation(actionId) then
        return
    end

    self._proxy:PlayNpcCV(npcUUID, npcCvKind, actionId, syncType)
    self:EnterCD(actionId)
end
--endregion

--region 音效冷却
function XRelinkLevelAudioPlayer:CoolDownUpdate(dt)
    for actionType, coolDown in pairs(self._actionCDs) do
        coolDown.timer = coolDown.timer - dt
    end
end

function XRelinkLevelAudioPlayer:IsActionInCD(actionId)
    local coolDown = self._actionCDs[actionId]

    if coolDown == nil then
        return false
    end

    return coolDown.timer > 0
end

function XRelinkLevelAudioPlayer:EnterCD(actionId)
    local coolDown = self._actionCDs[actionId]

    if coolDown == nil then
        return
    end

    coolDown.timer = coolDown.coolDown
end
--endregion

--region 工具
---数组里随机选择一个元素
---@param list table
function XRelinkLevelAudioPlayer:GetArrRandomEle(array)
    if array == nil or #array == 0 then
        return nil
    end

    if #array == 1 then
        return array[1]
    end

    return array[self._proxy:Random(1, #array)]
end

function XRelinkLevelAudioPlayer:GetValidPlayersInList(players, checkDeath, exceptedTargets)
    local validPlayers = {}
    for i, player in ipairs(players) do
        if self:CheckPlayer(player, checkDeath) and not self:Contain(exceptedTargets, player) then
            table.insert(validPlayers, player)
        end
    end

    return validPlayers
end

function XRelinkLevelAudioPlayer:GetValidPlayers(checkDeath, exceptedTargets)
    return self:GetValidPlayersInList(self._proxy:GetPlayerNpcList(), checkDeath, exceptedTargets)
end

function XRelinkLevelAudioPlayer:CheckPlayer(npcUUID, checkDeath)
    -- 仅处理当前关卡内仍存在的玩家NPC，避免跨关或销毁后调用IsNpcDead报错
    local result = npcUUID ~= nil and npcUUID ~= 0 and self._proxy:CheckActorExist(npcUUID)
    if checkDeath and result then
        result = result and not self._proxy:IsNpcDead(npcUUID)
    end
    return result
end

function XRelinkLevelAudioPlayer:Contain(tableToCheck, target)
    if tableToCheck == nil then
        return false
    end

    for k, v in pairs(tableToCheck) do
        if v == target then
            return true
        end
    end

    return false
end

---新版分句由关卡表现脚本播放，关闭本关的旧分句，避免同一句重复播放。
function XRelinkLevelAudioPlayer:DisableLegacyChainCastCv()
    self:SetCvActionValidation(EFightCVAction.TCCastLine1, false)
    self:SetCvActionValidation(EFightCVAction.TCCastLine2, false)
    self:SetCvActionValidation(EFightCVAction.FCCastLine1, false)
    self:SetCvActionValidation(EFightCVAction.FCCastLine2, false)
    self:SetCvActionValidation(EFightCVAction.FCCastLine3, false)
end

--- 设置CvAction可用性
--- @param actionId int @ CvAction的ID
--- @param isValid bool @ 是否可用
function XRelinkLevelAudioPlayer:SetCvActionValidation(actionId, isValid)
    if self._actionValidations[actionId] == nil then
        return false
    end
    self._actionValidations[actionId] = isValid
end

--- 检测指定CvAction是否可用
function XRelinkLevelAudioPlayer:CheckCvActionValidation(actionId)
    if self._actionValidations[actionId] == nil then
        return true
    end
    return self._actionValidations[actionId]
end
--endregion

--region 调试
function XRelinkLevelAudioPlayer:Log(text)
    XLog.Debug("Relink关卡音频播放器: " .. tostring(text))
end
--endregion

return XRelinkLevelAudioPlayer