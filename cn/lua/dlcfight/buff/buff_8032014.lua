--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032014 : XBuffBase
local XBuffScript8032014 = XDlcScriptManager.RegBuffScript(8032014, "XBuffScript8032014", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local AIM_BLOCK_BUFF_KIND = 8032080

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
function XBuffScript8032014:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加时执行，控制权转移不重复移除或发送信号。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 移除同一Buff持有者身上的瞄准屏蔽，交由8032080的结束逻辑恢复指挥官按键2。
    self._proxy:RemoveBuff(self._uuid, AIM_BLOCK_BUFF_KIND)

    -- 保留原有客户端通知关卡信号4的逻辑，先解除屏蔽再发送信号。
    if XMain.IsClient then
        self._proxy:SendCombatSignal(self._uuid, 4)
    end
end

return XBuffScript8032014
