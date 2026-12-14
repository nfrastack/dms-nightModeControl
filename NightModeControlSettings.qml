import QtQuick
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "nightModeControl"

    // PluginSettings does not inherit pluginData - mirror it manually.
    property var pluginData: ({})
    function _reloadPluginData() {
        try {
            if (pluginService && pluginId)
                pluginData = SettingsData.getPluginSettingsForPlugin(pluginId);
        } catch (e) {
            console.warn("nightModeControl settings: pluginData reload failed:", e);
        }
    }
    Connections {
        target: pluginService
        enabled: pluginService !== null
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId) root._reloadPluginData();
        }
    }
    Connections {
        target: root
        function onPluginServiceChanged() { root._reloadPluginData(); }
    }
    Timer { running: true; interval: 0; onTriggered: root._reloadPluginData() }

    StyledText {
        width: parent.width
        text: "Night Mode Control"
        font.pixelSize: Appearance.fontSize.large
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Bar pill + Control Center widget for the DMS gamma stack. Scroll the pill to step the target temperature in the configured increment, right-click to toggle night mode, left-click for the full panel. To replace the built-in Night Mode CC widget, disable that one in Settings -> Control Center and enable this plugin's widget."
        font.pixelSize: Appearance.fontSize.small
        color: Theme.surfaceVariantText
    }

    // Step/range
    Column {
        width: parent.width
        spacing: Theme.spacingXS
        StyledText { text: "Scroll step (Kelvin)"; font.pixelSize: Appearance.fontSize.normal; color: Theme.surfaceText }
        StyledText {
            text: "Per scroll-tick adjustment of the target night temperature. DMS rounds to the nearest 500K."
            font.pixelSize: Appearance.fontSize.small
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            width: parent.width
        }
        DSlider {
            width: parent.width
            minimum: 100
            maximum: 1000
            value: pluginData.stepK ?? 500
            unit: "K"
            startIcon: "tune"
            onSliderDragFinished: v => root.saveValue("stepK", Math.round(v / 100) * 100)
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingXS
        StyledText { text: "Minimum target (Kelvin)"; font.pixelSize: Appearance.fontSize.normal; color: Theme.surfaceText }
        DSlider {
            width: parent.width
            minimum: 1500
            maximum: 4500
            value: pluginData.minK ?? 2500
            unit: "K"
            startIcon: "thermostat"
            onSliderDragFinished: v => root.saveValue("minK", Math.round(v / 500) * 500)
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingXS
        StyledText { text: "Maximum target (Kelvin)"; font.pixelSize: Appearance.fontSize.normal; color: Theme.surfaceText }
        StyledText {
            text: "6500K is neutral daylight. The plugin sets temperatures directly."
            font.pixelSize: Appearance.fontSize.small
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            width: parent.width
        }
        DSlider {
            width: parent.width
            minimum: 3000
            maximum: 6500
            value: pluginData.maxK ?? 6500
            unit: "K"
            startIcon: "thermostat"
            onSliderDragFinished: v => root.saveValue("maxK", Math.round(v / 500) * 500)
        }
    }

    Column {
        id: pillFormatCol
        width: parent.width
        spacing: Theme.spacingXS
        // Pill format (segmented selector - exactly one active)
        readonly property string current: pluginData.pillFormat ?? "tempOnly"
        readonly property var formats: [
            { id: "tempOnly",  label: "Temp only" },
            { id: "labelTemp", label: "Label + temp" },
            { id: "iconOnly",  label: "Icon only" }
        ]
        StyledText { text: "Pill format"; font.pixelSize: Appearance.fontSize.normal; color: Theme.surfaceText }
        StyledText {
            text: "Temp only: \"4000K\"   ·   Label + temp: \"Night 4000K\" / \"Day 4000K\"   ·   Icon only: just the moon/sun glyph"
            font.pixelSize: Appearance.fontSize.small
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            width: parent.width
        }
        DButtonGroup {
            width: parent.width
            model: pillFormatCol.formats.map(f => f.label)
            currentIndex: Math.max(0, pillFormatCol.formats.findIndex(f => f.id === pillFormatCol.current))
            checkEnabled: false
            onSelectionChanged: (index, selected) => {
                if (!selected) return;
                root.saveValue("pillFormat", pillFormatCol.formats[index].id);
            }
        }
    }

    // Quick presets
    readonly property var defaultPresets: [3000, 3500, 4000, 4500, 5000, 5500, 6000, 6500]
    function _presets() {
        const v = pluginData.presetTempsK;
        return Array.isArray(v) && v.length > 0 ? v : defaultPresets;
    }
    function _presetVisible(k) {
        const hidden = pluginData.hiddenPresetsK;
        return !(Array.isArray(hidden) && hidden.map(n => parseInt(n)).indexOf(k) >= 0);
    }
    function _setPresetVisible(k, visible) {
        let hidden = Array.isArray(pluginData.hiddenPresetsK) ? pluginData.hiddenPresetsK.map(n => parseInt(n)).filter(n => Number.isFinite(n)) : [];
        const i = hidden.indexOf(k);
        if (visible && i >= 0) hidden.splice(i, 1);
        if (!visible && i < 0) { hidden.push(k); hidden.sort((a, b) => a - b); }
        root.saveValue("hiddenPresetsK", hidden);
    }
    function _savePresets(arr) {
        const dedup = Array.from(new Set(arr.filter(n => Number.isFinite(n) && n > 0)));
        dedup.sort((a, b) => a - b);
        root.saveValue("presetTempsK", dedup);
    }
    function _addPreset(k) {
        const n = parseInt(k);
        if (isNaN(n) || n < 1000 || n > 10000) return false;
        const cur = _presets().slice();
        if (cur.indexOf(n) >= 0) return false;
        cur.push(n);
        _savePresets(cur);
        _setPresetVisible(n, true);
        return true;
    }
    function _removePreset(k) {
        const cur = _presets().slice();
        const i = cur.indexOf(k);
        if (i < 0) return;
        cur.splice(i, 1);
        _savePresets(cur);
        _setPresetVisible(k, true);
    }

    Column {
        width: parent.width
        spacing: Theme.spacingXS

        StyledText {
            text: "Quick presets"
            font.pixelSize: Appearance.fontSize.normal
            font.weight: Font.Medium
            color: Theme.surfaceText
        }
        StyledText {
            text: "Chips shown in the popout / CC detail panel. Click a chip in the panel to set that as the target night temperature. DMS rounds to the nearest 500K."
            font.pixelSize: Appearance.fontSize.small
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            width: parent.width
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingXS
            Repeater {
                model: root._presets()
                delegate: Rectangle {
                    required property var modelData
                    readonly property int kelvin: parseInt(modelData)
                    implicitWidth: chipRow.implicitWidth + Theme.spacingM
                    width: implicitWidth
                    height: Theme.buttonHeightXXS
                    radius: Theme.cornerRadius
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.outlineMedium
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: Theme.spacingXS
                        StyledText {
                            text: parent.parent.kelvin + "K"
                            color: Theme.surfaceText
                            font.pixelSize: Appearance.fontSize.small
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        DIcon {
                            name: "close"
                            size: 14
                            color: Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root._removePreset(parent.kelvin)
                    }
                }
            }
        }

        Row {
            width: parent.width
            spacing: Theme.spacingS
            DTextField {
                id: addField
                width: 120
                placeholderText: "e.g. 6500"
                onAccepted: {
                    if (root._addPreset(text)) text = "";
                }
            }
            DButton {
                text: "Add"
                iconName: "add"
                buttonHeight: 32
                horizontalPadding: Theme.spacingM
                onClicked: {
                    if (root._addPreset(addField.text)) addField.text = "";
                }
            }
            DButton {
                text: "Reset to defaults"
                iconName: "restart_alt"
                buttonHeight: 32
                horizontalPadding: Theme.spacingM
                onClicked: { root.saveValue("hiddenPresetsK", []); root._savePresets(root.defaultPresets); }
            }
        }

        Column {
            id: visibleCol
            width: parent.width
            spacing: Theme.spacingXS
            StyledText {
                text: "Visible presets"
                font.pixelSize: Appearance.fontSize.normal
                font.weight: Font.Medium
                color: Theme.surfaceText
            }
            Repeater {
                model: root._presets()
                delegate: DToggle {
                    required property var modelData
                    readonly property int kelvin: parseInt(modelData)
                    width: visibleCol.width
                    text: kelvin + "K"
                    checked: root._presetVisible(kelvin)
                    onToggled: isChecked => root._setPresetVisible(kelvin, isChecked)
                }
            }
        }
    }

    DToggle {
        width: parent.width
        text: "Hide pill when night mode is off"
        description: "Pill disappears from the bar when night mode is inactive. CC widget is unaffected."
        checked: pluginData.hideWhenInactive === true
        onToggled: isChecked => {
            checked = isChecked;
            root.saveValue("hideWhenInactive", isChecked);
        }
    }

    DToggle {
        width: parent.width
        text: "Verbose log"
        description: "Print toggle / temp-set actions to journalctl --user -t dms"
        checked: pluginData.debugLog === true
        onToggled: isChecked => {
            checked = isChecked;
            root.saveValue("debugLog", isChecked);
        }
    }
}
