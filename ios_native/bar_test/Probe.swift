// Which way of asking does iPadOS follow? One small app, started with a different way each time. Test only.
import SwiftUI
import UIKit

let way = ProcessInfo.processInfo.environment["WAY"] ?? "swiftui_vc"

final class Hold: ObservableObject {
	static let shared = Hold()
	@Published var hidden = false
}

class PlainController: UIViewController {
	override var prefersStatusBarHidden: Bool { return Hold.shared.hidden }
	override func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = .systemTeal
	}
}

struct Wrapped: UIViewControllerRepresentable {
	func makeUIViewController(context: Context) -> PlainController { return PlainController() }
	func updateUIViewController(_ vc: PlainController, context: Context) {}
}

struct Content: View {
	@ObservedObject var hold = Hold.shared
	var body: some View {
		switch way {
		case "swiftui_mod": Wrapped().ignoresSafeArea().statusBarHidden(hold.hidden)
		case "swiftui_overlays": Wrapped().ignoresSafeArea().statusBarHidden(hold.hidden).persistentSystemOverlays(hold.hidden ? .hidden : .automatic)
		default: Wrapped().ignoresSafeArea()
		}
	}
}

func scene() -> UIWindowScene? { return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }

final class Delegate: NSObject, UIApplicationDelegate {
	var extra: UIWindow?
	func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
		var lines: [String] = []
		func step(_ n: Int) {
			if n > 0 {
				let s = scene()
				let w = s?.windows.first
				lines.append("want=\(Hold.shared.hidden) manager=\(s?.statusBarManager?.isStatusBarHidden ?? false) height=\(s?.statusBarManager?.statusBarFrame.height ?? -1) top=\(w?.safeAreaInsets.top ?? -1) window=\(w?.bounds.size ?? .zero) screen=\(s?.screen.bounds.size ?? .zero) root=\(w?.rootViewController.map { String(describing: type(of: $0)).prefix(30) } ?? "-")")
				let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("log.txt")
				try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
			}
			if n == 4 { return }
			Hold.shared.hidden = n % 2 == 0
			if way == "uikit", n == 0, let s = scene() {
				let w = UIWindow(windowScene: s)
				w.rootViewController = PlainController()
				w.makeKeyAndVisible()
				extra = w
			}
			for w in scene()?.windows ?? [] {
				w.rootViewController?.setNeedsStatusBarAppearanceUpdate()
				for c in w.rootViewController?.children ?? [] { c.setNeedsStatusBarAppearanceUpdate() }
			}
			DispatchQueue.main.asyncAfter(deadline: .now() + 4) { step(n + 1) }
		}
		DispatchQueue.main.asyncAfter(deadline: .now() + 2) { step(0) }
		return true
	}
}

@main
struct ProbeApp: App {
	@UIApplicationDelegateAdaptor(Delegate.self) var delegate
	var body: some Scene { WindowGroup { Content() } }
}
