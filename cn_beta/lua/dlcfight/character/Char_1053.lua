---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
--local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
---共斗_极昼丽芙_第一风格角色脚本
---@class XCharR4LivH : XRelinkCharBase
local XCharR4LivH = XDlcScriptManager.RegCharScript(1053, "XCharR4LivH", Base)
function XCharR4LivH:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcSoftLockTargetConfig(self._uuid, 2)
    self._teamList = {}
    self._teamCount = 0
    --风格标记BUFF：决定了下面某些逻辑只有第一风格会跑or第二风格会跑~(●'◡'●)~
    self._LivMod1 = 10535001
    self._LivMod2 = 10580005
    --风格技能组ID管理
    self._LivMod2_SG15Id = 105815 --第二风格专属强化1技能
    self._isMod2 = self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) --[二形态重做] 当前是否第二形态
    --通用技能组ID初始化
    if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
        --XLog.Warning("第一风格通用技能组初始化")
        self._LivMod_SG01Id = 105301
        self._LivMod_SG02Id = 105302
        self._LivMod_SG04Id = 105304
        self._LivMod_SG05Id = 105305
        self._LivMod_SG07Id = 105307
        self._LivMod_SG08Id = 105308
        self._LivMod_SG12Id = 105312
        self._LivMod_SG13Id = 105313
        self._LivMod_SG14Id = 105314
    elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
        --XLog.Warning("第二风格通用技能组初始化")
        self._LivMod_SG01Id = 105801
        self._LivMod_SG02Id = 105802
        self._LivMod_SG04Id = 105804
        self._LivMod_SG05Id = 105805
        self._LivMod_SG07Id = 105807
        self._LivMod_SG08Id = 105808
        self._LivMod_SG12Id = 105812
        self._LivMod_SG13Id = 105813
        self._LivMod_SG14Id = 105814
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
    self._cureLaunchId = { [1] = 10539907, [2] = 10539908 }
    self._cureMissileId = { [1] = 10539905, [2] = 10539906 }
    --治疗magicID
    self._healTeamEffect = 105306019
    self._healSelfEffect = 105306020
    self._coreHealDotMagic = 1053080011
    self._coreHealHitMagic = 1053080012
    self._skill31HealMagic = 105308002  --第一风格的治疗magic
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
    self._grandSongAddMagic = 10530804    --大颂奏+1
    self._grandSongTimer = 0              --大颂奏30s计时器（整秒计数）
    self._grandSongTick = 0               --1s tick 累计（最小颗粒度1s，不按逻辑帧跑）
    self._songConsumeAcc = 0              --颂奏层数消耗累计（属性48每消耗120点=12层→大颂奏+1）
    self._isDeathClearingSong = false     --濒死清层标记（濒死清空颂奏不计入大颂奏累计）
    --注册技能事件
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    --NPC时间
    self._npcTime = 0
    self._npcTimeTest = 0
    --[天赋树] lv5_1 极昼刷新用：极昼开启时刻 / 上次刷新时刻（防FC双通道双发，SetBuffTimeByTemplateId是加算不能双发）
    self._coreStateEnterNpcTime = 0
    self._lastCoreStateRefreshTime = -1
    --[天赋树] 极昼窗口代数（2026-11-12 bug修复）：每次极昼开启/刷新 +1，收口计时器只认自己那一代
    --旧令牌=开启时刻，连续刷新时极昼未重开、时刻不变 → 上一轮计时器到点误杀刷新后的窗口
    self._coreStateRefreshGen = 0

    --[天赋树测试] 进战自动挂天赋buff，正式上线前整段删除（grep「天赋树测试」一处不留）
    --用法：要测的节点把等级改成1~5，不测的注释掉或填0；2026-10-14 提交前整段注释，恢复测试=去掉下面块注释
    self._talentTestSwitch = false   --总开关：false=关闭测试
    self._talentTestList = {
        --[buffId] = 天赋等级
        [10531201] = 1,  --lv2_1  进极昼形态技能3 CD-10s（大节点恒定1级）
        [10531202] = 5,  --lv2_1A 苍色穹壁CD-5s/级
        [10531203] = 5,  --lv2_1B 治疗增幅+20%/级 10s
        [10531204] = 1,  --lv4_1  备弹：被动治疗叠层，技能1每层+1子弹（大节点恒定1级）
        [10531205] = 5,  --lv4_1A 技能3治疗叠备弹1层/级
        [10531206] = 5,  --lv4_1B 每层备弹增伤0技能1 10%/级
        [10531207] = 1,  --lv4_2  纯挚宣誓窗口普攻尾段+1颂奏（大节点恒定1级）
        [10531208] = 5,  --lv4_2A 黄道恩典/纯挚宣誓后暴伤+7%/级
        [10531209] = 5,  --lv4_2B 共鸣借还：耗层增伤+概率回层
        [10531210] = 1,  --lv5_1  FC联动：进FC刷技能1/2CD+满颂奏+FC期间进极昼全队祈光（大节点恒定1级）
        [10531211] = 5,  --lv5_1A FC期间开始释放裁决辉迹I/II立刻+颂奏（天赋级层/次，满级5层/次）
        [10531212] = 1,  --lv7_1  终焉审判：OD Break目标易伤+25%整个窗口（大节点恒定1级）
        [10531213] = 5,  --lv7_1A 终焉审判全队暴击率+5%/级
        [10531214] = 5,  --lv7_1B 终焉审判全队暴伤+10%/级
        [10531215] = 1,  --lv7_2  破晓：破韧QTE后攻击力+40% 8s（大节点恒定1级）
        [10531216] = 5,  --lv7_2A 破晓攻击力额外+8%/级
        [10531217] = 5,  --lv7_2B 破韧QTE后团队极限技能量+15/20/25/30/35
        [10531218] = 1,  --lv9_1  进极昼强化下一次长夜祈光：全队圣光祈祷攻+30% 8s（大节点恒定1级）
        [10531219] = 5,  --lv9_1A 圣光祈祷伤害上限+6%/级
        [10531220] = 5,  --lv9_1B 强化长夜dot：每秒极昼最大生命1%/级，5s
        [10531221] = 5,  --lv9_1C 苍色穹壁等效强化长夜（不耗标记）+圣光祈祷攻再+3%/级
        --↓↓ Mod2（二形态）天赋树 ↓↓
        [10581201] = 1,  --Mod2 lv2_1  大颂奏获得/消耗→伤害上限+10%/层 20s 3层（大节点恒定1级）
        [10581202] = 5,  --Mod2 lv2_1A 获得大颂奏→技能3长夜祈光CD-1/2/3/4/5s
        [10581203] = 5,  --Mod2 lv2_1B 消耗大颂奏→技能4赤染棘冠CD-2/4/6/8/10s
        [10581204] = 1,  --Mod2 lv5    FC联动：进FC刷赤染棘冠CD+大颂奏+1；FC期间赤染棘冠进/刷极昼（大节点恒定1级）
        [10581205] = 1,  --Mod2 lv7_1  致命伤害锁血3s(60sCD)+奥义蓄能；奥义消费蓄能增伤15%/层（大节点恒定1级）
        [10581206] = 5,  --Mod2 lv7_1A 赤染棘冠耗自身最大生命10~50%→治疗队友20~80%+蓄能+1
        [10581207] = 5,  --Mod2 lv7_1B 极限技→蓄能+3+奥义值40~200
        [10581208] = 1,  --Mod2 lv9_1  裁决印记：攻击10%叠层满10层光羽弥撒引爆（大节点恒定1级）
        [10581209] = 5,  --Mod2 lv9_1A 纷乱宣誓叠印记概率额外+5/10/15/20/35%（纯等级标记无脚本）
        [10581210] = 5,  --Mod2 lv9_1B 引爆+1层颂奏+引爆增伤20~100%
        [10581211] = 5,  --Mod2 lv9_1C 进战+1大颂奏（不触发LV2）；消耗大颂奏10~50%概率引爆锁定/最近目标
    } 
    --self:TalentTestApply()

