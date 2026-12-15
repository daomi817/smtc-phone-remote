const pairView = document.querySelector("#pairView");
const remoteView = document.querySelector("#remoteView");
const pairForm = document.querySelector("#pairForm");
const pairCode = document.querySelector("#pairCode");
const pairButton = document.querySelector("#pairButton");
const pairMessage = document.querySelector("#pairMessage");
const reconnectButton = document.querySelector("#reconnectButton");
const connectionPill = document.querySelector("#connectionPill");
const connectionDot = document.querySelector("#connectionDot");
const backendText = document.querySelector("#backendText");
const playerSection = document.querySelector("#playerSection");
const playerList = document.querySelector("#playerList");
const emptyState = document.querySelector("#emptyState");
const emptyTitle = document.querySelector("#emptyTitle");
const emptyDescription = document.querySelector("#emptyDescription");
const emptySteps = document.querySelector("#emptySteps");
const refreshButton = document.querySelector("#refreshButton");
const nowPlaying = document.querySelector("#nowPlaying");
const cover = document.querySelector("#cover");
const coverLogo = document.querySelector("#coverLogo");
const playState = document.querySelector("#playState");
const trackTitle = document.querySelector("#trackTitle");
const trackArtist = document.querySelector("#trackArtist");
const controls = document.querySelector("#controls");
const statusMessage = document.querySelector("#statusMessage");
const prevButton = document.querySelector("#prevButton");
const toggleButton = document.querySelector("#toggleButton");
const nextButton = document.querySelector("#nextButton");
const toggleLabel = document.querySelector("#toggleLabel");
const toast = document.querySelector("#toast");

const TOKEN_KEY = "music_remote_token";
const LEGACY_TOKEN_KEY = "kugou_remote_token";
const PLAYER_KEY = "music_remote_player";
const PLAYER_META = {
  kugou: { logo: "/assets/logos/kugou.png" },
  qq: { logo: "/assets/logos/qqmusic.png" },
  netease: { logo: "/assets/logos/netease.png" },
};
const PLAYER_STATUS_LABELS = {
  playing: "正在播放",
  paused: "已暂停",
  stopped: "已停止",
  opened: "已就绪",
  changing: "切换中",
  closed: "未连接",
  unknown: "状态未知",
  disconnected: "未连接",
};

let token = readStorage(TOKEN_KEY) || readStorage(LEGACY_TOKEN_KEY);
let selectedPlayer = readStorage(PLAYER_KEY);
let latestStatus = null;
let busy = false;
let lastActionAt = 0;
let toastTimer = null;
let statusSequence = 0;
let pollTimer = null;
let playerRenderKey = "";

function readStorage(key) {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}

function writeStorage(key, value) {
  try {
    localStorage.setItem(key, value);
  } catch {
    // 隐私模式下可能无法写入，不影响本次使用。
  }
}

function clearStorage(key) {
  try {
    localStorage.removeItem(key);
  } catch {
    // 忽略存储不可用的情况。
  }
}

function setPairMessage(message, state = "") {
  pairMessage.textContent = message;
  pairMessage.dataset.state = state;
}

function showPairing(message = "", focus = true) {
  token = null;
  latestStatus = null;
  statusSequence += 1;
  clearStorage(TOKEN_KEY);
  clearStorage(LEGACY_TOKEN_KEY);
  stopPolling();
  remoteView.hidden = true;
  pairView.hidden = false;
  pairCode.value = "";
  pairCode.setAttribute("aria-invalid", "false");
  setPairMessage(message);
  if (focus) pairCode.focus();
}

function showRemote() {
  pairView.hidden = true;
  remoteView.hidden = false;
  startPolling();
}

function startPolling() {
  if (pollTimer) return;
  pollTimer = setInterval(() => {
    if (!document.hidden && token) refreshStatus();
  }, 2000);
}

function stopPolling() {
  if (!pollTimer) return;
  clearInterval(pollTimer);
  pollTimer = null;
}

function showToast(message, isError = false) {
  if (!message) return;
  toast.textContent = message;
  toast.classList.toggle("error", isError);
  toast.classList.add("visible");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove("visible"), 2400);
}

async function api(path, options = {}) {
  const headers = { ...(options.headers || {}) };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (options.body) headers["Content-Type"] = "application/json";

  let response;
  try {
    response = await fetch(path, { ...options, headers });
  } catch {
    throw new Error("无法连接电脑，请检查网络、地址和防火墙。");
  }
  let data = {};
  try {
    data = await response.json();
  } catch {
    // 保留非 JSON 错误信息。
  }

  if (response.status === 401 && path !== "/api/pair") {
    showPairing("配对已失效，请重新输入电脑端配对码。");
    throw new Error(data.message || "配对已失效");
  }
  if (!response.ok) {
    throw new Error(data.message || `请求失败（${response.status}）`);
  }
  return data;
}

