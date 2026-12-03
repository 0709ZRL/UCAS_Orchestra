# 乐团管理平台 API 接口文档

本文档供外部程序（如微信小程序、第三方系统）对接使用，包含**平台功能总览、数据表结构、全部 API 说明**。

- 服务地址：`http://<服务器IP>:3000`（生产环境经 Nginx 反代到 `http://<服务器IP>/`，所有 API 统一前缀 `/api`）
- 数据格式：JSON
- 字符编码：UTF-8

---

## 一、平台功能总览

| 模块 | 功能 | 面向角色 |
|---|---|---|
| 登录注册 | 账号注册、登录、退出 | 所有人 |
| 成员管理 | 团员档案增删改查、数据大屏统计 | 查看：所有人；增删改：管理员/声部长（本声部） |
| 文章管理 | 发布排练通知、演出通知、乐团新闻（含图片/附件/打卡地点） | 仅管理员 |
| 出勤管理 | 报名/签到记录管理、统计大屏、Excel 导出、声部明细 | 查看：所有人；增删：管理员/声部长（本声部） |
| 活动打卡 | 基于地理位置（100 米内）现场打卡 | 所有人 |
| 活动报名 | 报名/取消报名、我的报名列表 | 所有人 |
| 琴房预约 | 琴房列表、按周查看课表、创建/修改/取消预约 | 所有人（非特权用户仅操作自己的预约） |
| 乐谱管理 | 乐谱上传/替换/删除/下载（PDF） | 查看下载：所有人；上传删除：管理员/声部长（本声部分谱） |
| 后勤管理 | 物品登记（含图片）、查询 | 所有登录用户可管理 |
| 地理编码 | 地名 → 经纬度搜索（OpenStreetMap Nominatim） | 所有人 |
| 个人信息 | 查看/修改资料、上传头像 | 本人 |

---

## 二、通用约定

### 2.1 认证方式
采用 **JWT**，支持两种传递方式（二选一即可）：

**方式 A：`Authorization` 请求头（推荐小程序/外部程序使用）**
```
Authorization: Bearer eyJhbGciOiJIUzI1NiIs...
```

**方式 B：Cookie（浏览器使用）**
```
Cookie: token=eyJhbGciOiJIUzI1NiIs...
```

登录/注册成功后，服务端会同时：① 在响应体返回 `token` 字段；② 通过 `Set-Cookie` 下发 token（`httpOnly:false`，有效期 7 天）。

> **注意（微信小程序）**：微信小程序真机无法携带 Cookie，请使用**方式 A**——登录后取响应体里的 `token`，每次请求放在 `header: { Authorization: 'Bearer ' + token }` 即可。

### 2.2 响应格式
- 成功：`{ "success": true, "data": ..., "message": "..." }`
- 失败：`{ "success": false, "message": "错误说明" }`
- 列表类接口：`{ "success": true, "data": [...], "total": 100, "page": 1, "limit": 20 }`

### 2.3 HTTP 状态码
| 状态码 | 含义 |
|---|---|
| 200 | 成功 |
| 201 | 创建成功 |
| 400 | 参数错误 |
| 401 | 未登录 / 登录过期 |
| 403 | 无权限（角色不符 / 声部长越权） |
| 404 | 资源不存在 |
| 409 | 冲突（重复报名、时间被占等） |

### 2.4 角色与权限
| 角色 | 判定字段 | 说明 |
|---|---|---|
| 管理员 | `persons.isManager = 1` | 全部权限 |
| 声部长 | `persons.job = 1` | 本声部成员/乐谱相关增删改 |
| **琴房负责人** | `persons.job = 2` | **非管理员**；可对琴房预约任意增删改查（含他人预约、绕过时间规则与冲突），可查看/修改预约密码 |
| **发展成员** | `persons.job = 3` | 仅可访问「琴房预约」与「个人信息」页面；`isOrchestraMember=0`，不计入乐团成员统计；预约琴房需输入琴房负责人的四位密码；只能通过 `/dev` 入口注册 |
| 学生指挥 | `persons.managerJob = 6` | 排练记录 |
| 普通成员 | 其他 | 只读 + 预约琴房 |

> 职位（`job`）与管理身份（`isManager`/`managerJob`）**仅管理员**可在成员管理中修改；声部长无法自行提权。

### 2.5 分页参数
列表接口通用 `page`（页码，默认 1）与 `limit`（每页条数，各接口默认值不同）。

---

## 三、数据表结构

数据库：`orchestra`（MySQL 8，utf8mb4）

### 3.1 persons — 成员档案
| 字段 | 类型 | 说明 |
|---|---|---|
| personalId | VARCHAR(64) PK | 用户ID |
| account | VARCHAR(64) UNIQUE | 登录账号 |
| password | VARCHAR(255) | 登录密码（bcrypt 加密） |
| name | VARCHAR(100) | 姓名 |
| gender | TINYINT | 0=女 1=男 |
| institute | VARCHAR(128) | 学院 |
| grade | VARCHAR(32) | 年级 |
| campus | TINYINT | 0=中关村 1=玉泉路 3=雁栖湖 4=京内其他 5=京外其他 |
| section | TINYINT | 0=民族管乐 1=弹拨一组 2=弹拨二组 3=胡琴 4=提琴 5=西洋木管 6=西洋铜管 7=低音 8=钢琴 9=打击 10=无声部 |
| job | TINYINT | 0=普通成员 1=声部长 2=琴房负责人 3=发展成员 |
| isManager | TINYINT | 0=否 1=是（管理员） |
| managerJob | TINYINT | 0=普通干事 1=团长 2=业务副团长 3=人事副团长 4=后勤组长 5=宣传组长 6=学生指挥 7=指挥助理 8=指挥 9=谱务 |
| instrument | VARCHAR(256) | 乐器（分号分隔） |
| isMaster | TINYINT | 0=否 1=声部首席 |
| avatarhash | VARCHAR(255) | 头像文件 SHA256 |
| isOrchestraMember | TINYINT | 0=非乐团成员 1=乐团成员 |

