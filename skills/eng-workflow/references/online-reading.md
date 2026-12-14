# 在线阅读方案（Online Reading）

> 文档要"支持在线阅读"。三条路线：应用内嵌、独立静态站点、托管平台。可组合使用；共同前提是 Markdown 是唯一真源，站点是生成物。

## 路线 A：应用内嵌帮助中心 / 版本中心（推荐默认）

适合：项目已有 Web 后台/前端，希望用户在使用中直接看文档。

**原理**：Markdown 源文件放在应用源码目录（或构建期从 `docs/` 复制过来），用 `import.meta.glob` 在构建期打包为字符串，运行时用 markdown-it 渲染。版本中心按同款模式读取 `docs/versions/`。

**关键代码（Vue/Vite 例）**：
```ts
// config.ts —— 章节元数据，顺序即用户旅程顺序
export interface HelpDocMeta { id: string; tag: string; title: string; file: string }
export const HELP_DOCS: HelpDocMeta[] = [
  { id: 'intro', tag: '简介', title: '系统是什么', file: 'intro.md' },
  { id: 'ch01-start', tag: '第1章', title: '开始使用', file: 'ch01-start.md' },
  // ...
]
```
```ts
// HelpView.vue —— 构建期打包 md
import MarkdownIt from 'markdown-it'
const rawModules = import.meta.glob('./docs/*.md', {
  query: '?raw', import: 'default', eager: true,
}) as Record<string, string>
const md = new MarkdownIt({ html: true, linkify: true })
// 给表格 etc 加 class，便于 scoped 之外的全局样式命中
const renderedHtml = computed(() => md.render(rawModules[`./docs/${current.value.file}`] ?? ''))
```

**部署要点**：
- 路由加入白名单（可免登录公开帮助）；截图放 `public/`，nginx 静态命中。
- 构建期读 `docs/versions/` 生成版本中心，**不提供在线编辑、不动态生成**，避免与仓库双真源。
- 优点：零额外服务、随应用一起发布、用户触达最佳。缺点：只服务本项目用户，不适合对外知识库。

## 路线 B：独立静态文档站（docs-as-code）

适合：想要独立的文档门户、搜索、版本切换、对外发布。

| 工具 | 技术栈 | 优势 | 适用 |
|------|--------|------|------|
| **VitePress** | Vue + Vite | 构建最快（~5s/100页）、产物最小、Lighthouse 95+ | Vue 项目、追求轻量快速 |
| **MkDocs Material** | Python | 配置简单、离线文档强、主题成熟 | Python/运维项目、工程手册 |
| **Docusaurus** | React + MDX | 原生多版本、插件生态最大、i18n 完善 | 大型多版本产品文档 |
| Astro Starlight | Astro | 内容优先、性能导向 | 追求性能与扩展 |

**选型建议**：单版本 + Vue 生态 → VitePress；多版本并行维护 → Docusaurus；Python/运维团队 → MkDocs Material。全部产出静态 HTML，nginx/Caddy 直接托管，可在反代层加 Basic Auth / OIDC 做访问控制。

**落地步骤**：
1. 在 `docs-site/` 建站点，配置侧边栏直接指向 `../docs/` 下的 Markdown（或用软链/构建期复制）。
2. 按 Diátaxis 四象限组织导航：教程（上手）、操作指南（how-to）、参考（config/接口）、概念（架构/PRD）。
3. CI 加 `docs.yml`：PR 时构建校验链接，push main 时发布到静态托管。
4. 保持"文档与代码同仓"，站点配置随代码版本走。

## 路线 C：托管知识库平台（飞书 / Notion / 语雀 / Confluence）

见 `references/knowledge-base.md`。适合跨团队、非技术同事阅读、需要评论与权限管理。

## 组合方案（推荐）

- **内嵌 `/help` + `/releases`**：服务终端用户，随应用发布。
- **独立文档站**（可选）：服务研发与外部，从同一 `docs/` 生成。
- **飞书/Notion 知识库**（可选）：服务跨团队协作，单向同步生成物。
- 三者同源，均从 `docs/` 派生，禁止在平台侧直接改造成第二真源。

## Diátaxis 映射（组织导航时套用）

| 象限 | 用户目标 | 对应本项目文档 |
|------|---------|---------------|
| 教程 Tutorial | 学习导向，带新手走一遍 | help/intro、ch01-start、运行指南 |
| 操作指南 How-to | 目标导向，解决具体任务 | help/各章、cicd/发布手册、config/说明 |
| 参考 Reference | 信息导向，查精确事实 | design/接口与数据库、config/清单、API 文档 |
| 概念 Explanation | 理解导向，讲 why | prd/、architecture/ADR、design/取舍章节 |
