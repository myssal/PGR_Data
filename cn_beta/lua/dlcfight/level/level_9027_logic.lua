-- Rank4-2小怪关：继承9025公共逻辑，沿用9026的文件结构。
local XLevelScript9025 = require("Level/Level_9025_Logic") -- 复用父类计时器、玩家初始化、语音、死亡统计和结算。

---@class XLevelScript9027_Logic : XLevelScript9025_Logic
local XLevelScript9027 = XDlcScriptManager.RegLevelLogicScript(9027, "XLevel9027", XLevelScript9025) -- 注册9027，并指定9025为父类。

-- 外围及地底死区由本关Present继承的ActorTrigger处理；Logic保留原点位、波次和同步职责。

function XLevelScript9027:InitLevelSpot() -- 初始化Rank4-2实际场景点位。
    self._spawnPoint = {} -- 保存点位坐标，数组索引与下方怪物配置对应。
    local levelSpot = {
        400003, -- 索引1：PB1，玩家1出生点。
        400004, -- 索引2：PB2，玩家2出生点。
        400005, -- 索引3：PB3，玩家3出生点。
        400006, -- 索引4：E101，第一波普通A。
        400007, -- 索引5：E102，第一波普通A。
        400008, -- 索引6：E103，第一波普通D。
        400009, -- 索引7：E104，第一波普通D。
        400010, -- 索引8：E201，第二波方案一精英A。
        400011, -- 索引9：E202，第二波方案一普通B。
        400012, -- 索引10：E203，第二波方案一普通C。
        400013, -- 索引11：E204，第二波方案一精英A。
        400014, -- 索引12：E301，第二波方案二普通A。
        400015, -- 索引13：E302，第二波方案二精英B。
        400016, -- 索引14：E303，第二波方案二普通A。
        400017, -- 索引15：E304，第二波方案二普通A。
        400018, -- 索引16：E305，第二波方案二精英B。
        400019, -- 索引17：E306，第二波方案二普通A。
        400020  -- 索引18：Center，场地中心；与父类的中心点索引一致。
    }
    for i = 1, #levelSpot do -- 按数组顺序读取全部实际点位。
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i]) -- 将场景点位编号转换为可用于传送、刷怪的坐标。
    end
end

function XLevelScript9027:InitWaveConfig() -- Rank4-2只有两波，第二波两个方案各50%。
    local enemyIdTable = { A = 9933, B = 9931, C = 9936, D = 9932, E = 9934, F = 9935 } -- A～D为普通怪，E为精英A，F为精英B。
    local secondWaveVariants = { -- E2与E3分别是第二波两个互斥方案的点位组。
        { -- 第二波方案一（50%）：精英A×2、普通B×1、普通C×1，共4只。
            { npcId = enemyIdTable.E, spotIndex = 8 }, -- E201，400010：精英A。
            { npcId = enemyIdTable.B, spotIndex = 9 }, -- E202，400011：普通B。
            { npcId = enemyIdTable.C, spotIndex = 10 }, -- E203，400012：普通C。
            { npcId = enemyIdTable.E, spotIndex = 11 } -- E204，400013：精英A。
        },
        { -- 第二波方案二（50%）：普通A×4、精英B×2，共6只，以最新对应图为准。
            { npcId = enemyIdTable.A, spotIndex = 12 }, -- E301，400014：普通A。
            { npcId = enemyIdTable.F, spotIndex = 13 }, -- E302，400015：精英B。
            { npcId = enemyIdTable.A, spotIndex = 14 }, -- E303，400016：普通A。
            { npcId = enemyIdTable.A, spotIndex = 15 }, -- E304，400017：普通A。
            { npcId = enemyIdTable.F, spotIndex = 16 }, -- E305，400018：精英B。
            { npcId = enemyIdTable.A, spotIndex = 17 } -- E306，400019：普通A。
        }
    }
    local secondWaveIndex = self._proxy:Random(1, 2) -- 初始化时由工程随机接口选定方案1或2，概率各50%。
    self._waveConfig = { -- 只保存两个主波，让父类在第二波清空后结算。
        { -- 第一波：普通A×2、普通D×2，共4只。
            { npcId = enemyIdTable.A, spotIndex = 4 }, -- E101，400006：普通A。
            { npcId = enemyIdTable.A, spotIndex = 5 }, -- E102，400007：普通A。
            { npcId = enemyIdTable.D, spotIndex = 6 }, -- E103，400008：普通D。
            { npcId = enemyIdTable.D, spotIndex = 7 } -- E104，400009：普通D。
        },
        secondWaveVariants[secondWaveIndex] -- 第二波只生成选中的一组，不会把两个方案连续刷出。
    }
end

function XLevelScript9027:SpawnEnemy() -- 生成下一波怪物，同步面向场地中心的朝向，并登记强化组。
    if self._hasLevelSettled or self._aliveWaveMonsterCount > 0 then return end -- 已结算或上一波未清空时禁止生成新波。

    local nextWave = self._currentWave + 1 -- 群组初始化成功后再推进主波。
    local waveConfig = self._waveConfig[nextWave] -- 获取第一波或已选定的第二波配置。
    if not waveConfig then -- 没有后续波次配置时停止刷怪。
        return -- 避免读取空配置。
    end
    if not self:EnsureDecisionCluster() then
        XLog.Error(self._levelId .. "第" .. nextWave .. "波群组初始化失败，未生成怪物")
        return
    end
    self._currentWave = nextWave

    self._aliveWaveMonsters = {} -- 新波重新记录存活怪物实体。
    self._aliveWaveMonsterCount = 0 -- 重置本波存活数量。
    for _, config in ipairs(waveConfig) do -- 按配置依次生成本波怪物。
        local npcId = self._proxy:GenerateNpc( -- 使用工程接口创建怪物，并取得实体UUID。
            config.npcId, -- 怪物模板编号。
            self._monsterCamp, -- 使用父类初始化的怪物阵营。
            self._spawnPoint[config.spotIndex], -- 使用该怪物对应的实际场景点位。
            self._monsterRot -- 使用父类设置的初始旋转。
        )
        self._proxy:SetNpcRotation(
            npcId,
            self._proxy:GetNpcOffsetRotation(npcId, self._spawnPoint[18], { x = 0, y = 0, z = 0 }, true)
        ) -- 面向400020中心点，并将朝向同步给怪物控制端。
        self:RegisterDecisionClusterMonster(npcId) -- 主波普通怪和精英都加入本关同一个群组。
        self._aliveWaveMonsters[npcId] = true -- 登记存活实体，供父类识别死亡事件。
        self._aliveWaveMonsterCount = self._aliveWaveMonsterCount + 1 -- 累加本波存活数量，全部归零后推进或结算。
    end
    XLog.Debug("召唤第" .. self._currentWave .. "波怪物，数量：" .. self._aliveWaveMonsterCount) -- 输出本波编号及怪物数量。
    self:StartWaveBuffs(self._aliveWaveMonsters) -- 沿用9025的首次强化和每20秒强化规则。
end

return XLevelScript9027 -- 返回9027逻辑类，Ctor和Update等公共流程由9025父类提供。
