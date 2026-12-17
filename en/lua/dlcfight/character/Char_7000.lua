--v26
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XCharSir : XHaru2CharBase
---@field _bulletType number
---@field _aimShootReloadTime number
---@field _aimExitPending boolean 开镜标记移除后等待下一逻辑帧完整退镜
---@field _gunSnipeAimResumePending boolean 枪狙杀正常结束后等待下一逻辑帧重新开镜
---@field _knifeExecutionScript XSkillExecutionStart|false 当前普通刀处决表现的正式技能实例
---@field _knifeExecutionCastId integer 当前普通刀处决表现的正式技能批次，0表示未接管
---@field _blockEnergyDecsRate number
---@field _blockEnergyDecsMax number
---@field _blockEnergyDecsMin number
---@field _blockDmgRate number
---@field _break boolean
---@field _aimWeakpointNpcUUID number|boolean false
---@field _aimWeakpointBoneName string|boolean false
---@field _aimWeakpointTargetUID number|boolean false
---@field _aimRecoilTarget UnityEngine.Transform|boolean false
---@field _aimRecoilBasePos UnityEngine.Vector3|boolean false
---@field _aimRecoilStartTime number|boolean false
---@field _aimRecoilAngle number|boolean false
---@field _actionlessCommanderPTStart table|boolean false
---@field _utSkill3EnergyMagicId number
---@field _utSkill3EnergyStartNpcTime1 number|boolean false
---@field _utSkill3EnergySettledCount1 number
---@field _utSkill3EnergyStartNpcTime2 number|boolean false
---@field _utSkill3EnergySettledCount2 number
---@field _utSkill3EnergyStartNpcTime3 number|boolean false
---@field _utSkill3EnergySettledCount3 number
---@field _gunFlash523 XBuffScript7100523|boolean 枪一闪主Buff实例
---@field _gunFlash523BuffUUID number 枪一闪主Buff运行编号
---@field _aimShotSwayRemain number
---@field _aimShotSwayDelayRemain number 开枪震屏启动前的剩余时间
---@field _aimShotSwayActive boolean 本角色启动的开枪震屏需要在退出时清理
local XCharSir = XDlcScriptManager.RegCharScript(7000, "XChar7000", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcDamage = EWorldEvent.NpcDamage
local NpcCalcDamageAfter = EWorldEvent.NpcCalcDamageAfter
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local CommanderShootingAimTargetEnter = EWorldEvent.CommanderShootingAimTargetEnter
local CommanderShootingAimTargetExit = EWorldEvent.CommanderShootingAimTargetExit
local NpcDodge = EWorldEvent.NpcDodge
local PtRateLevelChanged = EWorldEvent.PtRateLevelChanged
local PowerTimeStateChanged = EWorldEvent.PowerTimeStateChanged
local Haru2AimBulletClick = EWorldEvent.Haru2AimBulletClick
local MissileHit = EWorldEvent.MissileHit
local MissileHitPart = EWorldEvent.MissileHitPart
local max = math.max
local min = math.min
local floor = math.floor
local sqrt = math.sqrt
local ipairs = ipairs
local sort = table.sort
local atan = math.atan
local pi = math.pi
local IsClient = XMain.IsClient
local deg = math.deg
local tan = math.tan
local rad = math.rad
local tostring = tostring
local tonumber = tonumber
local Error = XLog.Error
local IsDebug = XMain.IsDebug
local UObjIsNil = XTool.UObjIsNil
local Find = IsClient and CS.UnityEngine.GameObject.Find or false
local ForbidSkill = ENpcFlag.ForbidSkill
local Throw = ENpcFlag.Throw
local NpcPart = CS.StatusSyncFight.EUnifiedTargetType.NpcPart
local pcall = pcall
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local CustomEnergyGroup2 = ENpcAttrib.CustomEnergyGroup2
local CustomEnergyGroup3 = ENpcAttrib.CustomEnergyGroup3
local CustomEnergyGroup4 = ENpcAttrib.CustomEnergyGroup4
local Haru2Control = EFightUiType.Haru2Control
local Ball2 = ENpcOperationKey.Ball2
local LevelPresent = EScriptType.LevelPresent
local Prepare = EHaru2PTState.Prepare
local PreActivate = EHaru2PTState.PreActivate
local SuperCombo = EHaru2PTState.SuperCombo
local _aimEnterEuler = { x = 0, y = 0, z = 0 }

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
--释放技能判断用
local AIM_SHOT_SWAY_HANDLE = 70004001
local AIM_SHOT_SWAY_CONFIG = 700001
local AIM_SHOT_SWAY_DELAY = 0.06
local AIM_SHOT_SWAY_BLEND_IN = 0.02
local AIM_SHOT_SWAY_HOLD_TIME = 0.035
local AIM_SHOT_SWAY_BLEND_OUT = 0.12

-- 枚举UT动作
local UT_MODE = {
    [7000103] = true,
    [7000104] = true,
    [7000105] = true,
}
-- 枚举举枪动作
local SHOOT_MODE = {
    [7000011] = true,
    [7000015] = true,
    [7000021] = true,
    [7000027] = true,
    [7000033] = true,
}
-- 枚举精确举枪动作
local AIM_SHOOT_MODE = {
    [7000040] = true,
    [7000050] = true,
    [7000053] = true,
    [7000056] = true,
    [7000059] = true,
}
-- 枚举防御动作
local DEFEND_MODE = {
    [7000064] = true,
    [7000068] = true,
    [7000071] = true,
}
-- 枚举防御成功动作
local DEFEND_MODE_2 = {
    [7000065] = true,
    [7000066] = true,
    [7000073] = true,
    [7000074] = true,
    [7000075] = true,
    [7000096] = true,
}
-- 7000103 固定结算与跳转截止时间。
local UT_SKILL_3_TRANSITION_TIME1 = 2
local UT_SKILL_3_TRANSITION_TIME2 = 2.5
local UT_SKILL_3_TRANSITION_TIME3 = 2.33
local UT_SKILL_3_ENERGY_INTERVAL = 0.03
local UT_SKILL_3_ENERGY_TIME_EPSILON = 0.000001

local RedBallCameraBool1 = 0
local RedBallCameraBool2 = 0

local BULLET_TYPES = {
    700001002, --默认
    700001003, --Ω强化
    700001004, --信标强化
    700001005, --Ω强化冲击
    700001007, --信标强化冲击
}
local BULLET_ITEM_IDS = {
    0,        --默认
    36000100, --Ω强化
    36000101, --信标强化
    36000102, --Ω强化冲击
    36000103, --信标强化冲击
}
local EXACTLY_DEFEND_BUFF_IDS = {
    7000006, --0.4
    7000204, --0.3
    7000205, --0.2
    7000205, --0.2
}

-- 对应技能 7000115；受击、空中允许启动，死亡/禁技能/非主控/非准备阶段拒绝。
-- Skill_7000115.lua 只负责技能系统入口和自身输出收尾；本区负责判断、状态与 Magic。
-- CustomParamList 的每个非空项填一个 Magic ID，统一以等级 1 对释放者自身施加。
-- 原功能 Magic 可填 7000092、7000096；额外特效暂留空，之后在 Magic/Buff 表维护表现。
local ACTIONLESS_COMMANDER_PT_SKILL_ID = 7000115
local AIM_BULLET_ITEMS = { 36000100, 36000101, 36000102 }
local BLOCK_AFFIX_VALUES = { { 0.10, 100 }, { 0.12, 120 }, { 0.08, 80 } }
local TELEPORT_TRIGGER_RANGE = 2  -- 超过此距离就瞬移。
local TELEPORT_TO_ENEMY_RANGE = 2 -- 落点与敌人保持距离，避免重叠。
local TELEPORT_MAX_HEIGHT_DIFF = 2 -- 敌人脚下地面与角色当前位置允许的最大高差。
local TELEPORT_GROUND_RAY_DISTANCE = 100

local _ExecutionTarget

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
---@type fun(a: table, b: table): boolean
local CompareEnemyDistance
---@type number|nil
local _dashState = 0
local _UTState = 0
---@type number|nil
local _currentSkillId
---@type boolean|nil
local _isInSkill
---@type number|nil, number|nil
local _targetId1, _targetId2
---@type number|nil
local _utTimeStamp1 = 0    --开始蓄力的时间戳
---@type number|nil
local _getEnergyTimes = 0  --已经充能的次数
---@type number|nil
local _getEnergyTimes2 = 0 --当前需要充能的次数
---@type boolean|nil, number|nil
local _isDashHold, _dashHoldTime
local _isUTHold, _UTHoldTime
local _enemiesInRange = {}
local _recoilPosition = { x = 0, y = 0, z = 0 }
local _yellowLightTarget = 0

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XCharSir:Ctor()
    self._knifeExecutionScript = false
    self._knifeExecutionCastId = 0
    self._aimExitPending = false
    self._gunSnipeAimResumePending = false
    self._gunFlash523 = false
    self._gunFlash523BuffUUID = 0
    self._aimShotSwayRemain = 0
    self._aimShotSwayDelayRemain = 0
    self._aimShotSwayActive = false
end

---@field _aimReloadFadeAt number 换弹动画开始淡出的NPC时间，0表示无请求
---@param isGainControl boolean
function XCharSir:ScriptInit(isGainControl)
    local knifeExecution = self._knifeExecutionScript
    if knifeExecution then
        knifeExecution:FinishExecution(false)
    end
    Base.ScriptInit(self, isGainControl)
    self:StopAimShotSway()
    self._aimExitPending = false
    self._gunSnipeAimResumePending = false
    self:ResetAimRecoil()
    --修改
    if not isGainControl then
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, CustomEnergyGroup1, 900000, 0)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, CustomEnergyGroup2, 30, 0)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, CustomEnergyGroup3, 20, 0)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, CustomEnergyGroup4, 7, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000036, 1, 0, 0) --每秒回复红球能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000094, 7, 0, 0) --开局满普通子弹
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000014, 2, 0, 0) --开局满蓝球
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000207, 1, 0, 0) --指挥官自带禁用pt功能的buff，解锁pt以后会由系统侧删除这个buff
        -- 7100546caoyang:初始化时给指挥官施加一级击杀回UT能量词缀
        --self._proxy:ApplyMagic(self._uuid, self._uuid, 7100546, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000218, 1, 0, 0) --免疫通用精确闪避停顿
        if IsDebug then
            Debug("指挥官初始化：施加词缀", self._uuid, "效果", 7100546, "等级", 1)
        end
    end
    self._utSkill3EnergyStartNpcTime1 = false
    self._utSkill3EnergyStartNpcTime2 = false
    self._utSkill3EnergyStartNpcTime3 = false
    self._utSkill3EnergySettledCount1 = 0
    self._utSkill3EnergySettledCount2 = 0
    self._utSkill3EnergySettledCount3 = 0
    self._utSkill3EnergyMagicId = 0

    self._bulletType = 1
    self._aimShootReloadTime = 3
    self._aimReloadFadeAt = 0
    self._blockEnergyDecsRate = 200
    self._blockEnergyDecsMax = 400
    self._blockEnergyDecsMin = 10
    self._blockDmgRate = 0.2
    self._proxy:SetNpcOperationUiState(Haru2Control, 16, self._uuid, 3)
    self._proxy:SetNpcButtonOpEnabled(16, self._uuid, false)
    self._proxy:SetNpcOperationUiState(Haru2Control, 4, self._uuid, 3)
    self._proxy:SetNpcButtonOpEnabled(4, self._uuid, false)
    --self._proxy:ShowMainLineBulletIcon(self._uuid, true)
    self._break = false
    self._exactlyDefendPenalty = 1
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
-- 新增：子弹与NPC碰撞事件
---@param launcherUUID number
---@param targetUUID number
---@param missileId number
---@param partConfigId number
---@param partId number
---@param partTags userdata
---@param boneName string
function XCharSir:OnMissileHitPart(launcherUUID, targetUUID, missileId, partConfigId, partId, partTags, boneName)
    Base.OnMissileHitPart(self, launcherUUID, targetUUID, missileId, partConfigId, partId, partTags, boneName)

    -- 新增：只处理自身发射的子弹
    if launcherUUID ~= self._uuid then
        return
    end
    if missileId == 700001002 then
        if IsDebug then
            Debug("基础")
        end
        if boneName ~= nil and self:ContainsGameplayTag(partTags, 4209) then
            if IsDebug then
                Debug("打到了弱点")
            end
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100131, 0, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100130, 0, 0, 0)
        end
    end
    if missileId == 700001003 then
        if IsDebug then
            Debug("Ω强化")
        end
        if boneName ~= nil and self:ContainsGameplayTag(partTags, 4209) then
            if IsDebug then
                Debug("打到了弱点")
            end
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100133, 0, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100132, 0, 0, 0)
        end
    end
    if missileId == 700001004 then
        if IsDebug then
            Debug("信标强化")
        end
        if boneName ~= nil and self:ContainsGameplayTag(partTags, 4209) then
            if IsDebug then
                Debug("打到了弱点")
            end
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100135, 0, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100134, 0, 0, 0)
        end
    end
    if missileId == 700001005 then
        if IsDebug then
            Debug("Ω强化冲击")
        end
        if boneName ~= nil and self:ContainsGameplayTag(partTags, 4209) then
            if IsDebug then
                Debug("打到了弱点")
            end
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100140, 0, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100139, 0, 0, 0)
        end
        --self._proxy:ApplyMagic(self._uuid, targetUUID, 7000216, 0, 0, 0) --眩晕3秒
    end
    if missileId == 700001007 then
        if IsDebug then
            Debug("信标强化冲击")
        end
        if boneName ~= nil and self:ContainsGameplayTag(partTags, 4209) then
            if IsDebug then
                Debug("打到了弱点")
            end
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100143, 0, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, targetUUID, 7100142, 0, 0, 0)
        end
    end
