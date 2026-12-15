--v1
---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local QTE_GROUND_RAY_DISTANCE = 200
local OdachiIaidoParrySourceActions = {
    [1051071] = true,
    [1051072] = true,
    [1051073] = true,
}
local OdachiIaidoParryAction = 1051074
local OdachiIaidoParryFinishAction = 1051076
local OdachiIaidoParryEndEventName = 'odachiIaiParryEnd'
-- 来源查询返回技能配置Id：1056技能二为1056020，1051020只是复用的脚本Id。
local Skill2SourceSkillId = 1056020
local Skill2CooldownMagic = 10511204
local Skill2ParryFinishAction = { Normal = 1051026, Backward = 1051025 }
local DodgeIaidoParrySourceActions = { [1051021] = true, [1051022] = true, [1051023] = true }
local DodgeIaidoParryCostMagic = 10512114
local MultiParryAction = { DualBlade = 1051081, Odachi = 1051080 }
local OdachiStateBuff = 10513101
local OdachiWindowBuffs = { 10569501, 10569502, 10569503, 1051028, 1051027, 1051026 }
local OdachiCountdownClearMagic = 10513125
local ReconnectWeaponState = {
    DualBlade = { Layer = 0, Attack = 105601, Third = 105608,
        Jianqi = { 1051042, 1051041, 1051043, 1051045 }, Iaido = { 1051022, 1051025, 1051026 } },
    Odachi = { Layer = 1, Attack = 105602, Third = 105613,
        Jianqi = { 1051047, 1051046, 1051048, 1051049 }, Iaido = { 1051015, 1051075, 1051076 } },
}
local OdachiIaidoFinishActions = {
    [1051075] = true,
    [1051076] = true,
}
local OdachiJianqiFirstAction = 1051046
local JianqiInputBlockSkillGroup = 105614
local SmallSwordScarBuff = 1056024
local ReleasedSwordScarMagic = 1056025
local DenglongFinalAction = 1051068
local SwordScarDetonationMagic = 1056037
local DENGLONG_FINAL_DAMAGE_MISSILES = {
    [10566814] = true,
    [10566815] = true,
    [10566816] = true,
    [10566817] = true,
}

---Relink-R5露西亚脚本
---@class XChar1056 : XRelinkCharBase
---@field _isDenglongFinalActive boolean
---@field _denglongFinalDetonatedTargets table<number, boolean>
local XCharR5Lucia2 = XDlcScriptManager.RegCharScript(1056, "XChar1056", Base)

local Lv2TalentMagic = {
    Core = 10569401,
    DodgeEnergyRecovery = 10569402,
    DamageEnhance = 10569403,
}
local Lv2TalentMaxLevel = {
    Core = 1,
    DodgeEnergyRecovery = 5,
    DamageEnhance = 5,
}
local Lv4TalentMagic = {
    Core = 10569404,
    Damage = 10569405,
    Energy = 10569406,
}
local Lv4TalentMaxLevel = {
    Core = 1,
    Damage = 5,
    Energy = 5,
}
local Lv6TalentMagic = {
    Core = 10569407,
    Damage = 10569408,
    CooldownRefund = 10569409,
}
local Lv6TalentMaxLevel = {
    Core = 1,
    Damage = 5,
    CooldownRefund = 5,
}
local Lv6RuntimeMagic = {
    CooldownRefund = 10569508,
}
local FcTalentMagic = {
    Core = 10569410,
    ZhenleiDamage = 10569411,
}
local FcTalentMaxLevel = {
    Core = 1,
    ZhenleiDamage = 5,
}
local IaidoTalentMagic = {
    Core = 10569412,
    Damage = 10569413,
    ZhenleiHeal = 10569414,
}
local IaidoTalentMaxLevel = {
    Core = 1,
    Damage = 5,
    ZhenleiHeal = 5,
}
local SwordScarTalentMagic = {
    Core = 10569415,
    Vulnerability = 10569416,
    Crit = 10569417,
}
local SwordScarTalentMaxLevel = {
    Core = 1,
    Vulnerability = 5,
    Crit = 5,
}
local OdachiIaidoTalentMagic = {
    Core = 10569418,
    CostReduction = 10569419,
    Counter = 10569420,
    SwordScarDamage = 10569421,
}
local OdachiIaidoTalentMaxLevel = {
    Core = 1,
    CostReduction = 5,
    Counter = 5,
    SwordScarDamage = 5,
}
local Skill2RemodelBuff = 1051106
-- Temporary test talent grants are disabled; use the talent system.
local TestTalentDefaults = {}
--设置登龙伤害表（用于核心插件）
XCharR5Lucia2.DenglongDmgTbl = {
    [10566010] = true,
    [10566101] = true,
    [10566105] = true,
    [10566201] = true,
    [10566205] = true,
    [10566310] = true,
    [10566314] = true,
    [10566401] = true,
    [10566410] = true,
}
XCharR5Lucia2.DenglongEquipDmgTbl = {
    [10566010] = true,
    [10566101] = true,
    [10566105] = true,
    [10566201] = true,
    [10566205] = true,
    [10566310] = true,
    [10566314] = true,
    [10566401] = true,
    [10566410] = true,
    [10561015] = true,
    [10561025] = true,
}
function XCharR5Lucia2:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._canCastSkill = false
    self._useShenglong = false
    self._CastJianqi = false
    self._odachiIaidoJianqiActive = false
    self._odachiIaidoJianqiPending = false
    self._isDenglongFinalActive = false
    if not self._denglongFinalDetonatedTargets then
        self._denglongFinalDetonatedTargets = {}
    else
        local detonatedTargets = self._denglongFinalDetonatedTargets
        for npcUuid in pairs(detonatedTargets) do
            detonatedTargets[npcUuid] = nil
        end
    end
    self._DodgeEffect = true
    --设置技能按键
    self._AttackButton = 105601
    self._Null = 105115

    --设置小太刀剑气技能组
    self._JianqiSkillGroup = {}
    self._JianqiSkillGroup[1] = 1051042
    self._JianqiSkillGroup[2] = 1051041
    self._JianqiSkillGroup[3] = 1051043
    self._JianqiSkillGroup[4] = 1051045

    --设置剑气加速
    self._JianqiSpeedGroup = {}
    self._JianqiSpeedGroup[1] = 1056031
    self._JianqiSpeedGroup[2] = 1056032
    self._JianqiSpeedGroup[3] = 1056033
    self._JianqiSpeedGroup[4] = 1056034
    self._JianqiSpeedGroup[5] = 1056035


    --设置跃升登龙技能组
    self._DenglongExSkillGroup = {}
    self._DenglongExSkillGroup[1] = 1051064
    self._DenglongExSkillGroup[2] = 1051065
    self._DenglongExSkillGroup[3] = 1051066
    self._DenglongExSkillGroup[4] = 1051067
    self._DenglongExSkillGroup[5] = 1051068

    --设置剑气技能计数器
    self._jianqiCounter = 0
    self._canCastSkill = false
    
    --设置大太刀技能组
    self._SkillExId = {
        [1051046] = true,
        [1051047] = true,
        [1051048] = true,
        [1051049] = true,
        [1051050] = true,
        [1051051] = true,
        [1051052] = true,
        [1051053] = true,
        [1051054] = true,
        [1051055] = true,
        [1051056] = true,
        [1051057] = true,
        [1051060] = true,
        [1051061] = true,
        [1051062] = true,
        [1051063] = true,
        [1051064] = true,
        [1051065] = true,
        [1051066] = true,
        [1051067] = true,
        [1051068] = true,
        [1051091] = true,
        [1051093] = true,
        [1051080] = true,
        [1051081] = true,
        [1061082] = true,
        [1051083] = true,
        [1051085] = true,
        [1051086] = true,
        [1051088] = true,
        [1051089] = true,
        [1051096] = true,
    }
    --设置剑气技能组
    self._SkillJianqiId = {
        [1051040] = true,
        [1051041] = true,
        [1051042] = true,
        [1051043] = true,
        [1051045] = true,
        [1051046] = true,
        [1051047] = true,
        [1051048] = true,
        [1051049] = true,
    }
    --设置闪避技能组
    self._SkillDodgeId = {
        [1051006] = true,
        [1051007] = true,
        [1051008] = true,
        [1051009] = true,
    }

    --初始化剑气值
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1056001, 1)
    --初始化大太刀buff初始能量值
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10513122, 1)
    --初始化UI状态
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1051061, 1)

    -- Test defaults only grant missing talents and preserve talent-system levels.
    for _, talent in ipairs(TestTalentDefaults) do
        local hasTalent = self._proxy:TryQueryBuffLevel(self._uuid, talent.BuffId)
        if not hasTalent then
            self._proxy:ApplyMagic(self._uuid, self._uuid, talent.MagicId, talent.Level)
        end
    end

    -- Initialize the dual-blade state marker.
    if not isGainControl then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001, 1)
    end

    --注册技能事件
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) -- 大登龙退出时回退剩余剑损，已有注册会去重。
    self._proxy:RegisterEvent(EWorldEvent.MissileHit) -- 玩家子弹命中在所属端触发，用于大登龙剑损引爆。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid) --注册伤害前事件

    --设置极限技ID
    self._limitSkillId = 1051096

    --设置居合技能ID
    self._JuheXuli = 1051022
    self._JuheXuliSkillTypeTwo = 1051025
    self._JuheXuliSkill = 1051026
    -- Odachi dodge-hold iaido action chain.
    self._OdachiIaidoStartSkill = 1051071
    self._OdachiIaidoLoopAction = 1051072
    self._OdachiIaidoFinishAction = 1051075
    self._DodgeSkillGroupId = 105605
    self._odachiIaidoParryTargetNpcUuid = 0
    self._isOdachiIaidoParryPending = false

    --设置核心插件子弹发射ID
    self._lunchId = {}
    self._lunchId[1] = 10511011
    self._lunchId[2] = 10511012
    self._lunchId[3] = 10511013
    self._lunchId[4] = 10511014
    
    -- 重获主控后在首帧区分自己的角色与托管角色。
    self._shouldRestoreWeaponState = isGainControl == true
    if not isGainControl and self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff) then
        self:RestoreWeaponState()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051026)
    end
