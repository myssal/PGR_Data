---@class XRelinkLevelSettlement Relink关卡结算模块，统一管理胜利表现、连续作战路由、结算与跨关数据继承。
-- Logic接入：Ctor中New(proxy)，Init中InitPortal(config, playerDefeat)，传入本关已有的掉线累计实例，胜利后Update(dt)推进表现流程。
-- 需要宝箱的小怪关额外调用InitTreasureChest(config)，胜利时使用StartTreasureChest(nextLevelId)。
-- BOSS保留自身死亡与掉落表现，掉落开始时调用StartPortalAfterDrop(nextLevelId, dropDuration)，掉落结束后与小怪房共用传送门和结束流程。
-- 路由、结算和数据继承为静态方法，传入proxy调用GetNextLevelId、Settle、SaveSwitchLevelData、SwitchLevel和RestoreInheritedTeamWorkEnergy。
-- Present仅引用本模块的状态、记忆键和屏幕特效常量，不调用Logic侧结算与切关接口。
-- 生成位置优先读取Center和PB1；两者均缺失时，创建时再读取有效玩家位置，最终回退至世界原点。
local XRelinkLevelSettlement = XClass(nil, "XRelinkLevelSettlement")
local Timer = require("Level/Common/XTaskScheduler")

local TEAM_WORK_ENERGY_BB_KEY = 902590 -- 跨关暂存团队技能量。
local TEAM_WORK_ENERGY_VALID_BB_KEY = 902591 -- 标记数据等待目标关恢复，恢复后清零。
local INHERIT_PLAYER_ENERGIES = { ENpcEnergy.Life, ENpcEnergy.ExSkillPoint }

XRelinkLevelSettlement.ProgressMemoryKey = 902501 -- 同步给Present的传送门进度（0~100整数）。
XRelinkLevelSettlement.StateMemoryKey = 902502 -- 同步给Present的传送门状态。
XRelinkLevelSettlement.PlayerFadeDelayMemoryKey = 902503 -- 同步给Present的玩家淡出前等待秒数。
XRelinkLevelSettlement.PlayerFadeDurationMemoryKey = 902504 -- 同步给Present的玩家模型淡出秒数。
XRelinkLevelSettlement.State = { Idle = 0, Charging = 1, ChargeComplete = 2, PlayingScreenEffect = 3 }
XRelinkLevelSettlement.ScreenEffectId = 900102
XRelinkLevelSettlement.Result = { SwitchLevel = "SwitchLevel", FinishFight = "FinishFight" }

local DEFAULT_PORTAL_CONFIG = {
    chargeDuration = 30, -- 1倍速下进度从0涨到100所需秒数，不含startDelay；实际速度乘以人数倍率，必须大于0。
    startDelay = 1, -- 主传送门创建后，到开始增长充能进度的等待秒数。
    portalDelayAfterDrop = 5, -- 小怪房宝箱或BOSS装备掉落表现结束后，到启动传送门或无下一关结束流程的公共等待秒数。
    radius = 5, -- 玩家计数范围的球形半径，单位米，包含高度差；以结算点为中心，不受特效Y轴偏移影响。
    playerFadeDelay = 1.7, -- 主传送门移除后，到开始淡出全队玩家模型的等待秒数；支持0，负数按0处理。
    playerFadeDuration = 0.2, -- 玩家模型从可见到透明的持续秒数，结束后隐藏收尾；必须大于0，否则回退默认值。
    screenDelay = 2, -- 主传送门移除后，到播放传送屏幕特效的等待秒数；与玩家淡出流程独立计时。
    switchDelay = 1.5, -- 进入屏幕特效播放阶段后，到返回切关结果的等待秒数。
    finishDelayWithoutNextLevel = 3, -- 无下一关时，从调用StartPortal到返回结束战斗结果的等待秒数；不创建传送门。
    portalEffectRefId = 9025001, -- 主传送门的脚本特效引用ID，用于查重和移除，须与同关卡其他特效引用区分。
    rangeEffectRefId = 9025002, -- 范围提示特效的脚本引用ID，用于查重和移除，须与同关卡其他特效引用区分。
    portalEffectName = "FxRelinkChuansongmen", -- 主传送门特效资源名，开始传送门流程时创建，充能满后移除。
    rangeEffectName = "FxBlockedBarBlull01", -- 范围提示特效资源名；充能时范围内有人才显示，充能满后保持至玩家开始淡出。
    portalEffectOffsetY = 0.5, -- 主传送门特效相对结算点的Y轴偏移，单位米，正值向上。
    rangeEffectOffsetY = 0.1, -- 范围提示特效相对结算点的Y轴偏移，单位米，正值向上。
    chargeMultiplierByPlayerCount = { -- 充能倍率表：外层键为符合在线宽限规则的总玩家数，内层键为其中当前在线且位于传送门范围内的玩家数，值为倍率；未配置的组合使用1倍。
        [1] = { [1] = 10 }, -- 局内共1名玩家：范围内1人时为10倍。
        [2] = { [1] = 5, [2] = 10 }, -- 局内共2名玩家：范围内1人时为5倍，范围内2人时为10倍。
        [3] = { [1] = 3, [2] = 6, [3] = 10 } -- 局内共3名玩家：范围内1人时为3倍，范围内2人时为6倍，范围内3人时为10倍。
    }
}

