import Foundation

@main
struct RecoveryCheck {
    static func main() {
        let hash = "0123456789abcdef0123456789abcdef01234567"
        let live = ExtractStream.from(unverifiedData: " ACESTREAM://\(hash)\n")
        precondition(live?.hash == hash && live?.type == .acestream)
        precondition(ExtractStream.from(unverifiedData: hash)?.hash == hash)
        let magnet = ExtractStream.from(unverifiedData: "magnet:?dn=name&xt=urn%3Abtih%3A\(hash)")
        precondition(magnet?.hash == hash && magnet?.type == .magnet)
        precondition(live?.streamURL.absoluteString == "http://127.0.0.1:6878/ace/getstream?id=\(hash)")
        precondition(magnet?.streamURL.absoluteString == "http://127.0.0.1:6878/ace/getstream?infohash=\(hash)")
        for stream in [live!, magnet!] {
            let saved = ExtractStream.from(historyURL: stream.streamURL)
            precondition(saved?.hash == hash && saved?.type == stream.type)
        }
        for input in ["", "acestream://", "acestream://\(hash)/bad", "magnet:?xt=urn:btih:bad", hash + "a"] {
            precondition(ExtractStream.from(unverifiedData: input) == nil)
        }
        precondition(ExtractStream.from(historyURL: URL(string: "http://localhost/?id=bad")!) == nil)
        print("PASS stream links, clipboard and history")

        let json = #"{"speed_down":25.5,"speed_up":4,"peers":3,"memory_bytes":12345678}"#
        let stats = StreamStatistics.decode(Data(json.utf8))
        precondition(stats?.speedDown == 25.5 && stats?.speedUp == 4)
        precondition(stats?.peers == 3 && stats?.memoryBytes == 12345678)
        let idle = StreamStatistics.decode(Data(#"{"memory_bytes":1024}"#.utf8))
        precondition(idle?.memoryBytes == 1024 && idle?.speedDown == nil)
        print("PASS live and idle stream statistics")

        var state = RecoveryState()
        func check(_ seconds: Int, _ status: Int?, _ expected: RecoveryState.Action = .wait) {
            let action = state.probe(status: status, now: .seconds(seconds), idleSeconds: 90)
            precondition(action == expected, "Unexpected action at \(seconds)s")
        }
        state.pathChanged(online: false, now: .zero)
        check(0, 204)
        check(100, 204)
        state = RecoveryState()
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
