---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local EGameplayTag = require("Enum/XGameplayTag")
local Utils = require("Common/XDlcFightUtils")

---2.0慈悲者脚本
---@class XChar7008 : XHaru2CharBase
---@field _haru2SuperQteTriggered boolean
local XCharR3cibeizhe = XDlcScriptManager.RegCharScript(7008, "XChar7008", Base)

---重击配置初始化
local HEAVY_ENERGY_ATTR = ENpcAttrib.HeavyEnergy
local HEAVY_ENERGY_ATTR_2 = ENpcAttrib.CustomEnergyGroup1
local HEAVY_ENERGY_DEFAULT_MAX = 100
local HEAVY_ENERGY_DEFAULT_MAX_2 = 100
local STAGE1_HEAVY_ATTACK_SKILL = 7008018
local STAGE2_HEAVY_ATTACK_SKILL = 7008026
---投影Npc UUID同步黑板键
local SHADOW_UUID_BB_KEY = 70080001

--- 重击技能动作帧事件，用于推进 Super QTE 三段状态
local SUPER_QTE_EVENT_PREPARE = "Haru2SuperQtePrepare"
local SUPER_QTE_EVENT_ACTIVATE = "Haru2SuperQteActivate"
local SUPER_QTE_EVENT_COUNT_DOWN = "Haru2SuperQteCountDown"

local CHECK_ADD_BALL_AUTO_INTERVAL = 6
local CHECK_ADD_BALL_NORMAL_ATTACK_HIT_MARK_INTERVAL = 1.5

---@enum switchSkillType
local _switchSkillType = {
    none = 0,
    normalSwitch = 1,
    superQTE = 2,
    poiseBreakChase = 3,
    superCombo = 10,
}

function XCharR3cibeizhe:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    ---初始化战斗技能映射表，用于给技能加能量相关的magic或人为归类（代替tag）
    self:InitSkillControllerTable()

    ---- 初始化重击释放开关
    self._canUseHeavyAtk = false

    --- 自动回球计时器
    self._addBallTimer = 0

    ---普攻命中回球的计时器
    self._addBallByNormalHitResultTimer = 0

    --- 检测普攻命中回球所需的命中记录
    self._normalAtkHitResultCheckAddBall = {skillId = 0, isActive = false, hitTime = 0.0}

    ---记录普攻每段首次命中回能
    self._normalAtkFirstHitEnergyRecord = 0

    ----测试：状态机设置为layer1
    ---self._proxy:SetNpcAnimationLayer(self._uuid,1)

    --- Prepare 成功后置 true，CountDown 或重击中断后清除
    self._haru2SuperQteTriggered = false
    self:RefreshHeavyAttackCondition()

    ---注册宇宙球聚合子弹
    self._atksp2MissileObj = 0

    ---注册普攻5魔方特效子弹
    self._atk5MissileObj = 0

    ---注册一阶段技能1漩涡子弹
    self._skill1MissileObj = 0

    ---注册技能2眼睛子弹
    self._skill2MissileObj = 0

    ---二阶普攻3切开球刀光位置存值
    self._Melee3spHitEffectMissilePos = {x=0, y=0, z=0}

    ---二阶普攻345踩球特效存值
    self._stairsBall01 = 0
    self._stairsBall02 = 0
    self._stairsBall03 = 0
    self._stairsBall04 = 0
    self._stairsBall05 = 0
    self._stairsBall06 = 0

    ---pt领域子弹存值
    self._ptFieldMissileUUID01 = 0
    self._ptFieldMissileUUID02 = 0

    ---注册投影
    self._shadowObj = 0
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, SHADOW_UUID_BB_KEY)
    if isGainControl then
        ---客户端取得控制权时，从同步黑板恢复服务端创建的投影UUID
        local hasShadow, shadowObj = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, SHADOW_UUID_BB_KEY)
        if hasShadow and shadowObj > 0 then
            self._shadowObj = shadowObj
        end
    else
        ---出生时创建投影
        self:SpawnShadow()
    end

    ---初始化战斗资源最大值
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008610)
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008611)
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008612)
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008613)

    ---初始化回球规则
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008006) --普攻回球
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008007) --自动回球

    ---出生时形态标记
    self._curStage = 1 --1为1形态 2为2形态 出生时默认1
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008077) --Buff添加自定义Flag

    ---出生加球
    self._proxy:ApplyMagic(self._uuid,self._uuid,7008801,1,0,1)

    ---出生时添加破韧合击位置标记
    self._proxy:ApplyMagic(self._uuid,self._uuid, 1000704)

    ---出生时添加监听pt状态变化并处理评分锁定的buff
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008008)

    --self._proxy:ApplyMagic(self._uuid,self._uuid, 7008100) --CE测试用 锁1血
    --self._proxy:ApplyMagic(self._uuid,self._uuid, 7008000) --测试 出生时自动进二阶段
    --self._proxy:ApplyMagic(self._uuid,self._uuid, 7008019) --测试 后台追击出生时直接启动

    ---重开时处理模型状态
    self:ChangeModelGroup(self._curStage)
end

---@param dt number @ delta time
function XCharR3cibeizhe:Update(dt)
    Base.Update(self, dt)

    ---自动加球
    self:AutoAddBall()

    ---根据普攻命中记录回球
    self:TryAddBallByNormalAtkHitResult()

    ---刷新重击释放条件，重击条件满足时更换HighLight技能组
    self:RefreshHeavyAttackCondition()
    --print(self._canUseHeavyAtk)
    if self._curStage > 1 then
        if self._canUseHeavyAtk then
            self._proxy:SetSkillGroup(self._uuid,1,700821)
        else
            self._proxy:SetSkillGroup(self._uuid,1,700802)
        end
    else
        if self._canUseHeavyAtk then
            self._proxy:SetSkillGroup(self._uuid,1,700811)
        else
            self._proxy:SetSkillGroup(self._uuid,1,700801)
        end
    end

end

function XCharR3cibeizhe:Terminate()
    Base.Terminate(self)
    --[[
    ---脚本回收时还原黑板
    self._proxy:UnregisterBBSync(XVarDomain.Npc, self._uuid, 70080003)
    ]]--
    ---删除投影
    self:DestroyShadow()
end

function XCharR3cibeizhe:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent,self._uuid) -- 注册帧事件内发送事件执行
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(EWorldEvent.NpcActionStateChange) --注册状态变化事件
    self._proxy:RegisterEvent(EWorldEvent.MissileHit) --注册子弹命中事件
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) --注册buff添加事件
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) --注册buff移除事件
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore) --注册技能动作释放前事件
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter) --注册技能释放成功事件
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) --注册退出技能事件
    --self._proxy:RegisterEvent(EWorldEvent.CharStayStateChanged) --注册角色留场状态变化事件
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar) --注册换人完成事件

    --self._proxy:RegisterEvent(EWorldEvent.PtRateValueChanged) --注册PT战斗评分值变化事件
    self._proxy:RegisterEvent(EWorldEvent.PtRateLevelChanged) --注册PT战斗评分等级变化事件
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged) --注册PT状态变化事件
    --self._proxy:RegisterEvent(EWorldEvent.EnterLevel) --进入关卡事件


    --self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid) --注册伤害事件前修改伤害事件
    --self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore,self._uuid) --注册伤害前事件
    --self._proxy:RegisterEvent(EWorldEvent.MechanismStop) --注册特殊机制条监听事件
    self._proxy:RegisterEvent(EWorldEvent.MissileDead) --注册子弹销毁事件
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate) --注册子弹创建事件
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge) --注册闪避事件

    --self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess,self._uuid) --注册反击
    --self._proxy:RegisterEvent(EWorldEvent.NpcWrestleStart) --注册角力开始事件
    --self._proxy:RegisterEvent(EWorldEvent.NpcWrestlePursuit) --注册角力失败事件
    --self._proxy:RegisterEvent(EWorldEvent.NpcWrestleReversal) --注册角力弹开事件
    --self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector) --注册护盾变化事件
    --self._proxy:RegisterEvent(EWorldEvent.FullChainStageEnd) --注册fc终结技结束事件
end

