--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---共斗_极昼丽芙_第一风格角色脚本
---@class XCharR4LivH : XRelinkCharBase
---@field _teamList table
---@field _teamCount number
---@field _livMod1 number
---@field _livMod2 number
---@field _livMod2SG15Id number
---@field _isMod2 boolean
---@field _livModSG01Id number
---@field _livModSG02Id number
---@field _livModSG04Id number
---@field _livModSG05Id number
---@field _livModSG07Id number
---@field _livModSG08Id number
---@field _livModSG12Id number
---@field _livModSG13Id number
---@field _livModSG14Id number
---@field _coreCount number
---@field _coreLevel number
---@field _atk06Id number
---@field _counterId number
---@field _skill10Id number
---@field _skill11Id number
---@field _skill12Id number
---@field _skill20Id number
---@field _skill21Id number
---@field _skill3Id number
---@field _skill32Id number
---@field _skill33Id number
---@field _skill34Id number
---@field _skill4Id number
---@field _skill41Id number
---@field _parryCounter1 number
---@field _parryCounter2 number
---@field _limitSkill number
-----@field _cureLaunchId table [已废弃-待review] 援助治疗改直挂magic
-----@field _cureMissileId table [已废弃-待review] 援助治疗改直挂magic
---@field _healTeamEffect number
---@field _healSelfEffect number
---@field _coreHealDotMagic number
---@field _coreHealHitMagic number
---@field _skill31HealMagic number
---@field _skill32HealMagic number
---@field _skill31HealMagic2 number
---@field _skill32HealMagic2 number
---@field _ultHealMagicPro number
---@field _limitHeal number
---@field _skill4AtkUp number
---@field _skill4AtkUp2 number
---@field _coreAtkUp number
---@field _coreStateMagic number
---@field _coreMagic10 number
---@field _coreMagic20 number
---@field _coreMagicD120 number
---@field _skill3Mod2Magic number
---@field _grandSongAddMagic number
---@field _grandSongTimer number
---@field _grandSongTick number
---@field _songConsumeAcc number
---@field _isDeathClearingSong boolean
---@field _npcTime number
---@field _npcTimeTest number
---@field _coreStateEnterNpcTime number
---@field _lastCoreStateRefreshTime number
---@field _coreStateRefreshGen number
---@field _skillProtectionRecoveryPending boolean 接管后等待回收残留的动作保护
local XCharR4LivH = XDlcScriptManager.RegCharScript(1053, "XCharR4LivH", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local Ball1 = ENpcOperationKey.Ball1
local Ball2 = ENpcOperationKey.Ball2
local Attack = ENpcOperationKey.Attack
local floor = math.floor
local min = math.min
local max = math.max
local ipairs = ipairs
local CustomEnergyGroup2 = ENpcAttrib.CustomEnergyGroup2
local Revive = ENpcAction.Revive
local Death = ENpcAction.Death

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

--[天赋树] lv5_1 FC联动：极昼中补满颂奏时同步刷新极昼状态（2026-10-12 用户定稿v3，保体验临时版）
--对应场景：已进入极昼→大招打断进FC→lv5_1补满12层→极昼状态续上而不是8s到期退出
--⚠️临时方案：buff系统无时停判断（功能缺陷待程序修），设计预期=精确重置剩余8s（读剩余时间算差值，需GetBuffRemainTime接口）；
--现版本=+8s加算保底（刷新时剩余∈(0,8]，+8后∈(8,16]，窗口内绝不提前到期）+ 脚本8s计时器收口真实窗口：
--到点手动删除特效三件套+核心极昼buff（持续型buff不重放，+8s保持表现与核心极昼时长匹配）
local CORE_STATE_REFRESH_SEC = 8
local CORE_LASER_FIRST_STAGE = 1053050010
local CORE_LASER_SECOND_STAGE = 1053050011

--多人强弹刀成功后播放的角力反馈后撤动作
local MultiParryAction = 1053070
local SKILL_ARMOR_30_KIND = 10535003
local SKILL_ARMOR_50_KIND = 10535005
local SKILL_DAMAGE_REDUCTION_KIND = 105308027

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XCharR4LivH:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._skillProtectionRecoveryPending = isGainControl
    self._proxy:SetNpcSoftLockTargetConfig(self._uuid, 2)
    self._teamList = {}
    self._teamCount = 0
    --风格标记BUFF：决定了下面某些逻辑只有第一风格会跑or第二风格会跑~(●'◡'●)~
    self._livMod1 = 10535001
    self._livMod2 = 10580005
    --风格技能组ID管理
    self._livMod2SG15Id = 105815 --第二风格专属强化1技能
    self._isMod2 = self._proxy:CheckBuffByKind(self._uuid, self._livMod2) --[二形态重做] 当前是否第二形态
    --通用技能组ID初始化
    if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
        self._livModSG01Id = 105301
        self._livModSG02Id = 105302
        self._livModSG04Id = 105304
        self._livModSG05Id = 105305
        self._livModSG07Id = 105307
        self._livModSG08Id = 105308
        self._livModSG12Id = 105312
        self._livModSG13Id = 105313
        self._livModSG14Id = 105314
    elseif self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
        self._livModSG01Id = 105801
        self._livModSG02Id = 105802
        self._livModSG04Id = 105804
        self._livModSG05Id = 105805
        self._livModSG07Id = 105807
        self._livModSG08Id = 105808
        self._livModSG12Id = 105812
        self._livModSG13Id = 105813
        self._livModSG14Id = 105814
    end
    --核心被动变量
    self._coreCount = 0
    self._coreLevel = 0
    --普攻6 id
    self._atk06Id = 1053006
    self._counterId = 1053009
    --技能1 id
    self._skill10Id = 1053010
    self._skill11Id = 1053011
    self._skill12Id = 1058012 --第二风格专属强化1技能
    --技能2 id
    self._skill20Id = 1053020
    self._skill21Id = 1053021
    --技能3 id
    self._skill3Id = 1053030
    self._skill32Id = 1053032
    self._skill33Id = 1053033
    self._skill34Id = 1053034
    --技能4 id
    self._skill4Id = 1053040
    self._skill41Id = 1053041
    --连携弹刀 id
    self._parryCounter1 = 1053072
    self._parryCounter2 = 1053074
    --极限技
    self._limitSkill = 1053060
    --被动【援助治疗】子弹列表
    --[已废弃-待review] 援助治疗改为直接施加治疗magic（见CoreManager），子弹不再使用
    --self._cureLaunchId = { [1] = 10539907, [2] = 10539908 }
    --self._cureMissileId = { [1] = 10539905, [2] = 10539906 }
    --治疗magicID
    self._healTeamEffect = 105306019
    self._healSelfEffect = 105306020
    self._coreHealDotMagic = 1053080011
    self._coreHealHitMagic = 1053080012
    self._coreHealHitEffect = 1053080013 --援助治疗瞬发特效（仅队友，极昼自己不加）
    self._skill31HealMagic = 105308002 --第一风格的治疗magic
    self._skill32HealMagic = 1053080022 --第一风格的治疗magic
    self._skill31HealMagic2 = 1053080023 --第二风格的治疗magic
    self._skill32HealMagic2 = 1053080024 --第二风格的治疗magic
    self._ultHealMagicPro = 10530801
    self._limitHeal = 105308005
    --技能4增伤magicID
    self._skill4AtkUp = 105308004
    self._skill4AtkUp2 = 10530812
    --核心buffID
    self._coreAtkUp = 10530803
    --极昼形态标记magicID
    self._coreStateMagic = 105305002
    --核心被动能量magicID
    self._coreMagic10 = 105308006
    self._coreMagic20 = 105308007
    self._coreMagicD120 = 105308009
    --第二风格核心长按条件magicID
    self._skill3Mod2Magic = 10580006
    --[二形态重做] 大颂奏（属性49=ENpcAttrib.CustomEnergyGroup2，上限3，默认0，死亡不重置）
    self._grandSongAddMagic = 10530804 --大颂奏+1
    self._grandSongTimer = 0 --大颂奏45s计时器（整秒计数）
    self._grandSongTick = 0 --1s tick 累计（最小颗粒度1s，不按逻辑帧跑）
    self._songConsumeAcc = 0 --颂奏层数消耗累计（属性48每消耗120点=12层→大颂奏+1）
    self._isDeathClearingSong = false --濒死清层标记（濒死清空颂奏不计入大颂奏累计）
    --注册技能事件
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid)
    --NPC时间
    self._npcTime = 0
    self._npcTimeTest = 0
    --[天赋树] lv5_1 极昼刷新用：极昼开启时刻 / 上次刷新时刻（防FC双通道双发，SetBuffTimeByTemplateId是加算不能双发）
    self._coreStateEnterNpcTime = 0
    self._lastCoreStateRefreshTime = -1
    --[天赋树] 极昼窗口代数（2026-11-12 bug修复）：每次极昼开启/刷新 +1，收口计时器只认自己那一代
    --旧令牌=开启时刻，连续刷新时极昼未重开、时刻不变 → 上一轮计时器到点误杀刷新后的窗口
    self._coreStateRefreshGen = 0

    --总开关：false=关闭测试
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR4LivH:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid then
        return
    end
    --直播前瞻专属代码

    --技能4双镜头
    if buffId == 105305014 then
        local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
        if npcid == 0 and locktaregetid == 0 then
            return
        end
        local cameraAngle = self._proxy:GetCameraPosInfoOptimise(self._uuid, npcid)
        if cameraAngle > 185 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105303012, 1, 0, 0)
        elseif cameraAngle <= 185 and cameraAngle >= 175 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030122, 1, 0, 0)
        elseif cameraAngle < 175 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030121, 1, 0, 0)
        end
    end
    if buffId == 105305015 then
        if self._proxy:CheckBuffByKind(self._uuid, 105303012) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105303014, 1, 0, 0)
        elseif self._proxy:CheckBuffByKind(self._uuid, 1053030121) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030141, 1, 0, 0)
        elseif self._proxy:CheckBuffByKind(self._uuid, 1053030122) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030142, 1, 0, 0)
        end
    end

    --强化一技能改变技能组
    if buffId == 10580001 and self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._livMod2SG15Id)
        self._proxy:StartButtonCountDown(self._uuid, Ball1, 2.5)
    end

    --强化二技能改变技能组
    if buffId == 105305004 then
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._livModSG12Id)
        self._proxy:StartButtonCountDown(self._uuid, Ball2, 4)
    end

    --极昼状态开启magic监听
    if buffId == self._coreStateMagic then
        self._coreStateEnterNpcTime = self._npcTime --[天赋树] 记极昼开启时刻（lv5_1刷新时算已流逝时间）
        self._coreStateRefreshGen = self._coreStateRefreshGen + 1 --[天赋树] 新一轮极昼：作废所有旧收口计时器
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536011, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536012, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536013, 1, 0, 0)
        --极昼状态切换普攻替换为长按普攻1
        self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG13Id)
        self._proxy:StartButtonCountDown(self._uuid, Attack, 8)
    end

    --[天赋树] 天赋加层标记（10531262）：天赋buff脚本(lv4_2/lv4_2B等)判定通过后挂此标记，颂奏层数统一在此入账
    --层数系统由本脚本持有（_coreCount/_coreLevel/档位buff/换组/援助治疗子弹），天赋脚本不直接碰
    if buffId == 10531262 then
        if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
            local addLayers = self._proxy:GetBuffStacks(self._uuid, 10531262) or 0
            if addLayers > 0 then
                for i = 1, addLayers do
                    self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1, 0, 0)
                end
                self:CoreManager(true, addLayers)
            end
        else
        end
        --极昼形态期间标记直接丢弃（极昼期间不可累计颂奏）
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531262, 0)
    end

    --[天赋树] 天赋清层标记（10531263）：天赋buff脚本(lv4_2B)挂此标记，颂奏层数统一在此清空
    --消耗走属性48，Mod2大颂奏累计自动计入（符合"按属性消耗量累计"原则）
    if buffId == 10531263 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagicD120, 1, 0, 0)
        self:CoreManager(false, 12)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531263, 0)
    end

    --[天赋树] 补满颂奏标记（10531266）：天赋buff脚本(lv5_1进FC)挂此标记，颂奏层数统一在此补满
    --缺口以属性48实际值为准（不用_coreCount，表侧清层后属性48才是权威），入账走CoreManager正常连带档位buff/换组/援助治疗
    --极昼中也入账（2026-10-12 局测修正：进FC时极昼中丢弃会导致极昼到期后0层、FC爆发链断裂——实测补满丢弃与极昼8s到期仅差0.2s）；
    --极昼中补满顶到满层的换组由CoreManager极昼守卫压住，极昼结束事件里满层换SG02变身组自然接上，FC内可立刻再变身
    if buffId == 10531266 then
        local songEnergy = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) or 0
        local needLayers = 12 - floor(songEnergy / 10)
        local inCoreState = self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic)
        if needLayers > 0 then
            for i = 1, needLayers do
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1, 0, 0)
            end
            self:CoreManager(true, needLayers)
        end
        --[天赋树] lv5_1 FC联动：极昼中补满时同步刷新极昼状态（2026-10-12 用户定稿：开启特效全部重放+剩余时间刷新8s+普攻组重置裁决1段+按钮倒计时重走）
        if inCoreState then
            self:RefreshCoreStateByTalent()
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531266, 0)
    end

    --[天赋树] FC裁决加层标记（10531267）：lv5_1A专属——FC期间开始释放裁决辉迹立刻给层，不受极昼形态约束
    --纯通知标记（不带层数、无Limit概念）：层数由本处读lv5_1A天赋本体(10531211)等级现算=天赋级层/次
    --（lv1~5=1/2/3/4/5层/次，2026-10-11用户纠正：满级就是5层/次，没有额外叠加）
    --层数仍统一在此入账；极昼中顶到满层的换组副作用由CoreManager内的极昼守卫压住，极昼结束事件自然接上
    if buffId == 10531267 then
        local queryOk, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, 10531211)
        talentLevel = (queryOk and talentLevel) or 0
        local addLayers = talentLevel
        local songEnergy = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) or 0
        local grantLayers = min(addLayers, max(12 - floor(songEnergy / 10), 0))
        if grantLayers > 0 then
            for i = 1, grantLayers do
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1, 0, 0)
            end
            self:CoreManager(true, grantLayers)
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531267, 0)
    end

    --[天赋树] Mod2 lv5 极昼刷新通知标记（10581263）：FC期间已在极昼中再放赤染棘冠 → 刷新极昼状态
    --处理方案与1形态FC连续进极昼完全一致（RefreshCoreStateByTalent：+8s加算+特效三件套管理+普攻组重置+计时器收口）
    if buffId == 10581263 then
        self:RefreshCoreStateByTalent()
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10581263, 0)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR4LivH:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    --极昼状态结束技能3改回默认技能组
    if buffId == self._coreStateMagic then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305003, 1, 0, 0)
        self._proxy:ClearButtonCountDown(self._uuid, Attack)
        --检查被动层数若符合修改技能组为核心强化普攻
        if self._coreLevel == 3 and self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
            --第一风格：核心长按普攻开启
            self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG02Id)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
            --[二形态重做] 第二风格：极昼结束按层数二选一（满层SG02，否则SG01）
            if self._coreLevel == 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1, 0, 0)
                self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG02Id)
            else
                self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG01Id)
            end
        elseif self._coreLevel ~= 3 and self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
            --第一风格：以上检查都没有通过，走换回技能组逻辑
            self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG01Id)
        end
        --2026/10/29设计修改：变成进入极昼状态后获得一个攻击力提升20s的buff，不会因为退出极昼状态而清除
    end
    --第二风格：强化一技能还原技能组
    if buffId == 10580001 and self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._livModSG04Id)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
    end

    --强化二技能还原技能组
    if buffId == 105305004 then
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._livModSG05Id)
        self._proxy:ClearButtonCountDown(self._uuid, Ball2)
    end
