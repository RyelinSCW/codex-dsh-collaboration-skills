#!/usr/bin/env python3
"""只读列出 DSH session.v4.jsonl(.zstd) 的失败终态元数据。

用法：python dsh_errors.py <session.v4.jsonl|session.v4.jsonl.zstd> [--after-line N]
只看顶层 turn/end 的 data.reason.error；--after-line 按解压后的 1 基物理行号
排除前 N 行。每行只报 line/time/turn/status/code/providerRetryAfterMs；
缺失或不合格写“未知”。不输出 message、requestId、调用参数、源行或异常原文。
退出码：0=有记录；3=未发现可核失败终态（未知）；2=用法或读取错；4=缺 zstandard。
"""
import argparse, io, json, math, re, sys
from contextlib import contextmanager
from pathlib import Path

UNKNOWN = "未知"
NO_FAILURE = "未发现可核失败终态：未知（attempt 不构成终态）"
SAFE_CODE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$")
SAFE_TIME = re.compile(r"^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})?$")

class MissingDependency(Exception): pass  # zstd 文件所需可选模块无法导入
class BadLine(Exception): pass  # 只带 1 基行号，绝不保留坏行内容

def num(value):  # 只显示有限 JSON 数值；bool 和字符串→未知
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return UNKNOWN
    return str(value) if isinstance(value, int) or math.isfinite(value) else UNKNOWN

def show_time(value):  # 数值时间原样显示；也接受安全 ISO 串
    return value if isinstance(value, str) and SAFE_TIME.fullmatch(value) else num(value)

def show_status(value):  # 只把 100..599 的整数当作数值 HTTP status
    ok = isinstance(value, int) and not isinstance(value, bool) and 100 <= value <= 599
    return str(value) if ok else UNKNOWN

def show_code(value):  # 短错误码仅取结构化 code：≤64 字符，无空白杂字符
    return value if isinstance(value, str) and SAFE_CODE.fullmatch(value) else UNKNOWN

def line_record(line_no, obj):  # 仅顶层 turn/end 且有非 null data.reason.error
    if not isinstance(obj, dict) or obj.get("type") != "turn/end":
        return None
    data = obj.get("data") if isinstance(obj.get("data"), dict) else {}
    reason = data.get("reason") if isinstance(data.get("reason"), dict) else {}
    error = reason.get("error")
    if error is None:
        return None
    error = error if isinstance(error, dict) else {}  # 非对象也不回显原文
    return (
        f"line={line_no} time={show_time(obj.get('time'))} "
        f"turn={num(data.get('turn'))} status={show_status(error.get('status'))} "
        f"code={show_code(error.get('code'))} "
        f"providerRetryAfterMs={num(error.get('providerRetryAfterMs'))}"
    )

def records(stream, after_line):  # 逐行解析，每物理行至多一条，不跨行去重或猜测
    for line_no, raw in enumerate(stream, 1):
        if line_no <= after_line or not raw.strip():
            continue
        try:
            obj = json.loads(raw)
        except json.JSONDecodeError:
            raise BadLine(str(line_no)) from None
        record = line_record(line_no, obj)
        if record is not None:
            yield record

@contextmanager
def open_lines(path):  # 只打开传入路径；仅 .zstd 才按需导入 zstandard
    if not path.name.endswith(".zstd"):
        with path.open("r", encoding="utf-8-sig", newline="") as stream:
            yield stream
        return
    try:
        import zstandard as zstd
    except ImportError:
        raise MissingDependency from None
    with path.open("rb") as raw:
        with zstd.ZstdDecompressor().stream_reader(raw) as reader:
            with io.TextIOWrapper(reader, encoding="utf-8-sig", newline="") as stream:
                yield stream

def fail(message, code=2):  # 只印自制简短错误，绝不打印异常原文
    print(message, file=sys.stderr)
    return code

def main(argv=None):
    parser = argparse.ArgumentParser(description="只读提取 turn/end 失败终态元数据，不输出原文")
    parser.add_argument("path")
    parser.add_argument("--after-line", type=int, default=0, metavar="N")
    args = parser.parse_args(argv)
    if args.after_line < 0: parser.error("--after-line 必须是非负整数")
    path = Path(args.path)
    try:
        if not path.is_file():
            return fail("错误：输入路径不存在或不是文件")
        with open_lines(path) as stream:
            results = list(records(stream, args.after_line))
    except MissingDependency: return fail("错误：缺少依赖 zstandard，无法读取 .zstd", 4)
    except BadLine as exc: return fail(f"错误：第 {exc} 行不是有效 JSON")
    except UnicodeError: return fail("错误：输入不是有效 UTF-8")
    except OSError: return fail("错误：无法读取输入文件")
    except Exception: return fail("错误：无法读取或解压输入文件")
    if results:
        print("\n".join(results))
        return 0
    print(NO_FAILURE)
    return 3

if __name__ == "__main__":
    raise SystemExit(main())
