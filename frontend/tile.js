// Minggu 9 Sesi 1: data yang sama (50.000 titik), dua cara memuat

const map = L.map("map").setView([-6.915, 107.63], 13);
L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors",
}).addTo(map);

const WARNA = { retail: "#206baa", kafe: "#e09b1a", gudang: "#2e9e5b" };

// Cara 1: raster tile. Leaflet mengganti {z}/{x}/{y} sendiri sesuai bagian peta yang tampil.
const layerRaster = L.tileLayer("/tile/raster/{z}/{x}/{y}.png", { maxNativeZoom: 16, maxZoom: 19 });

// Cara 2: GeoJSON. Semua titik diunduh dulu, baru digambar satu per satu oleh browser.
async function buatLayerGeojson() {
  const res = await fetch("/api/titik-ramai.geojson");
  if (!res.ok) throw new Error(`Gagal memuat GeoJSON (${res.status})`);
  return L.geoJSON(await res.json(), {
    pointToLayer: (f, latlng) => L.circleMarker(latlng, {
      radius: 3, weight: 1, color: "#fff", fillColor: WARNA[f.properties.kategori], fillOpacity: 1,
    }),
  });
}

// Alat bantu: garis batas tile dan alamatnya (z/x/y)
const layerGaris = L.gridLayer();
layerGaris.createTile = ({ z, x, y }) => {
  const kotak = L.DomUtil.create("div", "garis-tile");
  kotak.innerHTML = `<span>${z}/${x}/${y}</span>`;
  return kotak;
};

function tampilkanStatus(pesan, error = false) {
  const el = document.getElementById("status");
  el.textContent = pesan;
  el.className = error ? "error" : "";
}

let aktif = null;

async function pilihCara(cara) {
  if (aktif) map.removeLayer(aktif);
  aktif = null;
  mulaiUkurUlang();
  tampilkanStatus("Memuat...");
  const mulai = performance.now();
  try {
    aktif = cara === "raster" ? layerRaster : await buatLayerGeojson();
    const selesai = () => tampilkanStatus(`Selesai dalam ${((performance.now() - mulai) / 1000).toFixed(1)} detik`);
    if (cara === "raster") layerRaster.once("load", selesai);
    aktif.addTo(map);
    if (cara === "geojson") selesai();
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

document.querySelectorAll("input[name=cara]").forEach((pilihan) => {
  pilihan.onchange = () => pilihCara(pilihan.value);
});

document.getElementById("garis-tile").onchange = (e) => {
  if (e.target.checked) layerGaris.addTo(map);
  else map.removeLayer(layerGaris);
};
