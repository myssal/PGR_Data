--v1
local Base = require("Character/Char_8005")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local RelinkStateMachine = require("Tools/StateMachine/RelinkStateMachine")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9021Config")

---复用教学版白龙：9001保留旧教学状态机，9021由关卡控制技能与真实OD。
---@class XChar8006 : XFightBase
---@field _wrestle2Id number
local XChar8006 = XDlcScriptManager.RegCharScript(8006, "XChar8006", Base)

-- 初始化白龙系统；9021读取普通进攻间隔及动作集合，默认空轴，9001保留旧教学状态机。
---@param isGainControl boolean
---@return nil
function XChar8006:ScriptInit(isGainControl)
    self._wrestle2Id = 800501
    self._isTutorial9021 = self._proxy:GetCurrentLevelId() == 9021
    if self._isTutorial9021 then
        self._tutorialCfg = TutorialConfig.New()
        self._tutorialNormalAI = false
        self._tutorialAttackWait = 0
        self._tutorialNormalActions = {}
    end
    Base.ScriptInit(self, isGainControl)
    if self._isTutorial9021 then
        for _, entry in ipairs(self._tutorialCfg.BossNormalSkillSequence) do
            for _, skill in ipairs(self._skillGroup[entry[1]]) do
                self._tutorialNormalActions[skill[1]] = true
            end
        end
        self._enableSoftFury = false
        self._maxRectifyIrritation = math.maxinteger
        self._irritationSkills = {}
        self._proxy:SetNpcOverDriveActive(self._uuid, false)
        return
    end

    -- 定义特殊教学技能轴
    self._intendSkillSeqs = {
        [1] = {         -- 发呆技能表
            [1] = {
            },
            [2] = {
                {1, 0},     -- OD吼
            }
        },
        [2] = {         -- 普攻技能表
            [1] = {
                {28, 0},
                {3, 0},
                {4, 0},
                {15, 0},
                {7, 0},
            },
            [2] = {
                {1, 0},     -- OD吼
            }
        },
        [3] = {         -- 普攻+弹刀技能表 -> 转OD
            [1] = {
                {24, 0},    -- 黄圈左扫(50%) or 黄圈右扫(50%)
                {3, 0},     -- 二连前咬
                {4, 0},     -- 右扫爪+拍地板
                {11, 0},    -- 左刺
                {28, 0},    -- 小挥爪
            },
            [2] = {
                {1, 0},     -- OD吼
                {9, 0},     -- 龙车
                {12, 0},    -- 左右刺
                {30, 0},    -- 全场三连喷火
                {14, 0},    -- 浮游炮射击
                {16, 0},    -- 大喷火
                {21, 0},    -- ！多人弹刀技能！
                {28, 0},    -- 小挥爪
                {10, 0.5}   -- 黄圈扫+砸地
            }
        }
    }

    self._skillSeqLoopKeys = {
        [1] = 1,
        [2] = 2,
        [3] = 3
    }

    -- 禁止白龙软狂暴机制
    self._enableSoftFury = false

    -- 禁止白龙使用强制释放技能
    self._maxRectifyIrritation = math.maxinteger
    self._irritationSkills = {}

    -- 白龙入场语音magic设置
    self._cvMagics.EnterScene = 8005755

    -- 创建教学关状态机
    self._tutorialSM = RelinkStateMachine.New("教学关状态机")

    -- 定义教学关状态
    self._tutorialSMStates = {
        NoSkill = 0,
        CommonSkill = 1,
        CommonAndParrySkill = 2,
        OD = 3
    }

    -- 定义教学关触发器
    self._tutorialSMTriggers = {
        ToCommonSkill = 0,
        ToCommonAndParrySkill = 1,
        ToOD = 2
    }

    self._enterNoSkill = function()
        self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, 1)
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        self._curSkillSeq = self._intendSkillSeqs[1][1]
        self:RefreshSkillCD(false)
    end
    self._enterCommonSkill = function()
        self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, 2)
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        self._curSkillSeq = self._intendSkillSeqs[2][1]
        self:RefreshSkillCD(false)
    end
    self._enterCommonAndParrySkill = function()
        self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, 3)
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        self._curSkillSeq = self._intendSkillSeqs[3][1]
        self:RefreshSkillCD(false)
    end

    -- 添加状态
    self._tutorialSM:AddState(self._tutorialSMStates.NoSkill, "无技能教学阶段",  self._enterNoSkill, nil, nil, math.huge)
    self._tutorialSM:AddState(self._tutorialSMStates.CommonSkill, "普攻教学阶段", self._enterCommonSkill, nil, nil, math.huge)
    self._tutorialSM:AddState(self._tutorialSMStates.CommonAndParrySkill, "弹刀教学阶段", self._enterCommonAndParrySkill, nil, nil, math.huge)
    self._tutorialSM:AddState(self._tutorialSMStates.OD, "OD教学阶段", nil, nil, nil, math.huge)

    -- 添加触发器
    for k, v in pairs(self._tutorialSMTriggers) do
        self._tutorialSM:AddTrigger(v)
    end

    -- 添加转换
    self._noSkillToCommonSkill = function()
        return self._tutorialSM:CheckTrigger(self._tutorialSMTriggers.ToCommonSkill)
    end
    self._commonSkillToCommonAndParrySkill = function()
        return self._tutorialSM:CheckTrigger(self._tutorialSMTriggers.ToCommonAndParrySkill)
    end
    self._commonAndParrySkillToOD = function()
        return self._tutorialSM:CheckTrigger(self._tutorialSMTriggers.ToOD)
    end

    self._tutorialSM:AddTransition(self._tutorialSMStates.NoSkill, self._tutorialSMStates.CommonSkill, 0, self._noSkillToCommonSkill, 0, 0)
    self._tutorialSM:AddTransition(self._tutorialSMStates.CommonSkill, self._tutorialSMStates.CommonAndParrySkill, 0, self._commonSkillToCommonAndParrySkill, 0, 0)
    self._tutorialSM:AddTransition(self._tutorialSMStates.CommonAndParrySkill, self._tutorialSMStates.OD, 0, self._commonAndParrySkillToOD, 0, 0)

    -- 激活状态机
    self._tutorialSM:Activate()

    -- 定制进入普通的条件
    self._enterNormal = function()
        if self._tutorialSM:GetCurStateId() ~= self._tutorialSMStates.OD then
            return
        end

        -- 不刷新大轴，仅确保重置技能索引和CD
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        self._curSkillSeq = self._intendSkillSeqs[3][1]
        self:RefreshSkillCD(false)
    end
    local fightNormalState = self._fightSM:GetState(Base.EFightState.Normal)
    if fightNormalState ~= nil then
        fightNormalState.enter = self._enterNormal
    end

    -- 为战斗状态机定制转换条件（只有3阶，也就是放普攻和弹刀技能的时候才能进入OD，否则不允许进入）
    self._normalToOD = function()
        return (self._tutorialSM:GetCurStateId() == self._tutorialSMStates.OD) and
                (self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.OverDrive) >= self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.OverDrive))
    end
    self._fightSM:SetTransition(Base.EFightState.Normal, 0, self._normalToOD, 0, 0)

    -- 取消交互QTE修正
    self._enableQTEInteractFix = false