function playerStatusLabel(status) {
  return PLAYER_STATUS_LABELS[status] || "状态未知";
}

function renderPlayers(players) {
  const list = players || [];
  const renderKey = JSON.stringify(list.map((player) => [
    player.id,
    player.name,
    player.status,
    player.id === selectedPlayer,
  ]));
  playerList.hidden = list.length === 0;
  if (renderKey === playerRenderKey) return;
  playerRenderKey = renderKey;
  playerList.replaceChildren();

  for (const player of list) {
    const active = player.id === selectedPlayer;
    const statusLabel = playerStatusLabel(player.status);
    const button = document.createElement("button");
    button.type = "button";
    button.className = "player-chip";
    button.dataset.player = player.id;
    button.classList.toggle("active", active);
    button.classList.toggle("playing", player.status === "playing");
    button.disabled = busy;
    button.setAttribute("aria-pressed", String(active));
    button.setAttribute(
      "aria-label",
      `${player.name}，${statusLabel}，${active ? "当前控制目标" : "切换控制目标"}`,
    );

    const main = document.createElement("span");
    main.className = "player-chip-main";

    const logo = document.createElement("img");
    logo.className = "player-logo";
    logo.src = PLAYER_META[player.id]?.logo || "";
    logo.alt = "";
    logo.setAttribute("aria-hidden", "true");

    const name = document.createElement("span");
    name.className = "player-name";
    name.textContent = player.name;

    const status = document.createElement("span");
    status.className = "player-status";
    status.textContent = statusLabel;

    main.append(logo, name);
    button.append(main, status);
    button.addEventListener("click", () => selectPlayer(player.id));
    playerList.append(button);
  }
}

function setEmptySteps(items) {
  emptySteps.replaceChildren(...items.map((text) => {
    const item = document.createElement("li");
    item.textContent = text;
    return item;
  }));
}

function renderEmptyState(data) {
  const showEmpty = !data.available;
  playerSection.hidden = !(data.players && data.players.length > 0);
  emptyState.hidden = !showEmpty;
  nowPlaying.hidden = showEmpty;
  controls.hidden = showEmpty;

  if (!showEmpty) return;
  emptyTitle.textContent = "还没有检测到播放器";
  emptyDescription.textContent = data.message || "请先在电脑端打开播放器并播放一首歌。";
  setEmptySteps([
    "打开酷狗音乐、QQ 音乐或网易云音乐。",
    "在播放器设置中开启系统媒体控制。",
    "先播放一首歌，再点击“重新检测”。",
  ]);
  refreshButton.textContent = "重新检测";
}

function renderNetworkError(message) {
  latestStatus = null;
  connectionDot.className = "connection-dot offline";
  backendText.textContent = "连接异常";
  playerSection.hidden = true;
  emptyState.hidden = false;
  nowPlaying.hidden = true;
  controls.hidden = true;
  emptyTitle.textContent = "暂时无法连接电脑";
  emptyDescription.textContent = "请按以下顺序检查连接：";
  setEmptySteps([
    "确认电脑端遥控服务正在运行。",
    "确认手机与电脑处于同一可互通网络。",
    "检查电脑防火墙是否允许专用网络访问。",
  ]);
  refreshButton.textContent = "重试连接";
  statusMessage.textContent = message || "无法连接电脑，请检查网络、地址和防火墙。";
  updateButtons();
}

function renderStatus(data) {
  latestStatus = data;
  if (data.selected_player) {
    selectedPlayer = data.selected_player;
    writeStorage(PLAYER_KEY, selectedPlayer);
  }

  const online = Boolean(data.available);
  const playing = data.status === "playing";
  const unknown = data.status === "unknown";
  const state = !online ? "offline" : unknown ? "unknown" : playing ? "playing" : "paused";
  connectionDot.className = `connection-dot ${online ? "online" : "offline"}`;
  connectionPill.dataset.state = online ? "online" : "offline";
  backendText.textContent = online ? `${data.player_name || "电脑"}已连接` : "未检测到播放器";
  playState.dataset.status = state;
  playState.textContent = !online ? "等待连接" : unknown ? "媒体键模式" : playing ? "正在播放" : "已暂停";
  trackTitle.textContent = data.title || (online ? "未获取到歌曲" : "等待播放器播放");
  trackArtist.textContent = data.artist || "—";
  cover.dataset.player = data.selected_player || "";
  const playerMeta = PLAYER_META[data.selected_player];
  const logoSource = playerMeta?.logo || "";
  if (coverLogo.getAttribute("src") !== logoSource) {
    coverLogo.src = logoSource;
  }
  coverLogo.hidden = !logoSource;
  statusMessage.textContent = data.message || "";
  document.body.dataset.playing = String(playing);
  toggleLabel.textContent = unknown ? "播放/暂停" : playing ? "暂停" : "播放";
  toggleButton.setAttribute("aria-label", unknown ? "播放或暂停" : playing ? "暂停" : "播放");
  renderPlayers(data.players || []);
  renderEmptyState(data);
  updateButtons();
}