---@param eventType number
---@param eventArgs userdata
function XCharR3cibeizhe:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.NpcActionStateChange then
        self:OnNpcActionStateChange(eventArgs.NpcUUID,eventArgs.PrevState,eventArgs.NextState)
    elseif eventType == EWorldEvent.MissileCreate then
        self:OnMissileCreateEvent(eventArgs.MissileUUID)
    end
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR3cibeizhe:OnNpcSkillActionKeyframeSendEvent(launcher,eventName,skillActionId,keyFrameId,skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self,launcher,eventName,skillActionId,keyFrameId,skillId)
    ---过滤非自身触发的事件
    if launcher ~= self._uuid then
        return
    end

    ---普攻5子弹
    if (eventName == "Melee5EffectMissile") then
        self._atk5MissileObj = self:SpawnMissileByCondition(700801504,700801504,1,700801505,700801505,1)
    end

    ---普攻5未成功进6时删除普攻5子弹
    if(eventName == "Melee5DelMissile") then
        self:DeleteMissileAndSpawnChild(0,self._atk5MissileObj,700801506,700801506,1)
    end

    ---普攻5伤害子弹
    if (eventName == "Melee5HitBox") then
        self:SpawnMissileByCondition(700801502,700801502,1,700801512,700801502,1)
    end

    ---二阶段普攻3删除宇宙球聚合子弹并添加刀光
    if (eventName == "MeleeSp3DelMissileObj") then
        self._proxy:DoCreateChildMissile(self._atksp2MissileObj)
        self:DelayDeleteMissile(0,self._atksp2MissileObj)
    end

    ---重击特效子弹
    if (eventName == "MeleeSpEffectMissile") then
        self:SpawnMissileByCondition(700801806,700801806,1,700801816,700801806,1)
    end

    ---重击伤害子弹
    if (eventName == "MeleeSpHitBox") then
        self:SpawnMissileByCondition(700801814,700801814,1,700801824,700801814,1)
    end

    ---技能1三消子弹
    if (eventName == "Skill1SpawnMissile") then
        if (keyFrameId == 700803303) then
            self._skill1MissileObj = self:SpawnMissileByCondition(700803303,700803303,1,700803313,700803303,1,15)
        elseif (keyFrameId == 700803103) then
            self._skill1MissileObj = self:SpawnMissileByCondition(700803303,700803103,1,700803313,700803103,1,15)
        end
        
    end

    ---一阶段技能1在漩涡位置创建伤害子弹
    if (eventName == "Skill1SpawnDmgMissile") then
        if (keyFrameId == 700803304) then
            --三消漩涡伤害
            self:SpawnMissileByMissileTransform(self._skill1MissileObj,700803304,700803304,1)
        elseif (keyFrameId ==700803104) then
            --一消漩涡伤害
            self:SpawnMissileByMissileTransform(self._skill1MissileObj,700803304,700803104,1)
        end

    end

    ---一阶段技能1-2延迟删除漩涡子弹并创建双星下落子弹
    if (eventName == "Skill1-2SpawnChild") then
        self:DeleteMissileAndSpawnChild(0.2,self._skill1MissileObj)
    end

    ---一阶段技能2创建眼睛子弹
    if (eventName == "Skill2SpawnMissile") then
        self._skill2MissileObj = self:SpawnMissileByCondition(700804102,700804102,1,700804112,700804102,1)
    end

    ---一阶技能2伤害子弹
    if (eventName == "Skill2HitBox") then
        if (keyFrameId == 700804307) then
            self:SpawnMissileByMissileTransform(self._skill2MissileObj,700804107,700804307,1)
        elseif keyFrameId ==700804107 then
            self:SpawnMissileByMissileTransform(self._skill2MissileObj,700804107,700804107,1)
        end
    end

    ---一阶段技能2在有锁定目标时运镜
    if (eventName == "Skill2CameraAmend") then
        local lockTargetID, attackTargetUUID = self._proxy:GetLockTarget()
        if attackTargetUUID ~= 0 and lockTargetID ~= 0 then
            self._proxy:ApplyMagic(self._uuid,self._uuid, 7008218)
        end
    end

    ---切换2阶段模型相关表现
    if (eventName == "ChangeModelGroup2") then
        self:ChangeModelGroup(2)
    end


    ---二阶段重击给目标上受击特效
    if (eventName == "MeleeSp2HitEffect") then
        local lockTarget, lockTargetChar = self._proxy:GetLockTarget()
        if lockTargetChar == 0 or lockTarget == 0 then
            return
        end
        self._proxy:ApplyMagic(self._uuid,lockTargetChar, 7008463)
    end

    ---变身技帧事件中添加变身Buff
    if (eventName == "Skill3AddChangeBuff") then
        self._proxy:ApplyMagic(self._uuid,self._uuid, 7008000)
    end

    ---必杀技帧事件中移除变身buff
    if (eventName == "SkillExRemoveChangeBuff") then
        self._proxy:ApplyMagic(self._uuid,self._uuid, 7008099)
    end

    ---破韧启动临时切换为二形态模型组
    if (eventName == "breakEntryAttackChangeModel") then
        if self._curStage <= 1 then
            self:ChangeModelGroup(2)
        end
    end

    ---破韧启动结束时还原一形态技能组
    if (eventName == "breakEntryAttackRevertModel") then
        if self._curStage <= 1 then
            self:ChangeModelGroup(1)
        end
    end

    ---破韧启动技召唤投影
    if (eventName == "breakEntryAttackShadow") then
        local teleportLocation = self._proxy:GetNpcPosition(self._uuid)
        local castRotation = self._proxy:GetNpcRotation(self._uuid)
        self._proxy:SetNpcPosAndRot(self._shadowObj,teleportLocation,castRotation,true)
        self._proxy:SetNpcAnimationLayer(self._shadowObj,0)
        self._proxy:CastAction(self._shadowObj,7008204)
    end

    ---一阶段重击召唤投影
    if (eventName == "MeleeSpShadow") then
        local teleportLocation = self._proxy:GetNpcOffsetPositionByFacing(self._uuid,{x=0, y=0, z=0},1.2)
        local castRotation = self._proxy:GetNpcRotation(self._uuid)
        self._proxy:SetNpcPosAndRot(self._shadowObj,teleportLocation,castRotation,true)
        self._proxy:SetNpcAnimationLayer(self._shadowObj,0)
        self._proxy:CastAction(self._shadowObj,7008020)
    end

    ---普攻4召唤投影
    if (eventName == "Melee4Shadow") then
        local teleportLocation = self._proxy:GetNpcOffsetPositionByFacing(self._uuid,{x=0, y=0, z=0},0.45)
        local castRotation = self._proxy:GetNpcRotation(self._uuid)
        self._proxy:SetNpcPosAndRot(self._shadowObj,teleportLocation,castRotation,true)
        self._proxy:SetNpcAnimationLayer(self._shadowObj,0)
        self._proxy:CastAction(self._shadowObj,7008019)
        self._proxy:AddTimerTask(0.1,function()
            self._proxy:ApplyMagic(self._uuid,self._shadowObj, 7008017)
        end)
        self._proxy:AddTimerTask(0.2,function()
            self._proxy:ApplyMagic(self._uuid,self._shadowObj, 7008063)
            self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008413,1)
        end)
    end

    ---二阶普攻2创建空怪
    if (eventName == "MeleeSp2SpawnMissile") then
        local lockTargetID, attackTargetUUID = self._proxy:GetLockTarget()
        if attackTargetUUID == 0 or lockTargetID == 0 then
            local spawnPos = self._proxy:GetNpcOffsetPositionByFacing(self._uuid,{x=0, y=-12, z=0},6)
            spawnPos.y = spawnPos.y + 2.3
            attackTargetUUID = self._proxy:GenerateNpc(7100, 2, spawnPos, {x=0, y=0, z=0})
            self._proxy:AddTimerTask(4,function()
                self._proxy:DestroyNpc(attackTargetUUID)
            end)
            self._meleeSpEmptyTarget = attackTargetUUID
            self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802206,700802206)
            self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802208,700802208)
            self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802210,700802210)
            self._proxy:AddTimerTask(0.05,function()
                self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802207,700802207)
                self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802209,700802209)
                self._proxy:LaunchMissile(self._uuid,attackTargetUUID,700802211,700802211)
            end)
        else
            ---有目标时打部位
            self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802206,700802206)
            self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802208,700802208)
            self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802210,700802210)
            self._proxy:AddTimerTask(0.05,function()
                self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802207,700802207)
                self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802209,700802209)
                self._proxy:LaunchMissileToSearchTarget(self._uuid,lockTargetID,700802211,700802211)
            end)
        end
    end

    --- 二阶普攻3投影
    if (eventName == "MeleeSp3SpawnUpstairEffect") then
        local lockTargetID, attackTargetUUID = self._proxy:GetLockTarget()
        local selfLocation = self._proxy:GetNpcPosition(self._uuid) --自身位置
        if attackTargetUUID == 0 or lockTargetID == 0 then
            ---若二段普攻已创建空怪或空怪存在 则沿用
            if self._meleeSpEmptyTarget ~= 0 and self._proxy:CheckNpc(self._meleeSpEmptyTarget) then
                attackTargetUUID = self._meleeSpEmptyTarget
            else
                ---无锁定目标且无空怪时创建空怪
                local spawnPos = {x=0, y=0, z=0}
                spawnPos = self._proxy:GetNpcOffsetPositionByFacing(self._uuid, {x=0, y=18, z=0}, 6)
                spawnPos.y = spawnPos.y + 2.3
                --print("spawnPos x="..spawnPos.x.." y="..spawnPos.y.." z="..spawnPos.z)
                attackTargetUUID = self._proxy:GenerateNpc(7100, 2, spawnPos, {x=0, y=0, z=0})
                self._proxy:AddTimerTask(3,function()
                    self._proxy:DestroyNpc(attackTargetUUID)
                end)
            end
        end
        ---计算投影传送位置
        local teleportLocation = self._proxy:GetNpcOffsetPosition(attackTargetUUID, selfLocation, {x=0, y=-30, z=0}, 6.5)
        --print(string.format("teleportLocation=%.2f,%.2f,%.2f", teleportLocation.x, teleportLocation.y, teleportLocation.z))
        ---计算投影传送后朝向
        local attackTargetLocation = self._proxy:GetNpcPosition(attackTargetUUID)
        --print(string.format("targetLocation=%.2f,%.2f,%.2f", attackTargetLocation.x, attackTargetLocation.y, attackTargetLocation.z))
        local castFacingOffset = {x=0, y=-4, z=0}
        local teleportFacingLocation = Utils.GetPositionOffsetPosition(teleportLocation, attackTargetLocation, castFacingOffset, 6.5) --投影传送后面向此坐标
        --print(string.format("teleportFacingLocation=%.2f,%.2f,%.2f", teleportFacingLocation.x, teleportFacingLocation.y, teleportLocation.z))
        local teleportRotation = {x=0, y=Utils.GetWorldYawOffsetPosToPos(teleportLocation,teleportFacingLocation), z=0}
        --print(string.format("teleportRotation=%.2f,%.2f,%.2f", teleportRotation.x, teleportRotation.y, teleportRotation.z))
        ---传送投影
        self._proxy:SetNpcPosAndRot(self._shadowObj,teleportLocation,teleportRotation,true)
        self._proxy:SetNpcAnimationLayer(self._shadowObj,1)
        self._proxy:CastActionEx(self._shadowObj,7008123,0.45,0)
        self._proxy:AddTimerTask(0.1,function()
            self._proxy:ApplyMagic(self._uuid,self._shadowObj, 7008107)
        end) --放技能时直接顿帧会RootSpere位置不对 疑似是逻辑骨骼位置没有立即同步，加了个延迟好了
        ---打散聚合球，生成空中踩球特效
        self._proxy:AddTimerTask(0.1,function()
            self:ShootEffectFromTargetToShadow(attackTargetUUID,self._shadowObj)
        end)
    end

    ---清除空怪
    if (eventName == "MeleeSpDelEmptyTarget") then
        if self._meleeSpEmptyTarget ~= 0 then
            self._proxy:DestroyNpc(self._meleeSpEmptyTarget)
            self._meleeSpEmptyTarget = 0
        end
    end

    ---踩球特效回收
    if (eventName == "DelStairsBallMeleeSp4") then
        self._proxy:RemoveBoneEffect(self._stairsBall01)
        self._proxy:RemoveBoneEffect(self._stairsBall02)
        self._proxy:RemoveBoneEffect(self._stairsBall03)
        self._proxy:RemoveBoneEffect(self._stairsBall05)
        self._proxy:RemoveBoneEffect(self._stairsBall06)
    end

    if (eventName == "DelStairsBallMeleeSp5") then
        self._proxy:RemoveBoneEffect(self._stairsBall04)
    end

    ---释放FullChain终结技
    if (eventName == "ActiveFullChainEndSkill") then
        self._proxy:AbortAction(self._uuid,true)
        self:TrySetSkillTarget()
        self._proxy:CastAction(self._uuid,7008113)
    end

    ---响应超QTE状态变化帧事件
    self:HandleHaru2SuperQteEvent(launcher, eventName, skillActionId)

    ---PT合击结束开ui
    if (eventName == "PtComboAtkSwitchUiOn") then
        self:PTUIcontrol(true)
    end

