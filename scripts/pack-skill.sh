#!/usr/bin/env bash
# 把**单个 skill** 打成可上传的 zip 包——给那些按「一个 skill 一张卡片」上架的
# 市场用（Trae 插件市场、腾讯 SkillHub 等），它们不接受整仓 clone。
#
# 与 portable.sh 的分工（别混）：
#   portable.sh        → 摊平成**单文件**，给不支持目录结构的宿主读（.windsurfrules 等）
#   pack-skill.sh      → 保持**目录结构**压成 zip，给市场做**上传包**
# 前者是"换形态让宿主读得懂"，后者是"换个信封让市场收得下"。两者都不是 install.sh。
#
# 用法：
#   ./scripts/pack-skill.sh <skill-name|all>          # → ./pack-out/<name>-<version>.zip
#   ./scripts/pack-skill.sh <name> --out <目录>        # 指定输出目录
#   ./scripts/pack-skill.sh <name> --dry-run           # 只列将要打进包的文件，不生成
#
# 退出码：0 成功／1 校验不通过（缺必备文件、版本号与 VERSION 不符）／2 参数或源错误。
#
# **包里必须有的东西，以及为什么**：
#   SKILL.md          宿主发现 skill 的唯一入口，缺了包就是废的
#   README.md         市场卡片的正文来源，缺了用户点进去看到空白（本仓库 v1.1.47 起强制）
#   VERSION           版本可核对；市场审核靠它判断你传的是不是新版
#   LICENSE           很多市场要求随包附协议；缺失会被打回或产生授权歧义
#   references/       方法论本体，缺了 skill 只剩一个壳
#   assets/ scripts/  模板与脚本，缺了用户照 SKILL.md 做会找不到东西
#
# **不打进去的**：目录里的 .DS_Store、__pycache__、*.pyc、pack-out 自身，
# 以及 CHANGELOG.md。前几项是本地噪声，打进去只会让包变大并让审核方怀疑卫生；
# CHANGELOG.md 不进分发包——它是仓库真源（eng-workflow 一份 92KB，≈28k token），
# 变更记录看仓库/Release 页面，不该占用户上下文与包体。
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

TARGET=""
OUT_DIR="$REPO_ROOT/pack-out"
DRY_RUN=0

# 帮助文本 = 文件头的连续注释块（第 2 行起到第一个非注释行为止）。
# 不要写死行号：先前写成 `sed -n '2,30p'`，而注释块实际到 27 行，于是把
# `set -uo pipefail` / `REPO_ROOT=...` 这些源码一起打进帮助里——用户看帮助
# 看见半截脚本，还以为用法说明丢了。范围要跟着注释块走，不跟着行号走。
usage() { awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "${BASH_SOURCE[0]}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --out)
      [ $# -ge 2 ] || { echo "error: --out 需要目录参数" >&2; exit 2; }
      OUT_DIR="$2"; shift 2 ;;
    --out=*)
      OUT_DIR="${1#--out=}"; shift ;;
    --dry-run|--dry)
      DRY_RUN=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    -*)
      echo "error: 未知参数 $1" >&2; exit 2 ;;
    *)
      [ -z "$TARGET" ] || { echo "error: 只能指定一个 skill（或 all）" >&2; exit 2; }
      TARGET="$1"; shift ;;
  esac
done

[ -n "$TARGET" ] || { echo "error: 缺少 skill 名（或 all）" >&2; usage >&2; exit 2; }
[ -d "$SKILLS_DIR" ] || { echo "error: 找不到 skills/ 目录" >&2; exit 2; }

# --out 空值必须当场拒绝，绝不能继续。
# 实测踩过：`--out ""` 一路走到 `zip … /code-review-1.1.0.zip`，
# 也就是往**文件系统根目录**写 —— 幸运的是只读被内核挡下，否则就是
# 在 `/` 里扔文件。空路径在 shell 里会静默退化成「当前目录」，这类
# 参数必须在动文件之前拦住，而不是等 zip 报错后再当作「打包失败」。
[ -n "$OUT_DIR" ] || { echo "error: --out 不能为空" >&2; exit 2; }
case "$OUT_DIR" in
  /) echo "error: --out 不能是根目录 /" >&2; exit 2 ;;
esac

# 收集要打的 skill 列表
targets=()
if [ "$TARGET" = "all" ]; then
  while IFS= read -r d; do targets+=("$(basename "$d")"); done < <(find "$SKILLS_DIR" -mindepth 1 -maxdepth 1 -type d | sort)
