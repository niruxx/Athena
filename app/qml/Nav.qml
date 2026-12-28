pragma Singleton
import QtQuick

// Where to go. The main window listens and does it.
QtObject {
    // How many dialogs are open.
    property int dialogs: 0

    signal pageRequested(string page)
    signal pushed(string type, var properties)
    signal dialogRequested(string type, var properties)
    signal backRequested()

    function open(page: string) {
        pageRequested(page);
    }
    function push(type: string, properties: var) {
        pushed(type, properties ?? {});
    }
    function dialog(type: string, properties: var) {
        dialogRequested(type, properties ?? {});
    }
    // Asks before `accepted` runs, even when confirmations are turned off:
    // for changes package managers can't undo.
    function preview(title: string, text: string, verb: string, accepted: var) {
        dialogRequested("PreviewDialog", {title: title, text: text, verb: verb, action: accepted});
    }
    // The same for packages, as Transactions.changes lists them.
    function previewChanges(title: string, changes: var, verb: string, accepted: var) {
        dialogRequested("PreviewDialog", {title: title, changes: changes, verb: verb, action: accepted});
    }
    // A record from any list. Catalog entries open their installed offer, or
    // else their first.
    function details(record: var) {
        push("DetailsPage", {record: offer(record)});
    }
    function offer(record: var): var {
        const offers = record.offers;
        if (!offers || offers.length === 0) {
            return record;
        }
        let best = offers[0];
        for (let i = 0; i < offers.length; ++i) {
            if (offers[i].installed) {
                best = offers[i];
                break;
            }
        }
        return Object.assign({}, best, {title: record.title, icon: record.icon, summary: record.summary});
    }
}