local DEFAULT_TREASURE_CHEST_CONFIG = {
    npcTemplateId = 9907, -- 宝箱NPC模板ID；生成的实体隐藏模型并设为无敌，用于定位和触发装备掉落。
    npcCamp = ENpcCampType.Camp1, -- 宝箱NPC生成时所属的阵营。
    bornRotation = { x = 0, y = 0, z = 0 }, -- 宝箱NPC、外观和爆炸特效共用的生成欧拉角，单位度；x、y、z分别为绕对应轴的旋转角，y控制水平朝向。
    appearanceEffectRefId = 9025003, -- 宝箱外观特效的脚本引用ID，用于查重和移除，须与同关卡其他特效引用区分。
    appearanceEffectName = "FxRelinkBaoxiang", -- 宝箱外观特效资源名，宝箱流程开始时创建，触发掉落时移除。
    explosionEffectRefId = 9025004, -- 宝箱爆炸特效的脚本引用ID，用于查重和移除，须与同关卡其他特效引用区分。
    explosionEffectName = "FxRelinkBossDiex3S", -- 宝箱爆炸表现使用的特效资源名。
    explosionEffectYOffset = 1.3, -- 爆炸特效相对宝箱NPC位置的Y轴偏移，单位米；NPC无效时以结算点为基准。
    explosionDelay = 2, -- 宝箱流程开始、外观特效创建后，到播放爆炸特效的等待秒数。
    dropDelayAfterExplosion = 0.2, -- 爆炸特效开始后，到移除宝箱外观、触发装备掉落并销毁宝箱NPC的等待秒数。
    dropDuration = 2.4, -- 装备从开始掉出到最后一帧齐爆的持续秒数；与dropDelayAfterExplosion相加后为爆炸开始至最后一帧掉落的总时间。
    explosionEffectDuration = 5, -- 爆炸特效从创建到脚本主动移除的持续秒数，与掉落延迟独立计时。
}

-- 判断命名点位是否有效；底层接口在点位不存在时返回世界原点，故原点视为未配置并继续执行回退。
local function IsNamedSpotValid(position)
    return position and (position.x ~= 0 or position.y ~= 0 or position.z ~= 0)
end

local function CopyConfigValue(value) -- 递归复制配置值，避免不同关卡实例共享并误改默认嵌套表。
    if type(value) ~= "table" then return value end
    local copiedValue = {}
    for key, childValue in pairs(value) do copiedValue[key] = CopyConfigValue(childValue) end
    return copiedValue
end

local function BuildConfig(defaultConfig, overrideConfig) -- 合并默认配置与关卡覆写字段，并为嵌套表创建独立副本。
    local mergedConfig = CopyConfigValue(defaultConfig)
    if overrideConfig then
        for key, value in pairs(overrideConfig) do mergedConfig[key] = CopyConfigValue(value) end
    end
    return mergedConfig
end

---@param proxy XDlcCSharpFuncs
function XRelinkLevelSettlement:Ctor(proxy) -- 保存脚本代理并创建结算流程内部延时任务使用的计时器。
    self._proxy = proxy
    self._timer = Timer.New(proxy)
