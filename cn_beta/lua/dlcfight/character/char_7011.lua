-- 引用涅媞娅 2.0 共用基类；普攻循环、长按闪避进乌鸦、松开闪避退出等通用逻辑都在基类中实现。
---@type Char_Haru2NetiaBase
local Base = require("Character/Char_Haru2NetiaBase")

-- 7011 的角色专属脚本。在当前阶段仅注入配置，不重写基类逻辑。
---@class XChar7011 : Char_Haru2NetiaBase
local XChar7011 = XDlcScriptManager.RegCharScript(7011, "XChar7011", Base)

-- BLUE11 长按：原动作在 CastTime 末检查资格，成立后从局部 1 秒切入延长 CastTime 的同动画动作。
local BLUE11_HOLD_ENTER_EVENT = "NetiaBlue11CastTimeHoldCheck"
local BLUE11_HOLD_TIMEOUT_EVENT = "NetiaBlue11HoldTimeout"
-- GP 红/蓝球在 0.5 秒帧检查长按；失败时切入对应 BirdPose 拼接动作。
local NETIA_GP_CAST_SKILL_CHECK_EVENT = "NetiaCastSkillCheckByGP"
-- GP 成功动作在固定帧根据目标和距离分支的帧事件名称。
local NETIA_GP_SUCCESS_AUTO_BRANCH_EVENT = "NetiaGpSuccessAutoBranch"

-- 正常进/退出由动作帧添加这两个标记 Buff；Lua 只消费标记，不再从动作开始/结束直接改表现。
local NETIA_WUYA_ENTER_MARKER_BUFF_ID = 7011412
local NETIA_WUYA_EXIT_MARKER_BUFF_ID = 7011413
local NETIA_WUYA_ENTER_PRESENTATION_MAGIC_IDS = {
    7011401, 7011402, 7011403, 7011404, 7011405,
    7011406, 7011407, 7011408, 7011409, 7011410,
}
local NETIA_WUYA_EXIT_CLEAR_MAGIC_ID = 7011411
local NETIA_WUYA_EXIT_PRESENTATION_MAGIC_ID = 7011408

-- 长时间维持入鸟状态后获得的“退出生成乌鸦父弹”标记。
local NETIA_WUYA_LONG_STAY_BUFF_ID = 7011414
-- 长期入鸟标记首次达成时创建的短时提示 Buff；其根节点特效由表侧管理。
local NETIA_WUYA_LONG_STAY_PRESENTATION_MAGIC_ID = 7011415
-- 父弹生成保底触发器：添加时立即检查长期入鸟标记。
local NETIA_WUYA_ANCHOR_FALLBACK_BUFF_ID = 7011416

-- 变鸟退出后留下的乌鸦父弹、以及由父弹生成的回收子弹。
-- 这两个 ID 同时是“子弹”和“子弹发射”页的 ID，Lua 保存的是运行时 UUID，不是这两个模板 ID。
local NETIA_WUYA_ANCHOR_MISSILE_ID = 7011901
local NETIA_WUYA_RECALL_MISSILE_ID = 7011902
-- GP 受击窗口命中时，由 Lua 主动发射的通用顿帧子弹。
local NETIA_GP_HIT_PAUSE_MISSILE_LAUNCH_ID = 701199901
local NETIA_GP_HIT_PAUSE_MISSILE_ID = 701190103
-- 回收鸟命中涅媞娅后、无 GP 受击窗口时重新部署的飞行父弹。
local NETIA_WUYA_REDEPLOY_ANCHOR_MISSILE_ID = 7011903
-- 不同长按来源技能使用不同飞行总时长的回收鸟模板。
local NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL = {
    [7011101] = 7011904,
    [7011102] = 7011904,
    [7011103] = 7011905,
    [7011104] = 7011905,
    [7011105] = 7011908,
    [7011201] = 7011906,
    [7011202] = 7011906,
    [7011203] = 7011907,
    [7011204] = 7011907,
    [7011205] = 7011908,
    [7011301] = 7011909,
    [7011302] = 7011910,
    [7011303] = 7011910,
}
-- 黄球由 Attack 承载：一阶段 7011301，二阶段为 7011302~7011304 三段。
local NETIA_YELLOW_BALL_SKILL_IDS = {
    [7011301] = true,
    [7011302] = true,
    [7011303] = true,
    [7011304] = true,
}
local NETIA_WUYA_RECALL_MISSILE_IDS = {
    [NETIA_WUYA_RECALL_MISSILE_ID] = true,
    [7011904] = true,
    [7011905] = true,
    [7011906] = true,
    [7011907] = true,
    [7011908] = true,
    [7011909] = true,
    [7011910] = true,
}
-- 长按时按来源技能挑选的回收鸟，需先通过对应桥接父弹走 Child/Inherit 链，
-- 才能同时保留父弹出生位置、动态 XTargetNpc 与 12 号弹道的固定 Duration。
local NETIA_WUYA_BRIDGE_PARENT_ID_BY_RECALL_MISSILE_ID = {
    -- 8 秒寿命/满上限强制回收会回退到 7011902；同样必须重建动态目标。
    -- 直接从 7011903 生成 Child 会继承其 XTargetPosition，导致回收鸟飞到旧坐标后残留。
    [NETIA_WUYA_RECALL_MISSILE_ID] = NETIA_WUYA_ANCHOR_MISSILE_ID,
    [7011904] = 7011911,
    [7011905] = 7011912,
    [7011906] = 7011913,
    [7011907] = 7011914,
    [7011908] = 7011915,
    [7011909] = 7011916,
    [7011910] = 7011917,
}

-- 自动回球由 Lua 计时触发，具体资源修改仍交给 A104 的 ChangeSkillBallCount Magic。
-- 7011998: Layer 1 Red +1；7011999: Layer 1 Blue +1。
local NETIA_AUTO_ADD_RED_BALL_MAGIC_ID = 7011998
local NETIA_AUTO_ADD_BLUE_BALL_MAGIC_ID = 7011999

-- 7011993 已存在时，这六个红/蓝 GP 动作会延长其镜头语言；不负责首次添加。
-- 当前 Buff 表的 IsRefreshTime=0，因此需先移除旧实例再重新施加，才能重置 5 秒持续时间。
local NETIA_EXTEND_CAMERA_LANGUAGE_BUFF_ID = 7011993
-- 7011990 存在时写入四个主动键各自的 SkillGroupList[1]；7011991 不再切换主动键技能组。
local NETIA_SUPER_SKILL_GROUP_1_MARKER_BUFF_ID = 7011990
local NETIA_SUPER_SKILL_GROUP_2_MARKER_BUFF_ID = 7011991
local NETIA_STAGE_ONE_SKILL_GROUPS = {
    { key = ENpcOperationKey.Ball1, skillGroupId = 701104 }, -- Skill2
    { key = ENpcOperationKey.Ball2, skillGroupId = 701103 }, -- Skill1
    { key = ENpcOperationKey.Ball3, skillGroupId = 701106 }, -- SuperSkill1
    { key = ENpcOperationKey.ExSkill, skillGroupId = 701115 }, -- SuperSkill2
}
-- 重击能量满时，Attack 操作键按当前阶段替换为对应黄球技能组；非满值始终恢复普通普攻组。
local NETIA_HEAVY_ENERGY_ATTR = ENpcAttrib.HeavyEnergy
local NETIA_ATTACK_GROUP_NORMAL_ID = 701101
local NETIA_ATTACK_GROUP_STAGE_1_HEAVY_ID = 701105
local NETIA_ATTACK_GROUP_STAGE_2_HEAVY_ID = 701114
local NETIA_EXTEND_CAMERA_LANGUAGE_SKILL_IDS = {
    [7011105] = true,
    [7011106] = true,
    [7011107] = true,
    [7011205] = true,
    [7011206] = true,
    [7011207] = true,
}


-- 仿照 7010 的阶段刷新：一阶段标志存在时，主动键保持各自第一候选技能组。
function XChar7011:RefreshNetiaStageOneSkillGroups()
    if not self._proxy:CheckBuffByKind(self._uuid, NETIA_SUPER_SKILL_GROUP_1_MARKER_BUFF_ID) then
        return
    end

    for _, config in ipairs(NETIA_STAGE_ONE_SKILL_GROUPS) do
        self._proxy:SetSkillGroup(self._uuid, config.key, config.skillGroupId)
    end
end

-- 能量值和阶段标志共同决定 Attack 键：只有满重击能量时才挂黄球候选。
function XChar7011:RefreshNetiaHeavyAttackSkillGroup()
    local currentHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, NETIA_HEAVY_ENERGY_ATTR) or 0
    local maxHeavyEnergy = self._proxy:GetNpcAttribMaxValue(self._uuid, NETIA_HEAVY_ENERGY_ATTR) or 0
    local desiredGroupId = NETIA_ATTACK_GROUP_NORMAL_ID

    if maxHeavyEnergy > 0 and currentHeavyEnergy >= maxHeavyEnergy then
        if self._proxy:CheckBuffByKind(self._uuid, NETIA_SUPER_SKILL_GROUP_2_MARKER_BUFF_ID) then
            desiredGroupId = NETIA_ATTACK_GROUP_STAGE_2_HEAVY_ID
        elseif self._proxy:CheckBuffByKind(self._uuid, NETIA_SUPER_SKILL_GROUP_1_MARKER_BUFF_ID) then
            desiredGroupId = NETIA_ATTACK_GROUP_STAGE_1_HEAVY_ID
        end
    end

    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, desiredGroupId)
