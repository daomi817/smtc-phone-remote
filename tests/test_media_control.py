from __future__ import annotations

import unittest
from types import SimpleNamespace

from media_control import (
    MediaKeyBackend,
    _best_sessions,
    _choose_player,
    detect_player,
)


class FakeSession:
    def __init__(self, app_id: str, status: int) -> None:
        self.source_app_user_model_id = app_id
        self._status = status

    def get_playback_info(self) -> SimpleNamespace:
        return SimpleNamespace(playback_status=self._status)


class MediaControlTests(unittest.TestCase):
    def test_detects_supported_players(self) -> None:
        self.assertEqual(detect_player("kugou"), "kugou")
        self.assertEqual(detect_player("KuGou.exe"), "kugou")
        self.assertEqual(detect_player("QQMusic.exe"), "qq")
        self.assertEqual(detect_player("cloudmusic.exe"), "netease")
        self.assertIsNone(detect_player("Spotify.exe"))

    def test_selects_playing_session_for_each_player(self) -> None:
        sessions = [
            FakeSession("chrome", 4),
            FakeSession("kugou", 5),
            FakeSession("kugou", 4),
            FakeSession("QQMusic.exe", 5),
            FakeSession("cloudmusic.exe", 4),
        ]
        best = _best_sessions(sessions)
        self.assertIs(best["kugou"], sessions[2])
        self.assertIs(best["qq"], sessions[3])
        self.assertIs(best["netease"], sessions[4])

    def test_choose_player_respects_selection_and_auto_playing(self) -> None:
        sessions = [
            FakeSession("kugou", 5),
            FakeSession("QQMusic.exe", 4),
            FakeSession("cloudmusic.exe", 5),
        ]
        best = _best_sessions(sessions)
        self.assertEqual(_choose_player(best, "netease")[0], "netease")
        self.assertEqual(_choose_player(best)[0], "qq")
        self.assertEqual(_choose_player(best, "missing"), (None, None))

    def test_media_key_codes(self) -> None:
        backend = MediaKeyBackend()
        self.assertEqual(backend._key_codes["toggle"], 0xB3)
        self.assertEqual(backend._key_codes["next"], 0xB0)
        self.assertEqual(backend._key_codes["prev"], 0xB1)


if __name__ == "__main__":
    unittest.main()
