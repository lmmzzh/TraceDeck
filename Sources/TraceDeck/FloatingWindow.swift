#if os(iOS)
import UIKit
import SwiftUI

@MainActor private enum Panels {
    static var items = [ObjectIdentifier: FloatingWindow]()
    static var providers = [(String, () -> String)]()
    static var configuration: Bool?
}
extension TraceDeck {
    @MainActor public static func start(in scene:UIWindowScene, webSocketEnabled:Bool = false) {
        let key = ObjectIdentifier(scene)
        guard Panels.items[key] == nil else { return }
        if Panels.configuration == nil {
            Panels.configuration = webSocketEnabled
            store.enableWS(webSocketEnabled)
        }
        let window = FloatingWindow(windowScene:scene)
        Panels.items[key] = window
        window.install()
    }
    @MainActor public static func registerStatus(_ name:String, value:@escaping () -> String) {
        Panels.providers.removeAll { $0.0 == name }
        Panels.providers.append((name,value))
    }
    @MainActor public static func detach(from scene:UIWindowScene) {
        let window = Panels.items.removeValue(forKey:ObjectIdentifier(scene))
        window?.hidePanel()
        window?.isHidden = true
        window?.windowScene = nil
    }
}

@MainActor final class FloatingWindow:UIWindow {
    private let trigger = UIButton(type:.custom)
    private weak var previous:UIWindow?
    private var model: PanelModel?
    private var panel: UIViewController?
    override var canBecomeKey: Bool { model != nil }

    func install() {
        windowLevel = .alert + 1
        backgroundColor = .clear
        rootViewController = UIViewController()
        rootViewController?.view.backgroundColor = .clear
        trigger.frame = CGRect(x:bounds.width-60,y:bounds.midY-24,width:48,height:48)
        trigger.setTitle("SDK",for:.normal)
        trigger.titleLabel?.font = .boldSystemFont(ofSize:13)
        trigger.backgroundColor = UIColor(red:0.23,green:0.30,blue:0.84,alpha:1)
        trigger.layer.cornerRadius = 24
        trigger.layer.shadowOpacity = 0.2
        trigger.accessibilityIdentifier = "td.sdk"
        trigger.addTarget(self,action:#selector(showPanel),for:.touchUpInside)
        trigger.addGestureRecognizer(UIPanGestureRecognizer(target:self,action:#selector(drag(_:))))
        isHidden = false
        rootViewController?.view.addSubview(trigger)
        NotificationCenter.default.addObserver(self,selector:#selector(disconnect),name:UIScene.didDisconnectNotification,object:windowScene)
    }
    @objc private func disconnect() { if let scene = windowScene { TraceDeck.detach(from:scene) } }
    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = bounds.inset(by:safeAreaInsets).insetBy(dx:28,dy:28)
        let target = CGPoint(x:max(rect.minX,min(rect.maxX,trigger.center.x)),y:max(rect.minY,min(rect.maxY,trigger.center.y)))
        if trigger.center != target { trigger.center = target }
    }
    @objc private func drag(_ gesture:UIPanGestureRecognizer) {
        let shift = gesture.translation(in:self)
        trigger.center = CGPoint(x:trigger.center.x+shift.x,y:trigger.center.y+shift.y)
        gesture.setTranslation(.zero,in:self)
        setNeedsLayout()
    }
    // Reject touches outside the floating control before UIKit chooses a target.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if model != nil { return super.point(inside: point, with: event) }
        guard !trigger.isHidden, trigger.window === self else { return false }
        return trigger.point(inside: convert(point, to: trigger), with: event)
    }
    @objc private func showPanel() {
        guard let root = rootViewController, model == nil else { return }
        previous = windowScene?.windows.first(where:{ $0.isKeyWindow && $0 !== self })
        let state = PanelModel()
        state.window = self
        state.status = Panels.providers.map { ($0.0,$0.1()) }
        model = state
        trigger.isHidden = true
        let host = UIHostingController(rootView:PanelView(model:state))
        host.view.backgroundColor = .clear
        root.addChild(host)
        host.view.frame = root.view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        root.view.addSubview(host.view)
        host.didMove(toParent: root)
        panel = host
        makeKey()
        state.refresh()
    }
    func hidePanel() {
        guard model != nil else { return }
        endEditing(true)
        let shouldRestore = isKeyWindow
        panel?.willMove(toParent: nil)
        panel?.view.removeFromSuperview()
        panel?.removeFromParent()
        panel = nil
        model = nil
        trigger.isHidden = false
        if shouldRestore, let prior = previous, !prior.isHidden, prior.windowScene === windowScene { prior.makeKey() }
        previous = nil
    }
}

@MainActor final class PanelModel:ObservableObject {
    weak var window:FloatingWindow?
    var status = [(String,String)]()
    @Published var channel:TDChannel?
    @Published var rows:[LogEntry] = []
    @Published var failures = 0
    @Published var query = ""
    @Published var filter = 0
    @Published var origin = "全部来源"
    @Published var detail:LogEntry?
    @Published var notice = ""
    @Published var exporting = false
    private var noticeID = 0
    var matches:[LogEntry] {
        let text = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return rows.filter { $0.matches(text,filter,origin) }
    }
    func open(_ type:TDChannel?) {
        query = ""
        filter = 0
        origin = "全部来源"
        rows = []
        channel = type
        refresh()
    }
    func refresh() {
        let target = channel
        TraceDeck.store.snapshot(target ?? .api) { [weak self] values in
            guard let self, self.channel == target else { return }
            if target == nil { self.failures = values.filter(\.failed).count }
            else { self.rows = values }
        }
    }
    func flash(_ text:String) {
        noticeID += 1
        let n = noticeID
        notice = text
        DispatchQueue.main.asyncAfter(deadline:.now()+1.7) { [weak self] in
            if self?.noticeID == n { self?.notice = "" }
        }
    }
    func copy(_ text:String) {
        UIPasteboard.general.setItems([["public.utf8-plain-text":text]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(120)])
        flash("已复制")
    }
    func share(_ type:TDChannel, items:[LogEntry], single:Bool = false) {
        guard !exporting else { return }
        exporting = true
        TraceDeck.store.export(type,selection:items,single:single) { [weak self] result in
            self?.exporting = false
            switch result {
            case .failure: self?.flash("导出失败，请检查可用空间")
            case .success(let url):
                guard let vc = self?.window?.rootViewController, vc.presentedViewController == nil else {
                    try? FileManager.default.removeItem(at:url)
                    self?.flash("请稍后重试")
                    return
                }
                let share = UIActivityViewController(activityItems:[url],applicationActivities:nil)
                share.popoverPresentationController?.sourceView = vc.view
                share.popoverPresentationController?.sourceRect = CGRect(x:vc.view.bounds.midX,y:vc.view.bounds.maxY-75,width:1,height:1)
                share.completionWithItemsHandler = { _,_,_,_ in try? FileManager.default.removeItem(at:url) }
                vc.present(share,animated:true)
            }
        }
    }
}
#endif