end

function XCharR3cibeizhe:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, SkillActionId, MagicTags)
    Base.OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, SkillActionId, MagicTags)
    if launcherId ~= self._uuid then
        return
    end

    if targetId == self._meleeSpEmptyTarget then
        return
    end
    --print(magicId)

    ---普攻命中记录，用于update中检测加球
    self:TrySetNormalAtkHitResult(SkillActionId, MagicTags)

    ---普攻每段首次命中加能量
    self:TryAddEnergyByNormalAtkFirstHit(magicId, MagicTags)

    ---PT合击段数太多了 加评分放在这里
    if magicId == 7008543 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008711,5,0,1)
    end

end

function XCharR3cibeizhe:OnMissileCreateEvent(missileUUID)
    local success,missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not success then
        return
    end


    if missileTemplateId == 700810108 then
        print("700810108")
    end


    ---二形态技能2-2爆炸子弹生成时震屏
    if missileTemplateId == 700807224 or missileTemplateId == 700807224 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7008328)
    end

    self:RecordPtFieldMissileID(missileTemplateId, missileUUID)

end

function XCharR3cibeizhe:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self,missileUUID,targetNpcUUID,launcherNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    ---获取子弹实例的模板id
    local success,missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not success then
        return
    end

    --[[
    ---debug用 打印匹配id的子弹id
    if missileTemplateId == 700803404 then
        print(missileTemplateId)
    end
    ]]--

    ---二阶段普攻2召唤宇宙球聚合子弹
    if missileTemplateId == 700802212 or missileTemplateId == 700802206 then
        local success_0,MissileObj = self._proxy:LaunchMissile(launcherNpcUUID,targetNpcUUID,700802219,700802219,1)
        if not success_0 then
            return
        end
        self._atksp2MissileObj = MissileObj
    end
end

function XCharR3cibeizhe:OnMissileDeadEvent(missileUUID)
    local success,missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not success then
        return
    end

    --[[
    if missileTemplateId == 700809126 then
        print(missileUUID)
    end
    ]]--

    if missileTemplateId == 700810108 then
        self._ptFieldMissileUUID01 = 0
    elseif missileTemplateId == 700810120 then
        self._ptFieldMissileUUID02 = 0
    end
end

function XCharR3cibeizhe:XNpcChangeProtectorArgs(LauncherId, TargetId, Value, TotalValue)
    Base.XNpcChangeProtectorArgs(self)
end

function XCharR3cibeizhe:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    Base.OnNpcAddBuffEvent(self,casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    if npcUUID ~= self._uuid then
        return
    end

    ---进入二阶段
    if buffId == 7008000 then
        ---设置2形态判断标记
        self._curStage = 2
        self._proxy:RemoveBuff(self._uuid,7008077)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008078)
        ---投影切二阶段
        self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008000,1,0,1)
        ---添加宇宙球并设置法杖隐藏 角色后台时不做处理 切人处已处理过
        if not self._proxy:GetCharState(self._uuid) == ECharState.Background then
            self:ActiveGalaxyBall()
            self:SetScepterVisibility(false)
        end
        ---切换2阶段模型相关表现
        self:ChangeModelGroup(2)
        ---切换动画状态机层与技能组
        self:ChangeAnimLayerAndSetSkillGroup(self._curStage)
        ---头像六边形充能条绑定二阶重击能量
        self._proxy:SetHaru2PortraitHeavyEnergyAttribute(self._uuid, HEAVY_ENERGY_ATTR_2)
        ---进入二阶段+4红球
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008820,1,0,1)
    end

    ---pt合击命中时 全队停帧
    if buffId == 7008432 then
        local teamCharList = self._proxy:GetPlayerNpcList(true)
        for _, i in ipairs(teamCharList) do
            if self._proxy:CheckNpc(i) then
                if not self._proxy:IsNpcDead(i) then
                    self._proxy:ApplyMagic(self._uuid,i,7008433,1,0,1)
                end
            end
        end
    end

    if buffId == 7008094 then
        if self._curStage <= 1 then
            ---这里一般情况下不存在二段激活时替换技能组的情况 如需保底 可以加在二段技能组还原那里
            self._proxy:SetSkillGroup(self._uuid,14,700833)
        end
    end

    if buffId == 7008095 then
        if self._curStage > 1 then
            ---这里目前不存在二段激活时替换技能组的情况 若二阶普攻4、5能够触发闪避判定 需要补保底
            self._proxy:SetSkillGroup(self._uuid,14,700863)
        end
    end

    ---必杀屏蔽UI
    if buffId == 7008054 then
        self:ControlSkillExUI(true)
    end

    ---开启后台追击机制后 开启头像特效播放
    if buffId == 7008019 then
        self._proxy:SetHaru2PortraitEffectActive(self._uuid,true)
    end
