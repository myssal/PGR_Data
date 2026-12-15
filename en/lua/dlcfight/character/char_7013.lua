--v3
-- 卡厄斯 2.0/DLC：红字组的表侧事件只负责触发与资格 Gate；跨动作状态、领域 UUID 与 UI 收口由此脚本统一管理。
---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")

---@class XChar7013 : XHaru2CharBase
---@field _chaosCombatExitHandled boolean
---@field _chaosCombatExitDowngradePending boolean
---@field _chaosCombatExitDowngradePlaying boolean
---@field _chaosCombatExitDowngradeExited boolean
---@field _chaosWasBackstage boolean
local XChar7013 = XDlcScriptManager.RegCharScript(7013, "XChar7013", Base)

-- 与7013状态树“通过PlaceId获取Npc的UUID”求值器保持一致，不另选玩家锁定目标。
local CHAOS_APPROACH_TARGET_PLACE_ID = 110000006
local CHAOS_APPROACH_DISTANCE = 5
local CHAOS_APPROACH_DISTANCE_TOLERANCE = 0.5
local CHAOS_APPROACH_ARRIVAL_TOLERANCE = 0.25
local CHAOS_APPROACH_TARGET_REFRESH_DISTANCE = 0.75
local CHAOS_APPROACH_STUCK_SECONDS = 2
local CHAOS_APPROACH_TIMEOUT_SECONDS = 15
local CHAOS_APPROACH_POINT_ANGLES = { 0, 30, -30, 60, -60, 90, -90 }

local CHAOS_STAGE_ONE_BUFF = 7013992
local CHAOS_STAGE_TWO_BUFF = 7013993
local CHAOS_STAGE_SIX_BUFF = 7013994
-- UI 控件跟随实际阶段 Buff；不是新的阶段判定源。
local CHAOS_STAGE_UI_MAGIC_IDS = {
    [1] = 7013997,
    [2] = 7013998,
    [6] = 7013999,
}
-- Animator Controller：BaseLayer=0 供一翅使用，Layer1=1 供二/六翅使用。
local CHAOS_STAGE_ONE_ANIMATOR_LAYER = 0
local CHAOS_ADVANCED_STAGE_ANIMATOR_LAYER = 1
-- 入场技能球：沿用现有的第一层红/蓝单球效果；不要改用旧 AddSkillBall，
-- 因为卡厄斯的按钮条件读取新版 SkillBallChargeComponent。
local CHAOS_INITIAL_RED_BALL_MAGIC_ID = 7013985
local CHAOS_INITIAL_BLUE_BALL_MAGIC_ID = 7013986
local CHAOS_INITIAL_SKILL_BALL_COUNT = 8
local CHAOS_TWO_WING_FIRST_BALL3_SKILL_GROUP = 701315 -- Skill32：本局首次二翅 Ball3
local CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP = 701325 -- Skill34：首次后所有二翅 Ball3
local CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID = 7013503 -- Skill32 的 AOYI3 动作
local CHAOS_UI_BLOCK_BUFF = 7013978
local CHAOS_FIELD_MISSILE_ID = 701310209
local CHAOS_FIELD_LAUNCH_ID = 701310209
-- 一阶攻核心（7013701）斩杀领域：逻辑命中与视觉表现必须分成独立实例，不能复用一阶大招的701310209。
local CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID = 701370117
local CHAOS_ATTACK_CORE_FIELD_LOGIC_LAUNCH_ID = 701370117
local CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID = 701370118
local CHAOS_ATTACK_CORE_FIELD_VISUAL_LAUNCH_ID = 701370118
local CHAOS_ATTACK_CORE_FIELD_DAMAGE_MAGIC_ID = 7013646
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID = 7013882
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_THRESHOLD_PERMYRIAD = 500
-- 攻核心斩杀领域的7013882累计到该值后主动回收；仅统计该领域仍存活期间的斩杀真实伤害。
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_DAMAGE_LIMIT = 1000000
-- 7013702 的 Doppelganger 帧事件生成的可攻击魂体模板；阵营 2 使其作为玩家卡厄斯的敌对目标。
local CHAOS_DOPPELGANGER_TEMPLATE_ID = 7014
local CHAOS_DOPPELGANGER_CAMP = 2
-- 效果7013709在【效果】页填Duration=-1后，导表自动包装为AddBuff；必须由原怪施加给魂体，才会将魂体承伤转回原怪。
local CHAOS_DOPPELGANGER_DAMAGE_TRANSFER_MAGIC_ID = 7013709
-- 魂体专用状态 Buff：由卡厄斯施加给新生成的 7014 魂体；魂体 DestroyNpc 时随实例自然回收。
local CHAOS_DOPPELGANGER_BUFF_MAGIC_IDS = {
    7013995,
    7013996,
}
-- 灵魂浮空测试：215的HoverTime在子弹编辑中设6秒；220用独立时钟刷新有限顿帧3秒。
local CHAOS_SOUL_ACTION_ID = 7013702
local CHAOS_SOUL_MARK_BUFF = 7013996
local CHAOS_SOUL_HIT_MISSILE_ID = 701370215
local CHAOS_SOUL_HIT_LAUNCH_ID = 701399901
local CHAOS_SOUL_HOLD_MISSILE_ID = 701370220
local CHAOS_SOUL_ARMOR_MAGIC_ID = 7013906 -- SuperArmor50，仅挡力度小于50的普通受击，不免伤。
local CHAOS_SOUL_HOLD_SECONDS = 3
local CHAOS_SOUL_AIR_WAIT_SECONDS = 3
local CHAOS_SOUL_PEAK_STABLE_SECONDS = 0.15
local CHAOS_SOUL_CONTROL_MAX_SECONDS = 16 -- 用Fight.Time兜底，不能随魂体自己的0倍率计时。
local CHAOS_CORE_CAMERA_ACTIONS = {
    [7013701] = true,
    [7013702] = true,
}
local CHAOS_ATTACK_CAMERA_LEFT_BUFF = 7013712
local CHAOS_ATTACK_CAMERA_RIGHT_BUFF = 7013713
local CHAOS_AI_MODE_BUFF = 7013921
-- 二阶大招附伤：Lua 仅在表侧 UltBuffCheck 时按资源C快照写入本次动作的档位 Buff。
-- 7013945~7013956 分别表示达到 30、60……360 点；子弹帧的实际时点和发射仍由表配置。
local CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID = 7013502
local CHAOS_TIER2_EXTRA_DAMAGE_ENERGY_ATTRIB = ENpcAttrib.CustomEnergyGroup3
local CHAOS_TIER2_EXTRA_DAMAGE_STEP = 30
local CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER = 12
local CHAOS_TIER2_EXTRA_DAMAGE_BUFF_FIRST_ID = 7013945
-- 能量属性均通过现有 ChangeAttribValue 效果结算；Lua 只负责阶段/次数等动态时机。
local CHAOS_RESOURCE_A_ATTRIB = ENpcAttrib.CustomEnergyGroup1
local CHAOS_RESOURCE_B_ATTRIB = ENpcAttrib.CustomEnergyGroup2
local CHAOS_RESOURCE_C_ATTRIB = ENpcAttrib.CustomEnergyGroup3
local CHAOS_CORE_COUNT_ATTRIB = ENpcAttrib.CustomEnergyGroup4
local CHAOS_EX_SKILL_POINT_ATTRIB = ENpcAttrib.ExSkillPoint
local CHAOS_STAGE_ONE_EX_SKILL_POINT_MAX = 130
local CHAOS_ADVANCED_STAGE_EX_SKILL_POINT_MAX = 150
local CHAOS_RESOURCE_MAX = 360
local CHAOS_CORE_COUNT_MAX = 1
local CHAOS_CORE_COUNT_GRANT_MAGIC_ID = 7013940
local CHAOS_RESOURCE_A_CLEAR_MAGIC_ID = 7013937
local CHAOS_RESOURCE_B_CLEAR_MAGIC_ID = 7013938
local CHAOS_RESOURCE_C_CLEAR_MAGIC_ID = 7013939
local CHAOS_SIX_WING_TICK_COST_MAGIC_ID = 7013934
local CHAOS_SIX_WING_TICK_RESOURCE_C_MAGIC_ID = 7013961
-- 攻/闪核心奖励仅由当前源表 Magic 帧触发；不再按资源A分档，也不在Lua重复加奖励。
local CHAOS_TIER2_CORE1_ACTION_ID = 7013704
local CHAOS_TIER2_CORE2_ACTION_ID = 7013705
local CHAOS_TIER2_CORE_FX_MISSILE_ID = 701370410
local CHAOS_TIER2_CORE_FX_CHECK_DELAY = 1 -- 主线114072的延迟；不等于固定1秒销毁。
-- 配合表内核心1的抗打断值98，核心2保持打断优先级99，
-- 使 LinkCoreSkill 能以普通 CastAction 承接；仍保留释放条件与长按普攻检查。
local CHAOS_TIER2_CORE2_INTERRUPT_PRIORITY = 99
local CHAOS_TIER2_CORE2_RESOURCE_STEP = 60
local CHAOS_TIER2_CORE2_MAX_COUNT = 6
local CHAOS_TIER2_CORE2_MISSILE_FIRST_ID = 701370503
local CHAOS_SIX_WING_DOWNGRADE_ACTION_ID = 7013707
local CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID = 7013803
local CHAOS_SIX_WING_DRAIN_INTERVAL = 0.1
local CHAOS_SIX_WING_BALLS_PER_LAYER = 3
-- DLC球种按实际扣球效果区分，不按主线技能名称判断：RED消蓝球，YELLOW消红球。
local CHAOS_SIX_WING_BALL_LAYER = 1
local CHAOS_SIX_WING_BALL_ACTION_COSTS = {
    [7013204] = { ballType = 2, count = 1 }, -- RED12
    [7013205] = { ballType = 2, count = 2 }, -- RED22
    [7013206] = { ballType = 2, count = 3 }, -- RED32
    [7013307] = { ballType = 1, count = 1 }, -- YELLOW13
    [7013308] = { ballType = 1, count = 2 }, -- YELLOW23
    [7013309] = { ballType = 1, count = 3 }, -- YELLOW33
}
-- 二翅黄球连消：沿用原生Skill22输入缓存、条件与CastMagicIds扣球。
-- 输入窗口按主线20FPS的RunFrame>2且<=8判断；0.35秒标记来自表侧事件，不能只查一次。
local CHAOS_YELLOW_COMBO_ACTIONS = {
    [7013304] = { count = 1, eventId = 701330409 },
    [7013305] = { count = 2, eventId = 701330509 },
    [7013306] = { count = 3, eventId = 701330609 },
}
local CHAOS_YELLOW_COMBO_MISSILES = {
    [1] = { 701330402, 701330403 },
    [2] = { 701330502, 701330503 },
    [3] = { 701330602, 701330604 },
}
local CHAOS_YELLOW_COMBO_SKILL_GROUP = 701323
local CHAOS_YELLOW_COMBO_BALL_TYPE = 1 -- DLC黄球按钮实际使用一号层红球。
local CHAOS_YELLOW_COMBO_SOURCE_FPS = 20
-- 用变身技能量1替代主线第二球层的Key=4目标球：数值范围固定为0~4。
local CHAOS_SECOND_BALL_LAYER_ATTRIB = ENpcAttrib.TransformSkillEnergy1
local CHAOS_SECOND_BALL_LAYER_MAX_COUNT = 4
-- 特殊球前三段：原始逻辑帧窗口内刷新Npc时间截止点，窗口关闭后额外保留0.3秒。
-- 普通标记Buff只传递释放资格；时间与清理由Lua负责，不自动施放、不建立第四段回首段分支。
local CHAOS_SPECIAL_BALL_COMBO_FPS = 20
local CHAOS_SPECIAL_BALL_COMBO_KEEP_SECONDS = 0.3
local CHAOS_SPECIAL_BALL_COMBO_ACTIONS = {
    [7013401] = { firstFrame = 15, endFrame = 18, nextActionId = 7013402, buffId = 7013883 },
    [7013402] = { firstFrame = 9, endFrame = 12, nextActionId = 7013403, buffId = 7013884 },
    [7013403] = { firstFrame = 17, endFrame = 19, nextActionId = 7013404, buffId = 7013885 },
}
local CHAOS_SPECIAL_BALL_COMBO_BUFFS = { 7013883, 7013884, 7013885 }
local CHAOS_DOWNGRADE_RESOURCE_B_COST_MAGIC_ID = 7013935
local CHAOS_DOWNGRADE_RESOURCE_A_REFUND_MAGIC_ID = 7013936
local CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF = 7013976
local CHAOS_SPECIAL_ATTACK_LINK_SELF_JOINT = "Bip001RHand"
local CHAOS_SPECIAL_ATTACK_LINK_TARGET_JOINT = "HitCase"
local CHAOS_SPECIAL_ATTACK_LINK_EFFECT = "FxMb1TifaAttack13Line"
-- 当前主线114019由蓝1/2/3共用：右手连首目标，再以连续曲线穿过后续目标。
-- 首线使用双点Link；后半段通过新Proxy一次传入完整敌人列表，不包含自身。
local CHAOS_BLUE_LINK_ACTIONS = {
    [7013101] = true,
    [7013102] = true,
    [7013103] = true,
}
local CHAOS_BLUE_LINK_MAX_COUNT = 8
local CHAOS_BLUE_LINK_MAX_DISTANCE = 20
-- 主线CheckBehaviorTarget：通用行为免疫，以及按释放者阵营生效的行为免疫。
local CHAOS_BLUE_LINK_BEHAVIOR_IMMUNE_FLAG = 11
local CHAOS_BLUE_LINK_CAMP_IMMUNE_FLAGS = {
    { camp = 1, flag = 12 },
    { camp = 2, flag = 13 },
    { camp = 4, flag = 14 },
    { camp = 8, flag = 15 },
}
local CHAOS_BLUE3_LINK_SELF_JOINT = "Bip001RHand"
local CHAOS_BLUE3_LINK_TARGET_JOINT = "Bip001"
local CHAOS_BLUE3_FIRST_LINK_EFFECT = "FxR3ChaosAttack21Ling02"
local CHAOS_BLUE3_CHAIN_LINK_EFFECT = "FxR3ChaosAttack21Ling"
local CHAOS_BLUE_LINK_CURVATURE = 0.3
local CHAOS_BLUE_LINK_ROOT_HEIGHT = 1
local CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID = 701310317
-- 7013975 由动作帧添加为技能Buff；窗口内持续刷新方向资格，退出窗口即清理。
-- 左右取未经过镜头旋转的二维输入；只有完全无输入才使用中间标记。
local CHAOS_SPECIAL_ATTACK_SOURCE_ACTION_ID = 7013004
local CHAOS_SPECIAL_ATTACK_WINDOW_BUFF = 7013975
local CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID = 7013007
local CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID = 7013008
local CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID = 7013009
local CHAOS_SPECIAL_ATTACK_CENTER_BUFF = 7013965
local CHAOS_SPECIAL_ATTACK_RIGHT_BUFF = 7013964
local CHAOS_SPECIAL_ATTACK_LEFT_BUFF = 7013963
local CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS = {
    CHAOS_SPECIAL_ATTACK_LEFT_BUFF,
    CHAOS_SPECIAL_ATTACK_RIGHT_BUFF,
    CHAOS_SPECIAL_ATTACK_CENTER_BUFF,
}
local CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY = 5

