pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

// State and operations behind the Bluetooth section of the Arch Menu.
// Device state, disconnecting and forgetting use the native Quickshell/BlueZ API,
// which updates by events (no polling). Pairing and connecting call BlueZ through
// busctl (see deviceProcess). bluetoothctl is only used by BluetoothPairingAgent
// to answer PIN/confirmation requests.
Singleton {
    id: root

    // Set by the Arch Menu while it is visible; gates agent cleanup.
    property bool menuVisible: false
    property bool expanded: false

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabled: adapter?.enabled ?? false
    // While rfkill soft-blocks the radio BlueZ may expose no adapter at all; treat
    // that as blocked too so the power button still tries to unblock it.
    readonly property bool blocked: !adapter || adapter.state === BluetoothAdapterState.Blocked
    // Set when the adapter must be powered on as soon as rfkill releases it.
    property bool enableWhenReady: false
    readonly property bool scanning: adapter?.discovering ?? false
    readonly property int connectedCount: Bluetooth.devices.values.filter(device => device.connected).length

    // BluetoothDevice objects: connected first, then paired, then named, then by name.
    readonly property var devices: {
        if (!enabled)
            return [];
        const list = (adapter?.devices?.values ?? []).slice();
        list.sort((a, b) => {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            if (a.paired !== b.paired)
                return a.paired ? -1 : 1;
            const aNamed = hasName(a);
            const bNamed = hasName(b);
            if (aNamed !== bNamed)
                return aNamed ? -1 : 1;
            return displayName(a).localeCompare(displayName(b), undefined, { sensitivity: "base" });
        });
        return list;
    }

    property string actionMessage: ""
    property string busyAddress: ""
    property string busyAction: ""
    property var busyDevice: null
    // The current "connect" follows a pairing (changes the failure message).
    property bool connectAfterPair: false
    // The kernel refused to pair because it still holds a key BlueZ does not know.
    property bool staleKey: false
    property bool connectRetried: false
    property string pendingForgetAddress: ""
    // Power changes go through busctl so a failed write is visible: Quickshell keeps
    // the value it tried to write even when BlueZ rejects it, which left the panel
    // showing "on" (and every action failing) while the radio was still off.
    readonly property bool powerBusy: powerProcess.running
    readonly property bool powerTarget: powerProcess.target
    property bool powerFailed: false

    // A forgotten device usually disappears from the list instead of changing state.
    onDevicesChanged: {
        if (busyAction === "forget" && !deviceFor(busyAddress))
            finishAction("");
    }

    onEnabledChanged: {
        if (enabled)
            powerFailed = false;
        if (!enabled) {
            expanded = false;
            scanTimer.stop();
            finishAction("");
            BluetoothPairingAgent.release();
        } else if (expanded) {
            BluetoothPairingAgent.ensureStarted();
            startScan();
        }
    }

    function hasName(device) {
        const name = device?.name ?? "";
        return name !== "" && !/^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(name);
    }

    function displayName(device) {
        return device?.name || device?.deviceName || device?.address || "Unknown device";
    }

    function deviceFor(address) {
        return (adapter?.devices?.values ?? []).find(device => device.address === address) ?? null;
    }

    // Releases the pairing agent unless a pairing is still in progress.
    function releaseAgentIfIdle() {
        if (busyAction !== "pair" && BluetoothPairingAgent.promptType === "")
            BluetoothPairingAgent.release();
    }

    function cleanup() {
        stopScan();
        pendingForgetAddress = "";
        releaseAgentIfIdle();
    }

    // resync: the user asked for power while the panel shows "off". After a resume
    // BlueZ recreates the adapter and Quickshell can miss its Powered change; writing
    // "true" again would then change nothing, so power-cycle to get a new signal.
    function setPowered(on, resync = false) {
        if (!adapter || powerProcess.running)
            return;
        actionMessage = "";
        powerFailed = false;
        powerProcess.target = on;
        powerProcess.lastError = "";
        const property = ["org.bluez", adapter.dbusPath, "org.bluez.Adapter1", "Powered"];
        if (on && resync)
            powerProcess.command = ["sh", "-c",
                "if [ \"$(busctl get-property \"$@\")\" = 'b true' ]; then "
                + "busctl set-property \"$@\" b false || exit; fi; "
                + "exec busctl set-property \"$@\" b true",
                "sh", ...property];
        else
            powerProcess.command = ["busctl", "set-property", ...property, "b", on ? "true" : "false"];
        powerProcess.running = true;
    }

    onAdapterChanged: {
        if (adapter && enableWhenReady) {
            enableWhenReady = false;
            setPowered(true);
        }
    }

    Connections {
        target: root.adapter
        ignoreUnknownSignals: true
        function onStateChanged() {
            if (root.enableWhenReady && root.adapter.state !== BluetoothAdapterState.Blocked) {
                root.enableWhenReady = false;
                root.setPowered(true);
            }
        }
    }

    function toggle() {
        if (enabled) {
            expanded = false;
            stopScan();
        } else if (blocked) {
            actionMessage = "";
            powerFailed = false;
            unblockProcess.running = true;
            return;
        }
        setPowered(!enabled, !enabled);
    }

    function toggleDetails() {
        setExpanded(!expanded);
    }

    function toggleExpanded() {
        if (expanded)
            setExpanded(false);
        else if (enabled)
            setExpanded(true);
    }

    function setExpanded(value) {
        if (expanded === value)
            return;

        expanded = value;
        if (value) {
            WifiControl.expanded = false;
            if (!enabled)
                return;
            BluetoothPairingAgent.ensureStarted();
            startScan();
        } else {
            stopScan();
            pendingForgetAddress = "";
            releaseAgentIfIdle();
        }
    }

    function beginAction(action, device, timeoutMs) {
        actionMessage = "";
        busyDevice = device;
        busyAddress = device.address;
        busyAction = action;
        connectAfterPair = false;
        staleKey = false;
        connectRetried = false;
        actionTimeout.interval = timeoutMs;
        actionTimeout.restart();
    }

    // message === "" means success (or nothing to report).
    function finishAction(message) {
        actionTimeout.stop();
        pairStartTimer.stop();
        connectRetryTimer.stop();
        busyDevice = null;
        busyAddress = "";
        busyAction = "";
        // Ending busctl early also makes BlueZ cancel a pairing it requested.
        deviceProcess.running = false;
        actionMessage = message;
        if (!menuVisible)
            releaseAgentIfIdle();
    }

    function failureMessage(action) {
        return action === "pair" ? "Could not pair: no answer from the device. Check that it is in pairing mode."
            : action === "connect" ? "Could not connect to the device."
            : action === "disconnect" ? "Could not disconnect the device."
            : "Could not remove the paired device.";
    }

    // Turns a BlueZ error into something useful; unknown ones are shown as they are.
    function describeError(reason) {
        if (/page.?timeout|host is down|connection-timeout/i.test(reason))
            return "the device did not answer. Check that it is on, nearby and not connected elsewhere.";
        if (/key-missing/i.test(reason))
            return "the device no longer has this pairing. Forget it and pair again.";
        if (/authentication timeout/i.test(reason))
            return "the confirmation took too long.";
        if (/authentication (failed|rejected|canceled)/i.test(reason))
            return "the device refused or canceled it. Check that it is in pairing mode.";
        if (/profile-unavailable|not-supported|not available/i.test(reason))
            return "it offers no service this computer can use.";
        if (/in progress|busy/i.test(reason))
            return "Bluetooth is still busy with this device. Wait a moment and try again.";
        return reason !== "" ? reason : "unknown error.";
    }

    // Runs Pair or Connect on the busy device; deviceProcess.onExited handles the result.
    function callDevice(method, timeoutSeconds) {
        deviceProcess.method = method;
        deviceProcess.address = busyAddress;
        deviceProcess.lastError = "";
        deviceProcess.command = ["busctl", "--timeout=" + timeoutSeconds, "call", "org.bluez",
            busyDevice.dbusPath, "org.bluez.Device1", method];
        // A little after busctl's own limit, which reports the error better.
        actionTimeout.interval = (timeoutSeconds + 5) * 1000;
        actionTimeout.restart();
        deviceProcess.running = true;
    }

    function connectDevice(address) {
        const device = deviceFor(address);
        if (busyAction !== "" || deviceProcess.running || !device)
            return;
        beginAction("connect", device, 35000);
        // Untrusted devices that reconnect on their own need an agent to authorize
        // each audio profile; with none running BlueZ rejects them. Trusting a device
        // the user chose to connect lets it come back without the panel open.
        if (device.paired && !device.trusted)
            device.trusted = true;
        callDevice("Connect", 30);
    }

    // Pairing alone does not bring up the audio profiles, so it is followed by Connect.
    function connectPaired(stale) {
        busyAction = "connect";
        connectAfterPair = true;
        staleKey = stale;
        // Trusted devices reconnect on their own later; without a saved key they cannot.
        if (!stale)
            busyDevice.trusted = true;
        callDevice("Connect", 30);
    }

    function deviceCallFinished(code, method, reason) {
        // Ended in the meantime (e.g. the adapter was turned off).
        if (busyAction === "")
            return;
        if (!busyDevice) {
            finishAction("The device is no longer available. Scan again.");
            return;
        }
        if (method === "Pair") {
            if (code === 0)
                connectPaired(false);
            else if (/already (paired|exists)/i.test(reason))
                // "Already Paired" comes from the kernel: it kept a key that BlueZ lost,
                // so pairing can never succeed, but connecting with that key still works.
                connectPaired(!busyDevice.bonded);
            else
                finishAction("Could not pair: " + describeError(reason));
            return;
        }

        if (code === 0 || /already.?connected/i.test(reason)) {
            finishAction(staleKey && !busyDevice.bonded
                ? "Connected, but the pairing is not saved (leftover key in the kernel). To fix it, run "
                  + "\"systemctl restart bluetooth\" and pair again."
                : "");
        } else if (!connectRetried && /in progress|busy/i.test(reason)) {
            connectRetried = true;
            connectRetryTimer.restart();
        } else if (staleKey) {
            finishAction("Could not pair: the kernel holds an old key for this device. Run "
                + "\"systemctl restart bluetooth\" and pair again.");
        } else {
            finishAction((connectAfterPair ? "Paired, but could not connect: " : "Could not connect: ")
                + describeError(reason));
        }
    }

    function disconnectDevice(address) {
        const device = deviceFor(address);
        if (busyAction !== "" || !device)
            return;
        beginAction("disconnect", device, 10000);
        device.disconnect();
    }

    function pairDevice(address) {
        const device = deviceFor(address);
        if (busyAction !== "" || deviceProcess.running || !device)
            return;
        beginAction("pair", device, 65000);
        BluetoothPairingAgent.ensureStarted();
        // Give the agent a moment to register before BlueZ asks it anything.
        pairStartTimer.restart();
    }

    function forgetDevice(address) {
        if (busyAction !== "")
            return;
        pendingForgetAddress = address;
    }

    function confirmForget() {
        const device = deviceFor(pendingForgetAddress);
        pendingForgetAddress = "";
        if (!device)
            return;
        beginAction("forget", device, 5000);
        device.forget();
    }

    function deviceName(address) {
        const device = deviceFor(address);
        return device ? displayName(device) : address;
    }

    // Scans Bluetooth Classic only, through the bluetoothctl agent (a discovery
    // filter only applies to the D-Bus client that sets it). The laptop's Realtek
    // RTL8852AU times out on the first LE scan command (0x2005) and the kernel then
    // resets the USB device, so a normal scan killed the adapter before it found
    // anything. Earbuds and headsets pair over Classic anyway.
    function startScan() {
        if (!enabled || !adapter)
            return;
        BluetoothPairingAgent.setScan(true);
        scanTimer.restart();
    }

    function stopScan() {
        scanTimer.stop();
        if (BluetoothPairingAgent.scanWanted)
            BluetoothPairingAgent.setScan(false);
    }

    function isConnected(address) {
        return deviceFor(address)?.connected ?? false;
    }

    function batteryLabel(address) {
        const device = deviceFor(address);
        return device?.batteryAvailable ? Math.round(device.battery * 100) + "%" : "";
    }

    // Follows the device being disconnected or forgotten to know when that ends.
    Connections {
        target: root.busyDevice
        ignoreUnknownSignals: true

        function onStateChanged() {
            const device = root.busyDevice;
            if (root.busyAction === "disconnect" && device.state === BluetoothDeviceState.Disconnected)
                root.finishAction("");
        }

        function onPairedChanged() {
            if (root.busyAction === "forget" && !root.busyDevice.paired)
                root.finishAction("");
        }
    }

    Timer {
        id: actionTimeout
        repeat: false
        onTriggered: {
            const action = root.busyAction;
            const device = root.busyDevice;
            if (action === "")
                return;
            // A forgotten device may simply vanish from the list: that is success.
            if (action === "forget" && (!device || !root.deviceFor(root.busyAddress)?.paired)) {
                root.finishAction("");
                return;
            }
            root.finishAction(root.failureMessage(action));
        }
    }

    Timer {
        id: scanTimer
        // Classic inquiry alone takes ~10 s and earbuds in pairing mode often
        // show up later than that, so 8 s missed them.
        interval: 30000
        repeat: false
        onTriggered: root.stopScan()
    }

    Timer {
        id: pairStartTimer
        interval: 800
        repeat: false
        onTriggered: {
            if (BluetoothPairingAgent.ready && root.busyDevice) {
                root.callDevice("Pair", 60);
            } else {
                root.finishAction(BluetoothPairingAgent.status || "Pairing agent unavailable.");
            }
        }
    }

    Timer {
        id: connectRetryTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.busyAction === "connect" && root.busyDevice)
                root.callDevice("Connect", 30);
        }
    }

    // Pair/Connect on a device. Not the native calls because those hide the error,
    // give up after 25 s (BlueZ kept pairing in the background and refused retries),
    // and connect() does nothing right after pairing, when the link is already up
    // but no audio profile is.
    Process {
        id: deviceProcess

        property string method: ""
        property string address: ""
        property string lastError: ""

        stderr: SplitParser {
            onRead: data => {
                if (data.trim() !== "")
                    deviceProcess.lastError = data.trim();
            }
        }

        onExited: code => {
            // Ignore a call that finishAction() already ended.
            if (root.busyAddress !== address || (root.busyAction !== "pair" && root.busyAction !== "connect"))
                return;
            const reason = lastError.replace(/^Call failed:\s*/, "");
            if (code !== 0)
                console.warn(`[Bluetooth] ${method} ${address} failed: ${reason}`);
            // Next turn: a follow-up call cannot restart this Process from its own exit handler.
            const finishedMethod = method;
            Qt.callLater(() => root.deviceCallFinished(code, finishedMethod, reason));
        }
    }

    Process {
        id: powerProcess

        property bool target: false
        property string lastError: ""

        stderr: SplitParser {
            onRead: data => {
                if (data.trim() !== "")
                    powerProcess.lastError = data.trim();
            }
        }

        onExited: code => {
            if (code === 0)
                return;
            // busctl: "Failed to set property Powered on interface org.bluez.Adapter1: <reason>"
            const reason = lastError.replace(/^.*:\s*/, "");
            root.powerFailed = target;
            root.actionMessage = (target ? "Bluetooth did not turn on" : "Bluetooth did not turn off")
                + (reason ? " (" + reason + ")" : "")
                + (target ? ". Try again; if it keeps failing, restart the bluetooth service." : ".");
        }
    }

    Process {
        id: unblockProcess

        command: ["rfkill", "unblock", "bluetooth"]

        onExited: code => {
            if (code === 0) {
                // The adapter may only appear after the unblock; onAdapterChanged finishes it.
                if (root.adapter && root.adapter.state !== BluetoothAdapterState.Blocked)
                    Qt.callLater(() => root.setPowered(true));
                else
                    root.enableWhenReady = true;
            } else {
                root.actionMessage = "The system did not allow unblocking Bluetooth (rfkill).";
            }
        }
    }
}