end

-- 弱点进入瞄准
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param boneName string
---@param lockTargetUID number
function XCharSir:OnCommanderShootingAimTargetEnter(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    Base.OnCommanderShootingAimTargetEnter(self, npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)

    self._aimWeakpointNpcUUID = npcUUID
    self._aimWeakpointBoneName = boneName
    self._aimWeakpointTargetUID = lockTargetUID

    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009470, 0, 0, 0)
    -- 在这里加入瞄准弱点后的逻辑
end

-- 弱点退出瞄准
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param boneName string
---@param lockTargetUID number
function XCharSir:OnCommanderShootingAimTargetExit(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    Base.OnCommanderShootingAimTargetExit(self, npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)

    if self._aimWeakpointNpcUUID == npcUUID and self._aimWeakpointBoneName == boneName and self._aimWeakpointTargetUID == lockTargetUID then
        self._aimWeakpointNpcUUID = false
        self._aimWeakpointBoneName = false
        self._aimWeakpointTargetUID = false
    end
    self._proxy:RemoveBuff(self._uuid, 7009470)

    -- 在这里加入离开弱点后的逻辑
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharSir:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    -- 其他动作接管后，旧枪狙杀的返回请求不能再抢回瞄准。
    self._gunSnipeAimResumePending = false
    if skillId == 7000041 and self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        -- 狙杀期间只关闭瞄准表现，保留开镜标记供正常退出时恢复；不重置技能镜头。
        self:StopAimShotSway()
        self:ResetAimRecoil()
        self._proxy:RemoveBuff(self._uuid, 7009471)
        self._proxy:RemoveBuff(self._uuid, 7009470)

        if self._proxy:GetLocalPlayerNpcId() == self._uuid then
            self._proxy:DeactivateCommanderShootingCamera()
            self._proxy:SetMainLineAimState(false)
        end
    end
    if skillId == 7000008 then
        self._proxy:RemoveBuff(self._uuid, 7000209) --移除红球连招buff
    end

    if skillId == 7000061 then
        _yellowLightTarget = 0
        self._proxy:RemoveBuff(self._uuid, 7000213)
    end

    --空中压制斩关闭重力
    if skillId == 7000081 or skillId == 7000082 or skillId == 7000094 then
        self._proxy:SetNpcGravity(self._uuid, 0, 0)
    end

    -- if skillId == 7000039 then
    --     self._proxy:ActivateCommanderShootingCamera(10000020, 20, self._uuid)
    --     if self._proxy:ActivateCommanderShootingCamera(10000020, 20, self._uuid) then
    --         self._proxy:SetNpcIKToCommanderShootingCameraTarget(
    --             self._uuid, "Sirikgroup1", 1, true)
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, 7009471, 0, 0, 0)
    --     end
    -- end

    if skillId == 7000039 then
        if self._proxy:GetLocalPlayerNpcId() ~= self._uuid
            or self._isInCombat == false then
            return
        end

        local fight = CS.StatusSyncFight.XFightClient.FightInstance
        local player = fight.CurrentNpc
        local action = player.SkillActionComponent:GetSkillAction(7000039)
        local camera = fight.CameraManager.UnityCameraTransform

        if targetId > 0 and action.TargetActor ~= nil then
            -- 使用本次技能选中的敌人，相机参考点用于瞄准敌人上半身
            local targetPos = action.TargetActor:GetCameraReference(false).position
            local anchorPos = player:GetCameraReference(false).position

            -- 对应当前 ThirdPersonAim 参数：右肩偏移 0.5，高度偏移 0.25
            local dx = targetPos.x - anchorPos.x
            local dy = targetPos.y - anchorPos.y - 0.25
            local dz = targetPos.z - anchorPos.z
            local horizontalDistance = math.sqrt(dx * dx + dz * dz)

            if horizontalDistance > 0.5 then
                -- 补偿右肩机位，避免只朝向敌人后准星仍偏在旁边
                local yaw = math.atan(dx, dz) - math.asin(0.5 / horizontalDistance)
                local forwardDistance = dx * math.sin(yaw) + dz * math.cos(yaw)
                local pitch = math.atan(dy, forwardDistance) * 180 / math.pi

                -- 必须与 ThirdPersonAim 的俯仰范围一致
                pitch = math.max(-20, math.min(18.2, pitch))

                _aimEnterEuler.x = -pitch
                _aimEnterEuler.y = yaw * 180 / math.pi
                _aimEnterEuler.z = 0

                -- 开镜接口会从实际输出相机读取初始朝向
                camera.eulerAngles = _aimEnterEuler
            end
        end

        if self._proxy:ActivateCommanderShootingCamera(10000020, 20, self._uuid) then
            self._proxy:SetNpcIKToCommanderShootingCameraTarget(self._uuid, "Sirikgroup1", 1, true)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009471, 0, 0, 0)
        end
    end


    if skillId == 7000040 then
        self._proxy:SetNpcIKToCommanderShootingCameraTarget(self._uuid, "Sirikgroup1", 1, true)
    end

    --蓄力攻击开始时，删除蓄力攻击命中标记
    if skillId == 7000102 then
        self._proxy:RemoveBuff(self._uuid, 7000051)
    end
    if skillId == 7000103 and self._proxy:CheckBuffByKind(self._uuid, 7000018) then
        self._utSkill3EnergyMagicId = 7000015
        self._utSkill3EnergyStartNpcTime1 = self._proxy:GetNpcTime(self._uuid)
        self._utSkill3EnergySettledCount1 = 0
    end
    if skillId == 7000104 and self._proxy:CheckBuffByKind(self._uuid, 7000019) then
        self._utSkill3EnergyMagicId = 7000016
        self._utSkill3EnergyStartNpcTime2 = self._proxy:GetNpcTime(self._uuid)
        self._utSkill3EnergySettledCount2 = 0
    end
    if skillId == 7000105 and self._proxy:CheckBuffByKind(self._uuid, 7000020) then
        self._utSkill3EnergyMagicId = 7000017
        self._utSkill3EnergyStartNpcTime3 = self._proxy:GetNpcTime(self._uuid)
        self._utSkill3EnergySettledCount3 = 0
    end
    --if skillId == 7000101 or skillId == 7000104 or skillId == 7000105 then
    --_getEnergyTimes = 0                                             --发动技能的时候重置已经充能次数
    --_utTimeStamp1 = self._proxy:GetNpcTime(self._uuid)              --重置充能时间戳
    --end
    if skillId == 7000063 then                                          --如果是防御
        if self._proxy:CheckBuffByKind(self._uuid, 7000203) then        --如果在惩罚时间重新抬手防御
            self._exactlyDefendPenalty = self._exactlyDefendPenalty + 1 --增加惩罚
        else
            self._exactlyDefendPenalty = 1                              --重置惩罚
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000203)
        if self._exactlyDefendPenalty <= 4 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, EXACTLY_DEFEND_BUFF_IDS[self._exactlyDefendPenalty]) --根据等级加对应时长的精确防御buff，等级5以上不加
        else
            self._proxy:RemoveBuff(self._uuid, 7000006)                                                         --等级5以上移除精防buff
        end
    end
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharSir:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= 7000041 then
        return
    end
    -- 退出回调中不释放动作；枪一闪接招、受击等打断不登记返回。
    self._gunSnipeAimResumePending = not isAbort and self._proxy:CheckBuffByKind(self._uuid, 7000004)
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharSir:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    -- 普通刀变体由正式技能接段，不能借旧事件切回不带Skill归属的原动作。
    if launcher == self._uuid and self._knifeExecutionScript
        and (eventName == "Jump" or eventName == "AirAttackFall" or eventName == "AirAttackFall2" or eventName == "AirAttackFall3" or eventName == "BladeLightCreate") then
        return
    end

    -- UT 目标检测由帧事件触发，使用本次事件所属动作，不依赖 Update 缓存。
    if eventName == "UTCheckTarget" then
        --local allEnemiesAround = self:GetEnemiesInRange(10, _enemiesInRange)
        --local nearestEnemy = allEnemiesAround[1] and allEnemiesAround[1].Uuid

        local nearestEnemy = _targetId2 --已经优化为选择锁定的目标释放了

        if IsDebug then
            Debug("检查目标")
        end
        if nearestEnemy == 0 or nearestEnemy == nil then
            if IsDebug then
                Debug("无目标")
            end
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastAction(self._uuid, 7000106)
        else
            if IsDebug then
                Debug("有目标")
            end
            local distance = self._proxy:GetNpcDistance(self._uuid, nearestEnemy, true)
            local selfX, selfY, selfZ = self._proxy:GetNpcPositionOptimise(self._uuid)
            local enemyX, enemyY, enemyZ = self._proxy:GetNpcPositionOptimise(nearestEnemy)

            local dx = selfX - enemyX
            local dz = selfZ - enemyZ
            local len = sqrt(dx * dx + dz * dz)
            if len <= 0 then
                dx = 0
                dz = -1
                len = 1
            end

            local targetX = enemyX + dx / len * TELEPORT_TO_ENEMY_RANGE
            local targetZ = enemyZ + dz / len * TELEPORT_TO_ENEMY_RANGE


            if distance <= TELEPORT_TRIGGER_RANGE then
                if IsDebug then
                    Debug("无需移动")
                end
            else
                local groundFound, groundDistance = self._proxy:GetGroundDistOptimise(enemyX, enemyY, enemyZ, TELEPORT_GROUND_RAY_DISTANCE)
                local heightDiff = enemyY - groundDistance - selfY
                if groundFound and math.abs(heightDiff) <= TELEPORT_MAX_HEIGHT_DIFF then
                    self._proxy:MoveNpcOptimise(self._uuid, targetX - selfX, heightDiff, targetZ - selfZ)
                    if IsDebug then
                        Debug("向目标移动")
                    end
                end
            end
            self._proxy:SetNpcFaceToPositionOptimise(self._uuid, enemyX, enemyY, enemyZ)
        end
    end
    if eventName == "BladeLightCreate" then
        if self._proxy:CheckNpc(_ExecutionTarget) then
            local angle = self:GetSignedAngleToTarget(self._uuid, _ExecutionTarget)
            local relativeRotationY = -angle
            local _, playerRotationY = self._proxy:GetNpcRotationOptimise(self._uuid)
            local playerX, playerY, playerZ = self._proxy:GetNpcPositionOptimise(self._uuid)
            local yaw = math.rad(playerRotationY + relativeRotationY)

            local targetX = playerX + math.sin(yaw) * 20
            local targetZ = playerZ + math.cos(yaw) * 20

            local success, missileUUID = self._proxy:LaunchMissileFromNpcToPosOptimise(
                self._uuid, targetX, playerY, targetZ, 700008802, 700008802, 1)
        end
    end
    if eventName == "ResetDash" then
        _dashState = 0
    end
    if eventName == "ResetUT" then
        _UTState = 0
    end
    --空中压制斩接下落
    if eventName == "AirAttackFall" then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000107)
    end

    --空中红球接下落
    if eventName == "AirAttackFall2" then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000109)
    end
    --空中普攻接下落
    if eventName == "AirAttackFall3" then
        if IsDebug then
            Debug("下落")
        end
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000113)
    end
    if eventName == "AutoShoot" then
        if IsDebug then
            Debug("自动射击")
        end
        if _targetId1 ~= nil and _targetId1 ~= 0 and _targetId2 ~= nil and _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000011, _targetId2)
        else
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastAction(self._uuid, 7000011)
        end
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 50) > 0 then
            self:ShootOnce(_targetId1, _targetId2)
        else
            self:Reload(_targetId1, _targetId2)
        end
    end
    if eventName == "AimShootUI" then
        self._proxy:SetSkillGroup(self._uuid, 15, 700008)
        self._proxy:SetMainLineAimState(true)
        self._proxy:ShowMainLineAimBulletPanel(Ball2, AIM_BULLET_ITEMS, 1, true)
        self._proxy:SetMainLineAimFireKeyShow(Ball2, BULLET_ITEM_IDS[self._bulletType], 1)
        if IsDebug then
            Debug("UI展开")
        end
    end
    if eventName == "AimShoot" then
        if launcher ~= self._uuid
            or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
            or self._isInCombat == false
            or not self._proxy:CheckBuffByKind(self._uuid, 7000004) then
            return
        end

        if IsDebug then
            Debug("进入精准射击")
        end
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000040)
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 51) == 0 then --如果没有子弹会自动执行装弹
            self:AimReload()
        end
    end
    if eventName == "Defend" then
        if IsDebug then
            Debug("进入格挡")
        end

        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000064)
    end

    if eventName == "CheckDefend" then
        if self._proxy:IsKeyHold(2) then
            if IsDebug then
                Debug("继续防御")
            end
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastAction(self._uuid, 7000064) --继续格挡
        elseif _currentSkillId ~= 7000105 then      --如果不是在UT3就自动收招
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastAction(self._uuid, 7000076) --格挡收招
        end
    end

    if eventName == "CheckSuperDash" and _dashState == 0 and self._proxy:GetNpcAttribValueOptimise(self._uuid, 44) > 0 then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 7000079, 0.1, 0)
    end
    if eventName == "Jump" then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:CheckNpc(_yellowLightTarget) then
            self._proxy:CastActionToTarget(self._uuid, 7000135, _yellowLightTarget)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000045, 1, 0, 0)
            --self._proxy:LaunchMissile(self._uuid, self._uuid, 700007904, 700007904) --产生踩踏伤害
        end
    end
    if eventName == "AutoUT" and _UTState == 1 then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 48) >= 300000 then
            if _targetId1 ~= nil and _targetId1 ~= 0 and _targetId2 ~= nil and _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                self._proxy:CastActionToTarget(self._uuid, 7000102, _targetId2)
            else
                self._proxy:CastAction(self._uuid, 7000102)
            end
        else
            if _targetId1 ~= nil and _targetId1 ~= 0 and _targetId2 ~= nil and _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                self._proxy:CastActionToTarget(self._uuid, 7000116, _targetId2)
            else
                self._proxy:CastAction(self._uuid, 7000116)
            end
        end
    end

    if eventName == "UTKill" then --对全场敌人删除UT标记并且造成伤害
        if IsDebug then
            Debug("UTKill")
        end
        local allEnemies = self:GetEnemiesInRange(9999) --全体敌人存入列表
        for i = 1, #allEnemies do
            if IsDebug then
                Debug(allEnemies[i].Uuid)
            end
            if self._proxy:CheckBuffByKind(allEnemies[i].Uuid, 7100373) then                 --找到第一个有标记的敌人
                self._proxy:RemoveBuff(allEnemies[i].Uuid, 7100373)                          --删标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100421, 0, 0, 0)             --给自己加buff
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100413, 0, 0, 0) 
                self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100128, 0, 0, 0)     --给敌人伤害
                self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100411, 0, 0, 0) 
                self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100412, 0, 0, 0) 
                for j = 1, #allEnemies do
                    self._proxy:ApplyMagic(self._uuid, allEnemies[j].Uuid, 7100420, 0, 0, 0) --给所有敌人加
                    if self._proxy:CheckBuffByKind(allEnemies[j].Uuid, 7100373) then         --给其余有标记的敌人删标记并且伤害
                        self._proxy:RemoveBuff(allEnemies[j].Uuid, 7100373)
                        self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100128, 0, 0, 0)     --给敌人伤害
                        self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100411, 0, 0, 0) 
                        self._proxy:ApplyMagic(self._uuid, allEnemies[i].Uuid, 7100412, 0, 0, 0) 
                    end
                end
                break
            end
        end
    end

    --蓄力普攻命中后，在特定时间释放UT第一段
    if eventName == "CheckUT" and self._proxy:CheckBuffByKind(self._uuid, 7000051) then
        if IsDebug then
            Debug("检查UT能量是否够放")
        end
        local allEnemiesAround = self:GetEnemiesInRange(10, _enemiesInRange)
        local nearestEnemy = allEnemiesAround[1] and allEnemiesAround[1].Uuid

        if nearestEnemy ~= nil and self._proxy:CheckNpc(nearestEnemy) then
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000103, nearestEnemy)
        else
        end
    end
    if eventName == "ChargeStart" then
        _getEnergyTimes = 0                                --重置已经充能次数
        _utTimeStamp1 = self._proxy:GetNpcTime(self._uuid) --重置充能时间戳
    end
    --UT抬手动作一直长按进入循环蓄力
    if eventName == "UTCharge" then
        if IsDebug then
            Debug("进入UT蓄力循环")
        end
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000101)
    end
    -- CheckUT 帧事件已停用；保留旧处理作恢复参考，不能与 7000103 的固定结算会话并行执行。
