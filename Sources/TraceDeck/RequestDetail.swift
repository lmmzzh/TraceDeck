#if os(iOS)
import SwiftUI

struct RequestDetail: View {
    @ObservedObject var model:PanelModel
    let row:LogEntry
    @State private var expanded:Set<String> = ["响应内容"]
    var body: some View {
        VStack(spacing:0) {
            TopBar(model:model,title:"请求详情") { model.detail = nil; model.refresh() }
            ScrollView {
                VStack(spacing:14) {
                    overview
                    VStack(spacing:0) {
                        HStack {
                            Text("请求 ID").foregroundColor(.tdGrey)
                            Spacer()
                            Text(row.requestID).font(.system(size:13,design:.monospaced)).textSelection(.enabled)
                            Button { model.copy(row.requestID) } label:{
                                Image(systemName:"doc.on.doc").foregroundColor(.tdBlue).frame(width:44,height:44)
                            }.accessibilityLabel("复制请求 ID").accessibilityIdentifier("td.copyID")
                        }
                        Divider()
                        HStack {
                            Text("请求时间").foregroundColor(.tdGrey)
                            Spacer()
                            Text(row.time.formatted(.dateTime.year().month(.twoDigits).day()) + " " + LogEntry.clock.string(from:row.time))
                        }.frame(minHeight:44)
                    }.font(.system(size:13)).padding(.horizontal,14).panelCard()
                    if row.truncated {
                        Text("正文缓存已失效，仅保留预览。")
                            .foregroundColor(.tdAmber).font(.footnote)
                    }
                    VStack(spacing:0) {
                        field("响应内容",row.body)
                        Divider()
                        field("请求参数",row.parameters)
                        Divider()
                        field("请求头",row.headers)
                        Divider()
                        field("请求地址",row.url)
                    }.panelCard()
                }.padding(.horizontal,16).padding(.bottom,18)
            }
            Divider()
            Footer(detail:true,enabled:!model.exporting,title:"导出 JSON",left:{
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
                if let data = try? encoder.encode(row) { model.copy(String(decoding:data,as:UTF8.self)) }
            },right:{ model.share(.api,items:[row],single:true) })
        }.background(Color.tdBG.ignoresSafeArea())
    }
    private var overview: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(row.method).tdTag(.tdBlue)
                Text(row.name).font(.system(size:16,weight:.semibold,design:.monospaced))
                if row.retry { Text("RETRY").tdTag(.tdAmber) }
            }
            if row.failed {
                VStack(alignment:.leading,spacing:5) {
                    Label(row.status.map { (200..<300).contains($0) } == true ? "业务或解析失败":"请求失败",systemImage:"exclamationmark.circle").font(.system(size:14,weight:.bold))
                    Text(row.problem)
                }.font(.system(size:14)).foregroundColor(.tdRed).padding(12).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Color.tdRed.opacity(0.07),in:RoundedRectangle(cornerRadius:12))
            }
            HStack {
                metric("HTTP 状态",row.status.map(String.init) ?? "—")
                Divider()
                metric("请求耗时",row.duration)
                Divider()
                metric("来源",row.source)
            }
        }.padding(16).panelCard()
    }
    private func metric(_ key:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(key).font(.caption).foregroundColor(.tdGrey)
            Text(value).font(.system(size:16,weight:.semibold))
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func field(_ key:String,_ value:String) -> some View {
        let show = expanded.contains(key)
        return VStack(spacing:0) {
            Button {
                if show { expanded.remove(key) } else { expanded.insert(key) }
            } label:{
                HStack {
                    Text(key).font(.system(size:15,weight:.semibold))
                    Spacer()
                    if value.first == "{" || value.first == "[" { Text("JSON").font(.caption).foregroundColor(.tdGrey) }
                    Image(systemName:show ? "chevron.down":"chevron.right").font(.caption)
                }.padding(.horizontal,15).frame(minHeight:48).contentShape(Rectangle())
            }.accessibilityIdentifier("td.field."+key)
            if show {
                Divider()
                Group {
                    if value.utf8.count > 16384 {
                        Text(verbatim:value)
                    } else {
                        Text(Self.colored(value.isEmpty ? "—":value))
                    }
                }.font(.system(size:13,design:.monospaced)).lineSpacing(5)
                    .textSelection(.enabled).padding(15).frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
    private static func colored(_ text:String) -> AttributedString {
        var output = AttributedString()
        for (n,line) in text.split(separator:"\n",omittingEmptySubsequences:false).enumerated() {
            if n > 0 { output += AttributedString("\n") }
            if let colon = line.firstIndex(of:":"), line.first(where:{ !$0.isWhitespace }) == "\"" {
                var key = AttributedString(String(line[...colon]))
                key.foregroundColor = Color.tdBlue
                output += key
                let value = String(line.dropFirst(line.distance(from:line.startIndex,to:colon)+1))
                var tail = AttributedString(value)
                tail.foregroundColor = value.contains("\"") ? Color.tdGreen:Color.tdAmber
                output += tail
            } else { output += AttributedString(String(line)) }
        }
        return output
    }
}
#endif
