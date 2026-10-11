# 极速熊猫（极速喵）· 视频解析下载 App

> 一款面向国内用户的视频解析与下载工具，支持多平台视频、图文一键保存，内置本地图片处理。Android / iOS 双端，附微信小程序版本。

「极速熊猫」是正式产品名（Android 包名 `com.jisuxiongmao`），对外推广时使用「极速喵」这一名称。

---

## 它能做什么

围绕「内容下载」与「图片处理」两大场景，核心使用链路：

```
解析 → 预览 → 下载 → 本地加工
```

- **多平台视频解析下载**：支持抖音、快手、B站、小红书、视频号、微博、西瓜视频等平台，无水印、原画质保存到手机相册。
- **视频号下载**：视频号几乎不提供下载入口，本 App 通过「复制链接 → 粘贴解析 → 下载」补齐了这一缺口。
- **图文整组保存**：小红书等平台的多图笔记一键保存原图，支持实况照片（静态图 + 短视频一并保存）。
- **本地图片处理**：图片压缩、格式转换（JPG / PNG / WebP 互转）、改尺寸、裁剪旋转、加水印、证件照、长图拼接、去 EXIF 等 8 项工具，全部在手机本地完成，不上传服务器。

---

## 目录结构

```
jisu-xiongmao-app/
├── flutter/          # Flutter 客户端（Android / iOS）
└── houduan/          # NestJS 后端 MVP
```

---

## 客户端（Flutter）

支持视频解析、普通视频下载、多图图文保存、小红书实况图片与短视频播放/保存，以及 B 站视频防盗链请求。

### 构建

```powershell
cd flutter
flutter pub get
flutter build apk --debug
flutter build apk --release
```

Debug 和 Release 使用不同的 Android 包名，可以同时安装：

- Release：`com.jisuxiongmao.jisuxiongmao`
- Debug：`com.jisuxiongmao.jisuxiongmao.debug`

APK 按 `pubspec.yaml` 版本自动命名，输出目录：

- `build\app\outputs\apk\release\`（或 `debug\`）
- `build\app\outputs\flutter-apk\`

### 媒体类型

| 类型 | 说明 |
| --- | --- |
| 普通视频 | 优先使用后端返回的 `video_cdn_url`，为空时回退 `video_url` |
| 图文 | 读取 `image_list[].url`，支持批量保存 |
| 实况 | 读取 `image_list[].live_photo_url`，支持播放并保存图片 + 短视频 |
| B 站 | 播放与下载请求携带 `Referer`、`Origin` 等请求头，规避防盗链 |

---

## 后端（NestJS）

NestJS + Prisma + SQLite 的本地可联调后端。短信 / 支付 / OSS 均为 Mock，上线时替换为真实服务。

### 快速启动

```bash
cd houduan
npm install
npx prisma migrate dev --name init
npm run prisma:seed
npm run start:dev
```

- 服务地址：`http://127.0.0.1:3000/api`
- 管理后台：`http://127.0.0.1:3000/admin/`，默认账号 `admin` / `admin123`
- 本地验证码固定：`123456`

### 主要接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | /api/user/send-code | 发验证码（mock） |
| POST | /api/user/login | 登录 / 自动注册 |
| POST | /api/user/register | 同 login |
| GET | /api/user/info | 用户信息（需 JWT） |
| POST | /api/parse | 解析链接（无 token 返回 mock） |
| POST | /api/download/task | 创建下载任务并扣次 |
| GET | /api/download/list | 下载列表 |
| GET | /api/plans | 套餐列表 |
| POST | /api/order/create | 下单 |
| POST | /api/affiliate/info | 分销看板 |
| GET | /api/affiliate/list | 推广明细 |
| POST | /api/affiliate/withdraw | 提现申请 |
| POST | /api/feedback/submit | 反馈 |
| POST | /api/upload/image | 本地上传 |

请求头：`Authorization: Bearer <token>`

### 环境变量

见 `houduan/.env.example`。配置 `MEDIA_PARSER_TOKEN` 后走真实 Media Parser，否则解析返回 mock 数据。

### 上线注意

1. 将 `DATABASE_URL` 替换为 MySQL / PostgreSQL，并在 `prisma/schema.prisma` 中修改 `provider`；
2. 接入真实短信、微信支付回调、OSS；
3. 为 `/api/admin/*` 接口补充管理员鉴权。

---

## 技术栈

| 层 | 技术 |
| --- | --- |
| 客户端 | Flutter / Dart |
| 后端 | NestJS 11 + TypeScript |
| ORM | Prisma |
| 数据库 | SQLite（开发）→ MySQL / PostgreSQL（生产） |
| 鉴权 | JWT（passport-jwt） |
| 解析 | Media Parser（可配置真实 Token） |

---

## 免责声明

本项目仅用于个人对自有内容的合理保存与二次使用。请勿使用本工具下载、传播受版权保护的内容，遵守各内容平台的服务条款及相关法律法规。因不当使用产生的后果由使用者自行承担。

---

## License

MIT