end
local UIControl = {
    On = 100,                               --全开
    Off = 10                                --全关
}

---@param dt number @ delta time
function XCharR5Lucia2:Update(dt)
    Base.Update(self, dt)

    if self._shouldRestoreWeaponState then
        self:ResetOdachiOnReconnect()
        self._shouldRestoreWeaponState = false
    end

    --镜头测试
    if (self._proxy:IsKeyDown(ENpcOperationKey.Ball4)) then
        -- self._proxy:ApplyMagic()
    end
    --核心能量监听
    if (self._proxy:GetNpcAttribValue(self._uuid, 48) >= 20) then
        if not self._proxy:CheckBuffByKind(self._uuid, 1056015) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1056015)
        end
    end

    if (self._canCastSkill == true) then
        if self._proxy:CheckNpcCurrentAction(self._uuid, 1051061) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051060) then
            if (self._proxy:CheckActionTiming(self._uuid, 18)) then
                ------XLog.Warning("登龙时间到")
                self._proxy:AbortAction(self._uuid, true)

                local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
                -- --无战斗目标释放技能
                if searchtarget == 0 then
                    self._proxy:CastAction(self._uuid, 1051062)
                    return
                end
                --有战斗目标释放技能
                self._proxy:CastActionToSearchTarget(self._uuid, 1051062, searchtarget)
                ------XLog.Warning("释放有目标登龙斩:")

                self._proxy:ApplyMagic(self._uuid, self._uuid, 105100601)
                self._canCastSkill = false
                self._addDenglongBuff = true
            end
        end
    end

    if not self._proxy:CheckBuffByKind(self._uuid, 1051023)
        and self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid) > 0
        and self._proxy:GetTeamWorkEnergy(self._uuid) >= 100 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051023)
    end

    if self._DenglongX then
        if self._proxy:CheckActionTiming(self._uuid, 20) then
            self._CastDenglongX = true
        end

        if self._proxy:CheckActionTiming(self._uuid, 19) then
            self._DenglongXTimes = self._proxy:GetBuffStacks(self._uuid, 10516301) --跃升登龙计数器
            if self._CastDenglongX and self._DenglongXTimes <= 4 then
                ------XLog.Warning("释放有目标登龙斩X:")
                self._CastDenglongX = false
                ------XLog.Warning("释放有目标登龙斩X:" .. self._DenglongXTimes)
                local lockTargetNpc, npcId = self._proxy:GetLockTarget()
                --无目标释放技能
                if (npcId == 0) or (not npcId) then
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, self._DenglongExSkillGroup[self._DenglongXTimes])
                    return
                end
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, self._DenglongExSkillGroup[self._DenglongXTimes], lockTargetNpc)
                ------XLog.Warning("释放有目标震雷斩:" .. self._DenglongXTimes)
            else
                ------XLog.Warning("释放有目标登龙斩X终结:")
                local targetNpc, targetNpcId = self._proxy:GetLockTarget()
                ------XLog.Warning(targetNpcId)
                self._proxy:SetNpcFocusTarget(self._uuid, targetNpcId)
                --无目标释放技能
                if (targetNpc == 0) or (not targetNpc) then
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, 1051068)
                    return
                end
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, 1051068, targetNpc)
                ------XLog.Warning("释放有目标震雷斩:" .. self._DenglongXTimes)
            end
        end
    end


    if (self._GPJuhe == true) then
        if self._proxy:CheckNpcCurrentAction(self._uuid,1051027) or self._proxy:CheckNpcCurrentAction(self._uuid,1051028) then
            if self._proxy:CheckActionTiming(self._uuid, 15) then
                ------XLog.Warning("弹刀就位")

                -- 二技能弹刀派生：出手时仍有移动输入才使用后合，不缓存摇杆输入。
                -- 弹反冷却已在反制成功时统一启动，派生出手不再追加旧版短冷却。
                local actionId = Skill2ParryFinishAction.Normal
                if self._proxy:CheckBuffByKind(self._uuid, Skill2RemodelBuff)
                    or self._proxy:CheckBuffByKind(self._uuid, Lv6TalentMagic.Core) then
                    local hasMoveInput = self._proxy:TryGetQueryStickAxis()
                    if hasMoveInput then
                        actionId = Skill2ParryFinishAction.Backward
                    end
                end
                self._proxy:AbortAction(self._uuid, true)
                local targetNpc = self._proxy:SearchNpc(self._uuid, ENpcCampType.Camp2, 4, 15, -1)
                ------XLog.Warning("释放技能")
                if (targetNpc == 0) or (not targetNpc) then
                    self._proxy:CastAction(self._uuid, actionId)
                    self._GPJuhe = false
                    return
                end
                self._proxy:CastActionToTarget(self._uuid, actionId, targetNpc)
                ------XLog.Warning("释放成功")
                self._GPJuhe = false
            end
        end
    end

    if (self._DodgeJianqi == true) then
        if (self._proxy:IsKeyDown(ENpcOperationKey.Attack)) then
            if (self._proxy:CheckNpcCurrentAction(self._uuid, 1051006) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051007) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051008) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051009)) then
                self._CastJianqi = true
            else
                self:ProcessDodgeJianqi()
            end
        end

        if (self._CastJianqi == true) then
            if (self._proxy:CheckActionTiming(self._uuid, 16)) then
                self:ProcessDodgeJianqi()
            end
        end
    end

    -- 大居合收招：攻击输入可提前缓存，但只在16号时间轴内转入大太刀剑气。
    if self._odachiIaidoJianqiActive then
        if self._proxy:IsKeyDown(ENpcOperationKey.Attack) then
            self._odachiIaidoJianqiPending = true
        end

        if self._odachiIaidoJianqiPending
            and self._proxy:CheckActionTiming(self._uuid, 16) then
            self._odachiIaidoJianqiPending = false
            self:ProcessOdachiIaidoJianqi()
        end
    end

    if self._Juhe_2 then
        if self._proxy:CheckActionTiming(self._uuid, 16) then
            if self._proxy:CheckNpcCurrentAction(self._uuid, 1051025) then
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, 1051029)
            end
        end
    end

    self:ProcessFirstJianqi()
    --按键检测
    self:JianqiKeyDown()
    --剑气连击情况判断
    self:JianqiCombo()
    --大太刀拖尾特效逻辑
    self:EquipTuoWei()
