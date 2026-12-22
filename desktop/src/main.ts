import { invoke } from "@tauri-apps/api/core";
import { getCurrentWindow } from "@tauri-apps/api/window";
import { icon } from "./icons";
import { Library } from "./store";
import {
  cover,
  title,
  secureUrl,
  seasonName,
  episodeName,
  ordered,
  streamOptions,
  time,
} from "./model";
import type {
  Anime,
  Episode,
  Series,
  Stream,
  Playback,
  Catalog,
  Home,
  Snapshot,
  RecordItem,
} from "./model";
import "./style.css";

const root = document.querySelector<HTMLDivElement>("#app")!;
const win = getCurrentWindow();
const escape = (v: unknown) =>
  String(v ?? "").replace(
    /[&<>"']/g,
    (c) =>
      ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
        c
      ]!,
  );
const $ = <T extends HTMLElement = HTMLElement>(selector: string) =>
  document.querySelector<T>(selector)!;
const api = <T>(command: string, args: Record<string, unknown> = {}) =>
  invoke<T>(command, args);
let library: Library;
try {
  library = new Library();
} catch (error) {
  root.textContent = String(error);
  throw error;
}

type Page =
  | "home"
  | "catalog"
  | "search"
  | "watching"
  | "favorites"
  | "settings"
  | "detail"
  | "player";
const tabs: { page: Page; label: string; icon: string }[] = [
  { page: "home", label: "Início", icon: "home" },
  { page: "catalog", label: "Catálogo", icon: "catalog" },
  { page: "search", label: "Busca", icon: "search" },
  { page: "watching", label: "Assistindo", icon: "watching" },
  { page: "favorites", label: "Favoritos", icon: "heart" },
  { page: "settings", label: "Ajustes", icon: "settings" },
];
let page: Page = "home";
let revision = 0;
let previous: Page = "home";
let homeCache: Home | null = null;
let query = "";
let genre = "";
let genres: string[] = [];
let results: Anime[] = [];
let catalogPage = 1;
let catalogMeta: Catalog["meta"] | undefined;
let searchTimer: ReturnType<typeof setTimeout>;
let currentDetail: {
  anime: Anime;
  series: Series;
  season: number | null;
} | null = null;
const items = new Map<string, Anime>();
let toastTimer: ReturnType<typeof setTimeout>;

root.innerHTML = `<div class="shell"><aside class="sidebar glass"><div class="brand"><img src="/yume.png" alt=""><div><strong>YumePlayer</strong><span>Desktop</span></div></div><nav>${tabs.map((tab) => `<button class="nav" data-nav="${tab.page}">${icon(tab.icon)}<span>${tab.label}</span></button>`).join("")}</nav><div class="brand-footer">O paraíso é do<br>outro lado do mar.</div></aside><div class="workspace"><header class="topbar"><div id="breadcrumbs"></div><button class="glass search-shortcut" data-action="search">${icon("search", 18)}<span>Buscar anime</span><kbd>Ctrl K</kbd></button></header><main id="view" tabindex="-1"></main></div></div><div id="toast" role="status" aria-live="polite"></div><div id="modal"></div>`;

function toast(message: unknown) {
  const el = $("#toast");
  el.textContent = String(message);
  el.classList.add("visible");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove("visible"), 5000);
}
function button(label: string, action: string, symbol?: string, cls = "glass") {
  return `<button class="${cls}" data-action="${action}">${symbol ? icon(symbol, 18) : ""}${escape(label)}</button>`;
}
function loading(label = "Carregando…") {
  return `<div class="state"><span class="spinner"></span><p>${escape(label)}</p></div>`;
}
function error(message: unknown, action = "retry") {
  return `<div class="state"><div class="state-icon">${icon("refresh", 30)}</div><h3>Não foi possível carregar</h3><p>${escape(message)}</p>${button("Tentar novamente", action, "refresh")}</div>`;
}
function empty(label: string, description: string, symbol: string) {
  return `<div class="state"><div class="state-icon">${icon(symbol, 34)}</div><h3>${escape(label)}</h3><p>${escape(description)}</p>${button("Explorar catálogo", "catalog", "arrow")}</div>`;
}
let animatePage = false;
function view(html: string) {
  $("#view").innerHTML = html;
  if (animatePage && page !== "player" && !matchMedia("(prefers-reduced-motion: reduce)").matches) {
    $("#view").animate([{ opacity: 0.25, transform: "translateY(5px)" }, { opacity: 1, transform: "translateY(0)" }], { duration: 190, easing: "cubic-bezier(.2,.8,.2,1)" });
  }
  animatePage = false;
}
function header(name: string, description = "", action = "") {
  return `<div class="page-heading"><div><h1>${escape(name)}</h1>${description ? `<p>${escape(description)}</p>` : ""}</div>${action}</div>`;
}
function register(anime: Anime) {
  items.set(anime.id, anime);
  return anime.id;
}
function poster(anime: Anime) {
  const url = cover(anime);
  return `<div class="poster">${icon("film", 28)}${url ? `<img src="${escape(url)}" alt="" loading="lazy" decoding="async">` : ""}</div>`;
}
function card(
  anime: Anime,
  opts: { episode?: boolean; record?: RecordItem; remove?: boolean } = {},
) {
  register(anime);
  const mode = opts.record
    ? "resume"
    : opts.episode
      ? "home-episode"
      : "detail";
  const data = opts.record ? opts.record.episode : anime;
  const progress = opts.record?.duration
    ? Math.min(100, (opts.record.position / opts.record.duration) * 100)
    : 0;
  return `<article class="card"><button class="card-click" data-action="${mode}" data-id="${escape(anime.id)}" aria-label="${escape(title(anime))}">${poster(anime)}<div class="card-info"><strong>${escape(title(anime))}</strong><span>${data.number != null ? `Episódio ${escape(data.number)}` : escape(anime.audio || anime.titles.US || "")}</span>${opts.record ? `<div class="progress" title="${Math.round(progress)}%"><i style="width:${progress}%"></i></div>` : ""}</div></button>${opts.remove ? `<button class="card-remove glass square" data-action="remove-history" data-id="${escape(anime.id)}" title="Remover do histórico">${icon("trash", 16)}</button>` : ""}</article>`;
}
function cards(animes: Anime[], episode = false) {
  return animes
    .filter(validAnime)
    .map((anime) => card(anime, { episode }))
    .join("");
}
function validAnime(anime: Anime): boolean {
  return !!anime && typeof anime.id === "string" && /^[a-zA-Z0-9_-]+$/.test(anime.id) && !!anime.titles && typeof anime.titles === "object" && Object.values(anime.titles).every(value => typeof value === "string");
}
function row(label: string, content: string) {
  return content
    ? `<section class="rail-section"><h2>${escape(label)}</h2><div class="rail">${content}</div></section>`
    : "";
}

