<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="ARMOR-IOS-CONTROL banner" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  🇨🇳 <b>简体中文</b> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### ARMOR-SERVER 的 iPhone 操作员客户端：状态、布防、警报、报警主机、摄像头和助手，支持八种语言

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Language">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Tests">
  <img src="https://img.shields.io/badge/Version-0.1.9-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**诚实性检查 - 今天真正能运行的部分：** 应用的规则（服务器连接、响应解析、地址选择、手机锁、会话保险库、证书信任、警报策略、用例、MJPEG 切分）是 Swift 包 `ArmorCore`，由 731 个单元测试覆盖，可在 macOS 或 Linux 上用 `swift test` 运行；`tools/ios_lint.py` 无需 Mac 即可检查结构、八张语言表和接口契约。**尚未**证明的部分：SwiftUI 界面以及需要 iPhone 的部分（Face ID、钥匙串、证书规则、实时摄像头、通过 Firebase 的推送）尚未在 Xcode 中构建，也未在设备上运行。应用还可对模拟服务器和模拟手表端到端运行，包括断线和故障（证据：模拟器）。

---

## 📋 速览

| | |
|---|---|
| 版本 | `0.1.9` |
| 成熟度 | 雏形 |
| 角色 | ARMOR-SERVER 的 iPhone 操作客户端（家族：Clients，上级：ARMOR-SERVER） |
| 技术栈 | Swift 5.9+ / SwiftUI, iOS 16+ |
| 测试 | 731 (`swift test`) |
| 语言 | 8（每种语言 1793 条短语，由 `ios_lint.py` 检查） |
| 运行位置 | iOS 16+ 的 iPhone；测试在 macOS 或 Linux 上运行 |
| 真实硬件 | 尚未在 iPhone 或 Apple Watch 上运行；规则在 Linux 上测试，应用对模拟服务器和模拟手表运行 |
| 模拟 | 模拟服务器（`SimulatedServer`）和模拟手表（`SimulatedWatch`）让应用无需硬件即可端到端运行；场景测试驱动真实的控制器 |
| 许可证 | GPL-3.0-or-later |

