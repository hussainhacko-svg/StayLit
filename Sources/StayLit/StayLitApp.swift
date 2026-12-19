import StayLitCore

@main
struct StayLitApp {
    static func main() {
        let engine = StayLitEngine()
        print("StayLit Phase 0 ready (default mode: \(engine.sleepMode.rawValue))")
    }
}
