from __future__ import annotations

import json
import socket
import threading
from typing import Any


DISCOVERY_PORT = 45454
PROTOCOL_NAME = "music-remote"
PROTOCOL_VERSION = 1
MAX_DATAGRAM_SIZE = 512


def _is_discovery_request(data: bytes) -> bool:
    try:
        message: Any = json.loads(data.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return False
    return (
        isinstance(message, dict)
        and message.get("app") == PROTOCOL_NAME
        and message.get("action") == "discover"
        and message.get("version") == PROTOCOL_VERSION
    )


def get_ipv4_addresses() -> list[str]:
    """Return local IPv4 addresses without requiring an internet connection."""
    addresses: list[str] = []
    try:
        results = socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)
    except OSError:
        results = []
    for result in results:
        address = result[4][0]
        if address.startswith("169.254.") or address in addresses:
            continue
        if address.startswith("127."):
            addresses.append(address)
        else:
            addresses.insert(0, address)
    return addresses


class DiscoveryServer:
    """Answer small, versioned discovery requests without exposing credentials."""

    def __init__(self, host: str, port: int, http_port: int) -> None:
        if not 1 <= http_port <= 65535:
            raise ValueError("HTTP 端口必须在 1–65535 之间")
        self.host = host
        self.port = port
        self.http_port = http_port
        self._socket: socket.socket | None = None
        self._thread: threading.Thread | None = None
        self._stopping = threading.Event()

    def start(self) -> DiscoveryServer:
        if self._thread is not None:
            raise RuntimeError("自动发现服务已经启动")
        udp_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            udp_socket.bind((self.host, self.port))
            udp_socket.settimeout(0.5)
        except Exception:
            udp_socket.close()
            raise
        self.port = udp_socket.getsockname()[1]
        self._socket = udp_socket
        self._thread = threading.Thread(
            target=self._serve,
            name="music-remote-discovery",
            daemon=True,
        )
        self._thread.start()
        return self

    def _serve(self) -> None:
        udp_socket = self._socket
        if udp_socket is None:
            return
        while not self._stopping.is_set():
            try:
                data, sender = udp_socket.recvfrom(MAX_DATAGRAM_SIZE)
            except TimeoutError:
                continue
            except OSError:
                break
            if not _is_discovery_request(data):
                continue
            response = json.dumps(
                {
                    "app": PROTOCOL_NAME,
                    "action": "announce",
                    "version": PROTOCOL_VERSION,
                    "port": self.http_port,
                    "name": socket.gethostname(),
                },
                separators=(",", ":"),
            ).encode("utf-8")
            try:
                udp_socket.sendto(response, sender)
            except OSError:
                if self._stopping.is_set():
                    break

    def close(self) -> None:
        self._stopping.set()
        udp_socket, self._socket = self._socket, None
        if udp_socket is not None:
            udp_socket.close()
        thread, self._thread = self._thread, None
        if thread is not None and thread is not threading.current_thread():
            thread.join(timeout=2)

    def __enter__(self) -> DiscoveryServer:
        return self.start()

    def __exit__(self, *_: object) -> None:
        self.close()
