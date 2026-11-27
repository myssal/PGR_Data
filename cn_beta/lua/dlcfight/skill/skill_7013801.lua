local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7013801 : XSkillBase
local XSkill_7013801 = XDlcScriptManager.RegSkillScript(7013801, "XSkill_7013801", Base)

local LAUNCH_ID = 701380101
local MISSILE_ID = 701380101
local MISSILE_LEVEL = 1

function XSkill_7013801:IsCommanderLevelSkillManaged()
    if self._proxy:GetCurrentLevelId() ~= 70102 then return false end
    local level = self._proxy:GetLevelScriptObject(EScriptType.LevelPresent, 70102)
    return level and level.IsChaosLevelSkillManaged and level:IsChaosLevelSkillManaged()
end

function XSkill_7013801:OnInputEvent(eventArgs)
    if self:IsCommanderLevelSkillManaged() then
        self.MainInputCache = nil
        return
    end
    return Base.OnInputEvent(self, eventArgs)
end

-- 保留输入、控制资格和角色施法状态检查，不依赖当前动作的派生/打断窗口。
function XSkill_7013801:CanReleaseMissile()
    if self:IsCommanderLevelSkillManaged() then
        -- 沧龙战固定使用 7013802；阶段 Buff 短暂切回 SupSkill 时也不能误放或缓存补放。
        self.MainInputCache = nil
        return false
    end
    if not self.InputActive or not self._proxy:CheckActorExist(self._uuid) then
        return false
    end
    if not self:CanRunPlayerInput() then
        return false
    end
    return self._proxy:CheckCanCastSkill(self._uuid)
end

function XSkill_7013801:IsReady()
    if not self:CanReleaseMissile() then
        return false
    end
    -- 该接口检查本 Skill 自己的输出轨；无动作配置下不是当前动画的打断检查。
    return self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId)
end

function XSkill_7013801:Exec()
    -- 输出包装层已插入本次片段；不能再调用 IsReady，否则同帧轨道检查会拒绝自己。
    if not self:CanReleaseMissile() then
        return
    end

    -- 只读取已有锁定，不重新索敌、不转向，也不修改软锁/镜头焦点。
    local searchTargetId = self._proxy:GetLockTarget()
    local success, missileUuid
    if searchTargetId and searchTargetId ~= 0 then
        success, missileUuid = self._proxy:LaunchMissileToSearchTarget(
            self._uuid, searchTargetId, LAUNCH_ID, MISSILE_ID, MISSILE_LEVEL)
    else
        -- 无锁定也能释放；出生位置/朝向继续由既有发射模板决定。
        success, missileUuid = self._proxy:LaunchMissile(
            self._uuid, self._uuid, LAUNCH_ID, MISSILE_ID, MISSILE_LEVEL)
    end

    if not success or not missileUuid or missileUuid <= 0 then
        XLog.Error("[Skill_7013801] 子弹发射失败：npc=" .. tostring(self._uuid)
            .. ", searchTarget=" .. tostring(searchTargetId)
            .. ", launch=" .. tostring(LAUNCH_ID)
            .. ", missile=" .. tostring(MISSILE_ID)
            .. ", result=" .. tostring(success)
            .. ", uuid=" .. tostring(missileUuid))
    end
    -- 即时单次发射，不创建延迟任务；子弹沿用模板生命周期，不随当前动作退出主动删除。
end

return XSkill_7013801
