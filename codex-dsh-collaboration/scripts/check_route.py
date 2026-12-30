#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""REV20-S（R2 v2）：只读核对 Codex 子代理 rollout 的模型/档位路由元数据。
用法：python check_route.py <executor|supervisor|writer> <父UUID> <子UUID>
只接受 $CODEX_HOME（缺省 ~/.codex）下 sessions/YYYY/MM/DD/rollout-*-<子UUID>.jsonl
的唯一精确文件；只检查顶层 session_meta/turn_context 指定字段，不输出正文。
"""

import json
import os
import sys
import uuid
from pathlib import Path

# 角色 -> (model, effort) 硬要求；未知角色按用法错误处理。
ROLE_RULES = {"executor": ("gpt-6.2-sol", "high"),
              "supervisor": ("gpt-6.1-terra", "high"),
              "writer": ("gpt-6.1-terra", "high")}
USAGE = "用法：python check_route.py <executor|supervisor|writer> <父UUID> <子UUID>"

class Reject(Exception):
    """自拟简短拒绝语；不携带会话正文或底层异常文本。"""

def canon(value):
    """UUID 合法则返回规范小写形式，否则返回 None。"""
    try:
        return str(uuid.UUID(value)) if isinstance(value, str) else None
    except (ValueError, AttributeError, TypeError):
        return None

def dig(value, *keys):
    """安全读取嵌套字段；任一层缺失或不是对象时返回 None。"""
    for key in keys:
        value = value.get(key) if isinstance(value, dict) else None
    return value

def find_rollout(home: Path, child: str) -> Path:
    """只查 sessions/YYYY/MM/DD 的精确后缀文件，必须恰有一个。"""
    dates = "[0-9][0-9][0-9][0-9]/[0-9][0-9]/[0-9][0-9]"
    hits = [p for p in home.glob("sessions/{}/rollout-*-{}.jsonl".format(dates, child)) if p.is_file()]
    if len(hits) != 1:
        raise Reject("会话文件不唯一（匹配 {} 个）".format(len(hits)))
    return hits[0]

def read_jsonl(path: Path):
    """逐行产出 (1-based 行号, JSON 对象)，不把整份文件载入内存。"""
    with path.open("r", encoding="utf-8", newline="") as handle:
        for number, raw in enumerate(handle, 1):
            if not raw.strip(): continue
            try:
                record = json.loads(raw)
            except json.JSONDecodeError as error:
                raise Reject("第 {} 行 JSON 无效".format(number)) from error
            if not isinstance(record, dict):
                raise Reject("第 {} 行不是 JSON 对象".format(number))
            yield number, record

def verify(path: Path, role: str, parent: str, child: str) -> int:
    """核对所有可见回合并返回回合数；重复元数据优先按继承歧义拒绝。"""
    model, effort = ROLE_RULES[role]
    meta, meta_count, turns, bad = None, 0, 0, None
    for number, record in read_jsonl(path):
        kind = record.get("type")
        if kind == "session_meta":
            meta_count += 1
            meta = meta or record  # 只处理指定元数据字段，不触碰可能含正文的历史。
        elif kind == "turn_context":
            turns += 1
            payload = record.get("payload")
            if (not isinstance(payload, dict)
                    or payload.get("model") != model
                    or payload.get("effort") != effort):
                bad = bad or number
    # 多条 session_meta 常见于继承父历史：先报元数据歧义，不归因为模型错误。
    if meta_count > 1: raise Reject("元数据不唯一，可能继承父历史，需宿主另核模型档位")
    if meta is None: raise Reject("缺少 session_meta")
    if turns == 0: raise Reject("无回合（缺少 turn_context）")
    if bad is not None: raise Reject("第 {} 行模型或档位不符（要求 {}/{}）".format(bad, model, effort))
    if canon(dig(meta, "payload", "id")) != child:
        raise Reject("session_meta.payload.id 与子UUID不符")
    parent_keys = ("payload", "source", "subagent", "thread_spawn", "parent_thread_id")
    if canon(dig(meta, *parent_keys)) != parent:
        raise Reject("父子不符：parent_thread_id 与父UUID不符")
    return turns

def main(argv=None) -> int:
    """CLI：0=通过，1=核验/读错失败，2=用法错误。"""
    args = list(sys.argv[1:] if argv is None else argv)
    if len(args) != 3 or args[0] not in ROLE_RULES:
        print(USAGE, file=sys.stderr)
        return 2
    role, parent_arg, child_arg = args
    parent, child = canon(parent_arg), canon(child_arg)
    if parent is None or child is None:
        print("不通过：UUID 格式无效", file=sys.stderr)
        return 2
    try:
        home = Path(os.environ.get("CODEX_HOME") or (Path.home() / ".codex")).expanduser()
        turns = verify(find_rollout(home, child), role, parent, child)
    except Reject as error:
        print("不通过：" + str(error), file=sys.stderr)
        return 1
    except Exception:
        # 读错/编码错等也须非零退出；不打印异常原文，避免泄露正文。
        print("不通过：读取或校验时发生未知错误", file=sys.stderr)
        return 1
    model, effort = ROLE_RULES[role]
    print("OK role={} parent={} child={} model={} effort={} turns={}".format(role, parent, child, model, effort, turns))
    return 0

if __name__ == "__main__":
    sys.exit(main())
