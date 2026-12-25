#if os(iOS)
import SwiftUI

struct LogList:View {
    @ObservedObject var model:PanelModel
    let type:TDChannel
    @State private var selection:LogEntry?
    @State private var loading:UUID?
    @State private var clearing = false
    @State private var snapshot = [LogEntry]()
    @State private var confirming = false
    var filters:[String] {
        switch type {
        case .api: return ["全部","失败","慢请求"]
        case .analytics: return ["全部","事件","用户属性","失败"]
        case .webSocket: return ["全部","控制指令","服务端事件","错误"]
        }
    }
    var placeholder:String {
        switch type {
        case .api: return "搜索路径、请求 ID 或响应内容"
        case .analytics: return "搜索事件名或日志内容"
        case .webSocket: return "搜索事件类型或明细"
        }
    }
    var body:some View {
        let values = model.matches
        return VStack(spacing:0) {
            TopBar(model:model,title:type.title) { model.open(nil) }
            HStack {
                Image(systemName:"magnifyingglass").foregroundColor(.tdGrey)
                TextField(placeholder,text:$model.query).textInputAutocapitalization(.never).disableAutocorrection(true).accessibilityIdentifier("td.search")
                if !model.query.isEmpty {
                    Button { model.query = "" } label:{ Image(systemName:"xmark.circle.fill").foregroundColor(.tdGrey).frame(width:36,height:44) }.accessibilityLabel("清除搜索")
                }
            }.font(.system(size:15)).padding(.horizontal,12).frame(height:44).background(Color.tdBG,in:RoundedRectangle(cornerRadius:13))
                .padding(.horizontal,18).padding(.bottom,10)
            HStack(spacing:2) {
                ForEach(filters.indices,id:\.self) { i in
                    let on = model.filter == i
                    Button { model.filter = i } label:{
                        HStack(spacing:4) {
                            Text(filters[i])
                            if type == .api { Text(String(model.rows.filter { $0.matches("",i,"全部来源") }.count)).font(.caption) }
                        }.font(.system(size:14,weight:.medium)).foregroundColor(on ? .tdBlue:.tdGrey)
                            .frame(maxWidth:.infinity,minHeight:40).background(on ? Color.white:Color.clear,in:RoundedRectangle(cornerRadius:10))
                            .contentShape(Rectangle())
                    }.accessibilityIdentifier("td.filter.\(i)").accessibilityAddTraits(on ? .isSelected:[])
                }
            }.padding(3).background(Color.tdBG,in:RoundedRectangle(cornerRadius:13)).padding(.horizontal,18)
            info(values.count)
            Divider()
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(values) { row in
                        Button {
                            loading = row.id
                            TraceDeck.store.loadDetail(row) { detail in
                                guard loading == row.id, model.channel == type else { return }
                                loading = nil
                                if type == .api { model.detail = detail } else { selection = detail }
                            }
                        } label:{ EntryRow(row:row) }
                        .accessibilityIdentifier("td.row.\(row.sequence)")
                        Divider()
                    }
                }
            }.overlay {
                if values.isEmpty {
                    Text(model.rows.isEmpty ? "暂无记录":"没有匹配的日志").foregroundColor(.tdGrey).accessibilityIdentifier("td.empty")
                }
            }
            Divider()
            Footer(detail:false,enabled:!model.rows.isEmpty && !model.exporting,title:"导出"+type.title,
                   left:{ clearing = true },right:{ snapshot = model.rows; confirming = true })
        }.background(Color.white.ignoresSafeArea())
        .alert("清空"+type.title+"？",isPresented:$clearing) {
            Button("取消",role:.cancel) {}
            Button("确认清空",role:.destructive) { TraceDeck.store.clear(type); model.open(type) }
        } message: { Text("只清除本类调试记录，不影响业务数据。") }
        .alert("导出"+type.title,isPresented:$confirming) {
            Button("取消",role:.cancel) { snapshot = [] }
            Button("导出 JSONL") {
                let rows = snapshot
                snapshot = []
                DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { model.share(type,items:rows) }
            }
        } message:{ Text("原值导出，可能含凭证和个人信息。包含本类全部 \(snapshot.count) 条记录，含未命中筛选的记录。") }
        .sheet(item:$selection) { entry in
            NavigationView {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        Text(entry.name).font(.headline)
                        Text(entry.summary)
                        if !entry.requestID.isEmpty { Text(entry.requestID).font(.caption.monospaced()) }
                        if entry.truncated { Text("正文缓存已失效，仅保留预览。").foregroundColor(.tdAmber) }
                        Text(entry.body).textSelection(.enabled)
                        if type == .analytics {
                            Text(entry.parameters).font(.system(size:14,design:.monospaced)).textSelection(.enabled)
                                .accessibilityIdentifier("td.event.parameters")
                            if !entry.payload.isEmpty {
                                DisclosureGroup("完整上报内容") {
                                    Text(entry.payload).font(.system(size:13,design:.monospaced)).textSelection(.enabled)
                                }
                            }
                            Button("复制日志") { model.copy([entry.summary,entry.requestID,entry.body,entry.parameters,entry.payload].filter { !$0.isEmpty }.joined(separator:"\n")); selection = nil }
                            Button("复制参数") { model.copy(entry.parameters); selection = nil }
                        } else { Button("复制明细") { model.copy(entry.body); selection = nil } }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding()
                }.navigationTitle("日志明细").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("关闭") { selection = nil }.accessibilityIdentifier("td.entry.close") }
            }.navigationViewStyle(.stack).buttonStyle(.bordered)
        }
    }
    private func info(_ count:Int) -> some View {
        let dropped = TraceDeck.store.dropped(type)
        return HStack(spacing:6) {
            if type == .api {
                Menu {
                    ForEach(["全部来源","主 API","Gateway"],id:\.self) { item in Button(item) { model.origin = item } }
                } label:{
                    HStack(spacing:4) { Image(systemName:"line.3.horizontal.decrease"); Text(model.origin); Image(systemName:"chevron.down") }
                        .frame(minHeight:44)
                }.accessibilityIdentifier("td.source")
            }
            Text("会话 "+TraceDeck.store.session).lineLimit(2).textSelection(.enabled)
            Spacer(minLength:0)
            Text("\(count) / \(model.rows.count) 条")
            if type == .api { Text("· \(model.rows.filter { $0.source == "Gateway" }.count) 网关") }
            if type == .webSocket { Text("· \(model.rows.filter(\.failed).count) 错误") }
            if dropped > 0 { Text("丢弃 \(dropped)").foregroundColor(.tdRed) }
        }.font(.system(size:12)).minimumScaleFactor(0.8).foregroundColor(.tdGrey).frame(height:48).padding(.horizontal,18)
    }
}