end

--region EventCallBack
function XCharR4LivH:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    --[二形态重做] 监听颂奏层数能量（属性48）变化，大颂奏累计消耗判定用
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup1)
end

---@param dt number @ delta time
function XCharR4LivH:Update(dt)
    Base.Update(self, dt)
    self._npcTime = self._npcTime + dt --[天赋树] 复活存量变量：lua自计时（lv5_1极昼刷新算buff已流逝时间用）
    self:UpdateGrandSongTimer(dt) --[二形态重做] 大颂奏计时
end

---@param eventType number
---@param eventArgs userdata
function XCharR4LivH:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XCharR4LivH:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid then
        return
    end
    --直播前瞻专属代码
    --if buffId == 8005908 then
    --    self._proxy:CastAction(self._uuid,1053040)
    --end

    --技能4双镜头
    if buffId == 105305014 then
        local locktaregetid, npcid = self._proxy:GetLockTarget()--转换新索敌目标为npcuuid
        if npcid == 0 and locktaregetid == 0 then
            return
        end
        local targertangle, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, npcid)
        --XLog.Warning("角度  " ..cameraAngle)
        if cameraAngle > 185 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105303012, 1)
            --XLog.Warning("角度1  " ..cameraAngle)
        elseif cameraAngle <= 185 and cameraAngle >= 175 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030122, 1)
            --XLog.Warning("角度2  " ..cameraAngle)
        elseif cameraAngle < 175 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030121, 1)
            --XLog.Warning("角度3  " ..cameraAngle)
        end
    end
    if buffId == 105305015 then
        if self._proxy:CheckBuffByKind(self._uuid, 105303012) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105303014, 1)
            --XLog.Warning("角度1!")
        elseif self._proxy:CheckBuffByKind(self._uuid, 1053030121) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030141, 1)
            --XLog.Warning("角度3!")
        elseif self._proxy:CheckBuffByKind(self._uuid, 1053030122) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1053030142, 1)
            --XLog.Warning("角度2!")
        end
    end

    --强化一技能改变技能组
    if buffId == 10580001 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, self._LivMod2_SG15Id)
        self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Ball1, 2.5)
    end

    --强化二技能改变技能组
    if buffId == 105305004 then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, self._LivMod_SG12Id)
        self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Ball2, 4)
    end

    --极昼状态开启magic监听
    if buffId == self._coreStateMagic then
        self._coreStateEnterNpcTime = self._npcTime --[天赋树] 记极昼开启时刻（lv5_1刷新时算已流逝时间）
        self._coreStateRefreshGen = self._coreStateRefreshGen + 1 --[天赋树] 新一轮极昼：作废所有旧收口计时器
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536011, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536012, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10536013, 1)
        --极昼状态切换普攻替换为长按普攻1
        --self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._LivMod_SG08Id)——7.0版本优化修改，现在形态1技能4改为防护罩【苍色穹壁】，形态2删除防护罩技能4改为全体增伤BUFF【赤染棘冠】
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG13Id)
        self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Attack, 8)
    end

    --[天赋树] 天赋加层标记（10531262）：天赋buff脚本(lv4_2/lv4_2B等)判定通过后挂此标记，颂奏层数统一在此入账
    --层数系统由本脚本持有（_coreCount/_coreLevel/档位buff/换组/援助治疗子弹），天赋脚本不直接碰
    if buffId == 10531262 then
        if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
            local addLayers = self._proxy:GetBuffStacks(self._uuid, 10531262) or 0
            --XLog.Warning("[天赋树Debug] Char_1053 签收加层标记10531262: addLayers =", addLayers)
            if addLayers > 0 then
                for i = 1, addLayers do
                    self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1)
                end
                self:CoreManager(true, addLayers)
            end
        else
            --XLog.Warning("[天赋树Debug] Char_1053 签收加层标记10531262，但极昼形态中，丢弃")
        end
        --极昼形态期间标记直接丢弃（极昼期间不可累计颂奏）
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531262, 0)
    end

    --[天赋树] 天赋清层标记（10531263）：天赋buff脚本(lv4_2B)挂此标记，颂奏层数统一在此清空
    --消耗走属性48，Mod2大颂奏累计自动计入（符合"按属性消耗量累计"原则）
    if buffId == 10531263 then
        --XLog.Warning("[天赋树Debug] Char_1053 签收清层标记10531263，清空颂奏层数")
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagicD120, 1)
        self:CoreManager(false, 12)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531263, 0)
    end

    --[天赋树] 补满颂奏标记（10531266）：天赋buff脚本(lv5_1进FC)挂此标记，颂奏层数统一在此补满
    --缺口以属性48实际值为准（不用_coreCount，表侧清层后属性48才是权威），入账走CoreManager正常连带档位buff/换组/援助治疗
    --极昼中也入账（2026-10-12 局测修正：进FC时极昼中丢弃会导致极昼到期后0层、FC爆发链断裂——实测补满丢弃与极昼8s到期仅差0.2s）；
    --极昼中补满顶到满层的换组由CoreManager极昼守卫压住，极昼结束事件里满层换SG02变身组自然接上，FC内可立刻再变身
    if buffId == 10531266 then
        local songEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) or 0
        local needLayers = 12 - math.floor(songEnergy / 10)
        local inCoreState = self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic)
        --XLog.Warning("[天赋树Debug] Char_1053 签收补满标记10531266: songEnergy =", songEnergy, ", needLayers =", needLayers, ", 极昼中 =", inCoreState)
        if needLayers > 0 then
            for i = 1, needLayers do
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1)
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
        local songEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) or 0
        local grantLayers = math.min(addLayers, math.max(12 - math.floor(songEnergy / 10), 0))
        --XLog.Warning("[天赋树Debug] Char_1053 签收FC裁决加层标记10531267: talentLevel =", talentLevel, ", addLayers =", addLayers, ", grantLayers =", grantLayers, ", 极昼中 =", self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic))
        if grantLayers > 0 then
            for i = 1, grantLayers do
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1)
            end
            self:CoreManager(true, grantLayers)
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10531267, 0)
    end

    --[天赋树] Mod2 lv5 极昼刷新通知标记（10581263）：FC期间已在极昼中再放赤染棘冠 → 刷新极昼状态
    --处理方案与1形态FC连续进极昼完全一致（RefreshCoreStateByTalent：+8s加算+特效三件套管理+普攻组重置+计时器收口）
    if buffId == 10581263 then
        --XLog.Warning("[天赋树Debug] Char_1053 签收Mod2 lv5极昼刷新标记10581263：调RefreshCoreStateByTalent")
        self:RefreshCoreStateByTalent()
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10581263, 0)
    end