end

---@param eventType number
---@param eventArgs userdata
function XCharR5Lucia2:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XCharR5Lucia2:OnNpcCastActionByInputActionBeforeEvent(args)
    local launcher = args.LauncherUUID
    local contextId = args.ContextId
    local skillId = args.SkillId

    if not launcher == self._uuid then
        return
    end

    --检查当前是否拥有锁定目标
    local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
    if npcid == 0 and locktaregetid == 0 then
        return
    end
    local targetPos = self._proxy:GetSearchTargetPosition(locktaregetid) -- 获取技能目标位置
    --------XLog.Warning("新索敌目标"..locktaregetid)
    self._proxy:SetCastSkillByInputActionBeforeValue(contextId, ESkillTargetType.Npc, npcid, targetPos, locktaregetid)

    -- self._proxy:SetCastSkillByInputActionBeforeValue(contextId, ESkillTargetType.Position, npcid, targetPos,locktaregetid)
end

--技能释放前事件
function XCharR5Lucia2:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort) --基类的逻辑

    if (LauncherId == self._uuid) then
        --移除顿帧影响
        self._proxy:RemoveBuff(self._uuid, 10510507)
        if (self._proxy:GetNpcAttribValue(self._uuid, 48) >= 20) then
            if not self._proxy:CheckBuffByKind(self._uuid, 1056015) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1056015)
            end
        end
        --剑气状态管理
        if (SkillId ~= 1051040 and SkillId ~= 1051041 and SkillId ~= 1051042 and SkillId ~= 1051043 and SkillId ~= 1051044 and SkillId ~= 1051045 and SkillId ~= 1051046 and SkillId ~= 1051047 and SkillId ~= 1051048) then
            if (self._proxy:CheckBuffByKind(self._uuid, 10514001)) then
                ------XLog.Warning("移除剑气buff" .. SkillId)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101)
            end
        end

        if (SkillId == 1051061 or SkillId == 1051060) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10513101)
            self._canCastSkill = true
            self._useShenglong = true
        end

        if (SkillId == 1051063) then
            if (self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                self._DenglongX = true
            end
        end
        if SkillId == 1051062 then
            self:ConvertAllSmallSwordScars()
        end

        if SkillId == DenglongFinalAction then
            -- 大登龙终结开启独立引爆窗口，同一目标在本次终结中只引爆一次。
            self._isDenglongFinalActive = true
            local detonatedTargets = self._denglongFinalDetonatedTargets
            for npcUuid in pairs(detonatedTargets) do
                detonatedTargets[npcUuid] = nil
            end
            -- self._proxy:ApplyMagic(self._uuid, self._uuid, 10513106)
            self._useShenglong = false
            self._DenglongX = false
        end
        --excastskill测试
        -- if (SkillId == 1051007 or SkillId == 1051009) then
        --     self._proxy:ApplyMagic(self._uuid, self._uuid, 10510706, 1)

        -- end
        if (SkillId == 1051092 or SkillId == 1051093) then
            -- 空中破韧 QTE 先瞬移到脚下地面；找地失败时仍在原位继续释放。
            if self._proxy:CheckNpcOnAir(self._uuid) then
                local x, y, z = self._proxy:GetNpcPositionOptimise(self._uuid)
                local found, groundX, groundY, groundZ = self._proxy:FixGroundPosByNpcOptimise(
                    x, y, z, x, y, z, self._uuid, QTE_GROUND_RAY_DISTANCE, false)
                if found then
                    self._proxy:SetNpcPositionOptimise(self._uuid, groundX, groundY, groundZ, false)
                    self._proxy:TeleportResetNpcOnGround(self._uuid)
                end
            end
            -- QTE 双镜头
            local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
            local targertangle, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, npcid)
            ------XLog.Warning("角度" .. cameraAngle)
            if cameraAngle <= 180 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519210)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519209)
            end
        end
        --剑气双镜头
        if (SkillId == 1051041 or SkillId == 1051046) then
            local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
            local targertangle, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, npcid)
            ------XLog.Warning("角度" .. cameraAngle)
            if cameraAngle <= 180 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519210)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519209)
            end
        end

        if (SkillId == 1051021 or SkillId == self._OdachiIaidoStartSkill) then
            self._DodgeButtonCheck = self._proxy:GetSkillGroupLastHitId(self._uuid, self._DodgeSkillGroupId)
        end

        if (SkillId == 1051025) then
            self._Juhe_2 = true
            local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
            self._Juhe2targetPos = self._proxy:GetSearchTargetPosition(locktaregetid)
        end

        if (SkillId == 1051096) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051025)
        end

        if (self._proxy:CheckBuffByKind(self._uuid, 10511108)) then
            --1技能可连段
            if (SkillId ~= 1051011) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511109)
            end
        end
        --如果释放技能不为弹刀反击QTE，则删除10518108标记buff
        if(SkillId ~= 1051082 and SkillId ~= 1051083) then
            if not self._proxy:CheckBuffByKind(self._uuid, 10518108) then
                return
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10518113)
        end
    end
end