end


function XCharR3cibeizhe:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self,casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    if self._proxy:GetMagicTags(buffId) then
        if self._proxy:GetMagicTags(buffId).Count > 0 then
            if GameplayTag.CSMatchAnyTag(self._proxy:GetMagicTags(buffId),{EGameplayTag.Custom_Char_Char7008_Stage2_Skill01_RevertCamFov}) then
               ---镜头Fov还原
                self._proxy:ApplyMagic(npcUUID, npcUUID, 7008200, 1)
            elseif GameplayTag.CSMatchAnyTag(self._proxy:GetMagicTags(buffId),{EGameplayTag.Custom_Char_Char7008_Stage2_Evade_RevertModelCaseState}) then
                ---角色隐藏还原时保底
                if self._curStage == 2 then
                    self._proxy:AddTimerTask(0.1,function()
                        self:ChangeModelGroup(2)
                    end)
                elseif self._curStage == 1 then
                    self._proxy:AddTimerTask(0.1,function()
                        self:ChangeModelGroup(1)
                    end)
                end
            end
        end
    end

    ---退出二阶段时移除所有宇宙球并设置法杖显示
    if buffId == 7008000 then
        ---设置1形态判断标记
        self._curStage = 1
        self._proxy:RemoveBuff(self._uuid,7008078)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008077)
        ---投影切一阶段
        self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008099,1,0,1)
        ---武器显隐控制 角色后台时不做处理 切人处已处理过
        if not self._proxy:GetCharState(self._uuid) == ECharState.Background then
            self:UnactiveGalaxyBall()
            self:SetScepterVisibility(true)
        end
        self:ChangeModelGroup(1)
        ---切换动画状态机层与技能组
        self:ChangeAnimLayerAndSetSkillGroup(self._curStage)
        ---头像六边形充能条绑定一阶重击能量
        self._proxy:SetHaru2PortraitHeavyEnergyAttribute(self._uuid, HEAVY_ENERGY_ATTR)
    end

    if buffId == 7008054 then
        self:ControlSkillExUI(false)
    end

    if buffId == 7008094 or buffId == 7008095 then
        if self._curStage <= 1 then
            if not self._proxy:CheckBuffByKind(self._uuid,7008071) then
                ---保底 若此时已替换二段技能组则什么都不做
                self._proxy:SetSkillGroup(self._uuid,14,700831)
            end
        else
            if not self._proxy:CheckBuffByKind(self._uuid,7008072) then
                ---保底 若此时已替换二段技能组则什么都不做
                self._proxy:SetSkillGroup(self._uuid,14,700861)
            end
        end
    end

    if buffId == 7008019 then
        self._proxy:SetHaru2PortraitEffectActive(self._uuid,false)
    end
end

function XCharR3cibeizhe:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    ---释放合击技能时临时切换至所需的状态机层
    if table.contains(self._switchSkillActionNeedAnimFromLayerId1, skillActionId) and self._curStage == 1 then
        self._proxy:SetNpcAnimationLayer(self._uuid,1)
    elseif table.contains(self._switchSkillActionNeedAnimFromLayerId0, skillActionId) and self._curStage == 2 then
        self._proxy:SetNpcAnimationLayer(self._uuid,0)
    end

    ---普通入场时找目标
    if skillActionId == 7008001 then
        self:TrySetSkillTarget()
    end

    ---PT合击屏蔽ui
    if skillActionId == 7008102 then
        self:PTUIcontrol(false)
    end

    ---@desc 临时处理 连续释放重击时 在后一个重击开启时强行重设一下超QTE状态 使后释放的重击能够正常触发队友超QTE
    --- 后续需要优化 比如直接延续倒计时状态之类的 让ui上的换人提示不要中断
    if skillActionId == 7008048 or skillActionId == 7008018 then
        local curSuperQteState = self._proxy:Haru2GetSuperQteState()
        if curSuperQteState ~= EHaru2SuperQteState.End then
            self:TrySetSuperQteState(EHaru2SuperQteState.End)
        end
    end
end

function XCharR3cibeizhe:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self,skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    ---判断技能id可派生消球连段2，切换技能组
    self:CheckSkillIdAndChangeSkillGroup(skillId)

    ---成功释放白嫖消球后 删除标记buff（标记buff走buff移除事件还原技能组）
    if skillId == 7008133 then
        self._proxy:RemoveBuff(self._uuid,7008094)
        ---成功触发免费红三消时添加极限闪避标记的施加cd
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008093)
    end
    if skillId == 7008163 then
        self._proxy:RemoveBuff(self._uuid,7008095)
        ---成功触发免费红三消时添加极限闪避标记的施加cd
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008093)
    end

    ---技能释放加重击能量、必杀能量、变身技能量
    local addSkillEnergy = self._addSkillEnergy[skillId]
    if addSkillEnergy then
        addSkillEnergy()
    end
    ---加Pt能量
    local addPtEnergySkill = self._addPtEnergySkill[skillId]
    if addPtEnergySkill then
        addPtEnergySkill()
    end
    ---加pt评分
    local addPtLevelValueSkill = self._addPtLevelValueSkill[skillId]
    if addPtLevelValueSkill then
        addPtLevelValueSkill()
    end
    ---超QTE特殊加球
    local addSkillBallBySwitchIn = self._addSkillBallBySwitchIn[skillId]
    if addSkillBallBySwitchIn then
        addSkillBallBySwitchIn()
        self:OnBlueBallCountChanged()
    end
    ---白嫖三消特殊加球
    local addSkillBallByFreeCleanBallSkill = self._addSkillBallByFreeCleanBallSkill[skillId]
    if addSkillBallByFreeCleanBallSkill then
        addSkillBallByFreeCleanBallSkill()
        self:OnBlueBallCountChanged()
    end

    ---技能扣球逻辑
    self:CheckSkillIdAndReduceBall(skillId)
    self:OnBlueBallCountChanged() ---由于扣红球加蓝球 所以此处需要call一次蓝球变化事件

end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR3cibeizhe:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    ---重置用于加球检测的普攻命中记录中的技能id
    self._normalAtkHitResultCheckAddBall.skillId = 0

    ---刷新普攻命中回能记录
    self._normalAtkFirstHitEnergyRecord = 0

    ---尝试删除技能连段替换技能组的buff
    self._proxy:ApplyMagic(self._uuid,self._uuid,7008074)

    ---技能结束时还原正确的状态机层
    if self._curStage == 1 then
        self._proxy:SetNpcAnimationLayer(self._uuid,0)
    elseif self._curStage == 2 then
        self._proxy:SetNpcAnimationLayer(self._uuid,1)
    end

end

function XCharR3cibeizhe:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid then
        return
    end
    self:HandleHaru2SeverDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
end

--region 特殊保底用
function XCharR3cibeizhe:OnEnterJumpWeaponHide() --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self._uuid)
end

function XCharR3cibeizhe:OnExitJumpWeaponShow() -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self._uuid)
end
--endregion

---自身状态变化时
function XCharR3cibeizhe:OnNpcActionStateChange(NpcUUID,PrevState,NextState)
    Base.OnNpcActionStateChange(self,NpcUUID,PrevState,NextState)
    --print("self state changed!")
    if NpcUUID ~= self._uuid then
        return
    end
    ---处理武器显隐
    if self._proxy:GetCharState(self._uuid) == ECharState.Background then
        ---处于后台时 什么都不做/再处理一次隐藏
        self:UnactiveGalaxyBall(true)
        self:SetScepterVisibility(false)
    else
        ---不在后台时 做如下处理
        if PrevState == 0 then
            --print("Hide Galaxy Ball!")
            self:UnactiveGalaxyBall()
            self:SetScepterVisibility(false)

        elseif NextState == 0 then
            ---进入待机时
            if self._curStage == 2 then
                --print("Active Galaxy Ball!")
                ---处于二阶段
                self:ActiveGalaxyBall()
            else
                ---处于一阶段
                self:SetScepterVisibility(true)
            end
        elseif NextState == 3 then
            self:UnactiveGalaxyBall()
            self:SetScepterVisibility(false)
        end
    end

