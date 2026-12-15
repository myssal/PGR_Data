--v2
-- Relink 单人训练场。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript9012
---@field _proxy XDlcCSharpFuncs
---@field _chainAudioPlayer XRelinkChainAudioPlayer
---@field _localPlayerNpc number
---@field _infiniteReviveArmorMagicId number
---@field _deathZoneId number
---@field _deathZoneReturnX number
---@field _deathZoneReturnY number
---@field _deathZoneReturnZ number
---@field _outOfBoundsTipId number
---@field _outOfBoundsTipSilentDuration number
---@field _outOfBoundsTipElapsed number
local XLevelScript9012 = XDlcScriptManager.RegLevelPresentScript(9012, "XLevelPresentScript9012")

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XLevelScript9012:Ctor(proxy) -- 构造训练场表现脚本并保存代理对象。
    self._proxy = proxy
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XLevelScript9012:Init() -- 初始化本端复活甲与9002同款死区保护；死区1传回中心点4，入场前三秒仅屏蔽越界文字。
    self._chainAudioPlayer:Init()
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger)
    self._localPlayerNpc = 0
    self._infiniteReviveArmorMagicId = 1000495 -- 通用优先级50复活甲，消耗后由脚本重新补充。
    self._deathZoneId = 1
    self._deathZoneReturnX, self._deathZoneReturnY, self._deathZoneReturnZ = self._proxy:GetSpotOptimise(4)
    self._outOfBoundsTipId = 90204
    self._outOfBoundsTipSilentDuration = 3
    self._outOfBoundsTipElapsed = 0
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript9012:HandleEvent(eventType, eventArgs) -- 入场绑定玩家并发放复活甲；本端玩家进入死区时立即传回中心，静默期结束后显示越界提示。
    self._chainAudioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.EnterLevel then
        self._localPlayerNpc = self._proxy:GetLocalPlayerNpcId()
        self:EnsureInfiniteReviveArmor()
    elseif eventType == EWorldEvent.ActorTrigger then
        if eventArgs.HostSceneObjectPlaceId == self._deathZoneId and eventArgs.TriggerState == 1
            and eventArgs.EnteredActorUUID == self._proxy:GetLocalPlayerNpcId() then
            self._proxy:SetNpcPositionOptimise(eventArgs.EnteredActorUUID, self._deathZoneReturnX, self._deathZoneReturnY, self._deathZoneReturnZ, false)
            if self._outOfBoundsTipElapsed >= self._outOfBoundsTipSilentDuration then
                self._proxy:ShowTip(self._outOfBoundsTipId)
            end
        end
    end
end

---@param dt number @ delta time
function XLevelScript9012:Update(dt) -- 按本关帧时长累计越界提示静默期，并在复活甲消耗后于下一帧补回。
    local tipElapsed = self._outOfBoundsTipElapsed
    if tipElapsed < self._outOfBoundsTipSilentDuration then
        self._outOfBoundsTipElapsed = tipElapsed + dt
    end
    self._chainAudioPlayer:Update(dt)
    self:EnsureInfiniteReviveArmor()
end

function XLevelScript9012:Terminate() -- 结束训练场连锁语音调度。
    self._chainAudioPlayer:Terminate()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XLevelScript9012:EnsureInfiniteReviveArmor() -- 确保训练场玩家始终持有一层可用复活甲。
    if self._localPlayerNpc == 0 or not self._proxy:CheckNpc(self._localPlayerNpc) then
        return
    end

    if not self._proxy:CheckBuffByKind(self._localPlayerNpc, self._infiniteReviveArmorMagicId) then
        self._proxy:ApplyMagic(self._localPlayerNpc, self._localPlayerNpc, self._infiniteReviveArmorMagicId, 1)
    end
end

return XLevelScript9012