struct EntryRow:View {
    let row:LogEntry
    var time:String { LogEntry.clock.string(from:row.time) }
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            if row.channel != .api {
                HStack {
                    Text(time+"　"+(row.category?.rawValue ?? row.source))
                    if row.retry { Text("RETRY").tdTag(.tdAmber) }
                    Spacer()
                    if let stage = row.stage {
                        Text(stage.rawValue).tdTag(row.failed ? .tdRed:stage == .succeeded ? .tdGreen:.tdGrey)
                    } else {
                        Text((row.source == "上行" ? "↑ ":row.source == "下行" ? "↓ ":"")+row.source)
                            .tdTag(row.failed ? .tdRed:row.source == "下行" ? .tdGreen:.tdBlue)
                    }
                }.font(.system(size:13)).foregroundColor(.tdGrey)
            }
            HStack(spacing:8) {
                if row.channel == .api { Text(row.method).tdTag(row.method == "GET" ? .tdGreen:.tdBlue) }
                Text(row.name).font(.system(size:14,weight:.semibold,design:.monospaced))
                    .lineLimit(2).truncationMode(.middle).frame(maxWidth:.infinity,alignment:.leading)
                if let status = row.status { Text(String(status)).tdTag(status >= 400 ? .tdRed:row.failed ? .tdGrey:.tdGreen) }
                Image(systemName:"chevron.right").font(.caption).foregroundColor(.tdGrey)
            }
            if row.channel == .api {
                if row.failed {
                    Label(row.problem.isEmpty ? "请求失败":row.problem,systemImage:"exclamationmark.circle")
                        .font(.system(size:14,weight:.medium)).foregroundColor(.tdRed).lineLimit(2)
                }
                HStack(spacing:6) {
                    Text(time+" · "+row.source)
                    if row.retry { Text("RETRY").tdTag(.tdAmber) }
                    Spacer()
                    Text(row.duration).fontWeight(.semibold).foregroundColor(row.slow ? .tdAmber:.tdGrey)
                    ZStack(alignment:.leading) {
                        Capsule().fill(Color.tdGrey.opacity(0.15)).frame(width:44)
                        Capsule().fill(row.failed ? Color.tdRed:row.slow ? .tdAmber:.tdBlue).frame(width:max(3,min(44,CGFloat(row.seconds)*22)))
                    }.frame(height:5)
                }.font(.system(size:13)).foregroundColor(.tdGrey)
            } else {
                if !row.parameters.isEmpty {
                    Text(row.parameters.replacingOccurrences(of:"\n",with:" ")).font(.system(size:13,design:.monospaced)).lineLimit(2).foregroundColor(.tdGrey)
                }
                if !row.body.isEmpty {
                    Text(row.body).font(.system(size:13)).foregroundColor(row.failed ? .tdRed:.tdGrey).lineLimit(2)
                }
            }
        }.padding(.horizontal,19).padding(.vertical,14).frame(maxWidth:.infinity,alignment:.leading)
            .background(row.failed ? Color.tdRed.opacity(0.045):Color.white)
            .overlay(alignment:.leading) { if row.failed { Capsule().fill(Color.tdRed).frame(width:3).padding(.vertical,12) } }
            .contentShape(Rectangle())
    }
}

extension LogEntry {
    static let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .autoupdatingCurrent
        f.dateFormat = "HH:mm:ss"
        return f
    }()
    var duration:String { slow ? String(format:"%.2f s",seconds):String(format:"%.0f ms",seconds*1000) }
}
#endif