end

---发生角色切换时
function XCharR3cibeizhe:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    Base.OnSwitchChar(self,outNpcUUID, inNpcUUID, keyId, switchContext)
    local switchType = switchContext and switchContext.ActualSwitchType or ECharSwitchType.Null
    ---队友换人时激活后台机制判断
    if outNpcUUID ~= self._uuid and inNpcUUID ~= self._uuid then
        ---本次换人触发技能是否为超QTE
        if switchType == CS.StatusSyncFight.ECharSwitchType.SuperQTE then
            self:TryActiveShadowChaseAttack(switchContext.TargetId, inNpcUUID)
        end
    end

    if outNpcUUID == self._uuid then
        --print("char7008 switch out")
        self:UnactiveGalaxyBall(true)
        self:SetScepterVisibility(false)
        ---切离场时 判断此次若为重击-超QTE切人 给自己加投影追击启动buff
        if switchType == CS.StatusSyncFight.ECharSwitchType.SuperQTE then
            if not self._proxy:CheckBuffByKind(self._uuid,7008019) then
                self._proxy:ApplyMagic(self._uuid,self._uuid,7008019,1,0,1)
            end
        end
    end

    --[[
    if inNpcUUID == self._uuid then
        self:ControlSkillExUI(false)
    end
    ]]--
end

---PT状态切换时
function XCharR3cibeizhe:OnPowerTimeStateChanged(PlayerUUID, PrevState, NextState)
    Base.OnPowerTimeStateChanged(self,PlayerUUID, PrevState, NextState)

    if PrevState == 2 and NextState == 3 then
        --print("Enter PT!")
        if self._curStage ~= 2 then
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008000)
            self:ChangeModelGroup(2)
        end
        --FC测试用 开启PT后自动满PT评分 满必杀值
        --self._proxy:ApplyMagic(self._uuid,self._uuid,7008722)
        --self._proxy:ApplyMagic(self._uuid,self._uuid,7008604)
    end

    if NextState == 1 then
        ---自然退出时若必杀能量大于0则不退出二形态 否则退出二形态
        if self._curStage ~= 1 then
            if self._proxy:GetNpcAttribValue(self._uuid,41) <= 0 then
                self._proxy:ApplyMagic(self._uuid,self._uuid,7008099)
                self:ChangeModelGroup(1)
            end
        end
        ---[FullChain]退出PT状态时 还原超必杀技能组为普通必杀
        self._proxy:SetSkillGroup(self._uuid,4,700808)
        ---退出PT时删除领域特效
        self:RemovePtFieldMissileByRecord(self._ptFieldMissileUUID01)
        self:RemovePtFieldMissileByRecord(self._ptFieldMissileUUID02)
    end
end

function XCharR3cibeizhe:Haru2OnPTRankChangeAfter(oldRank, newState)
    Base.Haru2OnPTRankChangeAfter(self,oldRank, newState)
    ---[FullChain]评分变化时替换技能组
    if newState == 5 then
        self._proxy:SetSkillGroup(self._uuid,4,700881)
    elseif oldRank == 5 and newState ~= 5 then
        self._proxy:SetSkillGroup(self._uuid,4,700808)
    end
end

---出生时创建投影
function XCharR3cibeizhe:SpawnShadow()
    if self._proxy:CheckActorExist(self._shadowObj) then
        return
    end
    local spawnLocation = self._proxy:GetNpcPosition(self._uuid)
    local spawnRotation = self._proxy:GetNpcRotation(self._uuid)
    self._shadowObj = self._proxy:GenerateNpcForParent(self._uuid, 7108, 1, spawnLocation, spawnRotation)
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, SHADOW_UUID_BB_KEY, self._shadowObj)
    if self._shadowObj <= 0 then
        return
    end
    ---投影默认隐藏
    self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008098)
    ---关移动碰撞
    self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008005)
    ---无敌
    self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008001)
    ---霸体
    self._proxy:ApplyMagic(self._uuid,self._shadowObj,7008002)
end

---回收投影
function XCharR3cibeizhe:DestroyShadow()
    if not self._proxy:CheckActorExist(self._shadowObj) then
        self._shadowObj = 0
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, SHADOW_UUID_BB_KEY, self._shadowObj)
        return
    end
    self._proxy:DestroyNpc(self._shadowObj)
    self._shadowObj = 0
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, SHADOW_UUID_BB_KEY, self._shadowObj)
end

---切换模型组
---@param changeToStage int
function XCharR3cibeizhe:ChangeModelGroup(changeToStage)
    if changeToStage > 1 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008046)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008042)
    else
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008043)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008041)
    end
end

---添加所有宇宙球
function XCharR3cibeizhe:ActiveGalaxyBall()
    if self._proxy:CheckBuffByKind(self._uuid,7008018) then
        self._proxy:RemoveBuff(self._uuid,7008018)
    end
    if not self._proxy:CheckBuffByKind(self._uuid,7008010) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008011)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008012)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008013)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008014)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008015)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008016)
    end
end

---@desc 移除所有宇宙球，所有宇宙球共用一个buff kind
---@param directlyHide boolean
function XCharR3cibeizhe:UnactiveGalaxyBall(directlyHide)
    directlyHide = directlyHide or false
    if directlyHide then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008018)
    end
    if self._proxy:CheckBuffByKind(self._uuid,7008010) then
        self._proxy:RemoveBuff(self._uuid,7008010)
    end
end

---@desc 设置法杖显隐
---@param isChangeToVisible boolean
function XCharR3cibeizhe:SetScepterVisibility(isChangeToVisible)
    if isChangeToVisible then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008047)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008003)
    else
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008048)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008004)
    end
end

---@param launchID_rangeHasTarget int
---@param missileID_rangeHasTarget int
---@param level_rangeHasTarget int
---@param launchID_rangeHasNotTarget int
---@param missileID_rangeHasNotTarget int
---@param level_rangeHasNotTarget int
---@param keepDistance int
---@return int
---自身向目标发射子弹，若不存在目标/目标不在范围内，那么将在指定位置创建
function XCharR3cibeizhe:SpawnMissileByCondition(launchID_rangeHasTarget,missileID_rangeHasTarget,level_rangeHasTarget,launchID_rangeHasNotTarget,missileID_rangeHasNotTarget,level_rangeHasNotTarget,keepDistance)
    ---获取锁定目标并将其uuid保存为temp
    if keepDistance == nil then
        keepDistance = 0
    end
    local success,missileObj
    local lockTargetID, attackTargetUUID = self._proxy:GetLockTarget()
    if attackTargetUUID == 0 or lockTargetID == 0 then
        ---不存在锁定目标时向指定位置打子弹
        success,missileObj = self._proxy:LaunchMissile(self._uuid,self._uuid,launchID_rangeHasNotTarget,missileID_rangeHasNotTarget,level_rangeHasNotTarget)
    else
        local tempDistance = self._proxy:GetNpcDistance(self._uuid,attackTargetUUID,true)
        if tempDistance < keepDistance then --防止和目标距离过近时将远程特效创建在自己脚下
            ---范围内不存在锁定目标时向指定位置打子弹
            success,missileObj = self._proxy:LaunchMissile(self._uuid,self._uuid,launchID_rangeHasNotTarget,missileID_rangeHasNotTarget,level_rangeHasNotTarget)
        else
            ---存在目标时向目标发子弹
            success,missileObj = self._proxy:LaunchMissile(self._uuid,attackTargetUUID,launchID_rangeHasTarget,missileID_rangeHasTarget,level_rangeHasTarget)
        end
    end
    if success then
        return missileObj
    else return nil
    end
end

---创建子子弹并延迟删除父子弹
---@param delayDelTime float
---@param deleteMissileID int
function XCharR3cibeizhe:DeleteMissileAndSpawnChild(delayDelTime,deleteMissileID)
    local success,createdMissileList = self._proxy:DoCreateChildMissile(deleteMissileID)
    if not success then
        return false, {}
    end
    self:DelayDeleteMissile(delayDelTime,deleteMissileID)
    local createdMissileTable = self:CsReadOnlyListToLuaTable(createdMissileList)
    return createdMissileTable
