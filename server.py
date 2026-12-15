from __future__ import annotations

import argparse
import hmac
import json
import mimetypes
import os
import secrets
import socket
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from discovery import DISCOVERY_PORT, DiscoveryServer, get_ipv4_addresses
from media_control import ACTIONS, create_backend


ROOT = Path(__file__).resolve().parent
WEB_ROOT = ROOT / "web"
STATIC_FILES = {
    "/": WEB_ROOT / "index.html",
    "/index.html": WEB_ROOT / "index.html",
    "/app.js": WEB_ROOT / "app.js",
    "/styles.css": WEB_ROOT / "styles.css",
    "/manifest.webmanifest": WEB_ROOT / "manifest.webmanifest",
    "/icon.svg": WEB_ROOT / "icon.svg",
    "/assets/logos/kugou.png": WEB_ROOT / "assets" / "logos" / "kugou.png",
    "/assets/logos/qqmusic.png": WEB_ROOT / "assets" / "logos" / "qqmusic.png",
    "/assets/logos/netease.png": WEB_ROOT / "assets" / "logos" / "netease.png",
    "/assets/logos/app-icon-192.png": WEB_ROOT / "assets" / "logos" / "app-icon-192.png",
    "/assets/logos/app-icon-512.png": WEB_ROOT / "assets" / "logos" / "app-icon-512.png",
}


def credentials_path() -> Path:
    local_app_data = os.environ.get("LOCALAPPDATA")
    base = Path(local_app_data) if local_app_data else Path.home() / "AppData" / "Local"
    return base / "MusicRemote" / "credentials.json"


