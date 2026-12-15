import SwiftUI

/// The on-screen indicator: a capsule docked to a screen edge that shows the dictation state
/// and starts, stops or cancels dictation.
struct OverlayPillView: View {
    @ObservedObject var model: OverlayModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private static let foreground = Color(red: 0.96, green: 0.96, blue: 0.97)
    private static let tint = Color(red: 0.118, green: 0.118, blue: 0.129).opacity(0.6)
    private static let errorTint = Color(red: 0.282, green: 0.173, blue: 0.031).opacity(0.88)
    private static let errorForeground = Color(red: 1, green: 0.816, blue: 0.541)
    private static let errorGlyph = Color(red: 1, green: 0.702, blue: 0.251)
    private static let errorStroke = Color(red: 1, green: 0.702, blue: 0.251).opacity(0.5)
    
    private var size: CGSize {
        OverlayMetrics.pillSize(edge: model.edge, state: model.state, isHovering: model.isHovering)
    }
    
    private var isVertical: Bool {
        model.edge.isVertical
    }
    
    private var isError: Bool {
        if case .error = model.state { return true }
        return false
    }
    
    private var isDimmed: Bool {
        model.state == .idle && !model.isHovering
    }
    
    private var showsCloseButton: Bool {
        model.state == .recording || model.state == .transcribing
    }
    
    private var closeButtonInset: CGFloat {
        ((isVertical ? size.width : size.height) - OverlayMetrics.closeButtonSize) / 2
    }
    
    private var transition: Animation? {
        reduceMotion ? nil : .easeOut(duration: OverlayMetrics.transitionDuration)
    }
    
    private var dockAlignment: Alignment {
        switch model.edge {
        case .bottom: return .bottom
        case .left: return .leading
        case .right: return .trailing
        }
    }
    
    var body: some View {
        ZStack {
            background
            content
        }
        .frame(width: size.width, height: size.height)
        .opacity(isDimmed ? OverlayMetrics.idleOpacity : 1)
        .animation(transition, value: size)
        .animation(transition, value: model.state)
        .animation(transition, value: model.isHovering)
        .padding(OverlayMetrics.shadowPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: dockAlignment)
        .environment(\.colorScheme, .dark)
    }
    
    // MARK: - Background
    
    private var background: some View {
        ZStack {
            Capsule()
                .fill(Color.black)
                .shadow(color: .black.opacity(0.32), radius: 6, y: 3)
            OverlayBlurView()
                .clipShape(Capsule())
            Capsule()
                .fill(isError ? Self.errorTint : Self.tint)
            Capsule()
                .strokeBorder(isError ? Self.errorStroke : Color.white.opacity(isDimmed ? 0.55 : 0.16), lineWidth: isDimmed ? 1 : 0.5)
            Capsule()
                .stroke(Color.black.opacity(0.35), lineWidth: 0.5)
        }
    }
    
    // MARK: - Content
    
