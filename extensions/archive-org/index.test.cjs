const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const code = fs.readFileSync(path.join(__dirname, "index.js"), "utf8");

const files = [
  { name: "cd1/01 A.flac", source: "original", format: "24bit Flac", size: "9000", length: "10", title: "Áo Xanh", artist: "Ca Sĩ", album: "Tập 1", track: "01/02" },
  { name: "cd1/01 A.mp3", source: "derivative", original: "cd1/01 A.flac", format: "VBR MP3", size: "250000", length: "00:10" },
  { name: "cd1/01 A_64kb.mp3", source: "derivative", original: "cd1/01 A.flac", bitrate: "64", size: "80000", length: "00:10" },
  { name: "cd1/02_B.shn", source: "original", size: "9000" },
  { name: "cd1/02_B.ogg", source: "derivative", original: "cd1/02_B.shn", bitrate: "96", size: "500" },
  { name: "locked.flac", source: "original", private: "true", size: "1" },
  { name: "cover.jpg", source: "original", size: "1" }
];

function load(options = {}) {
  const requests = [];
  const downloads = [];
  let extension;
  const sandbox = {
    // Like the engine, which publishes the provider as a global.
    registerExtension: value => { extension = value; sandbox.extension = value; },
    http: { get(url) {
      requests.push(url);
      const body = url.includes("/advancedsearch.php") ? { response: { docs: options.docs || [] } } : options.item || {
        server: "ia1.us.archive.org", dir: "/1/items/tape",
        metadata: { identifier: "tape", title: "The Tape", creator: ["Ca Sĩ", "Band"], date: "1999-01-02", collection: options.collection || "etree" },
        files
      };
      return { ok: true, status: 200, body: JSON.stringify(body) };
    } },
    file: { download(url, target, opts) {
      downloads.push({ url, target });
      opts.onProgress(50, 100);
      return options.failFirst && downloads.length === 1 ? { success: false, error: "HTTP 503" } : { success: true, path: target };
    } }
  };
  vm.runInNewContext(code, sandbox);
  return { extension, requests, downloads };
}
const plain = value => JSON.parse(JSON.stringify(value));

test("groups the variants of a recording and hides locked files", () => {
  const album = plain(load().extension.getAlbum("tape"));
  assert.deepEqual(album.tracks.map(track => [track.id, track.name, track.audio_quality, track.duration_ms]), [
    ["tape/cd1/01 A.flac", "Áo Xanh", "FLAC", 10000],
    ["tape/cd1/02_B.ogg", "B", "OGG 96k", 0]
  ]);
  assert.equal(album.tracks[0].track_number, 1);
  assert.equal(album.tracks[0].preview_url, "https://archive.org/download/tape/cd1/01%20A.mp3");
  assert.equal(album.artists, "Ca Sĩ, Band");
});

test("each quality picks its variant and falls back when it is missing", () => {
  const pick = (id, quality) => {
    const { extension, downloads } = load();
    const progress = [];
    const result = extension.download(id, quality, "/music/song.flac", value => progress.push(value));
    assert.equal(result.success, true);
    assert.deepEqual(progress, [50]);
    assert.equal(result.file_path, downloads[0].target);
    return [decodeURIComponent(downloads[0].url.split("/tape/")[1]), result.actual_extension];
  };
  assert.deepEqual(pick("tape/cd1/01 A.flac", "LOSSLESS"), ["cd1/01 A.flac", ".flac"]);
  assert.deepEqual(pick("tape/cd1/01 A.flac", "hires"), ["cd1/01 A.flac", ".flac"]);
  assert.deepEqual(pick("tape/cd1/01 A.flac", "HIGH"), ["cd1/01 A.mp3", ".mp3"]);
  assert.deepEqual(pick("tape/cd1/01 A.flac", "LIGHT"), ["cd1/01 A_64kb.mp3", ".mp3"]);
  assert.deepEqual(pick("tape/cd1/02_B.ogg", "LOSSLESS"), ["cd1/02_B.ogg", ".ogg"]);
});

test("a failed download retries the storage server", () => {
  const { extension, downloads } = load({ failFirst: true });
  assert.equal(extension.download("tape/cd1/01 A.flac", "LOSSLESS", "/m/a", null).success, true);
  assert.equal(downloads[1].url, "https://ia1.us.archive.org/1/items/tape/cd1/01%20A.flac");
});

test("stream-only items are never downloaded", () => {
  const { extension, downloads } = load({ collection: ["GratefulDead", "stream_only"] });
  assert.equal(extension.download("tape/cd1/01 A.flac", "HIGH", "/m/a", null).success, false);
  assert.equal(downloads.length, 0);
  assert.match(extension.getTrack("tape/cd1/01 A.flac").audio_quality, /^FLAC · stream only$/);
});

test("links resolve to a track or an album", () => {
  const { extension } = load();
  assert.equal(extension.handleUrl("https://archive.org/details/tape").tracks.length, 2);
  assert.equal(extension.handleUrl("https://archive.org/download/tape/cd1/01%20A.mp3").track.id, "tape/cd1/01 A.flac");
  assert.throws(() => extension.handleUrl("https://archive.org/about/"), /not an archive\.org item/i);
});

test("search keeps only tracks naming every word, then lists items", () => {
  const { extension, requests } = load({ docs: [
    { identifier: "other", title: "Something" }, { identifier: "tape", title: "The Tape", creator: "Ca Sĩ" }
  ] });
  const found = plain(extension.customSearch('ca si "xanh"', { limit: 5 }));
  assert.deepEqual(found.filter(row => row.item_type === "track").map(row => row.name), ["Áo Xanh", "Áo Xanh"]);
  assert.deepEqual(found.filter(row => row.item_type === "album").map(row => row.id), ["other", "tape"]);
  const queries = requests.filter(url => url.includes("advancedsearch")).map(decodeURIComponent);
  assert.match(queries[0], /\(title:"ca" OR creator:"ca"\) AND/);
  assert.match(queries[1], /"ca" AND "si" AND "xanh"/);
  for (const query of queries) assert.match(query, /NOT \(access-restricted-item:true AND NOT collection:stream_only\)/);
  assert.deepEqual(plain(extension.searchTracks("???", 5)), { tracks: [], total: 0 });
});

test("only its own tracks are available", () => {
  const { extension } = load();
  assert.equal(extension.checkAvailability("", "Song", "Artist", { spotify_id: "4iV5W9uYEdYUVa79Axb7Rh" }).available, false);
  const own = extension.checkAvailability("", "", "", { track: { id: "tape/a.flac" } });
  assert.equal(own.track_id, "tape/a.flac");
  assert.equal(own.skip_fallback, true);
});
