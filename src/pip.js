// Keep the original player and its media stream in the page. The top layer
// lets the video fill the detached WebEngineView without moving the DOM node.
function showFieryVideo(target) {
    const videos = Array.from(document.querySelectorAll("video"));
    const video = target ? videos.find(v => v.getAttribute("data-fiery-ctx") === target)
                         : videos.find(v => !v.paused && !v.ended) || videos[0];
    if (!video || !video.showPopover || video.matches(":popover-open")) return false;

    const controls = video.controls;
    const popover = video.getAttribute("popover");
    const styles = document.createElement("style");
    styles.textContent = `
        video[data-fiery-player]:popover-open {
            position:fixed!important; inset:0!important; margin:auto!important;
            width:100vw!important; height:100vh!important; max-width:none!important;
            max-height:none!important; padding:0!important; border:none!important;
            transform:none!important; object-fit:contain!important; background:black!important;
        }
        video[data-fiery-player]::backdrop { background:black }
        :root { overflow:hidden!important }
    `;
    document.documentElement.append(styles);
    video.setAttribute("data-fiery-player", "");
    video.setAttribute("popover", "manual");
    video.controls = true;
    let timer;
    function restore() {
        clearInterval(timer);
        if (video.matches(":popover-open")) video.hidePopover();
        if (popover === null) video.removeAttribute("popover");
        else video.setAttribute("popover", popover);
        video.removeAttribute("data-fiery-player");
        video.controls = controls;
        styles.remove();
        delete globalThis.restoreFieryVideo;
    }
    try {
        video.showPopover();
    } catch {
        restore();
        return false;
    }
    globalThis.restoreFieryVideo = restore;
    timer = setInterval(() => {
        if (!video.isConnected || !video.matches(":popover-open")) {
            restore();
            console.info("__FIERY_PIP_ENDED__");
        }
    }, 500);
    return true;
}
