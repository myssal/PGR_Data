local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1056022 : XBuffBase
local XBuffScript1056022 = XDlcScriptManager.RegBuffScript(1056022, "XBuffScript1056022", Base)
local SwordScarBuff = 1056020
local SwordScarVulnerabilityTalentBuff = 10569416
local SwordScarMaxLevel = 6

--效果说明：用于添加剑损脚本

function XBuffScript1056022:Init()
    --初始化
    Base.Init(self)
    ------------配置------------
    --XLog.Warning("剑气命中buff脚本")
    self._proxy:ApplyMagic(self._casterUUID,self._uuid,1056025,1,0,3)
    -- 剑气命中：仅更高易伤等级重建管理 Buff，保留已有剑损层数。
    local newLevel = self:GetSwordScarLevel()
    local hasBuff, currentLevel = self._proxy:TryQueryBuffLevel(self._uuid, SwordScarBuff)
    if not hasBuff then
        self._proxy:ApplyMagic(self._casterUUID, self._uuid, SwordScarBuff, newLevel)
    elseif newLevel > currentLevel then
        self._proxy:RemoveBuff(self._uuid, SwordScarBuff)
        self._proxy:ApplyMagic(self._casterUUID, self._uuid, SwordScarBuff, newLevel)
    end

    -- if not (self._proxy:CheckBuffByKind(self._uuid,1056022)) then
    --     XLog.Warning("添加伤害")
    --     self._proxy:ApplyMagic(self._casterUUID,self._uuid,1056022)
    --     return
    -- end
    -- XLog.Warning("延长触发")
    -- self._proxy:ChangeBuffTimeByTemplateId(1056022,2, EBuffModifyType.Value,EBuffValueRefType.BornTime)
     
end

-- 剑气命中：计算本次施加者提供的剑损易伤等级，用于首次创建或升级。
function XBuffScript1056022:GetSwordScarLevel()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._casterUUID, SwordScarVulnerabilityTalentBuff)
    if not success then
        return 1
    end

    return math.min((talentLevel or 0) + 1, SwordScarMaxLevel)
end

---@param dt number @ delta time 
function XBuffScript1056022:Update(dt)
    --每帧执行
    Base.Update(self, dt)
    ------------执行------------

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript1056022:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript1056022:Terminate()
    Base.Terminate(self)
end

return XBuffScript1056022
