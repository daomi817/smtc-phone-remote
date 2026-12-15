from __future__ import annotations

import asyncio
import ctypes
import os
import sys
import threading
from typing import Any, Iterable


ACTIONS = {"toggle", "prev", "next"}
STATUS_NAMES = {
    0: "closed",
    1: "opened",
    2: "changing",
    3: "stopped",
    4: "playing",
    5: "paused",
}
PLAYERS: dict[str, tuple[str, tuple[str, ...]]] = {
    "kugou": ("酷狗音乐", ("kugou", "kgmusic")),
    "qq": ("QQ音乐", ("qqmusic",)),
    "netease": ("网易云音乐", ("cloudmusic", "netease", "163music", "wyy")),
}


def detect_player(app_id: str | None) -> str | None:
    """根据 SMTC 来源标识识别播放器，兼容进程名和常见变体。"""
    normalized = (app_id or "").strip().lower()
    for player_id, (_, keywords) in PLAYERS.items():
        if any(keyword in normalized for keyword in keywords):
            return player_id
    return None


def _pick_best_session(sessions: list[Any]) -> Any | None:
    for session in sessions:
        if int(session.get_playback_info().playback_status) == 4:
            return session
    return sessions[0] if sessions else None


def _best_sessions(sessions: Iterable[Any]) -> dict[str, Any]:
    grouped: dict[str, list[Any]] = {}
    for session in sessions:
        player_id = detect_player(session.source_app_user_model_id)
        if player_id:
            grouped.setdefault(player_id, []).append(session)
    return {
        player_id: _pick_best_session(player_sessions)
        for player_id, player_sessions in grouped.items()
    }


def _choose_player(
    best: dict[str, Any],
    player_id: str | None = None,
) -> tuple[str | None, Any | None]:
    if player_id:
        return (player_id, best.get(player_id)) if player_id in best else (None, None)

    for candidate_id in PLAYERS:
        session = best.get(candidate_id)
        if session and int(session.get_playback_info().playback_status) == 4:
            return candidate_id, session

    for candidate_id in PLAYERS:
        if candidate_id in best:
            return candidate_id, best[candidate_id]
    return None, None


def _empty_status(message: str, detected_apps: list[str] | None = None) -> dict[str, Any]:
    return {
        "available": False,
        "status": "disconnected",
        "title": "",
        "artist": "",
        "album": "",
        "can_play": False,
        "can_pause": False,
        "can_next": False,
        "can_previous": False,
        "message": message,
        "players": [],
        "selected_player": None,
        "player_name": "",
        "detected_apps": detected_apps or [],
    }


