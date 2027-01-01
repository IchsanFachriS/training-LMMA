// Minggu 9: hitung berapa request dan berapa besar data yang diunduh browser.
// Dipakai oleh tile.html.
let jumlahRequest = 0;
let totalByte = 0;

function mulaiUkurUlang() {
  jumlahRequest = 0;
  totalByte = 0;
  document.getElementById("ukuran").textContent = "-";
  document.getElementById("request").textContent = "-";
}

function tulisUkuran(byte) {
  return byte > 1024 * 1024 ? `${(byte / 1024 / 1024).toFixed(1)} MB` : `${Math.round(byte / 1024)} KB`;
}

// Browser mencatat setiap unduhan. Kita hanya menghitung data titik, bukan peta dasar.
new PerformanceObserver((daftar) => {
  daftar.getEntries().forEach((e) => {
    const jalur = new URL(e.name).pathname;
    if (!jalur.startsWith("/tile/") && jalur !== "/api/titik-ramai.geojson") return;
    jumlahRequest += 1;
    totalByte += e.encodedBodySize;
    document.getElementById("ukuran").textContent = `${jumlahRequest} request\n${tulisUkuran(totalByte)}`;
    document.getElementById("request").textContent = `GET ${jalur}\n${tulisUkuran(e.encodedBodySize)}`;
  });
}).observe({ type: "resource" });
