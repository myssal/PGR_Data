--v45
local Base = require("Common/XFightBase")

local EnemyCamp = ENpcCampType.Camp1

-- 先加剑身再补剑柄，兼容旧配置中3510008覆盖3510005的关系。
local HideSwordBuffIds = { 3510008, 3510005 }
local ShowSwordBuffId = 3510006

---Boss阶段标记：外部添加后，准备对应阶段技能轴并开启AI。
local PhaseBuffIds = {
    [3510001] = 1,
    [3510002] = 2,
}

---正式开战BGM：音频表已配置循环Cue；收到阶段标记并锁定有效玩家后才播放。
local PhaseBgmCueIds = { [1] = 8765, [2] = 8766 }
local PhaseBgmBuffIds = { [1] = 3510001, [2] = 3510002 }

---玩家标识 Buff：场上带其中之一（含其二阶段变体）的 Npc 才被认作玩家，作为亚利乌斯的目标。
local PlayerBuffIds = { 3508001, 3508002 }
local MEDIUM_STAR_HIT_COUNT = 3
local MEDIUM_STAR_SCENE_OBJECT_IDS = {[3510104]=true,[3510105]=true,[3510106]=true}
local PLAYER_HIT_SHIELD_BUFF_ID = 3508014

-- Attack04各段一次性触发，互斥Kind仅替换自身持续段；不逐帧重启相位。
local ATTACK04_SHAKE_EVENTS = {
    {time=2.0, finish=5.4, magicId=3510206},
    {time=3.2, finish=3.6, magicId=3510205},
    {time=4.0, finish=4.4, magicId=3510219},
    {time=4.1, finish=4.35, lightKnockback=true},
    {time=5.4, finish=7.3, magicId=3510207},
    {time=7.3, finish=7.75, magicId=3510208},
    {time=7.3, finish=9.2, magicId=3510209},
    {time=8.2, finish=8.6, magicId=3510220},
    {time=9.2, finish=12.4, magicId=3510216},
}


-- 二阶段Attack04：两次实际轻推，不播放受击动作；第二下8.5秒快速FOV及专用冲击。
local PHASE2_ATTACK04_SHAKE_MISSILES = {
    [3510205] = 3510152,
    [3510206] = 3510153,
    [3510207] = 3510154,
    [3510208] = 3510155,
    [3510209] = 3510156,
    [3510216] = 3510157,
    [3510219] = 3510158,
    [3510220] = 3510159,
    [3510222] = 3510160,
}
local PHASE2_ATTACK04_SHAKE_EVENTS = {
    {time=2.0, finish=5.4, magicId=3510206},
    {time=3.2, finish=3.6, magicId=3510205},
    {time=4.0, finish=4.4, magicId=3510219},
    {time=4.1, finish=4.35, lightKnockback=true, distance=2, duration=0.6, fovOnly=true, fovBuffId=3508241},
    {time=5.4, finish=7.3, magicId=3510207},
    {time=7.3, finish=7.75, magicId=3510208},
    {time=7.3, finish=9.2, magicId=3510209},
    {time=8.2, finish=8.5, magicId=3510220},
    {time=8.45, finish=8.5, magicId=3510219},
    {time=8.5, finish=8.85, magicId=3510222, lightKnockback=true, distance=4, duration=0.6, fovOnly=true, fovBuffId=3508240},
    {time=9.2, finish=12.4, magicId=3510216},
}

---大恒星只通知连续前飞和镜头过渡，不再闪屏或传送。
local GIANT_LIFETIME_SECONDS = 20
local PLAYER_TARGET_SEARCH_INTERVAL = 0.2
local GIANT_PHASE_BY_MISSILE_ID = { [3510107] = 1, [3510108] = 2 }
-- 无伤害震屏范围只负责通知，不参与任何星球销毁。
local SCREEN_SHAKE_PROBE_IDS = {[3510121]=true,[3510122]=true,[3510123]=true,[3510180]=true,[3510181]=true}

-- 沿用现有子弹进入事件；仅同Boss星球相碰，普通/骚扰星球死亡，恒星保留。
local STAR_PLANET_COLLISION_STAR_IDS = {
    [3510104]=true, [3510105]=true, [3510106]=true, [3510107]=true, [3510108]=true, [3510415]=true, [3510425]=true, [3510601]=true,
    [3510603]=true, [351060110]=true, [351060111]=true, [351060120]=true, [351060121]=true, [351060122]=true,
    [351060130]=true, [351060131]=true,
}
local LASER_ENERGY_COLLISION_IDS = {[3510109]=true, [3510110]=true, [351010910]=true, [351010911]=true, [351010912]=true, [351010913]=true, [351010914]=true, [351010915]=true, [351010916]=true, [351010917]=true, [351010918]=true, [351010919]=true}
local STAR_PLANET_COLLISION_SMALL_IDS = {
    [3510101]=true, [3510102]=true, [3510103]=true, [3510401]=true, [3510402]=true, [3510403]=true, [3510411]=true, [3510412]=true,
    [3510413]=true, [3510421]=true, [3510422]=true, [3510423]=true, [3510602]=true, [351050001]=true, [351050002]=true, [351050003]=true,
    [351050004]=true, [351050005]=true, [351050006]=true, [351050007]=true, [351050008]=true, [351050009]=true, [351050010]=true, [351050011]=true,
    [351050012]=true, [351050013]=true, [351050014]=true, [351050015]=true, [351050016]=true, [351050017]=true, [351050018]=true, [351050019]=true,
    [351050020]=true, [351050021]=true, [351050022]=true, [351050023]=true, [351050024]=true, [351050025]=true, [351050026]=true, [351050027]=true,
    [351050028]=true, [351050029]=true, [351050030]=true, [351050031]=true, [351050032]=true, [351050033]=true, [351050034]=true, [351050035]=true,
    [351050036]=true, [351050037]=true, [351050038]=true, [351050039]=true, [351050040]=true, [351050041]=true, [351050042]=true, [351050043]=true,
    [351050044]=true, [351050045]=true, [351050046]=true, [351050047]=true, [351050048]=true, [351050049]=true, [351050050]=true, [351050051]=true,
    [351050052]=true, [351050053]=true, [351050054]=true, [351050055]=true, [351050056]=true, [351050057]=true, [351050058]=true, [351050059]=true,
    [351050060]=true, [351050061]=true, [351050062]=true, [351050063]=true, [351050064]=true, [351050065]=true, [351050066]=true, [351050067]=true,
    [351050068]=true, [351050069]=true, [351050070]=true, [351050071]=true, [351050072]=true, [351050073]=true, [351050074]=true, [351050075]=true,
    [351050076]=true, [351050077]=true, [351050078]=true, [351050079]=true, [351050080]=true, [351050081]=true, [351050082]=true, [351050083]=true,
    [351050084]=true, [351050085]=true, [351050086]=true, [351050087]=true, [351050088]=true, [351050089]=true, [351050090]=true, [351050091]=true,
    [351050092]=true, [351050093]=true, [351050094]=true, [351050095]=true, [351050096]=true, [351050097]=true, [351050098]=true, [351050099]=true,
    [351050100]=true, [351050101]=true, [351050102]=true, [351050103]=true, [351050104]=true, [351050105]=true, [351050106]=true, [351050107]=true,
    [351050108]=true, [351050109]=true, [351050110]=true, [351050111]=true, [351050112]=true, [351050113]=true, [351050114]=true, [351050115]=true,
    [351050116]=true, [351050117]=true, [351050118]=true, [351050119]=true, [351050120]=true, [351080001]=true, [351080002]=true, [351080003]=true,
    [351080004]=true, [351080005]=true, [351080006]=true, [351080007]=true, [351080008]=true, [351080009]=true, [351080010]=true, [351080011]=true,
    [351080012]=true, [351080013]=true, [351080014]=true, [351080015]=true, [351080016]=true, [351080017]=true, [351080018]=true, [351080019]=true,
    [351080020]=true, [351080021]=true, [351080022]=true, [351080023]=true, [351080024]=true, [351080025]=true, [351080026]=true, [351090001]=true,
    [351090002]=true, [351090003]=true, [351090004]=true, [351090005]=true, [351090006]=true, [351090007]=true, [351090008]=true, [351090009]=true,
    [351090010]=true, [351090011]=true, [351090012]=true, [351090013]=true, [351090014]=true, [351090015]=true, [351090016]=true, [351090017]=true,
    [351090018]=true, [351090019]=true, [351090020]=true, [351090021]=true, [351090022]=true, [351090023]=true, [351090024]=true, [351090025]=true,
    [351090026]=true, [351090027]=true, [351090028]=true, [351090029]=true, [351090030]=true, [351090031]=true, [351090032]=true, [351090033]=true,
    [351090034]=true, [351090035]=true, [351090036]=true, [351090037]=true, [351090038]=true, [351090039]=true, [351090040]=true, [351090041]=true,
    [351090042]=true, [351090043]=true, [351090044]=true, [351090045]=true, [351090046]=true, [351090047]=true, [351090048]=true, [351090049]=true,
    [351090050]=true, [351090051]=true, [351090052]=true, [351090053]=true, [351090054]=true, [351090055]=true, [351090056]=true, [351090057]=true,
    [351090058]=true, [351090059]=true, [351090060]=true, [351090061]=true, [351090062]=true, [351090063]=true, [351090064]=true, [351090065]=true,
    [351090066]=true, [351090067]=true, [351090068]=true, [351090069]=true, [351090070]=true, [351090071]=true, [351090072]=true, [351090073]=true,
    [351090074]=true, [351090075]=true, [351090076]=true, [351090077]=true, [351090078]=true, [351090079]=true, [351090080]=true, [351090081]=true,
    [351090082]=true, [351090083]=true, [351090084]=true, [351090085]=true, [351090086]=true, [351090087]=true, [351090088]=true, [351090089]=true,
    [351090090]=true, [351090091]=true, [351090092]=true, [351090093]=true, [351090094]=true, [351090095]=true, [351090096]=true, [351090097]=true,
    [351090098]=true, [351090099]=true, [351090100]=true, [351090101]=true, [351090102]=true, [351090103]=true, [351090104]=true, [351090105]=true,
    [351090106]=true, [351090107]=true, [351090108]=true, [351090109]=true, [351090110]=true, [351090111]=true, [351090112]=true, [351090118]=true,
    [351090119]=true, [351090120]=true, [351090121]=true, [351090122]=true, [351090123]=true, [351090124]=true, [351090125]=true, [351090126]=true,
    [351090127]=true, [351090128]=true, [351090129]=true, [351090130]=true, [351090131]=true, [351090132]=true, [351090133]=true, [351090134]=true,
    [351090135]=true, [351090136]=true, [351090137]=true, [351090138]=true, [351090139]=true, [351090140]=true, [351090141]=true, [351090142]=true,
    [351090143]=true, [351090144]=true, [351090145]=true, [351090146]=true, [351090147]=true, [351090148]=true, [351090149]=true, [351090150]=true,
    [351090151]=true, [351090152]=true, [351090153]=true, [351090154]=true, [351090155]=true, [351090156]=true, [351090157]=true, [351090158]=true,
    [351090159]=true, [351090160]=true, [351090161]=true, [351090162]=true, [351090163]=true, [351090164]=true, [351090165]=true, [351090166]=true,
    [351090167]=true, [351090168]=true, [351090169]=true, [351090170]=true, [351090171]=true, [351090172]=true, [351090173]=true, [351090174]=true,
    [351090175]=true, [351090176]=true, [351090177]=true, [351090178]=true, [351090179]=true, [351090180]=true, [351090181]=true, [351090182]=true,
    [351090183]=true, [351090184]=true, [351090185]=true, [351090186]=true, [351090187]=true, [351090188]=true, [351090189]=true, [351090190]=true,
    [351090191]=true, [351090192]=true, [351090193]=true, [351090194]=true, [351090195]=true, [351090197]=true, [351090198]=true, [351090199]=true,
    [351090200]=true, [351090201]=true, [351090202]=true, [351099901]=true, [351099902]=true, [351099903]=true, [351099904]=true, [351099911]=true,
    [351099912]=true, [351099913]=true, [351099914]=true, [351099920]=true, [351099921]=true, [351099922]=true,
}


---关卡通过 SetPhase(1/2) 手动切阶段；阶段内按数组顺序释放，最后一招放完不再循环。
---interval 是当前动作结束后的等待，单位秒；cooldown 从成功释放时计时。
---带 waitMissileId 的动作先等本次对应主弹全部死亡，再等待该动作的 interval。
---最后一招的 interval 作为该阶段收尾等待的默认值，可用 SetPhaseEndCallback 覆盖。
local PhaseSkillSequences = {
    [1] = {
        { skillActionId = 3510011, initialCooldown = 2, cooldown = 0, interval = 0 },
        --{ skillActionId = 3510012, initialCooldown = 0, cooldown = 0, interval = 0 },
        { skillActionId = 3510014, initialCooldown = 0, cooldown = 0, interval = 0 },
        { skillActionId = 3510015, initialCooldown = 0, cooldown = 0, interval = 0 },
        { skillActionId = 3510013, initialCooldown = 0, cooldown = 0, interval = 0 },
    },
    [2] = {
        { skillActionId = 3510021, initialCooldown = 0, cooldown = 0, interval = 0 },--少量固定激光
        { skillActionId = 3510022, initialCooldown = 0, cooldown = 0, interval = 0 },--大星球+固定激光
        { skillActionId = 3510023, initialCooldown = 0, cooldown = 0, interval = 0 }, --挥剑终
        { skillActionId = 3510024, initialCooldown = 0, cooldown = 0, interval = 0 }, --最后吼叫
    },
}

-- 普通/氛围星球共用3510011模板：悬停3秒；普通起飞16.8/加速7/限58.8（×1.4），外围24.96/16.64/156（×1.6）。
-- 出生X/Y与Boss根绑定；Z仅按阶段前飞时钟与真实爆炸时间预测，不读取玩家位置作为出生参考。
local PLANET_FLIGHT = {
    [1] = { startGap = 501, startSpeed = 2.4, cruise = 2.5, ramp = 35, acceleration = 0.4, finishTolerance = 10 },
    [2] = { startGap = 551, startSpeed = 2.5, cruise = 2.6, ramp = 35, acceleration = 0.4, finishTolerance = 10 },
}
local PLANET_FORWARD_SHIFT_RATIO = 0.3 -- 出生点到流程预计玩家的前向间距缩短30%。
local PHASE2_ATTACK22_MAX_SIDE = 83.5 -- 对齐3510024最外侧普通星球弹出生横向距离。
local PHASE2_ATTACK22_SOURCE_MAX_SIDE = 187.5
local PLANET_WAVE_DELAY_SCALE = 0.25 -- 更集中同一波内部的逐发间隔；波次起点和波次间隔保持不变。
local PLANET_SHAPES = {
    Line = { 306.3, 306.3, 306.3, 306.3, 306.3, 306.3 },
    V = { 318.3, 318.3, 312.3, 312.3, 306.3, 306.3 },
    InverseV = { 306.3, 306.3, 312.3, 312.3, 318.3, 318.3 },
    M = { 318.3, 318.3, 306.3, 306.3, 318.3, 318.3 },
    W = { 318.3, 318.3, 306.3, 306.3, 318.3, 318.3 }, -- 左三点V，右三点V，分别展开。
    S = { 330.3, 306.3, 312.3, 324.3, 306.3, 330.3 },
}
local PLANET_SHAPE_ORDER = { "Line", "V", "InverseV", "W", "M", "S" }
local PHASE1_AURA_IDS = { [351099901]=true, [351099902]=true, [351099903]=true, [351099904]=true }
local PLANET_PREDICTION_KNOCKBACK_DISTANCE = 50
local PLANET_PREDICTION_NEAR_GAP = 401
local PLANET_PREDICTION_MAX_SPEED = 12
local PLANET_PREDICTION_REFRESH = 0.1
local PHASE1_ENERGY_GROUPS = {
    [3510011] = { at=8, shots={
        {launch=351001291, missile=3510601, x=-28, y=302.223, targetX=0, targetY=0},
        {launch=351001292, missile=3510601, x=11, y=302.223, targetX=-14, targetY=0},
    } },
    [3510013] = {
        {at=1.4, shots={
            {launch=351001320, missile=3510601, x=-26.5, y=304.3, targetX=4.6, targetY=2.2},
            {launch=351001322, missile=3510601, x=9.5, y=304.3, targetX=-4.6, targetY=2.2},
            {launch=351001321, missile=3510601, x=-8.5, y=304.3, targetX=0, targetY=-4.8},
        }},
    },
    [3510015] = { at=8.5, gap=110, shots={
        {launch=351001514, missile=351060110, x=-8.5, y=320.3, targetX=0, targetY=0, passThrough=true},
    } },
}
local PHASE2_ENERGY_GROUPS = {
    [3510024] = {}, -- 本技能不生成中恒星。
    [3510023] = {
        -- 三颗轻追踪中恒星组成高位三角，和下方平铺星球弹错开出生及飞行高度。
        {at=8.65,forward=300,shots={{launch=351002317,missile=351060122,x=-40,y=315,targetX=0,targetY=0,directOffset=true}}},
        {at=9.0,forward=300,shots={{launch=351002323,missile=351060122,x=0,y=300,targetX=0,targetY=0,forwardAttack=true}}},
        {at=9.35,forward=300,shots={{launch=351002333,missile=351060122,x=40,y=315,targetX=0,targetY=0,directOffset=true}}},
    },
    [3510022] = {},
}
local PLANET_SCALE_MISSILE_IDS = { 351080020, 351080021, 351080022, 351080023, 351080024, 351080025 }