### 3.2 articles — 文章（通知/新闻/活动）
| 字段 | 类型 | 说明 |
|---|---|---|
| articleId | INT PK AUTO | 文章ID |
| type | TINYINT | 0=排练通知 1=演出通知 2=乐团新闻 |
| title | VARCHAR(200) | 标题 |
| content | TEXT | 正文 |
| startTime / endTime | DATETIME | 活动起止时间 |
| images | TEXT | 图片文件名（逗号分隔） |
| attachments | TEXT | 附件 JSON `[{name,filename,size}]` |
| createdAt / updatedAt | DATETIME | 创建/更新时间 |
| location | VARCHAR(255) | 打卡地点坐标「纬度,经度」 |

### 3.3 events — 活动（旧表，与 articles 并存）
| 字段 | 类型 | 说明 |
|---|---|---|
| eventId | VARCHAR(64) PK | 活动ID |
| year / month / date | SMALLINT/TINYINT | 日期 |
| startTime / endTime | DATETIME | 起止时间 |
| title | VARCHAR(200) | 标题 |
| appendix | TEXT | 备注 |
| location | VARCHAR(255) | 打卡地点「纬度,经度」 |

### 3.4 attendance — 出勤/报名记录
| 字段 | 类型 | 说明 |
|---|---|---|
| attendanceId | INT PK AUTO | 记录ID |
| personalId | VARCHAR(64) FK | 成员 |
| eventId | VARCHAR(64) FK | 活动（支持 `ARTICLE_数字` 或 events.eventId） |
| title | VARCHAR(200) | 活动标题快照 |
| method | TINYINT | 0=报名 1=打卡/参加 |

唯一键 `(personalId, eventId)`：同一人同一活动只有一条记录。

### 3.5 scores — 乐谱
| 字段 | 类型 | 说明 |
|---|---|---|
| scoreId | INT PK AUTO | 乐谱ID |
| title | VARCHAR(200) | 乐谱名 |
| isTotal | TINYINT | 0=分谱 1=总谱 |
| section | VARCHAR(64) | 所属声部（字符串，如「民族管乐声部」，可逗号分隔多声部） |
| filehash | VARCHAR(255) UNIQUE | PDF 文件哈希 |
| folderId | INT NULL | 所属文件夹（外键→`score_folders`，`NULL`=未分类） |

### 3.6 logistics — 后勤物品
| 字段 | 类型 | 说明 |
|---|---|---|
| itemId | VARCHAR(64) PK | 物品ID |
| name | VARCHAR(200) | 物品名 |
| campus | VARCHAR(64) | 校区 |
| address | VARCHAR(255) | 位置 |
| imagehash | VARCHAR(255) | 图片文件哈希 |
| isPublic | TINYINT | 0=私有 1=公用 |
| belongsToId | VARCHAR(64) FK | 所属人 personalId（私有时） |

### 3.7 rooms — 琴房
| 字段 | 类型 | 说明 |
|---|---|---|
| roomId | VARCHAR(64) PK | 琴房ID（校区名，如「玉泉路琴房」） |
| campus | VARCHAR(64) | 校区 |
| name | VARCHAR(100) | 琴房名 |
| description | VARCHAR(255) | 描述 |

内置 3 间：玉泉路琴房 / 雁栖湖琴房 / 奥运村琴房。

### 3.8 reservations — 琴房预约
| 字段 | 类型 | 说明 |
|---|---|---|
| id | INT PK AUTO | 预约ID |
| roomId | VARCHAR(64) FK | 琴房 |
| bookerId | VARCHAR(64) FK | 主预约人 |
| date | DATE | 预约日期 |
| startTime / endTime | TIME | 起止时间（07:00–22:30） |
| participants | JSON | 参与人 personalId 数组（含主预约人，≤6 人） |
| createdAt | DATETIME | 创建时间 |

### 3.9 rehearsal_records — 排练记录
| 字段 | 类型 | 说明 |
|---|---|---|
| id | INT UNSIGNED PK AUTO | 记录ID |
| eventId | VARCHAR(64) NOT NULL | 关联的活动/文章（`ARTICLE_x` 或 events.eventId） |
| eventTitle | VARCHAR(200) | 活动标题（创建时自动从活动带出） |
| recordDate | DATE | 排练日期（创建时自动取活动开始日期） |
| content | TEXT NOT NULL | 排练要点内容 |
| createdBy | VARCHAR(64) | 记录人 personalId |
| createdAt | DATETIME | 创建时间 |
| updatedAt | DATETIME | 更新时间 |

索引：`idx_event(eventId)`、`idx_date(recordDate)`。仅学生指挥（`managerJob=6`）可读写，可编辑/删除任意记录。

---

## 四、API 详细说明

### 4.1 认证 `/api/auth`

**POST /api/auth/register** — 注册
```json
{ "account":"test","password":"123456","name":"张三","gender":1,
  "institute":"软件所","grade":"博一","campus":0,"section":3,
  "job":0,"isManager":0,"managerJob":0,"instrument":"二胡","isMaster":0 }
```
成功：`201 { success:true, personalId, name, token }`

