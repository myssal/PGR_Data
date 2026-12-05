--v2
-- 9021单机教学关共享配置；文本、记忆键和战斗参数均在初始化时取得。
local Config = {}

-- 创建本关配置和教学CV映射，包含键鼠轮盘文本；点位沿用场景配置组9002。
---@return table
function Config.New()
    return {
        Phase = { Welcome = 0, Basic = 10, Part = 20, Pursuit = 30, OD = 40,
            Fire = 50, Limit = 60, Chain = 70, Field = 80, Finale = 90, End = 100 },
        Memory = { Phase = 902100, Guide = 902101, GuideSerial = 902102,
            Boss = 902103, PartnerAI = 902104, PlayerUltimateReady = 902105, LimitReady = 902106,
            Partner1 = 902107, Partner2 = 902108, Objective = 902109, PursuitReady = 902110,
            BossNormalAI = 902111, BossIntroStarted = 902112, BossAIWarning = 902113, Small = 902114, ExitStage = 902115 },
        Npc = { Small = 9909, Boss = 8006, Partner1 = 9908, Partner2 = 1603, Common = 1200 },
        Spot = { Player = 1, Center = 4, Small = 4, Boss = 5,
            Partner1 = 2, Partner2 = 3 }, -- PB1玩家、PB2/PB3队友、Center小怪、BOSS白龙。
        EntryTiming = { -- 本关入场覆写，单位秒；删掉某字段即回退公共时序。
            Normal = {
                screenEffectStartDelay = 0.3, -- 加载界面关闭后，等待屏幕特效起播。
                playerFadeDelay = 1, -- 屏幕特效起播后，等待角色出现。
                playerFadeDuration = 0.5, -- 角色淡入持续时间。
                screenEndTime = 1.5, -- 屏幕特效起播后，到屏幕特效结束。
                timelineStartTime = 2.0 }, -- 屏幕特效起播后，到开始欢迎文本；首个小怪出场才开放操作。
            Switch = { screenEffectStartDelay = 0, playerFadeDelay = 1,
                playerFadeDuration = 1, screenEndTime = 2.5, timelineStartTime = 2.5 } },
        DebugFCPosition = true, -- 临时定位FC前后真实位置；复现后可设false关闭日志，不修改站位。
        BossRevealDelay = 1, -- 小怪死亡立即开始白龙介绍，文本开始后延迟白龙出场，单位秒。
        BossSpawnBackOffset = 7, -- 沿小怪点至白龙点方向后退，单位米。
        BossAggroLineBuff = 8052119, -- 白龙仇恨连线专用Buff及Kind；本关收到添加事件后移除，仅隐藏表现。
        BossParts = { [8001001] = 9021010, [8001003] = 9021011,
            [8001004] = 9021012, [8001006] = 9021013 }, -- 部位破坏系数由B005配置，部位阶段防御对齐木桩。
        PartStateBroken = 2, PartAttribState = 4, PartPollInterval = 0.2,
        Tip = { BossAttackWarning = 902101, BossAttackWarningDuration = 3 }, -- 横幅显示时长，结束关闭横幅后开启白龙普通进攻AI。
        PartDefaultLock = 8001001, -- 白龙头部锁定ID。
        PursuitGuideDelay = 1.2, -- 白龙真实破韧后，等待倒地演出再开启QTE与时停教程，单位秒。
        PursuitAdvanceDelay = 1.5, -- 点击追击技按钮确认教程后，延迟进入狂怒值教学，单位秒。
        ODStartRate = 0.95, -- 狂怒值介绍时设置90%初始值，后续使用原生受击增长。
        PartnerAttackCombos = { [9908] = { 1051001, 1051002, 1051003, 1051004, 1051005 },
            [1603] = { 1053001, 1053002, 1053003, 1053004, 1053005, 1053006 } }, -- 普攻主体结束后接下一段，整套循环后等待PartnerAttackInterval。
        ODCombatTime = 4, ODSkillGuideDelay = 4, -- 实际进入OD后的战斗时长；喷火实际起手后的极限技引导延迟，单位秒。
        PartnerSpawnOffsets = { { x = -2.5, y = 0, z = -3 }, { x = 2.5, y = 0, z = -3 } }, -- 相对玩家朝向白龙的局部坐标：左右偏后。
        PrecreateOffsets = { Small = { x = -35, y = 0, z = -15 },
            Boss = { x = 35, y = 0, z = -15 }, Partner1 = { x = -30, y = 0, z = -15 },
            Partner2 = { x = 30, y = 0, z = -15 } }, -- 初始化时藏在场边，基准为Center；正式出场只移位并显示。
        PartnerDenglongTiming = 18, -- 沿用白毛角色脚本的登龙下劈衔接窗口。
        PartnerEntryAnimationLayer = 1, PartnerNormalAnimationLayer = 0, -- 登龙使用大太刀层，结束恢复普通攻击层。
        PartnerCameraBuffs = { -- 教学AI出场技能的镜头偏移/旋转/FOV，NpcAddBuff中即时移除；不移除攻击特效。
            [105303007] = true, [1053030071] = true, [1053030073] = true,
            [10516103] = true, [10516104] = true, [10516106] = true, [10516107] = true,
            [10516111] = true, [10516112] = true,
            [10516214] = true, [10516215] = true, [10516217] = true, [10516218] = true,
            [10516219] = true, [10516220] = true, [10516221] = true },
        PartnerStyleMagics = { 1051001, 10535001 }, -- 白毛与极昼第一分支标记，决定原技能帧事件是否生成伤害子弹。
        BossNormalAttackInterval = 1.5, -- 教学白龙每次普通小技能结束后至少等待的秒数；不改变动作速度或强制技能时序。
        BossNormalSkillSequence = { { 28, 0 }, { 3, 0 }, { 4, 0 } }, -- 小挥爪、二连前咬、扫爪拍地；无OD技能。
        Guide = { Welcome = 9021101, Basic = 9021102, Boss = 9021103,
            PartIntro = 9021104, LockPC = 9021105, LockMobile = 9021106, LockKeyboard = 9021116,
            PartDamage = 9021107, PartPractice = 9021108, Pursuit = 9021109,
            ODWarning = 9021110, ODState = 9021111, Limit = 9021112,
            Chain = 9021113, End = 9021114, PartnerEntry = 9021115 }, -- 本关独立引导ID，丽芙登场文案及CV沿用旧教学。
        Magic = { LockLife = 1000446, UnlockLife = 1000447, LockOD = 1000465,
            UnlockOD = 1000466, EnterOD = 1000464, LockBreak = 1000467, UnlockBreak = 1000468,
            LockBreakDamage = 1000469, UnlockBreakDamage = 1000470,
            Spawn = 9022002, DisableCast = 1000415, DisableMove = 1000416, ForceBreak = 9021001, FinishDamage = 9021002, PursuitReady = 1000492 },
        Action = { BossRoar = 8005011, BossFire = 8005301, PartnerAttack = 1051001,
            PartnerUltimate = 1051091, PartnerEntry = 1051061, PartnerEntryFinish = 1051062,
            -- 丽芙FC接棒使用Attack54大招1053050；1053091是合演展示动作，不发送FC起止事件。
            HealerAttack = 1053001, HealerUltimate = 1053050, HealerEntry = 1053021,
            Final = 1200001, PlayerCannonPursuit = 1052031,
            PlayerAxePursuit = 1052073, PlayerCannonLimit = 1052068, PlayerAxeLimit = 1052074,
            PlayerCannonUltimate = 1052021, PlayerAxeUltimate = 1052022 },
        PlayerAxeBuff = 105218, PlayerLimitSkills = { Cannon = 105231, Axe = 105244 },
        SkillAction = {
            PlayerSkills = { [1052007] = true, [1052008] = true, [1052009] = true,
                [1052010] = true, [1052011] = true, [1052012] = true, [1052013] = true,
                [1052014] = true, [1052019] = true, [1052020] = true,
                [1052023] = true, [1052024] = true, [1052025] = true,
                [1052026] = true, [1052027] = true, [1052040] = true },
            PlayerPursuits = { [1052031] = true, [1052028] = true, [1052029] = true,
                [1052030] = true, [1052033] = true, [1052073] = true },
            PlayerLimits = { [1052068] = true, [1052074] = true } },
        TemporarySmall = false, SmallScriptId = 9909, -- 战斗侧专用木桩；单位及脚本由战斗侧导入。
        SmallDefaultLock = 9903001, -- 专用木桩主体HitCase锁定部位。
        SmallLife = 300, SmallDefense = 0, -- 1级七实基础攻击教学目标，实机按10秒击杀验收。
        LimitGuideAdvanceWait = 13.5, -- 引导结束后预计剩余展示时长：喷火17.566秒-引导前4秒-极限技约2.2秒，向上取整。
        FireEndAdvanceDelay = 1, -- 加在引导完成后的展示时长上；默认合计12.4秒，不等待实际喷火结束。
        LimitProtectionCheckDelay = 0.75, -- 两形态护盾帧为0.55/0.65秒，之后检查本场自身护盾是否到账。
        PlayerLimitProtection = { Armor = 105293, Shield = 105294 }, -- 缺失时补原技能效果，不创建教学专用护盾。
        PlayerLife = 8115, -- 主干喷火三段伤害1644+3900+7440=12984；90%生命护盾+70%生命承伤预算，结束约剩30%。
        PlayerBossAttack = 5500, -- 部位破坏任务出现时覆写的攻击绝对值；此前保持一级攻击105。
        ScaleBossDamageLimitWithAttack = true, -- 白龙阶段同步提高每段伤害上限，避免增攻被技能固定上限截断。
        DebugPlayerAttributes = true, -- 白龙出场时输出实际攻击和伤害上限提升，便于实机确认生效。
        PlayerLevelOneAttributes = { -- 1052基础属性+1051005角色1级成长；生命由PlayerLife单独覆盖，速度沿用框架千倍换算。
            Life = 525,
            Attack = 105,
            AttackIntensity = 0,
            Defense = 650,
            DefensePierceP = 0,
            CritP = 500,
            CritResistanceP = 0,
            CritDmgRateP = 15000,
            CritDmgRateReductionP = 0,
            ShieldEfficiencyP = 0,
            ShieldAmpP = 0,
            ShieldReductionP = 0,
            ShieldGainBonusP = 0,
            ShieldGainReductionP = 0,
            PhysicalAmpP = 0,
            Element1AmpP = 0,
            Element2AmpP = 0,
            Element3AmpP = 0,
            Element4AmpP = 0,
            PhysicalReductionP = 0,
            Element1ReductionP = 0,
            Element2ReductionP = 0,
            Element3ReductionP = 0,
            Element4ReductionP = 0,
            PhysicalPierceP = 0,
            Element1PierceP = 0,
            Element2PierceP = 0,
            Element3PierceP = 0,
            Element4PierceP = 0,
            SignalSkillDmgAmpP = 0,
            CoreSkillDmgAmpP = 0,
            NormalAtkDmgAmpP = 0,
            ExSkillDmgAmpP = 0,
            HuntSkillDmgAmpP = 0,
            SignalSkillDmgReductionP = 0,
            SpecialSkillDmgReductionP = 0,
            NormalAtkDmgReductionP = 0,
            ExSkillDmgReductionP = 0,
            HuntSkillDmgReductionP = 0,
            ThreatRate = 10000,
            CharacterValue = 200,
            ExSkillPoint = 1000,
            IdleSpinningSpeed = 1,
            RunSpinningSpeed = 1,
            DodgeEnergy = 1000,
            JumpEnergy = 1000,
            DodgeEnergyRegen = 120,
            JumpEnergyRegen = 5,
            -- 自定义能量上限由角色出生Buff/脚本初始化，一级属性覆写不清零核心与陨星容量。
            Speed = 5500,
            RunSpeedCOE = 1000,
            WalkSpeedCOE = 200,
            SprintSpeedCOE = 1300,
            JumpSpeedCOE = 1500,
            IdleJumpSpeedCOE = 350,
            WalkJumpSpeedCOE = 200,
            SprintJumpSpeedCOE = 1300,
            RunStartJumpSpeedCOE = 800,
            SprintStartJumpSpeedCOE = 800,
            RotationSpeed = 15000,
            DmgReduction = 0,
            BlockRate = 0,
            BlockReduction = 0,
            Attack1AmpP = 0,
            Attack2AmpP = 0,
            Attack3AmpP = 0,
            Attack4AmpP = 0,
            Attack5AmpP = 0,
            Attack6AmpP = 0,
            Attack7AmpP = 0,
            DmgLimitP = 0,
            Bonus1RateP = 0,
            Bonus2RateP = 0,
            Bonus3RateP = 0,
            BonusDmgP = 0,
            WeakAmpP = 0,
            HealAmpP = 0,
            BreakDmg = 100,
            BreakDmgP = 0,
            BreakGauge = 0,
            BreakGaugeRecoveryRateP = 0,
            BreakGaugeReductionCOE = 0,
            OverDrive = 0,
            OverDriveBreakTime = 0,
            OverDriveStackP = 0,
            OverDriveDecreaseP = 0,
            OverDriveDecreaseSpeed = 0,
            OverDriveRaiseLimit = 0,
            OverDriveDecreaseLimit = 0,
            CauseDamageThreatCoe = 35000,
            ReviveValue = 1500,
            DmgAmplification = 0,
            CooldownReduction = 0,
            DodgeIncreaseP = 0,
            BlockIncreaseP = 0,
            RelinkChainSkillAmpP = 0,
            BonusDmgP2 = 0,
            BonusDmgP3 = 0,
            DefenseReductionP = 0,
            Element5AmpP = 0,
            Element5ReductionP = 0,
            Element5PierceP = 0,
            AnyDmgAmpP = 0,
            PhysicalAmpP2 = 0,
            Element1AmpP2 = 0,
            Element2AmpP2 = 0,
            Element3AmpP2 = 0,
            Element4AmpP2 = 0,
            Element5AmpP2 = 0,
            AnyDmgAmpP2 = 0,
            SignalSkillDmgAmpP2 = 0,
            NormalAtkDmgAmpP2 = 0,
            ExSkillDmgAmpP2 = 0,
            CoreSkillDmgAmpP2 = 0,
            PhysicalWeaknessP = 0,
            Element1WeaknessP = 0,
            Element2WeaknessP = 0,
            Element3WeaknessP = 0,
            Element4WeaknessP = 0,
            Element5WeaknessP = 0,
            SignalSkillWeaknessP = 0,
            NormalAtkWeaknessP = 0,
            ExSkillDmgWeaknessP = 0,
            CoreSkillWeaknessP = 0,
            PhysicalResistanceReductionP = 0,
            Element1ResistanceReductionP = 0,
            Element2ResistanceReductionP = 0,
            Element3ResistanceReductionP = 0,
            Element4ResistanceReductionP = 0,
            Element5ResistanceReductionP = 0,
            HeavyEnergy = 0,
            DamageTypeHeavyDmgAmpP = 0,
            DamageTypeQteDmgAmpP = 0,
            DamageTypeEntryDmgAmpP = 0,
            DamageTypeHeavyDmgAmpP2 = 0,
            DamageTypeQteDmgAmpP2 = 0,
            DamageTypeEntryDmgAmpP2 = 0,
            DamageTypeHeavyWeaknessP = 0,
            DamageTypeQteWeaknessP = 0,
            DamageTypeEntryWeaknessP = 0,
            BreakResistP = 0,
            TransformSkillEnergy1 = 0,
            TransformSkillEnergy2 = 0,
            HealTakenAmpP = 0,
            PartPierceP = 0,
            PartDestructionAmpP = 0,
            ExtraDmgP = 0,
            DamageConversionP = 0,
            ExSkillPointRecoveryP = 0,
        },
        LowLifeRate = 0.2, FireLowLifeTime = 8.0, FirePauseTime = 9.5,
        ChainWindow = 30, TeamEnergy = 300, PartnerAttackInterval = 2.5,
        Objective = { -- 只配置整段教学结束后仍需玩家完成的操作目标，不为说明台词生成任务。
            [9021102] = 90210202, -- 基础战斗讲解结束：正常击败木桩即可。
            [9021108] = 90210206,
            [9021111] = 90210209, -- OD战斗开始击败光煌龙。
            [9021113] = 90210210 }, -- 进入FC领域后改为乘胜追击，最终击杀后关闭。
        ObjectiveDuringGuide = { [9021111] = true }, -- 用户要求OD状态说明时同步显示战斗任务。
        PersistentObjective = 90210209, -- 击败光煌龙：保持到FC领域替换目标。
        FieldObjective = 90210210, -- 乘胜追击：进入FC领域显示，白龙被最终伤害击杀后关闭。
        ObjectiveProcess = 90005200, -- 复用现有空进度字符串，不显示计数。
        PartnerEntryCV = { Kind = 1053, Action = 25 },
        Victory = { -- 白龙死亡表现与结束台词完成后，播放3秒退出横幅，再用连战切关屏幕特效收尾。
            BossDeathLaserMagic = 9002001, BossDeathMagic = 9002002, PlayerInvincibleMagic = 9001021, -- 复用9002激光与爆炸死亡表现。
            BossDeathEffectDuration = 6, -- 教学关按指定的6秒死亡表现计时，不使用特效资源生命周期。
            ExitTip = 902102, ExitTipDuration = 3, -- 结束台词后显示退出模拟推演横幅。
            ExitScreenEffect = 900102, ExitDelay = 2, -- 横幅关闭后播放连战切关屏幕特效，从实际起播时计时退出。
            SoundId = 7115, PlayerCVDelay = 1, LevelCVKind = 1200 },
        FinalRetryDelay = 2,
        AudioCVKind = 1200, -- 沿用9001塞莉卡画外音类别，教学台词通过FightCV查询实际CVID。
        Audio = { -- 引导ID映射FightCV的ActionID；CVID填写在FightCV.tab，不作为CueID直接播放。
            [9021101] = 101, -- ac63_Relink_JiaoXue_001_Celica
            [9021102] = 102, -- ac63_Relink_JiaoXue_002_Celica
            [9021103] = 103, -- ac63_Relink_JiaoXue_003_Celica
            [9021104] = 104, -- ac63_Relink_JiaoXue_004_Celica
            [9021105] = 105, -- ac63_Relink_JiaoXue_005_Celica
            [9021106] = 106, -- ac63_Relink_JiaoXue_006_Celica
            [9021107] = 107, -- ac63_Relink_JiaoXue_007_Celica
            [9021108] = 108, -- ac63_Relink_JiaoXue_008_Celica
            [9021109] = 109, -- ac63_Relink_JiaoXue_009_Celica
            [9021110] = 110, -- ac63_Relink_JiaoXue_010_Celica
            [9021111] = 111, -- ac63_Relink_JiaoXue_011_Celica
            [9021112] = 112, -- ac63_Relink_JiaoXue_012_Celica
            [9021113] = 113, -- ac63_Relink_JiaoXue_013_Celica
            [9021114] = 114, -- ac63_Relink_JiaoXue_014_Celica
            [9021116] = 106, -- 键鼠轮盘提示沿用原滑动说明配音；新增O键文字不新增配音。
        },
    }
end

return Config
