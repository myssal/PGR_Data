--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---首席指挥官角色脚本
---@class XCharR5Bianka2 : XRelinkCharBase
---@field _curActionId number 当前动作ID
---@field _whipDanceTotalCost number 跨鞭舞的实际扣能累计
---@field _isRestoringControl boolean 首帧恢复完成前禁止重放Buff收益
---@field _needsControlRestore boolean 是否等待首帧恢复
---@field _darkUltraPresentationActive boolean 是否持有暗大招或极限技的表现
---@field _ultSkillUiHidden boolean 是否持有本角色大招的UI及按键屏蔽
---@field _actions table<string, number> 动作配置
---@field _magics table<string, number> 效果配置
---@field _removerMagics table<number, number> 效果移除配置
---@field _skillGroupIds table<string, number> 完整技能组ID
---@field _keyframeEvents table<string, string> 帧事件名称
---@field _missileTemplateIds table<string, number> 子弹模板配置
local XCharR5Bianka2 = XDlcScriptManager.RegCharScript(1059, "XCharR5Bianka2", Base)

--region XAnbiMarkState
do
    -- 暗比印记共用协议；由印记/引爆Buff引用，角色不额外注册生命周期。
    local State = {}
    local RemoveIntNote
    State.MarkId, State.CounterId = 10590027, 10590028
    State.FirstTimerId, State.LastTimerId = 10599958, 10599963
    State.FullChainRequest = 10599999
    State.Request, State.Stacks, State.BatchKind, State.BatchOwner = 0, 1, 2, 3
    State.BatchAction, State.BatchId, State.Receipt, State.ReceiptMark = 4, 5, 6, 7
    State.Timer, State.FullChainSeen = 8, 9
    State.CounterOwner = 10
    State.PartCoefficientOwner = 11
    State.HitEffectRequest = 12
    State.HitEffectPart = 13
    State.HitEffectReceipt = 14
    State.LastField = State.FullChainSeen

    -- Buff实例Id在每个Npc内递增；Npc域隔离目标，负数保留段隔离每个印记实例。
    -- 使用前校验int范围，禁止取模，避免长战斗出现不同实例通道碰撞。
    function State.Key(runtimeId, field)
        local key = -1059002700 - runtimeId * 16 - field
        assert(runtimeId > 0 and field >= 0 and field <= State.HitEffectReceipt
            and key >= -2147483647, "暗比印记同步通道超出int范围")
        return key
    end

    function State.Identity(caster, target, runtimeId)
        return tostring(caster) .. ":" .. tostring(target) .. ":" .. tostring(runtimeId)
    end

    function State.ReadInt(proxy, target, runtimeId, field)
        local exists, value = proxy:TryGetBBInt(XVarDomain.Npc, target, State.Key(runtimeId, field))
        return exists and value or 0
    end

    function State.WriteInt(proxy, target, runtimeId, field, value)
        proxy:SetBBInt(XVarDomain.Npc, target, State.Key(runtimeId, field), value)
    end

    function State.Clear(proxy, target, runtimeId, firstField, lastField)
        local npc = proxy.Level:GetActor(target)
        if not npc then return end
        if not RemoveIntNote then
            RemoveIntNote = xlua.get_generic_method(CS.StatusSyncFight.XVarComponent, "RemoveNote")(CS.System.Int32)
        end
        for field = firstField or State.Request, lastField or State.LastField do
            local key = State.Key(runtimeId, field)
            -- 先删除同步值再注销，不能只注销而将每个历史印记的键永久留在Npc黑板。
            RemoveIntNote(npc.VarComponent, key)
            proxy:UnregisterBBSync(XVarDomain.Npc, target, key)
        end
    end

    function State.OwnsCounter(proxy, target, caster, buff)
        if not buff or not buff.Template or buff.Template.Id ~= State.CounterId then return false end
        -- 来源Npc销毁后Caster引用会失效；保留原施加者UUID才能只清它自己的永久计数。
        return (buff.Caster and buff.Caster.UUID == caster)
            or State.ReadInt(proxy, target, buff.Id, State.CounterOwner) == caster
    end

    function State.RecordCounter(proxy, target, caster, runtimeId)
        proxy:RegisterBBSync(XVarDomain.Npc, target, State.Key(runtimeId, State.CounterOwner))
        State.WriteInt(proxy, target, runtimeId, State.CounterOwner, caster)
    end

    function State.IsOwnBuff(buff, target, caster, templateId)
        return buff and buff.Template and buff.Template.Id == templateId and not buff.IsEnd
            and buff.Npc and buff.Npc.UUID == target and buff.Caster and buff.Caster.UUID == caster
    end

    function State.FindOwnBuff(proxy, target, caster, templateId, excludedId)
        local npc = proxy.Level:GetActor(target)
        if not npc then return nil end
        local buffs = npc.BuffComponent:GetBuffTable():Copy()
        for index = 0, buffs.Count - 1 do
            local buff = buffs[index]
            if State.IsOwnBuff(buff, target, caster, templateId) and buff.Id ~= excludedId then return buff end
        end
    end

    function State.CountOwnStacks(proxy, target, caster)
        local npc = proxy.Level:GetActor(target)
        if not npc then return 0 end
        local count = 0
        local buffs = npc.BuffComponent:GetBuffTable():Copy()
        for index = 0, buffs.Count - 1 do
            local buff = buffs[index]
            if State.OwnsCounter(proxy, target, caster, buff) and not buff.IsEnd then count = count + 1 end
        end
        return count
    end

    XCharR5Bianka2.XAnbiMarkState = State
