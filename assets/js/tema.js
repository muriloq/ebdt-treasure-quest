(() => {
  const storageKey = 'ebdt-tema-editorial';
  const page = document.documentElement;
  globalThis.siteText = (portuguese, english) => page.lang === 'en-US' ? english : portuguese;
  const system = matchMedia('(prefers-color-scheme: dark)');
  let preference;
  try {
    preference = localStorage.getItem(storageKey);
  } catch {
    // The system theme remains available without storage.
  }

  function update() {
    const dark = preference === 'dark' || (preference !== 'light' && system.matches);
    page.dataset.theme = dark ? 'dark' : 'light';
    const control = document.querySelector('[data-site-theme]');
    if (control) control.checked = dark;
  }

  update();
  document.addEventListener('DOMContentLoaded', () => {
    update();
    const language = document.querySelector('[data-site-language]');
    if (language) {
      const alternate = new URL(language.href);
      alternate.search = location.search;
      const disk = alternate.searchParams.get('disk0');
      if (alternate.pathname.endsWith('/xroar-wasm.en.html') && disk === 'ebdt.dsk') {
        alternate.searchParams.set('disk0', 'treasure-quest.dsk');
      } else if (alternate.pathname.endsWith('/xroar-wasm.html') && disk === 'treasure-quest.dsk') {
        alternate.searchParams.set('disk0', 'ebdt.dsk');
      }
      language.href = alternate.href + location.hash;
      language.addEventListener('click', () => {
        language.href = alternate.href + location.hash;
      });
      language.addEventListener('keydown', event => {
        if (event.key === ' ') {
          event.preventDefault();
          language.click();
        }
      });
    }
    document.querySelector('[data-site-theme]')?.addEventListener('change', event => {
      preference = event.currentTarget.checked ? 'dark' : 'light';
      update();
      try {
        localStorage.setItem(storageKey, preference);
      } catch {
        // The selected theme remains active in this page.
      }
    });
  });
  system.addEventListener('change', update);
  window.addEventListener('storage', event => {
    if (event.key === storageKey) {
      preference = event.newValue;
      update();
    }
  });
})();