end

---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
function XCharSir:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
                                   realDamage, isCritical)
    --0伤害不会触发这个事件
    if launcherId ~= self._uuid then
        return
    end
end

---@param launcherId number
---@param targetId number
---@param magicId number
function XCharSir:OnNpcBrokenAfter(launcherId, targetId, magicId)
    if 7100107 <= magicId and magicId <= 7100109 then --地面红球命中时
        if IsDebug then
            Debug("红球命中1")
        end
        if self._proxy:GetNpcInBrokenState(targetId) then                    -- 如果目标破韧
            self._proxy:ApplyMagic(self._uuid, targetId, 7000029, 1, 0, 0)   --添加可处决buff
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100203, 1, 0, 0) --给玩家添加处决buff
            if IsDebug then
                Debug("红球处决buff")
            end
        end
    end
    if (magicId == 7100111) and targetId == _targetId2 then --压制斩命中锁定目标时
        if IsDebug then
            Debug("压制斩命中")
        end
        if self._proxy:GetNpcInBrokenState(targetId) then -- 如果目标破韧
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000083, targetId)
        end
    end
    if (magicId == 7100112) and targetId == _targetId2 then --空中红球命中锁定目标时
        if IsDebug then
            Debug("空中红球命中")
        end
        if self._proxy:GetNpcInBrokenState(targetId) then -- 如果目标破韧
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000084, targetId)
        end
    end
    if 7100124 <= magicId and magicId <= 7100127 then --UT命中目标时
        if IsDebug then
            Debug("UT命中")
        end
        if self._proxy:GetNpcInBrokenState(targetId) then -- 如果目标破韧
            self._proxy:ApplyMagic(self._uuid, targetId, 7100373, 0, 0, 0)
        end
    end
end

---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
function XCharSir:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    local _isInSkill, _currentSkillId = self._proxy:TryGetCurrentAction(self._uuid)
    local found, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not found then
        return
    end

    local tags = self._proxy:GetMissileTemplateTags(missileId)
    if not tags then
        return
    end

    -- 遍历所有 Tag：C# 列表从 0 开始。
    if IsDebug then
        for i = 0, tags.Count - 1 do
            Debug("攻击盒 Tag:", tags[i])
        end
    end
    if targetNpcUUID ~= self._uuid then --如果受击者不是自己
        if missileId == 700007905 then  --如果被黄闪后期的范围子弹判定到
            if _currentSkillId == 7000124 and not self._proxy:CheckBuffByKind(self._uuid, 7000217) then
                return
            end
            if _targetId2 == _yellowLightTarget and self._proxy:CheckNpc(_targetId2) then
                if self._proxy:CheckBuffByKind(self._uuid, 7000213) then --如果应对了黄光
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastActionToTarget(self._uuid, 7000134, _targetId2)
                    --self._proxy:Jump(self._uuid, false)                                     --跳起，带伤害和眩晕
                    --self._proxy:ApplyMagic(self._uuid, self._uuid, 7000045, 1, 0, 0)
                    --self._proxy:LaunchMissile(self._uuid, self._uuid, 700007904, 700007904) --产生踩踏伤害
                    self._proxy:RemoveBuff(self._uuid, 7000213)
                    if IsDebug then
                        Debug("闪：黄光跳")
                    end
                end
            end
        end
        if missileId == 700007901 then --如果被普通长闪后期的范围子弹判定到
            if _currentSkillId == 7000124 and not self._proxy:CheckBuffByKind(self._uuid, 7000217) then
                return
            end
            if _targetId1 ~= nil and _targetId1 ~= 0 and _targetId2 ~= nil and _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                if self._proxy:CheckBuffByKind(self._uuid, 7000052) then --如果应对了非黄光
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastActionToTarget(self._uuid, 7000118, _targetId2)
                    if IsDebug then
                        Debug("闪：反击")
                    end
                else
                    self._proxy:AbortAction(self._uuid, true)
                    --self._proxy:Jump(self._uuid, false) --跳起，无伤害和眩晕
                    self._proxy:CastActionToTarget(self._uuid, 7000137, _targetId2)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000045, 1, 0, 0)
                    if IsDebug then
                        Debug("闪：普通跳")
                    end
                end
            end
        end
        if missileId == 700008801 or missileId == 700008901 or missileId == 700011901 or missileId == 700012001 then
            _ExecutionTarget = targetNpcUUID
        end
        if missileId == 700007904 and targetNpcUUID == _yellowLightTarget then           --如果被跳跃踩踏子弹判定到，且是黄光来源
            self._proxy:ApplyMagic(self._uuid, targetNpcUUID, 7100539)                   --将其眩晕
        end
    else                                                                                 --如果受击者是自己
        if
            self:ContainsGameplayTag(tags, EGameplayTag.Missile_Parry_Trigger_Interrupt) --被黄光击中
            and self._proxy:CheckBuffByKind(self._uuid, 7000007)                         --处于防御
            and not self._proxy:CheckBuffByKind(self._uuid, 7000006)                     --不处于精防
        then
            if IsDebug then
                Debug("黄光破防")
            end
            self._break = true --标记为破防
        end
    end
end

