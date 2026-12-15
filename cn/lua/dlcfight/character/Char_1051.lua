--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

--- Relink-R5露西亚脚本
---@class XChar1051: XRelinkCharBase
---@field _canCastSkill boolean
---@field _useShenglong boolean
---@field _addDenglongBuff boolean
---@field _castJianqi boolean
---@field _attackButton number
---@field _jianqiSkillGroup table
---@field _denglongExSkillGroup table
---@field _jianqiCounter number
---@field _skillExId table
---@field _limitSkillId number
---@field _juheXuli number
---@field _juheXuliSkillTypeTwo number
---@field _juheXuliSkill number
---@field _odachiIaidoStartSkill number
---@field _odachiIaidoLoopAction number
---@field _odachiIaidoFinishAction number
---@field _dodgeSkillGroupId number
---@field _odachiIaidoParryTargetNpcUuid number
---@field _isOdachiIaidoParryPending boolean
---@field _lunchId table
---@field _shouldRestoreWeaponState boolean
---@field _denglongX boolean
---@field _dodgeButtonCheck number
---@field _juhe2 boolean
---@field _firstJianqi boolean
---@field _skillThird number
---@field _canUseJianqi boolean
---@field _dodgeJianqi boolean
---@field _cameraOnRight boolean
---@field RandomInt number
---@field _gpJuhe boolean
---@field _counterSkill number
---@field _castDenglongX boolean
---@field _denglongXTimes number
---@field _useJianqi boolean
local XCharR5Lucia1 = XDlcScriptManager.RegCharScript(1051, "XChar1051", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local Enemy = ENpcTargetType.Enemy
local Camp2 = ENpcCampType.Camp2
local Attack = ENpcOperationKey.Attack
local Npc = ESkillTargetType.Npc
local pairs = pairs
local Ball3 = ENpcOperationKey.Ball3
local Ball1 = ENpcOperationKey.Ball1
local Revive = ENpcAction.Revive
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local format = string.format
local tostring = tostring
local Dodge = ENpcOperationKey.Dodge
local CommonJoystick = EFightUiType.CommonJoystick
local CommonControl = EFightUiType.CommonControl
local Ball2 = ENpcOperationKey.Ball2
local Ball4 = ENpcOperationKey.Ball4
local Focus = ENpcOperationKey.Focus
local Jump = ENpcOperationKey.Jump
local Move = ENpcOperationKey.Move
local ExSkill = ENpcOperationKey.ExSkill
local ipairs = ipairs

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local QTE_GROUND_RAY_DISTANCE = 200
local ODACHI_IAIDO_PARRY_SOURCE_ACTIONS = { [1051071] = true, [1051072] = true, [1051073] = true }
local ODACHI_IAIDO_PARRY_ACTION = 1051074
local ODACHI_IAIDO_PARRY_FINISH_ACTION = 1051076
local ODACHI_IAIDO_PARRY_END_EVENT_NAME = "odachiIaiParryEnd"
local SKILL2_SOURCE_SKILL_ID = 1051020
local SKILL2_COOLDOWN_MAGIC = 10511203
local SKILL2_PARRY_FINISH_ACTION = { Normal = 1051026, Backward = 1051025 }
local DODGE_IAIDO_PARRY_SOURCE_ACTIONS = { [1051021] = true, [1051022] = true, [1051023] = true }
local DODGE_IAIDO_PARRY_COST_MAGIC = 10512114
local MULTI_PARRY_ACTION = { DualBlade = 1051081, Odachi = 1051080 }
local ODACHI_STATE_BUFF = 10513101
local ODACHI_WINDOW_BUFFS = { 10519501, 10519502, 10519503, 1051028, 1051027, 1051026 }
local ODACHI_COUNTDOWN_CLEAR_MAGIC = 10513125
local RECONNECT_WEAPON_STATE = {
    DualBlade = { Layer = 0, Attack = 105101, Third = 105108, Jianqi = { 1051042, 1051041, 1051043, 1051045 }, Iaido = { 1051022, 1051025, 1051026 } },
    Odachi = { Layer = 1, Attack = 105102, Third = 105113, Jianqi = { 1051047, 1051046, 1051048, 1051049 }, Iaido = { 1051015, 1051075, 1051076 } },
}
local ODACHI_DENGLONG_COOLDOWN_MAGIC = 10516333
local ODACHI_UI_ON_MAGIC = 1051062
local ODACHI_UI_OFF_MAGIC = 1051061
local LV6_TALENT_MAGIC = { Core = 10519407, Damage = 10519408, CooldownRefund = 10519409 }
local LV6_RUNTIME_MAGIC = { CooldownRefund = 10519508 }
local BLOCK_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Block }
local PRECISE_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Block_Precise }
local NORMAL_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Block_Normal }
local MULTI_INTERACT_TAGS = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
-- 设置登龙伤害表（用于核心插件）
XCharR5Lucia1.DenglongDmgTbl = {
    [10516010] = true,
    [10516101] = true,
    [10516105] = true,
    [10516201] = true,
    [10516205] = true,
    [10516310] = true,
    [10516314] = true,
    [10516401] = true,
    [10516410] = true,
}
XCharR5Lucia1.DenglongEquipDmgTbl = {
    [10516010] = true,
    [10516101] = true,
    [10516105] = true,
    [10516201] = true,
    [10516205] = true,
    [10516310] = true,
    [10516314] = true,
    [10516401] = true,
    [10516410] = true,
    [10511015] = true,
    [10511025] = true,
}
-- 设置剑气伤害(用于核心插件)
XCharR5Lucia1.JianqiDmgTbl = { [10514101] = true, [10514601] = true }
local UI_CONTROL = {
    On = 100, -- 全开
    Off = 10, -- 全关
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XCharR5Lucia1:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._canCastSkill = false
    self._useShenglong = false
    self._addDenglongBuff = true
    self._castJianqi = false
    -- 设置技能按键
    self._attackButton = 105101

    -- 设置小太刀剑气技能组
    self._jianqiSkillGroup = {}
    self._jianqiSkillGroup[1] = 1051042
    self._jianqiSkillGroup[2] = 1051041
    self._jianqiSkillGroup[3] = 1051043
    self._jianqiSkillGroup[4] = 1051045

    -- 设置跃升登龙技能组
    self._denglongExSkillGroup = {}
    self._denglongExSkillGroup[1] = 1051064
    self._denglongExSkillGroup[2] = 1051065
    self._denglongExSkillGroup[3] = 1051066
    self._denglongExSkillGroup[4] = 1051067
    self._denglongExSkillGroup[5] = 1051068

    -- 设置剑气技能计数器
    self._jianqiCounter = 0
    self._canCastSkill = false
    -- 设置大太刀技能组
    self._skillExId = {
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
    -- 设置闪避技能组

    -- 初始化登龙值
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1051001, 1, 0, 0)
    -- 初始化大太刀buff初始能量值
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10513122, 1, 0, 0)
    -- 初始化UI状态
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1051061, 1, 0, 0)

    if not isGainControl then
        -- 设置小太刀标记
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001, 1, 0, 0)
    end

    -- 注册技能事件
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid) -- 注册技能事件
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) -- 注册伤害前事件

    -- 设置极限技ID
    self._limitSkillId = 1051096

    -- 设置居合技能ID
    self._juheXuli = 1051022
    self._juheXuliSkillTypeTwo = 1051025
    self._juheXuliSkill = 1051026
    -- 大太刀长按闪避居合动作链。
    self._odachiIaidoStartSkill = 1051071
    self._odachiIaidoLoopAction = 1051072
    self._odachiIaidoFinishAction = 1051075
    self._dodgeSkillGroupId = 105105
    self._odachiIaidoParryTargetNpcUuid = 0
    self._isOdachiIaidoParryPending = false

    -- 设置核心插件子弹发射ID
    self._lunchId = {}
    self._lunchId[1] = 10511011
    self._lunchId[2] = 10511012
    self._lunchId[3] = 10511013
    self._lunchId[4] = 10511014

    -- 重获主控后在首帧区分自己的角色与托管角色，只重置前者。
    self._shouldRestoreWeaponState = isGainControl == true
    if not isGainControl and self._proxy:CheckBuffByKind(self._uuid, ODACHI_STATE_BUFF) then
        self:RestoreWeaponState()
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_UI_ON_MAGIC, 0, 0, 0)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

