-- XSignBoardBase：主界面看板抽象基类。
-- XUiMainOther（适配层）经工厂 _CreateSignBoard 按环境选用具体子类实例
-- （XUiPanelSignBoard / 未来 XUiBigworldSignBoard），调用方只认本基类契约方法/字段，
-- 不感知具体看板类；新增看板类只需继承本基类并 override 抽象方法，再在工厂 return。
-- XClass 机制：New 时 create 递归先调本 Ctor 再调子类 Ctor，子类无需手动调 super。
local XSignBoardBase = XClass(nil, "XSignBoardBase")

XSignBoardBase.SignBoardOpenType = {
    MAIN = 1,
    FAVOR = 2,
}

-- Ctor 签名与 XUiPanelSignBoard 一致；统一契约字段，子类 Ctor 自动随后执行各自 Init
function XSignBoardBase:Ctor(ui, parent, openType, playCb, StopCb, modelParent)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.Parent = parent
    self.OpenType = openType
    self.ModelParent = modelParent
    self.PlayCb = playCb
    self.StopCb = StopCb
    -- 契约字段（XUiMainOther 直接读，子类初始化时填实）
    self.Enable = false           -- XUiMainOther:OnChangeSync 读
    self.RoleModel = nil         -- XUiMainOther:GetRoleModel 读
    self.DisplayState = nil      -- XUiMainOther:GetRoleModelTransform 读 .Model
    self.SignBoardPlayer = nil   -- XUiMainOther:ForceStopAnim 读 .PlayerData.PlayingElement
    self.PrepareDestory = false  -- XUiMainOther:SafeCreateSignBoard 经 IsPrepareDestory 读
end

-- 抽象方法：子类必须 override；漏 override 在调用处立即 error 暴露
function XSignBoardBase:OnEnable()
    error("[XSignBoardBase] OnEnable must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:OnDisable()
    error("[XSignBoardBase] OnDisable must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:OnDestroy()
    error("[XSignBoardBase] OnDestroy must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:Stop(force)
    error("[XSignBoardBase] Stop must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:OnStop(playingElement, force)
    error("[XSignBoardBase] OnStop must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:SetEnable(enable)
    error("[XSignBoardBase] SetEnable must be overridden by " .. tostring(self.__cname))
end

function XSignBoardBase:DoRandomAndChangeDisplayCharacter()
    error("[XSignBoardBase] DoRandomAndChangeDisplayCharacter must be overridden by " .. tostring(self.__cname))
end

-- 以下两方法逻辑简单（赋值/读字段），给默认实现；子类可按需 override
function XSignBoardBase:SetPrepareDestory()
    self.PrepareDestory = true
end

function XSignBoardBase:IsPrepareDestory()
    return self.PrepareDestory
end

return XSignBoardBase
