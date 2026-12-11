#!/usr/bin/env bash
# 单档界面基线采集骨架（需按项目替换浏览器驱动）。
#
# 用法：
#   ./capture.sh --url http://localhost:5173 --viewport 390x844 --tag c-390 \
#                --out docs/assets/baseline --pages pages.txt
#
#   --pages   页面清单文件：每行 `路由<TAB>文件名`，或用 --routes auto 从项目动态取
#   --tag     本档标识（写进 manifest.captures[tag]），一档一个
#
# 设计要点（为什么这么写，见 references/viewport-measurement.md）：
#   1. **视口必须由自动化 API 强制设定**，不用 --window-size（macOS 会钳到 500px）。
#   2. **产出任何产物之前先自证视口**：innerWidth !== 期望值就整档作废。
#   3. 截图与量测同源：同一页面上下文里同时取图与 rect/scrollWidth。
#   4. 一次运行只采一档，结果**合并**进 manifest（同 tag 覆盖，其他档保留）。
#   5. 结束后做落盘自检：missing / orphan 两边都核。
#
# 退出码：0 成功；1 采集失败（视口未生效 / 落盘不一致）；2 参数错误。
set -euo pipefail

URL=""; VIEWPORT="390x844"; TAG=""; OUT="docs/assets/baseline"; PAGES=""
NODE_BIN="${NODE_BIN:-node}"

