---
title: Unlock Music Desktop 2.2.0 —— 把已购买的音乐带回播放器
published: 2026-12-20
description: Unlock Music Desktop 2.2.0 开源发布：仅软件显示名改为英文，保留中文界面；本地离线批量解锁 QMC、NCM 与旧版 KGM/VPR、KWM，支持标签封面保留、六种输出格式、流式校验、任务恢复和处理报告。Windows x64 / ia32 双架构，MIT 开源。
image: ./Images/unlock-music-desktop/hero.png
tags:
  - 软件
  - Unlock Music Desktop
  - 音频工具
  - Electron
  - 开源
  - MIT
  - 网易云
  - QQ音乐
category: 软件
draft: false
lang: zh_CN
---

![Unlock Music Desktop 2.2.0：本地、离线、把音乐带回你的播放器](./Images/unlock-music-desktop/hero.png)

> 有些音乐已经在设备里，却因为换了播放器、车机或旧设备而打不开。**Unlock Music Desktop** 做的事很克制：在你自己的电脑上，把合法取得的加密音频还原为通用格式；不上传、不登录，也不碰在线曲库。

2.2.0 是一次功能与工程化并重的升级。这次仅将**软件显示名与对应可执行文件名**定为英文 **Unlock Music Desktop**；主界面、错误提示、报告名和默认输出目录仍然是中文。