> **职位白名单**：公开注册的 `job` 仅允许 `0`（普通成员）/ `1`（声部长），传入其他值一律按 `0` 处理。`job=2`（琴房负责人）、`job=3`（发展成员）无法通过本接口自助注册。

**POST /api/auth/register-dev** — 发展成员注册（`/dev` 入口专用）
```json
{ "account":"dev1","password":"123456","name":"李四","gender":1,
  "institute":"软件所","grade":"研一","campus":0,"instrument":"二胡" }
```
- 强制写入 `job=3`（发展成员）、`isManager=0`、`managerJob=0`、`isMaster=0`、`isOrchestraMember=0`；`section` 默认 `10`（无声部）
- 密码少于 6 位返回 `400`；账号/姓名重复返回 `409`
- 成功：`201 { success:true, personalId, name, token }`

**POST /api/auth/login** — 登录（支持账号或姓名）
```json
{ "account":"test", "password":"123456" }
```
- `account` 字段可填**登录账号**或**姓名（用户名）**；也可改用 `username` 字段，效果相同
- 后端匹配顺序：先按 `account` 精确匹配（优先），找不到再按 `name` 匹配
- 若存在多个同名用户且密码无法唯一区分，返回 `409 { message:"存在多个同名用户，请使用账号登录" }`
- 成功：`{ success:true, personalId, account, name, matchedBy, token }`
  - `matchedBy`：`"account"` 或 `"name"`，表示本次是按账号还是按姓名匹配
  - token 同时写入 Cookie 与响应体，小程序等外部程序可直接取 `token` 字段
- 失败：`400` 缺字段、`401 { message:"账号/用户名或密码错误" }`

**GET /api/auth/me** — 当前登录用户的**完整个人信息**（不含密码）
```json
{ "success":true, "data":{
  "personalId":"...","account":"...","name":"...","gender":1,
  "institute":"软件所","grade":"博一","campus":0,"section":3,
  "job":0,"isManager":0,"managerJob":0,"instrument":"二胡",
  "isMaster":0,"avatarhash":null,"isOrchestraMember":1 } }
```

**POST /api/auth/logout** — 退出（清除 cookie）

**POST /api/auth/avatar** — 上传头像（multipart/form-data，字段 `avatar`，jpg/png/gif/webp ≤5MB）

**GET /api/auth/avatar** — 获取**当前登录用户**自己的头像（图片流，需带登录 Cookie；无头像返回 404）

**GET /api/persons/:personalId/avatar** — 按 personalId 获取**任意用户**的头像（**公开，无需登录**，供小程序/外部程序在成员列表中展示头像；无头像返回 404）

**PUT /api/auth/profile** — 修改个人信息（本人，可含 name/gender/institute/grade/campus/section/job/instrument 等字段）

---

### 4.2 成员 `/api/persons`

**GET /api/persons** — 列表
参数：`name`(模糊) `section` `campus` `isManager` `isMaster` `job` `page` `limit`(默认 50)
- **默认排除发展成员（`job=3`）**，以免与正式成员混在一起；传 `job=3` 可单独获取发展成员列表

**GET /api/persons/stats** — 统计（总数/男女/声部/校区分布，供大屏）；**不含发展成员**

**GET /api/persons/search?q=姓名或ID** — 搜索（用于预约参与者选择），返回 `[{personalId,name,isOrchestraMember}]`

**GET /api/persons/:personalId** — 单个详情

**POST /api/persons** — 新增（管理员任意；声部长仅本声部；普通成员 403）
```json
{ "name":"李四","gender":0,"campus":0,"section":3,"job":0,... }
```

**PUT /api/persons/:personalId** — 更新（管理员任意；声部长仅本声部成员且不可转调其他声部）
- **`job` / `isManager` / `managerJob` 仅管理员可修改**：声部长提交与当前值不同的角色值返回 `403 { message:"仅管理员可修改职位/管理身份" }`（传入与当前值相同则忽略）

**DELETE /api/persons/:personalId** — 删除（管理员任意；声部长仅本声部）

---

### 4.3 文章 `/api/articles`（增删改仅管理员）

**GET /api/articles** — 列表
参数：`type`(0/1/2) `title` `dateFrom` `dateTo` `page` `limit`(默认20)

**GET /api/articles/latest** — 各类型最新一条，返回 `{ data:{ 0:..., 1:..., 2:... } }`

**GET /api/articles/:id** — 详情

**POST /api/articles** — 新增（管理员）
```json
{ "type":0,"title":"排练通知","content":"...","startTime":"2026-08-01T19:00",
  "endTime":"2026-08-01T21:00","location":"39.9,116.3" }
```
`type=0/1` 为活动（可设起止时间与打卡地点），`type=2` 为新闻。

> **时间（startTime/endTime）时区约定**：后端会统一把传入时间规范化为「北京时间（Asia/Shanghai, UTC+8）」存储。兼容多种输入格式：无时区 `2026-08-01T19:00` / `2026-08-01T19:00:00`、带偏移 `2026-08-01T19:00:00+08:00`、UTC `2026-08-01T11:00:00.000Z`（会自动 +8 转成北京 19:00）。非法时间返回 `400 时间格式不正确`。无论小程序发送哪种格式，都能正确对齐用户设置的北京时间。

**PUT /api/articles/:id** — 更新（管理员）
**DELETE /api/articles/:id** — 删除（管理员）
**POST /api/articles/upload-image** — 上传图片（multipart，字段 `image`，≤10MB），返回 `{url}`
**POST /api/articles/upload-file** — 上传附件（multipart，字段 `file`，≤50MB），返回 `{filename,originalName,size,url}`

