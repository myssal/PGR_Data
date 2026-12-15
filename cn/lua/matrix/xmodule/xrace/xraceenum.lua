---@class XRaceEnum
local XRaceEnum = {
    ---与服务端XRaceTitleType、RaceTitle.Type对应。
    TitleType = {
        SupportTeam = 1,
        Guess = 2,
        Wear = 3,
    },
    SpecialTitleDescGroupId = 4, --动态竞猜描述，当前暂不填充
    ---调试日志开关
    
    ---@type boolean
    DebugLog = false,
    ---C# 播放层通知事件（XRaceViewManager 帧回调；与 C# XRaceEnum.RaceCsNotify 同值对齐。
    ---C#→Lua 边界传 int（xlua_pushinteger 零装箱；枚举类型会走装箱+userdata 路径故两侧都用 int），
    ---XRaceScene 按通知 Id 表映射派发 EVENT_CS_*/EVENT_FRAME_TICK）
    CsNotify = {
        None = 0,
        InitServerDataFinish = 1, --直播时间对齐完成
        FrameTick = 2,            --帧数据已 dump 进 Lua（参数=帧号；最热路径 20次/秒）
        Pause = 3,                --断流暂停
        Resume = 4,               --断流恢复
        Finish = 5,               --比赛结束
        Error = 6,                --错误
        TryAgain = 7,             --重试
        Sprint = 8,               --某角色进入冲刺（参数=actorIndex，C# 0 基）
        SprintFinish = 9,         --某角色跑完全程（参数=actorIndex，C# 0 基）
        UpdateRank = 10,          --有新冲线
        FinishHalf = 11,          --第一名过半程（参数=赛程百分比）
    },
    ---信号球类型
    SignalBallType = {
        Ultra = 0, --大招球（任意球）
    },
    ---队伍颜色
    TeamColor = {
        Blue = 1, --蓝队
        Red = 2,  --红队
    },
    ---投票类型（投票切换栏的三张固定卡片；对应 UE 规格"投票项卡片（通用）"）
    VoteType = {
        Character = 1, --支持选手（角色投票）
        Team = 2,      --支持队伍（队伍投票）
        Special = 3,   --当日特殊预测梗项（数值/选项投票）
    },
    ---队伍显示颜色（RGB）
    TeamDisplayColor = {
        Red = "FE5A8C",
        Blue = "5993FD",
        None = "C3D6DA"
    },
    ---解说词语音打断逻辑（时间轴表 CueBreak 字段）
    NarrateCueBreak = {
        Interrupt = 0, --可被打断：新句立即顶掉当前句
        Drop = 1,      --不可打断：新句直接丢弃
        Cache = 2,     --不可打断：新句缓存，当前句播完空闲立即播
    },
    ---时间轴事件类型（时间轴表 Type 字段；系统文档 4.6）
    TimelineType = {
        Camera = 1,       --镜头：按 FollowTarget/LookAtTarget/Position/EulerAngles/CamChangeTime 切镜
        Narrate = 2,      --解说：按 CueId/CueBreak/Text/Name 播解说（NarrateView 消费）
        RankShow = 3,     --排名展示表现：赛中实时排名面板（快照冻结语义，未实现待接）
    },
    ---时间轴切镜方式（时间轴表 CamChangeTime 字段；Type=镜头时有效）
    TimelineCamChange = {
        Smooth = 0, --有过渡切镜
        Cut = 1,    --瞬切
    },
    ---赛程横幅类型（帧数据 BannerType 字段；协议 XRaceBannerType 同值。
    ---仅触发帧非 0 的边沿语义：服务端在第一名到达 50%/90% 的触发帧写入，下一帧回 None）
    BannerType = {
        None = 0,         --无提示
        HalfDistance = 1, --半程：第一名到达50%，同队保护解除
        FinalSprint = 2,  --冲刺：第一名到达90%，解除所有同队保护，可无差别攻击
    },
    ---弹幕内容类型
    DanmakuType = {
        Text = 1,   --文本
        Emoji = 2,  --表情包
    },
    ---发送面板每页容量（一页 = 文本区 8 + 表情区 6，共 14 条，顺序切页）
    DanmakuSendPage = {
        TextCount = 8,  --每页文本区容量
        EmojiCount = 6, --每页表情区容量
    },
    ---同时冲线或时间过近时，相邻名次之间保证的最小耗时差（毫秒），与百分秒显示步长对齐
    MinRankPassTimeGapMs = 10,
    ---角色能力值进度条固定段数（总格数）
    CharacterGradeProgressSegments = 6,
    ---角色能力评级档次Id（RaceCharacterGrade.Id）对应的进度条填充格数
    CharacterGradeFillSegments = {
        [1] = 6, -- S
        [2] = 5, -- A
        [3] = 4, -- B
        [4] = 3, -- C
    },
    ---竞猜题型Id（RaceGuessType.Id；仅列举业务需按题型分流的特殊项）
    GuessType = {
        RoleRank = 14, --支持角色本场名次（角色赢页签；多档名次均算答案，需按同名次 RankParam 判并列）
        TeamWin = 51,  --支持队伍本场胜负（队伍赢页签）
    },
}

return XRaceEnum