local PLANET_WAVES_BY_ACTION = {
    [3510011] = {
        { at = 1.9, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351051001, missile = 351090036, delay = 0.0, x = -24.5, y = 306.3, z = 0, targetX = 0, targetY = 0, gap = 120, idlePlayerLead = true, aimedAttack = true },
            { launch = 351051003, missile = 351090038, delay = 2.58, x = 7.5, y = 306.3, z = 0, targetX = 0, targetY = 0, gap = 120, idlePlayerLead = true, aimedAttack = true },
            { launch = 351051004, missile = 351099901, delay = 0.023333, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351051005, missile = 351099902, delay = 2.608, x = 35.5, y = 302, z = 0, targetX = 7.660481, targetY = 6.427832, gap = 145 },
            { launch = 351051006, missile = 351099903, delay = 0.046667, x = -75.5, y = 317, z = 0, targetX = 1.389459, targetY = 7.878414, gap = 145 },
            { launch = 351081009, missile = 351099904, delay = 2.636, x = 58.5, y = 317, z = 0, targetX = -4.499937, targetY = 7.794265, gap = 145 },
            { launch = 351081011, missile = 351099901, delay = 0.07, x = -52.5, y = 334, z = 0, targetX = -9.396981, targetY = 3.420051, gap = 145 },
            { launch = 351081013, missile = 351099902, delay = 2.664, x = 35.5, y = 334, z = 0, targetX = -7.517585, targetY = -2.736041, gap = 145 },
            { launch = 351081012, missile = 351099903, delay = 0.093333, x = -75.5, y = 302, z = 0, targetX = -4.499937, targetY = -7.794265, gap = 145 },
            { launch = 351051004, missile = 351099901, delay = 2.692, x = 58.5, y = 302, z = 0, targetX = 1.736823, targetY = -9.848017, gap = 145 },
            { launch = 351051005, missile = 351099902, delay = 0.116667, x = -8.5, y = 334, z = 0, targetX = 6.128385, targetY = -5.142266, gap = 145 },
            { launch = 351051004, missile = 351099901, delay = 2.72, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351081009, missile = 351099904, delay = 0.14, x = 66.5, y = 311, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 4.7, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001113, missile = 351090036, delay = 0.0, x = -20.5, y = 314.3, z = 0, targetX = -6.24, targetY = 0, gap = 120 },
            { launch = 351001115, missile = 351090036, delay = 2.66, x = 3.5, y = 314.3, z = 0, targetX = 6.24, targetY = 0, gap = 120 },
            { launch = 351051004, missile = 351099901, delay = 0.035, x = -52.5, y = 317, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351051005, missile = 351099902, delay = 2.695, x = 35.5, y = 317, z = 0, targetX = 6.128385, targetY = 5.142266, gap = 145 },
            { launch = 351051006, missile = 351099903, delay = 0.07, x = -75.5, y = 334, z = 0, targetX = 1.563141, targetY = 8.863216, gap = 145 },
            { launch = 351081009, missile = 351099904, delay = 2.73, x = 58.5, y = 334, z = 0, targetX = -4.99993, targetY = 8.660295, gap = 145 },
            { launch = 351081011, missile = 351099901, delay = 0.105, x = -52.5, y = 302, z = 0, targetX = -7.517585, targetY = 2.736041, gap = 145 },
            { launch = 351081013, missile = 351099902, delay = 2.765, x = 35.5, y = 302, z = 0, targetX = -8.457283, targetY = -3.078046, gap = 145 },
            { launch = 351051005, missile = 351099902, delay = 0.14, x = 43.5, y = 323, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
            { launch = 351051006, missile = 351099903, delay = 2.8, x = -83.5, y = 328, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
        } },
        { at = 7.6, shape = "V", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351051031, missile = 351090036, delay = 0.0, x = -29.5, y = 322.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351051032, missile = 351090037, delay = 1.33, x = -19, y = 314.3, z = 0, targetX = 4.412, targetY = 4.412, gap = 120 },
            { launch = 351051034, missile = 351090039, delay = 2.66, x = 2, y = 314.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351051035, missile = 351090040, delay = 0.035, x = 12.5, y = 322.3, z = 0, targetX = -6.24, targetY = 0.0, gap = 120 },
            { launch = 351051036, missile = 351099902, delay = 0.07, x = -52.5, y = 334, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351051012, missile = 351099903, delay = 1.376667, x = 35.5, y = 334, z = 0, targetX = 4.499937, targetY = 7.794265, gap = 145 },
            { launch = 351051013, missile = 351099904, delay = 2.73, x = -75.5, y = 302, z = 0, targetX = -4.99993, targetY = 8.660295, gap = 145 },
            { launch = 351051014, missile = 351099901, delay = 0.105, x = 58.5, y = 302, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051121, missile = 351099902, delay = 1.423333, x = -52.5, y = 317, z = 0, targetX = -4.499937, targetY = -7.794265, gap = 145 },
            { launch = 351051036, missile = 351099902, delay = 2.8, x = 35.5, y = 317, z = 0, targetX = 4.99993, targetY = -8.660295, gap = 145 },
            { launch = 351051036, missile = 351099902, delay = 0.14, x = -60.5, y = 335, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351051014, missile = 351099901, delay = 1.47, x = 66.5, y = 300, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
    },
    [3510012] = {
        { at = 2, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351051037, missile = 351090036, delay = 0.0, x = -20.5, y = 310.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351051040, missile = 351090039, delay = 2.66, x = 3.5, y = 310.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351051041, missile = 351099903, delay = 0.0175, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351051042, missile = 351099904, delay = 2.68, x = 35.5, y = 302, z = 0, targetX = 8.854629, targetY = 4.6471, gap = 145 },
            { launch = 351051043, missile = 351099901, delay = 0.035, x = -75.5, y = 317, z = 0, targetX = 4.54446, targetY = 6.583911, gap = 145 },
            { launch = 351051044, missile = 351099902, delay = 2.7, x = 58.5, y = 317, z = 0, targetX = 1.084998, targetY = 8.934359, gap = 145 },
            { launch = 351051053, missile = 351099903, delay = 0.0525, x = -52.5, y = 334, z = 0, targetX = -3.545914, targetY = 9.350213, gap = 145 },
            { launch = 351051054, missile = 351099904, delay = 2.72, x = 35.5, y = 334, z = 0, targetX = -5.988185, targetY = 5.304869, gap = 145 },
            { launch = 351001217, missile = 351099903, delay = 0.07, x = -75.5, y = 302, z = 0, targetX = -8.738513, targetY = 2.153692, gap = 145 },
            { launch = 351001218, missile = 351099904, delay = 2.74, x = 58.5, y = 302, z = 0, targetX = -9.709459, targetY = -2.392991, gap = 145 },
            { launch = 351001219, missile = 351099901, delay = 0.0875, x = -52.5, y = 317, z = 0, targetX = -5.988185, targetY = -5.304869, gap = 145 },
            { launch = 351001220, missile = 351099902, delay = 2.76, x = 35.5, y = 317, z = 0, targetX = -3.191323, targetY = -8.415192, gap = 145 },
            { launch = 351051041, missile = 351099903, delay = 0.105, x = -75.5, y = 334, z = 0, targetX = 1.205553, targetY = -9.927066, gap = 145 },
            { launch = 351051042, missile = 351099904, delay = 2.78, x = 58.5, y = 334, z = 0, targetX = 4.54446, targetY = -6.583911, gap = 145 },
            { launch = 351051043, missile = 351099901, delay = 0.1225, x = -92.5, y = 334, z = 0, targetX = 7.969166, targetY = -4.18239, gap = 145 },
            { launch = 351051041, missile = 351099903, delay = 2.8, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351051044, missile = 351099902, delay = 0.14, x = 66.5, y = 311, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 5, shape = "V", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351051055, missile = 351090036, delay = 0.0, x = -20.5, y = 316.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351051057, missile = 351090038, delay = 0.99, x = -4.5, y = 306.3, z = 0, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351051058, missile = 351090039, delay = 1.98, x = 3.5, y = 316.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351051122, missile = 351099904, delay = 0.035, x = -52.5, y = 317, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351051123, missile = 351099901, delay = 1.036667, x = 35.5, y = 317, z = 0, targetX = 5.656854, targetY = 5.656854, gap = 145 },
            { launch = 351051124, missile = 351099902, delay = 2.026667, x = -75.5, y = 334, z = 0, targetX = 0, targetY = 9, gap = 145 },
            { launch = 351051045, missile = 351099903, delay = 0.07, x = 58.5, y = 334, z = 0, targetX = -7.071068, targetY = 7.071068, gap = 145 },
            { launch = 351051046, missile = 351099904, delay = 1.083333, x = -52.5, y = 302, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051047, missile = 351099901, delay = 2.073333, x = 35.5, y = 302, z = 0, targetX = -6.363961, targetY = -6.363961, gap = 145 },
            { launch = 351051122, missile = 351099904, delay = 0.105, x = -75.5, y = 317, z = 0, targetX = 0, targetY = -10, gap = 145 },
            { launch = 351051123, missile = 351099901, delay = 1.13, x = 58.5, y = 317, z = 0, targetX = 5.656854, targetY = -5.656854, gap = 145 },
            { launch = 351051123, missile = 351099901, delay = 2.12, x = 43.5, y = 323, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
            { launch = 351051124, missile = 351099902, delay = 0.14, x = -83.5, y = 328, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
        } },
        { at = 7.2, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351051037, missile = 351090036, delay = 0.0, x = -20.5, y = 310.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351051039, missile = 351090038, delay = 1.188, x = -4.5, y = 310.3, z = 0, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351051040, missile = 351090039, delay = 0.066, x = 3.5, y = 310.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351051041, missile = 351099903, delay = 0.132, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
        } },
    },
    [3510013] = {
        { at = 1.8, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001330, missile = 351090036, delay = 0.0, x = -26.5, y = 318.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001333, missile = 351090039, delay = 1.88, x = 9.5, y = 318.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001334, missile = 351099904, delay = 0.023333, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351001335, missile = 351099901, delay = 1.908, x = 35.5, y = 302, z = 0, targetX = 7.660481, targetY = 6.427832, gap = 145 },
            { launch = 351001336, missile = 351099902, delay = 0.046667, x = -75.5, y = 317, z = 0, targetX = 1.389459, targetY = 7.878414, gap = 145 },
            { launch = 351001337, missile = 351099903, delay = 1.936, x = 58.5, y = 317, z = 0, targetX = -4.499937, targetY = 7.794265, gap = 145 },
            { launch = 351001338, missile = 351099904, delay = 0.07, x = -52.5, y = 334, z = 0, targetX = -9.396981, targetY = 3.420051, gap = 145 },
            { launch = 351081031, missile = 351099901, delay = 1.964, x = 35.5, y = 334, z = 0, targetX = -7.517585, targetY = -2.736041, gap = 145 },
            { launch = 351001360, missile = 351099902, delay = 0.093333, x = -75.5, y = 302, z = 0, targetX = -4.499937, targetY = -7.794265, gap = 145 },
            { launch = 351001361, missile = 351099903, delay = 1.992, x = 58.5, y = 302, z = 0, targetX = 1.736823, targetY = -9.848017, gap = 145 },
            { launch = 351001334, missile = 351099904, delay = 0.116667, x = -8.5, y = 334, z = 0, targetX = 6.128385, targetY = -5.142266, gap = 145 },
            { launch = 351001334, missile = 351099904, delay = 2.02, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351001337, missile = 351099903, delay = 0.14, x = 66.5, y = 311, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 3.9, shape = "Vertical", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001362, missile = 351090036, delay = 0.0, x = -8.5, y = 316.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001364, missile = 351090038, delay = 0.94, x = -44.5, y = 328.3, z = 0, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351001365, missile = 351090039, delay = 1.88, x = 27.5, y = 334.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001366, missile = 351099901, delay = 0.035, x = -52.5, y = 317, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351001367, missile = 351099902, delay = 0.975, x = 35.5, y = 317, z = 0, targetX = 6.472194, targetY = 4.702202, gap = 145 },
            { launch = 351001368, missile = 351099903, delay = 1.915, x = -75.5, y = 334, z = 0, targetX = 2.78128, targetY = 8.559467, gap = 145 },
            { launch = 351001369, missile = 351099904, delay = 0.07, x = 58.5, y = 334, z = 0, targetX = -3.090311, targetY = 9.510519, gap = 145 },
            { launch = 351001309, missile = 351099901, delay = 1.01, x = -52.5, y = 302, z = 0, targetX = -6.472194, targetY = 4.702202, gap = 145 },
            { launch = 351001310, missile = 351099902, delay = 1.95, x = 35.5, y = 302, z = 0, targetX = -9, targetY = 0, gap = 145 },
            { launch = 351001311, missile = 351099903, delay = 0.105, x = -75.5, y = 317, z = 0, targetX = -8.090243, targetY = -5.877752, gap = 145 },
            { launch = 351001312, missile = 351099904, delay = 1.045, x = 58.5, y = 317, z = 0, targetX = -2.472249, targetY = -7.608415, gap = 145 },
            { launch = 351001366, missile = 351099901, delay = 1.985, x = -52.5, y = 334, z = 0, targetX = 2.78128, targetY = -8.559467, gap = 145 },
            { launch = 351001367, missile = 351099902, delay = 0.14, x = 35.5, y = 334, z = 0, targetX = 8.090243, targetY = -5.877752, gap = 145 },
            { launch = 351001367, missile = 351099902, delay = 1.08, x = 43.5, y = 323, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
            { launch = 351001368, missile = 351099903, delay = 2.02, x = -83.5, y = 328, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
        } },
    },
    [3510014] = {
        { at = 1, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001440, missile = 351090036, delay = 0.0, x = -26.5, y = 318.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001443, missile = 351090039, delay = 1.58, x = 9.5, y = 318.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001444, missile = 351099901, delay = 0.028, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351001445, missile = 351099902, delay = 1.608, x = 35.5, y = 302, z = 0, targetX = 7.071068, targetY = 7.071068, gap = 145 },
            { launch = 351001446, missile = 351099903, delay = 0.056, x = -75.5, y = 317, z = 0, targetX = 0, targetY = 8, gap = 145 },
            { launch = 351001447, missile = 351099904, delay = 1.636, x = 58.5, y = 317, z = 0, targetX = -6.363961, targetY = 6.363961, gap = 145 },
            { launch = 351001448, missile = 351099901, delay = 0.084, x = -52.5, y = 334, z = 0, targetX = -10, targetY = 0, gap = 145 },
            { launch = 351001449, missile = 351099902, delay = 1.664, x = 35.5, y = 334, z = 0, targetX = -5.656854, targetY = -5.656854, gap = 145 },
            { launch = 351001407, missile = 351099903, delay = 0.112, x = -75.5, y = 302, z = 0, targetX = 0, targetY = -9, gap = 145 },
            { launch = 351001408, missile = 351099904, delay = 1.692, x = 58.5, y = 302, z = 0, targetX = 7.071068, targetY = -7.071068, gap = 145 },
            { launch = 351001444, missile = 351099901, delay = 0.14, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351001447, missile = 351099904, delay = 1.72, x = 66.5, y = 311, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 2.8, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001411, missile = 351090036, delay = 0.0, x = -26.5, y = 330.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001413, missile = 351090038, delay = 1.78, x = -2.5, y = 330.3, z = 0, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351001414, missile = 351090039, delay = 0.07, x = 9.5, y = 330.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001445, missile = 351099902, delay = 0.14, x = 43.5, y = 308, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
        } },
        { at = 4.8, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001450, missile = 351090036, delay = 0.0, x = 9.5, y = 318.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001452, missile = 351090038, delay = 1.09, x = -14.5, y = 318.3, z = 0, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351001453, missile = 351090039, delay = 2.18, x = -26.5, y = 318.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001454, missile = 351099902, delay = 0.035, x = -52.5, y = 334, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351001455, missile = 351099903, delay = 1.136667, x = 35.5, y = 334, z = 0, targetX = 6.363961, targetY = 6.363961, gap = 145 },
            { launch = 351001456, missile = 351099904, delay = 2.226667, x = -75.5, y = 302, z = 0, targetX = 0, targetY = 10, gap = 145 },
            { launch = 351001457, missile = 351099901, delay = 0.07, x = 58.5, y = 302, z = 0, targetX = -5.656854, targetY = 5.656854, gap = 145 },
            { launch = 351001458, missile = 351099902, delay = 1.183333, x = -52.5, y = 317, z = 0, targetX = -9, targetY = 0, gap = 145 },
            { launch = 351001459, missile = 351099903, delay = 2.273333, x = 35.5, y = 317, z = 0, targetX = -7.071068, targetY = -7.071068, gap = 145 },
            { launch = 351001409, missile = 351099903, delay = 0.105, x = -75.5, y = 334, z = 0, targetX = 0, targetY = -8, gap = 145 },
            { launch = 351001410, missile = 351099904, delay = 1.23, x = 58.5, y = 334, z = 0, targetX = 6.363961, targetY = -6.363961, gap = 145 },
            { launch = 351001454, missile = 351099902, delay = 2.32, x = -60.5, y = 335, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351001457, missile = 351099901, delay = 0.14, x = 66.5, y = 300, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 7.2, shape = "Harassment", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001415, missile = 351099901, delay = 0.0, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351001416, missile = 351099902, delay = 0.89, x = 35.5, y = 302, z = 0, targetX = 8.090041, targetY = 5.87803, gap = 145 },
            { launch = 351001417, missile = 351099903, delay = 1.78, x = -75.5, y = 317, z = 0, targetX = 2.472028, targetY = 7.608487, gap = 145 },
            { launch = 351001418, missile = 351099904, delay = 0.046667, x = 58.5, y = 317, z = 0, targetX = -2.781032, targetY = 8.559548, gap = 145 },
            { launch = 351001419, missile = 351099901, delay = 0.936667, x = -52.5, y = 334, z = 0, targetX = -8.090041, targetY = 5.87803, gap = 145 },
            { launch = 351001420, missile = 351099902, delay = 1.826667, x = 35.5, y = 334, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351001421, missile = 351099903, delay = 0.093333, x = -75.5, y = 302, z = 0, targetX = -7.281037, targetY = -5.290227, gap = 145 },
            { launch = 351001422, missile = 351099904, delay = 0.983333, x = 58.5, y = 302, z = 0, targetX = -3.090035, targetY = -9.510609, gap = 145 },
            { launch = 351001423, missile = 351099901, delay = 1.873333, x = -52.5, y = 317, z = 0, targetX = 2.472028, targetY = -7.608487, gap = 145 },
            { launch = 351001424, missile = 351099902, delay = 0.14, x = 35.5, y = 317, z = 0, targetX = 7.281037, targetY = -5.290227, gap = 145 },
            { launch = 351001416, missile = 351099902, delay = 1.03, x = 43.5, y = 308, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
            { launch = 351001417, missile = 351099903, delay = 1.92, x = -83.5, y = 311, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
        } },
        { at = 9.2, shape = "Harassment", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001415, missile = 351099901, delay = 0.0, x = -52.5, y = 334, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351001416, missile = 351099902, delay = 1.38, x = 35.5, y = 334, z = 0, targetX = 6.472033, targetY = 4.702424, gap = 145 },
            { launch = 351001417, missile = 351099903, delay = 0.07, x = -75.5, y = 302, z = 0, targetX = 2.781032, targetY = 8.559548, gap = 145 },
            { launch = 351001418, missile = 351099904, delay = 1.45, x = 58.5, y = 302, z = 0, targetX = -3.090035, targetY = 9.510609, gap = 145 },
            { launch = 351001419, missile = 351099901, delay = 0.14, x = -8.5, y = 334, z = 0, targetX = -6.472033, targetY = 4.702424, gap = 145 },
            { launch = 351001415, missile = 351099901, delay = 1.52, x = -60.5, y = 335, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
        } },
    },
    [3510015] = {
        { at = 6.86, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351001503, missile = 351090036, delay = 0.0, x = -36.1, y = 317.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 120 },
            { launch = 351001506, missile = 351090039, delay = 2.66, x = 19.1, y = 317.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 120 },
            { launch = 351001507, missile = 351099903, delay = 0.028, x = -59.1, y = 301, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351001508, missile = 351099904, delay = 2.695, x = 42.1, y = 301, z = 0, targetX = 6.234917, targetY = 7.8183, gap = 145 },
            { launch = 351001509, missile = 351099901, delay = 0.056, x = -85.55, y = 316, z = 0, targetX = -1.780004, targetY = 7.799461, gap = 145 },
            { launch = 351001510, missile = 351099902, delay = 2.73, x = 68.55, y = 316, z = 0, targetX = -8.108707, targetY = 3.904979, gap = 145 },
            { launch = 351001511, missile = 351099903, delay = 0.084, x = -59.1, y = 333, z = 0, targetX = -9.009675, targetY = -4.338866, gap = 145 },
            { launch = 351001512, missile = 351099904, delay = 2.765, x = 42.1, y = 333, z = 0, targetX = -1.780004, targetY = -7.799461, gap = 145 },
            { launch = 351001507, missile = 351099903, delay = 0.112, x = -36.5, y = 333, z = 0, targetX = 5.611425, targetY = -7.03647, gap = 145 },
            { launch = 351001507, missile = 351099903, delay = 2.8, x = -68.3, y = 307, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351001510, missile = 351099902, delay = 0.14, x = 77.75, y = 310, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
    },
    [3510016] = {
        { at = 2, shape = "V", shots = {
            { launch = 351001601, missile = 351090036, delay = 0.0, x = -29.5, y = 318.3, z = 303.903, targetX = 4.6, targetY = -2.2, gap = 120 },
            { launch = 351001602, missile = 351090037, delay = 0.0, x = 12.5, y = 318.3, z = 303.903, targetX = -4.6, targetY = 2.2, gap = 120 },
            { launch = 351001606, missile = 351090038, delay = 0.18, x = -21.1, y = 312.3, z = 303.507, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351001604, missile = 351090039, delay = 0.18, x = 4.1, y = 312.3, z = 303.507, targetX = -3.2, targetY = -3.4, gap = 120 },
            { launch = 351001610, missile = 351090040, delay = 0.36, x = -12.7, y = 306.3, z = 303.111, targetX = 1.6, targetY = -4.5, gap = 120 },
            { launch = 351001612, missile = 351090041, delay = 0.36, x = -4.3, y = 306.3, z = 303.111, targetX = -1.6, targetY = 4.5, gap = 120 },
            { launch = 351001620, missile = 351090047, delay = 0.54, x = -37.5, y = 318.3, z = 277.715, targetX = 7.3, targetY = 0.5, gap = 145 },
            { launch = 351001622, missile = 351090048, delay = 0.54, x = 20.5, y = 318.3, z = 277.715, targetX = -7.3, targetY = 0.5, gap = 145 },
            { launch = 351001624, missile = 351090049, delay = 0.72, x = -43.5, y = 330.3, z = 272.319, targetX = 7.5, targetY = -1.8, gap = 150 },
            { launch = 351001626, missile = 0, delay = 0.72, x = 26.5, y = 330.3, z = 272.319, targetX = -13.0, targetY = 5.0, gap = 150 },
        } },
    },
    [3510017] = {
        { at = 2, shape = "M", shots = {
            { launch = 351001701, missile = 351090036, delay = 0.0, x = -29.5, y = 318.3, z = 303.903, targetX = 4.6, targetY = -2.2, gap = 120 },
            { launch = 351001702, missile = 351090037, delay = 0.0, x = 12.5, y = 318.3, z = 303.903, targetX = -4.6, targetY = 2.2, gap = 120 },
            { launch = 351001706, missile = 351090038, delay = 0.18, x = -21.1, y = 306.3, z = 303.507, targetX = 3.2, targetY = 3.4, gap = 120 },
            { launch = 351001704, missile = 351090039, delay = 0.18, x = 4.1, y = 306.3, z = 303.507, targetX = 0.0, targetY = 0.0, gap = 120 },
            { launch = 351001710, missile = 351090040, delay = 0.36, x = -12.7, y = 318.3, z = 303.111, targetX = 1.6, targetY = -4.5, gap = 120 },
            { launch = 351001712, missile = 351090041, delay = 0.36, x = -4.3, y = 318.3, z = 303.111, targetX = -1.6, targetY = 4.5, gap = 120 },
            { launch = 351001720, missile = 351090047, delay = 0.54, x = -37.5, y = 318.3, z = 277.715, targetX = 7.3, targetY = 0.5, gap = 145 },
            { launch = 351001722, missile = 351090048, delay = 0.54, x = 20.5, y = 318.3, z = 277.715, targetX = -7.3, targetY = 0.5, gap = 145 },
            { launch = 351001724, missile = 351090049, delay = 0.72, x = -43.5, y = 330.3, z = 272.319, targetX = 7.5, targetY = -1.8, gap = 150 },
            { launch = 351001726, missile = 0, delay = 0.72, x = 26.5, y = 330.3, z = 272.319, targetX = -13.0, targetY = 5.0, gap = 150 },
        } },
    },
    [3510021] = {
        { at = 2.5, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002117, missile = 351099920, delay = 0.0, x = -66.5, y = 307, z = 0, targetX = 6.0, targetY = 0.0, gap = 120 },
            { launch = 351002123, missile = 351099920, delay = 0.786667, x = 37.5, y = 311, z = 0, targetX = -0.0, targetY = -6.0, gap = 120 },
            { launch = 351002127, missile = 351099911, delay = 0.105, x = -85, y = 310, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351002130, missile = 351099914, delay = 0.14, x = 85, y = 335, z = 0, targetX = -6.363961, targetY = 6.363961, gap = 145 },
            { launch = 351002130, missile = 351099914, delay = 1.62, x = -105, y = 330, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 6, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002134, missile = 351099920, delay = 0.79, x = -31.5, y = 320, z = 0, targetX = 0, targetY = 0, gap = 120 },
            { launch = 351002136, missile = 351099920, delay = 0.035, x = 9.5, y = 308, z = 0, targetX = -6.0, targetY = 0.0, gap = 120 },
            { launch = 351002142, missile = 351099911, delay = 0.105, x = -85, y = 310, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351002145, missile = 351099914, delay = 0.14, x = 85, y = 335, z = 0, targetX = -5.656854, targetY = 5.656854, gap = 145 },
            { launch = 351002145, missile = 351099914, delay = 1.72, x = -105, y = 330, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 9.5, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002146, missile = 351099920, delay = 0.0, x = -66.5, y = 317, z = 0, targetX = 6.0, targetY = 0.0, gap = 120 },
            { launch = 351002169, missile = 351099920, delay = 0.493, x = 37.5, y = 321, z = 0, targetX = -0.0, targetY = -6.0, gap = 120 },
            { launch = 351002173, missile = 351099911, delay = 0.0765, x = -85, y = 310, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351002176, missile = 351099914, delay = 0.102, x = 85, y = 335, z = 0, targetX = -7.071068, targetY = 7.071068, gap = 145 },
            { launch = 351002176, missile = 351099914, delay = 1.02, x = -105, y = 330, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
    },
    [3510022] = {
        { at = 1, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002226, missile = 351099921, delay = 0.69, x = 72.5, y = 304, z = 0, targetX = 0, targetY = 0, gap = 110 },
            { launch = 351002228, missile = 351099921, delay = 0.035, x = 89.5, y = 318, z = 0, targetX = 6.0, targetY = 0.0, gap = 110 },
            { launch = 351002234, missile = 351099911, delay = 0.105, x = 144.5, y = 310, z = 0, targetX = -9, targetY = 0, gap = 145 },
            { launch = 351002237, missile = 351099914, delay = 0.14, x = -179.5, y = 302, z = 0, targetX = 6.363961, targetY = 6.363961, gap = 145 },
            { launch = 351002236, missile = 351099913, delay = 1.52, x = 170.5, y = 322, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
        { at = 5.9, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002224, missile = 351099921, delay = 0.0, x = -72.5, y = 305, z = 0, targetX = 6.0, targetY = 0.0, gap = 110 },
            { launch = 351002227, missile = 351099921, delay = 1.38, x = 72.5, y = 304, z = 0, targetX = -4.243, targetY = 4.243, gap = 110 },
            { launch = 351002234, missile = 351099911, delay = 0.105, x = -161.5, y = 303, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351002237, missile = 351099914, delay = 0.14, x = 162.5, y = 330, z = 0, targetX = -6.363961, targetY = 6.363961, gap = 145 },
            { launch = 351002236, missile = 351099913, delay = 1.52, x = -187.5, y = 315, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
        } },
        { at = 7.5, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002240, missile = 351099921, delay = 0.64, x = -91.5, y = 302, z = 0, targetX = 0, targetY = 0, gap = 110 },
            { launch = 351002242, missile = 351099921, delay = 0.035, x = -108.5, y = 316, z = 0, targetX = -6.0, targetY = 0.0, gap = 110 },
            { launch = 351002248, missile = 351099911, delay = 0.105, x = -164.5, y = 307, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351002251, missile = 351099914, delay = 0.14, x = 165.5, y = 303, z = 0, targetX = -7.071068, targetY = 7.071068, gap = 145 },
            { launch = 351002251, missile = 351099914, delay = 1.42, x = 173.5, y = 300, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
        } },
    },
    [3510023] = {
        { at = 4.9, shape = "Scatter", useShotHeight = true, fixedShape = true, allowOverlap = true, shots = {
            { launch = 351002317, missile = 351099920, delay = 0.0, x = -62.5, y = 312, z = 0, targetX = 6.0, targetY = 0.0, gap = 120 },
            { launch = 351002323, missile = 351099920, delay = 0.886667, x = 41.5, y = 316, z = 0, targetX = -0.0, targetY = -6.0, gap = 120 },
            { launch = 351002327, missile = 351099911, delay = 0.105, x = -94.5, y = 309, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351002330, missile = 351099914, delay = 0.14, x = 89.5, y = 308, z = 0, targetX = -5.656854, targetY = 5.656854, gap = 145 },
            { launch = 351002330, missile = 351099914, delay = 1.82, x = 97.5, y = 302, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
            { launch = 351002327, missile = 351099911, delay = 0.35, x = -130, y = 316, z = 0, targetX = 7, targetY = 0, gap = 145 },
            { launch = 351002330, missile = 351099914, delay = 0.70, x = -70, y = 328, z = 0, targetX = -6, targetY = 4, gap = 145 },
            { launch = 351002327, missile = 351099911, delay = 1.05, x = 0, y = 304, z = 0, targetX = 0, targetY = -5, gap = 145 },
            { launch = 351002330, missile = 351099914, delay = 1.40, x = 70, y = 316, z = 0, targetX = -7, targetY = 0, gap = 145 },
            { launch = 351002327, missile = 351099911, delay = 1.75, x = 130, y = 328, z = 0, targetX = 6, targetY = -4, gap = 145 },
        } },
        -- 8.6秒后不再生成普通星球。
    },
    [3510024] = {
        { at = 1.2, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, laserClearance = 15, shots = {
            { launch = 351051001, missile = 351099922, delay = 0.0, x = -24.5, y = 306.3, z = 0, targetX = 0, targetY = 0, gap = 145, aimedAttack = true },
            { launch = 351051003, missile = 351099922, delay = 0.6, x = 7.5, y = 306.3, z = 0, targetX = 0, targetY = 0, gap = 145, aimedAttack = true },
            { launch = 351051004, missile = 351099911, delay = 0.023333, x = -52.5, y = 302, z = 0, targetX = 9, targetY = 0, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 2.608, x = 35.5, y = 302, z = 0, targetX = 7.660481, targetY = 6.427832, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 0.046667, x = -75.5, y = 317, z = 0, targetX = 1.389459, targetY = 7.878414, gap = 145 },
            { launch = 351081009, missile = 351099914, delay = 2.636, x = 58.5, y = 317, z = 0, targetX = -4.499937, targetY = 7.794265, gap = 145 },
            { launch = 351081011, missile = 351099911, delay = 0.07, x = -52.5, y = 334, z = 0, targetX = -9.396981, targetY = 3.420051, gap = 145 },
            { launch = 351081013, missile = 351099912, delay = 2.664, x = 35.5, y = 334, z = 0, targetX = -7.517585, targetY = -2.736041, gap = 145 },
            { launch = 351081012, missile = 351099913, delay = 0.093333, x = -75.5, y = 302, z = 0, targetX = -4.499937, targetY = -7.794265, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 2.692, x = 58.5, y = 302, z = 0, targetX = 1.736823, targetY = -9.848017, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 0.116667, x = -8.5, y = 334, z = 0, targetX = 6.128385, targetY = -5.142266, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 2.72, x = -60.5, y = 308, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351081009, missile = 351099914, delay = 0.14, x = 66.5, y = 311, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 0.38, x = -34.5, y = 321, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 0.88, x = 18.5, y = 310, z = 0, targetX = 0, targetY = 8, gap = 145 },
            { launch = 351081009, missile = 351099914, delay = 1.58, x = 80.5, y = 323, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 2.15, x = 105.5, y = 307, z = 0, targetX = 0, targetY = -8, gap = 145 },
        } },
        { at = 4.5, shape = "Line", useShotHeight = true, fixedShape = true, allowOverlap = true, laserClearance = 15, shots = {
            { launch = 351001113, missile = 351099922, delay = 0.0, x = -20.5, y = 314.3, z = 0, targetX = -6.24, targetY = 0, gap = 145 },
            { launch = 351001115, missile = 351099922, delay = 2.66, x = 3.5, y = 314.3, z = 0, targetX = 6.24, targetY = 0, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 0.035, x = -52.5, y = 317, z = 0, targetX = 10, targetY = 0, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 2.695, x = 35.5, y = 317, z = 0, targetX = 6.128385, targetY = 5.142266, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 0.07, x = -75.5, y = 334, z = 0, targetX = 1.563141, targetY = 8.863216, gap = 145 },
            { launch = 351081009, missile = 351099914, delay = 2.73, x = 58.5, y = 334, z = 0, targetX = -4.99993, targetY = 8.660295, gap = 145 },
            { launch = 351081011, missile = 351099911, delay = 0.105, x = -52.5, y = 302, z = 0, targetX = -7.517585, targetY = 2.736041, gap = 145 },
            { launch = 351081013, missile = 351099912, delay = 2.765, x = 35.5, y = 302, z = 0, targetX = -8.457283, targetY = -3.078046, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 0.14, x = 43.5, y = 323, z = 0, targetX = -7.599342, targetY = -2.5, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 2.8, x = -83.5, y = 328, z = 0, targetX = 8.645808, targetY = 2.5, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 0.58, x = -102.5, y = 309, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 1.36, x = 92.5, y = 324, z = 0, targetX = 0, targetY = 8, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 2.15, x = -5.5, y = 307, z = 0, targetX = 8, targetY = 0, gap = 145 },
        } },
        { at = 7.2, shape = "V", useShotHeight = true, fixedShape = true, allowOverlap = true, laserClearance = 15, shots = {
            { launch = 351051031, missile = 351099922, delay = 0.0, x = -29.5, y = 322.3, z = 0, targetX = 6.24, targetY = 0.0, gap = 145 },
            { launch = 351051032, missile = 351099922, delay = 1.33, x = -19, y = 314.3, z = 0, targetX = 4.412, targetY = 4.412, gap = 145 },
            { launch = 351051034, missile = 351099922, delay = 2.66, x = 2, y = 314.3, z = 0, targetX = -4.412, targetY = 4.412, gap = 145 },
            { launch = 351051035, missile = 351099922, delay = 0.035, x = 12.5, y = 322.3, z = 0, targetX = -6.24, targetY = 0.0, gap = 145 },
            { launch = 351051036, missile = 351099912, delay = 0.07, x = -52.5, y = 334, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351051012, missile = 351099913, delay = 1.376667, x = 35.5, y = 334, z = 0, targetX = 4.499937, targetY = 7.794265, gap = 145 },
            { launch = 351051013, missile = 351099914, delay = 2.73, x = -75.5, y = 302, z = 0, targetX = -4.99993, targetY = 8.660295, gap = 145 },
            { launch = 351051014, missile = 351099911, delay = 0.105, x = 58.5, y = 302, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051121, missile = 351099912, delay = 1.423333, x = -52.5, y = 317, z = 0, targetX = -4.499937, targetY = -7.794265, gap = 145 },
            { launch = 351051036, missile = 351099912, delay = 2.8, x = 35.5, y = 317, z = 0, targetX = 4.99993, targetY = -8.660295, gap = 145 },
            { launch = 351051036, missile = 351099912, delay = 0.14, x = -60.5, y = 335, z = 0, targetX = 7.599342, targetY = 2.5, gap = 145 },
            { launch = 351051014, missile = 351099911, delay = 1.47, x = 66.5, y = 300, z = 0, targetX = -8.645808, targetY = -2.5, gap = 145 },
            { launch = 351051005, missile = 351099912, delay = 0.4, x = 100.5, y = 321, z = 0, targetX = 8, targetY = 0, gap = 145 },
            { launch = 351051006, missile = 351099913, delay = 0.95, x = -95.5, y = 311, z = 0, targetX = 0, targetY = -8, gap = 145 },
            { launch = 351081009, missile = 351099914, delay = 1.6, x = 28.5, y = 327, z = 0, targetX = -8, targetY = 0, gap = 145 },
            { launch = 351051004, missile = 351099911, delay = 2.1, x = -31.5, y = 305, z = 0, targetX = 0, targetY = 8, gap = 145 },
        } },
    },
}

---定时强制释放模式配置。skillActionId 为 0 时，该模式不释放技能。
---initialDelay、interval 单位为秒；首次释放从战斗开始计时。
local TimedForceSkill = {
    skillActionId = 3510001, -- 测试强制模式默认关闭，避免每3秒打断两阶段动作。
    initialDelay = 1,
    interval = 25,
}

---7.0空战亚利乌斯两阶段（维罗妮卡占位）
---初始没有目标：直到场上出现带 3508001/3508002 Buff 的玩家，才锁定为目标并正式开始执行 AI。
---@class XChar3510 : XFightBase
---@field _haveCharInitialized boolean 首帧角色初始化是否完成
---@field _pendingPhaseBuffId number|false 首帧初始化前收到的阶段标记
---@field _playerTargetUUID number|nil 首次找到后固定缓存的玩家UUID
---@field _interleavedShots table[]|false 当前动作待安排的穿插弹，实例内复用
---@field _bodyCollisionCandidates table<string, table>|nil 原生互碰候选，仅本体重叠才销毁
---@field _giantExplosionMissiles table<number, table>|nil 已记录的大恒星及目标；死亡仅通知连续前飞
---@field _planetFlightPrediction table|nil Boss流程推测的玩家前向距离，不用玩家坐标作为出生参考
local XChar3510 = XDlcScriptManager.RegCharScript(3510, "XChar3510", Base)

XChar3510.SkillCastType = {
    Sequence = 1,
    TimedForce = 2,
}

---首帧角色初始化：补出生Buff并执行原ScriptInit逻辑。
---@return nil
function XChar3510:CharInit()
    if not self._proxy:TryQueryBuffLevel(self._uuid, 1000418) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000418, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3510000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3510000, 1, 0, 0)
    end
    self:HideSword()
    -- 开局添加通用锁1血 Buff；重新获得控制权时只补缺失的 Buff。
    if not self._proxy:TryQueryBuffLevel(self._uuid, 1000446) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1)
    end
    --self:SetMonsterAiOpen(false)
    -- 正式 AI：按 PhaseSkillSequences 顺序释放；TimedForce 仅保留给单招测试。
    self:SetSkillCastType(XChar3510.SkillCastType.Sequence)
    self._proxy:AddNpcFlag(self._uuid, ENpcFlag.ForbidCheckOnAir) --去掉地空检查
    self._proxy:SetNpcGravity(self._uuid, 0, 0) --清空重力
    self._proxy:NpcStopMove(self._uuid)
    self._proxy:AbortAction(self._uuid, true)
    -- 新生成Boss默认关闭AI，等待外部添加3510001/3510002阶段标记。
    -- 重新获得控制权时保留已明确设置的开关状态。
    if self.isMonsterAiOpen == nil then
        self:SetMonsterAiOpen(false)
    end
    if not self._sequencePhase then
        self:SetPhase(PhaseSkillSequences[self.phase] and self.phase or 1)
    else
        self._nextCastTime = nil
    end
    self._timedForceNextCastTime = self._timedForceNextCastTime
            or self._proxy:GetFightTime() + TimedForceSkill.initialDelay
    self._haveCharInitialized = true
    local phaseBuffId = self._pendingPhaseBuffId
    self._pendingPhaseBuffId = false
    if phaseBuffId and self._proxy:TryQueryBuffLevel(self._uuid, phaseBuffId) then
        self:OnNpcAddBuffEvent(self._uuid, self._uuid, phaseBuffId)
    end
    self:SetMonsterAiOpen(false)
