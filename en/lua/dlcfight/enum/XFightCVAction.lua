--v5
local EFightCVAction = {
    ActivateFullChain = 0,
    ResponseFullChain = 1,
    NotifyFullChain = 2,
    FullChainSuccess = 3,
    TwoChainSuccess = 4,
    PraiseFullChainSuccess = 5,
    OverDriveBreak = 6,
    Broken = 7,
    PraiseLinkTime = 8,
    CastTeamworkSkill = 9,
    TeammateDown = 10,
    StartRescueTeammate = 11,
    RescuedByTeammate = 12,
    PowerUpOrHealFromTeammate = 13,
    CounterWarning = 14,
    PraiseCounterSuccess = 15,
    HighDmgSkillWarning = 16,
    EnterOverDriveWarning = 17,
    LowLifeWarning = 18,
    NotifyEnemyDead = 19,
    AllCharacterEliminated = 20,
    MultiQTEWarning = 21,
    EnterMultiQTE = 22,
    MultiQTESupport = 23,
    MultiQTEUltimate = 24,
    NotifyMultiQTESuccess = 25,
    --[TC/FC分句] 9002由左侧次特写0帧统一T0标记1000552与XRelinkChainAudioPlayer驱动，按ChainNpcList原角色UUID播放
    TCCastLine1 = 26,
    TCCastLine2 = 27,
    FCCastLine1 = 28,
    FCCastLine2 = 29,
    FCCastLine3 = 30,
    --[破韧追击/角力成功QTE] 通用CVEvent标记buff驱动（帧事件挂载）
    BreakPursuit = 31,          --破韧追击（破韧QTE技能释放时，buff 1000557）
    WrestleSuccessUltimate = 32, --角力成功QTE蓄力终结（角力成功动作，buff 1000558）
    --[角力2.0语音] 入场/僵持发力/非T弹刀成功/彩蛋（buff 1000559-1000561 + Wrestle2事件/Clash与Punish计时驱动）
    WrestleEnter = 33,          --坦克位成功触发角力（T位Enter动作0帧挂1000559）
    WrestleClashEffort1 = 34,   --僵持发力1（进入Clash后2s首次播放；4.5s前与发力2交替，Clash/Punish连续计时）
    WrestleClashEffort2 = 35,   --僵持发力2（3064每场首次进Clash立即播；4.5s前与发力1交替，不再读取3073进度点）
    WrestleClashEffort3 = 36,   --僵持发力3（Clash/Punish累计4.5s后切换，之后每3s播放）
    NonTParrySuccessA = 37,     --非T位弹刀成功A（buff 1000561，Random(1,2)二选一）
    NonTParrySuccessB = 38,     --非T位弹刀成功B（单条角色37/38配同CvId）
    WrestleSuccessChikoEgg = 39,--比安卡×千子角力成功彩蛋（千子角力时直接替换32的内容）
    BossWrestleEnterTaunt = 40, --BOSS角力挑衅（3063角力开始）
    BossWrestleNearLoss = 41,   --BOSS嘲笑玩家角力将败（3064进入Punish阶段，只播一次；阈值见Wrestle2Config PunishThresholdList）
    BossWrestleSuccessPraise = 42, --BOSS角力成功认可（3065 Success）
    BossWrestleChikoBiankaEgg = 43, --千子对比安卡彩蛋（3065千子+比安卡，延迟1.5s）
    --[通用受击气音] Random(1,3)三选一；首个使用点=角力2.0失败（3065 Fail），其他玩法可直接复用
    HurtVoiceA = 44,            --受击气音A
    HurtVoiceB = 45,            --受击气音B
    HurtVoiceC = 46,            --受击气音C
    CastTeamworkSkillAlternate = 47 -- 团队极限技第二套台词：七实斧、暗比、霁梦强化，buff 1000562
}
return EFightCVAction