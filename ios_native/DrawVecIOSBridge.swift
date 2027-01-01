import Foundation
import UIKit
import PhotosUI
import UniformTypeIdentifiers
import CoreGraphics
import ImageIO
import PDFKit
import Vision
import VisionKit
import AVFoundation
import Darwin
import ObjectiveC

@_cdecl("drawvec_ios_bootstrap")
public func drawvec_ios_bootstrap() {
	DrawVecIOSBridge.shared.start()
}

final class DrawVecIOSBridge: NSObject, UIPencilInteractionDelegate, UIDropInteractionDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate, VNDocumentCameraViewControllerDelegate {
	static let shared = DrawVecIOSBridge()

	private let lock = NSLock()
	private let pdfRenderLock = NSLock()
	private let socketLock = NSLock()           // only one at a time looks after the sockets
	private let importLock = NSRecursiveLock()  // pictures are taken in one after the other: each needs a lot of memory
	private var started = false
	private var rpcSocket: Int32 = -1
	private var rpcPort: UInt16 = 0
	private var tcpServerAlive = false
	private var tcpServerNo = 0   // counts the servers: a number of a socket may be used again
	private var udpSocket: Int32 = -1
	private var udpPort: UInt16 = 0
	private var pendingEvents: [[String: Any]] = []
	private var nextEventId: Int = 1
	private var pdfDocs: [String: CGPDFDocument] = [:]
	private var pdfClosed: [String: Int] = [:]   // path: how often it was closed, guarded by lock
	private var activePickTag: String = ""
	private var activeScanTag: String = ""
	private var scanSupported: Bool?   // asked on the main thread once, guarded by lock
	private var syncBgTaskId: UIBackgroundTaskIdentifier = .invalid
	private var saveBgTaskId: UIBackgroundTaskIdentifier = .invalid
	private var attachedViews = NSHashTable<UIView>.weakObjects()
	private weak var observedWindow: UIWindow?
	private var hasSeenPencilRoll: Bool = false