function activate(next: Page) {
  animatePage = page !== next;
  page = next;
  items.clear();
  revision++;
  clearTimeout(searchTimer);
  document.querySelectorAll<HTMLButtonElement>(".nav").forEach((el) => {
    el.classList.toggle("active", el.dataset.nav === next);
    el.setAttribute("aria-current", el.dataset.nav === next ? "page" : "false");
  });
  const text =
    tabs.find((tab) => tab.page === next)?.label ??
    (next === "detail" ? "Detalhes" : "Reprodução");
  $("#breadcrumbs").innerHTML =
    `<button class="crumb" data-action="${next === "detail" || next === "player" ? "back" : "home"}">${next === "detail" || next === "player" ? icon("back", 17) : ""}<span>${escape(text)}</span></button>`;
  $("#view").scrollTop = 0;
}

async function navigate(next: Page) {
  if (page === "player") await stopPlayback();
  if (next !== "detail") previous = next;
  activate(next);
  switch (next) {
    case "home":
      await loadHome();
      break;
    case "search":
    case "catalog":
      query = "";
      genre = "";
      results = [];
      catalogMeta = undefined;
      catalogPage = 1;
      renderCatalog();
      await loadCatalog(true);
      break;
    case "watching":
      renderWatching();
      break;
    case "favorites":
      renderFavorites();
      break;
    case "settings":
      renderSettings();
      break;
  }
}

function renderHome() {
  const sections = homeCache?.carousels ?? [];
  const popular = sections
    .filter((s) => s.key === "most-liked" || s.key === "top-10")
    .flatMap((s) => s.items)
    .filter(validAnime);
  const feature = popular[0];
  const hero = feature
    ? `<div class="hero" style="--hero:url('${escape(cover(feature))}')"><div class="hero-copy"><span class="hero-kicker">Em destaque</span><h1>${escape(title(feature))}</h1><p>${escape(feature.audio || "")}</p><button class="primary" data-action="detail" data-id="${escape(register(feature))}">${icon("play")} Ver anime</button></div><div class="hero-poster">${poster(feature)}</div></div>`
    : "";
  const groups = [
    ["new-episodes", "Lançamentos recentes"],
    ["most-liked", "Populares"],
    ["top-10", "Top 10"],
    ["new-animes", "Novidades"],
  ];
  view(
    `${header("Início", "", button("Ver catálogo", "catalog", "catalog"))}${hero}${row(
      "Continuar assistindo",
      library.history
        .slice(0, 10)
        .map((record) => card(record.anime, { record }))
        .join(""),
    )}${groups
      .map(([key, label]) =>
        row(
          label,
          cards(
            sections.filter((s) => s.key === key).flatMap((s) => s.items),
            key === "new-episodes",
          ),
        ),
      )
      .join("")}<div id="home-status"></div>`,
  );
}
async function loadHome() {
  const id = revision;
  renderHome();
  $("#home-status").innerHTML = loading("Carregando início…");
  try {
    const response = await api<{ data: Home }>("home");
    if (revision !== id) return;
    if (!Array.isArray(response.data?.carousels))
      throw "Resposta inválida do início.";
    const carousels = response.data.carousels.filter(section => section && typeof section.key === "string" && Array.isArray(section.items));
    const incomplete = carousels.length !== response.data.carousels.length || carousels.some(section => section.items.some(item => !validAnime(item)));
    homeCache = { carousels: carousels.map(section => ({ ...section, items: section.items.filter(validAnime) })) };
    renderHome();
    if (incomplete) $("#home-status").innerHTML = error("Alguns itens não puderam ser carregados.");
    else if (!homeCache.carousels.length)
      $("#home-status").innerHTML = empty(
        "Nenhum destaque",
        "Explore o catálogo completo.",
        "catalog",
      );
  } catch (e) {
    if (id === revision) $("#home-status").innerHTML = error(e);
  }
}