end

function XCharR4LivH:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    --极昼状态结束技能3改回默认技能组
    if buffId == self._coreStateMagic then
        --XLog.Warning("[天赋树Debug] Char_1053 极昼形态结束(105305002移除): _coreLevel =", self._coreLevel, ", _coreCount =", self._coreCount)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305003, 1)
        --self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._LivMod_SG07Id)——7.0版本已经优化，技能3就只有治疗【长夜祈光】
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Attack)
        --检查被动层数若符合修改技能组为核心强化普攻
        if self._coreLevel == 3 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
            --第一风格：核心长按普攻开启
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG02Id)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
            --[二形态重做] 第二风格：极昼结束按层数二选一（满层SG02，否则SG01）
            if self._coreLevel == 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1)
                self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG02Id)
            else
                self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG01Id)
            end
        elseif self._coreLevel ~= 3 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
            --第一风格：以上检查都没有通过，走换回技能组逻辑
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG01Id)
        end
        --[已废弃] 旧二形态8层分两档的换组逻辑：
        --elseif self._coreLevel >= 2 and LivMod2 → 10580006 + SG02
        --elseif self._coreLevel < 2 and LivMod2 → SG01
        --[已废弃]第二风格变身被动攻击力提升buff移除
        --2026/10/29设计修改：变成进入极昼状态后获得一个攻击力提升20s的buff，不会因为退出极昼状态而清除
        --if self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
        --    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._coreAtkUp, 1)
        --end
        --XLog.Warning("极昼状态结束！！！") 
    end
    --第二风格：强化一技能还原技能组
    if buffId == 10580001 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, self._LivMod_SG04Id)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball1)
    end

    --强化二技能还原技能组
    if buffId == 105305004 then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, self._LivMod_SG05Id)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball2)
    end