![version](https://img.shields.io/badge/version-2.2.0-6d5dfc)
![platform](https://img.shields.io/badge/platform-Windows%20x64%20%7C%20ia32-2ea043)
![license](https://img.shields.io/badge/license-MIT-blue)

**源码：** [Rb9-1376/unlock-music-desktop](https://github.com/Rb9-1376/unlock-music-desktop) · [GitHub Release v2.2.0](https://github.com/Rb9-1376/unlock-music-desktop/releases/tag/v2.2.0)

## 一、下载：博客 CDN 入口

博客端继续使用已有的 **公共 CDN 加速线路**（`gh-proxy.com`）分发 Release 资产；GitHub Release 保留官方源码、校验和与直连线路。公共镜像不承诺长期可用性，繁忙或失效时可切回官方源。

| 架构 | 单文件便携版（推荐） | 绿色 ZIP |
| --- | --- | --- |
| 64 位 Windows | [下载 x64 便携版（CDN）](https://gh-proxy.com/https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/UnlockMusicDesktop-2.2.0-portable-x64.exe) · 173.79 MiB | [下载 x64 绿色包（CDN）](https://gh-proxy.com/https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/UnlockMusicDesktop-2.2.0-win-x64-green.zip) · 173.74 MiB |
| 32 位 Windows | [下载 ia32 便携版（CDN）](https://gh-proxy.com/https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/UnlockMusicDesktop-2.2.0-portable-ia32.exe) · 128.68 MiB | [下载 ia32 绿色包（CDN）](https://gh-proxy.com/https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/UnlockMusicDesktop-2.2.0-win-ia32-green.zip) · 128.64 MiB |

[SHA-256 校验清单（CDN）](https://gh-proxy.com/https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/SHA256SUMS.txt) · [GitHub 官方直连](https://github.com/Rb9-1376/unlock-music-desktop/releases/tag/v2.2.0)

:::tip[第一次打开]
绿色包解压后运行 `UnlockMusicDesktop.exe`，整个文件夹一起保留。单文件首次运行会在本机解包到版本化缓存，之后直接复用。未购买商业代码签名，SmartScreen 可能提示“未知发布者”；请核对 SHA-256。
:::

## 二、能解什么，边界在哪里

![格式能力地图：QMC、NCM、旧版 KGM/VPR 与 KWM，输出六种常用格式](./Images/unlock-music-desktop/formats.png)

| 输入 | 能力 | 诚实的边界 |
| --- | --- | --- |
| **QQ 音乐 QMC** | 保留 `mflac / mgg / qmc` 等原算法与密钥派生，新增 `mgg2`、`mflac2`、`mflacm` 等别名 | 真实 MGG 实机验证；STag、需要外部密钥的 musicex 明确拒绝；不注入客户端、不劫持授权 |
| **网易云 NCM** | 内嵌密钥解密、嗅探真实 FLAC/MP3；解析歌曲名、歌手、专辑、JPEG/PNG 封面；原格式只重封装不重编码 | 真实 NCM 实机验证；坏元数据不阻断纯音频并给警告；不联网抓取元数据或图片 |
| **酷狗 KGM / VPR** | 公开的旧版 v3、密钥槽 1 离线算法 | **实验性**：仅合成密文往返测试，无真实厂商样本；KGM v5、KGG、外部 EKey 不支持 |
| **酷我 KWM** | 旧版两种文件头的密钥流解码 | **实验性**：仅合成往返测试，新版本不保证，不把失败伪装成功 |

输出支持**保持原格式**、MP3、M4A、FLAC、WAV、OGG（Vorbis）、OPUS。MP3 默认 320K；纯无损收藏选原格式或 FLAC。有损转码不可逆，提高码率不能恢复丢失细节。

## 三、2.2.0 不只是多了格式

![从添加文件到校验落盘的四步流水线](./Images/unlock-music-desktop/workflow.png)

### 1. 有界流式，不再整首跨进程搬运

旧版将整首密文送入渲染 Worker，再把整首缓冲经 IPC 传回。现在主进程按块读取、原地解密、顺序写入，默认每块仅 **1 MiB**（可配 4 KiB–8 MiB）；输出先写临时文件，确认源文件未变、输出有效后原子落盘，失败或取消自动清理半成品。

### 2. 有明细的状态，也有退路

- **明确错误码与提示**：错密钥、坏文件头、截断、缺少外部密钥、源文件处理中被修改、权限/空间不足分别报告。
- **只重试失败项**：批量任务一首出错，不必整批重来。
- **任务恢复与完整性复查**：重启恢复列表和设置；检查已完成输出的大小与 SHA-256，成品被移动或改写时不再显示“伪成功”。
- **处理报告**：可导出 JSON / CSV，记录容器、格式、码率、字节数、哈希、警告和错误；只写到你选择的位置。
- **不覆盖**：同名自动 `(1)` 编号，原音乐只读；取消后可按原参数再试。

### 3. 标签与封面跟着音乐走

源为 OGG/OPUS 转 MP3/M4A/FLAC 时读取音频流级标签并清 `endgran` 等技术字段；NCM 外部标签/封面由 FFmpeg 回写。OGG/Opus 不适合独立封面流、WAV 仅支持有限文字标签，这些目标会明确提示。

## 四、实机与自动化，两本账分开算

| 真实输入与操作 | 核验结果 | 输出 SHA-256 |
| --- | --- | --- |
| **NCM → 原格式 FLAC** | `flac` 4.000000 s；标题「贝贝」、歌手「李荣浩」、专辑「耳朵」；640×640 `mjpeg` 封面 `attached_pic=1`；完整解码退出 0 | `844f136a8ce20f0706f21e48b9b323a146cbf59cf25bf388be4b25a7c42189c9` |
| **NCM → MP3 320K**，32 位构建 | MPEG-1 Layer 3、44.1 kHz 双声道、320000 bps；三项中文标签与封面保留；完整解码退出 0 | `bb62b52e652fe9e489a90c486a09cce121b6efb582c1f0f27f35e309f235798d` |
| **MGG → MP3 320K**，32 位构建 | 137.666757 s、44.1 kHz 双声道、320000 bps；标题/歌手/专辑标签保留；完整解码退出 0 | `a0c65a5f7f4aa160288188a4bcbd519b32a00e2b89f5dd8f506e047a732e6108` |

原文件处理前后哈希不变；重复处理自动编号，NCM 两份成品哈希一致。以上是 2.2.0 运行构建的实机记录，随后仅改英文显示名并重建。**真实录音和派生成品不进开源仓库与 Release**；公开自动化测试使用自产合成音调母带、官方 QMC 向量及测试内构造的通用密文夹具。

回归结果：QMC 官方向量全过；24 项转码/标签/取消/重名测试；10 项容器、哈希、分块、源变化与任务恢复测试；7 组界面集成。KGM/KWM 只声明合成验证，不用测试数量代替真实兼容性承诺。

## 五、开源、版权与免责声明

- **作者与版权**：Rb9-1376，© 2026；源码采用 **MIT**。QMC 研究借鉴 Unlock Music（© 2019–2025 MengYX，MIT），保留上游完整许可。
- **第三方**：Electron、Chromium、Node 保留各自许可；FFmpeg x64 / ia32 是独立子进程调用的 GPLv3 程序，未修改、未链接进本项目，版本与许可随仓库和程序附带。
- **合法使用**：只处理自己拥有、购买或获权利人明确授权的文件；不借助本软件绕过付费、账户授权或 DRM，不传播解出的受版权保护录音。项目不提供在线曲库、登录或歌曲下载。软件按现状提供，完整条款见 [免责声明](https://github.com/Rb9-1376/unlock-music-desktop/blob/main/DISCLAIMER.md)。

```powershell
Get-FileHash .\UnlockMusicDesktop-2.2.0-portable-x64.exe -Algorithm SHA256
# 588CFAE4D3344C2A2E1D2CADC5E92DC353B9F39B44A269FD1CEE4AC510E922D9
```

**项目主页：** [github.com/Rb9-1376/unlock-music-desktop](https://github.com/Rb9-1376/unlock-music-desktop)  
**发布校验：** [SHA256SUMS.txt](https://github.com/Rb9-1376/unlock-music-desktop/releases/download/v2.2.0/SHA256SUMS.txt)  
**MIT / 第三方 / 免责声明：** [LICENSE](https://github.com/Rb9-1376/unlock-music-desktop/blob/main/LICENSE) · [THIRD_PARTY_NOTICES](https://github.com/Rb9-1376/unlock-music-desktop/blob/main/THIRD_PARTY_NOTICES.md) · [DISCLAIMER](https://github.com/Rb9-1376/unlock-music-desktop/blob/main/DISCLAIMER.md)
