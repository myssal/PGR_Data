--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---2.0火露脚本
---@class XChar7009 : XHaru2CharBase
---@field InitPosition table
---@field _addBallInterval number
---@field _addBallTimer number
---@field _consumeBallActive boolean
---@field _consumeBallInterval number
---@field _consumeBallTimer number
---@field _consumeBlueBallCount number
---@field _consumeRedBallCount number
---@field _curPhaseStartCastId table<number, number>
---@field _dynamicEnergyMissileList table<number, boolean>
---@field _isInCombat boolean
---@field _phase number
local XCharR3luxiya = XDlcScriptManager.RegCharScript(7009, "XChar7009", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcCounterSuccess = EWorldEvent.NpcCounterSuccess
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcWrestleStart = EWorldEvent.NpcWrestleStart
local NpcWrestlePursuit = EWorldEvent.NpcWrestlePursuit
local NpcWrestleReversal = EWorldEvent.NpcWrestleReversal
local NpcDamage = EWorldEvent.NpcDamage
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcChangeProtector = EWorldEvent.NpcChangeProtector
local SwitchChar = EWorldEvent.SwitchChar
local Haru2PortraitClick = EWorldEvent.Haru2PortraitClick
local SeverAttackAimTargetEnter = EWorldEvent.SeverAttackAimTargetEnter
local SeverAttackAimTargetExit = EWorldEvent.SeverAttackAimTargetExit
local PtRateLevelChanged = EWorldEvent.PtRateLevelChanged
local PowerTimeStateChanged = EWorldEvent.PowerTimeStateChanged
local NpcDodge = EWorldEvent.NpcDodge
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local MissileCreate = EWorldEvent.MissileCreate
local MissileDead = EWorldEvent.MissileDead
local MissileHit = EWorldEvent.MissileHit
local CombatStateChange = EWorldEvent.CombatStateChange
local Attack = ENpcOperationKey.Attack
local Dodge = ENpcOperationKey.Dodge
local BeHit = ENpcAction.BeHit
local Camp3 = ENpcCampType.Camp3
local Enemy = ENpcTargetType.Enemy
local Camp2 = ENpcCampType.Camp2
local sqrt = math.sqrt
local Ball2 = ENpcOperationKey.Ball2
local Prepare = EHaru2SuperQteState.Prepare
local Activate = EHaru2SuperQteState.Activate
local CountDown = EHaru2SuperQteState.CountDown
local Error = XLog.Error
local pairs = pairs
local ipairs = ipairs
local EHaru2SuperQteState = EHaru2SuperQteState
local EHaru2PTState = EHaru2PTState
local tostring = tostring
local Debug = XLog.Debug
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local SUPER_QTE_EVENT_PREPARE = "Haru2SuperQtePrepare"
local SUPER_QTE_EVENT_ACTIVATE = "Haru2SuperQteActivate"
local SUPER_QTE_EVENT_COUNT_DOWN = "Haru2SuperQteCountDown"
local MAX_CONSUME_CHARGE_BALL_COUNT = 12
--蓄力斩累消上限

local DYNAMIC_ENERGY_MISSILE_MAGICS = {
    --跳跃攻击
    [700902107] = {
        [1] = { 7009549 },
        [2] = { 7009543 },
    },
    --普攻1
    [700900106] = {
        [1] = { 7009544 },
        [2] = {},
    },
    --普攻2
    [700900208] = {
        [1] = { 7009545 },
        [2] = {},
    },
    [700900209] = {
        [1] = { 7009545 },
        [2] = {},
    },
    --普攻3
    [700900303] = {
        [1] = { 7009546 },
        [2] = {},
    },
    [700900304] = {
        [1] = { 7009546 },
        [2] = {},
    },
    [700900305] = {
        [1] = { 7009546 },
        [2] = {},
    },
    --普攻4
    [700900407] = {
        [1] = { 7009547 },
        [2] = {},
    },
    [700900408] = {
        [1] = { 7009547 },
        [2] = {},
    },
    [700900409] = {
        [1] = { 7009547 },
        [2] = {},
    },
    [700900410] = {
        [1] = { 7009547 },
        [2] = {},
    },
    --普攻5
    [700900514] = {
        [1] = { 7009548 },
        [2] = {},
    },
}
local DYNAMIC_ENERGY_ACTIONS = { 7009021, 7009001, 7009002, 7009003, 7009004, 7009005 }
local ON_NPC_CAST_ACTION_BEFORE_EVENT_VALUES_1 = { x = 45, y = 0, z = 0 }
local SEVER_SKILL_LIST = { 7009047, 7009048, 7009049, 7009050, 7009051, 7009052 }

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _targetNpcUUID = 0
local _chargeNumber = 0
local _severTargetUid = 0

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XCharR3luxiya:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    --自身逻辑相关
    if not isGainControl then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009001, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009500, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009502, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009511, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009521, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009036, 0, 0, 0) --初始化隐藏左手剑
        self:ApplyhuiqiuMagics()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000703, 0, 0, 0) --标记自身
        if self._proxy:IsPlayerNpc(self._uuid) then -- 不再按主控过滤，改为仅玩家角色本体添加锁评分监听，避免 FullChain 表演 NPC 也挂上该监听。
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7008008, 1, 0, 0) -- 供后续 PT 状态与超必杀事件维护锁定状态。
        end -- 结束玩家角色本体锁评分监听 Buff 添加判断。
    end
    local initX, initY, initZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    self.InitPosition = { x = initX, y = initY, z = initZ }

    self._consumeBallActive = false
    self._consumeBallTimer = 0
    self._consumeBallInterval = 0.1
    self._consumeRedBallCount = 0
    self._consumeBlueBallCount = 0

    self._phase = 1
    self._dynamicEnergyMissileList = self._dynamicEnergyMissileList or {}
    for missileUUID in pairs(self._dynamicEnergyMissileList) do
        self._dynamicEnergyMissileList[missileUUID] = nil
    end
    self._curPhaseStartCastId = self._curPhaseStartCastId or {}
    self:ResetCurPhaseStartCastId()

    self._addBallTimer = 0
    self._addBallInterval = 6
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
--监听关卡入战UI开关
---@param inCombat boolean
---@return nil
function XCharR3luxiya:OnCombatStateChange(inCombat)
    Base.OnCombatStateChange(self, inCombat)

    self._isInCombat = inCombat

    if inCombat then
        -- 进入战斗
    else
        if IsDebug then
            Debug("退出战斗")
        end
        self._proxy:RemoveBuff(self._uuid, 7009011)
    end
