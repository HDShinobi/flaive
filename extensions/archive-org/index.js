// Internet Archive (archive.org) extension for Flaive.
// Uses the public search, metadata and download endpoints. Track ids are
// "<item identifier>/<file path>"; the file names one variant of a recording
// and the requested quality picks among all variants of it.

const ID = "archive-org";
const HOST = "https://archive.org";
const AUDIO = /\.(flac|wav|aiff?|m4a|mp3|ogg|oga|opus)$/i;
// Masters the app cannot play. Their derivatives still group under them.
const MASTER = /\.(flac|wav|aiff?|m4a|mp3|ogg|oga|opus|shn|ape|wv|dsf|dff|wma)$/i;
const IDENTIFIER = /^[A-Za-z0-9][A-Za-z0-9._-]{0,199}$/;
const SPOKEN = ["librivoxaudio", "audio_bookspoetry", "podcasts", "audio_podcast", "radioprograms", "audio_religion"];
const SEARCH_ITEMS = 20;
// Each opened item costs one request, so only the best ones give tracks.
const SEARCH_OPENED = 3;

const items = new Map();

// ---------------------------------------------------------------- helpers

function first(value) {
  return String((Array.isArray(value) ? value[0] : value) || "").trim();
}

function joined(value) {
  return (Array.isArray(value) ? value : [value]).filter(Boolean).map(v => String(v).trim()).join(", ");
}

function getJson(url) {
  const response = http.get(url, { Accept: "application/json" });
  if (!response || !response.ok) {
    throw new Error("Archive.org answered HTTP " + ((response && (response.status || response.statusCode)) || 0));
  }
  return JSON.parse(response.body);
}

function encodePath(path) {
  return path.split("/").map(encodeURIComponent).join("/");
}

function seconds(value) {
  const text = String(value || "");
  if (/^\d+(\.\d+)?$/.test(text)) return Number(text);
  if (/^\d+(:\d{1,2}){1,2}(\.\d+)?$/.test(text)) {
    return text.split(":").reduce((total, part) => total * 60 + Number(part), 0);
  }
  return 0;
}

function words(text) {
  return String(text || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/g, "d").split(/[^\p{L}\p{N}]+/u).filter(Boolean);
}

function containsAll(wanted, text) {
  const have = words(text);
  return wanted.length > 0 && wanted.every(word => have.some(item => item.startsWith(word)));
}

function coverUrl(identifier) {
  return HOST + "/services/img/" + identifier;
}

// ---------------------------------------------------------------- variants

function extOf(file) {
  return file.name.slice(file.name.lastIndexOf(".") + 1).toLowerCase();
}

function bitrate(file) {
  const declared = parseFloat(file.bitrate);
  if (declared > 0) return declared;
  const length = seconds(file.length);
  return length > 0 ? Number(file.size || 0) * 8 / 1000 / length : 0;
}

function losslessRank(file) {
  switch (extOf(file)) {
    case "flac": return 4;
    case "m4a": return /lossless|alac/i.test(file.format || "") ? 3 : 0;
    case "wav": return 2;
    case "aif": case "aiff": return 1;
    default: return 0;
  }
}

/// Best first. A quality the recording lacks falls back to the closest one.
function rankVariants(variants, quality) {
  const size = file => Number(file.size || 0);
  const lossless = variants.filter(losslessRank)
    .sort((a, b) => losslessRank(b) - losslessRank(a) || size(b) - size(a));
  const lossy = variants.filter(file => !losslessRank(file)).sort((a, b) => bitrate(b) - bitrate(a));
  const wanted = String(quality || "").toUpperCase();
  if (wanted === "LIGHT") return lossy.reverse().concat(lossless.reverse());
  if (wanted === "HIGH" || wanted === "MP3") return lossy.concat(lossless.reverse());
  return lossless.concat(lossy);
}

function groupTracks(files) {
  const names = new Set(files.map(file => file.name));
  const groups = new Map();
  for (const file of files) {
    if (!MASTER.test(file.name || "")) continue;
    const source = file.source === "derivative" && MASTER.test(file.original || "") && names.has(file.original)
      ? file.original : file.name;
    // Uploads often hold the same song as separate originals: a.flac + a.mp3.
    const key = source.replace(/\.[^.\/]+$/, "").replace(/_(64kb|vbr)$/i, "").toLowerCase();
    const group = groups.get(key) || { source, all: [], playable: [] };
    group.all.push(file);
    if (AUDIO.test(file.name) && String(file.private) !== "true") group.playable.push(file);
    groups.set(key, group);
  }
  return [...groups.values()].filter(group => group.playable.length);
}

// ---------------------------------------------------------------- items

function loadItem(identifier) {
  if (!IDENTIFIER.test(identifier)) throw new Error("Not an Archive.org item");
  const cached = items.get(identifier);
  if (cached) return cached;
  const data = getJson(HOST + "/metadata/" + identifier);
  if (!data || !data.metadata || !Array.isArray(data.files)) throw new Error("Archive.org item not found");
  const collections = [].concat(data.metadata.collection || []);
  const item = {
    identifier,
    meta: data.metadata,
    groups: groupTracks(data.files),
    streamOnly: collections.includes("stream_only"),
    mirror: data.server && data.dir ? "https://" + data.server + encodePath(data.dir) + "/" : ""
  };
  if (items.size >= 30) items.delete(items.keys().next().value);
  items.set(identifier, item);
  return item;
}

