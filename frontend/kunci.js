// Minggu 9 Sesi 2: kunci akses untuk menambah, mengubah, dan menghapus data.
// Disimpan di sessionStorage: hilang sendiri saat tab ditutup.
// Kuncinya diketik pengguna, TIDAK ditulis di file ini, karena file JavaScript bisa dibaca semua orang.
const inputKunci = document.getElementById("kunci");
inputKunci.value = sessionStorage.getItem("kunci") ?? "";
inputKunci.oninput = () => sessionStorage.setItem("kunci", inputKunci.value);

function headerKunci() {
  return { "X-API-Key": inputKunci.value.trim() };
}
