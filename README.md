# 行止（iOS / Web）与小习惯（Android）

行止是本地优先的习惯管理应用。「今日」同时展示养成与克制。前者累积次数，后者消耗额度。Android 和 iOS 把数据保存在设备上的 SQLite 中。Web 版保存在当前浏览器，可用 JSON 备份在设备间转移习惯。

## 主要能力

- 支持每日、每周、每月、一次性及指定计划日，保留旧版目标与律己的数据。
- 今日进度、可查询的七日节律、完成与休息分组、快速记录。
- 先做 5 分钟、25 分钟番茄钟与 5 分钟休息、自定义时长、暂停、继续和加时。
- 专注可关联一项养成习惯，每轮结束或当日累计达标后自动打卡。详情里可以撤销，已结算的计时不会重放。
- 倒数日支持多项、置顶及当天 09:00 提醒。统计可看专注时长、轮数和趋势。
- 8 个常用习惯模板，选择后可修改，保存后才创建。
- 历史记录、备注、补记、撤销、归档与排序。
- 7/30/90/365 天及自定义范围统计、趋势、热力图、逐日流水和连续达成。
- 本周复盘只比较两周都有安排且已经结束的同一批计划日。
- 多时间本地提醒、额度临界预警、通知权限状态。
- JSON 备份与恢复、CSV 导出、浅色/深色/系统主题。
- 键盘焦点、Enter/Space 操作、读屏语义、系统减少动态效果适配。

## Web 预览

直接在浏览器打开 [离线页面](assets/glisse/index.html)，或在项目根目录启动本地预览。

```sh
npm --prefix web-ui ci
npm --prefix web-ui run preview
```

打开终端输出的地址，默认使用 `http://127.0.0.1:4173/`。网页首次使用时包含示例习惯，手机应用直接读取设备上的记录。网页提醒需要页面在前台。手机启用通知后由系统提醒，后台或关机期间到期的计时在返回或重启应用时结算，按原定结束时刻归属日期。