end

-- 红/蓝球的实际扣球放在 Action 成功创建之后；70116xx 是同一动作的长按内部段，
-- 不能再次扣球。具体数值由对应 ChangeSkillBallCount Magic 管理。
local NETIA_SKILL_BALL_CONSUME_MAGIC_ID_BY_SKILL_ID = {
    [7011101] = 7011996,
    [7011102] = 7011997,
    [7011103] = 7011994,
    [7011104] = 7011995,
    [7011105] = 7011996,
    [7011201] = 7011996,
    [7011202] = 7011997,
    [7011203] = 7011994,
    [7011204] = 7011995,
    [7011205] = 7011994,
}

-- 与扣球 Magic 一一对应。数值由“效果”页 7011986~7011989 管理，
-- 仅在对应 Action 已成功创建并执行扣球调用链时同步回复重击能量。
local NETIA_HEAVY_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID = {
    [7011994] = 7011985, -- 红球 1 消：+20
    [7011995] = 7011986, -- 红球 3 消：+50
    [7011996] = 7011987, -- 蓝球 1 消：+20
    [7011997] = 7011988, -- 蓝球 3 消：+50
}

-- 与扣球 Magic 一一对应。资源值由“效果”页 7011979~7011980、7011982~7011983 管理，
-- 仅在实际扣球调用链成立时，同步回复黄球能量与奥义能量。
local NETIA_TRANSFORM_SKILL_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID = {
    [7011994] = 7011979, -- 红球 1 消：+20 黄球能量
    [7011995] = 7011980, -- 红球 3 消：+50 黄球能量
    [7011996] = 7011979, -- 蓝球 1 消：+20 黄球能量
    [7011997] = 7011980, -- 蓝球 3 消：+50 黄球能量
}

local NETIA_EX_SKILL_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID = {
    [7011994] = 7011982, -- 红球 1 消：+200 奥义能量
    [7011995] = 7011983, -- 红球 3 消：+500 奥义能量
    [7011996] = 7011982, -- 蓝球 1 消：+200 奥义能量
    [7011997] = 7011983, -- 蓝球 3 消：+500 奥义能量
}

-- 角色脚本初始化完成后给红、蓝球各补满 8 枚；控制权恢复不重复赠送。
function XChar7011:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 添加一阶段标志后立即刷新主动键，不依赖默认技能组或等待后续 Buff 回调。
    if not self._netiaInitialSkillGroupBuffApplied then
        self._netiaInitialSkillGroupBuffApplied = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_SUPER_SKILL_GROUP_1_MARKER_BUFF_ID, 1)
        self:RefreshNetiaStageOneSkillGroups()
    end

    if self._netiaInitialBallsGranted then
        return
    end

    self._netiaInitialBallsGranted = true
    for _ = 1, 8 do
        self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_RED_BALL_MAGIC_ID, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_BLUE_BALL_MAGIC_ID, 1, 0, 1)
    end
end

-- 基类在 ScriptInit 中调用此函数，读取 7011 的技能组和技能 ID。
function XChar7011:InitNetiaChildConfig()
    -- 初始绑定到 Attack/Dodge 操作键的技能组。
    -- 基类 ApplyNetiaInitialSkillGroups 会在角色创建后用这两个 ID 设置按钮技能组。
    self._netiaSkillGroups = {
        attack = 701101,
        dodge = 701102,
    }

    -- 普攻循环顺序。基类会根据当前释放的普攻记录下一段：
    -- 7011001 -> 7011002 -> 7011003 -> 7011004 -> 7011005 -> 7011001。
    self._netiaAttackSkillIds = {
        7011001,
        7011002,
        7011003,
        7011004,
        7011005,
    }

    -- 普通闪避动作集合。基类只会在这两个动作播放期间检测 Dodge 长按，
    -- 并按当前动作的专属阈值尝试派生乌鸦入场技能。
    self._netiaNormalDodgeSkillIds = {
        7011401,
        7011402,
    }

    -- 长按 Dodge 成功后进入乌鸦状态的技能；基类会在释放成功时记录乌鸦状态。
    self._netiaWuyaEnterSkillId = 7011403
    -- 已处于乌鸦状态时松开 Dodge 后释放的退出技能；基类会处理强制释放与状态清理。
    self._netiaWuyaExitSkillId = 7011404
    -- 默认长按判定阈值，单位为秒。未配置动作专属阈值时使用。
    self._netiaWuyaHoldThreshold = 0.2
    -- 按当前普通闪避动作取阈值；holdTime 始终从同一次 Dodge Down 开始累计。
    self._netiaWuyaHoldThresholdBySkillId = {
        [7011401] = 0.2,
        [7011402] = 0.8,
    }

    -- GP 闪避动作：仅在该动作的受击窗口内发生有效受击时，才允许派生窗口成功动作。
    self._netiaGpActionId = 7011405
    -- 普通长按超时先进入的 GP 成功动作；其帧事件再按目标距离转 7011407/7011408。
    self._netiaGpSuccessActionId = 7011406
    -- GP 成功动作的自动后续分支：近距离有效目标或无目标时转 7011407；仅远距离有效目标转 7011408。
    self._netiaGpSuccessNearActionId = 7011407
    self._netiaGpSuccessFarActionId = 7011408
    -- 7011910 GP 受击窗口内的任意有效受击（敌方伤害或激活鸟抵达）直接走该组分支，
    -- 不经过 7011406，避免额外等待其固定帧。
    self._netiaGpWindowHitNearActionId = 7011409
    self._netiaGpWindowHitFarActionId = 7011410
    -- 水平距离阈值，单位为米。动作帧事件的触发时间在表内调整，本参数只控制近/远分支。
    self._netiaGpSuccessNearDistance = 13
    -- GP 受击窗口标记 Buff：由动作帧事件在有效时间段内添加和移除，避免只依赖动作总时长判断。
    self._netiaGpWindowBuffId = 7011910
    -- 单次 GP 窗口防重标记，防止同一帧或连续多段伤害重复触发成功跳转。
    self._netiaGpTriggered = false
    -- 同一 GP 窗口内的顿帧弹只发射一次；敌方伤害和回收鸟命中共用该防重。
    self._netiaGpHitPauseMissileTriggered = false
    -- 强制退出已提交到 7011413、但 Buff 事件尚未回调时的防重标记。
    self._netiaWuyaForceExitRequested = false

    -- 条件化延长 CastTime：原动作在 CastTime 结束时仍持续按住对应按键 >= 0.2 秒，
    -- 或本次原动作期间曾连续按住 >= 0.3 秒，就从该时间点切入同动画的内部 Action。
    -- 内部 Action 将额外 1 秒划为 CastTime，
    -- 让框架原生锁住移动与摇杆转向；松开转 7011405，持续到该秒数结束自动转 7011406。
    self._extendedHoldMinDuration = 0.2
    self._extendedHoldHistoricalDuration = 0.3
    self._extendedHoldHistoricalReachedByActionId = {}
    self._extendedHoldReleaseActionId = 7011405
    self._extendedHoldTimeoutActionId = 7011406
    -- 内部长按 Action 成功创建后开启；Timeout、松开派生或该 Action 任意退出时关闭。
    -- 受击回调读取这个明确的生命周期标记，不重复按输入或历史按压状态推导窗口。
    self._netiaExtendedHoldBeHitWindowActionId = nil
    self._netiaExtendedHoldBeHitAnchorSpawned = false
    self._extendedHoldConfigs = {     
        -- 普攻
        [7011004] = { holdActionId = 7011609, key = ENpcOperationKey.Attack, castTimeEnd = 1.35, actionEndTime = 3.95 },
        [7011005] = { holdActionId = 7011610, key = ENpcOperationKey.Attack, castTimeEnd = 1.45, actionEndTime = 4.15 },
        --蓝球
         [7011101] = { holdActionId = 7011601, key = ENpcOperationKey.Ball2, castTimeEnd = 1, actionEndTime = 5 },
        [7011102] = { holdActionId = 7011602, key = ENpcOperationKey.Ball2, castTimeEnd = 1, actionEndTime = 5 },
        [7011103] = { holdActionId = 7011603, key = ENpcOperationKey.Ball2, castTimeEnd = 0.95, actionEndTime = 4.45 },
        [7011104] = { holdActionId = 7011604, key = ENpcOperationKey.Ball2, castTimeEnd = 0.95, actionEndTime = 4.45 },
        -- 操作键当前映射为 Ball2 -> Skill1（蓝球）；仅在原 CastTime 结束时检查长按，再从该局部时间切入内部动作。
        [7011105] = { holdActionId = 7011611, key = ENpcOperationKey.Ball2, castTimeEnd = 0.55, actionEndTime = 2.67 },
        -- GP 蓝球 2/3：通过时从内部 Hold 动作起点开始；失败时从指定局部时间切入 BirdPose 拼接动作。
        [7011106] = { holdActionId = 7011613, key = ENpcOperationKey.Ball2, gpHoldActionStartTime = 1.2, gpHoldActionEndTime = 3.5, gpFallbackActionId = 7011108, gpFallbackStartTime = 1.2, gpFallbackEndTime = 3.5 },
        [7011107] = { holdActionId = 7011614, key = ENpcOperationKey.Ball2, gpHoldActionStartTime = 1.2, gpHoldActionEndTime = 3.05, gpFallbackActionId = 7011109, gpFallbackStartTime = 1.2, gpFallbackEndTime = 3.05 },
        --红球
        [7011201] = { holdActionId = 7011605, key = ENpcOperationKey.Ball1, castTimeEnd = 1, actionEndTime = 5 },
        [7011202] = { holdActionId = 7011606, key = ENpcOperationKey.Ball1, castTimeEnd = 1, actionEndTime = 5 },
        [7011203] = { holdActionId = 7011607, key = ENpcOperationKey.Ball1, castTimeEnd = 1.3, actionEndTime = 3.5 },
        [7011204] = { holdActionId = 7011608, key = ENpcOperationKey.Ball1, castTimeEnd = 1.3, actionEndTime = 3.5 },
        -- 操作键当前映射为 Ball1 -> Skill2（红球）；总时长保持 3.5 秒，额外 1 秒移入内部动作的 CastTime。
        [7011205] = { holdActionId = 7011612, key = ENpcOperationKey.Ball1, castTimeEnd = 0.55, actionEndTime = 2.67 },
        -- GP 红球 2/3：按键映射与普通红球一致，Ball1 -> Skill2。
        [7011206] = { holdActionId = 7011615, key = ENpcOperationKey.Ball1, gpHoldActionStartTime = 1.2, gpHoldActionEndTime = 3.5, gpFallbackActionId = 7011208, gpFallbackStartTime = 1.2, gpFallbackEndTime = 3.5 },
        [7011207] = { holdActionId = 7011616, key = ENpcOperationKey.Ball1, gpHoldActionStartTime = 1.2, gpHoldActionEndTime = 3.05, gpFallbackActionId = 7011209, gpFallbackStartTime = 1.2, gpFallbackEndTime = 3.05 },
    }
    self._extendedHoldConfigsByHoldActionId = {}
    for sourceActionId, config in pairs(self._extendedHoldConfigs) do
        config.sourceActionId = sourceActionId
        self._extendedHoldConfigsByHoldActionId[config.holdActionId] = config
    end

    -- A104 的黄球 Skill3 使用 Ball3；当前操作键映射中 Ball1 为红球，Ball2 为蓝球。
    -- 对应按钮连续按住达到阈值后，激活一枚相机正前方优先的父弹；同一次按压只触发一次。
    self._netiaWuyaAnchorActivationKeys = {
        ENpcOperationKey.Ball3,
        ENpcOperationKey.Ball1,
        ENpcOperationKey.Ball2,
    }
    self._netiaWuyaAnchorActivationHoldThreshold = 0.3
    -- 相机正前方优先选择区的总宽度；90 表示左右各 45 度。
    self._netiaWuyaAnchorActivationForwardAngle = 90
    self._netiaWuyaAnchorActivationTriggeredByKey = {}

    -- 父弹在前台不计生命周期；仅涅媞娅切到后台后，按生成顺序每隔该时长回收一枚。
    self._netiaWuyaAnchorBackgroundRecallInterval = 5
    self._netiaWuyaAnchorMaxCount = 3
    -- 无 GP 窗口命中重部署时，沿“涅媞娅 -> 鸟命中点”方向延长的距离。
    self._netiaWuyaAnchorRedeployDistance = 3
    -- 保存每一枚遗留乌鸦父弹的运行时 UUID。数组顺序即生成顺序，满 3 枚时删除最早的一枚。
    self._netiaWuyaAnchorMissileUuids = {}
    -- 回收中的 7011902 不占留场父弹上限；仅用于命中/脚本销毁及 Terminate 清理。
    self._netiaWuyaRecallMissileUuids = {}
    -- 回收弹命中后是否允许无 GP 重部署父弹。仅长按回收保留该能力；寿命/满上限强制触发只销毁。
    self._netiaWuyaRecallRedeployOnMissByUuid = {}
    -- 回收弹的发射者与目标都为涅媞娅时，碰撞组件会跳过自身；以距离兜底确认到达。
    self._netiaWuyaRecallArrivalDistance = 0.25
    -- 仅后台运行的串行回收队列；当前 UUID 被成功转成回收鸟后，下一枚才重新开始计时。
    self._netiaWuyaAnchorBackgroundRecallActive = false
    self._netiaWuyaAnchorBackgroundRecallElapsed = 0
    self._netiaWuyaAnchorBackgroundRecallUuid = nil

    -- 收到 7011412 后才开始累计；退出前持续持有满该时长，才获得 7011414。
    self._netiaWuyaLongStayDuration = 1
    self._netiaWuyaEnterMarkerElapsed = 0
    self._netiaWuyaLongStayBuffApplied = false

    -- 不沿用 A101 的 7008007 开关：涅媞娅在本地出战时固定每 6 秒各回复 1 枚红、蓝球。
    self._netiaAutoBallInterval = 6
    self._netiaAutoBallTimer = 0
