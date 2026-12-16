import AppKit
import Combine
import SwiftUI

/// Owns the on-screen indicator: its panel, placement, dragging and snapping,
/// and the link between the pill and the dictation commands.
@MainActor
final class OverlayController {
    private let session: DictationSession
    private let commands: any DictationCommands
    private let levels: AsyncStream<Float>
    private let preferences: Preferences
    private let shortcutKeycaps: () -> [Keycap]
    /// The indicator state, also shown by the popover's dictation strip.
    let model = OverlayModel()
    private var panel: OverlayPanel?
    private var placement = OverlayPlacement.load()
    private var drag: DragSession?
    private var layoutGeneration = 0
    private var levelTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    
    /// `levels` are microphone levels in 0...1, shown only while recording. `shortcutKeycaps` gives the
    /// shortcut as shown to the user, read at start and each time the pointer enters the pill.
    init(
        session: DictationSession,
        commands: any DictationCommands,
        levels: AsyncStream<Float>,
        preferences: Preferences,
        shortcutKeycaps: @escaping () -> [Keycap]
    ) {
        self.session = session
        self.commands = commands
        self.levels = levels
        self.preferences = preferences
        self.shortcutKeycaps = shortcutKeycaps
    }
    
    /// Start following the dictation session and show the indicator if the setting allows it.
    func start() {
        model.edge = placement.edge
        model.shortcut = shortcutKeycaps()
        model.onPress = { [weak self] in self?.pointerMoved() }
        model.onRelease = { [weak self] in self?.pointerReleased() }
        model.onActivate = { [weak self] in self?.toggleRecording() }
        model.onCancel = { [weak self] in self?.cancel() }
        
        preferences.$showOverlayIndicator
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                if isEnabled {
                    self?.show()
                } else {
                    self?.hide()
                }
            }
            .store(in: &cancellables)
        
        session.$state
            .removeDuplicates()
            .sink { [weak self] state in
                self?.update(for: state)
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                self?.applyLayout(animated: false)
            }
            .store(in: &cancellables)
        
        let levels = self.levels
        levelTask = Task { [weak self] in
            for await level in levels {
                guard let self, self.model.state == .recording else { continue }
                self.model.pushLevel(level)
            }
        }
    }
    
    // MARK: - Visibility
    
    private func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        applyLayout(animated: false, isEnabled: true)
        panel.orderFrontRegardless()
    }
    
    private func hide() {
        panel?.orderOut(nil)
        drag = nil
        model.isHovering = false
    }
    
    private func makePanel() -> OverlayPanel {
        let panel = OverlayPanel(contentRect: .zero)
        let hostingView = OverlayHostingView(rootView: OverlayPillView(model: model))
        hostingView.sizingOptions = []
        hostingView.onHoverChange = { [weak self] isHovering in
            self?.hoverChanged(isHovering)
        }
        panel.contentView = hostingView
        return panel
    }
    
    // MARK: - State
    
    private func update(for state: TranscriptionState) {
        let wasRecording = model.state == .recording
        model.state = state
        
        if state == .recording, !wasRecording {
            model.resetLevels()
            model.recordingStartedAt = Date()
        } else if state != .recording {
            model.recordingStartedAt = nil
        }
        applyLayout(animated: true)
    }
    
    private func hoverChanged(_ isHovering: Bool) {
        guard model.isHovering != isHovering else { return }
        if isHovering {
            model.shortcut = shortcutKeycaps()
        }
        model.isHovering = isHovering
        applyLayout(animated: true)
    }
    
    // MARK: - Actions
    
    private func toggleRecording() {
        Task { await commands.toggleRecording() }
    }
    
    private func cancel() {
        Task { await commands.cancel() }
    }
    
    private func pointerMoved() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation
        
        guard var session = drag else {
            drag = DragSession(mouseStart: mouse, originStart: panel.frame.origin)
            return
        }
        
        let offset = CGPoint(x: mouse.x - session.mouseStart.x, y: mouse.y - session.mouseStart.y)
        if !session.isDragging {
            guard hypot(offset.x, offset.y) >= OverlayMetrics.dragThreshold else { return }
            session.isDragging = true
            drag = session
        }
        panel.setFrameOrigin(CGPoint(x: session.originStart.x + offset.x, y: session.originStart.y + offset.y))
    }
    
    private func pointerReleased() {
        let session = drag
        drag = nil
        
        if session?.isDragging == true {
            snapToNearestEdge()
        } else {
            toggleRecording()
        }
    }
    
    // MARK: - Layout
    
    private func snapToNearestEdge() {
        guard let panel else { return }
        let pillFrame = panel.frame.insetBy(dx: OverlayMetrics.shadowPadding, dy: OverlayMetrics.shadowPadding)
        placement = OverlayPlacement.nearest(to: CGPoint(x: pillFrame.midX, y: pillFrame.midY))
        placement.save()
        model.edge = placement.edge
        
        guard let target = targetFrame(), !reduceMotion else {
            applyLayout(animated: false)
            return
        }
        layoutGeneration += 1
        NSAnimationContext.runAnimationGroup { context in
            context.duration = OverlayMetrics.transitionDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
        }
    }
    
    /// Window frame that holds the pill, with room for its shadow, for the current placement and state.
    private func targetFrame() -> CGRect? {
        guard let screen = placement.screen else { return nil }
        let size = OverlayMetrics.pillSize(edge: model.edge, state: model.state, isHovering: model.isHovering)
        return placement.pillFrame(size: size, on: screen)
            .insetBy(dx: -OverlayMetrics.shadowPadding, dy: -OverlayMetrics.shadowPadding)
    }
    
    /// Fit the window to the pill. When the pill shrinks, the window keeps the larger frame
    /// until the pill's own transition has finished, so the transition is not clipped.
    /// `isEnabled` overrides the stored setting, for callers that run before the setting has changed.
    private func applyLayout(animated: Bool, isEnabled: Bool? = nil) {
        discardStaleDrag()
        guard let panel, panel.isVisible || (isEnabled ?? preferences.showOverlayIndicator), drag == nil,
              let target = targetFrame() else { return }
        
        layoutGeneration += 1
        let generation = layoutGeneration
        let current = panel.frame
        
        guard animated, !reduceMotion, !current.isEmpty, !target.contains(current) else {
            panel.setFrame(target, display: true)
            return
        }
        
        panel.setFrame(target.union(current), display: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + OverlayMetrics.transitionDuration) { [weak self] in
            guard let self, self.layoutGeneration == generation, self.drag == nil else { return }
            panel.setFrame(target, display: true)
        }
    }
    
    /// Forget a drag whose release never arrived, so layout cannot stay frozen
    private func discardStaleDrag() {
        if drag != nil, NSEvent.pressedMouseButtons & 1 == 0 {
            drag = nil
        }
    }
    
    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
}
