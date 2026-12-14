if (window.parent !== window) {
    const outerPage = window.parent.document.documentElement;
    const page = document.documentElement;
    page.classList.add('site-embedded');
    const syncTheme = () => { page.dataset.theme = outerPage.dataset.theme ?? 'light'; };
    syncTheme();
    new MutationObserver(syncTheme).observe(outerPage, {attributeFilter: ['data-theme']});
}