end

-- 基类只注册涅媞娅共用的动作/输入事件；7011 额外监听回收鸟命中、换人完成和实际受击开始。
function XChar7011:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, NETIA_HEAVY_ENERGY_ATTR)
    -- 能量监听只记录当前值，不会为已满能量补发变化事件；初始化时主动同步一次当前 Attack 组。
    self:RefreshNetiaHeavyAttackSkillGroup()
end

-- SwitchChar 是换人完成事件。离场开始后台串行回收；重新登场立即取消队列，
-- 尚未被回收的父弹重新保持无生命周期，下一次离场再从当时最老的一枚重新计时。
function XChar7011:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)

    if outNpcUUID == self._uuid then
        self._netiaWuyaAnchorBackgroundRecallActive = true
        self._netiaWuyaAnchorBackgroundRecallElapsed = 0
        self._netiaWuyaAnchorBackgroundRecallUuid = nil
    elseif inNpcUUID == self._uuid then
        self._netiaWuyaAnchorBackgroundRecallActive = false
        self._netiaWuyaAnchorBackgroundRecallElapsed = 0
        self._netiaWuyaAnchorBackgroundRecallUuid = nil
    end
end

-- 回收鸟 7011902 实际命中涅媞娅时，触发专属的提前自动分支事件。
-- 它与普通 Hold 超时分开：普通超时必须先进入 7011406，再由其 0.4 秒帧分支；
-- 鸟命中则直接按目标距离决定 7011407/7011408。
function XChar7011:OnMissileHitEvent(missileUuid, targetNpcUuid, launcherNpcUuid)
    Base.OnMissileHitEvent(self, missileUuid, targetNpcUuid, launcherNpcUuid)

    if launcherNpcUuid ~= self._uuid or targetNpcUuid ~= self._uuid then
        return
    end

    local success, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUuid)
    if not success or not NETIA_WUYA_RECALL_MISSILE_IDS[missileTemplateId] then
        return
    end

    self:HandleNetiaWuyaRecallMissileArrive(missileUuid)
end

-- 返还红、蓝球各一枚；具体数值由 7011998/7011999 的 ChangeSkillBallCount 表侧决定。
function XChar7011:GrantNetiaWuyaRewardBalls()
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_RED_BALL_MAGIC_ID, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_BLUE_BALL_MAGIC_ID, 1, 0, 1)
end

-- 7011910 窗口内的有效受击统一从 Lua 发射顿帧子弹，替代 7011902 的 DeadChild 链。
function XChar7011:LaunchNetiaGpHitPauseMissile()
    if self._netiaGpHitPauseMissileTriggered then
        return false
    end

    self._netiaGpHitPauseMissileTriggered = true
    local success = self._proxy:LaunchMissile(
        self._uuid,
        self._uuid,
        NETIA_GP_HIT_PAUSE_MISSILE_LAUNCH_ID,
        NETIA_GP_HIT_PAUSE_MISSILE_ID,
        1
    )
    return success
end

