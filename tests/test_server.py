from __future__ import annotations

import http.client
import json
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from server import RemoteServer, load_or_create_credentials


class FakeBackend:
    name = "fake"

    def __init__(self) -> None:
        self.actions: list[tuple[str, str | None]] = []
        self.status_players: list[str | None] = []

    def status(self, player_id: str | None = None) -> dict[str, object]:
        self.status_players.append(player_id)
        return {
            "available": True,
            "status": "paused",
            "title": "测试歌曲",
            "artist": "测试歌手",
            "album": "",
            "can_play": True,
            "can_pause": False,
            "can_next": True,
            "can_previous": True,
            "message": "",
            "players": [
                {
                    "id": "kugou",
                    "name": "酷狗音乐",
                    "available": True,
                    "status": "paused",
                    "title": "测试歌曲",
                    "artist": "测试歌手",
                    "can_play": True,
                    "can_pause": False,
                    "can_next": True,
                    "can_previous": True,
                }
            ],
            "selected_player": "kugou",
            "player_name": "酷狗音乐",
            "detected_apps": ["kugou"],
        }

    def control(
        self,
        action: str,
        player_id: str | None = None,
    ) -> dict[str, object]:
        self.actions.append((action, player_id))
        return {"ok": True, "message": "操作已发送。"}


class RemoteServerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.backend = FakeBackend()
        cls.server = RemoteServer(("127.0.0.1", 0), cls.backend, "test-token", "123456")
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.port = cls.server.server_address[1]

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=2)

    def request(
        self,
        method: str,
        path: str,
        payload: dict[str, object] | None = None,
        token: str | None = None,
    ) -> tuple[int, dict[str, object]]:
        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        headers = {"Connection": "close"}
        body = None
        if payload is not None:
            body = json.dumps(payload)
            headers["Content-Type"] = "application/json"
        if token:
            headers["Authorization"] = f"Bearer {token}"
        connection.request(method, path, body=body, headers=headers)
        response = connection.getresponse()
        raw = response.read()
        connection.close()
        return response.status, json.loads(raw.decode("utf-8"))

    def test_health_and_static_page(self) -> None:
        status, data = self.request("GET", "/api/health")
        self.assertEqual(status, 200)
        self.assertEqual(data["backend"], "fake")
        self.assertTrue(data["name"])

        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        connection.request("GET", "/")
        response = connection.getresponse()
        html = response.read().decode("utf-8")
        connection.close()
        self.assertEqual(response.status, 200)
        self.assertIn("音乐遥控器", html)
        self.assertIn('id="coverLogo"', html)
        self.assertNotIn('id="coverImage"', html)

        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        connection.request("GET", "/assets/logos/kugou.png")
        response = connection.getresponse()
        logo = response.read()
        connection.close()
        self.assertEqual(response.status, 200)
        self.assertEqual(response.getheader("Content-Type"), "image/png")
        self.assertTrue(logo.startswith(b"\x89PNG"))

    def test_status_requires_token(self) -> None:
        status, _ = self.request("GET", "/api/status")
        self.assertEqual(status, 401)

    def test_artwork_endpoint_removed(self) -> None:
        status, data = self.request(
            "GET",
            "/api/artwork?player=kugou",
            token="test-token",
        )
        self.assertEqual(status, 404)
        self.assertFalse(data["ok"])

    def test_pairing_and_status(self) -> None:
        status, data = self.request("POST", "/api/pair", {"code": "000000"})
        self.assertEqual(status, 401)

        status, data = self.request("POST", "/api/pair", {"code": "123456"})
        self.assertEqual(status, 200)
        self.assertEqual(data["token"], "test-token")

        status, data = self.request("GET", "/api/status?player=qq", token="test-token")
        self.assertEqual(status, 200)
        self.assertEqual(data["title"], "测试歌曲")
        self.assertEqual(self.backend.status_players[-1], "qq")

    def test_pair_rate_limit_is_atomic(self) -> None:
        self.server.pair_attempts.clear()
        try:
            with ThreadPoolExecutor(max_workers=8) as executor:
                results = list(
                    executor.map(
                        lambda _: self.request("POST", "/api/pair", {"code": "000000"})[0],
                        range(8),
                    )
                )
            self.assertEqual(results.count(401), 5)
            self.assertEqual(results.count(429), 3)
        finally:
            self.server.pair_attempts.clear()

    def test_control_validation_and_action(self) -> None:
        status, _ = self.request(
            "POST",
            "/api/control",
            {"action": "volume"},
            token="test-token",
        )
        self.assertEqual(status, 400)

        status, data = self.request(
            "POST",
            "/api/control",
            {"action": "next", "player": "netease"},
            token="test-token",
        )
        self.assertEqual(status, 200)
        self.assertTrue(data["ok"])
        self.assertEqual(self.backend.actions, [("next", "netease")])


class CredentialTests(unittest.TestCase):
    def test_credentials_survive_restart(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "credentials.json"
            first = load_or_create_credentials(path)
            second = load_or_create_credentials(path)
            self.assertEqual(first, second)
            self.assertEqual(len(first[1]), 6)
            self.assertTrue(first[1].isdigit())


if __name__ == "__main__":
    unittest.main()
