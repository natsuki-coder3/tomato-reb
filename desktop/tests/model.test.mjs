import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import {
  ordered,
  secureUrl,
  streamOptions,
  title,
  time,
} from "../src/model.ts";
import { Library } from "../src/store.ts";

const details = JSON.parse(
  fs.readFileSync(new URL("./fixtures/series.json", import.meta.url), "utf8"),
).data;
const data = JSON.parse(
  fs.readFileSync(new URL("./fixtures/catalog.json", import.meta.url), "utf8"),
);

test("original title, seasons and catalogue fixture", () => {
  assert.equal(title(data.data[0]), data.data[0].titles.BR);
  assert.equal(details.hero.titles.BR, "The Quintessential Quintuplets");
  const episodes = ordered(details.episodes);
  assert.ok(episodes.length > 1);
  assert.ok(episodes[0].season <= episodes.at(-1).season);
  assert.deepEqual(
    ordered([
      { season: null, number: 1 },
      { season: 2, number: 2 },
      { season: 2, number: 1 },
    ]).map((e) => e.number),
    [1, 2, 1],
  );
});

test("only HTTPS online playback and dubbed version priority", () => {
  const playback = {
    streams: [
      { audio: "legendado", url: "https://example.org/a", is_offline: false },
      { audio: "dublado", url: "https://example.org/b", is_offline: false },
      { audio: "offline", url: "https://example.org/c", is_offline: true },
      { audio: "bad", url: "http://example.org/d", is_offline: false },
    ],
  };
  assert.deepEqual(
    streamOptions(playback).map((e) => e.audio),
    ["dublado", "legendado"],
  );
  assert.equal(secureUrl("file:///C:/secret"), "");
  assert.equal(secureUrl("https://user:pass@example.org/a"), "");
  assert.equal(time(3661.5), "1:01:01");
});

test("favorites, history and settings persist; replacing an episode does not duplicate an anime", () => {
  const memory = new Map();
  globalThis.localStorage = {
    getItem: (key) => memory.get(key) ?? null,
    setItem: (key, value) => memory.set(key, value),
  };
  const library = new Library();
  const anime = data.data[0];
  library.toggle(anime);
  library.set("volume", 42);
  library.save({
    anime,
    episode: details.episodes[0],
    position: 40,
    duration: 200,
    updated: 1,
  });
  library.save({
    anime,
    episode: details.episodes[1],
    position: 20,
    duration: 200,
    updated: 2,
  });
  const restored = new Library();
  assert.equal(restored.history.length, 1);
  assert.equal(restored.history[0].position, 20);
  assert.equal(restored.favorites[0].id, anime.id);
  assert.equal(restored.settings.volume, 42);
  restored.toggle(anime);
  restored.remove(anime.id);
  assert.equal(new Library().history.length, 0);
  assert.equal(new Library().favorites.length, 0);
});