end

---@param sourceUUID number
---@param attackerUUID number
---@param type number
---@param MissileTemplateId number
---@return nil
function XCharR3luxiya:OnNpcDodge(sourceUUID, attackerUUID, type, MissileTemplateId)
    if sourceUUID ~= self._uuid then
        return
    end
    self:HandleHaru2SeverDodge(sourceUUID, attackerUUID, type, MissileTemplateId)
end

--Buff添加时事件
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffTableId number
---@param buffKinds number
---@return nil
function XCharR3luxiya:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    if npcUUID ~= self._uuid then
        return
    end

    if buffId == 7009007 or buffId == 7009047 then --替换为强普/闪避反击
        self:RefreshHeavyAttackSkillGroup()
    elseif buffId == 7009009 then --还原普攻技能组
        self:RefreshAttackSkillGroup()
    elseif buffId == 7009011 then --进二阶段
        self:Apply2jieduanMagics()
        _chargeNumber = 0
        self._phase = 2
        self:ResetCurPhaseStartCastId()
    elseif buffId == 7009001 then --幻影剑隐藏/消失特效
        self:ApplyHuanyingjianchuxianMagics()
    elseif buffId == 7009052 then
        self:ControlSkillExUI(true)
        self._proxy:SetNpcDither(self._uuid, false)
    end
    --测试放技能用
    if buffId == 7009909 then
        self:PTUIcontrol(true)
    end
end

--Buff移除前事件
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds number
---@param buffUUId number
---@return nil
function XCharR3luxiya:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if buffId == 7009011 then --退二阶段
        self:ApplyOut2jieduanMagic()
    elseif buffId == 7009001 then --幻影剑消失特效
        self:ApplyHuanyingjianchuxianMagics()
    elseif buffId == 7009007 or buffId == 7009047 then --还原普攻技能组
        self:RefreshAttackSkillGroup()
    elseif buffId == 7009052 then
        self:ControlSkillExUI(false)
        self._proxy:SetNpcDither(self._uuid, true)
    end
end