--技能释放后事件
function XCharR5Lucia2:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbandt)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbandt)
    --剑气第一剑自动连击
    if LauncherId == self._uuid then
        if OdachiIaidoFinishActions[SkillId] then
            -- 大居合收招期间暂时切为空攻击组，避免攻击输入直接触发普通动作。
            self._odachiIaidoJianqiActive = true
            self._odachiIaidoJianqiPending = false
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, JianqiInputBlockSkillGroup)
        end

        if (SkillId == 1051040) then
            self._firstJianqi = true
            ------XLog.Warning("释放了技能剑气闪避")
        end
        --播放CV
        if (SkillId == 1051060) or (SkillId == 1051061) then --登龙技能
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051052)
        end
        if (SkillId == 1051031) then --3技能拔刀
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051053)
        end
        if (SkillId == 1051091) then --必杀技能
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051054)
        end
        if (SkillId == 1051011) or (SkillId == 1051026) then -- 小技能1 2 
            local CVrandom = self._proxy:Random(0, 1)
            if CVrandom == 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051055)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051056)
            end
        end
        if (SkillId == 1051063) then --跃升登龙
             self._proxy:ApplyMagic(self._uuid, self._uuid, 1051057)
        end

        if (self._proxy:GetNpcAttribValue(self._uuid, 48) < 20) then
            self._proxy:RemoveBuff(self._uuid, 1056015)
        end

        if (SkillId == 1051084) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000458) --移除自身支援标记
            local npclist = self._proxy:GetNpcList()
            for _, npcuuid in pairs(npclist) do
                if npcuuid == 0 then
                    return
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000450) then                          --向角力中的角色发送角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000454)                       --角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000456)                       --移除角力接收方标记
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000452) and npcuuid ~= self._uuid then --向后续响应的角色发送终结标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000458)                       --移除支援标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000453)                       --施加终结标记
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000451) then                          --向角力中的怪物发送角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000454)                       --角力成功标记
                end
            end
        end

        --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
        --原判定ID为1051096（1051的极限技），疑似抄错，下沉后按本角色表配置判定
        --if (SkillId == 1051096) then
        --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
        --end

        if  SkillId ~= 1051027 and SkillId ~= 1051028 then
            ------XLog.Warning("NOT TANDAO  " ..SkillId)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10512702)
        end

        --如果释放大太刀技能则添加拖尾特效
        if self._SkillExId[SkillId] then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051027)
        else
            if self._proxy:CheckBuffByKind(self._uuid,1051027) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051028)
            end
        end

        --释放闪避后删除2技能居合蓄力进入冷却标记
        if self._SkillDodgeId[SkillId] then
            --XLog.Warning("释放了闪避")
            if self._proxy:CheckBuffByKind(self._uuid,10512005) then
                self._proxy:RemoveBuff(self._uuid, 10512005)
            end
        end
    end
end

function XCharR5Lucia2:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if (buffId == 10513101) then
        --进入大太刀模式
        --切换动画层
        self._proxy:SetNpcAnimationLayer(self._uuid, 1)
        --切换普攻按键
        self._AttackButton = 105602
        self._SkillThird = 105613
        --切换技能按键
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._SkillThird)
        --设置大太刀剑气技能组
        self._JianqiSkillGroup[1] = 1051047
        self._JianqiSkillGroup[2] = 1051046
        self._JianqiSkillGroup[3] = 1051048
        self._JianqiSkillGroup[4] = 1051049
        --切换居合技能
        self._JuheXuli = 1051015
        self._JuheXuliSkillTypeTwo = 1051075
        self._JuheXuliSkill = 1051076
        --设置能量条UI
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051062)


        --次要改造3
        if self._proxy:CheckBuffByKind(self._uuid, 1051107) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10511071)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10511072)
        end
    end

    if (buffId == 10514001) then
        self._canUseJianqi = true
        if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514108, 1)
            if self._proxy:CheckBuffByKind(self._uuid, 10519210) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10514111, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10514112, 1)
                return
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514113, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514114, 1)
            return
        end

        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514108, 1)
        if self._proxy:CheckBuffByKind(self._uuid, 10519210) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514106, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514107, 1)
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514109, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514110, 1)
    end
    --屏蔽普攻键
    if (buffId == 10510706) then
        self._DodgeJianqi = true
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, 105614)
    end

    if (buffId == 10519210) then
        self._cameraOnRight = true
    end

    if (buffId == 10511108) then
        --1技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105612)
        self._proxy:StartButtonCountDown(self._uuid,ENpcOperationKey.Ball1,1.5)
    end

    if(buffId == 10518108) then
        --切换普攻为弹刀反击
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, 105603)
        self._proxy:StartButtonCountDown(self._uuid,ENpcOperationKey.Attack,2.5)
    end
end

function XCharR5Lucia2:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) --寻找一个攻击目标
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    --核心1-引爆伤口
    if buffId == 10511012 then
        if self._proxy:CheckBuffByKind(self._uuid,1051101) then
            self._proxy:LaunchMissile(self._uuid, self._uuid, self._lunchId[self._proxy:Random(1,4)], 10511011, 1)
        end
        if self._proxy:CheckBuffByKind(self._uuid,1051102) then
            self._proxy:LaunchMissile(self._uuid, self._uuid, self._lunchId[self._proxy:Random(1,4)], 10511021, 1)
        end
    end
    --判断自己
    if npcUUID ~= self._uuid then
        return
    end
    if (buffId == 10513101) then
        --大太刀模式结束
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001)
        --切换动画层
        self._proxy:SetNpcAnimationLayer(self._uuid, 0)
        --设置普攻键
        self._AttackButton = 105601
        self._SkillThird = 105608
        --切换技能按键
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._SkillThird)
        -- 重连回小太刀不重放切刀冷却。
        if not self._shouldRestoreWeaponState or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10513117)
        end
        --切换剑气技能
        self._JianqiSkillGroup[1] = 1051042
        self._JianqiSkillGroup[2] = 1051041
        self._JianqiSkillGroup[3] = 1051043
        self._JianqiSkillGroup[4] = 1051045
        --切换居合技能
        self._JuheXuliSkillTypeTwo = 1051025
        self._JuheXuliSkill = 1051026
        --设置能量条UI
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051061)


        --删除武器发光特效
        self._proxy:RemoveBuff(self._uuid, 1051028)
        self._proxy:RemoveBuff(self._uuid, 1051027)
        self._proxy:RemoveBuff(self._uuid, 1051026)

        --次要改造3
        if self._proxy:CheckBuffByKind(self._uuid, 1051107) then
            self._proxy:RemoveBuff(self._uuid, 10511071)
            self._proxy:RemoveBuff(self._uuid, 10511072)
        end
    end

    if (buffId == 10510706) then
        --弹刀状态结束
        self._DodgeJianqi = false
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
        self._CastJianqi = false
    end

    if (buffId == 10514001) then
        --剑气状态结束
        self._jianqiCounter = 0
        self._canUseJianqi = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051019) --删除剑气加速
        self._proxy:RemoveBuff(self._uuid, 10514108)
        self._proxy:RemoveBuff(self._uuid, 10514106)
        self._proxy:RemoveBuff(self._uuid, 10514107)
        self._proxy:RemoveBuff(self._uuid, 10514111)
        self._proxy:RemoveBuff(self._uuid, 10514112)
        self._proxy:RemoveBuff(self._uuid, 10514109)
        self._proxy:RemoveBuff(self._uuid, 10514110)
        self._proxy:RemoveBuff(self._uuid, 10514113)
        self._proxy:RemoveBuff(self._uuid, 10514114)
        self._proxy:RemoveBuff(self._uuid, 1056031)
        self._proxy:RemoveBuff(self._uuid, 1056032)
        self._proxy:RemoveBuff(self._uuid, 1056033)
        self._proxy:RemoveBuff(self._uuid, 1056034)
        self._proxy:RemoveBuff(self._uuid, 1056035)
        self._proxy:RemoveBuff(self._uuid, 1056036)
    end
    --剑气加速特效、镜头去除保底
    if (buffId == 1056032 or buffId == 1056033 or buffId == 1056034 or buffId == 1056035) then
        XLog.Warning("加速buff消失了")
        local suc, curskillId = self._proxy:TryGetCurrentAction(self._uuid)
        XLog.Warning(curskillId)
        local isInGroup = false
        -- 遍历技能组检查是否存在
        for _, id in ipairs(self._JianqiSkillGroup) do
            if id == curskillId then
                isInGroup = true
                break  -- 找到后可以提前退出循环
            end
        end
        -- 判断并执行删除剑气系统标志
        if not isInGroup then
            -- 如果不在组里，执行方法
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101)
        end
    end

    if (buffId == 10511108) then
        --1技能连段时间结束
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105606)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball1)
    end

    if(buffId == 10518108) then
        --切换弹刀反击为普攻
        if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, 105602)
        else
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, 105601)
        end
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Attack)
    end
    --拖尾特效消散结束转为常驻发光
    if (buffId == 1051028) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051026)
    end
