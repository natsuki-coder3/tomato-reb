export interface Anime {
  id: string;
  titles: Record<string, string>;
  audio?: string;
  poster_src?: string;
  poster_srcset?: string;
  season?: number;
  number?: number;
}
export interface Episode {
  id: string;
  season?: number | null;
  number: number;
  title?: string;
  still_src?: string;
  synopsis?: string;
}
export interface Series {
  format?: string;
  hero?: Anime & {
    synopsis?: string;
    backdrop_src?: string;
    genres?: string[];
    score?: number;
    status?: string;
    age_rating?: string;
  };
  seasons?: { title?: string; number: number }[];
  episodes: Episode[];
  relations?: { items: Anime[] };
}
export interface Stream {
  audio: string;
  url?: string;
  is_offline: boolean;
  qualities?: string[];
}
export interface Playback {
  anime?: Anime;
  streams: Stream[];
  id?: string;
  number?: number;
  season?: number;
  title?: string;
}
export interface Catalog {
  data: Anime[];
  meta: {
    current_page: number;
    last_page: number;
    total: number;
    genres?: string[];
  };
}
export interface Home {
  carousels: { key: string; items: Anime[] }[];
}
export interface Track {
  id: number;
  type: "video" | "audio" | "sub";
  title?: string;
  lang?: string;
  selected?: boolean;
  "demux-w"?: number;
  "demux-h"?: number;
}
export interface Snapshot {
  position: number;
  duration: number;
  paused: boolean;
  buffering: boolean;
  ended: boolean;
  idle: boolean;
  tracks: Track[] | null;
  volume: number;
  speed: number;
  hwdec: string | null;
  editions: { id: number; title?: string }[] | null;
  current_edition: number | null;
}
export interface RecordItem {
  anime: Anime;
  episode: Episode;
  position: number;
  duration: number;
  updated: number;
  audio?: string;
}
export interface Settings {
  fullscreen: boolean;
  volume: number;
  speed: number;
  autoNext: boolean;
}

export function title(anime: Anime): string {
  return (
    anime.titles.BR ||
    anime.titles.JP ||
    anime.titles.US ||
    Object.values(anime.titles).sort()[0] ||
    anime.id
  );
}
export function secureUrl(raw?: string): string {
  try {
    const url = new URL(raw || "");
    return url.protocol === "https:" && !url.username && !url.password
      ? url.href
      : "";
  } catch {
    return "";
  }
}
export function cover(anime: Anime): string {
  const thumbnail = anime.poster_srcset
    ?.split(",")
    .map((x) => x.trim().split(/\s+/))
    .find((x) => x[1] === "185w");
  return secureUrl(thumbnail?.[0]) || secureUrl(anime.poster_src);
}
export const seasonName = (season?: number | null) =>
  season == null ? "Temporada não informada" : `Temporada ${season}`;
export const episodeName = (episode: Episode) =>
  `Episódio ${episode.number.toLocaleString("pt-BR")}`;
export function ordered(episodes: Episode[]): Episode[] {
  return [...episodes].sort((a, b) =>
    (a.season ?? Infinity) === (b.season ?? Infinity)
      ? a.number - b.number
      : (a.season ?? Infinity) - (b.season ?? Infinity),
  );
}
export function streamOptions(playback: Playback): Stream[] {
  return playback.streams
    .filter((s) => !s.is_offline && secureUrl(s.url))
    .sort(
      (a, b) => Number(b.audio === "dublado") - Number(a.audio === "dublado"),
    );
}
export function time(seconds: number): string {
  const n = Math.max(0, Math.floor(seconds || 0));
  const m = Math.floor(n / 60);
  const s = String(n % 60).padStart(2, "0");
  return m >= 60
    ? `${Math.floor(m / 60)}:${String(m % 60).padStart(2, "0")}:${s}`
    : `${m}:${s}`;
}