---

### 4.4 出勤 `/api/attendance`

**GET /api/attendance** — 列表
参数：`personalId` `eventId`(纯数字自动转 `ARTICLE_` 前缀) `page` `limit`(默认100)
返回含 `personName`、`personSection`、`eventTitle`。

**POST /api/attendance/lookup** — 按姓名/活动名查找确认
```json
{ "personName":"张三","eventTitle":"排练" }
```
返回 `{ person, event, personOptions, eventOptions }`

**POST /api/attendance** — 新增签到（管理员任意；声部长仅本声部成员；普通成员 403）
```json
{ "personalId":"...","eventId":"ARTICLE_120","title":"活动名","method":0 }
```
`method`：0=报名 1=参加。

**DELETE /api/attendance/:attendanceId** — 删除记录（管理员任意；声部长仅本声部）

**GET /api/attendance/activities** — 可用于统计的活动列表（articles type0/1 + events 合并，按开始时间倒序，取前100）

**GET /api/attendance/dashboard** — 大屏统计
参数：`type`(signup/checkin) `activityId`(可选) `dateFrom` `dateTo`
- 指定活动 → `scope:"activity"`，返回 `{activity,total,sections,members}`
- 不指定活动（时间段）→ `scope:"range"`，返回 `{activityCount,totalTimes,avgPerActivity,sections,top,members}`
- `members` 为全体成员按次数降序明细（含 0 次），`top` 为参与成员前 20（连续名次）

**GET /api/attendance/section-detail** — 声部明细（管理员任意声部；声部长仅本声部；普通成员 403）
参数：`section` `activityId`(可选) `dateFrom` `dateTo`
返回 `{section,sectionName,totalMembers,mode,members:[{rank,personalId,name,signup,checkin}]}`

**GET /api/attendance/export** — 导出 Excel（.xlsx）
参数：`type` `activityId`(可选) `dateFrom` `dateTo`
返回文件流，内容为全体成员 `排名/姓名/用户ID/声部/次数` 降序表。

---

### 4.5 乐谱 `/api/scores`

> **数据规则**：`section` 为逗号分隔的多声部字符串（如 `"胡琴声部,提琴声部"`）；**总谱（isTotal=1）强制无声部**（section 恒为空），分谱可多选声部——后端会在写入时强制保证，杜绝“既是总谱又有声部”。

**GET /api/scores** — 列表（支持 乐谱名 + 声部 联合搜索）
参数：`title`(模糊) `section`(精确匹配多声部中的任一声部，FIND_IN_SET) `isTotal` `page` `limit`(默认50)

**GET /api/scores/export** — 打包下载为 zip
参数（两种用法）：
- `ids=12,34,56` — **只打包勾选的这几份**（前端多选后下载）；无效 ids 返回 400
- `title` `section` `isTotal` — 按搜索条件打包全部（与列表参数一致），**不传 ids 时生效**

返回 `application/zip`；无匹配文件返回 404。
- **zip 内文件命名 = 乐谱名.pdf**（重名自动追加 ` (n)`）
- zip 自身文件名：`乐谱-N份-YYYY-MM-DD.zip`
- 响应头用 `filename="ASCII回退"` + `filename*=UTF-8''...`，保证中文名在各浏览器/微信下正确落盘

**GET /api/scores/:scoreId** — 详情
**GET /api/scores/:scoreId/file** — PDF 文件
- 默认 `inline`（浏览器内预览）
- 加 `?download=1` → `attachment`（强制下载）
- 两种模式的文件名都是 **`乐谱名.pdf`**（Content-Disposition 同时给 ASCII 回退与 UTF-8 名）

**POST /api/scores/upload** — 上传（multipart，**支持一次多文件 / 整个文件夹**）
字段：`files`(多个 PDF，单个≤50MB，一次≤200个) `title`(可选) `isTotal` `sections`(多选，可重复字段；也兼容 `section` 逗号分隔)
- **乐谱名不传时用文件名（去扩展名）作为乐谱名**；同批同标题时自动追加 `(n)` 序号（避开唯一索引 title+isTotal+section）
- **允许上传重复内容的文件**：若内容哈希与库中或本批已上传的重复，存储标识自动追加 `_n`（避开唯一索引 filehash），乐谱名自动追加 `(n)` 区分，均可正常上传/预览/下载/打包
- 前端支持选择文件夹（`webkitdirectory`），自动上传当前目录及子目录下所有 PDF（浏览器端过滤 .pdf）
- 总谱强制无声部；分谱可多声部
- 权限：管理员任意；声部长仅本声部分谱（且只能选本声部）；普通成员 403
- 成功返回 `{createdCount, errors[]}`（真正的异常文件单独列出失败，不影响其他文件）

**PUT /api/scores/:scoreId/file** — 替换 PDF（multipart：`file`，可选同带 `title/isTotal/section`）
**PUT /api/scores/:scoreId** — 更新元信息 `{title,isTotal,section}`（isTotal=1 时 section 强制清空）
**DELETE /api/scores/:scoreId** — 删除（同步删除文件）

---

### 4.5.1 乐谱文件夹 `/api/score-folders`（新增，独立前缀）

> 用于把乐谱归类，方便查找管理。**全部是新增接口，不改动任何既有接口**，小程序端不受影响。
> 权限与「乐谱修改权限」一致：管理员任意；声部长仅**本声部分谱**；浏览是公开的。