-- 技能释放前事件
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function XCharR5Lucia1:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort) -- 基类的逻辑

    if LauncherId == self._uuid then
        -- 移除顿帧影响
        self._proxy:RemoveBuff(self._uuid, 10510507)
        -- 剑气状态管理
        if SkillId ~= 1051040 and SkillId ~= 1051041 and SkillId ~= 1051042 and SkillId ~= 1051043 and SkillId ~= 1051044 and SkillId ~= 1051045 and SkillId ~= 1051046 and SkillId ~= 1051047 and SkillId ~= 1051048 and SkillId ~= 1051049 then
            if self._proxy:CheckBuffByKind(self._uuid, 10514001) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101, 0, 0, 0)
            end
        end

        if SkillId == 1051061 or SkillId == 1051060 then
            self._canCastSkill = true
            self._useShenglong = true
        end

        if SkillId == 1051063 then
            if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                self._denglongX = true
            end
        end

        if SkillId == 1051068 then
            self._useShenglong = false
            self._denglongX = false
        end

        if SkillId == 1051092 or SkillId == 1051093 then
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
            local locktaregetid, npcid = self._proxy:GetLockTarget() -- 转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
            local cameraAngle = self._proxy:GetCameraPosInfoOptimise(self._uuid, npcid)
            if cameraAngle <= 180 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519210, 0, 0, 0)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519209, 0, 0, 0)
            end
        end
        -- 剑气双镜头
        if SkillId == 1051041 or SkillId == 1051046 then
            local locktaregetid, npcid = self._proxy:GetLockTarget() -- 转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
            local cameraAngle = self._proxy:GetCameraPosInfoOptimise(self._uuid, npcid)
            if cameraAngle <= 180 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519210, 0, 0, 0)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10519209, 0, 0, 0)
            end
        end

        if SkillId == 1051021 or SkillId == self._odachiIaidoStartSkill then
            self._dodgeButtonCheck = self._proxy:GetSkillGroupLastHitId(self._uuid, self._dodgeSkillGroupId)
        end

        if SkillId == 1051025 then
            self._juhe2 = true
            local locktaregetid, npcid = self._proxy:GetLockTarget() -- 转换新索敌目标为npcuuid
            if npcid == 0 and locktaregetid == 0 then
                return
            end
        end

        if SkillId == 1051096 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051025, 0, 0, 0)
        end

        if self._proxy:CheckBuffByKind(self._uuid, 10511108) then
            -- 1技能可连段
            if SkillId ~= 1051011 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511109, 0, 0, 0)
            end
        end
        -- 如果释放技能不为弹刀反击QTE，则删除10518108标记buff
        if SkillId ~= 1051082 and SkillId ~= 1051083 then
            if not self._proxy:CheckBuffByKind(self._uuid, 10518108) then
                return
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10518113, 0, 0, 0)
        end
    end
end