-- 对应【操作键】SkillGroupList[1..3]整列的实际技能组 ID；Lua 不能传列表下标。
-- 空单元格不在这里写入，阶段切换时保留该操作键的当前组，不能传 0 让输入组件自行回退候选队列。
local CHAOS_STAGE_SKILL_GROUPS = {
    [1] = {
        { ENpcOperationKey.Attack, 701301 },                     -- Attack1
        { ENpcOperationKey.Dodge, 701302 },                      -- Dodge1
        { ENpcOperationKey.Ball1, 701305 },                      -- Skill2
        { ENpcOperationKey.Ball2, 701303 },                      -- Skill1
        { ENpcOperationKey.Ball3, 701306 },                      -- Skill3
        { ENpcOperationKey.ExSkill, 701307 },                    -- SuperSkill1
        { ENpcOperationKey.Haru2BreakPursuitStartSkill, 701311 },-- PosieBreakSkill
        { ENpcOperationKey.Haru2PowerTimeStartSkill, 701312 },   -- PowerTimeSkill
    },
    [2] = {
        { ENpcOperationKey.Attack, 701317 },                     -- Attack2
        { ENpcOperationKey.Dodge, 701319 },                      -- Dodge2
        { ENpcOperationKey.Ball1, 701323 },                      -- Skill22
        { ENpcOperationKey.Ball2, 701321 },                      -- Skill12
        { ENpcOperationKey.Ball3, CHAOS_TWO_WING_FIRST_BALL3_SKILL_GROUP }, -- Skill32 / Skill34 由首次释放状态决定
        { ENpcOperationKey.ExSkill, 701308 },                    -- SuperSkill2
    },
    [6] = {
        { ENpcOperationKey.Attack, 701318 },                     -- Attack3
        { ENpcOperationKey.Dodge, 701320 },                      -- Dodge3
        { ENpcOperationKey.Ball1, 701324 },                      -- Skill23
        { ENpcOperationKey.Ball2, 701322 },                      -- Skill13
        { ENpcOperationKey.Ball3, 701316 },                      -- Skill33
        { ENpcOperationKey.ExSkill, 701308 },                    -- SuperSkill2（操作键 SkillGroupList[3]）
    },
}

-- 以下是由已被 E 列资格 Buff Gate 的帧事件写入的本次动作状态；均必须在动作退出和角色生命周期结束时收口。
local CHAOS_TRANSIENT_BUFFS = {
    7013872, -- 二翅核心增伤状态
    7013873, -- SS 主动超算标记
    7013874, -- SS 离场落雷标记
    7013875, -- SS3 QTE 增伤标记
    7013877, -- 斩杀执行标记
    7013878, -- 二翅资源转换标记
    7013880, -- S5 双拉本次标记
    7013945, -- 二阶大招附伤资格：资源C达到30
    7013946, -- 二阶大招附伤资格：资源C达到60
    7013947, -- 二阶大招附伤资格：资源C达到90
    7013948, -- 二阶大招附伤资格：资源C达到120
    7013949, -- 二阶大招附伤资格：资源C达到150
    7013950, -- 二阶大招附伤资格：资源C达到180
    7013951, -- 二阶大招附伤资格：资源C达到210
    7013952, -- 二阶大招附伤资格：资源C达到240
    7013953, -- 二阶大招附伤资格：资源C达到270
    7013954, -- 二阶大招附伤资格：资源C达到300
    7013955, -- 二阶大招附伤资格：资源C达到330
    7013956, -- 二阶大招附伤资格：资源C达到360
}

local CHAOS_SPECIAL_ATTACK_LINK_ACTIONS = {
    [7013007] = true,
    [7013008] = true,
    [7013009] = true,
}

function XChar7013:ScriptInit(isGainControl)
    -- 短时移动任务不跨脚本/主控重建保存；恢复后的Tick会按当前目标重新选点。
    self:ClearChaosApproachTask()
    self._chaosCombatExitHandled = false
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self._chaosWasBackstage = false
    -- 单机短时表现不跨脚本/主控重建恢复；只回收当前角色名下的旧410。
    self:ClearChaosTier2CoreFx(true)
    self._chaosAiModeActive = false
    -- 短时玩家输入不跨主控交接恢复；不继承旧输入、结算或临时优先级。
    self:ClearChaosYellowCombo()
    -- 仅在本次战斗脚本生命周期初始化；二翅首次 Ball3 成功启动后，本局后续二翅均使用 Skill34。
    self._chaosTwoWingFirstBall3Consumed = false
    self._chaosStateTreeSwitchResolved = false
    self._chaosStateTreeSwitch = nil
    -- 接口已接入的客户端先禁用树，等小队归属和出生初始化完成后再交接。
    local switchTree = self:GetChaosStateTreeSwitch()
    if switchTree then switchTree(self._proxy, self._uuid, false) end
    Base.ScriptInit(self, isGainControl)
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:GrantChaosInitialSkillBalls()
    self:EnsureChaosEnergyCapacities()
    self:EnsureChaosSecondBallLayerCapacity()
    -- 初始阶段固定是一翅；先收敛一次，随后阶段 Buff 刷新会再次按实际阶段校正。
    self:EnsureChaosExSkillPointCapacity(1)
    self._chaosStage = nil
    self._chaosSixWingDrainElapsed = 0
    self._chaosSixWingConsumedBallCount = 0
    self._chaosSixWingBallConsumeSnapshot = nil
    self._chaosSixWingDowngradeRequested = false
    -- 镜头资格是本端本次动作状态；初始化/重新获得控制时不继承旧标志。
    self:ClearChaosAttackCameraBranch()
    self._chaosFieldMissileUuid = nil
    self._chaosAttackCoreLogicFieldUuid = nil
    self._chaosAttackCoreVisualFieldUuid = nil
    self:ClearChaosDoppelganger()
    self._chaosSpecialAttackLinkId = nil
    self._isChaosUltimateUiBlocked = false
    -- 7013004 的抗打断优先级为 4；三个派生动作默认优先级为 0，
    -- 因此需在角色生命周期内提高到 5，才可由 CastAction 正常接管普攻4。
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID, CHAOS_TIER2_CORE2_INTERRUPT_PRIORITY)
    -- 卡厄斯入场默认一阶段；阶段 Buff 是翅膀与操作键的唯一状态源。
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
    -- 出生UI不依赖阶段Buff事件派发或Kind查询刷新时机；默认一翅直接同步一次。
    -- 后续RefreshChaosStageState仍按实际阶段校正，已有目标Buff时不会重复施加。
    self:SyncChaosStageUi(1)
    -- 即便添加事件在初始化之后才派发，也先做一次幂等同步。
    self:RefreshChaosStageState()
    self:GrantChaosInitialStageTestEnergy()
end

---角色出生时补满第一层红、蓝球；镜像转本地控制再次进入 ScriptInit 时不重复补球。
function XChar7013:GrantChaosInitialSkillBalls()
    if self._chaosInitialSkillBallsGranted then
        return
    end

    self._chaosInitialSkillBallsGranted = true
    for _ = 1, CHAOS_INITIAL_SKILL_BALL_COUNT do
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_INITIAL_RED_BALL_MAGIC_ID, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_INITIAL_BLUE_BALL_MAGIC_ID, 1, 0, 1)
    end
end

---将各能量最大值收敛到角色设计值；只调整上限，不重置当前战斗内的资源。
function XChar7013:EnsureChaosEnergyCapacities()
    local capacities = {
        { CHAOS_RESOURCE_A_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_RESOURCE_B_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_RESOURCE_C_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_CORE_COUNT_ATTRIB, CHAOS_CORE_COUNT_MAX },
    }
    for _, capacity in ipairs(capacities) do
        local attribType, expectedMax = capacity[1], capacity[2]
        local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, attribType) or 0
        local maxDelta = expectedMax - currentMax
        if maxDelta ~= 0 then
            self._proxy:AddNpcAttribAdditive(self._uuid, attribType, maxDelta, 0)
            -- 下调上限时立即令当前值按新上限收敛；上调时为零变化。
            self._proxy:ChangeAttribValue(self._uuid, attribType, 0, 0)
        end
    end
end

---SP 上限随翅膀阶段变化：一翅130，二/六翅150。
---上限变化只用当前最大值补差；下调时以零变化触发当前值按新上限收敛。
function XChar7013:EnsureChaosExSkillPointCapacity(stage)
    local expectedMax = stage == 1
        and CHAOS_STAGE_ONE_EX_SKILL_POINT_MAX
        or CHAOS_ADVANCED_STAGE_EX_SKILL_POINT_MAX
    local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB) or 0
    local maxDelta = expectedMax - currentMax
    if maxDelta == 0 then
        return
    end

    self._proxy:AddNpcAttribAdditive(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB, maxDelta, 0)
    self._proxy:ChangeAttribValue(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB, 0, 0)
end

---测试用：仅角色首次以一翅出生时，将 SP 补到当前上限；资源A不再测试补满。
---不放入阶段刷新，避免二/六翅降回一翅时重复回满；核心次数仍由一翅阶段逻辑正常授予。
function XChar7013:GrantChaosInitialStageTestEnergy()
    if self._chaosInitialStageTestEnergyFilled then
        return
    end

    self._chaosInitialStageTestEnergyFilled = true
    local attributes = {
        CHAOS_EX_SKILL_POINT_ATTRIB,
    }
    for _, attribType in ipairs(attributes) do
        local currentValue = self._proxy:GetNpcAttribValue(self._uuid, attribType) or 0
        local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, attribType) or 0
        local delta = maxValue - currentValue
        if delta ~= 0 then
            self._proxy:ChangeAttribValue(self._uuid, attribType, delta, 0)
        end
    end
end

---第二球层不再使用主线的实体Key=4球，改由148属性保存0~4层数。
---按当前最大值补差，避免脚本重新初始化时重复叠加上限，也不重置战斗中已积累的层数。
function XChar7013:EnsureChaosSecondBallLayerCapacity()
    local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local maxDelta = CHAOS_SECOND_BALL_LAYER_MAX_COUNT - currentMax
    if maxDelta ~= 0 then
        self._proxy:AddNpcAttribAdditive(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, maxDelta, 0)
    end
