// Minggu 9 Sesi 1: vector tile dengan MapLibre GL JS
// Leaflet tidak bisa membaca vector tile tanpa plugin, jadi halaman ini memakai MapLibre.
// Perhatikan: MapLibre menulis koordinat [lng, lat], kebalikan dari Leaflet (lat, lng).

const map = new maplibregl.Map({
  container: "map",
  center: [107.63, -6.915],
  zoom: 13,
  style: {
    version: 8,
    // sources: dari mana datanya
    sources: {
      osm: {
        type: "raster",
        tiles: ["https://tile.openstreetmap.org/{z}/{x}/{y}.png"],
        tileSize: 256,
        attribution: "&copy; OpenStreetMap contributors",
      },
      titik: {
        type: "vector",
        tiles: [`${location.origin}/tile/vektor/{z}/{x}/{y}.mvt`],
        maxzoom: 16,
      },
    },
    // layers: bagaimana digambar. Warnanya diatur di browser, bukan di server.
    layers: [
      { id: "osm", type: "raster", source: "osm" },
      {
        id: "titik",
        type: "circle",
        source: "titik",
        "source-layer": "titik",     // sama dengan nama di ST_AsMVT(isi, 'titik')
        paint: {
          "circle-radius": 4,
          "circle-stroke-width": 1,
          "circle-stroke-color": "#ffffff",
          "circle-color": ["match", ["get", "kategori"],
            "retail", "#206baa", "kafe", "#e09b1a", "#2e9e5b"],
        },
      },
    ],
  },
});
map.addControl(new maplibregl.NavigationControl());

// Klik titik: datanya sudah ada di browser, tidak perlu request baru
map.on("click", "titik", (e) => {
  const p = e.features[0].properties;
  new maplibregl.Popup()
    .setLngLat(e.lngLat)
    .setText(`${p.nama}, ${p.kategori}, nilai ${p.nilai}`)   // setText: aman, bukan HTML
    .addTo(map);
});
map.on("mouseenter", "titik", () => { map.getCanvas().style.cursor = "pointer"; });
map.on("mouseleave", "titik", () => { map.getCanvas().style.cursor = ""; });

// Filter juga terjadi di browser: tidak ada request baru
document.getElementById("filter-kategori").onchange = (e) => {
  map.setFilter("titik", e.target.value ? ["==", ["get", "kategori"], e.target.value] : null);
};
