import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var bridge: HermesBridge?
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        
        bridge = HermesBridge()
        bridge?.execute()
        
        if let pageTree = bridge?.getPageTree() as? [String: Any] {
            let vc = UIViewController()
            vc.view.backgroundColor = .white
            renderTree(pageTree, into: vc.view)
            window?.rootViewController = vc
        }
        
        window?.makeKeyAndVisible()
        return true
    }
    
    func renderTree(_ node: [String: Any], into parent: UIView) {
        guard let children = node["children"] as? [[String: Any]] else { return }
        
        for child in children {
            let view = createView(from: child)
            parent.addSubview(view)
            
            // Debug frames
            NSLog("📐 \(child["kind"] ?? "?") frame: \(view.frame)")
            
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
            label.isUserInteractionEnabled = false  // ← Pass through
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
        
        if let eventId = node["__eventId"] as? String {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            view.isUserInteractionEnabled = true
            view.addGestureRecognizer(tap)
            view.accessibilityIdentifier = eventId
        }
        
        applyStyles(attrs, to: view)
        return view
    }

    @objc func handleTap(_ sender: UITapGestureRecognizer) {
        guard let eventId = sender.view?.accessibilityIdentifier else {
            NSLog("❌ No eventId on tapped view")
            return
        }
        NSLog("🔥 Tap detected: \(eventId)")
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