end

---主动降格：固定扣资源B；消耗当前148中的至多4层，并按实际消耗层数返资源A。
function XChar7013:ConvertChaosSecondBallLayerOnDowngrade()
    local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local removeCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(currentCount)))

    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_DOWNGRADE_RESOURCE_B_COST_MAGIC_ID, 1)
    if removeCount <= 0 then
        return
    end

    self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, -removeCount, 0)
    for _ = 1, removeCount do
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_DOWNGRADE_RESOURCE_A_REFUND_MAGIC_ID, 1)
    end
end

---仅清理阶段离场后不应跨阶段保留的数值资源；核心次数由进入一翅时重新授予。
function XChar7013:ClearChaosResourceEnergies(clearSecondBallLayer)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_B_CLEAR_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_C_CLEAR_MAGIC_ID, 1)
    if clearSecondBallLayer then
        local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
        local removeCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(currentCount)))
        if removeCount > 0 then
            self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, -removeCount, 0)
        end
    end
end

---二翅核心2：资源A决定附伤次数，资源B决定弹型；先快照，再清空资源B。
function XChar7013:ConvertChaosTier2Core2Resource()
    local resourceA = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_A_ATTRIB) or 0
    local resourceB = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_B_ATTRIB) or 0
    local aCount = math.min(CHAOS_TIER2_CORE2_MAX_COUNT,
        math.max(0, math.floor(resourceA / CHAOS_TIER2_CORE2_RESOURCE_STEP)))
    local bTier = math.min(CHAOS_TIER2_CORE2_MAX_COUNT,
        math.max(0, math.floor(resourceB / CHAOS_TIER2_CORE2_RESOURCE_STEP)))
    local fireCount = math.min(aCount, bTier)

    if fireCount > 0 then
        local missileId = CHAOS_TIER2_CORE2_MISSILE_FIRST_ID + bTier
        for _ = 1, fireCount do
            self._proxy:LaunchMissile(self._uuid, self._uuid, missileId, missileId, 1)
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_B_CLEAR_MAGIC_ID, 1)
end

function XChar7013:InitializeChaosSixWingSecondBallLayer()
    local resourceA = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_A_ATTRIB) or 0
    local targetCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(resourceA / 90)))
    local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local delta = targetCount - math.floor(currentCount)
    if delta ~= 0 then
        self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, delta, 0)
    end
    -- 主线先用A生成特殊球，再清A；不能使用会同时清B/C的总清理。
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
    self._chaosSixWingConsumedBallCount = 0
    self._chaosSixWingBallConsumeSnapshot = nil
    self._chaosSixWingDrainElapsed = 0
    self._chaosSixWingDowngradeRequested = false
end

---Before同步发生在本次CastMagics扣球前，只记录球数，不提前补特殊球。
function XChar7013:CaptureChaosSixWingBallConsume(skillActionId, launcherId)
    if launcherId ~= self._uuid then
        return
    end
    -- 自身新动作不能继承上次未收到After的快照。
    self._chaosSixWingBallConsumeSnapshot = nil
    if self._chaosStage ~= 6 then
        return
    end
    local cost = CHAOS_SIX_WING_BALL_ACTION_COSTS[skillActionId]
    if not cost then
        return
    end
    self._chaosSixWingBallConsumeSnapshot = {
        skillActionId = skillActionId,
        ballType = cost.ballType,
        maxConsumeCount = cost.count,
        beforeCount = self._proxy:GetChargeSkillBallCount(
            self._uuid, CHAOS_SIX_WING_BALL_LAYER, cost.ballType) or 0,
    }
end

---After在本次CastMagics结算后回读球数；每实际累计3消补1层148，最多4层。
function XChar7013:TryAccumulateChaosSixWingBall(skillActionId, launcherId)
    if launcherId ~= self._uuid then
        return
    end
    local snapshot = self._chaosSixWingBallConsumeSnapshot
    if not snapshot or snapshot.skillActionId ~= skillActionId then
        return
    end
    -- 先消费快照，防止重复After或补能量回调重入时再次结算。
    self._chaosSixWingBallConsumeSnapshot = nil
    if self._chaosStage ~= 6 then
        return
    end
    local currentCount = self._proxy:GetChargeSkillBallCount(
        self._uuid, CHAOS_SIX_WING_BALL_LAYER, snapshot.ballType) or 0
    local consumedCount = math.min(snapshot.maxConsumeCount,
        math.max(0, snapshot.beforeCount - currentCount))
    if consumedCount <= 0 then
        return
    end
    self._chaosSixWingConsumedBallCount = (self._chaosSixWingConsumedBallCount or 0) + consumedCount
    local addCount = math.floor(self._chaosSixWingConsumedBallCount / CHAOS_SIX_WING_BALLS_PER_LAYER)
    self._chaosSixWingConsumedBallCount = self._chaosSixWingConsumedBallCount % CHAOS_SIX_WING_BALLS_PER_LAYER
    if addCount > 0 then
        self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, addCount, 0)
    end
end

function XChar7013:ClearChaosSpecialBallCombo()
    self._chaosSpecialBallCombo = nil
    if not self._proxy:CheckActorExist(self._uuid) then return end
    for _, buffId in ipairs(CHAOS_SPECIAL_BALL_COMBO_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

---实际起手后才开始维护，失败的Cast请求不会生产或消费连段资格。
function XChar7013:BeginChaosSpecialBallCombo(skillActionId, launcherId)
    if launcherId ~= self._uuid then return end
    self:ClearChaosSpecialBallCombo()
    local config = CHAOS_SPECIAL_BALL_COMBO_ACTIONS[skillActionId]
    if not config or self._chaosStage ~= 6
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
    self._chaosSpecialBallCombo = { actionId = skillActionId, config = config }
end

function XChar7013:UpdateChaosSpecialBallCombo()
    local state = self._chaosSpecialBallCombo
    if not state then return end
    if self._chaosStage ~= 6 or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, state.actionId) then
        self:ClearChaosSpecialBallCombo()
        return
    end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasTime then return end
    local now = self._proxy:GetNpcTime(self._uuid)
    local config = state.config
    local frame = math.floor(elapsed * CHAOS_SPECIAL_BALL_COMBO_FPS + 0.00001)
    if frame >= config.firstFrame and frame < config.endFrame then
        state.deadline = now + CHAOS_SPECIAL_BALL_COMBO_KEEP_SECONDS
    end
    if state.deadline and now < state.deadline then
        if not self._proxy:CheckBuffByKind(self._uuid, config.buffId) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, config.buffId, 1)
        end
    elseif state.deadline then
        self:ClearChaosSpecialBallCombo()
    end
end

function XChar7013:ClearChaosYellowCombo()
    self._chaosYellowCombo = nil
    self._chaosYellowComboCarry = nil
    self._chaosYellowComboPopping = nil
end

function XChar7013:CanProcessChaosYellowCombo()
    return self._chaosStage == 2
        and self._proxy:GetLocalPlayerNpcId() == self._uuid
        and not self._proxy:IsNpcBackState(self._uuid)
        and not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:GetSkillGroupByOperationKey(self._uuid, ENpcOperationKey.Ball1)
            == CHAOS_YELLOW_COMBO_SKILL_GROUP
end

---Before处于本次CastMagicIds扣球前；仅原生缓存接续时传递上一招的合法连消记录。
function XChar7013:BeginChaosYellowCombo(skillActionId, launcherId)
    if launcherId ~= self._uuid then return end
    local config = CHAOS_YELLOW_COMBO_ACTIONS[skillActionId]
    local previous = self._chaosYellowComboPopping
    self._chaosYellowComboCarry = nil
    self._chaosYellowCombo = nil
    if not config or not self:CanProcessChaosYellowCombo() then return end
    if previous and not previous.claimed and previous.pending and previous.pending.count == config.count then
        previous.claimed = true
        self._chaosYellowComboCarry = {
            actionId = skillActionId,
            count = previous.pending.count,
            beforeCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0,
        }
    end
    self._chaosYellowCombo = {
        actionId = skillActionId,
        lastHitId = self._proxy:GetSkillGroupLastHitId(self._uuid, CHAOS_YELLOW_COMBO_SKILL_GROUP),
        markerReady = false,
    }
end

---只在新动作确实成功起手且实际扣球数量吻合时发配对补伤；不额外扣球、加能量。
function XChar7013:FinishChaosYellowCombo(skillActionId, launcherId, targetId)
    if launcherId ~= self._uuid then return end
    local carry = self._chaosYellowComboCarry
    self._chaosYellowComboCarry = nil -- 发射可能重入事件，必须先消费本次记录。
    if not carry or carry.actionId ~= skillActionId or not self:CanProcessChaosYellowCombo() then return end
    local afterCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0
    if carry.beforeCount - afterCount ~= carry.count then return end
    -- 无有效Npc时用自身作发射参照，仍由同一Launch表计算前偏/朝向；
    -- 不用FromPos接口（当前实现不消费完整出生参数），也不把时间或偏移抄到Lua。
    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) or self._proxy:IsNpcDead(targetId) then
        targetId = self._uuid
    end
    for _, missileId in ipairs(CHAOS_YELLOW_COMBO_MISSILES[carry.count]) do
        local ok, success, missileUuid = pcall(function()
            return self._proxy:LaunchMissile(self._uuid, targetId, missileId, missileId, 1)
        end)
        if not ok or not success or not missileUuid or missileUuid <= 0 then
            -- 缺运行模板/资源异常不重试已结算的补伤，避免已成功的第一枚重复伤害。
            XLog.Warning("[ChaosYellowCombo] 追加弹创建失败，MissileId=" .. tostring(missileId)
                .. "，需要检查运行发射模板/异常：" .. tostring(success))
        end
    end
end

---轮询SkillGroup真实HitId而不是Hold，区分起手输入、持续长按及窗口内的新按下。
function XChar7013:UpdateChaosYellowCombo()
    local state = self._chaosYellowCombo
    if not state then return end
    if not self:CanProcessChaosYellowCombo()
        or not self._proxy:CheckNpcCurrentAction(self._uuid, state.actionId) then
        self:ClearChaosYellowCombo()
        return
    end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasTime then return end
    local frame = math.floor(elapsed * CHAOS_YELLOW_COMBO_SOURCE_FPS + 0.00001)
    if frame > 8 then
        state.pending = nil
        state.closed = true
        return
    end
    local hitId = self._proxy:GetSkillGroupLastHitId(self._uuid, CHAOS_YELLOW_COMBO_SKILL_GROUP)
    if hitId ~= state.lastHitId then
        state.lastHitId = hitId
        if not state.pending and not state.closed and frame > 2 and hitId and hitId >= 0 then
            local count = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0
            count = math.min(3, math.max(0, math.floor(count)))
            if count > 0 then state.pending = { count = count, hitId = hitId } end
        elseif state.pending and hitId ~= state.pending.hitId then
            -- 后续其他输入替换了缓存；不能拿第一条的档位给新输入结算。
            state.pending = nil
            state.closed = true
        end
    end
    if not state.markerReady or not state.pending or state.closed then return end
    local actionId = 7013303 + state.pending.count
    local hasSource, _, antiPriority = self._proxy:TryGetActionPriority(self._uuid, state.actionId)
    local hasNext, priority = self._proxy:TryGetActionPriority(self._uuid, actionId)
    if not hasSource or not hasNext then return end
    -- 只在本次消费缓存的同步调用内允许目标黄球接续；所有Condition/显式禁止仍由原生裁决。
    -- 立即恢复真实旧值，不把三招永久提高优先级，也不强制Abort/伪造新按键。
    self._proxy:SetActionPriority(self._uuid, actionId, math.max(priority, antiPriority + 1))
    self._chaosYellowComboPopping = state
    local ok, result = pcall(function() return self._proxy:PopInputCache(self._uuid) end)
    self._chaosYellowComboPopping = nil
    self._proxy:SetActionPriority(self._uuid, actionId, priority)
    if not ok then
        self:ClearChaosYellowCombo()
        XLog.Warning("[ChaosYellowCombo] 消费输入缓存失败：" .. tostring(result))
    elseif self._chaosYellowCombo == state and result then
        -- 缓存实际执行了其他输出或动作未成功启动，不能留下记录等待以后误补伤。
        state.pending = nil
        state.closed = true
    end
end

function XChar7013:MarkChaosYellowCombo(skillActionId, keyFrameId)
    local config = CHAOS_YELLOW_COMBO_ACTIONS[skillActionId]
    local state = self._chaosYellowCombo
    if not config or not state or state.actionId ~= skillActionId
        or keyFrameId ~= config.eventId or not self:CanProcessChaosYellowCombo()
        or not self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then return end
    state.markerReady = true
    -- 不在Keyframe.Run/AbortOccupy内部切动作；下一次Update消费，规避同步重入。
