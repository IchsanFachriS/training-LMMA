// Minggu 6: peta tematik (Sesi 1) dan peta yang berbicara dengan API (Sesi 2)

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

// 9. Ambil GeoJSON dari API, catat request terakhir di panel
async function ambilGeoJSON(url) {
  const res = await fetch(url);
  document.getElementById("request").textContent =
    `GET ${decodeURIComponent(url)}\n${res.status} ${res.statusText}`;
  if (!res.ok) throw new Error(`${url} gagal: ${res.status}`);
  return res.json();
}

async function muatArea() {
  const area = await ambilGeoJSON("/api/area-layanan.geojson");
  layerArea.addData(area).addTo(map).bringToBack();
  map.fitBounds(layerArea.getBounds(), { padding: [20, 20] });
  isiDaftarArea();
}

// ===== Sesi 2: peta yang berbicara dengan API =====

const pilihKategori = document.getElementById("filter-kategori");
const modeLayar = document.getElementById("mode-layar");
const modeTerdekat = document.getElementById("mode-terdekat");

// 10. Pilihan di panel -> query parameter di URL
function urlOutlet() {
  const params = new URLSearchParams();
  if (pilihKategori.value) params.set("kategori", pilihKategori.value);
  if (modeLayar.checked) {
    params.set("bbox", map.getBounds().toBBoxString());   // "xmin,ymin,xmax,ymax"
  }
  const qs = params.toString();
  return qs ? `/api/outlet.geojson?${qs}` : "/api/outlet.geojson";
}

let nomorPermintaan = 0;   // response lama diabaikan jika sudah ada permintaan baru

async function muatOutlet() {
  const nomor = ++nomorPermintaan;
  tampilkanStatus("Memuat outlet...");
  try {
    const data = await ambilGeoJSON(urlOutlet());
    if (nomor !== nomorPermintaan) return;
    layerOutlet.clearLayers();
    layerOutlet.addData(data).addTo(map);
    tampilkanStatus(data.features.length
      ? `${data.features.length} outlet tampil`
      : "Tidak ada outlet untuk filter ini");
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

pilihKategori.onchange = muatOutlet;
modeLayar.onchange = muatOutlet;

// 11. Peta digeser atau di-zoom: tunggu 300 ms sejak gerakan terakhir (debounce)
let timerGeser;
map.on("moveend", () => {
  if (!modeLayar.checked) return;
  clearTimeout(timerGeser);
  timerGeser = setTimeout(muatOutlet, 300);
});

// 12. Klik peta -> n outlet terdekat (KNN), garis putus-putus ke tiap outlet
const layerTerdekat = L.layerGroup().addTo(map);

async function cariTerdekat(latlng) {
  const params = new URLSearchParams({
    lng: latlng.lng.toFixed(5),
    lat: latlng.lat.toFixed(5),
    n: document.getElementById("jumlah-n").value,
  });
  if (pilihKategori.value) params.set("kategori", pilihKategori.value);

  try {
    const data = await ambilGeoJSON(`/api/outlet/terdekat?${params}`);
    layerTerdekat.clearLayers();
    L.marker(latlng).bindTooltip("Titik klik").addTo(layerTerdekat);

    const ul = document.getElementById("hasil-terdekat");
    ul.innerHTML = "";
    data.features.forEach((f) => {
      const [lng, lat] = f.geometry.coordinates;   // GeoJSON: [lng, lat]
      const tujuan = L.latLng(lat, lng);            // Leaflet: (lat, lng)
      L.polyline([latlng, tujuan], { color: "#d62728", weight: 2, dashArray: "6 6" })
        .bindTooltip(`${f.properties.jarak_m} m`)
        .addTo(layerTerdekat);

      const li = document.createElement("li");
      li.textContent = `${f.properties.nama}: ${f.properties.jarak_m} m`;
      li.onclick = () => map.setView(tujuan, 16);
      ul.appendChild(li);
    });
    tampilkanStatus(`${data.features.length} outlet terdekat`);
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

// "preclick", bukan "click": klik di atas polygon yang punya popup tidak diteruskan
// ke event "click" milik peta, sedangkan "preclick" selalu sampai.
map.on("preclick", (e) => {
  if (modeTerdekat.checked) cariTerdekat(e.latlng);
});

// Saat mode terdekat aktif, klik dipakai untuk mencari, jadi popup langsung ditutup
map.on("popupopen", (e) => {
  if (modeTerdekat.checked) map.closePopup(e.popup);
});

// 13. Mulai: area dulu (untuk fitBounds), lalu outlet
muatArea()
  .then(muatOutlet)
  .catch((err) => tampilkanStatus(err.message, true));
