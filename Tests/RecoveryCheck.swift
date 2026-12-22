import Foundation

@main
struct RecoveryCheck {
    static func main() {
        var state = RecoveryState()
        func check(_ seconds: Int, _ status: Int?, _ expected: RecoveryState.Action = .wait) {
            let action = state.probe(status: status, now: .seconds(seconds), idleSeconds: 90)
            precondition(action == expected, "Unexpected action at \(seconds)s")
        }
        check(0, 200)
        state.sleepChanged(sleeping: true, now: .seconds(1))
        check(600, 204)
        state.sleepChanged(sleeping: false, now: .seconds(601))
        check(602, nil)
        check(612, 204, .reopen)
        check(615, 204)
        check(620, 200)
        state.pathChanged(online: false, now: .seconds(621))
        check(800, nil)
        check(900, 204)
        state.pathChanged(online: true, now: .seconds(901))
        check(904, 204)
        check(906, 200)
        check(920, 204)
        state.pathChanged(online: true, now: .seconds(925))
        check(937, 204)
        check(1027, 204, .stop)
        check(1050, 200)
        state.pathChanged(online: true, now: .seconds(1051))
        check(1062, nil, .reopen)
        print("PASS sleep, wake, network loss, healthy handoff, manual stop and idle timeout")
    }
}
