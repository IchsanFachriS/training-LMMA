// Minggu 7: upload data spasial. Form -> POST /api/layer/upload -> daftar layer -> tampil di peta

const MAKS_MB = 10;
const EKSTENSI = [".geojson", ".json", ".zip"];

const map = L.map("map").setView([-6.91, 107.63], 12);
L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
  attribution: "&copy; OpenStreetMap contributors",
}).addTo(map);

// Aturan warna ditulis sekali: dipakai oleh gambar di peta dan kotak warna di daftar
const PALET = ["#206baa", "#e09b1a", "#2e9e5b", "#c0392b", "#8e44ad", "#16a0a0"];
const warnaLayer = (id) => PALET[id % PALET.length];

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

function catatRequest(method, url, res) {
  document.getElementById("request").textContent = `${method} ${url}\n${res.status} ${res.statusText}`;
}

// Isi popup: semua atribut fitur, nilainya selalu lewat esc()
function popupAtribut(properti) {
  const baris = Object.entries(properti ?? {}).slice(0, 12)
    .map(([k, v]) => `<tr><td><b>${esc(k)}</b></td><td>${esc(v)}</td></tr>`)
    .join("");
  return baris ? `<table>${baris}</table>` : "(tanpa atribut)";
}

// layer yang sedang tampil di peta: { id: L.geoJSON }
const tampil = {};
// semua layer dari server: { id: {id, nama, ...} }
let daftar = [];

function buatLayerPeta(id, data) {
  const warna = warnaLayer(id);
  return L.geoJSON(data, {
    style: () => ({ color: warna, weight: 3, fillColor: warna, fillOpacity: 0.35 }),
    pointToLayer: (f, latlng) => L.circleMarker(latlng, {
      radius: 7, fillColor: warna, fillOpacity: 0.9, color: "#fff", weight: 1.5,
    }),
    onEachFeature: (f, layer) => layer.bindPopup(popupAtribut(f.properties)),
  });
}

async function tampilkanLayer(id, zoom = true) {
  const url = `/api/layer/${id}.geojson`;
  try {
    const res = await fetch(url);
    catatRequest("GET", url, res);
    if (!res.ok) throw new Error(`Gagal memuat layer ${id} (${res.status})`);
    const data = await res.json();
    const lyr = buatLayerPeta(id, data).addTo(map);
    tampil[id] = lyr;
    if (zoom && lyr.getBounds().isValid()) map.fitBounds(lyr.getBounds(), { padding: [30, 30] });
  } catch (err) {
    tampilkanStatus(err.message, true);
    gambarDaftar(); // kembalikan centang ke keadaan sebenarnya
  }
}

function sembunyikanLayer(id) {
  if (tampil[id]) map.removeLayer(tampil[id]);
  delete tampil[id];
}

async function hapusLayer(id) {
  const layer = daftar.find((l) => l.id === id);
  if (!confirm(`Hapus layer "${layer?.nama}"? Data di database ikut terhapus.`)) return;
  const url = `/api/layer/${id}`;
  try {
    const res = await fetch(url, { method: "DELETE", headers: headerKunci() });
    catatRequest("DELETE", url, res);
    if (!res.ok) throw new Error(`Gagal menghapus (${res.status}): ${(await bacaJson(res)).detail}`);
    sembunyikanLayer(id);
    tampilkanStatus(`Layer "${layer?.nama}" dihapus.`);
    await muatDaftar();
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

function gambarDaftar() {
  const ul = document.getElementById("daftar-layer");
  ul.innerHTML = "";
  if (daftar.length === 0) {
    ul.innerHTML = '<li class="kosong">Belum ada layer.</li>';
    return;
  }
  daftar.forEach((l) => {
    const li = document.createElement("li");
    li.innerHTML = `
      <input type="checkbox" ${tampil[l.id] ? "checked" : ""} title="Tampilkan di peta">
      <i class="warna" style="background:${warnaLayer(l.id)}"></i>
      <span class="info"><b>${esc(l.nama)}</b><br>
        ${esc(l.tipe_geom)}, ${l.jumlah_fitur} fitur${l.epsg_asal ? `, EPSG:${l.epsg_asal}` : ""}</span>
      <button type="button" class="hapus" title="Hapus layer">Hapus</button>`;
    li.querySelector("input").onchange = (e) =>
      e.target.checked ? tampilkanLayer(l.id) : sembunyikanLayer(l.id);
    li.querySelector("button").onclick = () => hapusLayer(l.id);
    ul.appendChild(li);
  });
}

async function muatDaftar() {
  const url = "/api/layer";
  try {
    const res = await fetch(url);
    catatRequest("GET", url, res);
    if (!res.ok) throw new Error(`Gagal memuat daftar layer (${res.status})`);
    daftar = await res.json();
    gambarDaftar();
  } catch (err) {
    tampilkanStatus(err.message, true);
  }
}

// Pemeriksaan awal di browser: cepat, tapi tidak menggantikan pemeriksaan di server
function periksaFile(file) {
  const ekstensi = file.name.slice(file.name.lastIndexOf(".")).toLowerCase();
  if (!EKSTENSI.includes(ekstensi)) return "Jenis file tidak didukung. Gunakan .geojson, .json, atau .zip";
  if (file.size > MAKS_MB * 1024 * 1024) return `File terlalu besar, maksimal ${MAKS_MB} MB`;
  return null;
}

// Minggu 8: di server, balasan error bisa datang dari Nginx (halaman HTML), bukan dari FastAPI (JSON).
// Contoh: file di atas batas client_max_body_size dijawab Nginx dengan 413 berupa HTML.
async function bacaJson(res) {
  const teks = await res.text();
  try {
    return JSON.parse(teks);
  } catch {
    const pesan = res.status === 413 ? "File terlalu besar untuk server" : "Balasan server bukan JSON";
    return { detail: `${pesan} (${res.status} ${res.statusText})` };
  }
}

document.getElementById("form-upload").onsubmit = async (e) => {
  e.preventDefault();
  const file = document.getElementById("berkas").files[0];
  const nama = document.getElementById("nama").value.trim();
  if (!file || !nama) return tampilkanStatus("Isi nama layer dan pilih file.", true);
  const masalah = periksaFile(file);
  if (masalah) return tampilkanStatus(masalah, true);

  // multipart/form-data: JANGAN isi header Content-Type sendiri, browser yang menambahkan boundary
  const isi = new FormData();
  isi.append("nama", nama);
  isi.append("file", file);

  const tombol = document.getElementById("tombol-upload");
  tombol.disabled = true;
  tampilkanStatus("Mengunggah...");
  try {
    const res = await fetch("/api/layer/upload", { method: "POST", headers: headerKunci(), body: isi });
    catatRequest("POST", "/api/layer/upload", res);
    const data = await bacaJson(res);
    if (!res.ok) {
      // FastAPI: {"detail": "teks"} atau {"detail": [ {msg: ...} ]} untuk 422 dari validasi form
      const detail = Array.isArray(data.detail) ? data.detail.map((d) => d.msg).join("; ") : data.detail;
      throw new Error(`Gagal (${res.status}): ${detail}`);
    }
    tampilkanStatus(`Layer "${data.nama}" tersimpan: ${data.jumlah_fitur} fitur ${data.tipe_geom}.`);
    e.target.reset();
    await muatDaftar();
    await tampilkanLayer(data.id);   // langsung tampil di peta
    gambarDaftar();                   // centang layer baru
  } catch (err) {
    tampilkanStatus(err.message, true);
  } finally {
    tombol.disabled = false;
  }
};

muatDaftar();
