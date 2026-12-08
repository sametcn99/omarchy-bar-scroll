pragma Singleton
import QtQuick

QtObject {
    // Share this plugin's service with its widgets on both stock and cloned bars.
    property QtObject current: null
}
