--v2
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---7.0 空战玩法关卡
---@class XLevel9999996 : XDlcScript
---@field _proxy XDlcCSharpFuncs
---@field _playerUUID number|false 玩家运行时UUID
---@field _monsterUUID number|false 怪物运行时UUID
---@field _testStageInitialized boolean 当前开局测试是否已初始化
---@field _indexChangeTimer number|false 距离测试计时
---@field _curIndex number 距离测试档位
local XLevel9999996 = XDlcScriptManager.RegLevelLogicScript(9999996, "XLevel9999996")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug
local ENpcOperationKey = ENpcOperationKey

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 测试总开关；开启后选择一个模式，重新进入关卡生效。
local TEST_ENABLED = true
local TEST_MODE = 3 -- 1=开场空战，2=结尾一阶段，3=结尾二阶段
local MONSTER_POSITION_BY_DISTANCE_INDEX = {
    [1] = { x = 5169, y = 1068.7, z = 9401 }, -- 测试用，无实际意义
    [2] = { x = 5169, y = 1068.7, z = 9401 }, -- 最近拼刀距离
    [3] = { x = 5169, y = 1068.7, z = 9401 }, -- 偏近
}
local MONSTER_NPC_ID = 3510
local MONSTER_CAMP_TYPE = ENpcCampType.Camp2
local MONSTER_SPAWN_ROTATION = { x = 0, y = 180, z = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XLevel9999996:Ctor(proxy)
    self._proxy = proxy
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function XLevel9999996:Init()
    self._playerUUID = false
    self._monsterUUID = false
    self._testStageInitialized = false
    self._indexChangeTimer = self._proxy:GetFightTime() + 3
    self._curIndex = 5
    self:TryInitPlayer()
end

---@param dt number 帧间隔
---@return nil
function XLevel9999996:Update(dt)
    if TEST_ENABLED and self._proxy:IsKeyDown(ENpcOperationKey.Dodge) then
        self:LeveTestFunc()
    end
    self:TryInitPlayer()
    self:TryInitTestStage()
end

---@param eventType number
---@param eventArgs userdata
---@return nil
function XLevel9999996:HandleEvent(eventType, eventArgs)
end

---@return nil
function XLevel9999996:Terminate()
    self._playerUUID = false
    self._monsterUUID = false
    self._testStageInitialized = false
    self._indexChangeTimer = false
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---玩家可能在关卡Init后才生成，出现后只初始化一次。
---@return nil
function XLevel9999996:TryInitPlayer()
    if self._playerUUID then
        return
    end

    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID <= 0 then
        return
    end

    self._playerUUID = playerUUID
    local monsterSpawnPosition = MONSTER_POSITION_BY_DISTANCE_INDEX[1]
    self._monsterUUID = self._proxy:GenerateNpc(MONSTER_NPC_ID, MONSTER_CAMP_TYPE, monsterSpawnPosition, MONSTER_SPAWN_ROTATION, true, false)
end

---等待双方角色首帧初始化后只注入一次标记；位置、阶段表现与技能轴仍由角色脚本处理。
---@return nil
function XLevel9999996:TryInitTestStage()
    if not TEST_ENABLED or self._testStageInitialized then
        return
    end

    local playerBuffId = 0
    local monsterBuffId = 0
    if TEST_MODE == 1 then
        playerBuffId = 3508012
        monsterBuffId = 3510001
    elseif TEST_MODE == 2 then
        playerBuffId = 3508001
        monsterBuffId = 3510001
    elseif TEST_MODE == 3 then
        playerBuffId = 3508002
        monsterBuffId = 3510002
    else
        self._testStageInitialized = true
        XLog.Error("[9999996] 测试模式无效，应设置为1、2或3：" .. TEST_MODE)
        return
    end

    local playerUUID = self._playerUUID
    local monsterUUID = self._monsterUUID
    if not playerUUID or not monsterUUID or playerUUID <= 0 or monsterUUID <= 0 then
        return
    end
    if not self._proxy:CheckNpc(playerUUID) or not self._proxy:CheckNpc(monsterUUID) then
        return
    end
    local playerScript = self._proxy:GetActorScriptObject(EScriptType.Npc, playerUUID, 3508)
    local monsterScript = self._proxy:GetActorScriptObject(EScriptType.Npc, monsterUUID, MONSTER_NPC_ID)
    if not playerScript or not playerScript._haveCharInitialized or not monsterScript or not monsterScript._haveCharInitialized then
        return
    end

    -- 先给玩家标记，Boss收到标记后可按既有逻辑锁定玩家。开场3508012不属于结尾战斗目标。
    if not self._proxy:TryQueryBuffLevel(playerUUID, playerBuffId) then
        self._proxy:ApplyMagic(playerUUID, playerUUID, playerBuffId, 1, 0, 1)
    end
    if not self._proxy:TryQueryBuffLevel(playerUUID, playerBuffId) then
        return
    end
    if not self._proxy:TryQueryBuffLevel(monsterUUID, monsterBuffId) then
        self._proxy:ApplyMagic(monsterUUID, monsterUUID, monsterBuffId, 1, 0, 1)
    end
    if self._proxy:TryQueryBuffLevel(monsterUUID, monsterBuffId) then
        self._testStageInitialized = true
    end
end

---关卡测试函数，仅在测试总开关开启时通过闪避键调用。
---@return nil
function XLevel9999996:LeveTestFunc()
    --self._proxy:ApplyMagic(self._playerUUID, self._playerUUID, 3508011) -- 测试传送到远档
    --local _missileLauncherList = {
    --    350404706,
    --    --350404707,
    --    350404708,
    --    350404709,
    --}
    --local _missileConfigId = 350404701
    --self:LaunchMissilesAtPlayerFromLauncherList(_missileLauncherList,_missileConfigId)
end

---使用每个发射器各发射一次指定子弹。
---@param missileLauncherList number[] 发射器ID列表
---@param missileConfigId number 子弹配置ID
---@return nil
function XLevel9999996:LaunchMissilesAtPlayerFromLauncherList(missileLauncherList, missileConfigId)
    if not self._monsterUUID or not self._playerUUID then
        return
    end
    for _, missileLauncherId in ipairs(missileLauncherList) do
        self._proxy:LaunchMissile(self._monsterUUID, self._playerUUID, missileLauncherId, missileConfigId, 1)
    end
end

---@return nil
function XLevel9999996:TickChangeIndex()
    if self._proxy:GetFightTime() < self._indexChangeTimer then
        return
    end
    if self._curIndex == 1 then
        return
    end
    self._curIndex = self._curIndex - 1
    if IsDebug then
        XLog.Warning(self._proxy:GetNpcDistance(self._monsterUUID, self._playerUUID, true))
    end
    --self._proxy:SetNpcPosition(self._monsterUUID,MONSTER_POSITION_BY_DISTANCE_INDEX[self._curIndex])
    self._indexChangeTimer = self._proxy:GetFightTime() + 1.5
end

return XLevel9999996
