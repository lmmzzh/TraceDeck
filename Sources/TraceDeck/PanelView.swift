#if os(iOS)
import SwiftUI

extension Color {
    static let tdBlue = Color(red:0.24,green:0.32,blue:0.86)
    static let tdInk = Color(red:0.08,green:0.12,blue:0.21)
    static let tdGrey = Color(red:0.36,green:0.41,blue:0.50)
    static let tdBG = Color(red:0.953,green:0.962,blue:0.985)
    static let tdRed = Color(red:0.74,green:0.14,blue:0.23)
    static let tdGreen = Color(red:0.03,green:0.44,blue:0.34)
    static let tdAmber = Color(red:0.60,green:0.31,blue:0.04)
}
extension View {
    func panelCard() -> some View { background(Color.white).clipShape(RoundedRectangle(cornerRadius:18,style:.continuous)) }
    func tdTag(_ tint:Color) -> some View {
        font(.system(size:12,weight:.semibold)).foregroundColor(tint)
            .padding(.horizontal,6).padding(.vertical,4).background(tint.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
    }
}
struct PanelView:View {
    @ObservedObject var model:PanelModel
    var body:some View {
        ZStack {
            if let channel = model.channel {
                if let item = model.detail {
                    RequestDetail(model:model,row:item)
                } else {
                    LogList(model:model,type:channel).id(channel)
                }
            } else { dashboard }
            if !model.notice.isEmpty {
                VStack { Spacer(); Text(model.notice).foregroundColor(.white).padding(14).background(Color.tdInk,in:Capsule()).padding(.bottom,86) }
            }
        }
        .buttonStyle(.plain).foregroundColor(.tdInk).accentColor(.tdBlue)
        .environment(\.colorScheme,.light)
        .onReceive(NotificationCenter.default.publisher(for:LogStore.changed)) { _ in model.refresh() }
    }
    private var dashboard:some View {
        GeometryReader { proxy in
            ZStack(alignment:.bottom) {
                Color.black.opacity(0.28).ignoresSafeArea().onTapGesture { model.window?.hidePanel() }
                ScrollView(showsIndicators:false) {
                    VStack(spacing:0) {
                        Capsule().fill(Color.tdGrey.opacity(0.3)).frame(width:38,height:5).padding(.top,10).padding(.bottom,15)
                        HStack(spacing:12) {
                            Image(systemName:"line.3.horizontal.decrease").font(.system(size:22,weight:.bold))
                                .foregroundColor(.white).frame(width:40,height:40).background(Color.tdBlue,in:RoundedRectangle(cornerRadius:12))
                            VStack(alignment:.leading,spacing:3) {
                                Text("TraceDeck").font(.system(size:25,weight:.bold)).accessibilityIdentifier("td.home")
                                Text(version).font(.caption).foregroundColor(.tdGrey)
                            }
                            Spacer()
                            CloseButton(model:model)
                        }
                        section("调试日志")
                        VStack(spacing:0) {
                            tile(.analytics,"waveform.path.ecg","事件上报与用户属性")
                            if TraceDeck.store.enabled {
                                Divider()
                                tile(.webSocket,"arrow.left.arrow.right","实时消息与连接状态")
                            }
                            Divider()
                            tile(.api,"chevron.left.forwardslash.chevron.right","请求参数、响应与耗时")
                        }.panelCard()
                        if !model.status.isEmpty {
                            section("第三方 SDK 状态")
                            VStack(spacing:0) {
                                ForEach(model.status.indices,id:\.self) { i in
                                    let pair = model.status[i]
                                    if i > 0 { Divider() }
                                    HStack {
                                        Text(pair.0).font(.system(size:15,weight:.medium))
                                        Spacer()
                                        if pair.1 == "已初始化" { Circle().fill(Color.tdGreen).frame(width:7,height:7) }
                                        Text(pair.1).font(.system(size:13)).foregroundColor(pair.1 == "已初始化" ? .tdGreen:.tdGrey)
                                    }.padding(.horizontal,16).frame(minHeight:44)
                                }
                            }.panelCard()
                        }
                    }.padding(.horizontal,20).padding(.bottom,10)
                }
                .frame(height:min(proxy.size.height,CGFloat(144 + (TraceDeck.store.enabled ? 222:148) + (model.status.isEmpty ? 0:44*model.status.count+50))))
                .background(Color.tdBG).cornerRadius(28)
                .background(alignment:.bottom) {
                    // 底色覆盖下方圆角并延伸到屏幕边缘，内容仍停在手势区上方。
                    let inset = proxy.safeAreaInsets.bottom
                    Color.tdBG.frame(height:28 + inset).offset(y:inset)
                }
            }
        }
    }
    private var version:String {
        let b = Bundle.main.infoDictionary ?? [:]
        return "\(b["CFBundleName"] as? String ?? "App") · \(b["CFBundleShortVersionString"] as? String ?? "–") (\(b["CFBundleVersion"] as? String ?? "–")) · Debug"
    }
    private func section(_ name:String) -> some View {
        Text(name).font(.system(size:13,weight:.medium)).foregroundColor(.tdGrey)
            .frame(maxWidth:.infinity,alignment:.leading).padding(.top,22).padding(.bottom,9)
    }
    private func tile(_ type:TDChannel,_ image:String,_ hint:String) -> some View {
        let color:Color = type == .webSocket ? .tdGreen:.tdBlue
        return Button { model.open(type) } label:{
            HStack(spacing:12) {
                Image(systemName:image).font(.system(size:18,weight:.semibold)).foregroundColor(color)
                    .frame(width:39,height:39).background(color.opacity(0.10),in:RoundedRectangle(cornerRadius:12))
                VStack(alignment:.leading,spacing:5) {
                    Text(type.title).font(.system(size:16,weight:.semibold))
                    Text(hint).font(.system(size:13)).foregroundColor(.tdGrey)
                }
                Spacer()
                if type == .api && model.failures > 0 {
                    Text(model.failures > 99 ? "99+":String(model.failures)).font(.caption.bold())
                        .foregroundColor(.white).padding(.horizontal,6).frame(minWidth:23,minHeight:23).background(Color.tdRed,in:Capsule())
                }
                Image(systemName:"chevron.right").font(.caption).foregroundColor(.tdGrey)
            }.padding(.horizontal,16).frame(minHeight:73).contentShape(Rectangle())
        }.accessibilityIdentifier("td.open."+type.rawValue)
    }
}
struct CloseButton:View {
    let model:PanelModel
    var body:some View {
        Button { model.window?.hidePanel() } label:{
            Image(systemName:"xmark").font(.system(size:13,weight:.semibold)).foregroundColor(.tdGrey)
                .frame(width:30,height:30).background(Color.black.opacity(0.055),in:Circle()).frame(width:44,height:44).contentShape(Rectangle())
        }.accessibilityLabel("关闭").accessibilityIdentifier("td.close")
    }
}
struct TopBar:View {
    let model:PanelModel
    let title:String
    let back:()->Void
    var body:some View {
        HStack {
            Button(action:back) { Image(systemName:"chevron.left").font(.system(size:17,weight:.semibold)).frame(width:44,height:44).contentShape(Rectangle()) }
                .accessibilityLabel("返回").accessibilityIdentifier("td.back")
            Spacer()
            Text(title).font(.system(size:18,weight:.semibold)).accessibilityIdentifier("td.title")
            Spacer()
            CloseButton(model:model)
        }.padding(.horizontal,12).frame(height:54)
    }
}
struct Footer:View {
    let detail:Bool
    let enabled:Bool
    let title:String
    let left:()->Void
    let right:()->Void
    var body:some View {
        HStack(spacing:12) {
            Button(action:left) {
                Label(detail ? "复制全部":"清空",systemImage:detail ? "doc.on.doc":"trash")
                    .padding(.horizontal,17).frame(height:48).background(Color.tdBG,in:RoundedRectangle(cornerRadius:14))
            }.accessibilityIdentifier(detail ? "td.copy":"td.clear")
            Button(action:right) {
                Label(title,systemImage:"square.and.arrow.up").foregroundColor(.white).frame(maxWidth:.infinity,minHeight:48)
                    .background(Color.tdBlue,in:RoundedRectangle(cornerRadius:14))
            }.accessibilityIdentifier("td.export")
        }.font(.system(size:16,weight:.medium)).padding(.horizontal,18).padding(.top,10).padding(.bottom,4)
            .background(Color.white).disabled(!enabled).opacity(enabled ? 1:0.55)
    }
}
#endif
