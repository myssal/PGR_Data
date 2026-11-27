--- SceneObject受击与血条测试
local XSObjHitTest = XDlcScriptManager.RegSceneObjScript(0009, "XSObjHitTest")

---@param proxy XDlcCSharpFuncs
function XSObjHitTest:Ctor(proxy)
    self._proxy = proxy
    self._sceneObjPlaceId = 0
    self._sceneObjUUID = 0
    self._showHpBar = true
    self._damageScale = 1
    self._cancelHit = false
end

function XSObjHitTest:Init()
    self._sceneObjPlaceId = self._proxy:GetSceneObjectPlaceId()
    self._sceneObjUUID = self._proxy:GetSelfSceneObjectUUID()

    self._proxy:RegisterEvent(EWorldEvent.SceneObjectBeforeHit)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectHpChanged)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectAfterHit)
    self:SetHpBarVisible(self._showHpBar)

    XLog.Debug(string.format("[SceneObjectHitTest] Init PlaceId=%d UUID=%d Hp=%d/%d",
        self._sceneObjPlaceId,
        self._sceneObjUUID,
        self._proxy:GetSceneObjectHp(self._sceneObjUUID),
        self._proxy:GetSceneObjectMaxHp(self._sceneObjUUID)))
end

---@param eventType number
---@param eventArgs userdata
function XSObjHitTest:HandleEvent(eventType, eventArgs)
    if eventArgs.SceneObjectUUID ~= self._sceneObjUUID then
        return
    end

    if eventType == EWorldEvent.SceneObjectBeforeHit then
        self:OnBeforeHit(eventArgs)
    elseif eventType == EWorldEvent.SceneObjectHpChanged then
        self:OnHpChanged(eventArgs)
    elseif eventType == EWorldEvent.SceneObjectAfterHit then
        self:OnAfterHit(eventArgs)
    end
end

---@param eventArgs userdata
function XSObjHitTest:OnBeforeHit(eventArgs)
    local damage = math.max(0, math.floor(eventArgs.Damage * self._damageScale))
    if self._cancelHit or damage ~= eventArgs.Damage then
        self._proxy:SetSceneObjectHitContext(eventArgs.ContextId, damage, self._cancelHit)
    end

    XLog.Debug(string.format("[SceneObjectHitTest] BeforeHit Launcher=%d Missile=%d OldHp=%d Damage=%d->%d Cancel=%s",
        eventArgs.LauncherUUID,
        eventArgs.MissileUUID,
        eventArgs.OldHp,
        eventArgs.Damage,
        damage,
        tostring(self._cancelHit)))
end

---@param eventArgs userdata
function XSObjHitTest:OnHpChanged(eventArgs)
    XLog.Debug(string.format("[SceneObjectHitTest] HpChanged OldHp=%d NewHp=%d Damage=%d CurrentHp=%d/%d Reason=%d",
        eventArgs.OldHp,
        eventArgs.NewHp,
        eventArgs.Damage,
        self._proxy:GetSceneObjectHp(self._sceneObjUUID),
        self._proxy:GetSceneObjectMaxHp(self._sceneObjUUID),
        eventArgs.Reason))
end

---@param eventArgs userdata
function XSObjHitTest:OnAfterHit(eventArgs)
    XLog.Debug(string.format("[SceneObjectHitTest] AfterHit OldHp=%d NewHp=%d Damage=%d IsDead=%s",
        eventArgs.OldHp,
        eventArgs.NewHp,
        eventArgs.Damage,
        tostring(eventArgs.IsDead)))
end

---@param show boolean
function XSObjHitTest:SetHpBarVisible(show)
    self._showHpBar = show
    if self._sceneObjUUID > 0 then
        self._proxy:ShowSceneObjectDynamicHpBar(self._sceneObjUUID, show)
    end
end

---@param damageScale number @伤害倍率，0.5表示伤害减半
---@param cancelHit boolean @是否取消受击
function XSObjHitTest:SetHitTest(damageScale, cancelHit)
    self._damageScale = math.max(0, damageScale)
    self._cancelHit = cancelHit
end

function XSObjHitTest:Terminate()
    self:SetHpBarVisible(false)
    self._proxy:UnregisterEvent(EWorldEvent.SceneObjectBeforeHit)
    self._proxy:UnregisterEvent(EWorldEvent.SceneObjectHpChanged)
    self._proxy:UnregisterEvent(EWorldEvent.SceneObjectAfterHit)
end

return XSObjHitTest