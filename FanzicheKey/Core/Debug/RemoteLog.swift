import Foundation
import UIKit

/// 远程日志上报：把真机运行日志实时 POST 到局域网内的 PC
///
/// 为什么需要它：没有 Mac 也没有 Apple 移动设备驱动时，`idevicesyslog` 用不了，
/// 真机上发生的一切（BLE 连接、认证帧、网络请求）都看不到。
/// 这个类把关键日志按批 POST 到 PC 端接收器，PC 侧落地成文本文件即可实时排查。
///
/// PC 端启动（管理员 PowerShell）：
///   powershell -ExecutionPolicy Bypass -File D:\apkwork\log_server.ps1
///
/// 默认上报地址 http://192.168.1.82:8899/log，可在 App 内用 UserDefaults
/// 覆盖 logHost / logPort 两个键。
final class RemoteLog {

    static let shared = RemoteLog()

    private let endpoint: URL
    private let session: URLSession
    private let lock = NSLock()
    private var pending: [String] = []
    private var flushing = false
    private let deviceTag: String
    private let formatter: DateFormatter

    private init() {
        let host = UserDefaults.standard.string(forKey: "logHost") ?? "192.168.1.42"
        let port = UserDefaults.standard.object(forKey: "logPort") as? Int ?? 8899
        endpoint = URL(string: "http://\(host):\(port)/log")!
        session = URLSession(configuration: .ephemeral)
        deviceTag = "\(UIDevice.current.name) iOS\(UIDevice.current.systemVersion)"
        formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"

        // 定时批量冲刷，避免每条日志一个请求
        DispatchQueue.main.async { [weak self] in
            Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
                self?.flush()
            }
        }
    }

    /// 记录一条日志：同时进系统日志（Console 可见）与上报队列
    func log(_ message: String, file: String = #file, line: Int = #line) {
        let name = (file as NSString).lastPathComponent
        let prefix = "[FZ] \(formatter.string(from: Date())) [\(name):\(line)]"
        NSLog("%@ %@", prefix, message)

        lock.lock()
        pending.append("\(prefix) [\(deviceTag)] \(message)")
        // 队列过长时丢弃最旧的，防止内存无限增长
        if pending.count > 2000 { pending.removeFirst(pending.count - 2000) }
        lock.unlock()
    }

    /// 导出当前未上报的日志文本（诊断上报用）
    func exportText() -> String {
        lock.lock()
        let text = pending.joined(separator: "\n")
        lock.unlock()
        return text.isEmpty ? "(暂无本地日志)" : text
    }

    private func flush() {
        lock.lock()
        guard !pending.isEmpty, !flushing else {
            lock.unlock()
            return
        }
        let batch = pending
        pending.removeAll()
        flushing = true
        lock.unlock()

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("text/plain; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = batch.joined(separator: "\n").data(using: .utf8)
        req.timeoutInterval = 5

        session.dataTask(with: req) { [weak self] _, _, error in
            guard let self else { return }
            self.lock.lock()
            self.flushing = false
            if error != nil {
                // 上报失败（PC 没开 / 不在同一网络）就把这批放回去，下次再试
                self.pending.insert(contentsOf: batch, at: 0)
                if self.pending.count > 2000 { self.pending.removeFirst(self.pending.count - 2000) }
            }
            self.lock.unlock()
        }.resume()
    }
}

/// 全局简写：RLog("xxx")
func RLog(_ message: String, file: String = #file, line: Int = #line) {
    RemoteLog.shared.log(message, file: file, line: line)
}
