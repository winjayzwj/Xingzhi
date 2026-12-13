# 版本中心部署与发版手册

[打开管理后台](https://releases.winjayzwj.workers.dev/) · [查看小习惯的线上版本](https://releases.winjayzwj.workers.dev/api/apps/xiaoxiguan/latest) · [项目源码](https://github.com/winjayzwj/Xingzhi)

| 你要做的事 | 从这里开始 |
| --- | --- |
| 给小习惯发布新版 | [准备安装包](#build) → [上传或导入](#upload) → [发布与验证](#verify) |
| 在 GitHub 发布小习惯正式版 | [正式包命名、发布与核对](#github-backup) → [同步撤回](#rollback) |
| 接入新应用或新平台 | [添加应用或平台](#app) → [接入更新接口](#client) |
| 替换正在分发的版本 | [撤回、恢复与修复](#rollback) |
| 更新或重建管理后台 | [部署到 Cloudflare](#cloudflare) |

日常发版无需重新部署 Worker。后台和 GitHub 的公开发布各自生效，推送 Git 提交不会自动更新任何分发渠道。管理员密钥可以管理全部应用，请保存在密码管理器中，不要放进客户端、Git 仓库、截图或更新说明。

<a id="app"></a>
## 1. 添加应用或平台，绑定 GitHub 仓库

电脑端和手机端的应用列表都用图标标明支持的平台。选中应用后，在详情中切换平台。新产品点「添加应用」，填写首个平台的信息。已有产品点「添加平台」，可沿用当前仓库，也可换成其他仓库或留空。

| 字段 | 小习惯的配置 | 新项目怎样填 |
| --- | --- | --- |
| 应用名称 | 小习惯 | 所有平台共用，最多 48 字 |
| 应用标识 | `xiaoxiguan` | 各平台分别填写唯一标识，例如 `reader-android`。2–40 个字符，小写字母开头，可含数字和短横线，末尾不能是短横线 |
| 平台 | Android | 还支持 iOS、macOS、Windows、Linux、Web、其他 |
| 包名 | `com.winjay.xingzhi` | Android 必填，使用 APK 的实际 applicationId。其他平台选填 |
| GitHub 仓库 | `winjayzwj/Xingzhi` | 选填，支持 `owner/repo` 或 `https://github.com/owner/repo` |

例如「意构加速」只在列表中出现一次。两个平台共用 `winjayzwj/YG-VPN` 仓库，分别使用 [macOS 更新接口](https://releases.winjayzwj.workers.dev/api/apps/yg-vpn-macos/latest)（`yg-vpn-macos`）和 [Windows 更新接口](https://releases.winjayzwj.workers.dev/api/apps/yg-vpn-windows/latest)（`yg-vpn-windows`）。

在「应用设置」中改名会同步到所有平台。包名、仓库、拉取和发布仅影响所选平台。创建后标识和平台固定。默认的「小习惯」Android 端及仍有关联 APK 的平台不能改包名。仅可删除没有版本记录的非默认平台，其他平台不受影响。

升级旧后台时，系统会把应用同名、仓库相同且非空、平台不同且归属明确的记录归入同一应用。原有标识、版本记录和更新地址保持不变，客户端无需换地址。

<a id="build"></a>
## 2. 准备 Android 安装包

先查看「版本记录」和 GitHub 的构建号，包括草稿和归档。新构建号应大于两个渠道的历史最大值。下面以 **1.0.6、构建号 7** 为示例，发下一版时同步替换命令、标签和文件名中的版本号与构建号。

> [Gradle](../android/app/build.gradle.kts) 生成的 `app-release.apk` 是调试签名的中间文件，不能直接发布。只上传[签名脚本](../tool/sign_android_release.sh)生成并通过校验的 `SmallHabits-1.0.6-7-arm64.apk`。在仓库外安全备份新旧密钥与证书轮换记录。

在已配置密钥的发版 Mac 上，从项目根目录执行。按实际安装版本调整 Android SDK Build Tools 路径。

```sh
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export PATH="$sdk/build-tools/36.0.0:$sdk/platform-tools:$PATH"
flutter pub get
flutter build apk --release --target-platform android-arm64 --build-name=1.0.6 --build-number=7
bash tool/sign_android_release.sh 1.0.6 7
apk=build/app/outputs/flutter-apk/SmallHabits-1.0.6-7-arm64.apk
aapt dump badging "$apk" | grep -E '^package:|^native-code:'
apksigner verify --print-certs "$apk"
apksigner lineage --in "$apk" --print-certs
shasum -a 256 "$apk"
```

- **证书 SHA-256** 用于核对签名身份。从 1.0.4 起，Android 9 及以上通过 v3 轮换至专用正式证书，Android 7 至 8.1 继续使用原证书的 v2 签名。首次轮换时，核对 `lineage` 输出中的原证书和新证书，并确认原证书的 `Has installed data capability` 和 `Has permission capability` 均为 `true`。后续更新沿用此证书链和轮换起点 API 28。参见 [Android apksigner](https://developer.android.com/tools/apksigner)。
- **文件 SHA-256** 用于核对上传前后的文件内容。用 `shasum` 输出与后台「详情」中的摘要比较。
- 备份测试机数据后，用 `adb devices -l` 确认设备，再用 `adb -s 设备序列号 install -r "$apk"` 覆盖安装。核对启动、版本和已有数据。若签名冲突，保留原应用，找回兼容签名再构建。[ADB 安装参数](https://developer.android.com/tools/adb)

<a id="upload"></a>
## 3. 将版本放进后台

在页面标题处确认应用名、平台和仓库。以下任选一条路径，结果都会先进入草稿。

### 一键拉取和定时检查

1. 在「应用设置」中填写公开仓库，勾选「自动拉取」并保存。首次关联默认开启。主 Worker 每小时第 17 分钟逐个平台检查，页面可以关闭。单个平台失败不影响其他平台。关闭自动拉取后仍可手动操作。
2. 选中应用和平台，点「拉取更新」，查看本次结果和版本记录。该按钮仅访问当前平台设置中的仓库，不能指定外部下载地址。未绑定仓库时会打开设置。
3. 系统跳过草稿和预发布。Android 选择合适的 APK，核对文件大小、SHA-256、包名及版本信息。遇到多套同架构安装包时请手动选取。其他平台从三段式标签读取版本，保存 GitHub Release 链接。没有明确构建号时，只为更高的版本分配下一个构建号。多平台仓库推荐使用 `windows-v1.2.3`、`macos-v1.2.3` 等标签。
4. 新版本只进入草稿。在「详情」核对后再点「发布」。同一版本不会重复导入。删除自动导入的草稿后，定时任务不会立刻重新创建，可点「拉取更新」重新导入。私有仓库使用下方手动导入，定时任务不保存访问令牌。

自动拉取使用 GitHub 的公开接口，最多选取 20 个正式版。匿名接口限流或拒绝访问时，会尝试从该仓库的公开 Releases 页面核对最近 5 条记录。页面结构变化、附件缺少摘要或下载不完整时，先检查「上次检查」旁的结果，再用「从 GitHub 导入」手动选择。失败不会替换线上版本。

### 本地 APK

1. 点「新建版本」，填版本号、构建号、更新说明。版本号使用三段数字，如 `1.0.6`，最长 32 个字符。构建号为 1–2100000000 的整数，同一应用的同一平台内不能重复。更新说明必填，最多 2000 字。
2. 点「选择 APK 文件 → 保存并上传」。单个 APK 最大 64 MiB，包名、版本号、构建号必须与表单和应用配置一致。请上传可独立安装的 APK。
3. 也可以先点「保存草稿」，稍后在该行点「上传 → 选择 APK 文件 → 上传安装包」。如果传输中断，先刷新查找已有草稿，避免重复创建相同构建号。

### 从 GitHub Release 导入后台

1. 在「应用设置」里填好仓库并保存。仓库需要有非草稿 Release。Android 需将 APK 作为 Release 附件上传。只推送分支或标签不会生成可导入的 APK。
2. 点「从 GitHub 导入 → 读取版本」。公开仓库可留空令牌。私有仓库或匿名请求限流时，可填写仅授权目标仓库、仅有 Contents 读取权限的细粒度令牌。关闭弹窗会清空令牌，服务端不持久保存。参见 [GitHub Releases](https://docs.github.com/en/rest/releases/releases)。
3. 从最多 20 个非草稿版本中选择目标 Release，留意预发布版本。Android 再选对应架构的 APK，点「导入为草稿」。系统将从清单提取版本信息，并在 GitHub 提供摘要时核对文件。
4. 检查从仓库带入的更新说明。**私有仓库导入的安装包和说明一旦发布也会公开**。如果草稿填错，点「详情 → 删除草稿」，确认后重新创建。已上传的文件无法原地覆盖。

<a id="github-backup"></a>
### 在 GitHub 发布小习惯正式版

**仅发布已经批准公开且通过[签名校验](#build)的 APK。** 即使后台仍是草稿，发布符合下表规则的 GitHub Release 后，1.0.3 及以上客户端就可能看到更新。要同时覆盖仍优先查 Cloudflare 的 1.0.2，请在两个渠道都发布同一个构建。

小习惯 Android 客户端固定从公开仓库 [winjayzwj/Xingzhi](https://github.com/winjayzwj/Xingzhi/releases) 读取 GitHub 版本。在后台更换导入仓库不会改变手机里的查询地址。其他应用需要在各自客户端接入。

| 以 1.0.6、构建号 7 为例 | 要求 |
| --- | --- |
| 标签 `android-v1.0.6-7` | 将版本号和构建号换成 APK 清单中的值 |
| 附件 `SmallHabits-1.0.6-7-arm64.apk` | 文件名区分大小写，单个文件不超过 64 MiB |
| 发布状态 | 正式公开 Release。草稿、预发布和仅有标签均不参与 |

1. 在 GitHub 的 Releases 页面创建版本，选定对应提交和标签，填写说明，上传已核对签名的 APK，确认允许公开后发布。不要将私有链接、令牌或签名密钥放进附件或说明。
2. 确保两端使用**同一份文件**。先发 GitHub 时，按上节导入该附件，再按第 4 节发布后台草稿。若后台已上线，直接将该构建的原始 APK 按表中命名发布至 GitHub，无需重复导入。
3. 打开[手机读取的最近 10 条 Release](https://api.github.com/repos/winjayzwj/Xingzhi/releases?per_page=10)，确认目标条目的 `draft` 和 `prerelease` 都为 `false`。手机会在这 10 条中选出符合规则、构建号最大的版本。条目被挤出列表后不再参与选择。
4. 在该条目的 `assets` 中确认附件的 `state` 为 `uploaded`，核对 `name`、字节数 `size` 和 `digest`。GitHub 必须提供 `sha256:` 加 64 位小写十六进制的文件摘要，去掉前缀后应与本地和后台「详情」相同。`browser_download_url` 必须是下列格式的 GitHub 官方直链。更换版本时同步替换两处数字。

```text
https://github.com/winjayzwj/Xingzhi/releases/download/android-v1.0.6-7/SmallHabits-1.0.6-7-arm64.apk
```

用未登录的浏览器下载该附件，再对实际下载的文件执行 `shasum -a 256`。如果摘要不同、缺失或地址不符，暂停分发并核对附件。每次更新和[撤回](#rollback)都要分别检查两端。

### iOS、桌面端与 Web

点「新建版本」，或者选好 GitHub Release 后点「填写版本」。核对版本号、构建号、更新说明，并填入公开可用的 HTTPS 安装包、商店或发布页链接，最长 2048 字符。避免临时授权参数。保存草稿后点「访问链接」检查。版本中心只分发链接，不会代为提交商店审核。

<a id="verify"></a>
## 4. 发布与验收

1. 在「版本记录 → 详情」核对应用、构建号、说明、链接或文件摘要。Android 还应在本地核对签名和安装资格，后台仅校验清单与文件内容。
2. 点目标行「发布」，核对应用名称和平台后点「确认发布」。所选平台的新版本变为「已上线」，该平台的原线上版本自动归档。其他平台继续分发各自的线上版本。
3. 在未登录的浏览器中打开「更新接口」，核对返回的 `versionCode` 和 `downloadUrl`。Android 可使用下面的只读验证命令，替换应用标识即可复用。使用 Node.js 24.5 或更高的 24.x 版本，命令会沿用终端的代理环境变量。

```sh
export SLUG=xiaoxiguan
node --use-env-proxy --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
const base = 'https://releases.winjayzwj.workers.dev/api/apps/' + process.env.SLUG
const res = await fetch(base + '/latest', { redirect: 'error' })
assert.equal(res.status, 200)
const { release: r } = await res.json()
if (!r) {
  console.log('当前没有已发布版本')
} else {
  assert.equal(r.downloadUrl, base + '/download/' + r.id)
  const file = await fetch(r.downloadUrl, { redirect: 'error' })
  assert.equal(file.status, 200)
  const data = Buffer.from(await file.arrayBuffer())
  assert.equal(data.length, r.size)
  assert.equal(createHash('sha256').update(data).digest('hex'), r.sha256)
  console.log('文件已核对', r.version, r.versionCode, r.size, r.sha256)
}
JS
```

4. 使用小习惯 1.0.3（构建 4）或更新版本验收提示。测试机的构建号必须低于待测版本。例如要让构建 4 看到更新，需要有构建 5 或更高的合格版本。打开「我的」后，自动检查不会弹窗。发现新版时，「检查更新」右侧显示绿色图标。在同一会话内，两次前台自动检查至少间隔 15 分钟。刚发版时可随时点该行手动刷新。
5. 手动检查后应显示新版说明。旧版会打开浏览器。支持应用内更新的版本点「立即更新」后会显示下载进度，再打开系统安装界面。首次授权后返回时会自动继续。确认安装后复查版本号、习惯和打卡记录，取消时应保留旧版。检查成功且没有更高构建号时应显示「暂无可用更新」，不应显示绿色图标。核对本机版本请打开「关于小习惯」。检查不需要登录。应用在本地比较构建号，不会向 GitHub 或 Cloudflare 发送管理员密钥、GitHub 令牌、习惯、打卡或备份。收到请求的服务可以看到来源 IP 地址等常规网络信息。

<a id="client"></a>
## 5. 客户端接入与更新排查

选中应用，切换到目标平台，再从「更新接口」复制地址。原生客户端访问 `GET https://releases.winjayzwj.workers.dev/api/apps/{slug}/latest`，无需密钥。`{slug}` 填该平台的应用标识。跨域 Web 页面可通过自己的后端转发查询，当前接口没有开放通用跨域读取。

| 结果 | 客户端行为 |
| --- | --- |
| HTTP 200，`{"release":null}` | 暂无线上版本，不提示升级 |
| HTTP 200，`release.versionCode` 大于本机构建号 | 展示 `version` 和 `notes`，用户同意后打开 `downloadUrl` |
| HTTP 200，构建号相同或更低 | 不升级，不自动降级 |
| HTTP 404 | 核对应用标识或版本是否已撤回 |
| 网络超时、其他错误、响应格式不符 | 保留现有版本，提示稍后重试 |

Android 只接受本应用、同一可信域名下的 `/api/apps/{slug}/download/{id}`。文件含字节数 `size` 和十六进制 `sha256`，可用 HEAD 核对 Content-Length 和带双引号的 ETag。自行下载时应计算实际文件摘要。其他平台返回 HTTPS 外链，`size` 为 0，`sha256` 为 null，客户端应限制允许打开的站点。

### 小习惯各版本的查询顺序

| 手机上已安装的版本 | 查询方式 |
| --- | --- |
| 1.0.3（构建 4）及以后 | 打开「我的」静默检查，也可点「检查更新」。先查 GitHub，再按需查 Pages 和旧 Workers |
| 1.0.2 | 手动检查。先查 Pages，网络或 5xx 故障才换旧 Workers。两个 Cloudflare 入口都发生这类故障才会查 GitHub，正常返回空版本或旧版时停止查询 |
| 1.0.1 | 仅手动访问旧 Workers。如果该域名在当前网络超时，需要手动覆盖安装兼容签名的新版 |
| 1.0.0 | 没有更新入口，需要手动覆盖安装一次新版 |

**从 1.0.3 起**，客户端按以下顺序选取更新。

1. 查询 [GitHub 公开列表](https://api.github.com/repos/winjayzwj/Xingzhi/releases?per_page=10)（5 秒）。若[合格版本](#github-backup)的最高构建号高于本机，直接采用该版本。即使 Cloudflare 有更高构建号，也不会继续跨渠道比较。
2. GitHub 列表为空、无合格新版、网络或 TLS 故障、超时，或收到 403、404、429、5xx 时，再查询 [Pages 只读入口](https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan/latest)（4 秒）。
3. 仅当 Pages 超时、网络或 TLS 故障、返回 5xx 时，才尝试 [Workers 旧接口](https://xiaoxiguan.winjayzwj.workers.dev/api/android/latest)（3 秒）。这两个入口共用后台数据。Pages 返回空版本或不高于本机的构建号时结束检查。

两个 Cloudflare 入口都无法连接时，如果 GitHub 有合格的正式版且构建号不高于本机，手动检查仍会显示「暂无可用更新」。如果 GitHub 没有合格的版本，则提示「GitHub 暂无可用版本，备用服务暂时无法连接」。两种情况均不会因静默检查弹窗。

公开版 1.0.6 起，用户确认后应用会重新核对 GitHub 版本和附件，优先从附件 API 下载，网络故障时尝试 GitHub 官方直链。Cloudflare 下载会核对长度和 ETag。下载到私有缓存的 APK 必须通过 SHA-256、包名、版本和签名验证。应用将临时读取权限授予系统安装程序。首次若需授权，允许当前来源后返回即可继续，最终安装由系统确认。1.0.3 仍通过外部应用下载。1.0.4 因旧签名权限兼容问题已停止推送，请直接升级至 1.0.6 或更新版本。

排查时，在**同一部手机、同一网络**上用浏览器逐一打开上述链接。GitHub 应返回数组，两个 Cloudflare 入口应返回含 `release` 的 JSON。若看到 GitHub 版本与后台不同，请核对两个渠道的发布状态、标签、附件和构建号。若能读取版本却不能下载，请核对是否已撤回、下载域名和长度、摘要是否一致。电脑使用代理时，其结果可能与手机不同。

迁移域名时同步修改 [Dart 查询与校验](../lib/android/updates.dart) 和 [Android 安装器](../android/app/src/main/kotlin/com/winjay/xingzhi/UpdateInstaller.kt)，重新构建并给旧客户端留出过渡期。

<a id="rollback"></a>
## 6. 撤回、恢复与修复

**撤回后台版本不会下架 GitHub 附件，撤回 GitHub 也不会停止后台分发。** 撤回问题版本时，先在 GitHub 停止公开对应 Release 或移除该 APK，再撤回后台版本。复查 GitHub 公开列表和原直链，确认问题构建不再可选且无法下载。若要完全暂停分发，还要排查仍能匹配的历史版本。若仓库限制修改已发布附件，应尽快发布更高构建号的修复版，并核实旧文件是否仍可公开下载。

恢复旧版时，两端都要指向同一个安全版本。只在后台回退，GitHub 仍可能选中较高的问题构建。已安装较高构建号的设备不会自动降级，需用高于两个渠道历史最大构建号的修复包覆盖。

| 场景 | 操作与结果 |
| --- | --- |
| 暂停分发 | 在已上线的版本点「撤回 → 确认撤回」。所选平台的接口返回空版本，公众无法再从后台下载该 APK |
| 恢复上一版 | 在已归档版本点「恢复发布 → 确认恢复发布」，再复查更新接口。旧版不会覆盖更高构建号的已安装客户端 |
| 新版有问题且用户已经安装 | 构建更高构建号的修复版并发布。例如构建号 3 有问题，发布 4 |
| 看到应用配置或线上版本已变更 | 刷新，重新确认当前应用、平台和仓库，再执行操作，避免旧页面误发 |
| 撤回外部链接 | 只会移除版本中心的分发入口。若需停用外部文件，请在实际托管方另行处理 |

<a id="cloudflare"></a>
## 7. 维护或重建 Cloudflare 后台

仅更新 App 版本时跳过本节。当前部署包含两个 Worker 和一个只读 Pages 项目，均在同一个 Cloudflare 账户下。

| 服务 | 作用 | 配置 |
| --- | --- | --- |
| `xiaoxiguan` | 管理页、接口、管理员会话和 APK 存储。SQLite Durable Object 绑定 `RELEASES`，类名 `ReleaseStore`，现有实例名 `android` | [主服务配置](wrangler.jsonc) |
| `releases` | 通用入口。通过 `CENTER` Service Binding 转发到主服务，共用一套版本数据 | [入口配置](gateway/wrangler.jsonc) |
| `xingzhi-releases-winjayzwj` | Android 查询 Cloudflare 的首选入口，通过同名绑定 `CENTER` 连接主服务。只允许公开版本查询及下载，移除会话与令牌 | [Pages 配置](pages/wrangler.jsonc) |

### 7.1 核对账户，先做本地检查

使用 Node.js 24，在仓库根目录执行。下列命令不发布线上服务。若 Wrangler 尚未登录，先运行 `npx wrangler login`，再核对 `whoami` 显示的账户。多个账户时将 `CLOUDFLARE_ACCOUNT_ID` 指向目标账户，确认同名 Worker 属于本项目。

```sh
cd updates
npm ci
npx wrangler whoami
npm test
npm run deploy -- --dry-run
npm run deploy:gateway -- --dry-run
```

检查输出中的主服务绑定 `RELEASES (ReleaseStore)` 和入口绑定 `CENTER (xiaoxiguan)`。存在真实 APK 或设置旧版构建路径时还会执行对应的可选测试，详见 [本地测试说明](README.md#本地开发和部署)。

### 7.2 部署顺序

1. **主服务**。在 `updates/` 执行 `npm run deploy`。脚本会先构建管理页面与 Worker。既有服务请保留 Worker 名称、类名、实例名及迁移历史，避免连接到空数据库。核对主服务的 Cron 触发器为 `17 * * * *`。单独上传脚本时也要单独配置触发器。定时任务通过内部绑定调用版本库，未暴露公开定时入口。参考 [Cloudflare Cron Triggers](https://developers.cloudflare.com/workers/configuration/cron-triggers/)。
2. **首次部署或主动轮换密钥**。已有密钥时跳过。用密码管理器生成并安全保存 32 字节随机值的 64 位十六进制文本。登录页面使用这段原始文本。Worker 的 Secret `ADMIN_KEY_HASH` 只接收原始文本的 SHA-256 小写十六进制摘要。下方示例在 macOS 的 zsh 中隐藏输入，从标准输入传递摘要，不把原密钥写进命令历史。

```zsh
read -rs 'admin_key?请输入已妥善保存的管理员密钥：'
echo
if [[ ${#admin_key} == 64 && "$admin_key" != *[^a-fA-F0-9]* ]]; then
  printf '%s' "$admin_key" | shasum -a 256 | cut -c1-64 | npx wrangler secret put ADMIN_KEY_HASH
else
  echo '输入格式不符，未修改密钥'
fi
unset admin_key
```

设置 Secret 会立即部署新版本。更换密钥会使旧会话失效。参考 [Cloudflare Secrets](https://developers.cloudflare.com/workers/configuration/secrets/)。

3. **通用入口**。首次部署或修改入口配置时运行 `npm run deploy:gateway`。确认 `CENTER` 指向正确的主服务。若迁往其他账户，要用实际分配的 workers.dev 域名替换文档中的示例地址。参考 [Service Bindings](https://developers.cloudflare.com/workers/runtime-apis/bindings/service-bindings/)。
4. **只读入口**。仅首次创建或更改入口时处理。当前项目已创建，生产分支为 `main`。从 `updates/` 进入 `pages/` 运行下列命令。迁往新账户时需要先创建独立的 Direct Upload 项目，并同步修改 [Pages 配置](pages/wrangler.jsonc)、[下载域名](edge/_worker.js) 和客户端的域名。只发布专用的 `edge/` 目录，不要上传整个仓库。参见 [Pages 高级模式](https://developers.cloudflare.com/pages/functions/advanced-mode/)。

```sh
cd pages
../node_modules/.bin/wrangler pages deploy --branch main
cd ..
```

5. **线上验收**。打开管理页，确认登录、应用列表、历史版本正常。在未登录环境执行下面的检查。管理首页应为 200，匿名管理请求应为 401。只读入口的公开查询应为 200，管理请求应为 404。再按第 4 节验证公开下载。部署前后都保留独立 APK 归档、签名备份和回退版本，Git 仓库不包含线上数据库、APK 或密钥。

```sh
site=https://releases.winjayzwj.workers.dev
curl -sS -o /dev/null -w '%{http_code}\n' "$site/"
curl -sS -o /dev/null -w '%{http_code}\n' "$site/api/admin/apps"
edge=https://xingzhi-releases-winjayzwj.pages.dev
curl -sS -o /dev/null -w '%{http_code}\n' "$edge/api/apps/xiaoxiguan/latest"
curl -sS -o /dev/null -w '%{http_code}\n' "$edge/api/admin/apps"
```