-- 技能释放后事件
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbandt boolean
function XCharR5Lucia1:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbandt)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbandt) -- 基类的逻辑

    if LauncherId == self._uuid then
        -- 剑气第一剑自动连击
        if SkillId == 1051040 then
            self._firstJianqi = true
        end
        -- 播放CV
        if (SkillId == 1051060) or (SkillId == 1051061) then -- 登龙技能
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051052, 0, 0, 0)
        end
        if SkillId == 1051031 then -- 3技能拔刀
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051053, 0, 0, 0)
        end
        if SkillId == 1051091 then -- 必杀技能
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051054, 0, 0, 0)
        end
        if (SkillId == 1051011) or (SkillId == 1051026) then -- 小技能1 2
            local CVrandom = self._proxy:Random(0, 1)
            if CVrandom == 1 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051055, 0, 0, 0)
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051056, 0, 0, 0)
            end
        end
        if SkillId == 1051063 then -- 跃升登龙
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051057, 0, 0, 0)
        end

        if SkillId == 1051084 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000458, 0, 0, 0) -- 移除自身支援标记
            local npclist = self._proxy:GetNpcList()
            for _, npcuuid in pairs(npclist) do
                if npcuuid == 0 then
                    return
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000450) then -- 向角力中的角色发送角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000454, 0, 0, 0) -- 角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000456, 0, 0, 0) -- 移除角力接收方标记
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000452) and npcuuid ~= self._uuid then -- 向后续响应的角色发送终结标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000458, 0, 0, 0) -- 移除支援标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000453, 0, 0, 0) -- 施加终结标记
                end
                if self._proxy:CheckBuffByKind(npcuuid, 1000451) then -- 向角力中的怪物发送角力成功标记
                    self._proxy:ApplyMagic(self._uuid, npcuuid, 1000454, 0, 0, 0) -- 角力成功标记
                end
            end
        end

        --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
        --if SkillId == 1051096 then
        --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
        --end

        if SkillId ~= 1051027 and SkillId ~= 1051028 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10512702, 0, 0, 0)
        end
        -- 如果释放大太刀技能则添加拖尾特效
        if self._skillExId[SkillId] then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051027, 0, 0, 0)
        else
            if self._proxy:CheckBuffByKind(self._uuid, 1051027) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051028, 0, 0, 0)
            end
        end
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR5Lucia1:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    -- 判断自己
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == 10513101 then
        -- 大太刀 UI 随当前武器显示；二级天赋只控制属性 49 与派生效果。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_UI_ON_MAGIC, 0, 0, 0)
        -- 切换动画层
        self._proxy:SetNpcAnimationLayer(self._uuid, 1)
        -- 切换普攻按键
        self._attackButton = 105102
        self._skillThird = 105113
        -- 切换技能组按键
        self._proxy:SetSkillGroup(self._uuid, Attack, self._attackButton)
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillThird)
        -- 切入大太刀三技能组时，施放跃升登龙 5 秒 CD Magic。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_DENGLONG_COOLDOWN_MAGIC, 0, 0, 0)
        -- 切换剑气技能
        self._jianqiSkillGroup[1] = 1051047
        self._jianqiSkillGroup[2] = 1051046
        self._jianqiSkillGroup[3] = 1051048
        self._jianqiSkillGroup[4] = 1051049
        -- 切换居合技能
        self._juheXuli = 1051015
        self._juheXuliSkillTypeTwo = 1051075
        self._juheXuliSkill = 1051076
    end

    if buffId == 10514001 then
        self._canUseJianqi = true
        if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514108, 1, 0, 0)
            if self._proxy:CheckBuffByKind(self._uuid, 10519210) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10514111, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10514112, 1, 0, 0)
                return
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514113, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514114, 1, 0, 0)
            return
        end

        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514108, 1, 0, 0)
        if self._proxy:CheckBuffByKind(self._uuid, 10519210) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514106, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10514107, 1, 0, 0)
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514109, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10514110, 1, 0, 0)
    end
    -- 屏蔽普攻键
    if buffId == 10510706 then
        self._dodgeJianqi = true
        self._proxy:SetSkillGroup(self._uuid, Attack, 105114)
    end

    if buffId == 10519210 then
        self._cameraOnRight = true
    end

    if buffId == 10511108 then
        -- 1技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105112)
        self._proxy:StartButtonCountDown(self._uuid, Ball1, 1.5)
    end

    if buffId == 10518108 then
        -- 切换普攻为弹刀反击
        self._proxy:SetSkillGroup(self._uuid, Attack, 105103)
        self._proxy:StartButtonCountDown(self._uuid, Attack, 2.5)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR5Lucia1:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) -- 寻找一个攻击目标
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    -- 核心1-引爆伤口
    if buffId == 10511012 then
        if self._proxy:CheckBuffByKind(self._uuid, 1051101) then
            self._proxy:LaunchMissile(self._uuid, self._uuid, self._lunchId[self._proxy:Random(1, 4)], 10511011, 1)
        end
        if self._proxy:CheckBuffByKind(self._uuid, 1051102) then
            self._proxy:LaunchMissile(self._uuid, self._uuid, self._lunchId[self._proxy:Random(1, 4)], 10511021, 1)
        end
    end
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == 10513101 then
        -- 大太刀模式结束
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_UI_OFF_MAGIC, 0, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001, 0, 0, 0)
        -- 切换动画层
        self._proxy:SetNpcAnimationLayer(self._uuid, 0)
        -- 设置普攻键
        self._attackButton = 105101
        self._skillThird = 105108
        -- 切换技能组按键
        self._proxy:SetSkillGroup(self._uuid, Attack, self._attackButton)
        -- 重连清理不算主动切刀，不覆盖断线前的技能冷却。
        if not self._shouldRestoreWeaponState or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10513116, 0, 0, 0)
        end
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillThird)
        -- 切换剑气技能
        self._jianqiSkillGroup[1] = 1051042
        self._jianqiSkillGroup[2] = 1051041
        self._jianqiSkillGroup[3] = 1051043
        self._jianqiSkillGroup[4] = 1051045
        -- 切换居合技能
        self._juheXuliSkillTypeTwo = 1051025
        self._juheXuliSkill = 1051026
    end

    if buffId == 10510706 then
        -- 弹刀状态结束
        self._dodgeJianqi = false
        self._proxy:SetSkillGroup(self._uuid, Attack, self._attackButton)
        self._castJianqi = false
    end

    if buffId == 10514001 then
        -- 剑气状态结束
        self._jianqiCounter = 0
        self._canUseJianqi = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051019, 0, 0, 0) -- 删除剑气加速
        self._proxy:RemoveBuff(self._uuid, 10514108)
        self._proxy:RemoveBuff(self._uuid, 10514106)
        self._proxy:RemoveBuff(self._uuid, 10514107)
        self._proxy:RemoveBuff(self._uuid, 10514111)
        self._proxy:RemoveBuff(self._uuid, 10514112)
        self._proxy:RemoveBuff(self._uuid, 10514109)
        self._proxy:RemoveBuff(self._uuid, 10514110)
        self._proxy:RemoveBuff(self._uuid, 10514113)
        self._proxy:RemoveBuff(self._uuid, 10514114)
    end

    if buffId == 10511108 then
        -- 1技能连段时间结束
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105106)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
    end
    if buffId == 10518108 then
        -- 切换弹刀反击为普攻
        if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
            self._proxy:SetSkillGroup(self._uuid, Attack, 105102)
        else
            self._proxy:SetSkillGroup(self._uuid, Attack, 105101)
        end
        self._proxy:ClearButtonCountDown(self._uuid, Attack)
    end
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XCharR5Lucia1:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfNpcId()

    if eventArgs.Launcher == self._uuid then
        -- 核心改造1-1
        if self._proxy:CheckBuffByKind(self._uuid, 1051101) then
            -- 登龙伤害加成:所有登龙伤害都可以吃到这个伤害加成
            if self.DenglongDmgTbl[eventArgs.Id] then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511011, 1, eventArgs.ContextId, 1)
            end
            -- 伤口系统:只要不是登龙伤害那就可以造成伤口
            if not self.DenglongEquipDmgTbl[eventArgs.Id] then
                self.RandomInt = self._proxy:Random(0, 1)
                if self.RandomInt == 1 then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 10511012, 0, 0, 0)
                end
            end
        end
        -- 核心改造1-2
        if self._proxy:CheckBuffByKind(self._uuid, 1051102) then
            -- 登龙伤害加成
            if self.DenglongDmgTbl[eventArgs.Id] then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511021, 1, eventArgs.ContextId, 1)
            end
            -- 伤口系统
            if not self.DenglongEquipDmgTbl[eventArgs.Id] then
                self.RandomInt = self._proxy:Random(0, 1)
                if self.RandomInt == 1 then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 10511012, 0, 0, 0)
                end
            end
        end
        -- 核心改造2-1
        if self._proxy:CheckBuffByKind(self._uuid, 1051103) then
            if self.JianqiDmgTbl[eventArgs.Id] then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511031, 1, eventArgs.ContextId, 1)
                if not self._proxy:CheckNpcFullActionState(self._uuid, Revive, -1) then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511032, 0, 0, 0)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511033, 0, 0, 0)
                end
            end
            if self._proxy:CheckBuffByKind(eventArgs.Target, 1056020) then
                if eventArgs.Id == 1056021 then
                    return
                end
                if not self._proxy:CheckBuffByKind(self._uuid, 10511034) then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 1056021, 0, 0, 0)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511034, 0, 0, 0)
                end
            end
        end

        if self._proxy:CheckBuffByKind(self._uuid, 1051104) then
            if self.JianqiDmgTbl[eventArgs.Id] then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511041, 1, eventArgs.ContextId, 1)
                if not self._proxy:CheckNpcFullActionState(self._uuid, Revive, -1) then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511032, 0, 0, 0)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511033, 0, 0, 0)
                end
            end
            if self._proxy:CheckBuffByKind(eventArgs.Target, 1056020) then
                if eventArgs.Id == 1056021 then
                    return
                end
                if not self._proxy:CheckBuffByKind(self._uuid, 10511034) then
                    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, 1056021, 0, 0, 0)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511034, 0, 0, 0)
                end
            end
        end

        -- 次要改造1技能
        if self._proxy:CheckBuffByKind(self._uuid, 1051105) then
            if eventArgs.Id == 10511101 or eventArgs.Id == 10511105 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511051, 1, eventArgs.ContextId, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511052, 1, eventArgs.ContextId, 1)
            end
        end
    end