end

---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function XCharR4LivH:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    --核心2段技能组替换
    if SkillId == self._skill32Id then
        self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG14Id)
    end
    --第二风格核心变身后self._skill3Mod2Magic移除
    if SkillId == self._skill3Id then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._skill3Mod2Magic, 1)
    end
    --防护罩快速信息逻辑
    if SkillId == self._skill41Id then
        self._proxy:ShowQuickMessage(3)
    end
end

---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function XCharR4LivH:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    -- 技能2衔接删除(相关逻辑迁移至帧事件)
    --if SkillId == self._skill21Id then
    --    self._proxy:RemoveBuff(self._uuid, 105305004)
    --end

    --激光2段退出极昼形态
    if SkillId == self._skill33Id then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305003, 1, 0, 0)
    end

    --[已废弃-待review] 极限技复活从起手定时器迁到 Limit_heal；次数仍由基类在起手扣除
    --if SkillId == self._limitSkill then
    --    self:TeamListManager(2)
    --    self._proxy:AddTimerTask(1, function()
    --        for i, v in ipairs(self._teamList) do
    --            --复活死去的队友并对其添加复活特效
    --            self._proxy:ReviveNpc(self._uuid, self._teamList[i])
    --            self._proxy:ApplyMagic(self._uuid, self._teamList[i], 1000477, 1, 0, 0)
    --            self._proxy:ApplyMagic(self._uuid, self._teamList[i], 1000478, 1, 0, 0)
    --        end
    --    end)
    --end

    --闪避反击
    if SkillId == self._counterId then
        self._proxy:RemoveBuff(self._uuid, 105305016) --移除闪避反击条件buff
    end
