--v11
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local EFightCVAction = require("Enum/XFightCVAction")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XRelinkChainAudioPlayer Relink连锁演出分句语音播放器（客户端Present层）
---@field _proxy XDlcCSharpFuncs
---@field _bufferedChainLevel number
---@field _chainNpcList number[] 原角色UUID：FC为主/左次/右次，TC为左次/右次，允许同模板重复角色
---@field _chainNpcListCount number
---@field _chainVoiceStarted boolean 本轮是否已收到首左T0通知
---@field _chainVoicePending boolean 是否已收到T0但仍在等待角色列表
---@field _chainVoiceActive boolean
---@field _chainVoiceStartTime number 首句播放时的战斗时间，不受关卡时停影响。
---@field _chainVoiceTime number 距首句播放的战斗时间。
---@field _chainVoiceStage number 0未开始，1已播首句，2已播第二句，3已播FC第三句
local XRelinkChainAudioPlayer = XClass(nil, "XRelinkChainAudioPlayer")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
--[TC/FC分句] 仅左侧次特写动作0帧保留统一T0通知；通知假人的UUID不参与角色语音定位。
local CHAIN_VOICE_START_BUFF = 1000552
local TWO_CHAIN_LEVEL = 2
local FULL_CHAIN_LEVEL = 3
local TEAM_SKILL_CV_ACTIONS = {
    [1000500] = EFightCVAction.CastTeamworkSkill,
    [1000557] = EFightCVAction.BreakPursuit,
    [1000558] = EFightCVAction.WrestleSuccessUltimate,
    [1000562] = EFightCVAction.CastTeamworkSkillAlternate,
}
local CHAIN_SECOND_LINE_TIME = 1.3
local FULL_CHAIN_THIRD_LINE_TIME = 2.6

-- 动作语音只从关卡Logic的Buff事件转发一次；不在各端Present重新广播。
function XRelinkChainAudioPlayer.PlayTeamSkillCvOnBuff(audioPlayer, npcUUID, buffId)
    local actionId = TEAM_SKILL_CV_ACTIONS[buffId]
    if not actionId then
        return
    end
    if actionId == EFightCVAction.WrestleSuccessUltimate and audioPlayer:IsChikoWrestleSpeaker(npcUUID) then
        actionId = EFightCVAction.WrestleSuccessChikoEgg
    end
    audioPlayer:PlayNpcCV(npcUUID, 0, actionId, EAudioLuaFuncSyncType.All)
end

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XRelinkChainAudioPlayer:Ctor(proxy)
    self._proxy = proxy
    self._chainNpcList = {}
    self._chainNpcListCount = 0
    self:ResetChainVoice()
end

function XRelinkChainAudioPlayer:Init()
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.FullChainShowStart)
    self._proxy:RegisterEvent(EWorldEvent.FullChainStageEnd)
    if IsDebug then
        XLog.Warning("[连锁语音Debug] Present初始化完成，LevelId=" .. self._proxy:GetCurrentLevelId())
    end
end

function XRelinkChainAudioPlayer:Terminate()
    self:ResetChainVoice()
    -- 事件随关卡Present生命周期统一释放，无需单独注销。
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param eventType number
---@param eventArgs table
function XRelinkChainAudioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcAddBuff then
        self:OnNpcAddBuffEvent(eventArgs.NpcUUID, eventArgs.BuffTableId)
    elseif eventType == EWorldEvent.FullChainShowStart then
        self:OnFullChainShowStart(eventArgs.ChainLevel, eventArgs.ChainNpcList)
    elseif eventType == EWorldEvent.FullChainStageEnd then
        self:ResetChainVoice()
    end
end

---@param chainLevel number
---@param chainNpcList number[]
function XRelinkChainAudioPlayer:OnFullChainShowStart(chainLevel, chainNpcList)
    -- T0可能先于13005到达；已钉住T0的本轮状态必须保留，其余情况按新演出重置。
    if not self._chainVoiceStarted then
        self:ResetChainVoice()
    end
    self._bufferedChainLevel = chainLevel
    self:CacheChainNpcList(chainNpcList)
    self:TryStartChainVoice()
end

---@param npcUUID number 发出T0通知的演出假人UUID，仅用于调试
---@param buffId number 左侧次特写动作0帧挂载的FC/TC共用T0标记buff
function XRelinkChainAudioPlayer:OnNpcAddBuffEvent(npcUUID, buffId)
    if buffId ~= CHAIN_VOICE_START_BUFF or self._chainVoiceStarted then
        return
    end

    -- FC与TC共用Chain02左侧次特写，连锁段数只能取本轮上下文，不能由通知buff反推。
    local context = self._proxy:GetFullChainContext()
    local chainLevel = self._bufferedChainLevel
    if context and (context.ChainLevel == TWO_CHAIN_LEVEL or context.ChainLevel == FULL_CHAIN_LEVEL) then
        chainLevel = context.ChainLevel
    end
    if IsDebug then
        XLog.Warning("[连锁语音Debug] 收到T0：通知NpcUUID=" .. npcUUID .. "，BuffId=" .. buffId .. "，ChainLevel=" .. chainLevel)
    end

    self._bufferedChainLevel = chainLevel
    self._chainVoiceStarted = true
    self._chainVoicePending = true
    if context then
        self:CacheChainNpcList(context.NpcIdList)
    end
    self:TryStartChainVoice()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param _dt number 关卡时间增量，连锁时停期间为零，不用于分句计时。
