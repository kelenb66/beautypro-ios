//
//  ContentView.swift
//  可乐美化包 Pro — 根视图
//
//  by可乐
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var state: AppState

    private var importTypes: [UTType] {
        var types: [UTType] = [.zip, .archive, .data]
        if let pak = UTType(filenameExtension: "pak") { types.append(pak) }
        return types
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Theme.bg.ignoresSafeArea()

            Group {
                if state.phase == .intro {
                    IntroView()
                        .transition(.opacity)
                } else {
                    MainView()
                        .transition(.opacity)
                }
            }

            if state.phase == .main && state.panelVisible {
                FloatingPanel()
                    .padding(.trailing, 14)
                    .padding(.bottom, 16)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }

            if let toast = state.toast {
                VStack {
                    Text(toast)
                        .font(Theme.cn(12, .medium))
                        .foregroundColor(Theme.bg)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule().fill(Theme.gold)
                        )
                        .padding(.top, 10)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $state.showImporter,
            allowedContentTypes: importTypes
        ) { result in
            switch result {
            case .success(let url):
                state.handleImport(url: url)
            case .failure(let error):
                state.showToast("选择文件失败：\(error.localizedDescription)")
            }
        }
        .sheet(isPresented: $state.showShare) {
            ShareSheet(url: state.shareURL)
        }
    }
}