end
--endregion

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local WHIP_DANCE_TOTAL_COST_KEY = 10599987
local WHIP_DANCE_STATE_KEY = 10599988
local MULTI_INTERACT_TAGS = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
local MULTI_PARRY_ACTION = 1059043
local DARK_ULTRA_ACTION = 1059019
local DARK_ULTRA_PRESENTATION_BUFFS = { 10591908, 10591909, 10591911, 10590032 }
local NORMAL_ATTACK_CV_MAGICS = {
    10545119, -- CV 162132
    10545120, -- CV 162133
    10545121, -- CV 162134
    10545122, -- CV 162135
    10545123, -- CV 162136
    10545124, -- CV 162137
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XCharR5Bianka2:ScriptInit(isGainControl)
    self._isRestoringControl = true
    self._needsControlRestore = true
    self._curActionId = 0
    -- 字典先于父类就绪；同一实例反复重获控制不重复累加技能组前缀。
    if not self._actions then
        self._darkUltraPresentationActive = false
        self._ultSkillUiHidden = false
        self:InitCharacterConfig()
    end
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, WHIP_DANCE_TOTAL_COST_KEY)
    local found, totalCost = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid, WHIP_DANCE_TOTAL_COST_KEY)
    self._whipDanceTotalCost = found and totalCost or 0
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, WHIP_DANCE_STATE_KEY)
    -- 在首帧前保存形态；动作附带的标记可能随后被GainControl清理。
    self:RecordFormState()
    Base.ScriptInit(self, isGainControl)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata 被弹刀子弹标签（C#只读列表）