function renderCatalog() {
  view(
    `${header(page === "search" ? "Busca" : "Catálogo", page === "catalog" ? "Explore todos os animes" : "Encontre sua próxima história")}<div class="filterbar"><label class="search-input glass">${icon("search")}<input id="query" type="search" placeholder="Buscar anime" value="${escape(query)}" autocomplete="off"></label><label class="glass select-label">Gênero<select id="genre"><option value="">Todos</option>${genres.map((g) => `<option ${g === genre ? "selected" : ""}>${escape(g)}</option>`).join("")}</select></label></div><div id="catalog-results"></div><div id="catalog-status"></div>`,
  );
  $("#query").addEventListener("input", (event) => {
    query = (event.target as HTMLInputElement).value;
    clearTimeout(searchTimer);
    revision++;
    searchTimer = setTimeout(() => loadCatalog(true), 300);
  });
  $("#genre").addEventListener("change", (event) => {
    genre = (event.target as HTMLSelectElement).value;
    clearTimeout(searchTimer);
    loadCatalog(true);
  });
  drawResults();
}
function drawResults() {
  $("#catalog-results").innerHTML =
    `${catalogMeta ? `<div class="result-count">${catalogMeta.total.toLocaleString("pt-BR")} títulos</div>` : ""}<div class="grid">${cards(results)}</div>`;
}
async function loadCatalog(reset: boolean) {
  const request = ++revision;
  if (reset) {
    catalogPage = 1;
    results = [];
    catalogMeta = undefined;
    drawResults();
  }
  const wanted = catalogPage;
  $("#catalog-status").innerHTML = loading("Buscando títulos…");
  try {
    const response = await api<Catalog>("search", {
      query,
      genre: genre || null,
      page: wanted,
    });
    if (request !== revision) return;
    if (
      response.meta.current_page !== wanted ||
      response.meta.last_page < wanted ||
      !Array.isArray(response.data)
    )
      throw "Resposta de página inválida.";
    const seen = new Set(results.map((x) => x.id));
    results.push(
      ...response.data.filter(
        (a) => a.id && a.titles && !seen.has(a.id) && seen.add(a.id),
      ),
    );
    catalogMeta = response.meta;
    if (Array.isArray(response.meta.genres) && !genres.length) {
      genres = [...new Set(response.meta.genres.filter(Boolean))];
      $("#genre").innerHTML =
        `<option value="">Todos</option>${genres.map((g) => `<option ${g === genre ? "selected" : ""}>${escape(g)}</option>`).join("")}`;
    }
    drawResults();
    $("#catalog-status").innerHTML = !results.length
      ? '<div class="state"><h3>Nenhum anime encontrado</h3><p>Tente outro título ou gênero.</p></div>'
      : wanted < response.meta.last_page
        ? `<div class="more">${button("Carregar mais", "more")}</div>`
        : "";
  } catch (e) {
    if (request === revision)
      $("#catalog-status").innerHTML = error(e, "catalog-retry");
  }
}

