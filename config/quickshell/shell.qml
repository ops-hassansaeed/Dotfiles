import Quickshell
import qs.bar
import qs.notifications
import qs.launcher
import qs.calculator
import qs.clipboard
import qs.calendar
import qs.switcher
import qs.lock
import qs.youtube
import qs.wallpaper
import qs.prayer
import qs.brain

ShellRoot {
    LazyLoader { active: BarState.style === "classic"; Bar {} }
    LazyLoader { active: BarState.style === "omarchy"; OmarchyBar {} }
    NotificationPopups {}
    NotificationCenter {}
    Launcher {}
    Calculator {}
    ClipboardManager {}
    CalendarPopup {}
    ThemeSwitcher {}
    Lock {}
    WallpaperSwitcher {}
    YoutubeDownloader {}
    Prayer {}
    BrainWidgets {}
}