-- 回收鸟抵达涅媞娅后的统一收口：物理命中与距离兜底均复用本函数。
function XChar7011:HandleNetiaWuyaRecallMissileArrive(missileUuid)
    if not self._proxy:CheckActorExist(missileUuid) then
        return false
    end

    local templateSuccess, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUuid)
    if not templateSuccess or not NETIA_WUYA_RECALL_MISSILE_IDS[missileTemplateId] then
        return false
    end

    local positionSuccess, hitPosition = self._proxy:TryGetMissilePositionByUUID(missileUuid)
    if not positionSuccess or not hitPosition then
        return false
    end

    local canRedeployAnchor = self:GetNetiaWuyaRecallCanRedeploy(missileUuid)
    local hasGpWindow = self._proxy:CheckBuffByKind(self._uuid, self._netiaGpWindowBuffId)

    if not hasGpWindow then
        -- 寿命到期或满上限时的强制触发仅替代直接销毁，不能重新生成父弹。
        -- 否则“满三枚 -> 回收最老 -> 命中重部署 -> 再次满三枚”会在同一帧无限循环。
        if not canRedeployAnchor then
            self:RemoveNetiaWuyaRecallMissileUuid(missileUuid)
            self._proxy:DestroyMissileByUUID(missileUuid)
            self:GrantNetiaWuyaRewardBalls()
            return true
        end

        -- 没有 GP 受击窗口：旧回收鸟在命中点销毁，并从命中点向远离涅媞娅的方向
        -- 飞 1 米后停留，生成新的可激活父弹。
        local redeployPosition = self:GetNetiaWuyaAnchorRedeployPosition(hitPosition)
        if not redeployPosition then
            return false
        end

        local anchorUuids = self:ReserveNetiaWuyaAnchorMissileSlot()
        if not anchorUuids then
            return false
        end

        local launchSuccess, redeployUuid = self._proxy:LaunchMissileFromPosToPos(
            self._uuid,
            NETIA_WUYA_REDEPLOY_ANCHOR_MISSILE_ID,
            NETIA_WUYA_REDEPLOY_ANCHOR_MISSILE_ID,
            hitPosition,
            redeployPosition,
            1
        )
        if not launchSuccess or not redeployUuid or redeployUuid == 0 then
            return false
        end

        table.insert(anchorUuids, redeployUuid)
        self:RemoveNetiaWuyaRecallMissileUuid(missileUuid)
        self._proxy:DestroyMissileByUUID(missileUuid)
        return true
    end

    -- 有 GP 受击窗口：鸟销毁未重部署与 GP 有效受击在同一次鸟抵达中重合，
    -- 以该次有效受击为单位返还一次红、蓝球，不能因两个入口重复结算。
    self:LaunchNetiaGpHitPauseMissile()
    self:RemoveNetiaWuyaRecallMissileUuid(missileUuid)
    self._proxy:DestroyMissileByUUID(missileUuid)
    self:GrantNetiaWuyaRewardBalls()

    -- 激活鸟在 GP 受击窗口内抵达时，当前可能仍是 7011405；
    -- 与敌方受击使用同一组 7011409/7011410 自动分支。
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._netiaGpActionId) then
        self._netiaGpTriggered = true
        self._proxy:RemoveBuff(self._uuid, self._netiaGpWindowBuffId)
        return self:TryNetiaGpWindowHitAutoBranchNotCheck(self._netiaGpActionId)
    end

    for holdActionId, _ in pairs(self._extendedHoldConfigsByHoldActionId or {}) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, holdActionId) then
            self:TryNetiaWuyaRecallHitAutoBranch(holdActionId)
            return true
        end
    end
    return true
end

-- 计算重部署父弹的停止点：沿激活鸟的飞行方向穿过涅媞娅，再延长指定距离。
function XChar7011:GetNetiaWuyaAnchorRedeployPosition(hitPosition)
    local netiaPosition = self._proxy:GetNpcPosition(self._uuid)
    if not netiaPosition or not hitPosition then
        return nil
    end

    local offsetX = netiaPosition.x - hitPosition.x
    local offsetZ = netiaPosition.z - hitPosition.z
    local length = math.sqrt(offsetX * offsetX + offsetZ * offsetZ)
    if length <= 0.001 then
        -- 命中点与角色原点重合时没有可靠的连线方向，退回角色当前面向。
        return self._proxy:GetNpcOffsetPositionByFacing(
            self._uuid,
            { x = 0, y = 0, z = 0 },
            self._netiaWuyaAnchorRedeployDistance
        )
    end

    local distance = self._netiaWuyaAnchorRedeployDistance
    return {
        x = netiaPosition.x + offsetX / length * distance,
        y = netiaPosition.y,
        z = netiaPosition.z + offsetZ / length * distance,
    }
end

function XChar7011:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid
        and NETIA_EXTEND_CAMERA_LANGUAGE_SKILL_IDS[skillId]
        and (self._proxy:GetBuffStacks(self._uuid, NETIA_EXTEND_CAMERA_LANGUAGE_BUFF_ID) or 0) > 0 then
        self._proxy:RemoveBuff(self._uuid, NETIA_EXTEND_CAMERA_LANGUAGE_BUFF_ID)
        self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_EXTEND_CAMERA_LANGUAGE_BUFF_ID, 1)
    end

    if launcherId == self._uuid and self._extendedHoldConfigs[skillId] then
        self._extendedHoldHistoricalReachedByActionId[skillId] = false
    end

    -- 闪避长按成功释放 7011403 后才进入输入状态机。
    -- 7011412 只是表现标记，红/蓝球的 7011406 也会加它，不能由标记反向启动 Dodge 松手检测。
    if launcherId == self._uuid
        and skillId == self._netiaWuyaEnterSkillId
        and self._netiaWuyaEnterRequested then
        self:EnterNetiaWuyaState("dodge hold action")
    end

    -- 自己每次重新开始 GP 动作时，开启一次新的受击成功判定机会。
    if launcherId == self._uuid and skillId == self._netiaGpActionId then
        self._netiaGpTriggered = false
        self._netiaGpHitPauseMissileTriggered = false
    end
end

-- Action 已经通过 Condition 并创建成功后才扣球，避免失败候选或内部长按动作消耗资源。
function XChar7011:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    local magicId = NETIA_SKILL_BALL_CONSUME_MAGIC_ID_BY_SKILL_ID[skillId]
    if magicId then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 1)

        local heavyEnergyMagicId = NETIA_HEAVY_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID[magicId]
        if heavyEnergyMagicId then
            self._proxy:ApplyMagic(self._uuid, self._uuid, heavyEnergyMagicId, 1, 0, 1)
        end

        local transformSkillEnergyMagicId = NETIA_TRANSFORM_SKILL_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID[magicId]
        if transformSkillEnergyMagicId then
            self._proxy:ApplyMagic(self._uuid, self._uuid, transformSkillEnergyMagicId, 1, 0, 1)
        end

        local exSkillEnergyMagicId = NETIA_EX_SKILL_ENERGY_RECOVERY_MAGIC_ID_BY_BALL_CONSUME_MAGIC_ID[magicId]
        if exSkillEnergyMagicId then
            self._proxy:ApplyMagic(self._uuid, self._uuid, exSkillEnergyMagicId, 1, 0, 1)
        end
    end
end

-- 仅监听自身 HeavyEnergy；每次变动后重新选择普通 Attack 或当前阶段的满能量黄球组。
function XChar7011:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= NETIA_HEAVY_ENERGY_ATTR then
        return
    end

    self:RefreshNetiaHeavyAttackSkillGroup()
end

function XChar7011:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and self._extendedHoldConfigs[skillId] then
        self._extendedHoldHistoricalReachedByActionId[skillId] = nil
    end

    if launcherId == self._uuid and skillId == self._netiaExtendedHoldBeHitWindowActionId then
        self:ClearNetiaExtendedHoldBeHitWindow()
    end

    -- GP 动作正常结束或被打断时统一清理窗口 Buff，避免受击窗口跨动作残留。
    if launcherId == self._uuid and skillId == self._netiaGpActionId then
        self._proxy:RemoveBuff(self._uuid, self._netiaGpWindowBuffId)
        self._netiaGpTriggered = false
        self._netiaGpHitPauseMissileTriggered = false
    end

    if launcherId == self._uuid and skillId == 7011303 then
        self._proxy:RemoveCurrentNpcMissileByTemplateId(701130301)
    end
end

-- 只有已成功切入内部长按 Action、且尚未松开或超时派生时，实际受击才在当前位置留下父弹。
-- 直接复用正常退出鸟的生成入口，以保持三枚上限、满额回收和 UUID 登记规则一致。
function XChar7011:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID ~= self._uuid then
        return
    end

    local holdActionId = self._netiaExtendedHoldBeHitWindowActionId
    if not holdActionId
        or self._netiaExtendedHoldBeHitAnchorSpawned
        or not (self._extendedHoldConfigsByHoldActionId or {})[holdActionId] then
        return
    end

    -- 同一段长按只对应一次“进入受击流程”；即使底层对同次受击重复派发也不重复生父弹。
    self._netiaExtendedHoldBeHitAnchorSpawned = true
    self:SpawnNetiaWuyaAnchorMissile()
end

function XChar7011:ClearNetiaExtendedHoldBeHitWindow()
    self._netiaExtendedHoldBeHitWindowActionId = nil
    self._netiaExtendedHoldBeHitAnchorSpawned = false
end

function XChar7011:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid then
        return
    end

    if buffTableId == NETIA_WUYA_ENTER_MARKER_BUFF_ID then
        self:HandleNetiaWuyaEnterMarker()
    elseif buffTableId == NETIA_WUYA_EXIT_MARKER_BUFF_ID then
        self:HandleNetiaWuyaExitMarker()
    elseif buffTableId == NETIA_WUYA_ANCHOR_FALLBACK_BUFF_ID then
        self:TrySpawnNetiaWuyaAnchorMissileByFallbackBuff()
    elseif buffTableId == NETIA_SUPER_SKILL_GROUP_1_MARKER_BUFF_ID then
        self:RefreshNetiaStageOneSkillGroups()
        self:RefreshNetiaHeavyAttackSkillGroup()
    elseif buffTableId == NETIA_SUPER_SKILL_GROUP_2_MARKER_BUFF_ID then
        self:RefreshNetiaHeavyAttackSkillGroup()
    end
end

-- DLC Buff 表没有主干 EndMagic；7011992 结束时由 Lua 显式施加 7011993。
function XChar7011:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)


end

