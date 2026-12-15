from __future__ import annotations

import json
import socket
import unittest
from discovery import DISCOVERY_PORT, DiscoveryServer, PROTOCOL_NAME


class DiscoveryServerTests(unittest.TestCase):
    def setUp(self) -> None:
        self.server = DiscoveryServer("127.0.0.1", 0, 8765).start()
        self.client = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.client.settimeout(0.5)

    def tearDown(self) -> None:
        self.client.close()
        self.server.close()

    def request(self, payload: bytes) -> dict[str, object]:
        self.client.sendto(payload, ("127.0.0.1", self.server.port))
        data, sender = self.client.recvfrom(512)
        self.assertEqual(sender[0], "127.0.0.1")
        self.assertEqual(sender[1], self.server.port)
        return json.loads(data.decode("utf-8"))

    def test_discovery_returns_only_public_service_location(self) -> None:
        response = self.request(
            json.dumps(
                {"app": PROTOCOL_NAME, "action": "discover", "version": 1}
            ).encode("utf-8")
        )
        self.assertEqual(
            response,
            {
                "app": "music-remote",
                "action": "announce",
                "version": 1,
                "port": 8765,
                "name": socket.gethostname(),
            },
        )
        self.assertTrue(response["name"])
        self.assertNotIn("token", response)
        self.assertNotIn("pairing_code", response)

    def test_ignores_invalid_requests_and_oversized_payloads(self) -> None:
        invalid_payloads = [
            b"not-json",
            json.dumps({"app": "other", "action": "discover", "version": 1}).encode(),
            json.dumps({"app": "music-remote", "action": "discover", "version": 2}).encode(),
            b"x" * 600,
        ]
        for payload in invalid_payloads:
            with self.subTest(payload=payload[:40]):
                self.client.sendto(payload, ("127.0.0.1", self.server.port))
                with self.assertRaises(TimeoutError):
                    self.client.recvfrom(512)

    def test_default_port_matches_documentation(self) -> None:
        self.assertEqual(DISCOVERY_PORT, 45454)


if __name__ == "__main__":
    unittest.main()
