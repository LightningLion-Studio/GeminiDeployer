// Models.swift
import Foundation
import Zip
import FlyingFox

struct Website: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    let originalName: String
    let folderName: String
    let dateAdded: Date
    var port: Int?
    
    var folderPath: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("websites")
            .appendingPathComponent(folderName)
    }
    
    var indexPath: URL {
        folderPath.appendingPathComponent("dist/index.html")
    }
    
    var url: URL? {
        guard let port = port else { return nil }
        return URL(string: "http://localhost:\(port)/index.html")
    }
    
    init(id: UUID = UUID(), name: String, folderName: String) {
        self.id = id
        self.name = name
        self.originalName = name
        self.folderName = folderName
        self.dateAdded = Date()
    }
}

@MainActor
@Observable
class WebsiteStore {
    var websites: [Website] = []
    var runningServers: [UUID: HTTPServer] = [:]
    
    private let storageKey = "websites"
    private let maxPort = 9000
    private let minPort = 8000
    
    init() {
        loadWebsites()
    }
    
    private func loadWebsites() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([Website].self, from: data) else {
            return
        }
        websites = decoded
    }
    
    private func saveWebsites() {
        if let encoded = try? JSONEncoder().encode(websites) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }
    
    func addWebsite(_ website: Website) {
        websites.append(website)
        saveWebsites()
    }
    
    func updateWebsiteName(_ id: UUID, newName: String) {
        if let index = websites.firstIndex(where: { $0.id == id }) {
            websites[index].name = newName
            saveWebsites()
        }
    }
    
    func deleteWebsite(_ id: UUID) async {
        websites.removeAll { $0.id == id }
        await stopServer(for: id)
        saveWebsites()
    }
    
    func availablePort() -> Int? {
        let usedPorts = websites.compactMap { $0.port }
        for port in minPort...maxPort {
            if !usedPorts.contains(port) {
                return port
            }
        }
        return nil
    }

    func listFilesInDirectory(at path: String) {
        let fileManager = FileManager.default
        
        do {
            // 获取目录内容
            let items = try fileManager.contentsOfDirectory(atPath: path)
            
            print("目录 \(path) 中的文件和文件夹：")
            print("--------------------------------")
            
            for item in items {
                let fullPath = (path as NSString).appendingPathComponent(item)
                var isDirectory: ObjCBool = false
                
                // 判断是文件还是文件夹
                if fileManager.fileExists(atPath: fullPath, isDirectory: &isDirectory) {
                    let type = isDirectory.boolValue ? "📁 文件夹" : "📄 文件"
                    print("\(type): \(item)")
                } else {
                    print("❓: \(item)")
                }
            }
            
        } catch {
            print("读取目录时出错: \(error.localizedDescription)")
        }
    }

    func startServer(for website: Website) async throws -> Int {
        // 停止已运行的服务器
        await stopServer(for: website.id)
        
        guard let port = availablePort() else {
            throw NSError(domain: "No available ports", code: 0)
        }
        
        let server = HTTPServer(port: UInt16(port))
        
        // 配置静态文件服务
        let distPath = website.folderPath.appendingPathComponent("dist")
        await server.appendRoute("GET /*", to: DirectoryHTTPHandler(root: distPath))
        
        // 启动服务器
        Task {
            try await server.run()
        }
        
        // 等待服务器启动
        try await server.waitUntilListening()
        
        // 更新网站端口并保存
        if let index = websites.firstIndex(where: { $0.id == website.id }) {
            websites[index].port = port
            saveWebsites()
        }
        
        runningServers[website.id] = server
        return port
    }
    
    func stopServer(for websiteId: UUID) async {
        if let server = runningServers[websiteId] {
            await server.stop()
            runningServers.removeValue(forKey: websiteId)
            
            // 清除端口号
            if let index = websites.firstIndex(where: { $0.id == websiteId }) {
                websites[index].port = nil
                saveWebsites()
            }
        }
    }
    
    func isServerRunning(for websiteId: UUID) -> Bool {
        return runningServers[websiteId] != nil
    }
}
