# 小习惯 · Android 版本管理

[管理后台](https://xiaoxiguan.winjayzwj.workers.dev/) 使用独立管理员密钥登录。无需向浏览器提供 Cloudflare 或 GitHub 凭据。后台与 Android 共用一条正式更新通道，iOS 的分发方式不变。

## 发布一次更新

1. 确认使用与已安装版本兼容的签名密钥。当前工程的 release 构建默认使用本机调试证书，产物只适合内部测试。公开发布前先配置独立发布签名。切换证书会影响现有用户能否覆盖安装，务必保留原签名材料并先导出应用备份。
2. 在项目根目录选择三段式版本号和递增的构建号。例如以下命令只指定本次 Android 构建的版本，避免修改 iOS 版本。

```sh
flutter pub get
flutter build apk --release --target-platform android-arm64 --build-name=1.0.1 --build-number=2
apk=build/app/outputs/flutter-apk/app-release.apk
apksigner verify --print-certs "$apk"
aapt dump badging "$apk" | grep '^package:'
shasum -a 256 "$apk"
```

3. 将 Android SDK 的 build-tools 加入 PATH 后使用上面的校验命令。对照上一版的签名证书 SHA-256 指纹，检查包名、版本号、构建号、处理器架构。当前安装包面向 ARM64。先在测试设备验证保留数据的覆盖安装。
4. 登录后台，点「新建版本」，填写应用版本、构建号和更新说明。可以先保存草稿再上传，单个 APK 最大 64 MiB。服务端解析 APK 清单，检查包名 `com.winjay.xingzhi` 和两个版本字段，计算整个文件的 SHA-256。请在详情里核对本地文件摘要。后台没有替你验证 APK 签名证书或安装资格。
5. 草稿仅管理员可下载，已上传的构建不可覆盖。填错可删除草稿后重建。点「发布」并确认才对外开放下载。新版本上线后，上一版自动归档，之前的公开链接停止提供安装包。
6. 「撤回」会暂停整个更新通道。归档版本可「恢复发布」。Android 只向构建号较低的设备提示更新。若要修复已经装上问题版本的设备，应重新构建一个更高构建号的修复版。

## 接口与存储

- 无需登录的 [GET /api/android/latest](https://xiaoxiguan.winjayzwj.workers.dev/api/android/latest) 在没有线上版本时返回 `{"release":null}`。有版本时返回版本号、构建号、更新说明、字节数、SHA-256、发布时间和同源下载链接。
- 下载接口 `GET /api/android/download/{id}` 支持 HEAD 和单段 Range。客户端仅在用户确认后核对 HTTPS 主机、下载路径、长度和 ETag，再打开系统浏览器。不会请求后台安装权限。浏览器接手后的文件完整性与签名由安装流程负责。
- 管理 API 只接受登录会话。写请求校验同源 Origin 和自定义请求头。会话最长 12 小时，退出后立即失效。发布或撤回时会核对操作开始时的线上版本 ID，拒绝过时请求。
- Worker 使用一个 SQLite Durable Object 记录版本、登录会话和每块 1 MiB 的安装包。还在上传或没有通过检查的文件不对外开放。只有一个版本可处于线上状态，切换通过本地事务完成。归档安装包占用存储以便回滚，当前不自动清理。请保留独立的构建归档并留意 [Cloudflare 存储与请求限额](https://developers.cloudflare.com/durable-objects/platform/limits/)。

## 本地开发和部署

使用 Node.js 24。以下命令均在 `updates/` 中执行。npm 脚本先把 `public/` 和服务端模块打包为 `dist/worker.mjs`。仓库不包含登录密钥、APK 或本地数据库。

```sh
npm ci
npm test
npm run deploy -- --dry-run
```

测试使用隔离的 Miniflare 实例。它验证同源登录、退出、异常文件、版本冲突、发布、切回、撤回和未登录访问。根目录已有上述标准路径的 release APK 时，还会校验真实 APK 的清单、整包下载和跨块续传，否则这两项测试会跳过。

本地测试请生成独立密钥。下面仅把校验摘要写入被忽略的本地配置文件，登录输入原始密钥。线上密钥不要用于本地开发。

```sh
umask 077
key=$(openssl rand -hex 32)
printf 'ADMIN_KEY_HASH=%s\n' "$(printf %s "$key" | shasum -a 256 | cut -c1-64)" > .dev.vars
printf %s "$key" | pbcopy
unset key
npm run dev
```

部署或轮换密钥前，使用 `npx wrangler whoami` 核对目标账号及 `CLOUDFLARE_ACCOUNT_ID`。在已有服务上，`npm run deploy` 会更新 Worker，保留版本数据。首次部署后需要设置 Worker Secret `ADMIN_KEY_HASH`，未设置时拒绝登录。使用密码管理器生成并保存 32 字节随机密钥的十六进制文本，将该文本不带换行的 SHA-256 小写摘要交给 `npx wrangler secret put ADMIN_KEY_HASH`。轮换后旧会话自动失效。更换域名时需要同步修改 Flutter 和 Android 原生下载地址、更新测试并重新构建客户端。