--技能释放前事件
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort number
---@return nil
function XCharR3luxiya:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    local myPositionX, myPositionY, myPositionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local count1 = self._proxy:GetBuffStacks(self._uuid, 7009514)
    local count2 = self._proxy:GetBuffStacks(self._uuid, 7009515)
    if LauncherId == self._uuid then
        --切阶段技能设置高度
        if SkillId == 7009018 then
            self._proxy:SetNpcPositionOptimise(self._uuid, myPositionX, myPositionY + 2, myPositionZ, false)
            --真重击到地面释放
        elseif SkillId == 7009032 then
            local ISG, height = self._proxy:GetGroundDistOptimise(myPositionX, myPositionY, myPositionZ, 20)
            self._proxy:SetNpcPositionOptimise(self._uuid, myPositionX, myPositionY - height, myPositionZ, false)
            --空中长闪限制最高释放高度
        elseif SkillId == 7009033 then
            local ISG, height = self._proxy:GetGroundDistOptimise(myPositionX, myPositionY, myPositionZ, 20)
            if height >= 3.5 then
                self._proxy:SetNpcPositionOptimise(self._uuid, myPositionX, myPositionY - height + 2.8, myPositionZ, false)
            end
            --斩切技能设置瞬移
        elseif SkillId == 7009047 then
            if not self._proxy:CheckNpc(TargetId) then
                return
            end
            local sourceX, _, sourceZ = self._proxy:GetNpcPositionOptimise(self._uuid)
            local _, partY = self._proxy:GetNpcPartBonePositionOptimise(TargetId, 802001)
            local targetX, _, targetZ = self._proxy:GetNpcOffsetPositionOptimise(TargetId, sourceX, partY, sourceZ,
                ON_NPC_CAST_ACTION_BEFORE_EVENT_VALUES_1.x, ON_NPC_CAST_ACTION_BEFORE_EVENT_VALUES_1.y, ON_NPC_CAST_ACTION_BEFORE_EVENT_VALUES_1.z, 10)
            local targetY = partY - 2
            local success, resultX, resultY, resultZ = self._proxy:FixAirPosByNpcOptimise(sourceX, partY, sourceZ, targetX, targetY, targetZ, self._uuid, 1)
            if success then
                self._proxy:SetNpcPositionOptimise(self._uuid, resultX, resultY, resultZ, false)
            end
            self._proxy:ApplyMagic(self._uuid, TargetId, 7009212, 0, 0, 0)
            --斩切连斩高度拉高
        elseif SkillId == 7009050 then
            self._proxy:SetNpcPositionOptimise(self._uuid, myPositionX, myPositionY + 2, myPositionZ, false)
            --一阶段技能1释放累计激活蓄力斩派生
        elseif SkillId == 7009011 or SkillId == 7009012 then
            local ball = self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1)
            if ball >= 2 then
                _chargeNumber = _chargeNumber + 1
                if _chargeNumber == 3 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009043, 0, 0, 0)
                    _chargeNumber = 0
                end
            end
            --技能1地面累计蓄力斩标记次数
        elseif SkillId == 7009010 then
            local ball = self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1)
            if ball >= 1 then
                _chargeNumber = _chargeNumber + 1
            end
            if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
                if _chargeNumber == 3 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009043, 0, 0, 0)
                    _chargeNumber = 0
                end
            else
                if _chargeNumber == 5 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009043, 0, 0, 0)
                    _chargeNumber = 0
                end
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 1, 0, 1)
            --二阶段技能1释放累计激活蓄力斩派生
        elseif SkillId == 7009023 or SkillId == 7009024 or SkillId == 7009025 then
            local ball = self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1)
            if ball >= 1 then
                _chargeNumber = _chargeNumber + 1
                if _chargeNumber == 5 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009043, 0, 0, 0)
                    _chargeNumber = 0
                end
            end
            if self._proxy:CheckNpc(TargetId) then
                local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
                local targetPositionX, targetPositionY, targetPositionZ = self._proxy:GetNpcPartBonePositionOptimise(TargetId, 802001)
                local dx = positionX - targetPositionX
                local dz = positionZ - targetPositionZ
                local horizontalDistance = sqrt(dx * dx + dz * dz)
                local heightDiff = positionY - targetPositionY
                if horizontalDistance < 10 and heightDiff > -0.5 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009255, 1, 0, 1)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009256, 1, 0, 1)
                else
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009442, 1, 0, 1)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009443, 1, 0, 1)
                end
            end
        elseif SkillId == 7009053 then
            self:StartConsumeChargeBalls()
        elseif SkillId == 7009003 then
            if not self._proxy:CheckNpcOnAir(self._uuid) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009054, 0, 0, 0)
            end
        end
    end
    local y1 = self.InitPosition.y
    local y2 = myPositionY
    local y3 = y1 + 2

    --一阶段空中连斩高度保底
    if SkillId == 7009011 or SkillId == 7009012 then
        if y2 - y1 < 2 then
            self._proxy:SetNpcPositionOptimise(self._uuid, myPositionX, y3, myPositionZ, false)
        end
    end

    --放超Qte回球
    if SkillId == 7009035 then
        if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009526, 1, 0, 4) --+4红球
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009527, 1, 0, 4) --+4蓝球
        elseif self._proxy:CheckBuffByKind(self._uuid, 7009011) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009526, 1, 0, 8) --+8红球
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009527, 1, 0, 8) --+8蓝球
        end
        if not self._proxy:CheckNpcOnAir(self._uuid) then --超Qte判断是否在地面放
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009034, 1, 0, 1)
        end
    end

    --一阶段1技能空中释放时扣球控制
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009011 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 2 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 1, 0, 2) --扣除2红球
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 2, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 2, 0, 0) --加必杀能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009523, 2, 0, 0) --加变身能量
            elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) < 2 then
                self._proxy:RemoveBuff(self._uuid, 7009048) --删除2消标记
            end
        elseif SkillId == 7009012 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 2 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 1, 0, 2) --扣除2红球
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 3, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 3, 0, 0) --加必杀能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009523, 3, 0, 0) --加变身能量
            elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) < 2 then
                self._proxy:RemoveBuff(self._uuid, 7009048) --删除2消标记
            end
        elseif SkillId == 7009010 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 1, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009523, 1, 0, 0) --加变身能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 1, 0, 0) --加必杀能量
            elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) == 0 then
                self._proxy:RemoveBuff(self._uuid, 7009048) --删除2消标记
            end
        end
    end
    --二阶段1技能空中释放时扣球控制
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009023 or SkillId == 7009024 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 1, 0, 1) --扣除1红球
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 4, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 4, 0, 0) --加必杀能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009508, 2, 0, 0) --加重击2能量
            end
        elseif SkillId == 7009025 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 1, 0, 1) --扣除1红球
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 6, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 6, 0, 0) --加必杀能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009508, 4, 0, 0) --加重击2能量
            end
        elseif SkillId == 7009010 then
            if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) >= 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009048, 1, 0, 1) --2消标记
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009504, 1, 0, 0) --加重击1能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009508, 1, 0, 0) --加重击2能量
                self._proxy:ApplyMagic(self._uuid, self._uuid, 7009518, 1, 0, 0) --加必杀能量
            elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1) == 0 then
                self._proxy:RemoveBuff(self._uuid, 7009048) --删除2消标记
            end
        end
    end

    if SkillId == 7009013 or SkillId == 7009014 or SkillId == 7009026 then
        if self._proxy:GetChargeSkillBallCount(self._uuid, 1, 2) == 5 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009064, 1, 0, 0) --标记消5球
        elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 2) == 6 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009065, 1, 0, 0) --标记消6球
        elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 2) == 7 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009066, 1, 0, 0) --标记消7球
        elseif self._proxy:GetChargeSkillBallCount(self._uuid, 1, 2) == 8 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009067, 1, 0, 0) --标记消8球
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009567, 1, 0, 8)
    end

    --技能1释放时加重击资源
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009010 then
        end
    end
    --技能1释放时加必杀能量
    if SkillId == 7009010 then
    end
    --技能1释放时加变身能量
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009010 then
        end
    end
    --技能2释放时加重击资源
    if SkillId == 7009013 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 1, 0, 0)
    elseif SkillId == 7009014 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 2, 0, 0)
    elseif SkillId == 7009015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 3, 0, 0)
    elseif SkillId == 7009016 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 4, 0, 0)
    elseif SkillId == 7009017 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 5, 0, 0)
    elseif SkillId == 7009026 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 6, 0, 0)
    elseif SkillId == 7009027 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 7, 0, 0)
    elseif SkillId == 7009028 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 8, 0, 0)
    elseif SkillId == 7009029 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 9, 0, 0)
    elseif SkillId == 7009030 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 10, 0, 0)
    elseif SkillId == 7009031 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009505, 11, 0, 0)
    end
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009026 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 1, 0, 0)
        elseif SkillId == 7009014 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 2, 0, 0)
        elseif SkillId == 7009027 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 3, 0, 0)
        elseif SkillId == 7009028 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 4, 0, 0)
        elseif SkillId == 7009029 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 5, 0, 0)
        elseif SkillId == 7009030 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 6, 0, 0)
        elseif SkillId == 7009031 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009509, 7, 0, 0)
        end
    end
    --技能2释放时加必杀能量
    if SkillId == 7009013 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 1, 0, 0)
    elseif SkillId == 7009015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 3, 0, 0)
    elseif SkillId == 7009016 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 4, 0, 0) --一阶段空中派生1
    elseif SkillId == 7009017 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 4, 0, 0) --一阶段空中派生2
    elseif SkillId == 7009026 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 6, 0, 0)
    elseif SkillId == 7009027 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 7, 0, 0)
    elseif SkillId == 7009028 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 8, 0, 0)
    elseif SkillId == 7009029 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 9, 0, 0)
    elseif SkillId == 7009030 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 10, 0, 0)
    elseif SkillId == 7009031 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 11, 0, 0)
    end
    --技能2二阶段空中释放时加必杀能量
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009014 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 6, 0, 0)
        end
    end
    --技能2一阶段空中释放时加必杀能量
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009014 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009519, 2, 0, 0)
        end
    end
    --技能2释放时加变身能量
    if SkillId == 7009013 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009524, 1, 0, 0)
    elseif SkillId == 7009015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009524, 3, 0, 0)
    elseif SkillId == 7009016 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009524, 4, 0, 0)
    end
    --技能2一阶段空中释放时加变身能量
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009014 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009524, 2, 0, 0)
        end
    end
    --释放闪避追击时加资源
    if SkillId == 7009034 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 1, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009570, 1, 0, 0) --加重击1能量
        if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009571, 1, 0, 0) --加重击2能量
        elseif not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009572, 1, 0, 0) --加变身能量
        end
    end

    --斩切碎屏斩释放时加能量
    if SkillId == 7009048 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 3, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009753, 1, 0, 0) --加PT能量
    end
    --斩切连斩一段释放时加能量
    if SkillId == 7009050 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 4, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009753, 2, 0, 0) --加PT能量
    end
    --斩切连斩二段释放时加能量
    if SkillId == 7009051 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 5, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009753, 3, 0, 0) --加PT能量
    end
    --斩切连斩三段释放时加能量
    if SkillId == 7009052 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 6, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009753, 4, 0, 0) --加PT能量
    end
    --斩切终结斩释放时加能量
    if SkillId == 7009049 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 7, 0, 0) --加必杀能量
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009753, 5, 0, 0) --加PT能量
    end

    --PT评分统一控制
    if SkillId == 7009019 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009837, 1, 0, 0) --加PT评分
    elseif SkillId == 7009032 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009838, 1, 0, 0) --加PT评分
    elseif SkillId == 7009041 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009839, 1, 0, 0) --加PT评分
    elseif SkillId == 7009042 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009840, 1, 0, 0) --加PT评分
    elseif SkillId == 7009043 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009841, 1, 0, 0) --加PT评分
    elseif SkillId == 7009044 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009842, 1, 0, 0) --加PT评分
    elseif SkillId == 7009034 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009844, 1, 0, 0) --加PT评分
    end

    --其他释放时加重击资源
    if SkillId == 7009019 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009506, 1, 0, 0)
    end
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009019 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009510, 1, 0, 0)
        elseif SkillId == 7009032 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009506, 3, 0, 0) --扣重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009510, 2, 0, 0) --扣重击2能量
        end
    end
    --其他释放时加必杀能量
    if SkillId == 7009019 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009520, 1, 0, 0)
    elseif SkillId == 7009032 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009520, 3, 0, 0)
    end
    --其他释放时加变身能量
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009019 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009525, 1, 0, 0)
        elseif SkillId == 7009018 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009525, 3, 0, 0)
        end
    end

    --一阶段
    if not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009035 then --超Qte
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 1, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009558, 1, 0, 0) --变身能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 1, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 1, 0, 0) --PT能量
        elseif SkillId == 7009037 then --破韧追击
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 2, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009558, 2, 0, 0) --变身能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 2, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 2, 0, 0) --PT能量
        elseif SkillId == 7009045 then --破韧合击主控技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 3, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009558, 3, 0, 0) --变身能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 3, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 3, 0, 0) --PT能量
        elseif SkillId == 7009038 then --破韧启动技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 4, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009558, 4, 0, 0) --变身能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 4, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 4, 0, 0) --PT能量
        elseif SkillId == 7009040 then --PT启动技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 5, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009558, 5, 0, 0) --变身能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 5, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 5, 0, 0) --PT能量
        end
    end
    --二阶段
    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        if SkillId == 7009035 then --超Qte
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 6, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 1, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 6, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 6, 0, 0) --PT能量
        elseif SkillId == 7009037 then --破韧追击
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 7, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 2, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 7, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 7, 0, 0) --PT能量
        elseif SkillId == 7009045 then --破韧合击主控技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 8, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 3, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 8, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 8, 0, 0) --PT能量
        elseif SkillId == 7009038 then --破韧启动技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 9, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 4, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 9, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 9, 0, 0) --PT能量
        elseif SkillId == 7009040 then --PT启动技
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 10, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 5, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 10, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 10, 0, 0) --PT能量
        elseif SkillId == 7009041 then --超combo1
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 11, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 6, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 11, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 11, 0, 0) --PT能量
        elseif SkillId == 7009042 then --超combo2
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 12, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 7, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 12, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 12, 0, 0) --PT能量
        elseif SkillId == 7009043 then --超combo3
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 13, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 8, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 13, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 13, 0, 0) --PT能量
        elseif SkillId == 7009044 then --超combo4
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009557, 14, 0, 0) --重击1能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009559, 9, 0, 0) --重击2能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009560, 14, 0, 0) --必杀能量
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009752, 14, 0, 0) --PT能量
        elseif SkillId == 7009046 then --PT合击队友技
        end
    end