async function openDetail(anime: Anime) {
  if (page !== "detail" && page !== "player") previous = page;
  if (page === "player") await stopPlayback();
  activate("detail");
  currentDetail = null;
  const id = revision;
  view(`${header(title(anime))}${loading("Carregando detalhes…")}`);
  try {
    const response = await api<{ data: Series }>("series", { id: anime.id });
    if (revision !== id) return;
    if (!Array.isArray(response.data.episodes))
      throw "Lista de episódios inválida.";
    const series = response.data;
    currentDetail = {
      anime: { ...anime, ...series.hero, id: anime.id },
      series,
      season: ordered(series.episodes)[0]?.season ?? null,
    };
    renderDetail();
  } catch (e) {
    if (revision === id) {
      view(`${header(title(anime))}${error(e, "detail-retry")}`);
      items.set(anime.id, anime);
      $("#view").dataset.retry = anime.id;
    }
  }
}
function renderDetail() {
  if (!currentDetail) return;
  const { anime, series, season } = currentDetail;
  const hero = series.hero;
  const backdrop = secureUrl(hero?.backdrop_src) || cover(anime);
  const episodes = ordered(series.episodes);
  const seasons = [...new Set(episodes.map((e) => e.season ?? null))];
  const favorite = library.favorites.some((a) => a.id === anime.id);
  const resume = library.history.find(
    (r) =>
      r.anime.id === anime.id && episodes.some((e) => e.id === r.episode.id),
  );
  const first = resume?.episode || episodes[0];
  view(
    `<div class="detail-hero" style="--hero:url('${escape(backdrop)}')"><div class="detail-cover">${poster(anime)}</div><div class="detail-copy"><div class="tags">${[
      hero?.age_rating,
      anime.audio,
      series.format === "movie" ? "Filme" : null,
      hero?.score ? `★ ${hero.score}` : null,
    ]
      .filter(Boolean)
      .map((t) => `<span>${escape(t)}</span>`)
      .join(
        "",
      )}</div><h1>${escape(title(anime))}</h1><p class="genres">${escape(hero?.genres?.join(" · ") || "")}</p><p class="synopsis">${escape(hero?.synopsis || "")}</p><div class="actions">${first ? `<button class="primary" data-action="play" data-id="${escape(first.id)}">${icon("play")} ${resume ? "Continuar assistindo" : "Assistir"}</button>` : ""}<button class="glass ${favorite ? "favorited" : ""}" data-action="favorite">${icon("heart")} ${favorite ? "Favoritado" : "Favoritar"}</button></div></div></div><section class="episode-section"><div class="section-head"><h2>Episódios <span>${episodes.length}</span></h2><select class="glass" id="season" aria-label="Temporada">${seasons.map((s) => `<option value="${s ?? ""}" ${s === season ? "selected" : ""}>${seasonName(s)}</option>`).join("")}</select></div><div class="episode-grid">${
      episodes
        .filter((e) => (e.season ?? null) === season)
        .map(
          (e) =>
            `<button class="episode glass" data-action="play" data-id="${escape(e.id)}"><div class="still">${secureUrl(e.still_src) ? `<img src="${escape(secureUrl(e.still_src))}" alt="" loading="lazy">` : icon("film", 28)}<span>${icon("play")}</span></div><div><strong>${episodeName(e)}</strong><small>${escape(e.title || "")}</small></div></button>`,
        )
        .join("") || "<p>Nenhum episódio disponível.</p>"
    }</div></section>${row("Títulos relacionados", cards((series.relations?.items ?? []).filter((a) => a.id !== anime.id)))}`,
  );
  $("#season")?.addEventListener("change", (event) => {
    if (currentDetail) {
      const value = (event.target as HTMLSelectElement).value;
      currentDetail.season = value === "" ? null : Number(value);
      renderDetail();
    }
  });
}
function renderWatching() {
  view(
    `${header("Assistindo", "Retome de onde parou")}${library.history.length ? `<div class="grid">${library.history.map((record) => card(record.anime, { record, remove: true })).join("")}</div>` : empty("Seu histórico está vazio", "Os animes que você assistir aparecerão aqui.", "watching")}`,
  );
}
function renderFavorites() {
  view(
    `${header("Favoritos", "Suas histórias favoritas")}${library.favorites.length ? `<div class="grid">${cards(library.favorites)}</div>` : empty("Nenhum favorito ainda", "Marque seus animes favoritos para acessar rapidamente.", "heart")}`,
  );
}
function renderSettings() {
  const s = library.settings;
  view(
    `${header("Ajustes")}<div class="settings-panel glass"><h2>Reprodução</h2><label class="setting"><div><strong>Abrir episódios em tela cheia</strong><small>Expande a reprodução automaticamente.</small></div><input type="checkbox" data-setting="fullscreen" ${s.fullscreen ? "checked" : ""}></label><label class="setting"><div><strong>Próximo episódio</strong><small>Avança automaticamente ao terminar.</small></div><input type="checkbox" data-setting="autoNext" ${s.autoNext ? "checked" : ""}></label><label class="setting"><div><strong>Volume padrão</strong></div><input type="range" data-setting="volume" min="0" max="100" value="${s.volume}"></label><label class="setting"><strong>Velocidade padrão</strong><select data-setting="speed">${[0.5, 0.75, 1, 1.25, 1.5, 2].map((n) => `<option value="${n}" ${n === s.speed ? "selected" : ""}>${n}×</option>`).join("")}</select></label></div><div class="settings-panel glass"><h2>Atalhos</h2>${[
      ["Buscar", "Ctrl K"],
      ["Pausar ou reproduzir", "Espaço"],
      ["Avançar ou retroceder 10s", "← / →"],
      ["Tela cheia", "F"],
      ["Picture-in-Picture", "P"],
      ["Voltar", "Esc"],
    ]
      .map(
        ([a, b]) =>
          `<div class="setting"><span>${a}</span><kbd>${b}</kbd></div>`,
      )
      .join(
        "",
      )}</div><div class="about"><img src="/yume.png" alt=""><div><strong>YumePlayer Desktop</strong><p>O paraíso é do outro lado do mar.</p><small>1.0.0</small></div></div>`,
  );
  $(".about").insertAdjacentHTML(
    "beforebegin",
    `<div class="settings-panel glass"><h2>Diagnóstico</h2><p>Teste o player com o vídeo HLS público da Apple.</p><div class="actions" style="margin-top:12px">${button("Testar reprodução", "demo", "play")}</div></div>`,
  );
  document
    .querySelectorAll<HTMLInputElement | HTMLSelectElement>("[data-setting]")
    .forEach((el) =>
      el.addEventListener("change", () => {
        const key = el.dataset.setting;
        try {
          if (key === "fullscreen" || key === "autoNext")
            library.set(key, (el as HTMLInputElement).checked);
          else if (key === "volume" || key === "speed")
            library.set(key, Number(el.value));
        } catch (e) {
          toast(e);
        }
      }),
    );
}