end

-- 极限闪避处理
---@param SourceUUID number
---@param AttackerUUID number
---@param Type number
function XCharR5Lucia1:OnNpcDodge(SourceUUID, AttackerUUID, Type)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type)
    if SourceUUID ~= self._uuid then
        return
    end
    if Type == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510706, 1, 0, 0)
    end
end

-- 被弹刀方确认成功后，再执行 1051 的弹刀表现和派生。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag table
function XCharR5Lucia1:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    if IsDebug then
        Warning(format("[1051Skill2CounterSync] self=%s, triggerNpcUUID=%s, counterNpcUUID=%s", tostring(self._uuid), tostring(triggerNpcUUID), tostring(counterNpcUUID)))
    end
    -- 1051 成功弹刀时检查反制标签，确认新增的精准格挡、普通格挡是否传入。
    if counterNpcUUID == self._uuid then
        if IsDebug then
            Warning(format("[1051CounterBlockTag] triggerNpcUUID=%s, counterNpcUUID=%s, Block=%s, Precise=%s, Normal=%s",
                    tostring(triggerNpcUUID),
                    tostring(counterNpcUUID),
                    tostring(GameplayTag.CSMatchAnyTag(counterTag, BLOCK_COUNTER_TAGS)),
                    tostring(GameplayTag.CSMatchAnyTag(counterTag, PRECISE_COUNTER_TAGS)),
                    tostring(GameplayTag.CSMatchAnyTag(counterTag, NORMAL_COUNTER_TAGS))))
        end
    end
    -- 成功后无敌

    -- 强弹刀表现
    if self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy) then
        if GameplayTag.CSMatchAnyTag(triggerTag, MULTI_INTERACT_TAGS) then
            self._proxy:AbortAction(self._uuid, true)
            -- 多人弹刀根据当前武器状态选择对应的格挡动作，避免大太刀被强制切到小太刀动作。
            local actionId = self._proxy:CheckBuffByKind(self._uuid, ODACHI_STATE_BUFF) and MULTI_PARRY_ACTION.Odachi or MULTI_PARRY_ACTION.DualBlade
            self._proxy:CastAction(self._uuid, actionId)
            return
        end
        local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasCurrentAction and ODACHI_IAIDO_PARRY_SOURCE_ACTIONS[currentActionId] then
            -- 保留来源动作供条件判定，并记录本次真实弹刀目标。
            self._isOdachiIaidoParryPending = false
            self._odachiIaidoParryTargetNpcUuid = triggerNpcUUID

            local castSucceed = false
            if triggerNpcUUID ~= 0 and self._proxy:CheckNpc(triggerNpcUUID) then
                castSucceed = self._proxy:CastActionToTarget(self._uuid, ODACHI_IAIDO_PARRY_ACTION, triggerNpcUUID)
            else
                castSucceed = self._proxy:CastAction(self._uuid, ODACHI_IAIDO_PARRY_ACTION)
            end

            if castSucceed then
                self._isOdachiIaidoParryPending = true
            else
                self._odachiIaidoParryTargetNpcUuid = 0
            end
            return
        end
        --放派生,做镜头

        if self._proxy:CheckNpcCurrentAction(self._uuid, 1051021) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051022) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051023) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051020) then
            -- 切换共用反击动作前确认来源：只有技能二启动冷却，长按闪避居合不触发。
            local hasSourceSkill, sourceSkillId = self._proxy:TryGetCurrentActionSubscribeSkill(self._uuid)
            if hasSourceSkill and sourceSkillId == SKILL2_SOURCE_SKILL_ID then
                -- 弹反跳过普通居合出手的冷却入口；默认用完整冷却，有减CD天赋时替换为天赋冷却。
                local cooldownMagicId = SKILL2_COOLDOWN_MAGIC
                local cooldownMagicLevel = 1
                if self._proxy:CheckBuffByKind(self._uuid, LV6_TALENT_MAGIC.Core) then
                    local success, cooldownRefundLevel = self._proxy:TryQueryBuffLevel(self._uuid, LV6_TALENT_MAGIC.CooldownRefund)
                    if success and cooldownRefundLevel and cooldownRefundLevel > 0 then
                        cooldownMagicId = LV6_RUNTIME_MAGIC.CooldownRefund
                        cooldownMagicLevel = cooldownRefundLevel
                    end
                end
                self._proxy:ApplyMagic(self._uuid, self._uuid, cooldownMagicId, cooldownMagicLevel, 0, 0)
            end

            self._proxy:AbortAction(self._uuid, true)
            local castSucceed = self._proxy:CastAction(self._uuid, 1051027) -- 剑盾受击触发弹刀释放精确格挡
            -- 小太刀长按闪避弹刀成功后额外扣费；二技能不扣，数值复用配置 Magic。
            if castSucceed and hasCurrentAction and DODGE_IAIDO_PARRY_SOURCE_ACTIONS[currentActionId] and not (hasSourceSkill and sourceSkillId == SKILL2_SOURCE_SKILL_ID) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_IAIDO_PARRY_COST_MAGIC, 1, 0, 0)
            end
            self._gpJuhe = true
        end
        return
    end
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Lucia1:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= ODACHI_IAIDO_PARRY_ACTION then
        return
    end

    -- Attack83 在帧事件前退出时，清理本次目标缓存。
    self._isOdachiIaidoParryPending = false
    self._odachiIaidoParryTargetNpcUuid = 0
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR5Lucia1:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher == self._uuid then
        if eventName == ODACHI_IAIDO_PARRY_END_EVENT_NAME then
            if not self._isOdachiIaidoParryPending or skillActionId ~= ODACHI_IAIDO_PARRY_ACTION or not self._proxy:CheckNpcCurrentAction(self._uuid, ODACHI_IAIDO_PARRY_ACTION) then
                return
            end

            -- 只推进本次弹刀流程；目标失效时使用无目标动作。
            local targetNpcUuid = self._odachiIaidoParryTargetNpcUuid
            self._isOdachiIaidoParryPending = false
            self._odachiIaidoParryTargetNpcUuid = 0

            if targetNpcUuid ~= 0 and self._proxy:CheckNpc(targetNpcUuid) then
                self._proxy:CastActionToTarget(self._uuid, ODACHI_IAIDO_PARRY_FINISH_ACTION, targetNpcUuid)
            else
                self._proxy:CastAction(self._uuid, ODACHI_IAIDO_PARRY_FINISH_ACTION)
            end
            return
        end
        if eventName == "CastFinalJuhe" then
            -- 后合核心：二技能释放时有移动输入，改为释放后合动作。
            if self._proxy:CheckBuffByKind(self._uuid, LV6_TALENT_MAGIC.Core) then
                local success = self._proxy:TryGetQueryStickAxisOptimise()
                if success then
                    local targetNpc = self._proxy:GetLockTarget()
                    if (targetNpc == 0) or not targetNpc then
                        self._proxy:CastAction(self._uuid, 1051025)
                        return
                    end
                    self._proxy:CastActionToSearchTarget(self._uuid, 1051025, targetNpc)
                    return
                end
            end

            local targetNpc = self._proxy:GetLockTarget()

            if (targetNpc == 0) or not targetNpc then
                self._proxy:CastAction(self._uuid, 1051026)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, 1051026, targetNpc)
        end

        if eventName == "castNextCounter" then
            local targetNpc = self._proxy:GetLockTarget()
            if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                self._counterSkill = 1051086
            else
                self._counterSkill = 1051085
            end

            if (targetNpc == 0) or not targetNpc then
                self._proxy:CastAction(self._uuid, self._counterSkill)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._counterSkill, targetNpc)
        end

        if eventName == "castNextCounterAir" then
            local targetNpc = self._proxy:GetLockTarget()
            if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                self._counterSkill = 1051089
            else
                self._counterSkill = 1051088
            end

            if (targetNpc == 0) or not targetNpc then
                self._proxy:CastAction(self._uuid, self._counterSkill)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._counterSkill, targetNpc)
        end

        if eventName == "isJuheXuli" then
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:IsKeyHold(Dodge)) and (self._proxy:GetSkillGroupLastHitId(self._uuid, 105105) == self._dodgeButtonCheck) then
                -- 检查蓄力是否为同次按压
                if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                    self._juheXuli = 1051015
                else
                    self._juheXuli = 1051022
                end

                if (targetNpc == 0) or not targetNpc then
                    self._proxy:CastAction(self._uuid, self._juheXuli)
                    return
                end
                self._proxy:CastActionToSearchTarget(self._uuid, self._juheXuli, targetNpc)
            else
                -- 直接释放居合
                if (targetNpc == 0) or not targetNpc then
                    self._proxy:CastAction(self._uuid, 1051024)
                    return
                end
                self._proxy:CastActionToSearchTarget(self._uuid, 1051024, targetNpc)
            end
        end

        if eventName == "isJuheXuliLoop" then
            local targetNpc = self._proxy:GetLockTarget()
            if (self._proxy:IsKeyHold(Dodge)) and (self._proxy:GetSkillGroupLastHitId(self._uuid, 105105) == self._dodgeButtonCheck) then
                -- 检查蓄力是否为同次按压
                if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                    self._juheXuli = 1051016
                else
                    self._juheXuli = 1051023
                end

                if (targetNpc == 0) or not targetNpc then
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, self._juheXuli)
                    return
                end
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, self._juheXuli, targetNpc)
            else
                -- 直接释放居合
                if (targetNpc == 0) or not targetNpc then
                    self._proxy:CastAction(self._uuid, 1051024)
                    return
                end
                self._proxy:CastActionToSearchTarget(self._uuid, 1051024, targetNpc)
            end
        end

        -- dodgeRelease：起手帧判定未持续同一次闪避按压时，直接进入大居合普通收招。
        if eventName == "dodgeRelease" then
            local isSameDodgePress = self._proxy:GetSkillGroupLastHitId(self._uuid, self._dodgeSkillGroupId) == self._dodgeButtonCheck
            local isHoldingDodge = self._proxy:IsKeyHold(Dodge) and isSameDodgePress
            if isHoldingDodge then
                return
            end

            local targetNpc = self._proxy:GetLockTarget()
            if targetNpc == 0 or not targetNpc then
                self._proxy:CastAction(self._uuid, self._odachiIaidoFinishAction)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._odachiIaidoFinishAction, targetNpc)
            return
        end

        -- 大居合长按链依次推进 Attack61、Attack62、Attack63。
        if eventName == "odachiIaiLoop" then
            local isSameDodgePress = self._proxy:GetSkillGroupLastHitId(self._uuid, self._dodgeSkillGroupId) == self._dodgeButtonCheck
            local isHoldingDodge = self._proxy:IsKeyHold(Dodge) and isSameDodgePress
            if not isHoldingDodge then
                return
            end

            local nextAction = 0
            if skillActionId == self._odachiIaidoStartSkill then
                nextAction = self._odachiIaidoLoopAction
            elseif skillActionId == self._odachiIaidoLoopAction then
                nextAction = self._odachiIaidoFinishAction
            else
                return
            end

            local targetNpc = self._proxy:GetLockTarget()
            if (targetNpc == 0) or not targetNpc then
                self._proxy:CastAction(self._uuid, nextAction)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, nextAction, targetNpc)
        end

        -- 2技能
        if eventName == "isJuheXuliPro" then
            --次要改造2技能
            -- 后合核心：二技能释放时有移动输入，改为释放后合动作。
            if self._proxy:CheckBuffByKind(self._uuid, LV6_TALENT_MAGIC.Core) then
                local success = self._proxy:TryGetQueryStickAxisOptimise()
                if success then
                    local targetNpc = self._proxy:GetLockTarget()
                    if (targetNpc == 0) or not targetNpc then
                        self._proxy:CastAction(self._uuid, self._juheXuliSkillTypeTwo)
                        self._proxy:ApplyMagic(self._uuid, self._uuid, 10511203, 0, 0, 0)
                        return
                    end
                    self._proxy:CastActionToSearchTarget(self._uuid, self._juheXuliSkillTypeTwo, targetNpc)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 10511203, 0, 0, 0)
                    return
                end
            end
            local targetNpc = self._proxy:GetLockTarget()
            if (targetNpc == 0) or not targetNpc then
                self._proxy:CastAction(self._uuid, self._juheXuliSkill)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 10511203, 0, 0, 0)
                return
            end
            self._proxy:CastActionToSearchTarget(self._uuid, self._juheXuliSkill, targetNpc)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10511203, 0, 0, 0)
        end
        -- 极限技UI关
        if eventName == "UltSkillUiOff" then
            self:ControlUltSkillUI(UI_CONTROL.Off)
        end
        -- 极限技UI开
        if eventName == "UltSkillUiOn" then
            self:ControlUltSkillUI(UI_CONTROL.On)
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number @ delta time
function XCharR5Lucia1:Update(dt)
    Base.Update(self, dt)

    if self._shouldRestoreWeaponState then
        self:ResetOdachiOnReconnect()
        self._shouldRestoreWeaponState = false
    end

    -- 登龙可释放
    if self._addDenglongBuff == true then
        if self._proxy:GetNpcAttribValueOptimise(self._uuid, 48) == 200 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1051006, 1, 0, 0)
            self._addDenglongBuff = false
        end
    end

    if self._canCastSkill == true then
        if self._proxy:CheckNpcCurrentAction(self._uuid, 1051061) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051060) then
            if self._proxy:CheckActionTiming(self._uuid, 18) then
                self._proxy:AbortAction(self._uuid, true)

                local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
                if searchtarget == 0 then
                    self._proxy:CastAction(self._uuid, 1051062)
                else
                    self._proxy:CastActionToSearchTarget(self._uuid, 1051062, searchtarget)
                end

                -- 登龙下劈后统一清除可释放标记，避免无目标时残留并绕过满能量限制。
                self._proxy:ApplyMagic(self._uuid, self._uuid, 105100601, 0, 0, 0)
                self._canCastSkill = false
                self._addDenglongBuff = true
            end
        end
    end

    if not self._proxy:CheckBuffByKind(self._uuid, 1051023)
        and self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid) > 0
        and self._proxy:GetTeamWorkEnergy(self._uuid) >= 100 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1051023, 0, 0, 0)
    end

    if self._denglongX then
        if self._proxy:CheckActionTiming(self._uuid, 20) then
            self._castDenglongX = true
        end

        if self._proxy:CheckActionTiming(self._uuid, 19) then
            self._denglongXTimes = self._proxy:GetBuffStacks(self._uuid, 10516301) -- 跃升登龙计数器
            if self._castDenglongX and self._denglongXTimes <= 4 then
                self._castDenglongX = false
                local lockTargetNpc, npcId = self._proxy:GetLockTarget()
                -- 无目标释放技能
                if (npcId == 0) or not npcId then
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, self._denglongExSkillGroup[self._denglongXTimes])
                    return
                end
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, self._denglongExSkillGroup[self._denglongXTimes], lockTargetNpc)
            else
                local targetNpc, targetNpcId = self._proxy:GetLockTarget()
                self._proxy:SetNpcFocusTarget(self._uuid, targetNpcId)
                -- 无目标释放技能
                if (targetNpc == 0) or not targetNpc then
                    self._proxy:AbortAction(self._uuid, true)
                    self._proxy:CastAction(self._uuid, 1051068)
                    return
                end
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastActionToSearchTarget(self._uuid, 1051068, targetNpc)
            end
        end
    end

    if self._gpJuhe == true then
        -- 判断当前技能是否为弹刀技能
        if self._proxy:CheckNpcCurrentAction(self._uuid, 1051027) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051028) then
            -- 判断技能时间轴
            if self._proxy:CheckActionTiming(self._uuid, 15) then
                -- 二技能弹刀派生：出手时仍有移动输入才使用后合，不缓存摇杆输入。
                local actionId = SKILL2_PARRY_FINISH_ACTION.Normal
                if self._proxy:CheckBuffByKind(self._uuid, LV6_TALENT_MAGIC.Core) then
                    local hasMoveInput = self._proxy:TryGetQueryStickAxisOptimise()
                    if hasMoveInput then
                        actionId = SKILL2_PARRY_FINISH_ACTION.Backward
                    end
                end
                self._proxy:AbortAction(self._uuid, true)
                local targetNpc = self._proxy:SearchNpc(self._uuid, Camp2, 4, 15, -1)
                if (targetNpc == 0) or not targetNpc then
                    self._proxy:CastAction(self._uuid, actionId)
                    self._gpJuhe = false
                    return
                end
                self._proxy:CastActionToTarget(self._uuid, actionId, targetNpc)
                self._gpJuhe = false
            end
        end
    end

    if self._dodgeJianqi == true then
        if self._proxy:IsKeyDown(Attack) then
            if self._proxy:CheckNpcCurrentAction(self._uuid, 1051006) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051007) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051008) or self._proxy:CheckNpcCurrentAction(self._uuid, 1051009) then
                self._castJianqi = true
            else
                self:ProcessDodgeJianqi()
            end
        end

        if self._castJianqi == true then
            if self._proxy:CheckActionTiming(self._uuid, 16) then
                self:ProcessDodgeJianqi()
            end
        end
    end

    if self._juhe2 then
        if self._proxy:CheckActionTiming(self._uuid, 16) then
            if self._proxy:CheckNpcCurrentAction(self._uuid, 1051025) then
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastAction(self._uuid, 1051029)
            end
        end
    end
    self:ProcessFirstJianqi()
    -- 按键检测
    self:JianqiKeyDown()
    -- 剑气连击情况判断
    self:JianqiCombo()
    -- 大太刀拖尾特效逻辑