end

--换人之后触发
---@param outNpcUUID number
---@param inNpcUUID number
---@param keyId number
---@param switchContext table
---@return nil
function XCharR3luxiya:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)
    if outNpcUUID == self._uuid then -- 新增：自身离场
        if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009040, 0, 0, 0) --隐藏二阶段表现
        end
    end
    if inNpcUUID == self._uuid then -- 新增：自身入场
        _chargeNumber = 0
        if self._proxy:CheckBuffByKind(self._uuid, 7009011) then --如果还在二阶段
            self:Apply2jieduanMagics()
        end
        if self._proxy:Haru2GetPTState() > 2 then --如果处于PT内
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009011, 0, 0, 0)
        end
    end
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return nil
function XCharR3luxiya:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if eventName == "SeverGo" then
        self:SeverGo()
    elseif eventName == "SeverEnd" then
        self:SeverEnd()
    elseif eventName == "Switch7009050" then
        self:SwitchSever()
    elseif eventName == "Switch7009051" then
        self:SwitchSever2()
    elseif eventName == "Switch7009052" then
        self:SwitchSever3()
    elseif eventName == "Switch7009053" then
        self:SwitchSever4()
    elseif eventName == "ActiveFullChainEndSkill" then
        self._proxy:AbortAction(self._uuid, true)
        self:TrySetSkillTarget()
        self._proxy:CastAction(self._uuid, 7009113)
    elseif eventName == "SeverOn" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009049, 0, 0, 0) --添加斩切可使用标记
        self._proxy:SetSkillGroup(self._uuid, Ball2, 700912)
        _severTargetUid = launcher
    elseif eventName == "SeverOff" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009050, 0, 0, 0) --删除斩切可使用标记
        self._proxy:SetSkillGroup(self._uuid, Ball2, 700904)
    elseif eventName == "ChargeSkillGo" then
        self:ChargeSkill()
    elseif eventName == "SuperQteEnd" then
        self._proxy:Haru2SetSuperQteStateOptimise(self._uuid, EHaru2SuperQteState.End)
    end

    if launcher ~= self._uuid or not self:IsSuperQteEvent(eventName) then
        return
    end

    if eventName == SUPER_QTE_EVENT_PREPARE then
        self:TrySetSuperQteState(Prepare)
    elseif eventName == SUPER_QTE_EVENT_ACTIVATE then
        self:TrySetSuperQteState(Activate)
    elseif eventName == SUPER_QTE_EVENT_COUNT_DOWN then
        self:TrySetSuperQteState(CountDown)
    end