**GET /api/score-folders** — 文件夹列表（含每个文件夹的乐谱数）
```json
{ "success":true, "total":292, "uncategorized":289, "data":[
  { "folderId":3, "name":"小提琴分谱", "createdAt":"2026-10-10T10:52:36.000Z",
    "updatedAt":null, "scoreCount":3 } ] }
```
- `total`：乐谱总数；`uncategorized`：未归入任何文件夹的乐谱数

**POST /api/score-folders** — 新建（需管理员/声部长）
```json
{ "name":"小提琴分谱" }
```
- 名称必填、<200 字；**同名返回 409 `已存在同名文件夹`**
- 成功 `201 { success:true, message:"文件夹已创建", data:{ folderId, name } }`

**PUT /api/score-folders/move** — 把乐谱移入/移出文件夹（需管理员/声部长）
```json
{ "scoreIds":[61,62,114], "folderId":3 }     // 移入
{ "scoreIds":[61], "folderId":null }         // 移出到「未分类」
```
- `folderId` 为 `null` / `0` / `""` → 表示「未分类」
- 声部长只能移动**本声部分谱**，否则 `403 { message:"以下乐谱你没有操作权限：…" }`
- 成功：`{ success:true, message:"已将 N 份乐谱移入文件夹", moved:N }`

**PUT /api/score-folders/:folderId** — 重命名 `{name}`（同名 409）
**DELETE /api/score-folders/:folderId** — 删除文件夹
- ⚠️ **只删文件夹，不删乐谱**：其中的乐谱由外键 `ON DELETE SET NULL` 自动回到「未分类」
- 成功：`{ success:true, message:"文件夹已删除，其中 N 份乐谱已移回“未分类”" }`

**既有接口的追加参数（向后兼容，不传即保持原行为）**

| 接口 | 新增可选参数 |
|---|---|
| `GET /api/scores` | `folderId`：不传=全部；`0`=仅未分类；`>0`=仅该文件夹。响应每行新增 `folderId` 字段 |
| `GET /api/scores/export` | 同上（仅在**不传** `ids` 时生效） |

---

### 4.6 后勤 `/api/logistics`（所有登录用户可管理）

**GET /api/logistics** — 列表
参数：`name` `campus` `isPublic` `belongsToId` `page` `limit`(默认50)
返回含 `ownerName`。

**GET /api/logistics/:itemId** — 详情
**GET /api/logistics/:itemId/image** — 图片流

**POST /api/logistics** — 新增
```json
{ "name":"谱架","campus":0,"address":"排练厅","isPublic":1,"belongsToId":null }
```

**POST /api/logistics/upload** — 新增（multipart：`image`(≤20MB) + 各字段）
**PUT /api/logistics/:itemId** — 更新 `{name,campus,address,isPublic,belongsToId}`
**DELETE /api/logistics/:itemId** — 删除（同步删除图片）

---

### 4.7 活动 `/api/events`（旧活动表）

**GET /api/events** — 列表
参数：`page` `limit` `title` `status`(ongoing/ended/upcoming)

**GET /api/events/ongoing** — 进行中且设置了打卡地点的活动（events + articles 合并，用于打卡页）
返回 `[{id,title,startTime,endTime,location,source}]`

**GET /api/events/:id** — 详情
**POST /api/events** — 新增 `{title,startTime,endTime,appendix,location}`
**PUT /api/events/:id** — 更新
**DELETE /api/events/:id** — 删除

---

### 4.8 打卡 `/api/checkin`

**POST /api/checkin** — 活动打卡
```json
{ "eventId":"ARTICLE_120","userLat":39.9,"userLng":116.3 }
```
校验：活动进行中、已设地点、距打卡点 ≤100 米。成功返回 `{distance,eventTitle}`。
已打卡（method=1）返回 409；超出距离返回 403 并附 `distance`。

> **报名与打卡是两条独立记录**：`method=0`（报名）与 `method=1`（打卡，即出勤）可同时存在。
> 打卡**不会删除**报名记录；「我的报名」与报名统计不受影响。

> **打卡地点（location）容错**：后端解析活动 `location` 时兼容多种格式——纯坐标 `"纬度,经度"`、含历史后缀 `"纬度,经度|地点名"`（取 `|` 前坐标）、以及全角逗号 `"纬度，经度"`。旧数据无需修改即可正常打卡。建议新写入的数据统一存纯坐标 `"纬度,经度"`。

**GET /api/checkin/history** — 当前用户打卡历史（method=1 的记录，含活动时间与地点）

---

### 4.9 报名 `/api/register`

**GET /api/register/next-event** — 下一个可报名的活动（未结束的最近一个排练/演出通知），返回 `{data:{articleId,type,title,content,startTime,endTime,registered}}`；未登录返回 `data:null`。

**POST /api/register/event/:articleId** — 报名（写入 attendance，method=0；重复报名 409）

**GET /api/register/my** — 我的报名列表（含活动类型/时间）

**DELETE /api/register/event/:articleId** — 取消报名（仅未结束活动可取消）

---

### 4.10 琴房 `/api/rooms`

**GET /api/rooms** — 琴房列表
参数：`campus`
**POST /api/rooms** — 新增 `{roomId,campus,name,description}`

---

### 4.11 预约 `/api/reservations`

**GET /api/reservations** — 某琴房某日期范围预约
参数：`roomId`(必填) `dateFrom` `dateTo`
返回 `[{id,roomId,bookerId,date,startTime,endTime,participants:[{personalId,name}],usePiano,acceptCoPractice,bookerName,createdAt}]`