usage() { sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --url)      [ $# -ge 2 ] || usage; URL="$2"; shift 2 ;;
    --viewport) [ $# -ge 2 ] || usage; VIEWPORT="$2"; shift 2 ;;
    --tag)      [ $# -ge 2 ] || usage; TAG="$2"; shift 2 ;;
    --out)      [ $# -ge 2 ] || usage; OUT="$2"; shift 2 ;;
    --pages)    [ $# -ge 2 ] || usage; PAGES="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "error: 未知参数 $1" >&2; usage ;;
  esac
done

[ -n "$URL" ] || { echo "error: 缺 --url" >&2; exit 2; }
[ -n "$TAG" ] || { echo "error: 缺 --tag（一档一个标识，用于 manifest 合并）" >&2; exit 2; }
[ -n "$PAGES" ] || { echo "error: 缺 --pages（页面清单；不要手抄路由，从源码生成）" >&2; exit 2; }
[ -f "$PAGES" ] || { echo "error: 页面清单不存在: $PAGES" >&2; exit 2; }

# 解析视口
W="${VIEWPORT%x*}"; H="${VIEWPORT#*x}"
case "$W$H" in (*[!0-9]*) echo "error: --viewport 必须是 WxH，如 390x844" >&2; exit 2 ;; esac

mkdir -p "$OUT"

echo "== 采集前自检 =="
# 服务没起来就截图，截到的是错误页，而它会被当成"页面长这样"存进基线
if ! curl -sfI --max-time 5 "$URL" >/dev/null 2>&1; then
  echo "error: 目标不可访问: ${URL}（服务没起来时别截，截到的是错误页）" >&2
  exit 1
fi
echo "  目标可访问: $URL"

COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
echo "  提交: $COMMIT"

# ---- 实际采集：交给 node（Playwright）。这里给的是**可验证的骨架**，
#      项目需确认 playwright 已装；若无，脚本明确失败而不是偷偷降级到
#      --window-size —— 降级会 reintroduce 量测事故。 ----
if ! "$NODE_BIN" -e "require('playwright')" >/dev/null 2>&1; then
  echo "error: 未找到 playwright。请先安装（npm i -D playwright && npx playwright install chromium）。" >&2
  echo "       本脚本刻意**不降级**到 chrome --window-size —— 那会把视口钳到 500px，量测作废。" >&2
  exit 1
fi

CAPTURE_JS="$(mktemp -t capture.XXXXXX.js)"
trap 'rm -f "$CAPTURE_JS"' EXIT

cat > "$CAPTURE_JS" <<'JS'
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const [url, wStr, hStr, tag, out, pagesFile, commit] = process.argv.slice(2);
const EXPECTED_W = parseInt(wStr, 10);
const EXPECTED_H = parseInt(hStr, 10);

(async () => {
  const browser = await chromium.launch();
  // 视口必须在 newContext 里设，这是唯一可靠手段
  const context = await browser.newContext({
    viewport: { width: EXPECTED_W, height: EXPECTED_H },
    deviceScaleFactor: 3,
  });
  const page = await context.newPage();

  // 页面清单：每行 `<路径或完整 URL>` [TAB] `<文件名>`。
  //
  // **不要在脚本里用 url + '/#' + route 拼地址**：那只对 hash 路由的项目成立；
  // 对多页站点它会把 `/page.html` 变成 `/#/page.html`，采到的是**另一个页面**
  // （通常是空白首页），而"没有溢出"也就成了真的——只是采错了页。
  // 这类错误比崩溃更贵：结果看起来完全正常。因此地址由清单给出，脚本只负责取。
  //
  // 支持两种写法：
  //   /page.html                      相对路径，自动拼上 --url 的 origin
  //   http://host/page.html           完整 URL，原样使用
  const base = url.replace(/\/+$/, '');
  const pages = fs.readFileSync(pagesFile, 'utf8')
    .split('\n')
    .map(l => l.trim())
    .filter(l => l && !l.startsWith('#'))
    .map(l => {
      const parts = l.split(/\t|\s{2,}/);
      const spec = parts[0];
      const target = /^https?:\/\//.test(spec) ? spec : base + (spec.startsWith('/') ? '' : '/') + spec;
      // 文件名兜底：去掉前导非字母数字，避免生成 `-page.png` 这种以连字符开头的名字
      const fallback = spec.replace(/^https?:\/\/[^/]+/, '').replace(/[^a-zA-Z0-9]+/g, '-').replace(/^-+|-+$/g, '');
      return { spec, target, name: parts[1] || fallback || 'page' };
    });

  const dir = path.join(out, tag);
  fs.mkdirSync(dir, { recursive: true });

  const capture = { viewport: { width: EXPECTED_W, height: EXPECTED_H, dpr: 3 }, capturedAt: new Date().toISOString(), pages: [] };

  for (const p of pages) {
    const target = p.target;
    await page.goto(target, { waitUntil: 'networkidle', timeout: 30000 });

    // ---- 规矩二：产出产物之前先自证视口 ----
    const innerWidth = await page.evaluate(() => window.innerWidth);
    if (innerWidth !== EXPECTED_W) {
      throw new Error(`视口未生效：期望 ${EXPECTED_W}，实际 ${innerWidth}。整档作废，不产出任何图。`);
    }

    // ---- 规矩三：图与数同源 ----
    const metrics = await page.evaluate(() => {
      const de = document.documentElement;
      const overflowEls = [...document.querySelectorAll('*')]
        .map(n => { const r = n.getBoundingClientRect(); return { n, r }; })
        .filter(({ r }) => r.width > 0 && r.right > window.innerWidth + 0.5)
        .slice(0, 20)
        .map(({ n, r }) => ({
          sel: n.tagName.toLowerCase() + (n.className && typeof n.className === 'string' ? '.' + n.className.trim().split(/\s+/).join('.') : ''),
          right: Math.round(r.right),
        }));
      return {
        innerWidth: window.innerWidth,
        docScrollWidth: de.scrollWidth,
        docClientWidth: de.clientWidth,
        docOverflow: Math.max(0, de.scrollWidth - window.innerWidth),
        overflowEls,
      };
    });

    // 重定向判定：用实际 location 与**期望地址**比对，不猜 hash 形态。
    // 未登录被重定向到登录页 = 有效基线（记录"未登录看到什么"），不是采集失败。
    const redirected = await page.evaluate(() => location.href);

    const file = path.join(tag, p.name + '.png');
    await page.screenshot({ path: path.join(out, file), fullPage: false });

    // 滚到底再拍一截（长页面不用 fullPage：fixed 元素会被重复绘制、懒加载区是空白）
    await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
    await page.waitForTimeout(600);
    const fileBottom = path.join(tag, p.name + '.bottom.png');
    await page.screenshot({ path: path.join(out, fileBottom), fullPage: false });
    await page.evaluate(() => window.scrollTo(0, 0));

    capture.pages.push({
      spec: p.spec,
      url: target,
      landedUrl: redirected,       // 实际落地的地址（与 url 不同 = 被重定向）
      file,
      fileBottom,
      ...metrics,
    });
    console.log(`  ✓ ${p.spec} -> ${file}`);
  }

  // ---- 合并写 manifest：同 tag 覆盖，其他档保留 ----
  const manifestPath = path.join(out, 'manifest.json');
  let m = { tool: 'playwright', captures: {} };
  if (fs.existsSync(manifestPath)) {
    try {
      const prev = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
      if (prev && typeof prev === 'object') m = { ...prev, captures: prev.captures || {} };
    } catch (e) {
      // 坏文件必须报出来：静默覆盖会无声丢掉之前所有档的记录
      console.error(`!! manifest 解析失败（${e.message}），本档仍会写入，但历史档可能已丢失，请检查 ${manifestPath}`);
    }
  }
  m.tool = 'playwright';
  m.commit = commit;
  m.captures = m.captures || {};
  m.captures[tag] = capture;
  m.updatedAt = new Date().toISOString();
  m.limitation = m.limitation || {
    deviceSwitch: '一次运行只采一档视口；多档需分别运行后合并（本脚本已按 tag 合并）。',
    authState: '基线锁住的是当次运行时的登录态；未登录重定向已记录 redirected 字段。',
  };
  fs.writeFileSync(manifestPath, JSON.stringify(m, null, 2));

  await browser.close();

  // ---- 落盘自检：missing 与 orphan 两边都核 ----
  const onDisk = new Set();
  for (const d of fs.readdirSync(out, { withFileTypes: true })) {
    if (d.isDirectory()) {
      for (const f of fs.readdirSync(path.join(out, d.name))) {
        if (f.endsWith('.png')) onDisk.add(d.name + '/' + f);
      }
    }
  }
  const inManifest = new Set(capture.pages.flatMap(p => [p.file, p.fileBottom].filter(Boolean)));
  const missing = [...inManifest].filter(f => !onDisk.has(f));
  const orphan = [...onDisk].filter(f => !inManifest.has(f));

  console.log('');
  console.log(`== 落盘自检 ==`);
  console.log(`  missing（登记了但没写盘）: ${missing.length}`);
  if (missing.length) console.log('    ' + missing.join('\n    '));
  console.log(`  orphan（写了盘但没登记）:  ${orphan.length}`);
  if (orphan.length) console.log('    ' + orphan.join('\n    '));

  if (missing.length) { process.exit(1); }
})().catch(e => { console.error('error: ' + e.message); process.exit(1); });
JS

echo ""
echo "== 采集（视口 ${W}x${H}，tag=${TAG}）=="
"$NODE_BIN" "$CAPTURE_JS" "$URL" "$W" "$H" "$TAG" "$OUT" "$PAGES" "$COMMIT"

echo ""
echo "完成。manifest: $OUT/manifest.json"
echo "提示：本档采完请用另一档 --viewport 重跑，脚本会合并进同一份 manifest，不会覆盖本档。"