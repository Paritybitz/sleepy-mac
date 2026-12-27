// Keeps the Mac awake with the lid closed. caffeinate cannot do that, so this uses the kernel's own lid switch
// (the one macOS uses when an external display is connected). No password needed.
import Foundation
import IOKit
import IOKit.pwr_mgt

enum Lid {
    /// true: closing the lid does not put the Mac to sleep.
    @discardableResult
    static func ignore(_ on: Bool) -> Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return false }
        defer { IOObjectRelease(root) }
        var link: io_connect_t = 0
        guard IOServiceOpen(root, mach_task_self_, 0, &link) == kIOReturnSuccess else { return false }
        defer { IOServiceClose(link) }
        var value: UInt64 = on ? 1 : 0
        return IOConnectCallScalarMethod(link, UInt32(kPMSetClamshellSleepState), &value, 1, nil, nil) == kIOReturnSuccess
    }

    /// The kernel keeps the switch set after a crash, so a second process holds it: this app started with "--lid".
    /// It lets go when the app closes the pipe, quits or crashes. macOS can reset the switch (a display is
    /// unplugged, for example), so it is set again every 5 seconds.
    static func hold() -> Never {
        signal(SIGTERM, SIG_IGN)
        signal(SIGINT, SIG_IGN)
        var pipe = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
        while true {
            if !ignore(true) { break }
            let n = poll(&pipe, 1, 5000)
            if n > 0 || (n < 0 && errno != EINTR) { break }
        }
        ignore(false)
        exit(0)
    }
}