**POST /api/reservations** — 创建（需登录）
```json
{ "roomId":"雁栖湖琴房","date":"2026-08-05","startTime":"10:00","endTime":"11:00",
  "participants":["PMRxxx"], "usePiano":false, "acceptCoPractice":true, "roomPassword":"8912" }
```
规则：07:00–22:30、结束>开始、不跨天、≤6 人；主预约人自动加入 participants。

**重叠预约规则（2026-10-21）**：同一琴房、同一日期时间重叠时，设新预约（或修改后的预约）为 A、已存在的重叠预约为 B，仅当以下两种情形允许共存：
1. A 不使用钢琴，且 **A 与 B 都接受他人合练**；
2. A 使用钢琴，但 B 不使用钢琴，且 **A 与 B 都接受他人合练**。

否则返回 `409 { success:false, message:"无法预约：<具体原因>" }`（修改时文案为 `无法修改：...`），原因包括：
- `您选择了「不接受他人合练」，但该时间段已有预约（姓名 时间）`
- `该时间段与 姓名（时间） 的预约重叠，对方选择了「不接受他人合练」`
- `该时间段与 姓名（时间） 的预约重叠，对方正在使用钢琴，钢琴不能同时使用`

> 存在多个重叠预约时，需与**每一个**都满足上述条件；管理员/琴房负责人同样遵守该规则。
- **只能预约本周（服务器本地时区的周一至周日）且不早于今天的日期**，其他日期返回 `400 { message:"只能预约本周的琴房（YYYY-MM-DD ~ YYYY-MM-DD），且不能预约已过去的日期" }`
- `usePiano`：是否使用琴房钢琴，默认 `false`
- `acceptCoPractice`：是否接受他人合练，默认 `true`

> **发展成员（`job=3`）必须额外传 `roomPassword`**（琴房负责人设置的四位数字）：
> - 未传 → `400 { success:false, message:"请输入预约密码", needPassword:true }`
> - 错误 → `403 { success:false, message:"预约密码错误，请联系琴房负责人获得预约密码", needPassword:true }`
> - 普通成员/管理员/琴房负责人预约**无需**密码

**GET /api/reservations/password** — 查看当前预约密码（仅琴房负责人/管理员，其他 403）\
返回 `{ success:true, data:{ password:"8912" } }`

**PUT /api/reservations/password** — 修改预约密码（仅琴房负责人/管理员）
```json
{ "password":"5678" }
```
- **必须是 4 位数字**（正则 `^\d{4}$`），否则 `400 { message:"预约密码必须是 4 位数字" }`
- 成功后返回 `{ success:true, message:"预约密码已更新", data:{password:"5678"} }`

**GET /api/reservations/:id** — 详情
**PUT /api/reservations/:id** — 修改（管理员/琴房负责人可改任意；其他用户仅主预约人；普通用户进行中仅可改结束时间）
**DELETE /api/reservations/:id** — 取消（管理员/琴房负责人可取消任意；其他用户仅主预约人，已结束不可取消）

---

### 4.12 地理编码 `/api/geocode`

**GET /api/geocode/search?q=地名** — 返回 `{data:[{name,lat,lng,type}]}`（最多8条）

---

### 4.13 健康检查

**GET /api/health** — `{ success:true, message:'Orchestra API is running', time }`（可用于小程序探测服务连通性）

---

### 4.15 乐器徽章 `/api/instruments`（公开，无需登录）

> 目录 `backend/instruments/*.png`（项目根下的 `instruments/`）存放乐器徽章图片。用户上传乐器中文名时，返回对应徽章图片。公开接口，无需登录，适合小程序直接引用。

**GET /api/instruments/badge?name=二胡** — 返回徽章图片（302 重定向到 `/instruments/<规范名>.png`，供 `<img src>` 直接引用）
- 未匹配返回 `404`
- **支持多乐器**：`name` 里可用分隔符分开多个乐器；默认取第 1 个匹配，可用 `index`（从 0 开始）指定
```json
// 302 → Location: /instruments/%E8%83%A1%E7%90%B4.png
// GET /api/instruments/badge?name=钢琴；大提琴&index=1 → /instruments/大提琴.png
```

**GET /api/instruments/badge-info?name=二胡** — 返回映射信息 JSON（推荐小程序先查此接口判断是否匹配）

> **多乐器分隔符**（可混用）：中文分号 `；`、英文分号 `;`、中文逗号 `，`、英文逗号 `,`、顿号 `、`、空格（含全角空格）
> 例：`二胡; 中胡`、`钢琴；大提琴`、`古筝;大阮`、`二胡,中胡`、`二胡 中胡`
> 整串优先匹配（如 `中 胡` 会整体识别为「中胡」而不是拆成两个字）。

```json
// 单乐器
{ "success":true, "matched":true, "input":"二胡", "count":1,
  "badge":"胡琴", "badges":["胡琴"], "url":"/instruments/%E8%83%A1%E7%90%B4.png",
  "urls":["/instruments/%E8%83%A1%E7%90%B4.png"],
  "items":[{ "input":"二胡", "badge":"胡琴", "url":"..." }],
  "unmatched":[],
  "fullUrl":"/api/instruments/badge?name=%E4%BA%8C%E8%83%A1" }

// 多乐器（钢琴；大提琴）
{ "success":true, "matched":true, "input":"钢琴；大提琴", "count":2,
  "badges":["钢琴","大提琴"],
  "urls":["/instruments/%E9%92%A2%E7%90%B4.png","/instruments/%E5%A4%A7%E6%8F%90%E7%90%B4.png"],
  "items":[{ "input":"钢琴", "badge":"钢琴", "url":"..." },{ "input":"大提琴", "badge":"大提琴", "url":"..." }],
  "unmatched":[],
  "badge":"钢琴", "url":"/instruments/%E9%92%A2%E7%90%B4.png" }
```
- `badges`/`urls`：全部匹配到的规范名与图片地址（去重、保序）
- `items`：逐项明细（`input` → `badge`）
- `unmatched`：未能匹配的片段（如 `大提琴;贝斯` → `["贝斯"]`），便于提示用户
- 兼容旧用法：`badge`/`url` 仍返回第 1 个匹配