end

---@param SourceUUID number
---@param AttackerUUID number
---@param Type number
---@param MissileTemplateId number
function XCharR4LivH:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if Type == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305016, 1, 0, 0)
    end
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR4LivH:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    -- 被动叠层
    if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
        if eventName == "coreMagic10" then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1, 0, 0)
            self:CoreManager(true, 1)
        end
        if eventName == "coreMagic20" then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic20, 1, 0, 0)
            self:CoreManager(true, 2)
        end
    end

    --第一/二风格清除12层核心能量
    if eventName == "coreMagicD120" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagicD120, 1, 0, 0)
        self:CoreManager(false, 12)
        --[二形态重做] 第二形态技能3/4改为消耗大颂奏（表侧帧事件10530810），不再消耗颂奏层数
    end

    --连携弹刀自动派生逻辑
    if eventName == "ParryCounter1" then
        local targetNpc = self._proxy:GetLockTarget()
        if (targetNpc == 0) or not targetNpc then
            self._proxy:CastAction(self._uuid, self._parryCounter1)
            return
        end
        self._proxy:CastActionToSearchTarget(self._uuid, self._parryCounter1, targetNpc)
    elseif eventName == "ParryCounter2" then
        local targetNpc = self._proxy:GetLockTarget()
        if (targetNpc == 0) or not targetNpc then
            self._proxy:CastAction(self._uuid, self._parryCounter2)
            return
        end
        self._proxy:CastActionToSearchTarget(self._uuid, self._parryCounter2, targetNpc)
    end

    --技能4增伤(形态玩法修改后仅有形态2有该技能，形态1的对应效果迁移到技能4苍色穹壁)
    if eventName == "Skill34_teamAtkUp" then
        if self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill4AtkUp2, 1, 0, 0)
        end
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill4AtkUp2, 1, 0, 0)
            end
        end
    end

    --极昼全部的治疗逻辑
    --技能3-治疗
    if eventName == "Skill31_healSelf" then
        if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill31HealMagic, 1, 0, 0)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill31HealMagic2, 1, 0, 0)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._healSelfEffect, 1, 0, 0)
    elseif eventName == "Skill31_healTeam" then
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill31HealMagic, 1, 0, 0)
            elseif self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill31HealMagic2, 1, 0, 0)
            end
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._healTeamEffect, 1, 0, 0)
        end
    end
    --技能3-防护罩
    if eventName == "Skill32_healAll" then
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill32HealMagic, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill4AtkUp, 1, 0, 0)
            end
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._healTeamEffect, 1, 0, 0)
        end
        if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill32HealMagic, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill4AtkUp, 1, 0, 0)
        end
    end
    --极限技
    if skillActionId == self._limitSkill and eventName == "Limit_heal" then
        self:ResolveLimitHeal()
    end
