import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var showSessionDrawer = false
    @State private var showReceiveSheet = false
    @State private var showNewSaveSheet = false
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if store.activeSession != nil, store.activeSave != nil {
                    EditorView()
                } else {
                    HomeView(
                        showReceiveSheet: $showReceiveSheet,
                        showNewSaveSheet: $showNewSaveSheet,
                        showFileImporter: $showFileImporter
                    )
                }
            }
            .navigationTitle("saves editor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSessionDrawer = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                    .accessibilityLabel("開啟工作階段清單")
                }

                if store.activeSession != nil {
                    ToolbarItemGroup(placement: .navigationBarTrailing) {
                        Button {
                            store.undo()
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                        }
                        .disabled(!store.canUndo)
                        .accessibilityLabel("復原")

                        Button {
                            store.redo()
                        } label: {
                            Image(systemName: "arrow.uturn.forward")
                        }
                        .disabled(!store.canRedo)
                        .accessibilityLabel("重做")
                    }
                }
            }
        }
        .sheet(isPresented: $showSessionDrawer) {
            SessionDrawerSheet(
                onNewSaveTapped: {
                    showSessionDrawer = false
                    store.activeSession = nil
                    store.activeSave = nil
                }
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showReceiveSheet) {
            TransferReceiveSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showNewSaveSheet) {
            NewSaveSheet()
                .environmentObject(store)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
        .overlay(alignment: .bottom) {
            if let msg = store.toastMessage {
                Text(msg)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(store.toastIsError ? Color.red : Color(red: 0.06, green: 0.16, blue: 0.18))
                            .shadow(radius: 8)
                    )
                    .padding(.bottom, 20)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            store.showToast("無法開啟檔案：\(error.localizedDescription)", isError: true)
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                try store.importSave(data: data, name: url.lastPathComponent, regionHint: nil)
                store.showToast("存檔匯入成功")
            } catch {
                store.showToast(error.localizedDescription, isError: true)
            }
        }
    }
}