end

function XCharR4LivH:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    --核心2段技能组替换
    if SkillId == self._skill32Id then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG14Id)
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

function XCharR4LivH:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    -- 技能2衔接删除
    if SkillId == self._skill21Id then
        self._proxy:RemoveBuff(self._uuid, 105305004)
    end

    --激光2段退出极昼形态
    if SkillId == self._skill33Id then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305003, 1)
    end

    --极限技复活
    if SkillId == self._limitSkill then
        self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
        self:TeamListManager(2)
        self._proxy:AddTimerTask(1, function()
            for i, v in ipairs(self._teamList) do
                --复活死去的队友并对其添加复活特效
                self._proxy:ReviveNpc(self._uuid, self._teamList[i])
                --self._proxy:ApplyMagic(self._uuid, self._teamList[i], 105306018, 1) --丽芙复活特效
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], 1000477, 1)
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], 1000478, 1)
                --print("成功复活！玩家：", uuid)
            end
        end)
    end

    --闪避反击
    if SkillId == self._counterId then
        self._proxy:RemoveBuff(self._uuid, 105305016) --移除闪避反击条件buff
    end

end

function XCharR4LivH:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    --XLog.Warning("counter成功")
    if (Type == 1) then
        --XLog.Warning("闪避成功加buff")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105305016, 1)
    end
end