end

--[二形态重做] 颂奏层数（属性48）消耗监听：每累计消耗120点（12层）→ 大颂奏+1（Mod2专属段），与技能解耦，表侧改消耗不影响此逻辑
--[天赋树] 2026-10-12 方案B：重同步段改为双形态生效——属性48是唯一权威，任何清层路径（变身帧事件/10531263清层单/濒死）都在此对齐lua计数并兜底换组
--  背景：lv4_2B共鸣借还是Mod1第一条"清层但不进极昼"的路径，暴露出Mod1缺"清层后换回SG01"兜底
--  （CoreManager清除分支无换组；Mod1历史唯一清层=变身0.85s清完紧跟极昼换SG13，从未需要过），
--  导致满层SG02状态下被lv4_2B清层后普攻按钮卡在变身组但能量不满。大颂奏累计段保持Mod2专属不动。
---@param npcUUID number
---@param attribId number
---@param delta number
function XCharR4LivH:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= CustomEnergyGroup1 then
        return
    end
    --[已废弃-待review] 濒死清层已停用（[bug修复-死亡保层]），此分支不再触发；死亡不再消耗层数，累计器_songConsumeAcc随属性48自然保留
    --if self._isDeathClearingSong then
    --    --濒死清空不计入累计（双形态共用早退：死亡时计数已清零，重同步亦无意义）
    --    self._isDeathClearingSong = false
    --    self._songConsumeAcc = 0
    --    return
    --end
    if delta >= 0 then
        return
    end
    --[二形态重做] 大颂奏累计：Mod2专属
    if self._isMod2 then
        self._songConsumeAcc = self._songConsumeAcc - delta
        while self._songConsumeAcc >= 120 do
            self._songConsumeAcc = self._songConsumeAcc - 120
            local grandSong = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup2) or 0
            if grandSong < 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._grandSongAddMagic, 1, 0, 0)
            end
        end
    end
    --[天赋树] 表侧清层后同步 lua 计数（双形态生效）：颂歌祷告由帧事件清层、lv4_2B由10531263清层单清层，lua 在此对齐属性48的实际值
    local songEnergy = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) or 0
    self._coreCount = floor(songEnergy / 10)
    self._coreLevel = floor(self._coreCount / 4)
    if self._coreLevel == 0 then
        self._proxy:RemoveBuff(self._uuid, 105305001)
    end
    --不在极昼形态且未满层：普攻换回默认组
    --（变身0.85s清层时若极昼buff尚未落地会先换SG01、极昼开启handler再换SG13，几帧闪组无操作窗口，Mod2此行为9-22起已在用）
    if self._coreLevel < 3 and not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
        self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG01Id)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param ReviveType number