end

--斩切目标进入瞄准后触发
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param boneName string
---@param lockTargetUID number
---@return nil
function XCharR3luxiya:OnSeverAttackAimTargetEnter(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    Base.OnSeverAttackAimTargetEnter(self, npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009471, 0, 0, 0) --添加瞄准对准特效
    self._proxy:CastActionToSearchTarget(self._uuid, 7009048, lockTargetUID)
end

--准心移出弱点范围事件
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param boneName string
---@param lockTargetUID number
---@return nil
function XCharR3luxiya:OnSeverAttackAimTargetExit(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    Base.OnSeverAttackAimTargetExit(self, npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
    self._proxy:RemoveBuff(self._uuid, 7009471)
end

--退出技能事件
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort number
---@return nil
function XCharR3luxiya:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
end

--PT评分变化事件
---@param oldRank number
---@param newState number
---@return nil
function XCharR3luxiya:Haru2OnPTRankChangeAfter(oldRank, newState)
    Base.Haru2OnPTRankChangeAfter(self, oldRank, newState)
    if newState == 5 then
        self._proxy:SetSkillGroup(self._uuid, 4, 700913)
    elseif oldRank == 5 and newState ~= 5 then
        self._proxy:SetSkillGroup(self._uuid, 4, 700907)
    end
end

--PT状态变化事件
---@param playerUUID number
---@param prevState EHaru2PTState
---@param nextState EHaru2PTState
---@return nil
function XCharR3luxiya:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
    Base.OnPowerTimeStateChanged(self, playerUUID, prevState, nextState)
    if nextState == EHaru2PTState.End then
        self._proxy:RemoveBuff(self._uuid, 7009468) --移除PT领域特效
        self._proxy:SetSkillGroup(self._uuid, 4, 700907) --还原必杀技能组
    end
end

---@return nil
function XCharR3luxiya:OnEnterJumpWeaponHide()
    --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self._uuid)
end

---@return nil
function XCharR3luxiya:OnExitJumpWeaponShow() -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self._uuid)
end

---@param missileUUID number
---@return nil
function XCharR3luxiya:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)

    local _, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local magicMap = self:GetDynamicEnergyMagics(templateId)
    magicMap = magicMap and magicMap[self:GetSrcPhase(missileUUID)]
    if not magicMap then
        return
    end
    return self:AddDynamicEnergyMissile(missileUUID, templateId)
end

---@param missileUUID number
---@return nil
function XCharR3luxiya:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    return self:RemoveDynamicEnergyMissile(missileUUID)
end

---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
---@return nil
function XCharR3luxiya:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)

    local uuid = self._uuid
    if launcherNpcUUID ~= uuid then
        return
    end

    if not self._dynamicEnergyMissileList[missileUUID] then
        return
    end
    self:RemoveDynamicEnergyMissile(missileUUID)

    local _, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local magics = self:GetDynamicEnergyMagics(templateId)[self:GetSrcPhase(missileUUID)]
    if not magics then
        return
    end
    for _, magicId in ipairs(magics) do
        self._proxy:ApplyMagic(uuid, uuid, magicId, 0, 0, 0)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XCharR3luxiya:Update(dt)
    Base.Update(self, dt)
    local axisX, axisY = 0, 0
    local isTry, stickX, stickY = self._proxy:TryGetQueryStickAxisOptimise()
    axisX, axisY = stickX, stickY
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local endX, endY, endZ = axisX * 2 + positionX, positionY, axisY * 2 + positionZ
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    local isSkill, skillTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local ISG, height = self._proxy:GetGroundDistOptimise(positionX, positionY, positionZ, 20)

    --蓄力斩每帧消球
    self:UpdateConsumeChargeBalls(dt)
    --斩切领域、镜头消除保底
    self:DeleteSeverFX()
    --判断替换单重击技能组
    self:GetAttackHighlightGroup(137, Attack, 700901, 700914)
    --判断替换为强普+重击技能组
    self:GetSuperEXAttackGroup(137, Attack, 700906, 700917)
    --自动回球
    self:UpdateAddBallTimer(dt)

    --持续判断是否空中受击时点击闪避按键（点了就放空中后闪
    if self._proxy:IsKeyDown(Dodge) and self._proxy:GetLocalPlayerNpcId() == self._uuid and self._proxy:CheckNpcAction(self._uuid, BeHit) and self._proxy:CheckNpcOnAir(self._uuid) then
        self._proxy:CastSkillActionNotCheck(self._uuid, 7009009, 0, 0)
    end

    --普攻空中连段标记
    if not self._proxy:CheckNpcOnAir(self._uuid) then
        -- 地面仅在存在 7009054 连段标记时添加 7009056，避免每帧空清理。
        if self._proxy:CheckBuffByKind(self._uuid, 7009054) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009056, 0, 0, 0)
        end

        -- 地面仅在存在 7009055 连段标记时添加 7009057，避免每帧空清理。
        if self._proxy:CheckBuffByKind(self._uuid, 7009055) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7009057, 0, 0, 0)
        end
    end

    --高度标识
    if height >= 1.6 and height < 3.5 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009059, 0, 0, 0)
    elseif height >= 3.5 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009058, 0, 0, 0)
    elseif height < 1.6 then
        self._proxy:RemoveBuff(self._uuid, 7009058)
        self._proxy:RemoveBuff(self._uuid, 7009059)
    end

    --Pt内保持2阶段
    if self._proxy:Haru2GetPTState() > 2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009011, 0, 0, 0)
    end

    --强普空中动作自动连播
    if self._proxy:CheckBuffByKind(self._uuid, 7009008) then
        if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
            -- 有目标释放
            self._proxy:CastActionToTarget(self._uuid, 7009017, targetId2)
        else
            -- 无目标释放
            self._proxy:CastAction(self._uuid, 7009017)
        end
    end
    --去掉二阶段连砍镜头
    if self._proxy:CheckNpcCurrentAction(self._uuid, 7009023) or self._proxy:CheckNpcCurrentAction(self._uuid, 7009024) or self._proxy:CheckNpcCurrentAction(self._uuid, 7009025) then
    else
        self._proxy:RemoveBuff(self._uuid, 7009442)
        self._proxy:RemoveBuff(self._uuid, 7009443)
        self._proxy:RemoveBuff(self._uuid, 7009255)
        self._proxy:RemoveBuff(self._uuid, 7009256)
    end
    --技能1空中摇杆移动部分
    if self._proxy:CheckBuffByKind(self._uuid, 7009005) then
        self._proxy:SetNpcPositionOptimise(self._uuid, endX, endY, endZ, false)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009006, 0, 0, 0)
    end

    --监听地空状态替换闪避技能组
    self:RefreshDodgeSkillGroup()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
