// Views/ContentView.swift
import SwiftUI
import UniformTypeIdentifiers
import Zip
import SwiftUIIntrospect

struct ContentView: View {
    @Environment(WebsiteStore.self) var store: WebsiteStore
    @State private var showingImporter = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var selectedWebsite: Website?
    @State private var baseVC:UIViewController? = nil
    @State private var webViewMod:WebViewModel = SFSafariVCModel()
    var body: some View {
        NavigationView {
            List {
                ForEach(store.websites) { website in
                    WebsiteRow(
                        website: website,
                        isRunning: store.isServerRunning(for: website.id),
                        onRename: { newName in
                            store.updateWebsiteName(website.id, newName: newName)
                        },
                        onStart: {
                            Task {
                                do {
                                    let _ = try await store.startServer(for: website)
                                } catch {
                                    errorMessage = "启动服务器失败: \(error.localizedDescription)"
                                    showingError = true
                                }
                            }
                        },
                        onStop: {
                            Task { @MainActor in
                                await store.stopServer(for: website.id)
                            }
                        },
                        onBrowse: {
                            if let url = website.url {
                                selectedWebsite = website
                            }
                        },
                        onDelete: {
                            Task { @MainActor in
                                await store.deleteWebsite(website.id)
                            }
                        }
                    )
                }
                .onDelete { indices in
                    Task { @MainActor in
                        for index in indices {
                            let website = store.websites[index]
                            await store.deleteWebsite(website.id)
                        }
                    }
                }
            }
            .navigationTitle("网站管理")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingImporter = true
                    }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.zip, .archive],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .alert("错误", isPresented: $showingError) {
                Button("确定", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .onChange(of: selectedWebsite, initial: true, { oldValue, newValue in
                // 在变化的时候才打开
                if oldValue == nil, let newValue {
                    let website = newValue
                    if let url = website.url,let baseVC {
                        Task { @MainActor in
                            // 等待WebView关闭
                            await webViewMod.showWebView(url: url,baseVC:baseVC)
                            // 关闭了，正确反映状态
                            selectedWebsite = nil
                        }
                    } else {
                        // 数据缺失，导致打不开，更新状态确保正确反映没打开
                        selectedWebsite = nil
                    }
                } else {
                    // 只是从别的VC返回回来，值没变化（因为启用了initial: true）
                }
            })
            // 捕捉当前页面underlying的UIViewController，为了一会二推出SFSafariViewController
            .introspect(.viewController, on: .iOS(.v26)) { (vc:UIViewController) in
                baseVC = vc
            }
        }
    }
    
    private func handleFileImport(_ result: Result<[URL], Error>) {
        Task {
            do {
                let selectedFiles = try result.get()
                guard let fileURL = selectedFiles.first else { return }
                
                // 关键：开始安全访问
                let securityScoped = fileURL.startAccessingSecurityScopedResource()
                defer {
                    if securityScoped {
                        fileURL.stopAccessingSecurityScopedResource()
                    }
                }
                
                let website = try await processZipFile(fileURL)
                store.addWebsite(website)
                
            } catch {
                errorMessage = "处理文件失败: \(error.localizedDescription)"
                showingError = true
            }
        }
    }
    
    private func processZipFile(_ fileURL: URL) async throws -> Website {
        // 生成随机文件夹名
        let folderName = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(folderName)
        
        // 复制到临时目录
        let tempZipPath = tempDir.appendingPathComponent("temp.zip")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: fileURL, to: tempZipPath)
        
        // 解压
        try Zip.unzipFile(tempZipPath, destination: tempDir, overwrite: true, password: nil)
        
        // 检查dist目录和index.html
        let distDir = tempDir.appendingPathComponent("dist")
        let indexPath = distDir.appendingPathComponent("index.html")
        
        guard FileManager.default.fileExists(atPath: distDir.path) else {
            throw NSError(domain: "解压失败", code: 1, userInfo: [NSLocalizedDescriptionKey: "压缩包不包含dist目录"])
        }
        
        guard FileManager.default.fileExists(atPath: indexPath.path) else {
            throw NSError(domain: "解压失败", code: 2, userInfo: [NSLocalizedDescriptionKey: "dist目录不包含index.html"])
        }
        
        // 移动到Documents/websites
        let websitesDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("websites")
        let finalDir = websitesDir.appendingPathComponent(folderName)
        
        if FileManager.default.fileExists(atPath: finalDir.path) {
            try FileManager.default.removeItem(at: finalDir)
        }
        
        try FileManager.default.moveItem(at: tempDir, to: finalDir)
        
        // 生成随机名字
        let randomName = generateRandomName()
        return Website(name: randomName, folderName: folderName)
    }
    
    private func generateRandomName() -> String {
        let emojis = ["🚀", "🌟", "🎯", "🔥", "💎", "🌈", "🦄", "🐙", "🦊", "🐼", "🐶", "🐱", "🐯", "🦁", "🐮", "🐷"]
        let animals = ["狐狸", "熊猫", "老虎", "狮子", "大象", "长颈鹿", "考拉", "袋鼠", "企鹅", "海豚"]
        
        let randomEmoji = emojis.randomElement() ?? "📁"
        let randomAnimal = animals.randomElement() ?? "项目"
        
        return "\(randomEmoji) \(randomAnimal) \(Int.random(in: 1...999))"
    }
}

struct WebsiteRow: View {
    let website: Website
    let isRunning: Bool
    let onRename: (String) -> Void
    let onStart: () -> Void
    let onStop: () -> Void
    let onBrowse: () -> Void
    let onDelete: () -> Void
    
    @State private var showingRenameAlert = false
    @State private var newName = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(website.name)
                    .font(.headline)
                Spacer()
                if let port = website.port, isRunning {
                    // 避免显示成:8,001
                    Text(":"+port.formatted(.number.grouping(.never)))
                        .font(.caption)
                        .foregroundColor(.green)
                        .padding(4)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(4)
                }
            }
            
            Text("添加于 \(website.dateAdded.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundColor(.gray)
            
            HStack(spacing: 8) {
                Button(action: {
                    newName = website.name
                    showingRenameAlert = true
                }) {
                    Text("重命名")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                
                if !isRunning {
                    Button(action: onStart) {
                        Text("启动")
                            .font(.caption)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button(action: onStop) {
                        Text("停止")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    
                    Button(action: onBrowse) {
                        Text("浏览")
                            .font(.caption)
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }
        }
        .padding(.vertical, 4)
        .alert("重命名", isPresented: $showingRenameAlert) {
            TextField("新名字", text: $newName)
            Button("取消", role: .cancel) { }
            Button("确定") {
                onRename(newName)
            }
        } message: {
            Text("请输入新的项目名称")
        }
    }
}
