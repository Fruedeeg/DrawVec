// A tiny app put together like Godot 4.7 does it (SwiftUI around a view controller), to try the full screen
// switch of the bridge in the iPad simulator. Not part of InkNotes. See .github/workflows/bar-test.yml.
import SwiftUI
import UIKit

@objc(GDTViewController)
final class GDTViewController: UIViewController {
	override var prefersStatusBarHidden: Bool { return true }
	override var prefersHomeIndicatorAutoHidden: Bool { return true }

	override func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = .systemTeal
	}

	// The same as propagateUIPreferencesToRootViewController in Godot
	override func viewDidAppear(_ animated: Bool) {
		super.viewDidAppear(animated)
		guard let root = view.window?.rootViewController, root !== self, let cls = object_getClass(root) else { return }
		for sel in [#selector(getter: UIViewController.prefersStatusBarHidden), #selector(getter: UIViewController.prefersHomeIndicatorAutoHidden)] {
			guard let m = class_getInstanceMethod(GDTViewController.self, sel) else { continue }
			if !class_addMethod(cls, sel, method_getImplementation(m), method_getTypeEncoding(m)), let own = class_getInstanceMethod(cls, sel) {
				method_setImplementation(own, method_getImplementation(m))
			}
		}
		root.setNeedsStatusBarAppearanceUpdate()
	}
}

struct Wrapped: UIViewControllerRepresentable {
	func makeUIViewController(context: Context) -> GDTViewController { return GDTViewController() }
	func updateUIViewController(_ vc: GDTViewController, context: Context) {}
}

final class Delegate: NSObject, UIApplicationDelegate {
	func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
		drawvec_ios_bootstrap()
		return true
	}
}

@main
struct BarTestApp: App {
	@UIApplicationDelegateAdaptor(Delegate.self) var delegate

	var body: some Scene {
		WindowGroup {
			Wrapped().ignoresSafeArea()
		}
	}
}