end

function XChar3510:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._interleavedShots = self._interleavedShots or {}
    self:ClearInterleavedShots(true)
    self:ClearNuclearQteNotification()
    self._haveCharInitialized = false
    self._pendingPhaseBuffId = false
    self:ClearGiantExplosionNotifications()
    self._playerTargetUUID = nil
    self._nextPlayerTargetSearchTime = nil
    self._airCombatPendingDialogue = {}
end

---切换阶段并重置到该阶段第一招；不打断当前动作，完成后再开始新序列。
---重复设置同一阶段不重置；forceRestart 为 true 时即使已是该阶段也重置。
---兼容关卡直接修改 self.phase 的旧写法。
---@param phase number 1或2
---@param forceRestart boolean|nil
---@return boolean
function XChar3510:SetPhase(phase, forceRestart)
    local sequence = PhaseSkillSequences[phase]
    if not sequence then
        return false
    end
    if self._sequencePhase == phase and not forceRestart then
        self.phase = phase
        return true
    end
    if self._sequencePhase ~= phase then
        self._airCombatDialogueAiStartPhase = false
        self._airCombatDialogueAiStartDelivered = false
        self._airCombatPendingDialogue = {}
    end
    self:ClearInterleavedShots(true)
    self:ClearGiantExplosionNotifications()
    self.phase = phase
    self._sequencePhase = phase
    self._skillIndex = 1
    self._skillReadyTimeById = {}
    self._nextCastTime = nil
    self:_resetSequenceEndState()
    self:ClearMissileSequenceWait()
    self._flightAfterExplosion = false
    self._planetFlightStartedAt = self._proxy:GetFightTime()
    self._planetExplosionAt = nil
    self._flightCurrentActionId = nil
    self._flightExpectedExplosionAt = nil
    self._flightActionEndById = nil
    local fightTime = self._proxy:GetFightTime()
    for _, skillConfig in ipairs(sequence) do
        self._skillReadyTimeById[skillConfig.skillActionId] = fightTime + skillConfig.initialCooldown
    end
    return true
