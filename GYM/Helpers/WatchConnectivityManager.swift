import Foundation
import WatchConnectivity

@MainActor
class WatchConnectivityManager: NSObject, WCSessionDelegate, ObservableObject {
    @Published var isReachable = false
    @Published var lastWorkoutSent: Date?
    @Published var errorMessage: String?
    
    static let shared = WatchConnectivityManager()
    
    override init() {
        super.init()
        // Don't activate WCSession here — it blocks the main thread.
    }
    
    /// Call this once from a .task {} modifier, never from init.
    func setup() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }
    
    func sendActiveWorkout(
        duration: TimeInterval,
        exerciseCount: Int,
        totalVolume: Double,
        totalSets: Int,
        estimatedCalories: Double
    ) {
        guard WCSession.default.isReachable else {
            errorMessage = "Apple Watch not reachable"
            return
        }
        
        let stats: [String: Any] = [
            "duration": Int(duration),
            "exercises": exerciseCount,
            "totalVolume": totalVolume,
            "totalSets": totalSets,
            "calories": estimatedCalories,
            "timestamp": Date().timeIntervalSince1970
        ]
        
        WCSession.default.sendMessage(stats, replyHandler: { [weak self] response in
            Task { @MainActor in
                self?.lastWorkoutSent = Date()
                self?.errorMessage = nil
            }
        }, errorHandler: { [weak self] error in
            Task { @MainActor in
                self?.errorMessage = "Failed to send to Watch: \(error.localizedDescription)"
            }
        })
    }
    
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        // Handle messages from watch
    }
    
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }
    
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
    
    #if os(iOS)
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }
    #endif
}
