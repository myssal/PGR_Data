local Base = require("Gameplay/Haru2Fight/XHaru2LevelBase_Present")

-- 幻痛囚笼副本(1000002)的 Present 脚本：仿 Level_6018_Present 继承 XHaru2LevelBase_Present，
-- 复用 Haru2 控制中心(XHaru2FightControlCenter)的切人(ExecSwitchChar)/PT/破韧逻辑。
---@class XLevelScript1000002:XHaru2LevelBase_Present
local XLevelScript1000002 = XDlcScriptManager.RegLevelPresentScript(1000002, "XLevelPresentScript1000002", Base)

function XLevelScript1000002:Ctor(proxy)
end

function XLevelScript1000002:Init()
    Base.Init(self)
end

function XLevelScript1000002:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XLevelScript1000002:Update(deltaTime)
    Base.Update(self, deltaTime)
end

function XLevelScript1000002:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
end

function XLevelScript1000002:DispatchLuaEvent(eventType, eventArgs, targetType)
    Base.DispatchLuaEvent(self, eventType, eventArgs, targetType)
end

function XLevelScript1000002:Terminate()
    Base.Terminate(self)
end

return XLevelScript1000002