function XChar7011:HandleNetiaWuyaEnterMarker()
    -- 7011412 的持续时间独立决定长期入鸟标记，不依赖 Dodge 输入状态。
    self._netiaWuyaEnterMarkerElapsed = 0
    self._netiaWuyaLongStayBuffApplied = false

    for _, magicId in ipairs(NETIA_WUYA_ENTER_PRESENTATION_MAGIC_IDS) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end

function XChar7011:HandleNetiaWuyaExitMarker()
    local shouldSpawnAnchor = self._proxy:CheckBuffByKind(self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID)
    if shouldSpawnAnchor then
        self._proxy:RemoveBuff(self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID)
        self:SpawnNetiaWuyaAnchorMissile()
    end

    self:LeaveNetiaWuyaState("exit marker buff")
    self._netiaWuyaEnterRequested = false
    self._netiaWuyaExitRequested = false
    self._netiaWuyaForceExitRequested = false
    self._netiaDodgeButtonHitId = nil
    self._netiaWuyaEnterMarkerElapsed = 0
    self._netiaWuyaLongStayBuffApplied = false

    -- 7011411 的 Cover 会清除 7011408，故必须先清旧鸟表现、再创建退出表现。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_WUYA_EXIT_CLEAR_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_WUYA_EXIT_PRESENTATION_MAGIC_ID, 1)
end

-- 7011416 是一次性保底触发器：只有已取得 7011414 时才提前生成父弹。
-- 没有长期标记时立即移除触发器；生成失败则保留两者，避免丢失生成资格。
function XChar7011:TrySpawnNetiaWuyaAnchorMissileByFallbackBuff()
    if not self._proxy:CheckBuffByKind(self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID) then
        self._proxy:RemoveBuff(self._uuid, NETIA_WUYA_ANCHOR_FALLBACK_BUFF_ID)
        return false
    end

    if not self:SpawnNetiaWuyaAnchorMissile() then
        return false
    end

    self._proxy:RemoveBuff(self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID)
    self._proxy:RemoveBuff(self._uuid, NETIA_WUYA_ANCHOR_FALLBACK_BUFF_ID)
    return true
end

function XChar7011:ForceExitNetiaWuyaState(reason)
    if not self._isNetiaWuyaState or self._netiaWuyaForceExitRequested then
        return
    end

    self._netiaWuyaForceExitRequested = true
    self._netiaWuyaExitRequested = true
    -- 不强行播放 7011404；受击状态保持由 FSM 接管，只复用 7011413 的统一表现收口。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_WUYA_EXIT_MARKER_BUFF_ID, 1)
end

function XChar7011:OnNpcDamageEvent( launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
    elementType, realDamage, isCritical, skillActionId, magicTags,
    customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage,
        elementDamage, elementType, realDamage, isCritical,
        skillActionId, magicTags, customValue, partId)

    -- 仅响应“自己被其他单位命中”：忽略自己造成的伤害和其他单位之间的受击事件。
    if targetId ~= self._uuid or launcherId == self._uuid then
        return
    end

    -- 三个门槛：本窗口尚未成功、当前仍在 GP 动作、且帧事件开启的 GP 窗口 Buff 仍存在。
    if self._netiaGpTriggered
        or not self._proxy:CheckNpcCurrentAction(self._uuid, self._netiaGpActionId)
        or not self._proxy:CheckBuffByKind(self._uuid, self._netiaGpWindowBuffId) then
        return
    end

    -- 每次 GP 窗口内的有效敌方受击均以本次命中为单位返球；
    -- 之后窗口 Buff 会被移除，后续伤害自然不能再次通过本窗口 Gate。
    self:LaunchNetiaGpHitPauseMissile()
    self:GrantNetiaWuyaRewardBalls()

    -- 先锁定本次成功并关闭窗口；分支函数会在确认当前动作后统一中止原动作，
    -- 防止此处提前 Abort 导致分支函数失去 7011405 的动作上下文。
    self._netiaGpTriggered = true
    self._proxy:RemoveBuff(self._uuid, self._netiaGpWindowBuffId)

    -- GP 窗口内的敌方受击与激活鸟抵达共用同一套目标距离分支：
    -- 有近目标或无目标转 7011409，只有远目标转 7011410。
    local success = self:TryNetiaGpWindowHitAutoBranchNotCheck(self._netiaGpActionId)

    -- 分支释放失败时恢复防重标记；窗口 Buff 已移除，本次窗口不会再次派生。
    if not success then
        self._netiaGpTriggered = false
    end
end

-- BLUE11 长按帧事件入口：不再使用旧 SkillBuff 或 AfterTime 输入锁，
-- 而是切入一个同动画、CastTime 更长的内部 Action，由框架原生锁移动和转向。
function XChar7011:OnNpcSkillActionKeyframeSendEvent(launcherId, eventName, skillActionId, keyFrameId, skillId)
    -- 7011 的乌鸦状态只接受 7011412/7011413 标记 Buff；屏蔽共用基类遗留的直连帧事件，
    -- 避免旧表残留的 NetiaWuya* 名称绕过当前的 Buff 生命周期。
    if launcherId == self._uuid
        and (eventName == "NetiaWuyaEnter"
            or eventName == "NetiaWuyaReleaseCheck"
            or eventName == "NetiaWuyaExit") then
        return
    end

    Base.OnNpcSkillActionKeyframeSendEvent(self, launcherId, eventName, skillActionId, keyFrameId, skillId)

    -- 仅处理 7011406 自己发出的固定帧分支事件，避免其他技能同名事件误触发。
    if launcherId == self._uuid
        and eventName == NETIA_GP_SUCCESS_AUTO_BRANCH_EVENT
        and skillActionId == self._netiaGpSuccessActionId
        and self._proxy:CheckNpcCurrentAction(self._uuid, self._netiaGpSuccessActionId) then
        self:TryNetiaGpSuccessAutoBranch()
        return
    end

    if launcherId ~= self._uuid then
        return
    end

    if eventName == BLUE11_HOLD_TIMEOUT_EVENT then
        self:TryEnterExtendedCastTimeTimeout(7011601)
        return
    end

    if eventName == BLUE11_HOLD_ENTER_EVENT then
        self:TryEnterExtendedCastTimeHold(7011101)
        return
    end

    if eventName == NETIA_GP_CAST_SKILL_CHECK_EVENT then
        self:TryEnterNetiaCastSkillCheckByGP(skillActionId)
        return
    end

    if eventName == "NetiaExtendedCastTimeHoldTimeout" then
        self:TryEnterExtendedCastTimeTimeout(skillActionId)
        return
    end

    if eventName == "NetiaExtendedCastTimeHoldCheck" then
        self:TryEnterExtendedCastTimeHold(skillActionId)
    end
end

-- 长按资格由普通延长 CastTime 与 GP 专用检查共用：原动作必须仍在播放，
-- 且满足“当前连续按住 >= 0.2s”或“该原动作期间曾连续按住 >= 0.3s”。
function XChar7011:IsNetiaExtendedHoldQualified(sourceActionId, config)
    if not config or not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
        return false
    end

    local isHolding, holdTime = self._proxy:IsKeyHold(config.key)
    local isRealtimeHoldValid = isHolding and (holdTime or 0) >= self._extendedHoldMinDuration
    local hasHistoricalHold = self._extendedHoldHistoricalReachedByActionId[sourceActionId] == true
    if not isRealtimeHoldValid and not hasHistoricalHold then
        return false
    end

    return true
end

-- 在原动作的 CastTime 结束帧调用：长按成立时，从原 CastTime 局部位置切入内部 Hold Action。
function XChar7011:TryEnterExtendedCastTimeHold(sourceActionId)
    local config = self._extendedHoldConfigs[sourceActionId]
    if not config.castTimeEnd or not config.actionEndTime
        or not self:IsNetiaExtendedHoldQualified(sourceActionId, config) then
        return false
    end

    self._proxy:AbortAction(self._uuid, true)
    local success = self._proxy:CastActionEx(self._uuid, config.holdActionId, config.castTimeEnd, config.actionEndTime)
    if success then
        self._netiaExtendedHoldBeHitWindowActionId = config.holdActionId
        self._netiaExtendedHoldBeHitAnchorSpawned = false
    end
    return success
end

-- GP 红/蓝球在 0.5 秒帧调用。资格成立时正常从 7011613~7011616 起点进入延长 CastTime；
-- 未成立时，改从指定的 1 秒局部位置续播 7011108/09 或 7011208/09。
function XChar7011:TryEnterNetiaCastSkillCheckByGP(sourceActionId)
    local config = self._extendedHoldConfigs[sourceActionId]
    if not config or not config.gpFallbackActionId
        or not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
        return false
    end

    local isHoldQualified = self:IsNetiaExtendedHoldQualified(sourceActionId, config)
    self._proxy:AbortAction(self._uuid, true)

    if not isHoldQualified then
        return self._proxy:CastActionEx(
            self._uuid,
            config.gpFallbackActionId,
            config.gpFallbackStartTime,
            config.gpFallbackEndTime)
    end

    local success = self._proxy:CastActionEx(
        self._uuid,
        config.holdActionId,
        config.gpHoldActionStartTime or 0,
        config.gpHoldActionEndTime)
    if success then
        self._netiaExtendedHoldBeHitWindowActionId = config.holdActionId
        self._netiaExtendedHoldBeHitAnchorSpawned = false
    end
    return success
end