---@param eventArgs table
function XCharSir:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)
    --是自己受击
    local dmgAfterDefend = 0

    if eventArgs.Target == self._uuid then
        --是精确防御
        if self._proxy:CheckBuffByKind(self._uuid, 7000006) then
            if IsDebug then
                Debug("精确防御")
            end
            self._proxy:AddBuff(self._uuid, 7000011)
            self._proxy:RemoveBuff(self._uuid, 7000006) --移除精确防御buff
            self._proxy:RemoveBuff(self._uuid, 7000203) --移除惩罚buff
            self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, 0, 0, 0)
            self._proxy:AbortAction(self._uuid, true)
            local damageAngle = self:GetSignedAngleToTarget(self._uuid, eventArgs.Launcher)
            self:ExactlyDefend(damageAngle, eventArgs.Launcher)
            --画面表现
            if not self._proxy:CheckBuffByKind(self._uuid, 7000219) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100447, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100448, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100449, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, eventArgs.Launcher, 7100449, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100450, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000219, 1, 0, 0)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100451, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100452, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100453, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7100454, 1, 0, 0)
            end

            if IsDebug then
                Debug(damageAngle)
            end
            self._proxy:AddBuff(eventArgs.Launcher, 7000013)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000085, 1, 0, 0) --回复闪避能量
            --self._proxy:ApplyMagic(self._uuid, self._uuid, 7000090, 1, 0, 0) --扣减闪避能量冷却时间
            self._proxy:LaunchMissile(self._uuid, self._uuid, 700007301, 700007301, 0)
            --是普通防御
        elseif self._proxy:CheckBuffByKind(self._uuid, 7000007) then
            self._proxy:AbortAction(self._uuid, true)

            if eventArgs.PhysicalDamage > 0 then
                dmgAfterDefend = eventArgs.PhysicalDamage * self._blockDmgRate
            elseif eventArgs.ElementDamage > 0 then
                dmgAfterDefend = eventArgs.ElementDamage * self._blockDmgRate
            else
                dmgAfterDefend = 0
            end
            if IsDebug then
                Debug(dmgAfterDefend)
            end
            self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, eventArgs.PhysicalDamage * self._blockDmgRate,
                eventArgs.ElementDamage * self._blockDmgRate, eventArgs.FinalHackDamage)
            if IsDebug then
                Debug("防御减伤")
            end

            --计算该扣多少闪避能量逻辑
            local energy44BuffLevel = floor(dmgAfterDefend / self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 0) *
                self._blockEnergyDecsRate * self._blockEnergyDecsMax / 100)
            if IsDebug then
                Debug(dmgAfterDefend)
            end
            if IsDebug then
                Debug(energy44BuffLevel)
            end

            -- 扣减能量不得超过上限与下限
            if energy44BuffLevel >= self._blockEnergyDecsMax then
                energy44BuffLevel = self._blockEnergyDecsMax
            elseif energy44BuffLevel <= self._blockEnergyDecsMin then
                energy44BuffLevel = self._blockEnergyDecsMin
            end
            -- 如果该档次没在冷却，就扣减能量
            if energy44BuffLevel >= 0 and energy44BuffLevel <= self._blockEnergyDecsMax * 0.33 and not self._proxy:CheckBuffByKind(self._uuid, 7000090) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000089, energy44BuffLevel, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000090, 1, 0, 0) --扣减闪避能量冷却时间
            elseif energy44BuffLevel > self._blockEnergyDecsMax * 0.33 and energy44BuffLevel <= self._blockEnergyDecsMax * 0.66 and not self._proxy:CheckBuffByKind(self._uuid, 7000210) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000089, energy44BuffLevel, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000210, 1, 0, 0) --扣减闪避能量冷却时间
            elseif energy44BuffLevel > self._blockEnergyDecsMax * 0.66 and not self._proxy:CheckBuffByKind(self._uuid, 7000211) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000089, energy44BuffLevel, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7000211, 1, 0, 0) --扣减闪避能量冷却时间
            end


            if self._break or self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 44) == 0 then --被黄光破防or防御能量归零
                self._break = false                                                              --重置破防标记

                local damageAngle = self:GetSignedAngleToTarget(self._uuid, eventArgs.Launcher)

                if damageAngle > 0 and damageAngle >= 180 then
                    self._proxy:CastActionToTargetEx(self._uuid, 7000087, eventArgs.Launcher, 0.2, 0)
                    if IsDebug then
                        Debug("崩防1")
                    end
                else
                    self._proxy:CastActionToTargetEx(self._uuid, 7000086, eventArgs.Launcher, 0.1, 0)
                    if IsDebug then
                        Debug("崩防2")
                    end
                end
                if self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 44) == 0 then
                end
            else -- 防御能量还有剩
                if self._proxy:CheckBuffByKind(self._uuid, 7000008) then
                    self._proxy:CastActionToTargetEx(self._uuid, 7000065, eventArgs.Launcher, 0.3, 0)
                    if IsDebug then
                        Debug("格挡成功1")
                    end
                else
                    self._proxy:CastActionToTargetEx(self._uuid, 7000066, eventArgs.Launcher, 0.3, 0)
                    if IsDebug then
                        Debug("格挡成功2")
                    end
                end
                local rotation = self._proxy:GetNpcRotation(self._uuid)
                local yaw = math.rad(rotation.y)
                local _moveVector = { x = 0, y = 0, z = 0 }
                _moveVector.x = -math.sin(yaw)
                _moveVector.y = 0
                _moveVector.z = -math.cos(yaw)
                local distance = 1 --最大后退1米
                -- 根据档次缩减
                if energy44BuffLevel >= 0 and energy44BuffLevel <= self._blockEnergyDecsMax * 0.33 then
                    distance = 0.33
                elseif energy44BuffLevel > 0.33 and energy44BuffLevel <= self._blockEnergyDecsMax * 0.66 then
                    distance = 0.66
                end
                _moveVector.x = _moveVector.x * distance
                _moveVector.z = _moveVector.z * distance
                self._proxy:MoveNpc(self._uuid, _moveVector) --根据计算结果后退
            end
        else
            self._proxy:RemoveBuff(self._uuid, 7000203) --移除惩罚buff
        end
    end



    if (7100101 <= eventArgs.Id and eventArgs.Id <= 7100106) or eventArgs.Id == 7100122 or eventArgs.Id == 7100121 or eventArgs.Id == 7100123 then
        if not self._proxy:CheckBuffByKind(self._uuid, 7000034) then         -- 未在冷却时，普攻可以回复红球能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000035, 1, 0, 0) --回复5能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000034, 1, 0, 0) --冷却
        end
    end
    if 7100107 <= eventArgs.Id and eventArgs.Id <= 7100109 then --地面红球命中时
        if IsDebug then
            Debug("红球命中2")
        end
        if self._proxy:GetNpcInBrokenState(eventArgs.Target) then                  -- 如果目标破韧
            self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 7000029, 1, 0, 0) --添加可处决buff
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100203, 1, 0, 0)       --给玩家添加处决buff
            if IsDebug then
                Debug("红球处决buff")
            end
        end
    end

    if (eventArgs.Id == 7100111) and eventArgs.Target == _targetId2 then --压制斩命中锁定目标时
        if IsDebug then
            Debug("压制斩命中")
        end
        if self._proxy:GetNpcInBrokenState(eventArgs.Target) then -- 如果目标破韧
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000083, eventArgs.Target)
        end
    end
    if (eventArgs.Id == 7100112) and eventArgs.Target == _targetId2 then --空中红球命中锁定目标时
        if IsDebug then
            Debug("空中红球命中")
        end
        if self._proxy:GetNpcInBrokenState(eventArgs.Target) then -- 如果目标破韧
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionToTarget(self._uuid, 7000084, eventArgs.Target)
        end
    end
    if 7100124 <= eventArgs.Id and eventArgs.Id <= 7100127 then --UT命中目标时
        if IsDebug then
            Debug("UT命中")
        end
        if self._proxy:GetNpcInBrokenState(eventArgs.Target) then -- 如果目标破韧
            self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 7100373, 0, 0, 0)
        end
    end
    if IsDebug then
        Debug("回复PT")
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000095, 2, 0, 0)
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds userdata
---@param buffUUId number
function XCharSir:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if buffId == 7000054 and npcUUID == _targetId2 then --长闪范围判定成功
        self._proxy:AbortAction(self._uuid, true)

        --self._proxy:Jump(self._uuid, false)
        self._proxy:CastActionToTarget(self._uuid, 7000137, _targetId2)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000045, 1, 0, 0)
    end

    if buffId == 7000217 and _dashState == 0 then -- 精闪长闪按得够久提示标记
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7100455, 1, 0, 0)
    end


    if npcUUID == self._uuid and buffId == 7100531 then
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 7100531)
        -- 7100531caoyang：两个数依次是：承伤系数、格挡消耗率;直接换算一下，改原来的值
        --格挡期间减伤80%，并消耗闪避值。对应 self._blockDmgRate=0.2
        --格挡减伤消耗闪避值算法：单次最高消耗400点，（减伤后的伤害/血量上限）*格挡消耗率200%*单次最高消耗400，最少消耗10点。计算生效间隔0.5秒。
        --对应 self._blockEnergyDecsRate=200
        local values = BLOCK_AFFIX_VALUES
        local config = exists and values[level]
        if config then
            self._blockDmgRate = config[1]
            self._blockEnergyDecsRate = config[2]
            if IsDebug then
                Debug("7100531caoyang格挡词缀生效", self._uuid, "Buff", 7100531, "等级", level, "承伤系数", config[1], "消耗率",
                    config[2])
            end
        end
    end
    if npcUUID ~= self._uuid then
        return
    end
    -- 下面逻辑只对目标为自己的buff生效
    -- 收到精闪黄光通知
    if buffId == 7000213 then
        if _currentSkillId == 7000061 and _dashState == 0 then --在普通闪避
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000052, 1, 0, 0)
            self._proxy:CastAction(self._uuid, 7000124)                      --按住闪避没松手，进入有长闪逻辑的精确闪避

            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000085, 1, 0, 0) --回复闪避能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000095, 4, 0, 0) --回复PT
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000099, 1, 0, 0) --回复10红球能量

            _yellowLightTarget = casterNpcUUID                               -- 保存黄光来源
        end
    end

    if buffId == 7000070 then --UT药水小
        if not (UT_MODE[_currentSkillId] and _isInSkill) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000022, 2, 0, 0)
        end
    end
    if buffId == 7000072 then --UT药水大
        if not (UT_MODE[_currentSkillId] and _isInSkill) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000022, 3, 0, 0)
        end
    end
    if buffId == 7000077 then --子弹：默认
        if AIM_SHOOT_MODE[_currentSkillId] then
            self._bulletType = 1
            self:AimReload()
        end
    end
    if buffId == 7000078 then --子弹：Ω强化
        if AIM_SHOOT_MODE[_currentSkillId] then
            self._bulletType = 2
            self:AimReload()
        end
    end
    if buffId == 7000079 then --子弹：信标强化
        if AIM_SHOOT_MODE[_currentSkillId] then
            self._bulletType = 3
            self:AimReload()
        end
    end
    if buffId == 7000080 then --子弹：Ω强化冲击
        if AIM_SHOOT_MODE[_currentSkillId] then
            self._bulletType = 4
            self:AimReload()
        end
    end
    if buffId == 7000081 then --子弹：信标强化冲击
        if AIM_SHOOT_MODE[_currentSkillId] then
            self._bulletType = 5
            self:AimReload()
        end
    end
end

---@param outNpcUUID number
---@param inNpcUUID number
---@param keyId number
---@param switchContext table|nil
function XCharSir:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)
    if outNpcUUID == self._uuid then
        -- 换人完成时当前角色已更新，用切入角色确认本次是否为本地换人。
        local isLocalSwitchOut = inNpcUUID == self._proxy:GetLocalPlayerNpcId()
        if IsDebug then
            Debug("指挥官换人退出精准射击", outNpcUUID, inNpcUUID)
        end
        self:ExitAimShootingMode(isLocalSwitchOut)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds userdata
---@param buffUUId number
function XCharSir:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == 7000004 then
        self._gunSnipeAimResumePending = false
        self:ResetAimRecoil()
        self._proxy:RemoveBuff(self._uuid, 8025285)
        local hasNpc, npc = self._proxy.Level:TryGetActor(self._uuid)
        if hasNpc then
            npc.TimeComponent:RemoveScale(CS.StatusSyncFight.ETimeScaleChangeReason.FrameHitch, true)
        end
        -- 移除 Buff 的回调只登记退出，下一逻辑帧再处理镜头、UI 和动作。
        self._aimExitPending = true
    end
    --UT补扣能量
    if buffId == 7000018 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000015, 2, 0, 0)
    end
    if buffId == 7000019 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000016, 2, 0, 0)
    end
    if buffId == 7000020 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000017, 2, 0, 0)
    end
end

---@param sourceUUID number
---@param attackerUUID number
---@param dodgeType number
---@param missileTemplateId number
function XCharSir:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)

    if sourceUUID ~= self._uuid then
        return
    end

    -- 现有脚本里通常用 Type == 1 表示完美/极限闪避窗口
    if dodgeType ~= 1 then
        return
    end

    --精确闪避

    local _isInSkill, _currentSkillId = self._proxy:TryGetCurrentAction(self._uuid)
    if IsDebug then
        Debug("闪：精确闪避", _currentSkillId)
    end
    if _currentSkillId == 7000061 then --前闪的时候触发精闪
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000052, 1, 0, 0)
        if _dashState == 0 then
            self._proxy:CastActionEx(self._uuid, 7000124,0.1,0) --按住闪避没松手，进入有长闪逻辑的精确闪避
        else
            self._proxy:CastAction(self._uuid, 7000117,0.1,0) --有松手，进入普通的精确闪避
        end


        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000085, 1, 0, 0) --回复闪避能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000095, 4, 0, 0) --回复PT
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000099, 1, 0, 0) --回复10红球能量
    end
    if _currentSkillId == 7000079 then                                   --长闪的时候触发精闪
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000052, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000085, 1, 0, 0) --回复闪避能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000095, 4, 0, 0) --回复PT
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000099, 1, 0, 0) --回复10红球能量
    end
    -- 画面表现相关
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100443, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100444, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100445, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100446, 1, 0, 0)
end