end

---@param missileID int
---@param spawnLaunchId int
---@param spawnMissileID int
---@param spawnMissileLevel int
function XCharR3cibeizhe:SpawnMissileByMissileTransform(missileID,spawnLaunchId,spawnMissileID,spawnMissileLevel)
    if self._proxy:CheckActorExist(missileID) then
        local success,spawnPos = self._proxy:TryGetMissilePositionByUUID(missileID)
        if success then
            local hiddenNpcUUID = self._proxy:GenerateNpc(7100, 1, spawnPos, {x = 0, y = 180, z = 0})
            self._proxy:LaunchMissile(self._uuid,hiddenNpcUUID,spawnLaunchId,spawnMissileID,spawnMissileLevel)
            self._proxy:DestroyNpc(hiddenNpcUUID)
        end
    end
end

---@param delayTime float
---@param delMissileID int
function XCharR3cibeizhe:DelayDeleteMissile(delayTime,delMissileID)
    if not self._proxy:CheckActorExist(delMissileID) then
        return
    end
    if delayTime <= 0 then
        self._proxy:DestroyMissileByUUID(delMissileID)
    end
    self._proxy:AddTimerTask(delayTime,function()
        self._proxy:DestroyMissileByUUID(delMissileID)
    end )
end

function XCharR3cibeizhe:ShootEffectFromTargetToShadow(attackTargetUUID,shadowUUID)
    self._stairsBall01 =
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere1",0.15,0.86,1.2,0)
    self._stairsBall02 =
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere2",0.15,0.86,1.1,0)
    self._stairsBall03 =
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere3",0.15,0.86,1.1,0)
    self._stairsBall04 = --二阶普攻5回收
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere4",0.15,1.25,1.2,0)
    self._stairsBall05 =
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere5",0.15,0.86,1.4,0)
    self._stairsBall06 =
        self._proxy:DoCreateBoneEffectByTime("FxR3CibeizheWeapon",attackTargetUUID,"HitCase",shadowUUID,"RootSphere6",0.15,0.86,1.3,0)
end

---@desc 范围内是否存在锁定目标
---@return boolean
function XCharR3cibeizhe:RangeHasLockTarget(maxDistance,minDistance)
    local lockTargetID, attackTargetUUID = self._proxy:GetLockTarget()
    if attackTargetUUID == 0 and lockTargetID == 0 then
        return false
    end
    local tempDistance = self._proxy:GetNpcDistance(self._uuid,attackTargetUUID,true)
    if tempDistance > maxDistance or tempDistance < minDistance then
        return false
    end
    return true
end

---@desc 形态切换时切换状态机层并重设消球技能组
---@param stageType int 一形态还是二形态
function XCharR3cibeizhe:ChangeAnimLayerAndSetSkillGroup(stageType)
    if stageType == 2 then
        self._proxy:SetNpcAnimationLayer(self._uuid,1)
        if self:IsHeavyEnergyReady() then
            self._proxy:SetSkillGroup(self._uuid,1,7008021)
        else
            self._proxy:SetSkillGroup(self._uuid,1,700802)
        end
        self._proxy:SetSkillGroup(self._uuid,14,700861)
        self._proxy:SetSkillGroup(self._uuid,15,700871)
    elseif stageType == 1 then
        self._proxy:SetNpcAnimationLayer(self._uuid,0)
        if self:IsHeavyEnergyReady() then
            self._proxy:SetSkillGroup(self._uuid,1,7008011)
        else
            self._proxy:SetSkillGroup(self._uuid,1,700801)
        end
        self._proxy:SetSkillGroup(self._uuid,14,700831)
        if self._proxy:GetChargeSkillBallCount(self._uuid,1,2) >= 8 then
            self._proxy:SetSkillGroup(self._uuid,15,700842)
        else
            self._proxy:SetSkillGroup(self._uuid,15,700841)
        end
    end
end

---@param launcher number
---@param eventName string
function XCharR3cibeizhe:HandleHaru2SuperQteEvent(launcher, eventName, skillActionId)
    if launcher ~= self._uuid then
        return
    end

    if eventName == SUPER_QTE_EVENT_PREPARE then
        self:TrySetSuperQteState(EHaru2SuperQteState.Prepare)
        self._haru2SuperQteTriggered = true
    elseif self._haru2SuperQteTriggered and eventName == SUPER_QTE_EVENT_ACTIVATE then
        self:TrySetSuperQteState(EHaru2SuperQteState.Activate)
    elseif self._haru2SuperQteTriggered and eventName == SUPER_QTE_EVENT_COUNT_DOWN then
        self:TrySetSuperQteState(EHaru2SuperQteState.CountDown)
        self._haru2SuperQteTriggered = false
    end
end


function XCharR3cibeizhe:RefreshHeavyAttackCondition()
    self._canUseHeavyAtk = self:IsHeavyEnergyReady()
    --self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, 70080003, self._canUseHeavyAtk) --同步重击可释放标记到黑板(已弃用）
end

---@param skillId number
---@return boolean
function XCharR3cibeizhe:IsHeavySkill(skillId)
    return (skillId == STAGE1_HEAVY_ATTACK_SKILL) or (skillId == STAGE2_HEAVY_ATTACK_SKILL)
end

---@return boolean
function XCharR3cibeizhe:IsHeavyEnergyReady()
    -- 当前重击能量达到属性表配置上限时，视为可释放重击
    if self._curStage == 2 then
        local curValue = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR_2) or 0
        --print(self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR_2))
        return curValue >= self:GetHeavyEnergyMax()
    else
        local curValue = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0
        --print(self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR))
        return curValue >= self:GetHeavyEnergyMax()
    end
end

---@return number
function XCharR3cibeizhe:GetHeavyEnergyMax()
    if self._curStage == 2 then
        local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, HEAVY_ENERGY_ATTR_2)
        --print(self._proxy:GetNpcAttribMaxValue(self._uuid, HEAVY_ENERGY_ATTR_2))
        if maxValue == nil or maxValue <= 0 then
            return HEAVY_ENERGY_DEFAULT_MAX_2
        else return maxValue
        end
    else
        local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, HEAVY_ENERGY_ATTR)
        --print(self._proxy:GetNpcAttribMaxValue(self._uuid, HEAVY_ENERGY_ATTR))
        if maxValue == nil or maxValue <= 0 then
            return HEAVY_ENERGY_DEFAULT_MAX
        else return maxValue
        end
    end
end

---@param state number
---@return boolean
function XCharR3cibeizhe:TrySetSuperQteState(state)
    local success = self._proxy:Haru2SetSuperQteState(self._uuid, state)
    if not success then
        self._proxy:Haru2SetSuperQteState(self._uuid, EHaru2SuperQteState.End)
    end
    return success
end

---@desc 自动加球
function XCharR3cibeizhe:AutoAddBall()
    if not self._proxy:CheckBuffByKind(self._uuid,7008007) then
        return
    end
    local curFightTime = self._proxy:GetFightTime()
    --print(string.format("CurrentFightTime=%.2f", curFightTime))
    local addBallInterval = curFightTime - self._addBallTimer
    if addBallInterval >= CHECK_ADD_BALL_AUTO_INTERVAL then
        --print(string.format("AddInterval=%.2f", addBallInterval))
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008802,1,0,1)
        self._addBallTimer = curFightTime
        --print(string.format("AddBallTimer=%.2f", self._addBallTimer))
    end
end

function XCharR3cibeizhe:TryAddBallByNormalAtkHitResult()
    ---普攻回球开关
    if not self._proxy:CheckBuffByKind(self._uuid,7008006) then
        return
    end
    ---check周期控制
    local curFightTime = self._proxy:GetFightTime()
    local addBallInterval = curFightTime - self._addBallByNormalHitResultTimer
    if addBallInterval >= CHECK_ADD_BALL_NORMAL_ATTACK_HIT_MARK_INTERVAL then
        if self._normalAtkHitResultCheckAddBall.isActive then
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008803,1,0,1)
            ---重置命中记录
            self._normalAtkHitResultCheckAddBall.isActive = false
        end
        self._addBallByNormalHitResultTimer = curFightTime
    end
end