-- 内部延长 Action 到达其延长 CastTime 末尾时自动派生。只接受自己仍在该内部动作中的事件。
function XChar7011:TryEnterExtendedCastTimeTimeout(holdActionId)
    local config = self._extendedHoldConfigsByHoldActionId[holdActionId]
    if not config or not self._proxy:CheckNpcCurrentAction(self._uuid, holdActionId) then
        return false
    end

    self:ClearNetiaExtendedHoldBeHitWindow()
    self._proxy:AbortAction(self._uuid, true)
    return self._proxy:CastSkillActionNotCheck(self._uuid, self._extendedHoldTimeoutActionId, 0, 999)
end

-- 角色内事件 NetiaWuyaRecallHitAutoBranch：回收鸟命中自身时，直接按目标距离派生。
-- 7011407/7011408 的普通 Condition 要求前置动作是 7011406 且已进入时间轴 101，
-- 因此这条提前触发链需使用 NotCheck，但仍保留“当前必须是 Hold 动作”的保护。
function XChar7011:TryNetiaWuyaRecallHitAutoBranch(holdActionId)
    local config = self._extendedHoldConfigsByHoldActionId[holdActionId]
    if not config or not self._proxy:CheckNpcCurrentAction(self._uuid, holdActionId) then
        return false
    end

    return self:TryNetiaGpSuccessAutoBranchNotCheck(holdActionId)
end

-- 鸟碰撞触发的 GP 自动分支不经过 7011406 的 0.4 秒帧，
-- 因此必须跳过“前置 7011406 + Timing=101”的普通 Condition。
function XChar7011:TryNetiaGpSuccessAutoBranchNotCheck(expectedActionId)
    if not self._proxy:CheckNpcCurrentAction(self._uuid, expectedActionId) then
        return false
    end

    self._proxy:AbortAction(self._uuid, true)

    local targetId = self:GetNetiaActionTarget()
    local targetIsValid = targetId and targetId ~= 0 and self._proxy:CheckNpc(targetId)
    local actionId = self._netiaGpSuccessNearActionId
    if targetIsValid then
        local distance = self._proxy:GetNpcDistance(self._uuid, targetId, true)
        actionId = distance <= self._netiaGpSuccessNearDistance
            and self._netiaGpSuccessNearActionId
            or self._netiaGpSuccessFarActionId
    end

    local success
    if targetIsValid then
        success = self._proxy:CastSkillActionToNpcNotCheck(self._uuid, actionId, targetId, 0, 999)
    else
        -- 无目标与标准 GP 自动分支保持一致，进入近距离/原地后续动作 7011407。
        success = self._proxy:CastSkillActionNotCheck(self._uuid, actionId, 0, 999)
    end

    return success
end

-- 7011910 GP 窗口内的有效受击专用分支。敌方伤害与激活鸟抵达均从此处进入，
-- 并刻意绕过 7011409/7011410 的普通 Condition，避免被已中止的 7011405 前置条件拦截。
function XChar7011:TryNetiaGpWindowHitAutoBranchNotCheck(expectedActionId)
    if not self._proxy:CheckNpcCurrentAction(self._uuid, expectedActionId) then
        return false
    end

    self._proxy:AbortAction(self._uuid, true)

    local targetId = self:GetNetiaActionTarget()
    local targetIsValid = targetId and targetId ~= 0 and self._proxy:CheckNpc(targetId)
    local actionId = self._netiaGpWindowHitNearActionId
    if targetIsValid then
        local distance = self._proxy:GetNpcDistance(self._uuid, targetId, true)
        actionId = distance <= self._netiaGpSuccessNearDistance
            and self._netiaGpWindowHitNearActionId
            or self._netiaGpWindowHitFarActionId
    end

    if targetIsValid then
        return self._proxy:CastSkillActionToNpcNotCheck(self._uuid, actionId, targetId, 0, 999)
    end

    return self._proxy:CastSkillActionNotCheck(self._uuid, actionId, 0, 999)
end

-- GP 成功动作的自动派生：优先读取锁定目标，失效时回退当前战斗目标；仅以水平距离判定近远。
function XChar7011:TryNetiaGpSuccessAutoBranch()
    local targetId = self:GetNetiaActionTarget()
    local targetIsValid = targetId and targetId ~= 0 and self._proxy:CheckNpc(targetId)

    if targetIsValid then
        local distance = self._proxy:GetNpcDistance(self._uuid, targetId, true)
        if distance <= self._netiaGpSuccessNearDistance then
            -- 近距离动作必须带目标施放，保证朝向和目标上下文与当前目标一致。
            return self._proxy:CastActionToTarget(self._uuid, self._netiaGpSuccessNearActionId, targetId)
        end

        -- 远距离仍保留目标上下文；7011408 的表侧不要求目标，所以目标丢失时可走无目标施放。
        return self._proxy:CastActionToTarget(self._uuid, self._netiaGpSuccessFarActionId, targetId)
    end

    -- 无有效目标时进入 7011407；仅“目标有效但距离超过阈值”才会进入 7011408。
    -- 此处保留普通 CastAction，让 7011407 的动作裁决与其他 GP 分支一致。
    return self._proxy:CastAction(self._uuid, self._netiaGpSuccessNearActionId)
end

-- 7011105 正在其延长 CastTime 中时，松开 Ball2 进入 7011405。
-- 此时动作仍未 IsDone，框架已自然禁止移动和摇杆转向，不再调用输入屏蔽或 SystemFunc。
function XChar7011:Update(dt)
    Base.Update(self, dt)

    self:UpdateNetiaWuyaLongStay(dt)
    self:UpdateNetiaWuyaAnchorBackgroundRecall(dt)
    self:UpdateNetiaWuyaRecallMissiles()
    self:UpdateNetiaWuyaAnchorActivationByBallHold()

    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid) then
        return
    end

    self:UpdateExtendedCastTimeHoldHistory()
    self:UpdateNetiaAutoAddBalls()

    -- 任一内部延长 Action 都检测各自来源按钮的松开。按钮保持启用，目标动作可读取摇杆方向。
    for holdActionId, config in pairs(self._extendedHoldConfigsByHoldActionId) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, holdActionId) then
            local isHolding = self._proxy:IsKeyHold(config.key)
            if self._proxy:IsKeyUp(config.key) or not isHolding then
                self:ClearNetiaExtendedHoldBeHitWindow()
                self._proxy:AbortAction(self._uuid, true)
                self._proxy:CastSkillActionNotCheck(self._uuid, self._extendedHoldReleaseActionId, 0, 999)
            end
            return
        end
    end
end

-- 每次原技能独立记录：只要该技能尚未结束时曾连续按住到阈值，之后松开仍保留到检查帧。
function XChar7011:UpdateExtendedCastTimeHoldHistory()
    for sourceActionId, config in pairs(self._extendedHoldConfigs) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            local isHolding, holdTime = self._proxy:IsKeyHold(config.key)
            if isHolding and (holdTime or 0) >= self._extendedHoldHistoricalDuration then
                self._extendedHoldHistoricalReachedByActionId[sourceActionId] = true
            end
            return
        end
    end
end

-- 仅在涅媞娅为当前本地出战角色时累计；不会在后台角色或回退状态下偷跑计时。
function XChar7011:UpdateNetiaAutoAddBalls()
    local interval = self._netiaAutoBallInterval or 6
    local currentFightTime = self._proxy:GetFightTime()
    local lastAddTime = self._netiaAutoBallTimer or 0
    if currentFightTime - lastAddTime < interval then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_RED_BALL_MAGIC_ID, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_AUTO_ADD_BLUE_BALL_MAGIC_ID, 1, 0, 1)
    self._netiaAutoBallTimer = currentFightTime
end

-- 退出变鸟时生成父弹。父弹仅在涅媞娅切到后台后由 Lua 串行回收，前台不计生命周期。
-- 场上允许同时保留至多三枚；达到上限时才回收最早生成的一枚。
-- Lua 热更不会重新执行已存在角色实例的 InitNetiaChildConfig。
-- 因此单 UUID 改为列表后，所有入口都先补齐列表，并迁移旧字段，避免 Update 每帧对 nil 取长度。
function XChar7011:EnsureNetiaWuyaAnchorMissileUuids()
    -- 同步补齐回收动作表与可调参数，使已存在实例也能继续响应新逻辑。
    self._netiaWuyaAnchorActivationKeys = {
        ENpcOperationKey.Ball3,
        ENpcOperationKey.Ball1,
        ENpcOperationKey.Ball2,
    }
    self._netiaWuyaAnchorActivationHoldThreshold = self._netiaWuyaAnchorActivationHoldThreshold or 0.3
    self._netiaWuyaAnchorActivationForwardAngle = self._netiaWuyaAnchorActivationForwardAngle or 90
    self._netiaWuyaAnchorActivationTriggeredByKey = self._netiaWuyaAnchorActivationTriggeredByKey or {}
    self._netiaWuyaAnchorBackgroundRecallInterval = self._netiaWuyaAnchorBackgroundRecallInterval or 5
    self._netiaWuyaAnchorMaxCount = self._netiaWuyaAnchorMaxCount or 3
    self._netiaWuyaRecallArrivalDistance = self._netiaWuyaRecallArrivalDistance or 0.25
    self._netiaWuyaLongStayDuration = self._netiaWuyaLongStayDuration or 2
    self._netiaWuyaEnterMarkerElapsed = self._netiaWuyaEnterMarkerElapsed or 0
    self._netiaWuyaLongStayBuffApplied = self._netiaWuyaLongStayBuffApplied or false

    if type(self._netiaWuyaAnchorMissileUuids) ~= "table" then
        self._netiaWuyaAnchorMissileUuids = {}

        local legacyUuid = self._netiaWuyaAnchorMissileUuid
        if legacyUuid and legacyUuid ~= 0 and self._proxy:CheckActorExist(legacyUuid) then
            table.insert(self._netiaWuyaAnchorMissileUuids, legacyUuid)
        end
        self._netiaWuyaAnchorMissileUuid = nil
    end

    if type(self._netiaWuyaRecallMissileUuids) ~= "table" then
        self._netiaWuyaRecallMissileUuids = {}
    end
    if type(self._netiaWuyaRecallRedeployOnMissByUuid) ~= "table" then
        self._netiaWuyaRecallRedeployOnMissByUuid = {}
    end

    self._netiaWuyaAnchorBackgroundRecallActive = self._netiaWuyaAnchorBackgroundRecallActive == true
    self._netiaWuyaAnchorBackgroundRecallElapsed = self._netiaWuyaAnchorBackgroundRecallElapsed or 0
    return self._netiaWuyaAnchorMissileUuids