end

---真正退后台才清领域/退六翅；留场AI不退阶，不在换人/动作退出栈内切动画层。
---@return boolean isBackstage 本次更新是否仍在后台
function XChar7013:UpdateChaosBackgroundRetreat()
    if not self._proxy:CheckActorExist(self._uuid) then
        self._chaosWasBackstage = false
        return false
    end
    local isBackstage = self._proxy:IsNpcBackState(self._uuid)
    if not isBackstage then
        self._chaosWasBackstage = false
        return false
    end

    if not self._chaosWasBackstage then
        self._chaosWasBackstage = true
        -- 也覆盖没有经过SwitchChar的真正退后台；仅删除当前角色的三枚领域模板。
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
    end
    if not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_SIX_BUFF) then
        -- 换出重置与正常降格补偿分开；普通球不动，SP仅由一翅上限收敛。
        self:ClearChaosResourceEnergies(true)
        self._chaosSixWingConsumedBallCount = 0
        self._chaosSixWingBallConsumeSnapshot = nil
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
        -- 事件派发延后时也按实际阶段Buff同步；不直接伪造_chaosStage。
        self:RefreshChaosStageState()
    end
    return true
end

function XChar7013:UpdateChaosSixWingResourceDrain(dt)
    if self._chaosStage ~= 6 or self._chaosSixWingDowngradeRequested
        or self._proxy:IsNpcBackState(self._uuid) then
        return
    end
    self._chaosSixWingDrainElapsed = self._chaosSixWingDrainElapsed + dt
    while self._chaosSixWingDrainElapsed >= CHAOS_SIX_WING_DRAIN_INTERVAL do
        self._chaosSixWingDrainElapsed = self._chaosSixWingDrainElapsed - CHAOS_SIX_WING_DRAIN_INTERVAL
        local resourceB = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_B_ATTRIB) or 0
        if resourceB <= 0 then
            self._chaosSixWingDowngradeRequested = true
            local castSuccess = self._proxy:CastAction(self._uuid, CHAOS_SIX_WING_DOWNGRADE_ACTION_ID)
            -- 当前动作不可打断时，7013707无法起手，不能让六翅状态永久卡住。
            -- 兜底只切阶段；正常可起手时仍由7013707在0.5秒帧执行7013993。
            if not castSuccess then
                self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_TWO_BUFF, 1)
            end
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_SIX_WING_TICK_COST_MAGIC_ID, 1)
        -- 每次六翅倒计时扣B时同步结算C；增量由效果7013961配置，不在Lua写死。
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_SIX_WING_TICK_RESOURCE_C_MAGIC_ID, 1)
    end
end

---脱战只尝试一次关卡降格；不在世界事件栈重入Cast，不抢占六翅正常降格入口。
---@return boolean processing 是否应暂停本次六翅扣能和自动降格检查
function XChar7013:UpdateChaosCombatExitDowngrade()
    if not self._chaosCombatExitDowngradePending and not self._chaosCombatExitDowngradePlaying then
        return false
    end
    if not self._proxy:CheckActorExist(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid)
        or self._chaosStage ~= 2 and self._chaosStage ~= 6 then
        self._chaosCombatExitDowngradePending = false
        self._chaosCombatExitDowngradePlaying = false
        self._chaosCombatExitDowngradeExited = false
        return false
    end
    if self._chaosCombatExitDowngradePlaying then
        if self._chaosCombatExitDowngradeExited then
            -- 起手成功但未执行退阶帧就退出时，也不能留在二/六翅；避开动作退出栈切动画层。
            self._chaosCombatExitDowngradePlaying = false
            self._chaosCombatExitDowngradeExited = false
            self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
        end
        return true
    end
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = true
    self._chaosCombatExitDowngradeExited = false
    local castSuccess = self._proxy:CastAction(self._uuid, CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID)
    if not castSuccess then
        self._chaosCombatExitDowngradePlaying = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
    end
    -- 成功时由701380303的0.55秒Magic帧退一阶，不调用7013707或主动降格能量补偿。
    return true
end

function XChar7013:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.CombatStateChange)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAIDisable, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAIReset, self._uuid)
end

local function ChaosApproachDistanceXZ(a, b)
    local dx, dz = a.x - b.x, a.z - b.z
    return math.sqrt(dx * dx + dz * dz)
end

function XChar7013:ClearChaosApproachTask()
    local task = self._chaosApproachTask
    self._chaosApproachTask = nil
    if task and task.MoveIssued and self._proxy:CheckActorExist(self._uuid)
        and self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
        -- 只回收本任务发出的移动命令，不打断技能，也不停止玩家摇杆移动。
        self._proxy:NpcStopMove(self._uuid)
    end
end

function XChar7013:FinishChaosApproachTask(contextId, status, reason)
    local task = self._chaosApproachTask
    self._chaosApproachLastResult = {
        Status = status, Reason = reason, TargetUUID = task and task.TargetUUID,
        Point = task and task.Point,
    }
    self:ClearChaosApproachTask()
    -- contextId只在本次同步派发内有效，绝不保存到Update或延时回调中使用。
    self._proxy:SetStateTreeTaskContext(contextId, status)
end

function XChar7013:CanRunChaosApproachTask()
    return self._proxy:CheckActorExist(self._uuid)
        and not self._proxy:IsNpcDead(self._uuid)
        and not self._proxy:IsNpcBackState(self._uuid)
        and self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        and (not self.AI or (self.AI.Enable and self.AI.FightStateTree.Enable))
        and not self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        and not self._proxy:CheckNpcOnAir(self._uuid)
end

---先试角色这一侧的5米点；受墙体/导航投影影响时，再尝试邻近侧向点。
---普通MoveTo不会复杂绕障；投影失败仍可能返回原点，因此到达/受阻必须另行检测。
function XChar7013:SelectChaosApproachPoint(selfPos, targetPos)
    local dx, dz = selfPos.x - targetPos.x, selfPos.z - targetPos.z
    local length = math.sqrt(dx * dx + dz * dz)
    if length < 0.0001 then dx, dz, length = 0, 1, 1 end
    dx, dz = dx / length, dz / length
    local best, bestDistance
    for _, angle in ipairs(CHAOS_APPROACH_POINT_ANGLES) do
        local rad = math.rad(angle)
        local cos, sin = math.cos(rad), math.sin(rad)
        local candidate = {
            x = targetPos.x + (dx * cos - dz * sin) * CHAOS_APPROACH_DISTANCE,
            y = selfPos.y,
            z = targetPos.z + (dx * sin + dz * cos) * CHAOS_APPROACH_DISTANCE,
        }
        local point = self._proxy:FindReachableNavMeshNearPoint(
            self._uuid, candidate, 1, 0.5, { x = 1, y = 3, z = 1 })
        local targetDistance = ChaosApproachDistanceXZ(point, targetPos)
        if math.abs(targetDistance - CHAOS_APPROACH_DISTANCE) <= CHAOS_APPROACH_DISTANCE_TOLERANCE
            and math.abs(point.y - selfPos.y) <= 2 then
            local distance = ChaosApproachDistanceXZ(point, selfPos)
            if not bestDistance or distance < bestDistance then
                best, bestDistance = { x = point.x, y = point.y, z = point.z }, distance
            end
        end
    end
    return best
end

function XChar7013:BeginChaosApproachTask(contextId)
    self:ClearChaosApproachTask()
    if not self:CanRunChaosApproachTask() then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "角色不可移动或已转为手操")
        return
    end
    local targetUUID = self._proxy:GetNpcUUID(CHAOS_APPROACH_TARGET_PLACE_ID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckActorExist(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "目标不存在或已死亡")
        return
    end
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(targetUUID)
    if math.abs(ChaosApproachDistanceXZ(selfPos, targetPos) - CHAOS_APPROACH_DISTANCE)
        <= CHAOS_APPROACH_DISTANCE_TOLERANCE then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Succeeded, "已处于目标5米附近")
        return
    end
    local point = self:SelectChaosApproachPoint(selfPos, targetPos)
    if not point then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "没有符合距离的选点")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    self._chaosApproachTask = {
        TargetUUID = targetUUID, Point = point,
        TargetPosition = { x = targetPos.x, y = targetPos.y, z = targetPos.z },
        ProgressPosition = { x = selfPos.x, y = selfPos.y, z = selfPos.z },
        StartedAt = now, LastProgressAt = now, MoveIssued = true,
    }
    self._proxy:NpcMoveTo(self._uuid, point, ENpcMoveType.Run)
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
end

function XChar7013:TickChaosApproachTask(contextId)
    local task = self._chaosApproachTask
    if not task then
        -- 树恢复/重新获得控制后，Enter不一定重放；按当前状态重新开始，不复用旧contextId。
        self:BeginChaosApproachTask(contextId)
        return
    end
    if not self:CanRunChaosApproachTask() then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "移动任务被角色状态中断")
        return
    end
    local targetUUID = self._proxy:GetNpcUUID(CHAOS_APPROACH_TARGET_PLACE_ID)
    if targetUUID ~= task.TargetUUID or not self._proxy:CheckActorExist(task.TargetUUID)
        or self._proxy:IsNpcDead(task.TargetUUID) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "目标丢失或已更换")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(task.TargetUUID)
    local inDistance = math.abs(ChaosApproachDistanceXZ(selfPos, targetPos) - CHAOS_APPROACH_DISTANCE)
        <= CHAOS_APPROACH_DISTANCE_TOLERANCE
    if inDistance and ChaosApproachDistanceXZ(selfPos, task.Point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Succeeded, "已到达选点")
        return
    end
    if now - task.StartedAt >= CHAOS_APPROACH_TIMEOUT_SECONDS then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "本次接近超时，返回重选")
        return
    end
    if ChaosApproachDistanceXZ(selfPos, task.ProgressPosition) >= 0.1 then
        task.ProgressPosition = { x = selfPos.x, y = selfPos.y, z = selfPos.z }
        task.LastProgressAt = now
    elseif now - task.LastProgressAt >= CHAOS_APPROACH_STUCK_SECONDS then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "持续受阻，返回重选")
        return
    end
    if ChaosApproachDistanceXZ(targetPos, task.TargetPosition) >= CHAOS_APPROACH_TARGET_REFRESH_DISTANCE
        or (not inDistance and ChaosApproachDistanceXZ(selfPos, task.Point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE) then
        local point = self:SelectChaosApproachPoint(selfPos, targetPos)
        if not point then
            self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "目标移动后没有符合距离的选点")
            return
        end
        task.Point = point
        task.TargetPosition = { x = targetPos.x, y = targetPos.y, z = targetPos.z }
        self._proxy:NpcMoveTo(self._uuid, point, ENpcMoveType.Run)
    end
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
end

function XChar7013:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then return end
    if eventName == "ChaosApproachEnter" then
        self:BeginChaosApproachTask(contextId)
    elseif eventName == "ChaosApproachTick" then
        self:TickChaosApproachTask(contextId)
    elseif eventName == "ChaosApproachExit" or eventName == "ChaosApproachCompleted" then
        self:ClearChaosApproachTask()
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName)
    end
end

function XChar7013:OnAiDisable(npcUUID, source, reason)
    Base.OnAiDisable(self, npcUUID, source, reason)
    if npcUUID == self._uuid then self:ClearChaosApproachTask() end
end

function XChar7013:OnAiReset(npcUUID, source, reason)
    Base.OnAiReset(self, npcUUID, source, reason)
    if npcUUID == self._uuid then self:ClearChaosApproachTask() end
end

---方向Buff为普通标记；生命周期严格跟随动作托管的7013975，不跨窗口保留。
function XChar7013:ClearChaosSpecialAttackDirectionBuffs()
    if not self._proxy:CheckActorExist(self._uuid) then
        return
    end
    for _, buffId in ipairs(CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

---不要求按住普攻：点击和预输入也消费当前方向资格，而不是靠Lua主动施放来绕过条件。
function XChar7013:RefreshChaosSpecialAttackDirectionBuff()
    if not self._proxy:CheckActorExist(self._uuid) then
        return
    end
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosSpecialAttackDirectionBuffs()
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_SPECIAL_ATTACK_WINDOW_BUFF) then
        self:ClearChaosSpecialAttackDirectionBuffs()
        return
    end

    -- 有效玩家上下文下false表示零输入；有前后输入(x=0,y非0)不归入中间。
    local hasInput, axis = self._proxy:TryGetQueryStickAxisWithoutCamera()
    local axisX = hasInput and axis and axis.x or 0
    local axisY = hasInput and axis and axis.y or 0
    local directionBuffId = nil
    local targetActionId = nil
    if not hasInput or (axisX == 0 and axisY == 0) then
        directionBuffId = CHAOS_SPECIAL_ATTACK_CENTER_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID
    elseif axisX < 0 then
        directionBuffId = CHAOS_SPECIAL_ATTACK_LEFT_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID
    elseif axisX > 0 then
        directionBuffId = CHAOS_SPECIAL_ATTACK_RIGHT_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID
    end

    -- 仅在方向改变、Buff被外部移除或初次进入窗口时添加；不每帧重建实例。
    for _, buffId in ipairs(CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS) do
        if buffId ~= directionBuffId and self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
    if directionBuffId and not self._proxy:CheckBuffByKind(self._uuid, directionBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, directionBuffId, 1)
    end
    return targetActionId