end

---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
function XCharR5Lucia2:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)

    if launcherNpcUUID ~= self._uuid or not self._isDenglongFinalActive then
        return
    end

    local hasTemplate, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not hasTemplate or not DENGLONG_FINAL_DAMAGE_MISSILES[missileTemplateId] then
        return
    end

    local hasAction, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
    if not hasAction or actionId ~= DenglongFinalAction
        or not self._proxy:CheckNpcCurrentAction(self._uuid, DenglongFinalAction)
        or castId ~= self._proxy:GetNpcSkillActionCastId(self._uuid, DenglongFinalAction) then
        return
    end

    if not targetNpcUUID or targetNpcUUID == 0 or not self._proxy:CheckNpc(targetNpcUUID) then
        return
    end

    local detonatedTargets = self._denglongFinalDetonatedTargets
    if detonatedTargets[targetNpcUUID] or self._proxy:GetBuffStacks(targetNpcUUID, ReleasedSwordScarMagic) <= 0 then
        return
    end

    -- 大登龙在所属端的命中效果前引爆：窗口、去重和退出回退共用同一份状态，不依赖伤害端镜像初始化。
    detonatedTargets[targetNpcUUID] = true
    self._proxy:ApplyMagic(self._uuid, targetNpcUUID, SwordScarDetonationMagic, 1, 0, 1)
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XCharR5Lucia2:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfNpcId()
    
    if eventArgs.Launcher == self._uuid then
        --核心改造1-1
        if self._proxy:CheckBuffByKind(self._uuid, 1051101) then
            --登龙伤害加成:所有登龙伤害都可以吃到这个伤害加成
            if self.DenglongDmgTbl[eventArgs.Id] then
                ------XLog.Warning("登龙伤害加成")
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511011, 1, eventArgs.ContextId, 1)
            end
            --伤口系统:只要不是登龙伤害那就可以造成伤口
            if not self.DenglongEquipDmgTbl[eventArgs.Id] then
                self.RandomInt = self._proxy:Random(0, 1)
                ------XLog.Warning("伤口随机" .. self.RandomInt)
                if self.RandomInt == 1 then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 10511012)
                end
            end
        end
        --核心改造1-2
        if self._proxy:CheckBuffByKind(self._uuid, 1051102) then
            --登龙伤害加成
            if self.DenglongDmgTbl[eventArgs.Id] then
                ------XLog.Warning("登龙伤害加成")
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511021, 1, eventArgs.ContextId, 1)
            end
            --伤口系统
            if not self.DenglongEquipDmgTbl[eventArgs.Id] then
                self.RandomInt = self._proxy:Random(0, 1)
                ------XLog.Warning("伤口随机" .. self.RandomInt)
                if self.RandomInt == 1 then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 10511012)
                end
            end
        end
        --次要改造1技能
        if self._proxy:CheckBuffByKind(self._uuid, 1051105) then
            if eventArgs.Id == 10561101 or eventArgs.Id == 10561105 then
                ------XLog.Warning("插件专属：造成1技能伤害")
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511051, 1, eventArgs.ContextId, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511052, 1, eventArgs.ContextId, 1)
            end
        end
        --次要改造2技能
        if self._proxy:CheckBuffByKind(self._uuid, 1051106) then
            if eventArgs.Id == 10562401 or eventArgs.Id == 10562501 or eventArgs.Id == 10562601 then
                ------XLog.Warning("插件专属：造成2技能伤害")
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511061, 1, eventArgs.ContextId, 1)
            end
        end
        --剑损引爆
        if eventArgs.Id == SwordScarDetonationMagic then
            local FinalKenkiBuffDmg = self._proxy:GetBuffStacks(eventArgs.Target, ReleasedSwordScarMagic)
            local FinalDMGRate = 1505 * FinalKenkiBuffDmg
            self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, FinalDMGRate, eventArgs.ElementPermyriad, eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
            self._proxy:RemoveBuffByKindAndCount(eventArgs.Target, ReleasedSwordScarMagic, 0)
        end
    end
end

function XCharR5Lucia2:OnFullChainShowStart(gameplayActive, chainNpcList, chainLevel)
    --处理剑气加速buff特效FullChain保底
    if self._proxy:CheckBuffByKind(self._uuid, 1056036) then
        self._proxy:RemoveBuff(self._uuid, 1056036)
    end
end

--极限闪避处理
function XCharR5Lucia2:OnNpcDodge(SourceUUID, AttackerUUID, Type)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type)
    if (SourceUUID ~= self._uuid) then
        return
    end
    if self._DodgeEffect == false then
        return
    end
    if (Type == 1) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510706, 1)
        --回复核心能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1056047, 1)
        self._DodgeEffect = false

        self._proxy:AddTimerTask(  1,  function()
            self._DodgeEffect = true
        end)
    end
end

-- 被弹刀方确认成功后，再执行 1056 的弹刀收益和派生。
function XCharR5Lucia2:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end
    --成功后无敌
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005905, 1)

    --强弹刀表现
    if self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy) then
        -- 多人弹刀优先播放当前武器的格挡动作，不进入普通居合反击及技能二冷却分支。
        if GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_MultiInteract }) then
            self._proxy:AbortAction(self._uuid, true)
            local actionId = self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
                and MultiParryAction.Odachi or MultiParryAction.DualBlade
            self._proxy:CastAction(self._uuid, actionId)
            return
        end
        local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasCurrentAction and OdachiIaidoParrySourceActions[currentActionId] then
            -- Preserve the source action for condition checking and retain the actual counter target.
            self._isOdachiIaidoParryPending = false
            self._odachiIaidoParryTargetNpcUuid = triggerNpcUUID

            local castSucceed
            if triggerNpcUUID ~= 0 and self._proxy:CheckNpc(triggerNpcUUID) then
                castSucceed = self._proxy:CastActionToTarget(self._uuid, OdachiIaidoParryAction, triggerNpcUUID)
            else
                castSucceed = self._proxy:CastAction(self._uuid, OdachiIaidoParryAction)
            end

            if castSucceed then
                self._isOdachiIaidoParryPending = true
            else
                self._odachiIaidoParryTargetNpcUuid = 0
            end
            return
        end
        ------XLog.Warning("触发完居合弹刀:")
        --放派生,做镜头
        if self._proxy:CheckNpcCurrentAction(self._uuid, 1051021) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051022) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051023) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051020) then
            -- 切换共用反击动作前确认来源：只有技能二启动冷却，长按闪避居合不触发。
            local hasSourceSkill, sourceSkillId = self._proxy:TryGetCurrentActionSubscribeSkill(self._uuid)
            if hasSourceSkill and sourceSkillId == Skill2SourceSkillId then
                -- 弹反跳过普通居合出手的冷却入口；默认用完整冷却，有减CD天赋时替换为天赋冷却。
                local cooldownMagicId = Skill2CooldownMagic
                local cooldownMagicLevel = 1
                if self._proxy:CheckBuffByKind(self._uuid, Lv6TalentMagic.Core) then
                    local success, cooldownRefundLevel = self._proxy:TryQueryBuffLevel(
                        self._uuid, Lv6TalentMagic.CooldownRefund
                    )
                    if success and cooldownRefundLevel and cooldownRefundLevel > 0 then
                        cooldownMagicId = Lv6RuntimeMagic.CooldownRefund
                        cooldownMagicLevel = cooldownRefundLevel
                    end
                end
                self._proxy:ApplyMagic(self._uuid, self._uuid, cooldownMagicId, cooldownMagicLevel)
            end

            self._proxy:AbortAction(self._uuid, true)
            ------XLog.Warning("完美弹刀格挡")
            local castSucceed = self._proxy:CastAction(self._uuid, 1051027) --剑盾受击触发弹刀释放精确格挡
            -- 小太刀长按闪避弹刀成功后额外扣费；二技能不扣，数值复用配置 Magic。
            if castSucceed and hasCurrentAction and DodgeIaidoParrySourceActions[currentActionId]
                and not (hasSourceSkill and sourceSkillId == Skill2SourceSkillId) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, DodgeIaidoParryCostMagic, 1)
            end
            self._GPJuhe = true
        end
        return
    end