const demoId = "yumeplayer-apple-demo";
const demoPlayback: Playback = {
  streams: [
    {
      audio: "Apple HLS",
      is_offline: false,
      url: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8",
    },
  ],
};
type Active = {
  anime: Anime;
  episode: Episode;
  episodes: Episode[];
  streams: Stream[];
  selected: number;
  snapshot?: Snapshot;
  started: boolean;
  lastSaved: number;
  pip: boolean;
  opened: number;
  lastStatusAt?: number;
  cast?: { id: string; name: string };
  advancing: boolean;
  failure?: string;
  edition?: number;
  generation?: number;
};
let active: Active | null = null;
let polling: ReturnType<typeof setInterval> | undefined;
let pollBusy = false;
let observer: ResizeObserver | undefined;
function region() {
  const rect = $("#video-surface").getBoundingClientRect();
  const scale = window.devicePixelRatio;
  return {
    x: Math.round(rect.x * scale),
    y: Math.round(rect.y * scale),
    width: Math.round(rect.width * scale),
    height: Math.round(rect.height * scale),
  };
}
function flush(a: Active) {
  if (!a.started || !a.snapshot || a.anime.id === demoId) return;
  try {
    library.save({
      anime: a.anime,
      episode: a.episode,
      position: a.snapshot.position,
      duration: a.snapshot.duration,
      updated: Date.now(),
      audio: a.streams[a.selected]?.audio,
    });
    a.lastSaved = Date.now();
  } catch (e) {
    toast(e);
  }
}
async function stopPlayback() {
  const a = active;
  active = null;
  if (a) flush(a);
  clearInterval(polling);
  observer?.disconnect();
  await api("player_close").catch(toast);
  if (a?.cast)
    await api("cast_control", {
      id: a.cast.id,
      action: "stop",
      position: null,
    }).catch(toast);
  document.body.classList.remove("player-mode");
  if (await win.isFullscreen().catch(() => false))
    await win.setFullscreen(false).catch(toast);
}
async function loadPlayback(
  anime: Anime,
  episode: Episode,
  episodes: Episode[],
  supplied?: Playback,
  preferredAudio?: string,
) {
  if (page === "player") await stopPlayback();
  activate("player");
  const id = revision;
  view(`${header(episodeName(episode))}${loading("Preparando episódio…")}`);
  try {
    const playback =
      supplied ??
      (await api<{ data: Playback }>("episode", { id: episode.id })).data;
    if (revision !== id) return;
    const streams = streamOptions(playback);
    if (!streams.length) throw "Este episódio está sem faixas disponíveis.";
    const record = library.history.find(
      (r) => r.anime.id === anime.id && r.episode.id === episode.id,
    );
    const audio = preferredAudio || record?.audio;
    const selected = Math.max(
      0,
      streams.findIndex((s) => s.audio === audio),
    );
    const a: Active = {
      anime,
      episode,
      episodes,
      streams,
      selected,
      started: false,
      lastSaved: 0,
      pip: false,
      opened: Date.now(),
      advancing: false,
    };
    active = a;
    renderPlayer();
    if (library.settings.fullscreen) await win.setFullscreen(true);
    if (active !== a) return;
    await openNative(
      a,
      record && (!record.duration || record.position < record.duration - 1)
        ? record.position
        : 0,
    );
  } catch (e) {
    if (revision === id) {
      if (active) {
        active.failure = String(e);
        updatePlayer();
      } else
        view(
          `${header(episodeName(episode))}<div class="state"><h3>Não foi possível reproduzir</h3><p>${escape(e)}</p>${button("Voltar aos detalhes", "back", "back")}</div>`,
        );
    }
  }
}
async function openNative(a: Active, position: number) {
  clearInterval(polling);
  observer?.disconnect();
  a.opened = Date.now();
  a.lastStatusAt = undefined;
  a.failure = undefined;
  a.snapshot = undefined;
  a.pip = false;
  a.started = false;
  a.advancing = false;
  a.generation = (a.generation ?? 0) + 1;
  await api("player_open", {
    url: a.streams[a.selected].url,
    region: region(),
    position,
    volume: library.settings.volume,
    speed: library.settings.speed,
    edition: a.edition ?? null,
  });
  if (active !== a) return;
  clearInterval(polling);
  polling = setInterval(() => poll(a), 700);
  void poll(a);
  observer?.disconnect();
  observer = new ResizeObserver(() => {
    if (active === a && !a.pip)
      void api("player_layout", { region: region() }).catch(() => {});
  });
  observer.observe($("#video-surface"));
}
function renderPlayer() {
  if (!active) return;
  const a = active;
  document.body.classList.add("player-mode");
  view(
    `<div class="player-page"><div class="player-title"><button class="glass square" data-action="back" title="Fechar player">${icon("back")}</button><div><strong>${escape(title(a.anime))}</strong><span>${seasonName(a.episode.season)} · ${episodeName(a.episode)} ${a.episode.title ? "· " + escape(a.episode.title) : ""}</span></div><div class="player-right"><button data-action="cast" class="glass square" title="Transmitir">${icon("cast")}</button><button data-action="pip" class="glass square" title="Picture-in-Picture">${icon("pip")}</button><button data-action="fullscreen" class="glass square" title="Tela cheia">${icon("fullscreen")}</button></div></div><div id="video-surface" class="video-surface"><div class="video-wait">${loading("Carregando vídeo…")}</div></div><div class="player-controls glass"><div id="player-notice" role="status"></div><div class="timeline"><span id="elapsed">0:00</span><input type="range" id="seek" min="0" max="1" value="0" step="0.5" aria-label="Progresso"><span id="duration">0:00</span></div><div class="transport"><button class="glass square" data-action="pause" id="play-pause" title="Pausar">${icon("pause", 23)}</button><button class="glass square" data-action="next" title="Próximo episódio">${icon("next")}</button><label class="volume">${icon("volume")}<input type="range" id="volume" min="0" max="100" value="${library.settings.volume}" aria-label="Volume"></label><div class="track-controls"><select id="stream" aria-label="Versão de áudio">${a.streams.map((s, i) => `<option value="${i}" ${i === a.selected ? "selected" : ""}>${escape(s.audio)}</option>`).join("")}</select><select id="speed" aria-label="Velocidade">${[0.5, 0.75, 1, 1.25, 1.5, 2].map((n) => `<option value="${n}" ${n === library.settings.speed ? "selected" : ""}>${n}×</option>`).join("")}</select><select id="audio-track" aria-label="Faixa de áudio" hidden></select><select id="subtitle-track" aria-label="Legendas" hidden></select><select id="video-track" aria-label="Qualidade" hidden></select></div></div></div></div>`,
  );
  $("#seek").addEventListener("change", (e) =>
    control("seek", Number((e.target as HTMLInputElement).value)),
  );
  $("#volume").addEventListener("change", (e) => {
    const n = Number((e.target as HTMLInputElement).value);
    library.set("volume", n);
    control("volume", n);
  });
  $("#speed").addEventListener("change", (e) => {
    const n = Number((e.target as HTMLSelectElement).value);
    library.set("speed", n);
    control("speed", n);
  });
  $("#stream").addEventListener("change", async (e) => {
    const pos = a.snapshot?.position ?? 0;
    flush(a);
    a.selected = Number((e.target as HTMLSelectElement).value);
    a.edition = undefined;
    try {
      await openNative(a, pos);
    } catch (error) {
      a.failure = String(error);
      updatePlayer();
    }
  });
  for (const [selector, action] of [
    ["#audio-track", "audio"],
    ["#subtitle-track", "subtitle"],
    ["#video-track", "quality"],
  ])
    $(selector).addEventListener("change", (e) =>
      control(action, Number((e.target as HTMLSelectElement).value)),
    );
  $(".track-controls").insertAdjacentHTML(
    "beforeend",
    '<select id="edition-track" aria-label="Qualidade do stream" hidden></select>',
  );
  $("#edition-track").addEventListener("change", async (e) => {
    const position = a.snapshot?.position ?? 0;
    flush(a);
    a.edition = Number((e.target as HTMLSelectElement).value);
    try {
      await openNative(a, position);
    } catch (error) {
      a.failure = String(error);
      updatePlayer();
    }
  });
  updatePlayer();
}
function updatePlayer() {
  const a = active;
  if (!a || !$("#player-notice")) return;
  const s = a.snapshot;
  const notice = $("#player-notice");
  notice.innerHTML = a.failure
    ? `${escape(a.failure)} ${button("Tentar novamente", "player-retry", "refresh")}`
    : a.cast
      ? `Transmitindo para ${escape(a.cast.name)} ${button("Encerrar transmissão", "cast-stop")}`
      : a.pip
        ? "Reproduzindo em janela flutuante"
        : s?.buffering
          ? "Carregando vídeo…"
          : s?.ended
            ? "Episódio concluído"
            : s?.hwdec
              && s.hwdec !== "no" ? `Aceleração de hardware · ${escape(s.hwdec)}`
              : "";
  if (a.failure) {
    $(".video-wait").innerHTML =
      `<div class="state"><h3>Reprodução interrompida</h3><p>${escape(a.failure)}</p></div>`;
  }
  if (!s) return;
  $("#elapsed").textContent = time(s.position);
  $("#duration").textContent = time(s.duration);
  const seek = $<HTMLInputElement>("#seek");
  seek.max = String(s.duration || 1);
  if (document.activeElement !== seek) seek.value = String(s.position);
  $("#play-pause").innerHTML = icon(s.paused ? "play" : "pause", 23);
  $("#play-pause").title = s.paused ? "Reproduzir" : "Pausar";
  for (const [type, selector, label] of [
    ["audio", "#audio-track", "Áudio"],
    ["sub", "#subtitle-track", "Legendas"],
    ["video", "#video-track", "Qualidade"],
  ]) {
    const select = $<HTMLSelectElement>(selector);
    const tracks = (s.tracks || []).filter((t) => t.type === type);
    select.hidden = type === "sub" ? !tracks.length : tracks.length < 2;
    const options = `${type === "sub" ? '<option value="0">Sem legendas</option>' : ""}${tracks.map((t) => `<option value="${t.id}" ${t.selected ? "selected" : ""}>${escape(t.title || t.lang || (t["demux-h"] ? t["demux-h"] + "p" : `${label} ${t.id}`))}</option>`).join("")}`;
    if (document.activeElement !== select && select.innerHTML !== options)
      select.innerHTML = options;
  }
  const quality = $<HTMLSelectElement>("#edition-track");
  const editions = s.editions ?? [];
  quality.hidden = editions.length < 2;
  if (editions.length > 1) $<HTMLSelectElement>("#video-track").hidden = true;
  if (document.activeElement !== quality)
    quality.innerHTML = editions
      .map(
        (e) =>
          `<option value="${e.id}" ${e.id === s.current_edition ? "selected" : ""}>${escape(e.title || `Qualidade ${e.id + 1}`)}</option>`,
      )
      .join("");
}
async function poll(a: Active) {
  if (active !== a || pollBusy) return;
  pollBusy = true;
  const generation = a.generation;
  try {
    if (a.cast) {
      const deviceId = a.cast.id;
      const remote = await api<{
        state: string;
        position: number | null;
        duration: number | null;
      }>("cast_status", { id: deviceId });
      if (active !== a || a.cast?.id !== deviceId) return;
      const prior = a.snapshot;
      a.snapshot = {
        position: remote.position ?? prior?.position ?? 0,
        duration: remote.duration ?? prior?.duration ?? 0,
        paused: remote.state === "PAUSED_PLAYBACK",
        buffering: remote.state === "TRANSITIONING",
        ended: false,
        idle: remote.state === "STOPPED",
        tracks: [],
        volume: library.settings.volume,
        speed: 1,
        hwdec: null,
        editions: [],
        current_edition: null,
      };
      if (remote.position != null && remote.position > 0) a.started = true;
      if (
        a.started &&
        remote.position != null &&
        Date.now() - a.lastSaved > 5000
      )
        flush(a);
      if (remote.state === "STOPPED")
        a.failure = "A reprodução remota foi interrompida.";
      updatePlayer();
      return;
    }
    const s = await api<Snapshot>("player_status");
    if (active !== a || generation !== a.generation) return;
    a.lastStatusAt = Date.now();
    a.snapshot = s;
    if (s.position > 0.1 && !s.idle) a.started = true;
    if (a.started && (Date.now() - a.lastSaved > 4000 || s.ended)) flush(a);
    if (
      (s.idle || (!s.duration && !s.position)) &&
      Date.now() - a.opened > 60000
    ) {
      a.failure = "O vídeo não carregou. Verifique a conexão.";
      clearInterval(polling);
      await api("player_close");
    }
    updatePlayer();
    if (s.ended && a.started && library.settings.autoNext && !a.advancing) {
      a.advancing = true;
      await advance(a);
    }
  } catch (e) {
    if (
      active === a &&
      generation === a.generation &&
      (String(e).startsWith("O mecanismo de vídeo encerrou") ||
        Date.now() - (a.started ? a.lastStatusAt ?? a.opened : a.opened) >
          (a.started ? 12000 : 60000))
    ) {
      a.failure = String(e);
      updatePlayer();
      clearInterval(polling);
    }
  } finally {
    pollBusy = false;
  }
}
async function advance(a: Active) {
  const list = ordered(a.episodes);
  const index = list.findIndex((e) => e.id === a.episode.id);
  const next = list[index + 1];
  if (!next || index < 0) {
    toast("Você chegou ao último episódio disponível.");
    return;
  }
  await loadPlayback(
    a.anime,
    next,
    a.episodes,
    undefined,
    a.streams[a.selected].audio,
  );
}
async function control(action: string, value?: number) {
  if (!active) return;
  try {
    if (active.cast) {
      const remote =
        action === "seek" ? "seek" : action === "pause" ? "pause" : "";
      if (remote)
        await api("cast_control", {
          id: active.cast.id,
          action: remote,
          position: value == null ? null : Math.floor(value),
        });
      else toast("Este controle depende da televisão.");
    } else await api("player_control", { action, value: value ?? null });
  } catch (e) {
    toast(e);
  }
}
async function retryPlayer() {
  const a = active;
  if (!a) return;
  const position = a.snapshot?.position ?? 0;
  try {
    const data =
      a.anime.id === demoId
        ? demoPlayback
        : (await api<{ data: Playback }>("episode", { id: a.episode.id })).data;
    if (active !== a) return;
    const audio = a.streams[a.selected].audio;
    a.streams = streamOptions(data);
    if (!a.streams.length) throw "Nenhuma faixa disponível.";
    a.selected = Math.max(
      0,
      a.streams.findIndex((s) => s.audio === audio),
    );
    a.edition = undefined;
    renderPlayer();
    await openNative(a, position);
  } catch (e) {
    a.failure = String(e);
    updatePlayer();
  }
}
async function openHistory(animeId: string) {
  const record = library.history.find((r) => r.anime.id === animeId);
  if (!record) return;
  try {
    await openDetail(record.anime);
    const d = currentDetail;
    const episode = d?.series.episodes.find((e) => e.id === record.episode.id);
    if (d && episode) await loadPlayback(d.anime, episode, d.series.episodes);
    else toast("Este episódio não está mais disponível.");
  } catch (e) {
    toast(e);
  }
}
async function openHomeEpisode(id: string) {
  const token = ++revision;
  try {
    const { data } = await api<{ data: Playback }>("episode", { id });
    if (revision !== token) return;
    if (!data.anime) throw "O episódio não possui uma série associada.";
    await openDetail(data.anime);
    const d = currentDetail;
    const episode = d?.series.episodes.find((e) => e.id === id);
    if (d && episode)
      await loadPlayback(d.anime, episode, d.series.episodes, data);
    else toast("Episódio indisponível.");
  } catch (e) {
    toast(e);
  }
}

