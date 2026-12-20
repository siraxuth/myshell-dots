import QtQuick
import Quickshell
import "ported/modules/nexus" as Nexus

Item {
    id: root
    property int registryIndex: 7
    property int initialSubpage: 0
    property var pageItem: null
    Nexus.NexusState {
        id: state
        screen: Quickshell.screens[0] ?? null
        isWindow: true
        currentPageIdx: root.registryIndex
    }
    function loadPage() {
        if (pageItem) pageItem.destroy();
        const component = Nexus.PageCompRegistry.pageComps[registryIndex];
        if (!component) return;
        pageItem = component.createObject(root, { nState: state });
        if (pageItem) {
            pageItem.anchors.fill = root;
            if (initialSubpage > 0) {
                pageItem.openSubPage(initialSubpage, true);
                if (pageItem.currentItem) pageItem.currentItem.isSubPage = false;
            }
        }
    }
    Component.onCompleted: loadPage()
}