未匹配：`{ "success":false, "matched":false, "input":"未知", "count":0, "badges":[], "urls":[], "unmatched":["未知"], "message":"未找到乐器「未知」对应的徽章" }`

**GET /api/instruments/list** — 全部可用规范徽章名列表 `{ success:true, data:["上低音号","中提琴",...] }`

**GET /api/instruments/badges?name=二胡&name=竹笛** — 批量解析（`name` 参数可重复；每一项本身也支持多乐器分隔符）
- 列表页一次拿多人的徽章，避免逐行发请求
```json
{ "success":true, "data":[
  { "input":"二胡; 中胡", "matched":true, "badges":["胡琴"], "urls":["/instruments/%E8%83%A1%E7%90%B4.png"], "unmatched":[] },
  { "input":"大提琴;贝斯", "matched":true, "badges":["大提琴","低音提琴"], "urls":["...","..."], "unmatched":[] },
  { "input":"古代编钟", "matched":false, "badges":[], "urls":[], "unmatched":["古代编钟"] }
]}
```

**名称映射规则：**
1. `二胡 / 高胡 / 中胡 / 京胡 / 板胡` → `胡琴`
2. `竹笛 / 曲笛 / 梆笛 / 新笛 / 洞箫 / 萧 / 箫 / 笛子 / 笛` → `笛箫`
3. `贝斯 / 贝司 / 低音贝司 / 低音贝斯 / 倍低音提琴 / 低音提琴` → `低音提琴`
4. `大管 / 巴松` → `大管`
5. `高音笙 / 中音笙 / 低音笙 / 笙` → `笙`
6. `萨克斯` → `次中音萨克斯`（仅输入「萨克斯」时）
7. 其余名称若与 `instruments/` 目录中某图片同名则直接匹配（如 琵琶/古筝/钢琴/小提琴/唢呐/长笛/单簧管…）；否则不匹配（`badge-info` 列入 `unmatched`，`badge` 返回 404）

**静态图片地址：** `/instruments/<规范名>.png`（如 `/instruments/胡琴.png`），需对中文做 URL 编码。

---

### 4.16 乐器资料（指法/音位图）`/api/fingering`（公开，无需登录）

> 数据来自项目根目录 `fingering/index.json`，图片位于 `fingering/mobile/<id>/`（1080px 宽手机竖图）与 `fingering/original/<id>/`（完整参考原图）。静态资源前缀为 `/fingering-assets`，例如 `/fingering-assets/mobile/05/01.jpg`。

**GET /api/fingering** — 乐器列表（含分组）
```json
{ "success":true,
  "data":[ { "id":"05","name":"二胡","group":"huqin","groupLabel":"胡琴",
             "status":"reference_collected","statusLabel":"已收录",
             "description":"常见二胡 D4–A4 定弦…",
             "cover":"/fingering-assets/mobile/05/01.jpg",
             "imageCount":8,"originalCount":8 } ],
  "groups":[ {"key":"strings","label":"西洋弦乐"}, … ],
  "notice":"资料来自公开教材…仅供乐团内部学习参考",
  "updated":"2026-10-29" }
```

**GET /api/fingering/:id** — 单个乐器详情
```json
{ "success":true, "data": {
  "id":"05","name":"二胡","group":"huqin","groupLabel":"胡琴",
  "status":"reference_collected","statusLabel":"已收录",
  "description":"…","license":"原图版权归原作者…",
  "images":[ { "url":"/fingering-assets/mobile/05/01.jpg",
               "title":"二胡 · D调上把位","subtitle":"…",
               "width":1080,"height":2175,"kind":"原图排版" } ],
  "originals":[ { "url":"/fingering-assets/original/05/orig_1.png",
                  "filename":"erhu_12.png","width":1080,"height":512 } ],
  "sources":[ { "publisher":"搜狐","url":"https://…" } ] } }
```
- 未找到返回 `404 { success:false, message:"未找到该乐器资料" }`
- `status` 取值：`reference_collected`（已收录）、`derived_supplement`（整理补充）、`typeset_from_source`（重新制图）、`needs_instrument_confirmation`（名称待确认）、`partial_range`（部分音域）
- 部分乐器原始资料不完整，请以 `description` 与图片内说明为准

---

### 4.14 排练记录 `/api/rehearsals`（仅学生指挥 managerJob=6）

> 权限：所有接口仅**学生指挥**（`managerJob=6`）可用；其他角色返回 403，未登录返回 401。支持 Cookie 与 `Authorization: Bearer <token>` 两种认证。

**GET /api/rehearsals** — 排练记录列表（按排练日期倒序）
返回：
```json
{ "success":true, "data":[
  { "id":1, "eventId":"ARTICLE_127", "eventTitle":"暑期合练", "recordDate":"2026-07-20",
    "content":"……", "createdBy":"PMSxxx", "creatorName":"秦雪晴",
    "createdAt":"2026-08-17T11:06:30.000Z", "updatedAt":"2026-08-17T11:06:30.000Z" } ] }
```