---@param counterTag userdata 弹刀子弹标签（C#只读列表）
function XCharR5Bianka2:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end
    -- 与1051一致，蓝光多人强弹刀等待同步确认成功后再派生。
    if self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy)
        and GameplayTag.CSMatchAnyTag(triggerTag, MULTI_INTERACT_TAGS) then
        self._proxy:AbortAction(self._uuid, true)
        --self._proxy:CastAction(self._uuid, MULTI_PARRY_ACTION)
        self:CastActionToTarget(MULTI_PARRY_ACTION, triggerNpcUUID, true)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XCharR5Bianka2:InitCharacterConfig()
    --- 角色action的Id表
    self._actions = {

        --普攻3
        Attack03 = 150903,
        --普攻
        Attack04 = 150904,
        --- 普攻三段与旋风循环（闪避续段入口）
        NormalAttack03 = 1059003,
        WhirlwindLeft = 1059005,
        WhirlwindRight = 1059006,
        --- 常规前闪/后闪
        DodgeForward = 1059009,
        DodgeBack = 1059010,
        --电钻见切
        DrillForeSightSlash = 1059008,
        --- 见切
        ForeSightSlash = 1059011,
        --- 乱舞
        WhipDance = 1059012,
        --- 乱舞终结
        WhipDanceEnd = 1059013,
        --技能2
        Skill21St = 150915,     --- 技能2第一段（上debuff）
        Skill22Nd = 150918,     --- 技能2第二段（引爆debuff）
        --- 极限技
        LimitSkill = 1059031,
    }

    --- 效果ID
    self._magics = {
        --- 鞭舞状态
        WhipDanceStateMark = 10590005,
        --- 常规状态
        NormalStateMark = 10590006,
        --- 乱舞连续标记
        WhipDanceSustainMark = 10590007,

        --减cd标记
        ComboCdMark = 10590009,

        --- 见切成功能量
        ForeSightEnergy = 10590010,

        --50能量乱舞终结额外伤害标记
        WhipDanceSustainFiftyEnergyMark = 10590011,

        --100能量乱舞终结额外伤害标记
        WhipDanceSustainHundredEnergyMark = 10590012,

        --- 规避见切重复回能
        ForeSightBlockDupEnergy = 10590013,

        --- 三技能进入cd
        Skill3EnterCd = 10590015,

        --- 二技能切换标记
        Skill2Change = 10590022,

        --- 二技能cd
        Skill2Cd= 10590023,
        --- 三技能ex连段时间
        Skill3exChange = 10590025,

        --- 技能2叠层debuff
        Skill2DebuffMark   = 10590027,  -- debuff标记（上给敌人，长duration）

        QteCamera1 = 10592803,
        QteCamera2 = 10592805,

        DzCameraLeft1 = 10590705,
        DzCameraLeft2 = 10590706,
        DzCameraRight1 = 10590707,
        DzCameraRight2 = 10590708,
        --- 取消buff
        FlashCancelBuff = 10590041,
        --- 删除取消buff
        DelFlashCancelBuff = 10590042,
        --- 隐身特效buff
        FlashHideEffectBuff = 10590038,
        --- 闪现特效buff1
        FlashEffectBuff = 10590039,
        --- 闪现残影特效buff
        FlashShadowEffectBuff = 10590040,
        --- 本段旋风资格与闪避后续段窗口，计时由原表Buff负责
        WhirlwindSustainMark = 10590047,
        WhirlwindDodgeResumeMark = 10590048,
        

    }

    --- 效果移除ID
    self._removerMagics = {
    }

    --- 技能组ID
    self._skillGroupIds = {
        --- 普攻
        DarkAttack = 1,
        --- 闪避
        DarkDodge = 2,
        --- 技能1
        DarkSkill1 = 3,
        --- 技能2_1
        DarkSkill2_1 = 4,
         --- 技能2_2
        DarkSkill2_2 = 40,
        --- 技能3
        DarkSkill3 = 5,
        --- 技能3ex
        DarkSkill3Ex = 50,
        --- 强化普攻
        ExAttack = 6,
        --- 大招
        DarkUltra = 7,
        --- 退出鞭舞
        Exit = 8,
    }

    --- 帧事件
    self._keyframeEvents = {
        DrillToForesightSlash = "Jump105908",
        WhipDanceLoop = "WhipDanceLoop",
        TryWhipDanceEnd = "TryWhipDanceEnd"
    }

    --- 子弹模板ID
    self._missileTemplateIds = {
        Skill2_1Effect = 10591500,
        Skill2_1Missile1 = 10591501,
        Skill2_1Missile2 = 10591502,
    }

    -- 技能组ID加前缀
    for k, v in pairs(self._skillGroupIds) do
        self._skillGroupIds[k] = 105900 + v
    end
