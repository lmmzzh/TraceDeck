import XCTest
@testable import TraceDeck

final class TraceDeckTests:XCTestCase {
    private func snapshot(_ store:LogStore,_ type:TDChannel) async -> [LogEntry] {
        await withCheckedContinuation { next in store.snapshot(type) { next.resume(returning:$0) } }
    }
    func testDisabled() async {
        let store = TraceDeck.store
        store.enableWS(false)
        store.clear(.webSocket)
        var calls = 0
        func build() -> String { calls += 1; return "unsafe" }
        TraceDeck.recordWebSocket("unused",direction:.up,category:.control,detail:build())
        let ws = await snapshot(store,.webSocket)
        XCTAssertTrue(ws.isEmpty)
        XCTAssertEqual(calls,0)
    }
    func testFilters() {
        var e = LogEntry(channel:.api,name:"/summary",source:"主 API",status:200,seconds:1,problem:"业务失败")
        XCTAssertTrue(e.matches("SUM",1,"主 API"))
        XCTAssertFalse(e.matches("",2,"全部来源"))
        e.seconds = 1.001
        XCTAssertTrue(e.matches("",2,"全部来源"))
    }
    func testRawHTTPAndExport() async throws {
        let store = TraceDeck.store
        store.clear(.api)
        let id = String(repeating:"x",count:80)
        let url = "https://example.test:8080/tasks/123456789/session/9?q=%2B&token=a=b"
        let headers = #"{"Authorization":"Bearer abc=","Cookie":"key=a+b"}"#
        let fields = #"{"user_id":"u","data":[{"键/@":"😃","email":"a@b.c","token":"abc"}],"key":null}"#
        let reason = "code=1, message: bad input! 🔍"
        TraceDeck.recordHTTP(method:"POST",url:url,status:400,seconds:1,requestID:id,
                             gateway:true, headers:headers,parameters:fields,response:"non-json <ok> = 5",failure:reason)
        let rows = await snapshot(store,.api)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.name,"/tasks/123456789/session/9")
        XCTAssertEqual(row.url,url)
        XCTAssertEqual(row.problem,reason)
        XCTAssertEqual(row.requestID,id)
        XCTAssertEqual(row.body,"non-json <ok> = 5")
        XCTAssertTrue(row.matches("Bearer abc=",0,"Gateway"))
        let file:URL = try await withCheckedThrowingContinuation { next in
            store.export(.api,selection:rows,single:true) { next.resume(with:$0) }
        }
        defer { try? FileManager.default.removeItem(at:file) }
        let data = try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as? [String:Any]
        XCTAssertEqual(data?["parameters"] as? String,fields)
        XCTAssertEqual(data?["headers"] as? String,headers)
        XCTAssertEqual(data?["url"] as? String,url)
    }
    func testOriginalEventAndSocketValues() async throws {
        let store = TraceDeck.store
        store.clear(.analytics)
        let properties = #"{"event_id":"e-1","install_id":"i-2","login_state":"guest","release_version":"1.0.4","paywall_variant":"A","user_id":"u-3","entrance":"home"}"#
        let payload = #"{"event_name":"paywall_impression","properties":\#(properties),"distinct_id":"d-4"}"#
        TraceDeck.recordEvent("paywall_impression",stage:.succeeded,parameters:properties,
                              requestID:"id/123=4",message:"attempt #1",payload:payload)
        let events = await snapshot(store,.analytics)
        let event = try XCTUnwrap(events.first)
        XCTAssertEqual(event.requestID,"id/123=4")
        XCTAssertEqual(event.parameters,properties)
        XCTAssertEqual(event.payload,payload)
        XCTAssertTrue(event.matches("d-4",0,"全部来源"))
        store.enableWS(true)
        defer { store.enableWS(false); store.clear(.webSocket) }
        let text = #"{"session_id":"s-5","ticket":"a=b+c","text":"原始内容 🎧"}"#
        TraceDeck.recordWebSocket("unknown:chat/1",direction:.down,category:.event,detail:text)
        let sockets = await snapshot(store,.webSocket)
        XCTAssertEqual(sockets.first?.body,text)
        XCTAssertEqual(sockets.first?.name,"unknown:chat/1")
    }
    func testRetryAndExport() async throws {
        let store = LogStore(root:FileManager.default.temporaryDirectory)
        for n in ["A","B"] {
            store.append(LogEntry(channel:.api,name:"/test",source:"主 API",requestID:"same",retry:n=="B",body:String(repeating:n,count:9000)))
        }
        let rows = await snapshot(store,.api)
        XCTAssertEqual(rows.count,2)
        XCTAssertNotEqual(rows.first?.id,rows.last?.id)
        XCTAssertTrue(rows.allSatisfy(\.previewOnly))
        let url:URL = try await withCheckedThrowingContinuation { next in
            store.export(.api,selection:rows,single:false) { next.resume(with:$0) }
        }
        defer { try? FileManager.default.removeItem(at:url) }
        let lines = try String(contentsOf:url,encoding:.utf8).split(separator:"\n")
        XCTAssertEqual(lines.count,3)
        XCTAssertTrue(lines[1].contains(String(repeating:"A",count:9000)))
        XCTAssertTrue(lines[2].contains(String(repeating:"B",count:9000)))
    }
    func testChannels() async {
        let store = LogStore(root:FileManager.default.temporaryDirectory)
        store.enableWS(true)
        for i in 0...201 { store.append(LogEntry(channel:.api,name:String(i),source:"主 API")) }
        store.append(LogEntry(channel:.webSocket,name:"ready",source:"下行",category:.event))
        let api = await snapshot(store,.api)
        XCTAssertEqual(api.count,200)
        store.clear(.api)
        let after = await snapshot(store,.api)
        let ws = await snapshot(store,.webSocket)
        XCTAssertTrue(after.isEmpty)
        XCTAssertTrue(ws.first?.matches("ready",2,"全部来源") == true)
    }
    func testFullDetailAfterPreview() async throws {
        let store = TraceDeck.store
        store.clear(.api)
        let text = String(repeating:"长",count:90000) + "id=987654321"
        TraceDeck.recordHTTP(method:"GET",url:"/tasks/123456789",status:200,seconds:0,requestID:"a",response:text)
        let rows = await snapshot(store,.api)
        let row = try XCTUnwrap(rows.first)
        XCTAssertTrue(row.previewOnly)
        let detail = await withCheckedContinuation { next in
            store.loadDetail(row) { next.resume(returning:$0) }
        }
        XCTAssertEqual(detail.body,text)
        XCTAssertFalse(detail.truncated)
        store.clear(.api)
        let expired = await withCheckedContinuation { next in
            store.loadDetail(row) { next.resume(returning:$0) }
        }
        XCTAssertTrue(expired.truncated)
    }

    func testEventAttributionAndSeparation() async {
        let store = TraceDeck.store
        store.clear(.analytics)
        TraceDeck.recordEvent("A",stage:.started,requestID:"a")
        TraceDeck.recordEvent("B",stage:.started,requestID:"b")
        TraceDeck.recordEvent("B",stage:.failed,requestID:"b")
        TraceDeck.recordEvent("A",stage:.succeeded,requestID:"a")
        TraceDeck.recordEvent("unlinked",userProperty:true,stage:.skipped)
        let records = await snapshot(store,.analytics)
        XCTAssertEqual(records.filter(\.failed).map(\.requestID),["b"])
        XCTAssertEqual(records.first?.requestID,"")
        XCTAssertEqual(records.filter { $0.matches("",2,"全部来源") }.count,1)
        XCTAssertEqual(records.filter { $0.requestID == "a" }.map(\.name),["A","A"])
    }
}