	private static var didSwizzleSendEvent = false
	// Remembered, so that it is right from the first moment the next time.
	fileprivate static var statusBarHidden: Bool = UserDefaults.standard.object(forKey: "ink_bar_hidden") as? Bool ?? true
	fileprivate static var statusBarLightContent: Bool = UserDefaults.standard.object(forKey: "ink_bar_light") as? Bool ?? true
	private static var interfaceStyle: String = UserDefaults.standard.string(forKey: "ink_ui_style") ?? ""
	private var barSeen: [String: Any] = [:]
	private static let hiddenBlockIMP: IMP = {
		let block: @convention(block) (AnyObject) -> Bool = { _ in
			return DrawVecIOSBridge.statusBarHidden
		}
		return imp_implementationWithBlock(block)
	}()
	private static let styleBlockIMP: IMP = {
		let block: @convention(block) (AnyObject) -> Int = { _ in
			return (DrawVecIOSBridge.statusBarLightContent ? UIStatusBarStyle.lightContent : UIStatusBarStyle.darkContent).rawValue
		}
		return imp_implementationWithBlock(block)
	}()
	private static let deferEdgesBlockIMP: IMP = {
		let block: @convention(block) (AnyObject) -> UInt = { _ in
			return DrawVecIOSBridge.statusBarHidden ? UIRectEdge.all.rawValue : UIRectEdge().rawValue
		}
		return imp_implementationWithBlock(block)
	}()
	func start() {
		lock.lock()
		if started {
			lock.unlock()
			return
		}
		started = true
		lock.unlock()

		removeLeftovers()
		prepareDirectories()
		startUDPClientSocket()
		startTCPServer()

		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onMemoryWarning),
			name: UIApplication.didReceiveMemoryWarningNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppDidBecomeActive),
			name: UIApplication.didBecomeActiveNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppDidBecomeActive),
			name: UIScene.didActivateNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppWillEnterForeground),
			name: UIApplication.willEnterForegroundNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppWillEnterForeground),
			name: UIScene.willEnterForegroundNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppWillResignActive),
			name: UIApplication.willResignActiveNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(onAppDidEnterBackground),
			name: UIApplication.didEnterBackgroundNotification,
			object: nil
		)

		DispatchQueue.main.async {
			let supported = VNDocumentCameraViewController.isSupported
			self.lock.lock()
			self.scanSupported = supported
			self.lock.unlock()
			self.scheduleAttachRetry(attempts: 25)
		}
	}

	// Open PDFs keep their fonts and pictures in memory. They are opened again when they are needed.
	@objc private func onMemoryWarning() {
		DispatchQueue.global(qos: .userInitiated).async {
			self.lock.lock()
			self.pdfDocs.removeAll()
			self.lock.unlock()
			self.textDocLock.lock()
			self.textDoc = nil
			self.textDocPath = ""
			self.textDocLock.unlock()
		}
	}

	// Pages that nobody fetched and files that were brought in, all of them from before this start: whoever asked for them
	// is gone. They are set aside first, so that nothing new gets mixed up with them.
	private func removeLeftovers() {
		let fm = FileManager.default
		let trash = bridgeDir().appendingPathComponent("old", isDirectory: true)
		try? fm.createDirectory(at: trash, withIntermediateDirectories: true)
		for dir in [bridgeDir().appendingPathComponent("pdf_tmp", isDirectory: true), inboxDir()] {
			try? fm.moveItem(at: dir, to: trash.appendingPathComponent(UUID().uuidString, isDirectory: true))
		}
		DispatchQueue.global(qos: .utility).async {
			try? fm.removeItem(at: trash)
		}
	}

	@objc private func onAppWillResignActive() {
		pushEvent([
			"event": "pencil_state",
			"active": false,
			"phase": "cancelled",
			"pressure": Float(0.0),
			"nx": Float(0.0),
			"ny": Float(0.0),
			"tx": Float(0.0),
			"ty": Float(0.0),
			"altitude": Float.pi * 0.5,
			"azimuth": Float(0.0),
			"roll": Float(0.0),
			"has_roll": hasSeenPencilRoll
		], queueFallback: false)
	}

	// A few more seconds after the app was left, so that notes still being written get done.
	@objc private func onAppDidEnterBackground() {
		onAppWillResignActive()
		endSaveTask()
		let task = UIApplication.shared.beginBackgroundTask(withName: "InkNotesSave") { [weak self] in
			self?.endSaveTask()
		}
		saveBgTaskId = task
		DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) {
			if self.saveBgTaskId == task {
				self.endSaveTask()
			}
		}
	}

	private func endSaveTask() {
		if saveBgTaskId != .invalid {
			UIApplication.shared.endBackgroundTask(saveBgTaskId)
			saveBgTaskId = .invalid
		}
	}

	@objc private func onAppWillEnterForeground() {
		DispatchQueue.global(qos: .userInitiated).async {
			self.ensureSocketsAlive(forceUDPRecreate: true)
		}
		DispatchQueue.main.async {
			self.attachToMainWindowIfNeeded()
		}
	}

	@objc private func onAppDidBecomeActive() {
		DispatchQueue.global(qos: .userInitiated).async {
			self.ensureSocketsAlive(forceUDPRecreate: true)
		}
		attachToMainWindowIfNeeded()
	}

	private func isSocketValid(_ fd: Int32) -> Bool {
		if fd < 0 {
			return false
		}
		if fcntl(fd, F_GETFD) == -1 {
			return false
		}
		var errVal: Int32 = 0
		var errLen = socklen_t(MemoryLayout<Int32>.size)
		if getsockopt(fd, SOL_SOCKET, SO_ERROR, &errVal, &errLen) != 0 {
			return false
		}
		return errVal == 0
	}

	private func ensureSocketsAlive(forceUDPRecreate: Bool = false) {
		// Coming back to the app calls this several times at once. Without waiting, each of them opened sockets of its own
		// and left them open, until there was no room for files any more.
		socketLock.lock()
		defer { socketLock.unlock() }
		lock.lock()
		let needUDP = forceUDPRecreate || (udpSocket < 0 || fcntl(udpSocket, F_GETFD) == -1)
		let oldUDP = needUDP ? udpSocket : -1
		if needUDP {
			udpSocket = -1
		}
		let needTCP = (!tcpServerAlive || !isSocketValid(rpcSocket))
		let oldTCP = needTCP ? rpcSocket : -1
		if needTCP {
			rpcSocket = -1
			tcpServerAlive = false
		}
		lock.unlock()

		if oldUDP >= 0 {
			Darwin.close(oldUDP)
		}
		if needUDP {
			startUDPClientSocket()
		}
		if oldTCP >= 0 {
			Darwin.close(oldTCP)
		}
		if needTCP {
			startTCPServer()
		}
	}

	private func scheduleAttachRetry(attempts: Int) {
		attachToMainWindowIfNeeded()
		if attempts <= 0 {
			return
		}
		lock.lock()
		let isAttached = (observedWindow != nil && attachedViews.count > 0)
		lock.unlock()
		if !isAttached {
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
				self.scheduleAttachRetry(attempts: attempts - 1)
			}
		}
	}

	private func documentsDir() -> URL {
		FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
			?? FileManager.default.temporaryDirectory
	}

	private func bridgeDir() -> URL {
		documentsDir().appendingPathComponent(".ios_bridge", isDirectory: true)
	}

	private func inboxDir() -> URL {
		bridgeDir().appendingPathComponent("inbox", isDirectory: true)
	}

	private func prepareDirectories() {
		let fm = FileManager.default
		try? fm.createDirectory(at: bridgeDir(), withIntermediateDirectories: true)
		try? fm.createDirectory(at: inboxDir(), withIntermediateDirectories: true)
	}

	private func startUDPClientSocket() {
		let fd = Darwin.socket(AF_INET, SOCK_DGRAM, 0)
		if fd >= 0 {
			var one: Int32 = 1
			setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
			lock.lock()
			let old = udpSocket
			udpSocket = fd
			lock.unlock()
			if old >= 0 {
				Darwin.close(old)
			}
		}
	}

	private func startTCPServer() {
		let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
		guard fd >= 0 else { return }

		var yes: Int32 = 1
		setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
		setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

		var addr = sockaddr_in()
		addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
		addr.sin_family = sa_family_t(AF_INET)
		addr.sin_port = 0
		addr.sin_addr = in_addr(s_addr: UInt32(0x7F000001).bigEndian)

		let bindRes = withUnsafePointer(to: &addr) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
				Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
			}
		}
		guard bindRes == 0 else {
			Darwin.close(fd)
			return
		}

		guard Darwin.listen(fd, 16) == 0 else {
			Darwin.close(fd)
			return
		}

		var boundAddr = sockaddr_in()
		var len = socklen_t(MemoryLayout<sockaddr_in>.size)
		_ = withUnsafeMutablePointer(to: &boundAddr) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
				getsockname(fd, $0, &len)
			}
		}
		let port = UInt16(bigEndian: boundAddr.sin_port)

		lock.lock()
		rpcSocket = fd
		rpcPort = port
		tcpServerAlive = true
		tcpServerNo += 1
		let no = tcpServerNo
		lock.unlock()

		let portURL = bridgeDir().appendingPathComponent("rpc_port.txt")
		try? "\(port)\n".write(to: portURL, atomically: true, encoding: .utf8)

		DispatchQueue.global(qos: .userInitiated).async {
			self.acceptLoop(serverFD: fd, no: no)
		}
	}

	private func acceptLoop(serverFD: Int32, no: Int) {
		while true {
			var clientAddr = sockaddr_in()
			var addrLen = socklen_t(MemoryLayout<sockaddr_in>.size)
			let clientFD = withUnsafeMutablePointer(to: &clientAddr) {
				$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
					Darwin.accept(serverFD, $0, &addrLen)
				}
			}
			if clientFD < 0 {
				let err = errno
				lock.lock()
				let mine = tcpServerNo == no && rpcSocket == serverFD
				lock.unlock()
				if mine && (err == EINTR || err == EAGAIN || err == ECONNABORTED) {
					usleep(20000)   // a socket the system took away may answer like this again and again
					continue
				}
				lock.lock()
				if tcpServerNo == no && rpcSocket == serverFD {
					Darwin.close(rpcSocket)
					rpcSocket = -1
					tcpServerAlive = false
				}
				lock.unlock()
				DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.2) {
					DispatchQueue.main.async {
						let isBg = (UIApplication.shared.applicationState == .background)
						if !isBg {
							DispatchQueue.global(qos: .userInitiated).async {
								self.ensureSocketsAlive()
							}
						}
					}
				}
				break
			}
			var one: Int32 = 1
			setsockopt(clientFD, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
			DispatchQueue.global(qos: .userInitiated).async {
				autoreleasepool {
					self.handleClient(fd: clientFD)
				}
			}
		}
	}

	private func handleClient(fd: Int32) {
		defer { Darwin.close(fd) }
		var buf = [UInt8](repeating: 0, count: 4096)
		var data = Data()
		while true {
			let n = Darwin.recv(fd, &buf, buf.count, 0)
			if n <= 0 {
				break
			}
			data.append(contentsOf: buf[0..<n])
			if data.contains(0x0A) {
				break
			}
		}
		guard let line = String(data: data, encoding: .utf8)?
			.trimmingCharacters(in: .whitespacesAndNewlines),
			!line.isEmpty,
			let reqData = line.data(using: .utf8),
			let req = (try? JSONSerialization.jsonObject(with: reqData)) as? [String: Any] else {
			writeJSONResponse(fd: fd, obj: ["ok": false, "error": "invalid_request"])
			return
		}
		let resp = dispatchCommand(req)
		writeJSONResponse(fd: fd, obj: resp)
	}

	// A number that is none (NaN, infinite) in it would end the app: Swift can't catch what JSONSerialization throws then.
	private func jsonData(_ obj: [String: Any]) -> Data? {
		guard JSONSerialization.isValidJSONObject(obj) else { return nil }
		return try? JSONSerialization.data(withJSONObject: obj)
	}

	private func writeJSONResponse(fd: Int32, obj: [String: Any]) {
		guard var outData = jsonData(obj) ?? jsonData(["ok": false, "error": "bad_answer"]) else { return }
		outData.append(0x0A)
		outData.withUnsafeBytes { rawBuf in
			guard let base = rawBuf.baseAddress else { return }
			var sent = 0
			while sent < outData.count {
				let n = Darwin.send(fd, base.advanced(by: sent), outData.count - sent, 0)
				if n <= 0 { break }
				sent += n
			}
		}
	}

	private func dispatchCommand(_ req: [String: Any]) -> [String: Any] {
		let cmd = req["cmd"] as? String ?? ""
		switch cmd {
		case "ping":
			return ["ok": true, "port": Int(rpcPort)]
		case "register_udp":
			let p = req["port"] as? Int ?? 0
			if p > 0 && p <= 65535 {
				lock.lock()
				udpPort = UInt16(p)
				let queued = pendingEvents
				lock.unlock()
				for ev in queued {
					sendUDP(ev)
				}
				return ["ok": true, "port": p]
			}
			return ["ok": false, "error": "bad_port"]
		case "poll_events":
			lock.lock()
			let evs = pendingEvents
			pendingEvents.removeAll()
			lock.unlock()
			return ["ok": true, "events": evs]
		case "pdf_page_count":
			let path = req["path"] as? String ?? ""
			guard let doc = getOrOpenPDF(path: path) else {
				return ["ok": false, "count": 0]
			}
			pdfRenderLock.lock()
			let count = doc.numberOfPages
			pdfRenderLock.unlock()
			return ["ok": true, "count": count]
		case "pdf_page_sizes":
			let path = req["path"] as? String ?? ""
			return getPDFPageSizes(path: path)
		case "pdf_outline":
			let path = req["path"] as? String ?? ""
			return getPDFOutline(path: path)
		case "pdf_render_page":
			let path = req["path"] as? String ?? ""
			let pageIdx = req["page"] as? Int ?? 0
			let scale = req["scale"] as? Double ?? 1.0
			let outPath = req["out"] as? String ?? ""
			let rawMode = req["raw"] as? Bool ?? false
			let part = req["part"] as? [String: Any]
			return renderPDFPage(path: path, pageIndex: pageIdx, scale: scale, outPath: outPath, rawMode: rawMode, part: part)
		case "pdf_text":
			let path = req["path"] as? String ?? ""
			let pageIdx = req["page"] as? Int ?? 0
			return getPDFWords(path: path, pageIndex: pageIdx)
		case "read_ink":
			let path = req["path"] as? String ?? ""
			return readInk(path: path, width: req["w"] as? Int ?? 0, height: req["h"] as? Int ?? 0)
		case "pdf_close":
			let path = req["path"] as? String ?? ""
			lock.lock()
			pdfDocs.removeValue(forKey: path)
			pdfClosed[path, default: 0] += 1
			lock.unlock()
			textDocLock.lock()
			if textDocPath == path {
				textDoc = nil
				textDocPath = ""
			}
			textDocLock.unlock()
			return ["ok": true]
		case "set_status_bar_hidden":
			let hidden = req["hidden"] as? Bool ?? true
			let lightContent = req["light_content"] as? Bool ?? DrawVecIOSBridge.statusBarLightContent
			setStatusBarHidden(hidden, lightContent: lightContent, style: req["style"] as? String)
			return ["ok": true, "hidden": hidden]
		case "get_status_bar_hidden":
			return statusBarReport()
		case "pick_photo":
			let tag = req["tag"] as? String ?? "insert_image"
			DispatchQueue.main.async {
				self.presentPhotoPicker(tag: tag)
			}
			return ["ok": true]
		case "can_scan":
			lock.lock()
			let supported = scanSupported
			lock.unlock()
			guard let known = supported else {
				return ["ok": false, "error": "not_ready"]
			}
			return ["ok": true, "can": known && hasCameraUsageText()]
		case "scan_pages":
			let tag = req["tag"] as? String ?? "scan"
			DispatchQueue.main.async {
				self.presentDocumentScanner(tag: tag)
			}
			return ["ok": true]
		case "pick_file":
			let types = req["types"] as? [String] ?? ["pdf", "image"]
			let tag = req["tag"] as? String ?? "insert_file"
			DispatchQueue.main.async {
				self.presentFilePicker(types: types, tag: tag)
			}
			return ["ok": true]
		case "share_file":
			let path = req["path"] as? String ?? ""
			DispatchQueue.main.async {
				self.presentShareSheet(path: path)
			}
			return ["ok": true]
		case "begin_bg_task":
			DispatchQueue.main.async {
				let app = UIApplication.shared
				if self.syncBgTaskId != .invalid {
					app.endBackgroundTask(self.syncBgTaskId)
					self.syncBgTaskId = .invalid
				}
				self.syncBgTaskId = app.beginBackgroundTask(withName: "DrawVecWebDavSync") { [weak self] in
					guard let self = self else { return }
					if self.syncBgTaskId != .invalid {
						app.endBackgroundTask(self.syncBgTaskId)
						self.syncBgTaskId = .invalid
					}
				}
			}
			return ["ok": true]
		case "end_bg_task":
			DispatchQueue.main.async {
				if self.syncBgTaskId != .invalid {
					UIApplication.shared.endBackgroundTask(self.syncBgTaskId)
					self.syncBgTaskId = .invalid
				}
			}
			return ["ok": true]
		default:
			return ["ok": false, "error": "unknown_command"]
		}
	}

	private func pushEvent(_ payload: [String: Any], queueFallback: Bool) {
		var ev = payload
		lock.lock()
		if queueFallback {
			ev["id"] = nextEventId
			nextEventId += 1
			pendingEvents.append(ev)
			if pendingEvents.count > 64 {
				pendingEvents.removeFirst(pendingEvents.count - 64)
			}
		}
		let port = udpPort
		lock.unlock()
		if port > 0 {
			if queueFallback,
			   let data = jsonData(ev),
			   data.count > 1200 {
				sendUDP(["event": "wake_poll"])
			} else {
				sendUDP(ev)
			}
		}
	}

	private func sendUDP(_ payload: [String: Any], allowRetry: Bool = true) {
		lock.lock()
		let fd = udpSocket
		let port = udpPort
		lock.unlock()
		guard fd >= 0, port > 0,
			  let data = jsonData(payload) else {
			return
		}
		var dest = sockaddr_in()
		dest.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
		dest.sin_family = sa_family_t(AF_INET)
		dest.sin_port = port.bigEndian
		dest.sin_addr = in_addr(s_addr: UInt32(0x7F000001).bigEndian)
		var sentBytes: Int = -1
		var sendErr: Int32 = 0
		data.withUnsafeBytes { rawBuf in
			guard let base = rawBuf.baseAddress else { return }
			sentBytes = withUnsafePointer(to: &dest) {
				$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
					Darwin.sendto(fd, base, data.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
				}
			}
			if sentBytes < 0 {
				sendErr = errno
			}
		}
		if allowRetry && sentBytes < 0 && (sendErr == EBADF || sendErr == ENOTCONN || sendErr == EPIPE || sendErr == ENETDOWN) {
			lock.lock()
			if udpSocket == fd {
				Darwin.close(udpSocket)
				udpSocket = -1
			}
			lock.unlock()
			startUDPClientSocket()
			sendUDP(payload, allowRetry: false)
		}
	}

	// MARK: - Window Swizzle, Apple Pencil & Drag/Drop Attachment

	private func activeKeyWindow() -> UIWindow? {
		let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
		for scene in scenes where scene.activationState == .foregroundActive {
			if let kw = scene.windows.first(where: { $0.isKeyWindow }) {
				return kw
			}
			if let first = scene.windows.first {
				return first
			}
		}
		for scene in scenes {
			if let first = scene.windows.first {
				return first
			}
		}
		return nil
	}

	private func topMostViewController() -> UIViewController? {
		guard var vc = activeKeyWindow()?.rootViewController else { return nil }
		while let presented = vc.presentedViewController {
			vc = presented
		}
		return vc
	}

	private func attachToMainWindowIfNeeded() {
		swizzleWindowSendEventIfNeeded()
		guard let win = activeKeyWindow(), let rootVC = win.rootViewController, let rootView = rootVC.view else { return }
		applyStatusBarUpdateOnMain()

		lock.lock()
		observedWindow = win
		let already = attachedViews.contains(rootView)
		if !already {
			attachedViews.add(rootView)
		}
		lock.unlock()

		if !already {
			let pencil = UIPencilInteraction()
			pencil.delegate = self
			rootView.addInteraction(pencil)

			let drop = UIDropInteraction(delegate: self)
			rootView.addInteraction(drop)

			let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHoverGesture(_:)))
			rootView.addGestureRecognizer(hover)
		}
	}

	@objc private func handleHoverGesture(_ gr: UIHoverGestureRecognizer) {
		guard let view = gr.view else { return }
		let loc = gr.location(in: view)
		let b = view.bounds
		let nx = b.width > 0 ? Float(loc.x / b.width) : 0.0
		let ny = b.height > 0 ? Float(loc.y / b.height) : 0.0
		let active = (gr.state == .began || gr.state == .changed)
		var info: [String: Any] = [
			"event": "pencil_hover",
			"active": active,
			"nx": nx,
			"ny": ny
		]
		// How the pencil is held, so the cursor can turn before it touches.
		if #available(iOS 16.4, *) {
			let lean = cos(Float(gr.altitudeAngle))
			let azimuth = Float(gr.azimuthAngle(in: view))
			info["tx"] = cos(azimuth) * lean
			info["ty"] = sin(azimuth) * lean
		}
		if #available(iOS 17.5, *) {
			let roll = Float(gr.rollAngle)
			if abs(roll) > 0.0001 {
				hasSeenPencilRoll = true
			}
			info["roll"] = roll
			info["has_roll"] = hasSeenPencilRoll
		}
		pushEvent(info, queueFallback: false)
	}

	private func collectViewControllers(_ vc: UIViewController?, into out: inout [UIViewController]) {
		guard let cur = vc else { return }
		out.append(cur)
		for ch in cur.children {
			collectViewControllers(ch, into: &out)
		}
		if let pres = cur.presentedViewController, pres !== cur {
			collectViewControllers(pres, into: &out)
		}
	}

	// Godot answers these questions with the project settings, on its own controller and on the one around it
	// (propagateUIPreferencesToRootViewController, again each time its view appears). So exactly these two
	// get other answers, every time. Never UIViewController itself or what controllers say about their
	// children: with that the iPad stopped following at all (tried in the simulator, ios_native/bar_test).
	private func answerForStatusBar(_ root: UIViewController) {
		let wanted: [(Selector, IMP)] = [
			(#selector(getter: UIViewController.prefersStatusBarHidden), DrawVecIOSBridge.hiddenBlockIMP),
			(#selector(getter: UIViewController.preferredStatusBarStyle), DrawVecIOSBridge.styleBlockIMP),
			(#selector(getter: UIViewController.prefersHomeIndicatorAutoHidden), DrawVecIOSBridge.hiddenBlockIMP),
			(#selector(getter: UIViewController.preferredScreenEdgesDeferringSystemGestures), DrawVecIOSBridge.deferEdgesBlockIMP)
		]
		let godot: AnyClass? = NSClassFromString("GDTViewController")
		let rootClass: AnyClass = type(of: root)
		for cls in [rootClass, godot].compactMap({ $0 }) where cls != UIViewController.self {
			for (sel, imp) in wanted where class_getMethodImplementation(cls, sel) != imp {
				if let m = class_getInstanceMethod(UIViewController.self, sel) {
					class_replaceMethod(cls, sel, imp, method_getTypeEncoding(m))
				}
			}
		}
	}

	private func allAppWindows() -> [UIWindow] {
		var out: [UIWindow] = []
		for scene in UIApplication.shared.connectedScenes {
			guard let ws = scene as? UIWindowScene else { continue }
			for win in ws.windows {
				if !out.contains(where: { $0 === win }) {
					out.append(win)
				}
			}
		}
		if let delWin = UIApplication.shared.delegate?.window ?? nil {
			if !out.contains(where: { $0 === delWin }) {
				out.append(delWin)
			}
		}
		return out
	}

	private func applyStatusBarUpdateOnMain() {
		let style: UIUserInterfaceStyle = DrawVecIOSBridge.interfaceStyle == "dark" ? .dark : (DrawVecIOSBridge.interfaceStyle == "light" ? .light : .unspecified)
		for win in allAppWindows() {
			// The title bar of a window on the iPad, the keyboard and the share sheet follow this.
			if win.overrideUserInterfaceStyle != style {
				win.overrideUserInterfaceStyle = style
			}
			if let rootVC = win.rootViewController {
				self.answerForStatusBar(rootVC)
				var vcs: [UIViewController] = []
				self.collectViewControllers(rootVC, into: &vcs)
				for item in vcs {
					item.setNeedsStatusBarAppearanceUpdate()
					item.setNeedsUpdateOfHomeIndicatorAutoHidden()
					item.setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
				}
			}
		}
	}

	private func mainScene() -> UIWindowScene? {
		let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
		return scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
	}

	// For the app to tell what is going on, and for the test in ios_native/bar_test. Godot's side waits for
	// the answer on the main thread, so this must never wait for the main thread: it hands out what was
	// seen last and looks again for the next time.
	private func statusBarReport() -> [String: Any] {
		DispatchQueue.main.async {
			self.lookAtStatusBar()
		}
		lock.lock()
		defer { lock.unlock() }
		var out = barSeen
		out["ok"] = true
		out["hidden"] = DrawVecIOSBridge.statusBarHidden
		return out
	}

	private func lookAtStatusBar() {
		guard let scene = mainScene() else { return }
		var seen: [String: Any] = [
			"really": scene.statusBarManager?.isStatusBarHidden ?? false,
			"system": UIDevice.current.systemVersion
		]
		if let win = activeKeyWindow() {
			let screen = scene.screen.bounds.size
			seen["fills"] = abs(win.bounds.width - screen.width) < 1.0 && abs(win.bounds.height - screen.height) < 1.0
			seen["top"] = Double(win.safeAreaInsets.top)
			if let root = win.rootViewController {
				seen["root"] = String(describing: type(of: root))
				seen["root_says"] = root.prefersStatusBarHidden
			}
		}
		lock.lock()
		barSeen = seen
		lock.unlock()
	}

	// The main thread reads these values whenever it likes, so only the main thread changes them.
	private func setStatusBarHidden(_ hidden: Bool, lightContent: Bool, style: String?) {
		DispatchQueue.main.async {
			DrawVecIOSBridge.statusBarHidden = hidden
			DrawVecIOSBridge.statusBarLightContent = lightContent
			if let style = style {
				DrawVecIOSBridge.interfaceStyle = style
			}
			UserDefaults.standard.set(hidden, forKey: "ink_bar_hidden")
			UserDefaults.standard.set(lightContent, forKey: "ink_bar_light")
			UserDefaults.standard.set(DrawVecIOSBridge.interfaceStyle, forKey: "ink_ui_style")
			self.applyStatusBarUpdateOnMain()
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
				self.applyStatusBarUpdateOnMain()
			}
		}
	}

	private func swizzleWindowSendEventIfNeeded() {
		lock.lock()
		if DrawVecIOSBridge.didSwizzleSendEvent {
			lock.unlock()
			return
		}
		DrawVecIOSBridge.didSwizzleSendEvent = true
		lock.unlock()

		let origSel = #selector(UIWindow.sendEvent(_:))
		let swizSel = #selector(UIWindow.drawvec_sendEvent(_:))
		if let origM = class_getInstanceMethod(UIWindow.self, origSel),
		   let swizM = class_getInstanceMethod(UIWindow.self, swizSel) {
			method_exchangeImplementations(origM, swizM)
		}
	}

	fileprivate func observeWindowEvent(_ event: UIEvent, in window: UIWindow) {
		guard event.type == .touches, let touches = event.allTouches else { return }
		guard let pencilTouch = touches.first(where: { $0.type == .pencil }) else { return }

		let targetView = window.rootViewController?.view ?? window
		let loc = pencilTouch.location(in: targetView)
		let b = targetView.bounds
		let nx = b.width > 0 ? Float(loc.x / b.width) : 0.0
		let ny = b.height > 0 ? Float(loc.y / b.height) : 0.0
		let pressure: Float
		if pencilTouch.maximumPossibleForce > 0 {
			pressure = min(1.0, max(0.0, Float(pencilTouch.force / pencilTouch.maximumPossibleForce)))
		} else {
			pressure = 0.5
		}
		let altitude = Float(pencilTouch.altitudeAngle)
		let azimuth = Float(pencilTouch.azimuthAngle(in: targetView))
		let tiltMag = cos(altitude)
		let tx = cos(azimuth) * tiltMag
		let ty = sin(azimuth) * tiltMag
		var roll: Float = 0.0
		if #available(iOS 17.5, *) {
			roll = Float(pencilTouch.rollAngle)
			if abs(roll) > 0.0001 {
				hasSeenPencilRoll = true
			}
		}

		let phaseStr: String
		let isActive: Bool
		switch pencilTouch.phase {
		case .began:
			phaseStr = "began"
			isActive = true
		case .moved, .stationary:
			phaseStr = "moved"
			isActive = true
		case .ended:
			phaseStr = "ended"
			isActive = false
		case .cancelled:
			phaseStr = "cancelled"
			isActive = false
		default:
			phaseStr = "moved"
			isActive = true
		}

		pushEvent([
			"event": "pencil_state",
			"active": isActive,
			"phase": phaseStr,
			"pressure": pressure,
			"nx": nx,
			"ny": ny,
			"tx": tx,
			"ty": ty,
			"altitude": altitude,
			"azimuth": azimuth,
			"roll": roll,
			"has_roll": hasSeenPencilRoll
		], queueFallback: false)
	}

	// MARK: - UIPencilInteractionDelegate

	func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
		let actionStr: String
		switch UIPencilInteraction.preferredTapAction {
		case .switchEraser:
			actionStr = "switch_eraser"
		case .switchPrevious:
			actionStr = "switch_previous"
		case .showColorPalette:
			actionStr = "show_color_palette"
		case .ignore:
			actionStr = "ignore"
		@unknown default:
			actionStr = "switch_eraser"
		}
		pushEvent(["event": "pencil_double_tap", "action": actionStr], queueFallback: true)
	}

	// Apple Pencil Pro: the app opens its quick menu at the tip, or does what is chosen in its settings.
	@available(iOS 17.5, *)
	func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
		guard squeeze.phase == .ended else { return }
		var ev: [String: Any] = ["event": "pencil_squeeze"]
		if let loc = squeeze.hoverPose?.location, let b = interaction.view?.bounds, b.width > 0, b.height > 0 {
			ev["nx"] = Float(loc.x / b.width)
			ev["ny"] = Float(loc.y / b.height)
		}
		pushEvent(ev, queueFallback: true)
	}

	// MARK: - Pickers & Share Sheet

	private func presentPhotoPicker(tag: String) {
		guard let vc = topMostViewController() else { return }
		activePickTag = tag
		var config = PHPickerConfiguration(photoLibrary: .shared())
		config.filter = .images
		config.selectionLimit = 0
		config.preferredAssetRepresentationMode = .current
		let picker = PHPickerViewController(configuration: config)
		picker.delegate = self
		vc.present(picker, animated: true)
	}

	func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
		let tag = activePickTag
		picker.dismiss(animated: true)
		guard !results.isEmpty else { return }

		let group = DispatchGroup()
		let pathsLock = NSLock()
		var orderedPaths = [String?](repeating: nil, count: results.count)

		for (idx, res) in results.enumerated() {
			let prov = res.itemProvider
			group.enter()
			loadImageFromProvider(prov, baseName: "photo") { saved in
				if let saved = saved {
					pathsLock.lock()
					orderedPaths[idx] = saved
					pathsLock.unlock()
				}
				group.leave()
			}
		}

		group.notify(queue: .main) {
			let outPaths = orderedPaths.compactMap { $0 }
			if !outPaths.isEmpty {
				self.pushEvent(["event": "files_picked", "tag": tag, "paths": outPaths], queueFallback: true)
			}
		}
	}

	// MARK: - Document Scanner

	private static let maxScanPixelDim: CGFloat = 2600

	// Without this text in Info.plist, iOS ends the app as soon as it opens the camera.
	private func hasCameraUsageText() -> Bool {
		let text = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String
		return !(text ?? "").isEmpty
	}

	// Every request is answered with one such event: "ok", "cancelled" or "error".
	private func pushScanEvent(tag: String, status: String, paths: [String] = [], error: String = "", missing: Int = 0) {
		pushEvent(["event": "scan_done", "tag": tag, "status": status, "paths": paths, "error": error, "missing": missing], queueFallback: true)
	}

	private func presentDocumentScanner(tag: String) {
		guard hasCameraUsageText() else {
			pushScanEvent(tag: tag, status: "error", error: "not_in_build")
			return
		}
		guard VNDocumentCameraViewController.isSupported else {
			pushScanEvent(tag: tag, status: "error", error: "unsupported")
			return
		}
		switch AVCaptureDevice.authorizationStatus(for: .video) {
		case .denied:
			pushScanEvent(tag: tag, status: "error", error: "camera_denied")
		case .restricted:
			pushScanEvent(tag: tag, status: "error", error: "camera_restricted")
		case .notDetermined:
			// Asked here, so that "no" gets an answer and not a black scanner.
			AVCaptureDevice.requestAccess(for: .video) { granted in
				DispatchQueue.main.async {
					if granted {
						self.presentDocumentScanner(tag: tag)
					} else {
						self.pushScanEvent(tag: tag, status: "error", error: "camera_denied")
					}
				}
			}
		default:
			guard let vc = topMostViewController(), !(vc is VNDocumentCameraViewController) else {
				pushScanEvent(tag: tag, status: "error", error: "busy")
				return
			}
			activeScanTag = tag
			let scanner = VNDocumentCameraViewController()
			scanner.delegate = self
			vc.present(scanner, animated: true)
		}
	}

	func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
		let tag = activeScanTag
		controller.dismiss(animated: true)
		DispatchQueue.global(qos: .userInitiated).async {
			self.prepareDirectories()
			var paths: [String] = []
			for idx in 0..<scan.pageCount {
				// One page in memory at a time.
				autoreleasepool {
					if let path = self.writeScanPage(scan.imageOfPage(at: idx)) {
						paths.append(path)
					}
				}
			}
			if paths.isEmpty {
				self.pushScanEvent(tag: tag, status: "error", error: "write_failed")
			} else {
				self.pushScanEvent(tag: tag, status: "ok", paths: paths, missing: scan.pageCount - paths.count)
			}
		}
	}

	func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
		let tag = activeScanTag
		controller.dismiss(animated: true)
		pushScanEvent(tag: tag, status: "cancelled")
	}

	func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
		let tag = activeScanTag
		controller.dismiss(animated: true)
		pushScanEvent(tag: tag, status: "error", error: "failed")
	}

	// Drawing the picture applies its orientation and brings it down to size.
	private func writeScanPage(_ image: UIImage) -> String? {
		let pxW = image.size.width * image.scale
		let pxH = image.size.height * image.scale
		let k = min(1.0, DrawVecIOSBridge.maxScanPixelDim / max(1.0, max(pxW, pxH)))
		let outSize = CGSize(width: max(1.0, (pxW * k).rounded()), height: max(1.0, (pxH * k).rounded()))
		let fmt = UIGraphicsImageRendererFormat()
		fmt.scale = 1.0
		fmt.opaque = true
		fmt.preferredRange = .standard
		let renderer = UIGraphicsImageRenderer(size: outSize, format: fmt)
		let data = renderer.jpegData(withCompressionQuality: 0.85) { _ in
			image.draw(in: CGRect(origin: .zero, size: outSize))
		}
		let dst = inboxDir().appendingPathComponent("scan_\(UUID().uuidString.prefix(8)).jpg")
		do {
			try data.write(to: dst, options: .atomic)
			return dst.path
		} catch {
			return nil
		}
	}

	private func presentFilePicker(types: [String], tag: String) {
		guard let vc = topMostViewController() else { return }
		activePickTag = tag
		var contentTypes: [UTType] = []
		for t in types {
			switch t {
			case "pdf":
				contentTypes.append(.pdf)
			case "image":
				contentTypes.append(.image)
			case "np", "public.data":
				contentTypes.append(.data)
			default:
				break
			}
		}
		if contentTypes.isEmpty {
			contentTypes = [.pdf, .image]
		}
		let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
		picker.delegate = self
		picker.allowsMultipleSelection = (tag != "import_pdf_note")
		vc.present(picker, animated: true)
	}

	func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
		let tag = activePickTag
		// Large files take a while, and the app must not stand still for that.
		DispatchQueue.global(qos: .userInitiated).async {
			var outPaths: [String] = []
			for url in urls {
				if let saved = self.importURLToInbox(url, preferredExt: nil) {
					outPaths.append(saved)
				}
			}
			if !outPaths.isEmpty {
				self.pushEvent(["event": "files_picked", "tag": tag, "paths": outPaths], queueFallback: true)
			}
		}
	}

	func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
	}

	private func presentShareSheet(path: String) {
		guard let vc = topMostViewController(), FileManager.default.fileExists(atPath: path) else { return }
		let srcURL = URL(fileURLWithPath: path)
		let shareURL = FileManager.default.temporaryDirectory.appendingPathComponent(srcURL.lastPathComponent)
		if shareURL.path != srcURL.path {
			try? FileManager.default.removeItem(at: shareURL)
			try? FileManager.default.copyItem(at: srcURL, to: shareURL)
		}
		let finalURL = FileManager.default.fileExists(atPath: shareURL.path) ? shareURL : srcURL
		let act = UIActivityViewController(activityItems: [finalURL], applicationActivities: nil)
		if let pop = act.popoverPresentationController {
			pop.sourceView = vc.view
			pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 1, height: 1)
			pop.permittedArrowDirections = []
		}
		vc.present(act, animated: true)
	}

	// MARK: - UIDropInteractionDelegate

	func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
		return session.canLoadObjects(ofClass: UIImage.self)
			|| session.hasItemsConforming(toTypeIdentifiers: [UTType.pdf.identifier, UTType.image.identifier, UTType.fileURL.identifier])
	}

	func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
		return UIDropProposal(operation: .copy)
	}

	func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
		let view = interaction.view
		let loc = view != nil ? session.location(in: view!) : .zero
		let b = view?.bounds ?? CGRect(x: 0, y: 0, width: 1, height: 1)
		let nx = b.width > 0 ? Float(loc.x / b.width) : 0.5
		let ny = b.height > 0 ? Float(loc.y / b.height) : 0.5

		let group = DispatchGroup()
		let pathsLock = NSLock()
		var orderedPaths = [String?](repeating: nil, count: session.items.count)

		for (idx, item) in session.items.enumerated() {
			let prov = item.itemProvider
			if prov.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
				group.enter()
				prov.loadFileRepresentation(forTypeIdentifier: UTType.pdf.identifier) { url, _ in
					defer { group.leave() }
					if let url = url, let saved = self.importURLToInbox(url, preferredExt: "pdf") {
						pathsLock.lock()
						orderedPaths[idx] = saved
						pathsLock.unlock()
					}
				}
			} else if prov.hasItemConformingToTypeIdentifier(UTType.image.identifier) || prov.canLoadObject(ofClass: UIImage.self) {
				group.enter()
				loadImageFromProvider(prov, baseName: "drop") { saved in
					if let saved = saved {
						pathsLock.lock()
						orderedPaths[idx] = saved
						pathsLock.unlock()
					}
					group.leave()
				}
			} else if prov.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
				group.enter()
				prov.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { itemObj, _ in
					defer { group.leave() }
					var targetURL: URL?
					if let u = itemObj as? URL {
						targetURL = u
					} else if let d = itemObj as? Data, let s = String(data: d, encoding: .utf8) {
						targetURL = URL(string: s.trimmingCharacters(in: .whitespacesAndNewlines))
					}
					if let u = targetURL {
						let sec = u.startAccessingSecurityScopedResource()
						defer { if sec { u.stopAccessingSecurityScopedResource() } }
						if let saved = self.importURLToInbox(u, preferredExt: nil) {
							pathsLock.lock()
							orderedPaths[idx] = saved
							pathsLock.unlock()
						}
					}
				}
			}
		}

		group.notify(queue: .main) {
			let outPaths = orderedPaths.compactMap { $0 }
			if !outPaths.isEmpty {
				self.pushEvent(["event": "files_dropped", "paths": outPaths, "nx": nx, "ny": ny], queueFallback: true)
			}
		}
	}

	// MARK: - Inbox File Helpers

	private static let maxImportPixelDim: Int = 2048

	private func cgImageHasAlpha(_ cgImage: CGImage) -> Bool {
		switch cgImage.alphaInfo {
		case .first, .last, .premultipliedFirst, .premultipliedLast:
			return true
		default:
			return false
		}
	}

	private func loadImageFromProvider(_ prov: NSItemProvider, baseName: String, completion: @escaping (String?) -> Void) {
		if prov.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
			prov.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
				if let url = url, let saved = self.importImageURLToInbox(url, baseName: baseName) {
					completion(saved)
					return
				}
				if prov.canLoadObject(ofClass: UIImage.self) {
					prov.loadObject(ofClass: UIImage.self) { object, _ in
						if let img = object as? UIImage {
							completion(self.saveImageToInbox(img, baseName: baseName))
						} else {
							completion(nil)
						}
					}
				} else {
					completion(nil)
				}
			}
			return
		}
		if prov.canLoadObject(ofClass: UIImage.self) {
			prov.loadObject(ofClass: UIImage.self) { object, _ in
				if let img = object as? UIImage {
					completion(self.saveImageToInbox(img, baseName: baseName))
				} else {
					completion(nil)
				}
			}
			return
		}
		completion(nil)
	}

	private func importImageURLToInbox(_ srcURL: URL, baseName: String) -> String? {
		importLock.lock()
		defer { importLock.unlock() }
		return autoreleasepool { takeImage(srcURL, baseName: baseName) }
	}

	private func takeImage(_ srcURL: URL, baseName: String) -> String? {
		prepareDirectories()
		let didAccess = srcURL.startAccessingSecurityScopedResource()
		defer {
			if didAccess {
				srcURL.stopAccessingSecurityScopedResource()
			}
		}
		let ext = srcURL.pathExtension.lowercased()
		let directExts: Set<String> = ["jpg", "jpeg", "png", "webp"]
		let uid = UUID().uuidString.prefix(8)

		let srcOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
		if let imgSrc = CGImageSourceCreateWithURL(srcURL as CFURL, srcOpts as CFDictionary) {
			let props = CGImageSourceCopyPropertiesAtIndex(imgSrc, 0, nil) as? [CFString: Any]
			let pw = (props?[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
			let ph = (props?[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
			let orient = (props?[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
			let maxDim = max(pw, ph)

			if directExts.contains(ext) && maxDim > 0 && maxDim <= DrawVecIOSBridge.maxImportPixelDim && orient == 1 {
				let dst = inboxDir().appendingPathComponent("\(baseName)_\(uid).\(ext)")
				do {
					if FileManager.default.fileExists(atPath: dst.path) {
						try FileManager.default.removeItem(at: dst)
					}
					try FileManager.default.copyItem(at: srcURL, to: dst)
					return dst.path
				} catch {
					// Fall through to thumbnail transcode
				}
			}

			var thumbOpts: [CFString: Any] = [
				kCGImageSourceCreateThumbnailFromImageAlways: true,
				kCGImageSourceCreateThumbnailWithTransform: true,
				kCGImageSourceShouldCacheImmediately: false
			]
			if maxDim > DrawVecIOSBridge.maxImportPixelDim || maxDim == 0 {
				thumbOpts[kCGImageSourceThumbnailMaxPixelSize] = DrawVecIOSBridge.maxImportPixelDim
			}
			if let cgThumb = CGImageSourceCreateThumbnailAtIndex(imgSrc, 0, thumbOpts as CFDictionary) {
				let keepAlphaExts: Set<String> = ["png", "webp", "gif", "heic", "heif"]
				let usePNG = keepAlphaExts.contains(ext) && cgImageHasAlpha(cgThumb)
				return writeCGImageToInbox(cgThumb, baseName: baseName, usePNG: usePNG)
			}
		}

		if let data = try? Data(contentsOf: srcURL), let img = UIImage(data: data) {
			return saveImageToInbox(img, baseName: baseName)
		}
		return nil
	}

	private func writeCGImageToInbox(_ cgImage: CGImage, baseName: String, usePNG: Bool) -> String? {
		prepareDirectories()
		let uid = UUID().uuidString.prefix(8)
		let dstExt = usePNG ? "png" : "jpg"
		let typeID = (usePNG ? UTType.png.identifier : UTType.jpeg.identifier) as CFString
		let dst = inboxDir().appendingPathComponent("\(baseName)_\(uid).\(dstExt)")
		guard let dest = CGImageDestinationCreateWithURL(dst as CFURL, typeID, 1, nil) else {
			return nil
		}
		let opts: [CFString: Any]? = usePNG ? nil : [kCGImageDestinationLossyCompressionQuality: 0.86]
		CGImageDestinationAddImage(dest, cgImage, opts as CFDictionary?)
		if CGImageDestinationFinalize(dest) {
			return dst.path
		}
		return nil
	}

	private func saveImageToInbox(_ image: UIImage, baseName: String) -> String? {
		importLock.lock()
		defer { importLock.unlock() }
		prepareDirectories()
		let maxSide = CGFloat(DrawVecIOSBridge.maxImportPixelDim)
		let pxW = image.size.width * image.scale
		let pxH = image.size.height * image.scale
		let needResize = max(pxW, pxH) > maxSide
		if !needResize, image.imageOrientation == .up, let cg = image.cgImage {
			return writeCGImageToInbox(cg, baseName: baseName, usePNG: cgImageHasAlpha(cg))
		}
		let scaleDown = needResize ? (maxSide / max(1.0, max(pxW, pxH))) : 1.0
		let outSize = CGSize(width: max(1.0, (pxW * scaleDown).rounded()), height: max(1.0, (pxH * scaleDown).rounded()))
		let hasAlpha = image.cgImage.map { cgImageHasAlpha($0) } ?? true
		let fmt = UIGraphicsImageRendererFormat()
		fmt.scale = 1.0
		fmt.opaque = !hasAlpha
		let renderer = UIGraphicsImageRenderer(size: outSize, format: fmt)
		let rendered = renderer.image { _ in
			image.draw(in: CGRect(origin: .zero, size: outSize))
		}
		if let cg = rendered.cgImage {
			return writeCGImageToInbox(cg, baseName: baseName, usePNG: hasAlpha && cgImageHasAlpha(cg))
		}
		return nil
	}

	private func importURLToInbox(_ srcURL: URL, preferredExt: String?) -> String? {
		prepareDirectories()
		let didAccess = srcURL.startAccessingSecurityScopedResource()
		defer {
			if didAccess {
				srcURL.stopAccessingSecurityScopedResource()
			}
		}
		var ext = (preferredExt ?? srcURL.pathExtension).lowercased()
		let base = srcURL.deletingPathExtension().lastPathComponent
		let safeBase = base.isEmpty ? "item" : base.replacingOccurrences(of: "/", with: "_")
		let uid = UUID().uuidString.prefix(8)

		let imageExts: Set<String> = ["heic", "heif", "tiff", "tif", "jpg", "jpeg", "png", "webp", "bmp", "gif"]
		if imageExts.contains(ext) {
			return importImageURLToInbox(srcURL, baseName: safeBase)
		}

		if ext.isEmpty {
			if let saved = importImageURLToInbox(srcURL, baseName: safeBase) {
				return saved
			}
			ext = "bin"
		}

		let subDir = inboxDir().appendingPathComponent(String(uid), isDirectory: true)
		do {
			try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
			let dst = subDir.appendingPathComponent("\(safeBase).\(ext)")
			if FileManager.default.fileExists(atPath: dst.path) {
				try FileManager.default.removeItem(at: dst)
			}
			try FileManager.default.copyItem(at: srcURL, to: dst)
			return dst.path
		} catch {
			return nil
		}
	}

	// MARK: - CoreGraphics PDF Rendering

	private func getOrOpenPDF(path: String) -> CGPDFDocument? {
		if path.isEmpty { return nil }
		lock.lock()
		if let existing = pdfDocs[path] {
			lock.unlock()
			return existing
		}
		let closed = pdfClosed[path, default: 0]
		lock.unlock()

		let url = URL(fileURLWithPath: path) as CFURL
		guard let doc = CGPDFDocument(url) else { return nil }

		lock.lock()
		if pdfDocs.count >= 16 {
			pdfDocs.removeAll()
		}
		// Closed while it was being opened: the file may have grown, so this one is not kept.
		if pdfClosed[path, default: 0] == closed {
			pdfDocs[path] = doc
		}
		lock.unlock()
		return doc
	}

	private func getPDFPageSizes(path: String) -> [String: Any] {
		guard let doc = getOrOpenPDF(path: path) else {
			return ["ok": false, "sizes": []]
		}
		pdfRenderLock.lock()
		let count = doc.numberOfPages
		var sizes: [Double] = []
		sizes.reserveCapacity(count * 2)
		for i in 1...max(1, count) {
			if i > count { break }
			if let page = doc.page(at: i) {
				var box = page.getBoxRect(.cropBox)
				if box.isEmpty {
					box = page.getBoxRect(.mediaBox)
				}
				let rot = ((page.rotationAngle % 360) + 360) % 360
				let logicalW = (rot == 90 || rot == 270) ? box.height : box.width
				let logicalH = (rot == 90 || rot == 270) ? box.width : box.height
				sizes.append(Double(logicalW))
				sizes.append(Double(logicalH))
			} else {
				sizes.append(0.0)
				sizes.append(0.0)
			}
		}
		pdfRenderLock.unlock()
		return ["ok": true, "sizes": sizes]
	}

	// The PDF whose text was asked for last stays open: reading goes page by page.
	private let textDocLock = NSLock()
	private var textDoc: PDFDocument? = nil
	private var textDocPath: String = ""

	/// The words of a page with their places as parts of the page as it is shown (0 to 1, from the top left).
	private func getPDFWords(path: String, pageIndex: Int) -> [String: Any] {
		textDocLock.lock()
		defer { textDocLock.unlock() }
		if textDocPath != path || textDoc == nil {
			textDoc = PDFDocument(url: URL(fileURLWithPath: path))
			textDocPath = path
		}
		guard let doc = textDoc, pageIndex >= 0, pageIndex < doc.pageCount, let page = doc.page(at: pageIndex) else {
			return ["ok": false]
		}
		var words: [[Any]] = []
		autoreleasepool {
			var box = page.bounds(for: .cropBox)
			if box.isEmpty {
				box = page.bounds(for: .mediaBox)
			}
			let text = (page.string ?? "") as NSString
			guard box.width > 0, box.height > 0, text.length > 0 else { return }
			let rot = ((page.rotation % 360) + 360) % 360
			let gaps = CharacterSet.whitespacesAndNewlines
			var at = 0
			while at < text.length && words.count < 6000 {
				let gap = text.rangeOfCharacter(from: gaps, options: [], range: NSRange(location: at, length: text.length - at))
				let end = gap.location == NSNotFound ? text.length : gap.location
				if end > at {
					let range = NSRange(location: at, length: end - at)
					if let r = page.selection(for: range)?.bounds(for: page), !r.isNull, !r.isInfinite, r.width > 0, r.height > 0 {
						let u0 = Double((r.minX - box.minX) / box.width)
						let u1 = Double((r.maxX - box.minX) / box.width)
						let v0 = Double((r.minY - box.minY) / box.height)
						let v1 = Double((r.maxY - box.minY) / box.height)
						var x = u0, y = 1.0 - v1, w = u1 - u0, h = v1 - v0
						switch rot {
						case 90:
							x = v0; y = u0; w = v1 - v0; h = u1 - u0
						case 180:
							x = 1.0 - u1; y = v0
						case 270:
							x = 1.0 - v1; y = 1.0 - u1; w = v1 - v0; h = u1 - u0
						default:
							break
						}
						if x.isFinite && y.isFinite && w.isFinite && h.isFinite {
							// By way of its bytes: half a sign, as some PDFs have them, can't be sent.
							let word = String(decoding: Array(text.substring(with: range).utf16), as: UTF16.self)
							let one: [Any] = [word, x, y, w, h]
							words.append(one)
						}
					}
				}
				at = end + (gap.location == NSNotFound ? 0 : max(1, gap.length))
			}
		}
		return ["ok": true, "words": words]
	}

	// Reads handwriting. The file holds the ink as a list of strokes, each [half width, x, y, x, y, ...].
	private func readInk(path: String, width: Int, height: Int) -> [String: Any] {
		guard width > 0, height > 0, width <= 4096, height <= 4096,
			let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
			let strokes = (try? JSONSerialization.jsonObject(with: data)) as? [[NSNumber]] else {
			return ["ok": false, "error": "no_ink"]
		}
		var lines: [[[Any]]] = []
		var failed = false
		autoreleasepool {
			guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
				space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else {
				failed = true
				return
			}
			ctx.setFillColor(gray: 1.0, alpha: 1.0)
			ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
			ctx.translateBy(x: 0, y: CGFloat(height))
			ctx.scaleBy(x: 1, y: -1)
			ctx.setStrokeColor(gray: 0.0, alpha: 1.0)
			ctx.setLineCap(.round)
			ctx.setLineJoin(.round)
			for s in strokes where s.count >= 3 {
				ctx.setLineWidth(CGFloat(s[0].doubleValue * 2.0))
				let first = CGPoint(x: s[1].doubleValue, y: s[2].doubleValue)
				ctx.move(to: first)
				if s.count < 5 {
					ctx.addLine(to: CGPoint(x: first.x + 0.1, y: first.y))
				}
				var i = 3
				while i + 1 < s.count {
					ctx.addLine(to: CGPoint(x: s[i].doubleValue, y: s[i + 1].doubleValue))
					i += 2
				}
				ctx.strokePath()
			}
			guard let image = ctx.makeImage() else {
				failed = true
				return
			}
			let request = VNRecognizeTextRequest()
			request.recognitionLevel = .accurate
			request.usesLanguageCorrection = true
			if #available(iOS 15.0, *) {
				let can = (try? request.supportedRecognitionLanguages()) ?? []
				var use: [String] = []
				for want in Locale.preferredLanguages + ["en-US"] {
					let short = want.split(separator: "-").first.map(String.init) ?? want
					if let hit = can.first(where: { $0 == want }) ?? can.first(where: { $0.hasPrefix(short) }), !use.contains(hit) {
						use.append(hit)
					}
				}
				if !use.isEmpty {
					request.recognitionLanguages = use
				}
			}
			do {
				try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
			} catch {
				failed = true
				return
			}
			for seen in (request.results ?? []).compactMap({ $0 as? VNRecognizedTextObservation }) {
				guard let best = seen.topCandidates(1).first else { continue }
				let text = best.string
				var words: [[Any]] = []
				var at = text.startIndex
				while at < text.endIndex {
					if text[at].isWhitespace {
						at = text.index(after: at)
						continue
					}
					var end = at
					while end < text.endIndex && !text[end].isWhitespace {
						end = text.index(after: end)
					}
					let box = (try? best.boundingBox(for: at..<end))?.boundingBox ?? seen.boundingBox
					words.append([String(text[at..<end]), Double(box.minX), Double(1.0 - box.maxY), Double(box.width), Double(box.height)])
					at = end
				}
				if !words.isEmpty {
					lines.append(words)
				}
			}
		}
		return failed ? ["ok": false, "error": "read_failed"] : ["ok": true, "lines": lines]
	}

	private func collectPDFOutlineItems(_ node: PDFOutline, doc: PDFDocument, depth: Int, out: inout [[String: Any]], visits: inout Int) {
		// A damaged file can have an outline that goes in circles.
		if depth > 24 {
			return
		}
		for i in 0..<max(0, node.numberOfChildren) {
			if out.count >= 2000 || visits >= 20000 {
				return
			}
			visits += 1
			guard let ch = node.child(at: i) else { continue }
			let title = (ch.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
			var pageIdx = -1
			if let destPage = ch.destination?.page {
				let idx = doc.index(for: destPage)
				if idx != NSNotFound {
					pageIdx = idx
				}
			} else if let gotoAct = ch.action as? PDFActionGoTo, let destPage = gotoAct.destination.page {
				let idx = doc.index(for: destPage)
				if idx != NSNotFound {
					pageIdx = idx
				}
			}
			if !title.isEmpty {
				out.append(["title": title, "page": pageIdx, "depth": depth])
			}
			if ch.numberOfChildren > 0 {
				collectPDFOutlineItems(ch, doc: doc, depth: depth + 1, out: &out, visits: &visits)
			}
		}
	}

	private func getPDFOutline(path: String) -> [String: Any] {
		guard !path.isEmpty else {
			return ["ok": false, "items": []]
		}
		let url = URL(fileURLWithPath: path)
		guard let doc = PDFDocument(url: url), let root = doc.outlineRoot else {
			return ["ok": true, "items": []]
		}
		var items: [[String: Any]] = []
		var visits = 0
		collectPDFOutlineItems(root, doc: doc, depth: 0, out: &items, visits: &visits)
		return ["ok": true, "items": items]
	}

	private func renderPDFPage(path: String, pageIndex: Int, scale: Double, outPath: String, rawMode: Bool = false, part: [String: Any]? = nil) -> [String: Any] {
		guard !outPath.isEmpty, pageIndex >= 0, scale.isFinite,
			  let doc = getOrOpenPDF(path: path) else {
			return ["ok": false]
		}

		// A PDF may only be asked one thing at a time, and the number of its pages is such a thing.
		pdfRenderLock.lock()
		guard pageIndex < doc.numberOfPages, let page = doc.page(at: pageIndex + 1) else {
			pdfRenderLock.unlock()
			return ["ok": false]
		}

		var box = page.getBoxRect(.cropBox)
		if box.isEmpty {
			box = page.getBoxRect(.mediaBox)
		}
		guard box.width > 0 && box.height > 0 && box.width.isFinite && box.height.isFinite
			&& box.midX.isFinite && box.midY.isFinite else {
			pdfRenderLock.unlock()
			return ["ok": false]
		}

		let rot = ((page.rotationAngle % 360) + 360) % 360
		let logicalW = (rot == 90 || rot == 270) ? box.height : box.width
		let logicalH = (rot == 90 || rot == 270) ? box.width : box.height
		let maxSide: Double = 4096.0
		let maxLogical = max(Double(logicalW), Double(logicalH))
		let effScale = min(max(0.05, scale), maxSide / max(1.0, maxLogical))

		// The whole page in pixels, and the part of it that is wanted (counted from the top left).
		var fullW = max(1, Int((Double(logicalW) * effScale).rounded()))
		var fullH = max(1, Int((Double(logicalH) * effScale).rounded()))
		var outW = fullW
		var outH = fullH
		var partX = 0
		var partY = 0
		if let part = part {
			func num(_ key: String) -> Int {
				return (part[key] as? NSNumber)?.intValue ?? 0
			}
			let most = 1 << 24
			fullW = min(max(1, num("full_w")), most)
			fullH = min(max(1, num("full_h")), most)
			partX = min(max(-most, num("x")), most)
			partY = min(max(-most, num("y")), most)
			outW = min(max(1, num("w")), 4096)
			outH = min(max(1, num("h")), 4096)
		}

		let colorSpace = CGColorSpaceCreateDeviceRGB()
		let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
		guard let ctx = CGContext(
			data: nil,
			width: outW,
			height: outH,
			bitsPerComponent: 8,
			bytesPerRow: outW * 4,
			space: colorSpace,
			bitmapInfo: bitmapInfo
		) else {
			pdfRenderLock.unlock()
			return ["ok": false]
		}

		ctx.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
		ctx.fill(CGRect(x: 0, y: 0, width: outW, height: outH))

		ctx.interpolationQuality = .high
		// Letters where they belong, not moved to whole pixels, with plain smooth edges
		ctx.setAllowsAntialiasing(true)
		ctx.setShouldAntialias(true)
		ctx.setAllowsFontSmoothing(false)
		ctx.setShouldSmoothFonts(false)
		ctx.setAllowsFontSubpixelPositioning(true)
		ctx.setShouldSubpixelPositionFonts(true)
		ctx.setAllowsFontSubpixelQuantization(false)
		ctx.setShouldSubpixelQuantizeFonts(false)
		let sx = CGFloat(fullW) / logicalW
		let sy = CGFloat(fullH) / logicalH
		// Core Graphics counts from the bottom.
		ctx.translateBy(x: -CGFloat(partX), y: -CGFloat(fullH - partY - outH))
		ctx.translateBy(x: CGFloat(fullW) * 0.5, y: CGFloat(fullH) * 0.5)
		ctx.scaleBy(x: sx, y: sy)
		if rot != 0 {
			ctx.rotate(by: -CGFloat(rot) * .pi / 180.0)
		}
		ctx.translateBy(x: -box.midX, y: -box.midY)
		ctx.drawPDFPage(page)
		pdfRenderLock.unlock()

		let outURL = URL(fileURLWithPath: outPath)
		try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

		if rawMode, let ptr = ctx.data {
			// Straight from the picture into the file, without another copy of it in between
			let rawData = Data(bytesNoCopy: ptr, count: outW * outH * 4, deallocator: .none)
			do {
				try withExtendedLifetime(ctx) { try rawData.write(to: outURL) }
				return ["ok": true, "w": outW, "h": outH, "raw": true, "part": part != nil]
			} catch {
				return ["ok": false]
			}
		}

		guard let cgImg = ctx.makeImage(), let pngData = UIImage(cgImage: cgImg).pngData() else {
			return ["ok": false]
		}

		do {
			try pngData.write(to: outURL, options: .atomic)
			return ["ok": true, "w": outW, "h": outH]
		} catch {
			return ["ok": false]
		}
	}
}

extension UIWindow {
	@objc dynamic func drawvec_sendEvent(_ event: UIEvent) {
		DrawVecIOSBridge.shared.observeWindowEvent(event, in: self)
		self.drawvec_sendEvent(event)
	}
}
