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
    
    func applyStyles(_ attrs: [String: Any], to view: UIView) {
        guard let className = attrs["class"] as? String else { return }
        switch className {
        case "main":
            view.backgroundColor = .white
            view.frame = UIScreen.main.bounds
        case "title":
            if let label = view as? UILabel {
                label.font = .boldSystemFont(ofSize: 24)
                label.frame.origin = CGPoint(x: 20, y: 100)
            }
        case "input":
            view.frame = CGRect(x: 20, y: 150, width: 300, height: 100)
        case "button":
            view.backgroundColor = .systemBlue
            view.layer.cornerRadius = 8
            view.frame = CGRect(x: 220, y: 10, width: 80, height: 40)
        default:
            break
        }
    }
}
