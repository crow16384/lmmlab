// Renders every element with a data-tex attribute with KaTeX, also those inserted later
// (cards, accordions, renderUI). An element whose TeX does not parse keeps the TeX as text.
(function () {
  function one(el) {
    if (el.dataset.texDone) return;
    el.dataset.texDone = "1";
    try {
      katex.render(el.dataset.tex, el, { displayMode: el.dataset.display === "true", throwOnError: true });
    } catch (e) {
      el.textContent = el.dataset.tex; el.classList.add("lmm-tex-raw");
    }
  }
  function all(root) { (root || document).querySelectorAll("[data-tex]").forEach(one); }
  function start() {
    all(document);
    new MutationObserver(function (m) {
      for (var i = 0; i < m.length; i++) {
        var a = m[i].addedNodes;
        for (var j = 0; j < a.length; j++) {
          var n = a[j];
          if (n.nodeType !== 1) continue;
          if (n.hasAttribute("data-tex")) one(n);
          all(n);
        }
      }
    }).observe(document.body, { childList: true, subtree: true });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start); else start();
})();
