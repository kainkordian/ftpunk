import SwiftUI
import FTPunkDomain

struct ResultView: View {
    @Bindable var model: AppModel
    let engine: RampEngine
    var body: some View {
        if engine.recordedNothing { NothingRecordedView(reason: engine.session.endReason) { model.closeCockpit() } }
        else { RideSummaryView(model: model, session: engine.session, done: { model.closeCockpit() }) }
    }
}

/// A ride that ended before the first pedal stroke has no recording to summarise.
private struct NothingRecordedView: View {
    let reason: String?
    let done: () -> Void
    var body: some View {
        VStack(spacing: Space.l) {
            Image(systemName: "tray").ftpText(.largeTitle).foregroundStyle(Theme.secondary).accessibilityHidden(true)
            Text("Nothing recorded").ftpText(.title2, weight: .bold)
            Text("The ride ended before the first pedal stroke, so nothing was saved.").foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
            if let reason { Text(reason).ftpText(.footnote).foregroundStyle(Theme.secondary).multilineTextAlignment(.center) }
            Button("Done", action: done).buttonStyle(FTPunkPrimaryButtonStyle()).accessibilityIdentifier("nothing-recorded-done")
        }.padding(Space.xl).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
