(function () {
  function stepPlot(step) {
    const select = document.getElementById("d_plot");
    // Selectize hides the native select. Its wrapper is visible only on the active tab.
    const picker = select?.selectize;
    const visibleControl = picker ? picker.$wrapper[0] : select;
    if (!visibleControl?.getClientRects().length || select.disabled || picker?.isDisabled) return false;

    // Selectize keeps only the selected option in the native select.
    const values = picker
      ? Object.keys(picker.options).sort((a, b) => picker.options[a].$order - picker.options[b].$order)
      : Array.from(select.options, (option) => option.value);
    if (values.length < 2) return false;
    const index = values.indexOf(select.value);
    const next = index < 0 ? (step > 0 ? 0 : values.length - 1) :
      (index + step + values.length) % values.length;
    if (picker) {
      picker.setValue(values[next]);
    } else {
      select.value = values[next];
      select.dispatchEvent(new Event("change", { bubbles: true }));
    }
    return true;
  }

  // The plot controls are inserted again whenever Shiny rebuilds the diagnostics.
  document.addEventListener("click", (event) => {
    const button = event.target.closest("#diag_out [data-plot-step]");
    if (button) stepPlot(Number(button.dataset.plotStep));
  });

  document.addEventListener("keydown", (event) => {
    if (event.defaultPrevented || event.repeat || event.altKey || event.ctrlKey ||
        event.metaKey || event.shiftKey) return;
    const step = event.key === "ArrowLeft" ? -1 : event.key === "ArrowRight" ? 1 : 0;
    if (!step || event.target.isContentEditable ||
        event.target.closest("input, textarea, select, [role='textbox'], [role='combobox']")) return;
    if (stepPlot(step)) event.preventDefault();
  });
})();
