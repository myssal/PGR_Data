--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/Char_8053")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8127 : XChar8053
---@field LightSwordNpcId number
---@field HatchNpcId number
---@field SummonedTentacleNpcId number
local XChar8127 = XDlcScriptManager.RegCharScript(8127, "XChar8127", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
XChar8127.LightSwordNpcId = 8058
XChar8127.HatchNpcId = 8130
XChar8127.SummonedTentacleNpcId = 8131

return XChar8127
