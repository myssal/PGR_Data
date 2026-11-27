local XFightControlCenter = require("Gameplay/Haru2Fight/XHaru2FightControlCenter")
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")

---@class XHaru2LevelBase_Present
local XHaru2LevelBase_Present = XClass(nil, "XHaru2LevelBase_Present")

---@param proxy XDlcCSharpFuncs
function XHaru2LevelBase_Present:Ctor(proxy)
    self._proxy = proxy
    ---@type XHaru2FightControlCenter
    self._fightControlCenter = XFightControlCenter.New(self)
    ---@type XPlayerNpcContainer
    self._playerNpcContainer = XPlayerNpcContainer.New(self._proxy)
end

function XHaru2LevelBase_Present:Init()
    --Haru2玩法生效期间常驻专属输入上下文，由玩法生命周期统一管理。
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(true)
    end
    self._playerNpcContainer:Init(
        function(npcUUID, index)
            local npcObj = self._proxy:GetActorScriptObject(EScriptType.Npc, npcUUID, self._proxy:GetNpcTemplate(npcUUID).ScriptId) --[[@as XHaru2CharBase]]
            if not (npcObj and npcObj.LevelCreateCallBack) then return end
            npcObj:LevelCreateCallBack()
        end,
        nil
    )
    self._fightControlCenter:Init()
end

function XHaru2LevelBase_Present:Update(deltaTime)
    self._fightControlCenter:Update(deltaTime)
end

function XHaru2LevelBase_Present:HandleEvent(eventType, eventArgs)
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._fightControlCenter:HandleEvent(eventType, eventArgs)
end

function XHaru2LevelBase_Present:HandleLuaEvent(eventType, eventArgs)
    self._fightControlCenter:HandleLuaEvent(eventType, eventArgs)
end

function XHaru2LevelBase_Present:DispatchLuaEvent(eventType, eventArgs, targetType)
    --由于lua事件不会发送给调用dispatch的proxy, 而子模块又和关卡脚本复用同一个proxy, 因此不得不在这里进行转发
    self._fightControlCenter:HandleLuaEvent(eventType, eventArgs)
    self._proxy:DispatchLuaEvent(targetType, eventType, eventArgs)
end

---PT评分等级发生变化的通知
---@param oldRank number 变化前评分等级
---@param newState number 变化后评分等级
function XHaru2LevelBase_Present:Haru2OnPTRankChangeAfter(oldRank, newState)
end

function XHaru2LevelBase_Present:Terminate()
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(false)
    end
end

return XHaru2LevelBase_Present