end

---@param config table|nil @传送门可选覆写配置。
---@param playerDefeat XRelinkPlayerDefeat|nil @本关已有的掉线累计实例；不传时沿用原人数统计。
function XRelinkLevelSettlement:InitPortal(config, playerDefeat) -- 接入本关在线宽限记录，初始化传送门状态和点位，并同步玩家淡出时序。
    self._playerDefeat = playerDefeat
    self._portalConfig = BuildConfig(DEFAULT_PORTAL_CONFIG, config)
    self._portalConfig.finishDelayWithoutNextLevel = math.max(0, self._portalConfig.finishDelayWithoutNextLevel)
    self._portalConfig.portalDelayAfterDrop = math.max(0, self._portalConfig.portalDelayAfterDrop)
    self._portalConfig.playerFadeDelay = math.max(0, self._portalConfig.playerFadeDelay)
    if self._portalConfig.playerFadeDuration <= 0 then
        self._portalConfig.playerFadeDuration = DEFAULT_PORTAL_CONFIG.playerFadeDuration -- 避免底层淡出以0时长计算透明度。
    end
    self._portalState = XRelinkLevelSettlement.State.Idle
    self._portalProgress = 0
    self._hasScheduledPortalAfterDrop = false
    self._portalNextLevelIdAfterDrop = nil
    self:InitSettlementCenter()
    self._proxy:SetLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDelayMemoryKey, self._portalConfig.playerFadeDelay)
    self._proxy:SetLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDurationMemoryKey, self._portalConfig.playerFadeDuration)
    self._proxy:SetLevelMemoryInt(XRelinkLevelSettlement.ProgressMemoryKey, 0)
    self._proxy:SetLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey, XRelinkLevelSettlement.State.Idle)
end

---@param config table|nil @宝箱可选覆写配置。
function XRelinkLevelSettlement:InitTreasureChest(config) -- 初始化宝箱配置及运行状态，仅需要宝箱表现的小怪关调用。
    self._treasureChestConfig = BuildConfig(DEFAULT_TREASURE_CHEST_CONFIG, config)
    self._hasStartedTreasureChest = false
    self._hasPlayedTreasureChestExplosion = false
    self._hasPlayedTreasureChestDrop = false
    self._hasFinishedTreasureChestDrop = false
    self._treasureChestNpcUUID = 0
    self._treasureChestNextLevelId = nil
end

---@param nextLevelId number|nil @掉落结束后传送门前往的下一关ID；为空时进入公共延迟通关流程。
---@param dropDuration number|nil @装备掉落表现持续秒数；为空或0表示掉落已完成，立即开始公共传送门延迟。
function XRelinkLevelSettlement:StartPortalAfterDrop(nextLevelId, dropDuration) -- 等待装备掉落完整播放后，再开始公共传送门延迟并统一进入后续流程。
    if self._hasScheduledPortalAfterDrop or self._portalState ~= XRelinkLevelSettlement.State.Idle then return end
    self._hasScheduledPortalAfterDrop = true
    self._portalNextLevelIdAfterDrop = nextLevelId
    local normalizedDropDuration = math.max(0, dropDuration or 0)
    if normalizedDropDuration > 0 then
        self._timer:Schedule(normalizedDropDuration, self, self.OnDropFinishedBeforePortal)
    else
        self:OnDropFinishedBeforePortal()
    end
end

function XRelinkLevelSettlement:OnDropFinishedBeforePortal() -- 装备掉落表现结束后才开始计算公共传送门延迟。
    self._timer:Schedule(self._portalConfig.portalDelayAfterDrop, self, self.OnPortalDelayAfterDropFinished)
end

function XRelinkLevelSettlement:OnPortalDelayAfterDropFinished() -- 掉落后公共等待结束时启动传送门；无下一关时由StartPortal进入延迟通关状态。
    self:StartPortal(self._portalNextLevelIdAfterDrop)
end

