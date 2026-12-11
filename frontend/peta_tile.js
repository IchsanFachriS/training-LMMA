// Minggu 6 Sesi 2 (demo trainer): tiga cara menampilkan outlet, dibandingkan di Network tab

const map = L.map("map").setView([-6.91, 107.63], 13);

L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors",
}).addTo(map);

// Aturan warna dan ukuran: sama dengan peta.js (dan sama dengan yang digambar server di tiles.py)
const WARNA_KATEGORI = { retail: "#206baa", kafe: "#e09b1a" };
const ukuranOmzet = (omzetJt) => 4 + omzetJt / 15;

function esc(teks) {
  const div = document.createElement("div");
  div.textContent = teks ?? "";
  return div.innerHTML;
}

function tampilkanStatus(pesan, error = false) {
  const el = document.getElementById("status");
  el.textContent = pesan;
  el.className = error ? "error" : "";
}

// Cara 1 dan 2: GeoJSON, digambar di browser (koordinat ikut terkirim)
const layerGeojson = L.geoJSON(null, {
  pointToLayer: (f, latlng) => L.circleMarker(latlng, {
    radius: ukuranOmzet(f.properties.omzet_jt),
    fillColor: WARNA_KATEGORI[f.properties.kategori] ?? "#888",
    fillOpacity: 0.9,
    color: "#fff",
    weight: 1.5,
  }),
  onEachFeature: (f, layer) => {
    const p = f.properties;
    layer.bindPopup(`<b>${esc(p.nama)}</b><br>Kategori: ${esc(p.kategori)}<br>Omzet: ${p.omzet_jt} jt`);
  },
});

// Cara 3: raster tile, digambar di server (yang sampai ke browser hanya gambar)
const layerTile = L.tileLayer("/tiles/outlet/{z}/{x}/{y}.png", {
  attribution: "Outlet: LMMA",
  maxZoom: 19,
});

// Catat request tile terakhir di panel
layerTile.on("tileload", (e) => {
  document.getElementById("request").textContent = `GET ${e.tile.src.replace(location.origin, "")}\n200 OK (image/png)`;
});
layerTile.on("tileerror", () => tampilkanStatus("Tile gagal dimuat, cek backend", true));

async function muatGeojson(url) {
  tampilkanStatus("Memuat...");
  try {
    const res = await fetch(url);
    document.getElementById("request").textContent = `GET ${url}\n${res.status} ${res.statusText}`;
    if (!res.ok) throw new Error(`${url} gagal: ${res.status}`);
    const data = await res.json();
    layerGeojson.clearLayers();
    layerGeojson.addData(data).addTo(map);
    tampilkanStatus(`${data.features.length} outlet (GeoJSON, koordinat terkirim)`);
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

function pilihMode(mode) {
  map.removeLayer(layerGeojson);
  map.removeLayer(layerTile);
  if (mode === "tile") {
    layerTile.addTo(map);
    tampilkanStatus("Raster tile: browser hanya menerima gambar PNG");
  } else {
    muatGeojson(mode === "umum" ? "/api/outlet-umum.geojson" : "/api/outlet.geojson");
  }
}

document.querySelectorAll('input[name="mode"]').forEach((el) => {
  el.onchange = () => pilihMode(el.value);
});

pilihMode("geojson");