def load_or_create_credentials(path: Path | None = None) -> tuple[str, str]:
    """Keep pairing credentials stable so reboots do not force re-pairing."""
    target = path or credentials_path()
    try:
        data = json.loads(target.read_text(encoding="utf-8"))
        token = data.get("token")
        pairing_code = data.get("pairing_code")
        if (
            isinstance(token, str)
            and token
            and isinstance(pairing_code, str)
            and len(pairing_code) == 6
            and pairing_code.isdigit()
        ):
            return token, pairing_code
    except (OSError, ValueError, AttributeError):
        pass

    token = secrets.token_urlsafe(32)
    pairing_code = f"{secrets.randbelow(900000) + 100000:06d}"
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_suffix(".tmp")
    temporary.write_text(
        json.dumps(
            {"token": token, "pairing_code": pairing_code},
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    temporary.replace(target)
    try:
        target.chmod(0o600)
    except OSError:
        pass
    return token, pairing_code


class RemoteServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True

    def __init__(
        self,
        address: tuple[str, int],
        backend: object,
        token: str,
        pairing_code: str,
    ) -> None:
        super().__init__(address, RemoteHandler)
        self.backend = backend
        self.token = token
        self.pairing_code = pairing_code
        self.control_lock = threading.Lock()
        self.pair_lock = threading.Lock()
        self.last_control_at = 0.0
        self.pair_attempts: dict[str, list[float]] = {}


class RemoteHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server: RemoteServer

    def log_message(self, format: str, *args: object) -> None:
        return

    def _send_bytes(
        self,
        status: int,
        body: bytes,
        content_type: str,
        cache_control: str = "no-store",
    ) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", cache_control)
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, status: int, payload: dict[str, object]) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(status, body, "application/json; charset=utf-8")

    def _read_json(self) -> dict[str, object]:
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0 or length > 2048:
            raise ValueError("请求内容为空或过大")
        raw = self.rfile.read(length)
        data = json.loads(raw.decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("请求内容必须是 JSON 对象")
        return data

    def _authorized(self) -> bool:
        header = self.headers.get("Authorization", "")
        return hmac.compare_digest(header, f"Bearer {self.server.token}")

    def _pair_allowed(self, client_ip: str) -> bool:
        now = time.monotonic()
        with self.server.pair_lock:
            attempts = [
                stamp for stamp in self.server.pair_attempts.get(client_ip, [])
                if now - stamp < 60
            ]
            if len(attempts) >= 5:
                self.server.pair_attempts[client_ip] = attempts
                return False
            attempts.append(now)
            self.server.pair_attempts[client_ip] = attempts
            return True

    def _control_allowed(self) -> bool:
        with self.server.control_lock:
            now = time.monotonic()
            if now - self.server.last_control_at < 0.25:
                return False
            self.server.last_control_at = now
            return True

    def do_GET(self) -> None:
        path = urlsplit(self.path).path

        if path == "/api/health":
            self._send_json(
                200,
                {"ok": True, "backend": self.server.backend.name, "name": socket.gethostname()},
            )
            return

        if path == "/api/status":
            if not self._authorized():
                self._send_json(401, {"ok": False, "message": "未配对或配对已失效。"})
                return
            player_id = parse_qs(urlsplit(self.path).query).get("player", [None])[0]
            self._send_json(200, self.server.backend.status(player_id))
            return

        static_path = STATIC_FILES.get(path)
        if static_path is None:
            self._send_json(404, {"ok": False, "message": "页面不存在。"})
            return

        try:
            file_path = static_path.resolve()
            file_path.relative_to(WEB_ROOT.resolve())
            body = file_path.read_bytes()
        except (OSError, ValueError):
            self._send_json(404, {"ok": False, "message": "文件不存在。"})
            return

        content_type = mimetypes.guess_type(file_path.name)[0] or "application/octet-stream"
        if file_path.suffix == ".webmanifest":
            content_type = "application/manifest+json"
        if file_path.suffix == ".svg":
            content_type = "image/svg+xml"
        self._send_bytes(200, body, content_type, cache_control="no-cache")

    def do_POST(self) -> None:
        path = urlsplit(self.path).path

        if path == "/api/pair":
            if not self._pair_allowed(self.client_address[0]):
                self._send_json(429, {"ok": False, "message": "尝试次数过多，请一分钟后重试。"})
                return
            try:
                data = self._read_json()
            except (ValueError, json.JSONDecodeError):
                self._send_json(400, {"ok": False, "message": "请求格式错误。"})
                return

            code = str(data.get("code", ""))
            if not hmac.compare_digest(code, self.server.pairing_code):
                self._send_json(401, {"ok": False, "message": "配对码不正确。"})
                return

            self._send_json(200, {"ok": True, "token": self.server.token})
            return

        if path == "/api/control":
            if not self._authorized():
                self._send_json(401, {"ok": False, "message": "未配对或配对已失效。"})
                return
            try:
                data = self._read_json()
            except (ValueError, json.JSONDecodeError):
                self._send_json(400, {"ok": False, "message": "请求格式错误。"})
                return

            action = str(data.get("action", ""))
            if action not in ACTIONS:
                self._send_json(400, {"ok": False, "message": "不支持的操作。"})
                return
            if not self._control_allowed():
                self._send_json(429, {"ok": False, "message": "操作太快，请稍后再试。"})
                return

            player_id = data.get("player")
            result = self.server.backend.control(action, str(player_id) if player_id else None)
            self._send_json(200 if result.get("ok") else 409, result)
            return

        self._send_json(404, {"ok": False, "message": "接口不存在。"})


def get_lan_ip() -> str:
    """通过 UDP 路由探测本机局域网 IP，不实际发送数据。"""
    probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        probe.connect(("8.8.8.8", 80))
        return probe.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        probe.close()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="手机局域网遥控酷狗、QQ 音乐和网易云音乐")
    parser.add_argument("--host", default="0.0.0.0", help="监听地址，默认 0.0.0.0")
    parser.add_argument("--port", type=int, default=8765, help="监听端口，默认 8765")
    parser.add_argument(
        "--backend",
        choices=("auto", "smtc", "media-keys"),
        default="auto",
        help="控制后端，默认 auto",
    )
    parser.add_argument("--check", action="store_true", help="只检测当前媒体状态后退出")
    parser.add_argument(
        "--player",
        choices=("kugou", "qq", "netease"),
        help="指定 --check 要检测的播放器，默认自动选择",
    )
    parser.add_argument(
        "--no-discovery",
        action="store_true",
        help="关闭局域网 UDP 自动发现",
    )
    parser.add_argument(
        "--print-credentials",
        action="store_true",
        help="打印当前配对码后退出",
    )
    return parser.parse_args()


def main() -> int:
    if sys.stdout is None:
        log_path = credentials_path().parent / "server.log"
        log_path.parent.mkdir(parents=True, exist_ok=True)
        sys.stdout = sys.stderr = log_path.open("a", encoding="utf-8")

    args = parse_args()
    if args.print_credentials:
        _, pairing_code = load_or_create_credentials()
        print(pairing_code)
        return 0

    backend = create_backend(args.backend)

    if args.check:
        print(json.dumps(backend.status(args.player), ensure_ascii=False, indent=2))
        close = getattr(backend, "close", None)
        if close:
            close()
        return 0

    token, pairing_code = load_or_create_credentials()
    server = RemoteServer((args.host, args.port), backend, token, pairing_code)
    host = server.server_address[0]
    port = server.server_address[1]
    access_hosts = get_ipv4_addresses() if host == "0.0.0.0" else [host]
    access_host = access_hosts[0] if access_hosts else get_lan_ip()

    discovery: DiscoveryServer | None = None
    if host == "0.0.0.0" and not args.no_discovery:
        try:
            discovery = DiscoveryServer("0.0.0.0", DISCOVERY_PORT, port).start()
        except OSError as error:
            print(f"自动发现不可用（{error}）；手机端仍可手动输入地址。")

    print("=" * 52)
    print("音乐遥控器已启动")
    print("支持播放器：酷狗音乐 / QQ音乐 / 网易云音乐")
    print(f"控制后端：{backend.name}")
    print(f"手机访问地址：http://{access_host}:{port}")
    print(f"配对码：{pairing_code}")
    print("=" * 52)
    print("1. 手机与电脑连接同一个可互通的局域网。")
    print("2. 打开安卓 App 会自动发现电脑；浏览器用户可打开上面的地址。")
    print("3. 输入配对码；服务重启后 Token 仍有效，无需重新配对。")
    print("首次运行若弹出防火墙提示，请允许“专用网络”。")
    print("=" * 52)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n正在停止服务...")
    finally:
        if discovery is not None:
            discovery.close()
        server.server_close()
        close = getattr(backend, "close", None)
        if close:
            close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