function XCharR4LivH:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    -- 被动叠层
    if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
        if (eventName == "coreMagic10") then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic10, 1)
            self:CoreManager(true, 1)
            --XLog.Warning("普攻核心被动加1层")
        end
        if (eventName == "coreMagic20")  then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagic20, 1)
            self:CoreManager(true, 2)
        end
    end
    
    --第一/二风格清除12层核心能量
    if (eventName == "coreMagicD120") then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreMagicD120, 1) 
        self:CoreManager(false, 12)
        --[二形态重做] 第二形态技能3/4改为消耗大颂奏（表侧帧事件10530810），不再消耗颂奏层数
    end

    --连携弹刀自动派生逻辑
    if (eventName == "ParryCounter1") then
        --XLog.Warning("释放衔接连携弹刀第二段")
        local targetNpc = self._proxy:GetLockTarget()
        if (targetNpc == 0) or (not targetNpc) then
            --XLog.Warning("无目标丽芙第二段连携弹刀")
            self._proxy:CastAction(self._uuid, self._parryCounter1)
            return
        end
        --XLog.Warning("有目标丽芙第二段连携弹刀")
        self._proxy:CastActionToSearchTarget(self._uuid, self._parryCounter1, targetNpc)
    elseif (eventName == "ParryCounter2") then
        --XLog.Warning("释放衔接连携弹刀第三段")
        local targetNpc = self._proxy:GetLockTarget()
        if (targetNpc == 0) or (not targetNpc) then
            --XLog.Warning("无目标丽芙第三段连携弹刀")
            self._proxy:CastAction(self._uuid, self._parryCounter2)
            return
        end
        --XLog.Warning("有目标丽芙第三段连携弹刀")
        self._proxy:CastActionToSearchTarget(self._uuid, self._parryCounter2, targetNpc)
    end

    --技能4增伤
    if eventName == "Skill34_teamAtkUp" then
        if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill4AtkUp, 1)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill4AtkUp2, 1)
        end
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill4AtkUp, 1)
            elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill4AtkUp2, 1)
            end
        end
    end

    --极昼全部的治疗逻辑
    --技能3-治疗
    if eventName == "Skill31_healSelf" then
        if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill31HealMagic, 1)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill31HealMagic2, 1)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._healSelfEffect, 1)
        --XLog.Warning("Skill31_healSelf 治疗自己！")
    elseif eventName == "Skill31_healTeam" then
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill31HealMagic, 1)
            elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill31HealMagic2, 1)
            end
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._healTeamEffect, 1)
            --XLog.Warning("Skill31_healSelf 治疗队友！队友是？",self._teamList[i])
        end
    end
    --技能3-防护罩
    if eventName == "Skill32_healAll" then
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill32HealMagic, 1)
            elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
                self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._skill32HealMagic2, 1)
            end
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._healTeamEffect, 1)
            --XLog.Warning("Skill32_healAll 治疗队友！队友是？",self._teamList[i])
        end
        if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill32HealMagic, 1)
        elseif self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill32HealMagic2, 1)
        end
    end
    --极限技
    if eventName == "Limit_heal" then
        self:TeamListManager(1)
        for i, v in ipairs(self._teamList) do
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._limitHeal, 1)
            self._proxy:ApplyMagic(self._uuid, self._teamList[i], self._healTeamEffect, 1)
            --XLog.Warning("Skill32_healAll 治疗队友！队友是？",self._teamList[i])
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._limitHeal, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._healSelfEffect, 1)
    end

end

function XCharR4LivH:TeamListManager(type)
    --type = 1：非濒死队友单位列表；type = 2：濒死队友单位列表
    self._teamList = {}
    self._teamCount = 0 --队伍人数记录每次进入进行初始化，下方for函数遍历后重新赋值统计队友数量；
    --遍历列表看看现在有多少玩家
    local allTeamList = self._proxy:GetPlayerNpcList()
    local allCount = 0 --整队包括自己有多少人
    for i, v in ipairs(allTeamList) do
        allCount = i
    end
    --XLog.Warning("全队有多少人？", allCount)
    if type == 1 then
        local uuid
        local count = 1
        for i = 1, allCount do
            uuid = allTeamList[i]
            --XLog.Warning("队友是哪位？", allTeamList[i])
            if not uuid or uuid == self._uuid or uuid == 0 then
                goto continue
            end
            if not (self._proxy:CheckNpcFullActionState(uuid, ENpcAction.Revive, -1) or self._proxy:CheckNpcFullActionState(uuid, ENpcAction.Death, -1)) then
                self._teamList[count] = uuid
                if count == 1 then
                    count = count + 1
                end
                self._teamCount = count
            end
            :: continue ::
        end
    end

    if type == 2 then
        local uuid
        local count = 1
        for i = 1, allCount do
            uuid = allTeamList[i]
            --XLog.Warning("队友是哪位？", allTeamList[i])
            if not uuid or uuid == self._uuid or uuid == 0 then
                goto continue
            end
            if self._proxy:CheckNpcFullActionState(uuid, ENpcAction.Revive, -1) or self._proxy:CheckNpcFullActionState(uuid, ENpcAction.Death, -1) then
                self._teamList[count] = uuid
                if count == 1 then
                    count = count + 1
                end
                self._teamCount = count
            end
            :: continue ::
        end
    end
end

--[二形态重做] 大颂奏30s计时：进战就转，满3层停转清零，掉回2层立即重新计时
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
    local grandSong = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2) or 0
    if grandSong >= 3 then
        self._grandSongTimer = 0
        return
    end
    self._grandSongTimer = self._grandSongTimer + 1
    if self._grandSongTimer >= 30 then
        self._grandSongTimer = 0
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._grandSongAddMagic, 1)
    end
