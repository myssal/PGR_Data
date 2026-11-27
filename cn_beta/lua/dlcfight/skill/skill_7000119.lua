-- 共用技能类合入主Buff文件；这里只保留正式Skill脚本编号入口。
-- 初闪入口只消费7100527；真实斩杀后由主Buff等待、公共收尾，再授予7100528。
local Base = require("Buff/Buff_7100529").FlashSkillBase
local XSkill7000119 = XDlcScriptManager.RegSkillScript(7000119, "XSkill7000119", Base)

-- 正式技能 Atk122 仅启动动作7000119；初始3秒资格由主Buff7100529管理。
function XSkill7000119:GetFlashConfig()
    return 7000119, 7000119, 7100527
end

return XSkill7000119
