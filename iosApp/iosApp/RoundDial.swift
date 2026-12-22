import SwiftUI

/// A quarter-circle dial filling the bottom-right corner. Options sit around its curved edge; the selected one rests at
/// the bottom (left) end and earlier options fan upwards, fading with distance. Swipe around the curve to turn it; it
/// snaps to an option with a click. Tapping an option selects it.
struct RoundDial: View {
    let labels: [String]
    @Binding var selection: Int
    let radius: CGFloat

    /// Where the selected option rests, measured from the bottom edge (pointing left from the corner) towards the top.
    static let restAngle = Angle.degrees(17)
    /// Angular distance between neighbouring options.
    static let step = Angle.degrees(22)

    /// Selection plus the drag's fractional turn, so options follow the finger between snaps.
    @State private var dragStart: (angle: Angle, position: Double)?
    @State private var position: Double?
    /// Whether the drag has pushed past the first or last option, into the stretch.
    @State private var isPastEnd = false

    private var labelRadius: CGFloat { radius * 0.7 }

    var body: some View {
        let current = position ?? Double(selection)
        ZStack(alignment: .bottomTrailing) {
            QuarterDisc()
                .fill(.thinMaterial)
                .overlay(QuarterDisc().stroke(.secondary.opacity(0.4), lineWidth: 1))
            slotMarker
            ForEach(labels.indices, id: \.self) { index in
                label(index, current: current)
            }
        }
        .frame(width: radius, height: radius)
        .contentShape(QuarterDisc())
        .gesture(turnGesture)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: isPastEnd) { _, pastEnd in pastEnd }
        .accessibilityElement()
        .accessibilityLabel("Rounds shown")
        .accessibilityValue(labels[selection])
        .accessibilityIdentifier("round-dial")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: selection = min(selection + 1, labels.count - 1)
            case .decrement: selection = max(selection - 1, 0)
            @unknown default: break
            }
        }
    }

    /// Highlight under the resting slot, so the selected option visibly sits in it.
    private var slotMarker: some View {
        Capsule()
            .fill(.tint.opacity(0.25))
            .frame(width: 66, height: 34)
            .position(point(at: Self.restAngle, radius: labelRadius))
    }

    private func label(_ index: Int, current: Double) -> some View {
        // Later options than the current one sit below the bottom edge, out of sight.
        let distance = current - Double(index)
        let angle = Self.restAngle + Self.step * distance
        let isSelected = index == selection
        return Text(labels[index])
            .font(.system(size: isSelected ? 22 : 18, weight: isSelected ? .bold : .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .opacity(opacity(distance: distance) * edgeFade(angle))
            .position(point(at: angle, radius: labelRadius))
    }

    private func opacity(distance: Double) -> Double {
        if distance < -0.5 { return 0 }
        if distance < 0 { return 1 + distance * 2 }
        return max(0.15, 1 - distance * 0.25)
    }

    /// Fades labels out as they near the dial's top end, so none spill past it.
    private func edgeFade(_ angle: Angle) -> Double {
        min(max((82 - angle.degrees) / 12, 0), 1)
    }

    /// Converts a dial angle (0° pointing left from the corner, 90° pointing up) to a point in the dial's frame.
    private func point(at angle: Angle, radius r: CGFloat) -> CGPoint {
        CGPoint(x: radius - r * cos(angle.radians), y: radius - r * sin(angle.radians))
    }

    private func angle(of location: CGPoint) -> Angle {
        .radians(atan2(radius - location.y, radius - location.x))
    }

    /// One gesture for both turning and tapping, starting at the first touch so the dial follows the finger at once
    /// (separate tap handlers on the labels made a swipe wait to see whether it was a tap).
    private var turnGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard dragStart != nil || value.translation.magnitude > 2 else { return }
                let start = dragStart ?? (angle(of: value.startLocation), Double(selection))
                dragStart = start
                let turned = (angle(of: value.location) - start.angle).degrees / Self.step.degrees
                let last = Double(labels.count - 1)
                var next = start.position + turned
                // Resist past either end rather than stopping dead.
                if next < 0 { next /= 3 } else if next > last { next = last + (next - last) / 3 }
                isPastEnd = next < 0 || next > last
                position = next
                let nearest = Int(min(max(next.rounded(), 0), last))
                if nearest != selection { selection = nearest }
            }
            .onEnded { value in
                if dragStart == nil, value.translation.magnitude <= 2 {
                    select(nearestLabelTo: value.location)
                }
                dragStart = nil
                isPastEnd = false
                withAnimation(.snappy) { position = nil }
            }
    }

    private func select(nearestLabelTo location: CGPoint) {
        let current = Double(selection)
        let nearest = labels.indices
            .filter { index in
                let distance = current - Double(index)
                return opacity(distance: distance) * edgeFade(Self.restAngle + Self.step * distance) > 0
            }
            .min { a, b in
                labelDistance(a, to: location, current: current) < labelDistance(b, to: location, current: current)
            }
        if let nearest, labelDistance(nearest, to: location, current: current) < 40 {
            withAnimation(.snappy) { selection = nearest }
        }
    }

    private func labelDistance(_ index: Int, to location: CGPoint, current: Double) -> CGFloat {
        let center = point(at: Self.restAngle + Self.step * (current - Double(index)), radius: labelRadius)
        return hypot(center.x - location.x, center.y - location.y)
    }
}

/// A quarter of a circle centred on the bottom-right corner of its frame.
struct QuarterDisc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.maxX, y: rect.maxY),
            radius: min(rect.width, rect.height),
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

private extension CGSize {
    var magnitude: CGFloat { hypot(width, height) }
}
