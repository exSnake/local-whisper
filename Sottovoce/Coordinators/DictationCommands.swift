/// The requests the hotkey gesture and the indicator can make of dictation.
/// Each call returns once the request has been carried out or ignored.
@MainActor
protocol DictationCommands: AnyObject {
    /// Start recording when idle or showing an error; ignored while recording or transcribing.
    func startRecordingIfIdle() async
    /// Start when idle, stop and transcribe when recording; ignored while transcribing.
    func toggleRecording() async
    /// Stop the recording and transcribe it; ignored when not recording.
    /// Requested while a start is still running, it runs once that start has finished.
    func stopRecordingAndTranscribe() async
    /// Discard the recording or the transcription in progress; nothing is typed.
    /// Requested while a start is still running, it wins over any stop and runs once that start has finished.
    func cancel() async
}
