--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local FightBase = require("Common/XFightBase")
local Haru2Level = require("Gameplay/Haru2Fight/XHaru2LevelBase_Present")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript10023101 : XFightBase
---@field _fightControlCenter XHaru2FightControlCenter
---@field _playerNpcContainer XPlayerNpcContainer
local LevelScript = XDlcScriptManager.RegLevelPresentScript(10023101, "XLevelScript10023101", FightBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcSkillBeginBefore = EWorldEvent.NpcSkillBeginBefore
local Haru2PortraitClick = EWorldEvent.Haru2PortraitClick
local Haru2ComboPortraitClick = EWorldEvent.Haru2ComboPortraitClick
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcSkillActionKeyframeSendUIEvent = EWorldEvent.NpcSkillActionKeyframeSendUIEvent
local Npc = EScriptType.Npc

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COMMANDER_KIND = 7000
local PT_START_SKILL_ID = 7000115

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 沿用本关原有 7004 的关卡控制中心、玩家容器和输入上下文。
---@param proxy XDlcCSharpFuncs
LevelScript.Ctor = Haru2Level.Ctor

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 关卡代理的宿主是关卡，使用 7004 的关卡初始化入口。
LevelScript.Init = Haru2Level.Init

---@param dt number
function LevelScript:Update(dt)
    local center = self._fightControlCenter
    if not center._commanderInitialized then
        local npcUUID = self._proxy:GetLocalPlayerNpcId()
        if npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and self._proxy:GetNpcKind(npcUUID) == COMMANDER_KIND then
            center._commanderInitialized = self._proxy:Haru2ConfigureCommanderPT(npcUUID)
        end
    end

    if center._commanderInitialized then
        -- 保留普通战斗的破韧恢复。PT 计时由指挥官组件推进。
        center:UpdateHaru2PBRecoveryActions()
    else
        Haru2Level.Update(self, dt)
    end
end

---@param eventType number
---@param eventArgs userdata
function LevelScript:HandleEvent(eventType, eventArgs)
    if self._fightControlCenter._commanderInitialized then
        if eventType == NpcSkillBeginBefore then
            -- 专用技能在 Exec 中用同一次释放启动倒计时，并执行技能表的表现 Magic。
            local npcUUID = eventArgs.LauncherNpcUUID
            if eventArgs.SkillId == PT_START_SKILL_ID and npcUUID == self._proxy:GetLocalPlayerNpcId() then
                local template = self._proxy:GetNpcTemplate(npcUUID)
                local commander = template and self._proxy:GetActorScriptObjectOptimise(Npc, npcUUID, template.ScriptId)
                local castId = eventArgs.SkillCastId
                if commander and commander.OnActionlessCommanderPTStartBegan and self._proxy:Haru2BeginCommanderPT(npcUUID, PT_START_SKILL_ID, castId) then
                    commander:OnActionlessCommanderPTStartBegan(PT_START_SKILL_ID, castId)
                end
            end
            return
        elseif (eventType == NpcSkillActionKeyframeSendEvent or eventType == NpcSkillActionKeyframeSendUIEvent) and eventArgs.EventName == "Haru2PowerTimeEnd" then
            -- 原 7004 会响应任意角色的普通 PT 结束帧，本关由指挥官自身的 PT 组件收尾。
            return
        elseif eventType == Haru2PortraitClick or eventType == Haru2ComboPortraitClick then
            -- 单人指挥官 PT 只使用启动键，头像不发起换人或合击。
            return
        end
    end

    Haru2Level.HandleEvent(self, eventType, eventArgs)
end

---@param eventType integer
---@param eventArgs table
LevelScript.HandleLuaEvent = Haru2Level.HandleLuaEvent

LevelScript.Terminate = Haru2Level.Terminate

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param eventType integer
---@param eventArgs table
---@param targetType EScriptType
LevelScript.DispatchLuaEvent = Haru2Level.DispatchLuaEvent

return LevelScript
