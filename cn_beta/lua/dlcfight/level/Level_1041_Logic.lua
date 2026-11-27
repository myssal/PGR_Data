--- 躲猫猫
local XLevelScript1041 = XDlcScriptManager.RegLevelLogicScript(1041, "XLevelLogicScript1041")
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local Timer = require("Level/Common/XTaskScheduler")

-- 配置区：公共规则 → 道具箱 → 移动参数 → 效果资源 → 地图与技能 → 技能统计。
-- 地图配置只读；每局的计时、人数、得分和统计字典由关卡实例单独维护。
local RULES = {
    PrepareSeconds = 9999, -- 准备阶段时长，保留当前版本数值。
    BasicSeconds = 90, -- 对战阶段时长。
    FinalSeconds = 90, -- 最终阶段时长。
    BasicSurvivalPerSecond = 55, -- 对战阶段每秒生存分。
    FinalSurvivalPerSecond = 70, -- 最终阶段每秒生存分。
    CatCatchScores = { 3500, 3500, 3500, 3500, 3500, 3500, 3500 }, -- 按抓捕次序取分。
    MouseFinishScore = 2000,
    CatFinishScore = 2000,
    SettleDelaySeconds = 2, -- 统一结算表演延迟。
}

local ITEM_BOX = {
    FirstSpawnSeconds = 20, -- 从关卡开始计时，首次生成道具箱。
    TakingSeconds = 1, -- 拾取读条时长。
    RespawnSeconds = 20, -- 拾取后重生等待。
    UnloadDelaySeconds = 0.01, -- 拾取后再次卸载，保留原有时序。
    -- 旧子弹道具箱路径仍由 Update 读取，与场景物件道具箱分开配置。
    LegacyMissileId = 50430133,
    LegacyTipsMissileId = 50430124,
    LegacyRespawnSeconds = 25,
    LegacyTakingSeconds = 1.5,
    LegacyRecordLife = 4,
    LegacyTakingDistance = 1,
}

-- 按列表顺序设置，避免改变代理接口的调用顺序。
local MOVEMENT = {
    { Name = "JumpGravity", Value = -35 }, -- 跳跃重力。
    { Name = "FreeFallGravity", Value = -35 }, -- 自由落体重力。
    { Name = "JumpSpeed", Value = 10.5 }, -- 跳跃速度。
    { Name = "IdleJumpSpeed", Value = 1.8 }, -- 站立跳跃的向前速度。
    { Name = "MoveJumpSpeed", Value = 3.3 }, -- 移动跳跃的向前速度。
}

local EFFECTS = {
    Caught = 1900008, -- 被捕通知。
    CatEntry = 1900001, -- 猫行为入口。
    MouseEntry = 1900004, -- 鼠行为入口。
    FinalCatEnhancement = 1900025, -- 最终阶段强化。
    ItemBoxCharge = 1900159, -- 旧子弹道具箱充能效果。
    RefreshUi = 200023,
    CatUi = 200035,
    MouseUi = 200036,
    CatCampTip = 200042,
    MouseCampTip = 200043,
    FinishSound = 200045,
    FinishUi = 200046,
    CatWhiskers = 200031,
    MouseWhiskers = 200032,
    CatHat = 200033,
    MouseHat = 200034,
}

