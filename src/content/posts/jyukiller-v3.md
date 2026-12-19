---
title: JiYuKiller 机房工具箱 v3.7.1 正式版 —— 真机密码、S 模式双端、离线运行库
published: 2026-12-06
description: JiYuKiller v3.7.1 正式版发布：机房管理助手 10.2 密码读取、修改与重置真机验收；S 模式即时版同版本修正 DMOC 消息与远程运行；新增无需安装 .NET 的 full-x64 / full-x86 自包含离线版，并提供约 21 MB 轻量包与校验下载。
image: ./Images/JiYuKiller-icon.png
tags:
  - 软件
  - 机房
  - 极域
  - 逆向
  - 网络安全
  - CSharp
  - 开源
  - PowerShell
  - 还原卡
  - S模式
category: 软件
draft: false
lang: zh_CN
---

> 这次不是换一个版本号，而是把「能不能真的用」逐项搬上真机。
> **v3.7.1 正式版：主程序与 S 模式即时版完全同版本；不再把写回注册表当成成功，也不再拿自检绿字代替双端反应。**

![version](https://img.shields.io/badge/version-3.7.1-4f8cff)
![platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64%20%7C%20x86-2ea043)
![runtime](https://img.shields.io/badge/.NET-10%20Desktop%20Runtime%20or%20self--contained-512bd4)
![license](https://img.shields.io/badge/license-非商业-blue)

**直接下载：** [下载中心](https://www.691376.xyz/download/) · [GitHub v3.7.1 Release](https://github.com/Rb9-1376/JiYuKiller/releases/tag/v3.7.1) · [源码](https://github.com/Rb9-1376/JiYuKiller)

本软件只用于**已获授权**的机房运维、自有设备自检与网络安全教学实验。下面记的是受控实验环境中的实际结果，不是对所有学校、所有版本或所有安全策略的保证。

![学生端收到真实教师端发来的原生消息气泡](./Images/jyukiller-v371/smsg-toast.png)

*图：v3.7.1 S 模式从真实教师端向真实学生端发送消息，学生桌面右下角收到原厂原生 Toast。气泡只显示数秒，图中是实拍系统通知。*

## 一、这次更新了什么

v3.7.1 是 v3.7 系列的封版修订，同时补齐了从 v3.3 以来一直没有同步到博客的功能与文档。最重要的五项如下。

### 1. 机房管理助手 10.2：从「改了 n 却退不出去」到真机验收

旧读取器把 `HKCU\Software\n` 当权威，但它最多只是候选缓存。真机上同一台学生机验证出：

- 原厂助手 10.2 的退出校验实际保存在 **`HKLM\SOFTWARE` 的 64 位注册表视图、根键下的 REG_SZ 值 `zz`**。
- 令 `C = Base64(DES-CBC/PKCS7(口令, key=zm2025jf, iv=m2025jfg))`，则 `zz = lowercase(MD5(ASCII(C)))[10..29]`，是 **20 位截短 MD5 摘要**。
- `n` 若是规范 DES 密文，可解出候选口令；只有把候选重新加密、计算摘要并与 `zz` 严格相等，才是当前有效密码。原厂 `set.exe` 实测改密时更新了 `zz`，却可能留下旧的 `n`。
- 所以新版读取先解候选，再用 `zz` 验证；`n` 陈旧时明确提示「未确认」，不把旧候选冒充当前密码。内置弱口令表和自选 UTF-8 行字典只报告真正匹配 `zz` 的候选；未命中就如实说未知，不声称能逆出任意强密码。
- 修改与重置会同时维护 `HKLM(64)\SOFTWARE\zz` 与 `HKCU\Software\n`，回读并尝试回滚；真正生效仍须重新打开原厂助手，在退出框中验证。

![字典命中后主程序显示已校验的当前真实密码](./Images/jyukiller-v371/dictionary-crack.png)

*官方设置程序把实验口令改成一个字典内候选后，v3.7 界面从权威 `zz` 真正核验出来，而不是固定输出。*

![主程序写入自定义口令 Seal370! 并回读 zz 与 n](./Images/jyukiller-v371/set-custom.png)

![真实机房管理助手接受新自定义密码并显示退出成功](./Images/jyukiller-v371/custom-accepted.png)

*用新版写入自定义口令 `Seal370!`，随后打开全新原厂 `about.exe` 进程，在退出框输入新口令；原厂模态窗口显示「退出程序成功！启动小助手必须要重启电脑」，状态变为关闭。*

![重置为114514后真实机房管理助手同样接受并退出成功](./Images/jyukiller-v371/reset-accepted.png)

*点「重置为 114514」后重复真机流程：6 个掩码字符、原厂成功模态、状态关闭。验收时记录到 `zz=5944217e9577a0857d4a`；成功后节点按原厂提示重启，随后助手服务恢复在线。后来巡检发现环境又有动作把它改写为新的 `zz`，这不是本工具持续运行回写，也提醒管理员：重启后应重新核验，不能假设口令永久固定。*

测试期间原始有效口令 `admin123` 也通过原厂退出框实际验收。那次验收是在已知候选后用字典核验 `zz` 得到的，不是从 20 位摘要直接反算；对不在字典中的强随机口令，读取能力只能做到验证候选和利用可逆的 `n` 缓存。旧 7.x–9.98 的其他摘要算法不属于这条 10.2 流程。以上是受控环境口令，请勿在实际机房沿用。

主程序本版回归 **202 项通过 / 0 失败**。还修正了一个观测错误：v3.7.0 在助手已经退出时仍可能显示「运行中」；v3.7.1 的状态栏只把真实 `about.exe` 当助手，不再把极域或旧测试进程混进去。

### 2. S 模式即时版：同为 3.7.1，修正真实学生端根本不响应的 DMOC 封装

S 模式是把 PowerShell 脚本作为“不落地 exe”的即时工具；它不依赖 `.NET 10`。但旧版自检存在一个非常典型的陷阱：**期望值和错误实现一起算错，测试当然全绿**。

旧脚本将已经含 28 字节头的 bodyLen 再次减 28，导致 582/954/906 字节的关机、消息、远程运行包全短 28 字节；远程运行的命令、参数、窗口模式和哨兵字段也没有按结构放到位。在恢复真实教师登录、真实学生客户端在线后，旧包发送没有产生预期的消息反应。

v3.7.1 将总长改为 `28 + bodyLen`，按协议布局命令、参数和哨兵，并把自检改成真实封包总长与字段断言，封版 **133 通过 / 0 失败**。实际在教师端 `192.168.110.140` 向学生端 `192.168.110.141` 发送：

| 动作 | 真实观察 |
| --- | --- |
| 发消息（954 字节） | 学生桌面弹出原厂标题为“学生机房管理助手v6.0 2016 豪华版”的原生通知，正文为测试字符串；数秒后自动消失，截图见页首 |
| 远程运行（906 字节） | 学生端落盘 `S371_OK`（9 字节），教师端报告成功 |
| S 模式重置口令 | 学生端 `reset` 后回读候选 `114514` 经权威 `zz=5944217e9577a0857d4a` 验证；新开原厂 about 的退出框实际输入并退出，节点随即离线 |

![教师端真实在线会话](./Images/jyukiller-v371/teacher-connected.png)

*为了验证消息不是脚本单方面“发送成功”，恢复了真实教师端登录与学生机连接。上图为教师端实际检测到学生会话的屏幕。*

**边界写清楚：**黑屏/恢复包在受控学生机没有观察到预期反应，且不能排除守护进程干扰，所以封版 S GUI **不提供黑屏/恢复按钮**，只保留实验库函数；不把未确认能力当卖点。S 脚本 GUI 做了构建和真机启动，退出密码由真实原厂助手验证；没有声称逐个点完所有按钮或完成全部故障注入。S 模式也不能绕过 Windows S 模式/WDAC/ConstrainedLanguage 的安全限制，具体可用功能仍受内核和策略约束。

### 3. 支持没有 .NET 的低配离线机房：新增 full-x64 / full-x86

.NET 是托管程序的**运行库，不是硬件驱动**。Windows 10 自带 .NET Framework 4.x，不等于本程序需要的现代 **.NET 10**。以前只有约 2 MB 的引导器，到了没装运行库的离线机房就可能启动失败。

现在发布六个包，按需选一个即可：

| 发布包 | 大小 | 是否需要另装 .NET | 适合谁 |
| --- | ---: | --- | --- |
| `JiYuKiller-3.7.1-full-x64.exe` | 145.1 MiB | **不需要，运行时随包自包含** | 64 位 Windows，无 .NET、离线或不想折腾运行库的机房，首选 |
| `JiYuKiller-3.7.1-full-x86.exe` | 136.7 MiB | 不需要，内含 x86 运行时 | 32 位 Windows 或必须用 x86 进程的环境 |
| `JiYuKiller-3.7.1-setup-x64.exe` | 20.9 MiB | 需要 x64 .NET 10 Desktop Runtime | 已装运行库、需要安装向导的 64 位电脑 |
| `JiYuKiller-3.7.1-setup-x86.exe` | 20.9 MiB | 需要 x86 .NET 10 Desktop Runtime | 同上，32 位 |
| `JiYuKiller-3.7.1-portable-x64.exe` | 20.9 MiB | 需要 x64 .NET 10 Desktop Runtime | 已装运行库，解压即用 |
| `JiYuKiller-3.7.1-portable-x86.exe` | 20.9 MiB | 需要 x86 .NET 10 Desktop Runtime | 同上，32 位 |

自包含不是“更快版”：它把完整运行时带在包里，首次启动要在本地解包，占用更多磁盘和内存，后续启动较快。旧机如果磁盘紧张，可以联网时从微软官方 [.NET 10 下载页](https://dotnet.microsoft.com/download/dotnet/10.0) 下载对应架构的 **Desktop Runtime**（Windows x64 或 x86），注意不是 SDK、不是 ASP.NET Core Runtime，也不只是旧版 .NET Framework。full 版业务进程使用的是随包运行时，不查找系统 `dotnet`；其单文件引导层仍由同版 Boot 引导。S 模式纯 PowerShell，不需要另装 .NET 10。

自包含 x64/x86 都已完成打包与产物审计；完整桌面真机回归在 x64 Windows 10 上完成，没有声称逐个型号覆盖所有低配机。包没有商业代码签名，请按 SHA-256 校验，不要从不明转载站下载。

### 4. 主 ZIP 与独立 S 模式 ZIP 同版本交付

- [主程序完整包 `JiYuKiller-3.7.1-win-x64.zip`](https://github.com/Rb9-1376/JiYuKiller/releases/download/v3.7.1/JiYuKiller-3.7.1-win-x64.zip)（80.9 MiB）：运行文件、完整图文手册、更新说明、真机报告、证据图、LICENSE，以及 `S模式/` 目录。
- [独立 S 模式包 `JiYuKiller-S-Mode-3.7.1.zip`](https://github.com/Rb9-1376/JiYuKiller/releases/download/v3.7.1/JiYuKiller-S-Mode-3.7.1.zip)（49,968 字节）：GUI/命令脚本、133 项自检、退出 S 模式辅助脚本与文档。**版本与主程序同为 3.7.1**，不是旧博客里的 `v3.3.0 SMode-Live`。
- [校验清单 SHA256SUMS.txt](https://github.com/Rb9-1376/JiYuKiller/releases/download/v3.7.1/SHA256SUMS.txt) · [详细发布说明](https://github.com/Rb9-1376/JiYuKiller/releases/download/v3.7.1/RELEASE-NOTES-v3.7.1.md) · 图文真机报告与截图随主程序完整包提供。

下载中心已改成直接指向 **v3.7.1 GitHub Release**，不再把旧 3.3.0 的站内文件冒充新版。公共加速线路只是可选代理，不保证随时可用；每个文件卡会跟随所选线路。

### 5. 从 v3.3 到 v3.7.1，这台工具箱已经不只“解控”

博客旧文停留在 v3.3 测试版。之后几个版本的改动累计起来，才是这次称为“大更新”的原因：

- **v3.4 系列：真实 UMSP 屏幕流。** 接入教师端真实 H.264 Annex-B 流并通过 Media Foundation 解码；修复便携引导器版本常量漏升导致“新包实际启动旧版”的问题；跨机器看屏与本机自看分开处理，本机改用桌面采集，不再误把本机发流给自己当成功。
- **v3.5 系列：教师机远控上线。** 学生端控制面、教师交互会话代理、屏幕监视/命令回传/置顶广播与关闭，并修复重启投放竞态和“接口成功但窗口不可见”。修复局域网扫描卡“进行中”，现在有界并发扫描并回读 MAC、正确复位按钮。
- **v3.6 系列：只从学生端反控与原生消息。** 假教师广播/命令走真实可生效的报文构造；区分 `jya` 自绘置顶卡片与原厂短时 Toast，帮助新增学生视角案例。目标机身份校验、跨 VLAN、不同教师端版本及长时稳定性仍有范围限制。
- **v3.7.0：密码模型大修。** 推翻“只改 n 就行”与“摘要当密文”的错误做法，找到权威 `zz` 与可逆候选 `n` 的分工，实现校验、修改、重置和真实退出验收。
- **v3.7.1：S 模式与主程序对齐。** 修正 S 模式真实双端封装，同步密码验收口径；只保留已验证 GUI 能力，补齐 .NET 自包含包、状态栏误报修正和最终文档证据。

远程监控、教师代理等能力涉及真实第三方软件与跨设备控制，历史报告给过各版本验证条件与限制；它们不是本页六个安装包的通用兼容性承诺，也不应跨越授权边界使用。

## 二、安装、升级与校验

1. 先退出正在运行的旧 JiYuKiller（包括托盘），保留旧目录备份。不要同时运行轻量版与 full 自包含版。
2. 没有 .NET 的 64 位机房：下 `full-x64.exe`，启动确认免责声明后使用。它有首次解包成本，不会额外要求联网安装运行库。
3. 已有 .NET 10 Desktop Runtime x64：可选约 21 MB 的 `setup-x64.exe` 或 `portable-x64.exe`。32 位环境对应选 x86，不要混装架构。
4. 批量安装可先在一台机器落地，再把运行目录或安装包复制到内网共享；不再依赖公网一台台下载。

```powershell
# 把文件名换成你实际下载的包
Get-FileHash .\JiYuKiller-3.7.1-full-x64.exe -Algorithm SHA256
Get-Content .\SHA256SUMS.txt

# 轻量包实现 silent 入口；full 是否适用于你的批量流程，请先在一台机器验证
.\JiYuKiller-3.7.1-setup-x64.exe --silent
```

### 六个二进制的 SHA-256

```text
d13ff5f6a32d3926c113df76b20082fbcca65226c28603f7cb1225fac0fc2412  JiYuKiller-3.7.1-portable-x64.exe
a21ebceaf6300c5d02a8e269fd2ed172ff5ce69554c56f262d7adb6857c4cc9a  JiYuKiller-3.7.1-portable-x86.exe
f03d9a139a652e546e0df0251e1e1d70cd600809894ef6679385e0aabc4fe62e  JiYuKiller-3.7.1-setup-x64.exe
89f83b08c5f892fdd9d4172eb5abc22034fd914ea07807e3f325a3aea06baf89  JiYuKiller-3.7.1-setup-x86.exe
cdb1ed1aa187eef918cae2e3d0f67c6898ab0ad545c341cd5b98edcb9b8ae767  JiYuKiller-3.7.1-full-x64.exe
8a845b12ac828713a6e8074ed2087a69fdd296c80b971dc0c9b910a4eb8e36c9  JiYuKiller-3.7.1-full-x86.exe
```

归档校验：

- `JiYuKiller-3.7.1-win-x64.zip`：`fec05974198ab240446a48d14eefa56b96261210d2636a94784da86435f21d11`
- `JiYuKiller-S-Mode-3.7.1.zip`：`1ed85f2a7d7b691c847ab7a3e6ad0c7c56ad6d62598bdf491e4335306f730e19`

发布资产由 GitHub 返回的实际大小与 `sha256:` digest 逐项核对，与本地封版一致。校验只能证明下载文件一致，不等于代码经过商业签名；首次启动仍请确认来源与授权环境。

## 三、这次没有吹的牛

- 主程序真实退出验收覆盖本次安装的机房管理助手 v10.2；其他版本不套用同一布局或算法结论。
- 字典/已知候选核验不是“任意摘要秒破”；强口令不可逆，不能从摘要恢复出未尝试的口令。
- S 模式消息与远程执行是真实学生端取证；黑屏/恢复未确认，因此不提供 GUI 按钮。S GUI 未逐按钮全量真机验收，不能把脚本自检 133 项等同每个功能都人工点过。
- 安全软件、Windows S 模式、WDAC、ConstrainedLanguage、补丁和不同版本可能限制一部分功能；失败时看日志与状态，不把“写入了什么”当作“目标已接受”。
- `full` 的离线运行时解决了“没装 .NET”，不保证旧 CPU 上速度更快；本版没有做所有低配型号、所有网络的统一性能承诺。

**下载与安装：** [下载中心](https://www.691376.xyz/download/) · [v3.7.1 GitHub Release](https://github.com/Rb9-1376/JiYuKiller/releases/tag/v3.7.1) · [源码](https://github.com/Rb9-1376/JiYuKiller) · [完整使用手册](https://github.com/Rb9-1376/JiYuKiller/blob/main/docs/使用手册-图文版.md)

© 2026 Rb9-1376。仅供已授权的机房运维、自有设备自检与网络安全教学实验；转载或二次开发请保留署名与许可声明。
