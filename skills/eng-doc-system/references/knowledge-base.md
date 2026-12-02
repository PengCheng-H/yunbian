# 知识库集成（飞书 / Notion / 语雀 / Confluence）

> 目标：把 `docs/` 里的 Markdown 沉淀到团队知识库，服务跨职能协作。核心铁律：**知识库是生成物，仓库是源，单向同步、全量覆盖、不双向 diff**。

## 一、可行性结论

可以集成，且行业里成熟做法有三类：

1. **平台 CLI / MCP**（最省事）：飞书 CLI、飞书文档 MCP（`feishu_upload_markdown` / `feishu_get_document` / `feishu_update_document`）支持一句话把本地 Markdown 上传到云文档或知识库，含 Front Matter、callout、代码块、任务列表等转换与冲突检测。
2. **开放 API + 自建脚本**（最可控）：飞书 Wiki v2 API 创建空间/节点 + 文档 Block API 写入，适合纳入 CI 做自动化。
3. **平台原生导入**：语雀/Notion/Confluence 支持 Markdown 导入或 Git 同步，适合一次性迁移 + 手动维护。

## 二、飞书 Wiki v2 API 实战要点（踩坑清单）

Base URL：`https://open.feishu.cn/open-apis/wiki/v2`，认证 `Authorization: Bearer ${tenant_access_token}`。

1. **创建节点必须传 `node_type: "origin"`**，否则 400：
```bash
curl -X POST "https://open.feishu.cn/open-apis/wiki/v2/spaces/{space_id}/nodes" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"obj_type":"docx","node_type":"origin","parent_node_token":"xxx","title":"文档标题"}'
```
2. **权限穿透**：知识库空间创建后机器人默认无权维护。解决办法——建一个包含机器人的群组，在知识库【设置】里把该群加为管理员，机器人通过群组身份获得操作权。否则写入会 403。
3. **写入用 Block API**：知识库文档权限继承自空间，普通文档写入接口可能 403。流程：Markdown → 调飞书 markdown 转 block API → 按返回数据的排序字段**重新排序**（返回列表默认无序）→ 批量插入 children 接口。
4. **图片上传**：`parent_node` 要填 wiki node token 而非 document_id，否则 `relation mismatch`；上传拿 `file_token` 再创建图片块。
5. **Token 管理**：`tenant_access_token` 缓存，提前 5 分钟刷新；遇 401 强制刷新后仅重试一次。
6. **`obj_type` 取值**：doc / sheet / mindnote / bitable / file / docx。

## 三、同步策略（重要）

- **单向**：仓库 → 知识库。禁止在飞书里改完再回写仓库。
- **全量覆盖**：把知识库表格/文档当作生成物，整表覆盖；不做双向 diff。注意字段缩减时旧尾部行可能残留（`csv-put` 只覆盖不删除），需定期人工清行。
- **触发时机**：A 级改动才推送（表结构/接口/大功能）；B/C 级不推。
- **可推送内容**：配置清单、数据库表结构清单、PRD 索引、版本时间线、接口清单。敏感信息（凭证、`.env`）绝不推送。
- **留痕**：同步脚本输出"推送了哪些文档/时间/commit"，记入 `docs/cicd/04-发布记录.md` 或单独同步日志。

## 四、参考项目的实证做法

参考项目里有一个零依赖 Node 脚本（`scripts/db-doc/sync-db-doc.mjs`），做法值得直接复用：
- **事实源**：后端 DB 目录的建表语句 + 增量迁移（代码）。
- **语义源**：一个单独的元数据文件（中文名/描述/枚举引用）。
- **生成物**：CSV，通过 `node sync-db-doc.mjs --push` 全量同步到飞书表格（URL 从环境变量读，带默认值）。
- 解析建表语句时按括号配平截取表体，避免 CHECK/FOREIGN KEY 内嵌括号截断；schema 先于 migrate 解析，避免幂等补建覆盖已注册表。
- 脚本头部明确写"飞书表格是生成物，全量覆盖，不做双向 diff"。

这套模式的通用化版本就是本 skill 的 `scripts/sync_feishu.py`。

## 五、其它平台速览

| 平台 | 集成方式 | 注意 |
|------|---------|------|
| **飞书** | Wiki v2 + Block API 或 CLI/MCP | 权限穿透需群组授权；Markdown→Block 要重排序 |
| **Notion** | 官方 API，Markdown→blocks；或数据库页面当索引 | API 限流较严，注意重试；无内置 wiki 层级 |
| **语雀** | Markdown 导入 / Git 同步 | 适合一次性迁移，后续手动维护或自写同步 |
| **Confluence** | REST API / markdown 插件 | 企业内部权限模型完善，适合合规场景 |
| **GitBook / Read the Docs** | 直接读 Git 仓库 Markdown | 天然 docs-as-code，适合对外产品文档 |

## 六、落地建议（给用户的决策话术）

- 团队日常在飞书 → 接飞书知识库，用 CLI/MCP 或同步脚本，A 级改动推送。
- 主要面向外部用户 → 独立文档站（VitePress/MkDocs）+ 应用内 `/help`。
- 两者都要 → 同源 `docs/`，站点与知识库都是生成物，禁止平台侧二次编辑。
- 无论哪种，先把仓库里的 `docs/` 和单一真源跑顺，再接平台；否则会把混乱同步到知识库。
