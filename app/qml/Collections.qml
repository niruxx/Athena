pragma Singleton
import QtQuick

// Categories, and the applications Home suggests.
QtObject {
    readonly property var categories: [
        {key: "AudioVideo", label: i18nc("@item application category", "Audio & Video"), icon: "applications-multimedia-symbolic"},
        {key: "Development", label: i18nc("@item application category", "Development"), icon: "applications-development-symbolic"},
        {key: "Education", label: i18nc("@item application category", "Education"), icon: "applications-education-symbolic"},
        {key: "Game", label: i18nc("@item application category", "Games"), icon: "applications-games-symbolic"},
        {key: "Graphics", label: i18nc("@item application category", "Graphics"), icon: "applications-graphics-symbolic"},
        {key: "Utility", label: i18nc("@item application category", "Utilities"), icon: "applications-utilities-symbolic"},
        {key: "Network", label: i18nc("@item application category", "Internet"), icon: "applications-internet-symbolic"},
        {key: "Office", label: i18nc("@item application category", "Office"), icon: "applications-office-symbolic"},
        {key: "Science", label: i18nc("@item application category", "Science"), icon: "applications-science-symbolic"},
        {key: "System", label: i18nc("@item application category", "System"), icon: "applications-system-symbolic"}
    ]
    // The category Discover shows. "" is all of them.
    property string category: ""

    // Fixed lists of well-known applications, by AppStream ID. Home shows the
    // ones in the system's catalog. No source reports how popular its
    // applications are, so these must not be presented as "popular".
    readonly property var suggested: [
        "org.mozilla.firefox", "org.videolan.VLC", "com.obsproject.Studio", "org.kde.krita", "org.gimp.GIMP", "org.libreoffice.LibreOffice",
        "org.inkscape.Inkscape", "org.kde.kdenlive", "org.audacityteam.Audacity", "org.mozilla.thunderbird", "com.valvesoftware.Steam",
        "org.telegram.desktop", "com.discordapp.Discord", "org.kde.okular", "org.freecad.FreeCAD", "org.keepassxc.KeePassXC",
        "org.qbittorrent.qBittorrent", "org.kde.digikam", "com.spotify.Client", "org.musescore.MuseScore", "org.kde.kate",
        "io.mpv.Mpv", "com.bitwarden.desktop", "org.signal.Signal"
    ]
    readonly property var featured: [
        "org.blender.Blender", "org.kde.krita", "org.kde.kdenlive", "org.inkscape.Inkscape", "org.gimp.GIMP", "org.godotengine.Godot", "org.freecad.FreeCAD",
        "org.musescore.MuseScore", "org.kde.digikam", "com.obsproject.Studio"
    ]
}
