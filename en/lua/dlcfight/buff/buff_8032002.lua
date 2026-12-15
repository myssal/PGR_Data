--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032002 : XBuffBase
---@field _launchOrder number[]|false 本轮独立落点顺序，false表示已结束
---@field _nextLaunchIndex number 下一颗导弹的顺序索引
---@field _elapsedTime number 距上次发射经过的Buff逻辑时间
---@field _missileLevel number 本轮子弹等级
---@field _enabled boolean 是否继续发射本轮导弹
---@field _pendingExtend boolean 是否等待首次更新延长零时长Buff
local BuffScript = XDlcScriptManager.RegBuffScript(8032002, "XBuffScript8032002", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local floor = math.floor

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MISSILE_ID = 8032041
local WARNING_MISSILE_ID = 8032068
local DAMAGE_MISSILE_ID = 8032069
-- 复用中性发射配置；PosToPos仅采用其中的旋转修正，不修改其他技能共用的8032002。
local LAUNCH_ID = 8032002
-- 100108二阶段平台90000004的世界中心，与雷电/黑洞脚本使用同一坐标系。
local CENTER_X = 1683.29
local CENTER_Y = 507.44
local CENTER_Z = 1696.40
-- 平台上布置3行3列固定落点，间隔10米；每颗先警戒，0.6秒后生成一次落地伤害。
local ROW_COUNT = 3
local COLUMN_COUNT = 3
local MISSILE_COUNT = ROW_COUNT * COLUMN_COUNT
local LANDING_SPACING = 10
-- 每轮打乱九个落点，逐颗间隔0.2秒发射，不在卡帧后集中补发。
local LAUNCH_INTERVAL = 0.2
local BUFF_DURATION = MISSILE_COUNT * LAUNCH_INTERVAL
local BUFF_TIME_VALUE_TYPE = 0
local BUFF_TIME_VALUE_REF = 0
-- 九条平行斜线：从落点上方30米、世界X偏移-16米、Z偏移10米处飞向地面。
local SPAWN_OFFSET_X = -16
local SPAWN_OFFSET_Y = 30
local SPAWN_OFFSET_Z = 10
local GROUND_PROBE_HEIGHT = 8
local GROUND_RAY_DISTANCE = 30
local GROUND_OFFSET_Y = 0.05

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._launchOrder = {}
    self._nextLaunchIndex = 1
    self._elapsedTime = 0
    self._missileLevel = 0
    self._enabled = false
    self._pendingExtend = false
end

---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 控制权交接不重发整轮；首次更新时Buff已注册，才能延长原本为0的持续时间。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    if proxy:GetMissileTemplateTags(MISSILE_ID) == nil or proxy:GetMissileTemplateTags(WARNING_MISSILE_ID) == nil or proxy:GetMissileTemplateTags(DAMAGE_MISSILE_ID) == nil then
        XLog.Error("[Buff_8032002] 缺少8032041导弹、8032068警戒或8032069伤害，请重新加载8032子弹包")
        return
    end
    local launchOrder = self._launchOrder
    for index = 1, MISSILE_COUNT do
        launchOrder[index] = index
    end
    -- Fisher-Yates洗牌，九个固定落点每轮各使用一次。
    for index = MISSILE_COUNT, 2, -1 do
        local randomIndex = proxy:Random(1, index)
        launchOrder[index], launchOrder[randomIndex] = launchOrder[randomIndex], launchOrder[index]
    end
    self._nextLaunchIndex = 1
    self._elapsedTime = 0
    self._missileLevel = proxy:GetBuffLevel()
    self._enabled = true
    self._pendingExtend = true
    self:LaunchNextMissile()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧Buff逻辑时间
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._enabled or dt <= 0 then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        self._enabled = false
        return
    end
    if self._pendingExtend then
        self._pendingExtend = false
        proxy:ChangeBuffTimeByTemplateIdOptimise(self._buffId, BUFF_DURATION, BUFF_TIME_VALUE_TYPE, BUFF_TIME_VALUE_REF)
    end
    local elapsedTime = self._elapsedTime + dt
    self._elapsedTime = elapsedTime
    if elapsedTime < LAUNCH_INTERVAL then
        return
    end
    -- 每次更新最多发射一颗；把卡帧造成的延迟补到Buff时长，避免后续导弹被提前截断。
    local extraDuration = elapsedTime - LAUNCH_INTERVAL
    if extraDuration > 0 then
        proxy:ChangeBuffTimeByTemplateIdOptimise(self._buffId, extraDuration, BUFF_TIME_VALUE_TYPE, BUFF_TIME_VALUE_REF)
    end
    self._elapsedTime = 0
    self:LaunchNextMissile()
    if self._nextLaunchIndex > MISSILE_COUNT then
        self._enabled = false
        -- 后续落地伤害由警戒子弹生成，发完即可移除本Buff。
        proxy:RemoveBuff(npcUUID, self._buffId)
    end
end

---@return nil
function BuffScript:CancelControl()
    self._enabled = false
    self._pendingExtend = false
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._enabled = false
    self._pendingExtend = false
    self._launchOrder = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:LaunchNextMissile()
    local launchOrder = self._launchOrder
    local nextLaunchIndex = self._nextLaunchIndex
    local landingIndex = launchOrder[nextLaunchIndex]
    self._nextLaunchIndex = nextLaunchIndex + 1
    local row = floor((landingIndex - 1) / COLUMN_COUNT) + 1
    local column = (landingIndex - 1) % COLUMN_COUNT + 1
    local targetX = CENTER_X + (column - (COLUMN_COUNT + 1) * 0.5) * LANDING_SPACING
    local targetZ = CENTER_Z + (row - (ROW_COUNT + 1) * 0.5) * LANDING_SPACING
    local probeY = CENTER_Y + GROUND_PROBE_HEIGHT
    local targetY = CENTER_Y + GROUND_OFFSET_Y
    local proxy = self._proxy
    local npcUUID = self._uuid
    local missileLevel = self._missileLevel
    local found, distance = proxy:GetGroundDistOptimise(targetX, probeY, targetZ, GROUND_RAY_DISTANCE)
    if found then
        targetY = probeY - distance + GROUND_OFFSET_Y
    end
    -- 每颗警戒与对应斜向导弹同时发射，警戒保持水平，不改动现有落地爆炸链路。
    local warningSuccess = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, LAUNCH_ID, WARNING_MISSILE_ID, targetX, targetY, targetZ, targetX, targetY, targetZ + 1, missileLevel)
    if warningSuccess then
        local missileSuccess = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, LAUNCH_ID, MISSILE_ID, targetX + SPAWN_OFFSET_X, targetY + SPAWN_OFFSET_Y, targetZ + SPAWN_OFFSET_Z, targetX, targetY, targetZ, missileLevel)
        if not missileSuccess then
            XLog.Error(string.format("[Buff_8032002] 第%d行第%d列导弹表现发射失败，请检查8032041子弹和8032002发射配置", row, column))
        end
    else
        XLog.Error(string.format("[Buff_8032002] 第%d行第%d列警戒发射失败，请检查8032068子弹和8032002发射配置", row, column))
    end
end

return BuffScript