end

---保留原先普攻4长按自动派生；正常Cast仍检查目标NPC条件及来源Timing14。
function XChar7013:UpdateChaosSpecialAttackInput()
    local targetActionId = self:RefreshChaosSpecialAttackDirectionBuff()
    if not targetActionId or not self._proxy:IsKeyHold(ENpcOperationKey.Attack)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_SPECIAL_ATTACK_SOURCE_ACTION_ID) then
        return
    end
    self._proxy:CastAction(self._uuid, targetActionId)
end

---7013704 的 LinkCoreSkill 帧到达时，只有本地玩家仍按住普攻才派生 7013705。
---保持普通 CastAction：目标 Action 自身的可释放条件、死亡与中断裁决仍由底层处理。
function XChar7013:TryCastChaosTier2Core2(skillActionId)
    if skillActionId ~= CHAOS_TIER2_CORE1_ACTION_ID
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE1_ACTION_ID)
        or not self._proxy:IsKeyHold(ENpcOperationKey.Attack) then
        return
    end

    self._proxy:CastAction(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID)
end

function XChar7013:ClearChaosTier2CoreFx(recoverOwnedMissiles)
    local state = self._chaosTier2CoreFx
    -- 先解除持有，避免销毁子弹的同步回调再次操作同一个实例。
    self._chaosTier2CoreFx = nil
    local shouldRecover = recoverOwnedMissiles
    if state and state.missileUuid and self._proxy:CheckActorExist(state.missileUuid) then
        local ok, removed = pcall(self._proxy.DestroyMissileByUUID, self._proxy, state.missileUuid)
        if not ok then
            XLog.Warning("[ChaosTier2CoreFx] 回收表现弹异常: " .. tostring(removed))
        end
        shouldRecover = shouldRecover or not ok or not removed
    end
    if shouldRecover then
        -- 精确UUID不可用或重初始化时才兜底；该接口只删除自身Children里的同模板。
        local ok, err = pcall(self._proxy.RemoveCurrentNpcMissileByTemplateId,
            self._proxy, CHAOS_TIER2_CORE_FX_MISSILE_ID)
        if not ok then XLog.Warning("[ChaosTier2CoreFx] 自身表现弹兜底回收异常: " .. tostring(err)) end
    end
end

function XChar7013:StartChaosTier2CoreFx(skillActionId)
    if skillActionId ~= CHAOS_TIER2_CORE1_ACTION_ID
        or not self._proxy:CheckActorExist(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE1_ACTION_ID) then
        return
    end
    -- 同次起手事件重复派发不能叠加第二枚表现弹。
    if self._chaosTier2CoreFx then return end
    self:ClearChaosTier2CoreFx(true)
    local ok, launched, missileUuid = pcall(self._proxy.LaunchMissile, self._proxy,
        self._uuid, self._uuid, CHAOS_TIER2_CORE_FX_MISSILE_ID, CHAOS_TIER2_CORE_FX_MISSILE_ID, 1)
    if not ok or not launched or not missileUuid or missileUuid <= 0 then
        XLog.Warning("[ChaosTier2CoreFx] 701370410创建失败，请核对运行中的子弹/发射模板: "
            .. tostring(ok and missileUuid or launched))
        self:ClearChaosTier2CoreFx(true)
        return
    end
    self._chaosTier2CoreFx = {
        missileUuid = missileUuid,
        checkAt = self._proxy:GetFightTime() + CHAOS_TIER2_CORE_FX_CHECK_DELAY,
        checked = false,
        pendingFirstExit = false,
    }
end

function XChar7013:UpdateChaosTier2CoreFx()
    local state = self._chaosTier2CoreFx
    if not state then return end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid) then
        self:ClearChaosTier2CoreFx()
        return
    end
    if not self._proxy:CheckActorExist(state.missileUuid) then
        -- 模板5秒自然寿命或外部回收已完成，不再把不存在的UUID当活跃表现。
        self._chaosTier2CoreFx = nil
        return
    end
    local inSecondAction = self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID)
    if state.pendingFirstExit then
        -- 普通CastAction派生也会先Abort首段；等切技栈结束后核真实的新Action。
        if not inSecondAction then
            self:ClearChaosTier2CoreFx()
            return
        end
        state.pendingFirstExit = false
    end
    if not state.checked and self._proxy:GetFightTime() >= state.checkAt then
        state.checked = true
        -- 源114072为PrefixRoot一次检查。DLC CheckCanCastSkill不检查当前Action完成，
        -- 不可用它在第二段尚未结束时误删；已承接第二段由退出回调兜底清理。
        if not inSecondAction then self:ClearChaosTier2CoreFx() end
    end
end

function XChar7013:ClearChaosAttackCameraBranch()
    self._isChaosAttackCameraActive = false
    self._chaosAttackCameraTargetUuid = nil
    self._chaosAttackCameraBranchBuff = nil
    if not self._uuid or not self._proxy:CheckNpc(self._uuid) then
        return
    end
    for _, kind in ipairs({ CHAOS_ATTACK_CAMERA_LEFT_BUFF, CHAOS_ATTACK_CAMERA_RIGHT_BUFF }) do
        if self._proxy:CheckBuffByKind(self._uuid, kind) then
            self._proxy:RemoveBuff(self._uuid, kind)
        end
    end
end

function XChar7013:ClearChaosSpecialAttackLink()
    local linkId = self._chaosSpecialAttackLinkId
    if linkId and linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
    end
    self._chaosSpecialAttackLinkId = nil
end

function XChar7013:CreateChaosSpecialAttackLink()
    self:ClearChaosSpecialAttackLink()

    local targetUuid = self._proxy:GetFightTargetId(self._uuid)
    if targetUuid == 0 or not self._proxy:CheckNpc(targetUuid) or self._proxy:IsNpcDead(targetUuid) then
        return
    end

    local linkId = self._proxy:AddLink(
        self._uuid,
        self._uuid,
        targetUuid,
        CHAOS_SPECIAL_ATTACK_LINK_SELF_JOINT,
        CHAOS_SPECIAL_ATTACK_LINK_TARGET_JOINT,
        CHAOS_SPECIAL_ATTACK_LINK_EFFECT,
        true
    )
    if linkId and linkId > 0 then
        self._chaosSpecialAttackLinkId = linkId
    end
end

function XChar7013:ClearChaosBlueFirstLink()
    local linkId = self._chaosBlueFirstLinkId
    self._chaosBlueFirstLinkId = nil
    if linkId and linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
    end
end

---资源寿命结束或有效目标不足两个时，C#会回收曲线；Lua只剔除已回收的ID。
function XChar7013:PruneChaosBlueCurveLinks()
    local linkIds = self._chaosBlueCurveLinkIds
    if not linkIds then return end
    for index = #linkIds, 1, -1 do
        if not self._proxy:CheckLink(linkIds[index]) then
            table.remove(linkIds, index)
        end
    end
    if #linkIds == 0 then self._chaosBlueCurveLinkIds = nil end
end

---中断／换出／死亡／Terminate完整清理；正常动作结束和0.65秒事件只清首线。
function XChar7013:ClearChaosBlue3Links()
    self:ClearChaosBlueFirstLink()
    if self._chaosBlueCurveLinkIds then
        for _, linkId in ipairs(self._chaosBlueCurveLinkIds) do
            self._proxy:RemoveLink(self._uuid, linkId)
        end
    end
    self._chaosBlueCurveLinkIds = nil
end

---补主线行为免疫资格；OnlyBehaviorByMaster未接通，不以NPC模板特判代替。
function XChar7013:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp)
    if not targetUuid or targetUuid == 0 or targetUuid == self._uuid
        or not self._proxy:CheckNpc(targetUuid) or self._proxy:IsNpcDead(targetUuid) then
        return false
    end
    if self._proxy:CheckNpcFlagOptimise(targetUuid, CHAOS_BLUE_LINK_BEHAVIOR_IMMUNE_FLAG) then
        return false
    end
    for _, config in ipairs(CHAOS_BLUE_LINK_CAMP_IMMUNE_FLAGS) do
        -- Camp是位掩码；不依赖额外bit库，兼容Lua53和LuaJIT。
        if math.floor(launcherCamp / config.camp) % 2 == 1
            and self._proxy:CheckNpcFlagOptimise(targetUuid, config.flag) then
            return false
        end
    end
    return true
end

