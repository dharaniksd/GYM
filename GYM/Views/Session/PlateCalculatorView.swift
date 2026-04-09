import SwiftUI

// MARK: - Plate Calculator View

struct PlateCalculatorView: View {
    @State private var settings = UserSettings.shared
    @State private var targetWeight: Double = 100
    @State private var barWeight: Double = 20
    @State private var useKg: Bool = true

    private let kgBarWeights: [Double]  = [10, 15, 20, 25]
    private let lbBarWeights: [Double]  = [25, 35, 45, 55]
    private let kgPlates: [Double]      = [1.25, 2.5, 5, 10, 15, 20, 25]
    private let lbPlates: [Double]      = [2.5, 5, 10, 25, 35, 45]

    private var barWeightOptions: [Double] { useKg ? kgBarWeights : lbBarWeights }
    private var availablePlates: [Double] { useKg ? kgPlates : lbPlates }
    private var unit: String { useKg ? "kg" : "lb" }

    private var weightPerSide: Double { max((targetWeight - barWeight) / 2.0, 0) }

    /// Greedy plate distribution (heaviest first)
    private var platesPerSide: [(plate: Double, count: Int)] {
        var remaining = weightPerSide
        var result: [(plate: Double, count: Int)] = []
        for plate in availablePlates.sorted(by: >) {
            if plate <= remaining + 0.001 {
                let count = Int(remaining / plate)
                if count > 0 {
                    result.append((plate, count))
                    remaining -= plate * Double(count)
                    remaining = max(remaining, 0)
                }
            }
        }
        return result
    }

    private var totalPlateWeight: Double {
        platesPerSide.reduce(0) { $0 + $1.plate * Double($1.count) } * 2
    }

    private var achievableWeight: Double { barWeight + totalPlateWeight }

    var body: some View {
        NavigationStack {
            Form {
                // Unit / Bar selection
                Section("Setup") {
                    Picker("Unit", selection: $useKg) {
                        Text("kg").tag(true)
                        Text("lb").tag(false)
                    }
                    .pickerStyle(.segmented)

                    Picker("Bar Weight", selection: $barWeight) {
                        ForEach(barWeightOptions, id: \.self) { w in
                            Text("\(w.formatted(.number)) \(unit)").tag(w)
                        }
                    }
                }

                // Target weight input
                Section("Target Weight") {
                    HStack {
                        Text("Total Weight")
                        Spacer()
                        TextField("0", value: $targetWeight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text(unit).foregroundStyle(.secondary)
                    }

                    // Quick add buttons
                    HStack(spacing: 8) {
                        ForEach([-10.0, -5.0, -2.5, 2.5, 5.0, 10.0], id: \.self) { delta in
                            Button {
                                targetWeight = max(barWeight, targetWeight + delta)
                            } label: {
                                Text(delta > 0 ? "+\(delta.formatted(.number))" : delta.formatted(.number))
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(delta > 0 ? Color.green.opacity(0.15) : Color.red.opacity(0.15))
                                    .foregroundStyle(delta > 0 ? .green : .red)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Result
                Section("Plate Setup") {
                    if platesPerSide.isEmpty {
                        Text("Just the bar (\(barWeight.formatted(.number)) \(unit))")
                            .foregroundStyle(.secondary)
                    } else {
                        // Visual bar representation
                        BarVisualizationView(
                            platesPerSide: platesPerSide,
                            barWeight: barWeight,
                            unit: unit
                        )
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                        .listRowBackground(Color.clear)

                        ForEach(platesPerSide, id: \.plate) { item in
                            HStack {
                                Circle()
                                    .fill(plateColor(item.plate))
                                    .frame(width: 12, height: 12)
                                Text("\(item.plate.formatted(.number)) \(unit) plate")
                                Spacer()
                                Text("× \(item.count) per side")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if abs(achievableWeight - targetWeight) > 0.01 {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Closest achievable: \(achievableWeight.formatted(.number)) \(unit)")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                // Summary
                Section("Summary") {
                    LabeledContent("Bar", value: "\(barWeight.formatted(.number)) \(unit)")
                    LabeledContent("Plates (each side)", value: "\((totalPlateWeight / 2).formatted(.number)) \(unit)")
                    LabeledContent("Total", value: "\(achievableWeight.formatted(.number)) \(unit)")
                        .bold()
                }
            }
            .navigationTitle("Plate Calculator")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                useKg = settings.weightUnit == .kg
                barWeight = useKg ? 20 : 45
            }
            .onChange(of: useKg) { _, newVal in
                // Convert current weight when switching units
                if newVal {
                    targetWeight = (targetWeight / 2.20462).rounded(.toNearestOrAwayFromZero)
                    barWeight = 20
                } else {
                    targetWeight = (targetWeight * 2.20462).rounded(.toNearestOrAwayFromZero)
                    barWeight = 45
                }
            }
        }
    }

    private func plateColor(_ weight: Double) -> Color {
        // Standard IWF/IPF plate colors
        if useKg {
            switch weight {
            case 25:    return .red
            case 20:    return .blue
            case 15:    return .yellow
            case 10:    return .green
            case 5:     return .white
            case 2.5:   return .red.opacity(0.5)
            case 1.25:  return .gray
            default:    return .gray
            }
        } else {
            switch weight {
            case 45:    return .blue
            case 35:    return .yellow
            case 25:    return .green
            case 10:    return .white
            case 5:     return .red.opacity(0.5)
            case 2.5:   return .gray
            default:    return .gray
            }
        }
    }
}

// MARK: - Bar Visualization

private struct BarVisualizationView: View {
    let platesPerSide: [(plate: Double, count: Int)]
    let barWeight: Double
    let unit: String

    private var flatPlates: [Double] {
        platesPerSide.flatMap { item in
            Array(repeating: item.plate, count: min(item.count, 4))
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Spacer()
            // Left plates (mirrored)
            HStack(spacing: 2) {
                ForEach(flatPlates.reversed(), id: \.self) { plate in
                    plateRect(weight: plate, flipped: true)
                }
            }

            // Bar
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.systemGray3))
                .frame(width: 60, height: 12)

            // Right plates
            HStack(spacing: 2) {
                ForEach(flatPlates, id: \.self) { plate in
                    plateRect(weight: plate, flipped: false)
                }
            }
            Spacer()
        }
        .frame(height: 60)
    }

    private func plateRect(weight: Double, flipped: Bool) -> some View {
        let h: CGFloat = min(16 + weight * 1.5, 56)
        return RoundedRectangle(cornerRadius: 3)
            .fill(colorForPlate(weight))
            .frame(width: 10, height: h)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.black.opacity(0.2), lineWidth: 0.5)
            )
    }

    private func colorForPlate(_ weight: Double) -> Color {
        switch weight {
        case 25, 45: return .red
        case 20, 35: return .blue
        case 15:     return .yellow
        case 10:     return .green
        case 5:      return Color(.systemGray4)
        default:     return Color(.systemGray5)
        }
    }
}
