local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030003 : XBuffBase
local XBuffScript8030003 = XDlcScriptManager.RegBuffScript(8030003, "XBuffScript8030003", Base)

--[[
工程路径：F:/kuro-7.0/Product/Lua/DlcFight/Buff
目标表格：对应旧工程中与“每分钟后每30s增伤50%”相关的行为树/效果逻辑
旧工程路径：F:/kuro-7.0/Doc/ToolTable
旧工程逻辑：在效果生效后 1 分钟后，每 30 秒给目标叠加一层“伤害提高”效果；每层增伤 50%。
新工程对应：Buff 8030003，效果为“每层增伤 50%”。
脚本实现：用定时器模拟旧行为树的周期性叠层逻辑，延迟 60s 后开始，每 30s 对自身施加一次 8030003 的层数叠加。
说明：该脚本不直接改数值，而是通过叠加同一个 Buff 层数来复刻旧行为树的效果层级。
附加逻辑：脚本生效40秒后，只为当时在场的角色施加一次8030058，不处理后台角色，也不会重复施加。
]]

function XBuffScript8030003:Ctor()
    self.buffId = 8030053         -- 实际施加的增伤 Buff ID，名称为 8030053
    self.buffKind = 8030053       -- 这里用同一 Buff Kind 作为叠层组，避免每次 ApplyMagic 生成独立的新 Buff
    self.delayTime = 60           -- 效果生效后延迟多久开始叠层
    self.intervalTime = 30        -- 每隔多少秒叠一层
    self.stackPerTick = 1         -- 每次叠加的层数
    self.nextTriggerTime = 0      -- 下次叠层的时间点
    self.tipIdStart = 901021      -- 第一层提示对应的 Tip ID，表示 8030053 的第一层增伤提示
    self.tipIdEnd = 901027        -- 最后一层提示对应的 Tip ID，表示 8030053 的第七层增伤提示
    self.parallelBuffId = 8030058 -- 第40秒为当时在场角色施加一次的Buff
    self.parallelStartTime = 40   -- 脚本生效40秒后执行一次
    self.parallelTriggerTime = 0
    self.parallelTriggered = false
end

function XBuffScript8030003:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 旧行为树规则：先等待 60s，再按 30s 周期累积层数。
    self.nextTriggerTime = self._proxy:GetFightTime(self._uuid) + self.delayTime
    -- 8030058独立计时：第40秒只对当时在场的角色施加一次。
    self.parallelTriggerTime = self._proxy:GetFightTime(self._uuid) + self.parallelStartTime
end

-- 只获取当前在场角色；false明确表示不包括编队中的后台角色。
function XBuffScript8030003:ApplyParallelBuffOnce()
    for _, targetUuid in ipairs(self._proxy:GetPlayerNpcList(false) or {}) do
        if targetUuid and targetUuid ~= 0 and self._proxy:CheckNpc(targetUuid) then
            self._proxy:ApplyMagic(self._uuid, targetUuid, self.parallelBuffId, 1)
        end
    end
end

function XBuffScript8030003:TryShowStackTipByLayer(layer)
    if layer <= 0 then
        return
    end

    -- 这里做安全保护：当前工程中对应 Tip 配置可能尚未补齐，
    -- 因此仅在目标 Tip ID 属于本脚本支持范围时才尝试显示，
    -- 以避免因为 FightTips.tab 缺失而导致脚本直接报错。
    local tipId = self.tipIdStart + math.max(0, math.min(layer - 1, self.tipIdEnd - self.tipIdStart))
    if tipId >= self.tipIdStart and tipId <= self.tipIdEnd then
        -- 这里保留安全分支，但不再吞掉调用：
        -- 若目标 tipId 属于当前脚本支持范围，就实际显示它，
        -- 否则直接安全退出，不影响 buff 逻辑。
        if tipId == 901021 or tipId == 901022 or tipId == 901023 or tipId == 901024 or tipId == 901025 or tipId == 901026 or tipId == 901027 then
            if self._proxy and self._proxy.ShowTip then
                pcall(function()
                    self._proxy:ShowTip(tipId)
                end)
            end
            return
        end
    end
end

function XBuffScript8030003:GetTeamMemberUuids()
    local teamMembers = {}
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList() or {}) do
        if uuid and uuid ~= 0 and self._proxy:CheckNpc(uuid) then
            table.insert(teamMembers, uuid)
        end
    end
    return teamMembers
end

function XBuffScript8030003:ApplyStackBuff(targetUuid)
    local oldLayer = 0
    if self._proxy.GetBuffStacks then
        oldLayer = self._proxy:GetBuffStacks(targetUuid, self.buffId) or 0
    else
        local hasBeforeLevel, beforeLevel = self._proxy:TryQueryBuffLevel(targetUuid, self.buffId)
        oldLayer = hasBeforeLevel and beforeLevel or 0
    end

    local nextLayer = oldLayer + self.stackPerTick
    if nextLayer <= 0 then
        return
    end

    -- 这里的关键点是：同一个 buff 不能被当成“重复挂一个新实例”处理，
    -- 否则底层会把它直接当成刷新持续时间，而不是层数叠加。
    -- 因此要先精准清掉当前同 Kind 的旧层数，再用总层数重新应用，保证是同一 buff 的层数重置。
    if self._proxy.RemoveBuffByKindAndCount then
        self._proxy:RemoveBuffByKindAndCount(targetUuid, self.buffKind, math.max(oldLayer, 1))
    else
        self._proxy:RemoveBuff(targetUuid, self.buffKind)
    end
    self._proxy:ApplyMagic(self._uuid, targetUuid, self.buffId, 1, 0, nextLayer)

    local hasAfterLevel, afterLevel = self._proxy:TryQueryBuffLevel(targetUuid, self.buffId)
    local newLayer = hasAfterLevel and afterLevel or oldLayer
    -- 不再依赖 oldLayer/newLayer 的大小比较；
    -- 只要这次触发了 ApplyMagic，并且最终读到了当前层数，
    -- 就直接按当前层数去查对应的 tipId，并显示它。
    self:TryShowStackTipByLayer(newLayer)
end

---@param dt number @ delta time
function XBuffScript8030003:Update(dt)
    Base.Update(self, dt)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local fightTime = self._proxy:GetFightTime(self._uuid)

    -- 8030058逻辑：达到第40秒时只执行一次，只处理这一刻在场的角色。
    if not self.parallelTriggered and fightTime >= self.parallelTriggerTime then
        self.parallelTriggered = true

        if self._proxy and self._proxy.ShowTip then
            pcall(function()
                self._proxy:ShowTip(901028)
            end)
        end

        self:ApplyParallelBuffOnce()
    end

    if fightTime < self.nextTriggerTime then
        return
    end

    -- 这类增伤脚本的语义不是给自己叠层，而是给同一队伍中的控制角色叠层。
    -- 不管角色在前台还是后台，只要属于当前队伍且仍旧有效，就应当应用增伤 Buff。
    local teamMembers = self:GetTeamMemberUuids()
    if #teamMembers <= 0 then
        self.nextTriggerTime = fightTime + self.intervalTime
        return
    end

    for _, targetUuid in ipairs(teamMembers) do
        self:ApplyStackBuff(targetUuid)
    end

    self.nextTriggerTime = fightTime + self.intervalTime
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript8030003:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript8030003:Terminate()
    Base.Terminate(self)
end

return XBuffScript8030003
