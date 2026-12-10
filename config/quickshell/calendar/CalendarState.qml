pragma Singleton
import QtQuick
import Quickshell

// Shared state so the bar's clock can open the calendar popup.
Singleton {
    id: root

    property bool open: false
    property double lastClosed: 0
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()   // 0-11

    function toggle() {
        if (open) {
            open = false;
        } else if (Date.now() - lastClosed > 350) {
            // cooldown: an outside click on the clock closes it first,
            // and the click itself must not reopen it straight away
            open = true;
        }
    }

    function goToday() {
        const d = new Date();
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function shift(months) {
        const d = new Date(viewYear, viewMonth + months, 1);
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    onOpenChanged: {
        if (open) goToday();
        else lastClosed = Date.now();
    }
}