--二阶段效果
---@return nil
function XCharR3luxiya:Apply2jieduanMagics()
    if not self._proxy:IsNpcBackState(self._uuid) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009010, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009013, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009014, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009015, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009016, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009017, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009018, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009019, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009418, 0, 0, 0)
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009501, 0, 0, 0)
    self._proxy:SetHaru2PortraitHeavyEnergyAttributeOptimise(self._uuid, 48)
end

--退出二阶段效果
---@return nil
function XCharR3luxiya:ApplyOut2jieduanMagic()
    _chargeNumber = 0
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009001, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009460, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009500, 0, 0, 0)
    self._proxy:RemoveBuff(self._uuid, 7009010)
    self._proxy:RemoveBuff(self._uuid, 7009013)
    self._proxy:RemoveBuff(self._uuid, 7009014)
    self._proxy:RemoveBuff(self._uuid, 7009015)
    self._proxy:RemoveBuff(self._uuid, 7009501)
    self._phase = 1
    self:ResetCurPhaseStartCastId()
    self._proxy:SetHaru2PortraitHeavyEnergyAttributeOptimise(self._uuid, 137)
end

--幻影剑出现特效
---@return nil
function XCharR3luxiya:ApplyHuanyingjianchuxianMagics()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009016, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009017, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009018, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009019, 0, 0, 0)
end

--自动回球
---@return nil
function XCharR3luxiya:ApplyhuiqiuMagics()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009512, 0, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009513, 0, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009514, 0, 0, 4)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009515, 0, 0, 4)
end

--初始化
---@return nil
function XCharR3luxiya:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(NpcCounterSuccess, self._uuid) --注册反击
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) --注册伤害前事件
    self._proxy:RegisterEvent(NpcSkillActionKeyframeSendEvent) -- 注册帧事件内发送事件执行
    self._proxy:RegisterEvent(NpcWrestleStart) --注册角力开始事件
    self._proxy:RegisterEvent(NpcWrestlePursuit) --注册角力失败事件
    self._proxy:RegisterEvent(NpcWrestleReversal) --注册角力弹开事件
    self._proxy:RegisterEvent(NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(NpcCastActionBefore) --注册技能释放前事件
    self._proxy:RegisterEvent(NpcCastActionAfter) --注册技能释放后事件
    self._proxy:RegisterEvent(NpcAddBuff) --注册Npc添加buff事件
    self._proxy:RegisterEvent(NpcRemoveBuff) --注册Npc移除buff事件
    self._proxy:RegisterEvent(NpcExitAction) --注册退出技能事件
    self._proxy:RegisterEvent(NpcChangeProtector) --注册护盾变化事件
    self._proxy:RegisterEvent(SwitchChar) --注册换人完成事件
    self._proxy:RegisterEvent(Haru2PortraitClick) --注册点击头像事件
    self._proxy:RegisterEvent(SeverAttackAimTargetEnter) --注册斩切目标进入瞄准事件
    self._proxy:RegisterEvent(SeverAttackAimTargetExit) --注册斩切目标退出瞄准事件
    self._proxy:RegisterEvent(PtRateLevelChanged) --注册PT战斗评分等级变化事件
    self._proxy:RegisterEvent(PowerTimeStateChanged) --注册PT状态变化事件
    self._proxy:RegisterEvent(NpcDodge) --注册闪避事件
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)

    self._proxy:RegisterEvent(MissileCreate)
    self._proxy:RegisterEvent(MissileDead)
    self._proxy:RegisterEvent(MissileHit)
    self._proxy:RegisterEvent(CombatStateChange) --注册关卡入战UI开关状态
end

--自动回球计时
---@param dt number
---@return nil
function XCharR3luxiya:UpdateAddBallTimer(dt)
    self._addBallTimer = self._addBallTimer + dt

    while self._addBallTimer >= self._addBallInterval do
        self._addBallTimer = self._addBallTimer - self._addBallInterval

        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009526, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009527, 1, 0, 1)
    end
end

--斩切领域、镜头消除保底

---@return nil
function XCharR3luxiya:DeleteSeverFX()
    for _, skillId in ipairs(SEVER_SKILL_LIST) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, skillId) then
            return
        end
    end
    -- 非斩切技能期间，仅在领域特效 7009482 存在时添加 7009483，避免反复空清理。
    if self._proxy:CheckBuffByKind(self._uuid, 7009482) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009483, 0, 0, 0)
    end

    -- 仅在镜头偏转 Buff 存在时移除，避免每帧发起无效移除。
    if self._proxy:CheckBuffByKind(self._uuid, 7009476) then
        self._proxy:RemoveBuff(self._uuid, 7009476)
    end

    -- 仅在镜头旋转 Buff 存在时移除，避免每帧发起无效移除。
    if self._proxy:CheckBuffByKind(self._uuid, 7009477) then
        self._proxy:RemoveBuff(self._uuid, 7009477)
    end
