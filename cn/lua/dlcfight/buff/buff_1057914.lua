--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1057914 : XBuffBase
---@field _strikeElapsed number 落雷计时余数。
---@field _chainsawSpentRemainder number 雷霆之怒期间累计消耗超解值的余数。
---@field _pendingLifetimeRecovery boolean 是否需要恢复快照遗漏的动态总时长。
---@field _targetDiagnosticsPrinted boolean 是否已输出目标诊断。
local XBuffScript1057914 = XDlcScriptManager.RegBuffScript(1057914, "XBuffScript1057914", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local floor = math.floor
local min = math.min
local max = math.max
local ipairs = ipairs
local Warning = XLog.Warning
local format = string.format
local tostring = tostring
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local THUNDER_WRATH_BUFF_ID = 1057914
local THUNDER_WRATH_UUID_BB_KEY = 1057004
local THUNDER_WRATH_DURATION_BB_KEY = 1057005
local THUNDER_MISSILE_LAUNCH_ID = 10579150
local THUNDER_MISSILE_ID = 10579150

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript1057914:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._strikeElapsed = 0
    self._chainsawSpentRemainder = 0
    self._pendingLifetimeRecovery = isGainControl
    self._targetDiagnosticsPrinted = false
    self._proxy:RegisterBBSync(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY)
    self._proxy:RegisterBBSync(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY)
    -- 获得控制权期间引擎正在遍历Buff字典；时长恢复和效果增删统一延至正常更新。
    if IsDebug then
        Warning(format("[雷霆之怒1057914] 初始化 目标=%s 施加者=%s", tostring(self._uuid), tostring(self._casterUUID)))
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
function XBuffScript1057914:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup2)
end

---@param npcUUID number
---@param attribId number
---@param delta number
function XBuffScript1057914:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= ENpcAttrib.CustomEnergyGroup2 or delta >= 0 or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 首帧前也可能先收到能量事件，过期的快照不能结算回锋锐。
    if not self:UpdateLifetime() then
        return
    end
    local hasTalent, level = self._proxy:TryQueryBuffLevel(self._uuid, 1057917)
    if not hasTalent or level < 1 then
        self._chainsawSpentRemainder = 0
        return
    end
    local spent = self._chainsawSpentRemainder - delta
    local units = floor(spent / 100)
    self._chainsawSpentRemainder = spent % 100
    if units == 0 then
        return
    end
    -- 9.1.1：雷霆之怒期间每累计消耗100点超解，回复5/10/15/20/25点锋锐。
    self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1, units * min(level, 5) * 5, 0)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript1057914:Update(dt)
    Base.Update(self, dt)
    if not self:UpdateLifetime() then
        return
    end
    self:UpdateDamageCapTalent()
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end
    local elapsed = self._strikeElapsed + dt
    while elapsed >= 1 - 0.000001 do
        elapsed = max(0, elapsed - 1)
        self:Strike()
    end
    self._strikeElapsed = elapsed
end

function XBuffScript1057914:Terminate()
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup2)
    local hasUUID, savedUUID = self._proxy:TryGetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY)
    if hasUUID and savedUUID == self._buffUUID then
        self._proxy:SetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY, 0)
        self._proxy:SetBBFloat(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY, 0)
    end
    -- 旧实例结束时不能误清同帧新实例使用的上限效果。
    if not self:GetOtherThunderWrathBuff() then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057920, 0)
    end
    self._pendingLifetimeRecovery = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return XBuff|false
function XBuffScript1057914:GetSelfBuff()
    -- Copy复用组件的缓冲列表；只读查找后立即结束使用，不跨副作用调用保存列表。
    local buffs = self._proxy.Level:GetActor(self._uuid).BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Id == self._buffUUID then
            return buff
        end
    end
    return false
end

---@return boolean
function XBuffScript1057914:GetOtherThunderWrathBuff()
    local buffs = self._proxy.Level:GetActor(self._uuid).BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == THUNDER_WRATH_BUFF_ID and buff.Id ~= self._buffUUID then
            return true
        end
    end
    return false
end

---@return boolean 当前实例是否仍在有效时长内。
function XBuffScript1057914:UpdateLifetime()
    local buff = self:GetSelfBuff()
    if not buff then
        return false
    end
    local hasUUID, savedUUID = self._proxy:TryGetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY)
    local hasDuration, savedDuration = self._proxy:TryGetBBFloat(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY)
    if self._pendingLifetimeRecovery and buff.Duration < 0 then
        if hasUUID and savedUUID == self._buffUUID and hasDuration and savedDuration >= 0 then
            -- 快照恢复仅修正本地值，不发累加RPC，避免未掉线端重复增加历史总时长；保留ElapsedTime。
            buff:SetDuration(savedDuration)
        elseif not hasUUID or savedUUID ~= self._buffUUID or not hasDuration or savedDuration ~= -1 then
            -- 旧快照没有足够信息推算原剩余秒数；结束异常无限Buff，交给本帧引擎正常销毁。
            buff:SetDuration(0)
            XLog.Error("[雷霆之怒1057914] 重连快照缺少有效时长记录，结束异常无限Buff。", self._uuid, self._buffUUID)
        end
    end
    self._pendingLifetimeRecovery = false
    -- 角色可能在首帧前已经恢复并追加时间；实际有限时长优先，不用旧记录覆盖。
    local duration = buff.Duration
    if not hasUUID or savedUUID ~= self._buffUUID or not hasDuration or savedDuration ~= duration then
        self._proxy:SetBBFloat(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY, duration)
        self._proxy:SetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY, self._buffUUID)
    end
    return duration < 0 or buff.ElapsedTime < duration + buff.Delay