---@desc 普攻命中时，记录此次命中用于update里检测加球
function XCharR3cibeizhe:TrySetNormalAtkHitResult(skillId, magicTags)
    ---check普攻伤害Tag
    if not GameplayTag.CSMatchAnyTag(magicTags, { EGameplayTag.Magic_DamageV3_DamageType_NormalAttack }) then
        return
    end
    ---同一技能动作内只改变一次命中记录
    if self._normalAtkHitResultCheckAddBall.skillId == skillId then
        return
    end
    self._normalAtkHitResultCheckAddBall.skillId = skillId
    local curHitTime = self._proxy:GetFightTime()
    if curHitTime - self._normalAtkHitResultCheckAddBall.hitTime <= 1.5 then
        self._normalAtkHitResultCheckAddBall.isActive = true
    end
    self._normalAtkHitResultCheckAddBall.hitTime = curHitTime
end

---@desc 普攻每段首次命中加能量
---@param magicId number @ 伤害 magicId
function XCharR3cibeizhe:TryAddEnergyByNormalAtkFirstHit(magicId, MagicTags)
    ---检测是否为普攻伤害
    if not GameplayTag.CSMatchAnyTag(MagicTags, {EGameplayTag.Magic_DamageV3_DamageType_NormalAttack}) then
        return
    end

    ---忽略与当前动作不匹配的magicId
    local skillId = self:GetNormalAtkSkillIdByMagicId(magicId)
    if not self._proxy:CheckNpcCurrentAction(self._uuid,skillId) then
        return
    end
    ---同一伤害magic仅记录一次
    if self._normalAtkFirstHitEnergyRecord == magicId then
        return
    end
    self._normalAtkFirstHitEnergyRecord = magicId

    --- 检查普攻伤害magic
    local addMeleeHitEnergy = self._addMeleeHitEnergy[magicId]
    local addPtEnergyMeleeHit = self._addPtEnergyMeleeHit[magicId]
    if not addMeleeHitEnergy and not addPtEnergyMeleeHit then
        return
    end

    --- 重击、必杀等能量
    if addMeleeHitEnergy then
        addMeleeHitEnergy()
    end

    --- Pt 能量
    if addPtEnergyMeleeHit then
        addPtEnergyMeleeHit()
    end
end

function XCharR3cibeizhe:GetNormalAtkMagicIdBySkillId(skillId)
    for _, i in ipairs(self._checkSkillAndMagicRelationMap) do
        if i.skillId == skillId then
            return i.magicId
        end
    end
    return nil
end

function XCharR3cibeizhe:GetNormalAtkSkillIdByMagicId(magicId)
    for _, i in ipairs(self._checkSkillAndMagicRelationMap) do
        if i.magicId == magicId then
            return i.skillId
        end
    end
    return nil
end

---@desc 技能消球逻辑
---@param skillId int
function XCharR3cibeizhe:CheckSkillIdAndReduceBall(skillId)
    if table.contains(self._cleanRedBall3SkillList,skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008804,1,0,1)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008806,1,0,1) --消耗红球回蓝球
    elseif table.contains(self._cleanBlueBall3SkillList,skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008812,1,0,1)
    elseif table.contains(self._cleanBlueBall2SkillList,skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008815,1,0,1)
    elseif table.contains(self._cleanRedBall1SkillList,skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008805,1,0,1)
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008807,1,0,1) --消耗红球回蓝球
    elseif table.contains(self._cleanBlueBall1SkillList,skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008811,1,0,1)
    elseif skillId == 7008043 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008813,1,0,1)
    elseif skillId == 7008048 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008814,1,0,1) --蓝八消
    end
end

---@desc 检查可触发特殊派生的技能 将目标技能组替换为带提示的技能组
---@param skillId int
function XCharR3cibeizhe:CheckSkillIdAndChangeSkillGroup(skillId)
    ---触发可派生消球连段2的技能时，修改技能1的技能组为连段2
    if skillId == 7008031 or skillId == 7008033 or skillId == 7008133 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008071)
    elseif skillId == 7008061 or skillId == 7008063 or skillId == 7008163 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008072)
    elseif skillId == 7008024 or skillId == 7008025 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008072)
    end

    ---成功释放消球连段2移除连段2技能组
    if table.contains(self._cleanBallEndSkillList, skillId) then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008074)
    end
end

---后台投影追击
function XCharR3cibeizhe:TryActiveShadowChaseAttack(targetNpcUUID, inNpcUUID)
    ---合法性校验
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if not self._proxy:CheckNpc(targetNpcUUID) or not self._proxy:CheckNpc(inNpcUUID) then
        return
    end
    ---投影追击是否启动
    if not self._proxy:CheckBuffByKind(self._uuid,7008019) then
        return
    end
    ---获取影分身传送位置和面向
    local targetPos = self._proxy:GetNpcPosition(targetNpcUUID)
    local randomAngle = self._proxy:RandomFloat(3.0,6,0)
    local teleportLocation = self._proxy:GetNpcOffsetPosition(inNpcUUID, targetPos, {x=0, y=randomAngle, z=0}, 5.2)
    local teleportRotation = {x=0, y=Utils.GetWorldYawOffsetPosToPos(teleportLocation,targetPos), z=0}
    ---传送影分身释放技能
    self._proxy:SetNpcPosAndRot(self._shadowObj,teleportLocation,teleportRotation,true)
    self._proxy:SetNpcAnimationLayer(self._shadowObj,0)
    self._proxy:ApplyMagic(self._uuid,self._shadowObj, 7008017)
    self._proxy:CastAction(self._shadowObj,7008116)
    ---影分身释放技能时，本体发射子弹并添加magic
    --self._proxy:ApplyMagic(self._uuid, inNpcUUID, 7008266) --修改战斗相机 先屏蔽 等那哥俩qte镜头都搞完
    self._proxy:AddTimerTask(0.25,function()
        self._proxy:LaunchMissile(self._uuid,targetNpcUUID,700811601,700811601)
    end) --特效子弹
    self._proxy:AddTimerTask(0.8,function()
        self._proxy:LaunchMissile(self._uuid,targetNpcUUID,700811602,700811602)
        self:ShadowChaseAddEnergy()
    end) --伤害子弹和回能量
end

---投影追击时给自身加战斗资源
function XCharR3cibeizhe:ShadowChaseAddEnergy()
    if self._curStage > 1 then
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008618,13,0,1)
    else
        self._proxy:ApplyMagic(self._uuid,self._uuid,7008617,10,0,1)
    end
end

---@desc C#数组转lua表
function XCharR3cibeizhe:CsReadOnlyListToLuaTable(csList)
    local luaTbl = {}
    -- 空数组处理
    if csList == nil or csList.Count <= 0 then
        return luaTbl
    end
    -- C#下标0开始遍历
    for i = 0, csList.Count - 1 do
        table.insert(luaTbl, csList[i])
    end
    return luaTbl
end

function XCharR3cibeizhe:HandleHaru2SeverDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid then
        return false
    end
    if Type ~= 1 then
        return false
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009044) --额外无敌1.5s
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009045) --闪避特效
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009046) --场景压暗
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009219) --闪避停顿
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009252) --镜头旋转
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7008708) --PT能量
    ---闪避成功加标记buff 用于开启白嫖红三消
    if not self._proxy:CheckBuffByKind(self._uuid,7008093) then
        if self._curStage <= 1 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008094)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008095)
        end
    end

    local heightDiff = 0
    local distance = 0
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(AttackerUUID)
    heightDiff = targetPos.y - selfPos.y
    distance = self._proxy:GetNpcDistance(self._uuid, AttackerUUID, true)

    if math.abs(heightDiff) <= 2 and distance <= 10 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009254, 0, 0, 0) --远距离镜头偏移
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009253, 0, 0, 0) --闪避FOV拉大
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009254, 0, 0, 0) --远距离镜头偏移
    end
    self._proxy:ApplyMagic(self._uuid, AttackerUUID, 7009219, 0, 0, 0)

    return true
end

---@desc 蓝球数量变化时，检查蓝球数量
function XCharR3cibeizhe:OnBlueBallCountChanged()
    local blueBallCount = self._proxy:GetChargeSkillBallCount(self._uuid,1,2)
    if self._curStage > 1 then
        return
    end
    if blueBallCount >= 8 then
        self._proxy:SetSkillGroup(self._uuid,15,700842)
    else
        self._proxy:SetSkillGroup(self._uuid,15,700841)
    end
end

function XCharR3cibeizhe:RecordPtFieldMissileID(missileTempId,missileUUID)
    if missileTempId ~= 700810108 and missileTempId ~= 700810120 then
        return
    end

    if missileTempId == 700810108 then
        self._ptFieldMissileUUID01 = missileUUID
    elseif missileTempId == 700810120 then
        self._ptFieldMissileUUID02 = missileUUID
    end
