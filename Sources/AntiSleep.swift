import Combine
import Foundation
import IOKit.pwr_mgt

final class AntiSleep: ObservableObject {
    @Published private var assertion: IOPMAssertionID?
    @Published private(set) var errorMessage: String?

    var isEnabled: Bool { assertion != nil }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        errorMessage = nil

        if let assertion {
            let result = IOPMAssertionRelease(assertion)
            if result == kIOReturnSuccess {
                self.assertion = nil
            } else {
                errorMessage = "Couldn’t turn Anti Sleep off."
                NSLog("ToolBox could not release its Anti Sleep assertion (%d)", result)
            }
        } else {
            var id: IOPMAssertionID = 0
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "ToolBox Anti Sleep" as CFString,
                &id
            )
            if result == kIOReturnSuccess {
                assertion = id
            } else {
                errorMessage = "Couldn’t turn Anti Sleep on."
                NSLog("ToolBox could not acquire an Anti Sleep assertion (%d)", result)
            }
        }
    }

    deinit {
        if let assertion {
            IOPMAssertionRelease(assertion)
        }
    }
}