end

function XCharR5Bianka2:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore,self._uuid) --注册伤害前事件
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid) --注册修改伤害事件
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid) --注册技能事件
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup1)
end

function XCharR5Bianka2:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if self._isRestoringControl or npcUUID ~= self._uuid or attribId ~= ENpcAttrib.CustomEnergyGroup1 or delta >= 0
        or self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, 10590005) then
        return
    end
    -- 按鞭舞形态内每次实际负向变化累计；FC补能等正向变化不抵消已消耗量。
    self._whipDanceTotalCost = (self._whipDanceTotalCost or 0) - delta
    self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, WHIP_DANCE_TOTAL_COST_KEY, self._whipDanceTotalCost)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XCharR5Bianka2:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:RestoreDarkUltraPresentation()
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, WHIP_DANCE_STATE_KEY, self._magics.NormalStateMark)
    end
end

function XCharR5Bianka2:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

--region 事件




function XCharR5Bianka2:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    Base.OnNpcAddBuffEvent(self,casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    if npcUUID == self._uuid and self._magics and (buffId == self._magics.WhipDanceStateMark or buffId == self._magics.NormalStateMark) then
        -- 恢复期间也记录真实形态切换，但不重放下方的EX、CD和起手收益。
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, WHIP_DANCE_STATE_KEY, buffId)
    end
    if self._isRestoringControl or not self._magics then
        return
    end
     if npcUUID == self._uuid then
        local curFocusTarget = self._proxy:GetNpcFocusTarget(self._uuid)

    if buffId == self._magics.WhipDanceStateMark then
        -- 普攻 替换为 强化普攻
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._skillGroupIds.ExAttack)
        -- 技能3 替换为 退出鞭舞
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._skillGroupIds.Exit)

    end

    -- 二技能追加与引爆统一由敌人印记Buff_10590027处理。


    if buffId == self._magics.NormalStateMark then
        -- 强化普攻 替换为 普攻
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._skillGroupIds.DarkAttack)
        -- 退出鞭舞 替换为 技能3
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._skillGroupIds.DarkSkill3)

        -- 扣能回调已累计实际消耗；仍在退出鞭舞时解锁EX并归零，不能再用能量差重复计数。
        if self._whipDanceTotalCost >= 100 then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._skillGroupIds.DarkSkill3Ex)
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.Skill3exChange, 1)
            self:RestoreButtonWindow(self._magics.Skill3exChange, ENpcOperationKey.Ball3)
            self._whipDanceTotalCost = 0
            self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, WHIP_DANCE_TOTAL_COST_KEY, 0)
        end

        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.Skill3EnterCd, 1)

    end
    if buffId == self._magics.WhipDanceSustainMark then
        self:CastActionToTarget(self._actions.WhipDance, curFocusTarget, true)
    end

    if buffId == self._magics.Skill2Change then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, self._skillGroupIds.DarkSkill2_2)
        self:RestoreButtonWindow(self._magics.Skill2Change, ENpcOperationKey.Ball2)
    end


    -- if buffId == 10590099 then
    --     self:ApplyMagicsToSelf({10599900,10599901,10599902,10599903,10599904,10599905,10599906,10599907,10599908,10599909,
    --     10599910,10599911,10599912,10599913,10599914,10599915,10599916,10599917,10599918,10599919,10599920}, 5)    
    -- end

    end
end

function XCharR5Bianka2:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._isRestoringControl or not self._magics then
        return
    end

    if npcUUID == self._uuid then
    if (buffId == self._magics.Skill2Change) then
        --2技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, self._skillGroupIds.DarkSkill2_1)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball2)
        self:ApplyMagicToSelf(self._magics.Skill2Cd, 1)
    end

    if (buffId == self._magics.Skill3exChange) then
        --3技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._skillGroupIds.DarkSkill3)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball3)
        --self:ApplyMagicToSelf(self._magics.Skill2Cd, 1)
    end

    end
end