end

--[二形态重做] 颂奏层数（属性48）消耗监听：每累计消耗120点（12层）→ 大颂奏+1（Mod2专属段），与技能解耦，表侧改消耗不影响此逻辑
--[天赋树] 2026-10-12 方案B：重同步段改为双形态生效——属性48是唯一权威，任何清层路径（变身帧事件/10531263清层单/濒死）都在此对齐lua计数并兜底换组
--  背景：lv4_2B共鸣借还是Mod1第一条"清层但不进极昼"的路径，暴露出Mod1缺"清层后换回SG01"兜底
--  （CoreManager清除分支无换组；Mod1历史唯一清层=变身0.85s清完紧跟极昼换SG13，从未需要过），
--  导致满层SG02状态下被lv4_2B清层后普攻按钮卡在变身组但能量不满。大颂奏累计段保持Mod2专属不动。
function XCharR4LivH:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= ENpcAttrib.CustomEnergyGroup1 then
        return
    end
    if self._isDeathClearingSong then
        --濒死清空不计入累计（双形态共用早退：死亡时计数已清零，重同步亦无意义）
        self._isDeathClearingSong = false
        self._songConsumeAcc = 0
        return
    end
    if delta >= 0 then
        return
    end
    --[二形态重做] 大颂奏累计：Mod2专属
    if self._isMod2 then
        self._songConsumeAcc = self._songConsumeAcc - delta
        while self._songConsumeAcc >= 120 do
            self._songConsumeAcc = self._songConsumeAcc - 120
            local grandSong = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2) or 0
            if grandSong < 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, self._grandSongAddMagic, 1)
            end
        end
    end
    --[天赋树] 表侧清层后同步 lua 计数（双形态生效）：颂歌祷告由帧事件清层、lv4_2B由10531263清层单清层，lua 在此对齐属性48的实际值
    local songEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) or 0
    self._coreCount = math.floor(songEnergy / 10)
    self._coreLevel = math.floor(self._coreCount / 4)
    if self._coreLevel == 0 then
        self._proxy:RemoveBuff(self._uuid, 105305001)
    end
    --不在极昼形态且未满层：普攻换回默认组
    --（变身0.85s清层时若极昼buff尚未落地会先换SG01、极昼开启handler再换SG13，几帧闪组无操作窗口，Mod2此行为9-22起已在用）
    if self._coreLevel < 3 and not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
        --XLog.Warning("[天赋树Debug] Char_1053 能量重同步换回SG01: songEnergy =", songEnergy, ", _coreCount =", self._coreCount, ", _isMod2 =", self._isMod2)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG01Id)
    end
end

--[天赋树测试] 按测试表挂天赋buff（level=天赋等级，buff脚本里 GetBuffLevel 可读）
--形态隔离（2026-10-14 用户要求）：Mod1专属节点只在第一风格发、Mod2专属(105812xx)只在第二风格发，Shared双形态都发
--Mod1专属集合（不在此列的105312xx=Shared：LV4六件10531204~09、10531211已被Mod2 LV5复用、终焉审判10531212~14）
local TalentTestMod1Only = {
    [10531201] = true, [10531202] = true, [10531203] = true,     --LV2
    [10531210] = true,                                           --LV5 lv5_1
    [10531215] = true, [10531216] = true, [10531217] = true,     --LV7 破晓系
    [10531218] = true, [10531219] = true, [10531220] = true, [10531221] = true, --LV9
}

function XCharR4LivH:TalentTestApply()
    if not self._talentTestSwitch then
        return
    end
    local applied, skipped = 0, 0
    for buffId, level in pairs(self._talentTestList) do
        local isMod2Talent = buffId >= 10581200 and buffId < 10581300
        local skip = level <= 0
            or (self._isMod2 and TalentTestMod1Only[buffId])      --Mod1专属不在第二风格发
            or (not self._isMod2 and isMod2Talent)               --Mod2专属不在第一风格发
        if not skip then
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, level)
            applied = applied + 1
        else
            skipped = skipped + 1
        end
    end
    XLog.Warning("[天赋树测试] 天赋发放完成: 形态 =", self._isMod2 and "Mod2" or "Mod1", ", 发放 =", applied, ", 形态/等级过滤跳过 =", skipped)
end