type Device = { id: string; name: string };
let devices: Device[] = [];
function closeModal() {
  $("#modal").innerHTML = "";
  if (active && !active.cast) void api("player_visibility", { visible: true });
}
async function castDialog() {
  if (!active) return;
  await api("player_visibility", { visible: false });
  $("#modal").innerHTML =
    `<div class="overlay"><div class="dialog glass" role="dialog" aria-modal="true"><div class="section-head"><h2>Transmitir episódio</h2><button class="square glass" data-action="modal-close" title="Fechar">${icon("close")}</button></div><p>Dispositivos DLNA na sua rede local</p><div id="devices">${loading("Procurando dispositivos…")}</div>${button("Buscar novamente", "cast", "refresh")}</div></div>`;
  try {
    devices = await api<Device[]>("cast_discover");
    if (!$("#devices")) return;
    $("#devices").innerHTML = devices.length
      ? devices
          .map(
            (d, i) =>
              `<button class="device glass" data-action="cast-device" data-id="${i}">${icon("cast")} ${escape(d.name)}</button>`,
          )
          .join("")
      : "<p>Nenhum dispositivo compatível encontrado.</p>";
  } catch (e) {
    if ($("#devices")) $("#devices").innerHTML = `<p>${escape(e)}</p>`;
  }
}
async function castTo(index: number) {
  const a = active;
  const device = devices[index];
  if (!a || !device) return;
  try {
    await api("cast_start", { id: device.id, url: a.streams[a.selected].url });
    if (active !== a) return;
    flush(a);
    const position = a.snapshot?.position ?? 0;
    await api("player_close");
    a.cast = device;
    a.failure = undefined;
    clearInterval(polling);
    polling = setInterval(() => poll(a), 2000);
    closeModal();
    updatePlayer();
    if (position > 1)
      await api("cast_control", {
        id: device.id,
        action: "seek",
        position: Math.floor(position),
      }).catch(toast);
    toast("Episódio enviado para " + device.name);
  } catch (e) {
    toast(e);
  }
}