end

--替换单重击技能组
---@param atrNum number
---@param groupKeyID number
---@param groupIDOld number
---@param groupIDNew number
---@return nil
function XCharR3luxiya:GetAttackHighlightGroup(atrNum, groupKeyID, groupIDOld, groupIDNew)
    local param1 = self._proxy:GetNpcAttribValueOptimise(self._uuid, atrNum)
    local param2 = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, atrNum)
    if not self._proxy:CheckBuffByKind(self._uuid, 7009047) and not self._proxy:CheckBuffByKind(self._uuid, 7009007) then
        if param1 == param2 then
            self._proxy:SetSkillGroup(self._uuid, groupKeyID, groupIDNew)
        elseif param1 < param2 then
            self._proxy:SetSkillGroup(self._uuid, groupKeyID, groupIDOld)
        end
    end
end

--替换单重击+强普技能组
---@param atrNum number
---@param groupKeyID number
---@param groupIDOld number
---@param groupIDNew number
---@return nil
function XCharR3luxiya:GetSuperEXAttackGroup(atrNum, groupKeyID, groupIDOld, groupIDNew)
    local param1 = self._proxy:GetNpcAttribValueOptimise(self._uuid, atrNum)
    local param2 = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, atrNum)
    if self._proxy:CheckBuffByKind(self._uuid, 7009047) or self._proxy:CheckBuffByKind(self._uuid, 7009007) then
        if param1 == param2 then
            self._proxy:SetSkillGroup(self._uuid, groupKeyID, groupIDNew)
        elseif param1 < param2 then
            self._proxy:SetSkillGroup(self._uuid, groupKeyID, groupIDOld)
        end
    end
end

---@return nil
function XCharR3luxiya:StartConsumeChargeBalls()
    self._consumeBallActive = true
    self._consumeBallTimer = 0
    self._consumeRedBallCount = 0
    self._consumeBlueBallCount = 0
end

--停止消球并返回累消球数量

---@return number, number
function XCharR3luxiya:StopConsumeChargeBalls()
    self._consumeBallActive = false
    return self._consumeRedBallCount, self._consumeBlueBallCount
end

--每0.05秒执行消球
---@param dt number
---@return nil
function XCharR3luxiya:UpdateConsumeChargeBalls(dt)
    if not self._consumeBallActive then
        return
    end
    local totalConsumeCount = self._consumeRedBallCount + self._consumeBlueBallCount
    if totalConsumeCount >= MAX_CONSUME_CHARGE_BALL_COUNT then
        self:StopConsumeChargeBalls()
        return
    end

    self._consumeBallTimer = self._consumeBallTimer + dt
    if self._consumeBallTimer < self._consumeBallInterval then
        return
    end
    self._consumeBallTimer = self._consumeBallTimer - self._consumeBallInterval

    local redCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, 1)
    local blueCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, 2)

    if redCount <= 0 and blueCount <= 0 then
        self:StopConsumeChargeBalls()
        return
    end

    if blueCount > 0 and totalConsumeCount < MAX_CONSUME_CHARGE_BALL_COUNT then
        self:ConsumeOneChargeBall(false)
        totalConsumeCount = totalConsumeCount + 1
    end

    if redCount > 0 and totalConsumeCount < MAX_CONSUME_CHARGE_BALL_COUNT then
        self:ConsumeOneChargeBall(true)
        totalConsumeCount = totalConsumeCount + 1
    end
end

--蓄力斩消球并累计
---@param isRed boolean
---@return nil
function XCharR3luxiya:ConsumeOneChargeBall(isRed)
    if isRed then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009566, 0, 0, 0)
        self._consumeRedBallCount = self._consumeRedBallCount + 1
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009567, 0, 0, 0)
        self._consumeBlueBallCount = self._consumeBlueBallCount + 1
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009568, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009573, 2, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009754, 1, 0, 0)

    if self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009569, 0, 0, 0)
    elseif not self._proxy:CheckBuffByKind(self._uuid, 7009011) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009572, 2, 0, 0)
    end
end

---@return number, number
function XCharR3luxiya:GetHeightAndDistanceDiff()
    if _targetNpcUUID ~= nil and _targetNpcUUID ~= 0 and self._proxy:CheckNpc(_targetNpcUUID) then
        local _, selfPositionY = self._proxy:GetNpcPositionOptimise(self._uuid)
        local _, targetPositionY = self._proxy:GetNpcPositionOptimise(_targetNpcUUID)
        local heightDiff = targetPositionY - selfPositionY

        local distance = self._proxy:GetNpcDistance(self._uuid, _targetNpcUUID, true)
        return heightDiff, distance
    end
end

--找20米内敌人
---@return nil
function XCharR3luxiya:SearchNpc()
    local casterNpcUUID = self._proxy:GetLocalPlayerNpcId()
    local targetNpcUUID1 = self._proxy:SearchNpc( -- 新增
        casterNpcUUID, -- 新增
        Camp3, -- 新增
        Enemy, -- 新增
        20, -- 新增
        -1 -- 新增
    ) -- 新增

    local targetNpcUUID2 = self._proxy:SearchNpc( -- 新增
        casterNpcUUID, -- 新增
        Camp2, -- 新增
        Enemy, -- 新增
        20, -- 新增
        -1 -- 新增
    ) -- 新增

    if targetNpcUUID1 ~= nil and targetNpcUUID1 ~= 0 and self._proxy:CheckNpc(targetNpcUUID1) then -- 新增
        _targetNpcUUID = targetNpcUUID1 -- 新增：优先使用Camp3搜到的目标
    elseif targetNpcUUID2 ~= nil and targetNpcUUID2 ~= 0 and self._proxy:CheckNpc(targetNpcUUID2) then -- 新增
        _targetNpcUUID = targetNpcUUID2 -- 新增：Camp3没有目标时，使用Camp2搜到的目标
    end -- 新增
