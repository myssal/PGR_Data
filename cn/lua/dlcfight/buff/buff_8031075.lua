--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031075 : XBuffBase
---@field _effectActive boolean
---@field _effectFinished boolean
---@field _orbApplied boolean
local XBuffScript8031075 = XDlcScriptManager.RegBuffScript(8031075, "XBuffScript8031075", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ORB_BUFF_ID = 8031076
local EXPLOSION_BUFF_ID = 8031077
local REMOVE_INVISIBILITY_BUFF_ID = 8031017
local REMOVE_THROW_MARKER_BUFF_ID = 8031078

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031075:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if self._effectActive or self._effectFinished or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 接管已有 Buff 时只继承血球状态，不因重新取得控制权重复添加。
    if isGainControl then
        self._effectActive = self._proxy:CheckBuffByKind(self._uuid, ORB_BUFF_ID)
        self._effectFinished = not self._effectActive
        self._orbApplied = true
        return
    end

    self._effectActive = true
    self._orbApplied = false
end

function XBuffScript8031075:InitEventCallBackRegister()
    -- 此受击事件仅全局派发，回调内按持有者 UUID 过滤。
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param hitType EConfigHitType
function XBuffScript8031075:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID == self._uuid then
        self:PlayExitEffect()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031075:Update(dt)
    Base.Update(self, dt)

    if not self._effectActive or self._orbApplied or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- Buff 初始化阶段不能施加添加 Buff 的 Magic；首次更新时再挂血球。
    self._orbApplied = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, ORB_BUFF_ID, 1, 0, 0)
end

function XBuffScript8031075:Terminate()
    self:PlayExitEffect()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript8031075:PlayExitEffect()
    if not self._effectActive then
        return
    end

    self._effectActive = false
    self._effectFinished = true
    local proxy = self._proxy
    if proxy:CheckNpc(self._uuid) then
        -- 爆炸 Buff 自行定位且停止跟随；先添加它，再移除无限持续的血球 Buff。
        proxy:ApplyMagic(self._uuid, self._uuid, EXPLOSION_BUFF_ID, 1, 0, 0)
        -- 通过即时 Buff 分别移除隐身和投技标记。
        proxy:ApplyMagic(self._uuid, self._uuid, REMOVE_INVISIBILITY_BUFF_ID, 1, 0, 0)
        proxy:ApplyMagic(self._uuid, self._uuid, REMOVE_THROW_MARKER_BUFF_ID, 1, 0, 0)
        if self._orbApplied then
            proxy:RemoveBuff(self._uuid, ORB_BUFF_ID)
        end
    end
end

return XBuffScript8031075