class SmtcBackend:
    """通过 Windows SMTC 定向控制酷狗、QQ 音乐和网易云音乐。"""

    name = "smtc"

    def __init__(self) -> None:
        try:
            from winrt.windows.media.control import (
                GlobalSystemMediaTransportControlsSessionManager as MediaManager,
                GlobalSystemMediaTransportControlsSessionPlaybackStatus as PlaybackStatus,
            )
        except Exception as exc:  # pragma: no cover - 取决于本机环境
            raise RuntimeError(
                "SMTC 依赖不可用。请安装 requirements.txt，或使用 --backend media-keys。"
            ) from exc

        self._media_manager = MediaManager
        self._playback_status = PlaybackStatus
        self._loop = asyncio.new_event_loop()
        self._thread = threading.Thread(
            target=self._run_loop,
            name="smtc-event-loop",
            daemon=True,
        )
        self._thread.start()

    def _run_loop(self) -> None:
        asyncio.set_event_loop(self._loop)
        self._loop.run_forever()

    def _run(self, coroutine: Any) -> Any:
        future = asyncio.run_coroutine_threadsafe(coroutine, self._loop)
        try:
            return future.result(timeout=5)
        except TimeoutError as exc:
            future.cancel()
            raise TimeoutError("SMTC 操作超时") from exc

    async def _snapshot(self, player_id: str, session: Any) -> dict[str, Any]:
        playback_info = session.get_playback_info()
        controls = playback_info.controls

        async def read_properties() -> Any:
            return await session.try_get_media_properties_async()

        try:
            properties = await asyncio.wait_for(read_properties(), timeout=1.5)
        except Exception:
            properties = None

        status_code = int(playback_info.playback_status)
        title = (properties.title if properties else "") or ""
        artist = (properties.artist if properties else "") or ""
        album = (properties.album_title if properties else "") or ""
        return {
            "id": player_id,
            "name": PLAYERS[player_id][0],
            "available": True,
            "status": STATUS_NAMES.get(status_code, "unknown"),
            "title": title,
            "artist": artist,
            "album": album,
            "can_play": bool(controls and controls.is_play_enabled),
            "can_pause": bool(controls and controls.is_pause_enabled),
            "can_next": bool(controls and controls.is_next_enabled),
            "can_previous": bool(controls and controls.is_previous_enabled),
        }

    async def _status_async(self, player_id: str | None = None) -> dict[str, Any]:
        manager = await self._media_manager.request_async()
        sessions = list(manager.get_sessions())
        best = _best_sessions(sessions)
        detected_apps = [session.source_app_user_model_id for session in sessions]

        if not best:
            return _empty_status(
                "未找到酷狗、QQ 音乐或网易云音乐的 SMTC 会话。请开启对应播放器的系统媒体控制，并先播放一首歌。",
                detected_apps,
            )

        players = [
            await self._snapshot(candidate_id, best[candidate_id])
            for candidate_id in PLAYERS
            if candidate_id in best
        ]
        selected_id, selected_session = _choose_player(
            best,
            player_id if not player_id or player_id in best else None,
        )

        selected = next(item for item in players if item["id"] == selected_id)
        message = ""
        if player_id and player_id != selected_id:
            message = f"未找到{PLAYERS[player_id][0]}，已切换到{selected['name']}。"

        return {
            **selected,
            "message": message,
            "players": players,
            "selected_player": selected_id,
            "player_name": selected["name"],
            "detected_apps": detected_apps,
        }

    def status(self, player_id: str | None = None) -> dict[str, Any]:
        if player_id and player_id not in PLAYERS:
            return _empty_status(f"不支持的播放器：{player_id}")
        try:
            return self._run(self._status_async(player_id))
        except Exception as exc:
            return {
                **_empty_status(f"SMTC 读取失败：{exc}"),
                "status": "error",
            }

    async def _control_async(
        self,
        action: str,
        player_id: str | None = None,
    ) -> dict[str, Any]:
        manager = await self._media_manager.request_async()
        best = _best_sessions(manager.get_sessions())
        selected_id, session = _choose_player(best, player_id)
        if session is None:
            target = PLAYERS.get(player_id, ("",))[0] if player_id else "酷狗、QQ 音乐或网易云音乐"
            return {
                "ok": False,
                "message": f"未找到{target}的 SMTC 会话。请先播放歌曲并开启系统媒体控制。",
            }

        playback_info = session.get_playback_info()
        controls = playback_info.controls

        if action == "toggle":
            if int(playback_info.playback_status) == int(self._playback_status.PLAYING):
                if not controls or not controls.is_pause_enabled:
                    return {"ok": False, "message": "当前会话不支持暂停。"}
                ok = await session.try_pause_async()
            else:
                if not controls or not controls.is_play_enabled:
                    return {"ok": False, "message": "当前会话不支持播放。"}
                ok = await session.try_play_async()
        elif action == "next":
            if not controls or not controls.is_next_enabled:
                return {"ok": False, "message": "当前会话不支持下一首。"}
            ok = await session.try_skip_next_async()
        elif action == "prev":
            if not controls or not controls.is_previous_enabled:
                return {"ok": False, "message": "当前会话不支持上一首。"}
            ok = await session.try_skip_previous_async()
        else:
            raise ValueError(f"不支持的操作：{action}")

        player_name = PLAYERS[selected_id][0]
        return {
            "ok": bool(ok),
            "message": f"已向{player_name}发送操作。" if ok else f"{player_name}拒绝了该操作，请检查播放队列或播放模式。",
        }

    def control(
        self,
        action: str,
        player_id: str | None = None,
    ) -> dict[str, Any]:
        if action not in ACTIONS:
            raise ValueError(f"不支持的操作：{action}")
        if player_id and player_id not in PLAYERS:
            return {"ok": False, "message": f"不支持的播放器：{player_id}"}
        try:
            return self._run(self._control_async(action, player_id))
        except Exception as exc:
            return {"ok": False, "message": f"SMTC 控制失败：{exc}"}

    def close(self) -> None:
        self._loop.call_soon_threadsafe(self._loop.stop)


class MediaKeyBackend:
    """零依赖兜底：向 Windows 发送标准媒体键。"""

    name = "media-keys"
    _key_codes = {
        "toggle": 0xB3,  # VK_MEDIA_PLAY_PAUSE
        "next": 0xB0,    # VK_MEDIA_NEXT_TRACK
        "prev": 0xB1,    # VK_MEDIA_PREV_TRACK
    }

    def status(self, player_id: str | None = None) -> dict[str, Any]:
        return {
            "available": True,
            "status": "unknown",
            "title": "媒体键兜底模式",
            "artist": "无法读取当前歌曲",
            "album": "",
            "can_play": True,
            "can_pause": True,
            "can_next": True,
            "can_previous": True,
            "message": "正在发送标准媒体键，请确保当前播放器已启用全局快捷键/媒体键。",
            "players": [],
            "selected_player": None,
            "player_name": "系统媒体键",
            "detected_apps": [],
        }

    def control(
        self,
        action: str,
        player_id: str | None = None,
    ) -> dict[str, Any]:
        if action not in ACTIONS:
            raise ValueError(f"不支持的操作：{action}")
        if os.name != "nt":
            return {"ok": False, "message": "媒体键兜底仅支持 Windows。"}

        key_code = self._key_codes[action]
        user32 = ctypes.windll.user32
        user32.keybd_event(key_code, 0, 0, 0)
        user32.keybd_event(key_code, 0, 2, 0)  # KEYEVENTF_KEYUP
        return {"ok": True, "message": "已发送系统媒体键。"}


class UnsupportedBackend:
    name = "unsupported"

    def status(self, player_id: str | None = None) -> dict[str, Any]:
        return _empty_status("当前系统不支持。该工具需要 Windows 10 1809 或更高版本。")

    def control(
        self,
        action: str,
        player_id: str | None = None,
    ) -> dict[str, Any]:
        return {"ok": False, "message": "当前系统不支持媒体控制。"}


def create_backend(mode: str = "auto") -> Any:
    if os.name != "nt":
        return UnsupportedBackend()

    if mode in {"auto", "smtc"}:
        try:
            return SmtcBackend()
        except Exception as exc:
            if mode == "smtc":
                raise
            print(f"[警告] SMTC 不可用，切换到媒体键兜底：{exc}", file=sys.stderr)

    if mode in {"auto", "media-keys"}:
        return MediaKeyBackend()

    raise ValueError(f"未知后端：{mode}")
