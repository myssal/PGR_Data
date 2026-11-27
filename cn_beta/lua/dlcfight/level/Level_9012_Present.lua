-- Relink 单人训练场。
local XLevelScript9012 = XDlcScriptManager.RegLevelPresentScript(9012, "XLevelPresentScript9012")
local InfiniteReviveArmorMagicId = 1000495 -- 通用优先级50复活甲，消耗后由脚本重新补充。

---@param proxy XDlcCSharpFuncs
function XLevelScript9012:Ctor(proxy) -- 构造训练场表现脚本并保存代理对象。
    self._proxy = proxy
end

function XLevelScript9012:Init() -- 注册玩家进入事件并初始化本端玩家引用。
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._localPlayerNpc = 0
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript9012:HandleEvent(eventType, eventArgs) -- 玩家进入训练场时绑定本端角色并立即发放复活甲。
    if eventType == EWorldEvent.EnterLevel then
        self._localPlayerNpc = self._proxy:GetLocalPlayerNpcId()
        self:EnsureInfiniteReviveArmor()
    end
end

---@param dt number @ delta time
function XLevelScript9012:Update(dt) -- 持续检查本端复活甲，在其被消耗后于下一帧补回。
    self:EnsureInfiniteReviveArmor()
end

function XLevelScript9012:EnsureInfiniteReviveArmor() -- 确保训练场玩家始终持有一层可用复活甲。
    if self._localPlayerNpc == 0 or not self._proxy:CheckNpc(self._localPlayerNpc) then
        return
    end

    if not self._proxy:CheckBuffByKind(self._localPlayerNpc, InfiniteReviveArmorMagicId) then
        self._proxy:ApplyMagic(self._localPlayerNpc, self._localPlayerNpc, InfiniteReviveArmorMagicId, 1)
    end
end

function XLevelScript9012:Terminate() -- 训练场表现脚本卸载时无需执行额外结算或清理。
end

return XLevelScript9012
