--relink 木桩关
---@class XLevelScript9019_Present
local XLevelScript9019 = XDlcScriptManager.RegLevelPresentScript(9019, "XLevelPresentScript9019")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")

-- 脚本构造函数
---@param proxy XDlcCSharpFuncs
function XLevelScript9019:Ctor(proxy)
    self._proxy = proxy
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
end

-- 初始化
function XLevelScript9019:Init()
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._currentLevelTime = 0
    self.levelId = self._proxy:GetCurrentLevelId() --当前关卡ID
    self._spawnPoint = {}
    local levelSpot = {
        100001, -- BOSS
        100002, -- Center
        100003, -- PB1
        100004, -- PB2
        100005, -- PB3
    }
    for i = 1, #levelSpot do
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i])
    end -- 获取关卡编辑器中配置好的点
end

-- 事件
---@param eventType number
---@param eventArgs userdata
function XLevelScript9019:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.EnterLevel then
        self._localPlayerNpc = self._proxy:GetLocalPlayerNpcId() --获取本端玩家npc
        self._localPlayerID = self._proxy:GetPlayerIdByNpc(self._localPlayerNpc)
        self._levelUI:SetLocalPlayerNpc(self._localPlayerNpc)
    end
end

-- 每帧执行
---@param dt number @ delta time
function XLevelScript9019:Update(dt)
    self._timer:Update(dt)
    self._currentLevelTime = self._currentLevelTime + dt
    self:Test()
end

function XLevelScript9019:Test() -- 保留Ball5关卡特效和Ball6屏幕特效测试入口
    if self._proxy:IsKeyDown(ENpcOperationKey.Ball5) then
        XLog.Debug("本地按下了5")
        local effectRefId = 9025001
        local effectName = "FxRelinkBossDie6S"
        -- local effectName = "FxBlockedBarBlull01"
        if not self._proxy:CheckLevelEffectExist(effectRefId) then
            local centerPoint = self._spawnPoint[1]
            self._proxy:CreateLevelEffect(effectRefId, effectName, centerPoint.x, centerPoint.y, centerPoint.z, 0, 0, 0, 0, 1, 0)
            -- self._proxy:CreateLevelEffect(9025002, "FxRelinkChuansongmen", centerPoint.x, centerPoint.y, centerPoint.z, 0, 0, 0, 0, 0.5, 0)
            -- self._proxy:ShowTip(90205)
        else
            self._proxy:RemoveLevelEffect(effectRefId)
            -- self._proxy:RemoveLevelEffect(9025002)
            -- self._proxy:CloseTip(90205)
        end
        
    elseif self._proxy:IsKeyDown(ENpcOperationKey.Ball6) then
        XLog.Debug("本地按下了6")
        local effectId = 900103
        self._proxy:PlayStayScreenEffectById(effectId)
        -- self._timer:Schedule(1.5, self, function()
        --     self._proxy:KillStayScreenEffectById(effectId)
        -- end)
    end
end

-- 脚本终止
function XLevelScript9019:Terminate()

end

return XLevelScript9019
