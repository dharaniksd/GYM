import Foundation
import HealthKit

@MainActor
class HealthKitManager: NSObject, ObservableObject {
    @Published var isAuthorized = false
    @Published var syncError: String?
    @Published var weightData: [WeightDataPoint] = []
    
    private let healthStore = HKHealthStore()
    static let shared = HealthKitManager()
    
    override init() {
        super.init()
        // Don't call checkAuthorization here — it blocks the main thread.
    }
    
    /// Call this once from a .task {} modifier, never from init.
    func setup() {
        guard !isAuthorized, HKHealthStore.isHealthDataAvailable() else { return }
        checkAuthorization()
    }
    
    private func checkAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            syncError = "Health data not available on this device"
            return
        }
        
        let types: Set<HKSampleType> = [
            HKObjectType.workoutType(),
            HKQuantityType.quantityType(forIdentifier: .bodyMass)!,
            HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKQuantityType.quantityType(forIdentifier: .heartRate)!
        ]
        
        healthStore.requestAuthorization(toShare: types, read: types) { [weak self] success, error in
            Task { @MainActor in
                self?.isAuthorized = success
                if let error = error {
                    self?.syncError = error.localizedDescription
                }
            }
        }
    }
    
    func saveWorkout(
        date: Date,
        duration: TimeInterval,
        calories: Double,
        exerciseCount: Int,
        totalVolume: Double
    ) {
        guard isAuthorized else { return }

        let startDate = date
        let endDate = Date(timeInterval: duration, since: date)

        let workoutConfig = HKWorkoutConfiguration()
        workoutConfig.activityType = .traditionalStrengthTraining

        let builder = HKWorkoutBuilder(
            healthStore: healthStore,
            configuration: workoutConfig,
            device: .local()
        )

        let energySample = HKQuantitySample(
            type: HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!,
            quantity: HKQuantity(unit: .kilocalorie(), doubleValue: calories),
            start: startDate,
            end: endDate
        )

        let weakSelf = self

        builder.beginCollection(withStart: startDate) { success, error in
            guard success else {
                Task { @MainActor in
                    weakSelf.syncError = "Failed to begin workout collection: \(error?.localizedDescription ?? "unknown")"
                }
                return
            }

            builder.add([energySample]) { _, _ in }

            builder.endCollection(withEnd: endDate) { success, error in
                guard success else {
                    Task { @MainActor in
                        weakSelf.syncError = "Failed to end workout collection: \(error?.localizedDescription ?? "unknown")"
                    }
                    return
                }

                builder.finishWorkout { _, error in
                    Task { @MainActor in
                        if let error = error {
                            weakSelf.syncError = "Failed to save workout: \(error.localizedDescription)"
                        } else {
                            weakSelf.syncError = nil
                        }
                    }
                }
            }
        }
    }
    
    func fetchWeightData(completion: @escaping ([WeightDataPoint]) -> Void) {
        guard isAuthorized else { return }
        
        let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .month, value: -3, to: Date())!
        
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: Date())
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        
        let query = HKSampleQuery(
            sampleType: weightType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sortDescriptor]
        ) { _, samples, _ in
            let dataPoints = (samples as? [HKQuantitySample])?.map { sample in
                WeightDataPoint(
                    date: sample.startDate,
                    weight: sample.quantity.doubleValue(for: HKUnit.gramUnit(with: .kilo))
                )
            } ?? []
            
            DispatchQueue.main.async {
                completion(dataPoints)
            }
        }
        
        healthStore.execute(query)
    }
}

struct WeightDataPoint: Identifiable {
    let id = UUID()
    let date: Date
    let weight: Double
}
