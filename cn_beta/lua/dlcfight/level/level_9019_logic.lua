---@class XLevelScript9019_logic
local XLevelScript9019 = XDlcScriptManager.RegLevelLogicScript(9019, "XLevelLogicScript9019") -- 注册脚本类到管理器（逻辑脚本注册

---@param proxy XDlcCSharpFuncs
function XLevelScript9019:Ctor(proxy) -- 构造函数，用于执行与外部无关的内部构造逻辑（例如：创建内部变量等）
    self._proxy = proxy               -- 脚本代理对象，通过它来调用战斗程序开放的函数接口。
end

function XLevelScript9019:Init() -- 初始化关卡配置及公共NPC
    self._currentLevelTime = 0
    self._spawnPoint = {}                            -- 获取点位序号，初始化中获取
    local levelSpot = {
        100001, -- BOSS
        100002, -- Center
        100003, -- PB1
        100004, -- PB2
        100005, -- PB3
    }
    for i = 1, #levelSpot do
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i]) -- 使用9019场景实际点位ID，顺序与Present保持一致
    end

    ----------------- 初始化公共NPC  ---------------------------------------------------------------------------------------
    local commonNpcId = 1200 -- 公共NPC
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = self._spawnPoint[1]
    local commonNpcBornRota = { x = 0, y = 180, z = 0 }
    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRota, false, true)

    self._proxy:SetTeamWorkSkillActive(true, 300, 5)
    XLog.Debug("开启团队协作系统")
end

---@param dt number @ delta time
function XLevelScript9019:Update(dt)                  -- 每帧更新逻辑
    self._currentLevelTime = self._currentLevelTime + dt -- 记录关卡已进行时间
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript9019:HandleEvent(eventType, eventArgs) -- 保留关卡事件入口
end

function XLevelScript9019:Terminate() -- 脚本结束逻辑（脚本被卸载、Npc死亡、关卡结束......）
end

return XLevelScript9019
