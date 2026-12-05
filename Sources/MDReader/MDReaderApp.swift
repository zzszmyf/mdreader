import SwiftUI

@main
struct MDReaderApp: App {
    @StateObject private var model = ReaderModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .frame(minWidth: 860, minHeight: 560)
        }
        .defaultSize(width: 1180, height: 780)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开目录…") {
                    model.chooseFolder()
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandGroup(after: .saveItem) {
                Button("重新载入当前文档") {
                    model.reloadSelected()
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("重新扫描目录") {
                    model.rescan()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
    }
}