iOS 和浏览器共用 React 界面。导航、菜单、表单、进度条与弹窗来自 [Glisse](https://glisse.kelvinzhang.com/docs/components/menu)。iOS 用 Flutter WebView 加载随包分发的 HTML。Web 的统计、模板与备份校验复用 Dart 领域代码。

编辑 `web-ui/src` 后运行 `npm --prefix web-ui run build`，即可更新浏览器和 iOS 共用的 HTML。修改 Dart 领域规则后，先运行 `flutter pub get` 和 `npm --prefix web-ui run build:domain` 生成浏览器版规则，再构建界面。使用 `npm --prefix web-ui test` 运行浏览器存储与原生消息桥的回归测试。

## Android 小习惯

`lib/main.dart` 在 Android 上启动 `lib/android/panda_app.dart`。四个主页面、习惯编辑器、弹窗和底部导航由 Flutter Widget 绘制。底栏支持点击和拖动。四个导航图标在 `assets/android/nav/`，与可选习惯图标分开。选中项下方的短线和右侧加号跟随主题色，开启减少动效后直接切换。熊猫插画只在 Android 上打包，构建 Android 无需 Node.js。

新安装默认浅色纯白。在「我的 → 外观」选择纯白、晴空、晨曦、樱粉或杏橙，页面背景、按钮和选中状态同步变化。主题色与跟随系统、浅色、深色三种明暗设置独立。纯白的深色版本叫墨灰。只有晨曦使用日出背景和毛玻璃面板，开启高对比度时隐藏背景图并使用实色面板。

Android 正文与标题使用 Panda Round，分别为常规和中等字重。两份字体由 [霞鹜 975 圆体 SC](https://github.com/lxgw/975Yuan/tree/37b753f) 26.207 的 400W 和 500W 经 fontTools 裁剪并更名，保留 GB 2312 汉字、应用用字、拉丁字母及常用标点。缺字交给系统回退。字体与 [OFL 许可](assets/android/fonts/OFL.txt) 只随 Android 打包。

四个主页面右下角的「＋」打开快捷新建，可添加养成习惯、克制习惯、倒数日，也可选用习惯模板。菜单里的 5 分钟专注与 25 分钟番茄钟会直接启动独立计时。已有计时或暂停时，菜单提供「查看计时」。需要完成后自动打卡时，在专注页关联习惯再开始。

新建或编辑习惯、倒数日时，点名称左侧的图标可以搜索或按分类挑选 98 个立体图标。选择后即使改名也会保留图标。选「自动匹配」可以恢复按名称匹配。图标和日出背景保存在 `assets/android/`，仅随 Android 包分发。图标的稳定 ID、名称、分类和自动匹配规则见 `lib/domain/icon_catalog.dart`。

首页周历、月历、统计、补记和倒数日共用 `lib/android/lunar_dates.dart`。农历、节日和节气由 `lunar` 在本机计算，支持公历 1900 至 2100 年。日期格优先显示节名，再显示节气或农历日期。选中日期后可查看同日多个节日及假期名称。「休」和「班」使用库内已公布的中国大陆放假调休安排，当前数据截至 2027 年。新年度安排发布后，更新依赖并复测 `test/lunar_dates_test.dart`。首页可浏览未来日期，打卡仍受习惯开始日和今天的限制。

两个手机客户端共用 AppState、SQLite 数据结构、专注结算和备份格式。数据保存在各自设备上。通过「我的」导出 JSON 后可在另一台设备上恢复，恢复会追加数据。Android 使用系统文件选择器，提醒权限可在「我的」中开启。

Android 沿用应用 ID `com.winjay.xingzhi`，安装包面向 ARM64 手机。1.0.4（构建 5）起，Android 9 及以上通过 APK 签名方案 v3 轮换到专用正式证书，Android 7 至 8.1 继续使用原证书的 v2 签名。

### 版本更新

小习惯 Android 1.0.3（构建 4）起，打开「我的」会静默检查更新。有新版时，「检查更新」右侧显示绿色图标。自动检查不会弹窗，同一次使用期间两次自动检查至少间隔 15 分钟。随时可以点「检查更新」手动刷新，查看更新说明。从公开版 1.0.6 起，点「立即更新」后由应用下载、核验并启动系统安装。首次可能需要允许安装此来源的应用，返回后会继续安装。当前版本号在「关于小习惯」中查看。

手机优先查询 [GitHub 正式版](https://github.com/winjayzwj/Xingzhi/releases)。没有比本机更新的合格安装包、网络故障或请求被限流时，再查询 Cloudflare 版本中心。构建号在手机本地比较，检查不上传习惯、打卡或备份。1.0.2 仍优先查 Cloudflare，需要手动点「检查更新」。没有更新入口或无法连接旧入口的用户可手动覆盖安装一次兼容签名的新版。

[版本中心](https://releases.winjayzwj.workers.dev/) 独立部署在 Cloudflare。可为每个应用配置 GitHub 仓库、导入 Release 并单独发布或撤回。推送代码不会自动发布 APK。详见[版本中心部署与发版手册](updates/DEPLOYMENT.md)，包含添加应用、配置仓库、上传安装包、客户端接入及 Cloudflare 部署步骤。

## 开发与验证

使用自带 Dart 3.13.2 或更新版本的 Flutter stable。Android 构建另需 JDK、Android SDK 和已接受的对应工具许可。iOS 构建需 Xcode 和项目使用的插件工具链。

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64 --build-name=1.0.6 --build-number=7
```

在已配置签名的发版 Mac 上，从项目根目录接着运行 `bash tool/sign_android_release.sh 1.0.6 7`。只发布 `build/app/outputs/flutter-apk/SmallHabits-1.0.6-7-arm64.apk`。Gradle 默认生成的 `app-release.apk` 是调试签名的中间文件。详见[签名和校验步骤](updates/DEPLOYMENT.md#build)。

不具备移动端工具链时，可先运行 `flutter build bundle --debug` 检查 Dart 编译与资源打包。它生成 Flutter 资源包，不能直接安装到手机。

## 专注与数据

导航依次为今日、专注、统计和我的。右侧的「＋」可随时新建习惯。「今日」封面右上角可以添加倒数日，下方是 5 分钟快速计时。要关联养成习惯，可以使用行末菜单中的「专注 5 分钟」，也可以先在「专注」页选择习惯。名称中的分钟数会预填累计目标，最近一次选择优先。比如「阅读 20 分钟」累计四次 5 分钟才打卡一次。可以关闭累计，改为完成一轮打卡一次。提前结束和休息均不打卡。克制习惯仅通过手动记录消耗。

SQLite v4 引入独立的 planner 表，v5 在 habit 表增加可选的 `iconId`，v6 在 preferences 表增加 `palette`。升级保留原有明暗设置、记录和提醒。JSON 仍为第 1 版，勾选「同时恢复外观和默认页面」才导入主题色。缺失或未知的主题色使用默认配色。习惯和倒数日可携带图标 ID。旧备份中没有图标或图标无法识别时，应用自动选择图标。导入会追加习惯、重映射关联、保留当前置顶和本机正在进行的计时。导出包含已完成轮次和倒数日，排除活动计时，避免恢复备份后重复打卡。CSV 只导出习惯记录。

- [性能、代码量和界面回归方法](docs/verification.md)
- [属性测试、证明前提和反例](docs/invariants.md)

## 设计与产品资料

- [初版产品与领域规则](docs/Xingzhi.md)
- [2026-11-01 竞品调研与设计取舍](docs/research-2026-11-01.md)
- [早期视觉验收截图](docs/verify-2026-11-01/)

iOS 与 Web 界面使用 Glisse 的 Glass、Button、Menu、Input 和 Progress 等组件。页面与控件使用黑白灰配色，习惯标识色显示在立体图标上。云山背景、山行标志和习惯图标随包离线加载。日期和时间使用 Glisse Input 调用系统选择器。标题使用随包分发的 Noto Serif SC 子集，正文沿用平台字体。字体许可见 `assets/fonts/OFL.txt`。

本周复盘及七日节律依据当前计划计算。历史记录保留写入时的本地日期和周期键，不会因跨时区旅行重新归类。克制记录表示消耗，不能把记录量增加解释为表现改善。