--PT状态变化事件
---@param playerUUID number
---@param prevState number
---@param nextState number
function XCharSir:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
    Base.OnPowerTimeStateChanged(self, playerUUID, prevState, nextState)
    if nextState == EHaru2PTState.End then
        local start = self._actionlessCommanderPTStart
        if start and start.PT.Actor and start.PT.Actor.UUID == playerUUID then
            self._actionlessCommanderPTStart = false -- 只由本队 PT 结束事件失效本次标记。
        end
        self._proxy:RemoveBuff(self._uuid, 7000092)  --移除PT标记
        self._proxy:RemoveBuff(self._uuid, 7000096)  --移除PT增伤
        self._proxy:RemoveBuff(self._uuid, 7000215)  --移除PT击破
        self._proxy:RemoveBuff(self._uuid, 7100214)  --移除PT特效
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XCharSir:Update(dt)
    Base.Update(self, dt)

    if self._aimReloadFadeAt > 0 and self._proxy:GetNpcTime(self._uuid) >= self._aimReloadFadeAt then
        self:FadeOutAimReload()
    end

    local knifeExecution = self._knifeExecutionScript
    if knifeExecution then
        knifeExecution:UpdateExecution(dt)
    end
    if self._aimShotSwayRemain > 0 and dt > 0 then
        self._aimShotSwayRemain = self._aimShotSwayRemain - dt
        if self._aimShotSwayRemain <= 0 then
            self._aimShotSwayRemain = 0
            self._proxy:StopCameraViewSway(AIM_SHOT_SWAY_HANDLE, AIM_SHOT_SWAY_BLEND_OUT)
        end
    end
    if dt > 0 then
        self:UpdateAimExitRequest()
        self:UpdateGunSnipeAimResume()
        if self._aimShotSwayDelayRemain > 0 then
            self._aimShotSwayDelayRemain = self._aimShotSwayDelayRemain - dt
            if self._aimShotSwayDelayRemain <= 0 then
                self._aimShotSwayDelayRemain = 0
                if self._proxy:PlayCameraViewSway(AIM_SHOT_SWAY_HANDLE, AIM_SHOT_SWAY_CONFIG, AIM_SHOT_SWAY_BLEND_IN, false) then
                    self._aimShotSwayActive = true
                    self._aimShotSwayRemain = AIM_SHOT_SWAY_HOLD_TIME
                else
                    Error("指挥官开枪震屏启动失败，CameraViewSway配置ID:700001")
                end
            end
        end
    end
    _isInSkill, _currentSkillId = self._proxy:TryGetCurrentAction(self._uuid)
    _isInSkill = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    _targetId1, _targetId2 = self._proxy:GetLockTarget()
    self:UpdateAimRecoil()
    if not _isInSkill then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000049, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000087, 0, 0, 0)
    end
    _isDashHold, _dashHoldTime = self._proxy:IsKeyHold(2)
    _isUTHold, _UTHoldTime = self._proxy:IsKeyHold(1)
    local currentNpcTime = self._proxy:GetNpcTime(self._uuid)
    local UT_NOW = self._proxy:GetNpcAttribValueOptimise(self._uuid, 48)
    if (_currentSkillId == 7000100 or _currentSkillId == 7000101) and self._proxy:CheckBuffByKind(self._uuid, 7000021) then
        if UT_NOW >= 300000 and UT_NOW < 600000 and not self._proxy:CheckBuffByKind(self._uuid, 7100701) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100701, 0, 0, 0) --闪光
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100739, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100740, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100741, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100742, 0, 0, 0)
        elseif UT_NOW >= 600000 and UT_NOW < 900000 and not self._proxy:CheckBuffByKind(self._uuid, 7100210) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100210, 0, 0, 0) --闪光
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100743, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100744, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100745, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100746, 0, 0, 0)
        elseif UT_NOW == 900000 and not self._proxy:CheckBuffByKind(self._uuid, 7100211) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100211, 0, 0, 0) --闪光
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100747, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100748, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100749, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100750, 0, 0, 0)
        end
    elseif self._proxy:CheckBuffByKind(self._uuid, 7100701) then
        self._proxy:RemoveBuff(self._uuid, 7100701)
        self._proxy:RemoveBuff(self._uuid, 7100739) --镜头
    end

    local selfX, selfY, selfZ = self._proxy:GetNpcPositionOptimise(self._uuid) --自己的空间坐标
    local _, targetY
    if self._proxy:CheckNpc(_targetId2) then
        _, targetY = self._proxy:GetNpcPositionOptimise(_targetId2)                          --敌人的空间坐标
    end
    local _success, selfHeight = self._proxy:GetGroundDistOptimise(selfX, selfY, selfZ, 100) -- 自己的离地高度

    if not self._knifeExecutionScript and (not _isInSkill
            or not (_currentSkillId == 7000081 or _currentSkillId == 7000082 or _currentSkillId == 7000107 or _currentSkillId == 7000108 or _currentSkillId == 7000109
                or _currentSkillId == 7000110 or _currentSkillId == 7000083 or _currentSkillId == 7000084 or _currentSkillId == 7000113 or _currentSkillId == 7000114)) then
        if self._proxy:CheckBuffByKind(self._uuid, 7100700) then
            self._proxy:RemoveBuff(self._uuid, 7100700) --移除空中武器拖尾
        end
    end
    if self._proxy:CheckBuffByKind(self._uuid, 7000209) then
        self._proxy:SetSkillGroup(self._uuid, 14, 700024)
    elseif self._proxy:CheckBuffByKind(self._uuid, 7000208) then
        self._proxy:SetSkillGroup(self._uuid, 14, 700022)
    else
        self._proxy:SetSkillGroup(self._uuid, 14, 700002)
    end

    if not self._knifeExecutionScript and _isInSkill and (_currentSkillId == 7000081 or _currentSkillId == 7000082 or _currentSkillId == 7000107 or _currentSkillId == 7000109) then --如果处于红球与压制斩
        if self._proxy:CheckNpc(_targetId2) and selfY - targetY >= 1 and RedBallCameraBool1 == 0 then                                                                                -- 高于敌人1米，且没加过1类镜头
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100705, 1)                                                                                                               --各种镜头buff
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100706, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100707, 1)
            RedBallCameraBool1 = 1                                                                       --锁
        elseif self._proxy:CheckNpc(_targetId2) and selfY - targetY < 1 and RedBallCameraBool1 == 1 then --未高于敌人1米，且加过1类镜头
            self._proxy:RemoveBuff(self._uuid, 7100705)                                                  --移除1类镜头buff
            self._proxy:RemoveBuff(self._uuid, 7100706)
            self._proxy:RemoveBuff(self._uuid, 7100707)
        end
    end
    if not self._knifeExecutionScript and _isInSkill and (_currentSkillId == 7000081 or _currentSkillId == 7000082 or _currentSkillId == 7000107 or _currentSkillId == 7000109)
        and RedBallCameraBool2 == 0 then                                          --如果处于红球与压制斩，且没加过2类镜头
        if _success and selfHeight <= 1 and self._proxy:CheckNpc(_targetId2) then --自己小于1米
            self._proxy:RemoveBuff(self._uuid, 7100705)                           --移除1类镜头buff
            self._proxy:RemoveBuff(self._uuid, 7100706)
            self._proxy:RemoveBuff(self._uuid, 7100707)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100708, 1) --各种镜头buff
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100709, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7100710, 1)
            RedBallCameraBool1 = 1 --锁
            RedBallCameraBool2 = 1 --锁
        end
    end
    if not self._knifeExecutionScript and (not _isInSkill or not (_currentSkillId == 7000081 or _currentSkillId == 7000082 or _currentSkillId == 7000107 or _currentSkillId == 7000109)) then --如果不在红球与压制斩
        RedBallCameraBool1 = 0                                                                                                                                                                --解锁
        RedBallCameraBool2 = 0                                                                                                                                                                --解锁
    end



    if not (self._knifeExecutionScript and self:IsKnifeExecutionPresentationAirAction(_currentSkillId))
        and (not _isInSkill or not (_currentSkillId == 7000081 or _currentSkillId == 7000082 or _currentSkillId == 7000094)) then
        self._proxy:SetNpcGravity(self._uuid, -50, -15)
    end

    if not self._knifeExecutionScript and self._proxy:CheckNpcOnAir(self._uuid) then
        if not self._proxy:CheckBuffByKind(self._uuid, 7000027) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000027, 1, 0, 0)
            self._proxy:SetSkillGroup(self._uuid, 1, 700005)
        end
    elseif not self._knifeExecutionScript then
        if self._proxy:CheckBuffByKind(self._uuid, 7000027) then
            self._proxy:RemoveBuff(self._uuid, 7000027)
            self._proxy:RemoveBuff(self._uuid, 7000045)
            self._proxy:SetSkillGroup(self._uuid, 1, 700001)
        end
    end

    if not self._knifeExecutionScript and _currentSkillId == 7000107 and not self._proxy:CheckNpcOnAir(self._uuid) then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 7000108, 0.03, 0)
        self._proxy:RemoveBuff(self._uuid, 7100705)
        self._proxy:RemoveBuff(self._uuid, 7100706)
        self._proxy:RemoveBuff(self._uuid, 7100707)
        if IsDebug then
            Debug("压制斩落地")
        end
    end

    if not self._knifeExecutionScript and _currentSkillId == 7000109 and not self._proxy:CheckNpcOnAir(self._uuid) then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 7000110, 0.03, 0)
        self._proxy:RemoveBuff(self._uuid, 7100705)
        self._proxy:RemoveBuff(self._uuid, 7100706)
        self._proxy:RemoveBuff(self._uuid, 7100707)
    end

    if not self._knifeExecutionScript and _currentSkillId == 7000113 and not self._proxy:CheckNpcOnAir(self._uuid) then
        if IsDebug then
            Debug("空中普攻落地")
        end
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 7000114, 0, 0)
    end
    if (_currentSkillId == 7000100 or _currentSkillId == 7000101) and self._proxy:GetNpcAttribValue(self._uuid, 48) >= 900000 then
        if not self._proxy:CheckBuffByKind(self._uuid, 7000206) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000206, 1, 0, 0)
        end
    end

    if _currentSkillId == 7000103 then
        -- 仅在 7000103 成功启动回调建立过本次会话后结算，禁止拿上一次动作遗留的时间戳补扣。
        if self._utSkill3EnergyStartNpcTime1 then
            local elapsedTime = max(0, currentNpcTime - self._utSkill3EnergyStartNpcTime1)
            local cappedElapsedTime = min(elapsedTime, UT_SKILL_3_TRANSITION_TIME1)
            local targetCount = floor((cappedElapsedTime + UT_SKILL_3_ENERGY_TIME_EPSILON) / UT_SKILL_3_ENERGY_INTERVAL)
            local pendingCount = targetCount - self._utSkill3EnergySettledCount1
            if pendingCount > 0 then
                -- 本段 Magic 在动作启动时固定；Buff 即使随后切换，也不改变已开始的 7000103 的扣能规则。
                if self._utSkill3EnergyMagicId ~= 0 then
                    -- ApplyMagic 第四个参数是 level，不是次数；按原逻辑逐次以 level 1 施加本帧补齐的 tick。
                    for i = 1, pendingCount do
                        self._proxy:ApplyMagic(self._uuid, self._uuid, self._utSkill3EnergyMagicId, 1, 0, 0)
                    end
                end
                self._utSkill3EnergySettledCount1 = targetCount
            end
        end
    elseif _currentSkillId == 7000104 then
        if self._utSkill3EnergyStartNpcTime2 then
            local elapsedTime = max(0, currentNpcTime - self._utSkill3EnergyStartNpcTime2)
            local cappedElapsedTime = min(elapsedTime, UT_SKILL_3_TRANSITION_TIME2)
            local targetCount = floor((cappedElapsedTime + UT_SKILL_3_ENERGY_TIME_EPSILON) / UT_SKILL_3_ENERGY_INTERVAL)
            local pendingCount = targetCount - self._utSkill3EnergySettledCount2
            if pendingCount > 0 then
                -- 本段 Magic 在动作启动时固定；Buff 即使随后切换，也不改变已开始的 7000103 的扣能规则。
                if self._utSkill3EnergyMagicId ~= 0 then
                    -- ApplyMagic 第四个参数是 level，不是次数；按原逻辑逐次以 level 1 施加本帧补齐的 tick。
                    for i = 1, pendingCount do
                        self._proxy:ApplyMagic(self._uuid, self._uuid, self._utSkill3EnergyMagicId, 1, 0, 0)
                    end
                end
                self._utSkill3EnergySettledCount2 = targetCount
            end
        end
    elseif _currentSkillId == 7000105 then
        if self._utSkill3EnergyStartNpcTime3 then
            local elapsedTime = max(0, currentNpcTime - self._utSkill3EnergyStartNpcTime3)
            local cappedElapsedTime = min(elapsedTime, UT_SKILL_3_TRANSITION_TIME3)
            local targetCount = floor((cappedElapsedTime + UT_SKILL_3_ENERGY_TIME_EPSILON) / UT_SKILL_3_ENERGY_INTERVAL)
            local pendingCount = targetCount - self._utSkill3EnergySettledCount3
            if pendingCount > 0 then
                -- 本段 Magic 在动作启动时固定；Buff 即使随后切换，也不改变已开始的 7000103 的扣能规则。
                if self._utSkill3EnergyMagicId ~= 0 then
                    -- ApplyMagic 第四个参数是 level，不是次数；按原逻辑逐次以 level 1 施加本帧补齐的 tick。
                    for i = 1, pendingCount do
                        self._proxy:ApplyMagic(self._uuid, self._uuid, self._utSkill3EnergyMagicId, 1, 0, 0)
                    end
                end
                self._utSkill3EnergySettledCount3 = targetCount
            end
        end
    else
        -- 离开 7000103 后清除本次会话，下一次必须等待新的动作成功启动回调。
        self._utSkill3EnergyStartNpcTime1 = false
        self._utSkill3EnergySettledCount1 = 0
        self._utSkill3EnergyMagicId = 0
        self._utSkill3EnergyStartNpcTime2 = false
        self._utSkill3EnergySettledCount2 = 0

        self._utSkill3EnergyStartNpcTime3 = false
        self._utSkill3EnergySettledCount3 = 0
    end
    local allEnemiesAround = self:GetEnemiesInRange(10, _enemiesInRange)
    local nearestEnemy = allEnemiesAround[1] and allEnemiesAround[1].Uuid

    if nearestEnemy ~= nil and self._proxy:GetNpcDistance(self._uuid, nearestEnemy, true) <= 2 then
        if not self._proxy:CheckBuffByKind(self._uuid, 7000032) then
            if IsDebug then
                Debug("靠近")
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000032, 1, 0, 0)
        end
    else
        self._proxy:RemoveBuff(self._uuid, 7000032)
    end

    --if _currentSkillId == 7000101 or _currentSkillId == 7000104 or _currentSkillId == 7000105 then

    if _currentSkillId == 7000101 or _currentSkillId == 7000100 or _currentSkillId == 7000123 then
        local currentUTTime = self._proxy:GetNpcTime(self._uuid)

        currentUTTime = currentUTTime - _utTimeStamp1
        _getEnergyTimes2 = floor((currentUTTime + 0.000001) / 0.03) --计算目前应该加几次能量；容忍 1.74/0.03 的浮点误差。
    end

    if _currentSkillId ~= 7000103 and _getEnergyTimes2 - _getEnergyTimes >= 1 then                               --如果和已经加的次数存在差值
        for i = 1, (_getEnergyTimes2 - _getEnergyTimes) do                                                       --补足差值部分
            if self._proxy:CheckBuffByKind(self._uuid, 7000021) then
                if nearestEnemy ~= nil and self._proxy:GetNpcDistance(self._uuid, nearestEnemy, true) <= 10 then --附近有目标
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000022, 1, 0, 0)
                    if IsDebug then
                        Debug("加一次能量")
                    end
                end
            end
        end
        _getEnergyTimes = _getEnergyTimes2 --更新已经充能的次数
    end

    -- CheckUT 帧事件已停用；以 7000103 成功启动时记录的自身运行时间达到固定截止点后请求跳转。
    if _currentSkillId == 7000103 and self._utSkill3EnergyStartNpcTime1 and currentNpcTime - self._utSkill3EnergyStartNpcTime1 >= UT_SKILL_3_TRANSITION_TIME1 then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 48) >= 300000 then
            self._proxy:CastAction(self._uuid, 7000104)
            if IsDebug then
                Debug("跳转2")
            end
        else
            self._proxy:CastAction(self._uuid, 7000106)
        end
    elseif _currentSkillId == 7000104 and self._utSkill3EnergyStartNpcTime2 and currentNpcTime - self._utSkill3EnergyStartNpcTime2 >= UT_SKILL_3_TRANSITION_TIME2 then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 48) >= 300000 then
            self._proxy:CastAction(self._uuid, 7000105)
            if IsDebug then
                Debug("跳转3")
            end
        else
            self._proxy:CastAction(self._uuid, 7000106)
        end
    end

    ----移除UT蓄力霸体保底
    if not (_currentSkillId == 7000100 or _currentSkillId == 7000101) then
        self._proxy:RemoveBuff(self._uuid, 7000206)
    end

    if UT_MODE[_currentSkillId] and self._proxy:IsKeyDown(2) then --如果在UT中而且还按下闪避
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000007)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000008)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000010)
        if self._proxy:CheckBuffByKind(self._uuid, 7000203) then        --如果在惩罚时间重新抬手防御
            self._exactlyDefendPenalty = self._exactlyDefendPenalty + 1 --增加惩罚
        else
            self._exactlyDefendPenalty = 1                              --重置惩罚
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000203)
        if self._exactlyDefendPenalty <= 4 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, EXACTLY_DEFEND_BUFF_IDS[self._exactlyDefendPenalty]) --根据等级加对应时长的精确防御buff,等级5以上不加
        else
            self._proxy:RemoveBuff(self._uuid, 7000006)                                                         --等级5以上移除精防buff
        end
    end

    if UT_MODE[_currentSkillId] and self._proxy:IsKeyUp(2) then --如果在UT中而且还松开闪避
        self._proxy:RemoveBuff(self._uuid, 7000007)
        self._proxy:RemoveBuff(self._uuid, 7000008)
        self._proxy:RemoveBuff(self._uuid, 7000010)
    end


    --蓄力循环动作中，松手释放第一段攻击
    if _currentSkillId == 7000101 then
        if not self._proxy:IsKeyHold(1) then
            if IsDebug then
                Debug("utattack")
            end
            self._proxy:AbortAction(self._uuid, true)

            if self._proxy:GetNpcAttribValueOptimise(self._uuid, 48) >= 300000 then
                if _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                    self._proxy:CastActionToTarget(self._uuid, 7000102, _targetId2)
                else
                    self._proxy:CastAction(self._uuid, 7000102)
                end
            else
                if _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                    self._proxy:CastActionToTarget(self._uuid, 7000116, _targetId2)
                else
                    self._proxy:CastAction(self._uuid, 7000116)
                end
            end
        end
    end

    --如果是闪避
    if _currentSkillId == 7000061 or _currentSkillId == 7000079 or _currentSkillId == 7000124 then
        if not _isDashHold then --如果松手
            _dashState = 1
        end
    end
    --如果是闪避
    if _currentSkillId == 7000100 then
        if not _isUTHold then --如果松手
            _UTState = 1
        end
    end
    --如果是长闪
    if _currentSkillId == 7000079 or _currentSkillId == 7000124 then
        -- 松手的时候附近有目标就突刺
        if self._proxy:IsKeyUp(2) then
            -- 如果是精闪而且在0.2秒内松手，无事发生
            if _currentSkillId == 7000124 and not self._proxy:CheckBuffByKind(self._uuid, 7000217) then
                return
            end
            if _targetId1 ~= nil and _targetId1 ~= 0 and _targetId2 ~= nil and _targetId2 ~= 0 and self._proxy:CheckNpc(_targetId2) then
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToTarget(self._uuid, 7000077, _targetId2)
                if IsDebug then
                    Debug("突刺")
                end
            end
        end
    end

    --离开移动射击状态则移除装填buff

    if not SHOOT_MODE[_currentSkillId] then
        self._proxy:RemoveBuff(self._uuid, 7000002)
        self._proxy:RemoveBuff(self._uuid, 7000003)
        self._proxy:RemoveBuff(self._uuid, 7000024)
    end

    -- 枪狙杀保留开镜标记，但不进入瞄准射击的按键分支；其他动作仍完整退镜。
    if (not (AIM_SHOOT_MODE[_currentSkillId] or _currentSkillId == 7000039 or _currentSkillId == 7000041 or self._gunSnipeAimResumePending) or self._isInCombat == false)
        and self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        self:ExitAimShootingMode()
        if IsDebug then
            Debug("UI关闭2")
        end
    end

    if not (DEFEND_MODE[_currentSkillId] or DEFEND_MODE_2[_currentSkillId] or _currentSkillId == 7000063 or _currentSkillId == 7000042 or UT_MODE[_currentSkillId]) and self._proxy:CheckBuffByKind(self._uuid, 7000007) then
        if IsDebug then
            Debug("移除防御buff")
        end
        self._proxy:RemoveBuff(self._uuid, 7000006)
        self._proxy:RemoveBuff(self._uuid, 7000007)
        self._proxy:RemoveBuff(self._uuid, 7000010)
        self._proxy:RemoveBuff(self._uuid, 7000202)
    end

    if SHOOT_MODE[_currentSkillId] and _targetId2 ~= 0 then
        self._proxy:TurnNpc(self._uuid, _targetId2)
    end

    --超时自动结束射击
    if SHOOT_MODE[_currentSkillId] and not self._proxy:CheckBuffByKind(self._uuid, 7000003) then
        self._proxy:AbortAction(self._uuid, true)
        if IsDebug then
            Debug("超时收枪")
        end
    end

    --射击间隔过了以后点击蓝球再次射击（需要处于举枪移动中）
    if SHOOT_MODE[_currentSkillId] and not self._proxy:CheckBuffByKind(self._uuid, 7000002) and not self._proxy:CheckBuffByKind(self._uuid, 7000024) and self._proxy:IsKeyDown(15) then
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 50) > 0 then
            self:ShootOnce(_targetId1, _targetId2)
        else
            self:Reload(_targetId1, _targetId2)
        end
    end
    --精准射击间隔过了以后点击蓝球再次精准射击（需要处于举枪移动中）
    if AIM_SHOOT_MODE[_currentSkillId] and not self._proxy:CheckBuffByKind(self._uuid, 7000005) and not self._proxy:CheckBuffByKind(self._uuid, 7000025)
        and (self._proxy:IsKeyDown(15) or self._proxy:IsKeyDown(1)) and self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        local executionTarget, executionTargetNpcUUID = self:GetExecutionTargetId(20)
        local executionStarted = false
        if executionTarget ~= nil then
            local executionConditionPassed = self._proxy:CheckNpcActionCondition(self._uuid, 7000041, executionTarget)
            if IsDebug then
                Debug("枪狙杀条件检查", executionConditionPassed, "目标UID", executionTarget, "目标NPC", executionTargetNpcUUID)
            end
            if executionConditionPassed then
                executionStarted = self._proxy:CastSkillActionToNpcNotCheck(self._uuid, 7000041, executionTargetNpcUUID,0.43,0)
                self._proxy:ApplyMagic(self._uuid, executionTargetNpcUUID, 7000228)
                if IsDebug then
                    Debug("枪狙杀动作启动", executionStarted, "目标NPC", executionTargetNpcUUID)
                end
            end
        end
        -- 没有有效狙杀目标或启动失败时，同次按键仍走原来的射击/装填流程。
        if not executionStarted then
            if IsDebug then
                Debug("枪狙杀未启动，执行原射击或装填")
            end
            if self._proxy:GetNpcAttribValueOptimise(self._uuid, 51) > 0 then
                self:AimShootOnce()
            else
                self:AimReload()
            end
        end
    end
    --格挡动作中松手结束格挡
    if (DEFEND_MODE[_currentSkillId] or _currentSkillId == 7000063) and not self._proxy:IsKeyHold(2) then
        if IsDebug then
            Debug("松手停止格挡")
        end
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 7000076)
    end