function XRelinkLevelSettlement:InitSettlementCenter() -- 初始化时按Center、PB1顺序缓存结算生成点；无命名点时延后至实际生成时读取玩家位置。
    local center = self._proxy:GetSpotByName("Center")
    if IsNamedSpotValid(center) then
        self._settlementCenter = center
        return
    end

    local playerBornPoint = self._proxy:GetSpotByName("PB1")
    if IsNamedSpotValid(playerBornPoint) then
        self._settlementCenter = playerBornPoint
        XLog.Warning("胜利结算未配置Center点位，已使用PB1生成宝箱和传送门")
        return
    end

    self._settlementCenter = nil
    XLog.Warning("胜利结算未配置Center或PB1点位，将在生成时尝试使用玩家位置")
end

---@return table @宝箱和传送门共用的生成位置，优先使用初始化缓存的命名点位。
function XRelinkLevelSettlement:GetSettlementCenter() -- 在命名点位均缺失时读取任意有效玩家位置，并在完全缺失时回退至世界原点。
    if self._settlementCenter then return self._settlementCenter end

    local playerNpcList = self._proxy:GetPlayerNpcList() or {}
    for _, npcId in ipairs(playerNpcList) do
        if self._proxy:CheckNpc(npcId) then
            local position = self._proxy:GetNpcPosition(npcId)
            if position then
                self._settlementCenter = position
                XLog.Warning("胜利结算使用玩家位置生成宝箱和传送门")
                return self._settlementCenter
            end
        end
    end

    self._settlementCenter = { x = 0, y = 0, z = 0 }
    XLog.Warning("胜利结算无法获取点位或玩家位置，已回退至世界原点")
    return self._settlementCenter
end

---@param nextLevelId number|nil @有下一关时使用传送门流程；为空时沿用胜利延时结束战斗。
function XRelinkLevelSettlement:StartPortal(nextLevelId) -- 单独启动传送门流程，不会创建或等待宝箱，并使用公共结算生成点。
    if self._portalState ~= XRelinkLevelSettlement.State.Idle then return end
    if not nextLevelId then
        self._finishDelayRemaining = self._portalConfig.finishDelayWithoutNextLevel
        self._portalState = "FinishDelay"
        return
    end

    self._portalCenter = self:GetSettlementCenter()
    self._portalStartDelayRemaining = self._portalConfig.startDelay
    self._portalState = XRelinkLevelSettlement.State.Charging
    self:SetPortalEffectVisible(
        self._portalConfig.portalEffectRefId,
        self._portalConfig.portalEffectName,
        true,
        self._portalConfig.portalEffectOffsetY
    )
    self._proxy:SetLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey, self._portalState)
    self:RefreshPortalRangeEffect()
end

---@param nextLevelId number|nil @宝箱流程结束后传送门前往的下一关ID。
function XRelinkLevelSettlement:StartTreasureChest(nextLevelId) -- 启动小怪房宝箱流程，使用公共结算生成点并在掉落结束后启动传送门。
    if not self._treasureChestConfig or self._hasStartedTreasureChest then return end
    self._hasStartedTreasureChest = true
    self._treasureChestNextLevelId = nextLevelId
    local center = self:GetSettlementCenter()

    local config = self._treasureChestConfig
    self._treasureChestNpcUUID = self._proxy:GenerateNpc(
        config.npcTemplateId,
        config.npcCamp,
        center,
        config.bornRotation,
        true
    )
    if self._treasureChestNpcUUID and self._treasureChestNpcUUID ~= 0
        and self._proxy:CheckNpc(self._treasureChestNpcUUID) then
        self._proxy:AddNpcFlag(self._treasureChestNpcUUID, ENpcFlag.Invincible)
        self._proxy:SetRLNpcActive(self._treasureChestNpcUUID, false)
    end
    self:CreateTreasureChestEffect(
        config.appearanceEffectRefId,
        config.appearanceEffectName,
        center,
        0
    )
    self._timer:Schedule(config.explosionDelay, self, self.PlayTreasureChestExplosion)
end

---@param effectRefId number @关卡特效引用ID。
---@param effectName string @特效资源名。
---@param position table @特效生成位置。
---@param offsetY number @Y轴偏移。
function XRelinkLevelSettlement:CreateTreasureChestEffect(effectRefId, effectName, position, offsetY) -- 按宝箱配置创建服务端同步的关卡特效并防止引用重复。
    if self._proxy:CheckLevelEffectExist(effectRefId) then return end
    local rotation = self._treasureChestConfig.bornRotation
    self._proxy:CreateLevelEffect(
        effectRefId,
        effectName,
        position.x,
        position.y + (offsetY or 0),
        position.z,
        rotation.x,
        rotation.y,
        rotation.z,
        0,
        0,
        0
    )