end

---清理剑柄、剑身的隐藏Buff；显示剑标记和主动显示入口共用。
function XChar3510:ClearSwordHideBuffs()
    for _, buffId in ipairs(HideSwordBuffIds) do
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

---先隐藏剑身，再补剑柄；已有Buff不重复添加。
function XChar3510:HideSword()
    if self._proxy:CheckBuffByKind(self._uuid, ShowSwordBuffId) then
        self._proxy:RemoveBuff(self._uuid, ShowSwordBuffId)
    end
    for _, buffId in ipairs(HideSwordBuffIds) do
        if not self._proxy:TryQueryBuffLevel(self._uuid, buffId) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
        end
    end
end

---显示整把剑；先清两种隐藏Buff，再添加显示剑标记。
function XChar3510:ShowSword()
    self:ClearSwordHideBuffs()
    if not self._proxy:TryQueryBuffLevel(self._uuid, ShowSwordBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ShowSwordBuffId, 1)
    end
end

---设置亚利乌斯怪物 AI 开关；关闭后不释放技能，未缓存玩家时仍由Tick查找。
---@param isOpen boolean
function XChar3510:SetMonsterAiOpen(isOpen)
    if self._haveCharInitialized and isOpen then
        self:HideSword()
    end
    self.isMonsterAiOpen = isOpen
    if not isOpen then
        self:ClearInterleavedShots()
        self._nextCastTime = nil
    end
end

---设置亚利乌斯的技能释放模式。
---@param castType number XChar3510.SkillCastType
function XChar3510:SetSkillCastType(castType)
    if castType == XChar3510.SkillCastType.Sequence
        or castType == XChar3510.SkillCastType.TimedForce then
        if self.skillCastType ~= castType then
            self:ClearMissileSequenceWait()
        end
        self.skillCastType = castType
        self._nextCastTime = nil
    end
end

---注册“当前阶段 Sequences 技能全部放完 -> 等待 interval -> 执行函数”的接口。
---一二阶段各自独立注册，重复注册同一阶段会覆盖；计时从最后一招释放成功那一刻开始。
---interval 传 nil 时，沿用该阶段最后一招的 interval 作为默认收尾等待。
---@param phase number 1 或 2
---@param interval number|nil 收尾等待时间，单位秒
---@param callback function|nil 形如 function(char, phase) end；传 nil 表示只停止循环、不执行逻辑
---@return boolean 是否注册成功
function XChar3510:SetPhaseEndCallback(phase, interval, callback)
    if not PhaseSkillSequences[phase] then
        return false
    end
    if callback ~= nil and type(callback) ~= "function" then
        return false
    end
    self._phaseEndConfig = self._phaseEndConfig or {}
    self._phaseEndConfig[phase] = {
        interval = interval,
        callback = callback,
    }
    return true
end

---清空当前阶段的收尾状态。
function XChar3510:_resetSequenceEndState()
    self._sequenceFinished = false
    self._sequenceEndFired = false
    self._sequenceEndTime = nil
end

---取当前阶段收尾等待：优先用注册时的 interval，否则用该阶段最后一招的 interval。
---@return number
function XChar3510:GetPhaseSequenceEndInterval()
    local config = self._phaseEndConfig and self._phaseEndConfig[self._sequencePhase]
    if config and config.interval then
        return math.max(0, config.interval)
    end
    local sequence = PhaseSkillSequences[self._sequencePhase]
    local lastSkillConfig = sequence and sequence[#sequence]
    return lastSkillConfig and lastSkillConfig.interval or 0
end

---阶段序列放完后接管 Update：等待 interval 并执行一次阶段结束逻辑，期间不再释放技能。
---@return boolean true 表示本帧已由收尾流程接管
function XChar3510:UpdatePhaseSequenceEnd()
    if not self._sequenceFinished then
        return false
    end
    if self._sequenceEndFired then
        return true
    end
    if self._proxy:GetFightTime() < self._sequenceEndTime
        or not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return true
    end
    -- 末招保持完整动作总时长，避免缩短释放段后提前进入Timeline。
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if hasAction and hasTime and actionId == self._flightCurrentActionId then
        local template = self._proxy:GetSkillActionTemplate(actionId)
        if template and elapsed < template.BeforeTime + template.CastTime + template.AfterTime then return true end
    end
    self._sequenceEndFired = true
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    local player = playerUUID ~= 0 and self._proxy:GetActorScriptObject(EScriptType.Npc, playerUUID, 3508)
    if player and player.StopFlyCombatForwardMove then player:StopFlyCombatForwardMove() end
    local config = self._phaseEndConfig and self._phaseEndConfig[self._sequencePhase]
    if config and config.callback then
        config.callback(self, self._sequencePhase)
        self:ShowSword() --先执行关卡通知回调，再添加显示剑Buff
    else
        self:OnPhaseSequenceEnd(self._sequencePhase)
    end
    return true
end

---阶段收尾等待结束后的默认入口；未注册回调时调用，可在本脚本或关卡里覆写。
---@param phase number
---@return nil
function XChar3510:OnPhaseSequenceEnd(phase)
    self:SetMonsterAiOpen(false) --关闭AI
    -- 先停止本地玩家前飞，再通知关卡；不依赖信号广播或关卡回调顺序。
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if playerUUID ~= 0 then
        local playerScript = self._proxy:GetActorScriptObject(EScriptType.Npc, playerUUID, 3508)
        if playerScript and playerScript.StopFlyCombatForwardMove then
            playerScript:StopFlyCombatForwardMove()
        end
    end
    if phase == 1 then
        self._proxy:SendCombatSignal(self._uuid, 9) --一阶段结束标记备进QTE
    end
    if phase == 2 then
        self._proxy:SendCombatSignal(self._uuid, 10) --二阶段结束标记准备进QTE
    end
    self:ShowSword() --信号发送调用返回后，再添加显示剑Buff
end

---重新武装当前阶段序列，供收尾回调里再循环一轮时调用。
---@return boolean
function XChar3510:RestartPhaseSequence()
    local sequence = PhaseSkillSequences[self._sequencePhase]
    if not sequence then
        return false
    end
    self._skillReadyTimeById = self._skillReadyTimeById or {}
    self._skillIndex = 1
    self._nextCastTime = nil
    self:_resetSequenceEndState()
    self:ClearMissileSequenceWait()
    self._flightAfterExplosion = false
    self._flightCurrentActionId = nil
    self._flightExpectedExplosionAt = nil
    local fightTime = self._proxy:GetFightTime()
    for _, skillConfig in ipairs(sequence) do
        self._skillReadyTimeById[skillConfig.skillActionId] = fightTime
    end
    return true
end

---注册本脚本需要监听的世界事件。
function XChar3510:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    self._proxy:RegisterEvent(EWorldEvent.MissileEnterMissileTrigger)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectHpChanged)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectBeforeHit)
end

---只使用已有事件字段；场景物仍在受击事件派发时存在，可查询其当前模板。
function XChar3510:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.SceneObjectBeforeHit and eventArgs.OldHp > 0
        and eventArgs.Damage > 0 and eventArgs.LauncherUUID == self:GetMarkedPlayerTarget() then
        local fight = CS.StatusSyncFight.XFightClient.FightInstance
        local sceneObject = fight and fight.CurrentLevel:GetActor(eventArgs.SceneObjectUUID)
        if sceneObject and MEDIUM_STAR_SCENE_OBJECT_IDS[sceneObject.TemplateId] then
            local maxHp = self._proxy:GetSceneObjectMaxHp(eventArgs.SceneObjectUUID)
            if maxHp > 0 then self._proxy:SetSceneObjectHitContext(eventArgs.ContextId, math.ceil(maxHp / MEDIUM_STAR_HIT_COUNT), false) end
        end
    end
    if eventType == EWorldEvent.SceneObjectHpChanged
        and eventArgs.OldHp > 0 and eventArgs.NewHp <= 0
        and eventArgs.LauncherUUID == self:GetMarkedPlayerTarget()
        and self._proxy:GetLocalPlayerNpcId() > 0 then
        local fight = CS.StatusSyncFight.XFightClient.FightInstance
        local sceneObject = fight and fight.CurrentLevel:GetActor(eventArgs.SceneObjectUUID)
        -- 血量归零才算一阶段大能量球被击破；寿命结束不触发这句。
        if sceneObject and sceneObject.TemplateId == 3510107 then
            self:RequestAirCombatDialogue(67, 1)
        end
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---用实际本体碰撞体复核接触；不采用震屏半径或子弹上的子检测碰撞体。
function XChar3510:IsMissileBodyTouching(bodyUUID, targetUUID)
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    local level = fight and fight.CurrentLevel
    if not level then return false, false end
    local body = level:GetActor(bodyUUID)
    local target = level:GetActor(targetUUID)
    local bodyU = body and body.ColliderComponent and body.ColliderComponent.UMissile
    local targetU = target and target.ColliderComponent and target.ColliderComponent.UMissile
    if not bodyU or not targetU then return false, false end
    local colliderType = typeof(CS.UnityEngine.Collider)
    local bodyColliders = bodyU:GetComponentsInChildren(colliderType,true)
    local targetColliders = targetU:GetComponentsInChildren(colliderType,true)
    local missileType = typeof(CS.StatusSyncFight.UMissile)
    for i=0,bodyColliders.Length-1 do
        local a = bodyColliders[i]
        if a.enabled and a.gameObject.activeInHierarchy
            and a:GetComponentInParent(missileType) == bodyU then
            for j=0,targetColliders.Length-1 do
                local b = targetColliders[j]
                if b.enabled and b.gameObject.activeInHierarchy
                    and b:GetComponentInParent(missileType) == targetU then
                    local touching = CS.UnityEngine.Physics.ComputePenetration(
                        a,a.transform.position,a.transform.rotation,b,b.transform.position,b.transform.rotation)
                    if touching then return true, true end
                end
            end
        end
    end
    return false, true
