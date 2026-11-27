--[[
    脚本说明：
    1. 新工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 新工程目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 新工程效果配置：
       新效果ID：8030001
       Lua脚本ID：8030001
       游戏内效果名：Boss 挂载的全体角色持续叠加 Buff
    4. 旧工程来源：
       F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    5. 需求规则：
       - Boss 身上挂一个 Buff/Lua
       - 开战后，每秒查询一次当前上场角色
       - 每隔 1 秒对每个角色施加一次 Buff 8030000
       - 这段逻辑持续循环，直到怪物死亡才结束
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030001 : XBuffBase
local XBuffScript8030001 = XDlcScriptManager.RegBuffScript(8030001, "XBuffScript8030001", Base)

function XBuffScript8030001:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self.targetBuffId = 8030000
    self.triggerInterval = 1.0
    self._tickTimer = 0.0
end

---@param dt number
function XBuffScript8030001:Update(dt)
    Base.Update(self, dt)

    -- 若 Boss 已死亡，则停止循环，避免继续给角色挂 Buff。
    if self._proxy:IsNpcDead(self._uuid) then
       self._proxy:RemoveBuff(self._uuid, 8030001)
       return
    end

    self._tickTimer = self._tickTimer + dt
    if self._tickTimer < self.triggerInterval then
       return
    end

    -- 这里按行为树语义把它当作一个无限循环节点：
    -- 每 1s 都触发一次“给角色挂一个新的 8030000”动作。
    -- 8030000 的持续时间为 0.5s，所以不需要显式 RemoveBuff，
    -- 只要每秒重新 ApplyMagic，就会自然形成“新挂一轮”的效果。
    local elapsedTicks = math.floor(self._tickTimer / self.triggerInterval)
    self._tickTimer = self._tickTimer - elapsedTicks * self.triggerInterval

    -- 默认只返回各队伍当前上场的角色，不包含后台角色。
    for _, targetUUID in ipairs(self._proxy:GetPlayerNpcList()) do
       if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) and not self._proxy:IsNpcDead(targetUUID) then
           self._proxy:ApplyMagic(self._uuid, targetUUID, self.targetBuffId, 1)
       end
    end
end

function XBuffScript8030001:Terminate()
    Base.Terminate(self)
end

return XBuffScript8030001