---@param ReviveId number
function XCharR4LivH:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, ReviveType, ReviveId)
    Base.OnNpcWaitReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, ReviveType, ReviveId)
    if npcUUID ~= self._uuid then
        return
    end
    --[bug修复-死亡保层] QA反馈：死亡后颂奏层数不清空、保持现状。属性48本身死亡不重置（C#属性组件无死亡清值逻辑），
    --原濒死清层链（计数清零+105308009清能量）整体停用；105305001/10580006表侧DyingRemove=1死亡仍会被扒，由OnSelfReviveEvent按属性48现值补挂
    --[已废弃-待review] 原濒死清层：
    --self._coreCount = 0
    --self._coreLevel = 0
    --self._proxy:RemoveBuff(self._uuid, 105305001)
    --self._proxy:RemoveBuffByKindAndCount(self._uuid, self._skill3Mod2Magic, 1)
    --self._isDeathClearingSong = true
    --self._proxy:ApplyMagic(self._uuid, self._uuid, 105308009, 1, 0, 0)
    ----标记自清理：若清空时能量已为0、事件不触发，防止标记残留误吞下次正常消耗
    --self._proxy:AddTimerTask(0.5, function()
    --    self._isDeathClearingSong = false
    --end)
    self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG01Id)
    --[bug修复] 死亡兜底：技能2派生窗口（黄道→纯挚，buff 105305004）期间死亡，立即换回默认组并清窗口倒计时
    --根因：窗口buff的DyingRemove留空=死亡不移除，走不到OnNpcRemoveBuffEvent里的换回逻辑，死后按钮卡在派生倒计时
    if self._proxy:CheckBuffByKind(self._uuid, 105305004) then
        self._proxy:RemoveBuff(self._uuid, 105305004)
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._livModSG05Id)
        self._proxy:ClearButtonCountDown(self._uuid, Ball2)
    end
    --[bug修复] 死亡兜底：第二风格强化一技能窗口（buff 10580001）期间死亡，同构问题同理还原
    if self._proxy:CheckBuffByKind(self._uuid, 10580001) then
        self._proxy:RemoveBuff(self._uuid, 10580001)
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._livModSG04Id)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
    end