-- SpawnPointRange 是闭区间；出生点、场景物件、障碍的 ID 分属不同接口。
-- CatCounts：玩家人数 → 猫数量，未配置的人数沿用单猫规则；实际阵营仍读取局外分配结果。
-- DeathZone 为掉落回传触发器，MapBuff 为地图标记；Doors / Obstacles 在开战时关闭。
-- IgnoreObstacleRange 为角色忽略碰撞的障碍闭区间；ItemBoxes 为场景道具箱物件 ID。
-- HideGroups.Count 是随机抽取次数，保留原有可重复抽取的行为。
-- Skills：技能 ID、冷却秒数、次数上限、单次充能次数；传送帽二段沿用行为树配置。
-- FinalSkillCds 单独保留原调用顺序；地图排列顺序也是最终阶段标记 Buff 的检查顺序。
local MAP_CONFIGS = {
    { -- 小岛
        LevelId = 1041,
        SpawnPointRange = { 1, 9 }, CatSpawnStart = 1, MouseSpawnStart = 4,
        CatCounts = { [3] = 1, [4] = 1, [5] = 2, [6] = 2, [7] = 2, [8] = 3, [9] = 3 },
        DeathZone = 63, MapBuff = 1900098,
        Doors = { 1 }, Obstacles = { 1, 2, 3, 4, 5 },
        ItemBoxes = { 70, 71, 72, 73, 74 },
        HideGroups = {
            { Count = 7, Places = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 } }, -- 沙滩床
            { Count = 6, Places = { 12, 13, 14, 15, 16, 17, 18, 19, 20, 21 } }, -- 遮阳伞
            { Count = 4, Places = { 22, 23, 24, 25, 26, 27 } }, -- 游泳圈
            { Count = 4, Places = { 28, 29, 30, 31, 32 } }, -- 椅子
            { Count = 4, Places = { 33, 34, 35, 36, 37, 38 } }, -- 船
            { Count = 1, Places = { 39, 40 } }, -- 音响
            { Count = 2, Places = { 41, 42, 43, 44 } }, -- 气球
            { Count = 2, Places = { 45, 46, 47, 48 } }, -- 烧烤架
            { Count = 2, Places = { 49, 50, 51, 52 } }, -- 球
            { Count = 2, Places = { 53, 54, 55, 56 } }, -- 沙堡
            { Count = 4, Places = { 57, 58, 59, 60, 61, 62 } }, -- 鸭子
        },
        Skills = {
            { Id = 1, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：扫描
            { Id = 3, Cooldown = 5, MaxTimes = 4, ChargeTimes = 4 }, -- 猫：捕兽夹
            { Id = 8, Cooldown = 10, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 25, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：鹰眼
            { Id = 10, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 双方：墨汁炸弹
            { Id = 11, Cooldown = 25, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：操作干扰
            { Id = 6, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：传送帽
            { Id = 12, Cooldown = 30, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：隐身
            { Id = 13, Cooldown = 6, MaxTimes = 5, ChargeTimes = 5 }, -- 鼠：香蕉皮
            { Id = 14, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：发射干扰
            { Id = 15, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：防护罩
            { Id = 4, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：加速
            { Id = 16, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：透视
        },
        FinalSkillCds = {
            { Id = 1, Cooldown = 10 }, -- 猫：扫描
            { Id = 8, Cooldown = 10 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 15 }, -- 猫：鹰眼
            { Id = 3, Cooldown = 3 }, -- 猫：捕兽夹
            { Id = 11, Cooldown = 15 }, -- 猫：操作干扰
            { Id = 4, Cooldown = 10 }, -- 猫：加速
        },
    },
    { -- 宿舍
        LevelId = 1051,
        SpawnPointRange = { 100001, 100010 }, CatSpawnStart = 100001, MouseSpawnStart = 100004,
        CatCounts = { [3] = 1, [4] = 1, [5] = 2, [6] = 2, [7] = 2, [8] = 2, [9] = 2 },
        DeathZone = 100003, MapBuff = 1900099,
        Doors = { 100001, 100002 }, Obstacles = { 100093 },
        IgnoreObstacleRange = { 100001, 100093 },
        ItemBoxes = { 300026, 300027, 300028, 300029, 300030 },
        HideGroups = {
            { Count = 3, Places = { 100004, 100005, 100006, 100007, 100008, 100009 } }, -- 沙发
            { Count = 3, Places = { 100010, 100011, 100012, 100013, 100014, 100015 } }, -- 桌子
            { Count = 8, Places = { 100016, 100017, 100018, 100019, 100020, 100021, 100022, 100023, 100024, 100025, 100026, 100027, 100028, 100029, 100030 } }, -- 凳子
            { Count = 6, Places = { 100031, 100032, 100033, 100034, 100035, 100036, 100037, 100038, 100039, 100040, 100041, 100042 } }, -- 马卡龙
            { Count = 3, Places = { 100043, 100044, 100045, 100046, 100047, 100048, 100049 } }, -- 柜子
            { Count = 1, Places = { 100050, 100051 } }, -- 围栏
            { Count = 12, Places = { 100052, 100053, 100054, 100055, 100056, 100057, 100058, 100059, 100060, 100061, 100062, 100063, 100064, 100065, 100066, 100067, 100068, 100069, 100070, 100071, 100072, 100073, 100074, 100075 } }, -- 树
        },
        Skills = {
            { Id = 1, Cooldown = 35, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：扫描
            { Id = 3, Cooldown = 8, MaxTimes = 4, ChargeTimes = 4 }, -- 猫：捕兽夹
            { Id = 8, Cooldown = 15, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 40, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：鹰眼
            { Id = 10, Cooldown = 25, MaxTimes = 3, ChargeTimes = 4 }, -- 双方：墨汁炸弹
            { Id = 11, Cooldown = 40, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：操作干扰
            { Id = 6, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：传送帽
            { Id = 12, Cooldown = 30, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：隐身
            { Id = 13, Cooldown = 7.5, MaxTimes = 5, ChargeTimes = 5 }, -- 鼠：香蕉皮
            { Id = 14, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：发射干扰
            { Id = 15, Cooldown = 25, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：防护罩
            { Id = 4, Cooldown = 35, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：加速
            { Id = 16, Cooldown = 25, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：透视
        },
        FinalSkillCds = {
            { Id = 1, Cooldown = 20 }, -- 猫：扫描
            { Id = 8, Cooldown = 10 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 25 }, -- 猫：鹰眼
            { Id = 3, Cooldown = 5 }, -- 猫：捕兽夹
            { Id = 11, Cooldown = 25 }, -- 猫：操作干扰
            { Id = 4, Cooldown = 20 }, -- 猫：加速
        },
    },
    { -- 商场
        LevelId = 1061,
        SpawnPointRange = { 1, 9 }, CatSpawnStart = 1, MouseSpawnStart = 4,
        CatCounts = { [3] = 1, [4] = 1, [5] = 2, [6] = 2, [7] = 2, [8] = 3, [9] = 3 },
        DeathZone = 77, MapBuff = 1900100,
        Doors = { 17, 18 }, Obstacles = { 4, 5 },
        IgnoreObstacleRange = { 17, 72 },
        ItemBoxes = { 100026, 100027, 100028, 100029, 100030 },
        HideGroups = {
            { Count = 5, Places = { 19, 20, 21, 22, 23, 24, 25, 26, 27, 28 } }, -- 广告牌
            { Count = 4, Places = { 29, 30, 31, 32, 33, 34, 35 } }, -- 小货车
            { Count = 3, Places = { 36, 37, 38, 39, 40, 41, 42, 43, 44 } }, -- 购物篮
            { Count = 4, Places = { 45, 46, 47, 48, 49, 50, 51, 52, 53 } }, -- 购物车
            { Count = 2, Places = { 54, 55, 56, 57, 58 } }, -- 付款机
            { Count = 3, Places = { 59, 60, 61, 62, 63, 64, 65, 66, 67 } }, -- 水桶
            { Count = 4, Places = { 68, 69, 70, 71, 72, 73, 74, 75 } }, -- 垃圾桶
        },
        Skills = {
            { Id = 1, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：扫描
            { Id = 3, Cooldown = 5, MaxTimes = 4, ChargeTimes = 4 }, -- 猫：捕兽夹
            { Id = 8, Cooldown = 10, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 25, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：鹰眼
            { Id = 10, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 双方：墨汁炸弹
            { Id = 11, Cooldown = 25, MaxTimes = 2, ChargeTimes = 4 }, -- 猫：操作干扰
            { Id = 6, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：传送帽
            { Id = 12, Cooldown = 30, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：隐身
            { Id = 13, Cooldown = 6, MaxTimes = 5, ChargeTimes = 4 }, -- 鼠：香蕉皮
            { Id = 14, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：发射干扰
            { Id = 15, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：防护罩
            { Id = 4, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：加速
            { Id = 16, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：透视
        },
        FinalSkillCds = {
            { Id = 1, Cooldown = 10 }, -- 猫：扫描
            { Id = 8, Cooldown = 10 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 15 }, -- 猫：鹰眼
            { Id = 3, Cooldown = 3 }, -- 猫：捕兽夹
            { Id = 11, Cooldown = 15 }, -- 猫：操作干扰
            { Id = 4, Cooldown = 10 }, -- 猫：加速
        },
    },
    { -- 古城
        LevelId = 1062,
        SpawnPointRange = { 1, 9 }, CatSpawnStart = 1, MouseSpawnStart = 4,
        CatCounts = { [3] = 1, [4] = 1, [5] = 2, [6] = 2, [7] = 2, [8] = 3, [9] = 3 },
        DeathZone = 31, MapBuff = 1900168,
        Doors = { 33, 34 }, Obstacles = { 1, 2, 42 },
        ItemBoxes = { 1, 2, 3, 4, 5 },
        HideGroups = {},
        Skills = {
            { Id = 1, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：扫描
            { Id = 3, Cooldown = 5, MaxTimes = 5, ChargeTimes = 5 }, -- 猫：捕兽夹
            { Id = 8, Cooldown = 10, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：鹰眼
            { Id = 10, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 双方：墨汁炸弹
            { Id = 11, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：操作干扰
            { Id = 6, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：传送帽
            { Id = 12, Cooldown = 30, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：隐身
            { Id = 13, Cooldown = 6, MaxTimes = 5, ChargeTimes = 5 }, -- 鼠：香蕉皮
            { Id = 14, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：发射干扰
            { Id = 15, Cooldown = 20, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：防护罩
            { Id = 4, Cooldown = 15, MaxTimes = 3, ChargeTimes = 4 }, -- 猫：加速
            { Id = 16, Cooldown = 30, MaxTimes = 3, ChargeTimes = 4 }, -- 鼠：透视
        },
        FinalSkillCds = {
            { Id = 1, Cooldown = 8 }, -- 猫：扫描
            { Id = 8, Cooldown = 10 }, -- 猫：足迹追踪
            { Id = 9, Cooldown = 10 }, -- 猫：鹰眼
            { Id = 3, Cooldown = 3 }, -- 猫：捕兽夹
            { Id = 11, Cooldown = 12 }, -- 猫：操作干扰
            { Id = 4, Cooldown = 8 }, -- 猫：加速
        },
    },
}

-- 技能统计：触发 Buff、运行时计数字典和结算字段统一维护。
-- 没有 ResultId 的旧技能只计数，保持原结算协议；各阵营上报范围由结算流程决定。
local SKILL_STATS = {
    Scan = { BuffId = 1900080, FieldName = "_scanCount", ResultId = 7 }, -- 扫描
    Hidden = { BuffId = 1900023, FieldName = "_hiddenCount" }, -- 旧隐身，仅计数
    Perspective = { BuffId = 1900019, FieldName = "_perspectiveCount", ResultId = 10 }, -- 透视
    ShapeShift = { BuffId = 1900051, FieldName = "_shapeShiftCount", ResultId = 8 }, -- 变身
    CheckPosition = { BuffId = 1900081, FieldName = "_checkPositionCount", ResultId = 22 }, -- 标注位置
    ItemBox = { BuffId = 1900084, FieldName = "_itemBoxCount", ResultId = 23 }, -- 道具箱技能
    ImproveTeamSpeed = { BuffId = 1900083, FieldName = "_improveTeamSpeedCount", ResultId = 24 }, -- 提升全队速度
    TransportBeacon = { BuffId = 1900085, FieldName = "_transportBeaconCount", ResultId = 25 }, -- 传送信标
    DrinkJuice = { BuffId = 1900060, FieldName = "_drinkJuiceCount", ResultId = 15 }, -- 饮料
    PutCatchMouse = { BuffId = 1900082, FieldName = "_putCatchMouseCount", ResultId = 16 }, -- 捕鼠夹
    FastSpeed = { BuffId = 1900063, FieldName = "_fastSpeedCount", ResultId = 17 }, -- 冲刺
    LaunchMissile = { BuffId = 1900064, FieldName = "_launchMissileCount", ResultId = 18 }, -- 炸弹
    InvisibleBody = { BuffId = 1900021, FieldName = "_invisibleBodyCount", ResultId = 9 }, -- 隐身
    FixedScan = { BuffId = 1900066, FieldName = "_fixedScanCount" }, -- 固定扫描，仅计数
    LaunchHook = { BuffId = 1900068, FieldName = "_launchHookCount", ResultId = 20 }, -- 钩锁
    LaunchFishnet = { BuffId = 1900070, FieldName = "_launchFishnetCount", ResultId = 21 }, -- 渔网
    PaceTrack = { BuffId = 1900133, FieldName = "_paceTrackCount", ResultId = 27 }, -- 足迹追踪
    InkBomb = { BuffId = 1900135, FieldName = "_inkBombCount", ResultId = 28 }, -- 墨汁炸弹
    AnimalAim = { BuffId = 1900134, FieldName = "_animalAimCount", ResultId = 29 }, -- 野兽标记
    Shock = { BuffId = 1900138, FieldName = "_shockCount", ResultId = 30 }, -- 震慑
    Phantom = { BuffId = 1900153, FieldName = "_phantomCount", ResultId = 31 }, -- 幻象
    Shield = { BuffId = 1900156, FieldName = "_shieldCount", ResultId = 32 }, -- 防护罩
    Banana = { BuffId = 1900143, FieldName = "_bananaCount", ResultId = 33 }, -- 香蕉皮
}

-- 配置索引由上面的数据生成，无需单独维护。
local MAP_CONFIG_BY_ID = {}
for _, mapConfig in ipairs(MAP_CONFIGS) do
    MAP_CONFIG_BY_ID[mapConfig.LevelId] = mapConfig
end

local SKILL_STAT_BY_BUFF = {}
for _, statConfig in pairs(SKILL_STATS) do
    SKILL_STAT_BY_BUFF[statConfig.BuffId] = statConfig
end

-- 脚本构造函数
---@param proxy XDlcCSharpFuncs
function XLevelScript1041:Ctor(proxy)
    self._proxy = proxy
    self._playerNpcContainer = XPlayerNpcContainer.New(self._proxy)
    self._timer = Timer.New()

    -- 玩家、阵营及在线状态。
    self._playerCount = 0
    self._mouseCount = 0
    self._campList = {} -- 玩家序号对应的阵营，1 猫、2 鼠。
    self._campDictionary = {} -- 玩家 UUID → 阵营。
    self._playerIdDictionary = {} -- 玩家 UUID → PlayerId。
    self._statusDictionary = {} -- 1 在线、2 退出、3 掉线、4 被捕结算后退出。
    self._campDict = {} -- 局外分配的 PlayerId → 阵营。
    self._isCaughtDictionary = {}
    self._catchCount = {}
    self._catCount = 0
    self._liveCount = 0
    self._totalCount = 0
    for _, statConfig in pairs(SKILL_STATS) do
        self[statConfig.FieldName] = {}
    end

    -- 地图运行数据；点位和物件列表在 InitMapConfig 中读取。
    self._spawnPoint = {}
    self._spawnRotation = { 0, 0, 0 }
    self._spawnPointList = {}
    self._catNumber = 0
    self._mouseNumber = 0
    self._deathZoneId = 0
    self._GroupItemBoxPlaceId = {}

    -- 阶段计时与得分，数值统一来自顶部规则配置。
    self._levelTime = 0
    self._timeMemory = 0
    self._battleTime = 0
    self._isBattleBegin = false
    self._isEnd = false
    self._finalBuffForCat = true -- 最终阶段的技能冷却只覆盖一次。
    self._scoreMouseCal = 0
    self._scoreList = {}
    self._liveTimeList = {}
    self._scorePerSecond1 = RULES.BasicSurvivalPerSecond
    self._scorePerSecond2 = RULES.FinalSurvivalPerSecond
    self._scoreCatCatch = RULES.CatCatchScores
    self._scoreMouseFinish = RULES.MouseFinishScore
    self._scoreCatFinish = RULES.CatFinishScore
    self._settleTime = RULES.PrepareSeconds
    self._phase2Time = RULES.BasicSeconds
    self._phase3Time = RULES.FinalSeconds
    self._endTime = self._settleTime + self._phase2Time + self._phase3Time

    self._fxCatWhiskers = EFFECTS.CatWhiskers
    self._fxMouseWhiskers = EFFECTS.MouseWhiskers
    self._fxCatHat = EFFECTS.CatHat
    self._fxMouseHat = EFFECTS.MouseHat

    -- 场景道具箱首次生成，以及保留的旧子弹道具箱状态。
    self._missileTime = ITEM_BOX.FirstSpawnSeconds
    self._missileDelayTime = ITEM_BOX.LegacyRespawnSeconds
    self._isLaunchMissile = false
    self._isLaunchTipsMissile = false
    self._tipsMissileLauncher = 0
    self._itemPoint = {}
    self._ItemSkillID = ITEM_BOX.LegacyMissileId
    self._ItemBoxHitRecord = {
        {
            MissileUUID = 0,
            TargetNpcUUID = 0,
            RemainTakingTime = ITEM_BOX.LegacyTakingSeconds,
            RecordLife = ITEM_BOX.LegacyRecordLife,
        },
    }
    self._ItemBoxHitRecordList = {}
end

-- 初始化
function XLevelScript1041:Init()
    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger) --事件注册：触发器
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)   --事件注册：npc 加 buff
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)  --***************************************************************添加道具拾取事件
    self._proxy:RegisterEvent(EWorldEvent.MouseHunterMouseTakingEnd)    --3.0//躲猫猫道具箱拾取完毕

    self._levelId = self._proxy:GetCurrentLevelId() -- 关卡 ID(1041小岛，1051宿舍，1061商场,1062古城)
    self._mapConfig = assert(MAP_CONFIG_BY_ID[self._levelId], "Unsupported MouseHunter level: " .. tostring(self._levelId))
    self._campDict = self._proxy:MouseHunterGetCatCampIndex()    --玩家阵营读取
    self:InitPhase()
    self._playerCount = self._proxy:GetPlayerCount()             --统计进来的玩家人数
    self._campList = self:CampRandomNew(self._playerCount)       --生成随机阵营列表
    self._spawnPointList = self:SpawnPointRandom(self._campList) --分配并记录玩家序号对应的出生点序号

    for _, movementConfig in ipairs(MOVEMENT) do
        self._proxy:SetFloatConfig(movementConfig.Name, movementConfig.Value)
    end

    self:InitMapConfig()
    self:ApplySkillSettings()

    --拿到玩家列表
    self._playerNpcContainer:Init(function(npc, index)
        self:InitialPlayerSet(npc, index)
    end)

    XLog.Debug("关卡log_初始化完毕 关卡ID是" .. self._levelId)

end

-- 读取当前地图配置；出生点仍按原闭区间获取，随机隐藏仍使用原算法。
function XLevelScript1041:InitMapConfig()
    local mapConfig = self._mapConfig
    for spotId = mapConfig.SpawnPointRange[1], mapConfig.SpawnPointRange[2] do
        self._spawnPoint[spotId] = self._proxy:GetSpot(spotId)
    end
    self._GroupItemBoxPlaceId = mapConfig.ItemBoxes
    self._deathZoneId = mapConfig.DeathZone
    self._catNumber = mapConfig.CatSpawnStart
    self._mouseNumber = mapConfig.MouseSpawnStart
    for _, group in ipairs(mapConfig.HideGroups) do
        self:RandomHideObj(group.Places, group.Count)
    end
end

-- 三轮调用保留原有顺序：全部冷却 → 全部次数上限 → 全部充能次数。
function XLevelScript1041:ApplySkillSettings()
    local skills = self._mapConfig.Skills
    for _, skill in ipairs(skills) do
        self._proxy:MouseHunterSetSkillCD(skill.Id, skill.Cooldown)
    end
    for _, skill in ipairs(skills) do
        self._proxy:MouseHunterSetSkillMaxAvailableTimes(skill.Id, skill.MaxTimes)
    end
    for _, skill in ipairs(skills) do
        self._proxy:MouseHunterSetSkillChargeTimes(skill.Id, skill.ChargeTimes)
    end
end

-- 最终阶段仍根据角色身上的地图标记选择配置，保留原标记检查优先级。
function XLevelScript1041:ApplyFinalSkillSettings(npc)
    for _, mapConfig in ipairs(MAP_CONFIGS) do
        if self._proxy:CheckBuffByKind(npc, mapConfig.MapBuff) then
            for _, skill in ipairs(mapConfig.FinalSkillCds) do
                self._proxy:MouseHunterSetSkillCD(skill.Id, skill.Cooldown)
            end
            return
        end
    end
end

-- 结算流程决定上报时机及顺序，字段编号和计数字典统一从配置读取。
function XLevelScript1041:SetSkillResultCustomData(player, npc, statConfig)
    self._proxy:SetFightResultCustomData(player, statConfig.ResultId, self[statConfig.FieldName][npc])
end

-- 事件
---@param eventType number
---@param eventArgs userdata
function XLevelScript1041:HandleEvent(eventType, eventArgs)
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    if (eventType == EWorldEvent.ActorTrigger) then
        XLog.Debug("有trigger被触发了")
        if (eventArgs.HostSceneObjectPlaceId == self._deathZoneId and eventArgs.TriggerState == 1) then
            XLog.Debug("死区被触发")
            local spawnRange = self._mapConfig.SpawnPointRange
            local spotId = math.random(spawnRange[1], spawnRange[2])
            self._proxy:SetNpcPosAndRot(eventArgs.EnteredActorUUID, self._spawnPoint[spotId], self._spawnRotation, true)
        end
        for _, ItemPlaceId in ipairs(self._GroupItemBoxPlaceId) do
            -- 处理道具箱触发器的进出事件。
            local npcId = eventArgs.EnteredActorUUID
            local ItemObjID = eventArgs.HostSceneObjectPlaceId       -- 道具箱场景物件 ID
            if ItemPlaceId == eventArgs.HostSceneObjectPlaceId and eventArgs.TriggerState == 1  and self._proxy:IsPlayerNpc(eventArgs.EnteredActorUUID) then  --//3.0判断死亡的子弹是否是道具箱
                XLog.Debug("这个道具箱OBJiD是"..ItemObjID.."进入道具箱的角色ID是"..npcId)
                self._proxy:MouseHunterAddItemBoxTakingState(ItemObjID, npcId, ITEM_BOX.TakingSeconds)
                self._proxy:MouseHunterSetTakingStatus(npcId, true, ITEM_BOX.TakingSeconds)
                XLog.Debug("角色进入道具箱了")
            elseif     ItemPlaceId == eventArgs.HostSceneObjectPlaceId and eventArgs.TriggerState == 2  and self._proxy:IsPlayerNpc(eventArgs.EnteredActorUUID) then
                self._proxy:MouseHunterRemoveItemBoxTakingState(ItemObjID, npcId)
                self._proxy:MouseHunterSetTakingStatus(npcId, false, 0)
                XLog.Debug("角色退出道具箱了")
            end
        end
    elseif (eventType == EWorldEvent.MouseHunterMouseTakingEnd) then        --//3.0躲猫猫道具箱拾取完毕
        self._proxy:MouseHunterChargeSkillAvailableTimes(eventArgs.NpcUUID)
        self._proxy:UnloadSceneObject(eventArgs.ItemBoxPlaceId)
        XLog.Debug("角色技能被道具箱充能了")
        self._timer:Schedule(ITEM_BOX.UnloadDelaySeconds, self._proxy, function()
            self._proxy:UnloadSceneObject(eventArgs.ItemBoxPlaceId)
        end)
        self._timer:Schedule(ITEM_BOX.RespawnSeconds, self._proxy, function()
            self._proxy:LoadSceneObject(eventArgs.ItemBoxPlaceId)
        end)

    elseif (eventType == EWorldEvent.NpcAddBuff) then
        --XLog.Debug("有 buff 被添加" .. eventArgs.BuffTableId)
        local npc = eventArgs.NpcUUID
        if (eventArgs.BuffTableId == EFFECTS.Caught and self._isCaughtDictionary[npc] == 0) then
            XLog.Debug(npc .. " 这只老鼠被捕了")
            self._scoreMouseCal = self._scoreMouseCal + self._scoreMouseFinish
            XLog.Debug("老鼠分数"..self._scoreMouseCal)
            self._scoreList[npc] = self._scoreMouseCal                          --//3.0鼠鼠完赛分
            XLog.Debug(npc .. "这只老鼠获得了完赛分")
            self._liveCount = self._liveCount - 1
            self._proxy:SetPlayerMouseCount(self._liveCount, self._totalCount) --设置老鼠数量
            self._isCaughtDictionary[npc] = 1                                  --在字典中标注这个 UUID 被捕
            self._proxy:SetLevelMemoryInt(4002, 2)                             --4002用于区别开战 UI 还是被捕 UI
            self._proxy:ApplyMagic(npc, npc, EFFECTS.MouseUi, 1) -- 专门给鼠的 UI 设置
            self._proxy:SettlePlayer(npc, false)                               --被捕老鼠的提前结算
            --提前结算老鼠的数据
            local player = self._playerIdDictionary[npc]
            self._proxy:SetFightResultCustomData(player, 3, self._scoreList[npc])         --任意阵营，单局内分数 Score = 3
            self._proxy:SetFightResultCustomData(player, 1, 2)                            --单局内玩家所在的阵营 1猫阵营 2鼠阵营 Camp = 1
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ShapeShift)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.InvisibleBody)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Perspective)
            self._proxy:SetFightResultCustomData(player, 12, self._liveTimeList[npc])     --鼠阵营，单局内用于结算的存活时间 SettleSurviveTime = 12
            self._proxy:SetFightResultCustomData(player, 11, 0)                           --鼠阵营，单局内是否存活到结束 0否 1是 IsSurvive = 11
            self._proxy:SetFightResultCustomData(player, 14, 0)                           --任意阵营，是否是 Mvp 0否 1是 IsMvp = 14
            --**********鼠鼠得新版本技能
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ImproveTeamSpeed)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.TransportBeacon)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ItemBox)
            --*********鼠鼠得新道具
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.DrinkJuice)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.FastSpeed)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.LaunchMissile)
            --*********第3期新增技能传值
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.InkBomb)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Phantom)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Shield)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Banana)

            local cat = eventArgs.CasterUUID                                              --拿到抓捕此只老鼠的猫
            XLog.Debug(cat .. "这只猫抓到了老鼠")
            if self._scoreList[cat] == nil then
                XLog.Error(string.format("cat score  not found, [cat:%d]", cat))
                self._scoreList[cat] = 0
            end
            local newCatchCount = self._catchCount[cat] + 1
            local scoreDelta = self._scoreCatCatch[newCatchCount]
            if scoreDelta == nil then
                XLog.Error(string.format("cat score delta not found, [newCatchCount:%d]", newCatchCount))
                scoreDelta = 0
            end
            self._scoreList[cat] = self._scoreList[cat] + scoreDelta            --//3.0存入猫的得分列表中
            self._proxy:SetMouseHunterPlayerScore(cat, self._scoreList[cat]) --设置分数 UI 显示
            self._catchCount[cat] = self._catchCount[cat] + 1
            self._proxy:SetCatHuntCount(cat, self._catchCount[cat])          --设置捕鼠数量 UI 显示
            self._proxy:SetLevelMemoryInt(4004, 2)                           --4004用于区别开战 UI 还是抓捕 UI
            self._proxy:ApplyMagic(cat, cat, EFFECTS.CatUi, 1) -- 专门给猫的 UI 设置
        else
            local statConfig = SKILL_STAT_BY_BUFF[eventArgs.BuffTableId]
            if statConfig then
                local counts = self[statConfig.FieldName]
                counts[npc] = counts[npc] + 1
            end
        end

        --//3.0版本注释掉旧有的道具箱重生机制，套用旧脚本模子增加新道具箱生成
        --elseif (eventType == EWorldEvent.MissileDead) then                      --****************************开始获取到有子弹死亡
        --XLog.Debug("子弹死亡了" .. eventArgs.MissileUUID)
        --local checkSuccess, missileKey = self._proxy:MissileUUIDToTemplateId(eventArgs.MissileUUID)
        --XLog.Debug("打印找到的子弹配置表 ID"..missileKey)
        --if missileKey == self._ItemSkillID then               --//3.0判断死亡的子弹是否是道具箱
        --XLog.Debug("道具箱被捡了")
        --self._timer:Schedule(self._missileDelayTime, self._proxy, function()
        --self._proxy:LaunchMissileFromPosToPos(self._tipsMissileLauncher, self._ItemSkillID, self._ItemSkillID, self._itemPoint, self._itemPoint, 1)
        --end)
        --XLog.Debug("重新生成了道具箱")
        --end
    end
end

-- 每帧执行
---@param dt number @ delta time
function XLevelScript1041:Update(dt)
    self._timer:Update(dt)
    self._levelTime = self._levelTime + dt       --记录关卡已进行时间
    if self._isBattleBegin == true then
        self._battleTime = self._battleTime + dt --记录对战阶段的时间
    end
    --//3.0道具箱逻辑
    for key,value in pairs(self._ItemBoxHitRecordList) do
        value.RemainTakingTime = value.RemainTakingTime - dt
        XLog.Debug("道具箱距离开始碰撞了")
        if value.RemainTakingTime <= 0 then
            local missilePos = self._proxy:TryGetMissilePositionByUUID(value.MissileUUID)
            self._proxy:ApplyMagic(value.TargetNpcUUID,value.TargetNpcUUID, EFFECTS.ItemBoxCharge, 1) -- 倒计时归零，给玩家给 BUFF
            self._proxy:MouseHunterChargeSkillAvailableTimes(value.TargetNpcUUID)
            XLog.Debug("角色拿到了充能BUFF")
            self._proxy:DestroyMissileByUUID(value.MissileUUID)
            self._timer:Schedule(self._missileDelayTime, self._proxy, function()
                self._proxy:LaunchMissileFromPosToPos(self._tipsMissileLauncher, self._ItemSkillID, self._ItemSkillID, missilePos, missilePos, 1)
                XLog.Debug("重新生成了道具箱")
            end)
            for i = #self.ItemBoxHitRecordList, 1, -1 do
                if value.MissileUUID == self._ItemBoxHitRecordList[i].MissileUUID then
                    table.remove(self._ItemBoxHitRecordList,i)
                end
            end
        end
    end
    for key,value in pairs(self._ItemBoxHitRecordList) do
        local npcPos = self._proxy:GetNpcPosition(value.TargetNpcUUID)
        local missilePos = self._proxy:TryGetMissilePositionByUUID(value.MissileUUID)
        local length = self._proxy:GetNpcToPositionDistance(value.TargetNpcUUID, missilePos, true)
        XLog.Debug("NPC和子弹之间的距离是"..length)
        if length >= ITEM_BOX.LegacyTakingDistance then
            table.remove(self._ItemBoxHitRecordList,key)
            XLog.Debug("NPC超出距离")
        end
    end

    --老鼠存活分计算
    if (self._isBattleBegin == true) and (self._isEnd == false) then
        if (self._battleTime - self._timeMemory) >= 1 then
            for _, npc in pairs(self._playerNpcList) do
                local camp = self._campDictionary[npc]
                if camp == 2 and self._isCaughtDictionary[npc] == 0 then             --未被捕的老鼠
                    self._scoreMouseCal = self._scoreList[npc]                       --把分数记录到字典内
                    if self._currentPhase == 1 then
                        self._scoreMouseCal = self._scoreMouseCal + self._scorePerSecond1
                    elseif self._currentPhase == 3 then
                        self._scoreMouseCal = self._scoreMouseCal + self._scorePerSecond2
                    end
                    self._scoreList[npc] = self._scoreMouseCal                       --把分数记录到字典内
                    self._proxy:SetMouseHunterPlayerScore(npc, self._scoreMouseCal)  --设置分数
                    self._proxy:SetMouseAliveTime(npc, math.floor(self._battleTime)) --设置老鼠存活时间 UI 显示
                    self._liveTimeList[npc] = math.floor(self._battleTime)           --更新存活时间存值
                end
            end
            self._timeMemory = self._battleTime
        end
    end

    if self._playerNpcList == nil then
        XLog.Debug("玩家列表为空,再次获取!!!")
        self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()
    end

    --玩家在线，退出，掉线状态判断
    for npc, camp in pairs(self._campDictionary) do
        if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 and not self._proxy:CheckNpc(npc) then --在线，掉线转为退出
            if camp == 1 then
                self._statusDictionary[npc] = 2
                XLog.Debug(npc .. "这只猫退出了")
                self._catCount = self._catCount - 1 --猫退出，记录一下数量
            elseif camp == 2 then
                if self._isCaughtDictionary[npc] == 1 then
                    self._statusDictionary[npc] = 4
                    XLog.Debug(npc .. "这只已被捕老鼠退出了")
                else
                    self._statusDictionary[npc] = 2
                    XLog.Debug(npc .. "这只老鼠退出了")
                    self._liveCount = self._liveCount - 1
                    self._proxy:SetPlayerMouseCount(self._liveCount, self._totalCount) --设置老鼠数量
                    self._isCaughtDictionary[npc] = 1                                  --在字典中标注这个 UUID 被捕
                end
            end
        elseif self._statusDictionary[npc] == 1 and self._proxy:CheckNpcIsDisconnect(npc) then
            self._statusDictionary[npc] = 3
            if camp == 1 then
                XLog.Debug(npc .. "这只猫掉线了")
            elseif camp == 2 then
                XLog.Debug(npc .. "这只老鼠掉线了")
            end
        elseif self._statusDictionary[npc] == 3 and not self._proxy:CheckNpcIsDisconnect(npc) then
            self._statusDictionary[npc] = 1
            if camp == 1 then
                XLog.Debug(npc .. "这只猫断线重连了")
            elseif camp == 2 then
                XLog.Debug(npc .. "这只老鼠断线重连了")
            end
        end
    end
    --//3.0道具箱获取每帧判断

    self:OnUpdatePhase(dt)
end

function XLevelScript1041:InitPhase() --初始化关卡各个阶段的相关变量
    self._currentPhase = 0
    --UI 显示（准备阶段）注意记战斗时间断线重连
    self._proxy:SetLevelMemoryInt(4000, 1)
    self._proxy:SetLevelMemoryInt(4001, self._settleTime)
    self._proxy:SetLevelMemoryFloat(4003, self._proxy:GetFightTime())

end

---@param dt number @ delta time
function XLevelScript1041:OnUpdatePhase(dt)         --当前关卡阶段需要一直执行的逻辑在这里实现（一般在这里跳转关卡阶段
    --阶段备注 Phase0=准备阶段 Phase1=对战1阶段 Phase2=提前结算 Phase3=最终对战阶段
    if self._currentPhase == 0 then     --Phase0=准备阶段
        if self._levelTime >= self._settleTime then --准备阶段计时
            XLog.Debug("准备阶段计时到，进入对战阶段")
            self._proxy:SetLevelMemoryInt(4000, 2)
            self._proxy:SetLevelMemoryInt(4001, self._phase2Time) --UI 显示（对战阶段）注意记战斗时间断线重连
            self._proxy:SetLevelMemoryFloat(4003, self._proxy:GetFightTime())
            for _, npc in ipairs(self._playerNpcList) do
                self._proxy:ApplyMagic(npc, npc, EFFECTS.RefreshUi, 1) -- UI 设置 buff
                --self._proxy:ApplyMagic(npc, npc, 200044, 1) 这个音效 buff 有问题先待定
                XLog.Debug("玩家" .. npc .. "已添加开始音效")
                if self._campDictionary[npc] == 1 then
                    self._proxy:SetLevelMemoryInt(4004, 1)      --4004用于区别开战 UI 还是抓捕 UI
                    self._proxy:ApplyMagic(npc, npc, EFFECTS.CatUi, 1) -- 专门给猫的 UI 设置
                elseif self._campDictionary[npc] == 2 then
                    self._proxy:SetLevelMemoryInt(4002, 1)      --4002用于区别开战 UI 还是被捕 UI
                    self._proxy:ApplyMagic(npc, npc, EFFECTS.MouseUi, 1) -- 专门给鼠的 UI 设置
                end
            end
            XLog.Debug("UI设置完毕")
            for _, placeId in ipairs(self._mapConfig.Doors) do
                self._proxy:SetSceneObjectActive(placeId, false)
            end
            for _, obstacleId in ipairs(self._mapConfig.Obstacles) do
                self._proxy:SetObstacleActive(obstacleId, false)
            end
            self._isBattleBegin = true                          --标记对战阶段开始
            self._currentPhase = 1      --Phase1=对战1阶段
        end
    end
    if self._levelTime >= self._missileTime and self._isLaunchMissile == false then --**************************开始生成道具
        --//3.0改成道具箱
        self._tipsMissileLauncher = 0
        for index, playerNpcUUID in pairs(self._playerNpcList) do
            if self._proxy:CheckNpc(playerNpcUUID) then
                self._tipsMissileLauncher = playerNpcUUID
                break
            end
        end
        if self._tipsMissileLauncher > 0 then
            for _, placeId in ipairs(self._GroupItemBoxPlaceId) do
                self._proxy:LoadSceneObject(placeId)
            end
            XLog.Debug("生成道具箱了")
            self._isLaunchMissile = true
        end
    end
    if self._levelTime >= self._missileTime and self._isLaunchTipsMissile == false then --**************************开始生成道具提示子弹
        self._tipsMissileLauncher = 0
        for index, playerNpcUUID in pairs(self._playerNpcList) do
            if self._proxy:CheckNpc(playerNpcUUID) then
                self._tipsMissileLauncher = playerNpcUUID
                break
            end
        end
        if self._tipsMissileLauncher > 0 then
            for k, v in pairs(self._itemPoint) do
                self._proxy:LaunchMissileFromPosToPos(self._tipsMissileLauncher, ITEM_BOX.LegacyTipsMissileId, ITEM_BOX.LegacyTipsMissileId, v, v, 1)
            end
            self._isLaunchTipsMissile = true
            XLog.Debug("发射道具提示子弹完毕")
        end
    end
    if self._currentPhase == 1 then     --Phase1=对战1阶段
        if self._liveCount == 0 then --老鼠被抓完了，猫胜
            if self._isEnd == false then
                XLog.Debug("老鼠已悉数被捕,开始统一结算")
                self:FinishLevel()
                --self._timer:Schedule(0, self, self.FinishLevel)    --延迟1帧结算，防止猫的抓捕数据没拿到
                self._isEnd = true
            end
            self._currentPhase = 2      --Phase2=提前结算
        elseif self._levelTime >= (self._settleTime + self._phase2Time) then --对战阶段计时到，进入最终阶段
            if self._isEnd == false then
                XLog.Debug("对战阶段计时到，进入最终阶段")
                self._proxy:SetLevelMemoryInt(4000, 3)
                self._proxy:SetLevelMemoryInt(4001, self._phase3Time) --UI 显示（最终阶段）注意记战斗时间断线重连
                self._proxy:SetLevelMemoryFloat(4003, self._proxy:GetFightTime())
                for _, npc in ipairs(self._playerNpcList) do
                    self._proxy:ApplyMagic(npc, npc, EFFECTS.RefreshUi, 1) -- UI 设置 buff
                    self._proxy:ApplyMagic(npc, npc, EFFECTS.FinalCatEnhancement, 1) -- //3.0终极阶段猫 BUFF
                    XLog.Debug("所有的猫猫拿到了最终阶段强化BUFF")
                    if self._campDictionary[npc] == 1 and self._finalBuffForCat == true then
                        self:ApplyFinalSkillSettings(npc)
                        self._finalBuffForCat = false                             --已经加了强化 BUFF，开关关闭
                    end
                end
            end
            self._currentPhase = 3      --Phase3=最终对战阶段
        elseif self._catCount == 0 then
            if self._isEnd == false then
                XLog.Debug("猫已全部退出,开始统一结算")
                self:FinishLevel()
                self._isEnd = true
            end
            self._currentPhase = 2
        end
    end
    if self._currentPhase == 2 then
        if self._levelTime then
            self._currentPhase = 21
        end
    end
    if self._currentPhase == 3 then     --Phase3=最终对战阶段
        --//3.0给所有猫上特殊 BUFF
        if self._liveCount == 0 then --老鼠被抓完了，猫胜
            if self._isEnd == false then
                XLog.Debug("老鼠已悉数被捕,开始统一结算")
                self:FinishLevel()
                --self._timer:Schedule(0, self, self.FinishLevel)  --延迟1帧结算，防止猫的抓捕数据没拿到
                self._isEnd = true
            end
        elseif self._levelTime >= self._endTime then --对战阶段计时到，老鼠胜
            if self._isEnd == false then
                XLog.Debug("关卡限时已到,开始统一结算")
                self:FinishLevel()
                self._isEnd = true
            end
            self._currentPhase = 31
        elseif self._catCount == 0 then
            if self._isEnd == false then
                XLog.Debug("猫已全部退出,开始统一结算")
                self:FinishLevel()
                self._isEnd = true
            end
            self._currentPhase = 2
        end
    end
    if self._currentPhase == 4 then
        if self._levelTime then
            self._currentPhase = 5
        end
    end
end

-- 初始玩家设置
---@param npc number
---@param index number
function XLevelScript1041:InitialPlayerSet(npc, index)
    -- 防止单机时，在 self._playerNpcList 未初始化情况下进行访问。
    if self._playerNpcList == nil then
        self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()
    end

    self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()

    self._proxy:ApplyMagic(npc, npc, self._mapConfig.MapBuff, 1)
    local isCat = self._campDict[self._proxy:GetPlayerIdByNpc(npc)]
    if isCat == 1 then --如果是猫，初始化处理
        XLog.Debug("uuid为" .. npc .. "的玩家是猫")
        self._proxy:SetMouseHunterPlayerCamp(npc, true)
        self._proxy:MouseHunterFullRecoverySkillCurAvailableTimes(npc)      --//3.0角色技能初始化充能
        XLog.Debug("uuid为" .. npc .. "的猫玩家技能初始化充能完毕")
        self._proxy:ApplyMagic(npc, npc, EFFECTS.CatEntry, 1) -- 猫行为树
        self._proxy:ApplyMagic(npc, npc, EFFECTS.CatCampTip, 1) -- 猫的阵营提示
        self._proxy:ApplyMagic(npc, npc, self._fxCatWhiskers, 1) --猫胡须特效
        self._proxy:ApplyMagic(npc, npc, self._fxCatHat, 1)      --猫阵营头套特效
        self._campDictionary[npc] = 1                            --在阵营字典里把 UUID 和阵营作对应
        self._catchCount[npc] = 0                                --初始化捕鼠数量
        self._proxy:SetCatHuntCount(npc, self._catchCount[npc])  --设置捕鼠数量 UI 显示
        self._proxy:SetNpcPosAndRot(npc, self._spawnPoint[self._catNumber], self._spawnRotation, true)  --********传送到出生位置
        self._catNumber = self._catNumber + 1
        self._catCount = self._catCount + 1
        for playerNpc, camp in pairs(self._campDictionary) do
            if camp == 2 then
                self._proxy:SetActorIgnoreCollision(npc, playerNpc, true) --玩家是猫，和已进来的鼠之间忽略碰撞
            end
        end

        XLog.Debug("uuid为" .. npc .. "的猫技能初始化完成")
    elseif isCat == 2 then --如果是鼠，初始化处理
        XLog.Debug("uuid为" .. npc .. "的玩家是鼠")
        self._proxy:SetMouseHunterPlayerCamp(npc, false)
        self._proxy:MouseHunterFullRecoverySkillCurAvailableTimes(npc)      --//3.0角色技能初始化充能
        XLog.Debug("uuid为" .. npc .. "的鼠玩家技能初始化充能完毕")
        self._proxy:CreateMouseTransformOptionList(npc, {}) -- 变身选项由配置表提供。
        self._proxy:SetMouseHunterPlayerCamp(npc, false)
        self._proxy:ApplyMagic(npc, npc, EFFECTS.MouseEntry, 1) -- 鼠行为树
        self._proxy:ApplyMagic(npc, npc, EFFECTS.MouseCampTip, 1) -- 鼠的阵营提示
        self._proxy:ApplyMagic(npc, npc, self._fxMouseWhiskers, 1) --鼠胡须特效
        self._proxy:ApplyMagic(npc, npc, self._fxMouseHat, 1)      --鼠阵营头套特效
        self._proxy:SetNpcPosAndRot(npc, self._spawnPoint[self._mouseNumber], self._spawnRotation, true)  --********传送到出生位置
        self._mouseNumber = self._mouseNumber + 1
        self._liveCount = self._liveCount + 1
        self._totalCount = self._totalCount + 1
        self._proxy:SetPlayerMouseCount(self._liveCount, self._totalCount) --设置老鼠数量
        self._campDictionary[npc] = 2                                      --在阵营字典里把 UUID 和阵营作对应
        for playerNpc, camp in pairs(self._campDictionary) do
            if camp == 1 then
                self._proxy:SetActorIgnoreCollision(npc, playerNpc, true) --玩家是鼠，和已进来的猫之间忽略碰撞
            end
        end

    end

    XLog.Debug("玩家序号" .. index .. "出生点位" .. self._spawnPointList[index])
    self._playerIdDictionary[npc] = self._proxy:GetPlayerIdByNpc(npc)                                          --在 PlayerId 字典里把 UUID 和 Id 作对应
    self._isCaughtDictionary[npc] = 0                                                                          --初始化被捕状态
    self._scoreList[npc] = 0                                                                                   --初始化分数
    self._statusDictionary[npc] = 1                                                                            --标记状态为在线
    for _, statConfig in pairs(SKILL_STATS) do
        self[statConfig.FieldName][npc] = 0
    end

    self._proxy:SetMouseHunterPlayerScore(npc, self._scoreList[npc])                                           --设置分数 UI 显示
    self._proxy:ApplyMagic(npc, npc, EFFECTS.RefreshUi, 1) -- UI 显示指令

    local ignoreRange = self._mapConfig.IgnoreObstacleRange
    if ignoreRange then
        for obstacleId = ignoreRange[1], ignoreRange[2] do
            self._proxy:SetNpcIgnoreObstacle(npc, obstacleId, true)
        end
    end
end

--根据人数随机阵营
---@param playerCount number
function XLevelScript1041:CampRandom(playerCount)
    local randomNum = {}       --放随机数
    local num = 0              --存随机数
    local campList = {}        --输出的阵营列表
    math.randomseed(os.time()) --随机种子

    --制造一个和人数一样长度的 table，先都标记为2（鼠）
    repeat
        table.insert(campList, 2)
    until #campList == playerCount

    --如果是8-9人，则 roll 出3个猫，5~7出2,3~4出1
    if playerCount == 9 or playerCount == 8 then
        XLog.Debug("人数是" .. playerCount)
        for i = 1, 3 do
            repeat
                num = math.random(playerCount)
            until not self:IsTableContained(num, randomNum) --不重复
            table.insert(randomNum, i, num)                 --写入 randomNum
        end
        self._mouseCount = playerCount - 3                  --记录老鼠数
    elseif playerCount == 7 or playerCount == 6 or playerCount == 5 then
        XLog.Debug("人数是" .. playerCount)
        for i = 1, 2 do
            repeat
                num = math.random(playerCount)
            until not self:IsTableContained(num, randomNum) --不重复
            table.insert(randomNum, i, num)                 --写入 randomNum
        end
        self._mouseCount = playerCount - 2                  --记录老鼠数
    elseif playerCount == 4 or playerCount == 3 then
        XLog.Debug("人数是" .. playerCount)
        repeat
            num = math.random(playerCount)
        until not self:IsTableContained(num, randomNum) --不重复
        table.insert(randomNum, 1, num)                 --写入 randomNum
        self._mouseCount = playerCount - 1              --记录老鼠数
    else
        XLog.Debug("人数不是3~9,就1号当猫吧")
        table.insert(randomNum, 1, 1)      --写入 randomNum
        self._mouseCount = playerCount - 1 --记录老鼠数
    end
    for _, value in ipairs(randomNum) do
        campList[value] = 1 --序号为 value 的玩家标记为1（猫）
    end
    for index, value in ipairs(campList) do
        XLog.Debug(index .. "号玩家的阵营是" .. value)
    end
    return campList
end

--根据人数随机阵营（新）
---@param playerCount number
function XLevelScript1041:CampRandomNew(playerCount)
    local campList = {}
    for index = 1, playerCount do
        campList[index] = 2
    end
    local catCount = self._mapConfig.CatCounts[playerCount] or 1
    for index = 1, catCount do
        campList[index] = 1
    end
    self._mouseCount = playerCount - catCount
    for index, value in ipairs(campList) do
        XLog.Debug(index .. "号玩家阵营是" .. value)
    end
    return campList
end

--根据阵营列表随机分配出生点
function XLevelScript1041:SpawnPointRandom(campList)
    local spawnPointList = {}                               --输出的点位表
    local catNo = self._mapConfig.CatSpawnStart
    local mouseNo = self._mapConfig.MouseSpawnStart
    for index, value in ipairs(campList) do
        if value == 1 then
            table.insert(spawnPointList, index, catNo) --记录玩家 index 对应点位 index
            catNo = catNo + 1
        elseif value == 2 then
            table.insert(spawnPointList, index, mouseNo) --记录玩家 index 对应点位 index
            mouseNo = mouseNo + 1
        else
            XLog.Debug("出现不明生物" .. index)
        end
    end
    return spawnPointList
end

--检查 table 数组中是否包含某值
---@param x number
---@param table table
function XLevelScript1041:IsTableContained(x, table)
    for _, value in ipairs(table) do
        if value == x then
            return true
        end
    end
    return false
end

--把分数数组排序并转成排名字典
---@param scoreList table
---@param scoreDictionary table
function XLevelScript1041:Sort(scoreList, scoreDictionary)
    local rankList = {}
    for i = 1, #scoreList do
        for j = 1, (#scoreList - i) do
            if scoreList[j + 1] > scoreList[j] then
                local temp = scoreList[j]
                scoreList[j] = scoreList[j + 1]
                scoreList[j + 1] = temp
            end
        end
    end
    for key, value in ipairs(scoreList) do
        XLog.Debug("排名第" .. key .. "的分数是" .. value)
    end
    for npc, score in pairs(scoreDictionary) do
        for rank, score_2 in ipairs(scoreList) do
            if score == score_2 then
                rankList[npc] = rank --npcID 对应名次，同分者同名次
                break
            end
        end
    end
    for key, value in pairs(rankList) do
        XLog.Debug("玩家:" .. key .. "排名:" .. value)
    end
    return rankList
end

--检查表中是否有多个第 n 名
---@param table table
---@param num number
function XLevelScript1041:HasDuplicates(table, num)
    local seen = 0
    for _, value in pairs(table) do
        if value == num then
            if seen > 0 then
                XLog.Debug("存在并列第" .. num)
                return true
            else
                seen = seen + 1
            end
        end
    end
    return false
end

--随机隐藏场景物件
---@param list table
---@param num number
function XLevelScript1041:RandomHideObj(list, num)
    math.randomseed(os.time()) --随机种子
    if num == 1 then
        self._proxy:SetSceneObjectActive(list[math.random(#list)], false)
    else
        for i = 1, num do
            self._proxy:SetSceneObjectActive(list[math.random(#list)], false)
        end
    end
end

-- 关卡结束
function XLevelScript1041:FinishLevel()
    -- 通知战斗对局结束
    self._proxy:MouseHunterNotifyEndMatch();

    --把猫鼠分数分开算排名
    local listCat = {}                          --用于存数组
    local listMouse = {}
    local scoreDictionaryCat = {}               --猫鼠的分数字典分开
    local scoreDictionaryMouse = {}
    for npc, score in pairs(self._scoreList) do --把分数塞到数组里
        if (self._statusDictionary[npc] == 2) or (self._statusDictionary[npc] == 3) then
            score = 0                           --如果掉线或退出，则分数为0
        end
        --//3.0新增结算分
        if self._campDictionary[npc] == 1 then
            self._scoreList[npc] = self._scoreList[npc] + self._scoreCatFinish
            XLog.Debug(npc.."猫猫获得完赛分了")
            table.insert(listCat, score)
            scoreDictionaryCat[npc] = score
        elseif self._campDictionary[npc] == 2 then
            self._scoreMouseCal = self._scoreList[npc]
            self._scoreMouseCal = self._scoreMouseCal + self._scoreMouseFinish
            XLog.Debug("老鼠分数"..self._scoreMouseCal)
            self._scoreList[npc] =self._scoreMouseCal
            XLog.Debug(npc.."鼠鼠获得完赛分了")
            table.insert(listMouse, score)
            scoreDictionaryMouse[npc] = score
        end
    end
    local rankCat = self:Sort(listCat, scoreDictionaryCat)       --猫阵营排名字典
    local rankMouse = self:Sort(listMouse, scoreDictionaryMouse) --鼠阵营排名字典
    local hasDuplicatesCat = self:HasDuplicates(rankCat, 1)      --猫阵营是否有并列第1
    local hasDuplicatesMouse = self:HasDuplicates(rankMouse, 1)  --鼠阵营是否有并列第1

    for npc, player in pairs(self._playerIdDictionary) do
        --通用传值
        if (self._statusDictionary[npc] == 2) or (self._statusDictionary[npc] == 3) then
            self._proxy:SetFightResultCustomData(player, 3, 0)                    --如果掉线或退出，则分数为0
        else
            self._proxy:SetFightResultCustomData(player, 3, self._scoreList[npc]) --任意阵营，单局内分数 Score = 3
        end
        --猫阵营传值
        if self._campDictionary[npc] == 1 then
            if self._liveCount == 0 then
                self._proxy:SetFightResultCustomData(player, 2, 1) --单局内胜利的阵营 1猫阵营 2鼠阵营 WinCamp = 2 这里是将阵营传值给2 确定哪个阵营为获胜方
                if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 and self._proxy:CheckNpc(npc) then
                    self._proxy:SettlePlayer(npc, true)
                end
            else
                self._proxy:SetFightResultCustomData(player, 2, 2) --单局内胜利的阵营 1猫阵营 2鼠阵营 WinCamp = 2 这里是将阵营传值给2 确定哪个阵营为获胜方
                if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 and self._proxy:CheckNpc(npc) then
                    self._proxy:SettlePlayer(npc, false)
                end
            end
            self._proxy:SetFightResultCustomData(player, 1, 1)                                --单局内玩家所在的阵营 1猫阵营 2鼠阵营 Camp = 1
            self._proxy:SetFightResultCustomData(player, 13, rankCat[npc])                    --任意阵营，结算的排名 Rank = 13
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Scan)
            --********此次猫猫新增技能传值--标注位置和道具箱
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.CheckPosition)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.PutCatchMouse)
            --********此次猫猫新增道具传值--饮料 捕鼠夹 冲刺 固定扫描 钩锁 渔网
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.DrinkJuice)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.FastSpeed)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.LaunchHook)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.LaunchFishnet)
            --*********第3期新增技能传值
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.PaceTrack)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.AnimalAim)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Shock)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ImproveTeamSpeed)

            XLog.Debug(npc .. "这只猫使用了" .. self._scanCount[npc] .. "次扫描技能")
            local isMvp = 0
            if rankCat[npc] == 1 and not hasDuplicatesCat then
                if self._scoreList[npc] ~= 0 and self._statusDictionary[npc] == 1 then
                    isMvp = 1
                    XLog.Debug("这只猫的分数是:", self._scoreList[npc], "获得了MVP")
                end
            end
            if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 then
                self._proxy:ApplyMagic(npc, npc, EFFECTS.FinishUi, 1) -- “游戏结束”UI
                self._proxy:ApplyMagic(npc, npc, EFFECTS.FinishSound, 1) -- 游戏结束音效
            end
            self._proxy:SetFightResultCustomData(player, 14, isMvp) --任意阵营，是否是 Mvp 0否 1是 IsMvp = 14

            if self._catchCount[npc] == self._mouseCount then
                self._proxy:SetFightResultCustomData(player, 4, 1) --猫阵营，单局内是否抓捕所有敌对阵营 0否 1是 IsCatchAllMouse = 4
            else
                self._proxy:SetFightResultCustomData(player, 4, 0)
            end
            self._proxy:SetFightResultCustomData(player, 5, self._catchCount[npc]) --猫阵营，单局内抓捕老鼠玩家的次数(淘汰玩家次数) CatchMouseCount = 5
            --鼠阵营传值
        elseif self._campDictionary[npc] == 2 then
            if self._liveCount == 0 then
                self._proxy:SetFightResultCustomData(player, 2, 1) --单局内胜利的阵营 1猫阵营 2鼠阵营 WinCamp = 2
                if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 then
                    self._proxy:SettlePlayer(npc, false)
                end
            else
                self._proxy:SetFightResultCustomData(player, 2, 2) --单局内胜利的阵营 1猫阵营 2鼠阵营 WinCamp = 2
                if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 then
                    self._proxy:SettlePlayer(npc, true)
                end
            end
            self._proxy:SetFightResultCustomData(player, 1, 2)                            --单局内玩家所在的阵营 1猫阵营 2鼠阵营 Camp = 1
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ShapeShift)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.InvisibleBody)
            self._proxy:SetFightResultCustomData(player, 13, rankMouse[npc])              --任意阵营，结算的排名 Rank = 13
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Perspective)
            self._proxy:SetFightResultCustomData(player, 12, self._liveTimeList[npc])     --鼠阵营，单局内用于结算的存活时间 SettleSurviveTime = 12
            --*************此次鼠鼠新增技能传值
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ImproveTeamSpeed)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.TransportBeacon)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.ItemBox)
            --*********鼠鼠得新道具
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.DrinkJuice)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.FastSpeed)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.LaunchMissile)
            --*********第3期新增技能传值
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.InkBomb)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Phantom)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Shield)
            self:SetSkillResultCustomData(player, npc, SKILL_STATS.Banana)
            local isAlive = 0
            if self._isCaughtDictionary[npc] == 1 then
                isAlive = 0
            else
                isAlive = 1
            end
            if self._statusDictionary[npc] ~= 2 and self._statusDictionary[npc] ~= 4 then
                self._proxy:ApplyMagic(npc, npc, EFFECTS.FinishUi, 1) -- “游戏结束”UI
                self._proxy:ApplyMagic(npc, npc, EFFECTS.FinishSound, 1) -- 游戏结束音效
            end
            self._proxy:SetFightResultCustomData(player, 11, isAlive) --鼠阵营，单局内是否存活到结束 0否 1是 IsSurvive = 11

            local isMvp = 0
            if rankMouse[npc] == 1 and not hasDuplicatesMouse then
                if self._scoreList[npc] ~= 0 and self._liveCount ~= 0 and self._statusDictionary[npc] == 1 then
                    isMvp = 1
                end
            end
            self._proxy:SetFightResultCustomData(player, 14, isMvp) --任意阵营，是否是 Mvp 0否 1是 IsMvp = 14
        else
            XLog.Debug("结算时出现不明生物" .. npc)
        end
    end
    self._timer:Schedule(RULES.SettleDelaySeconds, self._proxy, self._proxy.FinishFight, nil) -- 通知所有客户端开始结算表演
end

-- 脚本终止
function XLevelScript1041:Terminate()

end

return XLevelScript1041