end

-- 球技能按钮连续按住达到阈值后，激活相机正前方优先的一枚父弹；同一次按压只触发一次。
function XChar7011:UpdateNetiaWuyaAnchorActivationByBallHold()
    self:EnsureNetiaWuyaAnchorMissileUuids()
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid) then
        return
    end

    for _, key in ipairs(self._netiaWuyaAnchorActivationKeys or {}) do
        local isHolding, holdTime = self._proxy:IsKeyHold(key)
        if isHolding then
            if not self._netiaWuyaAnchorActivationTriggeredByKey[key]
                and (holdTime or 0) >= self._netiaWuyaAnchorActivationHoldThreshold then
                self._netiaWuyaAnchorActivationTriggeredByKey[key] = true
                if key == ENpcOperationKey.Ball3 and self:IsNetiaYellowBallCurrentSkill() then
                    -- 黄球长按会同时激活场上全部 7011901 父弹；
                    -- 每枚均按生命周期结束回收，不允许命中后重部署父弹。
                    self:RecallAllNetiaWuyaAnchorMissilesByLifetime()
                else
                    self:RecallNetiaWuyaAnchorMissile()
                end
            end
        else
            self._netiaWuyaAnchorActivationTriggeredByKey[key] = false
        end
    end
end

-- 只有 7011412 仍存在的入鸟阶段才累计；达到阈值后仅添加一次 7011414，直到下一次退出清除。
function XChar7011:UpdateNetiaWuyaLongStay(dt)
    self:EnsureNetiaWuyaAnchorMissileUuids()
    if self._netiaWuyaLongStayBuffApplied
        or not self._proxy:CheckBuffByKind(self._uuid, NETIA_WUYA_ENTER_MARKER_BUFF_ID) then
        return
    end

    self._netiaWuyaEnterMarkerElapsed = (self._netiaWuyaEnterMarkerElapsed or 0) + (dt or 0)
    if self._netiaWuyaEnterMarkerElapsed < self._netiaWuyaLongStayDuration then
        return
    end

    -- 热更或重复回调时，已存在的标记不能再次触发提示特效。
    if self._proxy:CheckBuffByKind(self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID) then
        self._netiaWuyaLongStayBuffApplied = true
        return
    end

    self._netiaWuyaLongStayBuffApplied = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_WUYA_LONG_STAY_BUFF_ID, 1)
    -- 玩家角色 PlaceId 为 0，不能调用 BindNpcEffect；由短时 Buff 绑定到 NPC 根节点。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NETIA_WUYA_LONG_STAY_PRESENTATION_MAGIC_ID, 1)
end

-- 为新父弹腾出队列槽位。满 3 枚时，先把最老父弹转成回收鸟，成功后才移出记录。
function XChar7011:ReserveNetiaWuyaAnchorMissileSlot()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    self:PruneNetiaWuyaAnchorMissiles()

    while #anchorUuids >= self._netiaWuyaAnchorMaxCount do
        local oldestUuid = anchorUuids[1]
        -- 满三枚时，最早父弹必须先成功转为回收鸟，才允许为新父弹腾出位置。
        if not self:TriggerNetiaWuyaAnchorRecallMissile(oldestUuid, false) then
            return false
        end
        table.remove(anchorUuids, 1)
    end

    return anchorUuids
end

function XChar7011:SpawnNetiaWuyaAnchorMissile()
    local anchorUuids = self:ReserveNetiaWuyaAnchorMissileSlot()
    if not anchorUuids then
        return false
    end

    local success, missileUuid = self._proxy:LaunchMissile(
        self._uuid,
        self._uuid,
        NETIA_WUYA_ANCHOR_MISSILE_ID,
        NETIA_WUYA_ANCHOR_MISSILE_ID,
        1
    )
    local spawned = success and missileUuid and missileUuid ~= 0
    if spawned then
        table.insert(anchorUuids, missileUuid)
    end
    return spawned
end

-- 登记 DoCreateChildMissile 实际创建出的回收鸟；接口成功但列表为空时视为创建失败。
function XChar7011:RegisterNetiaWuyaRecallMissiles(createdMissileList, canRedeployOnMiss)
    if createdMissileList == nil or createdMissileList.Count <= 0 then
        return false
    end

    local registered = false
    for index = 0, createdMissileList.Count - 1 do
        local missileUuid = createdMissileList[index]
        if missileUuid and missileUuid ~= 0 then
            table.insert(self._netiaWuyaRecallMissileUuids, missileUuid)
            self._netiaWuyaRecallRedeployOnMissByUuid[missileUuid] = canRedeployOnMiss == true
            registered = true
        end
    end
    return registered
end

-- 父弹转回收鸟的唯一入口。长按来源有专用回收鸟时，经桥接父弹走 Child/Inherit 链；
-- 未识别来源仍复用旧父弹自身的默认 7011902 Child 链。
function XChar7011:TriggerNetiaWuyaAnchorRecallMissile(anchorUuid, canRedeployOnMiss, recallMissileId)
    if not self._proxy:CheckActorExist(anchorUuid) then
        return false
    end

    local templateSuccess, templateId = self._proxy:MissileUUIDToTemplateId(anchorUuid)
    if templateSuccess and (templateId == NETIA_WUYA_ANCHOR_MISSILE_ID
        or templateId == NETIA_WUYA_REDEPLOY_ANCHOR_MISSILE_ID) then
        recallMissileId = recallMissileId or NETIA_WUYA_RECALL_MISSILE_ID
        local bridgeParentId = NETIA_WUYA_BRIDGE_PARENT_ID_BY_RECALL_MISSILE_ID[recallMissileId]
        local childParentUuid = anchorUuid
        local bridgeParentUuid = 0

        if bridgeParentId then
            local positionSuccess, anchorPosition = self._proxy:TryGetMissilePositionByUUID(anchorUuid)
            if not positionSuccess or not anchorPosition then
                return false
            end

            -- 用普通 NPC -> NPC 发射建立动态 XTargetNpc，再立刻移至旧父弹当前位置。
            -- 桥接父弹本身不做碰撞，仅承载其唯一 ChildId 的 Inherit 发射上下文。
            local launchSuccess, spawnedBridgeUuid = self._proxy:LaunchMissile(
                self._uuid,
                self._uuid,
                NETIA_WUYA_ANCHOR_MISSILE_ID,
                bridgeParentId,
                1
            )
            if not launchSuccess or not spawnedBridgeUuid or spawnedBridgeUuid == 0 then
                return false
            end

            self._proxy:SetMissilePosition(spawnedBridgeUuid, anchorPosition)
            childParentUuid = spawnedBridgeUuid
            bridgeParentUuid = spawnedBridgeUuid
        end

        local childSuccess, createdMissileList = self._proxy:DoCreateChildMissile(childParentUuid)
        local registered = childSuccess and self:RegisterNetiaWuyaRecallMissiles(createdMissileList, canRedeployOnMiss)
        if not registered then
            if bridgeParentUuid ~= 0 and self._proxy:CheckActorExist(bridgeParentUuid) then
                self._proxy:DestroyMissileByUUID(bridgeParentUuid)
            end
            return false
        end

        if bridgeParentUuid ~= 0 and self._proxy:CheckActorExist(bridgeParentUuid) then
            self._proxy:DestroyMissileByUUID(bridgeParentUuid)
        end
        self._proxy:DestroyMissileByUUID(anchorUuid)
        return true
    end

    return false
end

function XChar7011:RemoveNetiaWuyaRecallMissileUuid(missileUuid)
    local recallUuids = self._netiaWuyaRecallMissileUuids
    local redeployByUuid = self._netiaWuyaRecallRedeployOnMissByUuid
    local canRedeploy = type(redeployByUuid) == "table" and redeployByUuid[missileUuid] == true
    if type(recallUuids) ~= "table" then
        return canRedeploy
    end

    for index = #recallUuids, 1, -1 do
        if recallUuids[index] == missileUuid then
            table.remove(recallUuids, index)
            break
        end
    end
    if type(redeployByUuid) == "table" then
        redeployByUuid[missileUuid] = nil
    end
    return canRedeploy