end

--开启斩切事件
---@return nil
function XCharR3luxiya:SeverGo()
    self._proxy:ActivateSeverAttackCamera(10000003, _severTargetUid, 0.7, 3, 0)
    self._proxy:SetNpcFocusTarget(self._uuid, _severTargetUid)
end

--关闭斩切瞄准、开启战斗镜头
---@return nil
function XCharR3luxiya:SeverEnd()
    self._proxy:RemoveBuff(self._uuid, 7009470)
    self._proxy:RemoveBuff(self._uuid, 7009471)
    self._proxy:DeactivateSeverAttackCamera()
end

--自动连播斩切攻击1
---@return nil
function XCharR3luxiya:SwitchSever()
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
        -- 有目标释放
        self._proxy:CastActionToTarget(self._uuid, 7009050, targetId2)
    else
        -- 无目标释放
        self._proxy:CastAction(self._uuid, 7009050)
    end
end

--自动连播斩切攻击2
---@return nil
function XCharR3luxiya:SwitchSever2()
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
        -- 有目标释放
        self._proxy:CastActionToTarget(self._uuid, 7009051, targetId2)
    else
        -- 无目标释放
        self._proxy:CastAction(self._uuid, 7009051)
    end
end

--自动连播斩切攻击3
---@return nil
function XCharR3luxiya:SwitchSever3()
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
        -- 有目标释放
        self._proxy:CastActionToTarget(self._uuid, 7009052, targetId2)
    else
        -- 无目标释放
        self._proxy:CastAction(self._uuid, 7009052)
    end
end

--自动连播斩切终结
---@return nil
function XCharR3luxiya:SwitchSever4()
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
        -- 有目标释放
        self._proxy:CastActionToTarget(self._uuid, 7009049, targetId2)
    else
        -- 无目标释放
        self._proxy:CastAction(self._uuid, 7009049)
    end
end

--自动连播蓄力斩
---@return nil
function XCharR3luxiya:ChargeSkill()
    local targetId1, targetId2 = self._proxy:GetLockTarget()
    if targetId1 ~= nil and targetId1 ~= 0 and targetId2 ~= nil and targetId2 ~= 0 and self._proxy:CheckNpc(targetId2) then -- 新增：有有效目标
        -- 有目标释放
        self._proxy:CastActionToTarget(self._uuid, 7009053, targetId2)
    else
        -- 无目标释放
        self._proxy:CastAction(self._uuid, 7009053)
    end
end

---@param eventName string
---@return boolean
function XCharR3luxiya:IsSuperQteEvent(eventName)
    return eventName == SUPER_QTE_EVENT_PREPARE or eventName == SUPER_QTE_EVENT_ACTIVATE or eventName == SUPER_QTE_EVENT_COUNT_DOWN
end

--替换为强普技能组
---@return nil
function XCharR3luxiya:RefreshHeavyAttackSkillGroup()
    self._proxy:SetSkillGroup(self._uuid, Attack, 700906)
end

--替换为普攻技能组
---@return nil
function XCharR3luxiya:RefreshAttackSkillGroup()
    self._proxy:SetSkillGroup(self._uuid, Attack, 700901)
end

--修改闪避技能组
---@return nil
function XCharR3luxiya:RefreshDodgeSkillGroup()
    if self._proxy:CheckNpcOnAir(self._uuid) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009051, 0, 0, 0)
        if self._proxy:CheckBuffByKind(self._uuid, 7009028) then
            self._proxy:SetSkillGroup(self._uuid, Dodge, 700916)
        else
            self._proxy:SetSkillGroup(self._uuid, Dodge, 700902)
        end
    else
        self._proxy:RemoveBuff(self._uuid, 7009051)
        if self._proxy:CheckBuffByKind(self._uuid, 7009028) then
            self._proxy:SetSkillGroup(self._uuid, Dodge, 700915)
        else
            self._proxy:SetSkillGroup(self._uuid, Dodge, 700911)
        end
    end
end

---@param state number
---@return nil
function XCharR3luxiya:TrySetSuperQteState(state)
    local success = self._proxy:Haru2SetSuperQteStateOptimise(self._uuid, state)
    if not success then
        self._proxy:Haru2SetSuperQteStateOptimise(self._uuid, EHaru2SuperQteState.End)
    end
end

---@return nil
function XCharR3luxiya:ResetCurPhaseStartCastId()
    local list = self._curPhaseStartCastId
    local proxy = self._proxy
    local uuid = self._uuid
    for _, actionId in ipairs(DYNAMIC_ENERGY_ACTIONS) do
        list[actionId] = proxy:GetNpcSkillActionCastId(uuid, actionId)
    end
end

---@param missileTemplateId number
---@return table<number, number[]>|nil
function XCharR3luxiya:GetDynamicEnergyMagics(missileTemplateId)
    return DYNAMIC_ENERGY_MISSILE_MAGICS[missileTemplateId]
end

---@param missileUUID number
---@return number
function XCharR3luxiya:GetSrcPhase(missileUUID)
    local _, actionId, castId = self._proxy:GetMissileActionId(missileUUID)

    local curPhaseStartId = self._curPhaseStartCastId[actionId]
    if not curPhaseStartId then
        local _, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
        Error("XCharR3luxiya GetSrcPhase Error: Unknown Action Id " .. tostring(actionId) .. ", Missile UUID " .. tostring(missileUUID) .. ", Template ID" .. tostring(templateId))
        return 0
    end

    local curPhase = self._phase
    if castId >= curPhaseStartId then
        return curPhase
    end
    if curPhase == 1 then
        return 2
    else
        return 1
    end
end

---@param missileUUID number
---@param templateId number
---@return nil
function XCharR3luxiya:AddDynamicEnergyMissile(missileUUID, templateId)
    self._dynamicEnergyMissileList[missileUUID] = true
end

---@param missileUUID number
---@return nil
function XCharR3luxiya:RemoveDynamicEnergyMissile(missileUUID)
    if not self._dynamicEnergyMissileList[missileUUID] then
        return
    end
    self._dynamicEnergyMissileList[missileUUID] = nil
end

return XCharR3luxiya