end

---[bug修复-死亡保层] 复活时按属性48现值恢复颂奏层数表现：
---105305001（层数档位buff）与10580006（二形态长按条件标记）表侧DyingRemove=1死亡必被扒，属性48本身死亡不重置，故按属性现值补挂
function XCharR4LivH:OnSelfReviveEvent()
    Base.OnSelfReviveEvent(self)
    --层数计数按属性48现值重同步（与OnNpcEnergyChange的绝对值重同步同口径）
    local songEnergy = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) or 0
    self._coreCount = floor(songEnergy / 10)
    self._coreLevel = floor(self._coreCount / 4)
    if self._coreLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305001, 1, 0, self._coreLevel)
    end
    --满层且非极昼：普攻组换回变身组SG02（死亡时已重置回SG01），第二风格补挂长按条件标记（同CoreManager满层分支）
    local inCoreState = self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic)
    if self._coreLevel == 3 and not inCoreState then
        if self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1, 0, 0)
        end
        self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG02Id)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number @ delta time
function XCharR4LivH:Update(dt)
    Base.Update(self, dt)
    self:RecoverSkillProtection()
    self._npcTime = self._npcTime + dt --[天赋树] 复活存量变量：lua自计时（lv5_1极昼刷新算buff已流逝时间用）
    self:UpdateGrandSongTimer(dt) --[二形态重做] 大颂奏计时
end

---@param eventType number
---@param eventArgs userdata
function XCharR4LivH:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

--[bug修复] 极限技在生效帧按队友当前状态结算，不使用起手快照或共享名单
function XCharR4LivH:ResolveLimitHeal()
    local proxy = self._proxy
    local caster = self._uuid
    local healTargets = {}
    local reviveTargets = {}
    for _, uuid in ipairs(proxy:GetPlayerNpcList()) do
        if uuid ~= 0 and uuid ~= caster and proxy:CheckNpc(uuid) then
            if not proxy:IsNpcDead(uuid) then
                healTargets[#healTargets + 1] = uuid
            elseif not proxy:CheckNpcFullActionState(uuid, Revive, ENpcReviveSubState.Reviving) then
                reviveTargets[#reviveTargets + 1] = uuid
            end
        end
    end

    for _, uuid in ipairs(healTargets) do
        if proxy:CheckNpc(uuid) and not proxy:IsNpcDead(uuid) then
            proxy:ApplyMagic(caster, uuid, self._limitHeal, 1, 0, 0)
            proxy:ApplyMagic(caster, uuid, self._healTeamEffect, 1, 0, 0)
        end
    end
    proxy:ApplyMagic(caster, caster, self._limitHeal, 1, 0, 0)
    proxy:ApplyMagic(caster, caster, self._healSelfEffect, 1, 0, 0)

    for _, uuid in ipairs(reviveTargets) do
        if proxy:IsNpcDead(uuid) and not proxy:CheckNpcFullActionState(uuid, Revive, ENpcReviveSubState.Reviving) then
            proxy:ReviveNpc(caster, uuid)
            proxy:ApplyMagic(caster, uuid, 1000477, 1, 0, 0)
            proxy:ApplyMagic(caster, uuid, 1000478, 1, 0, 0)
        end
    end
end

---@return nil
function XCharR4LivH:RecoverSkillProtection()
    if not self._skillProtectionRecoveryPending then
        return
    end

    local proxy = self._proxy
    local uuid = self._uuid
    -- 接管后等快照就绪且没有当前动作再清，避免移除仍在施放或后摇中的共用保护。
    if proxy:TryGetCurrentAction(uuid) then
        return
    end

    self._skillProtectionRecoveryPending = false
    if proxy:CheckBuffByKind(uuid, SKILL_ARMOR_30_KIND) then
        proxy:RemoveBuff(uuid, SKILL_ARMOR_30_KIND)
    end
    if proxy:TryGetCurrentAction(uuid) then
        self._skillProtectionRecoveryPending = true
        return
    end
    if proxy:CheckBuffByKind(uuid, SKILL_ARMOR_50_KIND) then
        proxy:RemoveBuff(uuid, SKILL_ARMOR_50_KIND)
    end
    if proxy:TryGetCurrentAction(uuid) then
        self._skillProtectionRecoveryPending = true
        return
    end
    if proxy:CheckBuffByKind(uuid, SKILL_DAMAGE_REDUCTION_KIND) then
        proxy:RemoveBuff(uuid, SKILL_DAMAGE_REDUCTION_KIND)
    end
end

function XCharR4LivH:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    --[二形态重做] 监听颂奏层数能量（属性48）变化，大颂奏累计消耗判定用
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
end

-- 被弹刀方同步确认多人强弹刀成功后，播放角力反馈后撤动作。（照 Char_1055 范式）
function XCharR4LivH:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    if not self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy)
        or not GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_MultiInteract }) then
        return
    end

    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, MultiParryAction)
