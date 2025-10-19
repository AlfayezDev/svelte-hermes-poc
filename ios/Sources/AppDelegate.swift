import UIKit
enum Config {
    static let bundleURL = "http://localhost:5173/bundle.hbc"
}


class ReloadableViewController: UIViewController {
    var reloadHandler: (() -> Void)?
    
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard let key = presses.first?.key else {
            super.pressesBegan(presses, with: event)
            return
        }
        
        if key.charactersIgnoringModifiers == "r" {
            NSLog("🔄 R pressed")
            reloadHandler?()
            return
        }
        
        super.pressesBegan(presses, with: event)
    }
}

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var bridge: HermesBridge?
    private var toastLabel: UILabel?
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        
        let rootVC = ReloadableViewController()
        rootVC.reloadHandler = { [weak self] in
            self?.reload()
        }
        
        window?.rootViewController = rootVC
        window?.makeKeyAndVisible()
        
        bridge = HermesBridge()
        showLoadingScreen()
        loadAndExecuteBundle()
        
        return true
    }
    
    private func reload() {
        showToast("Reloading...")
        bridge = HermesBridge()
        showLoadingScreen()
        loadAndExecuteBundle()
    }
    
    private func showToast(_ message: String) {
        toastLabel?.removeFromSuperview()
        
        let label = UILabel(frame: CGRect(x: 0, y: 50, width: window!.bounds.width, height: 40))
        label.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        label.textColor = .white
        label.textAlignment = .center
        label.text = message
        label.alpha = 0
        
        window?.addSubview(label)
        toastLabel = label
        
        UIView.animate(withDuration: 0.3, animations: {
            label.alpha = 1
        }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.5, animations: {
                label.alpha = 0
            }) { _ in
                label.removeFromSuperview()
            }
        }
    }
    
    private func showLoadingScreen() {
        guard let rootVC = window?.rootViewController as? ReloadableViewController else { return }
        
        let loading = UIView(frame: window!.bounds)
        loading.backgroundColor = .white
        loading.tag = 999
        
        let label = UILabel()
        label.text = "Loading..."
        label.textAlignment = .center
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
        label.center = loading.center
        loading.addSubview(label)
        
        rootVC.view.subviews.forEach { if $0.tag == 999 { $0.removeFromSuperview() } }
        rootVC.view.addSubview(loading)
    }
    
    private func loadAndExecuteBundle() {
        guard let url = URL(string: Config.bundleURL) else {
            NSLog("❌ invalid URL")
            return
        }
        
        NSLog("📥 downloading from %@", Config.bundleURL)
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                NSLog("❌ download failed: %@", error.localizedDescription)
                return
            }
            
            guard let data = data else {
                NSLog("❌ no data received")
                return
            }
            
            NSLog("✅ downloaded %d bytes", data.count)
            
            DispatchQueue.main.async {
                self.bridge?.execute(from: data)
                
                if let pageTree = self.bridge?.getPageTree() as? [String: Any],
                   let rootVC = self.window?.rootViewController as? ReloadableViewController {
                    rootVC.view.subviews.forEach { if $0.tag == 999 { $0.removeFromSuperview() } }
                    self.renderTree(pageTree, into: rootVC.view)
                }
            }
        }.resume()
    }
    
    func renderTree(_ node: [String: Any], into parent: UIView) {
        guard let children = node["children"] as? [[String: Any]] else { return }
        
        for child in children {
            let view = createView(from: child)
            parent.addSubview(view)
            
            // Attach event handler if present
            if let eventId = child["__eventId"] as? String {
                let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
                view.isUserInteractionEnabled = true
                view.addGestureRecognizer(tap)
                view.accessibilityIdentifier = eventId
                NSLog("🎯 Event handler: %@ on %@", eventId, child["kind"] as? String ?? "unknown")
            }
            
            renderTree(child, into: view)
        }
    }
    
    func createView(from node: [String: Any]) -> UIView {
        let kind = node["kind"] as? String ?? "view"
        let attrs = node["attributes"] as? [String: Any] ?? [:]
        
        let view: UIView
        switch kind {
        case "text":
            let label = UILabel()
            if let data = node["data"] as? String {
                label.text = data
            }
            label.sizeToFit()
            view = label
            
        case "input":
            view = UITextField(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
            
        case "image":
            let imageView = UIImageView()
            if let src = attrs["src"] as? String, let url = URL(string: src) {
                URLSession.shared.dataTask(with: url) { data, _, _ in
                    guard let data = data, let image = UIImage(data: data) else { return }
                    DispatchQueue.main.async {
                        imageView.image = image
                        imageView.frame.size = CGSize(width: 100, height: 100)
                    }
                }.resume()
            }
            view = imageView
            
        default:
            view = UIView()
        }
        
        applyStyles(attrs, to: view)
        return view
    }

    @objc func handleTap(_ sender: UITapGestureRecognizer) {
        guard let eventId = sender.view?.accessibilityIdentifier else {
            NSLog("❌ No eventId on tapped view")
            return
        }
        NSLog("🔥 Tap detected: %@", eventId)
        bridge?.triggerEvent(eventId, withData: [:])
    }
    
    func applyStyles(_ attrs: [String: Any], to view: UIView) {
        let className = attrs["class"] as? String
        
        switch className {
        case "main":
            view.backgroundColor = .white
            view.frame = UIScreen.main.bounds
        case "title":
            if let label = view as? UILabel {
                label.font = .boldSystemFont(ofSize: 24)
            }
            view.frame = CGRect(x: 20, y: 100, width: 300, height: 40)
        case "add":
            view.frame = CGRect(x: 20, y: 150, width: 350, height: 200)
        case "input":
            view.frame = CGRect(x: 0, y: 40, width: 350, height: 40)
        case "button":
            view.backgroundColor = .systemBlue
            view.layer.cornerRadius = 8
            view.frame = CGRect(x: 250, y: 0, width: 100, height: 40)
            view.isUserInteractionEnabled = true
        default:
            if view.frame.isEmpty {
                view.frame = CGRect(x: 0, y: 0, width: 100, height: 40)
            }
        }
    }
}