function toTrack(item, group, index) {
  const tag = name => {
    for (const file of group.all) if (first(file[name])) return first(file[name]);
    return "";
  };
  const best = rankVariants(group.playable, "LOSSLESS")[0];
  const stem = group.source.replace(/^.*\//, "").replace(/\.[^.]+$/, "").replace(/_/g, " ");
  const track = tag("track").match(/\d+/);
  const disc = tag("disc").match(/\d+/) || group.source.match(/(?:^|\/)(?:cd|dis[ck])\s*(\d+)/i);
  const length = Math.max(0, ...group.all.map(file => seconds(file.length)));
  const cover = coverUrl(item.identifier);
  return {
    id: item.identifier + "/" + best.name,
    name: tag("title") || stem.replace(/^\d{1,3}[\s.\-]+(?=\S)/, "") || stem,
    artists: tag("artist") || tag("creator") || joined(item.meta.creator) || "Archive.org",
    album_name: tag("album") || first(item.meta.title) || item.identifier,
    album_artist: joined(item.meta.creator),
    album_id: item.identifier,
    duration_ms: Math.round(length * 1000),
    track_number: track ? Number(track[0]) : index + 1,
    disc_number: disc ? Number(disc[1] || disc[0]) : 1,
    total_tracks: item.groups.length,
    release_date: first(item.meta.date).slice(0, 10) || first(item.meta.year),
    genre: tag("genre"),
    cover_url: cover,
    images: cover,
    preview_url: HOST + "/download/" + item.identifier + "/" + encodePath(rankVariants(group.playable, "HIGH")[0].name),
    audio_quality: (losslessRank(best) ? extOf(best).toUpperCase().replace("M4A", "ALAC")
      : extOf(best).toUpperCase() + (bitrate(best) ? " " + Math.round(bitrate(best)) + "k" : "")) +
      (item.streamOnly ? " · stream only" : ""),
    item_type: "track",
    provider_id: ID
  };
}

function toAlbum(item) {
  const cover = coverUrl(item.identifier);
  const tracks = item.groups.map((group, index) => toTrack(item, group, index));
  return {
    id: item.identifier,
    name: first(item.meta.title) || item.identifier,
    artists: joined(item.meta.creator) || "Archive.org",
    cover_url: cover,
    images: cover,
    release_date: first(item.meta.date).slice(0, 10) || first(item.meta.year),
    total_tracks: tracks.length,
    album_type: "album",
    provider_id: ID,
    tracks
  };
}

function findGroup(item, path) {
  return item.groups.find(group => group.all.some(file => file.name === path));
}

function parseTrackId(id) {
  const text = String(id || "").trim();
  const slash = text.indexOf("/");
  if (slash <= 0 || !IDENTIFIER.test(text.slice(0, slash)) || !AUDIO.test(text)) return null;
  return { identifier: text.slice(0, slash), path: text.slice(slash + 1) };
}

// ---------------------------------------------------------------- search

function queryItems(match, limit) {
  // Every file of a restricted item is locked, unless it may be streamed.
  const q = "mediatype:(audio OR etree) AND NOT collection:(" + SPOKEN.join(" OR ") + ")" +
    " AND NOT (access-restricted-item:true AND NOT collection:stream_only) AND (" + match + ")";
  const fields = ["identifier", "title", "creator", "date"].map(name => "fl%5B%5D=" + name).join("&");
  const data = getJson(HOST + "/advancedsearch.php?q=" + encodeURIComponent(q) + "&" + fields +
    "&sort%5B%5D=downloads%20desc&rows=" + limit + "&output=json");
  const docs = (data && data.response && data.response.docs) || [];
  return docs.filter(doc => IDENTIFIER.test(doc.identifier || ""));
}

function findItems(query, limit) {
  const wanted = words(query);
  if (!wanted.length) return [];
  // Items naming every word first. Song titles usually sit only in the
  // description, so a query that names no item searches everything.
  const named = queryItems(wanted.map(word => '(title:"' + word + '" OR creator:"' + word + '")').join(" AND "), limit);
  if (named.length >= SEARCH_OPENED) return named;
  const seen = new Set(named.map(doc => doc.identifier));
  const broad = queryItems(wanted.map(word => '"' + word + '"').join(" AND "), limit);
  return named.concat(broad.filter(doc => !seen.has(doc.identifier))).slice(0, limit);
}

function matchingTracks(docs, query, limit) {
  const wanted = words(query);
  const downloadable = [];
  const streamOnly = [];
  for (const doc of docs.slice(0, SEARCH_OPENED)) {
    if (downloadable.length >= limit) break;
    let item;
    try { item = loadItem(doc.identifier); } catch (error) { continue; }
    item.groups.forEach((group, index) => {
      const track = toTrack(item, group, index);
      if (containsAll(wanted, track.name + " " + track.artists + " " + track.album_name)) {
        (item.streamOnly ? streamOnly : downloadable).push(track);
      }
    });
  }
  return downloadable.concat(streamOnly).slice(0, limit);
}

function searchTracks(query, limit) {
  const tracks = matchingTracks(findItems(query, SEARCH_ITEMS), query, limit || 20);
  return { tracks, total: tracks.length };
}

function customSearch(query, options) {
  const limit = (options && options.limit) || 20;
  const docs = findItems(query, SEARCH_ITEMS);
  return matchingTracks(docs, query, limit).concat(docs.map(doc => ({
    id: doc.identifier,
    name: first(doc.title) || doc.identifier,
    artists: joined(doc.creator) || "Archive.org",
    album_name: first(doc.title),
    album_type: "album",
    release_date: first(doc.date).slice(0, 10),
    cover_url: coverUrl(doc.identifier),
    images: coverUrl(doc.identifier),
    item_type: "album",
    provider_id: ID
  })));
}

// ---------------------------------------------------------------- lookups

function getTrack(id) {
  const parsed = parseTrackId(id);
  if (!parsed) return null;
  const item = loadItem(parsed.identifier);
  const group = findGroup(item, parsed.path);
  return group ? toTrack(item, group, item.groups.indexOf(group)) : null;
}

function getAlbum(id) {
  return toAlbum(loadItem(String(id)));
}

function parseUrl(url) {
  const match = /^https?:\/\/(?:www\.)?archive\.org\/(?:details|download|metadata|embed|stream)\/([^\/?#]+)(?:\/([^?#]*))?/i
    .exec(String(url).trim());
  if (!match) return null;
  let path = "";
  try { path = decodeURIComponent((match[2] || "").replace(/\+/g, " ")); } catch (error) {}
  return { identifier: match[1], path };
}

function handleURL(url) {
  const parsed = parseUrl(url);
  if (!parsed || !IDENTIFIER.test(parsed.identifier)) throw new Error("Not an Archive.org item link");
  const item = loadItem(parsed.identifier);
  if (!item.groups.length) throw new Error("This Archive.org item has no audio the app can play");
  const group = parsed.path && findGroup(item, parsed.path);
  if (group) return { type: "track", track: toTrack(item, group, item.groups.indexOf(group)) };
  const album = toAlbum(item);
  return { type: "album", id: album.id, name: album.name, cover_url: album.cover_url, album, tracks: album.tracks };
}

// ---------------------------------------------------------------- download

// Only its own items: titles on the archive are often live or alternate
// takes, so matching songs from other services would deliver wrong versions.
function checkAvailability(isrc, name, artist, options) {
  const track = (options && options.track) || {};
  const id = [track.id, options && options.spotify_id].find(parseTrackId);
  if (!id) return { available: false, reason: "Archive.org only downloads its own items" };
  // Often a live tape or rare transfer: another source's match is a different recording.
  return { available: true, track_id: id, skip_fallback: true };
}

function download(trackId, quality, outputPath, onProgress) {
  const parsed = parseTrackId(trackId);
  if (!parsed) return { success: false, error_type: "not_found", error: "Not an Archive.org track" };
  let item;
  try { item = loadItem(parsed.identifier); }
  catch (error) { return { success: false, error_type: "not_found", error: String(error.message || error) }; }
  if (item.streamOnly) {
    return { success: false, error_type: "not_available", error: "Archive.org allows streaming only for this item" };
  }
  const group = findGroup(item, parsed.path);
  if (!group) return { success: false, error_type: "not_found", error: "Track is no longer in this Archive.org item" };

  const variant = rankVariants(group.playable, quality)[0];
  const ext = extOf(variant).replace("oga", "ogg");
  const target = outputPath.replace(/\.[A-Za-z0-9]{2,5}$/, "") + "." + ext;
  const urls = [HOST + "/download/" + item.identifier + "/" + encodePath(variant.name)];
  if (item.mirror) urls.push(item.mirror + encodePath(variant.name));

  let error = "";
  for (const url of urls) {
    const result = file.download(url, target, {
      onProgress(received, total) {
        const size = total > 0 ? total : Number(variant.size || 0);
        if (onProgress && size > 0) onProgress(Math.min(100, received / size * 100));
      }
    });
    if (result && result.success) {
      const track = toTrack(item, group, item.groups.indexOf(group));
      return {
        success: true, file_path: target, actual_extension: "." + ext, title: track.name, artist: track.artists,
        album: track.album_name, album_artist: track.album_artist, track_number: track.track_number,
        disc_number: track.disc_number, release_date: track.release_date, genre: track.genre, cover_url: track.cover_url
      };
    }
    error = (result && result.error) || "unknown error";
    if (/cancel/i.test(error)) break;
  }
  return { success: false, error_type: /cancel/i.test(error) ? "cancelled" : "download_error", error: "Archive.org: " + error };
}

registerExtension({
  initialize() { return true; },
  cleanup() { items.clear(); },
  // Track fields already come from the item, so there is nothing to look up.
  enrichTrack: track => track,
  searchTracks, customSearch, getTrack, getAlbum, handleURL, handleUrl: handleURL, checkAvailability, download
});