function XCharR5Bianka2:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    -- 与光比一样，只在已有连段资格时允许闪避续段；不记录左右段号。
    local isDodge = SkillId == self._actions.DodgeForward or SkillId == self._actions.DodgeBack
    if isDodge then
        if self:HasBuffOnSelf(self._magics.WhirlwindSustainMark)
            or self:HasBuffOnSelf(self._magics.WhirlwindDodgeResumeMark) then
            self:ApplyMagicToSelf(self._magics.WhirlwindDodgeResumeMark, 1)
        end
        -- 转移资格后仅保留1.8秒续段窗口，不能靠旧资格重新开启已过期窗口。
        self._proxy:RemoveBuff(self._uuid, self._magics.WhirlwindSustainMark)
        -- 闪避不继承上一段的精确点按窗口；接回旋风后由新动作帧事件重新开放。
        self._proxy:RemoveBuff(self._uuid, 10590001)
    else
        -- 首次接回旋风即消费闪避资格；普通动作/技能不会一直保留续段入口。
        self._proxy:RemoveBuff(self._uuid, self._magics.WhirlwindDodgeResumeMark)
        if SkillId ~= self._actions.NormalAttack03
            and SkillId ~= self._actions.WhirlwindLeft
            and SkillId ~= self._actions.WhirlwindRight then
            self._proxy:RemoveBuff(self._uuid, self._magics.WhirlwindSustainMark)
        end
    end

    if (self._proxy:CheckBuffByKind(self._uuid, self._magics.FlashCancelBuff)) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DelFlashCancelBuff)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashEffectBuff)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashShadowEffectBuff)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashHideEffectBuff)
    end



end

function XCharR5Bianka2:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    -- 记录当前actionId
    self._curActionId = skillId
    if skillId == DARK_ULTRA_ACTION or skillId == self._actions.LimitSkill then
        self._darkUltraPresentationActive = true
    end

    --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
    -- 极限技成功启动后，消耗该角色本次使用资格，与光比保持一致。
    --if skillId == self._actions.LimitSkill then
    --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
    --end

    --技能2第一段命中后给敌人上debuff
    --if skillId == self._actions.Skill21St then
       -- local _, targetId = self._proxy:GetLockTarget()
       -- if targetId and targetId ~= 0 then
            --self:ApplyMagicToTarget(targetId, self._magics.Skill2DebuffMark, 1)
        --end
    --

end


function XCharR5Bianka2:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    -- 取消记录当前actionId
    self._curActionId = 0
    if skillId == DARK_ULTRA_ACTION or skillId == self._actions.LimitSkill then
        self:RestoreDarkUltraPresentation()
    end
end