end

function XRelinkLevelSettlement:PlayTreasureChestExplosion() -- 宝箱等待结束后仅播放Die3S爆炸特效，并安排掉落与特效回收。
    if self._hasPlayedTreasureChestExplosion then return end
    self._hasPlayedTreasureChestExplosion = true

    local config = self._treasureChestConfig
    local effectPosition = self:GetSettlementCenter()
    if self._treasureChestNpcUUID and self._treasureChestNpcUUID ~= 0
        and self._proxy:CheckNpc(self._treasureChestNpcUUID) then
        effectPosition = self._proxy:GetNpcPosition(self._treasureChestNpcUUID)
    end
    self:CreateTreasureChestEffect(
        config.explosionEffectRefId,
        config.explosionEffectName,
        effectPosition,
        config.explosionEffectYOffset
    )
    self._timer:Schedule(config.dropDelayAfterExplosion, self, self.PlayTreasureChestDrop)
    self._timer:Schedule(config.explosionEffectDuration, self, self.RemoveTreasureChestExplosionEffect)
end

function XRelinkLevelSettlement:PlayTreasureChestDrop() -- 按配置时长启动装备掉落，并在最后一帧装备爆出时移除宝箱外观和透明定位实体。
    if self._hasPlayedTreasureChestDrop then return end
    self._hasPlayedTreasureChestDrop = true

    local config = self._treasureChestConfig
    if self._treasureChestNpcUUID and self._treasureChestNpcUUID ~= 0
        and self._proxy:CheckNpc(self._treasureChestNpcUUID) then
        self._proxy:PlayDropEffect(
            self._treasureChestNpcUUID,
            config.dropDuration,
            1.5,
            0.5,
            0,
            360,
            "",
            0.1,
            0.1,
            1,
            1
        )
    end
    if config.dropDuration > 0 then
        self._timer:Schedule(config.dropDuration, self, self.FinishTreasureChestDrop)
    else
        self:FinishTreasureChestDrop()
    end
    self:StartPortalAfterDrop(self._treasureChestNextLevelId, config.dropDuration)
end

function XRelinkLevelSettlement:FinishTreasureChestDrop() -- 最后一帧装备爆出时移除宝箱外观，并同步销毁用于确定掉落原点的透明NPC。
    if self._hasFinishedTreasureChestDrop then return end
    self._hasFinishedTreasureChestDrop = true

    self:RemoveTreasureChestEffect(self._treasureChestConfig.appearanceEffectRefId)
    self:RemoveTreasureChestNpc()
end

function XRelinkLevelSettlement:RemoveTreasureChestExplosionEffect() -- 爆炸表现结束后释放其关卡特效引用。
    if not self._treasureChestConfig then return end
    self:RemoveTreasureChestEffect(self._treasureChestConfig.explosionEffectRefId)
end

---@param effectRefId number @需要移除的宝箱流程特效引用ID。
function XRelinkLevelSettlement:RemoveTreasureChestEffect(effectRefId) -- 按引用ID安全移除宝箱流程使用的关卡特效。
    if self._proxy:CheckLevelEffectExist(effectRefId) then
        self._proxy:RemoveLevelEffect(effectRefId)
    end
end

function XRelinkLevelSettlement:RemoveTreasureChestNpc() -- 宝箱外观移除并触发掉落后，同步移除透明实体及其碰撞。
    if self._treasureChestNpcUUID and self._treasureChestNpcUUID ~= 0
        and self._proxy:CheckNpc(self._treasureChestNpcUUID) then
        self._proxy:DestroyNpc(self._treasureChestNpcUUID)
    end
    self._treasureChestNpcUUID = 0
end

