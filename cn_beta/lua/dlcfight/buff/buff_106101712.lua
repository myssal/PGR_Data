local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101712 : XBuffBase
local XBuffScript106101712 = XDlcScriptManager.RegBuffScript(106101712, "XBuffScript106101712", Base)

-- 原712伤害上限已合并到106101711；保留注册以兼容仍引用712脚本的配置。

return XBuffScript106101712
