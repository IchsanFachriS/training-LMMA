// Minggu 6 Sesi 2: koordinat asli vs digeneralisasi, dibandingkan di Network tab

const map = L.map("map").setView([-6.91, 107.63], 13);

L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors",
}).addTo(map);

// Aturan warna dan ukuran: sama dengan peta.js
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

// Dua sumber GeoJSON, digambar di browser (koordinat ikut terkirim)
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

async function muatGeojson(url) {
  tampilkanStatus("Memuat...");
  try {
    const res = await fetch(url);
    document.getElementById("request").textContent = `GET ${url}\n${res.status} ${res.statusText}`;
    if (!res.ok) throw new Error(`${url} gagal: ${res.status}`);
    const data = await res.json();
    layerGeojson.clearLayers();
    layerGeojson.addData(data).addTo(map);
    tampilkanStatus(`${data.features.length} outlet dimuat`);
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

function pilihMode(mode) {
  muatGeojson(mode === "umum" ? "/api/outlet-umum.geojson" : "/api/outlet.geojson");
}

document.querySelectorAll('input[name="mode"]').forEach((el) => {
  el.onchange = () => pilihMode(el.value);
});

pilihMode("geojson");
