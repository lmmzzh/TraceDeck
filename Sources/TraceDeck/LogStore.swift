import Foundation

final class LogStore: @unchecked Sendable {
    let session = UUID().uuidString
    let since = Date()
    private let queue = DispatchQueue(label:"TraceDeck.storage",qos:.utility)
    private let lock = NSLock()
    private var ws = false
    private var channels = [TDChannel:[LogEntry]]()
    private var pending = false
    private var sequence = 0
    private var files = [(UUID,Int)]()
    private let directory: URL
    private let fm = FileManager.default
    private let slots = DispatchSemaphore(value:256)
    static let changed = Notification.Name("TraceDeck.LocalChange")
    init(root: URL? = nil) {
        let base = root ?? FileManager.default.temporaryDirectory.appendingPathComponent("TraceDeck-local",isDirectory:true)
        directory = base.appendingPathComponent(session,isDirectory:true)
        queue.async { [self] in
            if root == nil { try? fm.removeItem(at:base) }
            try? fm.createDirectory(at:directory,withIntermediateDirectories:true)
        }
    }

    var enabled: Bool { lock.lock(); defer { lock.unlock() }; return ws }
    func enableWS(_ value: Bool) {
        lock.lock()
        ws = value
        lock.unlock()
    }
    private var lost = [TDChannel:Int]()
    func dropped(_ type: TDChannel) -> Int { lock.lock(); defer { lock.unlock() }; return lost[type,default:0] }
    func append(_ input: LogEntry) {
        guard input.channel != .webSocket || enabled else { return }
        guard slots.wait(timeout:.now()) == .success else {
            lock.lock()
            lost[input.channel,default:0] += 1
            lock.unlock()
            return
        }
        queue.async { [self] in
            defer { slots.signal() }
            var row = input
            sequence += 1
            row.sequence = sequence
            if row.body.count > 8192 {
                let data = Data(row.body.utf8)
                do {
#if os(iOS)
                    try data.write(to:file(row.id),options:[.atomic,.completeFileProtection])
#else
                    try data.write(to:file(row.id),options:.atomic)
#endif
                    files.append((row.id,data.count))
                    while files.reduce(0, { $0 + $1.1 }) > 50*1024*1024 { remove(files[0].0) }
                    row.previewOnly = true
                } catch { row.truncated = true }
                row.body = String(row.body.prefix(8192))
            }
            channels[row.channel,default:[]].append(row)
            if channels[row.channel,default:[]].count > row.channel.limit {
                let first = channels[row.channel]!.removeFirst()
                if first.previewOnly { remove(first.id) }
            }
            notify()
        }
    }
    private func file(_ id:UUID) -> URL { directory.appendingPathComponent(id.uuidString) }
    private func remove(_ id:UUID) {
        files.removeAll { $0.0 == id }
        try? fm.removeItem(at:file(id))
    }
    private func notify() {
        guard !pending else { return }
        pending = true
        queue.asyncAfter(deadline:.now()+0.16) { [self] in
            pending = false
            DispatchQueue.main.async { NotificationCenter.default.post(name:Self.changed,object:self) }
        }
    }
    func snapshot(_ type: TDChannel, completion: @escaping ([LogEntry]) -> Void) {
        queue.async { [self] in
            let list = Array((channels[type] ?? []).reversed())
            DispatchQueue.main.async { completion(list) }
        }
    }
    func clear(_ type:TDChannel) {
        queue.async { [self] in
            for row in channels.removeValue(forKey:type) ?? [] where row.previewOnly { remove(row.id) }
            lock.lock()
            lost[type] = nil
            lock.unlock()
            notify()
        }
    }
    // 列表只保留预览。详情、复制和导出从同一份缓存读取正文。
    private func restored(_ entry: LogEntry) -> LogEntry {
        guard entry.previewOnly else { return entry }
        var row = entry
        if let body = try? String(contentsOf:file(row.id),encoding:.utf8) {
            row.body = body
        } else {
            row.truncated = true
        }
        row.previewOnly = false
        return row
    }

    func loadDetail(_ entry: LogEntry, completion: @escaping (LogEntry) -> Void) {
        guard entry.previewOnly else { completion(entry); return }
        queue.async { [self] in
            let row = restored(entry)
            DispatchQueue.main.async { completion(row) }
        }
    }

    func export(_ type:TDChannel, selection:[LogEntry], single:Bool, completion:@escaping(Result<URL,Error>)->Void) {
        queue.async { [self] in
            let target = directory.appendingPathComponent("\(type.rawValue)-\(UUID().uuidString)." + (single ? "json":"jsonl"))
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
                guard !selection.isEmpty, selection.allSatisfy({ $0.channel == type }),
                      !single || selection.count == 1 else { throw CocoaError(.fileReadUnknown) }
#if os(iOS)
                try Data().write(to:target,options:.completeFileProtection)
#else
                try Data().write(to:target)
#endif
                let handle = try FileHandle(forWritingTo:target)
                defer { try? handle.close() }
                if !single {
                    let info = Bundle.main.infoDictionary ?? [:]
                    let meta:[String:Any] = ["type":"meta","session_id":session,"channel":type.rawValue,
                        "version":info["CFBundleShortVersionString"] as? String ?? "",
                        "build":info["CFBundleVersion"] as? String ?? "", "environment":"DEBUG",
                        "session_started_at":ISO8601DateFormatter().string(from:since),
                        "exported_at":ISO8601DateFormatter().string(from:Date()),"entry_count":selection.count,
                        "dropped":dropped(type)]
                    try handle.write(contentsOf:JSONSerialization.data(withJSONObject:meta))
                    try handle.write(contentsOf:Data([10]))
                }
                for entry in selection.reversed() {
                    try autoreleasepool {
                        let row = restored(entry)
                        try handle.write(contentsOf:encoder.encode(row))
                        try handle.write(contentsOf:Data([10]))
                    }
                }
                try handle.synchronize()
                DispatchQueue.main.async { completion(.success(target)) }
            } catch {
                try? fm.removeItem(at:target)
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}
