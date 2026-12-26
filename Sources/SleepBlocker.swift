import Foundation
import IOKit.pwr_mgt

/// Holds the macOS power assertions. macOS releases them automatically if the app quits or crashes.
final class SleepBlocker {
    private var ids: [IOPMAssertionID] = []

    func enable(keepDisplayOn: Bool) -> Bool {
        disable()
        var types = [kIOPMAssertionTypePreventUserIdleSystemSleep]
        if keepDisplayOn { types.append(kIOPMAssertionTypePreventUserIdleDisplaySleep) }
        for type in types {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "KeepAlive 防睡眠中" as CFString, &id)
            guard result == kIOReturnSuccess else { disable(); return false }
            ids.append(id)
        }
        return true
    }

    func disable() {
        ids.forEach { IOPMAssertionRelease($0) }
        ids = []
    }
}
