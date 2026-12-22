import type { Anime, RecordItem, Settings } from "./model";

function read<T>(key: string, fallback: T): T {
  const raw = localStorage.getItem(key);
  if (!raw) return fallback;
  try {
    const parsed = JSON.parse(raw);
    if (
      parsed === null ||
      (Array.isArray(fallback) && !Array.isArray(parsed)) ||
      (!Array.isArray(fallback) &&
        (typeof parsed !== "object" || Array.isArray(parsed)))
    )
      throw new Error("Formato inválido");
    return parsed as T;
  } catch {
    throw new Error(
      "Não foi possível ler os dados locais. Os dados existentes foram preservados.",
    );
  }
}

export class Library {
  favorites = read<Anime[]>("yume.favorites", []);
  history = read<RecordItem[]>("yume.history", []);
  settings = {
    fullscreen: true,
    volume: 85,
    speed: 1,
    autoNext: true,
    ...read<Partial<Settings>>("yume.settings", {}),
  };

  toggle(anime: Anime) {
    const next = this.favorites.some((a) => a.id === anime.id)
      ? this.favorites.filter((a) => a.id !== anime.id)
      : [anime, ...this.favorites];
    localStorage.setItem("yume.favorites", JSON.stringify(next));
    this.favorites = next;
  }
  save(record: RecordItem) {
    if (
      !Number.isFinite(record.position) ||
      record.position < 0 ||
      !Number.isFinite(record.duration) ||
      record.duration < 0
    )
      return;
    const validated = {
      ...record,
      position:
        record.duration > 0
          ? Math.min(record.position, record.duration)
          : record.position,
    };
    const next = [
      validated,
      ...this.history.filter((r) => r.anime.id !== record.anime.id),
    ];
    localStorage.setItem("yume.history", JSON.stringify(next));
    this.history = next;
  }
  remove(animeId: string) {
    const next = this.history.filter((r) => r.anime.id !== animeId);
    localStorage.setItem("yume.history", JSON.stringify(next));
    this.history = next;
  }
  set<K extends keyof Settings>(key: K, value: Settings[K]) {
    const next = { ...this.settings, [key]: value };
    localStorage.setItem("yume.settings", JSON.stringify(next));
    this.settings = next;
  }
}