--[天赋树] lv5_1 FC联动：极昼中补满颂奏时同步刷新极昼状态（2026-10-12 用户定稿v3，保体验临时版）
--对应场景：已进入极昼→大招打断进FC→lv5_1补满12层→极昼状态续上而不是8s到期退出
--⚠️临时方案：buff系统无时停判断（功能缺陷待程序修），设计预期=精确重置剩余8s（读剩余时间算差值，需GetBuffRemainTime接口）；
--现版本=+8s加算保底（刷新时剩余∈(0,8]，+8后∈(8,16]，窗口内绝不提前到期）+ 脚本8s计时器收口真实窗口：
--到点手动删除特效三件套+核心极昼buff（持续型buff不重放，+8s保持表现与核心极昼时长匹配）
local CoreStateRefreshSec = 8 --极昼刷新窗口秒数（对齐表侧105305002 Duration，表侧改时长需同步）
function XCharR4LivH:RefreshCoreStateByTalent()
    --防双发：FC进入事件双通道触发（间隔~3ms），+8s是加算，双发会加两遍
    if self._lastCoreStateRefreshTime >= 0 and self._npcTime - self._lastCoreStateRefreshTime < 0.5 then
        --XLog.Warning("[天赋树Debug] Char_1053 极昼刷新防双发跳过: 距上次刷新 =", self._npcTime - self._lastCoreStateRefreshTime)
        return
    end
    self._lastCoreStateRefreshTime = self._npcTime
    --核心极昼buff +8s + 特效三件套 +8s（SetBuffTimeByTemplateId实测=加算，XBuff.SetTime/ChangeTime同算法：Duration+value）
    self._proxy:SetBuffTimeByTemplateId(self._coreStateMagic, CoreStateRefreshSec, 0, 0)
    self._proxy:SetBuffTimeByTemplateId(10536011, CoreStateRefreshSec, 0, 0)
    self._proxy:SetBuffTimeByTemplateId(10536012, CoreStateRefreshSec, 0, 0)
    self._proxy:SetBuffTimeByTemplateId(10536013, CoreStateRefreshSec, 0, 0)
    --普攻组重置裁决1段组 + 按钮倒计时重走
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG13Id)
    self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Attack, CoreStateRefreshSec)
    --XLog.Warning("[天赋树Debug] Char_1053 极昼状态已刷新：核心+特效+8s + 普攻组SG13 + 倒计时", CoreStateRefreshSec, "s")
    --脚本计时器收口真实窗口：到点手动删除特效+核心极昼buff（极昼移除走存量handler：满层coreLevel==3→SG02变身组，可立刻再变身）
    --[天赋树] 连续刷新修复（2026-11-12）：每次刷新换代，旧计时器到点直接作废，只认最后一次刷新
    self._coreStateRefreshGen = self._coreStateRefreshGen + 1
    local armedGen = self._coreStateRefreshGen
    self._proxy:AddTimerTask(CoreStateRefreshSec, function()
        --守卫1：极昼已提前结束（裁决II退极昼/死亡）→ 无事发生
        if not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
            --XLog.Warning("[天赋树Debug] Char_1053 极昼刷新计时到点：极昼已提前结束，无需删除")
            return
        end
        --守卫2：本轮刷新已被更新的刷新/新一轮极昼顶替（代数变了）→ 旧计时器不杀新窗口
        if self._coreStateRefreshGen ~= armedGen then
            --XLog.Warning("[天赋树Debug] Char_1053 极昼刷新计时到点：窗口已换代，旧计时器作废")
            return
        end
        --XLog.Warning("[天赋树Debug] Char_1053 极昼刷新计时到点：删除特效三件套+核心极昼buff")
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536011, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536012, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 10536013, 0)
        self._proxy:RemoveBuff(self._uuid, self._coreStateMagic)
    end)
end