end

---@param dt number @ delta time
-- 9021按关卡开关更新原生AI；OD期间清零教学间隔并继续原生状态更新，9001保留原时序。
function XChar8006:Update(dt)
    if self._isTutorial9021 then
        self:UpdateTutorialNormalAI()
        if self._proxy:GetNpcOverDriveState(self._uuid) == ENpcOverDriveState.OverDrive then
            self._tutorialAttackWait = 0
        else
            self._tutorialAttackWait = math.max(0, self._tutorialAttackWait - dt)
        end
    end
    Base.Update(self, dt)
    if not self._isTutorial9021 then
        self._tutorialSM:Update(dt)
    end
end

-- 9021按关卡开关启停普通技能轴，开启时恢复原生AI标记；普通与OD共用小技能列表，禁止自主OD技能。
function XChar8006:UpdateTutorialNormalAI()
    local key = self._tutorialCfg.Memory.BossNormalAI
    local enabled = self._proxy:CheckLevelMemoryInt(key) and self._proxy:GetLevelMemoryInt(key) == 1
    if enabled == self._tutorialNormalAI then return end
    self._tutorialNormalAI = enabled
    if enabled then
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
        local sequence = self._tutorialCfg.BossNormalSkillSequence
        self._intendSkillSeqs = { { sequence, sequence } }
        self._skillSeqLoopKeys = { 1 }
        self._curSkillSeq = sequence
        self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, 1)
    else
        self._intendSkillSeqs = {}
        self._skillSeqLoopKeys = {}
        self._curSkillSeq = nil
        self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, 0)
    end
    self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
    self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
    self:RefreshSkillCD(false)
end

---@param eventType number
---@param eventArgs userdata
function XChar8006:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar8006:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

