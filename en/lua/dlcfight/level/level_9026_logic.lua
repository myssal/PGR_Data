-- 继承9025模板规则
local XLevelScript9025 = require("Level/Level_9025_Logic")

---@class XLevelScript9026_Logic : XLevelScript9025_Logic
local XLevelScript9026 = XDlcScriptManager.RegLevelLogicScript(9026,"XLevel9026",XLevelScript9025)

-- 外围及地底死区由本关Present继承的ActorTrigger处理；Logic保留原点位、波次和同步职责。

function XLevelScript9026:InitLevelSpot() -- 初始化Rank3-1地图点位，编号以实际场景为准。
    self._spawnPoint = {} -- 保存各点位坐标，供父类玩家初始化和本层刷怪使用。
    local levelSpot = {
        300002, -- 索引1：PB1，玩家1出生点。
        300003, -- 索引2：PB2，玩家2出生点。
        300004, -- 索引3：PB3，玩家3出生点。
        300005, -- 索引4：E101，第一波普通C。
        300006, -- 索引5：E102，第一波普通A。
        300007, -- 索引6：E103，第一波普通A。
        300008, -- 索引7：E201，第二波方案一精英A。
        300009, -- 索引8：E202，第二波方案一普通B。
        300010, -- 索引9：E203，第二波方案一普通B。
        300011, -- 索引10：E301，第二波方案二精英B。
        300012, -- 索引11：E302，第二波方案二普通A。
        300013, -- 索引12：E303，第二波方案二普通A。
        300014, -- 索引13：E304，第二波方案二普通A。
        300015  -- 索引14：Center，场地中心。
    }
    for i = 1, #levelSpot do -- 按数组顺序读取全部实际点位。
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i]) -- 将点位编号转为场景坐标。
    end
    self._spawnPoint[18] = self._spawnPoint[14] -- 父类固定从索引18读取中心；兼容引用同一个300015，不额外创建点位。
end

function XLevelScript9026:InitWaveConfig() -- Rank3-1只有两波；第二波在3只和4只的组合中等概率选一种。
    local enemyIdTable = { A = 9923, B = 9921, C = 9926, E = 9924, F = 9925 } -- E为精英A，F为精英B，沿用父类怪物编号。
    local secondWaveVariants = { -- E2和E3两组点位分别服务于第二波的两个互斥方案。
        { -- 第二波方案一（50%）：普通B×2、精英A×1。
            { npcId = enemyIdTable.E, spotIndex = 7 }, -- E201，300008：精英A。
            { npcId = enemyIdTable.B, spotIndex = 8 }, -- E202，300009：普通B。
            { npcId = enemyIdTable.B, spotIndex = 9 } -- E203，300010：普通B。
        },
        { -- 第二波方案二（50%）：普通A×3、精英B×1。
            { npcId = enemyIdTable.F, spotIndex = 10 }, -- E301，300011：精英B。
            { npcId = enemyIdTable.A, spotIndex = 11 }, -- E302，300012：普通A。
            { npcId = enemyIdTable.A, spotIndex = 12 }, -- E303，300013：普通A。
            { npcId = enemyIdTable.A, spotIndex = 13 } -- E304，300014：普通A。
        }
    }
    local secondWaveIndex = self._proxy:Random(1, 2) -- 用工程随机接口在初始化时选定本次第二波方案，两个结果各50%。
    self._waveConfig = { -- 父类按此数组长度判断关卡是否清场，数组中只保留两个主波。
        { -- 第一波：普通A×2、普通C×1。
            { npcId = enemyIdTable.C, spotIndex = 4 }, -- E101，300005：普通C。
            { npcId = enemyIdTable.A, spotIndex = 5 }, -- E102，300006：普通A。
            { npcId = enemyIdTable.A, spotIndex = 6 } -- E103，300007：普通A。
        },
        secondWaveVariants[secondWaveIndex] -- 只加入选中的第二波；清空后由9025父类结算胜利。
    }
end

function XLevelScript9026:SpawnEnemy() -- 生成下一波怪物，同步面向场地中心的朝向，并登记强化组。
    if self._hasLevelSettled or self._aliveWaveMonsterCount > 0 then return end

    local nextWave = self._currentWave + 1
    local waveConfig = self._waveConfig[nextWave]
    if not waveConfig then
        return
    end
    if not self:EnsureDecisionCluster() then
        XLog.Error(self._levelId .. "第" .. nextWave .. "波群组初始化失败，未生成怪物")
        return
    end
    self._currentWave = nextWave

    self._aliveWaveMonsters = {}
    self._aliveWaveMonsterCount = 0
    for _, config in ipairs(waveConfig) do
        local npcId = self._proxy:GenerateNpc(
            config.npcId,
            self._monsterCamp,
            self._spawnPoint[config.spotIndex],
            self._monsterRot
        )
        self._proxy:SetNpcRotation(
            npcId,
            self._proxy:GetNpcOffsetRotation(npcId, self._spawnPoint[18], { x = 0, y = 0, z = 0 }, true)
        ) -- 面向300015中心点，并将朝向同步给怪物控制端。
        self:RegisterDecisionClusterMonster(npcId) -- 复用本关群组1001，不随波次重建。
        self._aliveWaveMonsters[npcId] = true
        self._aliveWaveMonsterCount = self._aliveWaveMonsterCount + 1
    end
    XLog.Debug("召唤第" .. self._currentWave .. "波怪物，数量：" .. self._aliveWaveMonsterCount)
    self:StartWaveBuffs(self._aliveWaveMonsters) -- 沿用9025的首次强化和每20秒强化规则。
end

return XLevelScript9026