---保留原生范围/角度/后台/Kind筛选；剔除免疫目标后必须重算最近连锁，而非只删旧8项。
function XChar7013:GetChaosBlueLinkTargets()
    if not self._proxy:CheckNpc(self._uuid) then return {} end
    local launcherCamp = self._proxy:GetNpcCamp(self._uuid)
    local npcList = self._proxy:DoGetChainNpcList(self._uuid, 2, 120, nil, nil,
        CHAOS_BLUE_LINK_MAX_COUNT, CHAOS_BLUE_LINK_MAX_DISTANCE) or {}
    local targets = {}
    local needsRebuild = false
    for _, targetUuid in ipairs(npcList) do
        if self:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp) then
            targets[#targets + 1] = targetUuid
        else
            needsRebuild = true
        end
    end
    -- 原生前8项全部合格时，资格过滤不会改变这8项的贪心连锁结果。
    if not needsRebuild then return targets end

    local allNpcs = self._proxy:GetNpcList() or {}
    if #allNpcs == 0 then return {} end
    local fullList = self._proxy:DoGetChainNpcList(self._uuid, 2, 120, nil, nil,
        #allNpcs, CHAOS_BLUE_LINK_MAX_DISTANCE) or {}
    local inRange = {}
    for _, targetUuid in ipairs(fullList) do inRange[targetUuid] = true end
    local candidates = {}
    -- 全量原生结果只作为范围集合；恢复Npc原遍历顺序以保留等距时的先遇到者。
    for _, targetUuid in ipairs(allNpcs) do
        if inRange[targetUuid] and self:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp) then
            candidates[#candidates + 1] = {
                uuid = targetUuid,
                position = self._proxy:GetNpcPosition(targetUuid),
            }
        end
    end
    targets = {}
    local currentPosition = self._proxy:GetNpcPosition(self._uuid)
    for _ = 1, CHAOS_BLUE_LINK_MAX_COUNT do
        local nearestIndex
        local nearestDistanceSqr = math.huge
        for index, candidate in ipairs(candidates) do
            local dx = candidate.position.x - currentPosition.x
            local dz = candidate.position.z - currentPosition.z
            local distanceSqr = dx * dx + dz * dz
            if distanceSqr < nearestDistanceSqr then
                nearestIndex = index
                nearestDistanceSqr = distanceSqr
            end
        end
        if not nearestIndex then break end
        local nearest = table.remove(candidates, nearestIndex)
        targets[#targets + 1] = nearest.uuid
        currentPosition = nearest.position
    end
    return targets
end

---旧双点首线没有缺挂点回落；只读目标实际模型，缺失/未加载时跳过首线。
function XChar7013:HasChaosBlueFirstLinkTargetJoint(targetUuid)
    if not targetUuid or targetUuid == 0 then return false end
    local ok, hasJoint = pcall(function()
        local level = self._proxy.Level
        if not level then return false end
        local target = level:GetActor(targetUuid)
        if not target then return false end
        local joint = target:GetJointTransform(CHAOS_BLUE3_LINK_TARGET_JOINT, true)
        -- 访问GameObject也排除已销毁的Unity对象；异常只让首线失败，不阻断曲线。
        return joint ~= nil and joint.gameObject ~= nil
    end)
    return ok and hasJoint == true
end

---蓝1/2/3在表侧MosterLink时取连锁目标；120按当前Proxy的正面最大偏角参数传入。
---保留主干连锁顺序；无目标或单目标发备用表现弹，多目标创建首线和独立自然寿命曲线。
function XChar7013:CreateChaosBlue3Links(skillActionId)
    if not CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
        return
    end
    self:ClearChaosBlueFirstLink()
    self:PruneChaosBlueCurveLinks()

    local npcList = self:GetChaosBlueLinkTargets()
    -- 显式构造List<int>，避免依赖LuaTable到C#泛型列表的隐式转换。
    local targets = CS.System.Collections.Generic['List`1[System.Int32]']()
    for _, targetUuid in ipairs(npcList) do
        targets:Add(targetUuid)
    end
    if targets.Count <= 1 then
        -- 复用11002815备用表现弹，无目标也以自身为参照；3秒寿命和既有清理策略不变。
        self._proxy:LaunchMissile(self._uuid, self._uuid,
            CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID, CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID, 1)
        return
    end

    if self:HasChaosBlueFirstLinkTargetJoint(targets[0]) then
        local firstLinkId = self._proxy:AddLink(
            self._uuid,
            self._uuid,
            targets[0],
            CHAOS_BLUE3_LINK_SELF_JOINT,
            CHAOS_BLUE3_LINK_TARGET_JOINT,
            CHAOS_BLUE3_FIRST_LINK_EFFECT,
            true
        )
        if firstLinkId and firstLinkId > 0 then
            self._chaosBlueFirstLinkId = firstLinkId
        end
    end

    local curveLinkId = self._proxy:DoAddParagraphsCurveEffect(self._uuid,
        CHAOS_BLUE3_CHAIN_LINK_EFFECT, CHAOS_BLUE_LINK_CURVATURE, targets,
        CHAOS_BLUE3_LINK_TARGET_JOINT, CHAOS_BLUE_LINK_ROOT_HEIGHT, self._uuid)
    if curveLinkId and curveLinkId > 0 then
        self._chaosBlueCurveLinkIds = self._chaosBlueCurveLinkIds or {}
        table.insert(self._chaosBlueCurveLinkIds, curveLinkId)
    end
end

function XChar7013:IsChaosAttackCameraTargetValid(targetUuid)
    return targetUuid and targetUuid ~= 0 and targetUuid ~= self._uuid
        and self._proxy:CheckNpc(targetUuid) and not self._proxy:IsNpcDead(targetUuid)
end

function XChar7013:RefreshChaosAttackCameraBranch(targetUuid)
    -- Before 回调的目标尚未写进 Action；起手优先使用回调参数，后续逐帧读取战斗目标。
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        targetUuid = self._proxy:GetFightTargetId(self._uuid)
    end
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        targetUuid = self._chaosAttackCameraTargetUuid
    end
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        local _, lockTargetUuid = self._proxy:GetLockTarget()
        targetUuid = lockTargetUuid
    end

    local branchBuff = self._chaosAttackCameraBranchBuff
    if self:IsChaosAttackCameraTargetValid(targetUuid) then
        local selfPosition = self._proxy:GetNpcPosition(self._uuid)
        local targetPosition = self._proxy:GetNpcPosition(targetUuid)
        local cameraForward = self._proxy:GetCameraForwardDir()
        if selfPosition and targetPosition and cameraForward then
            local axisX = selfPosition.x - targetPosition.x
            local axisZ = selfPosition.z - targetPosition.z
            local cameraX, cameraZ = cameraForward.x, cameraForward.z
            if axisX * axisX + axisZ * axisZ > 0.000001
                and cameraX * cameraX + cameraZ * cameraZ > 0.000001 then
                -- 主线轴是“目标→自身”，yaw 从 +Z 向 +X 增长。
                -- sin(cameraYaw-axisYaw)<0 对应 180～360（象限3/2）；正好180也属左分支。
                local cross = cameraX * axisZ - cameraZ * axisX
                local dot = cameraX * axisX + cameraZ * axisZ
                if cross < 0 or (cross == 0 and dot < 0) then
                    branchBuff = CHAOS_ATTACK_CAMERA_LEFT_BUFF
                else
                    branchBuff = CHAOS_ATTACK_CAMERA_RIGHT_BUFF
                end
                self._chaosAttackCameraTargetUuid = targetUuid
            end
        end
    end
    -- 无有效目标/平面方向时，不凭默认角度0制造分支；已有采样仅在本次动作内保留。
    if not branchBuff then
        return
    end

    local otherBuff = branchBuff == CHAOS_ATTACK_CAMERA_LEFT_BUFF
        and CHAOS_ATTACK_CAMERA_RIGHT_BUFF or CHAOS_ATTACK_CAMERA_LEFT_BUFF
    if self._proxy:CheckBuffByKind(self._uuid, otherBuff) then
        self._proxy:RemoveBuff(self._uuid, otherBuff)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, branchBuff) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, branchBuff, 1, 0, 1)
        -- 模板未导出/未重载时只尝试一次，避免每帧重复报错；下一次攻核心再尝试。
        if not self._proxy:CheckBuffByKind(self._uuid, branchBuff) then
            self:ClearChaosAttackCameraBranch()
            return
        end
    end
    self._chaosAttackCameraBranchBuff = branchBuff
end

function XChar7013:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid then
        if skillActionId == CHAOS_TIER2_CORE1_ACTION_ID then
            self:ClearChaosTier2CoreFx(true)
        elseif skillActionId == CHAOS_TIER2_CORE2_ACTION_ID then
            if self._chaosTier2CoreFx then self._chaosTier2CoreFx.pendingFirstExit = false end
        elseif self._chaosTier2CoreFx then
            self:ClearChaosTier2CoreFx()
        end
    end
    self:TryConsumeChaosTwoWingFirstBall3(skillActionId, launcherId)
    self:CaptureChaosSixWingBallConsume(skillActionId, launcherId)
    self:BeginChaosYellowCombo(skillActionId, launcherId)

    -- 二阶大招起手保底清理旧领域/魂体；表侧0秒ChaosClearField再次调用也是幂等的。
    if launcherId == self._uuid and skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    end

    if launcherId ~= self._uuid or not CHAOS_CORE_CAMERA_ACTIONS[skillActionId] then
        return
    end
    self:ClearChaosAttackCameraBranch()
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 基类已注册 Before；此回调同步发生在 RunKeyframe(0) 之前，不能改用 After。
    self._isChaosAttackCameraActive = true
    self:RefreshChaosAttackCameraBranch(targetId)
end

function XChar7013:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    self:TryAccumulateChaosSixWingBall(skillActionId, launcherId)
    self:FinishChaosYellowCombo(skillActionId, launcherId, targetId)
    self:BeginChaosSpecialBallCombo(skillActionId, launcherId)
end

-- 兼容尚未接入状态树开关代理的客户端，不调用不存在的C#方法。
function XChar7013:GetChaosStateTreeSwitch()
    if not self._chaosStateTreeSwitchResolved then
        self._chaosStateTreeSwitchResolved = true
        local ok, switchTree = pcall(function() return self._proxy.SetNpcStateTreeEnabled end)
        if ok and switchTree then self._chaosStateTreeSwitch = switchTree end
    end
    return self._chaosStateTreeSwitch
end

function XChar7013:EnsureChaosAiModeBuff()
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_AI_MODE_BUFF) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_AI_MODE_BUFF, 1, 0, 1)
    end
end

function XChar7013:RefreshChaosStateTreeControl()
    if not self._proxy:CheckActorExist(self._uuid) then return end

    -- GetCharState返回int，必须与XDlcFightEnum中的Lua数字枚举比较，不能直接比较CS枚举userdata。
    -- 从所属小队查角色；未绑定Controller/尚未加入小队时按后台等待。
    local isStay = not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:GetCharState(self._uuid) == ECharState.Stay
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local hasTree = template and template.StateTreeId and template.StateTreeId > 0
    if not isStay or not hasTree then
        self:ClearChaosApproachTask()
        if self._chaosAiModeActive then
            self._chaosAiModeActive = false
            local switchTree = self:GetChaosStateTreeSwitch()
            if switchTree then switchTree(self._proxy, self._uuid, false) end
            self._proxy:NpcStopMove(self._uuid)
        end
        -- 7013921按设计保留，切回手操/后台均不移除。
        return
    end
    if self._chaosAiModeActive then return end

    -- 小队已有角色但PlayerNpc尚未确定时，GetCurChar可能抛错；此时不启用AI。
    local ready, currentNpc = pcall(function() return self._proxy:GetCurChar() end)
    if not ready or not currentNpc or currentNpc == 0 or not self._proxy:CheckActorExist(currentNpc) then return end
    if self._proxy:TryGetNpcSkillLifecycle(self._uuid) or self._proxy:CheckNpcOnAir(self._uuid)
        or not self._proxy:CheckCanCastSkill(self._uuid) then return end

    local switchTree = self:GetChaosStateTreeSwitch()
    if switchTree and not switchTree(self._proxy, self._uuid, true) then return end
    self._chaosAiModeActive = true
    self:EnsureChaosAiModeBuff()
end

function XChar7013:Update(dt)
    local isBackstage = self:UpdateChaosBackgroundRetreat()
    local combatExitDowngradeProcessing = self:UpdateChaosCombatExitDowngrade()
    self:RefreshChaosStateTreeControl()
    -- 在角色Update中刷新资格；原生输入/缓存仍由技能系统消费，不在Buff添加回调中重入Cast。
    self:UpdateChaosSpecialBallCombo()
    Base.Update(self, dt)
    self:UpdateChaosYellowCombo()
    self:UpdateChaosSpecialAttackInput()
    if not isBackstage and not combatExitDowngradeProcessing then
        self:UpdateChaosSixWingResourceDrain(dt)
    end
    self:PruneChaosBlueCurveLinks()
    self:UpdateChaosSoulHover()
    self:UpdateChaosTier2CoreFx()
    if not self._isChaosAttackCameraActive then
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or not (self._proxy:CheckNpcCurrentAction(self._uuid, 7013701)
            or self._proxy:CheckNpcCurrentAction(self._uuid, 7013702)) then
        self:ClearChaosAttackCameraBranch()
        return
    end
    -- 每帧更新，0秒机位和0.3秒震屏分别消费当时的资格，不把起手侧别冻结到动作结束。
    self:RefreshChaosAttackCameraBranch()
end

function XChar7013:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_WINDOW_BUFF then
        -- 只生产资格，不在AddBuff调用栈内切动作；同帧PopInputCache可立即读到标记。
        self:RefreshChaosSpecialAttackDirectionBuff()
    end
    if buffTableId == CHAOS_UI_BLOCK_BUFF then
        self:StartUltimateUiBlock()
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF then
        self:CreateChaosSpecialAttackLink()
    end
    if buffTableId == CHAOS_STAGE_ONE_BUFF or buffTableId == CHAOS_STAGE_TWO_BUFF or buffTableId == CHAOS_STAGE_SIX_BUFF then
        self:RefreshChaosStageState()
    end
end

function XChar7013:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_WINDOW_BUFF then
        self:ClearChaosSpecialAttackDirectionBuffs()
    end
    if buffTableId == CHAOS_UI_BLOCK_BUFF then
        self:EndUltimateUiBlock()
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF then
        self:ClearChaosSpecialAttackLink()
    end
    if buffTableId == CHAOS_STAGE_ONE_BUFF or buffTableId == CHAOS_STAGE_TWO_BUFF or buffTableId == CHAOS_STAGE_SIX_BUFF then
        self:RefreshChaosStageState()
    end
end

function XChar7013:SyncChaosStageUi(stage)
    local targetMagicId = CHAOS_STAGE_UI_MAGIC_IDS[stage]
    for _, magicId in pairs(CHAOS_STAGE_UI_MAGIC_IDS) do
        if magicId ~= targetMagicId and self._proxy:CheckBuffByKind(self._uuid, magicId) then
            self._proxy:RemoveBuff(self._uuid, magicId)
        end
    end
    if targetMagicId and not self._proxy:CheckBuffByKind(self._uuid, targetMagicId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, targetMagicId, 1)
    end
end

function XChar7013:RefreshChaosStageState()
    -- Cover 切换时旧 Buff 会先触发移除事件；没有任一阶段时保持上一帧状态，等待新阶段 Add 事件。
    local stage = nil
    if self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_SIX_BUFF) then
        stage = 6
    elseif self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_TWO_BUFF) then
        stage = 2
    elseif self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_ONE_BUFF) then
        stage = 1
    end
    if not stage then
        return
    end

    self:SyncChaosStageUi(stage)

    -- 阶段 Buff 是翅膀、操作键与动画层的唯一状态源。
    -- SetNpcAnimationLayer 在底层会在切层后重播当前动作；同层调用会被底层幂等忽略。
    local animatorLayer = stage == 1
        and CHAOS_STAGE_ONE_ANIMATOR_LAYER
        or CHAOS_ADVANCED_STAGE_ANIMATOR_LAYER
    self._proxy:SetNpcAnimationLayer(self._uuid, animatorLayer)

    self:EnsureChaosExSkillPointCapacity(stage)

    local previousStage = self._chaosStage
    self._chaosStage = stage
    if previousStage ~= stage then
        self._chaosSixWingBallConsumeSnapshot = nil
        self:ClearChaosYellowCombo()
        self:ClearChaosSpecialAttackDirectionBuffs()
        if stage == 1 then
            self._chaosCombatExitDowngradePending = false
            self._chaosCombatExitDowngradePlaying = false
            self._chaosCombatExitDowngradeExited = false
            -- 二大表侧切回一翅时清A；出生及一大进入二翅不在此结算。
            if previousStage == 2 or previousStage == 6 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
            end
            -- 重新进入一翅时恢复一次双核心资格；上限为1，重复事件不会叠加到两次。
            self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_CORE_COUNT_GRANT_MAGIC_ID, 1)
            self._chaosSixWingDrainElapsed = 0
            self._chaosSixWingDowngradeRequested = false
        elseif stage == 6 then
            self:InitializeChaosSixWingSecondBallLayer()
        else
            self._chaosSixWingDrainElapsed = 0
            self._chaosSixWingDowngradeRequested = false
        end
    end

    local groups = CHAOS_STAGE_SKILL_GROUPS[stage]
    for _, group in ipairs(groups) do
        local skillGroupId = group[2]
        if stage == 2 and group[1] == ENpcOperationKey.Ball3 and self._chaosTwoWingFirstBall3Consumed then
            skillGroupId = CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP
        end
        self._proxy:SetSkillGroup(self._uuid, group[1], skillGroupId)
    end
