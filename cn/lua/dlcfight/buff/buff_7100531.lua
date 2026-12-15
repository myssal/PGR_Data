-- 7100531是指挥官格挡词缀的纯标记，不在Buff脚本中写数值。
-- 实际格挡数值由Char_7000.lua的BLOCK_AFFIX_VALUES按Buff等级设置。
local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100531 = XDlcScriptManager.RegBuffScript(7100531, "XBuffScript7100531", Base)

return XBuffScript7100531