function XRelinkLevelSettlement:SetPortalEffectVisible(effectRefId, effectName, isVisible, offsetY) -- 按显示状态及Y轴偏移创建或移除传送门相关特效。
    local exists = self._proxy:CheckLevelEffectExist(effectRefId)
    if isVisible and not exists then
        self._proxy:CreateLevelEffect(
            effectRefId,
            effectName,
            self._portalCenter.x,
            self._portalCenter.y + (offsetY or 0),
            self._portalCenter.z,
            0,
            0,
            0,
            0,
            0,
            0
        )
    elseif not isVisible and exists then
        self._proxy:RemoveLevelEffect(effectRefId)
    end
end

function XRelinkLevelSettlement:FinishPortalChargingEffects() -- 充能完成时移除主传送门，确保范围提示特效显示，并安排在玩家开始淡出时同步移除。
    self:SetPortalEffectVisible(
        self._portalConfig.portalEffectRefId,
        self._portalConfig.portalEffectName,
        false,
        self._portalConfig.portalEffectOffsetY
    )
    self:SetPortalEffectVisible(
        self._portalConfig.rangeEffectRefId,
        self._portalConfig.rangeEffectName,
        true,
        self._portalConfig.rangeEffectOffsetY
    )
    local playerFadeStartDelay = self._portalConfig.playerFadeDelay
    if playerFadeStartDelay > 0 then
        self._timer:Schedule(playerFadeStartDelay, self, self.RemovePortalRangeEffectWhenPlayerFadeStarts)
    else
        self:RemovePortalRangeEffectWhenPlayerFadeStarts()
    end
end

function XRelinkLevelSettlement:RemovePortalRangeEffectWhenPlayerFadeStarts() -- 玩家开始淡出隐藏模型时，通过服务端同步移除全员可见的范围提示特效。
    self:SetPortalEffectVisible(
        self._portalConfig.rangeEffectRefId,
        self._portalConfig.rangeEffectName,
        false,
        self._portalConfig.rangeEffectOffsetY
    )
end

---@return number @符合在线宽限规则的总玩家数。
---@return number @总人数名单中当前在线且位于传送门范围内的玩家数；未接入宽限记录时沿用原统计。
function XRelinkLevelSettlement:GetPortalPlayerCounts() -- 每帧复用本关累计时间统计人数；宽限内掉线者只计入总人数，范围人数仅计当前在线者，超时且离线者两项均排除。
    local totalPlayerCount = 0
    local inRangeCount = 0
    local radiusSquared = self._portalConfig.radius * self._portalConfig.radius
    for _, npcId in ipairs(self._proxy:GetPlayerNpcList()) do
        if self._proxy:CheckNpc(npcId)
            and (not self._playerDefeat or self._playerDefeat:IsPlayerConsideredOnline(npcId)) then
            totalPlayerCount = totalPlayerCount + 1
            if not self._playerDefeat or not self._proxy:CheckNpcIsDisconnect(npcId) then
                local position = self._proxy:GetNpcPosition(npcId)
                local dx = position.x - self._portalCenter.x
                local dy = position.y - self._portalCenter.y
                local dz = position.z - self._portalCenter.z
                if dx * dx + dy * dy + dz * dz <= radiusSquared then inRangeCount = inRangeCount + 1 end
            end
        end
    end
    if not self._playerDefeat then totalPlayerCount = self._proxy:GetPlayerCount() end
    return totalPlayerCount, inRangeCount
end

---@return number @范围内当前在线的上场玩家数量；未接入宽限记录时沿用原统计。
function XRelinkLevelSettlement:GetPortalInRangePlayerCount() -- 保留原范围人数接口，接入宽限后仅返回当前在线的范围内人数，供范围特效使用。
    local _, inRangeCount = self:GetPortalPlayerCounts()
    return inRangeCount
end

---@param inRangeCount number|nil @可复用的范围内玩家数，未传入时自行统计。
---@return number @实际使用的范围内玩家数量。
function XRelinkLevelSettlement:RefreshPortalRangeEffect(inRangeCount) -- 充能期间按统计出的范围内在线人数同步范围提示特效显隐，掉线宽限不保留范围人数。
    inRangeCount = inRangeCount or self:GetPortalInRangePlayerCount()
    self:SetPortalEffectVisible(
        self._portalConfig.rangeEffectRefId,
        self._portalConfig.rangeEffectName,
        inRangeCount > 0,
        self._portalConfig.rangeEffectOffsetY
    )
    return inRangeCount
end