end

---@param eventType number
---@param eventArgs userdata
function XCharR5Lucia1:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---@param args table
function XCharR5Lucia1:OnNpcCastActionByInputActionBeforeEvent(args)
    local launcher = args.LauncherUUID
    local contextId = args.ContextId
    local skillId = args.SkillId

    if not launcher == self._uuid then
        return
    end

    -- 检查当前是否拥有锁定目标
    local locktaregetid, npcid = self._proxy:GetLockTarget() -- 转换新索敌目标为npcuuid
    if npcid == 0 and locktaregetid == 0 then
        return
    end
    local targetX, targetY, targetZ = self._proxy:GetSearchTargetPositionOptimise(locktaregetid) -- 获取技能目标位置
    self._proxy:SetCastSkillByInputActionBeforeValueOptimise(contextId, Npc, npcid, targetX, targetY, targetZ, locktaregetid)
end

function XCharR5Lucia1:ProcessFirstJianqi()
    if self._firstJianqi == true then
        if self._proxy:CheckActionTiming(self._uuid, 16) then
            local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
            -- --无战斗目标释放技能
            if (targetNpc == 0) or not targetNpc then
                self._proxy:AbortAction(self._uuid, true)

                self._proxy:CastAction(self._uuid, 1051041)

                self._firstJianqi = false
                return
            end

            -- 有战斗目标释放技能

            self._proxy:AbortAction(self._uuid, true)

            self._proxy:CastActionToSearchTarget(self._uuid, 1051041, targetNpc)

            self._firstJianqi = false
        end
    end
