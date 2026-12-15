-- 主界面菜单态唯一来源（Main=主页 / Second=二级终端 / Calendar=周历）
local XUiMainMenuType = {
    Main = 1,
    Second = 2,
    Calendar = 3,
}

-- 【改版】二级界面（终端/周历）"左侧让位 + 镜头偏移 + 看板转向"整组屏蔽开关（手动，一处控制三处引用：
-- XUiMainSkinAnim 的左侧组 LeftUiEnable/LeftUiDisable、XUiMainCamera 的二级菜单机位、XUiMainSkinRoleFacing 的终端朝向补间）：
-- true = 屏蔽：打开二级界面不再隐藏 PanelLeftTop/PanelLeftBottom（含 PanelLeftTop/RolePanel/Bg；面板 prefab 初值 alpha=1 即常显）、
--        近景机位不再切 SecondEnter/Tolist（无镜头偏移）、看板角色不再转向；
-- false = 恢复旧表现。
-- 范围说明：RightDisable/RightEnable 不在此开关内——右上角 PanelRightTop 与一级按钮区仍按原设计在展开二级界面时让位、
-- 回主页时经 RightEnable 回显（回显侧与让位侧成对，自身可恢复）。
-- LeftUi 两条必须成对同开关：只屏让位侧会让回主页时对已 alpha=1 的面板重播 0→1 淡入（闪烁）。
XUiMainMenuType.MaskSecondMenuYield = true

return XUiMainMenuType
