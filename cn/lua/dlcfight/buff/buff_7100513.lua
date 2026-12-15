-- 【三级接入预留】蓝球上限/回复、强化弹上限/装填量尚未确定正式接口与数值。
-- 后续Lua负责的数值统一放文件头的三级参数中；本轮不编造数值或假装占位已经生效。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100513 : XBuffBase
local XBuffScript7100513 = XDlcScriptManager.RegBuffScript(7100513, "XBuffScript7100513", Base)

-- 占位脚本：蓝球能量上限与回复、强化弹上限与装填数量增加。
-- 数值与具体生效方式尚未接入，此脚本当前不注册事件、不修改角色属性。

return XBuffScript7100513
