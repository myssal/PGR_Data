-- 共用技能类合入主Buff文件；这里只保留正式Skill脚本编号入口。
-- 连闪入口只消费7100528；每轮仅选定目标可触发Lua斩杀，未斩杀不再续资格。
local Base = require("Buff/Buff_7100529").FlashSkillBase
local XSkill7000120 = XDlcScriptManager.RegSkillScript(7000120, "XSkill7000120", Base)

-- 正式技能 Atk123 仅启动动作7000120；连闪1秒资格由主Buff7100529管理。
function XSkill7000120:GetFlashConfig()
    return 7000120, 7000120, 7100528
end

return XSkill7000120
