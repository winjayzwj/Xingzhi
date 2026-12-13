# 版本中心

[部署与发版手册](DEPLOYMENT.md) · [GitHub 正式版分发](DEPLOYMENT.md#github-backup) · [发版验收](DEPLOYMENT.md#verify) · [客户端接入](DEPLOYMENT.md#client) · [Cloudflare 部署](DEPLOYMENT.md#cloudflare)

[管理后台](https://releases.winjayzwj.workers.dev/) 使用独立管理员密钥登录，无需提供 Cloudflare 或 GitHub 凭据。「我的应用」中每款应用只列一次，名称旁显示应用图标和各平台标志。选中「意构加速」后，即可在 macOS 和 Windows 之间切换，分别管理版本。

## 接入应用或添加平台

1. 新产品点「添加应用」。已有应用要支持更多平台，先选中它，再点「添加平台」。每个平台使用独立的唯一标识，例如 `reader-android` 和 `reader-ios`。标识为 2–40 位小写字母、数字和短横线，以字母开头，不能以短横线结尾。创建后标识和平台固定。
2. Android 必须填写实际包名，其他平台选填。添加平台时可沿用当前仓库、改填其他仓库或留空。支持 `owner/repo` 和完整的 `https://github.com/owner/repo`。在「应用设置」改名会同步到所有平台，包名和仓库只影响当前平台。只能删除没有版本的非默认平台。
3. 切换到目标平台，点「更新接口」获取该平台的公开地址并接入对应客户端。按 `versionCode` 判断有无新版本，只允许可信的 HTTPS 下载地址，向用户展示更新说明并在确认后打开。服务端不主动推送通知。
4. Android 支持上传 APK。iOS、macOS、Windows、Linux、Web 和其他平台使用 HTTPS 安装包、商店或发布页链接。发布后链接会公开，请勿放入凭据或限时私密地址。撤回不会删除第三方托管的文件，也不会操作应用商店。

## 自动拉取和手动拉取

选中应用和平台后，在仓库名旁点「拉取更新」。关联公开仓库后默认每小时自动检查，在「应用设置」可按平台单独关闭。关闭后仍可手动拉取。上次检查时间及结果随平台切换。

服务只把匹配平台的正式版保存为草稿，保留现有线上版本。没有新版时不会重复创建。私有仓库、预发布、多套候选安装包请用下方手动导入。

## 从 GitHub 导入

- 选择应用和平台后点「从 GitHub 导入 → 读取版本」。公开仓库默认由浏览器直接访问 [GitHub REST API](https://docs.github.com/en/rest/using-the-rest-api/using-cors-and-jsonp-to-make-cross-origin-requests)。如果网络不通或匿名请求被限流，可改用只读令牌或手动新建版本。
- 私有仓库临时填写仅有目标仓库 Contents 读取权限的细粒度令牌，参见 [GitHub Releases 接口](https://docs.github.com/en/rest/releases/releases)。填写后，由 Worker 代为查询和导入。服务端不保存令牌，关闭弹窗后清空。后台不会写入 GitHub。
- 列表最多展示 20 个非草稿 Release，可能包括预发布版本。Android 选择具体 APK 后，后台从清单读取包名和两个版本字段，核对附件大小及 GitHub 提供的 SHA-256，再保存为私有草稿。其他平台会预填 Release 页面地址和说明，保存前请核对公开链接与构建号。
- 导入不会自动发布。发布前核对文件、更新说明和下载权限。私有仓库的说明也可能随发布公开，原仓库的访问限制不会自动应用到导入的 APK。

## 小习惯的 GitHub 正式版分发

小习惯 Android 1.0.3（构建 4）起，打开「我的」时静默检查更新，发现新版后在「检查更新」右侧显示绿色图标。同一会话内自动检查至少间隔 15 分钟，点击该行可随时手动刷新。客户端不发送管理员密钥、GitHub 令牌、习惯、打卡或备份。

手机优先查询 [winjayzwj/Xingzhi 最近 10 条 Release](https://api.github.com/repos/winjayzwj/Xingzhi/releases?per_page=10)，采用合格正式版中构建号最高且高于本机的版本。若没有这样的版本，或 GitHub 请求遇到网络故障、限流，再查 Cloudflare Pages。Pages 仅在网络、超时、TLS 故障或 5xx 时改查旧 Workers。1.0.2 需手动查询，顺序仍为 Pages、旧 Workers、GitHub。后台更换仓库只影响导入，手机的 GitHub 仓库固定，其他应用需自行接入。

仅分发获准公开并使用正式签名的 APK。两个渠道应使用同一份文件，例如标签 `android-v1.0.6-7`、附件名 `SmallHabits-1.0.6-7-arm64.apk`。GitHub 和后台分别控制发布与撤回，详情见[发布与校验](DEPLOYMENT.md#github-backup)和[撤回与修复](DEPLOYMENT.md#rollback)。

## 发布一次 Android 更新

1. 备份测试机上的应用数据。小习惯 1.0.4 起，Android 9 及以上通过 v3 轮换至专用正式证书，Android 7 至 8.1 使用原证书的 v2 签名。后续发版沿用同一签名链。
2. 选择三段式版本号和递增的构建号。在已配置密钥的发版 Mac 上，将 Android SDK 的 Build Tools 加入 PATH，从项目根目录执行以下命令。

```sh
flutter pub get
flutter build apk --release --target-platform android-arm64 --build-name=1.0.6 --build-number=7
bash tool/sign_android_release.sh 1.0.6 7
apk=build/app/outputs/flutter-apk/SmallHabits-1.0.6-7-arm64.apk
apksigner verify --print-certs "$apk"
aapt dump badging "$apk" | grep -E '^package:|^native-code:'
shasum -a 256 "$apk"
```

3. 只上传签名脚本生成的 `SmallHabits-1.0.6-7-arm64.apk`。Gradle 输出的 `app-release.apk` 是调试签名的中间文件。按[发版手册](DEPLOYMENT.md#build)核对签名链、包名、版本号、构建号和 ARM64 架构，在测试机验证覆盖安装和数据保留。
4. 登录后台，点「新建版本」，填写应用版本、构建号和更新说明。可以先保存草稿再上传，单个 APK 最大 64 MiB。服务端解析 APK 清单，检查当前应用的包名（小习惯为 `com.winjay.xingzhi`）和两个版本字段，计算整个文件的 SHA-256。请在详情里核对本地文件摘要。后台没有替你验证 APK 签名证书或安装资格。
5. 草稿仅管理员可下载，已上传的构建不可覆盖。填错可删除草稿后重建。点「发布」并确认才对外开放下载。新版本上线后，上一版自动归档，之前的公开链接停止提供安装包。
6. 「撤回」只会暂停当前平台在版本中心的分发，GitHub 需另行撤回。归档版本可「恢复发布」。Android 只向构建号较低的设备提示更新。若要修复已经装上问题版本的设备，应重新构建一个更高构建号的修复版。

## 接口与存储

- 公开接口 `GET /api/apps/{slug}/latest` 只返回该标识对应平台的线上版本。小习惯的[通用地址](https://releases.winjayzwj.workers.dev/api/apps/xiaoxiguan/latest)和旧客户端读取同一份数据。Android 下载地址为 `/api/apps/{slug}/download/{id}`。其他平台的 `downloadUrl` 指向管理员填写的外部链接，`size` 为 0，`sha256` 为 null。
- 小习惯查询 Cloudflare 时，从 1.0.2 起优先使用 [Pages 只读接口](https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan/latest)。它和 Workers 读取同一份版本数据，部署配置与验收见[操作手册](DEPLOYMENT.md#cloudflare)。
- 为小习惯保留的 [GET /api/android/latest](https://xiaoxiguan.winjayzwj.workers.dev/api/android/latest) 在没有线上版本时返回 `{"release":null}`。有版本时返回版本号、构建号、更新说明、字节数、SHA-256、发布时间和同源下载链接。
- 下载接口 `GET /api/android/download/{id}` 支持 HEAD 和单段 Range。小习惯 1.0.6 起在应用内下载并核对 SHA-256、包名、版本及签名。首次可能需要授权当前安装来源，安装时按系统提示确认。
- 管理 API 只接受登录会话。写请求校验同源 Origin 和自定义请求头。会话最长 12 小时，退出后立即失效。发布或撤回时会核对操作开始时的线上版本 ID，拒绝过时请求。
- Worker 使用一个 SQLite Durable Object 记录版本、登录会话和每块 1 MiB 的安装包。还在上传或没有通过检查的文件不对外开放。同一应用的每个平台最多只有一个线上版本，切换通过本地事务完成。归档安装包占用存储以便回滚，当前不自动清理。请保留独立的构建归档并留意 [Cloudflare 存储与请求限额](https://developers.cloudflare.com/durable-objects/platform/limits/)。

## 本地开发和部署

使用 Node.js 24。以下命令均在 `updates/` 中执行。npm 脚本先把 `public/` 和服务端模块打包为 `dist/worker.mjs`。仓库不包含登录密钥、APK 或本地数据库。

```sh
npm ci
npm test
npm run deploy -- --dry-run
npm run deploy:gateway -- --dry-run
```

测试使用隔离的 Miniflare 实例。它验证应用隔离、GitHub 模拟导入、同源登录、退出、异常文件、版本冲突、发布、切回、撤回和未登录访问。设置 `V1_WORKER` 为旧版单应用打包文件的绝对路径时，还会执行原地迁移测试。根目录已有上述标准路径的 release APK 时，还会校验真实 APK 的清单、整包下载和跨块续传，否则这两项测试会跳过。

本地测试请生成独立密钥。下面仅把校验摘要写入被忽略的本地配置文件，登录输入原始密钥。线上密钥不要用于本地开发。

```sh
umask 077
key=$(openssl rand -hex 32)
printf 'ADMIN_KEY_HASH=%s\n' "$(printf %s "$key" | shasum -a 256 | cut -c1-64)" > .dev.vars
printf %s "$key" | pbcopy
unset key
npm run dev
```

部署或轮换密钥前，使用 `npx wrangler whoami` 核对目标账号及 `CLOUDFLARE_ACCOUNT_ID`。在已有服务上，`npm run deploy` 会更新 Worker，保留版本数据。首次部署后需要设置 Worker Secret `ADMIN_KEY_HASH`，未设置时拒绝登录。使用密码管理器生成并保存 32 字节随机密钥的十六进制文本，将该文本不带换行的 SHA-256 小写摘要交给 `npx wrangler secret put ADMIN_KEY_HASH`。轮换后旧会话自动失效。

保留 `xiaoxiguan` Worker 和现有 Durable Object 的绑定、类名与实例名，首次访问时在事务内迁移旧版本元数据，沿用已有安装包分块。部署主服务后运行 `npm run deploy:gateway`，通用域名对应的 `releases` Worker 通过 Service Binding 访问同一服务。两个域名的登录 Cookie 各自独立。若停用旧域名，需要同步修改 Flutter 和 Android 原生下载地址、更新测试并重新构建客户端。