end

function XCharR3cibeizhe:RemovePtFieldMissileByRecord(missileRecord)
    if missileRecord == 0 then
        return
    end
    self._proxy:DestroyMissileByUUID(missileRecord)
end

---@desc 初始化技能or技能magic映射表
function XCharR3cibeizhe:InitSkillControllerTable()
    ---技能或重击释放加能量
    self._addSkillEnergy = {
        [7008031] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 1, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 8, 0, 1)
        end,
        [7008033] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 2, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 9, 0, 1)
        end,
        [7008032] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 3, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 10, 0, 1)
        end,
        [7008034] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 4, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 11, 0, 1)
        end,
        [7008041] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 5, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 12, 0, 1)
        end,
        [7008043] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 6, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 13, 0, 1)
        end,
        [7008048] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 7, 0, 1)
        end,
        [7008018] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008619, 1, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 8, 0, 1)
        end,
        [7008006] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008617, 9, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 14, 0, 1)
        end,
        [7008007] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 12, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 10, 0, 1)
        end,
        [7008061] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 3, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 3, 0, 1)
        end,
        [7008062] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 4, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 4, 0, 1)
        end,
        [7008063] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 1, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 1, 0, 1)
        end,
        [7008064] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 2, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 2, 0, 1)
        end,
        [7008071] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 5, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 5, 0, 1)
        end,
        [7008072] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 6, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 6, 0, 1)
        end,
        [7008073] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 7, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 7, 0, 1)
        end,
        [7008074] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 8, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 8, 0, 1)
        end,
        [7008075] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008615, 9, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 9, 0, 1)
        end,
        [7008026] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 10, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008620, 1, 0, 1)
        end,
        [7008051] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008621, 1, 0, 1)
        end,
        [7008081] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008622, 1, 0, 1)
        end, --必杀技消耗必杀能量
        [7008082] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008622, 1, 0, 1)
        end, --主控时释放超必杀消耗必杀能量
        [7008104] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008623, 1, 0, 1)
        end,
        [7008105] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008623, 2, 0, 1)
        end,
        [7008106] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008623, 3, 0, 1)
        end,
        [7008107] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008623, 4, 0, 1)
        end,
        [7008102] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008623, 5, 0, 1)
        end,
    }
    ---合击QTE入场特殊加球
    self._addSkillBallBySwitchIn = {
        [7008006] = function()
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008808,1,0,1)
        end,
        [7008007] = function()
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008809,1,0,1)
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008810,1,0,1)
        end,
    }
    ---释放白嫖三消时 视为红三消，加蓝球
    self._addSkillBallByFreeCleanBallSkill = {
        [7008133] = function()
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008806,1,0,1)
        end,
        [7008163] = function()
            self._proxy:ApplyMagic(self._uuid,self._uuid,7008806,1,0,1)
        end,
    }
    ---普攻每段首次命中加能量 检查伤害magic
    self._addMeleeHitEnergy = {
        [7008511] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 1, 0, 1)
        end,
        [7008512] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 2, 0, 1)
        end,
        [7008513] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 3, 0, 1)
        end,
        [7008514] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 4, 0, 1)
        end,
        [7008515] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 5, 0, 1)
        end,
        [7008516] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 6, 0, 1)
        end,
        [7008517] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008614, 7, 0, 1)
        end,
        [7008518] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008616, 1, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 11, 0, 1)
        end,
        [7008519] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008616, 2, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 11, 0, 1)
        end,
        [7008520] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008616, 3, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 11, 0, 1)
        end,
        [7008521] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008616, 4, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 11, 0, 1)
        end,
        [7008522] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008616, 5, 0, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008618, 11, 0, 1)
        end,
    }
    ---添加pt能量
    self._addPtEnergySkill = {
        ---一阶消球
        [7008031] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 1, 0, 1)
        end,
        [7008032] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 3, 0, 1)
        end,
        [7008033] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 2, 0, 1)
        end,
        [7008034] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 4, 0, 1)
        end,
        [7008041] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 5, 0, 1)
        end,
        [7008043] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008703, 6, 0, 1)
        end,
        ---二阶消球
        [7008061] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 1, 0, 1)
        end,
        [7008063] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 2, 0, 1)
        end,
        [7008062] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 3, 0, 1)
        end,
        [7008064] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 4, 0, 1)
        end,
        [7008071] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 5, 0, 1)
        end,
        [7008072] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 6, 0, 1)
        end,
        [7008073] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 7, 0, 1)
        end,
        [7008074] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 8, 0, 1)
        end,
        [7008075] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008704, 9, 0, 1)
        end,
        ---重击
        [7008018] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008705, 1, 0, 1)
        end,
        [7008026] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008705, 2, 0, 1)
        end,
        [7008048] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008705, 1, 0, 1)
        end,
        ---变身
        [7008051] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008706, 1, 0, 1)
        end,
        ---必杀
        [7008081] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008706, 2, 0, 1)
        end,
        ---换人技PT能量
        [7008006] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008707, 1, 0, 1)
        end,
        [7008007] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008707, 2, 0, 1)
        end,
        [7008005] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008707, 3, 0, 1)
        end,
        [7008002] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008707, 4, 0, 1)
        end,
    }
    ---普攻命中加pt能量
    self._addPtEnergyMeleeHit = {
        ---一阶普攻
        [7008511] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 1, 0, 1)
        end,
        [7008512] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 2, 0, 1)
        end,
        [7008513] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 3, 0, 1)
        end,
        [7008514] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 4, 0, 1)
        end,
        [7008515] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 5, 0, 1)
        end,
        [7008516] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 6, 0, 1)
        end,
        [7008517] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008701, 7, 0, 1)
        end,
        ---二阶普攻
        [7008518] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008702, 1, 0, 1)
        end,
        [7008519] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008702, 2, 0, 1)
        end,
        [7008520] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008702, 3, 0, 1)
        end,
        [7008521] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008702, 4, 0, 1)
        end,
        [7008522] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008702, 5, 0, 1)
        end,
    }
    ---添加pt评分
    self._addPtLevelValueSkill = {
        ---二阶重击
        [7008026] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008711, 6, 0, 1)
        end,
        ------超Combo
        [7008104] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008711, 1, 0, 1)
        end,
        [7008105] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008711, 2, 0, 1)
        end,
        [7008106] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008711, 3, 0, 1)
        end,
        [7008107] = function()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008711, 4, 0, 1)
        end,
    }
    ---红3消技能列表
    self._cleanRedBall3SkillList = {
        7008033,7008034,7008063,7008064
    }
    ---蓝3消技能列表
    self._cleanBlueBall3SkillList = {
        7008041,7008075
    }
    ---蓝3消技能列表
    self._cleanBlueBall2SkillList = {
        7008074
    }
    ---红1消技能列表
    self._cleanRedBall1SkillList = {
        7008031,7008032,7008061,7008062
    }
    ---蓝1消技能列表
    self._cleanBlueBall1SkillList = {
        7008071,7008072,7008073,7008074,7008075
    }
    ---初始化消球连段1技能列表
    self._cleanBallStartSkillList = {
        7008031,7008061,7008033,7008063,7008024,7008025
    }
    ---初始化消球连段2技能列表
    self._cleanBallEndSkillList = {
        7008032,7008062,7008034,7008064
    }
    ---初始化依赖BaseLayer上动作的PT/破韧/合击技能列表
    self._switchSkillActionNeedAnimFromLayerId0 = {
        7008101,7008006
    }
    ---初始化依赖Layer1上动作的合击技能列表
    self._switchSkillActionNeedAnimFromLayerId1 = {
        7008104,7008105,7008106,7008107,7008005
    }
    ---普攻加能量用 检测技能和普攻伤害id是否存在对应关系
    self._checkSkillAndMagicRelationMap = {
        {skillId = 7008011, magicId = 7008511},
        {skillId = 7008012, magicId = 7008512},
        {skillId = 7008013, magicId = 7008513},
        {skillId = 7008014, magicId = 7008514},
        {skillId = 7008015, magicId = 7008515},
        {skillId = 7008016, magicId = 7008516},
        {skillId = 7008017, magicId = 7008517},
        {skillId = 7008021, magicId = 7008518},
        {skillId = 7008022, magicId = 7008519},
        {skillId = 7008023, magicId = 7008520},
        {skillId = 7008024, magicId = 7008521},
        {skillId = 7008025, magicId = 7008522},
    }
end

return XCharR3cibeizhe
