#!/usr/bin/env python3
"""
飞书知识库单向同步脚本骨架（零第三方依赖，Python 3.9+）。

原则：仓库是源，知识库是生成物，单向全量覆盖，绝不双向 diff。
凭证从环境变量读取，不入仓库、不打印。

用法：
  export FEISHU_APP_ID=... FEISHU_APP_SECRET=... FEISHU_SPACE_ID=...
  python3 sync_feishu.py --check            # 只检查配置与待同步文件，不发请求
  python3 sync_feishu.py --dry-run          # 打印将要创建的节点（不发请求）
  python3 sync_feishu.py --push             # 真实创建/更新节点

说明：本脚本给出 token 获取、节点创建的最小可用骨架。
      Markdown→Block 转换需按飞书 API 返回的 block 排序字段重排后再批量插入，
      详见 skill 的 references/knowledge-base.md「踩坑清单」。
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

BASE = "https://open.feishu.cn/open-apis"


def env(name: str) -> str:
    value = os.environ.get(name, "")
    if not value:
        print(f"ERROR: missing env var {name}", file=sys.stderr)
    return value


def post_json(url: str, payload: dict, token: str | None = None) -> dict:
    data = json.dumps(payload).encode("utf-8")
    headers = {"Content-Type": "application/json; charset=utf-8"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method="POST")
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def get_token(app_id: str, app_secret: str) -> str:
    result = post_json(
        f"{BASE}/auth/v3/tenant_access_token/internal",
        {"app_id": app_id, "app_secret": app_secret},
    )
    if result.get("code") != 0:
        raise RuntimeError(f"token error: {result}")
    return result["tenant_access_token"]  # 缓存并提前 5 分钟刷新（生产用法）


def collect_docs(docs_root: Path) -> list[Path]:
    return sorted(p for p in docs_root.rglob("*.md") if p.is_file())


def create_node(token: str, space_id: str, title: str, parent: str = "root") -> dict:
    # 关键：node_type 必须是 "origin"，否则 400
    return post_json(
        f"{BASE}/wiki/v2/spaces/{space_id}/nodes",
        {"obj_type": "docx", "node_type": "origin", "parent_node_token": parent, "title": title},
        token,
    )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("docs_root", nargs="?", default="docs", help="local docs directory")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--push", action="store_true")
    args = ap.parse_args()

    docs = Path(args.docs_root).expanduser().resolve()
    if not docs.is_dir():
        print(f"ERROR: docs dir not found: {docs}", file=sys.stderr)
        return 2

    files = collect_docs(docs)
    print(f"发现 {len(files)} 个 Markdown 文档（源: {docs}）")

    if args.check:
        print("配置检查:")
        for k in ("FEISHU_APP_ID", "FEISHU_APP_SECRET", "FEISHU_SPACE_ID"):
            print(f"  {k}: {'已设置' if os.environ.get(k) else '未设置'}")
        print("原则确认: 仓库是源 / 知识库是生成物 / 单向全量覆盖 / 不双向 diff")
        return 0

    if args.dry_run or not args.push:
        for p in files:
            print(f"  [DRY] {p.relative_to(docs)} -> 节点标题: {p.stem}")
        print("\n真实推送请加 --push（先确认飞书群组已获知识库管理员权限，否则写入 403）")
        return 0

    app_id = env("FEISHU_APP_ID")
    app_secret = env("FEISHU_APP_SECRET")
    space_id = env("FEISHU_SPACE_ID")
    if not (app_id and app_secret and space_id):
        return 2

    token = get_token(app_id, app_secret)
    created = 0
    for p in files:
        title = p.stem
        # 示例：仅创建节点；正文写入用 Block API（markdown 转 block → 按排序字段重排 → 批量插入）
        res = create_node(token, space_id, title)
        if res.get("code") == 0:
            created += 1
            print(f"  + {title}")
        else:
            print(f"  ! {title}: {res.get('code')} {res.get('msg')}", file=sys.stderr)
    print(f"\n完成：创建/更新 {created}/{len(files)} 个节点。")
    print("注意：正文 Block 写入、图片上传、冲突检测见 references/knowledge-base.md。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