end

function XCharR5Lucia2:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if skillActionId == DenglongFinalAction and self._isDenglongFinalActive then
        -- 大登龙正常结束或被打断：先关闭引爆窗口，仅回退本次未引爆目标的大剑损。
        self._isDenglongFinalActive = false
        self:RevertAllReleasedSwordScars()
        local detonatedTargets = self._denglongFinalDetonatedTargets
        for npcUuid in pairs(detonatedTargets) do
            detonatedTargets[npcUuid] = nil
        end
    end

    if OdachiIaidoFinishActions[skillActionId] then
        self._odachiIaidoJianqiActive = false
        self._odachiIaidoJianqiPending = false
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
    end

    if skillActionId ~= OdachiIaidoParryAction then
        return
    end

    -- Clear the cached target if Attack83 exits before its frame event.
    self._isOdachiIaidoParryPending = false
    self._odachiIaidoParryTargetNpcUuid = 0
end
function XCharR5Lucia2:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if (launcher == self._uuid) then
        if eventName == OdachiIaidoParryEndEventName then
            if not self._isOdachiIaidoParryPending
                or skillActionId ~= OdachiIaidoParryAction
                or not self._proxy:CheckNpcCurrentAction(self._uuid, OdachiIaidoParryAction) then
                return
            end

            -- After the parry feedback action, choose the talent-gated finisher.
            local targetNpcUuid = self._odachiIaidoParryTargetNpcUuid
            local nextAction = self._proxy:CheckBuffByKind(self._uuid, OdachiIaidoTalentMagic.Counter)
                and OdachiIaidoParryFinishAction
                or self._OdachiIaidoFinishAction
            self._isOdachiIaidoParryPending = false
            self._odachiIaidoParryTargetNpcUuid = 0

            if targetNpcUuid ~= 0 and self._proxy:CheckNpc(targetNpcUuid) then
                self._proxy:CastActionToTarget(self._uuid, nextAction, targetNpcUuid)
            else
                self._proxy:CastAction(self._uuid, nextAction)
            end
            return
        end
        if (eventName == "CastFinalJuhe") then
            -- Backward Iaido: the LV6 core shares the existing moving-input branch.
            if self._proxy:CheckBuffByKind(self._uuid, Skill2RemodelBuff)
                or self._proxy:CheckBuffByKind(self._uuid, Lv6TalentMagic.Core) then
                local success, axis = self._proxy:TryGetQueryStickAxis()
                if success then
                    local targetNpc = self._proxy:GetLockTarget()
                    if (targetNpc == 0) or (not targetNpc) then
                        ------XLog.Warning("无目标释放居合final-次要改造2")
                        -- self._proxy:AbortAction(self._uuid, true)
                        self._proxy:CastAction(self._uuid, 1051025)
                        return
                    end
                    ------XLog.Warning("有目标释放居合final-次要改造2")
                    -- self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastActionToSearchTarget(self._uuid, 1051025, targetNpc)
                    return
                end
            end
            --------XLog.Warning("蓄力全满")
            local targetNpc = self._proxy:GetLockTarget()

            if (targetNpc == 0) or (not targetNpc) then
                ------XLog.Warning("无目标释放居合final")
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, 1051026)
                return
            end
            ------XLog.Warning("有目标释放居合final")
            -- self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToSearchTarget(self._uuid, 1051026, targetNpc)
        end

        if (eventName == "castNextCounter") then
            ------XLog.Warning("释放衔接")
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                self._counterSkill = 1051086
            else
                self._counterSkill = 1051085
            end

            if (targetNpc == 0) or (not targetNpc) then
                ------XLog.Warning("无目标释放连携2段")
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, self._counterSkill)
                return
            end
            ------XLog.Warning("有目标释放连携2段")
            -- self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToSearchTarget(self._uuid, self._counterSkill, targetNpc)
        end

        if (eventName == "castNextCounterAir") then
            ------XLog.Warning("释放衔接")
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                self._counterSkill = 1051089
            else
                self._counterSkill = 1051088
            end

            if (targetNpc == 0) or (not targetNpc) then
                ------XLog.Warning("无目标释放连携3段")
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, self._counterSkill)
                return
            end
            ------XLog.Warning("有目标释放连携3段")
            -- self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToSearchTarget(self._uuid, self._counterSkill, targetNpc)
        end

        if (eventName == "isJuheXuli") then
            ------XLog.Warning("蓄力衔接")
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:IsKeyHold(ENpcOperationKey.Dodge)) and (self._proxy:GetSkillGroupLastHitId(self._uuid,105605) == self._DodgeButtonCheck) then
                if (self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                    self._JuheXuli = 1051015
                else
                    self._JuheXuli = 1051022
                end

                if (targetNpc == 0) or (not targetNpc) then
                    -- self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, self._JuheXuli)
                    return
                end
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, self._JuheXuli, targetNpc)
            else
                --直接释放居合
                if (targetNpc == 0) or (not targetNpc) then
                    -- self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, 1051024)
                    return
                end
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, 1051024, targetNpc)
            end
        end

        if (eventName == "isJuheXuliLoop") then
            ------XLog.Warning("蓄力循环")
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:IsKeyHold(ENpcOperationKey.Dodge)) and (self._proxy:GetSkillGroupLastHitId(self._uuid,105605) == self._DodgeButtonCheck) then
                --检查蓄力是否为同次按压
                if (self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                    self._JuheXuli = 1051016
                else
                    self._JuheXuli = 1051023
                end
                if (targetNpc == 0) or (not targetNpc) then
                    ------XLog.Warning("居合蓄力持续")
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, self._JuheXuli)
                    return
                end
                ------XLog.Warning("居合蓄力持续")
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, self._JuheXuli, targetNpc)
            else
                --直接释放居合
                if (targetNpc == 0) or (not targetNpc) then
                    -- self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, 1051024)
                    return
                end
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, 1051024, targetNpc)
            end
        end

        -- dodgeRelease: release to the normal Odachi finisher when this is no longer the same held Dodge press.
        if eventName == "dodgeRelease" then
            local isSameDodgePress = self._proxy:GetSkillGroupLastHitId(self._uuid, self._DodgeSkillGroupId) == self._DodgeButtonCheck
            local isHoldingDodge = self._proxy:IsKeyHold(ENpcOperationKey.Dodge) and isSameDodgePress
            if isHoldingDodge then
                return
            end

            local targetNpc = self._proxy:GetLockTarget()
            if targetNpc == 0 or not targetNpc then
                self._proxy:CastAction(self._uuid, self._OdachiIaidoFinishAction)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._OdachiIaidoFinishAction, targetNpc)
            return
        end

        -- odachiIaiLoop: long-hold chain is Attack61 -> Attack62 -> Attack63.
        if (eventName == "odachiIaiLoop") then
            local isSameDodgePress = self._proxy:GetSkillGroupLastHitId(self._uuid, self._DodgeSkillGroupId) == self._DodgeButtonCheck
            local isHoldingDodge = self._proxy:IsKeyHold(ENpcOperationKey.Dodge) and isSameDodgePress
            if not isHoldingDodge then
                return
            end

            local nextAction
            if skillActionId == self._OdachiIaidoStartSkill then
                nextAction = self._OdachiIaidoLoopAction
            elseif skillActionId == self._OdachiIaidoLoopAction then
                nextAction = self._OdachiIaidoFinishAction
            else
                return
            end

            local targetNpc = self._proxy:GetLockTarget()
            if (targetNpc == 0) or (not targetNpc) then
                self._proxy:CastAction(self._uuid, nextAction)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, nextAction, targetNpc)
        end

        --2技能
        if (eventName == "isJuheXuliPro") then
            ------XLog.Warning("釋放居合極")
            --次要改造2技能
            -- Backward Iaido: the LV6 core shares the existing moving-input branch.
            if self._proxy:CheckBuffByKind(self._uuid, Skill2RemodelBuff)
                or self._proxy:CheckBuffByKind(self._uuid, Lv6TalentMagic.Core) then
                local success, axis = self._proxy:TryGetQueryStickAxis()
                if success then
                    local targetNpc = self._proxy:GetLockTarget()
                    if (targetNpc == 0) or (not targetNpc) then
                        ------XLog.Warning("无目标释放居合final-次要改造2")
                        -- self._proxy:AbortAction(self._uuid, true)
                        self._proxy:CastAction(self._uuid, self._JuheXuliSkillTypeTwo)
                        self._proxy:ApplyMagic(self._uuid, self._uuid, 10511204)
                        return
                    end
                    ------XLog.Warning("有目标释放居合final-次要改造2")
                    -- self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastActionToSearchTarget(self._uuid, self._JuheXuliSkillTypeTwo, targetNpc)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511204)
                    return
                end
            end
            local targetNpc = self._proxy:GetLockTarget()

            if (targetNpc == 0) or (not targetNpc) then
                ------XLog.Warning("无目标释放居合final")
                -- self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, self._JuheXuliSkill)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511204)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._JuheXuliSkill, targetNpc)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10511204)
        end

        --极限技UI关
        if eventName == "UltSkillUiOff" then
            self:ControlUltSkillUI(UIControl.Off)
        end
        --极限技UI开
        if eventName == "UltSkillUiOn" then
            self:ControlUltSkillUI(UIControl.On)
        end
    end
