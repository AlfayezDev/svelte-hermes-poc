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
            NSLog("🔄 R pressed - reloading")
            reloadHandler?()
            return
        }
        
        super.pressesBegan(presses, with: event)
    }
}

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var runtime: HermesRuntime?
    private var elementFactory: ElementFactory?
    private var toastLabel: UILabel?
    
    func application(_ application: UIApplication,
                    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        
        let rootVC = ReloadableViewController()
        rootVC.reloadHandler = { [weak self] in
            self?.reload()
        }
        
        window?.rootViewController = rootVC
        window?.makeKeyAndVisible()
        
        elementFactory = ElementFactory()
        runtime = HermesRuntime()
        
        showLoadingScreen()
        loadAndExecuteBundle()
        
        return true
    }
    
    // MARK: - Reload
    
    private func reload() {
        showToast("Reloading...")
        
        // Clear old views
        if let rootVC = window?.rootViewController as? ReloadableViewController {
            rootVC.view.subviews.forEach { view in
                if view.tag != 999 { // Don't remove loading screen yet
                    view.removeFromSuperview()
                }
            }
        }
        
        // Recreate runtime
        runtime = HermesRuntime()
        elementFactory = ElementFactory()
        
        showLoadingScreen()
        loadAndExecuteBundle()
    }
    
    // MARK: - Loading
    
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
        
        // Remove old loading screen
        rootVC.view.subviews.forEach { if $0.tag == 999 { $0.removeFromSuperview() } }
        
        let loading = UIView(frame: window!.bounds)
        loading.backgroundColor = .white
        loading.tag = 999
        
        let label = UILabel()
        label.text = "Loading..."
        label.textAlignment = .center
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
        label.center = loading.center
        loading.addSubview(label)
        
        rootVC.view.addSubview(loading)
    }
    
    private func hideLoadingScreen() {
        guard let rootVC = window?.rootViewController as? ReloadableViewController else { return }
        rootVC.view.subviews.forEach { if $0.tag == 999 { $0.removeFromSuperview() } }
    }
    
    // MARK: - Bundle Loading
    
    private func loadAndExecuteBundle() {
        guard let url = URL(string: Config.bundleURL) else {
            NSLog("❌ Invalid URL")
            return
        }
        
        NSLog("📥 Downloading from %@", Config.bundleURL)
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                NSLog("❌ Download failed: %@", error.localizedDescription)
                DispatchQueue.main.async {
                    self.showError("Failed to load bundle")
                }
                return
            }
            
            guard let data = data else {
                NSLog("❌ No data received")
                DispatchQueue.main.async {
                    self.showError("No data received")
                }
                return
            }
            
            NSLog("✅ Downloaded %d bytes", data.count)
            
            DispatchQueue.main.async {
                self.executeBundle(data)
            }
        }.resume()
    }
    
    private func executeBundle(_ data: Data) {
        guard let runtime = runtime else { return }
        
        // Execute the JavaScript
        runtime.execute(from: data)
        
        // Wait a bit for JS to finish, then render
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
              self?.renderUI()
        }
    }
    
    // MARK: - UI Rendering
    
    private func renderUI() {
        guard let runtime = runtime,
              let factory = elementFactory,
              let pageTree = runtime.getPageTree(),
              let rootVC = window?.rootViewController as? ReloadableViewController else {
            NSLog("❌ Failed to get page tree")
            showError("Failed to render UI")
            return
        }
        
        NSLog("✅ Got page tree: %@", pageTree)
        
        // Remove loading screen
        hideLoadingScreen()
        
        // Clear old content (except loading screen which is already removed)
        rootVC.view.subviews.forEach { view in
            if view.tag != 999 {
                view.removeFromSuperview()
            }
        }
        
        // Render the tree
        _ = runtime.renderTree(pageTree, into: rootVC.view, factory: factory)
        
        NSLog("✅ UI rendered")
    }
    
    private func showError(_ message: String) {
        hideLoadingScreen()
        
        guard let rootVC = window?.rootViewController as? ReloadableViewController else { return }
        
        let errorView = UIView(frame: window!.bounds)
        errorView.backgroundColor = .white
        
        let label = UILabel()
        label.text = "❌ \(message)"
        label.textAlignment = .center
        label.numberOfLines = 0
        label.frame = CGRect(x: 20, y: 0, width: errorView.bounds.width - 40, height: 100)
        label.center = errorView.center
        errorView.addSubview(label)
        
        let retryButton = UIButton(type: .system)
        retryButton.setTitle("Retry", for: .normal)
        retryButton.frame = CGRect(x: 0, y: 0, width: 100, height: 44)
        retryButton.center = CGPoint(x: errorView.center.x, y: errorView.center.y + 60)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        errorView.addSubview(retryButton)
        
        rootVC.view.addSubview(errorView)
    }
    
    @objc private func retryTapped() {
        reload()
    }
}
