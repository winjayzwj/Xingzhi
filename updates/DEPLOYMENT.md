# 版本中心部署与发版手册

[打开管理后台](https://releases.winjayzwj.workers.dev/) · [查看小习惯的线上版本](https://releases.winjayzwj.workers.dev/api/apps/xiaoxiguan/latest) · [项目源码](https://github.com/winjayzwj/Xingzhi)

| 你要做的事 | 从这里开始 |
| --- | --- |
| 给小习惯发布新版 | [准备安装包](#build) → [上传或导入](#upload) → [发布与验证](#verify) |
| 把另一个 App 放进后台 | [添加应用](#app) → [接入更新接口](#client) |
| 替换正在分发的版本 | [撤回、恢复与修复](#rollback) |
| 更新或重建管理后台 | [部署到 Cloudflare](#cloudflare) |

平时发 App 只需访问后台。推送 Git 提交、创建 GitHub Release、部署 Worker 和对用户发布版本是四个独立操作。管理员密钥可以管理全部应用，请保存在密码管理器中，不要放进客户端、Git 仓库、截图或更新说明。

<a id="app"></a>
## 1. 添加应用，绑定 GitHub 仓库

登录后，电脑端从左侧「我的应用」选择应用，手机端使用顶部下拉框。小习惯已有记录，直接选中即可。新项目点「添加应用」，按表填写后点「添加」。

| 字段 | 小习惯的配置 | 新项目怎样填 |
| --- | --- | --- |
| 应用名称 | 小习惯 | 后台显示名称，最多 48 字 |
| 应用标识 | `xiaoxiguan` | 例如 `reader-android`。2–40 个字符，小写字母开头，可含数字和短横线，末尾不能是短横线 |
| 平台 | Android | 还支持 iOS、macOS、Windows、Linux、Web、其他 |
| 包名 | `com.winjay.xingzhi` | Android 必填，使用 APK 的实际 applicationId。其他平台选填 |
| GitHub 仓库 | `winjayzwj/Xingzhi` | 选填，支持 `owner/repo` 或 `https://github.com/owner/repo` |

同一产品的 Android 和 iOS 端应建成两条应用记录，可共用仓库。每条记录独立管理版本和下载地址。创建后应用标识、平台固定，默认应用或仍有关联 APK 的应用不能改包名。在「应用设置」里可以修改名称、换仓库或解除关联。只有没有任何版本的非默认应用可以删除。

<a id="build"></a>
## 2. 准备 Android 安装包

先看「版本记录」里最大的构建号，包括草稿和归档。准备让已安装的设备收到更新时，使用更大的构建号。小习惯 1.0.1 的构建号是 2，下面以 **1.0.2、构建号 3** 为示例，执行前确认没有被占用。

> 当前项目的 [Android 构建配置](../android/app/build.gradle.kts) 仍引用调试签名。以下命令生成内部测试包。公开分发前应配置并妥善备份正式签名，先评估已安装用户的签名迁移。更换签名可能导致覆盖安装失败。参考 [Android 应用签名](https://developer.android.com/studio/publish/app-signing)。

在 Flutter 项目根目录执行。示例只覆盖此次 Android 构建参数，适用于 ARM64 手机。

```sh
flutter pub get
flutter build apk --release --target-platform android-arm64 --build-name=1.0.2 --build-number=3
apk=build/app/outputs/flutter-apk/app-release.apk
```

把 Android SDK 中实际安装的 Build Tools 加入 PATH。以下是 macOS 示例。

```sh
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export PATH="$sdk/build-tools/36.0.0:$sdk/platform-tools:$PATH"
aapt dump badging "$apk" | grep -E '^package:|^native-code:'
apksigner verify --print-certs "$apk"
shasum -a 256 "$apk"
```

- **证书 SHA-256** 用于核对签名身份。将新旧 APK 的 `apksigner` 结果对照，确认使用兼容签名。
- **文件 SHA-256** 用于核对上传前后的文件内容。用 `shasum` 输出与后台「详情」中的摘要比较。
- 备份测试机数据后，用 `adb devices -l` 确认设备，再用 `adb -s 设备序列号 install -r "$apk"` 覆盖安装。核对启动、版本和已有数据。若签名冲突，保留原应用，找回兼容签名再构建。[ADB 安装参数](https://developer.android.com/tools/adb)

<a id="upload"></a>
## 3. 将版本放进后台

在页面标题处确认应用名、平台和仓库。以下任选一条路径，结果都会先进入草稿。

### 本地 APK

1. 点「新建版本」，填版本号、构建号、更新说明。版本号使用三段数字，如 `1.0.2`，最长 32 个字符。构建号为 1–2100000000 的整数。同一应用内不能重复。更新说明必填，最多 2000 字。
2. 点「选择 APK 文件 → 保存并上传」。单个 APK 最大 64 MiB，包名、版本号、构建号必须与表单和应用配置一致。请上传可独立安装的 APK。
3. 也可以先点「保存草稿」，稍后在该行点「上传 → 选择 APK 文件 → 上传安装包」。如果传输中断，先刷新查找已有草稿，避免重复创建相同构建号。

### GitHub Release

1. 在「应用设置」里填好仓库并保存。仓库需要有非草稿 Release。Android 需将 APK 作为 Release 附件上传。只推送分支或标签不会生成可导入的 APK。
2. 点「从 GitHub 导入 → 读取版本」。公开仓库可留空令牌。私有仓库或匿名请求限流时，可填写仅授权目标仓库、仅有 Contents 读取权限的细粒度令牌。关闭弹窗会清空令牌，服务端不持久保存。参见 [GitHub Releases](https://docs.github.com/en/rest/releases/releases)。
3. 从最多 20 个非草稿版本中选择目标 Release，留意预发布版本。Android 再选对应架构的 APK，点「导入为草稿」。系统将从清单提取版本信息，并在 GitHub 提供摘要时核对文件。
4. 检查从仓库带入的更新说明。**私有仓库导入的安装包和说明一旦发布也会公开**。如果草稿填错，点「详情 → 删除草稿」，确认后重新创建。已上传的文件无法原地覆盖。

### iOS、桌面端与 Web

点「新建版本」，或者选好 GitHub Release 后点「填写版本」。核对版本号、构建号、更新说明，并填入公开可用的 HTTPS 安装包、商店或发布页链接，最长 2048 字符。避免临时授权参数。保存草稿后点「访问链接」检查。版本中心只分发链接，不会代为提交商店审核。

<a id="verify"></a>
## 4. 发布与验收

1. 在「版本记录 → 详情」核对应用、构建号、说明、链接或文件摘要。Android 还应在本地核对签名和安装资格，后台仅校验清单与文件内容。
2. 点目标行「发布 → 确认发布」。该应用的新版本变为「已上线」，原线上版本自动归档。每个应用同时只发布一版。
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

4. 在已有更新功能、构建号较低的手机上点「我的 → 检查更新」，应显示新版本和说明。点「前往下载」才会打开浏览器。相同或更高构建号的手机应显示「暂无可用更新」。小习惯 1.0.0 没有这个入口。若 1.0.1 在当前网络连不上旧域名，首次也需手动覆盖安装 1.0.2 或更新版本。

<a id="client"></a>
## 5. 其他 App 怎样接入更新接口

从所选应用右上角「更新接口」复制地址。原生客户端访问 `GET https://releases.winjayzwj.workers.dev/api/apps/{slug}/latest`，无需密钥。跨域 Web 页面可通过自己的后端转发查询，当前接口没有开放通用跨域读取。

| 结果 | 客户端行为 |
| --- | --- |
| HTTP 200，`{"release":null}` | 暂无线上版本，不提示升级 |
| HTTP 200，`release.versionCode` 大于本机构建号 | 展示 `version` 和 `notes`，用户同意后打开 `downloadUrl` |
| HTTP 200，构建号相同或更低 | 不升级，不自动降级 |
| HTTP 404 | 核对应用标识或版本是否已撤回 |
| 网络超时、其他错误、响应格式不符 | 保留现有版本，提示稍后重试 |

Android 只接受本应用、同一可信域名下的 `/api/apps/{slug}/download/{id}`。文件含字节数 `size` 和十六进制 `sha256`，可用 HEAD 核对 Content-Length 和带双引号的 ETag。自行下载时应计算实际文件摘要。其他平台返回 HTTPS 外链，`size` 为 0，`sha256` 为 null，客户端应限制允许打开的站点。

小习惯从 1.0.2 起优先访问 [Pages 只读入口](https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan/latest)。超时、网络故障、TLS 异常或服务端 5xx 时，自动向 [Workers 旧接口](https://xiaoxiguan.winjayzwj.workers.dev/api/android/latest) 重试一次。每次请求最多 5 秒。重定向、4xx、错误摘要或跨域下载链接会被拒绝。两个入口与管理后台共用数据，不用重复上传。下载前的 HEAD 校验也会优先使用查询成功的入口。

排查「检查更新失败」时，在**同一部手机、同一网络**上用浏览器打开上述两个链接。能看到含 `release` 的 JSON 即表示对应入口可用。若都打不开，先检查设备联网状态和域名可达性。电脑使用代理时，其结果可能与手机不同。若手机能读取版本但不能下载，检查是否已撤回、链接是否属于该应用、返回的长度和 ETag 是否与版本一致。

迁移域名时同步修改 [Dart 查询与校验](../lib/android/updates.dart) 和 [Kotlin 下载地址](../android/app/src/main/kotlin/com/winjay/xingzhi/MainActivity.kt)，重新构建并给旧客户端留出过渡期。

<a id="rollback"></a>
## 6. 撤回、恢复与修复

| 场景 | 操作与结果 |
| --- | --- |
| 暂停分发 | 在已上线的版本点「撤回 → 确认撤回」。该应用接口返回空版本，公众无法再从后台下载该 APK |
| 恢复上一版 | 在已归档版本点「恢复发布 → 确认恢复发布」，再复查更新接口。旧版不会覆盖更高构建号的已安装客户端 |
| 新版有问题且用户已经安装 | 构建更高构建号的修复版并发布。例如构建号 3 有问题，发布 4 |
| 看到应用配置或线上版本已变更 | 刷新，重新确认当前应用和仓库，再执行操作，避免旧页面误发 |
| 撤回外部链接 | 只会移除版本中心的分发入口。若需停用外部文件，请在实际托管方另行处理 |

<a id="cloudflare"></a>
## 7. 维护或重建 Cloudflare 后台

仅更新 App 版本时跳过本节。当前部署包含两个 Worker 和一个只读 Pages 项目，均在同一个 Cloudflare 账户下。

| 服务 | 作用 | 配置 |
| --- | --- | --- |
| `xiaoxiguan` | 管理页、接口、管理员会话和 APK 存储。SQLite Durable Object 绑定 `RELEASES`，类名 `ReleaseStore`，现有实例名 `android` | [主服务配置](wrangler.jsonc) |
| `releases` | 通用入口。通过 `CENTER` Service Binding 转发到主服务，共用一套版本数据 | [入口配置](gateway/wrangler.jsonc) |
| `xingzhi-releases-winjayzwj` | Android 首选只读入口，通过同名绑定 `CENTER` 连接主服务。只允许公开版本查询及下载，移除会话与令牌 | [Pages 配置](pages/wrangler.jsonc) |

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

1. **主服务**。在 `updates/` 执行 `npm run deploy`。脚本会先构建管理页面与 Worker。既有服务请保留 Worker 名称、类名、实例名及迁移历史，避免连接到空数据库。仅更新主服务代码时通常到这里即可。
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
