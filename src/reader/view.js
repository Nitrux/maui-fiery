// Runs in WebEngine's ApplicationWorld. Keep the article out of the live DOM
// until it has been reduced to text and an allowlist of formatting elements.
function toggleReader(labels) {
    if (globalThis.closeFieryReader) {
        globalThis.closeFieryReader();
        return true;
    }
    const article = new Readability(document.cloneNode(true), {
        serializer: node => node,
        maxElemsToParse: 100000
    }).parse();
    if (!article || !article.textContent.trim()) return false;

    const allowed = new Set(("article section div header h1 h2 h3 h4 h5 h6 p br hr blockquote pre code " +
        "strong em small sub sup b i u s mark ol ul li dl dt dd table thead tbody tfoot tr th td " +
        "caption picture figure figcaption img a span time cite q abbr").split(" "));
    function append(source, parent) {
        for (const node of source.childNodes) {
            if (node.nodeType === Node.TEXT_NODE) {
                parent.append(node.data);
                continue;
            }
            const tag = node.localName?.toLowerCase();
            if (!allowed.has(tag)) continue;
            const element = document.createElement(tag);
            if (tag === "img" || tag === "a") {
                const key = tag === "img" ? "src" : "href";
                const value = node.getAttribute(key);
                if (value && /^https?:\/\//i.test(value)) element.setAttribute(key, value);
                if (key === "src") element.alt = node.getAttribute("alt") || "";
            }
            append(node, element);
            parent.append(element);
        }
    }

    const host = document.createElement("div");
    host.style.cssText = "all:initial!important;position:fixed!important;inset:0!important;z-index:2147483647!important;display:block!important";
    const shadow = host.attachShadow({mode: "closed"});
    const style = document.createElement("style");
    style.textContent = `
        main { height:100%; overflow:auto; overscroll-behavior:contain; color-scheme:light dark;
               background:Canvas; color:CanvasText; font:medium/1.6 system-ui }
        nav { position:sticky; top:0; background:Canvas; padding:.5em; text-align:center }
        button { font:inherit; margin-inline:.25em; cursor:pointer }
        article { max-width:66ch; margin:auto; padding:1em; overflow-wrap:anywhere; font-family:serif }
        img,table { max-width:100%; height:auto }
        figure { margin-inline:0 }
        pre,table { display:block; overflow:auto }
        h1,h2,h3 { line-height:1.25 }
    `;
    const main = document.createElement("main");
    const nav = document.createElement("nav");
    const body = document.createElement("article");
    body.dir = article.dir === "rtl" ? "rtl" : "auto";
    const title = document.createElement("h1");
    title.textContent = article.title;
    const meta = document.createElement("p");
    const minutes = Math.max(1, Math.ceil(article.textContent.trim().split(/\s+/).length / 220));
    meta.textContent = [article.byline, minutes + " " + labels.time].filter(Boolean).join(" · ");
    body.append(title, meta);
    append(article.content, body);
    const scrollLock = document.createElement("style");
    scrollLock.textContent = `
        :root, body { overflow:hidden!important; scrollbar-width:none!important }
        :root::-webkit-scrollbar, body::-webkit-scrollbar { display:none!important }
    `;
    const previous = document.activeElement;
    const close = () => {
        host.remove();
        scrollLock.remove();
        delete globalThis.closeFieryReader;
        console.info("__FIERY_READER_CLOSED__");
        previous?.focus({preventScroll:true});
    };
    function button(label, callback) {
        const item = document.createElement("button");
        item.textContent = label;
        item.onclick = callback;
        nav.append(item);
    }
    let scale = 1;
    function resize(delta) {
        scale = Math.min(2, Math.max(.75, scale + delta));
        body.style.fontSize = scale + "em";
    }
    button("A−", () => resize(-.125));
    button("A+", () => resize(.125));
    button(labels.font, () => {
        body.style.fontFamily = body.style.fontFamily === "sans-serif" ? "serif" : "sans-serif";
    });
    button(labels.exit, close);
    main.tabIndex = -1;
    main.onkeydown = event => { if (event.key === "Escape") close(); };
    main.append(nav, body);
    shadow.append(style, main);
    document.documentElement.append(scrollLock, host);
    globalThis.closeFieryReader = close;
    console.info("__FIERY_READER_OPENED__");
    main.focus({preventScroll:true});
    return true;
}