end

function XCharR5Lucia1:ProcessDodgeJianqi()
    local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
    if (targetNpc == 0) or not targetNpc then
        self._proxy:CastAction(self._uuid, self._jianqiSkillGroup[2])
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510707, 0, 0, 0)
        return
    end

    -- 有战斗目标释放技能

    self._proxy:CastActionToSearchTarget(self._uuid, self._jianqiSkillGroup[2], targetNpc)

    self._proxy:ApplyMagic(self._uuid, self._uuid, 10510707, 0, 0, 0)
end

function XCharR5Lucia1:JianqiKeyDown()
    if self._proxy:CheckBuffByKind(self._uuid, 10514001) then
        -- 监听按下攻击键
        if self._proxy:IsKeyDown(Attack) then
            if self._canUseJianqi == true then
                self._jianqiCounter = self._jianqiCounter + 1 -- 剑气计数器+1
                if self._jianqiCounter <= 3 then
                    self._useJianqi = true -- 剑气连击
                    self._canUseJianqi = false
                else
                    self._useJianqi = false
                end
            end
        end
    end
end

function XCharR5Lucia1:JianqiCombo()
    if self._proxy:CheckBuffByKind(self._uuid, 10514001) then
        if self._proxy:CheckActionTiming(self._uuid, 17) then
            --进行剑气连击
            if self._useJianqi == true then
                self._proxy:AbortAction(self._uuid, true)

                local targetNpc = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)

                --无目标释放技能
                if (targetNpc == 0) or not targetNpc then
                    local success = self._proxy:TryGetQueryStickAxisOptimise()
                    if success and self._jianqiCounter < 3 and not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                        self._proxy:CastAction(self._uuid, 1051042)
                        self._useJianqi = false
                        self._canUseJianqi = true
                        return
                    end
                    self._proxy:CastAction(self._uuid, self._jianqiSkillGroup[self._jianqiCounter])
                    self._useJianqi = false
                    self._canUseJianqi = true

                    return
                end

                -- 有目标释放技能

                local success = self._proxy:TryGetQueryStickAxisOptimise()
                if success and self._jianqiCounter < 3 and (not self._proxy:CheckBuffByKind(self._uuid, 10513101)) then
                    self._proxy:CastActionToSearchTarget(self._uuid, 1051042, targetNpc)
                    self._useJianqi = false
                    self._canUseJianqi = true
                end

                self._proxy:CastActionToSearchTarget(self._uuid, self._jianqiSkillGroup[self._jianqiCounter], targetNpc)

                self._useJianqi = false
                self._canUseJianqi = true

                -- 不进行剑气连击
            else
                self._proxy:AbortAction(self._uuid, true)

                local targetNpc = self._proxy:SearchNpc(self._uuid, Camp2, 4, 15, -1)

                -- 无目标释放技能
                if (targetNpc == 0) or not targetNpc then
                    if not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                        self._proxy:CastActionEx(self._uuid, self._jianqiSkillGroup[4], 0.35, 5)
                    else
                        self._proxy:CastAction(self._uuid, self._jianqiSkillGroup[4])
                    end
                    self._useJianqi = false
                    self._jianqiCounter = 0
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101, 0, 0, 0)
                    return
                end

                -- 有目标释放技能
                local targetX, targetY, targetZ = self._proxy:GetNpcPositionOptimise(targetNpc)

                self._proxy:SetNpcFaceToPositionOptimise(self._uuid, targetX, targetY, targetZ) -- 转向
                self._proxy:SetFightTarget(self._uuid, targetNpc) -- 设置战斗目标
                self._proxy:SetNpcFocusTarget(self._uuid, targetNpc) -- 镜头锁定

                if not self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                    self._proxy:CastActionToTargetEx(self._uuid, self._jianqiSkillGroup[4], targetNpc, 0.35, 5)
                else
                    self._proxy:CastActionToTarget(self._uuid, self._jianqiSkillGroup[4], targetNpc)
                end
                self._useJianqi = false
                self._jianqiCounter = 0
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1051400101, 0, 0, 0)
            end
        end
    end