end

---原生Enter仅提供候选；只有本体真实相交才销毁普通星球。
function XChar3510:OnMissileEnterMissile(triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)
    if not self._haveCharInitialized or triggerLauncherUUID ~= self._uuid or targetLauncherUUID ~= self._uuid
        or triggerMissileUUID == targetMissileUUID then return end
    local foundTrigger, triggerId = self._proxy:MissileUUIDToTemplateId(triggerMissileUUID)
    local foundTarget, targetId = self._proxy:MissileUUIDToTemplateId(targetMissileUUID)
    if not foundTrigger or not foundTarget or SCREEN_SHAKE_PROBE_IDS[triggerId] or SCREEN_SHAKE_PROBE_IDS[targetId] then return end
    -- 统一碰撞方向：普通星球和激光相撞时，无论原生Enter回调的先后顺序，都销毁普通星球。
    local bodyUUID, bodyId, smallUUID, smallId = triggerMissileUUID, triggerId, targetMissileUUID, targetId
    if STAR_PLANET_COLLISION_SMALL_IDS[bodyId]
        and (STAR_PLANET_COLLISION_STAR_IDS[smallId] or LASER_ENERGY_COLLISION_IDS[smallId]) then
        bodyUUID, bodyId, smallUUID, smallId = smallUUID, smallId, bodyUUID, bodyId
    end
    if (LASER_ENERGY_COLLISION_IDS[bodyId] and GIANT_PHASE_BY_MISSILE_ID[smallId])
        or (LASER_ENERGY_COLLISION_IDS[smallId] and GIANT_PHASE_BY_MISSILE_ID[bodyId]) then return end
    local validBody = STAR_PLANET_COLLISION_STAR_IDS[bodyId] or LASER_ENERGY_COLLISION_IDS[bodyId]
    if not validBody or not STAR_PLANET_COLLISION_SMALL_IDS[smallId] then return end
    local touching, valid = self:IsMissileBodyTouching(bodyUUID,smallUUID)
    if touching then
        self._proxy:DestroyMissileByUUID(smallUUID)
    elseif valid then
        -- 子范围先进入时，保留规范化后的候选，避免本体后来接触却没有新的Enter事件。
        self._bodyCollisionCandidates = self._bodyCollisionCandidates or {}
        local key = tostring(bodyUUID)..":"..tostring(smallUUID)
        self._bodyCollisionCandidates[key] = {body=bodyUUID,target=smallUUID}
    end
end

---只重查原生事件产生的候选，不枚举全场子弹。
function XChar3510:UpdateBodyCollisionCandidates()
    for key,pair in pairs(self._bodyCollisionCandidates or {}) do
        local bodyFound, bodyId = self._proxy:MissileUUIDToTemplateId(pair.body)
        local targetFound, targetId = self._proxy:MissileUUIDToTemplateId(pair.target)
        local laserGiantPair = bodyFound and targetFound and (
            (LASER_ENERGY_COLLISION_IDS[bodyId] and GIANT_PHASE_BY_MISSILE_ID[targetId])
            or (LASER_ENERGY_COLLISION_IDS[targetId] and GIANT_PHASE_BY_MISSILE_ID[bodyId]))
        if laserGiantPair then
            self._bodyCollisionCandidates[key]=nil
        else
            local touching, valid = self:IsMissileBodyTouching(pair.body,pair.target)
            if touching then self._proxy:DestroyMissileByUUID(pair.target) end
            if touching or not valid then self._bodyCollisionCandidates[key]=nil end
        end
    end
end

---切阶段、重获控制或终止时清理旧爆炸记录和流程推测。
function XChar3510:ClearGiantExplosionNotifications()
    -- 兼容旧实例：撤销热重载前安排的传送计时器。
    for taskId in pairs(self._teleportTimerTasks or {}) do self._proxy:RemoveTimerTask(taskId) end
    self._teleportTimerTasks, self._teleportMissiles = nil, nil
    self._giantExplosionMissiles = {}
    self._planetFlightPrediction, self._planetKnockbackPrediction = nil, nil
end

---只缓存本Boss本次动作生成的大恒星；检测弹不参与流程通知。
function XChar3510:TrackGiantExplosionMissile(missileUUID)
    if not self._haveCharInitialized then return end
    local found, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local phase = found and GIANT_PHASE_BY_MISSILE_ID[missileId]
    if not phase or phase ~= self._sequencePhase then return end
    self:RequestAirCombatDialogue(phase == 1 and 66 or 74, phase)
    self._giantExplosionMissiles = self._giantExplosionMissiles or {}
    self._giantExplosionMissiles[missileUUID] = {phase=phase, targetUUID=self:GetMarkedPlayerTarget()}
    self._flightExpectedExplosionAt = self._proxy:GetFightTime() + GIANT_LIFETIME_SECONDS
end

---大恒星死亡仅通知一次连续前飞/镜头过渡，没有传送或闪屏兜底。
function XChar3510:NotifyGiantExplosion(missileUUID)
    local notification = self._giantExplosionMissiles and self._giantExplosionMissiles[missileUUID]
    if not notification then return end
    self._giantExplosionMissiles[missileUUID] = nil
    if notification.phase ~= self._sequencePhase or self._sequenceEndFired then return end
    self:UpdatePlanetFlightPrediction()
    self._flightAfterExplosion = true
    self._planetExplosionAt = self._proxy:GetFightTime()
    self._flightExpectedExplosionAt = nil
    local target = notification.targetUUID or self:GetMarkedPlayerTarget()
    if target and self:IsEnemyTargetValid(target) then
        local player = self._proxy:GetActorScriptObject(EScriptType.Npc, target, 3508)
        if player and player.OnBattleGiantExplosion then player:OnBattleGiantExplosion(notification.phase) end
    end
end

---阶段重置或模式切换时清理等待；不修改关卡控制的 AI 开关。
function XChar3510:ClearMissileSequenceWait()
    self._missileSequenceWait = nil
    self._skipNextSkillInterval = false
end

---释放前建立等待，兼容动作在 CastActionToTarget 内立即生成子弹。
function XChar3510:BeginMissileSequenceWait(skillConfig)
    if not skillConfig.waitMissileId then return end
    self._missileSequenceWait = {
        actionId = skillConfig.skillActionId,
        missileId = skillConfig.waitMissileId,
        interval = skillConfig.waitMissileId == 3510107 and 0.05 or math.max(0, skillConfig.interval),
        missiles = {},
        count = 0,
        hasMissile = false,
    }
end

---按主弹配置、动作 ID 和本次 CastId 筛选；检测弹和其他释放批次不参与。
function XChar3510:OnMissileCreateEvent(missileUUID)
    local found, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local valid, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
    local ballActionId = templateId == 3510107 and 3510014 or templateId == 3510108 and 3510022
    if found and valid and ballActionId and actionId == ballActionId and castId >= 0
        and castId == self._proxy:GetNpcSkillActionCastId(self._uuid, ballActionId) then
        self:TrackGiantExplosionMissile(missileUUID)
    end
    if found and valid and templateId == 3510128 and actionId == 3510015 and self._sequencePhase == 1
        and castId >= 0 and castId == self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) then
        self:UpdatePlanetFlightPrediction()
        local hitTemplate = self._proxy:GetSkillActionTemplate(3508002)
        local duration = hitTemplate and hitTemplate.BeforeTime + hitTemplate.CastTime + hitTemplate.AfterTime or 1.767
        self._planetKnockbackPrediction = {startedAt=self._proxy:GetFightTime(), duration=duration}
        local target = self:GetMarkedPlayerTarget()
        local player = target and self._proxy:GetActorScriptObject(EScriptType.Npc, target, 3508)
        if player and player.PrepareBattleKnockbackCamera then player:PrepareBattleKnockbackCamera(missileUUID) end
    end
    local wait = self._missileSequenceWait
    if not wait or wait.missiles[missileUUID] then return end
    if not found or templateId ~= wait.missileId then return end
    local expectedCastId = wait.castId
        or self._proxy:GetNpcSkillActionCastId(self._uuid, wait.actionId)
    if not valid or actionId ~= wait.actionId or castId ~= expectedCastId
        or expectedCastId < 0 then return end
    wait.missiles[missileUUID] = true
    wait.count = wait.count + 1
    wait.hasMissile = true
    wait.lastDeathTime = nil
end

---命中、击破和寿命结束统一由死亡事件移除已记录的子弹 UUID。
function XChar3510:OnMissileDeadEvent(missileUUID)
    self:NotifyGiantExplosion(missileUUID)
    local wait = self._missileSequenceWait
    if not wait or not wait.missiles[missileUUID] then return end
    wait.missiles[missileUUID] = nil
    wait.count = wait.count - 1
    if wait.count == 0 and (wait.actionId == 3510014 or wait.actionId == 3510022) then
        self._planetWaveContext, self._skill12EnergyContext = nil, nil
        if wait.actionId == 3510022 then self:ClearPhase2ExplosionMissiles() end
    end
    if wait.count == 0 then
        wait.lastDeathTime = self._proxy:GetFightTime()
    end
end

---等待动作结束、主弹全部死亡及原interval；连续前飞不再等待传送。
function XChar3510:UpdateMissileSequenceWait()
    local wait = self._missileSequenceWait
    if not wait then return false end
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) or wait.count > 0 then
        return true
    end
    if not wait.lastDeathTime then
        -- 动作被打断或没有成功生成主弹时，从动作结束起等待，避免 AI 永久挂起。
        wait.lastDeathTime = self._proxy:GetFightTime()
        if not wait.hasMissile then
            self._flightAfterExplosion = true -- 未生成大球也继续轴；不等待不存在的爆炸。
            self._planetExplosionAt = self._proxy:GetFightTime()
            local target = self:GetMarkedPlayerTarget()
            local player = target and self._proxy:GetActorScriptObject(EScriptType.Npc, target, 3508)
            if player and player.OnBattleGiantExplosion then player:OnBattleGiantExplosion(self._sequencePhase) end
            XLog.Warning("[3510AI] 动作未生成等待主弹，改为动作结束后等待：", wait.actionId, wait.missileId)
        end
    end
    local fightTime = self._proxy:GetFightTime()
    if fightTime < wait.lastDeathTime + wait.interval then return true end
    self._missileSequenceWait = nil
    -- 已等过特殊动作的 interval，不再追加下一条技能的普通 interval。
    self._skipNextSkillInterval = true
    self._nextCastTime = fightTime
    return false
end

---监听 Buff 添加：显示剑时清理隐藏剑；阶段标记准备技能轴并开启AI。
---@param casterNpcUUID number 添加Buff的发起者UUID
---@param npcUUID number 被添加Buff的NpcUUID
---@param buffId number Buff表Id
---@param buffKinds table
---@param buffUUId number
function XChar3510:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid then
        return
    end
    if not self._haveCharInitialized and PhaseBuffIds[buffId] then
        self._pendingPhaseBuffId = buffId
        return
    end

    -- 外部添加显示剑Buff时，也清理剑柄、剑身两种隐藏Buff。
    if buffId == ShowSwordBuffId then
        self:ClearSwordHideBuffs()
        return
    end

    local phase = PhaseBuffIds[buffId]
    if not phase then
        return
    end

    -- 先重置技能序列和等待状态；找到有效玩家后才正式开始攻击。
    self:SetPhase(phase, true)
    self._aiStarted = false
    self._airCombatDialogueAiStartPhase = false
    self._airCombatDialogueAiStartDelivered = false
    self:SetMonsterAiOpen(true)
end

---@param dt number
function XChar3510:Update(dt)
    Base.Update(self, dt)
    if not self._haveCharInitialized then
        self:CharInit()
    end
    self:UpdateMarkedPlayerTarget()
    if dt ~= 0 then self:UpdateBodyCollisionCandidates() end
    if dt ~= 0 then self:UpdateNuclearQteNotification() end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying) then
        self:ClearPhaseBgm()
    end
    if dt ~= 0 then self:FlushAirCombatDialogueRequests() end
    if dt == 0 or not self.isMonsterAiOpen then
        return
    end

    if self.phase ~= self._sequencePhase then
        if not self:SetPhase(self.phase) then
            self.phase = self._sequencePhase
        end
    end

    self:UpdatePlanetFlightPrediction()
    self:UpdateAttack04CameraShake()
    self:UpdatePlanetWaves()
    self:UpdateLaserSchedule()
    if self:UpdateMissileSequenceWait() then return end

    -- 当前阶段序列已放完：等待 interval 后执行一次阶段结束逻辑，期间不再释放技能
    if self:UpdatePhaseSequenceEnd() then
        return
    end

    local targetUUID = self:GetValidTarget()
    if not targetUUID then
        -- 场上还没有带玩家标识 Buff 的目标：保持待机，AI 不正式开始
        self._nextCastTime = nil
        return
    end
    if self._proxy:GetFightTargetId(self._uuid) ~= targetUUID then
        self._proxy:SetFightTarget(self._uuid, targetUUID)
    end

    if not self._aiStarted then
        self:_OnAiStart(targetUUID)
    end

    if self.skillCastType == XChar3510.SkillCastType.Sequence then
        self:TryCastNextSkill(targetUUID)
    elseif self.skillCastType == XChar3510.SkillCastType.TimedForce then
        self:TryCastTimedForceSkill(targetUUID)
    end
end

---首次锁定到带玩家标识 Buff 的目标：从这一刻起才算正式开始执行 AI。
---启动时把当前阶段技能轴重置到第一招，开场等待从锁定那一刻开始计时。
---@param targetUUID number
function XChar3510:_OnAiStart(targetUUID)
    self:HideSword()
    self._aiStarted = true
    self:SetPhase(self.phase, true)
    self:PlayPhaseBgm()
    local phaseBuffId = PhaseBgmBuffIds[self._sequencePhase]
    if self.isMonsterAiOpen and phaseBuffId and self._proxy:TryQueryBuffLevel(self._uuid, phaseBuffId) then
        self._airCombatDialogueAiStartPhase = self._sequencePhase
        self._airCombatDialogueAiStartDelivered = false
        self:FlushAirCombatDialogueRequests()
    end
end

---BGM走客户端全局战斗音乐通道；阶段切换立即结束旧请求，避免两曲同时播放。
---同阶段重复标记/AI重启不重播，不影响CV台词通道。
function XChar3510:PlayPhaseBgm()
    local cueId = PhaseBgmCueIds[self._sequencePhase]
    if not cueId or self._phaseBgmCueId == cueId then return end
    local buffId = PhaseBgmBuffIds[self._sequencePhase]
    if not self.isMonsterAiOpen or not self._aiStarted
        or not self._proxy:TryQueryBuffLevel(self._uuid, buffId) then return end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying) then return end
    -- 显式清除上一首；淡出为0，停止后才发起新曲，不做交叉淡入淡出。
    local otherCueId = self._sequencePhase == 1 and PhaseBgmCueIds[2] or PhaseBgmCueIds[1]
    self._proxy:StopMusic(otherCueId, 0)
    self._proxy:PlayMusicInOut(cueId, 0, -1, -1, -1, 0, 0)
    self._phaseBgmCueId = cueId
end

---退出Boss脚本时结束该脚本来源的两首阶段BGM，避免战斗结束后残留。
function XChar3510:ClearPhaseBgm()
    if not self._phaseBgmCueId then return end
    self._proxy:StopMusic(PhaseBgmCueIds[1], 0)
    self._proxy:StopMusic(PhaseBgmCueIds[2], 0)
    self._phaseBgmCueId = nil
end

---按实际成功起手事件触发，兼容技能轴及外部强制释放。
function XChar3510:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    self:StartInterleavedShots(skillActionId, isAbort)
    self:StartLaserSchedule(skillActionId, isAbort)
    self:StartAttack04CameraShake(skillActionId, isAbort)
    self:ClearNuclearQteNotification() -- 暂停第4秒的9秒护盾外观通知。
    self:ClearPlayerHitShieldForAction(skillActionId, isAbort)
    if skillActionId == 3510017 then
        self:RequestAirCombatDialogue(69, 1)
    elseif skillActionId == 3510023 then
        self:RequestAirCombatDialogue(75, 2)
    end
end


---二阶段暂时关闭护盾Buff；命中和爆炸判定保持正常。
function XChar3510:ClearPlayerHitShieldForAction(actionId, isAbort)
    if isAbort or self._sequencePhase ~= 2 then return end
    local playerUUID = self:GetMarkedPlayerTarget()
    if playerUUID then self._proxy:RemoveBuff(playerUUID, PLAYER_HIT_SHIELD_BUFF_ID) end
end

