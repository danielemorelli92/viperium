// The address says what to tell: `banner.html?3.147.0&restart`.
const [version, restart] = location.search.slice(1).split("&");
document.querySelector("#version").textContent = version;
document.querySelector("#reload").hidden = Boolean(restart);
document.querySelector("#restart").hidden = !restart;
