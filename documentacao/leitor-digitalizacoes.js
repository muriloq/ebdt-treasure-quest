(() => {
    const text = globalThis.siteText || (portuguese => portuguese);

    function preparePrint(button, image) {
        button.addEventListener('click', async () => {
            try {
                await image.decode();
            } catch {
                return;
            }
            window.print();
        });
    }

    // Preserve the existing addressable pages of the Retro Sistemas reader.
    for (const nav of document.querySelectorAll('.scan-reader-nav')) {
        const print = document.createElement('button');
        print.type = 'button';
        print.textContent = text('Imprimir página', 'Print page');
        nav.append(print);
        preparePrint(print, nav.parentElement.querySelector('img'));
    }

    const article = document.querySelector('main.reader > article');
    if (!article) return;
    const gallerySelector = '.letter-scans, .magazine-scans, [data-scan-gallery]';
    const galleries = [...article.querySelectorAll(gallerySelector)].map(gallery =>
        [...gallery.querySelectorAll('figure')].filter(figure => figure.closest(gallerySelector) === gallery));
    galleries.push([...article.querySelectorAll('figure.historical-scan')].filter(
        figure => !figure.closest(gallerySelector)));
    const groups = galleries.map(figures => figures.flatMap(figure => {
        const image = figure.querySelector('a[href] > img');
        const link = image?.parentElement;
        if (!link || !/\.(?:jpe?g|png|gif|webp|avif)$/i.test(new URL(link.href).pathname)) return [];
        return [{link, image, caption: figure.querySelector('figcaption')?.textContent.trim() || image.alt}];
    })).filter(group => group.length > 1);
    if (!groups.length) return;

    const reader = document.createElement('dialog');
    reader.className = 'scan-dialog';
    reader.setAttribute('aria-label', text('Folheador de digitalizações', 'Scan reader'));
    reader.innerHTML = `
        <nav class="scan-dialog-nav" aria-label="${text('Navegação das páginas', 'Page navigation')}">
            <button type="button" data-action="close" autofocus>${text('← Voltar à galeria', '← Back to gallery')}</button>
            <button type="button" data-action="previous">${text('Anterior', 'Previous')}</button>
            <select aria-label="${text('Ir para a página', 'Go to page')}"></select>
            <button type="button" data-action="next">${text('Próxima', 'Next')}</button>
            <a target="_blank" rel="noopener">${text('Imagem original ↗', 'Original image ↗')}</a>
            <button type="button" data-action="print">${text('Imprimir página', 'Print page')}</button>
        </nav>
        <figure>
            <img alt="">
            <figcaption aria-live="polite"></figcaption>
        </figure>`;
    document.body.append(reader);
    const close = reader.querySelector('[data-action="close"]');
    const previous = reader.querySelector('[data-action="previous"]');
    const next = reader.querySelector('[data-action="next"]');
    const pages = reader.querySelector('select');
    const original = reader.querySelector('a');
    const image = reader.querySelector('img');
    const caption = reader.querySelector('figcaption');
    let activeGroup, offset, opener;

    function show(index) {
        if (index < 0 || index >= activeGroup.length) return;
        offset = index;
        const page = activeGroup[index];
        image.alt = page.image.alt;
        image.src = page.link.href;
        original.href = page.link.href;
        caption.textContent = page.caption;
        pages.value = index;
        previous.disabled = index === 0;
        next.disabled = index === activeGroup.length - 1;
    }

    close.addEventListener('click', () => reader.close());
    reader.addEventListener('close', () => opener?.focus());
    previous.addEventListener('click', () => show(offset - 1));
    next.addEventListener('click', () => show(offset + 1));
    pages.addEventListener('change', () => show(Number(pages.value)));
    reader.addEventListener('keydown', event => {
        if (event.target === pages || event.altKey || event.ctrlKey || event.metaKey) return;
        if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
        event.preventDefault();
        show(offset + (event.key === 'ArrowLeft' ? -1 : 1));
    });
    preparePrint(reader.querySelector('[data-action="print"]'), image);

    for (const group of groups) {
        group.forEach(({link}, index) => {
            link.title = text('Abrir no folheador', 'Open in scan reader');
            link.addEventListener('click', event => {
                if (event.button || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
                event.preventDefault();
                opener = link;
                activeGroup = group;
                pages.replaceChildren(...group.map((_, n) => new Option(
                    text(`${n + 1} de ${group.length}`, `${n + 1} of ${group.length}`), n
                )));
                show(index);
                reader.showModal();
            });
        });
    }
})();
