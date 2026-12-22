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
        state.sleepChanged(sleeping: false, now: .seconds(621))
        check(627, 200)
        check(630, 204)
        state.sleepChanged(sleeping: false, now: .seconds(631))
        check(635, 204)
        check(725, 204, .stop)
        print("PASS sleep, wake, healthy playback, manual stop and idle timeout")
    }
}