end

function XCharR5Lucia2:ProcessFirstJianqi()
    if (self._firstJianqi == true) then
        if (self._proxy:CheckActionTiming(self._uuid, 16)) then
            local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
            -- --无战斗目标释放技能
            if (targetNpc == 0) or (not targetNpc) then
                self._proxy:AbortAction(self._uuid, true)

                self._proxy:CastAction(self._uuid, 1051041)

                self._firstJianqi = false
                return
            end

            --有战斗目标释放技能
            -- local targetPos = self._proxy:GetNpcPosition(targetNpc)

            -- self._proxy:SetNpcFaceToPosition(self._uuid, targetPos) --转向
            -- self._proxy:SetFightTarget(self._uuid, targetNpc)      --设置战斗目标
            -- self._proxy:SetNpcFocusTarget(self._uuid, targetNpc)   --镜头锁定

            self._proxy:AbortAction(self._uuid, true)
            ------XLog.Warning("打断了当前技能")

            self._proxy:CastActionToSearchTarget(self._uuid, 1051041, targetNpc)

            ------XLog.Warning("释放剑气第一段:")
            self._firstJianqi = false
        end
    end
end

function XCharR5Lucia2:ProcessOdachiIaidoJianqi()
    -- 对应大居合16号时间轴：终止收招并从大太刀剑气首段开始。
    if not self._proxy:CheckNpcCurrentAction(self._uuid, 1051075)
        and not self._proxy:CheckNpcCurrentAction(self._uuid, 1051076) then
        return
    end

    self._odachiIaidoJianqiActive = false
    self._odachiIaidoJianqiPending = false
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
    self._proxy:AbortAction(self._uuid, true)

    local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    if targetNpc == 0 or not targetNpc then
        self._proxy:CastAction(self._uuid, OdachiJianqiFirstAction)
        return
    end

    self._proxy:CastActionToSearchTarget(self._uuid, OdachiJianqiFirstAction, targetNpc)
end

function XCharR5Lucia2:ProcessDodgeJianqi()
    local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    if (targetNpc == 0) or (not targetNpc) then
        -- self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self._JianqiSkillGroup[2])
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510707)
        return
    end

    --有战斗目标释放技能

    -- self._proxy:AbortAction(self._uuid, true)
    ------XLog.Warning("打断了当前技能")

    self._proxy:CastActionToSearchTarget(self._uuid, self._JianqiSkillGroup[2], targetNpc)

    ------XLog.Warning("释放剑气第一段:")

    self._proxy:ApplyMagic(self._uuid, self._uuid, 10510707)
end

function XCharR5Lucia2:JianqiKeyDown()
    if (self._proxy:CheckBuffByKind(self._uuid, 10514001)) then
        --监听按下攻击键
        if (self._proxy:IsKeyDown(ENpcOperationKey.Attack)) then
            self._jianqiBuff = self._proxy:CheckBuffByKind(self._uuid, 1056015)
            if self._canUseJianqi then
                self._jianqiCounter = self._jianqiCounter + 1 --剑气计数器+1
                ------XLog.Warning("剑气连击+" .. self._jianqiCounter)
                if (self._jianqiCounter <= 5 and self._proxy:CheckBuffByKind(self._uuid, 1056015)) then
                    self._useJianqi = true --剑气连击
                    self._canUseJianqi = false
                    ------XLog.Warning("剑气连击+" .. self._jianqiCounter)
                else
                    self._useJianqi = false
                    ------XLog.Warning("剑气无法继续连击+" .. self._jianqiCounter)
                end
            end
        end
    end
end