    private var content: some View {
        let layout = isVertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            stateContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Capsule())
                .gesture(pressGesture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Dictation")
                .accessibilityValue(accessibilityState)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { model.onActivate?() }
            
            if showsCloseButton {
                closeButton
                    .padding(isVertical ? .bottom : .trailing, closeButtonInset)
                    .transition(.opacity)
            }
        }
        .font(.system(size: OverlayMetrics.fontSize, weight: .medium))
        .foregroundStyle(isError ? Self.errorForeground : Self.foreground)
    }
    
    @ViewBuilder
    private var stateContent: some View {
        let layout = isVertical ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        switch model.state {
        case .idle:
            if model.isHovering {
                layout {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 12))
                    if !isVertical {
                        Text(model.shortcut)
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.72))
                            .lineLimit(1)
                    }
                }
                .transition(.opacity)
            } else {
                Color.clear
            }
        
        case .recording:
            layout {
                RecordingDot(animated: !reduceMotion)
                LevelBars(levels: model.levels, vertical: isVertical, animated: !reduceMotion)
                if !isVertical, let start = model.recordingStartedAt {
                    ElapsedTime(start: start)
                }
            }
            .transition(.opacity)
        
        case .transcribing:
            layout {
                ActivityDots(vertical: isVertical, animated: !reduceMotion)
                if !isVertical {
                    Text("Transcribing")
                        .foregroundStyle(Color.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .transition(.opacity)
        
        case .error(let message):
            layout {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Self.errorGlyph)
                errorText(message)
            }
            .padding(.horizontal, isVertical ? 0 : OverlayMetrics.contentPadding)
            .padding(.vertical, isVertical ? OverlayMetrics.contentPadding : 0)
            .transition(.opacity)
        }
    }
    
    @ViewBuilder
    private func errorText(_ message: String) -> some View {
        if isVertical {
            let length = OverlayMetrics.errorTextLength(forPillLength: size.height)
            Text(message)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: length)
                .fixedSize()
                .rotationEffect(.degrees(-90))
                .frame(width: OverlayMetrics.fontSize + 4, height: length)
        } else {
            Text(message)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
    
    private var closeButton: some View {
        Button {
            model.onCancel?()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.85))
                .frame(width: OverlayMetrics.closeButtonSize, height: OverlayMetrics.closeButtonSize)
                .background(Circle().fill(Color.white.opacity(0.16)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cancel dictation")
    }
    
    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { _ in model.onPress?() }
            .onEnded { _ in model.onRelease?() }
    }
    
    private var accessibilityState: String {
        switch model.state {
        case .idle: return "Ready"
        case .recording: return "Recording"
        case .transcribing: return "Transcribing"
        case .error(let message): return message
        }
    }
}

/// Red recording dot that pulses unless motion is reduced.
private struct RecordingDot: View {
    let animated: Bool
    
    var body: some View {
        let dot = Circle()
            .fill(Color(red: 1, green: 0.271, blue: 0.227))
            .frame(width: 8, height: 8)
        if animated {
            dot.phaseAnimator([1.0, 0.45]) { view, opacity in
                view.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.7)
            }
        } else {
            dot
        }
    }
}

/// Microphone level history drawn as bars; a fixed profile when motion is reduced.
private struct LevelBars: View {
    let levels: [Float]
    let vertical: Bool
    let animated: Bool
    
    private static let restingProfile: [Float] = [0.3, 0.55, 0.8, 1, 0.7, 0.5, 0.35, 0.6]
    
    var body: some View {
        let values = animated ? levels : Self.restingProfile
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
        layout {
            ForEach(values.indices, id: \.self) { index in
                let length = 4 + CGFloat(values[index]) * 16
                RoundedRectangle(cornerRadius: 1.5)
                    .frame(width: vertical ? length : 3, height: vertical ? 3 : length)
            }
        }
        .frame(width: vertical ? 20 : nil, height: vertical ? nil : 20)
        .animation(animated ? .linear(duration: 0.08) : nil, value: values)
    }
}

/// Minutes and seconds since the recording started.
private struct ElapsedTime: View {
    let start: Date
    
    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { context in
            let seconds = max(Int(context.date.timeIntervalSince(start)), 0)
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.8))
                .frame(minWidth: 28, alignment: .leading)
        }
    }
}

/// Three dots that pulse in turn while transcribing; steady when motion is reduced.
private struct ActivityDots: View {
    let vertical: Bool
    let animated: Bool
    
    private static let period = 1.1
    private static let stagger = 0.18
    
    var body: some View {
        TimelineView(.animation(paused: !animated)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let layout = vertical ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(0..<3, id: \.self) { index in
                    let pulse = animated ? Self.pulse(at: time - Double(index) * Self.stagger) : 0.73
                    Circle()
                        .frame(width: 5, height: 5)
                        .opacity(0.25 + 0.75 * pulse)
                        .scaleEffect(animated ? 0.8 + 0.3 * pulse : 1)
                }
            }
        }
    }
    
    /// Rises quickly to full strength, then fades back over the rest of the period
    private static func pulse(at time: TimeInterval) -> Double {
        let phase = (time / period).truncatingRemainder(dividingBy: 1)
        let wrapped = phase < 0 ? phase + 1 : phase
        return wrapped < 0.4 ? wrapped / 0.4 : (1 - wrapped) / 0.6
    }
}