---取消尚未发出的QTE通知；已经生成的绑定子弹按自身9秒寿命结束。
function XChar3510:ClearNuclearQteNotification()
    self._nuclearQtePending = nil
end

---按本次实际动作起点武装；超过4秒的部分释放不补发已经跳过的事件。
function XChar3510:StartNuclearQteNotification(actionId, isAbort)
    self:ClearNuclearQteNotification()
    if actionId ~= 3510024 or isAbort or self._sequencePhase ~= 2 or not self.isMonsterAiOpen then return end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if not hasTime or elapsed > 4 or castId < 0 then return end
    self._nuclearQtePending = { actionId = actionId, castId = castId }
end

---用动作ElapsedTime跨过4秒触发一次，避免全局计时器受NPC暂停/倍速影响而迟发。
function XChar3510:UpdateNuclearQteNotification()
    local pending = self._nuclearQtePending
    if not pending then return end
    if not self.isMonsterAiOpen or self._sequencePhase ~= 2 or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) or self._proxy:CheckNpcCurActionIsDone(self._uuid)
        or self._proxy:GetNpcSkillActionCastId(self._uuid, pending.actionId) ~= pending.castId then
        self:ClearNuclearQteNotification()
        return
    end
    local hasAction, currentId = self._proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasAction or currentId ~= pending.actionId or not hasTime then
        self:ClearNuclearQteNotification()
        return
    end
    if elapsed < 4 then return end
    self:ClearNuclearQteNotification()
    local playerUUID = self:GetMarkedPlayerTarget()
    if not playerUUID then return end
    local args = XEventManager.GetEventArgs(EFightLuaEvent.AriusNuclearQTE)
    args.SourceNpcUUID, args.TargetNpcUUID, args.SkillActionId, args.CastId = self._uuid, playerUUID, pending.actionId, pending.castId
    self:DispatchLuaEvent(ELuaEventTarget.Npc, EFightLuaEvent.AriusNuclearQTE, args)
    XEventManager.ReleaseEvenArgs(args)
end

---动作退出（含打断）时立即撤销本次技能尚未出生的穿插弹。
function XChar3510:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid then
        if self._laserScheduleContext and self._laserScheduleContext.actionId == skillActionId then
            self._laserScheduleContext = nil
        end
        local wait = self._missileSequenceWait
        if (skillActionId == 3510014 or skillActionId == 3510022) and not isAbort and wait and wait.actionId == skillActionId and wait.count > 0 then
            return -- 正常动作结束后保留等待大恒星期间的规则阵列，打断仍取消。
        end
        self:ClearInterleavedShots()
    end
end

---停止本次3510015来源的两类震动，不影响玩家实际推飞后的独立余震。
function XChar3510:ClearAttack04CameraShake()
    local context = self._attack04ShakeContext
    self._attack04ShakeContext = nil
    if context and context.target and self._proxy:CheckNpc(context.target) then
        local player = self._proxy:GetActorScriptObject(EScriptType.Npc,context.target,3508)
        if player and player.ClearInteractionNoiseGroup then player:ClearInteractionNoiseGroup("blade-") end
        self._proxy:ApplyMagic(self._uuid, context.target, 3510212, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, context.target, 3510213, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, context.target, 3510221, 1, 0, 1)
    end
end

function XChar3510:StartAttack04CameraShake(actionId, isAbort)
    self:ClearAttack04CameraShake()
    if (actionId ~= 3510015 and actionId ~= 3510023) or isAbort or not self.isMonsterAiOpen then return end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if not hasTime or elapsed >= 12.4 or castId < 0 then return end
    self._attack04ShakeContext = {actionId=actionId, castId=castId, index=1}
    self:UpdateAttack04CameraShake()
end

function XChar3510:UpdateAttack04CameraShake()
    local context = self._attack04ShakeContext
    if not context then return end
    local proxy = self._proxy
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not self.isMonsterAiOpen or not proxy:CheckNpc(self._uuid) or proxy:IsNpcDead(self._uuid)
        or not hasAction or actionId ~= context.actionId or not hasTime
        or proxy:GetNpcSkillActionCastId(self._uuid, actionId) ~= context.castId or elapsed >= 12.4 then
        self:ClearAttack04CameraShake()
        return
    end
    local target = self:GetValidTarget()
    if not target then return end
    context.target = target
    local events = context.actionId == 3510023 and PHASE2_ATTACK04_SHAKE_EVENTS or ATTACK04_SHAKE_EVENTS
    local event = events[context.index]
    while event and elapsed >= event.time do
        if elapsed < event.finish then
            if event.lightKnockback then
                if context.actionId == 3510015 or context.actionId == 3510023 then
                    local player = context.actionId ~= 3510023 and proxy:GetActorScriptObject(EScriptType.Npc, target, 3508)
                    if context.actionId == 3510023 then
                        proxy:LaunchMissile(self._uuid, target, 351002493, event.distance == 2 and 3510161 or 3510162, 1)
                    end
                    if player and player.PlayBattleLightKnockback and player:PlayBattleLightKnockback(event.fovOnly, event.distance, event.fovBuffId, event.duration) then
                        -- 固定Boss流程预测也计入15米，不用玩家位置反推子弹出生点。
                        self:UpdatePlanetFlightPrediction()
                        self._planetKnockbackPrediction = {startedAt=proxy:GetFightTime(), duration=event.duration or 1.2, distance=event.distance or 15}
                    end
                end
            end
            if event.magicId then
                if context.actionId == 3510023 then
                    local probeId = PHASE2_ATTACK04_SHAKE_MISSILES[event.magicId]
                    if probeId then proxy:LaunchMissile(self._uuid, target, 351002493, probeId, 1) end
                else
                    proxy:ApplyMagic(self._uuid, target, event.magicId, 1, 0, 1)
                end
            end
        end
        context.index = context.index + 1
        event = events[context.index]
    end
end

---大恒星爆炸时回收本次22生成的普通/骚扰/中恒星，避免跨技能残留。
function XChar3510:ClearPhase2ExplosionMissiles()
    local list = self._phase2ExplosionMissiles
    self._phase2ExplosionMissiles = nil
    for _, uuid in ipairs(list or {}) do self._proxy:DestroyMissileByUUID(uuid) end
end

---只撤销未出生阵列；切招保留上一波UUID供下一招检查，阶段重置/传送/销毁时清空。
function XChar3510:ClearInterleavedShots(resetWaves)
    self:ClearAttack04CameraShake()
    self:ClearNuclearQteNotification()
    if self._planetWaveContext and self._planetWaveContext.activeWave then
        self._planetWaveContext.activeWave.complete = true
    end
    self._laser21AimContext = nil
    self._planetWaveContext = nil
    self._skill12EnergyContext = nil
    -- 兼容已有实例热重载，撤销旧版计时任务。
    self._interleavedGeneration = (self._interleavedGeneration or 0) + 1
    self._skill11WaveGeneration = (self._skill11WaveGeneration or 0) + 1
    for taskId in pairs(self._interleavedTimerTasks or {}) do self._proxy:RemoveTimerTask(taskId) end
    for taskId in pairs(self._skill11WaveTasks or {}) do self._proxy:RemoveTimerTask(taskId) end
    self._interleavedTimerTasks, self._skill11WaveTasks = {}, {}
    self._skill11WaveContext, self._skill11FirstMissiles = nil, nil
    if resetWaves then
        self._bodyCollisionCandidates = nil
        self:ClearPhase2ExplosionMissiles()
        self._planetLastWave = nil
        self._planetLastShape = nil
    end
end

---二阶段固定激光错峰发射；出生点按Boss及前飞流程计算，部分射线在发射瞬间瞄准玩家。
local LASER_SCHEDULES = {
    [3510021] = {
        {time=3.8, launch=351002102, missile=351010911, x=98, y=345, targetY=-6, playerTarget=true, targetForward=20, targetYShift=-14},
        {time=8.0, launch=351002101, missile=351010910, x=-98, y=375, direct=true, playerTarget=true, targetForward=22, targetYShift=-15},
    },
    [3510022] = {
        {time=3.8, launch=351002206, missile=351010913, x=118, y=338, direct=true, playerTarget=true, targetForward=30, targetYShift=23},
        {time=4.5, launch=351002202, missile=351010912, x=-108, y=305, direct=true, playerTarget=true, targetForward=12, targetYShift=-15},
    },
    [3510023] = {},
    [3510024] = {
        {time=3.8, launch=351002402, missile=351010918, x=-100, y=330, direct=true, playerTarget=true, targetForward=30, targetYShift=20},
        {time=3.8, launch=351002403, missile=351010919, x=108, y=315, targetY=-1, playerTarget=true, targetForward=15, targetYShift=-19},
    },
}

local PHASE2_TARGET_X_SCALE = 0.3
local PHASE2_TARGET_Y_SCALE = 0.5
local PHASE2_CROSS_AIM_OFFSET = 4
local PHASE2_SPREAD_AIM_MIN_OFFSET = 12
local PHASE2_LASER_AIM_OFFSET = 1
local PHASE2_LASER_VERTICAL_OFFSET = 1
local PHASE2_LASER_DIRECT_FORWARD_OFFSET = 10
local PHASE2_LASER_FORWARD_TARGET_OFFSET = 20
local PHASE2_LASER_FORWARD_TARGET_RANDOM = 0

---二阶段目标点收拢；Boss左侧出生的弹瞄向玩家右侧，右侧出生的弹反向交叉。
function XChar3510:GetPhase2FocusedTargetOffset(actionId, born, boss, yaw, targetX, targetY, spreadOuter)
    if actionId < 3510021 or actionId > 3510024 then return targetX, targetY, 0 end
    local side = (born.x - boss.x) * math.cos(yaw) - (born.z - boss.z) * math.sin(yaw)
    local cross = side < -1 and PHASE2_CROSS_AIM_OFFSET or side > 1 and -PHASE2_CROSS_AIM_OFFSET or 0
    local offsetX = targetX * PHASE2_TARGET_X_SCALE + cross * math.cos(yaw)
    if spreadOuter and math.abs(offsetX) < PHASE2_SPREAD_AIM_MIN_OFFSET then
        offsetX = (cross >= 0 and 1 or -1) * PHASE2_SPREAD_AIM_MIN_OFFSET
    end
    return offsetX,
        targetY * PHASE2_TARGET_Y_SCALE,
        -cross * math.sin(yaw)
end

---激光以玩家中心为基准，左右偏转约1米、上下约1米；目标Z在玩家前方30米并随机前后2.5米。
function XChar3510:GetPhase2LaserTargetOffset(born, boss, yaw, targetY)
    local side = (born.x - boss.x) * math.cos(yaw) - (born.z - boss.z) * math.sin(yaw)
    local cross = side < -1 and PHASE2_LASER_AIM_OFFSET or side > 1 and -PHASE2_LASER_AIM_OFFSET or 0
    local vertical = targetY >= 0 and PHASE2_LASER_VERTICAL_OFFSET or -PHASE2_LASER_VERTICAL_OFFSET
    return cross * math.cos(yaw), vertical, 0
end

function XChar3510:StartLaserSchedule(actionId, isAbort)
    self._laserScheduleContext = nil
    local events = LASER_SCHEDULES[actionId]
    if not events or isAbort or self._sequencePhase ~= 2 or not self.isMonsterAiOpen then return end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if not hasTime or castId < 0 then return end
    local index = 1
    while events[index] and events[index].time < elapsed - 0.001 do index = index + 1 end
    if events[index] then self._laserScheduleContext = {actionId=actionId, castId=castId, events=events, index=index} end
end