**跳转到：** [概述](#-概述) · [架构](#-架构) · [安全](#-安全与防护) · [接口](#-接口) · [配置](#-配置) · [快速开始](#-快速开始) · [测试](#-测试) · [故障排除](#-故障排除) · [结构](#-仓库结构) · [相关项目](#-相关项目)

## 🚦 项目状态

每一行是本仓库的一个部分，灯号表示它今天做到了哪一步。内容依据仓库能够展示的证据（测试、构建、运行），而不是计划。

🟢 已完成并验证 · 🟡 可用，有已知限制 · 🟠 部分完成或尚未验证 · 🔴 未完成或不可用

| 领域 | 状态 | 在这里的含义 |
|---|---|---|
| 软件 | 🟡 | 应用的规则是一个 Swift 包（`ArmorCore`），SwiftUI 应用由 macOS 上的 CI 为模拟器构建；它没有在 iPhone 上运行过。 |
| 测试 | 🟡 | 731 项单元测试在 macOS 或 Linux 上通过 `swift test` 运行，`tools/ios_lint.py` 无需 Mac 即可检查结构、八种语言表和契约；没有任何测试在设备上运行。 |
| 界面 | 🟠 | SwiftUI 界面由 macOS 上的 CI 为模拟器构建，但没有在 iPhone 上运行过。 |
| 硬件 | 🟠 | 尚未在 iPhone 或 Apple Watch 上运行过；应用已对模拟服务器和模拟手表端到端运行，包括断线和故障（证据：模拟器），真实 iPhone 和手表上的测试仍待进行。 |
| 安全 | 🟠 | 手机锁定、会话保险库和对证书的信任是在 Linux 上测试的规则；Face ID、钥匙串和证书规则尚未在设备上运行过。 |
| 集成 | 🟠 | 实时摄像头和通过 Firebase 的推送尚未试过；与服务器的连接和解析已对照共享契约测试。 |
| 文档 | 🟡 | 八种语言和更新日志均为最新。 |

## 🎯 概述

* **使用服务器自身的登录：** 家里的地址（在家与外出）、用户名和密码；密码创建 HttpOnly 会话，手机从不保存它；勾选**记住我**时只保存用户名（存放在这部手机的钥匙串中，不会备份）。**viewer** 角色只能查看：所有会修改内容的按钮都会关闭。
* **两个地址：** 家中 Wi-Fi 使用内网地址，移动数据使用外出地址（动态 DNS 名称或 VPN）；其中一个没有响应时会尝试另一个，并提示哪里出了问题。
* **手机锁：** 在布防、撤防、静音警笛、解锁及其他关键操作之前要求 Face ID、Touch ID 或密码（默认仅在手机有 Face ID 或 Touch ID 时开启），如果您开启，打开应用时也会要求。管理员可以强制要求，但不能降低您的选择；没有密码的手机永远不会被拒之门外，锁定界面始终提供用密码登录。可选（默认关闭，带警告）：仅在手机解锁时才能读取已保存的会话。
* **布防与撤防**：先检查哪些部分会成为盲区或产生误报，撤防需要 PIN；待确认的**警报**及其角标；**报警主机**（外出布防或在家布防、撤防、警笛静音）和**历史记录**；带开/关的**设备**，对回路和关键设备需要确认。
* **报警详情：** 与 Android 应用相同：报警的“详情”按钮会打开一张表单，显示严重程度、来源、时间、状态以及它携带的全部事实，标签使用应用的语言（表为契约所有，由核心库读取）；表中没有的事实按原样显示。
* **摄像头**通过服务器查看（应用永远没有摄像头密码）：只有屏幕上可见的画面才会播放的网格、带方向键用于移动摄像头的全屏视图以及拍照，画面中断时以逐渐增长的等待时间重新请求。
* **按你的意愿设置通知：** 可全部静音，或无声显示；可按严重级别和类型关闭（严重警报绝不会被隐藏，除非使用“全部静音”开关）；可为每个严重级别和每种类型选择自己的声音文件，并带有播放按钮；还可设置朗读警报的声音（女声、男声、年龄、风格、语速、低严重级别通知），并带有试听按钮。一个画面中含两个镜头的摄像头会显示为两个窗口。 应用打开时也会显示通知（横幅和通知声音）；你对隐藏或静音某类通知所做的选择仍然优先。
* **助手：** 文字指令（键盘麦克风可听写），以及仅在设置中开启后（默认关闭）才可用的带专用按钮的语音指令，布防和撤防需要与您绑定的确认，并位于手机锁之后。
* **证书信任：** 首次连接时记住安装证书的密钥，或通过 Studio 的二维码配对；如果发生变化，连接会被拒绝并通知您。
* **八种语言**（英语、西班牙语、德语、法语、意大利语、日语、中文和葡萄牙（葡萄牙）语），可在*更多 > 语言*中选择或跟随手机，每个界面都有帮助。
* **通过蓝牙配置现场节点及其配对码：** “更多 > 设置节点”会找到正在广播的节点，用节点的用户登录或用设置码创建其管理员，并设置名称、Wi-Fi、地址、代理和蓝牙模式；之后再次查找该节点，并说明它是否已加入网络或未加入的原因。它显示节点的二维码（仅含名称和服务器地址，不含任何机密），并用摄像头扫描二维码。与 Android 应用保持一致；规则已测试，无线电和摄像头尚未在 iPhone 上试过。
* **节点健康状况：** “更多 > 节点健康状况”（操作员和管理员）显示每个节点的报告（运行时间、重启原因、内存、链路、最近错误）以及服务器发出的警告，需要查看的节点排在最前。
* **节点控制（管理员）：** “更多 > 节点控制”可对一个或所有节点执行重启、暂停、恢复、待机、识别、请求诊断以及开启和结束维护；风险较高的操作需要再次输入节点名称，每个节点的一行显示进行到了哪一步。任何操作都不会清除设置或凭据，也不会关闭节点。
* **应用内的节点配置器：** “更多 > 设置节点”打开节点自己的网页（通过其在家庭网络中的地址，或通过服务器从任何地方），并限制在该节点内。从网页保存文件（导出设置）尚未移植。当服务器从独立的源提供节点面板时，应用会向它申请一次性票据并在那里打开面板，服务器要求时需确认身份。
* **已连接的设备和雷达平面图：** “警报 > 连接”列出服务器见过的设备和应用；“更多 > 雷达”以 2D 绘制 Studio 设计的站点，并显示雷达跟踪的人员（Android 应用的 3D 视图尚未移植）。
* **在家状态和通知中的照片（选择之前两者都关闭）：** 一个开关让手机在越过离家提醒的圆圈时，只向服务器报告“在家”或“外出”这个词（位置绝不会离开手机；服务器需要打开其“按人员的在家状态”选项）；另一个开关为停止响应的摄像头的通知附上静态照片，向您自己的服务器索取，绝不经过推送服务。
* **隐藏通知内容（选择之前关闭）：** 即使手机已解锁，通知也只提示有新通知；打开应用后才能看到内容和图片。警报语音此时也只提示有新通知。应用关闭时收到的推送由通知服务扩展处理，需要包含应用组的签名。尚未在 iPhone 上试过。
* **从手机更新设备（管理员）：** 更多 > 更新设备 会显示服务器和助手是否允许（默认关闭：开关关闭时不提供任何操作），列出可更新的程序，用一次性计划和倒计时预览已安装版本与已发布版本，并在你输入项目名称后，连同身份验证和管理员的一次性代码执行；任务的步骤和日志实时跟踪，服务器的每一次拒绝都会用通俗的话说明。
* **服务器的布防模式（离家、在家、夜间）：** 当服务器启用了布防模式（Studio 的 配置 > 安全）时，状态页的布防按钮会打开选择器，可按模式布防、切换或撤防；未分配任何内容的模式需要确认，切换到保护范围更小的模式需要像撤防一样输入 PIN，状态页会显示当前生效的模式。从撤防状态布防时，与普通布防一样，会先执行布防前检查。模式关闭时，应用的布防和撤防与以往相同。 它与 Android 应用保持一致；代码及其测试已编写，但尚未编译，也未在 iPhone 上试用。
* **面向管理员和操作员的太阳能、电池和电网：** 更多 > 太阳能 显示汇总（太阳、用电、充电状态、电网）以及每台逆变器和电池的数值、电芯、计数器和事件日志；更多 > 电气 显示电网输入、回路以及带切换开关的直流母线；更多 > 电池维护（仅管理员）分两步提供对 Pylontech 电池的简单操作（节点检查，屏幕准确显示将要执行的内容，重新输入序列号后才会写入）。各屏幕每隔几秒重新查询，间隔保存在配置文件中。它与 Android 应用保持一致；代码及其测试已编写，但尚未编译，也未在 iPhone 上试用。每个电池模块以图标、文字和颜色显示状态，并显示全部电芯的电压和条形图；故障时柔和闪烁，开启“减弱动态效果”后保持静止。
* **天气、网络、节点查找、服务和安全：** 更多 > 天气 显示你所选地点的天气（当前、下一小时的降雨、48 小时、十天、空气、花粉、太阳和月亮），并带有实时降雨和云层雷达；只有地点的坐标会离开手机，服务器不参与。更多 > 网络 显示互联网、设备、中断和变化；太阳能和电气界面带有在网络上查找节点的面板。更多 > 服务 列出程序和现场节点，无论是否运行。更多 > 安全 管理账户的第二因素、已打开的会话以及服务器如何看待手机（管理员还可管理通往家里的 VPN 和动态地址；设备的私钥只显示一次、从不保存，除非设置允许，否则无法复制）。太阳能、电池或电气警报可从其详情打开对应界面。它与 Android 应用保持一致；代码及其测试已编写，但尚未编译，也未在 iPhone 上试用。
* **在状态页查看整个系统，以及警报窗口：** 状态页会统计所有类型的节点（雷达、太阳能、电气、报警主机、壁挂面板），而不只是实时流中的雷达节点，点按即可打开它们的健康状态；当有警报等待人工处理时，横幅会在除警报页以外的所有页面上闪动（严重警报为红色且更快，其余为琥珀色，手机设置为减少动态效果时则保持静止），显示最严重的警报以及等待的数量，并可打开警报、直接在横幅上确认，或关闭它直到出现新的警报。手机在为推送注册时还会把应用的语言告诉服务器，使通知以该语言书写。它与 Android 应用保持一致；代码及其测试已编写，但尚未在 iPhone 上试用。
* **从通知打开摄像头，以及即将到来的小组件：** 关于摄像头的通知（不再响应的摄像头，或由摄像头触发的警报）带有“打开摄像头”操作；点按后应用会切换到摄像头页面并全屏显示该摄像头。主屏幕小组件所显示的内容（已布防、已撤防或无数据）已在核心库中以八种语言准备好，其源码放在 `docs/widget`，等待有 Mac 将其构建为目标；与 Android 应用的快捷设置磁贴一样，它只显示并打开应用，从不布防或撤防。它与 Android 应用保持一致；代码及其测试已编写，但尚未在 iPhone 上试用。
* **受信任的手机，开启前默认关闭：** 当管理员在 Studio 中允许时，更多 > 用手机锁定 中的开关会让手机在安全隔区（Secure Enclave）内生成一对密钥（无法导出，且仅在手机解锁时可用），把公钥一半注册到服务器，并通过签署一次性挑战来续期会话，而不必再次询问密码和验证码。服务器不再认识的手机会忘记自己的编号，已锁定的手机稍后重试，关闭开关或退出登录会让服务器忘记该手机。它与 Android 应用保持一致；规则用假的服务器和假的密钥测试，安全隔区本身尚未在 iPhone 上试用。
* **Apple Watch 上的警报，默认关闭：** 警报语音设置中的开关会把你会看到的通知（只有标题和正文，你选择隐藏的绝不发送）发送到已配对、运行 ARMOR-WATCH 的 Apple Watch 应用的手表，手表可以轻点一下确认警报；iPhone 只对自己刚刚发送的警报处理这一确认，仅一次，并使用自己的会话。消息采用 ARMOR-WATCH 契约，与 Android 应用发送给 Wear OS 手表的相同，并已在 CI 的 Mac 上测试；Apple Watch 应用包含在这个应用内（Xcode 工程将其嵌入，CI 针对模拟器构建两者），尚未在真实手表上运行。
* **可折叠的光伏图表：** 光伏页面按 1 小时到 30 天绘制 ARMOR-SERVER 保存的整个电池组、每个电池包、每块电池及其单体和每台逆变器的历史记录，各区域的展开状态由手机记住。仅经 CI 构建和测试，尚未在 iPhone 上运行。
* **电池维护模式（管理员和操作员；尚未构建：等待 Mac）：** 更多 > 电池维护模式会在模块被暂时取下、永久取下、更换、添加或移到另一个群组或节点期间，让群组进入维护状态，避免把不再上报的群组当作故障。你打开一个会话（从列表或用相机读取的贴纸选择模块），按阶段操作，在第一步之前阅读警告，回答节点的问题，只有读取新电池的贴纸才能登记它（绝不手输，也绝不重复：已在别处的序列号会被拒绝）。移动电池是两个相连的会话，停在途中的电池会列出并在顶部提示。没有可读序列号的电池使用你自己编的、以 `SYN-` 开头的密钥。Apple Watch 会收到每个事件的通知，时间用完后屏幕每小时提醒一次（绝不是报警）。绝不会向电池发送任何内容。

## 🧩 在 A.R.M.O.R. 中的角色

ARMOR-IOS-CONTROL 是 iPhone 通往同一个 [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) 的窗口，[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) 和 [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL) 也使用它：只通过它读取和下达命令，并使用与 Android 应用相同的接口契约。

| 名称 | 方式 | 用途 |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | 应用读取和下达的一切；不与其他对象通信 |
| ARMOR-ANDROID-CONTROL | 相同合约 | `ios_lint.py` 检查应用只调用 Android 客户端也调用的路径 |
| ARMOR-STUDIO | QR | 配对安装环境证书的密钥 |

## 🏛️ 架构

<p align="center">
  <img src="images/architecture.svg" alt="ARMOR-IOS-CONTROL 的架构：谁调用它、它包含什么、它依赖什么" width="100%">
</p>

## 🔒 安全与防护

| 威胁 | 防御 |
|---|---|
| 手机上的密码 | 从不保存：*记住我*只保存用户名，存于本机钥匙串且绝不备份；会话是服务器的 HttpOnly Cookie |
| 手机落入他人之手时的关键操作 | 在布防、撤防、静音警笛、解锁等关键操作前要求 Face ID、Touch ID 或密码；管理员可以强制要求，但不能降低你的选择；没有密码的手机永远不会被拒之门外 |
| 被更改或伪造的证书 | 首次记住安装环境证书的密钥，或用 Studio 的二维码配对；若发生变化，则拒绝连接并通知你 |
| 以明文发送的密码 | 仅对私有网络或回环地址使用明文 HTTP（`NSAllowsLocalNetworking`）；其他情况需要 https，否则应用拒绝发送密码 |
| 手机上的摄像头密码 | 摄像头经服务器转发：应用没有摄像头密码，也没有 RTSP 地址 |
| 查看者修改了内容 | *查看者*角色只能查看：所有会修改内容的按钮都被禁用；服务器会再次检查 |
| 助手误操作布防或撤防 | 文字命令（键盘麦克风负责听写），或仅在开启后（默认关闭）才可用的语音命令；布防和撤防需要与你绑定的确认，并位于手机锁之后 |

权限文字（Face ID、本地网络、蓝牙、相机、麦克风和位置（含“始终”））有全部八种语言。位置仅用于离家提醒，不会离开手机；只有开启共享在家状态时，才会发送“在家”或“外出”。这里的一切都没有在 iPhone 上运行过：Face ID、钥匙串和证书规则都没有在真机上测试。请阅读 [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) 和 [SECURITY.md](SECURITY.md)。

## 🔌 接口

它是客户端：调用 ARMOR-SERVER 的 86 条路径（`tools/ios_lint.py` 会统计并检查 Android 客户端也调用它们），并用自己的解析器切分摄像头的 MJPEG 流（`MjpegParser.swift`）。

| 部分 | 作用 |
|---|---|
| 两个地址 | 在家庭 Wi-Fi 下使用私有地址，在移动数据下使用外出地址（动态 DNS 名称或 VPN）；一个无响应就尝试另一个，并说明失败原因（`Reach.swift`、`Connector.swift`） |
| 摄像头 | 只有屏幕上可见的画面才会运行的网格、带方向盘和快照的全屏视图，以及中断后以递增等待时间重新请求的视频流 |
| 推送 | 报警只能通过推送（`Push.swift`、Firebase）到达已关闭的应用，且仅当服务器开启推送且安装环境提供自己的 `GoogleService-Info.plist` 时才可行；未经试验 |

## ⚙️ 配置

| 名称 | 值 | 作用 |
|---|---|---|
| iOS | 16.0+ | 最低版本，在 `project.yml` 中设置 |
| Xcode / Swift | 15+ / 5.9+ | 用于构建应用／运行测试 |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.9, 13 | 应用版本，来自 `project.yml` |
| `GoogleService-Info.plist` | 用于推送 | 安装环境自己的文件，绝不保存在仓库中 |
| `pins_strict_chain` | on | 还要求服务器证书链指向配对时保存的那张证书（逐级签名）；保存之前完成的配对仍然有效，并给出提示。可通过证书配对面板中的开关关闭 |
| `scheme_memory` | 开启 | 不向已通过 https 应答过的主机发送任何未加密的 http 内容；在设置中更改地址或清除已保存的证书时忘记 |

应用内：两个地址、*记住我*、手机锁和语言（八种语言或跟随手机）位于*更多 > 语言*。

## 🚀 快速开始

**要求:** 构建应用需要装有 Xcode 15+ 和 iOS 16+ 的 Mac；测试需要 Swift 5.9+（macOS 或 Linux）；检查需要 Python 3.11。

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

Xcode 工程由 `project.yml` 通过 XcodeGen 生成。请选择签名团队、添加应用图标，并为推送添加安装专用的 `GoogleService-Info.plist`（绝不保存在仓库中）。参见[客户端边界](docs/CLIENT_BOUNDARY.md)。

**没有 Apple Developer 账号的 iPhone：** 手动工作流 *iOS unsigned build*（Actions > Run workflow）会为模拟器构建应用，并打包一个未签名的 IPA；两者都作为构件保留，其 SHA-256 显示在运行摘要中。下载 IPA，核对校验和，再用你自己的 Apple ID 在 AltStore 或 Sideloadly 中自行签名（My Apps > + > 该 IPA）：签名有效期 7 天，可在同一工具中续期，以这种方式签名的版本不支持推送通知。以上内容尚未在真实 iPhone 上运行过。

## 🧪 测试

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| 测试文件 | 测试数 | 覆盖内容 |
|---|---|---|
| `ControllerTests.swift` | 15 | 控制器的用例 |
| `ClientTests.swift` | 15 | 与服务器的连接及解析 |
| `LockTests.swift` | 12 | 手机锁 |
| `ModelsTests.swift` | 12 | 从服务器读取的模型 |
| `ReachTests.swift` | 11 | 两个地址之间的选择 |
| `SecurityTests.swift` | 8 | 会话保险库和对证书的信任 |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | 地址解析、MJPEG 切分和翻译器 |
| `ResponseLimitTests.swift` | 2 | 应用从服务器接收的最长应答 |
| `SimulationScenarioTests.swift` | 18 | 应用对模拟服务器和模拟手表的端到端运行：登录、布防、警报、在手表上确认的警报、断线和拒绝 |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | 通知的摄像头操作、受信任的手机（用假服务器和假密钥测试其规则）以及警报窗口 |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | 再次验证身份的表单，以及作为图片绘制并读回的配对二维码（二维码的 5 个需要 Mac） |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | 节点的蓝牙通道（帧、请求、设置码、设置、SHA-256）和节点健康状况 |
| `SessionAndScreensTests.swift` | 14 | 屏幕不显示未读取的内容：状态和权限逐项读取、仍在持续的迟到警报、两个地址间切换、手表队列、推送按钮 |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | 节点控制、连接、节点页面的地址和雷达平面图 |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | 报警策略和报警代码 |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | 太阳能、电池、电网和客户端调用 |

这 731 个测试使用真实服务器的数据。`tools/ios_lint.py` 无需 Mac 即可通过：133 个 Swift 文件、8 种语言的 1793 条短语、86 条服务器路径。没有任何测试在真机上运行。

## 🏗️ 构建与发布

Xcode 项目由 XcodeGen 根据 `project.yml` 生成：选择签名团队，把应用图标加入 `App/Resources/Assets.xcassets/AppIcon.appiconset`，推送还需加入安装环境的 `GoogleService-Info.plist`。从未在 Xcode 中构建过。

## 🩺 故障排除

| 现象 | 原因 | 处理 |
|---|---|---|
| 连接被拒绝并通知你 | 安装环境证书的密钥发生了变化 | 若是有意更改，请用 Studio 的二维码重新配对 |
| 两个地址都无响应 | 地址错误、没有网络，或对家庭之外使用 http（会被拒绝：密码不会以明文发送） | 检查两个地址；在外时使用 https |
| `wrong_pin`、`pin_locked`、`pin_not_set` | 服务器拒绝撤防 PIN；应用会用你的语言显示该代码 | 重新输入 PIN 或等待锁定结束；在 Studio 中设置 |

## 📂 仓库结构

<p align="center">
  <img src="images/repository-structure.svg" alt="ARMOR-IOS-CONTROL 的仓库结构" width="100%">
</p>

<details>
<summary>目录树的文本版本</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   应用的规则：一个 Swift 包
├── App/                                 SwiftUI 界面和需要 iPhone 的部分
├── Tests/                               731 个测试和真实服务器的数据
├── docs/                                本仓库的指南
├── tools/                               共享的 CI 检查和项目工具
├── .github/                             CI 工作流以及 Issue 和 Pull Request 模板
├── images/                              横幅、图标和本 README 的两幅图
├── NoticeService/                       按设置隐藏推送内容的服务
├── Radar/                               天气界面的雷达页面
├── armor.project.json                   清单：版本、角色、成熟度、构建命令
├── CHANGELOG.md                         每个版本的变化
├── SECURITY.md SUPPORT.md LICENSE       安全策略、支持和许可证
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   如何贡献与行为准则
├── Package.swift                        Swift 包：ArmorCore 及其测试
├── project.yml                          XcodeGen：由此生成 Xcode 项目
└── .gitattributes .gitignore            Git 设置
```

</details>

## 🗺️ 路线图与已知限制

**目前已知的限制**

* 尚未在 iPhone 上运行过：SwiftUI 界面没有在 Xcode 中构建；Face ID、钥匙串、证书规则、实时摄像头、通知声音、朗读声音和 Firebase 推送均未测试。
* 只有规则（`ArmorCore`）经过测试，而且仅在 Linux 上。
* 应用不会在后台监视：iOS 不允许已关闭的应用查询服务器。

**下一步**

* 在 Xcode 中构建界面，并在 iPhone 上对 CM5 测试台运行应用。
* 试验 Face ID、钥匙串、证书规则、实时摄像头和推送。

## 🌍 语言

README 和文本提供英语、西班牙语、法语、意大利语、德语、汉语、日语和欧洲葡萄牙语版本。

## 🔗 相关项目

**A.R.M.O.R.**（Autonomous Radar & Multimodal Observation Range）是一个由相互独立的仓库组成的周界安全系统。每个仓库都有自己的版本、自己的测试和自己的 README；这是整个系列：

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - 消息契约、验证器、一致性向量和生成的类型
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - 面向 ESP32-S3 的现场节点固件，配三个雷达和自带的网页面板
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - 太阳能逆变器和电池的协议，以及网关节点的消息
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - 电气节点：电表、电网读数的消息和切换规则
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - 报警节点与面板：防区、布防、延时、警笛和 PIN，可配合服务器也可独立使用
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - 触摸面板：壁挂屏幕上的系统状态、布防与确认，以及语音助手的所在
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - 太阳能触摸屏：按 ARMOR-SERVER 掌握的情况显示电池和逆变器（可在真实电路板上运行）
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - 本地网络：其设备、互联网以及变化
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - 中央协调器：遥测、报警、设备、太阳能读数和摄像头
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - 网页控制台：摄像头、雷达、报警、太阳能以及 2D/3D 场地设计器
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - 带实时 2D/3D 雷达的 Android 操作员客户端
* **ARMOR-IOS-CONTROL**（本仓库） - iPhone 操作员客户端
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - 极简手表客户端：警报通知与警报确认
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - 视觉推理策略，会解释其决策且从不驱动设备
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - 面向 Jetson Orin NX 的摄像头区域、遮罩和检测规则
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - 离线语音意图，附带无法伪造的确认
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - 外壳、电子器件和台架验收矩阵
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - 部署、CM5 测试台、备份和 TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - 带可重复故障的离线遥测模拟器
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - 检测、安装和更新生态系统自身的仓库
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - 架构、安全基线和能力矩阵

## 📚 文档

* [客户端边界](docs/CLIENT_BOUNDARY.md)：客户端做什么、绝不做什么，以及如何构建
* [能力矩阵：哪些已被证明，哪些没有](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [项目目录：版本以及各仓库之间如何相互依赖](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [本仓库的更新日志](CHANGELOG.md)

## 🤝 参与贡献与社区

* 提交 Pull Request 之前请运行 `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py`：必须通过。参见 [CONTRIBUTING.md](CONTRIBUTING.md) 和[行为准则](CODE_OF_CONDUCT.md)。
* README 提供八种语言，由 ARMOR-DOCS 中的源文件生成：文本的修改在那里进行。
* 组件之间消息的变更从 ARMOR-COMMON 开始。
* 不要把仅仅构建过的东西描述为已在板子上运行。
* 请私下报告漏洞：[SECURITY.md](SECURITY.md)。问题、想法和报告：electrohobby3d@gmail.com（[SUPPORT.md](SUPPORT.md)）。

## 👤 作者

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 许可证

GPL-3.0-or-later - 见 [LICENSE](LICENSE)。
