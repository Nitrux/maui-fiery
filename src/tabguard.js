// Observe changes without collecting field contents. A dirty frame keeps the
// tab in memory until the next document replaces it.
(() => {
    function edited(event) {
        if (!event.isTrusted) return;
        console.info("__FIERY_EDITED__");
        removeEventListener("input", edited, true);
        removeEventListener("change", edited, true);
    }
    addEventListener("input", edited, true);
    addEventListener("change", edited, true);

    // Track actual streams, not permission grants. stop() does not emit ended.
    const devices = navigator.mediaDevices;
    const tracks = new Set();
    let poll;
    function updateCapture() {
        for (const track of tracks)
            if (track.readyState === "ended") tracks.delete(track);
        if (!tracks.size && poll) {
            clearInterval(poll);
            poll = null;
            console.info("__FIERY_CAPTURE_STOPPED__");
        }
    }
    for (const method of ["getUserMedia", "getDisplayMedia"]) {
        if (!devices?.[method]) continue;
        const capture = devices[method].bind(devices);
        devices[method] = async function (...args) {
            const stream = await capture(...args);
            for (const track of stream.getTracks()) tracks.add(track);
            if (tracks.size && !poll) {
                console.info("__FIERY_CAPTURE_STARTED__");
                poll = setInterval(updateCapture, 500);
            }
            return stream;
        };
    }
    addEventListener("pagehide", () => { tracks.clear(); updateCapture(); });

    const locks = navigator.wakeLock;
    if (!locks) return;
    const request = locks.request.bind(locks);
    locks.request = async function (...args) {
        const sentinel = await request(...args);
        if (!sentinel.released) {
            console.info("__FIERY_WAKE_LOCK__");
            sentinel.addEventListener("release", () => console.info("__FIERY_WAKE_RELEASE__"), {once:true});
        }
        return sentinel;
    };
})();
