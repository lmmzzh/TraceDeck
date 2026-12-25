import UIKit
import TraceDeck

@main final class DemoApp:UIResponder, UIApplicationDelegate {
    var window:UIWindow?
    func application(_ application:UIApplication, configurationForConnecting session:UISceneSession, options:UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name:nil,sessionRole:session.role)
        config.delegateClass = DemoScene.self
        return config
    }
}
final class DemoScene:UIResponder, UIWindowSceneDelegate {
    var window:UIWindow?
    func scene(_ scene:UIScene,willConnectTo session:UISceneSession,options:UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene:scene)
        self.window = window
        let vc = UIViewController()
        window.rootViewController = vc
        vc.view.backgroundColor = .systemGroupedBackground
        window.makeKeyAndVisible()
        let ws = CommandLine.arguments.contains("-ws")
        TraceDeck.registerStatus("Demo") { "已初始化" }
        TraceDeck.start(in:scene,webSocketEnabled:ws)
        let button = UIButton(type:.system)
        button.setTitle(ws ? "生成接口、埋点与通信示例":"生成接口与埋点示例",for:.normal)
        button.addAction(UIAction { _ in Fixtures.load() },for:.touchUpInside)
        button.frame = CGRect(x:20,y:245,width:310,height:60)
        vc.view.addSubview(button)
        Fixtures.load()
    }
}