function XRelinkChainAudioPlayer:Update(_dt)
    if not self._chainVoiceActive then
        return
    end

    self._chainVoiceTime = self._proxy:GetFightTime() - self._chainVoiceStartTime
    if self._bufferedChainLevel == TWO_CHAIN_LEVEL then
        if self._chainVoiceTime >= CHAIN_SECOND_LINE_TIME then
            self:PlayChainCv(self._chainNpcList[1], EFightCVAction.TCCastLine2)
            self:PlayChainCv(self._chainNpcList[2], EFightCVAction.TCCastLine2)
            self._chainVoiceStage = 2
            self._chainVoiceActive = false
        end
        return
    end

    if self._chainVoiceStage == 1 and self._chainVoiceTime >= CHAIN_SECOND_LINE_TIME then
        -- FC列表顺序为主特写、左侧次特写、右侧次特写；第二句只由右侧次特写和主特写播放。
        self:PlayChainCv(self._chainNpcList[3], EFightCVAction.FCCastLine2)
        self:PlayChainCv(self._chainNpcList[1], EFightCVAction.FCCastLine2)
        self._chainVoiceStage = 2
    end
    if self._chainVoiceStage == 2 and self._chainVoiceTime >= FULL_CHAIN_THIRD_LINE_TIME then
        self:PlayChainCv(self._chainNpcList[1], EFightCVAction.FCCastLine3)
        self:PlayChainCv(self._chainNpcList[2], EFightCVAction.FCCastLine3)
        self:PlayChainCv(self._chainNpcList[3], EFightCVAction.FCCastLine3)
        self._chainVoiceStage = 3
        self._chainVoiceActive = false
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---复制事件或即时上下文中的原角色UUID，避免持有被后续事件复用的LuaTable。
---@param chainNpcList number[]
function XRelinkChainAudioPlayer:CacheChainNpcList(chainNpcList)
    if not chainNpcList then
        return
    end

    for i = 1, self._chainNpcListCount do
        self._chainNpcList[i] = nil
    end
    local count = 0
    for _, npcUUID in ipairs(chainNpcList) do
        count = count + 1
        self._chainNpcList[count] = npcUUID
    end
    self._chainNpcListCount = count
end

---T0与角色列表均就绪后启动唯一时间轴；首句立即播放，后续分句只看全局计时。
function XRelinkChainAudioPlayer:TryStartChainVoice()
    local chainLevel = self._bufferedChainLevel
    if not self._chainVoicePending
        or (chainLevel ~= TWO_CHAIN_LEVEL and chainLevel ~= FULL_CHAIN_LEVEL)
        or self._chainNpcListCount < chainLevel then
        return
    end

    self._chainVoicePending = false
    self._chainVoiceActive = true
    self._chainVoiceStartTime = self._proxy:GetFightTime()
    self._chainVoiceTime = 0
    self._chainVoiceStage = 1
    if chainLevel == TWO_CHAIN_LEVEL then
        self:PlayChainCv(self._chainNpcList[1], EFightCVAction.TCCastLine1)
        self:PlayChainCv(self._chainNpcList[2], EFightCVAction.TCCastLine1)
    else
        -- FC首位是左侧次特写，对应ChainNpcList第2位；第1位是主特写。
        self:PlayChainCv(self._chainNpcList[2], EFightCVAction.FCCastLine1)
    end
end

---清理本轮计时与角色引用；数组原地清理以供下一轮复用。
function XRelinkChainAudioPlayer:ResetChainVoice()
    for i = 1, self._chainNpcListCount do
        self._chainNpcList[i] = nil
    end
    self._chainNpcListCount = 0
    self._bufferedChainLevel = 0
    self._chainVoiceStarted = false
    self._chainVoicePending = false
    self._chainVoiceActive = false
    self._chainVoiceStartTime = 0
    self._chainVoiceTime = 0
    self._chainVoiceStage = 0
end

---播放对应原角色的分句；每个UUID独立按位置取用，不按模板或CV类型去重。
---@param npcUUID number
---@param actionId number
function XRelinkChainAudioPlayer:PlayChainCv(npcUUID, actionId)
    if IsDebug then
        XLog.Warning("[连锁语音Debug] 播放原角色CV：NpcUUID=" .. npcUUID .. "，Action=" .. actionId .. "，Time=" .. self._chainVoiceTime)
    end
    self._proxy:PlayNpcCVOptimise(npcUUID, 0, actionId, EAudioLuaFuncSyncType.ScriptController)
end

return XRelinkChainAudioPlayer