---二阶段激光跨技能计数；最多4道，满额时优先结束最早生成的一道。
function XChar3510:ReserveLaserSlot()
    local live={}
    for _, uuid in ipairs(self._laserLiveMissiles or {}) do
        local exists=self._proxy:MissileUUIDToTemplateId(uuid)
        if exists then live[#live+1]=uuid end
    end
    while #live >= 4 do self._proxy:DestroyMissileByUUID(table.remove(live,1)) end
    self._laserLiveMissiles=live
end

function XChar3510:UpdateLaserSchedule()
    local context = self._laserScheduleContext
    if not context then return end
    local proxy = self._proxy
    local actionId = context.actionId
    local hasAction, action = proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not self.isMonsterAiOpen or self._sequencePhase ~= 2 or not hasAction or action ~= actionId
        or not hasTime or proxy:IsNpcDead(self._uuid)
        or proxy:GetNpcSkillActionCastId(self._uuid, actionId) ~= context.castId then
        self._laserScheduleContext = nil
        return
    end
    if actionId == 3510022 and elapsed >= 8 then self._laserScheduleContext = nil; return end
    local event = context.events[context.index]
    while event and elapsed >= event.time do
        local targetUUID = self:GetValidTarget()
        if targetUUID then
            local boss = proxy:GetNpcPosition(self._uuid)
            local yaw = math.rad(proxy:GetNpcRotation(self._uuid).y)
            local predicted = self:PredictPlanetPanelForward() or 546
            local forward = math.max(120, predicted - 200) + (actionId == 3510024 and 50 or 0)
            local born = {
                x=boss.x + math.cos(yaw) * event.x + math.sin(yaw) * forward,
                y=math.max(1358.923, boss.y + event.y),
                z=boss.z - math.sin(yaw) * event.x + math.cos(yaw) * forward,
            }
            local target
            if event.horizontal then
                target = {x=born.x + math.cos(yaw)*1000, y=born.y, z=born.z - math.sin(yaw)*1000}
            elseif event.direct then
                local player = proxy:GetNpcPosition(targetUUID)
                target = {x=player.x, y=player.y, z=player.z + (event.targetForward or (PHASE2_LASER_DIRECT_FORWARD_OFFSET + (event.forwardShift or 0)))}
            else
                local player = proxy:GetNpcPosition(targetUUID)
                local offsetX, offsetY, offsetZ = self:GetPhase2LaserTargetOffset(born, boss, yaw, event.targetY)
                target = {
                    x=(event.playerTarget and player.x or 5177.5) + (event.aimX or offsetX),
                    y=(event.playerTarget and player.y or 1365) + offsetY,
                    z=player.z + (event.targetForward or (PHASE2_LASER_FORWARD_TARGET_OFFSET + (event.forwardShift or 0)))
                        + proxy:RandomFloat(-PHASE2_LASER_FORWARD_TARGET_RANDOM, PHASE2_LASER_FORWARD_TARGET_RANDOM) + offsetZ,
                }
            end
            target.y=target.y+(event.targetYShift or 0)
            if event.yawOffset or event.pitchDown then
                local dx, dy, dz = target.x-born.x, target.y-born.y, target.z-born.z
                local distance = math.sqrt(dx*dx+dy*dy+dz*dz)
                local horizontal = math.sqrt(dx*dx+dz*dz)
                if distance > 0.01 and horizontal > 0.01 then
                    local angle = math.rad(event.yawOffset or 0)
                    local rx, rz = math.cos(angle)*dx+math.sin(angle)*dz, -math.sin(angle)*dx+math.cos(angle)*dz
                    local pitch = math.atan(dy, horizontal)-math.rad(event.pitchDown or 0)
                    local scale = distance*math.cos(pitch)/horizontal
                    target={x=born.x+rx*scale, y=born.y+distance*math.sin(pitch), z=born.z+rz*scale}
                end
            end
            self:ReserveLaserSlot()
            local success, uuid=proxy:LaunchMissileFromPosToPos(self._uuid, event.launch, event.missile, born, target, 1)
            if success and uuid and uuid > 0 then
                self._laserLiveMissiles[#self._laserLiveMissiles+1]=uuid
                local dx,dy,dz=target.x-born.x,target.y-born.y,target.z-born.z
                local length=math.sqrt(dx*dx+dy*dy+dz*dz)
                if length > 0.01 then
                    self._laserBeamSegments=self._laserBeamSegments or {}
                    self._laserBeamSegments[uuid]={a=born,b={x=born.x+dx/length*600,y=born.y+dy/length*600,z=born.z+dz/length*600}}
                end
            end
        end
        context.index = context.index + 1
        event = context.events[context.index]
    end
    if not event then self._laserScheduleContext = nil end
end

---整波按数量分2至3小批，普通/骚扰混合；起点与批间隔拉开，读取各弹delay。
function XChar3510:GetPlanetWaveDuration(wave)
    local duration = 0
    for _, shot in ipairs(wave.shots) do duration = math.max(duration, shot.delay * PLANET_WAVE_DELAY_SCALE) end
    return duration
end

function XChar3510:GetPlanetShotDelay(shot)
    return shot.delay * PLANET_WAVE_DELAY_SCALE
end

---使用动作ElapsedTime调度，暂停/动作倍速/部分播放均不依赖全局Timer的发射时机。
function XChar3510:StartInterleavedShots(actionId, isAbort)
    self:ClearInterleavedShots()
    local waves = PLANET_WAVES_BY_ACTION[actionId]
    if isAbort or not waves or not self.isMonsterAiOpen then return end
    local hasTime, startTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    local template = self._proxy:GetSkillActionTemplate(actionId)
    if not hasTime or castId < 0 or not template then return end
    local endTime = math.max(0, template.BeforeTime + template.CastTime - 0.1)
    if actionId == 3510022 then endTime = 21.1 end -- 巨大恒星等待尾段的规则阵列，死亡/下一招立即停止。
    if actionId == 3510012 then endTime = template.BeforeTime + template.CastTime end -- 8.5秒尾波快速展开，留到8.6秒前的Tick余量。
    if actionId == 3510014 then endTime = template.BeforeTime + template.CastTime + template.AfterTime - 0.1 end -- 10.5秒尾波只在本招大恒星等待中有效。
    if actionId == 3510023 then endTime = math.min(endTime, 10.6) end -- 最新要求补10秒波，覆盖二阶段末招旧6秒截止。
    local waveIndex = 1
    local energyGroup = self._sequencePhase == 1 and PHASE1_ENERGY_GROUPS[actionId]
        or self._sequencePhase == 2 and PHASE2_ENERGY_GROUPS[actionId]
    local energyGroups = energyGroup and (energyGroup.at and {energyGroup} or energyGroup)
    energyGroup = energyGroups and energyGroups[1]
    if energyGroup and startTime <= energyGroup.at and endTime >= energyGroup.at then
        self._skill12EnergyContext = { actionId = actionId, castId = castId, lastSpawnTime = endTime, group = energyGroup, groups = energyGroups, groupIndex = 1, startTime = startTime, startedNpcTime = self._proxy:GetNpcTime(self._uuid) }
    end
    while waves[waveIndex] and waves[waveIndex].at + self:GetPlanetWaveDuration(waves[waveIndex]) < startTime do waveIndex = waveIndex + 1 end
    if not waves[waveIndex] then return end
    self._planetWaveContext = {
        actionId = actionId, castId = castId, startTime = startTime,
        lastSpawnTime = endTime, waves = waves, waveIndex = waveIndex,
        startedNpcTime = self._proxy:GetNpcTime(self._uuid),
    }
    if actionId == 3510022 then self._planetWaveContext.lastSpawnTime = math.min(endTime, 8) end
    if actionId == 3510013 then self._planetWaveContext.lastSpawnTime = math.min(endTime, startTime + 6) end -- 普通/骚扰仍6秒内；中恒星单独允许8秒。
end

---连续前飞推测：爆炸时不重置位置，专用吹飞计入同一条连续轨迹。
---Boss侧只按阶段时钟/技能剩余时间推测前向位置，不用玩家坐标决定出生点。
function XChar3510:UpdatePlanetFlightPrediction()
    local config = PLANET_FLIGHT[self._sequencePhase]
    if not config then return end
    local now = self._proxy:GetFightTime()
    local state = self._planetFlightPrediction
    if not state or state.phase ~= self._sequencePhase then
        state = {phase=self._sequencePhase, gap=config.startGap, at=self._planetFlightStartedAt or now, speed=config.startSpeed, positiveAt=now}
        self._planetFlightPrediction = state
    end
    local dt = math.max(0, now - state.at)
    local forwardTime = dt
    local knock = self._planetKnockbackPrediction
    if knock and knock.duration > 0 then
        local a = math.max(0, math.min(knock.duration, state.at - knock.startedAt))
        local z = math.max(0, math.min(knock.duration, now - knock.startedAt))
        if z > a then
            forwardTime = forwardTime - (z-a)
            local initial = 2 * (knock.distance or PLANET_PREDICTION_KNOCKBACK_DISTANCE) / knock.duration
            state.gap = state.gap + initial * (z-a) - initial * (z*z-a*a) / (2*knock.duration)
        end
    end
    state.gap = state.gap - state.speed * math.max(0, forwardTime)
    state.at = now
    if knock and now < knock.startedAt + knock.duration then state.positiveAt=now; return end
    if now < (state.nextSpeedAt or 0) then return end
    state.nextSpeedAt = now + PLANET_PREDICTION_REFRESH
    local elapsed = math.max(0, now - (self._planetFlightStartedAt or now))
    local desired = config.startSpeed + (config.cruise-config.startSpeed)*math.min(1,elapsed/config.ramp)
    if self._planetExplosionAt then
        local _, _, remaining = self:GetForwardFlightPlan()
        if remaining and remaining > 0 then
            desired = math.max(desired, math.min(PLANET_PREDICTION_MAX_SPEED, math.max(0,state.gap-PLANET_PREDICTION_NEAR_GAP-(config.finishTolerance or 0))/remaining))
        end
        local increase = config.acceleration*math.max(0, now-state.positiveAt)
        state.speed = math.max(state.speed,math.min(desired,state.speed+increase))
    else
        state.speed = math.max(state.speed,desired)
    end
    state.positiveAt=now
end

function XChar3510:PredictPlanetPanelForward()
    self:UpdatePlanetFlightPrediction()
    return self._planetFlightPrediction and self._planetFlightPrediction.gap or nil
end

---上一波至少半数已击破/已掠过/进入玩家前方15米，才允许展开下一波（包括下一技能）。
function XChar3510:IsPlanetPreviousWaveReady()
    local wave = self._planetLastWave
    if not wave or #wave.missiles == 0 then return true end
    -- 尚未展开完的同一波不允许下一波抢先覆盖记录。
    if not wave.complete then return false end
    local target = self:GetValidTarget()
    if not target then return false end
    local player = self._proxy:GetNpcPosition(target)
    local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
    local sine, cosine = math.sin(yaw), math.cos(yaw)
    local ready = 0
    for _, uuid in ipairs(wave.missiles) do
        local exists, position = self._proxy:TryGetMissilePositionByUUID(uuid)
        if not exists or (position.x - player.x) * sine + (position.z - player.z) * cosine >= -15 then
            ready = ready + 1
        end
    end
    return ready >= math.ceil(#wave.missiles * 0.5)
end

---3510011首波两颗普通弹：按出生时的玩家位置及自动前飞速度求交点。
---只改变出生朝向，发射后不追踪；3秒悬停后16.8起速、7加速、58.8限速。
function XChar3510:GetIdlePlayerPlanetAim(player, born, yaw, missileId, targetUUID)
    local script=targetUUID and self._proxy:GetActorScriptObject(EScriptType.Npc,targetUUID,3508)
    local speed=script and script._forwardFlightSpeed or (self._planetFlightPrediction and self._planetFlightPrediction.speed) or PLANET_FLIGHT[self._sequencePhase or 1].startSpeed
    speed=math.max(0,speed)
    local vx,vz=-math.sin(yaw)*speed,-math.cos(yaw)*speed
    local hover,v0,acc,maxSpeed=3,16.8,7,58.8
    if missileId==351099922 then hover,v0,acc,maxSpeed=.4,29.4,18.522,82.32 end
    local ramp=(maxSpeed-v0)/acc
    local function travelled(time)
        local moving=math.max(0,time-hover);local accelerating=math.min(moving,ramp)
        return v0*accelerating+.5*acc*accelerating*accelerating+maxSpeed*math.max(0,moving-ramp)
    end
    local low,high=hover,20
    for _=1,24 do
        local time=(low+high)*.5;local dx,dy,dz=player.x+vx*time-born.x,player.y-born.y,player.z+vz*time-born.z
        if travelled(time)<math.sqrt(dx*dx+dy*dy+dz*dz) then low=time else high=time end
    end
    local time=(low+high)*.5
    return {x=player.x+vx*time,y=player.y,z=player.z+vz*time}
end

---候选骚扰弹整段飞行路径与现存激光保持余量；失败时换位置，不改变数量。
function XChar3510:IsPlanetPathClearOfLasers(born, destination, clearance)
    for uuid, beam in pairs(self._laserBeamSegments or {}) do
        local exists=self._proxy:MissileUUIDToTemplateId(uuid)
        if exists then
            local ux,uy,uz=destination.x-born.x,destination.y-born.y,destination.z-born.z
            local vx,vy,vz=beam.b.x-beam.a.x,beam.b.y-beam.a.y,beam.b.z-beam.a.z
            local wx,wy,wz=born.x-beam.a.x,born.y-beam.a.y,born.z-beam.a.z
            local a=ux*ux+uy*uy+uz*uz;local b=ux*vx+uy*vy+uz*vz;local c=vx*vx+vy*vy+vz*vz
            local d=ux*wx+uy*wy+uz*wz;local e=vx*wx+vy*wy+vz*wz
            local denom=a*c-b*b;local s=denom>0.0001 and math.max(0,math.min(1,(b*e-c*d)/denom)) or 0
            local t=(b*s+e)/c
            if t < 0 then t=0;s=math.max(0,math.min(1,-d/a))
            elseif t > 1 then t=1;s=math.max(0,math.min(1,(b-d)/a)) end
            local dx,dy,dz=wx+s*ux-t*vx,wy+s*uy-t*vy,wz+s*uz-t*vz
            if dx*dx+dy*dy+dz*dz < clearance*clearance then return false end
        else self._laserBeamSegments[uuid]=nil end
    end
    return true
end

function XChar3510:LaunchPlanetStar(context, shot, index)
    local target = self:GetValidTarget()
    if not target then return end
    local boss = self._proxy:GetNpcPosition(self._uuid)
    local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
    local sine, cosine = math.sin(yaw), math.cos(yaw)
    local forward = shot.z
    local predicted = self:PredictPlanetPanelForward()
    if shot.gap and predicted then forward = math.max(120, predicted - shot.gap) end
    if predicted then
        -- 以原布局为起点向预计面板前移30%；只取Boss和流程时钟，不读取玩家位置。
        forward = forward + math.max(0, predicted - forward) * PLANET_FORWARD_SHIFT_RATIO
    end
    if context.actionId == 3510024 then forward = forward + 50 end
    local height = context.useShotHeight and shot.y or (index <= 6 and PLANET_SHAPES[context.shape][index] or shot.y)
    height = height + (context.heightOffset or 0)
    local lateral = shot.x
    if context.actionId == 3510022 then lateral = lateral * PHASE2_ATTACK22_MAX_SIDE / PHASE2_ATTACK22_SOURCE_MAX_SIDE end
    -- 子弹出生偏移始终以发射者本地前向为基准；shot.x/z 在Boss朝向平面内旋转到世界坐标。
    local born = {
        x = boss.x + cosine * lateral + sine * forward,
        y = math.max(1358.923, boss.y + height),
        z = boss.z - sine * shot.x + cosine * forward,
    }
    -- 当前玩家位置仅决定射线方向；分散目标点、延伸1000米，经过玩家后继续直飞。
    local player = self._proxy:GetNpcPosition(target)
    local spreadOuter = context.actionId >= 3510021 and context.actionId <= 3510024 and context.actionId ~= 3510024 and index > 2
    local targetOffsetX, targetOffsetY, targetOffsetZ = self:GetPhase2FocusedTargetOffset(context.actionId, born, boss, yaw, shot.targetX, shot.targetY, spreadOuter)
    local aim = (shot.idlePlayerLead or shot.aimedAttack) and self:GetIdlePlayerPlanetAim(player,born,yaw,shot.missile,target) or player
    if shot.aimedAttack then targetOffsetX,targetOffsetY,targetOffsetZ=0,0,0 end
    if context.actionId==3510024 and not shot.aimedAttack then
        -- 除首两发外，星球弹都瞄准玩家基准点的单一轴向偏移6/8/10米。
        local amount = 6 + (index % 3) * 2
        if index % 2 == 1 then
            local sign = (shot.targetX or 0) ~= 0 and ((shot.targetX > 0) and 1 or -1) or ((index % 4 == 1) and 1 or -1)
            targetOffsetX, targetOffsetY, targetOffsetZ = sign * amount, 0, 0
        else
            local sign = (shot.targetY or 0) ~= 0 and ((shot.targetY > 0) and 1 or -1) or ((index % 4 == 0) and 1 or -1)
            targetOffsetX, targetOffsetY, targetOffsetZ = 0, sign * amount, 0
        end
    end
    local dx, dy, dz = aim.x + targetOffsetX - born.x, aim.y + targetOffsetY - born.y, aim.z + targetOffsetZ - born.z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.01 then return end
    local scale = (length + 1000) / length
    local destination = { x = born.x + dx * scale, y = born.y + dy * scale, z = born.z + dz * scale }
    if context.activeWave and context.activeWave.laserClearance then
        local clearance=context.activeWave.laserClearance
        for attempt=1,16 do
            if self:IsPlanetPathClearOfLasers(born,destination,clearance) then break end
            local side=(index%2==0) and 1 or -1
            born.x=born.x+side*8
            born.y=born.y+4
            local aim=shot.aimedAttack and self:GetIdlePlayerPlanetAim(player,born,yaw,shot.missile,target) or (context.actionId==3510024 and {x=player.x+side*10,y=player.y+6,z=player.z} or {x=player.x+side*(14+attempt*4),y=player.y+8+attempt*3,z=player.z})
            local dx,dy,dz=aim.x-born.x,aim.y-born.y,aim.z-born.z;local length=math.sqrt(dx*dx+dy*dy+dz*dz)
            local scale=(length+1000)/length
            destination={x=born.x+dx*scale,y=born.y+dy*scale,z=born.z+dz*scale}
        end
        if not self:IsPlanetPathClearOfLasers(born,destination,clearance) then return end
    end
    local missileId = shot.missile
    if missileId == 0 then missileId = PLANET_SCALE_MISSILE_IDS[self._proxy:Random(1, #PLANET_SCALE_MISSILE_IDS)] end
    local success, uuid = self._proxy:LaunchMissileFromPosToPos(self._uuid, shot.launch, missileId, born, destination, 1)
    if success and uuid and uuid > 0 then
        if context.actionId == 3510022 then
            self._phase2ExplosionMissiles = self._phase2ExplosionMissiles or {}
            self._phase2ExplosionMissiles[#self._phase2ExplosionMissiles + 1] = uuid
        end
        local wave = context.activeWave
        wave.missiles[#wave.missiles + 1] = uuid
        local hover = PHASE1_AURA_IDS[missileId] and 0.84 or (missileId == 351099921 and 0.175 or missileId == 351099922 and 0.4 or missileId == 351099920 and 0.5 or (missileId >= 351099911 and missileId <= 351099914) and 0.3 or 3)
        wave.hoverFinishedAt = math.max(wave.hoverFinishedAt or 0, self._proxy:GetFightTime() + hover)
    end
end

---中恒星与普通波次独立调度；出生/悬停世界高度不低于1358.923，退出或打断取消。
function XChar3510:UpdateSkill12EnergyPair()
    local context = self._skill12EnergyContext
    if not context then return end
    if not context.group then self._skill12EnergyContext = nil; return end -- 兼容热重载中的旧双球上下文。
    local proxy = self._proxy
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local wait = self._missileSequenceWait
    local waitingForGiant = (context.actionId == 3510014 or context.actionId == 3510022) and wait and wait.actionId == context.actionId and wait.count > 0
    if waitingForGiant and context.startedNpcTime then
        elapsed = (context.startTime or 0) + proxy:GetNpcTime(self._uuid) - context.startedNpcTime
        hasTime = true
    end
    if not self.isMonsterAiOpen or not proxy:CheckNpc(self._uuid) or proxy:IsNpcDead(self._uuid)
        or (not waitingForGiant and (not hasAction or actionId ~= context.actionId)) or not hasTime
        or proxy:GetNpcSkillActionCastId(self._uuid, context.actionId) ~= context.castId
        or (not waitingForGiant and proxy:CheckNpcCurActionIsDone(self._uuid)) or elapsed > context.lastSpawnTime then
        self._skill12EnergyContext = nil
        return
    end
    if elapsed < context.group.at then return end

    local group = context.group
    if context.groups then
        context.groupIndex = context.groupIndex or 1
        context.groupIndex = context.groupIndex + 1
        context.group = context.groups[context.groupIndex]
        self._skill12EnergyContext = context.group and context or nil
    else
        self._skill12EnergyContext = nil
    end
    local target = self:GetValidTarget()
    if not target then return end
    local boss = proxy:GetNpcPosition(self._uuid)
    local player = proxy:GetNpcPosition(target)
    local yaw = math.rad(proxy:GetNpcRotation(self._uuid).y)
    local sine, cosine = math.sin(yaw), math.cos(yaw)
    local forward = group.forward or ((self:PredictPlanetPanelForward() or 484.6) - (group.gap or 80))
    for _, shot in ipairs(group.shots) do
        local born = {x=boss.x+cosine*shot.x+sine*forward, y=math.max(1358.923, boss.y+shot.y), z=boss.z-sine*shot.x+cosine*forward}
        local destination
        if shot.forwardAttack then
            -- 这发中恒星沿发射者自身朝向直飞，不通过玩家坐标反算弹道。
            destination = {x=born.x+sine*1000, y=born.y, z=born.z+cosine*1000}
        else
            local targetOffsetX, targetOffsetY, targetOffsetZ = self:GetPhase2FocusedTargetOffset(context.actionId, born, boss, yaw, shot.targetX, shot.targetY)
            if shot.directOffset then targetOffsetX,targetOffsetY,targetOffsetZ=shot.targetX,shot.targetY,0 end
            destination = {x=player.x+targetOffsetX, y=player.y+targetOffsetY, z=player.z+targetOffsetZ}
        end
        if shot.passThrough then
            -- 仅3510015中央中恒星：目标延伸到玩家后方，避开有限终点的吸附/停止分支。
            local dx, dy, dz = destination.x-born.x, destination.y-born.y, destination.z-born.z
            local length=math.sqrt(dx*dx+dy*dy+dz*dz)
            if length > 0.01 then
                local scale=(length+1000)/length
                destination={x=born.x+dx*scale, y=born.y+dy*scale, z=born.z+dz*scale}
            end
        end
        local success, uuid
        if shot.npcTarget then success,uuid=proxy:LaunchMissile(self._uuid,target,shot.launch,shot.missile,1)
        else success,uuid=proxy:LaunchMissileFromPosToPos(self._uuid,shot.launch,shot.missile,born,destination,1) end
        if shot.useShotBorn and success and uuid and uuid > 0 then
            local fight = CS.StatusSyncFight.XFightClient.FightInstance
            local missile = fight and fight.CurrentLevel:GetActor(uuid)
            if missile and missile.BornData then
                -- 更新本次实例的出生参考，避免悬停绑定回到发射器旧位置；不改全局发射配置。
                missile.BornData.Position = CS.UnityEngine.Vector3(born.x,born.y,born.z)
                proxy:SetMissilePosition(uuid,born)
            end
        end
        if context.actionId == 3510022 and success and uuid and uuid > 0 then
            self._phase2ExplosionMissiles = self._phase2ExplosionMissiles or {}
            self._phase2ExplosionMissiles[#self._phase2ExplosionMissiles + 1] = uuid
        end
    end
end

function XChar3510:UpdatePlanetWaves()
    self:UpdateSkill12EnergyPair()
    local context = self._planetWaveContext
    if not context then return end
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    local wait = self._missileSequenceWait
    if (context.actionId == 3510014 or context.actionId == 3510022) and wait and wait.actionId == context.actionId and wait.hasMissile and wait.count <= 0 then
        self._planetWaveContext = nil
        return
    end
    local waitingForGiant = (context.actionId == 3510014 or context.actionId == 3510022) and wait and wait.actionId == context.actionId
        and wait.count > 0 and not self._flightAfterExplosion
    if waitingForGiant and context.startedNpcTime then
        elapsed = context.startTime + self._proxy:GetNpcTime(self._uuid) - context.startedNpcTime
        hasTime = true
    end
    if not self.isMonsterAiOpen or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or (not waitingForGiant and (not hasAction or actionId ~= context.actionId or self._proxy:CheckNpcCurActionIsDone(self._uuid)))
        or not hasTime or self._proxy:GetNpcSkillActionCastId(self._uuid, context.actionId) ~= context.castId
        or elapsed > context.lastSpawnTime then
        if context.activeWave then context.activeWave.complete = true end
        self._planetWaveContext = nil
        return
    end
    -- 热重载中的旧波次没有排序队列，结束这一波剩余生成，保留已有子弹的下一波门槛。
    if context.activeWave and not context.shotOrder then
        context.activeWave.complete = true
        self._planetWaveContext = nil
        return
    end
    if context.actionId == 3510022 and elapsed >= 8 then self._planetWaveContext = nil; return end
    local plan = context.waves[context.waveIndex]
    if not plan then self._planetWaveContext = nil; return end
    if not context.activeWave then
        if elapsed < plan.at then return end
        -- 必须留足展开时间；时间不够直接略过，绝不延长动作或越过本动作的生成截止。
        if elapsed + self:GetPlanetWaveDuration(plan) > context.lastSpawnTime then self._planetWaveContext = nil; return end
        local previousReady = self:IsPlanetPreviousWaveReady()
        if not previousReady and not plan.allowOverlap then return end
        context.heightOffset = 0
        if not previousReady and plan.overlapHeight and self._planetLastWave
            and self._proxy:GetFightTime() < (self._planetLastWave.hoverFinishedAt or math.huge) then
            context.heightOffset = plan.overlapHeight
        end
        context.useShotHeight = plan.useShotHeight
        local shape = plan.shape
        if not plan.fixedShape and shape == self._planetLastShape then
            for _, candidate in ipairs(PLANET_SHAPE_ORDER) do
                if candidate ~= shape then shape = candidate; break end
            end
        end
        context.shape = shape
        self._planetLastShape = shape
        context.activeWave = { missiles = {}, complete = false, laserClearance = plan.laserClearance }
        self._planetLastWave = context.activeWave
        context.waveStartedAt = elapsed
        context.shotIndex = 1
        context.shotOrder = {}
        for index in ipairs(plan.shots) do context.shotOrder[#context.shotOrder + 1] = index end
        table.sort(context.shotOrder, function(a, b)
            local delayA, delayB = self:GetPlanetShotDelay(plan.shots[a]), self:GetPlanetShotDelay(plan.shots[b])
            if delayA == delayB then return a < b end
            return delayA < delayB
        end)
        -- 排队只改变出生顺序，仍用原点索引取高度/子弹，避免左右分段打乱阵列角色。
        while context.shotOrder[context.shotIndex]
            and plan.at + self:GetPlanetShotDelay(plan.shots[context.shotOrder[context.shotIndex]]) < context.startTime do
            context.shotIndex = context.shotIndex + 1
        end
    end
    while context.shotOrder[context.shotIndex] do
        local index = context.shotOrder[context.shotIndex]
        local shot = plan.shots[index]
        if elapsed < context.waveStartedAt + self:GetPlanetShotDelay(shot) then return end
        self:LaunchPlanetStar(context, shot, index)
        context.shotIndex = context.shotIndex + 1
    end
    context.activeWave.complete = true
    context.activeWave = nil
    context.waveIndex = context.waveIndex + 1
end


---Boss只请求台词，由3508本地队列统一播；玩家首帧未就绪时保留请求重试。
function XChar3510:RequestAirCombatDialogue(row, phase)
    if self._sequencePhase ~= phase then return end
    self._airCombatPendingDialogue = self._airCombatPendingDialogue or {}
    for _, request in ipairs(self._airCombatPendingDialogue) do
        if request.row == row then return end
    end
    self._airCombatPendingDialogue[#self._airCombatPendingDialogue + 1] = { row = row, phase = phase }
    self:FlushAirCombatDialogueRequests()
end

function XChar3510:FlushAirCombatDialogueRequests()
    if self._airCombatDialogueAiStartPhase ~= self._sequencePhase then return end
    local pending = self._airCombatPendingDialogue or {}
    local playerUUID = self:GetMarkedPlayerTarget()
    if not playerUUID then return end
    local playerScript = self._proxy:GetActorScriptObject(EScriptType.Npc, playerUUID, 3508)
    if not playerScript or not playerScript.QueueAirCombatDialogueRows then return end
    if not self._airCombatDialogueAiStartDelivered then
        if not playerScript.OnAirCombatAiStarted or not playerScript:OnAirCombatAiStarted(self._sequencePhase) then return end
        self._airCombatDialogueAiStartDelivered = true
    end
    for i = #pending, 1, -1 do
        if pending[i].phase ~= self._sequencePhase then table.remove(pending, i) end
    end
    while #pending > 0 do
        local request = pending[1]
        if not playerScript:QueueAirCombatDialogueRows({ request.row }, request.phase) then return end
        table.remove(pending, 1)
    end
end

---目标是否带玩家标识 Buff（3508001/3508002 任一）。
---@param targetUUID number
---@return boolean
function XChar3510:HasPlayerBuff(targetUUID)
    if not targetUUID or targetUUID == 0 then
        return false
    end
    for _, buffId in ipairs(PlayerBuffIds) do
        if self._proxy:TryQueryBuffLevel(targetUUID, buffId) then
            return true
        end
    end
    return false
end

---仅由Tick查找玩家：未找到时持续尝试，首次找到后固定缓存，不再重新查找。
function XChar3510:UpdateMarkedPlayerTarget()
    if self._playerTargetUUID then return end
    local fightTime = self._proxy:GetFightTime()
    if self._nextPlayerTargetSearchTime and fightTime < self._nextPlayerTargetSearchTime then
        return
    end
    self._nextPlayerTargetSearchTime = fightTime + PLAYER_TARGET_SEARCH_INTERVAL
    self._playerTargetUUID = self:FindEnemyTarget()
end

---只读取已缓存的玩家；失效时停止使用，不触发重新查找或替换UUID。
---@return number|nil targetUUID
function XChar3510:GetMarkedPlayerTarget()
    if self:IsEnemyTargetValid(self._playerTargetUUID) then
        return self._playerTargetUUID
    end
    return nil
end

---@return number|nil targetUUID
function XChar3510:GetValidTarget()
    return self:GetMarkedPlayerTarget()
end

---从阵营 1 的敌人中选择 UUID 最小的有效目标，避免遍历顺序影响目标选择。
---@return number|nil targetUUID
function XChar3510:FindEnemyTarget()
    local selectedTargetUUID = nil
    local npcUUIDList = self._proxy:GetNpcList()
    for _, npcUUID in pairs(npcUUIDList) do
        if self:IsEnemyTargetValid(npcUUID)
            and (not selectedTargetUUID or npcUUID < selectedTargetUUID) then
            selectedTargetUUID = npcUUID
        end
    end
    return selectedTargetUUID
end

---@param targetUUID number|nil
---@return boolean
function XChar3510:IsEnemyTargetValid(targetUUID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid or not self._proxy:CheckNpc(targetUUID) then
        return false
    end
    if self._proxy:GetNpcCamp(targetUUID) ~= EnemyCamp then
        return false
    end
    if not self:HasPlayerBuff(targetUUID) then
        return false
    end
    if self._proxy:CheckNpcAction(targetUUID, ENpcAction.Death)
        or self._proxy:CheckNpcAction(targetUUID, ENpcAction.Dying) then
        return false
    end
    return true
end

---@param targetUUID number
function XChar3510:TryCastNextSkill(targetUUID)
    local sequence = PhaseSkillSequences[self._sequencePhase]
    local skillConfig = sequence and sequence[self._skillIndex]
    if not skillConfig then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    local readyTime = self._skillReadyTimeById[skillConfig.skillActionId]
    if readyTime == nil then
        -- 技能轴热重载可能保留旧实例的冷却表；仅补当前缺失项，不重置已有冷却。
        readyTime = fightTime + skillConfig.initialCooldown
        self._skillReadyTimeById[skillConfig.skillActionId] = readyTime
        XLog.Error("[3510] 技能冷却记录缺失，已补初始化：npcUUID=" .. tostring(self._uuid) .. ", phase=" .. tostring(self._sequencePhase) .. ", skillActionId=" .. tostring(skillConfig.skillActionId))
    end
    if fightTime < readyTime then
        self._nextCastTime = nil
        return
    end
    if not self:CheckSkillCastCondition(skillConfig.skillActionId) then
        self._nextCastTime = nil
        return
    end
    if not self._nextCastTime then
        if self._skipNextSkillInterval then
            self._nextCastTime = fightTime
        else
            self._nextCastTime = fightTime + skillConfig.interval
            return
        end
    end
    if fightTime < self._nextCastTime then
        return
    end

    self:BeginMissileSequenceWait(skillConfig)
    if self._proxy:CastActionToTargetEx(self._uuid, skillConfig.skillActionId, targetUUID, skillConfig.startTime or 0, 0) then
        if self._missileSequenceWait then
            self._missileSequenceWait.castId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillConfig.skillActionId)
        end
        self:OnSkillCastSuccess(skillConfig, fightTime)
    elseif skillConfig.waitMissileId then
        self._missileSequenceWait = nil
    end
end

---技能成功释放后处理 CD、下一次释放等待和顺序推进。
---@param skillConfig table
---@param fightTime number
function XChar3510:OnSkillCastSuccess(skillConfig, fightTime)
    self._flightCurrentActionId = skillConfig.skillActionId
    if skillConfig.waitMissileId and not self._flightExpectedExplosionAt then
        local spawnDelay = skillConfig.waitMissileId == 3510107 and 1.25 or 1.2
        self._flightExpectedExplosionAt = fightTime + spawnDelay + 20
    end
    self._skipNextSkillInterval = false
    self._skillReadyTimeById[skillConfig.skillActionId] = fightTime + skillConfig.cooldown
    self._nextCastTime = nil
    local sequence = PhaseSkillSequences[self._sequencePhase]
    if self._skillIndex >= #sequence then
        -- 最后一招释放成功：进入阶段收尾，不再循环释放技能
        self._sequenceFinished = true
        self._sequenceEndFired = false
        local template = self._proxy:GetSkillActionTemplate(skillConfig.skillActionId)
        local fullDuration = template and math.max(0, template.BeforeTime + template.CastTime + template.AfterTime - (skillConfig.startTime or 0)) or 0
        self._sequenceEndTime = fightTime + (self._sequencePhase == 2 and (fullDuration + 1.5) or math.max(self:GetPhaseSequenceEndInterval(), fullDuration))
        return
    end
    self._skillIndex = self._skillIndex + 1
end

---读取当前导出动作的实际施放区间，部分释放扣掉起点；后摇不计入当前轴。
function XChar3510:GetForwardFlightActionEndTime(actionId)
    local cache = self._flightActionEndById
    if not cache then cache = {}; self._flightActionEndById = cache end
    if cache[actionId] == nil then
        local template = self._proxy:GetSkillActionTemplate(actionId)
        cache[actionId] = template and template.BeforeTime + template.CastTime or 0
    end
    return cache[actionId]
end

function XChar3510:GetForwardFlightActionDuration(config)
    return math.max(0, self:GetForwardFlightActionEndTime(config.skillActionId) - (config.startTime or 0))
end

---返回当前阶段、是否已经爆炸及整场剩余时间；用于连续前飞，不再含传送等待。
function XChar3510:GetForwardFlightPlan()
    if not self._aiStarted or not self.isMonsterAiOpen or self._sequenceEndFired
        or self.skillCastType ~= XChar3510.SkillCastType.Sequence then return self._sequencePhase, self._flightAfterExplosion, nil end
    local sequence = PhaseSkillSequences[self._sequencePhase]
    if not sequence then return nil end
    local now = self._proxy:GetFightTime()
    local remaining = 0
    local currentId = self._flightCurrentActionId
    if currentId and (self._sequenceFinished or not self._proxy:CheckNpcCurActionIsDone(self._uuid)) then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
        if hasAction and actionId == currentId and hasTime then
            local actionEnd = self:GetForwardFlightActionEndTime(currentId)
            if self._sequenceFinished then
                local template = self._proxy:GetSkillActionTemplate(currentId)
                actionEnd = actionEnd + (template and template.AfterTime or 0)
            end
            remaining = math.max(0, actionEnd - elapsed)
        end
    end
    local wait = self._missileSequenceWait
    if wait then
        if wait.count > 0 then remaining = math.max(remaining, math.max(0, (self._flightExpectedExplosionAt or now) - now) + wait.interval)
        elseif wait.lastDeathTime then remaining = math.max(remaining, wait.lastDeathTime + wait.interval - now) end
    end
    if self._sequenceFinished then
        remaining = math.max(remaining, (self._sequenceEndTime or now) - now)
        return self._sequencePhase, self._flightAfterExplosion, math.max(remaining, 0.15)
    end
    for i = self._skillIndex or 1, #sequence do
        local config = sequence[i]
        if i == self._skillIndex then
            remaining = math.max(remaining, (self._skillReadyTimeById[config.skillActionId] or now) - now)
        end
        local interval = config.interval
        if i == self._skillIndex then
            if self._nextCastTime then
                remaining = math.max(remaining, self._nextCastTime - now)
                interval = 0
            elseif self._skipNextSkillInterval then interval = 0 end
        end
        remaining = remaining + interval
        if not self._flightAfterExplosion and config.waitMissileId then
            local spawnDelay = config.waitMissileId == 3510107 and 1.25 or 1.2
            remaining = remaining + math.max(self:GetForwardFlightActionDuration(config), spawnDelay + GIANT_LIFETIME_SECONDS)
        else
            remaining = remaining + self:GetForwardFlightActionDuration(config)
        end
        if i == #sequence then
            local template = self._proxy:GetSkillActionTemplate(config.skillActionId)
            remaining = remaining + (template and template.AfterTime or 0)
        end
    end
    return self._sequencePhase, self._flightAfterExplosion, math.max(remaining, 0.15)
end

---到定时点后，先强制打断当前行为，再无条件对目标释放配置的动作。
---@param targetUUID number
function XChar3510:TryCastTimedForceSkill(targetUUID)
    if TimedForceSkill.skillActionId <= 0 then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    if fightTime < self._timedForceNextCastTime then
        return
    end

    self._proxy:AbortAction(self._uuid, true)
    if self._proxy:CastSkillActionToNpcNotCheck(
        self._uuid, TimedForceSkill.skillActionId, targetUUID, 0, 0) then
        self:OnTimedForceSkillCastSuccess(fightTime)
    end
end

---定时强制技能释放成功后，记录下一次释放时间。
---@param fightTime number
function XChar3510:OnTimedForceSkillCastSuccess(fightTime)
    self._timedForceNextCastTime = fightTime + TimedForceSkill.interval
end

---参考 XRelinkMonsterBase 的技能条件，只保留当前序列 AI 需要的动作与状态检查。
---@param skillActionId number
---@return boolean
function XChar3510:CheckSkillCastCondition(skillActionId)
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return false
    end
    if not self._proxy:CheckCanCastSkill(self._uuid) then
        return false
    end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying)
        or self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Born, -1) then
        return false
    end
    return self._proxy:CheckNpcActionCondition(self._uuid, skillActionId)
end

function XChar3510:Terminate()
    self._bodyCollisionCandidates = nil
    self:ClearInterleavedShots(true)
    self._interleavedShots = false
    self:ClearPhaseBgm()
    self._haveCharInitialized = false
    self._pendingPhaseBuffId = false
    self:ClearMissileSequenceWait()
    self:ClearGiantExplosionNotifications()
    self._playerTargetUUID = nil
    self._nextPlayerTargetSearchTime = nil
    self._airCombatPendingDialogue = {}
    Base.Terminate(self)
end

return XChar3510
