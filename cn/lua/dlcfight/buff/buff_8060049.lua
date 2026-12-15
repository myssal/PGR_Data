local Base = require("Buff/BuffBase/XBuffBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

---@class XBuffScript8060049 : XBuffBase
local XBuffScript8060049 = XDlcScriptManager.RegBuffScript(8060049, "XBuffScript8060049", Base)
-- 效果说明：挂载 NPC 进入 FullChain 时给自身添加 8060050 Magic，离开 FullChain 时移除该 Magic，且已存在时不重复添加。

function XBuffScript8060049:Ctor()
    self.FullChainMagicId = 8060050
    self.magicId = self.FullChainMagicId
    self.level = 1
    self.hasLevel = false
end

function XBuffScript8060049:Init()
    Base.Init(self)
end

-- 注册进入/退出 FullChain 的回调，只在这两个时机处理加减 Magic。
function XBuffScript8060049:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
end

---@param dt number @ delta time
function XBuffScript8060049:Update(dt)
    Base.Update(self, dt)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if not self.hasLevel then
        self.hasLevel, self.level = self._proxy:TryQueryBuffLevel(self._uuid, 8060049)
        if not self.hasLevel or not self.level or self.level <= 0 then
            self.level = 1
        end
    end
end

-- 进入 FullChain：添加 8060050，已存在则跳过，避免重复挂载。
function XBuffScript8060049:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, self.FullChainMagicId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, self.FullChainMagicId, self.level, 0, 0)
end

-- 离开 FullChain：移除 8060050，避免残留。
function XBuffScript8060049:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, self.FullChainMagicId) then
        self._proxy:RemoveBuff(self._uuid, self.FullChainMagicId)
    end
end

function XBuffScript8060049:Terminate()
    Base.Terminate(self)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, self.FullChainMagicId) then
        self._proxy:RemoveBuff(self._uuid, self.FullChainMagicId)
    end
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript8060049:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript8060049
