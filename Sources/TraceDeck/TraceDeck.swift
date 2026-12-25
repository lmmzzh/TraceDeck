import Foundation

/// Debug only. Records the supplied strings verbatim, including IDs and credentials.
public enum TraceDeck {
    public static let version = "0.1.0"
    static let store = LogStore()

    public static func recordHTTP(method: String, url: String, status: Int?, seconds: Double,
                                  requestID: String, gateway: Bool = false, retry: Bool = false,
                                  headers: String = "", parameters: String = "", response: String = "",
                                  failure: String? = nil, time: Date = Date()) {
        let path = URLComponents(string:url)?.percentEncodedPath ?? ""
        let entry = LogEntry(time:time, channel:.api, name:path.isEmpty ? url : path,
            source:gateway ? "Gateway" : "主 API", requestID:requestID, method:method, url:url,
            status:status, seconds:seconds.isFinite ? max(0,seconds) : 0, retry:retry,
            headers:headers, parameters:parameters, body:response,
            problem:failure ?? (status == nil ? "未收到响应" : ""))
        store.append(entry)
    }

    public static func recordEvent(_ name: String, userProperty: Bool = false, stage: TDStage,
                                   parameters: String = "", requestID: String = "", retry: Bool = false,
                                   message: String = "", payload: String = "") {
        store.append(LogEntry(channel:.analytics, name:name, source:userProperty ? "用户属性" : "事件",
                              requestID:requestID, retry:retry, parameters:parameters,
                              body:message, payload:payload, stage:stage))
    }

    public static func recordWebSocket(_ name: String, direction: TDDirection, category: TDCategory,
                                      detail: @autoclosure () -> String) {
        guard store.enabled else { return }
        store.append(LogEntry(channel:.webSocket, name:name, source:direction.rawValue,
                              body:detail(), category:category))
    }
}