function XCharR5Bianka2:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid then
        return
    end

    -- 闪避成功时处于见切动作内
    if (self._curActionId == self._actions.ForeSightSlash or  self._curActionId == self._actions.DrillForeSightSlash) then
        -- 施加见切成功效果
         if not(self:HasBuffOnSelf(self._magics.ForeSightBlockDupEnergy)) then
            self._proxy:ApplyMagic(self._uuid,self._uuid,self._magics.ForeSightEnergy,1)
        end
         self._proxy:ApplyMagic(self._uuid,self._uuid,self._magics.ForeSightBlockDupEnergy,1)
    end
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR5Bianka2:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    if eventName == "DarkAtkCV" then
        local magicId = NORMAL_ATTACK_CV_MAGICS[self._proxy:Random(1, #NORMAL_ATTACK_CV_MAGICS)]
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
        return
    end

    local curFocusTarget = self._proxy:GetNpcFocusTarget(self._uuid)

    if eventName == self._keyframeEvents.DrillToForesightSlash then
        self:CastActionToTarget(self._actions.DrillForeSightSlash, curFocusTarget, true)
    end

    if eventName == self._keyframeEvents.TryWhipDanceEnd then
        local curEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
        if curEnergy <= 4 then
            self:CastActionToTarget(self._actions.WhipDanceEnd, curFocusTarget, true)
        end
    end

    if eventName == "Chujue" then
        self:CastActionToTarget(1059030, curFocusTarget, true)
    end

    local isCinematicAction = (skillActionId == DARK_ULTRA_ACTION or skillActionId == self._actions.LimitSkill) and self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId)
    if eventName == "openUi" and isCinematicAction then -- 大招裁剪
        self._proxy:SetNpcDither(self._uuid, true)
    end
    if eventName == "closeUi" and isCinematicAction then -- 大招裁剪
        self._darkUltraPresentationActive = true
        self._proxy:SetNpcDither(self._uuid, false)
    end

    if eventName == "QteCamera" then 
        -- local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
        -- if npcid == 0 and locktaregetid == 0 then
        --     return
        -- end
        -- local targertangle, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, npcid)
        --     ----XLog.Warning("角度" .. cameraAngle)
        -- if cameraAngle <= 180 then
        --     self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.QteCamera1)
        -- else
        --     self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.QteCamera2)
        -- end
    end

    if eventName == "DzCamera" then 
        local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
        if npcid == 0 and locktaregetid == 0 then
            return
        end
        local targertangle, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, npcid)
            ----XLog.Warning("角度" .. cameraAngle)
        if cameraAngle <= 180 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DzCameraLeft1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DzCameraLeft2)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DzCameraRight1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DzCameraRight2)
        end
    end

    -- 分身鞭舞改走10591801子弹链；NPC与生命周期由Buff_10590043处理。




    if eventName == "UltSkillUiOff" and isCinematicAction then
        self._darkUltraPresentationActive = true
        self:ControlUltSkillUI(0)
    end
        --极限技UI开
    if eventName == "UltSkillUiOn" and isCinematicAction then
        self:ControlUltSkillUI(1)
    end


end

function XCharR5Bianka2:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
end

---@param SwitchType number
function XCharR5Bianka2:ControlUltSkillUI(SwitchType)    --大招控制UI隐藏
    if SwitchType == 0 then
        if self._uuid ~= self._localNpc or self._ultSkillUiHidden then
            return
        end
        self._ultSkillUiHidden = true
        self._proxy:SetNpcUiState(EFightUiType.CommonJoystick,self._uuid,3)            --隐藏摇杆
        self._proxy:SetNpcUiState(EFightUiType.CommonControl,self._uuid,3)         --隐藏右侧面板
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Attack,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball1,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball2,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball3,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball4,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Focus,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Jump,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Move,self._uuid,false)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.ExSkill,self._uuid,false)
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._uuid,3)
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._uuid,3) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._uuid,3)
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._uuid,3) 

    elseif SwitchType == 1 then
        if not self._ultSkillUiHidden then
            return
        end
        self._ultSkillUiHidden = false
        self._proxy:SetNpcUiState(EFightUiType.CommonJoystick,self._uuid,1)            --恢复本角色摇杆权限
        self._proxy:SetNpcUiState(EFightUiType.CommonControl,self._uuid,1)         --恢复本角色右侧面板权限
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Attack,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball1,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball2,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball3,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball4,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Focus,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Jump,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Move,self._uuid,true)
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.ExSkill,self._uuid,true)
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._uuid,1)
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._uuid,1) 
        self._proxy:SetNpcOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._uuid,1)
    end
end



--endregion

--region 常用函数封装
--- 施加一个效果，免写代理
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magic number @效果ID
--- @param level number @效果等级
function XCharR5Bianka2:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level)
    self._proxy:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level)
end

--- 施加一个数组的效果
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magics number[] @效果ID数组
--- @param level number @效果等级
function XCharR5Bianka2:ApplyMagics(launcherNpcUUID, targetNpcUUID, magics, level)
    for idx, magic in ipairs(magics) do
        self:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level)
    end
end

--- 自己对自己施加一个效果
--- @param magic number @效果ID
--- @param level number @效果等级
function XCharR5Bianka2:ApplyMagicToSelf(magic, level)
    self:ApplyMagic(self._uuid, self._uuid, magic, level)