else
  [ -d "$SKILLS_DIR/$TARGET" ] || {
    echo "error: 不存在 skills/$TARGET" >&2
    # 打错名字时把可选项列出来，否则用户得自己去 ls 目录（Write 时代最常见的摩擦）
    printf '可用: ' >&2
    find "$SKILLS_DIR" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort | tr '\n' ' ' >&2
    echo "" >&2
    exit 2
  }
  targets=("$TARGET")
fi

# 打包时要排除的噪声（find -prune 用）
# CHANGELOG.md 也在此列：它是仓库真源，不进分发包（详见文件头）。
EXCLUDES=(.DS_Store __pycache__ "*.pyc" "*.pyo" "*.log" CHANGELOG.md)

pack_one() {
  local name="$1"
  local d="$SKILLS_DIR/$name"

  # 必备文件体检——缺任何一个都不该生成包，否则传上去被打回时更难查
  local missing=()
  for f in SKILL.md README.md VERSION LICENSE; do
    [ -f "$d/$f" ] || missing+=("$f")
  done
  [ -d "$d/references" ] || missing+=("references/")
  if [ "${#missing[@]}" -gt 0 ]; then
    echo "✗ $name: 缺少 ${missing[*]}" >&2
    return 1
  fi

  local ver
  ver="$(tr -d ' \r\n' < "$d/VERSION")"
  [ -n "$ver" ] || { echo "✗ $name: VERSION 为空" >&2; return 1; }

  # frontmatter 的 metadata.version 必须与 VERSION 一致——不一致说明升版漏改一处，
  # 市场审核会按 frontmatter 显示，用户按 VERSION 判断，两边对不上就是双真源。
  local fver
  fver="$(python3 - "$d/SKILL.md" <<'PY'
import re, sys, pathlib
t = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8')
m = re.match(r'^---\n(.*?)\n---', t, re.S)
if not m: print(''); raise SystemExit
mm = re.search(r'^\s+version:\s*(\S+)', m.group(1), re.M)
print(mm.group(1) if mm else '')
PY
)"
  if [ -n "$fver" ] && [ "$fver" != "$ver" ]; then
    echo "✗ $name: VERSION=$ver 但 SKILL.md metadata.version=${fver}（升版漏改一处）" >&2
    return 1
  fi

  # 文件清单：以 skill 目录为根，排除噪声
  local -a files=()
  local find_args=(-mindepth 1 -maxdepth 1)
  while IFS= read -r p; do
    files+=("$(basename "$p")")
  done < <(find "$d" "${find_args[@]}" | sort)

  local filtered=()
  local f base skip
  for f in "${files[@]}"; do
    skip=0
    for ex in "${EXCLUDES[@]}"; do
      case "$f" in $ex) skip=1; break ;; esac
    done
    [ "$skip" -eq 1 ] && continue
    filtered+=("$f")
  done

  if [ "$DRY_RUN" -eq 1 ]; then
    echo "—— ${name}@${ver}（dry-run，共 ${#filtered[@]} 个顶层条目）——"
    for f in "${filtered[@]}"; do
      if [ -d "$d/$f" ]; then
        echo "  $f/ ($(find "$d/$f" -type f | wc -l | tr -d ' ') 个文件)"
      else
        echo "  $f"
      fi
    done
    return 0
  fi

  mkdir -p "$OUT_DIR"
  local zip="$OUT_DIR/${name}-${ver}.zip"
  rm -f "$zip"

  # 在技能母目录里打包，让 zip 顶层就是 <name>/ ——市场解压后直接得到一个技能目录，
  # 不会散落成一堆文件。这是绝大多数市场期望的形态。
  if ! ( cd "$SKILLS_DIR" && \
         zip -qr "$zip" "$name" \
             -x "*/.DS_Store" "*/__pycache__/*" "*.pyc" "*.pyo" "*.log" "$name/CHANGELOG.md" ) ; then
    echo "✗ $name: 打包失败" >&2
    return 1
  fi

  local size
  size="$(du -h "$zip" | awk '{print $1}')"
  echo "✓ $name@$ver → $zip ($size, ${#filtered[@]} 个顶层条目)"
  return 0
}

echo "== 打包 skill =="
fail=0
for t in "${targets[@]}"; do
  pack_one "$t" || fail=$((fail+1))
done

echo ""
if [ "$DRY_RUN" -eq 0 ]; then
  echo "输出目录: $OUT_DIR"
fi
if [ "$fail" -gt 0 ]; then
  echo "失败: $fail 个 skill 未通过体检" >&2
  exit 1
fi
echo "完成：${#targets[@]} 个 skill"
exit 0