end

---二翅首次 Ball3 的动作已被输入层实际接受后，将下一次 Ball3 改为后续组。
---不能在按键按下时切换：条件失败、输入被拒绝或动作未成功启动时，仍应保留首次组。
function XChar7013:TryConsumeChaosTwoWingFirstBall3(skillActionId, launcherId)
    if launcherId ~= self._uuid
        or skillActionId ~= CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID
        or self._chaosTwoWingFirstBall3Consumed
        or not self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_TWO_BUFF) then
        return
    end

    self._chaosTwoWingFirstBall3Consumed = true
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP)
end

function XChar7013:StartUltimateUiBlock()
    if self._isChaosUltimateUiBlocked then
        return
    end
    self._isChaosUltimateUiBlocked = true
    self:ControlSkillExUI(true)
end

function XChar7013:EndUltimateUiBlock()
    if not self._isChaosUltimateUiBlocked then
        return
    end
    self._isChaosUltimateUiBlocked = false
    self:ControlSkillExUI(false)
end

function XChar7013:LaunchChaosField()
    -- 一阶大招可重复触发该事件；已有仍存活的领域时沿用实例，避免重复创建或重置其生命周期。
    if self._chaosFieldMissileUuid and self._proxy:CheckActorExist(self._chaosFieldMissileUuid) then
        return
    end
    self._chaosFieldMissileUuid = nil
    local success, missileUuid = self._proxy:LaunchMissile(self._uuid, self._uuid, CHAOS_FIELD_LAUNCH_ID, CHAOS_FIELD_MISSILE_ID, 1)
    if success and missileUuid then
        self._chaosFieldMissileUuid = missileUuid
    end
end

function XChar7013:ClearChaosField()
    if self._chaosFieldMissileUuid and self._proxy:CheckActorExist(self._chaosFieldMissileUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosFieldMissileUuid)
    end
    self._chaosFieldMissileUuid = nil
    -- UUID 在重连、脚本重载或异常中可能丢失，按模板只清当前角色的领域锚点作兜底。
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_FIELD_MISSILE_ID)
end

function XChar7013:ClearChaosAttackCoreField()
    self._chaosAttackCoreExecuteDamageTotal = 0
    if self._chaosAttackCoreLogicFieldUuid and self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosAttackCoreLogicFieldUuid)
    end
    if self._chaosAttackCoreVisualFieldUuid and self._proxy:CheckActorExist(self._chaosAttackCoreVisualFieldUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosAttackCoreVisualFieldUuid)
    end
    self._chaosAttackCoreLogicFieldUuid = nil
    self._chaosAttackCoreVisualFieldUuid = nil
    -- UUID 丢失时仅按模板清当前角色的攻核心领域，不触及一阶大招的701310209领域。
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID)
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID)
end

function XChar7013:LaunchChaosAttackCoreField()
    -- 对齐主线112025：每次启动前替换上一轮的逻辑领域与视觉领域。
    self:ClearChaosAttackCoreField()

    local logicSuccess, logicUuid = self._proxy:LaunchMissile(self._uuid, self._uuid,
        CHAOS_ATTACK_CORE_FIELD_LOGIC_LAUNCH_ID, CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID, 1)
    if logicSuccess and logicUuid then
        self._chaosAttackCoreLogicFieldUuid = logicUuid
    end

    local visualSuccess, visualUuid = self._proxy:LaunchMissile(self._uuid, self._uuid,
        CHAOS_ATTACK_CORE_FIELD_VISUAL_LAUNCH_ID, CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID, 1)
    if visualSuccess and visualUuid then
        self._chaosAttackCoreVisualFieldUuid = visualUuid
    end
end

function XChar7013:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical,
    skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical,
        skillActionId, magicTags, customValue, partId)

    -- 7013882由本领域命中后的5%阈值补刀触发；只在本轮逻辑领域仍存活时累计，避免混入其他同Magic调用。
    if launcherId == self._uuid and magicId == CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID
        and self._chaosAttackCoreLogicFieldUuid
        and self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid) then
        local executeDamage = tonumber(realDamage) or 0
        if executeDamage > 0 then
            self._chaosAttackCoreExecuteDamageTotal = (self._chaosAttackCoreExecuteDamageTotal or 0) + executeDamage
            if self._chaosAttackCoreExecuteDamageTotal >= CHAOS_ATTACK_CORE_FIELD_EXECUTE_DAMAGE_LIMIT then
                self:ClearChaosAttackCoreField()
            end
        end
        return
    end

    -- 专用DamageV3在结算伤害后才派发事件；只消费仍由当前角色持有的攻核心领域命中，避免伤及领域外残血单位。
    if launcherId ~= self._uuid or magicId ~= CHAOS_ATTACK_CORE_FIELD_DAMAGE_MAGIC_ID
        or not self._chaosAttackCoreLogicFieldUuid
        or not self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid)
        or targetId == self._uuid
        or not self._proxy:CheckActorExist(targetId)
        or self._proxy:IsNpcDead(targetId)
        or self._proxy:GetNpcCamp(targetId) == self._proxy:GetNpcCamp(self._uuid) then
        return
    end

    local currentLife = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
    local maxLife = self._proxy:GetNpcAttribMaxValue(targetId, ENpcAttrib.Life)
    if maxLife > 0 and currentLife * 10000 <= maxLife * CHAOS_ATTACK_CORE_FIELD_EXECUTE_THRESHOLD_PERMYRIAD then
        -- 3|100|0|500|0：最大生命5% + 100 的真实伤害，确保只补刀，不是无条件秒杀。
        self._proxy:ApplyMagic(self._uuid, targetId, CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID, 1)
    end
end

---停止刷新后，最后一次有限顿帧至多再保持0.1秒；不直接覆盖其他来源的时间倍率。
function XChar7013:StopChaosSoulHoldMissile(state)
    if state.holdMissileUuid then
        local ok, err = pcall(self._proxy.DestroyMissileByUUID, self._proxy, state.holdMissileUuid)
        if not ok then XLog.Warning("[ChaosSoul] 回收顿帧弹UUID异常：" .. tostring(err)) end
        state.holdMissileUuid = nil
    end
    -- UUID返回异常时仍按本角色唯一专用模板收口，不会删除普通伤害子弹。
    if self._proxy:CheckNpc(self._uuid) then
        local ok, err = pcall(self._proxy.RemoveCurrentNpcMissileByTemplateId,
            self._proxy, CHAOS_SOUL_HOLD_MISSILE_ID)
        if not ok then XLog.Warning("[ChaosSoul] 回收顿帧弹模板异常：" .. tostring(err)) end
    end
end

function XChar7013:ClearChaosSoulHover()
    local state = self._chaosSoulHover
    self._chaosSoulHover = nil -- 先取消待发任务，避免清理事件重入。
    if not state then return end
    self:StopChaosSoulHoldMissile(state)
    if state.ownedArmor and self._proxy:CheckNpc(state.uuid)
        and self._proxy:CheckBuffByKind(state.uuid, CHAOS_SOUL_ARMOR_MAGIC_ID) then
        self._proxy:RemoveBuff(state.uuid, CHAOS_SOUL_ARMOR_MAGIC_ID)
    end
end

function XChar7013:LaunchChaosSoulMissile(targetUuid, launchId, missileId)
    local ok, success, missileUuid = pcall(self._proxy.LaunchMissile, self._proxy,
        self._uuid, targetUuid, launchId, missileId, 1)
    if not ok or not success or not missileUuid or missileUuid <= 0 then
        XLog.Warning(string.format("[ChaosSoul] 子弹%d发射失败，目标=%s；请核对运行模板/导出。%s",
            missileId, tostring(targetUuid), ok and "" or tostring(success)))
        return nil -- 每次生成只尝试一次，不在Update中无限重发/刷异常。
    end
    return missileUuid
end

function XChar7013:BeginChaosSoulHover(uuid)
    self:ClearChaosSoulHover()
    if not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then return end
    local position = self._proxy:GetNpcPosition(uuid)
    if not position then return end
    local now = self._proxy:GetFightTime()
    self._chaosSoulHover = {
        uuid = uuid, spawnY = position.y, peakY = position.y, lastRiseTime = now,
        airDeadline = now + CHAOS_SOUL_AIR_WAIT_SECONDS,
        hardDeadline = now + CHAOS_SOUL_CONTROL_MAX_SECONDS,
        phase = "waitAir", ownedArmor = false,
    }
    -- 原表215在0.53秒发射，魂体0.6秒才生成；加完标记后补发，保持原帧时间不变。
    if not self:LaunchChaosSoulMissile(uuid, CHAOS_SOUL_HIT_LAUNCH_ID, CHAOS_SOUL_HIT_MISSILE_ID) then
        self:ClearChaosSoulHover()
    end
end

function XChar7013:UpdateChaosSoulHover()
    local state = self._chaosSoulHover
    if not state then return end
    local uuid = state.uuid
    if uuid ~= self._chaosDoppelgangerUuid or not self._proxy:CheckNpc(uuid)
        or self._proxy:IsNpcDead(uuid) then
        self:ClearChaosSoulHover()
        return
    end
    if not self._proxy:CheckBuffByKind(uuid, CHAOS_SOUL_MARK_BUFF) then
        self:ClearChaosSoulHover()
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid) then
        self:ClearChaosDoppelganger()
        return
    end
    local now = self._proxy:GetFightTime()
    if now >= state.hardDeadline then
        self:ClearChaosSoulHover()
        return
    end
    local onAir = self._proxy:CheckNpcOnAir(uuid)
    if state.phase == "waitAir" then
        local position = self._proxy:GetNpcPosition(uuid)
        if onAir and position and position.y > state.spawnY + 0.2
            and self._proxy:CheckBuffByKind(uuid, CHAOS_SOUL_MARK_BUFF) then
            -- 必须先真实升空再加霸体，否则也会挡掉215本身的力度10击飞。
            if not self._proxy:CheckBuffByKind(uuid, CHAOS_SOUL_ARMOR_MAGIC_ID) then
                local ok, err = pcall(self._proxy.ApplyMagic, self._proxy,
                    self._uuid, uuid, CHAOS_SOUL_ARMOR_MAGIC_ID, 1)
                state.ownedArmor = self._proxy:CheckBuffByKind(uuid, CHAOS_SOUL_ARMOR_MAGIC_ID)
                if not ok or not state.ownedArmor then
                    XLog.Warning("[ChaosSoul] 灵魂受击保护未生效，停止半空顿帧任务；" .. tostring(err))
                    self:ClearChaosSoulHover()
                    return
                end
            end
            state.phase = "waitPeak"
            state.peakY = position.y
            state.lastRiseTime = now
        elseif now >= state.airDeadline then
            XLog.Warning("[ChaosSoul] 未观察到灵魂升空，不施加半空顿帧；请检查215命中及受击资源。")
            self:ClearChaosSoulHover()
        end
        return
    end
    if not onAir then
        self:ClearChaosSoulHover() -- 落地即恢复本次拥有的霸体，正常动作退出不删魂体。
        return
    end
    if state.phase == "waitPeak" then
        local position = self._proxy:GetNpcPosition(uuid)
        if not position then return end
        if position.y > state.peakY + 0.01 then
            state.peakY = position.y
            state.lastRiseTime = now
        elseif now - state.lastRiseTime >= CHAOS_SOUL_PEAK_STABLE_SECONDS then
            -- 高度停止上升后再定住；短0.1秒顿帧本身不作为已到顶的充分条件。
            state.holdMissileUuid = self:LaunchChaosSoulMissile(uuid,
                CHAOS_SOUL_HOLD_MISSILE_ID, CHAOS_SOUL_HOLD_MISSILE_ID)
            state.phase = state.holdMissileUuid and "hold" or "recover"
            state.holdEndTime = now + CHAOS_SOUL_HOLD_SECONDS
        end
    elseif state.phase == "hold" and now >= state.holdEndTime then
        self:StopChaosSoulHoldMissile(state)
        state.phase = "recover" -- 顿帧结束继续剩余6秒浮空；保留霸体至落地或安全上限。
    end
