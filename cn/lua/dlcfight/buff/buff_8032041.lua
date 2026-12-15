--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032041 : XBuffBase
---@field _elapsed number 弹幕经过时间
---@field _nextWarningRow number 下一排预警索引
---@field _nextDamageRow number 下一排伤害索引
---@field _centerX number 固定阵列中心世界X
---@field _centerZ number 固定阵列中心世界Z
---@field _groundHeights table<number, number>|false 实例独有的25个点位高度
---@field _warningUUIDs table<number, number>|false 实例生成的预警子弹UUID
---@field _warningTimes table<number, number>|false 每排实际预警时间
---@field _missileLevel number 子弹等级
---@field _enabled boolean 是否继续生成弹幕
local BuffScript = XDlcScriptManager.RegBuffScript(8032041, "XBuffScript8032041", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Error = XLog.Error
local format = string.format

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SKILL_ID = 8032030
local BUFF_START_TIME = 0.58
local FIRST_DAMAGE_TIME = 1.13
local LAUNCH_ID = 8032002
local WARNING_MISSILE_ID = 8032090
local DAMAGE_MISSILE_ID = 8032086
-- 按100108二阶段地面区域90000004居中；Boss出生点不代表战斗区域中心。
local CENTER_X = 1683.29
local CENTER_Y = 507.44
local CENTER_Z = 1696.40
local ROW_COUNT = 5
local COLUMN_COUNT = 5
-- 8032086和8032090统一半径3米；保留9×7米点距，横向留3米、纵向留1米通道。
-- 每波沿Z轴布置5点，按X从小到大释放；面对场地-Z侧的8032时，顺序为右到左。
local X_SPACING = 9
local Z_SPACING = 7
-- 相对原8032060阵列统一偏移半格，使警戒和落雷落在原阵列格子之间；仍使用固定世界坐标。
local GRID_OFFSET_X = X_SPACING / 2
local GRID_OFFSET_Z = Z_SPACING / 2
local ROW_INTERVAL = 0.3
local WARNING_DURATION = FIRST_DAMAGE_TIME - BUFF_START_TIME
local GROUND_PROBE_HEIGHT = 8
local GROUND_RAY_DISTANCE = 30
-- 地面射线未命中或服务端不支持时，使用二阶段场地参考高度；客户端逐点贴地。
local SERVER_GROUND_Y = CENTER_Y
local GROUND_OFFSET_Y = 0.05

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._groundHeights = {}
    self._warningUUIDs = {}
    self._warningTimes = {}
    self._elapsed = 0
    self._nextWarningRow = 1
    self._nextDamageRow = 1
    self._centerX = 0
    self._centerZ = 0
    self._missileLevel = 1
    self._enabled = false
end

---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    local proxy = self._proxy
    local npcUUID = self._uuid
    self._enabled = false
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    if not proxy:GetMissileTemplateTags(WARNING_MISSILE_ID) or not proxy:GetMissileTemplateTags(DAMAGE_MISSILE_ID) then
        Error("[Buff_8032041] 缺少8032090预警子弹或8032086伤害子弹，请在8032子弹编辑器重载并保存导出")
        return
    end

    self._centerX = CENTER_X + GRID_OFFSET_X
    self._centerZ = CENTER_Z + GRID_OFFSET_Z
    self._missileLevel = proxy:GetBuffLevel()
    self._elapsed = 0
    self._nextWarningRow = 1
    self._nextDamageRow = 1
    -- 控制权迁移时按当前动作时间恢复进度，不重放已经完成的排。
    if isGainControl then
        if not proxy:CheckNpcCurrentAction(npcUUID, SKILL_ID) then
            return
        end
        local hasAction, actionElapsed = proxy:TryGetNpcCurrentActionElapsedTime(npcUUID)
        if not hasAction then
            return
        end
        self._elapsed = math.max(0, actionElapsed - BUFF_START_TIME)
        self._nextWarningRow = math.floor(self._elapsed / ROW_INTERVAL) + 2
        if self._elapsed >= WARNING_DURATION then
            self._nextDamageRow = math.floor((self._elapsed - WARNING_DURATION) / ROW_INTERVAL) + 2
        end
    end

    local groundHeights = self._groundHeights
    local warningUUIDs = self._warningUUIDs
    local warningTimes = self._warningTimes
    local centerX = self._centerX
    local centerZ = self._centerZ
    local probeY = CENTER_Y + GROUND_PROBE_HEIGHT
    for row = 1, ROW_COUNT do
        warningTimes[row] = (row - 1) * ROW_INTERVAL
        local posX = centerX + (row * 2 - ROW_COUNT - 1) * X_SPACING / 2
        for column = 1, COLUMN_COUNT do
            local index = (row - 1) * COLUMN_COUNT + column
            local posZ = centerZ + (COLUMN_COUNT + 1 - column * 2) * Z_SPACING / 2
            local found, distance = proxy:GetGroundDistOptimise(posX, probeY, posZ, GROUND_RAY_DISTANCE)
            if found then
                groundHeights[index] = probeY - distance + GROUND_OFFSET_Y
            else
                groundHeights[index] = SERVER_GROUND_Y + GROUND_OFFSET_Y
            end
            warningUUIDs[index] = 0
        end
    end
    self._enabled = true
    if not isGainControl then
        self:SpawnRow(1, true)
        self._nextWarningRow = 2
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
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
    self._elapsed = self._elapsed + dt
    local elapsed = self._elapsed
    while self._nextWarningRow <= ROW_COUNT and elapsed >= (self._nextWarningRow - 1) * ROW_INTERVAL do
        local row = self._nextWarningRow
        self._warningTimes[row] = elapsed
        self:SpawnRow(row, true)
        self._nextWarningRow = row + 1
    end
    while self._nextDamageRow <= ROW_COUNT and elapsed >= self._warningTimes[self._nextDamageRow] + WARNING_DURATION do
        local row = self._nextDamageRow
        self:SpawnRow(row, false)
        self._nextDamageRow = row + 1
    end
    if self._nextDamageRow > ROW_COUNT then
        self._enabled = false
    end
end

---@return nil
function BuffScript:CancelControl()
    self._enabled = false
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._enabled = false
    local warningUUIDs = self._warningUUIDs
    if warningUUIDs then
        for index = 1, ROW_COUNT * COLUMN_COUNT do
            local missileUUID = warningUUIDs[index]
            if missileUUID and missileUUID > 0 then
                self._proxy:DestroyMissileByUUID(missileUUID)
            end
        end
    end
    -- 只清理本次预警；已经落下的雷电按8032086自身的1秒生命自然结束。
    self._groundHeights = false
    self._warningUUIDs = false
    self._warningTimes = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param row number
---@param isWarning boolean
---@return nil
function BuffScript:SpawnRow(row, isWarning)
    local proxy = self._proxy
    local npcUUID = self._uuid
    local centerX = self._centerX
    local centerZ = self._centerZ
    local groundHeights = self._groundHeights
    local warningUUIDs = self._warningUUIDs
    local missileLevel = self._missileLevel
    local missileId = DAMAGE_MISSILE_ID
    if isWarning then
        missileId = WARNING_MISSILE_ID
    end
    local posX = centerX + (row * 2 - ROW_COUNT - 1) * X_SPACING / 2
    for column = 1, COLUMN_COUNT do
        local index = (row - 1) * COLUMN_COUNT + column
        local posZ = centerZ + (COLUMN_COUNT + 1 - column * 2) * Z_SPACING / 2
        local posY = groundHeights[index]
        if not isWarning and warningUUIDs[index] > 0 then
            proxy:DestroyMissileByUUID(warningUUIDs[index])
            warningUUIDs[index] = 0
        end
        -- 固定世界坐标生成，目标只确定+Z朝向；不读取玩家位置，也不跟随Boss转向。
        local success, missileUUID = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, LAUNCH_ID, missileId, posX, posY, posZ, posX, posY, posZ + 1, missileLevel)
        if success then
            if isWarning then
                warningUUIDs[index] = missileUUID
            end
        else
            Error(format("[Buff_8032041] 第%d排第%d点子弹%d生成失败，发射ID%d", row, column, missileId, LAUNCH_ID))
        end
    end
end

return BuffScript
