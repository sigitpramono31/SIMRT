(function () {
    var mobileViewport = window.matchMedia("(max-width: 1023px)");
    var threshold = 72;
    var requestTimeoutMs = 12000;
    var pullState = null;
    var refreshing = false;
    var requestTimeout = null;
    var hideTimeout = null;
    var indicator = document.querySelector(".pull-refresh-indicator");
    var message = indicator ? indicator.querySelector(".pull-refresh-message") : null;

    function asElement(target) {
        if (target instanceof Element) return target;
        return target && target.parentElement ? target.parentElement : null;
    }

    function isVisible(element) {
        return element && window.getComputedStyle(element).display !== "none";
    }

    function getVisibleModal() {
        var modals = document.querySelectorAll(".modal-backdrop");
        for (var i = 0; i < modals.length; i++) {
            if (isVisible(modals[i])) return modals[i];
        }
        return null;
    }

    function getScrollTop(element) {
        if (!element) return window.scrollY || document.documentElement.scrollTop || 0;
        return element.scrollTop || 0;
    }

    function isEditableTarget(target) {
        return target.closest("input, textarea, select, [contenteditable='true'], .z-combobox, .z-datebox, .z-timebox, .z-select");
    }

    function setIndicator(text, state) {
        if (!indicator || !message) return;

        window.clearTimeout(hideTimeout);
        message.textContent = text;
        indicator.classList.add("is-visible");
        indicator.classList.remove("is-ready", "is-refreshing", "is-error");

        if (state) indicator.classList.add(state);
    }

    function hideIndicator() {
        if (!indicator) return;
        indicator.classList.remove("is-visible", "is-ready", "is-refreshing", "is-error");
    }

    function showFailure() {
        window.clearTimeout(requestTimeout);
        refreshing = false;
        setIndicator("Pembaruan gagal. Coba tarik lagi.", "is-error");
        hideTimeout = window.setTimeout(hideIndicator, 2500);
    }

    function onTouchStart(event) {
        pullState = null;
        if (!mobileViewport.matches || refreshing || event.touches.length !== 1) return;

        var target = asElement(event.target);
        if (!target) return;

        var modal = target.closest(".modal-backdrop");
        if (modal) {
            var modalBody = target.closest(".modal-body");
            var modalScrollElement = modalBody || modal.querySelector(".modal-panel") || modal;
            if (getScrollTop(modalScrollElement) > 0) return;

            var canRefreshSchedule = modal.classList.contains("pull-refresh-schedule-modal") && modalBody;
            pullState = {
                mode: canRefreshSchedule && !isEditableTarget(target) ? "refresh" : "blocked",
                scrollElement: modalScrollElement,
                startX: event.touches[0].clientX,
                startY: event.touches[0].clientY,
                distance: 0
            };
            return;
        }

        var scrollElement = document.scrollingElement || document.documentElement;
        if (getScrollTop(scrollElement) > 0) return;

        var visibleModal = getVisibleModal();
        var pageForm = document.querySelector(".main-container .pull-refresh-disabled");
        var blocked = !!visibleModal || !!pageForm || !!target.closest(".mobile-bottom-nav") || isEditableTarget(target);
        pullState = {
            mode: blocked ? "blocked" : "refresh",
            scrollElement: scrollElement,
            startX: event.touches[0].clientX,
            startY: event.touches[0].clientY,
            distance: 0
        };
    }

    function onTouchMove(event) {
        if (!pullState || refreshing || event.touches.length !== 1) return;

        var touch = event.touches[0];
        var deltaX = touch.clientX - pullState.startX;
        var deltaY = touch.clientY - pullState.startY;
        if (deltaY <= 0 || Math.abs(deltaX) > Math.abs(deltaY)) {
            pullState = null;
            hideIndicator();
            return;
        }

        if (getScrollTop(pullState.scrollElement) > 0) {
            pullState = null;
            hideIndicator();
            return;
        }

        if (deltaY < 8) return;
        if (event.cancelable) event.preventDefault();
        pullState.distance = deltaY;

        if (pullState.mode !== "refresh" || deltaY < 16) return;
        if (deltaY >= threshold) {
            setIndicator("Lepaskan untuk memperbarui", "is-ready");
        } else {
            setIndicator("Tarik ke bawah untuk memperbarui", null);
        }
    }

    function requestRefresh() {
        if (!window.zk || !zk.Widget || !window.zAu || !zAu.send || !indicator) {
            showFailure();
            return;
        }

        var trigger = zk.Widget.$("$pullRefreshEvent");
        if (!trigger) {
            showFailure();
            return;
        }

        refreshing = true;
        setIndicator("Memperbarui...", "is-refreshing");
        requestTimeout = window.setTimeout(showFailure, requestTimeoutMs);
        zAu.send(new zk.Event(trigger, "onClick", {}));
    }

    function onTouchEnd() {
        if (!pullState) return;
        var shouldRefresh = pullState.mode === "refresh" && pullState.distance >= threshold;
        pullState = null;

        if (shouldRefresh) {
            requestRefresh();
        } else if (!refreshing) {
            hideIndicator();
        }
    }

    function onTouchCancel() {
        pullState = null;
        if (!refreshing) hideIndicator();
    }

    function finish() {
        window.clearTimeout(requestTimeout);
        refreshing = false;
        setIndicator("Data diperbarui", null);
        hideTimeout = window.setTimeout(hideIndicator, 700);
    }

    document.addEventListener("touchstart", onTouchStart, { capture: true, passive: true });
    document.addEventListener("touchmove", onTouchMove, { capture: true, passive: false });
    document.addEventListener("touchend", onTouchEnd, { capture: true, passive: true });
    document.addEventListener("touchcancel", onTouchCancel, { capture: true, passive: true });

    window.SIMRTPullRefresh = { finish: finish };
})();