end

---@param eventType number
---@param eventArgs table
function XCharSir:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == Haru2AimBulletClick and eventArgs.ItemId ~= BULLET_ITEM_IDS[self._bulletType] then --如果是有效点击，且是切换子弹
    --if eventType == Haru2AimBulletClick and (eventArgs.ItemId ~= BULLET_ITEM_IDS[self._bulletType] or (eventArgs.ItemId == BULLET_ITEM_IDS[self._bulletType]) and self._proxy:GetNpcAttribValueOptimise(self._uuid, 51) < 7) then --如果是有效点击，且是切换子弹or当前子弹没满
        if eventArgs.ItemId == 0 then                                                                  --子弹：默认
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000077, 0, 0, 0)
        elseif eventArgs.ItemId == 36000100 then                                                       --子弹：Ω强化
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000078, 0, 0, 0)
        elseif eventArgs.ItemId == 36000101 then                                                       --子弹：信标强化
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000079, 0, 0, 0)
        elseif eventArgs.ItemId == 36000102 then                                                       --子弹：Ω强化冲击
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000080, 0, 0, 0)
        elseif eventArgs.ItemId == 36000103 then                                                       --子弹：信标强化冲击
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000081, 0, 0, 0)
        end
    end
end

---@desc 淡出本次精准换弹的第4层覆盖。
function XCharSir:FadeOutAimReload()
    if self._aimReloadFadeAt <= 0 then
        return
    end
    self._aimReloadFadeAt = 0

    if not IsClient then
        return
    end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then
        return
    end

    local action = npc.SkillActionComponent.CurrentSkillAction
    if action and action.Id == 7000040 then
        npc.AnimatorComponent:SetAnimatorLayerWeight(4, false, 0, 0.2)
    end
end

---@desc 失去控制权时完成待处理的退镜清理并保留基类调用。
function XCharSir:CancelControl()
    local knifeExecution = self._knifeExecutionScript
    if knifeExecution then
        knifeExecution:FinishExecution(false)
    end
    self:StopAimShotSway()
    self:UpdateAimExitRequest()
    self._aimExitPending = false
    self._gunSnipeAimResumePending = false
    Base.CancelControl(self)
end

---@desc 回收时清除待处理的退镜请求并保留基类清理。
function XCharSir:Terminate()
    local knifeExecution = self._knifeExecutionScript
    if knifeExecution then
        knifeExecution:FinishExecution(false)
    end
    self:StopAimShotSway()
    self._aimExitPending = false
    self._gunSnipeAimResumePending = false
    --释放按钮禁用，避免影响下一个角色
    self._proxy:SetNpcButtonOpEnabled(16, self._uuid, true)
    self._proxy:SetNpcButtonOpEnabled(4, self._uuid, true)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param skillScript XSkillExecutionStart
---@param skillCastId integer
function XCharSir:StartKnifeExecutionPresentation(skillScript, skillCastId)
    local previous = self._knifeExecutionScript
    if previous == skillScript and self._knifeExecutionCastId == skillCastId then
        return
    end
    if previous then
        previous:FinishExecution(false)
    end
    self._knifeExecutionScript = skillScript
    self._knifeExecutionCastId = skillCastId
end

---@param skillScript XSkillExecutionStart
---@param skillCastId integer
function XCharSir:StopKnifeExecutionPresentation(skillScript, skillCastId)
    if self._knifeExecutionScript ~= skillScript or self._knifeExecutionCastId ~= skillCastId then
        return
    end
    self._knifeExecutionScript = false
    self._knifeExecutionCastId = 0
end

---@return integer
function XCharSir:GetKnifeExecutionPresentationCastId()
    return self._knifeExecutionScript and self._knifeExecutionCastId or 0
end

---@return boolean
function XCharSir:CanUseMonsterKnifeExecutionPresentation()
    if self._aimExitPending or self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        return false
    end
    local gunFlash = self:GetGunFlash523()
    return not gunFlash or not gunFlash:IsGunSnipeSourceCurrent()
end

---@param actionId integer
---@return boolean
function XCharSir:IsKnifeExecutionPresentationAirAction(actionId)
    return actionId == 7000152 or actionId == 7000153 or actionId == 7000154
end

---@return boolean|nil
function XCharSir:ProcessChangeJumpState()
    if self._knifeExecutionScript then
        return false
    end
    return Base.ProcessChangeJumpState(self)
end

---@param a table
---@param b table
---@return boolean
CompareEnemyDistance = function(a, b)
    return a.Distance < b.Distance
end

function XCharSir:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcCastActionAfter)                                  -- OnNpcCastActionAfterEvent
    self._proxy:RegisterEvent(NpcExitAction)                                       -- OnNpcExitActionEvent
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid) --注册技能事件
    self._proxy:RegisterEvent(NpcDamage)                                           --注册伤害事件
    self._proxy:RegisterEventByTarget(NpcCalcDamageAfter, self._uuid)              --注册伤害后事件
    self._proxy:RegisterEvent(NpcRemoveBuff)                                       --注册移除buff事件
    self._proxy:RegisterEvent(NpcBrokenAfter)
    self._proxy:RegisterEvent(CommanderShootingAimTargetEnter)
    self._proxy:RegisterEvent(CommanderShootingAimTargetExit)
    self._proxy:RegisterEvent(NpcDodge)
    self._proxy:RegisterEvent(PtRateLevelChanged)            --注册PT战斗评分等级变化事件
    self._proxy:RegisterEvent(PowerTimeStateChanged)         --注册PT状态变化事件
    self._proxy:RegisterEvent(Haru2AimBulletClick)           --注册子弹点击
    self._proxy:RegisterEvent(MissileHit)                    --注册子弹命中
    self._proxy:RegisterEvent(EWorldEvent.CombatStateChange) --注册战斗状态监听
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)

    -- 新增：注册子弹与NPC碰撞事件
    self._proxy:RegisterEventByTarget(MissileHitPart, self._uuid)
end

function XCharSir:SetUTTarget()
    local lockType = self._proxy:GetCurLockTargetType()
    local _targetId1, _targetId2 = self._proxy:GetLockTarget()
    if lockType == 2 then

    end

    return _targetId2
end

