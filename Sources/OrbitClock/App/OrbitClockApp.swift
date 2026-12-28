import SwiftUI
@main struct OrbitClockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    private let data = try? DataSet.load()
    var body: some Scene {
        WindowGroup("OrbitClock") {
            if let data { ContentView(data:data).frame(minWidth:1040,minHeight:680) }
            else { Text("Missions.json could not be opened. Rebuild the app with its resources.").padding() }
        }
        .defaultSize(width:1460,height:920)
        .windowResizability(.contentMinSize)
    }
}
final class AppDelegate:NSObject,NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