end

---@param SwitchType number
function XCharR5Lucia1:ControlUltSkillUI(SwitchType) -- 大招控制UI隐藏
    if SwitchType == UI_CONTROL.Off then
        self._proxy:SetLevelUiState(CommonJoystick, self._localNpc, 3) -- 隐藏摇杆
        self._proxy:SetLevelUiState(CommonControl, self._localNpc, 3) -- 隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(Attack, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Dodge, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Ball1, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Ball2, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Ball3, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Ball4, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Focus, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Jump, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(Move, self._localNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ExSkill, self._localNpc, false)
        self._proxy:SetLevelOperationUiState(CommonJoystick, Move, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Dodge, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Focus, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, ExSkill, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball1, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball2, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball3, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball4, self._localNpc, 3)
        self._proxy:SetLevelOperationUiState(CommonControl, Attack, self._localNpc, 3)
    elseif SwitchType == UI_CONTROL.On then
        self._proxy:SetLevelUiState(CommonJoystick, self._localNpc, 1) -- 隐藏摇杆
        self._proxy:SetLevelUiState(CommonControl, self._localNpc, 1) -- 隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(Attack, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Dodge, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Ball1, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Ball2, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Ball3, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Ball4, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Focus, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Jump, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(Move, self._localNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ExSkill, self._localNpc, true)
        self._proxy:SetLevelOperationUiState(CommonJoystick, Move, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Dodge, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Focus, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, ExSkill, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball1, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball2, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball3, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Ball4, self._localNpc, 1)
        self._proxy:SetLevelOperationUiState(CommonControl, Attack, self._localNpc, 1)
    end
end

function XCharR5Lucia1:ResetOdachiOnReconnect()
    if self._proxy:GetLocalPlayerNpcId() == self._uuid then
        -- 清除同步回来的大太刀窗口，即使天赋脚本尚未启动本地倒计时。
        self._proxy:RemoveBuff(self._uuid, ODACHI_STATE_BUFF)
        for _, buffId in ipairs(ODACHI_WINDOW_BUFFS) do
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
        if self._proxy:GetNpcAttribValue(self._uuid, 49) > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_COUNTDOWN_CLEAR_MAGIC)
        end
        if not self._proxy:CheckBuffByKind(self._uuid, 10510001) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 10510001)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_UI_OFF_MAGIC)
    elseif self._proxy:CheckBuffByKind(self._uuid, ODACHI_STATE_BUFF) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ODACHI_UI_ON_MAGIC)
    end
    self:RestoreWeaponState()
end

-- 对应断线重连：按同步武器标记恢复动画层与输入，不重放切刀CD或天赋能量。
function XCharR5Lucia1:RestoreWeaponState()
    local state = self._proxy:CheckBuffByKind(self._uuid, ODACHI_STATE_BUFF) and RECONNECT_WEAPON_STATE.Odachi or RECONNECT_WEAPON_STATE.DualBlade
    self._proxy:SetNpcAnimationLayer(self._uuid, state.Layer)
    self._attackButton = state.Attack
    self._skillThird = state.Third
    for index, skillId in ipairs(state.Jianqi) do
        self._jianqiSkillGroup[index] = skillId
    end
    self._juheXuli = state.Iaido[1]
    self._juheXuliSkillTypeTwo = state.Iaido[2]
    self._juheXuliSkill = state.Iaido[3]
    self._proxy:SetSkillGroup(self._uuid, Attack, self._attackButton)
    self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillThird)
end

return XCharR5Lucia1