end

---@param listType number
function XCharR4LivH:TeamListManager(listType)
    --type = 1：非濒死队友单位列表；type = 2：濒死队友单位列表
    self._teamCount = 0 --队伍人数记录每次进入进行初始化，下方for函数遍历后重新赋值统计队友数量；
    --遍历列表看看现在有多少玩家
    -- 代理返回本次独立列表；在原列表上压缩有效队友，避免额外创建过滤结果。
    local allTeamList = self._proxy:GetPlayerNpcList()
    self._teamList = allTeamList
    local allCount = 0 --整队包括自己有多少人
    for i, v in ipairs(allTeamList) do
        allCount = i
    end
    if listType == 1 then
        local uuid = 0
        local count = 1
        local storedCount = 0
        for i = 1, allCount do
            uuid = allTeamList[i]
            if not uuid or uuid == self._uuid or uuid == 0 then
                goto continue
            end
            if not (self._proxy:CheckNpcFullActionState(uuid, Revive, -1) or self._proxy:CheckNpcFullActionState(uuid, Death, -1)) then
                self._teamList[count] = uuid
                storedCount = count
                if count == 1 then
                    count = count + 1
                end
                self._teamCount = count
            end
            ::continue::
        end
        for i = storedCount + 1, allCount do
            allTeamList[i] = nil
        end
    end

    if listType == 2 then
        local uuid = 0
        local count = 1
        local storedCount = 0
        for i = 1, allCount do
            uuid = allTeamList[i]
            if not uuid or uuid == self._uuid or uuid == 0 then
                goto continue
            end
            if self._proxy:CheckNpcFullActionState(uuid, Revive, -1) or self._proxy:CheckNpcFullActionState(uuid, Death, -1) then
                self._teamList[count] = uuid
                storedCount = count
                if count == 1 then
                    count = count + 1
                end
                self._teamCount = count
            end
            ::continue::
        end
        for i = storedCount + 1, allCount do
            allTeamList[i] = nil
        end
    end
end

--[二形态重做] 大颂奏45s计时：进战就转，满3层停转清零，掉回2层立即重新计时
--最小颗粒度1s：dt 只做整秒 tick 闸门，判定每秒跑一次，不吃逻辑帧
---@param dt number @ delta time
function XCharR4LivH:UpdateGrandSongTimer(dt)
    if not self._isMod2 then
        return
    end
    self._grandSongTick = self._grandSongTick + dt
    if self._grandSongTick < 1 then
        return
    end
    self._grandSongTick = self._grandSongTick - 1
    --以下每秒执行一次
    local grandSong = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup2) or 0
    if grandSong >= 3 then
        self._grandSongTimer = 0
        return
    end
    self._grandSongTimer = self._grandSongTimer + 1
    if self._grandSongTimer >= 45 then
        self._grandSongTimer = 0
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._grandSongAddMagic, 1, 0, 0)
    end
end