end

function XBuffScript1057914:UpdateDamageCapTalent()
    local hasTalent, level = self._proxy:TryQueryBuffLevel(self._uuid, 1057919)
    local desired = 0
    if hasTalent and not self._proxy:IsNpcDead(self._uuid) then
        desired = min(level, 5)
    end
    local hasEffect, effectLevel = self._proxy:TryQueryBuffLevel(self._uuid, 1057920)
    if hasEffect and effectLevel == desired then
        return
    end
    if hasEffect then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057920, 0)
    end
    if desired > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057920, desired, 0, 1)
    end
end

---@param campA number
---@param campB number
---@return boolean
function XBuffScript1057914:CampsOverlap(campA, campB)
    while campA > 0 and campB > 0 do
        if campA % 2 == 1 and campB % 2 == 1 then
            return true
        end
        campA, campB = floor(campA / 2), floor(campB / 2)
    end
    return false
end

function XBuffScript1057914:Strike()
    local firstUUID, secondUUID, thirdUUID = 0, 0, 0
    local firstDistance, secondDistance, thirdDistance = 11, 11, 11
    local selfCamp = self._proxy:GetNpcCamp(self._uuid)
    local diagnose = IsDebug and not self._targetDiagnosticsPrinted
    if diagnose then
        local holderTemplate = self._proxy:GetNpcTemplate(self._uuid)
        Warning(format("[雷霆之怒1057914] 目标 uuid=%s template=%s", tostring(self._uuid), tostring(holderTemplate and holderTemplate.Id)))
    end
    -- 接口返回本次全Npc列表，无可复用入参；每次落雷需重新读取，不能缓存会过期的目标名单。
    local npcs = self._proxy:GetNpcList()
    for _, uuid in ipairs(npcs) do
        if diagnose and uuid ~= self._uuid then
            local template = self._proxy:GetNpcTemplate(uuid)
            Warning(format("[雷霆之怒1057914] 候选 uuid=%s template=%s dead=%s fightTarget=%s camp=%s distance=%.2f",
                tostring(uuid), tostring(template and template.Id), tostring(self._proxy:IsNpcDead(uuid)), tostring(self._proxy:CheckFightTarget(uuid)),
                tostring(self._proxy:GetNpcCamp(uuid)), self._proxy:GetNpcDistance(self._uuid, uuid, true)))
        end
        -- 当前工程沿用阵营位重叠的默认敌我筛选，不额外改变目标资格。
        if uuid ~= self._uuid and not self._proxy:IsNpcDead(uuid) and not self:CampsOverlap(selfCamp, self._proxy:GetNpcCamp(uuid)) then
            local distance = self._proxy:GetNpcDistance(self._uuid, uuid, true)
            if distance <= 10 then
                -- 与原距离排序一致：距离相同按UUID升序，仅维护最近三个，不分配目标记录和排序闭包。
                if distance < firstDistance or distance == firstDistance and uuid < firstUUID then
                    thirdUUID, thirdDistance = secondUUID, secondDistance
                    secondUUID, secondDistance = firstUUID, firstDistance
                    firstUUID, firstDistance = uuid, distance
                elseif distance < secondDistance or distance == secondDistance and uuid < secondUUID then
                    thirdUUID, thirdDistance = secondUUID, secondDistance
                    secondUUID, secondDistance = uuid, distance
                elseif distance < thirdDistance or distance == thirdDistance and uuid < thirdUUID then
                    thirdUUID, thirdDistance = uuid, distance
                end
            end
        end
    end
    self._targetDiagnosticsPrinted = true
    local count = 0
    if thirdUUID ~= 0 then
        count = 3
    elseif secondUUID ~= 0 then
        count = 2
    elseif firstUUID ~= 0 then
        count = 1
    end
    if IsDebug then
        Warning(format("[雷霆之怒1057914] 周期 目标=%s 阵营=%s 数量=%d", tostring(self._uuid), tostring(selfCamp), count))
    end
    if count == 3 then
        self:LaunchThunderMissile(firstUUID, 4)
        self:LaunchThunderMissile(secondUUID, 3)
        self:LaunchThunderMissile(thirdUUID, 3)
    elseif count == 2 then
        self:LaunchThunderMissile(firstUUID, 2)
        self:LaunchThunderMissile(secondUUID, 2)
    elseif count == 1 then
        self:LaunchThunderMissile(firstUUID, 1)
    end
end

---@param targetUUID number
---@param damageLevel number
function XBuffScript1057914:LaunchThunderMissile(targetUUID, damageLevel)
    -- 子弹命中时执行伤害；等级沿用原来的目标数量均摊规则。
    local success = self._proxy:LaunchMissile(self._uuid, targetUUID, THUNDER_MISSILE_LAUNCH_ID, THUNDER_MISSILE_ID, damageLevel)
    if not success and IsDebug then
        Warning(format("[雷霆之怒1057914] 发射失败 目标=%s 发射器=%d 子弹=%d", tostring(targetUUID), THUNDER_MISSILE_LAUNCH_ID, THUNDER_MISSILE_ID))
    end
end

return XBuffScript1057914
