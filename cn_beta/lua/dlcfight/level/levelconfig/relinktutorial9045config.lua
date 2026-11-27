--v4
-- Relink教学关2共享配置：巴拉德红/黄/紫警戒，蓝色警戒切换预召唤白龙并进入对决。
local Config = {}

-- 创建本关配置和教学CV行为映射；无文本引导保留遮罩，角力成功开放手动派生按钮，结算不依赖派生。
---@return table
function Config.New()
    local control = "UiFightDlcCommonControl/SafeAreaContentPane/UiDlcRelinkCharacterControlPanel3(Clone)/"
    return {
        Phase = { Entry = 0, Welcome = 10, Red = 20, Yellow = 30, Light = 40,
            Heavy = 50, Switch = 60, Purple = 70, Blue = 80, Clash = 90, End = 100, Victory = 110 },
        Memory = { Phase = 904500, Player = 904501, Boss = 904502, Guide = 904503,
            GuideSerial = 904504, AllowedKey = 904505, TrialSerial = 904506,
            Role = 904507, RoleSerial = 904508, Result = 904510,
            ResetSerial = 904511, ResetApplied = 904512, WrestleRequest = 904513, ExitStage = 904514 },
        LuaEvent = 9045001, -- 本关私有通信，不占用9021或旧教学事件。
        Npc = { Lucia = 1051, Nanami = 1052, Boss = 8006, Barad = 8118 },
        Spot = { Player = 1, Center = 4 }, -- 与D002中配置组9002一致，所有练习围绕PB1布置。
        BossDistance = 8, BossPrecreateOffset = { x = 35, y = 0, z = -15 },
        BaradPrecreateOffset = { x = -35, y = 0, z = -15 },
        BossSwitchDelay = 3, -- 白龙在黑幕淡出起点播放9022002，转场结束后保留3秒加载等待再开始蓝色练习。
        AutoLockRetryDelay = 0.2, -- 巴拉德开场及换七实/白龙后普通硬锁当前BOSS，索敌就绪前按此间隔重试。
        WrestleRequestRetryDelay = 0.5, WrestleRequestTimeout = 5, -- 蓝光演示后按原生开始事件确认对决，入口拒绝时重发并提示配置问题。
        MagicRequestTimeout = 5, -- 请求Magic后未观察到真实技能时仅提示一次并等待战斗配置，不回退白龙攻击。
        TeamEnergy = 300, ChainWindow = 5, -- 初始化极限技UI依赖数据，本关始终关闭极限技玩法与按钮。
        PositionResetTransition = { EnterDuration = 0.25, BlackHoldDuration = 0.35, ExitDuration = 0.25,
            EndFrameWait = 2 }, -- 切七实和白龙时显式淡出0.25秒，淡出开始加切换特效，结束后等两帧再恢复教学。
        EntryTiming = { Normal = { screenEffectStartDelay = 0.3, playerFadeDelay = 1,
            playerFadeDuration = 0.5, screenEndTime = 1.5, timelineStartTime = 2 },
            Switch = { screenEffectStartDelay = 0, playerFadeDelay = 1,
                playerFadeDuration = 1, screenEndTime = 2.5, timelineStartTime = 2.5 } },
        Guide = { Welcome = 9045101, Red = 9045102, Yellow = 9045103,
            Light = 9045104, Heavy = 9045105, Switch = 9045106,
            Purple = 9045107, Block = 9045108, Blue = 9045109,
            Clash = 9045110, Success = 9045111, Fail = 9045112, End = 9021114 },
        GuideType = {}, -- 所有节点使用正常画外音，避免Tips预制体根UiObject缺少PanelTips与TxtTips绑定。
        GuideMaskOnly = { [9045113] = true, [9045114] = true }, GuideContentWidget = "PanelGuide", -- 仅隐藏对白子区域，遮罩由公共Guide独立管理。
        GuideMask = { -- 已核对PC/移动端共用的控制Prefab及嵌套PrefabInstance实际名称。
            Dodge = control .. "ButtonDodge", Attack = control .. "ButtonAttack",
            Skill1 = control .. "PanelSkillType1/BtnSkill1",
            Clash = "UiFightDlcRelinkExtraControl/SafeAreaContentPane/UiDlcRelinkControlPanel(Clone)/Wrestle2Qte/BtnWrestle2Clash",
        },
        Practice = { -- FlashTime为亮光说明时刻；ReactionTime为操作高亮时刻（真实BOSS动作秒数），减小提前、增大推迟。
            Red = { Magic = 9045002, Action = 8112006, ReactionTime = 1.15, Key = ENpcOperationKey.Dodge,
                FlashTime = 0.5, FlashGuide = 9045102, Guide = 9045113, Response = 1051007 },
            Light = { Magic = 9045001, Action = 8112005, ReactionTime = 1.6, Key = ENpcOperationKey.Attack,
                FlashTime = 1, FlashGuide = 9045103, Guide = 9045104, Response = 1051001,
                -- 命中1.9秒、普攻反制起效0.15秒及0.05秒窗口来自实际资源；提示时间只调整ReactionTime。
                HitTime = 1.9, CounterTime = 0.15, CounterWindow = 0.05,
                StartOffset = { Right = 0.88940969, Forward = 4.01687977 } },
            -- 黄光1技能与普攻分别调整ReactionTime；变更提示时刻后需同步重算各自StartOffset。
            Heavy = { Magic = 9045001, Action = 8112005, ReactionTime = 1.6, Key = ENpcOperationKey.Ball1,
                Guide = 9045105, Response = 1051011, HitTime = 1.9, CounterTime = 0.2, CounterWindow = 0.34,
                StartOffset = { Right = 0.88940969, Forward = 4.01687977 } },
            Purple = { Magic = 9045004, Action = 8112015, ReactionTime = 1.75, Key = ENpcOperationKey.Dodge,
                FlashTime = 1.167, FlashGuide = 9045107, Guide = 9045108, Response = 1052006,
                HitTime = 2, CounterTime = 0.1, CounterWindow = 0.5 },
            Blue = { Action = 8005505, ReactionTime = 1.4, Key = ENpcOperationKey.Dodge,
                FlashTime = 1.267, FlashGuide = 9045109, Guide = 9045114,
                Response = 1052006, Missile = { [8005095] = true } } },
        -- 黄光StartOffset以固定8米目标距离反算，含模型比例1.5、0.1秒动画混合及前1秒目标转向；调整轴或距离需重算。
        Victory = { SoundId = 7115, PlayerInvincibleMagic = 9001021,
            ExitTip = 902102, ExitTipDuration = 3, ExitScreenEffect = 900102, ExitDelay = 2, -- 复用9021横幅，关闭全部UI后播放切关特效，再退出。
            FreedomKeys = { [ENpcOperationKey.Move] = true, [ENpcOperationKey.MoveForward] = true,
                [ENpcOperationKey.MoveBack] = true, [ENpcOperationKey.MoveLeft] = true,
                [ENpcOperationKey.MoveRight] = true, [ENpcOperationKey.Jump] = true } },
        WrestleFollowup = { AttackAction = 1052094, ShowDelay = 1 }, -- 沿用普通白龙：成功结果后1秒开反击按钮，显示时长取原生全局配置；点击才派生，结算不等待。
        Diagnostic = { GuardBuff = 105233, GuardActions = { [1052020] = true, [1052038] = true },
            ResponseTimeout = 2 }, -- 真实应对记录只用于诊断，不作为过关条件。
        Tag = { Light = 9, Heavy = 8, BlockNormal = 134, BlockPrecise = 133, Multi = 7 },
        Magic = { LockLife = 1000446, LockBreak = 1000467, LockBreakDamage = 1000469,
            LockOD = 1000465, Spawn = 9022002, LuciaStyle = 1051001 },
        BossAggroLineBuff = 8052119, WrestleId = 9045,
        RetryDelay = 1, CastRetryDelay = 0.5, ResponseFallbackDelay = 0.05,
        AudioCVKind = 1200, -- 沿用9001塞莉卡画外音类别，教学台词通过FightCV查询实际CVID。
        Audio = { -- 引导ID映射FightCV的ActionID；CVID填写在FightCV.tab，不作为CueID直接播放。
            [9045101] = 115, -- ac63_Relink_JiaoXue_015_Celica
            [9045102] = 116, -- ac63_Relink_JiaoXue_016_Celica
            [9045103] = 117, -- ac63_Relink_JiaoXue_017_Celica
            [9045104] = 118, -- ac63_Relink_JiaoXue_018_Celica
            [9045105] = 119, -- ac63_Relink_JiaoXue_019_Celica
            [9045106] = 120, -- ac63_Relink_JiaoXue_020_Celica
            [9045107] = 121, -- ac63_Relink_JiaoXue_021_Celica
            [9045108] = 122, -- ac63_Relink_JiaoXue_022_Celica
            [9045109] = 123, -- ac63_Relink_JiaoXue_023_Celica
            [9045110] = 124, -- ac63_Relink_JiaoXue_024_Celica
            [9045111] = 125, -- ac63_Relink_JiaoXue_025_Celica
            [9045112] = 126, -- ac63_Relink_JiaoXue_026_Celica
            [9021114] = 114, -- ac63_Relink_JiaoXue_014_Celica
        },
    }
end

return Config
