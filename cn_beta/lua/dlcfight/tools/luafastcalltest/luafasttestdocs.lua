--v0
-- 本文件仅保存文档，不执行代码；测试入口无需加载本文件。
--[====[
# LuaFastCall 测试文档

入口：LuaFastTestMain.lua；用例清单：LuaFastTestCases.lua（返回字符串数组）。
测试逻辑版本 2026-11-19.1，共 3,878 组。新增 221 个 ProxySignature 组，映射两个 XFightScriptProxy 源文件中的 779 个带 XLuaFastCall 标签的声明。用例使用同签名的无副作用夹具，覆盖普通 Wrap 与 FastCall 的输入、输出及默认参数，不执行战斗逻辑。另增加 Writer.ChildrenAndOuts 和 Encoding.OddResultOffsets。

业务标签或签名变化后，同步更新 C# 测试夹具和 Lua 签名用例，再执行 XLua/Generate Code。
以下历史记录的日期、结果和哈希属于当时版本，不表示当前文件哈希。

## 从客户端调试控制台执行

控制台默认在 Matrix LuaEnv 中执行，需要转发到已初始化 FastCall 的战斗 LuaEnv。
先进入战斗，并保持 LuaProfiler Hook 关闭，再执行：

```lua
local fight = CS.StatusSyncFight.XFightClient.FightInstance
assert(fight and fight.FightLuaEngine, "请先进入战斗")
fight.FightLuaEngine:InvokeStr([[
    local test = dofile("D:/HARU/Product/Lua/DlcFight/Tools/LuaFastCallTest/LuaFastTestMain.lua")
    local report = test.Run({ Verbose = true })
    print("总组数:", report.Total, "通过:", report.Passed, "失败:", report.Failed)
    print("日志路径:", report.LogPath)
    assert(report.Failed == 0, "测试失败，请查看日志")
]])
```

手机将上述 dofile 路径替换成设备上实际下发的文件路径。
下面使用说明中的直接 Run 示例适用于已经处于战斗 LuaEnv 的入口。


============================================================
使用说明
============================================================

# LuaFastCall / LuaTableWriter 客户端回归

当前版本 `2026-11-18.3`：**3,655 组**，其中 **3,633 组 Wrap/FastCall 对照 + 22 组 Writer 独立测试**。
组名清单见 [LuaFastTestCases.lua](LuaFastTestCases.lua)，本轮结果、统计口径和覆盖范围见 本文件“当前覆盖与验证结果”部分。
`test.List()` 只列出组名，不创建 C# 测试对象、不运行测试。

独立 C# 夹具：`Dev/ExLib/StatusSyncFight/Script/XLuaFastCallTest.cs`。
不依赖战斗 ScriptProxy，不修改业务方法表。Lua 文件加载时仅返回入口，调用 `Run` 才执行。

## 构建前

1. 等待 C# 编译通过，执行 **XLua/Generate Code**，再等待生成代码编译通过。
2. 确保打包了测试类、其普通 Wrap、FastCall 回调和注册代码。
3. 在已初始化 FastCall 的 DlcFight LuaEnv 中运行。生成之后已经存活的 LuaEnv 必须重新创建。
4. 手机通过客户端已有的文件下发/执行功能放置 `LuaFastTestMain.lua`；它不依赖同目录其他 Lua 文件。

## 执行

```lua
local test = dofile("<设备可读取的绝对路径>/LuaFastTestMain.lua")
local report = test.Run()
assert(report.Failed == 0, "测试失败，查看 " .. report.LogPath)
```

Win 开发环境路径示例：

```lua
local test = dofile("D:/HARU/Product/Lua/DlcFight/Tools/LuaFastCallTest/LuaFastTestMain.lua")
local report = test.Run({ Filter = "Reentry.", Verbose = true })
```

选项均可省略：

| 选项 | 默认值 | 含义 |
|---|---|---|
| `Filter` | 全部 | 用例编号的字面子串；无匹配直接报错 |
| `CaseId` | 全部 | 完整组名精确匹配，可用于失败重放；与 Filter 同时提供时须同时满足 |
| `Verbose` | `true` | 输出四阶段完整值；`false` 仍保留 BEGIN/END、异常、结果和汇总 |
| `Seed` | `20261118` | 压力测试种子，不修改全局 `math.random` 状态 |
| `Iterations` | `1000` | 压力测试循环次数 |

例如单独重放 `Writer.Coroutine`、`Reentry.Depth.33`、`String.MultiReturn.2`。
筛选是子串匹配，完整编号也可能匹配更长编号，实际执行列表以 BEGIN 为准。
每个用例执行后检查 FastCall 基础值、多返回值和 Writer 是否还能正常工作；恢复失败立即终止。

返回报告包含 `Version / Total / Passed / Failed / Failures / Notes / LogPath / Seed`。
还包含 `PairedGroups / WriterGroups / Comparisons / RecoveryComparisons / ExpectedDifferences / Calls`。
`Comparisons` 统计用例内经统一入口进行的顶层双路径检查；恢复检查单独计数，递归子调用不重复计为一组。
多 LuaEnv 夹具内部另有直接 Wrap/FastCall 断言，不计入统一入口的 Comparisons/Calls。
单例失败会继续执行其余用例；初始化或恢复失败抛出 fatal 错误，日志仍保留。

## 覆盖及判定

- 七种直接支持类型的输入、返回、ref/out；ref 的结果作为额外 Lua 返回值，不修改 Lua 局部变量。
- 零返回值、混合类型、默认参数、重载、32 输入和 16 输出。
- 整数精确边界、浮点 NaN/Infinity/负零/次正规数；long 用 Lua 5.3 整数常量，禁止经过浮点构造。
- 字符串 null/空串/内嵌 NUL、多国语言、Emoji、组合字符；40 字节缓存、4096 字节共享返回缓冲、64 KiB 临时缓冲边界。
- C# 独立构造返回文本，与 Lua 独立预期比较；Lua 输入文本也由 C# 独立构造预期并验证。
- 非法 UTF-8 严格与普通 xLua 对照：成功/失败必须一致，成功时返回内容和数量必须一致。覆盖 0–255 单字节、长前缀、内嵌 NUL、字符串 ref 和重载。不再允许“xLua 成功但 FastCall 解码报错”。
- 缺参、多参、128 个实参、错类型、数值转换、错误 receiver、已释放 handle、C# 异常。
- 原生同时嵌套上限 32；31/32 成功、33/64 捕获 `XLuaFastCall nesting limit`，超限后重新完成 32 层调用。
- 递归、不同方法/实例交替嵌套、长串、C#/Lua 深层异常、Writer 和 GC 混合调用。
- Writer 返回 null/空表、混合键值、嵌套/共享/循环结构、大表、深表、保留返回表跨后续调用和 GC。
- Writer 协程调用必须在方法体前拒绝；null 键、负容量、无效 Writer、无效子 Writer、过期 Writer、构造异常。

普通 Wrap 仅作为 FastCall 转换语义的对照，不测试普通 LuaTable 参数接口。
所有非 Writer 组必须实际执行对照，否则该组失败。统一入口比较成功/失败、C# 输入及输出快照、方法进入顺序、
Lua 返回数量/顺序/类型/内容、数值的 integer/float 子类型；C# 数值快照保留浮点位模式，字符串保留完整 UTF-16 转义。
即使容错用例用 pcall 接住异常，对照不一致仍会保留为该组失败。
主要及交替递归对象各有独立 Wrap 参考对象；注册表生命周期用例有意测试指定对象本身的失效/复用语义。
只有 33/64 层超限和在第 32 层捕获超限继续执行这三项，明确允许与 Wrap 不同，并检查 FastCall 的具体限制错误。
不添加 FastCall 不支持类型的签名；错误类型测试仅向受支持签名故意提供非法 Lua 输入。
少参、多参或错类型可能按 xLua 语义转换、补零或忽略；不会笼统要求所有情况都报错。

## 日志

文件位于 `Application.persistentDataPath/LuaFastCallTest/`，每次运行生成唯一日志，并逐行刷新。
同样输出到 Unity 日志，方便手机调试通道查看。测试诊断日志不受业务 `IsDebug` 开关限制。

`LUA_SEND → CS_RECV → CS_SEND → LUA_RECV` 记录 call、parent、depth、case、path 和实际类型。
Writer 的 `CS_TABLE_SET / CS_TABLE_LINK` 描述实际写入内容和表身份关系，`CS_SEND` 标记构造结束。
绑定层拒绝调用时没有 `CS_RECV`，而是 `LUA_ERROR`；不能把未执行的方法伪装成已收到参数。

字符串包含完整转义内容、长度和 UTF-8 FNV-1a 校验值。C# 文本转义 UTF-16，Lua 文本转义 UTF-8，
可直接比较 UTF-8 长度/校验值，不直接比较两种转义文本。长记录按 record/chunk 编号分块，不截断。
Lua 返回值使用显式数量，保留中间/尾部 nil。表用引用编号表示共享和循环，避免打印无限递归。

`pcall` 不能捕获原生崩溃。若进程异常退出，最后一个只有 BEGIN 没有 END 的用例是定位线索，
结合 Android tombstone/logcat、iOS crash report 或 Windows dump 分析，再按 Filter 单独重放。
未完成的用例不算通过。

## 平台验收

Win Player、Android 真机、iOS 真机、各目标模拟器分别执行同一版本用例。
启动记录 Unity/应用/系统/CPU/指针位数/Mono 或 IL2CPP，以及 Lua 版本和种子。
Editor 结果不能替代 IL2CPP/AOT 和各架构原生库验证；测试不自动切换构建平台。

测试运行有意分配参数快照、预期值、日志缓冲和闭包，以隔离嵌套上下文并保留独立断言依据；
它不是性能基准，不应在正常每帧逻辑中调用。回调与 Proxy handle 在 Run 结束时释放。

最新解码兼容性修复及三工程验证结果见 本文件“历史记录：UTF-8 修复验证”部分。

扩展覆盖包含数值转换矩阵、严格数值/字符串重载、各位置错参、全部默认参数省略数量、32 输入/16 输出同时满槽、
32 输入/15 ref 混合槽位、交错 out/ref、16 字符串输出、非法 UTF-8 结构及偏移、非法 UTF-16 代理项组合、
精确累计输出字节边界、普通协程交替调用、内部捕获异常继续返回、注册表扩容复用、同一 receiver 重置、多 LuaEnv 隔离，
以及 8 个固定派生种子的随机字节和数字测试。Fuzz 失败信息保留 seed、seedIndex、iteration 和完整字节转义；用相同 Seed 和 CaseId 重放。

============================================================
当前覆盖与验证结果
============================================================

# 2026-11-18 覆盖扩展验证

版本：`2026-11-18.3`，Lua 文件版本 `--v2`。
仅修改独立测试夹具、测试脚本、对应生成绑定及文档；未修订 FastCall/xLua/业务实现，未提交 SVN。

## 最终结果

Client / Unity 2022.3.52f1 / Win Editor / Mono，Play Mode 停止，独立 LuaEnv。
执行前通过反射确认 LuaProfiler `lua_pcallk_hook` 未安装，没有重新启用 Profiler。

```text
total=3655 passed=3655 failed=0
pairedGroups=3633 writerGroups=22
comparisons=11132 recoveryComparisons=7310
expectedDifferences=3 calls=43020
```

完整日志：`C:/Users/zhangqingbin/AppData/LocalLow/kurogame/Haru/LuaFastCallTest/20261118-103817-055-8abd8582.log`。
汇总副本：`D:/HARU/Dev/Client/Temp/lfc-expanded-results.txt`。
默认压力轮数 1000；Fuzz 为 8 个派生种子，各 128 轮。一次测试组可以包含多次调用，不能把组数与对照次数混为一谈。
两项深度超限用例和内部捕获超限用例均实际执行 Wrap，验证其成功；FastCall 验证受控报错或内部捕获后恢复。
Writer 没有 FastCall 接口，22 组按独立输出、错误与恢复断言统计，不伪装成双路径对照。
多环境内部的额外成对断言不重复计入顶层 `comparisons`。

| 组名前缀 | 组数 |
|---|---:|
| Matrix | 3046 |
| Encoding | 332 |
| Tolerance | 116 |
| Primitive | 47 |
| String | 46 |
| Writer | 22 |
| Reentry | 14 |
| Registry | 11 |
| Environment | 10 |
| Fuzz | 8 |
| Coroutine | 1 |
| Signature | 1 |
| Stress | 1 |
| 合计 | 3655 |

完整组名由实际 `Test.List()` 生成到 LuaFastTestCases.lua，并检查组名无重复。

## 验证测试本身

- C# 夹具及生成代码编译通过。
- 本轮 `XLua/Generate Code` 日志确认完成；FastCall 生成 skipped groups/signatures 为 0。
- 故意将 FastCall 的 EchoInt(0) 返回值改为 999：对应组正确失败。
- 故意令 FastCall 的 EchoInt(0) 抛错、Wrap 正常返回：容错矩阵即使有 pcall，该组仍正确失败。
- 注入仅发生在一次性验证 LuaEnv 的测试方法表中，验证后还原，没有修改实现源码。
- 最后增强超限对照的 Wrap 返回值断言后，8 组 Reentry.Depth 定向回归通过。

## 主要扩展

- 同一合法签名上的缺参、多参、nil、bool、数值、数字字符串、普通 table、function、thread、userdata 输入；不增加不支持的 FastCall 签名。
- 数字值上下界两侧、Lua integer/float 表达区别、float 舍入中点/溢出/下溢、long 精度边界；宽松转换和严格重载分别覆盖。
- 32 输入与 16 输出同一调用达到上限；15 个混合 ref 与返回值、out/ref 交错、多返回字符串顺序和尾 nil。
- 默认参数传入 0–9 项、逐位置变异；C# 快照避免只看加权和或 defaults-ok/defaults-changed 漏报。
- UTF-8 合法范围边界、过长编码、代理区编码、超过 U+10FFFF、续字节错误/缺失、内嵌 NUL，配合 8 种前缀位置。
- UTF-16 孤立高/低代理项、重复项、反序、正常字符混合、最大合法代理对；多个返回字符串累计缓冲边界。
- 四个普通协程交替 resume/yield，调用成功及异常恢复；31/32/33/64 层重入，内部捕获异常/超限继续返回。
- 注册表扩容及释放复用；相同对象重新注册后 ResetReceiver；多 LuaEnv 交替调用，关闭一个绑定后另一个继续工作。
- Writer 部分写入后抛错、跨环境拒绝、键值覆盖及删除；保留原有协程拒绝、过期句柄、子表和回调测试。
- 固定种子随机字节、数值及 GC，失败保留可重放信息。

## 范围与后续平台验证

手机仍通过 dofile 加载 LuaFastTestMain.lua，再调用 Run；新增 C# 测试方法和生成绑定需包含在设备构建中。
Android/iOS/Win Player/各模拟器尚未运行本版本，不以 Editor 结果代替它们的 IL2CPP/AOT/ABI 验证。
多 LuaEnv 测试采用专用最小注册回调验证原生绑定隔离，不宣称覆盖业务 InstallProxyMethodsByType 的实际安装流程。
当前没有做原生 OOM/分配失败故障注入、已销毁 lua_State 指针误用、指定地址缓存冲突、GC finalizer 精确时机注入；
这些需要独立进程或原生测试设施，不能把普通压力循环当作已覆盖证明。随机失败可重放，尚未实现自动缩减输入。
跨平台验收主回归保持 Profiler Hook 关闭；Profiler 与异常跳转组合仍应单独验证。

============================================================
历史记录：UTF-8 修复验证
============================================================

# UTF-8 解码兼容性修复验证

日期：2026-11-18。用例版本：2026-11-18.2，LuaFastTestMain.lua 文件版本：v1。

## 修改

- TestLua、xLua 源工程、Client 的 LuaStringCodec.DecodeNonAscii 均加入 ENABLE_MONO && UNITY_2022_3_OR_NEWER 分支，使用 Encoding.UTF8.GetString 的指针重载。
- TestLua 和 xLua 源工程的普通 LuaDLL.lua_tostring 同步 Client 已有的平台条件。
- 三份 FastCall LuaStringCodec.cs 完全一致，SHA-256：07c2c9d61a45d981f2fe833dd7499ec5de97e1da8be92093527d3fa90623553a。
- ASCII 快速路径、返回值编码、生成绑定和原生 C 库未修改。其他平台继续遵循普通 xLua 对应分支。
- 非法 UTF-8 改为严格对照：普通 xLua 成功时 FastCall 必须成功，返回数量和内容必须相同。
- 增加短/长前缀的 C2 + NUL 用例，以及 0–255 单字节、长前缀/NUL、字符串 ref/重载遍历。

## 验证

- Client：编译通过；当前 Win Editor / Mono，Profiler pcallk Hook 未安装。
- TestLua、xLua：Unity 2022.3.52f1 独立 batchmode 编译，均成功退出（0），无 C# 编译错误。
- Client 扩展对照：5453 组，额外异常 0、少报异常 0、返回值差异 0。
- 修复前同一套对照：额外异常 466，返回值差异 50；这些是触发组合数。
- Client 完整回归：287 / 287 通过，包含 1000 轮压力测试和严格非法编码字节遍历。
- 本次未执行 Android/iOS/模拟器和其他工程的运行时全量回归；不能以 Win Editor 结果替代设备验证。

```
version=2026-11-18.2 total=287 passed=287 failed=0
C:/Users/zhangqingbin/AppData/LocalLow/kurogame/Haru\LuaFastCallTest\20261118-100838-048-4a95a345.log
```

完整回归日志路径见上方；编译及对照证据在 Client/Temp 的 lfc-TestLua-compile.log、lfc-xLua-compile.log、lfc-compatibility-audit.txt。
先前 本文件“历史记录：首次 Win Editor 验证”部分 记录的是修复前允许解码差异的旧标准，当前以本记录为准。

============================================================
历史记录：首次 Win Editor 验证
============================================================

# Win Editor 验证记录

日期：2026-11-18（Asia/Shanghai）。本记录对应当前目录 LuaFastTestMain.lua 版本 2026-11-18.1。

- Unity 2022.3.52f1，Win Editor / Mono，独立 LuaEnv；没有启动或操作战斗。
- C# 编译、XLua/Generate Code 生成及生成后的编译均通过。
- 生成器确认 37 个测试方法名进入 FAST 路径；没有测试方法被 SKIP。
- 全量精简日志运行：284 / 284 通过，压力组 1000 轮。
- 全量完整日志运行：284 / 284 通过，压力组 1000 轮。
- 完整日志包含 284 个 BEGIN、284 个 END、284 个 PASS、0 个 FAIL。
- 23352 条日志记录的分块序号均完整，文件 21828442 字节。
- 同一 LuaEnv 连续重跑 Reentry 组两次通过；无匹配筛选导致的 fatal 退出清理通过。
- 以上重复/异常退出检查中，ProxyRegistry 活跃对象数量前后均为 0，Lua 栈高度不变，LuaEnv 成功释放。

日志中阶段数量不要求完全相等：绑定提前拒绝、方法抛错、Writer 返回值推送失败时，本来就没有完整的正常返回四阶段。

## 当前平台观察

5 个非法 UTF-8 用例中，普通 Wrap 返回替换文本，FastCall 在字符串解码阶段抛出可捕获的 ArgumentException。
测试验证其错误类型及调用后的恢复，并在 Notes 记录差异；按“非法输入允许报错但不能崩溃”的约定通过，
不将其描述为两条路径完全兼容。有效 Unicode 输入/输出均按独立预期内容严格断言。

## 尚需设备验证

Android 真机、iOS 真机、Win Player、各目标模拟器未在本次执行。尤其 IL2CPP/AOT 和不同 ABI 必须用对应安装包运行。
本次未改动 FastCall/Writer 框架实现、业务 XFightScriptProxy，也未提交版本库。

## 本机证据

完整日志：`C:\Users\zhangqingbin\AppData\LocalLow\kurogame\Haru\LuaFastCallTest\20261118-090344-626-5130929e.log`

```
[LFC][record=1][chunk=1/1] [LFC][START] version=2026-11-18.1 lua=Lua 5.3 seed=20261118 platform=WindowsEditor unity=2022.3.52f1 app=1.0.0 os=Windows 10  (10.0.19045) 64bit cpu=AMD Ryzen 7 7700 8-Core Processor  pointerBits=64 backend=Mono
```

## 源文件 SHA-256

```
LuaFastTestMain.lua  556dbc3f2dc6ed648120e23de12829a97f076a6d22df5a6d625bde0a72074812
XLuaFastCallTest.cs  af7762e579d2fc486760a064623dbe86ddb146be0e810057a30e04789ac5005e
```

]====]