function XCharR4LivH:CoreManager(isAdd, count)
    --核心被动添加逻辑
    if isAdd == true and self._coreLevel < 3 then
        self._coreCount = self._coreCount + count
        --XLog.Warning("核心被动加上啦！")
        if self._coreCount > 12 then
            self._coreCount = 12
        end
        local level = math.floor(self._coreCount / 4)
        if self._coreLevel < level then
            local addCount = level - self._coreLevel  --用于决定后续核心magic要给多少层，第一风格的治疗子弹给多少个
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105305001, 1, 0, addCount)
            --[核心层数magic已废弃] self._proxy:ApplyMagic(self._uuid, self._uuid, 10530804, 1, 0, addCount) --核心层数自定义能量+1，用于UI表现
            --第一风格逻辑：核心被动治疗【援助治疗】逻辑，筛查队友状态并建立队友列表，以队友为目标释放治疗子弹
            if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
                self:TeamListManager(1)
                for i = 1, addCount do
                    for i, v in ipairs(self._teamList) do
                        --XLog.Warning("原来是你啊队友！", teamMateList[i])
                        self._proxy:LaunchMissile(self._uuid, self._teamList[i], self._cureLaunchId[i], self._cureMissileId[i], 1)
                    end
                end
            end
            --第一风格逻辑：【援助治疗】逻辑END
        end
        self._coreLevel = self._proxy:GetBuffStacks(self._uuid, 105305001)
        --[天赋树] lv5_1A 极昼中立刻给层可能在本函数内顶到满层：极昼期间普攻键必须保持极昼组（SG13/SG14），
        --满层换组（SG02变身组）只在非极昼时执行；极昼结束事件里本就有满层换组检查，会自然接上
        local inCoreState = self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic)
        if self._coreLevel == 3 then
            --XLog.Warning("[天赋树Debug] Char_1053 CoreManager满层: inCoreState(极昼中) =", inCoreState, ", 换组执行 =", not inCoreState)
        end
        --第一风格：核心长按普攻开启
        if self._coreLevel == 3 and not inCoreState then
            if self._proxy:CheckBuffByKind(self._uuid, self._LivMod1) then
                self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG02Id)
            end
        end
        --[二形态重做] 第二风格：满12层换上核心技能组SG02（颂歌祷告）
        if self._coreLevel == 3 and not inCoreState and self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1)
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG02Id)
        end
        --[已废弃-待review] 旧二形态8层换组逻辑：
        --if self._coreLevel >= 2 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) then
        --    self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill3Mod2Magic, 1)
        --    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG02Id)
        --end
    end
    --核心被动清除逻辑
    if isAdd == false then
        self._coreCount = self._coreCount - count
        if self._coreCount <= 0 then
            self._coreCount = 0
        end
        self._coreLevel = self._coreLevel - math.floor(count / 4)
        if self._coreLevel <= 0 then
            self._coreLevel = 0
        end
        --[已废弃-待review] 旧二形态低于8层换回普攻组（新设计清层同步走 OnNpcEnergyChange）：
        --if self._coreLevel < 2 and self._proxy:CheckBuffByKind(self._uuid, self._LivMod2) and not self._proxy:CheckBuffByKind(self._uuid, self._coreStateMagic) then
        --    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG01Id)
        --end
        if self._coreLevel == 0 then
            self._proxy:RemoveBuff(self._uuid, 105305001)
            --[核心层数magic已废弃] self._proxy:ApplyMagic(self._uuid, self._uuid, 10530805, 1) --核心层数自定义能量清空，用于UI表现
            --XLog.Warning("清空被动层数")
        end
    end
end

--跳跃隐藏武器
function XCharR4LivH:OnEnterJumpWeaponHide()
    --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self)
    --XLog.Warning("跳跃隐藏")
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10536016, 1)
end

function XCharR4LivH:OnExitJumpWeaponShow()
    -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self)
    --XLog.Warning("离开跳跃显示")
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10536017, 1)
end

function XCharR4LivH:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, ReviveType, ReviveId)
    Base.OnNpcWaitReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, ReviveType, ReviveId)
    if npcUUID ~= self._uuid then
        return
    end
    self._coreCount = 0
    self._coreLevel = 0
    self._proxy:RemoveBuff(self._uuid, 105305001)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._skill3Mod2Magic, 1)
    --[二形态重做] 清空48核心能量（濒死清层不计入大颂奏累计；大颂奏本身死亡不重置）
    self._isDeathClearingSong = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105308009, 1)
    --标记自清理：若清空时能量已为0、事件不触发，防止标记残留误吞下次正常消耗
    self._proxy:AddTimerTask(0.5, function()
        self._isDeathClearingSong = false
    end)
    --[核心层数magic已废弃] self._proxy:ApplyMagic(self._uuid, self._uuid, 10530805, 1)
    --XLog.Warning("极昼丽芙濒死！！！")
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._LivMod_SG01Id)
    --self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, self._LivMod_SG07Id)——7.0版本已经优化，技能3就只有治疗【长夜祈光】
    --[bug修复] 死亡兜底：技能2派生窗口（黄道→纯挚，buff 105305004）期间死亡，立即换回默认组并清窗口倒计时
    --根因：窗口buff的DyingRemove留空=死亡不移除，走不到OnNpcRemoveBuffEvent里的换回逻辑，死后按钮卡在派生倒计时
    if self._proxy:CheckBuffByKind(self._uuid, 105305004) then
        self._proxy:RemoveBuff(self._uuid, 105305004)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, self._LivMod_SG05Id)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball2)
    end
    --[bug修复] 死亡兜底：第二风格强化一技能窗口（buff 10580001）期间死亡，同构问题同理还原
    if self._proxy:CheckBuffByKind(self._uuid, 10580001) then
        self._proxy:RemoveBuff(self._uuid, 10580001)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, self._LivMod_SG04Id)
        self._proxy:ClearButtonCountDown(self._uuid, ENpcOperationKey.Ball1)
    end
end

return XCharR4LivH
