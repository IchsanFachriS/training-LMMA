// Minggu 6 Sesi 1: peta tematik dari API (style, popup, layer control, legenda)

const map = L.map("map").setView([-6.91, 107.63], 13);

// 1. Dua peta dasar; pilihannya muncul di layer control
const osm = L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors",
}).addTo(map);
const terang = L.tileLayer("https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png", {
  attribution: "&copy; OpenStreetMap contributors &copy; CARTO",
});

// 2. Aturan warna dan ukuran (satu tempat, dipakai layer DAN legenda)
const WARNA_KATEGORI = { retail: "#206baa", kafe: "#e09b1a" };

function warnaCapaian(pct) {
  if (pct >= 80) return "#31a354";
  if (pct >= 60) return "#a1d99b";
  return "#e5f5e0";
}

function ukuranOmzet(omzetJt) {
  return 4 + omzetJt / 15;          // 39 jt -> 6.6 px, 120 jt -> 12 px
}

// 3. Teks dari database jangan masuk mentah ke HTML popup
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

// 4. Layer polygon: warna mengikuti capaian_pct (choropleth)
const layerArea = L.geoJSON(null, {
  style: (f) => ({
    fillColor: warnaCapaian(f.properties.capaian_pct),
    fillOpacity: 0.6,
    color: "#555",
    weight: 1,
  }),
  onEachFeature: (f, layer) => {
    const p = f.properties;
    layer.bindTooltip(`${esc(p.nama)}: ${p.capaian_pct}%`, { sticky: true });
    layer.bindPopup(`
      <b>${esc(p.nama)}</b><br>
      Outlet: ${p.jumlah_outlet}<br>
      Omzet: ${p.total_omzet_jt} jt dari target ${p.target} jt<br>
      Capaian: ${p.capaian_pct}%`);
    layer.on("mouseover", () => layer.setStyle({ weight: 3, color: "#000" }));
    layer.on("mouseout", () => layerArea.resetStyle(layer));
  },
});

// 5. Layer titik: warna = kategori, ukuran = omzet
const layerOutlet = L.geoJSON(null, {
  pointToLayer: (f, latlng) => L.circleMarker(latlng, {
    radius: ukuranOmzet(f.properties.omzet_jt),
    fillColor: WARNA_KATEGORI[f.properties.kategori] ?? "#888",
    fillOpacity: 0.9,
    color: "#fff",
    weight: 1.5,
  }),
  onEachFeature: (f, layer) => {
    const p = f.properties;
    layer.bindPopup(`
      <b>${esc(p.nama)}</b><br>
      Kategori: ${esc(p.kategori)}<br>
      Omzet: ${p.omzet_jt} jt<br>
      Area: ${esc(p.area ?? "di luar area")}`);
  },
});

// 6. Layer control: basemap (pilih satu) + overlay (boleh centang banyak)
L.control.layers(
  { "OpenStreetMap": osm, "Terang (CARTO)": terang },
  { "Area layanan": layerArea, "Outlet": layerOutlet },
  { collapsed: false },
).addTo(map);

// Polygon selalu di bawah titik, supaya titik tetap bisa diklik
map.on("overlayadd", (e) => {
  if (e.layer === layerArea) layerArea.bringToBack();
});

// 7. Legenda: dibuat dari aturan warna yang sama
const legenda = L.control({ position: "bottomright" });
legenda.onAdd = () => {
  const div = L.DomUtil.create("div", "legenda");
  div.innerHTML = `
    <b>Capaian target</b>
    <i style="background:${warnaCapaian(80)}"></i>&ge; 80%<br>
    <i style="background:${warnaCapaian(60)}"></i>60 - 79%<br>
    <i style="background:${warnaCapaian(0)}"></i>&lt; 60%<br>
    <b>Kategori outlet</b>
    <i class="bulat" style="background:${WARNA_KATEGORI.retail}"></i>retail<br>
    <i class="bulat" style="background:${WARNA_KATEGORI.kafe}"></i>kafe<br>
    <small>Ukuran titik = omzet</small>`;
  return div;
};
legenda.addTo(map);

// 8. Daftar area di panel: klik untuk zoom dan buka popup
function isiDaftarArea() {
  const ul = document.getElementById("daftar-area");
  ul.innerHTML = "";
  layerArea.eachLayer((layer) => {
    const p = layer.feature.properties;
    const li = document.createElement("li");
    li.textContent = `${p.nama}: ${p.capaian_pct}% (${p.jumlah_outlet} outlet)`;
    li.style.borderLeftColor = warnaCapaian(p.capaian_pct);
    li.onclick = () => {
      map.fitBounds(layer.getBounds());
      layer.openPopup();
    };
    ul.appendChild(li);
  });
}

// 9. Ambil dua GeoJSON sekaligus dari API, lalu gambar
async function ambilGeoJSON(url) {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url} gagal: ${res.status}`);
  return res.json();
}

async function muatData() {
  try {
    const [area, outlet] = await Promise.all([
      ambilGeoJSON("/api/area-layanan.geojson"),
      ambilGeoJSON("/api/outlet.geojson"),
    ]);
    layerArea.addData(area).addTo(map);
    layerOutlet.addData(outlet).addTo(map);
    map.fitBounds(layerArea.getBounds(), { padding: [20, 20] });
    isiDaftarArea();
    tampilkanStatus(`${area.features.length} area, ${outlet.features.length} outlet`);
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

muatData();
