const API_URL = "/api/lokasi";

// 1. Peta dasar
const map = L.map("map").setView([-6.914, 107.609], 14);
L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors"
}).addTo(map);

const layerLokasi = L.geoJSON(null, {
  onEachFeature: (feature, layer) => {
    const p = feature.properties;
    layer.bindPopup(`<b>${p.nama}</b><br>${p.jenis}`);
  }
}).addTo(map);

// 2. Fungsi kecil untuk mengirim request dan mencatat hasilnya di panel
async function kirimRequest(method, url, data) {
  const mulai = performance.now();
  const opsi = { method, headers: {} };
  if (method !== "GET") Object.assign(opsi.headers, headerKunci());   // Minggu 9: kunci untuk POST, PUT, DELETE
  if (data !== undefined) {
    opsi.headers["Content-Type"] = "application/json";
    opsi.body = JSON.stringify(data);
  }
  const res = await fetch(url, opsi);
  const body = res.status === 204 ? null : await res.json();   // 204 = sukses tanpa body
  const waktu = Math.round(performance.now() - mulai);

  const kelas = res.ok ? "status-ok" : "status-error";
  document.getElementById("request").innerHTML = `
    Method : ${method}<br>
    URL    : ${url}<br>
    Status : <span class="${kelas}">${res.status} ${res.statusText}</span><br>
    Waktu  : ${waktu} ms`;
  document.getElementById("response").textContent =
    body === null ? "(tanpa body)" : JSON.stringify(body, null, 2);

  return { ok: res.ok, body };
}

// 3. Ambil semua lokasi lalu gambar di peta
function tambahKeDaftar(feature) {
  const id = feature.properties.id;
  const li = document.createElement("li");
  li.id = `lokasi-${id}`;

  const nama = document.createElement("span");
  nama.textContent = `${id}. ${feature.properties.nama}`;
  nama.onclick = () => lihatDetail(id);

  const ubah = document.createElement("button");
  ubah.textContent = "Ubah";
  ubah.onclick = () => mulaiUbah(id);

  const hapus = document.createElement("button");
  hapus.textContent = "Hapus";
  hapus.onclick = () => hapusLokasi(id);

  li.append(nama, ubah, hapus);
  document.getElementById("daftar").appendChild(li);
}

// Gambar ulang peta dari server (sumber kebenaran tetap database)
async function muatUlangPeta() {
  const { ok, body } = await kirimRequest("GET", API_URL);
  if (!ok) return;
  layerLokasi.clearLayers();
  layerLokasi.addData(body);
  document.getElementById("daftar").innerHTML = "";
  body.features.forEach(tambahKeDaftar);
}

async function muatSemuaLokasi() {
  const { ok, body } = await kirimRequest("GET", API_URL);
  if (!ok) return;

  layerLokasi.addData(body);
  map.fitBounds(layerLokasi.getBounds(), { padding: [30, 30] });
  body.features.forEach(tambahKeDaftar);
}

// 4. Ambil satu lokasi berdasarkan id, lalu zoom ke lokasi itu
async function lihatDetail(id) {
  const { ok, body } = await kirimRequest("GET", `${API_URL}/${id}`);
  if (!ok) return;
  map.fitBounds(L.geoJSON(body).getBounds(), { maxZoom: 16, padding: [40, 40] });
}

document.getElementById("tombol-404").onclick = () => lihatDetail(999);

// 5. Tambah lokasi: klik peta mengisi lng/lat, submit form mengirim POST
const form = document.getElementById("form-tambah");
let idDiubah = null;   // null = mode tambah (POST), angka = mode ubah (PUT)

async function mulaiUbah(id) {
  const { ok, body } = await kirimRequest("GET", `${API_URL}/${id}`);
  if (!ok) return;
  const [lng, lat] = body.geometry.coordinates;
  form.nama.value = body.properties.nama;
  form.jenis.value = body.properties.jenis;
  form.kapasitas.value = body.properties.kapasitas ?? 0;
  form.lng.value = lng;
  form.lat.value = lat;
  idDiubah = id;
  form.querySelector("button[type=submit]").textContent = `Simpan perubahan PUT /api/lokasi/${id}`;
}

async function hapusLokasi(id) {
  if (!confirm(`Hapus lokasi ${id}?`)) return;
  const { ok } = await kirimRequest("DELETE", `${API_URL}/${id}`);
  if (ok) muatUlangPeta();
}

// 6. Cari dalam radius: klik peta saat "Mode radius" aktif
const layerRadius = L.layerGroup().addTo(map);
const modeRadius = document.getElementById("mode-radius");

async function cariRadius(latlng) {
  const meter = Number(document.getElementById("radius-m").value);
  const url = `${API_URL}/terdekat?lng=${latlng.lng.toFixed(5)}&lat=${latlng.lat.toFixed(5)}&radius_m=${meter}`;
  const { ok, body } = await kirimRequest("GET", url);
  if (!ok) return;

  layerRadius.clearLayers();
  L.circle(latlng, { radius: meter, color: "#e09b1a", fillOpacity: 0.08 }).addTo(layerRadius);
  L.geoJSON(body, {
    pointToLayer: (f, ll) => L.circleMarker(ll, { radius: 9, color: "#e09b1a", fillOpacity: 0.9 }),
  }).addTo(layerRadius);

  const daftarHasil = document.getElementById("hasil-radius");
  daftarHasil.innerHTML = "";
  if (body.features.length === 0) {
    daftarHasil.innerHTML = "<li>Tidak ada lokasi dalam radius ini</li>";
    return;
  }
  body.features.forEach((f) => {
    const li = document.createElement("li");
    li.textContent = `${f.properties.nama}: ${f.properties.jarak_m} m`;
    daftarHasil.appendChild(li);
  });
}

map.on("click", (e) => {
  if (modeRadius.checked) {
    cariRadius(e.latlng);
    return;
  }
  form.lng.value = e.latlng.lng.toFixed(5);
  form.lat.value = e.latlng.lat.toFixed(5);
});

form.onsubmit = async (e) => {
  e.preventDefault();
  const data = {
    nama: form.nama.value,
    jenis: form.jenis.value,
    kapasitas: Number(form.kapasitas.value),
    lng: Number(form.lng.value),
    lat: Number(form.lat.value),
  };
  const method = idDiubah === null ? "POST" : "PUT";
  const url = idDiubah === null ? API_URL : `${API_URL}/${idDiubah}`;
  const { ok } = await kirimRequest(method, url, data);
  if (!ok) return;            // 422 / 404 / 409 / 500: pesan ada di panel Response body
  idDiubah = null;
  form.reset();
  form.querySelector("button[type=submit]").textContent = "Kirim POST /api/lokasi";
  muatUlangPeta();
};

muatSemuaLokasi();