end

function XChar7011:GetNetiaWuyaRecallCanRedeploy(missileUuid)
    local redeployByUuid = self._netiaWuyaRecallRedeployOnMissByUuid
    return type(redeployByUuid) == "table" and redeployByUuid[missileUuid] == true
end

-- 自身碰撞被框架跳过时，按回收鸟与涅媞娅的水平距离完成回收。
function XChar7011:UpdateNetiaWuyaRecallMissiles()
    local recallUuids = self._netiaWuyaRecallMissileUuids
    if type(recallUuids) ~= "table" then
        return
    end

    for index = #recallUuids, 1, -1 do
        local missileUuid = recallUuids[index]
        if not self._proxy:CheckActorExist(missileUuid) then
            self:RemoveNetiaWuyaRecallMissileUuid(missileUuid)
        else
            local positionSuccess, missilePosition = self._proxy:TryGetMissilePositionByUUID(missileUuid)
            if positionSuccess
                and self._proxy:GetNpcToPositionDistance(self._uuid, missilePosition, true) <= self._netiaWuyaRecallArrivalDistance then
                self:HandleNetiaWuyaRecallMissileArrive(missileUuid)
            end
        end
    end
end

-- 长按球技能按钮时，将最老父弹生成对应时长模板的回收鸟。
-- 未识别来源技能时回退到 7011902；每一枚回收鸟创建成功后才删对应父弹。
-- 取得当前长按对应的来源技能。延长动作期间优先读取 SubscribeSkill，
-- 这样当前 Action 已经切到 70116xx 时仍能回溯到原始球技能。
function XChar7011:GetNetiaWuyaRecallMissileIdByCurrentSkill()
    local success, sourceSkillId = self._proxy:TryGetCurrentActionSubscribeSkill(self._uuid)
    if success and NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[sourceSkillId] then
        return NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[sourceSkillId]
    end

    local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        local holdConfig = self._extendedHoldConfigsByHoldActionId[currentActionId]
        if holdConfig and NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[holdConfig.sourceActionId] then
            return NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[holdConfig.sourceActionId]
        end
        if NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[currentActionId] then
            return NETIA_WUYA_RECALL_MISSILE_ID_BY_SOURCE_SKILL[currentActionId]
        end
    end

    return NETIA_WUYA_RECALL_MISSILE_ID
end

function XChar7011:IsNetiaYellowBallCurrentSkill()
    local success, sourceSkillId = self._proxy:TryGetCurrentActionSubscribeSkill(self._uuid)
    if success and NETIA_YELLOW_BALL_SKILL_IDS[sourceSkillId] then
        return true
    end

    local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    return hasAction and NETIA_YELLOW_BALL_SKILL_IDS[currentActionId] == true
end

-- 黄球长按专用：逐枚触发场上所有父弹的生命周期结束回收。
-- 先复制 UUID，避免 Trigger 成功后修改原队列导致遍历跳项。
function XChar7011:RecallAllNetiaWuyaAnchorMissilesByLifetime()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    self:PruneNetiaWuyaAnchorMissiles()

    local pendingUuids = {}
    for _, anchorUuid in ipairs(anchorUuids) do
        table.insert(pendingUuids, anchorUuid)
    end

    local recalledAny = false
    for _, anchorUuid in ipairs(pendingUuids) do
        -- false 表示回收鸟命中后只销毁，绝不重部署 7011903 父弹。
        if self:TriggerNetiaWuyaAnchorRecallMissile(anchorUuid, false) then
            for index = #anchorUuids, 1, -1 do
                if anchorUuids[index] == anchorUuid then
                    table.remove(anchorUuids, index)
                    break
                end
            end
            recalledAny = true
        end
    end

    return recalledAny
end

-- 返回相机正前方扇形内夹角最小的父弹；扇形为空时，回退到全场夹角最小的父弹。
-- 同角度时保留数组先后顺序，作为稳定的最终决胜规则。
function XChar7011:GetNetiaWuyaAnchorMissileUuidByCameraForward()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    self:PruneNetiaWuyaAnchorMissiles()

    local forwardUuid = nil
    local forwardDeviation = nil
    local fallbackUuid = nil
    local fallbackDeviation = nil
    local halfForwardAngle = (self._netiaWuyaAnchorActivationForwardAngle or 90) * 0.5

    for _, anchorUuid in ipairs(anchorUuids) do
        local success, position = self._proxy:TryGetMissilePositionByUUID(anchorUuid)
        if success and position then
            local cameraAngle = self._proxy:GetCameraAngleFromPos(position, true)
            local deviation = math.min(cameraAngle, 360 - cameraAngle)
            if not fallbackDeviation or deviation < fallbackDeviation then
                fallbackUuid = anchorUuid
                fallbackDeviation = deviation
            end
            if deviation <= halfForwardAngle
                and (not forwardDeviation or deviation < forwardDeviation) then
                forwardUuid = anchorUuid
                forwardDeviation = deviation
            end
        end
    end

    return forwardUuid or fallbackUuid
end

function XChar7011:RecallNetiaWuyaAnchorMissile()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    local selectedUuid = self:GetNetiaWuyaAnchorMissileUuidByCameraForward()
    if not selectedUuid then
        return false
    end

    local recallMissileId = self:GetNetiaWuyaRecallMissileIdByCurrentSkill()
    local recalled = self:TriggerNetiaWuyaAnchorRecallMissile(selectedUuid, true, recallMissileId)
    if recalled then
        for index, anchorUuid in ipairs(anchorUuids) do
            if anchorUuid == selectedUuid then
                table.remove(anchorUuids, index)
                break
            end
        end
    end

    return recalled
end

-- 父弹被强制回收或已被销毁时，先清 Lua 记录，避免下一次后台回收误用过期 UUID。
function XChar7011:PruneNetiaWuyaAnchorMissiles()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    for index = #anchorUuids, 1, -1 do
        if not self._proxy:CheckActorExist(anchorUuids[index]) then
            table.remove(anchorUuids, index)
        end
    end
end

-- 仅后台时处理父弹：每次只给当前最老的一枚累计 5 秒；成功转为回收鸟后，下一枚重新开始 5 秒。
-- 前台或重新登场时该队列已在 OnSwitchChar 清空计时，因此父弹没有 Lua 生命周期。
function XChar7011:UpdateNetiaWuyaAnchorBackgroundRecall(dt)
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    self:PruneNetiaWuyaAnchorMissiles()
    if not self._netiaWuyaAnchorBackgroundRecallActive then
        return
    end

    local oldestUuid = anchorUuids[1]
    if not oldestUuid then
        self._netiaWuyaAnchorBackgroundRecallElapsed = 0
        self._netiaWuyaAnchorBackgroundRecallUuid = nil
        return
    end

    if self._netiaWuyaAnchorBackgroundRecallUuid ~= oldestUuid then
        self._netiaWuyaAnchorBackgroundRecallUuid = oldestUuid
        self._netiaWuyaAnchorBackgroundRecallElapsed = 0
    end

    self._netiaWuyaAnchorBackgroundRecallElapsed = self._netiaWuyaAnchorBackgroundRecallElapsed + (dt or 0)
    if self._netiaWuyaAnchorBackgroundRecallElapsed < self._netiaWuyaAnchorBackgroundRecallInterval then
        return
    end

    -- false 表示后台寿命回收绝不允许命中后重部署父弹。
    if self:TriggerNetiaWuyaAnchorRecallMissile(oldestUuid, false) then
        table.remove(anchorUuids, 1)
        self._netiaWuyaAnchorBackgroundRecallElapsed = 0
        self._netiaWuyaAnchorBackgroundRecallUuid = nil
    end
end

-- 角色脚本销毁时统一回收全部遗留父弹，避免无生命周期父弹跨脚本残留。
function XChar7011:ClearNetiaWuyaAnchorMissile()
    local anchorUuids = self:EnsureNetiaWuyaAnchorMissileUuids()
    for index = #anchorUuids, 1, -1 do
        local anchorUuid = anchorUuids[index]
        if self._proxy:CheckActorExist(anchorUuid) then
            self._proxy:DestroyMissileByUUID(anchorUuid)
        end
    end

    self._netiaWuyaAnchorMissileUuids = {}
    for index = #self._netiaWuyaRecallMissileUuids, 1, -1 do
        local recallUuid = self._netiaWuyaRecallMissileUuids[index]
        if self._proxy:CheckActorExist(recallUuid) then
            self._proxy:DestroyMissileByUUID(recallUuid)
        end
    end
    self._netiaWuyaRecallMissileUuids = {}
    self._netiaWuyaRecallRedeployOnMissByUuid = {}
    self._netiaWuyaAnchorBackgroundRecallActive = false
    self._netiaWuyaAnchorBackgroundRecallElapsed = 0
    self._netiaWuyaAnchorBackgroundRecallUuid = nil
end

-- 角色销毁或脚本重载时回收遗留父弹，避免无生命周期父弹跨角色脚本残留。
function XChar7011:Terminate()
    self:ClearNetiaWuyaAnchorMissile()
    Base.Terminate(self)
end

-- 返回已注册的角色类，供 DLC 脚本管理器创建 7011 的运行时脚本实例。
return XChar7011
