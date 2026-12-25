import Foundation

public enum TDChannel: String, CaseIterable, Codable {
    case api, analytics, webSocket
    var limit: Int {
        switch self { case .api: return 200; case .analytics: return 800; case .webSocket: return 300 }
    }
    var title: String {
        switch self { case .api: return "API 日志"; case .analytics: return "埋点日志"; case .webSocket: return "WebSocket 日志" }
    }
}

public enum TDStage: String, Codable {
    case started = "开始上报", succeeded = "上报成功", failed = "上报失败", skipped = "已跳过", unknown = "未关联"
}
public enum TDCategory: String, Codable {
    case control = "控制指令", event = "服务端事件", error = "错误", audio = "音频汇总", connection = "连接"
}
public enum TDDirection: String, Codable { case up = "上行", down = "下行", system = "系统" }

struct LogEntry: Identifiable, Encodable {
    let id = UUID()
    var time = Date()
    let channel: TDChannel
    var name: String
    var source: String
    var requestID = ""
    var method = ""
    var url = ""
    var status: Int?
    var seconds: Double = 0
    var retry = false
    var headers = ""
    var parameters = ""
    var body = ""
    var payload = ""
    var problem = ""
    var stage: TDStage?
    var category: TDCategory?
    var truncated = false
    var previewOnly = false
    var sequence = 0
    var failed: Bool { !problem.isEmpty || (status ?? 0) >= 400 || stage == .failed || category == .error }
    var slow: Bool { seconds > 1 }
    var summary: String {
        switch channel {
        case .api: return "\(method) \(name) · \(status.map(String.init) ?? "—")"
        case .analytics: return "\(source) · \(name) · \(stage?.rawValue ?? "")"
        case .webSocket: return "\(source) · \(category?.rawValue ?? "") · \(name)"
        }
    }
    func matches(_ query: String, _ filter: Int, _ origin: String) -> Bool {
        if channel == .api && origin != "全部来源" && source != origin { return false }
        if filter != 0 {
            switch channel {
            case .api: if filter == 1 ? !failed : !slow { return false }
            case .analytics:
                if filter == 3 ? !failed : source != (filter == 1 ? "事件" : "用户属性") { return false }
            case .webSocket:
                if category != [TDCategory.control, .event, .error][filter-1] { return false }
            }
        }
        return query.isEmpty || [summary, url, requestID, headers, parameters, payload, body, problem].contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