-- 9021普通态间隔内阻止选招，OD态忽略该间隔；保留公共技能筛选和9001旧教学QTE修正。
function XChar8006:CustomSelectSkillLogic()
    if self._isTutorial9021 then
        if self._proxy:GetNpcOverDriveState(self._uuid) ~= ENpcOverDriveState.OverDrive
            and self._tutorialAttackWait > 0 then return true end
        return Base.CustomSelectSkillLogic(self)
    end
    Base.CustomSelectSkillLogic(self)

    if self._proxy:CheckBuffByKind(self._uuid, 8005974) then
        local isSuccess = self._proxy:CastAction(self._uuid, 8005518)
        if isSuccess then
            -- 成功释放后，移除该效果
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005975, 1)
        end
    end
end

-- 普通态小技能退出后留间隔，OD态不加间隔；教学喷火退出恢复原生AI及关卡开关，后续自然选招。
function XChar8006:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._isTutorial9021 and launcherId == self._uuid and skillId == self._tutorialCfg.Action.BossFire then
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
        self._proxy:SetLevelMemoryInt(self._tutorialCfg.Memory.BossNormalAI, 1)
    end
    if self._isTutorial9021 and launcherId == self._uuid and self._tutorialNormalActions[skillId] then
        self._tutorialAttackWait = self._proxy:GetNpcOverDriveState(self._uuid) == ENpcOverDriveState.OverDrive
            and 0 or self._tutorialCfg.BossNormalAttackInterval
    end
end

-- 处理公共Buff；9001响应原教学阶段Buff，9021由关卡记忆阶段控制。
function XChar8006:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._isTutorial9021 or npcUUID ~= self._uuid then return end

    if buffId == 8005962 then
        self._tutorialSM:SetTrigger(self._tutorialSMTriggers.ToCommonSkill)
    end

    if buffId == 8005963 then
        self._tutorialSM:SetTrigger(self._tutorialSMTriggers.ToCommonAndParrySkill)
    end

    if buffId == 8005964 then
        self._tutorialSM:SetTrigger(self._tutorialSMTriggers.ToOD)
    end
end

-- 仅存在旧教学状态机时执行其销毁，再交给公共白龙回收。
function XChar8006:Terminate()
    if self._tutorialSM then self._tutorialSM:Terminate() end

    Base.Terminate(self)
end
--endregion



-- 保留原技能定义；9021清空自主技能轴与循环键，避免常规白龙技能插入教学。
function XChar8006:InitCoreCombatSkillCastSystem()
    Base.InitCoreCombatSkillCastSystem(self)
    if self._isTutorial9021 then
        self._intendSkillSeqs = {}
        self._skillSeqLoopKeys = {}
    end
end

-- 保留原战斗状态机；9021收到真实OD状态后直接转换，跳过常规弹刀链前置。
function XChar8006:InitFightStateMachine()
    Base.InitFightStateMachine(self)
    if self._isTutorial9021 then
        self._fightSM:SetTransition(Base.EFightState.Normal, 0, function()
            return self._proxy:GetNpcOverDriveState(self._uuid) == ENpcOverDriveState.OverDrive
        end, 0, 0)
    end
end

-- 9021锁血归关卡所有，不让常规技能保底按当前动作移除；其他技能保护及9001沿用父实现。
function XChar8006:ProtectComboSkill(curActionId, buffTemplateId, removeBuffTemplateId, actionIds, onlyCareRemove)
    if self._isTutorial9021 and buffTemplateId == self._tutorialCfg.Magic.LockLife then return end
    Base.ProtectComboSkill(self, curActionId, buffTemplateId, removeBuffTemplateId, actionIds, onlyCareRemove)
end

-- 9021技能退出只解锁其他战斗状态，保留关卡锁血；最终碎镜由关卡FinishBoss直接解锁并击杀。
function XChar8006:UnlockGameplayState(overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
    if self._isTutorial9021 then health = false end
    Base.UnlockGameplayState(self, overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
end

-- 9021FC衔接和领域内不因三人大招反复播放带后退位移的受击动作；伤害已结算，普通AI保持运行。
function XChar8006:CastUltraHitBySrcPos(srcId, isHeavy)
    if self._isTutorial9021 then
        local phase = self._proxy:GetLevelMemoryInt(self._tutorialCfg.Memory.Phase)
        if phase == self._tutorialCfg.Phase.Chain or phase == self._tutorialCfg.Phase.Field then return end
    end
    Base.CastUltraHitBySrcPos(self, srcId, isHeavy)
end

return XChar8006
