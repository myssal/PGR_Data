--v0
-- 文件名：Buff_8060058.lua
-- 对应Buff配置的BuffScriptId设置为8060058，持续时间设置为-1，挂载到目标角色。
-- 清除客户端技能组冷却；技能的能量、充能次数和其他释放条件仍按原配置执行。

--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060058 : XBuffBase
---@field _skillGroupIds table|boolean 待清除冷却的技能组ID，false表示已结束
local BuffScript = XDlcScriptManager.RegBuffScript(8060058, "XBuffScript8060058", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CLEAR_CD_DELTA = -math.huge

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._skillGroupIds = {}
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)

    local level = self._proxy.Level
    if not level then
        return
    end

    local exists, npc = level:TryGetActor(self._uuid)
    if not exists or npc.IsDead then
        return
    end

    local handler = npc.InputHandleComponent
    if not handler then
        return
    end

    local skillGroups = handler.SkillGroupDict
    local skillGroupIds = self._skillGroupIds
    local count = 0

    -- 先收集ID，再修改冷却，避免冷却结束回调改变正在遍历的技能组集合。
    local enumerator = skillGroups:GetEnumerator()
    while enumerator:MoveNext() do
        local entry = enumerator.Current
        local cd = entry.Value.CdContainer
        if cd and cd.IsInCD then
            count = count + 1
            skillGroupIds[count] = entry.Key
        end
    end
    enumerator:Dispose()

    for index = 1, count do
        local skillGroupId = skillGroupIds[index]
        skillGroupIds[index] = nil

        -- 冷却结束回调可能移除本Buff；此时仅清理快照，不再处理后续目标。
        if self._skillGroupIds then
            local found, skillGroup = skillGroups:TryGetValue(skillGroupId)
            if found then
                local cd = skillGroup.CdContainer
                if cd and cd.IsInCD then
                    cd:ChangeCd(CLEAR_CD_DELTA, 0, true, false)
                end
            end
        end
    end
end

---@return nil
function BuffScript:Terminate()
    self._skillGroupIds = false
    BuffBase.Terminate(self)
end

return BuffScript