function XCharR5Lucia2:JianqiCombo()
    if (self._proxy:CheckBuffByKind(self._uuid, 10514001)) then
        if (self._proxy:CheckActionTiming(self._uuid, 17)) then
            ------XLog.Warning("剑气衔接点" .. tostring(self._useJianqi))
            --进行剑气连击
            if (self._useJianqi == true) then
                ------XLog.Warning("剑气时间到")
                self._proxy:AbortAction(self._uuid, true)
                ------XLog.Warning("打断了当前技能")

                local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)

                ------XLog.Warning("当前目标" .. targetNpc)
                --无目标释放技能
                if (targetNpc == 0) or (not targetNpc) then
                    local success, axis = self._proxy:TryGetQueryStickAxis()
                    if success and self._jianqiCounter < 5 and not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                        if self._jianqiCounter == 3 then
                            self._proxy:ApplyMagic(self._uuid, self._uuid, 1056036)
                        end
                        self._proxy:CastAction(self._uuid, 1051042)
                        self._useJianqi = false
                        ------XLog.Warning("消耗剑气缓存" .. self._jianqiCounter)
                        self._canUseJianqi = true
                        ------XLog.Warning("释放剑气移动攻击" .. self._jianqiCounter)
                        return
                    end
                    if self._jianqiCounter <= 2 then
                        self._proxy:CastAction(self._uuid, self._JianqiSkillGroup[self._jianqiCounter])
                    elseif self._jianqiCounter >= 3 and self._jianqiCounter < 5 then
                        if self._jianqiCounter == 3 then
                            self._proxy:ApplyMagic(self._uuid, self._uuid, 1056036)
                        end
                        self._proxy:CastAction(self._uuid, self._JianqiSkillGroup[self._proxy:Random(1, 3)])
                    else --self._jianqiCounter == 5 then
                        self._proxy:CastAction(self._uuid, self._JianqiSkillGroup[3])
                    end
                    self._proxy:ApplyMagic(self._uuid, self._uuid, self._JianqiSpeedGroup[self._jianqiCounter]) --剑气加速

                    self._useJianqi = false
                    ------XLog.Warning("消耗剑气缓存" .. self._jianqiCounter)
                    self._canUseJianqi = true
                    return
                end

                --有目标释放技能

                local success, axis = self._proxy:TryGetQueryStickAxis()
                if success and self._jianqiCounter < 5 and (not self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                    self._proxy:CastActionToSearchTarget(self._uuid, 1051042, targetNpc)
                    ------XLog.Warning("释放剑气移动攻击" .. self._jianqiCounter)
                    self._useJianqi = false
                    ------XLog.Warning("消耗剑气缓存" .. self._jianqiCounter)
                    self._canUseJianqi = true
                    ------XLog.Warning("重置输入")
                    if self._jianqiCounter == 3 then
                        self._proxy:ApplyMagic(self._uuid, self._uuid, 1056036)
                    end
                end

                if self._jianqiCounter <= 2 then
                    self._proxy:CastActionToSearchTarget(self._uuid, self._JianqiSkillGroup[self._jianqiCounter],
                        targetNpc)
                elseif self._jianqiCounter >= 3 and self._jianqiCounter < 5 then
                    if self._jianqiCounter == 3 then
                        self._proxy:ApplyMagic(self._uuid, self._uuid, 1056036)
                    end
                    self._proxy:CastActionToSearchTarget(self._uuid, self._JianqiSkillGroup[self._proxy:Random(1, 3)],
                        targetNpc)
                else --self._jianqiCounter == 5 then
                    self._proxy:CastActionToSearchTarget(self._uuid, self._JianqiSkillGroup[3], targetNpc)
                end

                self._proxy:ApplyMagic(self._uuid, self._uuid, self._JianqiSpeedGroup[self._jianqiCounter]) --剑气加速
                self._useJianqi = false
                ------XLog.Warning("消耗剑气缓存" .. self._jianqiCounter)
                self._canUseJianqi = true

                --不进行剑气连击
            else
                ------XLog.Warning("剑气结束")
                self._proxy:AbortAction(self._uuid, true)

                local targetNpc = self._proxy:SearchNpc(self._uuid, ENpcCampType.Camp2, 4, 15, -1)

                --无目标释放技能
                if (targetNpc == 0) or (not targetNpc) then
                    if not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                        self._proxy:CastActionEx(self._uuid, self._JianqiSkillGroup[4], 0.35, 5)
                    else
                        self._proxy:CastAction(self._uuid, self._JianqiSkillGroup[4])
                    end
                    self._useJianqi = false
                    self._jianqiCounter = 0
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101)
                    return
                end

                --有目标释放技能
                local targetPos = self._proxy:GetNpcPosition(targetNpc)

                self._proxy:SetNpcFaceToPosition(self._uuid, targetPos) --转向
                self._proxy:SetFightTarget(self._uuid, targetNpc)       --设置战斗目标
                self._proxy:SetNpcFocusTarget(self._uuid, targetNpc)    --镜头锁定

                if not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                    self._proxy:CastActionToTargetEx(self._uuid, self._JianqiSkillGroup[4], targetNpc, 0.35, 5)
                else
                    self._proxy:CastActionToTarget(self._uuid, self._JianqiSkillGroup[4], targetNpc)
                end
                self._useJianqi = false
                self._jianqiCounter = 0
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101)
            end
        end
    end
end

function XCharR5Lucia2:EquipTuoWei()
    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        local suc, skillId = self._proxy:TryGetCurrentAction(self._uuid)
        if self._SkillExId[skillId] then
            ----XLog.Warning("yes")
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051028)
        end
    end
end

-- 对应普通登龙：将场上所有有效单位的普通剑损等量转换为解放剑损，不依赖锁定或命中目标。
function XCharR5Lucia2:ConvertAllSmallSwordScars()
    for _, npcUuid in ipairs(self._proxy:GetNpcList()) do
        if npcUuid ~= 0 and self._proxy:CheckNpc(npcUuid) and not self._proxy:IsNpcDead(npcUuid)
            and self._proxy:CheckBuffByKind(npcUuid, SmallSwordScarBuff) then
            local swordScarCount = self._proxy:GetBuffStacks(npcUuid, SmallSwordScarBuff)
            if swordScarCount > 0 then
                self._proxy:RemoveBuffByKindAndCount(npcUuid, SmallSwordScarBuff, 0)
                self._proxy:ApplyMagic(self._uuid, npcUuid, ReleasedSwordScarMagic, 1, 0, swordScarCount)
            end
        end
    end
end

function XCharR5Lucia2:RevertAllReleasedSwordScars()
    -- 对应大登龙终结退出：保留本次已引爆目标新增的大剑损，其余目标等量转回小剑损。
    for _, npcUuid in ipairs(self._proxy:GetNpcList()) do
        if npcUuid ~= 0 and self._proxy:CheckNpc(npcUuid) and not self._proxy:IsNpcDead(npcUuid)
            and not self._denglongFinalDetonatedTargets[npcUuid] then
            local swordScarCount = self._proxy:GetBuffStacks(npcUuid, ReleasedSwordScarMagic)
            if swordScarCount > 0 then
                self._proxy:RemoveBuffByKindAndCount(npcUuid, ReleasedSwordScarMagic, 0)
                self._proxy:ApplyMagic(self._uuid, npcUuid, SmallSwordScarBuff, 1, 0, swordScarCount)
            end
        end
    end
end

function XCharR5Lucia2:ControlUltSkillUI(SwitchType)    --大招控制UI隐藏
    if SwitchType == UIControl.Off then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,3)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,3)         --隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,false)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,3) 

    elseif SwitchType == UIControl.On then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,1)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,1)         --隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,true)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,1)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,1)
    end
end

function XCharR5Lucia2:ResetOdachiOnReconnect()
    if self._proxy:GetLocalPlayerNpcId() == self._uuid then
        -- 清除同步回来的大太刀窗口，即使天赋脚本尚未启动本地倒计时。
        self._proxy:RemoveBuff(self._uuid, OdachiStateBuff)
        for _, buffId in ipairs(OdachiWindowBuffs) do
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
        if self._proxy:GetNpcAttribValue(self._uuid, 49) > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownClearMagic)
        end
        if not self._proxy:CheckBuffByKind(self._uuid, 10510001) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051061)
    elseif self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051062)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051026)
    end
    self:RestoreWeaponState()
end

-- 对应断线重连：按同步武器标记恢复动画层与输入，不重放切刀CD或天赋能量。
function XCharR5Lucia2:RestoreWeaponState()
    local state = self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
        and ReconnectWeaponState.Odachi or ReconnectWeaponState.DualBlade
    self._proxy:SetNpcAnimationLayer(self._uuid, state.Layer)
    self._AttackButton = state.Attack
    self._SkillThird = state.Third
    for index, skillId in ipairs(state.Jianqi) do
        self._JianqiSkillGroup[index] = skillId
    end
    self._JuheXuli = state.Iaido[1]
    self._JuheXuliSkillTypeTwo = state.Iaido[2]
    self._JuheXuliSkill = state.Iaido[3]
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._AttackButton)
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._SkillThird)
end

return XCharR5Lucia2