end

--- 对目标施加一个效果
--- @param targetId number @目标UUID
--- @param magic number @效果ID
--- @param level number @效果等级
function XCharR5Bianka2:ApplyMagicToTarget(targetId, magic, level)
    self:ApplyMagic(self._uuid, targetId, magic, level)
end

--- 自己对自己施加一个数组的效果
--- @param magics number[] @效果ID数组
--- @param level number @效果等级
function XCharR5Bianka2:ApplyMagicsToSelf(magics, level)
    self:ApplyMagics(self._uuid, self._uuid, magics, level)
end

--- 移除效果
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magic number @效果ID
--- @return boolean @是否成功移除（如果失败，检查removerMagics配置）
function XCharR5Bianka2:RemoveBuff(launcherNpcUUID, targetNpcUUID, magic)
    local removerMagic = self._removerMagics[magic]
    if removerMagic == nil then
        return false
    end
    self:ApplyMagic(launcherNpcUUID, targetNpcUUID, removerMagic, 1)
    return true
end

--- 为自己移除效果
--- @param magic number @效果ID
--- @return boolean @是否成功移除（如果失败，检查removerMagics配置）
function XCharR5Bianka2:RemoveBuffForSelf(magic)
    return self:RemoveBuff(self._uuid, self._uuid, magic)
end

--- 检测自身是否持有效果
--- @param magicId number @效果ID
--- @return boolean @是否有效果
function XCharR5Bianka2:HasBuffOnSelf(magicId)
    return self._proxy:CheckBuffByKind(self._uuid, magicId)
end

--- 打断当前技能并立即释放技能
--- @param actionId number @action独特ID
function XCharR5Bianka2:CastActionWithAbort(actionId)
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, actionId)
end

--- 打断当前技能，并立即向目标释放技能，带有目标有效性检查（不通过则采用无目标释放）
--- @param actionId number @action独特ID
--- @param target number @目标ID
function XCharR5Bianka2:CastActionToTarget(actionId, target, isAbort)
    if isAbort then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 检测目标有效性，随后决定对目标释放，还是直接释放
    if target ~= nil and self._proxy:CheckNpc(target) then
        self._proxy:CastActionToTarget(self._uuid, actionId, target)
    else
       self._proxy:CastAction(self._uuid, actionId)
    end
end
--endregion

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XCharR5Bianka2:Update(dt)
    if self._needsControlRestore then
        self:RestoreControlState()
        self._needsControlRestore = false
        self._isRestoringControl = false
    end
    Base.Update(self, dt)
end

function XCharR5Bianka2:CancelControl()
    self:RecordFormState()
    self:RestoreDarkUltraPresentation()
    self._isRestoringControl = true
    Base.CancelControl(self)
end

---@return nil
function XCharR5Bianka2:Terminate()
    self:RestoreDarkUltraPresentation()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param buffId number
---@param operationKey number
function XCharR5Bianka2:RestoreButtonWindow(buffId, operationKey)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff and not buff.IsEnd and buff.Template.Id == buffId then
            self._proxy:StartButtonCountDown(self._uuid, operationKey, math.max(0, buff.Duration - buff.ElapsedTime - 0.05))
            return
        end
    end
    self._proxy:ClearButtonCountDown(self._uuid, operationKey)
end

---@return number 当前形态标记的配置ID
function XCharR5Bianka2:RecordFormState()
    local proxy = self._proxy
    local magics = self._magics
    local found, savedMark = proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, WHIP_DANCE_STATE_KEY)
    local formMark = magics.NormalStateMark
    if not proxy:IsNpcDead(self._uuid) then
        if proxy:CheckBuffByKind(self._uuid, magics.WhipDanceStateMark) then
            formMark = magics.WhipDanceStateMark
        elseif proxy:CheckBuffByKind(self._uuid, magics.NormalStateMark) then
            formMark = magics.NormalStateMark
        elseif found and savedMark == magics.WhipDanceStateMark then
            formMark = magics.WhipDanceStateMark
        end
    end
    -- 没有旧同步记录且两个标记都缺失时回常态，不能留下所有技能均不可用的空形态。
    proxy:SetBBInt(XVarDomain.Npc, self._uuid, WHIP_DANCE_STATE_KEY, formMark)
    return formMark