document.addEventListener("click", async (event) => {
  const target = (event.target as HTMLElement).closest<HTMLButtonElement>(
    "button",
  );
  if (!target) return;
  if (target.dataset.nav) {
    await navigate(target.dataset.nav as Page);
    return;
  }
  const action = target.dataset.action;
  const id = target.dataset.id || "";
  try {
    switch (action) {
      case "home":
      case "catalog":
      case "search":
        await navigate(action);
        if (action === "search") $("#query")?.focus();
        break;
      case "retry":
        await loadHome();
        break;
      case "catalog-retry":
        await loadCatalog(false);
        break;
      case "more":
        catalogPage++;
        await loadCatalog(false);
        break;
      case "detail": {
        const item = items.get(id);
        if (item) await openDetail(item);
        break;
      }
      case "detail-retry": {
        const item = items.get($("#view").dataset.retry || "");
        if (item) await openDetail(item);
        break;
      }
      case "home-episode":
        await openHomeEpisode(id);
        break;
      case "back":
        if (page === "player") {
          await stopPlayback();
          if (currentDetail) {
            activate("detail");
            renderDetail();
          } else await navigate(previous);
        } else
          await navigate(
            previous === "detail" || previous === "player" ? "home" : previous,
          );
        break;
      case "favorite":
        if (currentDetail) {
          library.toggle(currentDetail.anime);
          renderDetail();
        }
        break;
      case "resume":
        await openHistory(id);
        break;
      case "remove-history":
        library.remove(id);
        renderWatching();
        break;
      case "play":
        if (currentDetail) {
          const e = currentDetail.series.episodes.find((e) => e.id === id);
          if (e)
            await loadPlayback(
              currentDetail.anime,
              e,
              currentDetail.series.episodes,
            );
        }
        break;
      case "pause":
        if (active?.cast) {
          await api("cast_control", {
            id: active.cast.id,
            action: active.snapshot?.paused ? "play" : "pause",
            position: null,
          });
          if (active.snapshot) active.snapshot.paused = !active.snapshot.paused;
          updatePlayer();
        } else await control("pause");
        break;
      case "next":
        if (active) await advance(active);
        break;
      case "fullscreen":
        await win.setFullscreen(!(await win.isFullscreen()));
        break;
      case "pip":
        if (active && !active.cast) {
          const a = active;
          await api("player_pip", { enabled: !a.pip, region: region() });
          a.pip = !a.pip;
          updatePlayer();
        }
        break;
      case "player-retry":
        await retryPlayer();
        break;
      case "demo": {
        const sample = { id: demoId, number: 1 };
        currentDetail = null;
        await loadPlayback(
          { id: demoId, titles: { BR: "Teste de reprodução Apple HLS" } },
          sample,
          [sample],
          demoPlayback,
        );
        break;
      }
      case "cast":
        await castDialog();
        break;
      case "cast-device":
        await castTo(Number(id));
        break;
      case "cast-stop":
        if (active?.cast) {
          const a = active;
          await api("cast_control", {
            id: a.cast!.id,
            action: "stop",
            position: null,
          });
          a.cast = undefined;
          a.failure = undefined;
          await openNative(a, a.snapshot?.position || 0);
        }
        break;
      case "modal-close":
        closeModal();
        break;
    }
  } catch (e) {
    toast(e);
  }
});
document.addEventListener("keydown", async (event) => {
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "k") {
    event.preventDefault();
    await navigate("search");
    $("#query")?.focus();
    return;
  }
  if (event.key === "Escape") {
    if ($("#modal").innerHTML) closeModal();
    else if (page === "detail" || page === "player")
      $('[data-action="back"]')?.click();
    return;
  }
  if (
    !active ||
    (event.target as HTMLElement).matches("input,select,textarea,button")
  )
    return;
  switch (event.key.toLowerCase()) {
    case " ":
      event.preventDefault();
      await control("pause");
      break;
    case "arrowleft":
    case "arrowright":
      event.preventDefault();
      await control(
        "seek",
        Math.max(
          0,
          (active.snapshot?.position || 0) +
            (event.key === "ArrowLeft" ? -10 : 10),
        ),
      );
      break;
    case "f":
      $('[data-action="fullscreen"]')?.click();
      break;
    case "p":
      $('[data-action="pip"]')?.click();
      break;
  }
});
document.addEventListener(
  "error",
  (event) => {
    if (event.target instanceof HTMLImageElement)
      event.target.style.display = "none";
  },
  true,
);
void win.onCloseRequested(() => {
  if (active) flush(active);
});
let reflectFrame = 0;
document.addEventListener("pointermove", (event) => {
  const glass = (event.target as HTMLElement).closest<HTMLElement>(".glass");
  if (!glass || reflectFrame) return;
  reflectFrame = requestAnimationFrame(() => {
    const box = glass.getBoundingClientRect();
    glass.style.setProperty("--glass-x", `${(event.clientX - box.left) / box.width * 100}%`);
    glass.style.setProperty("--glass-y", `${(event.clientY - box.top) / box.height * 100}%`);
    reflectFrame = 0;
  });
}, { passive: true });
void navigate("home");