end

function XChar7013:ClearChaosDoppelganger()
    self:ClearChaosSoulHover()
    if self._chaosDoppelgangerUuid and self._proxy:CheckNpc(self._chaosDoppelgangerUuid) then
        self._proxy:DestroyNpc(self._chaosDoppelgangerUuid)
    end
    self._chaosDoppelgangerUuid = nil
end

-- 主线 110042 会把原怪生命写入魂体；DLC 按当前设计同步最大生命与当前生命，保留残血状态。
function XChar7013:SyncChaosDoppelgangerLife(sourceUuid, doppelgangerUuid)
    if not self._proxy:CheckNpc(sourceUuid) or not self._proxy:CheckNpc(doppelgangerUuid) then
        return
    end

    local sourceMaxLife = self._proxy:GetNpcAttribMaxValue(sourceUuid, ENpcAttrib.Life) or 0
    if sourceMaxLife <= 0 then
        return
    end
    local sourceCurrentLife = self._proxy:GetNpcAttribValue(sourceUuid, ENpcAttrib.Life) or 0
    sourceCurrentLife = math.max(0, math.min(sourceCurrentLife, sourceMaxLife))

    -- AddNpcAttribAdditive 调整最大生命；随后重新读取魂体当前生命，再以差值精确同步原怪当前生命。
    local doppelgangerMaxLife = self._proxy:GetNpcAttribMaxValue(doppelgangerUuid, ENpcAttrib.Life) or 0
    self._proxy:AddNpcAttribAdditive(
        doppelgangerUuid,
        ENpcAttrib.Life,
        sourceMaxLife - doppelgangerMaxLife,
        0
    )

    local doppelgangerCurrentLife = self._proxy:GetNpcAttribValue(doppelgangerUuid, ENpcAttrib.Life) or 0
    self._proxy:ChangeAttribValue(
        doppelgangerUuid,
        ENpcAttrib.Life,
        sourceCurrentLife - doppelgangerCurrentLife,
        0
    )
end

function XChar7013:SpawnChaosDoppelganger()
    -- 当前 FightTarget 优先反映本次攻击目标；失效时才回退锁定目标。
    local targetUuid = self._proxy:GetFightTargetId(self._uuid)
    if not targetUuid or targetUuid == 0 or not self._proxy:CheckNpc(targetUuid) then
        local _, lockTargetUuid = self._proxy:GetLockTarget()
        targetUuid = lockTargetUuid
    end
    if not targetUuid or targetUuid == 0 or targetUuid == self._uuid or not self._proxy:CheckNpc(targetUuid) then
        return
    end

    local targetPosition = self._proxy:GetNpcPosition(targetUuid)
    local targetRotation = self._proxy:GetNpcRotation(targetUuid)
    if not targetPosition or not targetRotation then
        return
    end

    -- 与主干重复触发时的处理一致：旧魂体先回收，场上最多保留一只。
    self:ClearChaosDoppelganger()
    self._chaosDoppelgangerUuid = self._proxy:GenerateNpc(
        CHAOS_DOPPELGANGER_TEMPLATE_ID,
        CHAOS_DOPPELGANGER_CAMP,
        targetPosition,
        targetRotation,
        true
    )
    if not self._chaosDoppelgangerUuid or self._chaosDoppelgangerUuid <= 0 then
        self._chaosDoppelgangerUuid = nil
        return
    end
    self:SyncChaosDoppelgangerLife(targetUuid, self._chaosDoppelgangerUuid)
    self._proxy:ApplyMagic(
        targetUuid,
        self._chaosDoppelgangerUuid,
        CHAOS_DOPPELGANGER_DAMAGE_TRANSFER_MAGIC_ID,
        1
    )
    for _, magicId in ipairs(CHAOS_DOPPELGANGER_BUFF_MAGIC_IDS) do
        self._proxy:ApplyMagic(self._uuid, self._chaosDoppelgangerUuid, magicId, 1)
    end
    self:BeginChaosSoulHover(self._chaosDoppelgangerUuid)
end

function XChar7013:ClearChaosTransientStates()
    for _, buffKind in ipairs(CHAOS_TRANSIENT_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffKind) then
            self._proxy:RemoveBuff(self._uuid, buffKind)
        end
    end
end

---二阶大招起手时按资源C快照添加附伤资格；之后每条子弹帧自行用“执行Buff条件”判断。
---资源在动作末段再清空，故本次大招的12条附伤判定不会受清空影响。
function XChar7013:ApplyChaosTier2ExtraDamageBuffs(skillActionId)
    if skillActionId ~= CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        return
    end

    local energy = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_TIER2_EXTRA_DAMAGE_ENERGY_ATTRIB) or 0
    local tier = math.min(CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER, math.max(0, math.floor(energy / CHAOS_TIER2_EXTRA_DAMAGE_STEP)))
    for index = 1, CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER do
        local buffId = CHAOS_TIER2_EXTRA_DAMAGE_BUFF_FIRST_ID + index - 1
        if index <= tier then
            if not self._proxy:CheckBuffByKind(self._uuid, buffId) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
            end
        elseif self._proxy:CheckBuffByKind(self._uuid, buffId) then
            -- 防止本次大招被中断后仍有长时资格Buff残留，下一次低能量大招误触发附伤。
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

function XChar7013:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end
    if eventName == "ChaosLaunchField" then
        self:LaunchChaosField()
    elseif eventName == "ChaosTier2CoreFxStart" then
        self:StartChaosTier2CoreFx(skillActionId)
    elseif eventName == "ChaosYellowComboCheck" then
        self:MarkChaosYellowCombo(skillActionId, keyFrameId)
    elseif eventName == "MosterLink" then
        self:CreateChaosBlue3Links(skillActionId)
    elseif eventName == "ChaosClearBlueLinks" then
        if CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
            self:ClearChaosBlueFirstLink()
        end
    elseif eventName == "ChaosClearField" then
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    elseif eventName == "Doppelganger" then
        self:SpawnChaosDoppelganger()
    elseif eventName == "ChaosS5DoublePull" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013880, 1)
    elseif eventName == "ChaosSSSuperCompute" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013873, 1)
    elseif eventName == "ChaosSSExitLightning" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013874, 1)
    elseif eventName == "ChaosSS3QteDamage" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013875, 1)
    elseif eventName == "ChaosExecute" then
        self:LaunchChaosAttackCoreField()
    elseif eventName == "UltBuffCheck" then
        self:ApplyChaosTier2ExtraDamageBuffs(skillActionId)
    elseif eventName == "ChaosTier2ResourceConvert" then
        self:ConvertChaosTier2Core2Resource()
    elseif eventName == "LinkCoreSkill" then
        self:TryCastChaosTier2Core2(skillActionId)
    elseif eventName == "ChaosDowngradeResourceCompensate" then
        self:ConvertChaosSecondBallLayerOnDowngrade()
    elseif eventName == "ChaosClearTransientStates" then
        self:ClearChaosTransientStates()
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    end
end

function XChar7013:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    if skillActionId == CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID and self._chaosCombatExitDowngradePlaying then
        self._chaosCombatExitDowngradeExited = true
    end
    local specialBallState = self._chaosSpecialBallCombo
    if specialBallState and specialBallState.actionId == skillActionId then
        self:ClearChaosSpecialBallCombo()
    end
    if skillActionId == CHAOS_TIER2_CORE2_ACTION_ID then
        self:ClearChaosTier2CoreFx()
    elseif skillActionId == CHAOS_TIER2_CORE1_ACTION_ID and self._chaosTier2CoreFx then
        self._chaosTier2CoreFx.pendingFirstExit = true
    end
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_SPECIAL_ATTACK_WINDOW_BUFF) then
        self:ClearChaosSpecialAttackDirectionBuffs()
    end
    local yellowState = self._chaosYellowCombo
    if yellowState and yellowState.actionId == skillActionId
        and self._chaosYellowComboPopping ~= yellowState then
        self:ClearChaosYellowCombo()
    end
    local ballSnapshot = self._chaosSixWingBallConsumeSnapshot
    if ballSnapshot and ballSnapshot.skillActionId == skillActionId then
        self._chaosSixWingBallConsumeSnapshot = nil
    end
    if CHAOS_CORE_CAMERA_ACTIONS[skillActionId] then
        self:ClearChaosAttackCameraBranch()
    end
    if CHAOS_SPECIAL_ATTACK_LINK_ACTIONS[skillActionId] then
        self:ClearChaosSpecialAttackLink()
    end
    if CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
        if isAbort then
            self:ClearChaosBlue3Links()
        else
            self:ClearChaosBlueFirstLink()
        end
    end
    if skillActionId == CHAOS_SOUL_ACTION_ID and isAbort then
        self:ClearChaosDoppelganger()
    end
    if skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        -- 末枚附伤在1.5秒，动作2.6秒退出后才清资源C；中断同样不把资源带到下次二大。
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_C_CLEAR_MAGIC_ID, 1)
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    end
    -- 领域由一阶 701350112 的 ChaosLaunchField 创建，不能随一阶 Action 退出删除。
    -- 它由二阶 701350211 的 ChaosClearField，以及换人、死亡和 Terminate 收口。
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

---@param inCombat boolean
function XChar7013:OnCombatStateChange(inCombat)
    Base.OnCombatStateChange(self, inCombat)
    if inCombat == false then
        self:ClearChaosTier2CoreFx()
        -- 脱战回收一阶大招和斩杀领域，魂体仍按既有生命周期清理。
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        if not self._chaosCombatExitHandled then
            self._chaosCombatExitHandled = true
            if self._chaosStage == 2 or self._chaosStage == 6 then
                self._chaosCombatExitDowngradePending = true
            end
        end
    elseif inCombat == true then
        self._chaosCombatExitHandled = false
        -- 仅取消尚未起手的请求；已开始的7013803仍由自身帧和退出清理收口。
        self._chaosCombatExitDowngradePending = false
    end
end

function XChar7013:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    -- 换入立即停止AI指令；换出留到下一次Update再接管，不在换人事件栈里重建树。
    if inNpcUUID == self._uuid then self:RefreshChaosStateTreeControl() end
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)
    if outNpcUUID ~= self._uuid then
        return
    end
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self:ClearChaosTier2CoreFx()
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosDoppelganger()
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

function XChar7013:OnNpcDieEvent(npcUUID)
    if npcUUID == self._chaosDoppelgangerUuid then
        self:ClearChaosSoulHover()
        self._chaosDoppelgangerUuid = nil
        return
    end
    if npcUUID ~= self._uuid then
        return
    end
    self:ClearChaosApproachTask()
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self:ClearChaosTier2CoreFx()
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:RefreshChaosStateTreeControl()
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosDoppelganger()
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

function XChar7013:Terminate()
    self._chaosWasBackstage = false
    self:ClearChaosApproachTask()
    self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcAIDisable, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcAIReset, self._uuid)
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    if self._proxy:CheckActorExist(self._uuid) then
        self:SyncChaosStageUi(nil)
        local switchTree = self:GetChaosStateTreeSwitch()
        if switchTree then switchTree(self._proxy, self._uuid, false) end
        -- 退出角色脚本时恢复默认 BaseLayer，避免角色对象复用时遗留二/六翅动作层。
        self._proxy:SetNpcAnimationLayer(self._uuid, CHAOS_STAGE_ONE_ANIMATOR_LAYER)
        if self._chaosAiModeActive then self._proxy:NpcStopMove(self._uuid) end
    end
    self._chaosAiModeActive = false
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosDoppelganger()
    self:ClearChaosTransientStates()
    self:ClearChaosResourceEnergies(true)
    self:EndUltimateUiBlock()
    self:ClearChaosTier2CoreFx(true)
    Base.Terminate(self)
end

---进入跳跃隐藏武器
function XChar7013:OnEnterJumpWeaponHide()
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013008, 1,0,1)
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013010, 1,0,1)
 self._proxy:LaunchMissile(self._uuid, self._uuid, 701399902, 701399902, 1)
end

---退出跳跃隐藏武器
function XChar7013:OnExitJumpWeaponShow()
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013009, 1,0,1)
  self._proxy:ApplyMagic(self._uuid, self._uuid, 7013011, 1,0,1)
 self._proxy:LaunchMissile(self._uuid, self._uuid, 701399901, 701399901, 1)
end

return XChar7013