---@param range number
---@param reusableResult table|nil
---@return table
function XCharSir:GetEnemiesInRange(range, reusableResult)
    local result = reusableResult or {}
    local resultCount = 0

    for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
        if npcUUID ~= self._uuid and self._proxy:CheckNpc(npcUUID) and not self._proxy:IsNpcDead(npcUUID) and not self._proxy:CheckNpcFullActionState(npcUUID, 5) and not self._proxy:CompareNpcCamp(self._uuid, npcUUID) then
            -- true 表示忽略 Y 轴，只算水平距离；如果要算真实 3D 距离可改用 CalcNpcDistance
            local distance = self._proxy:GetNpcDistance(self._uuid, npcUUID, true)
            if distance <= range then
                resultCount = resultCount + 1
                local entry = result[resultCount]
                if not entry then
                    entry = {}
                    result[resultCount] = entry
                end
                entry.Uuid = npcUUID
                entry.Distance = distance
            end
        end
    end

    for index = #result, resultCount + 1, -1 do
        result[index] = nil
    end
    sort(result, CompareEnemyDistance)

    return result
end

---@param playerId number
---@param targetId number
---@return number
function XCharSir:GetSignedAngleToTarget(playerId, targetId)
    local playerX, _, playerZ = self._proxy:GetNpcPositionOptimise(playerId)
    local targetPositionX, _, targetPositionZ = self._proxy:GetNpcPositionOptimise(targetId)

    -- 取玩家前方 1 米的点，减当前位置得到面向向量
    local facePositionX, _, facePositionZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(playerId, 0, 0, 0, 1)

    local faceX = facePositionX - playerX
    local faceZ = facePositionZ - playerZ

    local targetX = targetPositionX - playerX
    local targetZ = targetPositionZ - playerZ

    local faceLen = sqrt(faceX * faceX + faceZ * faceZ)
    local targetLen = sqrt(targetX * targetX + targetZ * targetZ)

    if faceLen <= 0 or targetLen <= 0 then
        return 0
    end

    faceX = faceX / faceLen
    faceZ = faceZ / faceLen
    targetX = targetX / targetLen
    targetZ = targetZ / targetLen

    local dot = faceX * targetX + faceZ * targetZ
    local crossY = faceZ * targetX - faceX * targetZ

    -- 返回 -180 到 180，正负表示左右方向
    return atan(crossY, dot) * 180 / pi
end

--射出1发子弹，临时版
---@param targetId1 number
---@param targetId2 number
function XCharSir:ShootOnce(targetId1, targetId2)
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then
        self._proxy:PlayNpcSkillActionAnimation(self._uuid, 7000011, "Attack30", 2, 1, 0, 0)

        if IsDebug then
            Debug("射击一次")
        end
        self._proxy:LaunchMissile(self._uuid, targetId2, 700001001, 700001001, 0)
    else
        self._proxy:PlayNpcSkillActionAnimation(self._uuid, 7000011, "Attack30", 2, 1, 0, 0)
        self._proxy:LaunchMissile(self._uuid, self._uuid, 700001001, 700001001, 0)
        if IsDebug then
            Debug("无目标射击一次")
        end
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000082, 1, 0, 0) --特效
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000014, 1, 0, 0) --子弹减1
    --重置射击间隔和持续时间
    self._proxy:AddBuff(self._uuid, 7000003)
    self._proxy:AddBuff(self._uuid, 7000002)
end

--装填子弹，临时版
---@param targetId1 number
---@param targetId2 number
function XCharSir:Reload(targetId1, targetId2)
    if IsDebug then
        Debug("装填")
    end
    local isInSkill, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not isInSkill then
        return
    end
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then
        self._proxy:PlayNpcSkillActionAnimation(self._uuid, actionId, "Attack31", 2, 1, 0, 0)
    else
        self._proxy:PlayNpcSkillActionAnimation(self._uuid, actionId, "Attack31", 2, 1, 0, 0)
    end
    --添加回满子弹buff
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000024, 0, 0, 0)
    --重置射击持续时间
    self._proxy:AddBuff(self._uuid, 7000003)
end

---@param actionIndex number 手枪动作索引
function XCharSir:PlayAimGunAction(actionIndex)
    if not IsClient then
        return
    end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then
        return
    end

    local gun = npc:GetEquipById(700002)
    if gun then
        gun.ActionComponent:DoAction(actionIndex, npc.Position, nil, 0)
    end
end

--精准装填子弹，临时版
function XCharSir:AimReload()
    if IsDebug then
        Debug("精准装填")
    end
    -- self._proxy:PlayNpcSkillActionAnimation(self._uuid, 7000040, "Attack39", 4, 1, 0, 3.87)
    local played = self._proxy:PlayNpcSkillActionAnimation(self._uuid, 7000040, "Attack39", 4, 1, 0, 3.8666668)
    if played then
        self._aimReloadFadeAt = self._proxy:GetNpcTime(self._uuid) + 3.6666668
    end
    self:PlayAimGunAction(3)
    --添加回满子弹buff
    if self._bulletType > 1 and self._proxy:GetMainLineAimBulletCount(BULLET_ITEM_IDS[self._bulletType]) == 0 then --如果背包剩余子弹数量为0
        self._bulletType = 1                                                                                       --强制切回普通
        self._proxy:SetMainLineAimBulletDefault(0)
    end
    self._proxy:SetMainLineAimFireMask(true, self._aimShootReloadTime) --装填遮罩
    self._proxy:SetNpcNoteInt(self._uuid, 7000039, self._bulletType)   --将当前子弹类型存入note
    self._proxy:SetMainLineAimFireKeyShow(Ball2, BULLET_ITEM_IDS[self._bulletType], 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000025, 0, 0, 0)   --加装填buff
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7100702, 0, 0, 0)   --加装填特效
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000225, 0, 0, 0)   --加装填特效
end

---@desc 在逻辑帧处理外部移除开镜标记的请求，重新开镜后丢弃旧请求。
function XCharSir:UpdateAimExitRequest()
    if not self._aimExitPending then
        return
    end
    self._aimExitPending = false
    if self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        return
    end
    self:ExitAimShootingMode()
end

---@desc 枪狙杀正常结束后重新走开镜起手，已有新动作或外部退镜时不接管。
function XCharSir:UpdateGunSnipeAimResume()
    if not self._gunSnipeAimResumePending then
        return
    end
    self._gunSnipeAimResumePending = false
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._isInCombat == false
        or not self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        return
    end
    local hasAction = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        return
    end
    if not self._proxy:CheckCanCastSkill(self._uuid) then
        self:ExitAimShootingMode()
        return
    end
    -- 使用原生开镜事件恢复镜头、准星、子弹面板及技能组，不强制打断或绕过检查。
    if not self._proxy:CastAction(self._uuid, 7000039) then
        Error("指挥官枪狙杀结束后重新开镜失败，角色", self._uuid, "动作", 7000039)
        self:ExitAimShootingMode()
    end
end

---@desc 还原自身瞄准 Buff 和技能组，本地角色或本地换出的角色关闭镜头和 UI。
---@param isLocalSwitchOut boolean|nil 本次换出的角色属于本地玩家。
function XCharSir:ExitAimShootingMode(isLocalSwitchOut)
    self._gunSnipeAimResumePending = false
    self:StopAimShotSway()
    self:ResetAimRecoil()
    if self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        self._proxy:RemoveBuff(self._uuid, 7000004)
    end
    -- 上面的同步移除通知可能再次登记退出；本次已负责完整清理。
    self._aimExitPending = false
    local isLocalPlayer = self._proxy:GetLocalPlayerNpcId() == self._uuid
    local clearLocalPresentation = isLocalPlayer or isLocalSwitchOut == true
    if clearLocalPresentation then
        self._proxy:DeactivateCommanderShootingCamera()
        self._proxy:ResetCameraOptimise(true, 0, true, 0)
    end
    self._proxy:RemoveBuff(self._uuid, 7009471)
    self._proxy:RemoveBuff(self._uuid, 7000900)
    self._proxy:RemoveBuff(self._uuid, 7000005)
    self._proxy:RemoveBuff(self._uuid, 7000025)
    self._proxy:RemoveBuff(self._uuid, 8025285)
    if clearLocalPresentation then
        self._proxy:SetMainLineAimState(false)
    end
    self._proxy:SetSkillGroup(self._uuid, 15, 700003)
    if isLocalPlayer then
        local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and (currentActionId == 7000039 or AIM_SHOOT_MODE[currentActionId]) then
            self._proxy:AbortAction(self._uuid, true)
        end
    end
end

-- 恢复目标并清理本次后坐。
function XCharSir:ResetAimRecoil()
    if self._aimRecoilTarget and not UObjIsNil(self._aimRecoilTarget) and self._aimRecoilBasePos then
        self._aimRecoilTarget.localPosition = self._aimRecoilBasePos
    end

    self._aimRecoilTarget = false
    self._aimRecoilBasePos = false
    self._aimRecoilStartTime = false
    self._aimRecoilAngle = false
end

--监听战斗状态变化
function XCharSir:OnCombatStateChange(inCombat)
    Base.OnCombatStateChange(self, inCombat)
    self._isInCombat = inCombat
end

--后坐力模拟
-- function XCharSir:StartAimRecoil()
--     if not IsClient or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
--         return
--     end

--     -- 连续触发时先恢复，避免偏移累计。
--     self:ResetAimRecoil()

--     local go = Find("CommanderShootingCamera_AimIKTarget")
--     if UObjIsNil(go) then
--         return
--     end

--     self._aimRecoilTarget = go.transform
--     self._aimRecoilBasePos = go.transform.localPosition

--     local forwardX, forwardY, forwardZ = self._proxy:GetCameraForwardDirOptimise()
--     local horizontal = sqrt(forwardX * forwardX + forwardZ * forwardZ)

--     -- 只有俯视减弱；仰视保持正常幅度。
--     local downPitch = deg(atan(max(0, -forwardY), horizontal))
--     local t = max(0, min(1, downPitch / 60))
--     local smooth = t * t * (3 - 2 * t)

--     -- 仰视/平视最大 4°，大俯视最大 2.4°。
--     self._aimRecoilAngle = 8 * (1 - 0.4 * smooth)
--     self._aimRecoilStartTime = self._proxy:GetNpcTime(self._uuid)
-- end

function XCharSir:UpdateAimRecoil()
    if not self._aimRecoilStartTime then
        return
    end

    if not self._aimRecoilTarget or UObjIsNil(self._aimRecoilTarget) or _currentSkillId ~= 7000040 or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
        self:ResetAimRecoil()
        return
    end

    local elapsed = self._proxy:GetNpcTime(self._uuid) - self._aimRecoilStartTime
    local duration = 0.25
    local riseTime = 0.05

    if elapsed >= duration then
        self:ResetAimRecoil()
        return
    end

    local factor
    if elapsed < riseTime then
        local t = max(0, elapsed / riseTime)
        factor = t * t * (3 - 2 * t)
    else
        local t = min(1, (elapsed - riseTime) / (duration - riseTime))
        factor = 1 - t * t * (3 - 2 * t)
    end

    local angle = self._aimRecoilAngle * factor

    local base = self._aimRecoilBasePos
    local offsetY = base.z * tan(rad(angle))

    -- 相机局部 +Y：俯视和仰视时都朝画面上方偏移。
    _recoilPosition.x = base.x
    _recoilPosition.y = base.y + offsetY
    _recoilPosition.z = base.z
    self._aimRecoilTarget.localPosition = _recoilPosition
end

---@desc 取消待播的开枪震屏，并立即停止已启动的震屏。
function XCharSir:StopAimShotSway()
    self._aimShotSwayRemain = 0
    self._aimShotSwayDelayRemain = 0
    if self._aimShotSwayActive then
        self._aimShotSwayActive = false
        self._proxy:StopCameraViewSway(AIM_SHOT_SWAY_HANDLE, 0)
    end
end

--精准射出1发子弹，临时版
function XCharSir:AimShootOnce()
    self:FadeOutAimReload()
    self._proxy:PlayNpcSkillActionAnimation(self._uuid, 7000040, "Attack37", 2, 1, 0, 0)

    self:PlayAimGunAction(2)
    if self._proxy:GetLocalPlayerNpcId() == self._uuid then
        -- 快速连射时取消上一枪待播的震屏，或截断仍在淡出的尾波。
        self:StopAimShotSway()
        self._aimShotSwayDelayRemain = AIM_SHOT_SWAY_DELAY
    end
    self._proxy:LaunchMissile(self._uuid, self._uuid, 700001002, BULLET_TYPES[self._bulletType], 0)
    self._proxy:RemoveBuff(self._uuid, 8025285)
    -- self:StartAimRecoil()
    self._proxy:ModifyMainLineItemCount(BULLET_ITEM_IDS[self._bulletType], 1) --背包对应子弹-1
    if IsDebug then
        Debug("扣一次子弹", BULLET_ITEM_IDS[self._bulletType])
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7000026, 1, 0, 0)     --子弹能量减1
    if self._bulletType == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000083, 1, 0, 0) --特效
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000084, 1, 0, 0) --特效
    end

    --重置精准射击时间
    self._proxy:AddBuff(self._uuid, 7000005)
end

