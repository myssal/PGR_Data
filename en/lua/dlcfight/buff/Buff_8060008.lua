--v3
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8060008 : XBuffBase
---@field magicId number 增伤Magic ID
---@field magicLevel number 增伤效果等级
---@field hasLevel boolean 是否已获取本体Buff等级
---@field _removeBuffTime number 失盾后移除增伤的战斗时间，-1表示未计时
local XBuffScript8060008 = XDlcScriptManager.RegBuffScript(8060008, "XBuffScript8060008", Base)
--效果说明：有护盾时加攻，失去护盾后增伤继续保留3秒。
local SHIELD_LOSS_DURATION = 3

---@return nil
function XBuffScript8060008:Ctor()
    self.magicId=8060009
    self._removeBuffTime = -1
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function XBuffScript8060008:ScriptInit(isGainControl)
    --初始化
    Base.ScriptInit(self,isGainControl)
    ------------配置------------
    self.magicLevel=1 --等新接口直接获取自己的BUFF等级
    ------------执行------------
    self.hasLevel=false
    self._removeBuffTime = -1
    if isGainControl then
        -- 换端后无护盾时，先清理旧端同步过来的增伤，不继续沿用失盾计时。
        if self._proxy:GetNpcProtector(self._uuid) <= 0 and self._proxy:CheckBuffByKind(self._uuid, self.magicId) then
            self._proxy:RemoveBuff(self._uuid, self.magicId)
        end
    end
end

---@param dt number @ delta time
---@return nil
function XBuffScript8060008:Update(dt)
    --每帧执行
    Base.Update(self, dt)
    ------------执行-------------
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    if self.hasLevel==false then
        self.hasLevel,self.magicLevel=self._proxy:TryQueryBuffLevel(self._uuid,8060008)--获取自身的BUFF等级
    end

    local protector =self._proxy:GetNpcProtector(self._uuid)
    if protector > 0 then
        if self._removeBuffTime >= 0 then
            self._removeBuffTime = -1 -- 重新获得护盾，取消移除计时。
        end
        if not self._proxy:CheckBuffByKind(self._uuid, self.magicId) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self.magicId, self.magicLevel)
        end
    elseif self._proxy:CheckBuffByKind(self._uuid, self.magicId) then
        local currentTime = self._proxy:GetFightTime()
        if self._removeBuffTime < 0 or self._removeBuffTime > currentTime + SHIELD_LOSS_DURATION then
            -- 首次失盾、旧计时缺失或时钟回退时补建有限期限，不逐帧刷新。
            self._removeBuffTime = currentTime + SHIELD_LOSS_DURATION
        elseif currentTime >= self._removeBuffTime then
            self._removeBuffTime = -1
            self._proxy:RemoveBuff(self._uuid, self.magicId)
        end
    elseif self._removeBuffTime >= 0 then
        self._removeBuffTime = -1
    end
end

---@param eventType number
---@param eventArgs userdata
---@return nil
function XBuffScript8060008:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XBuffScript8060008:Terminate()
    self._removeBuffTime = -1
    Base.Terminate(self)
    if self._proxy:CheckNpc(self._uuid) then
        if self._proxy:CheckBuffByKind(self._uuid, self.magicId) then
            self._proxy:RemoveBuff(self._uuid, self.magicId)
        end
    end
end

return XBuffScript8060008