end

function XCharR5Bianka2:RestoreControlState()
    local proxy = self._proxy
    local groups = self._skillGroupIds
    local formMark = self:RecordFormState()
    if not proxy:IsNpcDead(self._uuid) and not proxy:CheckBuffByKind(self._uuid, formMark) then
        -- 首帧在恢复保护内补回标记；无动作上下文，后续GainControl不会再按动作附带Buff清掉它。
        proxy:ApplyMagic(self._uuid, self._uuid, formMark, 1, 0, 1)
    end
    proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Dodge, groups.DarkDodge)
    proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, groups.DarkSkill1)
    --proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball4, groups.DarkUltra)
    if proxy:CheckBuffByKind(self._uuid, self._magics.WhipDanceStateMark) then
        proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, groups.ExAttack)
        proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, groups.Exit)
        proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball3)
    else
        proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, groups.DarkAttack)
        if proxy:CheckBuffByKind(self._uuid, self._magics.Skill3exChange) then
            proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, groups.DarkSkill3Ex)
        else
            proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, groups.DarkSkill3)
        end
        self:RestoreButtonWindow(self._magics.Skill3exChange, ENpcOperationKey.Ball3)
    end
    if proxy:CheckBuffByKind(self._uuid, self._magics.Skill2Change) then
        proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, groups.DarkSkill2_2)
    else
        proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, groups.DarkSkill2_1)
    end
    self:RestoreButtonWindow(self._magics.Skill2Change, ENpcOperationKey.Ball2)
    local found, actionId = proxy:TryGetCurrentAction(self._uuid)
    self._curActionId = found and actionId or 0
    self:RestoreActionPresentation()
end

function XCharR5Bianka2:RestoreActionPresentation()
    local found, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local isCinematicAction = found and hasTime and (actionId == DARK_ULTRA_ACTION or actionId == self._actions.LimitSkill)
    if isCinematicAction then
        self._darkUltraPresentationActive = true
    else
        self:RestoreDarkUltraPresentation()
    end
    -- 只补当前时间轴的显示状态，不重新施放动作或发放起手收益。
    self._proxy:SetNpcDither(self._uuid, not isCinematicAction or elapsedTime >= 2.6)
    if self._uuid ~= self._localNpc then
        return
    end
    local context = self._proxy:GetFullChainContext()
    if self._isFullChainUiHidden or context and (context.CurFullChainState == 2 or context.CurFullChainState == 3) then
        return
    end
    if isCinematicAction and elapsedTime < 4 then
        self:ControlUltSkillUI(0)
    else
        self:ControlUltSkillUI(1)
    end
end

---清理本次暗大招或极限技的表现，只释放本角色持有的UI权限。
---@return nil
function XCharR5Bianka2:RestoreDarkUltraPresentation()
    if not self._darkUltraPresentationActive and not self._ultSkillUiHidden then
        return
    end
    self._darkUltraPresentationActive = false
    for _, buffKind in ipairs(DARK_ULTRA_PRESENTATION_BUFFS) do
        self._proxy:RemoveBuff(self._uuid, buffKind)
    end
    self._proxy:SetNpcDither(self._uuid, true)
    self:ControlUltSkillUI(1)
end

--region 重写
function XCharR5Bianka2:OnEnterJumpWeaponHide()
    -- 隐藏武器
    self:ApplyMagicToSelf(10540029, 1)
end

function XCharR5Bianka2:OnExitJumpWeaponShow()
    -- 显示武器
    self:ApplyMagicToSelf(10540030, 1)
end
--endregion

return XCharR5Bianka2