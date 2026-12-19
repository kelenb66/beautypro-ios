//
//  LogStore.swift
//  可乐美化包 Pro — 日志页数据源
//
//  by可乐
//

import Foundation

enum LogLevel: String {
    case info = "INFO"
    case ok = "OK"
    case warn = "WARN"
    case err = "ERR"

    var tag: String { rawValue }
}

struct LogLine: Identifiable {
    let id = UUID()
    let time: Date
    let level: LogLevel
    let text: String

    var stamp: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: time)
    }
}

final class LogStore: ObservableObject {
    @Published private(set) var lines: [LogLine] = []

    private let capacity = 600
    private let fileURL: URL
    private let queue = DispatchQueue(label: "com.cola.beautypro.log")

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        fileURL = docs.appendingPathComponent("beautypro.log")
    }

    func log(_ level: LogLevel, _ text: String) {
        let line = LogLine(time: Date(), level: level, text: text)
        DispatchQueue.main.async {
            self.lines.append(line)
            if self.lines.count > self.capacity {
                self.lines.removeFirst(self.lines.count - self.capacity)
            }
        }
        let stamp = LogLine(time: line.time, level: level, text: text).stamp
        let raw = "[\(stamp)] [\(level.tag)] \(text)\n"
        queue.async {
            guard let data = raw.data(using: .utf8) else { return }
            if let fh = try? FileHandle(forWritingTo: self.fileURL) {
                fh.seekToEndOfFile()
                fh.write(data)
                try? fh.close()
            } else {
                try? data.write(to: self.fileURL, options: .atomic)
            }
        }
    }

    func info(_ t: String) { log(.info, t) }
    func ok(_ t: String) { log(.ok, t) }
    func warn(_ t: String) { log(.warn, t) }
    func err(_ t: String) { log(.err, t) }

    func clear() {
        lines.removeAll()
        queue.async { try? FileManager.default.removeItem(at: self.fileURL) }
    }

    func exportText() -> String {
        lines.map { "[\($0.stamp)] [\($0.level.tag)] \($0.text)" }.joined(separator: "\n")
    }

    var logFileURL: URL { fileURL }
}