-- 根据输入方向选择防御派生动作。
---@param dir number
function XCharSir:ExactlyDefend(dir, target)
    if 0 <= dir and dir <= 90 then
        self._proxy:CastActionToTargetEx(self._uuid, 7000074, target, 0.21, 0)
    elseif 90 < dir and dir <= 180 then
        self._proxy:CastActionToTargetEx(self._uuid, 7000096, target, 0.15, 0)
    elseif -180 <= dir and dir < -90 then
        self._proxy:CastActionToTargetEx(self._uuid, 7000075, target, 0.25, 0)
    else
        self._proxy:CastActionToTargetEx(self._uuid, 7000073, target, 0.17, 0)
    end
end

---@param range number
---@return integer|nil targetUID
---@return integer|nil targetNpcUUID
function XCharSir:GetExecutionTargetId(range) --获取精确射击处决目标的索敌UID及NPCUUID
    local nearestTarget = 0
    local nearestDistance = range
    for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
        if npcUUID ~= self._uuid
            and self._proxy:CheckNpc(npcUUID)
            and not self._proxy:IsNpcDead(npcUUID)
            and not self._proxy:CompareNpcCamp(self._uuid, npcUUID)
            and not self._proxy:CheckNpcFlagOptimise(npcUUID, Throw)
            and not self._proxy:CheckBuffByKind(npcUUID, 8033003)
            and self._proxy:GetNpcInBrokenState(npcUUID) then
            local distance = self._proxy:GetNpcDistance(self._uuid, npcUUID, true)
            if distance <= nearestDistance then
                local angle = self:GetSignedAngleToTarget(self._uuid, npcUUID)
                if IsDebug then
                    Debug("枪狙杀候选朝向", angle, "目标", npcUUID)
                end
                -- 保留原有距离相关角度范围，只从有效候选中取最近目标。
                if angle >= 0.33 * distance - 9.15 and angle <= -0.67 * distance + 18.33
                    and (nearestTarget == 0 or distance < nearestDistance) then
                    nearestTarget = npcUUID
                    nearestDistance = distance
                end
            end
        end
    end
    if IsDebug then
        Debug("枪狙杀目标", nearestTarget)
    end
    if nearestTarget ~= 0 then
        local level = self._proxy.Level
        local manager = level.Fight.SearchTargetManager
        local found, target = manager:TryGetSearchTargetByNpcIdAndPartId(level.LevelId, nearestTarget, 0)
        if found and target then
            local targetUID = target.UID
            target:Dispose()
            if IsDebug then
                Debug("枪狙杀索敌UID", targetUID, "目标NPC", nearestTarget, "使用默认部位")
            end
            return targetUID, nearestTarget
        end
        -- 没有0号或默认部位时，从同一NPC已经注册的部位中取UID，只用于条件检查。
        -- 这里只借用管理器持有的对象读取UID，不释放共享索敌对象。
        local targets = manager.BeSearchTargetList
        local targetUID = 0
        for index = 0, targets.Count - 1 do
            local searchTarget = targets[index]
            if searchTarget.BelongingUUID == nearestTarget and searchTarget.TargetType == NpcPart and searchTarget.IsValid then
                local registeredUID = searchTarget.UID
                if registeredUID ~= 0 and (targetUID == 0 or registeredUID < targetUID) then
                    targetUID = registeredUID
                end
            end
        end
        if targetUID ~= 0 then
            if IsDebug then
                Debug("枪狙杀索敌UID", targetUID, "目标NPC", nearestTarget, "使用已注册部位")
            end
            return targetUID, nearestTarget
        end
        if IsDebug then
            Debug("枪狙杀目标没有已注册的有效部位", nearestTarget)
        end
    end
end

-- 只有控制中心拿到原生 Begin=true 后才调用，记录真实技能批次，避免取消别人的 PT。
-- 普通有动作启动技不记录这个标记，仍走原有帧事件链。
---@param skillId number
---@param castId number
function XCharSir:OnActionlessCommanderPTStartBegan(skillId, castId)
    if skillId ~= ACTIONLESS_COMMANDER_PT_SKILL_ID or not castId or castId <= 0 or not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.SkillComponentNew then
        return
    end
    local found, skill = npc.SkillComponentNew:TryGetSkill(skillId)
    local controller = npc.OriginController or npc.Controller
    local pt = controller and controller.Player and controller.Player.PowerTimeComponent
    if not found or not self:IsActionlessCommanderPTSkill(skill) or skill.CastId ~= castId or not pt or not pt.IsCommander or self._proxy:Haru2GetPTState() ~= PreActivate then
        return
    end
    self._actionlessCommanderPTStart = { Skill = skill, CastId = castId, PT = pt }
end

-- 不能只清 Animation：三组动作列表都必须为空，才能由程序创建独立输出轨。
---@param skill userdata
---@return boolean
function XCharSir:IsActionlessCommanderPTSkill(skill)
    if not skill or skill.SkillId ~= ACTIONLESS_COMMANDER_PT_SKILL_ID or not skill.Npc or skill.Npc.UUID ~= self._uuid or not skill.Template or skill.Template.ScriptID ~= ACTIONLESS_COMMANDER_PT_SKILL_ID then
        return false
    end
    local list1, list2, list3 = skill.Template.ActionList1, skill.Template.ActionList2, skill.Template.ActionList3
    if not list1 then
        return true
    end
    if list1.Count > 0 then
        return false
    end
    if not list2 then
        return true
    end
    if list2.Count > 0 then
        return false
    end
    if list3 and list3.Count > 0 then
        return false
    end
    return true
end

-- 仅检查无动作启动的业务条件，不调用会额外限制受击/空中的 CheckCanCastSkill。
---@param skill userdata
---@param expectedState number
---@return userdata|nil
function XCharSir:GetActionlessCommanderPTContext(skill, expectedState)
    if
        not self:IsActionlessCommanderPTSkill(skill)
        or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._uuid ~= self._proxy:GetLocalPlayerNpcId()
        or not self:CanRunPlayerInput()
        or self._proxy:CheckNpcFlagOptimise(self._uuid, ForbidSkill)
    then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local controller = npc and (npc.OriginController or npc.Controller)
    local player = controller and controller.Player
    local pt = player and player.PowerTimeComponent
    if
        not npc
        or not npc.IsLocalControl
        or not controller
        or not controller.Alive
        or not controller.PlayerNpc
        or controller.PlayerNpc.UUID ~= self._uuid
        or not pt
        or not pt.IsCommander
        or not pt.IsLocalControl
        or pt.CommanderReturnPending
        or self._proxy:Haru2GetPTState() ~= expectedState
    then
        return
    end
    local maxEnergy = pt:GetPTMaxEnergy()
    if maxEnergy <= 0 or pt:GetPTEnergy() < maxEnergy then
        return
    end
    local level = self._proxy:GetLevelScriptObjectOptimise(LevelPresent, self._proxy:GetCurrentLevelId())
    local center = level and level._fightControlCenter
    if not center or center._terminated or not center._commanderInitialized or level._terminated or level._ptStageClosing or level._ptStageClosed then
        return
    end
    return pt
end

---@param skill userdata
---@return boolean
function XCharSir:CanStartActionlessCommanderPT(skill)
    -- 仍尊重本技能自身输出轨；独立输出轨不会要求打断正在播放的动画动作。
    return self:GetActionlessCommanderPTContext(skill, Prepare) ~= nil and skill:CheckFragCanCast()
end

-- 本次执行必须匹配控制中心通知的同一批次；当前动作仍属于玩家原技能，不能拿它判断归属。
---@param skill userdata
---@param castId number
---@return table|nil
function XCharSir:GetActionlessCommanderPTStartContext(skill, castId)
    local context = self._actionlessCommanderPTStart
    if context and context.Skill == skill and context.CastId == castId and skill.CastId == castId then
        return context
    end
end

-- 失败只撤销调用开始时保存的同一标记/技能批次/同一 PT 组件，不取消事件重入后的新一轮。
-- allowActiveRollback 仅用于核心激活/计时异常；附加 Magic 失败不撤销已正常启动的 PT。
---@param skill userdata
---@param castId number
---@param context table
---@param allowActiveRollback boolean
function XCharSir:CancelActionlessCommanderPT(skill, castId, context, allowActiveRollback)
    if not context or self:GetActionlessCommanderPTStartContext(skill, castId) ~= context then
        return
    end
    self._actionlessCommanderPTStart = false
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local controller = npc and (npc.OriginController or npc.Controller)
    local pt = controller and controller.Player and controller.Player.PowerTimeComponent
    if pt ~= context.PT then
        return
    end
    local state = self._proxy:Haru2GetPTState()
    if state == PreActivate or (allowActiveRollback and state == SuperCombo) then
        pt.PowerTimeFSM:Switch(CS.StatusSyncFight.EHaru2PTState.End)
    end
end

-- 按表的顺序直接调用 Magic；空项/0 跳过，非法项报错后继续处理后续项。
---@param skill userdata
---@param castId number
---@param pt userdata
function XCharSir:ApplyActionlessCommanderPTMagics(skill, castId, pt)
    local params = skill.Template.CustomParamList
    if not params then
        return
    end
    for index = 0, params.Count - 1 do
        -- 效果事件可能同步结束 PT、销毁角色或切换主控；停止向失效的本次施法者追加效果。
        if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) or skill.CastId ~= castId or self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._proxy:Haru2GetPTState() ~= SuperCombo then
            return
        end
        local npc = self._proxy.Level:GetActor(self._uuid)
        local controller = npc and (npc.OriginController or npc.Controller)
        local currentPT = controller and controller.Player and controller.Player.PowerTimeComponent
        if currentPT ~= pt then
            return
        end
        local value = tostring(params[index] or ""):match("^%s*(.-)%s*$")
        local magicId = tonumber(value)
        if value ~= "" and value ~= "0" then
            if not magicId or magicId <= 0 or magicId ~= floor(magicId) then
                Error("[7000][无动作PT] CustomParamList[" .. tostring(index + 1) .. "] 不是有效 Magic ID：" .. value)
            else
                local applied, message = pcall(self._proxy.ApplyMagic, self._proxy, self._uuid, self._uuid, magicId, 1, 0,
                    1)
                if not applied then
                    Error("[7000][无动作PT] Magic " .. tostring(magicId) .. " 执行失败：" .. tostring(message))
                end
            end
        end
    end
end

---@param skill userdata
---@param castId number
---@param context table
---@return boolean
function XCharSir:ActivateActionlessCommanderPT(skill, castId, context)
    if not context or self:GetActionlessCommanderPTStartContext(skill, castId) ~= context then
        return false
    end
    local pt = self:GetActionlessCommanderPTContext(skill, PreActivate)
    if not pt or pt ~= context.PT then
        self:CancelActionlessCommanderPT(skill, castId, context)
        return false
    end
    -- 状态切换、计时和同步统一捕获异常，失败后只回滚本次启动上下文。
    local activated, result = pcall(function()
        if not self._proxy:Haru2SetPTStateOptimise(SuperCombo) then
            error("PT 激活状态切换失败")
        end
        if self:GetActionlessCommanderPTStartContext(skill, castId) ~= context then
            return false
        end
        if self._proxy:Haru2GetPTState() ~= SuperCombo then
            error("PT 激活状态已失效")
        end
        self._proxy:Haru2StartPtCountDown()
        if self:GetActionlessCommanderPTStartContext(skill, castId) ~= context then
            return false
        end
        pt:SyncCommanderState()
        return self:GetActionlessCommanderPTStartContext(skill, castId) == context and
            self._proxy:Haru2GetPTState() == SuperCombo
    end)
    if not activated or not result then
        self:CancelActionlessCommanderPT(skill, castId, context, true)
        if not activated then
            Error("[7000][无动作PT] PT 核心启动失败：" .. tostring(result))
        end
        return false
    end
    -- 先消费本次标记，再执行附加 Magic；特效异常不会撤销已经正常激活的 PT。
    self._actionlessCommanderPTStart = false
    self:ApplyActionlessCommanderPTMagics(skill, castId, pt)
    if IsDebug then
        Debug("[7000][无动作PT] PT 已激活并开始倒计时，skill=" .. tostring(skill.SkillId) .. " cast=" .. tostring(castId))
    end
    return true
end

-- 枪一闪词缀：只提供三个实例访问方法，不接管原生角色按键、处决或伤害回调。
-- 正式枪一闪首枪129和二枪125/127/128通过角色访问当前523；主Buff卸载时必须同时匹配对象和运行编号。
---@param buffInstance XBuffScript7100523
---@param buffUUID number
function XCharSir:AttachGunFlash523(buffInstance, buffUUID)
    self._gunFlash523 = buffInstance
    self._gunFlash523BuffUUID = buffUUID
    if IsDebug then
        Debug("[枪一闪523] 20261130_生命周期日志保护，角色=" ..
            tostring(self._uuid) .. "，登记主Buff实例=" .. tostring(buffUUID) .. "，首枪技能=7000129，二枪技能=7000125/7000127/7000128")
    end
end

---@return XBuffScript7100523|boolean
function XCharSir:GetGunFlash523()
    return self._gunFlash523
end

---@param buffInstance XBuffScript7100523
---@param buffUUID number
function XCharSir:DetachGunFlash523(buffInstance, buffUUID)
    if self._gunFlash523 ~= buffInstance or self._gunFlash523BuffUUID ~= buffUUID then
        return
    end
    self._gunFlash523 = false
    self._gunFlash523BuffUUID = 0
    if IsDebug then
        Debug("[枪一闪523] 20261130_生命周期日志保护，角色=" ..
            tostring(self._uuid) .. "，解除主Buff实例=" .. tostring(buffUUID) .. "；保留原生角色流程")
    end
end

return XCharSir