--极昼刷新窗口秒数（对齐表侧105305002 Duration，表侧改时长需同步）
function XCharR4LivH:RefreshCoreStateByTalent()
    --防双发：FC进入事件双通道触发（间隔~3ms），+8s是加算，双发会加两遍
    if self._lastCoreStateRefreshTime >= 0 and self._npcTime - self._lastCoreStateRefreshTime < 0.5 then
        return
    end
    self._lastCoreStateRefreshTime = self._npcTime
    --核心极昼buff +8s + 特效三件套 +8s（SetBuffTimeByTemplateId实测=加算，XBuff.SetTime/ChangeTime同算法：Duration+value）
    self._proxy:SetBuffTimeByTemplateIdOptimise(self._coreStateMagic, CORE_STATE_REFRESH_SEC, 0, 0)
    self._proxy:SetBuffTimeByTemplateIdOptimise(10536011, CORE_STATE_REFRESH_SEC, 0, 0)
    self._proxy:SetBuffTimeByTemplateIdOptimise(10536012, CORE_STATE_REFRESH_SEC, 0, 0)
    self._proxy:SetBuffTimeByTemplateIdOptimise(10536013, CORE_STATE_REFRESH_SEC, 0, 0)
    --第一风格：刷新回裁决I时同步恢复释放条件，避免只切普攻组却仍停在裁决II段位
    if not self._isMod2 and self._proxy:CheckBuffByKind(self._uuid, CORE_LASER_SECOND_STAGE) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, CORE_LASER_SECOND_STAGE, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, CORE_LASER_FIRST_STAGE, 1, 0, 0)
    end
    --普攻组重置裁决1段组 + 按钮倒计时重走
    self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG13Id)
    self._proxy:StartButtonCountDown(self._uuid, Attack, CORE_STATE_REFRESH_SEC)
    --脚本计时器收口真实窗口：到点手动删除特效+核心极昼buff（极昼移除走存量handler：满层coreLevel==3→SG02变身组，可立刻再变身）
    --[天赋树] 连续刷新修复（2026-11-12）：每次刷新换代，旧计时器到点直接作废，只认最后一次刷新
    self._coreStateRefreshGen = self._coreStateRefreshGen + 1
    local armedGen = self._coreStateRefreshGen
    self._proxy:AddTimerTask(CORE_STATE_REFRESH_SEC, function()
        --守卫1：极昼已提前结束（裁决II退极昼/死亡）→ 无事发生
        if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
            return
        end
        --守卫2：本轮刷新已被更新的刷新/新一轮极昼顶替（代数变了）→ 旧计时器不杀新窗口
        if self._coreStateRefreshGen ~= armedGen then
            return
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536011, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536012, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536013, 0)
        self._proxy:RemoveBuff(self._uuid, self._coreStateMagic)
    end)
end

---@param isAdd boolean
---@param count number
function XCharR4LivH:CoreManager(isAdd, count)
    --核心被动添加逻辑
    if isAdd == true and self._coreLevel < 3 then
        self._coreCount = self._coreCount + count
        if self._coreCount > 12 then
            self._coreCount = 12
        end
        local level = floor(self._coreCount / 4)
        if self._coreLevel < level then
            local addCount = level - self._coreLevel --用于决定后续核心magic要给多少层，第一风格的治疗子弹给多少个
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105305001, 1, 0, addCount)
            --第一风格逻辑：核心被动治疗【援助治疗】，筛查队友状态并建立队友列表，直接施加治疗magic（不再发射子弹，即时生效）
            --颂奏每累计4层触发一次；addCount=本次入账跨过的4层门槛数（正常逐层攒时恒为1），作为count传入保持等价
            if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
                self:TeamListManager(1)
                for i, v in ipairs(self._teamList) do
                    self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._coreHealHitMagic, 1, 0, addCount)  --1053080012 瞬发治疗
                    self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._coreHealHitEffect, 1, 0, addCount) --1053080013 瞬发治疗特效
                    self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._coreHealDotMagic, 1, 0, addCount)  --1053080011 dot
                end
                --极昼自己只吃dot，不吃瞬发治疗和特效
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreHealDotMagic, 1, 0, addCount)
            end
            --第一风格逻辑：【援助治疗】逻辑END
        end
        self._coreLevel = self._proxy:GetBuffStacks(self._uuid, 105305001)
        --[天赋树] lv5_1A 极昼中立刻给层可能在本函数内顶到满层：极昼期间普攻键必须保持极昼组（SG13/SG14），
        --满层换组（SG02变身组）只在非极昼时执行；极昼结束事件里本就有满层换组检查，会自然接上
        
        local inCoreState = self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic)
        if self._coreLevel == 3 then
        end
        --第一风格：核心长按普攻开启
        if self._coreLevel == 3 and not inCoreState then
            if self._proxy:CheckBuffByKind(self._uuid, self._livMod1) then
                self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG02Id)
            end
        end
        --[二形态重做] 第二风格：满12层换上核心技能组SG02（颂歌祷告）
        if self._coreLevel == 3 and not inCoreState and self._proxy:CheckBuffByKind(self._uuid, self._livMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1, 0, 0)
            self._proxy:SetSkillGroup(self._uuid, Attack, self._livModSG02Id)
        end
    end
    --核心被动清除逻辑
    if isAdd == false then
        self._coreCount = self._coreCount - count
        if self._coreCount <= 0 then
            self._coreCount = 0
        end
        self._coreLevel = self._coreLevel - floor(count / 4)
        if self._coreLevel <= 0 then
            self._coreLevel = 0
        end
        -- 普攻组随核心能量变化的同步由 OnNpcEnergyChange 处理。
        if self._coreLevel == 0 then
            self._proxy:RemoveBuff(self._uuid, 105305001)
        end
    end
end

--跳跃隐藏武器
function XCharR4LivH:OnEnterJumpWeaponHide()
    --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10536016, 1, 0, 0)
end

function XCharR4LivH:OnExitJumpWeaponShow()
    -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10536017, 1, 0, 0)
end

return XCharR4LivH
