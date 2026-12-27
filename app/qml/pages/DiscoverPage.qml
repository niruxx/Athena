import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    title: i18nc("@title", "Discover")
    iconName: "compass"
    subtitle: Store.catalogLoading ? i18n("Loading the catalog…")
        : apps.count === Store.catalog.count ? i18np("%1 application", "%1 applications", apps.count) : i18n("%1 of %2 applications", apps.count, Store.catalog.count)

    function find() { search.forceActiveFocus(); }

    RecordFilter {
        id: apps
        sourceModel: Store.catalog
        category: Collections.category
        source: sources.source
        text: search.text
        repository: repository.text
        architecture: architecture.text
        state: installState.currentValue ?? ""
        sortKey: sorting.currentValue ?? "title"
        descending: ["released", "sizeBytes"].includes(sortKey)
    }
    actions: [
        ToolbarButton {
            text: i18nc("@action:button", "More filters")
            icon.name: "view-filter"
            checkable: true
            checked: filters.visible
            onToggled: filters.visible = checked
        },
        ToolbarButton {
            text: Settings.gridView ? i18nc("@action:button", "Show as list") : i18nc("@action:button", "Show as grid")
            icon.name: Settings.gridView ? "view-list-details" : "view-grid"
            onClicked: Settings.gridView = !Settings.gridView
        },
        ToolbarButton {
            text: i18nc("@action:button", "Reload")
            icon.name: "view-refresh"
            onClicked: Store.reloadCatalog()
        }
    ]

    RowLayout {
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            placeholderText: i18n("Filter applications…")
            focusSequence: ""
            delaySearch: true
            Layout.fillWidth: true
            Keys.onDownPressed: browser.forceActiveFocus()
        }
        SourceCombo {
            id: sources
            except: ["aur"]
            onChosen: chosen => source = chosen
        }
        QQC2.ComboBox {
            id: sorting
            textRole: "label"
            valueRole: "key"
            Accessible.name: i18nc("@label", "Sort by")
            model: [{key: "title", label: i18nc("@item sort by", "Name")}, {key: "released", label: i18nc("@item sort by", "Recently updated")}, {key: "sizeBytes", label: i18nc("@item sort by", "Size")}]
        }
    }
    RowLayout {
        id: filters
        visible: false
        Layout.fillWidth: true
        QQC2.ComboBox {
            id: installState
            textRole: "label"
            valueRole: "key"
            Accessible.name: i18nc("@label", "Install state")
            model: [{key: "", label: i18n("Installed or not")}, {key: "installed", label: i18n("Installed")}, {key: "available", label: i18n("Not installed")}]
        }
        QQC2.TextField {
            id: repository
            placeholderText: i18n("Repository, such as extra or flathub")
            Accessible.name: i18n("Repository")
            Layout.fillWidth: true
        }
        QQC2.TextField {
            id: architecture
            placeholderText: i18n("Architecture, such as x86_64")
            Accessible.name: i18n("Architecture")
            Layout.fillWidth: true
        }
    }
    QQC2.ScrollView {
        id: strip
        contentHeight: categories.implicitHeight
        QQC2.ScrollBar.vertical.policy: QQC2.ScrollBar.AlwaysOff
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
        Layout.fillWidth: true
        RowLayout {
            id: categories
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [{key: "", label: i18n("All"), icon: "view-grid"}].concat(Collections.categories)
                QQC2.ToolButton {
                    required property var modelData
                    // An ampersand would mark a keyboard shortcut.
                    text: modelData.label.replace("&", "&&")
                    icon.name: modelData.icon
                    checkable: true
                    autoExclusive: true
                    checked: Collections.category === modelData.key
                    onClicked: Collections.category = modelData.key
                }
            }
        }
    }
    AppBrowser {
        id: browser
        visible: apps.count > 0
        filter: apps
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    LoadingState {
        visible: Store.catalogLoading && Store.catalog.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    NoCatalog {
        visible: !Store.catalogLoading && Store.catalog.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: apps.count === 0 && Store.catalog.count > 0
        iconName: "edit-none"
        text: i18n("No applications match")
        explanation: i18n("Try other filters, or search all packages.")
        action: Kirigami.Action {
            text: i18nc("@action:button", "Search All Packages")
            icon.name: "search"
            onTriggered: {
                Store.search(search.text, "name", -1);
                Nav.open("search");
            }
        }
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