---@param totalPlayerCount number @符合在线宽限规则的局内总玩家数。
---@param inRangeCount number @总人数名单中当前在线且位于传送门范围内的玩家数。
---@return number @范围内无人或人数配置异常时回退到1倍。
function XRelinkLevelSettlement:GetPortalChargeMultiplier(totalPlayerCount, inRangeCount) -- 按包含掉线宽限的总人数与实际在线的范围人数取得本帧充能倍率。
    local multiplierConfig = self._portalConfig.chargeMultiplierByPlayerCount[totalPlayerCount]
    return multiplierConfig and multiplierConfig[inRangeCount] or 1
end

---@param dt number @本帧时长。
---@return string|nil @完成时返回SwitchLevel或FinishFight，未完成时返回nil。
function XRelinkLevelSettlement:UpdatePortal(dt) -- 每帧刷新包含掉线宽限的总人数与实际在线范围人数，推进原有传送门或无下一关时的胜利结束流程。
    if self._portalState == "FinishDelay" then
        self._finishDelayRemaining = self._finishDelayRemaining - dt
        if self._finishDelayRemaining <= 0 then
            self._portalState = "Finished"
            return XRelinkLevelSettlement.Result.FinishFight
        end
    elseif self._portalState == XRelinkLevelSettlement.State.Charging then
        local totalPlayerCount, inRangeCount = self:GetPortalPlayerCounts()
        local chargeDt = dt
        if self._portalStartDelayRemaining > 0 then
            chargeDt = math.max(0, dt - self._portalStartDelayRemaining)
            self._portalStartDelayRemaining = math.max(0, self._portalStartDelayRemaining - dt)
        end
        if chargeDt > 0 then
            local multiplier = self:GetPortalChargeMultiplier(totalPlayerCount, inRangeCount)
            self._portalProgress = math.min(
                100,
                self._portalProgress + 100 / self._portalConfig.chargeDuration * multiplier * chargeDt
            )
            self._proxy:SetLevelMemoryInt(
                XRelinkLevelSettlement.ProgressMemoryKey,
                math.floor(self._portalProgress)
            )
        end
        if self._portalProgress >= 100 then
            self:FinishPortalChargingEffects()
            self._portalState = XRelinkLevelSettlement.State.ChargeComplete
            self._screenDelayRemaining = self._portalConfig.screenDelay
            self._proxy:SetLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey, self._portalState)
        else
            self:RefreshPortalRangeEffect(inRangeCount)
        end
    elseif self._portalState == XRelinkLevelSettlement.State.ChargeComplete then
        self._screenDelayRemaining = self._screenDelayRemaining - dt
        if self._screenDelayRemaining <= 0 then
            self._portalState = XRelinkLevelSettlement.State.PlayingScreenEffect
            self._switchDelayRemaining = self._portalConfig.switchDelay
            self._proxy:SetLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey, self._portalState)
        end
    elseif self._portalState == XRelinkLevelSettlement.State.PlayingScreenEffect then
        self._switchDelayRemaining = self._switchDelayRemaining - dt
        if self._switchDelayRemaining <= 0 then
            self._portalState = "Finished"
            return XRelinkLevelSettlement.Result.SwitchLevel
        end
    end
    return nil
end

---@param dt number @本帧时长。
function XRelinkLevelSettlement:UpdateSettlementTimer(dt) -- 推进宝箱、掉落后等待及玩家开始淡出时移除范围特效等公共结算延时任务。
    self._timer:Update(dt)
end

---@param dt number @本帧时长。
---@return string|nil @传送门完成时返回对应结算结果。
function XRelinkLevelSettlement:Update(dt) -- 推进掉落后的公共延时任务与传送门状态机，并统一返回结算结果。
    self:UpdateSettlementTimer(dt)
    return self:UpdatePortal(dt)
end