**GET /api/rehearsals/events** — 可记录的排练活动（已结束的排练通知/演出，按开始时间倒序，按标题去重，最多100条）
返回：`{ "success":true, "data":[{ "eventId":"ARTICLE_131", "title":"测试打卡", "startTime":"...", "endTime":"..." }] }`

**POST /api/rehearsals** — 为某次排练记录排练要点
请求体：`{ "eventId":"ARTICLE_127", "content":"本次排练要点……" }`
- `eventTitle` 与 `recordDate` 由后端根据活动自动带出；活动不存在返回 404；content 为空返回 400
返回：`{ "success":true, "message":"排练要点已记录", "id":1 }`

**PUT /api/rehearsals/:id** — 编辑排练要点
请求体：`{ "content":"更新后的要点" }`（可选 `eventId` 更换关联活动）；记录不存在返回 404
返回：`{ "success":true, "message":"排练要点已更新" }`

**DELETE /api/rehearsals/:id** — 删除排练要点
返回：`{ "success":true, "message":"已删除" }`；记录不存在返回 404

---

## 五、数据大屏数据 API（供外部大屏 / 小程序展示）

> 除特别注明外均为**公开接口，无需登录**，可直接用 GET 调用，适合投屏大屏、小程序图表等场景。

### 5.1 成员数据大屏

**GET /api/persons/stats**
返回：
```json
{ "success":true, "data":{
  "total": 18,
  "gender": { "male":10, "female":8 },
  "sections": [ { "key":0, "name":"民族管乐", "count":7 } ],
  "campuses": [ { "key":0, "name":"中关村校区", "count":9 } ] } }
```

### 5.2 出勤数据大屏

**GET /api/attendance/activities** — 统计可选的活动列表
返回 `[{ id, title, startTime, endTime }]`（articles type0/1 + events 合并，按开始时间倒序，取前100）

**GET /api/attendance/dashboard** — 核心统计
参数：
- `type`：`signup`=报名（method=0）| `checkin`=出勤/打卡（method=1）
- `activityId`：可选，指定某活动 → 活动模式（`scope=activity`）
- `dateFrom` `dateTo`：可选，不指定活动时按时间段汇总（`scope=range`）

**活动模式**返回：
```json
{ "scope":"activity",
  "activity": { "id":"ARTICLE_120","title":"夏季专场音乐会彩排","startTime":"...","endTime":"..." },
  "total": 11,
  "sections": [ { "name":"民族管乐","count":6,"totalMembers":7,"pct":86 } ],
  "members": [ { "rank":1,"personalId":"PMRxxx","name":"张三","section":"民族管乐","count":1 } ] }
```
**时间段模式**返回：
```json
{ "scope":"range","dateFrom":"2026-07-01","dateTo":"2026-08-01",
  "activityCount":10,"totalTimes":66,"avgPerActivity":6.6,
  "sections": [ { "name":"民族管乐","times":31,"avg":3.1,"totalMembers":7,"pct":44 } ],
  "top": [ { "rank":1,"personalId":"PMRxxx","name":"张三","section":"民族管乐","count":6 } ],
  "members": [ { "rank":2,"personalId":"PMRxxx","name":"李四","section":"胡琴","count":5 } ] }
```
字段说明：`sections`=各声部汇总；`top`=参与成员排行（连续名次，并列同名次不跳号，最多20）；`members`=全体成员按次数降序（含 0 次，供导出/明细用）。

**GET /api/attendance/section-detail** — 声部成员明细（**需登录**：管理员任意声部，声部长仅本声部，普通成员 403）
参数：`section` `activityId`(可选) `dateFrom` `dateTo`
返回 `{ section, sectionName, totalMembers, mode, members:[{rank,personalId,name,signup,checkin}] }`
（signup/checkin：活动模式为 1/0，时间段模式为次数）

**GET /api/attendance/export** — 导出 Excel（.xlsx 文件流，公开）
参数：`type` `activityId`(可选) `dateFrom` `dateTo`
内容：全体成员 `排名/姓名/用户ID/声部/次数` 按次数降序（活动模式含未参加者=0，时间段模式含0次成员）。

---

## 六、外部程序对接示例（伪代码）

```
1. 登录拿 token（Cookie 与 Bearer 均可）：
   POST /api/auth/login  {"account":"test","password":"123456"}
   → 响应体直接返回 token，保存后可用作 Bearer

2. 查询进行中活动：
   GET /api/events/ongoing   (带 Cookie: token=... 或 Authorization: Bearer <token>)

3. 打卡：
   POST /api/checkin  {"eventId":"ARTICLE_120","userLat":39.9,"userLng":116.3}

4. 我的打卡历史：
   GET /api/checkin/history

5. 排练记录（学生指挥）：
   查看已结束的排练：  GET  /api/rehearsals/events   (Bearer)
   记录排练要点：      POST /api/rehearsals  {"eventId":"ARTICLE_120","content":"要点……"}   (Bearer)
   查看记录列表：      GET  /api/rehearsals          (Bearer)
   编辑要点：          PUT  /api/rehearsals/1  {"content":"更新后要点"}   (Bearer)
   删除要点：          DELETE /api/rehearsals/1      (Bearer)
```

> 注意：所有写操作与个人数据接口都需要携带登录凭证（Cookie 或 `Authorization: Bearer <token>`）；未登录统一返回 401，无权限返回 403。