function updateButtons() {
  const disabled = busy || !latestStatus || !latestStatus.available;
  const playing = latestStatus?.status === "playing";
  prevButton.disabled = disabled || !latestStatus?.can_previous;
  nextButton.disabled = disabled || !latestStatus?.can_next;
  toggleButton.disabled = disabled || !(playing ? latestStatus?.can_pause : latestStatus?.can_play);
  playerList.querySelectorAll("button").forEach((button) => {
    button.disabled = busy;
  });
}

async function refreshStatus() {
  if (!token) return;
  const sequence = ++statusSequence;
  const query = selectedPlayer ? `?player=${encodeURIComponent(selectedPlayer)}` : "";
  try {
    const data = await api(`/api/status${query}`);
    if (sequence !== statusSequence) return;
    renderStatus(data);
  } catch (error) {
    if (sequence !== statusSequence) return;
    renderNetworkError(error.message);
  }
}

function selectPlayer(playerId) {
  if (!playerId || playerId === selectedPlayer || busy) return;
  selectedPlayer = playerId;
  writeStorage(PLAYER_KEY, selectedPlayer);
  latestStatus = null;
  updateButtons();
  refreshStatus();
}

async function pair(event) {
  event.preventDefault();
  const code = pairCode.value.trim();
  if (!/^\d{6}$/.test(code)) {
    pairCode.setAttribute("aria-invalid", "true");
    setPairMessage("请输入 6 位数字配对码。", "error");
    pairCode.focus();
    return;
  }

  pairButton.disabled = true;
  pairButton.setAttribute("aria-busy", "true");
  pairCode.setAttribute("aria-invalid", "false");
  setPairMessage("正在连接...", "loading");
  try {
    const data = await api("/api/pair", {
      method: "POST",
      body: JSON.stringify({ code }),
    });
    token = data.token;
    writeStorage(TOKEN_KEY, token);
    clearStorage(LEGACY_TOKEN_KEY);
    setPairMessage("连接成功", "success");
    showRemote();
    showToast("连接成功");
    await refreshStatus();
  } catch (error) {
    const message = error.message || "连接失败，请检查配对码和网络。";
    setPairMessage(message, "error");
    if (/配对码|6 位/.test(message)) {
      pairCode.setAttribute("aria-invalid", "true");
      pairCode.select();
    }
  } finally {
    pairButton.disabled = false;
    pairButton.removeAttribute("aria-busy");
  }
}

async function control(action) {
  if (!token || busy) return;
  const now = Date.now();
  if (now - lastActionAt < 350) return;
  lastActionAt = now;
  busy = true;
  updateButtons();

  try {
    const result = await api("/api/control", {
      method: "POST",
      body: JSON.stringify({ action, player: selectedPlayer }),
    });
    showToast(result.message, !result.ok);
    if (result.ok) setTimeout(refreshStatus, 250);
  } catch (error) {
    showToast(error.message || "操作失败", true);
  } finally {
    busy = false;
    updateButtons();
  }
}

pairForm.addEventListener("submit", pair);
pairCode.addEventListener("input", () => {
  if (pairCode.getAttribute("aria-invalid") === "true") {
    pairCode.setAttribute("aria-invalid", "false");
    setPairMessage("");
  }
});
reconnectButton.addEventListener("click", () => {
  showPairing("请输入电脑端显示的 6 位配对码。");
});
refreshButton.addEventListener("click", refreshStatus);
prevButton.addEventListener("click", () => control("prev"));
toggleButton.addEventListener("click", () => control("toggle"));
nextButton.addEventListener("click", () => control("next"));

document.addEventListener("keydown", (event) => {
  if (event.target instanceof HTMLInputElement || remoteView.hidden) return;
  if (event.code === "Space") {
    event.preventDefault();
    control("toggle");
  } else if (event.code === "ArrowLeft") {
    control("prev");
  } else if (event.code === "ArrowRight") {
    control("next");
  }
});

document.addEventListener("visibilitychange", () => {
  if (!document.hidden && token) refreshStatus();
});

if (token) {
  showRemote();
  refreshStatus();
} else {
  showPairing("", false);
}