-- 连续作战路由、结算和跨关继承，仅供Logic侧调用。
---@param proxy XDlcCSharpFuncs
---@return number|nil @列表中当前关卡的下一项；空列表、未找到当前关或已到末关时返回nil。
function XRelinkLevelSettlement.GetNextLevelId(proxy) -- 根据实际关卡ID查找连续作战顺序，不使用脚本ID或固定跳转表。
    local levelIdList = proxy:GetFinalRankingLevelIdList()
    if not levelIdList then return nil end

    local currentLevelId = proxy:GetCurrentLevelId()
    -- 接口返回C# List<int>，使用Count和从0开始的索引；末项不访问越界的下一项。
    for index = 0, levelIdList.Count - 2 do
        if levelIdList[index] == currentLevelId then
            return levelIdList[index + 1]
        end
    end
    return nil
end

---@param isPlayerWin boolean @当前关卡胜负。
---@param nextLevelId number|nil @当前关卡胜利后是否仍有下一关。
function XRelinkLevelSettlement.Settle(proxy, isPlayerWin, nextLevelId) -- 胜利在SettleLevel/SettleFight前统一检查并复活全队死亡玩家，本次结算只发起一次；失败沿用本关及整场结算。
    if isPlayerWin then
        XRelinkLevelSettlement.RebornAllPlayers(proxy)
        proxy:SettleLevel(true)
        if not nextLevelId then
            proxy:SettleFight(true)
        end
    else
        proxy:SettleLevel(false)
        proxy:SettleFight(false)
    end
end

---@param proxy XDlcCSharpFuncs @Logic服务端关卡代理。
function XRelinkLevelSettlement.RebornAllPlayers(proxy) -- 检查当前全队死亡NPC并请求复活，包含正在复活动画中的玩家；空发起者表示系统复活，不计队友救援。
    for _, playerNpcId in ipairs(proxy:GetPlayerNpcList()) do
        local npc = proxy.Level:GetActor(playerNpcId)
        if npc and proxy:IsNpcDead(playerNpcId) then
            npc:Revive(nil, true) -- 显式匹配Revive(XNpc, bool)重载；镜像请求控制端执行，再同步状态、血量及表现。
        end
    end
end

---@param playerNpcId number @目标关中任意一名有效玩家NPC，用于确定团队阵营。
function XRelinkLevelSettlement.RestoreInheritedTeamWorkEnergy(proxy, playerNpcId) -- 玩家生成后通过程序接口恢复团队技能量，并消费一次性继承标记。
    local hasValidFlag, validFlag = proxy:TryGetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_VALID_BB_KEY)
    if not hasValidFlag or validFlag ~= 1 then return end
    if not playerNpcId or not proxy:CheckNpc(playerNpcId) then return end

    local hasEnergy, teamWorkEnergy = proxy:TryGetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_BB_KEY)
    if not hasEnergy then return end
    proxy:SetTeamWorkEnergy(playerNpcId, teamWorkEnergy)
    proxy:SetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_VALID_BB_KEY, 0)
    XLog.Debug("已恢复跨关团队技能量：" .. teamWorkEnergy)
end

---@param playerNpcList table @当前关卡的玩家NPC列表。
function XRelinkLevelSettlement.SaveSwitchLevelData(proxy, playerNpcList) -- 在实际切关前记录团队技能量，使用关卡黑板携带到目标关。
    for _, playerNpcId in ipairs(playerNpcList or {}) do
        if proxy:CheckNpc(playerNpcId) then
            local teamWorkEnergy = proxy:GetTeamWorkEnergy(playerNpcId)
            proxy:SetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_BB_KEY, teamWorkEnergy)
            proxy:SetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_VALID_BB_KEY, 1)
            XLog.Debug("已保存跨关团队技能量：" .. teamWorkEnergy)
            return
        end
    end

    proxy:SetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_BB_KEY, 0)
    proxy:SetBBInt(XVarDomain.Level, 0, TEAM_WORK_ENERGY_VALID_BB_KEY, 1)
    XLog.Warning("切关前未找到有效玩家NPC，团队技能量按0继承")
end

---@param nextLevelId number @已由连续作战列表确定的下一关ID；调用前须完成防重复判定和SaveSwitchLevelData。
function XRelinkLevelSettlement.SwitchLevel(proxy, nextLevelId) -- 全队切关，程序继承血量和大招能量，同时传递保存团队技能量的关卡黑板。
    proxy:SwitchLevelForAllPlayers(nextLevelId, { x = 0, y = 0, z = 0 }, INHERIT_PLAYER_ENERGIES, true)
end

return XRelinkLevelSettlement
